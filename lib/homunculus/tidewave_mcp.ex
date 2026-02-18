defmodule Homunculus.TidewaveMCP do
  @moduledoc """
  Client for interacting with the Tidewave MCP server.

  This module provides functions to communicate with the MCP server at the configured endpoint.
  Uses Req for HTTP requests with the :req dependency.
  """

  @behaviour Homunculus.TidewaveMCPBehaviour

  @type request_id :: non_neg_integer()
  @type message :: map()
  @type response :: {:ok, map()} | {:error, any()}

  @doc """
  Gets the base URL of the Tidewave MCP server.
  """
  @spec base_url() :: String.t()
  def base_url do
    Application.get_env(:homunculus, :tidewave_mcp)[:base_url]
  end

  @doc """
  Sends a request to the Tidewave MCP server.
  """
  @spec send_request(message :: map()) :: response()
  def send_request(request_message) do
    url = base_url()

    Req.post(url,
      json: request_message,
      headers: %{
        "Content-Type" => "application/json",
        "Accept" => "application/json"
      },
      retry: 3,
      recv_timeout: 5000
    )
    |> case do
      {:ok, %Req.Response{status: status, body: body}} when status in 200..299 ->
        {:ok, body}

      {:ok, %Req.Response{body: body}} ->
        {:error, body}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Creates a JSON-RPC request message.
  """
  @spec create_request(method :: String.t(), params :: map(), id :: request_id()) :: map()
  def create_request(method, params, id \\ generate_request_id()) do
    %{
      jsonrpc: "2.0",
      id: id,
      method: method,
      params: params
    }
  end

  @doc """
  Generates a unique request ID.
  """
  @spec generate_request_id() :: request_id()
  def generate_request_id, do: System.unique_integer([:positive, :monotonic])

  @doc """
  Gets the current request ID from the system.
  """
  @spec get_request_id() :: request_id()
  def get_request_id do
    Process.get(:tidewave_mcp_request_id, generate_request_id())
  end

  @doc """
  Sets a request ID for the current process.
  """
  @spec set_request_id(request_id()) :: request_id()
  def set_request_id(id) do
    Process.put(:tidewave_mcp_request_id, id)
    id
  end

  @doc """
  Sends a JSON-RPC notification (no response expected).
  """
  @spec send_notification(method :: String.t(), params :: map()) :: :ok | {:error, any()}
  def send_notification(method, params) do
    url = base_url()

    with {:ok, _response} <-
           Req.post(url,
             json: %{
               jsonrpc: "2.0",
               method: method,
               params: params
             },
             headers: %{
               "Content-Type" => "application/json",
               "Accept" => "application/json"
             },
             recv_timeout: 5000
           ) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end
end
