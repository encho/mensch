defmodule MenschWeb.ChordMatrix.GroupLive.UiState do
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordSpec
  alias MenschWeb.ChordMatrix.GroupLive.Forms
  alias MenschWeb.ChordMatrix.GroupLive.PageData
  alias MenschWeb.ChordMatrix.GroupLive.Selection

  def close_preset_pad_context_menu(socket) do
    socket
    |> Phoenix.Component.assign(:show_preset_pad_context_menu, false)
    |> Phoenix.Component.assign(:preset_pad_context_preset_id, nil)
    |> Phoenix.Component.assign(:preset_pad_context_set_id, nil)
    |> Phoenix.Component.assign(:show_preset_pad_color_options, false)
  end

  def close_matrix_pad_context_menu(socket) do
    socket
    |> Phoenix.Component.assign(:show_matrix_pad_context_menu, false)
    |> Phoenix.Component.assign(:matrix_pad_context_matrix_id, nil)
  end

  def maybe_select_scope_from_context_menu(socket, params, clear_detail_fun)
      when is_map(params) and is_function(clear_detail_fun, 1) do
    case {Map.get(params, "row"), Map.get(params, "col")} do
      {row, col} when is_binary(row) and is_binary(col) ->
        with {:ok, parsed_row} <- Forms.parse_non_negative_integer(row),
             {:ok, parsed_col} <- Forms.parse_non_negative_integer(col),
             {:ok, selected_matrix} <- PageData.selected_matrix_record(socket),
             :ok <-
               Selection.ensure_selected_pad_in_bounds(selected_matrix, parsed_row, parsed_col) do
          socket
          |> Phoenix.Component.assign(:selected_pad, {parsed_row, parsed_col})
          |> Phoenix.Component.assign(:selected_row, nil)
          |> Phoenix.Component.assign(:selected_column, nil)
          |> assign_keyboard_from_selected_pad()
        else
          _ -> socket
        end

      _ ->
        case Map.get(params, "row_scope") do
          row_scope when is_binary(row_scope) ->
            with {:ok, parsed_row} <- Forms.parse_non_negative_integer(row_scope),
                 {:ok, selected_matrix} <- PageData.selected_matrix_record(socket),
                 :ok <- Selection.ensure_row_in_bounds(selected_matrix, parsed_row) do
              socket
              |> Phoenix.Component.assign(:selected_row, parsed_row)
              |> Phoenix.Component.assign(:selected_column, nil)
              |> Phoenix.Component.assign(:selected_pad, nil)
              |> Phoenix.Component.assign(:keyboard_source, "Row selected")
              |> clear_detail_fun.()
            else
              _ -> socket
            end

          _ ->
            case Map.get(params, "column_scope") do
              column_scope when is_binary(column_scope) ->
                with {:ok, parsed_column} <- Forms.parse_non_negative_integer(column_scope),
                     {:ok, selected_matrix} <- PageData.selected_matrix_record(socket),
                     :ok <- Selection.ensure_column_in_bounds(selected_matrix, parsed_column) do
                  socket
                  |> Phoenix.Component.assign(:selected_column, parsed_column)
                  |> Phoenix.Component.assign(:selected_row, nil)
                  |> Phoenix.Component.assign(:selected_pad, nil)
                  |> Phoenix.Component.assign(:keyboard_source, "Column selected")
                  |> clear_detail_fun.()
                else
                  _ -> socket
                end

              _ ->
                socket
            end
        end
    end
  end

  def assign_keyboard_from_selected_pad(socket) do
    matrix = PageData.selected_matrix(socket.assigns.matrices, socket.assigns.selected_matrix_id)

    case {matrix, socket.assigns.selected_pad} do
      {%{chord_matrix: %ChordMatrix{} = chord_matrix}, {row, col}} ->
        case ChordMatrix.assignment_at(chord_matrix, row, col) do
          %{chord_spec: %ChordSpec{} = chord_spec} ->
            Phoenix.Component.assign(
              socket,
              :keyboard_source,
              "Selected pad: #{ChordSpec.symbol_label(chord_spec)}"
            )

          _ ->
            Phoenix.Component.assign(socket, :keyboard_source, "Selected pad is empty")
        end

      _ ->
        Phoenix.Component.assign(socket, :keyboard_source, "No chord selected")
    end
  end
end
