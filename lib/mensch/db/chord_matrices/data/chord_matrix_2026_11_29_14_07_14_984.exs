%{
  id: "chord_matrix_2026_11_29_14_07_14_984",
  name: "Chord Matrix chord_matrix_2026_11_29_14_07_14_984",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 2,
    number_columns: 8,
    bpm: 120,
    frame_mbeats: 50,
    pad_total_duration_mbeats: 4000,
    pad_sound_mbeats: 2000,
    time_signature: {4, 4},
    machine: %{
      blueprint_id: "progression__steady_strum__strum1",
      additional_params: %{
        "pressure_attack_mbeats" => 120.0,
        "pressure_curve" => "sine",
        "velocity" => 100
      }
    },
    presets: [
      %{
        id: "preset_default",
        machine: %{
          blueprint_id: "progression__alternating_wander__dv1",
          additional_params: %{
            "direction_mode" => "down",
            "number_of_inversions" => 8,
            "pressure_attack_mbeats" => 50.0
          }
        },
        name: "Default",
        pad_sound_mbeats: 4000
      },
      %{
        id: "aaaaa_992",
        machine: %{
          blueprint_id: "progression__steady_strum__strum1",
          additional_params: %{
            "pressure_attack_mbeats" => 120.0,
            "pressure_curve" => "sine",
            "velocity" => 100
          }
        },
        name: "aaaaa",
        pad_sound_mbeats: 2000
      }
    ],
    active_preset_id: "aaaaa_992",
    assignments: %{
      {0, 0} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 48,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        }
      },
      {0, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 60,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        }
      }
    }
  },
  updated_at: "2026-11-29T14:41:25Z",
  inserted_at: "2026-11-29T14:07:14Z"
}
