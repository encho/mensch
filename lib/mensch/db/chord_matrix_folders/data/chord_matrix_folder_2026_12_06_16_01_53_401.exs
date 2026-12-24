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
      leader_matrix_id: "chord_matrix_2026_12_06_16_01_56_402",
      manual_acceptances: %{},
      matrix_ids: ["chord_matrix_2026_12_06_16_01_56_402"],
      updated_at: "2026-12-06T16:10:46Z",
      inserted_at: "2026-12-06T16:01:53Z",
      validity: %{
        status: :valid,
        accepted_matrix_ids: [],
        checked_at: "2026-12-06T16:10:46Z",
        invalid_matrix_ids: []
      }
    }
  ],
  updated_at: "2026-12-24T12:58:41Z",
  preset_sets: [
    %{
      id: "preset_set_259268",
      name: "Set 1",
      description: "",
      updated_at: "2026-12-24T12:58:41Z",
      presets: [
        %{
          id: "preset_default_23",
          machine: %{
            additional_params: %{
              "direction_mode" => "alternate",
              "number_of_inversions" => 8,
              "pressure_attack_mbeats" => 50.0
            },
            blueprint_id: "progression__alternating_wander__dv1"
          },
          name: "Default",
          color: nil,
          pad_total_duration_mbeats: 4000,
          pad_sound_mbeats: 4000
        }
      ],
      active_preset_id: "preset_default_23",
      inserted_at: "2026-12-24T11:27:19Z",
      validity: %{status: :valid, checked_at: "2026-12-24T12:58:41Z", invalid_preset_ids: []},
      leader_preset_id: "preset_default_23"
    }
  ],
  active_preset_set_id: "preset_set_259268",
  active_set_id: "set_default",
  group_play_mode: true,
  inserted_at: "2026-12-06T16:01:53Z",
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 4000,
  validity: %{status: :unknown, accepted_matrix_ids: [], checked_at: nil, invalid_matrix_ids: []}
}
