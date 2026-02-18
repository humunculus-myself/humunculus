defmodule Homunculus.BrainClient do
  @moduledoc """
  Client for Cognee MCP integration for memory and context management.

  Connects to the Cognee knowledge graph server and provides:
  - Context queries for workspace-scoped knowledge
  - Memory ingestion for persisting workspace context
  - Feedback collection for self-improvement

  Each workspace gets a unique dataset ID derived from its path (SHA-256 hash).
  """

  use GenServer
  require Logger

  # Public API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Query Cognee for workspace context."
  def query_context(workspace_path) do
    dataset_id = hash_dataset_id(workspace_path)
    GenServer.call(__MODULE__, {:query, dataset_id})
  end

  @doc "Ingest memory content into Cognee for a workspace."
  def ingest_memory(workspace_path, memory_content) do
    dataset_id = hash_dataset_id(workspace_path)
    GenServer.call(__MODULE__, {:ingest, dataset_id, memory_content})
  end

  @doc "Send feedback to Cognee for self-improvement."
  def add_feedback(workspace_path, query_id, feedback) do
    dataset_id = hash_dataset_id(workspace_path)
    GenServer.call(__MODULE__, {:feedback, dataset_id, query_id, feedback})
  end

  @doc "Initialize workspace context in Cognee."
  def initialize(workspace_root) do
    GenServer.call(__MODULE__, {:initialize, workspace_root})
  end

  @doc "Generate a stable dataset ID from a workspace path using SHA-256."
  def hash_dataset_id(workspace_path) do
    :crypto.hash(:sha256, workspace_path)
    |> Base.encode16()
    |> String.slice(0..15)
    |> String.downcase()
  end

  # Callbacks

  @impl true
  def init(opts) do
    args = if is_map(opts), do: opts, else: %{}
    dataset_id = hash_dataset_id(Map.get(args, :workspace_path, "default"))
    cognee_url = Map.get(args, :cognee_url, "http://127.0.0.1:8000/mcp")

    {:ok,
     %{
       dataset_id: dataset_id,
       cognee_url: cognee_url,
       api_key: Map.get(args, :api_key, System.get_env("COGNEE_API_KEY"))
     }}
  end

  @impl true
  def handle_call({:query, dataset_id}, _from, state) do
    case query_cognee(dataset_id, state) do
      {:ok, results} ->
        context = build_context(results)
        {:reply, {:ok, context}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:ingest, dataset_id, memory_content}, _from, state) do
    case ingest_to_cognee(dataset_id, memory_content, state) do
      {:ok, result} ->
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:feedback, dataset_id, query_id, feedback}, _from, state) do
    case send_feedback_to_cognee(dataset_id, query_id, feedback, state) do
      {:ok, result} ->
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:initialize, workspace_root}, _from, state) do
    dataset_id = hash_dataset_id(workspace_root)
    Logger.info("Initializing workspace context: #{workspace_root} (dataset: #{dataset_id})")
    {:reply, :ok, %{state | dataset_id: dataset_id}}
  end

  def handle_call(:get_state, _from, state) do
    {:reply, {:ok, state}, state}
  end

  # Private functions

  defp build_context(results) when is_list(results) do
    %{
      memories:
        Enum.map(results, fn result ->
          %{
            content: result["content"],
            type: result["type"],
            relevance: result["relevance"]
          }
        end),
      graph_nodes: [],
      graph_edges: []
    }
  end

  defp build_context(results) when is_map(results) do
    %{
      memories:
        results
        |> Map.get("results", [])
        |> Enum.map(fn result ->
          %{
            content: result["content"],
            type: result["type"],
            relevance: result["relevance"]
          }
        end),
      graph_nodes: Map.get(results, "graph_nodes", []),
      graph_edges: Map.get(results, "graph_edges", [])
    }
  end

  defp build_context(_results) do
    %{memories: [], graph_nodes: [], graph_edges: []}
  end

  defp query_cognee(dataset_id, state) do
    url = "#{state.cognee_url}/search"

    case Req.get(url,
           headers: get_headers(state),
           params: [dataset_id: dataset_id],
           connect_options: [timeout: 5_000],
           receive_timeout: 10_000
         ) do
      {:ok, %{status: 200, body: body}} when is_map(body) ->
        {:ok, body}

      {:ok, %{status: 200, body: body}} when is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:error, :invalid_response}
        end

      {:ok, %{status: status}} ->
        {:error, "Cognee returned status #{status}"}

      {:error, %{reason: reason}} ->
        {:error, "Failed to connect to Cognee: #{inspect(reason)}"}

      {:error, reason} ->
        {:error, "Failed to connect to Cognee: #{inspect(reason)}"}
    end
  end

  defp ingest_to_cognee(dataset_id, memory_content, state) do
    url = "#{state.cognee_url}/ingest"

    case Req.post(url,
           json: %{
             "action" => "ingest",
             "dataset_id" => dataset_id,
             "content" => memory_content
           },
           headers: get_headers(state),
           connect_options: [timeout: 5_000],
           receive_timeout: 30_000
         ) do
      {:ok, %{status: status, body: body}} when status in 200..299 and is_map(body) ->
        {:ok, body}

      {:ok, %{status: status, body: body}} when status in 200..299 and is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, %{"status" => "ingested"}}
        end

      {:ok, %{status: status}} ->
        {:error, "Cognee returned status #{status}"}

      {:error, reason} ->
        {:error, "Failed to ingest to Cognee: #{inspect(reason)}"}
    end
  end

  defp send_feedback_to_cognee(dataset_id, query_id, feedback, state) do
    url = "#{state.cognee_url}/feedback"

    case Req.post(url,
           json: %{
             "action" => "feedback",
             "dataset_id" => dataset_id,
             "query_id" => query_id,
             "feedback" => feedback
           },
           headers: get_headers(state),
           connect_options: [timeout: 5_000],
           receive_timeout: 10_000
         ) do
      {:ok, %{status: status, body: body}} when status in 200..299 and is_map(body) ->
        {:ok, body}

      {:ok, %{status: status, body: body}} when status in 200..299 and is_binary(body) ->
        case Jason.decode(body) do
          {:ok, decoded} -> {:ok, decoded}
          {:error, _} -> {:ok, %{"status" => "feedback_sent"}}
        end

      {:ok, %{status: status}} ->
        {:error, "Cognee returned status #{status}"}

      {:error, reason} ->
        {:error, "Failed to send feedback to Cognee: #{inspect(reason)}"}
    end
  end

  defp get_headers(state) do
    case state.api_key do
      key when is_binary(key) and key != "" ->
        [{"authorization", "Bearer #{key}"}]

      _ ->
        []
    end
  end
end
