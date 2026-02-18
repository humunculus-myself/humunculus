defmodule HomunculusWeb.DashboardLive do
  use HomunculusWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(2_000, self(), :refresh)
    end

    {:ok, assign_dashboard_data(socket)}
  end

  @impl true
  def handle_info(:refresh, socket) do
    {:noreply, assign_dashboard_data(socket)}
  end

  @impl true
  def handle_event("start_session", %{"workspace" => workspace}, socket) do
    session_id = "session-#{System.unique_integer([:positive])}"

    case Homunculus.start_session(session_id, workspace) do
      {:ok, _pid} ->
        {:noreply,
         socket
         |> put_flash(:info, "Session #{session_id} started")
         |> assign_dashboard_data()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start session: #{inspect(reason)}")}
    end
  end

  def handle_event("stop_session", %{"id" => session_id}, socket) do
    case Homunculus.stop_session(session_id) do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "Session #{session_id} stopped")
         |> assign_dashboard_data()}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to stop session: #{inspect(reason)}")}
    end
  end

  def handle_event("create_workspace", %{"path" => path}, socket) do
    case Homunculus.create_workspace(path) do
      :ok ->
        {:noreply, put_flash(socket, :info, "Workspace created at #{path}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to create workspace: #{inspect(reason)}")}
    end
  end

  defp assign_dashboard_data(socket) do
    sessions = Homunculus.list_sessions()
    tools = Homunculus.list_tools()
    config_version = Homunculus.ConfigService.get_active_version()

    assign(socket,
      page_title: "Dashboard",
      sessions: sessions,
      tools: tools,
      config_version: config_version,
      session_count: length(sessions),
      tool_count: length(tools)
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="space-y-8">
        <%!-- Header --%>
        <div class="flex items-center justify-between">
          <div>
            <h1 class="text-3xl font-bold">Homunculus</h1>
            <p class="text-base-content/60 mt-1">Agent Runtime Dashboard</p>
          </div>
          <div class="flex gap-2">
            <div class="badge badge-outline">Config v{@config_version}</div>
            <div class="badge badge-primary">{@session_count} sessions</div>
            <div class="badge badge-secondary">{@tool_count} tools</div>
          </div>
        </div>

        <%!-- Stats Cards --%>
        <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div class="card bg-base-200">
            <div class="card-body">
              <div class="flex items-center gap-3">
                <div class="rounded-lg bg-primary/10 p-2">
                  <.icon name="hero-cpu-chip" class="size-6 text-primary" />
                </div>
                <div>
                  <p class="text-2xl font-bold">{@session_count}</p>
                  <p class="text-sm text-base-content/60">Active Sessions</p>
                </div>
              </div>
            </div>
          </div>

          <div class="card bg-base-200">
            <div class="card-body">
              <div class="flex items-center gap-3">
                <div class="rounded-lg bg-secondary/10 p-2">
                  <.icon name="hero-wrench-screwdriver" class="size-6 text-secondary" />
                </div>
                <div>
                  <p class="text-2xl font-bold">{@tool_count}</p>
                  <p class="text-sm text-base-content/60">Available Tools</p>
                </div>
              </div>
            </div>
          </div>

          <div class="card bg-base-200">
            <div class="card-body">
              <div class="flex items-center gap-3">
                <div class="rounded-lg bg-accent/10 p-2">
                  <.icon name="hero-cog-6-tooth" class="size-6 text-accent" />
                </div>
                <div>
                  <p class="text-2xl font-bold">v{@config_version}</p>
                  <p class="text-sm text-base-content/60">Config Version</p>
                </div>
              </div>
            </div>
          </div>
        </div>

        <%!-- Sessions Panel --%>
        <div class="card bg-base-200">
          <div class="card-body">
            <div class="flex items-center justify-between mb-4">
              <h2 class="card-title">
                <.icon name="hero-cpu-chip" class="size-5" /> Sessions
              </h2>
              <form phx-submit="start_session" class="flex gap-2">
                <input
                  type="text"
                  name="workspace"
                  placeholder="Workspace path..."
                  class="input input-sm input-bordered"
                  value="/tmp/homunculus-workspace"
                />
                <button type="submit" class="btn btn-sm btn-primary">
                  <.icon name="hero-play" class="size-4" /> Start Session
                </button>
              </form>
            </div>

            <div :if={@sessions == []} class="text-center py-8 text-base-content/40">
              <.icon name="hero-inbox" class="size-12 mx-auto mb-2" />
              <p>No active sessions</p>
              <p class="text-sm">Start a session to begin working with the agent runtime</p>
            </div>

            <div :if={@sessions != []} class="overflow-x-auto">
              <table class="table table-sm">
                <thead>
                  <tr>
                    <th>Session ID</th>
                    <th>PID</th>
                    <th>Started</th>
                    <th>Actions</th>
                  </tr>
                </thead>
                <tbody>
                  <tr :for={session <- @sessions}>
                    <td class="font-mono text-sm">{session.session_id}</td>
                    <td class="font-mono text-xs">{inspect(session.pid)}</td>
                    <td class="text-sm">{format_time(session.started_at)}</td>
                    <td>
                      <button
                        phx-click="stop_session"
                        phx-value-id={session.session_id}
                        class="btn btn-xs btn-error btn-outline"
                      >
                        <.icon name="hero-stop" class="size-3" /> Stop
                      </button>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
        </div>

        <%!-- Tools Panel --%>
        <div class="card bg-base-200">
          <div class="card-body">
            <h2 class="card-title mb-4">
              <.icon name="hero-wrench-screwdriver" class="size-5" /> Available MCP Tools
            </h2>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
              <div
                :for={{tool_name, server_name} <- @tools}
                class="flex items-center justify-between rounded-lg bg-base-100 px-4 py-2"
              >
                <span class="font-mono text-sm">{tool_name}</span>
                <span class="badge badge-sm badge-ghost">{server_name}</span>
              </div>
            </div>
          </div>
        </div>

        <%!-- Workspace Panel --%>
        <div class="card bg-base-200">
          <div class="card-body">
            <h2 class="card-title mb-4">
              <.icon name="hero-folder" class="size-5" /> Workspace
            </h2>
            <form phx-submit="create_workspace" class="flex gap-2">
              <input
                type="text"
                name="path"
                placeholder="Workspace path..."
                class="input input-bordered flex-1"
                value="/tmp/homunculus-workspace"
              />
              <button type="submit" class="btn btn-primary">
                <.icon name="hero-folder-plus" class="size-5" /> Create Workspace
              </button>
            </form>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp format_time(nil), do: "-"

  defp format_time(%DateTime{} = dt) do
    Calendar.strftime(dt, "%H:%M:%S")
  end

  defp format_time(_), do: "-"
end
