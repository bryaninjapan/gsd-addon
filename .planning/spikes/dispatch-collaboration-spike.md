# Spike: GSD Dispatch 派工協作流程優化

**Date**: 2026-08-23  
**Goal**: 驗證如何避免 gsd-plan-phase 和 gsd-dispatch 互相阻塞，實現並行協作  
**Spike Owner**: Claude Code  
**Status**: 🔄 In Progress

---

## Problem Statement

### 當前架構瓶頸
```
Workflow: Phase 8-02 (例)
  
Local (Claude Code):               Remote (opencode/deepseek)
  |                                    |
  +-- read ROADMAP                     |
  |                                    |
  +-- gsd-dispatch MODE=research -----→ [waiting for research...]
  |    (blocking)                       |
  |                                    ├─ analyze codebase
  |                                    ├─ generate RESEARCH.md
  |                                    └─ return
  |                                    |
  ← [receive RESEARCH.md]              |
  |                                    |
  +-- gsd-dispatch MODE=pattern-map -→ [waiting for pattern-map...]
  |    (blocking)                       |
  |                                    ├─ map analogs
  |                                    ├─ generate PATTERNS.md
  |                                    └─ return
  |                                    |
  ← [receive PATTERNS.md]              |
  |                                    |
  +-- read both, write PLAN.md         |
  |    (local, not parallelizable)     |
```

### 效率損失
- **序列化等待**: 本地 Claude 在 dispatch 執行期間 idle
- **時間複雜度**: O(research_time + pattern_map_time + plan_time)
  - research: ~30-60s (complex domain analysis)
  - pattern-map: ~20-40s (codebase traversal)
  - plan: ~15-30s (synthesis)
  - **total blocking**: 65-130s 純等待，期間無法做任何預處理

### 機會分析
多個獨立任務可以**並行啟動**：
- Research 和 Pattern-map 互不依賴 ✓
- Plan 寫作可預先 skeleton (目錄結構、格式) ✓
- Plan-check 可早期開始 (增量驗證) ✓

---

## Spike Hypothesis

**假設 H1**: 並行派工能將序列化 65-130s 等待縮減為 ~max(research, pattern-map) ≈ 60s

**假設 H2**: 非同步 checkpoint 設計能讓本地 Claude 在等待時執行前置工作 (skeleton gen, validation setup)

**假設 H3**: 動態調度器 (優先級隊列 + 依賴管理) 能自動化複雜的協作流程，降低人工設計成本

---

## Experiments

### Exp 1: 並行派工驗證
**Objective**: 測試同時發起多個 dispatch 是否會導致衝突或性能退化

**Design**:
```bash
# Attempt parallel dispatch
( DISPATCH_MODE=research gsd-dispatch 8 ) &
( DISPATCH_MODE=pattern-map gsd-dispatch 8 ) &
wait

# Observe: exit codes, file conflicts, output correctness
```

**Success Criteria**:
- Both complete without `EACCES` / file-lock errors
- Output files identical to sequential run
- Wall-clock time ≈ max(seq1, seq2), not sum

**Risk**: opencode CLI or file I/O may not support concurrent writes to same checkout

---

### Exp 2: 非同步 Checkpoint 原型
**Objective**: 設計一個 checkpoint 機制，讓本地工作流在等待遠端時不阻塞

**Concept**:
```
Local writes: .planning/checkpoints/wave-N-request.json
  ↓ (async, no wait)
Remote reads checkpoints, executes, writes results
  ↓
Local polls checkpoints, reads results when ready, continues

Benefits:
  - No blocking wait loops
  - Local can prep next wave while remote runs
  - Natural backpressure if remote falls behind
```

**Design Questions**:
- Checkpoint file format (JSON? custom?)
- Polling interval vs event-driven (file watch?)
- Timeout/retry strategy for stale checkpoints

**Success Criteria**:
- E2E workflow completes with <30% overhead vs optimal async
- Checkpoint recovery works after interruption

---

### Exp 3: 動態調度器 PoC
**Objective**: Build a minimal task scheduler that understands dependencies

**Concept**:
```yaml
tasks:
  research:
    mode: research
    depends_on: []
    
  pattern-map:
    mode: pattern-map
    depends_on: []
    
  plan:
    mode: plan
    depends_on: [research, pattern-map]
    # Can start only after both ^^ complete

  plan-check:
    mode: check
    depends_on: [plan]
```

**PoC Scope**: 
- Parse task DAG from YAML
- Execute ready tasks in parallel (up to N workers)
- Track completions, unblock dependents
- Report critical path time

**Success Criteria**:
- PoC reduces wall-clock time vs naive sequence
- DAG correctly prevents premature task starts

---

## Research Areas

### 1. Current Dispatch Semantics
**Q**: Can opencode handle concurrent file writes to the same checkout?

**A** (to investigate):
- Run parallel `gsd-dispatch` to same target project
- Check `.planning/` for conflicts
- Review opencode CLI for file-locking primitives

### 2. Checkpoint Reliability
**Q**: If a dispatch dies mid-execution, can we resume from checkpoint?

**A** (to investigate):
- Design checkpoint format (what state to persist?)
- Test resume after simulated failure
- Compare vs full re-run time

### 3. Local Preprocessing
**Q**: What can gsd-plan-phase do in parallel while dispatch runs?

**A** (to investigate):
- Skeleton PLAN.md generation (headers, structure, placeholders)
- Validation setup (CONTEXT.md partial build)
- Next-phase lookahead (read ROADMAP, stage next inputs)

---

## Risk & Blocking Issues

| # | Risk | Severity | Mitigation |
|---|------|----------|-----------|
| R1 | Concurrent file writes → file corruption | HIGH | Exp 1 must verify; may need file-locking layer |
| R2 | Checkpoint design overhead > dispatch savings | MEDIUM | Measure Exp 2 overhead; may not be worth it |
| R3 | Scheduler DAG complexity grows unbounded | MEDIUM | Scope to phase-level DAGs only (not task-level) |
| R4 | Integration with existing gsd-plan-phase difficult | MEDIUM | Prototype integration first, not green-field |

---

## Acceptance Criteria

**Spike succeeds when:**

1. ✓ **Parallelism Safe**: Exp 1 confirms concurrent dispatch safe (or identifies blocker)
2. ✓ **Checkpoint Viable**: Exp 2 design proven <30% overhead
3. ✓ **Scheduler Feasible**: Exp 3 PoC shows time savings (≥20%) vs sequential
4. ✓ **Integration Path Clear**: Documented how to retrofit into gsd-plan-phase
5. ✓ **Handoff Ready**: One-pager + recommended next phase (if yay) or backlog note (if nay)

---

## Next Steps

1. **Research phase** (30 min):
   - Review opencode concurrency model
   - Analyze Phase 8-02 dispatch sequence timing
   - Identify local preprocessing opportunities

2. **Exp 1: Parallel dispatch** (45 min):
   - Design test case
   - Run probe, capture timing + errors
   - Document findings

3. **Exp 2: Checkpoint design** (60 min):
   - Sketch checkpoint format + APIs
   - Estimate integration effort
   - Decision: proceed or backlog

4. **Exp 3: Scheduler PoC** (90 min):
   - Minimal DAG parser + executor
   - Run on Phase 8-02 workflow
   - Compare wall-clock time

5. **Synthesis** (30 min):
   - Consolidate findings
   - Write recommendations
   - Decide: Phase 9 task or backlog

---

## Observations & Findings

*To be populated as experiments run...*

---

## Decision Log

*To be updated after verification...*
