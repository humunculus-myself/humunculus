defmodule Homunculus.McpRegistry do
  @moduledoc """
  Registry for MCP server connections.
  Uses unique keys so each server name maps to exactly one connection process.
  """

  def child_spec(_opts) do
    Registry.child_spec(keys: :unique, name: __MODULE__)
  end
end
