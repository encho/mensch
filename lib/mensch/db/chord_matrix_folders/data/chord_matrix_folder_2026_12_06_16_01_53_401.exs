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
      inserted_at: "2026-12-06T16:01:53Z",
      updated_at: "2026-12-06T16:10:46Z",
      manual_acceptances: %{},
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-06T16:10:46Z",
        invalid_matrix_ids: []
      }
    }
  ],
  inserted_at: "2026-12-06T16:01:53Z",
  updated_at: "2026-12-06T16:10:46Z",
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []},
  preset_sets: [
    %{
      id: "preset_set_259268",
      name: "Set 1",
      description: "",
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
          color: nil,
          pad_sound_mbeats: 4000,
          pad_total_duration_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default",
      inserted_at: "2026-12-24T11:27:19Z",
      updated_at: "2026-12-24T11:27:19Z",
      validity: %{status: :valid, checked_at: "2026-12-24T11:27:19Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default"
    }
  ],
  active_preset_set_id: "preset_set_259268",
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  active_set_id: "set_default"
}
