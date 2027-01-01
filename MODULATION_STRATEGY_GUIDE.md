# Modulation Strategy Guide

This document describes how note modulation works in this codebase, how it is wired into the machine pipeline, and how to extend it safely (especially for ArpSeq blueprint-driven controls).

## Why this architecture exists

Modulation is intentionally separated from note planning.

- Note planning decides what notes exist, their start times, and durations.
- Modulation strategy decides how pressure, slide, and bend evolve over time for each planned note.
- Frame rendering samples those modulators per frame and emits runtime note frames.

This split keeps timing/provenance logic stable while allowing each machine to evolve expressive behavior independently.

## End-to-end pipeline flow

The canonical flow is in `Mensch.Machine.Pipeline.build_frame_sequence/6`:

1. Build common timing context (`RenderContextCommon`) from `SampleContext` + `TimelineContext`.
2. Build machine-specific render context.
3. Build note plan (`[NotePlanItem]`).
4. Assign note on/off velocities.
5. Pick modulation strategy struct (`modulation_strategy/2`).
6. Build one modulation context from the full note plan (`NoteModulationStrategy.build_context/3`).
7. Attach per-note modulators (`with_note_modulators/4`).
8. Assert invariants (all note ends must fit in chord window).
9. Render each note into a frame stream by sampling modulators each frame.
10. Stitch all note streams into the final frame sequence.

Important timing detail:

- Note streams snap end times up to frame boundaries before rendering so note-off is not missed when note duration is not frame-aligned.
- Note-off is emitted with a >= condition on local elapsed mbeats, not strict equality.

## Strategy behavior contract

`Mensch.Machine.NoteModulationStrategy` defines two callbacks:

- `build_context(strategy, note_plan, render_context)`
- `with_note_modulators(strategy, note_plan_item, modulation_context, render_context)`

Expected responsibilities:

- `build_context/3` precomputes shared state once (optional, may return `%{}`).
- `with_note_modulators/4` returns a `NotePlanItem` with 3 function fields attached:
  - `pressure_modulator.(at_mbeat, local_elapsed_mbeats)`
  - `slide_modulator.(at_mbeat, local_elapsed_mbeats)`
  - `bend_modulator.(at_mbeat, local_elapsed_mbeats)`

The pipeline later calls these functions during frame rendering.

## Data model boundaries

### NotePlanItem (planning domain)

`NotePlanItem` is the bridge object between planning and rendering.

- Planning fields: midi note, tags, start/duration, velocities, etc.
- Modulation fields: pressure/slide/bend modulators (functions).

### NoteFrame (runtime/frame domain)

`NoteFrame` is the sampled per-frame note state.

- Includes note_on/note_off booleans for the frame.
- Includes sampled pressure, slide, bend values from attached modulators.

## Core modulation engine

The modulation system under `lib/mensch/modulation/` provides reusable LFO terms and composition:

- Protocol: `Mensch.Modulation.Lfo` with `evaluate/5`.
- Terms:
  - `LfoConstant`
  - `LfoCurve` (sine/triangle/square)
  - `LfoSaw` (saw_up/saw_down + sleep/saw phase windows)
  - `LfoRamp` (non-cyclic interpolation)
  - `LfoEnvelope` (ADSHR-style segments)
  - `LfoGroup` (ordered composition of terms with add/multiply operations)

Normalization and validation:

- `Mensch.Modulation.normalize_lfo_pressure!/2` validates canonical `%{lfo: term, mode: :add | :multiply}` shape.
- All term modules accept map/struct inputs and normalize keys/types.
- Many modules support backward-compatible legacy keys.

Time anchoring model:

All LFO terms support `anchor` as one of:

- `:sample` -> absolute sample timeline
- `:chord` -> chord-relative timeline
- `:note` -> note-local timeline

This is the key compositional feature that allows both global movement and note-local articulation.

## Existing machine strategy catalog

### ArpSeq

Current strategy:

- `Mensch.Machines.ArpSeq.NoteModulationStrategies.ArpSeqConstantLanes`
- Uses fixed pressure/bend/slide values for all frames and notes.
- No dynamic modulation context.

Implication:

- ArpSeq already participates in the modulation architecture, but with a constant implementation.
- This makes it straightforward to evolve ArpSeq into dynamic modulation without changing pipeline contracts.

### DynamicVoicing, RootNote, Strum

Current strategy family:

- Enveloped pressure + additive curve + saw-based slide + neutral bend lane.
- All are implemented as machine-specific `NoteModulationStrategy` modules.
- They build LFO lane configs and evaluate each lane via `Lfo.evaluate/5`.

Common pattern:

- Validate envelope durations against note duration.
- Build lane configuration once per note in `with_note_modulators/4`.
- Clamp pressure/slide to 7-bit range, bend to [-1.0, 1.0].

## Practical extension checklist

Use this checklist when adding a new modulation strategy:

1. Create a strategy struct module implementing `NoteModulationStrategy`.
2. Add explicit defaults and strict validation.
3. Keep `build_context/3` cheap unless cross-note coordination is needed.
4. Attach modulators with `NotePlanItem.with_modulators/2`.
5. Clamp output domains at the edge:
   - pressure/slide: 0..127
   - bend: -1.0..1.0
6. Ensure any envelope windows fit the note duration (or define deterministic clipping semantics).
7. Add tests for:
   - normalization/validation errors
   - anchor behavior (`:sample`, `:chord`, `:note`)
   - non-frame-aligned duration note-off behavior

## ArpSeq blueprint parameterization plan

### Current state

- ArpSeq blueprint parameters currently cover sequencer timing/triggers (`length`, `note_length_mbeats`, per-step note, per-step microtiming).
- ArpSeq machine currently hardcodes constant modulation lanes.

### Recommended architecture

Add a first-class ArpSeq params struct and route modulation through it.

1. Introduce `Mensch.Machines.ArpSeq.ArpSeqParams`.

- Include existing sequencer controls plus `modulation_strategy` field.
- Provide `default/0` and `validate_modulation_strategy!/1` in the same style used by RootNote/Strum/DynamicVoicing.

2. Update ArpSeq machine to hold `%ArpSeqParams{}` instead of a raw sequencer map.

- Keep runtime constructors strict for latest-schema payloads only.
- `Pipeline.modulation_strategy/2` should return `params.modulation_strategy`.

3. Add a dynamic ArpSeq modulation strategy module.

Suggested module:

- `Mensch.Machines.ArpSeq.NoteModulationStrategies.ArpSeqEnvelopedPressure`

Suggested behavior:

- Pressure lane: envelope + optional curve layer
- Slide lane: optional saw/ramp lane
- Bend lane: optional curve/ramp lane
- Anchor defaults should favor `:note` for articulation and optional `:sample` for global motion.

4. Expose modulation fields in blueprint schema.

Suggested schema families:

- `modulation_profile` enum (for safe UX presets):
  - `constant`
  - `pulse`
  - `swell`
  - `glide`
  - `pressure_drop_slide_bloom`
- Advanced numeric controls (optional, behind profile):
  - pressure attack/decay/release/sustain
  - pressure curve type/min/max/cycles/anchor
  - slide peak/cycle/anchor
  - bend min/max/cycles/anchor

5. Blueprint parsing should map additional params to strategy structs.

- Enforce strict schema compatibility for the new format at runtime:
  - legacy payloads must be migrated before runtime parsing
  - unknown/invalid values should return an explicit validation error

5b. Add a migration layer for stored legacy blueprints.

- Provide a deterministic upgrader from older ArpSeq payloads to the latest modulation schema.
- Migration must run before machine/pipeline parsing.
- Persist migrated payloads so only latest-format blueprints remain in active storage.

6. Keep UI complexity incremental.

- Start with profile-based controls in Group dialog and experiments page.
- Add advanced controls only after profile workflow is validated.

## Compatibility policy

When evolving ArpSeq modulation through blueprints:

- Existing blueprints must be migrated to the newest schema.
- Runtime logic supports only the newest schema and data structure.
- New modulation fields are required after migration.
- Invalid values must fail fast with explicit validation errors.

## Testing strategy for ArpSeq modulation rollout

Minimum test matrix:

1. Blueprint parse tests:
- old payload (no modulation fields) -> migration produces latest payload, then parse succeeds
- each profile value -> expected strategy struct
- invalid values -> explicit validation error

1b. Blueprint migration tests:
- each known legacy version -> deterministic latest-schema payload
- already-latest payload -> idempotent no-op migration
- malformed legacy payload -> explicit migration error

2. Machine pipeline tests:
- strategy selected from params
- modulator outputs clamped to valid ranges
- note-off still emitted correctly on non-frame-aligned durations

3. LiveView integration tests:
- Group preset and experiments editors show same modulation controls
- settings round-trip through form submit and rebuild correctly

## Summary

The architecture is already ready for ArpSeq modulation expansion.

- Pipeline contracts are stable.
- Modulation engine is composable and anchor-aware.
- ArpSeq is currently constant-only, which is the safest baseline.

The highest-leverage next move is adding an ArpSeq params struct and profile-driven modulation strategy mapping in blueprint parsing, plus a one-way migration path so all persisted blueprints converge to the latest schema while runtime stays latest-only.
