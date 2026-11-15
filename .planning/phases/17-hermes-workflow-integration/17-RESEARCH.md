---
phase: 17
type: research
title: "Phase 17 RESEARCH — Hermes 工作流集成 (Hermes Workflow Integration)"
date: 2026-09-03
status: ready-for-plan
---

# Phase 17 Research: Hermes 工作流集成

## Executive Summary

Phase 17's premise contains a **factual error that must be corrected before planning**. The
ROADMAP and every design doc assume Hermes is *"Anthropic 內部使用的編排系統"* with a fictional
`hermes task execute` / `hermes workflow create` CLI (`SCHEDULE-WAKEUP-GUIDE.md:264-295`,
`dispatch/DISPATCH-COMPLETE-GUIDE.md:372-378`). **Verified reality (2026-09-03):** Hermes is
**Nous Research Hermes Agent v0.20.6** (`hermes-agent.nousresearch.com`), installed at
`~/.hermes/` (state.db, kanban.db, cron/executions.db all live and in use), CLI at
`~/.local/bin/hermes`. It has **no "workflow language"** — the distributed-workflow capabilities
the phase needs are expressed through real, verified primitives:

| ROADMAP need | Real Hermes primitive (verified) |
|---|---|
| Headless single dispatch | `hermes chat -q <prompt> --oneshot --quiet --source tool --yolo` — **live-tested**, prints `session_id: <id>` + final response, exits 0 |
| 條件 / 平行 / 重試 workflows | `hermes kanban` durable SQLite board: `swarm` (parallel workers → verifier → synthesizer), task `depend`/`block`/`unblock`, `daemon` + `--failure-limit` (auto-block after N non-success) |
| 成本優化（凌晨派工） | `hermes cron create <schedule> <prompt>` — **already live on this machine** (2 jobs, gateway supervised by launchd PID 34520) |
| 多機器協調 | `hermes peer add <name> --url … --key …` + `hermes peer dm` (cross-machine agent messaging) |
| 監控與告警 | `hermes send --to telegram "…"` — **already configured** (existing cron delivers to telegram); `hermes monitoring status` (OTLP, currently disabled) |

**Recommended architecture (locked in this research):** add an opt-in `RUNTIME=hermes` env var to
`gsd-dispatch.sh` that swaps only the invocation block (`:691-697`) for a thin
`scripts/dispatch/hermes.cjs` adapter — **everything else** (prompt build, `run_with_timeout`,
manifest start/end, liveness, artifact discovery) is reused unchanged, preserving the Phase 9-10
audit system and the exit-code contract (0/124/125). A second `workflow` subcommand in the same
`.cjs` runs phase-chain templates (13.2). Scheduled/parallel/cluster layers ride Hermes-native
`cron` / `kanban` / `peer` / `send`, wrapped by small documented templates.

**Headline verified facts the planner must honour:**
1. The headless contract works and is directly substitutable for `opencode run`
   (`gsd-dispatch.sh:691-697`). One live call returned `PONG`, `session_id: 20260903_165737_e08e54`,
   exit 0.
2. The default model already matches: `DEFAULT_MODEL="agnes-2.5-flash"` (`gsd-dispatch.sh:200`)
   = Hermes' configured model (`hermes status` → `Model: agnes-2.5-flash`). **`MODEL` resolution
   needs no change.**
3. gsd-core 1.4.5 is already installed *inside* Hermes (`~/.hermes/gsd-core` → gsd-core-global)
   with `contexts/{dev,research,review}.md` — the gsd-core↔Hermes integration the phase imagines
   already partially exists.
4. `hermes chat` requires `--yolo` (or `hooks_auto_accept`) for autonomous tool execution;
   without it the agent stops at approval prompts and the existing idle watcher will fire
   (exit 125). This is the single most likely implementation footgun.
5. The Phase 9/10 manifest schema field is `opencode_session_id` (`gsd-dispatch.sh:554`) — Phase
   17 must generalize it (add `runtime` + parse Hermes' `session_id:` line) without breaking the
   finalize/YAML pipeline (`scripts/gsd-dispatch-finalize.sh`, `tests/test-gsd-dispatch-finalize.sh`).

---

## Technical Requirements

| # | Capability (ROADMAP task) | What it implies, concretely | Evidence |
|---|---------------------------|-----------------------------|----------|
| R1 | 研究 Hermes 工作流語言 (13.1) | **Correct the premise**: no workflow DSL exists. Deliver a capability matrix (chat/cron/kanban/peer/send) in the plan docs instead of inventing a language. | `hermes --help` (verified), `SCHEDULE-WAKEUP-GUIDE.md:264-295` (fictional CLI to retire) |
| R2 | 實現 `scripts/dispatch/hermes.cjs` (13.1) | Node v22 driver exposing `hermes.cjs dispatch --prompt-file <f> [--model M] [--variant V] [--in DIR]`; wraps `hermes chat -q "$(cat f)" --oneshot --quiet --source tool --yolo --run-budget <secs> --reasoning <mapped>`; prints `session_id: …` for the manifest; exits 0 on success, non-zero on failure. | `hermes chat --help` (verified: `--query-file`, `--oneshot`, `-Q`, `--source tool`, `--run-budget`, `--reasoning`, `--yolo`, `--pass-session-id`, `--in DIR`); `gsd-dispatch.sh:691-697` (the invocation being replaced) |
| R3 | 支持複雜工作流（條件、平行、重試）(13.1) | `hermes.cjs workflow <file.yml>` runs a small DAG: steps with `depends_on`, `when` (file-exists / exit-code condition), `retry` (N + backoff), `parallel` (fan-out with Promise.allSettled). Each step invokes `gsd-dispatch.sh` (or `hermes.cjs dispatch`) and records per-step state. | Hermes-native alternative = `hermes kanban swarm`/`daemon` (verified, but heavier; see D3) |
| R4 | Phase 工作流範本（phase 1→2→3）(13.2) | ≥5 YAML templates in a new `workflows/` dir (see D6): phase-chain, recovery, cost-optimized-night, verify-gate, parallel-waves, monitor-watchdog. | ROADMAP success criterion "工作流範本庫完成（≥5 個範本）" (`ROADMAP.md:674`) |
| R5 | 失敗恢復工作流 (13.2) | Template that detects a failed dispatch (manifest `status: failed` / exit 125 / missing SUMMARY) and re-runs with `VARIANT=max` or invokes the Phase 15 diagnosis path. | `gsd-dispatch.sh:700-706` (error mapping), manifest end section `:525-567` |
| R6 | 成本優化工作流（凌晨派工）(13.2) | `hermes cron create "0 2 * * *" "<dispatch command>" --deliver telegram --model <cheap> --workdir <TARGET_DIR>`. **Already proven** — 2 live cron jobs on this machine. | `hermes cron status` / `hermes cron list` (verified: gateway running, jobs firing) |
| R7 | 多機器派工協調 (13.3) | Machine registry (hosts + ssh/`hermes peer`) + remote dispatch driver. One real host exists: `oracle-mcp-tunnel` (158.179.178.105, ubuntu, key `~/.ssh/oracle_instance_key.pem`). Scope decision needed — see O1. | `~/.ssh/config` (verified), `hermes peer list` (verified: 0 peers registered) |
| R8 | 工作流進度追蹤 (13.3) | Per-workflow `workflow-state.json` (step → status/duration/session_id) + reuse of Phase 9/10 manifest & event YAML; optional `hermes kanban` board per project for visual tracking. | `gsd-dispatch.sh:254-260` (LOG_TS/manifest paths), `scripts/gsd-dispatch-finalize.sh` (existing event pipeline) |
| R9 | 監控與告警 (13.3) | Dispatch completion/failure notifications via `hermes send --to telegram`; optional OTLP health export (`hermes monitoring`, currently disabled). Telegram is the established channel on this machine (existing cron `deliver: telegram`). | `hermes send --list` (verified: telegram targets), `hermes monitoring status` (verified: OTLP disabled) |

Non-goals (recommended boundaries, adjustable by human at plan time): do **not** make Hermes the
default runtime (opencode stays default — `PROJECT.md:127` zero-dependency decision, opencode-first
README); do **not** require the Hermes kanban daemon for 13.1/13.2 (self-contained DAG first);
do **not** enable OTLP in this phase unless asked.

---

## Current State

### 1. The exact lines Phase 17 will touch (`scripts/gsd-dispatch.sh`)

| What | Where | Current state → required change |
|------|-------|--------------------------------|
| Default model | `:200` | `DEFAULT_MODEL="agnes-2.5-flash"` — **already correct for Hermes**; no change. `MODEL` resolution chain `:197-212` reused as-is. |
| RUNTIME selection | none | **Add `RUNTIME="${RUNTIME:-opencode}"`** (validated `opencode|hermes`), resolved like `MODE`/`VARIANT`. Dispatch docs already planned this as `DISPATCH_BACKEND` (`DISPATCH-COMPLETE-GUIDE.md:386-393`) — prefer `RUNTIME` to match gsd-dispatch.sh's `RUNTIME_DIR` vocabulary (`:247`) and GSD Core's runtime terminology. |
| The opencode invocation | `:691-697` | `opencode run -m "$MODEL" --print-logs --log-level … [--attach] "$FULL_PROMPT" 2>>"$DEBUG_LOG_FILE"` inside `run_with_timeout 3600 …` (`:688-698`). **Swap target**: when `RUNTIME=hermes`, invoke `node scripts/dispatch/hermes.cjs dispatch --prompt-file <tmp> -m "$MODEL" -v "$VARIANT" --in "$TARGET_DIR" --budget 3600` *inside the same `run_with_timeout` and `tee` pipeline* so timeouts, log capture, and `DISPATCH_RC` handling are untouched. |
| Timeout / idle machinery | `:64-120`, `:682-698` | Reused verbatim for both runtimes. `hermes.cjs` must also pass `--run-budget 3600` internally so a hung LLM call can't outlive the wrapper. |
| Manifest start/end | `:480-521`, `:525-567` | Reused. **One schema change**: add `"runtime": "opencode"` (default) to start section `:497-512` and generalize `opencode_session_id` (`:554`) → read `runtime_session_id` when `runtime=hermes`. This ripples into `scripts/gsd-dispatch-finalize.sh` + event YAML + `tests/test-gsd-dispatch-finalize.sh` (see Pitfall 7). |
| `extract_session_id` | `:462-478` | opencode-specific regexes (`id=ses_…`). **Do not extend here** — hermes.cjs parses its own `session_id:` stdout line and exports it via env (`HERMES_SESSION_ID`), which `write_manifest_end` can read as a fallback (mirroring the `OPENCODE_SESSION_ID` fallback at `:472`). |
| Model/effort flags | `:694-696` | opencode flags (`--variant`) are runtime-specific. hermes.cjs maps VARIANT → `--reasoning` (see D4). |
| Liveness / artifact discovery | `:714-846` | Runtime-agnostic (log size + git diff + file globs). No change. |
| Error messages / next-steps | `:700-706`, `:849-897` | Cosmetic: when `RUNTIME=hermes`, error text should say "hermes" not "opencode" (`:705`). Non-blocking. |

### 2. What already exists (verified evidence)

- **Hermes install is live and healthy**: `hermes status` shows model `agnes-2.5-flash`,
  provider "Custom endpoint", gateway supervised by launchd (PID 34520); `hermes doctor` clean;
  2 active cron jobs (`hermes cron list`: `obsidian-vault-sync-to-backup` 20:00 daily,
  `每日研究方向提問 (7am)` 07:00 daily delivering to telegram).
- **Headless dispatch contract verified live**: `hermes chat -q "Reply with exactly: PONG"
  --oneshot --quiet --source tool --yolo --run-budget 90` → stdout `session_id: 20260903_165737_e08e54\nPONG`, exit 0.
- **Hermes ↔ gsd-core already integrated**: `~/.hermes/gsd-core` symlinks to
  `~/.opencode/gsd-core-global` (v1.4.5) with `contexts/{dev,research,review}.md`, references,
  templates, workflows. The gsd-run shim (`~/.hermes/gsd-core/bin/gsd-tools.cjs`) is already on
  Hermes' config-path search list (`HERMES_HOME` appears in the shim bootstrap, seen in
  `soldier-logs/phase-11-*.debug.log`).
- **Dispatch to Hermes is pre-planned in docs**: `DISPATCH-COMPLETE-GUIDE.md:386-393`
  (`DISPATCH_BACKEND=hermes` → `scripts/dispatch/$DISPATCH_BACKEND.{py,cjs,go}`),
  `SCHEDULE-WAKEUP-GUIDE.md:370-402` (future `scripts/dispatch/hermes/dispatch.cjs` layout).
- **Node available**: `node v22.22.2` → `.cjs` files run without transpilation.
- **Test convention**: standalone bash suites, no bats (`tests/test-gsd-dispatch.sh:4`), fixtures
  via `mktemp` + `git init` (`:34-52`), stub-opencode pattern at `:331-345`. A new
  `tests/test-hermes-dispatch.sh` should stub the `hermes` binary the same way.
- **Audit pipeline (prerequisite, complete)**: manifest + finalize + event YAML exist
  (`scripts/gsd-dispatch-finalize.sh`, `tests/test-gsd-dispatch-finalize.sh`) from Phase 9/10.

### 3. What must be built

| Artifact | Status |
|----------|--------|
| `scripts/dispatch/hermes.cjs` (dispatch + workflow subcommands) | ❌ new |
| `RUNTIME` env branch in `gsd-dispatch.sh` + manifest `runtime` field | ❌ new (small) |
| `workflows/` template library (≥5 templates) | ❌ new |
| `tests/test-hermes-dispatch.sh` (+ stub) | ❌ new |
| `install.sh` handling for `.cjs` (chmod/global wrapper) | ❌ new (small) |
| `scripts/dispatch/README.md` + guide updates (retire fictional CLI) | ❌ new |
| Optional: machine registry + ssh/peer driver for 13.3 | ❌ new (scope — see O1) |

---

## Recommended Approach

All decisions below are made here for the planner.

### D1. Runtime selection: opt-in `RUNTIME=hermes`, opencode stays default

```bash
RUNTIME="${RUNTIME:-opencode}"
case "$RUNTIME" in
  opencode|hermes) ;;
  *) echo "✗ RUNTIME 必須是 opencode 或 hermes,得到: $RUNTIME"; exit 1 ;;
esac
```
- Add near `MODE`/`VARIANT` validation (`gsd-dispatch.sh:213-220`). Zero behaviour change when
  unset. Rationale: `PROJECT.md:127` locks "dispatch.sh 通用 bash" + opencode-first README; Hermes
  is a personal/experimental runtime (ROADMAP priority "低", `ROADMAP.md:797`). `DISPATCH_BACKEND`
  (docs) is retired in favour of `RUNTIME` (matches `RUNTIME_DIR` at `:247` and GSD Core terms).

### D2. `scripts/dispatch/hermes.cjs` — the single-run adapter

Invocation (from `gsd-dispatch.sh`, inside the existing `run_with_timeout` + `tee` pipeline):
```bash
node "${PROJECT_DIR}/scripts/dispatch/hermes.cjs" dispatch \
  --prompt-file <tmp-prompt> -m "$MODEL" -v "$VARIANT" --in "$TARGET_DIR" --budget 3600
```
`hermes.cjs dispatch` does (Node child_process, no new deps):
1. Read the prompt file (built by the existing `build_prompt` python at `:423-444`, written to a
   temp file by bash — mirrors `--query-file`'s safe-arbitrary-text contract).
2. Map VARIANT → `--reasoning`: `minimal→low`, `high→medium`, `max→max`. (Hermes levels:
   none/minimal/low/medium/high/xhigh/max/ultra. Default `high` ≈ `medium` keeps default cost in
   line with current behaviour; adjust in one constant.)
3. Spawn `hermes chat -q <prompt> --oneshot --quiet --source tool --yolo --run-budget <budget>
   --in <TARGET_DIR> -m <MODEL> --reasoning <mapped>` with stdio inherited (so the existing
   `tee`/`2>>` split keeps working — Hermes prints the final response to stdout).
4. Capture `session_id:` from stdout; export `HERMES_SESSION_ID` (or print `HERMES_SESSION_ID=…`
   on stdout so bash can capture it for `write_manifest_end`).
5. Exit with hermes' exit code; a timeout kill (SIGTERM from the wrapper) propagates as 143→
   mapped to 124/125 by the existing logic (`gsd-dispatch.sh:97-105`).

Rationale vs alternatives: (a) a bash `hermes.sh` would be more dependency-free, but the ROADMAP
explicitly names `hermes.cjs`, Node v22 is present, and gsd-core's own tooling is `.cjs`
(`gsd-tools.cjs`); (b) calling `hermes` directly in bash (no driver) is simplest but leaks the
session-id/reasoning parsing into the shared core script — the driver keeps the core
runtime-agnostic.

### D3. Complex workflows (13.1) — self-contained DAG runner, not kanban-daemon-first

`hermes.cjs workflow <file.yml>` — a ~150-line YAML-free-or-json interpreter. Use **JSON** (no
`yaml` npm dep; JSON is already the manifest format and Node parses it natively):
```json
{
  "steps": [
    { "id": "p2", "mode": "execute", "phase": "2", "depends_on": ["p1"], "when": {"summary_exists": "2"} },
    { "id": "p3", "mode": "execute", "phase": "3", "depends_on": ["p2"], "retry": {"max": 2, "variant": "max"} }
  ],
  "parallel": true
}
```
Each step shells out to `gsd-dispatch.sh` (or `hermes.cjs dispatch`); the runner records
`workflow-state.json` (step → status/duration/exit/session_id) and stops on hard failure (subject
to `retry`). This delivers 條件 (`when`/exit-code gates), 平行 (`parallel` + allSettled), 重試
(`retry`) in one self-contained file with no daemon dependency.

Rationale vs native kanban: `hermes kanban swarm`/`daemon` *is* the genuine distributed engine
and is the right tool for 13.3, but pulling a persistent daemon + SQLite board into the core
dispatch path violates the tool's "generic bash, no deps" posture and couples gsd-addon to one
user's Hermes board. DAG runner = library first, kanban = integration target for 13.3.

### D4. Session correlation (manifest generalization)

- Add `"runtime": "opencode"` to the manifest start JSON (`:497-512`) when writing; `hermes` sets
  `"runtime": "hermes"`.
- End section (`:535-563`): keep writing `opencode_session_id` for opencode runs; for hermes runs
  write the same field from `HERMES_SESSION_ID` (documented as "the runtime's session id"). Avoid
  a breaking schema rename in this phase; add an alias note in the event YAML. Ripple: finalize
  reads the field generically already (`scripts/gsd-dispatch-finalize.sh`), so only the event YAML
  docs + tests need a `runtime` assertion.

### D5. Templates (13.2) — ≥5, in a new top-level `workflows/`

1. `phase-chain.json` — phase N→N+1→N+2 (ROADMAP "phase 1→2→3 自動化"), `depends_on` chain,
   gates on `*-SUMMARY.md` existence.
2. `recovery.json` — detect failed dispatch (manifest `status: failed` or exit 125) → re-run with
   `VARIANT=max`, notify via `hermes send --to telegram`.
3. `cost-optimized-night.json` — `hermes cron create "0 2 * * *"` wrapper: `VARIANT=minimal`,
   `RUNTIME=hermes`, deliver completion to telegram. (Pattern already proven live on this box.)
4. `verify-gate.json` — check → (revise if blocker) → execute → code-review → verify golden path.
5. `parallel-waves.json` — fan-out independent phases, collect results (13.3 progress tracking
   seed).
6. (bonus) `monitor-watchdog.json` — `hermes cron create` with `--no-agent --monitor-script`
   pattern to alert on stale `.planning/soldier-logs` or un-finalized manifests.

### D6. Cluster / progress / monitoring (13.3) — minimal, reversible

- **Multi-machine**: `scripts/dispatch/machines.json` (name, host, ssh user/key, optional
  `hermes peer` name) + a small ssh driver invoked by `hermes.cjs workflow` step option
  `"machine": "<name>"` → `ssh <host> "cd <TARGET_DIR> && … gsd-dispatch …"`. Live host exists
  (`oracle-mcp-tunnel`); real execution is a human checkpoint (O1).
- **Progress tracking**: `workflow-state.json` per run + the existing manifest/event-YAML audit
  pipeline (Phase 9/10). Optional: `hermes kanban boards` per project for a visual board.
- **Monitoring/alerts**: post-dispatch `hermes send --to telegram "<phase> <mode> → ok/fail
  (session_id)"` hook in `gsd-dispatch.sh` when `RUNTIME=hermes` and `HERMES_ALERT` is set.
  Telegram is the established channel (existing cron `deliver: telegram`). OTLP stays off.

### D7. Install + docs

- `install.sh:34-40` copies `scripts/*`; add explicit `chmod +x scripts/dispatch/*.cjs` (current
  chmod only covers `*.sh`). Invoke via `node …` from bash so PATH wrapper is optional; optionally
  add a `gsd-hermes` global wrapper mirroring the `gsd-dispatch-finalize` pattern.
- Retire the fictional Hermes CLI from `SCHEDULE-WAKEUP-GUIDE.md:264-295` and
  `DISPATCH-COMPLETE-GUIDE.md:372-378`; replace with the verified matrix (D-Table in Executive
  Summary). Update `dispatch/README.md` runtime table.
- `tests/test-hermes-dispatch.sh`: stub `hermes` on PATH (fake binary echoing a canned response +
  `session_id:`), assert the `RUNTIME=hermes` branch produces a manifest with `runtime: hermes`
  and the session field; assert `RUNTIME` validation rejects typos; assert opencode default is
  unchanged (regression — existing suite stays green).

---

## Common Pitfalls

1. **Fictional CLI will mislead implementers.** Every existing doc invents
   `hermes task execute` / `hermes workflow create` (`SCHEDULE-WAKEUP-GUIDE.md:271-295`,
   `DISPATCH-COMPLETE-GUIDE.md:376-377`). None exist. If the planner copies them, the phase fails
   at step one. Fix: the research D-Table (this file) is the single source of truth for the real
   CLI.
2. **`--yolo` / approval prompts → idle timeout (exit 125).** Without `--yolo` (or
   `hooks_auto_accept: true` in `~/.hermes/config.yaml`), Hermes pauses at dangerous-command
   approvals; the soldier appears stuck; the idle watcher (`gsd-dispatch.sh:131-171`) kills it at
   600s → exit 125. Fix: always pass `--yolo` in the dispatch adapter (documented risk, same trade
   opencode made with blanket `permission: allow`).
3. **macOS has no `timeout` binary** (verified: `zsh: command not found: timeout`). Fix: reuse
   `run_with_timeout` (`:64-120`) — never shell out to `timeout`/`gtimeout` from hermes.cjs; use
   `--run-budget` + the wrapper instead.
4. **Reasoning vocabulary mismatch.** opencode `VARIANT ∈ {high,max,minimal}` (`:214-220`),
   hermes `--reasoning ∈ {none,minimal,low,medium,high,xhigh,max,ultra}`. Passing `--reasoning
   high` blindly works but silently changes cost/behaviour; passing `minimal`/`max` is valid by
   luck. Fix: D4 mapping in one constant, documented.
5. **Manifest schema coupling (Phase 9/10 regression risk).** The field is
   `opencode_session_id` (`gsd-dispatch.sh:554`) and the finalize pipeline + tests assert on it.
   Adding `runtime` must be additive + defaulted (`runtime=opencode` when absent) so
   `tests/test-gsd-dispatch-finalize.sh` and historical manifests keep working. Do **not** rename
   the field in this phase.
6. **`hermes` is a personal, non-portable dependency.** `~/.local/bin/hermes` + `~/.hermes/`
   state belong to this user. A public consumer without Hermes must get a clean error, not a
   cryptic `command not found` mid-pipeline. Fix: `gsd-dispatch.sh` pre-checks `command -v hermes`
   when `RUNTIME=hermes` and exits 1 with `HINT:` (mirrors the `HERMES_HOME` shim search and the
   tool's existing fail-fast error style, `:380-399`).
7. **Session-id format differs.** Hermes: `20260903_165737_e08e54` (no `ses_`); opencode:
   `ses_…`. The bash `extract_session_id` regexes (`:467-469`) are opencode-only. Fix: parse
   `session_id:` in hermes.cjs stdout; don't widen the bash regex.
8. **Cron only fires while the gateway runs.** `hermes cron` jobs require the launchd-supervised
   gateway (`hermes cron status` ✓ PID 34520). The cost-optimization template must `hermes cron
   status`-check and document `hermes gateway`/launchd supervision, or jobs silently stop.
9. **`install.sh` chmods only `*.sh`** (`install.sh:37`). A `.cjs` lands via `cp -r scripts/*`
   (`:34-40`) but won't be executable and has no wrapper. Fix: chmod + optional `gsd-hermes`
   wrapper (D7). Also the `dispatch/` root dir is installed separately (`install.sh:25-31`) — do
   not confuse `scripts/dispatch/` with the docs-only `dispatch/`.
10. **Hermes stdout is stateful/progress-laden on a TTY.** The verified contract used
    `--oneshot --quiet --source tool`; without `--quiet`, spinners/banners pollute the soldier log
    and the idle watcher's byte-growth heuristic (which measures `LOG_FILE` + `DEBUG_LOG_FILE`,
    `:689`) can misread. Fix: always `--quiet`; keep `--source tool` so dispatch sessions don't
    clutter `hermes sessions list`.

---

## Architectural Responsibility Map

| Capability | Tier / Component | Why there |
|-----------|------------------|-----------|
| `RUNTIME` env validation, `RUNTIME=hermes` branch, prompt build, timeout/idle watcher, manifest start/end, liveness, artifact discovery, exit-code contract | `scripts/gsd-dispatch.sh` (core, bash) | The core stays the single owner of dispatch lifecycle and the audit system; only the invocation block is runtime-selected. Zero-dependency lock (`PROJECT.md:127`) preserved. |
| Headless hermes invocation, VARIANT→reasoning map, `session_id:` capture, `--yolo`/`--run-budget`/`--in`, exit mapping | `scripts/dispatch/hermes.cjs` (new, Node) | Runtime-specific adapter; keeps opencode-specific details out of the core. Node v22 present; gsd-core precedent is `.cjs`. |
| Workflow DAG interpreter (condition/parallel/retry) + `workflow-state.json` | `scripts/dispatch/hermes.cjs workflow` subcommand | Self-contained, no daemon dependency; consumes the same phase-argument/roadmap rules as the core. |
| ≥5 workflow templates | top-level `workflows/` (new) | Declarative, shareable across projects, versionable — mirrors `gsd-test/workflows/` convention (`PROJECT-STRUCTURE.md:10-11`). |
| Scheduled / cost-optimized runs | `hermes cron create` (native) + template wrappers | Already live; gateway-supervised. No new daemon. |
| Multi-machine coordination | `scripts/dispatch/machines.json` + ssh driver + optional `hermes peer dm` | Coordination layer, 13.3; isolated so it can be deferred (O1) without touching 13.1/13.2. |
| Progress tracking / audit | existing `soldier-logs/` manifest + `dispatch-logs/` event YAML + new `workflow-state.json` | Reuses Phase 9/10 pipeline; `runtime` field added additively. |
| Monitoring / alerts | `hermes send --to telegram` hook + optional `hermes monitoring` (OTLP, off) | Telegram is the established channel (evidence-based default). |
| Install / zero-drift | `install.sh` (`scripts/*` copy `:34-40`, chmod extension) | `.cjs` executable bit + optional `gsd-hermes` wrapper; verify `bash install.sh && diff -q` (08-02 pattern). |
| Tests | `tests/test-hermes-dispatch.sh` (new, stubbed `hermes`), extend `tests/test-gsd-dispatch.sh` (RUNTIME validation), `tests/test-gsd-dispatch-finalize.sh` (runtime field) | Standalone bash, no bats, sibling convention (`test-gsd-dispatch.sh:4`). |

Cross-layer dependencies: `hermes.cjs` depends on `build_prompt` output (bash → temp file);
`write_manifest_end` depends on `HERMES_SESSION_ID` from hermes.cjs; finalize must tolerate the new
`runtime` field; templates depend on both `hermes.cjs dispatch` and `gsd-dispatch.sh` existing.
Tier placement verified against locked decisions: core-dependency-free (`PROJECT.md:127`), MODE
explicit (`ADR-0003`), prompts stay the single prompt source (`ADR-0002`), audit schema evolves
additively (Phase 9/10).

---

## Open Questions

`OPEN_QUESTION_RATIO: 1/11 (9%)`
`RESEARCH_STATUS: COMPLETE`

**Resolved in this research** (planner must not re-derive):
- ✅ **Headless contract** (R1): `hermes chat -q … --oneshot --quiet --source tool --yolo`
  answers, prints `session_id:`, exits 0 — verified live 2026-09-03.
- ✅ **"Workflow language" premise** (R1): no DSL exists; capabilities = chat/cron/kanban/peer/send.
- ✅ **Model**: `agnes-2.5-flash` is both the default (`gsd-dispatch.sh:200`) and Hermes' configured
  model — no change needed.
- ✅ **Runtime switch name**: `RUNTIME` (not `DISPATCH_BACKEND`), opt-in, opencode default.
- ✅ **VARIANT→reasoning**: minimal→low, high→medium, max→max.
- ✅ **Session correlation**: parse `session_id:` in hermes.cjs; manifest gains additive
  `runtime` field.
- ✅ **Workflow engine** (13.2): self-contained JSON DAG runner in `hermes.cjs`; kanban = 13.3
  target, not core dependency.
- ✅ **Alert channel** (R9): telegram (evidence: existing cron `deliver: telegram`, `hermes send
  --list`).
- ✅ **Cost params** (R6): `0 2 * * *`, `VARIANT=minimal`, deliver to telegram (matches
  `SCHEDULE-WAKEUP-GUIDE.md:96-110` example).
- ✅ **Sequencing vs Phase 16**: architecturally independent — Hermes work does not depend on the
  Codex runtime; can proceed in parallel or after, per roadmap schedule.

**Open — for the human:**
1. **O1 — Real multi-machine dispatch scope (13.3).** Must Phase 17 actually run dispatches on a
   remote host (e.g. `oracle-mcp-tunnel` @ 158.179.178.105, verified in `~/.ssh/config`), or is a
   working `machines.json` + ssh-driver scaffold with a local-only E2E enough? *Why research can't
   answer:* it is an infrastructure/business decision about which hosts are real dispatch targets
   (VM provisioning, credentials, whether the VM has gsd-addon + hermes installed). *Impact:*
   **critical for 13.3 scope only** — non-blocking for 13.1/13.2. Recommended default if left
   unresolved at plan time: build the scaffold + local E2E, mark live-VM dispatch as a human
   checkpoint.
2. **O2 — Public vs personal scope (confirm-optional).** Should Hermes be a documented public
   runtime of gsd-addon (README + GLOBAL-SETUP), or a personal opt-in `RUNTIME` with a "experimental"
   note? *Why research can't answer:* product/positioning decision. *Impact:* docs + install only;
   non-blocking. Recommended default: personal/experimental opt-in (matches ROADMAP priority "低").
3. **O3 — Default dispatch model/provider for Hermes runs (confirm-optional).** Use the current
   `MODEL` chain (`gsd-dispatch.sh:197-212`) defaulting to `agnes-2.5-flash`/Custom endpoint, or pin
   a specific provider (OpenRouter etc. are configured)? *Why research can't answer:* cost/quality
   preference. *Impact:* non-blocking; default already works.

No credentials/accounts block planning (telegram, ssh key, and provider creds already exist on this
machine; all consumed at runtime, none needed by the plan).

---

## Research Completeness Checklist

### 1. Technical Requirements
- [x] Each requirement decomposed into concrete technical capabilities (R1-R9 table)
- [x] Each capability has file:line citations (gsd-dispatch.sh:200,247,554,691-697; SCHEDULE-WAKEUP-GUIDE.md:264-295; DISPATCH-COMPLETE-GUIDE.md:386-393; ROADMAP.md:674)
- [x] Open question O1 marked [OPEN] (in Open Questions section)
- [x] O1 documents WHY research can't answer (infra/business decision about VM targets)

### 2. Current State
- [x] ≥3 file:line citations: `gsd-dispatch.sh:691-697` (invocation), `:200` (default model), `:497-563` (manifest), `:64-120` (timeout), `:462-478` (session extract)
- [x] Gaps explicitly identified: no RUNTIME switch, no scripts/dispatch/, manifest field is opencode-named, install.sh misses .cjs
- [x] Code/config examples cited with exact line numbers
- [x] Hermes state documented (live install, version, cron, gateway, peers=0, send targets)

### 3. Recommended Approach
- [x] ≥2 alternatives considered: (a) bash driver vs Node `.cjs`; (b) native kanban-daemon vs self-contained DAG runner; (c) `DISPATCH_BACKEND` vs `RUNTIME`
- [x] Rationale documented per decision (D1-D7)
- [x] Architecture decisions made explicit (runtime name, reasoning map, session field strategy, engine choice)
- [x] Trade-offs documented (daemon vs DAG; core-bash vs adapter; personal vs public)

### 4. Common Pitfalls
- [x] ≥3 pitfalls specific to this stack: fictional CLI (P1), `--yolo`→idle-timeout 125 (P2), macOS no `timeout` (P3), reasoning vocab (P4), manifest schema coupling (P5), non-portable hermes dep (P6), session-id format (P7), gateway-dependent cron (P8), install.sh `.cjs` chmod (P9), TTY progress pollution (P10)
- [x] Each has a concrete fix (no unresolved pitfalls)
- [x] Specific to this project/version (hermes v0.20.6, gsd-dispatch.sh exact lines, install.sh:37)

### 5. Architectural Responsibility Map
- [x] Each capability assigned to a layer/component (table above)
- [x] Cross-layer dependencies documented (build_prompt → hermes.cjs → write_manifest_end → finalize → templates)
- [x] Tier placement verified against locked decisions (PROJECT.md:127 zero-dep, ADR-0002/0003, Phase 9/10 audit schema)
- [x] No unassigned capabilities; 13.3 machine-driver flagged scope-dependent (O1)

### 6. Open Questions Summary
- [x] All [OPEN] consolidated (O1-O3, of which O1 is genuinely open; O2/O3 confirm-optional with defaults)
- [x] Reason documented for each (infra/business, product positioning, cost preference)
- [x] Impact documented (O1 critical for 13.3 only, non-blocking for 13.1/13.2; O2/O3 non-blocking)

**Ratio check:** 1 open / 11 total questions = 9% ≤ 20% → **RESEARCH COMPLETE, planner may proceed.**

---

## References

- `scripts/gsd-dispatch.sh` (`DEFAULT_MODEL:200`, `VARIANT:214-220`, `TARGET_DIR:247-248`,
  `LOG_TS/manifest:254-260`, `extract_session_id:462-478`, `manifest start:480-521`,
  `manifest end:525-567`, `run_with_timeout:64-120`, `idle watcher:131-171`, `invocation:682-698`,
  `error mapping:700-706`, `liveness:714-729`, `artifact discovery:779-846`, `final exit:904`)
- `scripts/gsd-dispatch-finalize.sh` (event YAML pipeline consumed by Phase 17 progress tracking)
- `SCHEDULE-WAKEUP-GUIDE.md` (`:264-295` fictional Hermes CLI to retire; `:96-110` cost example)
- `dispatch/DISPATCH-COMPLETE-GUIDE.md` (`:372-378` fictional CLI; `:386-393` DISPATCH_BACKEND plan)
- `dispatch/README.md` (`:155` runtime matrix "Hermes ⏳ 規劃")
- `install.sh` (`dispatch/` copy `:25-31`, `scripts/*` copy `:34-40`, chmod `:37`)
- `PROJECT.md` (`:21,79` Hermes planned runtime; `:127` zero-dependency lock)
- `ROADMAP.md` (`:644-676` Phase 17 section; `:797` priority "低")
- `.planning/adr/0001-0003` (state tracking, prompt alignment, MODE-explicit safety gate)
- Live evidence (2026-09-03): `hermes --version` = 0.20.6; `hermes status` (model agnes-2.5-flash,
  gateway launchd PID 34520); `hermes cron list/status` (2 live jobs); `hermes send --list`
  (telegram targets); `hermes kanban boards/list`; `hermes peer list` (0); `hermes monitoring
  status` (OTLP disabled); live headless call → `PONG` + `session_id: 20260903_165737_e08e54`,
  exit 0; `node v22.22.2`; `~/.ssh/config` (`oracle-mcp-tunnel`); `~/.hermes/gsd-core` → gsd-core-global
  v1.4.5 with `contexts/{dev,research,review}.md`