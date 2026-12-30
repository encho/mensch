%{
  id: "chord_matrix_2026_12_30_12_16_53_1036",
  name: "Matrix 2026-12-30 12:16:53",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 1,
    number_columns: 8,
    pad_silence_mbeats: 0,
    pad_sound_mbeats: 4000,
    machine: %{
      blueprint_id: "dynamic_voicing__alternating_wander",
      additional_params: %{
        "direction_mode" => "alternate",
        "number_of_inversions" => 8,
        "pressure_attack_mbeats" => 50.0
      }
    },
    presets: [
      %{
        id: "preset_default_43446_199_1037",
        machine: %{
          blueprint_id: "dynamic_voicing__alternating_wander",
          additional_params: %{
            "direction_mode" => "alternate",
            "number_of_inversions" => 8,
            "pressure_attack_mbeats" => 50.0
          }
        },
        name: "Default",
        pad_sound_mbeats: 4000,
        pad_silence_mbeats: 0
      }
    ],
    active_preset_id: "preset_default_43446_199_1037",
    cluster_transitions: [],
    inner_cluster_transitions: [],
    assignments: %{}
  },
  inserted_at: "2026-12-30T12:16:53Z",
  updated_at: "2026-12-30T12:17:00Z"
}
