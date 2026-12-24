defmodule MenschWeb.ChordMatrix.GroupLive.Selection do
  alias MenschWeb.ChordMatrix.GroupLive.PageData

  def axis_selection(selected_row, selected_column) do
    cond do
      is_integer(selected_row) -> {:row, selected_row}
      is_integer(selected_column) -> {:column, selected_column}
      true -> nil
    end
  end

  def current_selection_scope(%{selected_pad: {row, column}})
      when is_integer(row) and is_integer(column),
      do: {:pad, row, column}

  def current_selection_scope(%{selected_row: row}) when is_integer(row), do: {:row, row}

  def current_selection_scope(%{selected_column: column}) when is_integer(column),
    do: {:column, column}

  def current_selection_scope(_assigns), do: nil

  def selection_scope_label({:pad, row, column}),
    do: "Selected pad · Row #{row + 1}, Column #{column + 1}"

  def selection_scope_label({:row, row}), do: "Selected row · Row #{row + 1}"
  def selection_scope_label({:column, column}), do: "Selected column · Column #{column + 1}"
  def selection_scope_label(nil), do: "No selection"

  def selection_scope_kind({:pad, _, _}), do: :pad
  def selection_scope_kind({:row, _}), do: :row
  def selection_scope_kind({:column, _}), do: :column
  def selection_scope_kind(_), do: nil

  def group_validity_label(group) do
    case active_set_validity(group).status do
      :valid -> "Valid"
      :accepted -> "Accepted Overrides"
      :invalid -> "Invalid"
      _ -> "Unchecked"
    end
  end

  def group_validity_badge_class(group) do
    case active_set_validity(group).status do
      :valid -> "border-emerald-600/80 bg-emerald-900/20 text-emerald-200"
      :accepted -> "border-amber-500/80 bg-amber-900/30 text-amber-100"
      :invalid -> "border-rose-700/80 bg-rose-900/20 text-rose-200"
      _ -> "border-zinc-700/80 bg-zinc-900/70 text-zinc-300"
    end
  end

  def matrix_validity_indicator_class(group, matrix_id) do
    validity = active_set_validity(group)

    cond do
      active_set_leader_matrix_id(group) == matrix_id ->
        "border border-emerald-300 bg-emerald-300"

      matrix_id in Map.get(validity, :invalid_matrix_ids, []) ->
        "border border-rose-400 bg-transparent"

      matrix_id in Map.get(validity, :accepted_matrix_ids, []) ->
        "border border-amber-300 bg-transparent"

      true ->
        "border border-emerald-300 bg-transparent"
    end
  end

  def can_accept_selected_pad_override?({row, col}, expectations)
      when is_integer(row) and is_integer(col) and is_map(expectations) do
    Map.has_key?(expectations, {row, col})
  end

  def can_accept_selected_pad_override?(_selected_pad, _expectations), do: false

  def can_remove_selected_pad_override?({row, col}, expectations)
      when is_integer(row) and is_integer(col) and is_map(expectations) do
    Map.has_key?(expectations, {row, col})
  end

  def can_remove_selected_pad_override?(_selected_pad, _expectations), do: false

  def can_accept_selected_scope_override?(
        {:row, row},
        expectations,
        matrices,
        selected_matrix_id,
        group
      )
      when is_integer(row) and is_map(expectations) do
    not scope_override_active?(group, selected_matrix_id, :row, row) and
      (scope_has_nonconforming_positions?(:row, row, expectations) or
         scope_is_extra_dimension?(:row, row, matrices, selected_matrix_id, group))
  end

  def can_accept_selected_scope_override?(
        {:column, column},
        expectations,
        matrices,
        selected_matrix_id,
        group
      )
      when is_integer(column) and is_map(expectations) do
    not scope_override_active?(group, selected_matrix_id, :column, column) and
      (scope_has_nonconforming_positions?(:column, column, expectations) or
         scope_is_extra_dimension?(:column, column, matrices, selected_matrix_id, group))
  end

  def can_accept_selected_scope_override?(
        _scope,
        _expectations,
        _matrices,
        _selected_matrix_id,
        _group
      ),
      do: false

  def can_remove_selected_scope_override?({:row, row}, group, selected_matrix_id)
      when is_integer(row) and is_map(group) and is_binary(selected_matrix_id) do
    scope_override_active?(group, selected_matrix_id, :row, row)
  end

  def can_remove_selected_scope_override?({:column, column}, group, selected_matrix_id)
      when is_integer(column) and is_map(group) and is_binary(selected_matrix_id) do
    scope_override_active?(group, selected_matrix_id, :column, column)
  end

  def can_remove_selected_scope_override?(_scope, _group, _selected_matrix_id), do: false

  def pad_nonconforming?(expectations, row, col) do
    is_map(expectations) and Map.has_key?(expectations, {row, col})
  end

  def pad_nonconforming_hint(expectations, row, col) do
    case Map.fetch(expectations, {row, col}) do
      {:ok, expected} when is_binary(expected) and expected != "" -> expected
      _ -> "?"
    end
  end

  def pad_accepted_override?(expectations, row, col) do
    is_map(expectations) and Map.has_key?(expectations, {row, col})
  end

  def pad_accepted_override_expected(expectations, row, col) do
    case Map.fetch(expectations, {row, col}) do
      {:ok, %{expected: expected}} when is_binary(expected) and expected != "" -> expected
      {:ok, expected} when is_binary(expected) and expected != "" -> expected
      _ -> "?"
    end
  end

  def pad_accepted_override_source_label(expectations, row, col) do
    case Map.fetch(expectations, {row, col}) do
      {:ok, %{source: %{scope: :row, index: idx}}} when is_integer(idx) ->
        "R#{idx + 1} OK"

      {:ok, %{source: %{scope: :column, index: idx}}} when is_integer(idx) ->
        "C#{idx + 1} OK"

      {:ok, %{source: %{scope: :pad}}} ->
        "OK"

      {:ok, _} ->
        "OK"

      _ ->
        "OK"
    end
  end

  def scope_override_active?(group, selected_matrix_id, axis, index)
      when is_map(group) and is_binary(selected_matrix_id) and axis in [:row, :column] and
             is_integer(index) do
    matrix_overrides =
      group
      |> active_set_manual_acceptances()
      |> Map.get(selected_matrix_id, %{})

    Enum.any?(matrix_overrides, fn {_position, override} ->
      case override do
        %{source: %{scope: ^axis, index: ^index}} -> true
        _ -> false
      end
    end)
  end

  def scope_override_active?(_group, _selected_matrix_id, _axis, _index), do: false

  def missing_scope_override_active?(group, selected_matrix_id, axis, index)
      when is_map(group) and is_binary(selected_matrix_id) and axis in [:row, :column] and
             is_integer(index) do
    key = "missing:#{axis}:#{index}"

    group
    |> active_set_manual_acceptances()
    |> Map.get(selected_matrix_id, %{})
    |> Map.has_key?(key)
  end

  def missing_scope_override_active?(_group, _selected_matrix_id, _axis, _index), do: false

  def scope_has_nonconforming_positions?(:row, index, expectations)
      when is_integer(index) and is_map(expectations) do
    Enum.any?(expectations, fn {{row, _column}, _label} -> row == index end)
  end

  def scope_has_nonconforming_positions?(:column, index, expectations)
      when is_integer(index) and is_map(expectations) do
    Enum.any?(expectations, fn {{_row, column}, _label} -> column == index end)
  end

  def scope_has_nonconforming_positions?(_axis, _index, _expectations), do: false

  def scope_is_extra_dimension?(axis, index, matrices, selected_matrix_id, group)
      when axis in [:row, :column] and is_integer(index) and is_list(matrices) and
             is_map(group) do
    with {:ok, leader_rows, leader_columns} <-
           PageData.leader_dimensions_for_selected_matrix(group, matrices, selected_matrix_id),
         %{chord_matrix: matrix} <- PageData.selected_matrix(matrices, selected_matrix_id) do
      case axis do
        :row -> index >= leader_rows and index < matrix.number_rows
        :column -> index >= leader_columns and index < matrix.number_columns
      end
    else
      _ -> false
    end
  end

  def scope_is_extra_dimension?(_axis, _index, _matrices, _selected_matrix_id, _group),
    do: false

  def context_menu_row_scope?(assigns), do: match?({:row, _}, current_selection_scope(assigns))

  def context_menu_column_scope?(assigns),
    do: match?({:column, _}, current_selection_scope(assigns))

  def context_menu_can_move_row_up?(assigns) do
    case current_selection_scope(assigns) do
      {:row, row} -> row > 0
      _ -> false
    end
  end

  def context_menu_can_move_row_down?(assigns) do
    case {current_selection_scope(assigns),
          PageData.selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:row, row}, %{chord_matrix: chord_matrix}} -> row < chord_matrix.number_rows - 1
      _ -> false
    end
  end

  def context_menu_can_remove_row?(assigns) do
    case {current_selection_scope(assigns),
          PageData.selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:row, _row}, %{chord_matrix: chord_matrix}} -> chord_matrix.number_rows > 1
      _ -> false
    end
  end

  def context_menu_can_move_column_left?(assigns) do
    case current_selection_scope(assigns) do
      {:column, column} -> column > 0
      _ -> false
    end
  end

  def context_menu_can_move_column_right?(assigns) do
    case {current_selection_scope(assigns),
          PageData.selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:column, column}, %{chord_matrix: chord_matrix}} ->
        column < chord_matrix.number_columns - 1

      _ ->
        false
    end
  end

  defp active_set(%{} = group) do
    case Enum.find(group.sets, &(&1.id == group.active_set_id)) do
      nil -> List.first(group.sets) || %{}
      set -> set
    end
  end

  defp active_set_leader_matrix_id(group) do
    case active_set(group) do
      %{leader_matrix_id: leader_matrix_id} when is_binary(leader_matrix_id) -> leader_matrix_id
      _ -> nil
    end
  end

  defp active_set_validity(group) do
    cond do
      is_map(group) and Map.has_key?(group, :sets) ->
        Map.get(active_set(group), :validity, default_validity())

      is_map(group) and Map.has_key?(group, :validity) ->
        Map.get(group, :validity, default_validity())

      true ->
        default_validity()
    end
  end

  defp active_set_manual_acceptances(group) do
    Map.get(active_set(group), :manual_acceptances, %{})
  end

  defp default_validity do
    %{status: :unknown, checked_at: nil, invalid_matrix_ids: [], accepted_matrix_ids: []}
  end

  def context_menu_can_remove_column?(assigns) do
    case {current_selection_scope(assigns),
          PageData.selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:column, _column}, %{chord_matrix: chord_matrix}} -> chord_matrix.number_columns > 1
      _ -> false
    end
  end

  def ensure_selected_pad_in_bounds(record, row, column) do
    with :ok <- ensure_row_in_bounds(record, row),
         :ok <- ensure_column_in_bounds(record, column) do
      :ok
    end
  end

  def ensure_row_in_bounds(record, row) do
    if row >= 0 and row < record.chord_matrix.number_rows, do: :ok, else: {:error, :invalid_row}
  end

  def ensure_column_in_bounds(record, column) do
    if column >= 0 and column < record.chord_matrix.number_columns,
      do: :ok,
      else: {:error, :invalid_column}
  end

  def selection_present?(socket) do
    is_tuple(socket.assigns.selected_pad) or is_integer(socket.assigns.selected_row) or
      is_integer(socket.assigns.selected_column)
  end

  def selection_present?(selected_pad, selected_row, selected_column) do
    is_tuple(selected_pad) or is_integer(selected_row) or is_integer(selected_column)
  end
end
