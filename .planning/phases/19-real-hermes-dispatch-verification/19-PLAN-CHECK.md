---
status: issues_found
blockers: 0
warnings: 3
info: 6
iteration: 2
max_iterations: 3
---

# Phase 19 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward, adversarial)
**Date**: 2026-09-05
**Phase**: 19 — Real Hermes Dispatch Verification
**Plan(s) verified**: 19-01-PLAN.md (Wave 1: Error Path, revision 2), 19-02-PLAN.md (Wave 2: Real Dispatch + Finalize, revision 2)
**Status**: ISSUES FOUND — 0 blocker(s), 3 warning(s), 6 info

Ground truth verified against: `.planning/ROADMAP.md` (Phase 19 section), `.planning/PROJECT.md`, `.planning/phases/18-dispatch-script-split/18-CONTEXT.md` (D1-D6) + `18-VERIFICATION.md`, `scripts/gsd-dispatch-hermes.sh`, `scripts/gsd-dispatch-finalize.sh`, `tests/test-gsd-dispatch-hermes.sh`, `prompts/{plan,execute,verify}.md`, `hermes --version` (v0.21.0), `~/.hermes/config.yaml`, `~/.hermes/logs/agent.log`.

Iteration-1 findings (0B/4W/5I) verified against revision 2: W1 (empty-log assertion) FIXED (≤1-byte check matches L208 behavior), W2 (finalize ordering) FIXED in narrative ("立即 finalize failure manifest" before success contrast), W3 (fixture initial commit) FIXED (identity + init commit added), W4 (finalize target ambiguity) FIXED (FIX_SUCCESS/FIX_FAILURE separation), I3/I4/I5 (Telegram SC checkbox, housekeeping task, count consistency) RESOLVED. Remaining and new issues below.

## 1. Coverage Summary

| ROADMAP requirement | Covering task(s) | Covered? |
|------|------|------|
| 19.1 Real hermes dispatch (MODE=plan/execute/verify) | 19-02 Task 3 | ✅ |
| 19.1 manifest `runtime: hermes` + `runtime_session_id` | 19-02 Task 3 step 4 | ✅ |
| 19.1 exit codes forwarding | 19-01 Task 2 (error) + 19-02 Task 3 (real) | ✅ |
| 19.1 session ID capture (RESULT grep + agent.log fallback) | 19-02 Task 3 step 6 | ✅ (I6 caveat) |
| 19.2 empty-output failure (dispatch_rc=1 before manifest) | 19-01 Task 1 + Task 2 step 1 | ⚠️ Task 1 snippet buggy (W1); Task 2 Verify non-runnable (W2) |
| 19.2 Telegram alert on failure | 19-01 Task 2 step 2 + 19-02 SC7 human checkpoint | ⚠️ only via W2-broken Verify block |
| 19.2 finalize failure inference | 19-01 Task 2 step 2-3 | ⚠️ only via W2-broken Verify block; success wording wrong (W3) |
| 19.3 finalize reads hermes manifest | 19-02 Task 4 | ✅ |
| 19.3 event YAML (failed/completed) | 19-02 Task 4 (success via real, failed via FIX_FAILURE) | ✅ |
| 19.3 git before/after | 19-02 Task 4 step 3 | ✅ (I3 fallback wording) |
| 18-VERIFICATION open item (empty-output regression) | 19-01 Task 1 | ✅ |

## 2. Success Criteria Traceability

| ROADMAP Phase-19 success criterion | Delivering task(s) | Covered? |
|------|------|------|
| Real hermes dispatch 可完整執行 | 19-02 Task 3 (plan/execute/verify, exit 0) | ✅ |
| Manifest 記錄完整且準確 | 19-02 Task 3 (audit: runtime/sid/exit_code/status) | ✅ |
| finalize 正確推斷派工狀態 | 19-01 Task 2 (failed) + 19-02 Task 4 (success/failed) | ⚠️ success final_status name wrong (W3); failed path only via broken Verify (W2) |
| Exit codes 全程保留 | 19-01 Task 2 (error) + 19-02 Task 3 (real) | ✅ |

All four criteria have covering tasks — no zero-coverage blocker. Coverage is present but Wave 1's executable verification is defective (W1/W2/W3).

## 3. Dimension Results

| Dimension | Result | Notes |
|------|------|------|
| 1. Requirement Coverage | ✅ PASS | 19.1/19.2/19.3 all covered across two waves |
| 2. Task Completeness | ⚠️ W1, W2, W3 | Task 1 assertion #1 cannot pass as written; Task 2 Verify block non-runnable; success final_status value wrong |
| 3. Dependency Correctness | ✅ PASS | iteration-1 W2/W4 ordering hazards fixed; waves serial, acyclic |
| 4. Key Links / Wiring | ⚠️ W2 | Wave-1 19.2 evidence wiring broken at the only executable verification |
| 5. Scope Sanity | ✅ PASS | 2 tasks (Wave 1) + 3 tasks (Wave 2), under 5-task blocker |
| 6. Success-Criteria Traceability | ✅ PASS | all 4 mapped, no zero-coverage |
| 7. Locked Decision Compliance | ✅ PASS | pure bash, hermetic intent, additive manifest, exit-code contract, opencode-first, fixture-not-live-repo all held (W2 threatens hermeticity if snippet naively de-dry-run'd) |
| 8. Scope Reduction Detection | ✅ PASS | no hedging on in-scope work; VARIANT=minimal is cost control, not scope cut |
| 9. Verification Plan Quality | ⚠️ W1, W2 | Wave-1 automated/manual verify commands cannot execute (see issues) |
| 10. Fact-check load-bearing claims | ⚠️ W3, I1, I2, I6 | `final_status: completed` never emitted by finalize (L177-182); `dispatch_rc` manifest field + line cite wrong; `RUNTIME` env unused; real agent.log has no `platform=cli` lines today |

## 4. Issues

### Blockers
None.

### Warnings

- **W1** — 19-01 Task 1, assertion #1 snippet cannot observe the empty-output failure. `gsd-dispatch-hermes.sh` short-circuits at `--dry-run` (L168-182, exit 0) before `run_soldier_hermes`, so the empty-output block (L224-230) is unreachable; and `OUT=$(... || true)` makes the substitution exit 0, so `[[ $? -eq 1 ]]` is always false. Both halves of the assertion fail. *fix_hint*: run a real hermetic dispatch (`MODE=execute`, `HOME="$FAKE_HOME"`, `TARGET_DIR="$FIX"`, stub hermes already on PATH) and capture output + RC together, e.g. `OUT=$(... 2>&1); RC=$?` then `[[ $RC -eq 1 ]] && grep -q 'FAIL: hermes returned exit 0 but empty output' <<< "$OUT"`.
- **W2** — 19-01 Task 2 Verify block cannot produce any evidence, and naive "fixing" breaks hermeticity. (a) No stub hermes is created or exported on PATH in the snippet → `command -v hermes` (L21) fails, exit 127; (b) the fixture gets no `.planning/ROADMAP.md` and no git identity, so the ROADMAP guard (L161) fails; (c) every dispatch uses `--dry-run`, which exits before manifest write, telegram send, and any finalize-able state; (d) nothing writes `send.log` — the existing test stub `send` branch only echoes `STUB_SEND ok` (test L38-41). If the executor "fixes" by dropping `--dry-run`, TARGET_DIR resolves to the live gsd-addon repo and the real hermes binary is invoked → real-cost live-repo dispatch (hermeticity + cost violation, exactly what Wave 1 forbids). The 19.2 Telegram-alert and finalize-failure ROADMAP bullets therefore have no runnable route as written. *fix_hint*: fold the three error-path checks into automated assertions in `tests/test-gsd-dispatch-hermes.sh` (Task 1 scope) with a send-log capture stub (`send` branch writes `"$*"` to a log), OR write complete self-contained stub/fixture heredocs with explicit `PATH="$STUB_BIN:$PATH"` export and non-dry-run `MODE=execute`.
- **W3** — 19-01 Task 2 step 2 asserts finalize infers `final_status: completed` for the success contrast. `gsd-dispatch-finalize.sh` never emits "completed": exit 0 → `success` (L177-182, event `dispatch_end.final_status: success`; "completed" exists only as the manifest JSON `status` field, L150). A literal assertion fails. ROADMAP 19.3's "status: failed/completed" conflates the two. *fix_hint*: expect `final_status: success` in the event YAML (19-02 Task 4 already uses `success` correctly).

### Info

- **I1** — 19-01 Task 1 assertion #3 cites a manifest field `dispatch_rc` that does not exist (schema: dispatch_id/project/phase/mode/model/variant/runtime/timestamps/soldier_log/git_before/status/finalized/exit_code/runtime_session_id/git_after/summary_md) and line `gsd-dispatch-hermes.sh:246` (that line is the `OUT_FILE` find). The observable contract is `exit_code: 1` + `status: failed` + process exit 1 (empty-output `DISPATCH_RC=1`/`write_manifest_end` are L227-228). *fix_hint*: reword to assert the manifest `exit_code`/`status` and process RC; correct the line cite.
- **I2** — 19-01 Task 2 Verify passes `RUNTIME=hermes`, which `gsd-dispatch-hermes.sh` never reads (runtime-specific script; `RUNTIME` routing lives in the shim). Harmless, but signals snippet reuse from the opencode/shim context — prefer dropping it.
- **I3** — 19-02 Task 4 acceptance "dispatch 期間有真實 commit（git log 增長）" still conflicts with the documented risk-table fallback (soldier not committing → `git_before==git_after`, both valid SHAs, "標記為預期"). If the real hermes soldier doesn't commit (likely on a fixture), the strict checkbox fails while the fallback says accept. Verify snippet also carries literal `<git_before>`/`<git_after>` placeholders. *fix_hint*: base the criterion on both being valid SHAs (mechanism verified), treat log-growth as best-effort; substitute real SHAs in Verify.
- **I4** — 19-02 Task 3 fixture `cp prompts/{plan,execute,verify}.md "$FIX/prompts/"` is inert: `gsd-dispatch-hermes.sh` builds prompts from `PROMPTS_DIR="${PROJECT_DIR}/prompts"` (L56/L68), relative to the script's own repo, not `TARGET_DIR`. Harmless; keep or drop.
- **I5** — 19-02 Task 3 requires MODE=execute/verify exit 0 against a fixture that (for execute/verify) may have no pre-existing PLAN/VERIFICATION artifacts; a real hermes soldier may legitimately return non-zero if it judges there is nothing to execute/verify. The risk table only covers rate limits. *fix_hint*: note contingency — record `$?` and manifest `exit_code` match regardless of sign, treating 0 as the success scenario; if execute/verify come back non-zero, produce the missing artifact via the earlier mode (plan) before re-running.
- **I6** — 19-02 Task 3 step 6 assumes real `hermes chat` appends `platform=cli` turns to `~/.hermes/logs/agent.log` for the fallback path. Current real agent.log (14189 lines) contains zero `platform=cli` entries (only `platform=desktop`/`platform=cron`); sessions use `YYYYMMDD_HHMMSS_xxxxxx` format. The fallback may therefore yield nothing → `ses_unknown-*`. Acceptance is OR (RESULT grep or fallback), so this is survivable, but the executor should treat "fallback path verified only if a platform=cli line actually appears" as the honest assertion.

## 5. Recommendation

No blockers. Both waves cover every ROADMAP requirement and all four success criteria, respect every locked decision, and the iteration-1 ordering/fixture warnings are genuinely fixed. The remaining work is concentrated in Wave 1's executable verification: (W1) the new empty-output assertion is mechanically dead (`--dry-run` + `|| true`), (W2) the Task 2 Verify block cannot run and would, if naively corrected, dispatch against the live repo with the real hermes binary, and (W3) the success finalize status name is wrong. These are cheap, localized fixes in the plan text; the structure and coverage are sound. Fix W1/W2/W3 (and optionally fold Task 2's checks into the automated suite), then the plan is ready to execute.

## Issues
- dimension: verification-plan-quality
  severity: WARNING
  finding: 19-01 Task 1 assertion #1 runs `--dry-run` (hermes.sh short-circuits at L168-182 before the soldier) and wraps the substitution in `|| true` (so `$?` is always 0) — the empty-output failure path is unreachable and exit 1 never observed; assertion cannot pass as written
  affected_field: 19-01-PLAN.md Task 1 (action step 2, assertion 1)
  suggested_fix: run a real hermetic dispatch (MODE=execute, HOME/TARGET_DIR set, stub hermes on PATH) capturing output+RC together: `OUT=$(... 2>&1); RC=$?; [[ $RC -eq 1 ]] && grep -q 'FAIL: hermes returned exit 0 but empty output'`
- dimension: task-completeness
  severity: WARNING
  finding: 19-01 Task 2 Verify block is non-runnable and un-hermetic: no stub hermes created/exported (exit 127 at `command -v hermes`), fixture ROADMAP/git never created (L161 fails), all dispatches use `--dry-run` (no manifest/telegram/finalize state), and nothing writes send.log (existing stub send branch only echoes); dropping `--dry-run` would resolve TARGET_DIR to the live repo and invoke the real hermes binary
  affected_field: 19-01-PLAN.md Task 2 (Verify block)
  suggested_fix: fold the three error-path checks into automated assertions in tests/test-gsd-dispatch-hermes.sh with a send-log capture stub, or write complete stub/fixture heredocs with explicit PATH export and non-dry-run MODE=execute
- dimension: fact-check
  severity: WARNING
  finding: 19-01 Task 2 step 2 expects finalize to infer `final_status: completed`; gsd-dispatch-finalize.sh never emits "completed" — exit 0 maps to `success` (L177-182); a literal assertion fails
  affected_field: 19-01-PLAN.md Task 2 (action step 2)
  suggested_fix: expect `final_status: success` in the event YAML (matches 19-02 Task 4); "completed" only exists as the manifest status field
- dimension: fact-check
  severity: INFO
  finding: assertion #3 references a non-existent manifest field `dispatch_rc` and cites gsd-dispatch-hermes.sh:246 (actually the OUT_FILE find); empty-output DISPATCH_RC=1/write_manifest_end are L227-228
  affected_field: 19-01-PLAN.md Task 1 (action step 2, assertion 3)
  suggested_fix: assert manifest exit_code:1 + status:failed + process exit 1; correct the line cite
- dimension: fact-check
  severity: INFO
  finding: Task 2 Verify passes `RUNTIME=hermes`, which gsd-dispatch-hermes.sh never reads (runtime-specific script); harmless but signals snippet reuse
  affected_field: 19-01-PLAN.md Task 2 (Verify block)
  suggested_fix: drop the unused RUNTIME env var
- dimension: task-completeness
  severity: INFO
  finding: 19-02 Task 4 acceptance "dispatch 期間有真實 commit (git log 增長)" conflicts with the documented risk-table fallback (git_before==git_after valid SHA is acceptable when soldier doesn't commit); Verify snippet has literal <git_before>/<git_after> placeholders
  affected_field: 19-02-PLAN.md Task 4 (step 3 / acceptance vs risks)
  suggested_fix: base the criterion on both being valid SHAs, treat log-growth as best-effort; substitute real SHAs in Verify
- dimension: task-completeness
  severity: INFO
  finding: 19-02 Task 3 fixture copies prompts/ into $FIX/prompts but gsd-dispatch-hermes.sh reads prompts from its own repo (PROMPTS_DIR at L56/L68), so the copy is inert
  affected_field: 19-02-PLAN.md Task 3 (step 1)
  suggested_fix: keep or drop; note prompts come from the script's repo
- dimension: verification-plan-quality
  severity: INFO
  finding: 19-02 Task 3 requires MODE=execute/verify exit 0 on a fixture that may lack PLAN/VERIFICATION artifacts; a real soldier may legitimately return non-zero (risk table covers only rate limits)
  affected_field: 19-02-PLAN.md Task 3 (step 2-3 / acceptance)
  suggested_fix: record $? and manifest exit_code match regardless of sign; produce missing artifacts via earlier mode before re-running
- dimension: fact-check
  severity: INFO
  finding: Task 3 step 6 assumes real hermes chat logs platform=cli for the agent.log fallback; current real ~/.hermes/logs/agent.log has zero platform=cli entries (only desktop/cron), so the fallback may yield nothing → ses_unknown-*; OR-acceptance makes this survivable
  affected_field: 19-02-PLAN.md Task 3 (step 6)
  suggested_fix: assert the fallback path only when a platform=cli line actually appears; treat ses_unknown-* via RESULT-grep-only as a documented outcome