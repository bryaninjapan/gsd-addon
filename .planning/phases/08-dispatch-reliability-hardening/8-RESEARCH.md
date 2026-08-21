---
phase: 8
type: research
title: "Dispatch Reliability Hardening — 8.3 Soft Idle Timeout design (8.1/8.2 state verification)"
date: 2026-08-21
---

# Phase 8 Research: Dispatch Reliability Hardening

## Executive Summary

Phase 8 has three ROADMAP items. **8.1 (debug-log visibility) and 8.2 (MODE=pattern-map) are already implemented and committed** — the source repo and the installed copy `~/.claude/gsd-addon` are byte-for-byte in sync (verified 2026-08-21). The only remaining planning-and-execution work is **8.3: the soft idle timeout**.

The gap it closes: when the opencode process hangs after genuinely finishing its work (the non-deterministic upstream `opencode run` auto-exit bug documented in `.planning/debug/opencode-not-auto-exit.md`, and now pinned as backlog phase 999.1), the *only* backstop today is the hard `run_with_timeout 3600` — a hang can cost up to an hour of dead time. 8.3 layers a **soft idle timeout** under that hard timeout: if the log files stop growing for N minutes, treat the dispatch as hung and SIGTERM early.

This research resolves all three design questions ROADMAP 8.3 explicitly flagged: pick N, decide whether N varies by MODE, and design against false-killing legitimate long dispatches. Everything needed to write `08-02-PLAN.md` (per 08-CONTEXT.md Decision 1, that plan targets 8.3 only; 8.1+8.2 are already shipped) is below, with file:line citations and a concrete implementation strategy.

---

## Technical Requirements

Decomposing ROADMAP 8.3 into concrete capabilities:

1. **Idle-detection primitive.** While the dispatch runs, detect "no new content in the dispatch logs for a threshold period N". Two candidate signals exist and both must be usable: the soldier log (`LOG_FILE`, opencode stdout via `tee`) and the debug log (`DEBUG_LOG_FILE`, opencode stderr from `--print-logs`). The primitive must be a **pure-bash** addition consistent with the project's no-external-tools rule (`run_with_timeout` is hand-rolled exactly because `timeout`/`gtimeout` are not guaranteed — `scripts/gsd-dispatch.sh:55-86`).
2. **Layered timeout architecture.** The soft idle timeout must *stack under* the existing hard `run_with_timeout 3600` (`scripts/gsd-dispatch.sh:336-343`), not replace it, and must not change the hard-timeout behavior or the `124`-on-timeout contract that `dispatch-with-retry.sh` depends on (`scripts/dispatch-with-retry.sh:58-60` classifies 124 as retryable).
3. **Early-termination semantics.** On idle detection, terminate the hung `opencode` process and map to a **distinct exit code** so the operator (and `dispatch-with-retry.sh`) can tell "idle-stall" apart from "hit the 3600s wall". This matters because both currently collapse to the same `run_with_timeout` exit path.
4. **No false-kill of legitimate dispatches.** A dispatch that is silently thinking, reading a large tree, or running a long tool call must not be killed. This is the hardest requirement — see Recommended Approach for how thresholds are chosen against observed data.
5. **Testability.** "log stops growing past threshold" and "log keeps growing" must both be simulated without waiting real minutes (ROADMAP 8.3 test requirement). This forces the idle threshold and the growth signal to be env-overridable, exactly like `DISPATCH_LOG_LEVEL` is today (`scripts/gsd-dispatch.sh:116-124`).
6. **Unchanged surfaces (non-regression constraint).** 8.1's stream split (`2>>"$DEBUG_LOG_FILE"` on the inner command at `scripts/gsd-dispatch.sh:342`), the `DISPATCH_RC` capture, the liveness checks, and the `OPENCODE_SELF` stray-file regex must all keep working. Any new background watcher must not hold pipe fds open — the exact bug `08-01` Task 1 already fixed.

**Out of scope (hard boundary):** 8.1 and 8.2 implementation work; any upstream opencode issue work (that's backlog 999.1); touching `run_with_timeout`'s hard-timeout semantics.

---

## Current State

### What already ships (8.1 + 8.2 done — do not re-plan)

| File | State | Where |
|---|---|---|
| `prompts/pattern-map.md` | NEW, committed | 8th prompt template (`git log 1aab8bc`) |
| `scripts/gsd-dispatch.sh` | MODIFIED, committed | MODE=pattern-map at all four touch points; `--print-logs --log-level` (`git log 1aab8bc b40c112`) |
| `scripts/gsd-dispatch-debug.sh` | MODIFIED, committed | by-name prompt verification replacing stale `-ge 5` (`git log 3804602`) |
| `tests/test-gsd-dispatch.sh`, `tests/test-gsd-dispatch-debug.sh` | MODIFIED, committed | 31 + 7 assertions, all PASS (verified 2026-08-21) |
| `~/.claude/gsd-addon` | IN-SYNC | `diff -q` confirms byte-identical for the 3 key files |

The 08-01 execution also shipped a **latent-bug fix in `run_with_timeout` itself**: the watcher's sleep now has its fds redirected to `/dev/null` and is killed by PID after the command finishes (see `scripts/gsd-dispatch.sh:64-84` and `8-SUMMARY.md` "Deviations"). Any 8.3 idle-watcher must be written with the same discipline or it will reintroduce the pipe-hold bug it fixed.

### The exact site 8.3 must touch

**The hard timeout wrapper** — `scripts/gsd-dispatch.sh:60-86`:

```bash
run_with_timeout() {
  local secs="$1"; shift
  "$@" &
  local cmd_pid=$!
  # Watcher fds are redirected to /dev/null so that, even if this watcher (or its
  # `sleep` child) is still alive, it can never hold upstream pipe fds open ...
  ( sleep "$secs" && kill -TERM "$cmd_pid" 2>/dev/null ) >/dev/null 2>&1 &
  local watcher_pid=$!
  local exit_code=0
  if wait "$cmd_pid" 2>/dev/null; then
    exit_code=0
  else
    exit_code=$?
    [[ "$exit_code" -eq 143 ]] && exit_code=124
  fi
  kill -TERM "$watcher_pid" 2>/dev/null || true
  wait "$watcher_pid" 2>/dev/null || true
  return "$exit_code"
}
```

**The invocation it wraps** — `scripts/gsd-dispatch.sh:336-343`:

```bash
  run_with_timeout 3600 opencode run \
    -m "$MODEL" \
    --print-logs \
    --log-level "$DISPATCH_LOG_LEVEL" \
    ${VARIANT:+--variant "$VARIANT"} \
    ${SERVER_URL:+--attach "$SERVER_URL"} \
    "$FULL_PROMPT" 2>>"$DEBUG_LOG_FILE"
```

**The two log files that define "growth"** — `scripts/gsd-dispatch.sh:110-113`:

```bash
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
LOG_TS="$(date +%Y%m%d-%H%M%S)"
LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}.log"
DEBUG_LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-debug.log"
```

**The env-var validation idiom to copy** — `scripts/gsd-dispatch.sh:116-124` (the `DISPATCH_LOG_LEVEL` case block). 8.3 should add a twin: `DISPATCH_IDLE_TIMEOUT` with a shared default, validated, and documented in the file-header env block at line 27.

**Exit-code contract** — `scripts/gsd-dispatch.sh:345-349` maps `$DISPATCH_RC`; `dispatch-with-retry.sh:54-60` treats 124 as retryable and 130/143 as non-retryable. A new idle-triggered exit code must be chosen to slot into this taxonomy (see Recommended Approach — pick **125**, never 143, because 143 means "user/script SIGTERM" and would dangerously read as non-retryable user interrupt to the retry wrapper).

**Liveness/diagnostics** — `scripts/gsd-dispatch.sh:358-367` already prints both log sizes; 8.3's kill event should append an explicit `Idle timeout` marker there so the report names the mechanism, not just a generic nonzero.

### Relevant observed activity patterns (evidence for threshold selection)

From the actual 2026-08-21 `phase-8-20260821-221915-debug.log` captured under `--print-logs --log-level DEBUG`:

- The debug log grows **in bursts tied to model turns**: `loop session.id=... step=N` lines appear roughly every 2–164 seconds during live work (raw gaps observed: 4s, 2s, 9s, 2s, 9s, 3s, 2s, 4s, 9s, 9s, 62s, 146s, 6s). The two longest gaps (62s, 146s) were mid-tool-call reads; **a legitimately working dispatch can be silent for ~2.5 minutes at a stretch** in the debug log.
- `message=tracking hash`, `evaluated permission`, `process session.id` lines interleave, giving extra growth signals beyond just `loop`.
- In the soldier log, opencode's progress spinners use `\r` overwrites — the codebase itself warns at `scripts/gsd-dispatch.sh:413-415` that **line counting / tail-based activity judgment is unreliable**; byte-size growth is the robust signal.

**Threshold implication:** N must be comfortably larger than the largest legitimately-observed silence (~2.5 min in this repo's own debug log, and larger dispatches / heavier repos can plausibly stretch to 5–10 min of genuine silence inside a single long tool call). Any N below ~8–10 minutes risks killing real research/execute dispatches on big trees (the same scale problem the `opencode` hang was originally observed on: soapwavehealing, 9592 files, see `.planning/debug/opencode-not-auto-exit.md:41`).

---

## Recommended Approach

### Decision 1 — Where the idle detector lives: `run_with_timeout` gains an optional idle watchdog

Do **not** bolt the idle watcher onto `gsd-dispatch.sh`'s post-`run_with_timeout` code — by then the wait is over and `cmd_pid` is gone. The idle watcher must know the child PID **while the child is running**, and the child PID exists only inside `run_with_timeout`. So extend `run_with_timeout` to accept an optional `--idle <seconds>` (or an env var — see Decision 2) that spawns a second background watcher alongside the existing hard-timeout watcher:

```bash
run_with_timeout() {
  local secs="$1"; shift
  # optional: IDLE_SECS / IDLE_LOG_FILES parsed from env (Decision 2)
  "$@" &
  local cmd_pid=$!
  ( sleep "$secs" && kill -TERM "$cmd_pid" 2>/dev/null ) >/dev/null 2>&1 &
  local watcher_pid=$!
  if [[ -n "${IDLE_SECS:-}" && -n "${IDLE_LOG_FILES:-}" ]]; then
    ( _idle_watch "$IDLE_SECS" "$IDLE_LOG_FILES" "$cmd_pid" ) >/dev/null 2>&1 &
    local idle_watcher_pid=$!
  fi
  ...
  # natural-exit cleanup must kill BOTH watchers by PID, with fds nulled (pipe-hold guard)
  kill -TERM "$watcher_pid" "${idle_watcher_pid:-}" 2>/dev/null || true
  wait "$watcher_pid" 2>/dev/null || true
  [[ -n "${idle_watcher_pid:-}" ]] && wait "$idle_watcher_pid" 2>/dev/null || true
  return "$exit_code"
}
```

`_idle_watch` is a **pure-bash polling loop**: every `<poll>` seconds (e.g. 30s), record byte sizes of the listed log files via `wc -c`; if *all* listed files' sizes have been unchanged for `>= IDLE_SECS` seconds, `kill -TERM "$cmd_pid"` and exit. Because it runs with fds redirected to `/dev/null` and is killed by PID on natural completion, it cannot reintroduce the pipe-hold bug (`scripts/gsd-dispatch.sh:64-84` comment is the contract to preserve).

**Why both log files, not just one:** if an operator sets `DISPATCH_LOG_LEVEL=INFO|WARN|ERROR`, the debug log's `loop`/`tracking hash` burst signal thins out dramatically (observed levels: 275 INFO lines vs 4 DEBUG in the sample run) — or disappears entirely at `ERROR`. The soldier log (stdout) is the reliable baseline; the debug log adds sensitivity. Monitoring both, and treating the dispatch as stalled only when **both** are flat, is the safest false-positive-avoidance posture.

### Decision 2 — Threshold selection and per-MODE variance

**Recommended default: N = 600 seconds (10 minutes), uniform across MODEs, overridable per-invocation.**

Rationale:
- **Anchored to observed worst-case silence.** This repo's own 8.1-flagged debug log shows a working dispatch is silent ≤ ~2.5 min at a stretch. Real-world long-tool-call dispatches on heavy repos can legitimately stretch to ~5 min. N=600 gives ≥ 2× headroom over the largest plausible legit silence while cutting a hang from **up to 3600s → max 600s of dead time**.
- **Why not per-MODE thresholds:** the data does not support it. Research, plan, and execute all run the *same* opencode tool loop with the same bursty log profile (the sample run above was a `research`-lane dispatch; the burst pattern is identical to execute). A per-MODE table adds config surface and test matrix for zero measured benefit. **If** a future phase observes execute-mode false kills, the knob to turn is the single `DISPATCH_IDLE_TIMEOUT` default, not a table.
- **Why not a tiny N (60–120s):** would false-kill legitimately silent model turns and long tool calls on big repos — the exact "誤殺仍在合理長任務中的派工" failure ROADMAP warns about. The hard 3600s cap already bounds the worst case; the soft timeout's job is to shrink the *hang* cost, not to police model thinking speed.

**Config shape:** new env var `DISPATCH_IDLE_TIMEOUT` — seconds, default `600`, `0` disables the idle watcher entirely (back-compat escape hatch), validated by a `case`/regex block identical in shape to `DISPATCH_LOG_LEVEL` (`scripts/gsd-dispatch.sh:116-124`), documented in the file-header env block (line 27), and surfaced as a `DRY_RUN: IDLE_TIMEOUT=` line in the `DISPATCH_DRY_RUN` block (`scripts/gsd-dispatch.sh:270-284`) so tests can assert it like every other knob.

**Polling interval:** fixed child constant (e.g. 30s) `IDLE_POLL`; needs no user-facing knob in v1. For tests, `DISPATCH_IDLE_TIMEOUT` set small (e.g. 5s) is enough — see Decision 4.

### Decision 3 — Distinct exit code: **125**

Idle-kill must return a code the downstream stack reads unambiguously:

- **124** is hard-timeout (retryable). Reusing it for idle would make `dispatch-with-retry.sh`, the timeout message at `scripts/gsd-dispatch.sh:345-349`, and the operator all see "3600s exceeded" when in fact the process was stalled at 10 min — a lie, and it defeats 8.3's whole purpose (accurate internal diagnosis evidence, ROADMAP success criterion 1).
- **143** means SIGTERM received by the script itself and is classified **non-retryable** as "user interrupt" (`dispatch-with-retry.sh:54-56`). Using 143 for `_idle_watch`'s `kill -TERM` would suppress the very retry a stalled migration usually deserves. **Do not use 143.**
- **125** is unclaimed in this codebase, is the conventional GNU-`timeout` "internal failure" code, and is not in the retry wrapper's non-retryable list — so an idle-killed dispatch is **retryable** (correct: `RETRY=true` should retry a stall), while the operator can still distinguish it from a 124 wall-hit.

Implementation: `_idle_watch` must signal *which* watcher fired. Cleanest pure-bash approach — the idle watcher writes a single marker byte (e.g. `printf x > "$LOG_DIR/.idle-fired"` before killing, guarded with fds nulled), and `run_with_timeout` maps `143 → 125` when that marker exists. Hard-timeout path leaves no marker → stays `124`. `dispatch-with-retry.sh` needs **zero changes** (125 falls through to its generic "other post-dispatch failure → retry" branch at line 72).

**Consequential change at `scripts/gsd-dispatch.sh:345-349`:** the current `if [[ $DISPATCH_RC -eq 124 ]]` timeout banner must gain a sibling for 125:
```bash
[[ $DISPATCH_RC -eq 125 ]] && echo "✗ IDLE TIMEOUT: 日誌已停止增長,判定卡住並提前終止 (${DISPATCH_IDLE_TIMEOUT}s)"
```
and the liveness section (`scripts/gsd-dispatch.sh:358-367`) should name the predicted evidence file (`DEBUG_LOG_FILE`) in its stall report — the exact "internal diagnostic evidence" the phase exists to provide.

### Decision 4 — Test plan (both ROADMAP-required scenarios)

Layering on the existing stub-`opencode` harness already in `tests/test-gsd-dispatch.sh:333-400` (stub writes `STUB_STDOUT_MARKER` + `STUB_STDERR_MARKER` then `exit 0`):

1. **"log stops growing past threshold"** (idle-kill fires): stub variant that writes one marker line then `sleep 60` (never exits on its own). Run with `DISPATCH_IDLE_TIMEOUT=5`. Assert exit code **125**; assert the idle banner line appears; assert wall-cli time << 3600s (the test would still pass/fail under a 120s harness timeout, but the `125` + banner assertions are the real contract); assert the `-debug.log` file exists so the diagnostic-evidence goal is met. Cleanup must kill the stray stub process (trap `pkill -P` or the stub must self-terminate — the harness already has a `trap EXIT` pattern at `tests/test-gsd-dispatch.sh:35`).
2. **"log keeps growing"** (idle-kill must NOT fire): stub variant writing a marker line every 1–2s for 12s then `exit 0`. Run with `DISPATCH_IDLE_TIMEOUT=5`. Assert exit **0** (no false kill), soldier log contains the markers, and no idle banner. This is the anti-false-positive regression test that keeps exactly the "多次派工誤殺" class of future bug out.
3. **`run_with_timeout` unit seam** (cheap): a tiny harness invoking `run_with_timeout 3 sleep 30` with `IDLE_SECS` env pointing at an inert temp log → exit 125 in ≈3s, not ≈30s; and `run_with_timeout 3 true` (immediate success) still returns 0 and kills both watchers cleanly (regression for the pipe-hold fix).
4. **Config validation:** `DISPATCH_IDLE_TIMEOUT=abc` → rejected with `HINT:`; `DISPATCH_IDLE_TIMEOUT=0` → dry-run shows idle-disabled; `DRY_RUN: IDLE_TIMEOUT=600` present by default (extend the existing `DRY_RUN` key-presence loop at `tests/test-gsd-dispatch.sh:140-147`).

### Decision 5 — No new files; docs get a delta

8.3 touches exactly the same surface as 8.1/8.2: `scripts/gsd-dispatch.sh` (+tests). `gsd-dispatch-debug.sh` needs no change (its prompt-count and diagnostic modes are unaffected by a new env var). `DEVELOPMENT-WORKFLOW.md`'s "三個層超時保護" table (`DEVELOPMENT-WORKFLOW.md:391-395`) becomes four rows — hard `opencode` 3600s, **soft idle 600s (default)**, curl 5s, git-diff degraded — and the "錯誤 3: Timeout (exit 124)" section gains an exit-125 note. `install.sh` needs no change (copies `scripts/*` and `prompts/*` wholesale).

---

## Common Pitfalls

1. **Reintroducing the pipe-hold bug (highest-risk).** `run_with_timeout`'s current watcher only works because its fds are nulled and it's killed by PID on completion (`scripts/gsd-dispatch.sh:64-84`). Any `_idle_watch` backround subshell that inherits the `| tee` pipe will keep the pipeline open after natural exit → `wait` blocks for the full idle window → dispatch never returns 0 promptly. **Every idle-watcher fd must be `>/dev/null 2>&1` and it must be `kill -TERM`'d by PID in the cleanup path.** This was literally a shipped bug fix; regressing it is the #1 review trap.
2. **Using 143 for the idle kill.** `kill -TERM`ing `opencode` yields `wait` exit 143, which `dispatch-with-retry.sh:54-56` classifies as non-retryable user interrupt. Apply the idle-marker → 125 mapping, or stalled dispatches silently stop being retried. Also keep the existing `[[ exit_code -eq 143 ]] && exit_code=124` for the hard-timeout path (that equivalence must remain).
3. **Judging "activity" by line count / tail.** The codebase explicitly warns `\r` progress spinners make tail-line-count a bad liveness signal (`scripts/gsd-dispatch.sh:413-415`). Measure **byte sizes** (`wc -c`), never grep/tail output, inside the idle watcher.
4. **Fixing on one log file.** Debug-log-only monitoring breaks when `DISPATCH_LOG_LEVEL` is non-DEBUG (burst signal thins: 275 INFO vs 4 DEBUG observed). Soldier-log-only monitoring stays warm during model turns but is coarser. Watch **both**, stall only when both are flat.
5. **Monitoring a file before it exists.** `mkdir -p "$LOG_DIR"` happens at `scripts/gsd-dispatch.sh:287`, before the dispatch; the log files are created when opencode first writes. The idle watcher seeing no file yet on poll-1 must treat ENOENT as "size 0", not "stalled". This is the classic off-by-one that false-kills a slow-starting process.
6. **Thresholds tuned against the wrong evidence.** N=120s would false-kill on a soapwavehealing-scale tree whose tool-call silence can reach ~150s (observed 146s gap in this repo's own log) or several minutes on heavier repos. Anchor N to measured worst-case silence + 2× headroom → 600s default; let operators lower it per-invocation via the env var if they want tighter walls for cheap lanes.
7. **set -euo pipefail interaction.** `gsd-dispatch.sh` runs under `set -euo pipefail` (line 53). The idle watcher writes "no-growth sensitivity" markers (`wc -c`, `find`) inside a backgrounded subshell — any command that returns nonzero in the watcher would normally abort it silently; guard with `2>/dev/null || true` inside `_idle_watch` the same way the existing watcher guards `kill ... 2>/dev/null`.
8. **Making N unconfigurable.** A hardcoded idle constant is a maintenance trap; a `DISPATCH_IDLE_TIMEOUT` env var (matching `DISPATCH_LOG_LEVEL`'s exact validation shape, `scripts/gsd-dispatch.sh:116-124`) is the established idiom and lets operators tune without editing code, and lets tests set N=5s.

---

## Architectural Responsibility Map

Single-tier shell CLI — same tier as 8.1/8.2 (plan-checker 7c noted no cross-tier map applies here). Capability placement:

| Capability | Layer | Placement |
|---|---|---|
| Idle detection loop (poll sizes, judge stall) | dispatch primitives | `run_with_timeout`'s new `_idle_watch` subfunction, `scripts/gsd-dispatch.sh` |
| Idle threshold config + validation | dispatch config | `DISPATCH_IDLE_TIMEOUT` env, validated in the `DISPATCH_LOG_LEVEL` idiom block (~line 116-124) |
| Which watcher fired → exit code | exit-code contract | `run_with_timeout` maps `143`→`125` via idle marker; hard path keeps `124` |
| Operator/retry-facing reporting | dispatch reporting | `125` banner at `scripts/gsd-dispatch.sh:345-349`; `DEVELOPMENT-WORKFLOW.md` timeout table adds a row |
| Retry semantics | retry layer | `dispatch-with-retry.sh` **unchanged** (125 auto-falls to "retryable other") |
| Test coverage | test layer | `tests/test-gsd-dispatch.sh` stub harness + `run_with_timeout` seam (no new test file) |

Boundary for the plan-checker: any 8.3 work must appear **only** in `scripts/gsd-dispatch.sh`, `tests/test-gsd-dispatch.sh`, and `DEVELOPMENT-WORKFLOW.md`. A plan touching `gsd-dispatch-debug.sh` or `install.sh` for 8.3 is scope creep.

---

## Open Questions

- **Q1 — Default idle threshold N = 600s.** RESOLVED by research: anchored to the single worst legitimately-observed silence (~146s in this repo's debug log; multi-minute possible on heavy trees) + 2× headroom, and configured to `DISPATCH_IDLE_TIMEOUT=600` with `0`=disable for back-compat. The planner should adopt 600 as the default and surface the env var for operator tuning; no human decision required beyond the ROADMAP's "N 的合理值" question, which this answers with data.
- **Q2 — Should N vary by MODE?** RESOLVED within the technical scope: no. Uniform 600s default driven by identical burst-log profiles across research/plan/execute and an unmeasured need; the env var is the single tuning knob. Flagging as an explicitly-revisitable design if a future phase reports execute false-kills — but do not plan a per-MODE table now.
- **Q3 — Exit code 125 for idle-kill, with 124 preserved for hard-timeout and 143 never used for a script-internal kill.** RESOLVED within the technical scope; 125 is unclaimed, retryable, and distinguishable. The only human-facing artifact is the banner wording.
- **Q4 — Should the idle watcher be enabled by default or behind `DISPATCH_IDLE_TIMEOUT` only when set?** RESOLVED: **default 600s** (matching `DISPATCH_LOG_LEVEL`'s `:-DEBUG` default pattern). Rationale: the phase's purpose is that a hang costs ~10 min instead of up to 60; opt-in would ship the fix disabled and Phase 8's stated success criterion ("不再需要等到 3600 秒硬性上限") would be unmet out of the box. `0` remains the explicit opt-out.
- **Q5 — Marker-file approach for watcher disambiguation (env-var vs function-local).** OPEN (minor, implementation detail only): whether `IDLE_SECS`/`IDLE_LOG_FILES` reach `run_with_timeout` as env vars consumed inside the function or as function args set by the caller. Both satisfy every requirement; the planner may choose based on the tracer's taste, constrained only by: the idle watcher must have its fds nulled, must be killed by PID on cleanup, must only fire when **both** log files are flat, and must map to 125. Recommend the env-var form to keep the `run_with_timeout` call site at line 336 visually unchanged apart from one line.

---

## Confirmation required from the human before the plan executes

1. **Default N = 600s (10 min) is acceptable** — and specifically acceptable that a *fail-open* posture (10-min silence) is the anti-false-kill boundary. If the operator wants tighter / looser walls for their own lanes, they can set `DISPATCH_IDLE_TIMEOUT` per dispatch; the shipped default stays 600.
2. **`0` disables the idle watcher** — confirm back-compat escape hatch is wanted (recommended: yes).
3. **Exit code 125** for idle-kills is acceptable as a new public contract (nobody consumes 125 today; retry wrapper treats it as retryable).
4. **Docs update is in scope** for `DEVELOPMENT-WORKFLOW.md` (timeout table + exit-125 troubleshooting note) as part of 8.3.