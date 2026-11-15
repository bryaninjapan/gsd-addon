---
status: issues_found
blockers: 0
warnings: 5
info: 11
iteration: 9
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core + RUNTIME + manifest + session capture), `17-02-PLAN.md` (Wave 1b, JSON DAG engine + ≥5 templates + stub test), `17-03-PLAN.md` (Wave 1c, machines.json + alert hook + finalize)
**Status**: **ISSUES FOUND — 0 blocker(s), 5 warning(s), 11 info**

Verification baseline: ROADMAP.md Phase 17 section (tasks 13.1-13.3, success criteria), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10, O1-O3), PROJECT.md (zero-dep lock :127, opencode-first README). Source re-verified this iteration: `scripts/gsd-dispatch.sh` (905 lines — run_with_timeout :64-120, VARIANT :213-220, TARGET_DIR :248, LOG_DIR/MANIFEST :254-260, extract_session_id :462-478, write_manifest_start :480-521, write_manifest_end :525-567 with opencode_session_id :554, pre-flight ROADMAP gate :586-591, DRY_RUN :605-625, DISPATCH_RC=0 :682, inline dispatch :684-698 with `${SERVER_URL:+--attach ...}` :694-696, final exit :900-905), `scripts/gsd-dispatch-finalize.sh` (session extraction :128-144, `**Status:**` regex :194, dispatch_obj :220-241), `install.sh` (scripts copy :44-52, chmod *.sh only :48, **new workflows/ block :54-66**), `tests/test-gsd-dispatch.sh` (fixture convention :362-374 — creates `.planning/ROADMAP.md` with `### Phase N: Fixture` + git init), SCHEDULE-WAKEUP-GUIDE.md (fictional CLI :274/:279/:285/:291), dispatch/DISPATCH-COMPLETE-GUIDE.md (fictional CLI :376/:377, DISPATCH_BACKEND :386-392). Real tree: phase dirs are `<N>-<slug>/`; **phase 11 has `11-01-SUMMARY.md` + `11-02-SUMMARY.md` but NO `11-SUMMARY.md`**; SUMMARY filenames vary (`2-SUMMARY.md`, `3-SUMMARY.md`, `04-SUMMARY.md`, `07-01-SUMMARY.md`, `9-SUMMARY.md`, `12-SUMMARY.md`…).

**NEW this iteration (plans revised 19:20 after it-8 19:18)**: it-8's B1 is **resolved at engine-spec level** — `check_file_exists_find_based` is now file-scoped (`-type f`), filename-family-tolerant (`-name '*-SUMMARY.md'`), and TARGET_DIR-anchored; verified against real tree it correctly gates completed (11, 12, 13) vs uncompleted (16) phases. However the plan's *claimed verification* of the gate (the "E2E 驗證加強" `test_workflow_gate_real_phase`) is defective and unwired → new W5. W2/W3/W4 persist. W1 persists. install.sh's `workflows/` block resolves it-8's W5 at source level but **out-of-band** (not in plan text/verification).

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH.md capability matrix (R1); 17-02 Task 3 retires fictional CLI | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (`dispatch`) + 17-02 Task 1 (`workflow`) | ✅ covered |
| 13.1 支持複雜工作流（條件、平行、重試） | 17-02 Task 1: `when` / `retry{max,backoff_ms}` / `parallel` (Promise.allSettled) + unit tests | ✅ covered |
| 13.2 phase 工作流範本（phase 1→2→3 自動化） | 17-02 Task 2 `phase-chain.json` | ✅ covered (engine spec correct) |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` | ✅ covered |
| 13.2 成本優化工作流（凌晨派工） | 17-02 Task 2 `cost-optimized-night.json` | ✅ covered |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation + local cluster E2E; machine routing in 17-02 Task 1 step 6 (D1 scaffold) | ✅ covered |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` + 17-01 manifest `runtime`/`runtime_session_id` + 17-03 Task 3 finalize | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook (success + failure) | ✅ covered |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3 + 17-02 Task 1 + 17-03 Tasks 2-3 | ✅ covered |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2 (phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5) + 17-02 Task 1 engine | ⚠️ covered; gate E2E verification broken (W5) |
| 集群派工驗證成功 | 17-03 Task 1 localhost E2E via machines.json + 17-02 Task 1 step 6 machine routing (D1: local E2E = verified scope, live VM = checkpoint) | ✅ covered |
| v3.0 版本發佈 | none in any plan — milestone/release workflow expected (I1) | ⚠️ INFO |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks (13.1×3, 13.2×3, 13.3×3) have concrete covering tasks. |
| 2. Task Completeness | ⚠️ partial | Files + steps + verify + acceptance present everywhere, but W1 (contradictory spawn specs) and W4 (invented HINT URLs) persist. |
| 3. Dependency Correctness | ✅ PASS | 17-01 → 17-02 → 17-03 acyclic; intra-plan ordering sound (17-01 T1→T2→T3; 17-02 T1→T2→T3; 17-03 1+2 parallel → 3 → 4). |
| 4. Key Links / Wiring | ✅ PASS | it-8 B1 resolved at engine-spec level (verified against real tree); residual wiring gap is verification-only (W5). |
| 5. Scope Sanity | ✅ PASS | 3 / 3(+optional) / 4 tasks; 17-03's 4 acknowledged as above-target but each small. |
| 6. Success-Criteria Traceability | ⚠️ partial | 3 of 4 criteria covered by named tasks; "≥5 範本" delivered by spec-correct engine (W5 = verification gap only); v3.0 release unassigned (I1). |
| 7. Locked Decision Compliance | ✅ PASS | D1 (scaffold + local E2E, live VM checkpoint) ✓; D2 (opt-in RUNTIME, no README default promotion) ✓; D3 (MODEL chain + `--yolo`) ✓; zero-dep (Node stdlib) ✓; additive manifest ✓; exit-code contract preserved ✓. I6 note: alert default-on vs RESEARCH D6 opt-in. |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria. SSH "dry-run / Phase 18+" = CONTEXT D1 locked waiver. 17-02 Task 2.5 "Optional" label = verification-only. |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `python3 -m json.tool`, regression suites, unit tests, stub tests present. W2: stub fixture can't reach dispatch. W3: test 3 pollutes live repo. W5: gate E2E broken + unwired. |
| 10. Fact-check load-bearing claims | ⚠️ partial | All cited gsd-dispatch.sh / finalize.sh / install.sh line refs re-verified accurate this iteration. W4: pre-check HINT cites invented install URLs contradicting the plan's own RESEARCH. |

## 4. Issues

### Blockers

None. it-8's B1 (gate semantics broken) is resolved: `check_file_exists_find_based` now runs `find <TARGET_DIR>/.planning/phases/<N>-* -type f -name '*-SUMMARY.md'` — `-type f` excludes the phase directory itself (no false positive), `-name '*-SUMMARY.md'` matches the full filename family (`11-SUMMARY.md`, `16-SUMMARY.md`, `2-SUMMARY.md`, `11-01-SUMMARY.md`…), and it is TARGET_DIR-anchored. Verified against real tree: completed phases 11/12/13 gate-pass, uncompleted phase 16 gate-blocks, expected_content (`**Status:**`) matches finalize's regex (:194).

### Warnings

**W1 — (carried, unresolved) 17-01 Task 1 session-capture mechanism is still self-contradictory (steps 5 vs 6)**
Step 5 prescribes `spawn('hermes', args, { stdio: ['inherit','pipe','pipe'] })` + stdout buffer + `session_id:` regex + `HERMES_SESSION_ID=` print. Step 6 prescribes `spawn('hermes', args, { detached:true, stdio:'inherit' })` for process-group cleanup. Two different spawn configs for the same child; `stdio:'inherit'` bypasses the pipe capture entirely. An executor following both literally gets either no session-id capture or no group kill — and the no-group-kill path means run_with_timeout's SIGTERM can't reach hermes, leaving the `| tee` pipe open and breaking the 0/124/125 exit-code contract. This chain feeds the load-bearing manifest field (`HERMES_SESSION_ID=` → `runtime_session_id`).
- dimension: Task Completeness / Key Links / Wiring
- affected_field: 17-01-PLAN.md Task 1 steps 5 and 6
- suggested_fix: collapse to one spawn: `{ detached:true, stdio:['ignore','pipe','inherit'] }`, buffer stdout in Node, regex `^session_id:\s*(\S+)`, print `HERMES_SESSION_ID=<id>` on process stdout, and register the SIGTERM/SIGINT process-group kill handler on that same child.

**W2 — (carried, unresolved) 17-02 Task 2.5 stub test 1 fixture is missing `.planning/ROADMAP.md` → gsd-dispatch.sh aborts pre-flight → test fails deterministically**
The fixture only creates `$FIXTURE_DIR/.planning/phases/17-fixture` + `git init`. gsd-dispatch.sh pre-flight requires `.planning/ROADMAP.md` (:586-591) and exits 1 with "✗ FAIL: 找不到 GSD 專案" before any manifest is written. Test 1 does `… || true` then greps for `"runtime": "hermes"` in the fixture's soldier-logs → no file → `return 1`. The established fixture convention (test-gsd-dispatch.sh:362-374) creates ROADMAP.md with a matching Phase section; this plan omits it.
- dimension: Verification Plan Quality
- affected_field: 17-02-PLAN.md Task 2.5 `test_hermes_manifest_fields`
- suggested_fix: write a `.planning/ROADMAP.md` into the fixture containing `### Phase 17: Fixture` (mirror test-gsd-dispatch.sh:362-374) before dispatching.

**W3 — (carried, unresolved) 17-02 Task 2.5 stub test 3 (`test_opencode_default`) still runs against the live repo, polluting the real audit trail**
Test 1 was moved to a TMPDIR fixture, but test 3 runs `MODE=execute ./scripts/gsd-dispatch.sh 17` from the repo root → writes real `.planning/soldier-logs/phase-17-*.log` + `*-manifest.json` (`finalized:false`). gsd-dispatch-finalize picks the closest unfinalized manifest, so a later finalize can consume this stub residue and corrupt the audit trail — exactly what the test-gsd-dispatch.sh fixture convention (:358+) exists to prevent.
- dimension: Verification Plan Quality / Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 2.5 `test_opencode_default`
- suggested_fix: run test 3 through the same `$FIXTURE_DIR` + `TARGET_DIR` isolation and grep the fixture's soldier-logs.

**W4 — (carried, unresolved) hermes.cjs pre-check HINT still cites invented install info that contradicts the plan's own RESEARCH**
17-01 Task 1 step 1 prints `https://github.com/n-gpt/hermes`, `brew install n-gpt/hermes/hermes`, `https://hermes.n-gpt.io/install.sh`. The plan's own 17-RESEARCH.md (verified reality, P1) says Hermes is **Nous Research Hermes Agent v0.20.6** (`hermes-agent.nousresearch.com`, CLI `~/.local/bin/hermes`). The snippet re-introduces the exact fictional-Hermes misinformation the research corrected, and it is still bash syntax inside a Node `.cjs`.
- dimension: Fact-check / Task Completeness
- affected_field: 17-01-PLAN.md Task 1 step 1
- suggested_fix: replace HINT with verified info from RESEARCH (Nous Research Hermes Agent, `hermes-agent.nousresearch.com`, `~/.local/bin/hermes`), and express the pre-check in Node (`spawnSync('hermes',['--version'])`) since the file is `.cjs`.

**W5 — (new) The gate E2E that is supposed to prove B1 is broken and unwired: `test_workflow_gate_real_phase` references a nonexistent file, an undefined flag, and is absent from the test suite**
The B1 fix's "E2E 驗證加強" (17-02 Task 1 step 3, lines 172-185) has three defects against the real tree:
1. Guard `[ -f ".planning/phases/11-dispatch-prompts-alignment/11-SUMMARY.md" ]` fails — **phase 11 has only `11-01-SUMMARY.md` + `11-02-SUMMARY.md`** (verified). The test returns 1 without ever exercising the gate.
2. It calls `node hermes.cjs workflow --check-gate "…" "**Status:**"` — `--check-gate` is **not defined anywhere** in the engine CLI spec (only `workflow <template> [--in] [--dry-run] [--phases]`).
3. It is **not in Task 3's test list** (test_interpolation / test_topo_sort / test_when_conditions / test_parallel_batch / test_workflow_state_json / machine-routing×3 / test_opencode_dispatch / test_runtime_env_passthrough) — so it would not run even if fixed.
Consequence: the plan's verification (`--dry-run` DAG parse + `python3 -m json.tool`) never evaluates a gate against a real phase dir; the one real-tree check that would is dead on arrival. The engine spec itself is correct, so this is a verification-coverage hole, not a deliverable defect.
- dimension: Verification Plan Quality / Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 1 step 3 (E2E 驗證加強) + Task 3 test list
- suggested_fix: drop the literal-file guard and the `--check-gate` flag — either (a) assert through the real engine: run `phase-chain.json`'s gate path against completed phase 12 and uncompleted phase 16 and assert gate-pass/gate-block from `workflow-state.json`, or (b) add the `--check-gate` flag to the engine CLI spec first, then make the test's path use a phase that actually has a SUMMARY (e.g. `12-SUMMARY.md`); and add the function to Task 3's test list.

### Info

**I1 — (carried) "v3.0 版本發佈" success criterion has no covering plan task.** Milestone/release workflow (gsd-complete-milestone / ship) expected to handle it; confirm it is not dropped.

**I2 — (carried) dry-run flag not unified.** 17-02 Task 1 驗證 still uses `WORKFLOW_DRY_RUN=1 node … --phases 11,12` (:257) while Task 2 uses `--dry-run`; the "統一" claim has not fully converged.

**I3 — (carried) `--prompt-file <(printf '%s' "$FULL_PROMPT")` process substitution deviates from RESEARCH D2's temp-file contract.** The `/dev/fd/N` pipe fd may not survive the node → hermes spawn boundary; safest to follow RESEARCH and write a temp file in bash first.

**I4 — (carried) pre-check exit 127 sits outside the 0/124/125 contract and RESEARCH P6's "exit 1".** Fail-fast with clear HINT, acceptable — document it in the exit-code contract note.

**I5 — (carried) 17-03 Task 3 says "finalize.py :129-142" and "原本只讀 manifest".** The code is the python heredoc inside `scripts/gsd-dispatch-finalize.sh` (:128-144), and finalize already reads the debug log for session id — pin the file name, drop the "only reads manifest" phrasing.

**I6 — (carried) Alert hook defaults ON (`HERMES_ALERT_ENABLED=1`) vs RESEARCH D6's opt-in (`HERMES_ALERT` set).** Every RUNTIME=hermes dispatch sends telegram by default. Confirm the default-on intent or switch to opt-in.

**I7 — (carried) Retirement grep misses `hermes execute --phase` at DISPATCH-COMPLETE-GUIDE.md:376.** 17-02 Task 3's greps cover `hermes task execute` / `hermes workflow create` / `hermes schedule` / `DISPATCH_BACKEND` but not the bare `hermes execute` form on :376, so it survives retirement.

**I8 — (carried) 17-01 Task 2 驗證 runs `RUNTIME=hermes MODE=execute ./scripts/gsd-dispatch.sh 17` live.** During wave 1a execution this dispatches phase 17's own (in-flight) plan again via real hermes, creating a duplicate run + cost. Consider the stub-based E2E (Task 2.5) as the gate and keep the live run manual.

**I9 — (new) install.sh `workflows/` block was added out-of-band (during revision), not via the plan.** install.sh:54-66 now copies `workflows/` (resolving it-8's W5 at source level), but 17-01 Task 3 and 17-03 Task 4 don't mention this step or verify it. Add it to the plan text + verification so the contract is traceable (and note the edit is currently uncommitted).

**I10 — (new) Bare `{{ padded }}` resolution is under-specified.** Templates 2 & 4 use `.planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md`, but the interpolation spec only documents indexed forms (`{{ padded[phases[0]] }}`, `{{ padded[step.phase] }}`). Document that bare `{{ padded }}` resolves to `padded[<current step's phase>]`.

**I11 — (new) 17-03 Task 2 presents two alert-hook schemes (方案 A: inside write_manifest_end vs 方案 B: both exit paths) without committing, and its "虛構命令已移除" grep targets `scripts/gsd-dispatch.sh` — the fictional CLI only ever lived in the docs, so a "no match" there is vacuous.** Commit to one scheme (A is preferred — runs even on liveness failure) and grep the guide docs (17-02 Task 3 already does this correctly).

## 5. Recommendation

**0 blocker(s) found — Plans verified. Ready to execute.** The single blocker from it-8 (B1 gate semantics) is resolved at engine-spec level and verified against the real tree. This is a closure iteration (9/3, past max) with the blocker count reduced to zero, so no further revision loop is required per revision-loop.md; the 5 warnings should be carried as executor guidance.

**Priority order for executor:**
1. **W1** — collapse 17-01 Task 1 steps 5/6 into one spawn spec (`detached:true` + stdout pipe + group-kill on signal); the no-group-kill variant would hang the `tee` pipe and break the exit-code contract.
2. **W5** — make the real-tree gate check actually run (fix the nonexistent `11-SUMMARY.md` guard, either define `--check-gate` or assert through workflow-state.json, and add it to Task 3's test list); otherwise the templates' gate semantics ship unverified.
3. **W2** — add `.planning/ROADMAP.md` with a Phase 17 section to the stub-test fixture (deterministic test failure otherwise).
4. **W3** — route `test_opencode_default` through the fixture too (audit-trail pollution).
5. **W4** — replace the HINT with the RESEARCH-verified Nous Research Hermes Agent install info.
Remaining items are INFO; I9 is effectively already done in install.sh — reflect it in the plan text.

## Issues

- dimension: Task Completeness / Key Links / Wiring
  severity: WARNING
  finding: 17-01 Task 1 step 5(stdio pipe 捕 session_id)與 step 6(detached + stdio:'inherit')給同一個 hermes child 兩份互相矛盾的 spawn 規格;照 step 6 會失去 stdout 捕獲,照 step 5 會失去 process-group 清理(超時 SIGTERM 無法殺 hermes,tee pipe 永不關閉,0/124/125 契約破裂)。
  affected_field: 17-01-PLAN.md Task 1 steps 5/6
  suggested_fix: 合併為單一 spawn: detached:true + stdout pipe + Node buffer + session_id regex + 印 HERMES_SESSION_ID,並在同一 child 上註冊 SIGTERM/SIGINT group-kill。
- dimension: Verification Plan Quality
  severity: WARNING
  finding: 17-02 Task 2.5 stub test 1 fixture 只有 .planning/phases/17-fixture + git init,沒有 .planning/ROADMAP.md —— gsd-dispatch.sh 在 :586-591 前置檢查直接 exit 1,不產生 manifest,test 1 必然失敗(對標慣例 test-gsd-dispatch.sh:362-374 有建 ROADMAP)。
  affected_field: 17-02-PLAN.md Task 2.5 test_hermes_manifest_fields
  suggested_fix: fixture 先寫 .planning/ROADMAP.md(含 `### Phase 17: Fixture`)再派工。
- dimension: Verification Plan Quality / Key Links / Wiring
  severity: WARNING
  finding: stub test 3 test_opencode_default 仍直接對 live repo 執行 MODE=execute ./scripts/gsd-dispatch.sh 17,產生真實 soldier-log + finalized:false manifest;後續 gsd-dispatch-finalize 可能誤消費污染審計軌跡。
  affected_field: 17-02-PLAN.md Task 2.5 test_opencode_default
  suggested_fix: 同 test 1 走 fixture + TARGET_DIR 隔離,grep fixture 的 soldier-logs。
- dimension: Fact-check / Task Completeness
  severity: WARNING
  finding: hermes.cjs pre-check HINT 仍引用未驗證的 n-gpt URLs(github.com/n-gpt/hermes、brew install n-gpt/hermes/hermes、hermes.n-gpt.io),與本 plan 自己的 17-RESEARCH 已驗證事實(Nous Research Hermes Agent v0.20.6、hermes-agent.nousresearch.com、~/.local/bin/hermes)直接矛盾;片段仍是 bash-in-Node。
  affected_field: 17-01-PLAN.md Task 1 step 1
  suggested_fix: HINT 改用 RESEARCH 已驗證的 Nous Research 資訊;pre-check 用 Node API(spawnSync('hermes',['--version']))。
- dimension: Verification Plan Quality / Key Links / Wiring
  severity: WARNING
  finding: B1 的「E2E 驗證加強」test_workflow_gate_real_phase 三處缺陷:guard 檢查的 .planning/phases/11-dispatch-prompts-alignment/11-SUMMARY.md 不存在(真實是 11-01/11-02-SUMMARY.md,測試必然提前 return 1);呼叫未定義的 --check-gate flag;且未列入 Task 3 測試清單 —— 引擎 spec 本身已正確,但真實樹 gate 行為實際上零自動驗證。
  affected_field: 17-02-PLAN.md Task 1 step 3(E2E 驗證加強)+ Task 3 test list
  suggested_fix: 去掉字面檔 guard 與 --check-gate;改經真實引擎執行 phase-chain gate(已完成 phase 12 → gate 過;未完成 phase 16 → gate 擋)並從 workflow-state.json 斷言;或先在 engine CLI spec 定義 --check-gate;並把測試加進 Task 3 清單。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task;疑似 milestone/release workflow 處理。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: dry-run 旗標未完全統一: 17-02 Task 1 驗證仍用 WORKFLOW_DRY_RUN=1 env(:257),Task 2 用 --dry-run。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為 --dry-run。
- dimension: Key Links / Wiring
  severity: INFO
  finding: --prompt-file <(...) process substitution 偏離 RESEARCH D2 temp-file 契約;/dev/fd pipe 未必跨 node→hermes spawn 邊界存活。
  affected_field: 17-01-PLAN.md Task 2 run_soldier
  suggested_fix: 依 RESEARCH 先寫 temp 檔再傳 --prompt-file。
- dimension: Locked Decision Compliance
  severity: INFO
  finding: pre-check exit 127 不在 0/124/125 契約內且與 RESEARCH P6 的 exit 1 不同(fail-fast 可接受)。
  affected_field: 17-01-PLAN.md Task 1 step 1
  suggested_fix: 文件化新 exit code 或改 exit 1。
- dimension: Fact-check
  severity: INFO
  finding: 17-03 Task 3 稱 finalize.py :129-142 與「原本只讀 manifest」;實際是 gsd-dispatch-finalize.sh 內嵌 python(:128-144)且已會讀 debug log。
  affected_field: 17-03-PLAN.md Task 3
  suggested_fix: 指對檔案與行號,修正描述。
- dimension: Locked Decision Compliance
  severity: INFO
  finding: alert hook 預設啟用(HERMES_ALERT_ENABLED=1)與 RESEARCH D6 opt-in(需 HERMES_ALERT set)不同;每次 hermes 派工都發 telegram。
  affected_field: 17-03-PLAN.md Task 2
  suggested_fix: 確認 default-on 意圖或改 opt-in。
- dimension: Requirement Coverage
  severity: INFO
  finding: 退休 grep 漏 DISPATCH-COMPLETE-GUIDE.md:376 的 `hermes execute --phase`(只蓋 task execute/workflow create/schedule/DISPATCH_BACKEND),該行會存活。
  affected_field: 17-02-PLAN.md Task 3 step 3
  suggested_fix: 退休清單與 grep 加 `hermes execute`。
- dimension: Verification Plan Quality
  severity: INFO
  finding: 17-01 Task 2 驗證以 RUNTIME=hermes MODE=execute 對 phase 17 真派工,會在 phase 執行中再次派工自己(重複 run + 成本)。
  affected_field: 17-01-PLAN.md Task 2 驗證
  suggested_fix: 以 stub E2E(Task 2.5)為 gate,live run 改人工。
- dimension: Key Links / Wiring
  severity: INFO
  finding: install.sh workflows/ 複製區塊(:54-66)已存在於 source(解掉 it-8 W5),但非經由任何 plan task,plan 文字與驗證皆未引用;且該編輯目前 uncommitted。
  affected_field: 17-01-PLAN.md Task 3 / 17-03-PLAN.md Task 4
  suggested_fix: 把 workflows/ 安裝步驟寫進 plan 並納入驗證。
- dimension: Task Completeness
  severity: INFO
  finding: 裸 `{{ padded }}` 解析未定義(範本 2/4 使用 .planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md,但插值 spec 只文件化 indexed 形態)。
  affected_field: 17-02-PLAN.md Task 1 step 1
  suggested_fix: 文件化裸 {{ padded }} = padded[目前 step 的 phase]。
- dimension: Task Completeness
  severity: INFO
  finding: 17-03 Task 2 提供兩個 alert 方案(方案 A/B)未定案;且「虛構命令已移除」grep 指向 scripts/gsd-dispatch.sh —— 虛構 CLI 只在文件裡,對 gsd-dispatch.sh 做 no-match 是空驗證。
  affected_field: 17-03-PLAN.md Task 2
  suggested_fix: 定案方案 A(在 write_manifest_end 內,liveness 失敗也執行);虛構命令 grep 改對指南文件(17-02 Task 3 已正確)。