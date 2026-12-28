%{
  id: "chord_matrix_folder_2026_12_23_12_31_15_1798",
  name: "Laura",
  version: 1,
  description: "C major Diatonic Chords",
  sets: [
    %{
      id: "set_default",
      name: "C Major Cush Ionian",
      description: "",
      matrix_ids: [
        "chord_matrix_2026_12_23_12_31_38_1799",
        "chord_matrix_2026_12_23_12_41_57_1820",
        "chord_matrix_2026_12_24_10_05_37_8"
      ],
      leader_matrix_id: "chord_matrix_2026_12_23_12_31_38_1799",
      inserted_at: "2026-12-23T12:31:15Z",
      updated_at: "2026-12-25T09:37:55Z",
      manual_acceptances: %{
        "chord_matrix_2026_12_23_12_41_57_1820" => %{
          "0:0" => %{
            source: %{scope: :pad, column: 0, row: 0},
            accepted_at: "2026-12-23T12:46:41Z",
            leader_essence: {:c, :maj, nil}
          },
          "0:1" => %{
            source: %{scope: :pad, column: 1, row: 0},
            accepted_at: "2026-12-23T12:46:44Z",
            leader_essence: {:d, :min, nil}
          },
          "0:2" => %{
            source: %{scope: :pad, column: 2, row: 0},
            accepted_at: "2026-12-23T12:46:46Z",
            leader_essence: {:e, :min, nil}
          },
          "0:3" => %{
            source: %{scope: :pad, column: 3, row: 0},
            accepted_at: "2026-12-23T12:46:50Z",
            leader_essence: {:f, :maj, nil}
          },
          "0:4" => %{
            source: %{scope: :pad, column: 4, row: 0},
            accepted_at: "2026-12-23T12:46:52Z",
            leader_essence: {:g, :maj, nil}
          },
          "0:5" => %{
            source: %{scope: :pad, column: 5, row: 0},
            accepted_at: "2026-12-23T12:46:55Z",
            leader_essence: {:a, :min, nil}
          },
          "0:6" => %{
            source: %{scope: :pad, column: 6, row: 0},
            accepted_at: "2026-12-23T12:46:58Z",
            leader_essence: {:b, :dim, nil}
          },
          "1:0" => %{
            source: %{scope: :pad, column: 0, row: 1},
            accepted_at: "2026-12-23T12:47:01Z",
            leader_essence: {:c, :maj, nil}
          },
          "1:1" => %{
            source: %{scope: :pad, column: 1, row: 1},
            accepted_at: "2026-12-23T12:47:03Z",
            leader_essence: {:d, :min, nil}
          },
          "1:2" => %{
            source: %{scope: :pad, column: 2, row: 1},
            accepted_at: "2026-12-23T12:47:06Z",
            leader_essence: {:e, :min, nil}
          },
          "1:3" => %{
            source: %{scope: :pad, column: 3, row: 1},
            accepted_at: "2026-12-23T12:47:09Z",
            leader_essence: {:f, :maj, nil}
          },
          "1:4" => %{
            source: %{scope: :pad, column: 4, row: 1},
            accepted_at: "2026-12-23T12:47:12Z",
            leader_essence: {:g, :maj, nil}
          },
          "1:5" => %{
            source: %{scope: :pad, column: 5, row: 1},
            accepted_at: "2026-12-23T12:47:14Z",
            leader_essence: {:a, :min, nil}
          },
          "1:6" => %{
            source: %{scope: :pad, column: 6, row: 1},
            accepted_at: "2026-12-23T12:47:17Z",
            leader_essence: {:b, :dim, nil}
          }
        }
      },
      validity: %{
        status: :accepted,
        accepted_matrix_ids: ["chord_matrix_2026_12_23_12_41_57_1820"],
        checked_at: "2026-12-25T09:37:55Z",
        invalid_matrix_ids: []
      }
    },
    %{
      id: "set_470082",
      name: "C Major Cush Dorian",
      description: "",
      matrix_ids: [
        "chord_matrix_2026_12_24_10_38_02_169",
        "chord_matrix_2026_12_24_10_38_25_179",
        "chord_matrix_2026_12_24_10_38_30_182"
      ],
      leader_matrix_id: "chord_matrix_2026_12_24_10_38_02_169",
      inserted_at: "2026-12-24T10:37:52Z",
      updated_at: "2026-12-24T13:15:18Z",
      manual_acceptances: %{},
      validity: %{
        status: :invalid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-24T11:42:23Z",
        invalid_matrix_ids: [
          "chord_matrix_2026_12_24_10_38_25_179",
          "chord_matrix_2026_12_24_10_38_30_182"
        ]
      }
    },
    %{
      id: "set_1097858",
      name: "C Major Cush Mixolydian",
      description: "",
      matrix_ids: ["chord_matrix_2026_12_24_10_59_08_364"],
      leader_matrix_id: "chord_matrix_2026_12_24_10_59_08_364",
      inserted_at: "2026-12-24T10:59:03Z",
      updated_at: "2026-12-25T09:36:57Z",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-25T09:36:57Z",
        invalid_matrix_ids: []
      }
    }
  ],
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 8000,
  inserted_at: "2026-12-23T12:31:15Z",
  updated_at: "2026-12-25T13:34:55Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  active_set_id: "set_default",
  preset_sets: [
    %{
      id: "preset_set_212869",
      name: "Set 1",
      description: "",
      presets: [
        %{
          id: "preset_default_24",
          machine: %{
            blueprint_id: "dynamic_voicing__alternating_wander",
            additional_params: %{
              "direction_mode" => "up",
              "number_of_inversions" => "8",
              "pressure_attack_mbeats" => "50.0"
            }
          },
          name: "Arpeggio UP",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 8000
        },
        %{
          id: "steady_strum_1811",
          machine: %{
            blueprint_id: "strum__steady_strum",
            additional_params: %{
              "pressure_attack_mbeats" => "50.0",
              "pressure_curve" => "triangle",
              "velocity" => "62"
            }
          },
          name: "Steady Strum",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 8000
        },
        %{
          id: "preset_c288_867",
          machine: %{
            blueprint_id: "strum__steady_strum",
            additional_params: %{
              "pressure_attack_mbeats" => "120.0",
              "pressure_curve" => "sine",
              "velocity" => "100"
            }
          },
          name: "Arpeggio DOWN",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 8000
        },
        %{
          id: "preset_9208_1817_1818",
          machine: %{
            blueprint_id: "dynamic_voicing__dynamic_voicing",
            additional_params: %{
              "cycle_count" => "1",
              "direction_mode" => "cycle_up",
              "number_of_inversions" => "7",
              "pressure_attack_mbeats" => "0",
              "pressure_curve" => "sine",
              "pressure_curve_anchor" => "sample",
              "pressure_curve_cycles_per_bar" => "10.0",
              "pressure_curve_max" => "0.0",
              "pressure_curve_min" => "0.0",
              "pressure_curve_shift_mbeats" => "0.0",
              "pressure_decay_mbeats" => "100",
              "pressure_mode" => "add",
              "pressure_release_mbeats" => "85",
              "pressure_sustain_level" => "0.68"
            }
          },
          name: "Dynamic Voicing",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 8000
        }
      ],
      active_preset_id: "preset_9208_1817_1818",
      inserted_at: "2026-12-24T11:27:19Z",
      updated_at: "2026-12-25T13:34:55Z",
      validity: %{status: :valid, checked_at: "2026-12-25T13:34:55Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_24"
    },
    %{
      id: "preset_set_1734978",
      name: "Set 2",
      description: "",
      presets: [
        %{
          id: "preset_default_25",
          machine: %{
            blueprint_id: "dynamic_voicing__alternating_wander",
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => "12",
              "pressure_attack_mbeats" => "50.0"
            }
          },
          name: "Default",
          color: nil,
          pad_sound_mbeats: 8000,
          pad_total_duration_mbeats: 16000
        },
        %{
          id: "preset_11cc_846",
          machine: %{
            blueprint_id: "strum__steady_strum",
            additional_params: %{
              "pressure_attack_mbeats" => "50.0",
              "pressure_curve" => "triangle",
              "velocity" => "62"
            }
          },
          name: "Steady Strum",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 16000
        }
      ],
      active_preset_id: "preset_default_25",
      inserted_at: "2026-12-24T12:39:19Z",
      updated_at: "2026-12-24T13:18:29Z",
      validity: %{status: :valid, checked_at: "2026-12-24T12:58:41Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_25"
    }
  ],
  active_preset_set_id: "preset_set_212869"
}
