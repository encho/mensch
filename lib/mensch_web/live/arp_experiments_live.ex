defmodule MenschWeb.ArpExperimentsLive do
  use MenschWeb, :live_view

  alias Mensch.ArpSequencer
  alias Mensch.ArpSequencer.Pattern
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Machines.ArpSeq
  alias Mensch.Player
  alias MenschWeb.ArpSequencerComponents

  @param_keys [:note, :microtiming]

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
     |> assign(:error_message, nil)
     |> assign_editor_forms()}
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
  def handle_event("play_arp_seq", _params, socket) do
    machine_input =
      socket.assigns.arp_render_context_inputs
      |> Map.put(:sequencer, ArpSequencer.to_machine_input(socket.assigns.pattern))

    case ArpSeq.build_performance(machine_input) do
      {:ok, performance, diagnostics} ->
        case Player.play(performance) do
          :ok ->
            {:noreply,
             socket
             |> assign(:last_performance_debug, %{
               performance: performance,
               diagnostics: diagnostics
             })
             |> put_flash(:info, "ArpSeq playback started")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Playback failed: #{inspect(reason)}")}
        end

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "ArpSeq build failed: #{inspect(reason)}")}
    end
  end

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
          subtitle="Prototype an ARP sequencer pattern editor and inspect the generated machine input."
        />

        <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
          <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
            ArpSeq Render Inputs (Protocol Shape)
          </h2>

          <div class="mb-2 grid grid-cols-1 gap-2 md:grid-cols-4">
            <div class="rounded-sm border border-zinc-700/70 bg-black/30 px-2 py-1.5">
              <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">Chord</p>
              <p id="arp-machine-input-chord" class="font-mono text-xs text-zinc-100">
                {ChordSpec.symbol_label(@arp_render_context_inputs.chord_spec)}
              </p>
            </div>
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
          </div>

          <pre
            id="arp-machine-input-printout"
            class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/40 p-3 font-mono text-[11px] text-zinc-200"
          >{inspect(canonical_render_inputs(@arp_render_context_inputs, @pattern), pretty: true, limit: :infinity)}</pre>
        </div>

        <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
          <div class="mb-3 rounded-sm border border-zinc-700/70 bg-black/30 px-3 py-2">
            <p class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
              Pattern Status
            </p>
            <p id="arp-pattern-summary" class="font-mono text-xs text-zinc-100">
              {active_trig_count(@pattern)} active trig(s), length {@pattern.length}
            </p>
          </div>

          <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
            Sequencer Steps
          </h2>
          <ArpSequencerComponents.step_grid pattern={@pattern} selected_step={@selected_step} />
        </div>

        <div class="grid grid-cols-1 gap-3 lg:grid-cols-2">
          <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
            <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
              Pattern Defaults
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
              Selected Step {@selected_step}
            </h2>

            <p class="mb-2 font-mono text-[11px] text-zinc-300">
              Status: {if Pattern.active_step?(@pattern, @selected_step), do: "active", else: "rest"}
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
                  <tr :for={key <- param_keys()} class="border-b border-zinc-700/40 last:border-b-0">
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

        <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
          <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
            Generated Sequencer Data Structure
          </h2>

          <pre
            id="arp-pattern-printout"
            class="overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/40 p-3 font-mono text-[11px] text-zinc-200"
          >{inspect(ArpSequencer.to_machine_input(@pattern), pretty: true, limit: :infinity)}</pre>
        </div>

        <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
          <div class="flex flex-wrap items-center justify-between gap-2">
            <button
              id="arp-play-button"
              type="button"
              phx-click="play_arp_seq"
              class="rounded-sm border border-emerald-500/80 bg-emerald-900/20 px-3 py-1.5 font-mono text-xs text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
            >
              Play ArpSeq
            </button>

            <span class="font-mono text-[11px] text-zinc-400">
              Output lane constants: velocity 100, pressure 100, bend 0, slide 0
            </span>
          </div>

          <pre
            :if={@last_performance_debug}
            id="arp-performance-debug-printout"
            class="mt-3 overflow-x-auto rounded-sm border border-zinc-700/70 bg-black/40 p-3 font-mono text-[11px] text-zinc-200"
          >{inspect(@last_performance_debug, pretty: true, limit: :infinity)}</pre>
        </div>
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
      frame_mbeats: 125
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

  defp canonical_render_inputs(arp_render_context_inputs, %Pattern{} = pattern)
       when is_map(arp_render_context_inputs) do
    sequencer = ArpSequencer.to_machine_input(pattern)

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

  defp parse_positive_integer(value) do
    with {:ok, parsed} <- parse_integer(value),
         true <- parsed > 0 do
      {:ok, parsed}
    else
      _ -> {:error, :invalid_integer}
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

  defp param_keys, do: @param_keys
end
