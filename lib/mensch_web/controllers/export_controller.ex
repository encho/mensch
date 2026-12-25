defmodule MenschWeb.ExportController do
  use MenschWeb, :controller

  alias Mensch.ChordMatrixFolders
  alias Mensch.MidiFile
  alias Mensch.PerformanceAssembler
  alias Mensch.SampleDb

  @set_name_separator "~"

  def group_samples_zip(conn, %{"group_id" => group_id}) do
    normalized_group_id = normalize_string(group_id)

    with {:ok, group_name} <- fetch_group_name(normalized_group_id),
         samples when is_list(samples) <- list_samples_for_group(normalized_group_id),
         false <- samples == [],
         {:ok, zip_binary} <- build_group_samples_zip(group_name, samples) do
      zip_name = "#{filename_component(group_name)}.zip"

      send_download(conn, {:binary, zip_binary},
        filename: zip_name,
        content_type: "application/zip"
      )
    else
      true -> send_resp(conn, 404, "no samples found for group")
      {:error, :group_not_found} -> send_resp(conn, 404, "group not found")
      {:error, reason} -> send_resp(conn, 500, "failed to build zip: #{inspect(reason)}")
      _ -> send_resp(conn, 400, "invalid group id")
    end
  end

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

  defp fetch_group_name(group_id) when is_binary(group_id) and group_id != "" do
    case ChordMatrixFolders.fetch_group(group_id) do
      {:ok, %{name: name}} when is_binary(name) and name != "" -> {:ok, name}
      {:ok, _group} -> {:ok, group_id}
      {:error, _reason} -> {:error, :group_not_found}
    end
  end

  defp fetch_group_name(_group_id), do: {:error, :group_not_found}

  defp list_samples_for_group(group_id) when is_binary(group_id) and group_id != "" do
    SampleDb.default_samples()
    |> Enum.filter(&(&1.chord_matrix_group_id == group_id))
  end

  defp list_samples_for_group(_group_id), do: []

  defp build_group_samples_zip(group_name, samples)
       when is_binary(group_name) and is_list(samples) do
    folder_name = filename_component(group_name)

    entries =
      Enum.map(samples, fn sample ->
        file_name = "#{download_sample_base_name(sample)}.mid"

        performance =
          PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
            total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
          )

        midi_bytes =
          MidiFile.from_performance_bitwig(performance, sample.sample_context,
            trim_end_tick: SampleDb.sample_total_length_mbeats(sample)
          )

        {String.to_charlist("#{folder_name}/#{file_name}"), midi_bytes}
      end)

    case :zip.create(~c"group_samples.zip", entries, [:memory]) do
      {:ok, {_zip_name, zip_binary}} -> {:ok, zip_binary}
      {:error, reason} -> {:error, reason}
    end
  end

  defp download_sample_midi_base_name(sample) when is_map(sample) do
    {group_name, matrix_name, preset_name} =
      case Map.get(sample, :blueprint_meta) do
        %{} = meta ->
          group_id = fetch_meta_string(meta, :chord_matrix_group_id, "")
          matrix_set_name = fetch_meta_string(meta, :chord_matrix_set_name, "")
          preset_set_name = fetch_meta_string(meta, :chord_matrix_preset_set_name, "")
          matrix_name = fetch_meta_string(meta, :chord_matrix_name, "chord_matrix")
          preset_name = fetch_meta_string(meta, :chord_matrix_preset_name, "preset")

          {
            resolve_group_name(group_id),
            prefixed_component_name(matrix_set_name, matrix_name),
            prefixed_component_name(preset_set_name, preset_name)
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
          matrix_set_name = fetch_meta_string(meta, :chord_matrix_set_name, "")
          preset_set_name = fetch_meta_string(meta, :chord_matrix_preset_set_name, "")
          matrix_name = fetch_meta_string(meta, :chord_matrix_name, "chord_matrix")
          preset_name = fetch_meta_string(meta, :chord_matrix_preset_name, "preset")

          {
            prefixed_component_name(matrix_set_name, matrix_name),
            prefixed_component_name(preset_set_name, preset_name)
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

  defp prefixed_component_name(set_name, base_name)
       when is_binary(set_name) and is_binary(base_name) do
    normalized_set_name = String.trim(set_name)
    normalized_base_name = String.trim(base_name)

    cond do
      normalized_set_name == "" and normalized_base_name == "" -> "sample"
      normalized_set_name == "" -> normalized_base_name
      normalized_base_name == "" -> normalized_set_name
      true -> normalized_set_name <> @set_name_separator <> normalized_base_name
    end
  end

  defp normalize_string(value) when is_binary(value), do: String.trim(value)
  defp normalize_string(_value), do: ""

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
    |> String.replace(~r/[^A-Za-z0-9_\-~]+/u, "")
    |> case do
      "" -> "sample"
      sanitized -> sanitized
    end
  end
end
