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
      leader_matrix_id: "chord_matrix_2026_12_24_10_42_40_2",
      manual_acceptances: %{},
      matrix_ids: ["chord_matrix_2026_12_24_10_42_40_2"],
      updated_at: "2026-12-24T10:42:40Z",
      inserted_at: "2026-12-24T10:42:40Z",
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
      leader_matrix_id: nil,
      manual_acceptances: %{},
      matrix_ids: [],
      updated_at: "2026-12-24T10:42:40Z",
      inserted_at: "2026-12-24T10:42:40Z",
      validity: %{
        status: :unknown,
        accepted_matrix_ids: [],
        checked_at: nil,
        invalid_matrix_ids: []
      }
    }
  ],
  updated_at: "2026-12-24T12:58:41Z",
  preset_sets: [
    %{
      id: "preset_set_259204",
      name: "Set 1",
      description: "",
      updated_at: "2026-12-24T12:58:41Z",
      presets: [
        %{
          id: "preset_default_26",
          machine: %{
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => 8,
              "pressure_attack_mbeats" => 50.0
            },
            blueprint_id: "progression__alternating_wander__dv1"
          },
          name: "Default",
          color: nil,
          pad_total_duration_mbeats: 4000,
          pad_sound_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default_26",
      inserted_at: "2026-12-24T11:27:19Z",
      validity: %{status: :valid, checked_at: "2026-12-24T12:58:41Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_26"
    }
  ],
  active_preset_set_id: "preset_set_259204",
  active_set_id: "set_3714",
  group_play_mode: true,
  inserted_at: "2026-12-24T10:42:40Z",
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []}
}
