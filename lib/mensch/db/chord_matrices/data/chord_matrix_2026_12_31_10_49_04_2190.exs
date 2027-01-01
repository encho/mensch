%{
  id: "chord_matrix_2026_12_31_10_49_04_2190",
  name: "French House",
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
        id: "preset_default_2424_25771",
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
    active_preset_id: "preset_default_2424_25771",
    cluster_transitions: [
      %{to: "B", from: "A", weight: 1.0},
      %{to: "C", from: "A", weight: 1.0},
      %{to: "D", from: "A", weight: 1.0},
      %{to: "A", from: "B", weight: 1.0},
      %{to: "C", from: "B", weight: 1.0},
      %{to: "D", from: "B", weight: 1.0},
      %{to: "A", from: "C", weight: 1.0},
      %{to: "B", from: "C", weight: 1.0},
      %{to: "D", from: "C", weight: 1.0},
      %{to: "A", from: "D", weight: 1.0},
      %{to: "B", from: "D", weight: 1.0},
      %{to: "C", from: "D", weight: 1.0}
    ],
    inner_cluster_transitions: [
      %{cluster: "A", weight: 1.0},
      %{cluster: "B", weight: 1.0},
      %{cluster: "C", weight: 1.0},
      %{cluster: "D", weight: 1.0}
    ],
    assignments: %{
      {0, 0} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a_sharp,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 0,
          inversion: -2,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: 4,
            doubling: :bass,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: "A"
      },
      {0, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a_sharp,
            quality: :add9,
            foreign_bass: nil
          },
          octave: 1,
          inversion: -2,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        cluster: "A"
      },
      {0, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :dom7,
            foreign_bass: nil
          },
          octave: 2,
          inversion: -2,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :open,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        cluster: "B"
      },
      {0, 3} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :sus4,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: 4,
            doubling: :bass,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: "B"
      },
      {0, 4} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min7,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 1,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        cluster: "C"
      },
      {0, 5} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min9,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 1,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 5,
          foreign_bass: nil
        },
        cluster: "C"
      },
      {0, 6} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d_sharp,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        cluster: "D"
      },
      {0, 7} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d_sharp,
            quality: :six_nine,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 5,
          foreign_bass: nil
        },
        cluster: "D"
      }
    }
  },
  inserted_at: "2026-12-31T10:49:04Z",
  updated_at: "2026-12-31T10:55:47Z"
}
