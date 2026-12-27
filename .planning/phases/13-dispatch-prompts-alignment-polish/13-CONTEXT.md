---
status: active
phase: 13-dispatch-prompts-alignment-polish
---

# Phase 13 Context — Revision-Loop Polish & Final Alignment

## Problem Statement

Phases 11-12 align high-impact prompts (check, code-review, execute) and create code-fixer/verify. However, four remaining prompts (plan, revise, research, pattern-map) are still hand-written without systematic gsd-core alignment.

**Impact**: While派工 system now has versioned outputs and config passing, the full revision-loop cycle is incomplete:
- PLAN.md doesn't reference revision-loop
- REVISE.md doesn't implement loop contract
- RESEARCH.md doesn't cite thinking-models-research
- PATTERN-MAP.md doesn't align with pattern-mapper agent

**Result**: Phase 11+ can execute check-revise-recheck cycle, but prompts don't guide agents through the pattern correctly.

## Design Decisions (LOCKED)

### D1: Revision-Loop Awareness in All Prompts (LOCKED — ADR-0002)
**Decision**: Directly participating prompts (plan, revise, check, code-review, code-fixer) must explicitly implement the revision-loop contract (referencing revision-loop.md / planner-revision.md and iteration language); research and pattern-map prompts maintain phase-specific separation of responsibilities while aligning with their gsd-core agent contracts.

**Rationale**: gsd-core's revision-loop.md defines the check-revise-escalate pattern (max 3 iterations). Prompts directly participating in the planning/revision/review cycle must be aware they operate within this loop.

**How Applied in Phase 13**:
- PLAN.md: "This plan will be checked. If blockers found, it will be revised and rechecked (max 3 times)."
- REVISE.md: "Revising plan based on iteration N of 3. If still issues at iteration 3, plan escalates to user."
- CHECK.md (from Phase 11): "This is iteration N of max 3 check cycles."
- Other prompts: Reference revision-loop contextually where relevant

### D2: Revision-Loop Cycle Visibility (LOCKED — ADR-0002)
**Decision**: Every prompt that outputs a file must mark iteration: "Iteration N of max 3" in output file.

**Rationale**: Users and downstream tools need to see iteration count to understand:
- Is this the first check or the third?
- Are we approaching the iteration limit?
- Should we escalate if blockers remain?

**How Applied**: 
- PLAN-CHECK-1.md, PLAN-CHECK-2.md, PLAN-CHECK-3.md (from Phase 11)
- REVIEW-1.md, REVIEW-2.md (from Phase 11)
- REVISION-SUMMARY.md (from revise.md) includes "Revision N of max 2"

### D3: Escalation at Iteration Limit (LOCKED — gsd-core pattern)
**Decision**: Prompts must NOT automatically loop at iteration 3. Instead, report issues and explicitly ask user to escalate.

**Rationale**: 
- After 3 check cycles, if blockers remain, something is wrong (unclear requirements, conflicting constraints)
- Auto-loop would create infinite loops or stale cycles
- gsd-core pattern: check → revise → check → escalate (not check → revise → check → loop again)

**How Applied in Phase 13**:
- CHECK prompt (Phase 11): "If iteration 3 still has blockers, escalate via 'MODE=escalate' or manual review"
- REVISE prompt (Phase 13): "If this is revision 2 and blockers remain, do NOT loop again; flag for escalation"
- Output includes: "Iteration 3/3 — escalation required" (not "loop back")

### D4: Research Prompt Integration (LOCKED — ADR-0002)
**Decision**: prompts/research.md must cite thinking-models-research.md and follow gsd-phase-researcher workflow.

**Rationale**: Research mode (MODE=research) calls gsd-phase-researcher agent. Agent needs gsd-core thinking guidance to structure research output properly.

**How Applied in Phase 13**:
1. research.md opens with: "This prompt guides gsd-phase-researcher per gsd-core/workflows/plan-phase.md §2.3 and thinking-models-research.md"
2. Includes research methodology section referencing thinking-models
3. Output (RESEARCH.md) structure follows gsd-core spec: research questions, findings, synthesis, confidence levels

### D5: Pattern-Map Reference Strategy (LOCKED — ADR-0002)
**Decision**: prompts/pattern-map.md references either:
- gsd-core/agent-contracts.md (pattern-mapper section), OR
- gsd-core/references/sketch-variant-patterns.md (if it exists)

**Rationale**: pattern-map mode calls gsd-pattern-mapper. Need to cite agent's contract so pattern-mapper knows what's expected.

**How Applied in Phase 13**:
1. PLAN.md includes fallback logic:
   ```
   If gsd-core/agent-contracts.md exists: cite pattern-mapper section
   Else: cite sketch-variant-patterns.md (or document as future work)
   ```
2. No blocking — Phase 13 doesn't need pattern-map to be perfect, just aligned

## Implementation Constraints

### C1: No Breaking Changes to Phase 11-12 Outputs
Phase 13 modifies only prompts/plan.md, prompts/revise.md, prompts/research.md, prompts/pattern-map.md.

**Constraint**: Phase 11-12 PLAN.md, REVIEW.md, SUMMARY.md, code-fixer.md, verify.md files are READ-ONLY for Phase 13.

**Why**: Phase 11 outputs are already being consumed by Phase 12 (code-fixer reads REVIEW.md). Changing format mid-stream breaks chains.

### C2: Iteration Tracking Across Loop Prompts
Dispatch scripts provide {{ITERATION}} and {{MAX_ITERATIONS}} to prompts. Note that `scripts/gsd-dispatch.sh` is a 17-line router shim, while `build_prompt()` is implemented in `scripts/gsd-dispatch-opencode.sh:426` and `scripts/gsd-dispatch-hermes.sh:81`.

**Constraint**: Revision-loop participating prompts require iteration tracking and limits.

**Mitigation**: Dispatch `build_prompt()` natively supports {{ITERATION}} and {{MAX_ITERATIONS}} across dispatch runs.

### C3: No Undefined {{VARIABLES}}
Phase 13 must NOT introduce new undefined {{VARIABLES}} beyond the 8 native variables supported by `build_prompt()` in `scripts/gsd-dispatch-opencode.sh:426` and `scripts/gsd-dispatch-hermes.sh:81` (PHASE, TARGET_DIR, TODAY, PHASE_SECTION, DEPTH, ITERATION, MAX_ITERATIONS, CONFIG).

**Constraint**: If prompts need additional context, they must pass via the CONFIG block, not new undefined variables.

**Why**: Adding new variables to build_prompt() requires dispatch code changes; Phase 13 focus is prompt template alignment.

### C4: Revision Prompt Has Loop Awareness
prompts/revise.md is invoked by派工 after PLAN-CHECK finds issues. Revise prompt must know:
- What iteration are we on? (access {{ITERATION}})
- Did the previous check find N blockers? (can read PLAN-CHECK-N.md)
- Should we loop or escalate? (logic in revise.md)

**Constraint**: Revise prompt cannot auto-loop. Must return revised PLAN.md; dispatch script decides whether to recheck.

## Reference Material

### gsd-core Workflows (Direct References)
- `gsd-core/workflows/plan-phase.md` §2.3 — plan invocation, research integration
- `gsd-core/workflows/plan-phase.md` §7.8 — revision-loop, planner-revision integration
- `gsd-core/references/revision-loop.md` — Check-revise-escalate standard, iteration limit
- `gsd-core/workflows/planner-revision.md` — Revision strategy, loop contract

### gsd-core References
- `gsd-core/references/thinking-models-research.md` — Research reasoning guidance
- `gsd-core/agent-contracts.md` (or `references/pattern-mapper.md`) — pattern-mapper expectations

### gsd-addon Local References
- `ADR-0002` — Phase 4 (polish) scope & specifications
- `11-PLAN.md`, `11-CONTEXT.md`, `11-REQUIREMENT.md` — Phase 11 output assumptions
- `12-PLAN.md`, `12-CONTEXT.md`, `12-REQUIREMENT.md` — Phase 12 dependencies
- `prompts/check.md` (Phase 11), `prompts/code-review.md` (Phase 11), `prompts/execute.md` (Phase 11) — Reference for revision-loop language
- `prompts/code-fixer.md` (Phase 12), `prompts/verify.md` (Phase 12) — Reference for iteration handling

## Verification Strategy

Phase 13 verification must confirm:

1. **Revision-Loop Awareness**: Loop-participating prompts cite revision-loop.md / planner-revision.md explicitly (grep for reference)
2. **Iteration Language**: All outputs include "Iteration N of 3" or similar (grep in generated files)
3. **Escalation Logic**: Prompts don't auto-loop at iteration 3; they escalate (text inspection)
4. **Research Integration**: research.md follows gsd-phase-researcher pattern (output structure check)
5. **Pattern-Map Reference**: pattern-map.md cites agent-contracts or sketch-variant-patterns (grep)
6. **No Undefined Variables**: All prompts use only supported variables (PHASE, TARGET_DIR, TODAY, PHASE_SECTION, DEPTH, ITERATION, MAX_ITERATIONS, CONFIG)
7. **E2E Revision Loop**: Full check → revise → check cycle works end-to-end via dry-run simulation (execute test scenario)

## Open Questions

**Q1: Does gsd-core/references/pattern-mapper.md exist?**
- **Answer** (from Phase 13 PLAN.md research): Check in gsd-core. If not, cite agent-contracts.md pattern-mapper section or sketch-variant-patterns.md
- **Action**: Phase 13 PLAN.md includes explicit lookup task

**Q2: Should revise.md accept "skip escalation" override from user?**
- **Answer**: No. Phase 13 revise.md always escalates at iteration 3. Escalation policy (verification-overrides.md) is a later feature.
- **Documented In**: Phase 13 CONTEXT.md (this file)

