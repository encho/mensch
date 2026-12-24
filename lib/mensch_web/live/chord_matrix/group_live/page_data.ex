defmodule MenschWeb.ChordMatrix.GroupLive.PageData do
  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.SampleDb

  def load_group_page_data(group_id, selected_matrix_id, requested_set_id \\ nil) do
    with {:ok, group} <- ChordMatrixFolders.fetch_group(group_id) do
      selected_set_id = set_id_for_matrix(group, selected_matrix_id)
      group = maybe_persist_selected_set(group_id, group, selected_set_id)
      effective_set_id = selected_set_id || requested_set_id
      group = maybe_activate_loaded_group_set(group, effective_set_id)

      all_matrix_records =
        group
        |> all_group_matrix_ids()
        |> Enum.map(&ChordMatrices.fetch_chord_matrix/1)
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(fn {:ok, record} -> record end)

      matrix_records_by_id = Map.new(all_matrix_records, &{&1.id, &1})

      active_set = active_set(group)
      active_matrix_ids = Map.get(active_set, :matrix_ids, [])
      active_leader_matrix_id = Map.get(active_set, :leader_matrix_id)
      active_preset_set = active_preset_set(group)
      active_preset_set_id = Map.get(active_preset_set, :id)

      preset_sets_with_presets =
        Enum.map(Map.get(group, :preset_sets, []), fn preset_set ->
          Map.put(preset_set, :preset_records, Map.get(preset_set, :presets, []))
        end)

      matrix_records =
        active_matrix_ids
        |> Enum.map(&Map.get(matrix_records_by_id, &1))
        |> Enum.reject(&is_nil/1)

      sets_with_matrices =
        Enum.map(group.sets, fn set ->
          set_records =
            set.matrix_ids
            |> Enum.map(&Map.get(matrix_records_by_id, &1))
            |> Enum.reject(&is_nil/1)

          Map.put(set, :matrix_records, set_records)
        end)

      selected_id =
        cond do
          is_binary(selected_matrix_id) and
              Enum.any?(matrix_records, &(&1.id == selected_matrix_id)) ->
            selected_matrix_id

          is_binary(active_leader_matrix_id) and
              Enum.any?(matrix_records, &(&1.id == active_leader_matrix_id)) ->
            active_leader_matrix_id

          matrix_records != [] ->
            Enum.at(matrix_records, 0).id

          true ->
            nil
        end

      samples =
        all_matrix_records
        |> Enum.flat_map(fn matrix -> SampleDb.list_samples_for_chord_matrix(matrix.id) end)

      samples_by_cell =
        Map.new(samples, fn sample ->
          {{sample.chord_matrix_id, sample.chord_matrix_preset_id}, sample}
        end)

      {nonconforming_by_matrix_id, accepted_overrides_by_matrix_id} =
        nonconforming_expectation_maps_by_matrix_id(matrix_records)

      nonconforming = Map.get(nonconforming_by_matrix_id, selected_id, %{})
      accepted_overrides = Map.get(accepted_overrides_by_matrix_id, selected_id, %{})

      {:ok,
       %{
         group: group,
         active_set_id: group.active_set_id,
         active_preset_set_id: active_preset_set_id,
         preset_sets_with_presets: preset_sets_with_presets,
         sets_with_matrices: sets_with_matrices,
         matrix_records_by_id: matrix_records_by_id,
         matrices: matrix_records,
         selected_matrix_id: selected_id,
         samples: samples,
         samples_by_cell: samples_by_cell,
         selected_pad: {0, 0},
         selected_row: nil,
         selected_column: nil,
         nonconforming_expectations_by_matrix_id: nonconforming_by_matrix_id,
         accepted_overrides_by_matrix_id: accepted_overrides_by_matrix_id,
         nonconforming_pad_expectations: nonconforming,
         accepted_override_pad_expectations: accepted_overrides
       }}
    end
  end

  defp maybe_activate_loaded_group_set(group, requested_set_id)
       when is_map(group) and is_binary(requested_set_id) do
    case Enum.find(group.sets, &(&1.id == requested_set_id)) do
      nil ->
        group

      set ->
        group
        |> Map.put(:active_set_id, set.id)
    end
  end

  defp maybe_activate_loaded_group_set(group, _requested_set_id), do: group

  defp all_group_matrix_ids(group) when is_map(group) do
    group.sets
    |> Enum.flat_map(&Map.get(&1, :matrix_ids, []))
    |> Enum.uniq()
  end

  def selected_matrix_record(socket) do
    matrix = selected_matrix(socket.assigns.matrices, socket.assigns.selected_matrix_id)
    if is_nil(matrix), do: {:error, :matrix_required}, else: {:ok, matrix}
  end

  def selected_matrix(matrices, selected_id) do
    Enum.find(matrices, &(&1.id == selected_id)) || Enum.at(matrices, 0)
  end

  def board_dimension_model(matrices, selected_id, group)
      when is_list(matrices) and is_map(group) do
    case selected_matrix(matrices, selected_id) do
      %{chord_matrix: chord_matrix} = selected ->
        actual_rows = chord_matrix.number_rows
        actual_columns = chord_matrix.number_columns

        {display_rows, display_columns} =
          case leader_dimensions_for_selected_matrix(group, matrices, selected.id) do
            {:ok, leader_rows, leader_columns} ->
              {max(actual_rows, leader_rows), max(actual_columns, leader_columns)}

            _ ->
              {actual_rows, actual_columns}
          end

        %{
          actual_rows: actual_rows,
          actual_columns: actual_columns,
          display_rows: display_rows,
          display_columns: display_columns,
          row_indices: index_list(display_rows),
          column_indices: index_list(display_columns)
        }

      _ ->
        %{
          actual_rows: 0,
          actual_columns: 0,
          display_rows: 0,
          display_columns: 0,
          row_indices: [],
          column_indices: []
        }
    end
  end

  def board_dimension_model(_matrices, _selected_id, _group) do
    %{
      actual_rows: 0,
      actual_columns: 0,
      display_rows: 0,
      display_columns: 0,
      row_indices: [],
      column_indices: []
    }
  end

  def leader_dimensions_for_selected_matrix(group, matrices, selected_id)
      when is_map(group) and is_list(matrices) and is_binary(selected_id) do
    with %{leader_matrix_id: leader_id} when is_binary(leader_id) <- active_set(group),
         false <- leader_id == selected_id,
         %{chord_matrix: leader_matrix} <- Enum.find(matrices, &(&1.id == leader_id)) do
      {:ok, leader_matrix.number_rows, leader_matrix.number_columns}
    else
      nil -> {:error, :leader_missing}
      true -> {:error, :leader_is_selected}
      _ -> {:error, :leader_missing}
    end
  end

  def leader_dimensions_for_selected_matrix(_group, _matrices, _selected_id),
    do: {:error, :leader_missing}

  def sample_for_cell(samples, matrix_id, preset_id)

  def sample_for_cell(samples, matrix_id, preset_id) when is_map(samples) do
    Map.get(samples, {matrix_id, preset_id})
  end

  def sample_for_cell(samples, matrix_id, preset_id) do
    Enum.find(
      samples,
      &(&1.chord_matrix_id == matrix_id and &1.chord_matrix_preset_id == preset_id)
    )
  end

  def pad_assignment(record, row, col) do
    ChordMatrix.assignment_at(record.chord_matrix, row, col)
  end

  def nonconforming_expectation_maps_by_matrix_id(matrix_records) when is_list(matrix_records) do
    matrix_records
    |> Enum.reduce({%{}, %{}}, fn matrix_record, {pending_acc, accepted_acc} ->
      {pending, accepted} =
        case ChordMatrixFolders.audited_nonconforming_pad_expectations_against_leader(
               matrix_record.id,
               matrix_record.chord_matrix
             ) do
          {:ok, %{pending: pending_map, accepted: accepted_map}}
          when is_map(pending_map) and is_map(accepted_map) ->
            {pending_map, accepted_map}

          _ ->
            {%{}, %{}}
        end

      {
        Map.put(pending_acc, matrix_record.id, pending),
        Map.put(accepted_acc, matrix_record.id, accepted)
      }
    end)
  end

  defp index_list(count) when is_integer(count) and count > 0,
    do: Enum.to_list(0..(count - 1))

  defp index_list(_count), do: []

  defp active_set(%{} = group) do
    case Enum.find(group.sets, &(&1.id == group.active_set_id)) do
      nil -> List.first(group.sets) || %{}
      set -> set
    end
  end

  defp active_preset_set(%{} = group) do
    case Enum.find(Map.get(group, :preset_sets, []), &(&1.id == group.active_preset_set_id)) do
      nil -> List.first(Map.get(group, :preset_sets, [])) || %{}
      preset_set -> preset_set
    end
  end

  defp set_id_for_matrix(group, matrix_id) when is_map(group) and is_binary(matrix_id) do
    case Enum.find(group.sets, fn set -> matrix_id in Map.get(set, :matrix_ids, []) end) do
      %{id: set_id} -> set_id
      _ -> nil
    end
  end

  defp set_id_for_matrix(_group, _matrix_id), do: nil

  defp maybe_persist_selected_set(group_id, group, selected_set_id)
       when is_binary(group_id) and is_map(group) and is_binary(selected_set_id) do
    if group.active_set_id == selected_set_id do
      group
    else
      case ChordMatrixFolders.set_group_active_set(group_id, selected_set_id) do
        {:ok, updated_group} -> updated_group
        _ -> group
      end
    end
  end

  defp maybe_persist_selected_set(_group_id, group, _selected_set_id), do: group
end
