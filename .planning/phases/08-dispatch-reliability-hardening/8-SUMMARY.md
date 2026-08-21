# Phase 8 Summary — Dispatch Reliability Hardening

**Executed:** 08-01: 2026-08-20 (dispatched opencode soldier) · 08-02: 2026-08-21 (gsd-executor, local)
**Plan:** 08-01-PLAN.md (8.1 + 8.2) + 08-02-PLAN.md (8.3). The whole phase now ships all three ROADMAP items.
**Status:** All tasks complete; no human checkpoint.

## What was built

| File | Change | Purpose |
|------|--------|---------|
| `prompts/pattern-map.md` | NEW | 8th dispatch prompt template (mirrors `research.md`): makes `gsd-pattern-mapper` dispatchable; outputs `<PHASE>-PATTERNS.md` |
| `scripts/gsd-dispatch.sh` | MODIFIED | (8.2) `pattern-map` wired at all four MODE touch points (case, usage, output-discovery for `*-PATTERNS.md`, next-step hint) + header docs; (8.1) `LOG_TS`/`DEBUG_LOG_FILE`, validated `DISPATCH_LOG_LEVEL`, `--print-logs --log-level` on `opencode run` with stderr routed to the debug log, debug path surfaced in header + tail-f hints + liveness diagnostics, `DRY_RUN` keys extended |
| `scripts/gsd-dispatch-debug.sh` | MODIFIED | `mode_install` prompt check replaced stale numeric `-ge 5` with by-name check over the 8 dispatchable modes |
| `tests/test-gsd-dispatch.sh` | MODIFIED | pattern-map dry-run, invalid-MODE rejection, 4-touch-point structural, debug-split dry-run, stubbed-`opencode` E2E (argv capture, `-debug.log` exists w/ stderr marker, soldier log stdout-only, OPENCODE_SELF regex intact) |
| `tests/test-gsd-dispatch-debug.sh` | MODIFIED | complete-install reports all 8 templates; deleted `pattern-map.md` is named missing |

## 08-02 (ROADMAP 8.3 — soft idle timeout), executed 2026-08-21

| File | Change | Purpose |
|------|--------|---------|
| `scripts/gsd-dispatch.sh` | MODIFIED | `_idle_watch()` watcher inside `run_with_timeout`; `DISPATCH_IDLE_TIMEOUT` (default 600, `0` disables, validated); idle-kill→exit 125 via `.idle-fired` marker (143→125 vs 143→124); `✗ IDLE TIMEOUT:` banner; liveness mechanism line; `DRY_RUN: IDLE_TIMEOUT=` |
| `tests/test-gsd-dispatch.sh` | MODIFIED | config validation; idle-kill E2E (125 + banner + debug.log, ≪3600s); no-false-kill E2E (0, ≥5 markers); isolated `run_with_timeout` seam (pipe-hold + 125-timing guard) → 40 PASS / 0 FAIL |
| `DEVELOPMENT-WORKFLOW.md` | MODIFIED | "四層超時保護" table (hard 3600s / soft idle 600s / curl 5s / git-diff); exit-125 troubleshooting section; `DISPATCH_IDLE_TIMEOUT` tuning note |

見 `08-02-SUMMARY.md` 完整 08-02 細節與 deviations。

## Tasks completed

- **Task 1 (tracer):** MODE=pattern-map end-to-end — template, 4 touch points, TODAY hoist, rendered-prompt dry-run seam, stubbed-opencode E2E. ✓
- **Task 2 (auto/tdd):** Dispatch debug-log visibility — `--print-logs`/`--log-level` into a separate `-debug.log`. ✓
- **Task 3 (auto/tdd):** Debug-tool by-name prompt verification; tests; `bash install.sh` sync of the installed copy. ✓
- **08-02 Task 1 (tracer):** soft idle-timeout watcher in `run_with_timeout` + `DISPATCH_IDLE_TIMEOUT` + marker-based exit-125 mapping. ✓
- **08-02 Task 2 (auto/tdd):** idle-kill / no-false-kill E2E + config validation + `run_with_timeout` unit seam (40 PASS / 0 FAIL). ✓
- **08-02 Task 3 (auto/tdd):** four-layer timeout doc delta + exit-125 troubleshooting + install-sync proof (`DOCS_AND_INSTALL_SYNC_OK`). ✓

## 08-02 Deviations (also recorded in 08-02-SUMMARY.md)

1. `_idle_watch` fires on the **most recent** growth across both logs (max `last_growth`), not the plan's literal "lowest last-change" — required to correctly implement "stall only when both logs flat" (else one growing log + one stale sibling would false-fire).
2. The isolated seam asserts `rc=125` + fast elapsed rather than "marker exists after return" — the marker is legitimately consumed (rm'd) inside `run_with_timeout` to satisfy the no-lingering-marker invariant; `rc=125` already proves the watcher fired.

## Deviations from the plan (and why)

1. **`run_with_timeout` natural-exit hang fix (Task 1, in `scripts/gsd-dispatch.sh`).** The plan's required stub-`opencode` E2E (stub exits 0) exposed a latent bug: after any command finishes naturally, the watcher's `( sleep 3600 ... )` held the pipeline pipe open and `wait "$watcher_pid"` blocked for the full window — so the run never returned 0 promptly. In production this is masked because real `opencode` hits the 3600s timeout (the known upstream auto-exit bug), which is why prior phases "worked." Minimal fix: redirect the watcher's fds to `/dev/null` (so it can't hold the pipe open) and `kill -TERM` the watcher by PID after the command finishes (guarded with `|| true` so `set -e` still sees the correct exit). Timeout path verified to still return 124. This is a genuine reliability improvement in the phase's own spirit (dispatch reliability), and was necessary to satisfy the plan's own stub-E2E "exits 0" acceptance criterion.
2. **Task 1 step 5 soldier-log count glob.** The original `phase-8-*.log` glob now also matches the new `-debug.log` sibling, so the count assertion was updated to filter `*-debug.log` — a test-side accommodation to the new file, not a behavior change.

## Commands to verify the phase goal end-to-end

```bash
# Task 1 + 2 (dispatch script)
bash -n scripts/gsd-dispatch.sh
bash tests/test-gsd-dispatch.sh            # 31 PASS / 0 FAIL

# Task 3 (debug tool) + install sync
bash -n scripts/gsd-dispatch-debug.sh
bash tests/test-gsd-dispatch-debug.sh      # 7 PASS / 0 FAIL
bash install.sh
test -f "$HOME/.claude/gsd-addon/prompts/pattern-map.md"
grep -q -- '--print-logs' "$HOME/.claude/gsd-addon/scripts/gsd-dispatch.sh"
grep -q 'pattern-map'    "$HOME/.claude/gsd-addon/scripts/gsd-dispatch.sh"

# Direct dry-run proving template selection + full substitution
MODE=pattern-map DISPATCH_DRY_RUN=1 bash scripts/gsd-dispatch.sh 8
# → DRY_RUN: PROMPT_TEMPLATE=.../prompts/pattern-map.md, DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=0

# Regression (untouched scripts)
bash tests/test-gsd-dispatch-chain.sh
bash tests/test-cross-project-e2e.sh
```

## Out of scope

ROADMAP **8.3 soft idle timeout** — delivered by 08-02 (see above). No remaining Phase 8 items. Upstream opencode issue tracking stays in backlog 999.1 (not phase-plannable). The installed copy at `~/.claude/gsd-addon` is byte-identical to source (verified by `bash install.sh` + `diff -q`), closing the Phase 8 no-drift criterion.
