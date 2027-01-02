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

  test "downloads sample folder zip with midi and metadata lua", %{conn: conn} do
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
               123,
               50,
               {7, 8}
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

    conn = get(conn, ~p"/exports/sample/0/folder.zip")

    assert conn.status == 200
    assert ["application/zip"] = get_resp_header(conn, "content-type")

    [content_disposition] = get_resp_header(conn, "content-disposition")
    assert content_disposition =~ "filename=\"Download_Set-MatrixSet~"
    assert content_disposition =~ "-PresetSet~"
    assert content_disposition =~ ".zip\""

    zip_binary = IO.iodata_to_binary(conn.resp_body)
    assert byte_size(zip_binary) > 0

    zip_path =
      Path.join(
        System.tmp_dir!(),
        "sample_folder_export_#{System.unique_integer([:positive])}.zip"
      )

    File.write!(zip_path, zip_binary)

    assert {:ok, entries} = :zip.extract(String.to_charlist(zip_path), [:memory])

    files =
      entries
      |> Enum.map(fn {name, content} -> {List.to_string(name), content} end)

    assert {midi_path, midi_bytes} =
             Enum.find(files, fn {name, _content} -> String.ends_with?(name, ".mid") end)

    assert String.contains?(midi_path, "Download_Set-MatrixSet~")
    assert String.contains?(midi_path, "-PresetSet~")
    assert byte_size(midi_bytes) > 0

    assert {metadata_path, metadata_bytes} =
             Enum.find(files, fn {name, _content} -> String.ends_with?(name, "/metadata.lua") end)

    assert {script_path, script_bytes} =
             Enum.find(files, fn {name, _content} ->
               String.ends_with?(name, "/render_in_reaper.lua")
             end)

    assert String.contains?(metadata_path, "Download_Set-MatrixSet~")
    assert String.contains?(script_path, "Download_Set-MatrixSet~")

    metadata = IO.iodata_to_binary(metadata_bytes)
    assert metadata =~ "bpm = 123"
    assert metadata =~ "time_signature = {7, 8}"
    assert metadata =~ "wav_file_name = \"Download_Set-MatrixSet~"
    assert metadata =~ "midi_file_name = \"Download_Set-MatrixSet~"
    assert metadata =~ "render_target_path = \"./Download_Set-MatrixSet~"
    assert metadata =~ "patches = {"
    assert metadata =~ "name = \"Bell_Glock\""
    assert metadata =~ "name = \"Norwegian_Sky\""
    assert metadata =~ "name = \"a vibrant secret\""
    assert metadata =~ "name = \"a vibrant secret bad old radio\""
    assert metadata =~ "pre_render_sleep_ms = 2000"
    assert metadata =~ "chain = {"
    assert metadata =~ "type = \"vst\""
    assert metadata =~ "name = \"VST3i: Ctrl-E (Expressive)\""
    assert metadata =~ "preset = \"Bell Glock\""
    assert metadata =~ "preset = \"Norwegian Sky\""
    assert metadata =~ "preset = \"a vibrant secret\""
    assert metadata =~ "type = \"effect\""
    assert metadata =~ "name = \"VST3: Decapitator (Soundtoys)\""
    assert metadata =~ "preset = \"Bad Old Radio\""
    assert metadata =~ "-PresetSet~"
    assert metadata =~ ".wav\""
    assert metadata =~ ".mid\""

    script = IO.iodata_to_binary(script_bytes)
    assert script =~ "local CONFIG ="
    assert script =~ "metadata_file = \"metadata.lua\""
    assert script =~ "full_path:match([[^(.*[/\\])]])"
    assert script =~ "string.char(92)"
    assert script =~ "loadfile(metadata_path)"
    assert script =~ "local function require_patches(metadata)"
    assert script =~ "local function normalize_patches(patches)"
    assert script =~ "local function load_patch_chain_entry(track, chain_entry)"

    assert script =~
             "local function load_patch_chain_sequential(track, patch, chain_index, chain_reports, on_done)"

    assert script =~
             "local function build_render_pattern_for_patch(base_pattern, patch_name)"

    assert script =~ "local function ensure_target_track()"
    assert script =~ "local function import_midi_from_metadata"
    assert script =~ "local function clear_track_fx(track)"
    assert script =~ "local function run_after_seconds(seconds, callback)"
    assert script =~ "reaper.defer(tick)"
    assert script =~ "local function render_selected_track_to_target"
    assert script =~ "local function capture_render_context()"
    assert script =~ "local function restore_render_context(context)"
    assert script =~ "local function split_render_target"
    assert script =~ "normalized = normalized:gsub(string.char(92), \"/\")"
    assert script =~ "local function try_set_exact_vst_preset"
    assert script =~ "reaper.PCM_Source_CreateFromFile(midi_path)"
    assert script =~ "reaper.SetMediaItemTake_Source(take, source)"
    assert script =~ "Render exactly the imported MIDI item span."
    assert script =~ "reaper.TrackFX_AddByName(track, chain_entry.name, false, -1)"
    assert script =~ "reaper.TrackFX_SetPreset(track, fx_index, requested_preset)"
    assert script =~ "run_after_seconds(active_patch.pre_render_sleep_ms / 1000.0, function()"
    assert script =~ "return base_pattern .. \"__\" .. patch_suffix"

    assert script =~ "reaper.TrackList_AdjustWindows(false)"

    assert script =~
             "reaper.GetSet_LoopTimeRange(true, false, render_start_time, render_end_time, false)"

    assert script =~ "local previous_render_context = capture_render_context()"
    assert script =~ "reaper.SetMediaTrackInfo_Value(track, \"B_MAINSEND\", 1)"
    refute script =~ "RENDER_SETTINGS"
    assert script =~ "reaper.GetSetProjectInfo(0, \"RENDER_BOUNDSFLAG\", 1, true)"
    assert script =~ "reaper.GetSetProjectInfo_String(0, \"RENDER_FILE\", target_dir, true)"
    assert script =~ "restore_render_context(previous_render_context)"

    assert script =~
             "reaper.GetSetProjectInfo_String(0, \"RENDER_PATTERN\", render_pattern, true)"

    assert script =~ "reaper.Main_OnCommand(42230, 0)"
    assert script =~ "rendered_wav_path"
    assert script =~ "rendered_wav_paths"
    assert script =~ "imported_item_length"
    assert script =~ "render_start_time"
    assert script =~ "render_end_time"
    assert script =~ "Failed to set exact preset: "
    assert script =~ "patches_count"
    assert script =~ "normalized_patches_count"
    assert script =~ "rendered_patches_count"
    assert script =~ "patch["
    assert script =~ "patch pre_render_sleep_ms must be a non-negative number for patch: "
    assert script =~ "_pre_render_sleep_ms"
    assert script =~ "MIDI file not found"
    assert script =~ "metadata.lua missing numeric bpm"
    assert script =~ "require_time_signature"
    assert script =~ "patch names must be unique"
    assert script =~ "patch chain must be a non-empty array"
    assert script =~ "Metadata loaded, MIDI imported, VST loaded, and render triggered"

    File.rm(zip_path)
  end

  defp active_preset_set_record(group) do
    Enum.find(group.preset_sets, &(&1.id == group.active_preset_set_id))
  end
end
