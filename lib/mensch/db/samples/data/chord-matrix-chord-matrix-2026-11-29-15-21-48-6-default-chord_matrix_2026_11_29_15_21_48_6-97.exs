%{
  id:
    "chord-matrix-chord-matrix-2026-11-29-15-21-48-6-default-chord_matrix_2026_11_29_15_21_48_6-97",
  version: 1,
  updated_at: "2026-12-06T10:16:03Z",
  inserted_at: "2026-12-06T10:16:03Z",
  sample: %Mensch.SampleDefinition{
    id:
      "chord-matrix-chord-matrix-2026-11-29-15-21-48-6-default-chord_matrix_2026_11_29_15_21_48_6-97",
    folder: "Generated",
    name: "Chord Matrix chord_matrix_2026_11_29_15_21_48_6 - Default",
    chord_matrix_id: "chord_matrix_2026_11_29_15_21_48_6",
    chord_matrix_preset_id: "preset_default",
    created_at: ~U[2026-12-06 10:16:03Z],
    sample_context: %Mensch.SampleContext{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50},
    sample_entries: [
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 0, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 1, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 2, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 3, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 4, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 5, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      },
      %Mensch.SampleEntry{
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 6, beat: 0, mbeat: 0},
          duration_mbeats: 3000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 4,
            modulation_strategy:
              %Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure{
                pressure_attack_mbeats: 50.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                pressure_curve: :sine,
                pressure_curve_min: 0.0,
                pressure_curve_max: 0.0,
                pressure_curve_cycles_per_bar: 10.0,
                pressure_curve_shift_mbeats: 0.0,
                pressure_curve_anchor: :sample,
                pressure_mode: :add,
                error_prefix: "dynamic_voicing"
              }
          }
        }
      }
    ],
    total_length_bars: nil,
    total_length_mbeats: 64000,
    blueprint_meta: %{
      source: "chord_matrix",
      pad_sound_mbeats: 3000,
      chord_matrix_preset_id: "preset_default",
      chord_matrix_id: "chord_matrix_2026_11_29_15_21_48_6",
      slice_silence_mbeats: 1000,
      slice_mbeats: 4000,
      total_slices: 16,
      traversal: "row_major"
    }
  }
}
