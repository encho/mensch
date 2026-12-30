defmodule Mensch.ChordMatrixFolders do
  @moduledoc """
  File-backed groups for organizing chord matrices on the listing page.

  This module intentionally keeps behavior simple: groups only organize matrix IDs,
  without any harmony compatibility checks.
  """

  alias Mensch.ChordMatrices
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordSpec
  alias Mensch.SampleDefinition
  alias Mensch.SampleBlueprint
  alias Mensch.SampleDb

  @default_bpm 120
  @default_frame_mbeats 50
  @default_time_signature {4, 4}

  @type set_record :: %{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          matrix_ids: [String.t()],
          leader_matrix_id: String.t() | nil,
          manual_acceptances: %{optional(String.t()) => %{optional(String.t()) => map()}},
          validity: %{
            status: :unknown | :valid | :accepted | :invalid,
            checked_at: String.t() | nil,
            invalid_matrix_ids: [String.t()],
            accepted_matrix_ids: [String.t()]
          },
          inserted_at: String.t(),
          updated_at: String.t()
        }

  @type preset_set_record :: %{
          id: String.t(),
          name: String.t(),
          description: String.t(),
          bpm: pos_integer(),
          frame_mbeats: pos_integer(),
          time_signature: {pos_integer(), pos_integer()},
          presets: [map()],
          leader_preset_id: String.t() | nil,
          active_preset_id: String.t() | nil,
          validity: %{
            status: :unknown | :valid | :invalid,
            checked_at: String.t() | nil,
            invalid_preset_ids: [String.t()]
          },
          inserted_at: String.t(),
          updated_at: String.t()
        }

  @type folder_record :: %{
          version: pos_integer(),
          id: String.t(),
          name: String.t(),
          description: String.t(),
          group_play_mode: boolean(),
          sets: [set_record()],
          active_set_id: String.t() | nil,
          preset_sets: [preset_set_record()],
          active_preset_set_id: String.t() | nil,
          validity: %{
            status: :unknown | :valid | :accepted | :invalid,
            checked_at: String.t() | nil,
            invalid_matrix_ids: [String.t()],
            accepted_matrix_ids: [String.t()]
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
        {:ok, %{} = record} ->
          case normalize_loaded_folder(id, record) do
            {:ok, normalized} ->
              {:ok, normalized}

            other ->
              other
          end

        {:ok, _other} ->
          {:error, :invalid_folder_format}

        {:error, reason} ->
          {:error, reason}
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
      default_set = default_set("Set 1", now)
      default_preset = default_preset()

      default_preset_set = default_preset_set("Set 1", now, [default_preset])

      folder = %{
        version: @current_version,
        id: id,
        name: normalized_name,
        description: "",
        group_play_mode: true,
        sets: [default_set],
        active_set_id: default_set.id,
        preset_sets: [default_preset_set],
        active_preset_set_id: default_preset_set.id,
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
         false <- matrix_id in active_set_matrix_ids(folder) do
      updated_matrix_ids = active_set_matrix_ids(folder) ++ [matrix_id]

      leader_matrix_id =
        normalize_leader_matrix_id(updated_matrix_ids, active_set_leader_matrix_id(folder))

      manual_acceptances =
        prune_manual_acceptances(active_set_manual_acceptances(folder), updated_matrix_ids)

      validity =
        calculate_group_validity(%{
          matrix_ids: updated_matrix_ids,
          leader_matrix_id: leader_matrix_id,
          manual_acceptances: manual_acceptances
        })

      now = now_iso8601()

      updated =
        folder
        |> update_active_set(fn set ->
          %{
            set
            | matrix_ids: updated_matrix_ids,
              leader_matrix_id: leader_matrix_id,
              manual_acceptances: manual_acceptances,
              validity: validity,
              updated_at: now
          }
        end)
        |> Map.put(:updated_at, now)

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
         true <- matrix_id in active_set_matrix_ids(folder),
         :ok <- ChordMatrices.delete_chord_matrix(matrix_id) do
      updated_matrix_ids = Enum.reject(active_set_matrix_ids(folder), &(&1 == matrix_id))

      leader_matrix_id =
        normalize_leader_matrix_id(updated_matrix_ids, active_set_leader_matrix_id(folder))

      manual_acceptances =
        prune_manual_acceptances(active_set_manual_acceptances(folder), updated_matrix_ids)

      validity =
        calculate_group_validity(%{
          matrix_ids: updated_matrix_ids,
          leader_matrix_id: leader_matrix_id,
          manual_acceptances: manual_acceptances
        })

      now = now_iso8601()

      updated =
        folder
        |> update_active_set(fn set ->
          %{
            set
            | matrix_ids: updated_matrix_ids,
              leader_matrix_id: leader_matrix_id,
              manual_acceptances: manual_acceptances,
              validity: validity,
              updated_at: now
          }
        end)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :matrix_not_in_folder}
      {:error, reason} -> {:error, reason}
    end
  end

  def remove_matrix_from_folder(_folder_id, _matrix_id), do: {:error, :invalid_params}

  @spec set_folder_leader(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def set_folder_leader(folder_id, matrix_id)
      when is_binary(folder_id) and is_binary(matrix_id) do
    with {:ok, folder} <- fetch_folder(folder_id),
         {:ok, normalized_matrix_id} <- parse_required_string(matrix_id),
         true <- normalized_matrix_id in active_set_matrix_ids(folder) do
      matrix_ids = active_set_matrix_ids(folder)
      manual_acceptances = active_set_manual_acceptances(folder)
      leader_matrix_id = normalize_leader_matrix_id(matrix_ids, normalized_matrix_id)

      validity =
        calculate_group_validity(%{
          matrix_ids: matrix_ids,
          leader_matrix_id: leader_matrix_id,
          manual_acceptances: manual_acceptances
        })

      now = now_iso8601()

      updated =
        folder
        |> update_active_set(fn set ->
          %{set | leader_matrix_id: leader_matrix_id, validity: validity, updated_at: now}
        end)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :matrix_not_in_folder}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_folder_leader(_folder_id, _matrix_id), do: {:error, :invalid_params}

  @spec set_group_leader(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def set_group_leader(group_id, matrix_id), do: set_folder_leader(group_id, matrix_id)

  @spec create_group(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def create_group(name), do: create_folder(name)

  @spec generate_unique_preset_id(String.t() | nil) :: String.t()
  def generate_unique_preset_id(base \\ nil) do
    all_existing_preset_ids()
    |> do_generate_unique_preset_id(base)
  end

  @spec ensure_unique_model_ids() ::
          {:ok,
           %{
             updated_matrix_records: non_neg_integer(),
             updated_groups: non_neg_integer(),
             updated_samples: non_neg_integer()
           }}
          | {:error, term()}
  def ensure_unique_model_ids do
    with {:ok, matrix_records} <- load_chord_matrix_records() do
      initial_used_ids = MapSet.new()

      {updated_matrix_records, matrix_preset_renames, used_after_matrices} =
        ensure_unique_matrix_preset_ids(matrix_records, initial_used_ids)

      groups = list_folders()

      {updated_groups, group_preset_renames, _used_after_groups} =
        ensure_unique_group_preset_ids(groups, used_after_matrices)

      with :ok <- persist_updated_matrix_records(updated_matrix_records),
           :ok <- persist_updated_groups(updated_groups),
           {:ok, updated_samples_count} <-
             remap_sample_preset_ids(matrix_preset_renames, group_preset_renames) do
        {:ok,
         %{
           updated_matrix_records: count_changed_records(updated_matrix_records),
           updated_groups: count_changed_records(updated_groups),
           updated_samples: updated_samples_count
         }}
      end
    end
  end

  @spec add_matrix_to_group(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def add_matrix_to_group(group_id, matrix_id), do: add_matrix_to_folder(group_id, matrix_id)

  @spec create_matrix_for_group(String.t(), integer(), integer(), String.t() | nil) ::
          {:ok, %{group: folder_record(), matrix: map(), mode: :leader | :clone}}
          | {:error, term()}
  def create_matrix_for_group(group_id, default_rows, default_columns, set_id \\ nil)

  def create_matrix_for_group(group_id, default_rows, default_columns, set_id)
      when is_binary(group_id) and is_integer(default_rows) and is_integer(default_columns) do
    with {:ok, group} <- fetch_group_for_matrix_creation(group_id, set_id) do
      matrix_ids = active_set_matrix_ids(group)

      if matrix_ids == [] do
        with {:ok, matrix_record} <-
               ChordMatrices.create_chord_matrix(default_rows, default_columns),
             {:ok, updated_group} <- add_matrix_to_group(group_id, matrix_record.id) do
          {:ok, %{group: updated_group, matrix: matrix_record, mode: :leader}}
        end
      else
        leader_matrix_id =
          normalize_leader_matrix_id(matrix_ids, active_set_leader_matrix_id(group))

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

  def create_matrix_for_group(_group_id, _default_rows, _default_columns, _set_id),
    do: {:error, :invalid_params}

  @spec remove_matrix_from_group(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_matrix_from_group(group_id, matrix_id),
    do: remove_matrix_from_folder(group_id, matrix_id)

  @spec list_groups() :: [folder_record()]
  def list_groups, do: list_folders()

  @spec delete_group(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def delete_group(group_id) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id),
         :ok <- delete_group_matrices(all_group_matrix_ids(group)),
         :ok <- File.rm(folder_path(group_id)) do
      {:ok, group}
    else
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def delete_group(_group_id), do: {:error, :invalid_params}

  @spec fetch_group(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def fetch_group(group_id) when is_binary(group_id), do: fetch_folder(group_id)
  def fetch_group(_group_id), do: {:error, :invalid_params}

  @spec update_group_name(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def update_group_name(group_id, name) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_name} <- parse_required_string(name),
         false <-
           normalized_name != group.name and folder_name_taken?(normalized_name) do
      updated = %{group | name: normalized_name, updated_at: now_iso8601()}
      persist_folder(updated)
    else
      true -> {:error, :folder_name_taken}
      {:error, reason} -> {:error, reason}
    end
  end

  def update_group_name(_group_id, _name), do: {:error, :invalid_params}

  @spec update_group_description(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def update_group_description(group_id, description) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_description} <- parse_optional_string(description) do
      updated = %{group | description: normalized_description, updated_at: now_iso8601()}
      persist_folder(updated)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def update_group_description(_group_id, _description), do: {:error, :invalid_params}

  @spec create_group_set(String.t(), String.t() | nil, String.t() | nil) ::
          {:ok, folder_record()} | {:error, term()}
  def create_group_set(group_id, name \\ nil, description \\ "")

  def create_group_set(group_id, name, description) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_description} <- parse_optional_string(description) do
      set_name =
        case name do
          value when is_binary(value) ->
            trimmed = String.trim(value)
            if trimmed == "", do: next_set_name(group), else: trimmed

          _ ->
            next_set_name(group)
        end

      now = now_iso8601()
      new_set = default_set(set_name, now) |> Map.put(:description, normalized_description)

      updated =
        group
        |> Map.put(:sets, group.sets ++ [new_set])
        |> Map.put(:active_set_id, group.active_set_id || new_set.id)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def create_group_set(_group_id, _name, _description), do: {:error, :invalid_params}

  @spec set_group_active_set(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def set_group_active_set(group_id, set_id) when is_binary(group_id) and is_binary(set_id) do
    with {:ok, group} <- fetch_folder(group_id),
         true <- Enum.any?(group.sets, &(&1.id == set_id)) do
      updated =
        group
        |> Map.put(:active_set_id, set_id)
        |> Map.put(:updated_at, now_iso8601())

      persist_folder(updated)
    else
      false -> {:error, :set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_group_active_set(_group_id, _set_id), do: {:error, :invalid_params}

  @spec update_group_set(String.t(), String.t(), String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def update_group_set(group_id, set_id, name, description)
      when is_binary(group_id) and is_binary(set_id) and is_binary(name) and
             is_binary(description) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_name} <- parse_required_string(name),
         {:ok, normalized_description} <- parse_optional_string(description),
         true <- Enum.any?(group.sets, &(&1.id == set_id)) do
      now = now_iso8601()

      sets =
        Enum.map(group.sets, fn set ->
          if set.id == set_id do
            %{set | name: normalized_name, description: normalized_description, updated_at: now}
          else
            set
          end
        end)

      updated =
        group
        |> Map.put(:sets, sets)
        |> Map.put(:active_set_id, group.active_set_id || set_id)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def update_group_set(_group_id, _set_id, _name, _description), do: {:error, :invalid_params}

  @spec delete_group_set(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def delete_group_set(group_id, set_id) when is_binary(group_id) and is_binary(set_id) do
    normalized_set_id = String.trim(set_id)

    with :ok <- if(normalized_set_id != "", do: :ok, else: {:error, :invalid_params}),
         {:ok, group} <- fetch_folder(group_id),
         :ok <- if(length(group.sets) > 1, do: :ok, else: {:error, :minimum_sets}),
         %{} = set_to_delete <- Enum.find(group.sets, &(&1.id == normalized_set_id)),
         :ok <- delete_group_matrices(Map.get(set_to_delete, :matrix_ids, [])) do
      remaining_sets = Enum.reject(group.sets, &(&1.id == normalized_set_id))

      next_active_set_id =
        if group.active_set_id == normalized_set_id do
          remaining_sets |> List.first() |> Map.get(:id)
        else
          group.active_set_id
        end

      updated =
        group
        |> Map.put(:sets, remaining_sets)
        |> Map.put(:active_set_id, next_active_set_id)
        |> Map.put(:updated_at, now_iso8601())

      persist_folder(updated)
    else
      nil -> {:error, :set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def delete_group_set(_group_id, _set_id), do: {:error, :invalid_params}

  @spec create_group_preset_set(String.t(), String.t() | nil, String.t() | nil) ::
          {:ok, folder_record()} | {:error, term()}
  def create_group_preset_set(group_id, name \\ nil, description \\ "")

  def create_group_preset_set(group_id, name, description) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_description} <- parse_optional_string(description) do
      set_name =
        case name do
          value when is_binary(value) ->
            trimmed = String.trim(value)
            if trimmed == "", do: next_preset_set_name(group), else: trimmed

          _ ->
            next_preset_set_name(group)
        end

      now = now_iso8601()

      new_preset_set =
        default_preset_set(set_name, now, [default_preset()])

      new_preset_set = Map.put(new_preset_set, :description, normalized_description)

      updated =
        group
        |> Map.put(:preset_sets, group.preset_sets ++ [new_preset_set])
        |> Map.put(:active_preset_set_id, new_preset_set.id)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def create_group_preset_set(_group_id, _name, _description), do: {:error, :invalid_params}

  @spec set_group_active_preset_set(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def set_group_active_preset_set(group_id, preset_set_id)
      when is_binary(group_id) and is_binary(preset_set_id) do
    with {:ok, group} <- fetch_folder(group_id),
         true <- Enum.any?(group.preset_sets, &(&1.id == preset_set_id)) do
      updated =
        group
        |> Map.put(:active_preset_set_id, preset_set_id)
        |> Map.put(:updated_at, now_iso8601())

      persist_folder(updated)
    else
      false -> {:error, :preset_set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_group_active_preset_set(_group_id, _preset_set_id), do: {:error, :invalid_params}

  @spec update_group_preset_set(
          String.t(),
          String.t(),
          String.t(),
          String.t(),
          pos_integer(),
          pos_integer(),
          {pos_integer(), pos_integer()}
        ) ::
          {:ok, folder_record()} | {:error, term()}
  def update_group_preset_set(
        group_id,
        preset_set_id,
        name,
        description,
        bpm,
        frame_mbeats,
        time_signature
      )
      when is_binary(group_id) and is_binary(preset_set_id) and is_binary(name) and
             is_binary(description) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_name} <- parse_required_string(name),
         {:ok, normalized_description} <- parse_optional_string(description),
         {:ok, normalized_bpm} <- parse_positive_integer(bpm),
         {:ok, normalized_frame_mbeats} <- parse_frame_mbeats(frame_mbeats),
         {:ok, normalized_time_signature} <- parse_time_signature(time_signature),
         true <- Enum.any?(group.preset_sets, &(&1.id == preset_set_id)) do
      now = now_iso8601()

      preset_sets =
        Enum.map(group.preset_sets, fn preset_set ->
          if preset_set.id == preset_set_id do
            %{
              preset_set
              | name: normalized_name,
                description: normalized_description,
                bpm: normalized_bpm,
                frame_mbeats: normalized_frame_mbeats,
                time_signature: normalized_time_signature,
                updated_at: now
            }
          else
            preset_set
          end
        end)

      updated =
        group
        |> Map.put(:preset_sets, preset_sets)
        |> Map.put(:active_preset_set_id, group.active_preset_set_id || preset_set_id)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :preset_set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def update_group_preset_set(
        _group_id,
        _preset_set_id,
        _name,
        _description,
        _bpm,
        _frame_mbeats,
        _time_signature
      ),
      do: {:error, :invalid_params}

  @spec delete_group_preset_set(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def delete_group_preset_set(group_id, preset_set_id)
      when is_binary(group_id) and is_binary(preset_set_id) do
    normalized_set_id = String.trim(preset_set_id)

    with :ok <- if(normalized_set_id != "", do: :ok, else: {:error, :invalid_params}),
         {:ok, group} <- fetch_folder(group_id),
         :ok <-
           if(length(group.preset_sets) > 1, do: :ok, else: {:error, :minimum_preset_sets}),
         %{} = set_to_delete <- Enum.find(group.preset_sets, &(&1.id == normalized_set_id)),
         :ok <- ensure_preset_set_unlocked(group, set_to_delete) do
      remaining_sets = Enum.reject(group.preset_sets, &(&1.id == normalized_set_id))

      next_active_set_id =
        if group.active_preset_set_id == normalized_set_id do
          remaining_sets |> List.first() |> Map.get(:id)
        else
          group.active_preset_set_id
        end

      updated =
        group
        |> Map.put(:preset_sets, remaining_sets)
        |> Map.put(:active_preset_set_id, next_active_set_id)
        |> Map.put(:updated_at, now_iso8601())

      persist_folder(updated)
    else
      nil -> {:error, :preset_set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def delete_group_preset_set(_group_id, _preset_set_id), do: {:error, :invalid_params}

  @spec set_group_preset_leader(String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def set_group_preset_leader(group_id, preset_id)
      when is_binary(group_id) and is_binary(preset_id) do
    with {:ok, group} <- fetch_folder(group_id),
         %{id: active_preset_set_id, presets: presets} <- active_preset_set(group),
         {:ok, normalized_preset_id} <- parse_required_string(preset_id),
         true <- Enum.any?(presets, &(&1.id == normalized_preset_id)) do
      now = now_iso8601()
      validity = calculate_preset_set_validity(presets, normalized_preset_id)

      updated_preset_sets =
        Enum.map(group.preset_sets, fn preset_set ->
          if preset_set.id == active_preset_set_id do
            %{
              preset_set
              | leader_preset_id: normalized_preset_id,
                validity: validity,
                updated_at: now
            }
          else
            preset_set
          end
        end)

      updated =
        group
        |> Map.put(:preset_sets, updated_preset_sets)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :preset_not_found}
      nil -> {:error, :preset_set_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_group_preset_leader(_group_id, _preset_id), do: {:error, :invalid_params}

  @spec update_group_play_mode(String.t(), boolean()) :: {:ok, folder_record()} | {:error, term()}
  def update_group_play_mode(group_id, enabled)
      when is_binary(group_id) and is_boolean(enabled) do
    with {:ok, group} <- fetch_folder(group_id) do
      updated = %{group | group_play_mode: enabled, updated_at: now_iso8601()}
      persist_folder(updated)
    end
  end

  def update_group_play_mode(_group_id, _enabled), do: {:error, :invalid_params}

  @spec recalculate_group_validity(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def recalculate_group_validity(group_id) when is_binary(group_id) do
    with {:ok, group} <- fetch_folder(group_id) do
      matrix_ids = active_set_matrix_ids(group)
      leader_matrix_id = active_set_leader_matrix_id(group)
      manual_acceptances = active_set_manual_acceptances(group)

      validity =
        calculate_group_validity(%{
          matrix_ids: matrix_ids,
          leader_matrix_id: leader_matrix_id,
          manual_acceptances: manual_acceptances
        })

      now = now_iso8601()

      updated =
        group
        |> update_active_set(fn set -> %{set | validity: validity, updated_at: now} end)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    end
  end

  def recalculate_group_validity(_group_id), do: {:error, :invalid_params}

  @spec recalculate_group_validity_for_matrix(String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def recalculate_group_validity_for_matrix(matrix_id) when is_binary(matrix_id) do
    with {:ok, group} <- find_group_by_matrix_id(matrix_id) do
      recalculate_group_validity(group.id)
    end
  end

  def recalculate_group_validity_for_matrix(_matrix_id), do: {:error, :invalid_params}

  @spec accept_group_matrix_pad_override(
          String.t(),
          String.t(),
          non_neg_integer(),
          non_neg_integer()
        ) ::
          {:ok, folder_record()} | {:error, term()}
  def accept_group_matrix_pad_override(group_id, matrix_id, row, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and is_integer(column) and
             row >= 0 and column >= 0 do
    with {:ok, group} <- fetch_folder(group_id),
         true <- matrix_id in active_set_matrix_ids(group),
         leader_id when is_binary(leader_id) <- active_set_leader_matrix_id(group),
         true <- leader_id != matrix_id,
         {:ok, leader_record} <- ChordMatrices.fetch_chord_matrix(leader_id),
         {:ok, matrix_record} <- ChordMatrices.fetch_chord_matrix(matrix_id),
         true <- row < leader_record.chord_matrix.number_rows,
         true <- column < leader_record.chord_matrix.number_columns,
         true <- row < matrix_record.chord_matrix.number_rows,
         true <- column < matrix_record.chord_matrix.number_columns do
      leader_assignment = ChordMatrix.assignment_at(leader_record.chord_matrix, row, column)
      candidate_assignment = ChordMatrix.assignment_at(matrix_record.chord_matrix, row, column)

      if assignment_essence(leader_assignment) == assignment_essence(candidate_assignment) do
        {:error, :pad_not_nonconforming}
      else
        position_key = position_key(row, column)

        matrix_overrides =
          active_set_manual_acceptances(group)
          |> Map.get(matrix_id, %{})
          |> Map.put(position_key, %{
            leader_essence: assignment_essence(leader_assignment),
            source: %{scope: :pad, row: row, column: column},
            accepted_at: now_iso8601()
          })

        manual_acceptances =
          Map.put(active_set_manual_acceptances(group), matrix_id, matrix_overrides)

        matrix_ids = active_set_matrix_ids(group)
        leader_matrix_id = active_set_leader_matrix_id(group)

        validity =
          calculate_group_validity(%{
            matrix_ids: matrix_ids,
            leader_matrix_id: leader_matrix_id,
            manual_acceptances: manual_acceptances
          })

        now = now_iso8601()

        updated =
          group
          |> update_active_set(fn set ->
            %{set | manual_acceptances: manual_acceptances, validity: validity, updated_at: now}
          end)
          |> Map.put(:updated_at, now)

        persist_folder(updated)
      end
    else
      false -> {:error, :invalid_pad}
      nil -> {:error, :leader_missing}
      {:error, reason} -> {:error, reason}
    end
  end

  def accept_group_matrix_pad_override(_group_id, _matrix_id, _row, _column),
    do: {:error, :invalid_params}

  @spec accept_group_matrix_row_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def accept_group_matrix_row_override(group_id, matrix_id, row)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and row >= 0 do
    accept_group_matrix_axis_override(group_id, matrix_id, :row, row)
  end

  def accept_group_matrix_row_override(_group_id, _matrix_id, _row),
    do: {:error, :invalid_params}

  @spec remove_group_matrix_row_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_group_matrix_row_override(group_id, matrix_id, row)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and row >= 0 do
    remove_group_matrix_axis_override(group_id, matrix_id, :row, row)
  end

  def remove_group_matrix_row_override(_group_id, _matrix_id, _row),
    do: {:error, :invalid_params}

  @spec accept_group_matrix_column_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def accept_group_matrix_column_override(group_id, matrix_id, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(column) and column >= 0 do
    accept_group_matrix_axis_override(group_id, matrix_id, :column, column)
  end

  def accept_group_matrix_column_override(_group_id, _matrix_id, _column),
    do: {:error, :invalid_params}

  @spec remove_group_matrix_column_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_group_matrix_column_override(group_id, matrix_id, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(column) and column >= 0 do
    remove_group_matrix_axis_override(group_id, matrix_id, :column, column)
  end

  def remove_group_matrix_column_override(_group_id, _matrix_id, _column),
    do: {:error, :invalid_params}

  @spec accept_group_matrix_missing_row_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def accept_group_matrix_missing_row_override(group_id, matrix_id, row)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and row >= 0 do
    accept_group_matrix_missing_dimension_override(group_id, matrix_id, :row, row)
  end

  def accept_group_matrix_missing_row_override(_group_id, _matrix_id, _row),
    do: {:error, :invalid_params}

  @spec remove_group_matrix_missing_row_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_group_matrix_missing_row_override(group_id, matrix_id, row)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and row >= 0 do
    remove_group_matrix_missing_dimension_override(group_id, matrix_id, :row, row)
  end

  def remove_group_matrix_missing_row_override(_group_id, _matrix_id, _row),
    do: {:error, :invalid_params}

  @spec accept_group_matrix_missing_column_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def accept_group_matrix_missing_column_override(group_id, matrix_id, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(column) and column >= 0 do
    accept_group_matrix_missing_dimension_override(group_id, matrix_id, :column, column)
  end

  def accept_group_matrix_missing_column_override(_group_id, _matrix_id, _column),
    do: {:error, :invalid_params}

  @spec remove_group_matrix_missing_column_override(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_group_matrix_missing_column_override(group_id, matrix_id, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(column) and column >= 0 do
    remove_group_matrix_missing_dimension_override(group_id, matrix_id, :column, column)
  end

  def remove_group_matrix_missing_column_override(_group_id, _matrix_id, _column),
    do: {:error, :invalid_params}

  @spec remove_group_matrix_pad_override(
          String.t(),
          String.t(),
          non_neg_integer(),
          non_neg_integer()
        ) ::
          {:ok, folder_record()} | {:error, term()}
  def remove_group_matrix_pad_override(group_id, matrix_id, row, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and is_integer(column) and
             row >= 0 and column >= 0 do
    with {:ok, group} <- fetch_folder(group_id),
         true <- matrix_id in active_set_matrix_ids(group) do
      key = position_key(row, column)
      current_manual_acceptances = active_set_manual_acceptances(group)
      matrix_overrides = current_manual_acceptances |> Map.get(matrix_id, %{})

      if Map.has_key?(matrix_overrides, key) do
        updated_matrix_overrides = Map.delete(matrix_overrides, key)

        manual_acceptances =
          if map_size(updated_matrix_overrides) == 0 do
            Map.delete(current_manual_acceptances, matrix_id)
          else
            Map.put(current_manual_acceptances, matrix_id, updated_matrix_overrides)
          end

        matrix_ids = active_set_matrix_ids(group)
        leader_matrix_id = active_set_leader_matrix_id(group)

        validity =
          calculate_group_validity(%{
            matrix_ids: matrix_ids,
            leader_matrix_id: leader_matrix_id,
            manual_acceptances: manual_acceptances
          })

        now = now_iso8601()

        updated =
          group
          |> update_active_set(fn set ->
            %{set | manual_acceptances: manual_acceptances, validity: validity, updated_at: now}
          end)
          |> Map.put(:updated_at, now)

        persist_folder(updated)
      else
        {:error, :pad_not_accepted}
      end
    else
      false -> {:error, :invalid_pad}
      {:error, reason} -> {:error, reason}
    end
  end

  def remove_group_matrix_pad_override(_group_id, _matrix_id, _row, _column),
    do: {:error, :invalid_params}

  @spec drop_group_matrix_pad_override(
          String.t(),
          String.t(),
          non_neg_integer(),
          non_neg_integer()
        ) :: {:ok, folder_record()} | {:error, term()}
  def drop_group_matrix_pad_override(group_id, matrix_id, row, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and is_integer(column) and
             row >= 0 and column >= 0 do
    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      Map.delete(per_position, position_key(row, column))
    end)
  end

  def drop_group_matrix_pad_override(_group_id, _matrix_id, _row, _column),
    do: {:error, :invalid_params}

  @spec drop_group_matrix_row_overrides(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def drop_group_matrix_row_overrides(group_id, matrix_id, row)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(row) and row >= 0 do
    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      per_position
      |> Enum.reject(fn {position, _override} ->
        case parse_position_key(position) do
          {^row, _column} -> true
          _ -> false
        end
      end)
      |> Map.new()
    end)
  end

  def drop_group_matrix_row_overrides(_group_id, _matrix_id, _row),
    do: {:error, :invalid_params}

  @spec drop_group_matrix_column_overrides(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def drop_group_matrix_column_overrides(group_id, matrix_id, column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(column) and column >= 0 do
    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      per_position
      |> Enum.reject(fn {position, _override} ->
        case parse_position_key(position) do
          {_row, ^column} -> true
          _ -> false
        end
      end)
      |> Map.new()
    end)
  end

  def drop_group_matrix_column_overrides(_group_id, _matrix_id, _column),
    do: {:error, :invalid_params}

  @spec remap_group_matrix_overrides_after_row_removed(String.t(), String.t(), non_neg_integer()) ::
          {:ok, folder_record()} | {:error, term()}
  def remap_group_matrix_overrides_after_row_removed(group_id, matrix_id, removed_row)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(removed_row) and
             removed_row >= 0 do
    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      per_position
      |> Enum.reduce(%{}, fn {position, override}, acc ->
        cond do
          match?({_, _}, parse_position_key(position)) ->
            case parse_position_key(position) do
              {^removed_row, _column} ->
                acc

              {row, column} when row > removed_row ->
                Map.put(acc, position_key(row - 1, column), override)

              {row, column} ->
                Map.put(acc, position_key(row, column), override)
            end

          match?({:row, _}, parse_scope_key(position)) ->
            case parse_scope_key(position) do
              {:row, ^removed_row} ->
                acc

              {:row, row} when row > removed_row ->
                Map.put(acc, scope_key(:row, row - 1), override)

              {:row, row} ->
                Map.put(acc, scope_key(:row, row), override)
            end

          match?({:row, _}, parse_missing_scope_key(position)) ->
            case parse_missing_scope_key(position) do
              {:row, ^removed_row} ->
                acc

              {:row, row} when row > removed_row ->
                Map.put(acc, missing_scope_key(:row, row - 1), override)

              {:row, row} ->
                Map.put(acc, missing_scope_key(:row, row), override)
            end

          true ->
            Map.put(acc, position, override)
        end
      end)
    end)
  end

  def remap_group_matrix_overrides_after_row_removed(_group_id, _matrix_id, _removed_row),
    do: {:error, :invalid_params}

  @spec remap_group_matrix_overrides_after_column_removed(
          String.t(),
          String.t(),
          non_neg_integer()
        ) :: {:ok, folder_record()} | {:error, term()}
  def remap_group_matrix_overrides_after_column_removed(group_id, matrix_id, removed_column)
      when is_binary(group_id) and is_binary(matrix_id) and is_integer(removed_column) and
             removed_column >= 0 do
    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      per_position
      |> Enum.reduce(%{}, fn {position, override}, acc ->
        cond do
          match?({_, _}, parse_position_key(position)) ->
            case parse_position_key(position) do
              {_row, ^removed_column} ->
                acc

              {row, column} when column > removed_column ->
                Map.put(acc, position_key(row, column - 1), override)

              {row, column} ->
                Map.put(acc, position_key(row, column), override)
            end

          match?({:column, _}, parse_scope_key(position)) ->
            case parse_scope_key(position) do
              {:column, ^removed_column} ->
                acc

              {:column, column} when column > removed_column ->
                Map.put(acc, scope_key(:column, column - 1), override)

              {:column, column} ->
                Map.put(acc, scope_key(:column, column), override)
            end

          match?({:column, _}, parse_missing_scope_key(position)) ->
            case parse_missing_scope_key(position) do
              {:column, ^removed_column} ->
                acc

              {:column, column} when column > removed_column ->
                Map.put(acc, missing_scope_key(:column, column - 1), override)

              {:column, column} ->
                Map.put(acc, missing_scope_key(:column, column), override)
            end

          true ->
            Map.put(acc, position, override)
        end
      end)
    end)
  end

  def remap_group_matrix_overrides_after_column_removed(_group_id, _matrix_id, _removed_column),
    do: {:error, :invalid_params}

  @spec group_for_matrix(String.t()) :: {:ok, folder_record()} | {:error, term()}
  def group_for_matrix(matrix_id) when is_binary(matrix_id),
    do: find_group_by_matrix_id(matrix_id)

  def group_for_matrix(_matrix_id), do: {:error, :invalid_params}

  @spec active_preset(folder_record()) :: {:ok, map()} | {:error, term()}
  def active_preset(%{} = group) do
    case active_preset_set(group) do
      %{presets: presets, active_preset_id: preset_id}
      when is_list(presets) and is_binary(preset_id) ->
        case Enum.find(presets, &(&1.id == preset_id)) do
          nil -> {:error, :preset_not_found}
          preset -> {:ok, preset}
        end

      _ ->
        {:error, :preset_not_found}
    end
  end

  def active_preset(_group), do: {:error, :preset_not_found}

  @spec active_preset_transport(folder_record()) ::
          {:ok,
           %{
             bpm: pos_integer(),
             frame_mbeats: pos_integer(),
             time_signature: {pos_integer(), pos_integer()}
           }}
          | {:error, term()}
  def active_preset_transport(%{} = group) do
    case active_preset_set(group) do
      %{bpm: bpm, frame_mbeats: frame_mbeats, time_signature: {num, den} = time_signature}
      when is_integer(bpm) and bpm > 0 and is_integer(frame_mbeats) and frame_mbeats > 0 and
             rem(1000, frame_mbeats) == 0 and is_integer(num) and num > 0 and is_integer(den) and
             den > 0 ->
        {:ok, %{bpm: bpm, frame_mbeats: frame_mbeats, time_signature: time_signature}}

      _ ->
        {:error, :preset_set_transport_not_found}
    end
  end

  def active_preset_transport(_group), do: {:error, :preset_set_transport_not_found}

  @spec activate_group_preset(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def activate_group_preset(group_id, preset_id)
      when is_binary(group_id) and is_binary(preset_id) do
    with {:ok, group} <- fetch_folder(group_id),
         %{id: active_preset_set_id, presets: presets} <- active_preset_set(group),
         {:ok, normalized_preset_id} <- parse_required_string(preset_id),
         true <- Enum.any?(presets, &(&1.id == normalized_preset_id)) do
      now = now_iso8601()

      updated_preset_sets =
        Enum.map(group.preset_sets, fn preset_set ->
          if preset_set.id == active_preset_set_id do
            %{preset_set | active_preset_id: normalized_preset_id, updated_at: now}
          else
            preset_set
          end
        end)

      updated =
        group
        |> Map.put(:preset_sets, updated_preset_sets)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :preset_not_found}
      nil -> {:error, :preset_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def activate_group_preset(_group_id, _preset_id), do: {:error, :invalid_params}

  @spec replace_group_preset_data(String.t(), String.t(), String.t(), String.t(), String.t()) ::
          {:ok, folder_record()} | {:error, term()}
  def replace_group_preset_data(
        group_id,
        target_preset_id,
        source_preset_id,
        target_preset_set_id,
        source_preset_set_id
      )
      when is_binary(group_id) and is_binary(target_preset_id) and is_binary(source_preset_id) and
             is_binary(target_preset_set_id) and is_binary(source_preset_set_id) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_target_preset_id} <- parse_required_string(target_preset_id),
         {:ok, normalized_source_preset_id} <- parse_required_string(source_preset_id),
         {:ok, normalized_target_set_id} <- parse_required_string(target_preset_set_id),
         {:ok, normalized_source_set_id} <- parse_required_string(source_preset_set_id),
         false <-
           normalized_target_preset_id == normalized_source_preset_id and
             normalized_target_set_id == normalized_source_set_id,
         %{} = target_preset_set <-
           Enum.find(group.preset_sets, &(&1.id == normalized_target_set_id)),
         %{} = source_preset_set <-
           Enum.find(group.preset_sets, &(&1.id == normalized_source_set_id)),
         %{} = source_preset <-
           Enum.find(
             Map.get(source_preset_set, :presets, []),
             &(&1.id == normalized_source_preset_id)
           ),
         true <-
           Enum.any?(
             Map.get(target_preset_set, :presets, []),
             &(&1.id == normalized_target_preset_id)
           ),
         false <- preset_locked_by_samples?(group, normalized_target_preset_id) do
      replacement = %{source_preset | id: normalized_target_preset_id}

      updated_target_presets =
        Enum.map(Map.get(target_preset_set, :presets, []), fn preset ->
          if preset.id == normalized_target_preset_id, do: replacement, else: preset
        end)

      leader_preset_id =
        normalize_leader_preset_id(
          updated_target_presets,
          Map.get(target_preset_set, :leader_preset_id)
        )

      active_preset_id =
        resolve_active_preset_id(
          updated_target_presets,
          Map.get(target_preset_set, :active_preset_id)
        )

      validity = calculate_preset_set_validity(updated_target_presets, leader_preset_id)
      now = now_iso8601()

      updated_preset_sets =
        Enum.map(group.preset_sets, fn preset_set ->
          if preset_set.id == normalized_target_set_id do
            %{
              preset_set
              | presets: updated_target_presets,
                leader_preset_id: leader_preset_id,
                active_preset_id: active_preset_id,
                validity: validity,
                updated_at: now
            }
          else
            preset_set
          end
        end)

      updated =
        group
        |> Map.put(:preset_sets, updated_preset_sets)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :invalid_params}
      nil -> {:error, :preset_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def replace_group_preset_data(
        _group_id,
        _target_preset_id,
        _source_preset_id,
        _target_preset_set_id,
        _source_preset_set_id
      ),
      do: {:error, :invalid_params}

  @spec add_group_preset(String.t(), map()) :: {:ok, folder_record()} | {:error, term()}
  def add_group_preset(group_id, attrs) when is_binary(group_id) and is_map(attrs) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, preset} <- normalize_preset(attrs),
         %{id: active_preset_set_id, presets: active_presets} <- active_preset_set(group) do
      preset = %{preset | id: generate_unique_preset_id(preset.id)}
      now = now_iso8601()
      updated_presets = active_presets ++ [preset]
      leader_preset_id = normalize_leader_preset_id(updated_presets, nil)
      active_preset_id = resolve_active_preset_id(updated_presets, preset.id)
      validity = calculate_preset_set_validity(updated_presets, leader_preset_id)

      updated_preset_sets =
        Enum.map(group.preset_sets, fn preset_set ->
          if preset_set.id == active_preset_set_id do
            %{
              preset_set
              | presets: updated_presets,
                leader_preset_id: leader_preset_id,
                active_preset_id: active_preset_id,
                validity: validity,
                updated_at: now
            }
          else
            preset_set
          end
        end)

      updated =
        group
        |> Map.put(:preset_sets, updated_preset_sets)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      nil -> {:error, :preset_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def add_group_preset(_group_id, _attrs), do: {:error, :invalid_params}

  @spec update_group_preset(String.t(), String.t(), map()) ::
          {:ok, folder_record()} | {:error, term()}
  def update_group_preset(group_id, preset_id, attrs)
      when is_binary(group_id) and is_binary(preset_id) and is_map(attrs) do
    with {:ok, group} <- fetch_folder(group_id),
         %{id: active_preset_set_id, presets: active_presets} <- active_preset_set(group),
         {:ok, normalized_preset_id} <- parse_required_string(preset_id) do
      cond do
        not Enum.any?(active_presets, &(&1.id == normalized_preset_id)) ->
          {:error, :preset_not_found}

        preset_locked_by_samples?(group, normalized_preset_id) ->
          {:error, :preset_locked_by_sample}

        true ->
          with {:ok, replacement} <-
                 normalize_preset(
                   attrs
                   |> Map.put(:id, normalized_preset_id)
                   |> Map.put("id", normalized_preset_id)
                 ) do
            updated_active_presets =
              Enum.map(active_presets, fn preset ->
                if preset.id == normalized_preset_id, do: replacement, else: preset
              end)

            now = now_iso8601()

            leader_preset_id =
              normalize_leader_preset_id(
                updated_active_presets,
                Map.get(active_preset_set(group), :leader_preset_id)
              )

            active_preset_id =
              resolve_active_preset_id(
                updated_active_presets,
                Map.get(active_preset_set(group), :active_preset_id)
              )

            validity = calculate_preset_set_validity(updated_active_presets, leader_preset_id)

            updated_presets_sets =
              Enum.map(group.preset_sets, fn preset_set ->
                if preset_set.id == active_preset_set_id do
                  %{
                    preset_set
                    | presets: updated_active_presets,
                      leader_preset_id: leader_preset_id,
                      active_preset_id: active_preset_id,
                      validity: validity,
                      updated_at: now
                  }
                else
                  preset_set
                end
              end)

            updated =
              group
              |> Map.put(:preset_sets, updated_presets_sets)
              |> Map.put(:updated_at, now)

            persist_folder(updated)
          end
      end
    else
      nil -> {:error, :preset_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def update_group_preset(_group_id, _preset_id, _attrs), do: {:error, :invalid_params}

  @spec update_group_preset_color(String.t(), String.t(), String.t() | nil) ::
          {:ok, folder_record()} | {:error, term()}
  def update_group_preset_color(group_id, preset_id, color)
      when is_binary(group_id) and is_binary(preset_id) do
    with {:ok, group} <- fetch_folder(group_id),
         %{id: active_preset_set_id, presets: active_presets} <- active_preset_set(group),
         {:ok, normalized_preset_id} <- parse_required_string(preset_id),
         {:ok, normalized_color} <- normalize_optional_preset_color(color),
         true <- Enum.any?(active_presets, &(&1.id == normalized_preset_id)) do
      updated_active_presets =
        Enum.map(active_presets, fn preset ->
          if preset.id == normalized_preset_id,
            do: Map.put(preset, :color, normalized_color),
            else: preset
        end)

      now = now_iso8601()

      updated_preset_sets =
        Enum.map(group.preset_sets, fn preset_set ->
          if preset_set.id == active_preset_set_id do
            %{preset_set | presets: updated_active_presets, updated_at: now}
          else
            preset_set
          end
        end)

      updated =
        group
        |> Map.put(:preset_sets, updated_preset_sets)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :preset_not_found}
      nil -> {:error, :preset_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def update_group_preset_color(_group_id, _preset_id, _color), do: {:error, :invalid_params}

  @spec delete_group_preset(String.t(), String.t()) :: {:ok, folder_record()} | {:error, term()}
  def delete_group_preset(group_id, preset_id)
      when is_binary(group_id) and is_binary(preset_id) do
    with {:ok, group} <- fetch_folder(group_id),
         %{id: active_preset_set_id, presets: active_presets} <- active_preset_set(group),
         {:ok, normalized_preset_id} <- parse_required_string(preset_id) do
      cond do
        not Enum.any?(active_presets, &(&1.id == normalized_preset_id)) ->
          {:error, :preset_not_found}

        length(active_presets) <= 1 ->
          {:error, :minimum_presets}

        preset_locked_by_samples?(group, normalized_preset_id) ->
          {:error, :preset_locked_by_sample}

        true ->
          updated_active_presets = Enum.reject(active_presets, &(&1.id == normalized_preset_id))

          current_active_set = active_preset_set(group)

          next_active_preset_id =
            resolve_active_preset_id(
              updated_active_presets,
              if(current_active_set.active_preset_id == normalized_preset_id,
                do: nil,
                else: current_active_set.active_preset_id
              )
            )

          leader_preset_id =
            normalize_leader_preset_id(
              updated_active_presets,
              if(current_active_set.leader_preset_id == normalized_preset_id,
                do: nil,
                else: current_active_set.leader_preset_id
              )
            )

          validity = calculate_preset_set_validity(updated_active_presets, leader_preset_id)
          now = now_iso8601()

          updated_preset_sets =
            Enum.map(group.preset_sets, fn preset_set ->
              if preset_set.id == active_preset_set_id do
                %{
                  preset_set
                  | presets: updated_active_presets,
                    leader_preset_id: leader_preset_id,
                    active_preset_id: next_active_preset_id,
                    validity: validity,
                    updated_at: now
                }
              else
                preset_set
              end
            end)

          updated =
            group
            |> Map.put(:preset_sets, updated_preset_sets)
            |> Map.put(:updated_at, now)

          persist_folder(updated)
      end
    else
      nil -> {:error, :preset_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  def delete_group_preset(_group_id, _preset_id), do: {:error, :invalid_params}

  @spec export_group_matrix_preset_sample(String.t(), String.t(), String.t(), map()) ::
          {:ok, map()} | {:error, term()}
  def export_group_matrix_preset_sample(group_id, matrix_id, preset_id, opts \\ %{})

  def export_group_matrix_preset_sample(group_id, matrix_id, preset_id, opts)
      when is_binary(group_id) and is_binary(matrix_id) and is_binary(preset_id) and is_map(opts) do
    with {:ok, group} <- fetch_folder(group_id),
         {:ok, normalized_preset_id} <- parse_required_string(preset_id),
         {:ok, matrix_record} <- ChordMatrices.fetch_chord_matrix(matrix_id) do
      matrix_set_id =
        opts[:set_id] || opts["set_id"] || Map.get(group, :active_set_id)

      preset_set_id =
        opts[:preset_set_id] || opts["preset_set_id"] || Map.get(group, :active_preset_set_id)

      matrix_set = set_by_id(group, matrix_set_id)

      preset_set = preset_set_by_id(group, preset_set_id)

      matrix_ids =
        case matrix_set do
          %{} = set -> Map.get(set, :matrix_ids, [])
          _ -> []
        end

      presets =
        case preset_set do
          %{presets: set_presets} when is_list(set_presets) -> set_presets
          _ -> []
        end

      cond do
        not is_map(matrix_set) ->
          {:error, :set_not_found}

        not is_map(preset_set) ->
          {:error, :preset_set_not_found}

        matrix_id not in matrix_ids ->
          {:error, :matrix_not_in_group}

        Mensch.SampleDb.has_sample_for_chord_matrix_preset?(matrix_id, normalized_preset_id) ->
          {:error, :sample_exists}

        true ->
          case Enum.find(presets, &(&1.id == normalized_preset_id)) do
            nil ->
              {:error, :preset_not_found}

            preset ->
              transport = %{
                bpm: Map.get(preset_set, :bpm, @default_bpm),
                frame_mbeats: Map.get(preset_set, :frame_mbeats, @default_frame_mbeats),
                time_signature: Map.get(preset_set, :time_signature, @default_time_signature)
              }

              export_opts =
                opts
                |> Map.put(:preset_id, normalized_preset_id)
                |> Map.put(:preset, preset)
                |> Map.put(:group_id, group_id)
                |> Map.put(:set_id, matrix_set_id)
                |> Map.put(:preset_set_id, preset_set_id)
                |> Map.put(:set_name, Map.get(matrix_set, :name))
                |> Map.put(:preset_set_name, Map.get(preset_set, :name))
                |> Map.put(:bpm, transport.bpm)
                |> Map.put(:frame_mbeats, transport.frame_mbeats)
                |> Map.put(:time_signature, transport.time_signature)

              Mensch.ChordMatrixSampleExporter.export_to_sample_db(matrix_record, export_opts)
          end
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def export_group_matrix_preset_sample(_group_id, _matrix_id, _preset_id, _opts),
    do: {:error, :invalid_params}

  defp set_by_id(group, set_id) when is_map(group) and is_binary(set_id) do
    Enum.find(Map.get(group, :sets, []), &(&1.id == set_id))
  end

  defp set_by_id(_group, _set_id), do: nil

  defp preset_set_by_id(group, set_id) when is_map(group) and is_binary(set_id) do
    Enum.find(Map.get(group, :preset_sets, []), &(&1.id == set_id))
  end

  defp preset_set_by_id(_group, _set_id), do: nil

  @spec nonconforming_pads_against_leader(String.t(), ChordMatrix.t()) ::
          {:ok, MapSet.t({non_neg_integer(), non_neg_integer()})} | {:error, term()}
  def nonconforming_pads_against_leader(matrix_id, %ChordMatrix{} = chord_matrix)
      when is_binary(matrix_id) do
    case find_group_by_matrix_id(matrix_id) do
      {:ok, group} ->
        matrix_ids = active_set_matrix_ids(group)
        leader_id = normalize_leader_matrix_id(matrix_ids, active_set_leader_matrix_id(group))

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
        matrix_ids = active_set_matrix_ids(group)
        leader_id = normalize_leader_matrix_id(matrix_ids, active_set_leader_matrix_id(group))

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

  @spec audited_nonconforming_pad_expectations_against_leader(String.t(), ChordMatrix.t()) ::
          {:ok,
           %{
             pending: %{optional({non_neg_integer(), non_neg_integer()}) => String.t()},
             accepted: %{
               optional({non_neg_integer(), non_neg_integer()}) => %{
                 expected: String.t(),
                 source: map()
               }
             }
           }}
          | {:error, term()}
  def audited_nonconforming_pad_expectations_against_leader(
        matrix_id,
        %ChordMatrix{} = chord_matrix
      )
      when is_binary(matrix_id) do
    case find_group_by_matrix_id(matrix_id) do
      {:ok, group} ->
        matrix_ids = active_set_matrix_ids(group)
        leader_id = normalize_leader_matrix_id(matrix_ids, active_set_leader_matrix_id(group))

        cond do
          is_nil(leader_id) ->
            {:ok, %{pending: %{}, accepted: %{}}}

          leader_id == matrix_id ->
            {:ok, %{pending: %{}, accepted: %{}}}

          true ->
            with {:ok, leader_record} <- ChordMatrices.fetch_chord_matrix(leader_id),
                 expectations <-
                   nonconforming_expectations(leader_record.chord_matrix, chord_matrix) do
              accepted_positions =
                accepted_positions_for_matrix(
                  active_set_manual_acceptances(group),
                  matrix_id,
                  leader_record.chord_matrix,
                  chord_matrix,
                  expectations
                )

              accepted_map =
                expectations
                |> Enum.reduce(%{}, fn {{row, column} = position, label}, acc ->
                  if MapSet.member?(accepted_positions, position) do
                    Map.put(acc, position, %{
                      expected: label,
                      source:
                        accepted_override_source_for_position(
                          active_set_manual_acceptances(group),
                          matrix_id,
                          row,
                          column
                        )
                    })
                  else
                    acc
                  end
                end)

              pending_map =
                expectations
                |> Enum.reject(fn {position, _label} ->
                  MapSet.member?(accepted_positions, position)
                end)
                |> Map.new()

              {:ok, %{pending: pending_map, accepted: accepted_map}}
            end
        end

      {:error, :not_found} ->
        {:ok, %{pending: %{}, accepted: %{}}}
    end
  end

  def audited_nonconforming_pad_expectations_against_leader(_matrix_id, _chord_matrix),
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
    |> Enum.flat_map(&all_group_matrix_ids/1)
    |> MapSet.new()
  end

  defp matrix_in_any_folder?(matrix_id) when is_binary(matrix_id) do
    grouped_matrix_ids()
    |> MapSet.member?(matrix_id)
  end

  defp delete_group_matrices(matrix_ids) when is_list(matrix_ids) do
    Enum.reduce_while(matrix_ids, :ok, fn matrix_id, :ok ->
      case ChordMatrices.delete_chord_matrix(matrix_id) do
        :ok -> {:cont, :ok}
        {:error, :not_found} -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, {:matrix_delete_failed, matrix_id, reason}}}
      end
    end)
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
         {:ok, description} <- fetch_optional_description(record),
         {:ok, group_play_mode} <- fetch_optional_group_play_mode(record),
         {:ok, sets} <- fetch_required_sets(record),
         active_set_id <- resolve_active_set_id(sets, Map.get(record, :active_set_id)),
         {:ok, preset_sets, active_preset_set_id} <-
           fetch_optional_preset_sets(
             record,
             sets |> Enum.flat_map(& &1.matrix_ids) |> Enum.uniq()
           ),
         {:ok, inserted_at} <- fetch_required_field(record, :inserted_at),
         true <- is_binary(inserted_at),
         {:ok, updated_at} <- fetch_required_field(record, :updated_at),
         true <- is_binary(updated_at) do
      folder_base = %{
        version: version,
        id: stored_id,
        name: String.trim(name),
        description: description,
        group_play_mode: group_play_mode,
        sets: sets,
        active_set_id: active_set_id,
        preset_sets: preset_sets,
        active_preset_set_id: active_preset_set_id,
        validity: default_validity(),
        inserted_at: inserted_at,
        updated_at: updated_at
      }

      {:ok, folder_base}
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

  defp fetch_optional_description(record) when is_map(record) do
    description = Map.get(record, :description, "")

    case description do
      value when is_binary(value) -> {:ok, String.trim(value)}
      _ -> {:error, :invalid_folder_format}
    end
  end

  defp fetch_optional_group_play_mode(record) when is_map(record) do
    case Map.get(record, :group_play_mode, true) do
      value when is_boolean(value) -> {:ok, value}
      _ -> {:error, :invalid_folder_format}
    end
  end

  defp fetch_optional_validity(record) when is_map(record) do
    validity = Map.get(record, :validity, default_validity())

    case validity do
      %{
        status: status,
        checked_at: checked_at,
        invalid_matrix_ids: invalid_matrix_ids,
        accepted_matrix_ids: accepted_matrix_ids
      }
      when status in [:unknown, :valid, :accepted, :invalid] and
             (is_nil(checked_at) or is_binary(checked_at)) and is_list(invalid_matrix_ids) ->
        if Enum.all?(invalid_matrix_ids, &is_binary/1) and
             is_list(accepted_matrix_ids) and
             Enum.all?(accepted_matrix_ids, &is_binary/1) do
          {:ok,
           %{
             status: status,
             checked_at: checked_at,
             invalid_matrix_ids: invalid_matrix_ids,
             accepted_matrix_ids: accepted_matrix_ids
           }}
        else
          {:error, :invalid_folder_format}
        end

      %{status: status, checked_at: checked_at, invalid_matrix_ids: invalid_matrix_ids}
      when status in [:unknown, :valid, :accepted, :invalid] and
             (is_nil(checked_at) or is_binary(checked_at)) and is_list(invalid_matrix_ids) ->
        if Enum.all?(invalid_matrix_ids, &is_binary/1) do
          {:ok,
           %{
             status: status,
             checked_at: checked_at,
             invalid_matrix_ids: invalid_matrix_ids,
             accepted_matrix_ids: []
           }}
        else
          {:error, :invalid_folder_format}
        end

      _ ->
        {:error, :invalid_folder_format}
    end
  end

  defp fetch_optional_manual_acceptances(record) when is_map(record) do
    manual_acceptances = Map.get(record, :manual_acceptances, %{})

    case manual_acceptances do
      map when is_map(map) ->
        valid? =
          Enum.all?(map, fn {matrix_id, per_position} ->
            is_binary(matrix_id) and is_map(per_position) and
              Enum.all?(per_position, fn {position_key, override} ->
                is_binary(position_key) and is_map(override)
              end)
          end)

        if valid?, do: {:ok, map}, else: {:error, :invalid_folder_format}

      _ ->
        {:error, :invalid_folder_format}
    end
  end

  defp fetch_optional_preset_sets(record, _matrix_ids)
       when is_map(record) do
    case {Map.get(record, :preset_sets), Map.get(record, :active_preset_set_id)} do
      {preset_sets, active_preset_set_id}
      when is_list(preset_sets) and is_binary(active_preset_set_id) ->
        with {:ok, normalized_preset_sets} <- normalize_preset_set_list(preset_sets),
             true <-
               Enum.any?(normalized_preset_sets, &(&1.id == String.trim(active_preset_set_id))) do
          {:ok, normalized_preset_sets, String.trim(active_preset_set_id)}
        else
          false -> {:error, :invalid_folder_format}
          {:error, reason} -> {:error, reason}
        end

      _ ->
        {:error, :invalid_folder_format}
    end
  end

  defp fetch_required_sets(record) when is_map(record) do
    case Map.get(record, :sets) do
      sets when is_list(sets) -> normalize_set_list(sets)
      _ -> {:error, :invalid_folder_format}
    end
  end

  defp normalize_set_list(sets) when is_list(sets) do
    with {:ok, normalized} <-
           Enum.reduce_while(sets, {:ok, []}, fn set, {:ok, acc} ->
             case normalize_set(set) do
               {:ok, normalized_set} -> {:cont, {:ok, acc ++ [normalized_set]}}
               {:error, reason} -> {:halt, {:error, reason}}
             end
           end),
         true <- normalized != [],
         true <- Enum.uniq(Enum.map(normalized, & &1.id)) == Enum.map(normalized, & &1.id) do
      {:ok, normalized}
    else
      false -> {:error, :invalid_folder_format}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_set(%{} = set) do
    with {:ok, id} <- parse_required_string(to_string(Map.get(set, :id, ""))),
         {:ok, name} <- parse_required_string(to_string(Map.get(set, :name, ""))),
         {:ok, description} <- parse_optional_string(Map.get(set, :description, "")),
         matrix_ids when is_list(matrix_ids) <- Map.get(set, :matrix_ids, []),
         true <- Enum.all?(matrix_ids, &is_binary/1),
         {:ok, leader_matrix_id} <-
           fetch_optional_leader(%{leader_matrix_id: Map.get(set, :leader_matrix_id)}),
         {:ok, manual_acceptances} <-
           fetch_optional_manual_acceptances(%{
             manual_acceptances: Map.get(set, :manual_acceptances, %{})
           }),
         {:ok, validity} <-
           fetch_optional_validity(%{validity: Map.get(set, :validity, default_validity())}),
         inserted_at when is_binary(inserted_at) <- Map.get(set, :inserted_at, now_iso8601()),
         updated_at when is_binary(updated_at) <- Map.get(set, :updated_at, inserted_at) do
      {:ok,
       %{
         id: id,
         name: name,
         description: description,
         matrix_ids: matrix_ids,
         leader_matrix_id: normalize_leader_matrix_id(matrix_ids, leader_matrix_id),
         manual_acceptances: prune_manual_acceptances(manual_acceptances, matrix_ids),
         validity: validity,
         inserted_at: inserted_at,
         updated_at: updated_at
       }}
    else
      _ -> {:error, :invalid_folder_format}
    end
  end

  defp normalize_set(_set), do: {:error, :invalid_folder_format}

  defp resolve_active_set_id(sets, stored_set_id) when is_list(sets) do
    cond do
      is_binary(stored_set_id) and Enum.any?(sets, &(&1.id == stored_set_id)) ->
        stored_set_id

      true ->
        sets |> List.first() |> Map.get(:id)
    end
  end

  defp active_set(%{} = group) do
    set_id = resolve_active_set_id(Map.get(group, :sets, []), Map.get(group, :active_set_id))
    Enum.find(Map.get(group, :sets, []), &(&1.id == set_id))
  end

  defp active_preset_set(%{} = group) do
    set_id =
      resolve_active_preset_set_id(
        Map.get(group, :preset_sets, []),
        Map.get(group, :active_preset_set_id)
      )

    Enum.find(Map.get(group, :preset_sets, []), &(&1.id == set_id))
  end

  defp resolve_active_preset_set_id(preset_sets, stored_set_id) when is_list(preset_sets) do
    cond do
      is_binary(stored_set_id) and Enum.any?(preset_sets, &(&1.id == stored_set_id)) ->
        stored_set_id

      true ->
        preset_sets |> List.first() |> Map.get(:id)
    end
  end

  defp resolve_active_preset_id(presets, stored_preset_id) when is_list(presets) do
    cond do
      is_binary(stored_preset_id) and Enum.any?(presets, &(&1.id == stored_preset_id)) ->
        stored_preset_id

      true ->
        presets |> List.first() |> Map.get(:id)
    end
  end

  defp normalize_leader_preset_id(presets, leader_preset_id) when is_list(presets) do
    preset_ids = Enum.map(presets, & &1.id)

    cond do
      preset_ids == [] ->
        nil

      is_binary(leader_preset_id) and String.trim(leader_preset_id) in preset_ids ->
        String.trim(leader_preset_id)

      true ->
        List.first(preset_ids)
    end
  end

  defp calculate_preset_set_validity([], _leader_preset_id) do
    %{status: :unknown, checked_at: nil, invalid_preset_ids: []}
  end

  defp calculate_preset_set_validity(presets, leader_preset_id) when is_list(presets) do
    leader_id = normalize_leader_preset_id(presets, leader_preset_id)
    now = now_iso8601()

    case Enum.find(presets, &(&1.id == leader_id)) do
      %{pad_sound_mbeats: leader_sound} when is_integer(leader_sound) ->
        invalid_preset_ids =
          presets
          |> Enum.reject(&(&1.id == leader_id))
          |> Enum.filter(fn preset ->
            not is_integer(preset.pad_sound_mbeats) or
              preset.pad_sound_mbeats != leader_sound
          end)
          |> Enum.map(& &1.id)

        if invalid_preset_ids == [] do
          %{status: :valid, checked_at: now, invalid_preset_ids: []}
        else
          %{status: :invalid, checked_at: now, invalid_preset_ids: invalid_preset_ids}
        end

      _ ->
        %{status: :unknown, checked_at: now, invalid_preset_ids: []}
    end
  end

  defp active_set_matrix_ids(%{} = group) do
    case active_set(group) do
      %{matrix_ids: matrix_ids} when is_list(matrix_ids) -> matrix_ids
      _ -> []
    end
  end

  defp active_set_leader_matrix_id(%{} = group) do
    case active_set(group) do
      %{leader_matrix_id: leader_matrix_id} when is_binary(leader_matrix_id) -> leader_matrix_id
      _ -> nil
    end
  end

  defp active_set_manual_acceptances(%{} = group) do
    case active_set(group) do
      %{manual_acceptances: manual_acceptances} when is_map(manual_acceptances) ->
        manual_acceptances

      _ ->
        %{}
    end
  end

  defp update_active_set(%{} = group, update_fun) when is_function(update_fun, 1) do
    set_id = resolve_active_set_id(Map.get(group, :sets, []), Map.get(group, :active_set_id))

    updated_sets =
      Enum.map(Map.get(group, :sets, []), fn set ->
        if set.id == set_id, do: update_fun.(set), else: set
      end)

    group
    |> Map.put(:sets, updated_sets)
    |> Map.put(:active_set_id, set_id)
  end

  defp fetch_group_for_matrix_creation(group_id, nil), do: fetch_folder(group_id)

  defp fetch_group_for_matrix_creation(group_id, set_id) when is_binary(set_id) do
    with {:ok, _group} <- set_group_active_set(group_id, set_id),
         {:ok, group} <- fetch_folder(group_id) do
      {:ok, group}
    end
  end

  defp next_set_name(group) do
    "Set #{length(Map.get(group, :sets, [])) + 1}"
  end

  defp next_preset_set_name(group) do
    "Set #{length(Map.get(group, :preset_sets, [])) + 1}"
  end

  defp all_group_matrix_ids(group) when is_map(group) do
    group
    |> Map.get(:sets, [])
    |> Enum.flat_map(&Map.get(&1, :matrix_ids, []))
    |> Enum.uniq()
  end

  defp default_set(name, now) do
    %{
      id: generate_unique_set_id(),
      name: name,
      description: "",
      matrix_ids: [],
      leader_matrix_id: nil,
      manual_acceptances: %{},
      validity: default_validity(),
      inserted_at: now,
      updated_at: now
    }
  end

  defp default_preset_set(name, now, presets) when is_list(presets) do
    leader_preset_id = normalize_leader_preset_id(presets, nil)
    active_preset_id = resolve_active_preset_id(presets, leader_preset_id)

    %{
      id: generate_unique_preset_set_id(),
      name: name,
      description: "",
      bpm: @default_bpm,
      frame_mbeats: @default_frame_mbeats,
      time_signature: @default_time_signature,
      presets: presets,
      leader_preset_id: leader_preset_id,
      active_preset_id: active_preset_id,
      validity: calculate_preset_set_validity(presets, leader_preset_id),
      inserted_at: now,
      updated_at: now
    }
  end

  defp default_preset_set(name, now, _presets) do
    default = default_preset()
    default_preset_set(name, now, [default])
  end

  defp persist_folder(%{} = folder) do
    active_preset_set_id =
      resolve_active_preset_set_id(
        Map.get(folder, :preset_sets, []),
        Map.get(folder, :active_preset_set_id)
      )

    normalized =
      folder
      |> Map.put(:active_set_id, resolve_active_set_id(folder.sets, folder.active_set_id))
      |> Map.put(:active_preset_set_id, active_preset_set_id)

    stored =
      normalized
      |> Map.drop([
        :matrix_ids,
        :leader_matrix_id,
        :manual_acceptances,
        :presets,
        :active_preset_id,
        :preset_set_default_bpm,
        :preset_set_default_frame_mbeats,
        :preset_set_default_time_signature
      ])

    with :ok <- write_term_file(folder_path(normalized.id), stored) do
      {:ok, normalized}
    end
  end

  defp parse_required_string(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:error, :name_required}, else: {:ok, trimmed}
  end

  defp parse_required_string(_value), do: {:error, :name_required}

  defp parse_optional_string(value) when is_binary(value), do: {:ok, String.trim(value)}
  defp parse_optional_string(_value), do: {:error, :invalid_description}

  defp parse_positive_integer(value) when is_integer(value) and value > 0, do: {:ok, value}

  defp parse_positive_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed > 0 -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  defp parse_positive_integer(_value), do: {:error, :invalid_integer}

  defp parse_frame_mbeats(value) do
    with {:ok, parsed_value} <- parse_positive_integer(value),
         true <- rem(1000, parsed_value) == 0 do
      {:ok, parsed_value}
    else
      false -> {:error, :invalid_frame_mbeats}
      {:error, _reason} -> {:error, :invalid_frame_mbeats}
    end
  end

  defp parse_time_signature({num, den}) do
    with {:ok, parsed_num} <- parse_positive_integer(num),
         {:ok, parsed_den} <- parse_positive_integer(den) do
      {:ok, {parsed_num, parsed_den}}
    else
      {:error, _reason} -> {:error, :invalid_time_signature}
    end
  end

  defp parse_time_signature(_value), do: {:error, :invalid_time_signature}

  defp default_validity do
    %{status: :unknown, checked_at: nil, invalid_matrix_ids: [], accepted_matrix_ids: []}
  end

  defp default_preset do
    blueprint_id = SampleBlueprint.default_blueprint_id()

    additional_params =
      case SampleBlueprint.default_additional_params(blueprint_id) do
        {:ok, params} when is_map(params) -> params
        _ -> %{}
      end

    %{
      id: generate_unique_preset_id("preset_default"),
      name: "Default",
      machine: %{blueprint_id: blueprint_id, additional_params: additional_params},
      color: nil,
      pad_sound_mbeats: 4000,
      pad_silence_mbeats: 0
    }
  end

  defp normalize_preset_list(presets) when is_list(presets) do
    with {:ok, normalized} <-
           Enum.reduce_while(presets, {:ok, []}, fn preset, {:ok, acc} ->
             case normalize_preset(preset) do
               {:ok, normalized_preset} -> {:cont, {:ok, acc ++ [normalized_preset]}}
               {:error, reason} -> {:halt, {:error, reason}}
             end
           end),
         true <- normalized != [],
         true <- unique_preset_ids?(normalized) do
      {:ok, normalized}
    else
      false -> {:error, :invalid_preset}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_preset_set_list(preset_sets) when is_list(preset_sets) do
    with {:ok, normalized} <-
           Enum.reduce_while(preset_sets, {:ok, []}, fn preset_set, {:ok, acc} ->
             case normalize_preset_set(preset_set) do
               {:ok, normalized_preset_set} -> {:cont, {:ok, acc ++ [normalized_preset_set]}}
               {:error, reason} -> {:halt, {:error, reason}}
             end
           end),
         true <- normalized != [],
         true <- Enum.uniq(Enum.map(normalized, & &1.id)) == Enum.map(normalized, & &1.id) do
      {:ok, normalized}
    else
      false -> {:error, :invalid_preset}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_preset_set(%{} = attrs) do
    id = attrs[:id] || attrs["id"]
    name = attrs[:name] || attrs["name"]
    description = attrs[:description] || attrs["description"] || ""
    bpm = attrs[:bpm] || attrs["bpm"] || @default_bpm
    frame_mbeats = attrs[:frame_mbeats] || attrs["frame_mbeats"] || @default_frame_mbeats

    time_signature =
      attrs[:time_signature] || attrs["time_signature"] || @default_time_signature

    presets = attrs[:presets] || attrs["presets"] || []
    leader_preset_id = attrs[:leader_preset_id] || attrs["leader_preset_id"]
    active_preset_id = attrs[:active_preset_id] || attrs["active_preset_id"]
    validity = attrs[:validity] || attrs["validity"]
    inserted_at = attrs[:inserted_at] || attrs["inserted_at"] || now_iso8601()
    updated_at = attrs[:updated_at] || attrs["updated_at"] || inserted_at

    with {:ok, normalized_id} <- parse_required_string(to_string(id || "")),
         {:ok, normalized_name} <- parse_required_string(to_string(name || "")),
         {:ok, normalized_description} <- parse_optional_string(to_string(description)),
         {:ok, normalized_bpm} <- parse_positive_integer(bpm),
         {:ok, normalized_frame_mbeats} <- parse_frame_mbeats(frame_mbeats),
         {:ok, normalized_time_signature} <- parse_time_signature(time_signature),
         {:ok, normalized_presets} <- normalize_preset_list(presets),
         leader_id <- normalize_leader_preset_id(normalized_presets, leader_preset_id),
         active_id <- resolve_active_preset_id(normalized_presets, active_preset_id || leader_id),
         {:ok, normalized_validity} <-
           normalize_preset_set_validity(
             validity || calculate_preset_set_validity(normalized_presets, leader_id)
           ),
         true <- is_binary(inserted_at),
         true <- is_binary(updated_at) do
      {:ok,
       %{
         id: normalized_id,
         name: normalized_name,
         description: normalized_description,
         bpm: normalized_bpm,
         frame_mbeats: normalized_frame_mbeats,
         time_signature: normalized_time_signature,
         presets: normalized_presets,
         leader_preset_id: leader_id,
         active_preset_id: active_id,
         validity: normalized_validity,
         inserted_at: inserted_at,
         updated_at: updated_at
       }}
    else
      false -> {:error, :invalid_preset}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_preset_set(_attrs), do: {:error, :invalid_preset}

  defp normalize_preset_set_validity(validity) when is_map(validity) do
    case validity do
      %{status: status, checked_at: checked_at, invalid_preset_ids: invalid_preset_ids}
      when status in [:unknown, :valid, :invalid] and
             (is_nil(checked_at) or is_binary(checked_at)) and is_list(invalid_preset_ids) ->
        if Enum.all?(invalid_preset_ids, &is_binary/1) do
          {:ok, %{status: status, checked_at: checked_at, invalid_preset_ids: invalid_preset_ids}}
        else
          {:error, :invalid_preset}
        end

      _ ->
        {:error, :invalid_preset}
    end
  end

  defp normalize_preset_set_validity(_validity), do: {:error, :invalid_preset}

  defp normalize_preset(%{} = attrs) do
    id = attrs[:id] || attrs["id"]
    name = attrs[:name] || attrs["name"]
    machine = attrs[:machine] || attrs["machine"]
    pad_sound_mbeats = attrs[:pad_sound_mbeats] || attrs["pad_sound_mbeats"]

    pad_silence_mbeats =
      attrs[:pad_silence_mbeats] || attrs["pad_silence_mbeats"] || 0

    color = attrs[:color] || attrs["color"]

    with {:ok, normalized_id} <- parse_required_string(to_string(id || "")),
         {:ok, normalized_name} <- parse_required_string(to_string(name || "")),
         {:ok, normalized_color} <- normalize_optional_preset_color(color),
         true <- is_map(machine),
         true <- is_integer(pad_sound_mbeats) and pad_sound_mbeats > 0,
         true <- is_integer(pad_silence_mbeats) and pad_silence_mbeats >= 0 do
      {:ok,
       %{
         id: normalized_id,
         name: normalized_name,
         machine: machine,
         color: normalized_color,
         pad_sound_mbeats: pad_sound_mbeats,
         pad_silence_mbeats: pad_silence_mbeats
       }}
    else
      false -> {:error, :invalid_preset}
      {:error, reason} -> {:error, reason}
    end
  end

  defp normalize_preset(_attrs), do: {:error, :invalid_preset}

  defp unique_preset_ids?(presets) when is_list(presets) do
    ids = Enum.map(presets, & &1.id)
    Enum.uniq(ids) == ids
  end

  defp normalize_optional_preset_color(nil), do: {:ok, nil}

  defp normalize_optional_preset_color(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:ok, nil}, else: {:ok, trimmed}
  end

  defp normalize_optional_preset_color(_value), do: {:error, :invalid_preset}

  defp preset_locked_by_samples?(group, preset_id)
       when is_map(group) and is_binary(preset_id) do
    Enum.any?(all_group_matrix_ids(group), fn matrix_id ->
      Mensch.SampleDb.has_sample_for_chord_matrix_preset?(matrix_id, preset_id)
    end)
  end

  defp ensure_preset_set_unlocked(group, preset_set) when is_map(group) and is_map(preset_set) do
    if Enum.any?(Map.get(preset_set, :presets, []), &preset_locked_by_samples?(group, &1.id)) do
      {:error, :preset_set_locked_by_sample}
    else
      :ok
    end
  end

  defp normalize_leader_matrix_id(matrix_ids, leader_matrix_id) when is_list(matrix_ids) do
    cond do
      matrix_ids == [] ->
        nil

      is_binary(leader_matrix_id) and leader_matrix_id in matrix_ids ->
        leader_matrix_id

      true ->
        List.first(matrix_ids)
    end
  end

  defp calculate_group_validity(%{matrix_ids: []}) do
    default_validity()
  end

  defp calculate_group_validity(
         %{matrix_ids: matrix_ids, manual_acceptances: manual_acceptances} = group
       )
       when is_list(matrix_ids) and is_map(manual_acceptances) do
    leader_id = normalize_leader_matrix_id(matrix_ids, Map.get(group, :leader_matrix_id))

    if is_nil(leader_id) do
      default_validity()
    else
      other_ids = Enum.reject(matrix_ids, &(&1 == leader_id))
      now = now_iso8601()

      case ChordMatrices.fetch_chord_matrix(leader_id) do
        {:ok, leader_record} ->
          {invalid_matrix_ids, accepted_matrix_ids} =
            Enum.reduce(other_ids, {[], []}, fn matrix_id, {invalid_acc, accepted_acc} ->
              case ChordMatrices.fetch_chord_matrix(matrix_id) do
                {:ok, matrix_record} ->
                  candidate = matrix_record.chord_matrix
                  leader = leader_record.chord_matrix

                  expectations = nonconforming_expectations(leader, candidate)

                  accepted_positions =
                    accepted_positions_for_matrix(
                      manual_acceptances,
                      matrix_id,
                      leader,
                      candidate,
                      expectations
                    )

                  unresolved_pad_count =
                    expectations
                    |> Map.keys()
                    |> Enum.reject(&MapSet.member?(accepted_positions, &1))
                    |> length()

                  matrix_overrides = Map.get(manual_acceptances, matrix_id, %{})

                  missing_rows = missing_row_indices(leader, candidate)
                  missing_columns = missing_column_indices(leader, candidate)
                  extra_rows = extra_row_indices(leader, candidate)
                  extra_columns = extra_column_indices(leader, candidate)

                  accepted_missing_rows = accepted_missing_indices(matrix_overrides, :row)
                  accepted_missing_columns = accepted_missing_indices(matrix_overrides, :column)
                  accepted_scope_rows = accepted_scope_indices(matrix_overrides, :row)
                  accepted_scope_columns = accepted_scope_indices(matrix_overrides, :column)

                  unresolved_missing_rows =
                    Enum.reject(missing_rows, &MapSet.member?(accepted_missing_rows, &1))

                  unresolved_missing_columns =
                    Enum.reject(missing_columns, &MapSet.member?(accepted_missing_columns, &1))

                  unresolved_extra_rows =
                    Enum.reject(extra_rows, &MapSet.member?(accepted_scope_rows, &1))

                  unresolved_extra_columns =
                    Enum.reject(extra_columns, &MapSet.member?(accepted_scope_columns, &1))

                  accepted_any? =
                    MapSet.size(accepted_positions) > 0 or
                      accepted_missing_rows != MapSet.new() or
                      accepted_missing_columns != MapSet.new() or
                      accepted_scope_rows != MapSet.new() or
                      accepted_scope_columns != MapSet.new()

                  cond do
                    unresolved_pad_count == 0 and
                      unresolved_missing_rows == [] and
                      unresolved_missing_columns == [] and
                      unresolved_extra_rows == [] and
                      unresolved_extra_columns == [] and not accepted_any? ->
                      {invalid_acc, accepted_acc}

                    unresolved_pad_count == 0 and
                      unresolved_missing_rows == [] and
                      unresolved_missing_columns == [] and
                      unresolved_extra_rows == [] and
                        unresolved_extra_columns == [] ->
                      {invalid_acc, [matrix_id | accepted_acc]}

                    true ->
                      {[matrix_id | invalid_acc], accepted_acc}
                  end

                {:error, _reason} ->
                  {[matrix_id | invalid_acc], accepted_acc}
              end
            end)

          invalid_matrix_ids = Enum.reverse(invalid_matrix_ids)
          accepted_matrix_ids = Enum.reverse(accepted_matrix_ids)

          if invalid_matrix_ids != [] do
            %{
              status: :invalid,
              checked_at: now,
              invalid_matrix_ids: invalid_matrix_ids,
              accepted_matrix_ids: accepted_matrix_ids
            }
          else
            status = if accepted_matrix_ids == [], do: :valid, else: :accepted

            %{
              status: status,
              checked_at: now,
              invalid_matrix_ids: [],
              accepted_matrix_ids: accepted_matrix_ids
            }
          end

        {:error, _reason} ->
          %{
            status: :invalid,
            checked_at: now,
            invalid_matrix_ids: other_ids,
            accepted_matrix_ids: []
          }
      end
    end
  end

  defp calculate_group_validity(%{matrix_ids: matrix_ids} = group) when is_list(matrix_ids) do
    calculate_group_validity(%{
      matrix_ids: matrix_ids,
      leader_matrix_id: Map.get(group, :leader_matrix_id),
      manual_acceptances: %{}
    })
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
    |> Enum.find(fn group -> matrix_id in all_group_matrix_ids(group) end)
    |> case do
      nil -> {:error, :not_found}
      group -> {:ok, group}
    end
  end

  defp accepted_positions_for_matrix(
         manual_acceptances,
         matrix_id,
         leader,
         candidate,
         expectations
       )
       when is_map(manual_acceptances) and is_binary(matrix_id) and is_map(expectations) do
    matrix_overrides = Map.get(manual_acceptances, matrix_id, %{})

    expectations
    |> Map.keys()
    |> Enum.reduce(MapSet.new(), fn {row, column} = position, acc ->
      position_key = position_key(row, column)

      override = Map.get(matrix_overrides, position_key)

      leader_assignment = ChordMatrix.assignment_at(leader, row, column)
      candidate_assignment = ChordMatrix.assignment_at(candidate, row, column)

      if is_map(override) and
           Map.get(override, :leader_essence) == assignment_essence(leader_assignment) and
           assignment_essence(leader_assignment) != assignment_essence(candidate_assignment) do
        MapSet.put(acc, position)
      else
        acc
      end
    end)
  end

  defp accepted_override_source_for_position(manual_acceptances, matrix_id, row, column)
       when is_map(manual_acceptances) and is_binary(matrix_id) and is_integer(row) and
              is_integer(column) do
    matrix_overrides = Map.get(manual_acceptances, matrix_id, %{})

    case Map.get(matrix_overrides, position_key(row, column)) do
      %{source: source} when is_map(source) -> source
      _ -> %{scope: :pad, row: row, column: column}
    end
  end

  defp accepted_override_source_for_position(_manual_acceptances, _matrix_id, row, column),
    do: %{scope: :pad, row: row, column: column}

  defp prune_manual_acceptances(manual_acceptances, matrix_ids)
       when is_map(manual_acceptances) and is_list(matrix_ids) do
    allowed = MapSet.new(matrix_ids)

    manual_acceptances
    |> Enum.filter(fn {matrix_id, _per_position} -> MapSet.member?(allowed, matrix_id) end)
    |> Map.new()
  end

  defp position_key(row, column) when is_integer(row) and is_integer(column),
    do: "#{row}:#{column}"

  defp scope_key(:row, index) when is_integer(index), do: "scope:row:#{index}"
  defp scope_key(:column, index) when is_integer(index), do: "scope:column:#{index}"
  defp scope_key(_scope, _index), do: nil

  defp missing_scope_key(:row, index) when is_integer(index), do: "missing:row:#{index}"
  defp missing_scope_key(:column, index) when is_integer(index), do: "missing:column:#{index}"
  defp missing_scope_key(_scope, _index), do: nil

  defp accept_group_matrix_axis_override(group_id, matrix_id, axis, index)
       when axis in [:row, :column] and is_integer(index) and index >= 0 do
    with {:ok, group} <- fetch_folder(group_id),
         true <- matrix_id in active_set_matrix_ids(group),
         leader_id when is_binary(leader_id) <- active_set_leader_matrix_id(group),
         true <- leader_id != matrix_id,
         {:ok, leader_record} <- ChordMatrices.fetch_chord_matrix(leader_id),
         {:ok, matrix_record} <- ChordMatrices.fetch_chord_matrix(matrix_id) do
      leader = leader_record.chord_matrix
      candidate = matrix_record.chord_matrix
      expectations = nonconforming_expectations(leader, candidate)

      row_col_positions =
        expectations
        |> Enum.filter(fn {{row, column}, _label} ->
          case axis do
            :row -> row == index
            :column -> column == index
          end
        end)

      extra_scope? =
        case axis do
          :row -> index >= leader.number_rows and index < candidate.number_rows
          :column -> index >= leader.number_columns and index < candidate.number_columns
        end

      if row_col_positions == [] and not extra_scope? do
        {:error, :scope_not_nonconforming}
      else
        matrix_overrides = Map.get(active_set_manual_acceptances(group), matrix_id, %{})

        merged_overrides_with_pads =
          Enum.reduce(row_col_positions, matrix_overrides, fn {{row, column}, _label}, acc ->
            leader_assignment =
              if row < leader.number_rows and column < leader.number_columns do
                ChordMatrix.assignment_at(leader, row, column)
              else
                nil
              end

            Map.put(acc, position_key(row, column), %{
              leader_essence: assignment_essence(leader_assignment),
              source: %{scope: axis, index: index},
              accepted_at: now_iso8601()
            })
          end)

        merged_overrides =
          case scope_key(axis, index) do
            key when is_binary(key) ->
              Map.put(merged_overrides_with_pads, key, %{
                source: %{scope: axis, index: index},
                accepted_at: now_iso8601()
              })

            _ ->
              merged_overrides_with_pads
          end

        manual_acceptances =
          Map.put(active_set_manual_acceptances(group), matrix_id, merged_overrides)

        matrix_ids = active_set_matrix_ids(group)
        leader_matrix_id = active_set_leader_matrix_id(group)

        validity =
          calculate_group_validity(%{
            matrix_ids: matrix_ids,
            leader_matrix_id: leader_matrix_id,
            manual_acceptances: manual_acceptances
          })

        now = now_iso8601()

        updated =
          group
          |> update_active_set(fn set ->
            %{set | manual_acceptances: manual_acceptances, validity: validity, updated_at: now}
          end)
          |> Map.put(:updated_at, now)

        persist_folder(updated)
      end
    else
      false -> {:error, :invalid_pad}
      nil -> {:error, :leader_missing}
      {:error, reason} -> {:error, reason}
    end
  end

  defp remove_group_matrix_axis_override(group_id, matrix_id, axis, index)
       when axis in [:row, :column] and is_integer(index) and index >= 0 do
    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      per_position
      |> Enum.reject(fn {_position, override} ->
        override_scope_matches?(override, axis, index)
      end)
      |> Map.new()
    end)
  end

  defp accept_group_matrix_missing_dimension_override(group_id, matrix_id, axis, index)
       when axis in [:row, :column] and is_integer(index) and index >= 0 do
    with {:ok, group} <- fetch_folder(group_id),
         true <- matrix_id in active_set_matrix_ids(group),
         leader_id when is_binary(leader_id) <- active_set_leader_matrix_id(group),
         true <- leader_id != matrix_id,
         {:ok, leader_record} <- ChordMatrices.fetch_chord_matrix(leader_id),
         {:ok, matrix_record} <- ChordMatrices.fetch_chord_matrix(matrix_id),
         true <-
           missing_dimension_index?(
             leader_record.chord_matrix,
             matrix_record.chord_matrix,
             axis,
             index
           ),
         key when is_binary(key) <- missing_scope_key(axis, index) do
      matrix_overrides = Map.get(active_set_manual_acceptances(group), matrix_id, %{})

      merged_overrides =
        Map.put(matrix_overrides, key, %{
          source: %{scope: {:missing, axis}, index: index},
          accepted_at: now_iso8601()
        })

      manual_acceptances =
        Map.put(active_set_manual_acceptances(group), matrix_id, merged_overrides)

      matrix_ids = active_set_matrix_ids(group)
      leader_matrix_id = active_set_leader_matrix_id(group)

      validity =
        calculate_group_validity(%{
          matrix_ids: matrix_ids,
          leader_matrix_id: leader_matrix_id,
          manual_acceptances: manual_acceptances
        })

      now = now_iso8601()

      updated =
        group
        |> update_active_set(fn set ->
          %{set | manual_acceptances: manual_acceptances, validity: validity, updated_at: now}
        end)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :invalid_pad}
      nil -> {:error, :leader_missing}
      {:error, reason} -> {:error, reason}
    end
  end

  defp remove_group_matrix_missing_dimension_override(group_id, matrix_id, axis, index)
       when axis in [:row, :column] and is_integer(index) and index >= 0 do
    key = missing_scope_key(axis, index)

    drop_group_matrix_overrides(group_id, matrix_id, fn per_position ->
      if is_binary(key), do: Map.delete(per_position, key), else: per_position
    end)
  end

  defp override_scope_matches?(override, axis, index) when is_map(override) do
    case Map.get(override, :source) do
      %{scope: ^axis, index: ^index} -> true
      _ -> false
    end
  end

  defp override_scope_matches?(_override, _axis, _index), do: false

  defp accepted_missing_indices(matrix_overrides, axis)
       when is_map(matrix_overrides) and axis in [:row, :column] do
    prefix = "missing:#{axis}:"

    matrix_overrides
    |> Map.keys()
    |> Enum.reduce(MapSet.new(), fn key, acc ->
      if String.starts_with?(key, prefix) do
        case String.replace_prefix(key, prefix, "") |> Integer.parse() do
          {parsed, ""} when parsed >= 0 -> MapSet.put(acc, parsed)
          _ -> acc
        end
      else
        acc
      end
    end)
  end

  defp accepted_missing_indices(_matrix_overrides, _axis), do: MapSet.new()

  defp accepted_scope_indices(matrix_overrides, axis)
       when is_map(matrix_overrides) and axis in [:row, :column] do
    prefix = "scope:#{axis}:"

    matrix_overrides
    |> Map.keys()
    |> Enum.reduce(MapSet.new(), fn key, acc ->
      if String.starts_with?(key, prefix) do
        case String.replace_prefix(key, prefix, "") |> Integer.parse() do
          {parsed, ""} when parsed >= 0 -> MapSet.put(acc, parsed)
          _ -> acc
        end
      else
        acc
      end
    end)
  end

  defp accepted_scope_indices(_matrix_overrides, _axis), do: MapSet.new()

  defp missing_row_indices(leader, candidate) do
    if candidate.number_rows < leader.number_rows do
      Enum.to_list(candidate.number_rows..(leader.number_rows - 1))
    else
      []
    end
  end

  defp missing_column_indices(leader, candidate) do
    if candidate.number_columns < leader.number_columns do
      Enum.to_list(candidate.number_columns..(leader.number_columns - 1))
    else
      []
    end
  end

  defp extra_row_indices(leader, candidate) do
    if candidate.number_rows > leader.number_rows do
      Enum.to_list(leader.number_rows..(candidate.number_rows - 1))
    else
      []
    end
  end

  defp extra_column_indices(leader, candidate) do
    if candidate.number_columns > leader.number_columns do
      Enum.to_list(leader.number_columns..(candidate.number_columns - 1))
    else
      []
    end
  end

  defp missing_dimension_index?(leader, candidate, :row, index) do
    candidate.number_rows < leader.number_rows and index >= candidate.number_rows and
      index < leader.number_rows
  end

  defp missing_dimension_index?(leader, candidate, :column, index) do
    candidate.number_columns < leader.number_columns and index >= candidate.number_columns and
      index < leader.number_columns
  end

  defp parse_position_key(position) when is_binary(position) do
    case String.split(position, ":", parts: 2) do
      [row_str, column_str] ->
        with {row, ""} <- Integer.parse(row_str),
             {column, ""} <- Integer.parse(column_str),
             true <- row >= 0 and column >= 0 do
          {row, column}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp parse_position_key(_position), do: :error

  defp parse_scope_key(position) when is_binary(position) do
    case String.split(position, ":", parts: 3) do
      ["scope", axis, index_str] ->
        with axis when axis in ["row", "column"] <- axis,
             {index, ""} <- Integer.parse(index_str),
             true <- index >= 0 do
          parsed_axis = if(axis == "row", do: :row, else: :column)
          {parsed_axis, index}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp parse_scope_key(_position), do: :error

  defp parse_missing_scope_key(position) when is_binary(position) do
    case String.split(position, ":", parts: 3) do
      ["missing", axis, index_str] ->
        with axis when axis in ["row", "column"] <- axis,
             {index, ""} <- Integer.parse(index_str),
             true <- index >= 0 do
          parsed_axis = if(axis == "row", do: :row, else: :column)
          {parsed_axis, index}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  defp parse_missing_scope_key(_position), do: :error

  defp drop_group_matrix_overrides(group_id, matrix_id, transform)
       when is_binary(group_id) and is_binary(matrix_id) and is_function(transform, 1) do
    with {:ok, group} <- fetch_folder(group_id),
         true <- matrix_id in active_set_matrix_ids(group) do
      current_manual_acceptances = active_set_manual_acceptances(group)
      per_position = current_manual_acceptances |> Map.get(matrix_id, %{})
      transformed = transform.(per_position)

      manual_acceptances =
        if transformed == %{} do
          Map.delete(current_manual_acceptances, matrix_id)
        else
          Map.put(current_manual_acceptances, matrix_id, transformed)
        end

      matrix_ids = active_set_matrix_ids(group)
      leader_matrix_id = active_set_leader_matrix_id(group)

      validity =
        calculate_group_validity(%{
          matrix_ids: matrix_ids,
          leader_matrix_id: leader_matrix_id,
          manual_acceptances: manual_acceptances
        })

      now = now_iso8601()

      updated =
        group
        |> update_active_set(fn set ->
          %{set | manual_acceptances: manual_acceptances, validity: validity, updated_at: now}
        end)
        |> Map.put(:updated_at, now)

      persist_folder(updated)
    else
      false -> {:error, :invalid_pad}
      {:error, reason} -> {:error, reason}
    end
  end

  defp unique_id do
    timestamp =
      DateTime.utc_now() |> DateTime.truncate(:second) |> Calendar.strftime("%Y_%m_%d_%H_%M_%S")

    suffix = System.unique_integer([:positive, :monotonic])
    candidate = "chord_matrix_folder_#{timestamp}_#{suffix}"

    if File.exists?(folder_path(candidate)) do
      unique_id()
    else
      candidate
    end
  end

  defp load_chord_matrix_records do
    dir = chord_matrix_storage_dir() |> ensure_storage_dir!()

    records =
      dir
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".exs"))
      |> Enum.map(fn filename ->
        id = Path.rootname(filename)

        case ChordMatrices.fetch_chord_matrix(id) do
          {:ok, record} -> {:ok, record}
          {:error, reason} -> {:error, reason}
        end
      end)

    case Enum.find(records, &match?({:error, _}, &1)) do
      nil -> {:ok, Enum.map(records, fn {:ok, record} -> record end)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp ensure_unique_matrix_preset_ids(matrix_records, used_ids) do
    matrix_records
    |> Enum.sort_by(& &1.id)
    |> Enum.reduce({[], %{}, used_ids}, fn record, {acc_records, acc_renames, acc_used_ids} ->
      chord_matrix = record.chord_matrix

      {updated_presets, preset_renames, next_used_ids} =
        ensure_unique_presets(chord_matrix.presets, acc_used_ids)

      mapped_active_preset_id =
        Map.get(preset_renames, chord_matrix.active_preset_id, chord_matrix.active_preset_id)

      active_preset_id = resolve_active_preset_id(updated_presets, mapped_active_preset_id)

      updated_record =
        if preset_renames == %{} and active_preset_id == chord_matrix.active_preset_id do
          Map.put(record, :__changed__, false)
        else
          chord_matrix_attrs =
            chord_matrix
            |> Map.from_struct()
            |> Map.put(:presets, updated_presets)
            |> Map.put(:active_preset_id, active_preset_id)

          {:ok, normalized_chord_matrix} = ChordMatrix.new(chord_matrix_attrs)

          record
          |> Map.put(:chord_matrix, normalized_chord_matrix)
          |> Map.put(:updated_at, now_iso8601())
          |> Map.put(:__changed__, true)
        end

      next_renames =
        if preset_renames == %{} do
          acc_renames
        else
          Map.put(acc_renames, record.id, preset_renames)
        end

      {[updated_record | acc_records], next_renames, next_used_ids}
    end)
    |> then(fn {records, renames, seen_ids} -> {Enum.reverse(records), renames, seen_ids} end)
  end

  defp ensure_unique_group_preset_ids(groups, used_ids) do
    groups
    |> Enum.sort_by(& &1.id)
    |> Enum.reduce({[], %{}, used_ids}, fn group, {acc_groups, acc_renames, acc_used_ids} ->
      {updated_preset_sets, group_rename_candidates, next_used_ids} =
        Enum.reduce(group.preset_sets, {[], [], acc_used_ids}, fn preset_set,
                                                                  {set_acc, rename_acc,
                                                                   set_used_ids} ->
          {updated_presets, preset_renames, preset_used_ids} =
            ensure_unique_presets(preset_set.presets, set_used_ids)

          mapped_leader =
            Map.get(preset_renames, preset_set.leader_preset_id, preset_set.leader_preset_id)

          leader_preset_id = normalize_leader_preset_id(updated_presets, mapped_leader)

          mapped_active =
            Map.get(preset_renames, preset_set.active_preset_id, preset_set.active_preset_id)

          active_preset_id =
            resolve_active_preset_id(updated_presets, mapped_active || leader_preset_id)

          validity = calculate_preset_set_validity(updated_presets, leader_preset_id)

          updated_set =
            if preset_renames == %{} and leader_preset_id == preset_set.leader_preset_id and
                 active_preset_id == preset_set.active_preset_id do
              preset_set
            else
              %{
                preset_set
                | presets: updated_presets,
                  leader_preset_id: leader_preset_id,
                  active_preset_id: active_preset_id,
                  validity: validity,
                  updated_at: now_iso8601()
              }
            end

          next_rename_acc =
            if preset_renames == %{} do
              rename_acc
            else
              [preset_renames | rename_acc]
            end

          {[updated_set | set_acc], next_rename_acc, preset_used_ids}
        end)

      updated_preset_sets = Enum.reverse(updated_preset_sets)

      final_preset_ids =
        MapSet.new(Enum.flat_map(updated_preset_sets, &Enum.map(&1.presets, fn p -> p.id end)))

      group_rename_map = build_group_rename_map(group_rename_candidates, final_preset_ids)

      group_changed? =
        group_rename_candidates != [] or updated_preset_sets != group.preset_sets

      updated_group =
        if group_changed? do
          %{
            group
            | preset_sets: updated_preset_sets,
              updated_at: now_iso8601()
          }
          |> Map.put(:__changed__, true)
        else
          Map.put(group, :__changed__, false)
        end

      next_group_renames =
        if group_rename_map == %{} do
          acc_renames
        else
          Map.put(acc_renames, group.id, group_rename_map)
        end

      {[updated_group | acc_groups], next_group_renames, next_used_ids}
    end)
    |> then(fn {result_groups, result_renames, seen_ids} ->
      {Enum.reverse(result_groups), result_renames, seen_ids}
    end)
  end

  defp ensure_unique_presets(presets, used_ids) do
    Enum.reduce(presets, {[], %{}, used_ids}, fn preset,
                                                 {acc_presets, acc_renames, acc_used_ids} ->
      preset_id = Map.get(preset, :id)

      {next_id, next_used_ids} =
        if is_binary(preset_id) and preset_id != "" and
             not MapSet.member?(acc_used_ids, preset_id) do
          {preset_id, MapSet.put(acc_used_ids, preset_id)}
        else
          generated = do_generate_unique_preset_id(acc_used_ids, preset_id)
          {generated, MapSet.put(acc_used_ids, generated)}
        end

      next_preset = if next_id == preset_id, do: preset, else: %{preset | id: next_id}

      next_renames =
        if next_id == preset_id do
          acc_renames
        else
          Map.put(acc_renames, preset_id, next_id)
        end

      {[next_preset | acc_presets], next_renames, next_used_ids}
    end)
    |> then(fn {presets_acc, renames, seen_ids} ->
      {Enum.reverse(presets_acc), renames, seen_ids}
    end)
  end

  defp build_group_rename_map(group_rename_candidates, final_preset_ids) do
    group_rename_candidates
    |> Enum.reverse()
    |> Enum.reduce(%{}, fn renames, acc ->
      Enum.reduce(renames, acc, fn {old_id, new_id}, map_acc ->
        if is_binary(old_id) and old_id != "" and new_id != old_id and
             not MapSet.member?(final_preset_ids, old_id) do
          Map.put(map_acc, old_id, new_id)
        else
          map_acc
        end
      end)
    end)
  end

  defp persist_updated_matrix_records(matrix_records) do
    Enum.reduce_while(matrix_records, :ok, fn record, :ok ->
      if Map.get(record, :__changed__, false) do
        file_path = chord_matrix_path(record.id)

        persisted =
          record
          |> Map.drop([:__changed__])
          |> Map.put(:version, Map.get(record, :version, 9))

        case write_term_file(file_path, persisted) do
          :ok -> {:cont, :ok}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      else
        {:cont, :ok}
      end
    end)
  end

  defp persist_updated_groups(groups) do
    Enum.reduce_while(groups, :ok, fn group, :ok ->
      if Map.get(group, :__changed__, false) do
        group_to_persist = Map.drop(group, [:__changed__])

        case persist_folder(group_to_persist) do
          {:ok, _group} -> {:cont, :ok}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      else
        {:cont, :ok}
      end
    end)
  end

  defp remap_sample_preset_ids(matrix_preset_renames, group_preset_renames) do
    updated_count =
      SampleDb.default_samples()
      |> Enum.reduce_while(0, fn %SampleDefinition{} = sample, acc ->
        mapped_preset_id =
          resolve_sample_preset_mapping(sample, matrix_preset_renames, group_preset_renames)

        if is_binary(mapped_preset_id) and mapped_preset_id != sample.chord_matrix_preset_id do
          updated_blueprint_meta =
            sample.blueprint_meta
            |> remap_blueprint_meta_preset_id(mapped_preset_id)

          updated_sample = %SampleDefinition{
            sample
            | chord_matrix_preset_id: mapped_preset_id,
              blueprint_meta: updated_blueprint_meta
          }

          case SampleDb.save_sample_definition(updated_sample) do
            {:ok, _result} -> {:cont, acc + 1}
            {:error, reason} -> {:halt, {:error, reason}}
          end
        else
          {:cont, acc}
        end
      end)

    case updated_count do
      {:error, reason} -> {:error, reason}
      count when is_integer(count) -> {:ok, count}
    end
  end

  defp resolve_sample_preset_mapping(sample, matrix_preset_renames, group_preset_renames) do
    group_id = Map.get(sample, :chord_matrix_group_id)
    matrix_id = Map.get(sample, :chord_matrix_id)
    preset_id = Map.get(sample, :chord_matrix_preset_id)

    cond do
      is_binary(group_id) and group_id != "" ->
        group_preset_renames
        |> Map.get(group_id, %{})
        |> Map.get(preset_id, preset_id)

      true ->
        matrix_preset_renames
        |> Map.get(matrix_id, %{})
        |> Map.get(preset_id, preset_id)
    end
  end

  defp remap_blueprint_meta_preset_id(nil, _mapped_preset_id), do: nil

  defp remap_blueprint_meta_preset_id(blueprint_meta, mapped_preset_id)
       when is_map(blueprint_meta) do
    blueprint_meta
    |> maybe_put_if_key_exists(:chord_matrix_preset_id, mapped_preset_id)
    |> maybe_put_if_key_exists("chord_matrix_preset_id", mapped_preset_id)
  end

  defp remap_blueprint_meta_preset_id(blueprint_meta, _mapped_preset_id), do: blueprint_meta

  defp maybe_put_if_key_exists(map, key, value) do
    if Map.has_key?(map, key), do: Map.put(map, key, value), else: map
  end

  defp count_changed_records(records) do
    Enum.count(records, &Map.get(&1, :__changed__, false))
  end

  defp generate_unique_set_id do
    existing_ids = all_existing_set_ids()

    do_generate_unique_prefixed_id(existing_ids, "set")
  end

  defp generate_unique_preset_set_id do
    existing_ids = all_existing_preset_set_ids()

    do_generate_unique_prefixed_id(existing_ids, "preset_set")
  end

  defp do_generate_unique_prefixed_id(existing_ids, prefix) when is_binary(prefix) do
    candidate = "#{prefix}_#{System.unique_integer([:positive, :monotonic])}"

    if MapSet.member?(existing_ids, candidate) do
      do_generate_unique_prefixed_id(existing_ids, prefix)
    else
      candidate
    end
  end

  defp do_generate_unique_preset_id(existing_ids, base) do
    slug =
      base
      |> to_string()
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9_]+/u, "_")
      |> String.trim("_")

    prefix = if slug == "", do: "preset", else: slug
    candidate = "#{prefix}_#{System.unique_integer([:positive, :monotonic])}"

    if MapSet.member?(existing_ids, candidate) do
      do_generate_unique_preset_id(existing_ids, prefix)
    else
      candidate
    end
  end

  defp all_existing_set_ids do
    list_folders()
    |> Enum.flat_map(fn group -> Enum.map(group.sets, & &1.id) end)
    |> Enum.into(MapSet.new())
  end

  defp all_existing_preset_set_ids do
    list_folders()
    |> Enum.flat_map(fn group -> Enum.map(group.preset_sets, & &1.id) end)
    |> Enum.into(MapSet.new())
  end

  defp all_existing_preset_ids do
    folder_ids =
      list_folders()
      |> Enum.flat_map(fn group ->
        group.preset_sets
        |> Enum.flat_map(fn preset_set -> Enum.map(preset_set.presets, & &1.id) end)
      end)

    matrix_ids =
      case load_chord_matrix_records() do
        {:ok, matrix_records} ->
          Enum.flat_map(matrix_records, fn record ->
            Enum.map(record.chord_matrix.presets, & &1.id)
          end)

        {:error, _reason} ->
          []
      end

    (folder_ids ++ matrix_ids)
    |> Enum.into(MapSet.new())
  end

  defp chord_matrix_storage_dir do
    Application.get_env(
      :mensch,
      :chord_matrices_dir,
      Path.expand("lib/mensch/db/chord_matrices/data", File.cwd!())
    )
  end

  defp chord_matrix_path(id), do: Path.join(chord_matrix_storage_dir(), id <> ".exs")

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
