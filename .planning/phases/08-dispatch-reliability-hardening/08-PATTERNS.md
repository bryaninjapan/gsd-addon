# Phase 8: Dispatch Reliability Hardening - Pattern Map

**Mapped:** 2026-08-21
**Phase state:** 8.1 (debug-log visibility) + 8.2 (MODE=pattern-map) already implemented & committed (`8-SUMMARY.md`, `git log 1aab8bc b40c112 3804602`). This map covers the **only remaining** ROADMAP item — **8.3 soft idle timeout** — which `08-02-PLAN.md` will plan (per `08-CONTEXT.md` Decision 1, this pattern-mapping step is dispatched via the new `MODE=pattern-map`).
**Files analyzed:** 4 (2 scripts + 1 test suite + 1 doc; source tree reflects 8.1+8.2 already shipped)
**Analogs found:** 3 / 3 (all self-referential, in-file — 8.3 modifies existing code rather than creating new files)

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `scripts/gsd-dispatch.sh` (extend `run_with_timeout` with `_idle_watch` + `DISPATCH_IDLE_TIMEOUT` env + exit-125 mapping + banner) | controller / service (CLI dispatcher, subprocess supervisor) | process supervision / streaming (log-file polling) | Existing `run_with_timeout` lines 60-86 (same file) | exact (self-modification) |
| `tests/test-gsd-dispatch.sh` (idle-kill test, no-false-kill test, `run_with_timeout` seam, config-validation) | test | request-response (env-driven harness assertions) | Existing stub-`opencode` harness lines 333-400 + `run_dry` lines 25-29 | exact |
| `DEVELOPMENT-WORKFLOW.md` (timeout table + error-3 exit-125 note) | documentation | n/a | Existing "三層超時保護" table lines 388-397 + "錯誤 3" section lines 437-447 | exact |

No new files are created in 8.3 — `8-RESEARCH.md` Decision 5 explicitly bounds 8.3 to `scripts/gsd-dispatch.sh`, `tests/test-gsd-dispatch.sh`, `DEVELOPMENT-WORKFLOW.md`. `gsd-dispatch-debug.sh` and `install.sh` are **out of scope** per RESEARCH.md (touching them is scope creep). All patterns are self-referential: extend these files' own established conventions.

## Pattern Assignments

### 1. `scripts/gsd-dispatch.sh` — soft idle timeout (8.3)

**Analog:** itself — the existing hard `run_with_timeout` wrapper.

**The wrapper to extend** (`scripts/gsd-dispatch.sh` lines 60-86) — this is the exact site and the closest pattern for the new `_idle_watch` second watcher:
```bash
run_with_timeout() {
  local secs="$1"; shift
  "$@" &
  local cmd_pid=$!
  # Watcher fds are redirected to /dev/null so that, even if this watcher (or its
  # `sleep` child) is still alive, it can never hold upstream pipe fds open — which
  # would otherwise keep a `| tee` downstream from reaching EOF after the command
  # finishes naturally (08-01 Task 1 stub-E2E fix).
  ( sleep "$secs" && kill -TERM "$cmd_pid" 2>/dev/null ) >/dev/null 2>&1 &
  local watcher_pid=$!
  local exit_code=0
  if wait "$cmd_pid" 2>/dev/null; then
    exit_code=0
  else
    # wait 回傳 128+15=143(SIGTERM)代表被逾時終止,統一映射成 124
    exit_code=$?
    [[ "$exit_code" -eq 143 ]] && exit_code=124
  fi
  # Kill the watcher now that the command has finished, so this function returns
  # promptly instead of waiting out the full $secs sleep on natural completion.
  kill -TERM "$watcher_pid" 2>/dev/null || true
  wait "$watcher_pid" 2>/dev/null || true
  return "$exit_code"
}
```
**Pattern to follow for `_idle_watch`:**
- Spawn a **second** background watcher alongside the hard-timeout watcher (RESEARCH Decision 1), with every fd redirected `>/dev/null 2>&1` and `kill -TERM "$watcher_pid" "${idle_watcher_pid:-}"` in the cleanup path (`|| true`). This is a **non-negotiable discipline**: `8-RESEARCH.md` Pitfalls #1 notes the pipe-hold bug was a real shipped fix, and regressing it is the top review trap. The 08-01 comment at lines 64-67 is the contract to preserve.
- The 143→124 mapping at lines 74-76 must stay (hard-timeout path unchanged). Idle-kill uses a **marker dance** (RESEARCH Decision 3): `_idle_watch` writes `printf x > "$LOG_DIR/.idle-fired"` before `kill -TERM`, and `run_with_timeout` maps `143 → 125` when that marker exists — so idle and hard-timeout stay distinguishable.
- Inside `_idle_watch`, guard every nonzero-returning command (`wc -c`, `find`) with `2>/dev/null || true` because the whole file runs under `set -euo pipefail` (line 53) — same guard style the existing watcher uses for `kill ... 2>/dev/null`.

**Config-validation idiom to copy for `DISPATCH_IDLE_TIMEOUT`** — the existing `DISPATCH_LOG_LEVEL` case block (`scripts/gsd-dispatch.sh` lines 116-124) is the exact template (RESEARCH Decision 2):
```bash
DISPATCH_LOG_LEVEL="${DISPATCH_LOG_LEVEL:-DEBUG}"
case "$DISPATCH_LOG_LEVEL" in
  DEBUG|INFO|WARN|ERROR) ;;
  *)
    echo "✗ DISPATCH_LOG_LEVEL 必須是 DEBUG、INFO、WARN 或 ERROR,得到: $DISPATCH_LOG_LEVEL"
    echo "HINT: DISPATCH_LOG_LEVEL=INFO gsd-dispatch ${PHASE}  (預設 DEBUG,debug 流寫入 ${DEBUG_LOG_FILE})"
    exit 1
    ;;
esac
```
Add a twin `DISPATCH_IDLE_TIMEOUT="${DISPATCH_IDLE_TIMEOUT:-600}"` (default `600`, `0` disables), same `case`/regex shape, same `✗`/`HINT:` error text, and document it in the file-header env block at line 27. Sequence it with the sibling log/level vars (so the DRY_RUN block sees it) and follow the existing `${VAR:-default}` idiom used throughout lines 90-116.

**The two log files that define "growth"** (`scripts/gsd-dispatch.sh` lines 110-113) — the idle watcher must poll **both**, stalling only when both are flat (RESEARCH Pitfall #4):
```bash
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
LOG_TS="$(date +%Y%m%d-%H%M%S)"
LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}.log"
DEBUG_LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-debug.log"
```
**Growth signal = byte size** (`wc -c`), never tail/line-count — the file itself warns about `\r` progress spinners at lines 413-415. Missing-file on first poll must be treated as "size 0", not "stalled" (Pitfall #5).

**DRY_RUN surfacing** — extend the existing block (`scripts/gsd-dispatch.sh` lines 270-284) with a `DRY_RUN: IDLE_TIMEOUT=` line so tests can assert it like every other knob (RESEARCH Decision 2):
```bash
echo "DRY_RUN: TARGET_DIR=$TARGET_DIR"
echo "DRY_RUN: LOG_DIR=$LOG_DIR"
...
echo "DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=$(printf '%s\n' "$DRY_PROMPT" | grep -c '{{' || true)"
```

**Exit-code banner** — the dispatch-failure block (`scripts/gsd-dispatch.sh` lines 345-349) gains a sibling for 125 (RESEARCH Decision 3), preserving the existing `124` name:
```bash
if [[ $DISPATCH_RC -ne 0 ]]; then
  [[ $DISPATCH_RC -eq 124 ]] \
    && echo "✗ TIMEOUT: opencode did not finish within 3600s (exit 124)" \
    || echo "✗ opencode exited with code $DISPATCH_RC"
fi
```
Add `[[ $DISPATCH_RC -eq 125 ]] && echo "✗ IDLE TIMEOUT: 日誌已停止增長,判定卡住並提前終止 (${DISPATCH_IDLE_TIMEOUT}s)"` as a **separate** guard (not folded into the `124` ternary, so the two stay distinguishable in output).

**Liveness section** — the log-size report at lines 357-367 should retain its `DEBUG_LOG_FILE` byte-size line (the "internal diagnostic evidence" this phase exists to provide); the idle-kill event should name the stall mechanism there.

### 2. `tests/test-gsd-dispatch.sh` — idle timeout tests (8.3)

**Analog:** itself — the stub-`opencode` harness and the `run_dry`/`assert_fail_with_hint` helpers.

**`run_dry` helper to reuse** (`tests/test-gsd-dispatch.sh` lines 25-29) — config-validation tests pass `DISPATCH_IDLE_TIMEOUT` as a trailing env pair:
```bash
run_dry() {
  local dir="$1" phase="${2:-1}"
  shift 2
  ( cd "$dir" && env -u RUNTIME_DIR -u TARGET_DIR "$@" DISPATCH_DRY_RUN=1 bash "$SCRIPT" "$phase" 2>&1 )
}
```
e.g. `OUT_IDLE="$(run_dry "$FIX_H3" 1 DISPATCH_IDLE_TIMEOUT=abc)"` then assert `^HINT:` (mirroring the `DISPATCH_LOG_LEVEL=nonsense` test at lines 298-306).

**Stub-`opencode` harness to extend for the idle-kill / no-false-kill tests** (`tests/test-gsd-dispatch.sh` lines 333-400) — this is the closest analog for the two new stubbed-run tests. Existing stub:
```bash
cat > "$STUB_BIN/opencode" <<EOF
#!/bin/bash
echo "STUB_STDOUT_MARKER dispatch-complete"
echo "STUB_STDERR_MARKER debug-stream" >&2
if [[ -n "\${STUB_ARGS_OUT:-}" ]]; then
  printf '%s\n' "\$@" > "\$STUB_ARGS_OUT"
fi
exit 0
EOF
```
Two new stub **variants** (RESEARCH Decision 4): (1) write one marker line then `sleep 60` (never exits) → run with `DISPATCH_IDLE_TIMEOUT=5`, assert exit **125** + idle banner + `-debug.log` exists; (2) write a marker every 1-2s for ~12s then `exit 0` → run with `DISPATCH_IDLE_TIMEOUT=5`, assert exit **0** (no false kill). Follow the existing `trap ... EXIT` cleanup at line 35 and add `pkill -P`/self-terminate cleanup for the stray hanging stub process (Pitfall #6 in the phase).

**`run_with_timeout` unit seam** (RESEARCH Decision 4 #3) — a tiny harness invoking `run_with_timeout 3 sleep 30` with `IDLE_SECS`/inert temp log → exit 125 in ≈3s; and `run_with_timeout 3 true` → returns 0 and kills both watchers cleanly (pipe-hold regression). This is a genuinely new test style (no prior unit test calls `run_with_timeout` in isolation) but reuses the same `pass`/`fail` helpers (lines 31-32) and tmp dir fixture pattern.

**Fail-accounting convention** — end the file exactly as now (lines 409-414): print `── 結果: N PASS / N FAIL ──`, `exit 1` if `FAIL_COUNT > 0`. Never break this tail.

### 3. `DEVELOPMENT-WORKFLOW.md` — docs delta (8.3)

**Analog:** itself — the timeout contract sections.

**"三層超時保護" table to extend to four rows** (`DEVELOPMENT-WORKFLOW.md` lines 391-395):
```markdown
| 操作 | 超時時限 | 原因 |
|------|--------|------|
| `opencode run` | 3600s (1小時) | 派工通常 5-30 分鐘，給予緩衝 |
| `curl` (檢查) | 5s | 網路檢查通常 <1s |
| `git diff` | 無明確超時 | git repo 無響應時降級訊息 |
```
Becomes four rows: `opencode run` hard 3600s, **soft idle 600s (default)**, `curl` 5s, `git diff` degraded — and the "錯誤 3: Timeout (exit 124)" section (lines 437-447) gains an exit-125 note and `DISPATCH_IDLE_TIMEOUT` mention. Keep the document's traditional-Chinese + code-block style.

## Shared Patterns

### Env-var-validated config idiom
**Source:** `scripts/gsd-dispatch.sh` lines 116-124 (`DISPATCH_LOG_LEVEL` case block), and the `${VAR:-default}` chain at lines 90-116.
**Apply to:** `DISPATCH_IDLE_TIMEOUT` — same `case ... *) echo "✗ ..." ; echo "HINT: ..." ; exit 1 ;; esac` shape, `0`-disables semantics, header-doc line, DRY_RUN surfacing. This is how every tunable knob in this script is declared; 8.3 must not introduce a hardcoded constant (Pitfall #8).

### Pipe-hold-discipline for background watchers
**Source:** `scripts/gsd-dispatch.sh` lines 64-84 — every background subshell fd is `>/dev/null 2>&1`, and the watcher is `kill -TERM`'d by PID (`|| true`) on completion.
**Apply to:** the new `_idle_watch` second watcher verbatim. It must not inherit the `| tee` pipe or the `2>>` debug stream; must be killed by PID in `run_with_timeout`'s cleanup. This is the highest-risk regression surface (Pitfall #1).

### Distinct exit-code contract (124/125/130/143)
**Source:** `scripts/gsd-dispatch.sh` lines 345-349 + `scripts/dispatch-with-retry.sh` lines 53-60 (`_is_non_retryable` treats 124 retryable, 130/143 non-retryable); RESEARCH Decision 3.
**Apply to:** the idle-kill must map to **125** (unclaimed, retryable-by-fallthrough) — never 143 (would read as user-interrupt to the retry wrapper) and never 124 (would lie "3600s exceeded"). `dispatch-with-retry.sh` needs **zero changes**. The marker file disambiguation (`.idle-fired`) is the mechanism.
```bash
if [[ "$rc" -eq 130 || "$rc" -eq 143 ]]; then
  return 0
fi
if [[ "$rc" -eq 124 ]]; then
  return 1
fi
```

### Byte-size liveness, never line-count
**Source:** `scripts/gsd-dispatch.sh` lines 413-415 (the `\r` overwrite warning) and lines 357-367 (log-size checks via `wc -c < file || echo 0`).
**Apply to:** `_idle_watch` polls `wc -c` byte sizes of BOTH `$LOG_FILE` and `$DEBUG_LOG_FILE`; stall only when both are flat for ≥ `DISPATCH_IDLE_TIMEOUT`. The `wc -c < file 2>/dev/null || echo 0` fallback idiom (lines 358, 362, 366) is the exact guard to reuse for missing-file tolerance.

### `set -euo pipefail` defensive guards in subshells
**Source:** `scripts/gsd-dispatch.sh` line 53 (`set -euo pipefail`) and the `2>/dev/null || true` guards throughout (e.g. `mkdir`/`wc`/`find`).
**Apply to:** every command inside `_idle_watch` that can return nonzero (Pitfall #7) — the same `|| true` style already used in `run_with_timeout` (lines 83-84).

## No Analog Found

None — 8.3 is scoped entirely to editing 3 existing files (`8-RESEARCH.md` Decision 5 hard-bounds it there). Every pattern is self-referential (extend each file's own conventions).
Two implementation notes are **novel** (no direct in-file precedent) and rely on RESEARCH.md standing in:
1. **The `.idle-fired` marker-file mechanism** — the codebase has no prior marker-file-disambiguation precedent; `8-RESEARCH.md` Decision 3 / Q5 provides the design and rationale. The planner should treat RESEARCH.md, not an existing code analog, as the authority here.
2. **A standalone `run_with_timeout` unit seam** — `tests/test-gsd-dispatch.sh` has never called `run_with_timeout` in isolation (all tests go through the full script); RESEARCH Decision 4 #3 defines this new test shape.

## Metadata

**Analog search scope:** `/Users/bryan/Documents/gsd-addon/scripts/gsd-dispatch.sh`, `/Users/bryan/Documents/gsd-addon/scripts/dispatch-with-retry.sh`, `/Users/bryan/Documents/gsd-addon/tests/test-gsd-dispatch.sh`, `/Users/bryan/Documents/gsd-addon/DEVELOPMENT-WORKFLOW.md`
**Files scanned:** 4 primary files (gsd-dispatch.sh 541 lines, dispatch-with-retry.sh 112, test-gsd-dispatch.sh 414, DEVELOPMENT-WORKFLOW.md ~683) + `08-CONTEXT.md`, `8-RESEARCH.md`, `8-SUMMARY.md`, prior `07-PATTERNS.md` (house style)
**Pattern extraction date:** 2026-08-21
**Out of scope (not pattern-mapped, already shipped):** 8.1 debug-log visibility, 8.2 `MODE=pattern-map` — both implemented/committed per `8-SUMMARY.md`; the previous version of this file covered them. This revision targets the remaining 8.3 only.
