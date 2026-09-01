---
title: Dispatch Log Architecture — Central Audit System Design
date: 2026-08-24
status: design-decision-pending
---

# Dispatch Log Architecture Decision

## Problem Statement

Currently, dispatch logs are scattered across individual projects in `.planning/dispatch-logs/`. There is:
1. No central visibility into dispatch history across projects
2. No automatic correlation with OpenCode session IDs
3. No way to track dispatch failures/interruptions if they're not captured in SUMMARY.md
4. Manual collection required (cronjobs unreliable for interrupted work)

**Goal**: Design a central dispatch audit log system that:
- Captures all dispatch events (success, failure, checkpoint, interruption)
- Maintains a single source of truth in gsd-addon repo
- Works reliably even when dispatch is interrupted mid-way
- Requires minimal manual intervention

---

## Two Architectural Approaches

### Approach A: Auto-Push Architecture

**Assumption**: Dispatch script can always complete and push logs automatically.

**Flow**:
```
gsd-dispatch start
  ↓
Payload execution (success/failure/checkpoint/open-question detected)
  ↓
Write structured log with status + diagnostics
  ↓
Auto-commit + auto-push to gsd-addon/dispatch-logs/
  ↓
Done
```

**Log Format** (assumption-based):
```yaml
dispatch:
  id: "550e8400-e29b-41d4-a716-446655440000"
  opencode_session_id: "claude-session-abc123"
  
execution:
  phase: "9.2"
  mode: "execute"
  status: "success"  # or failed/checkpoint/open-question
  
# Conditional fields (may be empty if status doesn't apply)
if_failed:
  error_type: "idle_timeout"
  playbook_match: "#1"

if_checkpoint:
  question: "Should we refactor X?"
  
if_open_question:
  question_id: "q-123"
```

**Pros**:
- ✅ Fully automated, no user action needed
- ✅ Captures all dispatch states
- ✅ Central log comprehensive

**Cons**:
- ❌ Assumes status types are always populated (wastes space with empty if_xxx fields)
- ❌ If dispatch script gets stuck/killed, log never reaches central repo
- ❌ OpenCode session doesn't automatically expose checkpoint/open-question states
- ❌ Unreliable for interrupted workflows (user's primary concern)

**Risk**: High — assumes dispatch script always completes and can push, which may not be true when OpenCode hangs or is killed.

---

### Approach B: User-Triggered Finalize Architecture

**Assumption**: Dispatch script produces local log; user explicitly finalizes when stopping OpenCode.

**Flow**:
```
gsd-dispatch start
  ↓
Payload execution
  ↓
Local log accumulates events as they occur
  ↓
[User stops OpenCode session]
  ↓
User calls: gsd-dispatch-finalize [--last | dispatch-id]
  ↓
Finalize reads local log, adds metadata, pushes to central repo
  ↓
Done
```

**Log Format** (event-based, only writes what happened):
```yaml
dispatch:
  id: "550e8400-e29b-41d4-a716-446655440000"
  opencode_session_id: "claude-session-abc123"
  
project:
  path: "/Users/bryan/Documents/etf-flow-database"
  phase: "9.2"
  mode: "execute"

# Only actual events, no empty if_xxx fields
events:
  - timestamp: "2026-08-24T10:45:05Z"
    type: "start"
  
  - timestamp: "2026-08-24T10:45:30Z"
    type: "task_complete"
    task: "Task 1: Implement X"
  
  - timestamp: "2026-08-24T10:46:00Z"
    type: "decision_point"
    question: "Should we refactor Y?"
    # Stopped here — user killed OpenCode

final_status: "interrupted"  # success/failed/interrupted
duration_seconds: 55
exit_code: null
```

**Commands**:
```bash
# After stopping OpenCode, user runs one of:
gsd-dispatch-finalize                    # Finalize last dispatch
gsd-dispatch-finalize <dispatch-id>      # Finalize specific dispatch
gsd-dispatch-finalize --last             # Same as first
gsd-dispatch-finalize --status pending   # Show unfinalised dispatches
```

**Output**:
```
✓ Dispatch finalized
- Dispatch ID: 550e8400-e29b-41d4-a716-446655440000
- Duration: 55 seconds
- Status: interrupted (decision point at Task 1)
- Last event: 2026-08-24T10:46:00Z
- OpenCode session: claude-session-abc123
- Saved to: gsd-addon/dispatch-logs/2026-08/550e8400-e29b-41d4-a716-446655440000.yaml
- Central index updated
```

**Pros**:
- ✅ No empty if_xxx fields (event-based, records only what happened)
- ✅ Works even if dispatch script is stuck/killed (local log still exists)
- ✅ User explicitly controls when dispatch is "done"
- ✅ Single command after user stops OpenCode session
- ✅ Reliable for interrupted workflows (user's primary concern)
- ✅ Captures all event types naturally (no assumptions)

**Cons**:
- ❌ Requires user to remember one command (low friction but not fully automatic)
- ❌ If user forgets to finalize, dispatch log stays local (but can query `--status pending`)

**Risk**: Low — only requires local log to exist (doesn't depend on dispatch script completing).

---

## Key Unknowns & Verification Needs

### Unknown 1: OpenCode Session State Visibility
**Question**: When OpenCode stops a session (user kills it), can we reliably detect it?

**Approaches to verify**:
1. OpenCode environment variable tracking (`$CLAUDE_SESSION_ID`, session metadata)
2. OpenCode API calls to check session status
3. Signal handling in local dispatch wrapper (SIGTERM/SIGINT from remote)

**Decision gate**: If OpenCode provides reliable session-stop signals → could support auto-push. If not → User-triggered finalize is safer.

### Unknown 2: Structured Log Format Reliability
**Question**: Will event-based logs (Approach B) capture all necessary information, or do we need assumption-based status fields (Approach A)?

**Test case**: 
- Dispatch reaches a decision point
- User stops OpenCode
- Local log has the decision point event
- Is this enough for diagnostics? Or do we lose context?

**Decision gate**: If event-based logs are sufficient → Use Approach B. If we need richer state → Hybrid (event-based + selective status fields).

### Unknown 3: User Workflow Friction
**Question**: How often do dispatch runs get interrupted mid-way in real usage?

**Data collection needed**:
- Sample 5-10 real dispatch runs across etf-flow-database, soapwavehealing
- Track: success rate, interruption rate, checkpoint frequency
- Measure: Would one `gsd-dispatch-finalize` command feel like an acceptable cost?

---

## Hybrid Compromise (Approach C)

If concerns about both approaches are valid, we could do:

**Execution**:
- Dispatch script always produces a local log (event-based, like Approach B)
- If dispatch completes naturally, auto-push to central repo (like Approach A)
- If dispatch is interrupted, local log remains until user calls `gsd-dispatch-finalize`

**Rationale**: 
- Happy path (success): fully automatic
- Unhappy path (interruption): user-triggered, explicit, reliable

**Cost**: Slightly more code complexity, but combines strengths of both.

---

## Recommended Next Steps

### Phase: Approach Validation (Before Implementation)

1. **OpenCode Session State Inspection** (30 min)
   - Investigate OpenCode environment variables, session metadata
   - Check if session-stop events propagate to local process
   - Verify which signals are available

2. **Event-Based Log Testing** (45 min)
   - Create a mock dispatch scenario with decision point
   - Stop mid-way
   - Evaluate: Is local event log sufficient for diagnosis? Or missing context?

3. **User Workflow Survey** (15 min)
   - Review recent dispatch runs in etf-flow-database, soapwavehealing
   - Measure: interruption rate, success rate, average duration
   - Gut-check: One `gsd-dispatch-finalize` command feels acceptable?

### Decision Criteria

| Criterion | Favors Approach A | Favors Approach B | Favors Approach C |
|-----------|-------------------|-------------------|-------------------|
| OpenCode session-stop signal available | ✅ | ❌ | ⚠️ (partial) |
| Event-based logs capture sufficient context | ❌ | ✅ | ✅ |
| Dispatch interruptions are rare | ✅ | ⚠️ | ✅ |
| User accepts one manual command | ⚠️ | ✅ | ✅ |
| Implementation simplicity | ✅ | ⚠️ | ❌ |

---

## Questions for Discussion

1. **Session state**: Can we detect when OpenCode kills a session? (affects Approach A feasibility)
2. **Event richness**: Are event-based logs sufficient, or do we need status fields? (affects Approach B accuracy)
3. **Interruption frequency**: How often do real dispatches get interrupted? (affects user friction trade-off)
4. **Central repo**: Is auto-push + occasional `gsd-dispatch-finalize` acceptable? (Approach C trade-off)

---

## File Locations

- **Design doc**: `.planning/spikes/dispatch-log-architecture.md` (this file)
- **Next**: Integrate into Phase 8.3 or Phase 9 DISCUSS phase
- **Implementation**: Phase 8.3 or Phase 9 PLAN (pending architecture decision)
