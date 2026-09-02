---
status: active
phase: 12-dispatch-prompts-alignment-p3
---

# Phase 12 Context — Code-Fixer & Verify Implementation

## Problem Statement

gsd-addon派工 system currently lacks two critical modes:
1. **code-fixer** — After code-review finds issues, code-fixer should apply CRITICAL/HIGH fixes atomically
2. **verify** — After execution, verify should validate that success criteria are met

These modes are referenced in ROADMAP and workflow but have no prompt templates, leaving派工 system incomplete.

**Impact**: Phases 11+ cannot implement full check-fix-review-execute-verify cycle. CODE_REVIEW mode produces REVIEW.md, but there's no MODE=code-fixer to act on it.

## Design Decisions (LOCKED)

### D1: Code-Fixer Based on code-review-fix.md (LOCKED — ADR-0002)
**Decision**: Create prompts/code-fixer.md by adapting gsd-core/workflows/code-review-fix.md pattern.

**Rationale**: gsd-core already documents code-review-fix workflow; reusing the pattern ensures consistency.

**How Applied in Phase 12**:
1. Read code-review-fix.md for workflow structure (parse issues → apply fixes → verify)
2. Adapt to gsd-addon派工 context ({{PHASE}}, {{TARGET_DIR}}, {{REVIEW_MD}} inputs)
3. Output: atomic git commits (one per fixed issue)
4. Accept severity filter: only fix CRITICAL/HIGH (skip MEDIUM/LOW for later phase)

### D2: Verify Based on verify-work.md (LOCKED — ADR-0002)
**Decision**: Create prompts/verify.md by adapting gsd-core/workflows/verify-work.md pattern.

**Rationale**: gsd-core already documents verify workflow; reusing ensures consistency with gsd-core verification patterns.

**How Applied in Phase 12**:
1. Read verify-work.md for workflow structure (parse criteria → run commands → classify)
2. Adapt to gsd-addon派工 context ({{PHASE}}, {{TARGET_DIR}}, {{PLAN_MD}}, {{SUMMARY_MD}} inputs)
3. Output: VERIFICATION.md with criterion-by-criterion status
4. Must reference verification-patterns.md (how to verify different criterion types)
5. Must reference verification-overrides.md (user can override auto-verify)

### D3: Severity Filter in Code-Fixer (LOCKED — ADR-0002)
**Decision**: code-fixer MODE only fixes CRITICAL and HIGH severity issues from REVIEW.md. MEDIUM/LOW require user judgment (deferred or handled by separate mode).

**Rationale**: 
- CRITICAL/HIGH fixes are low-risk, high-value
- MEDIUM/LOW often need context-specific decisions
- Phase 12 focuses on high-impact automation
- Code-fixer won't accidentally "fix" stylistic issues

**How Applied**: Prompt includes explicit filter: "Parse CRITICAL and HIGH only; skip MEDIUM, LOW, and INFO"

### D4: Atomic Commits (LOCKED — gsd-core pattern)
**Decision**: Each fixed issue becomes one atomic commit. Format follows conventional commits.

**Rationale**: 
- Enables easy revert of specific fixes
- Readable git history (one issue per commit)
- Matches gsd-core code-review-fix workflow
- Simplifies manual review if code-fixer runs before human review

**How Applied**: 
```
fix(phase-11): resolve CRITICAL issue in prompts/check.md line 42
Closes issue identified in REVIEW.md iteration 1.

[description of fix]
```

### D5: Verification Without Override UI (LOCKED — ADR-0002)
**Decision**: Verify mode parses success criteria, runs verification commands, and reports status. User override policy (verification-overrides.md) is documented but NOT implemented in Phase 12 prompts.

**Rationale**: 
- Phase 12 focuses on automatic verification
- Override policy needs UI/UX discussion (deferred to Phase 4 or later)
- Prompt can cite the reference; implementation is future work

**How Applied**: 
1. Verify reads PLAN.md success criteria
2. If criterion includes "verify_command", run it
3. Report PASS/FAIL based on exit code
4. If criterion has NO verify_command, report PARTIAL (human judgment needed)
5. Prompt includes comment: "See verification-overrides.md for override policy"

## Implementation Constraints

### C1: REVIEW.md Format Assumption
Phase 12 assumes Phase 11 outputs REVIEW.md with YAML frontmatter (from Phase 11 completion):
```yaml
status: clean | issues_found
files_reviewed: N
critical: C
high: H
medium: M
low: L
total: C+H+M+L
```

**Constraint**: If Phase 11 incomplete, code-fixer.md cannot parse REVIEW.md correctly.

**Mitigation**: Phase 12 PLAN.md includes explicit dependency check: "Phase 11 complete and REVIEW.md frontmatter verified"

### C2: PLAN.md Success Criteria Format
Phase 12 assumes Phase 11 PLAN.md (from Phase 11 execution) includes structured success criteria:
```yaml
success_criteria:
  - criterion: "All assertions pass"
    verify_command: "npm test"
    type: "automated"
  - criterion: "No runtime errors"
    type: "manual"  # no verify_command
```

**Constraint**: If PLAN.md lacks structured criteria, verify mode cannot extract them.

**Mitigation**: Phase 11 PLAN.md ensures criteria are structured; verify prompt includes safety fallback ("if no criteria found, report PARTIAL")

### C3: git Availability in Dispatch Environment
Code-fixer mode makes git commits. Assumes git is available in派工 environment (dispatch runs with git root in PATH).

**Constraint**: code-fixer will fail in non-git repos or sandboxed environments without git.

**Mitigation**: gsd-dispatch.sh already requires git (uses `git rev-parse --show-toplevel`); this is pre-existing constraint

### C4: No Nested Fixes
Code-fixer MODE only runs AFTER Phase 11 execution. Does NOT recursively apply code-fixer if Phase 11 execute produces review-worthy output.

**Constraint**: fix → review → fix → review cycles are NOT automated in Phase 12.

**Why Deferred**: Would require auto-iteration loop (Phase 11+ feature); Phase 12 is one-shot fix-only.

**Alternative**: User can manually run MODE=code-review → MODE=code-fixer multiple times if needed.

## Reference Material

### gsd-core Workflows (Direct References)
- `gsd-core/workflows/code-review-fix.md` — Code-fixer pattern, severity filtering, atomic commits
- `gsd-core/workflows/verify-work.md` — Verifier pattern, criterion parsing, VERIFICATION.md format

### gsd-core References
- `gsd-core/references/verification-patterns.md` — How to verify different criterion types (build, test, deployment, etc.)
- `gsd-core/references/verification-overrides.md` — User override rules (future; cite but don't implement)
- `gsd-core/references/verify-command-path-resolvability.md` — Path normalization for verification commands

### gsd-addon Local References
- `ADR-0002` — Phase 3 scope & code-fixer/verify specifications
- `11-PLAN.md`, `11-CONTEXT.md`, `11-REQUIREMENT.md` — Phase 11 output format assumptions
- `prompts/code-review.md` — Source of REVIEW.md format (Phase 11)
- `ROADMAP.md` — Phase 12 timeline & dependencies

## Verification Strategy

Phase 12 verification must confirm:

1. **Code-Fixer Parsing**: code-fixer.md correctly extracts CRITICAL/HIGH from REVIEW.md (grep for severity filter logic)
2. **Code-Fixer Output**: Commits created atomically, one per issue, following conventional commits format (git log inspection)
3. **Code-Fixer Safety**: Build/tests pass after each fix (execute phase includes safety check)
4. **Verify Parsing**: PLAN.md criteria parsed correctly (grep for criterion extraction logic)
5. **Verify Output**: VERIFICATION.md frontmatter correct (status, criteria_pass/fail counts)
6. **YAML Format**: Both prompts output valid YAML frontmatter (yaml parser dry-run)
7. **gsd-core References**: All citations resolve to real files in gsd-core (grep filenames + verify exist)

## Open Questions (None)

All design decisions locked. Phase 12 is straightforward prompt creation based on ADR-0002 scope.

