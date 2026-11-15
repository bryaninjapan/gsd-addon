---
status: issues_found
files_reviewed: 15
critical: 0
high: 1
medium: 2
low: 4
total: 7
iteration: 2
max_iterations: 3
---

# Phase 18 Code Review Report
**Date / Reviewer / Commit range reviewed**

2026-09-04 / gsd-code-reviewer / `4c9a5c8..HEAD` (10 commits: baseline artifacts → `63c94c6` iteration-1 fix). Iteration 1 reviewed `4c9a5c8..a0135a9`; the fix commit `63c94c6` (hermes.sh: SUMMARY setup, agent.log-fallback guard, timeout-field comment) is the delta re-reviewed here.

## Summary

0 CRITICAL, 1 HIGH, 2 MEDIUM, 4 LOW.

Iteration 1's 2 HIGH + 3 MEDIUM were re-verified against current file content **and empirically** (stub-hermes fixture in a temp HOME):

- ✅ **FIXED — HIGH (agent.log fallback `set -e` abort)**: `63c94c6` guards the fallback with `|| SESSION_ID=""`. Reproduced the iteration-1 failure (stub hermes, no session in RESULT, no agent.log): script now exits 0, writes `completed` manifest, `runtime_session_id=ses_unknown-<ts>` sentinel applied. No post-dispatch abort.
- ✅ **FIXED — MEDIUM (summary_md always empty)**: `63c94c6` adds `SUMMARY="$(find ... -name '*-SUMMARY.md' ...)"` (line 246) before `write_manifest_end` — byte-for-byte the same expression as `gsd-dispatch-opencode.sh:840`. Manifest now carries `summary_md`. (On the LOG_SIZE==0 failure path at line 225 the end-write still runs pre-SUMMARY, but that path exits 1 anyway — matches opencode's failure-path behavior.)
- ❌ **UNFIXED — HIGH (0-byte liveness check unreachable)**: still present, reproduced below.
- ❌ **UNFIXED — MEDIUM (`--dry-run` first-position rejection)**: still present, reproduced below.
- ❌ **UNFIXED — MEDIUM (telegram alert silent failure / unverified)**: unchanged; verification stays deferred to Phase 19 per D6.

`scripts/gsd-dispatch-opencode.sh` remains byte-identical to the previously-reviewed `e0985d6` baseline (`git diff e0985d6:scripts/gsd-dispatch.sh scripts/gsd-dispatch-opencode.sh` → empty). All suites re-run green: test-gsd-dispatch.sh 58/58, test-gsd-dispatch-hermes.sh 13/13, test-gsd-dispatch-finalize.sh 12/12, test-hermes-workflow.sh 11/11, + test-dispatch-config-block (9), test-model-default (6), test-dispatch-opencode-config (6). Shim routing (`RUNTIME=hermes`/`opencode`) verified, `bash -n` clean on all three scripts.

## Issues

### CRITICAL

(none)

### HIGH

- **`scripts/gsd-dispatch-hermes.sh:207,221-227`** — 0-byte log check can never fire for empty hermes output, so an empty-result dispatch is silently marked `completed`. `run_soldier_hermes` writes the log via `printf '%s\n' "$RESULT" | sed ... > "$LOG_FILE"`; for empty `$RESULT` this still writes one newline → `LOG_SIZE=1`, so the `-eq 0` guard (the designed liveness check for "soldier produced nothing") is dead code. Reproduced with a stub hermes that exits 0 with no stdout: `LOG bytes: 1`, manifest `status: completed`, exit 0. Combined with exit-code forwarding (0→0), a `hermes chat --quiet` that exits 0 but emits nothing is treated as a successful dispatch and flows through finalize/verify as success. fix_hint: capture size before the forced newline (`LOG_SIZE="${#RESULT}"`), or treat `[[ $DISPATCH_RC -eq 0 && -z "$RESULT" ]]` as a failure. (This is iteration 1's HIGH #2; the `63c94c6` fix commit addressed the other HIGH + one MEDIUM but not this.)

### MEDIUM

- **`scripts/gsd-dispatch-hermes.sh:17` vs `:11`** — `--dry-run` first-position flag rejected: the arg-scan loop (line 11) accepts and strips `--dry-run` in any position, but the guard at line 17 rejects any `--*` in `$1`. `MODE=plan bash scripts/gsd-dispatch-hermes.sh --dry-run 18` → exit 1 "✗ FAIL: 不接受旗標作為第一個參數: --dry-run"; `18 --dry-run` → works (verified both). Contradicts the documented claim that hermes.sh supports the `--dry-run` CLI flag (PLAN/SUMMARY deviation #1). Silent in CI because tests use the `DISPATCH_DRY_RUN=1` env path. fix_hint: exempt `--dry-run` before the guard (or check it after the loop), or drop the CLI flag and document env-only.
- **`scripts/gsd-dispatch-hermes.sh:248-252`** — telegram alert (`hermes send --to telegram`) failures are swallowed by `|| true` with no log, and the subcommand is only stubbed in tests — never run against the real binary (real dispatch deferred to Phase 19 per D6). Ops depends on this alert for failure visibility; a silently broken alert path is indistinguishable from success. fix_hint: append a one-line warning to `$LOG_FILE` on failure (`|| echo "⚠️ telegram alert failed" >> "$LOG_FILE"`), and confirm `hermes send` exists in Phase 19.

### LOW

- **`scripts/gsd-dispatch-hermes.sh:214-215`** — session-ID attribution race: `tail -1` picks the *last* `platform=cli` turn in agent.log; concurrent hermes dispatches can attribute another dispatch's session. Acknowledged fallback design; primary RESULT grep usually wins. (LOW, documented.)
- **`scripts/gsd-dispatch-hermes.sh:25-35`** — `read_hermes_config_model()` embeds `$HERMES_CONFIG` directly into a python3 `-c` string; a `$HOME` path containing a quote/backslash breaks the Python source (silently swallowed by `2>/dev/null || true` → default model). Also invoked twice when non-empty (line 34). Prefer passing the path via env, as `build_prompt` already does. (LOW, robustness.)
- **`scripts/gsd-dispatch.sh:12-16`** — shim silently routes any non-`hermes` value (typos like `Hermes`/`hermes `) to opencode. Deliberate, documented INFO-3 fallback, but a `RUNTIME=hermes ` typo would launch an opencode dispatch — opposite of the fail-closed MODE gate elsewhere. Acceptable per locked decision; flagged for awareness. (LOW.)
- **`scripts/dispatch/archive/hermes.cjs`** — archived adapter (with `PROJECT_DIR` depth fix `4b91297`, `../../..`). Now only exercised by `test-hermes-workflow.sh` (11/11 PASS). The `dispatch` subcommand and its heartbeat/idle-watcher interplay are dead code kept for reference; `--run-budget` semantics in the archived path were never real-verified either. (LOW, informational.)

## Verification of plan claims

- `grep -c hermes scripts/gsd-dispatch-opencode.sh` → 0 ✓ (independence claim holds)
- All 4 core suites + 3 auxiliary suites re-run green ✓
- Shim routing `RUNTIME=hermes`/`opencode` → correct target, exit 0 ✓
- `bash -n` on all three scripts ✓
- Iteration-1 HIGH #1 + MEDIUM #2 empirically confirmed fixed ✓; HIGH #2 + MEDIUM #1 empirically confirmed still present ✓

## Locked-decision compliance

D1 (shim) ✓, D2 (archive) ✓, D3 (accepted duplication) ✓, D4 (install) ✓, D5 (docs) ✓, D6 (defer real hermes dispatch to Phase 19) ✓. No CONTEXT.md or PROJECT.md locked decision is violated. The fix commit stays additive-only on the manifest schema (`runtime`, `runtime_session_id`, `summary_md` already existed in the iteration-1 contract).

## Recommendation

Do **not** merge as-is — one HIGH remains, but it is a small, low-risk one-liner in `gsd-dispatch-hermes.sh`:

1. **HIGH**: fix the liveness check so an empty-result success is actually detected (`LOG_SIZE="${#RESULT}"` before the newline write, or the `-z "$RESULT"` guard). This is the only blocker.
2. Then the two MEDIUMs: `--dry-run` position handling (or drop the CLI flag), and log a warning when `hermes send` fails.
3. Re-run `test-gsd-dispatch-hermes.sh` (13/13) plus the other three core suites before shipping; real hermes dispatch verification stays deferred to Phase 19 as locked.

No opencode/finalize/install-side changes are required — opencode is the untouched reviewed baseline, finalize consumes hermes manifests correctly, and install.sh adds the new command cleanly with an existence check.