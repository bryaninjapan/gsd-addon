---
status: verification_passed
blockers: 0
warnings: 4
info: 8
iteration: 6
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core + RUNTIME + manifest), `17-02-PLAN.md` (Wave 1b, JSON DAG engine + ≥5 templates + stub test), `17-03-PLAN.md` (Wave 1c, machines.json + alert hook + finalize)
**Status**: **VERIFICATION PASSED — 0 blocker(s), 4 warning(s), 8 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-676, tasks 13.1-13.3, success criteria), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10), PROJECT.md (zero-dependency lock :127, opencode-first), and live source re-verified this iteration: `scripts/gsd-dispatch.sh` (905 lines — :64-120 run_with_timeout, :131-171 _idle_watch, :200 DEFAULT_MODEL, :213-220 VARIANT, :247 RUNTIME_DIR, :462-478 extract_session_id, :480-521 write_manifest_start, :497-512 manifest dict, :525-567 write_manifest_end, :554 opencode_session_id, :605-625 DRY_RUN, :682-698 inline dispatch, :700-706 error mapping, :714-729 liveness, :721 0-byte exit path, :779-846 artifact discovery, :900-905 final exit), `scripts/gsd-dispatch-finalize.sh` (269 lines — session extraction :128-144, :137-138 opencode regex, :194 Status regex, dispatch_obj :220-241), `install.sh` (chmod `*.sh` :48, wrapper pattern :190-210), `tests/test-gsd-dispatch.sh` (stub-opencode E2E :358-435), `tests/test-gsd-dispatch-finalize.sh` (213 lines), `SCHEDULE-WAKEUP-GUIDE.md` (:264-295 fictional CLI confirmed), `dispatch/DISPATCH-COMPLETE-GUIDE.md` (:372-378 fictional CLI, :386-393 DISPATCH_BACKEND). Environment confirmed: `scripts/dispatch/` + `workflows/` + `~/.config/gsd-addon/` do not exist yet (planned new artifacts), `hermes v0.21.0` on PATH, `node v22.22.2`, `jq 1.7.1`, `~/.ssh/oracle_instance_key.pem` (mode 600) present, `oracle-mcp-tunnel` in `~/.ssh/config`.

Plans were revised after iteration 5 (mtime 18:42-18:43 > check 18:38). The revision resolved all 6 it-5 warnings: W1 (child-cleanup now specified in 17-01 Task 1 step 6), W2 (stub-hermes test added as 17-02 Task 2.5), W3 (machines.json fallback spec), W4 (`padded` redefined as phase→padded mapping, env-PHASE source removed), W5 (failure-recovery `depends_on` + `expect_content: "**Status:**"` matching real SUMMARY format), W6 (run_dispatch uses `${PROJECT_DIR}/scripts/gsd-dispatch.sh`). Also fixed: I4 (python3 over jq), I5 (--phases CLI contract), I7 (alert hook inside write_manifest_end), I8 (sentinel note), I11 (mock-success hedge removed). This iteration found 4 warnings (1 carried-with-gap + 3 new) and 8 info items; none blocks the phase goal.

---

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH.md capability matrix (R1, chat/cron/kanban/peer/send, no invented DSL); 17-02 Task 3 retires fictional CLI from SCHEDULE-WAKEUP-GUIDE.md:264-295 | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (`dispatch` subcommand) + 17-02 Task 1 (`workflow` subcommand) | ✅ covered |
| 13.1 支持複雜工作流（條件、平行、重試） | 17-02 Task 1: `when` (file_exists/file_not_exists/exit_code_last_step) + `retry{max,backoff_ms}` + `parallel` (Promise.allSettled) | ✅ covered |
| 13.2 phase 工作流範本（phase 1→2→3） | 17-02 Task 2 `phase-chain.json` | ✅ covered |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` (depends_on + `**Status:**` format fixed) | ✅ covered |
| 13.2 成本優化工作流（凌晨派工） | 17-02 Task 2 `cost-optimized-night.json` (cron = external `hermes cron create`, documented) | ✅ covered |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation + local cluster E2E; machine routing in 17-02 Task 1 step 6 (per CONTEXT D1 scaffold) | ✅ covered |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` (per-step status/duration/exit_code/session_id/machine) + 17-01 manifest `runtime`/`runtime_session_id` + 17-03 Task 3 finalize | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook (success + failure) inside write_manifest_end | ✅ covered |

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
| 2. Task Completeness | ✅ PASS | Every task has files + steps + verify + acceptance. All it-5 gaps (stub test, child cleanup, padded source) now addressed in task steps. |
| 3. Dependency Correctness | ⚠️ partial | 17-01 → 17-02 → 17-03 acyclic, ordered. W3: engine's `run_dispatch` cites `${PROJECT_DIR}` with no defined source inside the Node process (workflow subcommand is invoked directly via `node`, not through gsd-dispatch.sh). machines.json fallback now specified (W3-fixed). |
| 4. Key Links / Wiring | ⚠️ partial | Session grep reads `$temp_log`/`$LOG_FILE`; manifest env-prefix `os.environ.get()`; verify-gate inline `{{ padded }}`; finalize prefers `runtime_session_id`. W2: 17-03 python ssh-key snippet has NameError/TypeError defects. W4: `{{ padded }}` bare form used in templates but helper def only lists indexed forms (soft). |
| 5. Scope Sanity | ✅ PASS | 3/3/(3+optional)/4 tasks. 17-03 acknowledges its 4-task count exceeds the 2-3 target; each task is small. |
| 6. Success-Criteria Traceability | ✅ PASS | 3 of 4 criteria covered by named tasks; v3.0 release = milestone workflow (I1). |
| 7. Locked Decision Compliance | ✅ PASS | D1 (scaffold + local E2E, live VM checkpoint) honored in 17-03; D2 (opt-in RUNTIME, no default promotion, `.cjs` silent in install.sh) honored in 17-01 Task 3; D3 (MODEL chain unchanged + `--yolo`) honored in 17-01 Task 1 step 3. Deferred items (real VM, public docs, OTLP, kanban UX) not implemented. Zero-dependency: Node stdlib only. Manifest change additive (`runtime` default `opencode`). Exit-code contract preserved in plan text (see W4 for timeout-path risk). |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria. 17-02 Task 2.5 marked "Optional" (verification-only; live E2E remains in 17-01) — mild hedge, INFO. SSH scaffold "dry-run" + live-VM "Phase 18+" is the CONTEXT D1 locked waiver. |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `python3 -m json.tool`, live dispatch E2E, real workflow run, and both regression suites present. W1: stub-hermes test 3 (`test_opencode_default`) is broken as written (missing MODE=; would trigger a live opencode agent if MODE were set). No TS/build step required (bash + Node `.cjs`). |
| 10. Fact-check load-bearing claims | ✅ PASS | All cited line refs re-verified against real files this iteration (list in header). New claims this revision: finalize.py:194 `**Status:**` regex ✓, :128-144 session extraction ✓, :220-241 dispatch_obj ✓, test-gsd-dispatch.sh:358-435 stub pattern ✓, install.sh:48 chmod ✓. I7: RESEARCH says Hermes v0.20.6 but live install is v0.21.0 (non-load-bearing). |

## 4. Issues

### Blockers

None. Trajectory: it-1 (8) → it-2 (2) → it-3 (1) → it-4 (0) → it-5 (0) → it-6 (0). All 6 it-5 warnings were resolved by the post-it-5 revision; this iteration (6, past max 3) confirms 0 blockers. 4 warnings remain (1 carried-with-gap, 3 new) — none prevents the phase goal, each has a one-line fix for the executor.

### Warnings

**W1 — (new) `test_opencode_default` in 17-02 Task 2.5 is broken as written: no `MODE=`, and it would invoke the live `opencode` binary**
```bash
test_opencode_default() { ./scripts/gsd-dispatch.sh 17; ... }
```
PATH only stubs `hermes`. (a) gsd-dispatch.sh rejects unset MODE on actual dispatch (ADR-0003, DISPATCH_RC path `MODE 必須明確設定`) → the command exits non-zero, no manifest written → grep finds nothing → test 3 fails deterministically. (b) If an executor "fixes" it by adding `MODE=execute`, the test then triggers a REAL opencode agent run (live dispatch of phase 17, cost + side effects + possible long run), because `opencode` is not stubbed. test-gsd-dispatch.sh:358-435 stubs opencode precisely to avoid this.
- dimension: Verification Plan Quality
- affected_field: 17-02-PLAN.md Task 2.5 `test_opencode_default`
- suggested_fix: add `MODE=execute` AND stub `opencode` in the same `/tmp/gsd-addon-test-stubs` dir (echo marker + exit 0, mirroring test-gsd-dispatch.sh), or drop test 3 entirely (opencode regression is already covered by `tests/test-gsd-dispatch.sh`).

**W2 — (new) 17-03 Task 1 step 3 ssh-key python snippet crashes as written: `os`/`sys` not imported, `MACHINES_JSON` not exported**
```python
python3 << 'EOPYTHON'
import json
machines_file = os.environ.get('MACHINES_JSON')   # NameError: os (also env not set)
... sys.exit(1)                                    # NameError: sys
EOPYTHON
```
Only `import json` is shown; `os.environ` → NameError, `sys.exit` → NameError. `MACHINES_JSON` is a bash var not exported into the heredoc env → `os.environ.get('MACHINES_JSON')` returns None → `open(None)` → TypeError. An executor copying this verbatim gets a crash on the Task 1 verification.
- dimension: Key Links / Wiring / Fact-check
- affected_field: 17-03-PLAN.md Task 1 step 3
- suggested_fix: `import os, sys` and pass the path via env prefix `MACHINES_JSON="$MACHINES_JSON" python3 << 'EOPYTHON'` (or a positional `$1`); keep the `os.chmod(0o600)` but guard it with a try/except (it may raise on non-regular files).

**W3 — (new) engine `run_dispatch` cites `${PROJECT_DIR}` but the Node workflow subcommand has no defined source for it or `TARGET_DIR`**
17-02 Task 1 step 3 contract: `run_dispatch = shell(f"RUNTIME=hermes ... ${{PROJECT_DIR}}/scripts/gsd-dispatch.sh {step.phase}")`. The `workflow` subcommand is invoked directly (`node scripts/dispatch/hermes.cjs workflow ... --in .`), NOT through gsd-dispatch.sh, so `PROJECT_DIR` is not in the environment; `${PROJECT_DIR}` would interpolate to a literal/empty string → the dispatch step shell-outs to an unresolvable path (exit 127) and the E2E's "partial 失敗記錄正確" pass-bar could mask it. `TARGET_DIR` also has no specified Node-side source (presumably the `--in` value).
- dimension: Dependency Correctness / Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 1 step 3
- suggested_fix: spec one line: hermes.cjs derives `PROJECT_DIR = path.resolve(__dirname, '../..')` (and thus `scripts/gsd-dispatch.sh`) internally; `TARGET_DIR` = resolved `--in` value; keep the E2E pass-bar as "dispatch step exit_code==0 AND workflow-state.json has a real session_id".

**W4 — (carried it-5, mechanism now present but stdio-inherit gap remains) child-cleanup: `stdio:'inherit'` + 100 ms exit can still hold the stdout pipe open**
17-01 Task 1 step 6 now specifies SIGTERM/SIGINT handlers (`child.kill('SIGTERM')` + `setTimeout(() => process.exit(143), 100)`). With `spawn('hermes', args, { stdio: 'inherit' })` the hermes grandchild inherits node's stdout (the outer `| tee "$LOG_FILE"` pipe). `run_with_timeout` TERMs `node` only (:64-120 `kill -TERM $cmd_pid`). If hermes does not die within 100 ms, node exits but the orphaned child still holds the pipe fd → `tee` never sees EOF → the pipeline (`|| DISPATCH_RC=$?`) does not return → the CONTEXT-locked 0/124/125 contract is at risk on the timeout/idle path (worst case until `--run-budget 3600` expires). The plan's own verification row asserts "stdout pipe 不 hang" but the shown mechanism (option A) doesn't guarantee it.
- dimension: Dependency Correctness / Locked Decision Compliance
- affected_field: 17-01-PLAN.md Task 1 step 6
- suggested_fix: prefer the plan's option B — `spawn(..., { detached: true, stdio: 'inherit' })` + `process.kill(-child.pid, 'SIGTERM')` (process-group kill), and `child.on('close', ...)` before exiting; or route child stdio through a Node passthrough stream and `.destroy()`/end it in the signal handler so the pipe closes on node exit regardless of the grandchild.

### Info

**I1 — (carried) "v3.0 版本發佈" success criterion has no covering plan task.** Milestone/release workflow (gsd-complete-milestone / ship) is expected to handle it; confirm it isn't dropped.

**I2 — (carried, partial fix) dry-run flag not fully unified.** 17-02 Task 2 驗證 now uses `--dry-run`, but Task 1 驗證 still uses `WORKFLOW_DRY_RUN=1 node … --phases 11,12`; the "統一" claim hasn't fully converged.

**I3 — (carried, partial fix) 17-01 Task 1 steps 3-5 still present bash syntax (tee/grep) inside the Node `.cjs`.** The Node-translation note (I9) was added to 17-02 Task 1 step 3 but not to 17-01 Task 1's dispatch subcommand (only a code comment hints "或在 Node 中直接解析"). Add the same one-line child_process guidance there.

**I4 — (new) `hermes.cjs dispatch` passes the prompt as `-q "$(cat prompt-file)"` instead of hermes' `--query-file`.** RESEARCH D2 deliberately chose `--query-file` for the safe-arbitrary-text contract; the `-q` argv double-hop works but deviates and risks argv-length/escaping edge cases. Prefer `--query-file <tmpfile>` in the spawned args array.

**I5 — (new) 17-01 Task 1 has two numbered "6." steps** (child-cleanup and exit-code propagation). Cosmetic numbering duplicate; renumber.

**I6 — (new) 17-01 Task 2 step 4 manifest snippet string-interpolates `$OPENCODE_SESSION_ID` into a double-quoted `python3 -c` block**, whereas the existing code and the plan's own RUNTIME/RUNTIME_SESSION_ID pass via env. ses_ ids are safe characters, so it works, but follow the env-var pattern for consistency (avoids quoting bugs if a future runtime emits a quote).

**I7 — (new) RESEARCH.md records Hermes v0.20.6, live install is v0.21.0 (2026.8.31).** Non-load-bearing (plans depend on CLI primitives, not the version number), but the research's "verified" version is stale.

**I8 — (new) `{{ padded }}` bare form in failure-recovery/verify-gate vs. indexed-only helper definition.** The W7 note ("插值引擎在 step.file 層級處理 {{ padded }}") covers bare usage, but Task 1 step 1's helper definition lists only `{{ padded[phases[0]] }}` / `{{ padded[step.phase] }}`. State the bare-form rule in the helper definition to avoid `[object Object]` paths in step.file interpolation.

## 5. Recommendation

**Plans verified — ready to execute.** Closure iteration (6/3, past max — the revision loop closes). 0 blockers across all dimensions; every ROADMAP task, every success criterion, and every CONTEXT locked decision (D1/D2/D3) has concrete covering work; all load-bearing file:line claims re-verified against real source this iteration. The post-it-5 revision resolved all 6 prior warnings. **Before/during execution, in priority order:** (1) **W1** — fix `test_opencode_default` (add `MODE=execute` + stub opencode, or drop it) so the suite can't trigger a live agent run and doesn't fail deterministically; (2) **W4** — use process-group kill (detached) in hermes.cjs so the timeout/idle path can't hang the pipe (highest runtime risk to the locked exit-code contract); (3) **W3** — pin PROJECT_DIR/TARGET_DIR sources inside the Node engine; (4) **W2** — fix the python heredoc (imports + env pass). All remaining items are INFO.

## Issues

- dimension: Verification Plan Quality
  severity: WARNING
  finding: 17-02 Task 2.5 test_opencode_default 未設 MODE=execute(ADR-0003 擋下、測試必失敗), 且 PATH 只 stub hermes 未 stub opencode——補 MODE 後會觸發真實 opencode agent 派工(成本/副作用)。
  affected_field: 17-02-PLAN.md Task 2.5
  suggested_fix: 加 MODE=execute 並於同 PATH stub opencode(對標 test-gsd-dispatch.sh:358-435), 或刪除 test 3。
- dimension: Key Links / Wiring / Fact-check
  severity: WARNING
  finding: 17-03 Task 1 step 3 python heredoc 片段未 import os/sys(NameError), MACHINES_JSON 未 export(open(None) TypeError)——照抄即崩。
  affected_field: 17-03-PLAN.md Task 1 step 3
  suggested_fix: import os, sys; MACHINES_JSON="$MACHINES_JSON" python3 << 'EOPYTHON'; os.chmod 加 try/except。
- dimension: Dependency Correctness / Key Links / Wiring
  severity: WARNING
  finding: engine run_dispatch 契約用 ${PROJECT_DIR}, 但 workflow 子命令由 node 直接呼叫, PROJECT_DIR/TARGET_DIR 在 Node 側來源未定義——dispatch step 可能 shell-out 到不存在路徑(127), E2E「partial 記錄正確」可蒙混。
  affected_field: 17-02-PLAN.md Task 1 step 3
  suggested_fix: hermes.cjs 內部 path.resolve(__dirname,'../..') 推導 PROJECT_DIR; TARGET_DIR=--in 值; E2E pass 條件改為 dispatch step exit_code==0 + 真實 session_id。
- dimension: Dependency Correctness / Locked Decision Compliance
  severity: WARNING
  finding: 17-01 Task 1 step 6 child-cleanup 機制(stdio:'inherit' + 100ms exit)在 hermes 子行程未及時死亡時, 孤兒 process 仍持有 stdout pipe fd → tee 不 EOF → 0/124/125 契約在 timeout/idle 路徑有風險。
  affected_field: 17-01-PLAN.md Task 1 step 6
  suggested_fix: 用方案 B——spawn(..., {detached:true}) + process.kill(-child.pid) process group, 或 stdio 走 Node stream 於 signal handler destroy/end。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task; 疑似由 milestone/release workflow 處理。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: dry-run 旗標未完全統一: 17-02 Task 1 驗證仍用 WORKFLOW_DRY_RUN=1 env, Task 2 用 --dry-run flag。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為 --dry-run。
- dimension: Task Completeness
  severity: INFO
  finding: 17-01 Task 1 steps 3-5 仍以 bash 語法(tee/grep)呈現於 Node .cjs; Node 翻譯註記只覆蓋 17-02 workflow 子命令。
  affected_field: 17-01-PLAN.md Task 1 steps 3-5
  suggested_fix: 補一行 child_process 執行/stdio 透傳指引。
- dimension: Key Links / Wiring
  severity: INFO
  finding: hermes.cjs dispatch 用 -q "$(cat prompt-file)" 而非 RESEARCH D2 鎖定的 --query-file 安全契約。
  affected_field: 17-01-PLAN.md Task 1 step 3
  suggested_fix: 改用 --query-file <tmpfile>。
- dimension: Task Completeness
  severity: INFO
  finding: 17-01 Task 1 有兩個編號「6.」步驟(子行程清理 + exit code propagation)。
  affected_field: 17-01-PLAN.md Task 1
  suggested_fix: 重新編號。
- dimension: Fact-check
  severity: INFO
  finding: 17-01 Task 2 step 4 manifest 片段字串插值 $OPENCODE_SESSION_ID 進 python -c, 與現碼 env-var 風格不一致(現值安全, 純一致性)。
  affected_field: 17-01-PLAN.md Task 2 step 4
  suggested_fix: 改用 SESSION_ID="$OPENCODE_SESSION_ID" env 傳遞。
- dimension: Fact-check
  severity: INFO
  finding: RESEARCH 記錄 Hermes v0.20.6, 實際安裝 v0.21.0 (2026.8.31)。非 load-bearing。
  affected_field: 17-RESEARCH.md
  suggested_fix: 更新版本號或標注評估時點。
- dimension: Key Links / Wiring
  severity: INFO
  finding: failure-recovery/verify-gate 用 bare {{ padded }}(step.file 層級), 但 Task 1 step 1 helper 定義只列 indexed 形式; W7 註記已涵蓋 bare 解析。
  affected_field: 17-02-PLAN.md Task 1 step 1
  suggested_fix: 於 helper 定義處明示 bare {{ padded }} 於 step 內解析為該 step 的 phase。