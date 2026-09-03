---
status: issues_found
blockers: 0
warnings: 3
info: 9
iteration: 5
max_iterations: 3
---

# Phase 18 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-04
**Phase**: 18 — Dispatch Script Split
**Plan(s) verified**: `18-01-PLAN.md` (single plan, Wave 1: Code)
**Status**: ISSUES FOUND — 0 blocker(s), 3 warning(s), 9 info

Verified against: ROADMAP.md Phase 18 section (current ground truth, L671-725), 18-CONTEXT.md (D1-D6), PROJECT.md, 17-DISPATCH-REFACTOR-DECISION.md, 17-REFACTOR-ANALYSIS.md, and the actual source tree — `scripts/gsd-dispatch.sh` (17-line shim: `hermes`→hermes.sh, `opencode|*`→opencode.sh, with INFO-3 fallback comment at L13-14), `scripts/gsd-dispatch-opencode.sh` (905 lines, 0 hermes/agent.log refs, `--help` at L375), `scripts/dispatch/hermes.cjs` (597 lines, still at original path — archiving is an in-plan task), `install.sh` (BIN_DIR/GSD_ADDON_HOME at L16-17; legacy `gsd-dispatch-hermes` wrapper at L228-245 routing via shim with hardcoded `MODE=execute`), `tests/test-hermes-workflow.sh` (HERMES_CJS at L15 → `scripts/dispatch/hermes.cjs`), `tests/test-gsd-dispatch.sh` (L16 seam `_IMPL_SCRIPT` → opencode.sh; 50 `pass "…"` call sites, runtime-measured 58 in prior iterations), `tests/test-gsd-dispatch-finalize.sh` (13 `pass "…"` call sites), `tests/test-hermes-dispatch.sh` (3 stub-E2E tests: hermes manifest fields, RUNTIME=invalid rejection, opencode default), `~/.hermes/config.yaml` (top-level `model:` → `default: agnes-2.5-flash`), `~/.hermes/scripts/hermes-check` (88 lines), git `e0985d6` (its `scripts/gsd-dispatch.sh` = 905 lines, 0 hermes refs → verified as the clean opencode baseline the plan cites).

**Iteration-4 blocker RESOLVED.** The prior blocker (real hermes dispatch required in Phase 18 but deferred) has been resolved at the ground-truth level: ROADMAP.md L724 now reads `⏳ 真實 hermes dispatch 驗證 → 移至 Phase 19（見 D6 Option B CHOSEN）`, ROADMAP task 18.4 no longer contains the "真實 hermes dispatch 驗證" sub-item, 18-CONTEXT.md D6 Option B is now marked `✅ CHOSEN` (L72), the plan removed Commit 3 ("Real dispatch verification … Closes: Phase 18") and dropped the `RUNTIME=hermes MODE=verify → exit 0` bullet from its own Functional SC list. Plan, ROADMAP, and CONTEXT are now mutually consistent on the deferral. Note: these ROADMAP/CONTEXT amendments are **uncommitted working-tree changes** (git status: `M .planning/ROADMAP.md`; 18-CONTEXT.md is inside the untracked 18-dispatch-script-split/ dir) — commit them together with the plan (I7).

## 1. Coverage Summary

| ROADMAP Task | Plan Task(s) | Coverage | Notes |
|---|---|---|---|
| 18.1 gsd-dispatch-hermes.sh | Task 1 | ✅ | Pure bash, direct `hermes chat`, model from `~/.hermes/config.yaml`, session capture (RESULT grep + `agent.log` fallback), no idle watcher/heartbeat/Node. Exit-code contract (0; 124/125 N/A for hermes) + manifest contract (`runtime`, `runtime_session_id`) specified. Baseline = 88-line hermes-check (correct). |
| 18.2 gsd-dispatch-opencode.sh | Pre-built + Task 6b | ✅ | File in tree: 905 lines, 0 hermes/agent.log refs, `--help` at L375. e0985d6 baseline independently verified (905 lines, 0 hermes refs). 58/58 claim consistent with prior runtime measurement; seam note (+2) matches L16. |
| 18.3 gsd-dispatch.sh shim | Pre-built + Task 6b | ✅ | 17-line shim in tree routes both runtimes. install.sh `gsd-dispatch` wrapper untouched (W1 of iter-3 resolved). **End-to-end routing verification method still TBD (W1-this-iteration).** |
| 18.4 測試與驗證 | Tasks 4, 6b | ✅ | opencode (58), finalize (12/13), new hermes suite (≥10/≥12), workflow (11, via Task 2.2 path fix) all wired with concrete commands. Real-dispatch sub-item now removed from ROADMAP 18.4 — deferred by ROADMAP L724 + CONTEXT D6 CHOSEN. |
| 18.5 文件更新 | Tasks 3 + 6a | ✅ | install.sh opencode command (Task 3), GSD-DISPATCH-QUICK-GUIDE.md + DEVELOPMENT-WORKFLOW.md (Task 6a) in-phase. |

## 2. Success Criteria Traceability

| Success Criterion (ROADMAP / plan) | Delivering Task(s) | Verdict |
|---|---|---|
| `gsd-dispatch-opencode.sh` 可獨立運行（不含任何 hermes 邏輯） | Pre-built + Task 6b | ✅ Grep-verified 0 hermes refs; 905 lines |
| `gsd-dispatch-hermes.sh` 可獨立運行（不含 idle watcher、heartbeat、Node.js） | Task 1 + Task 4 | ✅ |
| `gsd-dispatch.sh` shim 向下兼容（現有命令零改動） | Pre-built + Task 6b | ⚠️ Shim routes both runtimes; opencode path covered by 58/58; **hermes-route end-to-end check method is TBD (W1)** |
| 現有測試全數通過（58/58 + 12/12 + 11/11 + ≥10） | Task 6b | ✅ Concrete commands for all 4 suites (finalize figure 12 vs 13 call sites → I5) |
| ⏳ 真實 hermes dispatch 驗證 → 移至 Phase 19 | **Deferred by ROADMAP L724 + CONTEXT D6 CHOSEN** | ✅ Iter-4 blocker resolved at ground-truth level; consistent with plan Scope Note / Phase 19 section |
| Plan's own: `scripts/dispatch/archive/hermes.cjs` 存在 + workflow 11/11 | Tasks 2.1 + 2.2 + 6b | ✅ |
| `tests/test-gsd-dispatch-hermes.sh` ≥10 assertions | Task 4 (≥12 planned) | ✅ |
| `test-hermes-dispatch.sh` DEPRECATED | Task 6b.2 (concrete sed step) | ✅ |
| Docs (QUICK-GUIDE Hermes 章節, DEVELOPMENT-WORKFLOW 正確腳本) | Task 6a | ✅ |
| Code-quality line counts (opencode ≤950, hermes ≤250, shim ≤15) | Task 1/3 | ⚠️ opencode 905 ✓, shim 17 (plan Files-Modified says 12 → I1), hermes TBD |

## 3. Dimension Results

| # | Dimension | Result |
|---|---|---|
| 1 | Requirement Coverage | ✅ All 5 ROADMAP tasks covered by concrete plan tasks; real-dispatch sub-item removed from ROADMAP 18.4 itself |
| 2 | Task Completeness | ⚠️ Tasks have concrete files/actions/acceptance; 6b's shim-routing verify step is TBD (W1); Risks table references deferred Task 5 (W3) |
| 3 | Dependency Correctness | ⚠️ Acyclic (1→2.1→2.2→3→6b; 4/6a parallel); Task 2.2 sed matches actual L15; **Task 1 forward-references archive/hermes.cjs path that Task 2.1 creates (W2)** |
| 4 | Key Links / Wiring | ✅ Real-dispatch criterion now explicitly deferred by ROADMAP (no unwired in-phase criterion); shim→hermes route verification TBD (W1) |
| 5 | Scope Sanity | ⚠️ 6 implementation units (>3 target), each small; rationale documented in Scope Note (I6) |
| 6 | Success-Criteria Traceability | ✅ Iter-4 blocker resolved via ROADMAP/CONTEXT amendment; every remaining in-phase criterion has a covering task |
| 7 | Locked Decision Compliance | ✅ D1-D6 followed and now recorded (D6 CHOSEN); D1/D3/D4 still unmarked in CONTEXT (I4) |
| 8 | Scope Reduction Detection | ✅ No hedging on in-scope work; the only deferral (real dispatch) is now ROADMAP ground truth + D6 CHOSEN |
| 9 | Verification Plan Quality | ⚠️ 6b runs all suites with concrete commands; shim routing check is TBD (W1); no type-checker applies (pure bash, N/A) |
| 10 | Fact-check load-bearing claims | ⚠️ Shim 17 lines / opencode 905 + 0 hermes refs + `--help` / install.sh L16-17 + L228-245 / workflow L15 / seam L16 / config.yaml `model:` → agnes-2.5-flash / hermes-check 88 / e0985d6 baseline all verified. Drift: Files-Modified "12" vs 17 shim lines (I1); finalize "12/12" vs 13 call sites + Commit-2 message "8" (I5); ROADMAP 18.1 + REFACTOR-ANALYSIS "89" vs 88 (I2) |

## 4. Issues

### Blockers

None. The iteration-4 blocker (real hermes dispatch deferred without ground-truth backing) is resolved: ROADMAP L724 defers the criterion to Phase 19, CONTEXT D6 Option B is marked ✅ CHOSEN, and the plan's Commit 3 + own real-dispatch SC were removed. Plan, ROADMAP, and CONTEXT are consistent.

### Warnings

**W1 — [verification-plan-quality] Task 6b's shim-routing verification remains TBD ("選項 A/B/C — 待 Task 1 hermes.sh 完成後決定"), and Task 1's hermes.sh spec has no `--help`/usage branch, so the shim→hermes.sh route has no concrete, committed verification**
- With Task 5 deferred, 6b's shim check is the only Phase-18 exercise of the shim→hermes.sh route. The retired `test-hermes-dispatch.sh` (stub-hermes E2E through the shim) is replaced by the dry-run-only `test-gsd-dispatch-hermes.sh` (Task 4 explicitly "不依賴真實 hermes（dry-run 即可）"), so the route's coverage actually decreases. Option B (grep) would be weak: `hermes.sh` has no `--help` branch in Task 1's param parsing (PHASE/MODE/VARIANT/MODEL only), so `--help` would be treated as a positional arg.
- fix_hint: (a) add an explicit `--help`/usage branch to hermes.sh in Task 1; and (b) commit to a concrete method now — e.g. `RUNTIME=hermes MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run` → exit 0 and `RUNTIME=opencode MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run` → exit 0 (bash `-x` trace as secondary). Replace the TBD block with the chosen command(s).

**W2 — [dependency-correctness] Task 1's baseline reference to `scripts/dispatch/archive/hermes.cjs` forward-references a path that only exists after Task 2.1, which depends on Task 1**
- The plan's Dependency table states Task 2.1 depends on Task 1 (serial: "先 archive 再改路徑"), yet Task 1's 參考基線 cites `scripts/dispatch/archive/hermes.cjs`（telegram alert 邏輯參考）as if it already exists. At Task-1 execution time the file is still at `scripts/dispatch/hermes.cjs` (verified in tree, 597 lines). An executor following the plan would look for a non-existent path.
- fix_hint: In Task 1's baseline list, reference `scripts/dispatch/hermes.cjs`（將於 Task 2.1 移入 archive/）or reorder so the archive task precedes Task 1's telegram-alert implementation.

**W3 — [task-completeness / consistency] Risks table still carries a "hermes rate limit 導致 Task 5 失敗" row while Task 5 no longer exists in Phase 18**
- The Scope Note defers Task 5 to Phase 19 and the Commits Strategy was trimmed to 2 commits, but the Risks table (L373) still mitigates a Task-5 failure in Phase 18, and the Commit-2 message says "Acceptance: 58+10+8+11" (finalize "8" stale). Leftover self-contradiction from the pre-revision plan.
- fix_hint: Drop the Task-5 risk row or relabel it "Phase 19 (deferred)"; update Commit-2 acceptance figures to match 6b (58 + ≥10 + 12 + 11).

### Info

**I1 —** Files-Modified table lists `scripts/gsd-dispatch.sh` as 「改為 shim | 12」; the actual shim is **17** lines (wc -l = 17; includes the INFO-3 fallback comments at L13-14). Cosmetic count drift.

**I2 —** Plan correctly uses 88 lines for `hermes-check` (verified `wc -l` = 88), but ROADMAP 18.1 (L685) and 17-REFACTOR-ANALYSIS.md L18 still say 「89 行」. Update the source docs so the correction is not reverted.

**I3 —** The shim's `opencode|*` fallback (any non-hermes RUNTIME → opencode) is now documented in a code comment (shim L13-14) and the retiring `test-hermes-dispatch.sh` test 2 (RUNTIME=invalid rejection) will no longer apply. Task 6a's QUICK-GUIDE bullets don't document the fallback design — add one line: "RUNTIME values other than hermes/opencode fall back to opencode by design."

**I4 —** 18-CONTEXT.md now marks D2/D5/D6 as ✅ CHOSEN but D1/D3/D4 remain unmarked; the plan's Decisions section asserts all D1-D6 LOCKED. Record-hygiene gap only (D6, the substantive decision, is now recorded).

**I5 —** `tests/test-gsd-dispatch-finalize.sh` has **13** `pass "…"` call sites; the plan's 6b acceptance, SC, and Success Definition state 「12/12」. Either the count is 13 (update figures) or one call site is conditional — confirm the measured count when 6b runs and align.

**I6 —** 6 implementation units in a single plan exceeds the 2-3-task target, but each unit is genuinely small (2.1/2.2 = minutes) and the Scope Note documents the rationale. Acceptable; no change required beyond the existing note.

**I7 —** The ROADMAP/CONTEXT deferral amendments are **uncommitted working-tree changes** (git status shows `M .planning/ROADMAP.md`; 18-CONTEXT.md is inside the untracked 18-dispatch-script-split/ dir). Commit them with the plan so the ground truth the deferral rests on is recorded in history.

**I8 —** 17-REFACTOR-ANALYSIS.md L323 (build-spec step 6) still lists 「用真實 hermes dispatch 驗證（RUNTIME=hermes MODE=verify）」 as part of building hermes.sh in Phase 18, which the ROADMAP/CONTEXT D6 deferral now overrides. Annotate the analysis doc to point the step to Phase 19.

**I9 —** The legacy `gsd-dispatch-hermes` wrapper (install.sh L228-245, kept unchanged by Task 3) hardcodes `MODE=execute` (L242), so the global hermes command is execute-only — `gsd-dispatch-hermes 18 plan` would force MODE=execute. Pre-existing Phase-17 behavior, out of Phase-18 scope; note it in the QUICK-GUIDE.

## 5. Recommendation

**VERIFICATION PASSED — ready to execute.** 0 blockers. The iteration-4 blocker was resolved at the ground-truth level (ROADMAP L724 + CONTEXT D6 CHOSEN + plan Commit-3 removal); plan, ROADMAP, and CONTEXT are now mutually consistent on the deferral of real hermes dispatch to Phase 19. Iteration 5 exceeds max_iterations 3, so no further auto-revision is warranted; the remaining items are non-blocking and should be folded into execution:

- **Before/during Task 1**: commit to the 6b shim-routing verification method (W1 — recommend `RUNTIME=hermes MODE=plan … --dry-run` → exit 0); fix Task 1's `archive/hermes.cjs` forward reference (W2); drop the Task-5 risk row and fix the Commit-2 "8" figure (W3).
- **Hygiene**: commit the ROADMAP/CONTEXT amendments with the plan (I7); update stale line counts (I1/I2), finalize assertion figure (I5), CONTEXT D1/D3/D4 CHOSEN marks (I4).

## Issues
- dimension: verification-plan-quality
  severity: WARNING
  finding: Task 6b shim-routing verification is TBD ("選項 A/B/C — 待 Task 1 hermes.sh 完成後決定") and Task 1's hermes.sh param parsing has no --help/usage branch; with Task 5 deferred and the stub-E2E test-hermes-dispatch.sh retired in favor of a dry-run-only suite, the shim→hermes.sh route has no concrete, committed end-to-end verification; a grep-based check would spuriously pass since hermes.sh has no --help branch
  affected_field: 18-01-PLAN.md / Task 6b Shim 路由驗證 + Task 1 參數解析
  suggested_fix: Add an explicit --help/usage branch to hermes.sh in Task 1, and commit to concrete commands: RUNTIME=hermes MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run → exit 0 and RUNTIME=opencode MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run → exit 0; replace the TBD block with the chosen method
- dimension: dependency-correctness
  severity: WARNING
  finding: Task 1's 參考基線 cites scripts/dispatch/archive/hermes.cjs (telegram alert logic), but Task 2.1 (which creates that path) depends on Task 1 — at Task-1 execution the file is still at scripts/dispatch/hermes.cjs (verified in tree, 597 lines), so the referenced path does not exist yet
  affected_field: 18-01-PLAN.md / Task 1 參考基線
  suggested_fix: Reference scripts/dispatch/hermes.cjs in Task 1's baseline with a note it moves to archive/ in Task 2.1, or reorder Task 2.1 before Task 1's telegram-alert implementation
- dimension: task-completeness
  severity: WARNING
  finding: Risks table still mitigates "hermes rate limit 導致 Task 5 失敗" while Task 5 is deferred to Phase 19 by the Scope Note, and Commit-2 acceptance reads "58+10+8+11" (finalize "8" stale vs the plan's own 12/12) — leftover self-contradictions from the pre-revision plan
  affected_field: 18-01-PLAN.md / Risks table + Commits Strategy
  suggested_fix: Drop or relabel the Task-5 risk row as Phase-19, and update Commit-2's acceptance figures to match 6b (58 + ≥10 + 12 + 11)
- dimension: fact-check
  severity: INFO
  finding: Files-Modified lists the shim as 12 lines; the actual scripts/gsd-dispatch.sh is 17 lines (wc -l), including the INFO-3 fallback comments
  affected_field: 18-01-PLAN.md / Files Modified
  suggested_fix: Correct the shim line count to 17
- dimension: fact-check
  severity: INFO
  finding: Plan correctly uses 88 lines for hermes-check (verified), but ROADMAP 18.1 and 17-REFACTOR-ANALYSIS.md L18 still say 89 行
  affected_field: 18-01-PLAN.md / Task 1 參考基線 + source docs (ROADMAP.md L685, 17-REFACTOR-ANALYSIS.md L18)
  suggested_fix: Update ROADMAP 18.1 and REFACTOR-ANALYSIS.md to 88 行
- dimension: locked-decision-compliance
  severity: INFO
  finding: Shim opencode|* silently accepts any non-hermes RUNTIME (incl. typos) as opencode, documented only in a shim code comment; Task 6a's QUICK-GUIDE bullets don't document the fallback, and the retiring test-hermes-dispatch.sh test 2 (RUNTIME=invalid rejection) no longer applies
  affected_field: 18-01-PLAN.md / Task 6a
  suggested_fix: Add one line to the Hermes section: non-hermes/opencode RUNTIME falls back to opencode by design
- dimension: locked-decision-compliance
  severity: INFO
  finding: CONTEXT.md marks D2/D5/D6 as CHOSEN; D1/D3/D4 remain unmarked while the plan asserts all D1-D6 LOCKED — record-hygiene gap
  affected_field: 18-CONTEXT.md + 18-01-PLAN.md Decisions
  suggested_fix: Mark remaining decisions CHOSEN or align wording with the plan
- dimension: fact-check
  severity: INFO
  finding: tests/test-gsd-dispatch-finalize.sh has 13 pass call sites; plan's 6b acceptance, SC, and Success Definition state 12/12
  affected_field: 18-01-PLAN.md / Task 6b + Success Criteria
  suggested_fix: Confirm the measured count during 6b and align the plan's figures (12 or 13)
- dimension: scope-sanity
  severity: INFO
  finding: 6 implementation units in one plan exceeds the 2-3-task target, but each unit is small and the Scope Note documents the rationale
  affected_field: 18-01-PLAN.md / Scope Note
  suggested_fix: None required; existing note suffices
- dimension: locked-decision-compliance
  severity: INFO
  finding: The ROADMAP L724 + CONTEXT D6 deferral amendments are uncommitted working-tree changes (git status: M .planning/ROADMAP.md; 18-CONTEXT.md inside untracked 18-dispatch-script-split/)
  affected_field: .planning/ROADMAP.md + 18-CONTEXT.md
  suggested_fix: Commit the ROADMAP/CONTEXT amendments together with the plan so the deferral ground truth is recorded in history
- dimension: fact-check
  severity: INFO
  finding: 17-REFACTOR-ANALYSIS.md L323 build-spec step 6 still lists real hermes dispatch verification (RUNTIME=hermes MODE=verify) in the Phase-18 build flow, which ROADMAP L724 + D6 CHOSEN now defer to Phase 19
  affected_field: 17-REFACTOR-ANALYSIS.md + 18-01-PLAN.md
  suggested_fix: Annotate the analysis step to point real-dispatch verification to Phase 19
- dimension: fact-check
  severity: INFO
  finding: Legacy gsd-dispatch-hermes wrapper (install.sh L228-245, kept unchanged by Task 3) hardcodes MODE=execute (L242), so the global hermes command is execute-only; pre-existing Phase-17 behavior, out of Phase-18 scope
  affected_field: install.sh L242 + 18-01-PLAN.md / Task 3
  suggested_fix: Note the execute-only limitation in the QUICK-GUIDE Hermes section