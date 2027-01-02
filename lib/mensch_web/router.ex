defmodule MenschWeb.Router do
  use MenschWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {MenschWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", MenschWeb do
    pipe_through :browser

    get "/", HomeRedirectController, :index
    live "/chord-lab", Labs.ChordLive
    live "/chord-candidates", Labs.ChordCandidatesLive
    live "/chord-progressions", ChordProgressions.IndexLive
    live "/chord-progressions/new", ChordProgressions.NewLive
    live "/chord-progressions/:id", ChordProgressions.ShowLive
    live "/chord-matrix", ChordMatrix.IndexLive
    live "/chord-matrix-groups/:group_id", ChordMatrix.GroupLive
    live "/chord-matrix-groups/:group_id/matrices/:matrix_id/optimizer", ChordMatrix.OptimizerLive
    live "/arp-experiments", ArpExperimentsLive
    live "/chord-matrix/:id/samples/:sample_id", ChordMatrix.SampleLive
    live "/scale-lab", Labs.ScaleLive
    live "/scale-chord-lab", Labs.ScaleChordLive
    post "/panic-stop", SafetyController, :panic_stop
    get "/exports/sample/:index/bitwig-mpe.mid", ExportController, :bitwig_mpe_midi
    get "/exports/sample/:index/mpe-events.txt", ExportController, :mpe_report
    get "/exports/sample/:index/folder.zip", ExportController, :sample_folder_zip
    get "/exports/group/:group_id/samples.zip", ExportController, :group_samples_zip
  end

  # Other scopes may use custom stacks.
  # scope "/api", MenschWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:mensch, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: MenschWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
