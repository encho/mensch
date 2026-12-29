defmodule MenschWeb.ChordMatrix.GroupLive do
  use MenschWeb, :live_view

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.ChordMatrixPadPlayer
  alias Mensch.ChordProgressions
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordProgression
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.ChordSpec.Parameters, as: ChordSpecParameters
  alias Mensch.Harmony.Progression.Middleware.AppendChord
  alias Mensch.Harmony.Progression.Middleware.AppendScaleGeneratedChords
  alias Mensch.Harmony.Progression.Middleware.DeleteChordsFromProgression
  alias Mensch.Harmony.Progression.Middleware.EnsureBassAscending
  alias Mensch.Harmony.Progression.Middleware.ReorderChordProgression
  alias Mensch.Harmony.Progression.Middleware.TransposeAll
  alias Mensch.Harmony.Resolver
  alias Mensch.PerformanceAssembler
  alias Mensch.Scale
  alias Mensch.Scale.ScaleRegistry
  alias Mensch.SampleContext
  alias Mensch.SampleBlueprint
  alias Mensch.SampleDb
  alias MenschWeb.ChordMatrix.GroupLive.NoteMatrix

  import MenschWeb.ChordMatrix.GroupLive.Components
  import MenschWeb.ChordMatrix.GroupLive.Assignment
  import MenschWeb.ChordMatrix.GroupLive.BoardState
  import MenschWeb.ChordMatrix.GroupLive.Forms
  import MenschWeb.ChordMatrix.GroupLive.MatrixOps
  import MenschWeb.ChordMatrix.GroupLive.Overrides
  import MenschWeb.ChordMatrix.GroupLive.PageData
  import MenschWeb.ChordMatrix.GroupLive.PresetHelpers
  import MenschWeb.ChordMatrix.GroupLive.Selection
  import MenschWeb.ChordMatrix.GroupLive.UiState

  @default_rows 2
  @default_columns 8
  @specify_progression_transform_ids [
    "ensure_bass_ascending",
    "transpose_all",
    "reorder_chord_progression",
    "delete_chords_from_progression",
    "append_chord",
    "append_scale_generated_chords"
  ]
  @pitch_classes [
    :c,
    :c_sharp,
    :d,
    :d_sharp,
    :e,
    :f,
    :f_sharp,
    :g,
    :g_sharp,
    :a,
    :a_sharp,
    :b,
    :d_flat,
    :e_flat,
    :g_flat,
    :a_flat,
    :b_flat
  ]
  @pitch_class_from_param Map.new(@pitch_classes, fn pitch_class ->
                            {Atom.to_string(pitch_class), pitch_class}
                          end)
  @shape_order [:triad, :seventh, :ninth, :eleventh, :thirteenth, :add6, :six_nine]
  @pad_chord_quality_tiles [
    %{value: "maj", label: "Maj", position: "col-start-1 row-start-1"},
    %{value: "maj6", label: "6", position: "col-start-1 row-start-2"},
    %{value: "maj7", label: "Maj7", position: "col-start-1 row-start-3"},
    %{value: "maj9", label: "Maj9", position: "col-start-1 row-start-4"},
    %{value: "maj11", label: "Maj11", position: "col-start-1 row-start-5"},
    %{value: "six_nine", label: "6/9", position: "col-start-1 row-start-6"},
    %{value: "min", label: "Min", position: "col-start-2 row-start-1"},
    %{value: "min6", label: "Min6", position: "col-start-2 row-start-2"},
    %{value: "min7", label: "Min7", position: "col-start-2 row-start-3"},
    %{value: "min9", label: "Min9", position: "col-start-2 row-start-4"},
    %{value: "min11", label: "Min11", position: "col-start-2 row-start-5"},
    %{value: "min7_add11", label: "m7+11", position: "col-start-2 row-start-6"},
    %{value: "dom7", label: "Dom7", position: "col-start-3 row-start-1"},
    %{value: "dom9", label: "Dom9", position: "col-start-3 row-start-2"},
    %{value: "dom13", label: "Dom13", position: "col-start-3 row-start-3"},
    %{value: "add9", label: "Add9", position: "col-start-3 row-start-4"},
    %{value: "sus2", label: "Sus2", position: "col-start-4 row-start-1"},
    %{value: "sus4", label: "Sus4", position: "col-start-4 row-start-2"},
    %{value: "dim", label: "Dim", position: "col-start-5 row-start-1"},
    %{value: "half_dim", label: "m7b5", position: "col-start-5 row-start-2"},
    %{value: "dim7", label: "Dim7", position: "col-start-5 row-start-3"},
    %{value: "aug", label: "Aug", position: "col-start-5 row-start-4"}
  ]
  @impl true
  def mount(_params, _session, socket) do
    new_preset_machine_settings =
      normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})

    {:ok,
     socket
     |> assign(:midi_status, Mensch.Midi.Connection.status())
     |> assign(:scale_families, ScaleRegistry.all())
     |> assign(:chord_strategies, Scale.chord_strategy_options())
     |> assign(:group, nil)
     |> assign(:active_set_id, nil)
     |> assign(:active_preset_set_id, nil)
     |> assign(:sets_with_matrices, [])
     |> assign(:preset_sets_with_presets, [])
     |> assign(:matrix_records_by_id, %{})
     |> assign(:matrices, [])
     |> assign(:samples, [])
     |> assign(:samples_by_cell, %{})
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
     |> assign(:preset_pad_context_set_id, nil)
     |> assign(:show_preset_pad_color_options, false)
     |> assign(:show_matrix_pad_context_menu, false)
     |> assign(:matrix_pad_context_menu_x, 0)
     |> assign(:matrix_pad_context_menu_y, 0)
     |> assign(:matrix_pad_context_matrix_id, nil)
     |> assign(:copied_matrix_id, nil)
     |> assign(:copied_preset_id, nil)
     |> assign(:copied_preset_set_id, nil)
     |> assign(:show_edit_matrix_name_modal, false)
     |> assign(:editing_matrix_name_id, nil)
     |> assign(:edit_matrix_name_form, edit_matrix_name_form("", ""))
     |> assign(:show_edit_set_modal, false)
     |> assign(:editing_set_id, nil)
     |> assign(
       :edit_set_form,
       to_form(%{"set_id" => "", "name" => "", "description" => ""}, as: :set)
     )
     |> assign(:show_delete_matrix_modal, false)
     |> assign(:pending_delete_matrix_id, nil)
     |> assign(:show_delete_set_modal, false)
     |> assign(:pending_delete_set_id, nil)
     |> assign(:show_edit_preset_set_modal, false)
     |> assign(:editing_preset_set_id, nil)
     |> assign(
       :edit_preset_set_form,
       to_form(%{"set_id" => "", "name" => "", "description" => ""}, as: :preset_set)
     )
     |> assign(:show_delete_preset_set_modal, false)
     |> assign(:pending_delete_preset_set_id, nil)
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
     |> assign(:copied_board_scope, nil)
     |> assign(:copied_board_chords, [])
     |> assign(:board_paste_confirm, nil)
     |> assign(:show_specify_pad_chord_modal, false)
     |> assign(:specify_pad_chord_form, to_form(default_pad_chord_values(), as: :pad_chord))
     |> assign(:specify_pad_chord_error, nil)
     |> assign(:show_specify_progression_modal, false)
     |> assign(:specify_progression_scope, nil)
     |> assign(:specify_progression_values, default_specify_progression_values())
     |> assign(:specify_progression_error, nil)
     |> assign(:progressions, ChordProgressions.list_progressions())
     |> assign(:expanded_progression_ids, MapSet.new())
     |> assign(:progression_records, %{})
     |> assign(:keyboard_source, "No chord selected")
     |> assign(:note_matrix, [])
     |> assign(:note_matrix_grid, %{subbeat_pcts: [], beat_pcts: [], bar_pcts: []})
     |> assign(:pressure_chart, [])
     |> assign(:slide_chart, [])
     |> assign(:bend_chart, [])
     |> assign(:pressure_axis, NoteMatrix.pressure_slide_axis())
     |> assign(:slide_axis, NoteMatrix.pressure_slide_axis())
     |> assign(:bend_axis, NoteMatrix.bend_axis({-1.0, 1.0}))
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
     |> assign(:active_preset_machine_settings, new_preset_machine_settings)
     |> assign(
       :active_preset_machine_schema,
       machine_settings_schema(new_preset_machine_settings)
     )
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

    requested_set_id =
      params
      |> Map.get("set_id")
      |> normalize_matrix_id_param(socket.assigns.active_set_id)

    case load_group_page_data(group_id, selected_matrix_id, requested_set_id) do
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
         |> assign(:active_preset_machine_settings, preset_machine_settings)
         |> assign(
           :active_preset_machine_schema,
           machine_settings_schema(preset_machine_settings)
         )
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
         |> assign_active_preset_machine_editor()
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
  def handle_event("create_group_matrix", params, socket) do
    requested_set_id =
      params
      |> Map.get("set_id")
      |> normalize_matrix_id_param(socket.assigns.active_set_id)

    set_activation_result =
      case requested_set_id do
        nil -> {:ok, socket.assigns.group}
        set_id -> ChordMatrixFolders.set_group_active_set(socket.assigns.group.id, set_id)
      end

    with {:ok, _group} <- set_activation_result do
      case ChordMatrixFolders.create_matrix_for_group(
             socket.assigns.group.id,
             @default_rows,
             @default_columns,
             requested_set_id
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
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to activate set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "select_matrix",
        %{"matrix_select" => %{"selected_matrix_id" => matrix_id}},
        socket
      ) do
    normalized_matrix_id = normalize_matrix_id_param(matrix_id)

    apply_matrix_selection(socket, normalized_matrix_id, nil)
  end

  @impl true
  def handle_event("select_matrix", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_matrix_quick", %{"matrix_id" => matrix_id} = params, socket) do
    normalized_matrix_id = normalize_matrix_id_param(matrix_id)
    requested_set_id = normalize_matrix_id_param(Map.get(params, "set_id"))

    apply_matrix_selection(socket, normalized_matrix_id, requested_set_id)
  end

  @impl true
  def handle_event("select_matrix_quick", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("create_group_set", _params, socket) do
    case ChordMatrixFolders.create_group_set(socket.assigns.group.id, nil, "") do
      {:ok, group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(socket.assigns.selected_matrix_id, group.active_set_id)
         |> put_flash(:info, "New set created")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("activate_group_set", %{"set_id" => set_id}, socket) do
    normalized_set_id = normalize_matrix_id_param(set_id)

    case ChordMatrixFolders.set_group_active_set(socket.assigns.group.id, normalized_set_id) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(nil, normalized_set_id)
         |> maybe_patch_selected_matrix_param(
           socket.assigns.selected_matrix_id,
           normalized_set_id
         )}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to activate set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_edit_group_set_modal", %{"set_id" => set_id}, socket) do
    normalized_set_id = normalize_matrix_id_param(set_id)

    case Enum.find(socket.assigns.group.sets, &(&1.id == normalized_set_id)) do
      nil ->
        {:noreply, put_flash(socket, :error, "Set not found")}

      set ->
        form =
          to_form(
            %{"set_id" => set.id, "name" => set.name, "description" => set.description || ""},
            as: :set
          )

        {:noreply,
         socket
         |> assign(:show_edit_set_modal, true)
         |> assign(:editing_set_id, set.id)
         |> assign(:edit_set_form, form)}
    end
  end

  @impl true
  def handle_event("close_edit_group_set_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_edit_set_modal, false)
     |> assign(:editing_set_id, nil)}
  end

  @impl true
  def handle_event("save_edit_group_set_modal", %{"set" => params}, socket) do
    set_id = normalize_matrix_id_param(Map.get(params, "set_id"))
    name = Map.get(params, "name", "")
    description = Map.get(params, "description", "")

    case ChordMatrixFolders.update_group_set(socket.assigns.group.id, set_id, name, description) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> assign(:show_edit_set_modal, false)
         |> assign(:editing_set_id, nil)
         |> refresh_group_page_data(
           socket.assigns.selected_matrix_id,
           socket.assigns.active_set_id
         )
         |> put_flash(:info, "Set updated")}

      {:error, reason} ->
        form = to_form(params, as: :set)

        {:noreply,
         socket
         |> assign(:edit_set_form, form)
         |> put_flash(:error, "Failed to update set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_delete_group_set_modal", %{"set_id" => set_id}, socket) do
    normalized_set_id = normalize_matrix_id_param(set_id)

    {:noreply,
     socket
     |> assign(:show_delete_set_modal, true)
     |> assign(:pending_delete_set_id, normalized_set_id)}
  end

  @impl true
  def handle_event("open_delete_group_set_modal", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("close_delete_group_set_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_delete_set_modal, false)
     |> assign(:pending_delete_set_id, nil)}
  end

  @impl true
  def handle_event("confirm_delete_group_set", _params, socket) do
    case socket.assigns.pending_delete_set_id do
      set_id when is_binary(set_id) and set_id != "" ->
        {:noreply, do_delete_group_set(socket, set_id)}

      _ ->
        {:noreply,
         socket
         |> assign(:show_delete_set_modal, false)
         |> assign(:pending_delete_set_id, nil)
         |> put_flash(:error, "No set selected for deletion")}
    end
  end

  @impl true
  def handle_event("create_group_preset_set", _params, socket) do
    case ChordMatrixFolders.create_group_preset_set(socket.assigns.group.id, nil, "") do
      {:ok, group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(
           socket.assigns.selected_matrix_id,
           socket.assigns.active_set_id
         )
         |> assign(:active_preset_set_id, group.active_preset_set_id)
         |> put_flash(:info, "New preset set created")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create preset set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("activate_group_preset_set", %{"set_id" => set_id}, socket) do
    normalized_set_id = normalize_matrix_id_param(set_id)

    case ChordMatrixFolders.set_group_active_preset_set(
           socket.assigns.group.id,
           normalized_set_id
         ) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(
           socket.assigns.selected_matrix_id,
           socket.assigns.active_set_id
         )
         |> assign(:active_preset_set_id, normalized_set_id)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to activate preset set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_edit_group_preset_set_modal", %{"set_id" => set_id}, socket) do
    normalized_set_id = normalize_matrix_id_param(set_id)

    case Enum.find(socket.assigns.group.preset_sets, &(&1.id == normalized_set_id)) do
      nil ->
        {:noreply, put_flash(socket, :error, "Preset set not found")}

      preset_set ->
        form =
          to_form(
            %{
              "set_id" => preset_set.id,
              "name" => preset_set.name,
              "description" => preset_set.description || ""
            },
            as: :preset_set
          )

        {:noreply,
         socket
         |> assign(:show_edit_preset_set_modal, true)
         |> assign(:editing_preset_set_id, preset_set.id)
         |> assign(:edit_preset_set_form, form)}
    end
  end

  @impl true
  def handle_event("close_edit_group_preset_set_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_edit_preset_set_modal, false)
     |> assign(:editing_preset_set_id, nil)}
  end

  @impl true
  def handle_event("save_edit_group_preset_set_modal", %{"preset_set" => params}, socket) do
    set_id = normalize_matrix_id_param(Map.get(params, "set_id"))
    name = Map.get(params, "name", "")
    description = Map.get(params, "description", "")

    case ChordMatrixFolders.update_group_preset_set(
           socket.assigns.group.id,
           set_id,
           name,
           description
         ) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> assign(:show_edit_preset_set_modal, false)
         |> assign(:editing_preset_set_id, nil)
         |> refresh_group_page_data(
           socket.assigns.selected_matrix_id,
           socket.assigns.active_set_id
         )
         |> put_flash(:info, "Preset set updated")}

      {:error, reason} ->
        form = to_form(params, as: :preset_set)

        {:noreply,
         socket
         |> assign(:edit_preset_set_form, form)
         |> put_flash(:error, "Failed to update preset set: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_delete_group_preset_set_modal", %{"set_id" => set_id}, socket) do
    normalized_set_id = normalize_matrix_id_param(set_id)

    {:noreply,
     socket
     |> assign(:show_delete_preset_set_modal, true)
     |> assign(:pending_delete_preset_set_id, normalized_set_id)}
  end

  @impl true
  def handle_event("close_delete_group_preset_set_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_delete_preset_set_modal, false)
     |> assign(:pending_delete_preset_set_id, nil)}
  end

  @impl true
  def handle_event("confirm_delete_group_preset_set", _params, socket) do
    case socket.assigns.pending_delete_preset_set_id do
      set_id when is_binary(set_id) and set_id != "" ->
        {:noreply, do_delete_group_preset_set(socket, set_id)}

      _ ->
        {:noreply,
         socket
         |> assign(:show_delete_preset_set_modal, false)
         |> assign(:pending_delete_preset_set_id, nil)
         |> put_flash(:error, "No preset set selected for deletion")}
    end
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
    with {:ok, selected_matrix} <- selected_matrix_record(socket) do
      case accept_selected_pad_override(
             socket.assigns.group.id,
             selected_matrix.id,
             socket.assigns.selected_pad
           ) do
        {:ok, :accepted} ->
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> put_flash(:info, "Pad marked as accepted")}

        {:error, :select_pad_first} ->
          {:noreply, put_flash(socket, :error, "Select a pad first")}

        {:error, :already_matches_leader} ->
          {:noreply, put_flash(socket, :error, "Selected pad already matches leader")}

        {:error, :invalid_pad} ->
          {:noreply, put_flash(socket, :error, "Selected pad cannot be accepted")}

        {:error, :leader_missing} ->
          {:noreply, put_flash(socket, :error, "Leader matrix is missing")}

        {:error, {:accept_failed, reason}} ->
          {:noreply,
           put_flash(
             socket,
             :error,
             "Failed to accept override for selected pad: #{inspect(reason)}"
           )}
      end
    else
      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "No matrix selected")}
    end
  end

  @impl true
  def handle_event("remove_selected_pad_override", _params, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket) do
      case remove_selected_pad_override(
             socket.assigns.group.id,
             selected_matrix.id,
             socket.assigns.selected_pad
           ) do
        {:ok, :removed} ->
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> put_flash(:info, "Manual acceptance removed")}

        {:error, :select_pad_first} ->
          {:noreply, put_flash(socket, :error, "Select a pad first")}

        {:error, :not_manually_accepted} ->
          {:noreply, put_flash(socket, :error, "Selected pad is not manually accepted")}

        {:error, :invalid_pad} ->
          {:noreply, put_flash(socket, :error, "Selected pad cannot remove acceptance")}

        {:error, {:remove_failed, reason}} ->
          {:noreply,
           put_flash(
             socket,
             :error,
             "Failed to remove manual acceptance: #{inspect(reason)}"
           )}
      end
    else
      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "No matrix selected")}
    end
  end

  @impl true
  def handle_event("accept_selected_scope_override", _params, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket) do
      case accept_selected_scope_override(
             socket.assigns.group.id,
             selected_matrix.id,
             current_selection_scope(socket.assigns)
           ) do
        {:ok, {:row, row}} ->
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_row, row)
           |> assign(:selected_column, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Row marked as accepted")}

        {:ok, {:column, column}} ->
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_column, column)
           |> assign(:selected_row, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Column marked as accepted")}

        {:error, :row_nothing_to_accept} ->
          {:noreply, put_flash(socket, :error, "Selected row has nothing to accept")}

        {:error, :column_nothing_to_accept} ->
          {:noreply, put_flash(socket, :error, "Selected column has nothing to accept")}

        {:error, {:accept_row_failed, reason}} ->
          {:noreply, put_flash(socket, :error, "Failed to accept row: #{inspect(reason)}")}

        {:error, {:accept_column_failed, reason}} ->
          {:noreply, put_flash(socket, :error, "Failed to accept column: #{inspect(reason)}")}

        {:error, :select_row_or_column} ->
          {:noreply, put_flash(socket, :error, "Select a row or column first")}
      end
    else
      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "No matrix selected")}
    end
  end

  @impl true
  def handle_event("remove_selected_scope_override", _params, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket) do
      case remove_selected_scope_override(
             socket.assigns.group.id,
             selected_matrix.id,
             current_selection_scope(socket.assigns)
           ) do
        {:ok, {:row, row}} ->
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_row, row)
           |> assign(:selected_column, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Row acceptance removed")}

        {:ok, {:column, column}} ->
          {:noreply,
           socket
           |> refresh_group_page_data(selected_matrix.id)
           |> assign(:selected_column, column)
           |> assign(:selected_row, nil)
           |> assign(:selected_pad, nil)
           |> put_flash(:info, "Column acceptance removed")}

        {:error, {:remove_row_failed, reason}} ->
          {:noreply,
           put_flash(socket, :error, "Failed to remove row acceptance: #{inspect(reason)}")}

        {:error, {:remove_column_failed, reason}} ->
          {:noreply,
           put_flash(socket, :error, "Failed to remove column acceptance: #{inspect(reason)}")}

        {:error, :select_row_or_column} ->
          {:noreply, put_flash(socket, :error, "Select a row or column first")}
      end
    else
      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "No matrix selected")}
    end
  end

  @impl true
  def handle_event("accept_missing_row_override", %{"row" => row}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, :accepted} <-
           accept_missing_row_override(socket.assigns.group.id, selected_matrix.id, parsed_row) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing row accepted")}
    else
      {:error, {:accept_missing_row_failed, reason}} ->
        {:noreply, put_flash(socket, :error, "Failed to accept missing row: #{inspect(reason)}")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to accept missing row")}
    end
  end

  @impl true
  def handle_event("remove_missing_row_override", %{"row" => row}, socket) do
    with {:ok, parsed_row} <- parse_non_negative_integer(row),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, :removed} <-
           remove_missing_row_override(socket.assigns.group.id, selected_matrix.id, parsed_row) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing row acceptance removed")}
    else
      {:error, {:remove_missing_row_failed, reason}} ->
        {:noreply,
         put_flash(socket, :error, "Failed to remove missing row acceptance: #{inspect(reason)}")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to remove missing row acceptance")}
    end
  end

  @impl true
  def handle_event("accept_missing_column_override", %{"column" => column}, socket) do
    with {:ok, parsed_column} <- parse_non_negative_integer(column),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, :accepted} <-
           accept_missing_column_override(
             socket.assigns.group.id,
             selected_matrix.id,
             parsed_column
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing column accepted")}
    else
      {:error, {:accept_missing_column_failed, reason}} ->
        {:noreply,
         put_flash(socket, :error, "Failed to accept missing column: #{inspect(reason)}")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to accept missing column")}
    end
  end

  @impl true
  def handle_event("remove_missing_column_override", %{"column" => column}, socket) do
    with {:ok, parsed_column} <- parse_non_negative_integer(column),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, :removed} <-
           remove_missing_column_override(
             socket.assigns.group.id,
             selected_matrix.id,
             parsed_column
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> put_flash(:info, "Missing column acceptance removed")}
    else
      {:error, {:remove_missing_column_failed, reason}} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "Failed to remove missing column acceptance: #{inspect(reason)}"
         )}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to remove missing column acceptance")}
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
  def handle_event("set_selected_pad_cluster", %{"cluster" => cluster}, socket) do
    with {row, col} when is_integer(row) and is_integer(col) <- socket.assigns.selected_pad,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _updated_matrix} <-
           ChordMatrices.update_pad_cluster(
             selected_matrix.id,
             row,
             col,
             normalize_pad_cluster(cluster)
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(:selected_pad, {row, col})
       |> assign(:show_board_context_menu, false)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Pad cluster updated")}
    else
      {:error, :pad_unassigned} ->
        {:noreply,
         put_flash(socket, :error, "Assign a chord to this pad before setting a cluster")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update pad cluster: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}
    end
  end

  @impl true
  def handle_event("clear_selected_pad_cluster", _params, socket) do
    with {row, col} when is_integer(row) and is_integer(col) <- socket.assigns.selected_pad,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, _updated_matrix} <- ChordMatrices.clear_pad_cluster(selected_matrix.id, row, col) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(:selected_pad, {row, col})
       |> assign(:show_board_context_menu, false)
       |> assign_keyboard_from_selected_pad()
       |> put_flash(:info, "Pad cluster cleared")}
    else
      {:error, :pad_unassigned} ->
        {:noreply,
         put_flash(socket, :error, "Assign a chord to this pad before clearing its cluster")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to clear pad cluster: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}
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
  def handle_event("copy_group_matrix_data", _params, socket) do
    case socket.assigns.matrix_pad_context_matrix_id do
      matrix_id when is_binary(matrix_id) and matrix_id != "" ->
        {:noreply,
         socket
         |> assign(:copied_matrix_id, matrix_id)
         |> close_matrix_pad_context_menu()
         |> put_flash(:info, "Chord matrix copied")}

      _ ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Select a matrix first")}
    end
  end

  @impl true
  def handle_event("paste_group_matrix_data", _params, socket) do
    target_id = socket.assigns.matrix_pad_context_matrix_id
    source_id = socket.assigns.copied_matrix_id

    cond do
      not (is_binary(target_id) and target_id != "") ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Select a target matrix first")}

      not (is_binary(source_id) and source_id != "") ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Copy a matrix first")}

      source_id == target_id ->
        {:noreply,
         socket
         |> close_matrix_pad_context_menu()
         |> put_flash(:error, "Source and target matrices are the same")}

      true ->
        case ChordMatrices.replace_chord_matrix_data(target_id, source_id) do
          {:ok, _updated_matrix} ->
            selected_matrix_id =
              if socket.assigns.selected_matrix_id == target_id,
                do: target_id,
                else: socket.assigns.selected_matrix_id

            {:noreply,
             socket
             |> refresh_group_page_data(selected_matrix_id)
             |> close_matrix_pad_context_menu()
             |> put_flash(:info, "Chord matrix pasted")}

          {:error, :matrix_locked_by_samples} ->
            {:noreply,
             socket
             |> close_matrix_pad_context_menu()
             |> put_flash(:error, "Target matrix is locked because samples exist")}

          {:error, reason} ->
            {:noreply,
             socket
             |> close_matrix_pad_context_menu()
             |> put_flash(:error, "Failed to paste matrix: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event(
        "open_group_preset_pad_context_menu",
        %{"x" => x, "y" => y, "preset_id" => preset_id} = params,
        socket
      ) do
    requested_set_id =
      params
      |> Map.get("set_id")
      |> normalize_matrix_id_param(socket.assigns.active_preset_set_id)

    set_activation_result =
      case requested_set_id do
        nil -> {:ok, socket.assigns.group}
        set_id -> ChordMatrixFolders.set_group_active_preset_set(socket.assigns.group.id, set_id)
      end

    with {:ok, pos_x} <- parse_non_negative_integer(x),
         {:ok, pos_y} <- parse_non_negative_integer(y),
         {:ok, _group} <- set_activation_result,
         {:ok, refreshed_group} <- ChordMatrixFolders.fetch_group(socket.assigns.group.id),
         resolved_set_id <- requested_set_id || refreshed_group.active_preset_set_id,
         true <-
           Enum.any?(
             active_preset_set_presets(refreshed_group, resolved_set_id),
             &(&1.id == preset_id)
           ) do
      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id, socket.assigns.active_set_id)
       |> assign(:show_preset_pad_context_menu, true)
       |> assign(:preset_pad_context_menu_x, pos_x)
       |> assign(:preset_pad_context_menu_y, pos_y)
       |> assign(:preset_pad_context_preset_id, preset_id)
       |> assign(:preset_pad_context_set_id, resolved_set_id)
       |> assign(:show_preset_pad_color_options, false)}
    else
      _ -> {:noreply, close_preset_pad_context_menu(socket)}
    end
  end

  @impl true
  def handle_event("copy_group_preset_data", _params, socket) do
    case {socket.assigns.preset_pad_context_preset_id, socket.assigns.preset_pad_context_set_id} do
      {preset_id, set_id}
      when is_binary(preset_id) and preset_id != "" and is_binary(set_id) and set_id != "" ->
        {:noreply,
         socket
         |> assign(:copied_preset_id, preset_id)
         |> assign(:copied_preset_set_id, set_id)
         |> close_preset_pad_context_menu()
         |> put_flash(:info, "Preset copied")}

      _ ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Select a preset first")}
    end
  end

  @impl true
  def handle_event("paste_group_preset_data", _params, socket) do
    target_preset_id = socket.assigns.preset_pad_context_preset_id
    target_set_id = socket.assigns.preset_pad_context_set_id
    source_preset_id = socket.assigns.copied_preset_id
    source_set_id = socket.assigns.copied_preset_set_id

    cond do
      not (is_binary(target_preset_id) and target_preset_id != "") ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Select a target preset first")}

      not (is_binary(target_set_id) and target_set_id != "") ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Target preset set is missing")}

      not (is_binary(source_preset_id) and source_preset_id != "") ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Copy a preset first")}

      not (is_binary(source_set_id) and source_set_id != "") ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Copied preset set is missing")}

      source_preset_id == target_preset_id and source_set_id == target_set_id ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Source and target presets are the same")}

      true ->
        case ChordMatrixFolders.replace_group_preset_data(
               socket.assigns.group.id,
               target_preset_id,
               source_preset_id,
               target_set_id,
               source_set_id
             ) do
          {:ok, _group} ->
            {:noreply,
             socket
             |> refresh_group_page_data(
               socket.assigns.selected_matrix_id,
               socket.assigns.active_set_id
             )
             |> close_preset_pad_context_menu()
             |> put_flash(:info, "Preset pasted")}

          {:error, :preset_locked_by_sample} ->
            {:noreply,
             socket
             |> close_preset_pad_context_menu()
             |> put_flash(:error, "Target preset is locked because samples exist")}

          {:error, reason} ->
            {:noreply,
             socket
             |> close_preset_pad_context_menu()
             |> put_flash(:error, "Failed to paste preset: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("make_group_preset_leader", _params, socket) do
    with preset_id when is_binary(preset_id) <- socket.assigns.preset_pad_context_preset_id,
         {:ok, _group} <-
           ChordMatrixFolders.set_group_preset_leader(socket.assigns.group.id, preset_id) do
      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id, socket.assigns.active_set_id)
       |> close_preset_pad_context_menu()
       |> put_flash(:info, "Preset leader updated")}
    else
      {:error, reason} ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Failed to update preset leader: #{inspect(reason)}")}

      _ ->
        {:noreply,
         socket
         |> close_preset_pad_context_menu()
         |> put_flash(:error, "Select a preset first")}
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
      socket = maybe_select_scope_from_context_menu(socket, params, &clear_detail_mpe_data/1)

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
  def handle_event("copy_board_selection", _params, socket) do
    case selection_clipboard_data(socket.assigns) do
      {:ok, copied_scope, copied_chords} ->
        copied_count = clipboard_entries_chord_count(copied_chords)

        {:noreply,
         socket
         |> assign(:show_board_context_menu, false)
         |> assign(:copied_board_scope, copied_scope)
         |> assign(:copied_board_chords, copied_chords)
         |> assign(:board_paste_confirm, nil)
         |> put_flash(:info, board_copy_flash_message(copied_scope, copied_count))}

      {:error, message} ->
        {:noreply,
         socket
         |> assign(:show_board_context_menu, false)
         |> put_flash(:error, message)}
    end
  end

  @impl true
  def handle_event("paste_board_selection", _params, socket) do
    socket = assign(socket, :show_board_context_menu, false)

    target_scope = current_selection_scope(socket.assigns)
    copied_scope = socket.assigns.copied_board_scope
    copied_chords = socket.assigns.copied_board_chords

    cond do
      is_nil(target_scope) ->
        {:noreply, put_flash(socket, :error, "Select a pad, row, or column first")}

      not board_clipboard_present?(socket.assigns) ->
        {:noreply, put_flash(socket, :error, "Copy a row, column, or pad first")}

      true ->
        with {:ok, selected_matrix} <- selected_matrix_record(socket) do
          case board_paste_confirm_payload(
                 target_scope,
                 copied_scope,
                 copied_chords,
                 selected_matrix
               ) do
            nil ->
              perform_board_paste(socket, target_scope, copied_scope, copied_chords)

            confirm_payload ->
              {:noreply, assign(socket, :board_paste_confirm, confirm_payload)}
          end
        else
          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Paste failed: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("cancel_board_paste_confirm", _params, socket) do
    {:noreply, assign(socket, :board_paste_confirm, nil)}
  end

  @impl true
  def handle_event("confirm_board_paste", _params, socket) do
    case socket.assigns.board_paste_confirm do
      %{target_scope: target_scope, copied_scope: copied_scope} ->
        copied_chords = socket.assigns.copied_board_chords

        socket
        |> assign(:board_paste_confirm, nil)
        |> perform_board_paste(target_scope, copied_scope, copied_chords)

      _ ->
        {:noreply, put_flash(socket, :error, "Nothing to confirm")}
    end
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
  def handle_event("open_specify_progression_modal_from_context", _params, socket) do
    socket = assign(socket, :show_board_context_menu, false)

    with {axis, axis_index} when axis in [:row, :column] <-
           axis_selection(socket.assigns.selected_row, socket.assigns.selected_column),
         {:ok, selected_matrix} <- selected_matrix_record(socket) do
      initial_values =
        build_specify_progression_values_from_selection(selected_matrix, axis, axis_index)

      {:noreply,
       socket
       |> assign(:show_specify_progression_modal, true)
       |> assign(:specify_progression_scope, {axis, axis_index})
       |> assign(:specify_progression_values, initial_values)
       |> assign(:specify_progression_error, nil)}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a row or column first")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to open progression editor: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("close_specify_progression_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_specify_progression_modal, false)
     |> assign(:specify_progression_scope, nil)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event("specify_progression_change", %{"specify_progression" => params}, socket) do
    current_values = socket.assigns.specify_progression_values

    {:noreply,
     socket
     |> assign(
       :specify_progression_values,
       normalize_specify_progression_values(params, current_values)
     )
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event("add_specify_progression_transform", params, socket) do
    values = socket.assigns.specify_progression_values

    transform_id =
      params
      |> Map.get("transform_id", "append_chord")
      |> normalize_specify_progression_transform_id()

    stage_index =
      Map.get(params, "stage_index", max(length(Map.get(values, "transforms", [])) - 1, 0))

    transforms =
      Map.get(values, "transforms", [])
      |> insert_specify_progression_transform_after_stage(
        stage_index,
        default_specify_progression_transform(transform_id)
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, Map.put(values, "transforms", transforms))
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event("remove_specify_progression_transform", %{"index" => index}, socket) do
    values = socket.assigns.specify_progression_values
    transforms = Map.get(values, "transforms", [])

    updated_transforms =
      case parse_non_negative_integer(index) do
        {:ok, parsed} ->
          transforms
          |> Enum.with_index()
          |> Enum.reject(fn {_transform, transform_index} -> transform_index == parsed end)
          |> Enum.map(&elem(&1, 0))

        _ ->
          transforms
      end

    {:noreply,
     socket
     |> assign(:specify_progression_values, Map.put(values, "transforms", updated_transforms))
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event(
        "set_specify_progression_transform_pitch_class",
        %{"index" => index, "field" => field, "pitch_class" => pitch_class},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          chord = Map.get(opts, "chord", default_pad_chord_values())

          case field do
            "root" ->
              case pad_chord_pitch_class_from_keyboard(pitch_class) do
                nil ->
                  opts

                root ->
                  Map.put(
                    opts,
                    "chord",
                    normalize_single_pad_chord_values(Map.put(chord, "root", root))
                  )
              end

            "foreign_bass_pitch_class" ->
              updated_foreign_bass =
                case pitch_class do
                  "" -> ""
                  nil -> ""
                  value -> pad_chord_pitch_class_from_keyboard(value) || ""
                end

              Map.put(
                opts,
                "chord",
                normalize_single_pad_chord_values(
                  Map.put(chord, "foreign_bass_pitch_class", updated_foreign_bass)
                )
              )

            _ ->
              opts
          end
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event(
        "set_specify_progression_transform_quality",
        %{"index" => index, "quality" => quality},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          if quality in pad_chord_quality_values() do
            chord = Map.get(opts, "chord", default_pad_chord_values())
            Map.put(opts, "chord", Map.put(chord, "quality", quality))
          else
            opts
          end
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event(
        "set_specify_progression_transform_integer",
        %{"index" => index, "field" => field, "value" => value},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          if field in [
               "octave",
               "inversion",
               "foreign_bass_octave",
               "center_note",
               "range_min",
               "range_max",
               "voice_count"
             ] do
            chord = Map.get(opts, "chord", default_pad_chord_values())

            Map.put(
              opts,
              "chord",
              normalize_single_pad_chord_values(Map.put(chord, field, to_string(value || "")))
            )
          else
            opts
          end
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event(
        "set_specify_progression_transform_mode",
        %{"index" => index, "field" => field, "value" => value},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          valid_values = %{
            "foreign_bass_mode" => ["relative", "absolute"],
            "inversion_resolution_mode" => ["per_step_centered", "anchor_then_wander"],
            "voicing_type" => ["close", "open"],
            "doubling" => MapSet.to_list(pad_chord_doubling_values())
          }

          allowed = Map.get(valid_values, field, [])

          if value in allowed do
            chord = Map.get(opts, "chord", default_pad_chord_values())

            Map.put(
              opts,
              "chord",
              normalize_single_pad_chord_values(Map.put(chord, field, value))
            )
          else
            opts
          end
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event(
        "set_specify_progression_transform_voice_count_auto",
        %{"index" => index},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          chord = Map.get(opts, "chord", default_pad_chord_values())

          Map.put(
            opts,
            "chord",
            normalize_single_pad_chord_values(Map.put(chord, "voice_count", ""))
          )
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event("play_specify_progression_append_transform_chord", %{"index" => index}, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, parsed_index} <- parse_non_negative_integer(index),
         %{"id" => "append_chord", "opts" => opts} <-
           Enum.at(
             Map.get(socket.assigns.specify_progression_values, "transforms", []),
             parsed_index
           ),
         %{} = chord_values <- Map.get(opts, "chord", nil),
         {:ok, chord_spec} <- pad_chord_spec_from_values(chord_values),
         {:ok, performance} <-
           group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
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
      _ ->
        {:noreply, put_flash(socket, :error, "Invalid append chord settings")}
    end
  end

  @impl true
  def handle_event(
        "move_specify_progression_reorder_chord",
        %{"index" => index, "position" => position, "direction" => direction},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          transform_index = parse_non_negative_integer_value(index)

          chord_count =
            case specify_progression_stage_progressions(socket.assigns.specify_progression_values) do
              {:ok, stage_progressions} ->
                stage_progressions
                |> Enum.at(transform_index, %ChordProgression{
                  name: "",
                  description: "",
                  chords: []
                })
                |> Map.get(:chords, [])
                |> length()

              _ ->
                0
            end

          order = normalize_reorder_order(Map.get(opts, "order"), chord_count)

          moved_order =
            move_item_by_position(
              order,
              parse_non_negative_integer_value(position),
              if(direction == "up", do: -1, else: 1)
            )

          Map.put(opts, "order", moved_order)
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event(
        "toggle_specify_progression_delete_chord",
        %{"index" => index, "chord_index" => chord_index},
        socket
      ) do
    updated_values =
      update_specify_progression_transform_opts(
        socket.assigns.specify_progression_values,
        index,
        fn opts ->
          transform_index = parse_non_negative_integer_value(index)

          chord_count =
            case specify_progression_stage_progressions(socket.assigns.specify_progression_values) do
              {:ok, stage_progressions} ->
                stage_progressions
                |> Enum.at(transform_index, %ChordProgression{
                  name: "",
                  description: "",
                  chords: []
                })
                |> Map.get(:chords, [])
                |> length()

              _ ->
                0
            end

          deleted_indices =
            normalize_deleted_indices(Map.get(opts, "deleted_indices"), chord_count)

          parsed_chord_index = parse_non_negative_integer_value(chord_index)

          updated_deleted_indices =
            if parsed_chord_index in deleted_indices do
              Enum.reject(deleted_indices, &(&1 == parsed_chord_index))
            else
              normalize_deleted_indices(deleted_indices ++ [parsed_chord_index], chord_count)
            end

          Map.put(opts, "deleted_indices", updated_deleted_indices)
        end
      )

    {:noreply,
     socket
     |> assign(:specify_progression_values, updated_values)
     |> assign(:specify_progression_error, nil)}
  end

  @impl true
  def handle_event("play_specify_progression_chord", %{"index" => index}, socket) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, parsed_index} <- parse_non_negative_integer(index),
         %{} = chord_values <-
           Enum.at(Map.get(socket.assigns.specify_progression_values, "chords", []), parsed_index),
         {:ok, chord_spec} <- pad_chord_spec_from_values(chord_values),
         {:ok, performance} <-
           group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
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
      {:error, :invalid_integer} ->
        {:noreply, put_flash(socket, :error, "Invalid chord index")}

      {:error, reason} when is_binary(reason) ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{reason}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{inspect(reason)}")}

      nil ->
        {:noreply, put_flash(socket, :error, "Chord not found")}

      _ ->
        {:noreply, put_flash(socket, :error, "Unable to preview chord")}
    end
  end

  @impl true
  def handle_event(
        "play_specify_progression_stage_chord",
        %{"stage_index" => stage_index, "chord_index" => chord_index},
        socket
      ) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, parsed_stage_index} <- parse_non_negative_integer(stage_index),
         {:ok, parsed_chord_index} <- parse_non_negative_integer(chord_index),
         {:ok, stage_progressions} <-
           specify_progression_stage_progressions(socket.assigns.specify_progression_values),
         %ChordProgression{chords: chords} <- Enum.at(stage_progressions, parsed_stage_index),
         %ChordSpec{} = chord_spec <- Enum.at(chords, parsed_chord_index),
         {:ok, performance} <-
           group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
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
      {:error, :invalid_integer} ->
        {:noreply, put_flash(socket, :error, "Invalid stage or chord index")}

      {:error, reason} when is_binary(reason) ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{reason}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{inspect(reason)}")}

      nil ->
        {:noreply, put_flash(socket, :error, "Chord not found")}

      _ ->
        {:noreply, put_flash(socket, :error, "Unable to preview chord")}
    end
  end

  @impl true
  def handle_event("apply_specify_progression_to_matrix", _params, socket) do
    with {axis, axis_index} when axis in [:row, :column] <-
           socket.assigns.specify_progression_scope,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, stage_progressions} <-
           specify_progression_stage_progressions(socket.assigns.specify_progression_values),
         %ChordProgression{chords: chord_specs} <- List.last(stage_progressions),
         true <- chord_specs != [],
         progression_name <- specify_progression_name(socket.assigns.specify_progression_values) do
      progression = %{name: progression_name, chords: chord_specs}
      progression_id = "manual:#{System.unique_integer([:positive])}"
      total_chords = length(chord_specs)
      capacity = axis_capacity(selected_matrix, axis)

      {:noreply, updated_socket} =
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

      {:noreply,
       updated_socket
       |> assign(:show_specify_progression_modal, false)
       |> assign(:specify_progression_scope, nil)
       |> assign(:specify_progression_error, nil)}
    else
      false ->
        {:noreply, assign(socket, :specify_progression_error, "Add at least one valid chord")}

      {:error, {:invalid_chord, index, reason}} ->
        {:noreply,
         assign(
           socket,
           :specify_progression_error,
           "Chord #{index + 1} is invalid: #{format_specify_progression_reason(reason)}"
         )}

      {:error, {:invalid_transform, index, reason}} ->
        {:noreply,
         assign(
           socket,
           :specify_progression_error,
           "Transform #{index + 1} is invalid: #{format_specify_progression_reason(reason)}"
         )}

      {:error, reason} when is_binary(reason) ->
        {:noreply, assign(socket, :specify_progression_error, reason)}

      {:error, reason} ->
        {:noreply, assign(socket, :specify_progression_error, "Apply failed: #{inspect(reason)}")}

      _ ->
        {:noreply, assign(socket, :specify_progression_error, "Select a row or column first")}
    end
  end

  @impl true
  def handle_event(
        "apply_specify_progression_stage_to_matrix",
        %{"stage_index" => stage_index},
        socket
      ) do
    with {axis, axis_index} when axis in [:row, :column] <-
           socket.assigns.specify_progression_scope,
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, parsed_stage_index} <- parse_non_negative_integer(stage_index),
         {:ok, stage_progressions} <-
           specify_progression_stage_progressions(socket.assigns.specify_progression_values),
         %ChordProgression{chords: chord_specs} <- Enum.at(stage_progressions, parsed_stage_index),
         true <- chord_specs != [],
         progression_name <-
           "#{specify_progression_name(socket.assigns.specify_progression_values)} · stage #{parsed_stage_index}" do
      progression = %{name: progression_name, chords: chord_specs}
      progression_id = "manual:#{System.unique_integer([:positive])}"
      total_chords = length(chord_specs)
      capacity = axis_capacity(selected_matrix, axis)

      {:noreply, updated_socket} =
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

      {:noreply,
       updated_socket
       |> assign(:show_specify_progression_modal, false)
       |> assign(:specify_progression_scope, nil)
       |> assign(:specify_progression_error, nil)}
    else
      {:error, {:invalid_transform, index, reason}} ->
        {:noreply,
         assign(
           socket,
           :specify_progression_error,
           "Transform #{index + 1} is invalid: #{format_specify_progression_reason(reason)}"
         )}

      false ->
        {:noreply,
         assign(socket, :specify_progression_error, "This stage has no chords to apply")}

      {:error, :invalid_integer} ->
        {:noreply, assign(socket, :specify_progression_error, "Invalid stage index")}

      {:error, reason} when is_binary(reason) ->
        {:noreply, assign(socket, :specify_progression_error, reason)}

      {:error, reason} ->
        {:noreply, assign(socket, :specify_progression_error, "Apply failed: #{inspect(reason)}")}

      _ ->
        {:noreply, assign(socket, :specify_progression_error, "Select a row or column first")}
    end
  end

  @impl true
  def handle_event("open_specify_pad_chord_modal_from_context", _params, socket) do
    socket = assign(socket, :show_board_context_menu, false)

    with {:pad, row, column} <- current_selection_scope(socket.assigns),
         {:ok, selected_matrix} <- selected_matrix_record(socket) do
      initial_values =
        case ChordMatrix.assignment_at(selected_matrix.chord_matrix, row, column) do
          %{chord_spec: %ChordSpec{} = chord_spec} ->
            pad_chord_values_from_spec(chord_spec)

          _ ->
            default_pad_chord_values()
        end

      {:noreply,
       socket
       |> assign(:show_specify_pad_chord_modal, true)
       |> assign(:specify_pad_chord_form, to_form(initial_values, as: :pad_chord))
       |> assign(:specify_pad_chord_error, nil)}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to open chord editor: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}
    end
  end

  @impl true
  def handle_event("close_specify_pad_chord_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_specify_pad_chord_modal, false)
     |> assign(:specify_pad_chord_error, nil)}
  end

  @impl true
  def handle_event("specify_pad_chord_change", %{"pad_chord" => params}, socket) do
    merged_params =
      socket.assigns.specify_pad_chord_form
      |> merge_pad_chord_params(params)
      |> normalize_pad_chord_values()

    {:noreply,
     socket
     |> assign(:specify_pad_chord_form, to_form(merged_params, as: :pad_chord))
     |> assign(:specify_pad_chord_error, nil)}
  end

  @impl true
  def handle_event("set_pad_chord_root_pitch_class", %{"pitch_class" => pitch_class}, socket) do
    updated =
      case pad_chord_pitch_class_from_keyboard(pitch_class) do
        nil -> nil
        root -> %{"root" => root}
      end

    {:noreply, maybe_update_specify_pad_chord_form(socket, updated)}
  end

  @impl true
  def handle_event(
        "set_pad_chord_foreign_bass_pitch_class",
        %{"pitch_class" => pitch_class},
        socket
      ) do
    updated =
      case pitch_class do
        "" ->
          %{"foreign_bass_pitch_class" => ""}

        value ->
          case pad_chord_pitch_class_from_keyboard(value) do
            nil -> nil
            bass_pitch_class -> %{"foreign_bass_pitch_class" => bass_pitch_class}
          end
      end

    {:noreply, maybe_update_specify_pad_chord_form(socket, updated)}
  end

  @impl true
  def handle_event("set_pad_chord_quality", %{"quality" => quality}, socket) do
    if quality in pad_chord_quality_values() do
      {:noreply, update_specify_pad_chord_form(socket, %{"quality" => quality})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("set_pad_chord_foreign_bass_mode", %{"mode" => mode}, socket) do
    if mode in ["relative", "absolute"] do
      {:noreply, update_specify_pad_chord_form(socket, %{"foreign_bass_mode" => mode})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event(
        "set_pad_chord_inversion_resolution_mode",
        %{"mode" => mode},
        socket
      ) do
    if mode in ["per_step_centered", "anchor_then_wander"] do
      {:noreply, update_specify_pad_chord_form(socket, %{"inversion_resolution_mode" => mode})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("set_pad_chord_voicing_type", %{"voicing_type" => voicing_type}, socket) do
    if voicing_type in ["close", "open"] do
      {:noreply, update_specify_pad_chord_form(socket, %{"voicing_type" => voicing_type})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("set_pad_chord_doubling", %{"doubling" => doubling}, socket) do
    if doubling in pad_chord_doubling_values() do
      {:noreply, update_specify_pad_chord_form(socket, %{"doubling" => doubling})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("set_pad_chord_voice_count_auto", _params, socket) do
    {:noreply, update_specify_pad_chord_form(socket, %{"voice_count" => ""})}
  end

  @impl true
  def handle_event("play_specify_pad_chord_preview", _params, socket) do
    pad_values = pad_chord_form_values(socket.assigns.specify_pad_chord_form)

    with {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, chord_spec} <- pad_chord_spec_from_values(pad_values),
         {:ok, performance} <-
           group_pad_performance(selected_matrix, socket.assigns.group, chord_spec) do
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
      {:error, reason} when is_binary(reason) ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{reason}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid chord preview")}
    end
  end

  @impl true
  def handle_event("submit_specify_pad_chord", %{"pad_chord" => params}, socket) do
    merged_params =
      socket.assigns.specify_pad_chord_form
      |> merge_pad_chord_params(params)
      |> normalize_pad_chord_values()

    with {:pad, row, column} <- current_selection_scope(socket.assigns),
         {:ok, selected_matrix} <- selected_matrix_record(socket),
         {:ok, chord_params} <- ChordSpecParameters.from_values_map(merged_params),
         {:ok, chord_spec} <- ChordSpec.new(ChordSpecParameters.to_chord_spec_attrs(chord_params)),
         {:ok, _record} <-
           ChordMatrices.assign_chord_to_pad(selected_matrix.id, row, column, chord_spec, %{
             source: :manual_editor
           }),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(:show_specify_pad_chord_modal, false)
       |> assign(:specify_pad_chord_error, nil)
       |> assign_keyboard_from_selected_pad()
       |> maybe_refresh_detail_mpe_data()
       |> put_flash(:info, "Chord saved for selected pad")}
    else
      {:error, reason} when is_binary(reason) ->
        {:noreply,
         socket
         |> assign(:specify_pad_chord_form, to_form(merged_params, as: :pad_chord))
         |> assign(:specify_pad_chord_error, reason)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:specify_pad_chord_form, to_form(merged_params, as: :pad_chord))
         |> assign(:specify_pad_chord_error, "Failed to save chord: #{inspect(reason)}")}

      nil ->
        {:noreply,
         socket
         |> assign(:specify_pad_chord_form, to_form(merged_params, as: :pad_chord))
         |> assign(:specify_pad_chord_error, "Select a pad first")}

      _ ->
        {:noreply,
         socket
         |> assign(:specify_pad_chord_form, to_form(merged_params, as: :pad_chord))
         |> assign(:specify_pad_chord_error, "Invalid chord values")}
    end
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
      %{progression_id: progression_id, axis: axis, axis_index: axis_index} ->
        assign_progression_to_selection(socket, progression_id, axis, axis_index, :truncate)

      %{progression_id: progression_id} ->
        assign_progression_to_selection(socket, progression_id, true)

      _ ->
        {:noreply, put_flash(socket, :error, "Nothing to confirm")}
    end
  end

  @impl true
  def handle_event("confirm_bulk_assign_continue", _params, socket) do
    case socket.assigns.bulk_assign_confirm do
      %{progression_id: progression_id, axis: axis, axis_index: axis_index} ->
        assign_progression_to_selection(socket, progression_id, axis, axis_index, :continue)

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
  def handle_event("activate_group_preset", %{"preset_id" => preset_id} = params, socket) do
    requested_set_id =
      params
      |> Map.get("set_id")
      |> normalize_matrix_id_param(socket.assigns.active_preset_set_id)

    set_activation_result =
      case requested_set_id do
        nil -> {:ok, socket.assigns.group}
        set_id -> ChordMatrixFolders.set_group_active_preset_set(socket.assigns.group.id, set_id)
      end

    with {:ok, _group} <- set_activation_result,
         {:ok, _group} <-
           ChordMatrixFolders.activate_group_preset(socket.assigns.group.id, preset_id) do
      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id, socket.assigns.active_set_id)
       |> assign(:active_preset_set_id, requested_set_id || socket.assigns.active_preset_set_id)
       |> put_flash(:info, "Preset activated")}
    else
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
  def handle_event(
        "set_active_group_preset_machine_settings",
        %{"machine" => machine_params},
        socket
      ) do
    current_settings = socket.assigns.active_preset_machine_settings

    selected_blueprint_id =
      Map.get(machine_params, "blueprint_id", current_settings["blueprint_id"])

    incoming_additional = Map.get(machine_params, "additional", %{})

    normalized_settings =
      if selected_blueprint_id != current_settings["blueprint_id"] do
        normalize_machine_settings(selected_blueprint_id, %{})
      else
        normalize_machine_settings(selected_blueprint_id, incoming_additional)
      end

    {:noreply,
     socket
     |> assign(:active_preset_machine_settings, normalized_settings)
     |> assign(:active_preset_machine_schema, machine_settings_schema(normalized_settings))}
  end

  @impl true
  def handle_event(
        "save_active_group_preset_machine_settings",
        %{"machine" => machine_params},
        socket
      ) do
    active_preset = active_group_preset(socket.assigns.group, socket.assigns.active_preset_set_id)

    case active_preset do
      %{id: preset_id} = preset ->
        blueprint_id =
          Map.get(
            machine_params,
            "blueprint_id",
            socket.assigns.active_preset_machine_settings["blueprint_id"]
          )

        additional = Map.get(machine_params, "additional", %{})

        with {:ok, machine} <- machine_from_params(blueprint_id, additional),
             {:ok, _group} <-
               ChordMatrixFolders.update_group_preset(socket.assigns.group.id, preset_id, %{
                 name: preset.name,
                 color: Map.get(preset, :color),
                 pad_sound_mbeats: preset.pad_sound_mbeats,
                 pad_total_duration_mbeats:
                   Map.get(preset, :pad_total_duration_mbeats) ||
                     selected_group_preset_pad_total_mbeats(socket),
                 machine: machine
               }) do
          {:noreply,
           socket
           |> refresh_group_page_data(
             socket.assigns.selected_matrix_id,
             socket.assigns.active_set_id
           )
           |> put_flash(:info, "Active preset blueprint settings updated")}
        else
          {:error, :preset_locked_by_sample} ->
            normalized_settings = normalize_machine_settings(blueprint_id, additional)

            {:noreply,
             socket
             |> assign(:active_preset_machine_settings, normalized_settings)
             |> assign(
               :active_preset_machine_schema,
               machine_settings_schema(normalized_settings)
             )
             |> put_flash(:error, "Active preset is locked because samples exist")}

          {:error, reason} ->
            normalized_settings = normalize_machine_settings(blueprint_id, additional)

            {:noreply,
             socket
             |> assign(:active_preset_machine_settings, normalized_settings)
             |> assign(
               :active_preset_machine_schema,
               machine_settings_schema(normalized_settings)
             )
             |> put_flash(
               :error,
               "Failed to update active preset blueprint settings: #{inspect(reason)}"
             )}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "No active preset available")}
    end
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
  def handle_event("open_add_group_preset_modal", params, socket) do
    requested_set_id =
      params
      |> Map.get("set_id")
      |> normalize_matrix_id_param(socket.assigns.active_preset_set_id)

    set_activation_result =
      case requested_set_id do
        nil -> {:ok, socket.assigns.group}
        set_id -> ChordMatrixFolders.set_group_active_preset_set(socket.assigns.group.id, set_id)
      end

    machine_settings = normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})
    suggested_name = generated_preset_name()

    with {:ok, _group} <- set_activation_result do
      {:noreply,
       socket
       |> refresh_group_page_data(socket.assigns.selected_matrix_id, socket.assigns.active_set_id)
       |> assign(:active_preset_set_id, requested_set_id || socket.assigns.active_preset_set_id)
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
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to open preset editor: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_edit_group_preset_modal", %{"preset_id" => preset_id}, socket) do
    case Enum.find(
           active_preset_set_presets(socket.assigns.group, socket.assigns.active_preset_set_id),
           &(&1.id == preset_id)
         ) do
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

        existing_preset =
          Enum.find(
            active_preset_set_presets(socket.assigns.group, socket.assigns.active_preset_set_id),
            &(&1.id == preset_id)
          )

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
        %{"matrix_id" => matrix_id, "preset_id" => preset_id} = params,
        socket
      ) do
    export_opts =
      params
      |> Map.take(["set_id", "preset_set_id"])
      |> Enum.reduce(%{}, fn
        {key, value}, acc when is_binary(value) and value != "" -> Map.put(acc, key, value)
        _entry, acc -> acc
      end)

    case ChordMatrixFolders.export_group_matrix_preset_sample(
           socket.assigns.group.id,
           matrix_id,
           preset_id,
           export_opts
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

          <div class="space-y-4">
            <div class="flex flex-col gap-6 xl:flex-row">
              <div class="space-y-2 xl:basis-[62%] xl:max-w-[62%] xl:flex-none">
                <div class="space-y-5">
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
                      class="space-y-3"
                    >
                      <div
                        :for={set <- @sets_with_matrices}
                        id={"group-set-row-#{set.id}"}
                        class="space-y-2"
                      >
                        <div class="flex items-center justify-between gap-2 rounded-sm border border-zinc-700/60 bg-zinc-900/45 px-2 py-1.5">
                          <div class="min-w-0">
                            <p class="truncate font-mono text-[11px] uppercase tracking-wide text-zinc-200">
                              {set.name}
                            </p>
                            <p class="truncate font-mono text-[10px] text-zinc-400">
                              {set.description}
                            </p>
                          </div>

                          <div class="flex items-center gap-1.5">
                            <span class={[
                              "rounded-sm border px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide",
                              group_validity_badge_class(%{validity: set.validity})
                            ]}>
                              {group_validity_label(%{validity: set.validity})}
                            </span>

                            <button
                              type="button"
                              phx-click="open_edit_group_set_modal"
                              phx-value-set_id={set.id}
                              class="rounded-sm border border-zinc-700/80 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-200 transition-colors duration-150 hover:border-zinc-500"
                            >
                              Edit
                            </button>

                            <button
                              id={"delete-group-set-#{set.id}"}
                              type="button"
                              phx-click="open_delete_group_set_modal"
                              phx-value-set_id={set.id}
                              class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500 disabled:cursor-not-allowed disabled:opacity-40"
                              disabled={length(@group.sets) <= 1}
                            >
                              Delete
                            </button>
                          </div>
                        </div>

                        <div class="flex flex-wrap gap-2">
                          <button
                            :for={matrix <- set_matrix_records(set)}
                            id={"group-matrix-tab-#{matrix.id}"}
                            type="button"
                            phx-click="select_matrix_quick"
                            phx-value-matrix_id={matrix.id}
                            phx-value-set_id={set.id}
                            data-matrix-pad-id={matrix.id}
                            class={[
                              "relative h-[4.25rem] w-[4.25rem] overflow-hidden rounded-sm border px-2 py-2 text-left transition-all duration-150",
                              if(@selected_matrix_id == matrix.id,
                                do:
                                  "border-cyan-200 bg-cyan-950/55 text-cyan-100 ring-2 ring-cyan-300/70",
                                else:
                                  "border-cyan-500/70 bg-zinc-900/65 text-zinc-300 hover:-translate-y-0.5 hover:border-cyan-300 hover:text-cyan-200"
                              )
                            ]}
                          >
                            <span class={[
                              "absolute right-1 top-1 inline-block h-2 w-2 rounded-full",
                              set_matrix_status_dot_class(set, matrix.id)
                            ]}></span>

                            <.pad_label>
                              {matrix.name}
                            </.pad_label>
                          </button>

                          <button
                            id={"group-matrix-tab-new-#{set.id}"}
                            type="button"
                            phx-click="create_group_matrix"
                            phx-value-set_id={set.id}
                            class="h-[4.25rem] w-[4.25rem] rounded-sm border border-dashed border-cyan-500/70 bg-zinc-900/65 px-2 py-2 text-center font-mono text-[9px] uppercase tracking-wide text-cyan-100 transition-all duration-150 hover:-translate-y-0.5 hover:border-cyan-300 hover:text-cyan-50"
                          >
                            <span class="flex h-full w-full flex-col items-center justify-center gap-1.5 leading-tight">
                              <span class="text-base leading-none">+</span>
                              <span>New Matrix</span>
                            </span>
                          </button>
                        </div>
                      </div>

                      <button
                        id="group-set-new"
                        type="button"
                        phx-click="create_group_set"
                        class="w-full rounded-sm border border-dashed border-cyan-500/70 bg-zinc-900/65 px-3 py-2 text-left font-mono text-[11px] uppercase tracking-wide text-cyan-100 transition-colors duration-150 hover:border-cyan-300 hover:text-cyan-50"
                      >
                        + New Set
                      </button>
                    </div>
                  </div>
                </div>

                <.heading3 id="active-matrix-title">
                  {if selected = selected_matrix(@matrices, @selected_matrix_id),
                    do: selected.name,
                    else: "No Matrix Selected"}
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
                      <div class="aspect-square w-full rounded-sm border border-zinc-800/60 bg-zinc-950/30">
                      </div>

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
                                <span
                                  :if={
                                    pad_cluster_label(pad_assignment(matrix_record, row, col)) != nil
                                  }
                                  class="pointer-events-none absolute left-1 top-1 z-20 rounded-sm border border-violet-400/80 bg-violet-950/60 px-1 py-0.5 text-[8px] font-semibold uppercase tracking-wide text-violet-100"
                                >
                                  {"CL #{pad_cluster_label(pad_assignment(matrix_record, row, col))}"}
                                </span>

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

                  <.link
                    :if={@selected_matrix_id}
                    navigate={
                      ~p"/chord-matrix-groups/#{@group.id}/matrices/#{@selected_matrix_id}/optimizer"
                    }
                    class="inline-flex items-center gap-2 rounded-sm border border-cyan-400/80 bg-cyan-900/30 px-3 py-2 font-mono text-xs font-semibold uppercase tracking-wide text-cyan-100 transition-colors duration-150 hover:border-cyan-300 hover:bg-cyan-800/35"
                  >
                    <.icon name="hero-sparkles" class="size-4" /> Open Chord Matrix Optimizer
                  </.link>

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
                        id="context-copy-selection"
                        type="button"
                        phx-click="copy_board_selection"
                        class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                      >
                        <span>Copy</span>
                        <.icon name="hero-document-duplicate" class="size-3" />
                      </button>

                      <button
                        id="context-paste-selection"
                        type="button"
                        phx-click="paste_board_selection"
                        disabled={not board_paste_available?(assigns)}
                        class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                      >
                        <span>Paste {board_clipboard_label(assigns)}</span>
                        <.icon name="hero-clipboard-document-check" class="size-3" />
                      </button>

                      <button
                        id="context-assign-selection"
                        type="button"
                        phx-click="assign_current_selection"
                        class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500"
                      >
                        <span>Add Chord(s) From Progression...</span>
                        <span class="text-[10px] text-emerald-300">Enter</span>
                      </button>

                      <button
                        :if={match?({:pad, _, _}, current_selection_scope(assigns))}
                        id="context-specify-pad-chord"
                        type="button"
                        phx-click="open_specify_pad_chord_modal_from_context"
                        class="mt-1 flex w-full items-center justify-between rounded-sm border border-cyan-600/80 bg-cyan-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-cyan-100 transition-colors duration-150 hover:border-cyan-400"
                      >
                        <span>{pad_chord_context_action_label(assigns)}</span>
                        <.icon name="hero-pencil-square" class="size-3" />
                      </button>

                      <button
                        :if={
                          match?(
                            {axis, _} when axis in [:row, :column],
                            current_selection_scope(assigns)
                          )
                        }
                        id="context-specify-progression"
                        type="button"
                        phx-click="open_specify_progression_modal_from_context"
                        class="mt-1 flex w-full items-center justify-between rounded-sm border border-amber-600/80 bg-amber-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-400"
                      >
                        <span>{progression_context_action_label(assigns)}</span>
                        <.icon name="hero-list-bullet" class="size-3" />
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

                      <div
                        :if={match?({:pad, _, _}, current_selection_scope(assigns))}
                        class="mt-1 rounded-sm border border-violet-700/70 bg-violet-950/20 px-2 py-1.5"
                      >
                        <p class="font-mono text-[10px] uppercase tracking-wide text-violet-200">
                          Cluster
                        </p>
                        <div class="mt-1 grid grid-cols-4 gap-1">
                          <button
                            :for={cluster <- pad_cluster_options()}
                            type="button"
                            phx-click="set_selected_pad_cluster"
                            phx-value-cluster={cluster}
                            class="rounded-sm border border-violet-500/80 bg-violet-900/25 px-2 py-1 text-[10px] font-mono text-violet-100 transition-colors duration-150 hover:border-violet-300"
                          >
                            {cluster}
                          </button>
                        </div>
                        <button
                          type="button"
                          phx-click="clear_selected_pad_cluster"
                          class="mt-1 w-full rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1.5 text-left font-mono text-[11px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                        >
                          Clear Cluster
                        </button>
                      </div>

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

              <div class="space-y-3 xl:basis-[38%] xl:max-w-[38%] xl:flex-none">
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
                      class="space-y-3"
                    >
                      <div
                        :for={preset_set <- @preset_sets_with_presets}
                        id={"group-preset-set-row-#{preset_set.id}"}
                        class="space-y-2"
                      >
                        <div class="flex items-center justify-between gap-2 rounded-sm border border-zinc-700/60 bg-zinc-900/45 px-2 py-1.5">
                          <div class="min-w-0">
                            <p class="truncate font-mono text-[11px] uppercase tracking-wide text-zinc-200">
                              {preset_set.name}
                            </p>
                            <p class="truncate font-mono text-[10px] text-zinc-400">
                              {preset_set.description}
                            </p>
                          </div>

                          <div class="flex items-center gap-1.5">
                            <span class={[
                              "rounded-sm border px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide",
                              preset_set_validity_badge_class(preset_set)
                            ]}>
                              {preset_set_validity_label(preset_set)}
                            </span>

                            <button
                              type="button"
                              phx-click="open_edit_group_preset_set_modal"
                              phx-value-set_id={preset_set.id}
                              class="rounded-sm border border-zinc-700/80 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-200 transition-colors duration-150 hover:border-zinc-500"
                            >
                              Edit
                            </button>

                            <button
                              id={"delete-group-preset-set-#{preset_set.id}"}
                              type="button"
                              phx-click="open_delete_group_preset_set_modal"
                              phx-value-set_id={preset_set.id}
                              class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500 disabled:cursor-not-allowed disabled:opacity-40"
                              disabled={length(@group.preset_sets) <= 1}
                            >
                              Delete
                            </button>
                          </div>
                        </div>

                        <div class="flex flex-wrap gap-2">
                          <button
                            :for={preset <- Map.get(preset_set, :preset_records, [])}
                            id={
                              if @active_preset_set_id == preset_set.id,
                                do: "group-preset-pad-#{preset.id}",
                                else: "group-preset-pad-#{preset_set.id}-#{preset.id}"
                            }
                            type="button"
                            phx-click="activate_group_preset"
                            phx-value-preset_id={preset.id}
                            phx-value-set_id={preset_set.id}
                            data-preset-pad-id={preset.id}
                            data-preset-set-id={preset_set.id}
                            class={[
                              "relative h-[4.25rem] w-[4.25rem] overflow-hidden rounded-sm border px-2 py-2 text-left transition-all duration-150",
                              preset_pad_color_classes(preset),
                              if(
                                Map.get(preset_set, :active_preset_id) == preset.id and
                                  @active_preset_set_id == preset_set.id,
                                do: "ring-2 ring-emerald-300/80",
                                else:
                                  "!border-emerald-500/70 hover:-translate-y-0.5 hover:!border-emerald-300"
                              )
                            ]}
                            style={preset_pad_color_style(preset)}
                          >
                            <span class={[
                              "absolute right-1 top-1 inline-block h-2 w-2 rounded-full",
                              preset_status_dot_class(preset_set, preset.id)
                            ]}></span>

                            <.pad_label>
                              {preset.name}
                            </.pad_label>
                          </button>

                          <button
                            id={
                              if @active_preset_set_id == preset_set.id,
                                do: "group-open-add-preset-modal",
                                else: "group-open-add-preset-modal-#{preset_set.id}"
                            }
                            type="button"
                            phx-click="open_add_group_preset_modal"
                            phx-value-set_id={preset_set.id}
                            class="h-[4.25rem] w-[4.25rem] rounded-sm border border-dashed border-emerald-500/70 bg-zinc-900/65 px-2 py-2 text-center font-mono text-[8px] uppercase tracking-wide text-emerald-100 transition-all duration-150 hover:-translate-y-0.5 hover:border-emerald-300 hover:text-emerald-50"
                          >
                            <span class="flex h-full w-full flex-col items-center justify-center gap-1.5 leading-tight">
                              <span class="text-base leading-none">+</span>
                              <span>New Preset</span>
                            </span>
                          </button>
                        </div>
                      </div>

                      <button
                        id="group-preset-set-new"
                        type="button"
                        phx-click="create_group_preset_set"
                        class="w-full rounded-sm border border-dashed border-emerald-500/70 bg-zinc-900/65 px-3 py-2 text-left font-mono text-[11px] uppercase tracking-wide text-emerald-100 transition-colors duration-150 hover:border-emerald-300 hover:text-emerald-50"
                      >
                        + New Preset Set
                      </button>
                    </div>
                  </div>
                </div>

                <div
                  id="group-active-preset-blueprint-panel"
                  class="space-y-2 rounded-sm border border-zinc-700/70 bg-zinc-950/70 p-2"
                >
                  <% active_preset = active_group_preset(@group, @active_preset_set_id) %>

                  <div class="flex items-center justify-between gap-2">
                    <h4 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                      Active Preset Blueprint Settings
                    </h4>
                    <p class="truncate font-mono text-[10px] text-zinc-400">
                      {if(is_map(active_preset), do: active_preset.name, else: "No active preset")}
                    </p>
                  </div>

                  <form
                    id="group-active-preset-blueprint-form"
                    phx-change="set_active_group_preset_machine_settings"
                    phx-submit="save_active_group_preset_machine_settings"
                    class="space-y-2"
                  >
                    <label class="space-y-1">
                      <span class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                        Machine Blueprint
                      </span>
                      <select
                        name="machine[blueprint_id]"
                        value={@active_preset_machine_settings["blueprint_id"]}
                        class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                      >
                        <option
                          :for={bp <- machine_blueprint_options()}
                          value={bp.id}
                          selected={@active_preset_machine_settings["blueprint_id"] == bp.id}
                        >
                          {bp.label}
                        </option>
                      </select>
                    </label>

                    <div
                      :if={@active_preset_machine_schema == []}
                      class="font-mono text-xs text-zinc-400"
                    >
                      No parameters required for this blueprint.
                    </div>

                    <div
                      :if={@active_preset_machine_schema != []}
                      class="grid gap-2 lg:grid-cols-2"
                    >
                      <div :for={field <- @active_preset_machine_schema} class="space-y-1">
                        <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                          {field.label}
                        </label>

                        <select
                          :if={field.type == :enum}
                          name={"machine[additional][#{field.name}]"}
                          value={machine_additional_value(@active_preset_machine_settings, field)}
                          class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                        >
                          <option
                            :for={option <- Map.get(field, :options, [])}
                            value={option.value}
                            selected={
                              machine_additional_value(@active_preset_machine_settings, field) ==
                                to_string(option.value)
                            }
                          >
                            {option.label}
                          </option>
                        </select>

                        <input
                          :if={field.type in [:int, :float]}
                          name={"machine[additional][#{field.name}]"}
                          type="number"
                          min={Map.get(field, :min)}
                          max={Map.get(field, :max)}
                          step={machine_field_input_step(field)}
                          value={machine_additional_value(@active_preset_machine_settings, field)}
                          class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                        />
                      </div>
                    </div>

                    <div class="flex items-center justify-end">
                      <button
                        id="group-active-preset-blueprint-save"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        Save Blueprint Settings
                      </button>
                    </div>
                  </form>
                </div>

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

                    <div class="flex items-center gap-2">
                      <.link
                        id="sample-presets-download-all"
                        href={~p"/exports/group/#{@group.id}/samples.zip"}
                        class="rounded-sm border border-cyan-600/80 bg-cyan-900/20 px-2 py-1 font-mono text-[11px] text-cyan-100 transition-colors duration-150 hover:border-cyan-400"
                      >
                        Download All
                      </.link>
                      <button
                        id="sample-presets-modal-close"
                        type="button"
                        phx-click="close_sample_presets_modal"
                        class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Close
                      </button>
                    </div>
                  </div>

                  <div class="mt-3 max-h-[72vh] max-w-[95vw] overflow-auto rounded-sm border border-zinc-700/70">
                    <% total_preset_columns =
                      @preset_sets_with_presets
                      |> Enum.map(&(Map.get(&1, :preset_records, []) |> length()))
                      |> Enum.sum() %>

                    <table class="w-max min-w-full text-left font-mono text-[11px] text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-300">
                          <th class="sticky left-0 z-30 min-w-[15rem] bg-zinc-900/95 px-2 py-1.5 font-normal">
                            Matrix Set / Matrix
                          </th>
                          <th
                            :for={
                              {preset_set, preset_set_index} <-
                                Enum.with_index(@preset_sets_with_presets)
                            }
                            colspan={length(Map.get(preset_set, :preset_records, []))}
                            class={[
                              "px-2 py-1.5 text-center font-semibold uppercase tracking-wide",
                              if(rem(preset_set_index, 2) == 0,
                                do: "bg-cyan-900/25 text-cyan-100",
                                else: "bg-emerald-900/25 text-emerald-100"
                              )
                            ]}
                          >
                            {preset_set.name}
                            <span class="ml-1 text-[10px] opacity-75">
                              ({length(Map.get(preset_set, :preset_records, []))})
                            </span>
                          </th>
                        </tr>

                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="sticky left-0 z-30 bg-zinc-900/95 px-2 py-1.5 font-normal">
                            Matrix
                          </th>
                          <%= for {preset_set, preset_set_index} <- Enum.with_index(@preset_sets_with_presets) do %>
                            <th
                              :for={preset <- Map.get(preset_set, :preset_records, [])}
                              class={[
                                "min-w-[7rem] px-2 py-1.5 font-normal",
                                if(rem(preset_set_index, 2) == 0,
                                  do: "bg-cyan-950/20",
                                  else: "bg-emerald-950/20"
                                )
                              ]}
                            >
                              {preset.name}
                            </th>
                          <% end %>
                        </tr>
                      </thead>

                      <tbody>
                        <%= if total_preset_columns == 0 do %>
                          <tr>
                            <td class="px-2 py-2 text-zinc-400">No presets available</td>
                          </tr>
                        <% else %>
                          <%= for set <- @sets_with_matrices do %>
                            <tr
                              id={"sample-grid-set-row-#{set.id}"}
                              class="border-t border-zinc-700/80 bg-zinc-950/50"
                            >
                              <td class="sticky left-0 z-20 bg-zinc-950/95 px-2 py-1.5 text-[10px] uppercase tracking-wide text-zinc-300">
                                {set.name}
                                <span class="ml-1 text-zinc-500">({length(set_matrix_records(set))})</span>
                              </td>
                              <td
                                colspan={total_preset_columns}
                                class="px-2 py-1.5 text-[10px] text-zinc-500"
                              >
                                {set.description}
                              </td>
                            </tr>

                            <tr
                              :for={matrix <- set_matrix_records(set)}
                              id={"sample-grid-row-#{set.id}-#{matrix.id}"}
                              class="border-b border-zinc-700/40 last:border-b-0"
                            >
                              <td class="sticky left-0 z-20 bg-zinc-900/95 px-2 py-1.5 text-zinc-300">
                                {matrix.name}
                              </td>

                              <%= for {preset_set, preset_set_index} <- Enum.with_index(@preset_sets_with_presets) do %>
                                <td
                                  :for={preset <- Map.get(preset_set, :preset_records, [])}
                                  class={[
                                    "px-2 py-1.5 align-top",
                                    if(rem(preset_set_index, 2) == 0,
                                      do: "bg-cyan-950/10",
                                      else: "bg-emerald-950/10"
                                    )
                                  ]}
                                >
                                  <%= case sample_for_cell(@samples_by_cell, matrix.id, preset.id) do %>
                                    <% nil -> %>
                                      <button
                                        id={"sample-grid-create-#{set.id}-#{preset_set.id}-#{matrix.id}-#{preset.id}"}
                                        type="button"
                                        phx-click="create_sample_cell"
                                        phx-value-matrix_id={matrix.id}
                                        phx-value-preset_id={preset.id}
                                        phx-value-set_id={set.id}
                                        phx-value-preset_set_id={preset_set.id}
                                        class="rounded-sm border border-emerald-600/80 bg-emerald-900/20 px-2 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                                      >
                                        Create
                                      </button>
                                    <% sample -> %>
                                      <div class="flex flex-wrap gap-1.5">
                                        <.link
                                          id={"sample-grid-open-#{set.id}-#{preset_set.id}-#{matrix.id}-#{preset.id}"}
                                          navigate={
                                            ~p"/chord-matrix/#{matrix.id}/samples/#{sample.id}"
                                          }
                                          class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                                        >
                                          Open
                                        </.link>
                                        <button
                                          id={"sample-grid-delete-#{set.id}-#{preset_set.id}-#{matrix.id}-#{preset.id}"}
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
                              <% end %>
                            </tr>
                          <% end %>
                        <% end %>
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
                          :for={preset <- active_preset_set_presets(@group, @active_preset_set_id)}
                          id={"group-preset-row-#{preset.id}"}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5">
                            <button
                              id={"group-preset-state-#{preset.id}"}
                              type="button"
                              phx-click="activate_group_preset"
                              phx-value-preset_id={preset.id}
                              disabled={
                                active_preset_set_active_preset_id(@group, @active_preset_set_id) ==
                                  preset.id
                              }
                              class={[
                                "inline-flex w-20 justify-center rounded-sm border px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide transition-colors duration-150",
                                if(
                                  active_preset_set_active_preset_id(
                                    @group,
                                    @active_preset_set_id
                                  ) == preset.id,
                                  do: "border-emerald-600/80 bg-emerald-900/20 text-emerald-200",
                                  else:
                                    "border-zinc-700/80 bg-zinc-900/70 text-zinc-300 hover:border-zinc-500"
                                ),
                                active_preset_set_active_preset_id(@group, @active_preset_set_id) ==
                                  preset.id && "cursor-default"
                              ]}
                            >
                              {if active_preset_set_active_preset_id(@group, @active_preset_set_id) ==
                                    preset.id,
                                  do: "Active",
                                  else: "Inactive"}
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
                          <th class="px-2 py-1.5 font-normal">Nr.assigned pads</th>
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
                  id="preset-pad-context-copy"
                  type="button"
                  phx-click="copy_group_preset_data"
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                >
                  <span>Copy Preset Data</span>
                  <.icon name="hero-document-duplicate" class="size-3" />
                </button>

                <button
                  id="preset-pad-context-paste"
                  type="button"
                  phx-click="paste_group_preset_data"
                  disabled={
                    not (is_binary(@copied_preset_id) and @copied_preset_id != "" and
                           is_binary(@copied_preset_set_id) and @copied_preset_set_id != "")
                  }
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                >
                  <span>Paste Preset Data</span>
                  <.icon name="hero-clipboard-document-check" class="size-3" />
                </button>

                <button
                  id="preset-pad-context-activate"
                  type="button"
                  phx-click="activate_group_preset"
                  phx-value-preset_id={@preset_pad_context_preset_id}
                  phx-value-set_id={@preset_pad_context_set_id}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500"
                >
                  <span>Activate Preset</span>
                  <.icon name="hero-play" class="size-3" />
                </button>

                <button
                  id="preset-pad-context-make-leader"
                  type="button"
                  phx-click="make_group_preset_leader"
                  disabled={
                    current_preset_set_leader_id(@group, @active_preset_set_id) ==
                      @preset_pad_context_preset_id
                  }
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500 disabled:cursor-not-allowed disabled:opacity-40"
                >
                  <span>Make Leader</span>
                  <.icon name="hero-star" class="size-3" />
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
                  id="matrix-pad-context-copy"
                  type="button"
                  phx-click="copy_group_matrix_data"
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400"
                >
                  <span>Copy Matrix Data</span>
                  <.icon name="hero-document-duplicate" class="size-3" />
                </button>

                <button
                  id="matrix-pad-context-paste"
                  type="button"
                  phx-click="paste_group_matrix_data"
                  disabled={not (is_binary(@copied_matrix_id) and @copied_matrix_id != "")}
                  class="mt-1 flex w-full items-center justify-between rounded-sm border border-sky-600/80 bg-sky-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-sky-100 transition-colors duration-150 hover:border-sky-400 disabled:cursor-not-allowed disabled:opacity-40"
                >
                  <span>Paste Matrix Data</span>
                  <.icon name="hero-clipboard-document-check" class="size-3" />
                </button>

                <button
                  id="matrix-pad-context-make-leader"
                  type="button"
                  phx-click="make_group_matrix_leader"
                  disabled={active_leader_matrix_id(@group) == @matrix_pad_context_matrix_id}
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

            <%= if @show_edit_set_modal do %>
              <div
                id="group-set-edit-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Edit Set</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Update set name and description.
                      </p>
                    </div>

                    <button
                      id="group-set-edit-modal-close"
                      type="button"
                      phx-click="close_edit_group_set_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <.form
                    for={@edit_set_form}
                    id="group-set-edit-form"
                    phx-submit="save_edit_group_set_modal"
                    class="mt-3 space-y-3"
                  >
                    <.input field={@edit_set_form[:set_id]} type="hidden" />
                    <.input field={@edit_set_form[:name]} type="text" label="Set Name" required />
                    <.input
                      field={@edit_set_form[:description]}
                      type="text"
                      label="Set Description"
                    />

                    <div class="flex items-center justify-end gap-2">
                      <button
                        id="group-set-edit-cancel"
                        type="button"
                        phx-click="close_edit_group_set_modal"
                        class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Cancel
                      </button>
                      <button
                        id="group-set-edit-save"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        Save Set
                      </button>
                    </div>
                  </.form>
                </div>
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
                    This will permanently delete the selected matrix from this group.Continue?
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

            <%= if @show_delete_set_modal do %>
              <div
                id="delete-set-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <h4 class="font-mono text-sm text-zinc-100">Delete Set</h4>
                  <p class="mt-2 font-mono text-xs text-zinc-300">
                    This will permanently delete the selected set and all matrices in it. Continue?
                  </p>

                  <div class="mt-3 flex items-center justify-end gap-2">
                    <button
                      id="delete-set-cancel"
                      type="button"
                      phx-click="close_delete_group_set_modal"
                      class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Cancel
                    </button>
                    <button
                      id="delete-set-confirm"
                      type="button"
                      phx-click="confirm_delete_group_set"
                      class="rounded-sm border border-rose-600/90 bg-rose-900/30 px-2.5 py-1.5 font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-400"
                    >
                      Delete
                    </button>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @show_edit_preset_set_modal do %>
              <div
                id="group-preset-set-edit-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">Edit Preset Set</h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        Update preset set name and description.
                      </p>
                    </div>

                    <button
                      id="group-preset-set-edit-modal-close"
                      type="button"
                      phx-click="close_edit_group_preset_set_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <.form
                    for={@edit_preset_set_form}
                    id="group-preset-set-edit-form"
                    phx-submit="save_edit_group_preset_set_modal"
                    class="mt-3 space-y-3"
                  >
                    <.input field={@edit_preset_set_form[:set_id]} type="hidden" />
                    <.input
                      field={@edit_preset_set_form[:name]}
                      type="text"
                      label="Preset Set Name"
                      required
                    />
                    <.input
                      field={@edit_preset_set_form[:description]}
                      type="text"
                      label="Preset Set Description"
                    />

                    <div class="flex items-center justify-end gap-2">
                      <button
                        id="group-preset-set-edit-cancel"
                        type="button"
                        phx-click="close_edit_group_preset_set_modal"
                        class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Cancel
                      </button>
                      <button
                        id="group-preset-set-edit-save"
                        type="submit"
                        class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                      >
                        Save Preset Set
                      </button>
                    </div>
                  </.form>
                </div>
              </div>
            <% end %>

            <%= if @show_delete_preset_set_modal do %>
              <div
                id="delete-preset-set-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <h4 class="font-mono text-sm text-zinc-100">Delete Preset Set</h4>
                  <p class="mt-2 font-mono text-xs text-zinc-300">
                    This will permanently delete the selected preset set. Continue?
                  </p>

                  <div class="mt-3 flex items-center justify-end gap-2">
                    <button
                      id="delete-preset-set-cancel"
                      type="button"
                      phx-click="close_delete_group_preset_set_modal"
                      class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Cancel
                    </button>
                    <button
                      id="delete-preset-set-confirm"
                      type="button"
                      phx-click="confirm_delete_group_preset_set"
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
                  <h4 class="font-mono text-sm text-zinc-100">Progression Overflow</h4>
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
                      Discard Remaining
                    </button>
                    <button
                      id="bulk-assign-continue"
                      type="button"
                      phx-click="confirm_bulk_assign_continue"
                      class="rounded-sm border border-emerald-500/90 bg-emerald-900/30 px-2.5 py-1.5 font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
                    >
                      {continue_bulk_assign_label(@bulk_assign_confirm)}
                    </button>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @board_paste_confirm do %>
              <div
                id="board-paste-confirm-modal"
                class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
              >
                <div class="w-full max-w-md rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <h4 class="font-mono text-sm text-zinc-100">Confirm Paste</h4>
                  <p class="mt-2 font-mono text-xs text-zinc-300">
                    {board_paste_confirmation_message(@board_paste_confirm)}
                  </p>

                  <% paste_details = board_paste_confirmation_details(@board_paste_confirm) %>

                  <div
                    :if={paste_details.assign_label}
                    class="mt-2 rounded-sm border border-zinc-700/70 bg-zinc-950/60 px-2 py-1.5"
                  >
                    <p class="font-mono text-[11px] text-zinc-200">
                      Chord to assign: <span class="text-cyan-200">{paste_details.assign_label}</span>
                    </p>
                  </div>

                  <div
                    :if={paste_details.pasted_labels != [] or paste_details.discarded_labels != []}
                    class="mt-2 space-y-2 rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-2"
                  >
                    <div :if={paste_details.pasted_labels != []}>
                      <p class="font-mono text-[10px] uppercase tracking-wide text-emerald-300">
                        Will Paste ({length(paste_details.pasted_labels)})
                      </p>
                      <p class="mt-1 font-mono text-[11px] text-zinc-200">
                        {Enum.join(paste_details.pasted_labels, ", ")}
                      </p>
                    </div>

                    <div :if={paste_details.discarded_labels != []}>
                      <p class="font-mono text-[10px] uppercase tracking-wide text-rose-300">
                        Will Be Discarded ({length(paste_details.discarded_labels)})
                      </p>
                      <p class="mt-1 font-mono text-[11px] text-zinc-200">
                        {Enum.join(paste_details.discarded_labels, ", ")}
                      </p>
                    </div>
                  </div>

                  <div class="mt-3 flex items-center justify-end gap-2">
                    <button
                      id="board-paste-confirm-cancel"
                      type="button"
                      phx-click="cancel_board_paste_confirm"
                      class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Cancel
                    </button>
                    <button
                      id="board-paste-confirm-apply"
                      type="button"
                      phx-click="confirm_board_paste"
                      class="rounded-sm border border-amber-500/90 bg-amber-900/30 px-2.5 py-1.5 font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
                    >
                      Confirm Paste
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
                          )} chord(s) will be assigned.{selection_assign_overflow_count(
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

            <%= if @show_specify_progression_modal do %>
              <% progression_values = @specify_progression_values %>
              <% progression_transforms = Map.get(progression_values, "transforms", []) %>
              <% stage_progressions_result =
                specify_progression_stage_progressions(progression_values) %>
              <div class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4">
                <div class="max-h-[92vh] w-full max-w-6xl overflow-y-auto rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">
                        {progression_modal_title(assigns)}
                      </h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        {selection_scope_label(@specify_progression_scope)}
                      </p>
                    </div>

                    <button
                      id="specify-progression-modal-close"
                      type="button"
                      phx-click="close_specify_progression_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <p
                    :if={is_binary(@specify_progression_error) and @specify_progression_error != ""}
                    class="mt-3 rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 font-mono text-[11px] text-rose-100"
                  >
                    {@specify_progression_error}
                  </p>

                  <form
                    id="specify-progression-form"
                    phx-change="specify_progression_change"
                    class="mt-3 space-y-3"
                  >
                    <%= case stage_progressions_result do %>
                      <% {:ok, stage_progressions} -> %>
                        <div class="space-y-4">
                          <div
                            :for={
                              {stage_progression, stage_index} <- Enum.with_index(stage_progressions)
                            }
                            class="space-y-3"
                          >
                            <div class="ui-radius-table border border-zinc-700/70 bg-zinc-950/55 p-3">
                              <div class="mb-2 flex items-center justify-between gap-2">
                                <div>
                                  <h5 class="font-mono text-xs uppercase tracking-wide text-zinc-300">
                                    <%= if stage_index == 0 do %>
                                      Stage 0 - Initial Progression
                                    <% else %>
                                      Stage {stage_index} - Result
                                    <% end %>
                                  </h5>
                                  <p class="mt-1 font-mono text-[11px] text-zinc-500">
                                    <%= if stage_index == 0 do %>
                                      <%= if stage_progression.chords == [] do %>
                                        Empty source list. Add transforms to build progressively.
                                      <% else %>
                                        Loaded from current row/column assignments.
                                      <% end %>
                                    <% else %>
                                      Built from {specify_progression_transform_label(
                                        Map.get(
                                          Enum.at(progression_transforms, stage_index - 1, %{}),
                                          "id",
                                          ""
                                        )
                                      )}
                                    <% end %>
                                  </p>
                                </div>

                                <button
                                  type="button"
                                  phx-click="apply_specify_progression_stage_to_matrix"
                                  phx-value-stage_index={stage_index}
                                  disabled={stage_progression.chords == []}
                                  class="rounded-sm border border-cyan-600/80 bg-cyan-900/25 px-2.5 py-1.5 font-mono text-[11px] text-cyan-100 transition-colors duration-150 enabled:hover:border-cyan-400 disabled:cursor-not-allowed disabled:opacity-40"
                                >
                                  Apply Stage {stage_index} To Chord Matrix
                                </button>
                              </div>

                              <div
                                :if={stage_progression.chords == []}
                                class="rounded-sm border border-zinc-700/70 bg-zinc-950/70 p-3"
                              >
                                <p class="font-mono text-xs text-zinc-400">
                                  No chords in this stage yet.
                                </p>
                              </div>

                              <div :if={stage_progression.chords != []} class="grid gap-2">
                                <%= for {chord_spec, chord_index} <- Enum.with_index(stage_progression.chords) do %>
                                  <% chord_values = pad_chord_values_from_spec(chord_spec) %>
                                  <% preview = pad_chord_preview_result(chord_values) %>
                                  <% preview_notes = pad_chord_preview_notes(preview) %>
                                  <div class="rounded-sm border border-zinc-800/80 bg-zinc-950/70 p-2">
                                    <div class="mb-1 flex items-center justify-between">
                                      <p class="font-mono text-xs text-zinc-200">
                                        {ChordSpec.symbol_label(chord_spec)}
                                      </p>
                                      <button
                                        type="button"
                                        phx-click="play_specify_progression_stage_chord"
                                        phx-value-stage_index={stage_index}
                                        phx-value-chord_index={chord_index}
                                        disabled={preview_notes == []}
                                        class={[
                                          "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                          preview_notes == [] &&
                                            "cursor-not-allowed border-zinc-800 bg-zinc-950/70 text-zinc-600 opacity-50",
                                          preview_notes != [] &&
                                            "border-emerald-300 bg-emerald-400/20 text-emerald-100 hover:bg-emerald-400/30"
                                        ]}
                                      >
                                        Play
                                      </button>
                                    </div>
                                    <MenschWeb.FullPianoKeyboard.keyboard
                                      id={"specify-progression-stage-#{stage_index}-#{chord_index}"}
                                      keys={pad_chord_preview_keyboard_keys(chord_values, preview)}
                                      height_class="h-24"
                                      color_mode={:dark}
                                    />
                                  </div>
                                <% end %>
                              </div>
                            </div>

                            <%= if stage_index == length(progression_transforms) do %>
                              <div class="ui-radius-table border border-zinc-700/70 bg-zinc-950/45 p-3">
                                <h5 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-400">
                                  Transforms
                                </h5>
                                <div class="flex flex-wrap items-start gap-3">
                                  <div
                                    :for={
                                      {group, group_index} <-
                                        Enum.with_index(specify_progression_transform_groups())
                                    }
                                    class={[
                                      "space-y-2",
                                      group_index > 0 && "border-l border-zinc-700/70 pl-3"
                                    ]}
                                  >
                                    <p class="font-mono text-[11px] uppercase tracking-wide text-zinc-500">
                                      {group.label}
                                    </p>
                                    <div class="flex flex-wrap items-center gap-2">
                                      <button
                                        :for={id <- group.ids}
                                        type="button"
                                        phx-click="add_specify_progression_transform"
                                        phx-value-stage_index={stage_index}
                                        phx-value-transform_id={id}
                                        title={specify_progression_transform_label(id)}
                                        class="inline-flex h-8 w-8 items-center justify-center rounded-sm border border-zinc-600 bg-zinc-900/70 text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                                      >
                                        <.icon
                                          name={specify_progression_transform_icon(id)}
                                          class="h-4 w-4"
                                        />
                                      </button>
                                    </div>
                                  </div>
                                </div>
                              </div>
                            <% end %>

                            <%= if stage_index < length(progression_transforms) do %>
                              <% transform = Enum.at(progression_transforms, stage_index) %>
                              <% transform_id = Map.get(transform, "id", "append_chord") %>
                              <% opts = Map.get(transform, "opts", %{}) %>
                              <div class="ui-radius-table border border-zinc-700/70 bg-zinc-950/45 p-3">
                                <div class="mb-2 flex items-center justify-between gap-2">
                                  <h5 class="font-mono text-xs uppercase tracking-wide text-zinc-300">
                                    Transform {stage_index + 1}: {specify_progression_transform_label(
                                      transform_id
                                    )}
                                  </h5>
                                  <button
                                    type="button"
                                    phx-click="remove_specify_progression_transform"
                                    phx-value-index={stage_index}
                                    class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                                  >
                                    Remove
                                  </button>
                                </div>

                                <label class="block space-y-1">
                                  <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Type</span>
                                  <select
                                    name={"specify_progression[transforms][#{stage_index}][id]"}
                                    class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100"
                                  >
                                    <option
                                      :for={id <- specify_progression_transform_ids()}
                                      value={id}
                                      selected={id == transform_id}
                                    >
                                      {specify_progression_transform_label(id)}
                                    </option>
                                  </select>
                                </label>

                                <%= if transform_id == "append_chord" do %>
                                  <% append_chord = Map.get(opts, "chord", default_pad_chord_values()) %>
                                  <% append_min_voice_count =
                                    pad_chord_minimum_voice_count(append_chord) %>
                                  <% append_voice_count_slider_value =
                                    pad_chord_voice_count_slider_value(append_chord) %>
                                  <% append_preview = pad_chord_preview_result(append_chord) %>
                                  <% append_preview_notes = pad_chord_preview_notes(append_preview) %>
                                  <div class="mt-2 space-y-3">
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][root]"}
                                      value={append_chord["root"]}
                                    />
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][quality]"}
                                      value={append_chord["quality"]}
                                    />
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][foreign_bass_pitch_class]"}
                                      value={append_chord["foreign_bass_pitch_class"]}
                                    />
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][foreign_bass_mode]"}
                                      value={append_chord["foreign_bass_mode"]}
                                    />
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][inversion_resolution_mode]"}
                                      value={append_chord["inversion_resolution_mode"]}
                                    />
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][doubling]"}
                                      value={append_chord["doubling"]}
                                    />
                                    <input
                                      type="hidden"
                                      name={"specify_progression[transforms][#{stage_index}][opts][chord][voicing_type]"}
                                      value={append_chord["voicing_type"]}
                                    />

                                    <div class="grid gap-4 lg:grid-cols-3">
                                      <div class="ui-radius-table space-y-3 border border-zinc-700/60 bg-black/30 p-4">
                                        <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-3">
                                          <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                            Harmonic Identity
                                          </h3>
                                          <p class="font-mono text-[11px] text-zinc-300">
                                            {pad_chord_identity_summary(append_chord)}
                                          </p>
                                        </div>

                                        <div class="space-y-3">
                                          <MenschWeb.PitchClassKeyboard.mini
                                            id={"progression-append-root-#{stage_index}"}
                                            label="Root"
                                            event="set_specify_progression_transform_pitch_class"
                                            selected_key={
                                              pad_chord_selected_root_keyboard_key(append_chord)
                                            }
                                            selected_key_color="#9bf25a"
                                            value_index={stage_index}
                                            value_field="root"
                                          />

                                          <div class="space-y-1">
                                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">Quality</label>
                                            <div class="rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                                              <div class="mb-1 grid grid-cols-5 gap-1">
                                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Major</span>
                                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Minor</span>
                                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Dominant</span>
                                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Suspended</span>
                                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Dim/Aug</span>
                                              </div>

                                              <div class="grid grid-cols-5 grid-rows-6 gap-1">
                                                <button
                                                  :for={tile <- pad_chord_quality_tiles()}
                                                  type="button"
                                                  phx-click="set_specify_progression_transform_quality"
                                                  phx-value-index={stage_index}
                                                  phx-value-quality={tile.value}
                                                  class={[
                                                    "h-9 rounded-md border font-mono text-[10px] font-semibold transition-colors duration-150",
                                                    tile.position,
                                                    append_chord["quality"] == tile.value &&
                                                      "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                    append_chord["quality"] != tile.value &&
                                                      "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                  ]}
                                                  title={tile.value}
                                                >
                                                  {tile.label}
                                                </button>
                                              </div>
                                            </div>
                                          </div>
                                        </div>

                                        <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                                          <MenschWeb.PitchClassKeyboard.mini
                                            id={"progression-append-foreign-bass-#{stage_index}"}
                                            label="Foreign Bass Pitch"
                                            event="set_specify_progression_transform_pitch_class"
                                            selected_key={
                                              pad_chord_selected_foreign_bass_keyboard_key(
                                                append_chord
                                              )
                                            }
                                            selected_key_color="#ff4d6d"
                                            value_index={stage_index}
                                            value_field="foreign_bass_pitch_class"
                                            header_action={true}
                                            header_action_label="No Foreign Bass"
                                            header_action_value=""
                                            clear_label="No Foreign Bass"
                                          />
                                        </div>
                                      </div>

                                      <div class="ui-radius-table border border-zinc-700/60 bg-black/30 p-4">
                                        <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                                          <div class="space-y-2">
                                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                              Bass Placement
                                            </label>
                                            <div class="grid grid-cols-2 gap-1">
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="foreign_bass_mode"
                                                phx-value-value="relative"
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["foreign_bass_mode"] == "relative" &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["foreign_bass_mode"] != "relative" &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                Relative
                                              </button>
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="foreign_bass_mode"
                                                phx-value-value="absolute"
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["foreign_bass_mode"] == "absolute" &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["foreign_bass_mode"] != "absolute" &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                Absolute
                                              </button>
                                            </div>

                                            <div class="space-y-1">
                                              <div class="flex items-center justify-between">
                                                <label
                                                  for={"progression-append-foreign-bass-octave-#{stage_index}"}
                                                  class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                                                >
                                                  Bass Octave
                                                </label>
                                                <span class="font-mono text-xs text-zinc-200">
                                                  {append_chord["foreign_bass_octave"]}
                                                </span>
                                              </div>
                                              <input
                                                id={"progression-append-foreign-bass-octave-#{stage_index}"}
                                                name={"specify_progression[transforms][#{stage_index}][opts][chord][foreign_bass_octave]"}
                                                type="number"
                                                min={
                                                  if append_chord["foreign_bass_mode"] == "relative",
                                                    do: "0",
                                                    else: "-1"
                                                }
                                                max="9"
                                                step="1"
                                                value={append_chord["foreign_bass_octave"]}
                                                class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                                              />
                                            </div>
                                          </div>
                                        </div>
                                      </div>

                                      <div class="ui-radius-table border border-zinc-700/60 bg-black/30 p-4">
                                        <div class="space-y-1 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                                          <div class="flex items-center justify-between">
                                            <label
                                              for={"progression-append-octave-slider-#{stage_index}"}
                                              class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                                            >
                                              Octave
                                            </label>
                                            <span class="font-mono text-xs text-zinc-200">{append_chord[
                                              "octave"
                                            ]}</span>
                                          </div>
                                          <input
                                            id={"progression-append-octave-slider-#{stage_index}"}
                                            name={"specify_progression[transforms][#{stage_index}][opts][chord][octave]"}
                                            type="range"
                                            min="-1"
                                            max="9"
                                            step="1"
                                            value={append_chord["octave"]}
                                            class="w-full accent-emerald-400"
                                          />
                                        </div>

                                        <div class="mt-2 space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                                          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                            Inversion Control
                                          </label>

                                          <div class="space-y-1">
                                            <div class="flex items-center justify-between">
                                              <label
                                                for={"progression-append-inversion-slider-#{stage_index}"}
                                                class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                                              >
                                                Inversion
                                              </label>
                                              <span class="font-mono text-xs text-zinc-200">{append_chord[
                                                "inversion"
                                              ]}</span>
                                            </div>
                                            <input
                                              id={"progression-append-inversion-slider-#{stage_index}"}
                                              name={"specify_progression[transforms][#{stage_index}][opts][chord][inversion]"}
                                              type="range"
                                              min="-24"
                                              max="24"
                                              step="1"
                                              value={append_chord["inversion"]}
                                              class="w-full accent-emerald-400"
                                            />
                                          </div>

                                          <div class="space-y-1">
                                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                              Inversion Tracking
                                            </label>
                                            <div class="grid grid-cols-2 gap-1">
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="inversion_resolution_mode"
                                                phx-value-value="per_step_centered"
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["inversion_resolution_mode"] ==
                                                    "per_step_centered" &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["inversion_resolution_mode"] !=
                                                    "per_step_centered" &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                Per-step centered
                                              </button>
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="inversion_resolution_mode"
                                                phx-value-value="anchor_then_wander"
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["inversion_resolution_mode"] ==
                                                    "anchor_then_wander" &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["inversion_resolution_mode"] !=
                                                    "anchor_then_wander" &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                Anchor then wander
                                              </button>
                                            </div>
                                          </div>
                                        </div>

                                        <div class="mt-2 space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                                          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                            Voicing Control
                                          </label>

                                          <div class="space-y-1">
                                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                              Voicing Type
                                            </label>
                                            <div class="grid grid-cols-2 gap-1">
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="voicing_type"
                                                phx-value-value="close"
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["voicing_type"] == "close" &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["voicing_type"] != "close" &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                Close
                                              </button>
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="voicing_type"
                                                phx-value-value="open"
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["voicing_type"] == "open" &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["voicing_type"] != "open" &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                Open
                                              </button>
                                            </div>
                                          </div>

                                          <div class="space-y-1 rounded-sm border border-zinc-700/70 bg-zinc-900/50 p-2">
                                            <div class="flex items-center justify-between">
                                              <label
                                                for={"progression-append-voice-count-slider-#{stage_index}"}
                                                class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                                              >
                                                Voice Count
                                              </label>
                                              <span class="font-mono text-xs text-zinc-200">
                                                {if append_chord["voice_count"] in [nil, ""],
                                                  do: "Auto (min #{append_min_voice_count})",
                                                  else: append_chord["voice_count"]}
                                              </span>
                                            </div>
                                            <input
                                              id={"progression-append-voice-count-slider-#{stage_index}"}
                                              name={"specify_progression[transforms][#{stage_index}][opts][chord][voice_count]"}
                                              type="range"
                                              min={append_min_voice_count}
                                              max="12"
                                              step="1"
                                              value={append_voice_count_slider_value}
                                              class="w-full accent-emerald-400"
                                            />
                                            <div class="flex items-center justify-between">
                                              <p class="font-mono text-[10px] text-zinc-500">
                                                Minimum: {append_min_voice_count}
                                              </p>
                                              <button
                                                type="button"
                                                phx-click="set_specify_progression_transform_voice_count_auto"
                                                phx-value-index={stage_index}
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] transition-colors duration-150",
                                                  append_chord["voice_count"] in [nil, ""] &&
                                                    "border-emerald-300 bg-emerald-400/20 text-emerald-100",
                                                  append_chord["voice_count"] not in [nil, ""] &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-300 hover:border-zinc-500"
                                                ]}
                                              >
                                                Auto/Min
                                              </button>
                                            </div>
                                          </div>

                                          <div class="space-y-1">
                                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                                              Doubling
                                            </label>
                                            <div class="grid grid-cols-2 gap-1">
                                              <button
                                                :for={mode <- pad_chord_doubling_modes()}
                                                type="button"
                                                phx-click="set_specify_progression_transform_mode"
                                                phx-value-index={stage_index}
                                                phx-value-field="doubling"
                                                phx-value-value={mode.value}
                                                class={[
                                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                                  append_chord["doubling"] == mode.value &&
                                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                                  append_chord["doubling"] != mode.value &&
                                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                                ]}
                                              >
                                                {mode.label}
                                              </button>
                                            </div>
                                          </div>
                                        </div>
                                      </div>
                                    </div>

                                    <div class="ui-radius-table space-y-3 border border-zinc-700/60 bg-black/30 p-3">
                                      <div class="flex items-center justify-between gap-2">
                                        <div class="min-w-0">
                                          <p class="truncate font-mono text-xs text-zinc-100">
                                            <%= case pad_chord_spec_from_values(append_chord) do %>
                                              <% {:ok, chord_spec} -> %>
                                                {ChordSpec.symbol_label(chord_spec)}
                                              <% _ -> %>
                                                Preview unavailable
                                            <% end %>
                                          </p>
                                        </div>

                                        <button
                                          type="button"
                                          phx-click="play_specify_progression_append_transform_chord"
                                          phx-value-index={stage_index}
                                          disabled={append_preview_notes == []}
                                          class="rounded-sm border border-emerald-300 bg-emerald-400/20 px-3 py-1.5 font-mono text-xs font-semibold text-emerald-100 transition-colors duration-150 enabled:hover:bg-emerald-400/30 disabled:cursor-not-allowed disabled:opacity-40"
                                        >
                                          Play Chord
                                        </button>
                                      </div>

                                      <div class="space-y-2">
                                        <div class="flex items-center justify-between gap-3 font-mono text-[11px] text-zinc-300">
                                          <label
                                            for={"progression-append-range-min-slider-#{stage_index}"}
                                            class="text-zinc-300"
                                          >
                                            Register
                                          </label>
                                          <div class="grid grid-cols-3 gap-3 text-right">
                                            <span>{pad_chord_slider_note_text(
                                              append_chord,
                                              "range_min",
                                              21
                                            )}</span>
                                            <span>{pad_chord_slider_note_text(
                                              append_chord,
                                              "center_note",
                                              60
                                            )}</span>
                                            <span>{pad_chord_slider_note_text(
                                              append_chord,
                                              "range_max",
                                              108
                                            )}</span>
                                          </div>
                                        </div>

                                        <div class="register-slider-shell relative h-8">
                                          <div class="absolute inset-y-0 left-[0.5682%] right-[0.5682%]">
                                            <div class="pointer-events-none absolute inset-x-0 top-1/2 h-2 -translate-y-1/2 rounded bg-zinc-700/70">
                                            </div>
                                            <div
                                              class="pointer-events-none absolute top-1/2 h-2 -translate-y-1/2 rounded bg-emerald-300/55"
                                              style={
                                                "left: #{pad_chord_slider_note_percent(append_chord, "range_min", 21)}%; width: #{pad_chord_slider_range_width_percent(append_chord)}%;"
                                              }
                                            >
                                            </div>
                                            <div
                                              class="pointer-events-none absolute top-1/2 z-10 h-4 w-1.5 -translate-y-1/2 rounded bg-emerald-500"
                                              style={"left: calc(#{pad_chord_slider_note_percent(append_chord, "center_note", 60)}% - 0.1875rem);"}
                                            >
                                            </div>

                                            <input
                                              id={"progression-append-range-min-slider-#{stage_index}"}
                                              name={"specify_progression[transforms][#{stage_index}][opts][chord][range_min]"}
                                              type="range"
                                              min="21"
                                              max="108"
                                              step="1"
                                              value={
                                                pad_chord_slider_note_value(
                                                  append_chord,
                                                  "range_min",
                                                  21
                                                )
                                              }
                                              class="register-range-input register-range-min absolute inset-0"
                                            />
                                            <input
                                              id={"progression-append-center-note-slider-#{stage_index}"}
                                              name={"specify_progression[transforms][#{stage_index}][opts][chord][center_note]"}
                                              type="range"
                                              min="21"
                                              max="108"
                                              step="1"
                                              value={
                                                pad_chord_slider_note_value(
                                                  append_chord,
                                                  "center_note",
                                                  60
                                                )
                                              }
                                              class="register-range-input register-range-center absolute inset-0"
                                            />
                                            <input
                                              id={"progression-append-range-max-slider-#{stage_index}"}
                                              name={"specify_progression[transforms][#{stage_index}][opts][chord][range_max]"}
                                              type="range"
                                              min="21"
                                              max="108"
                                              step="1"
                                              value={
                                                pad_chord_slider_note_value(
                                                  append_chord,
                                                  "range_max",
                                                  108
                                                )
                                              }
                                              class="register-range-input register-range-max absolute inset-0"
                                            />
                                          </div>
                                        </div>
                                      </div>

                                      <MenschWeb.FullPianoKeyboard.keyboard
                                        id={"specify-progression-append-preview-#{stage_index}"}
                                        keys={
                                          pad_chord_preview_keyboard_keys(
                                            append_chord,
                                            append_preview
                                          )
                                        }
                                        height_class="h-36"
                                        color_mode={:dark}
                                      />
                                    </div>
                                  </div>
                                <% end %>

                                <%= if transform_id == "append_scale_generated_chords" do %>
                                  <% family_options =
                                    source_scale_family_options(@scale_families, opts) %>
                                  <% mode_options = source_scale_mode_options(@scale_families, opts) %>
                                  <% strategy_options =
                                    source_strategy_options(@chord_strategies, opts) %>
                                  <% shape_options = source_shape_options(@chord_strategies, opts) %>
                                  <div class="mt-2 grid gap-2 md:grid-cols-2">
                                    <input
                                      type="text"
                                      name={"specify_progression[transforms][#{stage_index}][opts][tonic]"}
                                      value={Map.get(opts, "tonic", "c")}
                                      placeholder="Tonic"
                                      class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100"
                                    />
                                    <select
                                      name={"specify_progression[transforms][#{stage_index}][opts][family]"}
                                      class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100"
                                    >
                                      <option
                                        :for={item <- family_options}
                                        value={item.value}
                                        selected={item.selected}
                                      >
                                        {item.label}
                                      </option>
                                    </select>
                                    <select
                                      name={"specify_progression[transforms][#{stage_index}][opts][scale_mode]"}
                                      class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100"
                                    >
                                      <option
                                        :for={item <- mode_options}
                                        value={item.value}
                                        selected={item.selected}
                                      >
                                        {item.label}
                                      </option>
                                    </select>
                                    <select
                                      name={"specify_progression[transforms][#{stage_index}][opts][strategy]"}
                                      class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100"
                                    >
                                      <option
                                        :for={item <- strategy_options}
                                        value={item.value}
                                        selected={item.selected}
                                      >
                                        {item.label}
                                      </option>
                                    </select>
                                    <select
                                      name={"specify_progression[transforms][#{stage_index}][opts][shape]"}
                                      class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100 md:col-span-2"
                                    >
                                      <option
                                        :for={item <- shape_options}
                                        value={item.value}
                                        selected={item.selected}
                                      >
                                        {item.label}
                                      </option>
                                    </select>
                                  </div>
                                <% end %>

                                <%= if transform_id == "transpose_all" do %>
                                  <label class="mt-2 block space-y-1">
                                    <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Semitones</span>
                                    <input
                                      type="number"
                                      name={"specify_progression[transforms][#{stage_index}][opts][semitones]"}
                                      value={Map.get(opts, "semitones", 12)}
                                      class="w-full rounded-sm border border-zinc-700 bg-zinc-950/60 px-2 py-1 font-mono text-xs text-zinc-100"
                                    />
                                  </label>
                                <% end %>

                                <%= if transform_id == "ensure_bass_ascending" do %>
                                  <label class="mt-2 inline-flex items-center gap-2 font-mono text-xs text-zinc-200">
                                    <input
                                      type="checkbox"
                                      name={"specify_progression[transforms][#{stage_index}][opts][include_foreign_bass]"}
                                      value="true"
                                      checked={
                                        Map.get(opts, "include_foreign_bass", false) in [
                                          true,
                                          "true",
                                          "1",
                                          1,
                                          "on"
                                        ]
                                      }
                                      class="size-3 rounded border border-zinc-700 bg-zinc-950 text-cyan-400"
                                    /> Include Foreign Bass
                                  </label>
                                <% end %>

                                <%= if transform_id == "reorder_chord_progression" do %>
                                  <% order =
                                    normalize_reorder_order(
                                      Map.get(opts, "order", []),
                                      length(stage_progression.chords)
                                    ) %>
                                  <div class="mt-2 space-y-2">
                                    <div
                                      :for={
                                        {chord_spec, position} <-
                                          Enum.with_index(
                                            Enum.map(order, &Enum.at(stage_progression.chords, &1))
                                          )
                                      }
                                      :if={is_struct(chord_spec, ChordSpec)}
                                      class="flex items-center gap-2 rounded-sm border border-zinc-700/70 bg-zinc-950/70 p-2"
                                    >
                                      <span class="w-6 text-center font-mono text-xs text-zinc-400">{position +
                                        1}</span>
                                      <span class="min-w-0 flex-1 truncate font-mono text-xs text-zinc-100">{ChordSpec.symbol_label(
                                        chord_spec
                                      )}</span>
                                      <button
                                        type="button"
                                        phx-click="move_specify_progression_reorder_chord"
                                        phx-value-index={stage_index}
                                        phx-value-position={position}
                                        phx-value-direction="up"
                                        disabled={position == 0}
                                        class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 enabled:hover:border-zinc-500 disabled:opacity-40"
                                      >Up</button>
                                      <button
                                        type="button"
                                        phx-click="move_specify_progression_reorder_chord"
                                        phx-value-index={stage_index}
                                        phx-value-position={position}
                                        phx-value-direction="down"
                                        disabled={position == length(order) - 1}
                                        class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 enabled:hover:border-zinc-500 disabled:opacity-40"
                                      >Down</button>
                                    </div>
                                  </div>
                                <% end %>

                                <%= if transform_id == "delete_chords_from_progression" do %>
                                  <% deleted_indices =
                                    normalize_deleted_indices(
                                      Map.get(opts, "deleted_indices", []),
                                      length(stage_progression.chords)
                                    ) %>
                                  <div class="mt-2 space-y-2">
                                    <div
                                      :for={
                                        {chord_spec, chord_idx} <-
                                          Enum.with_index(stage_progression.chords)
                                      }
                                      class={[
                                        "flex items-center gap-2 rounded-sm border p-2",
                                        chord_idx in deleted_indices &&
                                          "border-rose-700/70 bg-rose-950/20",
                                        chord_idx not in deleted_indices &&
                                          "border-zinc-700/70 bg-zinc-950/70"
                                      ]}
                                    >
                                      <span class="w-6 text-center font-mono text-xs text-zinc-400">{chord_idx +
                                        1}</span>
                                      <span class="min-w-0 flex-1 truncate font-mono text-xs text-zinc-100">{ChordSpec.symbol_label(
                                        chord_spec
                                      )}</span>
                                      <button
                                        type="button"
                                        phx-click="toggle_specify_progression_delete_chord"
                                        phx-value-index={stage_index}
                                        phx-value-chord_index={chord_idx}
                                        class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 hover:border-zinc-400"
                                      >
                                        <%= if chord_idx in deleted_indices do %>
                                          Keep
                                        <% else %>
                                          Delete
                                        <% end %>
                                      </button>
                                    </div>
                                  </div>
                                <% end %>
                              </div>
                            <% end %>
                          </div>
                        </div>
                      <% {:error, reason} -> %>
                        <p class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-2 font-mono text-[11px] text-rose-100">
                          Pipeline error: {format_specify_progression_reason(reason)}
                        </p>
                    <% end %>

                    <div class="flex items-center justify-end gap-2">
                      <button
                        type="button"
                        phx-click="close_specify_progression_modal"
                        class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Cancel
                      </button>
                    </div>
                  </form>
                </div>
              </div>
            <% end %>

            <%= if @show_specify_pad_chord_modal do %>
              <% pad_values = pad_chord_form_values(@specify_pad_chord_form) %>
              <% min_voice_count = pad_chord_minimum_voice_count(pad_values) %>
              <% voice_count_slider_value = pad_chord_voice_count_slider_value(pad_values) %>
              <% pad_preview = pad_chord_preview_result(pad_values) %>
              <% pad_preview_notes = pad_chord_preview_notes(pad_preview) %>
              <div class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4">
                <div class="max-h-[92vh] w-full max-w-6xl overflow-y-auto rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
                  <div class="flex items-start justify-between gap-3">
                    <div>
                      <h4 class="font-mono text-sm text-zinc-100">
                        {pad_chord_modal_title(assigns)}
                      </h4>
                      <p class="mt-1 font-mono text-xs text-zinc-400">
                        {selection_scope_label(current_selection_scope(assigns))}
                      </p>
                    </div>

                    <button
                      id="specify-pad-chord-modal-close"
                      type="button"
                      phx-click="close_specify_pad_chord_modal"
                      class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                    >
                      Close
                    </button>
                  </div>

                  <p
                    :if={is_binary(@specify_pad_chord_error) and @specify_pad_chord_error != ""}
                    class="mt-3 rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 font-mono text-[11px] text-rose-100"
                  >
                    {@specify_pad_chord_error}
                  </p>

                  <.form
                    for={@specify_pad_chord_form}
                    id="specify-pad-chord-form"
                    phx-change="specify_pad_chord_change"
                    phx-submit="submit_specify_pad_chord"
                    class="mt-3 space-y-4"
                  >
                    <input type="hidden" name="pad_chord[root]" value={pad_values["root"]} />
                    <input type="hidden" name="pad_chord[quality]" value={pad_values["quality"]} />
                    <input
                      type="hidden"
                      name="pad_chord[foreign_bass_pitch_class]"
                      value={pad_values["foreign_bass_pitch_class"]}
                    />
                    <input
                      type="hidden"
                      name="pad_chord[foreign_bass_mode]"
                      value={pad_values["foreign_bass_mode"]}
                    />
                    <input
                      type="hidden"
                      name="pad_chord[inversion_resolution_mode]"
                      value={pad_values["inversion_resolution_mode"]}
                    />
                    <input type="hidden" name="pad_chord[doubling]" value={pad_values["doubling"]} />
                    <input
                      type="hidden"
                      name="pad_chord[voicing_type]"
                      value={pad_values["voicing_type"]}
                    />

                    <div class="grid gap-4 lg:grid-cols-3">
                      <div class="ui-radius-table space-y-3 border border-zinc-700/60 bg-black/30 p-4">
                        <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-3">
                          <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                            Harmonic Identity
                          </h3>
                          <p class="font-mono text-[11px] text-zinc-300">
                            {pad_chord_identity_summary(pad_values)}
                          </p>
                        </div>

                        <div class="space-y-3">
                          <MenschWeb.PitchClassKeyboard.mini
                            id="pad-chord-root-pitch-class-keyboard"
                            label="Root"
                            event="set_pad_chord_root_pitch_class"
                            selected_key={pad_chord_selected_root_keyboard_key(pad_values)}
                            selected_key_color="#9bf25a"
                          />

                          <div class="space-y-1">
                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">Quality</label>
                            <div class="rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                              <div class="mb-1 grid grid-cols-5 gap-1">
                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Major</span>
                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Minor</span>
                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Dominant</span>
                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Suspended</span>
                                <span class="px-1 font-mono text-[9px] uppercase tracking-wide text-zinc-500">Dim/Aug</span>
                              </div>

                              <div class="grid grid-cols-5 grid-rows-6 gap-1">
                                <button
                                  :for={tile <- pad_chord_quality_tiles()}
                                  type="button"
                                  phx-click="set_pad_chord_quality"
                                  phx-value-quality={tile.value}
                                  class={[
                                    "h-9 rounded-md border font-mono text-[10px] font-semibold transition-colors duration-150",
                                    tile.position,
                                    pad_values["quality"] == tile.value &&
                                      "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                    pad_values["quality"] != tile.value &&
                                      "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                  ]}
                                  title={tile.value}
                                >
                                  {tile.label}
                                </button>
                              </div>
                            </div>
                          </div>
                        </div>

                        <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                          <MenschWeb.PitchClassKeyboard.mini
                            id="pad-chord-foreign-bass-pitch-class-keyboard"
                            label="Foreign Bass Pitch"
                            event="set_pad_chord_foreign_bass_pitch_class"
                            selected_key={pad_chord_selected_foreign_bass_keyboard_key(pad_values)}
                            selected_key_color="#ff4d6d"
                            header_action={true}
                            header_action_label="No Foreign Bass"
                            header_action_value=""
                            clear_label="No Foreign Bass"
                          />
                        </div>
                      </div>

                      <div class="ui-radius-table border border-zinc-700/60 bg-black/30 p-4">
                        <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                          <div class="space-y-2">
                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                              Bass Placement
                            </label>
                            <div class="grid grid-cols-2 gap-1">
                              <button
                                type="button"
                                phx-click="set_pad_chord_foreign_bass_mode"
                                phx-value-mode="relative"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["foreign_bass_mode"] == "relative" &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["foreign_bass_mode"] != "relative" &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                Relative
                              </button>
                              <button
                                type="button"
                                phx-click="set_pad_chord_foreign_bass_mode"
                                phx-value-mode="absolute"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["foreign_bass_mode"] == "absolute" &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["foreign_bass_mode"] != "absolute" &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                Absolute
                              </button>
                            </div>

                            <div class="space-y-1">
                              <div class="flex items-center justify-between">
                                <label
                                  for="pad-chord-foreign-bass-octave"
                                  class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                                >
                                  Bass Octave
                                </label>
                                <span class="font-mono text-xs text-zinc-200">
                                  {pad_values["foreign_bass_octave"]}
                                </span>
                              </div>
                              <input
                                id="pad-chord-foreign-bass-octave"
                                name="pad_chord[foreign_bass_octave]"
                                type="number"
                                min={
                                  if pad_values["foreign_bass_mode"] == "relative",
                                    do: "0",
                                    else: "-1"
                                }
                                max="9"
                                step="1"
                                value={pad_values["foreign_bass_octave"]}
                                class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                              />
                            </div>
                          </div>
                        </div>
                      </div>

                      <div class="ui-radius-table border border-zinc-700/60 bg-black/30 p-4">
                        <div class="space-y-1 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                          <div class="flex items-center justify-between">
                            <label
                              for="pad-chord-octave-slider"
                              class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                            >
                              Octave
                            </label>
                            <span class="font-mono text-xs text-zinc-200">{pad_values["octave"]}</span>
                          </div>
                          <input
                            id="pad-chord-octave-slider"
                            name="pad_chord[octave]"
                            type="range"
                            min="-1"
                            max="9"
                            step="1"
                            value={pad_values["octave"]}
                            class="w-full accent-emerald-400"
                          />
                        </div>

                        <div class="mt-2 space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                            Inversion Control
                          </label>

                          <div class="space-y-1">
                            <div class="flex items-center justify-between">
                              <label
                                for="pad-chord-inversion-slider"
                                class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                              >
                                Inversion
                              </label>
                              <span class="font-mono text-xs text-zinc-200">{pad_values["inversion"]}</span>
                            </div>
                            <input
                              id="pad-chord-inversion-slider"
                              name="pad_chord[inversion]"
                              type="range"
                              min="-24"
                              max="24"
                              step="1"
                              value={pad_values["inversion"]}
                              class="w-full accent-emerald-400"
                            />
                          </div>

                          <div class="space-y-1">
                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                              Inversion Tracking
                            </label>
                            <div class="grid grid-cols-2 gap-1">
                              <button
                                type="button"
                                phx-click="set_pad_chord_inversion_resolution_mode"
                                phx-value-mode="per_step_centered"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["inversion_resolution_mode"] == "per_step_centered" &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["inversion_resolution_mode"] != "per_step_centered" &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                Per-step centered
                              </button>
                              <button
                                type="button"
                                phx-click="set_pad_chord_inversion_resolution_mode"
                                phx-value-mode="anchor_then_wander"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["inversion_resolution_mode"] == "anchor_then_wander" &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["inversion_resolution_mode"] != "anchor_then_wander" &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                Anchor then wander
                              </button>
                            </div>
                          </div>
                        </div>

                        <div class="mt-2 space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-2">
                          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                            Voicing Control
                          </label>

                          <div class="space-y-1">
                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                              Voicing Type
                            </label>
                            <div class="grid grid-cols-2 gap-1">
                              <button
                                type="button"
                                phx-click="set_pad_chord_voicing_type"
                                phx-value-voicing_type="close"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["voicing_type"] == "close" &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["voicing_type"] != "close" &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                Close
                              </button>
                              <button
                                type="button"
                                phx-click="set_pad_chord_voicing_type"
                                phx-value-voicing_type="open"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["voicing_type"] == "open" &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["voicing_type"] != "open" &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                Open
                              </button>
                            </div>
                          </div>

                          <div class="space-y-1 rounded-sm border border-zinc-700/70 bg-zinc-900/50 p-2">
                            <div class="flex items-center justify-between">
                              <label
                                for="pad-chord-voice-count-slider"
                                class="font-mono text-[11px] uppercase tracking-wide text-zinc-400"
                              >
                                Voice Count
                              </label>
                              <span class="font-mono text-xs text-zinc-200">
                                {if pad_values["voice_count"] in [nil, ""],
                                  do: "Auto (min #{min_voice_count})",
                                  else: pad_values["voice_count"]}
                              </span>
                            </div>
                            <input
                              id="pad-chord-voice-count-slider"
                              name="pad_chord[voice_count]"
                              type="range"
                              min={min_voice_count}
                              max="12"
                              step="1"
                              value={voice_count_slider_value}
                              class="w-full accent-emerald-400"
                            />
                            <div class="flex items-center justify-between">
                              <p class="font-mono text-[10px] text-zinc-500">
                                Minimum: {min_voice_count}
                              </p>
                              <button
                                type="button"
                                phx-click="set_pad_chord_voice_count_auto"
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] transition-colors duration-150",
                                  pad_values["voice_count"] in [nil, ""] &&
                                    "border-emerald-300 bg-emerald-400/20 text-emerald-100",
                                  pad_values["voice_count"] not in [nil, ""] &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-300 hover:border-zinc-500"
                                ]}
                              >
                                Auto/Min
                              </button>
                            </div>
                          </div>

                          <div class="space-y-1">
                            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                              Doubling
                            </label>
                            <div class="grid grid-cols-2 gap-1">
                              <button
                                :for={mode <- pad_chord_doubling_modes()}
                                type="button"
                                phx-click="set_pad_chord_doubling"
                                phx-value-doubling={mode.value}
                                class={[
                                  "rounded-sm border px-2 py-1 font-mono text-[10px] font-semibold transition-colors duration-150",
                                  pad_values["doubling"] == mode.value &&
                                    "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                                  pad_values["doubling"] != mode.value &&
                                    "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                                ]}
                              >
                                {mode.label}
                              </button>
                            </div>
                          </div>
                        </div>
                      </div>
                    </div>

                    <div class="ui-radius-table space-y-3 border border-zinc-700/60 bg-black/30 p-3">
                      <div class="flex items-center justify-between">
                        <h5 class="font-mono text-sm text-zinc-200">Final Notes Keyboard</h5>
                        <div class="flex items-center gap-3">
                          <p class="font-mono text-[11px] text-zinc-400">
                            Highlighted: {length(pad_preview_notes)} / 88
                          </p>
                          <button
                            type="button"
                            phx-click="play_specify_pad_chord_preview"
                            disabled={pad_preview_notes == []}
                            class={[
                              "rounded-sm border px-3 py-1 font-mono text-[11px] font-semibold transition-colors duration-150",
                              pad_preview_notes == [] &&
                                "cursor-not-allowed border-zinc-800 bg-zinc-950/70 text-zinc-600 opacity-50",
                              pad_preview_notes != [] &&
                                "border-emerald-300 bg-emerald-400/20 text-emerald-100 hover:bg-emerald-400/30"
                            ]}
                          >
                            Play Chord
                          </button>
                        </div>
                      </div>

                      <div class="space-y-2">
                        <div class="flex items-center justify-between gap-3 font-mono text-[11px] text-zinc-300">
                          <label for="pad-chord-range-min-slider" class="text-zinc-300">Register</label>
                          <div class="grid grid-cols-3 gap-3 text-right">
                            <span>{pad_chord_slider_note_text(pad_values, "range_min", 21)}</span>
                            <span>{pad_chord_slider_note_text(pad_values, "center_note", 60)}</span>
                            <span>{pad_chord_slider_note_text(pad_values, "range_max", 108)}</span>
                          </div>
                        </div>

                        <div class="register-slider-shell relative h-8">
                          <div class="absolute inset-y-0 left-[0.5682%] right-[0.5682%]">
                            <div class="pointer-events-none absolute inset-x-0 top-1/2 h-2 -translate-y-1/2 rounded bg-zinc-700/70">
                            </div>
                            <div
                              class="pointer-events-none absolute top-1/2 h-2 -translate-y-1/2 rounded bg-emerald-300/55"
                              style={
                                "left: #{pad_chord_slider_note_percent(pad_values, "range_min", 21)}%; width: #{pad_chord_slider_range_width_percent(pad_values)}%;"
                              }
                            >
                            </div>
                            <div
                              class="pointer-events-none absolute top-1/2 z-10 h-4 w-1.5 -translate-y-1/2 rounded bg-emerald-500"
                              style={"left: calc(#{pad_chord_slider_note_percent(pad_values, "center_note", 60)}% - 0.1875rem);"}
                            >
                            </div>

                            <input
                              id="pad-chord-range-min-slider"
                              name="pad_chord[range_min]"
                              type="range"
                              min="21"
                              max="108"
                              step="1"
                              value={pad_chord_slider_note_value(pad_values, "range_min", 21)}
                              class="register-range-input register-range-min absolute inset-0"
                            />
                            <input
                              id="pad-chord-center-note-slider"
                              name="pad_chord[center_note]"
                              type="range"
                              min="21"
                              max="108"
                              step="1"
                              value={pad_chord_slider_note_value(pad_values, "center_note", 60)}
                              class="register-range-input register-range-center absolute inset-0"
                            />
                            <input
                              id="pad-chord-range-max-slider"
                              name="pad_chord[range_max]"
                              type="range"
                              min="21"
                              max="108"
                              step="1"
                              value={pad_chord_slider_note_value(pad_values, "range_max", 108)}
                              class="register-range-input register-range-max absolute inset-0"
                            />
                          </div>
                        </div>
                      </div>

                      <MenschWeb.FullPianoKeyboard.keyboard
                        id="specify-pad-chord-preview-keyboard"
                        keys={pad_chord_preview_keyboard_keys(pad_values, pad_preview)}
                        height_class="h-36"
                        color_mode={:dark}
                      />
                    </div>

                    <div class="flex items-center justify-end gap-2">
                      <button
                        id="specify-pad-chord-play"
                        type="button"
                        phx-click="play_specify_pad_chord_preview"
                        disabled={pad_preview_notes == []}
                        class={[
                          "rounded-sm border px-3 py-1.5 font-mono text-xs font-semibold transition-colors duration-150",
                          pad_preview_notes == [] &&
                            "cursor-not-allowed border-zinc-800 bg-zinc-950/70 text-zinc-600 opacity-50",
                          pad_preview_notes != [] &&
                            "border-emerald-300 bg-emerald-400/20 text-emerald-100 hover:bg-emerald-400/30"
                        ]}
                      >
                        Play Chord
                      </button>
                      <button
                        id="specify-pad-chord-save"
                        type="submit"
                        class="rounded-sm border border-cyan-600/70 bg-cyan-900/20 px-3 py-1.5 font-mono text-xs text-cyan-100 transition-colors duration-150 hover:border-cyan-400"
                      >
                        Save Chord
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

  defp refresh_group_page_data(socket, selected_matrix_id, requested_set_id \\ nil) do
    case load_group_page_data(socket.assigns.group.id, selected_matrix_id, requested_set_id) do
      {:ok, assigns} ->
        matrix = selected_matrix(assigns.matrices, assigns.selected_matrix_id)

        socket
        |> apply_group_page_assigns(assigns)
        |> assign(:matrix_settings_form, matrix_settings_form(assigns.group, matrix))
        |> assign_active_preset_machine_editor()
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

  defp maybe_patch_selected_matrix_param(socket, matrix_id) do
    maybe_patch_selected_matrix_param(socket, matrix_id, socket.assigns.active_set_id)
  end

  defp maybe_patch_selected_matrix_param(socket, nil, set_id) do
    params =
      case normalize_matrix_id_param(set_id) do
        nil -> %{}
        normalized_set_id -> %{"set_id" => normalized_set_id}
      end

    push_patch(socket, to: ~p"/chord-matrix-groups/#{socket.assigns.group.id}?#{params}")
  end

  defp maybe_patch_selected_matrix_param(socket, matrix_id, set_id) when is_binary(matrix_id) do
    params =
      case normalize_matrix_id_param(set_id) do
        nil -> %{"matrix_id" => matrix_id}
        normalized_set_id -> %{"matrix_id" => matrix_id, "set_id" => normalized_set_id}
      end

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

  defp apply_matrix_selection(socket, normalized_matrix_id, requested_set_id) do
    resolved_set_id =
      case requested_set_id do
        nil -> matrix_set_id(socket.assigns.sets_with_matrices, normalized_matrix_id)
        value -> value
      end

    set_activation_result =
      cond do
        is_binary(resolved_set_id) and resolved_set_id != socket.assigns.active_set_id ->
          ChordMatrixFolders.set_group_active_set(socket.assigns.group.id, resolved_set_id)

        true ->
          {:ok, socket.assigns.group}
      end

    case set_activation_result do
      {:ok, _group} ->
        {:noreply,
         socket
         |> refresh_group_page_data(normalized_matrix_id, resolved_set_id)
         |> maybe_patch_selected_matrix_param(normalized_matrix_id, resolved_set_id)
         |> close_matrix_pad_context_menu()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to select matrix: #{inspect(reason)}")}
    end
  end

  defp matrix_set_id(sets, matrix_id) when is_list(sets) and is_binary(matrix_id) do
    sets
    |> Enum.find(fn set ->
      set
      |> Map.get(:matrix_records, [])
      |> Enum.any?(&(&1.id == matrix_id))
    end)
    |> case do
      %{id: set_id} -> set_id
      _ -> nil
    end
  end

  defp matrix_set_id(_sets, _matrix_id), do: nil

  defp set_matrix_records(set) when is_map(set), do: Map.get(set, :matrix_records, [])

  defp set_matrix_status_dot_class(set, matrix_id) when is_map(set) and is_binary(matrix_id) do
    validity = Map.get(set, :validity, %{})

    cond do
      Map.get(set, :leader_matrix_id) == matrix_id ->
        "border border-emerald-300 bg-emerald-300"

      matrix_id in Map.get(validity, :invalid_matrix_ids, []) ->
        "border border-rose-400 bg-transparent"

      matrix_id in Map.get(validity, :accepted_matrix_ids, []) ->
        "border border-amber-300 bg-transparent"

      true ->
        "border border-emerald-300 bg-transparent"
    end
  end

  defp set_matrix_status_dot_class(_set, _matrix_id), do: "border border-zinc-500 bg-transparent"

  defp preset_set_validity_label(%{validity: %{status: :valid}}), do: "Valid"
  defp preset_set_validity_label(%{validity: %{status: :invalid}}), do: "Invalid"
  defp preset_set_validity_label(_preset_set), do: "Unchecked"

  defp preset_set_validity_badge_class(%{validity: %{status: :valid}}),
    do: "border-emerald-600/80 bg-emerald-900/20 text-emerald-200"

  defp preset_set_validity_badge_class(%{validity: %{status: :invalid}}),
    do: "border-rose-700/80 bg-rose-900/20 text-rose-200"

  defp preset_set_validity_badge_class(_preset_set),
    do: "border-zinc-700/80 bg-zinc-900/70 text-zinc-300"

  defp preset_status_dot_class(preset_set, preset_id)
       when is_map(preset_set) and is_binary(preset_id) do
    validity = Map.get(preset_set, :validity, %{})

    cond do
      Map.get(preset_set, :leader_preset_id) == preset_id ->
        "border border-emerald-300 bg-emerald-300"

      preset_id in Map.get(validity, :invalid_preset_ids, []) ->
        "border border-rose-400 bg-transparent"

      true ->
        "border border-emerald-300 bg-transparent"
    end
  end

  defp preset_status_dot_class(_preset_set, _preset_id),
    do: "border border-zinc-500 bg-transparent"

  defp current_preset_set_leader_id(group, active_preset_set_id)
       when is_map(group) and is_binary(active_preset_set_id) do
    case Enum.find(Map.get(group, :preset_sets, []), &(&1.id == active_preset_set_id)) do
      %{leader_preset_id: leader_preset_id} when is_binary(leader_preset_id) -> leader_preset_id
      _ -> nil
    end
  end

  defp current_preset_set_leader_id(_group, _active_preset_set_id), do: nil

  defp active_preset_set_record(group, active_preset_set_id)
       when is_map(group) and is_binary(active_preset_set_id) do
    case Enum.find(Map.get(group, :preset_sets, []), &(&1.id == active_preset_set_id)) do
      nil -> List.first(Map.get(group, :preset_sets, []))
      preset_set -> preset_set
    end
  end

  defp active_preset_set_record(group, _active_preset_set_id) when is_map(group) do
    List.first(Map.get(group, :preset_sets, []))
  end

  defp active_preset_set_record(_group, _active_preset_set_id), do: nil

  defp active_preset_set_presets(group, active_preset_set_id) do
    case active_preset_set_record(group, active_preset_set_id) do
      %{presets: presets} when is_list(presets) -> presets
      _ -> []
    end
  end

  defp active_preset_set_active_preset_id(group, active_preset_set_id) do
    case active_preset_set_record(group, active_preset_set_id) do
      %{active_preset_id: active_preset_id} when is_binary(active_preset_id) -> active_preset_id
      _ -> nil
    end
  end

  defp active_group_preset(group, active_preset_set_id) do
    case active_preset_set_record(group, active_preset_set_id) do
      %{presets: presets, active_preset_id: active_preset_id}
      when is_list(presets) and is_binary(active_preset_id) ->
        Enum.find(presets, &(&1.id == active_preset_id))

      _ ->
        nil
    end
  end

  defp assign_active_preset_machine_editor(socket) do
    settings =
      case active_group_preset(socket.assigns.group, socket.assigns.active_preset_set_id) do
        %{machine: machine} when is_map(machine) ->
          blueprint_id =
            Map.get(machine, :blueprint_id) ||
              Map.get(machine, "blueprint_id") ||
              SampleBlueprint.default_blueprint_id()

          additional =
            Map.get(machine, :additional_params) ||
              Map.get(machine, "additional_params") ||
              %{}

          normalize_machine_settings(blueprint_id, additional)

        _ ->
          normalize_machine_settings(SampleBlueprint.default_blueprint_id(), %{})
      end

    socket
    |> assign(:active_preset_machine_settings, settings)
    |> assign(:active_preset_machine_schema, machine_settings_schema(settings))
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

  defp do_delete_group_set(socket, set_id) when is_binary(set_id) do
    case ChordMatrixFolders.delete_group_set(socket.assigns.group.id, set_id) do
      {:ok, group} ->
        socket
        |> assign(:show_delete_set_modal, false)
        |> assign(:pending_delete_set_id, nil)
        |> refresh_group_page_data(nil, group.active_set_id)
        |> maybe_patch_selected_matrix_param(nil, group.active_set_id)
        |> put_flash(:info, "Set deleted")

      {:error, :minimum_sets} ->
        socket
        |> assign(:show_delete_set_modal, false)
        |> assign(:pending_delete_set_id, nil)
        |> put_flash(:error, "At least one set is required")

      {:error, :set_not_found} ->
        socket
        |> assign(:show_delete_set_modal, false)
        |> assign(:pending_delete_set_id, nil)
        |> put_flash(:error, "Set not found")

      {:error, reason} ->
        socket
        |> assign(:show_delete_set_modal, false)
        |> assign(:pending_delete_set_id, nil)
        |> put_flash(:error, "Failed to delete set: #{inspect(reason)}")
    end
  end

  defp do_delete_group_preset_set(socket, set_id) when is_binary(set_id) do
    case ChordMatrixFolders.delete_group_preset_set(socket.assigns.group.id, set_id) do
      {:ok, group} ->
        socket
        |> assign(:show_delete_preset_set_modal, false)
        |> assign(:pending_delete_preset_set_id, nil)
        |> refresh_group_page_data(
          socket.assigns.selected_matrix_id,
          socket.assigns.active_set_id
        )
        |> assign(:active_preset_set_id, group.active_preset_set_id)
        |> put_flash(:info, "Preset set deleted")

      {:error, :minimum_preset_sets} ->
        socket
        |> assign(:show_delete_preset_set_modal, false)
        |> assign(:pending_delete_preset_set_id, nil)
        |> put_flash(:error, "At least one preset set is required")

      {:error, :preset_set_locked_by_sample} ->
        socket
        |> assign(:show_delete_preset_set_modal, false)
        |> assign(:pending_delete_preset_set_id, nil)
        |> put_flash(:error, "Preset set is locked because samples exist")

      {:error, :preset_set_not_found} ->
        socket
        |> assign(:show_delete_preset_set_modal, false)
        |> assign(:pending_delete_preset_set_id, nil)
        |> put_flash(:error, "Preset set not found")

      {:error, reason} ->
        socket
        |> assign(:show_delete_preset_set_modal, false)
        |> assign(:pending_delete_preset_set_id, nil)
        |> put_flash(:error, "Failed to delete preset set: #{inspect(reason)}")
    end
  end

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

  defp board_clipboard_present?(assigns) when is_map(assigns) do
    copied_scope = Map.get(assigns, :copied_board_scope)
    copied_chords = Map.get(assigns, :copied_board_chords, [])

    copied_scope in [:pad, :row, :column] and is_list(copied_chords) and copied_chords != []
  end

  defp board_clipboard_label(assigns) do
    case Map.get(assigns, :copied_board_scope) do
      :pad -> "(Pad)"
      :row -> "(Row)"
      :column -> "(Column)"
      _ -> ""
    end
  end

  defp board_paste_available?(assigns) do
    not is_nil(current_selection_scope(assigns)) and board_clipboard_present?(assigns)
  end

  defp board_copy_flash_message(:pad, 1), do: "Copied pad chord"

  defp board_copy_flash_message(scope, count)
       when scope in [:row, :column] and is_integer(count) do
    "Copied #{scope} progression (#{count} chord#{if count == 1, do: "", else: "s"})"
  end

  defp board_copy_flash_message(_scope, _count), do: "Copied"

  defp board_scope_short_label({:pad, row, column})
       when is_integer(row) and is_integer(column),
       do: "pad R#{row + 1}C#{column + 1}"

  defp board_scope_short_label({:row, row}) when is_integer(row), do: "row #{row + 1}"

  defp board_scope_short_label({:column, column}) when is_integer(column),
    do: "column #{column + 1}"

  defp board_scope_short_label(_scope), do: "selection"

  defp board_paste_confirm_payload(target_scope, copied_scope, copied_chords, selected_matrix)
       when copied_scope in [:pad, :row, :column] and is_list(copied_chords) and
              is_map(selected_matrix) do
    copied_count = clipboard_entries_chord_count(copied_chords)

    case {target_scope, copied_scope} do
      {{:pad, _row, _column}, scope} when scope in [:row, :column] ->
        %{
          target_scope: target_scope,
          copied_scope: copied_scope,
          copied_count: copied_count,
          assign_label: copied_chords |> first_assigned_clipboard_entry() |> board_chord_label()
        }

      {{axis, axis_index}, :pad} when axis in [:row, :column] and is_integer(axis_index) ->
        %{
          target_scope: target_scope,
          copied_scope: copied_scope,
          copied_count: copied_count,
          assign_label: copied_chords |> List.first() |> board_chord_label()
        }

      {{axis, axis_index}, scope}
      when axis in [:row, :column] and scope in [:row, :column] and is_integer(axis_index) ->
        capacity = axis_capacity(selected_matrix, axis)
        copied_slots = length(copied_chords)

        if copied_slots > capacity do
          {pasted, discarded} = Enum.split(copied_chords, capacity)

          %{
            target_scope: target_scope,
            copied_scope: copied_scope,
            copied_count: copied_count,
            pasted_labels: pasted |> clipboard_entries_labels() |> Enum.map(&board_chord_label/1),
            discarded_labels:
              discarded |> clipboard_entries_labels() |> Enum.map(&board_chord_label/1)
          }
        else
          nil
        end

      _ ->
        nil
    end
  end

  defp board_paste_confirm_payload(
         _target_scope,
         _copied_scope,
         _copied_chords,
         _selected_matrix
       ),
       do: nil

  defp clipboard_entry(%ChordSpec{} = chord_spec, cluster) do
    %{chord_spec: chord_spec, cluster: cluster}
  end

  defp clipboard_empty_entry, do: %{chord_spec: nil, cluster: nil}

  defp clipboard_entry_chord_spec(%{chord_spec: %ChordSpec{} = chord_spec}), do: chord_spec
  defp clipboard_entry_chord_spec(%ChordSpec{} = chord_spec), do: chord_spec
  defp clipboard_entry_chord_spec(_entry), do: nil

  defp clipboard_entry_has_chord?(entry), do: not is_nil(clipboard_entry_chord_spec(entry))

  defp clipboard_entries_have_chords?(entries) when is_list(entries) do
    Enum.any?(entries, &clipboard_entry_has_chord?/1)
  end

  defp clipboard_entries_have_chords?(_entries), do: false

  defp clipboard_entries_chord_count(entries) when is_list(entries) do
    Enum.count(entries, &clipboard_entry_has_chord?/1)
  end

  defp first_assigned_clipboard_entry(entries) when is_list(entries) do
    Enum.find(entries, &clipboard_entry_has_chord?/1)
  end

  defp clipboard_entries_labels(entries) when is_list(entries) do
    entries
    |> Enum.filter(&clipboard_entry_has_chord?/1)
  end

  defp clipboard_entries_labels(_entries), do: []

  defp clipboard_entry_cluster(%{cluster: cluster}) when is_binary(cluster), do: cluster
  defp clipboard_entry_cluster(%{cluster: nil}), do: nil
  defp clipboard_entry_cluster(_entry), do: nil

  defp board_chord_label(%{chord_spec: %ChordSpec{} = chord_spec}),
    do: ChordSpec.symbol_label(chord_spec)

  defp board_chord_label(%ChordSpec{} = chord_spec), do: ChordSpec.symbol_label(chord_spec)
  defp board_chord_label(_), do: "?"

  defp board_paste_confirmation_message(%{
         target_scope: {:pad, _, _} = target_scope,
         copied_scope: copied_scope,
         copied_count: copied_count,
         assign_label: assign_label
       })
       when copied_scope in [:row, :column] and is_integer(copied_count) do
    ignored_count = max(copied_count - 1, 0)

    "Pasting a copied #{copied_scope} into #{board_scope_short_label(target_scope)} will assign #{assign_label}" <>
      if(ignored_count > 0, do: " and ignore #{ignored_count} remaining chord(s).", else: ".")
  end

  defp board_paste_confirmation_message(%{
         target_scope: {axis, _} = target_scope,
         copied_scope: :pad,
         assign_label: assign_label
       })
       when axis in [:row, :column] do
    "Pasting a copied pad into #{board_scope_short_label(target_scope)} will clear existing assignments in that #{axis} and place #{assign_label} in the first pad. Continue?"
  end

  defp board_paste_confirmation_message(%{
         target_scope: {axis, axis_index},
         copied_scope: copied_scope,
         pasted_labels: pasted_labels,
         discarded_labels: discarded_labels
       })
       when axis in [:row, :column] and copied_scope in [:row, :column] and
              is_integer(axis_index) and is_list(pasted_labels) and is_list(discarded_labels) do
    "Pasting copied #{copied_scope} into #{board_scope_short_label({axis, axis_index})} will truncate to fit this #{axis}. Confirm which chords to paste and discard."
  end

  defp board_paste_confirmation_message(_), do: "Confirm paste?"

  defp board_paste_confirmation_details(confirm_payload) when is_map(confirm_payload) do
    %{
      assign_label: Map.get(confirm_payload, :assign_label),
      pasted_labels: Map.get(confirm_payload, :pasted_labels, []),
      discarded_labels: Map.get(confirm_payload, :discarded_labels, [])
    }
  end

  defp board_paste_confirmation_details(_confirm_payload) do
    %{assign_label: nil, pasted_labels: [], discarded_labels: []}
  end

  defp selection_clipboard_data(assigns) when is_map(assigns) do
    case current_selection_scope(assigns) do
      {:pad, _row, _column} ->
        case selected_pad_assignment(assigns) do
          %{chord_spec: %ChordSpec{} = chord_spec} = assignment ->
            {:ok, :pad, [clipboard_entry(chord_spec, Map.get(assignment, :cluster))]}

          _ ->
            {:error, "Selected pad is empty"}
        end

      {axis, axis_index} when axis in [:row, :column] and is_integer(axis_index) ->
        copied_chords = axis_selection_clipboard_entries(assigns, axis, axis_index)

        if not clipboard_entries_have_chords?(copied_chords) do
          {:error, "Selected #{axis} has no assigned chords"}
        else
          {:ok, axis, copied_chords}
        end

      _ ->
        {:error, "Select a pad, row, or column first"}
    end
  end

  defp selection_clipboard_data(_assigns), do: {:error, "Select a pad, row, or column first"}

  defp axis_selection_clipboard_entries(assigns, axis, axis_index)
       when is_map(assigns) and axis in [:row, :column] and is_integer(axis_index) do
    case selected_matrix(assigns.matrices, assigns.selected_matrix_id) do
      %{chord_matrix: chord_matrix} ->
        positions =
          case axis do
            :row -> for column <- 0..(chord_matrix.number_columns - 1), do: {axis_index, column}
            :column -> for row <- 0..(chord_matrix.number_rows - 1), do: {row, axis_index}
          end

        positions
        |> Enum.map(fn {row, column} ->
          case ChordMatrix.assignment_at(chord_matrix, row, column) do
            %{chord_spec: %ChordSpec{} = chord_spec} = assignment ->
              clipboard_entry(chord_spec, Map.get(assignment, :cluster))

            _ ->
              clipboard_empty_entry()
          end
        end)

      _ ->
        []
    end
  end

  defp axis_selection_clipboard_entries(_assigns, _axis, _axis_index), do: []

  defp perform_board_paste(socket, target_scope, copied_scope, copied_chords)
       when copied_scope in [:pad, :row, :column] and is_list(copied_chords) do
    with {:ok, selected_matrix} <- selected_matrix_record(socket) do
      case target_scope do
        {:pad, row, column} when is_integer(row) and is_integer(column) ->
          paste_board_clipboard_to_pad(
            socket,
            selected_matrix,
            row,
            column,
            copied_scope,
            copied_chords
          )

        {axis, axis_index} when axis in [:row, :column] and is_integer(axis_index) ->
          paste_board_clipboard_to_axis(
            socket,
            selected_matrix,
            axis,
            axis_index,
            copied_scope,
            copied_chords
          )

        _ ->
          {:noreply, put_flash(socket, :error, "Select a pad, row, or column first")}
      end
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Paste failed: #{inspect(reason)}")}
    end
  end

  defp perform_board_paste(socket, _target_scope, _copied_scope, _copied_chords),
    do: {:noreply, put_flash(socket, :error, "Copy a row, column, or pad first")}

  defp paste_board_clipboard_to_pad(
         socket,
         selected_matrix,
         row,
         column,
         copied_scope,
         copied_chords
       )
       when copied_scope in [:pad, :row, :column] and is_list(copied_chords) do
    with entry when not is_nil(entry) <- first_assigned_clipboard_entry(copied_chords),
         %ChordSpec{} = chord_spec <- clipboard_entry_chord_spec(entry),
         {:ok, _record} <-
           ChordMatrices.assign_chord_to_pad(selected_matrix.id, row, column, chord_spec, %{
             source: :board_clipboard
           }),
         {:ok, _record} <-
           ChordMatrices.update_pad_cluster(
             selected_matrix.id,
             row,
             column,
             clipboard_entry_cluster(entry)
           ),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      message =
        if copied_scope == :pad,
          do: "Pasted copied pad chord",
          else: "Pasted first chord from copied #{copied_scope}"

      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(:board_paste_confirm, nil)
       |> assign_keyboard_from_selected_pad()
       |> maybe_refresh_detail_mpe_data()
       |> put_flash(:info, message)}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Nothing to paste")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Paste failed: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Paste failed")}
    end
  end

  defp paste_board_clipboard_to_axis(
         socket,
         selected_matrix,
         axis,
         axis_index,
         copied_scope,
         copied_chords
       )
       when axis in [:row, :column] and copied_scope in [:row, :column] and
              is_list(copied_chords) do
    total_chords = clipboard_entries_chord_count(copied_chords)
    capacity = axis_capacity(selected_matrix, axis)

    with {:ok, _record} <- clear_axis_assignments_for_paste(selected_matrix.id, axis, axis_index),
         {:ok, _group} <-
           drop_axis_overrides_for_paste(
             socket.assigns.group.id,
             selected_matrix.id,
             axis,
             axis_index
           ),
         {:ok, _record} <-
           assign_sparse_entries_to_axis(
             selected_matrix.id,
             axis,
             axis_index,
             Enum.take(copied_chords, capacity)
           ),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      skipped_count = max(length(copied_chords) - capacity, 0)
      target_label = axis_target_label(axis, axis_index)

      message =
        if skipped_count > 0 do
          "Assigned #{min(total_chords, capacity)} chord(s) to #{target_label}. Discarded #{skipped_count} trailing slot(s)."
        else
          "Assigned #{total_chords} chord(s) to #{target_label}."
        end

      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(:board_paste_confirm, nil)
       |> assign_keyboard_from_selected_pad()
       |> maybe_refresh_detail_mpe_data()
       |> put_flash(:info, message)}
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Paste failed: #{inspect(reason)}")}
    end
  end

  defp paste_board_clipboard_to_axis(
         socket,
         selected_matrix,
         axis,
         axis_index,
         :pad,
         copied_chords
       )
       when axis in [:row, :column] and is_list(copied_chords) do
    with entry when not is_nil(entry) <- List.first(copied_chords),
         %ChordSpec{} = chord_spec <- clipboard_entry_chord_spec(entry),
         {:ok, _record} <- clear_axis_assignments_for_paste(selected_matrix.id, axis, axis_index),
         {:ok, _group} <-
           drop_axis_overrides_for_paste(
             socket.assigns.group.id,
             selected_matrix.id,
             axis,
             axis_index
           ),
         {row, column} <- first_pad_coordinates_for_axis(axis, axis_index),
         {:ok, _record} <-
           ChordMatrices.assign_chord_to_pad(selected_matrix.id, row, column, chord_spec, %{
             source: :board_clipboard
           }),
         {:ok, _record} <-
           ChordMatrices.update_pad_cluster(
             selected_matrix.id,
             row,
             column,
             clipboard_entry_cluster(entry)
           ),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group.id) do
      {:noreply,
       socket
       |> refresh_group_page_data(selected_matrix.id)
       |> assign(:board_paste_confirm, nil)
       |> assign_keyboard_from_selected_pad()
       |> maybe_refresh_detail_mpe_data()
       |> put_flash(
         :info,
         "Pasted copied pad into #{axis} #{axis_index + 1}. Existing assignments were cleared first."
       )}
    else
      nil ->
        {:noreply, put_flash(socket, :error, "Nothing to paste")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Paste failed: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Paste failed")}
    end
  end

  defp paste_board_clipboard_to_axis(
         socket,
         _selected_matrix,
         _axis,
         _axis_index,
         _copied_scope,
         _copied_chords
       ),
       do: {:noreply, put_flash(socket, :error, "Copy a row, column, or pad first")}

  defp assign_sparse_entries_to_axis(matrix_id, :row, row_index, entries)
       when is_binary(matrix_id) and is_integer(row_index) and is_list(entries) do
    entries
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, nil}, fn {entry, offset}, _acc ->
      case clipboard_entry_chord_spec(entry) do
        %ChordSpec{} = chord_spec ->
          with {:ok, _record} <-
                 ChordMatrices.assign_chord_to_pad(matrix_id, row_index, offset, chord_spec, %{
                   source: :board_clipboard
                 }),
               {:ok, _record} <-
                 ChordMatrices.update_pad_cluster(
                   matrix_id,
                   row_index,
                   offset,
                   clipboard_entry_cluster(entry)
                 ) do
            {:cont, {:ok, nil}}
          else
            {:error, reason} -> {:halt, {:error, reason}}
          end

        _ ->
          {:cont, {:ok, nil}}
      end
    end)
  end

  defp assign_sparse_entries_to_axis(matrix_id, :column, column_index, entries)
       when is_binary(matrix_id) and is_integer(column_index) and is_list(entries) do
    entries
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, nil}, fn {entry, offset}, _acc ->
      case clipboard_entry_chord_spec(entry) do
        %ChordSpec{} = chord_spec ->
          with {:ok, _record} <-
                 ChordMatrices.assign_chord_to_pad(matrix_id, offset, column_index, chord_spec, %{
                   source: :board_clipboard
                 }),
               {:ok, _record} <-
                 ChordMatrices.update_pad_cluster(
                   matrix_id,
                   offset,
                   column_index,
                   clipboard_entry_cluster(entry)
                 ) do
            {:cont, {:ok, nil}}
          else
            {:error, reason} -> {:halt, {:error, reason}}
          end

        _ ->
          {:cont, {:ok, nil}}
      end
    end)
  end

  defp assign_sparse_entries_to_axis(_matrix_id, _axis, _axis_index, _entries),
    do: {:error, :invalid_params}

  defp clear_axis_assignments_for_paste(matrix_id, :row, row_index),
    do: ChordMatrices.clear_row_assignments(matrix_id, row_index)

  defp clear_axis_assignments_for_paste(matrix_id, :column, column_index),
    do: ChordMatrices.clear_column_assignments(matrix_id, column_index)

  defp drop_axis_overrides_for_paste(group_id, matrix_id, :row, row_index),
    do: ChordMatrixFolders.drop_group_matrix_row_overrides(group_id, matrix_id, row_index)

  defp drop_axis_overrides_for_paste(group_id, matrix_id, :column, column_index),
    do: ChordMatrixFolders.drop_group_matrix_column_overrides(group_id, matrix_id, column_index)

  defp first_pad_coordinates_for_axis(:row, row_index), do: {row_index, 0}
  defp first_pad_coordinates_for_axis(:column, column_index), do: {0, column_index}

  defp pad_cluster_options do
    ["A", "B", "C", "D", "E", "F", "G", "H"]
  end

  defp normalize_pad_cluster(cluster) when is_binary(cluster) do
    cluster
    |> String.trim()
    |> String.upcase()
  end

  defp normalize_pad_cluster(_cluster), do: ""

  defp pad_cluster_label(%{cluster: cluster}) when is_binary(cluster) and cluster != "",
    do: cluster

  defp pad_cluster_label(_assignment), do: nil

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
    active_set_matrix_ids(group)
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

  defp active_set_matrix_ids(%{} = group) do
    case Enum.find(group.sets, &(&1.id == group.active_set_id)) do
      %{matrix_ids: matrix_ids} when is_list(matrix_ids) -> matrix_ids
      _ -> []
    end
  end

  defp active_leader_matrix_id(%{} = group) do
    case Enum.find(group.sets, &(&1.id == group.active_set_id)) do
      %{leader_matrix_id: leader_matrix_id} when is_binary(leader_matrix_id) -> leader_matrix_id
      _ -> nil
    end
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
                 axis: axis,
                 axis_index: axis_index,
                 overflow_axis_label: overflow_axis_label(axis),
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

  defp assign_progression_to_selection(socket, progression_id, axis, axis_index, overflow_mode)
       when axis in [:row, :column] and overflow_mode in [:truncate, :continue] do
    with {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
         {:ok, selected_matrix} <- selected_matrix_record(socket) do
      total_chords = length(progression.chords)
      capacity = axis_capacity(selected_matrix, axis)

      case overflow_mode do
        :truncate ->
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

        :continue ->
          persist_progression_assignment_with_overflow(
            socket,
            selected_matrix,
            progression_id,
            progression,
            axis,
            axis_index,
            total_chords
          )
      end
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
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
              "Assigned #{assigned_count} chord(s) to #{target_label}. Discarded #{skipped_count} trailing chord(s)."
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

  defp persist_progression_assignment_with_overflow(
         socket,
         selected_matrix,
         progression_id,
         progression,
         axis,
         axis_index,
         total_chords
       ) do
    result =
      case axis do
        :row ->
          ChordMatrices.assign_progression_to_row_with_overflow(
            selected_matrix.id,
            axis_index,
            progression_id,
            progression.name,
            progression.chords
          )

        :column ->
          ChordMatrices.assign_progression_to_column_with_overflow(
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
          total_capacity = axis_overflow_capacity(selected_matrix, axis, axis_index)
          assigned_count = min(total_chords, total_capacity)
          skipped_count = max(total_chords - total_capacity, 0)
          target_label = axis_target_label(axis, axis_index)

          message =
            if skipped_count > 0 do
              "Assigned #{assigned_count} chord(s) starting at #{target_label} and continuing into #{overflow_axis_label(axis)}. Discarded #{skipped_count} trailing chord(s)."
            else
              "Assigned #{assigned_count} chord(s) starting at #{target_label} and continuing into #{overflow_axis_label(axis)}."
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

  defp axis_overflow_capacity(%{chord_matrix: chord_matrix}, :row, row_index) do
    max(chord_matrix.number_rows - row_index, 0) * chord_matrix.number_columns
  end

  defp axis_overflow_capacity(%{chord_matrix: chord_matrix}, :column, column_index) do
    max(chord_matrix.number_columns - column_index, 0) * chord_matrix.number_rows
  end

  defp overflow_axis_label(:row), do: "the next rows"
  defp overflow_axis_label(:column), do: "the next columns"

  defp default_specify_progression_values do
    %{
      "name" => "In-place Progression",
      "chords" => [],
      "transforms" => []
    }
  end

  defp default_specify_progression_transform("ensure_bass_ascending") do
    %{"id" => "ensure_bass_ascending", "opts" => %{"include_foreign_bass" => false}}
  end

  defp default_specify_progression_transform("transpose_all") do
    %{"id" => "transpose_all", "opts" => %{"semitones" => 12}}
  end

  defp default_specify_progression_transform("reorder_chord_progression") do
    %{"id" => "reorder_chord_progression", "opts" => %{"order" => []}}
  end

  defp default_specify_progression_transform("delete_chords_from_progression") do
    %{"id" => "delete_chords_from_progression", "opts" => %{"deleted_indices" => []}}
  end

  defp default_specify_progression_transform("append_chord") do
    %{"id" => "append_chord", "opts" => %{"chord" => default_pad_chord_values()}}
  end

  defp default_specify_progression_transform("append_scale_generated_chords") do
    %{
      "id" => "append_scale_generated_chords",
      "opts" => %{
        "tonic" => "c",
        "family" => "major",
        "scale_mode" => "1",
        "strategy" => "tertian",
        "shape" => "triad"
      }
    }
  end

  defp default_specify_progression_transform(_),
    do: default_specify_progression_transform("append_chord")

  defp build_specify_progression_values_from_selection(selected_matrix, axis, axis_index)
       when axis in [:row, :column] and is_integer(axis_index) do
    chord_matrix = selected_matrix.chord_matrix

    positions =
      case axis do
        :row ->
          for column <- 0..(chord_matrix.number_columns - 1), do: {axis_index, column}

        :column ->
          for row <- 0..(chord_matrix.number_rows - 1), do: {row, axis_index}
      end

    seeded_chords =
      positions
      |> Enum.flat_map(fn {row, column} ->
        case ChordMatrix.assignment_at(chord_matrix, row, column) do
          %{chord_spec: %ChordSpec{} = chord_spec} -> [pad_chord_values_from_spec(chord_spec)]
          _ -> []
        end
      end)

    %{
      "name" => "In-place Progression",
      "chords" => seeded_chords,
      "transforms" => []
    }
  end

  defp build_specify_progression_values_from_selection(_selected_matrix, _axis, _axis_index),
    do: default_specify_progression_values()

  defp normalize_specify_progression_values(params, current_values)
       when is_map(params) and is_map(current_values) do
    current_name = Map.get(current_values, "name", "In-place Progression")

    name =
      params
      |> Map.get("name", current_name)
      |> to_string()
      |> String.trim()

    chord_params =
      if Map.has_key?(params, "chords") do
        Map.get(params, "chords", %{})
      else
        Map.get(current_values, "chords", [])
      end

    transform_params =
      if Map.has_key?(params, "transforms") do
        Map.get(params, "transforms", [])
      else
        Map.get(current_values, "transforms", [])
      end

    chords =
      chord_params
      |> normalize_specify_progression_chords()

    %{
      "name" => if(name == "", do: "In-place Progression", else: name),
      "chords" => chords,
      "transforms" => normalize_specify_progression_transforms(transform_params)
    }
  end

  defp normalize_specify_progression_values(params, _current_values) when is_map(params),
    do: normalize_specify_progression_values(params)

  defp normalize_specify_progression_values(_params), do: default_specify_progression_values()

  defp normalize_specify_progression_chords(chords) when is_list(chords) do
    chords
    |> Enum.map(&normalize_single_pad_chord_values/1)
  end

  defp normalize_specify_progression_chords(chords) when is_map(chords) do
    if Map.has_key?(chords, "root") or Map.has_key?(chords, :root) do
      [normalize_single_pad_chord_values(chords)]
    else
      chords
      |> Enum.sort_by(fn {index, _values} ->
        case Integer.parse(to_string(index)) do
          {parsed, ""} -> parsed
          _ -> 999_999
        end
      end)
      |> Enum.map(fn {_index, values} -> values end)
      |> normalize_specify_progression_chords()
    end
  end

  defp normalize_specify_progression_chords(_chords), do: []

  defp normalize_specify_progression_transforms(transforms) when is_list(transforms) do
    transforms
    |> Enum.map(fn transform ->
      transform = Map.new(transform, fn {key, value} -> {to_string(key), value} end)
      id = normalize_specify_progression_transform_id(Map.get(transform, "id", "append_chord"))
      opts = normalize_specify_progression_transform_opts(id, Map.get(transform, "opts", %{}))
      %{"id" => id, "opts" => opts}
    end)
  end

  defp normalize_specify_progression_transforms(transforms) when is_map(transforms) do
    transforms
    |> Enum.sort_by(fn {index, _values} ->
      case Integer.parse(to_string(index)) do
        {parsed, ""} -> parsed
        _ -> 999_999
      end
    end)
    |> Enum.map(fn {_index, values} -> values end)
    |> normalize_specify_progression_transforms()
  end

  defp normalize_specify_progression_transforms(_transforms), do: []

  defp normalize_specify_progression_transform_id(id)
       when id in @specify_progression_transform_ids,
       do: id

  defp normalize_specify_progression_transform_id(_id), do: "append_chord"

  defp normalize_specify_progression_transform_opts("append_chord", opts) do
    opts = if is_map(opts), do: opts, else: %{}
    normalized_opts = Map.new(opts, fn {key, value} -> {to_string(key), value} end)

    chord_values = normalize_single_pad_chord_values(Map.get(normalized_opts, "chord", %{}))

    %{"chord" => chord_values}
  end

  defp normalize_specify_progression_transform_opts("append_scale_generated_chords", opts) do
    opts = if is_map(opts), do: opts, else: %{}

    tonic = opts |> Map.get("tonic", "c") |> to_string()
    family = opts |> Map.get("family", "major") |> to_string()
    scale_mode = opts |> Map.get("scale_mode", "1") |> to_string()
    strategy = opts |> Map.get("strategy", "tertian") |> to_string()
    shape = opts |> Map.get("shape", "triad") |> to_string()

    %{
      "tonic" => tonic,
      "family" => family,
      "scale_mode" => scale_mode,
      "strategy" => strategy,
      "shape" => shape
    }
  end

  defp normalize_specify_progression_transform_opts("transpose_all", opts) do
    opts = if is_map(opts), do: opts, else: %{}

    semitones =
      case Map.get(opts, "semitones") do
        nil -> "12"
        value -> to_string(value)
      end

    %{"semitones" => semitones}
  end

  defp normalize_specify_progression_transform_opts("ensure_bass_ascending", opts) do
    opts = if is_map(opts), do: opts, else: %{}

    include_foreign_bass =
      case Map.get(opts, "include_foreign_bass") do
        value when value in [true, "true", "1", 1, "on"] -> "true"
        _ -> "false"
      end

    %{"include_foreign_bass" => include_foreign_bass == "true"}
  end

  defp normalize_specify_progression_transform_opts("reorder_chord_progression", opts) do
    opts = if is_map(opts), do: opts, else: %{}

    order =
      opts
      |> Map.get("order", [])
      |> normalize_integer_list()

    %{"order" => order}
  end

  defp normalize_specify_progression_transform_opts("delete_chords_from_progression", opts) do
    opts = if is_map(opts), do: opts, else: %{}

    deleted_indices =
      opts
      |> Map.get("deleted_indices", [])
      |> normalize_integer_list()

    %{"deleted_indices" => deleted_indices}
  end

  defp normalize_specify_progression_transform_opts(_id, _opts),
    do: normalize_specify_progression_transform_opts("append_chord", %{})

  defp specify_progression_name(values) when is_map(values) do
    values
    |> Map.get("name", "In-place Progression")
    |> to_string()
    |> String.trim()
    |> case do
      "" -> "In-place Progression"
      name -> name
    end
  end

  defp specify_progression_chord_specs(values) when is_map(values) do
    values
    |> Map.get("chords", [])
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {chord_values, index}, {:ok, acc} ->
      case pad_chord_spec_from_values(chord_values) do
        {:ok, chord_spec} -> {:cont, {:ok, [chord_spec | acc]}}
        {:error, reason} -> {:halt, {:error, {:invalid_chord, index, reason}}}
      end
    end)
    |> case do
      {:ok, chord_specs} -> {:ok, Enum.reverse(chord_specs)}
      error -> error
    end
  end

  defp specify_progression_stage_progressions(values) when is_map(values) do
    with {:ok, source_specs} <- specify_progression_chord_specs(values) do
      source_progression = %ChordProgression{
        name: "In-place Source",
        description: "",
        chords: source_specs
      }

      values
      |> Map.get("transforms", [])
      |> Enum.with_index()
      |> Enum.reduce_while({:ok, [source_progression]}, fn {transform, transform_index},
                                                           {:ok, acc} ->
        current_progression = List.last(acc)

        case apply_specify_progression_transform(current_progression, transform) do
          {:ok, next_progression} -> {:cont, {:ok, acc ++ [next_progression]}}
          {:error, reason} -> {:halt, {:error, {:invalid_transform, transform_index, reason}}}
        end
      end)
    end
  end

  defp specify_progression_stage_progressions(_values),
    do: {:error, "Invalid progression values"}

  defp apply_specify_progression_transform(%ChordProgression{} = progression, %{
         "id" => "append_chord",
         "opts" => opts
       }) do
    chord_values = Map.get(opts, "chord", %{})

    with true <- is_map(chord_values),
         {:ok, chord_spec} <- pad_chord_spec_from_values(chord_values),
         middleware <- AppendChord.middleware(chord_spec: chord_spec),
         {:ok, %ChordProgression{} = transformed} <- middleware.(progression) do
      {:ok, transformed}
    else
      false -> {:error, :invalid_chord}
      other -> other
    end
  end

  defp apply_specify_progression_transform(%ChordProgression{} = progression, %{
         "id" => "transpose_all",
         "opts" => opts
       }) do
    semitones = parse_integer_value(Map.get(opts, "semitones", 12), 12)

    middleware = TransposeAll.middleware(semitones: semitones)

    case middleware.(progression) do
      {:ok, %ChordProgression{} = transformed} -> {:ok, transformed}
      other -> other
    end
  end

  defp apply_specify_progression_transform(%ChordProgression{} = progression, %{
         "id" => "ensure_bass_ascending",
         "opts" => opts
       }) do
    include_foreign_bass =
      Map.get(opts, "include_foreign_bass", false) in [true, "true", "1", 1, "on"]

    middleware = EnsureBassAscending.middleware(include_foreign_bass: include_foreign_bass)

    case middleware.(progression) do
      {:ok, %ChordProgression{} = transformed} -> {:ok, transformed}
      other -> other
    end
  end

  defp apply_specify_progression_transform(%ChordProgression{} = progression, %{
         "id" => "reorder_chord_progression",
         "opts" => opts
       }) do
    order =
      opts
      |> Map.get("order", [])
      |> normalize_reorder_order(length(progression.chords))

    middleware = ReorderChordProgression.middleware(order: order)

    case middleware.(progression) do
      {:ok, %ChordProgression{} = transformed} -> {:ok, transformed}
      other -> other
    end
  end

  defp apply_specify_progression_transform(%ChordProgression{} = progression, %{
         "id" => "delete_chords_from_progression",
         "opts" => opts
       }) do
    deleted_indices =
      opts
      |> Map.get("deleted_indices", [])
      |> normalize_deleted_indices(length(progression.chords))

    middleware = DeleteChordsFromProgression.middleware(deleted_indices: deleted_indices)

    case middleware.(progression) do
      {:ok, %ChordProgression{} = transformed} -> {:ok, transformed}
      other -> other
    end
  end

  defp apply_specify_progression_transform(%ChordProgression{} = progression, %{
         "id" => "append_scale_generated_chords",
         "opts" => opts
       }) do
    with {:ok, tonic} <- parse_tonic(Map.get(opts, "tonic")),
         {:ok, family} <- parse_family(Map.get(opts, "family"), ScaleRegistry.all()),
         {:ok, mode} <- parse_scale_mode(Map.get(opts, "scale_mode")),
         {:ok, strategy} <-
           parse_strategy(Map.get(opts, "strategy"), Scale.chord_strategy_options()),
         {:ok, shape} <-
           parse_shape_for_strategy(
             Map.get(opts, "shape"),
             Map.get(opts, "strategy"),
             Scale.chord_strategy_options()
           ) do
      middleware =
        AppendScaleGeneratedChords.middleware(
          scale: %{tonic: tonic, family: family, mode: mode},
          strategy: strategy,
          shape: shape,
          spelling_mode: :practical,
          render_defaults: %{octave: 3, inversion: 0}
        )

      case middleware.(progression) do
        {:ok, %ChordProgression{} = transformed} -> {:ok, transformed}
        other -> other
      end
    end
  end

  defp apply_specify_progression_transform(_progression, _transform),
    do: {:error, :invalid_transform}

  defp insert_specify_progression_transform_after_stage(transforms, stage_index_param, transform)
       when is_list(transforms) do
    max_stage_index = max(length(transforms), 0)

    stage_index =
      min(max(parse_non_negative_integer_value(stage_index_param), 0), max_stage_index)

    insert_index = min(max(stage_index + 1, 0), length(transforms))
    List.insert_at(transforms, insert_index, transform)
  end

  defp insert_specify_progression_transform_after_stage(
         _transforms,
         _stage_index_param,
         transform
       ),
       do: [transform]

  defp update_specify_progression_transform_opts(values, index_param, updater)
       when is_map(values) and is_function(updater, 1) do
    transforms = Map.get(values, "transforms", [])
    target_index = parse_non_negative_integer_value(index_param)

    updated_transforms =
      transforms
      |> Enum.with_index()
      |> Enum.map(fn {transform, index} ->
        if index == target_index do
          Map.put(transform, "opts", updater.(Map.get(transform, "opts", %{})))
        else
          transform
        end
      end)

    Map.put(values, "transforms", updated_transforms)
  end

  defp update_specify_progression_transform_opts(values, _index_param, _updater), do: values

  defp normalize_reorder_order(order, chord_count)
       when is_integer(chord_count) and chord_count >= 0 do
    base =
      order
      |> normalize_integer_list()
      |> Enum.filter(&(&1 >= 0 and &1 < chord_count))
      |> Enum.uniq()

    missing =
      if chord_count > 0 do
        Enum.to_list(0..(chord_count - 1))
      else
        []
      end
      |> Enum.reject(&(&1 in base))

    base ++ missing
  end

  defp normalize_reorder_order(_order, _chord_count), do: []

  defp normalize_deleted_indices(indices, chord_count)
       when is_integer(chord_count) and chord_count >= 0 do
    indices
    |> normalize_integer_list()
    |> Enum.filter(&(&1 >= 0 and &1 < chord_count))
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp normalize_deleted_indices(_indices, _chord_count), do: []

  defp normalize_integer_list(values) when is_list(values) do
    values
    |> Enum.map(&parse_non_negative_integer_value(&1, -1))
    |> Enum.filter(&(&1 >= 0))
  end

  defp normalize_integer_list(values) when is_map(values) do
    values
    |> Map.values()
    |> normalize_integer_list()
  end

  defp normalize_integer_list(_values), do: []

  defp normalize_single_pad_chord_values(chord_values) when is_map(chord_values) do
    normalized_values =
      Map.new(chord_values, fn {key, value} -> {to_string(key), to_string(value || "")} end)

    default_pad_chord_values()
    |> Map.merge(normalized_values)
    |> normalize_pad_chord_values()
  end

  defp normalize_single_pad_chord_values(_), do: default_pad_chord_values()

  defp move_item_by_position(items, position, delta) when is_list(items) do
    target = position + delta

    if position >= 0 and position < length(items) and target >= 0 and target < length(items) do
      value = Enum.at(items, position)

      items
      |> List.delete_at(position)
      |> List.insert_at(target, value)
    else
      items
    end
  end

  defp move_item_by_position(items, _position, _delta), do: items

  defp parse_non_negative_integer_value(value, default \\ 0) do
    case Integer.parse(to_string(value)) do
      {parsed, ""} when parsed >= 0 -> parsed
      _ -> default
    end
  end

  defp parse_integer_value(value, default) do
    case Integer.parse(to_string(value)) do
      {parsed, ""} -> parsed
      _ -> default
    end
  end

  defp parse_tonic(value) when is_binary(value) do
    case Map.get(@pitch_class_from_param, value) do
      nil -> {:error, :invalid_tonic}
      tonic -> {:ok, tonic}
    end
  end

  defp parse_tonic(_), do: {:error, :invalid_tonic}

  defp parse_family(value, families) when is_binary(value) and is_list(families) do
    case Enum.find(families, &(Atom.to_string(&1.id) == value)) do
      %{id: id} -> {:ok, id}
      _ -> {:error, :invalid_family}
    end
  end

  defp parse_family(_, _), do: {:error, :invalid_family}

  defp parse_scale_mode(value) when is_integer(value) and value > 0, do: {:ok, value}

  defp parse_scale_mode(value) do
    case Integer.parse(to_string(value)) do
      {mode, ""} when mode > 0 -> {:ok, mode}
      _ -> {:error, :invalid_scale_mode}
    end
  end

  defp parse_strategy(value, strategies) when is_binary(value) and is_list(strategies) do
    case Enum.find(strategies, &(Atom.to_string(&1.id) == value)) do
      %{id: id} -> {:ok, id}
      _ -> {:error, :invalid_strategy}
    end
  end

  defp parse_strategy(_, _), do: {:error, :invalid_strategy}

  defp parse_shape_for_strategy(shape_value, selected_strategy, strategies) do
    with {:ok, shape} <- parse_shape(shape_value),
         {:ok, allowed_shapes} <- strategy_shapes(selected_strategy, strategies),
         true <- shape in allowed_shapes do
      {:ok, shape}
    else
      _ -> {:error, :invalid_shape}
    end
  end

  defp parse_shape(value) do
    case Enum.find(@shape_order, &(Atom.to_string(&1) == to_string(value))) do
      nil -> {:error, :invalid_shape}
      shape -> {:ok, shape}
    end
  end

  defp strategy_shapes(selected_strategy, strategies) when is_binary(selected_strategy) do
    case Enum.find(strategies, &(Atom.to_string(&1.id) == selected_strategy)) do
      nil -> {:error, :invalid_strategy}
      strategy -> {:ok, Map.get(strategy, :shapes, [])}
    end
  end

  defp strategy_shapes(_, _), do: {:error, :invalid_strategy}

  defp source_scale_family_options(families, opts) do
    selected_family = Map.get(opts, "family", "major")

    Enum.map(families, fn family ->
      %{
        value: Atom.to_string(family.id),
        label: family.name,
        selected: Atom.to_string(family.id) == selected_family
      }
    end)
  end

  defp source_scale_mode_options(families, opts) do
    selected_family = Map.get(opts, "family", "major")
    selected_mode = Map.get(opts, "scale_mode", "1")

    case Enum.find(families, &(Atom.to_string(&1.id) == selected_family)) do
      %{mode_names: mode_names} when is_map(mode_names) and map_size(mode_names) > 0 ->
        mode_names
        |> Enum.sort_by(fn {mode_idx, _name} -> mode_idx end)
        |> Enum.map(fn {mode_idx, mode_name} ->
          mode_value = Integer.to_string(mode_idx)

          %{
            value: mode_value,
            label: "#{mode_idx} - #{mode_name}",
            selected: mode_value == selected_mode
          }
        end)

      _ ->
        []
    end
  end

  defp source_strategy_options(strategies, opts) do
    selected_strategy = Map.get(opts, "strategy", "tertian")

    Enum.map(strategies, fn strategy ->
      %{
        value: Atom.to_string(strategy.id),
        label: strategy.label,
        selected: Atom.to_string(strategy.id) == selected_strategy
      }
    end)
  end

  defp source_shape_options(strategies, opts) do
    selected_strategy = Map.get(opts, "strategy", "tertian")
    selected_shape = Map.get(opts, "shape", "triad")

    case Enum.find(strategies, &(Atom.to_string(&1.id) == selected_strategy)) do
      nil ->
        []

      strategy ->
        strategy.shapes
        |> order_shapes()
        |> Enum.map(fn shape ->
          %{
            value: Atom.to_string(shape),
            label: chord_kind_label(shape),
            selected: Atom.to_string(shape) == selected_shape
          }
        end)
    end
  end

  defp order_shapes(shapes) when is_list(shapes) do
    Enum.sort_by(shapes, fn shape ->
      Enum.find_index(@shape_order, &(&1 == shape)) || 999
    end)
  end

  defp order_shapes(_), do: []

  defp chord_kind_label(:triad), do: "Triad"
  defp chord_kind_label(:seventh), do: "Seventh"
  defp chord_kind_label(:add6), do: "Add 6"
  defp chord_kind_label(:six_nine), do: "6/9"
  defp chord_kind_label(:ninth), do: "9th"
  defp chord_kind_label(:eleventh), do: "11th"
  defp chord_kind_label(:thirteenth), do: "13th"
  defp chord_kind_label(_), do: "Chord"

  defp specify_progression_transform_groups do
    [
      %{label: "GENERATION", ids: ["append_chord", "append_scale_generated_chords"]},
      %{label: "HARMONY", ids: ["ensure_bass_ascending", "transpose_all"]},
      %{label: "STRUCTURE", ids: ["reorder_chord_progression", "delete_chords_from_progression"]}
    ]
  end

  defp specify_progression_transform_ids, do: @specify_progression_transform_ids

  defp specify_progression_transform_icon("ensure_bass_ascending"), do: "hero-arrow-trending-up"
  defp specify_progression_transform_icon("transpose_all"), do: "hero-arrows-up-down"
  defp specify_progression_transform_icon("reorder_chord_progression"), do: "hero-queue-list"
  defp specify_progression_transform_icon("delete_chords_from_progression"), do: "hero-trash"
  defp specify_progression_transform_icon("append_chord"), do: "hero-plus-circle"
  defp specify_progression_transform_icon("append_scale_generated_chords"), do: "hero-sparkles"
  defp specify_progression_transform_icon(_), do: "hero-cog-6-tooth"

  defp specify_progression_transform_label("append_chord"), do: "Append Chord"

  defp specify_progression_transform_label("append_scale_generated_chords"),
    do: "Append Scale-Generated Chords"

  defp specify_progression_transform_label("transpose_all"), do: "Transpose All"
  defp specify_progression_transform_label("ensure_bass_ascending"), do: "Ensure Bass Ascending"

  defp specify_progression_transform_label("reorder_chord_progression"),
    do: "Reorder Chord Progression"

  defp specify_progression_transform_label("delete_chords_from_progression"),
    do: "Delete Chords From Progression"

  defp specify_progression_transform_label(_), do: "Unknown"

  defp format_specify_progression_reason(reason) when is_binary(reason), do: reason
  defp format_specify_progression_reason(reason), do: inspect(reason)

  defp pad_chord_context_action_label(assigns) do
    if selected_pad_has_chord?(assigns), do: "Edit Chord...", else: "Specify Chord..."
  end

  defp progression_context_action_label(assigns) do
    if selection_axis_has_chords?(assigns),
      do: "Edit Chord Progression...",
      else: "Specify Chord Progression..."
  end

  defp progression_modal_title(assigns) do
    if selection_axis_has_chords?(assigns),
      do: "Edit Chord Progression",
      else: "Specify Chord Progression"
  end

  defp selection_axis_has_chords?(assigns) when is_map(assigns) do
    case current_selection_scope(assigns) do
      {axis, axis_index} when axis in [:row, :column] and is_integer(axis_index) ->
        axis_selection_seed_chords(assigns, axis, axis_index) != []

      _ ->
        false
    end
  end

  defp selection_axis_has_chords?(_assigns), do: false

  defp axis_selection_seed_chords(assigns, axis, axis_index)
       when axis in [:row, :column] and is_integer(axis_index) do
    case selected_matrix(assigns.matrices, assigns.selected_matrix_id) do
      %{chord_matrix: chord_matrix} ->
        positions =
          case axis do
            :row -> for column <- 0..(chord_matrix.number_columns - 1), do: {axis_index, column}
            :column -> for row <- 0..(chord_matrix.number_rows - 1), do: {row, axis_index}
          end

        positions
        |> Enum.flat_map(fn {row, column} ->
          case ChordMatrix.assignment_at(chord_matrix, row, column) do
            %{chord_spec: %ChordSpec{} = chord_spec} -> [pad_chord_values_from_spec(chord_spec)]
            _ -> []
          end
        end)

      _ ->
        []
    end
  end

  defp axis_selection_seed_chords(_assigns, _axis, _axis_index), do: []

  defp pad_chord_modal_title(assigns) do
    if selected_pad_has_chord?(assigns), do: "Edit Chord", else: "Specify Chord"
  end

  defp selected_pad_has_chord?(assigns) when is_map(assigns) do
    match?(%{chord_spec: %ChordSpec{}}, selected_pad_assignment(assigns))
  end

  defp selected_pad_has_chord?(_assigns), do: false

  defp selected_pad_assignment(%{selected_pad: {row, column}} = assigns)
       when is_integer(row) and is_integer(column) do
    case selected_matrix(assigns.matrices, assigns.selected_matrix_id) do
      %{chord_matrix: chord_matrix} -> ChordMatrix.assignment_at(chord_matrix, row, column)
      _ -> nil
    end
  end

  defp selected_pad_assignment(_assigns), do: nil

  defp merge_pad_chord_params(form, params) when is_map(params) do
    defaults = default_pad_chord_values()

    current_values =
      defaults
      |> Enum.reduce(%{}, fn {key, fallback}, acc ->
        atom_key = String.to_atom(key)

        value =
          case form[atom_key] do
            nil -> fallback
            field -> to_string(field.value || fallback)
          end

        Map.put(acc, key, value)
      end)

    Map.merge(current_values, params)
  end

  defp maybe_update_specify_pad_chord_form(socket, nil), do: socket

  defp maybe_update_specify_pad_chord_form(socket, updates) when is_map(updates) do
    update_specify_pad_chord_form(socket, updates)
  end

  defp update_specify_pad_chord_form(socket, updates) when is_map(updates) do
    merged_params =
      socket.assigns.specify_pad_chord_form
      |> merge_pad_chord_params(updates)
      |> normalize_pad_chord_values()

    socket
    |> assign(:specify_pad_chord_form, to_form(merged_params, as: :pad_chord))
    |> assign(:specify_pad_chord_error, nil)
  end

  defp pad_chord_form_values(form) do
    form
    |> merge_pad_chord_params(%{})
    |> sanitize_pad_chord_values()
  end

  defp default_pad_chord_values do
    %ChordSpecParameters{}
    |> ChordSpecParameters.to_values_map()
    |> sanitize_pad_chord_values()
  end

  defp normalize_pad_chord_values(values) when is_map(values) do
    min_voice_count = pad_chord_minimum_voice_count(values)

    values
    |> sanitize_pad_chord_values()
    |> normalize_pad_chord_voice_count_value(min_voice_count)
    |> normalize_pad_chord_range_values()
  end

  defp normalize_pad_chord_values(values), do: values

  defp normalize_pad_chord_voice_count_value(values, min_voice_count)
       when is_map(values) and is_integer(min_voice_count) do
    case parse_integer_or_nil(Map.get(values, "voice_count")) do
      nil ->
        values

      count when count < min_voice_count ->
        Map.put(values, "voice_count", Integer.to_string(min_voice_count))

      count when count > 12 ->
        Map.put(values, "voice_count", "12")

      _ ->
        values
    end
  end

  defp normalize_pad_chord_voice_count_value(values, _min_voice_count), do: values

  defp normalize_pad_chord_range_values(values) when is_map(values) do
    range_min = parse_integer_or_nil(Map.get(values, "range_min"))
    range_max = parse_integer_or_nil(Map.get(values, "range_max"))

    case {range_min, range_max} do
      {min_value, max_value}
      when is_integer(min_value) and is_integer(max_value) and min_value > max_value ->
        values
        |> Map.put("range_min", Integer.to_string(max_value))
        |> Map.put("range_max", Integer.to_string(min_value))

      _ ->
        values
    end
  end

  defp normalize_pad_chord_range_values(values), do: values

  defp sanitize_pad_chord_values(values) when is_map(values) do
    case Map.get(values, "foreign_bass_pitch_class") do
      value when value in ["nil", nil] -> Map.put(values, "foreign_bass_pitch_class", "")
      _ -> values
    end
  end

  defp sanitize_pad_chord_values(values), do: values

  defp pad_chord_values_from_spec(%ChordSpec{} = chord_spec) do
    params = %ChordSpecParameters{
      harmonic_identity: chord_spec.harmonic_identity,
      octave: chord_spec.octave,
      inversion: chord_spec.inversion,
      voicing_type: chord_spec.voicing.type,
      inversion_resolution_mode: chord_spec.voicing.inversion_resolution_mode,
      center_note: chord_spec.voicing.center_note,
      range_min: chord_spec.voicing.range_min,
      range_max: chord_spec.voicing.range_max,
      voice_count: chord_spec.voicing.voice_count,
      doubling: chord_spec.voicing.doubling,
      foreign_bass_mode: foreign_bass_mode_from_spec(chord_spec),
      foreign_bass_octave: foreign_bass_octave_from_spec(chord_spec)
    }

    params
    |> ChordSpecParameters.to_values_map()
    |> sanitize_pad_chord_values()
  end

  defp foreign_bass_mode_from_spec(%ChordSpec{foreign_bass: %{mode: mode}}) when is_atom(mode),
    do: mode

  defp foreign_bass_mode_from_spec(_chord_spec), do: :relative

  defp foreign_bass_octave_from_spec(%ChordSpec{foreign_bass: %{octave: octave}})
       when is_integer(octave),
       do: octave

  defp foreign_bass_octave_from_spec(_chord_spec), do: 0

  defp pad_chord_quality_tiles, do: @pad_chord_quality_tiles

  defp pad_chord_quality_values do
    @pad_chord_quality_tiles
    |> Enum.map(& &1.value)
    |> MapSet.new()
  end

  defp pad_chord_doubling_modes do
    [
      %{value: "auto", label: "Auto"},
      %{value: "root", label: "Root"},
      %{value: "top", label: "Top"},
      %{value: "third", label: "Third"},
      %{value: "fifth", label: "Fifth"},
      %{value: "guide_tones", label: "Guide"},
      %{value: "bass", label: "Bass"}
    ]
  end

  defp pad_chord_doubling_values do
    pad_chord_doubling_modes()
    |> Enum.map(& &1.value)
    |> MapSet.new()
  end

  defp pad_chord_pitch_class_from_keyboard(value) do
    case value do
      "c" -> "c"
      "d_flat" -> "d_flat"
      "d" -> "d"
      "e_flat" -> "e_flat"
      "e" -> "e"
      "f" -> "f"
      "g_flat" -> "g_flat"
      "g" -> "g"
      "a_flat" -> "a_flat"
      "a" -> "a"
      "b_flat" -> "b_flat"
      "b" -> "b"
      _ -> nil
    end
  end

  defp pad_chord_selected_root_keyboard_key(values) do
    values
    |> Map.get("root")
    |> pad_chord_keyboard_root_from_param()
  end

  defp pad_chord_selected_foreign_bass_keyboard_key(values) do
    values
    |> Map.get("foreign_bass_pitch_class")
    |> pad_chord_keyboard_root_from_param()
  end

  defp pad_chord_keyboard_root_from_param(root_param) when is_binary(root_param) do
    case root_param do
      "c" -> "c"
      "c_sharp" -> "d_flat"
      "d_flat" -> "d_flat"
      "d" -> "d"
      "d_sharp" -> "e_flat"
      "e_flat" -> "e_flat"
      "e" -> "e"
      "f_flat" -> "e"
      "e_sharp" -> "f"
      "f" -> "f"
      "f_sharp" -> "g_flat"
      "g_flat" -> "g_flat"
      "g" -> "g"
      "g_sharp" -> "a_flat"
      "a_flat" -> "a_flat"
      "a" -> "a"
      "a_sharp" -> "b_flat"
      "b_flat" -> "b_flat"
      "b" -> "b"
      "b_sharp" -> "c"
      _ -> nil
    end
  end

  defp pad_chord_keyboard_root_from_param(_root_param), do: nil

  defp pad_chord_identity_summary(values) when is_map(values) do
    root = Map.get(values, "root", "?")
    quality = Map.get(values, "quality", "?")

    root_label =
      case root do
        value when is_binary(value) and value != "" ->
          value
          |> String.replace("_flat", "b")
          |> String.replace("_sharp", "#")
          |> String.upcase()

        _ ->
          "?"
      end

    slash_bass =
      case Map.get(values, "foreign_bass_pitch_class", "") do
        bass when is_binary(bass) and bass != "" and bass != root ->
          "/" <>
            (bass
             |> String.replace("_flat", "b")
             |> String.replace("_sharp", "#")
             |> String.upcase())

        _ ->
          ""
      end

    symbol = "#{root_label}#{quality}#{slash_bass}"
    "#{symbol} | Root #{root_label} | Quality #{quality}"
  end

  defp pad_chord_minimum_voice_count(values) when is_map(values) do
    case Map.get(values, "quality") do
      quality when is_binary(quality) ->
        try do
          quality
          |> String.to_existing_atom()
          |> ChordSpec.min_voice_count_for_quality()
        rescue
          ArgumentError -> 1
          KeyError -> 1
        end

      _ ->
        1
    end
  end

  defp pad_chord_minimum_voice_count(_values), do: 1

  defp pad_chord_voice_count_slider_value(values) do
    min_voice_count = pad_chord_minimum_voice_count(values)

    case parse_integer_or_nil(Map.get(values, "voice_count")) do
      nil -> min_voice_count
      count -> count |> max(min_voice_count) |> min(12)
    end
  end

  defp pad_chord_preview_result(values) when is_map(values) do
    case pad_chord_spec_from_values(values) do
      {:ok, chord_spec} -> Resolver.resolve_steps(chord_spec)
      _ -> nil
    end
  rescue
    _ -> nil
  end

  defp pad_chord_preview_notes(nil), do: []

  defp pad_chord_preview_notes(result) when is_map(result) do
    result
    |> Map.get(:final_notes, [])
    |> Enum.filter(&is_integer/1)
    |> Enum.uniq()
  end

  defp pad_chord_preview_notes(_result), do: []

  defp pad_chord_preview_keyboard_keys(values, result) do
    center_note = parse_integer_or_nil(Map.get(values, "center_note"))
    range_min = parse_integer_or_nil(Map.get(values, "range_min"))
    range_max = parse_integer_or_nil(Map.get(values, "range_max"))

    MenschWeb.FullPianoKeyboard.key_maps(
      active_notes: pad_chord_preview_notes(result),
      resolved_notes: Map.get(result || %{}, :resolved_chord_tones, []),
      inverted_notes: Map.get(result || %{}, :inverted_chord_tones, []),
      voiced_notes: Map.get(result || %{}, :voiced_chord_tones, []),
      foreign_bass_note: Map.get(result || %{}, :foreign_bass_note),
      center_note: center_note,
      range_min: range_min,
      range_max: range_max
    )
  end

  defp pad_chord_slider_note_value(values, key, default_value)
       when is_map(values) and is_binary(key) do
    case Map.get(values, key) do
      nil ->
        default_value

      "" ->
        default_value

      value when is_integer(value) ->
        value

      value when is_binary(value) ->
        case Integer.parse(value) do
          {parsed, ""} -> parsed
          _ -> default_value
        end

      _ ->
        default_value
    end
  end

  defp pad_chord_slider_note_text(values, key, default_value) do
    midi_note = pad_chord_slider_note_value(values, key, default_value)
    {note_name, octave} = ChordSpec.note_name(midi_note)
    "#{ChordSpec.root_label(note_name)}#{octave}"
  end

  defp pad_chord_slider_note_percent(values, key, default_value) do
    note = pad_chord_slider_note_value(values, key, default_value)
    (note - 21) / 87 * 100
  end

  defp pad_chord_slider_range_width_percent(values) do
    left = pad_chord_slider_note_percent(values, "range_min", 21)
    right = pad_chord_slider_note_percent(values, "range_max", 108)
    max(right - left, 0.5)
  end

  defp pad_chord_spec_from_values(values) when is_map(values) do
    with {:ok, chord_params} <- ChordSpecParameters.from_values_map(values),
         {:ok, chord_spec} <- ChordSpec.new(ChordSpecParameters.to_chord_spec_attrs(chord_params)) do
      {:ok, chord_spec}
    end
  end

  defp pad_chord_spec_from_values(_values), do: {:error, :invalid_params}

  defp parse_integer_or_nil(nil), do: nil
  defp parse_integer_or_nil(""), do: nil
  defp parse_integer_or_nil(value) when is_integer(value), do: value

  defp parse_integer_or_nil(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} -> parsed
      _ -> nil
    end
  end

  defp parse_integer_or_nil(_value), do: nil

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

    total_mbeats = NoteMatrix.detail_total_mbeats(frames, duration_ms, sample_context)
    color_map = NoteMatrix.note_color_map(frames)
    bend_range = NoteMatrix.value_range(frames)

    socket
    |> assign(:note_matrix, NoteMatrix.build_note_matrix(frames, color_map, total_mbeats))
    |> assign(:note_matrix_grid, NoteMatrix.note_matrix_grid_model(sample_context, total_mbeats))
    |> assign(
      :pressure_chart,
      NoteMatrix.build_mpe_chart(frames, :pressure, {0, 127}, color_map, total_mbeats)
    )
    |> assign(
      :slide_chart,
      NoteMatrix.build_mpe_chart(frames, :slide, {0, 127}, color_map, total_mbeats)
    )
    |> assign(
      :bend_chart,
      NoteMatrix.build_mpe_chart(frames, :bend, bend_range, color_map, total_mbeats)
    )
    |> assign(:pressure_axis, NoteMatrix.pressure_slide_axis())
    |> assign(:slide_axis, NoteMatrix.pressure_slide_axis())
    |> assign(:bend_axis, NoteMatrix.bend_axis(bend_range))
    |> assign(:chart_grid, NoteMatrix.chart_grid_model(sample_context, total_mbeats))
  end

  defp clear_detail_mpe_data(socket) do
    socket
    |> assign(:note_matrix, [])
    |> assign(:note_matrix_grid, %{subbeat_pcts: [], beat_pcts: [], bar_pcts: []})
    |> assign(:pressure_chart, [])
    |> assign(:slide_chart, [])
    |> assign(:bend_chart, [])
    |> assign(:pressure_axis, NoteMatrix.pressure_slide_axis())
    |> assign(:slide_axis, NoteMatrix.pressure_slide_axis())
    |> assign(:bend_axis, NoteMatrix.bend_axis({-1.0, 1.0}))
    |> assign(:chart_grid, %{subbeat_xs: [], beat_xs: [], bar_xs: []})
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
end
