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
      "flex h-full w-full items-center justify-center whitespace-normal wrap-break-word px-1 text-center font-mono text-xs font-semibold leading-tight",
      @class
    ]}>
      {render_slot(@inner_block)}
    </span>
    """
  end
end
