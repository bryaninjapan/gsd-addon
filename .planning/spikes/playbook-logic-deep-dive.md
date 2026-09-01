# 4 個派工 Playbook 的核心邏輯

**日期**：2026-08-24  
**目的**：理解**為什麼**要這麼做，而不只是**怎麼做**  
**受眾**：想真正掌握派工異常處理邏輯的人

---

## Playbook 1：Execute 失敗恢復

### 📍 為什麼會發生？

```
派工執行到一半就停止，留下 SUMMARY.md Status = BLOCKED

根本原因：
  ├─ Type A（安全）：Exp 2 決策樹無法自動決策
  ├─ Type B（死代碼）：檢查邏輯有誤（grep 不到或誤判）
  ├─ Type C（業務邏輯）：需要人工決策（設計如此）
  └─ Type D（系統錯誤）：派工系統本身故障
```

### 🎯 解決邏輯

```
Executor 遇到決策點停下來（這是**設計**，不是 bug）
  ↓
軍師分析「為什麼卡住」
  ├─ Type A/B：改進 execute.md 的檢查邏輯
  ├─ Type C：在 PLAN.md 或 PROJECT.md 記錄決策
  └─ Type D：修復派工系統
  ↓
重新執行派工
  ↓
Executor 應用新的決策邏輯或決策點
  ↓
SUMMARY.md Status = COMPLETE
```

### 💡 核心洞察

```
Execute 不失敗 = 代表沒遇到決策點（簡單任務）
Execute 失敗 = 代表遇到了需要人工決定的地方（複雜任務）

這不是派工的故障，而是派工的**正常工作流程**
```

### ⚠️ 何時 Playbook 無效

```
❌ 如果失敗是因為：
  ├─ 派工腳本本身崩潰（exit code ≠ 0）→ 用 Playbook 4
  ├─ 前置條件缺失（無 PLAN.md）→ 先執行 MODE=plan
  └─ git 仓库損壞 → 需要人工干預恢復
```

---

## Playbook 2：Code-Review 失敗恢復

### 📍 為什麼會發生？

```
MODE=code-review 發現代碼有問題（這是**正常的**）

根本原因：
  ├─ [CRITICAL]：功能缺陷、安全問題、邏輯錯誤
  ├─ [HIGH]：性能問題、API 契約破壞
  ├─ [MEDIUM]：代碼風格、可讀性
  └─ [LOW]：文檔、註解
```

### 🎯 解決邏輯

```
審查發現問題（檢查工作發揮作用）
  ↓
分類問題嚴重程度
  ↓
決策：立即修復 vs 接受 vs 降級
  ├─ [CRITICAL] → 必須修復（功能正確性）
  ├─ [HIGH] → 應該修復（性能/安全）
  └─ [MEDIUM/LOW] → 可選修復（技術債）
  ↓
修改代碼
  ↓
重新執行 MODE=code-review
  ↓
REVIEW.md Status = PASS
```

### 💡 核心洞察

```
Code-Review 發現問題 = 質量閘門在工作（好事）
Code-Review 無法通過 = 代碼品質達不到標準（需要改進）

問題的存在本身不是失敗，無法解決才是失敗
```

### 決策框架

```
[CRITICAL] 問題無法解決？
  → 不能進入 verify
  → 可能需要重新規劃（MODE=revise）

[HIGH] 問題無法解決？
  → 評估業務影響
  → 如影響核心功能，需修復
  → 如只是性能/邊角問題，可接受延後

[MEDIUM/LOW] 問題很多？
  → 可接受（技術債）
  → 記錄下來作為後續改進項
```

### ⚠️ 何時 Playbook 無效

```
❌ 如果問題是：
  ├─ 計劃本身有缺陷（應該回到 MODE=revise）
  └─ 需要重新設計（不只是代碼修復）
```

---

## Playbook 3：Verify 不通過恢復

### 📍 為什麼會發生？

```
MODE=verify 驗收，但部分 success criteria 未達成

根本原因（三種）：
  ├─ Type 1（實現問題）：代碼沒有完全實現功能
  ├─ Type 2（規劃問題）：計劃本身有缺陷
  └─ Type 3（測試問題）：驗收標準本身不清楚
```

### 🎯 解決邏輯

```
Verify 失敗，分析根本原因
  ↓
Type 1：實現問題
  ├─ 修改代碼完成缺失功能
  ├─ git commit
  └─ 重新 MODE=verify
  
Type 2：規劃問題
  ├─ 修改 PLAN.md（計劃與現實不符）
  ├─ MODE=revise（重新規劃）
  ├─ MODE=execute（重新執行）
  └─ 重新 MODE=verify

Type 3：測試問題
  ├─ 澄清 success criteria（什麼才算「通過」）
  ├─ 更新 VERIFICATION.md
  └─ 重新 MODE=verify
```

### 💡 核心洞察

```
VERIFICATION.md Status = PARTIAL 是**可接受的**（在某些情況下）

條件：
  ✅ 所有 [CRITICAL] criteria 都達成
  ✅ 所有 [MUST-HAVE] 功能都可用
  ✅ 未達成的都是「Nice-to-have」或「後續改進」

例：
  ✅ 功能正確 + 性能未優化 = PARTIAL（可交付）
  ❌ 功能不完整 + 部分功能有 bug = FAILED（不可交付）
```

### 決策框架

```
VERIFICATION.md Status = VERIFIED
  → Phase 完成，可交付

Status = PARTIAL
  → 評估未達成項的嚴重程度
  → 如都不是 blocker，可記錄為後續改進，接受 PARTIAL
  → 如有 blocker，回到 MODE=execute

Status = FAILED
  → 核心功能缺失
  → 必須回到 MODE=execute 或 MODE=revise
```

### ⚠️ 何時 Playbook 無效

```
❌ 如果失敗原因是：
  ├─ 需求本身有爭議（應該回到 MODE=research）
  ├─ 技術方案根本不可行（應該回到 MODE=revise）
  └─ 資源/時間不足（超出派工系統範圍）
```

---

## Playbook 4：派工完全失敗排查

### 📍 為什麼會發生？

```
派工腳本本身出錯（exit code ≠ 0），無任何產出

根本原因（按嚴重程度）：
  ├─ 🔴 環境問題（git 損壞、權限錯誤）
  ├─ 🟠 前置條件缺失（ROADMAP.md 不存在）
  ├─ 🟡 派工腳本 bug（版本舊、邏輯錯誤）
  └─ 🟢 使用者錯誤（PHASE 格式錯、TARGET_DIR 不對）
```

### 🎯 解決邏輯

```
派工完全失敗
  ↓
分層診斷（從簡到難）：

第 1 層：使用者錯誤（最常見，最快修復）
  ☐ PHASE 格式是否正確（^[0-9]+(\.[0-9]+)?$）
  ☐ TARGET_DIR 是否存在
  ☐ MODE 是否有效
  ☐ 派工指令是否有拼寫錯誤

第 2 層：前置條件缺失
  ☐ ROADMAP.md 是否存在
  ☐ PLAN.md 是否存在（若 MODE 需要）
  ☐ .planning/ 目錄是否存在

第 3 層：環境問題
  ☐ git 是否可正常運行
  ☐ opencode 是否可用
  ☐ 磁碟空間是否充足
  ☐ 檔案權限是否正確

第 4 層：派工腳本 bug
  ☐ 派工腳本版本是否最新
  ☐ 是否使用了修復版本（允許空 ROADMAP section）
  ☐ 是否遇到未知 bug
```

### 💡 核心洞察

```
派工系統是「多層防守」設計
  ↓
第 1 層失敗（最常見）：使用者錯誤 → 快速修復
第 2 層失敗（次常見）：環境問題 → 需要診斷
第 3 層失敗（罕見）：派工腳本 bug → 需要修復脚本
第 4 層失敗（極罕見）：核心系統故障 → 需要人工干預

按層次診斷，大多數情況都能快速解決
```

### ⚠️ 何時 Playbook 無效

```
❌ 如果失敗是因為：
  ├─ 派工系統設計缺陷（超出 playbook 範圍）
  └─ 基礎設施故障（git 服務器崩潰等）
```

---

## 四個 Playbook 的邏輯關係圖

```
派工執行
  │
  ├─→ 完全失敗？(exit code ≠ 0)
  │   └─→ Playbook 4（派工系統故障排查）
  │
  └─→ 部分失敗？(Status ≠ COMPLETE)
      │
      ├─→ 在 Execute 階段？
      │   └─→ Playbook 1（Execute 失敗恢復）
      │
      ├─→ 在 Code-Review 階段？
      │   └─→ Playbook 2（Code-Review 失敗恢復）
      │
      └─→ 在 Verify 階段？
          └─→ Playbook 3（Verify 不通過恢復）
```

---

## 每個 Playbook 的「何時有效」決策樹

### Playbook 1 有效性檢查

```
Execute 失敗？
  ✅ 有 SUMMARY.md → Playbook 1 適用
  ✅ Status = BLOCKED 或 IN_PROGRESS → Playbook 1 適用
  ✅ 部分任務完成，部分失敗 → Playbook 1 適用
  
  ❌ 無任何輸出 → 使用 Playbook 4 而不是 1
  ❌ 前置條件缺失（無 PLAN.md）→ 先執行 MODE=plan
```

### Playbook 2 有效性檢查

```
Code-Review 失敗？
  ✅ 有 REVIEW.md → Playbook 2 適用
  ✅ Status = NEEDS_FIXES → Playbook 2 適用
  ✅ 有具體的 [CRITICAL/HIGH] 問題列舉 → Playbook 2 適用
  
  ❌ 無 REVIEW.md → 使用 Playbook 4
  ❌ 派工本身失敗 → 先用 Playbook 1 或 4
  ❌ 問題是計劃缺陷 → 需要 MODE=revise，不是 code 修復
```

### Playbook 3 有效性檢查

```
Verify 不通過？
  ✅ 有 VERIFICATION.md → Playbook 3 適用
  ✅ Status = PARTIAL 或 FAILED → Playbook 3 適用
  ✅ Success Criteria 列表清晰 → Playbook 3 適用
  
  ❌ 無 VERIFICATION.md → 先完成 MODE=verify
  ❌ 問題不在代碼（是計劃問題）→ 使用 MODE=revise
  ❌ Criteria 本身不清楚 → 先澄清規範
```

### Playbook 4 有效性檢查

```
派工完全失敗？
  ✅ exit code ≠ 0 → Playbook 4 適用
  ✅ 無任何輸出 → Playbook 4 適用
  ✅ 無 SUMMARY.md 產出 → Playbook 4 適用
  
  ❌ 有 SUMMARY.md（即使 Status 不好）→ 使用 Playbook 1
  ❌ 派工執行了一部分 → 不是「完全失敗」
```

---

## 關鍵洞察：何時重新派工，何時需要人工干預

### 可以自動恢復的情況（使用 Playbook 重新派工）

```
✅ Type A（安全）決策缺失 → 改進 execute.md 邏輯 → 重新派工
✅ Type B（死代碼）檢查誤判 → 調整檢查條件 → 重新派工
✅ Type C（業務邏輯）決策點 → 在計劃中記錄決策 → 重新派工
✅ 代碼有 bug → 修改代碼 → 重新派工
✅ 驗收標準不清 → 澄清標準 → 重新派工
```

### 需要人工決策的情況（無法自動恢復）

```
❌ 計劃本身有缺陷（需要 MODE=revise）
❌ 需求本身有爭議（需要 MODE=research）
❌ 技術方案根本不可行（需要重新設計）
❌ 派工系統本身故障（需要修復基礎設施）
❌ 資源/時間不足（需要優先級調整）
```

---

## 掌握 Playbook 邏輯的要點

### 1️⃣ 理解「派工失敗是設計」

```
Executor 遇到決策點無法自動決策 → 停下來
這不是 bug，是**功能**
軍師（人類）做決策 → 派工繼續
```

### 2️⃣ 理解「分層診斷」

```
派工完全失敗？
  按層次從快到慢診斷：
  1. 使用者錯誤（通常是根本原因）
  2. 環境問題
  3. 前置條件缺失
  4. 派工腳本 bug
```

### 3️⃣ 理解「何時重新派工有效」

```
重新派工有效的條件：
  ✓ 已識別根本原因
  ✓ 已做出決策或改進邏輯
  ✓ 已修改相關檔案或代碼
  
不能無限重新派工：
  ❌ 根本原因未解決
  ❌ 決策仍然懸而未決
  ❌ 派工會陷入無限循環
```

### 4️⃣ 理解「何時需要回頭」

```
Execute 失敗 → 查 Playbook 1
  若根本原因是「計劃不清」→ 需要 MODE=revise
  
Code-Review 失敗 → 查 Playbook 2
  若根本原因是「計劃缺陷」→ 需要 MODE=revise

Verify 不通過 → 查 Playbook 3
  若根本原因是「需求有爭議」→ 需要 MODE=research

不要重複派工同一個問題
```

---

## 總結：4 個 Playbook 的共同邏輯

```
派工遇到異常
  ↓
使用對應的 Playbook 診斷
  ↓
判斷「根本原因」
  ├─ 決策缺失 → 做決策，重新派工
  ├─ 邏輯有誤 → 改邏輯，重新派工
  ├─ 代碼有缺陷 → 修代碼，重新派工
  └─ 計劃有問題 → 回到前面的 MODE（research/revise）
  ↓
解決根本原因
  ↓
重新派工（若適用）
  ↓
問題解決 ✅
```

**最關鍵的**：理解**為什麼**失敗，而不只是**如何**修復。理解了原因，你就能判斷 Playbook 是否適用，以及何時需要超出 Playbook 的範圍。

