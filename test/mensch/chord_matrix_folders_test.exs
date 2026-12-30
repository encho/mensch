defmodule Mensch.ChordMatrixFoldersTest do
  use ExUnit.Case, async: false

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders

  setup do
    original_matrices_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_folders_dir = Application.get_env(:mensch, :chord_matrix_folders_dir)
    original_samples_dir = Application.get_env(:mensch, :samples_dir)

    matrices_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_folders_test_matrices_#{System.unique_integer([:positive])}"
      )

    folders_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_folders_test_folders_#{System.unique_integer([:positive])}"
      )

    samples_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_chord_matrix_folders_test_samples_#{System.unique_integer([:positive])}"
      )

    Application.put_env(:mensch, :chord_matrices_dir, matrices_dir)
    Application.put_env(:mensch, :chord_matrix_folders_dir, folders_dir)
    Application.put_env(:mensch, :samples_dir, samples_dir)

    File.mkdir_p!(matrices_dir)
    File.mkdir_p!(folders_dir)
    File.mkdir_p!(samples_dir)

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

      File.rm_rf(matrices_dir)
      File.rm_rf(folders_dir)
      File.rm_rf(samples_dir)
    end)

    :ok
  end

  test "persisted groups only store preset set fields for presets" do
    assert {:ok, group} = ChordMatrixFolders.create_group("Preset Sets Only")

    path =
      Path.join(
        Application.fetch_env!(:mensch, :chord_matrix_folders_dir),
        "#{group.id}.exs"
      )

    assert File.exists?(path)

    {stored_record, _binding} = Code.eval_file(path)

    assert is_map(stored_record)
    assert Map.has_key?(stored_record, :preset_sets)
    assert Map.has_key?(stored_record, :active_preset_set_id)
    refute Map.has_key?(stored_record, :presets)
    refute Map.has_key?(stored_record, :active_preset_id)
  end

  test "fetch_group rejects legacy-only preset payloads" do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    legacy_record =
      %{
        version: 1,
        id: "legacy_group",
        name: "Legacy Group",
        description: "",
        group_play_mode: true,
        sets: [
          %{
            id: "set_default",
            name: "Set 1",
            description: "",
            matrix_ids: [],
            leader_matrix_id: nil,
            manual_acceptances: %{},
            validity: %{
              status: :unknown,
              checked_at: nil,
              invalid_matrix_ids: [],
              accepted_matrix_ids: []
            },
            inserted_at: now,
            updated_at: now
          }
        ],
        active_set_id: "set_default",
        presets: [
          %{
            id: "preset_default",
            name: "Default",
            machine: %{
              blueprint_id: "dynamic_voicing__alternating_wander",
              additional_params: %{}
            },
            color: nil,
            pad_sound_mbeats: 4000,
            pad_silence_mbeats: 4000
          }
        ],
        active_preset_id: "preset_default",
        validity: %{
          status: :unknown,
          checked_at: nil,
          invalid_matrix_ids: [],
          accepted_matrix_ids: []
        },
        inserted_at: now,
        updated_at: now
      }
      |> inspect(pretty: true, width: 100)

    path =
      Path.join(
        Application.fetch_env!(:mensch, :chord_matrix_folders_dir),
        "legacy_group.exs"
      )

    assert :ok = File.write(path, legacy_record <> "\n")

    assert {:error, :invalid_folder_format} = ChordMatrixFolders.fetch_group("legacy_group")
  end

  test "ensure_unique_model_ids rewrites duplicate preset ids" do
    assert {:ok, matrix_one} = ChordMatrices.create_chord_matrix(1, 1)
    assert {:ok, matrix_two} = ChordMatrices.create_chord_matrix(1, 1)
    assert {:ok, group_one} = ChordMatrixFolders.create_group("Group One")
    assert {:ok, group_two} = ChordMatrixFolders.create_group("Group Two")

    matrix_one_preset_id = matrix_one.chord_matrix.active_preset_id
    group_one_preset_id = hd(hd(group_one.preset_sets).presets).id

    matrix_two_path =
      Path.join(Application.fetch_env!(:mensch, :chord_matrices_dir), "#{matrix_two.id}.exs")

    {matrix_two_record, _binding} = Code.eval_file(matrix_two_path)

    matrix_two_chord_matrix = matrix_two_record.chord_matrix
    [matrix_two_default_preset] = matrix_two_chord_matrix.presets

    duplicated_matrix_two_chord_matrix =
      %{
        matrix_two_chord_matrix
        | presets: [%{matrix_two_default_preset | id: matrix_one_preset_id}],
          active_preset_id: matrix_one_preset_id
      }

    duplicated_matrix_two_record =
      %{matrix_two_record | chord_matrix: duplicated_matrix_two_chord_matrix}

    assert :ok =
             File.write(
               matrix_two_path,
               inspect(
                 duplicated_matrix_two_record,
                 pretty: true,
                 limit: :infinity,
                 printable_limit: :infinity,
                 width: 100,
                 charlists: :as_lists
               ) <> "\n"
             )

    group_two_path =
      Path.join(
        Application.fetch_env!(:mensch, :chord_matrix_folders_dir),
        "#{group_two.id}.exs"
      )

    {group_two_record, _binding} = Code.eval_file(group_two_path)

    duplicated_group_two_record =
      group_two_record
      |> put_in([:preset_sets, Access.at(0), :presets, Access.at(0), :id], group_one_preset_id)
      |> put_in([:preset_sets, Access.at(0), :active_preset_id], group_one_preset_id)
      |> put_in([:preset_sets, Access.at(0), :leader_preset_id], group_one_preset_id)

    assert :ok =
             File.write(
               group_two_path,
               inspect(
                 duplicated_group_two_record,
                 pretty: true,
                 limit: :infinity,
                 printable_limit: :infinity,
                 width: 100,
                 charlists: :as_lists
               ) <> "\n"
             )

    assert {:ok, summary} = ChordMatrixFolders.ensure_unique_model_ids()
    assert summary.updated_matrix_records > 0
    assert summary.updated_groups > 0

    assert {:ok, repaired_matrix_one} = ChordMatrices.fetch_chord_matrix(matrix_one.id)
    assert {:ok, repaired_matrix_two} = ChordMatrices.fetch_chord_matrix(matrix_two.id)
    assert {:ok, repaired_group_one} = ChordMatrixFolders.fetch_group(group_one.id)
    assert {:ok, repaired_group_two} = ChordMatrixFolders.fetch_group(group_two.id)

    all_preset_ids =
      [
        repaired_matrix_one,
        repaired_matrix_two
      ]
      |> Enum.flat_map(fn record -> Enum.map(record.chord_matrix.presets, & &1.id) end)
      |> Kernel.++(
        [
          repaired_group_one,
          repaired_group_two
        ]
        |> Enum.flat_map(fn group ->
          group.preset_sets
          |> Enum.flat_map(fn preset_set -> Enum.map(preset_set.presets, & &1.id) end)
        end)
      )

    assert length(all_preset_ids) == length(Enum.uniq(all_preset_ids))
  end

  test "preset set validity is based on pad_sound_mbeats" do
    assert {:ok, group} = ChordMatrixFolders.create_group("Preset Validity Sound")
    preset_set = List.first(group.preset_sets)
    leader_preset = List.first(preset_set.presets)

    assert {:ok, group_after_silence_only_change} =
             ChordMatrixFolders.add_group_preset(group.id, %{
               id: "same_sound_diff_silence",
               name: "Same sound diff silence",
               machine: leader_preset.machine,
               color: nil,
               pad_sound_mbeats: leader_preset.pad_sound_mbeats,
               pad_silence_mbeats: leader_preset.pad_silence_mbeats + 1000
             })

    preset_set_after_silence_only_change =
      Enum.find(
        group_after_silence_only_change.preset_sets,
        &(&1.id == group_after_silence_only_change.active_preset_set_id)
      )

    assert preset_set_after_silence_only_change.validity.status == :valid
    assert preset_set_after_silence_only_change.validity.invalid_preset_ids == []

    assert {:ok, group_after_sound_change} =
             ChordMatrixFolders.add_group_preset(group.id, %{
               id: "diff_sound",
               name: "Different sound",
               machine: leader_preset.machine,
               color: nil,
               pad_sound_mbeats: leader_preset.pad_sound_mbeats + 100,
               pad_silence_mbeats: leader_preset.pad_silence_mbeats + 100
             })

    preset_set_after_sound_change =
      Enum.find(
        group_after_sound_change.preset_sets,
        &(&1.id == group_after_sound_change.active_preset_set_id)
      )

    assert preset_set_after_sound_change.validity.status == :invalid
    assert length(preset_set_after_sound_change.validity.invalid_preset_ids) == 1
  end
end
