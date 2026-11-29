defmodule Mensch.SampleDb.GeneratedChordMatrixChordMatrix20261129134539924ChordMatrix20261129134539924934 do
  @moduledoc false

  alias Mensch.SampleContext
  alias Mensch.SampleDefinition

  @behaviour Mensch.SampleDefinition.Provider

  @spec sample(pos_integer()) :: SampleDefinition.t()
  def sample(frame_mbeats) when is_integer(frame_mbeats) and frame_mbeats > 0 do
    %SampleDefinition{
      id:
        "chord-matrix-chord-matrix-2026-11-29-13-45-39-924-chord_matrix_2026_11_29_13_45_39_924-934",
      created_at: ~U[2026-11-29 13:46:04Z],
      folder: "Generated",
      name: "Chord Matrix chord_matrix_2026_11_29_13_45_39_924",
      total_length_mbeats: 64000,
      blueprint_meta: %{
        source: "chord_matrix",
        pad_sound_mbeats: 4000,
        slice_silence_mbeats: 0,
        slice_mbeats: 4000,
        total_slices: 16,
        chord_matrix_id: "chord_matrix_2026_11_29_13_45_39_924",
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
              root: :g,
              quality: :min_maj7,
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
            min_voice_count: 4,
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
              root: :a,
              quality: :half_dim,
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
            min_voice_count: 4,
            foreign_bass: nil
          },
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 1, beat: 0, mbeat: 0},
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
              root: :b_flat,
              quality: :maj7_sharp5,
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
            min_voice_count: 4,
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
              root: :c,
              quality: :min7,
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
            min_voice_count: 4,
            foreign_bass: nil
          },
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 3, beat: 0, mbeat: 0},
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
              quality: :dom7,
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
            min_voice_count: 4,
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
              root: :e_flat,
              quality: :maj7,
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
            min_voice_count: 4,
            foreign_bass: nil
          },
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 5, beat: 0, mbeat: 0},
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
              root: :f_sharp,
              quality: :dim7,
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
            min_voice_count: 4,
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
        }
      ]
    }
  end
end
