defmodule Homunculus.ExecutorPool do
  @moduledoc """
  Dynamic supervisor for managing isolated executor workers.

  Workers can use different backends (Firecracker microVMs, local process, etc.)
  for sandboxed code execution.
  """

  use DynamicSupervisor
  require Logger

  def start_link(opts) do
    DynamicSupervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  @doc "Start a new executor worker."
  def start_worker(worker_id, opts \\ %{}) do
    args = Map.merge(%{id: worker_id, backend: :local}, opts)
    DynamicSupervisor.start_child(__MODULE__, {Homunculus.ExecutorWorker, args})
  end

  @doc "Execute a command on a specific worker."
  def execute_command(worker_id, command, args \\ %{}) do
    case Registry.lookup(Homunculus.ExecutorRegistry, worker_id) do
      [{pid, _}] ->
        GenServer.call(pid, {:execute, command, args}, 35_000)

      [] ->
        {:error, :worker_not_found}
    end
  end

  @doc "List all active workers."
  def list_workers do
    Homunculus.ExecutorRegistry
    |> Registry.select([{{:"$1", :"$2", :"$3"}, [], [{{:"$1", :"$2", :"$3"}}]}])
    |> Enum.map(fn {worker_id, pid, meta} ->
      %{id: worker_id, pid: pid, backend: meta[:backend], status: :active}
    end)
  end

  @doc "Stop a specific worker."
  def stop_worker(worker_id) do
    case Registry.lookup(Homunculus.ExecutorRegistry, worker_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :worker_not_found}
    end
  end
end
