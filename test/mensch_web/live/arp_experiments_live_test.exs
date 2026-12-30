defmodule MenschWeb.ArpExperimentsLiveTest do
  use MenschWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "renders fixed context, blueprint editor, and payload printout", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-sequencer-step-grid")
    assert has_element?(view, "#arp-machine-input-printout")
    assert has_element?(view, "#arp-machine-input-chord", "Cmaj7")
    assert has_element?(view, "#arp-blueprint-id", "arp_seq__step_sequencer")
    assert render(view) =~ "Blueprint Controls (ArpSeq Sequencer Input)"
    assert render(view) =~ "Pattern Defaults (Blueprint)"
    assert render(view) =~ "Selected Step 1 (Blueprint)"
    assert render(view) =~ "Frame (mbeats)"
    assert render(view) =~ "50"
    assert render(view) =~ "Raw Machine Payload"
    assert has_element?(view, "#arp-play-button")
    assert has_element?(view, "#arp-open-specify-chord-modal")
    assert has_element?(view, "#arp-cycle-toggle[aria-checked='false']")
    refute render(view) =~ "resolution:"
  end

  test "updates chord from shared specify dialog", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    view
    |> element("#arp-open-specify-chord-modal")
    |> render_click()

    assert has_element?(view, "#arp-specify-chord-form")

    view
    |> element("button[phx-click='set_specify_chord_quality'][phx-value-quality='min7']")
    |> render_click()

    view
    |> form("#arp-specify-chord-form")
    |> render_submit()

    assert render(view) =~ "Chord updated to"
    assert render(view) =~ "quality: :min7"
  end

  test "toggles cycle play option", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-cycle-toggle[aria-checked='false']")

    view
    |> element("#arp-cycle-toggle")
    |> render_click()

    assert has_element?(view, "#arp-cycle-toggle[aria-checked='true']")
    assert render(view) =~ "Cycle play enabled"

    view
    |> element("#arp-cycle-toggle")
    |> render_click()

    assert has_element?(view, "#arp-cycle-toggle[aria-checked='false']")
    assert render(view) =~ "Cycle play disabled"
  end

  test "toggles trig activation", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-pattern-summary", "4 active trig(s)")

    view
    |> element("#arp-step-2")
    |> render_click()

    assert has_element?(view, "#arp-pattern-summary", "5 active trig(s)")
    assert render(view) =~ "2 =&gt; %{}"
  end

  test "raw payload includes machine and contexts", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    view
    |> element("#arp-step-1")
    |> render_click()

    output = render(view)
    assert output =~ "machine"
    assert output =~ "chord_spec"
    assert output =~ "sample_context"
    assert output =~ "timeline_context"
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

  test "randomizes sequencer steps with per-step params", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-randomize-steps-button")
    assert has_element?(view, "#arp-randomizer-form")
    assert has_element?(view, "#arp-machine-settings-form")

    view
    |> element("#arp-randomizer-form")
    |> render_change(%{"randomizer" => %{"active_step_probability" => "100"}})

    view
    |> element("#arp-randomize-steps-button")
    |> render_click()

    assert render(view) =~ "Randomized sequencer steps"

    [_, active_count] =
      Regex.run(~r/(\d+) active trig\(s\), length 16/, render(view))

    assert String.to_integer(active_count) == 16
    assert render(view) =~ "note_length_mbeats"
  end

  test "fills all sequencer steps", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-fill-all-steps-button")

    view
    |> element("#arp-machine-settings-form")
    |> render_change(%{
      "machine_settings" => %{
        "sequencer_length" => "20",
        "note_length_mbeats" => "250"
      }
    })

    view
    |> element("#arp-fill-all-steps-button")
    |> render_click()

    [_, active_count] =
      Regex.run(~r/(\d+) active trig\(s\), length 20/, render(view))

    assert String.to_integer(active_count) == 20
    assert render(view) =~ "Filled all sequencer steps"
  end

  test "randomizes notes for all active steps", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-randomize-active-notes-button")

    view
    |> element("#arp-machine-settings-form")
    |> render_change(%{
      "machine_settings" => %{
        "sequencer_length" => "20",
        "note_length_mbeats" => "250"
      }
    })

    view
    |> element("#arp-fill-all-steps-button")
    |> render_click()

    view
    |> element("#arp-randomize-active-notes-button")
    |> render_click()

    output = render(view)
    assert output =~ "Randomized note for all active steps"
    assert output =~ "1 =&gt; %{note:"
    assert output =~ "20 =&gt; %{note:"
  end

  test "increases notes linearly for all active steps", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-increase-active-notes-linearly-button")

    view
    |> element("#arp-machine-settings-form")
    |> render_change(%{
      "machine_settings" => %{
        "sequencer_length" => "20",
        "note_length_mbeats" => "250"
      }
    })

    view
    |> element("#arp-fill-all-steps-button")
    |> render_click()

    view
    |> element("#arp-increase-active-notes-linearly-button")
    |> render_click()

    output = render(view)
    assert output =~ "Increased note linearly for all active steps"
    assert Regex.match?(~r/1 =&gt; %\{[^}]*note: 1/, output)
    assert Regex.match?(~r/20 =&gt; %\{[^}]*note: 20/, output)
  end

  test "randomizes and resets microtiming for all active steps", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    assert has_element?(view, "#arp-randomize-active-microtiming-button")
    assert has_element?(view, "#arp-reset-active-microtiming-button")

    view
    |> element("#arp-machine-settings-form")
    |> render_change(%{
      "machine_settings" => %{
        "sequencer_length" => "20",
        "note_length_mbeats" => "250"
      }
    })

    view
    |> element("#arp-fill-all-steps-button")
    |> render_click()

    view
    |> element("#arp-randomize-active-microtiming-button")
    |> render_click()

    randomized_output = render(view)
    assert randomized_output =~ "Randomized microtiming for all active steps"
    assert randomized_output =~ "microtiming:"

    view
    |> element("#arp-reset-active-microtiming-button")
    |> render_click()

    reset_output = render(view)
    assert reset_output =~ "Reset microtiming to 0 for all active steps"
    assert reset_output =~ "1 =&gt; %{microtiming: 0"
    assert reset_output =~ "20 =&gt; %{microtiming: 0"
  end

  test "updates sequencer length from machine settings", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/arp-experiments")

    view
    |> element("#arp-machine-settings-form")
    |> render_change(%{
      "machine_settings" => %{
        "sequencer_length" => "20",
        "note_length_mbeats" => "250"
      }
    })

    assert has_element?(view, "#arp-pattern-summary", "length 20")
    assert render(view) =~ "length: 20"
  end
end
