defmodule Homunculus.SessionProcess do
  @moduledoc """
  Agent session process that implements the main agent loop.

  Each session maintains:
  - Context from Cognee (knowledge graph)
  - An append-only journal for deterministic recovery
  - Model routing (base vs coding model)
  - Tool call coordination via McpBroker
  """

  use GenServer
  require Logger

  def start_link(args) do
    session_id = Map.fetch!(args, :id)
    GenServer.start_link(__MODULE__, args, name: via_name(session_id))
  end

  def child_spec(args) do
    session_id = Map.fetch!(args, :id)

    %{
      id: {__MODULE__, session_id},
      start: {__MODULE__, :start_link, [args]},
      restart: :transient
    }
  end

  @doc "Send a command to a session."
  def handle_agent_command(session_id, command) do
    GenServer.call(via_name(session_id), {:agent_command, command})
  end

  @doc "Get the current session state."
  def get_state(session_id) do
    GenServer.call(via_name(session_id), :get_state)
  end

  @doc "Stop a session gracefully."
  def stop_session(session_id) do
    GenServer.call(via_name(session_id), :stop_session)
  end

  # Callbacks

  @impl true
  def init(args) do
    session_id = Map.fetch!(args, :id)
    workspace_root = Map.fetch!(args, :workspace_root)

    Logger.info("Starting session: #{session_id}")

    state = %{
      id: session_id,
      workspace_root: workspace_root,
      started_at: Map.get(args, :started_at, DateTime.utc_now()),
      context: %{},
      journal: [],
      model: :base,
      status: :initialized
    }

    # Try to load Cognee context (non-fatal if it fails)
    state =
      case Homunculus.BrainClient.query_context(workspace_root) do
        {:ok, cognee_context} ->
          %{state | context: Map.put(state.context, :cognee, cognee_context)}

        {:error, reason} ->
          Logger.warning("Failed to load Cognee context: #{inspect(reason)}")
          state
      end

    state = log_event(state, :session_start)
    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, {:ok, state}, state}
  end

  def handle_call({:agent_command, command}, _from, state) do
    case process_agent_command(command, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:stop_session, _from, state) do
    state = log_event(state, :session_end)
    {:stop, :normal, :ok, state}
  end

  @impl true
  def handle_info({:tool_execution, tool_name, _args, _result}, state) do
    state = log_event(state, {:tool_result, tool_name})
    {:noreply, state}
  end

  # Private functions

  defp via_name(session_id) do
    {:via, Registry, {Homunculus.SessionRegistry, session_id, %{}}}
  end

  defp process_agent_command(command, state) do
    case Map.get(command, "type") do
      "tool_call" ->
        process_tool_call(command, state)

      "model_request" ->
        process_model_request(command, state)

      "memory_write" ->
        process_memory_write(command, state)

      other ->
        {:error, {:unknown_command_type, other}}
    end
  end

  defp process_tool_call(command, state) do
    tool_name = Map.get(command, "tool_name")
    args = Map.get(command, "args", %{})

    case Homunculus.McpBroker.authorize_tool_call(tool_name, args, %{}) do
      :ok ->
        case Homunculus.McpBroker.execute_tool_call(tool_name, args, state.workspace_root) do
          {:ok, result} ->
            state = log_event(state, {:tool_call, tool_name, result})
            {:ok, state}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp process_model_request(command, state) do
    model =
      case Map.get(command, "mode", "chat") do
        "coding" -> :coding
        "planning" -> :base
        _ -> state.model
      end

    state = %{state | model: model}
    state = log_event(state, {:model_request, model})
    {:ok, state}
  end

  defp process_memory_write(command, state) do
    memory_content = Map.get(command, "content", "")

    case Homunculus.BrainClient.ingest_memory(state.workspace_root, memory_content) do
      {:ok, _result} ->
        state = log_event(state, {:memory_write, byte_size(memory_content)})
        {:ok, state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp log_event(state, event) do
    entry = %{
      timestamp: DateTime.utc_now(),
      session_id: state.id,
      event: serialize_event(event)
    }

    new_journal = [entry | state.journal]
    new_state = %{state | journal: new_journal}

    persist_journal(new_state)
    new_state
  end

  defp serialize_event(:session_start), do: "session_start"
  defp serialize_event(:session_end), do: "session_end"
  defp serialize_event({:tool_call, name, _result}), do: %{type: "tool_call", tool: name}
  defp serialize_event({:tool_result, name}), do: %{type: "tool_result", tool: name}
  defp serialize_event({:model_request, model}), do: %{type: "model_request", model: model}
  defp serialize_event({:memory_write, size}), do: %{type: "memory_write", bytes: size}
  defp serialize_event(other), do: inspect(other)

  defp persist_journal(state) do
    journal_path = Path.join(state.workspace_root, ".session.#{state.id}.journal")

    journal_data =
      state.journal
      |> Enum.reverse()
      |> Enum.map(fn entry ->
        %{
          timestamp: DateTime.to_iso8601(entry.timestamp),
          session_id: entry.session_id,
          event: entry.event
        }
      end)

    case Jason.encode(journal_data, pretty: true) do
      {:ok, json} ->
        File.mkdir_p!(Path.dirname(journal_path))
        File.write(journal_path, json)

      {:error, _} ->
        Logger.warning("Failed to persist journal for session #{state.id}")
    end
  end
end
