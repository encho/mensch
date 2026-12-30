%{
  id: "chord_matrix_folder_2026_12_28_10_28_07_2420",
  name: "Horizons",
  version: 1,
  description: "hello",
  sets: [
    %{
      id: "set_2421",
      name: "Set 1",
      description: "",
      matrix_ids: ["chord_matrix_2026_12_28_10_28_12_2425",
       "chord_matrix_2026_12_28_14_02_42_21952", "chord_matrix_2026_12_28_14_05_54_25770",
       "chord_matrix_2026_12_29_13_12_57_33150", "chord_matrix_2026_12_29_13_17_24_34811",
       "chord_matrix_2026_12_29_13_20_07_43347"],
      leader_matrix_id: "chord_matrix_2026_12_28_10_28_12_2425",
      inserted_at: "2026-12-28T10:28:07Z",
      updated_at: "2026-12-29T13:20:07Z",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-29T13:20:07Z",
        invalid_matrix_ids: []
      }
    },
    %{
      id: "set_43444",
      name: "Set 2",
      description: "",
      matrix_ids: ["chord_matrix_2026_12_29_13_31_05_43447"],
      leader_matrix_id: "chord_matrix_2026_12_29_13_31_05_43447",
      inserted_at: "2026-12-29T13:31:03Z",
      updated_at: "2026-12-29T15:23:06Z",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-29T15:23:06Z",
        invalid_matrix_ids: []
      }
    }
  ],
  group_play_mode: true,
  inserted_at: "2026-12-28T10:28:07Z",
  updated_at: "2026-12-30T11:41:55Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  active_set_id: "set_2421",
  preset_sets: [
    %{
      id: "preset_set_2423",
      name: "Set 1",
      description: "",
      bpm: 120,
      frame_mbeats: 40,
      time_signature: {4, 4},
      presets: [
        %{
          id: "preset_default_2422",
          machine: %{
            blueprint_id: "dynamic_voicing__alternating_wander",
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => "8",
              "pressure_attack_mbeats" => "50.0"
            }
          },
          name: "Default",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_silence_mbeats: 0
        },
        %{
          id: "preset_5d0e_2675_2676",
          machine: %{
            blueprint_id: "dynamic_voicing__dynamic_voicing",
            additional_params: %{
              "cycle_count" => "1",
              "direction_mode" => "cycle_up",
              "number_of_inversions" => "4",
              "pressure_attack_mbeats" => "0",
              "pressure_curve" => "square",
              "pressure_curve_anchor" => "sample",
              "pressure_curve_cycles_per_bar" => "10.0",
              "pressure_curve_max" => "0.0",
              "pressure_curve_min" => "0.0",
              "pressure_curve_shift_mbeats" => "0.0",
              "pressure_decay_mbeats" => "280.0",
              "pressure_mode" => "add",
              "pressure_release_mbeats" => "0",
              "pressure_sustain_level" => "0.68"
            }
          },
          name: "Preset 5D0E",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_silence_mbeats: 4000
        },
        %{
          id: "strum_25968_25969",
          machine: %{
            blueprint_id: "strum__steady_strum",
            additional_params: %{
              "pressure_attack_mbeats" => "0",
              "pressure_curve" => "sine",
              "velocity" => "100"
            }
          },
          name: "strum",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_silence_mbeats: 0
        }
      ],
      active_preset_id: "strum_25968_25969",
      inserted_at: "2026-12-28T10:28:07Z",
      updated_at: "2026-12-30T11:41:55Z",
      validity: %{status: :valid, checked_at: "2026-12-30T11:24:14Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_2422"
    },
    %{
      id: "preset_set_59469",
      name: "Set 2",
      description: "",
      bpm: 120,
      frame_mbeats: 50,
      time_signature: {4, 4},
      presets: [
        %{
          id: "preset_default_59468",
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
          pad_silence_mbeats: 0
        }
      ],
      active_preset_id: "preset_default_59468",
      inserted_at: "2026-12-30T10:34:19Z",
      updated_at: "2026-12-30T11:09:05Z",
      validity: %{status: :valid, checked_at: "2026-12-30T10:34:19Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_59468"
    }
  ],
  active_preset_set_id: "preset_set_2423"
}
