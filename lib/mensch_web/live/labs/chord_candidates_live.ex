defmodule MenschWeb.Labs.ChordCandidatesLive do
  @moduledoc """
  Candidate explorer for chord voicings.

  Users define harmonic identity, generate candidates, browse them on a keyboard,
  and audition the selected candidate over MIDI.
  """

  use MenschWeb, :live_view

  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.ChordSpec.ForeignBass
  alias Mensch.Harmony.ChordSpec.HarmonicIdentity
  alias Mensch.Harmony.ChordSpec.Voicing
  alias Mensch.Harmony.Resolver
  alias Mensch.Optimization.CandidateGenerator
  alias MenschWeb.FullPianoKeyboard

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

  @qualities [
    :maj,
    :min,
    :maj6,
    :maj7,
    :min7,
    :dom7,
    :sus2,
    :sus4,
    :add9,
    :maj9,
    :min9,
    :dom9,
    :maj11,
    :min11,
    :dom13,
    :six_nine,
    :min6,
    :dim,
    :half_dim,
    :dim7,
    :aug,
    :min7_add11,
    :min_maj7,
    :maj7_sharp5
  ]

  @quality_tiles [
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

  @pitch_class_from_param Map.new(@pitch_classes, fn pc -> {Atom.to_string(pc), pc} end)
  @quality_from_param Map.new(@qualities, fn quality -> {Atom.to_string(quality), quality} end)

  @impl true
  def mount(_params, _session, socket) do
    values = default_values()

    socket =
      socket
      |> assign(:midi_status, Mensch.Midi.Connection.status())
      |> assign(:values, values)
      |> assign(:form, to_form(values, as: :chord))
      |> assign(:candidate_specs, [])
      |> assign(:selected_candidate_index, nil)
      |> assign(:selected_result, nil)
      |> assign(:keyboard_keys, FullPianoKeyboard.key_maps())
      |> assign(:keyboard_degree_labels, %{})
      |> assign(:preview_note_channels, [])
      |> assign(:preview_stop_ref, nil)
      |> assign(:error_message, nil)

    {:ok, socket}
  end

  @impl true
  def handle_event("set_root_pitch_class", %{"pitch_class" => root}, socket) do
    values =
      if Map.has_key?(@pitch_class_from_param, root) do
        Map.put(socket.assigns.values, "root", root)
      else
        socket.assigns.values
      end

    {:noreply, assign_form_values(socket, values)}
  end

  @impl true
  def handle_event("set_quality", %{"quality" => quality}, socket) do
    values =
      if Map.has_key?(@quality_from_param, quality) do
        Map.put(socket.assigns.values, "quality", quality)
      else
        socket.assigns.values
      end

    {:noreply, assign_form_values(socket, values)}
  end

  @impl true
  def handle_event("set_foreign_bass_pitch_class", %{"pitch_class" => pitch_class}, socket) do
    values =
      cond do
        pitch_class in ["", nil] ->
          Map.put(socket.assigns.values, "foreign_bass_pitch_class", "")

        Map.has_key?(@pitch_class_from_param, pitch_class) ->
          Map.put(socket.assigns.values, "foreign_bass_pitch_class", pitch_class)

        true ->
          socket.assigns.values
      end

    {:noreply, assign_form_values(socket, values)}
  end

  @impl true
  def handle_event("generate_candidates", _params, socket) do
    case parse_base_spec(socket.assigns.values) do
      {:ok, spec} ->
        candidates = build_candidates(spec)

        socket =
          socket
          |> assign(:candidate_specs, candidates)
          |> assign(:selected_candidate_index, 0)
          |> assign(:error_message, nil)
          |> assign_selected_candidate_result()

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, assign(socket, :error_message, reason)}
    end
  end

  @impl true
  def handle_event("select_candidate", %{"index" => index_value}, socket) do
    case Integer.parse(to_string(index_value)) do
      {index, ""} when index >= 0 and index < length(socket.assigns.candidate_specs) ->
        {:noreply,
         socket
         |> assign(:selected_candidate_index, index)
         |> assign(:error_message, nil)
         |> assign_selected_candidate_result()}

      _ ->
        {:noreply, put_flash(socket, :error, "Invalid candidate selection")}
    end
  end

  @impl true
  def handle_event("play_selected_chord", _params, socket) do
    notes =
      case socket.assigns.selected_result do
        %{final_notes: final_notes} when is_list(final_notes) -> final_notes
        _ -> []
      end

    play_notes_for_3s(socket, notes)
  end

  @impl true
  def handle_event("reconnect_midi", _params, socket) do
    {:noreply, assign(socket, :midi_status, Mensch.Midi.Connection.reconnect())}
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
    assigns =
      assigns
      |> assign(:selected_root_keyboard_key, selected_root_keyboard_key(assigns.values))
      |> assign(
        :selected_foreign_bass_keyboard_key,
        selected_foreign_bass_keyboard_key(assigns.values)
      )

    ~H"""
    <Layouts.app flash={@flash} midi_status={@midi_status} nav_active={:chord_candidates}>
      <section class="mx-auto w-full max-w-7xl space-y-4">
        <.page_heading
          title="Chord Candidates"
          subtitle="Define harmonic identity, generate candidate chord specs, and audition each candidate."
        />

        <div class="grid gap-4 lg:grid-cols-3">
          <div class="ui-radius-table space-y-3 border border-zinc-700/60 bg-black/30 p-4">
            <div class="space-y-2 rounded-md border border-zinc-700/70 bg-zinc-950/60 p-3">
              <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">
                Harmonic Identity
              </h3>
              <p class="font-mono text-[11px] text-zinc-300">{identity_summary(@values)}</p>
            </div>

            <MenschWeb.PitchClassKeyboard.mini
              id="candidate-root-pitch-class-keyboard"
              label="Root"
              event="set_root_pitch_class"
              selected_key={@selected_root_keyboard_key}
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
                    :for={tile <- quality_tiles()}
                    type="button"
                    phx-click="set_quality"
                    phx-value-quality={tile.value}
                    class={[
                      "h-9 rounded-md border font-mono text-[10px] font-semibold transition-colors duration-150",
                      tile.position,
                      @values["quality"] == tile.value &&
                        "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                      @values["quality"] != tile.value &&
                        "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                    ]}
                    title={tile.value}
                  >
                    {tile.label}
                  </button>
                </div>
              </div>
            </div>

            <MenschWeb.PitchClassKeyboard.mini
              id="candidate-foreign-bass-pitch-class-keyboard"
              label="Foreign Bass Pitch"
              event="set_foreign_bass_pitch_class"
              selected_key={@selected_foreign_bass_keyboard_key}
              selected_key_color="#ff4d6d"
              header_action={true}
              header_action_label="No Foreign Bass"
              header_action_value=""
              clear_label="No Foreign Bass"
            />

            <button
              type="button"
              phx-click="generate_candidates"
              class="ui-radius-btn w-full border border-emerald-400/70 bg-emerald-700/30 px-3 py-2 font-mono text-xs font-semibold uppercase tracking-wide text-emerald-100 transition-colors duration-150 hover:bg-emerald-600/40"
            >
              Generate Candidates
            </button>
          </div>

          <div class="ui-radius-table border border-zinc-700/60 bg-black/30 p-4 lg:col-span-2">
            <div class="mb-3 flex items-center justify-between">
              <h2 class="font-mono text-sm text-zinc-200">Selected Candidate Keyboard</h2>
              <button
                type="button"
                phx-click="play_selected_chord"
                disabled={selected_final_notes(@selected_result) == []}
                class={[
                  "rounded-sm border px-3 py-1 font-mono text-[11px] font-semibold transition-colors duration-150",
                  selected_final_notes(@selected_result) == [] &&
                    "cursor-not-allowed border-zinc-800 bg-zinc-950/70 text-zinc-600 opacity-50",
                  selected_final_notes(@selected_result) != [] &&
                    "border-emerald-300 bg-emerald-400/20 text-emerald-100 hover:bg-emerald-400/30"
                ]}
              >
                Play 3s
              </button>
            </div>

            <FullPianoKeyboard.keyboard
              id="candidate-keyboard"
              keys={@keyboard_keys}
              bottom_labels={@keyboard_degree_labels}
            />

            <div class="mt-3 flex flex-wrap items-center gap-4 font-mono text-[11px] text-zinc-300">
              <span class="inline-flex items-center gap-1.5">
                <span class="inline-block size-2 rounded-full bg-[#ff7a1a]"></span>
                Resolved chord tones
              </span>
              <span class="inline-flex items-center gap-1.5">
                <span class="inline-block size-2 rounded-full bg-[#75b8ff]"></span> After inversion
              </span>
              <span class="inline-flex items-center gap-1.5">
                <span class="inline-block size-2 rounded-full bg-[#2fd5c8]"></span> After voicing
              </span>
              <span class="inline-flex items-center gap-1.5">
                <span class="inline-block size-2 rounded-sm bg-[#9bf25a]"></span>
                Final notes key highlight
              </span>
              <span class="inline-flex items-center gap-1.5">
                <span class="inline-block size-2 rounded-sm bg-[#ff4d6d]"></span>
                Foreign bass key highlight
              </span>
            </div>
          </div>
        </div>

        <div
          :if={@error_message}
          class="ui-radius-btn border border-red-400/60 bg-red-500/10 p-3 font-mono text-xs text-red-100"
        >
          {@error_message}
        </div>

        <div
          :if={@candidate_specs != []}
          class="ui-radius-table overflow-x-auto border border-zinc-700/60 bg-black/30"
        >
          <div class="flex items-center justify-between border-b border-zinc-700/70 px-3 py-2">
            <span class="font-mono text-[11px] uppercase tracking-wide text-zinc-400">Candidate ChordSpecs</span>
            <span class="font-mono text-[11px] text-zinc-300">{length(@candidate_specs)} candidates</span>
          </div>
          <table class="w-full text-left font-mono text-xs text-zinc-200">
            <thead>
              <tr class="border-b border-zinc-700/70 text-zinc-400">
                <th class="px-3 py-2 font-normal">#</th>
                <th class="px-3 py-2 font-normal">Symbol</th>
                <th class="px-3 py-2 font-normal">Inv</th>
                <th class="px-3 py-2 font-normal">Oct</th>
                <th class="px-3 py-2 font-normal">Voicing</th>
                <th class="px-3 py-2 font-normal">Mode</th>
                <th class="px-3 py-2 font-normal">Doubling</th>
                <th class="px-3 py-2 font-normal">Voice Count</th>
                <th class="px-3 py-2 font-normal">MIDI Notes</th>
                <th class="px-3 py-2 font-normal">Named Notes</th>
                <th class="px-3 py-2 font-normal">Browse</th>
              </tr>
            </thead>
            <tbody>
              <tr
                :for={{candidate, index} <- Enum.with_index(@candidate_specs)}
                class={[
                  "border-b border-zinc-700/40 last:border-b-0",
                  @selected_candidate_index == index && "bg-emerald-500/10"
                ]}
              >
                <td class="px-3 py-2 text-zinc-400">{index + 1}</td>
                <td class="px-3 py-2 text-zinc-100">{candidate.symbol}</td>
                <td class="px-3 py-2">{candidate.inversion}</td>
                <td class="px-3 py-2">{candidate.octave}</td>
                <td class="px-3 py-2">{candidate.voicing_type}</td>
                <td class="px-3 py-2">{candidate.inversion_resolution_mode}</td>
                <td class="px-3 py-2">{candidate.doubling}</td>
                <td class="px-3 py-2">{candidate_voice_count(candidate.voice_count)}</td>
                <td class="px-3 py-2">{join_integers(candidate.final_notes)}</td>
                <td class="px-3 py-2">{join_named_notes(candidate.final_notes)}</td>
                <td class="px-3 py-2">
                  <button
                    type="button"
                    phx-click="select_candidate"
                    phx-value-index={index}
                    class={[
                      "rounded-sm border px-2 py-1 font-mono text-[10px] transition-colors duration-150",
                      @selected_candidate_index == index &&
                        "border-emerald-300 bg-emerald-400/25 text-emerald-100",
                      @selected_candidate_index != index &&
                        "border-zinc-700 bg-zinc-900/80 text-zinc-200 hover:border-zinc-500"
                    ]}
                  >
                    View
                  </button>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>
    </Layouts.app>
    """
  end

  defp assign_form_values(socket, values) do
    socket
    |> assign(:values, values)
    |> assign(:form, to_form(values, as: :chord))
  end

  defp parse_base_spec(values) do
    with {:ok, root} <- parse_pitch_class(values["root"]),
         {:ok, quality} <- parse_quality(values["quality"]),
         {:ok, bass_pitch_class} <-
           parse_foreign_bass_pitch_class(values["foreign_bass_pitch_class"]) do
      voicing = %Voicing{
        type: :close,
        inversion_resolution_mode: :per_step_centered,
        center_note: 60,
        range_min: nil,
        range_max: nil,
        voice_count: nil,
        doubling: :auto
      }

      foreign_bass =
        if not is_nil(bass_pitch_class) do
          %ForeignBass{mode: :relative, octave: 0}
        else
          nil
        end

      attrs = %{
        harmonic_identity: %HarmonicIdentity{
          root: root,
          quality: quality,
          foreign_bass: bass_pitch_class
        },
        octave: 3,
        inversion: 0,
        voicing: voicing,
        foreign_bass: foreign_bass
      }

      {:ok, ChordSpec.new!(attrs)}
    end
  rescue
    error in [ArgumentError] -> {:error, Exception.message(error)}
  end

  defp build_candidates(%ChordSpec{} = spec) do
    original = candidate_from_spec(spec)

    generated =
      CandidateGenerator.generate(spec, max_candidates: 48)
      |> Enum.reject(&(&1.chord_spec == spec))

    [original | generated]
  end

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

  defp parse_pitch_class(nil), do: {:error, "root is required"}

  defp parse_pitch_class(value) when is_binary(value) do
    case Map.get(@pitch_class_from_param, value) do
      nil -> {:error, "invalid root pitch class"}
      pitch_class -> {:ok, pitch_class}
    end
  end

  defp parse_quality(nil), do: {:error, "quality is required"}

  defp parse_quality(value) when is_binary(value) do
    case Map.get(@quality_from_param, value) do
      nil -> {:error, "invalid quality"}
      quality -> {:ok, quality}
    end
  end

  defp parse_foreign_bass_pitch_class(""), do: {:ok, nil}
  defp parse_foreign_bass_pitch_class(nil), do: {:ok, nil}
  defp parse_foreign_bass_pitch_class(value), do: parse_pitch_class(value)

  defp selected_root_keyboard_key(values) when is_map(values) do
    values
    |> Map.get("root")
    |> keyboard_root_from_param()
    |> case do
      nil -> "c"
      root -> root
    end
  end

  defp selected_foreign_bass_keyboard_key(values) when is_map(values) do
    values
    |> Map.get("foreign_bass_pitch_class")
    |> keyboard_root_from_param()
  end

  defp keyboard_root_from_param(root_param) when is_binary(root_param) do
    case Map.get(@pitch_class_from_param, root_param) do
      nil ->
        nil

      pitch_class ->
        pitch_class
        |> ChordSpec.pitch_class_to_semitone()
        |> keyboard_root_from_semitone()
    end
  end

  defp keyboard_root_from_param(_root_param), do: nil

  defp keyboard_root_from_semitone(0), do: "c"
  defp keyboard_root_from_semitone(1), do: "d_flat"
  defp keyboard_root_from_semitone(2), do: "d"
  defp keyboard_root_from_semitone(3), do: "e_flat"
  defp keyboard_root_from_semitone(4), do: "e"
  defp keyboard_root_from_semitone(5), do: "f"
  defp keyboard_root_from_semitone(6), do: "g_flat"
  defp keyboard_root_from_semitone(7), do: "g"
  defp keyboard_root_from_semitone(8), do: "a_flat"
  defp keyboard_root_from_semitone(9), do: "a"
  defp keyboard_root_from_semitone(10), do: "b_flat"
  defp keyboard_root_from_semitone(11), do: "b"
  defp keyboard_root_from_semitone(_), do: nil

  defp quality_tiles, do: @quality_tiles

  defp selected_final_notes(nil), do: []
  defp selected_final_notes(result), do: Map.get(result, :final_notes, [])

  defp candidate_voice_count(nil), do: "auto"
  defp candidate_voice_count(count) when is_integer(count), do: Integer.to_string(count)

  defp join_integers(notes), do: Enum.join(notes, ", ")

  defp join_named_notes(notes) do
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

  defp identity_summary(values) when is_map(values) do
    root =
      case parse_pitch_class(Map.get(values, "root")) do
        {:ok, parsed_root} -> parsed_root
        _ -> nil
      end

    root_label =
      case root do
        nil -> "?"
        parsed_root -> ChordSpec.root_label(parsed_root)
      end

    quality = Map.get(values, "quality", "?")

    slash_bass =
      case parse_foreign_bass_pitch_class(Map.get(values, "foreign_bass_pitch_class")) do
        {:ok, bass_pc}
        when is_atom(root) and is_atom(bass_pc) and not is_nil(bass_pc) and bass_pc != root ->
          "/" <> ChordSpec.root_label(bass_pc)

        _ ->
          ""
      end

    symbol = "#{root_label}#{quality}#{slash_bass}"
    "#{symbol} | Root #{root_label} | Quality #{quality}"
  end

  defp identity_summary(_values), do: "? | Root ? | Quality ?"

  defp default_values do
    %{
      "root" => "c",
      "quality" => "maj",
      "foreign_bass_pitch_class" => ""
    }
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
