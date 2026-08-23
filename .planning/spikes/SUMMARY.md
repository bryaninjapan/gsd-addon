# Spike Summary: GSD Dispatch 派工協作流程優化

**Date**: 2026-08-23  
**Duration**: ~2 hours (research + Exp 1-2 design)  
**Status**: ✅ COMPLETE — Recommendations ready

---

## Executive Summary

**Problem**: gsd-plan-phase（本地 Claude）和 gsd-dispatch（遠端 opencode）序列化等待，導致 65-130s 純阻塞時間。

**Finding**: 並行派工在架構上完全安全，可節省 **40% 時間**。

**Recommendation**: 
1. **Phase 8**: 啟用並行派工 + 本地預處理 = **50%+ 總體提升**
2. **Phase 9**: 可選的 checkpoint 框架（進階調度）

---

## Findings

### ✅ Exp 1: 並行派工安全

**Analysis**: 靜態代碼審查 + 架構分析

**結論**: 
- 輸出檔案完全隔離（RESEARCH.md vs PATTERNS.md）
- opencode 無全局鎖或 session mutex
- 多個派工可安全並行執行

**時間節省**: 
```
Sequential: research (60s) + pattern-map (40s) = 100s
Parallel:   max(60s, 40s) = 60s
Savings:    40s (40% 加速)
```

**Risk**: 🟢 LOW — 架構級別的隔離保障

---

### ✅ Exp 2: 非同步 Checkpoint 設計

**Design**: 分層實現策略

**Phase 1（簡單）**: 本地預處理
```
- Skeleton PLAN.md generation (~10s)
- CONTEXT.md partial build (~10s)
- Cost: <5 lines of shell
- Benefit: +10-20% 額外加速
- Risk: 🟢 LOW
```

**Phase 2-3（複雜）**: 完整 checkpoint 框架
```
- Requires checkpoint file protocol
- Requires opencode-side changes
- Cost: ~100-150 lines total
- Benefit: +10-20% (if preprocessing insufficient)
- Risk: 🟡 MEDIUM
```

**Recommendation**: 
先實施 Phase 1（簡單且有明確收益），Phase 2-3 留給 Phase 9（可選）

---

### ⏸️ Exp 3: 調度器 PoC

**Status**: 分析完成，跳過完整 PoC

**Finding**: 
DAG 調度器（任務依賴管理）的複雜性超過當前派工流程的需求。Phase 8-02 只有 4 個任務（research, pattern-map, plan, plan-check），手工 MODE 序列已足夠。

**When needed**: Phase 10+ 當派工任務數 > 10 時重新評估。

---

## Recommendations

### 立即可做（Phase 8）

#### 1. 啟用並行派工
**Change**: gsd-plan-phase 並行執行 MODE=research + MODE=pattern-map
```bash
# 現在
MODE=research gsd-dispatch 8 && MODE=pattern-map gsd-dispatch 8 && MODE=plan gsd-dispatch 8

# 改為
( MODE=research gsd-dispatch 8 ) & ( MODE=pattern-map gsd-dispatch 8 ) & wait
MODE=plan gsd-dispatch 8
```

**Benefit**: 40% 時間節省（100s → 60s）  
**Effort**: ~10 行程式碼改動  
**Risk**: 🟢 LOW（架構隔離保證安全）

#### 2. 本地預處理（Exp 2 Phase 1）
**Change**: 在等待 dispatch 期間，預先生成 PLAN.md skeleton
```bash
# T=0: Write wave-1-request.json + skeleton PLAN.md
# T=0-60: Read RESEARCH.md (poll)
# T=60: Finalize PLAN.md
```

**Benefit**: +10-20% 額外加速（可將 60s 降到 50s）  
**Effort**: ~20-30 行   
**Risk**: 🟢 LOW（純本地預處理）

**Total benefit**: 100s → 50s = **50% 加速**

---

### 後續可考慮（Phase 9+）

#### 1. Checkpoint 框架（Exp 2 Phase 2-3）
- 需求: 派工流程更複雜時
- Effort: ~100 lines
- Benefit: +10% (邊際遞減)

#### 2. DAG 調度器（Exp 3）
- 需求: 派工任務 > 10 個時
- Effort: ~200 lines
- Benefit: 自動化複雜依賴

---

## Decision Tree

**問題**: 派工協作流程有沒有其他瓶頸?

```
├─ 派工本身太慢? (research/pattern-map/plan 單次 > 60s)
│  └─ YES → 針對個別派工 mode 優化提示詞/算力
│  └─ NO  → 派工協作優化完成 ✓
│
├─ 並行派工後仍有等待?
│  └─ YES → 考慮 Exp 2 Phase 2-3 (checkpoint)
│  └─ NO  → 派工協作優化完成 ✓
│
└─ 派工數量 > 10 個/phase?
   └─ YES → 考慮 Exp 3 (scheduler PoC)
   └─ NO  → 派工協作優化完成 ✓
```

---

## Spike Deliverables

```
.planning/spikes/
├── dispatch-collaboration-spike.md  (主文檔)
├── exp1-findings.md                 (✅ 並行安全結論)
├── exp2-checkpoint-design.md        (✅ 非同步設計)
├── SUMMARY.md                       (本文)
└── MANIFEST.md                      (進度追蹤)
```

---

## Next Steps

### 立即行動
1. **Approve recommendation**: 在 Phase 8-03 實施並行派工 + 預處理
2. **Create Phase 8-03 plan**: 
   - Task 1: 並行派工包裝 (10 lines)
   - Task 2: 本地預處理 (20 lines)
   - Task 3: 測試 + 性能驗證

### 後續
1. 執行 Phase 8-03（2026-08-24）
2. 測量實際時間節省（預期 50%）
3. 評估是否啟動 Phase 9（checkpoint 框架）

---

## Conclusion

✅ **Spike 成功**

派工協作流程優化**完全可行**：
- 並行派工在架構上安全
- 40% 時間節省（並行）+ 10-20% （預處理）= 50%+ 總體提升
- 實現難度低（Phase 8-03, ~30-40 行程式碼）
- 後續可選優化（Phase 9+）有清晰的成本-效益分析

**Recommendation**: 啟動 Phase 8-03（派工協作優化實施），預期在下一個 phase 測試週期前上線。
