defmodule MenschWeb.ChordMatrix.GroupLive.Components do
  use MenschWeb, :html

  alias Mensch.PerformanceAssembler
  alias MenschWeb.ChordMatrix.GroupLive.NoteMatrix

  attr :id, :string, default: nil
  attr :type, :string, default: "button"
  attr :class, :string, default: nil
  attr :disabled, :boolean, default: false
  attr :rest, :global
  slot :inner_block, required: true

  def subtle_action_button(assigns) do
    ~H"""
    <button
      id={@id}
      type={@type}
      disabled={@disabled}
      class={[
        "rounded-sm border border-zinc-600/80 bg-transparent px-3 py-1.5 font-mono text-xs text-zinc-300 transition-colors duration-150 hover:border-zinc-400 hover:bg-zinc-900/45 hover:text-zinc-100 active:bg-zinc-900/65 disabled:opacity-60 disabled:cursor-not-allowed",
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </button>
    """
  end

  attr :id, :string, default: nil
  attr :navigate, :string, default: nil
  attr :class, :string, default: nil
  attr :rest, :global
  slot :inner_block, required: true

  def subtle_action_link(assigns) do
    ~H"""
    <.link
      id={@id}
      navigate={@navigate}
      class={[
        "inline-flex items-center gap-2 rounded-sm border border-zinc-600/80 bg-transparent px-3 py-1.5 font-mono text-xs text-zinc-300 transition-colors duration-150 hover:border-zinc-400 hover:bg-zinc-900/45 hover:text-zinc-100 active:bg-zinc-900/65",
        @class
      ]}
      {@rest}
    >
      {render_slot(@inner_block)}
    </.link>
    """
  end

  attr :id, :string, default: nil
  attr :type, :string, default: "button"
  attr :class, :string, default: nil
  attr :rest, :global

  def small_white_table_button(assigns) do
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
  attr :active_preset_name, :string, default: "No Active Preset"
  attr :active_preset_id, :string, default: nil

  def note_matrix_keyboard_overview(assigns) do
    ~H"""
    <% rows = piano_roll_rows(@note_matrix) %>
    <% note_legend = piano_roll_note_legend(@note_matrix) %>

    <div
      id="group-note-matrix-overview"
      class="space-y-2"
    >
      <div class="flex items-center justify-between gap-2">
        <.heading3>
          {@active_preset_name}
        </.heading3>

        <.subtle_action_button
          :if={@active_preset_id}
          type="button"
          phx-click="open_edit_group_preset_modal"
          phx-value-preset_id={@active_preset_id}
          class="shrink-0"
        >
          <.icon name="hero-pencil-square" class="size-3" /> Edit Preset
        </.subtle_action_button>

        <.subtle_action_button
          :if={is_nil(@active_preset_id)}
          type="button"
          disabled
          class="shrink-0"
        >
          <.icon name="hero-pencil-square" class="size-3" /> Edit Preset
        </.subtle_action_button>
      </div>

      <div
        id="group-note-matrix-scroll"
        class="relative mt-2 rounded-sm border border-zinc-700/70"
      >
        <span class="pointer-events-none absolute bottom-1 right-1 z-30 font-mono text-[9px] uppercase tracking-wide text-zinc-500">
          MPE Piano Roll (A0-C8)
        </span>

        <div class="pointer-events-none absolute right-1.5 top-1.5 z-40 flex max-w-[70%] flex-wrap items-center justify-end gap-1.5">
          <p :if={@note_matrix == []} class="font-mono text-[10px] text-zinc-500">
            Play a pad to draw notes
          </p>
          <div
            :for={entry <- note_legend}
            class="inline-flex items-center gap-1 rounded-sm border border-zinc-700/80 bg-zinc-900/85 px-1.5 py-0.5"
          >
            <span
              class="inline-block h-2.5 w-2.5 rounded-[2px] border border-zinc-500/80"
              style={"background-color: #{entry.color};"}
            ></span>
            <span class="font-mono text-[9px] text-zinc-300">{entry.label}</span>
          </div>
        </div>

        <div class="flex items-stretch gap-2 bg-zinc-900/70 p-1.5">
          <div class="w-16 shrink-0 rounded-sm border border-zinc-700/70 bg-zinc-950/70 py-1.5">
            <div
              :for={row <- rows}
              data-piano-roll-row="true"
              data-midi={row.midi_note}
              class={[
                "relative flex h-[4.8px] items-center border-b border-zinc-700/40 px-1 last:border-0",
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
            <span
              :if={piano_roll_chord_name(@keyboard_source)}
              class="pointer-events-none absolute left-1 top-1 z-20 inline-flex items-center font-mono text-lg font-bold leading-none tracking-tight text-zinc-400"
            >
              {piano_roll_chord_name(@keyboard_source)}
            </span>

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
                "relative z-10 flex h-[4.8px] items-center border-b border-zinc-700/50 last:border-0",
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
                viewBox={"0 0 600 #{NoteMatrix.mpe_chart_height()}"}
                preserveAspectRatio="none"
                class="h-[50.4px] w-full flex-1 bg-zinc-950/70"
              >
                <line
                  :for={x <- @chart_grid.subbeat_xs}
                  x1={x}
                  y1="0"
                  x2={x}
                  y2={NoteMatrix.mpe_chart_height()}
                  stroke="var(--ui-chart-x-gridline-color)"
                  stroke-opacity="var(--ui-chart-x-gridline-opacity)"
                  stroke-width="var(--ui-chart-x-gridline-width)"
                />
                <line
                  :for={x <- @chart_grid.beat_xs}
                  x1={x}
                  y1="0"
                  x2={x}
                  y2={NoteMatrix.mpe_chart_height()}
                  stroke="var(--ui-chart-x-beat-gridline-color)"
                  stroke-opacity="var(--ui-chart-x-beat-gridline-opacity)"
                  stroke-width="var(--ui-chart-x-beat-gridline-width)"
                />
                <line
                  :for={x <- @chart_grid.bar_xs}
                  x1={x}
                  y1="0"
                  x2={x}
                  y2={NoteMatrix.mpe_chart_height()}
                  stroke="var(--ui-chart-x-bar-gridline-color)"
                  stroke-opacity="var(--ui-chart-x-bar-gridline-opacity)"
                  stroke-width="var(--ui-chart-x-bar-gridline-width)"
                />

                <line
                  :if={label == "Bend"}
                  x1="0"
                  y1={NoteMatrix.mpe_chart_height() / 2}
                  x2="600"
                  y2={NoteMatrix.mpe_chart_height() / 2}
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
    |> Enum.filter(fn row ->
      is_list(Map.get(row, :segments)) and Map.get(row, :segments) != []
    end)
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

  defp piano_roll_white_key?(midi_note) when is_integer(midi_note),
    do: not piano_roll_black_key?(midi_note)

  defp piano_roll_white_key?(_), do: false

  defp piano_roll_black_key?(midi_note) when is_integer(midi_note),
    do: rem(midi_note, 12) in [1, 3, 6, 8, 10]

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
end
