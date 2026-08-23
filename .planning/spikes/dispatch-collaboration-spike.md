# Spike: GSD Dispatch 派工協作流程優化

**Date**: 2026-08-23  
**Goal**: 驗證如何避免 gsd-plan-phase 和 gsd-dispatch 互相阻塞，實現並行協作  
**Spike Owner**: Claude Code  
**Status**: 🔄 In Progress

---

## Problem Statement

### 派工協作 Hang 問題

當其他項目通過派工執行 GSD 指令時，面臨**反饋不可靠**的瓶頸：

```
Local (Claude Code)              Remote (opencode/deepseek)
    |                                |
    +-- MODE=plan gsd-dispatch 8 --→ [士兵執行 gsd-planner]
    |    (派工開始)                   |
    |    [waiting for feedback...]   ├─ 分析 codebase (30s)
    |    [waiting...]                ├─ 生成 PLAN.md (20s)
    |    [waiting...]                ├─ 完成！
    |    [hang 3600s...]             ❌ 無通知 → 進程不自動退出
    |                                   (opencode 上游 bug)
    |
    ❌ 本地無法知道派工成功/失敗
    ❌ 被迫等待 3600s 或人工介入
    ❌ 其他項目無法可靠使用派工執行 GSD
```

### 症狀
- **無實時反饋**: 派工執行中本地無進度信息
- **進程 Hang**: opencode 完成後進程不退出（已知上游 bug）
- **強制超時**: 本地必須等待 3600s 硬性 timeout 或人工終止
- **不可恢復**: 派工中斷後無法恢復，必須重新開始

### 影響範圍
- 🔴 **gsd-addon**: 可通過 install 本地使用 GSD，派工作為備選
- 🔴 **soapwavehealing**: 完全依賴派工執行 GSD，目前不可靠
- 🔴 **其他項目**: 想使用派工執行 GSD 的場景全部受阻

---

## Spike Hypothesis

**H1 — 派工反饋可實現**: opencode 派工可通過 stream output / checkpoint files 實時反饋進度，本地能檢測完成

**H2 — Checkpoint 恢復可行**: 派工中斷後可通過保存的 checkpoint 恢復執行，而非重新開始

**H3 — Liveness 檢查有效**: 監測 opencode 進程和輸出，能自動檢測 hang 並強制終止

---

## Experiments

### Exp 1: 派工反饋機制驗證
**Objective**: 驗證 opencode 派工能否提供即時反饋（進度 + 完成信號）

**Design**:
```bash
# Test 1: Stream output from dispatch
MODE=research gsd-dispatch 8 2>&1 | tee dispatch-output.log
# → Capture stdout/stderr in real-time
# → Can local see RESEARCH.md generation progress?

# Test 2: Checkpoint files as feedback
# → Monitor .planning/phases/08-*/RESEARCH.md file mtime
# → Can local detect file creation/completion?

# Test 3: Exit code + output validation
# → Does opencode return with correct exit code?
# → Are output files present and complete?
```

**Success Criteria**:
- [ ] Stdout/stderr streamed to local (not buffered)
- [ ] Checkpoint files created/updated during execution
- [ ] Exit code returned promptly (no hang)
- [ ] Output files complete and correct

**Key Questions**:
- opencode 是否 stream stdout，還是 buffer 到完成？
- RESEARCH.md 是派工完成後才出現，還是逐步增長？
- opencode 進程何時退出（成功/失敗）？

---

### Exp 2: Checkpoint 持久化設計
**Objective**: 設計派工中斷恢復機制，支援 resume 而非重新開始

**Concept**:
```
派工計畫: research → pattern-map → plan → plan-check

Checkpoint 格式:
{
  "phase": 8,
  "tasks": [
    {"name": "research", "status": "done", "file": "RESEARCH.md"},
    {"name": "pattern-map", "status": "done", "file": "PATTERNS.md"},
    {"name": "plan", "status": "pending", "depends": ["research", "pattern-map"]},
    {"name": "plan-check", "status": "waiting", "depends": ["plan"]}
  ],
  "timestamp": "2026-08-23T10:30:00Z"
}

恢復邏輯:
  讀取 checkpoint → 識別已完成的 task → 跳過，從 plan 開始
```

**Design Questions**:
- Checkpoint 存儲位置（`.planning/checkpoints/`？）
- 格式（JSON / YAML / 自訂）
- Resume 邏輯如何判斷「已完成」（file mtime? checksum?）

**Success Criteria**:
- [ ] Checkpoint 格式清晰、易於驗證
- [ ] Resume 邏輯正確識別完成的 task
- [ ] Resume 後完成時間 < 50% full re-run

---

### Exp 3: Liveness 檢查 + 強制終止
**Objective**: 檢測派工 hang，自動終止，防止 3600s 等待

**Design**:
```bash
# Liveness check loop
monitor_dispatch() {
  local pid=$1
  local idle_threshold=300  # 5 min
  local last_size=0
  
  while kill -0 $pid 2>/dev/null; do
    # 檢查進程是否存活
    current_size=$(stat -c%s dispatch.log)
    
    if [[ $current_size -eq $last_size ]]; then
      idle_count=$((idle_count + 1))
      if [[ $idle_count -ge $idle_threshold ]]; then
        # Log 5 min 沒有增長 → hang → 終止
        kill -TERM $pid
        break
      fi
    else
      idle_count=0
      last_size=$current_size
    fi
    
    sleep 5
  done
}
```

**Success Criteria**:
- [ ] Hang 檢測準確（不誤殺正常運行的派工）
- [ ] 終止時間 < 配置的閾值（通常 600s）
- [ ] 清理邏輯正確（子進程、臨時文件都清理）

---

## Research Areas

### 1. OpenCode 派工模型
**Q**: opencode 派工如何反饋進度？

- [ ] stdout/stderr 是即時流還是 buffer？
- [ ] 中間檔案何時對本地可見？
- [ ] 進程何時退出（正常 + 異常）？

### 2. 檔案系統可見性
**Q**: 派工中途產生的檔案（RESEARCH.md）何時對本地可見？

- [ ] NFS/共享存儲延遲？
- [ ] 需要主動 `sync` 或 `stat` 刷新？
- [ ] 檔案大小變化可作為進度指示？

### 3. 進程監控能力
**Q**: 本地能否可靠監控遠端 opencode 進程狀態？

- [ ] 進程 PID 映射關係？
- [ ] 信號傳遞（SIGTERM）是否有效？
- [ ] 清理邏輯（child process, temp files）？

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
