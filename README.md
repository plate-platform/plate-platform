# Plate Platform

Cloud-native platform engineering solution:
- **Micro-frontends** (Vue 3 + Vite + Module Federation)
- **Go microservices** for backend APIs
- **Python MCP servers** for LLM/AI assistant integration
- **Kubernetes infrastructure** managed via Crossplane and ArgoCD (GitOps)

This is the **umbrella repo** — each component lives in its own repo and is included here as a git submodule.

---

## Repository layout

```
plate-platform/
├── plate-mfe/              → plate-platform/plate-mfe       (Vue MFE umbrella)
│   ├── shell/              → plate-platform/shell
│   ├── origin-mfe/         → plate-platform/origin-mfe
│   ├── workloads-mfe/      → plate-platform/workloads-mfe
│   ├── assure-mfe/         → plate-platform/assure-mfe
│   ├── flows-mfe/          → plate-platform/flows-mfe
│   ├── plateai-mfe/        → plate-platform/plateai-mfe
│   ├── agents-mfe/         → plate-platform/agents-mfe
│   └── chat-mfe/           → plate-platform/chat-mfe
├── apis/                   → plate-platform/plate-apis      (backend services umbrella)
│   ├── assure/             → plate-platform/assure-api
│   ├── flows/              → plate-platform/flows-api
│   ├── origin/             → plate-platform/origin-api
│   ├── plate-auth/         → plate-platform/plate-auth-common
│   ├── workloads/          → plate-platform/workloads-api
│   └── ai-chat-api/        → plate-platform/ai-chat-api     (Hono + Vercel AI SDK)
└── mcp-servers/
    ├── plate-assure-mcp/   → plate-platform/plate-assure-mcp
    ├── plate-origin-mcp/   → plate-platform/plate-origin-mcp
    └── plate-workloads-mcp/→ plate-platform/plate-workloads-mcp
```

Local-only directories (`agents/`, `authentik-bootstrap/`, `bootstrap-plate/`, `infra/`) are not tracked by this umbrella repo — they are managed separately.

---

## Prerequisites

| Tool | Version | Purpose |
|---|---|---|
| Git | 2.30+ | with submodule support |
| Node.js | 20+ | MFEs and AI Chat API |
| Go | 1.23+ | backend services |
| Python | 3.11+ | MCP servers |
| Docker Desktop | latest | local Kubernetes |
| kubectl | 1.28+ | cluster management |
| Helm | 3.12+ | chart templating |
| Ollama | latest | local LLM runtime (optional) |

---

## Clone with all submodules

```bash
# Clone with submodules in one shot
git clone --recurse-submodules git@github.com:plate-platform/plate-platform.git
cd plate-platform

# OR if already cloned without submodules
git submodule update --init --recursive
```

Later, to pull latest in everything:

```bash
git pull
git submodule update --init --recursive --remote
```

---

## Service ports

### MFEs (local dev)

| Service       | Port | URL                   |
|---------------|------|-----------------------|
| Shell (host)  | 3000 | http://localhost:3000 |
| Origin MFE    | 3001 | http://localhost:3001 |
| Workloads MFE | 3002 | http://localhost:3002 |
| Assure MFE    | 3003 | http://localhost:3003 |
| Flows MFE     | 3004 | http://localhost:3004 |
| PlateAI MFE   | 3005 | http://localhost:3005 |
| Chat MFE      | 3006 | http://localhost:3006 |
| AI Chat API   | 3010 | http://localhost:3010 |

### APIs (local dev)

| Service       | Port | URL                   |
|---------------|------|-----------------------|
| Origin API    | 8081 | http://localhost:8081 |
| Workloads API | 8088 | http://localhost:8088 |
| Assure API    | 8085 | http://localhost:8085 |
| Flows API     | 8086 | http://localhost:8086 |

### MCP Servers (SSE mode)

| Service        | Port | URL                      |
|----------------|------|--------------------------|
| Workloads MCP  | 8092 | http://localhost:8092/sse |
| Origin MCP     | 8093 | http://localhost:8093/sse |
| Assure MCP     | 8094 | http://localhost:8094/sse |

---

## Local setup

### 1. Frontend

```bash
cd plate-mfe

# Install all MFE dependencies
bash scripts/install-all.sh

# Start all MFEs concurrently (logs to logs/*.log)
bash scripts/dev-all.sh

# Or run a single MFE
cd shell && npm run dev

# Stop all
bash scripts/stop-all.sh
```

### 2. Backend APIs

Each Go service follows the same pattern. Example for workloads:

```bash
cd apis/workloads
go build -o workloads
./workloads serve                # default port from config.yaml
./workloads serve -p 8088        # override port
```

Repeat for `assure`, `flows`, `origin`. See each service's `config.yaml` for configuration options.

### 3. AI Chat API

The AI chat backend powers the chat-mfe UI and talks to the MCP servers.

```bash
cd apis/ai-chat-api
cp .env.example .env
# Edit .env — set at least ONE of:
#   ANTHROPIC_API_KEY        (Claude via Anthropic)
#   GOOGLE_GENERATIVE_AI_API_KEY or GEMINI_API_KEY  (Gemini via Google)
#   (or run Ollama locally for local inference)

npm install
npx tsx src/index.ts          # starts on :3010
```

**Environment variables:**

| Key | Required | Default | Purpose |
|---|---|---|---|
| `ANTHROPIC_API_KEY` | optional | — | Claude models |
| `GEMINI_API_KEY` | optional | — | Gemini models (also reads `GOOGLE_GENERATIVE_AI_API_KEY`) |
| `OLLAMA_BASE_URL` | optional | `http://localhost:11434/v1` | Local Ollama |
| `OLLAMA_MODEL` | optional | `gemma3:4b` | Default local model |
| `MCP_WORKLOADS_URL` | optional | `http://localhost:8092/sse` | Workloads MCP SSE endpoint |
| `MCP_ORIGIN_URL` | optional | `http://localhost:8093/sse` | Origin MCP SSE endpoint |
| `MCP_ASSURE_URL` | optional | `http://localhost:8094/sse` | Assure MCP SSE endpoint |
| `MAX_STEPS` | optional | `5` | Max LLM→tool→LLM round trips per request |
| `PORT` | optional | `3010` | HTTP port |

### 4. MCP servers

Each MCP server exposes platform tools to LLMs via Model Context Protocol.
They can run in **SSE mode** (for the AI Chat API) or **stdio mode** (for Claude Desktop, Cline, etc.).

```bash
# Example: workloads MCP in SSE mode
cd mcp-servers/plate-workloads-mcp
python -m venv .venv && source .venv/bin/activate
pip install -e .
cp .env.example .env
# Edit .env — set PLATE_WORKLOADS_API_URL etc.

MCP_TRANSPORT=sse MCP_PORT=8092 python -m plate_workloads_mcp.server
```

Repeat for `plate-origin-mcp` (port 8093) and `plate-assure-mcp` (port 8094).

---

## Full local stack — quick start

```bash
# 1. Clone everything
git clone --recurse-submodules git@github.com:plate-platform/plate-platform.git
cd plate-platform

# 2. Start backend APIs (in separate terminals)
cd apis/origin     && go build -o origin     && ./origin     serve -p 8081 &
cd apis/workloads  && go build -o workloads  && ./workloads  serve -p 8088 &
cd apis/assure     && go build -o assure     && ./assure     serve -p 8085 &
cd apis/flows      && go build -o flows      && ./flows      serve -p 8086 &

# 3. Start MCP servers (in SSE mode)
cd mcp-servers/plate-workloads-mcp && MCP_TRANSPORT=sse MCP_PORT=8092 python -m plate_workloads_mcp.server &
cd mcp-servers/plate-origin-mcp    && MCP_TRANSPORT=sse MCP_PORT=8093 python -m plate_origin_mcp.server    &
cd mcp-servers/plate-assure-mcp    && MCP_TRANSPORT=sse MCP_PORT=8094 python -m plate_assure_mcp.server    &

# 4. Start AI Chat API
cd apis/ai-chat-api && npx tsx src/index.ts &

# 5. Start MFEs
cd plate-mfe && bash scripts/dev-all.sh

# Open http://localhost:3000
```

---

## AI architecture — two systems

1. **AI Chat API** (`apis/ai-chat-api`) — **web UI backend**
   - Hono + Vercel AI SDK + MCP SSE clients
   - Provides streaming chat endpoint at `/api/chat`
   - Routes tool calls to the 3 MCP servers
   - Used by `chat-mfe` (Vue 3 + `@ai-sdk/vue`)

2. **MCP servers** (Python, `mcp-servers/`) — **external MCP clients**
   - Expose platform tools via Model Context Protocol (stdio or SSE)
   - Used by Claude Desktop, VS Code Copilot, Cline, etc.
   - Also used by the AI Chat API internally via SSE

---

## Development workflow

Working on a submodule:

```bash
# Enter the submodule
cd apis/ai-chat-api

# You'll be in detached HEAD — check out main
git checkout main
git pull

# Make changes, commit, push
git add -A
git commit -m "your change"
git push origin main

# Back in the umbrella (apis/), bump the pointer
cd ..
git add ai-chat-api
git commit -m "bump ai-chat-api"
git push

# Then in the outer umbrella (plate-platform), bump apis/
cd ..
git add apis
git commit -m "bump apis"
git push
```

To update **all** submodules to their latest upstream:

```bash
git submodule update --remote --merge
git add .
git commit -m "bump all submodules"
git push
```

---

## Makefile shortcuts

The top-level `Makefile` provides common dev commands:

```bash
make dev          # start backend + MCPs + MFEs
make stop         # stop everything
make logs         # tail all logs
make status       # show what's running
```

See the Makefile for the full list.

---

## Further reading

- [`CLAUDE.md`](CLAUDE.md) — detailed architecture notes and conventions
- [`ARCHITECTURE.md`](ARCHITECTURE.md) — system architecture overview
- `plate-mfe/README.md` — full MFE deployment guide (Docker, K8s)
- `apis/README.md` — backend services overview
- `mcp-servers/*/README.md` — individual MCP server docs
