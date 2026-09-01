# 派工脚本修復為什麼無法改善下游模式？ — 根本原因分析

**問題**：派工脚本修復（允許空 ROADMAP section）為什麼無法讓 check、code-review、verify 也正常工作？

**答案**：因為這不是派工**脚本**的問題，而是派工**架構**的問題。

---

## 派工架構的三層結構

```
┌─────────────────────────────────────────────┐
│ Layer 1: 派工脚本（gsd-dispatch.sh）         │
│ 職責：驗證、構建 prompt、呼叫 opencode      │
└─────────────────────┬───────────────────────┘
                      ↓
┌─────────────────────────────────────────────┐
│ Layer 2: Executor 模式（gsd-executor 等）   │
│ 職責：根據模式執行不同的邏輯                  │
│ 例：execute 執行任務、verify 驗收完成       │
└─────────────────────┬───────────────────────┘
                      ↓
┌─────────────────────────────────────────────┐
│ Layer 3: 業務前置條件（PLAN.md、commits）   │
│ 職責：提供 executor 需要的輸入資料            │
└─────────────────────────────────────────────┘
```

### Layer 1（派工脚本） — 修復有效

```
修復前：ROADMAP section 不存在 → exit 1 ❌
修復後：ROADMAP section 不存在 → 使用預設 → 繼續執行 ✅

修復的是：派工脚本層（Layer 1）的驗證障礙
```

### Layer 2（Executor 模式） — 修復無效

```
check 模式需要：
  1. 派工脚本正常執行 ✅（修復後解決）
  2. 但 check 本身需要 PLAN.md 輸入 ❌（脚本修復無法產生）

code-review 模式需要：
  1. 派工脚本正常執行 ✅（修復後解決）
  2. 但 code-review 需要 git commits ❌（脚本修復無法產生）

verify 模式需要：
  1. 派工脚本正常執行 ✅（修復後解決）
  2. 但 verify 需要代碼改動 ❌（脚本修復無法產生）
```

### Layer 3（業務前置條件） — 脚本無責任

```
PLAN.md 是誰產生的？
  ← 上一個派工（MODE=plan）產出的

git commits 是誰產生的？
  ← 上一個派工（MODE=execute）產出的

代碼改動是誰產生的？
  ← 上一個派工（MODE=execute）執行的結果

派工脚本能做什麼？
  → 驗證、構建 prompt、呼叫 opencode
  → 不能產生 PLAN.md、不能執行任務、不能產生代碼改動
```

---

## 關鍵洞察：派工脚本與 Executor 的職責分離

### 派工脚本的職責

```
gsd-dispatch.sh 的工作：
  ├─ 驗證輸入參數（PHASE、TARGET_DIR、MODE）
  ├─ 讀取派工前置檔案（ROADMAP、PROJECT.md）
  ├─ 構建 prompt（template 替換變數）
  ├─ 呼叫 opencode（執行派工）
  └─ 驗收結果（log、git diff、SUMMARY.md）

脚本 NOT 做的：
  ├─ ❌ 產生 PLAN.md（那是 planner 的工作）
  ├─ ❌ 執行任務（那是 executor 的工作）
  ├─ ❌ 審查代碼（那是 code-reviewer 的工作）
  └─ ❌ 驗證完成（那是 verifier 的工作）
```

### Executor 的職責

```
gsd-planner 的工作：
  ├─ 讀取 RESEARCH.md
  └─ 產出 PLAN.md ← 這是 Layer 3 的**輸入**

gsd-executor 的工作：
  ├─ 讀取 PLAN.md
  └─ 執行任務、產生 commits、修改代碼 ← 這是 Layer 3 的**輸出**

gsd-code-reviewer 的工作：
  ├─ 讀取 git commits ← 必須已經存在（由 executor 產出）
  └─ 產出 REVIEW.md

gsd-verifier 的工作：
  ├─ 讀取代碼改動 ← 必須已經存在（由 executor 產出）
  └─ 產出 VERIFICATION.md

gsd-plan-checker 的工作：
  ├─ 讀取 PLAN.md ← 必須已經存在（由 planner 產出）
  └─ 產出 PLAN-CHECK.md
```

---

## 為什麼修復派工脚本無法幫助 check/code-review/verify？

### 根本原因：依賴鏈

```
MODE=check 的依賴鏈：
  check 需要 PLAN.md
    ↑
  PLAN.md 來自 MODE=plan
    ↑
  plan 需要 RESEARCH.md
    ↑
  RESEARCH.md 來自 MODE=research
    ↑
  派工脚本修復只能解決派工脚本層的障礙
  但無法解決「上游派工必須先完成」的依賴
```

### 類比：工廠生產線

```
┌──────────────┐
│ 派工脚本     │ ← 修復點（允許空 section）
│（傳送帶）    │
└──────┬───────┘
       ↓
┌──────────────────────────────────────────────┐
│ 工廠流水線                                    │
├──────────────────────────────────────────────┤
│ 第 1 站：research  → 產出 RESEARCH.md       │
│ 第 2 站：plan      → 產出 PLAN.md           │
│ 第 3 站：check     → 需要 PLAN.md ✅ 有    │
│ 第 4 站：execute   → 執行任務、產出 commits │
│ 第 5 站：code-review → 需要 commits ✅ 有  │
│ 第 6 站：verify    → 需要代碼改動 ✅ 有    │
└──────────────────────────────────────────────┘

修復派工脚本
  = 讓傳送帶能正常轉動（不卡住）
  ≠ 讓每個工廠流程都有輸入

第 3、5、6 站為什麼會失敗？
  不是因為傳送帶壞了（派工脚本）
  而是因為上游流程還沒執行（mode 依賴鏈）
```

---

## 具體案例分析：為什麼 MODE=check 無法改善

### 前派工：MODE=plan（尚未執行）

```bash
MODE=plan TARGET_DIR=/etf bash ./scripts/gsd-dispatch.sh 9.2
# 產出：09.2-PLAN.md

# 派工脚本在此時：
# ✅ 驗證正常（修復後 ROADMAP section 為空也無妨）
# ✅ prompt 構建正常
# ✅ opencode 執行正常
# → 產出 PLAN.md
```

### 後派工：MODE=check（依賴前派工）

```bash
MODE=check TARGET_DIR=/etf bash ./scripts/gsd-dispatch.sh 9.2
# 失敗原因分析

失敗點 1：派工脚本層（Layer 1）
  ✓ PHASE 驗證 ✅（修復前後都正常）
  ✓ TARGET_DIR 驗證 ✅（修復前後都正常）
  ✓ ROADMAP section 驗證 ✅（修復後允許空）
  → 派工脚本層完全正常，可以呼叫 opencode

失敗點 2：Executor 層（Layer 2）
  gsd-plan-checker 執行時：
    1. 搜尋 PLAN.md ❌ 找不到（因為 MODE=plan 沒執行或失敗）
    2. 無 PLAN.md 可檢查 → checker 無法進行
  
  派工脚本能做什麼？
    → 沒有。派工脚本已經做完它的工作了
    → 派工脚本無法產生 PLAN.md
    → 派工脚本無法控制 checker 的輸入

失敗原因：
  ❌ 不是派工脚本的問題
  ❌ 是 MODE=plan 沒先執行的問題
```

### 對比：MODE=plan 為什麼不會失敗

```bash
MODE=plan TARGET_DIR=/etf bash ./scripts/gsd-dispatch.sh 9.2
# 成功原因分析

plan 的前置條件：RESEARCH.md 或 requirements
  └─ 這些檔案通常存在（可能來自 requirements.md、PRD 等）
  └─ 不依賴「前一個派工的產出」

所以 plan 可以單獨執行：
  ✅ 派工脚本驗證 → ✅ opencode 執行 → ✅ 產出 PLAN.md

而 check 不能單獨執行：
  ✅ 派工脚本驗證 → ✅ opencode 執行 → ❌ 無 PLAN.md → 失敗
```

---

## 派工脚本修復的本質限制

### 修復能改善的

```
派工脚本層的障礙：
  ❌ ROADMAP section 格式敏感性
    修復前：空 section → exit 1
    修復後：空 section → 預設訊息 → 繼續
  
  ❌ 跨專案派工的驗證障礙
    修復前：某些格式不支持 → exit 1
    修復後：寬鬆判斷 → 繼續
```

### 修復無法改善的

```
業務流程層的依賴：
  ❌ MODE=check 需要 PLAN.md
    修復派工脚本不能產生 PLAN.md
    PLAN.md 只能由 MODE=plan 產生
    派工脚本無法幫助
  
  ❌ MODE=code-review 需要 commits
    修復派工脚本不能產生代碼改動
    commits 只能由 MODE=execute 產生
    派工脚本無法幫助
  
  ❌ MODE=verify 需要代碼改動
    修復派工脚本不能執行任務
    代碼改動只能由 MODE=execute 完成
    派工脚本無法幫助
```

---

## 派工脚本修復與業務流程的邊界

### 派工脚本修復可以做

```
✅ 讓派工脚本更容錯（不易被格式卡住）
✅ 允許多種 ROADMAP 格式（段落式、表格式、混合式）
✅ 讓各種派工模式都能至少進入 opencode 執行層
✅ 不會因為 ROADMAP section 空白就拒絕派工
```

### 派工脚本修復做不了

```
❌ 產生缺失的前置檔案（PLAN.md、RESEARCH.md）
❌ 自動執行上游派工（MODE=plan 之前）
❌ 創建業務依賴不存在的模式（check 如果沒 PLAN.md）
❌ 跳過派工工作流（必須 research → plan → check → execute）
```

---

## 改善的可能性（真正的方案）

### 方案 1：自動化依賴執行（可能但複雜）

```bash
# 當前方案（不自動執行依賴）
MODE=check bash ./scripts/gsd-dispatch.sh 9.2
# 失敗：無 PLAN.md

# 自動化方案（執行依賴鏈）
MODE=check AUTO_DEPS=true bash ./scripts/gsd-dispatch.sh 9.2
# 流程：
# 1. 檢測 check 依賴 PLAN.md
# 2. 檢測 PLAN.md 不存在
# 3. 自動執行 MODE=plan 產出 PLAN.md
# 4. 再執行 MODE=check
# 成功：check 完成

成本：
  ✅ 優點：用戶只需指定最終 MODE
  ❌ 缺點：派工脚本複雜度大幅增加（需要解析依賴圖）
  ❌ 風險：自動執行上游派工，使用者可能無法控制
```

### 方案 2：清晰的失敗訊息（簡單且實用）

```bash
# 當前（修復後）
MODE=check bash ./scripts/gsd-dispatch.sh 9.2
# 產出：check 執行但無 PLAN.md 可檢查（silent failure 或 error）

# 改善方案：清晰的前置條件檢查
MODE=check bash ./scripts/gsd-dispatch.sh 9.2
# 檢查結果：
# ❌ FAIL: MODE=check 需要 PLAN.md
# 📍 前置條件：.planning/phases/09.2-monitoring/09.2-PLAN.md
# 💡 建議：先執行 MODE=plan
#    MODE=plan bash ./scripts/gsd-dispatch.sh 9.2

成本：
  ✅ 優點：簡單、清晰、用戶可控
  ✅ 優點：派工脚本複雜度低
  ✅ 優點：用戶明確知道做什麼
  ✅ 優點：易於測試和維護
```

### 方案 3：派工工作流管理器（終極方案）

```bash
# 創建一個上層編排器（超越派工脚本）
gsd-phase-workflow execute 9.2
# 自動化流程：
# 1. research
# 2. plan
# 3. check
# 4. revise (if needed)
# 5. execute
# 6. code-review
# 7. verify

成本：
  ✅ 優點：最終用戶體驗最好
  ❌ 缺點：需要新建工具
  ❌ 缺點：複雜度很高
  ❌ 缺點：調試困難
```

---

## 為什麼選擇「不改善」

### 目前的設計（分散的派工模式）

```
優點：
  ✅ 細粒度控制（用戶可選擇執行哪個 MODE）
  ✅ 靈活性高（可跳過某些環節）
  ✅ 易於調試（每個 MODE 獨立可測試）
  ✅ 複雜度低（各個 MODE 邏輯相對簡單）

缺點：
  ❌ 需要用戶了解依賴鏈
  ❌ 需要手動按順序執行
  ❌ 容易出錯（忘記執行上游派工）
```

### 改善的成本

```
方案 1（自動依賴執行）：
  成本：高（派工脚本複雜度 +50%）
  風險：高（自動執行可能不符合用戶意圖）
  收益：中（節省用戶手動執行上游的麻煩）

方案 2（清晰的前置條件檢查）：
  成本：低（派工脚本複雜度 +20%）
  風險：低（只提示，不自動執行）
  收益：高（用戶清楚知道該做什麼）

方案 3（派工工作流管理器）：
  成本：超高（新工具，100+ 行代碼）
  風險：高（新系統有新的 bugs）
  收益：高（終極用戶體驗）
```

---

## 結論：無法改善的根本原因

### 派工脚本修復的邊界

```
派工脚本的職責：
  → 驗證、構建 prompt、呼叫 opencode

派工脚本的非職責：
  → 產生業務前置條件
  → 執行業務流程
  → 管理派工依賴鏈
```

### check、code-review、verify 失敗的原因

```
不是派工脚本的問題：
  ✅ 派工脚本正常工作
  ✅ opencode 正常執行
  ✅ prompt 正常傳遞

而是業務流程的問題：
  ❌ 上游派工（MODE=plan）沒先執行
  ❌ 上游派工（MODE=execute）沒先完成
  ❌ 業務前置條件（PLAN.md、commits）不存在
```

### 修復派工脚本能改善的

```
✅ 讓派工脚本本身更健壯
✅ 讓派工脚本支持更多 ROADMAP 格式
✅ 讓派工脚本不易被格式細節卡住
```

### 修復派工脚本無法改善的

```
❌ 業務流程依賴（必須按順序執行）
❌ 業務前置條件（必須由前面的派工產出）
❌ 派工模式的業務邏輯（各個 MODE 的獨立職責）
```

**最終答案**：無法改善不是技術限制，而是設計邊界——派工脚本的職責就是「驗證和執行派工」，不是「管理業務流程」。

---

## 更好的改善方向

### 短期（派工脚本層）

1. ✅ **清晰的前置條件檢查**（已修復框架存在）
   ```bash
   MODE=check bash ./scripts/gsd-dispatch.sh 9.2
   # 檢查結果：
   # ❌ Missing prerequisite: PLAN.md
   # 💡 Run: MODE=plan bash ./scripts/gsd-dispatch.sh 9.2
   ```

2. ✅ **更好的錯誤訊息**
   ```bash
   # 當前：無輸出或隱默失敗
   # 改善後：清晰的前置條件清單
   ```

### 中期（派工工作流層）

3. 🟡 **派工執行流程文檔**
   ```
   標準派工流程：
   1. MODE=research
   2. MODE=plan
   3. MODE=check
   4. MODE=execute
   5. MODE=code-review
   6. MODE=verify
   ```

### 長期（派工編排層）

4. 🟢 **派工工作流管理器**（超越派工脚本）
   ```bash
   gsd-phase-workflow 9.2
   # 自動化完整流程
   ```

---

**報告作成**：2026-08-24
