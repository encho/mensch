%{
  id: "chord_matrix_folder_2026_12_24_10_42_40_1",
  name: "Debug Set",
  version: 1,
  description: "",
  sets: [
    %{
      id: "set_3650",
      name: "Set 1",
      description: "",
      inserted_at: "2026-12-24T10:42:40Z",
      updated_at: "2026-12-24T10:42:40Z",
      leader_matrix_id: "chord_matrix_2026_12_24_10_42_40_2",
      manual_acceptances: %{},
      matrix_ids: ["chord_matrix_2026_12_24_10_42_40_2"],
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-24T10:42:40Z",
        invalid_matrix_ids: []
      }
    },
    %{
      id: "set_3714",
      name: "Set 2",
      description: "",
      inserted_at: "2026-12-24T10:42:40Z",
      updated_at: "2026-12-24T10:42:40Z",
      leader_matrix_id: nil,
      manual_acceptances: %{},
      matrix_ids: [],
      validity: %{
        status: :unknown,
        accepted_matrix_ids: [],
        checked_at: nil,
        invalid_matrix_ids: []
      }
    }
  ],
  inserted_at: "2026-12-24T10:42:40Z",
  updated_at: "2026-12-30T10:33:25Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  group_play_mode: true,
  preset_sets: [
    %{
      id: "preset_set_259204",
      name: "Set 1",
      description: "",
      bpm: 120,
      presets: [
        %{
          id: "preset_default_26",
          machine: %{
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => 8,
              "pressure_attack_mbeats" => 50.0
            },
            blueprint_id: "dynamic_voicing__alternating_wander"
          },
          name: "Default",
          color: nil,
          pad_silence_mbeats: 0,
          pad_sound_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default_26",
      inserted_at: "2026-12-24T11:27:19Z",
      updated_at: "2026-12-24T12:58:41Z",
      validity: %{status: :valid, checked_at: "2026-12-24T12:58:41Z", invalid_preset_ids: []},
      time_signature: {4, 4},
      frame_mbeats: 50,
      leader_preset_id: "preset_default_26"
    }
  ],
  active_preset_set_id: "preset_set_259204",
  active_set_id: "set_3714"
}
