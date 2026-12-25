%{
  id: "chord_matrix_folder_2026_12_25_13_36_02_1955",
  name: "Encho",
  version: 1,
  description: "",
  sets: [
    %{
      id: "set_1956",
      name: "Set 1",
      description: "",
      matrix_ids: ["chord_matrix_2026_12_25_13_36_06_1960"],
      leader_matrix_id: "chord_matrix_2026_12_25_13_36_06_1960",
      inserted_at: "2026-12-25T13:36:02Z",
      updated_at: "2026-12-25T13:36:26Z",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-25T13:36:26Z",
        invalid_matrix_ids: []
      }
    }
  ],
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  inserted_at: "2026-12-25T13:36:02Z",
  updated_at: "2026-12-25T13:40:03Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  active_set_id: "set_1956",
  preset_sets: [
    %{
      id: "preset_set_1958",
      name: "Set 1",
      description: "",
      presets: [
        %{
          id: "preset_default_1957",
          machine: %{
            blueprint_id: "dynamic_voicing__dynamic_voicing",
            additional_params: %{
              "cycle_count" => "1",
              "direction_mode" => "cycle_down",
              "number_of_inversions" => "4",
              "pressure_attack_mbeats" => "0",
              "pressure_curve" => "sine",
              "pressure_curve_anchor" => "sample",
              "pressure_curve_cycles_per_bar" => "10.0",
              "pressure_curve_max" => "0.0",
              "pressure_curve_min" => "0.0",
              "pressure_curve_shift_mbeats" => "0.0",
              "pressure_decay_mbeats" => "280.0",
              "pressure_mode" => "add",
              "pressure_release_mbeats" => "120.0",
              "pressure_sustain_level" => "0.68"
            }
          },
          name: "Default",
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default_1957",
      inserted_at: "2026-12-25T13:36:02Z",
      updated_at: "2026-12-25T13:37:33Z",
      validity: %{status: :valid, checked_at: "2026-12-25T13:37:33Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_1957"
    }
  ],
  active_preset_set_id: "preset_set_1958"
}
