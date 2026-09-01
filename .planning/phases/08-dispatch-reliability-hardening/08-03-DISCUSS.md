---
phase: 8
wave: 3
title: "Dispatch Audit Log Architecture — Wave 3 Planning Discussion"
date: 2026-08-24
status: pending-decision
---

# Phase 8 Wave 3: Dispatch Central Audit Log System

## Context

Phases 8.1-8.2 completed:
- ✅ Debug log visibility (08-01)
- ✅ Pattern-map mode + Idle timeout (08-02)

Remaining issue: **Dispatch logs scattered across projects, unreliable collection for cross-project analysis.**

This discussion captures two architectural approaches for Phase 8.3 or Phase 9, pending decision on OpenCode session state handling and user workflow friction.

---

## Problem

Current state:
- Each project's `.planning/dispatch-logs/` is isolated
- gsd-addon has no central visibility into dispatch history
- No reliable way to correlate OpenCode session ID with dispatch outcomes
- Manual collection (cronjob) unreliable for interrupted work
- If dispatch is killed mid-way, log may not reach central repo

Required behavior:
- Capture all dispatch events (success, failure, checkpoint, interruption)
- Central source of truth in gsd-addon repo
- Works reliably even when dispatch is interrupted
- Minimal manual overhead

---

## Two Candidate Approaches

See **`.planning/spikes/dispatch-log-architecture.md`** for full design.

### Approach A: Auto-Push (Dispatch Script Always Completes)

**Assumption**: Dispatch script always finishes and can push logs.

**Mechanism**:
```
Dispatch executes → Write structured log → Auto-commit/push to central repo
```

**Log format** (status-based with optional fields):
```yaml
dispatch:
  id: "..."
  opencode_session_id: "..."
  
execution:
  phase: "9.2"
  mode: "execute"
  status: "success"  # or failed/checkpoint/open-question
  
# Conditional fields (may be empty)
if_failed:
  error_type: "..."
if_checkpoint:
  question: "..."
if_open_question:
  question_id: "..."
```

**Pros**: Fully automatic, comprehensive

**Cons**: 
- Assumes status types always populated (wasteful)
- Fails if dispatch script is stuck/killed
- Unreliable for interrupted workflows

---

### Approach B: User-Triggered Finalize (Local Log → Manual Push)

**Assumption**: Dispatch script produces local log; user explicitly finalizes on stop.

**Mechanism**:
```
Dispatch starts → Local log accumulates events → [User stops OpenCode]
→ User calls: gsd-dispatch-finalize → Central push
```

**Log format** (event-based, only writes actual events):
```yaml
dispatch:
  id: "..."
  opencode_session_id: "..."

project:
  phase: "9.2"
  mode: "execute"

events:
  - timestamp: "2026-08-24T10:45:05Z"
    type: "start"
  - timestamp: "2026-08-24T10:45:30Z"
    type: "task_complete"
  - timestamp: "2026-08-24T10:46:00Z"
    type: "decision_point"
    question: "Should we refactor Y?"

final_status: "interrupted"  # success/failed/interrupted
exit_code: null
```

**Pros**:
- No empty if_xxx fields
- Works even if script is stuck/killed
- Captures interruptions reliably
- Explicit user control ("done")

**Cons**:
- Requires one manual command (`gsd-dispatch-finalize`)
- Low friction but not fully automatic

---

## Key Unknowns Blocking Decision

### Unknown 1: OpenCode Session State Propagation
**Can we detect when user kills OpenCode session?**

Current knowledge:
- OpenCode sets `$CLAUDE_SESSION_ID` environment variable
- Unclear if session-stop events propagate to local process
- Unclear if signals (SIGTERM, SIGINT) are available in dispatch wrapper

**Verification needed** (15-30 min):
- Inspect OpenCode environment variables during execution
- Check if killing remote OpenCode session triggers local signal
- Evaluate reliability of session-state detection

**Impact**:
- If YES → Approach A (auto-push) becomes viable
- If NO → Approach B (user-triggered) is safer

---

### Unknown 2: Event-Based Log Sufficiency
**Are event-based logs enough for diagnosis, or do we need status fields?**

Current knowledge:
- Approach B uses event-based logs (only what happened)
- Approach A uses status fields (may be empty)

**Verification needed** (30-45 min):
- Simulate dispatch reaching decision point then stopping
- Evaluate: Can we diagnose/categorize from local event log alone?
- Missing context? (dispatch mode, task state, decision options)

**Impact**:
- If SUFFICIENT → Approach B is complete
- If INSUFFICIENT → Need hybrid (events + selective status fields)

---

### Unknown 3: Real Dispatch Interruption Rate
**How often do real dispatches get interrupted mid-way?**

Current knowledge:
- User mentions frequent interruption (projects abandoned mid-task)
- Unclear if this affects dispatch runs specifically

**Verification needed** (15 min):
- Review recent dispatch runs in etf-flow-database, soapwavehealing
- Measure: success rate, early-stop rate, avg duration
- Estimate: User friction of one `gsd-dispatch-finalize` command

**Impact**:
- If HIGH interruption rate → Approach B is worth friction cost
- If LOW → Approach A's automation may outweigh Approach B's reliability

---

## Hybrid Option (Approach C)

If concerns about both approaches are valid:

**Combine strengths**:
- Dispatch script produces local event-based log
- If script completes naturally → auto-push (like Approach A)
- If interrupted → local log remains until user calls `gsd-dispatch-finalize` (like Approach B)

**Rationale**: 
- Happy path: automatic
- Unhappy path: explicit, reliable

**Trade-off**: Slightly more complex implementation, but covers both cases.

---

## Decision Roadmap

### Before Planning Phase 8.3/9

1. **Verify OpenCode session-stop detection** (30 min)
   - Can local process know when remote OpenCode session dies?
   - How reliably? What signals are available?

2. **Test event-based log sufficiency** (45 min)
   - Create mock dispatch → stop mid-way
   - Evaluate: Is local event log diagnostically sufficient?
   - What context is lost, if any?

3. **Measure real dispatch patterns** (15 min)
   - How often are dispatches interrupted vs. completed?
   - User friction assessment: One command acceptable?

### Architecture Decision Criteria

| Criterion | Favors A | Favors B | Favors C |
|-----------|----------|----------|----------|
| Session-stop signal available | ✅ | ❌ | ⚠️ |
| Event logs capture full context | ❌ | ✅ | ✅ |
| Dispatch interruptions are rare | ✅ | ⚠️ | ✅ |
| User accepts manual command | ⚠️ | ✅ | ✅ |
| Implementation simplicity | ✅ | ⚠️ | ❌ |
| Works for interrupted workflows | ❌ | ✅ | ✅ |

---

## Recommendation for Phase 8.3 or 9 PLAN

**Don't plan implementation yet.** Instead:

### Phase 8.3: Architecture Validation Sprint (Recommended)
- **Goal**: Answer the three unknowns
- **Output**: Final decision on Approach A/B/C
- **Duration**: 2-3 hours
- **Deliverable**: `dispatch-log-architecture-VERIFIED.md` with decision

### Then Phase 9 or Later: Implementation
- Once architecture is decided, plan and execute implementation
- Could be Wave 1 of Phase 9 (before ScheduleWakeup work)
- Or standalone Phase 8.3 between Phase 8.2 and Phase 9

---

## Related Documents

- **Design doc**: `.planning/spikes/dispatch-log-architecture.md`
- **Spike context**: GSD-Addon dispatch system improvements (Phase 8 total)
- **Issue**: Scattered logs, unreliable multi-project analysis

---

## Questions for Discussion

1. Have you seen OpenCode session-stop signals propagate to local processes?
2. Do you think event-based logs would give enough diagnostics?
3. How often do your dispatch runs get interrupted vs. completed successfully?
4. Would you be comfortable with one `gsd-dispatch-finalize` command per stopped dispatch?
5. Which approach (A/B/C) feels most aligned with your workflow?
