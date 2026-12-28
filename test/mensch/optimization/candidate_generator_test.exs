defmodule Mensch.Optimization.CandidateGeneratorTest do
  use ExUnit.Case, async: true

  alias Mensch.Harmony.ChordSpec
  alias Mensch.Optimization.CandidateGenerator

  test "generates valid candidates preserving harmonic identity" do
    spec = chord(:c, :maj7)

    candidates = CandidateGenerator.generate(spec, max_candidates: 40)

    assert candidates != []

    Enum.each(candidates, fn candidate ->
      assert :ok == ChordSpec.validate(candidate.chord_spec)
      assert candidate.chord_spec.harmonic_identity == spec.harmonic_identity
      assert is_list(candidate.final_notes)
      assert candidate.final_notes != []
    end)
  end

  test "deduplicates candidates by resolved final notes" do
    spec = chord(:g, :dom9)

    candidates = CandidateGenerator.generate(spec, max_candidates: 200)
    final_note_sets = Enum.map(candidates, & &1.final_notes)

    assert length(final_note_sets) == length(Enum.uniq(final_note_sets))
  end

  test "is deterministic for identical input" do
    spec = chord(:d, :min11)

    left = CandidateGenerator.generate(spec, max_candidates: 30)
    right = CandidateGenerator.generate(spec, max_candidates: 30)

    assert Enum.map(left, &candidate_signature/1) == Enum.map(right, &candidate_signature/1)
  end

  test "respects max_candidates limit" do
    spec = chord(:f, :maj9)

    candidates = CandidateGenerator.generate(spec, max_candidates: 5)

    assert length(candidates) <= 5
  end

  defp chord(root, quality) do
    ChordSpec.new!(%{
      harmonic_identity: %{root: root, quality: quality},
      octave: 3,
      inversion: 0,
      voicing: %{type: :close, center_note: 60, inversion_resolution_mode: :per_step_centered}
    })
  end

  defp candidate_signature(candidate) do
    %{
      final_notes: candidate.final_notes,
      inversion: candidate.inversion,
      octave: candidate.octave,
      voicing_type: candidate.voicing_type,
      inversion_resolution_mode: candidate.inversion_resolution_mode,
      doubling: candidate.doubling,
      voice_count: candidate.voice_count
    }
  end
end
