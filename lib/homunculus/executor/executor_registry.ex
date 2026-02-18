defmodule Homunculus.ExecutorRegistry do
  @moduledoc """
  Registry for executor worker processes.
  Uses unique keys so each worker ID maps to exactly one process.
  """

  def child_spec(_opts) do
    Registry.child_spec(keys: :unique, name: __MODULE__)
  end
end
