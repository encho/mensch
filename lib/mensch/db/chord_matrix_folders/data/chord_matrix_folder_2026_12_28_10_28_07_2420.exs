%{
  id: "chord_matrix_folder_2026_12_28_10_28_07_2420",
  name: "Horizons",
  version: 1,
  description: "",
  sets: [
    %{
      id: "set_2421",
      name: "Set 1",
      description: "",
      matrix_ids: [
        "chord_matrix_2026_12_28_10_28_12_2425",
        "chord_matrix_2026_12_28_10_35_13_2481"
      ],
      leader_matrix_id: "chord_matrix_2026_12_28_10_28_12_2425",
      inserted_at: "2026-12-28T10:28:07Z",
      updated_at: "2026-12-28T12:48:13Z",
      manual_acceptances: %{},
      validity: %{
        status: :invalid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-28T12:48:13Z",
        invalid_matrix_ids: ["chord_matrix_2026_12_28_10_35_13_2481"]
      }
    }
  ],
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  inserted_at: "2026-12-28T10:28:07Z",
  updated_at: "2026-12-28T12:48:29Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  active_set_id: "set_2421",
  preset_sets: [
    %{
      id: "preset_set_2423",
      name: "Set 1",
      description: "",
      presets: [
        %{
          id: "preset_default_2422",
          machine: %{
            blueprint_id: "dynamic_voicing__alternating_wander",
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
        },
        %{
          id: "preset_5d0e_2675_2676",
          machine: %{
            blueprint_id: "strum__steady_strum",
            additional_params: %{
              "pressure_attack_mbeats" => "50.0",
              "pressure_curve" => "sine",
              "velocity" => "100"
            }
          },
          name: "Preset 5D0E",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 8000
        }
      ],
      active_preset_id: "preset_5d0e_2675_2676",
      inserted_at: "2026-12-28T10:28:07Z",
      updated_at: "2026-12-28T12:48:29Z",
      validity: %{
        status: :invalid,
        checked_at: "2026-12-28T12:48:29Z",
        invalid_preset_ids: ["preset_5d0e_2675_2676"]
      },
      leader_preset_id: "preset_default_2422"
    }
  ],
  active_preset_set_id: "preset_set_2423"
}
