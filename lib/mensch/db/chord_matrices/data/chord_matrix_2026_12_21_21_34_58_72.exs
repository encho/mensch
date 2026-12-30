%{
  id: "chord_matrix_2026_12_21_21_34_58_72",
  name: "Matrix 2026-12-21 21:34:58",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 4,
    number_columns: 8,
    pad_silence_mbeats: 0,
    pad_sound_mbeats: 2000,
    machine: %{
      additional_params: %{
        "pressure_attack_mbeats" => 120.0,
        "pressure_curve" => "sine",
        "velocity" => 100
      },
      blueprint_id: "strum__steady_strum"
    },
    presets: [
      %{
        id: "preset_default_10",
        machine: %{
          additional_params: %{
            "direction_mode" => "alternate",
            "number_of_inversions" => 4,
            "pressure_attack_mbeats" => 50.0
          },
          blueprint_id: "dynamic_voicing__alternating_wander"
        },
        name: "Default",
        pad_sound_mbeats: 3000
      },
      %{
        id: "test_1_102_11",
        machine: %{
          additional_params: %{
            "pressure_attack_mbeats" => 120.0,
            "pressure_curve" => "sine",
            "velocity" => 100
          },
          blueprint_id: "strum__steady_strum"
        },
        name: "test 1",
        pad_sound_mbeats: 2000
      }
    ],
    active_preset_id: "test_1_102_11",
    cluster_transitions: [],
    inner_cluster_transitions: [],
    assignments: %{
      {0, 0} => %Mensch.Harmony.ChordMatrix.Pad{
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
        },
        cluster: nil
      },
      {0, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d,
            quality: :min,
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
        },
        cluster: nil
      },
      {0, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :e,
            quality: :min,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 72,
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
      {0, 3} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 72,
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
      {0, 4} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :g,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 72,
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
      {0, 5} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a,
            quality: :min,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 72,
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
      {0, 6} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :b,
            quality: :dim,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 72,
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
      {1, 0} => %Mensch.Harmony.ChordMatrix.Pad{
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
        },
        cluster: nil
      },
      {1, 1} => %Mensch.Harmony.ChordMatrix.Pad{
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
            center_note: 48,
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
      {1, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :e,
            quality: :min,
            foreign_bass: nil
          },
          octave: 2,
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
        },
        cluster: nil
      },
      {1, 3} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 2,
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
        },
        cluster: nil
      },
      {1, 4} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :g,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 2,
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
        },
        cluster: nil
      },
      {1, 5} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a,
            quality: :min,
            foreign_bass: nil
          },
          octave: 2,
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
        },
        cluster: nil
      },
      {1, 6} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :b,
            quality: :dim,
            foreign_bass: nil
          },
          octave: 2,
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
        },
        cluster: nil
      },
      {2, 0} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 1,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 36,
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
      {2, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d,
            quality: :min,
            foreign_bass: nil
          },
          octave: 1,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 36,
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
            root: :e,
            quality: :min,
            foreign_bass: nil
          },
          octave: 1,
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
        },
        cluster: nil
      },
      {2, 3} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 1,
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
        },
        cluster: nil
      },
      {2, 4} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :g,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 1,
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
        },
        cluster: nil
      },
      {2, 5} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a,
            quality: :min,
            foreign_bass: nil
          },
          octave: 1,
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
        },
        cluster: nil
      },
      {2, 6} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :b,
            quality: :dim,
            foreign_bass: nil
          },
          octave: 1,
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
        },
        cluster: nil
      }
    }
  },
  inserted_at: "2026-12-21T21:34:58Z",
  updated_at: "2026-12-24T12:58:41Z"
}
