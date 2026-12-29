Mensch — ARP Machine: Sequencer Input

Concept
Introduce a new ARP machine with an input slot named sequencer. A dedicated sequencer editor generates the data for this slot. The editor does not play notes or resolve harmony; the ARP machine interprets the sequencer data against the current voiced chord.

The sequencer defines when individual arpeggio notes are played, which chord voice is selected, and the per-step timing offset. The same sequencer pattern can be reused with different chords, voicings, keys and tempos.

This sequencer is specifically intended for arpeggiation, not for triggering complete chords or controlling other machines.

Current implementation status
- Implemented prototype page: `/arp-experiments`
- Implemented editor model: `Mensch.ArpSequencer.Pattern`
- Implemented output conversion: `Mensch.ArpSequencer.to_machine_input/1`
- Not implemented yet: ARP machine consumption/execution of this data (this is currently editor + data output only)

Data structure
Current output shape (from `to_machine_input/1`):

%{
  length: 16,
  selection_mode: :voicing,
  defaults: %{
    note: 1,
    microtiming: 0
  },
  trigs: %{
    1 => %{},
    4 => %{note: 2, microtiming: -120},
    7 => %{microtiming: 80}
  }
}

The presence of a step in trigs means that it is active. Missing steps are rests. Step numbers are one-based. Each trig stores only the parameters that override the pattern defaults.

Parameters

Parameter | Meaning
--- | ---
`length` (pattern) | Number of sequencer steps; currently fixed at 16 in the editor prototype.
`selection_mode` | Currently fixed to `:voicing`: select a note by its position in the voiced chord, ordered from lowest to highest.
`note` | One-based chord voice index.
`microtiming` | Signed timing offset in mbeats (project standard); negative values are early, positive values are late.

Removed from current implementation
- `resolution`
- trig `length`
- `velocity`
- `octave`
- `probability`

Sequencer editor

The editor presents 16 steps. The user activates or deactivates individual trigs, selects a trig, and edits its parameter locks (`note`, `microtiming`). Pattern defaults can also be edited. Removing a parameter lock restores the corresponding default.

The `/arp-experiments` page currently includes:
- 16-step trig grid (active/inactive)
- default parameter editors (`note`, `microtiming`)
- selected-step lock editors (`note`, `microtiming`)
- lock status table for the selected step
- live printout of the generated sequencer data structure

The editor's output is the ArpPattern data structure, which is passed into the ARP machine's sequencer input slot.

ARP machine interpretation
Sequencer editor ──> ArpPattern ──> ARP machine (sequencer input)
                                       ^           |
                                       |           v
                                 Current chord   Note events
For each active trig, the ARP machine:
1. Merges the pattern defaults with the trig's parameter locks.
2. Selects the specified voice from the current voiced chord.
3. Calculates the note onset from the step position and `microtiming` (mbeats).

Note length, velocity, and articulation are intentionally left to the concrete ARP machine implementation.

For example, voice 3 selects G3 from [C3, E3, G3, B3], but A3 from [D3, F3, A3, C4]. The rhythm and articulation remain unchanged when the chord changes.

Minimal implementation decisions
- Use positional chord-voice selection initially. Skip a trig if its requested voice does not exist.
- Restart the pattern for each chord initially, which is convenient for independent chord-performance rendering.
- Resolve harmony against the chord assigned to the nominal step, even if negative microtiming shifts the onset earlier.
- Schedule early notes in advance. Manage note-off events independently of step boundaries. If the machine is strictly monophonic, end the preceding note when a new one starts.
- Keep additional parameters (for example probability, velocity, length, octave, and MPE controls) as optional future extensions.

These are proposed defaults, not requirements for a generic sequencing framework. The sequencer remains a simple data-producing editor dedicated to the ARP machine.