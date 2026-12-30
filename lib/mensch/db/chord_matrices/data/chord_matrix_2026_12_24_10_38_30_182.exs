%{
  id: "chord_matrix_2026_12_24_10_38_30_182",
  name: "Matrix 2026-12-24 10:38:30",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 2,
    number_columns: 8,
    pad_silence_mbeats: 0,
    pad_sound_mbeats: 4000,
    machine: %{
      additional_params: %{
        "direction_mode" => "alternate",
        "number_of_inversions" => 8,
        "pressure_attack_mbeats" => 50.0
      },
      blueprint_id: "dynamic_voicing__alternating_wander"
    },
    presets: [
      %{
        id: "preset_default_19",
        machine: %{
          additional_params: %{
            "direction_mode" => "alternate",
            "number_of_inversions" => 8,
            "pressure_attack_mbeats" => 50.0
          },
          blueprint_id: "dynamic_voicing__alternating_wander"
        },
        name: "Default",
        pad_sound_mbeats: 4000
      }
    ],
    active_preset_id: "preset_default_19",
    cluster_transitions: [],
    inner_cluster_transitions: [],
    assignments: %{}
  },
  inserted_at: "2026-12-24T10:38:30Z",
  updated_at: "2026-12-24T12:58:41Z"
}
