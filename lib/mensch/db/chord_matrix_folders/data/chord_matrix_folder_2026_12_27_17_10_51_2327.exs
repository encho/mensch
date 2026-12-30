%{
  id: "chord_matrix_folder_2026_12_27_17_10_51_2327",
  name: "Philipp",
  version: 1,
  description: "",
  sets: [
    %{
      id: "set_2328",
      name: "Set 1",
      description: "",
      inserted_at: "2026-12-27T17:10:51Z",
      updated_at: "2026-12-27T17:13:27Z",
      leader_matrix_id: "chord_matrix_2026_12_27_17_11_10_2332",
      manual_acceptances: %{},
      matrix_ids: ["chord_matrix_2026_12_27_17_11_10_2332"],
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-27T17:13:27Z",
        invalid_matrix_ids: []
      }
    }
  ],
  inserted_at: "2026-12-27T17:10:51Z",
  updated_at: "2026-12-30T10:33:25Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  group_play_mode: true,
  preset_sets: [
    %{
      id: "preset_set_2330",
      name: "Set 1",
      description: "",
      bpm: 120,
      presets: [
        %{
          id: "preset_default_2329",
          machine: %{
            additional_params: %{
              "pressure_attack_mbeats" => "120.0",
              "pressure_curve" => "sine",
              "velocity" => "100"
            },
            blueprint_id: "strum__steady_strum"
          },
          name: "Default",
          color: nil,
          pad_silence_mbeats: 0,
          pad_sound_mbeats: 4000
        },
        %{
          id: "preset_9d0d_2360_2361",
          machine: %{
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => "8",
              "pressure_attack_mbeats" => "50.0"
            },
            blueprint_id: "dynamic_voicing__alternating_wander"
          },
          name: "Preset 9D0D",
          color: nil,
          pad_silence_mbeats: 0,
          pad_sound_mbeats: 4000
        }
      ],
      active_preset_id: "preset_9d0d_2360_2361",
      inserted_at: "2026-12-27T17:10:51Z",
      updated_at: "2026-12-27T17:30:18Z",
      validity: %{status: :valid, checked_at: "2026-12-27T17:30:06Z", invalid_preset_ids: []},
      time_signature: {4, 4},
      frame_mbeats: 50,
      leader_preset_id: "preset_default_2329"
    }
  ],
  active_preset_set_id: "preset_set_2330",
  active_set_id: "set_2328"
}
