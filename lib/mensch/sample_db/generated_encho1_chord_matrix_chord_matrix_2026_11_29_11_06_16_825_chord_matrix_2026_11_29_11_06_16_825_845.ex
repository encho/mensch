defmodule Mensch.SampleDb.GeneratedEncho1ChordMatrixChordMatrix20261129110616825ChordMatrix20261129110616825845 do
  @moduledoc false

  alias Mensch.SampleContext
  alias Mensch.SampleDefinition

  @behaviour Mensch.SampleDefinition.Provider

  @spec sample(pos_integer()) :: SampleDefinition.t()
  def sample(frame_mbeats) when is_integer(frame_mbeats) and frame_mbeats > 0 do
    %SampleDefinition{
      id:
        "encho1-chord-matrix-chord-matrix-2026-11-29-11-06-16-825-chord_matrix_2026_11_29_11_06_16_825-845",
      created_at: ~U[2026-11-29 11:41:20Z],
      folder: "Generated",
      name: "encho1 Chord Matrix chord_matrix_2026_11_29_11_06_16_825",
      total_length_mbeats: 64000,
      blueprint_meta: %{
        source: "chord_matrix",
        pad_sound_mbeats: 8000,
        slice_silence_mbeats: 8000,
        slice_mbeats: 16000,
        total_slices: 4,
        chord_matrix_id: "chord_matrix_2026_11_29_11_06_16_825",
        traversal: "row_major"
      },
      sample_context:
        SampleContext.new!(%{
          bpm: 120,
          time_signature: {4, 4},
          frame_mbeats: frame_mbeats
        }),
      sample_entries: [
        %Mensch.SampleEntry{
          chord_spec: %Mensch.Harmony.ChordSpec{
            harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
              root: :a_sharp,
              quality: :maj7,
              foreign_bass: nil
            },
            octave: 2,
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
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 0, beat: 0, mbeat: 0},
            duration_mbeats: 8000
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
              inversion_resolution_mode: :per_step_centered
            },
            min_voice_count: 3,
            foreign_bass: nil
          },
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 4, beat: 0, mbeat: 0},
            duration_mbeats: 8000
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
              inversion_resolution_mode: :per_step_centered
            },
            min_voice_count: 3,
            foreign_bass: nil
          },
          timeline_context: %Mensch.TimelineContext{
            start_beat: %Mensch.BeatPosition{bar: 8, beat: 0, mbeat: 0},
            duration_mbeats: 8000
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
