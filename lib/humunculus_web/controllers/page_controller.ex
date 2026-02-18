defmodule HumunculusWeb.PageController do
  use HumunculusWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
