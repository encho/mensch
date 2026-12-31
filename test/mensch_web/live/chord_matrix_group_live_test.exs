defmodule MenschWeb.ChordMatrix.GroupLiveTest do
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
    assert has_element?(index_view, "#open-group-link-#{group.id}")

    {:ok, group_view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    group_view
    |> element("#clone-leader-matrix")
    |> render_click()

    assert render(group_view) =~ "Leader matrix created"

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    set = active_set_record(persisted_group)
    assert length(set.matrix_ids) == 1
    assert set.leader_matrix_id == hd(set.matrix_ids)
  end

  test "renames a matrix from matrix pad context menu", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Rename")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    render_hook(view, "open_group_matrix_pad_context_menu", %{
      "x" => "140",
      "y" => "160",
      "matrix_id" => matrix_record.id
    })

    view
    |> element("#matrix-pad-context-edit")
    |> render_click()

    assert has_element?(view, "#group-matrix-name-edit-modal")

    view
    |> form("#group-matrix-name-edit-form", %{
      "matrix_name" => %{
        "matrix_id" => matrix_record.id,
        "name" => "A"
      }
    })
    |> render_submit()

    assert {:ok, renamed_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert renamed_record.name == "A"
  end

  test "deletes matrix through context menu confirmation modal", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Delete")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    render_hook(view, "open_group_matrix_pad_context_menu", %{
      "x" => "160",
      "y" => "170",
      "matrix_id" => follower_record.id
    })

    view
    |> element("#matrix-pad-context-delete")
    |> render_click()

    assert has_element?(view, "#delete-matrix-modal")

    view
    |> element("#delete-matrix-confirm")
    |> render_click()

    refute has_element?(view, "#delete-matrix-modal")
    assert render(view) =~ "Matrix deleted"
    refute has_element?(view, "#group-matrix-tab-#{follower_record.id}")

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert active_set_record(persisted_group).matrix_ids == [leader_record.id]
  end

  test "does not render chord progressions section on group page", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set B")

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
    |> element("#group-matrix-tab-#{follower_record.id}")
    |> render_click()

    refute render(view) =~ "Chord Progressions"
  end

  test "shows nonconforming pad labels on the active matrix", %{
    conn: conn
  } do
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

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    refute has_element?(view, "#group-all-nonconforming-pads-panel")

    assert has_element?(view, "#group-pad-nonconforming-hint-0-0", "Cmaj7")
    refute has_element?(view, "#open-matrix-invalidity-modal")
    refute has_element?(view, "#group-nonconforming-pads-alert")
  end

  test "keeps active matrix in query params and restores it on reload", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Matrix Query")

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
    |> element("#group-matrix-tab-#{follower_record.id}")
    |> render_click()

    set_id =
      with {:ok, persisted_group_after_click} <- ChordMatrixFolders.fetch_group(group.id),
           id when is_binary(id) <- persisted_group_after_click.active_set_id do
        id
      else
        _ -> ""
      end

    assert_patch(
      view,
      ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}&set_id=#{set_id}"
    )

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert active_set_record(persisted_group).leader_matrix_id == leader_record.id

    {:ok, default_reloaded_view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")
    assert has_element?(default_reloaded_view, "#active-matrix-title", leader_record.name)

    {:ok, reloaded_view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    assert has_element?(reloaded_view, "#active-matrix-title", follower_record.name)
  end

  test "can make a matrix leader from matrix pad context menu", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Matrix Leader Menu")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    # Default active matrix is the current leader on initial load.
    assert has_element?(view, "#active-matrix-title", leader_record.name)

    render_hook(view, "open_group_matrix_pad_context_menu", %{
      "x" => "140",
      "y" => "140",
      "matrix_id" => follower_record.id
    })

    assert has_element?(view, "#matrix-pad-context-menu")

    view
    |> element("#matrix-pad-context-make-leader")
    |> render_click()

    assert {:ok, group_after_make_leader} = ChordMatrixFolders.fetch_group(group.id)
    assert active_set_record(group_after_make_leader).leader_matrix_id == follower_record.id
    assert has_element?(view, "#active-matrix-title", leader_record.name)
  end

  test "deletes active set and falls back to remaining set", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Delete Set")

    assert {:ok, %{matrix: default_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, group_with_second_set} =
             ChordMatrixFolders.create_group_set(group.id, "Set 2", "")

    second_set_id =
      group_with_second_set.sets
      |> Enum.find(&(&1.name == "Set 2"))
      |> Map.fetch!(:id)

    assert {:ok, %{matrix: second_set_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2, second_set_id)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#delete-group-set-#{second_set_id}")
    |> render_click()

    assert has_element?(view, "#delete-set-modal")

    view
    |> element("#delete-set-confirm")
    |> render_click()

    assert render(view) =~ "Set deleted"

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert length(persisted_group.sets) == 1
    refute Enum.any?(persisted_group.sets, &(&1.id == second_set_id))
    assert persisted_group.active_set_id == hd(persisted_group.sets).id
    assert default_matrix.id in hd(persisted_group.sets).matrix_ids
    assert {:error, :not_found} = ChordMatrices.fetch_chord_matrix(second_set_matrix.id)
  end

  test "creating set keeps existing set visible and matrix ownership isolated", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Isolation")

    assert {:ok, %{matrix: original_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, group_before_set_create} = ChordMatrixFolders.fetch_group(group.id)
    original_set_id = group_before_set_create.active_set_id

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-set-new")
    |> render_click()

    assert {:ok, group_after_set_create} = ChordMatrixFolders.fetch_group(group.id)
    original_set = Enum.find(group_after_set_create.sets, &(&1.id == original_set_id))
    new_set = Enum.find(group_after_set_create.sets, &(&1.id != original_set_id))

    assert is_map(original_set)
    assert is_map(new_set)

    assert has_element?(view, "#group-set-row-#{original_set.id}")

    assert has_element?(
             view,
             "#group-set-row-#{original_set.id} #group-matrix-tab-#{original_matrix.id}"
           )

    refute has_element?(
             view,
             "#group-set-row-#{new_set.id} #group-matrix-tab-#{original_matrix.id}"
           )

    view
    |> element("#group-matrix-tab-new-#{new_set.id}")
    |> render_click()

    assert {:ok, group_after_new_set_matrix} = ChordMatrixFolders.fetch_group(group.id)

    original_set_after_new =
      Enum.find(group_after_new_set_matrix.sets, &(&1.id == original_set.id))

    new_set_after_new = Enum.find(group_after_new_set_matrix.sets, &(&1.id == new_set.id))

    assert length(original_set_after_new.matrix_ids) == 1
    assert original_matrix.id in original_set_after_new.matrix_ids
    assert length(new_set_after_new.matrix_ids) == 1

    new_set_matrix_id = hd(new_set_after_new.matrix_ids)

    assert has_element?(
             view,
             "#group-set-row-#{new_set.id} #group-matrix-tab-#{new_set_matrix_id}"
           )

    refute has_element?(
             view,
             "#group-set-row-#{original_set.id} #group-matrix-tab-#{new_set_matrix_id}"
           )

    view
    |> element("#group-matrix-tab-new-#{original_set.id}")
    |> render_click()

    assert {:ok, group_after_original_set_add} = ChordMatrixFolders.fetch_group(group.id)
    original_set_final = Enum.find(group_after_original_set_add.sets, &(&1.id == original_set.id))
    new_set_final = Enum.find(group_after_original_set_add.sets, &(&1.id == new_set.id))

    assert length(original_set_final.matrix_ids) == 2
    assert length(new_set_final.matrix_ids) == 1
    assert new_set_matrix_id in new_set_final.matrix_ids
    refute new_set_matrix_id in original_set_final.matrix_ids
  end

  test "clicking matrix in another set auto-activates that set", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Auto Activate")

    assert {:ok, %{matrix: original_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, group_with_second_set} =
             ChordMatrixFolders.create_group_set(group.id, "Set 2", "")

    second_set_id =
      group_with_second_set.sets
      |> Enum.find(&(&1.name == "Set 2"))
      |> Map.fetch!(:id)

    assert {:ok, %{matrix: second_set_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2, second_set_id)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-matrix-tab-#{original_matrix.id}")
    |> render_click()

    assert {:ok, persisted_group_after_click} = ChordMatrixFolders.fetch_group(group.id)
    assert persisted_group_after_click.active_set_id != second_set_id

    original_set_id = persisted_group_after_click.active_set_id

    assert_patch(
      view,
      ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{original_matrix.id}&set_id=#{original_set_id}"
    )

    view
    |> element("#group-matrix-tab-#{second_set_matrix.id}")
    |> render_click()

    assert {:ok, persisted_group_after_second_click} = ChordMatrixFolders.fetch_group(group.id)
    assert persisted_group_after_second_click.active_set_id == second_set_id

    assert_patch(
      view,
      ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{second_set_matrix.id}&set_id=#{second_set_id}"
    )
  end

  test "creating a new empty set keeps active set anchored to selected matrix", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Selection Anchor")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-matrix-tab-#{leader_record.id}")
    |> render_click()

    assert {:ok, group_before_new_set} = ChordMatrixFolders.fetch_group(group.id)
    selected_set_id = group_before_new_set.active_set_id

    view
    |> element("#group-set-new")
    |> render_click()

    assert {:ok, group_after_new_set} = ChordMatrixFolders.fetch_group(group.id)
    assert group_after_new_set.active_set_id == selected_set_id
  end

  test "selected matrix set wins over conflicting set_id query param", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Query Priority")

    assert {:ok, %{matrix: first_set_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, group_with_second_set} =
             ChordMatrixFolders.create_group_set(group.id, "Set 2", "")

    second_set_id =
      group_with_second_set.sets
      |> Enum.find(&(&1.name == "Set 2"))
      |> Map.fetch!(:id)

    assert {:ok, _second_set_matrix} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2, second_set_id)

    {:ok, _view, _html} =
      live(
        conn,
        ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{first_set_matrix.id}&set_id=#{second_set_id}"
      )

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert persisted_group.active_set_id != second_set_id
  end

  test "copies and pastes full matrix data via context menu", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Copy Paste")

    assert {:ok, %{matrix: source_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: target_matrix}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _} = ChordMatrices.update_name(source_matrix.id, "Source Matrix")
    assert {:ok, _} = ChordMatrices.update_name(target_matrix.id, "Target Matrix")

    assert {:ok, _} =
             ChordMatrices.assign_chord_to_pad(source_matrix.id, 0, 0, chord(:c, :maj7), %{})

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    render_hook(view, "open_group_matrix_pad_context_menu", %{
      "x" => "120",
      "y" => "130",
      "matrix_id" => source_matrix.id
    })

    view
    |> element("#matrix-pad-context-copy")
    |> render_click()

    render_hook(view, "open_group_matrix_pad_context_menu", %{
      "x" => "140",
      "y" => "150",
      "matrix_id" => target_matrix.id
    })

    view
    |> element("#matrix-pad-context-paste")
    |> render_click()

    assert {:ok, source_after} = ChordMatrices.fetch_chord_matrix(source_matrix.id)
    assert {:ok, target_after} = ChordMatrices.fetch_chord_matrix(target_matrix.id)

    assert target_after.name == source_after.name
    assert target_after.chord_matrix == source_after.chord_matrix
  end

  test "shows missing row indicators on active matrix", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Missing Row")

    assert {:ok, %{matrix: _leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _follower_after_remove} = ChordMatrices.remove_row(follower_record.id, 1)

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    assert has_element?(view, "#group-row-header-ghost-1")
    assert has_element?(view, "#group-row-missing-badge-1", "MISSING")
  end

  test "renders missing dimensions as ghost rows and columns with quick add", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Missing Ghost")

    assert {:ok, %{matrix: _leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _follower_after_remove_row} = ChordMatrices.remove_row(follower_record.id, 1)

    assert {:ok, _follower_after_remove_column} =
             ChordMatrices.remove_column(follower_record.id, 1)

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    assert has_element?(view, "#group-row-header-ghost-1")
    assert has_element?(view, "#group-column-header-ghost-1")
    assert has_element?(view, "#group-row-missing-badge-1", "MISSING")
    assert has_element?(view, "#group-column-missing-badge-1", "MISSING")
    assert has_element?(view, "#group-pad-ghost-1-1")

    view
    |> element("#group-add-missing-row-1")
    |> render_click()

    refute has_element?(view, "#group-row-header-ghost-1")
    assert has_element?(view, "#group-column-header-ghost-1")
    assert has_element?(view, "#group-column-missing-badge-1", "MISSING")

    view
    |> element("#group-add-missing-column-1")
    |> render_click()

    refute has_element?(view, "#group-column-header-ghost-1")
    refute has_element?(view, "#group-column-missing-badge-1")
  end

  test "shows extra rows and columns indicators on active matrix", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Extra Dimensions")

    assert {:ok, %{matrix: _leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _follower_after_row} = ChordMatrices.insert_row_after(follower_record.id, 1)

    assert {:ok, _follower_after_column} =
             ChordMatrices.insert_column_right(follower_record.id, 1)

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    assert has_element?(view, "#group-row-extra-badge-2", "EXTRA")
    assert has_element?(view, "#group-column-extra-badge-2", "EXTRA")
  end

  test "removes a manually accepted pad override from context menu", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Accepted Remove")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, _leader_after} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    assert {:ok, _follower_after} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               0,
               0,
               chord(:d, :min7),
               %{}
             )

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    view
    |> element("#group-pad-0-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    assert has_element?(view, "#context-accept-selected-override")

    view
    |> element("#context-accept-selected-override")
    |> render_click()

    assert has_element?(view, "#group-pad-accepted-hint-0-0")

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140"})

    assert has_element?(view, "#context-remove-selected-override")

    view
    |> element("#context-remove-selected-override")
    |> render_click()

    refute has_element?(view, "#group-pad-accepted-hint-0-0")
    assert has_element?(view, "#group-pad-nonconforming-hint-0-0", "Cmaj7")
  end

  test "row manual acceptance implicitly accepts all nonconforming pads in the row", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Row Acceptance")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 2)

    assert {:ok, _leader_after_left} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    assert {:ok, _leader_after_right} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               1,
               chord(:e, :min7),
               %{}
             )

    assert {:ok, _follower_after_left} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               0,
               0,
               chord(:d, :min7),
               %{}
             )

    assert {:ok, _follower_after_right} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               0,
               1,
               chord(:g, :maj7),
               %{}
             )

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140"})

    assert has_element?(view, "#context-accept-selected-scope-override")
    refute has_element?(view, "#context-remove-selected-scope-override")

    view
    |> element("#context-accept-selected-scope-override")
    |> render_click()

    assert has_element?(view, "#group-row-accepted-badge-0", "OK")
    assert has_element?(view, "#group-pad-accepted-hint-0-0", "R1 OK")
    assert has_element?(view, "#group-pad-accepted-hint-0-1", "R1 OK")

    render_hook(view, "open_board_context_menu", %{"x" => "150", "y" => "150"})

    refute has_element?(view, "#context-accept-selected-scope-override")
    assert has_element?(view, "#context-remove-selected-scope-override")

    view
    |> element("#context-remove-selected-scope-override")
    |> render_click()

    refute has_element?(view, "#group-row-accepted-badge-0")
    refute has_element?(view, "#group-pad-accepted-hint-0-0")
    refute has_element?(view, "#group-pad-accepted-hint-0-1")
  end

  test "extra empty row can be accepted via row scope", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Extra Empty Row Acceptance")

    assert {:ok, %{matrix: _leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, _follower_after_extra_row} =
             ChordMatrices.insert_row_after(follower_record.id, 0)

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    assert has_element?(view, "#group-row-extra-badge-1", "EXTRA")

    view
    |> element("#group-row-header-1")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "160", "y" => "160"})

    assert has_element?(view, "#context-accept-selected-scope-override")

    view
    |> element("#context-accept-selected-scope-override")
    |> render_click()

    refute has_element?(view, "#group-row-extra-badge-1")
    assert has_element?(view, "#context-remove-selected-scope-override")
  end

  test "missing ghost row can be manually accepted and acceptance removed", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Missing Row Acceptance")

    assert {:ok, %{matrix: _leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 1)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 1)

    assert {:ok, _follower_after_remove} = ChordMatrices.remove_row(follower_record.id, 1)

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    assert has_element?(view, "#group-row-header-ghost-1")

    assert has_element?(view, "#group-row-missing-badge-1", "MISSING")

    view
    |> element("#group-accept-missing-row-1")
    |> render_click()

    assert has_element?(view, "#group-remove-missing-row-acceptance-1")

    view
    |> element("#group-remove-missing-row-acceptance-1")
    |> render_click()

    assert has_element?(view, "#group-accept-missing-row-1")
    assert has_element?(view, "#group-row-missing-badge-1", "MISSING")
  end

  test "right click context menu follows clicked pad selection", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Right Click")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 2)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 2)

    assert {:ok, _leader_after} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    view
    |> element("#group-pad-0-1")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "100", "y" => "100"})
    refute has_element?(view, "#context-accept-selected-override")

    render_hook(view, "open_board_context_menu", %{
      "x" => "120",
      "y" => "120",
      "row" => "0",
      "col" => "0"
    })

    assert has_element?(view, "#context-accept-selected-override")
  end

  test "clearing a pad assignment removes manual acceptance on that pad", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Clear Pad Acceptance")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, _leader_after} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    assert {:ok, _follower_after} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               0,
               0,
               chord(:d, :min7),
               %{}
             )

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    view
    |> element("#group-pad-0-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    view
    |> element("#context-accept-selected-override")
    |> render_click()

    assert has_element?(view, "#group-pad-accepted-hint-0-0")

    render_hook(view, "open_board_context_menu", %{"x" => "130", "y" => "130"})

    view
    |> element("#context-clear-selection")
    |> render_click()

    refute has_element?(view, "#group-pad-accepted-hint-0-0")

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert active_set_record(persisted_group).manual_acceptances == %{}
  end

  test "removing a row drops manual acceptances on removed pads", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Remove Row Acceptance")

    assert {:ok, %{matrix: leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 1)

    assert {:ok, %{matrix: follower_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 1)

    assert {:ok, _leader_after} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               1,
               0,
               chord(:c, :maj7),
               %{}
             )

    assert {:ok, _follower_after} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               1,
               0,
               chord(:d, :min7),
               %{}
             )

    {:ok, view, _html} =
      live(conn, ~p"/chord-matrix-groups/#{group.id}?matrix_id=#{follower_record.id}")

    view
    |> element("#group-pad-1-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    view
    |> element("#context-accept-selected-override")
    |> render_click()

    assert has_element?(view, "#group-pad-accepted-hint-1-0")

    view
    |> element("#group-row-header-1")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "160", "y" => "160", "row_scope" => "1"})

    view
    |> element("#context-row-remove")
    |> render_click()

    refute has_element?(view, "#group-pad-accepted-hint-1-0")

    assert {:ok, persisted_group} = ChordMatrixFolders.fetch_group(group.id)
    assert active_set_record(persisted_group).manual_acceptances == %{}
  end

  test "row progression overflow can discard trailing chords", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Overflow Discard")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 1, 0, chord(:f, :maj7), %{})

    assert {:ok, progression} =
             ChordProgressions.create_progression(
               "Overflow Row",
               "",
               [chord(:c, :maj7), chord(:d, :min7), chord(:e, :min7)]
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140", "row_scope" => "0"})

    view
    |> element("#context-assign-selection")
    |> render_click()

    view
    |> form("#selection-assign-form", %{
      "selection_assign" => %{"progression_id" => progression.id, "chord_index" => "0"}
    })
    |> render_submit()

    assert has_element?(view, "#bulk-assign-modal")

    view
    |> element("#bulk-assign-confirm")
    |> render_click()

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_quality(updated_matrix, 0, 0) == :maj7
    assert pad_root(updated_matrix, 0, 0) == :c
    assert pad_quality(updated_matrix, 0, 1) == :min7
    assert pad_root(updated_matrix, 0, 1) == :d
    assert pad_quality(updated_matrix, 1, 0) == :maj7
    assert pad_root(updated_matrix, 1, 0) == :f
  end

  test "row progression overflow can continue into next rows", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Overflow Continue")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 1, 0, chord(:f, :maj7), %{})

    assert {:ok, progression} =
             ChordProgressions.create_progression(
               "Overflow Row Continue",
               "",
               [chord(:c, :maj7), chord(:d, :min7), chord(:e, :min7)]
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "160", "y" => "160", "row_scope" => "0"})

    view
    |> element("#context-assign-selection")
    |> render_click()

    view
    |> form("#selection-assign-form", %{
      "selection_assign" => %{"progression_id" => progression.id, "chord_index" => "0"}
    })
    |> render_submit()

    assert has_element?(view, "#bulk-assign-modal")

    view
    |> element("#bulk-assign-continue")
    |> render_click()

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_quality(updated_matrix, 0, 0) == :maj7
    assert pad_root(updated_matrix, 0, 0) == :c
    assert pad_quality(updated_matrix, 0, 1) == :min7
    assert pad_root(updated_matrix, 0, 1) == :d
    assert pad_quality(updated_matrix, 1, 0) == :min7
    assert pad_root(updated_matrix, 1, 0) == :e
  end

  test "column progression overflow can discard trailing chords", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Column Overflow Discard")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 1, chord(:f, :maj7), %{})

    assert {:ok, progression} =
             ChordProgressions.create_progression(
               "Overflow Column",
               "",
               [chord(:c, :maj7), chord(:d, :min7), chord(:e, :min7)]
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-column-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{
      "x" => "140",
      "y" => "140",
      "column_scope" => "0"
    })

    view
    |> element("#context-assign-selection")
    |> render_click()

    view
    |> form("#selection-assign-form", %{
      "selection_assign" => %{"progression_id" => progression.id, "chord_index" => "0"}
    })
    |> render_submit()

    assert has_element?(view, "#bulk-assign-modal")

    view
    |> element("#bulk-assign-confirm")
    |> render_click()

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_quality(updated_matrix, 0, 0) == :maj7
    assert pad_root(updated_matrix, 0, 0) == :c
    assert pad_quality(updated_matrix, 1, 0) == :min7
    assert pad_root(updated_matrix, 1, 0) == :d
    assert pad_quality(updated_matrix, 0, 1) == :maj7
    assert pad_root(updated_matrix, 0, 1) == :f
  end

  test "column progression overflow can continue into next columns", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Column Overflow Continue")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 1, chord(:f, :maj7), %{})

    assert {:ok, progression} =
             ChordProgressions.create_progression(
               "Overflow Column Continue",
               "",
               [chord(:c, :maj7), chord(:d, :min7), chord(:e, :min7)]
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-column-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{
      "x" => "160",
      "y" => "160",
      "column_scope" => "0"
    })

    view
    |> element("#context-assign-selection")
    |> render_click()

    view
    |> form("#selection-assign-form", %{
      "selection_assign" => %{"progression_id" => progression.id, "chord_index" => "0"}
    })
    |> render_submit()

    assert has_element?(view, "#bulk-assign-modal")

    view
    |> element("#bulk-assign-continue")
    |> render_click()

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_quality(updated_matrix, 0, 0) == :maj7
    assert pad_root(updated_matrix, 0, 0) == :c
    assert pad_quality(updated_matrix, 1, 0) == :min7
    assert pad_root(updated_matrix, 1, 0) == :d
    assert pad_quality(updated_matrix, 0, 1) == :min7
    assert pad_root(updated_matrix, 0, 1) == :e
  end

  test "toggles play mode globally on group", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Group Play Mode")

    assert {:ok, %{matrix: _leader_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    assert has_element?(view, "#toggle-group-play-mode[aria-checked='true']", "Group Play Mode")

    view
    |> element("#toggle-group-play-mode")
    |> render_click()

    assert has_element?(view, "#toggle-group-play-mode[aria-checked='false']", "Group Play Mode")
    assert {:ok, toggled_group} = ChordMatrixFolders.fetch_group(group.id)
    assert toggled_group.group_play_mode == false

    view
    |> element("#toggle-group-play-mode")
    |> render_click()

    assert has_element?(view, "#toggle-group-play-mode[aria-checked='true']", "Group Play Mode")
    assert {:ok, toggled_back_group} = ChordMatrixFolders.fetch_group(group.id)
    assert toggled_back_group.group_play_mode == true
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

    refute has_element?(
             view,
             "#matrix-settings-form input[name='matrix_settings[pad_silence_mbeats]']"
           )

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Set C",
        "description" => "Group presets for set C"
      }
    })
    |> render_submit()

    assert render(view) =~ "Group matrix settings updated"
    assert render(view) =~ "Group presets for set C"

    assert {:ok, group_after_settings} = ChordMatrixFolders.fetch_group(group.id)
    assert group_after_settings.description == "Group presets for set C"

    assert has_element?(view, "h3", "Performance Presets")
    refute has_element?(view, "h3", "Sample Presets")

    view
    |> element("#group-open-add-preset-modal")
    |> render_click()

    assert has_element?(view, "#group-preset-edit-modal")

    assert has_element?(
             view,
             "#group-edit-preset-form input[name='preset_edit[pad_sound_mbeats]'][value='4000']"
           )

    assert has_element?(
             view,
             "#group-edit-preset-form input[name='preset_edit[pad_silence_mbeats]'][value='0']"
           )

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Alt",
        "pad_sound_mbeats" => "3000",
        "pad_silence_mbeats" => "5000",
        "blueprint_id" => "dynamic_voicing__alternating_wander"
      }
    })
    |> render_submit()

    assert render(view) =~ "Preset added"
    assert render(view) =~ "Alt"

    assert {:ok, refreshed_group} = ChordMatrixFolders.fetch_group(group.id)

    added_preset =
      refreshed_group
      |> active_preset_set_record()
      |> Map.get(:presets, [])
      |> Enum.find(&(&1.name == "Alt"))

    assert is_map(added_preset)
    assert added_preset.pad_silence_mbeats == 5000

    assert has_element?(view, "#group-preset-pad-#{added_preset.id}", "Alt")

    view
    |> element("#group-preset-pad-#{added_preset.id}")
    |> render_click()

    assert {:ok, activated_group} = ChordMatrixFolders.fetch_group(group.id)

    assert active_preset_set_record(activated_group).active_preset_id == added_preset.id

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "180",
      "y" => "220",
      "preset_id" => added_preset.id
    })

    assert has_element?(view, "#preset-pad-context-menu")

    view
    |> element("#preset-pad-context-toggle-color-options")
    |> render_click()

    view
    |> element("#preset-pad-color-option-teal")
    |> render_click()

    assert render(view) =~ "Preset pad color updated"

    assert {:ok, recolored_group} = ChordMatrixFolders.fetch_group(group.id)

    recolored_preset =
      recolored_group
      |> active_preset_set_record()
      |> Map.get(:presets, [])
      |> Enum.find(&(&1.id == added_preset.id))

    assert recolored_preset.color == "teal"

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "200",
      "y" => "220",
      "preset_id" => added_preset.id
    })

    view
    |> element("#preset-pad-context-edit")
    |> render_click()

    assert has_element?(view, "#group-preset-edit-modal")

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Alt Updated",
        "pad_sound_mbeats" => "2500",
        "pad_silence_mbeats" => "4500",
        "blueprint_id" => "dynamic_voicing__alternating_wander"
      }
    })
    |> render_submit()

    refute has_element?(view, "#group-preset-edit-modal")
    assert render(view) =~ "Preset updated"
    assert render(view) =~ "Alt Updated"

    assert {:ok, edited_group} = ChordMatrixFolders.fetch_group(group.id)
    matrix_set_id = edited_group.active_set_id
    preset_set_id = edited_group.active_preset_set_id

    edited_preset =
      edited_group
      |> active_preset_set_record()
      |> Map.get(:presets, [])
      |> Enum.find(&(&1.id == added_preset.id))

    assert edited_preset.name == "Alt Updated"
    assert edited_preset.pad_sound_mbeats == 2500
    assert edited_preset.pad_silence_mbeats == 4500

    view
    |> element("#open-sample-presets-modal")
    |> render_click()

    assert has_element?(view, "#sample-presets-modal")

    assert has_element?(
             view,
             "#sample-presets-download-all[href='/exports/group/#{group.id}/samples.zip']",
             "Download All"
           )

    view
    |> element(
      "#sample-grid-create-#{matrix_set_id}-#{preset_set_id}-#{matrix_record.id}-#{added_preset.id}"
    )
    |> render_click()

    assert render(view) =~ "Sample created"

    assert has_element?(
             view,
             "#sample-grid-open-#{matrix_set_id}-#{preset_set_id}-#{matrix_record.id}-#{added_preset.id}",
             "Open"
           )

    view
    |> element(
      "#sample-grid-delete-#{matrix_set_id}-#{preset_set_id}-#{matrix_record.id}-#{added_preset.id}"
    )
    |> render_click()

    assert render(view) =~ "Deleted 1 sample(s)"
  end

  test "shows arp sequencer editor in group preset modal", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set ArpSeq Preset UI")

    assert {:ok, %{matrix: _matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-open-add-preset-modal")
    |> render_click()

    assert has_element?(view, "#group-preset-edit-modal")

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Arp Preset",
        "pad_sound_mbeats" => "4000",
        "pad_silence_mbeats" => "0",
        "blueprint_id" => "arp_seq__step_sequencer"
      }
    })
    |> render_change()

    assert has_element?(view, "#group-edit-preset-arp-seq-editor")
    assert has_element?(view, "#group-edit-preset-arp-seq-grid")
    assert has_element?(view, "input[name='preset_edit[additional][length]']")
    assert has_element?(view, "input[name='preset_edit[additional][note_length_mbeats]']")
    assert has_element?(view, "input[name='preset_edit[additional][step_1_note]']")
    assert has_element?(view, "input[name='preset_edit[additional][step_1_microtiming]']")
  end

  test "shows arp sequencer editor when editing existing arpseq preset", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set ArpSeq Preset Edit Visibility")

    assert {:ok, %{matrix: _matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-open-add-preset-modal")
    |> render_click()

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Arp Existing",
        "pad_sound_mbeats" => "4000",
        "pad_silence_mbeats" => "0",
        "blueprint_id" => "arp_seq__step_sequencer"
      }
    })
    |> render_submit()

    assert render(view) =~ "Preset added"

    assert {:ok, refreshed_group} = ChordMatrixFolders.fetch_group(group.id)

    existing_preset =
      refreshed_group
      |> active_preset_set_record()
      |> Map.get(:presets, [])
      |> Enum.find(&(&1.name == "Arp Existing"))

    assert is_map(existing_preset)

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "180",
      "y" => "220",
      "preset_id" => existing_preset.id
    })

    view
    |> element("#preset-pad-context-edit")
    |> render_click()

    assert has_element?(view, "#group-preset-edit-modal")
    assert has_element?(view, "#group-edit-preset-arp-seq-editor")
    assert has_element?(view, "#group-edit-preset-arp-seq-grid")
    assert has_element?(view, "#group-edit-preset-arp-randomize-steps-button")
    assert has_element?(view, "#group-edit-preset-arp-randomize-active-notes-button")
    assert has_element?(view, "#group-edit-preset-arp-increase-active-notes-linearly-button")
    assert has_element?(view, "#group-edit-preset-arp-randomize-active-microtiming-button")
    assert has_element?(view, "#group-edit-preset-arp-reset-active-microtiming-button")
    assert has_element?(view, "#group-edit-preset-arp-fill-all-steps-button")

    view
    |> element("#group-edit-preset-arp-fill-all-steps-button")
    |> render_click()

    assert render(view) =~ "Filled all sequencer steps"
  end

  test "group arp seq editor reflects configured length beyond 16", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set ArpSeq 32 Steps")

    assert {:ok, %{matrix: _matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-open-add-preset-modal")
    |> render_click()

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Arp 32",
        "pad_sound_mbeats" => "4000",
        "pad_silence_mbeats" => "0",
        "blueprint_id" => "arp_seq__step_sequencer"
      }
    })
    |> render_change()

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Arp 32",
        "pad_sound_mbeats" => "4000",
        "pad_silence_mbeats" => "0",
        "blueprint_id" => "arp_seq__step_sequencer",
        "additional" => %{
          "length" => "32"
        }
      }
    })
    |> render_change()

    assert has_element?(view, "input[name='preset_edit[additional][step_32_note]']")
    refute has_element?(view, "input[name='preset_edit[additional][step_33_note]']")
  end

  test "supports edit and delete from preset pad context menu", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Context Preset Actions")

    assert {:ok, %{matrix: _matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-open-add-preset-modal")
    |> render_click()

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Context Alt",
        "pad_sound_mbeats" => "2200",
        "pad_silence_mbeats" => "4400",
        "blueprint_id" => "dynamic_voicing__alternating_wander"
      }
    })
    |> render_submit()

    assert {:ok, refreshed_group} = ChordMatrixFolders.fetch_group(group.id)

    added_preset =
      refreshed_group
      |> active_preset_set_record()
      |> Map.get(:presets, [])
      |> Enum.find(&(&1.name == "Context Alt"))

    assert is_map(added_preset)

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "140",
      "y" => "220",
      "preset_id" => added_preset.id
    })

    assert has_element?(view, "#preset-pad-context-menu")

    view
    |> element("#preset-pad-context-edit")
    |> render_click()

    assert has_element?(view, "#group-preset-edit-modal")

    view
    |> element("#group-preset-edit-modal-close")
    |> render_click()

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "160",
      "y" => "240",
      "preset_id" => added_preset.id
    })

    view
    |> element("#preset-pad-context-delete")
    |> render_click()

    assert render(view) =~ "Preset deleted"
    refute has_element?(view, "#group-preset-pad-#{added_preset.id}")
  end

  test "copies and pastes full preset data across preset sets via context menu", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Preset Copy Paste")

    assert {:ok, initial_group} = ChordMatrixFolders.fetch_group(group.id)
    initial_set = active_preset_set_record(initial_group)
    initial_preset = List.first(initial_set.presets)
    assert is_map(initial_preset)

    source_attrs =
      initial_preset
      |> Map.put(:name, "Source Default Renamed")
      |> Map.put(:pad_sound_mbeats, 2300)
      |> Map.put(:pad_silence_mbeats, 4600)

    assert {:ok, _group_after_update} =
             ChordMatrixFolders.update_group_preset(group.id, initial_preset.id, source_attrs)

    assert {:ok, _group_after_set_create} =
             ChordMatrixFolders.create_group_preset_set(group.id, "Set 2", "")

    assert {:ok, group_with_two_sets} = ChordMatrixFolders.fetch_group(group.id)

    set_one = Enum.find(group_with_two_sets.preset_sets, &(&1.name == "Set 1"))
    set_two = Enum.find(group_with_two_sets.preset_sets, &(&1.name == "Set 2"))
    assert is_map(set_one)
    assert is_map(set_two)
    source_preset_id = List.first(set_one.presets).id
    target_preset_id = List.first(set_two.presets).id

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "120",
      "y" => "150",
      "preset_id" => source_preset_id,
      "set_id" => set_one.id
    })

    view
    |> element("#preset-pad-context-copy")
    |> render_click()

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "160",
      "y" => "180",
      "preset_id" => target_preset_id,
      "set_id" => set_two.id
    })

    view
    |> element("#preset-pad-context-paste")
    |> render_click()

    assert render(view) =~ "Preset pasted"

    assert {:ok, copied_group} = ChordMatrixFolders.fetch_group(group.id)

    copied_set_one = Enum.find(copied_group.preset_sets, &(&1.id == set_one.id))
    copied_set_two = Enum.find(copied_group.preset_sets, &(&1.id == set_two.id))

    source_preset = Enum.find(copied_set_one.presets, &(&1.id == source_preset_id))
    target_preset = Enum.find(copied_set_two.presets, &(&1.id == target_preset_id))

    assert source_preset.name == "Source Default Renamed"
    assert target_preset.name == source_preset.name
    assert target_preset.machine == source_preset.machine
    assert target_preset.pad_sound_mbeats == source_preset.pad_sound_mbeats
    assert target_preset.pad_silence_mbeats == source_preset.pad_silence_mbeats
  end

  test "supports create edit activate and delete for preset sets", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Preset Sets")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-preset-set-new")
    |> render_click()

    assert render(view) =~ "New preset set created"

    assert {:ok, after_create} = ChordMatrixFolders.fetch_group(group.id)
    assert length(after_create.preset_sets) == 2

    created_set =
      Enum.find(after_create.preset_sets, fn preset_set ->
        preset_set.id == after_create.active_preset_set_id
      end)

    assert is_map(created_set)

    view
    |> element(
      "button[phx-click='open_edit_group_preset_set_modal'][phx-value-set_id='#{created_set.id}']"
    )
    |> render_click()

    assert has_element?(view, "#group-preset-set-edit-modal")

    view
    |> form("#group-preset-set-edit-form", %{
      "preset_set" => %{
        "set_id" => created_set.id,
        "name" => "Set B",
        "description" => "Performance variants"
      }
    })
    |> render_submit()

    assert render(view) =~ "Preset set updated"

    assert {:ok, after_edit} = ChordMatrixFolders.fetch_group(group.id)

    edited_set =
      Enum.find(after_edit.preset_sets, fn preset_set ->
        preset_set.id == created_set.id
      end)

    assert edited_set.name == "Set B"
    assert edited_set.description == "Performance variants"

    default_set = Enum.find(after_edit.preset_sets, &(&1.id != created_set.id))
    assert is_map(default_set)
    default_set_preset_id = default_set.presets |> List.first() |> Map.fetch!(:id)

    view
    |> element("#group-preset-pad-#{default_set.id}-#{default_set_preset_id}")
    |> render_click()

    assert {:ok, after_activate} = ChordMatrixFolders.fetch_group(group.id)
    assert after_activate.active_preset_set_id == default_set.id

    view
    |> element("#delete-group-preset-set-#{created_set.id}")
    |> render_click()

    assert has_element?(view, "#delete-preset-set-modal")

    view
    |> element("#delete-preset-set-confirm")
    |> render_click()

    assert render(view) =~ "Preset set deleted"

    assert {:ok, after_delete} = ChordMatrixFolders.fetch_group(group.id)
    assert length(after_delete.preset_sets) == 1
    assert Enum.all?(after_delete.preset_sets, &(&1.id != created_set.id))
  end

  test "preset set validity follows current leader pad sound", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Preset Validity")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-open-add-preset-modal")
    |> render_click()

    view
    |> form("#group-edit-preset-form", %{
      "preset_edit" => %{
        "name" => "Long",
        "pad_sound_mbeats" => "2000",
        "pad_silence_mbeats" => "6000",
        "blueprint_id" => "dynamic_voicing__alternating_wander"
      }
    })
    |> render_submit()

    assert {:ok, group_after_add} = ChordMatrixFolders.fetch_group(group.id)
    active_set_after_add = active_preset_set_record(group_after_add)

    added_preset = Enum.find(active_set_after_add.presets, &(&1.name == "Long"))
    assert is_map(added_preset)
    assert active_set_after_add.validity.status == :invalid
    assert added_preset.id in active_set_after_add.validity.invalid_preset_ids

    render_hook(view, "open_group_preset_pad_context_menu", %{
      "x" => "180",
      "y" => "220",
      "preset_id" => added_preset.id,
      "set_id" => active_set_after_add.id
    })

    view
    |> element("#preset-pad-context-make-leader")
    |> render_click()

    assert {:ok, group_after_leader} = ChordMatrixFolders.fetch_group(group.id)
    active_set_after_leader = active_preset_set_record(group_after_leader)

    default_preset_id =
      active_set_after_leader.presets
      |> Enum.find(&(&1.id != added_preset.id))
      |> Map.fetch!(:id)

    assert active_set_after_leader.leader_preset_id == added_preset.id
    assert active_set_after_leader.validity.status == :invalid
    assert default_preset_id in active_set_after_leader.validity.invalid_preset_ids
  end

  test "specify progression modal generation transforms do not crash", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Generation Transforms")

    assert {:ok, %{matrix: _matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    view
    |> element("#context-specify-progression")
    |> render_click()

    assert has_element?(view, "#specify-progression-form")

    view
    |> element("button[title='Append Chord']")
    |> render_click()

    assert render(view) =~ "Transform 1: Append Chord"

    view
    |> element("button[title='Append Scale-Generated Chords']")
    |> render_click()

    assert render(view) =~ "Append Scale-Generated Chords"
  end

  test "specify progression transpose_all accepts negative semitones", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Transpose Negative")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140"})

    view
    |> element("#context-specify-progression")
    |> render_click()

    view
    |> element("button[title='Append Chord']")
    |> render_click()

    view
    |> element("button[title='Transpose All']")
    |> render_click()

    view
    |> form("#specify-progression-form", %{
      "specify_progression" => %{
        "transforms" => %{
          "0" => %{"id" => "append_chord"},
          "1" => %{"id" => "transpose_all", "opts" => %{"semitones" => "-2"}}
        }
      }
    })
    |> render_change()

    view
    |> element("button", "Apply Stage 2 To Chord Matrix")
    |> render_click()

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_root(updated_matrix, 0, 0) == :a_sharp
  end

  test "specify progression keeps stage 0 seeded chords when transpose value changes", %{
    conn: conn
  } do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Stage 0 Seed Persistence")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 0, chord(:c, :maj7), %{})

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "160", "y" => "160"})

    view
    |> element("#context-specify-progression")
    |> render_click()

    assert render(view) =~ "Loaded from current row/column assignments."
    assert render(view) =~ "Cmaj7"

    view
    |> element("button[title='Transpose All']")
    |> render_click()

    view
    |> form("#specify-progression-form", %{
      "specify_progression" => %{
        "transforms" => %{
          "0" => %{"id" => "transpose_all", "opts" => %{"semitones" => "-2"}}
        }
      }
    })
    |> render_change()

    assert render(view) =~ "Loaded from current row/column assignments."
    assert render(view) =~ "Cmaj7"
  end

  test "pasting copied row into pad requires confirmation and uses first chord", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Copy Row To Pad")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 0, chord(:c, :maj7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 1, chord(:d, :min7), %{})

    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 0, "A")
    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 1, "B")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    view
    |> element("#context-copy-selection")
    |> render_click()

    view
    |> element("#group-pad-1-1")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140"})

    view
    |> element("#context-paste-selection")
    |> render_click()

    assert has_element?(view, "#board-paste-confirm-modal")
    assert render(view) =~ "Chord to assign"
    assert render(view) =~ "Cmaj7"

    view
    |> element("#board-paste-confirm-apply")
    |> render_click()

    refute has_element?(view, "#board-paste-confirm-modal")

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_root(updated_matrix, 1, 1) == :c
    assert pad_cluster(updated_matrix, 1, 1) == "A"
  end

  test "pasting copied pad into row requires confirmation and clears other row pads", %{
    conn: conn
  } do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Copy Pad To Row")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 2)

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 0, chord(:c, :maj7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 1, 0, chord(:e, :maj7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 1, 1, chord(:f, :maj7), %{})

    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 0, "G")
    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 1, 0, "C")
    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 1, 1, "D")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-pad-0-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "150", "y" => "150"})

    view
    |> element("#context-copy-selection")
    |> render_click()

    view
    |> element("#group-row-header-1")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "170", "y" => "170"})

    view
    |> element("#context-paste-selection")
    |> render_click()

    assert has_element?(view, "#board-paste-confirm-modal")

    view
    |> element("#board-paste-confirm-apply")
    |> render_click()

    refute has_element?(view, "#board-paste-confirm-modal")

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_root(updated_matrix, 1, 0) == :c
    assert pad_cluster(updated_matrix, 1, 0) == "G"
    assert is_nil(pad_root(updated_matrix, 1, 1))
  end

  test "pasting copied row into column confirms truncation with pasted and discarded chords", %{
    conn: conn
  } do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Copy Row To Column Truncate")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 3)

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 0, chord(:c, :maj7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 1, chord(:d, :min7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 2, chord(:e, :maj7), %{})

    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 0, "A")
    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 1, "B")
    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 2, "C")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    view
    |> element("#context-copy-selection")
    |> render_click()

    view
    |> element("#group-column-header-2")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140"})

    view
    |> element("#context-paste-selection")
    |> render_click()

    assert has_element?(view, "#board-paste-confirm-modal")
    assert render(view) =~ "Will Paste (2)"
    assert render(view) =~ "Will Be Discarded (1)"
    assert render(view) =~ "Cmaj7"
    assert render(view) =~ "Dm7"
    assert render(view) =~ "Emaj7"

    view
    |> element("#board-paste-confirm-apply")
    |> render_click()

    refute has_element?(view, "#board-paste-confirm-modal")

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert pad_root(updated_matrix, 0, 2) == :c
    assert pad_root(updated_matrix, 1, 2) == :d
    assert pad_cluster(updated_matrix, 0, 2) == "A"
    assert pad_cluster(updated_matrix, 1, 2) == "B"
  end

  test "pasting copied sparse row into row preserves original slot order", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Set Copy Sparse Row To Row")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 2, 4)

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 0, chord(:c, :maj7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 2, chord(:e, :min7), %{})

    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 0, "A")
    assert {:ok, _updated_matrix} = ChordMatrices.update_pad_cluster(matrix_record.id, 0, 2, "C")

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 1, 0, chord(:f, :maj7), %{})

    assert {:ok, _updated_matrix} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 1, 1, chord(:g, :maj7), %{})

    {:ok, view, _html} = live(conn, ~p"/chord-matrix-groups/#{group.id}")

    view
    |> element("#group-row-header-0")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "120", "y" => "120"})

    view
    |> element("#context-copy-selection")
    |> render_click()

    view
    |> element("#group-row-header-1")
    |> render_click()

    render_hook(view, "open_board_context_menu", %{"x" => "140", "y" => "140"})

    view
    |> element("#context-paste-selection")
    |> render_click()

    assert {:ok, updated_matrix} = ChordMatrices.fetch_chord_matrix(matrix_record.id)

    assert pad_root(updated_matrix, 1, 0) == :c
    assert is_nil(pad_root(updated_matrix, 1, 1))
    assert pad_root(updated_matrix, 1, 2) == :e
    assert is_nil(pad_root(updated_matrix, 1, 3))

    assert pad_cluster(updated_matrix, 1, 0) == "A"
    assert is_nil(pad_cluster(updated_matrix, 1, 1))
    assert pad_cluster(updated_matrix, 1, 2) == "C"
    assert is_nil(pad_cluster(updated_matrix, 1, 3))
  end

  defp chord(root, quality) do
    ChordSpec.new!(%{
      harmonic_identity: %{root: root, quality: quality},
      octave: 4,
      inversion: 0
    })
  end

  defp active_set_record(group) do
    Enum.find(group.sets, &(&1.id == group.active_set_id)) || List.first(group.sets)
  end

  defp active_preset_set_record(group) do
    Enum.find(group.preset_sets, &(&1.id == group.active_preset_set_id)) ||
      List.first(group.preset_sets)
  end

  defp pad_quality(matrix_record, row, column) do
    with %{chord_spec: chord_spec} <-
           Map.get(matrix_record.chord_matrix.assignments, {row, column}) do
      chord_spec.harmonic_identity.quality
    end
  end

  defp pad_root(matrix_record, row, column) do
    with %{chord_spec: chord_spec} <-
           Map.get(matrix_record.chord_matrix.assignments, {row, column}) do
      chord_spec.harmonic_identity.root
    end
  end

  defp pad_cluster(matrix_record, row, column) do
    with %{cluster: cluster} <-
           Map.get(matrix_record.chord_matrix.assignments, {row, column}) do
      cluster
    end
  end
end
