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
  @latest_modulation_schema_version 2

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
      },
      %{
        name: "modulation_schema_version",
        label: "modulation_schema_version",
        type: :int,
        min: @latest_modulation_schema_version,
        max: @latest_modulation_schema_version,
        default: @latest_modulation_schema_version
      },
      %{
        name: "modulation_profile",
        label: "modulation_profile",
        type: :enum,
        options: [
          %{label: "constant", value: "constant"},
          %{label: "pulse_pressure", value: "pulse_pressure"},
          %{label: "swell_envelope", value: "swell_envelope"},
          %{label: "pulse_swell", value: "pulse_swell"},
          %{label: "slide_saw_groove", value: "slide_saw_groove"},
          %{label: "bend_vibrato", value: "bend_vibrato"},
          %{label: "pressure_drop_slide_bloom", value: "pressure_drop_slide_bloom"},
          %{label: "rise", value: "rise"},
          %{label: "motion_stack", value: "motion_stack"}
        ],
        default: "pressure_drop_slide_bloom"
      },
      %{
        name: "base_pressure",
        label: "base_pressure",
        type: :int,
        min: 0,
        max: 127,
        default: 100
      },
      %{name: "base_slide", label: "base_slide", type: :int, min: 0, max: 127, default: 20},
      %{name: "base_bend", label: "base_bend", type: :float, min: -1.0, max: 1.0, default: 0.0},
      %{
        name: "pressure_curve",
        label: "pressure_curve",
        type: :enum,
        options: [
          %{label: "sine", value: "sine"},
          %{label: "triangle", value: "triangle"},
          %{label: "square", value: "square"}
        ],
        default: "sine"
      },
      %{
        name: "pressure_min",
        label: "pressure_min",
        type: :float,
        min: -127.0,
        max: 127.0,
        default: 30.0
      },
      %{
        name: "pressure_max",
        label: "pressure_max",
        type: :float,
        min: -127.0,
        max: 127.0,
        default: 110.0
      },
      %{
        name: "pressure_cycles_per_bar",
        label: "pressure_cycles_per_bar",
        type: :float,
        min: 0.01,
        max: 128.0,
        default: 4.0
      },
      %{
        name: "pressure_shift_mbeats",
        label: "pressure_shift_mbeats",
        type: :float,
        min: -10000.0,
        max: 10000.0,
        default: 0.0
      },
      %{
        name: "pressure_mode",
        label: "pressure_mode",
        type: :enum,
        options: [
          %{label: "add", value: "add"},
          %{label: "multiply", value: "multiply"}
        ],
        default: "add"
      },
      %{
        name: "pressure_attack_mbeats",
        label: "pressure_attack_mbeats",
        type: :float,
        min: 0.0,
        max: 4000.0,
        default: 140.0
      },
      %{
        name: "pressure_decay_mbeats",
        label: "pressure_decay_mbeats",
        type: :float,
        min: 0.0,
        max: 4000.0,
        default: 180.0
      },
      %{
        name: "pressure_release_mbeats",
        label: "pressure_release_mbeats",
        type: :float,
        min: 0.0,
        max: 4000.0,
        default: 220.0
      },
      %{
        name: "pressure_sustain_level",
        label: "pressure_sustain_level",
        type: :float,
        min: 0.0,
        max: 1.0,
        default: 0.55
      },
      %{
        name: "pressure_start_value",
        label: "pressure_start_value",
        type: :float,
        min: 0.0,
        max: 127.0,
        default: 0.0
      },
      %{
        name: "pressure_peak_value",
        label: "pressure_peak_value",
        type: :float,
        min: 0.0,
        max: 127.0,
        default: 127.0
      },
      %{
        name: "pressure_end_value",
        label: "pressure_end_value",
        type: :float,
        min: 0.0,
        max: 127.0,
        default: 0.0
      },
      %{
        name: "pressure_interpolation",
        label: "pressure_interpolation",
        type: :enum,
        options: [
          %{label: "linear", value: "linear"},
          %{label: "ease_in", value: "ease_in"},
          %{label: "ease_out", value: "ease_out"},
          %{label: "ease_in_out", value: "ease_in_out"}
        ],
        default: "ease_out"
      },
      %{
        name: "slide_curve",
        label: "slide_curve",
        type: :enum,
        options: [
          %{label: "saw_up", value: "saw_up"},
          %{label: "saw_down", value: "saw_down"}
        ],
        default: "saw_up"
      },
      %{
        name: "slide_peak_value",
        label: "slide_peak_value",
        type: :float,
        min: 0.0,
        max: 127.0,
        default: 120.0
      },
      %{
        name: "slide_baseline_value",
        label: "slide_baseline_value",
        type: :float,
        min: 0.0,
        max: 127.0,
        default: 0.0
      },
      %{
        name: "slide_cycle_length_mbeats",
        label: "slide_cycle_length_mbeats",
        type: :float,
        min: 1.0,
        max: 20000.0,
        default: 1000.0
      },
      %{
        name: "slide_sleep_duration_mbeats",
        label: "slide_sleep_duration_mbeats",
        type: :float,
        min: 0.0,
        max: 20000.0,
        default: 500.0
      },
      %{
        name: "slide_saw_duration_mbeats",
        label: "slide_saw_duration_mbeats",
        type: :float,
        min: 1.0,
        max: 20000.0,
        default: 500.0
      },
      %{
        name: "bend_curve",
        label: "bend_curve",
        type: :enum,
        options: [
          %{label: "sine", value: "sine"},
          %{label: "triangle", value: "triangle"},
          %{label: "square", value: "square"}
        ],
        default: "sine"
      },
      %{name: "bend_min", label: "bend_min", type: :float, min: -1.0, max: 1.0, default: -0.15},
      %{name: "bend_max", label: "bend_max", type: :float, min: -1.0, max: 1.0, default: 0.15},
      %{
        name: "bend_cycles_per_bar",
        label: "bend_cycles_per_bar",
        type: :float,
        min: 0.01,
        max: 128.0,
        default: 6.0
      },
      %{
        name: "bend_shift_mbeats",
        label: "bend_shift_mbeats",
        type: :float,
        min: -10000.0,
        max: 10000.0,
        default: 0.0
      },
      %{
        name: "bend_mode",
        label: "bend_mode",
        type: :enum,
        options: [
          %{label: "add", value: "add"},
          %{label: "multiply", value: "multiply"}
        ],
        default: "add"
      },
      %{
        name: "rise_target",
        label: "rise_target",
        type: :enum,
        options: [
          %{label: "pressure", value: "pressure"},
          %{label: "slide", value: "slide"},
          %{label: "both", value: "both"}
        ],
        default: "pressure"
      },
      %{
        name: "rise_start_value",
        label: "rise_start_value",
        type: :float,
        min: -127.0,
        max: 127.0,
        default: 0.0
      },
      %{
        name: "rise_end_value",
        label: "rise_end_value",
        type: :float,
        min: -127.0,
        max: 127.0,
        default: 110.0
      },
      %{
        name: "rise_span_mbeats",
        label: "rise_span_mbeats",
        type: :float,
        min: 1.0,
        max: 20000.0,
        default: 4000.0
      },
      %{
        name: "rise_shift_mbeats",
        label: "rise_shift_mbeats",
        type: :float,
        min: -10000.0,
        max: 10000.0,
        default: 0.0
      },
      %{
        name: "rise_interpolation",
        label: "rise_interpolation",
        type: :enum,
        options: [
          %{label: "linear", value: "linear"},
          %{label: "ease_in", value: "ease_in"},
          %{label: "ease_out", value: "ease_out"},
          %{label: "ease_in_out", value: "ease_in_out"}
        ],
        default: "ease_in_out"
      },
      %{
        name: "stack_intensity",
        label: "stack_intensity",
        type: :float,
        min: 0.0,
        max: 2.0,
        default: 1.0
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
        "default_microtiming" => @default_pattern.defaults.microtiming,
        "modulation_schema_version" => @latest_modulation_schema_version,
        "modulation_profile" => "pressure_drop_slide_bloom",
        "base_pressure" => 100,
        "base_slide" => 20,
        "base_bend" => 0.0,
        "pressure_curve" => "sine",
        "pressure_min" => 30.0,
        "pressure_max" => 110.0,
        "pressure_cycles_per_bar" => 4.0,
        "pressure_shift_mbeats" => 0.0,
        "pressure_mode" => "add",
        "pressure_attack_mbeats" => 140.0,
        "pressure_decay_mbeats" => 180.0,
        "pressure_release_mbeats" => 220.0,
        "pressure_sustain_level" => 0.55,
        "pressure_start_value" => 0.0,
        "pressure_peak_value" => 127.0,
        "pressure_end_value" => 0.0,
        "pressure_interpolation" => "ease_out",
        "slide_curve" => "saw_up",
        "slide_peak_value" => 120.0,
        "slide_baseline_value" => 0.0,
        "slide_cycle_length_mbeats" => 1000.0,
        "slide_sleep_duration_mbeats" => 500.0,
        "slide_saw_duration_mbeats" => 500.0,
        "bend_curve" => "sine",
        "bend_min" => -0.15,
        "bend_max" => 0.15,
        "bend_cycles_per_bar" => 6.0,
        "bend_shift_mbeats" => 0.0,
        "bend_mode" => "add",
        "rise_target" => "pressure",
        "rise_start_value" => 0.0,
        "rise_end_value" => 110.0,
        "rise_span_mbeats" => 4000.0,
        "rise_shift_mbeats" => 0.0,
        "rise_interpolation" => "ease_in_out",
        "stack_intensity" => 1.0
      },
      step_defaults
    )
  end

  @doc """
  Migrates legacy ArpSeq additional params to the latest modulation schema.
  """
  @spec upgrade_additional_params_to_latest(map()) :: map()
  def upgrade_additional_params_to_latest(additional_params) when is_map(additional_params) do
    defaults = default_additional_params()

    additional_params
    |> normalize_string_keys()
    |> migrate_legacy_additional_params(defaults)
    |> ensure_latest_schema_keys(defaults)
  end

  def upgrade_additional_params_to_latest(_additional_params), do: default_additional_params()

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
    migrated_additional_params = upgrade_additional_params_to_latest(additional_params)

    length =
      parse_positive_integer(Map.get(migrated_additional_params, "length"), defaults["length"])

    note_length_mbeats =
      parse_positive_integer(
        Map.get(migrated_additional_params, "note_length_mbeats"),
        defaults["note_length_mbeats"]
      )

    default_note =
      parse_positive_integer(
        Map.get(migrated_additional_params, "default_note"),
        defaults["default_note"]
      )

    default_microtiming =
      parse_integer(
        Map.get(migrated_additional_params, "default_microtiming"),
        defaults["default_microtiming"]
      )

    defaults_map = %{note: default_note, microtiming: default_microtiming}

    trigs =
      Enum.reduce(1..@max_supported_steps, %{}, fn step, acc ->
        active =
          parse_enum_binary(
            Map.get(migrated_additional_params, "step_#{step}_active"),
            defaults["step_#{step}_active"]
          )

        if active == "1" and step <= length do
          note =
            parse_positive_integer(
              Map.get(migrated_additional_params, "step_#{step}_note"),
              defaults["step_#{step}_note"]
            )

          microtiming =
            parse_integer(
              Map.get(migrated_additional_params, "step_#{step}_microtiming"),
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
      note_length_mbeats: note_length_mbeats,
      modulation:
        modulation_map_from_additional_params(
          migrated_additional_params,
          defaults
        )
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

  defp parse_float(value, _fallback) when is_float(value), do: value
  defp parse_float(value, _fallback) when is_integer(value), do: value * 1.0

  defp parse_float(value, fallback) do
    case Float.parse(to_string(value)) do
      {parsed, ""} -> parsed
      _ -> fallback
    end
  end

  defp parse_enum_binary(value, fallback) do
    parsed = to_string(value || "")
    if(parsed in ["0", "1"], do: parsed, else: fallback)
  end

  defp parse_enum_value(value, allowed_values, fallback) when is_list(allowed_values) do
    parsed = to_string(value || "")
    if(parsed in allowed_values, do: parsed, else: fallback)
  end

  defp modulation_map_from_additional_params(additional_params, defaults)
       when is_map(additional_params) and is_map(defaults) do
    %{
      profile:
        parse_enum_value(
          Map.get(additional_params, "modulation_profile"),
          [
            "constant",
            "pulse_pressure",
            "swell_envelope",
            "pulse_swell",
            "slide_saw_groove",
            "bend_vibrato",
            "pressure_drop_slide_bloom",
            "rise",
            "motion_stack"
          ],
          defaults["modulation_profile"]
        ),
      base_pressure:
        parse_positive_integer(
          Map.get(additional_params, "base_pressure"),
          defaults["base_pressure"]
        ),
      base_slide: parse_integer(Map.get(additional_params, "base_slide"), defaults["base_slide"]),
      base_bend: parse_float(Map.get(additional_params, "base_bend"), defaults["base_bend"]),
      pressure_curve:
        parse_enum_value(
          Map.get(additional_params, "pressure_curve"),
          ["sine", "triangle", "square"],
          defaults["pressure_curve"]
        ),
      pressure_min:
        parse_float(Map.get(additional_params, "pressure_min"), defaults["pressure_min"]),
      pressure_max:
        parse_float(Map.get(additional_params, "pressure_max"), defaults["pressure_max"]),
      pressure_cycles_per_bar:
        parse_float(
          Map.get(additional_params, "pressure_cycles_per_bar"),
          defaults["pressure_cycles_per_bar"]
        ),
      pressure_shift_mbeats:
        parse_float(
          Map.get(additional_params, "pressure_shift_mbeats"),
          defaults["pressure_shift_mbeats"]
        ),
      pressure_mode:
        parse_enum_value(
          Map.get(additional_params, "pressure_mode"),
          ["add", "multiply"],
          defaults["pressure_mode"]
        ),
      pressure_attack_mbeats:
        parse_float(
          Map.get(additional_params, "pressure_attack_mbeats"),
          defaults["pressure_attack_mbeats"]
        ),
      pressure_decay_mbeats:
        parse_float(
          Map.get(additional_params, "pressure_decay_mbeats"),
          defaults["pressure_decay_mbeats"]
        ),
      pressure_release_mbeats:
        parse_float(
          Map.get(additional_params, "pressure_release_mbeats"),
          defaults["pressure_release_mbeats"]
        ),
      pressure_sustain_level:
        parse_float(
          Map.get(additional_params, "pressure_sustain_level"),
          defaults["pressure_sustain_level"]
        ),
      pressure_start_value:
        parse_float(
          Map.get(additional_params, "pressure_start_value"),
          defaults["pressure_start_value"]
        ),
      pressure_peak_value:
        parse_float(
          Map.get(additional_params, "pressure_peak_value"),
          defaults["pressure_peak_value"]
        ),
      pressure_end_value:
        parse_float(
          Map.get(additional_params, "pressure_end_value"),
          defaults["pressure_end_value"]
        ),
      pressure_interpolation:
        parse_enum_value(
          Map.get(additional_params, "pressure_interpolation"),
          ["linear", "ease_in", "ease_out", "ease_in_out"],
          defaults["pressure_interpolation"]
        ),
      slide_curve:
        parse_enum_value(
          Map.get(additional_params, "slide_curve"),
          ["saw_up", "saw_down"],
          defaults["slide_curve"]
        ),
      slide_peak_value:
        parse_float(Map.get(additional_params, "slide_peak_value"), defaults["slide_peak_value"]),
      slide_baseline_value:
        parse_float(
          Map.get(additional_params, "slide_baseline_value"),
          defaults["slide_baseline_value"]
        ),
      slide_cycle_length_mbeats:
        parse_float(
          Map.get(additional_params, "slide_cycle_length_mbeats"),
          defaults["slide_cycle_length_mbeats"]
        ),
      slide_sleep_duration_mbeats:
        parse_float(
          Map.get(additional_params, "slide_sleep_duration_mbeats"),
          defaults["slide_sleep_duration_mbeats"]
        ),
      slide_saw_duration_mbeats:
        parse_float(
          Map.get(additional_params, "slide_saw_duration_mbeats"),
          defaults["slide_saw_duration_mbeats"]
        ),
      bend_curve:
        parse_enum_value(
          Map.get(additional_params, "bend_curve"),
          ["sine", "triangle", "square"],
          defaults["bend_curve"]
        ),
      bend_min: parse_float(Map.get(additional_params, "bend_min"), defaults["bend_min"]),
      bend_max: parse_float(Map.get(additional_params, "bend_max"), defaults["bend_max"]),
      bend_cycles_per_bar:
        parse_float(
          Map.get(additional_params, "bend_cycles_per_bar"),
          defaults["bend_cycles_per_bar"]
        ),
      bend_shift_mbeats:
        parse_float(
          Map.get(additional_params, "bend_shift_mbeats"),
          defaults["bend_shift_mbeats"]
        ),
      bend_mode:
        parse_enum_value(
          Map.get(additional_params, "bend_mode"),
          ["add", "multiply"],
          defaults["bend_mode"]
        ),
      rise_target:
        parse_enum_value(
          Map.get(additional_params, "rise_target"),
          ["pressure", "slide", "both"],
          defaults["rise_target"]
        ),
      rise_start_value:
        parse_float(Map.get(additional_params, "rise_start_value"), defaults["rise_start_value"]),
      rise_end_value:
        parse_float(Map.get(additional_params, "rise_end_value"), defaults["rise_end_value"]),
      rise_span_mbeats:
        parse_float(Map.get(additional_params, "rise_span_mbeats"), defaults["rise_span_mbeats"]),
      rise_shift_mbeats:
        parse_float(
          Map.get(additional_params, "rise_shift_mbeats"),
          defaults["rise_shift_mbeats"]
        ),
      rise_interpolation:
        parse_enum_value(
          Map.get(additional_params, "rise_interpolation"),
          ["linear", "ease_in", "ease_out", "ease_in_out"],
          defaults["rise_interpolation"]
        ),
      stack_intensity:
        parse_float(Map.get(additional_params, "stack_intensity"), defaults["stack_intensity"])
    }
  end

  defp normalize_string_keys(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {key, value}, acc ->
      normalized_key = if is_atom(key), do: Atom.to_string(key), else: to_string(key)
      Map.put(acc, normalized_key, value)
    end)
  end

  defp migrate_legacy_additional_params(additional_params, defaults)
       when is_map(additional_params) and is_map(defaults) do
    migrated =
      additional_params
      |> Map.put_new("modulation_schema_version", @latest_modulation_schema_version)
      |> Map.put_new("modulation_profile", defaults["modulation_profile"])
      |> Map.put_new(
        "base_pressure",
        Map.get(additional_params, "pressure", defaults["base_pressure"])
      )
      |> Map.put_new("base_slide", Map.get(additional_params, "slide", defaults["base_slide"]))
      |> Map.put_new("base_bend", Map.get(additional_params, "bend", defaults["base_bend"]))

    ensure_latest_schema_keys(migrated, defaults)
  end

  defp ensure_latest_schema_keys(additional_params, defaults)
       when is_map(additional_params) and is_map(defaults) do
    Enum.reduce(defaults, additional_params, fn {key, default_value}, acc ->
      Map.put_new(acc, key, default_value)
    end)
  end
end
