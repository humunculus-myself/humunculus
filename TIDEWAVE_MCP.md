# Tidewave MCP Server Integration

This project includes integration with the Tidewave MCP (Model Context Protocol) server.

**⚠️ Note: This integration is development-only and should NOT be used in production environments.**

## Configuration

The MCP server endpoint is configured ONLY in development:

- **Development**: `config/dev.exs`
  - Default URL: `http://localhost:4000/tidewave/mcp`

The configuration is NOT included in test, production, or other environments.

## Usage

### Getting the Base URL

```elixir
alias Homunculus.TidewaveMCP

url = Homunculus.TidewaveMCP.base_url()
# => "http://localhost:4000/tidewave/mcp"
```

### Creating JSON-RPC Requests

```elixir
# Create a request with a custom ID
request = Homunculus.TidewaveMCP.create_request(
  "your_method",
  %{"param1" => "value1"},
  123
)

# Or let it auto-generate a unique ID
request = Homunculus.TidewaveMCP.create_request("your_method", %{})
```

### Sending Requests

```elixir
response = Homunculus.TidewaveMCP.send_request(request)

case response do
  {:ok, data} ->
    # Handle successful response
    IO.inspect(data)

  {:error, reason} ->
    # Handle error
    IO.inspect(reason)
end
```

### Request ID Management

```elixir
# Get current request ID
current_id = Homunculus.TidewaveMCP.get_request_id()

# Set a custom request ID for a process
Homunculus.TidewaveMCP.set_request_id(456)

# Generate a new unique ID
new_id = Homunculus.TidewaveMCP.generate_request_id()
```

### Sending Notifications

```elixir
# Send a notification (no response expected)
:ok = Homunculus.TidewaveMCP.send_notification(
  "notification_method",
  %{"event" => "data"}
)
```

## Environment Variable

You can override the default MCP server URL by setting the environment variable:

```bash
export TIDEWAVE_MCP_BASE_URL="https://your-mcp-server.com/mcp"
```

## Dependencies

The integration uses the `:req` HTTP client, which is already included in this project.
