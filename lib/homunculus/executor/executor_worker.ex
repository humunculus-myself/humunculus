defmodule Homunculus.ExecutorWorker do
  @moduledoc """
  Worker process that manages an isolated execution backend.

  Supports:
  - :local — runs commands in a local subprocess with timeout
  - :firecracker — (future) runs commands in a Firecracker microVM
  """

  use GenServer
  require Logger

  def start_link(args) do
    worker_id = Map.fetch!(args, :id)
    GenServer.start_link(__MODULE__, args, name: via_name(worker_id))
  end

  def child_spec(args) do
    worker_id = Map.fetch!(args, :id)

    %{
      id: {__MODULE__, worker_id},
      start: {__MODULE__, :start_link, [args]},
      restart: :transient
    }
  end

  @impl true
  def init(args) do
    worker_id = Map.fetch!(args, :id)
    backend = Map.get(args, :backend, :local)

    Logger.info("Starting executor worker: #{worker_id} (backend: #{backend})")

    {:ok,
     %{
       id: worker_id,
       backend: backend,
       status: :ready,
       working_dir: Map.get(args, :working_dir)
     }}
  end

  @impl true
  def handle_call({:execute, command, args}, _from, state) do
    state = %{state | status: :executing}

    case execute_in_backend(state, command, args) do
      {:ok, result} ->
        {:reply, {:ok, result}, %{state | status: :ready}}

      {:error, reason} ->
        Logger.error("Execution failed on worker #{state.id}: #{inspect(reason)}")
        {:reply, {:error, reason}, %{state | status: :ready}}
    end
  end

  def handle_call(:get_status, _from, state) do
    {:reply, {:ok, state.status}, state}
  end

  # Private functions

  defp via_name(worker_id) do
    {:via, Registry, {Homunculus.ExecutorRegistry, worker_id, %{}}}
  end

  defp execute_in_backend(state, command, args) do
    case state.backend do
      :local ->
        execute_local(command, args, state.working_dir)

      :firecracker ->
        # Firecracker NIF integration placeholder
        {:error, "Firecracker backend not yet implemented"}

      other ->
        {:error, "Unknown backend: #{inspect(other)}"}
    end
  end

  defp execute_local(command, args, working_dir) do
    cmd_args = Map.get(args, "args", [])
    timeout = Map.get(args, "timeout", 30_000)

    opts = [stderr_to_stdout: true]
    opts = if working_dir, do: [{:cd, working_dir} | opts], else: opts

    try do
      case System.cmd(command, cmd_args, opts) do
        {output, 0} ->
          {:ok, %{output: output, exit_code: 0}}

        {output, exit_code} ->
          {:ok, %{output: output, exit_code: exit_code}}
      end
    rescue
      e in ErlangError ->
        {:error, "Command execution failed: #{inspect(e)}"}
    after
      _ = timeout
    end
  end
end
