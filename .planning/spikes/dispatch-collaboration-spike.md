# Spike: GSD Dispatch 派工協作可靠性 — Open Question 卡頓問題

**Date**: 2026-08-23  
**Status**: 🔄 In Progress (Problem Statement Refined)

---

## Problem Statement

### 派工卡頓的真實原因

派工執行到一半時，遇到 **open question**（需要人工決策或確認的點），opencode 就會卡住等待，無法自動完成。

**症狀**:
```
派工開始執行
  ↓ [progress normal]
  ↓ [遇到需要決策的點]
  ↓ open question 出現
  ❌ 派工卡住 → 永遠等待 → 最終 timeout
```

**影響**:
- soapwavehealing 無法通過派工執行 GSD 指令
- 其他項目想用派工執行 GSD 的場景全部受阻
- Open question 無法自動解決 → 派工必定失敗

### 當前監測機制已足夠
- ✅ wakeup schedule：已監測派工進度
- ✅ 檔案增長監測：已偵測派工產出
- ⚠️ **缺失**：當遇到 open question 時的處理機制

---

## Spike Hypothesis

**H1**: Opencode 派工中常見的 open question 有**可預測的模式**（如要求用戶確認決策、要求選擇方案等）

**H2**: 通過**改寫派工 prompt**，可以預先決策大部分 open question，避免卡頓

**H3**: 剩餘無法預決策的 open question，可通過 **checkpoint + 回退** 機制處理

---

## Experiments

### Exp 1: Open Question 檢測 & 分類

**Objective**: 識別派工中出現的 open question，分析其根本原因

**Design**:
```bash
# 從派工日誌中提取 open question 跡象
grep -i "confirm\|choose\|select\|decide\|which\|option" ${DISPATCH_LOG}

# 分析 prompt 中是否有歧義或決策缺失
grep -A 5 "?" ${PROMPT_FILE}
```

**Key Questions**:
- [ ] Open question 的典型表現是什麼？（用戶輸入要求？選擇題？確認對話？）
- [ ] 是 prompt 不清楚，還是任務本身無法自動決策？
- [ ] 有沒有辦法從派工日誌中自動偵測 open question？

**Success Criteria**:
- 識別至少 3-5 種常見的 open question 類型
- 能夠從日誌或派工行為中自動檢測到
- 列出引發各類 open question 的 prompt 特徵

---

### Exp 2: Prompt 優化 — 預先決策

**Objective**: 通過改寫派工 prompt，預先決策大部分可能的 open question

**Concept**:
```bash
# 現在的 prompt（可能有歧義）
"根據 ROADMAP，規劃 Phase 8。"

# 優化後的 prompt（預先決策）
"根據 ROADMAP，規劃 Phase 8。
約束條件：
1. 每個 task 預期時間 < 2 小時
2. 優先垂直切片（end-to-end tracer），再做擴展
3. 如遇見多個方案選擇，選擇最小化變更的方案
4. 不支持的技術棧（如 Python 3.9）直接跳過，記錄原因"
```

**Design Questions**:
- 派工 prompt 中哪些部分最容易引發 open question？
- 如何以「constraints + decision rules」預先覆蓋 95% 的決策點？
- 什麼樣的決策是**無法預決策**的（需要真實資訊或人工判斷）？

**Success Criteria**:
- 改寫至少 3 個派工 prompt（research/plan/execute）
- 通過派工測試，無新的 open question 出現
- 文檔記錄「哪類決策可預決策、哪類必須人工」

---

### Exp 3: Checkpoint + 回退機制

**Objective**: 對於無法預決策的 open question，設計自動回退策略

**Concept**:
```
派工執行 Task 1 → ✅ 完成
派工執行 Task 2 → ⚠️ open question 出現（無法預決策）
  ↓ 檢測到 open question
  ↓ 保存 checkpoint（Task 1 已完成，Task 2 待決策）
  ↓ 派工暫停，通知本地
  ↓ 本地用戶確認選擇
  ↓ 派工恢復，從 Task 2 重新開始
```

**Design**:
- Checkpoint 格式：保存什麼資訊？（已完成檔案、環境狀態、決策清單）
- Open question 回退：如何改寫 prompt，讓派工在確認後無需重做？
- 用戶通知：用什麼方式通知本地等待用戶輸入？

**Success Criteria**:
- [ ] Checkpoint 能正確記錄派工中間狀態
- [ ] 派工恢復後無須重做已完成的工作
- [ ] 測試：模擬 open question，驗證回退流程

---

## Research Areas

### 1. Open Question 根源
**Q**: 是派工系統設計問題，還是 GSD 指令本身有歧義？

**A** (to investigate):
- 分析過去派工的 open question 日誌
- 比對派工 prompt 與成功派工的差異
- 確認是 prompt 歧義還是任務結構問題

### 2. 決策預測能力
**Q**: 哪類決策可以預先在 prompt 中決策，哪類必須人工？

**A** (to investigate):
- 分類：技術選擇 vs 業務決策 vs 架構決定
- 每類決策的「可預測性」評分
- 識別 unpredictable 的決策，設計回退方案

### 3. Checkpoint 的實現難度
**Q**: 派工中途保存狀態有多困難？

**A** (to investigate):
- Opencode 是否支持中途暫停 + 恢復？
- 派工產出的檔案能否安全地重用？
- 恢復時需要哪些環境重置？

---

## Risk & Blocking

| # | Risk | Severity | Mitigation |
|---|------|----------|-----------|
| R1 | Open question 類型太多，無法全部預決策 | HIGH | Exp 2 會量化「可預決策比例」，< 80% 時改策略 |
| R2 | Checkpoint 實現需要 opencode 端支持 | MEDIUM | 可能需要修改派工腳本，非 spike 範圍 |
| R3 | 用戶通知機制（open question 出現時怎麼通知）| MEDIUM | 可能需要 UI 層面的改動 |

---

## Acceptance Criteria

**Spike 成功當**:

1. ✓ **Open Question 分類完成** — 列出常見類型（≥3 種），識別根源
2. ✓ **Prompt 優化驗證** — 改寫 3 個派工 prompt，測試中無新 open question 出現
3. ✓ **決策映射清晰** — 文檔說明「可預決策 vs 必須人工」的界線
4. ✓ **Checkpoint 方案可行** — 設計或驗證回退機制的可行性
5. ✓ **Handoff 就緒** — 為 Phase 9 提供實施清單（優化 prompt、實現 checkpoint 等）

---

## Next Steps

1. **Exp 1**: 分析派工日誌，識別常見 open question
2. **Exp 2**: 改寫派工 prompt，測試是否消除 open question
3. **Exp 3**: 設計 checkpoint + 回退機制（原型或方案設計）
4. **整合**: 產出「派工改進清單」供 Phase 9 實施

---

## Key Insight

派工不是「反饋協議問題」或「監測機制不足」，而是 **「派工流程中的決策點未被充分預決策」**。解決之道：
1. **優化派工 prompt**（預決策大部分問題）
2. **設計回退機制**（處理必須人工決策的點）
3. **避免 open question 卡頓**（派工可靠完成）
