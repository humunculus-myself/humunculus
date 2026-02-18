defmodule Homunculus.SessionSupervisor do
  @moduledoc """
  Dynamic supervisor for managing agent sessions.

  Each session is a separate GenServer process registered in SessionRegistry.
  """

  use DynamicSupervisor
  require Logger

  def start_link(opts) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  @doc "Start a new agent session."
  def start_session(session_id, workspace_root) do
    args = %{
      id: session_id,
      workspace_root: workspace_root,
      started_at: DateTime.utc_now()
    }

    DynamicSupervisor.start_child(__MODULE__, {Homunculus.SessionProcess, args})
  end

  @doc "Stop a running session by ID."
  def stop_session(session_id) do
    case Registry.lookup(Homunculus.SessionRegistry, session_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :session_not_found}
    end
  end

  @doc "List all active sessions."
  def list_active_sessions do
    Homunculus.SessionRegistry
    |> Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
    |> Enum.map(fn {session_id, pid, meta} ->
      %{session_id: session_id, pid: pid, started_at: meta[:started_at]}
    end)
  end

  @doc "Get the state of a running session."
  def get_session_state(session_id) do
    case Registry.lookup(Homunculus.SessionRegistry, session_id) do
      [{pid, _}] ->
        GenServer.call(pid, :get_state)

      [] ->
        {:error, :session_not_found}
    end
  end
end
