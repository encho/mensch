%{
  id:
    "chord_matrix_folder_2026_12_23_12_31_15_1798_chord_matrix_2026_12_23_12_31_38_1799_preset_default_24",
  version: 1,
  inserted_at: "2026-12-25T09:39:30Z",
  updated_at: "2026-12-25T09:39:30Z",
  sample: %Mensch.SampleDefinition{
    id:
      "chord_matrix_folder_2026_12_23_12_31_15_1798_chord_matrix_2026_12_23_12_31_38_1799_preset_default_24",
    folder: "Generated",
    name: "Triads - Arpeggio UP",
    chord_matrix_group_id: "chord_matrix_folder_2026_12_23_12_31_15_1798",
    chord_matrix_id: "chord_matrix_2026_12_23_12_31_38_1799",
    chord_matrix_preset_id: "preset_default_24",
    created_at: ~U[2026-12-25 09:39:30Z],
    sample_context: %Mensch.SampleContext{bpm: 110, time_signature: {4, 4}, frame_mbeats: 50},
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
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 0, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 48,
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
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          octave: 2,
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
          start_beat: %Mensch.BeatPosition{bar: 4, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          octave: 2,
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
          start_beat: %Mensch.BeatPosition{bar: 6, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          octave: 2,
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
          start_beat: %Mensch.BeatPosition{bar: 8, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          octave: 2,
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
          start_beat: %Mensch.BeatPosition{bar: 10, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          octave: 2,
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
          start_beat: %Mensch.BeatPosition{bar: 12, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 16, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 18, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 20, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 22, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 24, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 26, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
          start_beat: %Mensch.BeatPosition{bar: 28, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.DynamicVoicing{
          params: %Mensch.Machines.DynamicVoicingParams{
            direction: :up,
            number_of_inversions: 8,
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
    total_length_mbeats: 128_000,
    blueprint_meta: %{
      source: "chord_matrix",
      pad_sound_mbeats: 4000,
      chord_matrix_group_id: "chord_matrix_folder_2026_12_23_12_31_15_1798",
      chord_matrix_id: "chord_matrix_2026_12_23_12_31_38_1799",
      chord_matrix_preset_id: "preset_default_24",
      slice_silence_mbeats: 4000,
      slice_mbeats: 8000,
      total_slices: 16,
      traversal: "row_major",
      chord_matrix_name: "Triads",
      chord_matrix_preset_name: "Arpeggio UP",
      chord_matrix_set_name: "C Major Cush Ionian",
      chord_matrix_preset_set_name: "Set 1"
    }
  }
}
