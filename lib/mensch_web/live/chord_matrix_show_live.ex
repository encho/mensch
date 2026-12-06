defmodule MenschWeb.ChordMatrixShowLive do
  use MenschWeb, :live_view

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixPadPlayer
  alias Mensch.ChordProgressions
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.Resolver
  alias Mensch.SampleContext
  alias Mensch.SampleBlueprint
  alias Mensch.PerformanceAssembler
  alias Mensch.SampleDb
  alias MenschWeb.FullPianoKeyboard

  @mpe_chart_colors ["#FF7A1A", "#2FD5C8", "#75B8FF", "#B188FF", "#9BF25A", "#FF5D8F"]
  @mpe_chart_height 84

  @impl true
  def mount(_params, _session, socket) do
    machine_settings = default_machine_settings()

    {:ok,
     socket
     |> assign(:midi_status, Mensch.Midi.Connection.status())
     |> assign(:record, nil)
     |> assign(:selected_pad, nil)
     |> assign(:selected_row, nil)
     |> assign(:selected_column, nil)
     |> assign(:chord_matrix_play_mode, true)
     |> assign(:show_detail_mpe_data, false)
     |> assign(:keyboard_active_notes, [])
     |> assign(:keyboard_source, "No chord selected")
     |> assign(:latest_pad_performance, nil)
     |> assign(:note_matrix, [])
     |> assign(:note_matrix_grid, %{subbeat_pcts: [], beat_pcts: [], bar_pcts: []})
     |> assign(:pressure_chart, [])
     |> assign(:slide_chart, [])
     |> assign(:bend_chart, [])
     |> assign(:pressure_axis, pressure_slide_axis())
     |> assign(:slide_axis, pressure_slide_axis())
     |> assign(:bend_axis, bend_axis({-1.0, 1.0}))
     |> assign(:chart_grid, %{subbeat_xs: [], beat_xs: [], bar_xs: []})
     |> assign(:progressions, ChordProgressions.list_progressions())
     |> assign(:expanded_progression_ids, MapSet.new())
     |> assign(:progression_records, %{})
     |> assign(:name_form, matrix_name_form(""))
     |> assign(:bpm_form, to_form(%{"bpm" => "120"}, as: :chord_matrix))
     |> assign(:pad_total_duration_form, pad_total_duration_form(4000))
     |> assign(:frame_mbeats_form, frame_mbeats_form(50))
     |> assign(:pad_sound_form, pad_sound_form(4000))
     |> assign(:time_signature_form, time_signature_form({4, 4}))
     |> assign(
       :matrix_settings_form,
       matrix_settings_form(%{
         "name" => "",
         "bpm" => "120",
         "frame_mbeats" => "50",
         "pad_total_duration_mbeats" => "4000",
         "time_signature_numerator" => "4",
         "time_signature_denominator" => "4"
       })
     )
     |> assign(:machine_settings, machine_settings)
     |> assign(:machine_schema, machine_settings_schema(machine_settings))
     |> assign(:bulk_assign_confirm, nil)
     |> assign(:new_preset_form, new_preset_form("", ""))
     |> assign(:show_board_context_menu, false)
     |> assign(:board_context_menu_x, 0)
     |> assign(:board_context_menu_y, 0)
     |> assign(:show_selection_assign_modal, false)
     |> assign(:selection_assign_scope, nil)
     |> assign(
       :selection_assign_form,
       selection_assign_form(%{"progression_id" => "", "chord_index" => "0"})
     )
     |> assign(:show_export_sample_modal, false)
     |> assign(:show_matrix_settings_modal, false)
     |> assign(:show_preset_editor_modal, false)
     |> assign(:export_sample_form, export_sample_form(""))
     |> assign(:matrix_samples, [])
     |> assign(:preview_note_channels, [])
     |> assign(:preview_stop_ref, nil)}
  end

  @impl true
  def handle_params(%{"id" => id}, _uri, socket) do
    case ChordMatrices.fetch_chord_matrix(id) do
      {:ok, record} ->
        matrix_samples = SampleDb.list_samples_for_chord_matrix(record.id)

        {:noreply,
         socket
         |> assign(:record, record)
         |> assign(:matrix_samples, matrix_samples)
         |> assign(:name_form, matrix_name_form(record.name))
         |> assign(:bpm_form, bpm_form(record.chord_matrix.bpm))
         |> assign(
           :pad_total_duration_form,
           pad_total_duration_form(record.chord_matrix.pad_total_duration_mbeats)
         )
         |> assign(:frame_mbeats_form, frame_mbeats_form(record.chord_matrix.frame_mbeats))
         |> assign(:pad_sound_form, pad_sound_form(record.chord_matrix.pad_sound_mbeats))
         |> assign(:time_signature_form, time_signature_form(record.chord_matrix.time_signature))
         |> assign(:matrix_settings_form, matrix_settings_form(record))
         |> assign(
           :export_sample_form,
           export_sample_form(record.chord_matrix.active_preset_id)
         )
         |> assign_machine_settings(record.chord_matrix.machine)
         |> assign_keyboard_from_selected_pad()}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Chord matrix not found")
         |> push_navigate(to: ~p"/chord-matrix")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to load chord matrix: #{inspect(reason)}")
         |> push_navigate(to: ~p"/chord-matrix")}
    end
  end

  @impl true
  def handle_event("reconnect_midi", _params, socket) do
    {:noreply, assign(socket, :midi_status, Mensch.Midi.Connection.reconnect())}
  end

  @impl true
  def handle_event("select_pad", %{"row" => row, "column" => column}, socket) do
    with {:ok, normalized_row} <- parse_non_negative_integer(row),
         {:ok, normalized_column} <- parse_non_negative_integer(column),
         :ok <-
           ensure_selected_pad_in_bounds(socket.assigns.record, normalized_row, normalized_column) do
      socket =
        socket
        |> assign(:selected_pad, {normalized_row, normalized_column})
        |> assign(:selected_row, nil)
        |> assign(:selected_column, nil)
        |> assign_keyboard_from_selected_pad()

      if socket.assigns.chord_matrix_play_mode do
        socket = stop_preview(socket)

        case ChordMatrixPadPlayer.performance_for_pad(
               socket.assigns.record,
               normalized_row,
               normalized_column
             ) do
          {:ok, performance} ->
            socket = maybe_assign_detail_mpe_data(socket, performance)

            case ChordMatrixPadPlayer.play_performance(performance) do
              :ok ->
                {:noreply, socket}

              {:error, :disconnected} ->
                {:noreply, put_flash(socket, :error, "MIDI is disconnected")}

              {:error, reason} ->
                {:noreply, put_flash(socket, :error, "Pad playback failed: #{inspect(reason)}")}
            end

          {:error, :pad_unassigned} ->
            {:noreply, clear_detail_mpe_data(socket)}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Pad playback failed: #{inspect(reason)}")}
        end
      else
        {:noreply, socket}
      end
    else
      _ -> {:noreply, put_flash(socket, :error, "Invalid pad selection")}
    end
  end

  @impl true
  def handle_event("toggle_matrix_play_mode", _params, socket) do
    {:noreply, assign(socket, :chord_matrix_play_mode, !socket.assigns.chord_matrix_play_mode)}
  end

  @impl true
  def handle_event("toggle_display_detail_mpe_data", _params, socket) do
    show_detail_mpe_data = !socket.assigns.show_detail_mpe_data

    socket =
      socket
      |> assign(:show_detail_mpe_data, show_detail_mpe_data)
      |> maybe_refresh_detail_mpe_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("open_export_sample_modal", _params, socket) do
    record = socket.assigns.record

    {:noreply,
     socket
     |> assign(:show_export_sample_modal, true)
     |> assign(
       :export_sample_form,
       export_sample_form(record.chord_matrix.active_preset_id)
     )}
  end

  @impl true
  def handle_event("close_export_sample_modal", _params, socket) do
    {:noreply, assign(socket, :show_export_sample_modal, false)}
  end

  @impl true
  def handle_event("open_matrix_settings_modal", _params, socket) do
    {:noreply, assign(socket, :show_matrix_settings_modal, true)}
  end

  @impl true
  def handle_event("close_matrix_settings_modal", _params, socket) do
    {:noreply, assign(socket, :show_matrix_settings_modal, false)}
  end

  @impl true
  def handle_event("save_matrix_settings_modal", %{"matrix_settings" => params}, socket) do
    name = Map.get(params, "name", "")
    bpm_value = Map.get(params, "bpm", "")
    frame_mbeats_value = Map.get(params, "frame_mbeats", "")
    pad_total_duration_value = Map.get(params, "pad_total_duration_mbeats", "")
    ts_num_value = Map.get(params, "time_signature_numerator", "")
    ts_den_value = Map.get(params, "time_signature_denominator", "")

    with {:ok, normalized_name} <- parse_required_string(name),
         {:ok, parsed_bpm} <- parse_modal_positive_integer(bpm_value, :bpm),
         {:ok, parsed_frame_mbeats} <-
           parse_modal_positive_integer(frame_mbeats_value, :frame_mbeats),
         {:ok, parsed_pad_total_duration} <-
           parse_modal_positive_integer(pad_total_duration_value, :pad_total_duration),
         {:ok, parsed_ts_num} <- parse_modal_positive_integer(ts_num_value, :time_signature),
         {:ok, parsed_ts_den} <- parse_modal_positive_integer(ts_den_value, :time_signature),
         {:ok, _validated_chord_matrix} <-
           validate_matrix_settings(
             socket.assigns.record,
             parsed_bpm,
             parsed_frame_mbeats,
             parsed_pad_total_duration,
             {parsed_ts_num, parsed_ts_den}
           ),
         {:ok, _record} <- ChordMatrices.update_bpm(socket.assigns.record.id, parsed_bpm),
         {:ok, _record} <-
           ChordMatrices.update_frame_mbeats(socket.assigns.record.id, parsed_frame_mbeats),
         {:ok, _record} <-
           ChordMatrices.update_pad_total_duration_mbeats(
             socket.assigns.record.id,
             parsed_pad_total_duration
           ),
         {:ok, _record} <-
           ChordMatrices.update_time_signature(
             socket.assigns.record.id,
             {parsed_ts_num, parsed_ts_den}
           ),
         {:ok, record} <- ChordMatrices.update_name(socket.assigns.record.id, normalized_name) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:name_form, matrix_name_form(record.name))
       |> assign(:bpm_form, bpm_form(record.chord_matrix.bpm))
       |> assign(:frame_mbeats_form, frame_mbeats_form(record.chord_matrix.frame_mbeats))
       |> assign(
         :pad_total_duration_form,
         pad_total_duration_form(record.chord_matrix.pad_total_duration_mbeats)
       )
       |> assign(:time_signature_form, time_signature_form(record.chord_matrix.time_signature))
       |> assign(:matrix_settings_form, matrix_settings_form(record))
       |> put_flash(:info, "Matrix settings updated")}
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

      {:error, :invalid_pad_total_duration_mbeats} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Pad total duration must be a positive integer")}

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

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:matrix_settings_form, matrix_settings_form(params))
         |> put_flash(:error, "Failed to update settings: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("open_preset_editor_modal", %{"preset_id" => preset_id}, socket) do
    case ChordMatrices.activate_preset(socket.assigns.record.id, preset_id) do
      {:ok, record} ->
        {:noreply,
         socket
         |> assign(:record, record)
         |> assign(:pad_sound_form, pad_sound_form(record.chord_matrix.pad_sound_mbeats))
         |> assign_machine_settings(record.chord_matrix.machine)
         |> assign(:show_preset_editor_modal, true)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to open preset editor: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("close_preset_editor_modal", _params, socket) do
    {:noreply, assign(socket, :show_preset_editor_modal, false)}
  end

  @impl true
  def handle_event("create_sample_for_preset", %{"preset_id" => preset_id}, socket) do
    case ChordMatrices.export_matrix_to_sample_db(
           socket.assigns.record.id,
           %{preset_id: preset_id},
           register: true
         ) do
      {:ok, result} ->
        matrix_samples = SampleDb.list_samples_for_chord_matrix(socket.assigns.record.id)

        {:noreply,
         socket
         |> assign(:matrix_samples, matrix_samples)
         |> put_flash(:info, "Sample created for preset: #{Path.basename(result.file)}")}

      {:error, :preset_sample_already_exists} ->
        {:noreply, put_flash(socket, :error, "This preset already has a materialized sample")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create sample: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("export_matrix_sample", _params, socket) do
    preset_id = socket.assigns.record.chord_matrix.active_preset_id

    with {:ok, result} <-
           ChordMatrices.export_matrix_to_sample_db(
             socket.assigns.record.id,
             %{
               preset_id: preset_id
             },
             register: true
           ) do
      matrix_samples = SampleDb.list_samples_for_chord_matrix(socket.assigns.record.id)

      {:noreply,
       socket
       |> assign(:show_export_sample_modal, false)
       |> assign(:matrix_samples, matrix_samples)
       |> put_flash(:info, "Exported matrix sample to #{result.file}")}
    else
      {:error, :preset_sample_already_exists} ->
        {:noreply,
         socket
         |> assign(:show_export_sample_modal, true)
         |> assign(:export_sample_form, export_sample_form(preset_id))
         |> put_flash(:error, "This preset already has a materialized sample")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:show_export_sample_modal, true)
         |> assign(:export_sample_form, export_sample_form(preset_id))
         |> put_flash(:error, "Export failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "update_pad_total_duration",
        %{"chord_matrix" => %{"pad_total_duration_mbeats" => value}},
        socket
      ) do
    with {:ok, parsed_value} <- parse_positive_integer(value),
         {:ok, record} <-
           ChordMatrices.update_pad_total_duration_mbeats(socket.assigns.record.id, parsed_value) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(
         :pad_total_duration_form,
         pad_total_duration_form(record.chord_matrix.pad_total_duration_mbeats)
       )
       |> put_flash(:info, "Pad total duration updated")}
    else
      {:error, :matrix_locked_by_samples} ->
        {:noreply,
         socket
         |> assign(:pad_total_duration_form, pad_total_duration_form(value))
         |> put_flash(:error, "Matrix settings are locked because at least one sample exists")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:pad_total_duration_form, pad_total_duration_form(value))
         |> put_flash(:error, "Failed to update total duration: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("activate_preset", %{"preset_id" => preset_id}, socket) do
    case ChordMatrices.activate_preset(socket.assigns.record.id, preset_id) do
      {:ok, record} ->
        {:noreply,
         socket
         |> assign(:record, record)
         |> assign(:pad_sound_form, pad_sound_form(record.chord_matrix.pad_sound_mbeats))
         |> assign(
           :export_sample_form,
           export_sample_form(record.chord_matrix.active_preset_id)
         )
         |> assign_machine_settings(record.chord_matrix.machine)
         |> put_flash(:info, "Preset activated")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to activate preset: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_preset_sample", %{"preset_id" => preset_id}, socket) do
    case ChordMatrices.delete_sample_for_preset(socket.assigns.record.id, preset_id) do
      {:ok, %{deleted_count: deleted_count}} ->
        matrix_samples = SampleDb.list_samples_for_chord_matrix(socket.assigns.record.id)

        {:noreply,
         socket
         |> assign(:matrix_samples, matrix_samples)
         |> put_flash(:info, "Deleted #{deleted_count} preset sample(s)")}

      {:error, :preset_or_sample_not_found} ->
        {:noreply, put_flash(socket, :error, "No sample found for this preset")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to delete preset sample: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_preset", %{"preset_id" => preset_id}, socket) do
    case ChordMatrices.delete_preset(socket.assigns.record.id, preset_id) do
      {:ok, record} ->
        matrix_samples = SampleDb.list_samples_for_chord_matrix(socket.assigns.record.id)

        {:noreply,
         socket
         |> assign(:record, record)
         |> assign(:matrix_samples, matrix_samples)
         |> assign(:pad_sound_form, pad_sound_form(record.chord_matrix.pad_sound_mbeats))
         |> assign(:export_sample_form, export_sample_form(record.chord_matrix.active_preset_id))
         |> assign_machine_settings(record.chord_matrix.machine)
         |> put_flash(:info, "Preset deleted")}

      {:error, :minimum_presets} ->
        {:noreply, put_flash(socket, :error, "At least one preset must remain")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to delete preset: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "add_preset",
        %{"preset" => %{"name" => name, "pad_sound_mbeats" => pad_sound}},
        socket
      ) do
    with {:ok, normalized_name} <- parse_required_string(name),
         {:ok, parsed_pad_sound} <- parse_positive_integer(pad_sound),
         attrs <- %{
           id: generated_preset_id(normalized_name),
           name: normalized_name,
           machine: socket.assigns.record.chord_matrix.machine,
           pad_sound_mbeats: parsed_pad_sound
         },
         {:ok, record} <- ChordMatrices.add_preset(socket.assigns.record.id, attrs) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:new_preset_form, new_preset_form("", ""))
       |> put_flash(:info, "Preset added")}
    else
      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:new_preset_form, new_preset_form(name, pad_sound))
         |> put_flash(:error, "Failed to add preset: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("update_name", %{"chord_matrix" => %{"name" => value}}, socket) do
    with {:ok, normalized_name} <- parse_required_string(value),
         {:ok, record} <- ChordMatrices.update_name(socket.assigns.record.id, normalized_name) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:name_form, matrix_name_form(record.name))
       |> put_flash(:info, "Name updated")}
    else
      {:error, "name is required"} ->
        {:noreply,
         socket
         |> assign(:name_form, matrix_name_form(value))
         |> put_flash(:error, "Name is required")}

      {:error, :name_required} ->
        {:noreply,
         socket
         |> assign(:name_form, matrix_name_form(value))
         |> put_flash(:error, "Name is required")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update name: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("update_bpm", %{"chord_matrix" => %{"bpm" => bpm_value}}, socket) do
    with {:ok, parsed_bpm} <- parse_positive_integer(bpm_value),
         {:ok, record} <- ChordMatrices.update_bpm(socket.assigns.record.id, parsed_bpm) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:bpm_form, bpm_form(record.chord_matrix.bpm))
       |> put_flash(:info, "BPM updated")}
    else
      {:error, :matrix_locked_by_samples} ->
        {:noreply,
         socket
         |> assign(:bpm_form, bpm_form(bpm_value))
         |> put_flash(:error, "Matrix settings are locked because at least one sample exists")}

      {:error, :invalid_integer} ->
        {:noreply,
         socket
         |> assign(:bpm_form, bpm_form(bpm_value))
         |> put_flash(:error, "BPM must be a positive integer")}

      {:error, :invalid_bpm} ->
        {:noreply,
         socket
         |> assign(:bpm_form, bpm_form(bpm_value))
         |> put_flash(:error, "BPM must be a positive integer")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update BPM: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("update_frame_mbeats", %{"chord_matrix" => %{"frame_mbeats" => value}}, socket) do
    with {:ok, parsed_frame_mbeats} <- parse_positive_integer(value),
         {:ok, record} <-
           ChordMatrices.update_frame_mbeats(socket.assigns.record.id, parsed_frame_mbeats) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:frame_mbeats_form, frame_mbeats_form(record.chord_matrix.frame_mbeats))
       |> put_flash(:info, "Frame mbeats updated")}
    else
      {:error, :matrix_locked_by_samples} ->
        {:noreply,
         socket
         |> assign(:frame_mbeats_form, frame_mbeats_form(value))
         |> put_flash(:error, "Matrix settings are locked because at least one sample exists")}

      {:error, :invalid_integer} ->
        {:noreply,
         socket
         |> assign(:frame_mbeats_form, frame_mbeats_form(value))
         |> put_flash(:error, "Frame mbeats must be a positive divisor of 1000")}

      {:error, :invalid_frame_mbeats} ->
        {:noreply,
         socket
         |> assign(:frame_mbeats_form, frame_mbeats_form(value))
         |> put_flash(:error, "Frame mbeats must be a positive divisor of 1000")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update frame mbeats: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "update_pad_sound_mbeats",
        %{"chord_matrix" => %{"pad_sound_mbeats" => value}},
        socket
      ) do
    with {:ok, parsed_pad_sound_mbeats} <- parse_positive_integer(value),
         {:ok, record} <-
           ChordMatrices.update_pad_sound_mbeats(
             socket.assigns.record.id,
             parsed_pad_sound_mbeats
           ) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:pad_sound_form, pad_sound_form(record.chord_matrix.pad_sound_mbeats))
       |> put_flash(:info, "Pad sound updated")}
    else
      {:error, :preset_locked_by_sample} ->
        {:noreply,
         socket
         |> assign(:pad_sound_form, pad_sound_form(value))
         |> put_flash(:error, "Active preset is locked because it already has a sample")}

      {:error, :invalid_integer} ->
        {:noreply,
         socket
         |> assign(:pad_sound_form, pad_sound_form(value))
         |> put_flash(:error, "Pad sound must be a positive integer")}

      {:error, :invalid_pad_sound_mbeats} ->
        {:noreply,
         socket
         |> assign(:pad_sound_form, pad_sound_form(value))
         |> put_flash(:error, "Pad sound must be a positive integer")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update pad sound: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "update_time_signature",
        %{
          "chord_matrix" => %{
            "time_signature_numerator" => num,
            "time_signature_denominator" => den
          }
        },
        socket
      ) do
    with {:ok, parsed_num} <- parse_positive_integer(num),
         {:ok, parsed_den} <- parse_positive_integer(den),
         {:ok, record} <-
           ChordMatrices.update_time_signature(socket.assigns.record.id, {parsed_num, parsed_den}) do
      {:noreply,
       socket
       |> assign(:record, record)
       |> assign(:time_signature_form, time_signature_form(record.chord_matrix.time_signature))
       |> put_flash(:info, "Time signature updated")}
    else
      {:error, :matrix_locked_by_samples} ->
        {:noreply,
         socket
         |> assign(
           :time_signature_form,
           time_signature_form(%{"numerator" => num, "denominator" => den})
         )
         |> put_flash(:error, "Matrix settings are locked because at least one sample exists")}

      {:error, :invalid_integer} ->
        {:noreply,
         socket
         |> assign(
           :time_signature_form,
           time_signature_form(%{"numerator" => num, "denominator" => den})
         )
         |> put_flash(:error, "Time signature must be positive integers")}

      {:error, :invalid_time_signature} ->
        {:noreply,
         socket
         |> assign(
           :time_signature_form,
           time_signature_form(%{"numerator" => num, "denominator" => den})
         )
         |> put_flash(:error, "Time signature must be positive integers")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to update time signature: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("set_machine_settings", %{"machine" => machine_params}, socket) do
    current_settings = socket.assigns.machine_settings

    selected_blueprint_id =
      Map.get(machine_params, "blueprint_id", Map.get(current_settings, "blueprint_id"))

    incoming_additional = Map.get(machine_params, "additional", %{})

    normalized_settings =
      if selected_blueprint_id != Map.get(current_settings, "blueprint_id") do
        normalize_machine_settings(selected_blueprint_id, %{})
      else
        normalize_machine_settings(selected_blueprint_id, incoming_additional)
      end

    {:noreply,
     socket
     |> assign(:machine_settings, normalized_settings)
     |> assign(:machine_schema, machine_settings_schema(normalized_settings))}
  end

  @impl true
  def handle_event("save_preset_settings_modal", params, socket) do
    machine_params = Map.get(params, "machine", %{})

    blueprint_id =
      Map.get(machine_params, "blueprint_id", socket.assigns.machine_settings["blueprint_id"])

    additional = Map.get(machine_params, "additional", %{})

    pad_sound_value =
      params
      |> Map.get("chord_matrix", %{})
      |> Map.get("pad_sound_mbeats", "")

    with {:ok, parsed_pad_sound_mbeats} <- parse_positive_integer(pad_sound_value) do
      case ChordMatrices.update_active_preset_settings(
             socket.assigns.record.id,
             parsed_pad_sound_mbeats,
             blueprint_id,
             additional
           ) do
        {:ok, record} ->
          {:noreply,
           socket
           |> assign(:record, record)
           |> assign(:pad_sound_form, pad_sound_form(record.chord_matrix.pad_sound_mbeats))
           |> assign_machine_settings(record.chord_matrix.machine)
           |> put_flash(:info, "Active preset settings updated")}

        {:error, :preset_locked_by_sample} ->
          normalized_settings = normalize_machine_settings(blueprint_id, additional)

          {:noreply,
           socket
           |> assign(:pad_sound_form, pad_sound_form(pad_sound_value))
           |> assign(:machine_settings, normalized_settings)
           |> assign(:machine_schema, machine_settings_schema(normalized_settings))
           |> put_flash(:error, "Active preset is locked because it already has a sample")}

        {:error, :invalid_pad_sound_mbeats} ->
          normalized_settings = normalize_machine_settings(blueprint_id, additional)

          {:noreply,
           socket
           |> assign(:pad_sound_form, pad_sound_form(pad_sound_value))
           |> assign(:machine_settings, normalized_settings)
           |> assign(:machine_schema, machine_settings_schema(normalized_settings))
           |> put_flash(:error, "Pad sound must be a positive integer")}

        {:error, reason} ->
          normalized_settings = normalize_machine_settings(blueprint_id, additional)

          {:noreply,
           socket
           |> assign(:pad_sound_form, pad_sound_form(pad_sound_value))
           |> assign(:machine_settings, normalized_settings)
           |> assign(:machine_schema, machine_settings_schema(normalized_settings))
           |> put_flash(:error, "Failed to update active preset settings: #{inspect(reason)}")}
      end
    else
      {:error, :invalid_integer} ->
        normalized_settings = normalize_machine_settings(blueprint_id, additional)

        {:noreply,
         socket
         |> assign(:pad_sound_form, pad_sound_form(pad_sound_value))
         |> assign(:machine_settings, normalized_settings)
         |> assign(:machine_schema, machine_settings_schema(normalized_settings))
         |> put_flash(:error, "Pad sound must be a positive integer")}
    end
  end

  @impl true
  def handle_event("save_machine_settings", %{"machine" => machine_params}, socket) do
    blueprint_id =
      Map.get(machine_params, "blueprint_id", socket.assigns.machine_settings["blueprint_id"])

    additional = Map.get(machine_params, "additional", %{})

    case ChordMatrices.update_machine(socket.assigns.record.id, blueprint_id, additional) do
      {:ok, record} ->
        {:noreply,
         socket
         |> assign(:record, record)
         |> assign_machine_settings(record.chord_matrix.machine)
         |> put_flash(:info, "Machine settings updated")}

      {:error, :preset_locked_by_sample} ->
        normalized_settings = normalize_machine_settings(blueprint_id, additional)

        {:noreply,
         socket
         |> assign(:machine_settings, normalized_settings)
         |> assign(:machine_schema, machine_settings_schema(normalized_settings))
         |> put_flash(:error, "Active preset is locked because it already has a sample")}

      {:error, reason} ->
        normalized_settings = normalize_machine_settings(blueprint_id, additional)

        {:noreply,
         socket
         |> assign(:machine_settings, normalized_settings)
         |> assign(:machine_schema, machine_settings_schema(normalized_settings))
         |> put_flash(:error, "Failed to update machine settings: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("select_row", %{"row" => row}, socket) do
    with {:ok, normalized_row} <- parse_non_negative_integer(row),
         :ok <- ensure_row_in_bounds(socket.assigns.record, normalized_row) do
      {:noreply,
       socket
       |> assign(:selected_row, normalized_row)
       |> assign(:selected_column, nil)
       |> assign(:selected_pad, nil)
       |> assign_keyboard_from_selected_pad()}
    else
      _ -> {:noreply, put_flash(socket, :error, "Invalid row selection")}
    end
  end

  @impl true
  def handle_event("select_column", %{"column" => column}, socket) do
    with {:ok, normalized_column} <- parse_non_negative_integer(column),
         :ok <- ensure_column_in_bounds(socket.assigns.record, normalized_column) do
      {:noreply,
       socket
       |> assign(:selected_column, normalized_column)
       |> assign(:selected_row, nil)
       |> assign(:selected_pad, nil)
       |> assign_keyboard_from_selected_pad()}
    else
      _ -> {:noreply, put_flash(socket, :error, "Invalid column selection")}
    end
  end

  @impl true
  def handle_event("insert_row_before_selected", _params, socket) do
    with row when is_integer(row) <- socket.assigns.selected_row,
         {:ok, record} <- ChordMatrices.insert_row_before(socket.assigns.record.id, row) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         {:ok, record} <- ChordMatrices.insert_row_after(socket.assigns.record.id, row) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         {:ok, record} <- ChordMatrices.move_row_up(socket.assigns.record.id, row) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         true <- row < socket.assigns.record.chord_matrix.number_rows - 1,
         {:ok, record} <- ChordMatrices.move_row_down(socket.assigns.record.id, row) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         true <- socket.assigns.record.chord_matrix.number_rows > 1,
         deleted_count <- count_assignments_in_row(socket.assigns.record, row),
         {:ok, record} <- ChordMatrices.remove_row(socket.assigns.record.id, row) do
      message =
        if deleted_count > 0,
          do: "Removed selected row (#{deleted_count} assigned pad(s) deleted)",
          else: "Removed selected row"

      {:noreply,
       socket
       |> assign(:record, record)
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
         {:ok, record} <- ChordMatrices.insert_column_left(socket.assigns.record.id, column) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         {:ok, record} <- ChordMatrices.insert_column_right(socket.assigns.record.id, column) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         {:ok, record} <- ChordMatrices.move_column_left(socket.assigns.record.id, column) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         true <- column < socket.assigns.record.chord_matrix.number_columns - 1,
         {:ok, record} <- ChordMatrices.move_column_right(socket.assigns.record.id, column) do
      {:noreply,
       socket
       |> assign(:record, record)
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
         true <- socket.assigns.record.chord_matrix.number_columns > 1,
         deleted_count <- count_assignments_in_column(socket.assigns.record, column),
         {:ok, record} <- ChordMatrices.remove_column(socket.assigns.record.id, column) do
      message =
        if deleted_count > 0,
          do: "Removed selected column (#{deleted_count} assigned pad(s) deleted)",
          else: "Removed selected column"

      {:noreply,
       socket
       |> assign(:record, record)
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
  def handle_event("clear_selected_pad_assignment", _params, socket) do
    case socket.assigns.selected_pad do
      {row, column} when is_integer(row) and is_integer(column) ->
        case ChordMatrices.clear_pad_assignment(socket.assigns.record.id, row, column) do
          {:ok, record} ->
            {:noreply, socket |> assign(:record, record) |> put_flash(:info, "Pad cleared")}

          {:error, reason} ->
            {:noreply,
             put_flash(socket, :error, "Failed to clear pad assignment: #{inspect(reason)}")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "Select a pad first")}
    end
  end

  @impl true
  def handle_event("open_board_context_menu", %{"x" => x, "y" => y}, socket) do
    case current_selection_scope(socket.assigns) do
      nil ->
        {:noreply, assign(socket, :show_board_context_menu, false)}

      _scope ->
        with {:ok, pos_x} <- parse_non_negative_integer(x),
             {:ok, pos_y} <- parse_non_negative_integer(y) do
          {:noreply,
           socket
           |> assign(:show_board_context_menu, true)
           |> assign(:board_context_menu_x, pos_x)
           |> assign(:board_context_menu_y, pos_y)}
        else
          _ -> {:noreply, assign(socket, :show_board_context_menu, false)}
        end
    end
  end

  @impl true
  def handle_event("close_board_context_menu", _params, socket) do
    {:noreply, assign(socket, :show_board_context_menu, false)}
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
         {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id) do
      case scope do
        {:pad, row, column} ->
          with {:ok, chord_index} <-
                 parse_non_negative_integer(Map.get(merged_params, "chord_index", "")),
               %ChordSpec{} = chord_spec <- Enum.at(progression.chords, chord_index),
               {:ok, record} <-
                 ChordMatrices.assign_chord_to_pad(
                   socket.assigns.record.id,
                   row,
                   column,
                   chord_spec,
                   %{
                     source_progression_id: progression_id,
                     source_progression_name: progression.name,
                     source_chord_index: chord_index
                   }
                 ) do
            {:noreply,
             socket
             |> assign(:record, record)
             |> assign(:show_selection_assign_modal, false)
             |> assign_keyboard_from_selected_pad()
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
  def handle_event("clear_selection_assignments", _params, socket) do
    case current_selection_scope(socket.assigns) do
      {:pad, row, column} ->
        case ChordMatrices.clear_pad_assignment(socket.assigns.record.id, row, column) do
          {:ok, record} ->
            {:noreply,
             socket
             |> assign(:record, record)
             |> assign(:show_board_context_menu, false)
             |> assign_keyboard_from_selected_pad()
             |> put_flash(:info, "Pad assignment cleared")}

          {:error, reason} ->
            {:noreply,
             socket
             |> assign(:show_board_context_menu, false)
             |> put_flash(:error, "Failed to clear assignment: #{inspect(reason)}")}
        end

      {:row, row_index} ->
        case ChordMatrices.clear_row_assignments(socket.assigns.record.id, row_index) do
          {:ok, record} ->
            {:noreply,
             socket
             |> assign(:record, record)
             |> assign(:show_board_context_menu, false)
             |> put_flash(:info, "Row #{row_index + 1} assignments cleared")}

          {:error, reason} ->
            {:noreply,
             socket
             |> assign(:show_board_context_menu, false)
             |> put_flash(:error, "Failed to clear row assignments: #{inspect(reason)}")}
        end

      {:column, column_index} ->
        case ChordMatrices.clear_column_assignments(socket.assigns.record.id, column_index) do
          {:ok, record} ->
            {:noreply,
             socket
             |> assign(:record, record)
             |> assign(:show_board_context_menu, false)
             |> put_flash(:info, "Column #{column_index + 1} assignments cleared")}

          {:error, reason} ->
            {:noreply,
             socket
             |> assign(:show_board_context_menu, false)
             |> put_flash(:error, "Failed to clear column assignments: #{inspect(reason)}")}
        end

      nil ->
        {:noreply,
         socket
         |> assign(:show_board_context_menu, false)
         |> put_flash(:error, "Select a pad, row, or column first")}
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
        "assign_pad_chord",
        %{"progression_id" => progression_id, "chord_index" => chord_index},
        socket
      ) do
    with {row, column} when is_integer(row) and is_integer(column) <- socket.assigns.selected_pad,
         {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
         {:ok, parsed_index} <- parse_non_negative_integer(chord_index),
         %ChordSpec{} = chord_spec <- Enum.at(progression.chords, parsed_index),
         {:ok, record} <-
           ChordMatrices.assign_chord_to_pad(socket.assigns.record.id, row, column, chord_spec, %{
             source_progression_id: progression_id,
             source_progression_name: progression.name,
             source_chord_index: parsed_index
           }) do
      {:noreply,
       socket
       |> assign(:record, record)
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
        "play_progression_chord",
        %{"progression_id" => progression_id, "chord_index" => chord_index} = params,
        socket
      ) do
    with {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id),
         {:ok, parsed_index} <- parse_non_negative_integer(chord_index),
         %ChordSpec{} = chord_spec <- Enum.at(progression.chords, parsed_index) do
      socket =
        maybe_select_assign_chord_from_preview(socket, params, progression_id, parsed_index)

      play_notes_for_3s(
        socket,
        Resolver.resolve(chord_spec),
        "Previewing #{ChordSpec.symbol_label(chord_spec)}"
      )
    else
      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Preview failed: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid chord selection")}
    end
  end

  @impl true
  def handle_info({:stop_preview_notes, stop_ref}, socket) do
    if socket.assigns.preview_stop_ref == stop_ref do
      {:noreply, stop_preview(socket)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} midi_status={@midi_status} nav_active={:chord_matrix}>
      <section class="w-full space-y-4">
        <.page_heading
          title={if @record, do: @record.name, else: "Chord Matrix"}
          subtitle={
            if(@record,
              do: "ID #{@record.id} · Updated #{format_timestamp(@record.updated_at)}",
              else: ""
            )
          }
        />

        <div :if={@record} class="space-y-3">
          <div class="space-y-3">
            <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/50 p-3">
              <div class="flex flex-wrap items-center gap-2">
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                  Size
                </span>
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                  {@record.chord_matrix.number_rows} rows x {@record.chord_matrix.number_columns} columns
                </span>
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                  {@record.chord_matrix.bpm} BPM
                </span>
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                  Frame {@record.chord_matrix.frame_mbeats} mbeats
                </span>
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                  Pad Total {@record.chord_matrix.pad_total_duration_mbeats} mbeats
                </span>
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                  Active Preset {active_preset_name(@record)}
                </span>
                <span class="rounded-sm border border-zinc-700/70 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100">
                  TS {elem(@record.chord_matrix.time_signature, 0)}/{elem(
                    @record.chord_matrix.time_signature,
                    1
                  )}
                </span>
              </div>

              <div class="mt-3 flex items-center justify-between gap-3 rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-2.5">
                <p class="font-mono text-xs text-zinc-300">
                  Matrix settings are summarized above. Open the editor to update name, timing, and duration.
                </p>

                <button
                  id="open-matrix-settings-modal"
                  type="button"
                  phx-click="open_matrix_settings_modal"
                  class="shrink-0 rounded-sm border border-zinc-600 bg-zinc-900/70 px-3 py-1.5 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                >
                  Edit Settings
                </button>
              </div>

              <div class="mt-4 space-y-3 rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-3">
                <h4 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                  Presets
                </h4>

                <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-zinc-950/70">
                  <table id="matrix-presets-table" class="min-w-full divide-y divide-zinc-700/70">
                    <thead class="bg-zinc-900/80">
                      <tr>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Status
                        </th>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Preset
                        </th>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Sound
                        </th>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Silence
                        </th>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Machine
                        </th>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Sample
                        </th>
                        <th class="px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                          Actions
                        </th>
                      </tr>
                    </thead>
                    <tbody class="divide-y divide-zinc-800/80 bg-zinc-950/40">
                      <tr
                        :for={preset <- @record.chord_matrix.presets}
                        id={"matrix-preset-table-row-#{preset.id}"}
                        class={
                          if(@record.chord_matrix.active_preset_id == preset.id,
                            do: "bg-emerald-950/20",
                            else: ""
                          )
                        }
                      >
                        <td class="px-2 py-1.5 align-top">
                          <span
                            :if={@record.chord_matrix.active_preset_id == preset.id}
                            class="rounded-sm border border-emerald-500/70 bg-emerald-500/10 px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide text-emerald-200"
                          >
                            Active
                          </span>
                          <span
                            :if={@record.chord_matrix.active_preset_id != preset.id}
                            class="rounded-sm border border-zinc-700/80 bg-zinc-900/70 px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide text-zinc-400"
                          >
                            Inactive
                          </span>
                        </td>
                        <td class="px-2 py-1.5 align-top">
                          <p class="font-mono text-xs text-zinc-100">{preset.name}</p>
                          <p class="font-mono text-[10px] text-zinc-500">{preset.id}</p>
                        </td>
                        <td class="px-2 py-1.5 align-top font-mono text-xs text-zinc-200">
                          {preset.pad_sound_mbeats}
                        </td>
                        <td class="px-2 py-1.5 align-top font-mono text-xs text-zinc-200">
                          {preset_silence_mbeats(@record.chord_matrix, preset.id)}
                        </td>
                        <td class="px-2 py-1.5 align-top">
                          <p
                            id={"matrix-preset-table-machine-#{preset.id}"}
                            class="font-mono text-[10px] text-zinc-200"
                          >
                            {machine_quick_glance_label(preset.machine)}
                          </p>
                          <p
                            id={"matrix-preset-table-machine-settings-#{preset.id}"}
                            class="font-mono text-[10px] text-zinc-500"
                          >
                            {machine_quick_glance_settings(preset.machine)}
                          </p>
                        </td>
                        <td class="px-2 py-1.5 align-top font-mono text-xs text-zinc-200">
                          <%= if sample = sample_for_preset(@matrix_samples, preset.id) do %>
                            <div class="flex flex-wrap items-center gap-1.5">
                              <.link
                                id={"matrix-preset-table-sample-link-#{preset.id}"}
                                navigate={~p"/chord-matrix/#{@record.id}/samples/#{sample.id}"}
                                class="text-emerald-300 underline decoration-emerald-600/60 underline-offset-2 transition-colors duration-150 hover:text-emerald-200"
                              >
                                Open
                              </.link>

                              <button
                                id={"delete-preset-table-sample-#{preset.id}"}
                                type="button"
                                phx-click="delete_preset_sample"
                                phx-value-preset_id={preset.id}
                                class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-1.5 py-0.5 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                              >
                                Delete
                              </button>
                            </div>
                          <% else %>
                            <span class="text-zinc-500">-</span>
                          <% end %>
                        </td>
                        <td class="px-2 py-1.5 align-top">
                          <div class="flex flex-wrap items-center gap-1.5">
                            <button
                              id={"create-sample-preset-table-#{preset.id}"}
                              type="button"
                              phx-click="create_sample_for_preset"
                              phx-value-preset_id={preset.id}
                              disabled={not is_nil(sample_for_preset(@matrix_samples, preset.id))}
                              class="rounded-sm border border-emerald-600/80 bg-emerald-900/20 px-2 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 enabled:hover:border-emerald-400 disabled:opacity-40"
                            >
                              {if(is_nil(sample_for_preset(@matrix_samples, preset.id)),
                                do: "Create Sample",
                                else: "Sample Created"
                              )}
                            </button>

                            <button
                              id={"activate-preset-table-#{preset.id}"}
                              type="button"
                              phx-click="activate_preset"
                              phx-value-preset_id={preset.id}
                              disabled={@record.chord_matrix.active_preset_id == preset.id}
                              class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:opacity-40"
                            >
                              Activate
                            </button>

                            <button
                              id={"open-preset-editor-modal-#{preset.id}"}
                              type="button"
                              phx-click="open_preset_editor_modal"
                              phx-value-preset_id={preset.id}
                              class="rounded-sm border border-emerald-600/80 bg-emerald-900/20 px-2 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                            >
                              Edit In Modal
                            </button>

                            <button
                              id={"delete-preset-table-#{preset.id}"}
                              type="button"
                              phx-click="delete_preset"
                              phx-value-preset_id={preset.id}
                              class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                            >
                              Delete Preset
                            </button>
                          </div>
                        </td>
                      </tr>
                    </tbody>
                  </table>
                </div>

                <.form
                  for={@new_preset_form}
                  id="matrix-new-preset-form"
                  phx-submit="add_preset"
                  class="grid gap-2 lg:grid-cols-[1fr_10rem_auto]"
                >
                  <.input
                    field={@new_preset_form[:name]}
                    type="text"
                    label="New Preset Name"
                    required
                  />
                  <.input
                    field={@new_preset_form[:pad_sound_mbeats]}
                    type="number"
                    min="1"
                    label="Preset Sound (mbeats)"
                    required
                  />
                  <button
                    id="matrix-new-preset-save"
                    type="submit"
                    class="self-end rounded-sm border border-zinc-600 bg-zinc-900/70 px-3 py-1.5 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                  >
                    Add Preset
                  </button>
                </.form>
              </div>
            </div>

            <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/50 p-3">
              <div class="flex flex-wrap items-center justify-between gap-2">
                <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                  Matrix Board
                </h3>

                <div class="flex items-center gap-3">
                  <div class="flex items-center gap-1 rounded-sm border border-zinc-700/70 bg-zinc-950/70 px-1.5 py-1">
                    <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Row</span>
                    <button
                      id="row-insert-before"
                      type="button"
                      phx-click="insert_row_before_selected"
                      disabled={is_nil(@selected_row)}
                      title="Add row before selected row"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span class="flex items-center gap-0.5">
                        <.icon name="hero-plus" class="size-3.5" />
                        <.icon name="hero-arrow-up" class="size-3.5" />
                      </span>
                    </button>
                    <button
                      id="row-insert-after"
                      type="button"
                      phx-click="insert_row_after_selected"
                      disabled={is_nil(@selected_row)}
                      title="Add row after selected row"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span class="flex items-center gap-0.5">
                        <.icon name="hero-plus" class="size-3.5" />
                        <.icon name="hero-arrow-down" class="size-3.5" />
                      </span>
                    </button>
                    <button
                      id="row-move-up"
                      type="button"
                      phx-click="move_selected_row_up"
                      disabled={is_nil(@selected_row) or @selected_row == 0}
                      title="Move selected row up"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <.icon name="hero-chevron-double-up" class="size-4" />
                    </button>
                    <button
                      id="row-move-down"
                      type="button"
                      phx-click="move_selected_row_down"
                      disabled={
                        is_nil(@selected_row) or @selected_row >= @record.chord_matrix.number_rows - 1
                      }
                      title="Move selected row down"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <.icon name="hero-chevron-double-down" class="size-4" />
                    </button>
                    <button
                      id="row-remove"
                      type="button"
                      phx-click="remove_selected_row"
                      disabled={is_nil(@selected_row) or @record.chord_matrix.number_rows <= 1}
                      title="Remove selected row"
                      class="rounded-sm border border-rose-700/80 bg-rose-900/20 p-1 text-rose-200 transition-colors duration-150 enabled:hover:border-rose-500 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <.icon name="hero-minus" class="size-4" />
                    </button>
                  </div>

                  <div class="flex items-center gap-1 rounded-sm border border-zinc-700/70 bg-zinc-950/70 px-1.5 py-1">
                    <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Column</span>
                    <button
                      id="column-insert-left"
                      type="button"
                      phx-click="insert_column_left_selected"
                      disabled={is_nil(@selected_column)}
                      title="Add column left of selected column"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span class="flex items-center gap-0.5">
                        <.icon name="hero-plus" class="size-3.5" />
                        <.icon name="hero-arrow-left" class="size-3.5" />
                      </span>
                    </button>
                    <button
                      id="column-insert-right"
                      type="button"
                      phx-click="insert_column_right_selected"
                      disabled={is_nil(@selected_column)}
                      title="Add column right of selected column"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <span class="flex items-center gap-0.5">
                        <.icon name="hero-plus" class="size-3.5" />
                        <.icon name="hero-arrow-right" class="size-3.5" />
                      </span>
                    </button>
                    <button
                      id="column-move-left"
                      type="button"
                      phx-click="move_selected_column_left"
                      disabled={is_nil(@selected_column) or @selected_column == 0}
                      title="Move selected column left"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <.icon name="hero-chevron-double-left" class="size-4" />
                    </button>
                    <button
                      id="column-move-right"
                      type="button"
                      phx-click="move_selected_column_right"
                      disabled={
                        is_nil(@selected_column) or
                          @selected_column >= @record.chord_matrix.number_columns - 1
                      }
                      title="Move selected column right"
                      class="rounded-sm border border-zinc-600/80 bg-zinc-900/70 p-1 text-zinc-100 transition-colors duration-150 enabled:hover:border-zinc-400 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <.icon name="hero-chevron-double-right" class="size-4" />
                    </button>
                    <button
                      id="column-remove"
                      type="button"
                      phx-click="remove_selected_column"
                      disabled={is_nil(@selected_column) or @record.chord_matrix.number_columns <= 1}
                      title="Remove selected column"
                      class="rounded-sm border border-rose-700/80 bg-rose-900/20 p-1 text-rose-200 transition-colors duration-150 enabled:hover:border-rose-500 disabled:cursor-not-allowed disabled:opacity-40"
                    >
                      <.icon name="hero-minus" class="size-4" />
                    </button>
                  </div>

                  <div class="flex items-center gap-2">
                    <button
                      id="toggle-matrix-play-mode"
                      type="button"
                      phx-click="toggle_matrix_play_mode"
                      role="switch"
                      aria-checked={to_string(@chord_matrix_play_mode)}
                      class="group inline-flex items-center gap-2 rounded-sm border border-zinc-600/80 bg-zinc-900/70 px-2 py-1.5 transition-colors duration-150 hover:border-zinc-400"
                    >
                      <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-200">Play Mode</span>
                      <span class={[
                        "relative h-4 w-8 rounded-full border transition-colors duration-200",
                        if(@chord_matrix_play_mode,
                          do: "border-emerald-300/90 bg-emerald-500/60",
                          else: "border-zinc-500/80 bg-zinc-800"
                        )
                      ]}>
                        <span class={[
                          "absolute top-0.5 size-2.5 rounded-full bg-zinc-100 transition-transform duration-200",
                          if(@chord_matrix_play_mode, do: "translate-x-4", else: "translate-x-0.5")
                        ]}></span>
                      </span>
                    </button>
                  </div>
                </div>
              </div>

              <div
                id="matrix-board-context-layer"
                phx-hook="BoardContextMenu"
                data-has-selection={
                  to_string(selection_present?(@selected_pad, @selected_row, @selected_column))
                }
                class="mt-3 grid gap-3 lg:grid-cols-2 lg:items-start"
              >
                <div class="overflow-x-auto">
                  <div
                    id="chord-matrix-board"
                    class="inline-grid gap-1"
                    style={
                      "grid-template-columns: 2rem repeat(#{@record.chord_matrix.number_columns}, minmax(0, 6rem));"
                    }
                  >
                    <div class="h-8"></div>

                    <button
                      :for={col <- 0..(@record.chord_matrix.number_columns - 1)}
                      id={"column-header-#{col}"}
                      type="button"
                      phx-click="select_column"
                      phx-value-column={col}
                      title={"Select column #{col + 1}"}
                      class={column_header_classes(@selected_column == col)}
                    >
                      C{col + 1}
                    </button>

                    <div :for={row <- 0..(@record.chord_matrix.number_rows - 1)} class="contents">
                      <button
                        id={"row-header-#{row}"}
                        type="button"
                        phx-click="select_row"
                        phx-value-row={row}
                        title={"Select row #{row + 1}"}
                        class={row_header_classes(@selected_row == row)}
                      >
                        R{row + 1}
                      </button>

                      <button
                        :for={col <- 0..(@record.chord_matrix.number_columns - 1)}
                        id={"pad-#{row}-#{col}"}
                        type="button"
                        phx-click="select_pad"
                        phx-value-row={row}
                        phx-value-column={col}
                        class={
                          pad_cell_classes(
                            @selected_pad == {row, col},
                            pad_assignment(@record, row, col) != nil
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

                        <%= case pad_assignment(@record, row, col) do %>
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
                      </button>
                    </div>
                  </div>
                </div>

                <div class="space-y-3">
                  <div class="space-y-2 rounded-sm border border-zinc-700/70 bg-zinc-950/70 p-2">
                    <div class="flex items-center justify-between gap-2">
                      <h4 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                        Active Chord Keyboard
                      </h4>
                      <p class="truncate font-mono text-[11px] text-zinc-400">{@keyboard_source}</p>
                    </div>

                    <FullPianoKeyboard.keyboard
                      id="chord-matrix-active-keyboard"
                      keys={piano_keys(@keyboard_active_notes)}
                      height_class="h-28"
                      show_bottom_lane={false}
                      color_mode={:dark}
                    />
                  </div>

                  <div
                    id="pad-mpe-detail-panel"
                    class="space-y-2 rounded-sm border border-zinc-700/70 bg-zinc-950/70 p-2"
                  >
                    <div class="flex items-center justify-between gap-2">
                      <div class="flex items-center gap-2">
                        <h4 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                          Detail MPE Data
                        </h4>
                        <p
                          :if={@latest_pad_performance && @show_detail_mpe_data}
                          class="font-mono text-[10px] text-zinc-400"
                        >
                          {@latest_pad_performance.bpm} BPM · {elem(
                            @latest_pad_performance.time_signature,
                            0
                          )}/{elem(@latest_pad_performance.time_signature, 1)}
                        </p>
                      </div>

                      <button
                        id="toggle-display-detail-mpe-data"
                        type="button"
                        phx-click="toggle_display_detail_mpe_data"
                        role="switch"
                        aria-checked={to_string(@show_detail_mpe_data)}
                        class="group inline-flex items-center gap-2 rounded-sm border border-zinc-700/80 bg-zinc-900/60 px-2 py-1 transition-colors duration-150 hover:border-zinc-500"
                      >
                        <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">Show MPE Charts</span>
                        <span class={[
                          "relative h-4 w-8 rounded-full border transition-colors duration-200",
                          if(@show_detail_mpe_data,
                            do: "border-emerald-300/90 bg-emerald-500/60",
                            else: "border-zinc-500/80 bg-zinc-800"
                          )
                        ]}>
                          <span class={[
                            "absolute top-0.5 size-2.5 rounded-full bg-zinc-100 transition-transform duration-200",
                            if(@show_detail_mpe_data, do: "translate-x-4", else: "translate-x-0.5")
                          ]}></span>
                        </span>
                      </button>
                    </div>

                    <div
                      :if={not @show_detail_mpe_data}
                      class="rounded-sm border border-zinc-700/60 bg-zinc-950/80 p-2 font-mono text-xs text-zinc-400"
                    >
                      MPE charts are hidden. Toggle "Show MPE Charts" to display them.
                    </div>

                    <div
                      :if={
                        @show_detail_mpe_data and
                          @note_matrix == [] and
                          @pressure_chart == [] and @slide_chart == [] and @bend_chart == []
                      }
                      class="rounded-sm border border-zinc-700/60 bg-zinc-950/80 p-2 font-mono text-xs text-zinc-400"
                    >
                      Click an assigned pad while play mode is on to render expression charts.
                    </div>

                    <div
                      :if={
                        @show_detail_mpe_data and
                          (@note_matrix != [] or
                             @pressure_chart != [] or @slide_chart != [] or @bend_chart != [])
                      }
                      class="space-y-2"
                    >
                      <.note_matrix_chart note_matrix={@note_matrix} grid={@note_matrix_grid} />
                      <.mpe_chart
                        title="Pressure"
                        chart={@pressure_chart}
                        grid={@chart_grid}
                        axis={@pressure_axis}
                      />
                      <.mpe_chart
                        title="Slide (Aftertouch)"
                        chart={@slide_chart}
                        grid={@chart_grid}
                        axis={@slide_axis}
                      />
                      <.mpe_chart
                        title="Bend (Vibrato)"
                        chart={@bend_chart}
                        grid={@chart_grid}
                        axis={@bend_axis}
                      />
                    </div>
                  </div>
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
                    phx-click="open_selection_assign_modal_from_context"
                    class="mt-1 flex w-full items-center justify-between rounded-sm border border-emerald-700/70 bg-emerald-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-500"
                  >
                    <span>Assign Chord(s)...</span>
                    <span class="text-[10px] text-emerald-300">Enter</span>
                  </button>

                  <button
                    id="context-clear-selection"
                    type="button"
                    phx-click="clear_selection_assignments"
                    class="mt-1 flex w-full items-center justify-between rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 text-left font-mono text-[11px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                  >
                    <span>Clear Assignment(s)</span>
                    <span class="text-[10px] text-rose-300">Del</span>
                  </button>
                </div>
              <% end %>
            </div>
          </div>

          <aside class="space-y-3">
            <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/50 p-3">
              <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                Selection
              </h3>

              <%= cond do %>
                <% match?({row, col} when is_integer(row) and is_integer(col), @selected_pad) -> %>
                  <% {row, column} = @selected_pad %>
                  <p class="mt-2 font-mono text-xs text-zinc-200">
                    Pad selected: Row {row + 1}, Column {column + 1}
                  </p>

                  <%= case pad_assignment(@record, row, column) do %>
                    <% nil -> %>
                      <p class="mt-2 font-mono text-xs text-zinc-400">No chord assigned.</p>
                    <% assignment -> %>
                      <div class="mt-2 space-y-1 rounded-sm border border-zinc-700/70 bg-zinc-950/70 p-2">
                        <p class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                          Chord Spec
                        </p>
                        <p class="font-mono text-xs text-zinc-200">
                          {ChordSpec.symbol_label(assignment.chord_spec)}
                        </p>
                      </div>

                      <button
                        type="button"
                        phx-click="clear_selected_pad_assignment"
                        class="mt-2 rounded-sm border border-rose-700/80 bg-rose-900/20 px-2.5 py-1.5 font-mono text-[11px] text-rose-200 transition-colors duration-150 hover:border-rose-500"
                      >
                        Clear Pad
                      </button>
                  <% end %>
                <% is_integer(@selected_row) -> %>
                  <p class="mt-2 font-mono text-xs text-zinc-200">
                    Row selected: Row {@selected_row + 1}
                  </p>
                  <p class="mt-2 font-mono text-xs text-zinc-400">
                    The full row is highlighted and row controls are active.
                  </p>
                <% is_integer(@selected_column) -> %>
                  <p class="mt-2 font-mono text-xs text-zinc-200">
                    Column selected: Column {@selected_column + 1}
                  </p>
                  <p class="mt-2 font-mono text-xs text-zinc-400">
                    The full column is highlighted and column controls are active.
                  </p>
                <% true -> %>
                  <p class="mt-2 font-mono text-xs text-zinc-400">
                    Select a pad, row, or column on the board.
                  </p>
              <% end %>
            </div>

            <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/50 p-3">
              <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                Chord Progressions
              </h3>

              <div
                :if={@progressions == []}
                class="mt-2 rounded-sm border border-zinc-700/60 bg-zinc-950/70 p-2"
              >
                <p class="font-mono text-xs text-zinc-400">No stored progressions found.</p>
              </div>

              <div :if={@progressions != []} class="mt-2 space-y-2">
                <div
                  :for={item <- @progressions}
                  class="rounded-sm border border-zinc-700/70 bg-zinc-950/70"
                >
                  <button
                    id={"toggle-progression-#{item.id}"}
                    type="button"
                    phx-click="toggle_progression"
                    phx-value-id={item.id}
                    class="flex w-full items-center justify-between px-2.5 py-2 text-left"
                  >
                    <span class="min-w-0 truncate font-mono text-xs text-zinc-100">{item.name}</span>
                    <span class="font-mono text-[10px] text-zinc-400">
                      {if MapSet.member?(@expanded_progression_ids, item.id), do: "Hide", else: "Show"}
                    </span>
                  </button>

                  <div
                    :if={MapSet.member?(@expanded_progression_ids, item.id)}
                    class="border-t border-zinc-700/60 px-2 py-2"
                  >
                    <%= case Map.get(@progression_records, item.id) do %>
                      <% nil -> %>
                        <p class="font-mono text-xs text-zinc-400">Unable to load progression.</p>
                      <% progression_record -> %>
                        <div class="space-y-1.5">
                          <button
                            id={"assign-sequence-#{item.id}"}
                            type="button"
                            phx-click="assign_progression_to_selection"
                            phx-value-progression_id={item.id}
                            disabled={is_nil(axis_selection(@selected_row, @selected_column))}
                            class="w-full rounded-sm border border-amber-500/80 bg-amber-900/20 px-2 py-1.5 text-left font-mono text-[10px] uppercase tracking-wide text-amber-100 transition-colors duration-150 enabled:hover:border-amber-300 disabled:cursor-not-allowed disabled:opacity-40"
                          >
                            {assign_selection_button_label(@selected_row, @selected_column)}
                          </button>

                          <div
                            :for={
                              {chord_spec, chord_index} <-
                                Enum.with_index(progression_record.progression.chords)
                            }
                            class="flex items-center gap-1 rounded-sm border border-zinc-700/60 bg-zinc-900/70 p-1"
                          >
                            <button
                              type="button"
                              phx-click="play_progression_chord"
                              phx-value-progression_id={item.id}
                              phx-value-chord_index={chord_index}
                              class="rounded-sm border border-emerald-600/80 bg-emerald-800/20 px-1.5 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                            >
                              Play
                            </button>

                            <span class="min-w-0 flex-1 truncate font-mono text-[11px] text-zinc-100">
                              {ChordSpec.symbol_label(chord_spec)}
                            </span>

                            <button
                              id={"assign-#{item.id}-#{chord_index}"}
                              type="button"
                              phx-click="assign_pad_chord"
                              phx-value-progression_id={item.id}
                              phx-value-chord_index={chord_index}
                              disabled={is_nil(@selected_pad)}
                              class="rounded-sm border border-sky-500/80 bg-sky-900/20 px-1.5 py-1 font-mono text-[10px] text-sky-100 transition-colors duration-150 enabled:hover:border-sky-300 disabled:cursor-not-allowed disabled:opacity-40"
                            >
                              Assign
                            </button>
                          </div>
                        </div>
                    <% end %>
                  </div>
                </div>
              </div>
            </div>
          </aside>
        </div>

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
                          @record,
                          @selection_assign_scope,
                          chord_options
                        ) > 0
                      }
                      class="rounded-sm border border-amber-600/70 bg-amber-900/20 px-2 py-1 font-mono text-[10px] text-amber-200"
                    >
                      Only the first {selection_assign_capacity(@record, @selection_assign_scope)} chord(s) will be assigned. {selection_assign_overflow_count(
                        @record,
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
                            @record,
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

        <%= if @show_export_sample_modal do %>
          <div
            id="export-matrix-sample-modal"
            class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
          >
            <div class="w-full max-w-xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
              <h4 class="font-mono text-sm text-zinc-100">Save Matrix As Sample</h4>

              <.form
                for={@export_sample_form}
                id="export-matrix-sample-form"
                as={:export}
                phx-submit="export_matrix_sample"
                class="mt-3 space-y-3"
              >
                <div class="rounded-sm border border-zinc-700/60 bg-zinc-950/80 p-2 font-mono text-xs text-zinc-300">
                  <p>
                    Sample name: {default_export_sample_name(@record)}
                  </p>
                </div>

                <div class="grid gap-3 sm:grid-cols-2">
                  <div class="space-y-1">
                    <span class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                      Active Preset
                    </span>
                    <p class="rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100">
                      {active_preset_export_label(@record)}
                    </p>
                    <input
                      type="hidden"
                      name="export[preset_id]"
                      value={@record.chord_matrix.active_preset_id}
                    />
                  </div>
                </div>

                <div class="rounded-sm border border-zinc-700/60 bg-zinc-950/80 p-2 font-mono text-xs text-zinc-300">
                  <p>Total slices: {matrix_total_slices(@record.chord_matrix)}</p>
                  <p>
                    Slice length: {export_slice_mbeats(
                      @record.chord_matrix,
                      @record.chord_matrix.active_preset_id
                    )} mbeats
                  </p>
                  <p>
                    Preset silence: {preset_silence_mbeats(
                      @record.chord_matrix,
                      @record.chord_matrix.active_preset_id
                    )} mbeats
                  </p>
                  <p>
                    Total duration: {export_total_mbeats(
                      @record.chord_matrix,
                      @record.chord_matrix.active_preset_id
                    )} mbeats
                  </p>
                </div>

                <div class="flex items-center justify-end gap-2">
                  <button
                    id="export-matrix-sample-cancel"
                    type="button"
                    phx-click="close_export_sample_modal"
                    class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                  >
                    Cancel
                  </button>

                  <button
                    id="export-matrix-sample-submit"
                    type="submit"
                    class="rounded-sm border border-emerald-500/90 bg-emerald-900/30 px-2.5 py-1.5 font-mono text-[11px] text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
                  >
                    Save Sample
                  </button>
                </div>
              </.form>
            </div>
          </div>
        <% end %>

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
                    Update name, tempo, frame, total duration, and time signature.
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
                  field={@matrix_settings_form[:pad_total_duration_mbeats]}
                  type="number"
                  min="1"
                  label="Pad Total (mbeats)"
                  required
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

        <%= if @show_preset_editor_modal do %>
          <div
            id="preset-editor-modal"
            class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4"
          >
            <div class="w-full max-w-3xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
              <div class="flex items-start justify-between gap-3">
                <div>
                  <h4 class="font-mono text-sm text-zinc-100">Edit Active Preset</h4>
                  <p class="mt-1 font-mono text-xs text-zinc-400">
                    {active_preset_name(@record)} · {@record.chord_matrix.active_preset_id}
                  </p>
                </div>

                <button
                  id="preset-editor-modal-close"
                  type="button"
                  phx-click="close_preset_editor_modal"
                  class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                >
                  Close
                </button>
              </div>

              <form
                id="preset-settings-modal-form"
                phx-change="set_machine_settings"
                phx-submit="save_preset_settings_modal"
                class="mt-3 space-y-3"
              >
                <label class="space-y-1">
                  <span class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                    Active Preset Sound (mbeats)
                  </span>
                  <input
                    id="chord_matrix_pad_sound_mbeats_modal"
                    name="chord_matrix[pad_sound_mbeats]"
                    type="number"
                    min="1"
                    value={@pad_sound_form[:pad_sound_mbeats].value}
                    class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                    required
                  />
                </label>

                <div class="space-y-3 rounded-sm border border-zinc-700/70 bg-zinc-950/60 p-3">
                  <h5 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                    Machine Settings
                  </h5>

                  <label class="space-y-1">
                    <span class="block font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                      Machine Type
                    </span>
                    <select
                      name="machine[blueprint_id]"
                      value={@machine_settings["blueprint_id"]}
                      class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                    >
                      <option
                        :for={bp <- machine_blueprint_options()}
                        value={bp.id}
                        selected={@machine_settings["blueprint_id"] == bp.id}
                      >
                        {bp.label}
                      </option>
                    </select>
                  </label>

                  <div :if={@machine_schema == []} class="font-mono text-xs text-zinc-400">
                    No parameters required for this machine.
                  </div>

                  <div :if={@machine_schema != []} class="grid gap-2 lg:grid-cols-3">
                    <div :for={field <- @machine_schema} class="space-y-1">
                      <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
                        {field.label}
                      </label>

                      <select
                        :if={field.type == :enum}
                        name={"machine[additional][#{field.name}]"}
                        value={machine_additional_value(@machine_settings, field)}
                        class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                      >
                        <option
                          :for={option <- Map.get(field, :options, [])}
                          value={option.value}
                          selected={
                            machine_additional_value(@machine_settings, field) ==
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
                        value={machine_additional_value(@machine_settings, field)}
                        class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                      />
                    </div>
                  </div>
                </div>

                <div class="flex items-center justify-end gap-2">
                  <button
                    id="preset-settings-modal-save"
                    type="submit"
                    class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                  >
                    Save Preset Settings
                  </button>
                </div>
              </form>
            </div>
          </div>
        <% end %>
      </section>
    </Layouts.app>
    """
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

  defp selection_present?(selected_pad, selected_row, selected_column) do
    match?({row, col} when is_integer(row) and is_integer(col), selected_pad) or
      is_integer(selected_row) or is_integer(selected_column)
  end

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

  defp assign_selection_button_label(selected_row, selected_column) do
    case axis_selection(selected_row, selected_column) do
      {:row, row} -> "Assign Full Progression To Row #{row + 1}"
      {:column, column} -> "Assign Full Progression To Column #{column + 1}"
      nil -> "Select a row or column first"
    end
  end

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
        with {:ok, progression} <- fetch_progression_for_assignment(socket, progression_id) do
          capacity = axis_capacity(socket.assigns.record, axis)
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
            socket.assigns.record.id,
            axis_index,
            progression_id,
            progression.name,
            progression.chords
          )

        :column ->
          ChordMatrices.assign_progression_to_column(
            socket.assigns.record.id,
            axis_index,
            progression_id,
            progression.name,
            progression.chords
          )
      end

    case result do
      {:ok, record} ->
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
         |> assign(:record, record)
         |> assign(:bulk_assign_confirm, nil)
         |> assign_keyboard_from_selected_pad()
         |> put_flash(:info, message)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Assignment failed: #{inspect(reason)}")}
    end
  end

  defp axis_capacity(record, :row), do: record.chord_matrix.number_columns
  defp axis_capacity(record, :column), do: record.chord_matrix.number_rows

  defp axis_target_label(:row, axis_index), do: "selected row #{axis_index + 1}"
  defp axis_target_label(:column, axis_index), do: "selected column #{axis_index + 1}"

  defp parse_non_negative_integer(value) when is_integer(value) and value >= 0, do: {:ok, value}

  defp parse_non_negative_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {number, ""} when number >= 0 -> {:ok, number}
      _ -> {:error, :invalid_integer}
    end
  end

  defp parse_non_negative_integer(_value), do: {:error, :invalid_integer}

  defp parse_positive_integer(value) when is_integer(value) and value > 0, do: {:ok, value}

  defp parse_positive_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {number, ""} when number > 0 -> {:ok, number}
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
          :pad_total_duration -> {:error, :invalid_pad_total_duration_mbeats}
          :time_signature -> {:error, :invalid_time_signature}
          _ -> {:error, :invalid_integer}
        end
    end
  end

  defp maybe_refresh_detail_mpe_data(socket) do
    cond do
      not socket.assigns.show_detail_mpe_data ->
        socket

      not match?({row, col} when is_integer(row) and is_integer(col), socket.assigns.selected_pad) ->
        clear_detail_mpe_data(socket)

      true ->
        {row, col} = socket.assigns.selected_pad

        case ChordMatrixPadPlayer.performance_for_pad(socket.assigns.record, row, col) do
          {:ok, performance} -> assign_detail_mpe_data(socket, performance)
          _ -> clear_detail_mpe_data(socket)
        end
    end
  end

  defp maybe_assign_detail_mpe_data(socket, performance) do
    if socket.assigns.show_detail_mpe_data do
      assign_detail_mpe_data(socket, performance)
    else
      socket
    end
  end

  defp assign_detail_mpe_data(socket, %{frames: frames, duration_ms: duration_ms} = performance) do
    frame_mbeats = socket.assigns.record.chord_matrix.frame_mbeats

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
    |> assign(:latest_pad_performance, performance)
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
    |> assign(:latest_pad_performance, nil)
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

  defp bpm_form(value) do
    to_form(%{"bpm" => to_string(value)}, as: :chord_matrix)
  end

  defp matrix_name_form(value) do
    to_form(%{"name" => to_string(value)}, as: :chord_matrix)
  end

  defp matrix_settings_form(record_or_values)

  defp matrix_settings_form(%{chord_matrix: %ChordMatrix{} = chord_matrix} = record) do
    matrix_settings_form(%{
      "name" => to_string(record.name),
      "bpm" => to_string(chord_matrix.bpm),
      "frame_mbeats" => to_string(chord_matrix.frame_mbeats),
      "pad_total_duration_mbeats" => to_string(chord_matrix.pad_total_duration_mbeats),
      "time_signature_numerator" => to_string(elem(chord_matrix.time_signature, 0)),
      "time_signature_denominator" => to_string(elem(chord_matrix.time_signature, 1))
    })
  end

  defp matrix_settings_form(values) when is_map(values) do
    to_form(
      %{
        "name" => to_string(Map.get(values, "name", "")),
        "bpm" => to_string(Map.get(values, "bpm", "")),
        "frame_mbeats" => to_string(Map.get(values, "frame_mbeats", "")),
        "pad_total_duration_mbeats" =>
          to_string(Map.get(values, "pad_total_duration_mbeats", "")),
        "time_signature_numerator" => to_string(Map.get(values, "time_signature_numerator", "")),
        "time_signature_denominator" =>
          to_string(Map.get(values, "time_signature_denominator", ""))
      },
      as: :matrix_settings
    )
  end

  defp validate_matrix_settings(record, bpm, frame_mbeats, pad_total_duration, time_signature)
       when is_map(record) do
    with {:ok, chord_matrix} <- ChordMatrix.set_bpm(record.chord_matrix, bpm),
         {:ok, chord_matrix} <- ChordMatrix.set_frame_mbeats(chord_matrix, frame_mbeats),
         {:ok, chord_matrix} <-
           ChordMatrix.set_pad_total_duration_mbeats(chord_matrix, pad_total_duration),
         {:ok, chord_matrix} <- ChordMatrix.set_time_signature(chord_matrix, time_signature) do
      {:ok, chord_matrix}
    end
  end

  defp export_sample_form(preset_id) do
    to_form(
      %{
        "preset_id" => to_string(preset_id)
      },
      as: :export
    )
  end

  defp default_export_sample_name(record) do
    "Chord Matrix #{record.id} - #{active_preset_name(record)}"
  end

  defp active_preset_name(record) do
    case Enum.find(record.chord_matrix.presets, &(&1.id == record.chord_matrix.active_preset_id)) do
      nil -> record.chord_matrix.active_preset_id
      preset -> preset.name
    end
  end

  defp active_preset_export_label(record), do: active_preset_name(record)

  defp parse_required_string(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:error, "name is required"}, else: {:ok, trimmed}
  end

  defp parse_required_string(_value), do: {:error, "name is required"}

  defp pad_sound_form(value) do
    to_form(%{"pad_sound_mbeats" => to_string(value)}, as: :chord_matrix)
  end

  defp pad_total_duration_form(value) do
    to_form(%{"pad_total_duration_mbeats" => to_string(value)}, as: :chord_matrix)
  end

  defp new_preset_form(name, pad_sound_mbeats) do
    to_form(
      %{"name" => to_string(name), "pad_sound_mbeats" => to_string(pad_sound_mbeats)},
      as: :preset
    )
  end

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

  defp frame_mbeats_form(value) do
    to_form(%{"frame_mbeats" => to_string(value)}, as: :chord_matrix)
  end

  defp matrix_total_slices(%ChordMatrix{} = chord_matrix) do
    chord_matrix.number_rows * chord_matrix.number_columns
  end

  defp export_slice_mbeats(%ChordMatrix{} = chord_matrix, preset_id) do
    case Enum.find(chord_matrix.presets, &(&1.id == preset_id)) do
      nil -> chord_matrix.pad_total_duration_mbeats
      _preset -> chord_matrix.pad_total_duration_mbeats
    end
  end

  defp export_total_mbeats(%ChordMatrix{} = chord_matrix, preset_id) do
    matrix_total_slices(chord_matrix) * export_slice_mbeats(chord_matrix, preset_id)
  end

  defp preset_silence_mbeats(%ChordMatrix{} = chord_matrix, preset_id) do
    case Enum.find(chord_matrix.presets, &(&1.id == preset_id)) do
      nil -> 0
      preset -> chord_matrix.pad_total_duration_mbeats - preset.pad_sound_mbeats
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

  defp sample_for_preset(samples, preset_id) when is_list(samples) and is_binary(preset_id) do
    Enum.find(samples, &(&1.chord_matrix_preset_id == preset_id))
  end

  defp sample_for_preset(_samples, _preset_id), do: nil

  defp time_signature_form({num, den}) do
    to_form(
      %{
        "time_signature_numerator" => to_string(num),
        "time_signature_denominator" => to_string(den)
      },
      as: :chord_matrix
    )
  end

  defp time_signature_form(%{"numerator" => num, "denominator" => den}) do
    to_form(
      %{
        "time_signature_numerator" => to_string(num),
        "time_signature_denominator" => to_string(den)
      },
      as: :chord_matrix
    )
  end

  defp machine_blueprint_options do
    SampleBlueprint.available_blueprints()
  end

  defp machine_quick_glance_label(machine_config) when is_map(machine_config) do
    blueprint_id =
      Map.get(machine_config, :blueprint_id) ||
        Map.get(machine_config, "blueprint_id") || "unknown"

    case Enum.find(machine_blueprint_options(), &(&1.id == blueprint_id)) do
      nil -> blueprint_id
      blueprint -> blueprint.label
    end
  end

  defp machine_quick_glance_label(_machine_config), do: "Unknown"

  defp machine_quick_glance_settings(machine_config) when is_map(machine_config) do
    additional =
      Map.get(machine_config, :additional_params) ||
        Map.get(machine_config, "additional_params") || %{}

    additional
    |> Enum.sort_by(fn {key, _value} -> to_string(key) end)
    |> Enum.take(2)
    |> Enum.map(fn {key, value} ->
      "#{to_string(key)}=#{quick_glance_value(value)}"
    end)
    |> case do
      [] ->
        "default"

      pairs ->
        suffix = if map_size(additional) > 2, do: ", ...", else: ""
        Enum.join(pairs, ", ") <> suffix
    end
  end

  defp machine_quick_glance_settings(_machine_config), do: "default"

  defp quick_glance_value(value) when is_binary(value) do
    if String.length(value) > 12 do
      String.slice(value, 0, 12) <> "..."
    else
      value
    end
  end

  defp quick_glance_value(value), do: to_string(value)

  defp machine_additional_value(settings, field) do
    additional = Map.get(settings, "additional", %{})
    value = Map.get(additional, field.name, field.default)
    to_string(value)
  end

  defp machine_field_input_step(%{type: :int}), do: "1"

  defp machine_field_input_step(%{type: :float} = field),
    do: to_string(Map.get(field, :step, 0.1))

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

      Enum.map(frame.notes, fn note ->
        {note_series_key(note), x, Map.fetch!(note, value_key)}
      end)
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
      |> Enum.flat_map(fn frame ->
        Enum.map(frame.notes, &{&1, frame.at_mbeat})
      end)
      |> Enum.group_by(fn {note, _at_mbeat} -> note_series_key(note) end)
      |> Enum.flat_map(fn {series_key, entries} ->
        {channel, midi_note_number} = series_channel_note(series_key)

        entries
        |> lifecycle_segments(total_mbeats)
        |> Enum.map(fn %{start_mbeat: start_mbeat, end_mbeat: end_mbeat, label: label} ->
          left_pct = start_mbeat / total_mbeats * 100
          width_pct = max((end_mbeat - start_mbeat) / total_mbeats * 100, 0.5)

          style =
            "left: #{Float.round(left_pct * 1.0, 2)}%; " <>
              "width: #{Float.round(width_pct * 1.0, 2)}%; " <>
              "background-color: #{Map.fetch!(color_map, series_key)};"

          %{
            style: style,
            channel: channel,
            midi_note: midi_note_number,
            label: label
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

              %{
                midi_note: note_number,
                label: "#{note_name}#{octave}",
                segments: []
              }

            note_segments ->
              %{
                midi_note: note_number,
                label: note_segments |> hd() |> Map.fetch!(:label),
                segments: Enum.map(note_segments, &%{style: &1.style})
              }
          end
        end
    end
  end

  defp lifecycle_segments(entries, total_mbeats) do
    {segments, open_segment} =
      entries
      |> Enum.sort_by(fn {_note, at_mbeat} -> at_mbeat end)
      |> Enum.reduce({[], nil}, fn {note, at_mbeat}, {acc, open} ->
        label = note_label(note)

        cond do
          note.note_on and is_nil(open) ->
            {acc, %{start_mbeat: at_mbeat, label: label}}

          note.note_on and not is_nil(open) ->
            closed = Map.put(open, :end_mbeat, at_mbeat)
            {[closed | acc], %{start_mbeat: at_mbeat, label: label}}

          note.note_off and not is_nil(open) ->
            closed = Map.put(open, :end_mbeat, at_mbeat)
            {[closed | acc], nil}

          true ->
            {acc, open}
        end
      end)

    segments =
      if is_nil(open_segment) do
        segments
      else
        [Map.put(open_segment, :end_mbeat, total_mbeats) | segments]
      end

    segments
    |> Enum.reverse()
    |> Enum.filter(fn segment -> segment.end_mbeat >= segment.start_mbeat end)
  end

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
    {
      Map.get(note, :channel, -1),
      Map.get(note, :midi_note, 0),
      Map.get(note, :note_instance_id, 0)
    }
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

  attr :note_matrix, :list, required: true
  attr :grid, :map, required: true

  defp note_matrix_chart(assigns) do
    ~H"""
    <div id="note-matrix" class="space-y-1">
      <div class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">Note matrix</div>
      <div class="relative py-1.5">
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
          :for={{row, index} <- Enum.with_index(@note_matrix)}
          class={[
            "relative z-10 flex h-2.5 items-center border-b border-zinc-700/60 last:border-0",
            rem(index, 2) == 0 && "bg-zinc-900/70"
          ]}
        >
          <div
            :for={segment <- row.segments}
            class="absolute inset-y-0 z-20 opacity-85"
            style={segment.style}
          >
          </div>
          <span class="relative z-10 px-1 font-mono text-[5px] uppercase text-zinc-400">
            {row.label}
          </span>
        </div>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :chart, :list, required: true
  attr :grid, :map, required: true
  attr :axis, :map, required: true

  defp mpe_chart(assigns) do
    ~H"""
    <div>
      <div class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">{@title}</div>
      <svg viewBox={"0 0 600 #{mpe_chart_height()}"} class="w-full overflow-visible bg-zinc-950">
        <line
          :for={x <- @grid.subbeat_xs}
          x1={x}
          y1="0"
          x2={x}
          y2={mpe_chart_height()}
          stroke="var(--ui-chart-x-gridline-color)"
          stroke-opacity="var(--ui-chart-x-gridline-opacity)"
          stroke-width="var(--ui-chart-x-gridline-width)"
        />
        <line
          :for={x <- @grid.beat_xs}
          x1={x}
          y1="0"
          x2={x}
          y2={mpe_chart_height()}
          stroke="var(--ui-chart-x-beat-gridline-color)"
          stroke-opacity="var(--ui-chart-x-beat-gridline-opacity)"
          stroke-width="var(--ui-chart-x-beat-gridline-width)"
        />
        <line
          :for={x <- @grid.bar_xs}
          x1={x}
          y1="0"
          x2={x}
          y2={mpe_chart_height()}
          stroke="var(--ui-chart-x-bar-gridline-color)"
          stroke-opacity="var(--ui-chart-x-bar-gridline-opacity)"
          stroke-width="var(--ui-chart-x-bar-gridline-width)"
        />
        <polyline
          :for={series <- @chart}
          points={series.points}
          fill="none"
          stroke={series.color}
          stroke-width="1.5"
        />
        <line
          x1="0"
          y1="0"
          x2="0"
          y2={mpe_chart_height()}
          stroke="#d4d4d8"
          stroke-opacity="0.85"
          stroke-width="1.1"
        />
        <line
          :for={tick <- @axis.ticks}
          x1="0"
          y1={chart_y_for_value(tick.value, @axis.min, @axis.max)}
          x2="600"
          y2={chart_y_for_value(tick.value, @axis.min, @axis.max)}
          stroke="var(--ui-chart-y-gridline-color)"
          stroke-opacity="var(--ui-chart-y-gridline-opacity)"
          stroke-width="var(--ui-chart-y-gridline-width)"
        />
        <line
          :for={tick <- @axis.ticks}
          x1="0"
          y1={chart_y_for_value(tick.value, @axis.min, @axis.max)}
          x2="6"
          y2={chart_y_for_value(tick.value, @axis.min, @axis.max)}
          stroke="#d4d4d8"
          stroke-opacity="0.8"
          stroke-width="1"
        />
        <text
          :for={tick <- @axis.ticks}
          class="ui-chart-tick-label"
          x="8"
          y={chart_y_for_value(tick.value, @axis.min, @axis.max)}
          fill="#d4d4d8"
          dominant-baseline="middle"
          font-family="ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, Liberation Mono, Courier New, monospace"
        >
          {tick.label}
        </text>
      </svg>
    </div>
    """
  end

  defp chart_y_for_value(value, min_v, max_v) do
    range = max(max_v - min_v, 0.0001)
    @mpe_chart_height - (value - min_v) / range * @mpe_chart_height
  end

  defp mpe_chart_height, do: @mpe_chart_height

  defp default_machine_settings do
    blueprint_id = SampleBlueprint.default_blueprint_id()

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

  defp machine_settings_schema(settings) do
    blueprint_id = Map.get(settings, "blueprint_id", SampleBlueprint.default_blueprint_id())

    case SampleBlueprint.additional_param_schema(blueprint_id) do
      {:ok, schema} -> schema
      {:error, _reason} -> []
    end
  end

  defp assign_machine_settings(socket, machine_config) when is_map(machine_config) do
    blueprint_id =
      Map.get(machine_config, :blueprint_id) || Map.get(machine_config, "blueprint_id") ||
        SampleBlueprint.default_blueprint_id()

    additional =
      Map.get(machine_config, :additional_params) || Map.get(machine_config, "additional_params") ||
        %{}

    settings = normalize_machine_settings(blueprint_id, additional)

    socket
    |> assign(:machine_settings, settings)
    |> assign(:machine_schema, machine_settings_schema(settings))
  end

  defp assign_machine_settings(socket, _machine_config) do
    settings = default_machine_settings()

    socket
    |> assign(:machine_settings, settings)
    |> assign(:machine_schema, machine_settings_schema(settings))
  end

  defp normalize_map_string_keys(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {key, value}, acc ->
      normalized_key = if is_atom(key), do: Atom.to_string(key), else: to_string(key)
      Map.put(acc, normalized_key, value)
    end)
  end

  defp ensure_selected_pad_in_bounds(nil, _row, _column), do: {:error, :invalid_record}

  defp ensure_selected_pad_in_bounds(record, row, column) do
    if row < record.chord_matrix.number_rows and column < record.chord_matrix.number_columns do
      :ok
    else
      {:error, :out_of_bounds}
    end
  end

  defp ensure_row_in_bounds(nil, _row), do: {:error, :invalid_record}

  defp ensure_row_in_bounds(record, row) do
    if row < record.chord_matrix.number_rows, do: :ok, else: {:error, :out_of_bounds}
  end

  defp ensure_column_in_bounds(nil, _column), do: {:error, :invalid_record}

  defp ensure_column_in_bounds(record, column) do
    if column < record.chord_matrix.number_columns, do: :ok, else: {:error, :out_of_bounds}
  end

  defp ensure_progression_loaded(socket, id) do
    case Map.fetch(socket.assigns.progression_records, id) do
      {:ok, _record} ->
        {:ok, socket}

      :error ->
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
    end
  end

  defp fetch_progression_for_assignment(socket, progression_id) do
    case Map.fetch(socket.assigns.progression_records, progression_id) do
      {:ok, progression_record} ->
        {:ok, progression_record.progression}

      :error ->
        case ChordProgressions.fetch_progression(progression_id) do
          {:ok, progression_record} -> {:ok, progression_record.progression}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp pad_assignment(record, row, col) do
    ChordMatrix.assignment_at(record.chord_matrix, row, col)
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

  defp row_header_classes(selected?) do
    [
      "flex h-full w-full items-center justify-center rounded-sm border font-mono text-[10px] transition-colors duration-150",
      if(selected?,
        do: "border-sky-300/90 bg-sky-500/25 text-sky-100",
        else: "border-zinc-700/80 bg-zinc-900/70 text-zinc-400 hover:border-zinc-500"
      )
    ]
  end

  defp column_header_classes(selected?) do
    [
      "h-8 rounded-sm border font-mono text-[10px] transition-colors duration-150",
      if(selected?,
        do: "border-sky-300/90 bg-sky-500/25 text-sky-100",
        else: "border-zinc-700/80 bg-zinc-900/70 text-zinc-400 hover:border-zinc-500"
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

  defp play_notes_for_3s(socket, notes, source_label) do
    final_notes = Enum.filter(notes, &is_integer/1)

    cond do
      final_notes == [] ->
        {:noreply, put_flash(socket, :error, "No notes to play")}

      true ->
        socket = stop_preview(socket)

        channels = Mensch.Midi.Connection.member_channels()

        note_channels =
          final_notes
          |> Enum.uniq()
          |> Enum.take(length(channels))
          |> Enum.zip(channels)

        if note_channels == [] do
          {:noreply, put_flash(socket, :error, "No MIDI channels available")}
        else
          on_messages =
            Enum.flat_map(note_channels, fn {note, channel} ->
              [
                <<0x90 + channel, note, 100>>,
                <<0xD0 + channel, 100>>,
                <<0xE0 + channel, 0, 64>>,
                <<0xB0 + channel, 74, 64>>
              ]
            end)

          case Mensch.Midi.Connection.send_messages(on_messages) do
            :ok ->
              stop_ref = make_ref()
              Process.send_after(self(), {:stop_preview_notes, stop_ref}, 3000)

              {:noreply,
               socket
               |> assign(:keyboard_active_notes, Enum.uniq(final_notes))
               |> assign(:keyboard_source, source_label)
               |> assign(:preview_note_channels, note_channels)
               |> assign(:preview_stop_ref, stop_ref)}

            {:error, :disconnected} ->
              {:noreply, put_flash(socket, :error, "MIDI is disconnected")}
          end
        end
    end
  end

  defp stop_preview(socket) do
    off_messages =
      Enum.flat_map(socket.assigns.preview_note_channels, fn {note, channel} ->
        [
          <<0x80 + channel, note, 0>>,
          <<0x90 + channel, note, 0>>,
          <<0xD0 + channel, 0>>,
          <<0xB0 + channel, 74, 0>>
        ]
      end)

    if off_messages != [] do
      _ = Mensch.Midi.Connection.send_messages(off_messages)
    end

    socket
    |> assign(:preview_note_channels, [])
    |> assign(:preview_stop_ref, nil)
    |> assign_keyboard_from_selected_pad()
  end

  defp assign_keyboard_from_selected_pad(socket) do
    case socket.assigns do
      %{record: %{chord_matrix: %ChordMatrix{} = chord_matrix}, selected_pad: {row, col}} ->
        case ChordMatrix.assignment_at(chord_matrix, row, col) do
          %{chord_spec: %ChordSpec{} = chord_spec} ->
            socket
            |> assign(:keyboard_active_notes, Resolver.resolve(chord_spec))
            |> assign(:keyboard_source, "Selected pad: #{ChordSpec.symbol_label(chord_spec)}")

          _ ->
            socket
            |> assign(:keyboard_active_notes, [])
            |> assign(:keyboard_source, "Selected pad is empty")
        end

      _ ->
        socket
        |> assign(:keyboard_active_notes, [])
        |> assign(:keyboard_source, "No chord selected")
    end
  end

  defp piano_keys(active_notes) when is_list(active_notes) do
    FullPianoKeyboard.key_maps(active_notes: active_notes)
  end

  defp piano_keys(_active_notes), do: []

  defp format_timestamp(value) when is_binary(value) do
    with {:ok, datetime, _offset} <- DateTime.from_iso8601(value) do
      Calendar.strftime(datetime, "%b %-d, %Y %-I:%M:%S %p UTC")
    else
      _ -> value
    end
  end

  defp format_timestamp(value), do: to_string(value)
end
