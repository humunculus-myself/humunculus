# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Homunculus is an Elixir/Phoenix agent runtime that combines a Phoenix web application (Ash + AshAuthentication) with a dedicated OTP-based agent execution framework. It uses MCP (Model Context Protocol) as the primary tool integration layer and Cognee for semantic memory/knowledge graph.

## Common Commands

```bash
mix setup                # Full setup: deps, ash setup, assets, seed
mix phx.server           # Start dev server on localhost:4000
iex -S mix phx.server    # Start with interactive shell
mix test                 # Run all tests (runs ash.setup --quiet first)
mix test test/path/file_test.exs       # Run a single test file
mix test test/path/file_test.exs:42    # Run a single test at line
mix format               # Format all code
mix precommit            # compile --warnings-as-errors + deps.unlock --unused + format + test
mix ecto.setup           # Create DB + migrate + seed
mix ecto.reset           # Drop + recreate DB
mix assets.build         # Build CSS + JS
bash scripts/build_nif.sh  # Build Firecracker Rust NIF
```

## Architecture

### Module Namespaces

- **`Homunculus`** — Core modules: OTP agent runtime (GenServers, DynamicSupervisors, MCP broker, sessions, executors), Ash domains, accounts
- **`HomunculusWeb`** — Phoenix web layer: endpoint, router, controllers, LiveView components

### Supervision Tree (`Homunculus.Application`)

```
Application Supervisor (one_for_one)
├── Telemetry.Metrics
├── Homunculus.ConfigService      — Versioned config with staged validation & rollback
├── Homunculus.WorkspaceService   — Workspace file structure & policy enforcement
├── Homunculus.McpBroker          — DynamicSupervisor for MCP server connections
├── Homunculus.BrainClient        — Cognee knowledge graph integration
├── Homunculus.SessionSupervisor  — DynamicSupervisor for agent sessions
├── Homunculus.ExecutorPool       — DynamicSupervisor for Firecracker microVM workers
├── PubSub
├── Finch (HTTP client)
├── Oban (job queue)
└── HomunculusWeb.Endpoint
```

### Key Runtime Components (under `lib/homunculus/`)

- **ConfigService** — Transactional config management with versioning (v1, v2...), staged validation, and auto-rollback. Keeps last 10 versions.
- **WorkspaceService** — Creates workspace structure (AGENTS.md, MEMORY.md, memory/, policy/policy.yaml) and enforces file access policies.
- **McpBroker** — Manages connections to MCP servers (filesystem, git, executor, brain). All tool calls go through `authorize_tool_call/3` then `execute_tool_call/3`.
- **BrainClient** — Cognee MCP client at `http://127.0.0.1:8000/mcp`. Uses SHA-256 hash of workspace path as dataset ID. Auth via `COGNEE_API_KEY` env var.
- **SessionSupervisor/SessionProcess** — Dynamic agent sessions with append-only journal. Sessions handle tool_call, model_request, and memory_write commands.
- **ExecutorPool/ExecutorWorker** — Firecracker microVM workers with 30s execution timeout.

### Web Layer (under `lib/homunculus_web/`)

Phoenix 1.8 with Ash 3.0 resources. AshAuthentication handles sign-in/up with magic links and password reset. Dev-only routes include LiveDashboard (`/dev/dashboard`) and Oban UI (`/oban`).

### Tidewave MCP (`lib/homunculus/tidewave_mcp.ex`)

Dev-only MCP server integration. Sends JSON-RPC 2.0 requests to the Tidewave endpoint configured in `config/dev.exs`.

## Configuration

- **config/dev.exs** — PostgreSQL on localhost (`homunculus_dev`), Tidewave MCP URL, code reloading
- **config/test.exs** — Oban manual mode, SQL Sandbox, `homunculus_test` DB
- **config/runtime.exs** — `DATABASE_URL`, `PORT`, `PHX_SERVER` env vars

## Testing Patterns

- GenServer tests call processes directly via `GenServer.call(pid, ...)`
- File-based tests use `on_exit/1` callbacks for cleanup
- Oban runs in manual mode during tests (no background jobs)
- Test DB uses Ecto SQL Sandbox
