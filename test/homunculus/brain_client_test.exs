defmodule Homunculus.BrainClientTest do
  use ExUnit.Case, async: true

  alias Homunculus.BrainClient

  test "hash_dataset_id generates stable IDs" do
    id1 = BrainClient.hash_dataset_id("/home/norbu/workspace")
    id2 = BrainClient.hash_dataset_id("/home/norbu/workspace")

    assert id1 == id2
    assert is_binary(id1)
    assert String.length(id1) == 16
  end

  test "hash_dataset_id generates different IDs for different paths" do
    id1 = BrainClient.hash_dataset_id("/home/norbu/workspace1")
    id2 = BrainClient.hash_dataset_id("/home/norbu/workspace2")

    assert id1 != id2
  end

  test "hash_dataset_id returns lowercase hex" do
    id = BrainClient.hash_dataset_id("/some/path")
    assert id =~ ~r/^[0-9a-f]{16}$/
  end

  test "brain client has get_state call" do
    {:ok, state} = GenServer.call(BrainClient, :get_state)

    assert is_map(state)
    assert Map.has_key?(state, :dataset_id)
    assert Map.has_key?(state, :cognee_url)
  end
end
