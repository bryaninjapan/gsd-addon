---
status: issues_found
blockers: 0
warnings: 4
info: 5
iteration: 1
max_iterations: 3
---

# Phase 19 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward, adversarial)
**Date**: 2026-09-05
**Phase**: 19 — Real Hermes Dispatch Verification
**Plan(s) verified**: 19-01-PLAN.md (Wave 1: Error Path), 19-02-PLAN.md (Wave 2: Real Dispatch + Finalize)
**Status**: ISSUES FOUND — 0 blocker(s), 4 warning(s), 5 info

Ground truth verified against: `.planning/ROADMAP.md` (Phase 19 section), `.planning/PROJECT.md`, `.planning/phases/18-dispatch-script-split/18-CONTEXT.md` + `18-VERIFICATION.md`, `scripts/gsd-dispatch-hermes.sh`, `scripts/gsd-dispatch-finalize.sh`, `tests/test-gsd-dispatch-hermes.sh`, `tests/test-gsd-dispatch-finalize.sh`, `prompts/{plan,execute,verify}.md`, `~/.hermes/config.yaml`, `hermes --version`.

## 1. Coverage Summary

| ROADMAP requirement | Covering task(s) | Covered? |
|------|------|------|
| 19.1 Real hermes dispatch (MODE=plan/execute/verify) | 19-02 Task 3 | ✅ |
| 19.1 manifest `runtime: hermes` + `runtime_session_id` | 19-02 Task 3 | ✅ |
| 19.1 exit codes forwarding | 19-02 Task 3; 19-01 Task 2 (error path) | ✅ |
| 19.1 session ID capture (RESULT grep + agent.log fallback) | 19-02 Task 3 step 6 | ✅ |
| 19.2 empty-output failure (dispatch_rc=1 before manifest) | 19-01 Task 1 + Task 2 | ✅ |
| 19.2 Telegram alert on failure | 19-01 Task 2 step 2 | ✅ |
| 19.2 finalize failure inference | 19-01 Task 2 step 3 | ✅ |
| 19.3 finalize reads hermes manifest | 19-02 Task 4 | ✅ |
| 19.3 event YAML (failed/completed) | 19-02 Task 4 (failed via stub in step 2; completed via real) | ✅ |
| 19.3 git before/after | 19-02 Task 4 step 3 | ⚠️ (see W3 — missing fixture initial commit) |
| 18-VERIFICATION open item (empty-output regression) | 19-01 Task 1 | ✅ |

## 2. Success Criteria Traceability

| ROADMAP Phase-19 success criterion | Delivering task(s) | Covered? |
|------|------|------|
| Real hermes dispatch 可完整執行 | 19-02 Task 3 (plan/execute/verify, exit 0) | ✅ |
| Manifest 記錄完整且準確 | 19-02 Task 3 (audit: runtime/sid/exit_code/status) | ✅ |
| finalize 正確推斷派工狀態 | 19-01 Task 2 (failed) + 19-02 Task 4 (success/failed) | ✅ |
| Exit codes 全程保留 | 19-01 Task 2 (error) + 19-02 Task 3 (real) | ✅ |

All four criteria have concrete covering tasks. No zero-coverage blocker.

## 3. Dimension Results

| Dimension | Result | Notes |
|------|------|------|
| 1. Requirement Coverage | ✅ PASS | 19.1/19.2/19.3 all covered across two waves |
| 2. Task Completeness | ⚠️ W1, I2 | Task 1 assertion #4 mis-describes real behavior; run_dispatch swallows stdout |
| 3. Dependency Correctness | ⚠️ W2, W4 | finalize auto-selects latest unfinalized manifest — ordering hazards |
| 4. Key Links / Wiring | ✅ PASS | artifacts wired to SCs; VERIFICATION.md feeds phase evidence |
| 5. Scope Sanity | ✅ PASS | 2 tasks per wave (4 total), well under 5-task blocker |
| 6. Success-Criteria Traceability | ✅ PASS | table above, all 4 mapped |
| 7. Locked Decision Compliance | ✅ PASS | hermetic, pure bash, exit-code contract, additive manifest, opencode-first all held |
| 8. Scope Reduction Detection | ✅ PASS | no hedging language ("v1"/"for now"/"stub not wired") on in-scope work; deferrals are cross-wave by design |
| 9. Verification Plan Quality | ✅ PASS | automated bash test + grep/python3 asserts; PyYAML 6.0.3 present so `grep 'final_status: failed'` works (no JSON fallback) |
| 10. Fact-check load-bearing claims | ⚠️ W1 | stub heredoc L30-47 ✓, 13 existing assertions ✓, script FAIL/telegram messages ✓, finalize flags/schema ✓, prompts exist ✓, hermes v0.21.0 ✓, git identity present ✓ — only W1 mismatches |

## 4. Issues

### Blockers
None.

### Warnings

- **W1** — 19-01 Task 1 assertion #4 (empty soldier_log) contradicts real `gsd-dispatch-hermes.sh`. On empty output, `run_soldier_hermes` does `printf '%s\n' "$RESULT" | sed ... > "$LOG_FILE"` (L208) which writes a single trailing newline (1 byte), so `test -s` on the log is TRUE, not 0. As written the 4th new assertion cannot pass and "≥17/17" acceptance is unmet. *fix_hint*: assert content is blank/whitespace-only (`[[ $(wc -c < "$LOG") -le 1 ]]` or strip trailing newline before `[[ ! -s ]]`), or correct the plan to note the 1-byte-newline file.
- **W2** — 19-01 Task 2 manifest-selection ordering. `gsd-dispatch-finalize.sh` auto-picks the lexicographically-latest unfinalized manifest (L91). Task 2 step 2 runs a success (CHAT_EXIT=0) dispatch *before* step 3 finalizes, against the same fixture; finalize will then select the success manifest → `final_status: failed` assertion fails. *fix_hint*: finalize the failure manifest immediately after the CHAT_EXIT=3 dispatch (before the success-contrast run), or use a separate fixture dir per manifest.
- **W3** — 19-02 Task 3 fixture git setup has no initial commit (and no explicit local git identity). Fresh `git init` has no HEAD, so manifest `git_before="no-git"` (write_manifest_start L102). Task 4 step 3 `git -C "$FIX" rev-parse --verify <git_before>` then fails, so Wave-2 SC6 ("git_before/git_after 正確記錄 (fixture 起始 commit 與結束 commit)") cannot pass as written; the risk-table fallback (git_before==git_after) also contradicts the strict "valid SHA" acceptance. *fix_hint*: in fixture setup add `git -C "$FIX" config user.email/user.name` + commit the ROADMAP before dispatch so git_before is a real SHA, and reconcile the acceptance vs fallback wording.
- **W4** — 19-02 Task 4 finalize-target ambiguity. After Task 3 there are 3 unfinalized real manifests (plan/execute/verify) plus the step-2 stub-failure manifest, all in one fixture; finalize always processes the latest unfinalized manifest. Step 1 dry-run sees the success (verify) manifest, but non-dry-run step 4 finalizes whichever is latest at that moment (likely the stub-failure), leaving real success manifests unfinalized and the success event YAML only in dry-run stdout. *fix_hint*: explicitly sequence which manifest each finalize targets (e.g. finalize one real success manifest non-dry-run and dry-run the failure one), or isolate fixtures per manifest.

### Info

- **I1** — 19-01 Task 2 Verify commands reference `$TMPD`, `$HM`, `$FIX`, which are test-script-local variables; when run as standalone VERIFICATION steps these must be re-established with explicit paths in the VERIFICATION script.
- **I2** — 19-01 Task 1 assertion 3 (dispatch output contains the FAIL message) cannot use the existing `run_dispatch()` helper, which redirects output to `/dev/null` and returns only `$?` (test L76-80); a capture variant is needed.
- **I3** — Wave-1 SC line 37 "真實 Telegram 投遞 … (Wave 2 附帶)" has no explicit checkbox in the 19-02 Success Criteria list; real-Telegram delivery is only exercised incidentally via the real success dispatch. Add an explicit human-checkpoint item to 19-02.
- **I4** — No task ticks the ROADMAP Phase-19 checkboxes or updates STATE.md/PROJECT.md after verification completes; add a small docs-housekeeping step.
- **I5** — 19-01 SC says "新增 ≥2" while Task 1 asserts "新增 4" (total 17); harmless internal inconsistency — align the two numbers.

## 5. Recommendation

No blockers. The two-wave split (hermetic error-path in 19-01, real hermes E2E + finalize in 19-02) correctly covers every ROADMAP requirement and success criterion, respects all locked decisions (pure bash, hermetic stubs, additive manifest, exit-code contract, opencode-first, fixture-not-live-repo), and gives concrete automated verify commands. Address the four warnings — chiefly the empty-log assertion (W1), finalize manifest-selection ordering (W2/W4), and the missing fixture initial commit (W3) — before/while executing. Plans are ready to execute.

## Issues
- dimension: task-completeness
  severity: WARNING
  finding: 19-01 Task 1 assertion #4 expects empty (0-byte) soldier_log, but hermes.sh writes a 1-byte trailing newline (printf '%s\n' on empty RESULT), so `test -s` is TRUE and the new assertion fails as written
  affected_field: 19-01-PLAN.md Task 1 (assertion 4)
  suggested_fix: assert blank/whitespace-only content (`[[ $(wc -c < "$LOG") -le 1 ]]`) or strip trailing newline before `[[ ! -s ]]`
- dimension: dependency-correctness
  severity: WARNING
  finding: 19-01 Task 2 runs a success dispatch before finalize on the same fixture; finalize auto-selects the latest unfinalized manifest, so it will pick the success manifest and the `final_status: failed` assertion fails
  affected_field: 19-01-PLAN.md Task 2 (step 2→3 ordering)
  suggested_fix: finalize the failure manifest right after the CHAT_EXIT=3 dispatch, before the success-contrast run, or use a separate fixture per manifest
- dimension: task-completeness
  severity: WARNING
  finding: 19-02 fixture setup (Task 3 step 1) creates no initial commit, so manifest git_before="no-git" and Task 4 step 3 `rev-parse --verify` fails, breaking Wave-2 SC6; risk-table fallback contradicts the strict valid-SHA acceptance
  affected_field: 19-02-PLAN.md Task 3 step 1 / Task 4 step 3
  suggested_fix: add local git identity + initial commit of ROADMAP before dispatch; reconcile acceptance vs documented no-commit fallback
- dimension: dependency-correctness
  severity: WARNING
  finding: 19-02 Task 4 finalize-target is ambiguous — 3 real success manifests + 1 stub-failure manifest share one fixture; finalize processes only the latest unfinalized, so the non-dry-run finalize may stamp the failure manifest while success manifests stay unfinalized
  affected_field: 19-02-PLAN.md Task 4 (step 1 vs step 4)
  suggested_fix: sequence which manifest each finalize targets (finalize one real success manifest non-dry-run; dry-run the failure one) or isolate fixtures
- dimension: verification-plan-quality
  severity: INFO
  finding: 19-01 Task 2 Verify snippets use test-local vars $TMPD/$HM/$FIX; standalone VERIFICATION must redefine them
  affected_field: 19-01-PLAN.md Task 2 Verify
  suggested_fix: define explicit paths in the VERIFICATION script
- dimension: task-completeness
  severity: INFO
  finding: assertion 3 (output contains FAIL msg) can't use run_dispatch() which discards stdout
  affected_field: 19-01-PLAN.md Task 1 assertion 3
  suggested_fix: add a capture variant of run_dispatch
- dimension: scope-sanity
  severity: INFO
  finding: Wave-1 SC "真實 Telegram 投遞 … Wave 2 附帶" lacks an explicit checkbox in 19-02 Success Criteria
  affected_field: 19-02-PLAN.md Success Criteria
  suggested_fix: add explicit human-checkpoint item to 19-02
- dimension: scope-sanity
  severity: INFO
  finding: no task ticks ROADMAP Phase-19 checkboxes or updates STATE.md/PROJECT.md
  affected_field: both plans
  suggested_fix: add a docs-housekeeping step
- dimension: scope-sanity
  severity: INFO
  finding: 19-01 SC "新增 ≥2" vs Task 1 "新增 4" (total 17) internal inconsistency
  affected_field: 19-01-PLAN.md Success Criteria vs Task 1
  suggested_fix: align the two numbers
