---
status: issues_found
blockers: 4
warnings: 6
info: 3
iteration: 1
max_iterations: 3
---

# Phase 18 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-04
**Phase**: 18 — Dispatch Script Split
**Plan(s) verified**: `18-01-PLAN.md` (single plan, Wave 1: Code)
**Status**: ISSUES FOUND — 4 blocker(s), 6 warning(s), 3 info

Verified against: ROADMAP.md Phase 18 section (ground truth), 18-CONTEXT.md, PROJECT.md, 17-DISPATCH-REFACTOR-DECISION.md (DECIDED ADR), 17-REFACTOR-ANALYSIS.md (spec baseline), and the actual source tree (`scripts/gsd-dispatch.sh`, `scripts/gsd-dispatch-opencode.sh`, `scripts/dispatch/hermes.cjs`, `install.sh`, `tests/*.sh`, git history).

## 1. Coverage Summary

| ROADMAP Task | Plan Task(s) | Coverage | Notes |
|---|---|---|---|
| 18.1 gsd-dispatch-hermes.sh | Task 1 | ✅ | Matches REFACTOR-ANALYSIS §1-2 spec; model read, session capture, no idle watcher/heartbeat/Node. |
| 18.2 gsd-dispatch-opencode.sh | none (file pre-built, untracked) | ⚠️ | No task owns or verifies it; only implicit via "58/58 PASS" claim. File is clean of hermes refs (verified). |
| 18.3 gsd-dispatch.sh shim | none (file pre-built in working tree) | ⚠️ | Shim exists (15 lines) but no task verifies backward compat beyond `--version`; RUNTIME validation behavior changed vs Phase 17. |
| 18.4 測試與驗證 | Task 4, Task 5 | ❌ | New hermes suite + real verify covered; "現有測試全數通過 (test-gsd-dispatch.sh, test-gsd-dispatch-finalize.sh)" NOT covered by any task; Phase 17 hermes suites unhandled. |
| 18.5 文件更新 | Task 3 (install.sh only) | ❌ | install.sh covered; GSD-DISPATCH-QUICK-GUIDE.md + DEVELOPMENT-WORKFLOW.md deferred to non-existent "Phase 19". |

## 2. Success Criteria Traceability

| ROADMAP Success Criterion | Delivering Task(s) | Verdict |
|---|---|---|
| `gsd-dispatch-opencode.sh` 可獨立運行（不含任何 hermes 邏輯） | None (file pre-built; no task executes its suites) | ❌ No covering task — implicit only. File content verified clean (grep: 0 hermes refs). |
| `gsd-dispatch-hermes.sh` 可獨立運行（不含 idle watcher、heartbeat、Node.js） | Task 1 + Task 4 (dry-run tests) | ✅ |
| `gsd-dispatch.sh` shim 向下兼容（現有命令零改動） | Task 3 (partial — only `--version`/`--help`) | ⚠️ Partial. All 8 MODEs + `--list-pending` + RUNTIME routing not verified; RUNTIME=invalid no longer rejected. |
| 現有測試全數通過 | None | ❌ No task runs existing suites; and as written, the plan breaks test-hermes-workflow.sh + test-hermes-dispatch.sh (see B2, B3). |
| 真實 hermes dispatch 成功（不再 exit 125） | Task 5 | ✅ (direct script path only; shim path unverified — W6) |

Plan's own Success Criteria:
- `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18` → exit 0 — no task exercises the shim path (Task 5 calls `gsd-dispatch-hermes.sh` directly). ⚠️
- `tests/test-gsd-dispatch-hermes.sh` ≥10 assertions — Task 4 (≥12). ✅
- Line-count targets (opencode ≤950, hermes ≤250, shim ≤15) — actual opencode 905, shim 15, hermes TBD. ✅

## 3. Dimension Results

| # | Dimension | Result |
|---|---|---|
| 1 | Requirement Coverage | ❌ 18.5 partially uncovered (2/3 doc files deferred); 18.4 "現有測試全數通過" uncovered |
| 2 | Task Completeness | ⚠️ Task 3 snippet uses fictional helpers; Task 1 manifest field contract unspecified; no task for existing-suite runs |
| 3 | Dependency Correctness | ✅ Acyclic (1→2→3→5, 4 parallel). Prereqs of Task 5 stated. |
| 4 | Key Links / Wiring | ❌ Deleting hermes.cjs (Task 2) breaks test-hermes-workflow.sh; shim RUNTIME=invalid behavior breaks test-hermes-dispatch.sh; opencode.sh dropped `runtime` field breaks its test 3 |
| 5 | Scope Sanity | ⚠️ 5 tasks in one plan (>3 target) — suggest splitting verification into a 2nd plan/wave |
| 6 | Success-Criteria Traceability | ❌ "現有測試全數通過" has no covering task (B4); opencode.sh SC implicit |
| 7 | Locked Decision Compliance | ❌ ADR (DECIDED) + ROADMAP 18.5 include the two .md doc updates; plan defers them (B1). D5 unresolved |
| 8 | Scope Reduction Detection | ❌ "Phase 19: Documentation" deferral of in-scope 18.5 items = BLOCKER (B1) |
| 9 | Verification Plan Quality | ⚠️ No task runs existing suites; Task 5 bypasses shim; mitigation contradicts removed idle watcher (W4) |
| 10 | Fact-check load-bearing claims | ❌ "opencode.sh restored from e0985d6" is false (e0985d6 never contained the file); Task 3 `create_shim`/`INSTALL_BIN`/`REPO_ROOT` don't exist in install.sh (W1, W2) |

## 4. Issues

### Blockers

**B1 — [scope-reduction / locked-decision] Docs (ROADMAP 18.5) deferred to non-existent Phase 19**
`18-01-PLAN.md` "Next Phase (19): Documentation" pushes GSD-DISPATCH-QUICK-GUIDE.md and DEVELOPMENT-WORKFLOW.md out of scope. ROADMAP 18.5 lists them as Phase 18 work; 17-DISPATCH-REFACTOR-DECISION.md (status DECIDED) "影響範圍" includes both files; 17-REFACTOR-ANALYSIS.md §7 step 7 includes them. No Phase 19 exists anywhere in ROADMAP. CONTEXT.md D5 is still OPEN and is absent from the plan's "Decisions (confirmed)" list — the plan silently chose Option B.
`fix_hint`: Add a task covering both `.md` updates (or explicitly resolve D5 = Option A and state the resolution in the plan); remove the "Phase 19: Documentation" deferral.

**B2 — [regression] Task 2 deletes `hermes.cjs`, breaking `tests/test-hermes-workflow.sh` (11 assertions)**
The test suite (committed in Phase 17) invokes `node "$REPO_ROOT/scripts/dispatch/hermes.cjs" workflow ...` (lines 15, 99-273). Deleting the file breaks all 11 assertions, violating ROADMAP SC "現有測試全數通過". It also silently removes Phase 17's workflow/DAG/machines engine (a distinct deliverable, not just the adapter). REFACTOR-ANALYSIS §5 recommended "保留但不使用" precisely to avoid this.
`fix_hint`: Add a task deciding the workflow-engine fate: migrate its tests to the bash path, archive hermes.cjs (Option B) until a bash replacement exists, or explicitly retire the engine with rationale. Task 2 acceptance must include "all existing suites still PASS".

**B3 — [regression] `tests/test-hermes-dispatch.sh` (3 assertions) unhandled by the plan; all 3 break under the split**
- Test 1 needs the new hermes.sh manifest to contain `"runtime": "hermes"` + real `runtime_session_id`; Task 1 never specifies the manifest field contract.
- Test 2 (`RUNTIME=invalid` must exit ≠0) fails: the shim's `opencode|*` fallback routes invalid RUNTIME into opencode.sh → exit 0.
- Test 3 (`"runtime": "opencode"` in opencode manifest) fails: gsd-dispatch-opencode.sh writes NO `runtime` field (verified — grep 0 hits).
`fix_hint`: Add a task to update test-hermes-dispatch.sh for the new architecture (shim RUNTIME validation, opencode manifest runtime field, hermes manifest contract), or explicitly retire it.

**B4 — [success-criteria traceability] "現有測試全數通過" has no covering task; test-gsd-dispatch-finalize.sh omitted**
No task in 18-01 runs `tests/test-gsd-dispatch.sh` or `tests/test-gsd-dispatch-finalize.sh`. ROADMAP 18.4 and REFACTOR-ANALYSIS §6 both explicitly name test-gsd-dispatch-finalize.sh; the plan's Success Criteria only mention test-gsd-dispatch.sh 58/58. A finalize regression would go undetected.
`fix_hint`: Add an explicit verification task/step: `bash tests/test-gsd-dispatch.sh && bash tests/test-gsd-dispatch-finalize.sh && bash tests/test-hermes-dispatch.sh && bash tests/test-hermes-workflow.sh` with a PASS gate (after B2/B3 are resolved).

### Warnings

**W1 — [fact-check] Provenance claim "已從 git history e0985d6 復原" is false**
Verified: `e0985d6` touches only DEVELOPMENT-WORKFLOW.md, scripts/gsd-dispatch.sh, tests/test-dispatch-config-block.sh. `scripts/gsd-dispatch-opencode.sh` is a new untracked file derived from the pre-split gsd-dispatch.sh. Same false claim appears in PROJECT.md (L181).
`fix_hint`: Correct the provenance ("derived from gsd-dispatch.sh, hermes branches removed; new file") to avoid misleading future revert/audit work.

**W2 — [fact-check / task completeness] Task 3 snippet uses non-existent install.sh helpers**
`create_shim "$INSTALL_BIN/$cmd" "$REPO_ROOT/scripts/$cmd.sh"` — install.sh has no `create_shim`, no `INSTALL_BIN`/`REPO_ROOT`; it installs via `cat > "$BIN_DIR/<cmd>" << 'EOF'` wrappers that `exec "$GSD_ADDON_HOME/scripts/<script>"`. Also install.sh already ships a `gsd-dispatch-hermes` wrapper (L228-245) exec'ing `RUNTIME=hermes MODE=execute gsd-dispatch.sh`; the plan doesn't specify updating it to call gsd-dispatch-hermes.sh.
`fix_hint`: Rewrite Task 3 against install.sh's actual structure; explicitly update the existing gsd-dispatch-hermes wrapper; keep BIN_DIR/GSD_ADDON_HOME semantics.

**W3 — [locked constraint] hermes.sh manifest contract unspecified; mitigation is self-defeating**
Risk table says "Manifest schema 不兼容 finalize → 使用 gsd-dispatch-opencode 的邏輯（已驗證）", but that logic omits `runtime`/`runtime_session_id` — the exact fields finalize.sh reads for hermes (`manifest.get("runtime","opencode")`, `runtime_session_id or opencode_session_id`). Following the mitigation as written would label hermes events as runtime=opencode.
`fix_hint`: Explicitly require in Task 1 that hermes.sh manifest start/end include `runtime: hermes` and `runtime_session_id` (Phase 17 schema); decide whether opencode.sh retains a `runtime: opencode` field.

**W4 — [internal consistency] Task 5 mitigation cites DISPATCH_IDLE_TIMEOUT but hermes.sh has no idle watcher**
Task 1/ROADMAP 18.1 remove the idle watcher; Task 5 "Timeout" mitigation says "改用 DISPATCH_IDLE_TIMEOUT=1800" — meaningless without a watcher.
`fix_hint`: hermes.sh keeps only the hard timeout; reword mitigation to `TIMEOUT_HARD`.

**W5 — [scope sanity] 5 tasks in a single plan (>3 target)**
Tasks 1-5 in one wave; Task 5 is a runtime-heavy verification distinct from code/test work.
`fix_hint`: Split into two plans/waves (e.g., A: Tasks 1-3 code; B: Tasks 4-5 test+verify), or merge Task 2 into Task 3.

**W6 — [verification gap] Shim path never exercised end-to-end**
Task 3 only checks `--version`/`--help`; Task 5 calls `gsd-dispatch-hermes.sh` directly, so the plan's own SC `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0` (shim routing) is unverified.
`fix_hint`: Task 5 should also run through the shim (`RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18`); Task 3 should smoke-test a real MODE (e.g., `MODE=plan --dry-run`).

### Info

**I1 —** `~/.hermes/scripts/hermes-check` is 88 lines, not 89 (ROADMAP/ADR/plan all say 89). Correct the number or drop precision.

**I2 —** CONTEXT.md D5 remains OPEN; the plan silently picks Option B (docs → separate phase) without recording the decision. (Subsumed by B1.)

**I3 —** PROJECT.md is stale: D1-D6 still marked "待決策" while the plan treats D1/D2/D3/D4/D6 as confirmed; "Phase 18" progress table inconsistent with the working tree (opencode.sh untracked, shim already converted). Update in this phase's doc pass.

## 5. Recommendation

**REVISE REQUIRED.** The plan's architecture is sound and consistent with 17-REFACTOR-ANALYSIS, and the pre-built opencode.sh + shim are verified clean. But the plan as written guarantees regressions: Task 2 breaks `test-hermes-workflow.sh`, the shim + opencode.sh manifest changes break `test-hermes-dispatch.sh`, the ROADMAP's "現有測試全數通過" has no covering task, and 18.5's documentation is silently deferred to a phase that does not exist. 4 blockers must be resolved before execution; none require abandoning the approach.

## Issues
- dimension: scope-reduction
  severity: BLOCKER
  finding: ROADMAP 18.5 doc updates (GSD-DISPATCH-QUICK-GUIDE.md, DEVELOPMENT-WORKFLOW.md) deferred to non-existent "Phase 19"; D5 unresolved in plan
  affected_field: 18-01-PLAN.md / Next Phase (19) + Success Criteria
  suggested_fix: Add a doc task in-phase (resolve D5 = Option A) covering both .md files; remove Phase 19 deferral
- dimension: requirement-coverage
  severity: BLOCKER
  finding: Task 2 deletes hermes.cjs which test-hermes-workflow.sh depends on (11 assertions); silently removes Phase 17 workflow engine
  affected_field: 18-01-PLAN.md / Task 2
  suggested_fix: Migrate/archive workflow-engine tests or keep hermes.cjs until bash replacement exists; Task 2 acceptance must require all existing suites PASS
- dimension: requirement-coverage
  severity: BLOCKER
  finding: test-hermes-dispatch.sh unhandled; shim RUNTIME=invalid no longer rejected, opencode.sh manifest lacks runtime field, hermes manifest contract unspecified — all 3 assertions break
  affected_field: 18-01-PLAN.md / Tasks 1-3, Files Modified table
  suggested_fix: Add task updating test-hermes-dispatch.sh (shim RUNTIME validation + manifest runtime/runtime_session_id contract) or explicitly retire it
- dimension: success-criteria-traceability
  severity: BLOCKER
  finding: No task runs existing suites (test-gsd-dispatch.sh, test-gsd-dispatch-finalize.sh); "現有測試全數通過" has no covering task
  affected_field: 18-01-PLAN.md / Task Breakdown + Success Definition
  suggested_fix: Add explicit verification task running all suites with PASS gate
- dimension: fact-check
  severity: WARNING
  finding: Claim "opencode.sh restored from git history e0985d6" is false (file not in that commit); also repeated in PROJECT.md
  affected_field: 18-01-PLAN.md / Goal, Task 3, Commits, Files Modified
  suggested_fix: Correct provenance to "new file derived from pre-split gsd-dispatch.sh"
- dimension: task-completeness
  severity: WARNING
  finding: Task 3 snippet uses create_shim/INSTALL_BIN/REPO_ROOT which do not exist in install.sh; existing gsd-dispatch-hermes wrapper (L228-245) unaddressed
  affected_field: 18-01-PLAN.md / Task 3 Implementation
  suggested_fix: Rewrite snippet to install.sh's actual BIN_DIR heredoc structure; update existing hermes wrapper
- dimension: locked-decision-compliance
  severity: WARNING
  finding: hermes.sh manifest field contract unspecified; mitigation "use opencode logic" omits runtime/runtime_session_id fields finalize.sh requires for hermes
  affected_field: 18-01-PLAN.md / Task 1 + Risks
  suggested_fix: Require runtime=hermes + runtime_session_id in hermes.sh manifest (Phase 17 schema)
- dimension: verification-plan-quality
  severity: WARNING
  finding: Task 5 mitigation references DISPATCH_IDLE_TIMEOUT while Task 1 removes the idle watcher from hermes.sh
  affected_field: 18-01-PLAN.md / Task 5 Potential Issues
  suggested_fix: Use TIMEOUT_HARD only; clarify no idle watcher in hermes.sh
- dimension: scope-sanity
  severity: WARNING
  finding: 5 tasks in one plan exceeds 2-3 target
  affected_field: 18-01-PLAN.md / Task Breakdown
  suggested_fix: Split verification (Task 5) into second plan/wave, or merge Task 2 into Task 3
- dimension: verification-plan-quality
  severity: WARNING
  finding: Shim routing path never exercised; Task 5 calls hermes.sh directly, plan SC "RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18" unverified
  affected_field: 18-01-PLAN.md / Task 5 + Success Criteria
  suggested_fix: Task 5 run via shim; Task 3 smoke-test a real MODE with --dry-run
- dimension: fact-check
  severity: INFO
  finding: hermes-check is 88 lines, not 89
  affected_field: 18-01-PLAN.md / Task 1 參考基線
  suggested_fix: Correct the line count
- dimension: locked-decision-compliance
  severity: INFO
  finding: CONTEXT.md D5 remains OPEN; plan silently chose Option B without recording it
  affected_field: 18-CONTEXT.md / Open Questions + 18-01-PLAN.md
  suggested_fix: Record D5 resolution in the plan/context
- dimension: documentation
  severity: INFO
  finding: PROJECT.md stale (D1-D6 "待決策", Phase 18 status inconsistent with working tree)
  affected_field: .planning/PROJECT.md
  suggested_fix: Update in this phase's doc pass