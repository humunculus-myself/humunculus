defmodule Homunculus.Application do
  @moduledoc """
  The Homunculus OTP application.

  Starts the supervision tree for the agent runtime including:
  - ConfigService (transactional config management)
  - WorkspaceService (workspace file structure & policy)
  - McpBroker (MCP server connections)
  - BrainClient (Cognee knowledge graph integration)
  - SessionSupervisor (agent sessions)
  - ExecutorPool (sandboxed execution workers)
  """

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Telemetry
      HomunculusWeb.Telemetry,
      # Database
      Homunculus.Repo,
      # PubSub
      {Phoenix.PubSub, name: Homunculus.PubSub},
      # Finch HTTP client
      {Finch, name: Homunculus.Finch},
      # Background jobs
      {Oban, Application.fetch_env!(:homunculus, Oban)},
      # Core services
      {Homunculus.ConfigService, []},
      {Homunculus.WorkspaceService, []},
      # Registries (must start before brokers/pools/supervisors)
      {Homunculus.McpRegistry, []},
      {Homunculus.ExecutorRegistry, []},
      {Homunculus.SessionRegistry, []},
      # Runtime components
      {Homunculus.McpBroker, []},
      {Homunculus.BrainClient, []},
      {Homunculus.SessionSupervisor, []},
      {Homunculus.ExecutorPool, []},
      # Phoenix Endpoint
      HomunculusWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Homunculus.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    HomunculusWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
