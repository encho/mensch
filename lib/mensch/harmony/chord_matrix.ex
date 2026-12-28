defmodule Mensch.Harmony.ChordMatrix do
  @moduledoc """
  Matrix abstraction with explicit row and column counts.
  """

  alias Mensch.Harmony.ChordSpec

  defmodule Pad do
    @enforce_keys [:chord_spec]
    defstruct [:chord_spec, cluster: nil]

    @type t :: %__MODULE__{chord_spec: ChordSpec.t(), cluster: String.t() | nil}
  end

  @default_time_signature {4, 4}
  @default_machine %{blueprint_id: "dynamic_voicing__alternating_wander", additional_params: %{}}
  @default_pad_total_duration_mbeats 4000
  @default_preset_id "preset_default"

  @enforce_keys [:number_rows, :number_columns]
  defstruct [
    :number_rows,
    :number_columns,
    bpm: 120,
    frame_mbeats: 50,
    pad_total_duration_mbeats: @default_pad_total_duration_mbeats,
    pad_sound_mbeats: 4000,
    time_signature: @default_time_signature,
    machine: @default_machine,
    presets: [],
    active_preset_id: @default_preset_id,
    cluster_transitions: [],
    inner_cluster_transitions: [],
    assignments: %{}
  ]

  @type pad_key :: {non_neg_integer(), non_neg_integer()}

  @type pad_assignment :: Pad.t()

  @type t :: %__MODULE__{
          number_rows: pos_integer(),
          number_columns: pos_integer(),
          bpm: pos_integer(),
          frame_mbeats: pos_integer(),
          pad_total_duration_mbeats: pos_integer(),
          pad_sound_mbeats: pos_integer(),
          time_signature: {pos_integer(), pos_integer()},
          machine: %{blueprint_id: String.t(), additional_params: map()},
          presets: [map()],
          active_preset_id: String.t(),
          cluster_transitions: [cluster_transition()],
          inner_cluster_transitions: [inner_cluster_transition()],
          assignments: %{optional(pad_key()) => pad_assignment()}
        }

  @type cluster_transition :: %{
          from: String.t(),
          to: String.t(),
          weight: float()
        }

  @type inner_cluster_transition :: %{
          cluster: String.t(),
          weight: float()
        }

  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(%{} = attrs) do
    attrs_map =
      case attrs do
        %__MODULE__{} = chord_matrix -> Map.from_struct(chord_matrix)
        _ -> attrs
      end

    with {:ok, number_rows} <- parse_positive_integer(Map.get(attrs_map, :number_rows)),
         {:ok, number_columns} <- parse_positive_integer(Map.get(attrs_map, :number_columns)),
         {:ok, bpm} <- parse_positive_integer(Map.get(attrs_map, :bpm, 120)),
         {:ok, frame_mbeats} <- parse_frame_mbeats(Map.get(attrs_map, :frame_mbeats, 50)),
         {:ok, pad_total_duration_mbeats} <-
           parse_positive_integer(
             Map.get(attrs_map, :pad_total_duration_mbeats, @default_pad_total_duration_mbeats)
           ),
         {:ok, time_signature} <-
           parse_time_signature(Map.get(attrs_map, :time_signature, @default_time_signature)),
         {:ok, presets} <-
           parse_presets(Map.get(attrs_map, :presets), pad_total_duration_mbeats),
         {:ok, active_preset_id} <-
           parse_active_preset_id(Map.get(attrs_map, :active_preset_id), presets),
         {:ok, active_preset} <- fetch_preset(presets, active_preset_id),
         {:ok, cluster_transitions} <-
           parse_cluster_transitions(Map.get(attrs_map, :cluster_transitions, [])),
         {:ok, inner_cluster_transitions} <-
           parse_inner_cluster_transitions(Map.get(attrs_map, :inner_cluster_transitions, [])),
         {:ok, assignments} <-
           parse_assignments(
             Map.get(attrs_map, :assignments, %{}),
             number_rows,
             number_columns
           ) do
      {:ok,
       %__MODULE__{
         number_rows: number_rows,
         number_columns: number_columns,
         bpm: bpm,
         frame_mbeats: frame_mbeats,
         pad_total_duration_mbeats: pad_total_duration_mbeats,
         pad_sound_mbeats: active_preset.pad_sound_mbeats,
         time_signature: time_signature,
         machine: active_preset.machine,
         presets: presets,
         active_preset_id: active_preset_id,
         cluster_transitions: cluster_transitions,
         inner_cluster_transitions: inner_cluster_transitions,
         assignments: assignments
       }}
    end
  end

  def new(_attrs), do: {:error, :invalid_chord_matrix}

  @spec assign_chord_to_pad(
          t(),
          integer(),
          integer(),
          ChordSpec.t(),
          map()
        ) :: {:ok, t()} | {:error, term()}
  def assign_chord_to_pad(
        %__MODULE__{} = chord_matrix,
        row,
        column,
        %ChordSpec{} = chord_spec,
        %{} = _source
      ) do
    with {:ok, normalized_row} <- parse_non_negative_integer(row),
         {:ok, normalized_column} <- parse_non_negative_integer(column),
         :ok <- ensure_in_bounds(chord_matrix, normalized_row, normalized_column) do
      existing_cluster =
        case Map.get(chord_matrix.assignments, {normalized_row, normalized_column}) do
          %Pad{cluster: cluster} -> cluster
          _ -> nil
        end

      {:ok,
       %__MODULE__{
         chord_matrix
         | assignments:
             Map.put(chord_matrix.assignments, {normalized_row, normalized_column}, %Pad{
               chord_spec: chord_spec,
               cluster: existing_cluster
             })
       }}
    end
  end

  def assign_chord_to_pad(_chord_matrix, _row, _column, _chord_spec, _source),
    do: {:error, :invalid_assignment}

  @spec clear_pad_assignment(t(), integer(), integer()) :: {:ok, t()} | {:error, term()}
  def clear_pad_assignment(%__MODULE__{} = chord_matrix, row, column) do
    with {:ok, normalized_row} <- parse_non_negative_integer(row),
         {:ok, normalized_column} <- parse_non_negative_integer(column),
         :ok <- ensure_in_bounds(chord_matrix, normalized_row, normalized_column) do
      {:ok,
       %__MODULE__{
         chord_matrix
         | assignments: Map.delete(chord_matrix.assignments, {normalized_row, normalized_column})
       }}
    end
  end

  @spec set_pad_cluster(t(), integer(), integer(), String.t() | nil) ::
          {:ok, t()} | {:error, term()}
  def set_pad_cluster(%__MODULE__{} = chord_matrix, row, column, cluster) do
    with {:ok, normalized_row} <- parse_non_negative_integer(row),
         {:ok, normalized_column} <- parse_non_negative_integer(column),
         :ok <- ensure_in_bounds(chord_matrix, normalized_row, normalized_column),
         {:ok, normalized_cluster} <- parse_optional_cluster(cluster),
         %Pad{} = existing_assignment <-
           Map.get(chord_matrix.assignments, {normalized_row, normalized_column}) do
      updated_assignment = %Pad{existing_assignment | cluster: normalized_cluster}

      {:ok,
       %__MODULE__{
         chord_matrix
         | assignments:
             Map.put(
               chord_matrix.assignments,
               {normalized_row, normalized_column},
               updated_assignment
             )
       }}
    else
      nil -> {:error, :pad_unassigned}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_pad_cluster(_chord_matrix, _row, _column, _cluster), do: {:error, :invalid_assignment}

  @spec clear_pad_cluster(t(), integer(), integer()) :: {:ok, t()} | {:error, term()}
  def clear_pad_cluster(%__MODULE__{} = chord_matrix, row, column) do
    set_pad_cluster(chord_matrix, row, column, nil)
  end

  def clear_pad_cluster(_chord_matrix, _row, _column), do: {:error, :invalid_assignment}

  @spec assignment_at(t(), integer(), integer()) :: pad_assignment() | nil
  def assignment_at(%__MODULE__{} = chord_matrix, row, column)
      when is_integer(row) and is_integer(column) do
    Map.get(chord_matrix.assignments, {row, column})
  end

  def assignment_at(_chord_matrix, _row, _column), do: nil

  @spec set_bpm(t(), integer()) :: {:ok, t()} | {:error, term()}
  def set_bpm(%__MODULE__{} = chord_matrix, bpm) do
    with {:ok, normalized_bpm} <- parse_positive_integer(bpm) do
      {:ok, %__MODULE__{chord_matrix | bpm: normalized_bpm}}
    else
      {:error, :invalid_dimension} -> {:error, :invalid_bpm}
    end
  end

  def set_bpm(_chord_matrix, _bpm), do: {:error, :invalid_bpm}

  @spec set_frame_mbeats(t(), integer()) :: {:ok, t()} | {:error, term()}
  def set_frame_mbeats(%__MODULE__{} = chord_matrix, frame_mbeats) do
    with {:ok, normalized_frame_mbeats} <- parse_frame_mbeats(frame_mbeats) do
      {:ok, %__MODULE__{chord_matrix | frame_mbeats: normalized_frame_mbeats}}
    else
      {:error, :invalid_frame_mbeats} -> {:error, :invalid_frame_mbeats}
    end
  end

  def set_frame_mbeats(_chord_matrix, _frame_mbeats), do: {:error, :invalid_frame_mbeats}

  @spec set_pad_sound_mbeats(t(), integer()) :: {:ok, t()} | {:error, term()}
  def set_pad_sound_mbeats(%__MODULE__{} = chord_matrix, pad_sound_mbeats) do
    with {:ok, normalized_pad_sound_mbeats} <- parse_positive_integer(pad_sound_mbeats) do
      if normalized_pad_sound_mbeats <= chord_matrix.pad_total_duration_mbeats do
        updated =
          chord_matrix
          |> update_active_preset(%{pad_sound_mbeats: normalized_pad_sound_mbeats})
          |> sync_active_preset_fields()

        {:ok, updated}
      else
        {:error, :invalid_pad_sound_mbeats}
      end
    else
      {:error, :invalid_dimension} -> {:error, :invalid_pad_sound_mbeats}
    end
  end

  def set_pad_sound_mbeats(_chord_matrix, _pad_sound_mbeats),
    do: {:error, :invalid_pad_sound_mbeats}

  @spec set_time_signature(t(), {integer(), integer()}) :: {:ok, t()} | {:error, term()}
  def set_time_signature(%__MODULE__{} = chord_matrix, time_signature) do
    with {:ok, normalized_time_signature} <- parse_time_signature(time_signature) do
      {:ok, %__MODULE__{chord_matrix | time_signature: normalized_time_signature}}
    else
      {:error, :invalid_time_signature} -> {:error, :invalid_time_signature}
    end
  end

  def set_time_signature(_chord_matrix, _time_signature), do: {:error, :invalid_time_signature}

  @spec set_machine(t(), map()) :: {:ok, t()} | {:error, term()}
  def set_machine(%__MODULE__{} = chord_matrix, machine_config) do
    with {:ok, normalized_machine} <- parse_machine_config(machine_config) do
      updated =
        chord_matrix
        |> update_active_preset(%{machine: normalized_machine})
        |> sync_active_preset_fields()

      {:ok, updated}
    else
      {:error, :invalid_machine} -> {:error, :invalid_machine}
    end
  end

  def set_machine(_chord_matrix, _machine_config), do: {:error, :invalid_machine}

  @spec set_cluster_transitions(t(), [map()]) :: {:ok, t()} | {:error, term()}
  def set_cluster_transitions(%__MODULE__{} = chord_matrix, transitions)
      when is_list(transitions) do
    case parse_cluster_transitions(transitions) do
      {:ok, normalized} -> {:ok, %__MODULE__{chord_matrix | cluster_transitions: normalized}}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_cluster_transitions(_chord_matrix, _transitions),
    do: {:error, :invalid_cluster_transitions}

  @spec set_inner_cluster_transitions(t(), [map()]) :: {:ok, t()} | {:error, term()}
  def set_inner_cluster_transitions(%__MODULE__{} = chord_matrix, transitions)
      when is_list(transitions) do
    case parse_inner_cluster_transitions(transitions) do
      {:ok, normalized} ->
        {:ok, %__MODULE__{chord_matrix | inner_cluster_transitions: normalized}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def set_inner_cluster_transitions(_chord_matrix, _transitions),
    do: {:error, :invalid_inner_cluster_transitions}

  @spec set_pad_total_duration_mbeats(t(), integer()) :: {:ok, t()} | {:error, term()}
  def set_pad_total_duration_mbeats(%__MODULE__{} = chord_matrix, value) do
    with {:ok, normalized_total} <- parse_positive_integer(value),
         :ok <- ensure_presets_fit_total_duration(chord_matrix.presets, normalized_total) do
      {:ok, %__MODULE__{chord_matrix | pad_total_duration_mbeats: normalized_total}}
    else
      {:error, :invalid_dimension} -> {:error, :invalid_pad_total_duration_mbeats}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_pad_total_duration_mbeats(_chord_matrix, _value),
    do: {:error, :invalid_pad_total_duration_mbeats}

  @spec add_preset(t(), map()) :: {:ok, t()} | {:error, term()}
  def add_preset(%__MODULE__{} = chord_matrix, attrs) when is_map(attrs) do
    with {:ok, preset} <- parse_preset(attrs, chord_matrix.pad_total_duration_mbeats),
         false <- Enum.any?(chord_matrix.presets, &(&1.id == preset.id)) do
      {:ok, %__MODULE__{chord_matrix | presets: chord_matrix.presets ++ [preset]}}
    else
      true -> {:error, :preset_id_taken}
      {:error, reason} -> {:error, reason}
    end
  end

  def add_preset(_chord_matrix, _attrs), do: {:error, :invalid_preset}

  @spec activate_preset(t(), String.t()) :: {:ok, t()} | {:error, term()}
  def activate_preset(%__MODULE__{} = chord_matrix, preset_id) when is_binary(preset_id) do
    normalized = String.trim(preset_id)

    with {:ok, _preset} <- fetch_preset(chord_matrix.presets, normalized) do
      {:ok, chord_matrix |> Map.put(:active_preset_id, normalized) |> sync_active_preset_fields()}
    end
  end

  def activate_preset(_chord_matrix, _preset_id), do: {:error, :invalid_preset_id}

  @spec delete_preset(t(), String.t()) :: {:ok, t()} | {:error, term()}
  def delete_preset(%__MODULE__{} = chord_matrix, preset_id) when is_binary(preset_id) do
    normalized = String.trim(preset_id)

    with {:ok, _preset} <- fetch_preset(chord_matrix.presets, normalized),
         true <- length(chord_matrix.presets) > 1 do
      updated_presets = Enum.reject(chord_matrix.presets, &(&1.id == normalized))

      next_active_preset_id =
        if chord_matrix.active_preset_id == normalized do
          Enum.at(updated_presets, 0).id
        else
          chord_matrix.active_preset_id
        end

      {:ok,
       chord_matrix
       |> Map.put(:presets, updated_presets)
       |> Map.put(:active_preset_id, next_active_preset_id)
       |> sync_active_preset_fields()}
    else
      false -> {:error, :minimum_presets}
      {:error, reason} -> {:error, reason}
    end
  end

  def delete_preset(_chord_matrix, _preset_id), do: {:error, :invalid_preset_id}

  @spec active_preset(t()) :: {:ok, map()} | {:error, term()}
  def active_preset(%__MODULE__{} = chord_matrix),
    do: fetch_preset(chord_matrix.presets, chord_matrix.active_preset_id)

  @spec insert_row_before(t(), integer()) :: {:ok, t()} | {:error, term()}
  def insert_row_before(%__MODULE__{} = chord_matrix, row_index) do
    with {:ok, normalized_row_index} <- parse_non_negative_integer(row_index),
         :ok <- ensure_row_in_bounds(chord_matrix, normalized_row_index) do
      {:ok,
       shift_rows(chord_matrix, normalized_row_index, +1)
       |> Map.update!(:number_rows, &(&1 + 1))}
    end
  end

  @spec insert_row_after(t(), integer()) :: {:ok, t()} | {:error, term()}
  def insert_row_after(%__MODULE__{} = chord_matrix, row_index) do
    with {:ok, normalized_row_index} <- parse_non_negative_integer(row_index),
         :ok <- ensure_row_in_bounds(chord_matrix, normalized_row_index) do
      insertion_index = normalized_row_index + 1

      {:ok,
       shift_rows(chord_matrix, insertion_index, +1)
       |> Map.update!(:number_rows, &(&1 + 1))}
    end
  end

  @spec remove_row(t(), integer()) :: {:ok, t()} | {:error, term()}
  def remove_row(%__MODULE__{} = chord_matrix, row_index) do
    with true <- chord_matrix.number_rows > 1,
         {:ok, normalized_row_index} <- parse_non_negative_integer(row_index),
         :ok <- ensure_row_in_bounds(chord_matrix, normalized_row_index) do
      {:ok,
       %__MODULE__{
         chord_matrix
         | number_rows: chord_matrix.number_rows - 1,
           assignments:
             chord_matrix.assignments
             |> Enum.reduce(%{}, fn
               {{^normalized_row_index, _column}, _assignment}, acc ->
                 acc

               {{row, column}, assignment}, acc when row > normalized_row_index ->
                 Map.put(acc, {row - 1, column}, assignment)

               {{row, column}, assignment}, acc ->
                 Map.put(acc, {row, column}, assignment)
             end)
       }}
    else
      false -> {:error, :minimum_rows}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec insert_column_left(t(), integer()) :: {:ok, t()} | {:error, term()}
  def insert_column_left(%__MODULE__{} = chord_matrix, column_index) do
    with {:ok, normalized_column_index} <- parse_non_negative_integer(column_index),
         :ok <- ensure_column_in_bounds(chord_matrix, normalized_column_index) do
      {:ok,
       shift_columns(chord_matrix, normalized_column_index, +1)
       |> Map.update!(:number_columns, &(&1 + 1))}
    end
  end

  @spec insert_column_right(t(), integer()) :: {:ok, t()} | {:error, term()}
  def insert_column_right(%__MODULE__{} = chord_matrix, column_index) do
    with {:ok, normalized_column_index} <- parse_non_negative_integer(column_index),
         :ok <- ensure_column_in_bounds(chord_matrix, normalized_column_index) do
      insertion_index = normalized_column_index + 1

      {:ok,
       shift_columns(chord_matrix, insertion_index, +1)
       |> Map.update!(:number_columns, &(&1 + 1))}
    end
  end

  @spec remove_column(t(), integer()) :: {:ok, t()} | {:error, term()}
  def remove_column(%__MODULE__{} = chord_matrix, column_index) do
    with true <- chord_matrix.number_columns > 1,
         {:ok, normalized_column_index} <- parse_non_negative_integer(column_index),
         :ok <- ensure_column_in_bounds(chord_matrix, normalized_column_index) do
      {:ok,
       %__MODULE__{
         chord_matrix
         | number_columns: chord_matrix.number_columns - 1,
           assignments:
             chord_matrix.assignments
             |> Enum.reduce(%{}, fn
               {{_row, ^normalized_column_index}, _assignment}, acc ->
                 acc

               {{row, column}, assignment}, acc when column > normalized_column_index ->
                 Map.put(acc, {row, column - 1}, assignment)

               {{row, column}, assignment}, acc ->
                 Map.put(acc, {row, column}, assignment)
             end)
       }}
    else
      false -> {:error, :minimum_columns}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec move_row_up(t(), integer()) :: {:ok, t()} | {:error, term()}
  def move_row_up(%__MODULE__{} = chord_matrix, row_index) do
    with {:ok, normalized_row_index} <- parse_non_negative_integer(row_index),
         :ok <- ensure_row_in_bounds(chord_matrix, normalized_row_index),
         true <- normalized_row_index > 0 do
      {:ok, swap_rows(chord_matrix, normalized_row_index, normalized_row_index - 1)}
    else
      false -> {:error, :out_of_bounds}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec move_row_down(t(), integer()) :: {:ok, t()} | {:error, term()}
  def move_row_down(%__MODULE__{} = chord_matrix, row_index) do
    with {:ok, normalized_row_index} <- parse_non_negative_integer(row_index),
         :ok <- ensure_row_in_bounds(chord_matrix, normalized_row_index),
         true <- normalized_row_index < chord_matrix.number_rows - 1 do
      {:ok, swap_rows(chord_matrix, normalized_row_index, normalized_row_index + 1)}
    else
      false -> {:error, :out_of_bounds}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec move_column_left(t(), integer()) :: {:ok, t()} | {:error, term()}
  def move_column_left(%__MODULE__{} = chord_matrix, column_index) do
    with {:ok, normalized_column_index} <- parse_non_negative_integer(column_index),
         :ok <- ensure_column_in_bounds(chord_matrix, normalized_column_index),
         true <- normalized_column_index > 0 do
      {:ok, swap_columns(chord_matrix, normalized_column_index, normalized_column_index - 1)}
    else
      false -> {:error, :out_of_bounds}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec move_column_right(t(), integer()) :: {:ok, t()} | {:error, term()}
  def move_column_right(%__MODULE__{} = chord_matrix, column_index) do
    with {:ok, normalized_column_index} <- parse_non_negative_integer(column_index),
         :ok <- ensure_column_in_bounds(chord_matrix, normalized_column_index),
         true <- normalized_column_index < chord_matrix.number_columns - 1 do
      {:ok, swap_columns(chord_matrix, normalized_column_index, normalized_column_index + 1)}
    else
      false -> {:error, :out_of_bounds}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_positive_integer(value) when is_integer(value) and value > 0, do: {:ok, value}

  defp parse_positive_integer(_value), do: {:error, :invalid_dimension}

  defp parse_non_negative_integer(value) when is_integer(value) and value >= 0, do: {:ok, value}

  defp parse_non_negative_integer(_value), do: {:error, :invalid_coordinate}

  defp parse_time_signature({num, den}) do
    with {:ok, parsed_num} <- parse_positive_integer(num),
         {:ok, parsed_den} <- parse_positive_integer(den) do
      {:ok, {parsed_num, parsed_den}}
    else
      {:error, :invalid_dimension} -> {:error, :invalid_time_signature}
    end
  end

  defp parse_time_signature(_value), do: {:error, :invalid_time_signature}

  defp parse_frame_mbeats(value) do
    with {:ok, parsed_value} <- parse_positive_integer(value),
         true <- rem(1000, parsed_value) == 0 do
      {:ok, parsed_value}
    else
      false -> {:error, :invalid_frame_mbeats}
      {:error, :invalid_dimension} -> {:error, :invalid_frame_mbeats}
    end
  end

  defp parse_machine_config(%{} = machine_config) do
    blueprint_id =
      Map.get(machine_config, :blueprint_id) || Map.get(machine_config, "blueprint_id")

    additional_params =
      Map.get(machine_config, :additional_params) || Map.get(machine_config, "additional_params") ||
        %{}

    with {:ok, normalized_blueprint_id} <- parse_non_empty_string(blueprint_id),
         true <- is_map(additional_params) do
      {:ok,
       %{
         blueprint_id: normalized_blueprint_id,
         additional_params: normalize_map_string_keys(additional_params)
       }}
    else
      false -> {:error, :invalid_machine}
      {:error, :invalid_string} -> {:error, :invalid_machine}
    end
  end

  defp parse_machine_config(_value), do: {:error, :invalid_machine}

  defp parse_presets(nil, _pad_total_duration_mbeats), do: {:error, :invalid_preset}

  defp parse_presets(presets, pad_total_duration_mbeats)
       when is_list(presets) do
    with {:ok, normalized} <-
           Enum.reduce_while(presets, {:ok, []}, fn raw_preset, {:ok, acc} ->
             case parse_preset(raw_preset, pad_total_duration_mbeats) do
               {:ok, preset} -> {:cont, {:ok, acc ++ [preset]}}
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

  defp parse_presets(_presets, _pad_total_duration_mbeats),
    do: {:error, :invalid_preset}

  defp parse_active_preset_id(nil, _presets), do: {:error, :invalid_preset_id}

  defp parse_active_preset_id(value, presets) when is_binary(value) do
    normalized = String.trim(value)

    case fetch_preset(presets, normalized) do
      {:ok, _preset} -> {:ok, normalized}
      {:error, _reason} -> {:error, :invalid_preset_id}
    end
  end

  defp parse_active_preset_id(_value, _presets), do: {:error, :invalid_preset_id}

  defp parse_preset(%{} = attrs, pad_total_duration_mbeats) do
    id = Map.get(attrs, :id) || Map.get(attrs, "id")
    name = Map.get(attrs, :name) || Map.get(attrs, "name")
    machine = Map.get(attrs, :machine) || Map.get(attrs, "machine")

    pad_sound_value =
      Map.get(attrs, :pad_sound_mbeats) ||
        Map.get(attrs, "pad_sound_mbeats")

    with {:ok, normalized_id} <- parse_non_empty_string(id),
         {:ok, normalized_name} <- parse_non_empty_string(name),
         {:ok, normalized_machine} <- parse_machine_config(machine),
         {:ok, normalized_pad_sound_mbeats} <- parse_positive_integer(pad_sound_value),
         true <- normalized_pad_sound_mbeats <= pad_total_duration_mbeats do
      {:ok,
       %{
         id: normalized_id,
         name: normalized_name,
         machine: normalized_machine,
         pad_sound_mbeats: normalized_pad_sound_mbeats
       }}
    else
      false -> {:error, :invalid_pad_sound_mbeats}
      {:error, :invalid_string} -> {:error, :invalid_preset}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_preset(_attrs, _pad_total_duration_mbeats), do: {:error, :invalid_preset}

  defp unique_preset_ids?(presets) do
    ids = Enum.map(presets, & &1.id)
    length(ids) == length(Enum.uniq(ids))
  end

  defp fetch_preset(presets, preset_id) do
    case Enum.find(presets, &(&1.id == preset_id)) do
      nil -> {:error, :preset_not_found}
      preset -> {:ok, preset}
    end
  end

  defp ensure_presets_fit_total_duration(presets, total) do
    if Enum.all?(presets, &(&1.pad_sound_mbeats <= total)) do
      :ok
    else
      {:error, :preset_exceeds_total_duration}
    end
  end

  defp update_active_preset(%__MODULE__{} = chord_matrix, updates) do
    presets =
      Enum.map(chord_matrix.presets, fn preset ->
        if preset.id == chord_matrix.active_preset_id do
          Map.merge(preset, updates)
        else
          preset
        end
      end)

    %__MODULE__{chord_matrix | presets: presets}
  end

  defp sync_active_preset_fields(%__MODULE__{} = chord_matrix) do
    case fetch_preset(chord_matrix.presets, chord_matrix.active_preset_id) do
      {:ok, preset} ->
        %__MODULE__{
          chord_matrix
          | machine: preset.machine,
            pad_sound_mbeats: preset.pad_sound_mbeats
        }

      {:error, _reason} ->
        chord_matrix
    end
  end

  defp parse_non_empty_string(value) when is_binary(value) do
    trimmed = String.trim(value)

    if trimmed == "" do
      {:error, :invalid_string}
    else
      {:ok, trimmed}
    end
  end

  defp parse_non_empty_string(_value), do: {:error, :invalid_string}

  defp normalize_map_string_keys(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {key, value}, acc ->
      normalized_key = if is_atom(key), do: Atom.to_string(key), else: to_string(key)
      Map.put(acc, normalized_key, value)
    end)
  end

  defp ensure_in_bounds(%__MODULE__{} = chord_matrix, row, column) do
    if row < chord_matrix.number_rows and column < chord_matrix.number_columns do
      :ok
    else
      {:error, :out_of_bounds}
    end
  end

  defp ensure_row_in_bounds(%__MODULE__{} = chord_matrix, row) do
    if row < chord_matrix.number_rows do
      :ok
    else
      {:error, :out_of_bounds}
    end
  end

  defp ensure_column_in_bounds(%__MODULE__{} = chord_matrix, column) do
    if column < chord_matrix.number_columns do
      :ok
    else
      {:error, :out_of_bounds}
    end
  end

  defp shift_rows(%__MODULE__{} = chord_matrix, start_index, delta) do
    shifted_assignments =
      Enum.reduce(chord_matrix.assignments, %{}, fn
        {{row, column}, assignment}, acc when row >= start_index ->
          Map.put(acc, {row + delta, column}, assignment)

        {{row, column}, assignment}, acc ->
          Map.put(acc, {row, column}, assignment)
      end)

    %__MODULE__{chord_matrix | assignments: shifted_assignments}
  end

  defp shift_columns(%__MODULE__{} = chord_matrix, start_index, delta) do
    shifted_assignments =
      Enum.reduce(chord_matrix.assignments, %{}, fn
        {{row, column}, assignment}, acc when column >= start_index ->
          Map.put(acc, {row, column + delta}, assignment)

        {{row, column}, assignment}, acc ->
          Map.put(acc, {row, column}, assignment)
      end)

    %__MODULE__{chord_matrix | assignments: shifted_assignments}
  end

  defp swap_rows(%__MODULE__{} = chord_matrix, row_a, row_b) do
    swapped_assignments =
      Enum.reduce(chord_matrix.assignments, %{}, fn
        {{row, column}, assignment}, acc when row == row_a ->
          Map.put(acc, {row_b, column}, assignment)

        {{row, column}, assignment}, acc when row == row_b ->
          Map.put(acc, {row_a, column}, assignment)

        {{row, column}, assignment}, acc ->
          Map.put(acc, {row, column}, assignment)
      end)

    %__MODULE__{chord_matrix | assignments: swapped_assignments}
  end

  defp swap_columns(%__MODULE__{} = chord_matrix, column_a, column_b) do
    swapped_assignments =
      Enum.reduce(chord_matrix.assignments, %{}, fn
        {{row, column}, assignment}, acc when column == column_a ->
          Map.put(acc, {row, column_b}, assignment)

        {{row, column}, assignment}, acc when column == column_b ->
          Map.put(acc, {row, column_a}, assignment)

        {{row, column}, assignment}, acc ->
          Map.put(acc, {row, column}, assignment)
      end)

    %__MODULE__{chord_matrix | assignments: swapped_assignments}
  end

  defp parse_assignments(assignments, number_rows, number_columns) when is_map(assignments) do
    Enum.reduce_while(assignments, {:ok, %{}}, fn {key, value}, {:ok, acc} ->
      with {:ok, {row, column}} <- parse_pad_key(key),
           true <- row < number_rows and column < number_columns,
           {:ok, assignment} <- parse_assignment(value) do
        {:cont, {:ok, Map.put(acc, {row, column}, assignment)}}
      else
        false -> {:halt, {:error, :out_of_bounds}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp parse_assignments(_assignments, _number_rows, _number_columns),
    do: {:error, :invalid_assignments}

  defp parse_pad_key({row, column}) do
    with {:ok, normalized_row} <- parse_non_negative_integer(row),
         {:ok, normalized_column} <- parse_non_negative_integer(column) do
      {:ok, {normalized_row, normalized_column}}
    end
  end

  defp parse_pad_key(_key), do: {:error, :invalid_assignment_key}

  defp parse_assignment(%Pad{chord_spec: %ChordSpec{} = chord_spec, cluster: cluster}) do
    with {:ok, normalized_cluster} <- parse_optional_cluster(cluster) do
      {:ok, %Pad{chord_spec: chord_spec, cluster: normalized_cluster}}
    end
  end

  defp parse_assignment(%{} = value) do
    case Map.get(value, :chord_spec) do
      %ChordSpec{} = chord_spec ->
        cluster = Map.get(value, :cluster) || Map.get(value, "cluster")

        with {:ok, normalized_cluster} <- parse_optional_cluster(cluster) do
          {:ok, %Pad{chord_spec: chord_spec, cluster: normalized_cluster}}
        end

      _ ->
        {:error, :invalid_assignment}
    end
  end

  defp parse_assignment(_value), do: {:error, :invalid_assignment}

  defp parse_cluster_transitions(transitions) when is_list(transitions) do
    transitions
    |> Enum.reduce_while({:ok, []}, fn transition, {:ok, acc} ->
      case parse_cluster_transition(transition) do
        {:ok, normalized} -> {:cont, {:ok, acc ++ [normalized]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, normalized} -> {:ok, dedupe_cluster_transitions(normalized)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_cluster_transitions(_transitions), do: {:error, :invalid_cluster_transitions}

  defp parse_inner_cluster_transitions(transitions) when is_list(transitions) do
    transitions
    |> Enum.reduce_while({:ok, []}, fn transition, {:ok, acc} ->
      case parse_inner_cluster_transition(transition) do
        {:ok, normalized} -> {:cont, {:ok, acc ++ [normalized]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, normalized} -> {:ok, dedupe_inner_cluster_transitions(normalized)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_inner_cluster_transitions(_transitions),
    do: {:error, :invalid_inner_cluster_transitions}

  defp parse_cluster_transition(%{} = transition) do
    from = Map.get(transition, :from) || Map.get(transition, "from")
    to = Map.get(transition, :to) || Map.get(transition, "to")
    weight = Map.get(transition, :weight) || Map.get(transition, "weight")

    with {:ok, normalized_from} <- parse_optional_cluster(from),
         {:ok, normalized_to} <- parse_optional_cluster(to),
         true <- is_binary(normalized_from) and normalized_from != "",
         true <- is_binary(normalized_to) and normalized_to != "",
         {:ok, normalized_weight} <- parse_transition_weight(weight) do
      {:ok,
       %{
         from: normalized_from,
         to: normalized_to,
         weight: normalized_weight
       }}
    else
      false -> {:error, :invalid_cluster_transition}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_cluster_transition(_transition), do: {:error, :invalid_cluster_transition}

  defp parse_inner_cluster_transition(%{} = transition) do
    cluster = Map.get(transition, :cluster) || Map.get(transition, "cluster")
    weight = Map.get(transition, :weight) || Map.get(transition, "weight")

    with {:ok, normalized_cluster} <- parse_optional_cluster(cluster),
         true <- is_binary(normalized_cluster) and normalized_cluster != "",
         {:ok, normalized_weight} <- parse_transition_weight(weight) do
      {:ok,
       %{
         cluster: normalized_cluster,
         weight: normalized_weight
       }}
    else
      false -> {:error, :invalid_inner_cluster_transition}
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_inner_cluster_transition(_transition),
    do: {:error, :invalid_inner_cluster_transition}

  defp parse_transition_weight(weight) when is_integer(weight),
    do: parse_transition_weight(weight * 1.0)

  defp parse_transition_weight(weight) when is_float(weight) do
    if weight > 0.0 do
      {:ok, weight}
    else
      {:error, :invalid_cluster_transition_weight}
    end
  end

  defp parse_transition_weight(weight) when is_binary(weight) do
    case Float.parse(String.trim(weight)) do
      {parsed, ""} -> parse_transition_weight(parsed)
      _ -> {:error, :invalid_cluster_transition_weight}
    end
  end

  defp parse_transition_weight(_weight), do: {:error, :invalid_cluster_transition_weight}

  defp dedupe_cluster_transitions(transitions) do
    transitions
    |> Enum.reduce([], fn transition, acc ->
      case Enum.find_index(acc, &(&1.from == transition.from and &1.to == transition.to)) do
        nil -> acc ++ [transition]
        index -> List.replace_at(acc, index, transition)
      end
    end)
  end

  defp dedupe_inner_cluster_transitions(transitions) do
    transitions
    |> Enum.reduce([], fn transition, acc ->
      case Enum.find_index(acc, &(&1.cluster == transition.cluster)) do
        nil -> acc ++ [transition]
        index -> List.replace_at(acc, index, transition)
      end
    end)
  end

  defp parse_optional_cluster(nil), do: {:ok, nil}

  defp parse_optional_cluster(cluster) when is_binary(cluster) do
    trimmed = String.trim(cluster)

    cond do
      trimmed == "" -> {:ok, nil}
      String.length(trimmed) > 24 -> {:error, :invalid_cluster}
      true -> {:ok, trimmed}
    end
  end

  defp parse_optional_cluster(_cluster), do: {:error, :invalid_cluster}
end
