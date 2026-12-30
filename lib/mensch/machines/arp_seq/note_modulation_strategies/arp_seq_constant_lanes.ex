defmodule Mensch.Machines.ArpSeq.NoteModulationStrategies.ArpSeqConstantLanes do
  @moduledoc """
  Constant-lane modulation strategy for ArpSeq.

  This keeps pressure, bend, and slide fixed for all rendered frames.
  """

  alias Mensch.Machine.NoteModulationStrategy
  alias Mensch.Machine.NotePlanItem

  @behaviour NoteModulationStrategy

  @type t :: %__MODULE__{
          pressure: number(),
          bend: float(),
          slide: number()
        }

  defstruct pressure: 100,
            bend: 0.0,
            slide: 0

  @impl NoteModulationStrategy
  def build_context(%__MODULE__{}, _note_plan, _render_context), do: %{}

  @impl NoteModulationStrategy
  def with_note_modulators(
        %__MODULE__{} = strategy,
        %NotePlanItem{} = note,
        _modulation_context,
        _render_context
      ) do
    pressure = clamp_7bit(strategy.pressure)
    slide = clamp_7bit(strategy.slide)
    bend = clamp_bend(strategy.bend)

    NotePlanItem.with_modulators(note, %{
      pressure_modulator: fn _at_mbeat, _local_elapsed_mbeats -> pressure end,
      slide_modulator: fn _at_mbeat, _local_elapsed_mbeats -> slide end,
      bend_modulator: fn _at_mbeat, _local_elapsed_mbeats -> bend end
    })
  end

  defp clamp_7bit(value), do: value |> round() |> max(0) |> min(127)
  defp clamp_bend(value), do: value |> max(-1.0) |> min(1.0)
end
