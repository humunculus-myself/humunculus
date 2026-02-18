defmodule Homunculus.McpBroker.Connection do
  @moduledoc """
  Individual MCP server connection handler.

  Each connection manages communication with a single MCP server,
  either via stdio or HTTP transport.
  """

  use GenServer
  require Logger

  def start_link(config) do
    GenServer.start_link(__MODULE__, config, name: via_name(config.name))
  end

  def child_spec(config) do
    %{
      id: {__MODULE__, config.name},
      start: {__MODULE__, :start_link, [config]},
      restart: :transient
    }
  end

  @impl true
  def init(config) do
    Logger.info("Starting MCP connection: #{config.name} (#{config.type})")
    {:ok, %{config: config, status: :connected}}
  end

  @impl true
  def handle_call({:execute, tool_name, args}, _from, state) do
    result = execute_tool(state.config, tool_name, args)
    {:reply, result, state}
  end

  def handle_call(:get_status, _from, state) do
    {:reply, {:ok, state.status}, state}
  end

  # Private

  defp via_name(server_name) do
    {:via, Registry, {Homunculus.McpRegistry, server_name}}
  end

  defp execute_tool(config, tool_name, args) do
    Logger.debug("Executing tool #{tool_name} on MCP server #{config.name}")

    # In a full implementation, this sends JSON-RPC to the MCP server.
    # For now, return a structured stub response.
    {:ok,
     %{
       tool: tool_name,
       server: config.name,
       args: args,
       result: "Executed #{tool_name} on #{config.name}"
     }}
  end
end
