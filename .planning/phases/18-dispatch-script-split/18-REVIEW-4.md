---
status: clean
files_reviewed: 15
critical: 0
high: 0
medium: 1
low: 5
total: 6
iteration: 4
max_iterations: 3
---

# Phase 18 Code Review Report
**Date / Reviewer / Commit range reviewed**

2026-09-04 / gsd-code-reviewer / `4c9a5c8..96c842c` (14 commits: baseline artifacts → iteration-4 fix). Iteration 4 re-reviews the delta since iteration 3 (`7ee8bd3..96c842c`, i.e. the single fix commit `96c842c` — "hermes.sh: set DISPATCH_RC=1 before manifest write on empty-output failure").

## Summary

0 CRITICAL, 0 HIGH, 1 MEDIUM, 5 LOW.

Iteration 3's 1 HIGH was re-verified against current file content **and empirically** (stub hermes in a temp HOME, empty-output path):

- ✅ **FIXED — HIGH (phantom `completed`/0 manifest on empty-output failure)**: `96c842c` adds `DISPATCH_RC=1` before `write_manifest_end` in the `-z "$RESULT"` branch. Empirically: stub hermes exiting 0 with no output now prints `✗ FAIL: hermes returned exit 0 but empty output`, the script exits 1, and the manifest records `exit_code: 1` / `status: "failed"` / `runtime_session_id: ses_unknown-<ts>`. `gsd-dispatch-finalize --status auto` (finalize.sh:177-180) now correctly infers `failed` from the non-zero code — the process gate and the audit record agree. The iteration-3 residual is fully closed.

All suites re-run green: test-gsd-dispatch.sh 58/58, test-gsd-dispatch-hermes.sh 13/13, test-gsd-dispatch-finalize.sh 12/12, test-hermes-workflow.sh 11/11, + test-dispatch-config-block (9), test-model-default (6), test-dispatch-opencode-config (6), test-cross-project-e2e (10), test-gsd-dispatch-chain (11), test-gsd-dispatch-debug (11). Shim routing verified both directions (exit 0). `bash -n` clean on all three scripts. `scripts/gsd-dispatch-opencode.sh` remains byte-identical to the reviewed `e0985d6` baseline (0 hermes/agent.log references). `test-hermes-dispatch.sh` is marked DEPRECATED; `hermes.cjs` is archived with the PROJECT_DIR depth fix in place; install.sh installs `gsd-dispatch-opencode` with an existence check and documents the legacy `gsd-dispatch-hermes` MODE=execute wrapper.

## Issues

### CRITICAL

(none)

### HIGH

(none)

### MEDIUM

- **`tests/test-gsd-dispatch-hermes.sh`** — no regression test protects the exact empty-output failure path that just required two consecutive fix rounds (iteration-2 HIGH → iteration-3 HIGH). The stub hermes (lines 30-47) always echoes `PONG`, so `CHAT_EXIT=0` always yields a non-empty `RESULT`; the `-z "$RESULT"` branch at hermes.sh:224-230 is never exercised, and the suite's exit-code test (lines 229-237) only covers non-zero exits. A future refactor could silently re-introduce the phantom-`completed` bug without any test failing. fix_hint: add a stub mode (e.g. `CHAT_EMPTY=1` → emit nothing, exit 0) and an assertion that `run_dispatch` returns 1 **and** the latest manifest records `"exit_code": 1` / `"status": "failed"`.

### LOW

- **`scripts/gsd-dispatch-hermes.sh:215-216`** — session-ID attribution race: `tail -1` picks the *last* `platform=cli` turn in agent.log; concurrent hermes dispatches can attribute another dispatch's session. Acknowledged fallback design; primary RESULT grep usually wins. (unchanged from iteration 3)
- **`scripts/gsd-dispatch-hermes.sh:26-31,35`** — `read_hermes_config_model()` embeds `$HERMES_CONFIG` directly into a python3 `-c` string; a `$HOME` path containing a quote/backslash breaks the Python source (silently swallowed by `2>/dev/null || true` → default model). Also invoked twice when non-empty (line 35). Prefer passing the path via env, as `build_prompt` already does. (unchanged from iteration 3)
- **`scripts/gsd-dispatch.sh:12-16`** — shim silently routes any non-`hermes` value (typos like `Hermes`/`hermes `) to opencode — fail-open, opposite of the fail-closed MODE gate. Deliberate, documented INFO-3 fallback; accepted per locked decision. (unchanged from iteration 3)
- **`scripts/gsd-dispatch-hermes.sh:223,231`** — `✓ log 檔大小` prints `${#RESULT}` (pre-ANSI-clean length), not the actual `$LOG_FILE` byte count; after `sed` strips ANSI codes the file can be smaller — or empty while `$RESULT` is non-empty (e.g. all-ANSI output) — so the printed value can mislead an operator diagnosing an empty log. Additionally the empty-output failure branch exits before the telegram-alert block, so that specific failure produces no alert. (unchanged from iteration 3)
- **`18-01-SUMMARY.md` verify-claim drift** — D1 states `line count = 250 (≤250)` but `wc -l scripts/gsd-dispatch-hermes.sh` = 257; the "Verify the Phase Goal" step 4 command `grep -c 'idle\|heartbeat\|node'` returns 2 (comment mentions on lines 4/116), not 0. Both claims are near-but-not-literal; the intent (no idle-watcher mechanism, compact script) holds. (carried from iteration 3; line count grew by 1 due to the fix commit)

## Verification of plan claims

- `grep -c hermes scripts/gsd-dispatch-opencode.sh` → 0 ✓ (independence claim holds)
- All 4 core suites + 6 auxiliary suites re-run green ✓
- Shim routing `RUNTIME=hermes`/`opencode` → correct target, exit 0 ✓
- `bash -n` on all three scripts ✓
- Iteration-3 HIGH empirically re-verified fixed: empty-output stub → script exit 1 AND manifest `exit_code: 1` / `status: failed` ✓ (was the iteration-3 residual)
- `gsd-dispatch-finalize --status auto` reads `exit_code == 0` → `success` (finalize.sh:177-180); non-zero now yields `failed` ✓

## Locked-decision compliance

D1 (shim) ✓, D2 (archive) ✓, D3 (accepted duplication) ✓, D4 (install) ✓, D5 (docs) ✓, D6 (defer real hermes dispatch to Phase 19) ✓. Exit-code contract 0/non-zero preserved; manifest schema additive-only (`runtime`, `runtime_session_id`, `summary_md`). No CONTEXT.md or PROJECT.md locked decision is violated. The fix commit is confined to the empty-output failure branch and changes no other behavior.

## Recommendation

**Merge-ready — no CRITICAL/HIGH issues.** The one HIGH from iteration 3 is fixed and empirically verified; every test suite is green; opencode side is untouched; locked decisions all hold.

Recommended (non-blocking) follow-ups, in order:
1. **MEDIUM**: add the empty-output regression test (`CHAT_EMPTY=1` stub mode) to `test-gsd-dispatch-hermes.sh` — this code area regressed twice and currently has no automated guard.
2. Optional LOWs: pass the config path to `read_hermes_config_model` via env and call it once; report the real `$LOG_FILE` byte count (or rename the label "result size"); correct the SUMMARY line-count/grep claims.
3. Real hermes dispatch verification stays deferred to Phase 19 as locked (D6).