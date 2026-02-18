defmodule HomunculusWeb.DashboardLiveTest do
  use HomunculusWeb.ConnCase

  import Phoenix.LiveViewTest

  test "renders the dashboard", %{conn: conn} do
    {:ok, view, html} = live(conn, ~p"/dashboard")

    assert html =~ "Homunculus"
    assert html =~ "Agent Runtime Dashboard"
    assert html =~ "Active Sessions"
    assert html =~ "Available Tools"
    assert html =~ "Config Version"
    assert has_element?(view, "h1", "Homunculus")
  end

  test "shows available MCP tools", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/dashboard")

    assert html =~ "read_file"
    assert html =~ "filesystem"
    assert html =~ "git_commit"
  end

  test "start session form exists", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/dashboard")

    assert has_element?(view, "button", "Start Session")
    assert has_element?(view, "input[name='workspace']")
  end
end
