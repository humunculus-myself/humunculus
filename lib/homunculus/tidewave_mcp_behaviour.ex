defmodule Homunculus.TidewaveMCPBehaviour do
  @moduledoc """
  Behaviour definition for the Tidewave MCP client.

  This module defines the contract that any implementation of the Tidewave MCP client must follow.
  """

  @typedoc """
  A unique identifier for requests.
  """
  @type request_id :: non_neg_integer()

  @typedoc """
  A message that will be sent to the MCP server.
  """
  @type message :: map()

  @typedoc """
  The response received from the MCP server.
  """
  @type response :: {:ok, map()} | {:error, any()}

  @callback base_url() :: String.t()

  @callback send_request(message :: map()) :: response()

  @callback create_request(method :: String.t(), params :: map(), id :: request_id()) :: map()

  @callback generate_request_id() :: request_id()

  @callback get_request_id() :: request_id()

  @callback set_request_id(request_id()) :: request_id()

  @callback send_notification(method :: String.t(), params :: map()) :: :ok | {:error, any()}
end
