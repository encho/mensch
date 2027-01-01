# ArpSeq Modulation Profiles (Current Implementation)

This document describes the ArpSeq modulation profiles exactly as currently implemented.

## Source of truth

- Machine strategy module: `Mensch.Machines.ArpSeq.NoteModulationStrategies.ArpSeqProfiledLanes`
- Blueprint schema + migration: `Mensch.SampleBlueprints.ArpSeq`
- Shared GUI profile editor: `MenschWeb.ArpSequencerComponents`

## Core behavior

- ArpSeq profile modulation is evaluated through one strategy struct built from sequencer input.
- Supported profiles:
  - `constant`
  - `pulse_pressure`
  - `swell_envelope`
  - `pulse_swell`
  - `slide_saw_groove`
  - `bend_vibrato`
  - `pressure_drop_slide_bloom`
  - `rise`
  - `motion_stack`
- All generated modulation terms are anchored to `:note`.
- Per-note modulators are attached for `pressure`, `slide`, `bend`.
- Output clamping:
  - Pressure and slide: `0..127`
  - Bend: `-1.0..1.0`

## Default profile and parameter defaults

Default profile: `pressure_drop_slide_bloom`

Default parameter values:

- `base_pressure`: `100`
- `base_slide`: `20`
- `base_bend`: `0.0`
- `pressure_curve`: `sine`
- `pressure_min`: `30.0`
- `pressure_max`: `110.0`
- `pressure_cycles_per_bar`: `4.0`
- `pressure_shift_mbeats`: `0.0`
- `pressure_mode`: `add`
- `pressure_attack_mbeats`: `140.0`
- `pressure_decay_mbeats`: `180.0`
- `pressure_release_mbeats`: `220.0`
- `pressure_sustain_level`: `0.55`
- `pressure_start_value`: `0.0`
- `pressure_peak_value`: `127.0`
- `pressure_end_value`: `0.0`
- `pressure_interpolation`: `ease_out`
- `slide_curve`: `saw_up`
- `slide_peak_value`: `120.0`
- `slide_baseline_value`: `0.0`
- `slide_cycle_length_mbeats`: `1000.0`
- `slide_sleep_duration_mbeats`: `500.0`
- `slide_saw_duration_mbeats`: `500.0`
- `bend_curve`: `sine`
- `bend_min`: `-0.15`
- `bend_max`: `0.15`
- `bend_cycles_per_bar`: `6.0`
- `bend_shift_mbeats`: `0.0`
- `bend_mode`: `add`
- `rise_target`: `pressure`
- `rise_start_value`: `0.0`
- `rise_end_value`: `110.0`
- `rise_span_mbeats`: `4000.0`
- `rise_shift_mbeats`: `0.0`
- `rise_interpolation`: `ease_in_out`
- `stack_intensity`: `1.0`

## Profile composition map

### 1) constant

- Pressure lane: constant `base_pressure`
- Slide lane: constant `base_slide`
- Bend lane: constant `base_bend`

### 2) pulse_pressure

- Pressure lane: `LfoCurve` using:
  - `pressure_curve`, `pressure_min`, `pressure_max`, `pressure_cycles_per_bar`, `pressure_shift_mbeats`, `pressure_mode`
- Slide lane: constant `base_slide`
- Bend lane: constant `base_bend`

### 3) swell_envelope

- Pressure lane: `LfoEnvelope` using:
  - `pressure_start_value`, `pressure_peak_value`, `pressure_sustain_level`, `pressure_end_value`
  - `pressure_attack_mbeats`, `pressure_decay_mbeats`, `pressure_release_mbeats`, `pressure_interpolation`
- Slide lane: constant `base_slide`
- Bend lane: constant `base_bend`

Envelope timing safety rule:

- If `attack + decay + release` exceeds note duration, envelope segments are proportionally scaled to fit and hold becomes `0`.

### 4) pulse_swell

- Pressure lane: `LfoGroup`
  - Initial: `LfoEnvelope` (same envelope params as `swell_envelope`)
  - Operation: `{:add, LfoCurve(...)}` using pulse params
  - Mode: `pressure_mode`
- Slide lane: constant `base_slide`
- Bend lane: constant `base_bend`

### 5) slide_saw_groove

- Pressure lane: constant `base_pressure`
- Slide lane: `LfoSaw` using:
  - `slide_curve`, `slide_peak_value`, `slide_baseline_value`
  - `slide_cycle_length_mbeats`, `slide_sleep_duration_mbeats`, `slide_saw_duration_mbeats`
- Bend lane: constant `base_bend`

Saw timing safety rule:

- If `sleep_duration + saw_duration > cycle_length`, `saw_duration` is adjusted to `max(cycle_length - sleep_duration, 1.0)`.

### 6) bend_vibrato

- Pressure lane: constant `base_pressure`
- Slide lane: constant `base_slide`
- Bend lane: `LfoCurve` using:
  - `bend_curve`, `bend_min`, `bend_max`, `bend_cycles_per_bar`, `bend_shift_mbeats`, `bend_mode`

### 7) rise

- Base rise lane: `LfoRamp` using:
  - `rise_start_value`, `rise_end_value`, `rise_span_mbeats`, `rise_shift_mbeats`, `rise_interpolation`
- Span rule: ramp span is capped to chord duration and min `1.0`.
- Lane routing by `rise_target`:
  - `pressure`: pressure gets ramp, slide/bend remain base constants
  - `slide`: slide gets ramp, pressure/bend remain base constants
  - `both`: pressure and slide both get ramp, bend remains base constant

### 8) pressure_drop_slide_bloom

- Pressure lane: envelope with zero attack (immediate high start), then decay/release downward
  - Base shape uses:
    - `start_value: 32.0`
    - `peak_value: 32.0`
    - `sustain_value: -18.0`
    - `end_value: -42.0`
    - fixed segment targets `(attack=0.0, decay=440.0, release=320.0)` scaled to note duration when needed
- Pressure lane additional modulation: multiplicative sine curve
  - `curve: :sine`
  - `min_value: 0.85`
  - `max_value: 1.15`
  - `cycles_per_bar`: uses `max(pressure_cycles_per_bar, 0.5)`
  - `shift_mbeats`: uses `pressure_shift_mbeats`
- Slide lane: envelope with positive attack (rises at start, then falls)
  - Base shape uses:
    - `start_value: 0.0`
    - `peak_value: 90.0`
    - `sustain_value: 25.0`
    - `end_value: 0.0`
    - fixed segment targets `(attack=180.0, decay=520.0, release=260.0)` scaled to note duration when needed
- Slide lane additional modulation: multiplicative sine curve
  - `curve: :sine`
  - `min_value: 0.75`
  - `max_value: 1.25`
  - `cycles_per_bar`: uses `max(bend_cycles_per_bar, 0.5)`
  - `shift_mbeats`: uses `bend_shift_mbeats`
- Bend lane: constant `base_bend`

### 9) motion_stack

- Pressure lane: envelope + curve (`pulse_swell` composition)
  - With `pressure_min`/`pressure_max` multiplied by `stack_intensity`
- Slide lane: saw lane
  - With `slide_peak_value` multiplied by `stack_intensity`
- Bend lane: bend curve lane
  - With `bend_min`/`bend_max` multiplied by `stack_intensity`

## Normalization and guardrails

Incoming modulation values are normalized and clamped before lane build.

Examples:

- `base_pressure`, `base_slide`: integer clamped to `0..127`
- `base_bend`: float clamped to `-1.0..1.0`
- `pressure_sustain_level`: `0.0..1.0`
- `stack_intensity`: `0.0..2.0`
- `pressure_min` and `pressure_max` are reordered if inverted
- `bend_min` and `bend_max` are reordered if inverted

Unknown modulation keys are ignored by strategy normalization.

## Blueprint schema and migration (current)

ArpSeq blueprint additional params include:

- Sequencer fields (length/default note/default microtiming/per-step fields)
- Modulation fields for all profiles
- `modulation_schema_version`

Current version:

- `modulation_schema_version = 2`

Migration behavior:

- `upgrade_additional_params_to_latest/1` is run before sequencer construction.
- Missing latest keys are filled from defaults.
- Legacy aliases are mapped where present:
  - `pressure -> base_pressure`
  - `slide -> base_slide`
  - `bend -> base_bend`
- Resulting sequencer always contains a `modulation` map suitable for latest strategy parsing.

## GUI behavior (current)

The shared ArpSeq editor UI exposes:

- `modulation_profile` selector
- `modulation_schema_version` field in group preset editor
- Common base controls (`base_pressure`, `base_slide`, `base_bend`)
- Profile-specific parameter blocks shown conditionally:
  - Pulse block for `pulse_pressure`, `pulse_swell`, `motion_stack`
  - Envelope block for `swell_envelope`, `pulse_swell`, `motion_stack`
  - Saw block for `slide_saw_groove`, `motion_stack`
  - Bend block for `bend_vibrato`, `motion_stack`
  - Rise block for `rise`
  - Stack block for `motion_stack`

UI copy explicitly states modulation terms are anchored to `:note`.

## Runtime integration summary

- Blueprint params -> migrated/normalized additional params
- Additional params -> sequencer modulation map
- Sequencer modulation map -> `ArpSeqProfiledLanes.from_sequencer/1`
- Profile strategy -> per-note modulators
- Pipeline renders frame-wise pressure/slide/bend with clamps

This is the currently active ArpSeq modulation profile system.
