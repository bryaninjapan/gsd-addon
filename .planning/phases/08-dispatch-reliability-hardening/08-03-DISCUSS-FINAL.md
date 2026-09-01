---
phase: 8
wave: 3
title: "Dispatch Central Audit Log Architecture — Complete Discussion Results"
date: 2026-08-24
status: ready-for-planning
---

# Phase 8 Wave 3: Dispatch Central Audit Log System — Discussion Complete

## Executive Summary

After 2 rounds of discussion + discovery, confirmed:
- ✅ **方案 B（手動 finalize）是實際可行的** — 與用戶工作流一致
- ✅ **事件日誌設計清晰** — 對應 Golden Path 7 階段 + Playbook 觸發點
- ⚠️ **還有 2 個關鍵未驗證** — 並發派工、retry 機制

---

## Discussion Round 1: Implementation Reality Check

### 發現的 7 個關鍵問題與答案

| # | 問題 | 答案 | 含義 |
|---|------|------|------|
| 1 | 派工脚本何時知道"派工完成"？ | "都回答不到" | 脚本無法自動檢測 checkpoint/open-question/user-kill |
| 2 | Event log 的來源 | 可從 soapwave .planning/ + opencode session + tmp 檔學習 | 多源日誌聚合必要 |
| 3 | OpenCode session ID 如何獲取 | 不知道；$CLAUDE_SESSION_ID 不確定 | 需查文檔或 opencode 團隊 |
| 4 | 中斷檢測 + 派工進程管理 | "我人工去檢查的" + "我在 Claude Code kill 它" | **完全手動過程** |
| 5 | 追蹤 pending dispatch | "這個真不知道" | 需設計追蹤機制 |
| 6 | 中央 repo 位置 | "應該分開" — 獨立 dispatch-logs repo | 架構決定 ✅ |
| 7 | 實際中斷場景 | A（用戶主動 stop）+ B（opencode 超時）最常見 | 方案 B 符合工作流 |

### 結論
**方案 A（自動 push）不可行** — 派工脚本無法自動判斷派工何時完成  
**方案 B（手動 finalize）是唯一實際可行方案** — 用戶已在手動檢查，加一個 finalize 命令成本很低

---

## Discussion Round 2: Implementation Details + Event Design

### 8 個追加問題的答案

| # | 問題 | 答案 |
|---|------|------|
| 1 | 派工失敗後怎麼處理？ | A: 不看 SUMMARY.md，讓 Claude 寫 MD 到 wiki；B: 人工 kill 後診斷，有時重新派工；C: Executor 做一半時傾向 inline 重做而非繼續派工 |
| 2 | 日誌保留多久？ | 一個月，按月歸檔 |
| 3 | 是否同時派工多個項目？ | 有（soapwave + gsd-addon）；每個項目一個檔 |
| 4 | 派工脚本的 stderr/stdout | (用戶未確認) |
| 5 | 派工失敗是否需自動通知？ | 不需要；但"不知道在哪裡失敗"是核心痛點 |
| 6 | 必須的 event 類型有哪些？ | 用戶反問：日誌的目的是什麼？→ **"了解為什麼卡住，把 Golden Path 和 Playbook 更好運用起來"** |
| 7 | 派工脚本檢測到 opencode 消失後的行為 | (待驗證) |
| 8 | 是否包含敏感信息？ | 不考慮 |

### 關鍵發現：日誌的真正目的

用戶明確：
> "用來了解為什麼卡住，把 Golden Path 和 Playbook 更好的運用起來"

這**重新定義了 event log 的設計原則**：
- 不是"記錄一切"，而是"快速診斷卡住點"
- 不是"詳細技術日誌"，而是"決策點和狀態變化"
- Event 應該**對應 Golden Path 的 7 個階段**，讓用戶快速定位

---

## Discussion Round 3: Clarifications & Architecture Validation

### 已澄清的問題

| # | 問題 | 答案 | 影響 |
|---|------|------|------|
| 1 | SUMMARY.md 由誰生成？ | OpenCode 生成的，腳本是 Claude 寫的 | SUMMARY.md 可靠，派工日誌系統可依賴 ✅ |
| 2 | retry.sh 是什麼？ | 其實是 `scripts/gsd-dispatch-debug.sh` | (需澄清 debug vs retry 的區別) |
| 3 | 並行派工是否有衝突？ | 懷疑有，但沒證據 | 需驗證 |

### 已澄清的細節（但仍需驗證）

**Q3.1: Retry 機制** — ✅ 已澄清
- `retry.sh` = `gsd-dispatch-debug.sh`（同一個東西）
- **沒有自動 retry**
- 流程是：派工失敗 → 人工運行 `gsd-dispatch-debug` 診斷 → 手動重新 `gsd-dispatch <phase> <mode>`
- 問題：診斷後「沒成功過」重新派工（debug 的有效性有限）
- **影響**：派工日誌系統不需要 retry 機制；每次派工都是獨立日誌；debug 工具應該與派工日誌系統集成

**Q3.2: 同項目多波派工（Wave 1-4 同時進行）** — ⚠️ 未驗證
- 4 個 opencode 進程同時運行
- 都在寫 `.planning/` 目錄 — **會不會互相覆蓋？**
- 都要 push 到中央 repo — **會不會有 git 衝突？**
- **這影響並發設計的複雜性**
- **行動**：Phase 8.3 規劃時實際驗證或代碼審查

---

## Event Log Schema Design

### 設計原則

基於"快速診斷卡住點"的目標，event log 應該記錄：

```yaml
dispatch:
  id: "550e8400-..."
  opencode_session_id: "claude-session-..."
  project: "etf-flow-database"
  phase: "9.2"
  mode: "execute"
  wave: 1
  timestamp_start: "2026-08-24T10:45:00Z"

events:
  # Golden Path 對應
  - timestamp: "2026-08-24T10:45:05Z"
    type: "golden_path_stage_start"
    stage: "5-execute"  # 1-research, 2-plan, 3-check, 4-revise, 5-execute, 6-code-review, 7-verify
    
  - timestamp: "2026-08-24T10:45:30Z"
    type: "precondition_check"
    check_name: "git_status"
    result: "pass"
    
  - timestamp: "2026-08-24T10:46:00Z"
    type: "decision_point"
    decision_type: "open_question"  # or "checkpoint"
    question: "Should we refactor X?"
    playbook_applies: "1-execute-recovery"  # 直接指向 Playbook
    
  - timestamp: "2026-08-24T10:47:00Z"
    type: "error_detected"
    error_type: "idle_timeout"  # or "git_error", "exit_1", "opencode_hang"
    playbook_applies: "4-dispatch-failure-diagnosis"
    
  - timestamp: "2026-08-24T10:48:00Z"
    type: "dispatch_end"
    final_status: "interrupted"  # success/failed/interrupted/checkpoint
    
artifacts:
  summary_md: "<path-to-SUMMARY.md>"
  phase_log: "<path-to-phase-*.log>"
```

### 為什麼這樣設計

1. **快速定位** — 看事件時間線，立刻知道在哪個 Golden Path 階段卡住
2. **Playbook 對應** — 每個 decision/error 都標記對應的 Playbook
3. **多源聚合** — 支持從 SUMMARY.md + phase log + opencode session 提取信息
4. **可追溯** — 完整的決策鏈

---

## 建議的架構決策

### ✅ 確定的
- **方案選擇**：方案 B（手動 finalize）+ 派工脚本健康監控
- **中央 repo**：獨立的 dispatch-logs repo（分開於 gsd-addon）
- **日誌保留**：按月歸檔
- **敏感信息**：不考慮加密
- **Event 類型**：對應 Golden Path 7 階段 + Playbook 觸發點

### ⚠️ 需進一步驗證的
- [ ] 同項目多波派工（Wave 1-4）是否有競爭條件
- [ ] retry 機制的確切工作方式
- [ ] soapwavehealing 的實際日誌結構（+ tmp 檔內容）
- [ ] OpenCode session ID 如何獲取

---

## 下一步行動

### 立即（今天）✅ 已完成
- [x] 澄清：retry 機制 = gsd-dispatch-debug.sh（人工診斷 + 手動重派）
- [ ] 查看：soapwavehealing 實際日誌結構 + tmp 檔
- [ ] 驗證：OpenCode 如何暴露 session ID

### Phase 8.3 規劃前 ⚠️ 需驗證但可後補
- [ ] **驗證**：同項目多波派工的竞争条件（可在規劃時進行代碼審查）
- [ ] 查閱：OpenCode 文檔，確認 session ID 如何獲取
- [ ] 設計：gsd-dispatch-finalize 的確切行為
- [ ] 設計：local state tracking 機制（基於 single-dispatch 或 concurrent-dispatches）

### Phase 8.3 實作計劃
- [ ] **派工脚本增強**：進程監控（檢測 opencode 消失、自動退出）
- [ ] **開發 gsd-dispatch-finalize**：讀 local log + 生成 structured event log + push 中央 repo
- [ ] **本地狀態追蹤**：記錄哪些 dispatch 已 finalize，支持 `--status pending`
- [ ] **建立獨立的 dispatch-logs repo**（gsd-addon 外部）
- [ ] **Event log schema**：實現對應 Golden Path 7 階段 + Playbook 觸發點的設計
- [ ] **文檔 + 集成測試**：soapwavehealing + etf-flow-database 的實際派工驗證

---

## 相關文檔

- **高層架構**: `.planning/spikes/dispatch-log-architecture.md` (方案 A/B/C 對比)
- **Round 1 發現**: `.planning/spikes/dispatch-log-architecture-discussion-round1.md` (實現問題 + 真實工作流)
- **完整討論**: `.planning/phases/08-dispatch-reliability-hardening/08-03-DISCUSS-FINAL.md` (本文)

---

## Decision Status

✅ **架構決策已定**：
- 採用**方案 B（手動 finalize）** + 派工脚本進程監控
- **中央 repo**：獨立 dispatch-logs repo
- **日誌保留**：按月歸檔
- **Event 設計**：對應 Golden Path 7 階段 + Playbook 觸發點

⚠️ **實現細節待驗證**：
- 並發派工的競爭條件（低優先級，可代碼審查）
- OpenCode session ID 的獲取（需查文檔）
- soapwavehealing 實際日誌結構（參考實現）

**狀態**：✅ **Discovery 完成，Ready for Phase 8.3 PLAN**

---

## 下一步

→ 開始 Phase 8.3 PLAN 階段，基於本 DISCUSS 的發現進行實作規劃

或

→ 先探索 soapwavehealing 的實際派工日誌結構（可作為 research 階段的一部分）
