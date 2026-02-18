defmodule Homunculus.TidewaveMCPTest do
  use ExUnit.Case, async: true

  alias Homunculus.TidewaveMCP

  describe "create_request/3" do
    test "creates a JSON-RPC request with all required fields" do
      params = %{"param1" => "value1"}
      request = TidewaveMCP.create_request("test_method", params, 123)

      assert request.jsonrpc == "2.0"
      assert request.id == 123
      assert request.method == "test_method"
      assert request.params == params
    end

    test "generates a unique request ID when not provided" do
      request1 = TidewaveMCP.create_request("test_method", %{})
      request2 = TidewaveMCP.create_request("test_method", %{})

      assert is_integer(request1.id)
      assert is_integer(request2.id)
      assert request1.id != request2.id
    end
  end

  describe "generate_request_id/0" do
    test "generates unique request IDs" do
      id1 = TidewaveMCP.generate_request_id()
      id2 = TidewaveMCP.generate_request_id()

      assert is_integer(id1)
      assert is_integer(id2)
      assert id1 != id2
    end
  end

  describe "get_request_id/0 and set_request_id/1" do
    test "gets and sets request IDs" do
      new_id = TidewaveMCP.set_request_id(456)
      assert new_id == 456

      retrieved_id = TidewaveMCP.get_request_id()
      assert retrieved_id == 456
    end
  end
end
