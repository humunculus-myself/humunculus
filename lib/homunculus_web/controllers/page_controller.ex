defmodule HomunculusWeb.PageController do
  use HomunculusWeb, :controller

  def home(conn, _params) do
    redirect(conn, to: ~p"/dashboard")
  end
end
