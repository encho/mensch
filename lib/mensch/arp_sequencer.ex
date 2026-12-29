defmodule Mensch.ArpSequencer do
  @moduledoc """
  Public helpers for ARP sequencer pattern editing.
  """

  alias Mensch.ArpSequencer.Pattern

  @spec new_pattern() :: Pattern.t()
  def new_pattern, do: Pattern.new()

  @spec to_machine_input(Pattern.t()) :: map()
  def to_machine_input(%Pattern{} = pattern), do: Pattern.to_machine_input(pattern)
end
