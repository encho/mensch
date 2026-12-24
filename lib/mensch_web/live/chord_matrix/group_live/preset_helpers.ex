defmodule MenschWeb.ChordMatrix.GroupLive.PresetHelpers do
  alias Mensch.SampleBlueprint
  alias Mensch.SampleDb

  @preset_pad_palette [
    %{key: "none", label: "Default", hex: nil},
    %{key: "sunset", label: "Sunset", hex: "#FF7A1A"},
    %{key: "teal", label: "Teal", hex: "#2FD5C8"},
    %{key: "sky", label: "Sky", hex: "#75B8FF"},
    %{key: "violet", label: "Violet", hex: "#B188FF"},
    %{key: "lime", label: "Lime", hex: "#9BF25A"},
    %{key: "rose", label: "Rose", hex: "#FF5D8F"}
  ]

  def preset_attrs_from_params(params) do
    name = params["name"]
    blueprint_id = params["blueprint_id"]
    pad_total_duration_mbeats = params["pad_total_duration_mbeats"]
    additional = Map.get(params, "additional", %{})

    with true <- is_binary(name),
         true <- String.trim(name) != "",
         {pad_sound_mbeats, ""} <- Integer.parse(to_string(params["pad_sound_mbeats"] || "")),
         true <- pad_sound_mbeats > 0,
         {pad_total_mbeats, ""} <- Integer.parse(to_string(pad_total_duration_mbeats || "")),
         true <- pad_total_mbeats >= pad_sound_mbeats,
         {:ok, machine} <- machine_from_params(blueprint_id, additional) do
      preset_id = generated_preset_id(name)

      {:ok,
       %{
         id: preset_id,
         name: String.trim(name),
         color: nil,
         pad_sound_mbeats: pad_sound_mbeats,
         pad_total_duration_mbeats: pad_total_mbeats,
         machine: machine
       }}
    else
      _ -> {:error, :invalid_preset}
    end
  end

  def generated_preset_id(name) do
    slug =
      name
      |> String.downcase()
      |> String.replace(~r/[^a-z0-9]+/u, "_")
      |> String.trim("_")

    suffix = System.unique_integer([:positive, :monotonic])
    "#{if(slug == "", do: "preset", else: slug)}_#{suffix}"
  end

  def blueprint_options do
    SampleBlueprint.available_blueprints()
    |> Enum.map(fn blueprint -> {blueprint.label, blueprint.id} end)
  end

  def new_preset_form(name, pad_sound_mbeats, pad_total_duration_mbeats, blueprint_id) do
    Phoenix.Component.to_form(
      %{
        "name" => name,
        "pad_sound_mbeats" => pad_sound_mbeats,
        "pad_total_duration_mbeats" => pad_total_duration_mbeats,
        "blueprint_id" => blueprint_id
      },
      as: :preset
    )
  end

  def edit_preset_form(name, pad_sound_mbeats, pad_total_duration_mbeats, blueprint_id) do
    Phoenix.Component.to_form(
      %{
        "name" => name,
        "pad_sound_mbeats" => pad_sound_mbeats,
        "pad_total_duration_mbeats" => pad_total_duration_mbeats,
        "blueprint_id" => blueprint_id
      },
      as: :preset_edit
    )
  end

  def preset_update_attrs_from_params(params, locked_blueprint_id, color) do
    name = params["name"]
    pad_total_duration_mbeats = params["pad_total_duration_mbeats"]
    additional = Map.get(params, "additional", %{})

    with true <- is_binary(name),
         true <- String.trim(name) != "",
         {pad_sound_mbeats, ""} <- Integer.parse(to_string(params["pad_sound_mbeats"] || "")),
         true <- pad_sound_mbeats > 0,
         {pad_total_mbeats, ""} <- Integer.parse(to_string(pad_total_duration_mbeats || "")),
         true <- pad_total_mbeats >= pad_sound_mbeats,
         {:ok, machine} <- machine_from_params(locked_blueprint_id, additional) do
      {:ok,
       %{
         name: String.trim(name),
         color: color,
         pad_sound_mbeats: pad_sound_mbeats,
         pad_total_duration_mbeats: pad_total_mbeats,
         machine: machine
       }}
    else
      _ -> {:error, :invalid_preset}
    end
  end

  def machine_blueprint_options do
    SampleBlueprint.available_blueprints()
  end

  def machine_blueprint_label(blueprint_id) when is_binary(blueprint_id) do
    case Enum.find(machine_blueprint_options(), &(&1.id == blueprint_id)) do
      nil -> blueprint_id
      blueprint -> blueprint.label
    end
  end

  def machine_blueprint_label(_blueprint_id), do: "Unknown"

  def default_machine_settings(blueprint_id \\ SampleBlueprint.default_blueprint_id()) do
    additional =
      case SampleBlueprint.default_additional_params(blueprint_id) do
        {:ok, values} -> normalize_map_string_keys(values)
        {:error, _reason} -> %{}
      end

    %{"blueprint_id" => blueprint_id, "additional" => additional}
  end

  def normalize_machine_settings(blueprint_id, additional) when is_binary(blueprint_id) do
    normalized_additional = normalize_map_string_keys(additional)

    with {:ok, schema} <- SampleBlueprint.additional_param_schema(blueprint_id),
         {:ok, defaults} <- SampleBlueprint.default_additional_params(blueprint_id) do
      allowed_keys = Enum.map(schema, & &1.name)

      merged_additional =
        defaults
        |> normalize_map_string_keys()
        |> Map.merge(normalized_additional)
        |> Map.take(allowed_keys)

      %{"blueprint_id" => blueprint_id, "additional" => merged_additional}
    else
      _ ->
        default_machine_settings()
    end
  end

  def normalize_machine_settings(_blueprint_id, _additional), do: default_machine_settings()

  def machine_settings_schema(settings) when is_map(settings) do
    blueprint_id = Map.get(settings, "blueprint_id", SampleBlueprint.default_blueprint_id())

    case SampleBlueprint.additional_param_schema(blueprint_id) do
      {:ok, schema} -> schema
      {:error, _reason} -> []
    end
  end

  def machine_additional_value(machine_settings, field)
      when is_map(machine_settings) and is_map(field) do
    machine_settings
    |> Map.get("additional", %{})
    |> Map.get(field.name, field.default)
    |> to_string()
  end

  def machine_additional_value(_machine_settings, field),
    do: to_string(Map.get(field, :default, ""))

  def machine_field_input_step(field) when is_map(field) do
    case field.type do
      :float -> Map.get(field, :step, 0.1)
      _ -> 1
    end
  end

  def machine_from_params(blueprint_id, additional)
      when is_binary(blueprint_id) and is_map(additional) do
    trimmed_blueprint_id = String.trim(blueprint_id)

    with true <- trimmed_blueprint_id != "",
         {:ok, _schema} <- SampleBlueprint.additional_param_schema(trimmed_blueprint_id),
         {:ok, _defaults} <- SampleBlueprint.default_additional_params(trimmed_blueprint_id) do
      settings = normalize_machine_settings(trimmed_blueprint_id, additional)

      {:ok,
       %{
         blueprint_id: settings["blueprint_id"],
         additional_params: settings["additional"]
       }}
    else
      _ -> {:error, :invalid_preset}
    end
  end

  def machine_from_params(_blueprint_id, _additional), do: {:error, :invalid_preset}

  def normalize_map_string_keys(map) when is_map(map) do
    Enum.reduce(map, %{}, fn {key, value}, acc ->
      normalized_key = if is_atom(key), do: Atom.to_string(key), else: to_string(key)
      Map.put(acc, normalized_key, value)
    end)
  end

  def normalize_map_string_keys(_map), do: %{}

  def parse_int_or_default(value, _default) when is_integer(value), do: value

  def parse_int_or_default(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {parsed, ""} -> parsed
      _ -> default
    end
  end

  def parse_int_or_default(_value, default), do: default

  def preset_pad_palette, do: @preset_pad_palette

  def preset_palette_entry_for_key(key) when is_binary(key) do
    Enum.find(preset_pad_palette(), &(&1.key == key))
  end

  def preset_palette_entry_for_key(_key), do: nil

  def normalize_preset_pad_color(color_key) when is_binary(color_key) do
    case preset_palette_entry_for_key(color_key) do
      %{key: key} when is_binary(key) -> {:ok, key}
      _ -> false
    end
  end

  def normalize_preset_pad_color(_color_key), do: false

  def preset_pad_color_style(preset) when is_map(preset) do
    case preset_palette_entry_for_key(Map.get(preset, :color)) do
      %{hex: hex} when is_binary(hex) -> "background-color: #{hex};"
      _ -> nil
    end
  end

  def preset_pad_color_style(_preset), do: nil

  def preset_pad_color_classes(preset) when is_map(preset) do
    case preset_palette_entry_for_key(Map.get(preset, :color)) do
      %{hex: _hex} ->
        "border-black/30 text-zinc-950"

      _ ->
        "border-zinc-600/90 bg-zinc-900/70 text-zinc-100"
    end
  end

  def preset_pad_color_classes(_preset), do: "border-zinc-600/90 bg-zinc-900/70 text-zinc-100"

  def preset_palette_swatch_style(%{hex: hex}) when is_binary(hex),
    do: "background-color: #{hex};"

  def preset_palette_swatch_style(_entry), do: "background-color: #3f3f46;"

  def selected_group_preset_pad_total_mbeats(socket) do
    group_preset_default_pad_total_mbeats(socket.assigns.group)
  end

  def selected_group_preset_pad_sound_mbeats(socket) do
    group_preset_default_pad_sound_mbeats(socket.assigns.group)
  end

  def group_preset_default_pad_sound_mbeats(%{preset_default_pad_sound_mbeats: value})
      when is_integer(value) and value > 0,
      do: value

  def group_preset_default_pad_sound_mbeats(_group), do: 4000

  def group_preset_default_pad_total_mbeats(%{preset_default_pad_total_duration_mbeats: value})
      when is_integer(value) and value > 0,
      do: value

  def group_preset_default_pad_total_mbeats(_group), do: 4000

  def group_play_mode(%{group_play_mode: value}) when is_boolean(value), do: value
  def group_play_mode(_group), do: true

  def delete_samples(samples) do
    Enum.reduce_while(samples, :ok, fn sample, :ok ->
      case SampleDb.delete_sample(sample.id) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end
end
