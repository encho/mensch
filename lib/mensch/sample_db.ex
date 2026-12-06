defmodule Mensch.SampleDb do
  @moduledoc """
  File-backed sample definition storage.

  Samples are persisted as Elixir terms under
  `lib/mensch/db/samples/data` by default.
  """

  alias Mensch.SampleContext
  alias Mensch.SampleDefinition
  alias Mensch.SampleEntry
  alias Mensch.TimelineContext

  @type sample_record :: %{
          version: pos_integer(),
          id: String.t(),
          inserted_at: String.t(),
          updated_at: String.t(),
          sample: SampleDefinition.t()
        }

  @current_version 1
  @default_frame_mbeats 50

  @doc "Returns sample total length in mbeats, honoring optional `:total_length_bars` or `:total_length_mbeats`."
  @spec sample_total_length_mbeats(SampleDefinition.t()) :: non_neg_integer()
  def sample_total_length_mbeats(
        %SampleDefinition{
          sample_entries: entries,
          sample_context: %SampleContext{} = sample_context
        } =
          sample
      )
      when is_list(entries) do
    natural_end_mbeat = natural_sample_end_mbeat(entries, sample_context)

    configured_total_mbeats =
      case Map.get(sample, :total_length_mbeats) do
        value when is_integer(value) and value >= 0 -> value
        _ -> configured_total_mbeats_from_bars(sample, sample_context)
      end

    max(natural_end_mbeat, configured_total_mbeats)
  end

  def sample_total_length_mbeats(_sample), do: 0

  @doc "Persists a sample definition by id, writing to `<id>.exs` in samples storage."
  @spec save_sample_definition(SampleDefinition.t()) :: {:ok, map()} | {:error, String.t()}
  def save_sample_definition(%SampleDefinition{} = sample) do
    with {:ok, validated_sample} <- SampleDefinition.new(Map.from_struct(sample)),
         :ok <- validate_persisted_sample_links(validated_sample),
         {:ok, normalized_id} <- normalize_non_empty(validated_sample.id, "sample_id") do
      storage_dir()
      |> ensure_storage_dir!()

      now = now_iso8601()

      inserted_at =
        case fetch_sample(normalized_id) do
          {:ok, existing} -> existing.inserted_at
          _ -> now
        end

      sample = with_normalized_total_length(validated_sample)

      record = %{
        version: @current_version,
        id: normalized_id,
        inserted_at: inserted_at,
        updated_at: now,
        sample: sample
      }

      file_path = sample_path(normalized_id)

      with :ok <- write_term_file(file_path, record) do
        {:ok, %{id: normalized_id, file: file_path, record: record, sample: sample}}
      else
        {:error, reason} -> {:error, inspect(reason)}
      end
    end
  end

  @doc "Fetches a persisted sample record by id."
  @spec fetch_sample(String.t()) :: {:ok, sample_record()} | {:error, term()}
  def fetch_sample(id) when is_binary(id) do
    path = sample_path(id)

    if File.exists?(path) do
      case read_term_file(path) do
        {:ok, %{} = record} -> normalize_loaded_record(id, record)
        {:ok, _other} -> {:error, :invalid_sample_format}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :not_found}
    end
  end

  def fetch_sample(_id), do: {:error, :invalid_params}

  @doc "Returns all persisted samples for selection in the UI."
  @spec default_samples() :: [SampleDefinition.t()]
  def default_samples do
    storage_dir()
    |> ensure_storage_dir!()

    storage_dir()
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".exs"))
    |> Enum.map(fn filename ->
      id = Path.rootname(filename)

      case fetch_sample(id) do
        {:ok, record} -> with_normalized_total_length(record.sample)
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(
      fn sample ->
        case sample.created_at do
          %DateTime{} = created_at -> DateTime.to_unix(created_at, :microsecond)
          _ -> 0
        end
      end,
      :desc
    )
  end

  @doc "Returns all samples generated from a specific chord matrix id."
  @spec list_samples_for_chord_matrix(String.t()) :: [SampleDefinition.t()]
  def list_samples_for_chord_matrix(chord_matrix_id) when is_binary(chord_matrix_id) do
    normalized_id = String.trim(chord_matrix_id)

    default_samples()
    |> Enum.filter(&(&1.chord_matrix_id == normalized_id))
  end

  def list_samples_for_chord_matrix(_chord_matrix_id), do: []

  @doc "Returns all samples generated from a specific chord matrix preset."
  @spec list_samples_for_chord_matrix_preset(String.t(), String.t()) :: [SampleDefinition.t()]
  def list_samples_for_chord_matrix_preset(chord_matrix_id, chord_matrix_preset_id)
      when is_binary(chord_matrix_id) and is_binary(chord_matrix_preset_id) do
    normalized_matrix_id = String.trim(chord_matrix_id)
    normalized_preset_id = String.trim(chord_matrix_preset_id)

    default_samples()
    |> Enum.filter(
      &(&1.chord_matrix_id == normalized_matrix_id and
          &1.chord_matrix_preset_id == normalized_preset_id)
    )
  end

  def list_samples_for_chord_matrix_preset(_chord_matrix_id, _chord_matrix_preset_id), do: []

  @doc "Returns true when the chord matrix has at least one generated sample."
  @spec has_samples_for_chord_matrix?(String.t()) :: boolean()
  def has_samples_for_chord_matrix?(chord_matrix_id) when is_binary(chord_matrix_id) do
    list_samples_for_chord_matrix(chord_matrix_id) != []
  end

  def has_samples_for_chord_matrix?(_chord_matrix_id), do: false

  @doc "Returns true when the chord matrix preset already has at least one generated sample."
  @spec has_sample_for_chord_matrix_preset?(String.t(), String.t()) :: boolean()
  def has_sample_for_chord_matrix_preset?(chord_matrix_id, chord_matrix_preset_id)
      when is_binary(chord_matrix_id) and is_binary(chord_matrix_preset_id) do
    list_samples_for_chord_matrix_preset(chord_matrix_id, chord_matrix_preset_id) != []
  end

  def has_sample_for_chord_matrix_preset?(_chord_matrix_id, _chord_matrix_preset_id), do: false

  @doc "Returns default context used by ad hoc single-chord rendering."
  @spec default_sample_context() :: SampleContext.t()
  def default_sample_context do
    case Enum.at(default_samples(), 0) do
      %SampleDefinition{sample_context: %SampleContext{} = sample_context} ->
        sample_context

      _ ->
        SampleContext.new!(%{
          bpm: 120,
          time_signature: {4, 4},
          frame_mbeats: @default_frame_mbeats
        })
    end
  end

  @doc "Returns entries from the first sample if present, otherwise an empty list."
  @spec default_sample_entries() :: [SampleEntry.t()]
  def default_sample_entries do
    case Enum.at(default_samples(), 0) do
      %SampleDefinition{sample_entries: sample_entries} when is_list(sample_entries) ->
        sample_entries

      _ ->
        []
    end
  end

  @doc "Deletes a persisted sample record by id."
  @spec delete_sample(String.t()) :: :ok | {:error, term()}
  def delete_sample(sample_id) when is_binary(sample_id) do
    with {:ok, normalized_id} <- normalize_non_empty(sample_id, "sample_id") do
      path = sample_path(normalized_id)

      case File.rm(path) do
        :ok -> :ok
        {:error, :enoent} -> {:error, :not_found}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  def delete_sample(_sample_id), do: {:error, :invalid_params}

  defp normalize_loaded_record(id, %{} = record) do
    with {:ok, version} <- fetch_required_field(record, :version),
         {:ok, stored_id} <- fetch_required_field(record, :id),
         true <- is_binary(stored_id),
         true <- stored_id == id,
         {:ok, inserted_at} <- fetch_required_field(record, :inserted_at),
         true <- is_binary(inserted_at),
         {:ok, updated_at} <- fetch_required_field(record, :updated_at),
         true <- is_binary(updated_at),
         {:ok, sample_value} <- fetch_required_field(record, :sample),
         {:ok, sample} <- normalize_sample(sample_value),
         :ok <- validate_persisted_sample_links(sample) do
      {:ok,
       %{
         version: version,
         id: stored_id,
         inserted_at: inserted_at,
         updated_at: updated_at,
         sample: sample
       }}
    else
      false -> {:error, :invalid_sample_format}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_sample(%SampleDefinition{} = sample_definition),
    do: sample_definition |> Map.from_struct() |> SampleDefinition.new()

  defp normalize_sample(_), do: {:error, :invalid_sample}

  defp validate_persisted_sample_links(%SampleDefinition{} = sample) do
    with {:ok, _chord_matrix_id} <-
           normalize_non_empty(sample.chord_matrix_id || "", "chord_matrix_id"),
         {:ok, _chord_matrix_preset_id} <-
           normalize_non_empty(sample.chord_matrix_preset_id || "", "chord_matrix_preset_id"),
         :ok <- validate_optional_group_id(sample.chord_matrix_group_id) do
      :ok
    end
  end

  defp validate_optional_group_id(nil), do: :ok

  defp validate_optional_group_id(value) when is_binary(value) do
    case normalize_non_empty(value, "chord_matrix_group_id") do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp validate_optional_group_id(_value), do: {:error, "chord_matrix_group_id is required"}

  defp fetch_required_field(record, key) when is_map(record) and is_atom(key) do
    if Map.has_key?(record, key) do
      {:ok, Map.fetch!(record, key)}
    else
      {:error, {:missing_required_field, key}}
    end
  end

  defp with_normalized_total_length(%SampleDefinition{} = sample) do
    %SampleDefinition{sample | total_length_mbeats: sample_total_length_mbeats(sample)}
  end

  defp configured_total_mbeats_from_bars(
         %SampleDefinition{} = sample,
         %SampleContext{} = sample_context
       ) do
    case sample.total_length_bars do
      value when is_integer(value) and value >= 0 ->
        value * SampleContext.mbeats_per_bar(sample_context)

      _ ->
        0
    end
  end

  defp natural_sample_end_mbeat(entries, %SampleContext{} = sample_context) do
    entries
    |> Enum.map(fn %SampleEntry{timeline_context: timeline_context} ->
      TimelineContext.end_mbeat(timeline_context, sample_context)
    end)
    |> Enum.max(fn -> 0 end)
  end

  defp normalize_non_empty(value, field_name) when is_binary(value) do
    trimmed = String.trim(value)

    if trimmed == "" do
      {:error, "#{field_name} is required"}
    else
      {:ok, trimmed}
    end
  end

  defp write_term_file(path, term) do
    tmp_path = path <> ".tmp"

    content =
      inspect(term,
        pretty: true,
        limit: :infinity,
        printable_limit: :infinity,
        width: 100,
        charlists: :as_lists
      )

    with :ok <- File.write(tmp_path, IO.iodata_to_binary(content) <> "\n"),
         :ok <- File.rename(tmp_path, path) do
      :ok
    end
  end

  defp read_term_file(path) do
    try do
      {term, _binding} = Code.eval_file(path)
      {:ok, term}
    rescue
      error -> {:error, {:parse_error, Exception.message(error)}}
    end
  end

  defp ensure_storage_dir!(dir) do
    File.mkdir_p!(dir)
    dir
  end

  defp sample_path(id), do: Path.join(storage_dir(), id <> ".exs")

  defp storage_dir do
    Application.get_env(
      :mensch,
      :samples_dir,
      Path.expand("lib/mensch/db/samples/data", File.cwd!())
    )
  end

  defp now_iso8601 do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
  end
end
