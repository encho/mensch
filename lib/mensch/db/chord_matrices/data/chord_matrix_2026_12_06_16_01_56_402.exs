%{
  id: "chord_matrix_2026_12_06_16_01_56_402",
  name: "Chord Matrix chord_matrix_2026_12_06_16_01_56_402",
  version: 9,
  chord_matrix: %Mensch.Harmony.ChordMatrix{
    number_rows: 2,
    number_columns: 8,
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
        id: "preset_default",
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
    active_preset_id: "preset_default",
    assignments: %{}
  },
  updated_at: "2026-12-06T16:01:56Z",
  inserted_at: "2026-12-06T16:01:56Z"
}
