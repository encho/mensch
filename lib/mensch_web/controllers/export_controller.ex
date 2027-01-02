defmodule MenschWeb.ExportController do
  use MenschWeb, :controller

  alias Mensch.ChordMatrixFolders
  alias Mensch.MidiFile
  alias Mensch.PerformanceAssembler
  alias Mensch.SampleDb

  @set_name_separator "~"

  def group_samples_zip(conn, %{"group_id" => group_id}) do
    normalized_group_id = normalize_string(group_id)

    with {:ok, group_name} <- fetch_group_name(normalized_group_id),
         samples when is_list(samples) <- list_samples_for_group(normalized_group_id),
         false <- samples == [],
         {:ok, zip_binary} <- build_group_samples_zip(group_name, samples) do
      zip_name = "#{filename_component(group_name)}.zip"

      send_download(conn, {:binary, zip_binary},
        filename: zip_name,
        content_type: "application/zip"
      )
    else
      true -> send_resp(conn, 404, "no samples found for group")
      {:error, :group_not_found} -> send_resp(conn, 404, "group not found")
      {:error, reason} -> send_resp(conn, 500, "failed to build zip: #{inspect(reason)}")
      _ -> send_resp(conn, 400, "invalid group id")
    end
  end

  def mpe_report(conn, %{"index" => index_str}) do
    with {index, ""} <- Integer.parse(index_str),
         {:ok, sample} <- sample_by_index(index) do
      performance =
        PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
          total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
        )

      report = MidiFile.mpe_report(performance)
      filename = "#{download_sample_base_name(sample)}-mpe-events.txt"

      send_download(conn, {:binary, report}, filename: filename, content_type: "text/plain")
    else
      _ -> send_resp(conn, 404, "sample not found")
    end
  end

  def bitwig_mpe_midi(conn, %{"index" => index_str}) do
    with {index, ""} <- Integer.parse(index_str),
         {:ok, sample} <- sample_by_index(index) do
      performance =
        PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
          total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
        )

      midi_bytes =
        MidiFile.from_performance_bitwig(performance, sample.sample_context,
          trim_end_tick: SampleDb.sample_total_length_mbeats(sample)
        )

      filename = "#{download_sample_midi_base_name(sample)}.mid"

      send_download(conn, {:binary, midi_bytes}, filename: filename, content_type: "audio/midi")
    else
      _ -> send_resp(conn, 404, "sample not found")
    end
  end

  def sample_folder_zip(conn, %{"index" => index_str}) do
    with {index, ""} <- Integer.parse(index_str),
         {:ok, sample} <- sample_by_index(index),
         {:ok, zip_binary} <- build_sample_folder_zip(sample) do
      zip_name = "#{download_sample_midi_base_name(sample)}.zip"

      send_download(conn, {:binary, zip_binary},
        filename: zip_name,
        content_type: "application/zip"
      )
    else
      _ -> send_resp(conn, 404, "sample not found")
    end
  end

  defp sample_by_index(index) when is_integer(index) and index >= 0 do
    case Enum.at(SampleDb.default_samples(), index) do
      %{sample_entries: _entries, sample_context: _context, name: _name} = sample -> {:ok, sample}
      _ -> :error
    end
  end

  defp sample_by_index(_index), do: :error

  defp fetch_group_name(group_id) when is_binary(group_id) and group_id != "" do
    case ChordMatrixFolders.fetch_group(group_id) do
      {:ok, %{name: name}} when is_binary(name) and name != "" -> {:ok, name}
      {:ok, _group} -> {:ok, group_id}
      {:error, _reason} -> {:error, :group_not_found}
    end
  end

  defp fetch_group_name(_group_id), do: {:error, :group_not_found}

  defp list_samples_for_group(group_id) when is_binary(group_id) and group_id != "" do
    SampleDb.default_samples()
    |> Enum.filter(&(&1.chord_matrix_group_id == group_id))
  end

  defp list_samples_for_group(_group_id), do: []

  defp build_group_samples_zip(group_name, samples)
       when is_binary(group_name) and is_list(samples) do
    folder_name = filename_component(group_name)

    entries =
      Enum.map(samples, fn sample ->
        file_name = "#{download_sample_base_name(sample)}.mid"

        performance =
          PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
            total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
          )

        midi_bytes =
          MidiFile.from_performance_bitwig(performance, sample.sample_context,
            trim_end_tick: SampleDb.sample_total_length_mbeats(sample)
          )

        {String.to_charlist("#{folder_name}/#{file_name}"), midi_bytes}
      end)

    case :zip.create(~c"group_samples.zip", entries, [:memory]) do
      {:ok, {_zip_name, zip_binary}} -> {:ok, zip_binary}
      {:error, reason} -> {:error, reason}
    end
  end

  defp build_sample_folder_zip(sample) when is_map(sample) do
    midi_base_name = download_sample_midi_base_name(sample)
    folder_name = midi_base_name
    midi_file_name = "#{midi_base_name}.mid"
    wav_file_name = "#{midi_base_name}.wav"
    render_target_path = "./#{wav_file_name}"

    performance =
      PerformanceAssembler.generate_sample(sample.sample_entries, sample.sample_context,
        total_length_mbeats: SampleDb.sample_total_length_mbeats(sample)
      )

    midi_bytes =
      MidiFile.from_performance_bitwig(performance, sample.sample_context,
        trim_end_tick: SampleDb.sample_total_length_mbeats(sample)
      )

    metadata_lua =
      sample_metadata_lua(sample, wav_file_name, midi_file_name, render_target_path)

    reaper_script_lua = sample_reaper_render_script_lua()

    entries = [
      {String.to_charlist("#{folder_name}/#{midi_file_name}"), midi_bytes},
      {String.to_charlist("#{folder_name}/metadata.lua"), metadata_lua},
      {String.to_charlist("#{folder_name}/render_in_reaper.lua"), reaper_script_lua}
    ]

    case :zip.create(~c"sample_folder.zip", entries, [:memory]) do
      {:ok, {_zip_name, zip_binary}} -> {:ok, zip_binary}
      {:error, reason} -> {:error, reason}
    end
  end

  defp sample_metadata_lua(
         %{sample_context: sample_context},
         wav_file_name,
         midi_file_name,
         render_target_path
       )
       when is_binary(wav_file_name) and is_binary(midi_file_name) and
              is_binary(render_target_path) do
    {time_signature_num, time_signature_den} = sample_context.time_signature

    """
    return {
      bpm = #{sample_context.bpm},
      time_signature = {#{time_signature_num}, #{time_signature_den}},
      wav_file_name = \"#{wav_file_name}\",
      midi_file_name = \"#{midi_file_name}\",
      render_target_path = \"#{render_target_path}\"
    }
    """
  end

  defp sample_reaper_render_script_lua do
    """
    -- Mensch sample metadata loader for REAPER.
    -- Step 4: load/validate metadata.lua, import MIDI, load instrument VST,
    -- and render the selected track to WAV using metadata target name/path.
    --
    -- NOTE:
    -- Instead of using InsertMedia (which can open the "MIDI File Import" modal),
    -- this script inserts the MIDI source directly into a new take. This avoids
    -- manual dialog interaction and behaves like a single-track import without
    -- applying the MIDI tempo map prompt path.

    local CONFIG = {
      metadata_file = "metadata.lua",
      vst_name = "VST3i: Ctrl-E (Expressive)",
      vst_preset = "Bell Glock",
      preset_settle_seconds = 2.0
    }

    -- Display an error in REAPER and stop script execution.
    local function fail(message)
      reaper.ShowMessageBox(message, "Mensch Render", 0)
      error(message)
    end

    -- Resolve the directory where this script file is located.
    -- metadata.lua and the MIDI file are expected in the same folder.
    local function script_directory()
      local src = debug.getinfo(1, "S").source

      if type(src) ~= "string" or src:sub(1, 1) ~= "@" then
        fail("Unable to resolve script path. Run this script from a saved .lua file.")
      end

      local full_path = src:sub(2)
      local directory = full_path:match([[^(.*[/\\])]])

      if not directory or directory == "" then
        fail("Unable to resolve script directory.")
      end

      return directory
    end

    -- Join a base path and child path using the host OS separator.
    local function path_join(base, name)
      if base:sub(-1) == "/" or base:sub(-1) == string.char(92) then
        return base .. name
      end

      local sep = package.config:sub(1, 1)
      return base .. sep .. name
    end

    -- Split a target render path into directory + render pattern without extension.
    -- Example: ./foo/bar.wav => (<script_dir>/foo, bar)
    local function split_render_target(base_dir, render_target_path)
      local normalized = tostring(render_target_path or "")

      if normalized == "" then
        fail("metadata.lua missing render_target_path")
      end

      normalized = normalized:gsub(string.char(92), "/")

      local target_dir, target_file = normalized:match("^(.*)/(.-)$")

      if not target_file or target_file == "" then
        target_file = normalized
        target_dir = "."
      end

      if target_dir == "." then
        target_dir = base_dir
      elseif target_dir:sub(1, 2) == "./" then
        target_dir = path_join(base_dir, target_dir:sub(3))
      end

      local render_pattern = target_file:gsub("%.wav$", "")

      if render_pattern == "" then
        fail("metadata.lua render_target_path must include a filename")
      end

      return target_dir, render_pattern
    end

    -- Quick existence check for files.
    local function file_exists(path)
      local handle = io.open(path, "rb")

      if handle then
        handle:close()
        return true
      end

      return false
    end

    -- Load metadata.lua and verify it returns a table.
    local function load_metadata(base_dir)
      local metadata_path = path_join(base_dir, CONFIG.metadata_file)
      local chunk, load_err = loadfile(metadata_path)

      if not chunk then
        fail("Failed to load metadata.lua: " .. tostring(load_err))
      end

      local ok, metadata = pcall(chunk)

      if not ok then
        fail("Failed to execute metadata.lua: " .. tostring(metadata))
      end

      if type(metadata) ~= "table" then
        fail("metadata.lua must return a table")
      end

      return metadata
    end

    -- Require a non-empty string field in metadata.lua.
    local function require_string(metadata, key)
      local value = metadata[key]

      if type(value) ~= "string" or value == "" then
        fail("metadata.lua missing required string key: " .. key)
      end

      return value
    end

    -- Require time_signature in shape {num, den} with numeric values.
    local function require_time_signature(metadata)
      local ts = metadata.time_signature

      if type(ts) ~= "table" or type(ts[1]) ~= "number" or type(ts[2]) ~= "number" then
        fail("metadata.lua time_signature must be a table {num, den}")
      end

      return ts[1], ts[2]
    end

    -- Ensure there is a selected destination track for MIDI import.
    -- If no track is selected, create one and select it.
    local function ensure_target_track()
      local selected = reaper.GetSelectedTrack(0, 0)

      if selected then
        return selected
      end

      local track_index = reaper.CountTracks(0)
      reaper.InsertTrackAtIndex(track_index, true)

      local track = reaper.GetTrack(0, track_index)

      if not track then
        fail("Failed to create a track for MIDI import")
      end

      reaper.SetOnlyTrackSelected(track)
      return track
    end

    -- Import the MIDI file referenced by metadata.lua into the selected track.
    -- This uses a direct media source -> take path to avoid modal import dialogs.
    local function import_midi_from_metadata(track, base_dir, midi_file_name)
      local midi_path = path_join(base_dir, midi_file_name)

      if not file_exists(midi_path) then
        fail("MIDI file not found: " .. midi_path)
      end

      local source = reaper.PCM_Source_CreateFromFile(midi_path)

      if not source then
        fail("Failed to create MIDI source from file: " .. midi_path)
      end

      local item = reaper.AddMediaItemToTrack(track)

      if not item then
        fail("Failed to create media item for MIDI import")
      end

      local take = reaper.AddTakeToMediaItem(item)

      if not take then
        fail("Failed to create take for MIDI import")
      end

      local item_start_time = 0.0
      reaper.SetMediaItemPosition(item, item_start_time, false)

      -- Assigning the source transfers source ownership to the take.
      reaper.SetMediaItemTake_Source(take, source)

      local source_length, source_length_is_qn = reaper.GetMediaSourceLength(source)
      local final_item_length = 8.0

      if source_length and source_length > 0 then
        local item_length = source_length

        -- MIDI source length can be reported in QN depending on source type.
        if source_length_is_qn then
          local start_time = reaper.TimeMap2_QNToTime(0, 0)
          local end_time = reaper.TimeMap2_QNToTime(0, source_length)
          item_length = math.max(0, end_time - start_time)
        end

        if item_length > 0 then
          final_item_length = item_length
        end
      end

      -- Guarantee a positive item length so render bounds can be derived reliably.
      reaper.SetMediaItemLength(item, final_item_length, false)

      reaper.SetMediaItemSelected(item, true)
      reaper.UpdateItemInProject(item)
      reaper.UpdateArrange()

      -- Render exactly the imported MIDI item span.
      local render_start_time = item_start_time
      local render_end_time = item_start_time + final_item_length

      return midi_path, render_start_time, render_end_time, final_item_length
    end

    -- Try setting the exact requested preset name.
    -- Returns: applied?, matched_name
    local function try_set_exact_vst_preset(track, fx_index, requested_preset)
      if type(requested_preset) ~= "string" or requested_preset == "" then
        return false, nil
      end

      local preset_ok = reaper.TrackFX_SetPreset(track, fx_index, requested_preset)

      if preset_ok then
        return true, requested_preset
      end

      return false, nil
    end

    -- Run a callback after a wall-clock delay without blocking REAPER UI.
    local function run_after_seconds(seconds, callback)
      if type(callback) ~= "function" then
        fail("run_after_seconds requires a callback")
      end

      if type(seconds) ~= "number" or seconds <= 0 then
        callback()
        return
      end

      local deadline = reaper.time_precise() + seconds

      local function tick()
        if reaper.time_precise() >= deadline then
          callback()
          return
        end

        reaper.defer(tick)
      end

      reaper.defer(tick)
    end

    -- Load the configured VST instrument on the track and attempt to apply preset.
    local function load_vst_on_track(track)
      if type(CONFIG.vst_name) ~= "string" or CONFIG.vst_name == "" then
        fail("CONFIG.vst_name is missing")
      end

      local fx_index = reaper.TrackFX_AddByName(track, CONFIG.vst_name, false, -1)

      if fx_index < 0 then
        fail("Failed to add VST on track: " .. CONFIG.vst_name)
      end

      local preset_applied = false
      local preset_used = nil

      if type(CONFIG.vst_preset) == "string" and CONFIG.vst_preset ~= "" then
        preset_applied, preset_used =
          try_set_exact_vst_preset(track, fx_index, CONFIG.vst_preset)

        if not preset_applied then
          fail(
            "Failed to set exact VST preset: "
              .. CONFIG.vst_preset
              .. ". Ensure this exact REAPER host preset exists for "
              .. CONFIG.vst_name
          )
        end
      end

      return fx_index, preset_applied, preset_used
    end

    -- Snapshot current project render-related settings so we can restore them
    -- after script-driven rendering, avoiding persistent global setting drift.
    local function capture_render_context()
      local bounds_flag = reaper.GetSetProjectInfo(0, "RENDER_BOUNDSFLAG", 0, false)
      local _, render_file = reaper.GetSetProjectInfo_String(0, "RENDER_FILE", "", false)
      local _, render_pattern = reaper.GetSetProjectInfo_String(0, "RENDER_PATTERN", "", false)
      local loop_start, loop_end = reaper.GetSet_LoopTimeRange(false, false, 0, 0, false)

      return {
        bounds_flag = bounds_flag,
        render_file = render_file,
        render_pattern = render_pattern,
        loop_start = loop_start,
        loop_end = loop_end
      }
    end

    local function restore_render_context(context)
      if type(context) ~= "table" then
        return
      end

      if type(context.bounds_flag) == "number" then
        reaper.GetSetProjectInfo(0, "RENDER_BOUNDSFLAG", context.bounds_flag, true)
      end

      reaper.GetSetProjectInfo_String(0, "RENDER_FILE", tostring(context.render_file or ""), true)
      reaper.GetSetProjectInfo_String(0, "RENDER_PATTERN", tostring(context.render_pattern or ""), true)

      local loop_start = tonumber(context.loop_start) or 0
      local loop_end = tonumber(context.loop_end) or 0
      reaper.GetSet_LoopTimeRange(true, false, loop_start, loop_end, false)
    end

    -- Render only the selected track to the target location/name.
    -- Uses REAPER's current render format settings (configure once as WAV).
    local function render_selected_track_to_target(track, base_dir, render_target_path, render_start_time, render_end_time)
      local target_dir, render_pattern = split_render_target(base_dir, render_target_path)

      if reaper.RecursiveCreateDirectory then
        reaper.RecursiveCreateDirectory(target_dir, 0)
      end

      if type(render_start_time) ~= "number" or type(render_end_time) ~= "number" then
        fail("Invalid render time range")
      end

      if render_end_time <= render_start_time then
        fail("Render end time must be greater than start time")
      end

      reaper.SetOnlyTrackSelected(track)

      -- Ensure the track routes to master for render-through-master mode.
      reaper.SetMediaTrackInfo_Value(track, "B_MAINSEND", 1)

      local previous_render_context = capture_render_context()

      -- Use an explicit time selection derived from the imported MIDI item.
      reaper.GetSet_LoopTimeRange(true, false, render_start_time, render_end_time, false)

      -- 1 means render bounds = current time selection.
      reaper.GetSetProjectInfo(0, "RENDER_BOUNDSFLAG", 1, true)
      reaper.GetSetProjectInfo_String(0, "RENDER_FILE", target_dir, true)
      reaper.GetSetProjectInfo_String(0, "RENDER_PATTERN", render_pattern, true)

      -- Render project using current render settings and auto-close dialog.
      reaper.Main_OnCommand(42230, 0)

      restore_render_context(previous_render_context)

      return path_join(target_dir, render_pattern .. ".wav")
    end

    reaper.Undo_BeginBlock()

    local base_dir = script_directory()
    local metadata = load_metadata(base_dir)

    if type(metadata.bpm) ~= "number" then
      fail("metadata.lua missing numeric bpm")
    end

    local ts_num, ts_den = require_time_signature(metadata)
    local midi_file_name = require_string(metadata, "midi_file_name")
    local wav_file_name = require_string(metadata, "wav_file_name")
    local render_target_path = require_string(metadata, "render_target_path")

    local track = ensure_target_track()
    local imported_midi_path, render_start_time, render_end_time, imported_item_length =
      import_midi_from_metadata(track, base_dir, midi_file_name)
    local vst_fx_index, preset_applied, preset_used =
      load_vst_on_track(track)

    -- Make newly imported content visible before the delayed render step.
    reaper.TrackList_AdjustWindows(false)
    reaper.UpdateArrange()

    local function continue_to_render()
      local rendered_wav_path =
        render_selected_track_to_target(
          track,
          base_dir,
          render_target_path,
          render_start_time,
          render_end_time
        )

      local summary =
        "Metadata loaded, MIDI imported, VST loaded, and render triggered\\n"
        .. "bpm: " .. tostring(metadata.bpm) .. "\\n"
        .. "time_signature: " .. tostring(ts_num) .. "/" .. tostring(ts_den) .. "\\n"
        .. "midi_file_name: " .. midi_file_name .. "\\n"
        .. "imported_midi_path: " .. imported_midi_path .. "\\n"
        .. "imported_item_length: " .. tostring(imported_item_length) .. "\\n"
        .. "render_start_time: " .. tostring(render_start_time) .. "\\n"
        .. "render_end_time: " .. tostring(render_end_time) .. "\\n"
        .. "vst_name: " .. CONFIG.vst_name .. "\\n"
        .. "vst_preset: " .. tostring(CONFIG.vst_preset) .. "\\n"
        .. "preset_settle_seconds: " .. tostring(CONFIG.preset_settle_seconds) .. "\\n"
        .. "vst_preset_applied: " .. tostring(preset_applied) .. "\\n"
        .. "vst_preset_used: " .. tostring(preset_used) .. "\\n"
        .. "vst_fx_index: " .. tostring(vst_fx_index) .. "\\n"
        .. "rendered_wav_path: " .. rendered_wav_path .. "\\n"
        .. "wav_file_name: " .. wav_file_name .. "\\n"
        .. "render_target_path: " .. render_target_path

      reaper.ShowMessageBox(summary, "Mensch Render", 0)
      reaper.Undo_EndBlock("Mensch: load metadata + import MIDI + load VST + render WAV", -1)
    end

    run_after_seconds(CONFIG.preset_settle_seconds, continue_to_render)
    """
  end

  defp download_sample_midi_base_name(sample) when is_map(sample) do
    {group_name, matrix_name, preset_name} =
      case Map.get(sample, :blueprint_meta) do
        %{} = meta ->
          group_id = fetch_meta_string(meta, :chord_matrix_group_id, "")
          matrix_set_name = fetch_meta_string(meta, :chord_matrix_set_name, "")
          preset_set_name = fetch_meta_string(meta, :chord_matrix_preset_set_name, "")
          matrix_name = fetch_meta_string(meta, :chord_matrix_name, "chord_matrix")
          preset_name = fetch_meta_string(meta, :chord_matrix_preset_name, "preset")

          {
            resolve_group_name(group_id),
            prefixed_component_name(matrix_set_name, matrix_name),
            prefixed_component_name(preset_set_name, preset_name)
          }

        _ ->
          {"group", "chord_matrix", "preset"}
      end

    "#{filename_component(group_name)}-#{filename_component(matrix_name)}-#{filename_component(preset_name)}"
  end

  defp download_sample_base_name(sample) when is_map(sample) do
    {matrix_name, preset_name} =
      case Map.get(sample, :blueprint_meta) do
        %{} = meta ->
          matrix_set_name = fetch_meta_string(meta, :chord_matrix_set_name, "")
          preset_set_name = fetch_meta_string(meta, :chord_matrix_preset_set_name, "")
          matrix_name = fetch_meta_string(meta, :chord_matrix_name, "chord_matrix")
          preset_name = fetch_meta_string(meta, :chord_matrix_preset_name, "preset")

          {
            prefixed_component_name(matrix_set_name, matrix_name),
            prefixed_component_name(preset_set_name, preset_name)
          }

        _ ->
          {"chord_matrix", "preset"}
      end

    "#{filename_component(matrix_name)}-#{filename_component(preset_name)}"
  end

  defp resolve_group_name(group_id) when is_binary(group_id) do
    normalized = String.trim(group_id)

    if normalized == "" do
      "group"
    else
      case ChordMatrixFolders.fetch_group(normalized) do
        {:ok, %{name: name}} when is_binary(name) and name != "" -> name
        _ -> normalized
      end
    end
  end

  defp resolve_group_name(_group_id), do: "group"

  defp prefixed_component_name(set_name, base_name)
       when is_binary(set_name) and is_binary(base_name) do
    normalized_set_name = String.trim(set_name)
    normalized_base_name = String.trim(base_name)

    cond do
      normalized_set_name == "" and normalized_base_name == "" -> "sample"
      normalized_set_name == "" -> normalized_base_name
      normalized_base_name == "" -> normalized_set_name
      true -> normalized_set_name <> @set_name_separator <> normalized_base_name
    end
  end

  defp normalize_string(value) when is_binary(value), do: String.trim(value)
  defp normalize_string(_value), do: ""

  defp fetch_meta_string(meta, key, fallback) when is_map(meta) and is_atom(key) do
    value = Map.get(meta, key) || Map.get(meta, Atom.to_string(key))

    case value do
      val when is_binary(val) ->
        trimmed = String.trim(val)
        if trimmed == "", do: fallback, else: trimmed

      _ ->
        fallback
    end
  end

  defp filename_component(value) when is_binary(value) do
    value
    |> String.trim()
    |> String.replace(~r/\s+/u, "_")
    |> String.replace(~r/[^A-Za-z0-9_\-~]+/u, "")
    |> case do
      "" -> "sample"
      sanitized -> sanitized
    end
  end
end
