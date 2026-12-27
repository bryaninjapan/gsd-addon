---
status: active
phase: 13-dispatch-prompts-alignment-polish
related: ADR-0002
depends_on: Phase 11, Phase 12
---

# Phase 13 Requirements — Dispatch Prompts Alignment (Phase 4: Polish)

## Overview

Phase 13 implements **Phase 4 (Polish)** of ADR-0002, aligning the remaining prompts (plan, revise, research, pattern-map) with gsd-core standards and completing the revision-loop framework.

**Dependencies**: Phase 11 (high-impact alignment) and Phase 12 (code-fixer/verify) must be complete. Phase 13 builds on top of aligned infrastructure.

## Functional Requirements

### R1: Remaining Prompt Alignment
- **R1.1** prompts/plan.md — add revision-loop awareness (`{{ITERATION}} of {{MAX_ITERATIONS}}` language)
- **R1.2** prompts/revise.md — add planner-revision.md reference, loop contract, revision strategy
- **R1.3** prompts/research.md — add thinking-models-research.md reference, research methodology
- **R1.4** prompts/pattern-map.md — align with agent-contracts.md or sketch-variant-patterns.md

### R2: Revision-Loop Framework Completion
- **R2.1** Directly participating prompts (plan, revise, check, code-review, code-fixer) implement the revision-loop contract; research and pattern-map prompts maintain phase-specific separation of responsibilities while aligning with gsd-core standards.
- **R2.2** PLAN.md → PLAN-CHECK.md → (REVISE → PLAN-CHECK)* cycle documented
- **R2.3** Iteration counter visible in all outputs: "Iteration N of max 3"
- **R2.4** Prompts explicitly handle "iteration limit reached" scenario (escalate to user)

### R3: Consistency Across Prompts
- **R3.1** All prompts use consistent YAML frontmatter structure (if applicable)
- **R3.2** All prompts cite gsd-core/references/ appropriately for their function
- **R3.3** No undefined {{VARIABLES}} across all prompts (only supported variables: PHASE, TARGET_DIR, TODAY, PHASE_SECTION, DEPTH, ITERATION, MAX_ITERATIONS, CONFIG)
- **R3.4** Prompt naming aligns with gsd-core workflow names (plan, revise, research, pattern-map)

### R4: Design Pattern Integration
- **R4.1** pattern-map.md references gsd-pattern-mapper agent contract
- **R4.2** research.md aligns with gsd-phase-researcher expectations
- **R4.3** revise.md follows planner-revision.md loop strategy
- **R4.4** plan.md integrates with revision-loop.md check-revise-escalate

## Success Criteria

| Criterion | Acceptance | Verification |
|-----------|-----------|--------------|
| **SC1: All 8 prompts aligned** | plan, revise, research, pattern-map each cite gsd-core references | grep in all 4 prompts confirms filenames |
| **SC2: Revision-loop framework** | Loop-participating prompts reference iteration tracking and revision-loop contract; PLAN-CHECK loop cycle visible | grep confirms iteration and loop contract in loop prompts |
| **SC3: No {{VARIABLES}} pollution** | No undefined `{{VAR}}` beyond the 8 supported variables (PHASE, TARGET_DIR, TODAY, PHASE_SECTION, DEPTH, ITERATION, MAX_ITERATIONS, CONFIG) | grep shows 0 undefined vars |
| **SC4: gsd-core references integrated** | plan→planner.md, revise→planner-revision.md, research→thinking-models-research.md, pattern-map→pattern-mapper | grep confirms all references |
| **SC5: Iteration limit handling** | Prompts explicitly mention "iteration 3 reached; escalate to user" scenario | grep for escalate language |
| **SC6: YAML consistency** | Frontmatter fields consistent across all prompts (where applicable) | manual inspection + schema validation |
| **SC7: E2E revision-loop test** | Full check-revise-recheck cycle works: PLAN → CHECK → REVISE → CHECK → verification PASS | execute Phase 13 test scenario / dry-run cycle |

## Scope

### In Scope (Remaining Prompts)
- prompts/plan.md — revision-loop awareness, planner.md reference
- prompts/revise.md — planner-revision.md reference, loop contract
- prompts/research.md — thinking-models-research.md reference
- prompts/pattern-map.md — pattern-mapper agent contract alignment

### Out of Scope
- Creating NEW prompts (all 8 prompts now exist from Phase 11-13)
- Dispatch system auto-iteration (implemented in Phase 11+ execution)
- gsd-dispatch.sh enhancements (infrastructure complete from Phase 11)

## Risk & Mitigation

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|-----------|
| pattern-map reference document not found in gsd-core | Low | Medium | Phase 13 PLAN includes lookup: verify gsd-core/references/pattern-mapper.md exists |
| research.md conflicts with existing research mode assumptions | Medium | Medium | Review Phase 8+ research outputs; ensure backward compatibility |
| revise.md loop contract contradicts existing PLAN.md expectations | Low | High | Coordinate with planner.md; ensure revise loops only increment iteration count |
| Iteration limit handling creates deadlocks (user can't escape) | Low | High | Include explicit "contact maintainer" language; never infinite loop |

## Dependencies

- **Phase 11** (must be complete) — Provides high-impact alignment, config passing
- **Phase 12** (must be complete) — code-fixer/verify modes operational
- **ADR-0002** — Phase 4 scope & polish specifications
- **gsd-core/workflows/plan-phase.md** — Planner invocation, revision-loop integration
- **gsd-core/workflows/planner-revision.md** — Revision strategy & loop contract
- **gsd-core/references/thinking-models-research.md** — Research reasoning guidance
- **gsd-core/references/revision-loop.md** — Check-revise-escalate standard
- **gsd-core/agent-contracts.md** — pattern-mapper, gsd-phase-researcher, gsd-planner contracts

## Definition of Done

✅ All 4 remaining prompts (plan, revise, research, pattern-map) aligned  
✅ Revision-loop framework complete across loop-participating prompts (plan, revise, check, code-review, code-fixer), with research and pattern-map aligned to respective gsd-core contracts  
✅ No undefined {{VARIABLES}} in any prompt  
✅ All 7 success criteria PASS  
✅ E2E revision-loop test (check → revise → recheck cycle) succeeds  
✅ gsd-core references integrated and verified  
✅ 0 regressions in Phase 11-12 outputs  

