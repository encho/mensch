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
      inserted_at: "2026-12-25T13:36:02Z",
      updated_at: "2026-12-25T20:40:01Z",
      leader_matrix_id: "chord_matrix_2026_12_25_13_36_06_1960",
      manual_acceptances: %{},
      matrix_ids: ["chord_matrix_2026_12_25_13_36_06_1960"],
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-25T20:40:01Z",
        invalid_matrix_ids: []
      }
    }
  ],
  inserted_at: "2026-12-25T13:36:02Z",
  updated_at: "2026-12-30T10:33:25Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  group_play_mode: true,
  preset_sets: [
    %{
      id: "preset_set_1958",
      name: "Set 1",
      description: "",
      bpm: 120,
      presets: [
        %{
          id: "preset_default_1957",
          machine: %{
            additional_params: %{
              "cycle_count" => "1",
              "direction_mode" => "cycle_down",
              "number_of_inversions" => "7",
              "pressure_attack_mbeats" => "0",
              "pressure_curve" => "sine",
              "pressure_curve_anchor" => "sample",
              "pressure_curve_cycles_per_bar" => "10.0",
              "pressure_curve_max" => "0.0",
              "pressure_curve_min" => "0.0",
              "pressure_curve_shift_mbeats" => "0.0",
              "pressure_decay_mbeats" => "280.0",
              "pressure_mode" => "add",
              "pressure_release_mbeats" => "0",
              "pressure_sustain_level" => "0.68"
            },
            blueprint_id: "dynamic_voicing__dynamic_voicing"
          },
          name: "CycleDown",
          color: nil,
          pad_silence_mbeats: 8000,
          pad_sound_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default_1957",
      inserted_at: "2026-12-25T13:36:02Z",
      updated_at: "2026-12-26T21:01:02Z",
      validity: %{status: :valid, checked_at: "2026-12-26T21:01:02Z", invalid_preset_ids: []},
      time_signature: {4, 4},
      frame_mbeats: 50,
      leader_preset_id: "preset_default_1957"
    }
  ],
  active_preset_set_id: "preset_set_1958",
  active_set_id: "set_1956"
}
