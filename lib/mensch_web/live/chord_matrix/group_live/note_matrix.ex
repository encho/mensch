defmodule MenschWeb.ChordMatrix.GroupLive.NoteMatrix do
  alias Mensch.PerformanceAssembler
  alias Mensch.SampleContext

  @mpe_chart_colors ["#FF7A1A", "#2FD5C8", "#75B8FF", "#B188FF", "#9BF25A", "#FF5D8F"]
  @mpe_chart_height 84

  def mpe_chart_height, do: @mpe_chart_height

  def detail_total_mbeats(frames, duration_ms, %SampleContext{} = sample_context) do
    mbeat_by_duration = SampleContext.ms_to_mbeats(sample_context, duration_ms)
    mbeat_by_frames = frames |> List.last() |> then(&if(&1, do: &1.at_mbeat, else: 0))
    max(max(mbeat_by_duration, mbeat_by_frames), 1)
  end

  def chart_grid_model(%SampleContext{} = sample_context, total_mbeats) do
    width = 600
    mbeats_per_bar = SampleContext.mbeats_per_bar(sample_context)
    mbeats_per_beat = SampleContext.mbeats_per_beat(sample_context)
    mbeats_per_subbeat = max(div(mbeats_per_beat, 4), 1)
    total_mbeats = max(total_mbeats, 1)

    %{
      subbeat_xs: chart_grid_xs(total_mbeats, mbeats_per_subbeat, width),
      beat_xs: chart_grid_xs(total_mbeats, mbeats_per_beat, width),
      bar_xs: chart_grid_xs(total_mbeats, mbeats_per_bar, width)
    }
  end

  def note_matrix_grid_model(%SampleContext{} = sample_context, total_mbeats) do
    mbeats_per_bar = SampleContext.mbeats_per_bar(sample_context)
    mbeats_per_beat = SampleContext.mbeats_per_beat(sample_context)
    mbeats_per_subbeat = max(div(mbeats_per_beat, 4), 1)
    total_mbeats = max(total_mbeats, 1)

    %{
      subbeat_pcts: timeline_pct_marks(total_mbeats, mbeats_per_subbeat),
      beat_pcts: timeline_pct_marks(total_mbeats, mbeats_per_beat),
      bar_pcts: timeline_pct_marks(total_mbeats, mbeats_per_bar)
    }
  end

  def build_mpe_chart(frames, value_key, {min_v, max_v}, color_map, total_mbeats) do
    total_mbeats = max(total_mbeats, 1)

    frames
    |> Enum.flat_map(fn frame ->
      x = max(frame.at_mbeat, 0) / total_mbeats * 600

      Enum.map(frame.notes, fn note -> {note_series_key(note), x, Map.fetch!(note, value_key)} end)
    end)
    |> Enum.group_by(fn {series_key, _x, _value} -> series_key end, fn {_series_key, x, value} ->
      {x, value}
    end)
    |> Enum.map(fn {series_key, points} ->
      %{
        series_key: series_key,
        color: Map.fetch!(color_map, series_key),
        points: chart_points(points, min_v, max_v)
      }
    end)
    |> Enum.sort_by(& &1.series_key)
  end

  def note_color_map(frames) do
    frames
    |> Enum.flat_map(& &1.notes)
    |> Enum.uniq_by(&note_series_key/1)
    |> Enum.sort_by(&note_series_key/1)
    |> Enum.with_index()
    |> Map.new(fn {note, index} ->
      {note_series_key(note), Enum.at(@mpe_chart_colors, rem(index, length(@mpe_chart_colors)))}
    end)
  end

  def build_note_matrix(frames, color_map, total_mbeats) do
    total_mbeats = max(total_mbeats, 1)

    segments =
      frames
      |> Enum.flat_map(fn frame -> Enum.map(frame.notes, &{&1, frame.at_mbeat}) end)
      |> Enum.group_by(fn {note, _at_mbeat} -> note_series_key(note) end)
      |> Enum.flat_map(fn {series_key, entries} ->
        {_channel, midi_note_number} = series_channel_note(series_key)
        sorted_entries = Enum.sort_by(entries, fn {_note, at_mbeat} -> at_mbeat end)

        sorted_entries
        |> lifecycle_segments(total_mbeats)
        |> Enum.map(fn %{
                         start_mbeat: start_mbeat,
                         end_mbeat: end_mbeat,
                         label: label,
                         note_on_velocity: note_on_velocity,
                         note_off_velocity: note_off_velocity
                       } ->
          left_pct = start_mbeat / total_mbeats * 100
          width_pct = max((end_mbeat - start_mbeat) / total_mbeats * 100, 0.5)
          mpe_overlay = segment_mpe_overlay(sorted_entries, start_mbeat, end_mbeat)
          segment_color = Map.fetch!(color_map, series_key)

          style =
            "left: #{Float.round(left_pct * 1.0, 2)}%; width: #{Float.round(width_pct * 1.0, 2)}%; background-color: #{segment_color};"

          %{
            style: style,
            midi_note: midi_note_number,
            label: label,
            mpe: mpe_overlay,
            note_on_velocity: note_on_velocity,
            note_off_velocity: note_off_velocity,
            note_on_marker_style: velocity_marker_style(segment_color, note_on_velocity),
            note_off_marker_style: velocity_marker_style(segment_color, note_off_velocity)
          }
        end)
      end)

    case segments do
      [] ->
        []

      _ ->
        rows_by_note = Enum.group_by(segments, & &1.midi_note)
        {min_note, max_note} = rows_by_note |> Map.keys() |> Enum.min_max()

        for note_number <- max_note..min_note//-1 do
          case Map.get(rows_by_note, note_number) do
            nil ->
              {note_name, octave} = PerformanceAssembler.note_name(note_number)
              %{midi_note: note_number, label: "#{note_name}#{octave}", segments: []}

            note_segments ->
              %{
                midi_note: note_number,
                label: note_segments |> hd() |> Map.fetch!(:label),
                segments:
                  Enum.map(note_segments, fn segment ->
                    %{
                      style: segment.style,
                      mpe: segment.mpe,
                      note_on_velocity: Map.get(segment, :note_on_velocity, 0),
                      note_off_velocity: Map.get(segment, :note_off_velocity, 0),
                      note_on_marker_style:
                        Map.get(
                          segment,
                          :note_on_marker_style,
                          "background-color: rgba(255, 255, 255, 0.7);"
                        ),
                      note_off_marker_style:
                        Map.get(
                          segment,
                          :note_off_marker_style,
                          "background-color: rgba(255, 255, 255, 0.7);"
                        )
                    }
                  end)
              }
          end
        end
    end
  end

  def value_range(frames) do
    values = for frame <- frames, note <- frame.notes, do: note.bend

    case Enum.min_max(values) do
      {same, same} -> {same - 0.0001, same + 0.0001}
      {min_v, max_v} -> {min_v, max_v}
    end
  end

  def pressure_slide_axis do
    %{
      min: 0,
      max: 127,
      ticks: [
        %{value: 0, label: "0"},
        %{value: 32, label: "32"},
        %{value: 64, label: "64"},
        %{value: 96, label: "96"},
        %{value: 127, label: "127"}
      ]
    }
  end

  def bend_axis({min_v, max_v}) do
    steps = 4

    ticks =
      for step_index <- 0..steps do
        value = min_v + (max_v - min_v) * (step_index / steps)
        %{value: value, label: format_bend_tick(value)}
      end

    %{min: min_v, max: max_v, ticks: ticks}
  end

  defp format_bend_tick(value) when is_number(value) do
    value
    |> Float.round(4)
    |> :erlang.float_to_binary(decimals: 4)
    |> String.replace(~r/0+$/, "")
    |> String.replace(~r/\.$/, "")
  end

  defp timeline_pct_marks(total_mbeats, step) do
    0..total_mbeats//step
    |> Enum.map(fn mbeat -> Float.round(mbeat / total_mbeats * 100, 3) end)
  end

  defp chart_grid_xs(total_mbeats, step, width) do
    0..total_mbeats//step
    |> Enum.map(fn mbeat -> Float.round(mbeat / total_mbeats * width, 2) end)
  end

  defp segment_mpe_overlay(entries, start_mbeat, end_mbeat) do
    duration = max(end_mbeat - start_mbeat, 1)

    samples =
      entries
      |> Enum.filter(fn {_note, at_mbeat} ->
        at_mbeat >= start_mbeat and at_mbeat <= end_mbeat
      end)
      |> Enum.map(fn {note, at_mbeat} ->
        %{
          at: at_mbeat,
          pressure: numeric_note_value(note, :pressure, 0),
          slide: numeric_note_value(note, :slide, 0),
          bend: numeric_note_value(note, :bend, 0)
        }
      end)

    %{
      pressure_points:
        segment_curve_points(samples, start_mbeat, duration, :pressure, {0, 127}, {4, 30}),
      slide_points:
        segment_curve_points(samples, start_mbeat, duration, :slide, {0, 127}, {36, 62}),
      bend_points: segment_curve_points(samples, start_mbeat, duration, :bend, {-1, 1}, {68, 96}),
      bend_baseline: 82
    }
  end

  defp segment_curve_points([], _start_mbeat, _duration, _key, _domain, {band_top, band_bottom}) do
    y = Float.round((band_top + band_bottom) / 2 * 1.0, 2)
    "0.0,#{y} 100.0,#{y}"
  end

  defp segment_curve_points(
         samples,
         start_mbeat,
         duration,
         key,
         {domain_min, domain_max},
         {band_top, band_bottom}
       ) do
    points =
      samples
      |> Enum.map(fn sample ->
        x = (sample.at - start_mbeat) / duration * 100

        y =
          normalize_to_band(
            Map.get(sample, key, 0),
            domain_min,
            domain_max,
            band_top,
            band_bottom
          )

        {Float.round(x * 1.0, 2), Float.round(y * 1.0, 2)}
      end)
      |> Enum.sort_by(fn {x, _y} -> x end)

    points =
      case points do
        [] ->
          []

        [{_x, y}] ->
          [{0.0, y}, {100.0, y}]

        many ->
          many
      end

    Enum.map_join(points, " ", fn {x, y} -> "#{x},#{y}" end)
  end

  defp normalize_to_band(value, domain_min, domain_max, band_top, band_bottom) do
    clamped = min(max(value, domain_min), domain_max)
    ratio = (clamped - domain_min) / max(domain_max - domain_min, 0.0001)
    band_bottom - ratio * (band_bottom - band_top)
  end

  defp numeric_note_value(note, key, default) do
    case Map.get(note, key, default) do
      value when is_integer(value) -> value * 1.0
      value when is_float(value) -> value
      _ -> default * 1.0
    end
  end

  defp lifecycle_segments(entries, total_mbeats) do
    {segments, open_segment} =
      entries
      |> Enum.sort_by(fn {_note, at_mbeat} -> at_mbeat end)
      |> Enum.reduce({[], nil}, fn {note, at_mbeat}, {acc, open} ->
        label = note_label(note)
        note_on_velocity = note_matrix_note_on_velocity(note)

        cond do
          note.note_on and is_nil(open) ->
            {acc,
             %{
               start_mbeat: at_mbeat,
               label: label,
               note_on_velocity: note_on_velocity,
               note_off_velocity: 0
             }}

          note.note_on and not is_nil(open) ->
            closed =
              open
              |> Map.put(:end_mbeat, at_mbeat)
              |> Map.put(:note_off_velocity, 0)

            {[closed | acc],
             %{
               start_mbeat: at_mbeat,
               label: label,
               note_on_velocity: note_on_velocity,
               note_off_velocity: 0
             }}

          note.note_off and not is_nil(open) ->
            closed =
              open
              |> Map.put(:end_mbeat, at_mbeat)
              |> Map.put(:note_off_velocity, note_matrix_note_off_velocity(note))

            {[closed | acc], nil}

          true ->
            {acc, open}
        end
      end)

    segments =
      if is_nil(open_segment),
        do: segments,
        else: [
          open_segment |> Map.put(:end_mbeat, total_mbeats) |> Map.put(:note_off_velocity, 0)
          | segments
        ]

    segments
    |> Enum.reverse()
    |> Enum.filter(fn segment -> segment.end_mbeat >= segment.start_mbeat end)
  end

  defp note_matrix_note_on_velocity(note) do
    note
    |> Map.get(:note_on_velocity, 0)
    |> clamp_midi_u7()
  end

  defp note_matrix_note_off_velocity(note) do
    note
    |> Map.get(:note_off_velocity, 0)
    |> clamp_midi_u7()
  end

  defp clamp_midi_u7(value) when is_integer(value), do: min(max(value, 0), 127)
  defp clamp_midi_u7(value) when is_float(value), do: value |> round() |> clamp_midi_u7()
  defp clamp_midi_u7(_value), do: 0

  defp velocity_marker_style(base_color, velocity) do
    ratio = clamp_midi_u7(velocity) / 127
    alpha = Float.round(0.35 + ratio * 0.6, 2)
    "background-color: #{color_with_alpha(base_color, alpha)};"
  end

  defp color_with_alpha(base_color, alpha) when is_binary(base_color) do
    case parse_hex_color(base_color) do
      {red, green, blue} -> "rgba(#{red}, #{green}, #{blue}, #{alpha})"
      :error -> "rgba(255, 255, 255, #{alpha})"
    end
  end

  defp parse_hex_color("#" <> hex) when byte_size(hex) == 6 do
    with {red, ""} <- Integer.parse(String.slice(hex, 0, 2), 16),
         {green, ""} <- Integer.parse(String.slice(hex, 2, 2), 16),
         {blue, ""} <- Integer.parse(String.slice(hex, 4, 2), 16) do
      {red, green, blue}
    else
      _ -> :error
    end
  end

  defp parse_hex_color(_color), do: :error

  defp note_label(note) do
    cond do
      is_atom(Map.get(note, :note_name)) and is_integer(Map.get(note, :octave)) ->
        "#{Map.get(note, :note_name)}#{Map.get(note, :octave)}"

      is_integer(Map.get(note, :midi_note)) ->
        {note_name, octave} = PerformanceAssembler.note_name(Map.get(note, :midi_note))
        "#{note_name}#{octave}"

      true ->
        "note"
    end
  end

  defp series_channel_note({channel, note, _note_instance_id}), do: {channel, note}

  defp note_series_key(note) do
    {Map.get(note, :channel, -1), Map.get(note, :midi_note, 0),
     Map.get(note, :note_instance_id, 0)}
  end

  defp chart_points(points, min_v, max_v) do
    range = max(max_v - min_v, 0.0001)

    points
    |> Enum.sort_by(fn {x, _value} -> x end)
    |> Enum.map_join(" ", fn {x, value} ->
      y = @mpe_chart_height - (value - min_v) / range * @mpe_chart_height
      "#{Float.round(x * 1.0, 1)},#{Float.round(y * 1.0, 1)}"
    end)
  end
end
