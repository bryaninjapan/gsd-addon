---
status: issues_found
blockers: 1
warnings: 11
info: 5
iteration: 3
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core), `17-02-PLAN.md` (Wave 1b, workflow engine + ≥5 templates), `17-03-PLAN.md` (Wave 1c, cluster + alert)
**Status**: **ISSUES FOUND — 1 blocker(s), 11 warning(s), 5 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-676), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10), PROJECT.md, and live source (`scripts/gsd-dispatch.sh` 905 lines, `scripts/gsd-dispatch-finalize.sh` 269 lines, `install.sh` 286 lines, `tests/test-gsd-dispatch-finalize.sh`, `SCHEDULE-WAKEUP-GUIDE.md:264-295`, `dispatch/DISPATCH-COMPLETE-GUIDE.md:372-393`, `dispatch/README.md:155`). All load-bearing line refs checked against real files.

---

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH done; 17-02 Task 3 retires fictional CLI, documents real primitives | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (dispatch) + 17-02 Task 1 (workflow subcommand) | ✅ covered |
| 13.1 條件/平行/重試 | 17-02 Task 1: `when` + `retry` + `parallel` (allSettled) | ✅ covered |
| 13.2 phase 工作流範本 | 17-02 Task 2 `phase-chain.json` | ✅ covered |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` | ✅ covered (W6 semantics gap) |
| 13.2 成本優化工作流（凌晨） | 17-02 Task 2 `cost-optimized-night.json` (+ cron noted as external native step) | ✅ covered (I5) |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation (per D1 scaffold) | ⚠️ covered in form, ❌ local E2E depends on unimplemented `machine` routing (B1) |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` + 17-01 manifest runtime field | ✅ covered (I3 session source) |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook | ✅ covered (W11 vacuous dry-run test) |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3, 17-02 Tasks 1-3, 17-03 Tasks 2-3 | ⚠️ planned; W1-W5 spec defects make Wave 1a output broken until 17-03 |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2 (phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5) | ✅ covered |
| 集群派工驗證成功 | 17-03 Task 1 local cluster E2E | ❌ **BLOCKER** — E2E uses `"machine": "localhost"` step property the 17-02 engine never implements |
| v3.0 版本發佈 | none | ⚠️ milestone/release workflow (I1) |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks have covering tasks; ≥5 templates satisfied |
| 2. Task Completeness | ⚠️ FAIL w/ gaps | hermes.cjs child-cleanup unspecified (W3); session grep reads un-written file (W4); engine error_policy default unset (W6); finalize change spec'd as bash/jq against python heredoc (W9) |
| 3. Dependency Correctness | ⚠️ partial | it-2 B1 (run_with_timeout on hermes) fixed in form ✓; but run_soldier replacement snippet is syntactically invalid + drops DISPATCH_RC=0 / DISPATCH_IDLE_TIMEOUT (W1); grandchild pipe-hold on SIGTERM (W3) |
| 4. Key Links / Wiring | ❌ FAIL | cluster E2E references `machine` routing no task builds (B1); manifest runtime fields literal/bash-in-python vs 17-03 env mechanism (W5); `{{ padded }}` inside parameter default not preprocessed (W7) |
| 5. Scope Sanity | ✅ PASS | 3/3/4 tasks; 17-03 acknowledges 4-task overflow |
| 6. Success-Criteria Traceability | ❌ FAIL | 集群派工驗證成功 not deliverable as specced (B1) |
| 7. Locked Decision Compliance | ⚠️ partial | D1/D2/D3 honored; 0/124/125 contract at risk from pipe-hold (W3); DISPATCH_IDLE_TIMEOUT override dropped in snippet (W1) |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria; D1-scoped cluster scaffold is a locked waiver, not a hedge |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `jq`, regression suites present; but `grep "exit code 0"` never printed + missing MODE (W2), vacuous DRY_RUN-alert + `grep fictional` rows (W11), RESEARCH D7 stub test absent (W8) |
| 10. Fact-check load-bearing claims | ⚠️ partial | `install.sh:48`, `gsd-dispatch.sh:64-120/213-220/490-512/525-567/554/605-625/682-706/904`, `SCHEDULE-WAKEUP-GUIDE.md:264-295`, `DISPATCH-COMPLETE-GUIDE.md:372-393` — all verified correct; but "Event YAML 已支持 runtime field" is false (W9); `exit code 0` string never emitted (W2) |

## 4. Issues

### Blockers

**B1 — 17-03 本地 Cluster E2E 依賴一個沒有任何 task 實作的 engine 能力 (`machine` routing)，「集群派工驗證成功」仍無法被交付**
it-2 B2 修正在形式上補上了 localhost E2E（`/tmp/test-cluster-dispatch.json` 含 `"machine": "localhost"`），但 17-02 Task 1（唯一的工作流引擎 spec）定義的 step actions 只有 `dispatch`/`check_file`/`send_telegram`，step 屬性只有 id/action/phase/variant/model/depends_on/when/retry — **沒有任何 task 實作 `machine` 欄位或機器路由**（RESEARCH D6 的 `"machine": "<name>" → ssh <host> …` 只在 research 文件裡，未進任何 plan 的 task 步驟）。E2E 若照 spec 執行：(a) engine 忽略未知欄位 → dispatch 照常在本機跑 → E2E「成功」但沒有證明任何集群能力（vacuous）；(b) engine 校驗未知屬性 → E2E 直接失敗。兩者都使 ROADMAP 成功標準「集群派工驗證成功」（ROADMAP.md:675，CONTEXT D1 已鎖定為 local E2E + scaffold）無法被可驗證地達成。
- dimension: Success-Criteria Traceability / Key Links / Wiring
- affected_field: 17-03-PLAN.md Task 1 step 2 / 17-02-PLAN.md Task 1 (engine step schema)
- suggested_fix: (a) 在 17-02 Task 1（或 17-03 Task 1）補上 engine 的 machine 路由：step 支援 `"machine": "<name>"`，經 machines.json（`~/.config/gsd-addon/machines.json`）解析；`type: local` → 本機派工，`type: ssh` → `ssh -i <key> <user>@<host> "cd <TARGET_DIR> && RUNTIME=hermes MODE=execute gsd-dispatch.sh <phase>"`（scaffold，真實 VM 由 checkpoint gate）；讓 localhost E2E 實際透過 registry 路由。AND/OR (b) 依 D1 在 ROADMAP.md:675 記錄 waiver（成功標準 → scaffold + registry 解析的 localhost E2E；真實 VM 派工 Phase 18）。

### Warnings

**W1 — 17-01 Task 2 step 2 的 `run_soldier` 替換片段本身有缺陷：`IDLE_LOG_FILES=(…)` 陣列不能用於 env 前綴（bash syntax error）、`IDLE_SECS=600` 寫死覆蓋 `DISPATCH_IDLE_TIMEOUT`（含文件化的 `0=停用`）、`IDLE_MARKER="$LOG_TS"` 偏離現行 `${LOG_DIR}/.idle-fired`（liveness 檢查 2 在 gsd-dispatch.sh:726 依賴後者）、並刪掉了 `DISPATCH_RC=0` 初始化（:682）→ 成功派工時 `set -u` 下 :700 的 `[[ $DISPATCH_RC -ne 0 ]]` 會 unbound-variable 崩潰。B1（run_with_timeout 包 hermes）方向正確，但給出的替換文字若照抄會讓兩個 runtime 的成功路徑都壞掉。
- dimension: Dependency Correctness / Task Completeness
- affected_field: 17-01-PLAN.md Task 2 step 2 (`:110-136`)
- suggested_fix: 保留 `DISPATCH_RC=0`；`IDLE_LOG_FILES="$LOG_FILE $DEBUG_LOG_FILE"`（空格分隔字串，與 :689 及 `_idle_watch` 的 `for f in $log_spec` 一致）；`IDLE_SECS="$DISPATCH_IDLE_TIMEOUT"`；`IDLE_MARKER="${LOG_DIR}/.idle-fired"`。

**W2 — 17-01 Task 2 的「opencode 回歸」驗證指令缺少 MODE 且斷言一個永遠不存在的字串**
`./scripts/gsd-dispatch.sh 17 2>&1 | tail -5 | grep -q "exit code 0"` — (a) 無 `MODE=execute` 時 :283-300 直接 exit 1；(b) 實檔搜遍 gsd-dispatch.sh 沒有任何 `exit code 0` 字串（只有 :704 `exit 124`、:702 `exit 125`、:705 `exited with code`）。同一問題出現在 Verification Track「Opencode 回歸」與「Hermes 派工」行（後者也漏 MODE）。若照抄，測試在成功派工時也失敗。
- dimension: Verification Plan Quality
- affected_field: 17-01-PLAN.md Task 2 驗證 (`:172-177`) / Verification Track (`:223-224`)
- suggested_fix: 改成 `MODE=execute ./scripts/gsd-dispatch.sh 17`（或 `DISPATCH_DRY_RUN=1 MODE=execute` 做快速回歸），斷言 `grep -q "✓"` 或檢查 `DISPATCH_RC`/manifest `exit_code: 0`（`grep '"exit_code": 0' .planning/soldier-logs/phase-17-*-manifest.json`）。

**W3 — hermes.cjs 沒有子行程清理 spec：`run_with_timeout` 的 SIGTERM 只殺 node，孤兒 `hermes chat` 會一直 hold 住 stdout pipe，使 `| tee` 永不 EOF**
gsd-dispatch.sh:64-120 的 `kill -TERM "$cmd_pid"` 只針對 node；node 被殺時 hermes.cjs spawn 的 `hermes chat` 子行程成為孤兒但繼承 stdout 管道 → 外層 `( … ) 2>&1 | tee "$LOG_FILE"` 永不返回、`DISPATCH_RC` 永不設定 — 這正是程式碼註解反覆警告的 pipe-hold（:68-72, :129）。CONTEXT 鎖定的 0/124/125 契約對 RUNTIME=hermes 就不成立。`--run-budget 3600`（= 外層硬超時）是唯一緩解，但 plan 沒有把它表述為「機制」，也沒提超時時要清理子行程。
- dimension: Dependency Correctness / Locked Decision Compliance
- affected_field: 17-01-PLAN.md Task 1 step 3/6 (hermes.cjs)
- suggested_fix: hermes.cjs 以 `child_process.spawn(..., { stdio: 'inherit' })` 啟動 hermes 並註冊 SIGTERM/SIGINT handler 轉發 TERM 給子行程（或 `kill(-pid)` 連 process group 一起殺）；spec 中明確：外層超時 → node 收到 TERM → node 先終止 hermes 子行程 → 管道關閉 → run_with_timeout 映射 124/125。

**W4 — 17-01 Task 1 step 5 的 session-id grep 讀 `grep "^session_id:" /tmp/hermes-out.log`（永不存在的檔），但 step 3 的輸出是 `tee "$temp_log"`（`mktemp /tmp/hermes-XXXXXX.log`）**
it-2 I3 的修復只做了一半：temp_log 建立了，grep 路徑沒跟著改。照 spec 執行 → `SESSION_ID` 空 → `HERMES_SESSION_ID=` 印空 → 17-01 Task 2 的 `RUNTIME_SESSION_ID="${HERMES_SESSION_ID:-ses_unknown-…}"` 落入 fallback → 成功標準「Session-id 真實捕獲（…非 ses_unknown）」在 Wave 1a 失敗。
- dimension: Key Links / Wiring
- affected_field: 17-01-PLAN.md Task 1 step 5 (`:68-73`)
- suggested_fix: grep 改讀 `"$temp_log"`（或直接從 Node 內捕捉 hermes stdout 解析 `session_id:`，再 `process.stdout.write("HERMES_SESSION_ID=" + id)`，避免 bash/Node 兩層 grep）。

**W5 — manifest runtime 欄位的 spec 前後矛盾：17-01 寫 bash-style `$RUNTIME`/`$RUNTIME_SESSION_ID` 與字面 `{{ RUNTIME }}` 在 python heredoc 裡（:497-512, :554 的 python dict 不會做 bash 代換），17-03 Task 3 step 1 才說「不使用 literal，用 env 變量」**
Wave 1a（17-01）按自己 spec 產出的 manifest 會寫入字面字串（start block 的 `"runtime": "{{ RUNTIME }}"`、end block 的 `"runtime_session_id": "$RUNTIME_SESSION_ID"`），直到 17-03 才被修正；且 17-01 自己的 E2E 驗證「manifest 有 runtime_session_id（非 ses_unknown）」會因為抓到字面 `$RUNTIME_SESSION_ID` 而假性通過。
- dimension: Key Links / Wiring
- affected_field: 17-01-PLAN.md Task 2 step 4 (`:151-162`)
- suggested_fix: 17-01 直接把 env 機制寫進 spec：`write_manifest_start`（:490-493）與 `write_manifest_end`（:535）的 python3 env-prefix 都加 `RUNTIME=… RUNTIME_SESSION_ID=…`，dict 用 `os.environ.get("RUNTIME", "opencode")`；17-03 Task 3 退化成 .get() 預設，避免跨 plan 矛盾。

**W6 — workflow engine 的 `error_policy` 預設值未定義，但 failure-recovery / cost-optimized-night 範本的語義完全依賴「失敗後繼續」**
17-02 Task 1 step 3 只有一句「if failed and error_policy=halt: break entire workflow」，沒定義預設。若預設 = halt（句子暗示的預設），則 failure-recovery.json 的 `check-result`（SUMMARY 不存在 → check_file 非零）會直接中止，`retry-max` 永遠不會跑；cost-optimized-night.json 的 `notify-failed`（when: exit_code_last_step=124）在 night-dispatch 非零時也到不了。兩個範本在預設 halt 下都不成立。
- dimension: Task Completeness
- affected_field: 17-02-PLAN.md Task 1 step 3 (`:81-102`) / Task 2 範本 2、3
- suggested_fix: 定義預設（建議 `error_policy: continue` 或「非 dispatch action 失敗不 halt」），或每個範本 step 顯式給 error_policy；並說明 retry 後仍失敗的處理。

**W7 — verify-gate.json 把 `{{ padded }}` 藏在 parameter 預設值裡，而 Task 1 的插值預處理清單（step phase/variant/model/when/depends_on/parallel）不含 parameter 值**
`"success_file": ".planning/phases/{{ padded }}/{{ padded }}-VERIFICATION.md"` 是 parameters 值；step 用 `"file": "{{ success_file }}"` 代換後，結果字串仍含 `{{ padded }}`，除非 engine 對 parameter 值做遞迴/多 pass 插值（未定義）。W2（it-2）的修復在 `when`/step 欄位層面有效，但 verify-gate 這一例仍會解析出字面 `{{ padded }}` 路徑。
- dimension: Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 2 範本 4 (`:281-312`) / Task 1 step 1
- suggested_fix: 插值規格明確「parameter 預設值也參與預處理」，或 verify-gate 改用 step 內聯路徑（如 failure-recovery 的寫法）避免雙層代換。

**W8 — RESEARCH D7 鎖定的 `tests/test-hermes-dispatch.sh`（stub hermes 二進位，斷言 RUNTIME=hermes 分支產出 `runtime: hermes` manifest + session 欄位 + RUNTIME 驗證 + opencode 預設回歸）在三個 plan 裡都不存在**
17-01 無新測試；17-02 的 test-hermes-workflow.sh 只測 DAG/插值/when/parallel/state；17-03 只擴充 finalize fixture。RUNTIME=hermes 分支的 regression 保護只剩 live E2E（`RUNTIME=hermes MODE=execute`，真實 hermes、可能跑 1 小時、不 hermetic）。RESEARCH「planner must not re-derive」的 D7 建議沒被落地。
- dimension: Verification Plan Quality / Research consistency
- affected_field: 17-01-PLAN.md（缺 task）/ 17-02-PLAN.md Task 3
- suggested_fix: 在 17-01（或 17-03）加一個 task 建 `tests/test-hermes-dispatch.sh`：PATH 前置 stub `hermes`（echo `session_id: 20260903_test` + PONG，exit 0），斷言 hermes 分支 manifest 含 `runtime: hermes` + 非 ses_unknown session、`RUNTIME=invalid` 被拒、opencode 預設分支不變。

**W9 — 17-03 Task 3 的 finalize 改法與實檔不符：`:129-142` 是 python heredoc 內部（finalize.py），plan 卻給 bash+jq 片段，且「Event YAML 已支持 runtime field」是假的**
實檔 finalize.py:129-142 在 python 內做 session 提取；要改成 `.runtime_session_id // .opencode_session_id` 必須改 python（`manifest.get("runtime_session_id", "") or manifest.get("opencode_session_id", "")`），不能「改 :129-142 為 bash/jq」。且 finalize.py:220-241 的 dispatch_obj 沒有 runtime 欄位、也不 pass-through 未知 manifest 欄位 — 「已支持 runtime field」不成立，Hermes run 的 event YAML 不會有 runtime 標記。
- dimension: Fact-check / Task Completeness
- affected_field: 17-03-PLAN.md Task 3 step 2 (`:217-235`)
- suggested_fix: 改寫為「在 finalize.py 的 python 區塊加 `runtime = manifest.get("runtime", "opencode")`，session 提取優先 runtime_session_id、輸出 dispatch_obj 加 `"runtime": runtime`」；不要引入 jq（finalize 刻意 python-only，避免 YAML/JSON 引號問題）。

**W10 — 17-03 Task 1 machines.json 位置仍含糊，驗證指令用相對路徑**
step 1 設定 `MACHINES_JSON=~/.config/gsd-addon/machines.json` 但仍保留「或項目本地 `<TARGET_DIR>/machines.json`」的括號選項，而驗證指令（`bash scripts/dispatch/machines.sh validate machines.json`）用 CWD 相對路徑 `machines.json` — 兩者不會指向同一個檔；照抄會「檔案不存在」錯誤或驗到錯的檔。it-2 I4 未完全收斂。
- dimension: Verification Plan Quality / Locked Decision Compliance
- affected_field: 17-03-PLAN.md Task 1 (`:30-34`, `:120-126`)
- suggested_fix: 固定唯一位置 `~/.config/gsd-addon/machines.json`（含 `mkdir -p`），驗證指令改 `bash scripts/dispatch/machines.sh validate "$HOME/.config/gsd-addon/machines.json"`，刪掉 project-local 括號選項或明確「專案覆寫檔優先、缺省用全局」。

**W11 — 17-03 Verification Track 仍有兩行空轉驗證：Alert hook dry-run 與 `grep fictional`**
(a) `DISPATCH_DRY_RUN=1 RUNTIME=hermes ./scripts/gsd-dispatch.sh 17 | grep "alert hook"`：DRY_RUN 在 gsd-dispatch.sh:605-625 就 exit 0，alert hook（放在 manifest end write 之後）根本不會執行，而 Task 2 沒有在任何 DRY_RUN 輸出加 alert print → grep 恆空 → 測試恆失敗（it-2 W3 未修）。(b) `grep fictional dispatch/*.md | exit 1`：fictional CLI 在文件裡是中文（「預期設計」），`fictional` 這個字永遠不出現 → 恆 exit 1 → vacuous（it-2 W4 在 17-03 未修，17-02 已修）。
- dimension: Verification Plan Quality
- affected_field: 17-03-PLAN.md Task 2 step 3 (`:173-175`) / Verification Track (`:293`, `:297`)
- suggested_fix: (a) 改為單元斷言 `grep -c "hermes send --to telegram" scripts/gsd-dispatch.sh` ≥ 2，或讓 DRY_RUN 區塊印 `DRY_RUN: ALERT_HOOK=hermes send --to telegram`。(b) 用 17-02 已修正的真實 grep（`hermes task execute`/`hermes workflow create`/`hermes schedule` 不存在；`hermes chat|hermes cron|hermes send` 存在）。

### Info

**I1 —「v3.0 版本發佈」成功標準無 covering task。** 疑似由 milestone/release workflow（gsd-complete-milestone / ship）處理；請確認不會被悄悄漏掉。（carried I1）

**I2 — 17-02 engine CLI 的 dry-run 旗標不一致：** Task 1 驗證用 `WORKFLOW_DRY_RUN=1 node … workflow …`，Task 2 驗證用 `node … workflow "$template" --in . --dry-run`。統一為一種。

**I3 — `workflow-state.json` 的 per-step `session_id` 來源未定義。** run_dispatch 是 shell 出去跑 gsd-dispatch.sh，session id 在 manifest end block（`runtime_session_id`）；engine 需要讀 manifest 才能填。spec 一行帶過即可。

**I4 — `install.sh` 只裝 `scripts/`、`dispatch/`、`prompts/`、`gsd-test/`，不會複製頂層 `workflows/`。** 全局安裝（GSD_ADDON_HOME）後 `hermes.cjs workflow <file>` 的範本不存在；因 CLI 收顯式路徑，影響有限，但 17-01 Task 3 的 install 變更（chmod + wrapper）沒提 workflows/ 的安裝。

**I5 — `jq` 依賴未驗證：** 17-02 Task 2 驗證用 `jq -e . workflows/*.json`、17-03 Task 1 用 `jq -r '.machines | keys[]'`；macOS 預設無 jq（零依賴原則指 dispatch runtime，非 dev-time，但仍建議用 `python3 -m json.tool` 或註明前提）。

## 5. Recommendation

**Do not execute yet — 1 blocker remains, and it-2 blockers converged well.** Iteration-2 blockers are resolved: B1 (run_with_timeout on the hermes branch) is now present in form, B2 (cluster E2E) gained a localhost test — but that same fix is the new blocker: the localhost cluster E2E depends on `machine` routing that no task in any plan implements, so「集群派工驗證成功」remains undeliverable as specified. Fix is small and concrete: add machine resolution/routing to the workflow engine (or `machines.sh resolve` + dispatch) so the localhost E2E exercises the registry, and/or record the D1 waiver in ROADMAP.md:675. The 11 warnings are all spec-text defects (W1-W5, W9-W11 are one-line text fixes; W6-W8 are small spec additions); none requires new architecture. Highest-priority warnings before execution: **W3** (hermes child-process cleanup — the timeout contract depends on it), **W4** (session-id grep path — breaks the Wave 1a session-capture criterion), **W1** (run_soldier snippet would break both runtimes if copied). Since this is iteration 3/3, the remaining blocker requires a human decision (add routing vs. record the D1 waiver) before execution.

## Issues

- dimension: Success-Criteria Traceability / Key Links / Wiring
  severity: BLOCKER
  finding: 17-03 Task 1 本地 Cluster E2E 的 `/tmp/test-cluster-dispatch.json` 用 `"machine": "localhost"`，但 17-02 Task 1（唯一 engine spec）的 step schema 沒有 `machine` 欄位、沒有任何 task 實作機器路由（RESEARCH D6 未落地）；E2E 會 vacuous 通過（忽略欄位）或失敗（校驗未知欄位），「集群派工驗證成功」仍無法被交付。
  affected_field: 17-03-PLAN.md Task 1 step 2 / 17-02-PLAN.md Task 1
  suggested_fix: engine 加入 `machine` 路由（經 machines.json 解析，local→本機、ssh→`ssh -i <key> … gsd-dispatch.sh <phase>` scaffold）讓 localhost E2E 實際走 registry；AND/OR 依 D1 在 ROADMAP.md:675 記錄 waiver。
- dimension: Dependency Correctness / Task Completeness
  severity: WARNING
  finding: 17-01 Task 2 step 2 的 run_soldier 替換片段：`IDLE_LOG_FILES=(…)` env 前綴是 bash syntax error、`IDLE_SECS=600` 寫死覆蓋 DISPATCH_IDLE_TIMEOUT（含 0=停用）、`IDLE_MARKER="$LOG_TS"` 偏離 `${LOG_DIR}/.idle-fired`（:726 liveness 依賴）、並刪掉 `DISPATCH_RC=0`（:682）→ 成功路徑 `set -u` 下 :700 unbound 崩潰。
  affected_field: 17-01-PLAN.md Task 2 step 2
  suggested_fix: 保留 DISPATCH_RC=0；IDLE_LOG_FILES 用空格分隔字串；IDLE_SECS="$DISPATCH_IDLE_TIMEOUT"；IDLE_MARKER="${LOG_DIR}/.idle-fired"。
- dimension: Verification Plan Quality
  severity: WARNING
  finding: 「opencode 回歸」驗證 `./scripts/gsd-dispatch.sh 17 | grep "exit code 0"` 缺 MODE（:283-300 exit 1）且斷言的字串不存在於實檔；Verification Track 的 Hermes 派工行也漏 MODE。
  affected_field: 17-01-PLAN.md Task 2 驗證 / Verification Track
  suggested_fix: `DISPATCH_DRY_RUN=1 MODE=execute ./scripts/gsd-dispatch.sh 17`，改斷言 manifest `"exit_code": 0`。
- dimension: Dependency Correctness / Locked Decision Compliance
  severity: WARNING
  finding: hermes.cjs 無子行程清理 spec；run_with_timeout 的 SIGTERM 只殺 node，孤兒 hermes chat hold 住 stdout pipe → `| tee` 永不 EOF → 0/124/125 契約對 hermes 不成立。
  affected_field: 17-01-PLAN.md Task 1 step 3/6
  suggested_fix: spawn 後註冊 SIGTERM handler 轉發 TERM 給子行程（或殺 process group），管道關閉後 run_with_timeout 才映射 124/125；把 --run-budget 表述為機制而非僅 flag。
- dimension: Key Links / Wiring
  severity: WARNING
  finding: Task 1 step 5 的 session-id grep 讀永不存在的 /tmp/hermes-out.log，step 3 輸出其實 tee 到 mktemp 的 temp_log；照抄 → SESSION_ID 空 → RUNTIME_SESSION_ID 落 ses_unknown → Wave 1a「session-id 真實捕獲」失敗。
  affected_field: 17-01-PLAN.md Task 1 step 5
  suggested_fix: grep 改讀 "$temp_log"，或 Node 內解析 stdout 的 session_id 再 print HERMES_SESSION_ID=。
- dimension: Key Links / Wiring
  severity: WARNING
  finding: 17-01 Task 2 step 4 在 python heredoc 裡寫 bash-style `$RUNTIME`/`$RUNTIME_SESSION_ID` 與字面 `{{ RUNTIME }}`（:497-512/:554 不會代換），與 17-03 Task 3「不用 literal、走 env」矛盾；Wave 1a manifest 會寫入字面字串且 E2E 驗證可能假性通過。
  affected_field: 17-01-PLAN.md Task 2 step 4
  suggested_fix: 17-01 直接把 env-prefix（RUNTIME/RUNTIME_SESSION_ID）寫進 write_manifest_start/end 的 python3 呼叫，dict 用 os.environ.get("RUNTIME", "opencode")。
- dimension: Task Completeness
  severity: WARNING
  finding: engine error_policy 預設值未定義；failure-recovery（check-result 失敗後 retry-max）與 cost-optimized-night（非零後 notify-failed）在預設 halt 下都不成立。
  affected_field: 17-02-PLAN.md Task 1 step 3 / Task 2 範本 2、3
  suggested_fix: 定義預設（建議 continue 或非 dispatch action 失敗不 halt），或範本 step 顯式 error_policy。
- dimension: Key Links / Wiring
  severity: WARNING
  finding: verify-gate.json 的 `{{ padded }}` 藏在 parameter 預設值（success_file），Task 1 插值預處理清單不含 parameter 值；雙層代換後仍留字面 `{{ padded }}`。
  affected_field: 17-02-PLAN.md Task 2 範本 4 / Task 1 step 1
  suggested_fix: 插值規格含 parameter 預設值，或 verify-gate 改 step 內聯路徑。
- dimension: Verification Plan Quality / Research consistency
  severity: WARNING
  finding: RESEARCH D7 鎖定的 tests/test-hermes-dispatch.sh（stub hermes，斷言 runtime:hermes manifest + session + RUNTIME 驗證 + opencode 回歸）在三個 plan 均無對應 task；RUNTIME=hermes 分支只剩 live E2E 保護。
  affected_field: 17-01/17-02/17-03-PLAN.md
  suggested_fix: 任一 plan 加 task 建 test-hermes-dispatch.sh（PATH stub hermes，斷言 hermes 分支 manifest 欄位與 RUNTIME 驗證）。
- dimension: Fact-check / Task Completeness
  severity: WARNING
  finding: 17-03 Task 3 把 finalize 的改法寫成 bash+jq 套到 python heredoc 區（:129-142），並宣稱「Event YAML 已支持 runtime field」——finalize.py:220-241 沒有 runtime 欄位也沒有 pass-through。
  affected_field: 17-03-PLAN.md Task 3 step 2
  suggested_fix: 改 python：runtime=manifest.get("runtime","opencode")、session 優先 runtime_session_id、dispatch_obj 加 runtime 欄位；不引入 jq。
- dimension: Verification Plan Quality / Locked Decision Compliance
  severity: WARNING
  finding: 17-03 Task 1 machines.json 位置仍含糊（全局 vs 項目本地括號選項），驗證指令用 CWD 相對路徑 machines.json，與 MACHINES_JSON=~/.config/gsd-addon/machines.json 不同。
  affected_field: 17-03-PLAN.md Task 1
  suggested_fix: 固定 ~/.config/gsd-addon/machines.json，驗證指令用絕對路徑，刪 project-local 括號或定義優先序。
- dimension: Verification Plan Quality
  severity: WARNING
  finding: 17-03 兩行空轉驗證：DRY_RUN 下 grep "alert hook"（hook 在 :605-625 之後不會跑，Task 2 沒加 DRY_RUN print）與 `grep fictional`（fictional 中文，恆 exit 1）。
  affected_field: 17-03-PLAN.md Task 2 step 3 / Verification Track
  suggested_fix: 改 grep -c "hermes send --to telegram" scripts/gsd-dispatch.sh ≥2，或用 17-02 已修正的真實 grep 清單。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task；疑似由 milestone/release workflow 處理。確認不被漏掉。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: engine CLI dry-run 旗標不一致：WORKFLOW_DRY_RUN=1 env vs --dry-run flag。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為一種。
- dimension: Key Links / Wiring
  severity: INFO
  finding: workflow-state.json 的 per-step session_id 來源未定義（需讀 manifest runtime_session_id）。
  affected_field: 17-02-PLAN.md Task 1 step 6
  suggested_fix: spec 一行：dispatch step 執行後讀對應 manifest 的 runtime_session_id。
- dimension: Fact-check
  severity: INFO
  finding: install.sh 不複製頂層 workflows/，全局安裝無範本；CLI 收顯式路徑故影響有限。
  affected_field: 17-01-PLAN.md Task 3
  suggested_fix: install.sh 加 cp -r workflows/（或文件說明範本以專案路徑傳入）。
- dimension: Fact-check
  severity: INFO
  finding: 17-02/17-03 驗證用 jq；macOS 預設無 jq。
  affected_field: 17-02-PLAN.md Task 2 / 17-03-PLAN.md Task 1
  suggested_fix: 用 python3 -m json.tool 或註明 jq 前提。