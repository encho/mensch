defmodule Mensch.SampleBlueprints.ArpSeq do
  @moduledoc false

  @behaviour Mensch.SampleBlueprints.Blueprint

  alias Mensch.ArpSequencer
  alias Mensch.ArpSequencer.Pattern
  alias Mensch.Machines.ArpSeq
  alias Mensch.SampleEntry
  alias Mensch.SampleContext
  alias Mensch.TimelineContext

  @default_note_length_mbeats 250
  @default_selection_mode :voicing
  @max_supported_steps 64

  @default_pattern %Pattern{}

  @impl true
  def id, do: "arp_seq__step_sequencer"

  @impl true
  def label, do: "ArpSeq_StepSequencer"

  @impl true
  def additional_param_schema do
    base = [
      %{name: "length", label: "sequencer_length", type: :int, min: 1, max: 64, default: 16},
      %{
        name: "note_length_mbeats",
        label: "note_length_mbeats",
        type: :int,
        min: 1,
        max: 10_000,
        default: @default_note_length_mbeats
      },
      %{name: "default_note", label: "default_note", type: :int, min: 1, max: 64, default: 1},
      %{
        name: "default_microtiming",
        label: "default_microtiming_mbeats",
        type: :int,
        min: -1000,
        max: 1000,
        default: 0
      }
    ]

    step_fields =
      for step <- 1..@max_supported_steps,
          field <- [
            %{
              name: "step_#{step}_active",
              label: "step_#{step}_active",
              type: :enum,
              options: [
                %{label: "off", value: "0"},
                %{label: "on", value: "1"}
              ],
              default: if(step in [1, 5, 9, 13], do: "1", else: "0")
            },
            %{
              name: "step_#{step}_note",
              label: "step_#{step}_note",
              type: :int,
              min: 1,
              max: 64,
              default: default_step_note(step)
            },
            %{
              name: "step_#{step}_microtiming",
              label: "step_#{step}_microtiming_mbeats",
              type: :int,
              min: -1000,
              max: 1000,
              default: 0
            }
          ],
          do: field

    base ++ step_fields
  end

  @impl true
  def default_additional_params do
    active_steps = MapSet.new(Map.keys(@default_pattern.trigs))

    step_defaults =
      Enum.reduce(1..@max_supported_steps, %{}, fn step, acc ->
        step_overrides = Map.get(@default_pattern.trigs, step, %{})

        acc
        |> Map.put(
          "step_#{step}_active",
          if(MapSet.member?(active_steps, step), do: "1", else: "0")
        )
        |> Map.put("step_#{step}_note", Map.get(step_overrides, :note, 1))
        |> Map.put("step_#{step}_microtiming", 0)
      end)

    Map.merge(
      %{
        "length" => @default_pattern.length,
        "note_length_mbeats" => @default_note_length_mbeats,
        "default_note" => @default_pattern.defaults.note,
        "default_microtiming" => @default_pattern.defaults.microtiming
      },
      step_defaults
    )
  end

  @impl true
  def build_sample_entries(%{
        chords: chords,
        sample_context: %SampleContext{} = sample_context,
        chord_duration_mbeats: chord_duration_mbeats,
        silence_after_chord_mbeats: silence_after_chord_mbeats,
        additional_params: additional_params
      }) do
    sequencer = sequencer_input_from_additional_params(additional_params)

    {entries, _cursor} =
      Enum.reduce(chords, {[], 0}, fn chord_spec, {acc, cursor} ->
        entry = %SampleEntry{
          chord_spec: chord_spec,
          timeline_context: %TimelineContext{
            start_beat: SampleContext.mbeat_to_position(sample_context, cursor),
            duration_mbeats: chord_duration_mbeats
          },
          machine: %ArpSeq{sequencer: sequencer}
        }

        {acc ++ [entry], cursor + chord_duration_mbeats + silence_after_chord_mbeats}
      end)

    {:ok, entries}
  rescue
    error in [KeyError, ArgumentError] -> {:error, Exception.message(error)}
  end

  defp default_sequencer_input do
    ArpSequencer.new_pattern()
    |> ArpSequencer.to_machine_input()
  end

  defp default_step_note(1), do: 1
  defp default_step_note(5), do: 2
  defp default_step_note(9), do: 3
  defp default_step_note(13), do: 4
  defp default_step_note(_step), do: 1

  defp sequencer_input_from_additional_params(additional_params) when is_map(additional_params) do
    defaults = default_additional_params()

    length = parse_positive_integer(Map.get(additional_params, "length"), defaults["length"])

    note_length_mbeats =
      parse_positive_integer(
        Map.get(additional_params, "note_length_mbeats"),
        defaults["note_length_mbeats"]
      )

    default_note =
      parse_positive_integer(Map.get(additional_params, "default_note"), defaults["default_note"])

    default_microtiming =
      parse_integer(
        Map.get(additional_params, "default_microtiming"),
        defaults["default_microtiming"]
      )

    defaults_map = %{note: default_note, microtiming: default_microtiming}

    trigs =
      Enum.reduce(1..@max_supported_steps, %{}, fn step, acc ->
        active =
          parse_enum_binary(
            Map.get(additional_params, "step_#{step}_active"),
            defaults["step_#{step}_active"]
          )

        if active == "1" and step <= length do
          note =
            parse_positive_integer(
              Map.get(additional_params, "step_#{step}_note"),
              defaults["step_#{step}_note"]
            )

          microtiming =
            parse_integer(
              Map.get(additional_params, "step_#{step}_microtiming"),
              defaults["step_#{step}_microtiming"]
            )

          overrides =
            %{}
            |> maybe_put_override(:note, note, defaults_map.note)
            |> maybe_put_override(:microtiming, microtiming, defaults_map.microtiming)

          Map.put(acc, step, overrides)
        else
          acc
        end
      end)

    %{
      length: length,
      selection_mode: @default_selection_mode,
      defaults: defaults_map,
      trigs: trigs,
      note_length_mbeats: note_length_mbeats
    }
  end

  defp sequencer_input_from_additional_params(_additional_params), do: default_sequencer_input()

  defp maybe_put_override(overrides, _key, value, value), do: overrides
  defp maybe_put_override(overrides, key, value, _default), do: Map.put(overrides, key, value)

  defp parse_positive_integer(value, fallback) do
    case Integer.parse(to_string(value)) do
      {parsed, ""} when parsed > 0 -> parsed
      _ -> fallback
    end
  end

  defp parse_integer(value, fallback) do
    case Integer.parse(to_string(value)) do
      {parsed, ""} -> parsed
      _ -> fallback
    end
  end

  defp parse_enum_binary(value, fallback) do
    parsed = to_string(value || "")
    if(parsed in ["0", "1"], do: parsed, else: fallback)
  end
end
