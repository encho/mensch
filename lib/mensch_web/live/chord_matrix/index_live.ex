defmodule MenschWeb.ChordMatrix.IndexLive do
  use MenschWeb, :live_view

  alias Mensch.ChordMatrixFolders

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:midi_status, Mensch.Midi.Connection.status())
     |> assign(:create_group_form, create_group_form(""))
     |> refresh_listing_data()}
  end

  @impl true
  def handle_event("reconnect_midi", _params, socket) do
    {:noreply, assign(socket, :midi_status, Mensch.Midi.Connection.reconnect())}
  end

  @impl true
  def handle_event("create_chord_matrix_group", %{"group" => %{"name" => name}}, socket) do
    case ChordMatrixFolders.create_group(name) do
      {:ok, _group} ->
        {:noreply,
         socket
         |> refresh_listing_data()
         |> assign(:create_group_form, create_group_form(""))
         |> put_flash(:info, "Group created")}

      {:error, :name_required} ->
        {:noreply,
         socket
         |> assign(:create_group_form, create_group_form(name))
         |> put_flash(:error, "Group name is required")}

      {:error, :folder_name_taken} ->
        {:noreply,
         socket
         |> assign(:create_group_form, create_group_form(name))
         |> put_flash(:error, "Group name already exists")}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:create_group_form, create_group_form(name))
         |> put_flash(:error, "Failed to create group: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_group", %{"group_id" => group_id}, socket) do
    with true <- String.trim(group_id) != "",
         {:ok, _group} <- ChordMatrixFolders.delete_group(group_id) do
      {:noreply,
       socket
       |> refresh_listing_data()
       |> put_flash(:info, "Group removed")}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Group is required")}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Group not found")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to remove group: #{inspect(reason)}")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} midi_status={@midi_status} nav_active={:chord_matrix}>
      <section class="mx-auto w-full max-w-7xl space-y-4">
        <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
          <.page_heading
            title="Chord Matrix"
            subtitle="Manage chord matrix groups."
          />
        </div>

        <div class="space-y-3">
          <div class="flex items-center justify-between gap-2">
            <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
              Groups
            </h3>
            <span class="font-mono text-[10px] text-zinc-500">Open a group to edit matrices, presets, and samples</span>
          </div>

          <.form
            for={@create_group_form}
            id="create-chord-matrix-group-form"
            phx-submit="create_chord_matrix_group"
            class="grid gap-2 sm:grid-cols-[1fr_auto]"
          >
            <.input field={@create_group_form[:name]} type="text" label="New Group Name" required />
            <button
              id="create-chord-matrix-group-submit"
              type="submit"
              class="self-end rounded-sm border border-zinc-600 bg-zinc-900/70 px-3 py-1.5 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
            >
              Create Group
            </button>
          </.form>

          <div
            :if={@groups == []}
            class="py-2"
          >
            <p class="font-mono text-xs text-zinc-400">No groups yet.</p>
          </div>

          <div :if={@groups != []} class="overflow-x-auto">
            <table class="w-full min-w-[760px] text-left font-mono text-[11px] text-zinc-200">
              <thead>
                <tr class="border-b border-zinc-700/70 text-zinc-400">
                  <th class="px-2 py-1.5 font-normal">Group</th>
                  <th class="px-2 py-1.5 font-normal">Nr Matrices</th>
                  <th class="px-2 py-1.5 font-normal">Updated At</th>
                  <th class="px-2 py-1.5 font-normal">Status</th>
                  <th class="px-2 py-1.5 font-normal">Actions</th>
                </tr>
              </thead>
              <tbody>
                <tr
                  :for={group <- @groups}
                  id={"chord-matrix-group-#{group.id}"}
                  class="border-b border-zinc-700/40 last:border-b-0"
                >
                  <td class="px-2 py-1.5">
                    <.link
                      id={"open-group-link-#{group.id}"}
                      navigate={~p"/chord-matrix-groups/#{group.id}"}
                      class="text-zinc-100 transition-colors duration-150 hover:text-cyan-200"
                    >
                      {group.name}
                    </.link>
                  </td>
                  <td class="px-2 py-1.5 text-zinc-300">{length(group.matrix_ids)}</td>
                  <td class="px-2 py-1.5 text-zinc-400">{group.updated_at}</td>
                  <td class="px-2 py-1.5">
                    <span
                      id={"group-validity-badge-#{group.id}"}
                      class={[
                        "rounded-sm border px-2 py-1 font-mono text-[10px]",
                        group_validity_badge_class(group)
                      ]}
                    >
                      {group_validity_label(group)}
                    </span>
                  </td>
                  <td class="px-2 py-1.5">
                    <div class="flex flex-wrap items-center gap-1.5">
                      <button
                        id={"remove-group-#{group.id}"}
                        type="button"
                        phx-click="delete_group"
                        phx-value-group_id={group.id}
                        class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                      >
                        Remove
                      </button>
                    </div>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        </div>
      </section>
    </Layouts.app>
    """
  end

  defp refresh_listing_data(socket) do
    case ChordMatrixFolders.purge_ungrouped_matrices() do
      {:ok, _removed_ids} -> :ok
      {:error, _reason} -> :ok
    end

    groups = ChordMatrixFolders.list_groups()

    socket
    |> assign(:groups, groups)
  end

  defp create_group_form(name) do
    to_form(%{"name" => to_string(name)}, as: :group)
  end

  defp group_validity_label(group) when is_map(group) do
    status = group |> Map.get(:validity, %{}) |> Map.get(:status, :unknown)

    case status do
      :valid -> "Valid"
      :invalid -> "Invalid"
      _ -> "Unchecked"
    end
  end

  defp group_validity_badge_class(group) when is_map(group) do
    status = group |> Map.get(:validity, %{}) |> Map.get(:status, :unknown)

    case status do
      :valid -> "border-emerald-600/80 bg-emerald-900/20 text-emerald-200"
      :invalid -> "border-rose-700/80 bg-rose-900/20 text-rose-200"
      _ -> "border-zinc-700/80 bg-zinc-900/70 text-zinc-300"
    end
  end
end
