defmodule MenschWeb.ChordMatrix.GroupLive.Overrides do
  alias Mensch.ChordMatrixFolders

  def accept_selected_pad_override(group_id, selected_matrix_id, selected_pad) do
    with {row, column} when is_integer(row) and is_integer(column) <- selected_pad,
         {:ok, _group} <-
           ChordMatrixFolders.accept_group_matrix_pad_override(
             group_id,
             selected_matrix_id,
             row,
             column
           ) do
      {:ok, :accepted}
    else
      nil -> {:error, :select_pad_first}
      {:error, :pad_not_nonconforming} -> {:error, :already_matches_leader}
      {:error, :invalid_pad} -> {:error, :invalid_pad}
      {:error, :leader_missing} -> {:error, :leader_missing}
      {:error, reason} -> {:error, {:accept_failed, reason}}
    end
  end

  def remove_selected_pad_override(group_id, selected_matrix_id, selected_pad) do
    with {row, column} when is_integer(row) and is_integer(column) <- selected_pad,
         {:ok, _group} <-
           ChordMatrixFolders.remove_group_matrix_pad_override(
             group_id,
             selected_matrix_id,
             row,
             column
           ) do
      {:ok, :removed}
    else
      nil -> {:error, :select_pad_first}
      {:error, :pad_not_accepted} -> {:error, :not_manually_accepted}
      {:error, :invalid_pad} -> {:error, :invalid_pad}
      {:error, reason} -> {:error, {:remove_failed, reason}}
    end
  end

  def accept_selected_scope_override(group_id, selected_matrix_id, scope) do
    case scope do
      {:row, row} ->
        with {:ok, _group} <-
               ChordMatrixFolders.accept_group_matrix_row_override(
                 group_id,
                 selected_matrix_id,
                 row
               ) do
          {:ok, {:row, row}}
        else
          {:error, :scope_not_nonconforming} -> {:error, :row_nothing_to_accept}
          {:error, reason} -> {:error, {:accept_row_failed, reason}}
        end

      {:column, column} ->
        with {:ok, _group} <-
               ChordMatrixFolders.accept_group_matrix_column_override(
                 group_id,
                 selected_matrix_id,
                 column
               ) do
          {:ok, {:column, column}}
        else
          {:error, :scope_not_nonconforming} -> {:error, :column_nothing_to_accept}
          {:error, reason} -> {:error, {:accept_column_failed, reason}}
        end

      _ ->
        {:error, :select_row_or_column}
    end
  end

  def remove_selected_scope_override(group_id, selected_matrix_id, scope) do
    case scope do
      {:row, row} ->
        with {:ok, _group} <-
               ChordMatrixFolders.remove_group_matrix_row_override(
                 group_id,
                 selected_matrix_id,
                 row
               ) do
          {:ok, {:row, row}}
        else
          {:error, reason} -> {:error, {:remove_row_failed, reason}}
        end

      {:column, column} ->
        with {:ok, _group} <-
               ChordMatrixFolders.remove_group_matrix_column_override(
                 group_id,
                 selected_matrix_id,
                 column
               ) do
          {:ok, {:column, column}}
        else
          {:error, reason} -> {:error, {:remove_column_failed, reason}}
        end

      _ ->
        {:error, :select_row_or_column}
    end
  end

  def accept_missing_row_override(group_id, selected_matrix_id, row) do
    with {:ok, _group} <-
           ChordMatrixFolders.accept_group_matrix_missing_row_override(
             group_id,
             selected_matrix_id,
             row
           ) do
      {:ok, :accepted}
    else
      {:error, reason} -> {:error, {:accept_missing_row_failed, reason}}
    end
  end

  def remove_missing_row_override(group_id, selected_matrix_id, row) do
    with {:ok, _group} <-
           ChordMatrixFolders.remove_group_matrix_missing_row_override(
             group_id,
             selected_matrix_id,
             row
           ) do
      {:ok, :removed}
    else
      {:error, reason} -> {:error, {:remove_missing_row_failed, reason}}
    end
  end

  def accept_missing_column_override(group_id, selected_matrix_id, column) do
    with {:ok, _group} <-
           ChordMatrixFolders.accept_group_matrix_missing_column_override(
             group_id,
             selected_matrix_id,
             column
           ) do
      {:ok, :accepted}
    else
      {:error, reason} -> {:error, {:accept_missing_column_failed, reason}}
    end
  end

  def remove_missing_column_override(group_id, selected_matrix_id, column) do
    with {:ok, _group} <-
           ChordMatrixFolders.remove_group_matrix_missing_column_override(
             group_id,
             selected_matrix_id,
             column
           ) do
      {:ok, :removed}
    else
      {:error, reason} -> {:error, {:remove_missing_column_failed, reason}}
    end
  end
end
