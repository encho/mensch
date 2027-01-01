defmodule Mensch.SampleBlueprintTest do
  use ExUnit.Case, async: true

  alias Mensch.Harmony.ChordSpec
  alias Mensch.SampleBlueprint

  test "materialize_single_entry returns one normalized entry for dynamic voicing" do
    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %ChordSpec.HarmonicIdentity{root: :c, quality: :maj7},
        octave: 3,
        inversion: 0
      })

    opts = %{
      name: "Single Entry",
      blueprint_id: "dynamic_voicing__alternating_wander",
      bpm: 120,
      time_signature: {4, 4},
      frame_mbeats: 50,
      chord_duration_mbeats: 4000,
      silence_after_chord_mbeats: 0,
      blueprint_additional_params: %{
        "direction_mode" => "alternate",
        "number_of_inversions" => 8,
        "pressure_attack_mbeats" => 50.0
      },
      chord: chord_spec
    }

    assert {:ok,
            %{sample_entry: entry, sample_context: sample_context, total_length_mbeats: 4000}} =
             SampleBlueprint.materialize_single_entry(opts)

    assert entry.chord_spec.voicing.inversion_resolution_mode == :anchor_then_wander
    assert sample_context.frame_mbeats == 50
  end

  test "materialize_single_entry validates required chord" do
    opts = %{
      name: "Missing Chord",
      blueprint_id: "strum__steady_strum",
      bpm: 120,
      time_signature: {4, 4},
      frame_mbeats: 50,
      chord_duration_mbeats: 4000,
      silence_after_chord_mbeats: 0,
      blueprint_additional_params: %{
        "velocity" => 100,
        "pressure_attack_mbeats" => 120.0,
        "pressure_curve" => "sine"
      }
    }

    assert {:error, "chord is required"} = SampleBlueprint.materialize_single_entry(opts)
  end

  test "materialize_single_entry supports full DynamicVoicing blueprint options" do
    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %ChordSpec.HarmonicIdentity{root: :d, quality: :min7},
        octave: 3,
        inversion: 1
      })

    opts = %{
      name: "Full DynamicVoicing Entry",
      blueprint_id: "dynamic_voicing__dynamic_voicing",
      bpm: 122,
      time_signature: {4, 4},
      frame_mbeats: 50,
      chord_duration_mbeats: 4000,
      silence_after_chord_mbeats: 0,
      blueprint_additional_params: %{
        "direction_mode" => "cycle_up",
        "cycle_count" => 2,
        "number_of_inversions" => 6,
        "pressure_attack_mbeats" => 80.0,
        "pressure_decay_mbeats" => 300.0,
        "pressure_release_mbeats" => 140.0,
        "pressure_sustain_level" => 0.75,
        "pressure_curve" => "triangle",
        "pressure_curve_min" => 2.0,
        "pressure_curve_max" => 25.0,
        "pressure_curve_cycles_per_bar" => 12.5,
        "pressure_curve_shift_mbeats" => 15.0,
        "pressure_curve_anchor" => "chord",
        "pressure_mode" => "multiply"
      },
      chord: chord_spec
    }

    assert {:ok, %{sample_entry: entry}} = SampleBlueprint.materialize_single_entry(opts)

    assert %Mensch.Machines.DynamicVoicing{
             params: %Mensch.Machines.DynamicVoicingParams{
               direction: {:cycle_up, 2},
               number_of_inversions: 6,
               modulation_strategy:
                 %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                   pressure_attack_mbeats: 80.0,
                   pressure_decay_mbeats: 300.0,
                   pressure_release_mbeats: 140.0,
                   pressure_sustain_level: 0.75,
                   pressure_curve: :triangle,
                   pressure_curve_min: 2.0,
                   pressure_curve_max: 25.0,
                   pressure_curve_cycles_per_bar: 12.5,
                   pressure_curve_shift_mbeats: 15.0,
                   pressure_curve_anchor: :chord,
                   pressure_mode: :multiply
                 }
             }
           } = entry.machine
  end

  test "materialize_single_entry migrates legacy ArpSeq additional params to latest modulation schema" do
    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %ChordSpec.HarmonicIdentity{root: :c, quality: :maj7},
        octave: 3,
        inversion: 0
      })

    opts = %{
      name: "ArpSeq Legacy Migration",
      blueprint_id: "arp_seq__step_sequencer",
      bpm: 120,
      time_signature: {4, 4},
      frame_mbeats: 50,
      chord_duration_mbeats: 4000,
      silence_after_chord_mbeats: 0,
      blueprint_additional_params: %{
        "length" => 16,
        "note_length_mbeats" => 250,
        "default_note" => 1,
        "default_microtiming" => 0,
        "step_1_active" => "1",
        "step_1_note" => 1,
        "step_1_microtiming" => 0
      },
      chord: chord_spec
    }

    assert {:ok, %{sample_entry: entry}} = SampleBlueprint.materialize_single_entry(opts)

    assert %Mensch.Machines.ArpSeq{sequencer: sequencer} = entry.machine
    assert %{} = sequencer
    assert sequencer.modulation.profile == "pressure_drop_slide_bloom"
    assert is_map(sequencer.modulation)
    assert sequencer.note_length_mbeats == 250
    assert map_size(sequencer.trigs) >= 1
  end
end
