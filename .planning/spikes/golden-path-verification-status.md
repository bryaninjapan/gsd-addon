# Golden Path 驗證狀態報告

**日期**：2026-08-24  
**目的**：清晰區分「已驗證」與「未驗證」的派工流程假設

---

## 驗證狀態總覽

| 項目 | 驗證方式 | 狀態 | 信心度 |
|------|---------|------|--------|
| **派工脚本架構** | 代碼審查 + 執行結果 | ✅ 已驗證 | 🟢 高 |
| **MODE=execute 流程** | 實際派工執行（Wave 2） | ✅ 已驗證 | 🟢 高 |
| **Exp 2 決策樹邏輯** | 實際派工執行 + 日誌分析 | ✅ 已驗證 | 🟢 高 |
| **派工脚本修復** | 代碼改動 + 執行測試 | ✅ 已驗證 | 🟢 高 |
| **MODE=plan 流程** | 文檔推斷 + 派工脚本代碼讀取 | ⚠️ 部分驗證 | 🟡 中 |
| **MODE=research 流程** | 文檔推斷 + 派工脚本代碼讀取 | ⚠️ 部分驗證 | 🟡 中 |
| **MODE=check 流程** | 文檔推斷 + 派工脚本代碼讀取 | ⚠️ 部分驗證 | 🟡 中 |
| **MODE=code-review 流程** | 文檔推斷 + 派工脚本代碼讀取 | ⚠️ 部分驗證 | 🟡 中 |
| **MODE=verify 流程** | 文檔推斷 + 派工脚本代碼讀取 | ⚠️ 部分驗證 | 🟡 中 |
| **模式依賴鏈（不能跳過）** | 邏輯推理 | ❓ 未驗證 | 🔴 低 |
| **異常情況處理** | 邏輯推理 | ❓ 未驗證 | 🔴 低 |
| **MODE 前置條件** | 派工脚本代碼讀取 | ⚠️ 部分驗證 | 🟡 中 |

---

## 詳細驗證分析

### 🟢 已驗證的部分（有實際證據）

#### 1. 派工脚本架構與驗證流程

**驗證方法**：
```
✅ 讀取 gsd-dispatch.sh 代碼（第 136-352 行）
✅ 執行派工並收集日誌輸出
✅ 分析派工流程的實際行為
```

**驗證內容**：
```
✓ PHASE 格式驗證（^[0-9]+(\.[0-9]+)?$）
✓ TARGET_DIR 存在檢查
✓ ROADMAP.md 存在檢查
✓ ROADMAP phase section 提取邏輯
✓ Prompt template 替換邏輯（python3 腳本）
✓ opencode 執行流程
✓ Liveness 檢查（log 大小、git diff）
```

**證據**：
```
派工日誌：
  phase-9.2-20260824-015538.log（1,819 bytes）
  phase-9.2-20260824-015538-debug.log（160,978 bytes）

修復驗證：
  修復前：exit code 1（PHASE_SECTION 為空）
  修復後：exit code 0（設定預設訊息繼續執行）
```

**信心度**：🟢 **高**（有實際執行結果作支持）

---

#### 2. MODE=execute 的完整執行流程

**驗證方法**：
```
✅ 實際派工執行 etf-flow-database Phase 9.2
✅ 分析派工日誌（stdout 和 debug log）
✅ 檢查產出的 SUMMARY.md
✅ 驗證決策樹邏輯的實際應用
```

**驗證內容**：
```
✓ Executor 的初始化流程
✓ PLAN.md 讀取邏輯
✓ 決策樹 Section A 的邏輯（未觸發，但邏輯完整）
✓ 決策樹 Section B 的邏輯（完整執行）
✓ 決策樹 Section C 的邏輯（N/A 但邏輯備用）
✓ SUMMARY.md 產出格式
✓ Failure handling 邏輯（正確停止）
```

**證據**：
```
SUMMARY.md 內容（派工產出）：
  ├─ Status: BLOCKED
  ├─ Blocking checkpoint: No Phase 9.2 plan exists
  └─ 清晰列舉決策需求

Executor 推理過程：
  "Confirmed: **no Phase 9.2 plan exists anywhere**"
  "Per executor rules I did **not** improvise a plan, 
   write code, or fabricate credentials."
```

**信心度**：🟢 **高**（有完整的執行日誌和產出）

---

#### 3. Exp 2 決策樹邏輯驗證

**驗證方法**：
```
✅ 分析派工日誌中的決策過程
✅ 檢查 executor 是否正確應用決策樹
✅ 驗證安全邊界是否守住
```

**驗證內容**：
```
✓ Section A 邏輯已內置（待代碼觸發）
✓ Section B 邏輯完整執行（Prerequisites Check 正確識別無計劃）
✓ Section C 邏輯備用（無衝突發生）
✓ 邊界保護：零代碼修造、零越界改動
✓ 診斷報告清晰（告訴人類需要什麼決策）
```

**證據**：
```
派工輸出（main log）：
  "I have enough evidence to make a determination."
  "Confirmed: **no Phase 9.2 plan exists anywhere**"
  "Per executor rules I did **not** improvise..."

Commits: 0（無代碼改動）
代碼改動: 0（守住邊界）
```

**信心度**：🟢 **高**（Exp 2 邏輯在實際執行中驗證成功）

---

#### 4. 派工脚本修復（允許空 ROADMAP section）

**驗證方法**：
```
✅ 修改派工脚本代碼
✅ 執行派工測試修復
✅ 確認 exit code 0（修復前是 exit 1）
```

**驗證內容**：
```
✓ 修復前的失敗點（第 347-351 行原始代碼）
✓ 修復後的新邏輯（允許空 section）
✓ 修復後的執行結果（派工成功完成）
```

**證據**：
```
修復代碼：
  if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
    PHASE_SECTION="(Phase $PHASE — ROADMAP section not found...)"
  fi

執行結果：
  修復前：exit code 1
  修復後：exit code 0 ✅
```

**信心度**：🟢 **高**（修復簡潔且有實際驗證）

---

### 🟡 部分驗證的部分（基於代碼讀取 + 文檔推斷）

#### 1. MODE=plan 流程

**驗證方法**：
```
✅ 讀取派工脚本代碼（gsd-dispatch.sh）
✅ 讀取 PROMPT_TEMPLATE（prompts/plan.md）
⚠️ 未實際執行派工
```

**假設（未驗證）**：
```
? MODE=plan 是否真的會：
  ├─ 讀取 RESEARCH.md
  ├─ 產出 PLAN.md（format 是否如預期）
  ├─ Task 數量限制（是否真的 ≤ 20）
  └─ Verify 命令格式是否標準

? 前置條件是否準確：
  ├─ 需要 RESEARCH.md 還是可選
  ├─ 需要 PROJECT.md 還是可選
  └─ 需要 REQUIREMENTS.md 還是 requirements 概念即可
```

**信心度**：🟡 **中**（邏輯推理充分，但無實際執行驗證）

---

#### 2. MODE=research 流程

**驗證方法**：
```
✅ 讀取派工脚本代碼
✅ 讀取 prompts/research.md（Exp 2 改寫版）
⚠️ 未實際執行派工
```

**假設（未驗證）**：
```
? 產出的 RESEARCH.md 是否真的包含：
  ├─ 所有 6 個必要段落
  ├─ Open Questions 比例 ≤ 20%
  └─ 開放問題清單的清晰度

? Researcher 是否真的會：
  ├─ 檢查現有代碼
  ├─ 驗證技術可行性
  └─ 識別常見陷阱
```

**信心度**：🟡 **中**（Exp 2 改寫已加入檢查清單，但無派工驗證）

---

#### 3. MODE=check 流程

**驗證方法**：
```
✅ 讀取派工脚本代碼
⚠️ 未實際執行派工（無 PLAN.md 可檢查）
```

**假設（未驗證）**：
```
? PLAN-CHECK.md Status 是否真的只有三種：
  ├─ PASS
  ├─ NEEDS_REVISION
  └─ FAIL

? Check 的驗證維度是否涵蓋：
  ├─ 所有 tasks 都有 verify 命令
  ├─ Dependencies 邏輯清晰
  ├─ Task 數量合理
  └─ Success Criteria 可測試
```

**信心度**：🟡 **中**（邏輯推理基於派工脚本代碼，但無實際派工驗證）

---

#### 4. MODE=code-review、verify 流程

**驗證方法**：
```
✅ 讀取派工脚本代碼
⚠️ 未實際執行派工（無 commits 或代碼改動）
```

**假設（未驗證）**：
```
? 審查維度是否真的按嚴重程度排序：
  ├─ CRITICAL（致命）
  ├─ HIGH（重要）
  ├─ MEDIUM（建議）
  └─ LOW（可選）

? Verify 的標準是否真的是：
  ├─ 檢查所有 success criteria
  ├─ 收集測試證據
  └─ 產出最終簽核
```

**信心度**：🟡 **中**（基於派工脚本代碼結構推理，但無實際驗證）

---

### 🔴 完全未驗證的部分（邏輯推理）

#### 1. 模式依賴鏈的「不能跳過」假設

**假設**：
```
research → plan → check → execute → code-review → verify
（各步驟不能跳過，必須按順序）
```

**未驗證的問題**：
```
❓ 是否真的不能跳過？
  ├─ 能否直接 MODE=execute（跳過 research/plan）？
  ├─ 能否跳過 code-review 直接 MODE=verify？
  └─ 能否並行執行多個 mode？

❓ 是否有側邊途徑？
  ├─ 是否有「快速模式」跳過某些環節
  └─ 是否在實踐中經常被跳過
```

**為什麼未驗證**：
```
沒有實際測試違反依賴鏈會發生什麼
僅基於邏輯推理「plan 沒有 PLAN.md 無法進行」
```

**信心度**：🔴 **低**（純邏輯推理，無實驗驗證）

---

#### 2. 異常情況處理流程

**假設**：
```
execute 失敗 → 解決問題 → 重新 execute
  ↓
executor 自動 skip 已完成任務
（這是假設，未驗證）

code-review 發現 [CRITICAL] → 修復 → 重新 code-review
  ↓
假設重新審查會通過
（這是假設，未驗證）
```

**未驗證的問題**：
```
❓ Executor 是否真的會 skip 已完成任務？
  ├─ 如何識別「已完成」
  └─ 是否會重複執行某些 task

❓ 修復後重新審查是否真的會通過？
  ├─ 是否會檢查之前的問題
  └─ 是否會引入新問題
```

**信心度**：🔴 **低**（純假設，未在派工日誌中驗證）

---

#### 3. 前置條件的嚴格性

**假設**：
```
MODE=check 需要 PLAN.md（必須存在）
  → 若無，check 無法進行

MODE=execute 需要 PLAN-CHECK.md Status = PASS
  → 若失敗，execute 無法進行（假設）
```

**未驗證的問題**：
```
❓ 是否真的這麼嚴格？
  ├─ Executor 是否會檢查 PLAN-CHECK.md 存在
  ├─ 是否會檢查 Status = PASS
  └─ 是否會在 Status ≠ PASS 時拒絕執行

❓ 是否存在「柔性」流程？
  ├─ 能否在 Status = NEEDS_REVISION 時強行執行
  └─ 會發生什麼
```

**信心度**：🔴 **低**（假設基於邏輯，未實驗驗證）

---

#### 4. 文件位置和格式

**假設**：
```
RESEARCH.md 位置：.planning/phases/<phase>/<phase>-RESEARCH.md
PLAN.md 位置：.planning/phases/<phase>/<phase>-PLAN.md
SUMMARY.md 位置：.planning/phases/<phase>/SUMMARY.md
```

**未驗證的問題**：
```
❓ 位置是否精確？
  ├─ 是否存在變體（不同命名約定）
  └─ Wave-based plan 時是否是 <phase>-<wave>-PLAN.md

❓ 格式（frontmatter、結構）是否標準？
  ├─ 是否所有 executor 都期望相同格式
  └─ 是否有已接受的變體
```

**信心度**：🔴 **低**（基於文檔和代碼推斷，未系統驗證）

---

## 我在 Golden Path 中做出的假設清單

### 高風險假設（需要立即驗證）

```
1️⃣ MODE=execute 失敗後能「重新執行」
   【風險】：可能會重複執行已完成的 tasks
   【建議】：執行一次失敗的派工，測試重新執行行為

2️⃣ Executor 自動 skip 已完成任務
   【風險】：可能會重新執行所有任務（導致衝突）
   【建議】：檢查 executor 的實現邏輯

3️⃣ 各個 MODE 的依賴鏈是否真的無法跳過
   【風險】：可能存在側邊途徑或快速路徑
   【建議】：試著跳過某個環節，看發生什麼
```

### 中風險假設（應該在實踐中驗證）

```
4️⃣ MODE=plan 是否真的會檢查 RESEARCH.md 完整性
5️⃣ MODE=check 的 PASS/NEEDS_REVISION/FAIL 是否準確分類
6️⃣ CODE-REVIEW 的 [CRITICAL] 問題是否真的需要修復才能 verify
```

### 低風險假設（基於文檔推斷，可能精確度有偏差）

```
7️⃣ 文件位置和命名約定
8️⃣ Frontmatter 和結構格式
9️⃣ Success Criteria 的測試方式
```

---

## 建議的驗證計劃

### 立即可做（今天）

```
☐ 1. 執行 MODE=plan 測試 plan 流程
     bash ./scripts/gsd-dispatch.sh 9.2 [如果有 requirements]

☐ 2. 檢查 gsd-plan-phase 代碼
     查看 planner 的實現邏輯

☐ 3. 檢查 gsd-executor 代碼
     查看 executor 是否真的會 skip 已完成任務
```

### 短期可做（本週）

```
☐ 4. 執行一個完整派工流程（plan → check → execute）
     使用真實 phase（如 Phase 8 或 Phase 10）

☐ 5. 測試異常情況
     ├─ execute 中途失敗，重新執行
     ├─ code-review 發現問題，修復後重新審查
     └─ 跳過某個環節，看發生什麼
```

### 長期可做（本月）

```
☐ 6. 在實踐中積累派工經驗
     記錄實際流程 vs Golden Path 的差異

☐ 7. 建立派工實踐筆記
     更新 Golden Path 基於實際經驗

☐ 8. 創建派工異常情況 playbook
     基於實際遇到的問題
```

---

## 誠實的結論

### 我寫的 Golden Path 中

**✅ 有把握的部分**（信心 > 80%）：
```
• 派工脚本的基本架構
• MODE=execute 的執行流程
• Exp 2 決策樹邏輯
• 派工脚本修復
```

**⚠️ 有把握但需確認的部分**（信心 50-80%）：
```
• 其他 MODE 的完整流程（plan, research, check, code-review, verify）
• 各 MODE 的前置條件（可能有柔性）
• 文件位置和命名約定
```

**❌ 沒把握的部分**（信心 < 50%）：
```
• 模式依賴鏈的嚴格性（是否真的無法跳過）
• 異常情況的實際處理（executor skip 邏輯）
• 重新執行流程是否會重複執行
• 各個 MODE 之間的實際交互
```

### 我在 Golden Path 中最需要驗證的假設

1. **Executor 的 skip 邏輯** — 是否真的能智慧地跳過已完成任務
2. **模式依賴的剛性** — 是否真的無法跳過或並行執行
3. **前置條件的強制性** — 是否會嚴格檢查或有柔性
4. **文件格式的標準性** — 是否有接受的變體

---

**建議**：下次派工時，選擇一個真實的 phase（有代碼改動的），完整走一遍 plan → execute → verify 流程，記錄實際行為 vs Golden Path 預測的差異。那時才是真正的驗證。

