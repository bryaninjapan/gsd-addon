---
status: issues_found
blockers: 2
warnings: 3
info: 2
iteration: 1
max_iterations: 3
---

# Phase 13 Dispatch Prompts Alignment (Phase 4 Polish) — Plan-Check 審查報告

**審查對象：**
- `13-01-PLAN.md`（Wave 1: plan.md 與 revise.md 對齊）
- `13-02-PLAN.md`（Wave 2: research.md 與 pattern-map.md 對齊）

**依據基準（Ground Truth）：**
- `.planning/ROADMAP.md`（Phase 13 章節）
- `.planning/phases/13-dispatch-prompts-alignment-polish/13-REQUIREMENT.md`（R1~R4, SC1~SC7）
- `.planning/phases/13-dispatch-prompts-alignment-polish/13-CONTEXT.md`（架構邊界與鎖定決策 D1~D5, C1~C4）
- 現有程式碼庫實體：`prompts/*.md`, `scripts/gsd-dispatch*.sh`, `install.sh`, `~/.claude/gsd-core/`

---

## 一、審查判定與摘要

### 判定結果：⚠️ ISSUES FOUND (2 Blockers, 3 Warnings, 2 Info)

13-01 與 13-02 在波次拆分、任務邊界、單一職責、反向驗證指令等維度整體設計清晰，但存在 **2 項阻礙執行的重大缺口（Blocker）** 以及 **3 項事實認定與邊界定義漂移（Warning）**：
1. **[BLOCKER 1]** 13-01 Task 1 未實作 `13-REQUIREMENT.md` SC4 所明定的 `prompts/plan.md` 引用 `planner.md` 之要求。
2. **[BLOCKER 2]** 13-01 與 13-02 全體任務均未安排 `13-REQUIREMENT.md` SC7（E2E revision-loop 端到端閉環測試）的執行與驗收步驟。
3. **[WARNING 1]** Plan 多處引用過時的 `scripts/gsd-dispatch.sh:344` 並誤認 `build_prompt()` 僅替換 4 個變數；事實上 `gsd-dispatch.sh` 已是 17 行 shim，`build_prompt()` 位於 `gsd-dispatch-opencode.sh:426` 及 `gsd-dispatch-hermes.sh:81` 且已原生支援 8 個模板變數。
4. **[WARNING 2]** `install.sh` 提示詞安裝段落行號漂移（實際為 74-80 行，Plan 記載為 54-63 行）。
5. **[WARNING 3]** R2.1（All 8 prompts reference revision-loop.md）之全域範圍與 CONTEXT.md 的 READ-ONLY 邊界衝突。

---

## 二、需求與成功標準覆蓋矩陣表 (Coverage Matrix)

| 需求 / 成功標準 ID | 描述 | 覆蓋任務 | 覆蓋狀態 | 查核說明 |
| :--- | :--- | :--- | :---: | :--- |
| **R1.1** | `prompts/plan.md` 加入 revision-loop 認知 | 13-01 Task 1 | ⚠️ 部分符合 | 引入了 Check→Revise→Escalate 概念，但因誤解 dispatch 變數而避開了 `{{ITERATION}}` |
| **R1.2** | `prompts/revise.md` 加入 planner-revision.md 參考 | 13-01 Task 2 | ✅ 完全覆蓋 | 加入參考連結與 targeted-edit 迴圈合約 |
| **R1.3** | `prompts/research.md` 加入 thinking-models 參考 | 13-02 Task 1 | ✅ 完全覆蓋 | 加入 5-model 研究思維模型與 When NOT to Think 規則 |
| **R1.4** | `prompts/pattern-map.md` 對齊 pattern-mapper 合約 | 13-02 Task 2 | ✅ 完全覆蓋 | 引用 `plan-phase.md §7.8` 與 `agent-contracts.md`，保留輸出規格 |
| **R2.1** | All 8 prompts reference revision-loop.md | 無完整覆蓋 | ⚠️ 邊界衝突 | 目前僅 check/code-review 引用，13-01 覆蓋 plan/revise；其餘 4 個 prompt 未被納入 |
| **R2.2** | PLAN → CHECK → (REVISE → CHECK)* 循環文檔化 | 13-01 Task 1, 2 | ✅ 完全覆蓋 | 在 plan.md 與 revise.md 雙向明確定義 |
| **R2.3** | 迭代計數器在所有輸出中可見 ("Iteration N of max 3") | 13-01 Task 1, 2 | ⚠️ 部分符合 | plan.md 生成的 PLAN.md 未明確強制標註迭代計數 |
| **R2.4** | 明確處理迭代次數上限（第 3 次升級給用戶） | 13-01 Task 1, 2 | ✅ 完全覆蓋 | 明確寫入「第 3 次持續失敗則 escalate，不自動無窮迴圈」 |
| **R3.1** | 提示詞維持一致的結構規範 | 13-01, 13-02 | ✅ 完全覆蓋 | 保持角色定位、工作目錄、讀取順序與產出結構 |
| **R3.2** | 恰當引用 gsd-core/references/ 檔案 | 13-01, 13-02 | ⚠️ 部分符合 | plan.md 遺漏 `planner.md` 引用（見 Blocker 1） |
| **R3.3** | 無未定義的 `{{VARIABLES}}` 污染 | 13-01, 13-02 | ✅ 完全覆蓋 | 嚴格維持無未經 dispatch 支援之模板變數 |
| **R3.4** | 命名與 gsd-core 工作流對齊 | 13-01, 13-02 | ✅ 完全覆蓋 | plan, revise, research, pattern-map 均對齊 |
| **R4.1~R4.4**| 設計模式整合（思考模型、合約對齊） | 13-01, 13-02 | ✅ 完全覆蓋 | 涵蓋各 agent contract 規範 |
| **SC1** | 4 個提示詞均引用 gsd-core references | 13-01, 13-02 | ✅ 完全覆蓋 | plan, revise, research, pattern-map 均有 gsd-core 引用 |
| **SC2** | 迴圈架構可見，支援 iteration tracking | 13-01 Task 1, 2 | ✅ 完全覆蓋 | 寫入 Check→Revise→Escalate 框架 |
| **SC3** | 零未定義模板變數污染 | 13-01, 13-02 | ✅ 完全覆蓋 | Negative sweep 驗證完備 |
| **SC4** | gsd-core references 正確整合 | 13-01, 13-02 | 🛑 BLOCKER | **plan.md 未加入 `planner.md` 引用** |
| **SC5** | 迭代上限升級機制落實 | 13-01 Task 1, 2 | ✅ 完全覆蓋 | 寫入 max 3 與 escalate 規則 |
| **SC6** | YAML / 輸出格式一致性 | 13-01, 13-02 | ✅ 完全覆蓋 | 保持各產物之結構定義 |
| **SC7** | E2E revision-loop 閉環測試 | **無任務覆蓋** | 🛑 BLOCKER | **無任何 Task 執行或驗收 SC7** |

---

## 三、逐條問題分析 (Detailed Findings)

### 🛑 BLOCKER 1: 缺少 SC4 所要求的 `planner.md` 引用（prompts/plan.md）
- **關聯任務**：`13-01-PLAN.md` Task 1
- **事實查核**：
  - `13-REQUIREMENT.md` SC4 明確定義：
    > `SC4: gsd-core references integrated | plan→planner.md, revise→planner-revision.md, research→thinking-models-research.md, pattern-map→pattern-mapper | grep confirms all references`
  - `13-REQUIREMENT.md` 第 57 行 Scope 亦載明：
    > `prompts/plan.md — revision-loop awareness, planner.md reference`
  - 查核 `13-01-PLAN.md` Task 1 Step 1 擬插入之內容：
    僅包含 `## REVISION LOOP (gsd-core/references/revision-loop.md)`，完全未引用 `~/.claude/gsd-core/references/planner.md`（或 `gsd-core/workflows/plan-phase.md`）。
- **影響**：實施完成後執行 SC4 驗收時，`grep planner.md prompts/plan.md` 必將失敗，導致 DoD 無法達成。
- **fix_hint**：
  在 `13-01-PLAN.md` Task 1 開頭段落（第 1 行後）加入標準 gsd-core 參考來源：
  `gsd-core reference: ~/.claude/gsd-core/references/planner.md (and workflows/plan-phase.md) — follow standard plan decomposition and goal-backward verification.`
  並於 Acceptance Criteria 與 verify 命令中補充：
  `grep -c "planner.md" prompts/plan.md # >= 1`

---

### 🛑 BLOCKER 2: 遺漏 SC7（E2E revision-loop test）驗收任務
- **關聯任務**：`13-01-PLAN.md` 與 `13-02-PLAN.md` 全體任務
- **事實查核**：
  - `13-REQUIREMENT.md` SC7 明確規定：
    > `SC7: E2E revision-loop test | Full check-revise-recheck cycle works: PLAN → CHECK → REVISE → CHECK → verification PASS | execute Phase 13 test scenario`
  - 檢視 `13-01-PLAN.md`（Tasks 1-3）與 `13-02-PLAN.md`（Tasks 1-2），所有 Task 的 verify 僅止於字串 `grep`、`diff -q` 與 `bash install.sh`，未設計任何執行端到端迴圈流程的驗證步驟。
- **影響**：提示詞靜態對齊後，無法保證派工系統在真實運作下能順暢完成 PLAN → CHECK → REVISE → CHECK 的自動流轉，遺漏了驗收標準中最具實質意義的動態驗收。
- **fix_hint**：
  在 `13-01-PLAN.md` Task 3 或新建整合驗收 Task 中，設計具體的 SC7 測試情境：
  1. 使用既有測試工具或 mock dispatch（如 `tests/test-gsd-dispatch.sh` 風格或乾跑 dry-run 模擬）；
  2. 驗證從 PLAN 生成、CHECK 產出 `PLAN-CHECK.md`、REVISE 依據報告修訂、再由 CHECK 複查為 PASSED 的完整狀態轉移；
  3. 明確列出驗收指令與預期日誌輸出。

---

### ⚠️ WARNING 1: 關於 `build_prompt()` 檔案路徑與變數支援的事實認知漂移
- **關聯任務**：`13-01-PLAN.md` 第 22, 28, 74, 90, 102, 175 行；`13-CONTEXT.md` C3
- **事實查核**：
  - Plan 多處聲明：`scripts/gsd-dispatch.sh:344 build_prompt() replaces exactly {{PHASE}}, {{TARGET_DIR}}, {{TODAY}}, {{PHASE_SECTION}}`。
  - 親自查核代碼庫確認：
    1. 自 Phase 18 起，`scripts/gsd-dispatch.sh` 已重構為 17 行的路由 shim；
    2. 真正的 `build_prompt()` 位於 `scripts/gsd-dispatch-opencode.sh:426-447` 與 `scripts/gsd-dispatch-hermes.sh:81-98`；
    3. `build_prompt()` 實際上已完整支援 **8 個模板變數**：`{{PHASE}}`, `{{TARGET_DIR}}`, `{{TODAY}}`, `{{PHASE_SECTION}}`, `{{DEPTH}}`, `{{ITERATION}}`, `{{MAX_ITERATIONS}}`, `{{CONFIG}}`。
- **影響**：
  雖然 Plan 採取保守策略（用 plain text "max 3" 而不注入變數）不致引發語法崩潰，但：
  - 引用的行號與檔案路徑嚴重漂移，損害計畫嚴謹性；
  - 驗證命令 `grep -vE "PHASE|TARGET_DIR|TODAY|PHASE_SECTION"` 過度收斂，若其他正常使用 `{{ITERATION}}` 或 `{{CONFIG}}` 的提示詞被納入掃描，會引發 false alarm。
- **fix_hint**：
  修正 Plan 中的文字參照，將 `scripts/gsd-dispatch.sh:344` 改為 `scripts/gsd-dispatch-opencode.sh:426` 及 `scripts/gsd-dispatch-hermes.sh:81`，並更新負向掃描正規表示式允許現有 8 個合法變數：
  `grep -vE "PHASE|TARGET_DIR|TODAY|PHASE_SECTION|DEPTH|ITERATION|MAX_ITERATIONS|CONFIG"`。

---

### ⚠️ WARNING 2: `install.sh` 提示詞安裝段落行號漂移
- **關聯任務**：`13-01-PLAN.md` Task 3 第 154 行
- **事實查核**：
  - Plan 記載 `install.sh:54-63 — prompts copied via cp -r prompts/* "$GSD_ADDON_HOME/prompts/"`。
  - 親自查核 `install.sh`：提示詞安裝區塊實際位於第 74-80 行。
- **影響**：執行人員對照時會浪費排查時間。
- **fix_hint**：修正為 `install.sh:74-80`。

---

### ⚠️ WARNING 3: R2.1（All 8 prompts reference revision-loop.md）與範疇邊界定義衝突
- **關聯任務**：`13-REQUIREMENT.md` R2.1 vs `13-01-PLAN.md` / `13-02-PLAN.md`
- **事實查核**：
  - `13-REQUIREMENT.md` R2.1 寫道：`All 8 prompts (including Phase 11-12 outputs) reference revision-loop.md`。
  - 目前庫存中僅 `check.md` 與 `code-review.md` 引用了 `revision-loop.md`。
  - `13-CONTEXT.md` C1 規定 Phase 11-12 產物（execute, code-fixer, verify）為 READ-ONLY。
  - `13-02-PLAN.md` 在 `research.md` 與 `pattern-map.md` 中亦未規劃引用 `revision-loop.md`（因兩者屬於 plan:pre 階段，不直接參與 plan-check 迴圈）。
  - 因此 13-01/02 執行後，僅有 4 個提示詞（check, code-review, plan, revise）引用 `revision-loop.md`。
- **影響**：驗收人員依照 R2.1 嚴格執行 `grep -l "revision-loop" prompts/*.md` 時無法達到 8 個檔案的要求。
- **fix_hint**：在 `13-REQUIREMENT.md` 與 Plan 中收斂邊界定義，明確說明：「All 8 prompts 對齊 gsd-core 規範，其中直接參與迭代迴圈之提示詞（plan, revise, check, code-review, code-fixer）明確落實 revision-loop 合約；預研與執行提示詞保持階段職責分離」。

---

### 💡 INFO 1: `prompts/plan.md` 插入點行號微調
- **關聯任務**：`13-01-PLAN.md` Task 1 第 78 行
- **說明**：Plan 描述為 `currently after line 59`，實際 `prompts/plan.md` 第 60 行為 `---`，第 62 行為 `Planning rules...`，正確插入點為第 60 行之後、第 62 行之前。以錨點文字取代絕對行號即可平穩執行。

---

### 💡 INFO 2: `pattern-map.md` 之 [PLAN-GATE] 預防性設計優良
- **關聯任務**：`13-02-PLAN.md` Task 2
- **說明**：Plan 準確查證了 `~/.claude/gsd-core/references/pattern-mapper.md` 不存在之事實，並明確提供雙軌路徑（預設 `plan-phase.md §7.8` + `agent-contracts.md`；備選 `sketch-variant-patterns.md`），展現良好的防禦性規劃水準。

---

## 四、修訂建議與後續行動指南

1. **針對 13-01-PLAN.md**：
   - 補齊 Task 1 對 `~/.claude/gsd-core/references/planner.md` 的引用與斷言（消除 Blocker 1）。
   - 修正對 `scripts/gsd-dispatch.sh` 的行號（應指向 `gsd-dispatch-opencode.sh:426`）及變數名單說明（消除 Warning 1）。
   - 修正 `install.sh` 行號為 74-80（消除 Warning 2）。
2. **針對 13-02-PLAN.md / 整合驗收**：
   - 增列 Task 或補充分步測試步驟，落實 SC7（E2E revision-loop 閉環驗證流程）（消除 Blocker 2）。
   - 澄清 R2.1 的覆蓋範圍，使 DoD 驗收條件具備無歧義的操作性（消除 Warning 3）。
