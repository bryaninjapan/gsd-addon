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

### Exp 3: Checkpoint + 回退機制 ✅ COMPLETED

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

**Design**: ✅ 完整設計完成
- Checkpoint 格式（Part 1）：JSON schema 定義 + 保存位置 + 生命週期
- Open Question 檢測（Part 2）：行為式、超時式、進程式三層檢測機制
- 暫停 + 恢復流程（Part 3）：時間軸圖表 + 通知方式
- 實施推薦（Part 4）：優先級分級 + 3 wave 分階段計畫
- 風險評估（Part 5）：6 項主要風險 + 3 個備選方案

**Success Criteria**: ✅ ALL MET
- [x] Checkpoint 格式規範：JSON schema + 示例 + 保存位置定義
- [x] Open Question 檢測流程：偽代碼 + 誤報規避 + 驗證邏輯
- [x] 派工恢復機制：從 checkpoint 恢復、skip 已完成 task、驗證一致性
- [x] 實施計畫：3 wave breakdown + 工作量估算 + 優先級決策樹
- [x] 可行性評估：OpenCode 相容性確認、無破壞性改動

**Deliverables**:
- 📄 exp3-checkpoint-design.md（8 部分，9000+ 字）
- 📊 JSON schema for checkpoint format
- 📈 Open question detection pseudocode
- 🔄 Recovery flow timeline
- 📋 Implementation roadmap with 3 waves
- 🚨 Risk mitigation + fallback strategies
- ✅ Unit + integration test plan
- 📑 Common open question taxonomy

---

## Research Areas

### 1. Open Question 根源
**Q**: 是派工系統設計問題，還是 GSD 指令本身有歧義？

**A** (to investigate):
- 分析過去派工的 open question 日誌
- 比對派工 prompt 與成功派工的差異
- 確認是 prompt 歧義還是任務結構問題

**Related wiki findings**:
- [[gsd-dispatch-logging-mechanism]] — 派工日誌產出位置和診斷方法
- [[gsd-dispatch-chain-broken]] — 派工卡頓的實際案例（但該文檔關注的是多進程卡頓，非 open question）
- Dispatch logs 存儲在 `${TARGET_DIR}/.planning/soldier-logs/phase-*.log`

### 2. 決策預測能力
**Q**: 哪類決策可以預先在 prompt 中決策，哪類必須人工？

**A** (to investigate):
- 分類：技術選擇 vs 業務決策 vs 架構決定
- 每類決策的「可預測性」評分
- 識別 unpredictable 的決策，設計回退方案

**Prompt gaps identified**:
- plan.md 缺少：任務規模約束、垂直切片優先級、衝突決策規則
- execute.md 缺少：錯誤處理決策、task 跳過規則、衝突解決優先級
- research.md 缺少：完整性標準、不確定性處理

### 3. Checkpoint 的實現難度
**Q**: 派工中途保存狀態有多困難？

**A** (to investigate):
- Opencode 是否支持中途暫停 + 恢復？
- 派工產出的檔案能否安全地重用？
- 恢復時需要哪些環境重置？

**Known limitations** (from wiki):
- Check/Execute 派工存在多進程卡頓（5 個計畫檔案會產生 22 個 opencode 進程）
- 派工系統無自動鏈式執行（research → plan → check 需要外部協調）
- Checkpoint 設計需要考慮 opencode 的實際能力限制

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

1. ⏳ **Open Question 分類完成** — 列出常見類型（≥3 種），識別根源（Exp 1 待實施）
2. ⏳ **Prompt 優化驗證** — 改寫 3 個派工 prompt，測試中無新 open question 出現（Exp 2 待實施）
3. ⏳ **決策映射清晰** — 文檔說明「可預決策 vs 必須人工」的界線（Exp 2 產出）
4. ✅ **Checkpoint 方案可行** — 設計完整的回退機制（Exp 3 COMPLETED）
5. ✅ **Handoff 就緒** — 為 Phase 9 提供完整實施清單（Exp 3 產出 exp3-checkpoint-design.md）

**Exp 3 Deliverables**:
- ✅ Checkpoint 格式規範（JSON schema + 示例）
- ✅ Open Question 檢測流程（三層檢測機制）
- ✅ 暫停 + 恢復流程（時間軸圖表）
- ✅ 實施推薦（優先級決策樹 + 3 wave 計畫）
- ✅ 風險評估（6 項風險 + 3 個備選方案）
- ✅ 相容性驗證（OpenCode 支持確認）
- ✅ 測試計畫（單元 + 集成測試）

---

## Next Steps

1. ⏳ **Exp 1**: 分析派工日誌，識別常見 open question（待執行）
2. ⏳ **Exp 2**: 改寫派工 prompt，測試是否消除 open question（待執行）
3. ✅ **Exp 3**: 設計 checkpoint + 回退機制（COMPLETED，見 exp3-checkpoint-design.md）
4. ⏳ **整合**: 產出「派工改進清單」供 Phase 9 實施

**Exp 3 完成後的行動**:
- [ ] Exp 2 實施：優化派工 prompt（預決策大部分 open question）
- [ ] Phase 9 Wave 1：實施 Open Question 檢測 + Checkpoint 保存
- [ ] Phase 9 Wave 2：實施派工恢復邏輯
- [ ] Phase 9 Wave 3：強化與監控

---

## Key Insight

派工不是「反饋協議問題」或「監測機制不足」，而是 **「派工流程中的決策點未被充分預決策」**。解決之道：
1. **優化派工 prompt**（預決策大部分問題）
2. **設計回退機制**（處理必須人工決策的點）
3. **避免 open question 卡頓**（派工可靠完成）
