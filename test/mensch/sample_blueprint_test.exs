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
      blueprint_id: "progression__alternating_wander__dv1",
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
      blueprint_id: "progression__steady_strum__strum1",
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
end
