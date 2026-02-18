#!/usr/bin/env elixir

Mix.install([])

IO.puts("Starting Homunculus Agent Runtime...")

# Initialize the application
{:ok, _} = Application.start(:homunculus)

IO.puts("Homunculus Application started successfully!")
IO.puts("")

# Create a workspace
workspace_path = "./test_workspace"
IO.puts("Creating workspace at: #{workspace_path}")

# Initialize workspace structure
{:ok, _} = Homunculus.WorkspaceService.create_skeleton(workspace_path)
IO.puts("Workspace created successfully!")
IO.puts("")

# Query context from Cognee
IO.puts("Querying Cognee for workspace context...")

{:ok, pid} = Homunculus.BrainClient.start_link(%{
  workspace_path: workspace_path,
  cognee_url: "http://127.0.0.1:8000/mcp"
})

{:ok, state} = GenServer.call(pid, :get_state)
IO.puts("BrainClient initialized with dataset ID: #{state.dataset_id}")

# Initialize workspace context
{:ok, _} = GenServer.call(pid, {:initialize, workspace_path})
IO.puts("Workspace context initialized!")

# Query context
{:ok, context} = Homunculus.BrainClient.query_context(workspace_path)
IO.puts("Context loaded from Cognee:")
IO.puts("  - Memories: #{length(context[:memories])}")
IO.puts("  - Graph Nodes: #{length(context[:graph_nodes])}")
IO.puts("  - Graph Edges: #{length(context[:graph_edges])}")

# Test workspace policy
{:ok, policy} = GenServer.call(pid, :get_policy)
IO.puts("")
IO.puts("Current Workspace Policy:")
IO.puts("  - File Operations: #{inspect(Map.get(policy[:tools], "file_operations", %{}))}")
IO.puts("  - Git Operations: #{inspect(Map.get(policy[:tools], "git_operations", %{}))}")
IO.puts("  - Code Execution: #{inspect(Map.get(policy[:tools], "code_execution", %{}))}")

IO.puts("")
IO.puts("Homunculus is ready!")
IO.puts("You can now interact with the agent using MCP tools.")