---
status: issues_found
blockers: 1
warnings: 5
info: 6
iteration: 7
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core + RUNTIME + manifest), `17-02-PLAN.md` (Wave 1b, JSON DAG engine + ≥5 templates + stub test), `17-03-PLAN.md` (Wave 1c, machines.json + alert hook + finalize)
**Status**: **ISSUES FOUND — 1 blocker(s), 5 warning(s), 6 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-676, tasks 13.1-13.3, success criteria), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10), PROJECT.md (zero-dependency lock :127, opencode-first), and live source re-verified this iteration: `scripts/gsd-dispatch.sh` (905 lines — run_with_timeout :64-120, _idle_watch :131-171, DEFAULT_MODEL :200, VARIANT :213-220, PROJECT_DIR :244, RUNTIME_DIR :246-247, MODE gate :281+, extract_session_id :462-478, write_manifest_start :480-521, write_manifest_end :525-567, opencode_session_id :554, DRY_RUN :605-625, dispatch pipeline :682-698, error mapping :700-706, liveness :714-729, 0-byte path :721, artifact discovery :779-846, final exit :900-905), `scripts/gsd-dispatch-finalize.sh` (269 lines — session extraction :128-144, opencode regex :137-138, Status regex :194, dispatch_obj :220-241), `install.sh` (dispatch copy :32-38, scripts copy :44-52, chmod :48, wrapper pattern :160-205), `tests/test-gsd-dispatch.sh` (stub E2E :358+), SCHEDULE-WAKEUP-GUIDE.md (fictional CLI :274/:279/:285/:291), dispatch/DISPATCH-COMPLETE-GUIDE.md (fictional CLI :377), dispatch/README.md (:155 runtime matrix).

**NEW this iteration (plans revised 19:05-19:06, after it-6 19:03)**: the 4 it-6 warnings are all resolved — W1 (stub `opencode` + `MODE=execute` added to test 3), W2 (python heredoc now `import os, sys` + env pass), W3 (PROJECT_DIR/TARGET_DIR derived in Node), W4 (child-cleanup now uses `detached:true` + process-group kill). This iteration found **1 BLOCKER** (template gate paths point at non-existent directories — real phase dirs carry slugs) and 5 new warnings + 6 info; none of the 4 it-6 warnings recurred.

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH.md capability matrix (R1, chat/cron/kanban/peer/send, no invented DSL); 17-02 Task 3 retires fictional CLI from SCHEDULE-WAKEUP-GUIDE.md | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (`dispatch` subcommand) + 17-02 Task 1 (`workflow` subcommand) | ✅ covered |
| 13.1 支持複雜工作流（條件、平行、重試） | 17-02 Task 1: `when` + `retry{max,backoff_ms}` + `parallel` (Promise.allSettled) | ✅ covered |
| 13.2 phase 工作流範本（phase 1→2→3 自動化） | 17-02 Task 2 `phase-chain.json` | ⚠️ covered, gate path broken (B1) |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` | ⚠️ covered, gate path broken (B1) |
| 13.2 成本優化工作流（凌晨派工） | 17-02 Task 2 `cost-optimized-night.json` (cron = external `hermes cron create`) | ✅ covered |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation + local cluster E2E; machine routing in 17-02 Task 1 step 6 (per CONTEXT D1 scaffold) | ✅ covered |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` + 17-01 manifest `runtime`/`runtime_session_id` + 17-03 Task 3 finalize | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook (success + failure) inside write_manifest_end | ✅ covered |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3 + 17-02 Tasks 1-3 + 17-03 Tasks 2-3 | ✅ covered |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2: phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5 | ⚠️ files created but 3 of 5 are functionally broken (B1) |
| 集群派工驗證成功 | 17-03 Task 1 localhost E2E routed via machines.json registry (17-02 Task 1 step 6); per CONTEXT D1, local E2E = verified scope, live VM = human checkpoint | ✅ covered |
| v3.0 版本發佈 | none — milestone/release workflow (gsd-complete-milestone / ship) I1 | ⚠️ INFO, not a plan task |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks (13.1×3, 13.2×3, 13.3×3) have concrete covering tasks. |
| 2. Task Completeness | ✅ PASS | Every task has files + steps + verify + acceptance. All it-6 gaps resolved. |
| 3. Dependency Correctness | ✅ PASS | 17-01 → 17-02 → 17-03 acyclic and ordered. PROJECT_DIR/TARGET_DIR now derived in Node (W3-fixed); machines.json fallback spec'd. |
| 4. Key Links / Wiring | ❌ **FAIL** | **B1**: template `file_exists`/`check_file` gates point at `.planning/phases/<N>/<N>-SUMMARY.md` which does not exist (real dirs are `<N>-<slug>/`). Templates cannot function; invisible to plan verification. |
| 5. Scope Sanity | ✅ PASS | 3 / 4(+optional) / 4 tasks; 17-02/17-03 acknowledge counts slightly above the 2-3 target, each task small. |
| 6. Success-Criteria Traceability | ⚠️ partial | 3 of 4 criteria covered by named tasks; "≥5 範本" delivered but cosmetically (B1). v3.0 release = milestone workflow (I1). |
| 7. Locked Decision Compliance | ✅ PASS | D1 (scaffold + local E2E, live VM checkpoint) ✓; D2 (opt-in RUNTIME, `.cjs` silent) ✓; D3 (MODEL chain + `--yolo`) ✓; zero-dep (Node stdlib); additive manifest; exit-code contract preserved (child-cleanup via process-group kill). |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria. 17-02 Task 2.5 "Optional" label = verification-only (live E2E in 17-01) — mild, INFO. SSH "dry-run" + "Phase 18+" is the CONTEXT D1 locked waiver. |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `python3 -m json.tool`, live dispatch E2E, regression suites present. W2 (grep string mismatch) + W3 (live-repo test pollution) + B1 is invisible to dry-run verification. |
| 10. Fact-check load-bearing claims | ⚠️ partial | All cited line refs re-verified accurate. B1: template paths vs real dir structure (new). W4: invented HINT URL. All other claims (install.sh:48, finalize:128-144/:194/:220-241, stub pattern :358+, guide fictional CLI) verified. |

## 4. Issues

### Blockers

**B1 — (NEW, critical) Workflow-template `when.file_exists` / `check_file` gate paths point at non-existent directories: real phase dirs carry slugs and SUMMARY filenames vary**
17-02 Task 2 templates gate on literal paths built from zero-padded phase numbers:
- `phase-chain.json` step 2: `"when": {"file_exists": ".planning/phases/{{ padded[phases[0]] }}/{{ padded[phases[0]] }}-SUMMARY.md"}`
- `failure-recovery.json`: `"file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md"` (+ `when.file_not_exists` same path)
- `verify-gate.json`: `"file": ".planning/phases/{{ padded }}/{{ padded }}-VERIFICATION.md"`

Verified real tree (`find .planning/phases -name '*-SUMMARY.md'`): dirs are `<N>-<slug>/` (e.g. `11-dispatch-prompts-alignment/`, `16-opencode-codex-runtime-expansion/`), SUMMARY files are `<N>-SUMMARY.md` **or** `<N>-<MM>-SUMMARY.md` (e.g. `11-01-SUMMARY.md`, `11-02-SUMMARY.md`; no plain `11-SUMMARY.md`) **or** unpadded (`2-SUMMARY.md`, `9-SUMMARY.md`). So `.planning/phases/11/11-SUMMARY.md` and `.planning/phases/16/16-SUMMARY.md` never exist.

Consequences: `phase-chain.json` can't automate phase N→N+1 (gate always false → next phase skipped); `failure-recovery.json` retries even on success and misses real failures (wrong `file_not_exists` always true); `verify-gate.json` never sends gate-pass. The plan's own verification (`python3 -m json.tool` + `--dry-run` DAG parse) never evaluates gates against the real tree, so execution would "pass" while the ROADMAP 13.2 deliverable (phase 1→2→3 自動化) and 2 of the 5 required templates are functionally dead.
- dimension: Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 1 step 5 (file_exists/check_file semantics) + Task 2 templates 1/2/4
- suggested_fix: make `check_file`/`file_exists` phase-number-aware via `find` (mirror gsd-dispatch.sh:781 `find ".planning/phases" -path "*<phase>*" -name '*-SUMMARY.md'`), and change templates to gate on the phase number (tolerant of `-MM-` suffix), e.g. `file_exists: { phase: "{{ phase }}", name: "SUMMARY.md" }`. Add an E2E assertion that runs phase-chain/failure-recovery against a real phase dir (e.g. 11) and asserts the gate passes correctly.

### Warnings

**W1 — (new) 17-01 Task 1 steps 3/5 (bash `| tee "$temp_log"` + `grep "^session_id:" "$temp_log"`) contradict step 6 (Node `spawn(..., {stdio:'inherit'})` — there is no `$temp_log` at runtime)**
The session-id capture chain is load-bearing for the manifest field (`HERMES_SESSION_ID=` → `runtime_session_id`). As written, an executor copying step 3 verbatim writes a bash pipeline inside a `.cjs`; step 6's `stdio:'inherit'` bypasses the temp log entirely. The plan's inline comment ("或在 Node 中直接從 hermes chat 的 stdout 解析") hints at the right mechanism but the three steps remain contradictory.
- dimension: Task Completeness / Key Links / Wiring
- affected_field: 17-01-PLAN.md Task 1 steps 3, 5, 6
- suggested_fix: collapse to one mechanism: `spawn('hermes', args, {detached:true, stdio:['ignore','pipe','inherit']})`, buffer `child.stdout` in Node, regex `^session_id:\s*(\S+)`, print `HERMES_SESSION_ID=<id>` on process stdout, then run the process-group kill handler on SIGTERM/SIGINT.

**W2 — (new) `test_runtime_validation` greps English "must be opencode or hermes" but 17-01's RUNTIME error message is Chinese ("✗ RUNTIME 必須是 opencode 或 hermes") → deterministic test failure**
17-02 Task 2.5 test 2: `RUNTIME=invalid ./scripts/gsd-dispatch.sh 17 2>&1 | grep -q "must be opencode or hermes"`. The plan's own validation message (17-01 Task 2 step 1) contains no ASCII "must be". grep never matches → test 2 fails deterministically.
- dimension: Verification Plan Quality
- affected_field: 17-02-PLAN.md Task 2.5 `test_runtime_validation`
- suggested_fix: grep the actual message, e.g. `grep -q "必須是 opencode 或 hermes"` (or assert `exit 1` only and drop the message grep).

**W3 — (new) 17-02 Task 2.5 stub tests run against the live repo, polluting soldier-logs with an unfinalized manifest that a later `gsd-dispatch-finalize` can consume**
`test_hermes_manifest_fields` / `test_opencode_default` invoke `./scripts/gsd-dispatch.sh 17` from the repo root → TARGET_DIR = repo root → write real `.planning/soldier-logs/phase-17-*.log` + `*-manifest.json` (status completed/failed, `finalized:false`). The established convention (test-gsd-dispatch.sh:358+) isolates tests in TMPDIR + `git init` fixtures precisely to avoid this; finalize picks the "closest unfinalized manifest" (:91) so a leftover stub manifest can be finalized by accident later, corrupting the audit trail.
- dimension: Verification Plan Quality / Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 2.5
- suggested_fix: run the stub dispatch with `TARGET_DIR=<mktemp fixture with .planning/ROADMAP.md>` (mirror test-gsd-dispatch.sh fixture setup) instead of the live repo; grep the fixture's soldier-logs.

**W4 — (new) hermes.cjs pre-check HINT cites invented `https://hermes-ai.com` + `brew install hermes` — re-introduces the exact fictional-Hermes misinformation the research corrected**
Real Hermes is Nous Research Hermes Agent (`~/.local/bin/hermes`, `hermes-agent.nousresearch.com`); the plan's step-1 snippet would print a wrong URL + wrong install path to users. Also the snippet is bash syntax inside a Node `.cjs` (same family as W1).
- dimension: Fact-check / Task Completeness
- affected_field: 17-01-PLAN.md Task 1 step 1
- suggested_fix: replace HINT with the verified reality (e.g. "HINT: hermes not on PATH — install Nous Research Hermes (hermes-agent.nousresearch.com) or check ~/.local/bin"), and express the pre-check in Node (`fs.existsSync`/`spawnSync('hermes',['--version'])`).

**W5 — (new) DISPATCH-COMPLETE-GUIDE.md fictional CLI + `DISPATCH_BACKEND` retirement (RESEARCH D7) has no covering plan task**
RESEARCH D7 says retire the fictional CLI from `SCHEDULE-WAKEUP-GUIDE.md:264-295` **and** `DISPATCH-COMPLETE-GUIDE.md:372-378` (verified: `:377` `hermes schedule cron "0 2 * * *" "hermes execute --phase 4"`) and retire `DISPATCH_BACKEND` (docs :386-393) in favour of `RUNTIME`. The plans only cover SCHEDULE-WAKEUP-GUIDE.md (17-02 Task 3) and general docs (17-03 Task 4); DISPATCH-COMPLETE-GUIDE.md fictional Hermes instructions stay in the tree.
- dimension: Requirement Coverage / Task Completeness
- affected_field: 17-02-PLAN.md Task 3, 17-03-PLAN.md Task 4
- suggested_fix: add DISPATCH-COMPLETE-GUIDE.md:377 (`hermes schedule`/`hermes execute`) and the `DISPATCH_BACKEND` section (:386-393) to the retirement step + its grep verification.

### Info

**I1 — (carried) "v3.0 版本發佈" success criterion has no covering plan task.** Milestone/release workflow (gsd-complete-milestone / ship) expected to handle it; confirm not dropped.

**I2 — (carried, partial fix) dry-run flag not fully unified.** 17-02 Task 2 驗證 uses `--dry-run`, but Task 1 驗證 still uses `WORKFLOW_DRY_RUN=1 node … --phases 11,12`; the "統一" claim hasn't fully converged.

**I3 — (new) `--prompt-file <(printf '%s' "$FULL_PROMPT")` process substitution deviates from RESEARCH D2's "written to a temp file by bash" contract.** Works under bash (subshell fd inheritance), but RESEARCH deliberately chose the temp-file contract; note the fd/CLOEXEC subtlety or use the temp file.

**I4 — (new) pre-check exit code `127` differs from RESEARCH P6's "exits 1", and is outside the CONTEXT-locked 0/124/125 contract.** It's a fail-fast path (clear HINT, never reaches the pipeline), so acceptable — but document it in the exit-code contract note.

**I5 — (new) 17-03 Task 3 references "finalize.py :129-142" and "原本只讀 manifest".** The code lives in the python heredoc inside `scripts/gsd-dispatch-finalize.sh` (lines 128-144), and finalize *does* already read the debug log for session id (:130-144) — the "only reads manifest" claim is inaccurate. Non-load-bearing, but pin the file name for the executor.

**I6 — (new) Alert hook defaults ON (`HERMES_ALERT_ENABLED=1`) vs RESEARCH D6's opt-in ("when … HERMES_ALERT is set").** Every RUNTIME=hermes dispatch sends telegram by default. With the stub `hermes`, `send` falls to the stub's catch-all (exit 1) and is swallowed by `|| true` — tests stay green. Confirm the default-on intent.

## 5. Recommendation

**1 blocker(s) found — plan needs revision before execution.** This is a closure iteration (7/3, past max — but a genuine functional defect was found, so the dispatcher should route to `MODE=revise` for B1 before execution). The 4 it-6 warnings are all resolved; all load-bearing line refs verify; all ROADMAP tasks and CONTEXT D1/D2/D3 are covered.

**Priority order:**
1. **B1 (must fix before execute)** — the template gate paths cannot resolve against real phase directories; make `check_file`/`file_exists` phase-number-aware (find-based, mirroring gsd-dispatch.sh:781) or parameterize templates with the full phase dir, then add an E2E assertion that runs one template against a real phase (e.g. 11) and verifies the gate passes.
2. **W1** — collapse 17-01 Task 1 steps 3/5/6 into one Node mechanism (buffer stdout → parse `session_id:` → emit `HERMES_SESSION_ID=`; process-group kill on signal).
3. **W2** — fix the grep string in `test_runtime_validation`.
4. **W3** — route stub tests through a TMPDIR fixture (established test-gsd-dispatch.sh convention) so no unfinalized manifest leaks into the real audit trail.
5. **W4** — replace the invented HINT URL with verified Hermes info.
6. **W5** — extend the fictional-CLI retirement to DISPATCH-COMPLETE-GUIDE.md (+`DISPATCH_BACKEND`).
Remaining items are INFO.

## Issues

- dimension: Key Links / Wiring
  severity: BLOCKER
  finding: 範本 when.file_exists / check_file 用 .planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md(.VERIFICATION.md) 當 gate 路徑, 但真實 phase 目錄是 <N>-<slug>/, SUMMARY 檔是 <N>[-<MM>]-SUMMARY.md 或未補零(2-SUMMARY.md/9-SUMMARY.md) —— gate 永遠指向不存在路徑, phase-chain 無法自動化、failure-recovery 成功也會重試、verify-gate 永不發通知; dry-run 驗證抓不到。
  affected_field: 17-02-PLAN.md Task 1 step 5 + Task 2 templates 1/2/4
  suggested_fix: check_file/file_exists 改 find-based 以 phase 編號匹配(對標 gsd-dispatch.sh:781), 容忍 -MM- 後綴; 加 E2E 對真實 phase(如 11)驗證 gate 通過。
- dimension: Task Completeness / Key Links / Wiring
  severity: WARNING
  finding: 17-01 Task 1 step 3/5 用 bash `tee "$temp_log"`+grep, 但 step 6 是 Node spawn stdio:'inherit' —— 兩機制矛盾, session-id 捕獲鏈(manifest 欄位)執行時可能失效。
  affected_field: 17-01-PLAN.md Task 1 steps 3/5/6
  suggested_fix: 統一為單一 Node 機制: spawn stdout pipe → buffer → regex session_id → print HERMES_SESSION_ID; 保留 detached+process-group kill。
- dimension: Verification Plan Quality
  severity: WARNING
  finding: test_runtime_validation grep "must be opencode or hermes" 但 RUNTIME 錯誤訊息是中文「必須是 opencode 或 hermes」→ 測試必失敗。
  affected_field: 17-02-PLAN.md Task 2.5 test_runtime_validation
  suggested_fix: grep 中文訊息或只 assert exit 1。
- dimension: Verification Plan Quality / Key Links / Wiring
  severity: WARNING
  finding: stub 測試直接對 live repo 執行, 產生真實 soldier-log + 未 finalize manifest; 之後 gsd-dispatch-finalize 可能誤消費污染審計軌跡(測試慣例是 TMPDIR fixture)。
  affected_field: 17-02-PLAN.md Task 2.5
  suggested_fix: 用 mktemp + git init fixture + TARGET_DIR 指向 fixture(對標 test-gsd-dispatch.sh:358+)。
- dimension: Fact-check / Task Completeness
  severity: WARNING
  finding: hermes.cjs pre-check HINT 引用虛構 https://hermes-ai.com + brew install hermes, 重蹈 research 修正的錯誤資訊; 且片段是 bash-in-Node。
  affected_field: 17-01-PLAN.md Task 1 step 1
  suggested_fix: HINT 改為 Nous Research Hermes 真實資訊(hermes-agent.nousresearch.com / ~/.local/bin/hermes); pre-check 用 Node API。
- dimension: Requirement Coverage / Task Completeness
  severity: WARNING
  finding: RESEARCH D7 要求退休 DISPATCH-COMPLETE-GUIDE.md:377 虛構 CLI 及 DISPATCH_BACKEND(:386-393), 但 plan 只覆蓋 SCHEDULE-WAKEUP-GUIDE.md。
  affected_field: 17-02-PLAN.md Task 3 / 17-03-PLAN.md Task 4
  suggested_fix: 退休範圍加 DISPATCH-COMPLETE-GUIDE.md:377 + DISPATCH_BACKEND 章節與 grep 驗證。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task; 疑似 milestone/release workflow 處理。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: dry-run 旗標未完全統一: 17-02 Task 1 驗證仍用 WORKFLOW_DRY_RUN=1 env, Task 2 用 --dry-run。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為 --dry-run。
- dimension: Key Links / Wiring
  severity: INFO
  finding: --prompt-file <(...) process substitution 偏離 RESEARCH D2 的 temp-file 契約(可運作, 但注意 fd 繼承)。
  affected_field: 17-01-PLAN.md Task 2 run_soldier
  suggested_fix: 照 RESEARCH 用 bash 寫 temp 檔再傳 --prompt-file。
- dimension: Locked Decision Compliance
  severity: INFO
  finding: pre-check exit 127 不在 0/124/125 契約內, 與 RESEARCH P6「exit 1」不同(fail-fast 可接受, 但應記錄)。
  affected_field: 17-01-PLAN.md Task 1 step 1
  suggested_fix: 文件化新 exit code 或改 exit 1。
- dimension: Fact-check
  severity: INFO
  finding: 17-03 Task 3 稱「finalize.py :129-142」與「原本只讀 manifest」; 實際是 gsd-dispatch-finalize.sh 內嵌 python(:128-144), 且 finalize 已會讀 debug log。
  affected_field: 17-03-PLAN.md Task 3
  suggested_fix: 指對檔案名與行號, 修正「只讀 manifest」描述。
- dimension: Locked Decision Compliance
  severity: INFO
  finding: alert hook 預設啟用(HERMES_ALERT_ENABLED=1)與 RESEARCH D6 的 opt-in 不同; 每次 hermes 派工都發 telegram(stub 測試會被 || true 吞掉)。
  affected_field: 17-03-PLAN.md Task 2
  suggested_fix: 確認 default-on 意圖, 或改 opt-in 對齊 RESEARCH。