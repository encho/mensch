defmodule MenschWeb.ChordMatrix.GroupLive.Forms do
  def parse_non_negative_integer(value) when is_integer(value) and value >= 0, do: {:ok, value}

  def parse_non_negative_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed >= 0 -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  def parse_non_negative_integer(_value), do: {:error, :invalid_integer}

  def parse_positive_integer(value) when is_integer(value) and value > 0, do: {:ok, value}

  def parse_positive_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} when parsed > 0 -> {:ok, parsed}
      _ -> {:error, :invalid_integer}
    end
  end

  def parse_positive_integer(_value), do: {:error, :invalid_integer}

  def parse_modal_positive_integer(value, field) do
    case parse_positive_integer(value) do
      {:ok, parsed} ->
        {:ok, parsed}

      {:error, :invalid_integer} ->
        case field do
          :frame_mbeats -> {:error, :invalid_frame_mbeats}
          :preset_default_sound -> {:error, :invalid_preset_default_pad_sound_mbeats}
          :preset_default_total -> {:error, :invalid_preset_default_pad_total_duration_mbeats}
          :time_signature -> {:error, :invalid_time_signature}
          _ -> {:error, :invalid_integer}
        end
    end
  end

  def parse_required_string(value) when is_binary(value) do
    trimmed = String.trim(value)
    if trimmed == "", do: {:error, "name is required"}, else: {:ok, trimmed}
  end

  def parse_required_string(_value), do: {:error, "name is required"}

  def parse_optional_string(value) when is_binary(value), do: {:ok, String.trim(value)}
  def parse_optional_string(_value), do: {:error, "description is invalid"}

  def parse_modal_boolean(value)
      when value in [true, "true", "1", 1, "on"],
      do: {:ok, true}

  def parse_modal_boolean(value)
      when value in [false, "false", "0", 0, "off", nil, ""],
      do: {:ok, false}

  def parse_modal_boolean(_value), do: {:error, :invalid_boolean}

  def edit_matrix_name_form(name, matrix_id) do
    Phoenix.Component.to_form(
      %{
        "name" => to_string(name || ""),
        "matrix_id" => to_string(matrix_id || "")
      },
      as: :matrix_name
    )
  end

  def selection_assign_form(values) when is_map(values) do
    progression_id = Map.get(values, "progression_id", "")
    chord_index = Map.get(values, "chord_index", "0")

    Phoenix.Component.to_form(%{"progression_id" => progression_id, "chord_index" => chord_index},
      as: :selection_assign
    )
  end

  def merge_selection_assign_params(form, params) when is_map(params) do
    current_values = %{
      "progression_id" => to_string(form[:progression_id].value || ""),
      "chord_index" => to_string(form[:chord_index].value || "0")
    }

    Map.merge(current_values, params)
  end
end
