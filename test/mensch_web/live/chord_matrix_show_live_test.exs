defmodule MenschWeb.ChordMatrixShowLiveTest do
  use MenschWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders
  alias Mensch.ChordProgressions
  alias Mensch.Harmony.ChordSpec
  alias Mensch.SampleDb

  setup do
    original_matrices_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_groups_dir = Application.get_env(:mensch, :chord_matrix_folders_dir)
    original_progressions_dir = Application.get_env(:mensch, :chord_progressions_dir)
    original_samples_dir = Application.get_env(:mensch, :samples_dir)

    matrices_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_show_matrices_#{System.unique_integer([:positive])}"
      )

    progressions_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_show_progressions_#{System.unique_integer([:positive])}"
      )

    groups_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_show_groups_#{System.unique_integer([:positive])}"
      )

    samples_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_show_samples_#{System.unique_integer([:positive])}"
      )

    Application.put_env(:mensch, :chord_matrices_dir, matrices_dir)
    Application.put_env(:mensch, :chord_matrix_folders_dir, groups_dir)
    Application.put_env(:mensch, :chord_progressions_dir, progressions_dir)
    Application.put_env(:mensch, :samples_dir, samples_dir)

    File.mkdir_p!(matrices_dir)
    File.mkdir_p!(groups_dir)
    File.mkdir_p!(progressions_dir)
    File.mkdir_p!(samples_dir)

    on_exit(fn ->
      if original_matrices_dir do
        Application.put_env(:mensch, :chord_matrices_dir, original_matrices_dir)
      else
        Application.delete_env(:mensch, :chord_matrices_dir)
      end

      if original_groups_dir do
        Application.put_env(:mensch, :chord_matrix_folders_dir, original_groups_dir)
      else
        Application.delete_env(:mensch, :chord_matrix_folders_dir)
      end

      if original_progressions_dir do
        Application.put_env(:mensch, :chord_progressions_dir, original_progressions_dir)
      else
        Application.delete_env(:mensch, :chord_progressions_dir)
      end

      if original_samples_dir do
        Application.put_env(:mensch, :samples_dir, original_samples_dir)
      else
        Application.delete_env(:mensch, :samples_dir)
      end

      File.rm_rf(matrices_dir)
      File.rm_rf(groups_dir)
      File.rm_rf(progressions_dir)
      File.rm_rf(samples_dir)
    end)

    :ok
  end

  test "assigns and clears a pad chord from progression side panel", %{conn: conn} do
    assert {:ok, progression_record} =
             ChordProgressions.create_progression(
               "Source Progression",
               "",
               [chord(:c, :maj7), chord(:g, :min7)]
             )

    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#pad-0-0")
    |> render_click()

    view
    |> element("#toggle-progression-#{progression_record.id}")
    |> render_click()

    assert has_element?(view, "#assign-#{progression_record.id}-1")

    view
    |> element("#assign-#{progression_record.id}-1")
    |> render_click()

    assert render(view) =~ "Assigned chord to pad"
    assert has_element?(view, "#chord-matrix-active-keyboard")
    assert render(view) =~ "Selected pad"

    assert {:ok, persisted_after_assign} = ChordMatrices.fetch_chord_matrix(matrix_record.id)

    assignment = persisted_after_assign.chord_matrix.assignments[{0, 0}]
    assert assignment != nil
    assert ChordSpec.root(assignment.chord_spec) == :g

    view
    |> render_hook("clear_selection_assignments", %{})

    assert render(view) =~ "Pad assignment cleared"

    assert {:ok, persisted_after_clear} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert Map.get(persisted_after_clear.chord_matrix.assignments, {0, 0}) == nil
  end

  test "shows default bpm and allows updating it", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert render(view) =~ "120 BPM"

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Chord Matrix #{matrix_record.id}",
        "bpm" => "138",
        "frame_mbeats" => "50",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "4",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Matrix settings updated"
    assert render(view) =~ "138 BPM"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.bpm == 138
  end

  test "shows default matrix name and allows updating it", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert render(view) =~ "Chord Matrix #{matrix_record.id}"

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Verse Matrix",
        "bpm" => "120",
        "frame_mbeats" => "50",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "4",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Matrix settings updated"
    assert render(view) =~ "Verse Matrix"
    assert render(view) =~ "ID #{matrix_record.id}"

    assert has_element?(view, "input[name='matrix_settings[name]'][value='Verse Matrix']")

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.name == "Verse Matrix"
  end

  test "rejects blank matrix name updates", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "   ",
        "bpm" => "120",
        "frame_mbeats" => "50",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "4",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Name is required"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.name == "Chord Matrix #{matrix_record.id}"
  end

  test "rejects invalid bpm updates", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Chord Matrix #{matrix_record.id}",
        "bpm" => "0",
        "frame_mbeats" => "50",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "4",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Matrix settings must be positive integers"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.bpm == 120
  end

  test "shows default pad sound and allows updating it", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert render(view) =~ "Active Preset Default"

    view
    |> element("#open-preset-editor-modal-preset_default")
    |> render_click()

    view
    |> form("#preset-settings-modal-form", %{
      "chord_matrix" => %{"pad_sound_mbeats" => "3000"},
      "machine" => %{"blueprint_id" => "progression__alternating_wander__dv1"}
    })
    |> render_submit()

    assert render(view) =~ "Active preset settings updated"
    assert has_element?(view, "#chord_matrix_pad_sound_mbeats_modal[value='3000']")

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.pad_sound_mbeats == 3000
  end

  test "shows default frame mbeats and allows updating it", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert render(view) =~ "Frame 50 mbeats"

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Chord Matrix #{matrix_record.id}",
        "bpm" => "120",
        "frame_mbeats" => "25",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "4",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Matrix settings updated"
    assert render(view) =~ "Frame 25 mbeats"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.frame_mbeats == 25
  end

  test "rejects invalid frame mbeats updates", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Chord Matrix #{matrix_record.id}",
        "bpm" => "120",
        "frame_mbeats" => "30",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "4",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Frame mbeats must be a positive divisor of 1000"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.frame_mbeats == 50
  end

  test "rejects invalid pad sound updates", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#open-preset-editor-modal-preset_default")
    |> render_click()

    view
    |> form("#preset-settings-modal-form", %{
      "chord_matrix" => %{"pad_sound_mbeats" => "0"},
      "machine" => %{"blueprint_id" => "progression__alternating_wander__dv1"}
    })
    |> render_submit()

    assert render(view) =~ "Pad sound must be a positive integer"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.pad_sound_mbeats == 4000
  end

  test "shows default time signature and allows updating it", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert render(view) =~ "TS 4/4"

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Chord Matrix #{matrix_record.id}",
        "bpm" => "120",
        "frame_mbeats" => "50",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "7",
        "time_signature_denominator" => "8"
      }
    })
    |> render_submit()

    assert render(view) =~ "Matrix settings updated"
    assert render(view) =~ "TS 7/8"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.time_signature == {7, 8}
  end

  test "rejects invalid time signature updates", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#open-matrix-settings-modal")
    |> render_click()

    view
    |> form("#matrix-settings-form", %{
      "matrix_settings" => %{
        "name" => "Chord Matrix #{matrix_record.id}",
        "bpm" => "120",
        "frame_mbeats" => "50",
        "pad_total_duration_mbeats" => "4000",
        "time_signature_numerator" => "0",
        "time_signature_denominator" => "4"
      }
    })
    |> render_submit()

    assert render(view) =~ "Time signature must be positive integers"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.time_signature == {4, 4}
  end

  test "shows machine form and persists machine settings", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#open-preset-editor-modal-preset_default")
    |> render_click()

    assert has_element?(view, "#preset-settings-modal-form")

    view
    |> form("#preset-settings-modal-form", %{
      "chord_matrix" => %{"pad_sound_mbeats" => "4000"},
      "machine" => %{"blueprint_id" => "progression__steady_strum__strum1"}
    })
    |> render_change()

    view
    |> form("#preset-settings-modal-form", %{
      "chord_matrix" => %{"pad_sound_mbeats" => "4000"},
      "machine" => %{
        "blueprint_id" => "progression__steady_strum__strum1",
        "additional" => %{
          "velocity" => "88",
          "pressure_attack_mbeats" => "210.0",
          "pressure_curve" => "square"
        }
      }
    })
    |> render_submit()

    assert render(view) =~ "Active preset settings updated"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.machine.blueprint_id == "progression__steady_strum__strum1"
    assert persisted.chord_matrix.machine.additional_params["velocity"] == 88
    assert persisted.chord_matrix.machine.additional_params["pressure_attack_mbeats"] == 210.0
    assert persisted.chord_matrix.machine.additional_params["pressure_curve"] == "square"
  end

  test "toggles global matrix play mode", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#toggle-matrix-play-mode[aria-checked='true']")

    view
    |> element("#toggle-matrix-play-mode")
    |> render_click()

    assert has_element?(view, "#toggle-matrix-play-mode[aria-checked='false']")
  end

  test "shows linked sample via presets table", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{
                 name: "Matrix Sample A",
                 pad_sound_mbeats: 2000,
                 slice_silence_mbeats: 0
               },
               register: false
             )

    [sample] = SampleDb.list_samples_for_chord_matrix(matrix_record.id)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#matrix-presets-table")
    assert has_element?(view, "#matrix-preset-table-sample-link-preset_default", "Open")
    assert has_element?(view, "a[href='/chord-matrix/#{matrix_record.id}/samples/#{sample.id}']")

    {:ok, sample_view, _html} =
      live(conn, ~p"/chord-matrix/#{matrix_record.id}/samples/#{sample.id}")

    assert has_element?(
             sample_view,
             "a[href='/chord-matrix/#{matrix_record.id}']",
             "Back to Chord Matrix"
           )
  end

  test "shows preset table sample link when preset has a sample", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, matrix_record} =
             ChordMatrices.add_preset(matrix_record.id, %{
               id: "preset_alt",
               name: "Alt",
               machine: matrix_record.chord_matrix.machine,
               pad_sound_mbeats: 3000
             })

    assert {:ok, _matrix_record} = ChordMatrices.activate_preset(matrix_record.id, "preset_alt")

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Alt Sample", preset_id: "preset_alt"},
               register: false
             )

    [sample] = SampleDb.list_samples_for_chord_matrix_preset(matrix_record.id, "preset_alt")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#matrix-presets-table")
    assert render(view) =~ "Machine"
    assert has_element?(view, "#matrix-preset-table-row-preset_alt")
    assert has_element?(view, "#matrix-preset-table-machine-preset_alt")
    assert has_element?(view, "#matrix-preset-table-machine-settings-preset_alt")
    assert has_element?(view, "#matrix-preset-table-sample-link-preset_alt", "Open")
    assert has_element?(view, "a[href='/chord-matrix/#{matrix_record.id}/samples/#{sample.id}']")

    assert has_element?(
             view,
             "#create-sample-preset-table-preset_alt[disabled]",
             "Sample Created"
           )
  end

  test "creates sample from table action and disables create button", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _matrix_record} =
             ChordMatrices.add_preset(matrix_record.id, %{
               id: "preset_alt",
               name: "Alt",
               machine: matrix_record.chord_matrix.machine,
               pad_sound_mbeats: 3000
             })

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#create-sample-preset-table-preset_alt:not([disabled])")

    view
    |> element("#create-sample-preset-table-preset_alt")
    |> render_click()

    assert render(view) =~ "Sample created for preset:"

    assert [_sample] =
             SampleDb.list_samples_for_chord_matrix_preset(matrix_record.id, "preset_alt")

    assert has_element?(view, "#matrix-preset-table-sample-link-preset_alt")

    assert has_element?(
             view,
             "#create-sample-preset-table-preset_alt[disabled]",
             "Sample Created"
           )
  end

  test "opens preset editor modal from table and edits selected preset", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _matrix_record} =
             ChordMatrices.add_preset(matrix_record.id, %{
               id: "preset_alt",
               name: "Alt",
               machine: matrix_record.chord_matrix.machine,
               pad_sound_mbeats: 3000
             })

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    refute has_element?(view, "#preset-editor-modal")

    view
    |> element("#open-preset-editor-modal-preset_alt")
    |> render_click()

    assert has_element?(view, "#preset-editor-modal")
    assert has_element?(view, "#activate-preset-table-preset_alt[disabled]")

    view
    |> form("#preset-settings-modal-form", %{
      "chord_matrix" => %{"pad_sound_mbeats" => "3200"},
      "machine" => %{"blueprint_id" => "progression__alternating_wander__dv1"}
    })
    |> render_submit()

    assert render(view) =~ "Active preset settings updated"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.active_preset_id == "preset_alt"
    assert persisted.chord_matrix.pad_sound_mbeats == 3200

    view
    |> element("#preset-editor-modal-close")
    |> render_click()

    refute has_element?(view, "#preset-editor-modal")
  end

  test "deletes sample attached to active preset", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Preset Materialized"},
               register: false
             )

    assert [_sample] =
             SampleDb.list_samples_for_chord_matrix_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#delete-preset-table-sample-preset_default")

    view
    |> element("#delete-preset-table-sample-preset_default")
    |> render_click()

    assert render(view) =~ "Deleted 1 preset sample(s)"

    assert [] ==
             SampleDb.list_samples_for_chord_matrix_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )
  end

  test "deletes sample from preset table sample cell", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Preset Materialized"},
               register: false
             )

    assert [_sample] =
             SampleDb.list_samples_for_chord_matrix_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#matrix-preset-table-sample-link-preset_default", "Open")
    assert has_element?(view, "#delete-preset-table-sample-preset_default", "Delete")

    view
    |> element("#delete-preset-table-sample-preset_default")
    |> render_click()

    assert render(view) =~ "Deleted 1 preset sample(s)"

    assert [] ==
             SampleDb.list_samples_for_chord_matrix_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )
  end

  test "deletes preset from table and removes associated sample", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _matrix_record} =
             ChordMatrices.add_preset(matrix_record.id, %{
               id: "preset_alt",
               name: "Alt",
               machine: matrix_record.chord_matrix.machine,
               pad_sound_mbeats: 3000
             })

    assert {:ok, _matrix_record} = ChordMatrices.activate_preset(matrix_record.id, "preset_alt")

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Alt Sample", preset_id: "preset_alt"},
               register: false
             )

    assert [_sample] =
             SampleDb.list_samples_for_chord_matrix_preset(matrix_record.id, "preset_alt")

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#matrix-preset-table-row-preset_alt")

    view
    |> element("#delete-preset-table-preset_alt")
    |> render_click()

    assert render(view) =~ "Preset deleted"
    refute has_element?(view, "#matrix-preset-table-row-preset_alt")

    assert [] == SampleDb.list_samples_for_chord_matrix_preset(matrix_record.id, "preset_alt")

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert persisted.chord_matrix.active_preset_id == "preset_default"
    refute Enum.any?(persisted.chord_matrix.presets, &(&1.id == "preset_alt"))
  end

  test "shows detail mpe charts only when enabled and a pad is pressed", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _updated_record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{
                 source_progression_id: "test",
                 source_progression_name: "Test",
                 source_chord_index: 0
               }
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    assert has_element?(view, "#pad-mpe-detail-panel")
    assert render(view) =~ "MPE charts are hidden"

    view
    |> element("#toggle-display-detail-mpe-data")
    |> render_click()

    assert has_element?(view, "#pad-mpe-detail-panel")
    assert render(view) =~ "Detail MPE Data"

    view
    |> element("#pad-0-0")
    |> render_click()

    assert render(view) =~ "Note matrix"
    assert render(view) =~ "Pressure"
    assert render(view) =~ "Slide (Aftertouch)"
    assert render(view) =~ "Bend (Vibrato)"

    rendered = render(view)
    assert rendered =~ ~r/Note matrix.*Pressure/s
  end

  test "inserts and removes selected row and column", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#row-header-0")
    |> render_click()

    view
    |> element("#row-insert-after")
    |> render_click()

    assert render(view) =~ "3 rows x 2 columns"

    view
    |> element("#column-header-0")
    |> render_click()

    view
    |> element("#column-insert-right")
    |> render_click()

    assert render(view) =~ "3 rows x 3 columns"

    view
    |> element("#row-header-0")
    |> render_click()

    view
    |> element("#row-remove")
    |> render_click()

    assert render(view) =~ "2 rows x 3 columns"

    view
    |> element("#column-header-0")
    |> render_click()

    view
    |> element("#column-remove")
    |> render_click()

    assert render(view) =~ "2 rows x 2 columns"
  end

  test "moves selected row and column", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(3, 3)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#row-header-1")
    |> render_click()

    view
    |> element("#row-move-up")
    |> render_click()

    assert render(view) =~ "Moved selected row up"

    view
    |> element("#column-header-1")
    |> render_click()

    view
    |> element("#column-move-right")
    |> render_click()

    assert render(view) =~ "Moved selected column right"
  end

  test "assigns full progression across selected row and clears remaining pads", %{conn: conn} do
    assert {:ok, progression_record} =
             ChordProgressions.create_progression(
               "Row Fill",
               "",
               [chord(:c, :maj7), chord(:g, :min7)]
             )

    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 4)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#row-header-0")
    |> render_click()

    view
    |> element("#toggle-progression-#{progression_record.id}")
    |> render_click()

    view
    |> element("#assign-sequence-#{progression_record.id}")
    |> render_click()

    assert render(view) =~ "Assigned 2 chord(s) to selected row 1."

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)

    row_assignments = persisted.chord_matrix.assignments

    assert ChordSpec.root(row_assignments[{0, 0}].chord_spec) == :c
    assert ChordSpec.root(row_assignments[{0, 1}].chord_spec) == :g
    assert Map.get(row_assignments, {0, 2}) == nil
    assert Map.get(row_assignments, {0, 3}) == nil
  end

  test "assigns full progression across selected column from top to bottom", %{conn: conn} do
    assert {:ok, progression_record} =
             ChordProgressions.create_progression(
               "Column Fill",
               "",
               [chord(:d, :min7), chord(:f, :maj7)]
             )

    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(4, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#column-header-1")
    |> render_click()

    view
    |> element("#toggle-progression-#{progression_record.id}")
    |> render_click()

    view
    |> element("#assign-sequence-#{progression_record.id}")
    |> render_click()

    assert render(view) =~ "Assigned 2 chord(s) to selected column 2."

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)

    column_assignments = persisted.chord_matrix.assignments

    assert ChordSpec.root(column_assignments[{0, 1}].chord_spec) == :d
    assert ChordSpec.root(column_assignments[{1, 1}].chord_spec) == :f
    assert Map.get(column_assignments, {2, 1}) == nil
    assert Map.get(column_assignments, {3, 1}) == nil
  end

  test "selection assign modal keeps progression when chord changes", %{conn: conn} do
    assert {:ok, progression_record} =
             ChordProgressions.create_progression(
               "Pad Assign Progression",
               "",
               [chord(:c, :maj7), chord(:g, :min7)]
             )

    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#pad-0-0")
    |> render_click()

    view
    |> render_hook("open_selection_assign_modal_from_context")

    assert has_element?(view, "#selection-assign-form")

    view
    |> form("#selection-assign-form", %{
      "selection_assign" => %{
        "progression_id" => progression_record.id,
        "chord_index" => "0"
      }
    })
    |> render_change()

    view
    |> element("#selection-assign-play-1")
    |> render_click()

    view
    |> render_hook("submit_selection_assign", %{
      "selection_assign" => %{}
    })

    assert render(view) =~ "Assigned chord to selected pad"

    assert {:ok, persisted} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assignment = persisted.chord_matrix.assignments[{0, 0}]
    assert assignment != nil
    assert ChordSpec.root(assignment.chord_spec) == :g
  end

  test "shows truncation modal and assigns only available pads after confirmation", %{conn: conn} do
    assert {:ok, progression_record} =
             ChordProgressions.create_progression(
               "Too Long",
               "",
               [chord(:c, :maj7), chord(:d, :min7), chord(:e, :min7)]
             )

    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 2)

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{matrix_record.id}")

    view
    |> element("#row-header-0")
    |> render_click()

    view
    |> element("#toggle-progression-#{progression_record.id}")
    |> render_click()

    view
    |> element("#assign-sequence-#{progression_record.id}")
    |> render_click()

    assert has_element?(view, "#bulk-assign-modal")

    assert {:ok, before_confirm} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert before_confirm.chord_matrix.assignments == %{}

    view
    |> element("#bulk-assign-confirm")
    |> render_click()

    assert render(view) =~ "Assigned 2 chord(s) to selected row 1. Skipped 1 trailing chord(s)."

    assert {:ok, after_confirm} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert ChordSpec.root(after_confirm.chord_matrix.assignments[{0, 0}].chord_spec) == :c
    assert ChordSpec.root(after_confirm.chord_matrix.assignments[{0, 1}].chord_spec) == :d
  end

  test "shows nonconforming pad hint only on mismatched pads for non-leader matrix", %{conn: conn} do
    assert {:ok, leader_record} = ChordMatrices.create_chord_matrix(2, 2)
    assert {:ok, follower_record} = ChordMatrices.clone_chord_matrix(leader_record.id)

    assert {:ok, group} = ChordMatrixFolders.create_group("Verse Group")
    assert {:ok, _group} = ChordMatrixFolders.add_matrix_to_group(group.id, leader_record.id)
    assert {:ok, _group} = ChordMatrixFolders.add_matrix_to_group(group.id, follower_record.id)

    assert {:ok, _updated_leader} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{
                 source_progression_id: "leader",
                 source_progression_name: "Leader",
                 source_chord_index: 0
               }
             )

    assert {:ok, _updated_follower} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               0,
               0,
               chord(:d, :maj7),
               %{
                 source_progression_id: "follower",
                 source_progression_name: "Follower",
                 source_chord_index: 0
               }
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{follower_record.id}")

    expected_label = ChordSpec.symbol_label(chord(:c, :maj7))
    assert has_element?(view, "#pad-nonconforming-hint-0-0", expected_label)
    assert has_element?(view, "#nonconforming-pads-alert")
    assert render(view) =~ "Row 1, Column 1 should be #{expected_label}"
    refute has_element?(view, "#pad-nonconforming-hint-0-1")
    refute has_element?(view, "#pad-nonconforming-hint-1-0")
    refute has_element?(view, "#pad-nonconforming-hint-1-1")
  end

  test "does not show nonconforming pad hints on leader matrix page", %{conn: conn} do
    assert {:ok, leader_record} = ChordMatrices.create_chord_matrix(1, 1)
    assert {:ok, follower_record} = ChordMatrices.clone_chord_matrix(leader_record.id)

    assert {:ok, group} = ChordMatrixFolders.create_group("Chorus Group")
    assert {:ok, _group} = ChordMatrixFolders.add_matrix_to_group(group.id, leader_record.id)
    assert {:ok, _group} = ChordMatrixFolders.add_matrix_to_group(group.id, follower_record.id)

    assert {:ok, _updated_leader} =
             ChordMatrices.assign_chord_to_pad(
               leader_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{
                 source_progression_id: "leader",
                 source_progression_name: "Leader",
                 source_chord_index: 0
               }
             )

    assert {:ok, _updated_follower} =
             ChordMatrices.assign_chord_to_pad(
               follower_record.id,
               0,
               0,
               chord(:f, :maj7),
               %{
                 source_progression_id: "follower",
                 source_progression_name: "Follower",
                 source_chord_index: 0
               }
             )

    {:ok, view, _html} = live(conn, ~p"/chord-matrix/#{leader_record.id}")

    refute has_element?(view, "#nonconforming-pads-alert")
    refute has_element?(view, "#pad-nonconforming-hint-0-0")
  end

  defp chord(root, quality) do
    ChordSpec.new!(%{
      harmonic_identity: %ChordSpec.HarmonicIdentity{root: root, quality: quality},
      octave: 3,
      inversion: 0
    })
  end
end
