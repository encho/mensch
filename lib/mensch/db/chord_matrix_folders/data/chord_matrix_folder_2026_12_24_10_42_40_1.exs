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
      matrix_ids: ["chord_matrix_2026_12_24_10_42_40_2"],
      leader_matrix_id: "chord_matrix_2026_12_24_10_42_40_2",
      inserted_at: "2026-12-24T10:42:40Z",
      updated_at: "2026-12-24T10:42:40Z",
      manual_acceptances: %{},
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
      matrix_ids: [],
      leader_matrix_id: nil,
      inserted_at: "2026-12-24T10:42:40Z",
      updated_at: "2026-12-24T10:42:40Z",
      manual_acceptances: %{},
      validity: %{
        status: :unknown,
        accepted_matrix_ids: [],
        checked_at: nil,
        invalid_matrix_ids: []
      }
    }
  ],
  preset_sets: [
    %{
      id: "preset_set_259204",
      name: "Set 1",
      description: "",
      presets: [
        %{
          id: "preset_default",
          machine: %{
            blueprint_id: "progression__alternating_wander__dv1",
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => 8,
              "pressure_attack_mbeats" => 50.0
            }
          },
          name: "Default",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default",
      inserted_at: "2026-12-24T11:27:19Z",
      updated_at: "2026-12-24T11:27:19Z",
      validity: %{status: :valid, checked_at: "2026-12-24T11:27:19Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default"
    }
  ],
  active_preset_set_id: "preset_set_259204",
  inserted_at: "2026-12-24T10:42:40Z",
  updated_at: "2026-12-24T10:42:40Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  active_set_id: "set_3714"
}
