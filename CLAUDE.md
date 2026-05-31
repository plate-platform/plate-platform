# Plate Platform — CLAUDE.md

## Project Overview

Plate Platform is a cloud-native platform engineering solution with:
- A **micro-frontend (MFE) architecture** using Vue 3 + Vite + Module Federation
- **Go microservices** for backend APIs
- **Python MCP servers** for LLM/AI assistant integration
- **Kubernetes infrastructure** managed via Crossplane and ArgoCD (GitOps)
- **Authentik** as the OAuth2/OIDC identity provider

---

## Repository Layout

This is an **umbrella monorepo** — each top-level component lives in its own GitHub repo
under the `plate-platform` org, included here as a git submodule.

```
plate-platform/                         → plate-platform/plate-platform (umbrella)
├── plate-mfe/                          → plate-platform/plate-mfe (MFE umbrella)
│   ├── shell/                          → plate-platform/shell
│   ├── origin-mfe/                     → plate-platform/origin-mfe
│   ├── workloads-mfe/                  → plate-platform/workloads-mfe
│   ├── assure-mfe/                     → plate-platform/assure-mfe
│   ├── flows-mfe/                      → plate-platform/flows-mfe
│   ├── plateai-mfe/                    → plate-platform/plateai-mfe
│   ├── chat-mfe/                       → plate-platform/chat-mfe (standalone AI chat UI)
│   ├── cost-mfe/                       (port 3008 — AI cost dashboard; subdirectory of plate-mfe, no separate repo yet)
│   └── agents-mfe/                     (local-only, port 3007 — Agent Factory demo UI)
├── apis/                               → plate-platform/plate-apis (backend umbrella)
│   ├── assure/                         → plate-platform/assure-api (port 8085)
│   ├── flows/                          → plate-platform/flows-api (port 8086)
│   ├── origin/                         → plate-platform/origin-api (port 8081)
│   ├── plate-auth/                     → plate-platform/plate-auth-common
│   ├── workloads/                      → plate-platform/workloads-api (port 8088)
│   ├── ai-chat-api/                    → plate-platform/ai-chat-api (port 3010, Hono + Vercel AI SDK)
│   ├── agents-factory/                 → plate-platform/agents-factory-api (port 8089, Go — Agent Factory control plane)
│   └── cost-api/                       (port 8090, Go — AI cost ledger; subdirectory of plate-apis, no separate repo yet)
├── mcp-servers/                        # Python MCP servers for LLM tool use
│   ├── plate-assure-mcp/               → plate-platform/plate-assure-mcp
│   ├── plate-origin-mcp/               → plate-platform/plate-origin-mcp
│   └── plate-workloads-mcp/            → plate-platform/plate-workloads-mcp
│
├── agents/                # (local-only, DEPRECATED — replaced by apis/ai-chat-api)
├── authentik-bootstrap/   # (local-only) Bootstrap scripts for Authentik IdP
├── bootstrap-plate/       # (local-only) Helm charts + K8s manifests for platform bootstrap
└── infra/                 # (local-only) Helm charts and infrastructure definitions
```

**Clone with submodules:**
```bash
git clone --recurse-submodules git@github.com:plate-platform/plate-platform.git
# OR if already cloned:
git submodule update --init --recursive
```

---

## Tech Stack

### Frontend (`plate-mfe/`)
- **Vue 3** (Composition API) + **TypeScript**
- **Vite 7** with `@originjs/vite-plugin-federation` for Module Federation
- **Pinia** (state), **Vue Router 4**, **Tailwind CSS 3**, **Heroicons**
- **oidc-client-ts** for OIDC authentication
- **ESLint 9** for linting
- **`@ai-sdk/vue`** — Vercel AI SDK `useChat` composable for streaming AI chat in MFEs

### AI Chat API (`apis/ai-chat-api/`)
- **Hono** + **`@hono/node-server`** — lightweight HTTP server (port 3010)
- **Vercel AI SDK (`ai` v6)** — `streamText` with multi-step tool calling, `toUIMessageStreamResponse` for streaming
- **`@ai-sdk/anthropic`** + **`@ai-sdk/google`** + **`@ai-sdk/openai`** (for Ollama) — Claude, Gemini, and local model support
- **`@ai-sdk/mcp`** — MCP SSE client for loading tools from all 3 MCP servers at boot
- **Tools are loaded exclusively from MCP servers** — no hardcoded tool definitions. If MCP init fails, chat requests return 503.
- Supports local models via Ollama (`qwen2.5-coder`, `llama3.x`, `mistral`, `gemma`, etc.) — see `TOOL_CAPABLE_LOCAL` list in `src/index.ts` for models confirmed to support tool calling
- Config: `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `OLLAMA_BASE_URL`, `OLLAMA_MODEL`, `MCP_WORKLOADS_URL`, `MCP_ORIGIN_URL`, `MCP_ASSURE_URL`, `MAX_STEPS`, `PORT`
- **Chat UI** — Standalone MFE at `plate-mfe/chat-mfe/` (port 3006), uses `@ai-sdk/vue` `Chat` class with `DefaultChatTransport`

### Backend (`apis/`)
- **Go 1.23+** — all services
- **Kubernetes-native storage** — onboarding metadata stored as K8s annotations + ConfigMaps (no external DB)
- **Browserbase** for cloud browser automation (assure service)
- AI providers: OpenAI, Gemini, Anthropic (assure service)

### MCP Servers (`mcp-servers/`)
- **Python** — Model Context Protocol servers enabling LLMs to call platform APIs
- **Single source of truth for tools** — used by both the web UI (via AI Chat API) and external MCP clients
- **Three servers** (one per service): `plate-workloads-mcp`, `plate-origin-mcp`, `plate-assure-mcp`
- Run in **stdio** mode (for Claude Desktop, VS Code Copilot, Cline) or **SSE mode** (ports 8092-8094 for the AI Chat API and debugging)
- ~71 tools total across the 3 servers

### AI Architecture

**One unified tool system served two ways:**

1. **AI Chat API** (Hono + Vercel AI SDK) — **For the web UI**
   - Provides streaming chat endpoint at `POST /api/chat`
   - Uses **MCP SSE clients** to load tools from all 3 MCP servers at boot
   - Uses Claude, Gemini, or local Ollama models via AI SDK
   - Accessible via `plate-mfe/chat-mfe/` (standalone MFE, port 3006)
   - **If MCP servers aren't running, chat requests fail with 503**

2. **MCP Servers** (Python) — **For external MCP clients**
   - Same servers, accessed via stdio from Claude Desktop, VS Code Copilot, Cline, etc.
   - Same tools, same underlying API calls — no duplication

**Note**: The Python AI agent (`agents/aiagent`) has been **deprecated** and is not started by `make dev`. The AI Chat API replaces it for web UI use cases.

### Infrastructure
- **Kubernetes** + **Helm**, **Crossplane** (AWS IaC), **ArgoCD** (GitOps)
- **Harbor** (container registry), **Kpack** (image builds), **OpenCost** (cost monitoring)
- **Authentik** (OAuth2/OIDC IdP)
- **Gitea** — self-hosted Git (deployed to `gitea` namespace)
- **ChartMuseum** — Helm chart repository (deployed to `chartmuseum` namespace)

---

## Service Ports

### MFEs (local dev)

| Service        | Port  | URL                          |
|----------------|-------|------------------------------|
| Shell (host)   | 3000  | http://localhost:3000        |
| Origin MFE     | 3001  | http://localhost:3001        |
| Workloads MFE  | 3002  | http://localhost:3002        |
| Assure MFE     | 3003  | http://localhost:3003        |
| Flows MFE      | 3004  | http://localhost:3004        |
| PlateAI MFE    | 3005  | http://localhost:3005        |
| Chat MFE       | 3006  | http://localhost:3006        |
| Agents Factory MFE | 3007  | http://localhost:3007        |
| Cost MFE       | 3008  | http://localhost:3008        |
| AI Chat API    | 3010  | http://localhost:3010        |

### APIs (local dev)

| Service        | Port  | URL                          |
|----------------|-------|------------------------------|
| Origin API          | 8081  | http://localhost:8081        |
| Workloads API       | 8088  | http://localhost:8088        |
| Assure API          | 8085  | http://localhost:8085        |
| Flows API           | 8086  | http://localhost:8086        |
| Agents Factory API  | 8089  | http://localhost:8089        |
| Cost API            | 8090  | http://localhost:8090        |

### MCP Servers (port 8092-8094 in SSE mode)

| Service           | Port  | URL                          |
|-------------------|-------|------------------------------|
| MCP Workloads     | 8092  | http://localhost:8092/sse    |
| MCP Origin        | 8093  | http://localhost:8093/sse    |
| MCP Assure        | 8094  | http://localhost:8094/sse    |

**Note**: MCP servers run on-demand in stdio mode when invoked by external clients (Claude Desktop, VS Code). SSE mode is for testing/debugging.

| Service        | Local port | In-cluster URL                                        |
|----------------|------------|-------------------------------------------------------|
| ChartMuseum    | 8090       | http://chartmuseum.chartmuseum.svc.cluster.local:8080 |
| Gitea          | 3180       | http://gitea-http.gitea.svc.cluster.local:3000        |

Port-forward commands:
```bash
kubectl port-forward svc/chartmuseum -n chartmuseum 8090:8080 --address 127.0.0.1 &
kubectl port-forward svc/gitea-http -n gitea 3180:3000 --address 127.0.0.1 &
```

---

## Development Setup

### Frontend

```bash
cd plate-mfe

# Install all MFE dependencies
bash scripts/install-all.sh

# Start all MFEs concurrently (logs to logs/*.log)
bash scripts/dev-all.sh

# Or run a single MFE
cd shell && npm run dev

# Lint
npm run lint

# Stop all
bash scripts/stop-all.sh
```

### Backend (Go services)

```bash
cd apis/workloads   # (or flows / origin / assure)

go build -o <service-name>
./<service-name> serve          # default port from config.yaml
./<service-name> serve -p 8088  # override port
```

### AI Chat API (Node.js)

```bash
cd apis/ai-chat-api
npm install
cp .env.example .env   # set at least one of ANTHROPIC_API_KEY / GEMINI_API_KEY, or run Ollama locally
npx tsx src/index.ts   # starts on :3010

# Health check shows which MCP servers are connected + available models
curl http://localhost:3010/health | jq
```

**MCP servers must be running first** (on ports 8092/8093/8094 in SSE mode) — the AI Chat API connects to them at boot and fails chat requests with 503 if unavailable.

### MCP Servers (Python)

```bash
cd mcp-servers/plate-workloads-mcp   # (or plate-origin-mcp / plate-assure-mcp)
python -m venv .venv && source .venv/bin/activate
pip install -e .
cp .env.example .env   # configure PLATE_*_API_URL etc.

# SSE mode (for AI Chat API)
MCP_TRANSPORT=sse MCP_PORT=8092 python -m plate_workloads_mcp.server

# stdio mode (for Claude Desktop, Cline, etc.) — default, no env var needed
python -m plate_workloads_mcp.server
```

### Production Build

```bash
# Build all MFEs
cd plate-mfe && bash scripts/build-all.sh

# Docker image (all MFEs + Nginx)
docker build -t plate-mfe:latest -f plate-mfe/Dockerfile plate-mfe/
docker run -p 80:80 plate-mfe:latest
```

---

## Configuration

### Runtime Config (Frontend)

The shell reads runtime config from `public/config.js` (injected as a Kubernetes ConfigMap in production):

```javascript
window.__PLATE_CONFIG__ = {
  APP_TITLE: 'Plate Platform',
  AUTH_ENABLED: true,
  AUTH_AUTHORITY: 'http://localhost:9000/application/o/plate/',
  AUTH_CLIENT_ID: 'plate-web',
  AUTH_REDIRECT_URI: 'http://localhost:3000/auth/callback',
  INFRASTRUCTURE_API_URL: 'http://localhost:8081/api/v1',
  FLOWS_API_URL: 'http://localhost:8086/api/v1',
  ASSURE_API_URL: 'http://localhost:8085/api/v1',
  WORKLOADS_API_URL: 'http://localhost:8088/api/v1',
  COST_API_URL: 'http://localhost:8090',
  COST_MFE_URL: 'http://localhost:3008',
  ENABLE_DARK_MODE: true,
}
```

### Backend Service Config Files

Each Go service has a `config.yaml`. Key sections for the Workloads API:

```yaml
# apis/workloads/config.yaml

github:
  app_id: 0                     # GitHub App ID (GITHUB_APP_ID env)
  installation_id: 0            # GitHub App installation ID (GITHUB_INSTALLATION_ID env)
  private_key_path: ""          # Path to PEM file (GITHUB_PRIVATE_KEY_PATH env)
  token: ""                     # PAT fallback (GITHUB_TOKEN env)

gitea:
  url: "http://localhost:3180"  # GITEA_URL env
  token: ""                     # GITEA_TOKEN env
  org_name: "plate"             # GITEA_ORG_NAME env

chartrepo:
  enabled: true
  url: "http://localhost:8090"  # CHARTREPO_URL env (use in-cluster URL when deployed)
  repo_name: "plate-charts"
```

### Authentik Bootstrap

```bash
cd authentik-bootstrap
cp .env.example .env  # set AUTHENTIK_TOKEN and AUTHENTIK_URL
# run bootstrap scripts
```

---

## Module Federation (MFE Architecture)

The **Shell** is the host. It loads remote MFEs at runtime:

```
originMfe:    http://localhost:3001/remoteEntry.js
workloadsMfe: http://localhost:3002/remoteEntry.js
assureMfe:    http://localhost:3003/remoteEntry.js
flowsMfe:     http://localhost:3004/remoteEntry.js
plateaiMfe:   http://localhost:3005/remoteEntry.js
chatMfe:      http://localhost:3006/remoteEntry.js
costMfe:      http://localhost:3008/remoteEntry.js
```

Shared dependencies across all MFEs: `vue`, `vue-router`, `pinia`.

In production (Docker/K8s) all MFEs are served by a single Nginx container:
- Shell at `/`
- MFEs at `/mfe/{origin,workloads,assure,flows,plateai,chat,cost}/`
- Health check at `/health`

---

## Workloads API

The **Workloads API** (`apis/workloads`, port 8088) provides automated project onboarding and deployment with GitHub and Gitea integration.

### Storage Architecture

**No external database.** All onboarding metadata is stored as Kubernetes-native objects:

1. **Deployment Annotations** — quick metadata for listing/filtering
   ```yaml
   annotations:
     plate.io/onboarded: "true"
     plate.io/onboarding-time: "2024-01-01T00:00:00Z"
     plate.io/repository-url: "https://github.com/owner/repo"
     plate.io/template-id: "spring-boot"
     plate.io/image-repository: "harbor.io/myapp"
     plate.io/image-tag: "latest"
   ```

2. **ConfigMaps** (`{app}-onboarding`) — full onboarding payload
   ```yaml
   labels:
     app.kubernetes.io/managed-by: plate-workloads
     plate.io/onboarding: "true"
   data:
     onboarding.json: '{ "app_name": "...", "env_vars": {...}, ... }'
   ```

### GitHub Authentication

Two modes, configured in `config.yaml` or via environment variables:

| Mode | Config keys | Env vars |
|---|---|---|
| GitHub App (recommended) | `github.app_id`, `github.installation_id`, `github.private_key_path` | `GITHUB_APP_ID`, `GITHUB_INSTALLATION_ID`, `GITHUB_PRIVATE_KEY_PATH` |
| PAT fallback | `github.token` | `GITHUB_TOKEN` |

On Kubernetes, mount the private key PEM from a Secret and set `GITHUB_PRIVATE_KEY_PATH`.

### Gitea Integration

Gitea is deployed in the `gitea` namespace. Config:

| Config key | Env var | Default |
|---|---|---|
| `gitea.url` | `GITEA_URL` | `http://localhost:3180` |
| `gitea.token` | `GITEA_TOKEN` | — |
| `gitea.org_name` | `GITEA_ORG_NAME` | `plate` |

Admin credentials: `plateadmin` / `plateadmin123`

### APIs

| Method | Path | Description |
|--------|------|-------------|
| GET | `/api/v1/templates` | List Helm chart templates |
| GET | `/api/v1/templates/{id}` | Get template details |
| POST | `/api/v1/import/github` | Import & analyze GitHub repo |
| POST | `/api/v1/onboard` | Onboard project (GitHub → K8s) |
| POST | `/api/v1/onboard/ai` | AI-assisted onboarding via MCP |
| GET | `/api/v1/onboarded` | List all onboarded projects |
| GET | `/api/v1/onboarded/{namespace}/{name}` | Get onboarded project details |
| GET | `/api/v1/applications` | List apps in a namespace |
| GET | `/api/v1/environments` | List managed namespaces |

### Helm Chart Templates

Pre-built templates in `apis/workloads/templates/helm-charts/`:
- `spring-boot` — Java microservices
- `flask` — Python/Gunicorn apps
- `nodejs` — Node.js/Express apps
- `golang` — Go microservices
- `generic` — customizable fallback

All templates published to ChartMuseum as `plate-charts/{template}:1.0.0`.

### ChartMuseum (prerequisite)

ChartMuseum must be running before onboarding applications.

```bash
# Deploy (already done for local cluster)
kubectl apply -f bootstrap-plate/chartmuseum/chartmuseum-deployment.yaml

# Publish charts
cd apis/workloads && ../../bootstrap-plate/chartmuseum/publish-charts.sh

# Verify
helm search repo plate-charts
```

### Managed Namespaces

| Namespace | Label |
|-----------|-------|
| `dev` | `plate.io/managed=true environment=dev` |
| `qa` | `plate.io/managed=true environment=qa` |
| `uat` | `plate.io/managed=true environment=uat` |
| `prod` | `plate.io/managed=true environment=prod` |

### Example Workflow

```bash
# 1. Analyze a GitHub repo
curl -X POST http://localhost:8088/api/v1/import/github \
  -H "Authorization: Bearer $TOKEN" \
  -d '{"repository_url": "https://github.com/spring-projects/spring-petclinic"}'

# 2. Onboard & deploy
curl -X POST http://localhost:8088/api/v1/onboard \
  -H "Authorization: Bearer $TOKEN" \
  -d '{
    "repository_url": "https://github.com/spring-projects/spring-petclinic",
    "namespace": "dev",
    "image_repository": "harbor.local/petclinic",
    "ingress_host": "petclinic.local",
    "auto_detect": true
  }'

# 3. Check onboarded projects
curl http://localhost:8088/api/v1/onboarded
kubectl get configmaps -A -l plate.io/onboarding=true
```

---

## AI Cost Dashboard

The **Cost API** (`apis/cost-api`, port 8090) is the central ledger and dashboard
backend for AI token usage and spend across Plate. The **Cost MFE**
(`plate-mfe/cost-mfe`, port 3008) is the cross-cutting dashboard UI; the
existing Assure-embedded `CostDashboardTab.vue` in `assure-enterprise-mfe`
also surfaces per-run cost via an assure-api proxy.

Canonical design doc: `~/.claude/plans/plate-cost-dashboard-transient-cloud.md`.

### Architecture in one paragraph

Every AI call from `ai-chat-api` (chat) and Assure (test generation / self-healing /
autonomous testing / etc.) emits one event to `cost-api`. cost-api validates,
prices via a versioned rate-card lookup, captures a pricing snapshot for
historical accuracy, and stores the event. Reads (cards, breakdowns, run
drilldown) come from indexed event queries — no rollup tables in v1. The
dashboard shows total cost, payer split (Plate-managed vs customer BYOK),
breakdowns by component / model / project, plus a launch banner driven by
backfill status and a missing-pricing warning when events lack rate-card rows.

### Required env vars (every service)

Both `ai-chat-api` and `assure-api` validate these at startup. Missing or
invalid → service refuses to boot.

| Variable | Required when | Purpose |
|---|---|---|
| `PLATE_ENV` | Always (`dev`/`staging`/`prod`/`sandbox`) | Tags every event's `environment` column |
| `PLATE_CUSTOMER_ID` | `PLATE_ENV` ∈ {staging, prod, sandbox} AND not internal | Logical customer identifier; required for GDPR-aware deletion (plan §27.2) |
| `PLATE_INTERNAL_DEPLOYMENT=true` | Plate's own staging/prod/sandbox (no customer) | Bypasses the `PLATE_CUSTOMER_ID` requirement for internal envs |
| `CUSTOMER_<PROVIDER>_API_KEY` | BYOK customers | When set, mirrored into `<PROVIDER>_API_KEY` at boot; tags events as `payer=customer_byok` |

### Cost-api specific env vars

| Variable | Purpose |
|---|---|
| `POSTGRES_DSN` or `DATABASE_URL` | Postgres connection string (cost-api is the only Postgres-backed service besides Assure) |
| `COST_API_S2S_TOKENS` | Comma-separated allowlist for `POST /api/v1/usage/events` and proxied `GET /cost/*` calls |
| `COST_API_ADMIN_ROLE` | Role claim required on user JWTs for direct UI access; defaults to `platform-admin` |
| `AUTH_*` | OIDC/HMAC config (same shape as other services; consumed by `plate-auth-common`) |

### Caller env vars (services that emit events)

| Caller | Variable | Purpose |
|---|---|---|
| `ai-chat-api`, Assure | `COST_API_URL` | Base URL for cost-api (defaults to `http://localhost:8090`) |
| `ai-chat-api`, Assure | `COST_API_S2S_TOKEN` | Single bearer token; must match one entry in cost-api's allowlist |
| `ai-chat-api` | `COMPLETION_S2S_TOKENS` | Allowlist for `POST /api/completion` (Phase 7 server-to-server completion endpoint) |
| Assure | `AI_CHAT_API_URL` + `AI_CHAT_API_S2S_TOKEN` | Used when routing Assure's AI calls through the gateway (Phase 7) |
| Assure | `USE_AI_CHAT_GATEWAY=true` | Feature flag to enable gateway routing (defaults off) |
| Backfill CLI | `ASSURE_POSTGRES_DSN` | Source DSN when migrating legacy `TestRun.token_usage` data |

### Per-endpoint auth matrix (plan §12.3)

| Endpoint | Auth |
|---|---|
| `POST /api/v1/usage/events` | **S2S only.** Browser-origin requests explicitly denied — even with a valid token, an `Origin` header → 403 |
| `GET /api/v1/cost/*` | Platform-admin user JWT for direct UI calls; S2S for proxied calls from source services (Assure, agents-factory) |
| `GET /api/v1/admin/*` | Platform-admin user JWT only — S2S explicitly rejected so ops endpoints aren't reachable by automation tokens |

### Operational CLIs (in `apis/cost-api/cmd/`)

| CLI | When |
|---|---|
| `backfill-assure` | One-shot Phase 5 migration of `TestRun.token_usage` into the ledger (UUIDv5 event_id, idempotent) |
| `recompute-pricing` | After an operator adds a missing rate-card row, fills cost on existing `pricing_status='missing_pricing'` events |
| `reconciliation-report` | Monthly: sums plate_managed events vs provider invoice CSV, UPSERTs into `cost_reconciliation_reports` |

### Where to look for further docs

- `apis/cost-api/README.md` — full operational guide (env vars, CLI workflows, deprecation notes)
- The canonical plan (above) for design rationale and Phase boundaries

## Key Documentation

- `README.md` (this repo's root) — umbrella setup + clone-with-submodules instructions
- `plate-mfe/README.md` — comprehensive MFE guide (setup, architecture, K8s deploy)
- `plate-mfe/arch.md` — architecture overview
- `apis/README.md` — backend services overview and submodule setup
- `apis/ai-chat-api/README.md` — AI Chat API setup, env vars, debug logging
- `apis/cost-api/README.md` — Cost API + cost-mfe setup, CLI workflows, Phase 1-7 reference
- `mcp-servers/plate-*-mcp/README.md` — individual MCP server docs
- `apis/*/README.md` — per-service API documentation

## Working with submodules

This repo is an umbrella of submodules. When working inside one:

```bash
cd apis/ai-chat-api    # (or any other submodule)

# You'll be in detached HEAD — switch to main before committing
git checkout main
git pull

# Edit, commit, push as normal
git add -A && git commit -m "..." && git push origin main

# Back in the parent, bump the submodule pointer
cd ..    # → apis/
git add ai-chat-api && git commit -m "bump ai-chat-api" && git push
cd ..    # → plate-platform/
git add apis && git commit -m "bump apis" && git push
```

To pull latest from all submodules: `git submodule update --remote --merge`.
