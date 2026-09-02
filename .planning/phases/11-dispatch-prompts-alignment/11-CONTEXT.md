---
status: active
phase: 11-dispatch-prompts-alignment
---

# Phase 11 Context — Implementation Constraints & Design Decisions

## Problem Statement

gsd-addon's派工 system (MODE=plan, execute, check, code-review, verify) calls gsd-core agents but uses local prompts that were hand-written without systematic alignment to gsd-core's output format standards, configuration passing mechanisms, and reference material (thinking-models, revision-loop, verification-patterns).

This causes three blockers:
1. **Output Format Mismatch**: REVIEW.md lacks YAML frontmatter; PLAN-CHECK lacks iteration tracking; SUMMARY.md lacks structured metadata
2. **Config Not Passed**: Agents don't receive DISPATCH_DEPTH, ITERATION, MAX_ITERATIONS environment variables
3. **Reference Gaps**: Prompts don't cite gsd-core/references/, leaving agents without gsd-core-standard reasoning guidance

**Impact**: Phase 11+派工 outputs cannot be consumed by gsd-core workflows (plan-review-convergence, execute-phase, verify-work) and agents lack context for standard patterns (revision-loop, verification-patterns, thinking-models).

## Design Decisions (LOCKED)

### D1: Versioned Output Files (LOCKED — ADR-0001)
**Decision**: Use `PLAN-CHECK-{{ITERATION}}.md`, `REVIEW-{{ITERATION}}.md` format (not single files).

**Rationale**: Matches gsd-core's revision-loop.md standard (max 3 check cycles); enables audit trail; session resumption can read version count.

**How Applied in Phase 11**: 
- Add `{{ITERATION}}` variable to prompts/check.md and code-review.md
- gsd-dispatch.sh increments version from _phase-state.json (state tracking deferred to Phase 11+ execution)

### D2: YAML Frontmatter (LOCKED — ADR-0002)
**Decision**: All output files (REVIEW.md, PLAN-CHECK.md, SUMMARY.md) must include YAML frontmatter with status + severity fields.

**Rationale**: gsd-core workflows read frontmatter (e.g., plan-review-convergence expects `status: clean | issues_found` in REVIEW.md).

**How Applied in Phase 11**:
```yaml
# REVIEW.md (code-review output)
status: clean | issues_found
files_reviewed: N
critical: C
high: H
medium: M
low: L
total: C+H+M+L

# PLAN-CHECK.md (check output)
status: issues_found | verification_passed
blockers: N
warnings: M
info: K

# SUMMARY.md (execute output)
status: completed | blocked | interrupted
exit_code: 0 | N
key_files:
  created: [list]
  modified: [list]
timestamp_start: ISO8601
timestamp_end: ISO8601
```

### D3: Config Block Passing (LOCKED — ADR-0001)
**Decision**: gsd-dispatch.sh builds a `{{CONFIG}}` block containing DISPATCH_DEPTH, ITERATION, MAX_ITERATIONS and passes via build_prompt() substitution.

**Rationale**: Agents need runtime context (depth of review, which iteration, max iterations allowed) to make decisions. Avoids parsing env vars inside prompts.

**How Applied in Phase 11**:
- gsd-dispatch.sh reads DISPATCH_DEPTH, ITERATION, MAX_ITERATIONS from environment
- build_prompt() substitutes `{{CONFIG}}` into prompt before sending to agent
- Prompts reference `{{CONFIG}}` block in their instruction sections

### D4: Think-Models References (LOCKED — ADR-0002)
**Decision**: All prompts must cite gsd-core/references/thinking-models-*.md files relevant to their mode.

**Rationale**: Agents use thinking-models guidance to structure verification/execution reasoning. Citing the source ensures consistency with gsd-core standard.

**How Applied in Phase 11**:
- prompts/check.md: cite `thinking-models-verification.md` in "Verification Approach" section
- prompts/code-review.md: cite `thinking-models-verification.md` in "Review Depth" section
- prompts/execute.md: cite `thinking-models-execution.md` in "Execution Context" section

### D5: No Breaking Changes to Phases 1-10 (LOCKED)
**Decision**: Phase 11 uses NEW prompts; Phase 1-10 continue using OLD prompts (single files, no frontmatter, no depth config).

**Rationale**: Phases 1-10 are already complete and verified. Changing their prompts risks regression. Phase 11+ benefits from new alignment without touching stable phases.

**How Applied**: 
- Existing prompts remain unchanged
- New prompts (code-fixer.md, verify.md) created in Phase 12
- All gsd-dispatch.sh changes are backward-compatible (MODE detection, config passing)

## Implementation Constraints

### C1: {{VARIABLE}} Substitution Limit
gsd-dispatch.sh's build_prompt() currently handles only 4 variables:
- `{{PHASE}}`
- `{{TARGET_DIR}}`
- `{{TODAY}}`
- `{{PHASE_SECTION}}`

**Constraint**: Phase 11 must NOT introduce new `{{VARIABLES}}` beyond these 4. Instead, use `{{CONFIG}}` block containing DISPATCH_DEPTH, ITERATION, MAX_ITERATIONS.

**Why**: Adding new variables requires modifying build_prompt() logic (Python substitution); using CONFIG block keeps it declarative.

### C2: Prompt Template Path
All prompts are at `scripts/../prompts/<mode>.md`. Phase 11 modifies existing prompts in-place:
- `prompts/check.md`
- `prompts/code-review.md`
- `prompts/execute.md`

**Constraint**: Do not create new prompt files (e.g., `prompts/check-v2.md`). Modify existing files directly.

### C3: Agent Contract Stability
gsd-dispatch.sh calls gsd-core agents (gsd-planner, gsd-executor, gsd-code-reviewer, gsd-verifier) passing MODE and prompts. Agents are external (in gsd-core).

**Constraint**: Phase 11 cannot modify agent code. Must assume agents correctly handle new frontmatter and {{CONFIG}} blocks passed in prompts.

**Mitigation**: Phase 11 verification explicitly tests agent acceptance (dry-run + manual inspection).

### C4: Revision-Loop Awareness (Deferred)
Phase 11 prompts reference revision-loop pattern (iteration N of 3) but do NOT implement auto-iteration logic.

**Constraint**: Auto-iteration (check → revise → recheck loop) is implemented by gsd-dispatch.sh in Phase 11+ execution, not by prompts.

**Reason**: Prompts are stateless; dispatch script owns state machine (read iteration count from _phase-state.json, decide whether to loop).

## Parallel Implementation: ADR-0003 (Safety Gate)

**Note**: While Phase 11 focuses on prompt alignment, ADR-0003 (Dispatch MODE explicit requirement) was implemented in parallel via TDD:

- **Change**: gsd-dispatch.sh now requires `MODE=<mode>` explicitly (no silent default to execute)
- **Safety Benefit**: Prevents accidental派工 execution without user intention
- **Backward Compat**: DRY-RUN (tests) still allows default; actual dispatch rejects MODE=unset
- **Verification**: 58 TDD test cases all PASS
- **Reference**: See `.planning/adr/0003-dispatch-mode-explicit-requirement.md`

This gate works in parallel with Phase 11's prompt alignment; both are required for Phase 11+派工 safety.

## Reference Material

### gsd-core Workflows (Direct References)
- `gsd-core/workflows/plan-phase.md` §7.8 — plan-check invocation, revision-loop
- `gsd-core/workflows/code-review.md` §594-612 — code-review output format, depth config
- `gsd-core/workflows/execute-phase.md` — executor invocation, SUMMARY.md format
- `gsd-core/workflows/plan-review-convergence.md` — expects REVIEW.md frontmatter

### gsd-core References (Prompt Citations)
- `gsd-core/references/revision-loop.md` — check-revise-escalate pattern, max 3 iterations
- `gsd-core/references/thinking-models-verification.md` — verification reasoning guidance
- `gsd-core/references/thinking-models-execution.md` — execution reasoning guidance
- `gsd-core/references/verification-patterns.md` — how to verify different criterion types

### gsd-addon Local References
- `ADR-0001` — Version management & state tracking
- `ADR-0002` — Prompt alignment strategy & Phase 2-4 breakdown
- `ROADMAP.md` — Phase 11-13 definitions + timeline
- `prompts/check.md`, `prompts/code-review.md`, `prompts/execute.md` — files to modify

## Verification Strategy

Phase 11 verification must confirm:

1. **Output Format**: REVIEW.md/PLAN-CHECK.md/SUMMARY.md include YAML frontmatter (grep + manual inspection)
2. **Variable Substitution**: dry-run output shows 0 remaining `{{VARIABLES}}`, DISPATCH_DEPTH/ITERATION present (grep)
3. **gsd-core References**: All prompts cite relevant thinking-models and other references (grep for filenames)
4. **Agent Compatibility**: Dry-run invokes agents with new config blocks; agents parse without errors (log inspection)
5. **Regression**: Existing tests for Phases 1-10 still pass; Phase 1-10 prompts unchanged (diff + test)
6. **Phase 12 Unblocking**: Phase 12 code-fixer.md can assume Phase 11 outputs have frontmatter + versioning (manual inspection of Phase 12 PLAN.md)

## Open Questions (None)

All design decisions locked via ADR-0001 & ADR-0002. No open questions pending clarification.

