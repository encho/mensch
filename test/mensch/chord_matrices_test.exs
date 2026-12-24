defmodule Mensch.ChordMatricesTest do
  use ExUnit.Case, async: false

  alias Mensch.ChordMatrices
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Machines.Strum
  alias Mensch.Machines.StrumParams
  alias Mensch.SampleBlueprint
  alias Mensch.SampleDb
  alias Mensch.TimelineContext

  setup do
    original_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_samples_dir = Application.get_env(:mensch, :samples_dir)

    temp_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrices_test_#{System.unique_integer([:positive])}"
      )

    temp_samples_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_samples_test_#{System.unique_integer([:positive])}"
      )

    Application.put_env(:mensch, :chord_matrices_dir, temp_dir)
    Application.put_env(:mensch, :samples_dir, temp_samples_dir)
    File.mkdir_p!(temp_dir)
    File.mkdir_p!(temp_samples_dir)

    on_exit(fn ->
      if original_dir do
        Application.put_env(:mensch, :chord_matrices_dir, original_dir)
      else
        Application.delete_env(:mensch, :chord_matrices_dir)
      end

      if original_samples_dir do
        Application.put_env(:mensch, :samples_dir, original_samples_dir)
      else
        Application.delete_env(:mensch, :samples_dir)
      end

      File.rm_rf(temp_dir)
      File.rm_rf(temp_samples_dir)
    end)

    :ok
  end

  test "assign_chord_to_pad persists pad chord snapshot" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)
    assert matrix_record.name == "Chord Matrix #{matrix_record.id}"
    assert matrix_record.chord_matrix.bpm == 120
    assert matrix_record.chord_matrix.frame_mbeats == 50
    assert matrix_record.chord_matrix.pad_sound_mbeats == 4000
    assert matrix_record.chord_matrix.time_signature == {4, 4}

    assert matrix_record.chord_matrix.machine.blueprint_id ==
             SampleBlueprint.default_blueprint_id()

    assert is_map(matrix_record.chord_matrix.machine.additional_params)

    assert {:ok, updated_record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               1,
               chord(:c, :maj7),
               %{
                 source_progression_id: "ii_v_i",
                 source_progression_name: "II V I",
                 source_chord_index: 2
               }
             )

    assignment = updated_record.chord_matrix.assignments[{0, 1}]

    assert %ChordSpec{} = assignment.chord_spec
    assert ChordSpec.root(assignment.chord_spec) == :c

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    reloaded_assignment = reloaded_record.chord_matrix.assignments[{0, 1}]

    assert ChordSpec.root(reloaded_assignment.chord_spec) == :c
  end

  test "clear_pad_assignment removes assignment from matrix" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    assert {:ok, assigned_record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               1,
               1,
               chord(:g, :min7),
               %{
                 source_progression_id: "minor_turn",
                 source_progression_name: "Minor Turn",
                 source_chord_index: 1
               }
             )

    assert assigned_record.chord_matrix.assignments[{1, 1}] != nil

    assert {:ok, cleared_record} = ChordMatrices.clear_pad_assignment(matrix_record.id, 1, 1)
    assert Map.get(cleared_record.chord_matrix.assignments, {1, 1}) == nil
  end

  test "fetch_chord_matrix rejects legacy files missing required fields" do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    legacy_record =
      %{
        version: 1,
        id: "legacy",
        inserted_at: now,
        updated_at: now,
        chord_matrix: %{number_rows: 3, number_columns: 4}
      }
      |> inspect(pretty: true, width: 100)

    path = Path.join(Application.fetch_env!(:mensch, :chord_matrices_dir), "legacy.exs")
    assert :ok = File.write(path, legacy_record <> "\n")

    assert {:error, {:missing_required_field, :name}} =
             ChordMatrices.fetch_chord_matrix("legacy")
  end

  test "update_bpm persists valid bpm and rejects invalid values" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)
    assert matrix_record.chord_matrix.bpm == 120

    assert {:ok, updated_record} = ChordMatrices.update_bpm(matrix_record.id, 144)
    assert updated_record.chord_matrix.bpm == 144

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert reloaded_record.chord_matrix.bpm == 144

    assert {:error, :invalid_bpm} = ChordMatrices.update_bpm(matrix_record.id, 0)
  end

  test "update_time_signature persists valid values and rejects invalid values" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)
    assert matrix_record.chord_matrix.time_signature == {4, 4}

    assert {:ok, updated_record} = ChordMatrices.update_time_signature(matrix_record.id, {7, 8})
    assert updated_record.chord_matrix.time_signature == {7, 8}

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert reloaded_record.chord_matrix.time_signature == {7, 8}

    assert {:error, :invalid_time_signature} =
             ChordMatrices.update_time_signature(matrix_record.id, {0, 4})
  end

  test "update_pad_sound_mbeats persists valid values and rejects invalid values" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)
    assert matrix_record.chord_matrix.pad_sound_mbeats == 4000

    assert {:ok, updated_record} = ChordMatrices.update_pad_sound_mbeats(matrix_record.id, 3000)
    assert updated_record.chord_matrix.pad_sound_mbeats == 3000

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert reloaded_record.chord_matrix.pad_sound_mbeats == 3000

    assert {:error, :invalid_pad_sound_mbeats} =
             ChordMatrices.update_pad_sound_mbeats(matrix_record.id, 0)
  end

  test "update_frame_mbeats persists valid values and rejects invalid values" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)
    assert matrix_record.chord_matrix.frame_mbeats == 50

    assert {:ok, updated_record} = ChordMatrices.update_frame_mbeats(matrix_record.id, 25)
    assert updated_record.chord_matrix.frame_mbeats == 25

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert reloaded_record.chord_matrix.frame_mbeats == 25

    assert {:error, :invalid_frame_mbeats} =
             ChordMatrices.update_frame_mbeats(matrix_record.id, 30)
  end

  test "update_name persists valid values and rejects blank names" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    assert {:ok, updated_record} = ChordMatrices.update_name(matrix_record.id, "Intro Matrix")
    assert updated_record.name == "Intro Matrix"

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)
    assert reloaded_record.name == "Intro Matrix"

    assert {:error, :name_required} = ChordMatrices.update_name(matrix_record.id, "   ")
  end

  test "update_machine persists blueprint-backed machine settings" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    assert {:ok, updated_record} =
             ChordMatrices.update_machine(
               matrix_record.id,
               "progression__steady_strum__strum1",
               %{
                 "velocity" => "90",
                 "pressure_attack_mbeats" => "250.0",
                 "pressure_curve" => "triangle"
               }
             )

    assert updated_record.chord_matrix.machine.blueprint_id == "progression__steady_strum__strum1"
    assert updated_record.chord_matrix.machine.additional_params["velocity"] == 90

    assert updated_record.chord_matrix.machine.additional_params["pressure_attack_mbeats"] ==
             250.0

    assert updated_record.chord_matrix.machine.additional_params["pressure_curve"] == "triangle"

    assert {:ok, reloaded_record} = ChordMatrices.fetch_chord_matrix(matrix_record.id)

    assert reloaded_record.chord_matrix.machine.blueprint_id ==
             "progression__steady_strum__strum1"

    assert {:error, "invalid blueprint_id"} =
             ChordMatrices.update_machine(matrix_record.id, "unknown", %{})
  end

  test "export_matrix_to_sample_db preserves equal slices and silent unassigned pads" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 3)

    assert {:ok, _record} = ChordMatrices.update_frame_mbeats(matrix_record.id, 25)

    assert {:ok, _record} = ChordMatrices.update_pad_sound_mbeats(matrix_record.id, 3000)

    assert {:ok, _record} = ChordMatrices.update_pad_total_duration_mbeats(matrix_record.id, 3500)

    assert {:ok, _record} =
             ChordMatrices.update_machine(
               matrix_record.id,
               "progression__steady_strum__strum1",
               %{
                 "velocity" => "91",
                 "pressure_attack_mbeats" => "180.0",
                 "pressure_curve" => "triangle"
               }
             )

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               2,
               chord(:g, :maj7),
               %{}
             )

    assert {:ok, result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Matrix Export Test"},
               register: false
             )

    assert File.exists?(result.file)

    sample = result.sample
    assert sample.chord_matrix_id == matrix_record.id
    assert sample.chord_matrix_preset_id == matrix_record.chord_matrix.active_preset_id

    assert {:ok, stored_record} = SampleDb.fetch_sample(sample.id)
    assert stored_record.sample.id == sample.id
    assert stored_record.sample.chord_matrix_id == matrix_record.id

    assert sample.sample_context.frame_mbeats == 25
    assert sample.total_length_mbeats == 10_500
    assert length(sample.sample_entries) == 2

    start_mbeats =
      sample.sample_entries
      |> Enum.map(fn entry ->
        TimelineContext.start_mbeat(entry.timeline_context, sample.sample_context)
      end)
      |> Enum.sort()

    assert start_mbeats == [0, 7000]
    assert Enum.all?(sample.sample_entries, &(&1.timeline_context.duration_mbeats == 3000))

    first_machine = sample.sample_entries |> hd() |> Map.fetch!(:machine)
    assert %Strum{params: %StrumParams{velocity: 91}} = first_machine
  end

  test "export_matrix_to_sample_db carries blueprint-normalized chord spec" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _record} =
             ChordMatrices.update_machine(
               matrix_record.id,
               "progression__alternating_wander__dv1",
               %{
                 "direction_mode" => "alternate",
                 "number_of_inversions" => "8",
                 "pressure_attack_mbeats" => "50.0"
               }
             )

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               0,
               chord(:c, :maj7),
               %{}
             )

    assert {:ok, result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Matrix Export Chord Spec"},
               register: false
             )

    assert File.exists?(result.file)

    sample = result.sample
    assert sample.chord_matrix_id == matrix_record.id
    [entry] = sample.sample_entries

    assert entry.chord_spec.voicing.inversion_resolution_mode == :anchor_then_wander
  end

  test "matrix fields are locked after first sample is materialized" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Lock Matrix"},
               register: false
             )

    assert {:error, :matrix_locked_by_samples} = ChordMatrices.update_bpm(matrix_record.id, 140)

    assert {:error, :matrix_locked_by_samples} =
             ChordMatrices.update_frame_mbeats(matrix_record.id, 25)

    assert {:error, :matrix_locked_by_samples} =
             ChordMatrices.update_pad_total_duration_mbeats(matrix_record.id, 3500)

    assert {:error, :matrix_locked_by_samples} =
             ChordMatrices.update_time_signature(matrix_record.id, {7, 8})

    assert {:error, :matrix_locked_by_samples} =
             ChordMatrices.assign_chord_to_pad(matrix_record.id, 0, 0, chord(:c, :maj7), %{})
  end

  test "preset lock is per preset and each preset can have only one sample" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)
    default_preset_id = matrix_record.chord_matrix.active_preset_id

    assert {:ok, matrix_record} =
             ChordMatrices.add_preset(matrix_record.id, %{
               id: "preset_alt",
               name: "Alt",
               machine: matrix_record.chord_matrix.machine,
               pad_sound_mbeats: 3000
             })

    alt_preset_id =
      matrix_record.chord_matrix.presets
      |> Enum.find(&(&1.name == "Alt"))
      |> Map.fetch!(:id)

    assert {:ok, _matrix_record} = ChordMatrices.activate_preset(matrix_record.id, alt_preset_id)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Lock Preset", preset_id: alt_preset_id},
               register: false
             )

    assert {:error, :preset_sample_already_exists} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Lock Preset Again", preset_id: alt_preset_id},
               register: false
             )

    assert {:error, :preset_locked_by_sample} =
             ChordMatrices.update_pad_sound_mbeats(matrix_record.id, 2500)

    assert {:error, :preset_locked_by_sample} =
             ChordMatrices.update_machine(
               matrix_record.id,
               "progression__steady_strum__strum1",
               %{
                 "velocity" => "95",
                 "pressure_attack_mbeats" => "120.0",
                 "pressure_curve" => "triangle"
               }
             )

    assert {:ok, _matrix_record} =
             ChordMatrices.activate_preset(matrix_record.id, default_preset_id)

    assert {:ok, _matrix_record} = ChordMatrices.update_pad_sound_mbeats(matrix_record.id, 3500)
  end

  test "delete_sample_for_preset removes attached sample and allows re-export" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Preset Sample"},
               register: false
             )

    assert [sample] =
             SampleDb.list_samples_for_chord_matrix_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )

    assert {:ok, %{deleted_count: 1, deleted_sample_ids: [deleted_id]}} =
             ChordMatrices.delete_sample_for_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )

    assert deleted_id == sample.id

    assert [] ==
             SampleDb.list_samples_for_chord_matrix_preset(
               matrix_record.id,
               matrix_record.chord_matrix.active_preset_id
             )

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{name: "Preset Sample Again"},
               register: false
             )
  end

  test "insert and remove row shifts assignments as expected" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               1,
               0,
               chord(:f, :maj7),
               %{
                 source_progression_id: "row_shift",
                 source_progression_name: "Row Shift",
                 source_chord_index: 0
               }
             )

    assert {:ok, inserted_record} = ChordMatrices.insert_row_before(matrix_record.id, 1)
    assert inserted_record.chord_matrix.number_rows == 3
    assert Map.has_key?(inserted_record.chord_matrix.assignments, {2, 0})

    assert {:ok, removed_record} = ChordMatrices.remove_row(matrix_record.id, 1)
    assert removed_record.chord_matrix.number_rows == 2
    assert Map.has_key?(removed_record.chord_matrix.assignments, {1, 0})
  end

  test "insert and remove column shifts assignments as expected" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 2)

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               0,
               1,
               chord(:d, :min7),
               %{
                 source_progression_id: "column_shift",
                 source_progression_name: "Column Shift",
                 source_chord_index: 0
               }
             )

    assert {:ok, inserted_record} = ChordMatrices.insert_column_left(matrix_record.id, 1)
    assert inserted_record.chord_matrix.number_columns == 3
    assert Map.has_key?(inserted_record.chord_matrix.assignments, {0, 2})

    assert {:ok, removed_record} = ChordMatrices.remove_column(matrix_record.id, 1)
    assert removed_record.chord_matrix.number_columns == 2
    assert Map.has_key?(removed_record.chord_matrix.assignments, {0, 1})
  end

  test "move_row_up and move_row_down swap assignment rows" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(3, 2)

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               2,
               1,
               chord(:a, :min7),
               %{
                 source_progression_id: "row_move",
                 source_progression_name: "Row Move",
                 source_chord_index: 0
               }
             )

    assert {:ok, moved_up_record} = ChordMatrices.move_row_up(matrix_record.id, 2)
    assert Map.has_key?(moved_up_record.chord_matrix.assignments, {1, 1})

    assert {:ok, moved_down_record} = ChordMatrices.move_row_down(matrix_record.id, 1)
    assert Map.has_key?(moved_down_record.chord_matrix.assignments, {2, 1})
  end

  test "move_column_left and move_column_right swap assignment columns" do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(2, 3)

    assert {:ok, _record} =
             ChordMatrices.assign_chord_to_pad(
               matrix_record.id,
               1,
               2,
               chord(:b, :maj7),
               %{
                 source_progression_id: "column_move",
                 source_progression_name: "Column Move",
                 source_chord_index: 0
               }
             )

    assert {:ok, moved_left_record} = ChordMatrices.move_column_left(matrix_record.id, 2)
    assert Map.has_key?(moved_left_record.chord_matrix.assignments, {1, 1})

    assert {:ok, moved_right_record} = ChordMatrices.move_column_right(matrix_record.id, 1)
    assert Map.has_key?(moved_right_record.chord_matrix.assignments, {1, 2})
  end

  defp chord(root, quality) do
    ChordSpec.new!(%{
      harmonic_identity: %ChordSpec.HarmonicIdentity{root: root, quality: quality},
      octave: 3,
      inversion: 0
    })
  end
end
