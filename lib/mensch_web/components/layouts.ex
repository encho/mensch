defmodule MenschWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use MenschWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://phoenix.hexdocs.pm/scopes.html)"

  attr :midi_status, :any,
    default: nil,
    doc: "current MIDI connection status, e.g. {:connected, name} or :disconnected"

  attr :nav_active, :atom,
    default: nil,
    doc:
      "active navbar destination (:chord_lab, :chord_candidates, :progression, :chord_matrix, :arp_experiments, :scale_lab, or :scale_chord_lab)"

  attr :bpm, :integer,
    default: nil,
    doc: "current global tempo (beats per minute), shared by every chord"

  slot :navbar_center,
    required: false,
    doc: "optional centered navbar content, e.g. page transport controls"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="border-b border-white/15 px-4 sm:px-6 lg:px-8">
      <div class="grid w-full grid-cols-[auto_1fr_auto] items-center gap-3 py-3">
        <div class="flex items-center gap-3">
          <a href="/" class="flex items-center gap-1.5">
            <img src={~p"/images/logo.svg"} width="20" />
            <span class="text-base font-bold text-white">mensch:maschine</span>
          </a>
        </div>
        <div class="flex items-center justify-center">{render_slot(@navbar_center)}</div>
        <div class="flex items-center gap-3">
          <form
            :if={@bpm}
            phx-change="set_bpm"
            class="ui-radius-btn flex items-center gap-1.5 border border-white/20 px-3 py-1.5 text-xs uppercase tracking-wide text-white/70 focus-within:border-white/50"
            title="Global tempo"
          >
            <label for="global-bpm" class="text-white/40">BPM</label>
            <input
              type="number"
              name="bpm"
              id="global-bpm"
              min="1"
              value={@bpm}
              class="w-10 appearance-none border-0 bg-transparent p-0 text-right font-mono text-white focus:outline-none focus:ring-0 [&::-webkit-inner-spin-button]:appearance-none [&::-webkit-outer-spin-button]:appearance-none"
            />
          </form>
          <div class="ui-gap-control flex items-center">
            <form method="post" action={~p"/panic-stop"}>
              <input type="hidden" name="_csrf_token" value={Plug.CSRFProtection.get_csrf_token()} />
              <button
                type="submit"
                id="global-panic-stop"
                title="Emergency stop all notes"
                aria-label="Emergency stop all notes"
                class="ui-radius-btn relative flex size-9 items-center justify-center border border-rose-500/70 bg-rose-900/30 text-rose-100 transition-colors duration-150 hover:border-rose-300 hover:bg-rose-700/40"
              >
                <.icon name="hero-stop" class="size-4" />
              </button>
            </form>

            <.link
              navigate={~p"/chord-matrix"}
              title="Chord Matrix"
              aria-label="Chord Matrix"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :chord_matrix)
              ]}
            >
              <.icon name="hero-view-columns" class="size-4" />
            </.link>
            <.link
              navigate={~p"/chord-progressions"}
              title="Chord Progression Lab"
              aria-label="Chord Progression Lab"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :progression)
              ]}
            >
              <.icon name="hero-arrow-path-rounded-square" class="size-4" />
            </.link>
            <.link
              navigate={~p"/arp-experiments"}
              title="ARP Experiments"
              aria-label="ARP Experiments"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :arp_experiments)
              ]}
            >
              <.icon name="hero-adjustments-horizontal" class="size-4" />
            </.link>
            <.link
              navigate={~p"/chord-lab"}
              title="Chord Lab"
              aria-label="Chord Lab"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :chord_lab)
              ]}
            >
              <.icon name="hero-musical-note" class="size-4" />
            </.link>
            <.link
              navigate={~p"/chord-candidates"}
              title="Chord Candidates"
              aria-label="Chord Candidates"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :chord_candidates)
              ]}
            >
              <.icon name="hero-queue-list" class="size-4" />
            </.link>
            <.link
              navigate={~p"/scale-lab"}
              title="Scale Lab"
              aria-label="Scale Lab"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :scale_lab)
              ]}
            >
              <.icon name="hero-scale" class="size-4" />
            </.link>
            <.link
              navigate={~p"/scale-chord-lab"}
              title="Scale Chord Lab"
              aria-label="Scale Chord Lab"
              class={[
                "ui-radius-btn relative flex size-9 items-center justify-center border text-white/70 transition-colors duration-150",
                nav_button_class(@nav_active == :scale_chord_lab)
              ]}
            >
              <.icon name="hero-square-3-stack-3d" class="size-4" />
            </.link>
            <div :if={@midi_status} class="relative">
              <button
                type="button"
                id="midi-status-button"
                phx-click={JS.toggle(to: "#midi-popup", display: "flex")}
                title="Osmose connection"
                aria-label="Osmose connection"
                class="ui-radius-btn relative flex size-9 items-center justify-center border border-white/20 text-white/70 transition-colors duration-150 hover:border-white/40 hover:text-white"
              >
                <.icon name="hero-musical-note" class="size-4" />
                <span class={[
                  "absolute right-1 top-1 inline-block size-2 rounded-full ring-1 ring-black/60",
                  midi_status_dot_class(@midi_status)
                ]} />
              </button>

              <div
                id="midi-popup"
                phx-click-away={JS.hide(to: "#midi-popup")}
                class="absolute right-0 top-full z-10 mt-3 hidden w-64 flex-col gap-3 border border-white/15 bg-black p-4"
              >
                <div class="flex items-center gap-2">
                  <span class={[
                    "inline-block size-2 rounded-full",
                    midi_status_dot_class(@midi_status)
                  ]} />
                  <span class="font-mono text-sm text-white">
                    {midi_status_label(@midi_status)}
                  </span>
                </div>
                <button
                  type="button"
                  id="reconnect-midi"
                  phx-click="reconnect_midi"
                  class="ui-radius-btn border border-white/40 py-1.5 text-xs font-bold uppercase tracking-widest text-white transition-colors duration-150 hover:bg-white hover:text-black"
                >
                  Reconnect
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </header>

    <main class="px-4 py-8 sm:px-6 lg:px-8">
      <div class="w-full space-y-4">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  defp midi_status_dot_class({:connected, _name}), do: "bg-emerald-400"
  defp midi_status_dot_class(:disconnected), do: "bg-red-500"

  defp nav_button_class(true), do: "border-white/55 bg-white/12 text-white"
  defp nav_button_class(false), do: "border-white/20 hover:border-white/40 hover:text-white"

  defp midi_status_label({:connected, name}), do: "Connected: #{name}"
  defp midi_status_label(:disconnected), do: "Disconnected"

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end
end
