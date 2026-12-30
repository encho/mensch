defmodule Mensch.ArpSequencer.Pattern do
  @moduledoc """
  Data model for the ARP sequencer editor.

  The pattern is an editor-side structure that can later be passed to the
  ARP machine as its `sequencer` input.
  """

  @defaults %{
    note: 1,
    microtiming: 0
  }

  @default_trigs %{
    1 => %{},
    5 => %{note: 2},
    9 => %{note: 3},
    13 => %{note: 4}
  }

  @typedoc """
  One-based step index.
  """
  @type step :: pos_integer()

  @type trig_overrides :: %{
          optional(:note) => pos_integer(),
          optional(:microtiming) => integer()
        }

  @type t :: %__MODULE__{
          length: pos_integer(),
          selection_mode: :voicing,
          defaults: map(),
          trigs: %{optional(step()) => trig_overrides()}
        }

  defstruct length: 16,
            selection_mode: :voicing,
            defaults: @defaults,
            trigs: @default_trigs

  @spec new() :: t()
  def new do
    %__MODULE__{}
  end

  @spec toggle_trig(t(), step()) :: {:ok, t()} | {:error, :invalid_step}
  def toggle_trig(%__MODULE__{} = pattern, step) when is_integer(step) do
    with :ok <- validate_step(pattern, step) do
      trigs =
        if Map.has_key?(pattern.trigs, step) do
          Map.delete(pattern.trigs, step)
        else
          Map.put(pattern.trigs, step, %{})
        end

      {:ok, %__MODULE__{pattern | trigs: trigs}}
    end
  end

  def toggle_trig(_pattern, _step), do: {:error, :invalid_step}

  @spec set_length(t(), pos_integer()) :: {:ok, t()} | {:error, :invalid_length}
  def set_length(%__MODULE__{} = pattern, length)
      when is_integer(length) and length > 0 do
    trigs =
      pattern.trigs
      |> Enum.filter(fn {step, _overrides} -> step <= length end)
      |> Map.new()

    {:ok, %__MODULE__{pattern | length: length, trigs: trigs}}
  end

  def set_length(_pattern, _length), do: {:error, :invalid_length}

  @spec active_step?(t(), step()) :: boolean()
  def active_step?(%__MODULE__{} = pattern, step) when is_integer(step) do
    Map.has_key?(pattern.trigs, step)
  end

  def active_step?(_pattern, _step), do: false

  @spec merged_step_params(t(), step()) :: map()
  def merged_step_params(%__MODULE__{} = pattern, step) when is_integer(step) do
    defaults = pattern.defaults
    overrides = Map.get(pattern.trigs, step, %{})
    Map.merge(defaults, overrides)
  end

  def merged_step_params(_pattern, _step), do: %{}

  @spec set_default(t(), atom(), number()) :: {:ok, t()} | {:error, term()}
  def set_default(%__MODULE__{} = pattern, key, value) when is_atom(key) do
    with :ok <- validate_param(key, value) do
      updated_defaults = Map.put(pattern.defaults, key, value)

      updated_trigs =
        pattern.trigs
        |> Enum.into(%{}, fn {step, overrides} ->
          cleaned =
            overrides
            |> Map.new(fn {override_key, override_value} ->
              {override_key, override_value}
            end)
            |> Enum.reject(fn {override_key, override_value} ->
              Map.get(updated_defaults, override_key) == override_value
            end)
            |> Map.new()

          {step, cleaned}
        end)

      {:ok, %__MODULE__{pattern | defaults: updated_defaults, trigs: updated_trigs}}
    end
  end

  def set_default(_pattern, _key, _value), do: {:error, :invalid_param}

  @spec set_trig_param(t(), step(), atom(), number()) :: {:ok, t()} | {:error, term()}
  def set_trig_param(%__MODULE__{} = pattern, step, key, value)
      when is_integer(step) and is_atom(key) do
    with :ok <- validate_step(pattern, step),
         true <- active_step?(pattern, step),
         :ok <- validate_param(key, value) do
      trig = Map.get(pattern.trigs, step, %{})
      default_value = Map.get(pattern.defaults, key)

      updated_trig =
        if default_value == value do
          Map.delete(trig, key)
        else
          Map.put(trig, key, value)
        end

      {:ok, %__MODULE__{pattern | trigs: Map.put(pattern.trigs, step, updated_trig)}}
    else
      false -> {:error, :inactive_step}
      {:error, reason} -> {:error, reason}
    end
  end

  def set_trig_param(_pattern, _step, _key, _value), do: {:error, :invalid_param}

  @spec clear_trig_param(t(), step(), atom()) :: {:ok, t()} | {:error, term()}
  def clear_trig_param(%__MODULE__{} = pattern, step, key)
      when is_integer(step) and is_atom(key) do
    with :ok <- validate_step(pattern, step),
         true <- active_step?(pattern, step) do
      trig = Map.get(pattern.trigs, step, %{})
      {:ok, %__MODULE__{pattern | trigs: Map.put(pattern.trigs, step, Map.delete(trig, key))}}
    else
      false -> {:error, :inactive_step}
      {:error, reason} -> {:error, reason}
    end
  end

  def clear_trig_param(_pattern, _step, _key), do: {:error, :invalid_param}

  @spec to_machine_input(t()) :: map()
  def to_machine_input(%__MODULE__{} = pattern) do
    %{
      length: pattern.length,
      selection_mode: pattern.selection_mode,
      defaults: pattern.defaults,
      trigs: pattern.trigs
    }
  end

  @spec default_params() :: map()
  def default_params, do: @defaults

  defp validate_step(%__MODULE__{} = pattern, step)
       when is_integer(step) and step >= 1 and step <= pattern.length,
       do: :ok

  defp validate_step(_pattern, _step), do: {:error, :invalid_step}

  defp validate_param(:note, value)
       when is_integer(value) and value >= 1,
       do: :ok

  defp validate_param(:microtiming, value)
       when is_integer(value),
       do: :ok

  defp validate_param(_key, _value), do: {:error, :invalid_param}
end
