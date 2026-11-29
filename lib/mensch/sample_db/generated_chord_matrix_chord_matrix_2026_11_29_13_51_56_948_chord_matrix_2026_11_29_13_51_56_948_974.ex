defmodule Mensch.SampleDb.GeneratedChordMatrixChordMatrix20261129135156948ChordMatrix20261129135156948974 do
  @moduledoc false

  alias Mensch.SampleContext
  alias Mensch.SampleDefinition

  @behaviour Mensch.SampleDefinition.Provider

  @spec sample(pos_integer()) :: SampleDefinition.t()
  def sample(frame_mbeats) when is_integer(frame_mbeats) and frame_mbeats > 0 do
    %SampleDefinition{
      id: "chord-matrix-chord-matrix-2026-11-29-13-51-56-948-chord_matrix_2026_11_29_13_51_56_948-974",
      created_at: ~U[2026-11-29 13:53:38Z],
      folder: "Generated",
      name: "Chord Matrix chord_matrix_2026_11_29_13_51_56_948",
      total_length_mbeats: 128000,
      blueprint_meta: %{
  source: "chord_matrix",
  pad_sound_mbeats: 4000,
  slice_silence_mbeats: 4000,
  slice_mbeats: 8000,
  total_slices: 16,
  chord_matrix_id: "chord_matrix_2026_11_29_13_51_56_948",
  traversal: "row_major"
},
      sample_context:
        SampleContext.new!(%{
          bpm: 120,
          time_signature: {4, 4},
          frame_mbeats: 50
        }),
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
              inversion_resolution_mode: :per_step_centered
            },
            min_voice_count: 3,
            foreign_bass: nil
          },
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 0, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 2, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 4, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 6, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 8, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 10, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 12, beat: 0, mbeat: 0},
            duration_mbeats: 4000
          },
          machine: %Mensch.Machines.Strum{
            params: %Mensch.Machines.StrumParams{
              velocity: 100,
              modulation_strategy: %Mensch.Machines.Strum.NoteModulationStrategies.StrumEnvelopedPressure{
                pressure_attack_mbeats: 120.0,
                pressure_decay_mbeats: 280.0,
                pressure_release_mbeats: 120.0,
                pressure_sustain_level: 0.68,
                slide_peak_value: 125.0,
                pressure_curve: :square,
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
      ]
    }
  end
end
