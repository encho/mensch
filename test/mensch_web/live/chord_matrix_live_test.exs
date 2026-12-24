defmodule MenschWeb.ChordMatrix.IndexLiveTest do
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
    assert has_element?(view, "#open-group-link-#{folder.id}")
    assert has_element?(view, "#chord-matrix-group-#{folder.id}")
  end

  test "shows group summary rows without listing matrix ids or clone controls", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set B")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 8)

    assert {:ok, %{matrix: clone_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 8)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    assert has_element?(view, "#chord-matrix-group-#{group.id}")
    assert render(view) =~ "Set B"
    assert render(view) =~ "2"
    assert has_element?(view, "#group-validity-badge-#{group.id}")

    refute render(view) =~ "Clone Leader Matrix"
    refute render(view) =~ leader_record.id
    refute render(view) =~ clone_record.id
    refute has_element?(view, "#remove-from-group-#{group.id}-#{clone_record.id}")
  end

  test "removes a group from chord matrix index", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set C")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 8)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    view
    |> element("#remove-group-#{group.id}")
    |> render_click()

    assert render(view) =~ "Group removed"
    refute has_element?(view, "#chord-matrix-group-#{group.id}")
    assert {:error, :not_found} = ChordMatrixFolders.fetch_group(group.id)
    assert {:error, :not_found} = ChordMatrices.fetch_chord_matrix(leader_record.id)
  end

  test "group validity badge updates automatically when matrix pads change", %{conn: conn} do
    assert {:ok, folder} = ChordMatrixFolders.create_group("Set D")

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

    assert has_element?(view, "#group-validity-badge-#{folder.id}", "Valid")

    assert {:ok, _cloned_record} =
             ChordMatrices.assign_chord_to_pad(
               cloned_record.id,
               0,
               0,
               chord(:d, :min7, inversion: 0, foreign_bass: :a),
               %{}
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix")

    assert has_element?(view, "#group-validity-badge-#{folder.id}", "Invalid")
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
