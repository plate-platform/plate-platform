# Plate Platform — Business Strategy

> Analysis of what Plate is, where the value sits, and how to monetize it.
> Written: 2026-05-10

---

## What Plate Actually Is

Three things in one:

**1. An Internal Developer Platform (IDP)**
App onboarding, K8s deployments, infrastructure catalog, automation pipelines, quality assurance. This is the Backstage/Port/Cortex territory. Mature space, commoditizing fast.

**2. An AI-native platform assistant**
Plate Assistant (ai-chat-api + MCP servers) — the platform exposes itself as AI-callable tools. Every action a developer can do in the UI, an LLM can do too. Works from the browser, Claude Desktop, VS Code, Cursor, Cline. This is unique.

**3. An AI agent governance control plane**
Agent Factory — registry, governance, and lifecycle management for AI agents your teams are already building, across every provider. This is genuinely new territory.

---

## The Real Insight

We are at the same inflection point with AI agents that microservices were at in **2015**.

Back then: teams were spinning up services independently, costs were invisible, security didn't know what was talking to what. The companies that won built platform layers. Backstage was born from that pain — but 5 years *after* the explosion peaked.

**Agent Factory can be here before the AI agent explosion peaks.**

The pattern is identical:
- 2015: "We have 200 microservices and no registry" → Backstage
- 2026: "We have agents on AWS, Azure, GCP and nobody knows what they cost or what data they touch" → Agent Factory

---

## Open Source vs Enterprise

### Give away free (open source)

**The full IDP platform:**
- Shell, Workloads, Origin, Flows
- Plate Assistant + all MCP servers
- Assure — core features only (see table below)
- Basic Agent Factory: registry, teams, providers, tools, agents CRUD — single provider (kagent only)

**Why give this away?**

Because the IDP space is already commoditizing. Backstage has 1,000+ adopters and is free. Port, Cortex, Configure8 all compete here. You cannot win by charging for an IDP in 2026. You need adoption.

Every platform engineer who adopts the free IDP is a future Agent Factory buyer.

The MCP servers are the secret weapon here. Because Plate exposes itself as MCP tools, developers are *already using Plate through their AI coding assistants* before they even open the UI. Cursor user → runs `plate-workloads-mcp` → uses Plate daily → platform team wants governance → buys Agent Factory. That is the funnel.

---

### Charge for (enterprise)

**0. Assure — AI-powered and cloud browser features**

Assure's core (test project management, test suites, test cases, variables, environments, Playwright export, workspace test runner) is free. The expensive operations are enterprise-gated because they require paid external services — Browserbase cloud browser sessions and AI vision model calls.

| Assure Feature | Tier | Why |
|---|---|---|
| Test project / suite / case CRUD | OSS | No external cost |
| Variables & environments | OSS | No external cost |
| Playwright script import | OSS | No external cost |
| Workspace test runner (Maven/Gradle/pytest) | OSS | Local compute only |
| Test step execution (local browser) | OSS | Local Chrome, no Browserbase |
| **Test step execution (cloud browser)** | Enterprise | Browserbase session — pay per minute |
| **Browser recording** | Enterprise | Browserbase session — pay per minute |
| **Element picker** | Enterprise | Requires active Browserbase session |
| **AI test generation** | Enterprise | AI API call per generation (vision model) |
| **App analysis & scenario suggestions** | Enterprise | Browserbase session + AI vision call |
| **Autonomous goal-based testing** | Enterprise | Multi-turn AI vision loop + Browserbase — highest cost per run |
| **RAG-enhanced testing** | Enterprise | AI knowledge base indexing + retrieval per run |
| **Cost metrics dashboard** | Enterprise | Meaningful only when enterprise features in use |

The OSS tier still delivers real value — you can write, manage, and run tests against a local browser. Enterprise unlocks the AI-powered and cloud-browser features that make Assure genuinely powerful but genuinely costly.

**1. Agent Factory Multi-Cloud**

The open source version supports kagent only. Enterprise unlocks:
- AWS Bedrock agent discovery + import + invoke
- GCP Vertex AI agents
- Azure AI agents
- `POST /providers/:id/discover` — scan your cloud account, show what is running, import it

This is the feature that matters most to large companies. They already have agents on Bedrock. They do not want to rebuild everything on kagent. They want *governance* over what they already have.

**2. Blast Radius Analysis**

Before any agent goes to production, show security exactly what systems it can write to based on its tool configuration. Flag high-risk agents, require approval gates.

Banks and healthcare companies will pay for this alone. No competitor is building it. It turns Agent Factory into a security product, not just a DevOps product.

**3. Tool Access Recertification**

Quarterly SOC2/ISO27001-style workflow: every agent's tool access reviewed by its owner. Overdue reviews auto-deactivate the agent.

Unlocks regulated industry sales — financial services, healthcare, government.

**4. Agent SLOs + Alerting**

p95 latency, error rate, cost-per-invoke targets. Burn rate dashboards. Language every SRE already speaks.

**5. Model Upgrade Automation**

When Anthropic deprecates a model → auto-run eval suite against the replacement → show behaviour diff → require approval. Like Dependabot for LLM versions. Every team running agents at scale will hit this.

**6. Federated Agent Catalog**

Cross-team agent discovery. `GET /catalog/agents?capability=salesforce-query` — find what other teams built, fork it, do not rebuild. Internal npm for agents. Companies with 5+ product teams hit this immediately.

**7. Multi-agent Pipeline DAGs**

First-class Pipeline entity — agents calling agents, GitOps-managed, visually observable, re-runnable from any node. LangGraph does this in code. Nobody has made it a platform primitive.

**8. Audit Logs + Compliance Reports**

Every agent action, every tool call, every config change — immutable audit trail with export. Required for SOC2, ISO27001, FedRAMP.

**9. SaaS Managed Control Plane**

Run the Agent Factory control plane for customers. They connect their clusters and cloud accounts. Zero ops burden. This is where the recurring revenue is.

---

## OSS vs Enterprise Feature Table

| Feature | OSS | Enterprise |
|---|---|---|
| **Platform Core** | | |
| Shell + MFE architecture | ✓ | ✓ |
| Workloads — app onboarding + K8s deploy | ✓ | ✓ |
| Origin — infrastructure catalog | ✓ | ✓ |
| Flows — automation pipelines | ✓ | ✓ |
| Plate Assistant (AI chat + MCP) | ✓ | ✓ |
| MCP servers (workloads, origin, assure) | ✓ | ✓ |
| **Assure — Test Automation** | | |
| Test project / suite / case management | ✓ | ✓ |
| Variables, environments, Playwright export | ✓ | ✓ |
| Workspace test runner (Maven/Gradle/pytest) | ✓ | ✓ |
| Test execution with local browser | ✓ | ✓ |
| Cloud browser execution (Browserbase) | — | ✓ |
| Browser interaction recording | — | ✓ |
| Element picker (live browser) | — | ✓ |
| AI test generation from prompts | — | ✓ |
| App analysis + scenario suggestions | — | ✓ |
| Autonomous goal-based testing | — | ✓ |
| RAG-enhanced testing (knowledge base) | — | ✓ |
| Cost metrics dashboard | — | ✓ |
| **Agent Factory** | | |
| Teams, tools, registry CRUD | ✓ | ✓ |
| kagent provider (single K8s cluster) | ✓ | ✓ |
| AWS Bedrock provider | — | ✓ |
| GCP Vertex AI provider | — | ✓ |
| Azure AI provider | — | ✓ |
| Provider discover + import (existing agents) | — | ✓ |
| Blast radius analysis | — | ✓ |
| Agent SLOs + burn rate alerting | — | ✓ |
| Model upgrade automation | — | ✓ |
| Tool access recertification (SOC2) | — | ✓ |
| Audit logs + compliance reports | — | ✓ |
| Federated agent catalog (cross-team) | — | ✓ |
| Multi-agent pipeline DAGs | — | ✓ |
| Shadow mode / canary rollouts | — | ✓ |
| **Platform** | | |
| SaaS managed control plane | — | ✓ |
| SSO / SAML / enterprise RBAC | — | ✓ |
| SLA + enterprise support | — | ✓ |

---

## Competitive Position

| vs | What they do | Plate's edge |
|---|---|---|
| **Backstage** | Catalog + plugins | Works out of the box, AI-native, agent governance |
| **Port / Cortex** | Catalog + scorecards | Actually operates your platform, not just catalogs it |
| **LangSmith / Portkey** | Observe individual agents | Governs ALL agents across every cloud, GitOps-native |
| **AWS Bedrock console** | Manages Bedrock agents only | Multi-cloud: Bedrock + Vertex + Azure + kagent from one portal |
| **ArgoCD** | GitOps for apps | Plate extends GitOps to AI agents specifically |

No one else sits at the intersection of **IDP + AI assistant + agent governance**. The MCP architecture means the platform is already the tool surface for AI — competitors would have to rebuild from scratch to match that.

---

## What to Build Next (Priority Order for Monetization)

1. **`POST /providers/:id/discover`** — scan existing Bedrock/Vertex agents and import them. First Enterprise feature that sells itself in a demo.
2. **Blast Radius Analysis** — required for every enterprise security conversation.
3. **SaaS managed control plane** — the recurring revenue model.
4. **Tool Access Recertification** — compliance unlock for regulated industries.

---

*Go-to-market strategy to be added.*
