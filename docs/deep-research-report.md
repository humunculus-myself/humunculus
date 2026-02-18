# Designing a Stable, Secure Elixir Reimplementation of OpenClaw with a Cognee-Centered Brain and MCP-First Tooling

## What to preserve from OpenClaw and what to fix

OpenClaw’s most transferable idea is that an “agent runtime” is infrastructure, not a chat wrapper: a persistent process that owns sessions, tool execution, configuration, and context. The **workspace** concept is central to that philosophy: the workspace is explicitly the agent’s home directory and the default working directory for file tools and “workspace context.” It is also meant to be treated like memory (private, durable, human-editable). citeturn4view2

A key nuance to preserve—but also to harden—is that in OpenClaw the workspace is **not** a sandbox boundary by default. The docs are explicit: tools resolve relative paths against the workspace, but absolute paths can still reach elsewhere on the host unless sandboxing is enabled. That gap between “organizational boundary” and “security boundary” is one of the reasons a security-first reimplementation should treat workspace constraints as **policy-enforced capabilities**, not conventions. citeturn4view2turn4view4

OpenClaw’s memory design is also worth preserving: “files as source of truth,” with daily logs (`memory/YYYY-MM-DD.md`) plus curated long-term memory (`MEMORY.md`) that is only loaded in the private main session (not group contexts). It also performs an automatic “pre-compaction memory flush” turn that nudges the model to write durable information before context compaction happens. This gives you transparency (Markdown you can read and version-control) and graceful degradation (even if search breaks, the text still exists). citeturn15view0

The other big win is extensibility. OpenClaw “skills” are intentionally low-friction: AgentSkills-compatible folders where each skill is primarily a `SKILL.md` file with YAML frontmatter and instructions. Skills load from bundled, user, and workspace locations with clear precedence rules; they can be gated at load-time by environment, config, and binary presence. This is a powerful pattern because it lets the system grow via content, not only via code. citeturn11view1

Where OpenClaw becomes a cautionary reference is stability under change—especially configuration and lifecycle operations. OpenClaw uses strict schema validation: unknown keys, malformed types, or invalid values can cause the Gateway to refuse to start, leaving only diagnostic commands available. This means a single bad edit (or version skew) can brick the runtime until repaired. citeturn15view2 A concrete failure mode reported by users: the `openclaw config set` command could overwrite the entire config with a minimal partial config if the snapshot load fails, losing existing settings. citeturn4view7 Another reported failure class is restart coupling: OpenClaw supports hot reload and restart modes, and uses config RPCs like `config.apply` (replace) and `config.patch` (merge patch), but “restart-required changes” can trigger restarts; there are also reports of restarts being triggered even when restart was intended to be disabled. citeturn5view0turn4view8

Finally, OpenClaw’s “power surface” materially raises the risk profile for real-world deployments. Public reporting and telemetry-based research describe repeated patterns of insecure deployments and exposed instances, motivating a design that assumes misconfiguration will occur and must fail closed by default. citeturn6view1turn6view0


## Reliability-first architectural posture in Elixir

An Elixir reimplementation is well-suited to this problem because the runtime model encourages “many small processes” with supervision and restart semantics that can turn partial failures into recoverable events, instead of whole-system crashes. Elixir supervisors exist to build supervision trees that provide fault-tolerance and define how applications start and shut down. citeturn19view0 GenServers are a standard way to encapsulate state and coordinate interactions in a concurrent, fault-tolerant system. citeturn19view1 Even basic Elixir guidance emphasizes that supervised processes improve introspection, resilience, and graceful shutdown behavior. citeturn19view2

For your goals (“way more stable” and “way more secure”), the most important architectural shift is to treat the runtime as **a set of isolated fault domains**. In practice, that means:  
- configuration changes should not be able to brick the control plane;  
- “skills/content” should not be able to crash the runtime;  
- tool execution should be isolated from the control plane and from each other;  
- remote interfaces should be safe even if exposed accidentally.

This is less about choosing Elixir per se and more about leaning into OTP patterns so that “agent died” becomes “a supervised worker crashed and restarted; state restored from durable journal; policy prevented unsafe action,” not “the system is wedged.” citeturn19view0turn19view2


## A Cognee-centered brain with a workspace-first source of truth

You described a “central brain, maybe cognee,” to better handle and share context. Cognee is explicitly positioned as an open-source knowledge engine that turns raw data into persistent AI memory by combining vector search, graph databases, and “self-improvement,” enabling both semantic retrieval and relationship-aware recall. citeturn16view0 It also provides a relatively clear mental model for ingestion and retrieval: `add` data, `cognify` to build a knowledge graph backed by embeddings, optionally `memify` to enrich relationships, then `search` (including graph-completion query modes). citeturn16view2turn16view0

A pragmatic synthesis that matches your preferences is:

- **Workspace remains the human-auditable source of truth** (Markdown instructions, project constraints, tool policies, and durable memory files), following the same core idea OpenClaw documents: the model “remembers” what gets written to disk. citeturn15view0turn4view2  
- **Cognee becomes the “brain index” and cross-workspace reasoning layer**: it ingests workspace artifacts (and optionally code, docs, tickets) into dataset-scoped graphs, enabling richer recall than “bag of chunks.” citeturn16view0turn16view2  
- **Context sharing becomes an explicit, audited operation**: you can share context across workspaces by sharing Cognee datasets (or by promoting selected memories from one workspace dataset to a shared dataset), rather than letting everything bleed together by default—addressing a problem repeatedly cited in “agent memory” systems (cross-project noise and provenance). citeturn15view0turn16view2

Critically, Cognee also fits your “MCP-first” integration desires: Cognee has publicly documented an MCP-compatible server approach, positioning it as a long-term memory service usable by MCP-ready clients. citeturn16view3 This enables an elegant boundary: your Elixir runtime can treat “brain operations” (index, query, provenance lookup, feedback capture) as MCP tool calls—making memory augmentation consistent with how you access other external capabilities. citeturn17view0turn16view3


## MCP as the central integration surface, with Elixir-native MCP infrastructure

You want MCP to be “way more central … to interface with other services safely.” MCP is explicitly designed as an open protocol using JSON-RPC 2.0 to connect hosts/clients/servers, where servers expose **resources, prompts, and tools**. The MCP spec also highlights that these capabilities introduce real security concerns (data privacy, tool safety, user consent) that implementers must address with robust authorization and clear control surfaces. citeturn17view0turn17view2

A realistic “MCP-first” agent runtime architecture separates the system into three planes:

- **Control plane (Elixir)**: sessions, policy evaluation, orchestration, audit logs, “what the agent is allowed to do,” and model routing.
- **Tool plane (MCP servers)**: filesystem access, git operations, web fetch/browse, DB queries, SaaS APIs—each as a separate MCP server (or a small set of servers), isolated and least-privileged.
- **Memory/brain plane (Cognee via MCP)**: indexing and retrieval as first-class MCP tools/resources.

This approach aligns with MCP’s “composable integrations” goal and makes it feasible to enforce consistent policy at one choke point: the Elixir control plane that authorizes/denies tool calls. citeturn17view0turn17view2

On the Elixir side, you do not need to implement MCP from scratch. There are active Elixir MCP implementations and SDKs that support MCP concepts (tools/resources/prompts) and transports. For example, `ex_mcp` is described as a complete Elixir implementation of MCP v2025-11-25, supporting stdio and HTTP/SSE transports. citeturn18view4 Hermes MCP (an Elixir SDK) similarly provides client and server implementations and shows how to register tools with schemas and serve MCP over streamable HTTP. citeturn18view5 Using one of these libraries (or a thin internal wrapper around them) is the fastest path toward your goal of making MCP the “central interface” while still benefiting from OTP supervision and telemetry.

Two MCP features matter disproportionately for secure tool boundaries:

- **Transport security expectations**: the MCP transport spec explicitly calls out that servers must validate `Origin` headers to prevent DNS rebinding attacks, should bind to localhost for local servers, and should implement authentication—because without those protections, local MCP servers can be reached indirectly by remote websites. citeturn18view0  
- **Authorization for remote servers**: MCP defines an OAuth 2.1–based authorization model for HTTP transports, where the MCP server acts as a resource server and the client acts as an OAuth client; the spec calls out token audience binding, confused deputy, and other security considerations. citeturn18view2turn18view1

Those are not “nice to have” in a system that can run code and touch files; they’re part of the minimum viable secure posture for any remotely reachable tool plane. citeturn18view0turn18view2


## Stability and configuration: designing for safe change instead of restarts

Your most direct pain point is that OpenClaw “often dies” when asked to change config. OpenClaw’s own docs explain why this happens frequently in practice: strict validation can prevent the gateway from booting when config diverges from schema, and hot reload plus restart-required changes can trigger lifecycle churn. citeturn15view2turn5view0 The bug reports make the impact concrete: `config set` overwriting the config on snapshot failure is catastrophic, and restart-control edge cases (SIGUSR1 restarts despite intended disablement) can destabilize sessions. citeturn4view7turn4view8turn11view2

For an Elixir reimplementation, the “core reliability move” is to treat configuration as a **transactional, versioned state machine**, not “a file the agent edits.”

A strong baseline design is:

- **Config is owned by a supervised Config service** (GenServer), not by ad-hoc file edits. The config file on disk is an *export format*, not the authoritative state. citeturn19view1turn19view0  
- **Every config change is staged, validated, and canaried**:
  - Stage: write to a new version record (e.g., `config.v123`), not overwrite `config.json`.
  - Validate: schema validation plus semantic validation (e.g., “this tool allowlist is consistent,” “this workspace path exists,” “this MCP server entry has auth configured”).
  - Canary: apply to a new “shadow” session or a subset of supervised children, run a health probe, then commit.
  - Commit: atomically update “active config version pointer.”
  - Rollback: if any post-apply health check fails, revert to the prior version automatically.
- **Runtime reconfiguration is done via supervised child restarts**, not process-wide restarts: because supervisors exist to restart individual children and keep the system alive. citeturn19view0turn19view2

If you still want “file-first” ergonomics like OpenClaw (hand-editable configs, includes, etc.), treat that as an input mechanism that produces staged config versions. In other words: allow file edits, but only “admit” them into the runtime after validation and a canary pass—never by directly booting from an unchecked file. This preserves OpenClaw’s flexibility (which is why people enjoy it) while removing the “one bad edit bricks the daemon” failure mode. citeturn15view2turn5view0

Separately, decouple config changes from live session state. OpenClaw’s Gateway is described as the WebSocket server coordinating channels, sessions, hooks, and more; it also supports in-process restarts via SIGUSR1 when authorized. citeturn11view2 In an OTP design, you can instead model each session as its own supervised process whose durable state lives in an append-only journal (events + tool results + summaries). That way, even if the config service restarts or a tool worker fails, sessions recover deterministically and continue. citeturn19view0turn19view2


## Security model: assume exposure, enforce least privilege, isolate tool execution

OpenClaw’s security documentation demonstrates that the ecosystem has converged on some baseline guardrails: auth is required by default (fail-closed), binding beyond loopback without auth is blocked, and sandboxing can run tool execution inside containers to reduce blast radius (with explicit caveats that it is not a perfect security boundary). citeturn4view10turn11view2turn4view4 Nevertheless, public reporting and incident research describe widespread insecure deployments and real attack traffic targeting exposed gateways. citeturn6view1turn4view11 The lesson for your project is not “be scared,” but “make unsafe states hard to reach.”

A security-first reimplementation should start from this threat model:

- **Prompt injection is assumed** (the agent will read adversarial content).
- **Protocol-level attacks are assumed** (attackers may bypass the “AI layer” and hit your control plane endpoints directly).
- **Misconfiguration is assumed** (people will expose ports; secrets will be set wrong).
- **Tool chaining risk is assumed** (safe-looking pieces can become dangerous when combined).

That maps naturally onto an MCP-first control plane, but only if you treat MCP servers and tools as potentially vulnerable.

A concrete example: the official Git MCP server implementation (`mcp-server-git`) had vulnerabilities (including unrestricted `git_init` behavior operating on arbitrary filesystem paths) that were serious enough that `git_init` was removed, according to a GitHub security advisory; NVD summarizes the underlying risk as creating repositories without validating the target location. citeturn7search17turn7search0 This is exactly the kind of “capability laundering” you want to prevent in your own system: a tool that seems scoped (“git operations”) becomes a filesystem capability escalation if path boundaries are weak. citeturn7search17turn7search0

To make MCP central *and* safer, enforce these constraints:

- **Single choke point authorization**: the Elixir control plane should be the only component allowed to call tools; UIs and channels call the control plane, never tool servers directly. This reduces the chance of “direct protocol attacks” against tool endpoints. citeturn4view11turn17view0  
- **Bind local by default**: follow MCP transport guidance—local services bind to `127.0.0.1`, not `0.0.0.0`, and validate `Origin` when using HTTP transports. citeturn18view0  
- **Strong auth for any non-local access**: adopt MCP’s OAuth 2.1-based authorization model for remote HTTP transports, or keep remote tool servers off-limits entirely and instead tunnel through an authenticated gateway. citeturn18view2turn18view1  
- **Filesystem access via explicit roots**: choose a filesystem MCP server (or implement your own) that enforces directory allowlists and supports the MCP “Roots” mechanism, where allowed directories are controlled dynamically by the client and replaced on roots changes. This enables per-workspace scoping without restarting servers. citeturn18view3turn17view0  
- **Tool metadata is untrusted unless verified**: MCP’s own spec warns that tool descriptions/annotations represent arbitrary code execution paths and should be treated with caution; user consent and control should be explicit in the host. citeturn17view0turn17view2

For actual code execution (tests, builds, scaffolding), you should isolate tool execution more strongly than “run it in the same VM as the control plane.” OpenClaw’s container sandboxing is a good baseline but is explicitly not perfect. citeturn4view4 If your security target is “safe enough to run as a long-lived daemon,” consider adding hardened isolation layers for the tool plane such as **gVisor** (a user-space “application kernel” designed to safely run untrusted workloads) or **Firecracker microVMs** (hardware-virtualization-based isolation intended for secure multi-tenant workloads). citeturn13search1turn13search12 If you mention these options in your design, the key is to treat them as interchangeable “executor backends” behind a single Elixir interface so developers can trade off security, cost, and latency without rewriting the agent. citeturn13search1turn13search12turn19view0

One more security-driven lesson from OpenClaw’s extension model: OpenClaw plugins run **in-process** with the Gateway and are therefore treated as trusted code; plugin tooling tries to reduce risk (registry-only install specs; dependency installs with `--ignore-scripts`), but the trust boundary is still “plugin can crash or compromise the gateway.” citeturn11view0turn11view3 For your reimplementation, an MCP-first posture suggests a different rule: treat all extensions as **out-of-process MCP servers** (or “capability providers”) and only trust the control plane. That preserves extensibility while dramatically improving fault isolation and sandboxability. citeturn17view0turn19view0

(When you refer to external organizations in your documentation or default configs, it’s also worth making the “trust model” explicit—e.g., tool servers from entity["company","Anthropic","claude developer"] or community registries are not automatically trusted simply because they are popular. The `mcp-server-git` CVEs are a useful case study.) citeturn7search17turn7search0


## A concrete MVP starting point for a coding-focused agent runtime

Your immediate need is “a good starting point that I can use for a coding agent to start working on this.” The fastest, least-regret MVP is a *vertical slice* that proves the core architecture and safety model with the smallest surface area.

The recommended MVP is: **one local coding workspace, one MCP broker, one memory brain, one agent loop, one safe executor**. Everything else (multi-channel messaging, voice, mobile nodes, live canvas) becomes follow-on work. This mirrors how OpenClaw itself documents the workspace as the unit of context and tool working directory, and keeps the scope anchored. citeturn4view2turn15view0

### MVP definition

A single “coding workspace agent” that can:

- read a repository under a workspace root,
- propose and apply changes to files with a diff view,
- run tests/build commands in a sandboxed executor,
- record durable memory into workspace Markdown (human-auditable),
- index and retrieve project context through Cognee (brain),
- use a cheap “base model” for routing/planning and a stronger “coding model” for code generation and review (model router).

This is consistent with the OpenClaw pattern of “Markdown source of truth + tool execution + memory indexing,” but with your key differences: OTP supervision, transactional config, MCP tool isolation, and stronger sandboxing by default. citeturn15view0turn19view0turn17view0turn18view3

### Minimal process architecture in Elixir

Use a supervision tree where each major fault domain is restartable independently:

- `ConfigService` (GenServer): owns validated config versions, emits change events. citeturn19view1turn19view0  
- `WorkspaceService` (GenServer): manages workspace roots, creates required files, enforces policy metadata (what tools are allowed, what executor backend is active). citeturn4view2turn19view1  
- `McpBroker` (Supervisor + per-server connection processes): maintains MCP client connections, retries, telemetry, and per-tool authorization checks. MCP is JSON-RPC 2.0–based and explicitly supports tools/resources/prompts; treat each MCP server connection as a supervised child. citeturn17view0turn19view0turn18view4turn18view5  
- `BrainClient` (GenServer): a Cognee MCP client wrapper for `index`, `query`, `feedback` operations; dataset-per-workspace is the default. citeturn16view0turn16view2turn16view3  
- `SessionSupervisor` (DynamicSupervisor): spawns a `SessionProcess` per active conversation/task. citeturn19view0turn19view2  
- `ExecutorPool` (Supervisor): runs “dangerous” operations (tests, builds) in the selected sandbox backend (container/gVisor/Firecracker). citeturn4view4turn13search1turn13search12  

This structure operationalizes your stability requirement: if a tool server hangs, the `McpBroker` restarts a single connection; if a session crashes, that session restarts without taking down the gateway; if config staging fails, it rolls back without bricking the daemon. citeturn19view0turn19view2turn18view0

### Workspace layout to adopt immediately

Adopt OpenClaw’s strongest workspace convention (because it’s proven usable) but make the policy explicit:

- `AGENTS.md`: operating instructions and “rules of the road” for the coding agent.
- `SOUL.md` / `USER.md`: optional persona and user preferences if you want the same ergonomics.
- `MEMORY.md` and `memory/YYYY-MM-DD.md`: durable memory files.
- `policy/`: your addition—machine-readable tool policy and approvals state.

OpenClaw documents these workspace files and the philosophy behind them; reusing the convention reduces cognitive overhead for anyone migrating workflows. citeturn4view2turn15view0

### MCP tool surface for the coding agent

Start with only three MCP servers (or tool groups):

- **Filesystem**: must be root-scoped to the workspace folder (or repo folder) and must reject operations outside allowed roots. Use Roots to update allowed directories per workspace dynamically. citeturn18view3turn17view0  
- **Git**: operations limited to an existing repo root; do not allow “init in arbitrary directory” patterns (a real-world failure mode in Git MCP implementations). citeturn7search17turn7search0  
- **Executor**: `run_tests`, `run_build`, `run_formatter`—implemented as an isolated MCP server (or a trusted in-VM Elixir tool that *delegates* execution to a sandbox backend). OpenClaw’s sandboxing model demonstrates the basic pattern (“tools in container, gateway on host”) and its limitations; your design should push that executor boundary further. citeturn4view4turn13search1turn13search12  

Make everything else opt-in later. This directly reduces your attack surface and the complexity that causes reliability regressions. citeturn17view0turn18view0

### Transactional configuration: spec to hand to a coding agent

Below is a concise spec you can paste into a coding agent as “implementation instructions.” It is intentionally contract-first.

```text
Goal: Implement a minimal Elixir OTP app for a coding workspace agent with MCP-first tool access and Cognee-backed memory.

Non-negotiables:
- No config edit can brick the daemon. Config must be staged + validated + rollbackable.
- All tool access goes through a single policy choke point.
- Filesystem access must be root-scoped (workspace/repo) and enforced technically, not by convention.
- Code execution must run in an isolated executor backend (container or stronger), not in the control plane process.

Deliverables:
1) OTP skeleton
- Application Supervisor starts:
  - ConfigService (GenServer)
  - WorkspaceService (GenServer)
  - McpBroker (Supervisor)
  - BrainClient (GenServer)
  - SessionSupervisor (DynamicSupervisor)
  - ExecutorPool (Supervisor)

2) ConfigService
- Stores config versions: active_version, staged_version.
- API:
  - stage_config(patch, base_version) -> {:ok, staged_version} | {:error, reason}
  - validate_config(staged_version) -> ok | {:error, errors}
  - apply_config(staged_version) -> ok | {:error, reason} (atomic switch + emit event)
  - rollback() -> ok
- Disk writes are atomic: write new file then rename; keep N old versions.

3) MCP integration
- Use an existing Elixir MCP library (ex_mcp or hermes_mcp).
- McpBroker:
  - maintain connections to: filesystem, git, executor, cognee (brain)
  - per-tool call authorization: authorize(tool_name, args, workspace_policy)
  - timeouts + retries + circuit breakers

4) WorkspaceService
- Creates/ensures workspace skeleton files: AGENTS.md, MEMORY.md, memory/YYYY-MM-DD.md
- Provides MCP Roots for the filesystem server equal to workspace root (or repo root)
- Enforces a "policy file" describing allowed tools and approval rules

5) BrainClient (Cognee MCP)
- For each workspace: dataset_id = hash(workspace_path)
- On session start:
  - query Cognee for context (graph completion)
  - return structured context bundle
- On session end:
  - ingest updates (memory files + optional code summaries) into Cognee

6) SessionProcess (per session)
- Implements agent loop:
  - build context (workspace files + Cognee recall + recent messages)
  - choose model via ModelRouter (cheap base vs coding model)
  - allow tool calls only via McpBroker (policy enforced)
  - persist an append-only session journal

Acceptance tests:
- Invalid config patch does not stop the daemon and does not overwrite active config.
- Filesystem tool rejects any path outside allowed roots.
- Executor runs `mix test` (or repo-specific tests) inside sandbox and returns output.
- If an MCP server crashes, the broker reconnects and the session continues or fails gracefully.
```

This spec is directly motivated by: OpenClaw’s documented config hot reload and strict validation (which can prevent boot), its config RPC semantics, and real-world bug reports where config operations caused destructive outcomes; plus MCP’s explicit security posture and roots-based boundary mechanisms. citeturn5view0turn15view2turn4view7turn17view0turn18view3turn18view0

### Model routing design for “cheap base + specialist coding”

Rather than picking a specific provider in the MVP, design a **ModelRouter** interface that routes by task type and risk level:

- “Cheap base” model: planning, summarization, classification, tool selection drafts.
- “Coding specialist” model: code edits, refactors, debugging, test failure triage.

You can mirror OpenClaw’s documented pattern where models are configured in a catalog/allowlist and referenced by `provider/model`, with primary and fallback models. citeturn15view2 This lets you plug in a coding-specialist stack later (including approaches inspired by products from entity["company","OpenAI","chatgpt developer"] or entity["company","Anthropic","claude developer"]) without redesigning the runtime. citeturn15view2

### Default hardening posture to bake into the MVP

Given how frequently insecure defaults appear in the OpenClaw ecosystem (exposed instances, insecure variants still deployed, and observed attack traffic), make “secure by default” non-optional:  
- bind all control plane interfaces to localhost unless an explicit “remote mode” is enabled; citeturn18view0turn11view2  
- require authentication tokens for any non-local control plane access and fail closed when missing; citeturn4view10turn6view0  
- block or heavily gate any tool that can exfiltrate secrets or run arbitrary shell commands; citeturn17view0turn4view11  
- use Roots-enforced filesystem boundaries from day one; citeturn18view3  
- treat tool servers as vulnerable components (CVE history demonstrates why) and keep them least-privileged and sandboxed. citeturn7search17turn7search0turn13search1turn13search12  

If you only implement one “security feature” beyond localhost+auth, make it **capability scoping**: every tool gets explicit roots, explicit environment, explicit network egress, explicit resource limits. This is how you prevent tool chaining from turning into capability laundering. citeturn18view3turn7search17turn7search0