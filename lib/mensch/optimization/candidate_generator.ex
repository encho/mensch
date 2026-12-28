defmodule Mensch.Optimization.CandidateGenerator do
  @moduledoc """
  Deterministic candidate voicing generator for a single `ChordSpec`.

  This module varies only voicing-related parameters while preserving harmonic identity.
  It is intentionally pure and side-effect free so it can be reused by future optimizers.
  """

  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.ChordSpec.Voicing
  alias Mensch.Harmony.Resolver

  @default_max_candidates 80
  @default_inversion_delta 2
  @default_octave_delta 1

  @default_voicing_types [:close, :open]
  @default_inversion_resolution_modes [:anchor_then_wander, :per_step_centered]
  @default_doubling_modes [:auto, :bass, :fifth, :guide_tones, :root, :third, :top]

  @type candidate :: %{
          chord_spec: ChordSpec.t(),
          final_notes: [integer()],
          symbol: String.t(),
          inversion: integer(),
          octave: integer(),
          voicing_type: :close | :open,
          inversion_resolution_mode: :anchor_then_wander | :per_step_centered,
          voice_count: integer() | nil,
          doubling: :auto | :bass | :fifth | :guide_tones | :root | :third | :top
        }

  @spec generate(ChordSpec.t(), keyword()) :: [candidate()]
  def generate(%ChordSpec{} = base_spec, opts \\ []) do
    case ChordSpec.validate(base_spec) do
      :ok ->
        base_notes = Resolver.resolve(base_spec)

        base_spec
        |> candidate_domains(opts)
        |> build_candidates(base_spec, base_notes)
        |> maybe_include_original(base_spec, base_notes)
        |> dedup_by_final_notes()
        |> Enum.sort_by(&candidate_sort_key(base_spec, base_notes, &1))
        |> Enum.take(max_candidates(opts))

      {:error, _reason} ->
        []
    end
  rescue
    _error -> []
  end

  defp candidate_domains(%ChordSpec{} = base_spec, opts) do
    %{
      inversions:
        integer_domain(
          Keyword.get(opts, :inversion_values),
          base_spec.inversion,
          @default_inversion_delta
        ),
      octaves:
        integer_domain(Keyword.get(opts, :octave_values), base_spec.octave, @default_octave_delta),
      voicing_types:
        atom_domain(
          Keyword.get(opts, :voicing_types),
          @default_voicing_types,
          fn value -> value in [:close, :open] end
        ),
      inversion_resolution_modes:
        atom_domain(
          Keyword.get(opts, :inversion_resolution_modes),
          @default_inversion_resolution_modes,
          fn value -> value in [:anchor_then_wander, :per_step_centered] end
        ),
      doubling_modes:
        atom_domain(
          Keyword.get(opts, :doubling_modes),
          @default_doubling_modes,
          fn value ->
            value in [:auto, :bass, :fifth, :guide_tones, :root, :third, :top]
          end
        ),
      voice_counts: voice_count_domain(base_spec, opts)
    }
  end

  defp build_candidates(domains, %ChordSpec{} = base_spec, base_notes) do
    for inversion <- domains.inversions,
        octave <- domains.octaves,
        voicing_type <- domains.voicing_types,
        inversion_resolution_mode <- domains.inversion_resolution_modes,
        doubling <- domains.doubling_modes,
        voice_count <- domains.voice_counts,
        candidate <-
          [
            candidate_for(
              base_spec,
              base_notes,
              inversion,
              octave,
              voicing_type,
              inversion_resolution_mode,
              doubling,
              voice_count
            )
          ],
        not is_nil(candidate) do
      candidate
    end
  end

  defp candidate_for(
         %ChordSpec{voicing: %Voicing{} = base_voicing} = base_spec,
         base_notes,
         inversion,
         octave,
         voicing_type,
         inversion_resolution_mode,
         doubling,
         voice_count
       ) do
    candidate_spec = %{
      base_spec
      | inversion: inversion,
        octave: octave,
        voicing: %Voicing{
          base_voicing
          | type: voicing_type,
            inversion_resolution_mode: inversion_resolution_mode,
            doubling: doubling,
            voice_count: voice_count
        }
    }

    case ChordSpec.validate(candidate_spec) do
      :ok ->
        final_notes = Resolver.resolve(candidate_spec)

        %{
          chord_spec: candidate_spec,
          final_notes: final_notes,
          symbol: ChordSpec.symbol_label(candidate_spec),
          inversion: inversion,
          octave: octave,
          voicing_type: voicing_type,
          inversion_resolution_mode: inversion_resolution_mode,
          voice_count: voice_count,
          doubling: doubling,
          movement: movement_cost(base_notes, final_notes)
        }

      {:error, _reason} ->
        nil
    end
  rescue
    _error -> nil
  end

  defp maybe_include_original(candidates, %ChordSpec{} = base_spec, base_notes) do
    original =
      candidate_for(
        base_spec,
        base_notes,
        base_spec.inversion,
        base_spec.octave,
        base_spec.voicing.type,
        base_spec.voicing.inversion_resolution_mode,
        base_spec.voicing.doubling,
        base_spec.voicing.voice_count
      )

    if is_nil(original), do: candidates, else: [original | candidates]
  end

  defp dedup_by_final_notes(candidates) when is_list(candidates) do
    candidates
    |> Enum.reduce(%{}, fn candidate, acc ->
      key = candidate.final_notes

      case Map.get(acc, key) do
        nil ->
          Map.put(acc, key, candidate)

        existing ->
          if compare_candidate_specificity(candidate, existing) == :lt do
            Map.put(acc, key, candidate)
          else
            acc
          end
      end
    end)
    |> Map.values()
  end

  defp compare_candidate_specificity(left, right) do
    left_key =
      {
        left.movement,
        left.inversion,
        left.octave,
        left.voicing_type,
        left.inversion_resolution_mode,
        left.doubling,
        left.voice_count || -1
      }

    right_key =
      {
        right.movement,
        right.inversion,
        right.octave,
        right.voicing_type,
        right.inversion_resolution_mode,
        right.doubling,
        right.voice_count || -1
      }

    if left_key <= right_key, do: :lt, else: :gt
  end

  defp candidate_sort_key(%ChordSpec{} = base_spec, base_notes, candidate) do
    {
      movement_cost(base_notes, candidate.final_notes),
      abs(candidate.inversion - base_spec.inversion),
      abs(candidate.octave - base_spec.octave),
      candidate.voicing_type,
      candidate.inversion_resolution_mode,
      candidate.doubling,
      candidate.voice_count || -1,
      candidate.final_notes
    }
  end

  defp movement_cost(left_notes, right_notes) do
    max_len = max(length(left_notes), length(right_notes))

    left_padded = left_notes ++ List.duplicate(0, max_len - length(left_notes))
    right_padded = right_notes ++ List.duplicate(0, max_len - length(right_notes))

    Enum.zip(left_padded, right_padded)
    |> Enum.reduce(0, fn {left, right}, acc -> acc + abs(left - right) end)
  end

  defp voice_count_domain(%ChordSpec{} = base_spec, opts) do
    min_voice_count = ChordSpec.min_voice_count_for_quality(base_spec.harmonic_identity.quality)

    source_values =
      case Keyword.get(opts, :voice_counts) do
        values when is_list(values) ->
          values

        _ ->
          [
            nil,
            base_spec.voicing.voice_count,
            min_voice_count,
            min_voice_count + 1,
            min_voice_count + 2
          ]
      end

    source_values
    |> Enum.map(fn
      nil -> nil
      count when is_integer(count) -> count
      _ -> nil
    end)
    |> Enum.uniq()
    |> Enum.filter(fn
      nil -> true
      count -> count >= min_voice_count and count <= 12
    end)
    |> Enum.sort_by(fn
      nil -> -1
      count -> count
    end)
    |> case do
      [] -> [nil]
      values -> values
    end
  end

  defp integer_domain(values, base_value, delta) do
    domain =
      case values do
        provided when is_list(provided) -> provided
        _ -> Enum.to_list((base_value - delta)..(base_value + delta))
      end

    domain
    |> Enum.filter(&is_integer/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp atom_domain(values, defaults, validator) when is_function(validator, 1) do
    domain = if is_list(values), do: values, else: defaults

    domain
    |> Enum.filter(&(is_atom(&1) and validator.(&1)))
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp max_candidates(opts) do
    case Keyword.get(opts, :max_candidates, @default_max_candidates) do
      value when is_integer(value) and value > 0 -> value
      _ -> @default_max_candidates
    end
  end
end
