# Assure Autopilot — Comet Tree Extraction Pass (Perception First)

**Status: ✅ EXECUTED 2026-06-11 — all phases verified live.** V2 extraction (`ASSURE_TREE_V2`, **default on**; `=off` reverts to legacy) shipped in `services/comet.go`/`browserbase.go`/`ai.go`. Phase-0 confirmed H1 (4 duplicate "Post" nodes, inline ones occluded) + H4 (`contenteditable` body never marked) + H2 (icon-only buttons noise-filtered). Create-post now **passes end-to-end** in shadow AND enforce (`ASSURE_GROUNDING=on`, no streak stop); non-modal regression (search→stock page) passes; modal-open tree shrank 36% (occlusion-dropping). Click-Post `no_match` eliminated; only residual shadow line is the planner's invented `[placeholder=…]` habit on the composer-trigger *type* step (rescued by Tier-1; re-observe recovers it in enforce). Adjacent blocker found+fixed: Gemini structured-output was pinned to the autonomous schema, so `VerifyGoalCompletion` (confidence always 0 → every completion vetoed) and `VerifyStepCompletion` (success always false) silently failed — both now pin their own schema via `withGeminiResponseSchema`. `ASSURE_TREE_DEBUG=1` per-iteration dump retained. Deferred (documented, pre-existing): Go-side `rect` key-case mismatch (tree coordinates always zero), `href` guard fields never emitted, `visual-fallback-coords` mis-classified when Coordinate empty. Next: architecture Layer 2 (state-delta verification authoritative).

**Original plan below.** Targets `apis/assure` (Go, chromedp, Gemini planner).
**Why this first:** Layers 2/3/4 of the guardrail architecture (`docs/autopilot-guardrails-architecture.md`) are all *downstream of perception*. They verify, recover, and freeze actions over what the agent can **see** — the Comet tree. If the tree doesn't faithfully surface an interactable element, no layer can act on it. The agent cannot act on what it cannot perceive. Tree completeness is the foundational prerequisite.

**Companion docs:** `docs/autopilot-guardrails-architecture.md` (the full Tier-2 architecture + Appendix D amendments). Tier-2 **Layer 1 (grounding)** is already shipped in shadow mode (`services/grounding.go`) — this plan uses its shadow logging as the measurement instrument.

---

## 1. The concrete failure this unblocks

Goal: "create a post." Autopilot logs in, opens the composer (Tier-1 recovery), types the text — then the final **"click Post"** never submits: the modal stays open, no post is created. Run `7529f23b` trace, agent's own words:

> *"The Comet Tree contains one 'Post' button with ID 5, but this might be the button that opens the post creation modal, not the one inside it."*

Two failure shapes, both perception gaps:
1. **The collapsed composer trigger** ("What's happening?" row) — a non-semantic clickable `div` (`.composer-trigger-row`) that opens the editor. The planner couldn't target it by id and invented `[placeholder="What's happening?"]` (resolves to nothing → FC4/FC5).
2. **The modal's real submit button** — there are TWO "Post" affordances (the inline composer trigger's button vs. the open modal's submit). The tree exposed only one (ID 5, ambiguous/wrong), with no context to tell them apart, and the inline one is *behind the modal backdrop* (occluded, non-clickable).

This is **not** a verification bug — Tier-1 state verification correctly reported failure (the modal didn't close = not submitted). It is a perception gap: the agent never had a faithful, disambiguated handle on the modal's submit control.

---

## 2. How extraction works today (real anchors)

All in `services/comet.go`:

- **`JS_COMET_INIT` (comet.go:6)** — a `MutationObserver` stamps `data-comet-id` on **every** element as the DOM mutates. So most elements *are* marked.
- **`JS_INJECT_MARKERS` (comet.go:73)** — incremental backup sweep; passes for form elements, class-name buttons, `button`/`[role=button]`, `cursor:pointer` `div/span/section/main` with non-empty `innerText`, links/`[tabindex]`/`h3,h4,img`, and shadow-DOM roots.
- **`JS_EXTRACT_TREE` (comet.go:435)** — builds the JSON tree the planner sees. It collects `[data-comet-id]` elements and applies two filters, then emits a fixed node shape:
  - **Filter A — visibility (comet.go:462):** `isCSSVisible(el)` (Chrome `checkVisibility`, opacity+CSS).
  - **Filter B — noise (comet.go:476):** `if (!text && !ariaLabel && !name && !placeholder && role !== 'input' && role !== 'select') return;` — **drops any element with no text/label/name/placeholder unless it's an input/select.**
  - **Emitted node (comet.go:482):** `{ id, tag, role, text, label, placeholder, type, selector, rect }` (`selector` = `getRobustSelector`, comet.go:158).
- **Consumed:** `services/browserbase.go` evals `JS_EXTRACT_TREE` → `cometTreeJSON` (~2790), builds `cometMap` (~2831); the planner gets it via `DecideNextActionWithCometTree` (`services/ai.go:1634`), which **prioritizes + truncates** the tree (ai.go:1641-1731: caps ~200 nodes, 15000-char cap, heuristic add-to-cart>size>form ordering).

### Likely root causes (hypotheses — Phase 0 confirms which)
- **H1 (occlusion / no context):** Both "Post" affordances are marked + extracted, but the tree has **no signal that one is inside the open modal and the other is occluded behind the backdrop.** The planner can't choose; grounding can't prefer. *This is the strongest hypothesis* — the agent saw "a Post button," it just couldn't tell which.
- **H2 (noise filter, comet.go:476):** the composer trigger or a control with no direct text/aria gets dropped.
- **H3 (timing):** the modal-open elements only appear in the tree on the iteration *after* the modal opens; check the observe/decide ordering.
- **H4 (contenteditable):** the modal body is a `contenteditable` (not input/textarea) and isn't treated as input-like.

---

## 3. Plan

### Phase 0 — Diagnose (measure before changing) — **do this first**

Do not guess which elements are missing vs. ambiguous. Capture ground truth:

1. Add a temporary debug dump: when `ASSURE_TREE_DEBUG=1`, after `JS_EXTRACT_TREE` runs in the loop (browserbase.go ~2790), write the full `cometTreeJSON` to a file/log per step.
2. Run the create-post flow (operational setup in §5) and capture the tree **at the iteration where the composer modal is open**.
3. In a DevTools/headful session on `https://127.0.0.1:5001/stocks/dashboard` (logged in), open the composer and inspect the real DOM of: the composer trigger, the modal's Post button, the "Select a topic" control, the Title field, the body editor. Record for each: tag, role, classes, `data-comet-id` present?, `innerText`/aria, whether `isCSSVisible` true, whether occluded by the backdrop (`document.elementFromPoint(centerX,centerY)`).
4. Cross-reference: for each modal control, is it (a) **missing** from the extracted tree, (b) **present but undisambiguated** (duplicate "Post"), or (c) **present but mis-targeted by the planner**?

Output of Phase 0: a concrete table of which controls fall into (a)/(b)/(c). That determines exactly which of Phases 1/2 are needed. **The measurement instrument for the whole pass is Layer-1 shadow logging** (`[ground:shadow] … would no_match` in the log) — its rate on this flow is the before/after metric.

### Phase 1 — Close extraction gaps (only what Phase 0 proves missing)

In `JS_EXTRACT_TREE` (comet.go:435) and/or the marker passes (comet.go:73):
- **Relax Filter B (comet.go:476)** so a genuinely-clickable element isn't dropped for lack of text: keep an element when it is clickable (cursor:pointer, `role=button`, `onclick`, `contenteditable`, or matched a button/link marker pass) even with empty text — synthesize a label from `title`/nearest-label/child placeholder text.
- **Treat `[contenteditable=""]`/`[contenteditable=true]` as input-like** (H4): add to the form-element handling and don't noise-filter it; set `role:"textbox"`.
- **Composer-trigger case:** ensure a placeholder-styled child (e.g. "What's happening?") is surfaced on the clickable ancestor as `placeholder` or `text`, so the trigger is targetable by id.
- Verify portal/overlay modals are reached: `JS_EXTRACT_TREE` uses `document.querySelectorAll` so body-level portals are in scope; confirm the modal isn't in a closed shadow root (open shadow roots are already recursed at comet.go:501).

### Phase 2 — Disambiguate + de-occlude (the core fix for "two Post buttons") — **highest leverage**

Add **context fields** to each emitted node (comet.go:482) so the planner and grounding can pick the right one, and **drop/flag occluded controls** so the inline Post behind the modal is never offered:

- **`inDialog` (bool):** element is inside an open `[role=dialog]`/`[aria-modal=true]`/`dialog[open]`, OR inside a large fixed/absolute high-z overlay. (Reuse the overlay-detection shape already in `JS_OBSERVE_OVERLAYS`/the dismiss guard in `browserbase.go`.)
- **`occluded` (bool):** the element's center point is covered by a *different* element — `var t = document.elementFromPoint(cx, cy); occluded = !(el === t || el.contains(t) || t.contains(el));`. When a modal is open, every control behind the backdrop is occluded.
- **Policy:** when **any** modal/dialog is open, **exclude (or hard-deprioritize) occluded clickables** from the tree, and **boost in-dialog elements** in the ai.go prioritizer (ai.go:1641-1731). Result: with the composer modal open, the only "Post" the planner sees is the modal's — the inline trigger's Post is occluded and dropped. This solves duplicate-label disambiguation **generally**, with no app-specific code.
- Optionally add `containerLabel` (nearest landmark/section heading) for additional disambiguation context in the planner prompt.

### Phase 3 — Verify with the shadow instrument

1. Run create-post in **shadow** (default). Success = the composer trigger and the modal Post button now appear as comet-ids the planner targets; the `[ground:shadow] … would no_match` count on this flow drops toward 0; **the post actually completes** (modal closes, "…" appears in the feed).
2. Run in **enforce** (`ASSURE_GROUNDING=on`). Success = no `UNANCHORED`/no_match-streak stop on the composer or Post step; the run completes. This is the proof that grounding's enforce mode becomes viable once perception is complete.
3. Regression: run an e-commerce-style goal (or re-confirm the existing Tier-1 flows) to ensure the relaxed filter + occlusion policy didn't drop legitimately-actionable elements or bloat the tree past the token budget.

### Phase 4 — Rollout + interactions
- **Token budget:** more nodes = larger tree. The ai.go prioritizer (1641-1731) caps ~200 nodes / 15000 chars; ensure the new in-dialog/clickable elements are *boosted* (not truncated away), and that occlusion-dropping offsets the added clickables. Coordinate with the architecture doc's Layer-1 tree-prep change ("drop whole nodes but **never strip ids**").
- **Flag it:** gate the new extraction behavior behind an env flag (e.g. `ASSURE_TREE_V2=1`, default off → on after Phase 3) so it can ship dark and be compared, mirroring the grounding shadow approach.
- **Remove the Phase-0 debug dump** before commit (or leave behind `ASSURE_TREE_DEBUG`).

---

## 4. Files / anchors

- `services/comet.go` — `JS_EXTRACT_TREE` (435: filters 462/476, node shape 482), `JS_INJECT_MARKERS` (73), `JS_COMET_INIT` (6), `getRobustSelector` (158). **Primary edit site.**
- `services/browserbase.go` — `JS_EXTRACT_TREE` eval + `cometTreeJSON` (~2790), `cometMap` build (~2831). Overlay-detection JS to reuse: `JS_OBSERVE_OVERLAYS`/`observeOverlays` + the `JS_DISMISS_OVERLAYS` app-dialog guard (search `protected: app dialog`). Add the Phase-0 debug dump here.
- `services/ai.go` — `DecideNextActionWithCometTree` (1634), tree prioritize/truncate (1641-1731). Boost `inDialog` nodes; ensure new ids survive truncation.
- `services/grounding.go` — the Layer-1 shadow instrument (no change needed; it's the metric).
- `docs/autopilot-guardrails-architecture.md` — the layered architecture this unblocks.

---

## 5. Operational setup (the launch dance is non-obvious — replicate exactly)

The enterprise binary serves `:8085` and embeds OSS via go.work. It defaults to port 8081 and **overwrites AI/Browserbase keys from env**, so all secrets must be passed via env extracted from `config.yaml`. Auth must be disabled for direct curl.

```bash
# Build OSS + enterprise
cd /Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure && go build ./...
cd /Users/mithunchandramohan/Desktop/konsolinc/plate-platform-enterprise/apis/assure-enterprise && go build -o assure-enterprise ./cmd/assure-enterprise

# Launch :8085 in SHADOW (default). Secrets piped from config.yaml via eval (never printed).
DIR=/Users/mithunchandramohan/Desktop/konsolinc/plate-platform-enterprise/apis/assure-enterprise
CFG=/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/config.yaml
LOG=/Users/mithunchandramohan/Desktop/konsolinc/plate-platform-enterprise/logs/assure-enterprise.log
pkill -f "assure-enterprise$"; sleep 1
eval "$(python3 -c '
import yaml, shlex
c=yaml.safe_load(open("'"$CFG"'")) or {}
def g(*ks):
    x=c
    for k in ks:
        if not isinstance(x,dict): return ""
        x=x.get(k)
    return x or ""
for n,v in [("POSTGRES_DSN",g("database","postgres_dsn")),("BROWSERBASE_API_KEY",g("browserbase","api_key")),("BROWSERBASE_PROJECT_ID",g("browserbase","project_id")),("GEMINI_API_KEY",g("ai","gemini","api_key")),("GEMINI_MODEL",g("ai","gemini","model")),("OPENAI_API_KEY",g("ai","openai","api_key")),("ANTHROPIC_API_KEY",g("ai","anthropic","api_key"))]:
    if v: print("export %s=%s"%(n,shlex.quote(str(v))))
')"
( cd "$DIR" && ASSURE_CONFIG_FILE="$CFG" ASSURE_PORT=8085 PLATE_ENV=dev AUTH_ENABLED=false nohup ./assure-enterprise >> "$LOG" 2>&1 & )
# health: curl -s -o /dev/null -w '%{http_code}' http://localhost:8085/api/v1/test-projects  → 200

# Fire the create-post autopilot run (Stock App project)
PID=9681c41d-6760-4ad9-96f7-f054f5940042
curl -s -X POST http://localhost:8085/api/v1/execute-autonomous -H 'Content-Type: application/json' \
  -d "{\"goal\":\"Create a post in the community feed that says Tree test\",\"project_id\":\"$PID\",\"max_steps\":10,\"browser_type\":\"local\"}"

# Watch grounding verdicts (the metric) + behavior in the log
grep -E '\[ground:shadow\]|Collapsed-composer|State verification passed|protected:|Post button' "$LOG" | tail -40
```

- **Target app:** Voxvel stock/social app at `https://127.0.0.1:5001` (HTTPS self-signed → must use `browser_type:"local"`, which ignores cert errors; Browserbase cloud cannot reach localhost).
- **Login:** auto-login is wired via the project's `auth_config` + masked Variables `LOGIN_USER=rc123@gmail.com` / `LOGIN_PASSWORD=Test@1234`. Stock App project id `9681c41d-6760-4ad9-96f7-f054f5940042`.
- **Grounding flag:** `ASSURE_GROUNDING` = `off` | `shadow` (default) | `on` (enforce).
- **macOS gotcha:** AirPlay Receiver occupies port 5000; the app is on 5001.
- **Clean up** diagnostic scenarios after runs: `GET /api/v1/test-scenarios?project_id=$PID` then `DELETE /api/v1/test-scenarios/{id}` for the "Tree test"-named ones.

---

## 6. Definition of done
- Phase-0 table identifies exactly which modal controls were missing / undisambiguated / occluded.
- With the changes (flagged), a create-post autopilot run **completes the post** in shadow (modal closes, post in feed), and `[ground:shadow] would no_match` for this flow → ~0.
- Enforce mode (`ASSURE_GROUNDING=on`) completes the same flow without a no_match-streak stop.
- No regression / token-budget blowout on a non-modal flow.
- Then: the architecture's **Layer 2** (state-delta verification authoritative) is the natural next step, now over a faithful perception.

## 7. Out of scope
- iframes / cross-origin frames (FC13 — top-frame only, acknowledged).
- Closed shadow roots (only open roots are recursable).
- Stable comet-ids across snapshots (needed for Layer-4 freeze, a separate concern).
- Layers 2/3/4 themselves (this pass is the perception prerequisite that makes them effective).
