defmodule MenschWeb.ChordMatrixLive do
  use MenschWeb, :live_view

  alias Mensch.ChordMatrixFolders
  alias Mensch.ChordMatrices

  @default_rows 2
  @default_columns 8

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
  def handle_event(
        "create_group_matrix",
        %{"group_id" => group_id},
        socket
      ) do
    with true <- String.trim(group_id) != "",
         {:ok, %{mode: mode}} <-
           ChordMatrixFolders.create_matrix_for_group(group_id, @default_rows, @default_columns) do
      message =
        case mode do
          :leader -> "Leader chord matrix created"
          :clone -> "Chord matrix cloned from leader"
        end

      {:noreply,
       socket
       |> refresh_listing_data()
       |> put_flash(:info, message)}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Group is required")}

      {:error, :leader_missing} ->
        {:noreply, put_flash(socket, :error, "Group leader is missing")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to create matrix for group: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event(
        "remove_matrix_from_group",
        %{"group_id" => group_id, "matrix_id" => matrix_id},
        socket
      ) do
    with true <- String.trim(group_id) != "",
         true <- String.trim(matrix_id) != "",
         {:ok, _group} <- ChordMatrixFolders.remove_matrix_from_group(group_id, matrix_id) do
      {:noreply,
       socket
       |> refresh_listing_data()
       |> put_flash(:info, "Matrix deleted from group")}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Select a matrix first")}

      {:error, :matrix_not_in_folder} ->
        {:noreply, put_flash(socket, :error, "Matrix is not in this group")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to delete matrix from group: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("recalculate_group_validity", %{"group_id" => group_id}, socket) do
    with true <- String.trim(group_id) != "",
         {:ok, _group} <- ChordMatrixFolders.recalculate_group_validity(group_id) do
      {:noreply,
       socket
       |> refresh_listing_data()
       |> put_flash(:info, "Group validity recalculated")}
    else
      false ->
        {:noreply, put_flash(socket, :error, "Group is required")}

      {:error, reason} ->
        {:noreply,
         put_flash(socket, :error, "Failed to recalculate group validity: #{inspect(reason)}")}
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
            subtitle="Create groups, then create leader and cloned matrices from each group."
          />
        </div>

        <div class="space-y-3">
          <div class="flex items-center justify-between gap-2">
            <h3 class="font-mono text-[11px] uppercase tracking-wide text-zinc-300">
              Groups
            </h3>
            <span class="font-mono text-[10px] text-zinc-500">Optional grouping only</span>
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

          <div
            :for={group <- @groups}
            id={"chord-matrix-group-#{group.id}"}
            class="space-y-2 border-t border-zinc-800/80 pt-3 first:border-t-0 first:pt-0"
          >
            <div class="flex flex-wrap items-center justify-between gap-2">
              <div>
                <p class="font-mono text-sm text-zinc-100">{group.name}</p>
                <p class="font-mono text-[10px] text-zinc-500">{group.id}</p>
              </div>
              <div class="flex items-center gap-2">
                <span
                  id={"group-validity-badge-#{group.id}"}
                  class={[
                    "rounded-sm border px-2 py-1 font-mono text-[10px]",
                    group_validity_badge_class(group)
                  ]}
                >
                  {group_validity_label(group)}
                </span>
                <span class="rounded-sm border border-zinc-700/80 bg-zinc-900/70 px-2 py-1 font-mono text-[10px] text-zinc-300">
                  {length(group.matrices)} matrices
                </span>
              </div>
            </div>

            <form
              id={"recalculate-group-validity-form-#{group.id}"}
              phx-submit="recalculate_group_validity"
              class="flex justify-start"
            >
              <input type="hidden" name="group_id" value={group.id} />
              <button
                id={"recalculate-group-validity-submit-#{group.id}"}
                type="submit"
                class="rounded-sm border border-zinc-600 bg-zinc-900/70 px-3 py-1.5 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
              >
                Recalculate Validity
              </button>
            </form>

            <form
              id={"create-group-matrix-form-#{group.id}"}
              phx-submit="create_group_matrix"
              class="flex justify-start"
            >
              <input type="hidden" name="group_id" value={group.id} />
              <button
                id={"create-group-matrix-submit-#{group.id}"}
                type="submit"
                class="self-end rounded-sm border border-zinc-600 bg-zinc-900/70 px-3 py-1.5 font-mono text-xs text-zinc-100 transition-colors duration-150 hover:border-zinc-400"
              >
                {if(group.matrices == [], do: "Create Leader Matrix", else: "Clone Leader Matrix")}
              </button>
            </form>

            <div
              :if={group.matrices == []}
              class="py-1"
            >
              <p class="font-mono text-xs text-zinc-500">No matrices in this group yet.</p>
            </div>

            <div :if={group.matrices != []} class="overflow-x-auto">
              <table class="w-full min-w-[640px] text-left font-mono text-[11px] text-zinc-200">
                <thead>
                  <tr class="border-b border-zinc-700/70 text-zinc-400">
                    <th class="px-2 py-1.5 font-normal">Leader</th>
                    <th class="px-2 py-1.5 font-normal">ID</th>
                    <th class="px-2 py-1.5 font-normal">Name</th>
                    <th class="px-2 py-1.5 font-normal">Updated At</th>
                    <th class="px-2 py-1.5 font-normal">Actions</th>
                  </tr>
                </thead>
                <tbody>
                  <tr
                    :for={matrix <- group.matrices}
                    class="border-b border-zinc-700/40 last:border-b-0"
                  >
                    <td class="px-2 py-1.5 text-zinc-300">
                      <span
                        id={matrix_validity_badge_id(group, matrix)}
                        class={[
                          "rounded-sm border px-1.5 py-0.5 font-mono text-[9px] uppercase tracking-wide",
                          matrix_validity_badge_class(group, matrix)
                        ]}
                      >
                        {matrix_validity_badge_label(group, matrix)}
                      </span>
                    </td>
                    <td class="px-2 py-1.5 text-zinc-300">
                      <.link
                        navigate={~p"/chord-matrix/#{matrix.id}"}
                        class="transition-colors duration-150 hover:text-cyan-200"
                      >
                        {matrix.id}
                      </.link>
                    </td>
                    <td class="px-2 py-1.5 text-zinc-200">{matrix.name}</td>
                    <td class="px-2 py-1.5 text-zinc-400">{matrix.updated_at}</td>
                    <td class="px-2 py-1.5 text-zinc-300">
                      <button
                        id={"remove-from-group-#{group.id}-#{matrix.id}"}
                        type="button"
                        phx-click="remove_matrix_from_group"
                        phx-value-group_id={group.id}
                        phx-value-matrix_id={matrix.id}
                        class="rounded-sm border border-rose-700/80 bg-rose-900/20 px-2 py-1 font-mono text-[10px] text-rose-100 transition-colors duration-150 hover:border-rose-500"
                      >
                        Remove
                      </button>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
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

    chord_matrices = ChordMatrices.list_chord_matrices()
    groups = ChordMatrixFolders.list_groups()

    matrix_lookup = Map.new(chord_matrices, fn matrix -> {matrix.id, matrix} end)

    groups_with_matrices =
      Enum.map(groups, fn group ->
        matrices =
          group.matrix_ids
          |> Enum.map(&Map.get(matrix_lookup, &1))
          |> Enum.reject(&is_nil/1)

        Map.put(group, :matrices, matrices)
      end)

    socket
    |> assign(:chord_matrices, chord_matrices)
    |> assign(:groups, groups_with_matrices)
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

  defp matrix_validity_badge_id(group, matrix) do
    if group.leader_matrix_id == matrix.id do
      "group-leader-badge-#{group.id}-#{matrix.id}"
    else
      "group-matrix-validity-badge-#{group.id}-#{matrix.id}"
    end
  end

  defp matrix_validity_badge_label(group, matrix) do
    case matrix_validity_status(group, matrix) do
      :leader -> "Leader"
      :valid -> "Valid"
      :invalid -> "Invalid"
      :unchecked -> "Unchecked"
    end
  end

  defp matrix_validity_badge_class(group, matrix) do
    case matrix_validity_status(group, matrix) do
      :leader -> "border-emerald-600/80 bg-emerald-900/20 text-emerald-200"
      :valid -> "border-emerald-600/80 bg-emerald-900/20 text-emerald-200"
      :invalid -> "border-rose-700/80 bg-rose-900/20 text-rose-200"
      :unchecked -> "border-zinc-700/80 bg-zinc-900/70 text-zinc-300"
    end
  end

  defp matrix_validity_status(group, matrix) do
    cond do
      group.leader_matrix_id == matrix.id ->
        :leader

      true ->
        validity = Map.get(group, :validity, %{})
        status = Map.get(validity, :status, :unknown)
        invalid_ids = Map.get(validity, :invalid_matrix_ids, [])

        case status do
          :valid -> :valid
          :invalid -> if(matrix.id in invalid_ids, do: :invalid, else: :valid)
          _ -> :unchecked
        end
    end
  end
end
