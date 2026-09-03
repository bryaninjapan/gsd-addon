---
status: active
phase: 11-dispatch-prompts-alignment
related: ADR-0002, ADR-0001
---

# Phase 11 Requirements — Dispatch Prompts Alignment (Phase 2: High-Impact)

## Overview

Phase 11 implements **Phase 2 (High-Impact Alignment)** of ADR-0002, aligning gsd-addon's派工 system prompts with gsd-core standards. This phase modifies the three highest-impact prompts (check, code-review, execute) and the dispatch mechanism to enable Phase 11+ output to be consumed by gsd-core workflows.

## Functional Requirements

### R1: Prompt Output Format Alignment
- **R1.1** prompts/check.md must output canonical `{{PHASE}}-PLAN-CHECK.md` (primary artifact for gsd-core) + versioned audit copy `PLAN-CHECK-{{ITERATION}}.md`; with YAML frontmatter (status/severity/count)
- **R1.2** prompts/code-review.md must output canonical `{{PHASE}}-REVIEW.md` (primary artifact for gsd-core) + versioned audit copy `REVIEW-{{ITERATION}}.md`; with YAML frontmatter (status/severity/count)
- **R1.3** prompts/execute.md must output SUMMARY.md with gsd-core-compliant frontmatter (status: complete|halted, key-files, requirements-completed, optional coverage)
- **R1.4** All three prompts must include YAML frontmatter with status/severity fields

### R2: gsd-core Reference Integration
- **R2.1** prompts/check.md must reference revision-loop.md and thinking-models-verification.md
- **R2.2** prompts/code-review.md must reference thinking-models-verification.md and verification-patterns.md
- **R2.3** prompts/execute.md must reference thinking-models-execution.md
- **R2.4** All prompts must use {{ITERATION}} and {{MAX_ITERATIONS}} variables from gsd-dispatch.sh

### R3: Dispatch Configuration Passing
- **R3.1** gsd-dispatch.sh must accept and validate DISPATCH_DEPTH (quick/standard/deep)
- **R3.2** gsd-dispatch.sh must track ITERATION count and pass to prompts via {{ITERATION}} substitution
- **R3.3** gsd-dispatch.sh must pass {{CONFIG}} block containing depth, iteration, max_iterations to prompts
- **R3.4** dispatch must handle {{DEPTH}}, {{ITERATION}}, {{MAX_ITERATIONS}} substitutions in build_prompt()

### R4: gsd-core Workflow Compatibility
- **R4.1** REVIEW.md must be consumable by gsd-core workflows: execute-phase gate (status: clean|issues_found) and code-review workflow (deterministic path); plan-review-convergence consumes REVIEWS.md (plural, cross-AI consensus) + CYCLE_SUMMARY, not single REVIEW.md
- **R4.2** PLAN-CHECK.md must feed revision-loop framework (check-revise-escalate pattern): `## Issues` + YAML block with dimension/severity/finding/affected_field/suggested_fix
- **R4.3** SUMMARY.md must include gsd-core schema frontmatter: status (complete|halted), key-files, requirements-completed (REQUIRED), coverage (optional); exit_code/timestamp_* are optional fields ignored by gsd-core

## Success Criteria

| Criterion | Acceptance | Verification |
|-----------|-----------|--------------|
| **SC1: All prompts have YAML frontmatter** | check.md, code-review.md, execute.md each include status/severity/count fields | grep in all 3 prompt files confirms frontmatter blocks |
| **SC2: gsd-dispatch.sh passes config blocks** | DISPATCH_DEPTH, ITERATION, MAX_ITERATIONS env vars read and validated | dry-run output shows DRY_RUN: DISPATCH_DEPTH, ITERATION, MAX_ITERATIONS |
| **SC3: {{DEPTH}}, {{ITERATION}} substitutions work** | build_prompt() correctly replaces 4 variables (PHASE, TARGET_DIR, TODAY, CONFIG) | dry-run output shows 0 remaining `{{VAR}}` patterns |
| **SC4: Revision-loop aware** | PLAN-CHECK output references "iteration N of max 3" pattern | grep in generated PLAN-CHECK confirms revision-loop language |
| **SC5: thinking-models references** | All 3 prompts cite gsd-core/references/thinking-models-*.md | grep confirms filenames in prompt text |
| **SC6: Cross-prompt grep verification** | No prompt refers to undefined gsd-core paths; all references resolve | custom grep script finds no "ENOENT" patterns |
| **SC7: Phase 12 unblocking** | Phase 12 code-fixer and verify prompts can depend on Phase 11 outputs | Phase 12 PLAN.md confirms dependency satisfied |

## Scope

### In Scope (High Impact)
- prompts/check.md — revision-loop, frontmatter, {{ITERATION}}
- prompts/code-review.md — frontmatter, {{DEPTH}}, thinking-models reference
- prompts/execute.md — SUMMARY.md frontmatter, thinking-models-execution
- gsd-dispatch.sh — DISPATCH_DEPTH/ITERATION/MAX_ITERATIONS env + build_prompt() substitution

### Out of Scope (Phase 12-13)
- prompts/code-fixer.md (Phase 12)
- prompts/verify.md (Phase 12)
- prompts/plan.md, revise.md, research.md, pattern-map.md (Phase 13)
- revision-loop auto-iteration logic (deferred to Phase 11+ execution)

## Risk & Mitigation

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|-----------|
| Prompt template syntax breaks | Low | High | Test all 3 dry-run, verify DRY_RUN output |
| {{DEPTH}} not recognized by gsd-code-reviewer agent | Medium | High | Confirm agent accepts depth in Phase 11 execute |
| dispatch config substitution incomplete (missing vars) | Medium | Medium | Full grep + negative check in verify task |
| Phases 1-10 still use old prompt format (mixed) | Low | Medium | Phase 11+ only; Phase 1-10 unaffected |

## Dependencies

- **ADR-0002** — Documents Phase 2 alignment specifics
- **ADR-0001** — Version management + state tracking (used by Phase 11 execution)
- **gsd-core/references/revision-loop.md** — Check-Revise-Escalate pattern
- **gsd-core/references/thinking-models-verification.md** — Verification reasoning guidance
- **gsd-core/references/thinking-models-execution.md** — Execution reasoning guidance
- **Phase 11 PLAN.md** — Task breakdown and implementation steps

## Definition of Done

✅ All prompts updated with YAML frontmatter  
✅ gsd-dispatch.sh config block plumbing complete  
✅ {{DEPTH}}, {{ITERATION}}, {{MAX_ITERATIONS}} substitutions verified  
✅ All 5 success criteria PASS via automated + manual verification  
✅ Phase 12 PLAN.md confirms "Phase 11 dependency: satisfied"  
✅ 0 regressions in Phase 1-10 (unchanged prompts)  

