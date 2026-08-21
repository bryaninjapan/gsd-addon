# 08-02 Summary — Soft Idle Timeout (ROADMAP 8.3)

**Executed:** 2026-08-21 (gsd-executor, local)
**Plan:** 08-02-PLAN.md — covers ROADMAP 8.3 only. 8.1 + 8.2 were already implemented and committed by 08-01.
**Status:** All 3 tasks complete; no human checkpoint (research pre-decided N=600s, `0` disables, exit 125 — no open decision required).

## What was built

| File | Change | Purpose |
|------|--------|---------|
| `scripts/gsd-dispatch.sh` | MODIFIED | New `_idle_watch()` background watcher inside `run_with_timeout`; new `DISPATCH_IDLE_TIMEOUT` env (default `600`, `0`=disable, validated `^[0-9]+$` in the `DISPATCH_LOG_LEVEL` idiom); idle-kill→exit **125** via `.idle-fired` marker (143→125 when marker present, 143→124 otherwise); distinct `✗ IDLE TIMEOUT:` banner; liveness mechanism line; `DRY_RUN: IDLE_TIMEOUT=`; file-header env doc + usage example |
| `tests/test-gsd-dispatch.sh` | MODIFIED | Config validation (default 600, `0` disables, `abc`/`-5` rejected w/ HINT); idle-kill E2E (exit 125 + banner + debug.log, ₍≈6s≪3600s₎); no-false-kill E2E (exit 0, ≥5 markers, ≈13s); isolated `run_with_timeout`/`_idle_watch` seam (125 in ~2s, natural `true`→0 in ~0s — pipe-hold guard); `IDLE_TIMEOUT` added to the DRY_RUN key-presence loop |
| `DEVELOPMENT-WORKFLOW.md` | MODIFIED | "三層超時保護"→"四層" table (hard 3600s / soft idle 600s default / curl 5s / git-diff degraded); 「超時不會誤觸發」 notes the 600s default vs ~2.5min observed silence and the `0` escape hatch; new 錯誤 4: Idle Timeout (exit 125) troubleshooting section |

## Tasks completed

- **Task 1 (tracer):** soft idle-timeout watcher in `run_with_timeout` + `DISPATCH_IDLE_TIMEOUT` + marker-based exit-125 mapping. ✓
- **Task 2 (auto/tdd):** both ROADMAP scenarios automated (idle-kill / no-false-kill) + config validation + `run_with_timeout` unit seam. ✓
- **Task 3 (auto/tdd):** four-layer timeout doc delta + exit-125 troubleshooting + install-sync proof. ✓

## Deviations from the plan (and why)

1. **`_idle_watch` fires on the *most recent* growth across all files, not the "lowest last-change" as the plan's Task 1 step 2 literally phrased it.** The plan must have meant the correct "stall only when **both** logs are flat" semantics (Research Pitfall #4). The literal "lowest last-change" would have false-killed whenever *one* of the two logs was still growing (its old sibling's stale timestamp would trigger a fire). The implemented watcher tracks the max of per-file `last_growth` (the most recent activity across all watched files) and fires only when that is ≥ `secs` old — i.e. both soldier + debug logs genuinely flat. Verified by the no-false-kill E2E (growing soldier log + flat debug log → not killed).
2. **The isolated seam asserts `rc=125` + fast elapsed instead of "marker exists after return".** Task 2 step 4's acceptance wanted the `.idle-fired` marker present after `run_with_timeout` returns, but the plan's own Task 1 satisfies the no-lingering-marker invariant (threat model T-08-301 / review I-1) by *consuming* the marker (`rm -f`) inside `run_with_timeout` immediately after the exit decision — so by the time the function returns the marker is legitimately gone. `rc=125` is only reachable when a marker existed at decision time, so it already proves the idle watcher fired. The seam keeps the stronger/more-useful check (125 + ≪ hard timeout + no pipe-hold) and does not assert an impossible post-return marker.

## Out of scope (executed by 08-01, committed earlier)

ROADMAP **8.1** (debug-log visibility) and **8.2** (`MODE=pattern-map`) — verified shipped in the source and installed copy before this plan ran.

## Commands to verify the phase goal end-to-end

```bash
# 8.3 Task 1 + 2 (dispatch script + tests)
bash -n scripts/gsd-dispatch.sh
bash tests/test-gsd-dispatch.sh            # 40 PASS / 0 FAIL (31 pre-existing + 9 new)

# dry-run surfacing
DISPATCH_DRY_RUN=1 bash scripts/gsd-dispatch.sh 8               # DRY_RUN: IDLE_TIMEOUT=600
DISPATCH_IDLE_TIMEOUT=0 DISPATCH_DRY_RUN=1 bash scripts/gsd-dispatch.sh 8   # =0
DISPATCH_IDLE_TIMEOUT=abc bash scripts/gsd-dispatch.sh 8        # exits non-zero + HINT

# docs + install no-drift
cd "$(git rev-parse --show-toplevel)"
grep -q '四層超時保護' DEVELOPMENT-WORKFLOW.md
grep -q 'DISPATCH_IDLE_TIMEOUT' DEVELOPMENT-WORKFLOW.md
grep -q 'exit 125' DEVELOPMENT-WORKFLOW.md
bash install.sh >/dev/null
diff -q scripts/gsd-dispatch.sh "$HOME/.claude/gsd-addon/scripts/gsd-dispatch.sh"

# regression (untouched scripts)
bash tests/test-gsd-dispatch-debug.sh
bash tests/test-gsd-dispatch-chain.sh
bash tests/test-cross-project-e2e.sh

# retry wrapper byte-identical
git diff --stat scripts/dispatch-with-retry.sh   # empty
```
