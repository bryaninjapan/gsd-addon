---
status: verification_passed
blockers: 0
warnings: 4
info: 8
iteration: 4
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core), `17-02-PLAN.md` (Wave 1b, workflow engine + ≥5 templates), `17-03-PLAN.md` (Wave 1c, cluster + alert)
**Status**: **VERIFICATION PASSED — 0 blocker(s), 4 warning(s), 8 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-676), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10), PROJECT.md, and live source verified in this iteration (`scripts/gsd-dispatch.sh` 905 lines, `scripts/gsd-dispatch-finalize.sh` 269 lines, `install.sh` 286 lines, `tests/*`, `SCHEDULE-WAKEUP-GUIDE.md:264-295`, `dispatch/DISPATCH-COMPLETE-GUIDE.md:372-393`, `dispatch/README.md:155`, plus runtime evidence `hermes v0.21.0`, `node v22.22.2`, `hermes chat --help` flags, `hermes send --list` telegram targets, `~/.ssh/config` oracle-mcp-tunnel, `~/.ssh/oracle_instance_key.pem`). All load-bearing line refs re-checked against real files this iteration.

Iteration-3 blocker **B1** (cluster E2E depended on unimplemented `machine` routing) is **RESOLVED in form**: 17-02 Task 1 step 6 now specifies machine routing (step `"machine": "<name>"`, resolved via `~/.config/gsd-addon/machines.json`, `type: local` → local dispatch, `type: ssh` → scaffold) with TDD coverage in 17-02 Task 3, and 17-03 Task 1's localhost E2E wires through the registry. Iteration-3 warnings W1/W2/W4/W5/W6/W7/W9/W10/W11 verified fixed in the revised plan text.

---

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH done (capability matrix, no invented DSL); 17-02 Task 3 retires fictional CLI from SCHEDULE-WAKEUP-GUIDE.md | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (dispatch subcommand) + 17-02 Task 1 (workflow subcommand) | ✅ covered |
| 13.1 條件/平行/重試 | 17-02 Task 1: `when` (file_exists/file_not_exists/exit_code_last_step) + `retry` + `parallel` (Promise.allSettled) | ✅ covered |
| 13.2 phase 工作流範本 | 17-02 Task 2 `phase-chain.json` | ✅ covered |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` (check_file → retry-max) | ✅ covered (W6 error_policy default `continue` now defined) |
| 13.2 成本優化工作流（凌晨） | 17-02 Task 2 `cost-optimized-night.json` (cron = external native step, noted) | ✅ covered |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json schema + ssh-key validation + local E2E (per CONTEXT D1 scaffold) | ✅ covered (machine routing now in 17-02 Task 1 step 6) |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` (per-step status/duration/session_id/machine) + 17-01 manifest runtime field | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook (success + failure) | ✅ covered |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3 (adapter + RUNTIME switch + manifest), 17-02 Tasks 1-3 (engine + templates + tests/docs), 17-03 Tasks 2-3 (alert + finalize) | ✅ covered |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2 (phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5) | ✅ covered |
| 集群派工驗證成功 | 17-03 Task 1 local cluster E2E (step `machine: localhost` routed through registry per 17-02 Task 1 step 6) | ✅ covered |
| v3.0 版本發佈 | none | ⚠️ milestone/release workflow (I1, carried) |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks have covering tasks; ≥5 templates satisfied |
| 2. Task Completeness | ⚠️ partial | hermes.cjs child-cleanup spec still not in task steps (W3); `padded` source ambiguity (W4); machines.json fixture gap (W3 of this iteration) |
| 3. Dependency Correctness | ✅ PASS | 17-01 → 17-02 → 17-03 acyclic; W1 (run_soldier env vars) now matches actual file (:688-698, `IDLE_SECS="$DISPATCH_IDLE_TIMEOUT"`, `IDLE_LOG_FILES` space-string, `IDLE_MARKER=${LOG_DIR}/.idle-fired`); cross-plan machines.json ordering is a soft gap (warning), not a cycle |
| 4. Key Links / Wiring | ✅ PASS | B1 resolved: machine routing implemented + E2E wired; session capture grep reads `$temp_log` (W4 it-3 fixed); manifest env-prefix `os.environ.get()` (W5 fixed); verify-gate inline path + multi-pass interpolation (W7 fixed) |
| 5. Scope Sanity | ✅ PASS | 3/3/4 tasks; 17-03 acknowledges 4-task overflow, each task small |
| 6. Success-Criteria Traceability | ✅ PASS | All 4 criteria covered (v3.0 release = INFO I1, handled by milestone workflow) |
| 7. Locked Decision Compliance | ✅ PASS | CONTEXT D1 (scaffold + local E2E, live VM checkpoint), D2 (opt-in RUNTIME=hermes, no default-promotion), D3 (MODEL chain + --yolo) honored; deferred items (real VM, README public docs, OTLP, kanban UX) not implemented; zero-dependency (Node stdlib only); additive manifest runtime field |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria; D1-scoped cluster is a locked waiver, not a hedge |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `python3 -m json.tool`, regression suites present; W2 (MODE + manifest exit_code), W11 (grep source, real CLI list) fixed; stub-hermes dispatch test still absent (W8 it-3); residual jq in machines.sh (I5) |
| 10. Fact-check load-bearing claims | ✅ PASS | All line refs verified this iteration: run_with_timeout :64-120, MODE validation :283-300, invocation :688-698, error mapping :700-706, extract_session_id :462-478, manifest start :480-521 / end :525-567, opencode_session_id :554, DRY_RUN :605-625, idle-fired :726, final :900-905, finalize.py session :~129-142, dispatch_obj :~220-241, install.sh chmod :48 + wrapper pattern :165-210; hermes flags (`--yolo --oneshot -Q --source --run-budget --reasoning --query-file --in`) verified live in `hermes chat --help`; telegram targets verified via `hermes send --list`. Minor: `run_soldier` described as existing function but invocation is inline (I6) |

## 4. Issues

### Blockers

None. Iteration-3 blocker B1 (cluster E2E had no `machine` routing implementer) is resolved: 17-02 Task 1 step 6 now owns machine routing (registry resolution + TDD), and 17-03 Task 1's localhost E2E exercises it.

### Warnings

**W1 — (carried it-3 W3, refined) hermes.cjs 子行程清理 spec 仍不在任何 task 步驟中，且 Notes 的交叉引用指錯位置**
17-01 Notes 說「W3 修正…見 17-02 Task 1 step 6」，但 17-02 Task 1 step 6 是 machine routing，不是 SIGTERM 處理。17-01 Task 1 step 6「Exit code propagation」只有「propagate hermes exit code」，沒有「收到 TERM 時轉發給子行程 / 殺 process group」。外層 `run_with_timeout`（:64-120）的 SIGTERM 只殺 node；孤兒 `hermes chat` 會繼承 stdout 管道，`| tee "$LOG_FILE"` 永不 EOF → DISPATCH_RC 永不設定 → CONTEXT 鎖定的 0/124/125 契約在超時路徑下對 hermes 不成立。`--run-budget 3600` 是唯一緩解但未表述為機制。
- dimension: Dependency Correctness / Locked Decision Compliance
- affected_field: 17-01-PLAN.md Task 1 step 6 / Notes（錯誤 cross-ref）
- suggested_fix: 在 17-01 Task 1 明確加入：「spawn hermes chat 後註冊 SIGTERM/SIGINT handler，轉發 TERM 給子行程（或 `kill(-pid)` 連 process group），確認管道關閉後才退出」；把 `--run-budget` 表述為與外層硬超時同值的機制；修正 Notes 引用指向 17-01 Task 1 step 6。

**W2 — (carried it-3 W8) RESEARCH D7 鎖定的 `tests/test-hermes-dispatch.sh`（stub hermes）在三個 plan 中仍不存在**
17-01 無新測試；17-02 Task 3 的 test-hermes-workflow.sh 只測 DAG/插值/when/parallel/state/machine-routing；17-03 Task 3 只擴充 finalize fixture。RUNTIME=hermes 分支（hermes.cjs dispatch → manifest runtime:hermes → runtime_session_id）沒有 hermetic 回歸保護，只剩 live E2E（真實 hermes、可能跑很久）。這是 17-01 的核心交付，research 明文「planner must not re-derive」的 D7 未落地。
- dimension: Verification Plan Quality / Research consistency
- affected_field: 17-01/17-02/17-03-PLAN.md（缺對應 task）
- suggested_fix: 任一 plan 加 task：建 `tests/test-hermes-dispatch.sh`，PATH 前置 stub `hermes`（echo `session_id: 20260903_test` + PONG，exit 0），斷言 hermes 分支 manifest 含 `runtime: hermes` + 非 ses_unknown session、`RUNTIME=invalid` 被拒、opencode 預設分支不變（對照 test-gsd-dispatch.sh 的 stub 模式 :331-345）。

**W3 — (new) 17-02 的 machine routing（含 TDD）依賴 17-03 Task 1 才建立的 `~/.config/gsd-addon/machines.json`，缺 missing-file 行為或測試 fixture**
17-02 依序先於 17-03 執行；17-02 Task 1 step 6 的 machine 解析與 17-02 Task 3 的 `test_machine_routing_localhost` 在 machines.json 尚不存在時會跑。plan 未定義「檔案不存在 → 行為」也未讓測試建 fixture。若 engine 拋錯 → 17-02 自己的 TDD 失敗；若預設本機 → registry 解析其實未被驗證（直到 17-03）。
- dimension: Dependency Correctness / Task Completeness
- affected_field: 17-02-PLAN.md Task 1 step 6 / Task 3（test fixture）；17-03-PLAN.md Task 1
- suggested_fix: spec 一行：「machines.json 不存在時 engine 回退為內建 `{localhost}` 預設」，或 17-02 Task 3 的 machine 測試用 `mktemp` 建立臨時 machines.json fixture（對照 test-gsd-dispatch.sh 的 fixture 慣例）。

**W4 — (new) `padded` helper 來源含糊：Task 1 step 1 從 env `PHASE` 產生 `padded`，但 failure-recovery.json / verify-gate.json 的 `{{ padded }}` 用在「phase 來自 workflow parameters」的 step 路徑**
`hermes.cjs workflow workflows/verify-gate.json --in .`（或 failure-recovery.json）執行時 env PHASE 通常未設 → `padded` 未定義或取到錯的 phase → `.planning/phases/{{ padded }}/{{ padded }}-VERIFICATION.md` 解析成字面或錯誤目錄，`check_file`/`when` gate 失準。W7（多 pass 插值）修的是「機制」，沒定義 padded 的「來源」。17-02 Task 2 驗證只跑 `--dry-run`（不執行 when），抓不到。
- dimension: Key Links / Wiring / Task Completeness
- affected_field: 17-02-PLAN.md Task 1 step 1（helper 定義）/ Task 2 範本 2、4
- suggested_fix: 定義 padded 由「step 解析後的 phase 值」產生（而非 env PHASE），或在參數層暴露 `padded_phase`（如 `"phase": 16, "padded": "16"`）讓範本引用；spec 一行即可。

### Info

**I1 — (carried)「v3.0 版本發佈」成功標準無 covering task。** 疑似由 milestone/release workflow（gsd-complete-milestone / ship）處理；確認不被漏掉。

**I2 — (carried) dry-run 旗標仍未統一：** 17-02 Task 1 驗證（:183）仍用 `WORKFLOW_DRY_RUN=1 node … workflow … --phases 11,12`，Task 2 驗證用 `--dry-run` flag；Notes（:542）宣稱已統一但未收斂。

**I3 — (carried, 改善) `workflow-state.json` per-step session_id 來源：** Verification Track 已有一行「dispatch step 讀 manifest 的 runtime_session_id」，足夠。建議 step 6 的 workflow-state 範例標注讀取位置即可。

**I4 — (carried) jq 依賴仍殘留：** 17-03 Task 1 step 3 的 machines.sh ssh-key 迴圈用 `jq -r '.machines | keys[]'`；macOS 預設無 jq（17-02 範本已改 `python3 -m json.tool`，machines.sh 漏改）。新建的 shipped 工具應避免 jq，或註明前提。

**I5 — (new) 17-02 Task 1 驗證的 `--phases 11,12` CLI flag 未在 engine CLI 契約中定義。** schema 只有 `parameters.phases` 預設值；override 機制需補一行（或從驗證移除）。

**I6 — (new) `run_soldier` 被描述為「(:691-697 改為）」的既有函數，但實檔中不存在函數——派工區塊是內聯的（:688-698）。** 17-01 Task 2 step 2 提供的替換片段本身自洽（定義函數 + 呼叫），照抄可執行，但描述誤導。

**I7 — (new) alert hook 只放在最終 exit 前（:904-905 交界）：** 0-byte log 的 liveness 失敗路徑（:721 write_manifest_end + exit 1）會繞過告警。RARE edge；若要「失敗皆發送」可把 hook 放進 write_manifest_end 內或兩條 exit 路徑。

**I8 — (new) hermes run 的 manifest end 仍會寫入 `opencode_session_id: ses_unknown-…` sentinel（extract_session_id 的 regex 是 opencode-only，:462-478）。** finalize 現已優先 runtime_session_id（W9 it-3 修正），故屬 cosmetic；建議 spec 一行說明該欄位對 hermes 為 sentinel、勿以此斷言 session 捕獲。

## 5. Recommendation

**Plans verified — ready to execute.** The iteration-3 blocker is resolved (machine routing is now specified and wired into the cluster E2E), and all iteration-3 warnings W1/W2/W4/W5/W6/W7/W9/W10/W11 are fixed in the revised text (verified against the actual source this iteration: run_soldier env vars match :688-698, manifest env-prefix matches the existing `python3 -c` pattern, session grep reads `$temp_log`, verify-gate uses inline paths, error_policy default `continue`, finalize.py python change correct for :129-142/:220-241, machines.json fixed at `~/.config/gsd-addon`, alert-hook verification via source grep). Remaining 4 warnings are all small spec-text additions (child-cleanup spec + wrong cross-ref, stub-hermes test, machines.json fixture, `padded` source); none blocks the goal and all are resolvable by the executor at task level. Highest priority before/during execution: **W1** (timeout contract depends on the SIGTERM-forwarding mechanism) and **W3** (17-02's machine-routing TDD runs before machines.json exists). This iteration exceeds max_iterations (4/3); the revision loop should close — remaining items are warnings with concrete one-line fixes, not blockers.

## Issues

- dimension: Dependency Correctness / Locked Decision Compliance
  severity: WARNING
  finding: hermes.cjs 子行程清理 spec 不在任何 task 步驟；Notes cross-ref「見 17-02 Task 1 step 6」指向 machine routing（錯誤）。run_with_timeout 只殺 node，孤兒 hermes chat 會 hold stdout pipe → tee 永不 EOF → 0/124/125 契約在超時路徑下不成立。
  affected_field: 17-01-PLAN.md Task 1 step 6 / Notes
  suggested_fix: 17-01 Task 1 加入 SIGTERM/SIGINT handler 轉發 TERM 給子行程（或 kill(-pid) process group），管道關閉後才退出；把 --run-budget 表述為與外層硬超時同值的機制；修正 Notes 引用。
- dimension: Verification Plan Quality / Research consistency
  severity: WARNING
  finding: RESEARCH D7 鎖定的 tests/test-hermes-dispatch.sh（stub hermes，斷言 runtime:hermes manifest + session + RUNTIME 驗證 + opencode 回歸）在三個 plan 仍無對應 task；RUNTIME=hermes 分支只有 live E2E 保護。
  affected_field: 17-01/17-02/17-03-PLAN.md
  suggested_fix: 任一 plan 加 task 建 test-hermes-dispatch.sh（PATH stub hermes，echo session_id + PONG，exit 0），斷言 hermes 分支 manifest 欄位與 RUNTIME 驗證；對照 test-gsd-dispatch.sh 的 stub 模式。
- dimension: Dependency Correctness / Task Completeness
  severity: WARNING
  finding: 17-02 machine routing（含 TDD）讀取 17-03 Task 1 才建立的 ~/.config/gsd-addon/machines.json；17-02 執行時檔案不存在，缺 missing-file 行為或測試 fixture。
  affected_field: 17-02-PLAN.md Task 1 step 6 / Task 3；17-03-PLAN.md Task 1
  suggested_fix: engine 對缺失 machines.json 回退內建 {localhost}，或 17-02 Task 3 machine 測試用 mktemp 建臨時 fixture。
- dimension: Key Links / Wiring / Task Completeness
  severity: WARNING
  finding: padded helper 由 env PHASE 產生，但 failure-recovery/verify-gate 範本的 {{ padded }} 用在 phase 來自 parameters 的 step 路徑；env 未設 → 字面或錯誤目錄，check_file/when gate 失準，且 dry-run 驗證抓不到。
  affected_field: 17-02-PLAN.md Task 1 step 1 / Task 2 範本 2、4
  suggested_fix: padded 改由「step 解析後的 phase 值」產生，或範本帶 padded_phase 參數。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task；疑似由 milestone/release workflow 處理。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: dry-run 旗標未統一：17-02 Task 1 驗證仍用 WORKFLOW_DRY_RUN=1 env，Task 2 用 --dry-run flag；Notes 宣稱已統一但未收斂。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為 --dry-run。
- dimension: Key Links / Wiring
  severity: INFO
  finding: workflow-state.json per-step session_id 來源已有一行說明（讀 manifest runtime_session_id），足夠；可於 step 6 範例標注讀取位置。
  affected_field: 17-02-PLAN.md Task 1 step 6
  suggested_fix: 於 workflow-state 範例標注 session_id 讀自對應 manifest。
- dimension: Fact-check / Verification Plan Quality
  severity: INFO
  finding: jq 仍殘留於 17-03 Task 1 step 3 machines.sh ssh-key 迴圈；macOS 預設無 jq。
  affected_field: 17-03-PLAN.md Task 1 step 3
  suggested_fix: machines.sh 改用 python3 -m json.tool（或 python -c）解析，或註明 jq 前提。
- dimension: Task Completeness
  severity: INFO
  finding: 17-02 Task 1 驗證的 --phases 11,12 CLI flag 未在 engine CLI 契約定義（schema 只有 parameters.phases 預設值）。
  affected_field: 17-02-PLAN.md Task 1 驗證
  suggested_fix: 補一行 CLI override 契約，或自驗證移除該 flag。
- dimension: Fact-check
  severity: INFO
  finding: run_soldier 被描述為既有函數（:691-697 改為），實檔中不存在；派工區塊是內聯的（:688-698）。替換片段自洽可執行，描述誤導。
  affected_field: 17-01-PLAN.md Task 2 step 2
  suggested_fix: 描述改為「將 :688-698 內聯區塊替換為 run_soldier 函數 + 呼叫」。
- dimension: Key Links / Wiring
  severity: INFO
  finding: alert hook 只放在最終 exit 前（:904-905）；0-byte log liveness 失敗路徑（:721 + exit 1）繞過告警。
  affected_field: 17-03-PLAN.md Task 2
  suggested_fix: hook 放入 write_manifest_end 內或兩條 exit 路徑，確保「失敗皆發送」。
- dimension: Fact-check
  severity: INFO
  finding: hermes run 的 manifest end 仍寫 opencode_session_id=ses_unknown sentinel（extract_session_id regex 為 opencode-only）；finalize 優先 runtime_session_id 故為 cosmetic。
  affected_field: 17-01-PLAN.md Task 2 step 4
  suggested_fix: spec 一行說明該欄位對 hermes 為 sentinel、勿以此斷言 session 捕獲。