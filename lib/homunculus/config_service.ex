defmodule Homunculus.ConfigService do
  @moduledoc """
  Transactional configuration service with staged validation and rollback capability.

  This GenServer manages config versions and ensures config changes cannot brick the daemon.
  All changes go through: stage -> validate -> apply, with rollback support.
  Keeps the last 10 versions on disk for recovery.
  """

  use GenServer
  require Logger

  @app_name :homunculus
  @max_versions 10

  # Public API

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get config content for a specific version, or the active version if nil."
  def get_config(version \\ nil) do
    GenServer.call(__MODULE__, {:get_config, version})
  end

  @doc "Stage a config patch against the current active version."
  def stage_config(patch) do
    GenServer.call(__MODULE__, {:stage_config, patch})
  end

  @doc "Validate a staged config version."
  def validate_config(version) do
    GenServer.call(__MODULE__, {:validate_config, version})
  end

  @doc "Apply a staged config version, making it the active config."
  def apply_config(version) do
    GenServer.call(__MODULE__, {:apply_config, version})
  end

  @doc "Rollback to the previous active version."
  def rollback do
    GenServer.call(__MODULE__, :rollback)
  end

  @doc "Get the current active version number."
  def get_active_version do
    GenServer.call(__MODULE__, :get_active_version)
  end

  @doc "Get the path to the active config file."
  def get_config_file_path do
    GenServer.call(__MODULE__, :get_config_file_path)
  end

  # Callbacks

  @impl true
  def init(_opts) do
    ensure_config_dir!()
    initial_version = load_active_version()
    {:ok, %{active_version: initial_version, staged_version: nil}}
  end

  @impl true
  def handle_call({:get_config, version}, _from, state) do
    target_version = version || state.active_version
    config_path = versioned_path(target_version)

    result =
      if File.exists?(config_path) do
        case config_path |> File.read!() |> Jason.decode() do
          {:ok, config} -> {:ok, config}
          {:error, _} -> {:error, :invalid_json}
        end
      else
        # No versioned file yet — return defaults
        {:ok, default_config(state.active_version)}
      end

    {:reply, result, state}
  end

  def handle_call({:stage_config, patch}, _from, state) do
    case do_stage_config(patch, state.active_version) do
      {:ok, staged_version} ->
        {:reply, {:ok, staged_version}, %{state | staged_version: staged_version}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:validate_config, version}, _from, state) do
    {:reply, do_validate_config(version), state}
  end

  def handle_call({:apply_config, version}, _from, state) do
    case do_apply_config(version) do
      :ok ->
        Logger.info("Configuration applied successfully: v#{version}")
        {:reply, :ok, %{state | active_version: version, staged_version: nil}}

      {:error, reason} ->
        Logger.error("Failed to apply configuration: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call(:rollback, _from, state) do
    if state.active_version <= 1 do
      {:reply, {:error, "Cannot rollback to version 0"}, state}
    else
      target = state.active_version - 1

      if File.exists?(versioned_path(target)) do
        case do_apply_config(target) do
          :ok ->
            Logger.info("Configuration rolled back to v#{target}")
            {:reply, :ok, %{state | active_version: target, staged_version: nil}}

          {:error, reason} ->
            Logger.error("Failed to rollback configuration: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end
      else
        {:reply, {:error, "Previous config version #{target} not found"}, state}
      end
    end
  end

  def handle_call(:get_active_version, _from, state) do
    {:reply, state.active_version, state}
  end

  def handle_call(:get_config_file_path, _from, state) do
    {:reply, config_file_path(), state}
  end

  # Private functions

  defp ensure_config_dir! do
    config_dir = Path.dirname(config_file_path())
    unless File.dir?(config_dir), do: File.mkdir_p!(config_dir)
  end

  defp config_file_path do
    Path.join([:code.priv_dir(@app_name), "config", "config.json"])
  end

  defp versioned_path(version) do
    config_file_path() <> ".v#{version}"
  end

  defp default_config(version) do
    %{
      "version" => version,
      "active" => true,
      "security" => %{
        "bind_to_localhost" => true,
        "require_auth" => true
      },
      "executor" => %{
        "backend" => "firecracker"
      },
      "models" => %{
        "base" => "openrouter/anthropic/claude-3.5-haiku",
        "coding" => "openrouter/anthropic/claude-3.5-sonnet"
      }
    }
  end

  defp load_active_version do
    config_path = config_file_path()

    if File.exists?(config_path) do
      case config_path |> File.read!() |> Jason.decode() do
        {:ok, config} -> config["version"] || 1
        {:error, _} -> 1
      end
    else
      1
    end
  end

  defp do_stage_config(patch, current_version) do
    new_version = current_version + 1

    try do
      # Load current config or use defaults
      base_config =
        if File.exists?(config_file_path()) do
          config_file_path() |> File.read!() |> Jason.decode!()
        else
          default_config(current_version)
        end

      # Deep merge the patch
      merged = deep_merge(base_config, patch)

      # Set version metadata
      config =
        merged
        |> Map.put("version", new_version)
        |> Map.put("staged", true)

      # Write staged version file
      staged_path = versioned_path(new_version)
      File.write!(staged_path, Jason.encode!(config, pretty: true))

      # Clean old versions
      clean_old_versions()

      {:ok, new_version}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  defp deep_merge(base, override) when is_map(base) and is_map(override) do
    Map.merge(base, override, fn _key, v1, v2 ->
      if is_map(v1) and is_map(v2) do
        deep_merge(v1, v2)
      else
        v2
      end
    end)
  end

  defp deep_merge(_base, override), do: override

  defp do_validate_config(version) do
    config_path = versioned_path(version)

    if not File.exists?(config_path) do
      {:error, ["Config version #{version} not found"]}
    else
      with {:ok, content} <- File.read(config_path),
           {:ok, config} <- decode_json(content),
           :ok <- validate_schema(config),
           :ok <- validate_semantic_constraints(config) do
        :ok
      end
    end
  end

  defp decode_json(content) do
    case Jason.decode(content) do
      {:ok, config} -> {:ok, config}
      {:error, _} -> {:error, ["Invalid JSON"]}
    end
  end

  defp validate_schema(config) do
    errors =
      []
      |> check(is_map(config), "Config must be a map")
      |> check(Map.has_key?(config, "version"), "Missing version")

    if errors == [], do: :ok, else: {:error, errors}
  end

  defp validate_semantic_constraints(config) do
    security = Map.get(config, "security", %{})
    executor = Map.get(config, "executor", %{})
    backend = Map.get(executor, "backend", "firecracker")
    valid_backends = ["firecracker", "none"]

    errors =
      []
      |> then(fn errs ->
        if Map.get(security, "bind_to_localhost", true) == false and
             Map.get(security, "require_auth", true) == false do
          ["Cannot bind to all interfaces without authentication" | errs]
        else
          errs
        end
      end)
      |> then(fn errs ->
        if backend not in valid_backends do
          ["Invalid executor backend: #{backend}" | errs]
        else
          errs
        end
      end)

    if errors == [], do: :ok, else: {:error, Enum.reverse(errors)}
  end

  defp check(errors, true, _message), do: errors
  defp check(errors, false, message), do: [message | errors]

  defp do_apply_config(version) do
    staged_path = versioned_path(version)

    if not File.exists?(staged_path) do
      {:error, "Config version #{version} not found"}
    else
      # Atomic write: copy staged to temp, then rename to active
      active_path = config_file_path()
      temp_path = active_path <> ".tmp"

      try do
        # Read staged config and mark as active
        config =
          staged_path
          |> File.read!()
          |> Jason.decode!()
          |> Map.put("staged", false)
          |> Map.put("active", true)

        File.write!(temp_path, Jason.encode!(config, pretty: true))
        File.rename!(temp_path, active_path)
        :ok
      rescue
        e ->
          if File.exists?(temp_path), do: File.rm(temp_path)
          {:error, Exception.message(e)}
      end
    end
  end

  defp clean_old_versions do
    config_dir = Path.dirname(config_file_path())
    pattern = Path.join(config_dir, "config.json.v*")

    pattern
    |> Path.wildcard()
    |> Enum.sort_by(fn path ->
      path
      |> Path.basename()
      |> String.replace_prefix("config.json.v", "")
      |> String.to_integer()
    end)
    |> Enum.drop(-@max_versions)
    |> Enum.each(&File.rm/1)
  end
end
