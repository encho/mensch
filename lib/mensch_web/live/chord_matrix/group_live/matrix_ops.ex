defmodule MenschWeb.ChordMatrix.GroupLive.MatrixOps do
  alias Mensch.ChordMatrices

  def append_rows_until_index(%{chord_matrix: chord_matrix} = record, target_row)
      when is_integer(target_row) and target_row >= 0 do
    case chord_matrix.number_rows do
      rows when rows <= 0 ->
        {:error, :invalid_row}

      rows when target_row < rows ->
        {:ok, record}

      rows ->
        Enum.reduce_while(rows..target_row, {:ok, record}, fn _row_index, {:ok, acc} ->
          case ChordMatrices.insert_row_after(acc.id, acc.chord_matrix.number_rows - 1) do
            {:ok, updated} -> {:cont, {:ok, updated}}
            {:error, reason} -> {:halt, {:error, reason}}
          end
        end)
    end
  end

  def append_rows_until_index(_record, _target_row), do: {:error, :invalid_row}

  def append_columns_until_index(%{chord_matrix: chord_matrix} = record, target_column)
      when is_integer(target_column) and target_column >= 0 do
    case chord_matrix.number_columns do
      columns when columns <= 0 ->
        {:error, :invalid_column}

      columns when target_column < columns ->
        {:ok, record}

      columns ->
        Enum.reduce_while(columns..target_column, {:ok, record}, fn _column_index, {:ok, acc} ->
          case ChordMatrices.insert_column_right(acc.id, acc.chord_matrix.number_columns - 1) do
            {:ok, updated} -> {:cont, {:ok, updated}}
            {:error, reason} -> {:halt, {:error, reason}}
          end
        end)
    end
  end

  def append_columns_until_index(_record, _target_column), do: {:error, :invalid_column}
end
