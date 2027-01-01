defmodule Mensch.ArpSeqTest do
  use ExUnit.Case, async: true

  alias Mensch.BeatPosition
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.Resolver
  alias Mensch.Machine
  alias Mensch.Machines.ArpSeq
  alias Mensch.SampleContext
  alias Mensch.TimelineContext

  test "note_length_mbeats controls note duration" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    machine =
      ArpSeq.new(%{
        length: 16,
        selection_mode: :voicing,
        note_length_mbeats: 200,
        defaults: %{note: 1, microtiming: 0},
        trigs: %{1 => %{}}
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    frame_at_start = Enum.find(rendered.frames, &(&1.at_mbeat == 0))
    frame_at_off = Enum.find(rendered.frames, &(&1.at_mbeat == 200))

    assert frame_at_start
    assert frame_at_off

    assert Enum.any?(frame_at_start.notes, & &1.note_on)
    assert Enum.any?(frame_at_off.notes, & &1.note_off)
  end

  test "note_length_mbeats is capped by chord end" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    machine =
      ArpSeq.new(%{
        length: 16,
        selection_mode: :voicing,
        note_length_mbeats: 1500,
        defaults: %{note: 1, microtiming: 0},
        trigs: %{13 => %{}}
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    frame_at_start = Enum.find(rendered.frames, &(&1.at_mbeat == 3000))
    frame_at_off = Enum.find(rendered.frames, &(&1.at_mbeat == 4000))

    assert frame_at_start
    assert frame_at_off

    assert Enum.any?(frame_at_start.notes, & &1.note_on)
    assert Enum.any?(frame_at_off.notes, & &1.note_off)
  end

  test "sequencer length lower than 16 still spreads steps across chord" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    machine =
      ArpSeq.new(%{
        length: 8,
        selection_mode: :voicing,
        note_length_mbeats: 200,
        defaults: %{note: 1, microtiming: 0},
        trigs: %{1 => %{}, 8 => %{}}
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    frame_at_start = Enum.find(rendered.frames, &(&1.at_mbeat == 0))
    frame_at_last_step = Enum.find(rendered.frames, &(&1.at_mbeat == 3500))

    assert frame_at_start
    assert frame_at_last_step
    assert Enum.any?(frame_at_start.notes, & &1.note_on)
    assert Enum.any?(frame_at_last_step.notes, & &1.note_on)
  end

  test "sequencer length higher than 16 still spreads steps across chord" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    machine =
      ArpSeq.new(%{
        length: 20,
        selection_mode: :voicing,
        note_length_mbeats: 200,
        defaults: %{note: 1, microtiming: 0},
        trigs: %{1 => %{}, 20 => %{}}
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    frame_at_start = Enum.find(rendered.frames, &(&1.at_mbeat == 0))
    frame_at_last_step = Enum.find(rendered.frames, &(&1.at_mbeat == 3800))

    assert frame_at_start
    assert frame_at_last_step
    assert Enum.any?(frame_at_start.notes, & &1.note_on)
    assert Enum.any?(frame_at_last_step.notes, & &1.note_on)
  end

  test "note index wraps across chord tones" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    chord_notes =
      chord_spec
      |> Resolver.resolve()
      |> Enum.filter(&is_integer/1)
      |> Enum.sort()

    machine =
      ArpSeq.new(%{
        length: 16,
        selection_mode: :voicing,
        note_length_mbeats: 200,
        defaults: %{note: 6, microtiming: 0},
        trigs: %{1 => %{}}
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    first_note_on =
      rendered.frames
      |> Enum.find(fn frame -> Enum.any?(frame.notes, & &1.note_on) end)
      |> Map.fetch!(:notes)
      |> Enum.find(& &1.note_on)

    assert first_note_on.midi_note == Enum.at(chord_notes, 1)
  end

  test "non-frame-aligned note_length_mbeats still emits note_off" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    machine =
      ArpSeq.new(%{
        length: 16,
        selection_mode: :voicing,
        note_length_mbeats: 225,
        defaults: %{note: 1, microtiming: 0},
        trigs: %{1 => %{}}
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    assert Enum.any?(rendered.frames, fn frame -> Enum.any?(frame.notes, & &1.note_on) end)
    assert Enum.any?(rendered.frames, fn frame -> Enum.any?(frame.notes, & &1.note_off) end)
  end

  test "pulse pressure profile modulates pressure across frames" do
    sample_context = SampleContext.new!(%{bpm: 120, time_signature: {4, 4}, frame_mbeats: 50})

    timeline_context = %TimelineContext{
      start_beat: %BeatPosition{bar: 0, beat: 0, mbeat: 0},
      duration_mbeats: 4000
    }

    chord_spec =
      ChordSpec.new!(%{
        harmonic_identity: %{root: :c, quality: :maj7},
        octave: 4,
        inversion: 0
      })

    machine =
      ArpSeq.new(%{
        length: 16,
        selection_mode: :voicing,
        note_length_mbeats: 2000,
        defaults: %{note: 1, microtiming: 0},
        trigs: %{1 => %{}},
        modulation: %{
          profile: "pulse_pressure",
          pressure_curve: "triangle",
          pressure_min: 5.0,
          pressure_max: 120.0,
          pressure_cycles_per_bar: 1.0,
          pressure_shift_mbeats: 0.0,
          pressure_mode: "add"
        }
      })

    rendered =
      Machine.build_frame_sequence(machine, chord_spec, sample_context, timeline_context, [])

    pressure_at_start =
      rendered.frames
      |> Enum.find(&(&1.at_mbeat == 0))
      |> Map.fetch!(:notes)
      |> Enum.find(&(&1.note_on == true))
      |> Map.fetch!(:pressure)

    pressure_at_mid =
      rendered.frames
      |> Enum.find(&(&1.at_mbeat == 1000))
      |> Map.fetch!(:notes)
      |> List.first()
      |> Map.fetch!(:pressure)

    assert pressure_at_start != pressure_at_mid
  end
end
