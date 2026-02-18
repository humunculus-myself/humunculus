defmodule Homunculus.McpBroker do
  @moduledoc """
  Manages connections to MCP servers and provides per-tool authorization.

  All tool calls go through authorize_tool_call/3 then execute_tool_call/3.
  The broker maintains a registry of MCP server connections and routes
  tool calls to the appropriate server.
  """

  use DynamicSupervisor
  require Logger

  @mcp_servers [
    %{
      name: :filesystem,
      type: :stdio,
      tools: ["read_file", "write_file", "list_directory", "delete_file", "create_directory"]
    },
    %{
      name: :git,
      type: :stdio,
      tools: ["git_operations", "git_diff", "git_commit", "git_push", "git_pull"]
    },
    %{
      name: :executor,
      type: :stdio,
      tools: ["run_tests", "run_build", "run_formatter", "execute_code"]
    },
    %{
      name: :brain,
      type: :http,
      tools: ["index_data", "search_memory", "retrieve_context", "add_feedback"]
    }
  ]

  # Public API

  def start_link(args) do
    DynamicSupervisor.start_link(__MODULE__, args, name: __MODULE__)
  end

  @doc "Authorize a tool call against the workspace policy."
  def authorize_tool_call(tool_name, args, workspace_policy) do
    with {:ok, server} <- find_server_for_tool(tool_name),
         :ok <- validate_tool_args(tool_name, server),
         :ok <- validate_against_policy(tool_name, args, workspace_policy) do
      :ok
    end
  end

  @doc "Execute a tool call, routing to the appropriate MCP server."
  def execute_tool_call(tool_name, args, _workspace) do
    case find_server_for_tool(tool_name) do
      {:ok, server} ->
        execute_on_server(server, tool_name, args)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "List all available tools across all MCP servers."
  def list_available_tools do
    Enum.flat_map(@mcp_servers, fn server ->
      Enum.map(server.tools, fn tool -> {tool, server.name} end)
    end)
  end

  @doc "Start an MCP server connection."
  def start_mcp_server(server_name) do
    case find_server_config(server_name) do
      {:ok, config} ->
        DynamicSupervisor.start_child(__MODULE__, {Homunculus.McpBroker.Connection, config})

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "Stop an MCP server connection."
  def stop_mcp_server(server_name) do
    case Registry.lookup(Homunculus.McpRegistry, server_name) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :not_found}
    end
  end

  @doc "Reload MCP configuration."
  def reload_mcp_config do
    Logger.info("Reloading MCP configuration")
    :ok
  end

  # Callbacks

  @impl true
  def init(_args) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  # Private functions

  defp find_server_config(server_name) do
    case Enum.find(@mcp_servers, fn server -> server.name == server_name end) do
      nil -> {:error, "MCP server #{server_name} not found"}
      config -> {:ok, config}
    end
  end

  defp find_server_for_tool(tool_name) do
    case Enum.find(@mcp_servers, fn server -> tool_name in server.tools end) do
      nil -> {:error, "No MCP server handles tool: #{tool_name}"}
      server -> {:ok, server}
    end
  end

  defp validate_tool_args(tool_name, server) do
    if tool_name in server.tools do
      :ok
    else
      {:error, "Tool #{tool_name} not available on server #{server.name}"}
    end
  end

  defp validate_against_policy(tool_name, args, workspace_policy) do
    case workspace_policy do
      %{"tools" => tools_policy} ->
        case Map.get(tools_policy, tool_name) do
          nil ->
            {:error, "Tool #{tool_name} not allowed in workspace policy"}

          tool_policy ->
            if Map.get(tool_policy, "enabled", false) == false do
              {:error, "Tool #{tool_name} is disabled in policy"}
            else
              validate_tool_policy(tool_policy, args)
            end
        end

      _ ->
        # No explicit policy = allow (for now)
        :ok
    end
  end

  defp validate_tool_policy(tool_policy, args) do
    case Map.get(tool_policy, "max_file_size_mb") do
      nil ->
        :ok

      max_size ->
        case Map.get(args, "file_size") do
          nil ->
            :ok

          size when size > max_size ->
            {:error, "File size #{size} exceeds maximum of #{max_size} MB"}

          _ ->
            :ok
        end
    end
  end

  defp execute_on_server(server, tool_name, args) do
    case Registry.lookup(Homunculus.McpRegistry, server.name) do
      [{pid, _}] ->
        GenServer.call(pid, {:execute, tool_name, args})

      [] ->
        # Server not connected — return a simulated result for now
        Logger.warning("MCP server #{server.name} not connected, using stub response")

        {:ok,
         %{
           tool: tool_name,
           server: server.name,
           status: :stub,
           result: "MCP server #{server.name} not yet connected"
         }}
    end
  end
end
