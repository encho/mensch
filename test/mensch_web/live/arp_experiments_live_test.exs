defmodule MenschWeb.ArpExperimentsLiveTest do
  use MenschWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders sequencer UI and machine printout", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-sequencer-step-grid")
    assert has_element?(view, "#arp-pattern-printout")
    assert render(view) =~ "Generated Sequencer Data Structure"
    refute render(view) =~ "resolution"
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
end
