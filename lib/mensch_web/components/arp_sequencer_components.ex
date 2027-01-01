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

  attr :id_prefix, :string, required: true
  attr :event_randomize_steps, :string, required: true
  attr :event_randomize_active_notes, :string, required: true
  attr :event_increase_active_notes_linearly, :string, required: true
  attr :event_randomize_active_microtiming, :string, required: true
  attr :event_reset_active_microtiming, :string, required: true
  attr :event_fill_all_steps, :string, required: true

  def convenience_buttons(assigns) do
    ~H"""
    <button
      id={"#{@id_prefix}-randomize-steps-button"}
      type="button"
      phx-click={@event_randomize_steps}
      class="rounded-sm border border-cyan-500/70 bg-cyan-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-cyan-100 transition-colors duration-150 hover:border-cyan-300"
    >
      Randomize Steps
    </button>

    <button
      id={"#{@id_prefix}-randomize-active-notes-button"}
      type="button"
      phx-click={@event_randomize_active_notes}
      class="rounded-sm border border-sky-500/70 bg-sky-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-sky-100 transition-colors duration-150 hover:border-sky-300"
    >
      Randomize Active Notes
    </button>

    <button
      id={"#{@id_prefix}-increase-active-notes-linearly-button"}
      type="button"
      phx-click={@event_increase_active_notes_linearly}
      class="rounded-sm border border-blue-500/70 bg-blue-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-blue-100 transition-colors duration-150 hover:border-blue-300"
    >
      Increase Active Notes Linearly
    </button>

    <button
      id={"#{@id_prefix}-randomize-active-microtiming-button"}
      type="button"
      phx-click={@event_randomize_active_microtiming}
      class="rounded-sm border border-fuchsia-500/70 bg-fuchsia-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-fuchsia-100 transition-colors duration-150 hover:border-fuchsia-300"
    >
      Randomize Active Microtiming
    </button>

    <button
      id={"#{@id_prefix}-reset-active-microtiming-button"}
      type="button"
      phx-click={@event_reset_active_microtiming}
      class="rounded-sm border border-amber-500/70 bg-amber-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-amber-100 transition-colors duration-150 hover:border-amber-300"
    >
      Reset Active Microtiming
    </button>

    <button
      id={"#{@id_prefix}-fill-all-steps-button"}
      type="button"
      phx-click={@event_fill_all_steps}
      class="rounded-sm border border-emerald-500/70 bg-emerald-900/20 px-2.5 py-1 font-mono text-[10px] uppercase tracking-wide text-emerald-100 transition-colors duration-150 hover:border-emerald-300"
    >
      Fill All Steps
    </button>
    """
  end

  attr :pattern, :map, required: true
  attr :selected_step, :integer, required: true
  attr :machine_settings_form, :any, required: true
  attr :randomizer_form, :any, required: true
  attr :defaults_form, :any, required: true
  attr :selected_trig_form, :any, required: true
  attr :selected_step_params, :map, required: true
  attr :trig_overrides, :map, required: true
  attr :param_keys, :list, required: true
  attr :modulation_form, :any, required: true
  attr :modulation_settings, :map, required: true

  def experiments_editor(assigns) do
    ~H"""
    <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
      <div class="mb-3 flex items-center justify-between gap-2">
        <div>
          <h2 class="font-mono text-xs uppercase tracking-wide text-zinc-300">
            ArpSeq Blueprint Editor
          </h2>
          <p id="arp-blueprint-id" class="mt-1 font-mono text-[11px] text-zinc-400">
            arp_seq__step_sequencer / ArpSeq_StepSequencer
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
          <form
            id="arp-machine-settings-form"
            phx-change="update_machine_settings"
            class="flex items-center gap-2"
          >
            <label class="font-mono text-[10px] text-zinc-300">
              sequencer_length
              <input
                type="number"
                min="1"
                step="1"
                name="machine_settings[sequencer_length]"
                value={@machine_settings_form[:sequencer_length].value}
                class="ml-1 w-20 rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
              />
            </label>
            <label class="font-mono text-[10px] text-zinc-300">
              note_length_mbeats
              <input
                type="number"
                min="1"
                step="1"
                name="machine_settings[note_length_mbeats]"
                value={@machine_settings_form[:note_length_mbeats].value}
                class="ml-1 w-24 rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
              />
            </label>
          </form>

          <form
            id="arp-modulation-form"
            phx-change="update_modulation_settings"
            class="flex items-center gap-2"
          >
            <label class="font-mono text-[10px] text-zinc-300">
              modulation_profile
              <select
                name="modulation[modulation_profile]"
                value={Map.get(@modulation_settings, "modulation_profile", "constant")}
                class="ml-1 w-40 rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
              >
                <option value="constant">constant</option>
                <option value="pulse_pressure">pulse_pressure</option>
                <option value="swell_envelope">swell_envelope</option>
                <option value="pulse_swell">pulse_swell</option>
                <option value="slide_saw_groove">slide_saw_groove</option>
                <option value="bend_vibrato">bend_vibrato</option>
                <option value="pressure_drop_slide_bloom">pressure_drop_slide_bloom</option>
                <option value="rise">rise</option>
                <option value="motion_stack">motion_stack</option>
              </select>
            </label>
          </form>

          <form
            id="arp-randomizer-form"
            phx-change="update_randomizer"
            class="flex items-center gap-2"
          >
            <label class="font-mono text-[10px] text-zinc-300">
              active_step_probability
              <input
                type="number"
                min="0"
                max="100"
                step="1"
                name="randomizer[active_step_probability]"
                value={@randomizer_form[:active_step_probability].value}
                class="ml-1 w-16 rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
              />
            </label>
          </form>

          <.convenience_buttons
            id_prefix="arp"
            event_randomize_steps="randomize_sequencer_steps"
            event_randomize_active_notes="randomize_active_step_notes"
            event_increase_active_notes_linearly="increase_active_step_notes_linearly"
            event_randomize_active_microtiming="randomize_active_step_microtiming"
            event_reset_active_microtiming="reset_active_step_microtiming"
            event_fill_all_steps="fill_all_sequencer_steps"
          />
        </div>
      </div>

      <.step_grid pattern={@pattern} selected_step={@selected_step} />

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

            <form id="arp-defaults-form" phx-change="update_defaults" class="space-y-2">
              <label class="block font-mono text-[11px] text-zinc-300">
                note
                <input
                  type="number"
                  min="1"
                  name="defaults[note]"
                  value={@defaults_form[:note].value}
                  class="mt-1 w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
                />
              </label>
              <label class="block font-mono text-[11px] text-zinc-300">
                microtiming_mbeats
                <input
                  type="number"
                  step="1"
                  name="defaults[microtiming]"
                  value={@defaults_form[:microtiming].value}
                  class="mt-1 w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
                />
              </label>
            </form>
          </div>

          <div class="rounded-sm border border-zinc-700/70 bg-zinc-950/45 p-3">
            <h2 class="mb-2 font-mono text-xs uppercase tracking-wide text-zinc-300">
              Selected Step {@selected_step} (Blueprint)
            </h2>

            <p class="mb-2 font-mono text-[11px] text-zinc-300">
              Status: {if Pattern.active_step?(@pattern, @selected_step), do: "active", else: "rest"}
            </p>

            <form id="arp-selected-trig-form" phx-change="update_selected_trig" class="space-y-2">
              <label class="block font-mono text-[11px] text-zinc-300">
                note
                <input
                  type="number"
                  min="1"
                  name="selected_trig[note]"
                  value={@selected_trig_form[:note].value}
                  class="mt-1 w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
                />
              </label>
              <label class="block font-mono text-[11px] text-zinc-300">
                microtiming_mbeats
                <input
                  type="number"
                  step="1"
                  name="selected_trig[microtiming]"
                  value={@selected_trig_form[:microtiming].value}
                  class="mt-1 w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 text-xs text-zinc-100"
                />
              </label>
            </form>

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
                  <tr :for={key <- @param_keys} class="border-b border-zinc-700/40 last:border-b-0">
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

      <div class="mt-3 rounded-sm border border-zinc-700/70 bg-black/25 p-3">
        <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
          Modulation Profile
        </h3>
        <p class="mt-1 font-mono text-[10px] text-zinc-400">
          All profile modulation terms are anchored to :note.
        </p>

        <.modulation_editor_fields
          input_prefix="modulation"
          profile={Map.get(@modulation_settings, "modulation_profile", "constant")}
          values={@modulation_settings}
        />
      </div>
    </div>
    """
  end

  attr :machine_settings, :map, required: true
  attr :id_prefix, :string, default: "group-edit-preset"
  attr :input_prefix, :string, default: "preset_edit[additional]"
  attr :max_steps, :integer, default: 64

  def group_preset_editor(assigns) do
    ~H"""
    <div id={"#{@id_prefix}-arp-seq-editor"} class="space-y-3">
      <p class="font-mono text-[10px] text-zinc-400">
        ArpSeq step sequencer controls
      </p>

      <div class="grid gap-2 md:grid-cols-4">
        <div class="space-y-1">
          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
            sequencer_length
          </label>
          <input
            type="number"
            min="1"
            max="64"
            name={input_name(@input_prefix, "length")}
            value={machine_value(@machine_settings, "length", "16")}
            class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
          />
        </div>

        <div class="space-y-1">
          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
            note_length_mbeats
          </label>
          <input
            type="number"
            min="1"
            max="10000"
            name={input_name(@input_prefix, "note_length_mbeats")}
            value={machine_value(@machine_settings, "note_length_mbeats", "250")}
            class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
          />
        </div>

        <div class="space-y-1">
          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
            default_note
          </label>
          <input
            type="number"
            min="1"
            max="64"
            name={input_name(@input_prefix, "default_note")}
            value={machine_value(@machine_settings, "default_note", "1")}
            class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
          />
        </div>

        <div class="space-y-1">
          <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
            default_microtiming_mbeats
          </label>
          <input
            type="number"
            min="-1000"
            max="1000"
            name={input_name(@input_prefix, "default_microtiming")}
            value={machine_value(@machine_settings, "default_microtiming", "0")}
            class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
          />
        </div>
      </div>

      <div class="rounded-sm border border-zinc-800 bg-zinc-950/60 p-2">
        <p class="mb-2 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
          Modulation Profile
        </p>

        <div class="grid gap-2 md:grid-cols-3">
          <div class="space-y-1">
            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
              modulation_profile
            </label>
            <select
              name={input_name(@input_prefix, "modulation_profile")}
              class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
            >
              <option
                :for={
                  profile <- [
                    "constant",
                    "pulse_pressure",
                    "swell_envelope",
                    "pulse_swell",
                    "slide_saw_groove",
                    "bend_vibrato",
                    "pressure_drop_slide_bloom",
                    "rise",
                    "motion_stack"
                  ]
                }
                value={profile}
                selected={
                  machine_value(@machine_settings, "modulation_profile", "constant") == profile
                }
              >
                {profile}
              </option>
            </select>
          </div>

          <div class="space-y-1">
            <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">
              modulation_schema_version
            </label>
            <input
              type="number"
              min="2"
              max="2"
              name={input_name(@input_prefix, "modulation_schema_version")}
              value={machine_value(@machine_settings, "modulation_schema_version", "2")}
              class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
            />
          </div>
        </div>

        <div class="mt-3">
          <.modulation_editor_fields
            input_prefix={@input_prefix}
            profile={machine_value(@machine_settings, "modulation_profile", "constant")}
            values={Map.get(@machine_settings, "additional", %{})}
          />
        </div>
      </div>

      <div class="flex flex-wrap gap-2">
        <.convenience_buttons
          id_prefix={"#{@id_prefix}-arp"}
          event_randomize_steps="group_randomize_sequencer_steps"
          event_randomize_active_notes="group_randomize_active_step_notes"
          event_increase_active_notes_linearly="group_increase_active_step_notes_linearly"
          event_randomize_active_microtiming="group_randomize_active_step_microtiming"
          event_reset_active_microtiming="group_reset_active_step_microtiming"
          event_fill_all_steps="group_fill_all_sequencer_steps"
        />
      </div>

      <div class="rounded-sm border border-zinc-800 bg-zinc-950/60 p-2">
        <p class="mb-2 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
          Active Steps
        </p>

        <div class="grid grid-cols-8 gap-1">
          <label
            :for={step <- 1..visible_step_count(@machine_settings, @max_steps)}
            class={[
              "inline-flex h-9 items-center justify-center rounded-sm border font-mono text-[10px] transition-colors duration-150 cursor-pointer",
              if(machine_value(@machine_settings, "step_#{step}_active", "0") == "1",
                do: "border-emerald-500 bg-emerald-900/35 text-emerald-100",
                else: "border-zinc-700 bg-zinc-900/70 text-zinc-300"
              )
            ]}
          >
            <input
              type="hidden"
              name={input_name(@input_prefix, "step_#{step}_active")}
              value="0"
            />
            <input
              type="checkbox"
              name={input_name(@input_prefix, "step_#{step}_active")}
              value="1"
              checked={machine_value(@machine_settings, "step_#{step}_active", "0") == "1"}
              class="sr-only"
            />
            <span>{step}</span>
          </label>
        </div>
      </div>

      <div
        id={"#{@id_prefix}-arp-seq-grid"}
        class="rounded-sm border border-zinc-800 bg-zinc-900/60 p-2"
      >
        <p class="mb-2 font-mono text-[10px] uppercase tracking-wide text-zinc-400">
          Per-Step Parameters
        </p>

        <div class="grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-4">
          <div
            :for={step <- 1..visible_step_count(@machine_settings, @max_steps)}
            class={[
              "rounded-sm border p-2",
              if(machine_value(@machine_settings, "step_#{step}_active", "0") == "1",
                do: "border-emerald-500/60 bg-emerald-900/15",
                else: "border-zinc-700/80 bg-zinc-950/50"
              )
            ]}
          >
            <div class="mb-2 flex items-center justify-between">
              <span class="font-mono text-[11px] text-zinc-200">Step {step}</span>
              <span class="font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                {if(machine_value(@machine_settings, "step_#{step}_active", "0") == "1",
                  do: "on",
                  else: "off"
                )}
              </span>
            </div>

            <div class="space-y-1.5">
              <label class="block font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                note
              </label>
              <input
                type="number"
                min="1"
                max="64"
                name={input_name(@input_prefix, "step_#{step}_note")}
                value={machine_value(@machine_settings, "step_#{step}_note", "1")}
                class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
              />

              <label class="block font-mono text-[10px] uppercase tracking-wide text-zinc-400">
                micro
              </label>
              <input
                type="number"
                min="-1000"
                max="1000"
                name={input_name(@input_prefix, "step_#{step}_microtiming")}
                value={machine_value(@machine_settings, "step_#{step}_microtiming", "0")}
                class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
              />
            </div>
          </div>
        </div>
      </div>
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

  defp input_name(prefix, key) when is_binary(prefix) and is_binary(key), do: "#{prefix}[#{key}]"

  defp active_trig_count(%Pattern{} = pattern), do: map_size(pattern.trigs)
  defp active_trig_count(_pattern), do: 0

  defp machine_value(machine_settings, key, fallback)
       when is_map(machine_settings) and is_binary(key) do
    machine_settings
    |> Map.get("additional", %{})
    |> Map.get(key, fallback)
    |> to_string()
  end

  defp machine_value(_machine_settings, _key, fallback), do: to_string(fallback)

  defp visible_step_count(machine_settings, max_steps)
       when is_map(machine_settings) and is_integer(max_steps) and max_steps > 0 do
    configured_length =
      machine_settings
      |> Map.get("additional", %{})
      |> Map.get("length", 16)
      |> parse_integer(16)
      |> max(1)

    min(configured_length, max_steps)
  end

  defp visible_step_count(_machine_settings, max_steps)
       when is_integer(max_steps) and max_steps > 0,
       do: min(16, max_steps)

  defp parse_integer(value, fallback) do
    case Integer.parse(to_string(value)) do
      {parsed, ""} -> parsed
      _ -> fallback
    end
  end

  attr :input_prefix, :string, required: true
  attr :profile, :string, required: true
  attr :values, :map, required: true

  def modulation_editor_fields(assigns) do
    ~H"""
    <div class="space-y-3">
      <div class="grid gap-2 md:grid-cols-3">
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="base_pressure"
          label="base_pressure"
          min="0"
          max="127"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="base_slide"
          label="base_slide"
          min="0"
          max="127"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="base_bend"
          label="base_bend"
          min="-1.0"
          max="1.0"
          step="0.01"
        />
      </div>

      <div
        :if={@profile in ["pulse_pressure", "pulse_swell", "motion_stack"]}
        class="grid gap-2 md:grid-cols-3"
      >
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_curve"
          label="pressure_curve"
          options={["sine", "triangle", "square"]}
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_min"
          label="pressure_min"
          min="-127"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_max"
          label="pressure_max"
          min="-127"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_cycles_per_bar"
          label="pressure_cycles_per_bar"
          min="0.01"
          max="128"
          step="0.01"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_shift_mbeats"
          label="pressure_shift_mbeats"
          min="-10000"
          max="10000"
          step="0.1"
        />
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_mode"
          label="pressure_mode"
          options={["add", "multiply"]}
        />
      </div>

      <div
        :if={@profile in ["swell_envelope", "pulse_swell", "motion_stack"]}
        class="grid gap-2 md:grid-cols-4"
      >
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_attack_mbeats"
          label="pressure_attack_mbeats"
          min="0"
          max="4000"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_decay_mbeats"
          label="pressure_decay_mbeats"
          min="0"
          max="4000"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_release_mbeats"
          label="pressure_release_mbeats"
          min="0"
          max="4000"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_sustain_level"
          label="pressure_sustain_level"
          min="0"
          max="1"
          step="0.01"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_start_value"
          label="pressure_start_value"
          min="0"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_peak_value"
          label="pressure_peak_value"
          min="0"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_end_value"
          label="pressure_end_value"
          min="0"
          max="127"
          step="0.1"
        />
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="pressure_interpolation"
          label="pressure_interpolation"
          options={["linear", "ease_in", "ease_out", "ease_in_out"]}
        />
      </div>

      <div :if={@profile in ["slide_saw_groove", "motion_stack"]} class="grid gap-2 md:grid-cols-3">
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="slide_curve"
          label="slide_curve"
          options={["saw_up", "saw_down"]}
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="slide_peak_value"
          label="slide_peak_value"
          min="0"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="slide_baseline_value"
          label="slide_baseline_value"
          min="0"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="slide_cycle_length_mbeats"
          label="slide_cycle_length_mbeats"
          min="1"
          max="20000"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="slide_sleep_duration_mbeats"
          label="slide_sleep_duration_mbeats"
          min="0"
          max="20000"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="slide_saw_duration_mbeats"
          label="slide_saw_duration_mbeats"
          min="1"
          max="20000"
          step="1"
        />
      </div>

      <div :if={@profile in ["bend_vibrato", "motion_stack"]} class="grid gap-2 md:grid-cols-3">
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="bend_curve"
          label="bend_curve"
          options={["sine", "triangle", "square"]}
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="bend_min"
          label="bend_min"
          min="-1"
          max="1"
          step="0.01"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="bend_max"
          label="bend_max"
          min="-1"
          max="1"
          step="0.01"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="bend_cycles_per_bar"
          label="bend_cycles_per_bar"
          min="0.01"
          max="128"
          step="0.01"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="bend_shift_mbeats"
          label="bend_shift_mbeats"
          min="-10000"
          max="10000"
          step="0.1"
        />
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="bend_mode"
          label="bend_mode"
          options={["add", "multiply"]}
        />
      </div>

      <div :if={@profile == "rise"} class="grid gap-2 md:grid-cols-3">
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="rise_target"
          label="rise_target"
          options={["pressure", "slide", "both"]}
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="rise_start_value"
          label="rise_start_value"
          min="-127"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="rise_end_value"
          label="rise_end_value"
          min="-127"
          max="127"
          step="0.1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="rise_span_mbeats"
          label="rise_span_mbeats"
          min="1"
          max="20000"
          step="1"
        />
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="rise_shift_mbeats"
          label="rise_shift_mbeats"
          min="-10000"
          max="10000"
          step="0.1"
        />
        <.modulation_select_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="rise_interpolation"
          label="rise_interpolation"
          options={["linear", "ease_in", "ease_out", "ease_in_out"]}
        />
      </div>

      <div :if={@profile == "motion_stack"} class="grid gap-2 md:grid-cols-3">
        <.modulation_number_input
          input_prefix={@input_prefix}
          values={@values}
          key_name="stack_intensity"
          label="stack_intensity"
          min="0"
          max="2"
          step="0.01"
        />
      </div>
    </div>
    """
  end

  attr :input_prefix, :string, required: true
  attr :values, :map, required: true
  attr :key_name, :string, required: true
  attr :label, :string, required: true
  attr :min, :string, required: true
  attr :max, :string, required: true
  attr :step, :string, required: true

  def modulation_number_input(assigns) do
    ~H"""
    <div class="space-y-1">
      <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">{@label}</label>
      <input
        type="number"
        min={@min}
        max={@max}
        step={@step}
        name={input_name(@input_prefix, @key_name)}
        value={Map.get(@values, @key_name, "")}
        class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
      />
    </div>
    """
  end

  attr :input_prefix, :string, required: true
  attr :values, :map, required: true
  attr :key_name, :string, required: true
  attr :label, :string, required: true
  attr :options, :list, required: true

  def modulation_select_input(assigns) do
    ~H"""
    <div class="space-y-1">
      <label class="block font-mono text-[11px] uppercase tracking-wide text-zinc-300">{@label}</label>
      <select
        name={input_name(@input_prefix, @key_name)}
        class="w-full rounded-sm border border-zinc-700 bg-zinc-900/80 px-2 py-1 font-mono text-xs text-zinc-100"
      >
        <option
          :for={option <- @options}
          value={option}
          selected={Map.get(@values, @key_name, "") == option}
        >
          {option}
        </option>
      </select>
    </div>
    """
  end
end
