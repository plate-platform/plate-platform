# Plate Platform — Architecture Diagram

## System Overview

```mermaid
graph TB
    subgraph "Frontend Layer - Micro-Frontends"
        Shell["Shell (Host)<br/>:3000"]
        OriginMFE["Origin MFE<br/>:3001"]
        WorkloadsMFE["Workloads MFE<br/>:3002"]
        AssureMFE["Assure MFE<br/>:3003"]
        FlowsMFE["Flows MFE<br/>:3004"]
        PlateAIMFE["PlateAI MFE<br/>:3005"]
        ChatMFE["Chat MFE<br/>:3006"]
        
        Shell -->|Module Federation| OriginMFE
        Shell -->|Module Federation| WorkloadsMFE
        Shell -->|Module Federation| AssureMFE
        Shell -->|Module Federation| FlowsMFE
        Shell -->|Module Federation| PlateAIMFE
        Shell -->|Module Federation| ChatMFE
    end
    
    subgraph "AI Layer - Web Chat"
        AIChatAPI["AI Chat API<br/>Hono + Vercel AI SDK<br/>:3010"]
        
        ChatMFE -->|HTTP/SSE Streaming| AIChatAPI
        
        subgraph "AI Chat Tools - 35 Tools"
            WorkloadsTools["Workloads Tools (15)<br/>- Environments<br/>- Applications<br/>- Onboarding<br/>- Scaling<br/>- Helm Templates"]
            OriginTools["Origin Tools (9)<br/>- Platforms CRUD<br/>- GitOps Settings<br/>- Infrastructure Stats<br/>- Crossplane"]
            AssureTools["Assure Tools (11)<br/>- Test Projects<br/>- Scenarios<br/>- AI Test Generation<br/>- Test Execution"]
        end
        
        AIChatAPI --> WorkloadsTools
        AIChatAPI --> OriginTools
        AIChatAPI --> AssureTools
    end
    
    subgraph "Backend Layer - Go Microservices"
        OriginAPI["Origin API<br/>Infrastructure & GitOps<br/>:8081"]
        AssureAPI["Assure API<br/>Test Automation<br/>:8085"]
        FlowsAPI["Flows API<br/>CI/CD Pipelines<br/>:8086"]
        WorkloadsAPI["Workloads API<br/>App Management<br/>:8088"]
    end
    
    subgraph "AI Layer - External Clients"
        MCPWorkloads["MCP Workloads<br/>Python<br/>:8092 (SSE)"]
        MCPOrigin["MCP Origin<br/>Python<br/>:8093 (SSE)"]
        MCPAssure["MCP Assure<br/>Python<br/>:8094 (SSE)"]
        
        ExternalClients["External MCP Clients<br/>- Claude Desktop<br/>- VS Code GitHub Copilot<br/>- Cline, etc."]
        
        ExternalClients -->|stdio/SSE| MCPWorkloads
        ExternalClients -->|stdio/SSE| MCPOrigin
        ExternalClients -->|stdio/SSE| MCPAssure
    end
    
    subgraph "Kubernetes Infrastructure"
        K8s["Kubernetes Cluster<br/>- Namespaces: dev, qa, uat, prod<br/>- Deployments, Services, ConfigMaps"]
        Gitea["Gitea<br/>:3180<br/>Git Repository"]
        ChartMuseum["ChartMuseum<br/>:8090<br/>Helm Charts"]
        Harbor["Harbor<br/>Container Registry"]
        Crossplane["Crossplane<br/>AWS IaC"]
        ArgoCD["ArgoCD<br/>GitOps"]
    end
    
    subgraph "Identity Provider"
        Authentik["Authentik<br/>:9000<br/>OAuth2/OIDC"]
    end
    
    %% Frontend to Backend connections
    OriginMFE -->|REST API| OriginAPI
    WorkloadsMFE -->|REST API| WorkloadsAPI
    AssureMFE -->|REST API| AssureAPI
    FlowsMFE -->|REST API| FlowsAPI
    
    %% AI Chat to Backend connections
    WorkloadsTools -->|HTTP| WorkloadsAPI
    OriginTools -->|HTTP| OriginAPI
    AssureTools -->|HTTP| AssureAPI
    
    %% MCP to Backend connections
    MCPWorkloads -->|HTTP| WorkloadsAPI
    MCPOrigin -->|HTTP| OriginAPI
    MCPAssure -->|HTTP| AssureAPI
    
    %% Backend to Infrastructure connections
    WorkloadsAPI -->|Kubernetes API| K8s
    WorkloadsAPI -->|Git Operations| Gitea
    WorkloadsAPI -->|Helm Charts| ChartMuseum
    OriginAPI -->|Kubernetes API| K8s
    OriginAPI -->|Crossplane API| Crossplane
    OriginAPI -->|ArgoCD API| ArgoCD
    AssureAPI -->|Kubernetes API| K8s
    FlowsAPI -->|Kubernetes API| K8s
    
    %% Authentication
    Shell -->|OIDC| Authentik
    
    classDef mfe fill:#6366f1,stroke:#4f46e5,color:#fff
    classDef api fill:#10b981,stroke:#059669,color:#fff
    classDef ai fill:#f59e0b,stroke:#d97706,color:#fff
    classDef mcp fill:#8b5cf6,stroke:#7c3aed,color:#fff
    classDef infra fill:#3b82f6,stroke:#2563eb,color:#fff
    classDef auth fill:#ec4899,stroke:#db2777,color:#fff
    
    class Shell,OriginMFE,WorkloadsMFE,AssureMFE,FlowsMFE,PlateAIMFE,ChatMFE mfe
    class OriginAPI,AssureAPI,FlowsAPI,WorkloadsAPI api
    class AIChatAPI,WorkloadsTools,OriginTools,AssureTools ai
    class MCPWorkloads,MCPOrigin,MCPAssure,ExternalClients mcp
    class K8s,Gitea,ChartMuseum,Harbor,Crossplane,ArgoCD infra
    class Authentik auth
```

## Port Allocation

### Frontend (Micro-Frontends)
| Service | Port | URL |
|---------|------|-----|
| Shell (Host) | 3000 | http://localhost:3000 |
| Origin MFE | 3001 | http://localhost:3001 |
| Workloads MFE | 3002 | http://localhost:3002 |
| Assure MFE | 3003 | http://localhost:3003 |
| Flows MFE | 3004 | http://localhost:3004 |
| PlateAI MFE | 3005 | http://localhost:3005 |
| Chat MFE | 3006 | http://localhost:3006 |

### AI Layer
| Service | Port | URL |
|---------|------|-----|
| AI Chat API | 3010 | http://localhost:3010 |
| MCP Workloads | 8092 | http://localhost:8092/sse |
| MCP Origin | 8093 | http://localhost:8093/sse |
| MCP Assure | 8094 | http://localhost:8094/sse |

### Backend (Go APIs)
| Service | Port | URL |
|---------|------|-----|
| Origin API | 8081 | http://localhost:8081 |
| Assure API | 8085 | http://localhost:8085 |
| Flows API | 8086 | http://localhost:8086 |
| Workloads API | 8088 | http://localhost:8088 |

### Infrastructure
| Service | Port | URL |
|---------|------|-----|
| ChartMuseum | 8090 | http://localhost:8090 |
| Gitea | 3180 | http://localhost:3180 |
| Authentik | 9000 | http://localhost:9000 |

## Architecture Principles

### 1. Micro-Frontend Architecture
- **Module Federation**: Vite + `@originjs/vite-plugin-federation`
- **Independent Development**: Each MFE can be developed, tested, and deployed independently
- **Runtime Composition**: Shell loads remote MFEs at runtime via `remoteEntry.js`
- **Shared Dependencies**: `vue`, `vue-router`, `pinia` shared across all MFEs

### 2. Two Separate AI Systems

#### System A: Web UI Chat (Vercel AI SDK)
- **Purpose**: Streaming AI chat for web users
- **Technology**: Hono + Vercel AI SDK + Claude Sonnet 4.5 / Gemini 2.0 Flash
- **Architecture**: HTTP streaming endpoint at `/api/chat`
- **Tools**: 35 tools calling Go APIs directly via HTTP
- **Access**: Integrated into shell at `/ai-chat` route via Chat MFE

#### System B: External Clients (MCP Servers)
- **Purpose**: Tool access for external MCP clients
- **Technology**: Python Model Context Protocol servers
- **Architecture**: stdio/SSE protocol (not HTTP REST)
- **Tools**: Same underlying API calls as System A, different protocol
- **Access**: Claude Desktop, VS Code GitHub Copilot, Cline, etc.

**Note**: These are **separate systems** - Vercel AI SDK cannot directly call MCP servers (different protocols). The Python AI agent (`agents/aiagent`) has been **deprecated** in favor of these two specialized systems.

### 3. Kubernetes-Native Storage
- **No External Database**: All onboarding metadata stored as K8s objects
- **Annotations**: Quick metadata on Deployments for listing/filtering
- **ConfigMaps**: Full onboarding payloads stored as JSON
- **Labels**: `plate.io/managed=true` for managed resources

### 4. GitOps & IaC
- **Crossplane**: AWS infrastructure as Kubernetes resources
- **ArgoCD**: GitOps continuous delivery
- **Gitea**: Self-hosted Git for platform configuration
- **ChartMuseum**: Helm chart repository for templates

### 5. Authentication
- **Authentik**: OAuth2/OIDC identity provider
- **OIDC Code Flow**: Shell uses `oidc-client-ts`
- **Bearer Tokens**: APIs validate JWT tokens from Authentik

## Data Flow Examples

### User Onboards Application via Web UI
```
1. User → Workloads MFE → Workloads API
2. Workloads API → GitHub API (analyze repo)
3. Workloads API → ChartMuseum (fetch Helm template)
4. Workloads API → Kubernetes API (create Deployment + ConfigMap)
5. Workloads API → Gitea (store GitOps config)
6. ArgoCD syncs from Gitea → Kubernetes
```

### User Chats with AI Assistant
```
1. User → Chat MFE → AI Chat API (:3010)
2. AI Chat API → Claude Sonnet 4.5 (with tools)
3. Claude calls tool → AI Chat API executes
4. AI Chat API → Workloads/Origin/Assure APIs (HTTP)
5. APIs → Kubernetes/GitHub/etc.
6. AI Chat API streams response → Chat MFE
```

### External Developer Uses Claude Desktop
```
1. Claude Desktop → MCP Workloads (:8092 stdio)
2. MCP server exposes tools via MCP protocol
3. Claude uses tool → MCP server calls Workloads API
4. Workloads API → Kubernetes
5. MCP server returns result → Claude Desktop
```

## Technology Stack Summary

| Layer | Technologies |
|-------|-------------|
| **Frontend** | Vue 3, Vite 7, TypeScript, Tailwind CSS 3, Module Federation |
| **AI Chat** | Hono, Vercel AI SDK, Claude Sonnet 4.5, Gemini 2.0 Flash |
| **MCP** | Python, Model Context Protocol, stdio/SSE |
| **Backend** | Go 1.23+, Kubernetes client-go |
| **Infrastructure** | Kubernetes, Helm, Crossplane, ArgoCD, Authentik |
| **Repository** | Gitea, ChartMuseum, Harbor |

## Development Commands

```bash
# Start everything
make dev

# Start frontend only
make dev-mfes

# Start backend only
make dev-apis

# Start MCP servers only
make dev-mcp

# Stop everything
make stop

# Check status
make status

# View logs
make logs
```

## Production Deployment

All MFEs are bundled into a single Docker image with Nginx:

```bash
cd plate-mfe && bash scripts/build-all.sh
docker build -t plate-mfe:latest -f Dockerfile .
docker run -p 80:80 plate-mfe:latest
```

Backend services are deployed as individual Helm charts under `infra/helm/plate/`.
