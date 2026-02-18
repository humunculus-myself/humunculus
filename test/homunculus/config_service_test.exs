defmodule Homunculus.ConfigServiceTest do
  use ExUnit.Case, async: false

  alias Homunculus.ConfigService

  setup do
    current_version = ConfigService.get_active_version()
    config_dir = Path.dirname(ConfigService.get_config_file_path())
    File.mkdir_p!(config_dir)

    on_exit(fn ->
      Path.join(config_dir, "config.json.v*")
      |> Path.wildcard()
      |> Enum.each(&File.rm/1)
    end)

    {:ok, base_version: current_version}
  end

  test "get_active_version returns an integer" do
    version = ConfigService.get_active_version()
    assert is_integer(version)
    assert version >= 1
  end

  test "staging a config patch increments version", %{base_version: base} do
    patch = %{"executor" => %{"backend" => "firecracker"}}
    {:ok, new_version} = ConfigService.stage_config(patch)
    assert new_version > base
  end

  test "validating a staged config returns ok" do
    patch = %{"security" => %{"bind_to_localhost" => true, "require_auth" => true}}
    {:ok, version} = ConfigService.stage_config(patch)
    assert :ok = ConfigService.validate_config(version)
  end

  test "validating a non-existent version returns error" do
    assert {:error, _} = ConfigService.validate_config(99999)
  end

  test "applying a staged config makes it active" do
    patch = %{"executor" => %{"backend" => "firecracker"}}
    {:ok, version} = ConfigService.stage_config(patch)
    :ok = ConfigService.apply_config(version)
    assert ConfigService.get_active_version() == version
  end

  test "get_config returns applied config" do
    patch = %{"executor" => %{"backend" => "none"}}
    {:ok, version} = ConfigService.stage_config(patch)
    :ok = ConfigService.apply_config(version)

    {:ok, config} = ConfigService.get_config()
    assert config["executor"]["backend"] == "none"
    assert config["version"] == version
  end

  test "get_config_file_path returns a path" do
    path = ConfigService.get_config_file_path()
    assert is_binary(path)
    assert String.ends_with?(path, "config.json")
  end

  test "deep merge preserves nested keys" do
    patch1 = %{"security" => %{"bind_to_localhost" => true, "require_auth" => true}}
    {:ok, v1} = ConfigService.stage_config(patch1)
    :ok = ConfigService.apply_config(v1)

    patch2 = %{"security" => %{"bind_to_localhost" => false}}
    {:ok, v2} = ConfigService.stage_config(patch2)
    :ok = ConfigService.apply_config(v2)

    {:ok, config} = ConfigService.get_config()
    assert config["security"]["bind_to_localhost"] == false
    assert config["security"]["require_auth"] == true
  end

  test "semantic validation rejects bad security config" do
    patch = %{"security" => %{"bind_to_localhost" => false, "require_auth" => false}}
    {:ok, version} = ConfigService.stage_config(patch)

    assert {:error, errors} = ConfigService.validate_config(version)
    assert is_list(errors)
    assert Enum.any?(errors, &String.contains?(&1, "authentication"))
  end

  test "semantic validation rejects invalid executor backend" do
    patch = %{"executor" => %{"backend" => "invalid_backend"}}
    {:ok, version} = ConfigService.stage_config(patch)

    assert {:error, errors} = ConfigService.validate_config(version)
    assert is_list(errors)
    assert Enum.any?(errors, &String.contains?(&1, "Invalid executor backend"))
  end
end
