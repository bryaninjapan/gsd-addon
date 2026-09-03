---
status: issues_found
blockers: 1
warnings: 6
info: 5
iteration: 2
max_iterations: 3
---

# Phase 18 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-04
**Phase**: 18 — Dispatch Script Split
**Plan(s) verified**: `18-01-PLAN.md` (single plan, Wave 1: Code)
**Status**: ISSUES FOUND — 1 blocker(s), 6 warning(s), 5 info

Verified against: ROADMAP.md Phase 18 section (ground truth), 18-CONTEXT.md (D1-D6 + locked constraints), PROJECT.md, 17-DISPATCH-REFACTOR-DECISION.md (DECIDED ADR), 17-REFACTOR-ANALYSIS.md (spec baseline), and the actual source tree — including **executing** `tests/test-gsd-dispatch.sh` (58/58 PASS), `tests/test-gsd-dispatch-finalize.sh` (12/12 PASS), `tests/test-hermes-workflow.sh` (**8/11 FAIL**), `tests/test-hermes-dispatch.sh` (**0/3 FAIL**) against the current working tree, plus byte-level comparison of `gsd-dispatch-opencode.sh` vs `e0985d6:scripts/gsd-dispatch.sh`.

## 1. Coverage Summary

| ROADMAP Task | Plan Task(s) | Coverage | Notes |
|---|---|---|---|
| 18.1 gsd-dispatch-hermes.sh | Task 1 | ✅ | Pure bash, direct `hermes chat`, model from config.yaml, session capture, no idle watcher/Node. Manifest contract (`runtime`/`runtime_session_id`) now specified. |
| 18.2 gsd-dispatch-opencode.sh | Task 6b (exercise only) | ⚠️ | File pre-built; content verified hermes-free (0 refs), 58/58 PASS via shim (ran). No task "owns" the ≤950-line SC, but line count is trivially verifiable. |
| 18.3 gsd-dispatch.sh shim | Task 3 + 6b | ⚠️ | Shim exists (15 lines, matches ADR Option B). Routing verified for opencode via `--help` (13 hits). RETRY=true regression in install wrapper — W1. |
| 18.4 測試與驗證 | Task 4, 5, 6b | ❌ | opencode + finalize + new hermes suite covered and runnable. `test-hermes-workflow.sh` is **commented out** of 6b while its 11/11 SC is broken — B1. |
| 18.5 文件更新 | Task 3, 6a | ✅ | install.sh + GSD-DISPATCH-QUICK-GUIDE.md + DEVELOPMENT-WORKFLOW.md all in-phase (B1/iteration-1 resolved). |

## 2. Success Criteria Traceability

| Success Criterion (ROADMAP) | Delivering Task(s) | Verdict |
|---|---|---|
| `gsd-dispatch-opencode.sh` 可獨立運行（不含任何 hermes 邏輯） | Pre-built + Task 6b (58/58 run) | ✅ Verified by execution: 0 hermes refs, 58/58 PASS |
| `gsd-dispatch-hermes.sh` 可獨立運行（不含 idle watcher、heartbeat、Node.js） | Task 1 + Task 4 + Task 5 | ✅ |
| `gsd-dispatch.sh` shim 向下兼容（現有命令零改動） | Task 3 + 6b | ⚠️ Script-level: 58/58 via shim ✅. install.sh wrapper replacement drops RETRY=true → violates "零改動" (W1). |
| 現有測試全數通過 | Task 6b | ❌ `test-hermes-workflow.sh` 8/11 FAIL now, no task fixes it, and 6b does not run it — **B1** |
| 真實 hermes dispatch 成功（不再 exit 125） | Task 5 | ✅ direct script path |

Plan's own SCs:
| `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18` → exit 0 (shim path) | None | ❌ Task 5 calls hermes.sh directly; 6b only `--help` — W3 |
| `tests/test-gsd-dispatch-hermes.sh` ≥10 | Task 4 (≥12) | ✅ |
| `tests/test-gsd-dispatch-finalize.sh` 8/8 | Task 6b | ✅ passes (actual suite is 12/12 — I2) |
| `tests/test-hermes-workflow.sh` 11/11 (archive hermes.cjs) | None | ❌ unwired + unattainable — B1 |
| `test-hermes-dispatch.sh` DEPRECATED | Task 6b | ⚠️ descriptive only, no concrete deprecation step — W6 |
| Code-quality line counts | Task 1/3 + implicit | ✅ opencode 905, shim 15, hermes TBD (~200-250 target) |

## 3. Dimension Results

| # | Dimension | Result |
|---|---|---|
| 1 | Requirement Coverage | ⚠️ 18.1-18.5 all covered by tasks now; residual gap is the workflow suite under 18.4 SC |
| 2 | Task Completeness | ⚠️ Task 1 telegram source wrong; Task 2 missing test-path update; Task 3 wrapper regressions; Task 6b self-contradictory |
| 3 | Dependency Correctness | ✅ Acyclic (1→2→3→5; 4/6a parallel). Task 5 prereqs stated. |
| 4 | Key Links / Wiring | ❌ workflow suite unwired (B1); shim real-MODE path unwired (W3); hermes.cjs path wiring missing (B1) |
| 5 | Scope Sanity | ⚠️ 6 tasks in one plan (>3 target); Task 5 is runtime-heavy — W4 |
| 6 | Success-Criteria Traceability | ❌ "現有測試全數通過" + plan's own "test-hermes-workflow 11/11" have no covering task — B1 |
| 7 | Locked Decision Compliance | ⚠️ RETRY drop vs "零改動" (W1); D2 "刪除" vs Task 2 "archive" wording (I4); D5 recorded implicitly only |
| 8 | Scope Reduction Detection | ✅ No hedging language on in-scope work; suite deprecations are architecture-driven, not scope cuts |
| 9 | Verification Plan Quality | ⚠️ 6b comments out workflow suite; shim end-to-end verify unexercised (W3); line-count SCs unverified (trivial) |
| 10 | Fact-check load-bearing claims | ⚠️ provenance now byte-verified (I3); telegram reference baseline wrong (W2); 89→88 lines (I1); finalize 8→12 assertions (I2) |

## 4. Issues

### Blockers

**B1 — [success-criteria-traceability / key-links] `tests/test-hermes-workflow.sh` 11/11 SC is unwired and currently unattainable; Task 2 actively breaks it further**
- **Measured (current tree)**: `test-hermes-workflow.sh` = **8 PASS / 3 FAIL**. Test 6 ("runtime env passthrough") fails because the working-tree shim routes `RUNTIME=hermes` → `gsd-dispatch-hermes.sh` which does not exist yet. So the suite is already red before any plan task runs.
- **Task 2 wiring gap**: the suite hardcodes `HERMES_CJS="$REPO_ROOT/scripts/dispatch/hermes.cjs"` (line 15). Task 2 moves the file to `scripts/dispatch/archive/hermes.cjs` but **no task updates the test's path** — the archive move breaks even the 8 currently-passing assertions. Task 2 acceptance ("test-hermes-workflow.sh 仍能引用 archive 位置,11/11 assertions PASS") is therefore factually impossible as written.
- **Task 6b contradiction**: the run block comments out `bash tests/test-hermes-workflow.sh` while the acceptance list requires "11/11 PASS". Same contradiction in the top-level SC (`tests/test-hermes-workflow.sh` 11/11 PASS).
- fix_hint: pick one fate and wire it: **(a)** keep the workflow engine green — add an explicit step in Task 2 (or 6b) updating `HERMES_CJS` to `scripts/dispatch/archive/hermes.cjs`, run the suite in 6b (not commented out), and confirm test 6 passes post-Task-1 (needs hermes.sh + shim routing); or **(b)** retire the suite like test-hermes-dispatch.sh (archive hermes.cjs is meaningless if its test contract is kept). Either way, remove the commented-out line and align Task 2 acceptance + SC with reality.

### Warnings

**W1 — [locked-decision-compliance] Task 3 install.sh snippet replaces `$BIN_DIR/gsd-dispatch` and silently drops `RETRY=true` support, gsd-config.sh sourcing, and the existence check**
- The existing wrapper (install.sh:113-151) documents `RETRY=true gsd-dispatch <phase>` and execs `dispatch-with-retry.sh`. The plan's replacement snippet (`case "$RUNTIME"` shim) drops that branch, contradicting ROADMAP 18.3 "向下兼容所有現有命令" and the plan's own SC "所有現有命令零改動". It also adds a second `gsd-dispatch-hermes` wrapper while install.sh already ships one (L228-245, hardcoding `MODE=execute`).
- fix_hint: Keep the existing `$BIN_DIR/gsd-dispatch` wrapper's RETRY/config/existence logic intact — it already `exec`s `scripts/gsd-dispatch.sh` (the new shim), so RUNTIME routing works automatically. Only ensure the two new `.sh` files are copied (they are, via `cp -r scripts/*`) and update the existing `gsd-dispatch-hermes` wrapper to call `gsd-dispatch-hermes.sh` directly instead of adding a duplicate block.

**W2 — [fact-check / task-completeness] Task 1 cites `scripts/gsd-dispatch-opencode.sh` as the telegram-alert reference, but it contains zero telegram code (grep 0 hits)**
- The only telegram logic in the repo is in `scripts/dispatch/hermes.cjs` (`hermes send --to telegram`, `send_telegram` step) and the Phase 17 `if RUNTIME==hermes` hook (e2e18bd gsd-dispatch.sh:604-606). ROADMAP 18.1 requires hermes.sh to keep telegram alert, but the plan specifies no mechanism and points at a file without it.
- fix_hint: Specify hermes.sh telegram as `hermes send --to telegram "..."` (mirror hermes.cjs:407 / e2e18bd:604-606) and cite `scripts/dispatch/hermes.cjs` as the reference baseline.

**W3 — [verification-plan-quality] Plan SC `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0` (shim path) is never exercised end-to-end**
- Task 5 calls `./scripts/gsd-dispatch-hermes.sh 18` directly; Task 6b's shim check only greps `--help` output. The actual success criterion — routing a real verify dispatch through the shim — has no covering run.
- fix_hint: Task 5 should also run `RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18` (expect exit 0 + VERIFICATION.md + manifest runtime_session_id). Task 6b shim check can additionally smoke-test a real MODE (`MODE=plan --dry-run`) instead of `--help`.

**W4 — [scope-sanity] 6 tasks in one plan (target 2-3)**
- Task 5 (real dispatch verify) is a distinct, runtime-time-bound activity better placed in a second wave/plan. Persisted from iteration 1 (W5), unaddressed.
- fix_hint: Split into two plans (A: Tasks 1-3 code; B: Tasks 4-6 test+verify+docs), or merge trivial Task 2 into Task 3.

**W5 — [fact-check] opencode.sh is byte-identical to the pre-Phase-17 e0985d6 `gsd-dispatch.sh`, so it reverts more than model selection**
- e0985d6 predates Phase 17, which added `runtime` + `runtime_session_id` manifest fields and RUNTIME validation to the opencode path (b359a70/e2e18bd). The plan frames opencode.sh as "還原 model 選擇邏輯（opencode only）" and asserts the manifest schema is preserved, but the manifest now omits those two fields. Not a regression (finalize Fixture I handles legacy manifests; 12/12 PASS), but the plan should state the revert explicitly so execution doesn't "fix" it back.
- fix_hint: In Task 1's manifest contract section, add one line: "opencode.sh manifest intentionally reverts to pre-Phase-17 schema (no `runtime`/`runtime_session_id`); finalize defaults runtime=opencode (test-gsd-dispatch-finalize.sh Fixture I, 12/12 PASS)."

**W6 — [task-completeness] Task 6b's test-hermes-dispatch.sh handling is descriptive, not actionable**
- "檢查 test-hermes-dispatch.sh：確認已棄用（或移到 archive）" leaves the deprecation act (who edits/marks the file, when) unspecified. Also the retirement silently drops Phase 17's `RUNTIME=invalid` rejection — a typo'd RUNTIME now runs opencode silently — which is ADR-sanctioned (`opencode|*`) but should be consciously documented.
- fix_hint: Add a concrete step: append a DEPRECATED header to test-hermes-dispatch.sh (or `git mv` to an archive path) and note in GSD-DISPATCH-QUICK-GUIDE.md that RUNTIME values other than hermes/opencode fall back to opencode by design.

### Info

**I1 —** `~/.hermes/scripts/hermes-check` is **88** lines, not 89 (Task 1 line 94; ROADMAP 18.1; ADR). Unfixed from iteration 1. Drop the precision or correct the number.

**I2 —** `tests/test-gsd-dispatch-finalize.sh` is now **12/12** PASS (measured), plan SC says "8/8". Count drifted since Phase 9's original 8. Update to 12/12 (or "no regression" wording).

**I3 —** Provenance claim "已從 git history e0985d6 復原" is now substantively **accurate**: `gsd-dispatch-opencode.sh` is byte-identical to `e0985d6:scripts/gsd-dispatch.sh` (verified by diff). Note the filename never existed at that commit, and the base is pre-Phase-17 (see W5). Keep the claim but the "取出" wording is acceptable.

**I4 —** CONTEXT.md D5 remains OPEN in the file; the plan resolved it implicitly (Option A, in-phase docs via Task 6a). D2's decisions line says "刪除" while Task 2 archives — align the wording ("移除不再被呼叫"). Record both resolutions in 18-CONTEXT.md.

**I5 —** hermes.sh exit-code semantics for the locked 0/124/125 contract are unaddressed: no idle watcher (124 N/A), and Task 1 shows no hard-timeout wrapper (125 N/A) — hermes manages timeouts internally (`--max-turns`/config). State explicitly that hermes.sh maps success→0, any failure→non-zero, and 124/125 do not apply, to close the locked-constraint loop.

## 5. Recommendation

**REVISE REQUIRED (1 blocker).** The revision loop closed all four iteration-1 blockers except the workflow-suite one, which it transformed rather than fixed: Task 2 now archives hermes.cjs (good) but breaks its test's hardcoded path with no repair task, and Task 6b both demands "11/11 PASS" and comments the suite out of its own run list — while the suite is *already* 8/11 today because the in-tree shim routes RUNTIME=hermes to the not-yet-created hermes.sh. Everything else (opencode.sh provenance + 58/58, manifest contract, shim design, in-phase docs, install.sh snippet matching the real structure) verified clean. B1 must be resolved before execution; the remaining warnings are one-line wiring/consistency fixes.

## Issues
- dimension: success-criteria-traceability
  severity: BLOCKER
  finding: tests/test-hermes-workflow.sh is 8/11 FAIL today (shim routes RUNTIME=hermes to nonexistent hermes.sh); Task 2 archives hermes.cjs but no task updates the test's hardcoded HERMES_CJS path; Task 6b comments the suite out while SC requires 11/11 PASS — the SC is unwired and unattainable
  affected_field: 18-01-PLAN.md / Task 2 Acceptance, Task 6b run block, Success Criteria
  suggested_fix: Add explicit step updating tests/test-hermes-workflow.sh HERMES_CJS to scripts/dispatch/archive/hermes.cjs, un-comment it in 6b, verify 11/11 post-Task-1; or retire the suite like test-hermes-dispatch.sh. Align Task 2 acceptance + SC with the chosen fate
- dimension: locked-decision-compliance
  severity: WARNING
  finding: Task 3 replaces $BIN_DIR/gsd-dispatch wrapper, dropping RETRY=true (dispatch-with-retry.sh), gsd-config.sh sourcing, and existence check — contradicts ROADMAP 18.3 "向下兼容所有現有命令"; also duplicates the existing gsd-dispatch-hermes wrapper (install.sh L228-245)
  affected_field: 18-01-PLAN.md / Task 3 Implementation
  suggested_fix: Keep existing wrapper's RETRY/config/existence logic (it execs the shim, routing works automatically); update the existing gsd-dispatch-hermes wrapper to call gsd-dispatch-hermes.sh instead of adding a duplicate block
- dimension: fact-check
  severity: WARNING
  finding: Task 1 cites gsd-dispatch-opencode.sh as telegram-alert reference baseline but it contains zero telegram code; telegram exists only in hermes.cjs (send --to telegram) and the Phase 17 RUNTIME=hermes hook
  affected_field: 18-01-PLAN.md / Task 1 參考基線 + 結構
  suggested_fix: Specify hermes.sh telegram as `hermes send --to telegram "..."` and cite scripts/dispatch/hermes.cjs as reference
- dimension: verification-plan-quality
  severity: WARNING
  finding: Plan SC "RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0" (shim end-to-end) never exercised — Task 5 calls hermes.sh directly, 6b checks only --help
  affected_field: 18-01-PLAN.md / Task 5 + Success Criteria
  suggested_fix: Task 5 also run via shim (RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18); 6b smoke-test a real MODE with --dry-run
- dimension: scope-sanity
  severity: WARNING
  finding: 6 tasks in one plan exceeds 2-3 target; Task 5 (real verify) is runtime-heavy distinct work
  affected_field: 18-01-PLAN.md / Task Breakdown
  suggested_fix: Split into two plans/waves (code vs test+verify+docs) or merge Task 2 into Task 3
- dimension: fact-check
  severity: WARNING
  finding: opencode.sh = byte-identical pre-Phase-17 e0985d6 gsd-dispatch.sh, reverting manifest runtime/runtime_session_id fields (not just model logic); finalize-compatible (Fixture I 12/12) but plan doesn't state the revert explicitly
  affected_field: 18-01-PLAN.md / Task 1 Manifest Contract + Files Modified
  suggested_fix: Add explicit note that opencode.sh manifest intentionally omits runtime/runtime_session_id (legacy schema, finalize defaults runtime=opencode)
- dimension: task-completeness
  severity: WARNING
  finding: Task 6b test-hermes-dispatch.sh handling is descriptive ("確認已棄用") not actionable; RUNTIME=invalid silent fallback to opencode drops Phase 17 rejection behavior without documentation
  affected_field: 18-01-PLAN.md / Task 6b
  suggested_fix: Add concrete deprecation step (DEPRECATED header or git mv) and document the RUNTIME fallback design in QUICK-GUIDE
- dimension: fact-check
  severity: INFO
  finding: hermes-check is 88 lines, not 89 (Task 1 line 94, ROADMAP 18.1, ADR)
  affected_field: 18-01-PLAN.md / Task 1 參考基線
  suggested_fix: Correct the line count
- dimension: fact-check
  severity: INFO
  finding: test-gsd-dispatch-finalize.sh measured 12/12 PASS, plan SC says "8/8"
  affected_field: 18-01-PLAN.md / Success Criteria
  suggested_fix: Update count to 12/12
- dimension: fact-check
  severity: INFO
  finding: Provenance "e0985d6 復原" now byte-verified accurate (opencode.sh identical to e0985d6 gsd-dispatch.sh); filename never existed at that commit and base is pre-Phase-17
  affected_field: 18-01-PLAN.md / Goal + Files Modified
  suggested_fix: Keep claim; add note the base is pre-Phase-17 (see W5)
- dimension: locked-decision-compliance
  severity: INFO
  finding: CONTEXT.md D5 still OPEN (plan resolves Option A implicitly via Task 6a); D2 decisions line says "刪除" while Task 2 archives
  affected_field: 18-CONTEXT.md + 18-01-PLAN.md Decisions
  suggested_fix: Record D5 = Option A and align D2 wording with the archive action
- dimension: locked-decision-compliance
  severity: INFO
  finding: hermes.sh exit-code mapping for 0/124/125 unstated; no idle watcher (124 N/A), no hard-timeout wrapper shown (125 N/A)
  affected_field: 18-01-PLAN.md / Task 1
  suggested_fix: State hermes.sh maps success→0 / failure→non-zero; 124/125 do not apply