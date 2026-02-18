defmodule HomunculusWeb.PageControllerTest do
  use HomunculusWeb.ConnCase

  test "GET / redirects to dashboard", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert redirected_to(conn) == "/dashboard"
  end
end
