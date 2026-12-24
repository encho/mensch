defmodule MenschWeb.TypographyComponents do
  @moduledoc """
  Shared typography primitives used across LiveView templates.
  """

  use Phoenix.Component

  @doc """
  Renders centered pad label text with consistent typography.

  This is shared by preset pads and matrix selection pads so their
  label style and vertical alignment remain identical.
  """
  attr :class, :any, default: nil
  slot :inner_block, required: true

  def pad_label(assigns) do
    ~H"""
    <span class={[
      "flex h-full w-full items-center justify-center whitespace-normal wrap-break-word px-1 text-center font-mono text-[10px] font-semibold leading-tight",
      @class
    ]}>
      {render_slot(@inner_block)}
    </span>
    """
  end

  @doc """
  Renders a shared section title style used near button/pad groups.
  """
  attr :id, :string, default: nil
  attr :class, :any, default: nil
  slot :inner_block, required: true

  def heading3(assigns) do
    ~H"""
    <h3
      id={@id}
      class={[
        "mb-2 mt-2 font-mono text-[14px] uppercase tracking-[0.12em] text-zinc-300",
        @class
      ]}
    >
      {render_slot(@inner_block)}
    </h3>
    """
  end
end
