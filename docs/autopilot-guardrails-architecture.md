# Assure Autopilot — Durable Architecture: Grounded Discovery, Deterministic Replay

**Build status (2026-06-11):**
- **Layer 1 perception prerequisite** — shipped (`ASSURE_TREE_V2`, default on). See `docs/autopilot-tree-extraction-plan.md`.
- **Layer 1 grounded action space** — shipped behind `ASSURE_GROUNDING` (`off|shadow|on`, **default shadow**). `services/grounding.go` (`classifyGrounding` by comet-id membership / live selector match). The Layer-1 *core* (critic's "build first") is now complete: the planner prompt no longer mandates selector invention — it targets by Comet id, may use a robust selector only as a last resort for a *seen* element with no comet-id, and emits `action:"no_match"` otherwise; `no_match` is handled **universally** (all modes) as a re-observe + re-prompt that folds into the streak + progress-guard buckets (never the old "unknown action" error). Enforce mode additionally rewrites an unanchored element-action to a re-observe instead of executing a fabricated selector (FC4/FC5). Verified live: default-config and full-enforce (grounding+state-verify+guard) create-post both complete; an impossible goal stops with a precise reason. Deferred refinements (not blocking): `ValidateAndEnrichStep`→`ErrUnanchoredTarget` hardening of the non-autonomous executor path, `ExecuteClick` observed-alt-selector reordering, and the pre-existing `visual-fallback-coords`-with-empty-Coordinate mis-classification.
- **Layer 2 state-delta verification** — shipped behind `ASSURE_STATE_VERIFY` (`off|shadow|on`, **default shadow**). New file `services/state_verify.go` (`ObservedState`, `ComputeStateDelta`, `classifyEffect`, `VerifyByState`, `JS_SETTLE_INIT`, `JS_OBSERVE_STATE`, `captureObservedState`); wired into `ExecuteAutonomously` verify region; `TestStep.ExpectedEffect` added. Verified live: shadow verdicts matched legacy on create-post; **enforce (`on`) completes create-post and the search→stock regression deterministically** (Pass skips pixels; a real submit-with-error false-fail was found and fixed during ON-mode testing — positive signals now precede `ErrorAppeared`, and "search result" clicks classify as `navigates` not `submits_form`). Settle gate accepts `interactive` readyState + excludes hot/live containers (FC11) so the ticker app settles immediately. Default stays **shadow** pending a longer verdict-vs-legacy comparison window; flip to `on` per-scenario or globally once shadow logs are clean across more flows.
- **Layer 3 progress guard + intent** — shipped behind `ASSURE_PROGRESS_GUARD` (`off|shadow|on`, **default shadow**). New file `services/progress_guard.go` (`progressGuard` with a **windowed** recent-signature set, `stateSignature` = route+dialogCount+editableFocus+scrollY/100, `recordStep`, `bump`, `inferIntent`); wired into `ExecuteAutonomously` (intent inference, per-step sig capture, step-end fold, `bump()` at the two enforce-grounding `continue` points for FC12 aggregation, stop with `RunFlag(progress_stalled)` surfaced via `Results["flags"]`). `models.TestStep.Intent`, `TestRun.Flags`, `AgentAction.Flag`, `ActionIntent`, `RunFlag` added (no migration — `Flags` rides the `Results` JSON). Verified live: an impossible goal stops at step 8/15 with "progress stalled: no observable progress across 3 consecutive steps" (full enforce stack: grounding+state-verify+guard) instead of a silent max-steps burn; healthy create-post + search flows pass with **no false-stop**. The key design refinement vs the doc: progress = reaching a state **not in the recent window** (not merely ≠ the previous step), which catches the open↔close / A↔B **oscillation flap** the doc's "N identical sigs" check would miss; `scrollY` in the signature catches the stuck-scroll flap; type/fill/select always count as progress (FC9). Review caught + fixed: `bump()` was initially unwired (FC12 mixed-livelock gap) and non-Enter `press_key` was wrongly eligible. Default stays shadow pending a wider window.
- **Layer 4 discovery→freeze→replay** — shipped. **Freeze** (`ASSURE_FREEZE`, default on, write-only): every verified-successful discovery step is stamped with `ResolvedHandle` (the durable selector/coordinate that provably worked + element identity from the snapshot; comet-ids and the `visual-fallback-coords` sentinel are never frozen as selectors) and `PostState` (lean fingerprint: route, title, dialog count, editable focus — no tree hashes/pHash/absolute collection counts per the design-review cuts/FC10), persisted through the existing `GeneratedSteps` JSON (no migration). New files `services/freeze.go` + `services/replay.go`. **Replay**: `POST /execute-autonomous` with `scenario_id` routes a frozen scenario to `ReplayAutonomous` — **no LLM in the loop** (TokenUsage stays 0): resolution seeds from the frozen handle, the Layer-2 delta oracle + hard `DialogCount` assert judge each step (URL/focus soft-flagged), the collapsed-composer reveal is the deterministic type recovery, and per Appendix D drift is **fail-by-default** (selector rot heals silently via handle re-freeze only; effect-failure = test failure, PostState never overwritten). Verified live: discovery froze the create-post flow (incl. the FC6 oracle `d=1→d=0` on the Post click and a coordinate-strategy handle for the selectorless composer trigger), then **three consecutive replays passed 4/4 with `tokens: 0`**; pre-fix replays failed with precise fail-by-default reasons rather than re-planning. Deferred: replay SSE step-streaming, recorder-path freeze enrichment, exporter preferring `ResolvedHandle` (§6 deferred list).

**Status:** Decision-ready design. Targets `apis/assure` (Go, chromedp, Gemini planner).
**Author context:** Integrates four independently-designed guardrail layers into one coherent loop.
**Scope discipline:** A small set of structural rails that kill whole failure *classes*. Not a multi-quarter platform — see §7 for what we deliberately do not build.

---

## 1. Architectural principle

**Plan freely, act within rails; discover once, replay deterministically.**

The Gemini planner remains free to reason over a screenshot + a distilled element tree and propose intent — but it no longer *authors selector strings the system trusts*, *judges its own success by pixels*, *tears down state it just created*, or *loops without progress*. Instead: (1) every element-touching action must resolve to a **handle that was actually observed** in the snapshot the model saw (Layer 1 — grounded action space); (2) success/failure is a **pure function of typed state deltas** captured before/after each action, with the screenshot auditor demoted to a tiebreak (Layer 2 — state-based verification); (3) recovery is **intent-scoped and non-destructive**, never closing a surface the current step just opened, and a **progress guard** turns silent no-op loops into precise stops (Layer 3); (4) a successful run is a **discovery** phase whose only durable output is a **frozen, self-describing test** that replays with **no LLM in the loop** — and since the planner is the single source of run-to-run nondeterminism, removing it from replay is the structural cure for the cross-cutting failure (Layer 4 — discovery→freeze). The LLM returns only when a frozen step genuinely diverges from its recorded fingerprint (real app drift), and any re-decision re-freezes that step.

The unifying insight behind all four layers: the failures are not per-`(verb × element)` bugs to be patched — they are consequences of an **unbounded, stochastic decision surface**. Every rail below replaces a string/pixel/keyword heuristic with a function over **observed state**, so it fires identically across e-commerce, social, flights, brand-new apps, and repo-imported tests.

---

## 2. Shared data model

All four layers key off **one snapshot per iteration** and **one frozen handle per executed step**. Two of the layers independently proposed an `ElementHandle`; we unify them into a single struct that serves both grounding (Layer 1, runtime-only) and freezing (Layer 4, persisted). These live in `models/models.go` (persisted shapes) and `services/comet.go` / `services/browserbase.go` (runtime shapes).

### 2.1 The observed model (runtime, per-iteration — Layers 1 & 2)

```go
// services/browserbase.go — replaces the inline cometMap at ~2831 and the
// 4-field overlayObs at ~711. Single source of truth for ONE decide/execute iteration.

type ElementHandle struct {
    CometID        string  // the data-comet-id assigned this snapshot
    RobustSelector string  // getRobustSelector() output from JS_EXTRACT_TREE (comet.go:479)
    Rect           Rect    // bbox from JS_EXTRACT_TREE (comet.go:491)
    Tag, Role      string
    Text, Label    string
    Placeholder    string
    InputType      string  // input "type" attr; distinguishes input-capable nodes
}

type ObservedModel struct {
    SnapshotID   string                   // sha256(cometTreeJSON) — stable id for THIS iteration
    ByID         map[string]ElementHandle // every node parsed from the tree (superset of presented)
    PresentedIDs map[string]bool          // the subset of ids actually shown to the planner
}

// Captured by JS_OBSERVE_STATE (extends JS_OBSERVE_OVERLAYS, browserbase.go:685).
type ObservedState struct {
    Route            string             // normalizeStateURL(location.href)
    Title            string
    DialogCount      int
    Dialogs          []DialogObs
    EditableFocus    bool
    FocusedField     *FieldObs
    Landmarks        map[string]bool    // signature-hash -> visible (toasts, errors, primary buttons, confirmations)
    CollectionCounts map[string]int     // named repeated-region -> count (cart rows, result rows, feed posts)
    Settle           SettleObs
    CapturedAt       time.Time
}

type DialogObs struct {
    ID             string
    Role           string
    Nuisance       bool        // structural classification (consent/newsletter/cookie shape)
    OpenedThisStep bool        // diffed against beforeState by identity (bbox+role+textHash), NOT wall-clock
    BBox           BoundingBox
    TextHash       string
}

type FieldObs struct { Tag, Name string; ValueLen int; Required, Disabled bool }
type SettleObs struct { ReadyState string; InflightRequests int; LastMutationAgeMs int }

// Pure function: ComputeStateDelta(before, after) StateDelta.
type StateDelta struct {
    URLChanged, DialogAppeared, DialogClosed                 bool
    FocusEnteredInput, FieldValueGrew                        bool
    ToastAppeared, ErrorAppeared                             bool
    CollectionGrew, CollectionShrank                         bool
    LandmarkAppeared, LandmarkDisappeared, NoVisibleChange   bool
    ChangedCollections                                       []string
}
```

### 2.2 The action contract (planner boundary — Layers 1, 2, 3)

```go
type ActionVocab string // FIXED enum — unknown verb is rejected
const (
    VClick ActionVocab = "click"; VType = "type"; VSelect = "select"
    VPressKey = "press_key"; VNavigate = "navigate"; VScroll = "scroll"
    VWait = "wait"; VSwitchTab = "switch_tab"; VDone = "done"; VNoMatch = "no_match"
)

// GroundedAction is what the executor receives. The planner's raw selector string
// is NEVER carried here as authoritative — Handle is, or the verb is NoMatch.
type GroundedAction struct {
    Verb     ActionVocab
    Handle   *ElementHandle    // REQUIRED for click/type/select; nil otherwise
    Value    string
    Reason   string
    Intent   *ActionIntent     // Layer 3 — declared expected surface delta
    Expected ExpectedEffect    // Layer 2 — declared/inferred effect class
}

// Layer 3 — recovery scoping. Persisted on TestStep so replay re-uses it.
type ActionIntent struct {
    Kind               string // open_surface|close_surface|navigate|fill_field|submit|dismiss_blocker|inspect
    ExpectSurfaceDelta int    // +1 opens a modal, -1 closes one, 0 none
    SurfaceTag         string // free-text e.g. "composer","login" — logging only
}

// Layer 2 — verification predicate selector. Persisted so replay re-verifies identically.
type ExpectedEffect string // opens_surface|closes_surface|submits_form|fills_field|navigates|
                           // mutates_collection|selects_option|dismisses|observe_only
```

### 2.3 The frozen artifact (persisted — Layer 4)

Two pointer fields added to `models.TestStep` (both `omitempty`, so recorded/imported/legacy steps are unaffected, and `GeneratedSteps` is already persisted as JSON — **no schema migration**):

```go
// models/models.go — added to TestStep
ResolvedHandle *ElementHandle  `json:"resolved_handle,omitempty"` // the handle that PROVABLY worked
PostState      *StepFingerprint`json:"post_state,omitempty"`      // deterministic replay oracle
Intent         *ActionIntent   `json:"intent,omitempty"`          // Layer 3, frozen
ExpectedEffect ExpectedEffect  `json:"expected_effect,omitempty"` // Layer 2, frozen

type ElementHandle struct {  // the PERSISTED superset (Layer 1 runtime handle is a subset)
    CometID        string             `json:"comet_id,omitempty"`
    TagName        string             `json:"tag_name"`
    Role           string             `json:"role,omitempty"`
    Text           string             `json:"text,omitempty"`
    AriaLabel      string             `json:"aria_label,omitempty"`
    Placeholder    string             `json:"placeholder,omitempty"`
    InputType      string             `json:"input_type,omitempty"`
    BoundingBox    BoundingBox        `json:"bounding_box"`
    ResolvedSelector string           `json:"resolved_selector"`  // the selector that WON at execution
    ResolvedStrategy string           `json:"resolved_strategy"`  // sandwich|standard|search|javascript|text_spatial|coordinate
    Candidates     []SelectorCandidate`json:"candidates,omitempty"` // ranked fallbacks (freeze-time only)
    Coordinate     []int              `json:"coordinate,omitempty"` // last-resort fallback
    CapturedAt     time.Time          `json:"captured_at"`
}

type StepFingerprint struct {
    URL              string `json:"url"`
    DialogCount      int    `json:"dialog_count"`
    EditableFocus    bool   `json:"editable_focus"`
    Title            string `json:"title,omitempty"`
    TreeSigHash      string `json:"tree_sig_hash"`       // hash of sorted comet-id set + count
    TreeElementCount int    `json:"tree_element_count"`
    ScreenshotPHash  string `json:"screenshot_phash,omitempty"`
    Collections      map[string]int `json:"collections,omitempty"` // Layer 2 counts, frozen for replay
}
```

`StepFingerprint` is `ObservedState` distilled to the cheap, stable signals worth asserting on replay. `ResolvedHandle.BoundingBox` reuses the existing `BoundingBox`; `Candidates` reuse the existing `SelectorCandidate`. Add `Flags []RunFlag` to `TestRun` and `Flag *RunFlag` to `AgentAction` for Layer 3's proceed-and-flag channel.

---

## 3. The redesigned loop

The current `ExecuteAutonomously` loop (`browserbase.go:2755`) is `dismiss → observe → decide → execute → verify → self-heal`. The redesigned loop inserts a **ground** stage and replaces ad-hoc verify/recover with delta-driven, intent-scoped equivalents. Stage-by-stage, with exact insertion points:

```
┌─ for len(executedSteps) < maxSteps  (browserbase.go:2755) ─────────────────────┐
│                                                                                │
│  L3  ScopedDismiss(ledger, intent=nil, step)        ← replaces dismissOverlays │
│      [pre-observe: clears nuisance walls, PROTECTS a surface opened last step] │   (2774)
│                                                                                │
│  ── OBSERVE ──                                                                 │
│  L2  beforeState := captureObservedState(session)    ← awaits SETTLE GATE first│   (replaces 2776-2787 readyState poll
│      (readyState=complete ∧ inflight==0 ∧ DOM quiet >400ms, cap ~3s)  [FC3]    │    AND overlaysBefore at 3012)
│      inject markers → JS_EXTRACT_TREE → screenshot                            │   (2789-2810)
│  L1  model := NewObservedModel(cometTreeJSON)        ← replaces cometMap build │   (2830-2848)
│      (SnapshotID=sha256(tree); ByID + PresentedIDs)                            │
│  L3  ledger.Reconcile(beforeState.Dialogs, step)     ← stamp overlay provenance│
│                                                                                │
│  ── DECIDE ── (Gemini, free to reason)                                         │
│      nextSteps := DecideNextActionWithCometTree(...)                           │   (2859)
│      prompt: "target by Comet id ONLY; if no match emit no_match" (was:invent) │   (ai.go:1807/1895 rewritten)
│                                                                                │
│  ── GROUND ── (NEW STAGE — the rail)                                           │
│  L1  grounded := GroundDecision(decision.NextActions, model)                  │   (ai.go, after parse @2098)
│        • verb ∈ ActionVocab else reject                                        │
│        • click/type/select MUST resolve to a Handle in model (PresentedIDs)    │
│        • raw selector = HINT → re-resolve against snapshot; single match→rewrite│
│        • no resolution → rewrite to {verb:no_match, reason} (recoverable)      │
│  L1  enrich: step.Selector=[data-comet-id='N'];                               │   (replaces 2980-3001,
│        AlternativeSelectors=[handle.RobustSelector];                           │    now applied to EVERY
│        Coordinate=center(handle.Rect)   ← for ALL grounded actions            │    grounded action)
│  L2  step.ExpectedEffect = declared ?? classifyEffect(action, description)     │
│  L3  step.Intent         = declared ?? inferIntent(dialog-delta expectation)   │
│                                                                                │
│      if grounded[i].Verb == no_match:  re-observe + re-prompt (don't execute)  │   [FC4, FC5]
│                                                                                │
│  ── EXECUTE ──                                                                 │
│  L1  ValidateAndEnrichStep(step)  →  ErrUnanchoredTarget if no live anchor    │   (5635, hardened)
│        (admit ONLY: live comet-id ∨ observed AlternativeSelectors/Coordinate   │
│         ∨ sanctioned visual-fallback-coords in bounds)                         │
│      action switch → ExecuteWithRetry / executeRobustType / navigate / ...     │   (3022+)
│        ExecuteClick tries AlternativeSelectors (observed) BEFORE raw Selector; │   (robust_click.go reorder)
│        blind text-search (Strategy 4) gated behind "a handle was present"      │
│                                                                                │
│  ── OBSERVE-AFTER ──                                                           │
│  L2  afterState := captureObservedState(session)     ← awaits SETTLE GATE [FC3]│   (replaces 3283)
│      delta := ComputeStateDelta(beforeState, afterState)                       │
│                                                                                │
│  ── VERIFY ── (deterministic first, pixels only on tie)                        │
│  L2  verdict := VerifyByState(delta, step.ExpectedEffect)                      │   (replaces passState block 3284-3318)
│        Pass  → log signal, SKIP pixels                                         │   [FC6 closes_surface=DialogClosed]
│        Fail  → executionErr = verdict.Reason, do NOT consult pixels            │   [ErrorAppeared can't be overturned]
│        Ambiguous → fall through to VerifyStepCompletion (tiebreak only)        │   [FC7 mutates_collection needs CollectionGrew]
│                                                                                │
│  ── FREEZE-ON-SUCCESS ── (Layer 4 — discovery authoring)                       │
│  L4  if verdict == Pass:                                                       │   (success site, just past 3001)
│        freezeStep(step, winningSelector, winningStrategy, handle, candidates)  │
│        step.ResolvedHandle = …  ; step.PostState = fingerprint(afterState)     │
│                                                                                │
│  ── RECOVER / PROGRESS GUARD ──                                                │
│  L3  on executionErr or ErrUnanchoredTarget:                                   │
│        ScopedDismiss(ledger, step.Intent, step)  ← never closes OpenedThisStep │   (replaces dismissOverlays @3335/3405/3514)
│        self-heal: re-observe + re-decide (≤3) — re-grounded each time   [FC1]  │
│  L3  sig := stateSig{Route, DialogCount, treeHash, EditableFocus}             │
│      stalled, reason := guard.Observe(sig, step)                               │   (after step result, ~3600)
│        N identical sigs (=3) → RunFlag(progress_stalled) + STOP w/ reason [FC2]│
│  L3  ambiguous auth/consent → RunFlag(...) + CONTINUE (never hard-abort) [FC3,FC8]
│                                                                                │
└────────────────────────────────────────────────────────────────────────────┘
```

Two structural changes make the stages cohere:

- **One snapshot, two consumers.** `ObservedModel` (grounding) and `ObservedState` (verification/recovery) are both derived from the *same* capture pass. The tree the planner sees, `model.PresentedIDs`, `model.ByID`, and the dialogs/landmarks the verifier reads are guaranteed consistent — the model can never reference an id that grounding can't resolve, because prioritization/truncation in `ai.go:1649-1731` now **drops whole nodes but never strips ids**, and `PresentedIDs ⊆ ByID`.
- **`no_match` and `ErrUnanchoredTarget` are loop signals, not dead ends.** Both route to *re-observe + re-prompt*, replacing the current path where an invented selector reaches `ExecuteClick` and dies as the unrecoverable "element not found."

---

## 4. Layer → files/functions changed

| Layer | File | Function / region | Change |
|---|---|---|---|
| **1 Grounded action space** | `services/comet.go` | `JS_EXTRACT_TREE` (435), parse | Promote `CometNode` → package-level `ElementHandle` with tag/role/text/label/placeholder/type (already emitted at 482-497 — no JS change). Add `JS_TREE_SIGNATURE` (sorted comet-id set + count hash) for Layer 4. |
| | `services/ai.go` | tree-prep (1641-1731) | Drop whole low-priority nodes; **never `delete(node,"id")`**; record `PresentedIDs`. Replace heuristic add-to-cart>size>form ranking with deterministic visibility→DOM-position ordering under a token budget over the FULL set. |
| | `services/ai.go` | after parse (2098) | Call `GroundDecision(decision.NextActions, model)`; rewrite element-actions to `no_match` when unresolvable. Add `no_match` to response enum (1858/1978). |
| | `services/ai.go` | prompt (1807, 1808, 1895) | Replace "MUST generate a robust selector / NEVER return empty" with "target by Comet id ONLY; if nothing matches, emit `{action:no_match, target, reason}` — do NOT invent a selector." |
| | `services/browserbase.go` | cometMap build (2830-2848) | Replace with `model := NewObservedModel(cometTreeJSON)`. |
| | `services/browserbase.go` | enrichment (2980-3001) | Apply selector/altSelector/coordinate enrichment to **every** grounded element action, not just comet-id-formatted ones. |
| | `services/browserbase.go` | `ValidateAndEnrichStep` (5635) | Harden: admit click/type/select ONLY with live comet-id ∨ observed alt-selector/coordinate ∨ sanctioned visual-fallback-coords. Else typed `ErrUnanchoredTarget`. |
| | `services/robust_click.go` | `ExecuteClick` (5663-5752) | Reorder: try observed `AlternativeSelectors` before any raw `Selector`; gate Strategy-4 blind text search behind "a handle was present." |
| **2 State verification** | `services/browserbase.go` | `JS_OBSERVE_OVERLAYS` (685) → `JS_OBSERVE_STATE` | Extend: per-dialog identity, landmarks (stable text/aria hashes of toasts/errors/primary buttons), `collectionCounts` (repeated-sibling detection), settle block (readyState/inflight/lastMutationAge). |
| | `services/browserbase.go` | new | `captureObservedState` (awaits settle gate), `ComputeStateDelta`, `classifyEffect`, `VerifyByState`, `intentPredicates` map. |
| | `services/browserbase.go` | verify region (3283-3318) | Replace `observeOverlays` + `passState` block with `delta` + `VerifyByState`. Pass→skip pixels; Fail→no pixels; Ambiguous→`VerifyStepCompletion` tiebreak. Replace hardcoded `isCommerceIntent` (3299-3303) with `mutates_collection` predicate requiring `CollectionGrew`. |
| | `services/browserbase.go` | observe (2776-2787) | Replace bare `readyState` poll with the settle gate (FC3 loop-wide). |
| | `services/ai.go` | `VerifyStepCompletion` (2678) | Demote to ambiguous-only tiebreak; trim e-commerce/flight keyword blocks over time. |
| | `models/models.go` | `TestStep` | Add `ExpectedEffect string` (planner-declared/inferred; frozen for replay). |
| **3 Recovery + progress guard** | `services/browserbase.go` | `JS_OBSERVE_OVERLAYS` (685) | Emit `Surfaces[]` descriptors (fingerprint, role, coverage, hasInputs, closeAffordance, consentSignals). |
| | `services/browserbase.go` | near `observeOverlays` (733) | Add `classifyOverlay` (structural, replaces `__isNuisance` keyword regex @543), `OverlayLedger`, `ScopedDismiss`, `ProgressGuard`, `stateSig`. |
| | `services/browserbase.go` | loop setup (~2637), 5 dismiss sites (2774/3335/3405/3514 + pre-observe) | Instantiate `ledger` + `guard`; replace all raw `dismissOverlays` with `ScopedDismiss(...)`. Pre-observe call passes `intent=nil` but still honors classification + provenance. |
| | `services/browserbase.go` | step-end (~3600) | `guard.Observe(sig)`; on stall → `RunFlag(progress_stalled)` + `Status=failed` + break (replaces silent burn-to-maxSteps). Exclude wait/scroll/inspect intents from stall count. |
| | `services/auth_capture.go` | proceed-and-flag (297) | Generalize: record `RunFlag(auth_unconfirmed)` instead of re-deriving + hard-aborting. |
| | `services/ai.go` | `DecideNextActionWithCometTree` (1634+) | Parse planner `intent` onto `nextStep.Intent`; prompt rule: a reported `required_consent` surface → emit explicit accept/reject click (FC8). |
| | `models/models.go` | `TestStep`/`TestRun`/`AgentAction` | Add `Intent *ActionIntent`, `Flags []RunFlag` + `RunFlag` type, `Flag *RunFlag`. |
| **4 Discovery → freeze** | `models/models.go` | `TestStep` | Add `ResolvedHandle *ElementHandle`, `PostState *StepFingerprint` (+ the two from L2/L3). No migration. |
| | `services/browserbase.go` | success site (past 3001) | Add `freezeStep(...)` called after `ExecuteWithRetry` reports success, capturing the **winning** selector+strategy from `ClickResults` + the `afterState` fingerprint. |
| | `services/browserbase.go` | new | `ReplayAutonomous(...)` — sibling of `ExecuteAutonomously`; seeds resolution from `ResolvedHandle`, asserts against `PostState`, calls planner only on divergence + re-freezes. |
| | `services/comet.go` | `getRobustSelector` / `JS_EXTRACT_TREE` (435) | At **freeze time only** (single chosen element), emit ranked candidate list. Add `JS_TREE_SIGNATURE`. |
| | `services/exporter.go` | `stepToPlaywrightTS` / `toCypress` | Prefer `ResolvedHandle.ResolvedSelector` over `step.Selector`; emit `Candidates` as commented fallbacks. |
| | `api/ai_handlers.go` | `ExecuteAutonomous` handler | If scenario steps already carry `ResolvedHandle` → route to `ReplayAutonomous`; else `ExecuteAutonomously`. |
| | `services/recorder.go` | `eventsToSteps` (336) | Run the same `freezeStep` enrichment so recorder + repo-imported tests get frozen handles via the identical chokepoint. |

---

## 5. Discovery → freeze, and why it neutralizes nondeterminism

**The root cause, stated precisely:** for the *same* goal, the planner picks a *different* failing verb/selector each run. The planner (`DecideNextActionWithCometTree`, Gemini) is the **only** stochastic component in the loop — even at temperature 0, the screenshot and tree it conditions on vary frame-to-frame. Therefore patching one `(verb × element)` combination never generalizes: there is always another combination next run.

**The structural cure has two halves:**

1. **During discovery, bound and prove every choice.** Layer 1 collapses the planner's output from "any selector string" to "a handle id you actually saw." Layer 2 makes success a pure function of typed deltas, not pixels. So a step only reaches `freezeStep` after the executor *confirmed* the action worked (a real anchor resolved) **and** the state delta *confirmed* the intended effect. The frozen `ResolvedHandle.ResolvedSelector` is, by construction, a `getRobustSelector` output that **provably resolved** — never an invented string. The frozen `PostState` is the deterministic oracle: "after this step, dialog count was N, URL was X, tree signature was H, cart had K rows."

2. **During replay, remove the planner entirely.** `ReplayAutonomous` iterates the frozen steps, resolves `ResolvedHandle.ResolvedSelector → Candidates → Coordinate` (existing robust-click order, but *seeded from the frozen handle, never the planner*), executes, and asserts the live `ObservedState` matches `PostState` within tolerance. Match → next step. **No LLM is invoked.** The single source of nondeterminism is gone, so the run is deterministic by construction.

**The LLM returns only on genuine drift.** If the live fingerprint diverges from `PostState` (the selector no longer resolves *and* the state assertion fails — real app change), replay falls back to the planner **for that step only**, re-executes through the same Layer-1/2 rails, and **re-freezes** (`ResolvedHandle` + `PostState` overwritten), producing a healed v2 artifact. Drift degrades gracefully to today's behavior for the changed step alone — which is correct, because the app actually changed.

**This is what each failure class looks like once frozen:**

- **FC4/FC5 (invented selectors resolving to nothing):** impossible on replay — there is no invention; the frozen selector worked at least once.
- **FC6 (submit mis-verified):** "click Post closes the modal" is frozen as `DialogCount` decreased; replays identically, never re-invoking the screenshot auditor.
- **FC7 (modal-as-completion false-pass):** a true add-to-bag froze `CollectionGrew`/cart count; a step that only opened an upsell was *Ambiguous* in discovery and never reached freeze, so it can't be replayed as a pass.
- **FC2 (no-op flap):** a frozen artifact is a fixed ordered list with no re-decision loop; the planner can't re-emit "click Dashboard." Zero-delta steps are detectable at freeze time and dropped.
- **FC1 (destructive recovery):** `PostState.DialogCount` records that step N intentionally opened a dialog, so replay's overlay handling won't dismiss an overlay the frozen step expects.

**Cross-app, zero per-app code:** `freezeStep` runs in *both* the autonomous path and the recorder path, and `ResolvedHandle` stores only app-agnostic data (robust selector + ranked candidates + coordinate + fingerprint). New apps get frozen on first successful discovery; repo-imported tests get enriched on first run.

---

## 6. Rollout — smallest-first, feature-flagged, shadow-mode

Every layer ships behind a flag and mirrors the existing toggle plumbing (`RobustClickEnabled` on `models.go:120`, `FeatureToggleConfig` at `models.go:311`). The ordering front-loads the rails that kill the most classes with the least surface area, and runs each in **shadow mode** (compute the new signal, log new-vs-legacy verdict, keep legacy authoritative) before flipping it on.

**Tier 1 — ships first (kills the loudest classes, lowest risk):**

1. **Layer 3 `ScopedDismiss` + `ProgressGuard`** (FC1, FC2, FC8). Purely additive Go over the existing overlay snapshot and loop counters; no planner change required to start (intent is inferred from observed dialog deltas when the planner omits it). Highest ratio of classes-killed to blast-radius. The `OverlayLedger`/`ProgressGuard` are runtime-only (not persisted), so there is nothing to migrate.
2. **Layer 2 settle gate** (FC3). Replace the bare `readyState` poll with `captureObservedState`'s settle gate loop-wide. Generalizes the auth-race fix to every navigating action. Low risk: it only *adds* waiting (capped ~3s) before snapshotting.

**Tier 1.5 — the grounding rail (kills the root cause, needs shadow validation):**

3. **Layer 1 `GroundDecision` + executor refusal** (FC4, FC5, root-cause). Ship in shadow first: run `GroundDecision`, log how often it would rewrite to `no_match` vs the planner's invented selector resolving anyway, and watch the `no_match`-to-success ratio. Flip on per-scenario once the ratio is healthy. This is the highest-value layer but the one most likely to raise `no_match` frequency initially (a *feature* — recoverable — not a regression), so it earns the longest shadow window. Pair with the prompt rewrite (1807/1895) only when flipping on.

**Tier 2 — state-verification authority + freeze:**

4. **Layer 2 `VerifyByState` authoritative** (FC6, FC7). With Layer 1 grounding in place, make deterministic deltas authoritative and demote `VerifyStepCompletion` to ambiguous-only. Gate per-scenario via `FeatureToggleConfig`; compare verdict-vs-legacy-pixel in logs first. `collectionCounts` is the riskiest sub-piece (virtualized lists) — start it as *Ambiguous-on-low-confidence* (never a hard fail) so it can't introduce false fails.
5. **Layer 4 freeze-on-success** (authoring). Begin writing `ResolvedHandle` + `PostState` onto every successful discovery step (additive, `omitempty`, no migration). This is *write-only* at first — nothing reads the frozen fields yet, so it carries no behavioral risk and starts accumulating frozen artifacts immediately.

**Tier 3 — deterministic replay (the payoff):**

6. **Layer 4 `ReplayAutonomous`** + the `ai_handlers.go` routing branch. Once artifacts exist (from Tier 2 step 5), route scenarios that carry `ResolvedHandle` to replay. Tune divergence tolerance (tree-count window, pHash threshold) in shadow: replay *and* the legacy autonomous path on the same goal, compare. Then make replay the default for frozen scenarios.

**Deferred (explicitly not in the first cut):** recorder `freezeStep` enrichment (extend after the autonomous freeze path is proven); exporter preferring `ResolvedHandle` (cosmetic until replay lands); the `recompute`/staleness-signal tooling for rotted artifacts (needs a "last successful replay" timestamp — add when artifacts age enough to matter).

---

## 7. Where this is deliberately *less* than a platform

These are conscious omissions. Each is a place where a full platform would invest and we will not, because the structural rails above already kill the failure classes without them.

- **No new persistence infra, no schema migration.** Frozen artifacts ride on the existing `GeneratedSteps []TestStep` JSON column (Postgres + sqlx already present per `apis/CLAUDE.md`). `ObservedModel`, `OverlayLedger`, and `ProgressGuard` are runtime-only. We are *not* building an event store, a separate fingerprint table, or a selector-history service.
- **No artifact version graph / healing audit trail (yet).** Re-freeze overwrites the prior handle. A full platform would version every heal; we accept a single lightweight marker (a `Metadata` bump or the existing `TestStepChange` records) and defer a real history graph until there's demand to audit "what the AI healed vs. originally discovered."
- **No multi-model planner abstraction.** The planner stays Gemini via `DecideNextActionWithCometTree`. We are *not* building a model-router or a planner-ensemble — the whole point of Layer 4 is to remove the planner from the hot path, which makes its identity irrelevant on replay.
- **No new click strategies, no DOM-diffing engine.** Layer 1 reorders and *gates* the existing `robust_click.go` strategies; it adds none. Verification keys off a handful of typed deltas, not a general visual/DOM diff framework. The screenshot auditor (`VerifyStepCompletion`) is *kept*, just demoted — we don't rewrite it.
- **No app-specific modules.** There is exactly one `classifyOverlay`, one `intentPredicates` map, one `classifyEffect`, one `freezeStep`. The hardcoded `isCommerceIntent`/flight keyword blocks (`browserbase.go:3299`, `ai.go:2127`) are *removed*, not extended. Every rail is a function over observed state, so adding app #11 requires zero code.
- **No coordinate-first or vision-grounding ambitions.** Coordinates remain a sanctioned *last-resort* fallback behind resolved selectors (and a known viewport/DPI risk on replay). We are not building a vision-grounded clicker; the explicit `visual-fallback-coords` path is kept only so Layer 1 doesn't over-block legitimately coordinate-driven targets (canvas, map pins).
- **No autonomous re-discovery scheduler.** When an artifact rots, replay degrades to the planner for the changed step and re-freezes inline. We are *not* building a background crawler that proactively re-discovers stale tests; a staleness signal + manual re-run is sufficient for v1.

The bet: five structural rails (grounded handles, settle-gated state deltas, intent-scoped non-destructive recovery, a progress guard, and discovery→freeze) eliminate the *classes* — FC1–FC8 and the cross-cutting nondeterminism — at their mechanism, so we never again ship a per-case patch that doesn't generalize.

---

**Key files (all absolute):**
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/browserbase.go` — `ExecuteAutonomously` (2584), loop (2755), cometMap (2830), enrichment (2980-3001), verify/passState (3283-3318), `JS_OBSERVE_OVERLAYS`/`observeOverlays` (685/720), `dismissOverlays` (666), `ValidateAndEnrichStep` (5635), `ExecuteClick` (5663)
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/ai.go` — `DecideNextActionWithCometTree` (1634), tree-prep (1641-1731), decision parse (2071-2098), invent-selector prompts (1807/1808/1895), `VerifyStepCompletion` (2678)
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/comet.go` — `JS_EXTRACT_TREE` (435), `getRobustSelector` / emitted fields (482-497)
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/robust_click.go` — click strategies
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/auth_capture.go` — proceed-and-flag (297)
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/recorder.go` — `eventsToSteps` (336)
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/services/exporter.go` — Playwright/Cypress emitters
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/models/models.go` — `TestStep` (128), `TestRun` (198), `AgentAction` (254), `BoundingBox` (303), `SelectorCandidate` (158), `FeatureToggleConfig` (311)
- `/Users/mithunchandramohan/Desktop/konsolinc/plate-platform/apis/assure/api/ai_handlers.go` — `ExecuteAutonomous` handler (replay-vs-discovery routing)
---

# Appendix A — Adversarial stress results

Every observed failure class was checked against the design by an independent skeptic. **All came back "partial"** — the honest result: the rails *reduce* each class and remove the root cause (the planner authoring trusted strings), but do not zero them. Class-level (generic) = a rule that fires across all apps/verbs, not per-case.

| Class | Prevented | Class-level | Primary layer |
|---|---|---|---|
| FC1 destructive recovery (modal teardown) | partial | **yes** | L3 intent-scoped non-destructive recovery |
| FC2 no-op nav flap | partial | no | L3 progress guard |
| FC3 auth race → hard abort | partial | no | L3 proceed-and-flag (already in Tier-1) |
| FC4 type-into-trigger | partial | no | L1 GroundDecision (kills invented selector) |
| FC5 click-into-trigger | partial | no | L1 GroundDecision + executor refusal |
| FC6 submit mis-verified | partial | no | L2 state delta + L4 freeze |
| FC7 e-commerce upsell false-pass | partial | no | L2 intent-gated verification |
| FC8 cookie-wall under-dismiss | partial | no | L3 provenance (OpenedThisStep) |
| CROSS-CUTTING nondeterminism | partial | **yes** | L4 discovery → freeze → deterministic replay |

The two genuinely class-level rails are **L1 (grounding)** and **L4 (freeze)** — the two the build order must front-load.

# Appendix B — Critic's bottom line

- **Build FIRST: the ~40-line Layer-1 core** (prompt rewrite removing "MUST invent a selector / NEVER return empty" + add `no_match` verb + executor *refuses* any click/type/select that doesn't resolve to a live, observed handle). It is the only thing that kills the run-*ending* classes (FC4/FC5) **and** the root-cause nondeterminism, and it is the trust precondition for freezing. The rollout's instinct to ship L3/L2 first is wrong — they don't touch the root cause.
- **Biggest unaddressed risk — FC9 freeze granularity:** multi-field forms have steps with *no individual* state delta (typing field 1 of 3). The "zero-delta = no-op = drop" rule would **silently corrupt** frozen tests (drop the first two fields of a login form). Fix before any freeze code lands: `ExpectedEffect=fills_field` steps are valid *because* they have no surface delta.
- **Newly surfaced edge classes:** FC10 replay data-coupling (assert *deltas*, never absolute collection counts — a feed grows on every replay); FC11 settle gate is **mis-modeled for the target app** (a live stock-ticker / websocket feed never goes "quiet" → the gate burns its full 3s cap every step); FC12 `no_match` livelock (repeated `no_match` must count toward the progress-stall, else a hard abort becomes a silent max-steps burn); FC13 iframes/shadow-DOM (consent walls + SSO are often in iframes the top-frame probes can't see).
- **Cut for v1 (~30% of the data model, 0% of coverage):** `SnapshotID`/`TreeSigHash` (brittle whole-tree hashes that false-diverge on any badge/timestamp), `Landmarks` map (a general DOM-diff engine the design itself swears off — keep only the 5 named deltas), `Candidates` ranked fallbacks (a fallback under the planner fallback that supersedes it), and the dual `ElementHandle` (extend the existing `CometNode` in place instead).
- **Protect:** the `Ambiguous → pixel-diff tiebreak` *demotion* (not deletion) of the screenshot verifier. Deltas are high-precision/low-recall; the auditor is the recall backstop for genuinely-no-visible-change successes. Don't rip it out.

# Appendix C — Decision-ready build order (supersedes §6)

Tier 2, smallest-first, each landed in **shadow mode** before it gates behavior:

1. **L1 — Ground the action space (~40 lines, highest leverage).** Prompt rewrite + `no_match` verb + executor refuses unanchored element-actions. Converts FC4/FC5 from run-ending aborts to recoverable re-prompts; removes selector fabrication. *Also add: repeated `no_match` counts toward the stall guard (FC12).*
2. **L2 — State deltas (extends Tier-1 `observeOverlays`).** The 5 named probes (URLChanged, DialogAppeared/Closed, Toast/Error, CollectionGrew/Shrank, FocusEnteredInput); demote `VerifyStepCompletion` to tiebreak. *Exempt `fills_field` from the no-op rule (FC9).*
3. **L3 — Progress guard + keep Tier-1 non-destructive recovery.** No-state-change-for-N → stop with a precise reason; intent-scoped dismiss (already shipped); auth proceed-and-flag (already shipped).
4. **L4 — Discovery → freeze (the payoff).** Distill a successful run into a deterministic, LLM-free replay test. *Gated on L1 (trustworthy selectors) and the FC9 fix. Assert deltas not absolute counts (FC10).*

**Settle gate (FC3/FC11): redesign before shipping** — "DOM quiet *outside* a designated live-region," not global quiet, or it's pure latency on the ticker app.

**Explicitly NOT building:** full ActionContract platform, general DOM-diff engine, replay seeding/teardown, multi-frame traversal (top-frame only, acknowledged), ranked-candidate replay-without-LLM.

**Already shipped in Tier-1 (this session):** L2 partial (dialog appear/close/url/focus signals), L3 partial (non-destructive `dismissOverlays` guard, intent-gated dialog signal, cookie-wall exception, auth proceed-and-flag). These are the down payment on L2/L3.

---

# Appendix D — Accepted amendments (v1.1, design review)

These refinements are **authoritative where they conflict with the body**, organized by the section each amends. They sharpen the rails without changing the architecture.

### Amends §2.1 / §2.3 — data model

- **`ElementHandle`: add `Href string`** (anchor destination). Enables a pre-click `already_satisfied` verdict for navigation links without executing the click; without it, nav-link no-ops can only be judged *after* a zero-delta click.
- **`FieldObs`: track change, not presence** — and never store raw values:
  ```go
  type FieldObs struct {
      Tag, Name   string
      ValueLen    int
      ValueHash   string // hash of the value; change-detection ONLY (no raw value)
      Secret      bool   // password / credential field
      Placeholder string
      Required, Disabled bool
  }
  ```
- **Secret carve-out (PII).** Never persist `ValueHash` of a `Secret` field into the frozen `StepFingerprint`/`PostState` — a stored hash of a credential is still secret-derived. For secret fields freeze only a boolean `valueChanged`.

### Amends §3 — verify stage: `ExpectedEffect` semantics (canonical table)

| ExpectedEffect | Pass condition | Hard Fail (deterministic — pixels cannot overturn) |
|---|---|---|
| `navigate` | route changed **OR** route already == target (`already_satisfied`) | — |
| `open_surface` | dialog/overlay appeared | — |
| `close_surface` | dialog/overlay closed | — |
| `fills_field` | field value changed (hash/len) **OR** matches expected | field disabled/rejected, or value unchanged when a change was required |
| `submit` | toast **OR** route change **OR** dialog closed **OR** intended-collection delta **OR** known success state | **`ErrorAppeared` OR dialog stayed open OR validation-visible** |
| `mutates_collection` | intended collection changed directionally | — |
| `select_option` | trigger label/value reflects the choice | — |
| `observe_only` / `already_satisfied` | state already satisfies the step | — |

Rules accompanying the table:
- **`already_satisfied` is a valid deterministic PASS** for navigate/open/focus when the target state is already true (skip the action). For nav *links* this needs `ElementHandle.Href` to know the destination pre-click; otherwise it is a post-click zero-delta verdict — and that post-click form must be guarded (a nav link's `href`/route ≈ current route), never "any zero-delta click passes," which would mask genuinely-failed clicks.
- **`fills_field` is verified by field-level value change** (or expected-value match), **not** by any surface/UI delta. This is also the FC9 carve-out: a `fills_field` step is valid *because* it has no surface delta, so the freeze-drop rule (§5, "zero-delta steps dropped") **must exempt `fills_field`** — otherwise multi-field forms get their early fields silently dropped.
- **Collection deltas are RELATIVE to `beforeState` and SCOPED to the intended collection** — the collection named on `Intent`, else the one containing/nearest the resolved handle. Never "some collection somewhere grew." (Absolute counts in `StepFingerprint.Collections` are replay-flake generators — assert deltas, not absolutes; see §5/FC10.)
- **Pixels (`VerifyStepCompletion`) may only upgrade `Ambiguous → Pass`; they may NEVER override a deterministic state `Fail`.** (Restated here as load-bearing.)

### Amends §3 — progress guard (stall aggregation)

The stall counter **aggregates, per logical step, `no_match` + `ErrUnanchoredTarget` + failed self-heal attempts into ONE bucket.** N (=3) iterations without observed-state progress → `RunFlag(progress_stalled)` + stop with reason. Counted in separate buckets, the agent bounces `no_match ↔ ErrUnanchoredTarget ↔ self-heal` and none individually trips the cap — the exact livelock being guarded (FC12).

### Amends §5 — replay drift is **fail-by-default** (the most important amendment)

Replay is a **test oracle, not a self-healing agent.** When a frozen step's state assertion fails:
- **selector rotted BUT effect achieved** (a fallback resolved *and* `PostState` asserts) → heal the selector silently; re-freeze the handle only.
- **effect NOT achieved** → **this is a TEST FAILURE.** Report it. Do **not** re-plan to make it pass. Re-planning the action and overwriting `PostState` is an **explicit, human-reviewable heal** — never an automatic default.

Rationale: a test that silently re-baselines on every divergence can never report a regression — it heals the very thing it exists to catch. Auto-re-freeze is correct for a resilient *automation agent*; it is wrong-by-default for a *test*, and Assure is a test tool. The body's "drift degrades gracefully to today's behavior" (§5) is hereby scoped to *selector* drift only.

### New — settle gate (FC11): HIGHEST-priority pre-ship fix

The §3 settle gate ("DOM quiet >400ms, cap ~3s") is **unreachable on live-region apps** (websocket tickers, streaming feeds — i.e. the actual target app). Quiet never arrives, so every step burns the full cap and the gate yields no signal. **Redesign before shipping:** "DOM quiet *outside* a designated live-region" — mark streaming containers and exclude their mutations from the quiet test. Until then the cap prevents hangs but the gate is pure latency on the target app.

### New — frame scope (FC13)

All probes (`JS_EXTRACT_TREE`, `JS_OBSERVE_STATE`) run **top-frame only** in v1. Consequence: consent walls / SSO / payment widgets inside iframes are invisible — **FC8 (cookie walls) and iframe'd logins are NOT fully closed.** Acknowledged v1 limitation; cross-frame traversal deferred.
