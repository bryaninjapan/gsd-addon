# gsd-addon 緊急待修復報告（URGENT）

**日期**：2026-11-16
**範圍**：gsd-dispatch 派工系統與 `.planning/` 未完成項目
**方法**：逐項對照程式碼、測試與規劃文件驗證（未執行真實派工）

---

## 優先級總覽

| # | 優先級 | 問題 | 類別 | 阻塞 |
|---|--------|------|------|------|
| 1 | P0 | Phase 11 MEDIUM-1：iteration 推斷對小數 phase 錯誤 | 程式正確性 | Phase 11 無法 merge |
| 2 | P1 | Phase 12 缺 `prompts/code-fixer.md` | 功能缺口 | Phase 12 無法完成 |
| 3 | P1 | 測試套件紅燈：`test-hermes-dispatch.sh` 失敗 | 測試 | 套件信號失真 |
| 4 | P1 | Git 工作樹 33 項未提交 | 版本管理 | 規劃/驗證紀錄有遺失風險 |
| 5 | P2 | Phase 19 Telegram 真實送達待人工確認 | 人工驗收 | Phase 19 無法正式結案 |
| 6 | P2 | Phase 18 成功標準與 ROADMAP 勾選不一致 | 文件 | 無 |
| 7 | P2 | 文件漂移：Phase 6/7/10 任務清單未勾選 | 文件 | 無 |
| 8 | P3 | Phase 13–16 未實作／未規劃 | 路線圖 | 非緊急，需決策 |

---

## 1. Phase 11 MEDIUM-1：小數 phase 的 iteration 推斷錯誤（P0）

**現象**
- 來源：`.planning/phases/11-dispatch-prompts-alignment/11-REVIEW.md`（iteration 5，status: issues_found）。
- 我重現了 bash 行為：`printf "%02d" "16.1"` 的結果是 `16`（錯誤被 `2>/dev/null` 吞掉）。

**位置**
- `scripts/gsd-dispatch-opencode.sh:307`（`PADDED_PHASE=$(printf "%02d" "$PHASE" ...)`）
- 同檔 `:310`、`:314`：`find ... -path "*/${PADDED_PHASE}-*"`

**影響**
- `MODE=check` / `MODE=code-review` 派工 `16.1` 時，會用錯誤的前綴搜尋版本化輸出（`PLAN-CHECK-N` / `REVIEW-N`），可能推斷出錯的 `DISPATCH_ITERATION`，或直接歸零為 1。
- 只影響小數 phase（wave 記法，如 `16.1`）；整數 phase 不受影響。
- 靜默失敗：沒有任何錯誤輸出。

**修復步驟**
1. 只對純數字補零：
   ```bash
   PADDED_PHASE="$PHASE"
   [[ "$PHASE" =~ ^[0-9]+$ ]] && PADDED_PHASE="$(printf "%02d" "$PHASE")"
   ```
2. 在 `tests/test-dispatch-config-block.sh` 新增 **A10**（仿照 A9）：建立 `16.1-REVIEW-2.md` fixture，派工 `MODE=code-review` phase `16.1`，斷言 `ITERATION=3`。
3. 同步修正 `:87` 的測試註解（見第 7 項相關說明）。

**驗證**
```bash
bash tests/test-dispatch-config-block.sh   # 期望 10/10
MODE=code-review ./scripts/gsd-dispatch.sh 16.1   # DRY-RUN 檢查 ITERATION
```

**完成標準**：A10 通過；Phase 11 的 `11-REVIEW.md` 狀態改為 clean；ROADMAP / STATE 的 Phase 11 狀態同步。

---

## 2. Phase 12：缺少 `prompts/code-fixer.md`（P1）

**現象**
- `prompts/` 目錄只有 `verify.md`，**沒有** `code-fixer.md`（`ls prompts | grep code-fixer` 結果為 0）。
- `12-SUMMARY.md` 狀態為「⛔ BLOCKED」（2026-09-02），理由包括：無 PLAN、依賴 Phase 11 未完成。
- `12-02-PLAN.md` 的 requirements 寫的是 R1（code-fixer 安裝）與 R2（verify 安裝），但 code-fixer 本身未產生。

**影響**
- 無法自動修復 code-review 發現的問題，gsd-core 的 review → fix 循環缺一環。
- `12-SUMMARY.md` 過時，會誤導後續規劃。

**修復步驟**
1. 依 ROADMAP Phase 12 要求，基於 gsd-core `workflows/code-review-fix.md` 撰寫 `prompts/code-fixer.md`，並加 YAML frontmatter（與 Phase 11 規格一致）。
2. 依 `12-02-PLAN.md`：`bash install.sh` 同步到 `~/.claude/gsd-addon`，並確認 byte-identical。
3. 更新 `12-SUMMARY.md` 為實際狀態；更新 ROADMAP Phase 12 勾選。
4. 驗證 `verify.md` 的 `{{TARGET_DIR}}` / `{{PHASE}}` / `{{TODAY}}` 佔位符在 dry-run 中全部被替換（`PROMPT_PLACEHOLDERS_LEFT=0`）。

**完成標準**：`prompts/code-fixer.md` 存在；dry-run 無殘留佔位符；`12-SUMMARY.md` 與 ROADMAP 一致。

---

## 3. 測試套件紅燈：`tests/test-hermes-dispatch.sh`（P1）

**現象**
- 11 個套件中 10 個通過；唯一失敗的是 `tests/test-hermes-dispatch.sh`（2 PASS / 1 FAIL）。
- 失敗項：`opencode default` 斷言，預期 manifest 含 runtime 欄位，但 opencode 版本刻意不寫該欄位。
- 檔頭已標 `DEPRECATED: Phase 18 — Replaced by test-gsd-dispatch-hermes.sh`，但仍被執行。

**影響**
- 套件整體結果不為 0 failure，會掩蓋真正的回歸。

**修復步驟（二擇一）**
- **建議**：刪除 `tests/test-hermes-dispatch.sh`，其有效斷言已由 `test-gsd-dispatch-hermes.sh`（17/17）覆蓋。
- 或：改寫失敗斷言為「opencode manifest 不含 runtime 欄位」。

**驗證**：`for t in tests/test-*.sh; do bash "$t" || echo FAIL $t; done` 全部通過。

**注意**：`tests/test-hermes-workflow.sh:47` 註解仍提到此檔，刪除時一併更新。

---

## 4. Git 工作樹未提交（P1）

**現象**
- `git status --short` 共 33 項：28 個未追蹤（`??`）、5 個已修改（` M`）。
- 未追蹤主要是 Phase 16–19 的 PLAN-CHECK、REVIEW、VERIFICATION 等規劃紀錄；已修改包括 `11-REVIEW.md`、`11-VERIFICATION.md`、Phase 19 的 PLAN 檔。
- 其中包括 Phase 19 的 `19-VERIFICATION.md`，是結案證據，目前只存在於工作樹。

**影響**
- 若工作樹被重置或換機，這些紀錄會遺失；ROADMAP 寫「完成」但 git 歷史查不到證據。

**修復步驟**
1. 逐一檢視 33 項，確認沒有不該提交的內容（例如含敏感資訊的 `machines.json` 副本或 debug 暫存）。
2. 依 phase 分批提交，訊息格式 `docs(phase-NN): ...`。
3. `11-REVIEW.md` 修完 MEDIUM-1 後再提交最終版本。

**注意**：提交前需先確認要包含的檔案清單，本報告不執行提交。

---

## 5. Phase 19：Telegram 真實送達待人工確認（P2）

**現象**
- `19-VERIFICATION.md` 4/4 通過，但 STATE 記載「真實 Telegram 送達待人工確認」；`hermes send` 三次皆 exit 0，只代表命令成功，不等於訊息已送達。

**修復步驟**
1. 由你本人在 Telegram 確認收到 Phase 19 的三則 `✓ [hermes]` 通知（plan / execute / verify）。
2. 確認後在 `19-VERIFICATION.md` 或 STATE 補記確認時間。

---

## 6. Phase 18 成功標準與 ROADMAP 勾選不一致（P2）

**現象**
- ROADMAP Phase 18「成功標準」五項全部未勾選（`[ ]`），但 STATE 與 ROADMAP 狀態欄都寫 ✅ 完成。
- 其中「真實 hermes dispatch 驗證」已移交 Phase 19 並完成。

**修復步驟**：依 `18-REVIEW-4.md`（status: clean）與 Phase 19 驗證結果，把已達成的標準勾選，未達成的註明移至 Phase 19。

---

## 7. 文件漂移：已完成 phase 的任務清單未勾選（P2）

**現象**（以 `awk` 統計 ROADMAP 中的未勾選項）
- Phase 6：36 項 `[ ]`
- Phase 10：12 項 `[ ]`（狀態寫 ✅）
- Phase 18：5 項 `[ ]`
- Phase 7 的任務清單同樣大多未勾選（成功標準已勾）。

**附帶問題**：`tests/test-dispatch-config-block.sh:87` 的註解寫「scoped to check/code-review modes」，但程式實際上是無條件執行（`gsd-dispatch-opencode.sh` 中 DISPATCH_ITERATION 驗證先於 MODE 判斷）。註解會誤導維護者，依 `11-REVIEW.md` LOW 項修正。

**修復步驟**：區分「已完成」與「當時的計畫」兩類；已完成者勾選或改寫為歷史紀錄，避免之後被誤判為未完成。

---

## 8. Phase 13–16 未實作／未規劃（P3，路線圖決策）

| Phase | 現況 | 證據 |
|-------|------|------|
| 13 Prompts Polish | prompts 中 plan/revise/research/pattern-map 已存在，但無 phase 目錄與驗證紀錄 | `.planning/phases/` 無 `13-*` 內容 |
| 14 Central Repo | 僅 ROADMAP 文字，無目錄、無 PLAN | `.planning/phases/` 無 `14-*` |
| 15 Dispatch Diagnosis | 只有 `XX-dispatch-diagnosis/`（PLAN.md、STATE.md，2026-09-02），無實作 | 目錄內容為規劃文件 |
| 16 OpenCode/Codex | 只有 `16-RESEARCH.md`；無 `scripts/dispatch/codex.sh`，無 OpenCode schedule-wakeup 實作 | `scripts/`、`prompts/`、`workflows/` 無 codex 相關程式碼 |

**說明**：這些不是「半完成」而是「未開始」，不屬於緊急修復，但 ROADMAP 目前把它們列為進行中/待辦，需要決定：排入後續 milestone，或從 ROADMAP 移出並歸檔。

---

## 建議執行順序

1. **第 1 項**（MEDIUM-1 + A10）— 正確性缺陷，先修。
2. **第 3 項**（刪除／修正失敗測試）— 讓測試結果可信，之後的驗證才有意義。
3. **第 2 項**（code-fixer.md）— 解除 Phase 12 阻塞。
4. **第 4 項**（分批提交）— 修完後再提交，避免把已知缺陷一起入庫。
5. **第 5 項**（人工確認 Telegram）— 由你執行。
6. **第 6–7 項**（文件同步）— 最後統一處理。
7. **第 8 項**（路線圖決策）— 需要你決定。

## 驗證總清單（修完後跑一次）

```bash
cd /Users/bryan/Documents/gsd-addon
for t in tests/test-*.sh; do bash "$t" >/dev/null 2>&1 && echo "PASS $t" || echo "FAIL $t"; done
MODE=code-review ./scripts/gsd-dispatch.sh 16.1
MODE=code-review ./scripts/gsd-dispatch.sh 11
git status --short | wc -l   # 期望 0（提交後）
```
