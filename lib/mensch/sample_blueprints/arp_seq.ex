defmodule Mensch.SampleBlueprints.ArpSeq do
  @moduledoc false

  @behaviour Mensch.SampleBlueprints.Blueprint

  alias Mensch.ArpSequencer
  alias Mensch.Machines.ArpSeq
  alias Mensch.SampleEntry
  alias Mensch.SampleContext
  alias Mensch.TimelineContext

  @impl true
  def id, do: "arp_seq__step_sequencer"

  @impl true
  def label, do: "ArpSeq_StepSequencer"

  @impl true
  def additional_param_schema, do: []

  @impl true
  def default_additional_params, do: %{}

  @impl true
  def build_sample_entries(%{
        chords: chords,
        sample_context: %SampleContext{} = sample_context,
        chord_duration_mbeats: chord_duration_mbeats,
        silence_after_chord_mbeats: silence_after_chord_mbeats,
        additional_params: _additional_params
      }) do
    sequencer = default_sequencer_input()

    {entries, _cursor} =
      Enum.reduce(chords, {[], 0}, fn chord_spec, {acc, cursor} ->
        entry = %SampleEntry{
          chord_spec: chord_spec,
          timeline_context: %TimelineContext{
            start_beat: SampleContext.mbeat_to_position(sample_context, cursor),
            duration_mbeats: chord_duration_mbeats
          },
          machine: %ArpSeq{sequencer: sequencer}
        }

        {acc ++ [entry], cursor + chord_duration_mbeats + silence_after_chord_mbeats}
      end)

    {:ok, entries}
  rescue
    error in [KeyError, ArgumentError] -> {:error, Exception.message(error)}
  end

  defp default_sequencer_input do
    ArpSequencer.new_pattern()
    |> ArpSequencer.to_machine_input()
  end
end
