defmodule Mensch.ChordMatrixFolders do
  @moduledoc """
  File-backed groups for organizing chord matrices on the listing page.

  This module intentionally keeps behavior simple: groups only organize matrix IDs,
  without any harmony compatibility checks.
  """

  alias Mensch.ChordMatrices
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordSpec

  @type folder_record :: %{
          version: pos_integer(),
          id: String.t(),
          name: String.t(),
          matrix_ids: [String.t()],
          leader_matrix_id: String.t() | nil,
          validity: %{
            status: :unknown | :valid | :invalid,
            checked_at: String.t() | nil,
            invalid_matrix_ids: [String.t()]
          },
          inserted_at: String.t(),
          updated_at: String.t()
        }

  @current_version 1

  @spec list_folders() :: [folder_record()]
  def list_folders do
    storage_dir()
    |> ensure_storage_dir!()

    storage_dir()
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".exs"))
    |> Enum.map(fn filename ->
      id = Path.rootname(filename)

      case fetch_folder(id) do
        {:ok, folder} -> folder
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.updated_at, :desc)
  end

  @spec fetch_folder(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def fetch_folder(id) when is_binary(id) do
    path = folder_path(id)

    if File.exists?(path) do
      case read_term_file(path) do
        {:ok, %{} = record} -> normalize_loaded_folder(id, record)
        {:ok, _other} -> {:error, :invalid_folder_format}
        {:error, reason} -> {:error, reason}
      end
    else
      {:error, :not_found}
    end
  end

  @spec create_folder(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def create_folder(name) do
    with {:ok, normalized_name} <- parse_required_string(name),
         false <- folder_name_taken?(normalized_name) do
      ensure_storage_dir!(storage_dir())

      id = unique_id()
      now = now_iso8601()

      folder = %{
        version: @current_version,
        id: id,
        name: normalized_name,
        matrix_ids: [],
        leader_matrix_id: nil,
        validity: default_validity(),
        inserted_at: now,
        updated_at: now
      }

      with :ok <- write_term_file(folder_path(id), folder) do
        {:ok, folder}
      end
    else
      true -> {:error, :folder_name_taken}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec add_matrix_to_folder(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def add_matrix_to_folder(folder_id, matrix_id)
      when is_binary(folder_id) and is_binary(matrix_id) do
    with {:ok, folder} <- fetch_folder(folder_id),
         {:ok, _matrix} <- ChordMatrices.fetch_chord_matrix(matrix_id),
         false <- matrix_in_any_folder?(matrix_id),
         false <- matrix_id in folder.matrix_ids do
      updated_matrix_ids = folder.matrix_ids ++ [matrix_id]

      updated = %{
        folder
        | matrix_ids: updated_matrix_ids,
          leader_matrix_id:
            normalize_leader_matrix_id(updated_matrix_ids, folder.leader_matrix_id),
          validity: default_validity(),
          updated_at: now_iso8601()
      }

      persist_folder(updated)
    else
      true -> {:error, :matrix_already_grouped}
      {:error, reason} -> {:error, reason}
    end
  end

  def add_matrix_to_folder(_folder_id, _matrix_id), do: {:error, :invalid_params}

  @spec remove_matrix_from_folder(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_matrix_from_folder(folder_id, matrix_id)
      when is_binary(folder_id) and is_binary(matrix_id) do
    with {:ok, folder} <- fetch_folder(folder_id),
         true <- matrix_id in folder.matrix_ids,
         :ok <- ChordMatrices.delete_chord_matrix(matrix_id) do
      updated_matrix_ids = Enum.reject(folder.matrix_ids, &(&1 == matrix_id))

      updated = %{
        folder
        | matrix_ids: updated_matrix_ids,
          leader_matrix_id:
            normalize_leader_matrix_id(updated_matrix_ids, folder.leader_matrix_id),
          validity: default_validity(),
          updated_at: now_iso8601()
      }

      persist_folder(updated)
    else
      false -> {:error, :matrix_not_in_folder}
      {:error, reason} -> {:error, reason}
    end
  end

  def remove_matrix_from_folder(_folder_id, _matrix_id), do: {:error, :invalid_params}

  @spec set_folder_leader(String.t(), String.t()) :: {:error, :leader_is_automatic}
  def set_folder_leader(_folder_id, _matrix_id), do: {:error, :leader_is_automatic}

  @spec set_group_leader(String.t(), String.t()) :: {:error, :leader_is_automatic}
  def set_group_leader(_group_id, _matrix_id), do: {:error, :leader_is_automatic}

  @spec create_group(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def create_group(name), do: create_folder(name)

  @spec add_matrix_to_group(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def add_matrix_to_group(group_id, matrix_id), do: add_matrix_to_folder(group_id, matrix_id)

  @spec create_matrix_for_group(String.t(), integer(), integer()) ::
          {:ok, %{group: folder_record(), matrix: map(), mode: :leader | :clone}}
          | {:error, term()}
  def create_matrix_for_group(group_id, default_rows, default_columns)
      when is_binary(group_id) and is_integer(default_rows) and is_integer(default_columns) do
    with {:ok, group} <- fetch_folder(group_id) do
      if group.matrix_ids == [] do
        with {:ok, matrix_record} <-
               ChordMatrices.create_chord_matrix(default_rows, default_columns),
             {:ok, updated_group} <- add_matrix_to_group(group_id, matrix_record.id) do
          {:ok, %{group: updated_group, matrix: matrix_record, mode: :leader}}
        end
      else
        leader_matrix_id = List.first(group.matrix_ids)

        with true <- is_binary(leader_matrix_id) and String.trim(leader_matrix_id) != "",
             {:ok, matrix_record} <- ChordMatrices.clone_chord_matrix(leader_matrix_id),
             {:ok, updated_group} <- add_matrix_to_group(group_id, matrix_record.id) do
          {:ok, %{group: updated_group, matrix: matrix_record, mode: :clone}}
        else
          false -> {:error, :leader_missing}
          {:error, reason} -> {:error, reason}
        end
      end
    end
  end

  def create_matrix_for_group(_group_id, _default_rows, _default_columns),
    do: {:error, :invalid_params}

  @spec remove_matrix_from_group(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_matrix_from_group(group_id, matrix_id),
    do: remove_matrix_from_folder(group_id, matrix_id)

  @spec list_groups() :: [folder_record()]
  def list_groups, do: list_folders()

  @spec recalculate_group_validity(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def recalculate_group_validity(group_id) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id) do
      validity = calculate_group_validity(group)

      updated = %{
        group
        | validity: validity,
          updated_at: now_iso8601()
      }

      persist_folder(updated)
    end
  end

  def recalculate_group_validity(_group_id), do: {:error, :invalid_params}

  @spec nonconforming_pads_against_leader(String.t(), ChordMatrix.t()) ::
          {:ok, MapSet.t({non_neg_integer(), non_neg_integer()})} | {:error, term()}
  def nonconforming_pads_against_leader(matrix_id, %ChordMatrix{} = chord_matrix)
      when is_binary(matrix_id) do
    case find_group_by_matrix_id(matrix_id) do
      {:ok, group} ->
        leader_id = List.first(group.matrix_ids)

        cond do
          is_nil(leader_id) ->
            {:ok, MapSet.new()}

          leader_id == matrix_id ->
            {:ok, MapSet.new()}

          true ->
            with {:ok, leader_record} <- ChordMatrices.fetch_chord_matrix(leader_id) do
              {:ok, nonconforming_positions(leader_record.chord_matrix, chord_matrix)}
            end
        end

      {:error, :not_found} ->
        {:ok, MapSet.new()}
    end
  end

  def nonconforming_pads_against_leader(_matrix_id, _chord_matrix), do: {:error, :invalid_params}

  @spec nonconforming_pad_expectations_against_leader(String.t(), ChordMatrix.t()) ::
          {:ok, %{optional({non_neg_integer(), non_neg_integer()}) => String.t()}}
          | {:error, term()}
  def nonconforming_pad_expectations_against_leader(matrix_id, %ChordMatrix{} = chord_matrix)
      when is_binary(matrix_id) do
    case find_group_by_matrix_id(matrix_id) do
      {:ok, group} ->
        leader_id = List.first(group.matrix_ids)

        cond do
          is_nil(leader_id) ->
            {:ok, %{}}

          leader_id == matrix_id ->
            {:ok, %{}}

          true ->
            with {:ok, leader_record} <- ChordMatrices.fetch_chord_matrix(leader_id) do
              {:ok, nonconforming_expectations(leader_record.chord_matrix, chord_matrix)}
            end
        end

      {:error, :not_found} ->
        {:ok, %{}}
    end
  end

  def nonconforming_pad_expectations_against_leader(_matrix_id, _chord_matrix),
    do: {:error, :invalid_params}

  @spec purge_ungrouped_matrices() :: {:ok, [String.t()]} | {:error, term()}
  def purge_ungrouped_matrices do
    grouped_ids = grouped_matrix_ids()

    ungrouped_ids =
      ChordMatrices.list_chord_matrices()
      |> Enum.map(& &1.id)
      |> Enum.reject(&MapSet.member?(grouped_ids, &1))

    Enum.reduce_while(ungrouped_ids, {:ok, []}, fn matrix_id, {:ok, acc} ->
      case ChordMatrices.delete_chord_matrix(matrix_id) do
        :ok -> {:cont, {:ok, [matrix_id | acc]}}
        {:error, reason} -> {:halt, {:error, {matrix_id, reason}}}
      end
    end)
    |> case do
      {:ok, removed_ids} -> {:ok, Enum.reverse(removed_ids)}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec grouped_matrix_ids() :: MapSet.t(String.t())
  def grouped_matrix_ids do
    list_folders()
    |> Enum.flat_map(& &1.matrix_ids)
    |> MapSet.new()
  end

  defp matrix_in_any_folder?(matrix_id) when is_binary(matrix_id) do
    grouped_matrix_ids()
    |> MapSet.member?(matrix_id)
  end

  defp folder_name_taken?(name) when is_binary(name) do
    list_folders()
    |> Enum.any?(fn folder -> String.downcase(folder.name) == String.downcase(name) end)
  end

  defp normalize_loaded_folder(id, %{} = record) do
    with {:ok, version} <- fetch_required_field(record, :version),
         {:ok, stored_id} <- fetch_required_field(record, :id),
         true <- is_binary(stored_id) and stored_id == id,
         {:ok, name} <- fetch_required_field(record, :name),
         true <- is_binary(name) and String.trim(name) != "",
         {:ok, matrix_ids} <- fetch_required_field(record, :matrix_ids),
         true <- is_list(matrix_ids),
         true <- Enum.all?(matrix_ids, &is_binary/1),
         {:ok, leader_matrix_id} <- fetch_optional_leader(record),
         {:ok, validity} <- fetch_optional_validity(record),
         {:ok, inserted_at} <- fetch_required_field(record, :inserted_at),
         true <- is_binary(inserted_at),
         {:ok, updated_at} <- fetch_required_field(record, :updated_at),
         true <- is_binary(updated_at) do
      {:ok,
       %{
         version: version,
         id: stored_id,
         name: String.trim(name),
         matrix_ids: matrix_ids,
         leader_matrix_id: normalize_leader_matrix_id(matrix_ids, leader_matrix_id),
         validity: validity,
         inserted_at: inserted_at,
         updated_at: updated_at
       }}
    else
      false -> {:error, :invalid_folder_format}
      {:error, reason} -> {:error, reason}
    end
  end

  defp fetch_required_field(record, key) when is_map(record) and is_atom(key) do
    if Map.has_key?(record, key) do
      {:ok, Map.fetch!(record, key)}
    else
      {:error, {:missing_required_field, key}}
    end
  end

  defp fetch_optional_leader(record) when is_map(record) do
    cond do
      not Map.has_key?(record, :leader_matrix_id) ->
        {:ok, nil}

      true ->
        value = Map.get(record, :leader_matrix_id)

        case value do
          nil -> {:ok, nil}
          "" -> {:ok, nil}
          binary when is_binary(binary) -> {:ok, binary}
          _ -> {:error, :invalid_folder_format}
        end
    end
  end

  defp fetch_optional_validity(record) when is_map(record) do
    validity = Map.get(record, :validity, default_validity())

    case validity do
      %{status: status, checked_at: checked_at, invalid_matrix_ids: invalid_matrix_ids}
      when status in [:unknown, :valid, :invalid] and
             (is_nil(checked_at) or is_binary(checked_at)) and is_list(invalid_matrix_ids) ->
        if Enum.all?(invalid_matrix_ids, &is_binary/1) do
          {:ok, validity}
        else
          {:error, :invalid_folder_format}
        end

      _ ->
        {:error, :invalid_folder_format}
    end
  end

  defp persist_folder(%{} = folder) do
    with :ok <- write_term_file(folder_path(folder.id), folder) do
      {:ok, folder}
    end
  end

  defp parse_required_string(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:error, :name_required}, else: {:ok, trimmed}
  end

  defp parse_required_string(_value), do: {:error, :name_required}

  defp default_validity do
    %{status: :unknown, checked_at: nil, invalid_matrix_ids: []}
  end

  defp normalize_leader_matrix_id(matrix_ids, _leader_matrix_id) when is_list(matrix_ids) do
    List.first(matrix_ids)
  end

  defp calculate_group_validity(%{matrix_ids: []}) do
    default_validity()
  end

  defp calculate_group_validity(%{matrix_ids: [leader_id | other_ids]}) do
    now = now_iso8601()

    case ChordMatrices.fetch_chord_matrix(leader_id) do
      {:ok, leader_record} ->
        invalid_matrix_ids =
          Enum.filter(other_ids, fn matrix_id ->
            case ChordMatrices.fetch_chord_matrix(matrix_id) do
              {:ok, matrix_record} ->
                not matrix_consistent_with_leader?(
                  leader_record.chord_matrix,
                  matrix_record.chord_matrix
                )

              {:error, _reason} ->
                true
            end
          end)

        if invalid_matrix_ids == [] do
          %{status: :valid, checked_at: now, invalid_matrix_ids: []}
        else
          %{status: :invalid, checked_at: now, invalid_matrix_ids: invalid_matrix_ids}
        end

      {:error, _reason} ->
        %{status: :invalid, checked_at: now, invalid_matrix_ids: other_ids}
    end
  end

  defp matrix_consistent_with_leader?(%ChordMatrix{} = leader, %ChordMatrix{} = candidate) do
    if leader.number_rows != candidate.number_rows or
         leader.number_columns != candidate.number_columns do
      false
    else
      all_positions =
        for row <- 0..(leader.number_rows - 1),
            col <- 0..(leader.number_columns - 1),
            do: {row, col}

      Enum.all?(all_positions, fn {row, col} ->
        leader_assignment = ChordMatrix.assignment_at(leader, row, col)
        candidate_assignment = ChordMatrix.assignment_at(candidate, row, col)

        assignment_essence(leader_assignment) == assignment_essence(candidate_assignment)
      end)
    end
  end

  defp assignment_essence(nil), do: nil

  defp assignment_essence(%{chord_spec: %ChordSpec{} = spec}) do
    {
      ChordSpec.root(spec),
      ChordSpec.quality(spec),
      spec.harmonic_identity.foreign_bass
    }
  end

  defp assignment_essence(_assignment), do: :invalid_assignment

  defp nonconforming_positions(%ChordMatrix{} = leader, %ChordMatrix{} = candidate) do
    all_candidate_positions =
      for row <- 0..(candidate.number_rows - 1),
          col <- 0..(candidate.number_columns - 1),
          do: {row, col}

    if leader.number_rows != candidate.number_rows or
         leader.number_columns != candidate.number_columns do
      MapSet.new(all_candidate_positions)
    else
      all_candidate_positions
      |> Enum.reduce(MapSet.new(), fn {row, col}, acc ->
        leader_assignment = ChordMatrix.assignment_at(leader, row, col)
        candidate_assignment = ChordMatrix.assignment_at(candidate, row, col)

        if assignment_essence(leader_assignment) == assignment_essence(candidate_assignment) do
          acc
        else
          MapSet.put(acc, {row, col})
        end
      end)
    end
  end

  defp nonconforming_expectations(%ChordMatrix{} = leader, %ChordMatrix{} = candidate) do
    all_candidate_positions =
      for row <- 0..(candidate.number_rows - 1),
          col <- 0..(candidate.number_columns - 1),
          do: {row, col}

    all_candidate_positions
    |> Enum.reduce(%{}, fn {row, col}, acc ->
      leader_assignment =
        if row < leader.number_rows and col < leader.number_columns do
          ChordMatrix.assignment_at(leader, row, col)
        else
          nil
        end

      candidate_assignment = ChordMatrix.assignment_at(candidate, row, col)

      if assignment_essence(leader_assignment) == assignment_essence(candidate_assignment) do
        acc
      else
        Map.put(acc, {row, col}, expected_assignment_label(leader_assignment))
      end
    end)
  end

  defp expected_assignment_label(nil), do: "Empty"

  defp expected_assignment_label(%{chord_spec: %ChordSpec{} = chord_spec}) do
    ChordSpec.symbol_label(chord_spec)
  end

  defp expected_assignment_label(_assignment), do: "Invalid"

  defp find_group_by_matrix_id(matrix_id) when is_binary(matrix_id) do
    list_folders()
    |> Enum.find(fn group -> matrix_id in group.matrix_ids end)
    |> case do
      nil -> {:error, :not_found}
      group -> {:ok, group}
    end
  end

  defp unique_id do
    timestamp =
      DateTime.utc_now() |> DateTime.truncate(:second) |> Calendar.strftime("%Y_%m_%d_%H_%M_%S")

    suffix = System.unique_integer([:positive, :monotonic])
    "chord_matrix_folder_#{timestamp}_#{suffix}"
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

  defp folder_path(id), do: Path.join(storage_dir(), id <> ".exs")

  defp storage_dir do
    Application.get_env(
      :mensch,
      :chord_matrix_folders_dir,
      Path.expand("lib/mensch/db/chord_matrix_folders/data", File.cwd!())
    )
  end

  defp now_iso8601 do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
  end
end
