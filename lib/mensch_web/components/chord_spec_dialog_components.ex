defmodule MenschWeb.ChordSpecDialogComponents do
  use MenschWeb, :html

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

  @spec quality_tiles() :: [map()]
  def quality_tiles, do: @quality_tiles

  @spec quality_values() :: MapSet.t(String.t())
  def quality_values do
    @quality_tiles
    |> Enum.map(& &1.value)
    |> MapSet.new()
  end

  attr :values, :map, required: true
  attr :root_event, :string, required: true
  attr :quality_event, :string, required: true
  attr :root_keyboard_id, :string, default: "chord-root-pitch-class-keyboard"
  attr :root_label, :string, default: "Root"

  def identity_controls(assigns) do
    ~H"""
    <div class="space-y-3">
      <MenschWeb.PitchClassKeyboard.mini
        id={@root_keyboard_id}
        label={@root_label}
        event={@root_event}
        selected_key={selected_root_keyboard_key(@values)}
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
              phx-click={@quality_event}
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
    </div>
    """
  end

  defp selected_root_keyboard_key(values) when is_map(values) do
    case Map.get(values, "root") do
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
end
