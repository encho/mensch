defmodule Mensch.ChordMatrixSampleExporter do
  @moduledoc """
  Exports a chord matrix as a persisted sample record in `db/samples/data`.

  Exported samples use equal slices across the full matrix grid.
  Unassigned pads consume full silent slices by reserving timeline space.
  """

  alias Mensch.Harmony.ChordMatrix
  alias Mensch.SampleBlueprint
  alias Mensch.SampleContext
  alias Mensch.SampleDefinition
  alias Mensch.SampleEntry
  alias Mensch.TimelineContext

  @default_folder "Generated"
  @default_bpm 120
  @default_frame_mbeats 50
  @default_time_signature {4, 4}

  @spec export_to_sample_db(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def export_to_sample_db(record, opts, export_opts \\ [])

  def export_to_sample_db(record, opts, export_opts)
      when is_map(record) and is_map(opts) and is_list(export_opts) do
    with {:ok, chord_matrix} <- fetch_chord_matrix(record),
         {:ok, preset} <- resolve_export_preset(chord_matrix, opts),
         name <- derived_sample_name(record, preset),
         sample <-
           build_sample_definition(
             record,
             chord_matrix,
             name,
             preset,
             opts
           ),
         {:ok, result} <-
           SampleBlueprint.export_sample_definition_to_sample_db(
             sample,
             Keyword.put(export_opts, :preserve_frame_mbeats, true)
           ) do
      {:ok, result}
    end
  end

  def export_to_sample_db(_record, _opts, _export_opts), do: {:error, :invalid_params}

  defp build_sample_definition(record, chord_matrix, name, preset, opts) do
    transport = export_transport(opts)

    sample_context =
      SampleContext.new!(%{
        bpm: transport.bpm,
        time_signature: transport.time_signature,
        frame_mbeats: transport.frame_mbeats
      })

    pad_sound_mbeats = preset.pad_sound_mbeats
    pad_silence_mbeats = preset.pad_silence_mbeats
    slice_mbeats = preset_slice_mbeats(preset)
    slice_silence_mbeats = pad_silence_mbeats
    total_slices = chord_matrix.number_rows * chord_matrix.number_columns
    total_length_mbeats = total_slices * slice_mbeats

    entries =
      chord_matrix
      |> row_major_pad_stream()
      |> Enum.with_index()
      |> Enum.reduce([], fn {{_row, _column, assignment}, index}, acc ->
        case assignment do
          %{chord_spec: chord_spec} ->
            timeline_context =
              TimelineContext.new!(%{
                start_beat: SampleContext.mbeat_to_position(sample_context, index * slice_mbeats),
                duration_mbeats: pad_sound_mbeats
              })

            %{chord_spec: built_chord_spec, machine: machine} =
              entry_material_for_chord(
                transport,
                preset,
                chord_spec,
                pad_sound_mbeats,
                pad_silence_mbeats
              )

            entry =
              SampleEntry.new!(%{
                chord_spec: built_chord_spec,
                timeline_context: timeline_context,
                machine: machine
              })

            acc ++ [entry]

          _ ->
            acc
        end
      end)

    id = generated_id(record, preset, opts)

    matrix_name =
      case Map.get(record, :name) do
        value when is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: "Chord Matrix", else: trimmed

        _ ->
          "Chord Matrix"
      end

    preset_name =
      case Map.get(preset, :name) do
        value when is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: Map.get(preset, :id, "preset"), else: trimmed

        _ ->
          Map.get(preset, :id, "preset")
      end

    set_name = export_set_name(opts)
    preset_set_name = export_preset_set_name(opts)

    SampleDefinition.new!(%{
      id: id,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      folder: @default_folder,
      name: name,
      chord_matrix_group_id: export_group_id(opts),
      chord_matrix_id: Map.get(record, :id),
      chord_matrix_preset_id: preset.id,
      sample_context: sample_context,
      sample_entries: entries,
      total_length_mbeats: total_length_mbeats,
      blueprint_meta: %{
        source: "chord_matrix",
        chord_matrix_group_id: export_group_id(opts),
        chord_matrix_id: Map.get(record, :id),
        chord_matrix_preset_id: preset.id,
        chord_matrix_set_name: set_name,
        chord_matrix_preset_set_name: preset_set_name,
        chord_matrix_name: matrix_name,
        chord_matrix_preset_name: preset_name,
        pad_sound_mbeats: pad_sound_mbeats,
        slice_silence_mbeats: slice_silence_mbeats,
        slice_mbeats: slice_mbeats,
        total_slices: total_slices,
        traversal: "row_major"
      }
    })
  end

  defp entry_material_for_chord(
         transport,
         preset,
         chord_spec,
         pad_sound_mbeats,
         pad_silence_mbeats
       )
       when is_map(transport) do
    opts = %{
      name: "Chord Matrix Export Template",
      blueprint_id: machine_blueprint_id(preset),
      bpm: transport.bpm,
      time_signature: transport.time_signature,
      frame_mbeats: transport.frame_mbeats,
      chord_duration_mbeats: pad_sound_mbeats,
      silence_after_chord_mbeats: pad_silence_mbeats,
      blueprint_additional_params: machine_additional_params(preset),
      chord: chord_spec
    }

    case SampleBlueprint.materialize_single_entry(opts) do
      {:ok, %{sample_entry: sample_entry}} ->
        %{chord_spec: sample_entry.chord_spec, machine: sample_entry.machine}

      {:error, reason} ->
        raise ArgumentError, "failed to build matrix export entry: #{reason}"
    end
  end

  defp row_major_pad_stream(%ChordMatrix{} = chord_matrix) do
    for row <- 0..(chord_matrix.number_rows - 1),
        column <- 0..(chord_matrix.number_columns - 1) do
      {row, column, ChordMatrix.assignment_at(chord_matrix, row, column)}
    end
  end

  defp fetch_chord_matrix(record) do
    case Map.get(record, :chord_matrix) do
      %ChordMatrix{} = chord_matrix -> {:ok, chord_matrix}
      _ -> {:error, :invalid_record}
    end
  end

  defp machine_blueprint_id(%{machine: machine}) when is_map(machine) do
    Map.get(machine, :blueprint_id) || Map.get(machine, "blueprint_id") ||
      SampleBlueprint.default_blueprint_id()
  end

  defp machine_blueprint_id(_preset), do: SampleBlueprint.default_blueprint_id()

  defp machine_additional_params(%{machine: machine}) when is_map(machine) do
    value = Map.get(machine, :additional_params) || Map.get(machine, "additional_params") || %{}

    if is_map(value), do: value, else: %{}
  end

  defp machine_additional_params(_preset), do: %{}

  defp export_transport(opts) when is_map(opts) do
    %{
      bpm: parse_bpm(opts[:bpm] || opts["bpm"]),
      frame_mbeats: parse_frame_mbeats(opts[:frame_mbeats] || opts["frame_mbeats"]),
      time_signature: parse_time_signature(opts[:time_signature] || opts["time_signature"])
    }
  end

  defp export_transport(_opts) do
    %{
      bpm: @default_bpm,
      frame_mbeats: @default_frame_mbeats,
      time_signature: @default_time_signature
    }
  end

  defp parse_bpm(value) when is_integer(value) and value > 0, do: value
  defp parse_bpm(_value), do: @default_bpm

  defp parse_frame_mbeats(value)
       when is_integer(value) and value > 0 and rem(1000, value) == 0,
       do: value

  defp parse_frame_mbeats(_value), do: @default_frame_mbeats

  defp parse_time_signature({num, den})
       when is_integer(num) and num > 0 and is_integer(den) and den > 0,
       do: {num, den}

  defp parse_time_signature(_value), do: @default_time_signature

  defp resolve_export_preset(%ChordMatrix{} = chord_matrix, opts) when is_map(opts) do
    case opts[:preset] || opts["preset"] do
      %{} = preset ->
        normalize_export_preset(preset)

      nil ->
        resolve_export_preset_id(chord_matrix, opts[:preset_id] || opts["preset_id"])

      _ ->
        {:error, :preset_not_found}
    end
  end

  defp resolve_export_preset(_chord_matrix, _opts), do: {:error, :preset_not_found}

  defp resolve_export_preset_id(%ChordMatrix{} = chord_matrix, nil) do
    ChordMatrix.active_preset(chord_matrix)
  end

  defp resolve_export_preset_id(%ChordMatrix{} = chord_matrix, preset_id)
       when is_binary(preset_id) do
    normalized = String.trim(preset_id)

    case Enum.find(chord_matrix.presets, &(&1.id == normalized)) do
      nil -> {:error, :preset_not_found}
      preset -> {:ok, preset}
    end
  end

  defp resolve_export_preset_id(_chord_matrix, _preset_id), do: {:error, :preset_not_found}

  defp normalize_export_preset(%{} = preset) do
    with id when is_binary(id) and id != "" <- preset[:id] || preset["id"],
         name when is_binary(name) and name != "" <- preset[:name] || preset["name"],
         pad_sound_mbeats when is_integer(pad_sound_mbeats) and pad_sound_mbeats > 0 <-
           preset[:pad_sound_mbeats] || preset["pad_sound_mbeats"],
         pad_silence_mbeats
         when is_integer(pad_silence_mbeats) and pad_silence_mbeats >= 0 <-
           preset[:pad_silence_mbeats] || preset["pad_silence_mbeats"] ||
             0,
         machine when is_map(machine) <- preset[:machine] || preset["machine"] do
      {:ok,
       %{
         id: String.trim(id),
         name: String.trim(name),
         pad_sound_mbeats: pad_sound_mbeats,
         pad_silence_mbeats: pad_silence_mbeats,
         machine: machine
       }}
    else
      _ -> {:error, :preset_not_found}
    end
  end

  defp export_group_id(opts) do
    case opts[:group_id] || opts["group_id"] do
      value when is_binary(value) ->
        trimmed = String.trim(value)
        if trimmed == "", do: nil, else: trimmed

      _ ->
        nil
    end
  end

  defp export_set_name(opts) do
    case opts[:set_name] || opts["set_name"] do
      value when is_binary(value) ->
        trimmed = String.trim(value)
        if trimmed == "", do: nil, else: trimmed

      _ ->
        nil
    end
  end

  defp export_preset_set_name(opts) do
    case opts[:preset_set_name] || opts["preset_set_name"] do
      value when is_binary(value) ->
        trimmed = String.trim(value)
        if trimmed == "", do: nil, else: trimmed

      _ ->
        nil
    end
  end

  defp preset_slice_mbeats(preset) do
    sound_mbeats =
      case preset[:pad_sound_mbeats] || preset["pad_sound_mbeats"] do
        value when is_integer(value) and value > 0 -> value
        _ -> 4000
      end

    silence_mbeats =
      case preset[:pad_silence_mbeats] || preset["pad_silence_mbeats"] do
        value when is_integer(value) and value >= 0 -> value
        _ -> 0
      end

    sound_mbeats + silence_mbeats
  end

  defp generated_id(record, preset, opts)
       when is_map(record) and is_map(preset) and is_map(opts) do
    group_id =
      case export_group_id(opts) do
        id when is_binary(id) and id != "" -> id
        _ -> "nogroup"
      end

    matrix_id =
      case Map.get(record, :id) do
        id when is_binary(id) and id != "" -> id
        _ -> "nomatrix"
      end

    preset_id =
      case Map.get(preset, :id) do
        id when is_binary(id) and id != "" -> id
        _ -> "nopreset"
      end

    "#{group_id}_#{matrix_id}_#{preset_id}"
  end

  defp derived_sample_name(record, preset) do
    matrix_name =
      case Map.get(record, :name) do
        value when is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: "Chord Matrix", else: trimmed

        _ ->
          "Chord Matrix"
      end

    preset_name =
      case Map.get(preset, :name) do
        value when is_binary(value) ->
          trimmed = String.trim(value)
          if trimmed == "", do: Map.get(preset, :id, "preset"), else: trimmed

        _ ->
          Map.get(preset, :id, "preset")
      end

    "#{matrix_name} - #{preset_name}"
  end
end
