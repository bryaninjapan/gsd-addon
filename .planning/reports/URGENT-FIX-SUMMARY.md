# gsd-addon 緊急修復執行與驗收總結報告（URGENT FIX SUMMARY）

**日期**：2026-11-16  
**執行者**：GSD 專屬修復士兵（Soldier）  
**依據報告**：`.planning/reports/URGENT-FIX-REPORT.md`  
**整體結果**：P0 / P1 核心修復 100% 完成，測試套件 10/10 PASS（0 失敗）

---

## 1. 修復項目與檔案改動對比

| # | 項目 | 優先級 | 涉及檔案 | 狀態 | 驗證結果 |
|---|------|--------|----------|------|----------|
| 1 | Phase 11 MEDIUM-1：小數 Phase iteration 推斷補零缺陷修復 | P0 | `scripts/gsd-dispatch-opencode.sh`<br>`tests/test-dispatch-config-block.sh` | ✅ 完成 | A10 測試通過；10/10 PASS |
| 2 | 廢棄測試套件清理，恢復測試全綠 | P1 | `tests/test-hermes-dispatch.sh`（刪除）<br>`tests/test-hermes-workflow.sh`<br>`tests/test-model-default.sh` | ✅ 完成 | 10 個測試套件全部 PASS (0 FAIL) |
| 3 | 補齊 Phase 12 `prompts/code-fixer.md` | P1 | `prompts/code-fixer.md`（新增）<br>`scripts/gsd-dispatch-opencode.sh`<br>`scripts/gsd-dispatch-hermes.sh`<br>`scripts/gsd-dispatch-finalize.sh` | ✅ 完成 | `install.sh` 同步至 `~/.claude/gsd-addon`，byte-identical；dry-run 0 殘留佔位符 |
| 4 | Phase 11 REVIEW 狀態更新 | P0 | `.planning/phases/11-dispatch-prompts-alignment/11-REVIEW-6.md`<br>`11-REVIEW.md` | ✅ 完成 | 更新為 `status: clean` |

### 詳細改動說明

#### 任務 1：小數 Phase 補零邏輯修復（P0）
- **根因**：`printf "%02d" "16.1"` 在 bash 下會將非純整數截斷為整數 `16`，導致小數 Phase（如 `16.1`）在尋找版本化輸出目錄（`*/16.1-*`）時錯誤尋找 `*/16-*`，推斷出錯誤的 iteration。
- **改動**：
  - `scripts/gsd-dispatch-opencode.sh:307`:
    ```bash
    PADDED_PHASE="$PHASE"
    [[ "$PHASE" =~ ^[0-9]+$ ]] && PADDED_PHASE="$(printf "%02d" "$PHASE")"
    ```
  - `tests/test-dispatch-config-block.sh`:
    - 修正 `:94` 註解為：`DISPATCH_ITERATION validation runs globally on explicit values (auto-inference is scoped to check/code-review modes)`。
    - 新增測試案例 **A10**（`16.1-decimal-test/16.1-REVIEW-2.md` fixture，執行 `MODE=code-review`、phase `16.1`，斷言推斷出 `ITERATION=3`）。
- **驗證**：
  - `bash tests/test-dispatch-config-block.sh` → 10 passed, 0 failed.
  - `TARGET_DIR=... MODE=code-review DISPATCH_DRY_RUN=1 ./scripts/gsd-dispatch.sh 16.1` → `DRY_RUN: ITERATION=3`, `PROMPT_PLACEHOLDERS_LEFT=0`。

#### 任務 2：清除廢棄測試套件，恢復全綠（P1）
- **改動**：
  - 刪除已廢棄且與新版 opencode manifest 行為衝突的 `tests/test-hermes-dispatch.sh`（其斷言已被 `tests/test-gsd-dispatch-hermes.sh` 完全覆蓋）。
  - 更新 `tests/test-hermes-workflow.sh:47` 註解，移除對舊測試檔案的引用。
  - 修復 `tests/test-model-default.sh`：原測試在 `set -eo pipefail` 下使用 `cat "$SRC_SCRIPT" | grep -q ...`，當 `grep -q` 早期匹配關閉 pipe 時導致 `cat` 產生 SIGPIPE (141) 誤報失敗。改為直接針對檔案執行 `grep -q ... "$SRC_SCRIPT"`，徹底消除 pipefail 競爭。
- **驗證**：所有測試套件 100% 通過。

#### 任務 3：補齊 Phase 12 prompts/code-fixer.md（P1）
- **改動**：
  - 撰寫 `prompts/code-fixer.md`，角色定義為 `gsd-code-fixer`，負責修復 `*-REVIEW.md` 中的 CRITICAL 和 HIGH 問題。
  - 完整支援 `{{TARGET_DIR}}`、`{{PHASE}}`、`{{TODAY}}`、`{{PHASE_SECTION}}`、`{{ITERATION}}`、`{{MAX_ITERATIONS}}`、`{{DEPTH}}` 佔位符。
  - 規範產出物為 `{{PHASE}}-REVIEW-FIX.md`，具備標準 YAML frontmatter (`status`, `findings_in_scope`, `fixed`, `skipped`, `iteration`, `max_iterations`)。
  - 在 `scripts/gsd-dispatch-opencode.sh`、`scripts/gsd-dispatch-hermes.sh`、`scripts/gsd-dispatch-finalize.sh` 中註冊 `MODE=code-fixer`。
  - 執行 `bash install.sh`，確認安裝成功且 `diff -r prompts ~/.claude/gsd-addon/prompts` 與 `diff -r scripts ~/.claude/gsd-addon/scripts` 均為 byte-identical。
- **驗證**：
  - `MODE=code-fixer DISPATCH_DRY_RUN=1 ./scripts/gsd-dispatch.sh 11` → `DRY_RUN: MODE=code-fixer`, `PROMPT_PLACEHOLDERS_LEFT=0`。
  - `RUNTIME=hermes MODE=code-fixer DISPATCH_DRY_RUN=1 ./scripts/gsd-dispatch.sh 11` → `DRY_RUN: MODE=code-fixer`, `PROMPT_PLACEHOLDERS_LEFT=0`。

#### 任務 4：產出驗收報告與 Phase 11 結案
- 建立 `.planning/phases/11-dispatch-prompts-alignment/11-REVIEW-6.md`，同步覆寫 `11-REVIEW.md`，狀態更新為 `status: clean`。
- 說明 MEDIUM-1 已獲徹底修復並有 A10 測試回歸保證。

---

## 2. 單元與整合測試執行結果清單

遍歷執行 `tests/test-*.sh` 結果如下：

```
PASS: tests/test-cross-project-e2e.sh
PASS: tests/test-dispatch-config-block.sh
PASS: tests/test-dispatch-opencode-config.sh
PASS: tests/test-gsd-dispatch-chain.sh
PASS: tests/test-gsd-dispatch-debug.sh
PASS: tests/test-gsd-dispatch-finalize.sh
PASS: tests/test-gsd-dispatch-hermes.sh
PASS: tests/test-gsd-dispatch.sh
PASS: tests/test-hermes-workflow.sh
PASS: tests/test-model-default.sh
```

**測試統計**：
- 測試套件數：10
- 通過（PASS）：10
- 失敗（FAIL）：0
- 通過率：100%

---

## 3. 遺留需人工確認的項目

1. **Phase 19 Telegram 真實送達驗證**：
   - 需確認真實環境下 Telegram bot token 與 chat_id 配置，發送真實測試訊息確認手機端能收到推播。
2. **Git 提交與推送**：
   - 目前工作樹已有本次修復檔案，以及先前未提交的規劃/日誌文檔。
   - 建議軍師執行審查後，分批或統一進行 `git commit` 及 `git push`。
3. **Phase 18 / ROADMAP 文檔狀態同步**：
   - Phase 11 審查已 clean，可將 ROADMAP 中 Phase 11 相關項目標記為完成。
