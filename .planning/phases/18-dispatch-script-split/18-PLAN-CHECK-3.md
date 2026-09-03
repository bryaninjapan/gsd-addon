---
status: issues_found
blockers: 1
warnings: 2
info: 5
iteration: 3
max_iterations: 3
---

# Phase 18 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-04
**Phase**: 18 — Dispatch Script Split
**Plan(s) verified**: `18-01-PLAN.md` (single plan, Wave 1: Code)
**Status**: ISSUES FOUND — 1 blocker(s), 2 warning(s), 5 info

Verified against: ROADMAP.md Phase 18 section (ground truth), 18-CONTEXT.md (D1-D6 + locked constraints), PROJECT.md, 17-DISPATCH-REFACTOR-DECISION.md, 17-REFACTOR-ANALYSIS.md (spec baseline), and the actual source tree — `scripts/gsd-dispatch.sh` (15-line shim, in tree), `scripts/gsd-dispatch-opencode.sh` (905 lines, 0 hermes/telegram refs), `scripts/dispatch/hermes.cjs` (597 lines; telegram at L406-407, dispatch call at L399), `install.sh` (BIN_DIR/GSD_ADDON_HOME at L16-17, existing `gsd-dispatch-hermes` wrapper at L228-245), `tests/test-hermes-workflow.sh` (HERMES_CJS at L15), `tests/test-hermes-dispatch.sh` (3 tests, expects RUNTIME=invalid rejection + `runtime: opencode` manifest), `~/.hermes/config.yaml` (top-level `model:` at L1), `~/.hermes/scripts/hermes-check` (88 lines).

Iteration 2 found 1 blocker (workflow-suite wiring), 6 warnings, 5 info. Iteration 3 (revised plan) closes B1, W2, W5, W6, I1, I2, I5. One new blocker (Task 5 deferral) and two residual warnings remain.

## 1. Coverage Summary

| ROADMAP Task | Plan Task(s) | Coverage | Notes |
|---|---|---|---|
| 18.1 gsd-dispatch-hermes.sh | Task 1 | ✅ | Pure bash, direct `hermes chat`, model from `~/.hermes/config.yaml`, session capture (RESULT grep + agent.log fallback), no idle watcher/heartbeat/Node. Manifest contract (`runtime`/`runtime_session_id`) + exit-code contract (124/125 N/A) now specified. Telegram baseline corrected to `scripts/dispatch/archive/hermes.cjs`. |
| 18.2 gsd-dispatch-opencode.sh | Pre-built + Task 6b | ✅ | File in tree (905 lines, 0 hermes refs, `--help`/usage present). 58/58 suite claims consistent with iteration-2 measured run. Manifest runtime-field omission now documented as intentional (W5 resolved). |
| 18.3 gsd-dispatch.sh shim | Pre-built + Task 6b | ✅ | 15-line shim already in tree (`hermes`→hermes.sh, `opencode|*`→opencode.sh). 6b routing checks added (weak — W2). install.sh `gsd-dispatch` wrapper kept intact (W1 resolved). |
| 18.4 測試與驗證 | Tasks 4, 6b | ⚠️ | opencode (58), finalize (12), new hermes suite (≥12), workflow suite (11, un-commented in 6b — iteration-2 B1 resolved). **Sub-item 「真實 hermes dispatch 驗證（不再 exit 125）」deferred to Phase 19 → BLOCKER (B1-new).** |
| 18.5 文件更新 | Tasks 3 + 6a | ✅ | install.sh (Task 3), GSD-DISPATCH-QUICK-GUIDE.md + DEVELOPMENT-WORKFLOW.md (Task 6a) all in-phase. |

## 2. Success Criteria Traceability

| Success Criterion (ROADMAP / plan) | Delivering Task(s) | Verdict |
|---|---|---|
| `gsd-dispatch-opencode.sh` 可獨立運行（不含任何 hermes 邏輯） | Pre-built + Task 6b | ✅ Grep-verified 0 hermes refs; 905 ≤ 950-line target |
| `gsd-dispatch-hermes.sh` 可獨立運行（不含 idle watcher、heartbeat、Node.js） | Task 1 + Task 4 | ✅ |
| `gsd-dispatch.sh` shim 向下兼容（現有命令零改動） | Pre-built + Task 6b | ✅ Shim routes both runtimes; opencode 58/58; install.sh `gsd-dispatch` wrapper untouched |
| 現有測試全數通過 | Task 6b | ✅ 58 + 12 + 11 (workflow, after Task 2.2 path fix) + ≥10/≥12 new; `test-hermes-dispatch.sh` retired (DEPRECATED) |
| **真實 hermes dispatch 成功（不再 exit 125）** | **None — deferred to Phase 19** | ❌ **BLOCKER** |
| Plan's own: `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18` → exit 0 | None (Task 5 deferred; 6b only `--help`) | ❌ **BLOCKER** |
| `tests/test-gsd-dispatch-hermes.sh` ≥10 assertions | Task 4 (≥12) | ✅ |
| `tests/test-hermes-workflow.sh` 11/11 PASS | Task 2.2 (path) + Task 1 (hermes.sh) + Task 6b (run) | ✅ Now wired (iteration-2 B1 resolved) |
| `test-hermes-dispatch.sh` DEPRECATED | Task 6b.2 (concrete sed step) | ✅ |
| Code-quality line counts (opencode ≤950, hermes ≤250, shim ≤15) | Task 1/3 + implicit | ✅ opencode 905, shim 15, hermes TBD |

## 3. Dimension Results

| # | Dimension | Result |
|---|---|---|
| 1 | Requirement Coverage | ⚠️ All 5 ROADMAP tasks covered except the 18.4 real-dispatch sub-item (deferred) |
| 2 | Task Completeness | ✅ Tasks have concrete files, actions, verify + acceptance; Task 3 has the duplicate-wrapper gap (W1) |
| 3 | Dependency Correctness | ✅ Acyclic (1→2.1→2.2→3→6b; 4/6a parallel); workflow suite implicitly needs Task 1, transitively satisfied |
| 4 | Key Links / Wiring | ⚠️ Workflow suite wired (B1 resolved); shim real-MODE verify criterion unwired (B1-new) |
| 5 | Scope Sanity | ⚠️ 6 implementation units in one plan (>3 target) but each small; Task 5 deferral halves the concern |
| 6 | Success-Criteria Traceability | ❌ ROADMAP "真實 hermes dispatch 成功" + plan's own `RUNTIME=hermes MODE=verify` criterion have zero covering task — BLOCKER |
| 7 | Locked Decision Compliance | ⚠️ D6 confirmed ("真實 dispatch（exit 0）") then contradicted by deferral; D1-D4 followed |
| 8 | Scope Reduction Detection | ❌ Task 5 deferral is hedging on an explicit success criterion — BLOCKER per rules |
| 9 | Verification Plan Quality | ⚠️ 6b runs all suites incl. workflow; shim check is `--help`-grep only (W2), no real-MODE smoke test |
| 10 | Fact-check load-bearing claims | ✅ All verified against source (shim 15 lines, opencode.sh 905/0-refs/--help, install.sh L228-245 duplicate, workflow L15 path, hermes.cjs L399+L406, config.yaml `model:`, hermes-check 88 lines, finalize runtime default). Shim line count "12" vs actual 15 (INFO). |

## 4. Issues

### Blockers

**B1 — [success-criteria-traceability / scope-reduction / locked-decision-compliance] Task 5 (真實 hermes dispatch 驗證) is deferred to Phase 19 while ROADMAP's success criterion and the plan's own success criterion remain in Phase 18 scope — the criterion has zero covering task**
- **Ground truth (ROADMAP 18.4 + SC)**: 「真實 hermes dispatch 驗證（不再 exit 125）」is an explicit Phase 18 task AND success criterion: `真實 hermes dispatch 成功（不再 exit 125）`.
- **Plan self-contradiction**: Scope Note defers Task 5 to Phase 19 ("Task 6b 已涵蓋整合驗證"), but (a) the Success Criteria "Functional (Tasks 1-5)" block still lists `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0` as an in-phase criterion; (b) the Decisions section still confirms "**D6**: hermes 驗證 → 真實 dispatch（exit 0）"; (c) Commit Strategy Commit 3 is titled "Real dispatch verification" as a Phase 18 commit; (d) the Risks table still contains a "hermes rate limit 導致 Task 5 失敗" row. 6b exercises only `--help` routing, never a real `MODE=verify` through the shim.
- **Impact**: If executed as written, Phase 18 "completes" without ever proving `hermes chat` → exit 0 / real manifest / no exit-125, which is the stated Phase-18 goal from Phase 17's root-cause decision. The plan is internally inconsistent (SC claims a deliverable its own tasks never produce).
- fix_hint: Pick one and make the plan self-consistent: **(a)** restore Task 5 (real hermes dispatch verify, `RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18`, expect exit 0 + real `runtime_session_id`) into Phase 18 — this is what ROADMAP's SC and D6 require; or **(b)** formally move the criterion out of Phase 18 scope by amending ROADMAP Phase 18 SC + 18-CONTEXT D6 to "deferred to Phase 19" **and** delete/annotate the unwired SC bullet (Functional #4), remove Commit 3, and strip the Task-5 risk row so the plan no longer claims a deliverable it defers. Option (a) is preferred since ROADMAP + D6 are locked ground truth and Task 4's session-capture assertions only mock it.

### Warnings

**W1 — [fact-check / task-completeness] Task 3 appends a second `$BIN_DIR/gsd-dispatch-hermes` wrapper, but install.sh L228-245 already ships one — the new block is dead code and the acceptance is unmet as written**
- install.sh already creates `gsd-dispatch-hermes` (L228-245): checks `gsd-dispatch.sh`, then `exec env RUNTIME=hermes MODE=execute .../gsd-dispatch.sh "$@"` (hardcoded MODE=execute, routes via shim).
- The plan's Task 3 snippet writes the same file path; its stated insertion point ("於 echo ✓ gsd-dispatch command installed 後", i.e. after install.sh L152) precedes the existing block, so the existing block **overwrites** the plan's snippet. The new `gsd-dispatch-hermes` wrapper is never active.
- The plan's acceptance 「三個命令都能轉發到正確的 `scripts/gsd-dispatch-*.sh`」fails for hermes as written: the surviving wrapper routes to `scripts/gsd-dispatch.sh` (shim), not `gsd-dispatch-hermes.sh`.
- fix_hint: In Task 3, explicitly **replace/update the existing L228-245 `gsd-dispatch-hermes` block** so it `exec`s `scripts/gsd-dispatch-hermes.sh` directly and drops the hardcoded `MODE=execute` (arg passthrough) — do not append a duplicate. State the L228-245 replacement in the implementation snippet and verify only one `cat > "$BIN_DIR/gsd-dispatch-hermes"` remains.

**W2 — [verification-plan-quality] Task 6b's shim routing check greps `--help` output, but hermes.sh's `--help` behavior is unspecified in Task 1 and the grep proves nothing**
- Task 1's param parsing lists PHASE/MODE/VARIANT/MODEL override — no `--help`/usage branch. `RUNTIME=hermes ./scripts/gsd-dispatch.sh --help` would exec hermes.sh with `--help` as a positional arg (likely treated as a phase → error/usage output). The `grep -q "hermes"` would then match the script name in any usage/error text — a spuriously-passing, non-proof check.
- This is now the **only** end-to-end shim exercise in Phase 18 (Task 5 deferred), so it must actually prove routing.
- fix_hint: (a) Add an explicit `--help`/usage branch to hermes.sh in Task 1; and (b) strengthen the 6b shim check to a real MODE with dry-run: `RUNTIME=hermes MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run` (expect exit 0), keeping the `--help` grep only as a secondary assertion.

### Info

**I1 —** The plan's Task 1 correctly states hermes-check is **88** lines (verified: `wc -l` = 88), but the cited spec baseline `17-REFACTOR-ANALYSIS.md` L18 and ROADMAP 18.1 still say 「89 行」. Update the source docs so the plan's corrected number is not reverted by future readers.

**I2 —** Files Modified table lists `scripts/gsd-dispatch.sh` as 「✅ 改為 shim | 12」; the actual shim in the tree is **15** lines (set -euo pipefail + RUNTIME default + case). Cosmetic count drift.

**I3 —** The new shim's `opencode|*` fallback silently accepts any RUNTIME value (incl. typos) as opencode; Phase 17's `RUNTIME=invalid` rejection is dropped. Task 6a's QUICK-GUIDE bullets don't document this fallback design. Recommend one line in the Hermes section: "RUNTIME values other than hermes/opencode fall back to opencode by design."

**I4 —** 18-CONTEXT.md D5 remains OPEN in the file; the plan resolves it implicitly (Option A — in-phase docs via Task 6a), and D6's wording in the Decisions line now contradicts the Task-5 deferral. Record D5 = Option A and align D6 with whichever fate B1 chooses.

**I5 —** `test-hermes-dispatch.sh` test 3 expects `"runtime": "opencode"` in the opencode manifest, which opencode.sh intentionally omits (Task 1 manifest contract) — so its retirement (6b.2) is the correct fate. The DEPRECATED header could note the manifest-schema change as the reason for extra clarity.

## 5. Recommendation

**REVISE REQUIRED (1 blocker).** Iteration 2's blocker (workflow-suite wiring) is fully resolved: Task 2.2 repairs the `HERMES_CJS` path, Task 6b runs the suite un-commented, and SC now states 11/11 with the Task 2.2 dependency. All iteration-2 warnings except W1/W3 were also fixed (telegram baseline → hermes.cjs, manifest runtime-field note, DEPRECATED sed steps, exit-code contract, 88 lines, finalize 12/12).

The blocker that remains is new and architectural: **Task 5 deferral** — the plan confirms locked decision D6 ("真實 dispatch（exit 0）"), lists `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0` as an in-phase functional SC, keeps Commit 3 ("Real dispatch verification") and a Task-5 risk row, yet defers the only task that delivers it to Phase 19. The plan must either restore Task 5 into Phase 18 or formally move the criterion out of scope (amend ROADMAP + D6) and purge the contradictory SC bullet/commit/risk references. W1 (duplicate `gsd-dispatch-hermes` wrapper) and W2 (`--help`-only shim check) are one-line fixes. Because this is iteration 3 (max) and a blocker remains, the plan requires revision before execution.

## Issues
- dimension: success-criteria-traceability
  severity: BLOCKER
  finding: Task 5 (真實 hermes dispatch 驗證) deferred to Phase 19, yet ROADMAP SC "真實 hermes dispatch 成功（不再 exit 125）" and the plan's own SC "RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0" remain in-phase criteria with zero covering task; Decisions line still confirms "D6: hermes 驗證 → 真實 dispatch（exit 0）"; Commit 3 ("Real dispatch verification") and a Task-5 risk row contradict the deferral; 6b exercises only --help routing
  affected_field: 18-01-PLAN.md / Scope Note, Success Criteria (Functional Tasks 1-5), Decisions, Commits Strategy, Risks
  suggested_fix: Either (a) restore Task 5 (RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18 → exit 0 + real runtime_session_id) into Phase 18 per ROADMAP SC and locked D6, or (b) amend ROADMAP Phase 18 SC + 18-CONTEXT D6 to defer the criterion to Phase 19 AND remove/annotate the unwired SC bullet, Commit 3, and the Task-5 risk row so the plan no longer claims a deferred deliverable
- dimension: fact-check
  severity: WARNING
  finding: Task 3 appends a second $BIN_DIR/gsd-dispatch-hermes wrapper but install.sh L228-245 already ships one (shim route, hardcoded MODE=execute); insertion point (after L152) precedes the existing block which overwrites the new snippet, so the plan's hermes wrapper is dead and the acceptance "三個命令都能轉發到正確的 scripts/gsd-dispatch-*.sh" fails as written
  affected_field: 18-01-PLAN.md / Task 3 Implementation + Acceptance
  suggested_fix: Replace/update the existing install.sh L228-245 gsd-dispatch-hermes block to exec scripts/gsd-dispatch-hermes.sh directly (drop hardcoded MODE=execute, pass args through) instead of appending a duplicate; ensure only one cat > "$BIN_DIR/gsd-dispatch-hermes" remains
- dimension: verification-plan-quality
  severity: WARNING
  finding: Task 6b shim routing check greps --help output, but Task 1's hermes.sh param parsing has no --help branch so hermes.sh --help would error and the grep would match the script name spuriously; with Task 5 deferred this is the only shim end-to-end exercise and it proves nothing
  affected_field: 18-01-PLAN.md / Task 6b Shim 路由驗證 + Task 1 參數解析
  suggested_fix: Add an explicit --help/usage branch to hermes.sh in Task 1, and strengthen the 6b shim check to a real MODE: RUNTIME=hermes MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run (expect exit 0), keeping --help grep as secondary
- dimension: fact-check
  severity: INFO
  finding: Plan correctly corrects hermes-check to 88 lines, but cited spec baseline 17-REFACTOR-ANALYSIS.md L18 and ROADMAP 18.1 still say 89 行
  affected_field: 18-01-PLAN.md / Task 1 參考基線 + source docs
  suggested_fix: Update REFACTOR-ANALYSIS.md and ROADMAP to 88 行
- dimension: fact-check
  severity: INFO
  finding: Files Modified lists shim as 12 lines; actual scripts/gsd-dispatch.sh is 15 lines
  affected_field: 18-01-PLAN.md / Files Modified
  suggested_fix: Correct the line count to 15
- dimension: locked-decision-compliance
  severity: INFO
  finding: New shim opencode|* silently accepts any RUNTIME (incl. typos) as opencode, dropping Phase 17's RUNTIME=invalid rejection; Task 6a QUICK-GUIDE bullets don't document this fallback
  affected_field: 18-01-PLAN.md / Task 6a
  suggested_fix: Add one line to the Hermes section: non-hermes/opencode RUNTIME falls back to opencode by design
- dimension: locked-decision-compliance
  severity: INFO
  finding: CONTEXT.md D5 remains OPEN (plan resolves Option A implicitly via Task 6a); D6 wording now contradicts the Task-5 deferral
  affected_field: 18-CONTEXT.md + 18-01-PLAN.md Decisions
  suggested_fix: Record D5 = Option A and align D6 wording with the fate chosen for B1
- dimension: task-completeness
  severity: INFO
  finding: test-hermes-dispatch.sh test 3 expects "runtime": "opencode" in the opencode manifest which opencode.sh intentionally omits; retirement via 6b.2 is the correct fate
  affected_field: 18-01-PLAN.md / Task 6b.2
  suggested_fix: Optionally note the manifest-schema change in the DEPRECATED header