defmodule MenschWeb.ChordMatrix.GroupLive.BoardState do
  def adjust_selection_after_insert(socket, operation, index, record) do
    {new_selected_row, new_selected_column} =
      case operation do
        :row_before ->
          {
            shift_selected_index(socket.assigns.selected_row, index, :before),
            socket.assigns.selected_column
          }

        :row_after ->
          {
            shift_selected_index(socket.assigns.selected_row, index + 1, :before),
            socket.assigns.selected_column
          }

        :column_left ->
          {
            socket.assigns.selected_row,
            shift_selected_index(socket.assigns.selected_column, index, :before)
          }

        :column_right ->
          {
            socket.assigns.selected_row,
            shift_selected_index(socket.assigns.selected_column, index + 1, :before)
          }
      end

    socket
    |> Phoenix.Component.assign(
      :selected_row,
      clamp_index(new_selected_row, record.chord_matrix.number_rows)
    )
    |> Phoenix.Component.assign(
      :selected_column,
      clamp_index(new_selected_column, record.chord_matrix.number_columns)
    )
    |> Phoenix.Component.assign(
      :selected_pad,
      shift_selected_pad(socket.assigns.selected_pad, operation, index, record)
    )
  end

  def adjust_selection_after_remove(socket, axis, removed_index, record) do
    new_selected_row =
      case axis do
        :row -> clamp_index(socket.assigns.selected_row, record.chord_matrix.number_rows)
        :column -> clamp_index(socket.assigns.selected_row, record.chord_matrix.number_rows)
      end

    new_selected_column =
      case axis do
        :row -> clamp_index(socket.assigns.selected_column, record.chord_matrix.number_columns)
        :column -> clamp_index(socket.assigns.selected_column, record.chord_matrix.number_columns)
      end

    socket
    |> Phoenix.Component.assign(:selected_row, new_selected_row)
    |> Phoenix.Component.assign(:selected_column, new_selected_column)
    |> Phoenix.Component.assign(
      :selected_pad,
      shift_selected_pad_on_remove(socket.assigns.selected_pad, axis, removed_index, record)
    )
  end

  def count_assignments_in_row(record, row_index) do
    record.chord_matrix.assignments
    |> Map.keys()
    |> Enum.count(fn {row, _column} -> row == row_index end)
  end

  def count_assignments_in_column(record, column_index) do
    record.chord_matrix.assignments
    |> Map.keys()
    |> Enum.count(fn {_row, column} -> column == column_index end)
  end

  def matrix_assigned_pad_count(record) do
    record.chord_matrix.assignments
    |> map_size()
  end

  defp shift_selected_index(nil, _insertion_index, _mode), do: nil

  defp shift_selected_index(index, insertion_index, :before) when is_integer(index) do
    if index >= insertion_index, do: index + 1, else: index
  end

  def clamp_index(nil, _max), do: nil
  def clamp_index(_index, max) when max <= 0, do: nil

  def clamp_index(index, max) when is_integer(index) do
    index
    |> max(0)
    |> min(max - 1)
  end

  defp shift_selected_pad(nil, _operation, _index, _record), do: nil

  defp shift_selected_pad({row, column}, operation, index, record) do
    shifted =
      case operation do
        :row_before -> if(row >= index, do: {row + 1, column}, else: {row, column})
        :row_after -> if(row > index, do: {row + 1, column}, else: {row, column})
        :column_left -> if(column >= index, do: {row, column + 1}, else: {row, column})
        :column_right -> if(column > index, do: {row, column + 1}, else: {row, column})
      end

    clamp_pad(shifted, record)
  end

  defp shift_selected_pad_on_remove(nil, _axis, _removed_index, _record), do: nil

  defp shift_selected_pad_on_remove({row, column}, :row, removed_index, record) do
    shifted =
      cond do
        row == removed_index -> {min(removed_index, record.chord_matrix.number_rows - 1), column}
        row > removed_index -> {row - 1, column}
        true -> {row, column}
      end

    clamp_pad(shifted, record)
  end

  defp shift_selected_pad_on_remove({row, column}, :column, removed_index, record) do
    shifted =
      cond do
        column == removed_index ->
          {row, min(removed_index, record.chord_matrix.number_columns - 1)}

        column > removed_index ->
          {row, column - 1}

        true ->
          {row, column}
      end

    clamp_pad(shifted, record)
  end

  def clamp_pad(nil, _record), do: nil

  def clamp_pad({row, column}, %{chord_matrix: chord_matrix}) do
    cond do
      chord_matrix.number_rows <= 0 or chord_matrix.number_columns <= 0 -> nil
      row < 0 or column < 0 -> nil
      row >= chord_matrix.number_rows or column >= chord_matrix.number_columns -> nil
      true -> {row, column}
    end
  end
end
