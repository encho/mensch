defmodule MenschWeb.ArpExperimentsLiveTest do
  use MenschWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders sequencer UI and machine printout", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-sequencer-step-grid")
    assert has_element?(view, "#arp-machine-input-printout")
    assert has_element?(view, "#arp-machine-input-chord", "Cmaj7")
    assert has_element?(view, "#arp-pattern-printout")
    assert has_element?(view, "#arp-play-button")
    assert render(view) =~ "Generated Sequencer Data Structure"
    refute render(view) =~ "resolution:"
  end

  test "toggles trig activation", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-pattern-summary", "0 active trig(s)")

    view
    |> element("#arp-step-1")
    |> render_click()

    assert has_element?(view, "#arp-pattern-summary", "1 active trig(s)")
    assert render(view) =~ "1 =&gt; %{}"
  end

  test "plays arp seq and renders performance debug", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    view
    |> element("#arp-step-1")
    |> render_click()

    view
    |> element("#arp-play-button")
    |> render_click()

    assert render(view) =~ "ArpSeq playback started"
    assert has_element?(view, "#arp-performance-debug-printout")
  end
end
