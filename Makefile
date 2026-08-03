# ─────────────────────────────────────────────────────────────────────────────
# Plate Platform — Local Development Makefile
# ─────────────────────────────────────────────────────────────────────────────
# Usage:
#   make dev           # start everything
#   make stop          # kill everything
#   make logs          # tail all log files
#   make status        # show which ports are listening
#
#   make dev-mfes      # MFEs + AI Chat API only
#   make dev-apis      # Go APIs only
#   make dev-mcp       # MCP servers only
#
#   make build-apis    # compile all Go binaries
#   make install       # install all npm + python deps
#   make port-forward  # set up K8s port-forwards (Gitea + ChartMuseum)
# ─────────────────────────────────────────────────────────────────────────────

ROOT     := $(shell pwd)
MFE_DIR  := $(ROOT)/plate-mfe
API_DIR  := $(ROOT)/apis
MCP_DIR  := $(ROOT)/mcp-servers
LOG_DIR  := $(ROOT)/logs

# ─── Secrets ─────────────────────────────────────────────────────────────────
# API keys live in a gitignored .env at the repo root — never in config.yaml.
# Copy .env.example to .env and fill it in; every recipe below inherits these.
# Lines are `KEY=value` (no `export`, no surrounding quotes needed).
-include $(ROOT)/.env
export

# ─── Colours ─────────────────────────────────────────────────────────────────
BOLD  := \033[1m
RESET := \033[0m
GREEN := \033[32m
CYAN  := \033[36m
YELLOW:= \033[33m
RED   := \033[31m
DIM   := \033[2m

.PHONY: all dev dev-force restart _check-ports check-keys stop logs status \
        dev-mfes dev-apis dev-mcp \
        build-apis install port-forward \
        install-mfes install-apis install-python \
        pull pull-latest sync \
        help

# ─────────────────────────────────────────────────────────────────────────────
# Default
# ─────────────────────────────────────────────────────────────────────────────
all: help

# ─────────────────────────────────────────────────────────────────────────────
# dev — start the full stack
# ─────────────────────────────────────────────────────────────────────────────
dev: _mklogdir _check-ports
	@echo "$(BOLD)$(GREEN)▶ Starting Plate Platform (full stack)$(RESET)"
	@$(MAKE) -j dev-apis dev-mcp dev-mfes

# Fail loudly when a port is already taken. Each service is launched detached
# with its output going to a log file, so an "address already in use" death is
# invisible — the port still answers (from the stale process) and every health
# check passes. That is how an 8-day-old cost-mfe kept serving a stale module
# graph through repeated restarts. Better to refuse to start than to lie.
_check-ports:
	@busy=""; \
	for port in 3000 3001 3002 3003 3004 3005 3006 3007 3008 3010 8081 8085 8086 8088 8089 8090 8092 8093 8094; do \
	  if lsof -nP -tiTCP:$$port -sTCP:LISTEN > /dev/null 2>&1; then busy="$$busy $$port"; fi; \
	done; \
	if [ -n "$$busy" ]; then \
	  echo "$(RED)■ Ports already in use:$$busy$(RESET)"; \
	  echo "  Those services would fail to start and the stale ones would keep serving."; \
	  echo "  Run $(BOLD)make stop$(RESET) first (or $(BOLD)make dev-force$(RESET) to start anyway)."; \
	  exit 1; \
	fi

# Escape hatch: start without the port pre-flight.
dev-force: _mklogdir
	@echo "$(BOLD)$(YELLOW)▶ Starting Plate Platform (skipping port check)$(RESET)"
	@$(MAKE) -j dev-apis dev-mcp dev-mfes

# ─────────────────────────────────────────────────────────────────────────────
# restart — stop and start the full stack
# ─────────────────────────────────────────────────────────────────────────────
restart: stop
	@echo "$(BOLD)$(GREEN)▶ Restarting Plate Platform (full stack)$(RESET)"
	@sleep 1
	@$(MAKE) dev

# ─────────────────────────────────────────────────────────────────────────────
# check-keys — report which secrets .env supplies, WITHOUT printing values
# ─────────────────────────────────────────────────────────────────────────────
check-keys:
	@echo "$(BOLD)Secrets from .env$(RESET)"
	@if [ ! -f $(ROOT)/.env ]; then \
	  echo "  $(RED)✗$(RESET) no .env — run: cp .env.example .env && $$EDITOR .env"; \
	  exit 1; \
	fi
	@for k in ANTHROPIC_API_KEY OPENAI_API_KEY GEMINI_API_KEY BROWSERBASE_API_KEY \
	          SUPABASE_KEY SUPABASE_SERVICE_KEY; do \
	  v=$$(eval echo \$$$$k); \
	  if [ -n "$$v" ]; then \
	    echo "  $(GREEN)●$(RESET) $$k $(DIM)set (%.d chars)$(RESET)" | sed "s/%.d/$${#v}/"; \
	  else \
	    echo "  $(YELLOW)○$(RESET) $$k $(DIM)empty$(RESET)"; \
	  fi; \
	done

# ─────────────────────────────────────────────────────────────────────────────
# MFEs  (ports 3000-3006 + AI Chat API 3010)
# ─────────────────────────────────────────────────────────────────────────────
dev-mfes: _mklogdir
	@echo "$(CYAN)▶ MFEs$(RESET)"
	@cd $(MFE_DIR)/shell         && npm run dev > $(LOG_DIR)/shell.log         2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/origin-mfe    && npm run dev > $(LOG_DIR)/origin.log        2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/workloads-mfe && npm run dev > $(LOG_DIR)/workloads.log     2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/assure-mfe    && npm run dev > $(LOG_DIR)/assure.log        2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/flows-mfe     && npm run dev > $(LOG_DIR)/flows.log         2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/plateai-mfe   && npm run dev > $(LOG_DIR)/plateai.log       2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/chat-mfe      && npm run dev > $(LOG_DIR)/chat.log          2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/agents-factory-mfe && npm run dev > $(LOG_DIR)/agents.log    2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(MFE_DIR)/cost-mfe      && npm run dev > $(LOG_DIR)/cost.log          2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@cd $(API_DIR)/ai-chat-api   && npm run dev > $(LOG_DIR)/ai-chat-api.log   2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@echo "  $(GREEN)✓$(RESET) Shell          → http://localhost:3000"
	@echo "  $(GREEN)✓$(RESET) Origin MFE     → http://localhost:3001"
	@echo "  $(GREEN)✓$(RESET) Workloads MFE  → http://localhost:3002"
	@echo "  $(GREEN)✓$(RESET) Assure MFE     → http://localhost:3003"
	@echo "  $(GREEN)✓$(RESET) Flows MFE      → http://localhost:3004"
	@echo "  $(GREEN)✓$(RESET) PlateAI MFE    → http://localhost:3005"
	@echo "  $(GREEN)✓$(RESET) Chat MFE       → http://localhost:3006"
	@echo "  $(GREEN)✓$(RESET) Agents Factory → http://localhost:3007"
	@echo "  $(GREEN)✓$(RESET) Cost MFE       → http://localhost:3008"
	@echo "  $(GREEN)✓$(RESET) AI Chat API    → http://localhost:3010"

# ─────────────────────────────────────────────────────────────────────────────
# Go APIs  (ports 8081 · 8085 · 8086 · 8088 · 8089)
# ─────────────────────────────────────────────────────────────────────────────
dev-apis: _mklogdir build-apis
	@echo "$(CYAN)▶ Go APIs$(RESET)"
	@cd $(API_DIR)/origin          && ./origin          serve > $(LOG_DIR)/api-origin.log          2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@cd $(API_DIR)/assure          && PLATE_ENV=$${PLATE_ENV:-dev} ./assure serve > $(LOG_DIR)/api-assure.log 2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@cd $(API_DIR)/flows           && ./flows           serve > $(LOG_DIR)/api-flows.log           2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@cd $(API_DIR)/workloads       && ./workloads       serve > $(LOG_DIR)/api-workloads.log       2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@cd $(API_DIR)/agents-factory  && ./agents-factory  serve > $(LOG_DIR)/api-agents-factory.log  2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@cd $(API_DIR)/cost-api        && ./cost-api        serve > $(LOG_DIR)/api-cost.log            2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@echo "  $(GREEN)✓$(RESET) Origin API       → http://localhost:8081"
	@echo "  $(GREEN)✓$(RESET) Assure API       → http://localhost:8085"
	@echo "  $(GREEN)✓$(RESET) Flows API        → http://localhost:8086"
	@echo "  $(GREEN)✓$(RESET) Workloads API    → http://localhost:8088"
	@echo "  $(GREEN)✓$(RESET) Agents Factory   → http://localhost:8089"
	@echo "  $(GREEN)✓$(RESET) Cost API         → http://localhost:8090"

# ─────────────────────────────────────────────────────────────────────────────
# MCP Servers  (stdio mode — started on-demand by clients; SSE mode optional)
# ─────────────────────────────────────────────────────────────────────────────
dev-mcp: _mklogdir
	@echo "$(CYAN)▶ MCP Servers (SSE mode)$(RESET)"
	@( cd $(MCP_DIR)/plate-workloads-mcp && \
	  [ -d .venv ] || python3 -m venv .venv && \
	  .venv/bin/pip install -q --no-input -e . && \
	  MCP_TRANSPORT=sse MCP_PORT=8092 .venv/bin/plate-workloads-mcp \
	) > $(LOG_DIR)/mcp-workloads.log 2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@( cd $(MCP_DIR)/plate-origin-mcp && \
	  [ -d .venv ] || python3 -m venv .venv && \
	  .venv/bin/pip install -q --no-input -e . && \
	  MCP_TRANSPORT=sse MCP_PORT=8093 .venv/bin/plate-origin-mcp \
	) > $(LOG_DIR)/mcp-origin.log 2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@( cd $(MCP_DIR)/plate-assure-mcp && \
	  [ -d .venv ] || python3 -m venv .venv && \
	  .venv/bin/pip install -q --no-input -e . && \
	  MCP_TRANSPORT=sse MCP_PORT=8094 .venv/bin/plate-assure-mcp \
	) > $(LOG_DIR)/mcp-assure.log 2>&1 </dev/null & echo $$! >> $(LOG_DIR)/.pids
	@echo "  $(GREEN)✓$(RESET) MCP Workloads  → http://localhost:8092/sse"
	@echo "  $(GREEN)✓$(RESET) MCP Origin     → http://localhost:8093/sse"
	@echo "  $(GREEN)✓$(RESET) MCP Assure     → http://localhost:8094/sse"

# ─────────────────────────────────────────────────────────────────────────────
# Stop everything
# ─────────────────────────────────────────────────────────────────────────────
stop:
	@echo "$(RED)■ Stopping all services$(RESET)"
	@if [ -f $(LOG_DIR)/.pids ]; then \
	  while read pid; do \
	    kill "$$pid" 2>/dev/null && echo "  killed $$pid" || true; \
	  done < $(LOG_DIR)/.pids; \
	  rm -f $(LOG_DIR)/.pids; \
	fi
	@# Also kill by port in case pids drifted. -sTCP:LISTEN matters: a bare
	@# `lsof -ti tcp:PORT` also matches CLIENTS connected to that port (the MCP
	@# servers hold connections to assure-api on 8085), so it would kill the
	@# wrong process and leave the real listener running.
	@for port in 3000 3001 3002 3003 3004 3005 3006 3007 3008 3010 8081 8085 8086 8088 8089 8090 8092 8093 8094; do \
	  lsof -nP -tiTCP:$$port -sTCP:LISTEN 2>/dev/null | xargs kill 2>/dev/null || true; \
	done
	@echo "  $(GREEN)✓$(RESET) All services stopped"

# ─────────────────────────────────────────────────────────────────────────────
# Logs
# ─────────────────────────────────────────────────────────────────────────────
logs:
	@tail -f $(LOG_DIR)/*.log 2>/dev/null || echo "No log files found — run 'make dev' first"

logs-%:
	@tail -f $(LOG_DIR)/$*.log 2>/dev/null || echo "No log file for $*"

# ─────────────────────────────────────────────────────────────────────────────
# Status
# ─────────────────────────────────────────────────────────────────────────────
status:
	@echo "$(BOLD)Plate Platform — Port Status$(RESET)"
	@echo ""
	@printf "  %-22s %s\n" "Service" "Status"
	@printf "  %-22s %s\n" "──────────────────────" "──────"
	@for entry in \
	  "Shell:3000" \
	  "Origin MFE:3001" \
	  "Workloads MFE:3002" \
	  "Assure MFE:3003" \
	  "Flows MFE:3004" \
	  "PlateAI MFE:3005" \
	  "Chat MFE:3006" \
	  "Agents Factory MFE:3007" \
	  "Cost MFE:3008" \
	  "AI Chat API:3010" \
	  "Origin API:8081" \
	  "Assure API:8085" \
	  "Flows API:8086" \
	  "Workloads API:8088" \
	  "Agents Factory API:8089" \
	  "Cost API:8090" \
	  "MCP Workloads:8092" \
	  "MCP Origin:8093" \
	  "MCP Assure:8094"; do \
	  name=$$(echo $$entry | cut -d: -f1); \
	  port=$$(echo $$entry | cut -d: -f2); \
	  if lsof -nP -tiTCP:$$port -sTCP:LISTEN > /dev/null 2>&1; then \
	    printf "  $(GREEN)●$(RESET) %-20s $(GREEN)listening :$$port$(RESET)\n" "$$name"; \
	  else \
	    printf "  $(RED)○$(RESET) %-20s $(RED)offline$(RESET)\n" "$$name"; \
	  fi; \
	done

# ─────────────────────────────────────────────────────────────────────────────
# Build Go binaries
# ─────────────────────────────────────────────────────────────────────────────
build-apis:
	@echo "$(CYAN)▶ Building Go APIs$(RESET)"
	@cd $(API_DIR)/origin         && go build -o origin         . && echo "  $(GREEN)✓$(RESET) origin"
	@cd $(API_DIR)/assure         && go build -o assure         . && echo "  $(GREEN)✓$(RESET) assure"
	@cd $(API_DIR)/flows          && go build -o flows          . && echo "  $(GREEN)✓$(RESET) flows"
	@cd $(API_DIR)/workloads      && go build -o workloads      . && echo "  $(GREEN)✓$(RESET) workloads"
	@cd $(API_DIR)/agents-factory && go build -o agents-factory . && echo "  $(GREEN)✓$(RESET) agents-factory"
	@cd $(API_DIR)/cost-api       && go build -o cost-api       . && echo "  $(GREEN)✓$(RESET) cost-api"

# ─────────────────────────────────────────────────────────────────────────────
# Install dependencies
# ─────────────────────────────────────────────────────────────────────────────
install: install-mfes install-python
	@echo "$(GREEN)✓ All dependencies installed$(RESET)"

install-mfes:
	@echo "$(CYAN)▶ Installing MFE dependencies$(RESET)"
	@for mfe in shell origin-mfe workloads-mfe assure-mfe flows-mfe plateai-mfe chat-mfe agents-factory-mfe cost-mfe; do \
	  echo "  npm install → $$mfe"; \
	  cd $(MFE_DIR)/$$mfe && npm install --silent; \
	done
	@echo "  npm install → ai-chat-api"
	@cd $(API_DIR)/ai-chat-api && npm install --silent

install-python:
	@echo "$(CYAN)▶ Installing Python dependencies$(RESET)"
	@for dir in $(MCP_DIR)/plate-workloads-mcp $(MCP_DIR)/plate-origin-mcp $(MCP_DIR)/plate-assure-mcp; do \
	  name=$$(basename $$dir); \
	  echo "  venv + pip install → $$name"; \
	  cd $$dir && python3 -m venv --clear .venv && .venv/bin/pip install -q --no-input -e .; \
	done

# ─────────────────────────────────────────────────────────────────────────────
# Pull umbrella + all submodules to their pinned commits
# ─────────────────────────────────────────────────────────────────────────────
pull:
	@echo "$(CYAN)▶ Pulling umbrella + submodules (pinned commits)$(RESET)"
	@git pull --recurse-submodules
	@git submodule update --init --recursive
	@echo "  $(GREEN)✓$(RESET) Umbrella + submodules synced"

# Advance each submodule to the tip of its own main (not the pinned commit)
pull-latest:
	@echo "$(CYAN)▶ Pulling latest from each submodule's main branch$(RESET)"
	@git pull
	@git submodule update --init --recursive --remote --merge
	@echo "  $(YELLOW)!$(RESET) Submodules are now at their remote tips — umbrella pointers may need bumping"

# ─────────────────────────────────────────────────────────────────────────────
# sync — workspace setup target for devs
#
#   make sync                 # umbrella + every submodule on `main`, ff to origin
#   make sync BRANCH=feature  # same but each submodule checks out BRANCH (falls
#                             # back to main if BRANCH doesn't exist in that repo)
#
# Differs from `pull` / `pull-latest`: leaves every submodule ON A BRANCH (not
# detached HEAD), fast-forwarded to origin — devs can immediately edit + push.
# Refuses to overwrite uncommitted changes.
# ─────────────────────────────────────────────────────────────────────────────
BRANCH ?= main

sync:
	@echo "$(BOLD)$(GREEN)▶ Syncing workspace (umbrella + submodules → $(BRANCH))$(RESET)"
	@# 1. Refuse if umbrella has uncommitted changes
	@if ! git diff --quiet || ! git diff --cached --quiet; then \
	  echo "$(RED)✗$(RESET) Umbrella has uncommitted changes. Commit or stash first."; \
	  git status --short; \
	  exit 1; \
	fi
	@# 2. Refuse if any submodule has uncommitted changes
	@dirty=$$(git submodule foreach --quiet --recursive 'git diff --quiet && git diff --cached --quiet || echo "$$displaypath"'); \
	if [ -n "$$dirty" ]; then \
	  echo "$(RED)✗$(RESET) The following submodules have uncommitted changes — commit or stash first:"; \
	  echo "$$dirty" | sed 's/^/    /'; \
	  exit 1; \
	fi
	@# 3. Update umbrella
	@echo "$(CYAN)[1/3]$(RESET) Umbrella: checkout $(BRANCH) + pull --ff-only"
	@git checkout $(BRANCH) 2>/dev/null || git checkout main
	@git pull --ff-only origin $$(git rev-parse --abbrev-ref HEAD)
	@# 4. Ensure submodules exist at their pinned SHAs
	@echo "$(CYAN)[2/3]$(RESET) Submodules: init + update to umbrella-pinned SHAs"
	@git submodule update --init --recursive
	@# 5. For each submodule: checkout BRANCH (or main fallback) and ff-pull
	@echo "$(CYAN)[3/3]$(RESET) Submodules: checkout branch + fast-forward"
	@git submodule foreach --quiet --recursive ' \
	  target="$(BRANCH)"; \
	  if ! git show-ref --verify --quiet "refs/heads/$$target" && \
	     ! git ls-remote --exit-code --heads origin "$$target" >/dev/null 2>&1; then \
	    echo "  $$displaypath: branch $$target not found, using main"; \
	    target=main; \
	  fi; \
	  if git show-ref --verify --quiet "refs/heads/$$target"; then \
	    git checkout -q "$$target"; \
	  else \
	    git checkout -q -b "$$target" "origin/$$target"; \
	  fi; \
	  git pull --ff-only origin "$$target" >/dev/null 2>&1 && \
	    echo "  $(GREEN)✓$(RESET) $$displaypath → $$target ($$(git rev-parse --short HEAD))" || \
	    echo "  $(YELLOW)!$(RESET) $$displaypath → $$target (ff failed; local diverged from origin)" \
	'
	@echo "$(BOLD)$(GREEN)✓ Workspace synced — every submodule is on a branch, ready to edit.$(RESET)"
	@echo "$(DIM)Note: umbrella pointers may now differ from submodule tips. Run 'git status' to see; commit a bump if intended.$(RESET)"

# ─────────────────────────────────────────────────────────────────────────────
# Kubernetes port-forwards (Gitea + ChartMuseum)
# ─────────────────────────────────────────────────────────────────────────────
port-forward: _mklogdir
	@echo "$(CYAN)▶ Setting up K8s port-forwards$(RESET)"
	@kubectl port-forward svc/chartmuseum -n chartmuseum 8090:8080 --address 127.0.0.1 \
	  > $(LOG_DIR)/pf-chartmuseum.log 2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@kubectl port-forward svc/gitea-http   -n gitea      3180:3000 --address 127.0.0.1 \
	  > $(LOG_DIR)/pf-gitea.log      2>&1 & echo $$! >> $(LOG_DIR)/.pids
	@echo "  $(GREEN)✓$(RESET) ChartMuseum    → http://localhost:8090"
	@echo "  $(GREEN)✓$(RESET) Gitea          → http://localhost:3180"

# ─────────────────────────────────────────────────────────────────────────────
# Internal helpers
# ─────────────────────────────────────────────────────────────────────────────
_mklogdir:
	@mkdir -p $(LOG_DIR)

# ─────────────────────────────────────────────────────────────────────────────
# Help
# ─────────────────────────────────────────────────────────────────────────────
help:
	@echo ""
	@echo "$(BOLD)Plate Platform — Makefile$(RESET)"
	@echo ""
	@echo "$(BOLD)FULL STACK$(RESET)"
	@echo "  make dev              Start everything (MFEs + APIs + MCP)"
	@echo "  make restart          Stop and restart everything"
	@echo "  make stop             Kill all running services"
	@echo "  make status           Show which ports are listening"
	@echo "  make logs             Tail all log files"
	@echo "  make logs-workloads   Tail a specific service log"
	@echo ""
	@echo "$(BOLD)INDIVIDUAL GROUPS$(RESET)"
	@echo "  make dev-mfes         Shell + all MFEs + AI Chat API (3000-3007, 3010)"
	@echo "  make dev-apis         Go APIs (8081, 8085, 8086, 8088)"
	@echo "  make dev-mcp          MCP servers in SSE mode (8092-8094)"
	@echo "  make port-forward     K8s port-forwards (Gitea :3180, ChartMuseum :8090)"
	@echo ""
	@echo "$(BOLD)BUILD / INSTALL$(RESET)"
	@echo "  make build-apis       Compile all Go binaries"
	@echo "  make install          Install all npm + Python deps"
	@echo "  make install-mfes     npm install for all MFEs"
	@echo "  make install-python   pip install for MCP servers"
	@echo ""
	@echo "$(BOLD)GIT$(RESET)"
	@echo "  make pull             Pull umbrella + sync submodules to pinned commits"
	@echo "  make pull-latest      Advance each submodule to its remote main tip"
	@echo "  make sync [BRANCH=x]  Dev workspace setup: umbrella + every submodule on a branch (default main), ff to origin"
	@echo ""
	@echo "$(BOLD)PORTS$(RESET)"
	@echo "  3000  Shell           3001  Origin MFE      3002  Workloads MFE"
	@echo "  3003  Assure MFE      3004  Flows MFE       3005  PlateAI MFE"
	@echo "  3006  Chat MFE        3007  Agents MFE      3010  AI Chat API"
	@echo "  3180  Gitea (pf)"
	@echo "  8081  Origin API      8085  Assure API      8086  Flows API"
	@echo "  8088  Workloads API   8090  ChartMuseum (pf)"
	@echo "  8092  MCP Workloads   8093  MCP Origin      8094  MCP Assure"
	@echo ""
