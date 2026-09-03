---
phase: 18
type: learning
title: "Phase 18 LEARNING — Dispatch Script Split Planning Iterations"
date: 2026-09-04
---

# Phase 18 Learning: Plan-Check Iterations & Decision Refinement

## Iteration 1 → 3 Cycles: Root Causes & Fixes

### BLOCKER 3: Duplicate gsd-dispatch-hermes Wrapper Definition

**Root Cause**: 
Task 3 (install.sh) didn't check for existing Phase 17 wrapper at L228-245. Result: new Task 3 definition would overwrite the existing one (dead code).

**Why It Happened**:
- CONTEXT.md D4 decision stated "install.sh → 安裝 hermes 全局命令" without clarifying that Phase 17 **already did this**
- Plan author assumed fresh installation, didn't cross-reference install.sh's current state
- Plan-checker caught the inconsistency on iteration 3 (max allowed)

**Resolution**:
- ✅ Modified PLAN Task 3: Remove `cat > "$BIN_DIR/gsd-dispatch-hermes"` block entirely
- ✅ Add comment: "Note: gsd-dispatch-hermes already defined at install.sh L228-245 (Phase 17 legacy) — keep unchanged"
- ✅ Task 3 now **only** adds gsd-dispatch-opencode command
- **Principle Applied**: "不破壞原件全部內容，又要做改動，那就把原件的部分複製或者全部複製" → Keep existing hermes wrapper untouched

### Lessons from Iterations

1. **Cross-file Validation is Critical**
   - PLAN must reference existing implementations in `install.sh`, `test-*.sh`, etc.
   - Just reading CONTEXT.md decisions is insufficient
   - Second iteration fixed 3 warnings by adding explicit path updates (Task 2.2)

2. **Blocking vs. Warning vs. Info Severity**
   - **BLOCKER**: Task execution impossible (would create dead code, break tests)
   - **WARNING**: Design risk or factual error, fix before execution
   - **INFO**: Metadata or already-addressed detail, can proceed but should clean up labels
   - Third iteration revealed that some WARNING labels were misplaced in PLAN (they'd been partially fixed)

3. **TBD Strategy for Uncertain Verifications**
   - When Shim 路由驗證 couldn't confirm whether `hermes.sh` supports MODE=plan, mark as TBD
   - Document multiple possible approaches (CODE-CHECK, TRACE-CHECK, MODE-CHECK)
   - Decide during Task 1 after hermes.sh implementation is visible
   - **Never guess the verification method — defer and re-evaluate**

---

## INFO/WARNING Cleanup Pattern

### Six INFO Items Identified (Iteration 3)

| Item | Type | Root Cause | Fix |
|------|------|-----------|-----|
| 88-not-89 | INFO | Typo in reference baseline | Removed "not 89" label from PLAN |
| 12/12-not-8/8 | INFO | Old estimate vs. actual test count | Already fixed in PLAN L340 |
| e0985d6-verified | INFO | Already done, just confirming | No change needed |
| D2/D5-unlocked | INFO | Decisions not yet marked CHOSEN in CONTEXT | Added ✅ CHOSEN marks to D2 (Archive) and D5 (Phase 18 docs) |
| exit-code-124/125-undocumented | INFO | Already documented in PLAN Task 1 | Changed label from INFO to "already explained" |
| opencode-manifest-intentional | INFO | Already documented in PLAN Task 1 | Changed label from INFO to "already explained" |

### Pattern for Future Plans

1. **Remove labels once fixed** — Don't leave "WARNING 2 + INFO 1 修復" in code after fixing
2. **Lock decisions explicitly** — Mark D1-D6 as ✅ CHOSEN or ⏳ DEFER, not just listed
3. **Validate cross-references** — Check that all referenced files/functions exist in the codebase

---

## Decisions Locked in Phase 18

### Originally Uncertain → Now LOCKED

| Decision | Option | Reason | Status |
|----------|--------|--------|--------|
| D2: hermes.cjs fate | Archive to scripts/dispatch/archive/ | Preserves git history + test-hermes-workflow.sh dependencies | ✅ LOCKED |
| D5: Phase 18 scope | Include docs (Task 6a) | "腳本 + 測試 + 文件一起，一個 phase 完結" | ✅ LOCKED |
| D6: hermes verification | Tests PASS + Phase 19 real dispatch | User feedback: "一個個來" (one by one); defer risky real dispatch to next phase | ✅ LOCKED |

### Already Locked from CONTEXT

| Decision | Option | Status |
|----------|--------|--------|
| D1: gsd-dispatch.sh | Shim (backward compat) | ✅ Verified 58/58 test PASS |
| D3: shared logic | Accept duplication (zero-dependency) | ✅ Locked constraint |
| D4: install.sh | Install hermes global command | ✅ Already in Phase 17; Task 3 won't duplicate |

---

## Process Improvements for Future Phases

### Before Plan-Check

✅ **Must do**:
1. Read existing implementation files that PLAN references (install.sh, test-*.sh)
2. Cross-check CONTEXT decisions are marked CHOSEN vs. DEFER
3. Verify all test counts match actual `bash tests/test-*.sh` output
4. Remove guesses from verification sections — use TBD or defer

### During Plan-Check

✅ **Max 3 iterations is realistic**:
- Iteration 1: Structural + dependency validation
- Iteration 2: Cross-file + path updates
- Iteration 3: Info/warning cleanup + final locking
- If still blocked after 3 → Escalate or redesign

✅ **Blocker = Must fix before execution**:
- Don't proceed with even 1 blocker remaining
- Example: Duplicate wrapper definition would silently fail during execute phase

---

## Key Insights

1. **"不破壞原件" principle is load-bearing**: When Phase 17 already installed hermes wrapper, Phase 18 must explicitly NOT touch it. Comments matter.

2. **Cross-phase integration requires explicit cross-checks**: PLAN → install.sh, tests → archive paths, docs → actual commands.

3. **TBD is a valid state**: Rather than guess hermes.sh's MODE support, mark shim-check as TBD and decide when Task 1 is visible.

4. **Decision-locking reduces iteration count**: Explicitly marking D1-D6 as CHOSEN/DEFER in CONTEXT means fewer surprises during plan-check.

---

## Iteration 4: Cross-Phase Consistency Check

### New BLOCKER: ROADMAP ↔ PLAN Mismatch on Task 5 Scope

**Discovery (Iteration 4)**:
- ROADMAP L710/L724 specified Phase 18 SC: "真實 hermes dispatch 成功（不再 exit 125）"
- PLAN Task 5 was deferred to Phase 19
- PLAN Commits Strategy still claimed "Closes: Phase 18"
- **Conflict**: Success Criteria in ground-truth file (ROADMAP) ≠ actual deliverables in plan

**Resolution (Option B chosen)**:
- ✅ Modified ROADMAP L710/L724: removed "真實 hermes dispatch" from Phase 18 SC
- ✅ Marked CONTEXT D6 = Option B CHOSEN: "Test coverage + Phase 19 real dispatch"
- ✅ Updated PLAN Commits Strategy: removed Commit 3 "Real dispatch verification"
- **Principle**: Ground-truth ROADMAP must match PLAN scope; use CONTEXT decisions as lock points

### INFO Cleanup (Iteration 4)

Six INFO items fixed or clarified:

1. **Shim line count**: PLAN said 12, actual 15 → Updated SC to "= 15 lines (verified)"
2. **hermes-check lines**: Already correct (88), removed false "not 89" label
3. **finalize test count**: PLAN 12/12 correct; clarified "covers 13 finalize() call sites"
4. **Decisions locking**: Added ✅ CHOSEN marks to D1-D6 in PLAN (INFO 4)
5. **RUNTIME fallback**: Added comment to shim explaining RUNTIME=invalid → opencode default
6. **D6 marking**: CONTEXT D6 now shows "✅ CHOSEN — Option B"

---

## Key Lessons: Ground-Truth Validation

### Iteration 1-3 vs Iteration 4

- **Iterations 1-3**: Fixed internal plan consistency (tasks, test counts, warnings)
- **Iteration 4**: Revealed **external** inconsistency (ROADMAP ≠ PLAN)
- **Pattern**: Plan-checker validates plan internally but cannot catch ROADMAP drift

### Preventative Measures for Future Phases

✅ **Before plan-check**:
1. Read ROADMAP phase section — verify Phase N SC matches PLAN deliverables
2. Check CONTEXT D1-D6 all marked CHOSEN or DEFER (not blank)
3. Validate all cross-file references exist (install.sh, tests paths, etc.)

✅ **Iteration 4+ (if needed)**:
- Stop auto-revise after 3 iterations
- Escalate to user with structured options (like Option A vs B)
- User chooses direction, then 1 more manual iteration to lock it

---

## Remaining Open Questions (For Phase 19)

- [ ] **Task 5 scope**: Real `RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18` execution
  - Hermes rate-limit impact? Free tier restrictions?
  - Test coverage sufficient for this phase, real dispatch for next?
  
- [ ] **Shim verification method (Task 6b)**: After Task 1 reveals hermes.sh MODE support
  - Can use `MODE=plan --dry-run`? Or need grep/code validation?
  - TBD decision postpones commitment
  
- [ ] **Documentation scope**: Phase 18 does QUICK-GUIDE + DEVELOPMENT-WORKFLOW updates
  - Phase 19+ can expand to README.md matrix, hermes troubleshooting guide

---

