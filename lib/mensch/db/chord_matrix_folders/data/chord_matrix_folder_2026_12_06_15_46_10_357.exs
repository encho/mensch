%{
  id: "chord_matrix_folder_2026_12_06_15_46_10_357",
  name: "C Major Diatonic SImple",
  version: 1,
  updated_at: "2026-12-06T19:39:11Z",
  active_preset_id: "aaaaaaa_921",
  presets: [
    %{
      id: "preset_default",
      machine: %{
        additional_params: %{
          "direction_mode" => "alternate",
          "number_of_inversions" => 4,
          "pressure_attack_mbeats" => 50.0
        },
        blueprint_id: "progression__alternating_wander__dv1"
      },
      name: "Default",
      pad_sound_mbeats: 3000
    },
    %{
      id: "test_1_102",
      machine: %{
        additional_params: %{
          "pressure_attack_mbeats" => 120.0,
          "pressure_curve" => "sine",
          "velocity" => 100
        },
        blueprint_id: "progression__steady_strum__strum1"
      },
      name: "test 1",
      pad_sound_mbeats: 2000
    },
    %{
      id: "aaaaaaa_921",
      machine: %{
        additional_params: %{
          "direction_mode" => "alternate",
          "number_of_inversions" => 8,
          "pressure_attack_mbeats" => 50.0
        },
        blueprint_id: "progression__alternating_wander__dv1"
      },
      name: "aaaaaaa",
      pad_sound_mbeats: 4000
    }
  ],
  inserted_at: "2026-12-06T15:46:10Z",
  leader_matrix_id: "chord_matrix_2026_11_29_15_21_48_6",
  matrix_ids: [
    "chord_matrix_2026_11_29_15_21_48_6",
    "chord_matrix_2026_12_06_16_06_15_408",
    "chord_matrix_2026_12_06_16_06_25_409",
    "chord_matrix_2026_12_06_16_06_25_410",
    "chord_matrix_2026_12_06_16_06_25_411",
    "chord_matrix_2026_12_06_16_06_25_412",
    "chord_matrix_2026_12_06_16_06_26_413",
    "chord_matrix_2026_12_06_16_06_26_414",
    "chord_matrix_2026_12_06_16_55_43_507"
  ],
  validity: %{
    status: :invalid,
    checked_at: "2026-12-06T19:39:11Z",
    invalid_matrix_ids: [
      "chord_matrix_2026_12_06_16_06_25_409",
      "chord_matrix_2026_12_06_16_06_25_410",
      "chord_matrix_2026_12_06_16_06_25_411",
      "chord_matrix_2026_12_06_16_06_25_412",
      "chord_matrix_2026_12_06_16_06_26_413",
      "chord_matrix_2026_12_06_16_06_26_414",
      "chord_matrix_2026_12_06_16_55_43_507"
    ]
  }
}
