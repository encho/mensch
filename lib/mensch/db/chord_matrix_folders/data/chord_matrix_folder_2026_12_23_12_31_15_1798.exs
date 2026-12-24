%{
  id: "chord_matrix_folder_2026_12_23_12_31_15_1798",
  name: "Laura",
  version: 1,
  description: "C major Diatonic Chords",
  manual_acceptances: %{
    "chord_matrix_2026_12_23_12_41_57_1820" => %{
      "0:0" => %{
        source: %{scope: :pad, column: 0, row: 0},
        accepted_at: "2026-12-23T12:46:41Z",
        leader_essence: {:c, :maj, nil}
      },
      "0:1" => %{
        source: %{scope: :pad, column: 1, row: 0},
        accepted_at: "2026-12-23T12:46:44Z",
        leader_essence: {:d, :min, nil}
      },
      "0:2" => %{
        source: %{scope: :pad, column: 2, row: 0},
        accepted_at: "2026-12-23T12:46:46Z",
        leader_essence: {:e, :min, nil}
      },
      "0:3" => %{
        source: %{scope: :pad, column: 3, row: 0},
        accepted_at: "2026-12-23T12:46:50Z",
        leader_essence: {:f, :maj, nil}
      },
      "0:4" => %{
        source: %{scope: :pad, column: 4, row: 0},
        accepted_at: "2026-12-23T12:46:52Z",
        leader_essence: {:g, :maj, nil}
      },
      "0:5" => %{
        source: %{scope: :pad, column: 5, row: 0},
        accepted_at: "2026-12-23T12:46:55Z",
        leader_essence: {:a, :min, nil}
      },
      "0:6" => %{
        source: %{scope: :pad, column: 6, row: 0},
        accepted_at: "2026-12-23T12:46:58Z",
        leader_essence: {:b, :dim, nil}
      },
      "1:0" => %{
        source: %{scope: :pad, column: 0, row: 1},
        accepted_at: "2026-12-23T12:47:01Z",
        leader_essence: {:c, :maj, nil}
      },
      "1:1" => %{
        source: %{scope: :pad, column: 1, row: 1},
        accepted_at: "2026-12-23T12:47:03Z",
        leader_essence: {:d, :min, nil}
      },
      "1:2" => %{
        source: %{scope: :pad, column: 2, row: 1},
        accepted_at: "2026-12-23T12:47:06Z",
        leader_essence: {:e, :min, nil}
      },
      "1:3" => %{
        source: %{scope: :pad, column: 3, row: 1},
        accepted_at: "2026-12-23T12:47:09Z",
        leader_essence: {:f, :maj, nil}
      },
      "1:4" => %{
        source: %{scope: :pad, column: 4, row: 1},
        accepted_at: "2026-12-23T12:47:12Z",
        leader_essence: {:g, :maj, nil}
      },
      "1:5" => %{
        source: %{scope: :pad, column: 5, row: 1},
        accepted_at: "2026-12-23T12:47:14Z",
        leader_essence: {:a, :min, nil}
      },
      "1:6" => %{
        source: %{scope: :pad, column: 6, row: 1},
        accepted_at: "2026-12-23T12:47:17Z",
        leader_essence: {:b, :dim, nil}
      }
    }
  },
  matrix_ids: ["chord_matrix_2026_12_23_12_31_38_1799", "chord_matrix_2026_12_23_12_41_57_1820"],
  group_play_mode: true,
  preset_default_pad_sound_mbeats: 4000,
  preset_default_pad_total_duration_mbeats: 8000,
  validity: %{
    status: :accepted,
    invalid_matrix_ids: [],
    accepted_matrix_ids: ["chord_matrix_2026_12_23_12_41_57_1820"],
    checked_at: "2026-12-23T12:49:00Z"
  },
  presets: [
    %{
      id: "preset_default",
      machine: %{
        blueprint_id: "progression__alternating_wander__dv1",
        additional_params: %{
          "direction_mode" => "up",
          "number_of_inversions" => "6",
          "pressure_attack_mbeats" => "50.0"
        }
      },
      name: "Arpeggio UP",
      color: nil,
      pad_sound_mbeats: 4000,
      pad_total_duration_mbeats: 4000
    },
    %{
      id: "steady_strum_1811",
      machine: %{
        blueprint_id: "progression__steady_strum__strum1",
        additional_params: %{
          "pressure_attack_mbeats" => "50.0",
          "pressure_curve" => "sine",
          "velocity" => "100"
        }
      },
      name: "Steady Strum",
      color: nil,
      pad_sound_mbeats: 8000,
      pad_total_duration_mbeats: 16000
    }
  ],
  leader_matrix_id: "chord_matrix_2026_12_23_12_31_38_1799",
  active_preset_id: "preset_default",
  inserted_at: "2026-12-23T12:31:15Z",
  updated_at: "2026-12-23T12:51:56Z"
}
