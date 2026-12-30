defmodule MenschWeb.ExportControllerTest do
  use MenschWeb.ConnCase, async: false

  alias Mensch.ChordMatrices
  alias Mensch.ChordMatrixFolders

  setup do
    original_matrices_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_folders_dir = Application.get_env(:mensch, :chord_matrix_folders_dir)
    original_samples_dir = Application.get_env(:mensch, :samples_dir)

    matrices_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_export_controller_matrices_#{System.unique_integer([:positive])}"
      )

    folders_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_export_controller_folders_#{System.unique_integer([:positive])}"
      )

    samples_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_export_controller_samples_#{System.unique_integer([:positive])}"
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

  test "downloads all group samples as zip with group folder", %{conn: conn} do
    assert {:ok, group} = ChordMatrixFolders.create_group("Download Set")

    assert {:ok, %{matrix: matrix_record}} =
             ChordMatrixFolders.create_matrix_for_group(group.id, 1, 1)

    assert {:ok, _renamed_matrix} = ChordMatrices.update_name(matrix_record.id, "Matrix One")

    assert {:ok, refreshed_group} = ChordMatrixFolders.fetch_group(group.id)

    assert {:ok, renamed_group} =
             ChordMatrixFolders.update_group_set(
               group.id,
               refreshed_group.active_set_id,
               "MatrixSet",
               ""
             )

    assert {:ok, renamed_group} =
             ChordMatrixFolders.update_group_preset_set(
               group.id,
               renamed_group.active_preset_set_id,
               "PresetSet",
               "",
               120,
               50,
               {4, 4}
             )

    preset =
      renamed_group
      |> active_preset_set_record()
      |> Map.get(:presets, [])
      |> List.first()

    assert is_map(preset)

    assert {:ok, _result} =
             ChordMatrixFolders.export_group_matrix_preset_sample(
               group.id,
               matrix_record.id,
               preset.id,
               %{
                 "set_id" => renamed_group.active_set_id,
                 "preset_set_id" => renamed_group.active_preset_set_id
               }
             )

    conn = get(conn, ~p"/exports/group/#{group.id}/samples.zip")

    assert conn.status == 200
    assert ["application/zip"] = get_resp_header(conn, "content-type")

    [content_disposition] = get_resp_header(conn, "content-disposition")
    assert content_disposition =~ "filename=\"Download_Set.zip\""

    zip_binary = IO.iodata_to_binary(conn.resp_body)

    assert byte_size(zip_binary) > 0
    assert String.starts_with?(zip_binary, "PK")
    assert zip_binary =~ "Download_Set/"
    assert zip_binary =~ "MatrixSet~"
    assert zip_binary =~ "PresetSet~"
    assert zip_binary =~ ".mid"

    midi_conn = get(conn, ~p"/exports/sample/0/bitwig-mpe.mid")

    assert midi_conn.status == 200

    [midi_content_disposition] = get_resp_header(midi_conn, "content-disposition")
    assert midi_content_disposition =~ "Download_Set-MatrixSet~"
    assert midi_content_disposition =~ "-PresetSet~"
    refute midi_content_disposition =~ "MatrixSet_"
    refute midi_content_disposition =~ "PresetSet_"
  end

  defp active_preset_set_record(group) do
    Enum.find(group.preset_sets, &(&1.id == group.active_preset_set_id))
  end
end
