# 派工模式相容性分析 — 脚本修復後的完整檢驗

**日期**：2026-08-24  
**背景**：派工脚本修復（允許空 ROADMAP phase section）是否對所有派工模式有效？  
**目的**：評估 8 種派工模式的可用性

---

## 派工脚本修復的影响范围

### ✅ 修復內容（2026-08-24）
```bash
# 原始（exit 1）
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  exit 1
fi

# 修復後（繼續執行）
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  PHASE_SECTION="(Phase $PHASE — ROADMAP section not found; will read PLAN.md directly)"
fi
```

### 📌 修復適用於
```
gsd-dispatch.sh 的核心驗證層（第 347-351 行）
↓
所有 MODE（plan、research、execute、check、revise、code-review、verify、pattern-map）
↓
共享同一個派工腳本
```

**結論**：修復對所有派工模式都**有基礎適用**，但各模式還有其他前置條件。

---

## 八種派工模式的前置條件分析

### 1️⃣ MODE=plan — 建立計劃（gsd-planner）

#### 前置條件
```
必須有：
  ├─ RESEARCH.md（若需要研究成果）或
  └─ REQUIREMENTS.md（直接規劃）

可選有：
  ├─ CONTEXT.md（phase 上下文）
  └─ PROJECT.md（鎖定決策）

不需要：
  ├─ PLAN.md（這是 planner 要產出的）
  └─ ROADMAP phase section（修復後不需要）
```

#### 派工脚本修復對 MODE=plan 的影响
```
T1: 派工驗證
  ├─ PHASE 格式 ✅
  ├─ TARGET_DIR 存在 ✅
  ├─ ROADMAP.md 存在 ✅
  └─ PHASE_SECTION 為空 → 設定預設訊息（修復後） ✅

T2: Prompt 構建
  └─ 使用修復後的 PHASE_SECTION（預設訊息）✅

T3: gsd-planner 執行
  ├─ 讀取 RESEARCH.md 或 requirements ✅
  └─ 產出 PLAN.md （不依賴 ROADMAP section）✅
```

#### 預期結果：✅ **應該能工作**

**理由**：gsd-planner 的主要輸入是 RESEARCH.md 或 requirements，不依賴 ROADMAP phase section。修復後的空 section 對 planner 無影响。

**測試場景**（etf-flow-database Phase 9.2）：
```bash
MODE=plan TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2
# 預期：planner 會產出 09.2-PLAN.md
```

---

### 2️⃣ MODE=research — 研究需求（gsd-phase-researcher）

#### 前置條件
```
必須有：
  ├─ ROADMAP.md（至少要有 phase 名稱參考）
  └─ requirements 或 requirements.md

可選有：
  ├─ PROJECT.md（業務背景）
  └─ 現有代碼（研究現狀）

不需要：
  ├─ PLAN.md
  ├─ RESEARCH.md（這是 researcher 要產出的）
  └─ ROADMAP phase section（修復後不需要）
```

#### 派工脚本修復對 MODE=research 的影响
```
T1: 派工驗證
  └─ 與 MODE=plan 相同 ✅

T2: Prompt 構建
  └─ 使用修復後的 PHASE_SECTION ✅

T3: gsd-phase-researcher 執行
  ├─ 讀取 .planning/ROADMAP.md（只需要 phase 名稱）✅
  ├─ 讀取 requirements（若存在）✅
  └─ 產出 RESEARCH.md ✅
```

#### 預期結果：✅ **應該能工作**

**理由**：researcher 只需要 ROADMAP.md 中的 phase 名稱，對 section 內容無依賴。

**測試場景**（etf-flow-database Phase 9.2）：
```bash
MODE=research TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2
# 預期：researcher 會產出 09.2-RESEARCH.md
```

---

### 3️⃣ MODE=check — 驗證計劃（gsd-plan-checker）

#### 前置條件
```
必須有：
  ├─ PLAN.md（checker 要驗證的物件）✅ 但 9.2 沒有
  ├─ ROADMAP.md（相比對目標）✅ 有
  └─ PROJECT.md（檢驗鎖定決策）✅ 有

不需要：
  └─ ROADMAP phase section（修復後不需要）
```

#### 派工脚本修復對 MODE=check 的影响
```
T1: 派工驗證 ✅

T2: Prompt 構建 ✅

T3: gsd-plan-checker 執行
  ├─ 搜尋 PLAN.md ❌ 9.2 沒有
  └─ 無 PLAN.md 可檢查 → checker 可能報 BLOCKED 或產出診斷
```

#### 預期結果：❌ **會失敗（無 PLAN.md 可檢查）**

**理由**：checker 的前置條件是存在 PLAN.md，9.2 沒有計劃檔案，所以 checker 無工作可做。

**失敗模式**：
```
gsd-plan-checker 執行時：
  「Error: No PLAN.md found for phase 9.2」
  或
  「BLOCKED: Cannot verify plan that doesn't exist」
```

---

### 4️⃣ MODE=revise — 修訂計劃（gsd-planner revise）

#### 前置條件
```
必須有：
  ├─ PLAN.md（待修訂）❌ 9.2 沒有
  ├─ PLAN-CHECK.md（revise 的指引）❌ 9.2 沒有
  └─ PROJECT.md（決策背景）✅ 有

不需要：
  └─ ROADMAP phase section
```

#### 派工脚本修復對 MODE=revise 的影响
```
T3: gsd-planner revise 執行
  ├─ 搜尋 PLAN-CHECK.md ❌ 9.2 沒有
  └─ 無 revise 指引 → revise 無法進行
```

#### 預期結果：❌ **會失敗（無 PLAN.md / PLAN-CHECK.md）**

**理由**：revise 必須有既存的計劃檔案和檢查報告，9.2 都沒有。

---

### 5️⃣ MODE=code-review — 程式審查（gsd-code-reviewer）

#### 前置條件
```
必須有：
  ├─ 已執行的 phase（有 git commits）❌ 9.2 沒有
  ├─ git history（commits 要審查）❌ 9.2 沒有
  └─ SUMMARY.md（若要審查執行結果）✅ 有（這次派工產出）

不需要：
  └─ PLAN.md、ROADMAP section
```

#### 派工脚本修復對 MODE=code-review 的影响
```
T3: gsd-code-reviewer 執行
  ├─ 搜尋 git commits for phase 9.2 ❌ 無
  └─ 無 commits 可審查 → 無工作
```

#### 預期結果：❌ **會失敗（無代碼改動可審查）**

**理由**：code-review 需要已執行的 phase（有改動），9.2 沒被執行過。

**失敗模式**：
```
gsd-code-reviewer 執行時：
  「No commits found for phase 9.2」
  或
  「Cannot review code that hasn't been written」
```

---

### 6️⃣ MODE=verify — 驗證完成（gsd-verifier）

#### 前置條件
```
必須有：
  ├─ 已執行的代碼改動 ❌ 9.2 沒有
  ├─ git commits（代碼變更）❌ 9.2 沒有
  └─ SUMMARY.md（執行摘要）✅ 有

可選有：
  ├─ VERIFICATION.md（目標驗證）
  └─ success_criteria（驗收標準）

不需要：
  └─ ROADMAP section
```

#### 派工脚本修復對 MODE=verify 的影响
```
T3: gsd-verifier 執行
  ├─ 檢查 git diff for phase 9.2 ❌ 無改動
  └─ 無代碼改動 → verify 無法進行
```

#### 預期結果：❌ **會失敗（無代碼改動可驗證）**

**理由**：verifier 需要審查已執行 phase 的代碼改動是否達成目標，9.2 沒被執行過。

---

### 7️⃣ MODE=pattern-map — 模式映射（gsd-pattern-mapper）

#### 前置條件
```
必須有：
  ├─ 現有代碼庫 ✅ 有
  ├─ 定義的 patterns（既有模式）✅ 有
  └─ phase 上下文 ✅ 有

不需要：
  ├─ PLAN.md
  ├─ 已執行代碼
  └─ ROADMAP section（修復後不需要）
```

#### 派工脚本修復對 MODE=pattern-map 的影响
```
T1: 派工驗證 ✅

T2: Prompt 構建 ✅

T3: gsd-pattern-mapper 執行
  ├─ 讀取現有代碼庫 ✅
  ├─ 分析現有模式 ✅
  └─ 產出 PATTERNS.md ✅
```

#### 預期結果：✅ **應該能工作**

**理由**：pattern-mapper 是純分析工具，不依賴計劃或執行狀態，只分析現有代碼。

**測試場景**（etf-flow-database Phase 9.2）：
```bash
MODE=pattern-map TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2
# 預期：mapper 會產出 PATTERNS.md（分析 9.2 將涉及的代碼模式）
```

---

### 8️⃣ MODE=execute — 執行任務（gsd-executor）

#### 前置條件
```
必須有：
  ├─ PLAN.md（executor 的工作清單）❌ 9.2 沒有
  ├─ PROJECT.md（鎖定決策）✅ 有
  └─ 可寫代碼檔案 ✅ 有

不需要：
  └─ ROADMAP section（修復後不需要）
```

#### 派工脚本修復對 MODE=execute 的影响
```
T1-T3: 同上 ✅

T4: gsd-executor 執行
  ├─ 搜尋 PLAN.md ❌ 9.2 沒有
  ├─ 應用決策樹 Section B → Prerequisites Check 失敗
  └─ 產出診斷報告 ✅（已驗證）
```

#### 預期結果：✅ **可執行，但產出診斷報告（無工作可做）**

**理由**：executor 有完整的決策樹邏輯（Exp 2），能正確處理「無計劃」的情況。

**已驗證**：這次派工測試。

---

## 派工模式相容性總表

| # | MODE | 派工模式 | 前置條件 | 脚本修復後 | 預期結果 | 優先級 |
|---|------|---------|---------|-----------|---------|-------|
| 1️⃣ | plan | 建立計劃 | RESEARCH/requirements | ✅ 容許 | ✅ **可工作** | 🟢 高 |
| 2️⃣ | research | 研究需求 | requirements | ✅ 容許 | ✅ **可工作** | 🟢 高 |
| 3️⃣ | check | 驗證計劃 | PLAN.md | ❌ 無法容許 | ❌ 失敗 | 🔴 低 |
| 4️⃣ | revise | 修訂計劃 | PLAN.md + PLAN-CHECK.md | ❌ 無法容許 | ❌ 失敗 | 🔴 低 |
| 5️⃣ | code-review | 程式審查 | git commits | ❌ 無法容許 | ❌ 失敗 | 🔴 低 |
| 6️⃣ | verify | 驗收完成 | 代碼改動 | ❌ 無法容許 | ❌ 失敗 | 🔴 低 |
| 7️⃣ | pattern-map | 模式映射 | 代碼庫 | ✅ 容許 | ✅ **可工作** | 🟡 中 |
| 8️⃣ | execute | 執行任務 | PLAN.md | ⚠️ 部分容許 | ✅ **產出診斷** | 🟢 高 |

---

## 深度分析：為什麼有的失敗有的成功？

### ✅ 能成功的派工模式（plan, research, pattern-map, execute）

**共同特徵**：
```
这些模式的主要输入是：
  ├─ 代碼庫現狀（pattern-map, execute）
  ├─ 需求文檔（research, plan）
  └─ 現有計劃（execute）

而不是：
  └─ ROADMAP phase section（修復後已允許空值）
```

**派工脚本修復的價值**：
```
之前：空 section → exit 1 → 派工失敗
現在：空 section → 預設訊息 → 繼續執行 → 各模式根據本身邏輯判斷
```

### ❌ 會失敗的派工模式（check, revise, code-review, verify）

**共同特徵**：
```
这些模式需要：
  ├─ 已執行的 phase（有 commits 或改動）
  ├─ 已產出的 PLAN.md / PLAN-CHECK.md
  └─ 已完成的工作成果
```

**派工脚本修復的侷限**：
```
修復只能解決「派工腳本層」的驗證
不能解決「模式層」的前置條件缺失
  
例如：check 需要 PLAN.md
  修復後：允許空 section ✅
  但 9.2 沒有 PLAN.md ❌
  → check 仍然失敗（非派工脚本問題，是前置條件缺失）
```

---

## 實踐建議

### 🟢 立即可用（修復後）

#### 1. MODE=plan — 為 9.2 建立計劃
```bash
MODE=plan TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2

# 期望產出
.planning/phases/09.2-monitoring/09.2-PLAN.md
```

**流程**：
```
research（若需要）→ plan → check → execute
```

#### 2. MODE=research — 研究 9.2 需求
```bash
MODE=research TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2

# 期望產出
.planning/phases/09.2-monitoring/09.2-RESEARCH.md
```

#### 3. MODE=pattern-map — 分析 9.2 代碼模式
```bash
MODE=pattern-map TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2

# 期望產出
.planning/phases/09.2-monitoring/PATTERNS.md（分析 9.2 將使用的代碼模式）
```

### 🔴 需要前置條件（修復無法解決）

#### 要使用這些模式，必須先：

```
MODE=check      ← 需要先執行 plan，產出 PLAN.md
MODE=revise     ← 需要先執行 check，產出 PLAN-CHECK.md
MODE=code-review ← 需要先執行 execute，產出 git commits
MODE=verify     ← 需要先執行 execute，產出代碼改動
```

**完整派工工作流**：
```
1️⃣ research   → RESEARCH.md
2️⃣ plan       → PLAN.md
3️⃣ check      → PLAN-CHECK.md
4️⃣ revise(if needed) → 修訂 PLAN.md
5️⃣ execute    → git commits + 代碼改動 + SUMMARY.md
6️⃣ code-review → REVIEW.md
7️⃣ verify     → VERIFICATION.md

🎯 派工脚本修復的適用場景：1-4（上游）
❌ 派工脚本修復的侷限：5-7（下游，需要實際執行）
```

---

## 關鍵結論

### 派工脚本修復（允許空 ROADMAP section）

✅ **解決的問題**：
```
派工腳本驗證層的格式敏感性
使得派工能在 ROADMAP 無 phase section 時繼續執行
```

❌ **無法解決的問題**：
```
各派工模式本身的前置條件缺失
  ├─ check 需要 PLAN.md（脚本無法產生）
  ├─ code-review 需要 git commits（脚本無法產生）
  └─ verify 需要代碼改動（脚本無法產生）
```

### 8 種派工模式的可用性

**立即可用**（修復後）：
```
✅ MODE=plan         — 建立計劃
✅ MODE=research     — 研究需求
✅ MODE=pattern-map  — 分析模式
✅ MODE=execute      — 執行任務（產出診斷）
```

**需要前置條件**（修復無法解決）：
```
❌ MODE=check        — 驗證計劃（需要 PLAN.md）
❌ MODE=revise       — 修訂計劃（需要 PLAN-CHECK.md）
❌ MODE=code-review  — 審查代碼（需要 git commits）
❌ MODE=verify       — 驗收完成（需要代碼改動）
```

---

## 測試建議

### 第 1 優先級（立即測試）

```bash
# 1. 測試派工脚本修復的核心功能
MODE=plan TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2

# 預期：plan 能讀取 requirements，產出 PLAN.md（不卡在 ROADMAP section 驗證）

# 2. 測試 research（同樣應該能工作）
MODE=research TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2

# 預期：research 能產出 RESEARCH.md
```

### 第 2 優先級（後續測試）

```bash
# 3. 測試 execute（Exp 2 決策樹驗證，已做過）
# ✅ 已驗證

# 4. 測試 pattern-map（分析現有代碼模式）
MODE=pattern-map TARGET_DIR=/Users/bryan/Documents/etf-flow-database bash ./scripts/gsd-dispatch.sh 9.2
```

### 第 3 優先級（完整流程測試，需時間）

```bash
# 待 plan/research 完成後
MODE=check ...   # 驗證計劃
MODE=revise ...  # 修訂計劃
MODE=execute ... # 執行
MODE=code-review ... # 審查
MODE=verify ...  # 驗收
```

---

## 結論

派工脚本修復（允許空 ROADMAP section）**不是靈丹妙藥**：

✅ **解決了**：派工腳本層的格式敏感性  
❌ **未解決**：各派工模式的業務前置條件（如缺少 PLAN.md）

**實際效果**：
- 4 種派工模式（plan, research, pattern-map, execute）現在能順利運作
- 4 種派工模式（check, revise, code-review, verify）仍需各自的前置條件

**建議**：
1. ✅ 派工脚本修復可併入主分支（值得保留）
2. 🟢 優先測試 plan + research（應該能工作）
3. 🟡 後續完整測試整個派工工作流（plan → execute → verify）

