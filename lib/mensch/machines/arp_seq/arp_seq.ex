defmodule Mensch.Machines.ArpSeq do
  @moduledoc """
  First ARP sequencer machine prototype used by `/arp-experiments`.

  This machine now follows the standard machine protocol/pipeline architecture.
  A compatibility wrapper (`build_performance/1`) is kept for the experiments
  page while internally rendering through `Mensch.Machine`.
  """

  alias Mensch.BeatPosition
  alias Mensch.Harmony.ChordSpec
  alias Mensch.Harmony.Resolver
  alias Mensch.Machine.NotePlanItem
  alias Mensch.Machine.Pipeline
  alias Mensch.Machine.RenderContextCommon
  alias Mensch.Machines.ArpSeq.NoteModulationStrategies.ArpSeqProfiledLanes
  alias Mensch.Performance
  alias Mensch.SampleContext
  alias Mensch.TimelineContext

  @machine_id :arp_seq
  @chord_instance_id 0
  @note_on_velocity 100
  @note_off_velocity 77
  @default_note_length_mbeats 250
  @default_frame_mbeats 125

  defmodule RenderContext do
    @moduledoc false

    alias Mensch.Machine.RenderContextCommon

    @enforce_keys [:sequencer, :common]
    defstruct [:sequencer, :common]

    @type t :: %__MODULE__{
            sequencer: map(),
            common: RenderContextCommon.t()
          }
  end

  @type t :: %__MODULE__{sequencer: map()}

  @behaviour Pipeline

  @enforce_keys [:sequencer]
  defstruct [:sequencer]

  @type inputs :: %{
          required(:chord_spec) => ChordSpec.t(),
          required(:sequencer) => map(),
          required(:bpm) => pos_integer(),
          required(:time_signature) => {pos_integer(), pos_integer()},
          required(:chord_duration_mbeats) => pos_integer(),
          optional(:frame_mbeats) => pos_integer()
        }

  @spec id() :: atom()
  def id, do: @machine_id

  @spec new(map()) :: t()
  def new(%{} = sequencer), do: %__MODULE__{sequencer: sequencer}

  @spec controls(t()) :: map()
  def controls(%__MODULE__{sequencer: sequencer}) do
    modulation_strategy = ArpSeqProfiledLanes.from_sequencer(sequencer)

    %{
      length: normalize_length(sequencer),
      selection_mode: Map.get(sequencer, :selection_mode, :voicing),
      defaults: Map.get(sequencer, :defaults, %{}),
      note_length_mbeats:
        normalize_note_length_mbeats(
          Map.get(sequencer, :note_length_mbeats),
          @default_note_length_mbeats
        ),
      modulation_profile: modulation_strategy.profile,
      modulation_params: modulation_strategy.params
    }
  end

  @spec build_performance(inputs()) :: {:ok, Performance.t(), map()} | {:error, term()}
  def build_performance(%{} = inputs) do
    with {:ok, chord_spec} <- fetch_chord_spec(inputs),
         {:ok, sequencer} <- fetch_sequencer(inputs),
         {:ok, bpm} <- fetch_positive_integer(inputs, :bpm),
         {:ok, time_signature} <- fetch_time_signature(inputs),
         {:ok, chord_duration_mbeats} <- fetch_positive_integer(inputs, :chord_duration_mbeats),
         {:ok, frame_mbeats} <- fetch_frame_mbeats(inputs),
         {:ok, sample_context} <-
           SampleContext.new(%{
             bpm: bpm,
             time_signature: time_signature,
             frame_mbeats: frame_mbeats
           }) do
      timeline_context =
        TimelineContext.new!(%{
          start_beat: BeatPosition.new(0, 0, 0),
          duration_mbeats: chord_duration_mbeats
        })

      machine = new(sequencer)

      performance =
        Mensch.PerformanceAssembler.generate(
          chord_spec,
          sample_context,
          timeline_context,
          machine
        )
        |> ensure_frame_ms(sample_context)

      chord_notes =
        chord_spec
        |> Resolver.resolve()
        |> Enum.filter(&is_integer/1)
        |> Enum.sort()

      skipped = skipped_steps(chord_notes, sequencer, chord_duration_mbeats, frame_mbeats)

      triggered_event_count =
        performance.frames
        |> Enum.flat_map(&Map.get(&1, :notes, []))
        |> length()

      diagnostics = %{
        chord_notes: chord_notes,
        triggered_event_count: triggered_event_count,
        skipped_steps: skipped
      }

      {:ok, performance, diagnostics}
    end
  end

  def build_performance(_inputs), do: {:error, :invalid_inputs}

  @impl Pipeline
  @spec build_render_context(t(), RenderContextCommon.common_fields()) :: RenderContext.t()
  def build_render_context(
        %__MODULE__{sequencer: sequencer},
        %RenderContextCommon{} = common
      ) do
    %RenderContext{sequencer: sequencer, common: common}
  end

  @impl Pipeline
  @spec build_note_plan(t(), ChordSpec.t(), RenderContext.t()) :: [NotePlanItem.t()]
  def build_note_plan(%__MODULE__{}, %ChordSpec{} = chord_spec, %RenderContext{} = render_context) do
    chord_notes =
      chord_spec
      |> Resolver.resolve()
      |> Enum.filter(&is_integer/1)
      |> Enum.sort()

    sequencer = render_context.sequencer
    common = render_context.common
    length = normalize_length(sequencer)
    defaults = Map.get(sequencer, :defaults, %{})
    trigs = Map.get(sequencer, :trigs, %{})
    step_duration_mbeats = max(div(common.chord_duration_mbeats, length), common.frame_mbeats)

    requested_note_length_mbeats =
      normalize_note_length_mbeats(Map.get(sequencer, :note_length_mbeats), step_duration_mbeats)

    trigs
    |> Enum.sort_by(fn {step, _overrides} -> step end)
    |> Enum.with_index()
    |> Enum.reduce([], fn {{step, overrides}, trig_index}, acc ->
      maybe_note_plan_item(
        step,
        overrides,
        trig_index,
        defaults,
        chord_notes,
        common,
        length,
        step_duration_mbeats,
        requested_note_length_mbeats
      )
      |> case do
        {:ok, note_plan_item} -> [note_plan_item | acc]
        :skip -> acc
      end
    end)
    |> Enum.reverse()
  end

  @impl Pipeline
  @spec assign_note_velocities(t(), [NotePlanItem.t()], RenderContext.t()) :: [NotePlanItem.t()]
  def assign_note_velocities(%__MODULE__{}, note_plan, %RenderContext{})
      when is_list(note_plan) do
    Enum.map(note_plan, fn %NotePlanItem{} = note ->
      %NotePlanItem{
        note
        | note_on_velocity: @note_on_velocity,
          note_off_velocity: @note_off_velocity
      }
    end)
  end

  @impl Pipeline
  @spec modulation_strategy(t(), RenderContext.t()) :: struct()
  def modulation_strategy(%__MODULE__{sequencer: sequencer}, %RenderContext{}) do
    ArpSeqProfiledLanes.from_sequencer(sequencer)
  end

  defp maybe_note_plan_item(
         step,
         overrides,
         trig_index,
         defaults,
         chord_notes,
         common,
         length,
         step_duration_mbeats,
         requested_note_length_mbeats
       ) do
    with true <- is_integer(step) and step >= 1 and step <= length,
         params <- Map.merge(defaults, overrides || %{}),
         note_index when is_integer(note_index) and note_index > 0 <- Map.get(params, :note, 1),
         chord_note_count when is_integer(chord_note_count) and chord_note_count > 0 <-
           Enum.count(chord_notes),
         wrapped_note_index <- normalize_wrapped_note_index(note_index, chord_note_count),
         midi_note when is_integer(midi_note) <- Enum.at(chord_notes, wrapped_note_index - 1) do
      base_start_mbeat = common.chord_start_mbeat + (step - 1) * step_duration_mbeats
      microtiming = normalize_microtiming(Map.get(params, :microtiming, 0))

      start_mbeat =
        base_start_mbeat
        |> Kernel.+(microtiming)
        |> max(common.chord_start_mbeat)
        |> snap_to_frame(common.frame_mbeats)

      chord_end_mbeat = common.chord_start_mbeat + common.chord_duration_mbeats

      if start_mbeat >= chord_end_mbeat do
        :skip
      else
        max_note_duration = chord_end_mbeat - start_mbeat

        duration_mbeats = min(requested_note_length_mbeats, max_note_duration)

        {note_name, octave} = ChordSpec.note_name(midi_note)

        {:ok,
         NotePlanItem.new(%{
           note_name: note_name,
           octave: octave,
           midi_note: midi_note,
           channel: nil,
           note_on_velocity: 0,
           note_off_velocity: 0,
           machine_id: @machine_id,
           chord_instance_id: @chord_instance_id,
           note_instance_id: trig_index,
           degree_index: wrapped_note_index - 1,
           harmonic_tags: harmonic_tags_for_degree(wrapped_note_index - 1),
           role_tags: [],
           machine_note_tags: [],
           start_mbeat: start_mbeat,
           duration_mbeats: duration_mbeats
         })}
      end
    else
      _ -> :skip
    end
  end

  defp skipped_steps(chord_notes, sequencer, chord_duration_mbeats, frame_mbeats)
       when is_list(chord_notes) and is_map(sequencer) do
    length = normalize_length(sequencer)
    defaults = Map.get(sequencer, :defaults, %{})
    trigs = Map.get(sequencer, :trigs, %{})
    step_duration_mbeats = max(div(chord_duration_mbeats, length), frame_mbeats)

    trigs
    |> Enum.sort_by(fn {step, _overrides} -> step end)
    |> Enum.reduce([], fn {step, overrides}, acc ->
      params = Map.merge(defaults, overrides || %{})
      note_index = Map.get(params, :note, 1)
      microtiming = normalize_microtiming(Map.get(params, :microtiming, 0))
      base_start_mbeat = (step - 1) * step_duration_mbeats
      start_mbeat = max(base_start_mbeat + microtiming, 0) |> snap_to_frame(frame_mbeats)

      reason =
        cond do
          chord_notes == [] ->
            :missing_chord_voice

          not is_integer(step) or step < 1 or step > length ->
            :invalid_step

          not is_integer(note_index) or note_index < 1 ->
            :invalid_note_index

          start_mbeat >= chord_duration_mbeats ->
            :outside_chord_window

          true ->
            nil
        end

      if reason do
        [%{step: step, reason: reason} | acc]
      else
        acc
      end
    end)
    |> Enum.reverse()
  end

  defp normalize_length(sequencer) when is_map(sequencer) do
    case Map.get(sequencer, :length, 16) do
      value when is_integer(value) and value > 0 -> value
      _ -> 16
    end
  end

  defp normalize_microtiming(value) when is_integer(value), do: value
  defp normalize_microtiming(_value), do: 0

  defp normalize_wrapped_note_index(note_index, chord_note_count)
       when is_integer(note_index) and note_index > 0 and is_integer(chord_note_count) and
              chord_note_count > 0 do
    rem(note_index - 1, chord_note_count) + 1
  end

  defp normalize_note_length_mbeats(value, _fallback)
       when is_integer(value) and value > 0,
       do: value

  defp normalize_note_length_mbeats(_value, fallback)
       when is_integer(fallback) and fallback > 0,
       do: fallback

  defp snap_to_frame(mbeat, frame_mbeats)
       when is_integer(mbeat) and is_integer(frame_mbeats) and frame_mbeats > 0 do
    round(mbeat / frame_mbeats) * frame_mbeats
  end

  defp harmonic_tags_for_degree(0), do: [:root]
  defp harmonic_tags_for_degree(1), do: [:third]
  defp harmonic_tags_for_degree(2), do: [:fifth]
  defp harmonic_tags_for_degree(3), do: [:seventh]
  defp harmonic_tags_for_degree(_), do: [:tension]

  defp ensure_frame_ms(%Performance{} = performance, %SampleContext{} = sample_context) do
    frames =
      Enum.map(performance.frames, fn frame ->
        Map.put_new(frame, :at_ms, SampleContext.mbeats_to_ms(sample_context, frame.at_mbeat))
      end)

    %Performance{performance | frames: frames}
  end

  defp fetch_chord_spec(%{chord_spec: %ChordSpec{} = chord_spec}), do: {:ok, chord_spec}
  defp fetch_chord_spec(_inputs), do: {:error, :missing_chord_spec}

  defp fetch_sequencer(%{sequencer: %{} = sequencer}), do: {:ok, sequencer}
  defp fetch_sequencer(_inputs), do: {:error, :missing_sequencer}

  defp fetch_positive_integer(inputs, key) when is_map(inputs) and is_atom(key) do
    case Map.get(inputs, key) do
      value when is_integer(value) and value > 0 -> {:ok, value}
      _ -> {:error, {:invalid_positive_integer, key}}
    end
  end

  defp fetch_time_signature(%{time_signature: {num, den} = time_signature})
       when is_integer(num) and num > 0 and is_integer(den) and den > 0,
       do: {:ok, time_signature}

  defp fetch_time_signature(_inputs), do: {:error, :invalid_time_signature}

  defp fetch_frame_mbeats(%{} = inputs) do
    case Map.get(inputs, :frame_mbeats, @default_frame_mbeats) do
      value when is_integer(value) and value > 0 -> {:ok, value}
      _ -> {:error, :invalid_frame_mbeats}
    end
  end
end

defimpl Mensch.Machine, for: Mensch.Machines.ArpSeq do
  alias Mensch.Machines.ArpSeq

  def id(_machine), do: ArpSeq.id()

  def controls(%ArpSeq{} = machine), do: ArpSeq.controls(machine)

  def build_frame_sequence(
        %ArpSeq{} = machine,
        chord_spec,
        sample_context,
        timeline_context,
        opts
      ) do
    Mensch.Machine.Pipeline.build_frame_sequence(
      ArpSeq,
      machine,
      chord_spec,
      sample_context,
      timeline_context,
      opts
    )
  end
end
