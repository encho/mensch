defmodule MenschWeb.ArpSequencerComponents do
  @moduledoc """
  UI components for editing and visualizing ARP sequencer patterns.
  """

  use Phoenix.Component

  alias Mensch.ArpSequencer.Pattern

  attr :pattern, :map, required: true
  attr :selected_step, :integer, required: true

  def step_grid(assigns) do
    ~H"""
    <div id="arp-sequencer-step-grid" class="grid grid-cols-8 gap-1 md:grid-cols-16">
      <button
        :for={step <- Enum.to_list(1..@pattern.length)}
        id={"arp-step-#{step}"}
        type="button"
        phx-click="toggle_step_trig"
        phx-value-step={step}
        class={step_button_class(@pattern, @selected_step, step)}
      >
        <span class="font-mono text-[10px]">{step}</span>
      </button>
    </div>
    """
  end

  defp step_button_class(pattern, selected_step, step) do
    active? = Pattern.active_step?(pattern, step)
    selected? = selected_step == step

    [
      "h-10 rounded-sm border font-mono text-xs transition-colors duration-150",
      if(active?,
        do: "border-emerald-500 bg-emerald-900/35 text-emerald-100",
        else: "border-zinc-700 bg-zinc-900/70 text-zinc-300"
      ),
      if(selected?, do: "ring-2 ring-cyan-400", else: "")
    ]
  end
end
