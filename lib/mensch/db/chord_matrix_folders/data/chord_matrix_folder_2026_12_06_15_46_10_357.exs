%{
  id: "chord_matrix_folder_2026_12_06_15_46_10_357",
  name: "C Major Diatonic Set",
  version: 1,
  description: "A C Major Diatonic performance set.",
  sets: [
    %{
      id: "set_default",
      name: "Set 1",
      description: "",
      matrix_ids: [
        "chord_matrix_2026_12_21_20_44_22_2872",
        "chord_matrix_2026_12_21_20_52_41_2965",
        "chord_matrix_2026_12_21_20_58_45_2988",
        "chord_matrix_2026_12_21_21_12_38_4",
        "chord_matrix_2026_12_21_21_30_52_71",
        "chord_matrix_2026_12_21_21_34_58_72",
        "chord_matrix_2026_12_21_21_43_09_98"
      ],
      leader_matrix_id: "chord_matrix_2026_12_21_20_44_22_2872",
      inserted_at: "2026-12-06T15:46:10Z",
      updated_at: "2026-12-24T10:27:18Z",
      manual_acceptances: %{},
      validity: %{
        status: :invalid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-22T14:37:54Z",
        invalid_matrix_ids: ["chord_matrix_2026_12_21_20_52_41_2965"]
      }
    }
  ],
  inserted_at: "2026-12-06T15:46:10Z",
  updated_at: "2026-12-24T10:27:18Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  preset_sets: [
    %{
      id: "preset_set_213893",
      name: "Set 1",
      description: "",
      presets: [
        %{
          id: "preset_default",
          machine: %{
            blueprint_id: "progression__alternating_wander__dv1",
            additional_params: %{
              "direction_mode" => "down",
              "number_of_inversions" => "6",
              "pressure_attack_mbeats" => "50.0"
            }
          },
          name: "Default",
          color: nil,
          pad_sound_mbeats: 3000,
          pad_total_duration_mbeats: 4000
        },
        %{
          id: "preset_e0d2_1532",
          machine: %{
            blueprint_id: "progression__steady_strum__strum1",
            additional_params: %{
              "pressure_attack_mbeats" => "50.0",
              "pressure_curve" => "sine",
              "velocity" => "100"
            }
          },
          name: "Preset E0D2",
          color: nil,
          pad_sound_mbeats: 6000,
          pad_total_duration_mbeats: 8000
        },
        %{
          id: "preset_801e_2989",
          machine: %{
            blueprint_id: "progression__steady_strum__strum1",
            additional_params: %{
              "pressure_attack_mbeats" => "50.0",
              "pressure_curve" => "square",
              "velocity" => "100"
            }
          },
          name: "Preset 801E",
          color: nil,
          pad_sound_mbeats: 2000,
          pad_total_duration_mbeats: 4000
        },
        %{
          id: "preset_834f_5",
          machine: %{
            blueprint_id: "progression__alternating_wander__dv1",
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => "8",
              "pressure_attack_mbeats" => "50.0"
            }
          },
          name: "Preset 834F",
          color: nil,
          pad_sound_mbeats: 2000,
          pad_total_duration_mbeats: 4000
        }
      ],
      active_preset_id: "preset_801e_2989",
      inserted_at: "2026-12-24T11:27:19Z",
      updated_at: "2026-12-24T11:27:19Z",
      validity: %{
        status: :invalid,
        checked_at: "2026-12-24T11:27:19Z",
        invalid_preset_ids: ["preset_e0d2_1532"]
      },
      leader_preset_id: "preset_801e_2989"
    }
  ],
  active_preset_set_id: "preset_set_213893",
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 2000,
  preset_default_pad_total_duration_mbeats: 4000,
  active_set_id: "set_default"
}
