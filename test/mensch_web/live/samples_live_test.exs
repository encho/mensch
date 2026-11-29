defmodule MenschWeb.SamplesLiveTest do
  use MenschWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias Mensch.ChordMatrices

  setup do
    original_matrices_dir = Application.get_env(:mensch, :chord_matrices_dir)
    original_samples_dir = Application.get_env(:mensch, :samples_dir)

    matrices_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_samples_live_matrices_#{System.unique_integer([:positive])}"
      )

    samples_dir =
      Path.join(
        System.tmp_dir!(),
        "mensch_samples_live_samples_#{System.unique_integer([:positive])}"
      )

    Application.put_env(:mensch, :chord_matrices_dir, matrices_dir)
    Application.put_env(:mensch, :samples_dir, samples_dir)

    File.mkdir_p!(matrices_dir)
    File.mkdir_p!(samples_dir)

    on_exit(fn ->
      if original_matrices_dir do
        Application.put_env(:mensch, :chord_matrices_dir, original_matrices_dir)
      else
        Application.delete_env(:mensch, :chord_matrices_dir)
      end

      if original_samples_dir do
        Application.put_env(:mensch, :samples_dir, original_samples_dir)
      else
        Application.delete_env(:mensch, :samples_dir)
      end

      File.rm_rf(matrices_dir)
      File.rm_rf(samples_dir)
    end)

    :ok
  end

  test "renders chord matrix link for matrix-generated samples", %{conn: conn} do
    assert {:ok, matrix_record} = ChordMatrices.create_chord_matrix(1, 1)

    assert {:ok, _result} =
             ChordMatrices.export_matrix_to_sample_db(
               matrix_record.id,
               %{
                 name: "Linked Sample",
                 pad_sound_mbeats: 3000,
                 slice_silence_mbeats: 0
               },
               register: false
             )

    {:ok, view, _html} = live(conn, ~p"/samples")

    assert has_element?(view, "a[href='/chord-matrix/#{matrix_record.id}']", matrix_record.id)
  end
end
