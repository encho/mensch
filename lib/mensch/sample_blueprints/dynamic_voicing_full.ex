defmodule Mensch.SampleBlueprints.DynamicVoicingFull do
  @moduledoc false

  @behaviour Mensch.SampleBlueprints.Blueprint

  alias Mensch.Machines.DynamicVoicing
  alias Mensch.Machines.DynamicVoicing.NoteModulationStrategies.DynamicVoicingEnvelopedPressure
  alias Mensch.Machines.DynamicVoicingParams
  alias Mensch.SampleEntry
  alias Mensch.SampleContext
  alias Mensch.TimelineContext

  @impl true
  def id, do: "dynamic_voicing__dynamic_voicing"

  @impl true
  def label, do: "DynamicVoicing"

  @impl true
  def additional_param_schema do
    [
      %{
        name: "direction_mode",
        label: "Direction Mode",
        type: :enum,
        default: "up",
        options: [
          %{value: "up", label: "Up"},
          %{value: "down", label: "Down"},
          %{value: "cycle_up", label: "Cycle Up"},
          %{value: "cycle_down", label: "Cycle Down"}
        ]
      },
      %{
        name: "cycle_count",
        label: "Cycle Count",
        type: :int,
        default: 1,
        min: 1,
        max: 64
      },
      %{
        name: "number_of_inversions",
        label: "Number of Inversions",
        type: :int,
        default: 4,
        min: 1,
        max: 128
      },
      %{
        name: "pressure_attack_mbeats",
        label: "Pressure Attack (mbeats)",
        type: :float,
        default: 120.0,
        min: 0.0,
        max: 4000.0,
        step: 1.0
      },
      %{
        name: "pressure_decay_mbeats",
        label: "Pressure Decay (mbeats)",
        type: :float,
        default: 280.0,
        min: 0.0,
        max: 4000.0,
        step: 1.0
      },
      %{
        name: "pressure_release_mbeats",
        label: "Pressure Release (mbeats)",
        type: :float,
        default: 120.0,
        min: 0.0,
        max: 4000.0,
        step: 1.0
      },
      %{
        name: "pressure_sustain_level",
        label: "Pressure Sustain Level",
        type: :float,
        default: 0.68,
        min: 0.0,
        max: 1.0,
        step: 0.01
      },
      %{
        name: "pressure_curve",
        label: "Pressure Curve",
        type: :enum,
        default: "sine",
        options: [
          %{value: "sine", label: "Sine"},
          %{value: "triangle", label: "Triangle"},
          %{value: "square", label: "Square"}
        ]
      },
      %{
        name: "pressure_curve_min",
        label: "Pressure Curve Min",
        type: :float,
        default: 0.0,
        min: 0.0,
        max: 127.0,
        step: 1.0
      },
      %{
        name: "pressure_curve_max",
        label: "Pressure Curve Max",
        type: :float,
        default: 0.0,
        min: 0.0,
        max: 127.0,
        step: 1.0
      },
      %{
        name: "pressure_curve_cycles_per_bar",
        label: "Pressure Curve Cycles/Bar",
        type: :float,
        default: 10.0,
        min: 0.0,
        max: 128.0,
        step: 0.1
      },
      %{
        name: "pressure_curve_shift_mbeats",
        label: "Pressure Curve Shift (mbeats)",
        type: :float,
        default: 0.0,
        min: -4000.0,
        max: 4000.0,
        step: 1.0
      },
      %{
        name: "pressure_curve_anchor",
        label: "Pressure Curve Anchor",
        type: :enum,
        default: "sample",
        options: [
          %{value: "sample", label: "Sample"},
          %{value: "chord", label: "Chord"},
          %{value: "note", label: "Note"}
        ]
      },
      %{
        name: "pressure_mode",
        label: "Pressure Mode",
        type: :enum,
        default: "add",
        options: [
          %{value: "add", label: "Add"},
          %{value: "multiply", label: "Multiply"}
        ]
      }
    ]
  end

  @impl true
  def default_additional_params do
    additional_param_schema()
    |> Enum.into(%{}, fn field -> {field.name, field.default} end)
  end

  @impl true
  def build_sample_entries(%{
        chords: chords,
        sample_context: %SampleContext{} = sample_context,
        chord_duration_mbeats: chord_duration_mbeats,
        silence_after_chord_mbeats: silence_after_chord_mbeats,
        additional_params: additional_params
      }) do
    direction_mode = Map.fetch!(additional_params, "direction_mode")
    cycle_count = Map.fetch!(additional_params, "cycle_count")
    number_of_inversions = Map.fetch!(additional_params, "number_of_inversions")

    defaults = DynamicVoicingParams.default()

    {entries, _cursor} =
      Enum.reduce(chords, {[], 0}, fn chord_spec, {acc, cursor} ->
        chord_spec = put_in(chord_spec.voicing.inversion_resolution_mode, :anchor_then_wander)

        machine =
          %DynamicVoicing{
            params: %DynamicVoicingParams{
              direction: direction_for(direction_mode, cycle_count),
              number_of_inversions: number_of_inversions,
              modulation_strategy: %DynamicVoicingEnvelopedPressure{
                defaults.modulation_strategy
                | error_prefix: "dynamic_voicing",
                  pressure_attack_mbeats: Map.fetch!(additional_params, "pressure_attack_mbeats"),
                  pressure_decay_mbeats: Map.fetch!(additional_params, "pressure_decay_mbeats"),
                  pressure_release_mbeats:
                    Map.fetch!(additional_params, "pressure_release_mbeats"),
                  pressure_sustain_level: Map.fetch!(additional_params, "pressure_sustain_level"),
                  pressure_curve:
                    pressure_curve_for(Map.fetch!(additional_params, "pressure_curve")),
                  pressure_curve_min: Map.fetch!(additional_params, "pressure_curve_min"),
                  pressure_curve_max: Map.fetch!(additional_params, "pressure_curve_max"),
                  pressure_curve_cycles_per_bar:
                    Map.fetch!(additional_params, "pressure_curve_cycles_per_bar"),
                  pressure_curve_shift_mbeats:
                    Map.fetch!(additional_params, "pressure_curve_shift_mbeats"),
                  pressure_curve_anchor:
                    pressure_curve_anchor_for(
                      Map.fetch!(additional_params, "pressure_curve_anchor")
                    ),
                  pressure_mode: pressure_mode_for(Map.fetch!(additional_params, "pressure_mode"))
              }
            }
          }

        entry = %SampleEntry{
          chord_spec: chord_spec,
          timeline_context: %TimelineContext{
            start_beat: SampleContext.mbeat_to_position(sample_context, cursor),
            duration_mbeats: chord_duration_mbeats
          },
          machine: machine
        }

        {acc ++ [entry], cursor + chord_duration_mbeats + silence_after_chord_mbeats}
      end)

    {:ok, entries}
  rescue
    error in [KeyError, ArgumentError] -> {:error, Exception.message(error)}
  end

  defp direction_for("up", _cycle_count), do: :up
  defp direction_for("down", _cycle_count), do: :down
  defp direction_for("cycle_up", cycle_count), do: {:cycle_up, cycle_count}
  defp direction_for("cycle_down", cycle_count), do: {:cycle_down, cycle_count}
  defp direction_for(_, _cycle_count), do: :up

  defp pressure_curve_for("sine"), do: :sine
  defp pressure_curve_for("triangle"), do: :triangle
  defp pressure_curve_for("square"), do: :square
  defp pressure_curve_for(_), do: :sine

  defp pressure_curve_anchor_for("sample"), do: :sample
  defp pressure_curve_anchor_for("chord"), do: :chord
  defp pressure_curve_anchor_for("note"), do: :note
  defp pressure_curve_anchor_for(_), do: :sample

  defp pressure_mode_for("add"), do: :add
  defp pressure_mode_for("multiply"), do: :multiply
  defp pressure_mode_for(_), do: :add
end
