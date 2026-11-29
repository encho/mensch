%{
  id:
    "chord-matrix-chord-matrix-2026-11-29-14-54-01-998-aaaaassssss-aaaaassssss-999-chord_matrix_2026_11_29_14_54_01_998-1006",
  version: 1,
  updated_at: "2026-11-29T15:05:39Z",
  sample: %Mensch.SampleDefinition{
    id:
      "chord-matrix-chord-matrix-2026-11-29-14-54-01-998-aaaaassssss-aaaaassssss-999-chord_matrix_2026_11_29_14_54_01_998-1006",
    folder: "Generated",
    name: "Chord Matrix chord_matrix_2026_11_29_14_54_01_998 - aaaaassssss (aaaaassssss_999)",
    chord_matrix_id: "chord_matrix_2026_11_29_14_54_01_998",
    chord_matrix_preset_id: "aaaaassssss_999",
    created_at: ~U[2026-11-29 15:05:39Z],
    sample_context: %Mensch.SampleContext{bpm: 100, time_signature: {4, 4}, frame_mbeats: 50},
    sample_entries: [
      %Mensch.SampleEntry{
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
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 0, beat: 0, mbeat: 0},
          duration_mbeats: 2000
        },
        machine: %Mensch.Machines.Strum{
          params: %Mensch.Machines.StrumParams{
            velocity: 100,
            modulation_strategy:
              %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "strum"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 1, beat: 0, mbeat: 0},
          duration_mbeats: 2000
        },
        machine: %Mensch.Machines.Strum{
          params: %Mensch.Machines.StrumParams{
            velocity: 100,
            modulation_strategy:
              %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "strum"
              }
          }
        }
      }
    ],
    total_length_bars: nil,
    total_length_mbeats: 64000,
    blueprint_meta: %{
      source: "chord_matrix",
      pad_sound_mbeats: 2000,
      slice_silence_mbeats: 2000,
      slice_mbeats: 4000,
      total_slices: 16,
      chord_matrix_id: "chord_matrix_2026_11_29_14_54_01_998",
      traversal: "row_major",
      chord_matrix_preset_id: "aaaaassssss_999"
    }
  },
  inserted_at: "2026-11-29T15:05:39Z"
}
