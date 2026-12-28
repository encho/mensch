defmodule MenschWeb.ChordMatrix.GroupLive.Assignment do
  alias Mensch.ChordProgressions
  alias Mensch.Harmony.ChordSpec
  alias MenschWeb.ChordMatrix.GroupLive.Forms
  alias MenschWeb.ChordMatrix.GroupLive.Selection

  def maybe_select_assign_chord_from_preview(socket, params, progression_id, chord_index)
      when is_map(params) and is_binary(progression_id) and is_integer(chord_index) do
    case {
      Map.get(params, "select_for_assignment"),
      socket.assigns.show_selection_assign_modal,
      socket.assigns.selection_assign_scope,
      socket.assigns.selection_assign_form[:progression_id].value
    } do
      {"true", true, {:pad, _, _}, ^progression_id} ->
        Phoenix.Component.assign(
          socket,
          :selection_assign_form,
          Forms.selection_assign_form(%{
            "progression_id" => progression_id,
            "chord_index" => to_string(chord_index)
          })
        )

      _ ->
        socket
    end
  end

  def maybe_select_assign_chord_from_preview(socket, _params, _progression_id, _chord_index),
    do: socket

  def prepare_selection_assign_modal(socket) do
    case {Selection.current_selection_scope(socket.assigns), socket.assigns.progressions} do
      {nil, _} ->
        {:error, "Select a pad, row, or column first"}

      {_scope, []} ->
        {:error, "No progressions available for assignment"}

      {scope, [first_progression | _]} ->
        progression_id = first_progression.id
        params = %{"progression_id" => progression_id, "chord_index" => "0"}

        case ensure_progression_loaded(socket, progression_id) do
          {:ok, socket_with_progression} ->
            {:ok,
             socket_with_progression
             |> Phoenix.Component.assign(:selection_assign_scope, scope)
             |> Phoenix.Component.assign(
               :selection_assign_form,
               Forms.selection_assign_form(params)
             )
             |> Phoenix.Component.assign(:show_selection_assign_modal, true)}

          {:error, reason} ->
            {:error, "Failed to load progression: #{inspect(reason)}"}
        end
    end
  end

  def progression_chord_options(progression_records, progression_id)
      when is_map(progression_records) and is_binary(progression_id) do
    case Map.get(progression_records, progression_id) do
      %{progression: %{chords: chords}} when is_list(chords) ->
        Enum.with_index(chords)
        |> Enum.map(fn {chord_spec, index} ->
          %{index: index, label: "#{index + 1}. #{ChordSpec.symbol_label(chord_spec)}"}
        end)

      _ ->
        []
    end
  end

  def progression_chord_options(_progression_records, _progression_id), do: []

  def selection_assign_capacity(%{chord_matrix: chord_matrix}, {:row, _}),
    do: chord_matrix.number_columns

  def selection_assign_capacity(%{chord_matrix: chord_matrix}, {:column, _}),
    do: chord_matrix.number_rows

  def selection_assign_capacity(_record, {:pad, _, _}), do: 1
  def selection_assign_capacity(_record, _scope), do: 0

  def selection_assign_overflow_count(record, scope, chord_options)
      when is_list(chord_options) do
    max(length(chord_options) - selection_assign_capacity(record, scope), 0)
  end

  def selection_assign_highlight?(_record, {:pad, _, _}, option_index, selected_chord_index) do
    selected_index =
      case Forms.parse_non_negative_integer(to_string(selected_chord_index || "0")) do
        {:ok, index} -> index
        _ -> 0
      end

    option_index == selected_index
  end

  def selection_assign_highlight?(
        record,
        {:row, _} = scope,
        option_index,
        _selected_chord_index
      ),
      do: option_index < selection_assign_capacity(record, scope)

  def selection_assign_highlight?(
        record,
        {:column, _} = scope,
        option_index,
        _selected_chord_index
      ),
      do: option_index < selection_assign_capacity(record, scope)

  def selection_assign_highlight?(_record, _scope, _option_index, _selected_chord_index),
    do: false

  def truncate_confirmation_message(%{
        progression_name: progression_name,
        target_label: target_label,
        total_chords: total_chords,
        capacity: capacity,
        overflow_axis_label: overflow_axis_label
      }) do
    overflow_count = max(total_chords - capacity, 0)

    "#{progression_name} has #{total_chords} chords but #{target_label} only has #{capacity} pads. " <>
      "Assign only the first #{capacity} chords and discard #{overflow_count}, " <>
      "or continue assigning into #{overflow_axis_label}."
  end

  def continue_bulk_assign_label(%{axis: :row}), do: "Continue To Next Rows"
  def continue_bulk_assign_label(%{axis: :column}), do: "Continue To Next Columns"
  def continue_bulk_assign_label(_), do: "Continue"

  def axis_capacity(record, :row), do: record.chord_matrix.number_columns
  def axis_capacity(record, :column), do: record.chord_matrix.number_rows

  def axis_target_label(:row, axis_index), do: "selected row #{axis_index + 1}"
  def axis_target_label(:column, axis_index), do: "selected column #{axis_index + 1}"

  def ensure_progression_loaded(socket, id) do
    case Map.get(socket.assigns.progression_records, id) do
      nil ->
        case ChordProgressions.fetch_progression(id) do
          {:ok, progression_record} ->
            {:ok,
             Phoenix.Component.assign(
               socket,
               :progression_records,
               Map.put(socket.assigns.progression_records, id, progression_record)
             )}

          {:error, reason} ->
            {:error, reason}
        end

      _record ->
        {:ok, socket}
    end
  end

  def fetch_progression_for_assignment(socket, progression_id) do
    with {:ok, socket_with_progression} <- ensure_progression_loaded(socket, progression_id),
         %{progression: progression} <-
           Map.get(socket_with_progression.assigns.progression_records, progression_id) do
      {:ok, progression}
    else
      nil -> {:error, :progression_not_found}
      {:error, reason} -> {:error, reason}
    end
  end
end
