defmodule Homunculus.WorkspaceService do
  @moduledoc """
  Manages workspace roots, file structure, and policy enforcement.

  Creates and maintains the workspace directory structure:
    workspace/
    ├── AGENTS.md          # Agent instructions
    ├── MEMORY.md          # Long-term memory
    ├── memory/
    │   └── YYYY-MM-DD.md  # Daily logs
    └── policy/
        └── policy.yaml    # Tool permissions
  """

  use GenServer
  require Logger

  @policy_file "policy.yaml"
  @config_file "AGENTS.md"
  @memory_file "MEMORY.md"

  # Public API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get the allowed roots for a workspace."
  def get_roots(workspace_root) do
    GenServer.call(__MODULE__, {:get_roots, workspace_root})
  end

  @doc "Create a new workspace with the full directory structure."
  def create_workspace(workspace_root) do
    GenServer.call(__MODULE__, {:create_workspace, workspace_root})
  end

  @doc "Set the workspace policy."
  def set_policy(workspace_root, policy) do
    GenServer.call(__MODULE__, {:set_policy, workspace_root, policy})
  end

  @doc "Get the current workspace policy."
  def get_policy do
    GenServer.call(__MODULE__, :get_policy)
  end

  @doc "Get the memory directory for a workspace."
  def get_memory_dir(workspace_root) do
    GenServer.call(__MODULE__, {:get_memory_dir, workspace_root})
  end

  @doc "Create a daily log file for today."
  def create_daily_log(workspace_root) do
    GenServer.call(__MODULE__, {:create_daily_log, workspace_root})
  end

  # Callbacks

  @impl true
  def init(opts) do
    args = if is_map(opts), do: opts, else: %{}
    initial_roots = Map.get(args, :roots, ["."])

    {:ok,
     %{
       roots: initial_roots,
       workspace_name: Map.get(args, :workspace_name, "workspace"),
       policy: default_policy()
     }}
  end

  @impl true
  def handle_call({:get_roots, workspace_root}, _from, state) do
    relative_roots =
      Enum.map(state.roots, fn root ->
        Path.join(workspace_root, root)
      end)

    {:reply, {:ok, relative_roots}, state}
  end

  def handle_call({:create_workspace, workspace_root}, _from, state) do
    create_workspace_structure(workspace_root, state)
    {:reply, :ok, state}
  end

  def handle_call({:set_policy, workspace_root, policy}, _from, state) do
    case save_policy(workspace_root, policy) do
      :ok ->
        {:reply, :ok, %{state | policy: policy}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:get_policy, _from, state) do
    {:reply, {:ok, state.policy}, state}
  end

  def handle_call({:get_memory_dir, workspace_root}, _from, state) do
    {:reply, {:ok, Path.join(workspace_root, "memory")}, state}
  end

  def handle_call({:create_daily_log, workspace_root}, _from, state) do
    date = Date.utc_today()
    memory_dir = Path.join(workspace_root, "memory")
    File.mkdir_p!(memory_dir)
    log_path = Path.join(memory_dir, "#{date}.md")

    case File.write(log_path, "# Daily Log - #{date}\n") do
      :ok ->
        {:reply, {:ok, log_path}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  # Private functions

  defp create_workspace_structure(workspace_root, state) do
    File.mkdir_p!(workspace_root)
    File.mkdir_p!(Path.join(workspace_root, "policy"))
    File.mkdir_p!(Path.join(workspace_root, "memory"))

    create_config_file(workspace_root)
    create_memory_file(workspace_root)
    create_daily_log_file(workspace_root)

    if Map.has_key?(state.policy, :tools) do
      save_policy(workspace_root, state.policy)
    end

    :ok
  end

  defp create_config_file(workspace_root) do
    config_path = Path.join(workspace_root, @config_file)

    unless File.exists?(config_path) do
      content = """
      # Agent Configuration

      ## Operating Instructions

      - Follow the AGENTS.md file for detailed instructions
      - Read this file to understand the workspace setup

      ## Workspace Settings

      - Root directory: #{workspace_root}
      - Allowed tools: file_operations, git_operations, code_execution

      ## Security Policy

      - All operations must be logged
      - File access must be scoped to this workspace
      - No external network access unless explicitly allowed
      """

      File.write!(config_path, content)
      Logger.info("Created #{config_path}")
    end
  end

  defp create_memory_file(workspace_root) do
    memory_path = Path.join(workspace_root, @memory_file)

    unless File.exists?(memory_path) do
      content = """
      # Long-term Memory

      This file contains important information that should persist across sessions.

      ## Project Context

      - [Add project-specific context here]

      ## Key Decisions

      - [Record important decisions made during development]
      """

      File.write!(memory_path, content)
      Logger.info("Created #{memory_path}")
    end
  end

  defp create_daily_log_file(workspace_root) do
    date = Date.utc_today()
    log_path = Path.join([workspace_root, "memory", "#{date}.md"])

    unless File.exists?(log_path) do
      content = """
      # Daily Log - #{date}

      ## Tasks Completed

      - [List tasks completed today]

      ## Notes

      - [Add notes here]
      """

      File.write!(log_path, content)
      Logger.info("Created daily log: #{log_path}")
    end
  end

  defp save_policy(workspace_root, policy) do
    policy_path = Path.join([workspace_root, "policy", @policy_file])
    File.mkdir_p!(Path.dirname(policy_path))

    case File.write(policy_path, Jason.encode!(policy, pretty: true)) do
      :ok ->
        Logger.info("Policy saved to #{policy_path}")
        :ok

      {:error, reason} ->
        Logger.error("Failed to save policy: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp default_policy do
    %{
      tools: %{
        "file_operations" => %{
          "enabled" => true,
          "allowed_roots" => ["."],
          "max_file_size_mb" => 10
        },
        "git_operations" => %{
          "enabled" => true,
          "allowed_repos" => [],
          "max_changes" => 100
        },
        "code_execution" => %{
          "enabled" => false,
          "sandbox_backend" => "firecracker"
        }
      },
      permissions: %{
        "allow_session_creation" => true,
        "allow_workspace_modification" => true
      }
    }
  end
end
