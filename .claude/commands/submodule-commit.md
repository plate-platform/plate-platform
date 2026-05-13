---
description: Commit changes inside a submodule, push to its origin, and bump the umbrella's pointer — handles detached-HEAD correctly.
argument-hint: <submodule-path> "<commit message>"
---

You are performing the submodule commit dance for this monorepo. The umbrella tracks submodules at specific commits, so a "commit" here actually means **2 commits in 2 different repos**: one inside the submodule, then one in the umbrella to bump the pointer.

## Args

- `$1` = submodule path (e.g. `apis`, `plate-mfe`, `mcp-servers/plate-assure-mcp`, or a nested service like `apis/workloads` — for nested, you'll commit in the parent submodule, NOT in the nested service)
- `$2` = commit message (HEREDOC-style accepted)

## Submodule map (path → which repo to commit to)

- `apis`, `apis/*` → commit in `apis/` (single `plate-apis` repo houses all Go services)
- `plate-mfe`, `plate-mfe/*` → commit in `plate-mfe/` (single repo for all MFEs)
- `mcp-servers/plate-assure-mcp` → its own repo
- `mcp-servers/plate-origin-mcp` → its own repo
- `mcp-servers/plate-workloads-mcp` → its own repo
- `mcp-servers/` itself (Dockerfiles) → committed in the umbrella, no submodule dance

If `$1` is a sub-path like `apis/workloads`, **resolve up** to the actual submodule root (`apis/`) before doing anything.

## Steps

1. **Resolve submodule root** from `$1` per the map above. Set `SM_ROOT`.

2. **Check status** — `cd $SM_ROOT && git status --short && git rev-parse --abbrev-ref HEAD`.
   - If on `main` and clean: nothing to do — bail with a message.
   - If detached HEAD with changes: this is the common case — you'll need to switch to main first.
   - If on a feature branch: ASK the user before doing anything; don't assume `main`.

3. **Switch off detached HEAD** (if needed):
   ```
   cd $SM_ROOT
   git stash push -u -m "submodule-commit-temp"   # only if there are uncommitted changes
   git checkout main
   git pull --ff-only origin main
   git stash pop                                  # if you stashed
   ```
   If `git stash pop` produces conflicts, STOP and surface to user. Don't auto-resolve.

4. **Commit in the submodule**:
   ```
   cd $SM_ROOT
   git add <specific files — never -A unless the user explicitly asks>
   git diff --cached --stat                       # show what's staged
   git commit -m "$2"                             # use HEREDOC for multi-line
   git push origin main
   ```

5. **Bump pointer in the umbrella**:
   ```
   cd <repo root>
   git add $SM_ROOT                               # this stages the new submodule SHA
   git commit -m "bump $SM_ROOT — $2 (first line only, prefixed)"
   ```
   Do NOT push the umbrella — leave that to the user (they may want to bundle multiple bumps).

6. **Report** — print both commit SHAs and the new submodule pointer:
   ```
   submodule $SM_ROOT@<new SHA> pushed to origin/main
   umbrella  bumped pointer: <SHA before> → <SHA after> (commit <umbrella SHA>)
   ```

## Safety rules

- NEVER `git add -A` or `git add .` — list specific files.
- NEVER push the umbrella; user may want to batch multiple bumps.
- NEVER force-push.
- If you find unrelated dirty files in the submodule, ASK the user whether to include or stash them.
- If on a branch other than main, STOP and ask — don't assume.
