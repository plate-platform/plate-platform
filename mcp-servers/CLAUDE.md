# mcp-servers/ — Plate Platform MCP Servers

Python MCP (Model Context Protocol) servers that expose the platform's APIs as LLM-callable tools.

> **Read the umbrella [CLAUDE.md](../CLAUDE.md) first** — it documents the AI architecture and how these servers are consumed.

## Servers

Each is its own git submodule:

| Directory | Server | Wraps | SSE Port |
|---|---|---|---|
| `plate-workloads-mcp/` | Workloads tools | `apis/workloads/` (:8088) | 8092 |
| `plate-origin-mcp/` | Origin tools | `apis/origin/` (:8081) | 8093 |
| `plate-assure-mcp/` | Assure tools | `apis/assure/` (:8085) | 8094 |

Total: ~71 tools across all three.

## Two transports — same tool list

- **stdio** (default) — invoked on-demand by Claude Desktop, VS Code Copilot, Cline.
- **SSE** (`MCP_TRANSPORT=sse MCP_PORT=...`) — long-running, consumed by `apis/ai-chat-api/` at boot.

The AI Chat API loads its entire tool catalogue from these servers via SSE. **There are no hardcoded tool definitions in the AI Chat API** — if MCP servers don't start, chat requests return 503.

## Run a server

```bash
cd mcp-servers/plate-workloads-mcp
python3 -m venv .venv && source .venv/bin/activate
pip install -e .
cp .env.example .env  # set PLATE_WORKLOADS_API_URL etc.

# stdio mode (default — for desktop clients)
python -m plate_workloads_mcp.server

# SSE mode (for AI Chat API + debugging)
MCP_TRANSPORT=sse MCP_PORT=8092 python -m plate_workloads_mcp.server
```

Or from the umbrella: `make dev-mcp` (starts all three in SSE mode).

## Critical rules

1. **Tool schemas are a public contract** — they're consumed by Claude Desktop, the AI Chat API, and other MCP clients. Renaming a tool or parameter is a breaking change.
2. **stdio + stdout** — `print()` to stdout corrupts the JSON-RPC stream. Logging must go to stderr.
3. **Single source of truth** — if a tool's behavior changes here, both transports change. Don't fork tool definitions per transport.

## Subagent for code review

For reviews touching code in any of these three submodules, prefer the `mcp-reviewer` subagent — it knows the schema contract, transport rules, and cross-service alignment requirements.

## Submodule workflow

Each MCP server is its own submodule. To commit:

```
/submodule-commit mcp-servers/plate-workloads-mcp "<message>"
```
