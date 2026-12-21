%{
  id: "chord_matrix_folder_2026_12_06_16_01_53_401",
  name: "Cush Chords v01",
  version: 1,
  description: "",
  matrix_ids: ["chord_matrix_2026_12_06_16_01_56_402"],
  validity: %{
    status: :valid,
    invalid_matrix_ids: [],
    checked_at: "2026-12-06T16:10:46Z",
    accepted_matrix_ids: []
  },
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
  leader_matrix_id: "chord_matrix_2026_12_06_16_01_56_402",
  active_preset_id: "preset_default",
  inserted_at: "2026-12-06T16:01:53Z",
  updated_at: "2026-12-06T16:10:46Z",
  manual_acceptances: %{},
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  group_play_mode: true
}
