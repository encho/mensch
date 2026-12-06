defmodule MenschWeb.ChordMatrixLiveTest do
  use MenschWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.Harmony.ChordSpec

  setup do
    original_matrices_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_folders_dir = Application.get_env(:mensch, :chord_matrix_folders_dir)

    matrices_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_live_matrices_#{System.unique_integer([:positive])}"
      )

    folders_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_live_folders_#{System.unique_integer([:positive])}"
      )

    Application.put_env(:mensch, :chord_matrices_dir, matrices_dir)
    Application.put_env(:mensch, :chord_matrix_folders_dir, folders_dir)

    File.mkdir_p!(matrices_dir)
    File.mkdir_p!(folders_dir)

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

      File.rm_rf(matrices_dir)
      File.rm_rf(folders_dir)
    end)

    :ok
  end

  test "creates a group from chord matrix index", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    view
    |> form("#create-chord-matrix-group-form", %{"group" => %{"name" => "Set A"}})
    |> render_submit()

    assert render(view) =~ "Group created"
    assert render(view) =~ "Set A"

    [folder] = ChordMatrixFolders.list_folders()
    assert folder.name == "Set A"
    assert folder.matrix_ids == []
  end

  test "creates leader matrix in an empty group", %{conn: conn} do
    assert {:ok, folder} = ChordMatrixFolders.create_folder("Set B")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    view
    |> form("#create-group-matrix-form-#{folder.id}", %{"group_id" => folder.id})
    |> render_submit()

    assert render(view) =~ "Leader chord matrix created"
    assert has_element?(view, "#chord-matrix-group-#{folder.id}")
    assert has_element?(view, "#create-group-matrix-submit-#{folder.id}", "Clone Leader Matrix")
    refute render(view) =~ "No ungrouped chord matrices."

    assert {:ok, persisted_folder} = ChordMatrixFolders.fetch_folder(folder.id)
    assert length(persisted_folder.matrix_ids) == 1

    [leader_id] = persisted_folder.matrix_ids
    assert persisted_folder.leader_matrix_id == leader_id
    assert has_element?(view, "#group-leader-badge-#{folder.id}-#{leader_id}")
  end

  test "clones leader matrix when group already has leader", %{conn: conn} do
    assert {:ok, folder} = ChordMatrixFolders.create_folder("Set C")

    assert {:ok, %{mode: :leader, matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(folder.id, 2, 8)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    view
    |> form("#create-group-matrix-form-#{folder.id}", %{"group_id" => folder.id})
    |> render_submit()

    assert render(view) =~ "Chord matrix cloned from leader"

    assert {:ok, persisted_folder} = ChordMatrixFolders.fetch_folder(folder.id)
    assert length(persisted_folder.matrix_ids) == 2
    assert persisted_folder.leader_matrix_id == leader_record.id

    [_, cloned_id] = persisted_folder.matrix_ids
    assert {:ok, cloned_record} = ChordMatrices.fetch_chord_matrix(cloned_id)
    assert cloned_record.chord_matrix == leader_record.chord_matrix
    assert has_element?(view, "#group-leader-badge-#{folder.id}-#{leader_record.id}")
  end

  test "removing matrix from group deletes it instead of leaving it ungrouped", %{conn: conn} do
    assert {:ok, folder} = ChordMatrixFolders.create_group("Set D")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(folder.id, 2, 8)

    assert {:ok, %{matrix: cloned_record}} =
             ChordMatrixFolders.create_matrix_for_group(folder.id, 2, 8)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    view
    |> element("#remove-from-group-#{folder.id}-#{cloned_record.id}")
    |> render_click()

    assert render(view) =~ "Matrix deleted from group"

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_folder(folder.id)
    assert persisted_group.matrix_ids == [leader_record.id]
    assert {:error, :not_found} = ChordMatrices.fetch_chord_matrix(cloned_record.id)
  end

  test "recalculate group validity ignores inversion but checks foreign bass", %{conn: conn} do
    assert {:ok, folder} = ChordMatrixFolders.create_group("Set E")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(folder.id, 2, 8)

    assert {:ok, %{matrix: cloned_record}} =
             ChordMatrixFolders.create_matrix_for_group(folder.id, 2, 8)

    assert {:ok, _leader_record} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:d, :min7, inversion: 0, foreign_bass: nil),
               %{}
             )

    assert {:ok, _cloned_record} =
             ChordMatrices.assign_chord_to_pad(
               cloned_record.id,
               0,
               0,
               chord(:d, :min7, inversion: 2, foreign_bass: nil),
               %{}
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    view
    |> form("#recalculate-group-validity-form-#{folder.id}", %{"group_id" => folder.id})
    |> render_submit()

    assert has_element?(view, "#group-validity-badge-#{folder.id}", "Valid")

    assert has_element?(
             view,
             "#group-matrix-validity-badge-#{folder.id}-#{cloned_record.id}",
             "Valid"
           )

    assert {:ok, _cloned_record} =
             ChordMatrices.assign_chord_to_pad(
               cloned_record.id,
               0,
               0,
               chord(:d, :min7, inversion: 0, foreign_bass: :a),
               %{}
             )

    view
    |> form("#recalculate-group-validity-form-#{folder.id}", %{"group_id" => folder.id})
    |> render_submit()

    assert has_element?(view, "#group-validity-badge-#{folder.id}", "Invalid")

    assert has_element?(
             view,
             "#group-matrix-validity-badge-#{folder.id}-#{cloned_record.id}",
             "Invalid"
           )
  end

  defp chord(root, quality, opts) do
    inversion = Keyword.get(opts, :inversion, 0)
    foreign_bass = Keyword.get(opts, :foreign_bass)

    ChordSpec.new!(%{
      harmonic_identity: %{root: root, quality: quality, foreign_bass: foreign_bass},
      octave: 4,
      inversion: inversion
    })
  end
end
