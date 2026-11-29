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

  @spec export_to_sample_db(map(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def export_to_sample_db(record, opts, export_opts \\ [])

  def export_to_sample_db(record, opts, export_opts)
      when is_map(record) and is_map(opts) and is_list(export_opts) do
    with {:ok, chord_matrix} <- fetch_chord_matrix(record),
         {:ok, name} <- parse_required_string(opts[:name] || opts["name"], "name"),
         {:ok, pad_sound_mbeats} <-
           parse_positive_integer(
             opts[:pad_sound_mbeats] || opts["pad_sound_mbeats"],
             "pad_sound_mbeats"
           ),
         {:ok, slice_silence_mbeats} <-
           parse_non_negative_integer(
             opts[:slice_silence_mbeats] || opts["slice_silence_mbeats"] || 0,
             "slice_silence_mbeats"
           ),
         sample <-
           build_sample_definition(
             record,
             chord_matrix,
             name,
             pad_sound_mbeats,
             slice_silence_mbeats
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

  defp build_sample_definition(record, chord_matrix, name, pad_sound_mbeats, slice_silence_mbeats) do
    sample_context =
      SampleContext.new!(%{
        bpm: chord_matrix.bpm,
        time_signature: chord_matrix.time_signature,
        frame_mbeats: chord_matrix.frame_mbeats
      })

    slice_mbeats = pad_sound_mbeats + slice_silence_mbeats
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
              entry_material_for_chord(chord_matrix, chord_spec, pad_sound_mbeats)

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

    id = generated_id(name, Map.get(record, :id))

    SampleDefinition.new!(%{
      id: id,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      folder: @default_folder,
      name: name,
      chord_matrix_id: Map.get(record, :id),
      sample_context: sample_context,
      sample_entries: entries,
      total_length_mbeats: total_length_mbeats,
      blueprint_meta: %{
        source: "chord_matrix",
        chord_matrix_id: Map.get(record, :id),
        pad_sound_mbeats: pad_sound_mbeats,
        slice_silence_mbeats: slice_silence_mbeats,
        slice_mbeats: slice_mbeats,
        total_slices: total_slices,
        traversal: "row_major"
      }
    })
  end

  defp entry_material_for_chord(chord_matrix, chord_spec, pad_sound_mbeats) do
    opts = %{
      name: "Chord Matrix Export Template",
      blueprint_id: machine_blueprint_id(chord_matrix),
      bpm: chord_matrix.bpm,
      time_signature: chord_matrix.time_signature,
      frame_mbeats: chord_matrix.frame_mbeats,
      chord_duration_mbeats: pad_sound_mbeats,
      silence_after_chord_mbeats: 0,
      blueprint_additional_params: machine_additional_params(chord_matrix),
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

  defp machine_blueprint_id(%ChordMatrix{machine: machine}) when is_map(machine) do
    Map.get(machine, :blueprint_id) || Map.get(machine, "blueprint_id") ||
      SampleBlueprint.default_blueprint_id()
  end

  defp machine_blueprint_id(_chord_matrix), do: SampleBlueprint.default_blueprint_id()

  defp machine_additional_params(%ChordMatrix{machine: machine}) when is_map(machine) do
    value = Map.get(machine, :additional_params) || Map.get(machine, "additional_params") || %{}

    if is_map(value), do: value, else: %{}
  end

  defp machine_additional_params(_chord_matrix), do: %{}

  defp generated_id(name, record_id) do
    base =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/u, "-")
      |> String.trim("-")

    suffix = System.unique_integer([:positive, :monotonic])

    case record_id do
      id when is_binary(id) and id != "" -> "#{base}-#{id}-#{suffix}"
      _ -> "#{base}-#{suffix}"
    end
  end

  defp parse_required_string(value, field) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:error, "#{field} is required"}, else: {:ok, trimmed}
  end

  defp parse_required_string(_value, field), do: {:error, "#{field} is required"}

  defp parse_positive_integer(value, _field) when is_integer(value) and value > 0,
    do: {:ok, value}

  defp parse_positive_integer(value, field) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed > 0 -> {:ok, parsed}
      _ -> {:error, "#{field} must be a positive integer"}
    end
  end

  defp parse_positive_integer(_value, field), do: {:error, "#{field} must be a positive integer"}

  defp parse_non_negative_integer(value, _field) when is_integer(value) and value >= 0,
    do: {:ok, value}

  defp parse_non_negative_integer(value, field) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed >= 0 -> {:ok, parsed}
      _ -> {:error, "#{field} must be a non-negative integer"}
    end
  end

  defp parse_non_negative_integer(_value, field),
    do: {:error, "#{field} must be a non-negative integer"}
end
