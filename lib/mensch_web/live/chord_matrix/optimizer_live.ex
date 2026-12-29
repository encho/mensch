defmodule MenschWeb.ChordMatrix.OptimizerLive do
  use MenschWeb, :live_view

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.Harmony.ChordMatrix
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.Resolver
  alias Mensch.Optimization.CandidateGenerator
  alias MenschWeb.FullPianoKeyboard

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:midi_status, Mensch.Midi.Connection.status())
     |> assign(:group, nil)
     |> assign(:matrix_record, nil)
     |> assign(:group_id, nil)
     |> assign(:matrix_id, nil)
     |> assign(:original_assignments, %{})
     |> assign(:pad_candidate_index_lookup, %{})
     |> assign(:working_assignments, %{})
     |> assign(:selected_pad, {0, 0})
     |> assign(:locked_pads, MapSet.new())
     |> assign(:show_pad_context_menu, false)
     |> assign(:pad_context_menu_x, 0)
     |> assign(:pad_context_menu_y, 0)
     |> assign(:pad_context_menu_pad, nil)
     |> assign(:cluster_transitions, [])
     |> assign(:transition_from_cluster, "A")
     |> assign(:transition_to_cluster, "B")
     |> assign(:transition_weight, "1.0")
     |> assign(:inner_cluster_transitions, [])
     |> assign(:inner_transition_cluster, "A")
     |> assign(:inner_transition_weight, "1.0")
     |> assign(:selected_profile_id, default_profile_id())
     |> assign(:show_profile_tables_dialog, false)
     |> assign(:optimization_steps, [])
     |> assign(:optimization_step_counter, 0)
     |> assign(:optimization_running, false)
     |> assign(:optimization_max_steps, 64)
     |> assign(:optimization_runtime, nil)
     |> assign(:show_step_inspect_dialog, false)
     |> assign(:inspected_step_id, nil)
     |> assign(:candidate_specs, [])
     |> assign(:selected_candidate_index, nil)
     |> assign(:selected_result, nil)
     |> assign(:keyboard_keys, FullPianoKeyboard.key_maps())
     |> assign(:keyboard_degree_labels, %{})
     |> assign(:preview_note_channels, [])
     |> assign(:preview_stop_ref, nil)
     |> assign(:error_message, nil)}
  end

  @impl true
  def handle_params(%{"group_id" => group_id, "matrix_id" => matrix_id}, _uri, socket) do
    case load_optimizer_page(group_id, matrix_id) do
      {:ok, assigns} ->
        socket =
          socket
          |> assign(assigns)
          |> load_candidates_for_selected_pad()

        {:noreply, socket}

      {:error, :not_found} ->
        {:noreply,
         socket
         |> put_flash(:error, "Group or matrix not found")
         |> push_navigate(to: ~p"/chord-matrix")}

      {:error, :matrix_not_in_group} ->
        {:noreply,
         socket
         |> put_flash(:error, "Selected matrix does not belong to this group")
         |> push_navigate(to: ~p"/chord-matrix-groups/#{group_id}")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to load optimizer: #{inspect(reason)}")
         |> push_navigate(to: ~p"/chord-matrix")}
    end
  end

  @impl true
  def handle_event("reconnect_midi", _params, socket) do
    {:noreply, assign(socket, :midi_status, Mensch.Midi.Connection.reconnect())}
  end

  @impl true
  def handle_event("select_pad", %{"row" => row_value, "col" => col_value}, socket) do
    with {:ok, row} <- parse_non_negative_integer(row_value),
         {:ok, col} <- parse_non_negative_integer(col_value),
         %{} = matrix_record <- socket.assigns.matrix_record,
         true <- row < matrix_record.chord_matrix.number_rows,
         true <- col < matrix_record.chord_matrix.number_columns do
      {:noreply,
       socket
       |> assign(:selected_pad, {row, col})
       |> load_candidates_for_selected_pad()}
    else
      _ ->
        {:noreply, put_flash(socket, :error, "Invalid pad selection")}
    end
  end

  @impl true
  def handle_event("open_optimizer_pad_context_menu", params, socket) do
    with {:ok, row} <- parse_non_negative_integer(Map.get(params, "row")),
         {:ok, col} <- parse_non_negative_integer(Map.get(params, "col")),
         {:ok, x} <- parse_non_negative_integer(Map.get(params, "x")),
         {:ok, y} <- parse_non_negative_integer(Map.get(params, "y")),
         true <- within_matrix_bounds?(socket.assigns.matrix_record, row, col) do
      {:noreply,
       socket
       |> assign(:selected_pad, {row, col})
       |> load_candidates_for_selected_pad()
       |> assign(:show_pad_context_menu, true)
       |> assign(:pad_context_menu_x, x)
       |> assign(:pad_context_menu_y, y)
       |> assign(:pad_context_menu_pad, {row, col})}
    else
      _ -> {:noreply, assign(socket, :show_pad_context_menu, false)}
    end
  end

  @impl true
  def handle_event("close_optimizer_pad_context_menu", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_pad_context_menu, false)
     |> assign(:pad_context_menu_pad, nil)}
  end

  @impl true
  def handle_event("toggle_pad_lock", _params, socket) do
    case socket.assigns.pad_context_menu_pad do
      {row, col} = pad ->
        locked_pads =
          if MapSet.member?(socket.assigns.locked_pads, pad) do
            MapSet.delete(socket.assigns.locked_pads, pad)
          else
            MapSet.put(socket.assigns.locked_pads, pad)
          end

        message =
          if MapSet.member?(locked_pads, pad) do
            "Pad R#{row + 1}, C#{col + 1} locked"
          else
            "Pad R#{row + 1}, C#{col + 1} unlocked"
          end

        {:noreply,
         socket
         |> assign(:locked_pads, locked_pads)
         |> assign(:show_pad_context_menu, false)
         |> assign(:pad_context_menu_pad, nil)
         |> put_flash(:info, message)}

      _ ->
        {:noreply, put_flash(socket, :error, "No pad selected for lock toggle")}
    end
  end

  @impl true
  def handle_event("set_optimizer_pad_cluster", %{"cluster" => cluster}, socket) do
    case socket.assigns.pad_context_menu_pad do
      {row, col} = pad ->
        normalized_cluster = normalize_cluster_value(cluster)

        case Map.get(socket.assigns.working_assignments, pad) do
          %ChordMatrix.Pad{} = assignment ->
            updated_assignment = %ChordMatrix.Pad{assignment | cluster: normalized_cluster}
            updated_working = Map.put(socket.assigns.working_assignments, pad, updated_assignment)

            {:noreply,
             socket
             |> assign(:working_assignments, updated_working)
             |> assign(:show_pad_context_menu, false)
             |> assign(:pad_context_menu_pad, nil)
             |> put_flash(:info, "Set cluster for pad R#{row + 1}, C#{col + 1}")}

          _ ->
            {:noreply,
             socket
             |> assign(:show_pad_context_menu, false)
             |> assign(:pad_context_menu_pad, nil)
             |> put_flash(:error, "Assign a chord to this pad before setting a cluster")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "No pad selected for cluster update")}
    end
  end

  @impl true
  def handle_event("clear_optimizer_pad_cluster", _params, socket) do
    case socket.assigns.pad_context_menu_pad do
      {row, col} = pad ->
        case Map.get(socket.assigns.working_assignments, pad) do
          %ChordMatrix.Pad{} = assignment ->
            updated_assignment = %ChordMatrix.Pad{assignment | cluster: nil}
            updated_working = Map.put(socket.assigns.working_assignments, pad, updated_assignment)

            {:noreply,
             socket
             |> assign(:working_assignments, updated_working)
             |> assign(:show_pad_context_menu, false)
             |> assign(:pad_context_menu_pad, nil)
             |> put_flash(:info, "Cleared cluster for pad R#{row + 1}, C#{col + 1}")}

          _ ->
            {:noreply,
             socket
             |> assign(:show_pad_context_menu, false)
             |> assign(:pad_context_menu_pad, nil)
             |> put_flash(:error, "Assign a chord to this pad before clearing its cluster")}
        end

      _ ->
        {:noreply, put_flash(socket, :error, "No pad selected for cluster update")}
    end
  end

  @impl true
  def handle_event("add_cluster_transition", %{"transition" => params}, socket) do
    from = params |> Map.get("from", "") |> normalize_cluster_value()
    to = params |> Map.get("to", "") |> normalize_cluster_value()
    weight_value = params |> Map.get("weight", "") |> to_string()

    socket =
      socket
      |> assign(:transition_from_cluster, from)
      |> assign(:transition_to_cluster, to)
      |> assign(:transition_weight, weight_value)

    with true <- from != "" and to != "",
         {:ok, weight} <- parse_positive_float(weight_value) do
      transition = %{from: from, to: to, weight: weight}
      transitions = upsert_transition(socket.assigns.cluster_transitions, transition)

      {:noreply,
       socket
       |> assign(:cluster_transitions, transitions)
       |> put_flash(:info, "Cluster transition saved")}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Select both source and target clusters")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Transition weight must be a positive number")}
    end
  end

  @impl true
  def handle_event("add_cluster_transition", _params, socket) do
    {:noreply, put_flash(socket, :error, "Invalid transition parameters")}
  end

  @impl true
  def handle_event("remove_cluster_transition", %{"index" => index_value}, socket) do
    case parse_transition_index(index_value, socket.assigns.cluster_transitions) do
      {:ok, index} ->
        transitions = List.delete_at(socket.assigns.cluster_transitions, index)
        {:noreply, assign(socket, :cluster_transitions, transitions)}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Invalid transition index")}
    end
  end

  @impl true
  def handle_event(
        "update_cluster_transition_weight",
        %{"index" => index_value, "weight" => weight_value},
        socket
      ) do
    with {:ok, index} <- parse_transition_index(index_value, socket.assigns.cluster_transitions),
         {:ok, weight} <- parse_positive_float(weight_value),
         transition when is_map(transition) <- Enum.at(socket.assigns.cluster_transitions, index) do
      updated_transition = Map.put(transition, :weight, weight)
      updated = List.replace_at(socket.assigns.cluster_transitions, index, updated_transition)

      {:noreply, assign(socket, :cluster_transitions, updated)}
    else
      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Weight must be a positive number")}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid transition update")}
    end
  end

  @impl true
  def handle_event("auto_fill_cluster_transitions", _params, socket) do
    clusters = detected_clusters(socket.assigns.working_assignments)

    transitions =
      for from <- clusters,
          to <- clusters,
          from != "" and to != "",
          from != to do
        %{from: from, to: to, weight: 1.0}
      end

    {:noreply,
     socket
     |> assign(:cluster_transitions, transitions)
     |> put_flash(:info, "Auto-filled #{length(transitions)} cluster transitions")}
  end

  @impl true
  def handle_event("clear_cluster_transitions", _params, socket) do
    transitions = default_cluster_transitions(socket.assigns.working_assignments)

    {:noreply,
     socket
     |> assign(:cluster_transitions, transitions)
     |> put_flash(:info, "Reset to #{length(transitions)} default cluster transitions")}
  end

  @impl true
  def handle_event("add_inner_cluster_transition", %{"inner_transition" => params}, socket) do
    cluster = params |> Map.get("cluster", "") |> normalize_cluster_value()
    weight_value = params |> Map.get("weight", "") |> to_string()

    socket =
      socket
      |> assign(:inner_transition_cluster, cluster)
      |> assign(:inner_transition_weight, weight_value)

    with true <- cluster != "",
         {:ok, weight} <- parse_positive_float(weight_value) do
      transition = %{cluster: cluster, weight: weight}
      transitions = upsert_inner_transition(socket.assigns.inner_cluster_transitions, transition)

      {:noreply,
       socket
       |> assign(:inner_cluster_transitions, transitions)
       |> put_flash(:info, "Inner-cluster transition saved")}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Select a cluster")}

      {:error, _reason} ->
        {:noreply,
         put_flash(socket, :error, "Inner-cluster transition weight must be a positive number")}
    end
  end

  @impl true
  def handle_event("add_inner_cluster_transition", _params, socket) do
    {:noreply, put_flash(socket, :error, "Invalid inner transition parameters")}
  end

  @impl true
  def handle_event("remove_inner_cluster_transition", %{"index" => index_value}, socket) do
    case parse_transition_index(index_value, socket.assigns.inner_cluster_transitions) do
      {:ok, index} ->
        transitions = List.delete_at(socket.assigns.inner_cluster_transitions, index)
        {:noreply, assign(socket, :inner_cluster_transitions, transitions)}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Invalid inner transition index")}
    end
  end

  @impl true
  def handle_event(
        "update_inner_cluster_transition_weight",
        %{"index" => index_value, "weight" => weight_value},
        socket
      ) do
    with {:ok, index} <-
           parse_transition_index(index_value, socket.assigns.inner_cluster_transitions),
         {:ok, weight} <- parse_positive_float(weight_value),
         transition when is_map(transition) <-
           Enum.at(socket.assigns.inner_cluster_transitions, index) do
      updated_transition = Map.put(transition, :weight, weight)

      updated =
        List.replace_at(socket.assigns.inner_cluster_transitions, index, updated_transition)

      {:noreply, assign(socket, :inner_cluster_transitions, updated)}
    else
      {:error, _reason} ->
        {:noreply,
         put_flash(socket, :error, "Inner-cluster transition weight must be a positive number")}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid inner transition update")}
    end
  end

  @impl true
  def handle_event("auto_fill_inner_cluster_transitions", _params, socket) do
    transitions =
      socket.assigns.working_assignments
      |> detected_clusters()
      |> Enum.map(fn cluster -> %{cluster: cluster, weight: 1.0} end)

    {:noreply,
     socket
     |> assign(:inner_cluster_transitions, transitions)
     |> put_flash(:info, "Auto-filled #{length(transitions)} inner-cluster transitions")}
  end

  @impl true
  def handle_event("clear_inner_cluster_transitions", _params, socket) do
    transitions = default_inner_cluster_transitions(socket.assigns.working_assignments)

    {:noreply,
     socket
     |> assign(:inner_cluster_transitions, transitions)
     |> put_flash(:info, "Reset to #{length(transitions)} default inner-cluster transitions")}
  end

  @impl true
  def handle_event("select_optimization_profile", %{"profile_id" => profile_id}, socket) do
    case fetch_profile(profile_id) do
      {:ok, _profile} ->
        candidate_lookup =
          build_pad_candidate_index_lookup(socket.assigns.original_assignments, profile_id)

        {:noreply,
         socket
         |> assign(:selected_profile_id, profile_id)
         |> assign(:pad_candidate_index_lookup, candidate_lookup)
         |> load_candidates_for_selected_pad()
         |> put_flash(:info, "Optimization profile set to #{profile_label(profile_id)}")}

      {:error, :unknown_profile} ->
        {:noreply, put_flash(socket, :error, "Unknown optimization profile")}
    end
  end

  @impl true
  def handle_event("open_profile_tables_dialog", _params, socket) do
    {:noreply, assign(socket, :show_profile_tables_dialog, true)}
  end

  @impl true
  def handle_event("close_profile_tables_dialog", _params, socket) do
    {:noreply, assign(socket, :show_profile_tables_dialog, false)}
  end

  @impl true
  def handle_event("start_optimization", _params, socket) do
    if socket.assigns.optimization_running do
      {:noreply, socket}
    else
      runtime = initialize_optimization_runtime(socket)
      send(self(), :optimization_tick)

      {:noreply,
       socket
       |> assign(:optimization_running, true)
       |> assign(:optimization_runtime, runtime)
       |> put_flash(:info, "Optimization run started")}
    end
  end

  @impl true
  def handle_event("stop_optimization", _params, socket) do
    {:noreply,
     socket
     |> assign(:optimization_running, false)
     |> assign(:optimization_runtime, nil)
     |> put_flash(:info, "Optimization run stopped")}
  end

  @impl true
  def handle_event("set_optimization_max_steps", params, socket) do
    value =
      case params do
        %{"optimization" => %{"max_steps" => max_steps}} -> max_steps
        %{"max_steps" => max_steps} -> max_steps
        _ -> nil
      end

    with {:ok, parsed} <- parse_non_negative_integer(to_string(value)),
         true <- parsed > 0 do
      {:noreply, assign(socket, :optimization_max_steps, parsed)}
    else
      _ -> {:noreply, put_flash(socket, :error, "Max steps must be a positive integer")}
    end
  end

  @impl true
  def handle_event("inspect_optimization_step", params, socket) do
    step_id = Map.get(params, "step_id") || Map.get(params, "step-id")

    case find_optimization_step(socket.assigns.optimization_steps, step_id) do
      nil ->
        {:noreply, put_flash(socket, :error, "Optimization step not found")}

      _step ->
        {:noreply,
         socket
         |> assign(:show_step_inspect_dialog, true)
         |> assign(:inspected_step_id, step_id)}
    end
  end

  @impl true
  def handle_event("close_optimization_step_dialog", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_step_inspect_dialog, false)
     |> assign(:inspected_step_id, nil)}
  end

  @impl true
  def handle_event("select_candidate", %{"index" => index_value}, socket) do
    case parse_candidate_index(index_value, socket.assigns.candidate_specs) do
      {:ok, index} ->
        {:noreply,
         socket
         |> assign(:selected_candidate_index, index)
         |> assign_selected_candidate_result()}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Invalid candidate selection")}
    end
  end

  @impl true
  def handle_event("play_candidate", %{"index" => index_value}, socket) do
    case parse_candidate_index(index_value, socket.assigns.candidate_specs) do
      {:ok, index} ->
        case Enum.at(socket.assigns.candidate_specs, index) do
          %{final_notes: notes} when is_list(notes) ->
            play_notes_for_3s(socket, notes)

          _ ->
            {:noreply, put_flash(socket, :error, "Candidate not found")}
        end

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Invalid candidate selection")}
    end
  end

  @impl true
  def handle_event("assign_candidate", %{"index" => index_value}, socket) do
    with {:ok, index} <- parse_candidate_index(index_value, socket.assigns.candidate_specs),
         %{chord_spec: %ChordSpec{} = chord_spec} <-
           Enum.at(socket.assigns.candidate_specs, index),
         {row, col} when is_integer(row) and is_integer(col) <- socket.assigns.selected_pad do
      if MapSet.member?(socket.assigns.locked_pads, {row, col}) do
        {:noreply, put_flash(socket, :error, "Pad is locked. Unlock it first to reassign.")}
      else
        existing_assignment = Map.get(socket.assigns.working_assignments, {row, col})

        updated_assignment =
          case existing_assignment do
            %ChordMatrix.Pad{} = assignment ->
              %ChordMatrix.Pad{assignment | chord_spec: chord_spec}

            _ ->
              %ChordMatrix.Pad{chord_spec: chord_spec, cluster: nil}
          end

        updated_working =
          Map.put(socket.assigns.working_assignments, {row, col}, updated_assignment)

        {:noreply,
         socket
         |> assign(:working_assignments, updated_working)
         |> assign(:selected_candidate_index, index)
         |> assign_selected_candidate_result()
         |> put_flash(:info, "Assigned candidate to optimizer matrix")}
      end
    else
      _ -> {:noreply, put_flash(socket, :error, "Failed to assign candidate")}
    end
  end

  @impl true
  def handle_event("apply_optimized_matrix", _params, socket) do
    with %{} = matrix_record <- socket.assigns.matrix_record,
         {:ok, target_set_id} <- target_set_id_for_matrix(socket.assigns.group, matrix_record.id),
         {:ok, cloned_record} <- ChordMatrices.clone_chord_matrix(matrix_record.id),
         :ok <- persist_working_assignments(cloned_record.id, socket.assigns.working_assignments),
         :ok <- persist_cluster_transitions(cloned_record.id, socket.assigns.cluster_transitions),
         :ok <-
           persist_inner_cluster_transitions(
             cloned_record.id,
             socket.assigns.inner_cluster_transitions
           ),
         {:ok, _renamed_record} <-
           ChordMatrices.update_name(
             cloned_record.id,
             optimized_matrix_name(socket.assigns.selected_profile_id)
           ),
         {:ok, _group} <-
           add_matrix_to_group_set(socket.assigns.group_id, target_set_id, cloned_record.id),
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(socket.assigns.group_id) do
      {:noreply,
       socket
       |> put_flash(:info, "Optimized chord matrix saved as a new matrix")
       |> push_navigate(
         to: ~p"/chord-matrix-groups/#{socket.assigns.group_id}?matrix_id=#{cloned_record.id}"
       )}
    else
      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to apply optimized matrix: #{inspect(reason)}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Failed to apply optimized matrix")}
    end
  end

  @impl true
  def handle_info(:optimization_tick, socket) do
    cond do
      not socket.assigns.optimization_running ->
        {:noreply, socket}

      socket.assigns.optimization_step_counter >= socket.assigns.optimization_max_steps ->
        {:noreply,
         socket
         |> assign(:optimization_running, false)
         |> assign(:optimization_runtime, nil)
         |> put_flash(:info, "Optimization reached max step limit")}

      true ->
        runtime = socket.assigns.optimization_runtime || initialize_optimization_runtime(socket)

        {updated_assignments, runtime_after_tick} = coordinate_descent_tick(socket, runtime)

        step_number = socket.assigns.optimization_step_counter + 1

        step =
          materialize_optimization_step(
            step_number,
            updated_assignments,
            socket.assigns.locked_pads,
            socket.assigns.cluster_transitions,
            socket.assigns.inner_cluster_transitions,
            socket.assigns.pad_candidate_index_lookup,
            socket.assigns.selected_profile_id
          )

        socket =
          socket
          |> assign(:working_assignments, updated_assignments)
          |> assign(:optimization_step_counter, step_number)
          |> assign(:optimization_steps, [step | socket.assigns.optimization_steps])
          |> assign(:optimization_runtime, runtime_after_tick)
          |> load_candidates_for_selected_pad()

        cond do
          step_number >= socket.assigns.optimization_max_steps ->
            {:noreply,
             socket
             |> assign(:optimization_running, false)
             |> assign(:optimization_runtime, nil)
             |> put_flash(:info, "Optimization reached max step limit")}

          runtime_after_tick.converged ->
            {:noreply,
             socket
             |> assign(:optimization_running, false)
             |> assign(:optimization_runtime, nil)
             |> put_flash(:info, "Optimization converged with no further improvements")}

          true ->
            send(self(), :optimization_tick)
            {:noreply, socket}
        end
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
      <section class="mx-auto w-full max-w-7xl space-y-4">
        <div class="flex flex-wrap items-center justify-between gap-3">
          <div class="flex items-center gap-3">
            <.link
              navigate={~p"/chord-matrix-groups/#{@group_id}?matrix_id=#{@matrix_id}"}
              class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
            >
              Back To Group Detail
            </.link>

            <h1 class="font-mono text-lg text-zinc-100">Chord Matrix Optimizer</h1>
          </div>

          <button
            id="optimizer-apply-top"
            type="button"
            phx-click="apply_optimized_matrix"
            class="rounded-sm border-2 border-emerald-300 bg-emerald-700/80 px-5 py-3 font-mono text-sm font-bold uppercase tracking-wide text-emerald-50 shadow-lg shadow-emerald-900/40 transition-colors duration-150 hover:border-emerald-200 hover:bg-emerald-600"
          >
            Save Optimized Chord Matrix
          </button>

          <button
            id="optimizer-start-run"
            type="button"
            phx-click="start_optimization"
            disabled={@optimization_running}
            class="rounded-sm border-2 border-cyan-300 bg-cyan-700/80 px-5 py-3 font-mono text-sm font-bold uppercase tracking-wide text-cyan-50 shadow-lg shadow-cyan-900/40 transition-colors duration-150 hover:border-cyan-200 hover:bg-cyan-600"
          >
            {if @optimization_running, do: "Optimization Running", else: "Start Optimization"}
          </button>

          <button
            id="optimizer-stop-run"
            type="button"
            phx-click="stop_optimization"
            disabled={not @optimization_running}
            class="rounded-sm border-2 border-rose-300 bg-rose-700/80 px-5 py-3 font-mono text-sm font-bold uppercase tracking-wide text-rose-50 shadow-lg shadow-rose-900/40 transition-colors duration-150 hover:border-rose-200 hover:bg-rose-600"
          >
            Stop Optimization
          </button>
        </div>

        <p class="font-mono text-xs text-zinc-400">
          Select a pad, browse candidates from the original pad harmonic identity, preview, assign, and apply.
        </p>

        <div class="ui-radius-table border border-cyan-600/35 bg-cyan-950/15 p-3">
          <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
            <h2 class="font-mono text-sm text-cyan-100">Optimization Profile</h2>
            <button
              type="button"
              phx-click="open_profile_tables_dialog"
              class="rounded-sm border border-cyan-500/80 bg-cyan-900/25 px-3 py-1 font-mono text-[10px] font-semibold uppercase tracking-wide text-cyan-100 transition-colors duration-150 hover:border-cyan-300"
            >
              View Profile Tables
            </button>
          </div>

          <p class="mb-2 font-mono text-[11px] text-zinc-300">
            Profile presets define hard-coded scoring weights used by the optimizer configuration.
          </p>

          <form id="optimizer-profile-form" phx-change="select_optimization_profile" class="max-w-sm">
            <label class="space-y-1">
              <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">Profile</span>
              <select
                name="profile_id"
                class="w-full rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
              >
                <option
                  :for={profile <- optimization_profiles()}
                  value={profile.id}
                  selected={@selected_profile_id == profile.id}
                >
                  {profile.name}
                </option>
              </select>
            </label>
          </form>

          <p class="mt-2 font-mono text-[11px] text-cyan-100/90">
            Active profile: {profile_label(@selected_profile_id)}
          </p>
        </div>

        <div class="ui-radius-table border border-emerald-600/35 bg-emerald-950/10 p-3">
          <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
            <h2 class="font-mono text-sm text-emerald-100">Optimization Steps</h2>
            <p class="font-mono text-[11px] text-zinc-300">
              Coordinate descent runs until stop, convergence, or max-step limit.
            </p>
          </div>

          <div class="mb-2 grid grid-cols-1 gap-2 md:grid-cols-[auto_auto_1fr] md:items-end">
            <form
              id="optimizer-max-steps-form"
              phx-change="set_optimization_max_steps"
              class="max-w-[13rem]"
            >
              <label class="space-y-1">
                <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">Max Steps</span>
                <input
                  type="number"
                  min="1"
                  step="1"
                  name="optimization[max_steps]"
                  value={@optimization_max_steps}
                  class="w-full rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                />
              </label>
            </form>

            <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1">
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Status</p>
              <p class="font-mono text-xs text-zinc-100">
                {if @optimization_running, do: "Running", else: "Idle"}
              </p>
            </div>
          </div>

          <% latest_step = latest_optimization_step(@optimization_steps) %>
          <div class="mb-3 overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
            <table class="min-w-[48rem] w-full text-left font-mono text-xs text-zinc-200">
              <thead>
                <tr class="border-b border-zinc-700/70 text-zinc-400">
                  <th class="px-2 py-2 font-normal" colspan="5">
                    Latest Objective Breakdown (Weighted Contribution Share)
                  </th>
                </tr>
                <tr class="border-b border-zinc-700/70 text-zinc-500">
                  <th class="px-2 py-1 font-normal">Term</th>
                  <th class="px-2 py-1 font-normal">Raw</th>
                  <th class="px-2 py-1 font-normal">Weight</th>
                  <th class="px-2 py-1 font-normal">Weighted</th>
                  <th class="px-2 py-1 font-normal">Share</th>
                </tr>
              </thead>
              <tbody>
                <tr :if={is_nil(latest_step)}>
                  <td colspan="5" class="px-2 py-2 text-zinc-400">
                    No optimization step yet.
                  </td>
                </tr>
                <tr
                  :for={row <- objective_breakdown_rows(latest_step)}
                  class="border-b border-zinc-700/40 last:border-b-0"
                >
                  <td class="px-2 py-1.5">{row.term}</td>
                  <td class="px-2 py-1.5">{format_weight(row.raw)}</td>
                  <td class="px-2 py-1.5">{format_weight(row.weight)}</td>
                  <td class="px-2 py-1.5">{format_weight(row.weighted)}</td>
                  <td class="px-2 py-1.5">{format_percent(row.share)}</td>
                </tr>
              </tbody>
            </table>
          </div>

          <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
            <table class="min-w-[58rem] w-full text-left font-mono text-xs text-zinc-200">
              <thead>
                <tr class="border-b border-zinc-700/70 text-zinc-400">
                  <th class="px-2 py-2 font-normal">Step</th>
                  <th class="px-2 py-2 font-normal">Profile</th>
                  <th class="px-2 py-2 font-normal">Aggregate Score</th>
                  <th class="px-2 py-2 font-normal">Leaf Count</th>
                  <th class="px-2 py-2 font-normal">Inter Transitions</th>
                  <th class="px-2 py-2 font-normal">Inner Transitions</th>
                  <th class="px-2 py-2 font-normal">Actions</th>
                </tr>
              </thead>
              <tbody>
                <tr :if={@optimization_steps == []}>
                  <td colspan="7" class="px-2 py-3 text-zinc-400">
                    No optimization steps yet. Click "Start Optimization" to compute the first step.
                  </td>
                </tr>

                <tr
                  :for={step <- @optimization_steps}
                  class="border-b border-zinc-700/40 last:border-b-0"
                >
                  <td class="px-2 py-2">{step.step_number}</td>
                  <td class="px-2 py-2">{profile_label(step.profile_id)}</td>
                  <td class="px-2 py-2">{format_weight(step.aggregate_score)}</td>
                  <td class="px-2 py-2">{length(step.leaf_scores)}</td>
                  <td class="px-2 py-2">{length(step.cluster_transition_scores)}</td>
                  <td class="px-2 py-2">{length(step.inner_cluster_transition_scores)}</td>
                  <td class="px-2 py-2">
                    <button
                      type="button"
                      phx-click="inspect_optimization_step"
                      phx-value-step-id={step.id}
                      class="rounded-sm border border-emerald-500/80 bg-emerald-900/20 px-2 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
                    >
                      Inspect
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>

        <div class="ui-radius-table border border-violet-600/40 bg-violet-950/15 p-3">
          <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
            <h2 class="font-mono text-sm text-violet-100">Cluster Transition Weighting</h2>
            <div class="flex items-center gap-1">
              <button
                type="button"
                phx-click="auto_fill_cluster_transitions"
                class="rounded-sm border border-violet-500/80 bg-violet-900/30 px-2 py-1 font-mono text-[10px] text-violet-100 transition-colors duration-150 hover:border-violet-300"
              >
                Auto Fill
              </button>
              <button
                type="button"
                phx-click="clear_cluster_transitions"
                class="rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
              >
                Clear
              </button>
            </div>
          </div>

          <p class="mb-2 font-mono text-[11px] text-zinc-300">
            Configure directed cluster edges and their optimizer weighting.
          </p>

          <form
            id="optimizer-cluster-transition-form"
            phx-submit="add_cluster_transition"
            class="mb-3 grid grid-cols-1 gap-2 md:grid-cols-[1fr_auto_1fr_auto_auto] md:items-end"
          >
            <label class="space-y-1">
              <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">From</span>
              <select
                name="transition[from]"
                class="w-full rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
              >
                <option
                  :for={cluster <- transition_cluster_options(@working_assignments)}
                  value={cluster}
                  selected={@transition_from_cluster == cluster}
                >
                  {cluster}
                </option>
              </select>
            </label>

            <div class="pb-1 font-mono text-xs text-zinc-400">-></div>

            <label class="space-y-1">
              <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">To</span>
              <select
                name="transition[to]"
                class="w-full rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
              >
                <option
                  :for={cluster <- transition_cluster_options(@working_assignments)}
                  value={cluster}
                  selected={@transition_to_cluster == cluster}
                >
                  {cluster}
                </option>
              </select>
            </label>

            <label class="space-y-1">
              <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">Weight</span>
              <input
                type="number"
                min="0.01"
                step="0.01"
                name="transition[weight]"
                value={@transition_weight}
                class="w-24 rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
              />
            </label>

            <button
              type="submit"
              class="rounded-sm border border-violet-400/80 bg-violet-800/35 px-3 py-1.5 font-mono text-xs font-semibold uppercase tracking-wide text-violet-100 transition-colors duration-150 hover:border-violet-300"
            >
              Add
            </button>
          </form>

          <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
            <table class="min-w-[34rem] w-full text-left font-mono text-xs text-zinc-200">
              <thead>
                <tr class="border-b border-zinc-700/70 text-zinc-400">
                  <th class="px-2 py-2 font-normal">From</th>
                  <th class="px-2 py-2 font-normal">To</th>
                  <th class="px-2 py-2 font-normal">Weight</th>
                  <th class="px-2 py-2 font-normal">Actions</th>
                </tr>
              </thead>
              <tbody>
                <tr :if={@cluster_transitions == []}>
                  <td colspan="4" class="px-2 py-3 text-zinc-400">
                    No cluster transitions configured.
                  </td>
                </tr>
                <tr
                  :for={{transition, index} <- Enum.with_index(@cluster_transitions)}
                  class="border-b border-zinc-700/40 last:border-b-0"
                >
                  <td class="px-2 py-2">{transition.from}</td>
                  <td class="px-2 py-2">{transition.to}</td>
                  <td class="px-2 py-2">
                    <input
                      type="number"
                      min="0.01"
                      step="0.01"
                      name="weight"
                      value={format_weight(transition.weight)}
                      phx-blur="update_cluster_transition_weight"
                      phx-value-index={index}
                      class="w-24 rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                    />
                  </td>
                  <td class="px-2 py-2">
                    <button
                      type="button"
                      phx-click="remove_cluster_transition"
                      phx-value-index={index}
                      class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                    >
                      Remove
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <div class="mt-3 rounded-sm border border-violet-600/35 bg-violet-950/10 p-2">
            <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
              <h3 class="font-mono text-xs uppercase tracking-wide text-violet-100">
                Inner-Cluster Transition Weighting
              </h3>
              <div class="flex items-center gap-1">
                <button
                  type="button"
                  phx-click="auto_fill_inner_cluster_transitions"
                  class="rounded-sm border border-violet-500/80 bg-violet-900/30 px-2 py-1 font-mono text-[10px] text-violet-100 transition-colors duration-150 hover:border-violet-300"
                >
                  Auto Fill
                </button>
                <button
                  type="button"
                  phx-click="clear_inner_cluster_transitions"
                  class="rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                >
                  Clear
                </button>
              </div>
            </div>

            <form
              id="optimizer-inner-cluster-transition-form"
              phx-submit="add_inner_cluster_transition"
              class="mb-2 grid grid-cols-1 gap-2 md:grid-cols-[1fr_auto_auto] md:items-end"
            >
              <label class="space-y-1">
                <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">Cluster</span>
                <select
                  name="inner_transition[cluster]"
                  class="w-full rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                >
                  <option
                    :for={cluster <- transition_cluster_options(@working_assignments)}
                    value={cluster}
                    selected={@inner_transition_cluster == cluster}
                  >
                    {cluster}
                  </option>
                </select>
              </label>

              <label class="space-y-1">
                <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-300">Weight</span>
                <input
                  type="number"
                  min="0.01"
                  step="0.01"
                  name="inner_transition[weight]"
                  value={@inner_transition_weight}
                  class="w-24 rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                />
              </label>

              <button
                type="submit"
                class="rounded-sm border border-violet-400/80 bg-violet-800/35 px-3 py-1.5 font-mono text-xs font-semibold uppercase tracking-wide text-violet-100 transition-colors duration-150 hover:border-violet-300"
              >
                Add
              </button>
            </form>

            <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
              <table class="min-w-[22rem] w-full text-left font-mono text-xs text-zinc-200">
                <thead>
                  <tr class="border-b border-zinc-700/70 text-zinc-400">
                    <th class="px-2 py-2 font-normal">Cluster</th>
                    <th class="px-2 py-2 font-normal">Weight</th>
                    <th class="px-2 py-2 font-normal">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  <tr :if={@inner_cluster_transitions == []}>
                    <td colspan="3" class="px-2 py-3 text-zinc-400">
                      No inner-cluster transitions configured.
                    </td>
                  </tr>
                  <tr
                    :for={{transition, index} <- Enum.with_index(@inner_cluster_transitions)}
                    class="border-b border-zinc-700/40 last:border-b-0"
                  >
                    <td class="px-2 py-2">{transition.cluster}</td>
                    <td class="px-2 py-2">
                      <input
                        type="number"
                        min="0.01"
                        step="0.01"
                        name="weight"
                        value={format_weight(transition.weight)}
                        phx-blur="update_inner_cluster_transition_weight"
                        phx-value-index={index}
                        class="w-24 rounded-sm border border-zinc-600 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
                      />
                    </td>
                    <td class="px-2 py-2">
                      <button
                        type="button"
                        phx-click="remove_inner_cluster_transition"
                        phx-value-index={index}
                        class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                      >
                        Remove
                      </button>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>

          <div class="mt-3 overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
            <% permutations =
              cluster_transition_permutations(
                @cluster_transitions,
                @inner_cluster_transitions,
                @working_assignments
              ) %>
            <table class="min-w-[60rem] w-full text-left font-mono text-xs text-zinc-200">
              <thead>
                <tr class="border-b border-zinc-700/70 text-zinc-400">
                  <th class="px-2 py-2 font-normal">Edge</th>
                  <th class="px-2 py-2 font-normal">Transition Weight</th>
                  <th class="px-2 py-2 font-normal">Edge Weight</th>
                  <th class="px-2 py-2 font-normal">Permutation</th>
                  <th class="px-2 py-2 font-normal">From Pad</th>
                  <th class="px-2 py-2 font-normal">From Symbol</th>
                  <th class="px-2 py-2 font-normal">To Pad</th>
                  <th class="px-2 py-2 font-normal">To Symbol</th>
                </tr>
              </thead>
              <tbody>
                <tr :if={@cluster_transitions == [] and @inner_cluster_transitions == []}>
                  <td colspan="8" class="px-2 py-3 text-zinc-400">
                    Add cluster or inner-cluster transitions to generate permutations.
                  </td>
                </tr>
                <tr :if={
                  (@cluster_transitions != [] or @inner_cluster_transitions != []) and
                    permutations == []
                }>
                  <td colspan="8" class="px-2 py-3 text-zinc-400">
                    No permutations available for the configured transitions and clustered pads.
                  </td>
                </tr>
                <tr
                  :for={row <- permutations}
                  class="border-b border-zinc-700/40 last:border-b-0"
                >
                  <td class="px-2 py-2">{row.edge}</td>
                  <td class="px-2 py-2">{row.transition_weight}</td>
                  <td class="px-2 py-2">{row.edge_weight}</td>
                  <td class="px-2 py-2">{row.permutation}</td>
                  <td class="px-2 py-2">{row.from_pad}</td>
                  <td class="px-2 py-2">{row.from_symbol}</td>
                  <td class="px-2 py-2">{row.to_pad}</td>
                  <td class="px-2 py-2">{row.to_symbol}</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>

        <%= if @show_profile_tables_dialog do %>
          <div class="fixed inset-0 z-40 bg-black/70" phx-click="close_profile_tables_dialog"></div>

          <div class="fixed inset-0 z-50 flex items-start justify-center overflow-y-auto p-4">
            <div class="w-full max-w-7xl rounded-sm border border-cyan-500/60 bg-zinc-950/95 p-4 shadow-2xl">
              <div class="mb-3 flex items-center justify-between gap-3">
                <h2 class="font-mono text-sm uppercase tracking-wide text-cyan-100">
                  Optimization Profile Weights
                </h2>

                <button
                  type="button"
                  phx-click="close_profile_tables_dialog"
                  class="rounded-sm border border-zinc-600 bg-zinc-900/80 px-3 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                >
                  Close
                </button>
              </div>

              <div class="space-y-4">
                <%= for profile <- optimization_profiles() do %>
                  <div class="rounded-sm border border-zinc-700/70 bg-black/25 p-3">
                    <h3 class="mb-2 font-mono text-xs uppercase tracking-wide text-cyan-100">
                      {profile.name}
                    </h3>

                    <div class="grid grid-cols-1 gap-3 xl:grid-cols-3">
                      <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/35">
                        <table class="min-w-[19rem] w-full font-mono text-[11px] text-zinc-200">
                          <thead>
                            <tr class="border-b border-zinc-700/70 text-zinc-400">
                              <th class="px-2 py-2 text-left font-normal" colspan="2">
                                Objective Weights
                              </th>
                            </tr>
                          </thead>
                          <tbody>
                            <tr
                              :for={{label, value} <- ordered_objective_rows(profile.objective)}
                              class="border-b border-zinc-700/40 last:border-b-0"
                            >
                              <td class="px-2 py-1.5">{label}</td>
                              <td class="px-2 py-1.5 text-right">{format_weight(value)}</td>
                            </tr>
                          </tbody>
                        </table>
                      </div>

                      <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/35">
                        <table class="min-w-[24rem] w-full font-mono text-[11px] text-zinc-200">
                          <thead>
                            <tr class="border-b border-zinc-700/70 text-zinc-400">
                              <th class="px-2 py-2 text-left font-normal" colspan="2">
                                Transition Weights
                              </th>
                            </tr>
                          </thead>
                          <tbody>
                            <tr
                              :for={{label, value} <- ordered_transition_rows(profile.transition)}
                              class="border-b border-zinc-700/40 last:border-b-0"
                            >
                              <td class="px-2 py-1.5">{label}</td>
                              <td class="px-2 py-1.5 text-right">{format_weight(value)}</td>
                            </tr>
                          </tbody>
                        </table>
                      </div>

                      <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/35">
                        <table class="min-w-[19rem] w-full font-mono text-[11px] text-zinc-200">
                          <thead>
                            <tr class="border-b border-zinc-700/70 text-zinc-400">
                              <th class="px-2 py-2 text-left font-normal" colspan="2">
                                Voicing Weights
                              </th>
                            </tr>
                          </thead>
                          <tbody>
                            <tr
                              :for={{label, value} <- ordered_voicing_rows(profile.voicing)}
                              class="border-b border-zinc-700/40 last:border-b-0"
                            >
                              <td class="px-2 py-1.5">{label}</td>
                              <td class="px-2 py-1.5 text-right">{format_weight(value)}</td>
                            </tr>
                          </tbody>
                        </table>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% end %>

        <%= if @show_step_inspect_dialog do %>
          <% step = find_optimization_step(@optimization_steps, @inspected_step_id) %>
          <div class="fixed inset-0 z-40 bg-black/70" phx-click="close_optimization_step_dialog">
          </div>

          <div class="fixed inset-0 z-50 flex items-start justify-center overflow-y-auto p-4">
            <div class="w-full max-w-7xl rounded-sm border border-emerald-500/60 bg-zinc-950/95 p-4 shadow-2xl">
              <div class="mb-3 flex items-center justify-between gap-3">
                <h2 class="font-mono text-sm uppercase tracking-wide text-emerald-100">
                  {if step, do: "Optimization Step #{step.step_number}", else: "Optimization Step"}
                </h2>

                <button
                  type="button"
                  phx-click="close_optimization_step_dialog"
                  class="rounded-sm border border-zinc-600 bg-zinc-900/80 px-3 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                >
                  Close
                </button>
              </div>

              <%= if step do %>
                <div class="mb-3 grid grid-cols-2 gap-2 md:grid-cols-5">
                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1">
                    <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                      Aggregate
                    </p>
                    <p class="font-mono text-sm text-emerald-100">
                      {format_weight(step.aggregate_score)}
                    </p>
                  </div>
                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1">
                    <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                      Leaf Total
                    </p>
                    <p class="font-mono text-sm text-zinc-100">
                      {format_weight(step.leaf_total_score)}
                    </p>
                  </div>
                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1">
                    <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                      Inter Total
                    </p>
                    <p class="font-mono text-sm text-zinc-100">
                      {format_weight(step.inter_total_score)}
                    </p>
                  </div>
                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1">
                    <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                      Inner Total
                    </p>
                    <p class="font-mono text-sm text-zinc-100">
                      {format_weight(step.inner_total_score)}
                    </p>
                  </div>
                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1">
                    <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                      Worst Transition
                    </p>
                    <p class="font-mono text-sm text-zinc-100">
                      {format_weight(step.worst_transition_score)}
                    </p>
                  </div>
                </div>

                <div class="grid grid-cols-1 gap-3 xl:grid-cols-3">
                  <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
                    <table class="min-w-[24rem] w-full text-left font-mono text-xs text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="px-2 py-2 font-normal" colspan="6">
                            Pad Assignments / Leaf Scores
                          </th>
                        </tr>
                        <tr class="border-b border-zinc-700/70 text-zinc-500">
                          <th class="px-2 py-1 font-normal">Pad</th>
                          <th class="px-2 py-1 font-normal">Chord</th>
                          <th class="px-2 py-1 font-normal">Candidate</th>
                          <th class="px-2 py-1 font-normal">Cluster</th>
                          <th class="px-2 py-1 font-normal">Lock</th>
                          <th class="px-2 py-1 font-normal">Score</th>
                        </tr>
                      </thead>
                      <tbody>
                        <tr
                          :for={leaf <- step.leaf_scores}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5">{leaf.pad}</td>
                          <td class="px-2 py-1.5">{leaf.symbol}</td>
                          <td class="px-2 py-1.5">{leaf.candidate_label}</td>
                          <td class="px-2 py-1.5">{leaf.cluster_label}</td>
                          <td class="px-2 py-1.5">{leaf.lock_label}</td>
                          <td class="px-2 py-1.5">{format_weight(leaf.score)}</td>
                        </tr>
                      </tbody>
                    </table>
                  </div>

                  <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
                    <table class="min-w-[20rem] w-full text-left font-mono text-xs text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="px-2 py-2 font-normal" colspan="4">Cluster Transition Scores</th>
                        </tr>
                        <tr class="border-b border-zinc-700/70 text-zinc-500">
                          <th class="px-2 py-1 font-normal">Edge</th>
                          <th class="px-2 py-1 font-normal">Weight</th>
                          <th class="px-2 py-1 font-normal">Permutations</th>
                          <th class="px-2 py-1 font-normal">Score</th>
                        </tr>
                      </thead>
                      <tbody>
                        <tr :if={step.cluster_transition_scores == []}>
                          <td colspan="4" class="px-2 py-2 text-zinc-400">
                            No inter-cluster transitions.
                          </td>
                        </tr>
                        <tr
                          :for={transition <- step.cluster_transition_scores}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5">{transition.edge}</td>
                          <td class="px-2 py-1.5">{format_weight(transition.weight)}</td>
                          <td class="px-2 py-1.5">{transition.permutation_count}</td>
                          <td class="px-2 py-1.5">{format_weight(transition.score)}</td>
                        </tr>
                      </tbody>
                    </table>
                  </div>

                  <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
                    <table class="min-w-[20rem] w-full text-left font-mono text-xs text-zinc-200">
                      <thead>
                        <tr class="border-b border-zinc-700/70 text-zinc-400">
                          <th class="px-2 py-2 font-normal" colspan="4">
                            Inner-Cluster Transition Scores
                          </th>
                        </tr>
                        <tr class="border-b border-zinc-700/70 text-zinc-500">
                          <th class="px-2 py-1 font-normal">Edge</th>
                          <th class="px-2 py-1 font-normal">Weight</th>
                          <th class="px-2 py-1 font-normal">Permutations</th>
                          <th class="px-2 py-1 font-normal">Score</th>
                        </tr>
                      </thead>
                      <tbody>
                        <tr :if={step.inner_cluster_transition_scores == []}>
                          <td colspan="4" class="px-2 py-2 text-zinc-400">
                            No inner-cluster transitions.
                          </td>
                        </tr>
                        <tr
                          :for={transition <- step.inner_cluster_transition_scores}
                          class="border-b border-zinc-700/40 last:border-b-0"
                        >
                          <td class="px-2 py-1.5">{transition.edge}</td>
                          <td class="px-2 py-1.5">{format_weight(transition.weight)}</td>
                          <td class="px-2 py-1.5">{transition.permutation_count}</td>
                          <td class="px-2 py-1.5">{format_weight(transition.score)}</td>
                        </tr>
                      </tbody>
                    </table>
                  </div>
                </div>
              <% else %>
                <p class="font-mono text-xs text-zinc-300">Step data not found.</p>
              <% end %>
            </div>
          </div>
        <% end %>

        <div id="optimizer-pad-context-layer" phx-hook="OptimizerPadContextMenu" class="space-y-3">
          <h2 class="font-mono text-sm text-zinc-200">Active Chord Matrix Pads</h2>
          <div class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-2">
            <div
              :if={@matrix_record}
              class="inline-grid gap-1"
              style={"grid-template-columns: repeat(#{@matrix_record.chord_matrix.number_columns + 1}, minmax(0, 6rem));"}
            >
              <div class="aspect-square w-full rounded-sm border border-zinc-800/60 bg-zinc-950/30">
              </div>

              <%= for col <- Enum.to_list(0..(@matrix_record.chord_matrix.number_columns - 1)) do %>
                <div class="flex aspect-square items-center justify-center rounded-sm border border-zinc-700/70 bg-zinc-900/60 font-mono text-[10px] text-zinc-300">
                  C{col + 1}
                </div>
              <% end %>

              <%= for row <- Enum.to_list(0..(@matrix_record.chord_matrix.number_rows - 1)) do %>
                <div class="flex aspect-square items-center justify-center rounded-sm border border-zinc-700/70 bg-zinc-900/60 font-mono text-[10px] text-zinc-300">
                  R{row + 1}
                </div>

                <%= for col <- Enum.to_list(0..(@matrix_record.chord_matrix.number_columns - 1)) do %>
                  <% assignment = Map.get(@working_assignments, {row, col}) %>
                  <% assigned_spec = if assignment, do: assignment.chord_spec, else: nil %>
                  <% cluster = if assignment, do: assignment.cluster, else: nil %>
                  <% candidate_number =
                    pad_candidate_number(@pad_candidate_index_lookup, {row, col}, assigned_spec) %>
                  <% pad_locked = MapSet.member?(@locked_pads, {row, col}) %>
                  <button
                    type="button"
                    phx-click="select_pad"
                    phx-value-row={row}
                    phx-value-col={col}
                    data-pad-row={row}
                    data-pad-col={col}
                    class={[
                      "relative aspect-square w-full overflow-hidden rounded-sm border px-1.5 py-1 transition-colors duration-150",
                      @selected_pad == {row, col} &&
                        "border-cyan-300 bg-cyan-950/55 text-cyan-100 ring-2 ring-cyan-300/70",
                      pad_locked && "border-amber-400/90 ring-1 ring-amber-300/70",
                      @selected_pad != {row, col} && assigned_spec &&
                        "border-emerald-500/70 bg-emerald-950/25 text-emerald-100 hover:border-emerald-300",
                      @selected_pad != {row, col} && is_nil(assigned_spec) &&
                        "border-zinc-700/70 bg-zinc-900/40 text-zinc-400 hover:border-zinc-500"
                    ]}
                  >
                    <span
                      :if={pad_locked}
                      class="pointer-events-none absolute right-1 top-1 z-20 rounded-sm border border-amber-400/80 bg-amber-950/55 px-1.5 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-amber-100"
                    >
                      Lock
                    </span>
                    <span
                      :if={is_binary(cluster) and cluster != ""}
                      class="pointer-events-none absolute left-1 top-1 z-20 rounded-sm border border-violet-400/80 bg-violet-950/60 px-1.5 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-violet-100"
                    >
                      {"CL #{cluster}"}
                    </span>
                    <span
                      :if={is_integer(candidate_number)}
                      class="pointer-events-none absolute bottom-1 right-1 z-20 rounded-sm border border-cyan-400/80 bg-cyan-950/60 px-1.5 py-0.5 text-[10px] font-semibold uppercase tracking-wide text-cyan-100"
                    >
                      {"##{candidate_number}"}
                    </span>
                    <span
                      :if={assigned_spec}
                      class="flex h-full w-full items-center justify-center truncate text-center font-mono text-lg font-semibold leading-none"
                    >
                      {ChordSpec.symbol_label(assigned_spec)}
                    </span>
                    <span
                      :if={is_nil(assigned_spec)}
                      class="flex h-full w-full items-center justify-center font-mono text-xs"
                    >
                      {row},{col}
                    </span>
                  </button>
                <% end %>
              <% end %>
            </div>
          </div>

          <%= if @show_pad_context_menu do %>
            <div
              id="optimizer-pad-context-menu-overlay"
              class="fixed inset-0 z-40"
              phx-click="close_optimizer_pad_context_menu"
            >
            </div>

            <div
              id="optimizer-pad-context-menu"
              class="fixed z-50 min-w-[14rem] rounded-sm border border-zinc-600 bg-zinc-900/95 p-1.5 shadow-2xl"
              style={"left: #{@pad_context_menu_x}px; top: #{@pad_context_menu_y}px;"}
            >
              <p class="px-2 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                {pad_context_scope_label(@pad_context_menu_pad)}
              </p>

              <button
                id="optimizer-context-toggle-pad-lock"
                type="button"
                phx-click="toggle_pad_lock"
                class="mt-1 flex w-full items-center justify-between rounded-sm border border-amber-500/80 bg-amber-900/25 px-2 py-1.5 text-left font-mono text-[11px] text-amber-100 transition-colors duration-150 hover:border-amber-300"
              >
                <span>{pad_lock_toggle_label(@locked_pads, @pad_context_menu_pad)}</span>
                <span class="text-[10px] text-amber-300">Pad</span>
              </button>

              <p class="mt-2 px-2 py-1 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                Cluster
              </p>

              <div class="grid grid-cols-4 gap-1 px-1">
                <button
                  :for={cluster <- cluster_options()}
                  type="button"
                  phx-click="set_optimizer_pad_cluster"
                  phx-value-cluster={cluster}
                  class="rounded-sm border border-violet-500/80 bg-violet-900/25 px-2 py-1 text-[10px] font-mono text-violet-100 transition-colors duration-150 hover:border-violet-300"
                >
                  {cluster}
                </button>
              </div>

              <button
                id="optimizer-context-clear-pad-cluster"
                type="button"
                phx-click="clear_optimizer_pad_cluster"
                class="mt-1 flex w-full items-center justify-between rounded-sm border border-zinc-600/90 bg-zinc-900/70 px-2 py-1.5 text-left font-mono text-[11px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
              >
                <span>Clear Cluster</span>
                <span class="text-[10px] text-zinc-300">Pad</span>
              </button>
            </div>
          <% end %>

          <div class="ui-radius-table border border-zinc-700/60 bg-black/30 p-3">
            <div class="mb-2 flex items-center justify-between">
              <h3 class="font-mono text-sm text-zinc-200">Candidate Keyboard</h3>
              <p class="font-mono text-[11px] text-zinc-400">
                Selected pad: {selected_pad_label(@selected_pad)}
              </p>
            </div>

            <FullPianoKeyboard.keyboard
              id="optimizer-candidate-keyboard"
              keys={@keyboard_keys}
              bottom_labels={@keyboard_degree_labels}
            />
          </div>
        </div>

        <div class="space-y-3">
          <h2 class="font-mono text-sm text-zinc-200">Pad Candidates</h2>

          <div
            :if={@error_message}
            class="rounded-sm border border-rose-500/60 bg-rose-900/20 p-2 font-mono text-xs text-rose-100"
          >
            {@error_message}
          </div>

          <div
            :if={@candidate_specs == []}
            class="rounded-sm border border-zinc-700/70 bg-zinc-900/40 p-3 font-mono text-xs text-zinc-400"
          >
            No chord on this pad in the original matrix.
          </div>

          <div
            :if={@candidate_specs != []}
            class="ui-radius-table overflow-x-auto border border-zinc-700/60 bg-black/30"
          >
            <table class="min-w-[1500px] text-left font-mono text-xs text-zinc-200">
              <thead>
                <tr class="border-b border-zinc-700/70 text-zinc-400">
                  <th class="px-2 py-2 font-normal">#</th>
                  <th class="px-2 py-2 font-normal">Symbol</th>
                  <th class="px-2 py-2 font-normal">Root</th>
                  <th class="px-2 py-2 font-normal">Quality</th>
                  <th class="px-2 py-2 font-normal">Foreign Bass</th>
                  <th class="px-2 py-2 font-normal">Actions</th>
                  <th class="px-2 py-2 font-normal">Inv</th>
                  <th class="px-2 py-2 font-normal">Oct</th>
                  <th class="px-2 py-2 font-normal">Voicing</th>
                  <th class="px-2 py-2 font-normal">Mode</th>
                  <th class="px-2 py-2 font-normal">Doubling</th>
                  <th class="px-2 py-2 font-normal">Voice Count</th>
                  <th class="px-2 py-2 font-normal">Center</th>
                  <th class="px-2 py-2 font-normal">Range</th>
                  <th class="px-2 py-2 font-normal">MIDI Notes</th>
                  <th class="px-2 py-2 font-normal">Named Notes</th>
                </tr>
              </thead>
              <tbody>
                <tr
                  :for={{candidate, index} <- Enum.with_index(@candidate_specs)}
                  phx-click="select_candidate"
                  phx-value-index={index}
                  class={[
                    "border-b border-zinc-700/40 last:border-b-0 cursor-pointer",
                    @selected_candidate_index == index && "bg-cyan-900/25"
                  ]}
                >
                  <td class="px-2 py-2 text-zinc-400">{index + 1}</td>
                  <td class="px-2 py-2 text-zinc-100">{candidate.symbol}</td>
                  <td class="px-2 py-2">
                    {ChordSpec.root_label(candidate.chord_spec.harmonic_identity.root)}
                  </td>
                  <td class="px-2 py-2">{candidate.chord_spec.harmonic_identity.quality}</td>
                  <td class="px-2 py-2">
                    {foreign_bass_text(candidate.chord_spec.harmonic_identity.foreign_bass)}
                  </td>
                  <td class="px-2 py-2">
                    <div class="flex items-center gap-1">
                      <button
                        type="button"
                        phx-click="play_candidate"
                        phx-value-index={index}
                        phx-stop-propagation
                        class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                      >
                        Play 3s
                      </button>
                      <button
                        type="button"
                        phx-click="assign_candidate"
                        phx-value-index={index}
                        phx-stop-propagation
                        class="rounded-sm border border-emerald-500/80 bg-emerald-900/20 px-2 py-1 font-mono text-[10px] text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
                      >
                        Assign
                      </button>
                    </div>
                  </td>
                  <td class="px-2 py-2">{candidate.inversion}</td>
                  <td class="px-2 py-2">{candidate.octave}</td>
                  <td class="px-2 py-2">{candidate.voicing_type}</td>
                  <td class="px-2 py-2">{candidate.inversion_resolution_mode}</td>
                  <td class="px-2 py-2">{candidate.doubling}</td>
                  <td class="px-2 py-2">{voice_count_text(candidate.voice_count)}</td>
                  <td class="px-2 py-2">{candidate.chord_spec.voicing.center_note}</td>
                  <td class="px-2 py-2">
                    {range_text(
                      candidate.chord_spec.voicing.range_min,
                      candidate.chord_spec.voicing.range_max
                    )}
                  </td>
                  <td class="px-2 py-2">{Enum.join(candidate.final_notes, ", ")}</td>
                  <td class="px-2 py-2">{join_named_notes(candidate.final_notes)}</td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </section>
    </Layouts.app>
    """
  end

  defp load_optimizer_page(group_id, matrix_id) do
    with {:ok, group} <- ChordMatrixFolders.fetch_group(group_id),
         {:ok, matrix_record} <- ChordMatrices.fetch_chord_matrix(matrix_id),
         true <- matrix_in_group?(group, matrix_id) do
      assignments = original_assignment_specs(matrix_record.chord_matrix)
      candidate_lookup = build_pad_candidate_index_lookup(assignments, default_profile_id())

      cluster_transitions =
        case matrix_record.chord_matrix.cluster_transitions do
          [] -> default_cluster_transitions(assignments)
          transitions when is_list(transitions) -> transitions
          _ -> default_cluster_transitions(assignments)
        end

      inner_cluster_transitions =
        case matrix_record.chord_matrix.inner_cluster_transitions do
          [] -> default_inner_cluster_transitions(assignments)
          transitions when is_list(transitions) -> transitions
          _ -> default_inner_cluster_transitions(assignments)
        end

      {:ok,
       %{
         group: group,
         group_id: group_id,
         matrix_id: matrix_id,
         matrix_record: matrix_record,
         original_assignments: assignments,
         pad_candidate_index_lookup: candidate_lookup,
         working_assignments: assignments,
         selected_pad: {0, 0},
         cluster_transitions: cluster_transitions,
         transition_from_cluster: "A",
         transition_to_cluster: "B",
         transition_weight: "1.0",
         inner_cluster_transitions: inner_cluster_transitions,
         inner_transition_cluster: "A",
         inner_transition_weight: "1.0",
         selected_profile_id: default_profile_id(),
         show_profile_tables_dialog: false,
         optimization_steps: [],
         optimization_step_counter: 0,
         optimization_running: false,
         optimization_max_steps: 64,
         optimization_runtime: nil,
         show_step_inspect_dialog: false,
         inspected_step_id: nil,
         candidate_specs: [],
         selected_candidate_index: nil,
         selected_result: nil,
         keyboard_keys: FullPianoKeyboard.key_maps(),
         keyboard_degree_labels: %{},
         error_message: nil
       }}
    else
      false -> {:error, :matrix_not_in_group}
      {:error, :not_found} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
      _ -> {:error, :not_found}
    end
  end

  defp matrix_in_group?(group, matrix_id) when is_map(group) and is_binary(matrix_id) do
    group
    |> Map.get(:sets, [])
    |> Enum.any?(fn set -> matrix_id in Map.get(set, :matrix_ids, []) end)
  end

  defp matrix_in_group?(_group, _matrix_id), do: false

  defp original_assignment_specs(%ChordMatrix{} = chord_matrix) do
    chord_matrix.assignments
    |> Enum.reduce(%{}, fn {{row, col}, %ChordMatrix.Pad{} = assignment}, acc ->
      Map.put(acc, {row, col}, assignment)
    end)
  end

  defp load_candidates_for_selected_pad(socket) do
    case socket.assigns.selected_pad do
      {row, col} ->
        case Map.get(socket.assigns.original_assignments, {row, col}) do
          %ChordMatrix.Pad{chord_spec: %ChordSpec{} = original_spec} ->
            candidates = build_candidates(original_spec, socket.assigns.selected_profile_id)

            assigned_spec =
              case Map.get(socket.assigns.working_assignments, {row, col}) do
                %ChordMatrix.Pad{chord_spec: %ChordSpec{} = chord_spec} -> chord_spec
                _ -> nil
              end

            selected_index = candidate_index_for_spec(candidates, assigned_spec)

            socket
            |> assign(:candidate_specs, candidates)
            |> assign(:selected_candidate_index, selected_index)
            |> assign(:error_message, nil)
            |> assign_selected_candidate_result()

          _ ->
            socket
            |> assign(:candidate_specs, [])
            |> assign(:selected_candidate_index, nil)
            |> assign(:selected_result, nil)
            |> assign(:keyboard_keys, FullPianoKeyboard.key_maps())
            |> assign(:keyboard_degree_labels, %{})
            |> assign(:error_message, nil)
        end

      _ ->
        socket
    end
  end

  defp candidate_index_for_spec(candidates, %ChordSpec{} = chord_spec) when is_list(candidates) do
    case Enum.find_index(candidates, &(&1.chord_spec == chord_spec)) do
      nil -> 0
      index -> index
    end
  end

  defp candidate_index_for_spec(_candidates, _chord_spec), do: 0

  defp build_candidates(%ChordSpec{} = original_spec, profile_id) do
    generator_opts = candidate_generator_opts_for_profile(original_spec, profile_id)
    original_candidate = candidate_from_spec(original_spec)

    generated =
      CandidateGenerator.generate(original_spec, generator_opts)
      |> Enum.reject(&(&1.chord_spec == original_spec))
      |> sort_candidates_for_profile(profile_id)

    [original_candidate | generated]
  end

  defp build_pad_candidate_index_lookup(assignments, profile_id) when is_map(assignments) do
    assignments
    |> Enum.reduce(%{}, fn {pad, assignment}, acc ->
      lookup =
        case Map.get(assignment, :chord_spec) do
          %ChordSpec{} = spec ->
            spec
            |> build_candidates(profile_id)
            |> Enum.with_index(1)
            |> Enum.reduce(%{}, fn {candidate, index}, candidate_acc ->
              Map.put(candidate_acc, candidate.chord_spec, index)
            end)

          _ ->
            %{}
        end

      Map.put(acc, pad, lookup)
    end)
  end

  defp build_pad_candidate_index_lookup(_assignments, _profile_id), do: %{}

  defp candidate_generator_opts_for_profile(%ChordSpec{} = original_spec, "very_open_voicings") do
    min_voice_count =
      ChordSpec.min_voice_count_for_quality(original_spec.harmonic_identity.quality)

    [
      max_candidates: 220,
      voicing_types: [:open],
      inversion_values:
        Enum.to_list((original_spec.inversion - 4)..(original_spec.inversion + 4)),
      octave_values: Enum.to_list((original_spec.octave - 1)..(original_spec.octave + 4)),
      inversion_resolution_modes: [:per_step_centered, :anchor_then_wander],
      doubling_modes: [:top, :fifth, :third, :guide_tones, :auto],
      voice_counts: [nil, min_voice_count + 1, min_voice_count + 2, min_voice_count + 3]
    ]
  end

  defp candidate_generator_opts_for_profile(_original_spec, _profile_id), do: [max_candidates: 96]

  defp sort_candidates_for_profile(candidates, "very_open_voicings") when is_list(candidates) do
    Enum.sort_by(candidates, fn candidate ->
      notes = Map.get(candidate, :final_notes, [])
      span = candidate_note_span(notes)
      center = candidate_note_center(notes)
      low = candidate_low_note(notes)
      low_penalty = if low < 38, do: 1, else: 0
      {-span, low_penalty, abs(center - 63.0), candidate.inversion, candidate.octave}
    end)
  end

  defp sort_candidates_for_profile(candidates, _profile_id) when is_list(candidates),
    do: candidates

  defp candidate_note_span(notes) when is_list(notes) and length(notes) >= 2,
    do: Enum.max(notes) - Enum.min(notes)

  defp candidate_note_span(_notes), do: 0

  defp candidate_note_center([]), do: 60.0

  defp candidate_note_center(notes) when is_list(notes),
    do: Enum.sum(notes) / max(length(notes), 1)

  defp candidate_low_note([]), do: 60
  defp candidate_low_note(notes) when is_list(notes), do: Enum.min(notes)

  defp pad_candidate_number(_lookup, _pad, nil), do: nil

  defp pad_candidate_number(lookup, pad, %ChordSpec{} = assigned_spec) when is_map(lookup) do
    lookup
    |> Map.get(pad, %{})
    |> Map.get(assigned_spec)
  end

  defp pad_candidate_number(_lookup, _pad, _assigned_spec), do: nil

  defp candidate_from_spec(%ChordSpec{} = spec) do
    final_notes = Resolver.resolve(spec)

    %{
      chord_spec: spec,
      final_notes: final_notes,
      symbol: ChordSpec.symbol_label(spec),
      inversion: spec.inversion,
      octave: spec.octave,
      voicing_type: spec.voicing.type,
      inversion_resolution_mode: spec.voicing.inversion_resolution_mode,
      voice_count: spec.voicing.voice_count,
      doubling: spec.voicing.doubling
    }
  end

  defp assign_selected_candidate_result(socket) do
    candidate =
      case socket.assigns.selected_candidate_index do
        index when is_integer(index) and index >= 0 ->
          Enum.at(socket.assigns.candidate_specs, index)

        _ ->
          nil
      end

    case candidate do
      %{chord_spec: %ChordSpec{} = spec} ->
        result = Resolver.resolve_steps(spec)

        keyboard_keys =
          FullPianoKeyboard.key_maps(
            active_notes: Map.get(result, :final_notes, []),
            foreign_bass_note: Map.get(result, :foreign_bass_note),
            resolved_notes: Map.get(result, :resolved_chord_tones, []),
            inverted_notes: Map.get(result, :inverted_chord_tones, []),
            voiced_notes: Map.get(result, :voiced_chord_tones, []),
            center_note: spec.voicing.center_note,
            range_min: spec.voicing.range_min,
            range_max: spec.voicing.range_max
          )

        socket
        |> assign(:selected_result, result)
        |> assign(:keyboard_keys, keyboard_keys)
        |> assign(:keyboard_degree_labels, keyboard_degree_labels(result))

      _ ->
        socket
        |> assign(:selected_result, nil)
        |> assign(:keyboard_keys, FullPianoKeyboard.key_maps())
        |> assign(:keyboard_degree_labels, %{})
    end
  end

  defp persist_working_assignments(matrix_id, working_assignments) do
    with {:ok, matrix_record} <- ChordMatrices.fetch_chord_matrix(matrix_id) do
      existing_keys = Map.keys(matrix_record.chord_matrix.assignments)
      working_keys = Map.keys(working_assignments)
      keys_to_clear = existing_keys -- working_keys

      with :ok <- clear_assignment_keys(matrix_id, keys_to_clear),
           :ok <- upsert_working_assignments(matrix_id, working_assignments) do
        :ok
      end
    end
  end

  defp clear_assignment_keys(matrix_id, keys_to_clear) do
    Enum.reduce_while(keys_to_clear, :ok, fn {row, col}, _acc ->
      case ChordMatrices.clear_pad_assignment(matrix_id, row, col) do
        {:ok, _record} -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp upsert_working_assignments(matrix_id, working_assignments) do
    Enum.reduce_while(working_assignments, :ok, fn {{row, col}, assignment}, _acc ->
      chord_spec = assignment.chord_spec
      cluster = assignment.cluster

      case ChordMatrices.assign_chord_to_pad(matrix_id, row, col, chord_spec, %{
             source: :optimizer
           }) do
        {:ok, _record} ->
          case ChordMatrices.update_pad_cluster(matrix_id, row, col, cluster) do
            {:ok, _record} -> {:cont, :ok}
            {:error, reason} -> {:halt, {:error, reason}}
          end

        {:error, reason} ->
          {:halt, {:error, reason}}
      end
    end)
  end

  defp persist_cluster_transitions(matrix_id, transitions) do
    case ChordMatrices.update_cluster_transitions(matrix_id, transitions) do
      {:ok, _record} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp persist_inner_cluster_transitions(matrix_id, transitions) do
    case ChordMatrices.update_inner_cluster_transitions(matrix_id, transitions) do
      {:ok, _record} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp target_set_id_for_matrix(group, matrix_id) when is_map(group) and is_binary(matrix_id) do
    case Enum.find(Map.get(group, :sets, []), fn set ->
           matrix_id in Map.get(set, :matrix_ids, [])
         end) do
      %{} = set -> {:ok, set.id}
      nil -> {:error, :matrix_not_in_group_set}
    end
  end

  defp target_set_id_for_matrix(_group, _matrix_id), do: {:error, :matrix_not_in_group_set}

  defp add_matrix_to_group_set(group_id, set_id, matrix_id)
       when is_binary(group_id) and is_binary(set_id) and is_binary(matrix_id) do
    with {:ok, group_before} <- ChordMatrixFolders.fetch_group(group_id),
         {:ok, _group_switched} <- ChordMatrixFolders.set_group_active_set(group_id, set_id) do
      original_active_set_id = Map.get(group_before, :active_set_id)

      add_result = ChordMatrixFolders.add_matrix_to_group(group_id, matrix_id)

      if is_binary(original_active_set_id) and original_active_set_id != "" and
           original_active_set_id != set_id do
        _ = ChordMatrixFolders.set_group_active_set(group_id, original_active_set_id)
      end

      add_result
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp add_matrix_to_group_set(_group_id, _set_id, _matrix_id), do: {:error, :invalid_params}

  defp optimized_matrix_name(profile_id) do
    "#{profile_label(profile_id)} #{short_timestamp()}"
  end

  defp short_timestamp do
    DateTime.utc_now()
    |> Calendar.strftime("%Y%m%d-%H%M")
  end

  defp initialize_optimization_runtime(socket) do
    pad_order =
      optimization_pad_order(socket.assigns.working_assignments, socket.assigns.locked_pads)

    %{
      initialized: false,
      pad_order: pad_order,
      pad_index: 0,
      no_improvement_steps: 0,
      converged: pad_order == []
    }
  end

  defp optimization_pad_order(working_assignments, locked_pads)
       when is_map(working_assignments) and is_struct(locked_pads, MapSet) do
    working_assignments
    |> Enum.filter(fn {{row, col} = pad, assignment} ->
      is_integer(row) and is_integer(col) and
        not MapSet.member?(locked_pads, pad) and
        match?(%ChordSpec{}, Map.get(assignment, :chord_spec))
    end)
    |> Enum.map(fn {pad, _assignment} -> pad end)
    |> Enum.sort()
  end

  defp optimization_pad_order(_working_assignments, _locked_pads), do: []

  defp coordinate_descent_tick(socket, runtime) do
    assignments = socket.assigns.working_assignments

    if not runtime.initialized do
      {assignments, %{runtime | initialized: true, converged: runtime.pad_order == []}}
    else
      coordinate_descent_step(socket, assignments, runtime)
    end
  end

  defp coordinate_descent_step(socket, assignments, runtime) do
    pad_order = runtime.pad_order

    if pad_order == [] do
      {assignments, %{runtime | converged: true}}
    else
      pad = Enum.at(pad_order, runtime.pad_index) || List.first(pad_order)
      current_score = objective_score_for_assignments(socket, assignments)
      candidates = candidate_specs_for_pad(socket, pad, assignments)

      {best_spec, best_score} =
        Enum.reduce(
          candidates,
          {current_chord_spec(assignments, pad), current_score},
          fn candidate_spec, {best_spec_acc, best_score_acc} ->
            candidate_assignments = update_assignment_chord(assignments, pad, candidate_spec)
            candidate_score = objective_score_for_assignments(socket, candidate_assignments)

            if candidate_score < best_score_acc do
              {candidate_spec, candidate_score}
            else
              {best_spec_acc, best_score_acc}
            end
          end
        )

      current_spec = current_chord_spec(assignments, pad)
      improved = best_score + 1.0e-9 < current_score and best_spec != current_spec

      updated_assignments =
        if improved do
          update_assignment_chord(assignments, pad, best_spec)
        else
          assignments
        end

      next_pad_index = rem(runtime.pad_index + 1, max(length(pad_order), 1))

      no_improvement_steps =
        if improved do
          0
        else
          runtime.no_improvement_steps + 1
        end

      converged = no_improvement_steps >= length(pad_order)

      {updated_assignments,
       %{
         runtime
         | pad_index: next_pad_index,
           no_improvement_steps: no_improvement_steps,
           converged: converged
       }}
    end
  end

  defp objective_score_for_assignments(socket, assignments) do
    materialize_optimization_step(
      0,
      assignments,
      socket.assigns.locked_pads,
      socket.assigns.cluster_transitions,
      socket.assigns.inner_cluster_transitions,
      socket.assigns.pad_candidate_index_lookup,
      socket.assigns.selected_profile_id
    )
    |> Map.get(:aggregate_score, 0.0)
  end

  defp candidate_specs_for_pad(socket, pad, assignments) do
    if MapSet.member?(socket.assigns.locked_pads, pad) do
      case current_chord_spec(assignments, pad) do
        %ChordSpec{} = chord_spec -> [chord_spec]
        _ -> []
      end
    else
      case Map.get(socket.assigns.original_assignments, pad) do
        %ChordMatrix.Pad{chord_spec: %ChordSpec{} = original_spec} ->
          original_spec
          |> build_candidates(socket.assigns.selected_profile_id)
          |> Enum.map(& &1.chord_spec)

        _ ->
          []
      end
    end
  end

  defp current_chord_spec(assignments, pad) when is_map(assignments) do
    case Map.get(assignments, pad) do
      %ChordMatrix.Pad{chord_spec: %ChordSpec{} = chord_spec} -> chord_spec
      _ -> nil
    end
  end

  defp current_chord_spec(_assignments, _pad), do: nil

  defp update_assignment_chord(assignments, pad, %ChordSpec{} = chord_spec)
       when is_map(assignments) do
    case Map.get(assignments, pad) do
      %ChordMatrix.Pad{} = assignment ->
        Map.put(assignments, pad, %ChordMatrix.Pad{assignment | chord_spec: chord_spec})

      _ ->
        assignments
    end
  end

  defp update_assignment_chord(assignments, _pad, _chord_spec), do: assignments

  defp materialize_optimization_step(
         step_number,
         working_assignments,
         locked_pads,
         cluster_transitions,
         inner_cluster_transitions,
         candidate_lookup,
         profile_id
       ) do
    profile = selected_profile_or_default(profile_id)
    objective_weights = Map.get(profile, :objective, %{})
    transition_weights = Map.get(profile, :transition, %{})
    voicing_weights = Map.get(profile, :voicing, %{})
    note_cache = build_note_cache(working_assignments)
    pads_index = pads_by_cluster(working_assignments)

    leaf_scores =
      materialize_leaf_scores(
        working_assignments,
        locked_pads,
        candidate_lookup,
        note_cache,
        voicing_weights
      )

    cluster_transition_scores =
      materialize_inter_cluster_transition_scores(
        cluster_transitions,
        pads_index,
        note_cache,
        transition_weights
      )

    inner_cluster_transition_scores =
      materialize_inner_cluster_transition_scores(
        inner_cluster_transitions,
        pads_index,
        note_cache,
        transition_weights
      )

    leaf_total_score = sum_transition_scores(leaf_scores, :score)
    inter_total_score = sum_transition_scores(cluster_transition_scores, :score)
    inner_total_score = sum_transition_scores(inner_cluster_transition_scores, :score)

    worst_transition_score =
      [cluster_transition_scores, inner_cluster_transition_scores]
      |> List.flatten()
      |> Enum.map(&Map.get(&1, :score, 0.0))
      |> Enum.max(fn -> 0.0 end)

    diversity_score = diversity_penalty(leaf_scores)

    aggregate_score =
      Map.get(objective_weights, :individual_voicing_weight, 1.0) * leaf_total_score +
        Map.get(objective_weights, :inter_cluster_weight, 1.0) * inter_total_score +
        Map.get(objective_weights, :intra_cluster_weight, 1.0) * inner_total_score +
        Map.get(objective_weights, :worst_case_transition_weight, 0.0) * worst_transition_score +
        Map.get(objective_weights, :diversity_weight, 0.0) * diversity_score

    %{
      id: "step-#{System.unique_integer([:positive, :monotonic])}",
      step_number: step_number,
      profile_id: profile_id,
      aggregate_score: aggregate_score,
      leaf_total_score: leaf_total_score,
      inter_total_score: inter_total_score,
      inner_total_score: inner_total_score,
      worst_transition_score: worst_transition_score,
      diversity_score: diversity_score,
      leaf_scores: leaf_scores,
      cluster_transition_scores: cluster_transition_scores,
      inner_cluster_transition_scores: inner_cluster_transition_scores,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp selected_profile_or_default(profile_id) do
    case fetch_profile(profile_id) do
      {:ok, profile} -> profile
      {:error, _reason} -> optimization_profiles() |> List.first()
    end
  end

  defp build_note_cache(working_assignments) when is_map(working_assignments) do
    working_assignments
    |> Enum.reduce(%{}, fn {{row, col} = pad, assignment}, acc ->
      notes =
        case Map.get(assignment, :chord_spec) do
          %ChordSpec{} = chord_spec ->
            chord_spec
            |> Resolver.resolve()
            |> Enum.filter(&is_integer/1)
            |> Enum.sort()

          _ ->
            []
        end

      Map.put(acc, pad, %{row: row, col: col, notes: notes})
    end)
  end

  defp build_note_cache(_working_assignments), do: %{}

  defp materialize_leaf_scores(
         working_assignments,
         locked_pads,
         candidate_lookup,
         note_cache,
         voicing_weights
       )
       when is_map(working_assignments) do
    working_assignments
    |> Enum.map(fn {{row, col} = pad, assignment} ->
      chord_spec = Map.get(assignment, :chord_spec)
      cluster = Map.get(assignment, :cluster)

      symbol =
        if match?(%ChordSpec{}, chord_spec), do: ChordSpec.symbol_label(chord_spec), else: "-"

      notes = note_cache |> Map.get(pad, %{notes: []}) |> Map.get(:notes, [])
      score = individual_voicing_cost(notes, voicing_weights)
      candidate_number = pad_candidate_number(candidate_lookup, pad, chord_spec)

      %{
        coord: pad,
        pad: "R#{row + 1}C#{col + 1}",
        symbol: symbol,
        candidate_number: candidate_number,
        candidate_label: if(is_integer(candidate_number), do: "##{candidate_number}", else: "-"),
        cluster: cluster,
        cluster_label: if(is_binary(cluster) and cluster != "", do: cluster, else: "-"),
        locked: MapSet.member?(locked_pads, pad),
        lock_label: if(MapSet.member?(locked_pads, pad), do: "yes", else: "no"),
        note_signature: Enum.join(notes, ","),
        score: score
      }
    end)
    |> Enum.sort_by(& &1.coord)
  end

  defp materialize_inter_cluster_transition_scores(
         cluster_transitions,
         pads_index,
         note_cache,
         transition_weights
       )
       when is_list(cluster_transitions) do
    Enum.map(cluster_transitions, fn transition ->
      from = Map.get(transition, :from)
      to = Map.get(transition, :to)
      weight = Map.get(transition, :weight, 1.0)
      from_pads = Map.get(pads_index, from, [])
      to_pads = Map.get(pads_index, to, [])

      pair_costs =
        for from_pad <- from_pads,
            to_pad <- to_pads,
            include_permutation?(%{from: from, to: to}, from_pad.coord, to_pad.coord) do
          transition_pair_cost(
            notes_for_pad(note_cache, from_pad.coord),
            notes_for_pad(note_cache, to_pad.coord),
            transition_weights
          )
        end

      average_cost = average(pair_costs)

      %{
        edge: "#{from} -> #{to}",
        from: from,
        to: to,
        weight: weight,
        permutation_count: length(pair_costs),
        raw_average_cost: average_cost,
        score: average_cost * weight
      }
    end)
  end

  defp materialize_inter_cluster_transition_scores(
         _cluster_transitions,
         _pads_index,
         _note_cache,
         _transition_weights
       ),
       do: []

  defp materialize_inner_cluster_transition_scores(
         inner_cluster_transitions,
         pads_index,
         note_cache,
         transition_weights
       )
       when is_list(inner_cluster_transitions) do
    Enum.map(inner_cluster_transitions, fn transition ->
      cluster = Map.get(transition, :cluster)
      weight = Map.get(transition, :weight, 1.0)
      pads = Map.get(pads_index, cluster, [])

      pair_costs =
        for from_pad <- pads,
            to_pad <- pads,
            include_permutation?(%{from: cluster, to: cluster}, from_pad.coord, to_pad.coord) do
          transition_pair_cost(
            notes_for_pad(note_cache, from_pad.coord),
            notes_for_pad(note_cache, to_pad.coord),
            transition_weights
          )
        end

      average_cost = average(pair_costs)

      %{
        edge: "#{cluster} -> #{cluster}",
        cluster: cluster,
        weight: weight,
        permutation_count: length(pair_costs),
        raw_average_cost: average_cost,
        score: average_cost * weight
      }
    end)
  end

  defp materialize_inner_cluster_transition_scores(
         _inner_cluster_transitions,
         _pads_index,
         _note_cache,
         _transition_weights
       ),
       do: []

  defp notes_for_pad(note_cache, pad) when is_map(note_cache) do
    note_cache
    |> Map.get(pad, %{notes: []})
    |> Map.get(:notes, [])
  end

  defp notes_for_pad(_note_cache, _pad), do: []

  defp transition_pair_cost(notes_a, notes_b, transition_weights)
       when is_list(notes_a) and is_list(notes_b) and is_map(transition_weights) do
    movement_cost = voice_movement_distance(notes_a, notes_b)
    common_tone_loss = common_tone_loss(notes_a, notes_b)
    soprano_cost = abs(top_note(notes_a) - top_note(notes_b))
    bass_cost = abs(bottom_note(notes_a) - bottom_note(notes_b))
    spacing_cost = abs(note_span(notes_a) - note_span(notes_b))
    register_cost = abs(note_center(notes_a) - note_center(notes_b))
    voice_count_cost = abs(length(notes_a) - length(notes_b))
    harmonic_resolution_cost = 0.0

    Map.get(transition_weights, :voice_movement, 0.0) * movement_cost / 12.0 +
      Map.get(transition_weights, :common_tone_loss, 0.0) * common_tone_loss +
      Map.get(transition_weights, :soprano_movement, 0.0) * soprano_cost / 12.0 +
      Map.get(transition_weights, :bass_movement, 0.0) * bass_cost / 12.0 +
      Map.get(transition_weights, :spacing_change, 0.0) * spacing_cost / 12.0 +
      Map.get(transition_weights, :register_change, 0.0) * register_cost / 12.0 +
      Map.get(transition_weights, :voice_count_change, 0.0) * voice_count_cost +
      Map.get(transition_weights, :harmonic_resolution, 0.0) * harmonic_resolution_cost
  end

  defp transition_pair_cost(_notes_a, _notes_b, _transition_weights), do: 0.0

  defp individual_voicing_cost(notes, voicing_weights)
       when is_list(notes) and is_map(voicing_weights) do
    register_penalty = abs(note_center(notes) - 60.0) / 12.0
    spacing_penalty = spacing_penalty(notes, voicing_weights)
    muddiness_penalty = muddiness_penalty(notes)
    density_penalty = density_penalty(notes)
    style_deviation_penalty = 0.0
    open_span_target = Map.get(voicing_weights, :open_span_target, 12.0)
    openness_bonus_weight = Map.get(voicing_weights, :openness_bonus, 0.0)
    openness_bonus = max(0.0, note_span(notes) - open_span_target) / 12.0

    Map.get(voicing_weights, :register, 0.0) * register_penalty +
      Map.get(voicing_weights, :spacing, 0.0) * spacing_penalty +
      Map.get(voicing_weights, :muddiness, 0.0) * muddiness_penalty +
      Map.get(voicing_weights, :density, 0.0) * density_penalty +
      Map.get(voicing_weights, :style_deviation, 0.0) * style_deviation_penalty -
      openness_bonus_weight * openness_bonus
  end

  defp individual_voicing_cost(_notes, _voicing_weights), do: 0.0

  defp spacing_penalty(notes, voicing_weights) when is_list(notes) and is_map(voicing_weights) do
    max_adjacent_interval = Map.get(voicing_weights, :max_adjacent_interval_before_penalty, 12.0)
    spacing_penalty_with_threshold(notes, max_adjacent_interval)
  end

  defp spacing_penalty(notes, _voicing_weights), do: spacing_penalty_with_threshold(notes, 12.0)

  defp spacing_penalty_with_threshold(notes, max_adjacent_interval)
       when is_list(notes) and length(notes) >= 2 and is_number(max_adjacent_interval) do
    notes
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.reduce(0.0, fn [left, right], acc ->
      interval = right - left
      close_penalty = if interval < 3, do: (3 - interval) / 3.0, else: 0.0

      wide_penalty =
        if interval > max_adjacent_interval,
          do: (interval - max_adjacent_interval) / max(max_adjacent_interval, 1.0),
          else: 0.0

      acc + close_penalty + wide_penalty
    end)
  end

  defp spacing_penalty_with_threshold(_notes, _max_adjacent_interval), do: 0.0

  defp muddiness_penalty([]), do: 0.0

  defp muddiness_penalty(notes) when is_list(notes) do
    low = bottom_note(notes)
    if low < 48, do: (48 - low) / 12.0, else: 0.0
  end

  defp density_penalty(notes) when is_list(notes) and length(notes) >= 2 do
    span = note_span(notes)
    max(0.0, (length(notes) * 3.0 - span) / 12.0)
  end

  defp density_penalty(_notes), do: 0.0

  defp diversity_penalty(leaf_scores) when is_list(leaf_scores) do
    leaf_scores
    |> Enum.group_by(& &1.cluster_label)
    |> Enum.reduce(0.0, fn {_cluster, leaves}, acc ->
      duplicates =
        leaves
        |> Enum.group_by(& &1.note_signature)
        |> Enum.reduce(0, fn {_signature, entries}, dup_acc ->
          dup_acc + max(0, length(entries) - 1)
        end)

      acc + duplicates
    end)
  end

  defp diversity_penalty(_leaf_scores), do: 0.0

  defp voice_movement_distance(notes_a, notes_b) when is_list(notes_a) and is_list(notes_b) do
    sorted_a = Enum.sort(notes_a)
    sorted_b = Enum.sort(notes_b)
    pair_count = min(length(sorted_a), length(sorted_b))

    paired_distance =
      if pair_count > 0 do
        0..(pair_count - 1)
        |> Enum.reduce(0.0, fn idx, acc ->
          acc + abs(Enum.at(sorted_a, idx) - Enum.at(sorted_b, idx))
        end)
      else
        0.0
      end

    paired_distance + abs(length(sorted_a) - length(sorted_b)) * 7.0
  end

  defp voice_movement_distance(_notes_a, _notes_b), do: 0.0

  defp common_tone_loss(notes_a, notes_b) when is_list(notes_a) and is_list(notes_b) do
    set_a = MapSet.new(notes_a)
    set_b = MapSet.new(notes_b)
    intersection = MapSet.size(MapSet.intersection(set_a, set_b))
    max(0, max(MapSet.size(set_a), MapSet.size(set_b)) - intersection)
  end

  defp common_tone_loss(_notes_a, _notes_b), do: 0

  defp top_note([]), do: 0
  defp top_note(notes) when is_list(notes), do: Enum.max(notes)

  defp bottom_note([]), do: 0
  defp bottom_note(notes) when is_list(notes), do: Enum.min(notes)

  defp note_span(notes) when is_list(notes) and length(notes) >= 2,
    do: top_note(notes) - bottom_note(notes)

  defp note_span(_notes), do: 0

  defp note_center([]), do: 60.0

  defp note_center(notes) when is_list(notes) do
    Enum.sum(notes) / max(length(notes), 1)
  end

  defp sum_transition_scores(items, score_key) when is_list(items) and is_atom(score_key) do
    Enum.reduce(items, 0.0, fn item, acc ->
      acc + Map.get(item, score_key, 0.0)
    end)
  end

  defp sum_transition_scores(_items, _score_key), do: 0.0

  defp average([]), do: 0.0

  defp average(values) when is_list(values) do
    Enum.sum(values) / max(length(values), 1)
  end

  defp find_optimization_step(steps, step_id) when is_list(steps) and is_binary(step_id) do
    Enum.find(steps, fn step -> Map.get(step, :id) == step_id end)
  end

  defp find_optimization_step(_steps, _step_id), do: nil

  defp latest_optimization_step([%{} = step | _rest]), do: step
  defp latest_optimization_step(_steps), do: nil

  defp objective_breakdown_rows(%{} = step) do
    objective_weights =
      step.profile_id
      |> selected_profile_or_default()
      |> Map.get(:objective, %{})

    rows = [
      %{
        term: "Individual Voicing",
        raw: Map.get(step, :leaf_total_score, 0.0),
        weight: Map.get(objective_weights, :individual_voicing_weight, 1.0)
      },
      %{
        term: "Inter-Cluster Edges",
        raw: Map.get(step, :inter_total_score, 0.0),
        weight: Map.get(objective_weights, :inter_cluster_weight, 1.0)
      },
      %{
        term: "Intra-Cluster Edges",
        raw: Map.get(step, :inner_total_score, 0.0),
        weight: Map.get(objective_weights, :intra_cluster_weight, 1.0)
      },
      %{
        term: "Worst Transition",
        raw: Map.get(step, :worst_transition_score, 0.0),
        weight: Map.get(objective_weights, :worst_case_transition_weight, 0.0)
      },
      %{
        term: "Diversity",
        raw: Map.get(step, :diversity_score, 0.0),
        weight: Map.get(objective_weights, :diversity_weight, 0.0)
      }
    ]

    weighted_rows =
      Enum.map(rows, fn row ->
        weighted = row.raw * row.weight
        Map.put(row, :weighted, weighted)
      end)

    total_abs_weighted =
      weighted_rows
      |> Enum.reduce(0.0, fn row, acc ->
        acc + abs(row.weighted)
      end)

    Enum.map(weighted_rows, fn row ->
      share = if total_abs_weighted > 0.0, do: abs(row.weighted) / total_abs_weighted, else: 0.0
      Map.put(row, :share, share)
    end)
  end

  defp objective_breakdown_rows(_step), do: []

  defp format_percent(value) when is_number(value),
    do: :erlang.float_to_binary(value * 100.0, decimals: 1) <> "%"

  defp format_percent(_value), do: "0.0%"

  defp parse_candidate_index(index_value, candidates) when is_list(candidates) do
    case Integer.parse(to_string(index_value)) do
      {index, ""} when index >= 0 and index < length(candidates) -> {:ok, index}
      _ -> {:error, :invalid_index}
    end
  end

  defp parse_non_negative_integer(value) when is_integer(value) and value >= 0, do: {:ok, value}

  defp parse_non_negative_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed >= 0 -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  defp parse_non_negative_integer(_value), do: {:error, :invalid_integer}

  defp parse_positive_float(value) when is_float(value) and value > 0.0, do: {:ok, value}
  defp parse_positive_float(value) when is_integer(value) and value > 0, do: {:ok, value * 1.0}

  defp parse_positive_float(value) when is_binary(value) do
    case Float.parse(String.trim(value)) do
      {parsed, ""} when parsed > 0.0 -> {:ok, parsed}
      _ -> {:error, :invalid_float}
    end
  end

  defp parse_positive_float(_value), do: {:error, :invalid_float}

  defp parse_transition_index(index_value, transitions) when is_list(transitions) do
    case Integer.parse(to_string(index_value)) do
      {index, ""} when index >= 0 and index < length(transitions) -> {:ok, index}
      _ -> {:error, :invalid_index}
    end
  end

  defp within_matrix_bounds?(%{chord_matrix: chord_matrix}, row, col)
       when is_integer(row) and is_integer(col) do
    row >= 0 and col >= 0 and row < chord_matrix.number_rows and col < chord_matrix.number_columns
  end

  defp within_matrix_bounds?(_matrix_record, _row, _col), do: false

  defp selected_pad_label({row, col}) when is_integer(row) and is_integer(col),
    do: "R#{row + 1}, C#{col + 1}"

  defp selected_pad_label(_), do: "-"

  defp pad_context_scope_label({row, col}) when is_integer(row) and is_integer(col),
    do: "Pad R#{row + 1}, C#{col + 1}"

  defp pad_context_scope_label(_), do: "Pad"

  defp pad_lock_toggle_label(locked_pads, {row, col}) when is_struct(locked_pads, MapSet) do
    if MapSet.member?(locked_pads, {row, col}), do: "Unlock Pad", else: "Lock Pad"
  end

  defp pad_lock_toggle_label(_locked_pads, _pad), do: "Lock Pad"

  defp default_profile_id, do: "atmospheric_pad"

  defp optimization_profiles do
    [
      %{
        id: "atmospheric_pad",
        name: "Atmospheric Pad",
        objective: %{
          individual_voicing_weight: 1.0,
          intra_cluster_weight: 1.1,
          inter_cluster_weight: 1.3,
          worst_case_transition_weight: 0.6,
          diversity_weight: 0.5
        },
        transition: %{
          voice_movement: 8.0,
          common_tone_loss: 10.0,
          soprano_movement: 8.0,
          bass_movement: 5.0,
          voice_crossing: 2.0,
          spacing_change: 6.0,
          register_change: 8.0,
          voice_count_change: 3.0,
          harmonic_resolution: 4.0
        },
        voicing: %{
          register: 8.0,
          spacing: 7.0,
          muddiness: 9.0,
          density: 5.0,
          style_deviation: 6.0
        }
      },
      %{
        id: "rhodes_neo_soul",
        name: "Rhodes / Neo Soul",
        objective: %{
          individual_voicing_weight: 1.1,
          intra_cluster_weight: 1.2,
          inter_cluster_weight: 1.2,
          worst_case_transition_weight: 0.7,
          diversity_weight: 0.8
        },
        transition: %{
          voice_movement: 10.0,
          common_tone_loss: 9.0,
          soprano_movement: 9.0,
          bass_movement: 7.0,
          voice_crossing: 3.0,
          spacing_change: 7.0,
          register_change: 7.0,
          voice_count_change: 4.0,
          harmonic_resolution: 6.0
        },
        voicing: %{
          register: 7.0,
          spacing: 8.0,
          muddiness: 7.0,
          density: 6.0,
          style_deviation: 8.0
        }
      },
      %{
        id: "french_house",
        name: "French House",
        objective: %{
          individual_voicing_weight: 1.1,
          intra_cluster_weight: 1.4,
          inter_cluster_weight: 1.0,
          worst_case_transition_weight: 0.8,
          diversity_weight: 0.4
        },
        transition: %{
          voice_movement: 8.0,
          common_tone_loss: 7.0,
          soprano_movement: 6.0,
          bass_movement: 5.0,
          voice_crossing: 1.0,
          spacing_change: 8.0,
          register_change: 9.0,
          voice_count_change: 6.0,
          harmonic_resolution: 3.0
        },
        voicing: %{
          register: 9.0,
          spacing: 7.0,
          muddiness: 10.0,
          density: 9.0,
          style_deviation: 7.0
        }
      },
      %{
        id: "expressive_strings",
        name: "Expressive Strings",
        objective: %{
          individual_voicing_weight: 1.0,
          intra_cluster_weight: 1.2,
          inter_cluster_weight: 1.3,
          worst_case_transition_weight: 0.9,
          diversity_weight: 0.6
        },
        transition: %{
          voice_movement: 9.0,
          common_tone_loss: 9.0,
          soprano_movement: 10.0,
          bass_movement: 8.0,
          voice_crossing: 6.0,
          spacing_change: 7.0,
          register_change: 8.0,
          voice_count_change: 3.0,
          harmonic_resolution: 6.0
        },
        voicing: %{
          register: 8.0,
          spacing: 8.0,
          muddiness: 6.0,
          density: 5.0,
          style_deviation: 7.0
        }
      },
      %{
        id: "very_open_voicings",
        name: "Very Open Voicings",
        objective: %{
          individual_voicing_weight: 1.0,
          intra_cluster_weight: 1.0,
          inter_cluster_weight: 1.2,
          worst_case_transition_weight: 0.6,
          diversity_weight: 1.1
        },
        transition: %{
          voice_movement: 4.0,
          common_tone_loss: 3.0,
          soprano_movement: 4.0,
          bass_movement: 4.0,
          voice_crossing: 1.0,
          spacing_change: 1.0,
          register_change: 1.5,
          voice_count_change: 2.0,
          harmonic_resolution: 4.0
        },
        voicing: %{
          register: 3.0,
          spacing: 0.8,
          muddiness: 3.0,
          density: 0.5,
          style_deviation: 3.0,
          openness_bonus: 12.0,
          open_span_target: 15.0,
          max_adjacent_interval_before_penalty: 19.0
        }
      },
      %{
        id: "cinematic",
        name: "Cinematic",
        objective: %{
          individual_voicing_weight: 0.9,
          intra_cluster_weight: 0.9,
          inter_cluster_weight: 1.1,
          worst_case_transition_weight: 0.5,
          diversity_weight: 1.0
        },
        transition: %{
          voice_movement: 6.0,
          common_tone_loss: 5.0,
          soprano_movement: 5.0,
          bass_movement: 4.0,
          voice_crossing: 1.0,
          spacing_change: 3.0,
          register_change: 3.0,
          voice_count_change: 2.0,
          harmonic_resolution: 4.0
        },
        voicing: %{
          register: 5.0,
          spacing: 4.0,
          muddiness: 4.0,
          density: 3.0,
          style_deviation: 5.0
        }
      }
    ]
  end

  defp fetch_profile(profile_id) when is_binary(profile_id) do
    case Enum.find(optimization_profiles(), &(&1.id == profile_id)) do
      nil -> {:error, :unknown_profile}
      profile -> {:ok, profile}
    end
  end

  defp fetch_profile(_profile_id), do: {:error, :unknown_profile}

  defp profile_label(profile_id) when is_binary(profile_id) do
    case fetch_profile(profile_id) do
      {:ok, profile} -> profile.name
      {:error, :unknown_profile} -> "Unknown"
    end
  end

  defp profile_label(_profile_id), do: "Unknown"

  defp ordered_objective_rows(weights) when is_map(weights) do
    [
      {"individual_voicing_weight", Map.get(weights, :individual_voicing_weight, 0.0)},
      {"intra_cluster_weight", Map.get(weights, :intra_cluster_weight, 0.0)},
      {"inter_cluster_weight", Map.get(weights, :inter_cluster_weight, 0.0)},
      {"worst_case_transition_weight", Map.get(weights, :worst_case_transition_weight, 0.0)},
      {"diversity_weight", Map.get(weights, :diversity_weight, 0.0)}
    ]
  end

  defp ordered_objective_rows(_weights), do: []

  defp ordered_transition_rows(weights) when is_map(weights) do
    [
      {"voice_movement", Map.get(weights, :voice_movement, 0.0)},
      {"common_tone_loss", Map.get(weights, :common_tone_loss, 0.0)},
      {"soprano_movement", Map.get(weights, :soprano_movement, 0.0)},
      {"bass_movement", Map.get(weights, :bass_movement, 0.0)},
      {"voice_crossing", Map.get(weights, :voice_crossing, 0.0)},
      {"spacing_change", Map.get(weights, :spacing_change, 0.0)},
      {"register_change", Map.get(weights, :register_change, 0.0)},
      {"voice_count_change", Map.get(weights, :voice_count_change, 0.0)},
      {"harmonic_resolution", Map.get(weights, :harmonic_resolution, 0.0)}
    ]
  end

  defp ordered_transition_rows(_weights), do: []

  defp ordered_voicing_rows(weights) when is_map(weights) do
    [
      {"register", Map.get(weights, :register, 0.0)},
      {"spacing", Map.get(weights, :spacing, 0.0)},
      {"muddiness", Map.get(weights, :muddiness, 0.0)},
      {"density", Map.get(weights, :density, 0.0)},
      {"style_deviation", Map.get(weights, :style_deviation, 0.0)}
    ]
  end

  defp ordered_voicing_rows(_weights), do: []

  defp cluster_options do
    ["A", "B", "C", "D", "E", "F", "G", "H"]
  end

  defp transition_cluster_options(working_assignments) do
    detected = detected_clusters(working_assignments)

    (cluster_options() ++ detected)
    |> Enum.uniq()
  end

  defp detected_clusters(working_assignments) when is_map(working_assignments) do
    working_assignments
    |> Map.values()
    |> Enum.map(&Map.get(&1, :cluster))
    |> Enum.filter(&(is_binary(&1) and &1 != ""))
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp detected_clusters(_working_assignments), do: []

  defp default_cluster_transitions(working_assignments) do
    clusters = detected_clusters(working_assignments)

    for from <- clusters,
        to <- clusters,
        from != "" and to != "",
        from != to do
      %{from: from, to: to, weight: 1.0}
    end
  end

  defp default_inner_cluster_transitions(working_assignments) do
    working_assignments
    |> detected_clusters()
    |> Enum.map(fn cluster -> %{cluster: cluster, weight: 1.0} end)
  end

  defp upsert_transition(transitions, transition)
       when is_list(transitions) and is_map(transition) do
    case Enum.find_index(transitions, &(&1.from == transition.from and &1.to == transition.to)) do
      nil -> transitions ++ [transition]
      index -> List.replace_at(transitions, index, transition)
    end
  end

  defp upsert_inner_transition(transitions, transition)
       when is_list(transitions) and is_map(transition) do
    case Enum.find_index(transitions, &(&1.cluster == transition.cluster)) do
      nil -> transitions ++ [transition]
      index -> List.replace_at(transitions, index, transition)
    end
  end

  defp cluster_transition_permutations(
         cluster_transitions,
         inner_cluster_transitions,
         working_assignments
       )
       when is_list(cluster_transitions) and is_list(inner_cluster_transitions) and
              is_map(working_assignments) do
    pads_index = pads_by_cluster(working_assignments)

    inter_rows =
      cluster_transitions
      |> Enum.flat_map(fn transition ->
        from_pads = Map.get(pads_index, transition.from, [])
        to_pads = Map.get(pads_index, transition.to, [])

        permutations =
          for {from_pad, from_index} <- Enum.with_index(from_pads),
              {to_pad, to_index} <- Enum.with_index(to_pads),
              include_permutation?(transition, from_pad.coord, to_pad.coord) do
            {from_pad, from_index, to_pad, to_index}
          end

        count = length(permutations)
        edge_weight = normalized_edge_weight(transition.weight, count)

        for {from_pad, from_index, to_pad, to_index} <- permutations do
          %{
            edge: "#{transition.from} -> #{transition.to}",
            transition_weight: format_weight(transition.weight),
            edge_weight: format_weight(edge_weight),
            permutation: "#{from_index + 1} x #{to_index + 1}",
            from_pad: permutation_pad_label(from_pad.coord),
            from_symbol: ChordSpec.symbol_label(from_pad.chord_spec),
            to_pad: permutation_pad_label(to_pad.coord),
            to_symbol: ChordSpec.symbol_label(to_pad.chord_spec)
          }
        end
      end)

    inner_rows =
      inner_cluster_transitions
      |> Enum.flat_map(fn transition ->
        cluster = transition.cluster
        from_pads = Map.get(pads_index, cluster, [])
        to_pads = Map.get(pads_index, cluster, [])

        permutations =
          for {from_pad, from_index} <- Enum.with_index(from_pads),
              {to_pad, to_index} <- Enum.with_index(to_pads),
              include_permutation?(%{from: cluster, to: cluster}, from_pad.coord, to_pad.coord) do
            {from_pad, from_index, to_pad, to_index}
          end

        count = length(permutations)
        edge_weight = normalized_edge_weight(transition.weight, count)

        for {from_pad, from_index, to_pad, to_index} <- permutations do
          %{
            edge: "#{cluster} -> #{cluster}",
            transition_weight: format_weight(transition.weight),
            edge_weight: format_weight(edge_weight),
            permutation: "#{from_index + 1} x #{to_index + 1}",
            from_pad: permutation_pad_label(from_pad.coord),
            from_symbol: ChordSpec.symbol_label(from_pad.chord_spec),
            to_pad: permutation_pad_label(to_pad.coord),
            to_symbol: ChordSpec.symbol_label(to_pad.chord_spec)
          }
        end
      end)

    inter_rows ++ inner_rows
  end

  defp cluster_transition_permutations(
         _cluster_transitions,
         _inner_cluster_transitions,
         _working_assignments
       ),
       do: []

  defp pads_by_cluster(working_assignments) when is_map(working_assignments) do
    working_assignments
    |> Enum.reduce(%{}, fn {{row, col} = coord, assignment}, acc ->
      cluster = Map.get(assignment, :cluster)
      chord_spec = Map.get(assignment, :chord_spec)

      if is_binary(cluster) and cluster != "" and match?(%ChordSpec{}, chord_spec) do
        current = Map.get(acc, cluster, [])
        next = current ++ [%{coord: coord, chord_spec: chord_spec, row: row, col: col}]
        Map.put(acc, cluster, next)
      else
        acc
      end
    end)
    |> Map.new(fn {cluster, pads} ->
      {cluster, Enum.sort_by(pads, &{&1.row, &1.col})}
    end)
  end

  defp include_permutation?(%{from: from, to: to}, {from_row, from_col}, {to_row, to_col}) do
    if from == to do
      from_row != to_row or from_col != to_col
    else
      true
    end
  end

  defp permutation_pad_label({row, col}) when is_integer(row) and is_integer(col),
    do: "R#{row + 1}C#{col + 1}"

  defp permutation_pad_label(_coord), do: "-"

  defp normalized_edge_weight(transition_weight, count)
       when is_number(transition_weight) and is_integer(count) and count > 0 do
    transition_weight / count
  end

  defp normalized_edge_weight(_transition_weight, _count), do: 0.0

  defp format_weight(weight) when is_float(weight),
    do: :erlang.float_to_binary(weight, decimals: 2)

  defp format_weight(weight) when is_integer(weight), do: Integer.to_string(weight)
  defp format_weight(_weight), do: "1.00"

  defp normalize_cluster_value(cluster) when is_binary(cluster) do
    cluster
    |> String.trim()
    |> String.upcase()
  end

  defp normalize_cluster_value(_cluster), do: ""

  defp voice_count_text(nil), do: "auto"
  defp voice_count_text(value) when is_integer(value), do: Integer.to_string(value)

  defp foreign_bass_text(nil), do: "-"
  defp foreign_bass_text(value) when is_atom(value), do: ChordSpec.root_label(value)

  defp range_text(nil, nil), do: "auto"

  defp range_text(range_min, range_max) do
    "#{optional_int_text(range_min)}..#{optional_int_text(range_max)}"
  end

  defp optional_int_text(nil), do: "*"
  defp optional_int_text(value) when is_integer(value), do: Integer.to_string(value)

  defp join_named_notes(notes) when is_list(notes) do
    notes
    |> Enum.map(fn note ->
      {name, octave} = ChordSpec.note_name(note)
      "#{ChordSpec.root_label(name)}#{octave}"
    end)
    |> Enum.join("  ")
  end

  defp keyboard_degree_labels(result) do
    voiced_set = result |> Map.get(:voiced_chord_tones, []) |> MapSet.new()

    result
    |> Map.get(:final_note_details, [])
    |> Enum.reduce(%{}, fn detail, acc ->
      if MapSet.member?(voiced_set, detail.midi_note) do
        Map.put(acc, detail.midi_note, detail.degree_compound_preferred)
      else
        acc
      end
    end)
  end

  defp play_notes_for_3s(socket, notes) do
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
  end
end
