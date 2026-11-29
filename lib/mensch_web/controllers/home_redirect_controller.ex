defmodule MenschWeb.HomeRedirectController do
  use MenschWeb, :controller

  def index(conn, _params) do
    redirect(conn, to: ~p"/chord-matrix")
  end
end
