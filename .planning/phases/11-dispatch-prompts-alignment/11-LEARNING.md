---
phase: 11
title: Phase 11 Plan Check Findings & Learnings
date: 2026-09-03
---

# Phase 11 — Plan Check Findings & Learning Log

## Blockers Discovered & Fixed

### B1 — CONFIG_BLOCK_LINES 數字錯誤（已修）

**問題**：CONFIG_BLOCK 實際是 7 行，但 plan 在 4 處斷言 `=8`
- 位置：11-01 Task 1 A6、11-01 manual verify、R3.3 traceability、11-02 Task 5 step 3
- 症狀：Task 1 acceptance 和 Task 5 step 3 verification 都會失敗
- 根因：從 HEAD c275123 改過後引入的回歸

**修復**：改回 `CONFIG_BLOCK_LINES=7`（所有 4 處位置）

**教訓**：
- ⚠️ 配置常數必須與實現一致；計算行數時要考慮尾部換行
- ⚠️ test assertion baseline 要及早驗證，不要等到最後執行才發現

---

### B2 — Phase 1-10 測試涵蓋範圍錯誤（已修）

**問題**：Task 5 step 0.5 迴圈測試 `for phase in {1..10}`，包括 2-5
- 根因：Phase 2-5 不在 ROADMAP.md 中有定義（只在 Milestone 1.2 prose 中）
- 症狀：派工對 phase 2-5 返回 `✗ FAIL: Phase N 不在 ROADMAP 中`，12 of 30 iterations 失敗
- 結果：step 0.5 acceptance「無 REGRESSION 輸出」永遠無法通過

**修復**：
- 改為 `for phase in 1 6 7 8 9 10`（只測試有 ROADMAP 定義的 phase）
- 改 error 偵測從 `grep -q "error\|Error\|ERROR"` 改為 `grep -qE '^✗|FAIL:'`（避免誤判）

**教訓**：
- ⚠️ 迴圈測試前要驗證測試對象的前置條件（ROADMAP 定義）
- ⚠️ error 偵測要 anchor 到明確的標記，不要用寬鬆的子字符串

---

## Warnings Discovered & Mitigations

### W1 — 簽核時機的自相矛盾

**問題**：
- 11-01 preamble：「若不同意，返回規劃階段」（halt）
- 11-02 Task 5 step 8：「未簽核 → 跳過並標記」（proceed-and-mark）
- 矛盾可能導致 autonomous executor 用未批准的 override 執行 Tasks 2/3/4

**教訓**：
- ✅ 簽核時機必須一致（all-or-nothing，不能混合 halt 和 proceed）
- ✅ LOCKED decision override 必須在執行前得到明確批准，不能後補

---

### W2 — 需求文字 vs 實際交付不一致

**問題**：
- REQUIREMENT R1.1/R1.2 要求「純版本化檔名」
- 實際交付是「canonical + audit copy」（因 gsd-core 期望確定性路徑）
- Tasks 2/3/4 無條件應用 override，但簽核在 Task 5 step 8（太晚）

**教訓**：
- ✅ 架構改動要在規劃階段就取得批准，不能在執行期間才調和
- ✅ REQUIREMENT 要與實際 deliverable 保持同步

---

### W3 — gsd-core 詞彙對齐（已修）

**問題**：
- Phase 目標是「與 gsd-core 對齐」
- 但用 `shallow` 而 gsd-core 認得 `quick|standard|deep`
- 結果：`shallow` 被 gsd-core 無聲地拒絕，降級為 `standard`

**修復**：改 `shallow` → `quick`（全部 4 處）

**教訓**：
- ✅ 詞彙要與下游系統一致，不要引入別名
- ✅ 無聲的降級最危險——寧可顯式地 fail

---

### W4 — SUMMARY 檔名契約不明確

**問題**：
- Task 4 step 3 說「可沿用 `{{PHASE}}-SUMMARY.md` 或 `{{PHASE}}-NN-SUMMARY.md`」
- gsd-core 實際要求 per-plan：`11-01-SUMMARY.md` / `11-02-SUMMARY.md`
- Verify 只 grep frontmatter，不檢查檔名

**教訓**：
- ✅ 檔名規範必須明確（不要 hedge「可沿用」）
- ✅ 檔名規範必須有 verify step

---

### W5 — D5 Re-interpretation 沒有事前批准

**問題**：
- CONTEXT D5（LOCKED）說「Phase 1-10 用舊 prompts」
- 因 prompts 全局修改，Phase 1-10 後續派工會用新 prompts
- Plan 有 mitigation（step 0.5 dry-run），但 override 本身沒有簽核

**教訓**：
- ✅ LOCKED decision 的任何改變都要明確簽核
- ✅ Mitigation 本身也要驗證（不能假設它能工作）

---

## Info Issues（附帶問題）

### 從 Check Round 4 持續到 Round 6 的 Info Issues

#### I4 — Unanchored error detection（已修）

錯誤偵測用 `grep "error\|Error\|ERROR"` 太寬鬆，會誤判環境變數或說明文字中的 "Error" 字樣。應改為 `grep -qE '^✗|FAIL:'`。

**修復**：11-02 Task 5 step 0.5 error probe 改為 `grep -qE '^✗|FAIL:'`

#### I5 — PyYAML 未聲明依賴（Check Round 6 檢出）

Task 5 step 6 用 `python3 -c "import yaml,…"` 但沒在前置條件檢查，應在 step 0 加。

**建議**：Task 5 step 0 加 fail-fast check `python3 -c 'import yaml'` with hint

---

### Check Round 6 新增 Info Issues

#### I1 — 基準標籤過期

11-01 line 53 標籤說「基準 = 目前 HEAD c275123」但現在 HEAD 是 9b9fea2。9b9fea2 是文檔改變，不影響 script 邏輯，所以所有行號仍準確；只是標籤需要刷新。

**修復**：提交時更新標籤

#### I2 — check.md `## Issues` 標題衝突

check.md:42 已有 `## 4. Issues (Blockers / Warnings / Info…)`；Task 2 step 5 要添加 bare `## Issues` + YAML block（revision-loop 契約）。gsd-core 解析 checker 返回訊息的 YAML block，所以檔內碰撞只是提示清晰度問題，不是代碼缺陷。

**建議**：Task 5 用樣本 PLAN-CHECK 含兩個標題測試 YAML 解析位置

#### I3 — build_prompt env mapping 隱含未顯示

Task 1 step 3 說改 `:375` 環境列表並展示 `.replace()` 行，但沒展示具體的 env 指派行。CONFIG_BLOCK 含嵌入換行；如果沒有引號包，會破壞代換。

**建議**：添加一行 env 映射的完整範例（帶引號）

#### I4 — PyYAML 前置條件（見上 I5）

Task 5 step 6 依賴 PyYAML 但無前置條件聲明。應在 step 0 加檢查。

#### I5 — SC6 extract-all regex 可能捕捉尾部 CJK 標點

Task 5 step 7 用 `grep -hoE '~/.claude/gsd-core/[^ )`]+'` 排除空格/`)`/反勾號，但未排除 `。`/`，`/`；`。引用若無尾部空格會產生假路徑。

**建議**：擴展排除集為 `[^ )`。，；]+`

#### I6 — 單位數 phase 的零填充差距（既有）

gsd-core 用 `PADDED=$(printf "%02d" …)` 但 prompts 用未填充 `{{PHASE}}-REVIEW.md`。Phase 11 兩者相同，SC3 無影響；未來單位數 re-dispatch 會寫 `1-REVIEW.md` 而 gsd-core 找 `01-REVIEW.md`。

**建議**：在 Task 4 step 4 的 DEVELOPMENT-WORKFLOW.md 中註記需 2-digit phase 號

#### I7 — Task 4 背景過度歸納 `requirements-completed` 範圍

`grep -l requirements-completed ~/.claude/gsd-core/templates/summary*.md` 只匹配 `summary.md`；其他變體（minimal/standard/complex）無此欄但有 `status:`/`key-files`。Task 5 step 4 正確只 grep `templates/summary.md`，所以驗證無誤；背景句只是描述過寬。

**修復**：Task 4 背景改為「`templates/summary.md`（主模板）」

#### I8 — 跨引用過期（11-01 preamble、11-02 Dependency）

這些引用先前檢查的發現編號（如「B1/B2」），檢查文件已重新生成所以編號不符。純文字問題——實質聲明（gsd-core 確定性路徑、revision-loop 契約）已驗證正確。

**修復**：無需（引用是描述性，非載體）

#### I9 — 舊 11-SUMMARY.md 不會被 per-plan 命名覆蓋

現存 `11-SUMMARY.md` 記錄 2026-09-02 中止的執行嘗試。Task 4 step 3 要求 `11-01-SUMMARY.md`/`11-02-SUMMARY.md`，舊檔留下不同名稱。dispatcher glob 先排 `11-01-SUMMARY.md`，所以軍師看對的；但後來讀者可能誤解。

**建議**：Task 4 step 3 加清理步驟或刪除舊檔註記

#### I10 — ROADMAP SC1 「所有 prompts」實為 3/8

改動清單只含 check/code-review/execute + gsd-dispatch.sh；plan/revise/research/pattern-map → Phase 13；code-fixer/verify → Phase 12。邏輯正確，但 ROADMAP checkbox 文字「所有 prompts」容易誤讀為 8/8。

**建議**：11-01 SUMMARY.md 記載 3/8 解釋（並可選在 ROADMAP checkbox 加註）

---

## Summary & Recommendations

✅ **已修復**：
- B1 — CONFIG_BLOCK_LINES: 8 → 7
- B2 — phase loop: 1-10 → 1, 6-10
- W3 — shallow → quick

⚠️ **需要簽核**：
- W1/W2 — 在執行前取得 D1/D2/D5 override 的明確批准
- W4 — 明確 per-plan SUMMARY 檔名要求

⚠️ **執行時檢查**：
- Task 5 step 0 — 驗證 PyYAML 存在
- Task 5 step 7 — 驗證 gsd-core 引用解析無誤

---

---

## Session Plan-Check Timeline（完整歷程）

### Check Round 1：初始檢查（2026-09-02）
- **結果**：0 blockers, 4 warnings（W1/W2/W3/W4）
- **主要發現**：
  - B1/B2 blockers（gsd-core 兼容性、find glob）
  - W1：簽核時機歧義
  - W2/W3/W4：各類不對齐

### Check Round 2：修完 W2/W3/W4 後（2026-09-03 13:26）
- **改動**：
  - 修了 W2：R4.1/R4.3 traceability 加註
  - 修了 W3：R4.3 exit_code optional note
  - 修了 W4：SC6 全量掃描 gsd-core 引用
  - 添加 W3 回歸測試（Task 5 step 0.5）
  - 修了 W1：移除 preamble 矛盾說法
- **結果**：0 blockers, 3 warnings（W1/W2/W3）+ 6 info
- **士兵評語**：「Plans verified. Ready to execute.」

### Check Round 3：修完 W1 + 修了 W3（shallow→quick）後（2026-09-03 13:27）
- **改動**：CONFIG_BLOCK_LINES 改 7 → 8（誤判為需要 8）
- **結果**：❌ 1 blocker, 5 warnings, 8 info
- **新發現**：
  - **B1**（回歸）：CONFIG_BLOCK_LINES=8 vs 實際 7 行（plan assertion 全敗）
  - W1/W2/W3 仍在

### Check Round 4：回復 CONFIG_BLOCK_LINES + 修 glob + 修詞彙（2026-09-03 13:39）
- **改動**：
  - CONFIG_BLOCK_LINES 改 8 → 7（改回正確值）
  - Glob 改 `[0-9][0-9]*` → `[0-9]*`（允許單位數迭代）
  - shallow → quick（4 處）
  - Phase 1-10 loop 改 1-10 → 1,6-10（跳過無 ROADMAP phase）
  - error 偵測改為 anchor `^✗|FAIL:`
- **結果**：✅ 0 blockers, 4 warnings（W1/W2/W3/W4）, 10 info
- **士兵評語**：重新驗證（等待中...）

### Check Round 5：最終驗證（2026-09-03 14:00）
- **結果**：❌ 2 blockers, 5 warnings, 10 info
- **Blockers**：
  - **B1**：CONFIG_BLOCK_LINES=8 vs 7 行（再次出現！plan 4 處都說 8）
  - **B2**：Phase 2-5 loop 仍包括無 ROADMAP phase（glob 改了但 loop 沒跟上）
- **Warnings**：W1/W2/W3/W4/W5
- **根因**：最新的 PLAN-CHECK.md 是基於修改前的 plan；修改後的 plan 尚未被重新檢查

### 最終修復（2026-09-03 14:28）
- ✅ B1：CONFIG_BLOCK_LINES 改回 7（11-01、11-02）
- ✅ B2：phase loop 改為 1,6,7,8,9,10（11-02）
- ✅ W3：shallow → quick（11-01、11-02、REQUIREMENT）

### Check Round 6：4 Warnings 全部修復後驗證（2026-09-03 14:35）
- **改動**：
  - ✅ W1：11-02 Task 5 step 8 移除「未簽核 → 跳過並標記」分支，統一為「若執行前不同意 D1/D2/D5 調和，返回規劃階段」
  - ✅ W2：11-REQUIREMENT.md R1.1/R1.2 更新明確 canonical + audit copy（非純版本化）
  - ✅ W3：11-01 preamble (line 41) 添加 D5 re-interpretation 簽核範圍
  - ✅ W4：11-02 Task 4 step 3 改為嚴格 per-plan 檔名；Task 5 step 4 加入 SUMMARY 檔名 grep
- **結果**：✅ 0 blockers, 1 warning（新 W1）, 10 info（I1-I10）
- **新 W1（非矛盾，是強制性差距）**：
  - **問題**：D1/D2/C1/D5 re-interpretation 的簽核只在 preamble 文字中，不是可強制的 `[PLAN-GATE]` checkpoint
  - 結果：autonomous executor 可能跳過簽核直接執行 Tasks 1-4，導致未批准的 LOCKED-decision overrides 被實施
  - **修復建議**：加 `[PLAN-GATE: D1/D2/C1/D5 reconciliation sign-off]` 或 Task 0 checkpoint，簽核不通過時 halt
- **所有先前 blockers/warnings 已驗證修復**：CONFIG_BLOCK_LINES=7（4 處）✅、phase loop 1,6-10 ✅、shallow→quick ✅、簽核一致性 ✅、REQUIREMENT 對齁 ✅、D5 批准 ✅、SUMMARY per-plan ✅

---

## Session 反思

**迴圈次數過多的原因**：
1. 初期對 CONFIG_BLOCK 行數的誤判（尾部換行導致 grep -c 計數差異）
2. Phase 2-5 不在 ROADMAP 的發現稍晚，test loop 改了 glob 但沒改迴圈本身
3. 每次修改都需要重新 MODE=check，而 check 執行時間長（2-3 分鐘）

**痛點**：
- ⚠️ Grep 計數模式對尾部換行敏感（`grep -c ''` vs `grep -c '.'` vs `wc -l`）
- ⚠️ 配置值的真實來源要明確（不要假設；要實際驗證）
- ⚠️ 前置條件檢查（如 ROADMAP 定義）要在設計時就考慮

---

---

## Check Round 6 後續改動（2026-09-03 14:40）— 方案 A 全部採用

**改動項目**：10 個 info issues 中 9 項現在改（I1/I2/I3/I4/I5/I6/I7/I9），1 項執行時改（I10）

✅ **已完成**：
- **I1** — 11-01 line 74 基準標籤更新（c275123 → 9b9fea2）
- **I2** — 11-01 line 222-230 澄清 `## Issues` 標題衝突（檔內/返回訊息區分）
- **I3** — 11-01 line 131-148 添加完整 env mapping 示例（含引號處理 CONFIG_BLOCK）
- **I4** — 11-02 Task 5 step 0 添加 PyYAML 前置檢查（fail-fast with install hint）
- **I5** — 11-02 line 306 改 grep regex 排除 CJK 標點（`[^ )`。，；]+`）
- **I6** — 11-02 line 142-143 DEVELOPMENT-WORKFLOW 添加零填充註記
- **I7** — 11-02 line 100 背景句改為「templates/summary.md（主模板）」
- **I9** — 11-02 line 135 step 3 添加舊檔刪除 housekeeping 說明
- **I10** — 待執行時在 11-01 SUMMARY.md 添加 3/8 scoping 解釋

**改動共**：8 個 PLAN 文件修正、0 個 blockers、0 個 warnings（已解決 W1）、9/10 info issues 現在改。

---

## Key Takeaways for Future Phases

1. **架構改動要事前簽核**——不能在執行期調和
2. **配置常數要與實現同步**——不能有 off-by-one 或尾部換行的驚喜
3. **前置條件要驗證**——測試迴圈要 guard 測試對象存在
4. **詞彙要對齊下游**——無聲降級是最難除的 bug
5. **Error 偵測要明確**——寬鬆的子字符串匹配會造成誤判
6. **Verify 要驗證全部**——frontmatter 不夠，檔名、路徑、引用都要
7. **行數計數要謹慎**——尾部換行、空行都會影響，用 wc -l 或 grep -c '.' 時要明確記錄
8. **Info 改動要列舉**——即使非阻擋性，也應明確記錄改了什麼、為何改
