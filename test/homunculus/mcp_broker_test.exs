defmodule Homunculus.McpBrokerTest do
  use ExUnit.Case, async: true

  alias Homunculus.McpBroker

  test "list_available_tools returns all tools across servers" do
    tools = McpBroker.list_available_tools()

    assert is_list(tools)
    assert length(tools) > 0

    tool_names = Enum.map(tools, fn {name, _server} -> name end)
    assert "read_file" in tool_names
    assert "git_commit" in tool_names
    assert "run_tests" in tool_names
    assert "search_memory" in tool_names
  end

  test "authorize_tool_call allows known tools with no policy" do
    assert :ok = McpBroker.authorize_tool_call("read_file", %{}, %{})
  end

  test "authorize_tool_call rejects unknown tools" do
    assert {:error, _} = McpBroker.authorize_tool_call("nonexistent_tool", %{}, %{})
  end

  test "execute_tool_call returns stub for unconnected servers" do
    {:ok, result} = McpBroker.execute_tool_call("read_file", %{}, nil)

    assert is_map(result)
    assert result.status == :stub
  end

  test "authorize_tool_call checks policy when provided" do
    policy = %{
      "tools" => %{
        "read_file" => %{"enabled" => false}
      }
    }

    assert {:error, _} = McpBroker.authorize_tool_call("read_file", %{}, policy)
  end

  test "authorize_tool_call allows enabled tools in policy" do
    policy = %{
      "tools" => %{
        "read_file" => %{"enabled" => true}
      }
    }

    assert :ok = McpBroker.authorize_tool_call("read_file", %{}, policy)
  end
end
