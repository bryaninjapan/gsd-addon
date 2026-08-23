# Spike Summary: GSD Dispatch 派工可靠性 — Open Question 卡頓問題

**Date**: 2026-08-23  
**Status**: 🔄 IN PROGRESS (Problem Root Cause Identified)

---

## Executive Summary

**派工卡頓的真實原因**：
Opencode 派工執行到一半時，遇到 **open question**（需要人工決策的點），就會卡住等待，無法自動完成。

**關鍵發現**：
- ✅ 派工監測機制已完善（wakeup schedule + 檔案增長監測）
- ❌ **缺失**：當遇到 open question 時的處理機制
- 🎯 **解決方向**：優化派工 prompt + 設計回退機制

---

## Why This Matters

🔴 **現況**:
- soapwavehealing 無法通過派工執行 GSD 指令
- 其他項目想用派工執行 GSD 全部受阻
- Open question 無法自動解決 → 派工必定失敗

🟢 **Spike 目標**:
- 識別派工中常見的 open question 類型
- 通過優化 prompt，預決策大部分 open question
- 設計回退機制處理必須人工決策的點
- 讓派工能可靠完成（仍用遠端模型，不改用本地 Claude）

---

## Three Experiments

### Exp 1: Open Question 檢測 & 分類
**目的**：識別派工中出現的 open question，分析根源

**驗證內容**：
- 常見的 open question 類型（≥3 種）
- 是 prompt 歧義還是任務結構問題
- 能否從日誌自動檢測到

**預期產出**：
- Open question 分類清單
- 引發各類 open question 的 prompt 特徵

---

### Exp 2: Prompt 優化 — 預先決策
**目的**：通過改寫派工 prompt，預先決策大部分可能的 open question

**改寫策略**：
- 明確決策規則（如「優先垂直切片」）
- 預設約束條件（如「task 預期時間 < 2 小時」）
- 列舉常見選擇的優先順序

**預期產出**：
- 優化後的 3+ 個派工 prompt（research/plan/execute）
- 「可預決策 vs 必須人工」的決策映射
- 測試結果：改寫後派工無新 open question

---

### Exp 3: Checkpoint + 回退機制
**目的**：對於無法預決策的 open question，設計自動回退策略

**設計內容**：
- Checkpoint 格式（保存什麼資訊）
- Open question 出現時的暫停 + 通知
- 人工確認後的派工恢復（無須重做已完成工作）

**預期產出**：
- Checkpoint 機制的設計文檔或原型
- 回退流程的驗證測試

---

## Key Insight

派工不是 **「反饋協議不足」** 或 **「監測機制缺失」**，而是：

**「派工流程中的決策點未被充分預決策，導致 opencode 遇到 open question 時卡頓」**

解決之道三層：
1. **優化派工 prompt** — 預決策 80-90% 的決策點
2. **設計回退機制** — 處理必須人工決策的 10-20%
3. **避免派工卡頓** — 讓派工在遠端可靠完成

---

## Next Action

根據 Exp 1-3 的結果：

| 如果 | 則 |
|-----|-----|
| 可預決策比例 > 80% | 進入 Phase 9：實施 prompt 優化 + 簡單回退 |
| 可預決策比例 60-80% | 進入 Phase 9：實施 checkpoint + 通知機制 |
| 可預決策比例 < 60% | 重新評估派工架構（可能需要大改） |

---

## Handoff Ready

Spike 完成後，應產出為 Phase 9 提供：
1. **開題清單** — 派工中常見的 open question 分類
2. **Prompt 優化版本** — research/plan/execute 等派工 prompt
3. **回退機制設計** — checkpoint 格式 + 恢復流程
4. **實施優先級** — 哪些改進最快見效

---

## Conclusion

派工卡頓問題可解決，關鍵是：
- 不改用本地 Claude（保持成本優勢）
- 通過優化派工 prompt 和設計回退機制
- 讓派工在遠端自動完成（或有清晰的決策點提示）

**目標**：soapwavehealing 和其他項目都能可靠地通過派工執行 GSD 指令。
