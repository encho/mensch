%{
  id: "chord_matrix_folder_2026_12_06_16_01_53_401",
  name: "Cush Chords v01",
  version: 1,
  description: "",
  sets: [
    %{
      id: "set_default",
      name: "Set 1",
      description: "",
      matrix_ids: ["chord_matrix_2026_12_06_16_01_56_402"],
      leader_matrix_id: "chord_matrix_2026_12_06_16_01_56_402",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        checked_at: "2026-12-06T16:10:46Z",
        invalid_matrix_ids: [],
        accepted_matrix_ids: []
      },
      inserted_at: "2026-12-06T16:01:53Z",
      updated_at: "2026-12-06T16:10:46Z"
    }
  ],
  validity: %{
    status: :valid,
    checked_at: "2026-12-06T16:10:46Z",
    invalid_matrix_ids: [],
    accepted_matrix_ids: []
  },
  inserted_at: "2026-12-06T16:01:53Z",
  updated_at: "2026-12-06T16:10:46Z",
  active_set_id: "set_default",
  group_play_mode: true,
  presets: [
    %{
      id: "preset_default",
      machine: %{
        blueprint_id: "progression__alternating_wander__dv1",
        additional_params: %{
          "direction_mode" => "alternate",
          "number_of_inversions" => 8,
          "pressure_attack_mbeats" => 50.0
        }
      },
      name: "Default",
      pad_sound_mbeats: 4000,
      pad_total_duration_mbeats: 4000
    }
  ],
  active_preset_id: "preset_default",
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000
}
