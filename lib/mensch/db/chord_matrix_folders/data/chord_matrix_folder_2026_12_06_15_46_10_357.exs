%{
  id: "chord_matrix_folder_2026_12_06_15_46_10_357",
  name: "C Major Diatonic Set",
  version: 1,
  description: "A C Major Diatonic performance set.",
  matrix_ids: ["chord_matrix_2026_11_29_15_21_48_6", "chord_matrix_2026_12_06_20_02_44_4",
   "chord_matrix_2026_12_21_12_40_01_808", "chord_matrix_2026_12_21_17_07_05_1518",
   "chord_matrix_2026_12_21_20_44_22_2872", "chord_matrix_2026_12_21_20_52_41_2965",
   "chord_matrix_2026_12_21_20_58_45_2988"],
  validity: %{
    status: :invalid,
    invalid_matrix_ids: ["chord_matrix_2026_12_06_20_02_44_4",
     "chord_matrix_2026_12_21_12_40_01_808", "chord_matrix_2026_12_21_17_07_05_1518"],
    checked_at: "2026-12-21T20:58:45Z",
    accepted_matrix_ids: []
  },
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
      color: nil,
      pad_sound_mbeats: 2000,
      pad_total_duration_mbeats: 2000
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
      color: "violet",
      pad_sound_mbeats: 4000,
      pad_total_duration_mbeats: 4000
    },
    %{
      id: "hehe_1343",
      machine: %{
        blueprint_id: "progression__steady_strum__strum1",
        additional_params: %{
          "pressure_attack_mbeats" => 120.0,
          "pressure_curve" => "sine",
          "velocity" => 100
        }
      },
      name: "hehe",
      color: nil,
      pad_sound_mbeats: 2000,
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
      pad_sound_mbeats: 2000,
      pad_total_duration_mbeats: 4000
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
      id: "square_strum_2990",
      machine: %{
        blueprint_id: "progression__steady_strum__strum1",
        additional_params: %{
          "pressure_attack_mbeats" => "50.0",
          "pressure_curve" => "square",
          "velocity" => "100"
        }
      },
      name: "Square Strum",
      color: nil,
      pad_sound_mbeats: 2000,
      pad_total_duration_mbeats: 4000
    }
  ],
  leader_matrix_id: "chord_matrix_2026_11_29_15_21_48_6",
  active_preset_id: "preset_801e_2989",
  inserted_at: "2026-12-06T15:46:10Z",
  updated_at: "2026-12-21T21:05:44Z",
  manual_acceptances: %{
    "chord_matrix_2026_12_06_20_02_44_4" => %{
      "0:0" => %{
        source: %{scope: :pad, column: 0, row: 0},
        leader_essence: {:c, :maj, nil},
        accepted_at: "2026-12-21T14:08:25Z"
      },
      "3:0" => %{
        source: %{scope: :pad, column: 0, row: 3},
        leader_essence: {:e, :min11, nil},
        accepted_at: "2026-12-21T14:29:38Z"
      },
      "scope:column:8" => %{
        source: %{index: 8, scope: :column},
        accepted_at: "2026-12-21T14:29:25Z"
      },
      "scope:row:4" => %{source: %{index: 4, scope: :row}, accepted_at: "2026-12-21T14:29:18Z"}
    },
    "chord_matrix_2026_12_21_12_40_01_808" => %{
      "2:0" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:d, :maj11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "2:1" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:e, :min11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "2:2" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:f_sharp, :min7_add11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "2:3" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:g, :maj11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "2:4" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:a, :dom11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "2:5" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:b, :min11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "2:6" => %{
        source: %{index: 2, scope: :row},
        leader_essence: {:c_sharp, :min7_add11, nil},
        accepted_at: "2026-12-21T14:30:35Z"
      },
      "missing:row:3" => %{
        source: %{index: 3, scope: {:missing, :row}},
        accepted_at: "2026-12-21T14:30:21Z"
      },
      "scope:row:2" => %{source: %{index: 2, scope: :row}, accepted_at: "2026-12-21T14:30:35Z"}
    }
  },
  preset_default_pad_sound_mbeats: 2000,
  preset_default_pad_total_duration_mbeats: 4000,
  group_play_mode: true
}
