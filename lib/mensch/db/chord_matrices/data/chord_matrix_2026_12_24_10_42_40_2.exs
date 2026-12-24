%{
  id: "chord_matrix_2026_12_24_10_42_40_2",
  name: "Chord Matrix chord_matrix_2026_12_24_10_42_40_2",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 2,
    number_columns: 2,
    bpm: 120,
    frame_mbeats: 50,
    pad_total_duration_mbeats: 4000,
    pad_sound_mbeats: 4000,
    time_signature: {4, 4},
    machine: %{
      additional_params: %{
        "direction_mode" => "alternate",
        "number_of_inversions" => 8,
        "pressure_attack_mbeats" => 50.0
      },
      blueprint_id: "progression__alternating_wander__dv1"
    },
    presets: [
      %{
        id: "preset_default_20",
        machine: %{
          additional_params: %{
            "direction_mode" => "alternate",
            "number_of_inversions" => 8,
            "pressure_attack_mbeats" => 50.0
          },
          blueprint_id: "progression__alternating_wander__dv1"
        },
        name: "Default",
        pad_sound_mbeats: 4000
      }
    ],
    active_preset_id: "preset_default_20",
    assignments: %{}
  },
  updated_at: "2026-12-24T12:58:41Z",
  inserted_at: "2026-12-24T10:42:40Z"
}
