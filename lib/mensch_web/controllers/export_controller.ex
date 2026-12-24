defmodule MenschWeb.ExportController do
  use MenschWeb, :controller

  alias Mensch.ChordMatrixFolders
  alias Mensch.MidiFile
  alias Mensch.PerformanceAssembler
  alias Mensch.SampleDb

  def mpe_report(conn, %{"index" => index_str}) do
    with {index, ""} <- Integer.parse(index_str),
         {:ok, sample} <- sample_by_index(index) do
      performance =
        PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
          total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
        )

      report = MidiFile.mpe_report(performance)
      filename = "#{download_sample_base_name(sample)}-mpe-events.txt"

      send_download(conn, {:binary, report}, filename: filename, content_type: "text/plain")
    else
      _ -> send_resp(conn, 404, "sample not found")
    end
  end

  def bitwig_mpe_midi(conn, %{"index" => index_str}) do
    with {index, ""} <- Integer.parse(index_str),
         {:ok, sample} <- sample_by_index(index) do
      performance =
        PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
          total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
        )

      midi_bytes =
        MidiFile.from_performance_bitwig(performance, sample.sample_context,
          trim_end_tick: SampleDb.sample_total_length_mbeats(sample)
        )

      filename = "#{download_sample_midi_base_name(sample)}.mid"

      send_download(conn, {:binary, midi_bytes}, filename: filename, content_type: "audio/midi")
    else
      _ -> send_resp(conn, 404, "sample not found")
    end
  end

  defp sample_by_index(index) when is_integer(index) and index >= 0 do
    case Enum.at(SampleDb.default_samples(), index) do
      %{sample_entries: _entries, sample_context: _context, name: _name} = sample -> {:ok, sample}
      _ -> :error
    end
  end

  defp sample_by_index(_index), do: :error

  defp download_sample_midi_base_name(sample) when is_map(sample) do
    {group_name, matrix_name, preset_name} =
      case Map.get(sample, :blueprint_meta) do
        %{} = meta ->
          group_id = fetch_meta_string(meta, :chord_matrix_group_id, "")

          {
            resolve_group_name(group_id),
            fetch_meta_string(meta, :chord_matrix_name, "chord_matrix"),
            fetch_meta_string(meta, :chord_matrix_preset_name, "preset")
          }

        _ ->
          {"group", "chord_matrix", "preset"}
      end

    "#{filename_component(group_name)}-#{filename_component(matrix_name)}-#{filename_component(preset_name)}"
  end

  defp download_sample_base_name(sample) when is_map(sample) do
    {matrix_name, preset_name} =
      case Map.get(sample, :blueprint_meta) do
        %{} = meta ->
          {
            fetch_meta_string(meta, :chord_matrix_name, "chord_matrix"),
            fetch_meta_string(meta, :chord_matrix_preset_name, "preset")
          }

        _ ->
          {"chord_matrix", "preset"}
      end

    "#{filename_component(matrix_name)}-#{filename_component(preset_name)}"
  end

  defp resolve_group_name(group_id) when is_binary(group_id) do
    normalized = String.trim(group_id)

    if normalized == "" do
      "group"
    else
      case ChordMatrixFolders.fetch_group(normalized) do
        {:ok, %{name: name}} when is_binary(name) and name != "" -> name
        _ -> normalized
      end
    end
  end

  defp resolve_group_name(_group_id), do: "group"

  defp fetch_meta_string(meta, key, fallback) when is_map(meta) and is_atom(key) do
    value = Map.get(meta, key) || Map.get(meta, Atom.to_string(key))

    case value do
      val when is_binary(val) ->
        trimmed = String.trim(val)
        if trimmed == "", do: fallback, else: trimmed

      _ ->
        fallback
    end
  end

  defp filename_component(value) when is_binary(value) do
    value
    |> String.trim()
    |> String.replace(~r/\s+/u, "_")
    |> String.replace(~r/[^A-Za-z0-9_\-]+/u, "")
    |> case do
      "" -> "sample"
      sanitized -> sanitized
    end
  end
end
