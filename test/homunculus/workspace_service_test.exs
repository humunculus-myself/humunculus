defmodule Homunculus.WorkspaceServiceTest do
  use ExUnit.Case, async: false

  alias Homunculus.WorkspaceService

  @test_workspace "/tmp/homunculus_test_workspace_#{System.unique_integer([:positive])}"

  setup do
    on_exit(fn ->
      File.rm_rf(@test_workspace)
    end)

    :ok
  end

  test "create_workspace creates the directory structure" do
    :ok = WorkspaceService.create_workspace(@test_workspace)

    assert File.dir?(@test_workspace)
    assert File.dir?(Path.join(@test_workspace, "policy"))
    assert File.dir?(Path.join(@test_workspace, "memory"))
    assert File.exists?(Path.join(@test_workspace, "AGENTS.md"))
    assert File.exists?(Path.join(@test_workspace, "MEMORY.md"))
  end

  test "get_roots returns paths relative to workspace" do
    {:ok, roots} = WorkspaceService.get_roots(@test_workspace)

    assert is_list(roots)
    assert length(roots) > 0
    assert Enum.all?(roots, fn root -> String.starts_with?(root, @test_workspace) end)
  end

  test "get_memory_dir returns memory directory path" do
    {:ok, memory_dir} = WorkspaceService.get_memory_dir(@test_workspace)

    assert String.ends_with?(memory_dir, "memory")
  end

  test "create_daily_log creates a dated log file" do
    File.mkdir_p!(Path.join(@test_workspace, "memory"))
    {:ok, log_path} = WorkspaceService.create_daily_log(@test_workspace)

    assert File.exists?(log_path)
    assert String.contains?(log_path, to_string(Date.utc_today()))
  end

  test "get_policy returns default policy" do
    {:ok, policy} = WorkspaceService.get_policy()

    assert is_map(policy)
    assert Map.has_key?(policy, :tools)
    assert Map.has_key?(policy, :permissions)
  end
end
