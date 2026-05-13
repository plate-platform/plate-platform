---
description: Check which Plate Platform services are running locally, on which ports, and whether they respond to health checks.
---

You are checking the running state of the Plate Platform local dev stack.

Run these checks in parallel and summarize the result as a compact table:

1. **Listening ports** — `make status` from the repo root (uses lsof under the hood).
2. **Health probes** — curl each known service with `--max-time 2`:
   - MFEs (HTTP 200 = up): 3000 shell, 3001 origin, 3002 workloads, 3003 assure, 3004 flows, 3005 plateai, 3006 chat, 3007 agents-factory
   - APIs (look for /health or root): 8081 origin, 8085 assure, 8086 flows, 8088 workloads, 8089 agents-factory
   - AI Chat API: `curl -s http://localhost:3010/health | jq` — reports `mcpServers` + `availableModels`
   - MCP SSE (if running): 8092 workloads, 8093 origin, 8094 assure
3. **Log file sizes** — `ls -lah logs/*.log 2>/dev/null` to spot recently-failed services (size 0 or stale).

**Output format** — one line per service:

```
✓ shell        :3000  up
✗ workloads    :8088  down — last log line: "panic: ..."
✓ ai-chat-api  :3010  up    (mcp: 3/3, models: claude+gemini+ollama)
```

If a service is down, fetch the last 5 lines of its log file from `logs/` and quote any error.

Do not start anything — this is read-only diagnostics. If the user wants to start the stack, point them at `make dev` or `/dev-up`.
