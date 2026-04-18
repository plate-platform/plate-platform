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

```
plate-platform/
├── plate-mfe/              # Vue 3 micro-frontends (shell + 5 remotes)
│   └── ai-chat-api/        # Hono + Vercel AI SDK streaming chat backend (port 3010)
├── apis/                   # Go backend microservices (git submodules)
│   ├── assure/             # AI-powered test automation service (port 8085)
│   ├── flows/              # CI/CD pipeline/workflow service (port 8086)
│   ├── origin/             # Infrastructure/GitOps service (port 8081)
│   ├── workloads/          # Workload management service (port 8088)
│   └── plate-auth/         # Auth integration service
├── mcp-servers/            # Python MCP servers for LLM tool use
│   ├── plate-assure-mcp/
│   ├── plate-origin-mcp/
│   └── plate-workloads-mcp/
├── agents/                 # AI agent framework components
├── authentik-bootstrap/    # Bootstrap scripts for Authentik identity provider
├── bootstrap-plate/        # Helm charts and K8s manifests for platform bootstrap
│   ├── gitea/              # Gitea Helm values for local cluster install
│   └── chartmuseum/        # ChartMuseum manifests and publish scripts
└── infra/                  # Helm charts and infrastructure definitions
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

### AI Chat API (`plate-mfe/ai-chat-api/`)
- **Hono** + **`@hono/node-server`** — lightweight HTTP server (port 3010)
- **Vercel AI SDK (`ai`)** — `streamText` with multi-step tool calling, `toDataStreamResponse` for streaming
- **`@ai-sdk/anthropic`** + **`@ai-sdk/google`** — Claude Sonnet 4.5 and Gemini 2.0 Flash support
- **Zod** — tool parameter schemas
- **35+ tools** calling all three APIs:
  - **Workloads** (15 tools): environments, apps, onboarding, scaling, Helm templates
  - **Origin** (9 tools): infrastructure platforms, EKS clusters, GitOps, Crossplane
  - **Assure** (11 tools): test projects, scenarios, AI-generated tests, test execution
- Config: `ANTHROPIC_API_KEY`, `GEMINI_API_KEY`, `WORKLOADS_API_URL`, `ORIGIN_API_URL`, `ASSURE_API_URL`, `API_TOKEN`, `PORT`
- **Chat UI** — Built into shell-mfe at `/ai-chat` route using `@ai-sdk/vue` Chat class

### Backend (`apis/`)
- **Go 1.23+** — all services
- **Kubernetes-native storage** — onboarding metadata stored as K8s annotations + ConfigMaps (no external DB)
- **Browserbase** for cloud browser automation (assure service)
- AI providers: OpenAI, Gemini, Anthropic (assure service)

### MCP Servers (`mcp-servers/`)
- **Python** — Model Context Protocol servers enabling LLMs to call platform APIs
- **For use by external MCP clients**: Claude Desktop, VS Code GitHub Copilot, Cline, etc.
- **Three servers** (one per service): `plate-workloads-mcp`, `plate-origin-mcp`, `plate-assure-mcp`
- Run in **stdio** or **SSE mode** (ports 8092-8094 in SSE mode)
- **Not used by the web UI** — the AI Chat API provides the web interface

### AI Architecture

There are **two separate AI systems**:

1. **AI Chat API** (Hono + Vercel AI SDK) — **For the web UI**
   - Provides HTTP streaming chat endpoint at `/api/chat`
   - 35+ tools calling Workloads, Origin, and Assure APIs directly via HTTP
   - Accessible via shell-mfe at `/ai-chat` route
   - Uses Claude or Gemini models via AI SDK

2. **MCP Servers** (Python) — **For external MCP clients**
   - Expose tools via Model Context Protocol (stdio/SSE)
   - Used by Claude Desktop, VS Code Copilot, Cline, etc.
   - Same underlying API calls, different protocol
   - **Cannot be directly called by Vercel AI SDK** (different protocol)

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
| AI Chat API    | 3010  | http://localhost:3010        |

### APIs (local dev)

| Service        | Port  | URL                          |
|----------------|-------|------------------------------|
| Origin API     | 8081  | http://localhost:8081        |
| Workloads API  | 8088  | http://localhost:8088        |
| Assure API     | 8085  | http://localhost:8085        |
| Flows API      | 8086  | http://localhost:8086        |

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

The **Shell** is the host. It loads 5 remote MFEs at runtime:

```
originMfe:    http://localhost:3001/remoteEntry.js
workloadsMfe: http://localhost:3002/remoteEntry.js
assureMfe:    http://localhost:3003/remoteEntry.js
flowsMfe:     http://localhost:3004/remoteEntry.js
plateaiMfe:   http://localhost:3005/remoteEntry.js
```

Shared dependencies across all MFEs: `vue`, `vue-router`, `pinia`.

In production (Docker/K8s) all MFEs are served by a single Nginx container:
- Shell at `/`
- MFEs at `/mfe/{origin,workloads,assure,flows,plateai}/`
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

## Key Documentation

- `plate-mfe/README.md` — comprehensive MFE guide (setup, architecture, K8s deploy)
- `plate-mfe/arch.md` — architecture overview
- `apis/README.md` — backend services overview and submodule setup
- `mcp-servers/plate-*-mcp/README.md` — individual MCP server docs
- `apis/*/README.md` — per-service API documentation
