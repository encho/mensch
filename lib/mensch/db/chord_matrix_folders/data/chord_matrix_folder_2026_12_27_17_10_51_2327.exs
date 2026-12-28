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
      matrix_ids: ["chord_matrix_2026_12_27_17_11_10_2332"],
      leader_matrix_id: "chord_matrix_2026_12_27_17_11_10_2332",
      inserted_at: "2026-12-27T17:10:51Z",
      updated_at: "2026-12-27T17:13:27Z",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-27T17:13:27Z",
        invalid_matrix_ids: []
      }
    }
  ],
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  inserted_at: "2026-12-27T17:10:51Z",
  updated_at: "2026-12-27T17:30:18Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  active_set_id: "set_2328",
  preset_sets: [
    %{
      id: "preset_set_2330",
      name: "Set 1",
      description: "",
      presets: [
        %{
          id: "preset_default_2329",
          machine: %{
            blueprint_id: "strum__steady_strum",
            additional_params: %{
              "pressure_attack_mbeats" => "120.0",
              "pressure_curve" => "sine",
              "velocity" => "100"
            }
          },
          name: "Default",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 4000
        },
        %{
          id: "preset_9d0d_2360_2361",
          machine: %{
            blueprint_id: "dynamic_voicing__alternating_wander",
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => "8",
              "pressure_attack_mbeats" => "50.0"
            }
          },
          name: "Preset 9D0D",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 4000
        }
      ],
      active_preset_id: "preset_9d0d_2360_2361",
      inserted_at: "2026-12-27T17:10:51Z",
      updated_at: "2026-12-27T17:30:18Z",
      validity: %{status: :valid, checked_at: "2026-12-27T17:30:06Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_2329"
    }
  ],
  active_preset_set_id: "preset_set_2330"
}
