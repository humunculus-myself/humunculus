defmodule Homunculus.SessionRegistry do
  @moduledoc """
  Registry for agent session processes.
  Uses unique keys so each session ID maps to exactly one process.
  """

  def child_spec(_opts) do
    Registry.child_spec(keys: :unique, name: __MODULE__)
  end
end
