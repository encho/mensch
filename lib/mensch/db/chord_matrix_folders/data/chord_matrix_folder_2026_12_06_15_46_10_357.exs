%{
  id: "chord_matrix_folder_2026_12_06_15_46_10_357",
  name: "C Major Diatonic SImple",
  version: 1,
  matrix_ids: ["chord_matrix_2026_11_29_15_21_48_6", "chord_matrix_2026_12_06_20_02_44_4",
   "chord_matrix_2026_12_21_12_40_01_808", "chord_matrix_2026_12_21_12_40_18_809"],
  validity: %{
    status: :invalid,
    invalid_matrix_ids: ["chord_matrix_2026_12_06_20_02_44_4",
     "chord_matrix_2026_12_21_12_40_01_808", "chord_matrix_2026_12_21_12_40_18_809"],
    checked_at: "2026-12-21T13:20:20Z"
  },
  presets: [
    %{
      id: "preset_default",
      machine: %{
        blueprint_id: "progression__alternating_wander__dv1",
        additional_params: %{
          "direction_mode" => "alternate",
          "number_of_inversions" => 4,
          "pressure_attack_mbeats" => 50.0
        }
      },
      name: "Default",
      pad_sound_mbeats: 3000
    },
    %{
      id: "test_1_102",
      machine: %{
        blueprint_id: "progression__steady_strum__strum1",
        additional_params: %{
          "pressure_attack_mbeats" => 120.0,
          "pressure_curve" => "sine",
          "velocity" => 100
        }
      },
      name: "test 1",
      pad_sound_mbeats: 2000
    },
    %{
      id: "aaaaaaa_921",
      machine: %{
        blueprint_id: "progression__alternating_wander__dv1",
        additional_params: %{
          "direction_mode" => "alternate",
          "number_of_inversions" => 8,
          "pressure_attack_mbeats" => 50.0
        }
      },
      name: "aaaaaaa",
      pad_sound_mbeats: 4000
    }
  ],
  leader_matrix_id: "chord_matrix_2026_11_29_15_21_48_6",
  active_preset_id: "test_1_102",
  inserted_at: "2026-12-06T15:46:10Z",
  updated_at: "2026-12-21T13:20:20Z"
}
