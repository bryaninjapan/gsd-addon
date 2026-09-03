---
status: issues_found
blockers: 1
warnings: 2
info: 6
iteration: 4
max_iterations: 3
---

# Phase 18 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-04
**Phase**: 18 — Dispatch Script Split
**Plan(s) verified**: `18-01-PLAN.md` (single plan, Wave 1: Code)
**Status**: ISSUES FOUND — 1 blocker(s), 2 warning(s), 6 info

Verified against: ROADMAP.md Phase 18 section (ground truth), 18-CONTEXT.md (D1-D6), PROJECT.md, 17-DISPATCH-REFACTOR-DECISION.md, 17-REFACTOR-ANALYSIS.md, and the actual source tree — `scripts/gsd-dispatch.sh` (15-line shim, `hermes`→hermes.sh / `opencode|*`→opencode.sh), `scripts/gsd-dispatch-opencode.sh` (905 lines, 0 hermes/telegram refs, `--help` at L375, usage at L354), `scripts/dispatch/hermes.cjs` (597 lines, still at L5 of tree, NOT yet archived), `install.sh` (BIN_DIR/GSD_ADDON_HOME at L16-17; existing `gsd-dispatch-hermes` wrapper at L228-245 routing via shim with hardcoded `MODE=execute`), `tests/test-hermes-workflow.sh` (HERMES_CJS at L15 → `scripts/dispatch/hermes.cjs`), `tests/test-hermes-dispatch.sh` (3 tests: hermes manifest fields, RUNTIME=invalid rejection, opencode `runtime: opencode` expectation), `tests/test-gsd-dispatch.sh` (L16 seam `_IMPL_SCRIPT` → opencode.sh, 50 `pass "…"` call sites, runtime-measured 58 in prior iterations), `tests/test-gsd-dispatch-finalize.sh` (13 `pass "…"` call sites), `tests/test-hermes-workflow.sh` (11 `pass "…"` call sites), `~/.hermes/config.yaml` (top-level `model:` → `default: agnes-2.5-flash`), `~/.hermes/scripts/hermes-check` (88 lines), git `e0985d6` (Phase-11 finalize commit; its `scripts/gsd-dispatch.sh` contains 0 hermes refs → substantively the clean opencode baseline the plan cites).

Iteration 3 found 1 blocker (Task 5 deferral) + 2 warnings. The revised plan (07:01) fixed W1 (install.sh duplicate `gsd-dispatch-hermes` wrapper — Task 3 now adds only `gsd-dispatch-opencode`, explicitly keeping L228-245 untouched) and partially addressed the blocker (removed the unwired `RUNTIME=hermes MODE=verify → exit 0` bullet from the plan's own Functional SC list; asserted D6 "LOCKED → defer" in the Decisions section). **However the blocker is NOT resolved**: ROADMAP's Phase 18 task 18.4 and success criterion "真實 hermes dispatch 成功（不再 exit 125）" remain in-phase, unchecked ground truth, and 18-CONTEXT.md D6 carries no CHOSEN mark — the deferral is asserted by the plan, not locked by user decision. Commit 3 ("Real dispatch verification … Closes: Phase 18") and the Task-5 risk row still contradict the Scope-Note deferral.

## 1. Coverage Summary

| ROADMAP Task | Plan Task(s) | Coverage | Notes |
|---|---|---|---|
| 18.1 gsd-dispatch-hermes.sh | Task 1 | ✅ | Pure bash, direct `hermes chat`, model from `~/.hermes/config.yaml`, session capture (RESULT grep + `agent.log` fallback), no idle watcher/heartbeat/Node. Exit-code contract (0 success; 124/125 N/A for hermes) + manifest contract (`runtime`, `runtime_session_id`) specified. Baseline corrected to 88-line hermes-check. |
| 18.2 gsd-dispatch-opencode.sh | Pre-built + Task 6b | ✅ | File in tree (905 lines, 0 hermes refs, `--help` present). e0985d6 attribution substantively verified. 58/58 suite claim consistent with prior measured run; plan's Files-Modified note about seam path (+2) matches L16 `_IMPL_SCRIPT`. |
| 18.3 gsd-dispatch.sh shim | Pre-built + Task 6b | ✅ | 15-line shim in tree routes both runtimes; install.sh `gsd-dispatch` wrapper kept intact (W1 resolved). Shim routing *verification method* still TBD (W1-new). |
| 18.4 測試與驗證 | Tasks 4, 6b | ⚠️ | opencode (58), finalize (12), new hermes suite (≥10), workflow (11, via Task 2.2 path fix) all wired. **Sub-item 「真實 hermes dispatch 驗證（不再 exit 125）」deferred to Phase 19 → BLOCKER (unresolved from iteration 3).** |
| 18.5 文件更新 | Tasks 3 + 6a | ✅ | install.sh (Task 3), GSD-DISPATCH-QUICK-GUIDE.md + DEVELOPMENT-WORKFLOW.md (Task 6a) in-phase. |

## 2. Success Criteria Traceability

| Success Criterion (ROADMAP / plan) | Delivering Task(s) | Verdict |
|---|---|---|
| `gsd-dispatch-opencode.sh` 可獨立運行（不含任何 hermes 邏輯） | Pre-built + Task 6b | ✅ Grep-verified 0 hermes refs; 905 ≤ 950 target |
| `gsd-dispatch-hermes.sh` 可獨立運行（不含 idle watcher、heartbeat、Node.js） | Task 1 + Task 4 | ✅ |
| `gsd-dispatch.sh` shim 向下兼容（現有命令零改動） | Pre-built + Task 6b | ⚠️ Shim routes both runtimes and opencode 58/58 covers the opencode path, but the hermes-route end-to-end check is TBD (W1) |
| 現有測試全數通過 | Task 6b | ✅ 58 + 12 + 11 (workflow) + ≥10/≥12 (new); `test-hermes-dispatch.sh` retired via 6b.2 |
| **真實 hermes dispatch 成功（不再 exit 125）** | **None — deferred to Phase 19** | ❌ **BLOCKER** |
| Plan's own: `scripts/dispatch/archive/hermes.cjs` 存在 + workflow 11/11 | Tasks 2.1 + 2.2 + 6b | ✅ |
| `tests/test-gsd-dispatch-hermes.sh` ≥10 assertions | Task 4 (≥12 planned) | ✅ |
| `test-hermes-dispatch.sh` DEPRECATED | Task 6b.2 (concrete sed step) | ✅ |
| Docs (QUICK-GUIDE Hermes 章節, DEVELOPMENT-WORKFLOW 正確腳本) | Task 6a | ✅ |
| Code-quality line counts (opencode ≤950, hermes ≤250, shim ≤15) | Task 1/3 | ✅ opencode 905, shim 15, hermes TBD |

## 3. Dimension Results

| # | Dimension | Result |
|---|---|---|
| 1 | Requirement Coverage | ⚠️ All 5 ROADMAP tasks covered except 18.4's real-dispatch sub-item (deferred, uncovered) |
| 2 | Task Completeness | ⚠️ Tasks have concrete files/actions/acceptance; 6b's shim-routing verify step is TBD (W1) |
| 3 | Dependency Correctness | ✅ Acyclic (1→2.1→2.2→3→6b; 4/6a parallel); Task 2.2 sed matches actual L15 content |
| 4 | Key Links / Wiring | ❌ ROADMAP's real-dispatch criterion has zero covering task; plan's own Commit 3 claims it while tasks defer it |
| 5 | Scope Sanity | ⚠️ 6 implementation units (>3 target) in one plan, but each small and the split rationale is documented (I6) |
| 6 | Success-Criteria Traceability | ❌ ROADMAP SC "真實 hermes dispatch 成功（不再 exit 125）" has no covering task — BLOCKER |
| 7 | Locked Decision Compliance | ❌ Deferral conflicts with ROADMAP ground truth and CONTEXT D6 is not marked CHOSEN; D1-D4 followed |
| 8 | Scope Reduction Detection | ❌ Task 5 deferral is hedging on an explicit in-phase ROADMAP criterion — BLOCKER per rules |
| 9 | Verification Plan Quality | ⚠️ 6b runs all suites with concrete commands; shim routing check is TBD (W1); no type-checker applies (pure bash) |
| 10 | Fact-check load-bearing claims | ✅ Shim 15 lines / opencode.sh 905 + 0 hermes refs + `--help` / install.sh L228-245 / config.yaml `model:` / hermes-check 88 / workflow L15 / e0985d6 (pre-17, no hermes refs). Minor counts: Files-Modified "12" vs 15 shim lines, finalize "12/12" vs 13 pass call sites, REFACTOR-ANALYSIS "89" vs 88 |

## 4. Issues

### Blockers

**B1 — [success-criteria-traceability / scope-reduction / locked-decision-compliance] Task 5 (真實 hermes dispatch 驗證) is still deferred to Phase 19 while ROADMAP Phase 18 ground truth requires it; the deferral is not locked by any user decision, and the plan self-contradicts**
- **Ground truth (ROADMAP, unchanged since iteration 3)**: task 18.4 「真實 hermes dispatch 驗證（不再 exit 125）」and success criterion 「真實 hermes dispatch 成功（不再 exit 125）」both remain in Phase 18 scope, unchecked. Verified at ROADMAP.md L710 and L724.
- **The revision only partially addressed iteration-3 feedback**: it removed the plan's *own* `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18 → exit 0` bullet from "Functional" SC and asserted "**D6**: hermes 驗證 → 測試套件通過 + Phase 19 真實 dispatch（defer）✅ LOCKED" in the Decisions section — but 18-CONTEXT.md D6 still carries **no CHOSEN marker** (only D2 and D5 are marked CHOSEN at L49/L66) and its analysis still reads "Option A 是最確實的驗證". So the deferral is the plan author's unilateral scope reduction, not a recorded user decision, and it contradicts the higher-priority ROADMAP ground truth.
- **Plan self-contradiction**: Commits Strategy still lists **Commit 3 "Real dispatch verification"** (`RUNTIME=hermes MODE=verify ./gsd-dispatch-hermes.sh 18` → exit 0 + VERIFICATION.md + "Closes: Phase 18"), and the Risks table still has a "hermes rate limit 導致 Task 5 失敗" row — both assert the real dispatch happens in Phase 18, directly contradicting the Scope Note's deferral. An executor following the commit strategy would attempt real dispatch; one following the task list would not.
- **Impact**: As written, Phase 18 "completes" without ever proving `hermes chat` → exit 0 / real manifest / no exit-125 — the stated Phase-18 goal from Phase 17's root-cause decision — while the plan's own commit plan claims it did. ROADMAP success criterion remains unverified.
- fix_hint: Pick one and make everything consistent: **(a) restore Task 5** into Phase 18 (`RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18`, expect exit 0 + real `runtime_session_id`), keep Commit 3, drop the "defer" language; or **(b) formally move the criterion out of Phase 18** by amending ROADMAP L710 + L724 (rebase the item/SC to Phase 19), marking 18-CONTEXT.md D6 = Option B ✅ CHOSEN, AND deleting/annotating Commit 3 + the Task-5 risk row in the plan so no artifact claims a deferred deliverable. Option (a) is preferred — ROADMAP and the original D6 analysis both favor real verification; Task 4's session-capture assertions only mock it.

### Warnings

**W1 — [verification-plan-quality] Task 6b's shim routing check is TBD ("選項 A/B/C — 待 Task 1 hermes.sh 完成後決定") and Task 1 specifies no `--help`/usage branch, so no concrete, verifiable end-to-end hermes-route check exists in the plan**
- With Task 5 deferred (B1), 6b's shim check is now the **only** exercise of the shim→hermes.sh route in Phase 18. The plan's own acceptance "Shim 路由驗證：RUNTIME=opencode/hermes 都正確轉發" cannot be pre-checked against a decided method. Option B (grep) would spuriously pass, since hermes.sh has no `--help` branch in Task 1's param parsing (PHASE/MODE/VARIANT/MODEL only) — `--help` would be treated as a positional arg.
- fix_hint: (a) add an explicit `--help`/usage branch to hermes.sh in Task 1; and (b) commit to a concrete method now — e.g. `RUNTIME=hermes MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run` → exit 0 (bash `-x` trace as secondary), plus `RUNTIME=opencode MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run` → exit 0. Replace the TBD block with the chosen command(s).

**W2 — [locked-decision-compliance / task-completeness] 18-CONTEXT.md D6 is not recorded as CHOSEN; the plan asserts "D6 ✅ LOCKED → defer" while the CONTEXT file still presents both options with analysis favoring Option A**
- Verified: only D2 (L49) and D5 (L66) carry ✅ CHOSEN in 18-CONTEXT.md; D1/D3/D4/D6 are unmarked. The plan's Decisions section asserts all D1-D6 locked. The D6 deferral is therefore not a recorded user decision — it is plan-authored scope reduction (directly feeding B1).
- fix_hint: If B1 resolves toward deferral (option b), mark 18-CONTEXT.md D6 = Option B ✅ CHOSEN with the deferral rationale; if B1 resolves toward real dispatch (option a), delete the "defer" wording from the plan's D6 line. Also consider marking D1/D3/D4 CHOSEN for record hygiene (see I4).

### Info

**I1 —** Files-Modified table lists `scripts/gsd-dispatch.sh` as 「改為 shim | 12」; the actual shim in the tree is **15** lines (`set -euo pipefail` + RUNTIME default + case). Cosmetic count drift only.

**I2 —** Plan correctly corrects `hermes-check` to **88** lines (verified `wc -l` = 88), but cited spec baseline `17-REFACTOR-ANALYSIS.md` L18 and ROADMAP 18.1 still say 「89 行」. Update the source docs so the correction is not reverted.

**I3 —** The shim's `opencode|*` fallback silently accepts any RUNTIME value (incl. typos) as opencode, dropping Phase 17's `RUNTIME=invalid` rejection (still asserted by the retiring `test-hermes-dispatch.sh` test 2). Task 6a's QUICK-GUIDE bullets don't document this fallback design. Recommend one line: "RUNTIME values other than hermes/opencode fall back to opencode by design."

**I4 —** 18-CONTEXT.md marks only D2/D5 as ✅ CHOSEN; the plan's Decisions section asserts all D1-D6 LOCKED. Record-hygiene gap (substantive D6 conflict is W2/B1). Mark the remaining decisions or align wording.

**I5 —** `tests/test-gsd-dispatch-finalize.sh` has **13** `pass "…"` call sites while the plan's 6b acceptance and SC state 「12/12」. Either the count is 13 (update the numbers) or one call site is conditional — confirm the measured count when 6b runs and align the plan's figures.

**I6 —** 6 implementation units in a single plan exceeds the 2-3-task target, but each unit is genuinely small (2.1/2.2 = minutes) and the plan's Scope Note documents the rationale. Acceptable; no change required beyond the existing note.

## 5. Recommendation

**ESCALATE — blocker remains at iteration 4 > max 3 (do not auto-revise further).** Iteration 3's W1 (duplicate `gsd-dispatch-hermes` wrapper) is fully resolved — Task 3 now adds only `gsd-dispatch-opencode` and the install.sh L228-245 wrapper is correctly left intact. All other iteration-3 warnings/info (telegram baseline, manifest runtime-field note, DEPRECATED sed steps, exit-code contract, 88 lines) were also addressed in the 07:01 revision.

The blocker is unchanged in substance: **ROADMAP requires real hermes dispatch success in Phase 18; the plan defers the only task that delivers it, and the deferral is not a recorded user decision (CONTEXT D6 unmarked) while the plan's own Commit 3 + Risks row claim the deliverable.** This is a success-criteria traceability + scope-reduction violation, not a code-quality issue — it survives the revision because it can only be fixed by either restoring Task 5 (preferred, per ROADMAP + D6 analysis) or formally amending ROADMAP L710/L724 + CONTEXT D6 and purging the contradictory Commit 3 / risk row. Per the revision-loop reference (max 3 iterations), the remaining blocker must be presented to the user via the gate prompt ("Proceed anyway" / "Adjust approach") rather than silently re-revised. W1 (TBD shim check) and W2 (D6 not CHOSEN) are one-line fixes that should be folded into whichever path the gate chooses.

## Issues
- dimension: success-criteria-traceability
  severity: BLOCKER
  finding: ROADMAP Phase 18 SC "真實 hermes dispatch 成功（不再 exit 125）" and task 18.4 "真實 hermes dispatch 驗證（不再 exit 125）" remain in-phase ground truth (ROADMAP.md L710/L724), yet Task 5 (the only delivering task) is deferred to Phase 19; the deferral is not locked in 18-CONTEXT.md D6 (no CHOSEN mark; analysis favors Option A), and the plan self-contradicts via Commit 3 ("Real dispatch verification … Closes: Phase 18") and the Task-5 risk row
  affected_field: 18-01-PLAN.md / Scope Note, Commits Strategy, Risks; ROADMAP.md L710/L724; 18-CONTEXT.md D6
  suggested_fix: Either (a) restore Task 5 (RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18 → exit 0 + real runtime_session_id) into Phase 18, or (b) amend ROADMAP L710/L724 + mark CONTEXT D6 = Option B CHOSEN AND delete/annotate Commit 3 and the Task-5 risk row so no artifact claims a deferred deliverable; then re-check
- dimension: verification-plan-quality
  severity: WARNING
  finding: Task 6b shim-routing check is TBD ("選項 A/B/C — 待 Task 1 hermes.sh 完成後決定") and Task 1's param parsing has no --help/usage branch, so with Task 5 deferred there is no concrete end-to-end shim→hermes.sh verification; acceptance "RUNTIME=opencode/hermes 都正確轉發" is not pre-checkable and a grep-based check would spuriously pass
  affected_field: 18-01-PLAN.md / Task 6b Shim 路由驗證 + Task 1 參數解析
  suggested_fix: Add an explicit --help/usage branch to hermes.sh in Task 1, and commit to concrete commands: RUNTIME=hermes MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run → exit 0 and RUNTIME=opencode MODE=plan ./scripts/gsd-dispatch.sh 18 --dry-run → exit 0; replace the TBD block with the chosen method
- dimension: locked-decision-compliance
  severity: WARNING
  finding: 18-CONTEXT.md D6 is not marked CHOSEN (only D2/D5 are, L49/L66); the plan asserts "D6 ✅ LOCKED → defer" while the CONTEXT file still presents Option A/B with analysis favoring Option A — the deferral is plan-authored scope reduction, not a recorded user decision
  affected_field: 18-CONTEXT.md D6 + 18-01-PLAN.md Decisions
  suggested_fix: Mark D6 = Option B ✅ CHOSEN if deferring, or delete the defer wording if restoring Task 5; align with the B1 resolution
- dimension: fact-check
  severity: INFO
  finding: Files-Modified lists shim as 12 lines; actual scripts/gsd-dispatch.sh is 15 lines
  affected_field: 18-01-PLAN.md / Files Modified
  suggested_fix: Correct the line count to 15
- dimension: fact-check
  severity: INFO
  finding: Plan correctly uses 88 lines for hermes-check, but 17-REFACTOR-ANALYSIS.md L18 and ROADMAP 18.1 still say 89 行
  affected_field: 18-01-PLAN.md / Task 1 參考基線 + source docs
  suggested_fix: Update REFACTOR-ANALYSIS.md and ROADMAP 18.1 to 88 行
- dimension: locked-decision-compliance
  severity: INFO
  finding: Shim opencode|* silently accepts any RUNTIME (incl. typos) as opencode, dropping Phase 17's RUNTIME=invalid rejection; Task 6a QUICK-GUIDE bullets don't document this fallback
  affected_field: 18-01-PLAN.md / Task 6a
  suggested_fix: Add one line to the Hermes section: non-hermes/opencode RUNTIME falls back to opencode by design
- dimension: locked-decision-compliance
  severity: INFO
  finding: CONTEXT.md marks only D2/D5 as CHOSEN; plan asserts all D1-D6 LOCKED — record-hygiene gap
  affected_field: 18-CONTEXT.md + 18-01-PLAN.md Decisions
  suggested_fix: Mark remaining decisions CHOSEN or align wording with the plan
- dimension: fact-check
  severity: INFO
  finding: tests/test-gsd-dispatch-finalize.sh has 13 pass call sites; plan's 6b acceptance and SC state 12/12
  affected_field: 18-01-PLAN.md / Task 6b + Success Criteria
  suggested_fix: Confirm the measured count during 6b and align the plan's figures (12 or 13)
- dimension: scope-sanity
  severity: INFO
  finding: 6 implementation units in one plan exceeds the 2-3-task target, but each unit is small and the Scope Note documents the rationale
  affected_field: 18-01-PLAN.md / Scope Note
  suggested_fix: None required; existing note suffices