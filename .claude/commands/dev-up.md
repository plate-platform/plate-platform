---
description: Start the full Plate Platform dev stack and verify all services come up healthy.
---

You are bringing up the Plate Platform local dev stack.

## Steps

1. **Pre-flight** — confirm we're at the repo root (`ls Makefile plate-mfe apis mcp-servers`). If not, refuse and tell the user.

2. **Check what's already running** — `make status`. If anything is already up on the platform's ports, report it and ASK before proceeding. Don't blindly start over a running stack — you'll lose state or hit port conflicts.

3. **Start the stack** — run `make dev` in the background. The Makefile launches:
   - All Go APIs (8081, 8085, 8086, 8088, 8089) — built first via `build-apis`
   - All MCP servers in SSE mode (8092, 8093, 8094)
   - All MFEs (3000–3007) + AI Chat API (3010)

4. **Wait for readiness** — `make dev` returns quickly because everything goes to background. Poll until all ports report listening, with a 60s timeout:
   ```
   for port in 3000 3001 3002 3003 3004 3005 3006 3007 3010 8081 8085 8086 8088 8089; do
     timeout 60 bash -c "until nc -z localhost $port; do sleep 1; done" && echo "✓ $port" || echo "✗ $port"
   done
   ```

5. **Health check** — once ports are up, curl:
   - `curl -s http://localhost:3010/health | jq '.mcpServers, .availableModels'` — MCP connections + model list
   - Each API root (`curl -s -o /dev/null -w "%{http_code}\n" http://localhost:808X/`)

6. **Tail logs for errors** — `tail -n 20 logs/*.log | grep -iE "error|panic|fatal" | head -20`. If empty, all good. If not, show the user.

7. **Summarize** — one final block with all URLs:
   ```
   Shell           → http://localhost:3000
   Workloads MFE   → http://localhost:3002
   ...
   AI Chat API     → http://localhost:3010/health (mcp: 3/3)
   ```

## Failure handling

- If `make dev` errors immediately, show the stderr — don't retry.
- If a port doesn't come up in 60s, tail the corresponding log file and surface the last error to the user. Do not loop forever.
- If MCP servers connect to AI Chat API as 0/3, that's a real failure — chat requests will 503. Surface it.
