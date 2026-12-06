%{
  id: "chord_matrix_2026_12_06_16_55_43_507",
  name: "Copy of Chord Matrix chord_matrix_2026_11_29_15_21_48_6",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 3,
    number_columns: 8,
    bpm: 120,
    frame_mbeats: 50,
    pad_total_duration_mbeats: 4000,
    pad_sound_mbeats: 2000,
    time_signature: {4, 4},
    machine: %{
      additional_params: %{
        "pressure_attack_mbeats" => 120.0,
        "pressure_curve" => "sine",
        "velocity" => 100
      },
      blueprint_id: "progression__steady_strum__strum1"
    },
    presets: [
      %{
        id: "preset_default",
        machine: %{
          additional_params: %{
            "direction_mode" => "alternate",
            "number_of_inversions" => 4,
            "pressure_attack_mbeats" => 50.0
          },
          blueprint_id: "progression__alternating_wander__dv1"
        },
        name: "Default",
        pad_sound_mbeats: 3000
      },
      %{
        id: "test_1_102",
        machine: %{
          additional_params: %{
            "pressure_attack_mbeats" => 120.0,
            "pressure_curve" => "sine",
            "velocity" => 100
          },
          blueprint_id: "progression__steady_strum__strum1"
        },
        name: "test 1",
        pad_sound_mbeats: 2000
      }
    ],
    active_preset_id: "test_1_102",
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
        }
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
        }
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
        }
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
        }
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
        }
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
        }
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
        }
      },
      {1, 0} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 1} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 2} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 3} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 4} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 5} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 6} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {1, 7} => %Mensch.Harmony.ChordMatrix.Pad{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 4,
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
          min_voice_count: 4,
          foreign_bass: nil
        }
      },
      {2, 0} => %Mensch.Harmony.ChordMatrix.Pad{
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
      },
      {2, 1} => %Mensch.Harmony.ChordMatrix.Pad{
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
        }
      },
      {2, 3} => %Mensch.Harmony.ChordMatrix.Pad{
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
        }
      },
      {2, 4} => %Mensch.Harmony.ChordMatrix.Pad{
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
        }
      },
      {2, 5} => %Mensch.Harmony.ChordMatrix.Pad{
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
        }
      },
      {2, 6} => %Mensch.Harmony.ChordMatrix.Pad{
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
        }
      }
    }
  },
  updated_at: "2026-12-06T16:55:43Z",
  inserted_at: "2026-12-06T16:55:43Z"
}
