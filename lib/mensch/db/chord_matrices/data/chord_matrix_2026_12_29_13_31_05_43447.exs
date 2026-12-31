%{
  id: "chord_matrix_2026_12_29_13_31_05_43447",
  name: "Matrix 2026-12-29 13:31:05",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 3,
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
        id: "preset_default_43446",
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
    active_preset_id: "preset_default_43446",
    cluster_transitions: [],
    inner_cluster_transitions: [],
    assignments: %{
      {0, 0} => %Mensch.Harmony.ChordMatrix.Pad{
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
      },
      {0, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min11,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 60,
            range_min: 21,
            range_max: 108,
            voice_count: 6,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 6,
          foreign_bass: nil
        },
        cluster: nil
      },
      {0, 5} => %Mensch.Harmony.ChordMatrix.Pad{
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
            center_note: 67,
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
      {0, 6} => %Mensch.Harmony.ChordMatrix.Pad{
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
            center_note: 67,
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
      {0, 7} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :dom7,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 67,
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
      {1, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min11,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 60,
            range_min: 21,
            range_max: 108,
            voice_count: 6,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 6,
          foreign_bass: nil
        },
        cluster: nil
      },
      {1, 5} => %Mensch.Harmony.ChordMatrix.Pad{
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
            center_note: 67,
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
      {1, 6} => %Mensch.Harmony.ChordMatrix.Pad{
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
            center_note: 67,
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
      {1, 7} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :dom7,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 67,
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
      {2, 0} => %Mensch.Harmony.ChordMatrix.Pad{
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
            center_note: 67,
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
      {2, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a_sharp,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 1,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 70,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: nil
      },
      {2, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 70,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: nil
      },
      {2, 3} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d,
            quality: :min,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 82,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: nil
      },
      {2, 4} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d_sharp,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 82,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: nil
      },
      {2, 5} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min11,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 60,
            range_min: 21,
            range_max: 108,
            voice_count: 6,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 6,
          foreign_bass: nil
        },
        cluster: nil
      },
      {2, 6} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 70,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: nil
      },
      {2, 7} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 70,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        cluster: nil
      }
    }
  },
  inserted_at: "2026-12-29T13:31:05Z",
  updated_at: "2026-12-30T22:20:35Z"
}
