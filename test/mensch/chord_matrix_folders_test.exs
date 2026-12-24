defmodule Mensch.ChordMatrixFoldersTest do
  use ExUnit.Case, async: false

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
              blueprint_id: "progression__alternating_wander__dv1",
              additional_params: %{}
            },
            color: nil,
            pad_sound_mbeats: 4000,
            pad_total_duration_mbeats: 4000
          }
        ],
        active_preset_id: "preset_default",
        preset_default_pad_sound_mbeats: 4000,
        preset_default_pad_total_duration_mbeats: 4000,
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
end
