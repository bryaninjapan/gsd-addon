---
phase: 09
wave: 1
title: "Phase 09 Wave 1 — Dispatch Central Audit Log Tracer Context"
date: 2026-08-24
status: ready-for-research
---

# Phase 09 Wave 1 Context — Dispatch Central Audit Log System

## Executive Summary

**Goal**: Complete派工 → finalize → 本地 YAML event log end-to-end flow (Tracer)

**Architecture**: 方案 B (Manual Finalize)
- 派工脚本**无法自动判断派工完成**（checkpoint/open-question/user-kill 无法自动检测）
- 用户显式调用 `gsd-dispatch-finalize` 通知系统派工已停止
- Finalize 读本地 manifest + events，生成结构化 YAML event log

**Scope**: Wave 1 only — basic end-to-end flow, no concurrency testing, no container pushes

**Success**: gsd-addon 派工 → finalize --dry-run → 本地 event YAML 生成 ✓

---

## Locked Decisions (from 08-03-DISCUSS-FINAL.md)

### D1: Architecture Choice — 方案 B (Manual Finalize) ✅
- **Why**: Dispatch script cannot auto-detect completion status (checkpoint/open-question/user_kill)
- **Flow**: 
  ```
  gsd-dispatch <phase> <mode>  (派工脚本产生 manifest + events)
    ↓
  [User stops OpenCode]
    ↓
  gsd-dispatch-finalize --dry-run (生成本地 event YAML)
    ↓
  Output: .planning/dispatch-logs/<phase>-<dispatch-id>.yaml
  ```

### D2: Log Purpose — "了解為什麼卡住，把 Golden Path 和 Playbook 更好地運用起來" ✅
- Not "log everything"
- Not "detailed technical logs"
- **Events should map to Golden Path 7 stages** + Playbook triggers
- Quick diagnostic + decision traceability

### D3: Central Repo — Separate dispatch-logs repo (not gsd-addon main) ✅
- Phase 09: Local only (no push)
- Phase 11: Central repo + multi-project aggregation

---

## Data Structures (Design Assumptions)

### Manifest.json (Dispatch Metadata)

**Location**: `.planning/soldier-logs/phase-<PHASE>-<TIMESTAMP>.manifest.json`

**Structure** (created by gsd-dispatch at start; finalized by gsd-dispatch-finalize):
```json
{
  "dispatch": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "session_id": "claude-session-abc123",
    "project": "gsd-addon",
    "phase": "9",
    "mode": "execute",
    "wave": 1,
    "timestamp_start": "2026-08-24T10:45:00Z",
    "timestamp_end": null,
    "status": "in_progress"
  }
}
```

**Status values**: `in_progress` → `completed` / `failed` / `interrupted` / `checkpoint`

**Note**: `timestamp_end` + `status` filled by `gsd-dispatch-finalize` when finalizing

---

### Event Log YAML (Dispatch Events)

**Location**: `.planning/dispatch-logs/phase-<PHASE>-<dispatch-id>.yaml` (created by finalize)

**Design Principle**: Only record events that actually occurred (no empty fields)

**Structure**:
```yaml
dispatch:
  id: "550e8400-..."
  session_id: "claude-session-..."
  project: "gsd-addon"
  phase: "9"
  mode: "execute"
  wave: 1
  timestamp_start: "2026-08-24T10:45:00Z"
  timestamp_end: "2026-08-24T10:50:00Z"
  final_status: "interrupted"  # success/failed/interrupted/checkpoint

events:
  - timestamp: "2026-08-24T10:45:05Z"
    type: "dispatch_start"
    
  - timestamp: "2026-08-24T10:45:10Z"
    type: "golden_path_stage_start"
    stage: "5-execute"  # 1-research, 2-plan, 3-check, 4-revise, 5-execute, 6-code-review, 7-verify
    
  - timestamp: "2026-08-24T10:46:00Z"
    type: "decision_point"
    decision_type: "checkpoint"  # or "open_question"
    playbook_applies: "1-execute-recovery"  # [1-execute-recovery, 2-code-review-recovery, 3-verify-recovery, 4-dispatch-failure-diagnosis]
    
  - timestamp: "2026-08-24T10:47:00Z"
    type: "error_detected"
    error_type: "idle_timeout"  # or "exit_1", "git_error", "opencode_hang"
    playbook_applies: "4-dispatch-failure-diagnosis"
    
  - timestamp: "2026-08-24T10:50:00Z"
    type: "dispatch_end"
    final_status: "interrupted"

artifacts:
  manifest: ".planning/soldier-logs/phase-9-20260824-104500.manifest.json"
  phase_log: ".planning/soldier-logs/phase-9-20260824-104500.log"
  debug_log: ".planning/soldier-logs/phase-9-20260824-104500-debug.log"
```

**Event Types** (Wave 1 scope):
1. `dispatch_start` — 派工开始
2. `golden_path_stage_start` — 进入某个 Golden Path 阶段
3. `decision_point` — 遇到 checkpoint 或 open-question
4. `error_detected` — 派工失败/超时/错误
5. `dispatch_end` — 派工结束

**Note**: Other event types (precondition_check, etc.) deferred to Phase 10

---

## Multi-Source Log Aggregation

### Phase 09 Wave 1 Scope (Local Only)

| Source | Purpose | Phase 09 Action |
|--------|---------|-----------------|
| `.planning/soldier-logs/phase-*.log` | Dispatch script stdout | ✅ Parse for status |
| `.planning/soldier-logs/phase-*-debug.log` | OpenCode debug output (Phase 08) | ✅ Reference for diagnostics |
| `manifest.json` | Dispatch metadata | ✅ Create + finalize |
| `tmp/.claude/.../tasks/*.output` | OpenCode task output | ❓ **TBD** — Research to verify |

**Decision**: Phase 09 Wave 1 focuses on **local `.planning/` sources only**. Multi-project + central repo aggregation deferred to Phase 11.

---

## Key Unknowns (To Be Verified in RESEARCH)

### U1: OpenCode Session ID Extraction ❓
- How to reliably get `session_id` from OpenCode?
- Environment variable? Output flag? OpenCode metadata?
- **Action**: RESEARCH to check Phase 08 findings + OpenCode docs

### U2: tmp/.output File Role ❓
- Location: `/private/tmp/claude-501/-Users-bryan-Documents-gsd-addon/.../tasks/bj7pejup1.output`
- Content/purpose unclear
- **Decision for Wave 1**: Ignore; Phase 10 may need it for multi-source aggregation
- **Action**: RESEARCH to document structure if relevant

### U3: SUMMARY.md Generation ✅ (Verified in 08-03-DISCUSS)
- OpenCode (soldier) generates SUMMARY.md
- Contains execution results + decisions
- **Use**: Parse for `decision_point` + `error_detected` events
- **Confidence**: High (already shipping in Phase 08)

### U4: Concurrent Dispatch Safety ❓
- Same-project multi-wave dispatch (Wave 1-4 parallel)?
- Will manifest/finalize handle it?
- **Decision for Wave 1**: Single-wave only; Phase 10 tests concurrency
- **Action**: Phase 10 E2E testing with multi-wave scenario

---

## Dependencies & Prerequisites

### From Phase 08 (Must Be Complete Before Wave 1)
- ✅ Phase 08 Wave 1-2 complete + verified
- ✅ Debug log capability (--print-logs flag in gsd-dispatch.sh)
- ✅ Pattern-map MODE working
- ✅ Soft idle timeout implemented

### Requirements for Phase 09 Wave 1
- `gsd-dispatch.sh` modified: manifest write logic (start + end)
- `gsd-dispatch-finalize.sh` created: reads manifest, writes event YAML (--dry-run only)
- Tests: manifest creation + finalize parsing
- Verification: Local event YAML format correct, no push yet

---

## Scope Boundaries

### Phase 09 Wave 1 DOES:
- ✅ Create manifest at dispatch start
- ✅ Write basic events during dispatch (if detectable)
- ✅ Implement `gsd-dispatch-finalize --dry-run`
- ✅ Generate local event YAML (no push)
- ✅ Test in gsd-addon only (no cross-project)

### Phase 09 Wave 1 DOES NOT:
- ❌ No concurrent dispatch testing (Phase 10)
- ❌ No multi-project aggregation (Phase 11)
- ❌ No central repo push (Phase 11)
- ❌ No automatic Playbook matching (Phase 10+)
- ❌ No session ID verification (Phase 10, if needed)
- ❌ No tmp/.output integration (Phase 10, if relevant)

---

## Success Criteria (Tracer)

### Code
- [ ] `gsd-dispatch.sh` writes manifest.json (start + end)
- [ ] `gsd-dispatch-finalize.sh` reads manifest, creates event YAML
- [ ] Event YAML format matches schema above
- [ ] --dry-run flag prevents any mutations/pushes

### Testing
- [ ] Unit tests: manifest creation/parsing
- [ ] Unit tests: finalize --dry-run YAML generation
- [ ] Integration test: dispatch → finalize → event YAML end-to-end
- [ ] Regression: Phase 08 tests still pass

### Verification
- [ ] Local event YAML readable + parseable
- [ ] Artifact paths (manifest, logs) correctly recorded in YAML
- [ ] gsd-addon dispatch + finalize verified manually
- [ ] install.sh zero drift (installed copy in sync)

---

## Related Documents

- **Architecture Decision**: `.planning/phases/08-dispatch-reliability-hardening/08-03-DISCUSS-FINAL.md`
- **Phase 08 Verification**: `.planning/phases/08-dispatch-reliability-hardening/08-VERIFICATION.md`
- **Golden Path**: `.planning/spikes/dispatch-playbook-guide.md` (7 stages + 4 playbooks)
- **Event Schema Rationale**: `.planning/phases/08-dispatch-reliability-hardening/08-03-DISCUSS-FINAL.md` (lines 99-150)

---

## Research Focus

RESEARCH.md should answer:
1. ✅ **Session ID**: How to extract from OpenCode reliably?
2. ✅ **Event Detection**: Which events can gsd-dispatch detect during execution?
3. ✅ **tmp/.output**: Is this file relevant for Phase 09 event logging?
4. ✅ **Manifest Location**: `.planning/soldier-logs/` confirmed correct?
5. ✅ **Event Ordering**: Do phase-*.log timestamps align with actual execution order?
