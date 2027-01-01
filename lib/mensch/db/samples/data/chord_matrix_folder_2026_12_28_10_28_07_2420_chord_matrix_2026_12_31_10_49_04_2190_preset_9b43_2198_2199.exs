%{
  id:
    "chord_matrix_folder_2026_12_28_10_28_07_2420_chord_matrix_2026_12_31_10_49_04_2190_preset_9b43_2198_2199",
  version: 1,
  sample: %Mensch.SampleDefinition{
    id:
      "chord_matrix_folder_2026_12_28_10_28_07_2420_chord_matrix_2026_12_31_10_49_04_2190_preset_9b43_2198_2199",
    folder: "Generated",
    name: "French House - perform",
    chord_matrix_group_id: "chord_matrix_folder_2026_12_28_10_28_07_2420",
    chord_matrix_id: "chord_matrix_2026_12_31_10_49_04_2190",
    chord_matrix_preset_id: "preset_9b43_2198_2199",
    created_at: ~U[2026-12-31 10:56:00Z],
    sample_context: %Mensch.SampleContext{bpm: 120, time_signature: {4, 4}, frame_mbeats: 40},
    sample_entries: [
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a_sharp,
            quality: :maj,
            foreign_bass: nil
          },
          octave: 0,
          inversion: -2,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: 4,
            doubling: :bass,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 0, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :a_sharp,
            quality: :add9,
            foreign_bass: nil
          },
          octave: 1,
          inversion: -2,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 1, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :dom7,
            foreign_bass: nil
          },
          octave: 2,
          inversion: -2,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :open,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 2, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :f,
            quality: :sus4,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: 4,
            doubling: :bass,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 3,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 3, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min7,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 1,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 4, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :c,
            quality: :min9,
            foreign_bass: nil
          },
          octave: 2,
          inversion: 1,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :anchor_then_wander
          },
          min_voice_count: 5,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 5, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d_sharp,
            quality: :maj7,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 4,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 6, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      },
      %Mensch.SampleEntry{
        chord_spec: %Mensch.Harmony.ChordSpec{
          harmonic_identity: %Mensch.Harmony.ChordSpec.HarmonicIdentity{
            root: :d_sharp,
            quality: :six_nine,
            foreign_bass: nil
          },
          octave: 3,
          inversion: 0,
          voicing: %Mensch.Harmony.ChordSpec.Voicing{
            type: :close,
            center_note: 58,
            range_min: nil,
            range_max: nil,
            voice_count: nil,
            doubling: :auto,
            inversion_resolution_mode: :per_step_centered
          },
          min_voice_count: 5,
          foreign_bass: nil
        },
        timeline_context: %Mensch.TimelineContext{
          start_beat: %Mensch.BeatPosition{bar: 7, beat: 0, mbeat: 0},
          duration_mbeats: 4000
        },
        machine: %Mensch.Machines.ArpSeq{
          sequencer: %{
            length: 16,
            defaults: %{note: 1, microtiming: 0},
            trigs: %{
              1 => %{},
              2 => %{note: 2},
              3 => %{note: 3},
              4 => %{note: 4},
              5 => %{note: 5},
              6 => %{note: 6},
              7 => %{note: 7},
              8 => %{note: 8},
              9 => %{note: 9},
              10 => %{note: 10},
              11 => %{note: 11},
              12 => %{note: 12},
              13 => %{note: 13},
              14 => %{note: 14},
              15 => %{note: 15},
              16 => %{note: 16}
            },
            selection_mode: :voicing,
            note_length_mbeats: 500,
            modulation: %{
              rise_shift_mbeats: 0.0,
              profile: "pressure_drop_slide_bloom",
              pressure_release_mbeats: 220.0,
              slide_peak_value: 120.0,
              bend_min: -0.15,
              bend_curve: "sine",
              pressure_curve: "sine",
              pressure_cycles_per_bar: 4.0,
              pressure_attack_mbeats: 140.0,
              pressure_end_value: 0.0,
              pressure_shift_mbeats: 0.0,
              base_slide: 20,
              pressure_min: 30.0,
              rise_start_value: 0.0,
              bend_max: 0.15,
              pressure_interpolation: "ease_out",
              pressure_decay_mbeats: 180.0,
              slide_curve: "saw_up",
              rise_target: "pressure",
              slide_saw_duration_mbeats: 500.0,
              pressure_mode: "add",
              base_pressure: 100,
              rise_span_mbeats: 4000.0,
              bend_shift_mbeats: 0.0,
              slide_cycle_length_mbeats: 1000.0,
              pressure_max: 110.0,
              pressure_start_value: 0.0,
              slide_sleep_duration_mbeats: 500.0,
              pressure_peak_value: 127.0,
              bend_mode: "add",
              rise_end_value: 110.0,
              base_bend: 0.0,
              bend_cycles_per_bar: 6.0,
              pressure_sustain_level: 0.55,
              stack_intensity: 1.0,
              rise_interpolation: "ease_in_out",
              slide_baseline_value: 0.0
            }
          }
        }
      }
    ],
    total_length_bars: nil,
    total_length_mbeats: 32000,
    blueprint_meta: %{
      source: "chord_matrix",
      pad_sound_mbeats: 4000,
      chord_matrix_id: "chord_matrix_2026_12_31_10_49_04_2190",
      chord_matrix_preset_id: "preset_9b43_2198_2199",
      chord_matrix_group_id: "chord_matrix_folder_2026_12_28_10_28_07_2420",
      slice_silence_mbeats: 0,
      slice_mbeats: 4000,
      total_slices: 8,
      traversal: "row_major",
      chord_matrix_name: "French House",
      chord_matrix_preset_name: "perform",
      chord_matrix_set_name: "Set 2",
      chord_matrix_preset_set_name: "Set 1"
    }
  },
  inserted_at: "2026-12-31T10:56:00Z",
  updated_at: "2026-12-31T10:56:00Z"
}
