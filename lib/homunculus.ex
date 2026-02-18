defmodule Homunculus do
  @moduledoc """
  Homunculus — an Elixir/OTP agent runtime with MCP-first tooling and Cognee-backed memory.

  ## Architecture

  The runtime is organized as isolated fault domains under OTP supervision:

  - `Homunculus.ConfigService` — Transactional, versioned configuration management
  - `Homunculus.WorkspaceService` — Workspace file structure and policy enforcement
  - `Homunculus.McpBroker` — MCP server connection management and tool authorization
  - `Homunculus.BrainClient` — Cognee knowledge graph integration
  - `Homunculus.SessionSupervisor` — Dynamic agent session management
  - `Homunculus.ExecutorPool` — Sandboxed code execution workers

  ## Quick Start

      # Start a session
      {:ok, pid} = Homunculus.start_session("my-session", "/path/to/workspace")

      # Send a command
      :ok = Homunculus.send_command("my-session", %{"type" => "tool_call", "tool_name" => "read_file", "args" => %{}})

      # List active sessions
      sessions = Homunculus.list_sessions()

      # Stop a session
      :ok = Homunculus.stop_session("my-session")
  """

  @doc "Start a new agent session for a workspace."
  def start_session(session_id, workspace_root) do
    Homunculus.SessionSupervisor.start_session(session_id, workspace_root)
  end

  @doc "Stop a running agent session."
  def stop_session(session_id) do
    Homunculus.SessionSupervisor.stop_session(session_id)
  end

  @doc "Send a command to a running session."
  def send_command(session_id, command) do
    Homunculus.SessionProcess.handle_agent_command(session_id, command)
  end

  @doc "List all active sessions."
  def list_sessions do
    Homunculus.SessionSupervisor.list_active_sessions()
  end

  @doc "Get the state of a running session."
  def get_session_state(session_id) do
    Homunculus.SessionSupervisor.get_session_state(session_id)
  end

  @doc "Create a new workspace with the standard directory structure."
  def create_workspace(workspace_root) do
    Homunculus.WorkspaceService.create_workspace(workspace_root)
  end

  @doc "Get the current active configuration."
  def get_config do
    Homunculus.ConfigService.get_config()
  end

  @doc "List all available MCP tools."
  def list_tools do
    Homunculus.McpBroker.list_available_tools()
  end
end
