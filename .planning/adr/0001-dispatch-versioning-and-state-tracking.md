---
status: Proposed
date: 2026-09-02
deciders: bryan
---

# ADR-0001: Dispatch System v2 — Versioning & State Tracking

## Context

The gsd-addon派工 system (gsd-dispatch.sh) currently executes multiple work modes (research, plan, check, revise, execute, code-review, verify) but lacks three critical capabilities that gsd-core has standardized:

1. **Version Management** — Each plan-check or code-review produces a single file (PLAN-CHECK.md, REVIEW.md). When a second check or review runs in a later session, it overwrites the previous output with no history.
   - Problem: No audit trail of iterations
   - Problem: Session resumption doesn't know "check ran 2 times already"
   - Gsd-core standard: revision-loop.md specifies max 3 iterations with history

2. **State Tracking** — _phase-state.json exists but is not fully utilized.
   - Currently: Manually created, not auto-populated during dispatch
   - Needed: Track plan_check_count, code_review_count, iteration status, blockers resolved

3. **Auto-Iteration** — Dispatcher cannot automatically loop: check → revise → recheck.
   - Currently: User must manually run MODE=revise, then MODE=check again
   - Gsd-core standard: revision-loop.md implements Check-Revise-Escalate (max 3 cycles)

## Problem Statement

Without these capabilities:
- Phase 11+ cannot use派工 system as the single source of truth for iteration history
- New sessions cannot resume mid-check (pausework/resumework exists, but state is opaque)
- Manual re-running increases error risk and doesn't follow gsd-core's revision-loop standard

## Decision

Implement three upgrades to gsd-dispatch.sh to align派工 system with gsd-core standards:

### 1. Version Management
- Rename output files with iteration numbers
  - PLAN-CHECK-01.md, PLAN-CHECK-02.md, PLAN-CHECK-03.md
  - REVIEW-01.md, REVIEW-FIX.md, REVIEW-RECHECK.md
- Add `{{ITERATION}}` variable to prompts/check.md and prompts/code-review.md
- Increment version number automatically from _phase-state.json

### 2. State Tracking (_phase-state.json)
- Auto-create on first dispatch for each phase
- Populate during dispatch:
  ```json
  {
    "phase": 11,
    "status": "in_plan_check",
    "plan_check_count": 2,
    "plan_check_next": 3,
    "code_review_count": 0,
    "code_review_next": 1,
    "blockers_resolved": 12,
    "warnings_addressed": 8,
    "last_check_timestamp": "2026-09-02T15:30:00Z"
  }
  ```
- Read by gsd-dispatch.sh to determine next version number
- Updated after each check/review completes

### 3. Auto-Iteration (revision-loop framework)
- Implement check-revise-recheck loop in gsd-dispatch.sh
- After MODE=check completes:
  - Parse PLAN-CHECK-XX.md for issue count (BLOCKER + WARNING)
  - If 0 issues: accept, exit
  - If issues found AND iteration < 3:
    - Trigger MODE=revise automatically
    - Run MODE=check again (increment iteration)
    - Loop back
  - If iteration >= 3 AND issues remain: escalate to user

### Implementation Scope
- Modify: gsd-dispatch.sh (dispatch loop, state management)
- Modify: prompts/check.md, prompts/code-review.md (add {{ITERATION}})
- Modify: gsd-dispatch-finalize.sh (optional: track iterations in manifest)
- Create: .planning/adr/ (this document)
- No changes to gsd-core, no new phases yet

## Consequences

### Positive
-派工 system fully aligns with gsd-core's revision-loop standard
- Version history becomes auditable (all checks/reviews preserved)
- Session resumption can read _phase-state.json and understand progress
- Auto-iteration reduces manual work and error risk
- Phase 11+ can confidently use派工 as the canonical tool

### Negative
- gsd-dispatch.sh becomes more complex (loop logic, state management)
- All future phases must account for multiple check/review files
- Initial migration: old phases have single files, new phases have versioned files (mixed during transition)

### Risk
- Loop stall detection: must ensure issue count decreases or escalate quickly (3-cycle cap mitigates)
- Backward compatibility: pausework/resumework must read new _phase-state.json format

## Alternatives Considered

### A1: Make versioning a separate Phase
- Create Phase 11: "Dispatch System v2"
- Write PLAN.md, do full code-review, verify cycle
- Cleaner handoff, formal gate
- **Rejected**: Simpler to ship as ADR-driven local change; can always formalize as Phase 12 if major refactor needed

### A2: Use only session-based state (pausework/resumework)
- Don't persist _phase-state.json
- Let pausework track everything
- **Rejected**: Doesn't solve file versioning; leaves派工 system opaque to inspection

### A3: Keep single files, add timestamps
- PLAN-CHECK-20260902-143000.md (timestamp instead of sequence)
- Avoids incrementing logic
- **Rejected**: Sequence numbers are clearer; easier to scan history; matches gsd-core pattern

## Decision Rationale

Versioning + state tracking + auto-iteration are the three missing pieces that prevent派工 system from being gsd-core-compliant. Implementing all three together keeps the system coherent. Doing this as ADR (not a formal Phase) allows Phase 11+ to benefit immediately without blocking on a planning cycle.

## Next Steps

1. **Research** — Audit gsd-dispatch.sh loop structure, identify state mutation points
2. **Plan** — Design state-machine (check → parse → decide → revise → recheck)
3. **Implement** — Modify gsd-dispatch.sh, test with Phase 11
4. **Verify** — Run Phase 11 派工 with versioning + auto-iteration enabled
5. **Optional** — If major, later formalize as Phase 12 "Dispatch Hardening"

## References

- gsd-core/references/revision-loop.md — Standard check-revise-escalate pattern
- gsd-addon/scripts/gsd-dispatch.sh — Current派工 implementation
- gsd-addon/.planning/phases/10-dispatch-audit-hardening/ — Phase 10 context (manifest, finalize already exist)

---

**Decision Date**: 2026-09-02  
**Approved By**: [pending review]  
**Status**: Proposed → Accepted (pending Phase 11 validation)
