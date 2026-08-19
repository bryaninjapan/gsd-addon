---
phase: 6
type: research
title: "GSD-Dispatch Debug Tool — Phase 6 Research"
date: 2026-08-19
status: "Complete"
scope: "06-dispatch-debug-tool (STATE.md 定義的 Phase 06：GSD-Dispatch Debug Tool)"
provides:
  - scripts/gsd-dispatch-debug.sh — 6-mode diagnostic tool (status/install/retry/logs/check-env/diagnose)
  - install.sh --verify / --fix integration + possibly new global command `gsd-dispatch-debug`
  - fixes for scripts/gsd-dispatch-chain.sh (L1-4, already drafted, uncommitted)
  - evidence/readiness for the Layer-5 hang diagnosis plan (06-L5-DIAGNOSIS-PLAN.md)
requires:
  - phase: "05-integration-testing"
    provides: working retry wrapper + clean install.sh + 27/27 UAT + 派工排障 doc
key-files-cited:
  - scripts/gsd-dispatch.sh
  - scripts/dispatch-with-retry.sh
  - scripts/gsd-dispatch-chain.sh (untracked)
  - scripts/gsd-permission-audit.sh
  - install.sh
  - gsd-config.sh
  - DEVELOPMENT-WORKFLOW.md
  - .planning/06-L5-DIAGNOSIS-PLAN.md
---

# Phase 6 Research：GSD-Dispatch Debug Tool

> 注意：ROADMAP.md 的「Phase 6 = 社區反饋與迭代」是 v1.3 的舊定義。
> STATE.md、`.planning/phases/06-dispatch-debug-tool/`（06-CONTEXT.md / 06-PLAN.md / 06-IMPLEMENTATION-CHECKLIST.md）
> 已把 Phase 06 重新定義為 **GSD-Dispatch Debug Tool**。本 research 以最新定義為準，並在 Open Questions 標記 scope 邊界。

---

## 1. Executive Summary

Phase 6 的目標是**降低派工系統（gsd-dispatch）的使用門檻與排障成本**：
建立一個無外部依賴的 bash 診斷工具 `scripts/gsd-dispatch-debug.sh`，提供 6 種模式
（`status` / `install` / `retry` / `logs` / `check-env` / `diagnose`），
並以 `--verify` 選項接入 `install.sh`。06-CONTEXT.md 已把輸出風格、UX、
自動修復邊界、install 整合、skill 優先級等決策鎖定（D1-D6）。

research 期間發現三件**會直接影響 planner 的事實**：

1. **`scripts/gsd-dispatch-chain.sh`（L1-4 產物）已存在但(1)未提交、(2)有兩個會讓它必敗的 bug**：
   第 65 行把派工腳本路徑硬編為 `~/.claude/gsd-addon/...`（違背 source==installed 原則）；
   第 74/82/90 行用 `ls .planning/phases/$PHASE` 精確目錄名，但所有 phase 目錄都叫
   `NN-slug`（如 `06-dispatch-debug-tool`），**永遠找不到目錄 → 輸出驗證必 fail**。
2. **現場就有 20+ 個卡住的 gsd-dispatch.sh 進程**（21:42/22:27/22:31/22:34 啟動），
   全部帶著舊版 gsd-framework 接口參數（`--cwd . --plan ... --target opencode`），
   而現行 gsd-dispatch.sh 只接受 position argument `<phase> [model]`；
   這些進程沒有 opencode child 卻仍卡在子 shell wait。→ `status` 模式必須能偵測並標記這種進程。
3. **唯一 log 落地點是安裝副本**：`$GSD_ADDON_HOME/.planning/soldier-logs/`
   （`gsd-dispatch.sh:97-98` + DEVELOPMENT-WORKFLOW.md:471-474），
   因此 debug tool 的 log/status 模式**必須以 `GSD_ADDON_HOME`（預設 `~/.claude/gsd-addon`）解析 log，
   不能用 `BASH_SOURCE` 反推**，否則從 source repo 執行工具時會查到不存在的 log 目錄。

建議交付拆分（依序）：6.1 debug tool 本體 → 6.2 修正並提交 chain script → 6.3 執行 L5 hang 診斷 → 6.4 文件整合。
Skill `/gsd:dispatch-debug`（D6）延後，先觀察 shell tool 使用回饋。

---

## 2. Technical Requirements

成功標準（06-PLAN.md）分解為具體技術能力：

| # | 需求 | 分解為 |
|---|------|--------|
| RQ1 | `scripts/gsd-dispatch-debug.sh`（~200 行）| 單一 bash script；bash 3.2+（macOS /bin/bash 3.2.57）；零依賴（不假設 GNU coreutils）|
| RQ2 | 6 種模式 | `status` / `install` / `retry` / `logs` / `check-env` / `diagnose`，可一次打多個（CONTEXT D4：`gsd-dispatch-debug status logs`）|
| RQ3 | 彩色 ✓/✗/⚠ 輸出 + 建議修復 | ANSI escape；僅當 stdout 是 TTY 才著色（避免污染 tee/pipe）；`--json` 輸出（CONTEXT D2）|
| RQ4 | 自動建議修復 | 只對「可自助修復」項目給建議（chmod +x、PATH、RETRY 提示、跑 install.sh）；對開 server 故障/內容錯誤/多進程卡頓只回報（CONTEXT D3）|
| RQ5 | 整合 install.sh | `--verify`（可選）與 `--verify --fix`：安裝後執行 debug tool 診斷（CONTEXT D5，非強制、分離安裝與驗證）|
| RQ6 | bash -n 通過 | 除錯模式、參數/flag 解析（`--tail N`、`--grep PATTERN`、`--fix`、`--json`）|
| RQ7 | （延伸）修正 chain script | 修 dir-lookup bug + 硬編碼路徑；提交；整合 `--verify` 驗證派工鏈（06-IMPLEMENTATION-CHECKLIST.md Step 2-4）|
| RQ8 | （延伸）L5 診斷 | 依 06-L5-DIAGNOSIS-PLAN.md 六步重現 Execute/Check 卡頓，定位根因（內容大小 / 進程洩漏 / server 限制 / pipeline 持 fd）|

平台約束：macOS 26.5.2（arm64）；**無 GNU `timeout`/`gtimeout`、無 GNU `stat`、BSD 語義 grep/sed/awk**
（因此專案已有自製 `run_with_timeout`，gsd-dispatch.sh:56-78）。`opencode` 版本：1.18.15（/opt/homebrew/bin/opencode）。

---

## 3. Current State

### 3.1 已就緒的元件（Phase 2-5 交付）

- **gsd-dispatch.sh**（437 行，source==installed 已驗證）：
  - 純 bash 逾時 helper `run_with_timeout`（`scripts/gsd-dispatch.sh:56-78`），3600s 逾時（:251），curl 5s（:243/:283），exit 124 慣例。
  - prompts-based 派工：`prompts/{research,plan,check,revise,execute,code-review,verify}.md` 7 個範本（:99/:116-120）；`build_prompt()` 用 python3 做 `{{...}}` 代換（:167-180）。
  - 失敗 exit code 傳出：`exit "$DISPATCH_RC"`（:437），retry wrapper 依賴此值。
  - log：`LOG_DIR="$PROJECT_DIR/.planning/soldier-logs"`、`phase-${PHASE}-YYYYMMDD-HHMMSS.log`（:97-98）；`mkdir -p`（:147）。
  - 輸出發現一律 `find ... -path "*${PHASE}*"`（:330/:338/:354/:371/:380）——**這是唯一的、正確的 phase-dir 解析方式**，chain script 沒有沿用它。
- **dispatch-with-retry.sh**（112 行）：MAX_RETRIES=3 / 指數退避 1s/2s（:35-36/:103）；錯誤分類 `_is_non_retryable` 用 log 內容 + `-mmin -15` 新鮮度視窗（:49-73/:62）；SIGINT/SIGTERM trap（:80）。
- **global commands**（install.sh 內嵌 heredoc）：`gsd-dispatch` 有 RETRY 分支（install.sh:124-133）；`gsd-test`（:139-157）；`gsd-addon-config`（:160-168）。
- **gsd_verify_setup()**（gsd-config.sh:101-154）：現有的最接近「install 健康檢查」的函式——但只查存在性：global dir、gsd-dispatch.sh、gsd-test、python3、PyYAML；**不查** dispatch-with-retry.sh、prompts 數量、可執行位元、PATH 是否含 ~/.local/bin、RETRY 路由。
- **排障文檔**：DEVELOPMENT-WORKFLOW.md:346-492「派工排障與重試機制」（9 章節），含大家公認的 log 路徑（:471-474）、\r 誤判警示（scratch 見 :324-326 註釋）、retry 決策表（:369-385）。
- **安裝複製機制**：install.sh:44-52 自動把 `scripts/*` cp 進 `$GSD_ADDON_HOME/scripts/` 且 `chmod +x *.sh` → **新 debug tool 只需放進 scripts/ 就會被安裝並可執行**。

### 3.2 缺口 / 需變更

| 項目 | 現況 | 位置 |
|------|------|------|
| debug tool 本身 | 不存在 | 需新建 `scripts/gsd-dispatch-debug.sh` |
| install.sh 旗標解析 | 完全沒有 `case "$1"`；`--verify` 不存在；安裝結束一律跑 gsd_verify_setup（install.sh:188-193） | 需加入旗標解析 + 選用診斷 |
| 全域命令 `gsd-dispatch-debug` | 不存在 | 需在 install.sh 加 heredoc（複製 gsd-addon-config 模式 :160-168）|
| chain script | 已存在、未追蹤（`git status`: `?? scripts/gsd-dispatch-chain.sh`）、有 2 個必敗 bug、`set -e` 非專案慣例的 `set -euo pipefail` | 修正 + 提交 |
| L5 根因 | 未執行；已有診斷計畫（06-L5-DIAGNOSIS-PLAN.md）、6 個待確認設計問題（06-IMPLEMENTATION-CHECKLIST.md:10-175）| 需排入執行 |
| 文件 | DEVELOPMENT-WORKFLOW.md 已有排障章節但無 debug tool 用法；GLOBAL-SETUP.md 教學仍寫舊接口 `gsd-dispatch 1 local`（gsd-addon/GLOBAL-SETUP.md:134/:206, gsd-framework 同）| 需同步 |

### 3.3 現場證據（2026-08-19 22:38 觀察，正在發生）

- **卡住的派工進程是真實且即時的**：20+ 個 `bash .../gsd-dispatch.sh` 存活，啟動時間 21:42–22:34，皆**沒有存活 opencode child、沒有 watcher sleep child**，仍卡在子 shell wait；其命令列為舊接口
  `gsd-dispatch --cwd . --plan .../03-0N-PLAN.md --target opencode`，而現行腳本只收 position argument（`<phase> [model]`）→ **接口不匹配的濫用產生殭屍派工**。
- **chain script 正在跑並卡在 output 驗證**：`bash -x scripts/gsd-dispatch-chain.sh 6`（PID 26901，22:34 啟動）→ 第一個 research 派工完成後，會檢查 `.planning/phases/6/*-RESEARCH.md`（chain:74）→ 目錄 `6` 不存在 → **必然 exit 1**。
- log 目錄已累積 48 個 log（`~/.claude/gsd-addon/.planning/soldier-logs/`）。
- 目前 opencode server（:4096/session）未在運行 → `status` 模式的 server liveness 檢查要能容忍「未啟動」並降級為提示，不能卡死（沿用 gsd-dispatch.sh:243 的 `curl --max-time 5` 模式）。

---

## 4. Recommended Approach

### R1. debug tool 設計（RQ1-RQ6）

- **單一檔案 `scripts/gsd-dispatch-debug.sh`**，bash 3.2+、`set -euo pipefail`（專案慣例）。
- **模式路由**：`gsd-dispatch-debug [mode...] [flags]`（可多模式依序執行，CONTEXT D4）。flags：`--tail N`、`--grep PATTERN`、`--fix`、`--json`、`--no-color`。
- **Home 解析（關鍵）**：`GSD_ADDON_HOME="${GSD_ADDON_HOME:-$HOME/.claude/gsd-addon}"`，**不動 BASH_SOURCE**。log 一律查 `$GSD_ADDON_HOME/.planning/soldier-logs/`。提供 `GSD_SOURCE_DIR`（選用）只在 source checkout 上比較 source/installed 一致性。
- **status**：`pgrep -fl -f 'gsd-dispatch\.sh'` + `ps -o pid,lstart,etime,command`；每個 PID 解析 MODE/PHASE（從 args 或 env 不可得時標 unknown）；**偵測 unsupported-arg**（command 含 `--cwd`/`--plan`/`--target` → 標「unsupported interface, likely stuck」）；統計 opencode child 數；比對該 PID 最近 log 的 mtime（存活 ≥30min 且 log 無新寫入 → 「likely stuck」）；輸出 kill 建議（`kill <pid>`），但不自動殺（CONTEXT D3 引導式）。
- **logs**：`ls -t $GSD_ADDON_HOME/.planning/soldier-logs/phase-*.log`；`--tail N`（預設 100）；`--grep` 用 `grep -E`；顯示 CRC 統計並**自動過濾 \r（`tr -d '\r'`）後再 grep/呈現**，並警告「log 含 \r，tail 行數會誤判」——這是文檔化過的 gotcha（gsd-dispatch.sh:324-326）。
- **install（RQ5 依賴）**：擴充 gsd_verify_setup 的缺口檢查（§3.1）：7 個 prompts 存在、dispatch-with-retry.sh 存在且 `-x`、3+ 個 global command 存在、`~/.local/bin` 在 PATH、opencode 存在（`command -v`）、python3 存在；可選（GSD_SOURCE_DIR 設定時）`cmp -s` 做 source/installed 一致檢查（Phase 3 原則）。
- **retry**：顯示當前 `RETRY`、`MAX_RETRIES`/`INITIAL_DELAY`、wrapper 存在性；快速自檢：用 tmp log 測 `_is_non_retryable` 的關鍵字分類（permission denied / err_ / 124）是否如文件（DEVELOPMENT-WORKFLOW.md:369-385）。
- **check-env**：GSD_ADDON_HOME、BIN_DIR、PATH 子字串、opencode 版本、python3 版本、logs 目錄可寫。
- **diagnose**：依序跑 status→install→retry→check-env→logs（--grep 預設 `err_|timeout|permission`）→ 彙整報告 + 建議（每項對應 CONTEXT D3 的可自助/不可自助分類）。
- **exit code 契約（供 install.sh --verify 使用）**：`0`=健康；`1`=有可自助修復項（--fix 未提供，或已提供但殘留問題）；`2`=不可自助環境錯誤。→ planner 的 UAT 可依此寫 gateway。
- **JSON**：`--json` 時每 mode 用 `python3 -c 'import json,sys; json.dump(...)'` 輸出單一 JSON doc（專案已用 python3 處理 JSON，gsd-permission-audit.sh:147）。

### R2. install.sh 整合（RQ5, CONTEXT D5）

```bash
bash install.sh                 # 現行行為不變（exit 0）
bash install.sh --verify        # 安裝後跑 diagnose；有問題時 exit 1（但照印安裝成功訊息）
bash install.sh --verify --fix  # 同上 + 只自動套用安全修復（chmod +x）
```
在 install.sh 頂部加 arg 解析；在完成段（install.sh:188-193）後插入診斷呼叫；**不把診斷失敗硬拒於安裝**（sandbox/CI 相容），僅在 --verify 時反映 exit code。

### R3. 全域命令

在 install.sh 加第 4 個 heredoc `gsd-dispatch-debug`（複製 gsd-addon-config 模式 install.sh:160-168）：exec 到 `$GSD_ADDON_HOME/scripts/gsd-dispatch-debug.sh`。文件名/命令名統一為 `gsd-dispatch-debug`（與 CONTEXT/PLAN 一致）。scripts/*.sh 已自動安裝，無需改複製邏輯。

### R4. chain script 修正（RQ7）

合併前必改（否則連第一輪 output 驗證都過不了）：
1. **dir 解析**：把 chain:74/82/90 的 `ls "$TARGET_DIR/.planning/phases/$PHASE"/*-RESEARCH.md` 改成與 gsd-dispatch.sh 相同手法：
   `find "$TARGET_DIR/.planning/phases" -maxdepth 1 -type d -name "*${PHASE}-*"` 再對配到的最後/唯一目錄做 `*-RESEARCH.md` glob；多個配對時列出讓用戶選。
2. **路徑不要硬編**：chain:65 改為 `"$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/gsd-dispatch.sh"`（與 gsd-dispatch.sh:92 一致），避免測試時打到未安裝的舊版。
3. 慣例：`set -euo pipefail`（chain:15 現在只有 `set -e`）。
4. 明確透傳 RETRY/MODEL/VARIANT（env 已透傳，只需在 header 註明並在成功標準加一個 `RETRY=true gsd-dispatch-chain.sh N` 用例）。
5. 提交（目前 untracked）。

06-IMPLEMENTATION-CHECKLIST.md 的 6 個待確認問題（Q1 mode 順序、Q2 輸出檔案 glob、Q3 失敗行為、Q4 TARGET_DIR、Q5 MODEL、Q6 重試）→ 見 §7 OQ-1，交給用戶拍板，其中 Q2/Q4 已被現有實作事實解答（現作已支援 TARGET_DIR=傳入、應改 glob）。

### R5. L5 診斷（RQ8）

依 06-L5-DIAGNOSIS-PLAN.md 六步（100-135min）執行，做為獨立子任務（不阻塞 debug tool shipment）：
- 優先步驟 2（內容 size 閾值：<100KB ok / 100-500KB 邊界 / >500KB 高危）與步驟 4（monitor.csv 進程/記憶體/fd）。
- 新增一條假設（本次 research 的現場證據）：卡住的派工**無 opencode child 卻仍卡在 `( cd; run_with_timeout ) | tee` 的 wait** —— 懷疑 opencode 派生出的 detach child 持有 pipe write-end 導致 tee 收不到 EOF（pipeline 永不結束）。步驟 4 的 FD 計數可直接驗證此假設。
- 診斷工具提供 `status` 的「likely stuck」偵測正是這條假設的實用化。

---

## 5. Common Pitfalls

1. **phase 目錄精確名 vs `NN-slug` 名**：`.planning/phases/` 下目錄全是 `02-dispatch-timeout-hardening`、`06-dispatch-debug-tool`，**沒有任何裸數字目錄**。凡是用 `ls .planning/phases/$PHASE` 的程式（chain:74/82/90）必然失敗。統一用 gsd-dispatch.sh:330 的 `-path "*${PHASE}*"` 手法。注意 `*${PHASE}*` 子字串匹配的副作用：`PHASE=1` 會同時配到 `01-…`、`11-…`、`1.2a-…`——**要有「多個配對」處理**。
2. **GSD_ADDON_HOME vs BASH_SOURCE 的 log 位置分歧**：安裝副本的 log 在 `$GSD_ADDON_HOME/.planning/soldier-logs`；source checkout 直接跑 `scripts/gsd-dispatch.sh` 會寫到 source 的 `.planning/soldier-logs`。debug tool、文檔（DEVELOPMENT-WORKFLOW.md:471-474）、retry wrapper（dispatch-with-retry.sh:42-43 是 PROJECT_DIR 推算）都指向**安裝副本**。設計時只用 `GSD_ADDON_HOME`，避免「工具裝好卻查不到 log」。
3. **macOS 沒有 GNU timeout/gtimeout/stat**：不得依賴 `timeout`、`stat -c`/`stat -f%z`（Phase 3 已踩過並改用 `wc -c`，gsd-dispatch.sh:271）。「依賴外部 timeout」的寫法會讓工具在別人的 mac 上直接壞。
4. **`\r` 卡住假象**：log 大量 `\r`（進度覆寫）會讓 `tail` 行數與直覺不符（DEVELOPMENT-WORKFLOW.md gotcha / gsd-dispatch.sh:324-326）。logs/diagnose 模式先 `tr -d '\r'` 再 grep，且明確警告。
5. **舊接口進程會偽裝成「正常派工」**：現場 20+ 個 `--cwd/--plan/--target` 進程仍存活。若 status 模式只數 `pgrep gsd-dispatch` 就報「有派工進行中」，用戶會被誤導。必須解析 args 並標記 unsupported interface。
6. **`set -e` 與退出碼捕捉**：`set -e` 下 `cmd; rc=$?` 會在失敗時直接中止（Phase 4 SUMMARY 已踩過）。捕捉退出碼要用 `cmd && rc=0 || rc=$?`（dispatch-with-retry.sh:88）。debug tool 內部巡迴列印每個檢查項時不是每個失敗都該中止——用函式包裝並回傳分數。
7. **colors 污染 pipe**：背景/CI 跑診斷時 ANSI 會進 log（`tee`）。僅 `[[ -t 1 ]]` 且無 `NO_COLOR`/`--no-color` 時著色（gsd-dispatch-chain.sh:38-42 目前無此保護，可順手補上）。
8. **`find ... | grep -q . || exit 1` 在既有檔案為 0 個時誤以為失敗**：chain 的 output 驗證除 dir bug 外，glob 配到多個檔時 `ls` 的多行也 ok——修 py 時統一改成「計數 ≥1 且非空」。
9. **gsd_verify_setup 的「只查存在」盲區**：它說 setup OK 但 scripts 可能不可執行、prompts 缺 2 份、PATH 沒有 ~/.local/bin。debug tool 的 install 模式要補 -x bits 與計數與 PATH 檢查（§3.1 清單）。
10. **`opencode run` 的 prompt 是整串塞進 argv**（本次派工的 `ps` 顯示整份 prompt 在 command line）：超大 ROADMAP/PLAN 內容會把 argv 撐爆或觸發 ARG_MAX（macOS ~256KB）。L5 診斷的「內容過大」假設（>500KB 高危）與此直接相關——若有大 phase，應在 dispatch 前壓縮/分段（L5 發現 A/B 的修復方向）。

---

## 6. Architectural Responsibility Map

5 層皆為 shell/文件層，無跨服務縱向切割；以下定義「能力→層」對應，plan-checker 可據此驗證 tier placement：

| 層級 | 元件 | 職責 | 本 phase 變更 |
|------|------|------|--------------|
| L0 派工核心 | `scripts/gsd-dispatch.sh` | 實際執行 opencode run、逾時、log、liveness、exit code | **不改**（除非 L5 診斷證明需要，另立小任務）|
| L1 重試包層 | `scripts/dispatch-with-retry.sh` | 錯誤分類 + 重試 | **不改**；debug tool 只讀其邏輯做 retry 模式自檢 |
| L2 編排鏈 | `scripts/gsd-dispatch-chain.sh` | research→plan→check 串接 | 修正 dir-lookup、路徑硬編、`set -euo pipefail`、提交 |
| L3 診斷面 | `scripts/gsd-dispatch-debug.sh`（新） | status/install/retry/logs/check-env/diagnose + 建議 + --fix + --json | **本 phase 主產物** |
| L4 安裝/CLI 面 | `install.sh` + `~/.local/bin/*` | 裝載、PATH、`--verify` 整合、全域命令 | 加 arg 解析 + `gsd-dispatch-debug` heredoc + --verify 呼診斷 |
| L5 知識/文件面 | DEVELOPMENT-WORKFLOW.md、DISPATCH-COMPLETE-GUIDE.md、GLOBAL-SETUP.md、（skill 延後）| 排障流程、log 位置、介面教學 | 補 debug tool 用法；**修正 GLOBAL-SETUP 舊接口教學** |
| L6 外部可觀測面（唯讀）| `ps`/`pgrep`/`opencode`/logs 檔案系統 | 進程/伺服器/檔案狀態來源 | debug tool 為 consumers，無直接變更 |

---

## 7. Open Questions

- **OQ-1 (OPEN, 需用戶拍板)** 06-IMPLEMENTATION-CHECKLIST.md 的 6 個設計問題：Q1 mode 順序（建議 research→plan→check，Option A）、Q2 輸出檔案 glob（建議 glob pattern）、Q3 失敗行為（建議 fail-fast）、Q4 TARGET_DIR 支援（現作已寫了支援，保留 Option B）、Q5 MODEL（建議預設 deepseek，env 可覆蓋）、Q6 鏈層重試（建議不放，交給下層 RETRY）。（現作已部分實作，需合併確認。）
- **OQ-2 (OPEN, 需用戶決策)** Phase 6 milestone 邊界：STATE.md 說 Phase 06 = Debug Tool；但 L1-4 chain fix + L5 診斷緊鄰且素材已備。**建議**：Debug Tool（6.1）為承諾範圍；chain fix（6.2）+ L5 診斷（6.3）為同 phase 的後續子任務。ROADMAP.md 的舊「社區反饋」定義需另立說明/改寫。
- **OQ-3 (OPEN, 需用戶確認路徑)** 要不要在 debug tool 內做 source/installed 一致檢查（`cmp -s`）？需要的話 source checkout 路徑必須提供（`GSD_SOURCE_DIR` env），否則預設關閉。
- **OQ-4 (OPEN, 需用戶決定)** 現場 20+ 個卡住/舊接口派工進程要現在手動清掉（用戶自己的 session），還是交給 status 模式偵測後用戶自行 kill？**建議**：先手動 `pkill -f 'gsd-dispatch.sh'` 清理（它不會殺 opencode server），再讓 status 模式對未來的事件做偵測。
- **OQ-5 (OPEN, 需用戶 OK)** 全域命令是否需要新增 `gsd-dispatch-debug`（第 4 個 bin）？**建議**：要，命名即工具名，避免「先 `.../scripts/gsd-dispatch-debug.sh` 再裝命令」的兩段式學習成本（D1 的 6 個場景都把它當命令用）。
- **OQ-6 (OPEN, 需用戶拍板)** `install.sh --verify` 失敗時的 exit code 語義：**建議** `0` 健康 / `1` 有可自助修復項 / `2` 不可自助環境錯誤；僅在 `--verify` 時反映，普通 `install.sh` 維持 exit 0（D5 兼容 CI/沙盒）。
- **OQ-7 (OPEN, 待 L5 出結果)** L5 hang 根因（pipeline 持 fd vs 內容過大 vs server 限制）未定；若證實是 gsd-dispatch.sh 的 `(…) | tee` 結構問題，**觸發 L0 的極小改動子任務**（如改用 `> >(tee)` 或獨立 fd），需再立一個小 plan。
- **OQ-8 (RESOLVED inline)** 唯一 log 位置是安裝副本（非 TARGET_DIR、非 source）——已被 gsd-dispatch.sh:97-98、retry wrapper:42-43、DEVELOPMENT-WORKFLOW.md:471-474 三處一致證實，debug tool 以 `GSD_ADDON_HOME` 解析。
- **OQ-9 (RESOLVED inline)** `gsd-dispatch-chain.sh` 的存在與內容——已確認存在、未提交、含 2 個必敗 bug（§3.2/§4 R4），不是「待從頭寫」而是「待修正+提交」。
- **OQ-10 (RESOLVED inline)** 現行安裝副本是否與 source 一致——`diff -q` 對 gsd-dispatch.sh 與 dispatch-with-retry.sh 均為一致；chain script 未安裝（`~/.claude/gsd-addon/scripts/` 中不存在）。

---

*Phase: 06-dispatch-debug-tool*
*Research: 2026-08-19*