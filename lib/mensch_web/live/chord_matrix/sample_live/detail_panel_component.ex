defmodule MenschWeb.ChordMatrix.SampleLive.DetailPanelComponent do
  use MenschWeb, :live_component

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-4 bg-zinc-950/75 py-4">
      <div id="note-matrix">
        <div class="ui-chart-title flex items-center justify-between gap-3 border-b border-zinc-700/60 py-1.5">
          <div class="text-[11px] uppercase tracking-wide text-zinc-400">Note matrix</div>
          <div class="flex items-center gap-3 font-mono text-[10px] text-zinc-500">
            <span>Focus: {@selected_note_label}</span>
            <button
              :if={not is_nil(@selected_note_key)}
              type="button"
              phx-click="clear_note_focus"
              class="ui-radius-btn border border-zinc-600 px-2 py-0.5 text-[10px] uppercase tracking-wide text-zinc-300 transition-colors duration-150 hover:border-[#2fd5c8] hover:text-[#a6f6ef]"
            >
              Clear
            </button>
          </div>
        </div>
        <div class="relative py-2">
          <div
            :for={x <- @note_matrix_grid.subbeat_pcts}
            class="pointer-events-none absolute inset-y-0 z-0 w-px bg-zinc-700/30"
            style={"left: #{x}%;"}
          >
          </div>
          <div
            :for={x <- @note_matrix_grid.beat_pcts}
            class="pointer-events-none absolute inset-y-0 z-0 w-px bg-zinc-500/40"
            style={"left: #{x}%;"}
          >
          </div>
          <div
            :for={x <- @note_matrix_grid.bar_pcts}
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
              :for={segment <- Map.get(row, :segments, [])}
              phx-click="toggle_note_focus"
              phx-value-note={to_string(segment.midi_note)}
              phx-value-channel={to_string(segment.channel)}
              title={
                "on velocity #{Map.get(segment, :note_on_velocity, 0)} · off velocity #{Map.get(segment, :note_off_velocity, 0)}"
              }
              class={[
                "absolute inset-y-0 z-20 cursor-pointer transition-opacity duration-150",
                segment.active && "opacity-100",
                !segment.active && "opacity-70"
              ]}
              style={segment.style}
            >
              <span
                class="pointer-events-none absolute -top-5 left-0 z-30 flex size-5 -translate-x-1/2 items-center justify-center rounded-full border border-white/30 text-[6px] font-bold text-white"
                style={
                  Map.get(
                    segment,
                    :note_on_marker_style,
                    "background-color: rgba(255, 255, 255, 0.35);"
                  )
                }
              >
                <span class="block leading-none">{Map.get(segment, :note_on_velocity, 0)}</span>
              </span>
              <span
                class="pointer-events-none absolute -top-5 right-0 z-30 flex size-5 translate-x-1/2 items-center justify-center rounded-full border border-white/30 text-[6px] font-bold text-white"
                style={
                  Map.get(
                    segment,
                    :note_off_marker_style,
                    "background-color: rgba(255, 255, 255, 0.35);"
                  )
                }
              >
                <span class="block leading-none">{Map.get(segment, :note_off_velocity, 0)}</span>
              </span>
            </div>
            <span class={[
              "relative z-10 px-1 font-mono text-[5px] uppercase",
              (Enum.empty?(Map.get(row, :segments, [])) && "text-zinc-600") ||
                (Map.get(row, :has_active_segment, false) && "text-zinc-200") ||
                "text-zinc-500"
            ]}>
              {row.label}
            </span>
          </div>
        </div>
        <div class="flex justify-between px-3 pb-2 pt-1 font-mono text-[10px] text-zinc-500">
          <span>{@timeline_start_label}</span>
          <span>{@timeline_end_label}</span>
        </div>
      </div>

      <.chart title="Pressure" chart={@pressure_chart} grid={@chart_grid} axis={@pressure_axis} />
      <.chart
        title="Slide (Aftertouch)"
        chart={@slide_chart}
        grid={@chart_grid}
        axis={@slide_axis}
      />
      <.chart title="Bend (Vibrato)" chart={@bend_chart} grid={@chart_grid} axis={@bend_axis} />

      <div class="text-[11px] uppercase tracking-wide text-zinc-400">Rendered frames and curves</div>

      <div class="font-mono text-[11px] text-zinc-400">
        {@render_data.bpm} bpm · {elem(@render_data.time_signature, 0)}/{elem(
          @render_data.time_signature,
          1
        )} · {@render_data.granularity_ms}ms mbeats · {@render_data.duration_ms}ms · {length(
          @render_data.frames
        )} frames
      </div>

      <div id="debug-frames" class="ui-radius-table border border-zinc-700/60">
        <div class="flex items-center justify-between gap-3 border-b border-zinc-700/60 px-3 py-1.5 text-[11px] uppercase tracking-wide text-zinc-400">
          <span>All frames</span>
          <div class="flex items-center gap-3">
            <span class="text-[10px] uppercase tracking-wide text-zinc-500">Filtered by active chords</span>
            <form
              id="detail-debug-rows-filters-form"
              phx-change="set_debug_rows_filters"
              class="flex items-center gap-2 normal-case"
            >
              <label for="debug-on-filter" class="text-[10px] uppercase tracking-wide text-zinc-500">
                on
              </label>
              <select
                id="debug-on-filter"
                name="on_filter"
                class="ui-radius-btn border border-zinc-700 bg-zinc-950 px-2 py-0.5 text-[10px] text-zinc-300"
              >
                <option value="no_filter" selected={@debug_on_filter == :no_filter}>NoFilter</option>
                <option value="true" selected={@debug_on_filter == true}>True</option>
                <option value="false" selected={@debug_on_filter == false}>False</option>
              </select>

              <label for="debug-off-filter" class="text-[10px] uppercase tracking-wide text-zinc-500">
                off
              </label>
              <select
                id="debug-off-filter"
                name="off_filter"
                class="ui-radius-btn border border-zinc-700 bg-zinc-950 px-2 py-0.5 text-[10px] text-zinc-300"
              >
                <option value="no_filter" selected={@debug_off_filter == :no_filter}>NoFilter</option>
                <option value="true" selected={@debug_off_filter == true}>True</option>
                <option value="false" selected={@debug_off_filter == false}>False</option>
              </select>
            </form>
          </div>
        </div>
        <div class="max-h-144 overflow-y-auto">
          <table class="w-full text-left font-mono text-[11px]">
            <thead class="sticky top-0 bg-zinc-950">
              <tr class="border-b border-zinc-700/60 text-zinc-400">
                <th class="px-3 py-1.5 font-normal">ms</th>
                <th class="px-3 py-1.5 font-normal">chord id</th>
                <th class="px-3 py-1.5 font-normal">chord</th>
                <th class="px-3 py-1.5 font-normal">note</th>
                <th class="px-3 py-1.5 font-normal">ch</th>
                <th class="px-3 py-1.5 font-normal">on</th>
                <th class="px-3 py-1.5 font-normal">off</th>
                <th class="px-3 py-1.5 font-normal">on vel</th>
                <th class="px-3 py-1.5 font-normal">off vel</th>
                <th class="px-3 py-1.5 font-normal">pressure</th>
                <th class="px-3 py-1.5 font-normal">bend</th>
                <th class="px-3 py-1.5 font-normal">slide</th>
              </tr>
            </thead>
            <tbody>
              <tr
                :for={row <- @debug_rows}
                class="border-b border-zinc-800/70 text-zinc-300 last:border-0"
              >
                <td class="px-3 py-1.5">{row.at_ms}</td>
                <td class="px-3 py-1.5">
                  {if is_integer(row.chord_id), do: row.chord_id, else: "-"}
                </td>
                <td class="px-3 py-1.5 text-zinc-200">{row.chord_label}</td>
                <td class="px-3 py-1.5 text-zinc-100">
                  {Map.get(row, :note_label, "#{row.note_name}#{row.octave}")}
                </td>
                <td class="px-3 py-1.5">{row.channel}</td>
                <td class="px-3 py-1.5">{row.note_on}</td>
                <td class="px-3 py-1.5">{row.note_off}</td>
                <td class="px-3 py-1.5">{if row.note_on, do: row.note_on_velocity, else: "-"}</td>
                <td class="px-3 py-1.5">{if row.note_off, do: row.note_off_velocity, else: "-"}</td>
                <td class="px-3 py-1.5">{row.pressure}</td>
                <td class="px-3 py-1.5">{format_bend(row.bend)}</td>
                <td class="px-3 py-1.5">{row.slide}</td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :chart, :list, required: true
  attr :grid, :map, required: true
  attr :axis, :map, required: true

  defp chart(assigns) do
    ~H"""
    <div>
      <div class="ui-chart-title text-[11px] uppercase tracking-wide text-zinc-400">{@title}</div>
      <svg viewBox="0 0 600 120" class="w-full overflow-visible bg-zinc-950">
        <line
          :for={x <- @grid.subbeat_xs}
          x1={x}
          y1="0"
          x2={x}
          y2="120"
          stroke="var(--ui-chart-x-gridline-color)"
          stroke-opacity="var(--ui-chart-x-gridline-opacity)"
          stroke-width="var(--ui-chart-x-gridline-width)"
        />
        <line
          :for={x <- @grid.beat_xs}
          x1={x}
          y1="0"
          x2={x}
          y2="120"
          stroke="var(--ui-chart-x-beat-gridline-color)"
          stroke-opacity="var(--ui-chart-x-beat-gridline-opacity)"
          stroke-width="var(--ui-chart-x-beat-gridline-width)"
        />
        <line
          :for={x <- @grid.bar_xs}
          x1={x}
          y1="0"
          x2={x}
          y2="120"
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
          y2="120"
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
    120 - (value - min_v) / range * 120
  end

  defp format_bend(bend), do: Float.round(bend * 1.0, 5)
end
