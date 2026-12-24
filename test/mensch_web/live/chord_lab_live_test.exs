defmodule MenschWeb.Labs.ChordLiveTest do
  use MenschWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders chord engine view without list/export controls", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/chord-lab")

    assert html =~ "Chord Lab"
    assert html =~ "Harmonic Identity"
    assert html =~ "Final Notes Keyboard"

    refute html =~ "Chord Lists"
    refute html =~ "Add Current Chord"
    refute html =~ "Play List"
    refute html =~ "Export Sample"
    refute html =~ "Blueprint Configuration"
    refute html =~ "New List"
  end
end
