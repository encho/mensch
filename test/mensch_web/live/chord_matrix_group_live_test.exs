defmodule MenschWeb.ChordMatrixGroupLiveTest do
  use MenschWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.ChordProgressions
  alias Mensch.Harmony.ChordSpec

  setup do
    original_matrices_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_folders_dir = Application.get_env(:mensch, :chord_matrix_folders_dir)
    original_samples_dir = Application.get_env(:mensch, :samples_dir)
    original_progressions_dir = Application.get_env(:mensch, :chord_progressions_dir)

    matrices_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_group_live_matrices_#{System.unique_integer([:positive])}"
      )

    folders_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_group_live_folders_#{System.unique_integer([:positive])}"
      )

    samples_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_group_live_samples_#{System.unique_integer([:positive])}"
      )

    progressions_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_group_live_progressions_#{System.unique_integer([:positive])}"
      )

    Application.put_env(:mensch, :chord_matrices_dir, matrices_dir)
    Application.put_env(:mensch, :chord_matrix_folders_dir, folders_dir)
    Application.put_env(:mensch, :samples_dir, samples_dir)
    Application.put_env(:mensch, :chord_progressions_dir, progressions_dir)

    File.mkdir_p!(matrices_dir)
    File.mkdir_p!(folders_dir)
    File.mkdir_p!(samples_dir)
    File.mkdir_p!(progressions_dir)

    on_exit(fn ->
      if original_matrices_dir do
        Application.put_env(:mensch, :chord_matrices_dir, original_matrices_dir)
      else
        Application.delete_env(:mensch, :chord_matrices_dir)
      end

      if original_folders_dir do
        Application.put_env(:mensch, :chord_matrix_folders_dir, original_folders_dir)
      else
        Application.delete_env(:mensch, :chord_matrix_folders_dir)
      end

      if original_samples_dir do
        Application.put_env(:mensch, :samples_dir, original_samples_dir)
      else
        Application.delete_env(:mensch, :samples_dir)
      end

      if original_progressions_dir do
        Application.put_env(:mensch, :chord_progressions_dir, original_progressions_dir)
      else
        Application.delete_env(:mensch, :chord_progressions_dir)
      end

      File.rm_rf(matrices_dir)
      File.rm_rf(folders_dir)
      File.rm_rf(samples_dir)
      File.rm_rf(progressions_dir)
    end)

    :ok
  end

  test "opens group detail from index and creates leader matrix", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set A")

    {:ok, index_view, _html} = live(conn, ~p"/chord-matrix")
    assert has_element?(index_view, "#open-group-link-#{group.id}", "Open Group")

    {:ok, group_view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    group_view
    |> element("#clone-leader-matrix")
    |> render_click()

    assert render(group_view) =~ "Leader matrix created"

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert length(persisted_group.matrix_ids) == 1
    assert persisted_group.leader_matrix_id == hd(persisted_group.matrix_ids)
  end

  test "assigns selected pad and updates validity automatically", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set B")

    assert {:ok, progression} =
             ChordProgressions.create_progression("Assign Test", "", [chord(:d, :min7)])

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _leader_after} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> form("#group-matrix-select-form", %{
      "matrix_select" => %{"selected_matrix_id" => follower_record.id}
    })
    |> render_change()

    view
    |> element("#group-pad-0-0")
    |> render_click()

    view
    |> element("#toggle-progression-#{progression.id}")
    |> render_click()

    view
    |> element("#assign-#{progression.id}-0")
    |> render_click()

    assert render(view) =~ "Assigned chord to pad"
    assert has_element?(view, "#group-validity-badge", "Invalid")
  end

  test "shows nonconforming pad labels and invalid panel only for active matrix", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set D")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _leader_after} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    refute has_element?(view, "#group-all-nonconforming-pads-panel")

    view
    |> form("#group-matrix-select-form", %{
      "matrix_select" => %{"selected_matrix_id" => follower_record.id}
    })
    |> render_change()

    assert has_element?(view, "#group-pad-nonconforming-hint-0-0", "Cmaj7")
    assert has_element?(view, "#group-nonconforming-pads-alert")
  end

  test "manages group presets and matrix x preset sample cells", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set C")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> form("#group-new-preset-form", %{
      "preset" => %{
        "name" => "Alt",
        "pad_sound_mbeats" => "3000",
        "blueprint_id" => "progression__alternating_wander__dv1"
      }
    })
    |> render_submit()

    assert render(view) =~ "Preset added"
    assert render(view) =~ "Alt"

    assert {:ok, refreshed_group} = ChordMatrixFolders.fetch_group(group.id)
    added_preset = Enum.find(refreshed_group.presets, &(&1.name == "Alt"))
    assert is_map(added_preset)

    view
    |> element("#sample-grid-create-#{matrix_record.id}-#{added_preset.id}")
    |> render_click()

    assert render(view) =~ "Sample created"

    assert has_element?(view, "#sample-grid-open-#{matrix_record.id}-#{added_preset.id}", "Open")

    view
    |> element("#sample-grid-delete-#{matrix_record.id}-#{added_preset.id}")
    |> render_click()

    assert render(view) =~ "Deleted 1 sample(s)"
  end

  defp chord(root, quality) do
    ChordSpec.new!(%{
      harmonic_identity: %{root: root, quality: quality},
      octave: 4,
      inversion: 0
    })
  end
end
