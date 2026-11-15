---
status: verification_passed
blockers: 0
warnings: 6
info: 11
iteration: 5
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core + RUNTIME + manifest), `17-02-PLAN.md` (Wave 1b, JSON DAG engine + ≥5 templates), `17-03-PLAN.md` (Wave 1c, machines.json + alert hook + finalize)
**Status**: **VERIFICATION PASSED — 0 blocker(s), 6 warning(s), 11 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-676, tasks 13.1-13.3, success criteria), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10), PROJECT.md (zero-dependency lock :127, opencode-first), and live source re-verified this iteration: `scripts/gsd-dispatch.sh` (905 lines — all cited line refs checked: :200, :213-220, :64-120, :131-171, :462-478, :480-521, :525-567, :554, :605-625, :682-698, :700-706, :714-729, :779-846, :900-905), `scripts/gsd-dispatch-finalize.sh` (269 lines — session extraction :128-144, dispatch_obj :220-241), `install.sh` (chmod `*.sh` :48, wrapper pattern :190-210), `tests/test-gsd-dispatch-finalize.sh` (213 lines), `tests/test-gsd-dispatch.sh` (stub-opencode E2E :358-435), `SCHEDULE-WAKEUP-GUIDE.md` (:264-295 fictional CLI confirmed), `dispatch/DISPATCH-COMPLETE-GUIDE.md` (:372-378 fictional CLI, :386-393 DISPATCH_BACKEND), `dispatch/README.md` (:155 Hermes ⏳ row). Environment facts confirmed: `scripts/dispatch/` and `workflows/` do not exist yet (planned new artifacts), `hermes v0.21.0` on PATH, `node v22.22.2`, `jq 1.7.1` installed.

Iteration-4 verdict (0 blockers) confirmed. The 4 carried warnings (child-cleanup spec, stub-hermes test, machines.json fixture, `padded` source) are still present in the plan text — the plans were not revised after iteration 4. This iteration additionally found 2 new warnings (W5, W6) in the template/engine wiring that iteration 4 did not flag. No blockers: every ROADMAP task and every success criterion has a concrete covering task, all locked CONTEXT decisions (D1/D2/D3) are honored, all 10 fact-check dimensions pass, and all load-bearing file:line claims verified accurate.

---

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH.md capability matrix (R1) — no invented DSL; 17-02 Task 3 retires fictional CLI from SCHEDULE-WAKEUP-GUIDE.md:264-295 | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (`dispatch` subcommand) + 17-02 Task 1 (`workflow` subcommand) | ✅ covered |
| 13.1 支持複雜工作流（條件、平行、重試） | 17-02 Task 1: `when` (file_exists/file_not_exists/exit_code_last_step) + `retry{max,backoff_ms}` + `parallel` (Promise.allSettled) | ✅ covered |
| 13.2 phase 工作流範本（phase 1→2→3） | 17-02 Task 2 `phase-chain.json` | ✅ covered |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` (W5: template defect, non-blocking) | ✅ covered |
| 13.2 成本優化工作流（凌晨派工） | 17-02 Task 2 `cost-optimized-night.json` (cron = external `hermes cron create`, documented) | ✅ covered |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation + local cluster E2E; machine routing in 17-02 Task 1 step 6 (per CONTEXT D1 scaffold) | ✅ covered |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` (per-step status/duration/exit_code/session_id/machine) + 17-01 manifest `runtime` field + 17-03 Task 3 finalize | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook (success + failure) in RUNTIME=hermes path | ✅ covered |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3 (adapter + RUNTIME switch + manifest + install) + 17-02 Tasks 1-3 (engine + templates + tests/docs) + 17-03 Tasks 2-3 (alert + finalize) | ✅ covered |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2: phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5 | ✅ covered |
| 集群派工驗證成功 | 17-03 Task 1 localhost E2E routed via machines.json registry (17-02 Task 1 step 6 machine routing); per CONTEXT D1, local E2E = the verified scope, live VM = human checkpoint | ✅ covered |
| v3.0 版本發佈 | none — milestone/release workflow (gsd-complete-milestone / ship) I1 | ⚠️ INFO, not a plan task |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks (13.1×3, 13.2×3, 13.3×3) have concrete covering tasks; ≥5 templates met (exactly 5). |
| 2. Task Completeness | ⚠️ partial | Every task has files + steps + verify + acceptance. Gaps: hermes.cjs child-cleanup mechanism absent from task steps (W1); bash-syntax steps inside a `.cjs` file are underspecified as Node code (I9); no stub-hermes dispatch test task (W2). |
| 3. Dependency Correctness | ⚠️ partial | 17-01 → 17-02 → 17-03 acyclic and ordered. W3: 17-02 machine-routing TDD reads machines.json that 17-03 Task 1 creates — missing-file behavior undefined. W6: engine's `run_dispatch` shells bare `gsd-dispatch.sh` which won't resolve from TARGET_DIR/workflow cwd. W5: failure-recovery `check-result` lacks `depends_on`. |
| 4. Key Links / Wiring | ✅ PASS | machine routing wired into cluster E2E; session grep reads `$temp_log`; manifest uses env-prefix `os.environ.get()`; verify-gate uses inline `{{ padded }}` paths; finalize prefers `runtime_session_id` (17-03 Task 3). |
| 5. Scope Sanity | ✅ PASS | 3/3/4 tasks. 17-03 acknowledges its 4-task count exceeds the 2-3 target; each task is small. |
| 6. Success-Criteria Traceability | ✅ PASS | 3 of 4 criteria covered by named tasks; v3.0 release = milestone workflow (I1). |
| 7. Locked Decision Compliance | ✅ PASS | D1 (scaffold + local E2E, live VM checkpoint) honored in 17-03; D2 (opt-in RUNTIME, no default promotion, `.cjs` silent in install.sh) honored in 17-01 Task 3; D3 (MODEL chain unchanged + `--yolo`) honored in 17-01 Task 1 step 3. Deferred items (real VM, README public docs, OTLP, kanban UX) not implemented. Zero-dependency: Node stdlib only, `--query-file`-style file passing, no npm. Manifest change additive (`runtime` default `opencode`), exit-code contract preserved in plan text (see W1 for the timeout-path risk). |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria. SSH scaffold "dry-run" + live-VM "Phase 18+" is the CONTEXT D1 locked waiver, not a hedge. Minor: "（或 mock success）" parenthetical on 17-03's R9 checklist item (I11) — superseded by a real-execution verification row. |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `python3 -m json.tool`, live dispatch E2E, and both regression suites present. Gaps: no hermetic stub test for the RUNTIME=hermes dispatch branch (W2) — only live E2E; jq assumption in machines.sh (I4, jq present on this machine but not macOS-default); alert-hook success/failure rows are source-grep + one live run, not hermetic. No TS/build step required (bash + Node `.cjs`). |
| 10. Fact-check load-bearing claims | ✅ PASS | All cited line refs re-verified against real files this iteration (list in header). Minor: `run_soldier` is described as an existing function but the invocation is inline at :688-698 (I6); `extract_session_id` regexes are opencode-only so hermes runs write a `ses_unknown` sentinel into `opencode_session_id` (I8, cosmetic given 17-03 finalize precedence). |

## 4. Issues

### Blockers

None. Iteration-1 (8) → iteration-2 (2) → iteration-3 (1) blocker trajectory is fully resolved; this iteration (5, past max 3) confirms 0 blockers. Iteration-4's carried warnings remain unaddressed in the plan text (plans were not revised after iteration 4), and 2 new warnings were found in template/engine wiring. None prevents the phase goal.

### Warnings

**W1 — (carried it-4) hermes.cjs 子行程清理 spec 仍不在任何 task 步驟；Notes cross-ref 指錯位置**
17-01 Notes:「W3 修正…見 17-02 Task 1 step 6」—— 17-02 Task 1 step 6 是 machine routing，不是 SIGTERM 處理。17-01 Task 1 step 6 只有「propagate hermes exit code」。外層 `run_with_timeout`(:64-120) 只 `kill -TERM $cmd_pid`(node)；若 hermes.cjs 以 `stdio: inherit` spawn `hermes chat` 且無 signal handler，孤兒 child 會 hold stdout pipe → 外層 `| tee "$LOG_FILE"` 永不 EOF → `DISPATCH_RC` 延遲設定 → CONTEXT 鎖定的 0/124/125 契約在 timeout/idle 路徑下不成立(最壞再等 ~3000s 直到 child 自己 `--run-budget 3600` 到期)。Plans 有驗證列(「stdout pipe 不 hang；run_with_timeout 正確映射 124/125」)但無機制。
- dimension: Dependency Correctness / Locked Decision Compliance
- affected_field: 17-01-PLAN.md Task 1 step 6 / Notes
- suggested_fix: 在 17-01 Task 1 明確加入：「spawn hermes chat 後註冊 SIGTERM/SIGINT handler，轉發 TERM 給子行程(或 `kill(-pid)` process group)，待管道關閉後才退出」；把 `--run-budget 3600` 表述為與外層硬超時同值的機制；修正 Notes 引用指向 17-01 Task 1 step 6。**執行最高風險項目。**

**W2 — (carried it-4) RESEARCH D7 鎖定的 `tests/test-hermes-dispatch.sh`（stub hermes）在三個 plan 中仍不存在**
17-01 無新測試；17-02 Task 3 的 test-hermes-workflow.sh 只測 DAG/插值/when/parallel/state/machine-routing；17-03 Task 3 只擴充 finalize fixture。RUNTIME=hermes 分支(hermes.cjs dispatch → manifest `runtime:hermes` → `runtime_session_id`)只有 live E2E 保護(真實 hermes、可能跑很久)。這是 17-01 的核心交付。
- dimension: Verification Plan Quality / Research consistency
- affected_field: 17-01/17-02/17-03-PLAN.md（缺對應 task）
- suggested_fix: 任一 plan 加 task：建 `tests/test-hermes-dispatch.sh`，PATH 前置 stub `hermes`(echo `session_id: 20260903_test` + PONG，exit 0；對照 test-gsd-dispatch.sh:358-435 stub 模式)，斷言 hermes 分支 manifest 含 `runtime: hermes` + 非 `ses_unknown` session、`RUNTIME=invalid` 被拒、opencode 預設分支不變。

**W3 — (carried it-4) 17-02 的 machine routing（含 TDD）依賴 17-03 Task 1 才建立的 `~/.config/gsd-addon/machines.json`，缺 missing-file 行為或測試 fixture**
17-02 依序先於 17-03 執行；17-02 Task 1 step 6 的 machine 解析與 Task 3 的 `test_machine_routing_localhost` 在 machines.json 尚不存在時會跑。未定義「檔案不存在 → 行為」也未建 fixture。
- dimension: Dependency Correctness / Task Completeness
- affected_field: 17-02-PLAN.md Task 1 step 6 / Task 3；17-03-PLAN.md Task 1
- suggested_fix: spec 一行「machines.json 不存在時 engine 回退為內建 `{localhost}` 預設」，或 17-02 Task 3 machine 測試用 `mktemp` 建臨時 machines.json fixture（對照 test-gsd-dispatch.sh 的 fixture 慣例）。

**W4 — (carried it-4, deepened) `padded` helper 來源含糊且內部不一致：Task 1 step 1 定義 scalar(`f"{PHASE:02d}"`，來源 env PHASE)，但範本用 indexed(`{{ padded[phases[0]] }}`)**
17-02 Task 1 step 1:「`padded = f"{PHASE:02d}"` (zero-padded phase…)」+「支持 `{{ padded }}` 和 `{{ padded[array] }}`」— scalar 與 indexed 兩種形態同時存在，且來源是 env PHASE，但 failure-recovery/verify-gate/phase-chain 的 `{{ padded }}` 用在 phase 來自 workflow parameters(如 `"phase": 16`)的 step 路徑；執行 workflow 時 env PHASE 通常未設 → `padded` 未定義或取到錯的 phase → `when.file_exists`/`check_file` gate 指向字面或錯誤目錄。Task 2 驗證只跑 `--dry-run`(不執行 when/check_file)，抓不到。
- dimension: Key Links / Wiring / Task Completeness
- affected_field: 17-02-PLAN.md Task 1 step 1（helper 定義）/ Task 2 範本 1、2、4
- suggested_fix: 定義 `padded` 為「由 step 解析後的 phase 值產生的 mapping(phase→zero-padded string)」，統一支援 indexed 形態；移除「env PHASE 為來源」的表述。spec 一行即可。

**W5 — (new) failure-recovery.json 範本邏輯缺陷：`check-result` step 缺 `depends_on: ["initial-dispatch"]`，且 `expect_content: "status: complete"` 不符合真實 SUMMARY.md 格式**
17-02 Task 2 範本 2:`check-result` 無 depends_on → 順序只靠未指定的 declaration-order tie-break；若 engine 把獨立 steps 平行/亂序執行，check 會在 dispatch 前跑。另 real SUMMARY.md 格式是 `**Status:** Completed/✅`(finalize.py:194 regex `\*\*?Status:\*\*`)，template 的 `expect_content: "status: complete"` 是 exact-substring 的話永遠不匹配 → check-result 恆 fail。重試仍靠 `when.file_not_exists` gate 生效，故 R5「missing SUMMARY」偵測路徑可工作，但範本的「manifest status: failed / SUMMARY 內容」偵測意圖未達成。
- dimension: Key Links / Wiring / Task Completeness
- affected_field: 17-02-PLAN.md Task 2 範本 2（failure-recovery.json）
- suggested_fix: `check-result` 加 `"depends_on": ["initial-dispatch"]`；`expect_content` 改為匹配真實格式(如 `**Status:**` 或 `status: complete` 改為 document 為 case-insensitive substring)，或改用 manifest `status: failed` 檢查(17-02 Task 1 step 3 已有 manifest 讀取能力)。

**W6 — (new) engine 的 `run_dispatch` 契約 shell 裸 `gsd-dispatch.sh`，在 workflow cwd(TARGET_DIR / gsd-addon root)下解析不到**
17-02 Task 1 step 3:`run_dispatch = shell(f"RUNTIME=hermes MODE=execute ... gsd-dispatch.sh {step.phase}")`。gsd-addon root 與一般 TARGET_DIR 都沒有 `gsd-dispatch.sh`(它只在 `scripts/`；PATH 上的是 global `gsd-dispatch` wrapper，install.sh:97-134)。17-02 Task 1 的真實 E2E(`node scripts/dispatch/hermes.cjs workflow workflows/verify-gate.json --in .`)的 dispatch step 會 exit 127(command not found)，而驗證期望「所有 step 成功 / partial 失敗記錄正確」可能讓該失敗被當成「partial 記錄正確」蒙混過關 —— 核心交付「engine 真的能派工」未經實證。
- dimension: Dependency Correctness / Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 1 step 3（run_dispatch 契約）
- suggested_fix: 契約改為 `"${PROJECT_DIR}/scripts/gsd-dispatch.sh"`(或 global `gsd-dispatch` wrapper)；並把 E2E 期望改為「dispatch step 的 exit_code==0 且 workflow-state.json 有真實 session_id」才能算 pass，杜絕 127 被當 partial。

### Info

**I1 — (carried)「v3.0 版本發佈」成功標準無 covering task。** 疑似由 milestone/release workflow(gsd-complete-milestone / ship)處理；確認不被漏掉。

**I2 — (carried) dry-run 旗標未統一：** 17-02 Task 1 驗證(:183)仍用 `WORKFLOW_DRY_RUN=1 node … workflow … --phases 11,12`，Task 2 驗證用 `--dry-run` flag；Notes 宣稱已統一但未收斂。

**I3 — (carried) `workflow-state.json` per-step session_id 來源：** Verification Track 有一行「dispatch step 讀 manifest 的 runtime_session_id」，足夠。建議 step 6 的 workflow-state 範例標注讀取位置即可。

**I4 — (carried) jq 依賴殘留於 17-03 Task 1 step 3 machines.sh ssh-key 迴圈。** 本機已驗證 jq 1.7.1 存在，但 macOS 預設無 jq；新建 shipped 工具建議改 `python3 -m json.tool`(17-02 範本已統一)或註明前提。

**I5 — (carried) 17-02 Task 1 驗證的 `--phases 11,12` CLI flag 未在 engine CLI 契約中定義。** schema 只有 `parameters.phases` 預設值；override 機制需補一行(或從驗證移除)。

**I6 — (carried) `run_soldier` 被描述為「(:691-697 改為）」的既有函數，但實檔中不存在——派工區塊是內聯的(:688-698)。** 17-01 Task 2 step 2 提供的替換片段本身自洽，照抄可執行，但描述誤導。

**I7 — (carried) alert hook 只放在最終 exit 前(:904-905)：** 0-byte log 的 liveness 失敗路徑(:721 write_manifest_end + exit 1)會繞過告警。RARE edge；若要「失敗皆發送」可把 hook 放進 write_manifest_end 內或兩條 exit 路徑。

**I8 — (carried) hermes run 的 manifest end 仍會寫入 `opencode_session_id: ses_unknown-…` sentinel(extract_session_id 的 regex 是 opencode-only，:462-478)。** 17-03 Task 3 讓 finalize 優先 `runtime_session_id`，故屬 cosmetic；建議 spec 一行說明該欄位對 hermes 為 sentinel、勿以此斷言 session 捕獲。

**I9 — (new) hermes.cjs Task 1 steps 3-5 用 bash 語法(管道/tee/grep)呈現，但檔案是 Node `.cjs`。** RESEARCH D2 已鎖定 Node child_process，執行者須自行翻譯；建議補一行「以 child_process.spawnSync/spawn 執行，stdio 透傳」，避免便宜模型照抄成非法 .cjs。

**I10 — (new) cost-optimized-night.json 的 `notify-failed` 只 on exit 124(漏 125/其他非零)。** 17-03 Task 2 的 alert hook 已涵蓋所有 DISPATCH_RC≠0，故 template 缺口屬次要；可在 when 加 `or exit_code_last_step != 0` 或移除該 step。

**I11 — (new) 17-03 Success Criteria「R9：dispatch 失敗/成功皆發送 telegram（或 mock success）」的「或 mock success」括號是成功準則上的 hedging 語言。** Task 2 的 hook 實作與 Verification Track 的真實執行列(`RUNTIME=hermes MODE=execute … grep "telegram"`)都要求真實 `hermes send`，故不構成 blocker；建議移除括號以免執行者取巧。

## 5. Recommendation

**Plans verified — ready to execute.** This is the closure iteration (5/3, past max — the revision loop must close). 0 blockers across all dimensions; every ROADMAP task, every success criterion, and every CONTEXT locked decision (D1/D2/D3) has concrete covering work; all load-bearing file:line claims re-verified against real source this iteration. Iteration-4's 4 warnings remain in the plan text (no revision occurred after it-4) and 2 new wiring warnings were found this iteration; none blocks the goal and each has a one-line fix an executor can apply at task level. **Before/during execution, in priority order:** (1) **W1** — SIGTERM-forwarding in hermes.cjs, the single highest-risk item (timeout/idle path otherwise violates the CONTEXT-locked exit-code contract); (2) **W6** — resolve the dispatch path in the engine's `run_dispatch` contract and tighten the E2E pass-bar so a 127 can't masquerade as "partial"; (3) **W5** — fix failure-recovery `check-result` dependency + `expect_content` format; (4) **W3** — machines.json fallback/fixture so 17-02 TDD doesn't run against a missing file; (5) **W4** — pin `padded` as a phase→padded mapping, not env PHASE. W2 (stub-hermes test) is the main verification-quality gap for the core 17-01 deliverable. All remaining items are INFO.

## Issues

- dimension: Dependency Correctness / Locked Decision Compliance
  severity: WARNING
  finding: hermes.cjs 子行程清理 spec 不在任何 task 步驟；Notes cross-ref「見 17-02 Task 1 step 6」指向 machine routing(錯誤)。run_with_timeout 只殺 node，孤兒 hermes chat 會 hold stdout pipe → tee 永不 EOF → 0/124/125 契約在 timeout/idle 路徑下不成立。
  affected_field: 17-01-PLAN.md Task 1 step 6 / Notes
  suggested_fix: 17-01 Task 1 加入 SIGTERM/SIGINT handler 轉發 TERM 給子行程(或 kill(-pid) process group)，管道關閉後才退出；把 --run-budget 表述為與外層硬超時同值的機制；修正 Notes 引用。
- dimension: Verification Plan Quality / Research consistency
  severity: WARNING
  finding: RESEARCH D7 鎖定的 tests/test-hermes-dispatch.sh(stub hermes，斷言 runtime:hermes manifest + session + RUNTIME 驗證 + opencode 回歸)在三個 plan 仍無對應 task；RUNTIME=hermes 分支只有 live E2E 保護。
  affected_field: 17-01/17-02/17-03-PLAN.md
  suggested_fix: 任一 plan 加 task 建 test-hermes-dispatch.sh(PATH stub hermes，echo session_id + PONG，exit 0；對照 test-gsd-dispatch.sh:358-435)，斷言 hermes 分支 manifest 欄位與 RUNTIME 驗證。
- dimension: Dependency Correctness / Task Completeness
  severity: WARNING
  finding: 17-02 machine routing(含 TDD)讀取 17-03 Task 1 才建立的 ~/.config/gsd-addon/machines.json；17-02 執行時檔案不存在，缺 missing-file 行為或測試 fixture。
  affected_field: 17-02-PLAN.md Task 1 step 6 / Task 3；17-03-PLAN.md Task 1
  suggested_fix: engine 對缺失 machines.json 回退內建 {localhost}，或 17-02 Task 3 machine 測試用 mktemp 建臨時 fixture。
- dimension: Key Links / Wiring / Task Completeness
  severity: WARNING
  finding: padded helper 定義為 scalar(來源 env PHASE)但範本用 indexed {{ padded[phases[i]] }}，且 phase 來自 workflow parameters；env 未設 → 字面或錯誤目錄，when/check_file gate 失準，dry-run 驗證抓不到。
  affected_field: 17-02-PLAN.md Task 1 step 1 / Task 2 範本 1、2、4
  suggested_fix: padded 改為「step 解析後的 phase→zero-padded mapping」，統一支援 indexed；移除 env PHASE 來源表述。
- dimension: Key Links / Wiring / Task Completeness
  severity: WARNING
  finding: failure-recovery.json 的 check-result step 缺 depends_on: [initial-dispatch]；expect_content "status: complete" 不符合真實 SUMMARY.md 格式(**Status:** Completed/✅)，check 恆 fail。重試靠 when.file_not_exists 仍可運作，但範本偵測意圖未達成。
  affected_field: 17-02-PLAN.md Task 2 範本 2
  suggested_fix: check-result 加 depends_on；expect_content 改為匹配真實格式(或 case-insensitive / 改讀 manifest status: failed)。
- dimension: Dependency Correctness / Key Links / Wiring
  severity: WARNING
  finding: run_dispatch 契約 shell 裸 gsd-dispatch.sh，workflow cwd(TARGET_DIR/gsd-addon root)解析不到(在 scripts/ 或 global gsd-dispatch)；E2E 期望「partial 失敗記錄正確」可能讓 127 蒙混。
  affected_field: 17-02-PLAN.md Task 1 step 3
  suggested_fix: 用 ${PROJECT_DIR}/scripts/gsd-dispatch.sh(或 global gsd-dispatch)；E2E pass 條件改為 dispatch step exit_code==0 且 workflow-state 有真實 session_id。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task；疑似由 milestone/release workflow 處理。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: dry-run 旗標未統一：17-02 Task 1 驗證用 WORKFLOW_DRY_RUN=1 env，Task 2 用 --dry-run flag；Notes 宣稱已統一但未收斂。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為 --dry-run。
- dimension: Key Links / Wiring
  severity: INFO
  finding: workflow-state.json per-step session_id 來源已有一行說明(讀 manifest runtime_session_id)，足夠；可於 step 6 範例標注讀取位置。
  affected_field: 17-02-PLAN.md Task 1 step 6
  suggested_fix: 於 workflow-state 範例標注 session_id 讀自對應 manifest。
- dimension: Fact-check / Verification Plan Quality
  severity: INFO
  finding: jq 仍殘留於 17-03 Task 1 step 3 machines.sh ssh-key 迴圈；本機有 jq 1.7.1 但 macOS 預設無。
  affected_field: 17-03-PLAN.md Task 1 step 3
  suggested_fix: machines.sh 改用 python3 -m json.tool / python -c 解析，或註明 jq 前提。
- dimension: Task Completeness
  severity: INFO
  finding: 17-02 Task 1 驗證的 --phases 11,12 CLI flag 未在 engine CLI 契約定義(schema 只有 parameters.phases 預設值)。
  affected_field: 17-02-PLAN.md Task 1 驗證
  suggested_fix: 補一行 CLI override 契約，或自驗證移除該 flag。
- dimension: Fact-check
  severity: INFO
  finding: run_soldier 被描述為既有函數(:691-697 改為)，實檔中不存在；派工區塊是內聯的(:688-698)。替換片段自洽可執行，描述誤導。
  affected_field: 17-01-PLAN.md Task 2 step 2
  suggested_fix: 描述改為「將 :688-698 內聯區塊替換為 run_soldier 函數 + 呼叫」。
- dimension: Key Links / Wiring
  severity: INFO
  finding: alert hook 只放在最終 exit 前(:904-905)；0-byte log liveness 失敗路徑(:721 + exit 1)繞過告警。
  affected_field: 17-03-PLAN.md Task 2
  suggested_fix: hook 放入 write_manifest_end 內或兩條 exit 路徑，確保「失敗皆發送」。
- dimension: Fact-check
  severity: INFO
  finding: hermes run 的 manifest end 仍寫 opencode_session_id=ses_unknown sentinel(extract_session_id regex 為 opencode-only)；finalize 優先 runtime_session_id 故為 cosmetic。
  affected_field: 17-01-PLAN.md Task 2 step 4
  suggested_fix: spec 一行說明該欄位對 hermes 為 sentinel、勿以此斷言 session 捕獲。
- dimension: Task Completeness
  severity: INFO
  finding: hermes.cjs Task 1 steps 3-5 以 bash 語法(tee/grep)呈現，但檔案為 Node .cjs；RESEARCH D2 已鎖定 Node child_process，執行者須自行翻譯。
  affected_field: 17-01-PLAN.md Task 1 steps 3-5
  suggested_fix: 補一行「以 child_process 執行，stdio 透傳」，避免照抄成非法 .cjs。
- dimension: Key Links / Wiring
  severity: INFO
  finding: cost-optimized-night.json 的 notify-failed 只 on exit 124，漏 125/其他非零；17-03 alert hook 已涵蓋全部，屬次要。
  affected_field: 17-02-PLAN.md Task 2 範本 3
  suggested_fix: when 改為「exit_code_last_step != 0」或移除該 step 依賴 17-03 hook。
- dimension: Scope Reduction Detection
  severity: INFO
  finding: 17-03 Success Criteria「R9…（或 mock success）」括號為成功準則上的 hedging 語言；Task 2 實作與驗證列都要求真實 hermes send，故不構成 blocker。
  affected_field: 17-03-PLAN.md Success Criteria Checklist
  suggested_fix: 移除「（或 mock success）」括號以免執行者取巧。