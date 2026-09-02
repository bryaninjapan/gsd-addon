---
status: active
phase: 12-dispatch-prompts-alignment-p3
related: ADR-0002
depends_on: Phase 11
---

# Phase 12 Requirements — Dispatch Prompts Alignment (Phase 3: New Prompts)

## Overview

Phase 12 implements **Phase 3 (New Prompts)** of ADR-0002, creating two missing prompts (code-fixer, verify) and aligning them with gsd-core standards. These prompts unblock Phase 11+ execution by providing code-review-fix and verification workflows.

**Phase 11 Dependency**: Phase 11 must be complete (high-impact prompts aligned, gsd-dispatch.sh config passing) before Phase 12 execution begins. Phase 12 assumes Phase 11 outputs have YAML frontmatter and versioning.

## Functional Requirements

### R1: Code-Fixer Prompt Creation
- **R1.1** Create `prompts/code-fixer.md` based on gsd-core/workflows/code-review-fix.md
- **R1.2** Code-fixer must parse REVIEW.md (from Phase 11), extract CRITICAL/HIGH issues
- **R1.3** For each issue, apply fix inline (read source file, modify, commit atomically)
- **R1.4** Code-fixer must verify fix doesn't break build/tests before committing
- **R1.5** Output: modified source files + atomic git commits (one per fix)
- **R1.6** Accept inputs: {{PHASE}}, {{TARGET_DIR}}, {{REVIEW_MD}}, {{ITERATION}}

### R2: Verify Prompt Creation
- **R2.1** Create `prompts/verify.md` based on gsd-core/workflows/verify-work.md
- **R2.2** Verify must parse PLAN.md success criteria (from Phase 11 execution)
- **R2.3** For each criterion, run verification command (if plan specifies one)
- **R2.4** Classify result: PASS | FAIL | PARTIAL
- **R2.5** Output: VERIFICATION.md with criteria status, evidence, recommendations
- **R2.6** Must reference verification-patterns.md, verification-overrides.md, verify-command-path-resolvability.md
- **R2.7** Accept inputs: {{PHASE}}, {{TARGET_DIR}}, {{PLAN_MD}}, {{SUMMARY_MD}}

### R3: Gsd-Dispatch Integration
- **R3.1** CODE_FIXER mode in MODE validation (gsd-dispatch.sh case statement)
- **R3.2** VERIFY mode in MODE validation
- **R3.3** MODE=code-fixer ./gsd-dispatch.sh <phase> routes to prompts/code-fixer.md
- **R3.4** MODE=verify ./gsd-dispatch.sh <phase> routes to prompts/verify.md
- **R3.5** Both modes use same {{PHASE}}, {{TARGET_DIR}} substitution mechanism

### R4: gsd-core Alignment
- **R4.1** prompts/code-fixer.md cites gsd-core/workflows/code-review-fix.md
- **R4.2** prompts/verify.md cites gsd-core/workflows/verify-work.md + verification-patterns/overrides
- **R4.3** Code-fixer output commits follow gsd-core format (conventional commits)
- **R4.4** VERIFICATION.md output matches gsd-core frontmatter spec

## Success Criteria

| Criterion | Acceptance | Verification |
|-----------|-----------|--------------|
| **SC1: code-fixer.md created & wired** | File exists, MODE=code-fixer routing works, accepts {{REVIEW_MD}} | ls prompts/code-fixer.md; grep MODE case statement; dry-run output |
| **SC2: code-fixer fixes CRITICAL/HIGH issues** | Issues parsed from REVIEW.md, fixes applied, commits created | Execute Phase 12 Wave 1; inspect git log for atomic commits |
| **SC3: verify.md created & wired** | File exists, MODE=verify routing works, accepts {{PLAN_MD}} + {{SUMMARY_MD}} | ls prompts/verify.md; grep MODE case statement; dry-run output |
| **SC4: verify validates success criteria** | Criteria parsed, verify commands run, VERIFICATION.md generated | Execute Phase 12 Wave 2; inspect VERIFICATION.md for criterion status |
| **SC5: gsd-core references integrated** | code-fixer cites code-review-fix.md, verify cites verify-work.md + references | grep in prompts confirms filenames |
| **SC6: VERIFICATION.md frontmatter correct** | Output includes status (all_pass / some_fail), criteria_pass/fail counts | Manual inspection of generated VERIFICATION.md |
| **SC7: Phase 13 unblocking** | Phase 13 can assume code-fixer/verify exist and work reliably | Phase 13 PLAN.md dependency satisfied |

## Scope

### In Scope (New Prompts)
- prompts/code-fixer.md — new, based on code-review-fix.md pattern
- prompts/verify.md — new, based on verify-work.md + verification patterns
- gsd-dispatch.sh MODE case arm — add code-fixer and verify modes

### Out of Scope (Phase 13+)
- prompts/plan.md, revise.md, research.md, pattern-map.md (Phase 13)
- Auto-iteration loop (deferred to Phase 11+ execution logic)
- Verification override policy UI (handled by verification-overrides.md reference)

## Risk & Mitigation

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|-----------|
| Code-fixer breaks build while applying fixes | Medium | High | Implement build check before each commit; revert on failure |
| Verification commands fail due to path issues | Medium | Medium | Reference verify-command-path-resolvability.md; normalize paths |
| VERIFICATION.md format incompatible with gsd-core | Low | High | Inspect Phase 11 output SUMMARY.md frontmatter; match format |
| Phase 11 outputs don't have frontmatter (Phase 11 incomplete) | High | Critical | Verify Phase 11 outputs before Phase 12 execution begins |

## Dependencies

- **Phase 11** (must be complete) — Provides aligned prompts, YAML frontmatter, config passing
- **ADR-0002** — Documents Phase 3 scope & code-fixer/verify specifications
- **gsd-core/workflows/code-review-fix.md** — Code-fixer pattern reference
- **gsd-core/workflows/verify-work.md** — Verify pattern reference
- **gsd-core/references/verification-patterns.md** — How to verify different criterion types
- **gsd-core/references/verification-overrides.md** — User override rules
- **gsd-core/references/verify-command-path-resolvability.md** — Path normalization

## Definition of Done

✅ prompts/code-fixer.md created & MODE=code-fixer routing working  
✅ prompts/verify.md created & MODE=verify routing working  
✅ gsd-dispatch.sh case statement includes both modes  
✅ All 7 success criteria PASS  
✅ Phase 11 outputs consumed correctly (frontmatter + versioning assumed)  
✅ VERIFICATION.md format matches gsd-core spec  
✅ Phase 13 PLAN.md confirms "Phase 12 dependency: satisfied"  

