defmodule MenschWeb.ChordMatrixGroupLive do
  use MenschWeb, :live_view

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.ChordMatrixPadPlayer
  alias Mensch.ChordProgressions
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordSpec
  alias Mensch.PerformanceAssembler
  alias Mensch.SampleContext
  alias Mensch.SampleBlueprint
  alias Mensch.SampleDb

  @default_rows 2
  @default_columns 8
  @mpe_chart_colors ["#FF7A1A", "#2FD5C8", "#75B8FF", "#B188FF", "#9BF25A", "#FF5D8F"]
  @mpe_chart_height 84
  @preset_pad_palette [
    %{key: "none", label: "Default", hex: nil},
    %{key: "sunset", label: "Sunset", hex: "#FF7A1A"},
    %{key: "teal", label: "Teal", hex: "#2FD5C8"},
    %{key: "sky", label: "Sky", hex: "#75B8FF"},
    %{key: "violet", label: "Violet", hex: "#B188FF"},
    %{key: "lime", label: "Lime", hex: "#9BF25A"},
    %{key: "rose", label: "Rose", hex: "#FF5D8F"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    new_preset_machine_settings =
      normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})

    {:ok,
     socket
     |> assign(:midi_status, Mensch.Midi.Connection.status())
     |> assign(:group, nil)
     |> assign(:matrices, [])
     |> assign(:samples, [])
     |> assign(:selected_matrix_id, nil)
     |> assign(:selected_pad, {0, 0})
     |> assign(:selected_row, nil)
     |> assign(:selected_column, nil)
     |> assign(:chord_matrix_play_mode, true)
     |> assign(:show_board_context_menu, false)
     |> assign(:board_context_menu_x, 0)
     |> assign(:board_context_menu_y, 0)
     |> assign(:show_matrix_settings_modal, false)
     |> assign(:show_group_presets_table_modal, false)
     |> assign(:show_group_matrices_table_modal, false)
     |> assign(:show_sample_presets_modal, false)
     |> assign(:show_preset_pad_context_menu, false)
     |> assign(:preset_pad_context_menu_x, 0)
     |> assign(:preset_pad_context_menu_y, 0)
     |> assign(:preset_pad_context_preset_id, nil)
     |> assign(:show_preset_pad_color_options, false)
     |> assign(:show_matrix_pad_context_menu, false)
     |> assign(:matrix_pad_context_menu_x, 0)
     |> assign(:matrix_pad_context_menu_y, 0)
     |> assign(:matrix_pad_context_matrix_id, nil)
     |> assign(:show_edit_matrix_name_modal, false)
     |> assign(:editing_matrix_name_id, nil)
     |> assign(:edit_matrix_name_form, edit_matrix_name_form("", ""))
     |> assign(:show_delete_matrix_modal, false)
     |> assign(:pending_delete_matrix_id, nil)
     |> assign(
       :matrix_settings_form,
       matrix_settings_form(%{
         "name" => "",
         "description" => "",
         "bpm" => "120",
         "frame_mbeats" => "50",
         "preset_default_pad_sound_mbeats" => "4000",
         "preset_default_pad_total_duration_mbeats" => "4000",
         "group_play_mode" => "true",
         "pad_total_duration_mbeats" => "4000",
         "time_signature_numerator" => "4",
         "time_signature_denominator" => "4"
       })
     )
     |> assign(:show_selection_assign_modal, false)
     |> assign(:selection_assign_scope, nil)
     |> assign(
       :selection_assign_form,
       selection_assign_form(%{"progression_id" => "", "chord_index" => "0"})
     )
     |> assign(:bulk_assign_confirm, nil)
     |> assign(:progressions, ChordProgressions.list_progressions())
     |> assign(:expanded_progression_ids, MapSet.new())
     |> assign(:progression_records, %{})
     |> assign(:keyboard_source, "No chord selected")
     |> assign(:note_matrix, [])
     |> assign(:note_matrix_grid, %{subbeat_pcts: [], beat_pcts: [], bar_pcts: []})
     |> assign(:pressure_chart, [])
     |> assign(:slide_chart, [])
     |> assign(:bend_chart, [])
     |> assign(:pressure_axis, pressure_slide_axis())
     |> assign(:slide_axis, pressure_slide_axis())
     |> assign(:bend_axis, bend_axis({-1.0, 1.0}))
     |> assign(:chart_grid, %{subbeat_xs: [], beat_xs: [], bar_xs: []})
     |> assign(:nonconforming_pad_expectations, %{})
     |> assign(:accepted_override_pad_expectations, %{})
     |> assign(:nonconforming_expectations_by_matrix_id, %{})
     |> assign(:accepted_overrides_by_matrix_id, %{})
     |> assign(:group_detail_tab, :matrices)
     |> assign(
       :new_preset_form,
       new_preset_form("", 4000, 4000, SampleBlueprint.default_blueprint_id())
     )
     |> assign(:new_preset_machine_settings, new_preset_machine_settings)
     |> assign(:new_preset_machine_schema, machine_settings_schema(new_preset_machine_settings))
     |> assign(
       :edit_preset_form,
       edit_preset_form("", 4000, 4000, SampleBlueprint.default_blueprint_id())
     )
     |> assign(:edit_preset_machine_settings, new_preset_machine_settings)
     |> assign(:edit_preset_machine_schema, machine_settings_schema(new_preset_machine_settings))
     |> assign(:show_edit_preset_modal, false)
     |> assign(:editing_preset_id, nil)
     |> assign(:group_validity_badge, nil)}

    end

  @impl true
  def handle_params(%{"group_id" => group_id} = params, _uri, socket) do
    selected_matrix_id =
      params
      |> Map.get("matrix_id")
      |> normalize_matrix_id_param(socket.assigns.selected_matrix_id)

    case load_group_page_data(group_id, selected_matrix_id) do
      {:ok, assigns} ->
        selected_matrix = selected_matrix(assigns.matrices, assigns.selected_matrix_id)
        preset_pad_sound_mbeats = group_preset_default_pad_sound_mbeats(assigns.group)
        preset_pad_total_mbeats = group_preset_default_pad_total_mbeats(assigns.group)
        preset_blueprint_id = SampleBlueprint.default_blueprint_id()
        preset_machine_settings = normalize_machine_settings(preset_blueprint_id, %{})

        {:noreply,
         socket
         |> apply_group_page_assigns(assigns)
         |> assign(:matrix_settings_form, matrix_settings_form(assigns.group, selected_matrix))
         |> assign(
           :new_preset_form,
           new_preset_form(
             "",
             preset_pad_sound_mbeats,
             preset_pad_total_mbeats,
             preset_blueprint_id
           )
         )
         |> assign(:new_preset_machine_settings, preset_machine_settings)
         |> assign(:new_preset_machine_schema, machine_settings_schema(preset_machine_settings))
         |> assign(
           :edit_preset_form,
           edit_preset_form(
             "",
             preset_pad_sound_mbeats,
             preset_pad_total_mbeats,
             preset_blueprint_id
           )
         )
         |> assign(:edit_preset_machine_settings, preset_machine_settings)
         |> assign(:edit_preset_machine_schema, machine_settings_schema(preset_machine_settings))
         |> assign_keyboard_from_selected_pad()
         |> maybe_refresh_detail_mpe_data()}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Group not found")
         |> push_navigate(to: ~p"/chord-matrix")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to load group: #{inspect(reason)}")
         |> push_navigate(to: ~p"/chord-matrix")}
    end
  end

  @impl true
  def handle_event("reconnect_midi", _params, socket) do
    {:noreply, assign(socket, :midi_status, Mensch.Midi.Connection.reconnect())}
  end

  @impl true
  def handle_event("create_group_matrix", _params, socket) do
    case ChordMatrixFolders.create_matrix_for_group(
           socket.assigns.group.id,
           @default_rows,
           @default_columns
         ) do
      {:ok, %{mode: mode, matrix: matrix}} ->
        with {:ok, _renamed_matrix} <-
               ChordMatrices.update_name(matrix.id, generated_matrix_name()),
             {:ok, _group} <-
               ChordMatrixFolders.set_group_leader(socket.assigns.group.id, matrix.id) do
          message = if mode == :leader, do: "Leader matrix created", else: "Leader cloned"

          {:noreply,
           socket
           |> refresh_group_page_data(matrix.id)
           |> put_flash(:info, message)}
        else
          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to name matrix: #{inspect(reason)}")}
        end

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create matrix: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "select_matrix",
        %{"matrix_select" => %{"selected_matrix_id" => matrix_id}},
        socket
      ) do
    normalized_matrix_id = normalize_matrix_id_param(matrix_id)

    {:noreply,
     socket
     |> refresh_group_page_data(normalized_matrix_id)
     |> maybe_patch_selected_matrix_param(normalized_matrix_id)
     |> close_matrix_pad_context_menu()}
  end

  @impl true
  def handle_event("select_matrix", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_matrix_quick", %{"matrix_id" => matrix_id}, socket) do
    normalized_matrix_id = normalize_matrix_id_param(matrix_id)

    {:noreply,
     socket
     |> refresh_group_page_data(normalized_matrix_id)
     |> maybe_patch_selected_matrix_param(normalized_matrix_id)
     |> close_matrix_pad_context_menu()}
  end

  @impl true
  def handle_event("select_matrix_quick", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_group_detail_tab", %{"tab" => tab}, socket) do
    case tab do
      "matrices" -> {:noreply, assign(socket, :group_detail_tab, :matrices)}
      "presets" -> {:noreply, assign(socket, :group_detail_tab, :presets)}
      "samples" -> {:noreply, assign(socket, :group_detail_tab, :samples)}
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def handle_event("switch_group_detail_tab", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("delete_group_matrix", %{"matrix_id" => matrix_id}, socket) do
    {:noreply, do_delete_group_matrix(socket, matrix_id)}
  end

  @impl true
  def handle_event("delete_group_matrix", _params, socket) do
    {:noreply, put_flash(socket, :error, "Invalid matrix selection")}
  end

  @impl true
  def handle_event("open_delete_group_matrix_modal", %{"matrix_id" => matrix_id}, socket) do
    {:noreply,
     socket
     |> close_matrix_pad_context_menu()
     |> assign(:show_delete_matrix_modal, true)
     |> assign(:pending_delete_matrix_id, matrix_id)}
  end

  @impl true
  def handle_event("open_delete_group_matrix_modal", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("close_delete_group_matrix_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_delete_matrix_modal, false)
     |> assign(:pending_delete_matrix_id, nil)}
  end

  @impl true
  def handle_event("confirm_delete_group_matrix", _params, socket) do
    case socket.assigns.pending_delete_matrix_id do
      matrix_id when is_binary(matrix_id) and matrix_id != "" ->
        {:noreply, do_delete_group_matrix(socket, matrix_id)}

      _ ->
        {:noreply,
         socket
         |> assign(:show_delete_matrix_modal, false)
         |> assign(:pending_delete_matrix_id, nil)
         |> put_flash(:error, "No matrix selected for deletion")}
    end
  end

  @impl true
  def handle_event("rename_group_matrix", %{"matrix_id" => matrix_id, "name" => name}, socket) do
    current_name =
      socket.assigns.matrices
      |> Enum.find(&(&1.id == matrix_id))
      |> case do
        nil -> nil
        matrix -> matrix.name
      end

    with true <- String.trim(matrix_id) != "",
         {:ok, normalized_name} <- parse_required_string(name),
         false <- normalized_name == current_name,
         {:ok, _updated_matrix} <- ChordMatrices.update_name(matrix_id, normalized_name) do
      {:noreply, refresh_group_page_data(socket, socket.assigns.selected_matrix_id)}
    else
      false ->
        {:noreply, socket}

      {:error, "name is required"} ->
        {:noreply, put_flash(socket, :error, "Name is required")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update matrix name: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("rename_group_matrix", _params, socket) do
    {:noreply, put_flash(socket, :error, "Invalid matrix rename request")}
  end

  @impl true
  def handle_event("open_edit_group_matrix_name_modal", %{"matrix_id" => matrix_id}, socket) do
    case Enum.find(socket.assigns.matrices, &(&1.id == matrix_id)) do
      nil ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Matrix not found")}

      matrix ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> assign(:show_edit_matrix_name_modal, true)
         |> assign(:editing_matrix_name_id, matrix.id)
         |> assign(:edit_matrix_name_form, edit_matrix_name_form(matrix.name, matrix.id))}
    end
  end

  @impl true
  def handle_event("open_edit_group_matrix_name_modal", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("close_edit_group_matrix_name_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_edit_matrix_name_modal, false)
     |> assign(:editing_matrix_name_id, nil)
     |> assign(:edit_matrix_name_form, edit_matrix_name_form("", ""))}
  end

  @impl true
  def handle_event("save_edit_group_matrix_name_modal", %{"matrix_name" => params}, socket) do
    matrix_id = params |> Map.get("matrix_id") |> to_string()
    name = params |> Map.get("name") |> to_string()

    current_name =
      socket.assigns.matrices
      |> Enum.find(&(&1.id == matrix_id))
      |> case do
        nil -> nil
        matrix -> matrix.name
      end

    with true <- String.trim(matrix_id) != "",
         {:ok, normalized_name} <- parse_required_string(name),
         false <- normalized_name == current_name,
         {:ok, _updated_matrix} <- ChordMatrices.update_name(matrix_id, normalized_name) do
      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id)
       |> assign(:show_edit_matrix_name_modal, false)
       |> assign(:editing_matrix_name_id, nil)
       |> assign(:edit_matrix_name_form, edit_matrix_name_form("", ""))
       |> put_flash(:info, "Matrix name updated")}
    else
      false ->
        {:noreply,
         socket
         |> assign(:show_edit_matrix_name_modal, false)
         |> assign(:editing_matrix_name_id, nil)
         |> assign(:edit_matrix_name_form, edit_matrix_name_form("", ""))}

      {:error, "name is required"} ->
        {:noreply,
         socket
         |> assign(:edit_matrix_name_form, edit_matrix_name_form(name, matrix_id))
         |> put_flash(:error, "Name is required")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:edit_matrix_name_form, edit_matrix_name_form(name, matrix_id))
         |> put_flash(:error, "Failed to update matrix name: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("save_edit_group_matrix_name_modal", _params, socket) do
    {:noreply, put_flash(socket, :error, "Invalid matrix rename request")}
  end

  @impl true
  def handle_event("accept_selected_pad_override", _params, socket) do
    with {row, column} when is_integer(row) and is_integer(column) <- socket.assigns.selected_pad,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _group} <-
           ChordMatrixFolders.accept_group_matrix_pad_override(
             socket.assigns.group.id,
             selected_matrix.id,
             row,
             column
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Pad marked as accepted")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}

      {:error, :pad_not_nonconforming} ->
        {:noreply, put_flash(socket, :error, "Selected pad already matches leader")}

      {:error, :invalid_pad} ->
        {:noreply, put_flash(socket, :error, "Selected pad cannot be accepted")}

      {:error, :leader_missing} ->
        {:noreply, put_flash(socket, :error, "Leader matrix is missing")}

      {:error, reason} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "Failed to accept override for selected pad: #{inspect(reason)}"
         )}
    end
  end

  @impl true
  def handle_event("remove_selected_pad_override", _params, socket) do
    with {row, column} when is_integer(row) and is_integer(column) <- socket.assigns.selected_pad,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _group} <-
           ChordMatrixFolders.remove_group_matrix_pad_override(
             socket.assigns.group.id,
             selected_matrix.id,
             row,
             column
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Manual acceptance removed")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}

      {:error, :pad_not_accepted} ->
        {:noreply, put_flash(socket, :error, "Selected pad is not manually accepted")}

      {:error, :invalid_pad} ->
        {:noreply, put_flash(socket, :error, "Selected pad cannot remove acceptance")}

      {:error, reason} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "Failed to remove manual acceptance: #{inspect(reason)}"
         )}
    end
  end

  @impl true
  def handle_event("accept_selected_scope_override", _params, socket) do
    case current_selection_scope(socket.assigns) do
      {:row, row} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _group} <-
               ChordMatrixFolders.accept_group_matrix_row_override(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 row
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_row, row)
           |> assign(:selected_column, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Row marked as accepted")}
        else
          {:error, :scope_not_nonconforming} ->
            {:noreply, put_flash(socket, :error, "Selected row has nothing to accept")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to accept row: #{inspect(reason)}")}
        end

      {:column, column} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _group} <-
               ChordMatrixFolders.accept_group_matrix_column_override(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 column
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_column, column)
           |> assign(:selected_row, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Column marked as accepted")}
        else
          {:error, :scope_not_nonconforming} ->
            {:noreply, put_flash(socket, :error, "Selected column has nothing to accept")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to accept column: #{inspect(reason)}")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "Select a row or column first")}
    end
  end

  @impl true
  def handle_event("remove_selected_scope_override", _params, socket) do
    case current_selection_scope(socket.assigns) do
      {:row, row} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _group} <-
               ChordMatrixFolders.remove_group_matrix_row_override(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 row
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_row, row)
           |> assign(:selected_column, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Row acceptance removed")}
        else
          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to remove row acceptance: #{inspect(reason)}")}
        end

      {:column, column} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _group} <-
               ChordMatrixFolders.remove_group_matrix_column_override(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 column
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_column, column)
           |> assign(:selected_row, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Column acceptance removed")}
        else
          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to remove column acceptance: #{inspect(reason)}")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "Select a row or column first")}
    end
  end

  @impl true
  def handle_event("accept_missing_row_override", %{"row" => row}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _group} <-
           ChordMatrixFolders.accept_group_matrix_missing_row_override(
             socket.assigns.group.id,
             selected_matrix.id,
             parsed_row
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing row accepted")}
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to accept missing row: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_missing_row_override", %{"row" => row}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _group} <-
           ChordMatrixFolders.remove_group_matrix_missing_row_override(
             socket.assigns.group.id,
             selected_matrix.id,
             parsed_row
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing row acceptance removed")}
    else
      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to remove missing row acceptance: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("accept_missing_column_override", %{"column" => column}, socket) do
    with {:ok, parsed_column} <- parse_non_negative_integer(column),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _group} <-
           ChordMatrixFolders.accept_group_matrix_missing_column_override(
             socket.assigns.group.id,
             selected_matrix.id,
             parsed_column
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing column accepted")}
    else
      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to accept missing column: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_missing_column_override", %{"column" => column}, socket) do
    with {:ok, parsed_column} <- parse_non_negative_integer(column),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _group} <-
           ChordMatrixFolders.remove_group_matrix_missing_column_override(
             socket.assigns.group.id,
             selected_matrix.id,
             parsed_column
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing column acceptance removed")}
    else
      {:error, reason} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "Failed to remove missing column acceptance: #{inspect(reason)}"
         )}
    end
  end

  @impl true
  def handle_event("select_pad", %{"row" => row, "col" => col}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, parsed_col} <- parse_non_negative_integer(col),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         :ok <- ensure_selected_pad_in_bounds(selected_matrix, parsed_row, parsed_col) do
      socket =
        socket
        |> assign(:selected_pad, {parsed_row, parsed_col})
        |> assign(:selected_row, nil)
        |> assign(:selected_column, nil)
        |> assign(:show_board_context_menu, false)
        |> assign_keyboard_from_selected_pad()

      if socket.assigns.chord_matrix_play_mode do
        case ChordMatrix.assignment_at(selected_matrix.chord_matrix, parsed_row, parsed_col) do
          %{chord_spec: %ChordSpec{} = chord_spec} ->
            case group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
              {:ok, performance} ->
                socket =
                  socket
                  |> assign_detail_mpe_data(performance)

                case ChordMatrixPadPlayer.play_performance(performance) do
                  :ok ->
                    {:noreply, socket}

                  {:error, :disconnected} ->
                    {:noreply, put_flash(socket, :error, "MIDI is disconnected")}

                  {:error, reason} ->
                    {:noreply,
                     put_flash(socket, :error, "Pad playback failed: #{inspect(reason)}")}
                end

              {:error, reason} ->
                {:noreply, put_flash(socket, :error, "Pad playback failed: #{inspect(reason)}")}
            end

          _ ->
            {:noreply, clear_detail_mpe_data(socket)}
        end
      else
        {:noreply, socket |> maybe_refresh_detail_mpe_data()}
      end
    else
      _ -> {:noreply, put_flash(socket, :error, "Invalid pad selection")}
    end
  end

  @impl true
  def handle_event("select_row", %{"row" => row}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         :ok <- ensure_row_in_bounds(selected_matrix, parsed_row) do
      {:noreply,
       socket
       |> assign(:selected_row, parsed_row)
       |> assign(:selected_column, nil)
       |> assign(:selected_pad, nil)
       |> assign(:show_board_context_menu, false)
       |> assign(:keyboard_source, "Row selected")
       |> clear_detail_mpe_data()}
    else
      _ -> {:noreply, put_flash(socket, :error, "Invalid row selection")}
    end
  end

  @impl true
  def handle_event("select_column", %{"column" => column}, socket) do
    with {:ok, parsed_column} <- parse_non_negative_integer(column),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         :ok <- ensure_column_in_bounds(selected_matrix, parsed_column) do
      {:noreply,
       socket
       |> assign(:selected_column, parsed_column)
       |> assign(:selected_row, nil)
       |> assign(:selected_pad, nil)
       |> assign(:show_board_context_menu, false)
       |> assign(:keyboard_source, "Column selected")
       |> clear_detail_mpe_data()}
    else
      _ -> {:noreply, put_flash(socket, :error, "Invalid column selection")}
    end
  end

  @impl true
  def handle_event("open_matrix_settings_modal", _params, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket) do
      {:noreply,
       socket
       |> assign(
         :matrix_settings_form,
         matrix_settings_form(socket.assigns.group, selected_matrix)
       )
       |> assign(:show_matrix_settings_modal, true)}
    else
      _ -> {:noreply, put_flash(socket, :error, "No matrix selected")}
    end
  end

  @impl true
  def handle_event("close_matrix_settings_modal", _params, socket) do
    {:noreply, assign(socket, :show_matrix_settings_modal, false)}
  end

  @impl true
  def handle_event("open_sample_presets_modal", _params, socket) do
    {:noreply, assign(socket, :show_sample_presets_modal, true)}
  end

  @impl true
  def handle_event("close_sample_presets_modal", _params, socket) do
    {:noreply, assign(socket, :show_sample_presets_modal, false)}
  end

  @impl true
  def handle_event("open_group_presets_table_modal", _params, socket) do
    {:noreply, assign(socket, :show_group_presets_table_modal, true)}
  end

  @impl true
  def handle_event("close_group_presets_table_modal", _params, socket) do
    {:noreply, assign(socket, :show_group_presets_table_modal, false)}
  end

  @impl true
  def handle_event("open_group_matrices_table_modal", _params, socket) do
    {:noreply, assign(socket, :show_group_matrices_table_modal, true)}
  end

  @impl true
  def handle_event("close_group_matrices_table_modal", _params, socket) do
    {:noreply, assign(socket, :show_group_matrices_table_modal, false)}
  end

  @impl true
  def handle_event(
        "open_group_matrix_pad_context_menu",
        %{"x" => x, "y" => y, "matrix_id" => matrix_id},
        socket
      ) do
    with {:ok, pos_x} <- parse_non_negative_integer(x),
         {:ok, pos_y} <- parse_non_negative_integer(y),
         true <- Enum.any?(socket.assigns.matrices, &(&1.id == matrix_id)) do
      {:noreply,
       socket
       |> assign(:show_matrix_pad_context_menu, true)
       |> assign(:matrix_pad_context_menu_x, pos_x)
       |> assign(:matrix_pad_context_menu_y, pos_y)
       |> assign(:matrix_pad_context_matrix_id, matrix_id)}
    else
      _ -> {:noreply, close_matrix_pad_context_menu(socket)}
    end
  end

  @impl true
  def handle_event("close_group_matrix_pad_context_menu", _params, socket) do
    {:noreply, close_matrix_pad_context_menu(socket)}
  end

  @impl true
  def handle_event("make_group_matrix_leader", _params, socket) do
    with matrix_id when is_binary(matrix_id) <- socket.assigns.matrix_pad_context_matrix_id,
         true <- Enum.any?(socket.assigns.matrices, &(&1.id == matrix_id)),
         {:ok, _group} <- ChordMatrixFolders.set_group_leader(socket.assigns.group.id, matrix_id) do
      active_matrix_id = socket.assigns.selected_matrix_id

      {:noreply,
       socket
       |> refresh_group_page_data(active_matrix_id)
       |> maybe_patch_selected_matrix_param(active_matrix_id)
       |> close_matrix_pad_context_menu()
       |> put_flash(:info, "Leader updated")}
    else
      false ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Invalid matrix selection")}

      {:error, reason} ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Failed to update leader: #{inspect(reason)}")}

      _ ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Select a matrix first")}
    end
  end

  @impl true
  def handle_event(
        "open_group_preset_pad_context_menu",
        %{"x" => x, "y" => y, "preset_id" => preset_id},
        socket
      ) do
    with {:ok, pos_x} <- parse_non_negative_integer(x),
         {:ok, pos_y} <- parse_non_negative_integer(y),
         true <- Enum.any?(socket.assigns.group.presets, &(&1.id == preset_id)) do
      {:noreply,
       socket
       |> assign(:show_preset_pad_context_menu, true)
       |> assign(:preset_pad_context_menu_x, pos_x)
       |> assign(:preset_pad_context_menu_y, pos_y)
       |> assign(:preset_pad_context_preset_id, preset_id)
       |> assign(:show_preset_pad_color_options, false)}
    else
      _ -> {:noreply, assign(socket, :show_preset_pad_context_menu, false)}
    end
  end

  @impl true
  def handle_event("close_group_preset_pad_context_menu", _params, socket) do
    {:noreply, close_preset_pad_context_menu(socket)}
  end

  @impl true
  def handle_event("toggle_group_preset_pad_color_options", _params, socket) do
    {:noreply,
     assign(
       socket,
       :show_preset_pad_color_options,
       not socket.assigns.show_preset_pad_color_options
     )}
  end

  @impl true
  def handle_event("set_group_preset_pad_color", %{"color" => color_key}, socket) do
    with preset_id when is_binary(preset_id) <- socket.assigns.preset_pad_context_preset_id,
         {:ok, normalized_color} <- normalize_preset_pad_color(color_key),
         {:ok, _group} <-
           ChordMatrixFolders.update_group_preset_color(
             socket.assigns.group.id,
             preset_id,
             normalized_color
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id)
       |> assign(:show_preset_pad_context_menu, false)
       |> assign(:preset_pad_context_preset_id, nil)
       |> assign(:show_preset_pad_color_options, false)
       |> put_flash(:info, "Preset pad color updated")}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Invalid preset pad color")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to update preset pad color: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Select a preset pad first")}
    end
  end

  @impl true
  def handle_event("save_matrix_settings_modal", %{"matrix_settings" => params}, socket) do
    name = Map.get(params, "name", "")
    description = Map.get(params, "description", "")
    bpm_value = Map.get(params, "bpm", "")
    frame_mbeats_value = Map.get(params, "frame_mbeats", "")
    preset_default_sound_value = Map.get(params, "preset_default_pad_sound_mbeats", "")
    preset_default_total_value = Map.get(params, "preset_default_pad_total_duration_mbeats", "")

    group_play_mode_value =
      Map.get(params, "group_play_mode", to_string(socket.assigns.chord_matrix_play_mode))

    ts_num_value = Map.get(params, "time_signature_numerator", "")
    ts_den_value = Map.get(params, "time_signature_denominator", "")

    with {:ok, normalized_name} <- parse_required_string(name),
         {:ok, normalized_description} <- parse_optional_string(description),
         {:ok, parsed_bpm} <- parse_modal_positive_integer(bpm_value, :bpm),
         {:ok, parsed_frame_mbeats} <-
           parse_modal_positive_integer(frame_mbeats_value, :frame_mbeats),
         {:ok, parsed_default_sound} <-
           parse_modal_positive_integer(preset_default_sound_value, :preset_default_sound),
         {:ok, parsed_default_total} <-
           parse_modal_positive_integer(preset_default_total_value, :preset_default_total),
         {:ok, parsed_group_play_mode} <- parse_modal_boolean(group_play_mode_value),
         true <- parsed_default_total >= parsed_default_sound,
         {:ok, parsed_ts_num} <- parse_modal_positive_integer(ts_num_value, :time_signature),
         {:ok, parsed_ts_den} <- parse_modal_positive_integer(ts_den_value, :time_signature),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         :ok <-
           validate_group_matrix_settings(
             socket.assigns.group,
             parsed_bpm,
             parsed_frame_mbeats,
             {parsed_ts_num, parsed_ts_den}
           ),
         {:ok, _group} <-
           ChordMatrixFolders.update_group_name(socket.assigns.group.id, normalized_name),
         {:ok, _group} <-
           ChordMatrixFolders.update_group_description(
             socket.assigns.group.id,
             normalized_description
           ),
         {:ok, _group} <-
           ChordMatrixFolders.update_group_preset_defaults(
             socket.assigns.group.id,
             parsed_default_sound,
             parsed_default_total
           ),
         {:ok, _group} <-
           ChordMatrixFolders.update_group_play_mode(
             socket.assigns.group.id,
             parsed_group_play_mode
           ),
         {:ok, _updated_group} <-
           apply_group_matrix_settings(
             socket.assigns.group,
             parsed_bpm,
             parsed_frame_mbeats,
             {parsed_ts_num, parsed_ts_den}
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(
         :new_preset_form,
         new_preset_form(
           "",
           parsed_default_sound,
           parsed_default_total,
           SampleBlueprint.default_blueprint_id()
         )
       )
       |> assign(
         :edit_preset_form,
         edit_preset_form(
           "",
           parsed_default_sound,
           parsed_default_total,
           SampleBlueprint.default_blueprint_id()
         )
       )
       |> assign(:chord_matrix_play_mode, parsed_group_play_mode)
       |> assign(:show_matrix_settings_modal, false)
       |> put_flash(:info, "Group matrix settings updated")}
    else
      {:error, "name is required"} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Name is required")}

      {:error, :invalid_integer} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Matrix settings must be positive integers")}

      {:error, :invalid_frame_mbeats} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Frame mbeats must be a positive divisor of 1000")}

      {:error, :invalid_preset_default_pad_sound_mbeats} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Preset default sound must be a positive integer")}

      {:error, :invalid_preset_default_pad_total_duration_mbeats} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Preset default total must be a positive integer")}

      false ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Preset default total must be >= preset default sound")}

      {:error, :preset_exceeds_total_duration} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Pad total duration must be >= every preset sound")}

      {:error, :invalid_time_signature} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Time signature must be positive integers")}

      {:error, :matrix_locked_by_samples} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Matrix settings are locked because at least one sample exists")}

      {:error, :folder_name_taken} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Group name is already taken")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Failed to update settings: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("insert_row_before_selected", _params, socket) do
    with row when is_integer(row) <- socket.assigns.selected_row,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, record} <- ChordMatrices.insert_row_before(selected_matrix.id, row),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> adjust_selection_after_insert(:row_before, row, record)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Row inserted before selected row")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a row first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Insert failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("insert_row_after_selected", _params, socket) do
    with row when is_integer(row) <- socket.assigns.selected_row,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, record} <- ChordMatrices.insert_row_after(selected_matrix.id, row),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> adjust_selection_after_insert(:row_after, row, record)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Row inserted after selected row")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a row first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Insert failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("move_selected_row_up", _params, socket) do
    with row when is_integer(row) <- socket.assigns.selected_row,
         true <- row > 0,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, record} <- ChordMatrices.move_row_up(selected_matrix.id, row),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> assign(:selected_row, row - 1)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Moved selected row up")}
    else
      nil -> {:noreply, put_flash(socket, :error, "Select a row first")}
      false -> {:noreply, put_flash(socket, :error, "Selected row is already at the top")}
      {:error, reason} -> {:noreply, put_flash(socket, :error, "Move failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("move_selected_row_down", _params, socket) do
    with row when is_integer(row) <- socket.assigns.selected_row,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         true <- row < selected_matrix.chord_matrix.number_rows - 1,
         {:ok, record} <- ChordMatrices.move_row_down(selected_matrix.id, row),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> assign(:selected_row, row + 1)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Moved selected row down")}
    else
      nil -> {:noreply, put_flash(socket, :error, "Select a row first")}
      false -> {:noreply, put_flash(socket, :error, "Selected row is already at the bottom")}
      {:error, reason} -> {:noreply, put_flash(socket, :error, "Move failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_selected_row", _params, socket) do
    with row when is_integer(row) <- socket.assigns.selected_row,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         true <- selected_matrix.chord_matrix.number_rows > 1,
         deleted_count <- count_assignments_in_row(selected_matrix, row),
         {:ok, record} <- ChordMatrices.remove_row(selected_matrix.id, row),
         {:ok, _group} <-
           ChordMatrixFolders.remap_group_matrix_overrides_after_row_removed(
             socket.assigns.group.id,
             selected_matrix.id,
             row
           ) do
      message =
        if deleted_count > 0,
          do: "Removed selected row (#{deleted_count} assigned pad(s) deleted)",
          else: "Removed selected row"

      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> adjust_selection_after_remove(:row, row, record)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, message)}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a row first")}

      false ->
        {:noreply, put_flash(socket, :error, "Matrix must keep at least one row")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Remove failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("insert_column_left_selected", _params, socket) do
    with column when is_integer(column) <- socket.assigns.selected_column,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, record} <- ChordMatrices.insert_column_left(selected_matrix.id, column),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> adjust_selection_after_insert(:column_left, column, record)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Column inserted left of selected column")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a column first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Insert failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("insert_column_right_selected", _params, socket) do
    with column when is_integer(column) <- socket.assigns.selected_column,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, record} <- ChordMatrices.insert_column_right(selected_matrix.id, column),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> adjust_selection_after_insert(:column_right, column, record)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Column inserted right of selected column")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a column first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Insert failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("move_selected_column_left", _params, socket) do
    with column when is_integer(column) <- socket.assigns.selected_column,
         true <- column > 0,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, record} <- ChordMatrices.move_column_left(selected_matrix.id, column),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> assign(:selected_column, column - 1)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Moved selected column left")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a column first")}

      false ->
        {:noreply, put_flash(socket, :error, "Selected column is already at the left edge")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Move failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("move_selected_column_right", _params, socket) do
    with column when is_integer(column) <- socket.assigns.selected_column,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         true <- column < selected_matrix.chord_matrix.number_columns - 1,
         {:ok, record} <- ChordMatrices.move_column_right(selected_matrix.id, column),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> assign(:selected_column, column + 1)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Moved selected column right")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a column first")}

      false ->
        {:noreply, put_flash(socket, :error, "Selected column is already at the right edge")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Move failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("remove_selected_column", _params, socket) do
    with column when is_integer(column) <- socket.assigns.selected_column,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         true <- selected_matrix.chord_matrix.number_columns > 1,
         deleted_count <- count_assignments_in_column(selected_matrix, column),
         {:ok, record} <- ChordMatrices.remove_column(selected_matrix.id, column),
         {:ok, _group} <-
           ChordMatrixFolders.remap_group_matrix_overrides_after_column_removed(
             socket.assigns.group.id,
             selected_matrix.id,
             column
           ) do
      message =
        if deleted_count > 0,
          do: "Removed selected column (#{deleted_count} assigned pad(s) deleted)",
          else: "Removed selected column"

      {:noreply,
       socket
       |> assign(:show_board_context_menu, false)
       |> refresh_group_page_data(record.id)
       |> adjust_selection_after_remove(:column, column, record)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, message)}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a column first")}

      false ->
        {:noreply, put_flash(socket, :error, "Matrix must keep at least one column")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Remove failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("add_missing_row", %{"row" => row}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, leader_rows, _leader_columns} <-
           leader_dimensions_for_selected_matrix(
             socket.assigns.group,
             socket.assigns.matrices,
             selected_matrix.id
           ),
         true <- parsed_row >= selected_matrix.chord_matrix.number_rows,
         true <- parsed_row < leader_rows,
         {:ok, record} <- append_rows_until_index(selected_matrix, parsed_row),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> refresh_group_page_data(record.id)
       |> assign(:selected_row, parsed_row)
       |> assign(:selected_column, nil)
       |> assign(:selected_pad, nil)
       |> assign(:show_board_context_menu, false)
       |> assign(:keyboard_source, "Row selected")
       |> clear_detail_mpe_data()
       |> put_flash(:info, "Missing row added")}
    else
      {:error, :leader_missing} ->
        {:noreply, put_flash(socket, :error, "Leader matrix is missing")}

      {:error, :leader_is_selected} ->
        {:noreply, put_flash(socket, :error, "Leader matrix has no missing rows")}

      false ->
        {:noreply, put_flash(socket, :error, "Row is not missing")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to add missing row: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("add_missing_column", %{"column" => column}, socket) do
    with {:ok, parsed_column} <- parse_non_negative_integer(column),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _leader_rows, leader_columns} <-
           leader_dimensions_for_selected_matrix(
             socket.assigns.group,
             socket.assigns.matrices,
             selected_matrix.id
           ),
         true <- parsed_column >= selected_matrix.chord_matrix.number_columns,
         true <- parsed_column < leader_columns,
         {:ok, record} <- append_columns_until_index(selected_matrix, parsed_column),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> refresh_group_page_data(record.id)
       |> assign(:selected_column, parsed_column)
       |> assign(:selected_row, nil)
       |> assign(:selected_pad, nil)
       |> assign(:show_board_context_menu, false)
       |> assign(:keyboard_source, "Column selected")
       |> clear_detail_mpe_data()
       |> put_flash(:info, "Missing column added")}
    else
      {:error, :leader_missing} ->
        {:noreply, put_flash(socket, :error, "Leader matrix is missing")}

      {:error, :leader_is_selected} ->
        {:noreply, put_flash(socket, :error, "Leader matrix has no missing columns")}

      false ->
        {:noreply, put_flash(socket, :error, "Column is not missing")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to add missing column: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_board_context_menu", %{"x" => x, "y" => y} = params, socket) do
    with {:ok, pos_x} <- parse_non_negative_integer(x),
         {:ok, pos_y} <- parse_non_negative_integer(y) do
      socket = maybe_select_scope_from_context_menu(socket, params)

      {:noreply,
       socket
       |> assign(:show_board_context_menu, selection_present?(socket))
       |> assign(:board_context_menu_x, pos_x)
       |> assign(:board_context_menu_y, pos_y)}
    else
      _ -> {:noreply, assign(socket, :show_board_context_menu, false)}
    end
  end

  @impl true
  def handle_event("close_board_context_menu", _params, socket) do
    {:noreply, assign(socket, :show_board_context_menu, false)}
  end

  @impl true
  def handle_event("assign_current_selection", _params, socket) do
    handle_event("open_selection_assign_modal_from_context", %{}, socket)
  end

  @impl true
  def handle_event("open_selection_assign_modal_from_context", _params, socket) do
    socket = assign(socket, :show_board_context_menu, false)

    with {:ok, socket} <- prepare_selection_assign_modal(socket) do
      {:noreply, socket}
    else
      {:error, message} -> {:noreply, put_flash(socket, :error, message)}
    end
  end

  @impl true
  def handle_event("close_selection_assign_modal", _params, socket) do
    {:noreply, assign(socket, :show_selection_assign_modal, false)}
  end

  @impl true
  def handle_event("selection_assign_change", %{"selection_assign" => params}, socket) do
    merged_params = merge_selection_assign_params(socket.assigns.selection_assign_form, params)
    progression_id = Map.get(merged_params, "progression_id", "")
    chord_index = Map.get(merged_params, "chord_index", "0")

    socket = assign(socket, :selection_assign_form, selection_assign_form(merged_params))

    cond do
      progression_id == "" ->
        {:noreply, socket}

      true ->
        case ensure_progression_loaded(socket, progression_id) do
          {:ok, socket_with_progression} ->
            {:noreply,
             assign(
               socket_with_progression,
               :selection_assign_form,
               selection_assign_form(%{
                 "progression_id" => progression_id,
                 "chord_index" => chord_index
               })
             )}

          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to load progression: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("submit_selection_assign", %{"selection_assign" => params}, socket) do
    merged_params = merge_selection_assign_params(socket.assigns.selection_assign_form, params)
    progression_id = Map.get(merged_params, "progression_id", "")

    with true <- progression_id != "",
         scope when not is_nil(scope) <- socket.assigns.selection_assign_scope,
         {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
         {:ok, selected_matrix} <- selected_matrix_record(socket) do
      case scope do
        {:pad, row, column} ->
          with {:ok, chord_index} <-
                 parse_non_negative_integer(Map.get(merged_params, "chord_index", "")),
               %ChordSpec{} = chord_spec <- Enum.at(progression.chords, chord_index),
               {:ok, _record} <-
                 ChordMatrices.assign_chord_to_pad(
                   selected_matrix.id,
                   row,
                   column,
                   chord_spec,
                   %{
                     source_progression_id: progression_id,
                     source_progression_name: progression.name,
                     source_chord_index: chord_index
                   }
                 ),
               {:ok, _group} <-
                 ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
            {:noreply,
             socket
             |> refresh_group_page_data(selected_matrix.id)
             |> assign(:show_selection_assign_modal, false)
             |> assign_keyboard_from_selected_pad()
             |> maybe_refresh_detail_mpe_data()
             |> put_flash(:info, "Assigned chord to selected pad")}
          else
            nil ->
              {:noreply, put_flash(socket, :error, "Invalid chord selection")}

            {:error, reason} ->
              {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
          end

        {:row, _row} ->
          assign_progression_to_selection(
            assign(socket, :show_selection_assign_modal, false),
            progression_id,
            false
          )

        {:column, _column} ->
          assign_progression_to_selection(
            assign(socket, :show_selection_assign_modal, false),
            progression_id,
            false
          )
      end
    else
      false ->
        {:noreply, put_flash(socket, :error, "Select a progression first")}

      nil ->
        {:noreply, put_flash(socket, :error, "Select a pad, row, or column first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("clear_current_selection", _params, socket) do
    handle_event("clear_selection_assignments", %{}, socket)
  end

  @impl true
  def handle_event("clear_selection_assignments", _params, socket) do
    socket = assign(socket, :show_board_context_menu, false)

    case current_selection_scope(socket.assigns) do
      {:pad, row, column} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _record} <- ChordMatrices.clear_pad_assignment(selected_matrix.id, row, column),
             {:ok, _group} <-
               ChordMatrixFolders.drop_group_matrix_pad_override(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 row,
                 column
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign_keyboard_from_selected_pad()
           |> maybe_refresh_detail_mpe_data()
           |> put_flash(:info, "Pad assignment cleared")}
        else
          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to clear assignment: #{inspect(reason)}")}
        end

      {:row, row_index} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _record} <- ChordMatrices.clear_row_assignments(selected_matrix.id, row_index),
             {:ok, _group} <-
               ChordMatrixFolders.drop_group_matrix_row_overrides(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 row_index
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> put_flash(:info, "Row #{row_index + 1} assignments cleared")}
        else
          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to clear row assignments: #{inspect(reason)}")}
        end

      {:column, column_index} ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {:ok, _record} <-
               ChordMatrices.clear_column_assignments(selected_matrix.id, column_index),
             {:ok, _group} <-
               ChordMatrixFolders.drop_group_matrix_column_overrides(
                 socket.assigns.group.id,
                 selected_matrix.id,
                 column_index
               ) do
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> put_flash(:info, "Column #{column_index + 1} assignments cleared")}
        else
          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to clear column assignments: #{inspect(reason)}")}
        end

      nil ->
        {:noreply, put_flash(socket, :error, "Select a pad, row, or column first")}
    end
  end

  @impl true
  def handle_event("play_current_selection", _params, socket) do
    socket = assign(socket, :show_board_context_menu, false)

    if is_tuple(socket.assigns.selected_pad) do
      handle_event("play_selected_pad", %{}, socket)
    else
      {:noreply, put_flash(socket, :error, "Select a pad to play")}
    end
  end

  @impl true
  def handle_event("toggle_progression", %{"id" => id}, socket) do
    if MapSet.member?(socket.assigns.expanded_progression_ids, id) do
      {:noreply,
       assign(
         socket,
         :expanded_progression_ids,
         MapSet.delete(socket.assigns.expanded_progression_ids, id)
       )}
    else
      case ensure_progression_loaded(socket, id) do
        {:ok, socket_with_progression} ->
          {:noreply,
           assign(
             socket_with_progression,
             :expanded_progression_ids,
             MapSet.put(socket.assigns.expanded_progression_ids, id)
           )}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Failed to load progression: #{inspect(reason)}")}
      end
    end
  end

  @impl true
  def handle_event(
        "assign_progression_to_selection",
        %{"progression_id" => progression_id},
        socket
      ) do
    assign_progression_to_selection(socket, progression_id, false)
  end

  @impl true
  def handle_event("cancel_bulk_assign_truncate", _params, socket) do
    {:noreply, assign(socket, :bulk_assign_confirm, nil)}
  end

  @impl true
  def handle_event("confirm_bulk_assign_truncate", _params, socket) do
    case socket.assigns.bulk_assign_confirm do
      %{progression_id: progression_id} ->
        assign_progression_to_selection(socket, progression_id, true)

      _ ->
        {:noreply, put_flash(socket, :error, "Nothing to confirm")}
    end
  end

  @impl true
  def handle_event(
        "assign_pad_chord",
        %{"progression_id" => progression_id, "chord_index" => chord_index},
        socket
      ) do
    with {row, column} when is_integer(row) and is_integer(column) <- socket.assigns.selected_pad,
         {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
         {:ok, parsed_index} <- parse_non_negative_integer(chord_index),
         %ChordSpec{} = chord_spec <- Enum.at(progression.chords, parsed_index),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _record} <-
           ChordMatrices.assign_chord_to_pad(selected_matrix.id, row, column, chord_spec, %{
             source_progression_id: progression_id,
             source_progression_name: progression.name,
             source_chord_index: parsed_index
           }),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign_keyboard_from_selected_pad()
       |> maybe_refresh_detail_mpe_data()
       |> put_flash(:info, "Assigned chord to pad")}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid chord assignment")}
    end
  end

  @impl true
  def handle_event(
        "play_progression_chord",
        %{"progression_id" => progression_id, "chord_index" => chord_index} = params,
        socket
      ) do
    with {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
         {:ok, parsed_index} <- parse_non_negative_integer(chord_index),
         %ChordSpec{} = chord_spec <- Enum.at(progression.chords, parsed_index),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, performance} <-
           group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
      socket =
        maybe_select_assign_chord_from_preview(socket, params, progression_id, parsed_index)

      case ChordMatrixPadPlayer.play_performance(performance) do
        :ok ->
          {:noreply,
           socket
           |> maybe_refresh_detail_mpe_data()
           |> put_flash(:info, "Previewing #{ChordSpec.symbol_label(chord_spec)}")}

        {:error, :disconnected} ->
          {:noreply, put_flash(socket, :error, "MIDI is disconnected")}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Preview failed: #{inspect(reason)}")}
      end
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid chord selection")}
    end
  end

  @impl true
  def handle_event("clear_selected_pad", _params, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket),
         {row, col} <- socket.assigns.selected_pad,
         {:ok, _record} <- ChordMatrices.clear_pad_assignment(selected_matrix.id, row, col),
         {:ok, _group} <-
           ChordMatrixFolders.drop_group_matrix_pad_override(
             socket.assigns.group.id,
             selected_matrix.id,
             row,
             col
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign_keyboard_from_selected_pad()
       |> maybe_refresh_detail_mpe_data()
       |> put_flash(:info, "Pad cleared")}
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to clear pad: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("play_selected_pad", _params, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket),
         {row, col} <- socket.assigns.selected_pad,
         %{chord_spec: %ChordSpec{} = chord_spec} <-
           ChordMatrix.assignment_at(selected_matrix.chord_matrix, row, col),
         {:ok, performance} <-
           group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
      case ChordMatrixPadPlayer.play_performance(performance) do
        :ok ->
          {:noreply,
           socket
           |> assign_detail_mpe_data(performance)
           |> put_flash(:info, "Playing selected pad")}

        {:error, :disconnected} ->
          {:noreply, put_flash(socket, :error, "MIDI is disconnected")}
      end
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Selected pad is empty")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Cannot play pad: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Selected pad is empty")}
    end
  end

  @impl true
  def handle_event("activate_group_preset", %{"preset_id" => preset_id}, socket) do
    case ChordMatrixFolders.activate_group_preset(socket.assigns.group.id, preset_id) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(socket.assigns.selected_matrix_id)
         |> put_flash(:info, "Preset activated")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to activate preset: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("add_group_preset", %{"preset" => params}, socket) do
    default_total_mbeats = selected_group_preset_pad_total_mbeats(socket)
    default_sound_mbeats = selected_group_preset_pad_sound_mbeats(socket)

    with {:ok, attrs} <- preset_attrs_from_params(params),
         {:ok, _group} <- ChordMatrixFolders.add_group_preset(socket.assigns.group.id, attrs) do
      reset_machine_settings =
        normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})

      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id)
       |> assign(
         :new_preset_form,
         new_preset_form(
           "",
           selected_group_preset_pad_sound_mbeats(socket),
           selected_group_preset_pad_total_mbeats(socket),
           SampleBlueprint.default_blueprint_id()
         )
       )
       |> assign(:new_preset_machine_settings, reset_machine_settings)
       |> assign(:new_preset_machine_schema, machine_settings_schema(reset_machine_settings))
       |> put_flash(:info, "Preset added")}
    else
      {:error, reason} ->
        machine_settings =
          normalize_machine_settings(
            params["blueprint_id"] || SampleBlueprint.default_blueprint_id(),
            Map.get(params, "additional", %{})
          )

        {:noreply,
         socket
         |> assign(
           :new_preset_form,
           new_preset_form(
             params["name"] || "",
             parse_int_or_default(params["pad_sound_mbeats"], default_sound_mbeats),
             parse_int_or_default(params["pad_total_duration_mbeats"], default_total_mbeats),
             machine_settings["blueprint_id"]
           )
         )
         |> assign(:new_preset_machine_settings, machine_settings)
         |> assign(:new_preset_machine_schema, machine_settings_schema(machine_settings))
         |> put_flash(:error, "Failed to add preset: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("set_new_group_preset_machine_settings", %{"preset" => params}, socket) do
    machine_settings =
      normalize_machine_settings(
        params["blueprint_id"] || socket.assigns.new_preset_machine_settings["blueprint_id"],
        Map.get(params, "additional", %{})
      )

    {:noreply,
     socket
     |> assign(
       :new_preset_form,
       new_preset_form(
         params["name"] || "",
         parse_int_or_default(
           params["pad_sound_mbeats"],
           selected_group_preset_pad_sound_mbeats(socket)
         ),
         parse_int_or_default(
           params["pad_total_duration_mbeats"],
           selected_group_preset_pad_total_mbeats(socket)
         ),
         machine_settings["blueprint_id"]
       )
     )
     |> assign(:new_preset_machine_settings, machine_settings)
     |> assign(:new_preset_machine_schema, machine_settings_schema(machine_settings))}
  end

  @impl true
  def handle_event("delete_group_preset", %{"preset_id" => preset_id}, socket) do
    case ChordMatrixFolders.delete_group_preset(socket.assigns.group.id, preset_id) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(socket.assigns.selected_matrix_id)
         |> close_preset_pad_context_menu()
         |> put_flash(:info, "Preset deleted")}

      {:error, :preset_locked_by_sample} ->
        {:noreply,
         put_flash(socket, :error, "Preset is locked because at least one sample exists")}

      {:error, :minimum_presets} ->
        {:noreply, put_flash(socket, :error, "At least one preset must remain")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete preset: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_add_group_preset_modal", _params, socket) do
    machine_settings = normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})
    suggested_name = generated_preset_name()

    {:noreply,
     socket
     |> assign(:show_edit_preset_modal, true)
     |> assign(:editing_preset_id, nil)
     |> assign(
       :edit_preset_form,
       edit_preset_form(
         suggested_name,
         selected_group_preset_pad_sound_mbeats(socket),
         selected_group_preset_pad_total_mbeats(socket),
         SampleBlueprint.default_blueprint_id()
       )
     )
     |> assign(:edit_preset_machine_settings, machine_settings)
     |> assign(:edit_preset_machine_schema, machine_settings_schema(machine_settings))}
  end

  @impl true
  def handle_event("open_edit_group_preset_modal", %{"preset_id" => preset_id}, socket) do
    case Enum.find(socket.assigns.group.presets, &(&1.id == preset_id)) do
      nil ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Preset not found")}

      preset ->
        machine_settings =
          normalize_machine_settings(
            preset.machine.blueprint_id,
            Map.get(preset.machine, :additional_params, %{})
          )

        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> assign(:show_edit_preset_modal, true)
         |> assign(:editing_preset_id, preset.id)
         |> assign(
           :edit_preset_form,
           edit_preset_form(
             preset.name,
             preset.pad_sound_mbeats,
             preset.pad_total_duration_mbeats || selected_group_preset_pad_total_mbeats(socket),
             machine_settings["blueprint_id"]
           )
         )
         |> assign(:edit_preset_machine_settings, machine_settings)
         |> assign(:edit_preset_machine_schema, machine_settings_schema(machine_settings))}
    end
  end

  @impl true
  def handle_event("close_edit_group_preset_modal", _params, socket) do
    reset_machine_settings =
      normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})

    {:noreply,
     socket
     |> assign(:show_edit_preset_modal, false)
     |> assign(:editing_preset_id, nil)
     |> assign(
       :edit_preset_form,
       edit_preset_form(
         "",
         selected_group_preset_pad_sound_mbeats(socket),
         selected_group_preset_pad_total_mbeats(socket),
         SampleBlueprint.default_blueprint_id()
       )
     )
     |> assign(:edit_preset_machine_settings, reset_machine_settings)
     |> assign(:edit_preset_machine_schema, machine_settings_schema(reset_machine_settings))}
  end

  @impl true
  def handle_event("set_edit_group_preset_machine_settings", %{"preset_edit" => params}, socket) do
    blueprint_id =
      if is_binary(socket.assigns.editing_preset_id) do
        socket.assigns.edit_preset_machine_settings["blueprint_id"]
      else
        params["blueprint_id"] || socket.assigns.edit_preset_machine_settings["blueprint_id"]
      end

    machine_settings =
      normalize_machine_settings(blueprint_id, Map.get(params, "additional", %{}))

    {:noreply,
     socket
     |> assign(
       :edit_preset_form,
       edit_preset_form(
         params["name"] || "",
         parse_int_or_default(
           params["pad_sound_mbeats"],
           selected_group_preset_pad_sound_mbeats(socket)
         ),
         parse_int_or_default(
           params["pad_total_duration_mbeats"],
           selected_group_preset_pad_total_mbeats(socket)
         ),
         blueprint_id
       )
     )
     |> assign(:edit_preset_machine_settings, machine_settings)
     |> assign(:edit_preset_machine_schema, machine_settings_schema(machine_settings))}
  end

  @impl true
  def handle_event("save_edit_group_preset_modal", %{"preset_edit" => params}, socket) do
    case socket.assigns.editing_preset_id do
      preset_id when is_binary(preset_id) ->
        locked_blueprint_id = socket.assigns.edit_preset_machine_settings["blueprint_id"]
        existing_preset = Enum.find(socket.assigns.group.presets, &(&1.id == preset_id))
        preset_color = if(existing_preset, do: Map.get(existing_preset, :color), else: nil)

        with {:ok, attrs} <-
               preset_update_attrs_from_params(params, locked_blueprint_id, preset_color),
             {:ok, _group} <-
               ChordMatrixFolders.update_group_preset(socket.assigns.group.id, preset_id, attrs) do
          reset_machine_settings =
            normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})

          {:noreply,
           socket
           |> refresh_group_page_data(socket.assigns.selected_matrix_id)
           |> assign(:show_edit_preset_modal, false)
           |> assign(:editing_preset_id, nil)
           |> assign(
             :edit_preset_form,
             edit_preset_form(
               "",
               selected_group_preset_pad_sound_mbeats(socket),
               selected_group_preset_pad_total_mbeats(socket),
               SampleBlueprint.default_blueprint_id()
             )
           )
           |> assign(:edit_preset_machine_settings, reset_machine_settings)
           |> assign(:edit_preset_machine_schema, machine_settings_schema(reset_machine_settings))
           |> put_flash(:info, "Preset updated")}
        else
          {:error, :preset_locked_by_sample} ->
            machine_settings =
              normalize_machine_settings(locked_blueprint_id, Map.get(params, "additional", %{}))

            {:noreply,
             socket
             |> assign(
               :edit_preset_form,
               edit_preset_form(
                 params["name"] || "",
                 parse_int_or_default(
                   params["pad_sound_mbeats"],
                   selected_group_preset_pad_sound_mbeats(socket)
                 ),
                 parse_int_or_default(
                   params["pad_total_duration_mbeats"],
                   selected_group_preset_pad_total_mbeats(socket)
                 ),
                 machine_settings["blueprint_id"]
               )
             )
             |> assign(:edit_preset_machine_settings, machine_settings)
             |> assign(:edit_preset_machine_schema, machine_settings_schema(machine_settings))
             |> put_flash(:error, "Preset is locked because at least one sample exists")}

          {:error, reason} ->
            machine_settings =
              normalize_machine_settings(locked_blueprint_id, Map.get(params, "additional", %{}))

            {:noreply,
             socket
             |> assign(
               :edit_preset_form,
               edit_preset_form(
                 params["name"] || "",
                 parse_int_or_default(
                   params["pad_sound_mbeats"],
                   selected_group_preset_pad_sound_mbeats(socket)
                 ),
                 parse_int_or_default(
                   params["pad_total_duration_mbeats"],
                   selected_group_preset_pad_total_mbeats(socket)
                 ),
                 machine_settings["blueprint_id"]
               )
             )
             |> assign(:edit_preset_machine_settings, machine_settings)
             |> assign(:edit_preset_machine_schema, machine_settings_schema(machine_settings))
             |> put_flash(:error, "Failed to update preset: #{inspect(reason)}")}
        end

      _ ->
        default_total_mbeats = selected_group_preset_pad_total_mbeats(socket)
        default_sound_mbeats = selected_group_preset_pad_sound_mbeats(socket)

        with {:ok, attrs} <- preset_attrs_from_params(params),
             {:ok, _group} <- ChordMatrixFolders.add_group_preset(socket.assigns.group.id, attrs) do
          reset_machine_settings =
            normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})

          {:noreply,
           socket
           |> refresh_group_page_data(socket.assigns.selected_matrix_id)
           |> assign(:show_edit_preset_modal, false)
           |> assign(:editing_preset_id, nil)
           |> assign(
             :edit_preset_form,
             edit_preset_form(
               "",
               selected_group_preset_pad_sound_mbeats(socket),
               selected_group_preset_pad_total_mbeats(socket),
               SampleBlueprint.default_blueprint_id()
             )
           )
           |> assign(:edit_preset_machine_settings, reset_machine_settings)
           |> assign(:edit_preset_machine_schema, machine_settings_schema(reset_machine_settings))
           |> put_flash(:info, "Preset added")}
        else
          {:error, reason} ->
            machine_settings =
              normalize_machine_settings(
                params["blueprint_id"] || SampleBlueprint.default_blueprint_id(),
                Map.get(params, "additional", %{})
              )

            {:noreply,
             socket
             |> assign(
               :edit_preset_form,
               edit_preset_form(
                 params["name"] || "",
                 parse_int_or_default(params["pad_sound_mbeats"], default_sound_mbeats),
                 parse_int_or_default(params["pad_total_duration_mbeats"], default_total_mbeats),
                 machine_settings["blueprint_id"]
               )
             )
             |> assign(:edit_preset_machine_settings, machine_settings)
             |> assign(:edit_preset_machine_schema, machine_settings_schema(machine_settings))
             |> put_flash(:error, "Failed to add preset: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event(
        "create_sample_cell",
        %{"matrix_id" => matrix_id, "preset_id" => preset_id},
        socket
      ) do
    case ChordMatrixFolders.export_group_matrix_preset_sample(
           socket.assigns.group.id,
           matrix_id,
           preset_id,
           %{}
         ) do
      {:ok, result} ->
        {:noreply,
         socket
         |> refresh_group_page_data(socket.assigns.selected_matrix_id)
         |> put_flash(:info, "Sample created: #{Path.basename(result.file)}")}

      {:error, :sample_exists} ->
        {:noreply, put_flash(socket, :error, "Sample already exists for this cell")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create sample: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "delete_sample_cell",
        %{"matrix_id" => matrix_id, "preset_id" => preset_id},
        socket
      ) do
    samples = SampleDb.list_samples_for_chord_matrix_preset(matrix_id, preset_id)

    case delete_samples(samples) do
      :ok ->
        {:noreply,
         socket
         |> refresh_group_page_data(socket.assigns.selected_matrix_id)
         |> put_flash(:info, "Deleted #{length(samples)} sample(s)")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete sample(s): #{inspect(reason)}")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} midi_status={@midi_status} nav_active={:chord_matrix}>
      <section class="mx-auto w-full max-w-7xl space-y-4">
        <div :if={@group} class="flex">
          <.link
            navigate={~p"/chord-matrix"}
            class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
          >
            Back
          </.link>
        </div>

        <div class="flex flex-wrap items-start justify-between gap-3">
          <div class="space-y-1">
            <h1 class="font-mono text-2xl text-zinc-100">
              {if @group, do: @group.name, else: "Chord Matrix Group"}
            </h1>
            <p class="font-mono text-xs text-zinc-400">
              {if @group, do: group_description_text(@group), else: ""}
            </p>
            <div :if={@group} class="flex flex-wrap items-center gap-2 pt-1">
              <span
                id="group-validity-badge"
                class={[
                  "rounded-sm border px-2 py-1 font-mono text-[10px]",
                  group_validity_badge_class(@group)
                ]}
              >
                {group_validity_label(@group)}
              </span>

              <span class="rounded-sm border border-zinc-700/80 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-300">
                {length(@matrices)} matrices
              </span>
            </div>
          </div>

          <div :if={@group} class="shrink-0">
            <div class="flex items-center gap-2">
              <.white_action_button
                id="open-sample-presets-modal"
                phx-click="open_sample_presets_modal"
              >
                Sample Presets
              </.white_action_button>

              <.white_action_button
                :if={@matrices != []}
                id="open-matrix-settings-modal"
                phx-click="open_matrix_settings_modal"
              >
                Edit Settings
              </.white_action_button>
            </div>
          </div>
        </div>

        <div :if={@group} class="space-y-4">
          <div
            :if={@matrices != []}
            class="space-y-2"
          >
            <div class="flex items-center justify-between gap-2">
              <div class="min-w-0 flex-1 overflow-x-auto">
                <div class="flex min-w-max items-center gap-2 whitespace-nowrap">
                  <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                    {selected_matrix(@matrices, @selected_matrix_id).chord_matrix.bpm} BPM
                  </span>
                  <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                    Frame {selected_matrix(@matrices, @selected_matrix_id).chord_matrix.frame_mbeats} mbeats
                  </span>
                  <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                    Default Pad Sound {group_preset_default_pad_sound_mbeats(@group)} mbeats
                  </span>
                  <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                    Default Pad Total {group_preset_default_pad_total_mbeats(@group)} mbeats
                  </span>
                  <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                    TS {elem(
                      selected_matrix(@matrices, @selected_matrix_id).chord_matrix.time_signature,
                      0
                    )}/{elem(
                      selected_matrix(@matrices, @selected_matrix_id).chord_matrix.time_signature,
                      1
                    )}
                  </span>
                </div>
              </div>

            </div>
          </div>

          <div
            :if={@matrices != []}
            class="space-y-4"
          >
            <div class="flex flex-col gap-6 xl:flex-row">
              <div class="space-y-2 xl:basis-[62%] xl:max-w-[62%] xl:flex-none">
                <div class="space-y-5">
                  <div class="space-y-2">
                    <div class="flex items-center gap-2">
                      <.heading3>
                        Performance Presets
                      </.heading3>

                      <.small_white_table_button
                        id="open-group-presets-table-modal"
                        phx-click="open_group_presets_table_modal"
                        title="Open Group Presets Table"
                      />
                    </div>

                    <div class="space-y-2">
                      <div
                        id="group-preset-pad-context-layer"
                        phx-hook="PresetPadContextMenu"
                        class="flex flex-wrap gap-2"
                      >
                        <button
                          :for={preset <- @group.presets}
                          id={"group-preset-pad-#{preset.id}"}
                          type="button"
                          phx-click="activate_group_preset"
                          phx-value-preset_id={preset.id}
                          data-preset-pad-id={preset.id}
                          class={[
                            "relative h-24 w-24 overflow-hidden rounded-sm border px-2 py-2 text-left transition-all duration-150",
                            preset_pad_color_classes(preset),
                            if(@group.active_preset_id == preset.id,
                              do: "ring-2 ring-emerald-300/80",
                              else: "hover:-translate-y-0.5"
                            )
                          ]}
                          style={preset_pad_color_style(preset)}
                        >
                          <span
                            :if={@group.active_preset_id == preset.id}
                            class="absolute right-1 top-1 inline-block h-2.5 w-2.5 rounded-full border border-emerald-100/70 bg-emerald-300"
                          ></span>

                          <.pad_label>
                            {preset.name}
                          </.pad_label>
                        </button>

                        <button
                          id="group-open-add-preset-modal"
                          type="button"
                          phx-click="open_add_group_preset_modal"
                          class="h-24 w-24 rounded-sm border border-dashed border-emerald-500/70 bg-zinc-900/65 px-2 py-2 text-center font-mono text-[10px] uppercase tracking-wide text-emerald-100 transition-all duration-150 hover:-translate-y-0.5 hover:border-emerald-300 hover:text-emerald-50"
                        >
                          <span class="flex h-full w-full flex-col items-center justify-center gap-1.5 leading-tight">
                            <span class="text-base leading-none">+</span>
                            <span>New Preset</span>
                          </span>
                        </button>
                      </div>
                    </div>
                  </div>

                  <div class="space-y-3">
                    <div class="flex items-center gap-2">
                      <.heading3>
                        Chord Matrices
                      </.heading3>

                      <.small_white_table_button
                        id="open-group-matrices-table-modal"
                        phx-click="open_group_matrices_table_modal"
                        title="Open Chord Matrices Table"
                      />
                    </div>

                    <div
                      id="group-matrix-pad-context-layer"
                      phx-hook="MatrixPadContextMenu"
                      class="flex flex-wrap gap-2"
                    >
                      <div class="contents">
                        <button
                          :for={matrix <- @matrices}
                          id={"group-matrix-tab-#{matrix.id}"}
                          type="button"
                          phx-click="select_matrix_quick"
                          phx-value-matrix_id={matrix.id}
                          data-matrix-pad-id={matrix.id}
                          class={[
                            "relative h-24 w-24 overflow-hidden rounded-sm border px-2 py-2 text-left transition-all duration-150",
                            if(@selected_matrix_id == matrix.id,
                              do: "border-cyan-200 bg-cyan-950/55 text-cyan-100 ring-2 ring-cyan-300/70",
                              else:
                                "border-zinc-700/80 bg-zinc-900/65 text-zinc-300 hover:-translate-y-0.5 hover:border-cyan-500/70 hover:text-cyan-200"
                            )
                          ]}
                        >
                          <span class={[
                            "absolute right-1 top-1 inline-block h-2 w-2 rounded-full",
                            matrix_validity_indicator_class(@group, matrix.id)
                          ]}></span>

                          <.pad_label>
                            {matrix.name}
                          </.pad_label>
                        </button>

                        <button
                          id="group-matrix-tab-new"
                          type="button"
                          phx-click="create_group_matrix"
                          class="h-24 w-24 rounded-sm border border-dashed border-cyan-500/70 bg-zinc-900/65 px-2 py-2 text-center font-mono text-[11px] uppercase tracking-wide text-cyan-100 transition-all duration-150 hover:-translate-y-0.5 hover:border-cyan-300 hover:text-cyan-50"
                        >
                          <span class="flex h-full w-full flex-col items-center justify-center gap-1.5 leading-tight">
                            <span class="text-base leading-none">+</span>
                            <span>New Matrix</span>
                          </span>
                        </button>
                      </div>
                    </div>
                  </div>
                </div>

                <.heading3 id="active-matrix-title">
                  {selected_matrix(@matrices, @selected_matrix_id).name}
                </.heading3>

                <div
                  id="matrix-board-context-layer"
                  phx-hook="BoardContextMenu"
                  data-has-selection={
                    to_string(selection_present?(@selected_pad, @selected_row, @selected_column))
                  }
                  class="space-y-3"
                >
                  <div class="overflow-x-auto">
                    <% matrix_record = selected_matrix(@matrices, @selected_matrix_id) %>
                    <% board = board_dimension_model(@matrices, @selected_matrix_id, @group) %>
                    <div
                      id="group-chord-matrix-board"
                      class="inline-grid gap-1"
                      style={"grid-template-columns: repeat(#{board.display_columns + 1}, minmax(0, 6rem));"}
                    >
                      <div class="aspect-square w-full rounded-sm border border-zinc-800/60 bg-zinc-950/30"></div>

                    <%= for col <- board.column_indices do %>
                      <%= if col < board.actual_columns do %>
                        <% column_scope_accepted =
                          scope_override_active?(@group, @selected_matrix_id, :column, col) %>
                        <% column_scope_extra =
                          scope_is_extra_dimension?(
                            :column,
                            col,
                            @matrices,
                            @selected_matrix_id,
                            @group
                          ) %>
                        <button
                          id={"group-column-header-#{col}"}
                          type="button"
                          phx-click="select_column"
                          phx-value-column={col}
                          data-column-index={col}
                          class={
                            column_header_classes(
                              @selected_column == col,
                              column_scope_accepted
                            )
                          }
                        >
                          <span>C{col + 1}</span>
                          <span
                            :if={column_scope_extra and not column_scope_accepted}
                            id={"group-column-extra-badge-#{col}"}
                            class="pointer-events-none absolute bottom-0.5 left-0.5 rounded-[3px] border border-rose-500/80 bg-rose-900/35 px-1 text-[8px] font-semibold leading-none text-rose-200"
                          >
                            EXTRA
                          </span>
                          <span
                            :if={column_scope_accepted}
                            id={"group-column-accepted-badge-#{col}"}
                            class="pointer-events-none absolute right-0.5 top-0.5 rounded-[3px] border border-amber-500/80 bg-amber-900/35 px-1 text-[8px] font-semibold leading-none text-amber-200"
                          >
                            OK
                          </span>
                        </button>
                      <% else %>
                        <div
                          id={"group-column-header-ghost-#{col}"}
                          class={[
                            "flex aspect-square w-full items-center justify-center gap-1 rounded-sm border px-1 font-mono text-[10px]",
                            if(
                              missing_scope_override_active?(
                                @group,
                                @selected_matrix_id,
                                :column,
                                col
                              ),
                              do: "border-amber-500/80 bg-amber-900/30 text-amber-100",
                              else: "border-rose-700/80 bg-rose-950/25 text-rose-200"
                            )
                          ]}
                        >
                          <span class="opacity-80">C{col + 1}</span>
                          <span
                            id={"group-column-missing-badge-#{col}"}
                            class="pointer-events-none rounded-[3px] border border-rose-500/80 bg-rose-900/35 px-1 text-[8px] font-semibold leading-none text-rose-200"
                          >
                            MISSING
                          </span>
                          <button
                            id={"group-add-missing-column-#{col}"}
                            type="button"
                            phx-click="add_missing_column"
                            phx-value-column={col}
                            class="rounded-sm border border-emerald-500/80 bg-emerald-900/35 p-0.5 text-emerald-200 transition-colors duration-150 hover:border-emerald-300"
                            title="Add missing column"
                          >
                            <.icon name="hero-check" class="size-3" />
                          </button>
                          <button
                            :if={
                              not missing_scope_override_active?(
                                @group,
                                @selected_matrix_id,
                                :column,
                                col
                              )
                            }
                            id={"group-accept-missing-column-#{col}"}
                            type="button"
                            phx-click="accept_missing_column_override"
                            phx-value-column={col}
                            class="rounded-sm border border-amber-500/80 bg-amber-900/35 p-0.5 text-amber-200 transition-colors duration-150 hover:border-amber-300"
                            title="Accept missing column"
                          >
                            <.icon name="hero-shield-check" class="size-3" />
                          </button>
                          <button
                            :if={
                              missing_scope_override_active?(
                                @group,
                                @selected_matrix_id,
                                :column,
                                col
                              )
                            }
                            id={"group-remove-missing-column-acceptance-#{col}"}
                            type="button"
                            phx-click="remove_missing_column_override"
                            phx-value-column={col}
                            class="rounded-sm border border-amber-500/80 bg-amber-950/25 p-0.5 text-amber-200 transition-colors duration-150 hover:border-amber-300"
                            title="Remove missing column acceptance"
                          >
                            <.icon name="hero-x-mark" class="size-3" />
                          </button>
                        </div>
                      <% end %>
                    <% end %>

                    <%= for row <- board.row_indices do %>
                      <div class="contents">
                        <%= if row < board.actual_rows do %>
                          <% row_scope_accepted =
                            scope_override_active?(@group, @selected_matrix_id, :row, row) %>
                          <% row_scope_extra =
                            scope_is_extra_dimension?(
                              :row,
                              row,
                              @matrices,
                              @selected_matrix_id,
                              @group
                            ) %>
                          <button
                            id={"group-row-header-#{row}"}
                            type="button"
                            phx-click="select_row"
                            phx-value-row={row}
                            data-row-index={row}
                            class={
                              row_header_classes(
                                @selected_row == row,
                                row_scope_accepted
                              )
                            }
                          >
                            <span>R{row + 1}</span>
                            <span
                              :if={row_scope_extra and not row_scope_accepted}
                              id={"group-row-extra-badge-#{row}"}
                              class="pointer-events-none absolute bottom-0.5 left-0.5 rounded-[3px] border border-rose-500/80 bg-rose-900/35 px-1 text-[8px] font-semibold leading-none text-rose-200"
                            >
                              EXTRA
                            </span>
                            <span
                              :if={row_scope_accepted}
                              id={"group-row-accepted-badge-#{row}"}
                              class="pointer-events-none absolute right-0.5 top-0.5 rounded-[3px] border border-amber-500/80 bg-amber-900/35 px-1 text-[8px] font-semibold leading-none text-amber-200"
                            >
                              OK
                            </span>
                          </button>
                        <% else %>
                          <div
                            id={"group-row-header-ghost-#{row}"}
                            class={[
                              "flex h-full w-full items-center justify-center gap-1 rounded-sm border px-1 font-mono text-[10px]",
                              if(
                                missing_scope_override_active?(
                                  @group,
                                  @selected_matrix_id,
                                  :row,
                                  row
                                ),
                                do: "border-amber-500/80 bg-amber-900/30 text-amber-100",
                                else: "border-rose-700/80 bg-rose-950/25 text-rose-200"
                              )
                            ]}
                          >
                            <span class="opacity-80">R{row + 1}</span>
                            <span
                              id={"group-row-missing-badge-#{row}"}
                              class="pointer-events-none rounded-[3px] border border-rose-500/80 bg-rose-900/35 px-1 text-[8px] font-semibold leading-none text-rose-200"
                            >
                              MISSING
                            </span>
                            <button
                              id={"group-add-missing-row-#{row}"}
                              type="button"
                              phx-click="add_missing_row"
                              phx-value-row={row}
                              class="rounded-sm border border-emerald-500/80 bg-emerald-900/35 p-0.5 text-emerald-200 transition-colors duration-150 hover:border-emerald-300"
                              title="Add missing row"
                            >
                              <.icon name="hero-check" class="size-3" />
                            </button>
                            <button
                              :if={
                                not missing_scope_override_active?(
                                  @group,
                                  @selected_matrix_id,
                                  :row,
                                  row
                                )
                              }
                              id={"group-accept-missing-row-#{row}"}
                              type="button"
                              phx-click="accept_missing_row_override"
                              phx-value-row={row}
                              class="rounded-sm border border-amber-500/80 bg-amber-900/35 p-0.5 text-amber-200 transition-colors duration-150 hover:border-amber-300"
                              title="Accept missing row"
                            >
                              <.icon name="hero-shield-check" class="size-3" />
                            </button>
                            <button
                              :if={
                                missing_scope_override_active?(
                                  @group,
                                  @selected_matrix_id,
                                  :row,
                                  row
                                )
                              }
                              id={"group-remove-missing-row-acceptance-#{row}"}
                              type="button"
                              phx-click="remove_missing_row_override"
                              phx-value-row={row}
                              class="rounded-sm border border-amber-500/80 bg-amber-950/25 p-0.5 text-amber-200 transition-colors duration-150 hover:border-amber-300"
                              title="Remove missing row acceptance"
                            >
                              <.icon name="hero-x-mark" class="size-3" />
                            </button>
                          </div>
                        <% end %>

                        <%= for col <- board.column_indices do %>
                          <%= if row < board.actual_rows and col < board.actual_columns do %>
                            <button
                              id={"group-pad-#{row}-#{col}"}
                              type="button"
                              phx-click="select_pad"
                              phx-value-row={row}
                              phx-value-col={col}
                              data-pad-row={row}
                              data-pad-col={col}
                              class={
                                pad_cell_classes(
                                  @selected_pad == {row, col},
                                  pad_assignment(matrix_record, row, col) != nil
                                )
                              }
                            >
                              <%= if @selected_pad != {row, col} do %>
                                <span
                                  :if={@selected_row == row and @selected_column == col}
                                  class="pointer-events-none absolute inset-0 rounded-[inherit] bg-[var(--cm-pad-intersection-cue)] cm-pad-intersection-pulse"
                                ></span>
                                <span
                                  :if={@selected_row == row and @selected_column != col}
                                  class="pointer-events-none absolute inset-0 rounded-[inherit] bg-[var(--cm-pad-row-cue)]"
                                ></span>
                                <span
                                  :if={@selected_column == col and @selected_row != row}
                                  class="pointer-events-none absolute inset-0 rounded-[inherit] bg-[var(--cm-pad-column-cue)]"
                                ></span>
                              <% end %>

                              <%= case pad_assignment(matrix_record, row, col) do %>
                                <% nil -> %>
                                  <span class="relative z-10 flex h-full w-full items-center justify-center font-mono text-[10px] text-zinc-500">
                                    {row},{col}
                                  </span>
                                <% assignment -> %>
                                  <span class="relative z-10 flex h-full w-full items-center justify-center">
                                    <span class="w-full truncate text-center font-mono text-base font-semibold leading-none tracking-tight text-inherit">
                                      {ChordSpec.symbol_label(assignment.chord_spec)}
                                    </span>
                                  </span>
                              <% end %>
                              <span
                                :if={pad_nonconforming?(@nonconforming_pad_expectations, row, col)}
                                id={"group-pad-nonconforming-hint-#{row}-#{col}"}
                                class="pointer-events-none absolute bottom-0.5 left-1 right-1 z-20 truncate rounded-sm border border-red-500/80 bg-red-950/45 px-1 py-0.5 text-center font-mono text-[9px] tracking-wide text-red-200"
                              >
                                {pad_nonconforming_hint(@nonconforming_pad_expectations, row, col)}
                              </span>
                              <span
                                :if={
                                  pad_accepted_override?(
                                    @accepted_override_pad_expectations,
                                    row,
                                    col
                                  )
                                }
                                id={"group-pad-accepted-hint-#{row}-#{col}"}
                                class="pointer-events-none absolute bottom-0.5 left-1 right-1 z-20 truncate rounded-sm border border-amber-500/80 bg-amber-900/35 px-1 py-0.5 text-center font-mono text-[9px] tracking-wide text-amber-200"
                              >
                                <span class="mr-1">{pad_accepted_override_source_label(
                                  @accepted_override_pad_expectations,
                                  row,
                                  col
                                )}</span>
                                <span class="decoration-amber-300/90 line-through">
                                  {pad_accepted_override_expected(
                                    @accepted_override_pad_expectations,
                                    row,
                                    col
                                  )}
                                </span>
                              </span>
                            </button>
                          <% else %>
                            <div
                              id={"group-pad-ghost-#{row}-#{col}"}
                              class="pointer-events-none relative aspect-square w-full overflow-hidden rounded-sm border border-rose-800/80 bg-rose-950/25 px-1.5 py-1"
                            >
                              <span class="flex h-full w-full items-center justify-center font-mono text-[10px] text-rose-300/80 line-through">
                                missing
                              </span>
                            </div>
                          <% end %>
                        <% end %>
                      </div>
                    <% end %>
                  </div>
                </div>

                <%= if @show_board_context_menu do %>
                  <div
                    id="matrix-board-context-menu-overlay"
                    class="fixed inset-0 z-40"
                    phx-click="close_board_context_menu"
                  >
                  </div>

                  <div
                    id="matrix-board-context-menu"
                    class="fixed z-50 min-w-[15rem] rounded-sm border border-zinc-600 bg-zinc-900/95 p-1.5 shadow-2xl"
                    style={"left: #{@board_context_menu_x}px; top: #{@board_context_menu_y}px;"}
                  >
                    <p class="px-2 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                      {selection_scope_label(current_selection_scope(assigns))}
                    </p>

                    <button
                      id="context-assign-selection"
                      type="button"
                      phx-click="assign_current_selection"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500"
                    >
                      <span>Assign Chord(s)...</span>
                      <span class="text-[10px] text-emerald-300">Enter</span>
                    </button>
                    <button
                      id="context-clear-selection"
                      type="button"
                      phx-click="clear_current_selection"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                    >
                      <span>Clear Assignment(s)</span>
                      <span class="text-[10px] text-rose-300">Del</span>
                    </button>

                    <button
                      :if={context_menu_row_scope?(assigns)}
                      id="context-row-insert-before"
                      type="button"
                      phx-click="insert_row_before_selected"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                    >
                      <span>Add Row Before</span>
                      <.icon name="hero-arrow-up" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_row_scope?(assigns)}
                      id="context-row-insert-after"
                      type="button"
                      phx-click="insert_row_after_selected"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                    >
                      <span>Add Row After</span>
                      <.icon name="hero-arrow-down" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_row_scope?(assigns)}
                      id="context-row-move-up"
                      type="button"
                      phx-click="move_selected_row_up"
                      disabled={not context_menu_can_move_row_up?(assigns)}
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span>Move Row Up</span>
                      <.icon name="hero-chevron-double-up" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_row_scope?(assigns)}
                      id="context-row-move-down"
                      type="button"
                      phx-click="move_selected_row_down"
                      disabled={not context_menu_can_move_row_down?(assigns)}
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span>Move Row Down</span>
                      <.icon name="hero-chevron-double-down" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_row_scope?(assigns)}
                      id="context-row-remove"
                      type="button"
                      phx-click="remove_selected_row"
                      disabled={not context_menu_can_remove_row?(assigns)}
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span>Remove Row</span>
                      <.icon name="hero-minus" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_column_scope?(assigns)}
                      id="context-column-insert-left"
                      type="button"
                      phx-click="insert_column_left_selected"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                    >
                      <span>Add Column Left</span>
                      <.icon name="hero-arrow-left" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_column_scope?(assigns)}
                      id="context-column-insert-right"
                      type="button"
                      phx-click="insert_column_right_selected"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                    >
                      <span>Add Column Right</span>
                      <.icon name="hero-arrow-right" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_column_scope?(assigns)}
                      id="context-column-move-left"
                      type="button"
                      phx-click="move_selected_column_left"
                      disabled={not context_menu_can_move_column_left?(assigns)}
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span>Move Column Left</span>
                      <.icon name="hero-chevron-double-left" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_column_scope?(assigns)}
                      id="context-column-move-right"
                      type="button"
                      phx-click="move_selected_column_right"
                      disabled={not context_menu_can_move_column_right?(assigns)}
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span>Move Column Right</span>
                      <.icon name="hero-chevron-double-right" class="size-3" />
                    </button>

                    <button
                      :if={context_menu_column_scope?(assigns)}
                      id="context-column-remove"
                      type="button"
                      phx-click="remove_selected_column"
                      disabled={not context_menu_can_remove_column?(assigns)}
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span>Remove Column</span>
                      <.icon name="hero-minus" class="size-3" />
                    </button>
                    <button
                      :if={
                        can_accept_selected_pad_override?(
                          @selected_pad,
                          @nonconforming_pad_expectations
                        )
                      }
                      id="context-accept-selected-override"
                      type="button"
                      phx-click="accept_selected_pad_override"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-amber-500/80 bg-amber-900/25 px-2 py-1.5 text-left font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
                    >
                      <span>Mark As Accepted</span>
                      <span class="text-[10px] text-amber-300">Manual</span>
                    </button>
                    <button
                      :if={
                        can_accept_selected_scope_override?(
                          current_selection_scope(assigns),
                          @nonconforming_pad_expectations,
                          @matrices,
                          @selected_matrix_id,
                          @group
                        )
                      }
                      id="context-accept-selected-scope-override"
                      type="button"
                      phx-click="accept_selected_scope_override"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-amber-500/80 bg-amber-900/25 px-2 py-1.5 text-left font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
                    >
                      <span>Mark Row/Column Accepted</span>
                      <span class="text-[10px] text-amber-300">Manual</span>
                    </button>
                    <button
                      :if={
                        can_remove_selected_pad_override?(
                          @selected_pad,
                          @accepted_override_pad_expectations
                        )
                      }
                      id="context-remove-selected-override"
                      type="button"
                      phx-click="remove_selected_pad_override"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-amber-500/80 bg-amber-950/25 px-2 py-1.5 text-left font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
                    >
                      <span>Remove Acceptance</span>
                      <span class="text-[10px] text-amber-300">Manual</span>
                    </button>
                    <button
                      :if={
                        can_remove_selected_scope_override?(
                          current_selection_scope(assigns),
                          @group,
                          @selected_matrix_id
                        )
                      }
                      id="context-remove-selected-scope-override"
                      type="button"
                      phx-click="remove_selected_scope_override"
                      class="mt-1 flex w-full items-center justify-between rounded-sm border border-amber-500/80 bg-amber-950/25 px-2 py-1.5 text-left font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
                    >
                      <span>Remove Row/Column Acceptance</span>
                      <span class="text-[10px] text-amber-300">Manual</span>
                    </button>
                  </div>
                <% end %>
                </div>
              </div>

              <div class="space-y-2 xl:basis-[38%] xl:max-w-[38%] xl:flex-none">
                <.note_matrix_keyboard_overview
                  note_matrix={@note_matrix}
                  keyboard_source={@keyboard_source}
                  grid={@note_matrix_grid}
                  chart_grid={@chart_grid}
                  pressure_chart={@pressure_chart}
                  slide_chart={@slide_chart}
                  bend_chart={@bend_chart}
                />
              </div>
            </div>

            <%= if @show_matrix_settings_modal do %>
              <div
                id="matrix-settings-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-5xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Edit Matrix Settings</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Update group name, description, tempo, frame, time signature, and preset defaults.
                      </p>
                    </div>

                    <button
                      id="matrix-settings-modal-close"
                      type="button"
                      phx-click="close_matrix_settings_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <.form
                    for={@matrix_settings_form}
                    id="matrix-settings-form"
                    phx-submit="save_matrix_settings_modal"
                    class="mt-3 grid gap-3 lg:grid-cols-2"
                  >
                    <.input
                      field={@matrix_settings_form[:name]}
                      type="text"
                      label="Name"
                      required
                    />

                    <.input
                      field={@matrix_settings_form[:description]}
                      type="textarea"
                      label="Description"
                      rows="3"
                    />

                    <.input
                      field={@matrix_settings_form[:bpm]}
                      type="number"
                      min="1"
                      label="BPM"
                      required
                    />

                    <.input
                      field={@matrix_settings_form[:frame_mbeats]}
                      type="number"
                      min="1"
                      label="Frame (mbeats)"
                      required
                    />

                    <.input
                      field={@matrix_settings_form[:preset_default_pad_sound_mbeats]}
                      type="number"
                      min="1"
                      label="Default Pad Sound mbeats"
                      required
                    />

                    <.input
                      field={@matrix_settings_form[:preset_default_pad_total_duration_mbeats]}
                      type="number"
                      min="1"
                      label="Default Pad Total mbeats"
                      required
                    />

                    <.input
                      field={@matrix_settings_form[:group_play_mode]}
                      type="checkbox"
                      label="Group Play Mode"
                      class="lg:col-span-2"
                    />

                    <.input
                      field={@matrix_settings_form[:time_signature_numerator]}
                      type="number"
                      min="1"
                      label="Time Sig Numerator"
                      required
                    />

                    <.input
                      field={@matrix_settings_form[:time_signature_denominator]}
                      type="number"
                      min="1"
                      label="Time Sig Denominator"
                      required
                    />

                    <div class="lg:col-span-2 flex items-center justify-end">
                      <button
                        id="matrix-settings-save"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        Save Settings
                      </button>
                    </div>
                  </.form>
                </div>
              </div>
            <% end %>

            <%= if @show_sample_presets_modal do %>
              <div
                id="sample-presets-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-6xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Sample Presets</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Manage matrix and preset sample combinations.
                      </p>
                    </div>

                    <button
                      id="sample-presets-modal-close"
                      type="button"
                      phx-click="close_sample_presets_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <div class="mt-3 overflow-x-auto">
                    <table class="w-full min-w-[860px] text-left font-mono text-[11px] text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="px-2 py-1.5 font-normal">Matrix</th>
                          <th :for={preset <- @group.presets} class="px-2 py-1.5 font-normal">
                            {preset.name}
                          </th>
                        </tr>
                      </thead>
                      <tbody>
                        <tr
                          :for={matrix <- @matrices}
                          id={"sample-grid-row-#{matrix.id}"}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5 text-zinc-300">{matrix.name}</td>
                          <td :for={preset <- @group.presets} class="px-2 py-1.5 align-top">
                            <%= case sample_for_cell(@samples, matrix.id, preset.id) do %>
                              <% nil -> %>
                                <button
                                  id={"sample-grid-create-#{matrix.id}-#{preset.id}"}
                                  type="button"
                                  phx-click="create_sample_cell"
                                  phx-value-matrix_id={matrix.id}
                                  phx-value-preset_id={preset.id}
                                  class="rounded-sm border border-emerald-600/80 bg-emerald-900/20 px-2 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                                >
                                  Create
                                </button>
                              <% sample -> %>
                                <div class="flex flex-wrap gap-1.5">
                                  <.link
                                    id={"sample-grid-open-#{matrix.id}-#{preset.id}"}
                                    navigate={~p"/chord-matrix/#{matrix.id}/samples/#{sample.id}"}
                                    class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                                  >
                                    Open
                                  </.link>
                                  <button
                                    id={"sample-grid-delete-#{matrix.id}-#{preset.id}"}
                                    type="button"
                                    phx-click="delete_sample_cell"
                                    phx-value-matrix_id={matrix.id}
                                    phx-value-preset_id={preset.id}
                                    class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                                  >
                                    Delete
                                  </button>
                                </div>
                            <% end %>
                          </td>
                        </tr>
                      </tbody>
                    </table>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @show_group_presets_table_modal do %>
              <div
                id="group-presets-table-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-6xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Group Presets Table</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Detailed preset settings and actions.
                      </p>
                    </div>

                    <button
                      id="group-presets-table-modal-close"
                      type="button"
                      phx-click="close_group_presets_table_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <div class="mt-3 overflow-x-auto">
                    <table class="w-full min-w-[640px] text-left font-mono text-[11px] text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="px-2 py-1.5 font-normal">State</th>
                          <th class="px-2 py-1.5 font-normal">Name</th>
                          <th class="px-2 py-1.5 font-normal">Sound mbeats</th>
                          <th class="px-2 py-1.5 font-normal">Pad total mbeats</th>
                          <th class="px-2 py-1.5 font-normal">Machine</th>
                          <th class="px-2 py-1.5 font-normal">Actions</th>
                        </tr>
                      </thead>
                      <tbody>
                        <tr
                          :for={preset <- @group.presets}
                          id={"group-preset-row-#{preset.id}"}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5">
                            <button
                              id={"group-preset-state-#{preset.id}"}
                              type="button"
                              phx-click="activate_group_preset"
                              phx-value-preset_id={preset.id}
                              disabled={@group.active_preset_id == preset.id}
                              class={[
                                "inline-flex w-20 justify-center rounded-sm border px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide transition-colors duration-150",
                                if(@group.active_preset_id == preset.id,
                                  do: "border-emerald-600/80 bg-emerald-900/20 text-emerald-200",
                                  else:
                                    "border-zinc-700/80 bg-zinc-900/70 text-zinc-300 hover:border-zinc-500"
                                ),
                                @group.active_preset_id == preset.id && "cursor-default"
                              ]}
                            >
                              {if @group.active_preset_id == preset.id, do: "Active", else: "Inactive"}
                            </button>
                          </td>
                          <td class="px-2 py-1.5">{preset.name}</td>
                          <td class="px-2 py-1.5">{preset.pad_sound_mbeats}</td>
                          <td class="px-2 py-1.5">{preset.pad_total_duration_mbeats}</td>
                          <td class="px-2 py-1.5">{preset.machine.blueprint_id}</td>
                          <td class="px-2 py-1.5">
                            <div class="flex flex-wrap gap-1.5">
                              <button
                                id={"group-preset-edit-#{preset.id}"}
                                type="button"
                                phx-click="open_edit_group_preset_modal"
                                phx-value-preset_id={preset.id}
                                class="rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                              >
                                Edit
                              </button>
                              <button
                                id={"group-preset-delete-#{preset.id}"}
                                type="button"
                                phx-click="delete_group_preset"
                                phx-value-preset_id={preset.id}
                                class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                              >
                                Delete
                              </button>
                            </div>
                          </td>
                        </tr>
                      </tbody>
                    </table>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @show_group_matrices_table_modal do %>
              <div
                id="group-matrices-table-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-4xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Chord Matrices Table</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Overview of matrix dimensions and assignment counts.
                      </p>
                    </div>

                    <button
                      id="group-matrices-table-modal-close"
                      type="button"
                      phx-click="close_group_matrices_table_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <div class="mt-3 overflow-x-auto">
                    <table class="w-full min-w-[640px] text-left font-mono text-[11px] text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="px-2 py-1.5 font-normal">Name</th>
                          <th class="px-2 py-1.5 font-normal">Rows</th>
                          <th class="px-2 py-1.5 font-normal">Cols</th>
                          <th class="px-2 py-1.5 font-normal">Nr. assigned pads</th>
                        </tr>
                      </thead>
                      <tbody>
                        <tr
                          :for={matrix <- @matrices}
                          id={"group-matrix-row-#{matrix.id}"}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5">{matrix.name}</td>
                          <td class="px-2 py-1.5">{matrix.chord_matrix.number_rows}</td>
                          <td class="px-2 py-1.5">{matrix.chord_matrix.number_columns}</td>
                          <td class="px-2 py-1.5">{matrix_assigned_pad_count(matrix)}</td>
                        </tr>
                      </tbody>
                    </table>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @show_preset_pad_context_menu do %>
              <div
                id="preset-pad-context-menu-overlay"
                class="fixed inset-0 z-40"
                phx-click="close_group_preset_pad_context_menu"
              >
              </div>

              <div
                id="preset-pad-context-menu"
                class="fixed z-50 min-w-[15rem] rounded-sm border border-zinc-600 bg-zinc-900/95 p-1.5 shadow-2xl"
                style={"left: #{@preset_pad_context_menu_x}px; top: #{@preset_pad_context_menu_y}px;"}
              >
                <p class="px-2 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                  Preset Pad
                </p>

                <button
                  id="preset-pad-context-activate"
                  type="button"
                  phx-click="activate_group_preset"
                  phx-value-preset_id={@preset_pad_context_preset_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500"
                >
                  <span>Activate Preset</span>
                  <.icon name="hero-play" class="size-3" />
                </button>

                <button
                  id="preset-pad-context-edit"
                  type="button"
                  phx-click="open_edit_group_preset_modal"
                  phx-value-preset_id={@preset_pad_context_preset_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1.5 text-left font-mono text-[11px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                >
                  <span>Edit Preset</span>
                  <.icon name="hero-pencil-square" class="size-3" />
                </button>

                <button
                  id="preset-pad-context-delete"
                  type="button"
                  phx-click="delete_group_preset"
                  phx-value-preset_id={@preset_pad_context_preset_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                >
                  <span>Delete Preset</span>
                  <.icon name="hero-trash" class="size-3" />
                </button>

                <button
                  id="preset-pad-context-toggle-color-options"
                  type="button"
                  phx-click="toggle_group_preset_pad_color_options"
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                >
                  <span>Set Background Color</span>
                  <.icon
                    name={
                      if(@show_preset_pad_color_options,
                        do: "hero-chevron-down",
                        else: "hero-chevron-right"
                      )
                    }
                    class="size-3"
                  />
                </button>

                <div :if={@show_preset_pad_color_options} class="mt-1 grid grid-cols-2 gap-1">
                  <button
                    :for={entry <- preset_pad_palette()}
                    id={"preset-pad-color-option-#{entry.key}"}
                    type="button"
                    phx-click="set_group_preset_pad_color"
                    phx-value-color={entry.key}
                    class="flex items-center gap-1.5 rounded-sm border border-zinc-700/80 bg-zinc-900/80 px-2 py-1 text-left font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-500"
                  >
                    <span
                      class="inline-block h-3 w-3 rounded-sm border border-zinc-500/60"
                      style={preset_palette_swatch_style(entry)}
                    ></span>
                    <span class="truncate">{entry.label}</span>
                  </button>
                </div>
              </div>
            <% end %>

            <%= if @show_matrix_pad_context_menu do %>
              <div
                id="matrix-pad-context-menu-overlay"
                class="fixed inset-0 z-40"
                phx-click="close_group_matrix_pad_context_menu"
              >
              </div>

              <div
                id="matrix-pad-context-menu"
                class="fixed z-50 min-w-[15rem] rounded-sm border border-zinc-600 bg-zinc-900/95 p-1.5 shadow-2xl"
                style={"left: #{@matrix_pad_context_menu_x}px; top: #{@matrix_pad_context_menu_y}px;"}
              >
                <p class="px-2 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                  Chord Matrix
                </p>

                <button
                  id="matrix-pad-context-make-leader"
                  type="button"
                  phx-click="make_group_matrix_leader"
                  disabled={@group.leader_matrix_id == @matrix_pad_context_matrix_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500 disabled:cursor-not-allowed disabled:opacity-40"
                >
                  <span>Make Leader</span>
                  <.icon name="hero-star" class="size-3" />
                </button>

                <button
                  id="matrix-pad-context-edit"
                  type="button"
                  phx-click="open_edit_group_matrix_name_modal"
                  phx-value-matrix_id={@matrix_pad_context_matrix_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1.5 text-left font-mono text-[11px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                >
                  <span>Edit Chord Matrix</span>
                  <.icon name="hero-pencil-square" class="size-3" />
                </button>

                <button
                  id="matrix-pad-context-delete"
                  type="button"
                  phx-click="open_delete_group_matrix_modal"
                  phx-value-matrix_id={@matrix_pad_context_matrix_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                >
                  <span>Delete Matrix</span>
                  <.icon name="hero-trash" class="size-3" />
                </button>
              </div>
            <% end %>

            <%= if @show_edit_matrix_name_modal do %>
              <div
                id="group-matrix-name-edit-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Edit Chord Matrix</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Update the chord matrix name.
                      </p>
                    </div>

                    <button
                      id="group-matrix-name-edit-modal-close"
                      type="button"
                      phx-click="close_edit_group_matrix_name_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <.form
                    for={@edit_matrix_name_form}
                    id="group-matrix-name-edit-form"
                    phx-submit="save_edit_group_matrix_name_modal"
                    class="mt-3 space-y-3"
                  >
                    <.input
                      field={@edit_matrix_name_form[:name]}
                      type="text"
                      label="Matrix Name"
                      required
                    />
                    <.input field={@edit_matrix_name_form[:matrix_id]} type="hidden" />

                    <div class="flex items-center justify-end gap-2">
                      <button
                        id="group-matrix-name-edit-cancel"
                        type="button"
                        phx-click="close_edit_group_matrix_name_modal"
                        class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Cancel
                      </button>
                      <button
                        id="group-matrix-name-edit-save"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        Save Matrix
                      </button>
                    </div>
                  </.form>
                </div>
              </div>
            <% end %>

            <%= if @show_edit_preset_modal do %>
              <div
                id="group-preset-edit-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">
                        {if is_binary(@editing_preset_id),
                          do: "Edit Group Preset",
                          else: "Add Group Preset"}
                      </h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        {if is_binary(@editing_preset_id),
                          do: "Update preset name, sound duration, and machine blueprint.",
                          else: "Create a preset by setting name, durations, and machine blueprint."}
                      </p>
                    </div>

                    <button
                      id="group-preset-edit-modal-close"
                      type="button"
                      phx-click="close_edit_group_preset_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <.form
                    for={@edit_preset_form}
                    id="group-edit-preset-form"
                    phx-change="set_edit_group_preset_machine_settings"
                    phx-submit="save_edit_group_preset_modal"
                    class="mt-3 grid gap-2 md:grid-cols-4"
                  >
                    <.input field={@edit_preset_form[:name]} type="text" label="Preset Name" required />
                    <.input
                      field={@edit_preset_form[:pad_sound_mbeats]}
                      type="number"
                      min="1"
                      label="Pad Sound mbeats"
                      required
                    />
                    <.input
                      field={@edit_preset_form[:pad_total_duration_mbeats]}
                      type="number"
                      min="1"
                      label="Pad Total mbeats"
                      required
                    />
                    <%= if is_binary(@editing_preset_id) do %>
                      <.input
                        field={@edit_preset_form[:blueprint_id]}
                        type="hidden"
                      />

                      <label class="md:col-span-4 space-y-1">
                        <span class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                          Machine Blueprint
                        </span>
                        <span class="block rounded-sm border border-zinc-700/70 bg-zinc-900/60 px-2 py-1 font-mono text-xs text-zinc-100">
                          {machine_blueprint_label(@edit_preset_machine_settings["blueprint_id"])}
                        </span>
                      </label>
                    <% else %>
                      <.input
                        field={@edit_preset_form[:blueprint_id]}
                        type="select"
                        label="Machine Blueprint"
                        options={blueprint_options()}
                        class="md:col-span-4"
                      />
                    <% end %>

                    <div class="md:col-span-4 space-y-3 rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-3">
                      <h5 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                        Machine Configuration
                      </h5>

                      <div
                        :if={@edit_preset_machine_schema == []}
                        class="font-mono text-xs text-zinc-400"
                      >
                        No parameters required for this machine.
                      </div>

                      <div :if={@edit_preset_machine_schema != []} class="grid gap-2 md:grid-cols-3">
                        <div :for={field <- @edit_preset_machine_schema} class="space-y-1">
                          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                            {field.label}
                          </label>

                          <select
                            :if={field.type == :enum}
                            name={"preset_edit[additional][#{field.name}]"}
                            value={machine_additional_value(@edit_preset_machine_settings, field)}
                            class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                          >
                            <option
                              :for={option <- Map.get(field, :options, [])}
                              value={option.value}
                              selected={
                                machine_additional_value(@edit_preset_machine_settings, field) ==
                                  to_string(option.value)
                              }
                            >
                              {option.label}
                            </option>
                          </select>

                          <input
                            :if={field.type in [:int, :float]}
                            name={"preset_edit[additional][#{field.name}]"}
                            type="number"
                            min={Map.get(field, :min)}
                            max={Map.get(field, :max)}
                            step={machine_field_input_step(field)}
                            value={machine_additional_value(@edit_preset_machine_settings, field)}
                            class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                          />
                        </div>
                      </div>
                    </div>

                    <div class="md:col-span-4 flex items-center justify-end gap-2">
                      <button
                        id="group-edit-preset-cancel"
                        type="button"
                        phx-click="close_edit_group_preset_modal"
                        class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Cancel
                      </button>
                      <button
                        id="group-edit-preset-save"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        {if is_binary(@editing_preset_id), do: "Save Preset", else: "Add Preset"}
                      </button>
                    </div>
                  </.form>
                </div>
              </div>
            <% end %>

            <%= if @show_delete_matrix_modal do %>
              <div
                id="delete-matrix-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <h4 class="font-mono text-sm text-zinc-100">Delete Matrix</h4>
                  <p class="mt-2 font-mono text-xs text-zinc-300">
                    This will permanently delete the selected matrix from this group. Continue?
                  </p>

                  <div class="mt-3 flex items-center justify-end gap-2">
                    <button
                      id="delete-matrix-cancel"
                      type="button"
                      phx-click="close_delete_group_matrix_modal"
                      class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Cancel
                    </button>
                    <button
                      id="delete-matrix-confirm"
                      type="button"
                      phx-click="confirm_delete_group_matrix"
                      class="rounded-sm border border-rose-600/90 bg-rose-900/30 px-2.5 py-1.5 font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-400"
                    >
                      Delete
                    </button>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @bulk_assign_confirm do %>
              <div
                id="bulk-assign-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <h4 class="font-mono text-sm text-zinc-100">Confirm Truncated Assignment</h4>
                  <p class="mt-2 font-mono text-xs text-zinc-300">
                    {truncate_confirmation_message(@bulk_assign_confirm)}
                  </p>

                  <div class="mt-3 flex items-center justify-end gap-2">
                    <button
                      id="bulk-assign-cancel"
                      type="button"
                      phx-click="cancel_bulk_assign_truncate"
                      class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Cancel
                    </button>
                    <button
                      id="bulk-assign-confirm"
                      type="button"
                      phx-click="confirm_bulk_assign_truncate"
                      class="rounded-sm border border-amber-500/90 bg-amber-900/30 px-2.5 py-1.5 font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
                    >
                      Assign Available Pads
                    </button>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @show_selection_assign_modal do %>
              <div class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4">
                <div class="w-full max-w-xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Assign To Selection</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        {selection_scope_label(@selection_assign_scope)}
                      </p>
                    </div>

                    <button
                      id="selection-assign-modal-close"
                      type="button"
                      phx-click="close_selection_assign_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <.form
                    for={@selection_assign_form}
                    id="selection-assign-form"
                    phx-change="selection_assign_change"
                    phx-submit="submit_selection_assign"
                    class="mt-3 space-y-3"
                  >
                    <label class="space-y-1">
                      <span class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                        Progression
                      </span>
                      <select
                        name="selection_assign[progression_id]"
                        value={@selection_assign_form[:progression_id].value}
                        class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                      >
                        <option
                          value=""
                          selected={@selection_assign_form[:progression_id].value in [nil, ""]}
                        >
                          Select progression...
                        </option>
                        <option
                          :for={item <- @progressions}
                          value={item.id}
                          selected={@selection_assign_form[:progression_id].value == item.id}
                        >
                          {item.name}
                        </option>
                      </select>
                    </label>

                    <input
                      type="hidden"
                      name="selection_assign[chord_index]"
                      value={@selection_assign_form[:chord_index].value}
                    />

                    <div class="space-y-1">
                      <p class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                        Preview Chords
                      </p>

                      <div
                        :if={@selection_assign_form[:progression_id].value in [nil, ""]}
                        class="rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-2 font-mono text-xs text-zinc-500"
                      >
                        Select a progression to preview available chords.
                      </div>

                      <div
                        :if={@selection_assign_form[:progression_id].value not in [nil, ""]}
                        class="max-h-44 space-y-1 overflow-y-auto rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-2"
                      >
                        <% chord_options =
                          progression_chord_options(
                            @progression_records,
                            @selection_assign_form[:progression_id].value
                          ) %>

                        <p
                          :if={selection_scope_kind(@selection_assign_scope) == :pad}
                          class="font-mono text-[10px] text-zinc-400"
                        >
                          Click Play on a chord to preview it and select it for assignment.
                        </p>

                        <p
                          :if={selection_scope_kind(@selection_assign_scope) in [:row, :column]}
                          class="font-mono text-[10px] text-zinc-400"
                        >
                          Highlighted chords are the ones that will be assigned to the selected {selection_scope_kind(
                            @selection_assign_scope
                          )}.
                        </p>

                        <p
                          :if={
                            selection_assign_overflow_count(
                              selected_matrix(@matrices, @selected_matrix_id),
                              @selection_assign_scope,
                              chord_options
                            ) > 0
                          }
                          class="rounded-sm border border-amber-600/70 bg-amber-900/20 px-2 py-1 font-mono text-[10px] text-amber-200"
                        >
                          Only the first {selection_assign_capacity(
                            selected_matrix(@matrices, @selected_matrix_id),
                            @selection_assign_scope
                          )} chord(s) will be assigned. {selection_assign_overflow_count(
                            selected_matrix(@matrices, @selected_matrix_id),
                            @selection_assign_scope,
                            chord_options
                          )} trailing chord(s) will be skipped.
                        </p>

                        <div
                          :for={option <- chord_options}
                          class={[
                            "flex items-center gap-2 rounded-sm border p-1",
                            if(
                              selection_assign_highlight?(
                                selected_matrix(@matrices, @selected_matrix_id),
                                @selection_assign_scope,
                                option.index,
                                @selection_assign_form[:chord_index].value
                              ),
                              do: "border-sky-300/80 bg-sky-900/25",
                              else: "border-zinc-700/60 bg-zinc-900/70"
                            )
                          ]}
                        >
                          <button
                            id={"selection-assign-play-#{option.index}"}
                            type="button"
                            phx-click="play_progression_chord"
                            phx-value-progression_id={@selection_assign_form[:progression_id].value}
                            phx-value-chord_index={option.index}
                            phx-value-select_for_assignment="true"
                            class="rounded-sm border border-emerald-600/80 bg-emerald-900/20 px-1.5 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                          >
                            Play
                          </button>

                          <span class="min-w-0 flex-1 truncate font-mono text-[11px] text-zinc-100">
                            {option.label}
                          </span>
                        </div>

                        <p :if={chord_options == []} class="font-mono text-xs text-zinc-500">
                          No chords available for this progression.
                        </p>
                      </div>
                    </div>

                    <div class="flex items-center justify-end gap-2">
                      <button
                        id="selection-assign-submit"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        Assign
                      </button>
                    </div>
                  </.form>
                </div>
              </div>
            <% end %>
          </div>

          <div
            :if={@matrices == []}
            class="rounded-sm border border-zinc-700/70 bg-zinc-950/40 p-3"
          >
            <form
              id="create-group-matrix-form"
              class="flex justify-end"
            >
              <.white_action_button
                id="clone-leader-matrix"
                phx-click="create_group_matrix"
              >
                Create Leader Matrix
              </.white_action_button>
            </form>
          </div>
        </div>
      </section>
    </Layouts.app>
    """
  end

  defp refresh_group_page_data(socket, selected_matrix_id) do
    case load_group_page_data(socket.assigns.group.id, selected_matrix_id) do
      {:ok, assigns} ->
        matrix = selected_matrix(assigns.matrices, assigns.selected_matrix_id)

        socket
        |> apply_group_page_assigns(assigns)
        |> assign(:matrix_settings_form, matrix_settings_form(assigns.group, matrix))
        |> assign_keyboard_from_selected_pad()
        |> maybe_refresh_detail_mpe_data()

      {:error, _reason} ->
        socket
    end
  end

  defp apply_group_page_assigns(socket, assigns) do
    matrix = selected_matrix(assigns.matrices, assigns.selected_matrix_id)
    play_mode = group_play_mode(assigns.group)

    case matrix do
      %{chord_matrix: _chord_matrix} = matrix_record ->
        socket
        |> assign(Map.drop(assigns, [:selected_pad, :selected_row, :selected_column]))
        |> assign(:chord_matrix_play_mode, play_mode)
        |> assign(
          :selected_row,
          clamp_index(socket.assigns.selected_row, matrix_record.chord_matrix.number_rows)
        )
        |> assign(
          :selected_column,
          clamp_index(
            socket.assigns.selected_column,
            matrix_record.chord_matrix.number_columns
          )
        )
        |> assign(
          :selected_pad,
          clamp_pad(socket.assigns.selected_pad, matrix_record) || {0, 0}
        )

      _ ->
        socket
        |> assign(assigns)
        |> assign(:chord_matrix_play_mode, play_mode)
    end
  end

  defp maybe_patch_selected_matrix_param(socket, nil), do: socket

  defp maybe_patch_selected_matrix_param(socket, matrix_id) when is_binary(matrix_id) do
    params = %{"matrix_id" => matrix_id}
    push_patch(socket, to: ~p"/chord-matrix-groups/#{socket.assigns.group.id}?#{params}")
  end

  defp normalize_matrix_id_param(nil), do: nil

  defp normalize_matrix_id_param(matrix_id) when is_binary(matrix_id) do
    trimmed = String.trim(matrix_id)
    if trimmed == "", do: nil, else: trimmed
  end

  defp normalize_matrix_id_param(matrix_id, fallback) do
    case normalize_matrix_id_param(matrix_id) do
      nil -> fallback
      normalized -> normalized
    end
  end

  defp do_delete_group_matrix(socket, matrix_id) when is_binary(matrix_id) do
    next_selected_matrix_id =
      if socket.assigns.selected_matrix_id == matrix_id do
        socket.assigns.matrices
        |> Enum.reject(&(&1.id == matrix_id))
        |> List.first()
        |> case do
          nil -> nil
          matrix -> matrix.id
        end
      else
        socket.assigns.selected_matrix_id
      end

    with {:ok, _group} <-
           ChordMatrixFolders.remove_matrix_from_group(socket.assigns.group.id, matrix_id) do
      socket
      |> refresh_group_page_data(next_selected_matrix_id)
      |> assign(:show_delete_matrix_modal, false)
      |> assign(:pending_delete_matrix_id, nil)
      |> put_flash(:info, "Matrix deleted")
    else
      {:error, reason} ->
        socket
        |> assign(:show_delete_matrix_modal, false)
        |> assign(:pending_delete_matrix_id, nil)
        |> put_flash(:error, "Failed to delete matrix: #{inspect(reason)}")
    end
  end

  defp load_group_page_data(group_id, selected_matrix_id) do
    with {:ok, group} <- ChordMatrixFolders.fetch_group(group_id) do
      matrix_records =
        group.matrix_ids
        |> Enum.map(&ChordMatrices.fetch_chord_matrix/1)
        |> Enum.filter(&match?({:ok, _}, &1))
        |> Enum.map(fn {:ok, record} -> record end)

      selected_id =
        cond do
          is_binary(selected_matrix_id) and
              Enum.any?(matrix_records, &(&1.id == selected_matrix_id)) ->
            selected_matrix_id

          is_binary(group.leader_matrix_id) and
              Enum.any?(matrix_records, &(&1.id == group.leader_matrix_id)) ->
            group.leader_matrix_id

          matrix_records != [] ->
            Enum.at(matrix_records, 0).id

          true ->
            nil
        end

      samples =
        matrix_records
        |> Enum.flat_map(fn matrix -> SampleDb.list_samples_for_chord_matrix(matrix.id) end)

      {nonconforming_by_matrix_id, accepted_overrides_by_matrix_id} =
        nonconforming_expectation_maps_by_matrix_id(matrix_records)

      nonconforming = Map.get(nonconforming_by_matrix_id, selected_id, %{})
      accepted_overrides = Map.get(accepted_overrides_by_matrix_id, selected_id, %{})

      {:ok,
       %{
         group: group,
         matrices: matrix_records,
         selected_matrix_id: selected_id,
         samples: samples,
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

  defp selected_matrix_record(socket) do
    matrix = selected_matrix(socket.assigns.matrices, socket.assigns.selected_matrix_id)
    if is_nil(matrix), do: {:error, :matrix_required}, else: {:ok, matrix}
  end

  defp selected_matrix(matrices, selected_id) do
    Enum.find(matrices, &(&1.id == selected_id)) || Enum.at(matrices, 0)
  end

  defp board_dimension_model(matrices, selected_id, group)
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

  defp board_dimension_model(_matrices, _selected_id, _group) do
    %{
      actual_rows: 0,
      actual_columns: 0,
      display_rows: 0,
      display_columns: 0,
      row_indices: [],
      column_indices: []
    }
  end

  defp leader_dimensions_for_selected_matrix(group, matrices, selected_id)
       when is_map(group) and is_list(matrices) and is_binary(selected_id) do
    with leader_id when is_binary(leader_id) <- group.leader_matrix_id,
         false <- leader_id == selected_id,
         %{chord_matrix: leader_matrix} <- Enum.find(matrices, &(&1.id == leader_id)) do
      {:ok, leader_matrix.number_rows, leader_matrix.number_columns}
    else
      nil -> {:error, :leader_missing}
      true -> {:error, :leader_is_selected}
      _ -> {:error, :leader_missing}
    end
  end

  defp leader_dimensions_for_selected_matrix(_group, _matrices, _selected_id),
    do: {:error, :leader_missing}

  defp index_list(count) when is_integer(count) and count > 0,
    do: Enum.to_list(0..(count - 1))

  defp index_list(_count), do: []

  defp append_rows_until_index(%{chord_matrix: chord_matrix} = record, target_row)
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

  defp append_rows_until_index(_record, _target_row), do: {:error, :invalid_row}

  defp append_columns_until_index(%{chord_matrix: chord_matrix} = record, target_column)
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

  defp append_columns_until_index(_record, _target_column), do: {:error, :invalid_column}

  defp sample_for_cell(samples, matrix_id, preset_id) do
    Enum.find(
      samples,
      &(&1.chord_matrix_id == matrix_id and &1.chord_matrix_preset_id == preset_id)
    )
  end

  defp pad_assignment(record, row, col) do
    ChordMatrix.assignment_at(record.chord_matrix, row, col)
  end

  defp parse_non_negative_integer(value) when is_integer(value) and value >= 0, do: {:ok, value}

  defp parse_non_negative_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed >= 0 -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  defp parse_non_negative_integer(_value), do: {:error, :invalid_integer}

  defp parse_positive_integer(value) when is_integer(value) and value > 0, do: {:ok, value}

  defp parse_positive_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed > 0 -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  defp parse_positive_integer(_value), do: {:error, :invalid_integer}

  defp parse_modal_positive_integer(value, field) do
    case parse_positive_integer(value) do
      {:ok, parsed} ->
        {:ok, parsed}

      {:error, :invalid_integer} ->
        case field do
          :frame_mbeats -> {:error, :invalid_frame_mbeats}
          :preset_default_sound -> {:error, :invalid_preset_default_pad_sound_mbeats}
          :preset_default_total -> {:error, :invalid_preset_default_pad_total_duration_mbeats}
          :time_signature -> {:error, :invalid_time_signature}
          _ -> {:error, :invalid_integer}
        end
    end
  end

  defp parse_required_string(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:error, "name is required"}, else: {:ok, trimmed}
  end

  defp parse_required_string(_value), do: {:error, "name is required"}

  defp parse_optional_string(value) when is_binary(value), do: {:ok, String.trim(value)}
  defp parse_optional_string(_value), do: {:error, "description is invalid"}

  defp generated_matrix_name do
    timestamp =
      DateTime.utc_now()
      |> DateTime.truncate(:second)
      |> Calendar.strftime("%Y-%m-%d %H:%M:%S")

    "Matrix #{timestamp}"
  end

  defp generated_preset_name do
    suffix = :crypto.strong_rand_bytes(2) |> Base.encode16(case: :upper)
    "Preset #{suffix}"
  end

  defp matrix_settings_form(group, matrix_record)

  defp matrix_settings_form(%{} = group, %{chord_matrix: %ChordMatrix{} = chord_matrix}) do
    matrix_settings_form(%{
      "name" => to_string(group.name),
      "description" => to_string(Map.get(group, :description, "")),
      "bpm" => to_string(chord_matrix.bpm),
      "frame_mbeats" => to_string(chord_matrix.frame_mbeats),
      "preset_default_pad_sound_mbeats" =>
        to_string(group_preset_default_pad_sound_mbeats(group)),
      "preset_default_pad_total_duration_mbeats" =>
        to_string(group_preset_default_pad_total_mbeats(group)),
      "group_play_mode" => to_string(group_play_mode(group)),
      "time_signature_numerator" => to_string(elem(chord_matrix.time_signature, 0)),
      "time_signature_denominator" => to_string(elem(chord_matrix.time_signature, 1))
    })
  end

  defp matrix_settings_form(%{} = group, nil) do
    matrix_settings_form(%{
      "name" => to_string(group.name),
      "description" => to_string(Map.get(group, :description, "")),
      "bpm" => "120",
      "frame_mbeats" => "50",
      "preset_default_pad_sound_mbeats" =>
        to_string(group_preset_default_pad_sound_mbeats(group)),
      "preset_default_pad_total_duration_mbeats" =>
        to_string(group_preset_default_pad_total_mbeats(group)),
      "group_play_mode" => to_string(group_play_mode(group)),
      "time_signature_numerator" => "4",
      "time_signature_denominator" => "4"
    })
  end

  defp matrix_settings_form(values) when is_map(values) do
    to_form(
      %{
        "name" => to_string(Map.get(values, "name", "")),
        "description" => to_string(Map.get(values, "description", "")),
        "bpm" => to_string(Map.get(values, "bpm", "")),
        "frame_mbeats" => to_string(Map.get(values, "frame_mbeats", "")),
        "preset_default_pad_sound_mbeats" =>
          to_string(Map.get(values, "preset_default_pad_sound_mbeats", "")),
        "preset_default_pad_total_duration_mbeats" =>
          to_string(Map.get(values, "preset_default_pad_total_duration_mbeats", "")),
        "group_play_mode" => to_string(Map.get(values, "group_play_mode", "true")),
        "time_signature_numerator" => to_string(Map.get(values, "time_signature_numerator", "")),
        "time_signature_denominator" =>
          to_string(Map.get(values, "time_signature_denominator", ""))
      },
      as: :matrix_settings
    )
  end

  defp parse_modal_boolean(value)
       when value in [true, "true", "1", 1, "on"],
       do: {:ok, true}

  defp parse_modal_boolean(value)
       when value in [false, "false", "0", 0, "off", nil, ""],
       do: {:ok, false}

  defp parse_modal_boolean(_value), do: {:error, :invalid_boolean}

  defp edit_matrix_name_form(name, matrix_id) do
    to_form(
      %{
        "name" => to_string(name || ""),
        "matrix_id" => to_string(matrix_id || "")
      },
      as: :matrix_name
    )
  end

  defp group_description_text(%{description: description}) when is_binary(description) do
    case String.trim(description) do
      "" -> "No description"
      trimmed -> trimmed
    end
  end

  defp group_description_text(_group), do: "No description"

  defp validate_group_matrix_settings(
         group,
         bpm,
         frame_mbeats,
         time_signature
       ) do
    with {:ok, matrices} <- fetch_group_matrix_records(group),
         :ok <- ensure_group_matrices_unlocked(matrices) do
      Enum.reduce_while(matrices, :ok, fn matrix_record, :ok ->
        case validate_matrix_settings(
               matrix_record,
               bpm,
               frame_mbeats,
               time_signature
             ) do
          {:ok, _validated} -> {:cont, :ok}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)
    end
  end

  defp validate_matrix_settings(record, bpm, frame_mbeats, time_signature)
       when is_map(record) do
    with {:ok, chord_matrix} <- ChordMatrix.set_bpm(record.chord_matrix, bpm),
         {:ok, chord_matrix} <- ChordMatrix.set_frame_mbeats(chord_matrix, frame_mbeats),
         {:ok, chord_matrix} <- ChordMatrix.set_time_signature(chord_matrix, time_signature) do
      {:ok, chord_matrix}
    end
  end

  defp apply_group_matrix_settings(group, bpm, frame_mbeats, time_signature) do
    with {:ok, matrices} <- fetch_group_matrix_records(group) do
      Enum.reduce_while(matrices, {:ok, group}, fn matrix_record, {:ok, _acc} ->
        with {:ok, _updated} <- ChordMatrices.update_bpm(matrix_record.id, bpm),
             {:ok, _updated} <- ChordMatrices.update_frame_mbeats(matrix_record.id, frame_mbeats),
             {:ok, _updated} <-
               ChordMatrices.update_time_signature(matrix_record.id, time_signature) do
          {:cont, {:ok, group}}
        else
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)
    end
  end

  defp fetch_group_matrix_records(group) do
    group.matrix_ids
    |> Enum.reduce_while({:ok, []}, fn matrix_id, {:ok, acc} ->
      case ChordMatrices.fetch_chord_matrix(matrix_id) do
        {:ok, matrix_record} -> {:cont, {:ok, [matrix_record | acc]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, matrices} -> {:ok, Enum.reverse(matrices)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp ensure_group_matrices_unlocked(matrices) do
    if Enum.any?(matrices, &(SampleDb.list_samples_for_chord_matrix(&1.id) != [])) do
      {:error, :matrix_locked_by_samples}
    else
      :ok
    end
  end

  defp axis_selection(selected_row, selected_column) do
    cond do
      is_integer(selected_row) -> {:row, selected_row}
      is_integer(selected_column) -> {:column, selected_column}
      true -> nil
    end
  end

  defp current_selection_scope(%{selected_pad: {row, column}})
       when is_integer(row) and is_integer(column),
       do: {:pad, row, column}

  defp current_selection_scope(%{selected_row: row}) when is_integer(row), do: {:row, row}

  defp current_selection_scope(%{selected_column: column}) when is_integer(column),
    do: {:column, column}

  defp current_selection_scope(_assigns), do: nil

  defp selection_scope_label({:pad, row, column}),
    do: "Selected pad · Row #{row + 1}, Column #{column + 1}"

  defp selection_scope_label({:row, row}), do: "Selected row · Row #{row + 1}"
  defp selection_scope_label({:column, column}), do: "Selected column · Column #{column + 1}"
  defp selection_scope_label(nil), do: "No selection"

  defp selection_scope_kind({:pad, _, _}), do: :pad
  defp selection_scope_kind({:row, _}), do: :row
  defp selection_scope_kind({:column, _}), do: :column
  defp selection_scope_kind(_), do: nil

  defp group_validity_label(group) do
    case group.validity.status do
      :valid -> "Valid"
      :accepted -> "Accepted Overrides"
      :invalid -> "Invalid"
      _ -> "Unchecked"
    end
  end

  defp group_validity_badge_class(group) do
    case group.validity.status do
      :valid -> "border-emerald-600/80 bg-emerald-900/20 text-emerald-200"
      :accepted -> "border-amber-500/80 bg-amber-900/30 text-amber-100"
      :invalid -> "border-rose-700/80 bg-rose-900/20 text-rose-200"
      _ -> "border-zinc-700/80 bg-zinc-900/70 text-zinc-300"
    end
  end

  defp matrix_validity_indicator_class(group, matrix_id) do
    cond do
      group.leader_matrix_id == matrix_id ->
        "border border-emerald-300 bg-emerald-300"

      matrix_id in Map.get(group.validity, :invalid_matrix_ids, []) ->
        "border border-rose-400 bg-transparent"

      matrix_id in Map.get(group.validity, :accepted_matrix_ids, []) ->
        "border border-amber-300 bg-transparent"

      true ->
        "border border-emerald-300 bg-transparent"
    end
  end

  defp can_accept_selected_pad_override?({row, col}, expectations)
       when is_integer(row) and is_integer(col) and is_map(expectations) do
    Map.has_key?(expectations, {row, col})
  end

  defp can_accept_selected_pad_override?(_selected_pad, _expectations), do: false

  defp can_remove_selected_pad_override?({row, col}, expectations)
       when is_integer(row) and is_integer(col) and is_map(expectations) do
    Map.has_key?(expectations, {row, col})
  end

  defp can_remove_selected_pad_override?(_selected_pad, _expectations), do: false

  defp can_accept_selected_scope_override?(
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

  defp can_accept_selected_scope_override?(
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

  defp can_accept_selected_scope_override?(
         _scope,
         _expectations,
         _matrices,
         _selected_matrix_id,
         _group
       ),
       do: false

  defp can_remove_selected_scope_override?({:row, row}, group, selected_matrix_id)
       when is_integer(row) and is_map(group) and is_binary(selected_matrix_id) do
    scope_override_active?(group, selected_matrix_id, :row, row)
  end

  defp can_remove_selected_scope_override?({:column, column}, group, selected_matrix_id)
       when is_integer(column) and is_map(group) and is_binary(selected_matrix_id) do
    scope_override_active?(group, selected_matrix_id, :column, column)
  end

  defp can_remove_selected_scope_override?(_scope, _group, _selected_matrix_id), do: false

  defp pad_nonconforming?(expectations, row, col) do
    is_map(expectations) and Map.has_key?(expectations, {row, col})
  end

  defp pad_nonconforming_hint(expectations, row, col) do
    case Map.fetch(expectations, {row, col}) do
      {:ok, expected} when is_binary(expected) and expected != "" -> expected
      _ -> "?"
    end
  end

  defp pad_accepted_override?(expectations, row, col) do
    is_map(expectations) and Map.has_key?(expectations, {row, col})
  end

  defp pad_accepted_override_expected(expectations, row, col) do
    case Map.fetch(expectations, {row, col}) do
      {:ok, %{expected: expected}} when is_binary(expected) and expected != "" -> expected
      {:ok, expected} when is_binary(expected) and expected != "" -> expected
      _ -> "?"
    end
  end

  defp pad_accepted_override_source_label(expectations, row, col) do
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

  defp scope_override_active?(group, selected_matrix_id, axis, index)
       when is_map(group) and is_binary(selected_matrix_id) and axis in [:row, :column] and
              is_integer(index) do
    matrix_overrides =
      group |> Map.get(:manual_acceptances, %{}) |> Map.get(selected_matrix_id, %{})

    Enum.any?(matrix_overrides, fn {_position, override} ->
      case override do
        %{source: %{scope: ^axis, index: ^index}} -> true
        _ -> false
      end
    end)
  end

  defp scope_override_active?(_group, _selected_matrix_id, _axis, _index), do: false

  defp missing_scope_override_active?(group, selected_matrix_id, axis, index)
       when is_map(group) and is_binary(selected_matrix_id) and axis in [:row, :column] and
              is_integer(index) do
    key = "missing:#{axis}:#{index}"

    group
    |> Map.get(:manual_acceptances, %{})
    |> Map.get(selected_matrix_id, %{})
    |> Map.has_key?(key)
  end

  defp missing_scope_override_active?(_group, _selected_matrix_id, _axis, _index), do: false

  defp scope_has_nonconforming_positions?(:row, index, expectations)
       when is_integer(index) and is_map(expectations) do
    Enum.any?(expectations, fn {{row, _column}, _label} -> row == index end)
  end

  defp scope_has_nonconforming_positions?(:column, index, expectations)
       when is_integer(index) and is_map(expectations) do
    Enum.any?(expectations, fn {{_row, column}, _label} -> column == index end)
  end

  defp scope_has_nonconforming_positions?(_axis, _index, _expectations), do: false

  defp scope_is_extra_dimension?(axis, index, matrices, selected_matrix_id, group)
       when axis in [:row, :column] and is_integer(index) and is_list(matrices) and is_map(group) do
    with {:ok, leader_rows, leader_columns} <-
           leader_dimensions_for_selected_matrix(group, matrices, selected_matrix_id),
         %{chord_matrix: matrix} <- selected_matrix(matrices, selected_matrix_id) do
      case axis do
        :row -> index >= leader_rows and index < matrix.number_rows
        :column -> index >= leader_columns and index < matrix.number_columns
      end
    else
      _ -> false
    end
  end

  defp scope_is_extra_dimension?(_axis, _index, _matrices, _selected_matrix_id, _group),
    do: false

  defp preset_attrs_from_params(params) do
    name = params["name"]
    blueprint_id = params["blueprint_id"]
    pad_total_duration_mbeats = params["pad_total_duration_mbeats"]
    additional = Map.get(params, "additional", %{})

    with true <- is_binary(name),
         true <- String.trim(name) != "",
         {pad_sound_mbeats, ""} <- Integer.parse(to_string(params["pad_sound_mbeats"] || "")),
         true <- pad_sound_mbeats > 0,
         {pad_total_mbeats, ""} <- Integer.parse(to_string(pad_total_duration_mbeats || "")),
         true <- pad_total_mbeats >= pad_sound_mbeats,
         {:ok, machine} <- machine_from_params(blueprint_id, additional) do
      preset_id = generated_preset_id(name)

      {:ok,
       %{
         id: preset_id,
         name: String.trim(name),
         color: nil,
         pad_sound_mbeats: pad_sound_mbeats,
         pad_total_duration_mbeats: pad_total_mbeats,
         machine: machine
       }}
    else
      _ -> {:error, :invalid_preset}
    end
  end

  defp generated_preset_id(name) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/u, "_")
      |> String.trim("_")

    suffix = System.unique_integer([:positive, :monotonic])
    "#{if(slug == "", do: "preset", else: slug)}_#{suffix}"
  end

  defp blueprint_options do
    SampleBlueprint.available_blueprints()
    |> Enum.map(fn blueprint -> {blueprint.label, blueprint.id} end)
  end

  defp new_preset_form(name, pad_sound_mbeats, pad_total_duration_mbeats, blueprint_id) do
    to_form(
      %{
        "name" => name,
        "pad_sound_mbeats" => pad_sound_mbeats,
        "pad_total_duration_mbeats" => pad_total_duration_mbeats,
        "blueprint_id" => blueprint_id
      },
      as: :preset
    )
  end

  defp edit_preset_form(name, pad_sound_mbeats, pad_total_duration_mbeats, blueprint_id) do
    to_form(
      %{
        "name" => name,
        "pad_sound_mbeats" => pad_sound_mbeats,
        "pad_total_duration_mbeats" => pad_total_duration_mbeats,
        "blueprint_id" => blueprint_id
      },
      as: :preset_edit
    )
  end

  defp preset_update_attrs_from_params(params, locked_blueprint_id, color) do
    name = params["name"]
    pad_total_duration_mbeats = params["pad_total_duration_mbeats"]
    additional = Map.get(params, "additional", %{})

    with true <- is_binary(name),
         true <- String.trim(name) != "",
         {pad_sound_mbeats, ""} <- Integer.parse(to_string(params["pad_sound_mbeats"] || "")),
         true <- pad_sound_mbeats > 0,
         {pad_total_mbeats, ""} <- Integer.parse(to_string(pad_total_duration_mbeats || "")),
         true <- pad_total_mbeats >= pad_sound_mbeats,
         {:ok, machine} <- machine_from_params(locked_blueprint_id, additional) do
      {:ok,
       %{
         name: String.trim(name),
         color: color,
         pad_sound_mbeats: pad_sound_mbeats,
         pad_total_duration_mbeats: pad_total_mbeats,
         machine: machine
       }}
    else
      _ -> {:error, :invalid_preset}
    end
  end

  defp machine_blueprint_options do
    SampleBlueprint.available_blueprints()
  end

  defp machine_blueprint_label(blueprint_id) when is_binary(blueprint_id) do
    case Enum.find(machine_blueprint_options(), &(&1.id == blueprint_id)) do
      nil -> blueprint_id
      blueprint -> blueprint.label
    end
  end

  defp machine_blueprint_label(_blueprint_id), do: "Unknown"

  defp default_machine_settings(blueprint_id \\ SampleBlueprint.default_blueprint_id()) do
    additional =
      case SampleBlueprint.default_additional_params(blueprint_id) do
        {:ok, values} -> normalize_map_string_keys(values)
        {:error, _reason} -> %{}
      end

    %{"blueprint_id" => blueprint_id, "additional" => additional}
  end

  defp normalize_machine_settings(blueprint_id, additional) when is_binary(blueprint_id) do
    normalized_additional = normalize_map_string_keys(additional)

    with {:ok, schema} <- SampleBlueprint.additional_param_schema(blueprint_id),
         {:ok, defaults} <- SampleBlueprint.default_additional_params(blueprint_id) do
      allowed_keys = Enum.map(schema, & &1.name)

      merged_additional =
        defaults
        |> normalize_map_string_keys()
        |> Map.merge(normalized_additional)
        |> Map.take(allowed_keys)

      %{"blueprint_id" => blueprint_id, "additional" => merged_additional}
    else
      _ ->
        default_machine_settings()
    end
  end

  defp normalize_machine_settings(_blueprint_id, _additional), do: default_machine_settings()

  defp machine_settings_schema(settings) when is_map(settings) do
    blueprint_id = Map.get(settings, "blueprint_id", SampleBlueprint.default_blueprint_id())

    case SampleBlueprint.additional_param_schema(blueprint_id) do
      {:ok, schema} -> schema
      {:error, _reason} -> []
    end
  end

  defp machine_additional_value(machine_settings, field)
       when is_map(machine_settings) and is_map(field) do
    machine_settings
    |> Map.get("additional", %{})
    |> Map.get(field.name, field.default)
    |> to_string()
  end

  defp machine_additional_value(_machine_settings, field),
    do: to_string(Map.get(field, :default, ""))

  defp machine_field_input_step(field) when is_map(field) do
    case field.type do
      :float -> Map.get(field, :step, 0.1)
      _ -> 1
    end
  end

  defp machine_from_params(blueprint_id, additional)
       when is_binary(blueprint_id) and is_map(additional) do
    trimmed_blueprint_id = String.trim(blueprint_id)

    with true <- trimmed_blueprint_id != "",
         {:ok, _schema} <- SampleBlueprint.additional_param_schema(trimmed_blueprint_id),
         {:ok, _defaults} <- SampleBlueprint.default_additional_params(trimmed_blueprint_id) do
      settings = normalize_machine_settings(trimmed_blueprint_id, additional)

      {:ok,
       %{
         blueprint_id: settings["blueprint_id"],
         additional_params: settings["additional"]
       }}
    else
      _ -> {:error, :invalid_preset}
    end
  end

  defp machine_from_params(_blueprint_id, _additional), do: {:error, :invalid_preset}

  defp normalize_map_string_keys(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {key, value}, acc ->
      normalized_key = if is_atom(key), do: Atom.to_string(key), else: to_string(key)
      Map.put(acc, normalized_key, value)
    end)
  end

  defp normalize_map_string_keys(_map), do: %{}

  defp parse_int_or_default(value, _default) when is_integer(value), do: value

  defp parse_int_or_default(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} -> parsed
      _ -> default
    end
  end

  defp parse_int_or_default(_value, default), do: default

  defp preset_pad_palette, do: @preset_pad_palette

  defp preset_palette_entry_for_key(key) when is_binary(key) do
    Enum.find(preset_pad_palette(), &(&1.key == key))
  end

  defp preset_palette_entry_for_key(_key), do: nil

  defp normalize_preset_pad_color(color_key) when is_binary(color_key) do
    case preset_palette_entry_for_key(color_key) do
      %{key: key} when is_binary(key) -> {:ok, key}
      _ -> false
    end
  end

  defp normalize_preset_pad_color(_color_key), do: false

  defp preset_pad_color_style(preset) when is_map(preset) do
    case preset_palette_entry_for_key(Map.get(preset, :color)) do
      %{hex: hex} when is_binary(hex) -> "background-color: #{hex};"
      _ -> nil
    end
  end

  defp preset_pad_color_style(_preset), do: nil

  defp preset_pad_color_classes(preset) when is_map(preset) do
    case preset_palette_entry_for_key(Map.get(preset, :color)) do
      %{hex: hex} when is_binary(hex) ->
        "border-black/30 text-zinc-950"

      _ ->
        "border-zinc-600/90 bg-zinc-900/70 text-zinc-100"
    end
  end

  defp preset_pad_color_classes(_preset), do: "border-zinc-600/90 bg-zinc-900/70 text-zinc-100"

  defp preset_palette_swatch_style(%{hex: hex}) when is_binary(hex),
    do: "background-color: #{hex};"

  defp preset_palette_swatch_style(_entry), do: "background-color: #3f3f46;"

  defp selected_group_preset_pad_total_mbeats(socket) do
    group_preset_default_pad_total_mbeats(socket.assigns.group)
  end

  defp selected_group_preset_pad_sound_mbeats(socket) do
    group_preset_default_pad_sound_mbeats(socket.assigns.group)
  end

  defp group_preset_default_pad_sound_mbeats(%{preset_default_pad_sound_mbeats: value})
       when is_integer(value) and value > 0,
       do: value

  defp group_preset_default_pad_sound_mbeats(_group), do: 4000

  defp group_preset_default_pad_total_mbeats(%{preset_default_pad_total_duration_mbeats: value})
       when is_integer(value) and value > 0,
       do: value

  defp group_preset_default_pad_total_mbeats(_group), do: 4000

  defp selection_present?(socket) do
    is_tuple(socket.assigns.selected_pad) or is_integer(socket.assigns.selected_row) or
      is_integer(socket.assigns.selected_column)
  end

  defp selection_present?(selected_pad, selected_row, selected_column) do
    is_tuple(selected_pad) or is_integer(selected_row) or is_integer(selected_column)
  end

  defp close_preset_pad_context_menu(socket) do
    socket
    |> assign(:show_preset_pad_context_menu, false)
    |> assign(:preset_pad_context_preset_id, nil)
    |> assign(:show_preset_pad_color_options, false)
  end

  defp close_matrix_pad_context_menu(socket) do
    socket
    |> assign(:show_matrix_pad_context_menu, false)
    |> assign(:matrix_pad_context_matrix_id, nil)
  end

  defp maybe_select_scope_from_context_menu(socket, params) when is_map(params) do
    case {Map.get(params, "row"), Map.get(params, "col")} do
      {row, col} when is_binary(row) and is_binary(col) ->
        with {:ok, parsed_row} <- parse_non_negative_integer(row),
             {:ok, parsed_col} <- parse_non_negative_integer(col),
             {:ok, selected_matrix} <- selected_matrix_record(socket),
             :ok <- ensure_selected_pad_in_bounds(selected_matrix, parsed_row, parsed_col) do
          socket
          |> assign(:selected_pad, {parsed_row, parsed_col})
          |> assign(:selected_row, nil)
          |> assign(:selected_column, nil)
          |> assign_keyboard_from_selected_pad()
        else
          _ -> socket
        end

      _ ->
        case Map.get(params, "row_scope") do
          row_scope when is_binary(row_scope) ->
            with {:ok, parsed_row} <- parse_non_negative_integer(row_scope),
                 {:ok, selected_matrix} <- selected_matrix_record(socket),
                 :ok <- ensure_row_in_bounds(selected_matrix, parsed_row) do
              socket
              |> assign(:selected_row, parsed_row)
              |> assign(:selected_column, nil)
              |> assign(:selected_pad, nil)
              |> assign(:keyboard_source, "Row selected")
              |> clear_detail_mpe_data()
            else
              _ -> socket
            end

          _ ->
            case Map.get(params, "column_scope") do
              column_scope when is_binary(column_scope) ->
                with {:ok, parsed_column} <- parse_non_negative_integer(column_scope),
                     {:ok, selected_matrix} <- selected_matrix_record(socket),
                     :ok <- ensure_column_in_bounds(selected_matrix, parsed_column) do
                  socket
                  |> assign(:selected_column, parsed_column)
                  |> assign(:selected_row, nil)
                  |> assign(:selected_pad, nil)
                  |> assign(:keyboard_source, "Column selected")
                  |> clear_detail_mpe_data()
                else
                  _ -> socket
                end

              _ ->
                socket
            end
        end
    end
  end

  defp context_menu_row_scope?(assigns), do: match?({:row, _}, current_selection_scope(assigns))

  defp context_menu_column_scope?(assigns),
    do: match?({:column, _}, current_selection_scope(assigns))

  defp context_menu_can_move_row_up?(assigns) do
    case current_selection_scope(assigns) do
      {:row, row} -> row > 0
      _ -> false
    end
  end

  defp context_menu_can_move_row_down?(assigns) do
    case {current_selection_scope(assigns),
          selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:row, row}, %{chord_matrix: chord_matrix}} -> row < chord_matrix.number_rows - 1
      _ -> false
    end
  end

  defp context_menu_can_remove_row?(assigns) do
    case {current_selection_scope(assigns),
          selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:row, _row}, %{chord_matrix: chord_matrix}} -> chord_matrix.number_rows > 1
      _ -> false
    end
  end

  defp context_menu_can_move_column_left?(assigns) do
    case current_selection_scope(assigns) do
      {:column, column} -> column > 0
      _ -> false
    end
  end

  defp context_menu_can_move_column_right?(assigns) do
    case {current_selection_scope(assigns),
          selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:column, column}, %{chord_matrix: chord_matrix}} ->
        column < chord_matrix.number_columns - 1

      _ ->
        false
    end
  end

  defp context_menu_can_remove_column?(assigns) do
    case {current_selection_scope(assigns),
          selected_matrix(assigns.matrices, assigns.selected_matrix_id)} do
      {{:column, _column}, %{chord_matrix: chord_matrix}} -> chord_matrix.number_columns > 1
      _ -> false
    end
  end

  defp group_play_mode(%{group_play_mode: value}) when is_boolean(value), do: value
  defp group_play_mode(_group), do: true

  defp maybe_select_assign_chord_from_preview(socket, params, progression_id, chord_index)
       when is_map(params) and is_binary(progression_id) and is_integer(chord_index) do
    case {
      Map.get(params, "select_for_assignment"),
      socket.assigns.show_selection_assign_modal,
      socket.assigns.selection_assign_scope,
      socket.assigns.selection_assign_form[:progression_id].value
    } do
      {"true", true, {:pad, _, _}, ^progression_id} ->
        assign(
          socket,
          :selection_assign_form,
          selection_assign_form(%{
            "progression_id" => progression_id,
            "chord_index" => to_string(chord_index)
          })
        )

      _ ->
        socket
    end
  end

  defp maybe_select_assign_chord_from_preview(socket, _params, _progression_id, _chord_index),
    do: socket

  defp prepare_selection_assign_modal(socket) do
    case {current_selection_scope(socket.assigns), socket.assigns.progressions} do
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
             |> assign(:selection_assign_scope, scope)
             |> assign(:selection_assign_form, selection_assign_form(params))
             |> assign(:show_selection_assign_modal, true)}

          {:error, reason} ->
            {:error, "Failed to load progression: #{inspect(reason)}"}
        end
    end
  end

  defp progression_chord_options(progression_records, progression_id)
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

  defp progression_chord_options(_progression_records, _progression_id), do: []

  defp selection_assign_capacity(%{chord_matrix: chord_matrix}, {:row, _}),
    do: chord_matrix.number_columns

  defp selection_assign_capacity(%{chord_matrix: chord_matrix}, {:column, _}),
    do: chord_matrix.number_rows

  defp selection_assign_capacity(_record, {:pad, _, _}), do: 1
  defp selection_assign_capacity(_record, _scope), do: 0

  defp selection_assign_overflow_count(record, scope, chord_options)
       when is_list(chord_options) do
    max(length(chord_options) - selection_assign_capacity(record, scope), 0)
  end

  defp selection_assign_highlight?(_record, {:pad, _, _}, option_index, selected_chord_index) do
    selected_index =
      case parse_non_negative_integer(to_string(selected_chord_index || "0")) do
        {:ok, index} -> index
        _ -> 0
      end

    option_index == selected_index
  end

  defp selection_assign_highlight?(
         record,
         {:row, _} = scope,
         option_index,
         _selected_chord_index
       ),
       do: option_index < selection_assign_capacity(record, scope)

  defp selection_assign_highlight?(
         record,
         {:column, _} = scope,
         option_index,
         _selected_chord_index
       ),
       do: option_index < selection_assign_capacity(record, scope)

  defp selection_assign_highlight?(_record, _scope, _option_index, _selected_chord_index),
    do: false

  defp truncate_confirmation_message(%{
         progression_name: progression_name,
         target_label: target_label,
         total_chords: total_chords,
         capacity: capacity
       }) do
    overflow_count = max(total_chords - capacity, 0)

    "#{progression_name} has #{total_chords} chords but #{target_label} only has #{capacity} pads. " <>
      "Proceed and assign the first #{capacity} chords only? The last #{overflow_count} chords will be skipped."
  end

  defp assign_progression_to_selection(socket, progression_id, force_truncate?) do
    case axis_selection(socket.assigns.selected_row, socket.assigns.selected_column) do
      nil ->
        {:noreply, put_flash(socket, :error, "Select a row or column first")}

      {axis, axis_index} ->
        with {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
             {:ok, selected_matrix} <- selected_matrix_record(socket) do
          capacity = axis_capacity(selected_matrix, axis)
          total_chords = length(progression.chords)

          cond do
            total_chords > capacity and not force_truncate? ->
              target_label = axis_target_label(axis, axis_index)

              {:noreply,
               assign(socket, :bulk_assign_confirm, %{
                 progression_id: progression_id,
                 progression_name: progression.name,
                 target_label: target_label,
                 total_chords: total_chords,
                 capacity: capacity
               })}

            true ->
              persist_progression_assignment(
                socket,
                selected_matrix,
                progression_id,
                progression,
                axis,
                axis_index,
                total_chords,
                capacity
              )
          end
        else
          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
        end
    end
  end

  defp persist_progression_assignment(
         socket,
         selected_matrix,
         progression_id,
         progression,
         axis,
         axis_index,
         total_chords,
         capacity
       ) do
    result =
      case axis do
        :row ->
          ChordMatrices.assign_progression_to_row(
            selected_matrix.id,
            axis_index,
            progression_id,
            progression.name,
            progression.chords
          )

        :column ->
          ChordMatrices.assign_progression_to_column(
            selected_matrix.id,
            axis_index,
            progression_id,
            progression.name,
            progression.chords
          )
      end

    case result do
      {:ok, _record} ->
        with {:ok, _group} <-
               ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
          assigned_count = min(total_chords, capacity)
          skipped_count = max(total_chords - capacity, 0)
          target_label = axis_target_label(axis, axis_index)

          message =
            if skipped_count > 0 do
              "Assigned #{assigned_count} chord(s) to #{target_label}. Skipped #{skipped_count} trailing chord(s)."
            else
              "Assigned #{assigned_count} chord(s) to #{target_label}."
            end

          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:bulk_assign_confirm, nil)
           |> assign_keyboard_from_selected_pad()
           |> maybe_refresh_detail_mpe_data()
           |> put_flash(:info, message)}
        else
          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
        end

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
    end
  end

  defp axis_capacity(record, :row), do: record.chord_matrix.number_columns
  defp axis_capacity(record, :column), do: record.chord_matrix.number_rows

  defp axis_target_label(:row, axis_index), do: "selected row #{axis_index + 1}"
  defp axis_target_label(:column, axis_index), do: "selected column #{axis_index + 1}"

  defp selection_assign_form(values) when is_map(values) do
    progression_id = Map.get(values, "progression_id", "")
    chord_index = Map.get(values, "chord_index", "0")

    to_form(%{"progression_id" => progression_id, "chord_index" => chord_index},
      as: :selection_assign
    )
  end

  defp merge_selection_assign_params(form, params) when is_map(params) do
    current_values = %{
      "progression_id" => to_string(form[:progression_id].value || ""),
      "chord_index" => to_string(form[:chord_index].value || "0")
    }

    Map.merge(current_values, params)
  end

  defp ensure_progression_loaded(socket, id) do
    case Map.get(socket.assigns.progression_records, id) do
      nil ->
        case ChordProgressions.fetch_progression(id) do
          {:ok, progression_record} ->
            {:ok,
             assign(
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

  defp fetch_progression_for_assignment(socket, progression_id) do
    with {:ok, socket_with_progression} <- ensure_progression_loaded(socket, progression_id),
         %{progression: progression} <-
           Map.get(socket_with_progression.assigns.progression_records, progression_id) do
      {:ok, progression}
    else
      nil -> {:error, :progression_not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  defp assign_keyboard_from_selected_pad(socket) do
    matrix = selected_matrix(socket.assigns.matrices, socket.assigns.selected_matrix_id)

    case {matrix, socket.assigns.selected_pad} do
      {%{chord_matrix: %ChordMatrix{} = chord_matrix}, {row, col}} ->
        case ChordMatrix.assignment_at(chord_matrix, row, col) do
          %{chord_spec: %ChordSpec{} = chord_spec} ->
            assign(socket, :keyboard_source, "Selected pad: #{ChordSpec.symbol_label(chord_spec)}")

          _ ->
            assign(socket, :keyboard_source, "Selected pad is empty")
        end

      _ ->
        assign(socket, :keyboard_source, "No chord selected")
    end
  end

  defp group_pad_performance(selected_matrix, group, chord_spec) do
    with {:ok, active_preset} <- ChordMatrixFolders.active_preset(group) do
      materialize_opts = %{
        name: "Chord Matrix Group Pad Preview",
        blueprint_id: active_preset.machine.blueprint_id,
        bpm: selected_matrix.chord_matrix.bpm,
        time_signature: selected_matrix.chord_matrix.time_signature,
        frame_mbeats: selected_matrix.chord_matrix.frame_mbeats,
        chord_duration_mbeats: active_preset.pad_sound_mbeats,
        silence_after_chord_mbeats: 0,
        blueprint_additional_params: active_preset.machine.additional_params,
        chord: chord_spec
      }

      with {:ok,
            %{
              sample_entry: sample_entry,
              sample_context: sample_context,
              total_length_mbeats: total_length_mbeats
            }} <-
             SampleBlueprint.materialize_single_entry(materialize_opts) do
        performance =
          PerformanceAssembler.generate_sample([sample_entry], sample_context,
            total_length_mbeats: total_length_mbeats
          )

        {:ok, performance}
      end
    end
  rescue
    error in [ArgumentError, RuntimeError] -> {:error, Exception.message(error)}
  end

  defp maybe_refresh_detail_mpe_data(socket) do
    cond do
      not match?({row, col} when is_integer(row) and is_integer(col), socket.assigns.selected_pad) ->
        clear_detail_mpe_data(socket)

      true ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket),
             {row, col} <- socket.assigns.selected_pad,
             %{chord_spec: %ChordSpec{} = chord_spec} <-
               ChordMatrix.assignment_at(selected_matrix.chord_matrix, row, col),
             {:ok, performance} <-
               group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
          assign_detail_mpe_data(socket, performance)
        else
          _ -> clear_detail_mpe_data(socket)
        end
    end
  end

  defp assign_detail_mpe_data(socket, %{frames: frames, duration_ms: duration_ms} = performance) do
    matrix = selected_matrix(socket.assigns.matrices, socket.assigns.selected_matrix_id)
    frame_mbeats = matrix.chord_matrix.frame_mbeats

    sample_context =
      SampleContext.new!(%{
        bpm: performance.bpm,
        time_signature: performance.time_signature,
        frame_mbeats: frame_mbeats
      })

    total_mbeats = detail_total_mbeats(frames, duration_ms, sample_context)
    color_map = note_color_map(frames)
    bend_range = value_range(frames)

    socket
    |> assign(:note_matrix, build_note_matrix(frames, color_map, total_mbeats))
    |> assign(:note_matrix_grid, note_matrix_grid_model(sample_context, total_mbeats))
    |> assign(
      :pressure_chart,
      build_mpe_chart(frames, :pressure, {0, 127}, color_map, total_mbeats)
    )
    |> assign(:slide_chart, build_mpe_chart(frames, :slide, {0, 127}, color_map, total_mbeats))
    |> assign(:bend_chart, build_mpe_chart(frames, :bend, bend_range, color_map, total_mbeats))
    |> assign(:pressure_axis, pressure_slide_axis())
    |> assign(:slide_axis, pressure_slide_axis())
    |> assign(:bend_axis, bend_axis(bend_range))
    |> assign(:chart_grid, chart_grid_model(sample_context, total_mbeats))
  end

  defp assign_detail_mpe_data(socket, _performance), do: clear_detail_mpe_data(socket)

  defp clear_detail_mpe_data(socket) do
    socket
    |> assign(:note_matrix, [])
    |> assign(:note_matrix_grid, %{subbeat_pcts: [], beat_pcts: [], bar_pcts: []})
    |> assign(:pressure_chart, [])
    |> assign(:slide_chart, [])
    |> assign(:bend_chart, [])
    |> assign(:pressure_axis, pressure_slide_axis())
    |> assign(:slide_axis, pressure_slide_axis())
    |> assign(:bend_axis, bend_axis({-1.0, 1.0}))
    |> assign(:chart_grid, %{subbeat_xs: [], beat_xs: [], bar_xs: []})
  end

  defp nonconforming_expectation_maps_by_matrix_id(matrix_records) when is_list(matrix_records) do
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

  defp ensure_selected_pad_in_bounds(record, row, column) do
    with :ok <- ensure_row_in_bounds(record, row),
         :ok <- ensure_column_in_bounds(record, column) do
      :ok
    end
  end

  defp ensure_row_in_bounds(record, row) do
    if row >= 0 and row < record.chord_matrix.number_rows, do: :ok, else: {:error, :invalid_row}
  end

  defp ensure_column_in_bounds(record, column) do
    if column >= 0 and column < record.chord_matrix.number_columns,
      do: :ok,
      else: {:error, :invalid_column}
  end

  defp pad_cell_classes(selected?, assigned?) do
    [
      "relative aspect-square w-full overflow-hidden rounded-sm border px-1.5 py-1 text-left outline-none",
      "transition-[background-color,border-color,color,box-shadow,transform] duration-200 ease-out",
      "focus-visible:ring-2 focus-visible:ring-offset-0 focus-visible:[--tw-ring-color:var(--cm-pad-focus-ring)]",
      if(assigned?,
        do:
          if(selected?,
            do:
              "[border-color:var(--cm-pad-assigned-border)] [background-color:var(--cm-pad-assigned-bg)] [color:var(--cm-pad-assigned-text)] [box-shadow:var(--cm-pad-assigned-shadow)]",
            else:
              "[border-color:var(--cm-pad-assigned-border)] [background-color:var(--cm-pad-assigned-bg)] [color:var(--cm-pad-assigned-text)] hover:[border-color:var(--cm-pad-assigned-border-hover)] hover:[background-color:var(--cm-pad-assigned-bg-hover)] [box-shadow:var(--cm-pad-assigned-shadow)]"
          ),
        else:
          if(selected?,
            do:
              "[border-color:var(--cm-pad-unassigned-border)] [background-color:var(--cm-pad-unassigned-bg)] [color:var(--cm-pad-unassigned-text)] [box-shadow:var(--cm-pad-unassigned-shadow)]",
            else:
              "[border-color:var(--cm-pad-unassigned-border)] [background-color:var(--cm-pad-unassigned-bg)] [color:var(--cm-pad-unassigned-text)] hover:[border-color:var(--cm-pad-unassigned-border-hover)] hover:[background-color:var(--cm-pad-unassigned-bg-hover)] [box-shadow:var(--cm-pad-unassigned-shadow)]"
          )
      ),
      if(selected?,
        do:
          "border-2 border-sky-300/90 bg-sky-500/25 text-sky-100 hover:border-sky-300/90 hover:bg-sky-500/25 hover:text-sky-100 [box-shadow:0_0_0_1px_rgba(56,189,248,0.35)]",
        else: ""
      )
    ]
  end

  defp row_header_classes(selected?, accepted?) do
    [
      "relative flex h-full w-full items-center justify-center rounded-sm border font-mono text-[10px] transition-colors duration-150",
      if(selected?,
        do: "border-sky-300/90 bg-sky-500/25 text-sky-100",
        else:
          if(accepted?,
            do: "border-zinc-700/80 bg-zinc-900/70 text-zinc-300 hover:border-zinc-500",
            else: "border-zinc-700/80 bg-zinc-900/70 text-zinc-400 hover:border-zinc-500"
          )
      )
    ]
  end

  defp column_header_classes(selected?, accepted?) do
    [
      "relative flex aspect-square w-full items-center justify-center rounded-sm border font-mono text-[10px] transition-colors duration-150",
      if(selected?,
        do: "border-sky-300/90 bg-sky-500/25 text-sky-100",
        else:
          if(accepted?,
            do: "border-zinc-700/80 bg-zinc-900/70 text-zinc-300 hover:border-zinc-500",
            else: "border-zinc-700/80 bg-zinc-900/70 text-zinc-400 hover:border-zinc-500"
          )
      )
    ]
  end

  defp adjust_selection_after_insert(socket, operation, index, record) do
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
    |> assign(:selected_row, clamp_index(new_selected_row, record.chord_matrix.number_rows))
    |> assign(
      :selected_column,
      clamp_index(new_selected_column, record.chord_matrix.number_columns)
    )
    |> assign(
      :selected_pad,
      shift_selected_pad(socket.assigns.selected_pad, operation, index, record)
    )
  end

  defp adjust_selection_after_remove(socket, axis, removed_index, record) do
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
    |> assign(:selected_row, new_selected_row)
    |> assign(:selected_column, new_selected_column)
    |> assign(
      :selected_pad,
      shift_selected_pad_on_remove(socket.assigns.selected_pad, axis, removed_index, record)
    )
  end

  defp shift_selected_index(nil, _insertion_index, _mode), do: nil

  defp shift_selected_index(index, insertion_index, :before) when is_integer(index) do
    if index >= insertion_index, do: index + 1, else: index
  end

  defp clamp_index(nil, _max), do: nil
  defp clamp_index(_index, max) when max <= 0, do: nil

  defp clamp_index(index, max) when is_integer(index) do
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

  defp clamp_pad(nil, _record), do: nil

  defp clamp_pad({row, column}, %{chord_matrix: chord_matrix}) do
    cond do
      chord_matrix.number_rows <= 0 or chord_matrix.number_columns <= 0 -> nil
      row < 0 or column < 0 -> nil
      row >= chord_matrix.number_rows or column >= chord_matrix.number_columns -> nil
      true -> {row, column}
    end
  end

  defp count_assignments_in_row(record, row_index) do
    record.chord_matrix.assignments
    |> Map.keys()
    |> Enum.count(fn {row, _column} -> row == row_index end)
  end

  defp count_assignments_in_column(record, column_index) do
    record.chord_matrix.assignments
    |> Map.keys()
    |> Enum.count(fn {_row, column} -> column == column_index end)
  end

  defp matrix_assigned_pad_count(record) do
    record.chord_matrix.assignments
    |> map_size()
  end

  defp detail_total_mbeats(frames, duration_ms, %SampleContext{} = sample_context) do
    mbeat_by_duration = SampleContext.ms_to_mbeats(sample_context, duration_ms)
    mbeat_by_frames = frames |> List.last() |> then(&if(&1, do: &1.at_mbeat, else: 0))
    max(max(mbeat_by_duration, mbeat_by_frames), 1)
  end

  defp chart_grid_model(%SampleContext{} = sample_context, total_mbeats) do
    width = 600
    mbeats_per_bar = SampleContext.mbeats_per_bar(sample_context)
    mbeats_per_beat = SampleContext.mbeats_per_beat(sample_context)
    mbeats_per_subbeat = max(div(mbeats_per_beat, 4), 1)
    total_mbeats = max(total_mbeats, 1)

    %{
      subbeat_xs: chart_grid_xs(total_mbeats, mbeats_per_subbeat, width),
      beat_xs: chart_grid_xs(total_mbeats, mbeats_per_beat, width),
      bar_xs: chart_grid_xs(total_mbeats, mbeats_per_bar, width)
    }
  end

  defp note_matrix_grid_model(%SampleContext{} = sample_context, total_mbeats) do
    mbeats_per_bar = SampleContext.mbeats_per_bar(sample_context)
    mbeats_per_beat = SampleContext.mbeats_per_beat(sample_context)
    mbeats_per_subbeat = max(div(mbeats_per_beat, 4), 1)
    total_mbeats = max(total_mbeats, 1)

    %{
      subbeat_pcts: timeline_pct_marks(total_mbeats, mbeats_per_subbeat),
      beat_pcts: timeline_pct_marks(total_mbeats, mbeats_per_beat),
      bar_pcts: timeline_pct_marks(total_mbeats, mbeats_per_bar)
    }
  end

  defp timeline_pct_marks(total_mbeats, step) do
    0..total_mbeats//step
    |> Enum.map(fn mbeat -> Float.round(mbeat / total_mbeats * 100, 3) end)
  end

  defp chart_grid_xs(total_mbeats, step, width) do
    0..total_mbeats//step
    |> Enum.map(fn mbeat -> Float.round(mbeat / total_mbeats * width, 2) end)
  end

  defp build_mpe_chart(frames, value_key, {min_v, max_v}, color_map, total_mbeats) do
    total_mbeats = max(total_mbeats, 1)

    frames
    |> Enum.flat_map(fn frame ->
      x = max(frame.at_mbeat, 0) / total_mbeats * 600

      Enum.map(frame.notes, fn note -> {note_series_key(note), x, Map.fetch!(note, value_key)} end)
    end)
    |> Enum.group_by(fn {series_key, _x, _value} -> series_key end, fn {_series_key, x, value} ->
      {x, value}
    end)
    |> Enum.map(fn {series_key, points} ->
      %{
        series_key: series_key,
        color: Map.fetch!(color_map, series_key),
        points: chart_points(points, min_v, max_v)
      }
    end)
    |> Enum.sort_by(& &1.series_key)
  end

  defp note_color_map(frames) do
    frames
    |> Enum.flat_map(& &1.notes)
    |> Enum.uniq_by(&note_series_key/1)
    |> Enum.sort_by(&note_series_key/1)
    |> Enum.with_index()
    |> Map.new(fn {note, index} ->
      {note_series_key(note), Enum.at(@mpe_chart_colors, rem(index, length(@mpe_chart_colors)))}
    end)
  end

  defp build_note_matrix(frames, color_map, total_mbeats) do
    total_mbeats = max(total_mbeats, 1)

    segments =
      frames
      |> Enum.flat_map(fn frame -> Enum.map(frame.notes, &{&1, frame.at_mbeat}) end)
      |> Enum.group_by(fn {note, _at_mbeat} -> note_series_key(note) end)
      |> Enum.flat_map(fn {series_key, entries} ->
        {_channel, midi_note_number} = series_channel_note(series_key)
        sorted_entries = Enum.sort_by(entries, fn {_note, at_mbeat} -> at_mbeat end)

        sorted_entries
        |> lifecycle_segments(total_mbeats)
        |> Enum.map(fn %{
                         start_mbeat: start_mbeat,
                         end_mbeat: end_mbeat,
                         label: label,
                         note_on_velocity: note_on_velocity,
                         note_off_velocity: note_off_velocity
                       } ->
          left_pct = start_mbeat / total_mbeats * 100
          width_pct = max((end_mbeat - start_mbeat) / total_mbeats * 100, 0.5)
          mpe_overlay = segment_mpe_overlay(sorted_entries, start_mbeat, end_mbeat)
          segment_color = Map.fetch!(color_map, series_key)

          style =
            "left: #{Float.round(left_pct * 1.0, 2)}%; width: #{Float.round(width_pct * 1.0, 2)}%; background-color: #{segment_color};"

          %{
            style: style,
            midi_note: midi_note_number,
            label: label,
            mpe: mpe_overlay,
            note_on_velocity: note_on_velocity,
            note_off_velocity: note_off_velocity,
            note_on_marker_style: velocity_marker_style(segment_color, note_on_velocity),
            note_off_marker_style: velocity_marker_style(segment_color, note_off_velocity)
          }
        end)
      end)

    case segments do
      [] ->
        []

      _ ->
        rows_by_note = Enum.group_by(segments, & &1.midi_note)
        {min_note, max_note} = rows_by_note |> Map.keys() |> Enum.min_max()

        for note_number <- max_note..min_note//-1 do
          case Map.get(rows_by_note, note_number) do
            nil ->
              {note_name, octave} = PerformanceAssembler.note_name(note_number)
              %{midi_note: note_number, label: "#{note_name}#{octave}", segments: []}

            note_segments ->
              %{
                midi_note: note_number,
                label: note_segments |> hd() |> Map.fetch!(:label),
                segments:
                  Enum.map(note_segments, fn segment ->
                    %{
                      style: segment.style,
                      mpe: segment.mpe,
                      note_on_velocity: Map.get(segment, :note_on_velocity, 0),
                      note_off_velocity: Map.get(segment, :note_off_velocity, 0),
                      note_on_marker_style:
                        Map.get(
                          segment,
                          :note_on_marker_style,
                          "background-color: rgba(255, 255, 255, 0.7);"
                        ),
                      note_off_marker_style:
                        Map.get(
                          segment,
                          :note_off_marker_style,
                          "background-color: rgba(255, 255, 255, 0.7);"
                        )
                    }
                  end)
              }
          end
        end
    end
  end

  defp segment_mpe_overlay(entries, start_mbeat, end_mbeat) do
    duration = max(end_mbeat - start_mbeat, 1)

    samples =
      entries
      |> Enum.filter(fn {_note, at_mbeat} -> at_mbeat >= start_mbeat and at_mbeat <= end_mbeat end)
      |> Enum.map(fn {note, at_mbeat} ->
        %{
          at: at_mbeat,
          pressure: numeric_note_value(note, :pressure, 0),
          slide: numeric_note_value(note, :slide, 0),
          bend: numeric_note_value(note, :bend, 0)
        }
      end)

    %{
      pressure_points: segment_curve_points(samples, start_mbeat, duration, :pressure, {0, 127}, {4, 30}),
      slide_points: segment_curve_points(samples, start_mbeat, duration, :slide, {0, 127}, {36, 62}),
      bend_points: segment_curve_points(samples, start_mbeat, duration, :bend, {-1, 1}, {68, 96}),
      bend_baseline: 82
    }
  end

  defp segment_curve_points([], _start_mbeat, _duration, _key, _domain, {band_top, band_bottom}) do
    y = Float.round((band_top + band_bottom) / 2 * 1.0, 2)
    "0.0,#{y} 100.0,#{y}"
  end

  defp segment_curve_points(samples, start_mbeat, duration, key, {domain_min, domain_max}, {band_top, band_bottom}) do
    points =
      samples
      |> Enum.map(fn sample ->
        x = (sample.at - start_mbeat) / duration * 100
        y = normalize_to_band(Map.get(sample, key, 0), domain_min, domain_max, band_top, band_bottom)
        {Float.round(x * 1.0, 2), Float.round(y * 1.0, 2)}
      end)
      |> Enum.sort_by(fn {x, _y} -> x end)

    points =
      case points do
        [] ->
          []

        [{_x, y}] ->
          [{0.0, y}, {100.0, y}]

        many ->
          many
      end

    Enum.map_join(points, " ", fn {x, y} -> "#{x},#{y}" end)
  end

  defp normalize_to_band(value, domain_min, domain_max, band_top, band_bottom) do
    clamped = min(max(value, domain_min), domain_max)
    ratio = (clamped - domain_min) / max(domain_max - domain_min, 0.0001)
    band_bottom - ratio * (band_bottom - band_top)
  end

  defp numeric_note_value(note, key, default) do
    case Map.get(note, key, default) do
      value when is_integer(value) -> value * 1.0
      value when is_float(value) -> value
      _ -> default * 1.0
    end
  end

  defp lifecycle_segments(entries, total_mbeats) do
    {segments, open_segment} =
      entries
      |> Enum.sort_by(fn {_note, at_mbeat} -> at_mbeat end)
      |> Enum.reduce({[], nil}, fn {note, at_mbeat}, {acc, open} ->
        label = note_label(note)
        note_on_velocity = note_matrix_note_on_velocity(note)

        cond do
          note.note_on and is_nil(open) ->
            {acc,
             %{
               start_mbeat: at_mbeat,
               label: label,
               note_on_velocity: note_on_velocity,
               note_off_velocity: 0
             }}

          note.note_on and not is_nil(open) ->
            closed =
              open
              |> Map.put(:end_mbeat, at_mbeat)
              |> Map.put(:note_off_velocity, 0)

            {[closed | acc],
             %{
               start_mbeat: at_mbeat,
               label: label,
               note_on_velocity: note_on_velocity,
               note_off_velocity: 0
             }}

          note.note_off and not is_nil(open) ->
            closed =
              open
              |> Map.put(:end_mbeat, at_mbeat)
              |> Map.put(:note_off_velocity, note_matrix_note_off_velocity(note))

            {[closed | acc], nil}

          true ->
            {acc, open}
        end
      end)

    segments =
      if is_nil(open_segment),
        do: segments,
        else: [open_segment |> Map.put(:end_mbeat, total_mbeats) |> Map.put(:note_off_velocity, 0) | segments]

    segments
    |> Enum.reverse()
    |> Enum.filter(fn segment -> segment.end_mbeat >= segment.start_mbeat end)
  end

  defp note_matrix_note_on_velocity(note) do
    note
    |> Map.get(:note_on_velocity, 0)
    |> clamp_midi_u7()
  end

  defp note_matrix_note_off_velocity(note) do
    note
    |> Map.get(:note_off_velocity, 0)
    |> clamp_midi_u7()
  end

  defp clamp_midi_u7(value) when is_integer(value), do: min(max(value, 0), 127)
  defp clamp_midi_u7(value) when is_float(value), do: value |> round() |> clamp_midi_u7()
  defp clamp_midi_u7(_value), do: 0

  defp velocity_marker_style(base_color, velocity) do
    ratio = clamp_midi_u7(velocity) / 127
    alpha = Float.round(0.35 + ratio * 0.6, 2)
    "background-color: #{color_with_alpha(base_color, alpha)};"
  end

  defp color_with_alpha(base_color, alpha) when is_binary(base_color) do
    case parse_hex_color(base_color) do
      {red, green, blue} -> "rgba(#{red}, #{green}, #{blue}, #{alpha})"
      :error -> "rgba(255, 255, 255, #{alpha})"
    end
  end

  defp parse_hex_color("#" <> hex) when byte_size(hex) == 6 do
    with {red, ""} <- Integer.parse(String.slice(hex, 0, 2), 16),
         {green, ""} <- Integer.parse(String.slice(hex, 2, 2), 16),
         {blue, ""} <- Integer.parse(String.slice(hex, 4, 2), 16) do
      {red, green, blue}
    else
      _ -> :error
    end
  end

  defp parse_hex_color(_color), do: :error

  defp note_label(note) do
    cond do
      is_atom(Map.get(note, :note_name)) and is_integer(Map.get(note, :octave)) ->
        "#{Map.get(note, :note_name)}#{Map.get(note, :octave)}"

      is_integer(Map.get(note, :midi_note)) ->
        {note_name, octave} = PerformanceAssembler.note_name(Map.get(note, :midi_note))
        "#{note_name}#{octave}"

      true ->
        "note"
    end
  end

  defp series_channel_note({channel, note, _note_instance_id}), do: {channel, note}

  defp note_series_key(note) do
    {Map.get(note, :channel, -1), Map.get(note, :midi_note, 0),
     Map.get(note, :note_instance_id, 0)}
  end

  defp chart_points(points, min_v, max_v) do
    range = max(max_v - min_v, 0.0001)

    points
    |> Enum.sort_by(fn {x, _value} -> x end)
    |> Enum.map_join(" ", fn {x, value} ->
      y = @mpe_chart_height - (value - min_v) / range * @mpe_chart_height
      "#{Float.round(x * 1.0, 1)},#{Float.round(y * 1.0, 1)}"
    end)
  end

  defp pressure_slide_axis do
    %{
      min: 0,
      max: 127,
      ticks: [
        %{value: 0, label: "0"},
        %{value: 32, label: "32"},
        %{value: 64, label: "64"},
        %{value: 96, label: "96"},
        %{value: 127, label: "127"}
      ]
    }
  end

  defp bend_axis({min_v, max_v}) do
    steps = 4

    ticks =
      for step_index <- 0..steps do
        value = min_v + (max_v - min_v) * (step_index / steps)
        %{value: value, label: format_bend_tick(value)}
      end

    %{min: min_v, max: max_v, ticks: ticks}
  end

  defp value_range(frames) do
    values = for frame <- frames, note <- frame.notes, do: note.bend

    case Enum.min_max(values) do
      {same, same} -> {same - 0.0001, same + 0.0001}
      {min_v, max_v} -> {min_v, max_v}
    end
  end

  defp format_bend_tick(value) when is_number(value) do
    value
    |> Float.round(4)
    |> :erlang.float_to_binary(decimals: 4)
    |> String.replace(~r/0+$/, "")
    |> String.replace(~r/\.$/, "")
  end

  attr :id, :string, default: nil
  attr :type, :string, default: "button"
  attr :class, :string, default: nil
  attr :rest, :global
  slot :inner_block, required: true

  defp white_action_button(assigns) do
    ~H"""
    <button
      id={@id}
      type={@type}
      class={[
        "rounded-sm border border-zinc-200 bg-white px-3 py-1.5 font-mono text-xs text-zinc-950 shadow-sm transition-all duration-150 hover:-translate-y-px hover:border-zinc-300 hover:bg-zinc-100 active:translate-y-0 active:bg-zinc-200",
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :id, :string, default: nil
  attr :type, :string, default: "button"
  attr :class, :string, default: nil
  attr :rest, :global

  defp small_white_table_button(assigns) do
    ~H"""
    <button
      id={@id}
      type={@type}
      class={[
        "inline-flex items-center gap-1 rounded-sm border border-zinc-200 bg-white px-2 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-950 shadow-sm transition-all duration-150 hover:-translate-y-px hover:border-zinc-300 hover:bg-zinc-100 active:translate-y-0 active:bg-zinc-200",
        @class
      ]}
      {@rest}
    >
      <.icon name="hero-table-cells" class="size-3" />
      <span>Table</span>
    </button>
    """
  end

  attr :note_matrix, :list, required: true
  attr :keyboard_source, :string, required: true
  attr :grid, :map, required: true
  attr :chart_grid, :map, required: true
  attr :pressure_chart, :list, required: true
  attr :slide_chart, :list, required: true
  attr :bend_chart, :list, required: true

  defp note_matrix_keyboard_overview(assigns) do
    ~H"""
    <% rows = piano_roll_rows(@note_matrix) %>
    <% note_legend = piano_roll_note_legend(@note_matrix) %>

    <div
      id="group-note-matrix-overview"
      class="rounded-sm border border-indigo-300/25 bg-zinc-950/65 p-2"
    >
      <div class="mb-1 flex items-center justify-between gap-2">
        <div class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">
          MPE Piano Roll (A0-C8)
        </div>
        <div class="flex flex-wrap items-center justify-end gap-1.5">
          <p :if={@note_matrix == []} class="font-mono text-[10px] text-zinc-500">
            Play a pad to draw notes
          </p>
          <span
            :if={piano_roll_chord_name(@keyboard_source)}
            class="inline-flex items-center rounded-sm border border-cyan-500/45 bg-cyan-950/30 px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide text-cyan-100"
          >
            {piano_roll_chord_name(@keyboard_source)}
          </span>
          <div
            :for={entry <- note_legend}
            class="inline-flex items-center gap-1 rounded-sm border border-zinc-700/80 bg-zinc-900/80 px-1.5 py-0.5"
          >
            <span
              class="inline-block h-2.5 w-2.5 rounded-[2px] border border-zinc-500/80"
              style={"background-color: #{entry.color};"}
            ></span>
            <span class="font-mono text-[9px] text-zinc-300">{entry.label}</span>
          </div>
        </div>
      </div>

      <div
        id="group-note-matrix-scroll"
        class="rounded-sm border border-zinc-700/70"
      >
        <div class="flex items-stretch gap-2 bg-zinc-900/70 p-1.5">
          <div class="w-16 shrink-0 rounded-sm border border-zinc-700/70 bg-zinc-950/70 py-1.5">
            <div
              :for={row <- rows}
              data-piano-roll-row="true"
              data-midi={row.midi_note}
              class={[
                "relative flex h-1.5 items-center border-b border-zinc-700/40 px-1 last:border-0",
                piano_roll_white_key?(row.midi_note) && "bg-zinc-100 text-zinc-900",
                piano_roll_black_key?(row.midi_note) && "bg-zinc-950 text-zinc-200"
              ]}
              style={keyboard_note_row_style(row)}
            >
              <span
                :if={piano_roll_black_key?(row.midi_note)}
                class="pointer-events-none absolute inset-y-0 left-0 w-1 rounded-r-sm bg-zinc-800"
              ></span>
              <span
                :if={piano_roll_row_active?(row)}
                class="pointer-events-none absolute inset-y-0 left-0 w-1 rounded-r-sm"
                style={"background-color: #{note_row_color(row)};"}
              ></span>
              <span class="relative z-10 truncate font-mono text-[7px] uppercase leading-none">
                {piano_roll_key_label(row)}
              </span>
            </div>
          </div>

          <div class="relative flex-1 py-1.5">
            <div
              :for={x <- @grid.subbeat_pcts}
              class="pointer-events-none absolute inset-y-0 z-0 w-px bg-zinc-700/30"
              style={"left: #{x}%;"}
            >
            </div>
            <div
              :for={x <- @grid.beat_pcts}
              class="pointer-events-none absolute inset-y-0 z-0 w-px bg-zinc-500/40"
              style={"left: #{x}%;"}
            >
            </div>
            <div
              :for={x <- @grid.bar_pcts}
              class="pointer-events-none absolute inset-y-0 z-0 w-[1.5px] bg-zinc-200/50"
              style={"left: #{x}%;"}
            >
            </div>

            <div
              :for={{row, index} <- Enum.with_index(rows)}
              data-piano-roll-row="true"
              data-piano-roll-target="matrix"
              data-midi={row.midi_note}
              class={[
                "relative z-10 flex h-1.5 items-center border-b border-zinc-700/50 last:border-0",
                rem(index, 2) == 0 && "bg-zinc-900/60"
              ]}
            >
              <div
                :for={segment <- row.segments}
                class="absolute inset-y-0 z-20 overflow-visible opacity-95"
                style={segment.style}
              >
                <span
                  class="pointer-events-none absolute -top-3 left-0 z-30 flex min-w-4 -translate-x-1/2 items-center justify-center rounded-full border border-white/40 px-1 text-[6px] font-bold leading-none text-zinc-950"
                  style={segment.note_on_marker_style}
                >
                  {segment.note_on_velocity}
                </span>
                <span
                  class="pointer-events-none absolute -top-3 right-0 z-30 flex min-w-4 translate-x-1/2 items-center justify-center rounded-full border border-white/40 px-1 text-[6px] font-bold leading-none text-zinc-950"
                  style={segment.note_off_marker_style}
                >
                  {segment.note_off_velocity}
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="space-y-1">
        <%= for {label, chart} <- [
              {"Pressure", @pressure_chart},
              {"Slide", @slide_chart},
              {"Bend", @bend_chart}
            ] do %>
          <div class="rounded-sm border border-zinc-700/70 bg-zinc-900/60">
            <div class="flex items-stretch gap-2 bg-zinc-900/70 p-1.5">
              <div class="flex w-16 shrink-0 items-center justify-start rounded-sm border border-zinc-700/70 bg-zinc-950/70 px-2 font-mono text-[10px] uppercase tracking-wide text-zinc-300">
                {label}
              </div>

              <svg
                viewBox={"0 0 600 #{mpe_chart_height()}"}
                preserveAspectRatio="none"
                class="h-[84px] w-full flex-1 bg-zinc-950/70"
              >
                <line
                  :for={x <- @chart_grid.subbeat_xs}
                  x1={x}
                  y1="0"
                  x2={x}
                  y2={mpe_chart_height()}
                  stroke="var(--ui-chart-x-gridline-color)"
                  stroke-opacity="var(--ui-chart-x-gridline-opacity)"
                  stroke-width="var(--ui-chart-x-gridline-width)"
                />
                <line
                  :for={x <- @chart_grid.beat_xs}
                  x1={x}
                  y1="0"
                  x2={x}
                  y2={mpe_chart_height()}
                  stroke="var(--ui-chart-x-beat-gridline-color)"
                  stroke-opacity="var(--ui-chart-x-beat-gridline-opacity)"
                  stroke-width="var(--ui-chart-x-beat-gridline-width)"
                />
                <line
                  :for={x <- @chart_grid.bar_xs}
                  x1={x}
                  y1="0"
                  x2={x}
                  y2={mpe_chart_height()}
                  stroke="var(--ui-chart-x-bar-gridline-color)"
                  stroke-opacity="var(--ui-chart-x-bar-gridline-opacity)"
                  stroke-width="var(--ui-chart-x-bar-gridline-width)"
                />

                <line
                  :if={label == "Bend"}
                  x1="0"
                  y1={mpe_chart_height() / 2}
                  x2="600"
                  y2={mpe_chart_height() / 2}
                  stroke="var(--ui-piano-roll-bend-baseline)"
                  stroke-width="0.9"
                />

                <polyline
                  :for={series <- chart}
                  points={series.points}
                  fill="none"
                  stroke={series.color}
                  stroke-opacity="var(--ui-piano-roll-curve-opacity)"
                  stroke-width="var(--ui-piano-roll-curve-width)"
                  stroke-linejoin="round"
                  stroke-linecap="round"
                />
              </svg>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp piano_roll_note_legend(note_matrix) when is_list(note_matrix) do
    note_matrix
    |> Enum.filter(fn row -> is_list(Map.get(row, :segments)) and Map.get(row, :segments) != [] end)
    |> Enum.map(fn row ->
      %{
        label: Map.get(row, :label, "note"),
        color: note_row_color(row)
      }
    end)
  end

  defp note_row_color(row) do
    case row |> Map.get(:segments, []) |> List.first() do
      %{style: style} -> extract_background_color(style)
      _ -> "#9ca3af"
    end
  end

  defp piano_roll_row_active?(%{segments: segments}) when is_list(segments), do: segments != []
  defp piano_roll_row_active?(_row), do: false

  defp keyboard_note_row_style(row) do
    if piano_roll_row_active?(row) do
      color = note_row_color(row)
      "box-shadow: inset 0 0 0 1px #{color}; background-image: linear-gradient(90deg, #{color}2E 0%, transparent 58%);"
    else
      nil
    end
  end

  defp extract_background_color(style) when is_binary(style) do
    case Regex.run(~r/background-color:\s*([^;]+);/, style, capture: :all_but_first) do
      [color] -> String.trim(color)
      _ -> "#9ca3af"
    end
  end

  defp extract_background_color(_style), do: "#9ca3af"

  defp piano_roll_rows(note_matrix) when is_list(note_matrix) do
    rows_by_note = Map.new(note_matrix, fn row -> {Map.get(row, :midi_note), row} end)

    for midi_note <- 108..21//-1 do
      case Map.get(rows_by_note, midi_note) do
        nil ->
          {note_name, octave} = PerformanceAssembler.note_name(midi_note)
          %{midi_note: midi_note, label: "#{note_name}#{octave}", segments: []}

        row ->
          row
      end
    end
  end

  defp piano_roll_white_key?(midi_note) when is_integer(midi_note), do: not piano_roll_black_key?(midi_note)
  defp piano_roll_white_key?(_), do: false

  defp piano_roll_black_key?(midi_note) when is_integer(midi_note), do: rem(midi_note, 12) in [1, 3, 6, 8, 10]
  defp piano_roll_black_key?(_), do: false

  defp piano_roll_key_label(%{midi_note: midi_note, label: label}) when is_integer(midi_note) do
    show_label? = rem(midi_note, 12) == 0 or midi_note in [21, 108]
    if(show_label?, do: label, else: "")
  end

  defp piano_roll_key_label(_row), do: ""

  defp piano_roll_chord_name(source) when is_binary(source) do
    case String.trim(source) do
      "Selected pad: " <> chord_name ->
        trimmed = String.trim(chord_name)
        if(trimmed == "", do: nil, else: trimmed)

      _ ->
        nil
    end
  end

  defp piano_roll_chord_name(_source), do: nil

  defp mpe_chart_height, do: @mpe_chart_height

  defp delete_samples(samples) do
    Enum.reduce_while(samples, :ok, fn sample, :ok ->
      case SampleDb.delete_sample(sample.id) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end
end
