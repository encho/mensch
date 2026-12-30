defmodule MenschWeb.ArpExperimentsLive do
  use MenschWeb, :live_view

  alias Mensch.ArpSequencer
  alias Mensch.ArpSequencer.Pattern
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.ChordSpec.Parameters, as: ChordSpecParameters
  alias Mensch.Harmony.Resolver
  alias Mensch.Machines.ArpSeq
  alias Mensch.Player
  alias Mensch.SampleContext
  alias Mensch.SampleBlueprints.ArpSeq, as: ArpSeqBlueprint
  alias MenschWeb.ChordMatrix.GroupLive.NoteMatrix
  alias MenschWeb.ArpSequencerComponents

  import MenschWeb.ChordMatrix.GroupLive.Components, only: [note_matrix_keyboard_overview: 1]

  @param_keys [:note, :microtiming]
  @default_active_step_probability 40
  @default_note_length_mbeats 250

  @impl true
  def mount(_params, _session, socket) do
    pattern = ArpSequencer.new_pattern()

    {:ok,
     socket
     |> assign(:midi_status, Mensch.Midi.Connection.status())
     |> assign(:arp_render_context_inputs, default_arp_render_context_inputs())
     |> assign(:pattern, pattern)
     |> assign(:selected_step, 1)
     |> assign(:last_performance_debug, nil)
     |> assign(:cycle_playback, false)
     |> assign(:cycle_playback_token, nil)
     |> assign(:right_panel_tab, :raw)
     |> assign(:keyboard_source, "Selected pad: Cmaj7")
     |> assign(:note_matrix, [])
     |> assign(:note_matrix_grid, %{subbeat_pcts: [], beat_pcts: [], bar_pcts: []})
     |> assign(:pressure_chart, [])
     |> assign(:slide_chart, [])
     |> assign(:bend_chart, [])
     |> assign(:chart_grid, %{subbeat_xs: [], beat_xs: [], bar_xs: []})
     |> assign(:show_specify_chord_modal, false)
     |> assign(:specify_chord_form, to_form(default_specify_chord_values(), as: :chord))
     |> assign(:specify_chord_error, nil)
     |> assign(:active_step_probability, @default_active_step_probability)
     |> assign(:note_length_mbeats, @default_note_length_mbeats)
     |> assign(:error_message, nil)
     |> assign_editor_forms()
     |> assign_randomizer_form()
     |> assign_machine_settings_form()}
  end

  @impl true
  def handle_event("reconnect_midi", _params, socket) do
    {:noreply, assign(socket, :midi_status, Mensch.Midi.Connection.reconnect())}
  end

  @impl true
  def handle_event("toggle_step_trig", %{"step" => step_value}, socket) do
    with {:ok, step} <- parse_positive_integer(step_value),
         {:ok, updated_pattern} <- Pattern.toggle_trig(socket.assigns.pattern, step) do
      {:noreply,
       socket
       |> assign(:pattern, updated_pattern)
       |> assign(:selected_step, step)
       |> assign_editor_forms()}
    else
      _ ->
        {:noreply, put_flash(socket, :error, "Invalid step")}
    end
  end

  @impl true
  def handle_event("update_defaults", %{"defaults" => params}, socket) do
    case apply_defaults_updates(socket.assigns.pattern, params) do
      {:ok, updated_pattern} ->
        {:noreply,
         socket
         |> assign(:pattern, updated_pattern)
         |> assign_editor_forms()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to update defaults: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("update_selected_trig", %{"trig" => params}, socket) do
    step = socket.assigns.selected_step
    pattern = socket.assigns.pattern

    cond do
      not Pattern.active_step?(pattern, step) ->
        {:noreply, put_flash(socket, :error, "Activate the selected step first")}

      true ->
        case apply_trig_updates(pattern, step, params) do
          {:ok, updated_pattern} ->
            {:noreply,
             socket
             |> assign(:pattern, updated_pattern)
             |> assign_editor_forms()}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Failed to update trig: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("clear_selected_trig_lock", %{"key" => key}, socket) do
    with {:ok, step} <- selected_step(socket),
         {:ok, key_atom} <- parse_param_key(key),
         {:ok, updated_pattern} <-
           Pattern.clear_trig_param(socket.assigns.pattern, step, key_atom) do
      {:noreply,
       socket
       |> assign(:pattern, updated_pattern)
       |> assign_editor_forms()}
    else
      {:error, :inactive_step} ->
        {:noreply, put_flash(socket, :error, "Selected step is not active")}

      _ ->
        {:noreply, put_flash(socket, :error, "Failed to clear lock")}
    end
  end

  @impl true
  def handle_event("randomize_sequencer_steps", _params, socket) do
    pattern = socket.assigns.pattern

    randomized_pattern =
      randomize_pattern_steps(
        pattern,
        socket.assigns.active_step_probability
      )

    randomized_steps = randomized_pattern.trigs |> Map.keys() |> Enum.sort()
    selected_step = randomized_steps |> List.first() || 1

    {:noreply,
     socket
     |> assign(:pattern, randomized_pattern)
     |> assign(:selected_step, selected_step)
     |> assign_editor_forms()
     |> assign_randomizer_form()
     |> assign_machine_settings_form()
     |> put_flash(:info, "Randomized sequencer steps")}
  end

  @impl true
  def handle_event("fill_all_sequencer_steps", _params, socket) do
    %Pattern{} = pattern = socket.assigns.pattern

    trigs =
      Enum.into(1..pattern.length, %{}, fn step ->
        {step, Map.get(pattern.trigs, step, %{})}
      end)

    updated_pattern = %Pattern{pattern | trigs: trigs}

    {:noreply,
     socket
     |> assign(:pattern, updated_pattern)
     |> assign(:selected_step, 1)
     |> assign_editor_forms()
     |> put_flash(:info, "Filled all sequencer steps")}
  end

  @impl true
  def handle_event("randomize_active_step_notes", _params, socket) do
    %Pattern{} = pattern = socket.assigns.pattern

    chord_note_count =
      socket.assigns.arp_render_context_inputs.chord_spec
      |> Resolver.resolve()
      |> Enum.filter(&is_integer/1)
      |> Enum.count()

    max_note_index = max(chord_note_count * 2, 1)

    updated_trigs =
      pattern.trigs
      |> Enum.into(%{}, fn {step, overrides} ->
        {step, Map.put(overrides || %{}, :note, Enum.random(1..max_note_index))}
      end)

    updated_pattern = %Pattern{pattern | trigs: updated_trigs}

    {:noreply,
     socket
     |> assign(:pattern, updated_pattern)
     |> assign_editor_forms()
     |> put_flash(:info, "Randomized note for all active steps")}
  end

  @impl true
  def handle_event("increase_active_step_notes_linearly", _params, socket) do
    %Pattern{} = pattern = socket.assigns.pattern

    updated_trigs =
      pattern.trigs
      |> Map.keys()
      |> Enum.sort()
      |> Enum.with_index(1)
      |> Enum.reduce(pattern.trigs, fn {step, note_index}, trigs ->
        overrides = Map.get(trigs, step, %{})
        Map.put(trigs, step, Map.put(overrides || %{}, :note, note_index))
      end)

    updated_pattern = %Pattern{pattern | trigs: updated_trigs}

    {:noreply,
     socket
     |> assign(:pattern, updated_pattern)
     |> assign_editor_forms()
     |> put_flash(:info, "Increased note linearly for all active steps")}
  end

  @impl true
  def handle_event("randomize_active_step_microtiming", _params, socket) do
    %Pattern{} = pattern = socket.assigns.pattern

    updated_trigs =
      pattern.trigs
      |> Enum.into(%{}, fn {step, overrides} ->
        {step, Map.put(overrides || %{}, :microtiming, Enum.random(-200..200))}
      end)

    updated_pattern = %Pattern{pattern | trigs: updated_trigs}

    {:noreply,
     socket
     |> assign(:pattern, updated_pattern)
     |> assign_editor_forms()
     |> put_flash(:info, "Randomized microtiming for all active steps")}
  end

  @impl true
  def handle_event("reset_active_step_microtiming", _params, socket) do
    %Pattern{} = pattern = socket.assigns.pattern

    updated_trigs =
      pattern.trigs
      |> Enum.into(%{}, fn {step, overrides} ->
        {step, Map.put(overrides || %{}, :microtiming, 0)}
      end)

    updated_pattern = %Pattern{pattern | trigs: updated_trigs}

    {:noreply,
     socket
     |> assign(:pattern, updated_pattern)
     |> assign_editor_forms()
     |> put_flash(:info, "Reset microtiming to 0 for all active steps")}
  end

  @impl true
  def handle_event("update_randomizer", %{"randomizer" => params}, socket) do
    case parse_active_step_probability(Map.get(params, "active_step_probability")) do
      {:ok, probability} ->
        {:noreply,
         socket
         |> assign(:active_step_probability, probability)
         |> assign_randomizer_form()}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Active-step probability must be between 0 and 100")}
    end
  end

  @impl true
  def handle_event("update_machine_settings", %{"machine_settings" => params}, socket) do
    with {:ok, note_length_mbeats} <-
           parse_positive_integer(Map.get(params, "note_length_mbeats")),
         {:ok, sequencer_length} <- parse_positive_integer(Map.get(params, "sequencer_length")),
         {:ok, updated_pattern} <- Pattern.set_length(socket.assigns.pattern, sequencer_length) do
      selected_step =
        socket.assigns.selected_step
        |> min(sequencer_length)
        |> max(1)

      {:noreply,
       socket
       |> assign(:note_length_mbeats, note_length_mbeats)
       |> assign(:pattern, updated_pattern)
       |> assign(:selected_step, selected_step)
       |> assign_editor_forms()
       |> assign_machine_settings_form()}
    else
      {:error, :invalid_length} ->
        {:noreply, put_flash(socket, :error, "sequencer_length must be a positive integer")}

      {:error, _reason} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "note_length_mbeats and sequencer_length must be positive integers"
         )}
    end
  end

  @impl true
  def handle_event("play_arp_seq", _params, socket) do
    case play_arp_seq_once(socket) do
      {:ok, socket, cycle_interval_ms} ->
        socket =
          socket
          |> maybe_schedule_cycle_replay(cycle_interval_ms)
          |> put_flash(:info, cycle_flash_message(socket.assigns.cycle_playback))

        {:noreply, socket}

      {:error, socket} ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("toggle_cycle_play_arp_seq", _params, socket) do
    next_cycle_playback = not socket.assigns.cycle_playback

    socket =
      socket
      |> assign(:cycle_playback, next_cycle_playback)
      |> assign(:cycle_playback_token, if(next_cycle_playback, do: make_ref(), else: nil))

    if next_cycle_playback do
      {:noreply, put_flash(socket, :info, "Cycle play enabled")}
    else
      _ = Player.stop()
      {:noreply, put_flash(socket, :info, "Cycle play disabled")}
    end
  end

  @impl true
  def handle_event("set_right_panel_tab", %{"tab" => tab}, socket) do
    case tab do
      "raw" -> {:noreply, assign(socket, :right_panel_tab, :raw)}
      "performance" -> {:noreply, assign(socket, :right_panel_tab, :performance)}
      _ -> {:noreply, socket}
    end
  end

  @impl true
  def handle_event("open_specify_chord_modal", _params, socket) do
    chord_spec = socket.assigns.arp_render_context_inputs.chord_spec

    {:noreply,
     socket
     |> assign(:show_specify_chord_modal, true)
     |> assign(
       :specify_chord_form,
       to_form(specify_chord_values_from_spec(chord_spec), as: :chord)
     )
     |> assign(:specify_chord_error, nil)}
  end

  @impl true
  def handle_event("close_specify_chord_modal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_specify_chord_modal, false)
     |> assign(:specify_chord_error, nil)}
  end

  @impl true
  def handle_event("specify_chord_change", %{"chord" => params}, socket) do
    merged_params =
      socket.assigns.specify_chord_form
      |> merge_specify_chord_params(params)

    {:noreply,
     socket
     |> assign(:specify_chord_form, to_form(merged_params, as: :chord))
     |> assign(:specify_chord_error, nil)}
  end

  @impl true
  def handle_event("set_specify_chord_root_pitch_class", %{"pitch_class" => pitch_class}, socket) do
    updated =
      case pitch_class do
        "c" -> %{"root" => "c"}
        "d_flat" -> %{"root" => "d_flat"}
        "d" -> %{"root" => "d"}
        "e_flat" -> %{"root" => "e_flat"}
        "e" -> %{"root" => "e"}
        "f" -> %{"root" => "f"}
        "g_flat" -> %{"root" => "g_flat"}
        "g" -> %{"root" => "g"}
        "a_flat" -> %{"root" => "a_flat"}
        "a" -> %{"root" => "a"}
        "b_flat" -> %{"root" => "b_flat"}
        "b" -> %{"root" => "b"}
        _ -> nil
      end

    {:noreply, maybe_update_specify_chord_form(socket, updated)}
  end

  @impl true
  def handle_event("set_specify_chord_quality", %{"quality" => quality}, socket) do
    if MapSet.member?(MenschWeb.ChordSpecDialogComponents.quality_values(), quality) do
      {:noreply, update_specify_chord_form(socket, %{"quality" => quality})}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("submit_specify_chord", %{"chord" => params}, socket) do
    merged_params =
      socket.assigns.specify_chord_form
      |> merge_specify_chord_params(params)

    with {:ok, chord_params} <- ChordSpecParameters.from_values_map(merged_params),
         {:ok, chord_spec} <- ChordSpec.new(ChordSpecParameters.to_chord_spec_attrs(chord_params)) do
      arp_render_context_inputs =
        socket.assigns.arp_render_context_inputs
        |> Map.put(:chord_spec, chord_spec)

      {:noreply,
       socket
       |> assign(:arp_render_context_inputs, arp_render_context_inputs)
       |> assign(:show_specify_chord_modal, false)
       |> assign(:specify_chord_error, nil)
       |> put_flash(:info, "Chord updated to #{ChordSpec.symbol_label(chord_spec)}")}
    else
      {:error, reason} when is_binary(reason) ->
        {:noreply,
         socket
         |> assign(:specify_chord_form, to_form(merged_params, as: :chord))
         |> assign(:specify_chord_error, reason)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:specify_chord_form, to_form(merged_params, as: :chord))
         |> assign(:specify_chord_error, "Failed to update chord: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info({:cycle_play_arp_seq, token}, socket) do
    if socket.assigns.cycle_playback and socket.assigns.cycle_playback_token == token do
      case play_arp_seq_once(socket) do
        {:ok, socket, cycle_interval_ms} ->
          {:noreply, maybe_schedule_cycle_replay(socket, cycle_interval_ms)}

        {:error, socket} ->
          {:noreply,
           socket
           |> assign(:cycle_playback, false)
           |> assign(:cycle_playback_token, nil)}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    trig_overrides = Map.get(assigns.pattern.trigs, assigns.selected_step, %{})

    assigns =
      assigns
      |> assign(:trig_overrides, trig_overrides)
      |> assign(
        :selected_step_params,
        Pattern.merged_step_params(assigns.pattern, assigns.selected_step)
      )

    ~H"""
    <Layouts.app flash={@flash} midi_status={@midi_status} nav_active={:arp_experiments}>
      <section class="mx-auto w-full max-w-7xl space-y-4">
        <.page_heading
          title="ARP Experiments"
          subtitle="Prototype the ArpSeq blueprint editor and inspect the full machine payload shape."
        />

        <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
          <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
            Fixed Sample/Performance Context
          </h2>

          <div class="grid grid-cols-1 gap-2 md:grid-cols-5">
            <button
              id="arp-open-specify-chord-modal"
              type="button"
              phx-click="open_specify_chord_modal"
              class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1.5 text-left transition-colors duration-150 hover:border-emerald-500/60 hover:bg-emerald-900/20"
            >
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Chord</p>
              <p id="arp-machine-input-chord" class="font-mono text-xs text-zinc-100">
                {ChordSpec.symbol_label(@arp_render_context_inputs.chord_spec)}
              </p>
            </button>
            <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1.5">
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">BPM</p>
              <p class="font-mono text-xs text-zinc-100">{@arp_render_context_inputs.bpm}</p>
            </div>
            <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1.5">
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                Time Signature
              </p>
              <p class="font-mono text-xs text-zinc-100">
                {time_signature_label(@arp_render_context_inputs.time_signature)}
              </p>
            </div>
            <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1.5">
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                Chord Duration (mbeats)
              </p>
              <p class="font-mono text-xs text-zinc-100">
                {@arp_render_context_inputs.chord_duration_mbeats}
              </p>
            </div>
            <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1.5">
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                Frame (mbeats)
              </p>
              <p class="font-mono text-xs text-zinc-100">{@arp_render_context_inputs.frame_mbeats}</p>
            </div>
          </div>
        </div>

        <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
          <div class="mb-3 flex items-center justify-between gap-2">
            <div>
              <h2 class="font-mono text-xs uppercase tracking-wide text-zinc-300">
                ArpSeq Blueprint Editor
              </h2>
              <p id="arp-blueprint-id" class="mt-1 font-mono text-[11px] text-zinc-400">
                {ArpSeqBlueprint.id()} / {ArpSeqBlueprint.label()}
              </p>
            </div>
          </div>

          <div class="mb-3 rounded-sm border border-zinc-700/70 bg-black/30 px-3 py-2">
            <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
              Pattern Status
            </p>
            <p id="arp-pattern-summary" class="font-mono text-xs text-zinc-100">
              {active_trig_count(@pattern)} active trig(s), length {@pattern.length}
            </p>
          </div>

          <div class="mb-2 flex items-center justify-between gap-2">
            <h2 class="font-mono text-xs uppercase tracking-wide text-zinc-300">
              Sequencer Steps
            </h2>

            <div class="flex items-center gap-2">
              <.form
                for={@machine_settings_form}
                id="arp-machine-settings-form"
                phx-change="update_machine_settings"
                class="flex items-center gap-2"
              >
                <.input
                  field={@machine_settings_form[:sequencer_length]}
                  type="number"
                  min="1"
                  step="1"
                  label="sequencer_length"
                />
                <.input
                  field={@machine_settings_form[:note_length_mbeats]}
                  type="number"
                  min="1"
                  step="1"
                  label="note_length_mbeats"
                />
              </.form>

              <.form
                for={@randomizer_form}
                id="arp-randomizer-form"
                phx-change="update_randomizer"
                class="flex items-center gap-2"
              >
                <.input
                  field={@randomizer_form[:active_step_probability]}
                  type="number"
                  min="0"
                  max="100"
                  step="1"
                  label="active_step_probability"
                />
              </.form>

              <button
                id="arp-randomize-steps-button"
                type="button"
                phx-click="randomize_sequencer_steps"
                class="rounded-sm border border-cyan-500/70 bg-cyan-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-cyan-100 transition-colors duration-150 hover:border-cyan-300"
              >
                Randomize Steps
              </button>

              <button
                id="arp-randomize-active-notes-button"
                type="button"
                phx-click="randomize_active_step_notes"
                class="rounded-sm border border-sky-500/70 bg-sky-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-sky-100 transition-colors duration-150 hover:border-sky-300"
              >
                Randomize Active Notes
              </button>

              <button
                id="arp-increase-active-notes-linearly-button"
                type="button"
                phx-click="increase_active_step_notes_linearly"
                class="rounded-sm border border-blue-500/70 bg-blue-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-blue-100 transition-colors duration-150 hover:border-blue-300"
              >
                Increase Active Notes Linearly
              </button>

              <button
                id="arp-randomize-active-microtiming-button"
                type="button"
                phx-click="randomize_active_step_microtiming"
                class="rounded-sm border border-fuchsia-500/70 bg-fuchsia-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-fuchsia-100 transition-colors duration-150 hover:border-fuchsia-300"
              >
                Randomize Active Microtiming
              </button>

              <button
                id="arp-reset-active-microtiming-button"
                type="button"
                phx-click="reset_active_step_microtiming"
                class="rounded-sm border border-amber-500/70 bg-amber-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-amber-100 transition-colors duration-150 hover:border-amber-300"
              >
                Reset Active Microtiming
              </button>

              <button
                id="arp-fill-all-steps-button"
                type="button"
                phx-click="fill_all_sequencer_steps"
                class="rounded-sm border border-emerald-500/70 bg-emerald-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
              >
                Fill All Steps
              </button>
            </div>
          </div>
          <ArpSequencerComponents.step_grid pattern={@pattern} selected_step={@selected_step} />
          <div class="mt-3 rounded-sm border border-zinc-700/70 bg-black/25 p-3">
            <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
              Blueprint Controls (ArpSeq Sequencer Input)
            </h3>
            <p class="mt-1 font-mono text-[10px] text-zinc-400">
              Pattern Defaults and Selected Step controls below are part of this ArpSeq blueprint editor.
            </p>

            <div class="mt-3 grid grid-cols-1 gap-3 lg:grid-cols-2">
              <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
                <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
                  Pattern Defaults (Blueprint)
                </h2>

                <.form
                  for={@defaults_form}
                  id="arp-defaults-form"
                  phx-change="update_defaults"
                  class="space-y-2"
                >
                  <.input field={@defaults_form[:note]} type="number" min="1" label="note" />
                  <.input
                    field={@defaults_form[:microtiming]}
                    type="number"
                    step="1"
                    label="microtiming_mbeats"
                  />
                </.form>
              </div>

              <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
                <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
                  Selected Step {@selected_step} (Blueprint)
                </h2>

                <p class="mb-2 font-mono text-[11px] text-zinc-300">
                  Status: {if Pattern.active_step?(@pattern, @selected_step),
                    do: "active",
                    else: "rest"}
                </p>

                <.form
                  for={@selected_trig_form}
                  id="arp-selected-trig-form"
                  phx-change="update_selected_trig"
                  class="space-y-2"
                >
                  <.input field={@selected_trig_form[:note]} type="number" min="1" label="note" />
                  <.input
                    field={@selected_trig_form[:microtiming]}
                    type="number"
                    step="1"
                    label="microtiming_mbeats"
                  />
                </.form>

                <div class="mt-3 overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/30">
                  <table class="w-full min-w-[22rem] text-left font-mono text-xs text-zinc-200">
                    <thead>
                      <tr class="border-b border-zinc-700/70 text-zinc-400">
                        <th class="px-2 py-1.5 font-normal">Param</th>
                        <th class="px-2 py-1.5 font-normal">Value</th>
                        <th class="px-2 py-1.5 font-normal">Lock</th>
                        <th class="px-2 py-1.5 font-normal">Action</th>
                      </tr>
                    </thead>
                    <tbody>
                      <tr
                        :for={key <- param_keys()}
                        class="border-b border-zinc-700/40 last:border-b-0"
                      >
                        <td class="px-2 py-1.5">{key}</td>
                        <td class="px-2 py-1.5">{Map.get(@selected_step_params, key)}</td>
                        <td class="px-2 py-1.5">
                          {if Map.has_key?(@trig_overrides, key), do: "override", else: "default"}
                        </td>
                        <td class="px-2 py-1.5">
                          <button
                            type="button"
                            phx-click="clear_selected_trig_lock"
                            phx-value-key={Atom.to_string(key)}
                            class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
                          >
                            Clear Lock
                          </button>
                        </td>
                      </tr>
                    </tbody>
                  </table>
                </div>
              </div>
            </div>
          </div>
        </div>

        <div class="grid grid-cols-1 gap-3 lg:grid-cols-[22rem_1fr]">
          <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
            <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
              Playback Controls
            </h2>

            <div class="flex flex-col gap-2">
              <button
                id="arp-play-button"
                type="button"
                phx-click="play_arp_seq"
                class="rounded-sm border border-emerald-500/80 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
              >
                Play ArpSeq
              </button>

              <button
                id="arp-cycle-toggle"
                type="button"
                role="switch"
                aria-checked={to_string(@cycle_playback)}
                phx-click="toggle_cycle_play_arp_seq"
                class={[
                  "inline-flex items-center justify-center gap-2 rounded-sm border px-2 py-1 font-mono text-[10px] uppercase tracking-wide transition-colors duration-150",
                  if(@cycle_playback,
                    do:
                      "border-emerald-500/80 bg-emerald-900/30 text-emerald-100 hover:border-emerald-400",
                    else: "border-zinc-600 bg-zinc-900/60 text-zinc-300 hover:border-zinc-500"
                  )
                ]}
              >
                <span class={[
                  "relative h-4 w-8 overflow-hidden rounded-full border transition-colors duration-150",
                  if(@cycle_playback,
                    do: "border-emerald-400/80 bg-emerald-500/25",
                    else: "border-zinc-500 bg-zinc-700/70"
                  )
                ]}>
                  <span class={[
                    "absolute left-0.5 top-0.5 h-2.5 w-2.5 rounded-full bg-white transition-transform duration-150",
                    if(@cycle_playback, do: "translate-x-4", else: "translate-x-0")
                  ]} />
                </span>

                <span>Cycle</span>
              </button>
            </div>

            <p class="mt-3 font-mono text-[11px] text-zinc-400">
              Output lane constants: velocity 100, pressure 100, bend 0, slide 0
            </p>
          </div>

          <div class="space-y-3 rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
            <.note_matrix_keyboard_overview
              note_matrix={@note_matrix}
              keyboard_source={@keyboard_source}
              grid={@note_matrix_grid}
              chart_grid={@chart_grid}
              pressure_chart={@pressure_chart}
              slide_chart={@slide_chart}
              bend_chart={@bend_chart}
              active_preset_name="ArpSeq Output"
            />

            <div class="space-y-2">
              <div class="flex items-center gap-2">
                <button
                  id="arp-tab-raw"
                  type="button"
                  phx-click="set_right_panel_tab"
                  phx-value-tab="raw"
                  class={[
                    "rounded-sm border px-2 py-1 font-mono text-[10px] uppercase tracking-wide transition-colors duration-150",
                    if(@right_panel_tab == :raw,
                      do: "border-cyan-400/80 bg-cyan-900/30 text-cyan-100",
                      else: "border-zinc-600 bg-zinc-900/60 text-zinc-300 hover:border-zinc-500"
                    )
                  ]}
                >
                  Raw Machine Payload
                </button>

                <button
                  id="arp-tab-performance"
                  type="button"
                  phx-click="set_right_panel_tab"
                  phx-value-tab="performance"
                  class={[
                    "rounded-sm border px-2 py-1 font-mono text-[10px] uppercase tracking-wide transition-colors duration-150",
                    if(@right_panel_tab == :performance,
                      do: "border-cyan-400/80 bg-cyan-900/30 text-cyan-100",
                      else: "border-zinc-600 bg-zinc-900/60 text-zinc-300 hover:border-zinc-500"
                    )
                  ]}
                >
                  Performance Data Structure
                </button>
              </div>

              <pre
                id="arp-machine-input-printout"
                class={[
                  "overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/40 p-3 font-mono text-[11px] text-zinc-200",
                  @right_panel_tab == :raw && "block",
                  @right_panel_tab != :raw && "hidden"
                ]}
              >{inspect(canonical_render_inputs(@arp_render_context_inputs, @pattern, @note_length_mbeats), pretty: true, limit: :infinity)}</pre>

              <pre
                id="arp-performance-debug-printout"
                class={[
                  "overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/40 p-3 font-mono text-[11px] text-zinc-200",
                  @right_panel_tab == :performance && "block",
                  @right_panel_tab != :performance && "hidden"
                ]}
              >{inspect(@last_performance_debug, pretty: true, limit: :infinity)}</pre>

              <p
                :if={is_nil(@last_performance_debug) and @right_panel_tab == :performance}
                class="font-mono text-xs text-zinc-500"
              >
                Press Play ArpSeq to generate and display the performance data structure.
              </p>
            </div>
          </div>
        </div>

        <%= if @show_specify_chord_modal do %>
          <% chord_values = chord_form_values(@specify_chord_form) %>
          <div class="fixed inset-0 z-50 flex items-center justify-center bg-zinc-950/70 px-4">
            <div class="w-full max-w-3xl rounded-sm border border-zinc-600 bg-zinc-900 p-4 shadow-2xl">
              <div class="flex items-start justify-between gap-3">
                <div>
                  <h4 class="font-mono text-sm text-zinc-100">Specify Chord</h4>
                  <p class="mt-1 font-mono text-xs text-zinc-400">
                    Update the ARP chord source used for rendering and playback.
                  </p>
                </div>

                <button
                  id="arp-specify-chord-modal-close"
                  type="button"
                  phx-click="close_specify_chord_modal"
                  class="rounded-sm border border-zinc-600 px-2 py-1 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                >
                  Close
                </button>
              </div>

              <p
                :if={is_binary(@specify_chord_error) and @specify_chord_error != ""}
                class="mt-3 rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1.5 font-mono text-[11px] text-rose-100"
              >
                {@specify_chord_error}
              </p>

              <.form
                for={@specify_chord_form}
                id="arp-specify-chord-form"
                phx-change="specify_chord_change"
                phx-submit="submit_specify_chord"
                class="mt-3 space-y-3"
              >
                <input type="hidden" name="chord[root]" value={chord_values["root"]} />
                <input type="hidden" name="chord[quality]" value={chord_values["quality"]} />
                <input
                  type="hidden"
                  name="chord[foreign_bass_pitch_class]"
                  value={chord_values["foreign_bass_pitch_class"]}
                />
                <input
                  type="hidden"
                  name="chord[foreign_bass_mode]"
                  value={chord_values["foreign_bass_mode"]}
                />
                <input
                  type="hidden"
                  name="chord[inversion_resolution_mode]"
                  value={chord_values["inversion_resolution_mode"]}
                />
                <input type="hidden" name="chord[doubling]" value={chord_values["doubling"]} />
                <input type="hidden" name="chord[voicing_type]" value={chord_values["voicing_type"]} />
                <input type="hidden" name="chord[center_note]" value={chord_values["center_note"]} />
                <input type="hidden" name="chord[range_min]" value={chord_values["range_min"]} />
                <input type="hidden" name="chord[range_max]" value={chord_values["range_max"]} />
                <input type="hidden" name="chord[voice_count]" value={chord_values["voice_count"]} />
                <input
                  type="hidden"
                  name="chord[foreign_bass_octave]"
                  value={chord_values["foreign_bass_octave"]}
                />

                <div class="grid gap-3 md:grid-cols-2">
                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 p-3">
                    <MenschWeb.ChordSpecDialogComponents.identity_controls
                      values={chord_values}
                      root_event="set_specify_chord_root_pitch_class"
                      quality_event="set_specify_chord_quality"
                      root_keyboard_id="arp-chord-root-pitch-class-keyboard"
                      root_label="Root"
                    />
                  </div>

                  <div class="rounded-sm border border-zinc-700/70 bg-black/30 p-3 space-y-3">
                    <.input field={@specify_chord_form[:octave]} type="number" label="Octave" />
                    <.input field={@specify_chord_form[:inversion]} type="number" label="Inversion" />
                  </div>
                </div>

                <div class="flex items-center justify-end gap-2">
                  <button
                    type="button"
                    phx-click="close_specify_chord_modal"
                    class="rounded-sm border border-zinc-600 px-2.5 py-1.5 font-mono text-[11px] text-zinc-200 transition-colors duration-150 hover:border-zinc-400"
                  >
                    Cancel
                  </button>
                  <button
                    id="arp-specify-chord-save"
                    type="submit"
                    class="rounded-sm border border-emerald-600/70 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-400"
                  >
                    Save Chord
                  </button>
                </div>
              </.form>
            </div>
          </div>
        <% end %>
      </section>
    </Layouts.app>
    """
  end

  defp default_arp_render_context_inputs do
    %{
      chord_spec: demo_chord_spec(),
      bpm: 120,
      time_signature: {4, 4},
      chord_duration_mbeats: 4000,
      frame_mbeats: 50
    }
  end

  defp demo_chord_spec do
    ChordSpec.new!(%{
      harmonic_identity: %{root: :c, quality: :maj7},
      octave: 4,
      inversion: 0
    })
  end

  defp time_signature_label({num, den}) when is_integer(num) and is_integer(den),
    do: "#{num}/#{den}"

  defp time_signature_label(_time_signature), do: "?"

  defp canonical_render_inputs(
         arp_render_context_inputs,
         %Pattern{} = pattern,
         note_length_mbeats
       )
       when is_map(arp_render_context_inputs) do
    sequencer =
      pattern
      |> ArpSequencer.to_machine_input()
      |> Map.put(:note_length_mbeats, note_length_mbeats)

    %{
      chord_spec: Map.fetch!(arp_render_context_inputs, :chord_spec),
      sample_context: %{
        bpm: Map.fetch!(arp_render_context_inputs, :bpm),
        time_signature: Map.fetch!(arp_render_context_inputs, :time_signature),
        frame_mbeats: Map.fetch!(arp_render_context_inputs, :frame_mbeats)
      },
      timeline_context: %{
        start_beat: %{bar: 0, beat: 0, mbeat: 0},
        duration_mbeats: Map.fetch!(arp_render_context_inputs, :chord_duration_mbeats)
      },
      machine: %{
        id: ArpSeq.id(),
        sequencer: sequencer
      }
    }
  end

  defp play_arp_seq_once(socket) do
    machine_input =
      socket.assigns.arp_render_context_inputs
      |> Map.put(
        :sequencer,
        socket.assigns.pattern
        |> ArpSequencer.to_machine_input()
        |> Map.put(:note_length_mbeats, socket.assigns.note_length_mbeats)
      )

    case ArpSeq.build_performance(machine_input) do
      {:ok, performance, diagnostics} ->
        case Player.play(performance) do
          :ok ->
            cycle_interval_ms = performance_cycle_interval_ms(performance)
            chord_label = ChordSpec.symbol_label(machine_input.chord_spec)

            {:ok,
             socket
             |> assign(:last_performance_debug, %{
               performance: performance,
               diagnostics: diagnostics
             })
             |> assign_arp_mpe_data(performance, chord_label), cycle_interval_ms}

          {:error, reason} ->
            {:error, put_flash(socket, :error, "Playback failed: #{inspect(reason)}")}
        end

      {:error, reason} ->
        {:error, put_flash(socket, :error, "ArpSeq build failed: #{inspect(reason)}")}
    end
  end

  defp performance_cycle_interval_ms(performance) do
    max_at_ms =
      performance.frames
      |> Enum.map(&Map.get(&1, :at_ms, 0))
      |> Enum.max(fn -> 0 end)

    max(50, max_at_ms + 25)
  end

  defp maybe_schedule_cycle_replay(socket, cycle_interval_ms) do
    if socket.assigns.cycle_playback and socket.assigns.cycle_playback_token do
      Process.send_after(
        self(),
        {:cycle_play_arp_seq, socket.assigns.cycle_playback_token},
        cycle_interval_ms
      )

      socket
    else
      socket
    end
  end

  defp cycle_flash_message(true), do: "ArpSeq cycle playback started"
  defp cycle_flash_message(false), do: "ArpSeq playback started"

  defp assign_arp_mpe_data(
         socket,
         %{frames: frames, duration_ms: duration_ms} = performance,
         chord_label
       ) do
    sample_context =
      SampleContext.new!(%{
        bpm: performance.bpm,
        time_signature: performance.time_signature,
        frame_mbeats: Map.fetch!(socket.assigns.arp_render_context_inputs, :frame_mbeats)
      })

    total_mbeats = NoteMatrix.detail_total_mbeats(frames, duration_ms, sample_context)
    color_map = NoteMatrix.note_color_map(frames)

    bend_range =
      if frames == [] do
        {-1.0, 1.0}
      else
        NoteMatrix.value_range(frames)
      end

    socket
    |> assign(:keyboard_source, "Selected pad: #{chord_label}")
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
    |> assign(:chart_grid, NoteMatrix.chart_grid_model(sample_context, total_mbeats))
  end

  defp assign_editor_forms(socket) do
    pattern = socket.assigns.pattern
    selected_step = socket.assigns.selected_step

    selected_step_params = Pattern.merged_step_params(pattern, selected_step)

    socket
    |> assign(
      :defaults_form,
      to_form(stringify_map(pattern.defaults, @param_keys), as: :defaults)
    )
    |> assign(
      :selected_trig_form,
      to_form(stringify_map(selected_step_params, @param_keys), as: :trig)
    )
  end

  defp assign_randomizer_form(socket) do
    assign(
      socket,
      :randomizer_form,
      to_form(
        %{"active_step_probability" => Integer.to_string(socket.assigns.active_step_probability)},
        as: :randomizer
      )
    )
  end

  defp assign_machine_settings_form(socket) do
    assign(
      socket,
      :machine_settings_form,
      to_form(
        %{
          "note_length_mbeats" => Integer.to_string(socket.assigns.note_length_mbeats),
          "sequencer_length" => Integer.to_string(socket.assigns.pattern.length)
        },
        as: :machine_settings
      )
    )
  end

  defp apply_defaults_updates(pattern, params) when is_map(params) do
    Enum.reduce_while(@param_keys, {:ok, pattern}, fn key, {:ok, current_pattern} ->
      with {:ok, value} <- parse_param_value(key, Map.get(params, Atom.to_string(key))),
           {:ok, updated_pattern} <- Pattern.set_default(current_pattern, key, value) do
        {:cont, {:ok, updated_pattern}}
      else
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp apply_trig_updates(pattern, step, params) when is_map(params) do
    Enum.reduce_while(@param_keys, {:ok, pattern}, fn key, {:ok, current_pattern} ->
      with {:ok, value} <- parse_param_value(key, Map.get(params, Atom.to_string(key))),
           {:ok, updated_pattern} <- Pattern.set_trig_param(current_pattern, step, key, value) do
        {:cont, {:ok, updated_pattern}}
      else
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp parse_param_key(value) when is_binary(value) do
    key =
      value
      |> String.trim()
      |> String.downcase()

    case Enum.find(@param_keys, &(Atom.to_string(&1) == key)) do
      nil -> {:error, :invalid_param_key}
      param_key -> {:ok, param_key}
    end
  end

  defp parse_param_key(_value), do: {:error, :invalid_param_key}

  defp parse_param_value(:note, value), do: parse_positive_integer(value)
  defp parse_param_value(:microtiming, value), do: parse_integer(value)

  defp chord_form_values(form) do
    form
    |> merge_specify_chord_params(%{})
    |> sanitize_specify_chord_values()
  end

  defp default_specify_chord_values do
    %ChordSpecParameters{}
    |> ChordSpecParameters.to_values_map()
    |> sanitize_specify_chord_values()
  end

  defp specify_chord_values_from_spec(%ChordSpec{} = chord_spec) do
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
      foreign_bass_mode: :relative,
      foreign_bass_octave: 0
    }

    params
    |> ChordSpecParameters.to_values_map()
    |> sanitize_specify_chord_values()
  end

  defp merge_specify_chord_params(form, params) when is_map(params) do
    defaults = default_specify_chord_values()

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

    current_values
    |> Map.merge(params)
    |> sanitize_specify_chord_values()
  end

  defp sanitize_specify_chord_values(values) when is_map(values) do
    case Map.get(values, "foreign_bass_pitch_class") do
      value when value in ["nil", nil] -> Map.put(values, "foreign_bass_pitch_class", "")
      _ -> values
    end
  end

  defp sanitize_specify_chord_values(values), do: values

  defp maybe_update_specify_chord_form(socket, nil), do: socket

  defp maybe_update_specify_chord_form(socket, updates) when is_map(updates) do
    update_specify_chord_form(socket, updates)
  end

  defp update_specify_chord_form(socket, updates) when is_map(updates) do
    merged_params =
      socket.assigns.specify_chord_form
      |> merge_specify_chord_params(updates)

    socket
    |> assign(:specify_chord_form, to_form(merged_params, as: :chord))
    |> assign(:specify_chord_error, nil)
  end

  defp parse_positive_integer(value) do
    with {:ok, parsed} <- parse_integer(value),
         true <- parsed > 0 do
      {:ok, parsed}
    else
      _ -> {:error, :invalid_integer}
    end
  end

  defp parse_active_step_probability(value) do
    with {:ok, parsed} <- parse_integer(value),
         true <- parsed >= 0 and parsed <= 100 do
      {:ok, parsed}
    else
      _ -> {:error, :invalid_probability}
    end
  end

  defp parse_integer(value) do
    case Integer.parse(to_string(value)) do
      {parsed, ""} -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  defp stringify_map(values, keys) when is_map(values) and is_list(keys) do
    keys
    |> Enum.map(fn key ->
      value = Map.get(values, key)
      {Atom.to_string(key), stringify_value(value)}
    end)
    |> Map.new()
  end

  defp stringify_value(value) when is_integer(value), do: Integer.to_string(value)

  defp stringify_value(value) when is_float(value),
    do: :erlang.float_to_binary(value, decimals: 2)

  defp stringify_value(value) when is_binary(value), do: value
  defp stringify_value(value), do: to_string(value)

  defp selected_step(socket) do
    case socket.assigns.selected_step do
      step when is_integer(step) and step > 0 -> {:ok, step}
      _ -> {:error, :invalid_selected_step}
    end
  end

  defp active_trig_count(%Pattern{} = pattern) do
    map_size(pattern.trigs)
  end

  defp active_trig_count(_pattern), do: 0

  defp randomize_pattern_steps(%Pattern{} = pattern, active_step_probability)
       when is_integer(active_step_probability) do
    steps = Enum.to_list(1..pattern.length)
    probability = active_step_probability / 100.0

    active_steps =
      steps
      |> Enum.filter(fn _step -> :rand.uniform() <= probability end)
      |> ensure_non_empty_step_selection(steps)

    trigs =
      Enum.into(active_steps, %{}, fn step ->
        {step, random_trig_overrides()}
      end)

    %Pattern{pattern | trigs: trigs}
  end

  defp ensure_non_empty_step_selection([], steps), do: [Enum.random(steps)]
  defp ensure_non_empty_step_selection(active_steps, _steps), do: active_steps

  defp random_trig_overrides do
    %{
      note: Enum.random(1..4),
      microtiming: Enum.random(-200..200)
    }
  end

  defp param_keys, do: @param_keys
end
