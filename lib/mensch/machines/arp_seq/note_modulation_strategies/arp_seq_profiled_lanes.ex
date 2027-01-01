defmodule Mensch.Machines.ArpSeq.NoteModulationStrategies.ArpSeqProfiledLanes do
  @moduledoc """
  Profile-driven note modulation strategy for ArpSeq.

  All generated modulation terms are anchored to `:note`.
  """

  alias Mensch.Machine.NoteModulationStrategy
  alias Mensch.Machine.NotePlanItem
  alias Mensch.Modulation
  alias Mensch.Modulation.Lfo
  alias Mensch.Modulation.LfoConstant
  alias Mensch.Modulation.LfoCurve
  alias Mensch.Modulation.LfoEnvelope
  alias Mensch.Modulation.LfoGroup
  alias Mensch.Modulation.LfoRamp
  alias Mensch.Modulation.LfoSaw

  @behaviour NoteModulationStrategy

  @profiles [
    :constant,
    :pulse_pressure,
    :swell_envelope,
    :pulse_swell,
    :slide_saw_groove,
    :bend_vibrato,
    :pressure_drop_slide_bloom,
    :rise,
    :motion_stack
  ]

  @known_modulation_keys [
    :profile,
    :base_pressure,
    :base_slide,
    :base_bend,
    :pressure_curve,
    :pressure_min,
    :pressure_max,
    :pressure_cycles_per_bar,
    :pressure_shift_mbeats,
    :pressure_mode,
    :pressure_attack_mbeats,
    :pressure_decay_mbeats,
    :pressure_release_mbeats,
    :pressure_sustain_level,
    :pressure_start_value,
    :pressure_peak_value,
    :pressure_end_value,
    :pressure_interpolation,
    :slide_curve,
    :slide_peak_value,
    :slide_baseline_value,
    :slide_cycle_length_mbeats,
    :slide_sleep_duration_mbeats,
    :slide_saw_duration_mbeats,
    :bend_curve,
    :bend_min,
    :bend_max,
    :bend_cycles_per_bar,
    :bend_shift_mbeats,
    :bend_mode,
    :rise_target,
    :rise_start_value,
    :rise_end_value,
    :rise_span_mbeats,
    :rise_shift_mbeats,
    :rise_interpolation,
    :stack_intensity
  ]

  @type profile ::
          :constant
          | :pulse_pressure
          | :swell_envelope
          | :pulse_swell
          | :slide_saw_groove
          | :bend_vibrato
          | :pressure_drop_slide_bloom
          | :rise
          | :motion_stack

  @type t :: %__MODULE__{
          profile: profile(),
          params: map()
        }

  defstruct profile: :pressure_drop_slide_bloom,
            params: %{}

  @spec default() :: t()
  def default do
    %__MODULE__{
      profile: :pressure_drop_slide_bloom,
      params: %{
        base_pressure: 100,
        base_slide: 20,
        base_bend: 0.0,
        pressure_curve: :sine,
        pressure_min: 30.0,
        pressure_max: 110.0,
        pressure_cycles_per_bar: 4.0,
        pressure_shift_mbeats: 0.0,
        pressure_mode: :add,
        pressure_attack_mbeats: 140.0,
        pressure_decay_mbeats: 180.0,
        pressure_release_mbeats: 220.0,
        pressure_sustain_level: 0.55,
        pressure_start_value: 0.0,
        pressure_peak_value: 127.0,
        pressure_end_value: 0.0,
        pressure_interpolation: :ease_out,
        slide_curve: :saw_up,
        slide_peak_value: 120.0,
        slide_baseline_value: 0.0,
        slide_cycle_length_mbeats: 1000.0,
        slide_sleep_duration_mbeats: 500.0,
        slide_saw_duration_mbeats: 500.0,
        bend_curve: :sine,
        bend_min: -0.15,
        bend_max: 0.15,
        bend_cycles_per_bar: 6.0,
        bend_shift_mbeats: 0.0,
        bend_mode: :add,
        rise_target: :pressure,
        rise_start_value: 0.0,
        rise_end_value: 110.0,
        rise_span_mbeats: 4000.0,
        rise_shift_mbeats: 0.0,
        rise_interpolation: :ease_in_out,
        stack_intensity: 1.0
      }
    }
  end

  @spec from_sequencer(map()) :: t()
  def from_sequencer(sequencer) when is_map(sequencer) do
    defaults = default()

    incoming_modulation =
      sequencer
      |> fetch_value(:modulation, %{})
      |> normalize_modulation_map()

    profile =
      incoming_modulation
      |> Map.get(:profile, defaults.profile)
      |> normalize_profile(defaults.profile)

    params =
      defaults.params
      |> Map.merge(incoming_modulation)
      |> normalize_params()

    %__MODULE__{profile: profile, params: params}
  end

  @impl NoteModulationStrategy
  def build_context(%__MODULE__{}, _note_plan, _render_context), do: %{}

  @impl NoteModulationStrategy
  def with_note_modulators(
        %__MODULE__{} = strategy,
        %NotePlanItem{} = note,
        _modulation_context,
        render_context
      ) do
    common = Map.fetch!(render_context, :common)
    sample_context = common.sample_context
    absolute_chord_start_mbeat = common.absolute_chord_start_mbeat

    {pressure_lane, slide_lane, bend_lane} =
      profile_lanes(strategy, note, common.chord_duration_mbeats)

    NotePlanItem.with_modulators(note, %{
      pressure_modulator: fn at_mbeat, local_elapsed_mbeats ->
        pressure_modulation =
          evaluate_lane_modulation(
            pressure_lane,
            at_mbeat,
            sample_context,
            absolute_chord_start_mbeat,
            local_elapsed_mbeats
          )

        Modulation.apply_to_pressure(
          Map.fetch!(strategy.params, :base_pressure),
          pressure_modulation,
          pressure_lane.mode
        )
      end,
      slide_modulator: fn at_mbeat, local_elapsed_mbeats ->
        slide_modulation =
          evaluate_lane_modulation(
            slide_lane,
            at_mbeat,
            sample_context,
            absolute_chord_start_mbeat,
            local_elapsed_mbeats
          )

        slide_value =
          apply_to_7bit(
            Map.fetch!(strategy.params, :base_slide),
            slide_modulation,
            slide_lane.mode
          )

        clamp_7bit(slide_value)
      end,
      bend_modulator: fn at_mbeat, local_elapsed_mbeats ->
        bend_modulation =
          evaluate_lane_modulation(
            bend_lane,
            at_mbeat,
            sample_context,
            absolute_chord_start_mbeat,
            local_elapsed_mbeats
          )

        apply_to_bend(Map.fetch!(strategy.params, :base_bend), bend_modulation, bend_lane.mode)
      end
    })
  end

  defp profile_lanes(
         %__MODULE__{profile: :constant, params: params},
         _note,
         _chord_duration_mbeats
       ) do
    {
      constant_lane(params.base_pressure, :add),
      constant_lane(params.base_slide, :add),
      constant_lane(params.base_bend, :add)
    }
  end

  defp profile_lanes(
         %__MODULE__{profile: :pulse_pressure, params: params},
         _note,
         _chord_duration_mbeats
       ) do
    {
      curve_lane(
        params.pressure_curve,
        params.pressure_min,
        params.pressure_max,
        params.pressure_cycles_per_bar,
        params.pressure_shift_mbeats,
        params.pressure_mode
      ),
      constant_lane(params.base_slide, :add),
      constant_lane(params.base_bend, :add)
    }
  end

  defp profile_lanes(
         %__MODULE__{profile: :swell_envelope, params: params},
         note,
         _chord_duration_mbeats
       ) do
    {
      envelope_lane(params, note.duration_mbeats, :add),
      constant_lane(params.base_slide, :add),
      constant_lane(params.base_bend, :add)
    }
  end

  defp profile_lanes(
         %__MODULE__{profile: :pulse_swell, params: params},
         note,
         _chord_duration_mbeats
       ) do
    {
      envelope_plus_curve_lane(params, note.duration_mbeats),
      constant_lane(params.base_slide, :add),
      constant_lane(params.base_bend, :add)
    }
  end

  defp profile_lanes(
         %__MODULE__{profile: :slide_saw_groove, params: params},
         _note,
         _chord_duration_mbeats
       ) do
    {
      constant_lane(params.base_pressure, :add),
      saw_lane(params),
      constant_lane(params.base_bend, :add)
    }
  end

  defp profile_lanes(
         %__MODULE__{profile: :bend_vibrato, params: params},
         _note,
         _chord_duration_mbeats
       ) do
    {
      constant_lane(params.base_pressure, :add),
      constant_lane(params.base_slide, :add),
      bend_curve_lane(params)
    }
  end

  defp profile_lanes(
         %__MODULE__{profile: :pressure_drop_slide_bloom, params: params},
         note,
         _chord_duration_mbeats
       ) do
    {
      pressure_drop_with_multiplicative_sine_lane(params, note.duration_mbeats),
      slide_attack_decay_with_multiplicative_sine_lane(params, note.duration_mbeats),
      constant_lane(params.base_bend, :add)
    }
  end

  defp profile_lanes(%__MODULE__{profile: :rise, params: params}, _note, chord_duration_mbeats) do
    rise_lane = ramp_lane(params, chord_duration_mbeats)

    case params.rise_target do
      :pressure ->
        {rise_lane, constant_lane(params.base_slide, :add), constant_lane(params.base_bend, :add)}

      :slide ->
        {constant_lane(params.base_pressure, :add), rise_lane,
         constant_lane(params.base_bend, :add)}

      :both ->
        {rise_lane, rise_lane, constant_lane(params.base_bend, :add)}
    end
  end

  defp profile_lanes(
         %__MODULE__{profile: :motion_stack, params: params},
         note,
         _chord_duration_mbeats
       ) do
    intensity = params.stack_intensity

    stacked_pressure =
      envelope_plus_curve_lane(
        %{
          params
          | pressure_min: params.pressure_min * intensity,
            pressure_max: params.pressure_max * intensity
        },
        note.duration_mbeats
      )

    stacked_slide =
      saw_lane(%{
        params
        | slide_peak_value: params.slide_peak_value * intensity
      })

    stacked_bend =
      bend_curve_lane(%{
        params
        | bend_min: params.bend_min * intensity,
          bend_max: params.bend_max * intensity
      })

    {stacked_pressure, stacked_slide, stacked_bend}
  end

  defp constant_lane(value, mode) do
    Modulation.normalize_lfo_pressure!(
      %{lfo: %LfoConstant{value: value}, mode: mode},
      "arp_seq constant lane"
    )
  end

  defp curve_lane(curve, min_value, max_value, cycles_per_bar, shift_mbeats, mode) do
    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoCurve{
          curve: curve,
          min_value: min_value,
          max_value: max_value,
          cycles_per_bar: cycles_per_bar,
          shift_mbeats: shift_mbeats,
          anchor: :note
        },
        mode: mode
      },
      "arp_seq curve lane"
    )
  end

  defp envelope_lane(params, note_duration_mbeats, mode) do
    {attack, decay, release, hold} = fit_envelope_to_note(params, note_duration_mbeats)

    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoEnvelope{
          start_value: params.pressure_start_value,
          peak_value: params.pressure_peak_value,
          sustain_value: params.pressure_sustain_level * 127.0,
          end_value: params.pressure_end_value,
          attack_mbeats: attack,
          decay_mbeats: decay,
          hold_mbeats: hold,
          release_mbeats: release,
          interpolation_function: params.pressure_interpolation,
          shift_mbeats: 0.0,
          anchor: :note
        },
        mode: mode
      },
      "arp_seq envelope lane"
    )
  end

  defp envelope_plus_curve_lane(params, note_duration_mbeats) do
    {attack, decay, release, hold} = fit_envelope_to_note(params, note_duration_mbeats)

    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoGroup{
          initial: %LfoEnvelope{
            start_value: params.pressure_start_value,
            peak_value: params.pressure_peak_value,
            sustain_value: params.pressure_sustain_level * 127.0,
            end_value: params.pressure_end_value,
            attack_mbeats: attack,
            decay_mbeats: decay,
            hold_mbeats: hold,
            release_mbeats: release,
            interpolation_function: params.pressure_interpolation,
            shift_mbeats: 0.0,
            anchor: :note
          },
          operations: [
            {:add,
             %LfoCurve{
               curve: params.pressure_curve,
               min_value: params.pressure_min,
               max_value: params.pressure_max,
               cycles_per_bar: params.pressure_cycles_per_bar,
               shift_mbeats: params.pressure_shift_mbeats,
               anchor: :note
             }}
          ]
        },
        mode: params.pressure_mode
      },
      "arp_seq pulse_swell lane"
    )
  end

  defp saw_lane(params) do
    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoSaw{
          curve: params.slide_curve,
          peak_value: params.slide_peak_value,
          baseline_value: params.slide_baseline_value,
          cycle_length_in_mbeats: params.slide_cycle_length_mbeats,
          shift_mbeats: 0.0,
          sleep_duration_mbeats: params.slide_sleep_duration_mbeats,
          anchor: :note,
          saw_duration_mbeats: params.slide_saw_duration_mbeats
        },
        mode: :add
      },
      "arp_seq saw lane"
    )
  end

  defp bend_curve_lane(params) do
    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoCurve{
          curve: params.bend_curve,
          min_value: params.bend_min,
          max_value: params.bend_max,
          cycles_per_bar: params.bend_cycles_per_bar,
          shift_mbeats: params.bend_shift_mbeats,
          anchor: :note
        },
        mode: params.bend_mode
      },
      "arp_seq bend curve lane"
    )
  end

  defp ramp_lane(params, chord_duration_mbeats) do
    span = min(params.rise_span_mbeats, chord_duration_mbeats * 1.0)

    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoRamp{
          start_value: params.rise_start_value,
          end_value: params.rise_end_value,
          interpolation_function: params.rise_interpolation,
          span_mbeats: max(span, 1.0),
          shift_mbeats: params.rise_shift_mbeats,
          anchor: :note
        },
        mode: :add
      },
      "arp_seq rise lane"
    )
  end

  defp pressure_drop_with_multiplicative_sine_lane(params, note_duration_mbeats) do
    {attack, decay, release, hold} = fit_segments(note_duration_mbeats, 0.0, 440.0, 320.0)

    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoGroup{
          initial: %LfoEnvelope{
            start_value: 32.0,
            peak_value: 32.0,
            sustain_value: -18.0,
            end_value: -42.0,
            attack_mbeats: attack,
            decay_mbeats: decay,
            hold_mbeats: hold,
            release_mbeats: release,
            interpolation_function: :ease_out,
            shift_mbeats: 0.0,
            anchor: :note
          },
          operations: [
            {:multiply,
             %LfoCurve{
               curve: :sine,
               min_value: 0.85,
               max_value: 1.15,
               cycles_per_bar: max(params.pressure_cycles_per_bar, 0.5),
               shift_mbeats: params.pressure_shift_mbeats,
               anchor: :note
             }}
          ]
        },
        mode: :add
      },
      "arp_seq pressure_drop_slide_bloom pressure lane"
    )
  end

  defp slide_attack_decay_with_multiplicative_sine_lane(params, note_duration_mbeats) do
    {attack, decay, release, hold} = fit_segments(note_duration_mbeats, 180.0, 520.0, 260.0)

    Modulation.normalize_lfo_pressure!(
      %{
        lfo: %LfoGroup{
          initial: %LfoEnvelope{
            start_value: 0.0,
            peak_value: 90.0,
            sustain_value: 25.0,
            end_value: 0.0,
            attack_mbeats: attack,
            decay_mbeats: decay,
            hold_mbeats: hold,
            release_mbeats: release,
            interpolation_function: :ease_in_out,
            shift_mbeats: 0.0,
            anchor: :note
          },
          operations: [
            {:multiply,
             %LfoCurve{
               curve: :sine,
               min_value: 0.75,
               max_value: 1.25,
               cycles_per_bar: max(params.bend_cycles_per_bar, 0.5),
               shift_mbeats: params.bend_shift_mbeats,
               anchor: :note
             }}
          ]
        },
        mode: :add
      },
      "arp_seq pressure_drop_slide_bloom slide lane"
    )
  end

  defp fit_envelope_to_note(params, note_duration_mbeats) do
    total_requested =
      params.pressure_attack_mbeats +
        params.pressure_decay_mbeats +
        params.pressure_release_mbeats

    note_duration = max(note_duration_mbeats * 1.0, 1.0)

    if total_requested <= note_duration do
      hold = note_duration - total_requested

      {params.pressure_attack_mbeats, params.pressure_decay_mbeats,
       params.pressure_release_mbeats, hold}
    else
      scale = note_duration / total_requested

      attack = params.pressure_attack_mbeats * scale
      decay = params.pressure_decay_mbeats * scale
      release = params.pressure_release_mbeats * scale
      {attack, decay, release, 0.0}
    end
  end

  defp fit_segments(note_duration_mbeats, attack_mbeats, decay_mbeats, release_mbeats) do
    total_requested = attack_mbeats + decay_mbeats + release_mbeats
    note_duration = max(note_duration_mbeats * 1.0, 1.0)

    if total_requested <= note_duration do
      hold = note_duration - total_requested
      {attack_mbeats, decay_mbeats, release_mbeats, hold}
    else
      scale = note_duration / total_requested
      {attack_mbeats * scale, decay_mbeats * scale, release_mbeats * scale, 0.0}
    end
  end

  defp normalize_modulation_map(map) when is_map(map) do
    map
    |> Enum.reduce(%{}, fn {key, value}, acc ->
      case known_modulation_key(key) do
        nil -> acc
        normalized_key -> Map.put(acc, normalized_key, value)
      end
    end)
  end

  defp normalize_modulation_map(_), do: %{}

  defp normalize_params(params) when is_map(params) do
    %{
      base_pressure: normalize_int(fetch_value(params, :base_pressure, 100), 0, 127),
      base_slide: normalize_int(fetch_value(params, :base_slide, 0), 0, 127),
      base_bend: normalize_float(fetch_value(params, :base_bend, 0.0), -1.0, 1.0),
      pressure_curve:
        normalize_curve(
          fetch_value(params, :pressure_curve, :sine),
          [:sine, :triangle, :square],
          :sine
        ),
      pressure_min: normalize_float(fetch_value(params, :pressure_min, 30.0), -127.0, 127.0),
      pressure_max: normalize_float(fetch_value(params, :pressure_max, 110.0), -127.0, 127.0),
      pressure_cycles_per_bar:
        normalize_float(fetch_value(params, :pressure_cycles_per_bar, 4.0), 0.01, 128.0),
      pressure_shift_mbeats:
        normalize_float(fetch_value(params, :pressure_shift_mbeats, 0.0), -10000.0, 10000.0),
      pressure_mode: normalize_mode(fetch_value(params, :pressure_mode, :add), :add),
      pressure_attack_mbeats:
        normalize_float(fetch_value(params, :pressure_attack_mbeats, 140.0), 0.0, 4000.0),
      pressure_decay_mbeats:
        normalize_float(fetch_value(params, :pressure_decay_mbeats, 180.0), 0.0, 4000.0),
      pressure_release_mbeats:
        normalize_float(fetch_value(params, :pressure_release_mbeats, 220.0), 0.0, 4000.0),
      pressure_sustain_level:
        normalize_float(fetch_value(params, :pressure_sustain_level, 0.55), 0.0, 1.0),
      pressure_start_value:
        normalize_float(fetch_value(params, :pressure_start_value, 0.0), 0.0, 127.0),
      pressure_peak_value:
        normalize_float(fetch_value(params, :pressure_peak_value, 127.0), 0.0, 127.0),
      pressure_end_value:
        normalize_float(fetch_value(params, :pressure_end_value, 0.0), 0.0, 127.0),
      pressure_interpolation:
        normalize_curve(
          fetch_value(params, :pressure_interpolation, :ease_out),
          [:linear, :ease_in, :ease_out, :ease_in_out],
          :ease_out
        ),
      slide_curve:
        normalize_curve(fetch_value(params, :slide_curve, :saw_up), [:saw_up, :saw_down], :saw_up),
      slide_peak_value:
        normalize_float(fetch_value(params, :slide_peak_value, 120.0), 0.0, 127.0),
      slide_baseline_value:
        normalize_float(fetch_value(params, :slide_baseline_value, 0.0), 0.0, 127.0),
      slide_cycle_length_mbeats:
        normalize_float(fetch_value(params, :slide_cycle_length_mbeats, 1000.0), 1.0, 20000.0),
      slide_sleep_duration_mbeats:
        normalize_float(fetch_value(params, :slide_sleep_duration_mbeats, 500.0), 0.0, 20000.0),
      slide_saw_duration_mbeats:
        normalize_float(fetch_value(params, :slide_saw_duration_mbeats, 500.0), 1.0, 20000.0),
      bend_curve:
        normalize_curve(
          fetch_value(params, :bend_curve, :sine),
          [:sine, :triangle, :square],
          :sine
        ),
      bend_min: normalize_float(fetch_value(params, :bend_min, -0.15), -1.0, 1.0),
      bend_max: normalize_float(fetch_value(params, :bend_max, 0.15), -1.0, 1.0),
      bend_cycles_per_bar:
        normalize_float(fetch_value(params, :bend_cycles_per_bar, 6.0), 0.01, 128.0),
      bend_shift_mbeats:
        normalize_float(fetch_value(params, :bend_shift_mbeats, 0.0), -10000.0, 10000.0),
      bend_mode: normalize_mode(fetch_value(params, :bend_mode, :add), :add),
      rise_target:
        normalize_curve(
          fetch_value(params, :rise_target, :pressure),
          [:pressure, :slide, :both],
          :pressure
        ),
      rise_start_value:
        normalize_float(fetch_value(params, :rise_start_value, 0.0), -127.0, 127.0),
      rise_end_value: normalize_float(fetch_value(params, :rise_end_value, 110.0), -127.0, 127.0),
      rise_span_mbeats:
        normalize_float(fetch_value(params, :rise_span_mbeats, 4000.0), 1.0, 20000.0),
      rise_shift_mbeats:
        normalize_float(fetch_value(params, :rise_shift_mbeats, 0.0), -10000.0, 10000.0),
      rise_interpolation:
        normalize_curve(
          fetch_value(params, :rise_interpolation, :ease_in_out),
          [:linear, :ease_in, :ease_out, :ease_in_out],
          :ease_in_out
        ),
      stack_intensity: normalize_float(fetch_value(params, :stack_intensity, 1.0), 0.0, 2.0)
    }
    |> ensure_saw_phase_window()
    |> ensure_min_max_order(:pressure_min, :pressure_max)
    |> ensure_min_max_order(:bend_min, :bend_max)
  end

  defp normalize_profile(value, fallback) do
    normalized =
      value
      |> to_string()
      |> String.trim()
      |> String.downcase()

    case normalized do
      "constant" -> :constant
      "pulse_pressure" -> :pulse_pressure
      "swell_envelope" -> :swell_envelope
      "pulse_swell" -> :pulse_swell
      "slide_saw_groove" -> :slide_saw_groove
      "bend_vibrato" -> :bend_vibrato
      "pressure_drop_slide_bloom" -> :pressure_drop_slide_bloom
      "rise" -> :rise
      "motion_stack" -> :motion_stack
      _ -> fallback
    end
    |> then(fn profile -> if profile in @profiles, do: profile, else: fallback end)
  end

  defp normalize_mode(value, fallback) do
    case value |> to_string() |> String.trim() |> String.downcase() do
      "add" -> :add
      "multiply" -> :multiply
      _ -> fallback
    end
  end

  defp normalize_curve(value, allowed, fallback) do
    normalized_value =
      value
      |> to_string()
      |> String.trim()
      |> String.downcase()

    case Enum.find(allowed, fn allowed_value ->
           Atom.to_string(allowed_value) == normalized_value
         end) do
      nil -> fallback
      matched -> matched
    end
  end

  defp known_modulation_key(key) when is_atom(key) and key in @known_modulation_keys, do: key

  defp known_modulation_key(key) do
    normalized = key |> to_string() |> String.trim()

    Enum.find(@known_modulation_keys, fn allowed_key ->
      Atom.to_string(allowed_key) == normalized
    end)
  end

  defp fetch_value(map, key, fallback) when is_map(map) do
    atom_value = Map.get(map, key)
    string_value = Map.get(map, Atom.to_string(key))

    case {atom_value, string_value} do
      {nil, nil} -> fallback
      {nil, value} -> value
      {value, _} -> value
    end
  end

  defp normalize_int(value, min_value, max_value) do
    value
    |> to_string()
    |> Integer.parse()
    |> case do
      {parsed, ""} -> parsed
      _ when is_integer(value) -> value
      _ -> min_value
    end
    |> max(min_value)
    |> min(max_value)
  end

  defp normalize_float(value, min_value, max_value) do
    parsed =
      cond do
        is_float(value) ->
          value

        is_integer(value) ->
          value * 1.0

        true ->
          case Float.parse(to_string(value)) do
            {float_value, ""} -> float_value
            _ -> min_value
          end
      end

    parsed
    |> max(min_value)
    |> min(max_value)
  end

  defp ensure_saw_phase_window(params) do
    total = params.slide_sleep_duration_mbeats + params.slide_saw_duration_mbeats

    if total <= params.slide_cycle_length_mbeats do
      params
    else
      adjusted_saw =
        max(params.slide_cycle_length_mbeats - params.slide_sleep_duration_mbeats, 1.0)

      %{params | slide_saw_duration_mbeats: adjusted_saw}
    end
  end

  defp ensure_min_max_order(params, min_key, max_key) do
    min_value = Map.fetch!(params, min_key)
    max_value = Map.fetch!(params, max_key)

    if min_value <= max_value do
      params
    else
      params
      |> Map.put(min_key, max_value)
      |> Map.put(max_key, min_value)
    end
  end

  defp evaluate_lane_modulation(
         %{lfo: lfo},
         at_mbeat,
         sample_context,
         absolute_chord_start_mbeat,
         local_elapsed_mbeats
       ) do
    Lfo.evaluate(lfo, at_mbeat, sample_context, absolute_chord_start_mbeat, local_elapsed_mbeats)
  end

  defp apply_to_7bit(baseline, modulation_value, :add), do: baseline + modulation_value
  defp apply_to_7bit(baseline, modulation_value, :multiply), do: baseline * (1 + modulation_value)

  defp apply_to_bend(baseline_bend, modulation_value, :add),
    do: clamp_bend(baseline_bend + modulation_value)

  defp apply_to_bend(baseline_bend, modulation_value, :multiply),
    do: clamp_bend(baseline_bend * (1 + modulation_value))

  defp clamp_7bit(value), do: value |> round() |> max(0) |> min(127)
  defp clamp_bend(value), do: value |> max(-1.0) |> min(1.0)
end
