defmodule Homunculus.SessionTest do
  use ExUnit.Case, async: false

  @test_workspace "/tmp/homunculus_test_session_#{System.unique_integer([:positive])}"

  setup do
    File.mkdir_p!(@test_workspace)

    on_exit(fn ->
      File.rm_rf(@test_workspace)
    end)

    :ok
  end

  test "start and stop a session" do
    session_id = "test-session-#{System.unique_integer([:positive])}"

    assert {:ok, pid} = Homunculus.start_session(session_id, @test_workspace)
    assert is_pid(pid)

    assert :ok = Homunculus.stop_session(session_id)
  end

  test "list sessions shows active sessions" do
    session_id = "test-list-#{System.unique_integer([:positive])}"
    {:ok, _pid} = Homunculus.start_session(session_id, @test_workspace)

    sessions = Homunculus.list_sessions()
    session_ids = Enum.map(sessions, & &1.session_id)
    assert session_id in session_ids

    Homunculus.stop_session(session_id)
  end

  test "get_session_state returns state" do
    session_id = "test-state-#{System.unique_integer([:positive])}"
    {:ok, _pid} = Homunculus.start_session(session_id, @test_workspace)

    {:ok, state} = Homunculus.get_session_state(session_id)
    assert state.id == session_id
    assert state.workspace_root == @test_workspace
    assert state.status == :initialized

    Homunculus.stop_session(session_id)
  end

  test "stop_session for non-existent session returns error" do
    assert {:error, :session_not_found} = Homunculus.stop_session("nonexistent")
  end

  test "session handles tool_call commands" do
    session_id = "test-tool-#{System.unique_integer([:positive])}"
    {:ok, _pid} = Homunculus.start_session(session_id, @test_workspace)

    command = %{
      "type" => "tool_call",
      "tool_name" => "read_file",
      "args" => %{"path" => "/tmp/test.txt"}
    }

    assert :ok = Homunculus.send_command(session_id, command)

    Homunculus.stop_session(session_id)
  end

  test "session handles model_request commands" do
    session_id = "test-model-#{System.unique_integer([:positive])}"
    {:ok, _pid} = Homunculus.start_session(session_id, @test_workspace)

    command = %{"type" => "model_request", "mode" => "coding"}
    assert :ok = Homunculus.send_command(session_id, command)

    {:ok, state} = Homunculus.get_session_state(session_id)
    assert state.model == :coding

    Homunculus.stop_session(session_id)
  end
end
