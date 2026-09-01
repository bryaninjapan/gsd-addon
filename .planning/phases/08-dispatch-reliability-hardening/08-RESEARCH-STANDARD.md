---
phase: 8
wave: 3
type: research
title: "Dispatch Central Audit Log System — Log Structure, OpenCode Session ID, Concurrency & Event Schema Design"
date: 2026-08-24
status: ready-for-planning
---

# Phase 8 Research (8.3): Dispatch Central Audit Log System

> 本檔是 Phase 8 最後一項未交付工作 **ROADMAP 8.3「Dispatch Central Audit Log System」** 的研究產出。
> Phase 8 的 8.1（debug log 可視性）、8.2（MODE=pattern-map）、8.3 軟性 idle timeout（exit 125）均已交付；
> 本 phase 剩下的就是 8.3 中央審計日誌系統。設計先決（DISCUSS-FINAL）已定：**方案 B（手動 finalize）+ 派工脚本進程監控**。
> 本 research 回答 ROADMAP 8.3 Research Scope 的四個關鍵問題，並把架構決策收斂到 planner 可直接拆 task 的程度。
>
> ⚠️ 檔案名注意：同目錄另有 `08-research.md`（小寫，2026-08-24）是**派工用的研究 prompt 規格**（任務展開），非研究報告；
> git 歷史上有兩份舊檔（`8-RESEARCH.md`、`8-SUMMARY.md` 於 08-02 規劃時代產出，現已在 working tree 標記刪除）。
> **本 `08-RESEARCH.md` 是唯一的架構權威**，planner 以它為準，勿再重複驗證。

---

## Executive Summary

OpenCode 1.18.15 已在每次派工時把**完整 debug 證據寫進現有的 `-debug.log`**（logfmt 格式），其中**已經包含 session ID**（`session.id=ses_*`）與每次執行的 `run=*` 執行序 ID——這是本次研究最重要的發現，**Phase 8.3 不需要任何新旗標即可拿到可追溯的 correlation ID**（解析既有 debug log 即可；另有三個備用管道：`opencode session list`、`opencode export <id>`、SQLite `opencode.db`）。

同時研究把 ROADMAP 8.3 的「待驗證」項目全部收斂：

| Research 問題 | 結論 | 證據 |
|---|---|---|
| 1. 實際派工日誌結構 | **目錄是 `.planning/soldier-logs/`（不是 `.planning/dispatch-logs/`）**；soldier log + `-debug.log` 共用同一 `LOG_TS` stem | `gsd-dispatch.sh:195-198` + 兩個專案的實體 log |
| 2. OpenCode session ID | **可取得**：解析 `-debug.log` 的 `session.id=ses_*`；無 session env var（opencode 1.18.15 文件確認） | `phase-8-20260821-233651-debug.log`、soapwave `phase-3-20260824-010523-debug.log`、opencode docs |
| 3. 多波/並發派工安全性 | **目前不安全**，3 個實證 race：同秒 `LOG_TS` 檔案互相覆寫、`.idle-fired` marker 共享路徑、同專案並發時 git range/越界誤判。建議在本 phase 隨審計系統一起修 | `gsd-dispatch.sh:196, 433, 381/495/505` |
| 4. event log schema | 依「快速診斷卡住點」原則設計，事件對應 Golden Path 7 階段 + 4 Playbook 觸發點 | `08-03-DISCUSS-FINAL.md` + `standard-dispatch-workflow.md` |
| 5. gsd-dispatch-debug retry 機制 | **純手動**：`mode_retry` 只檢查 retry wrapper 存在；真正重試在 `dispatch-with-retry.sh`（`RETRY=true` 路由） | `gsd-dispatch-debug.sh:132-179` + `dispatch-with-retry.sh:49-73` |

**架構決策（已收斂）**：獨立中央 repo（`gsd-dispatch-logs`）、每派工一份 `-manifest.json`（本地狀態、並發安全、interruption 可留存）、`gsd-dispatch-finalize` 讀本地 → 產 event YAML → push 中央 repo → 標記 finalized；中央 repo 按月分目錄並附可重新生成的 index；日誌保留一個月按月歸檔（討論時用戶確認）。

---

## 1. Technical Requirements — 8.3 到底需要什麼

把 ROADMAP 8.3 目標拆成 planner 能直接排 task 的能力清單：

1. **每派工唯一的身份 + 終端狀態追蹤**（新增）
   - 產生穩定、跨程序可重建的 `dispatch_id`，並保證同專案同秒並發不俗撞（現有 `LOG_TS` 不滿足）。
   - 每次 `gsd-dispatch.sh` 啟動即寫一份**本地 manifest**（start 元資料），opencode 結束後補寫**終端元資料**（rc、duration、session_id、git before/after）。
   - 目標：「slave 被 kill / 中斷時，本地仍留有足以判斷「interrupted」與產生 event log 的紀錄」——對應 Approach B 的不可靠性前提。

2. **OpenCode session ID 擷取**（新增，純解析）
   - 從既有 `-debug.log` 萃取 `session.id=*`（第一筆 `message=created id=ses_*`）。
   - 不新增 opencode 旗標、不改變現有 log 分流（不能動 `2>>` 與 `| tee` 的既有契約）。

3. **`gsd-dispatch-finalize` 命令**（新增工具）
   - 範疇：讀 manifest + log → 產生 structure event YAML（對 Golden Path 7 階段 + Playbook 觸發點）→ commit+push 到中央 repo → 本地標記 finalized。
   - CLI：`gsd-dispatch-finalize [dispatch-id]`（無參 = 最近一個未 finalize）、`--list-pending`、`--status <auto|success|failed|interrupted>`、`--note`、`--project <dir>`、`--dry-run`、`--no-push`。
   - push 失敗（網路）需可重試／`--no-push` 保留本地，不能讓「中央不可達」吃掉 event log。

4. **本地狀態追蹤**（新增）
   - 每個專案的 unfinalized dispatches 可被 `--list-pending` 列出；finalize 後狀態明確（manifest 標記 / 移入 local staging）。

5. **Event log 設計**（新增）
   - `dispatch` 標頭 + `events[]` 陣列；事件 type 對應 Golden Path 7 階段（research/plan/check/revise/execute/code-review/verify）與 4 個 Playbook；`artifacts` 指向 SUMMARY/兩份 log/manifest。
   - event type 用**穩定 enum**，讓 Playbook 配對（`playbook_applies`）可被一致查詢。

6. **派工脚本進程監控最小強化**（新增，改 `gsd-dispatch.sh`）
   - opencode 消失（非 idle、非 hard timeout）即記錄 `interrupted`——實作方式收斂為：`run_with_timeout` 結束後一定把 `rc`/duration 寫入 manifest（目前 rc 只在 stdout banner + final exit），不新增第三 watcher。

7. **並發硬化**（新增，改 `gsd-dispatch.sh`）
   - 唯一 log stem（timestamp+PID）、namespace 化 `.idle-fired` marker、manifest 原子寫入（每檔獨立，temp+mv）。
   - 這同時是「中央 repo 並發安全」的本地前提（討論待驗證項目）。

8. **中央 repo scaffolding + 聚合**（新增）
   - 獨立 git repo、`YYYY-MM/` 分月、每次 finalize 時重新生成 `INDEX.md`（可交叉分析 + Playbook 有效性追蹤）、認證沿用現有 GitHub 憑證。
   - 聚合產物（跨專案統計）以**可重建檔案**為原則，避免 cron 依賴（討論 Q1 已證實 cron 不可靠）。

9. **文件 + 測試 + debug 工具整合**（新增）
   - `DEVELOPMENT-WORKFLOW.md`、`gsd-dispatch-debug.sh` 新增 `pending`/`finalize` 健康檢查模式、`install.sh` 安裝新 global command、`tests/test-gsd-dispatch-finalize.sh`（+ 擴充既有 `test-gsd-dispatch.sh` 涵蓋 manifest/session-id 解析）。
   - source/install 零 drift 驗證（沿用 Phase 7/8 的 `install.sh` 驗證慣例）。

**明確排除（非 8.3 範圍）**：改進派工完成率（那屬 Exp3 checkpoint，Phase 9 方向）、Playbook 內容本身、自動 push（方案 A，已否決）。

---

## 2. Current State — 現況與證據

### 2.1 派工日誌實際結構（Research 問題 1：RESOLVED）

**實體目錄與命名**（`gsd-dispatch.sh`）：
```
scripts/gsd-dispatch.sh:195  LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
scripts/gsd-dispatch.sh:196  LOG_TS="$(date +%Y%m%d-%H%M%S)"
scripts/gsd-dispatch.sh:197  LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}.log"
scripts/gsd-dispatch.sh:198  DEBUG_LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-debug.log"
```
- 兩份 log **共用同一個秒級 timestamp stem**（單次 `date` 呼叫，註解明言避免跨秒對不上）。
- 開頭 banner（`gsd-dispatch.sh:383-395`）只寫到**終端 stdout**，**不在** log 內（log 只收 opencode 子 shell 的輸出，見 `:441`）。
- opencode 呼叫（`gsd-dispatch.sh:425-441`）：`cd "$TARGET_DIR"` 後 `opencode run ... --print-logs --log-level <LEVEL> <prompt>`，`2>>DEBUG_LOG_FILE`，stdout 經 `| tee LOG_FILE`。
- `mkdir -p LOG_DIR` 在 `:377-378`；**目前沒有**任何「派工開始」元資料檔。

**實例（gsd-addon）**：
- soldier log `phase-8-20260821-233651.log`（5.7KB）：opencode stdout，人類 prose（「I'll start by reading...」），無結構欄位。
- debug log `phase-8-20260821-233651-debug.log`（228KB）：**logfmt**，例如
  `timestamp=2026-08-21T14:36:52.261Z level=INFO run=38ab9615 message="creating instance" directory=/Users/bryan/Documents/gsd-addon`
  與關鍵行 `message=created id=ses_fdb3f2abfffeScelrhcYfhYPSf ... version=1.18.15` 及重複出現的 `session.id=ses_fdb3f2abfffeScelrhcYfhYPSf`。
- soapwavehealing 2026-08-24 派工：`phase-3-20260824-010523.log`（9.2KB）+ `-debug.log`（188KB），debug log 內 `session.id=ses_fd0a165ecffeR3r3QbhY6Zf5fF`。
- ⚠️ **ROADMAP 8.3 提到的 `.planning/dispatch-logs/` 目錄實際不存在**；真實目錄是 `.planning/soldier-logs/`。soapwavehealing 舊（gsd-framework 時代）log 用不同命名（`research-stack-*.log`、`plan-phase1-*.log`、`book-03-fix-run.log`）——已過時，event schema 不應對其相容。

**SUMMARY.md**：由士兵（opencode executor）寫到 `.planning/phases/<phase>/<PHASE>-SUMMARY.md`（prompt 契約見 `prompts/execute.md:106`）。SUMMARY 內**不含** session ID。

**結論**：
- 派工日誌 = soldier stdout + opencode logfmt debug + SUMMARY，三源無共同 key（目前唯一共同點是檔名 timestamp stem + phase）。
- **8.3 事件日誌必須自己建立 schema，並以 debug log 的 `session.id` + `run` 為 correlation key**（唯一能貫穿三源的欄位）。

### 2.2 OpenCode session ID（Research 問題 2：RESOLVED ✅）

驗證工具：`opencode --version` → **1.18.15**；`opencode run --help`（見下）。官方文件（opencode.ai/docs/cli，2026-08-23 更新）環境變數清單**沒有** session-ID 環境變數（只有 `OPENCODE_SERVER_PASSWORD/USERNAME`、`OPENCODE_CONFIG*` 等）。可用管道：

| 管道 | 機製 | 8.3 適用性 |
|---|---|---|
| **a. 解析既有 `-debug.log`** | `grep -m1 -o 'message=created id=ses_[A-Za-z0-9]*'` 取建立行，或 `session\.id=[A-Za-z0-9_]*`（每 step 重複，取第一筆）。log 內亦有 `run=<8-hex>`（該次 CLI 執行序） | ✅ **選用**。零新旗標、對應在飛派工、無 windowing 歧義 |
| b. `opencode session list --format json --max-count N` | SQLite (`~/.local/share/opencode/opencode.db`) 查詢，可事後對帳 | ✅ 備用/驗證；對 finalize 前 session 已離線仍可用 |
| c. `opencode export <sessionID>` | 匯出完整 session JSON（含 messages） | 🟡 診斷深挖用，非 pipeline |
| d. `opencode db <query>` / `db path` | 直接 SQL | 🟡 有便於週期性聚合，但不建議在事件 pipeline 依賴 |
| e. `opencode run --format json` | raw JSON events 取代人類可讀輸出 | ❌ **不可用**：會破壞 soldier log 可讀性（既有 log 是軍師/工具讀的）|

**結論**：session ID **有且可靠**，格式 `ses_[A-Za-z0-9]{20}`；取得方式 = 在 finalize/manifest 補記時 grep `-debug.log`。當 `SERVER_URL attach` 用到時 debug log 可能出現外部 session token，規則統一為「取第一筆 `message=created id=`」。

### 2.3 派工脚本日誌生成邏輯（Research 問題 3 前半：已在 2.1）與 retry 機制

**gsd-dispatch-debug.sh retry（Research 問題 5：RESOLVED ✅）**：
- `mode_retry`（`gsd-dispatch-debug.sh:132-179`）**只做檢查**：`dispatch-with-retry.sh` 存在、`MAX_RETRIES`/`_is_non_retryable` 存在、`~/.local/bin/gsd-dispatch` 有 RETRY 路由。**沒有自動重試**。
- 真正重試在 `dispatch-with-retry.sh`：`RETRY=true` global wrapper 路由（`~/.local/bin/gsd-dispatch`）；錯誤分類（`dispatch-with-retry.sh:49-73`）：`130/143` 不重試（`53-56`）、**`124` 可重試**（`57-60`）、log 含 `permission denied|✗ MODE 必須是|✗ VARIANT 必須是|✗ 找不到 prompt 範本|✗ FAIL: TARGET_DIR not found|用法:` 不重試（`68`）、無 log 不重試（`63-66`）。
- **影響 8.3**：`124/125` 都落在「可重試 fallthrough」；每次 attempt 產生**獨立 log 檔**（新 `LOG_TS`）+ 獨立 retry 註記容進最新 log。**event log 不需要 retry 概念**——每個 attempt 視為一個 dispatch 紀錄即可。`_latest_log` 用 `find -mmin -15 | sort | tail -1`（`75-77`）找最近 log——若 8.3 改檔名 stem，需維持「timestamp 前綴可 lexicographic 排序」。

### 2.4 並發/多波派工安全性（Research 問題 3 後半：⚠️ 不安全，證據如下）

三處實證 race（同專案並發 Wave 1-4 時會互相干擾）：

1. **同秒 log 檔名撞名**：`LOG_TS` 秒級精度（`gsd-dispatch.sh:196`）。兩個派工同秒啟動 → `phase-<P>-<same>.log` → `tee`（`:441`）**互覆**；`2>>` 亦然。實證：無 lock、無 pid 後綴。
2. **`.idle-fired` marker 共享路徑**：`IDLE_MARKER="${LOG_DIR}/.idle-fired"`（`gsd-dispatch.sh:433`），**固定路徑、不帶 dispatch 辨識**。並發時 A 的 watcher 寫 marker → B 的 `run_with_timeout` 讀到同檔（`97-99`）可能誤判自己的 143→125；A 的收尾 `rm -f`（`114-116`）可能刪掉恰好寫入的 B 的 marker。
3. **同專案並發的 git 干擾**：`GIT_BEFORE` 起點快照（`:381`）+ 事後 `git log ${GIT_BEFORE}..HEAD`（`:498`）與 `git diff --name-only ${GIT_BEFORE} HEAD`（`:505`）。並發時另一派工的 commit 落在區間內 → summary/越界檢查**誤歸因、誤報越界**。
4. **同 phase 產出同檔名**（次級）：同一 phase 的 `-RESEARCH.md`/`-SUMMARY.md` 路徑固定（模式檔找檔邏輯 `gsd-dispatch.sh:544-587`）——同 phase 並發 = last-writer-wins。這是設計上限制，非 script bug；8.3 **記錄**這個限制（event log 記下 `git_before/after`+檔案清單即可），不在 code 修。

**8.3 修**：1+2 必須修（檔名 stem 加 PID、marker namespace），3 只需在 manifest 記 `git_before/after` 並在 event schema 註明「並發下 commit 歸因可能不精確」。並發安全的正確 document 約束是「不同 phase 或 wave 標號才能平行派工」。

---

## 3. Recommended Approach — planner 不必再下架構決定

### 3.0 總體架構（DISCUSS-FINAL 已定，此處收斂到可實作）

```
[每專案] gsd-dispatch.sh
    │  派工開始：寫 phase-<P>-<TS>-manifest.json（start 元資料，原子 temp+mv）
    │  opencode run ... （既有流程不變）
    │  派工結束：manifest 補 rc/duration/session.id/git_after（open_code 消失也到此）
    ▼
[每專案] .planning/soldier-logs/phase-<P>-<TS>(-debug).log  +  -manifest.json
    │
    │  用戶（interrupted/success/failed 後任一時間）呼叫
    ▼
gsd-dispatch-finalize [--project/--status/--note/--list-pending]
    │  讀 manifest → 解析 debug log 取 session.id/run → 組合 event YAML
    │  寫 local staging：<TARGET_DIR>/.planning/dispatch-logs/<id>.yaml (+ 標記 manifest finalized)
    │  git commit+push 到中央 repo（github.com/bryaninjapan/gsd-dispatch-logs）
    │  重新生成中央 INDEX.md（可重建，不依賴 cron）
    ▼
[中央] dispatch-logs/2026-08/<project>-<phase>-<ts>-<pid>.yaml
```

### 3.1 Dispatch ID 與唯一 log stem（Decision D1）

- `DISPATCH_ID="${PHASE}-$(date +%Y%m%d-%H%M%S)-${$}"`（timestamp 保排序、PID 保同秒唯一）。
- `LOG_TS` 改為 `"$(date +%Y%m%d-%H%M%S)-$$"`：既有 glob（`phase-*.log`、`phase-${PHASE}-*.log`）**全部仍匹配**；`sort | tail -1` 語意不變；跨秒/同秒唯一。
- 全倉庫引用檢查：`gsd-dispatch-debug.sh` `mode_status/logs`（`54,199,207`）、`dispatch-with-retry.sh` `_latest_log`（`62,76`）皆以 `phase-*.log` glob，相容。

### 3.2 本地 manifest 檔案（Decision D2）

- 位置：`<TARGET_DIR>/.planning/soldier-logs/phase-<PHASE>-<LOG_TS>-manifest.json`（與兩份 log 同 stem，finalize 可 glob 配對）。
- **每派工一檔**（非單一 state.json）：並發安全（不同檔案），原子寫入用 temp+mv，避免 part-file。
- 內容（start 段在 `mkdir -p LOG_DIR` 後、`opencode run` 前寫）：
  ```json
  {
    "dispatch_id": "7.1-20260824-033732-1234",
    "project": "/Users/bryan/Documents/soapwavehealing",
    "phase": "7.1", "mode": "execute", "model": "opencode-go/deepseek-v4-flash",
    "timestamp_start": "2026-08-24T03:37:32+08:00",
    "soldier_log": ".../phase-7.1-...-33372.log",
    "debug_log":   ".../phase-7.1-...-33372-debug.log",
    "git_before": "abcd1234",
    "timeout_hard": 3600, "timeout_idle": 600,
    "finalized": false
  }
  ```
- 結束段（`DISPATCH_RC` 決定後補寫；`exit` 前，`gsd-dispatch.sh:443-449` 邏輯區塊）：`timestamp_end`、`duration_seconds`、`exit_code`、`opencode_session_id`、`git_after`、`summary_md`（依 MODE 找產出檔路徑）。
- `--list-pending` = glob `*manifest.json` 且 `finalized:false`。

### 3.3 Session ID 擷取（Decision D3）

- finalize 與 manifest 補記共用同一函式：
  `grep -m1 -oE 'message=created id=ses_[A-Za-z0-9]+' "$debug_log" | sed 's/.*id=/session.id=/' | cut -d= -f2`
  （備用：`grep -m1 -oE 'session\.id=ses_[A-Za-z0-9]+'`；兩者取先成功者。）
- **不**新增 opencode 旗標、**不**動 `| tee`/`2>>` 分流（08-01/08-02 契約）。

### 3.4 Event log schema（Decision D4）— 依「快速診斷卡住點」原則

以 DISCUSS-FINAL 的事件設計為基底，收斂成穩定 YAML：

```yaml
dispatch:
  id: "7.1-20260824-033732-1234"
  opencode_session_id: "ses_fd0a165ecffeR3r3QbhY6Zf5fF"   # 實際格式（非 "claude-session-*"）
  project: "soapwavehealing"
  phase: "7.1"
  mode: "execute"                 # mode = 本次派工的 Golden Path 階段
  model: "opencode-go/deepseek-v4-flash"
  timestamp_start: 2026-08-24T03:37:32Z
  timestamp_end:   2026-08-24T04:12:05Z
  duration_seconds: 2073
  exit_code: 125
  final_status: failed            # success | failed | interrupted
  wave: "..."                    # 可選：無 wave 概念時省略，由 phase 數字表達

events:
  - {timestamp, type: dispatch_start, mode: execute}
  - {timestamp, type: golden_path_stage_start, stage: "5-execute"}
  - {timestamp, type: precondition_check, check: git_status, result: pass}
  - {timestamp, type: decision_point, decision_type: open_question, question: "...",
     playbook_applies: "1-execute-recovery"}
  - {timestamp, type: error_detected, error_type: idle_timeout, playbook_applies: "4-dispatch-failure-diagnosis"}
  - {timestamp, type: dispatch_end, final_status: failed}

artifacts:
  summary_md: ".planning/phases/07/07-01-SUMMARY.md"
  soldier_log: ".planning/soldier-logs/phase-7.1-....log"
  debug_log:   ".planning/soldier-logs/phase-7.1-....-debug.log"
```

- **event type 穩定 enum**：`dispatch_start` | `golden_path_stage_start`（stage 1-7：research/plan/check/revise/execute/code-review/verify）| `precondition_check` | `decision_point` | `checkpoint_reached` | `error_detected`（error_type: `idle_timeout|hard_timeout|opencode_exit_1|git_error|opencode_hang`）| `dispatch_end`。
- **Playbook 對應 enum**（沿用 spike 的 4 本）：`1-execute-recovery`｜`2-code-review-recovery`｜`3-verify-recovery`｜`4-dispatch-failure-diagnosis`。`decision_point`/`error_detected` 事件的 `playbook_applies` 用它。
- mode/phase 到 stage 的映射：`mode` field 即為本次派工所在的 Golden Path 階段；`stage` 用數字形式（`"5-execute"`）方便排序查詢。
- **金科玉律**：event 只記錄「實際發生」的（討論 Round 1 已否決 Approach A 的空 `if_xxx` 欄位），因此 schema 是扁平 header + events 陣列，**沒有** conditionally 空欄位。

### 3.5 中央 repo 與 push（Decision D5）

- **獨立 repo** `github.com/bryaninjapan/gsd-dispatch-logs`（private 建議，見 Open Questions；討論 Q6 已決「分開」）。
- 佈局：`YYYY-MM/` 分月 + 根 `INDEX.md`（每次 finalize 重新生成，列出當月事件、統計、Pending 已補齊）；「日誌保留一個月按月歸檔」→ 月份目錄天然達成。
- 認證：沿用 `gsd-addon` 同款 HTTPS + git credential helper（`git remote -v` 現為 `https://github.com/bryaninjapan/gsd-addon.git`）。finalize 內做 `git add/commit/push`，push 失敗（`--no-push`/重試提示）列入 P0 錯誤處理。
- 並發：多專案各自 call finalize → 中央 repo 由 git 天然序列化；`INDEX.md` 重建可能 race → 用 `git pull --rebase` 先同步再重建再 push。
- 聚合/Playbook 有效性追蹤：`INDEX.md` 統計（各 final_status 佔比、各 playbook_applies 的 error 分佈）即第一版產出；不另做 cron。

### 3.6 `gsd-dispatch-finalize` CLI（Decision D6）

```
gsd-dispatch-finalize [dispatch-id]        # 無參 = 最近一個 finalized:false
  --project <dir>        # 預設 git 根 / TARGET_DIR 慣例（gsd-dispatch.sh:188-189 同款）
  --status <auto|success|failed|interrupted>   # auto：rc==0 且有 SUMMARY→success；rc 125/124→failed；無終端段→interrupted
  --note "text"
  --list-pending         # 列出未 finalize（含 manifest 路徑、start time）
  --dry-run              # 產 event YAML 到 stdout，不寫 staging、不 push
  --no-push              # 寫 local staging，留在 INDEX 外，等待手動 push
```
- 產出：local staging `<TARGET_DIR>/.planning/dispatch-logs/<dispatch_id>.yaml`；manifest `finalized:true`；中央 `<YYYY-MM>/<project>-<phase>-<ts>-<pid>.yaml`。
- global command：`install.sh` 新增 wrapper（對照 `gsd-dispatch-debug.sh` 的 install 段落 `install.sh:178-184`），scripts/ 內容自動 copy（`install.sh:46`）。

### 3.7 測試與整合（Decision D7）

- `tests/test-gsd-dispatch-finalize.sh`（新）：dry-run 產 YAML、`--list-pending`、`--status auto` 三態判定、`--no-push` 留 staging、（stub）push 失敗 → 重試提示、manifest 缺終端段 → interrupted。
- 擴充 `tests/test-gsd-dispatch.sh`：manifest 存在性（dry run 不寫、真實派工寫）、session.id grep 解析、同秒唯一 stem（兩次並發 stub 派工檔名不同）、`.idle-fired-<id>` namespace。
- `gsd-dispatch-debug.sh mode_install` 檔案清單（`80-86`）加 `dispatch-with-retry.sh` 行外的 `gsd-dispatch-finalize.sh`；新 `mode_pending` 顯示未 finalize。
- docs：`DEVELOPMENT-WORKFLOW.md`「派工審計」章 + `INSTALL` 說明中央 repo 設定（URL/憑證）。
- **Drift 驗證**：`bash install.sh` + `diff -q` scripts/（沿用 08-02-SUMMARY 的驗證命令）納入 success criteria。

---

## 4. Common Pitfalls（本專案獨有的坑）

1. **pipe-hold 紀律不可回退**：任何新增後台 watcher（manifest 沒有這需求，但若有人想加 background finalize）必須 fds 全導 `/dev/null`、PID kill+reap；回歸 `| tee` EOF hold（08-01 修過）是頭號 review trap。manifest 補記是**前台**作業，不需要 watcher。
2. **`.idle-fired` 是共享路徑**：namespacing 到 `.idle-fired-${DISPATCH_ID}` 前，別拿它當並發安全的證據。`run_with_timeout` 內 `rm -f` 消費（`:97-99`）與收尾 `rm -f`（`:114-116`）必須只在自家 marker 上執行。
3. **`LOG_TS` 秒級撞名 → tee 覆寫**：該 race 目前就不安全（Wave 1-4 並發即觸發）；8.3 順手修成 timestamp+`$$`。改後務必回跑 `dispatch-with-retry` 的 `sort | tail -1`（`75-77`），確認 lexicographic 語意不變。
4. **macOS bash 3.2**：無 associative array/`-A`；manifest 解析建議用 python3（本 repo 已有 `build_prompt` 用 python3 的先例，`gsd-dispatch.sh:303-316`；Python 3 是 opencode 環境既有依賴）或 jq（**不可假設 jq 存在**——`SERVER_URL` 視覺化時才用）。YAML 產生用 heredoc/string 組合即可，不引新依賴。
5. **`--format json` 不可用於 soldier log**：要拿 session metadata 用「解析 `-debug.log`」+「`opencode session list --format json` 事後對帳」，不要動 `run` 的 stdout 格式。
6. **debug log 大且 logfmt 沒嚴格 schema**：`message=created id=ses_*` 是取 session id 的穩定錨點；別 grep 通配 `session`（`session.id=` 每 step 重複）。attach 模式下可能混入外部 token，只信第一筆 `message=created`。
7. **`-debug.log` 很大（100-250KB），SOLDIER log 可能 0 byte**：2026-08-24 03:36-03:38 的多份 `phase-8-*.log`=0 bytes、`-debug.log` 有內容即實證。event 的「成長/完成」判定必須看兩檔（08-02 已如此實作），finalize 的語意解析也應以 debug log 為主、soldier log 為輔。
8. **install.sh 強制 prompts/、強制 byte-diff**：新 script 必須進 `scripts/`（自動 copy）＋ install 產生 global command；source/install drift 驗證是 Phase 7/8 一直重演的坑（08-02-SUMMARY 有驗證命令）。
9. **retry wrapper 的 15 分鐘 recency window**（`dispatch-with-retry.sh:62,76` `-mmin -15`）：finalize 對「中斷很久才補 finalize」的 dispatch 不可用 mtime 找檔，要靠 manifest（mtime 只在 retry 判斷用）。
10. **同 phase 平行派工產出同檔名**（`-RESEARCH.md`/`-SUMMARY.md`）：8.3 不修，但要在文件明訂「平行派工僅限不同 phase / wave 標號」；event log 的 `git_before/after` + artifact 路徑會誠實記錄。

---

## 5. Architectural Responsibility Map

| 責任 | Layer / 元件 | 備註 |
|---|---|---|
| dispatch_id / 唯一 log stem / manifest start+end 寫入 | `scripts/gsd-dispatch.sh` | 前台作業，`mkdir -p` 後寫 start、`exit` 前寫 end |
| `.idle-fired` namespace、idle/hard 判定 | `scripts/gsd-dispatch.sh`（`run_with_timeout`） | 只改 marker 路徑，143→124/125 契約不變 |
| session.id 擷取（解析 debug log） | `scripts/gsd-dispatch.sh`（end 段）共用函式 | 不要動 `2>>`/`| tee` 分流 |
| 事件組合 + local staging + 中央 push | `scripts/gsd-dispatch-finalize.sh`（新） | YAML 產出、`--status auto`、pull-rebase+push、錯誤重試提示 |
| unfinalized 清單 / 健康檢查 | `scripts/gsd-dispatch-debug.sh` 新 `mode_pending` | 現有 `mode_retry` 語意不變 |
| 中央倉庫儲存 + 索引 | 獨立 `gsd-dispatch-logs.git` | `YYYY-MM/` + 可重建 `INDEX.md` |
| 中央 repo URL / 認證設定 | `install.sh` / `gsd-config.sh`（`gsd-config.sh load` 慣例） | 新 env 如 `DISPATCH_LOGS_REPO` |
| 測試 | `tests/test-gsd-dispatch-finalize.sh`（新）+ `tests/test-gsd-dispatch.sh`（擴充） | stub 派工 / dry-run 取向，與現套件同慣例（PASS/FAIL 計數、`run_dry` helper） |
| 文件 | `DEVELOPMENT-WORKFLOW.md`、`README`/`GLOBAL-SETUP.md` 中央 repo 設定 | Traditional Chinese 木式 |
| retry | `dispatch-with-retry.sh`（**不動**）| 每次 attempt = 獨立 dispatch 紀錄，event log 不需 retry 語義 |

---

## 6. Open Questions

- **Q1（中央 repo 名稱/可見性與認證）**：討論已定「獨立 repo」，但 URL 與 public/private 未定。**OPEN — 需用戶建立/確認**，例如 `github.com/bryaninjapan/gsd-dispatch-logs`（建議 **private**，因含專案內部 prompt/計劃內容，雖無金鑰密碼）；認證沿用現有 GitHub HTTPS credential helper（`git remote -v` 為 HTTPS）。`--no-push`/手動 push 是降級路徑，不阻塞第一個版本。
- **Q2（`--status auto` 的判定）**：**RESOLVED**（research 決策）——`rc==0` 且存在 `*-SUMMARY.md` → success；`rc==124/125` 或其他非零 → failed；manifest 缺終端段（過程被 kill/崩潰）→ interrupted。用戶可 `--status` 手動覆寫。
- **Q3（是否自動 finalize「成功」的派工）**：**RESOLVED**——v1 一律手動（保持 Approach B 一致、也避免 push 依賴）；自動化列為未來選項。
- **Q4（retry attempt 是否合併為單筆 dispatch）**：**RESOLVED**——每次 attempt 獨立 dispatch 紀錄（log/manifest 天然分離），retry 語義不進 event schema。
- **Q5（並發約束）**：**RESOLVED**——8.3 在 code 修 log/marker 兩處 race；git 區間歸因不精確部分以 manifest 記 `git_before/after` 誠實記錄並在文件明訂「平行派工限不同 phase/wave」。
- **Q6（保留策略）**：**RESOLVED**——一個月，按月目錄歸檔（討論 Round 2 Q2）。
- **Q7（多專案同時派工）**：**RESOLVED**——是（soapwavehealing + gsd-addon），每專案一份 manifest，一起推向同一個中央 repo（git 序列化 + pull-rebase）。

---

## 7. Evidence Appendix（供 planner 快速引用，不必重爬）

- Log 實例（gsd-addon）：`.planning/soldier-logs/phase-8-20260821-233651.log`（prose stdout）、`-debug.log`（logfmt、含 `run=38ab9615`、`id=ses_fdb3f2abfffeScelrhcYfhYPSf`、`version=1.18.15`）。
- Log 實例（soapwavehealing）：`.planning/soldier-logs/phase-3-20260824-010523.log` + `-debug.log`（`session.id=ses_fd0a165ecffeR3r3QbhY6Zf5fF`）。
- 0-byte soldier log 現象：`.planning/soldier-logs/phase-8-20260824-033711.log`（0 bytes）+ 同時刻 `-debug.log`（4KB）。
- 程式錨點：`gsd-dispatch.sh:196`（LOG_TS）、`:433`（IDLE_MARKER）、`:381/:495/:498/:505`（git 範圍）、`:425-441`（opencode 呼叫+分流）、`:443-449`（rc 判讀）、`:544-587`（依 MODE 找產出）；`dispatch-with-retry.sh:49-73`（錯誤分類）；`gsd-dispatch-debug.sh:132-179`（retry 僅檢查）、`:40-68/:185-228`（log glob）。
- 工具驗證：`opencode --version`=1.18.15；`opencode run --help`（`--format json`、`-s/--session`、global flags）；opencode docs env vars（無 session env）；`~/.local/share/opencode/opencode.db`（SQLite）＋`opencode session list/export/db`。
- 設計脈絡：`08-03-DISCUSS-FINAL.md`（方案 B 決策 + event schema 初稿）；`.planning/spikes/dispatch-log-architecture.md`（方案 A/B/C）；`.planning/spikes/standard-dispatch-workflow.md`（Golden Path 7 階段）；`.planning/spikes/dispatch-playbook-guide.md`（4 Playbook）；`08-PATTERNS.md`（既有慣例：`run_dry`、stub-opencode harness、PASS/FAIL 尾、pipe-hold 紀律）。

## 8. 下一步

→ **MODE=plan**：產 `08-03-PLAN.md`（wave/tracer-first；新 script + 改 script + tests + docs + install 同步）。執行順序建議：T1 唯一 log stem + `.idle-fired` namespace（tracer）→ T2 manifest 寫入 + session.id 解析 → T3 `gsd-dispatch-finalize` + local staging + `--list-pending` → T4 中央 repo push/INDEX → T5 debug 工具 `mode_pending` + install + docs + 全套測試 → T6 soak 驗證（2 專案實際派工 + finalize + 中央 repo 對帳；`bash install.sh` + `diff -q` 驗排 drift）。