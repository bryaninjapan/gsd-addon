---
status: issues_found
files_reviewed: 15
critical: 0
high: 1
medium: 0
low: 5
total: 6
iteration: 3
max_iterations: 3
---

# Phase 18 Code Review Report
**Date / Reviewer / Commit range reviewed**

2026-09-04 / gsd-code-reviewer / `4c9a5c8..7ee8bd3` (12 commits: baseline artifacts → iteration-2 fix). Iteration 3 re-reviews the delta since iteration 2 (`63c94c6..7ee8bd3`, i.e. the single fix commit `7ee8bd3` — "hermes.sh: fix liveness check, --dry-run first-position guard, telegram alert logging").

## Summary

0 CRITICAL, 1 HIGH, 0 MEDIUM, 5 LOW.

Iteration 2's 1 HIGH + 2 MEDIUM were re-verified against current file content **and empirically** (stub hermes in a temp HOME):

- ✅ **FIXED — HIGH (0-byte liveness check dead code)**: `7ee8bd3` replaces the file-size check with `LOG_SIZE="${#RESULT}"` + `[[ $DISPATCH_RC -eq 0 && -z "$RESULT" ]]`. Empirically: stub hermes exiting 0 with no output now prints `✗ FAIL: hermes returned exit 0 but empty output` and the script exits 1. Process-level gate restored.
- ✅ **FIXED — MEDIUM (`--dry-run` first-position rejection)**: guard now exempts `--dry-run`. Empirically: `MODE=plan bash scripts/gsd-dispatch-hermes.sh --dry-run 18` → exit 0 with full DRY_RUN block; other first-position flags still rejected (exit 1).
- ✅ **FIXED — MEDIUM (telegram alert silent failure)**: `hermes send` failure now appends `⚠️ hermes telegram alert failed` to `$LOG_FILE`. Empirically confirmed with a stub `send` exiting 1.
- ❌ **NEW — HIGH (failure path writes phantom `completed`/0 manifest)**: the empty-output branch calls `write_manifest_end` while `DISPATCH_RC` is still 0, so the manifest records `exit_code: 0` / `status: "completed"` before the script exits 1. `gsd-dispatch-finalize --status auto` infers `success` from `exit_code == 0` (finalize.sh:177-180), so the audit trail records a phantom success for a dispatch that failed. Reproduced empirically. The iteration-2 fix closes the process gate but not the audit record.

`scripts/gsd-dispatch-opencode.sh` remains byte-identical to the previously-reviewed `e0985d6` baseline (`diff e0985d6:scripts/gsd-dispatch.sh scripts/gsd-dispatch-opencode.sh` → empty; 0 hermes/agent.log references). All suites re-run green: test-gsd-dispatch.sh 58/58, test-gsd-dispatch-hermes.sh 13/13, test-gsd-dispatch-finalize.sh 12/12, test-hermes-workflow.sh 11/11, + test-dispatch-config-block (9), test-model-default (6), test-dispatch-opencode-config (6). Shim routing verified, `bash -n` clean on all three scripts.

## Issues

### CRITICAL

(none)

### HIGH

- **`scripts/gsd-dispatch-hermes.sh:224-228`** — the new empty-output guard correctly exits 1 but leaves a contradictory audit record: `write_manifest_end` runs with `DISPATCH_RC=0`, so the manifest is stamped `exit_code: 0` / `status: "completed"` / `runtime_session_id: ses_unknown-<ts>` for a dispatch that the script then reports as failed. `gsd-dispatch-finalize --status auto` (finalize.sh:177-180) infers `success` from `exit_code == 0`, so finalize/audit records a false success for the exact failure this check was built to catch — the phantom "completed" outcome from iteration-2's HIGH survives in the manifest even though the process gate is now correct. Reproduced: empty-output stub → `exit=1` but manifest `status: completed, exit_code: 0`. fix_hint: on that branch set `DISPATCH_RC=1` before calling `write_manifest_end` (or pass an explicit failure code), so the manifest records `failed`/1 and the audit trail agrees with the exit code.

### MEDIUM

(none)

### LOW

- **`scripts/gsd-dispatch-hermes.sh:215-216`** — session-ID attribution race: `tail -1` picks the *last* `platform=cli` turn in agent.log; concurrent hermes dispatches can attribute another dispatch's session. Acknowledged fallback design; primary RESULT grep usually wins. (unchanged from iteration 2)
- **`scripts/gsd-dispatch-hermes.sh:26-31,35`** — `read_hermes_config_model()` embeds `$HERMES_CONFIG` directly into a python3 `-c` string; a `$HOME` path containing a quote/backslash breaks the Python source (silently swallowed by `2>/dev/null || true` → default model). Also invoked twice when non-empty (line 35). Prefer passing the path via env, as `build_prompt` already does. (unchanged from iteration 2)
- **`scripts/gsd-dispatch.sh:12-16`** — shim silently routes any non-`hermes` value (typos like `Hermes`/`hermes `) to opencode — fail-open, opposite of the fail-closed MODE gate. Deliberate, documented INFO-3 fallback; accepted per locked decision. (unchanged from iteration 2)
- **`scripts/gsd-dispatch-hermes.sh:223,230`** — `✓ log 檔大小` now prints `${#RESULT}` (pre-ANSI-clean length), not the actual `$LOG_FILE` byte count; after `sed` strips ANSI codes the file can be smaller — or empty while `$RESULT` is non-empty (e.g. all-ANSI output) — so the printed value can mislead an operator diagnosing an empty log. New in `7ee8bd3`.
- **SUMMARY verify-claim accuracy** — `18-01-SUMMARY.md` D1 states `line count = 250 (≤250)` but `wc -l scripts/gsd-dispatch-hermes.sh` = 256; the "Verify the Phase Goal" step 4 command `grep -c 'idle\|heartbeat\|node'` would return 2 (comment mentions on lines 4/116), not 0. Both claims are near-but-not-literal; the intent (no idle-watcher mechanism, compact script) holds.

## Verification of plan claims

- `grep -c hermes scripts/gsd-dispatch-opencode.sh` → 0 ✓ (independence claim holds)
- All 4 core suites + 3 auxiliary suites re-run green ✓
- Shim routing `RUNTIME=hermes`/`opencode` → correct target, exit 0 ✓
- `bash -n` on all three scripts ✓
- Iteration-2 HIGH + both MEDIUMs empirically re-verified fixed ✓; residual manifest inconsistency empirically confirmed (the new HIGH) ✓

## Locked-decision compliance

D1 (shim) ✓, D2 (archive) ✓, D3 (accepted duplication) ✓, D4 (install) ✓, D5 (docs) ✓, D6 (defer real hermes dispatch to Phase 19) ✓. No CONTEXT.md or PROJECT.md locked decision is violated. The fix commit stays additive-only on the manifest schema (`runtime`, `runtime_session_id`, `summary_md`).

## Recommendation

Do **not** merge as-is — one HIGH remains, but it is a one-line, low-risk change confined to the empty-output failure branch:

1. **HIGH**: set `DISPATCH_RC=1` (or an explicit failure code) before `write_manifest_end` in the `-z "$RESULT"` branch so the manifest records `failed`/1 instead of `completed`/0. This makes the process gate and the audit record agree.
2. Optional LOWs (non-blocking): make `read_hermes_config_model` pass the path via env / call once; fix the `log 檔大小` label to report the real file size (or rename it "result size"); correct the SUMMARY line-count/grep claims.
3. Re-run `test-gsd-dispatch-hermes.sh` (13/13) plus the other three core suites after the fix; real hermes dispatch verification stays deferred to Phase 19 as locked.

No opencode/finalize/install-side changes are required — opencode is the untouched reviewed baseline, finalize consumes hermes manifests correctly otherwise, and install.sh adds the new command cleanly with an existence check.