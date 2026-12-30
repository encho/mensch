%{
  id: "chord_matrix_2026_12_30_12_05_09_198",
  name: "Matrix 2026-12-30 12:05:09",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 1,
    number_columns: 8,
    pad_silence_mbeats: 0,
    pad_sound_mbeats: 4000,
    machine: %{
      blueprint_id: "dynamic_voicing__alternating_wander",
      additional_params: %{
        "direction_mode" => "alternate",
        "number_of_inversions" => 8,
        "pressure_attack_mbeats" => 50.0
      }
    },
    presets: [
      %{
        id: "preset_default_43446_199",
        machine: %{
          blueprint_id: "dynamic_voicing__alternating_wander",
          additional_params: %{
            "direction_mode" => "alternate",
            "number_of_inversions" => 8,
            "pressure_attack_mbeats" => 50.0
          }
        },
        name: "Default",
        pad_sound_mbeats: 4000,
        pad_silence_mbeats: 0
      }
    ],
    active_preset_id: "preset_default_43446_199",
    cluster_transitions: [],
    inner_cluster_transitions: [],
    assignments: %{
      {0, 0} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 60,
            range_min: 21,
            range_max: 108,
            voice_count: 4,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        cluster: nil
      },
      {0, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d,
            quality: :dom9,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 60,
            range_min: 21,
            range_max: 108,
            voice_count: 5,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 5,
          foreign_bass: nil
        },
        cluster: nil
      }
    }
  },
  inserted_at: "2026-12-30T12:05:09Z",
  updated_at: "2026-12-30T12:06:07Z"
}
