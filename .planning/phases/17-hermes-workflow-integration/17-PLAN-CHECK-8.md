---
status: issues_found
blockers: 1
warnings: 5
info: 8
iteration: 8
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core + RUNTIME + manifest + session capture), `17-02-PLAN.md` (Wave 1b, JSON DAG engine + ≥5 templates + stub test), `17-03-PLAN.md` (Wave 1c, machines.json + alert hook + finalize)
**Status**: **ISSUES FOUND — 1 blocker(s), 5 warning(s), 8 info**

Verification baseline: ROADMAP.md Phase 17 section (tasks 13.1-13.3, success criteria), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7, P1-P10), PROJECT.md (zero-dep lock, opencode-first). Source re-verified this iteration: `scripts/gsd-dispatch.sh` (905 lines — run_with_timeout :64-120, _idle_watch :131-171, DEFAULT_MODEL :200, VARIANT :213-220, TARGET_DIR :248, LOG_DIR/MANIFEST :254-260, build_prompt :423-444, extract_session_id :462-478, write_manifest_start :480-521, write_manifest_end :525-567, opencode_session_id :554, DRY_RUN :605-625, DISPATCH_RC=0 :682, inline dispatch :683-698, error mapping :700-706, liveness :714-729, artifact discovery :779-846, final exit :900-905), `scripts/gsd-dispatch-finalize.sh` (session extraction :128-144, Status regex :194, dispatch_obj :220-241), `install.sh` (dispatch copy :32-38, scripts copy :44-52, chmod :48, wrapper pattern :160-210), `tests/test-gsd-dispatch.sh` (fixture convention :358-435 — fixture includes `.planning/ROADMAP.md` :362-367), `tests/test-gsd-dispatch-finalize.sh`, SCHEDULE-WAKEUP-GUIDE.md (fictional CLI :274/279/285/291), dispatch/DISPATCH-COMPLETE-GUIDE.md (fictional CLI :376-377, DISPATCH_BACKEND :386-393). Real tree: phase dirs are `<N>-<slug>/`; SUMMARY files are `<N>-SUMMARY.md`, `<N>-<MM>-SUMMARY.md`, or unpadded (`2-SUMMARY.md`, `3-SUMMARY.md`, `9-SUMMARY.md`); `.planning/phases/<N>/` does not exist.

**NEW this iteration (plans revised 19:15 after it-7 19:11)**: it-7's B1 fix landed but the prescribed `check_file_exists_find_based` implementation is still defective (directory false-positive + filename-pattern mismatch), so the blocker stands in reformulated form. it-7 W2 (grep string) and W5 (DISPATCH-COMPLETE-GUIDE retirement) are resolved; W1/W3/W4 persist (W3 only partially); new W2/W5 found.

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH.md capability matrix (R1); 17-02 Task 3 retires fictional CLI | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (`dispatch`) + 17-02 Task 1 (`workflow`) | ✅ covered |
| 13.1 支持複雜工作流（條件、平行、重試） | 17-02 Task 1: `when` / `retry{max,backoff_ms}` / `parallel` (Promise.allSettled) | ✅ covered |
| 13.2 phase 工作流範本（phase 1→2→3 自動化） | 17-02 Task 2 `phase-chain.json` | ⚠️ covered, gate logic broken (B1) |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` | ⚠️ covered, gate logic broken (B1) |
| 13.2 成本優化工作流（凌晨派工） | 17-02 Task 2 `cost-optimized-night.json` | ✅ covered |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation + local cluster E2E; machine routing in 17-02 Task 1 step 6 (D1 scaffold) | ✅ covered |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` + 17-01 manifest `runtime`/`runtime_session_id` + 17-03 Task 3 finalize | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook (success + failure) in write_manifest_end | ✅ covered |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3 + 17-02 Task 1 + 17-03 Tasks 2-3 | ✅ covered |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2 (phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5) | ⚠️ files exist but 3 of 5 have broken gate semantics (B1) |
| 集群派工驗證成功 | 17-03 Task 1 localhost E2E via machines.json + 17-02 Task 1 step 6 machine routing (D1: local E2E = verified scope, live VM = checkpoint) | ✅ covered |
| v3.0 版本發佈 | none in any plan — milestone/release workflow expected (I1) | ⚠️ INFO |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks (13.1×3, 13.2×3, 13.3×3) have concrete covering tasks. |
| 2. Task Completeness | ⚠️ partial | Files + steps + verify + acceptance present everywhere, but W1 (contradictory spawn specs) and W2 (fixture missing ROADMAP → deterministic test failure). |
| 3. Dependency Correctness | ✅ PASS | 17-01 → 17-02 → 17-03 acyclic; intra-plan ordering sound. |
| 4. Key Links / Wiring | ❌ **FAIL** | **B1**: template gates still cannot resolve correctly against the real tree — the find-based fix matches phase *directories* and misses unpadded/plain SUMMARY filenames. |
| 5. Scope Sanity | ✅ PASS | 3 / 3(+optional) / 4 tasks; 17-03's 4 acknowledged as above-target but each small. |
| 6. Success-Criteria Traceability | ⚠️ partial | 3 of 4 criteria covered by named tasks; "≥5 範本" delivered only cosmetically (B1); v3.0 release unassigned (I1). |
| 7. Locked Decision Compliance | ✅ PASS | D1 (scaffold + local E2E, live VM checkpoint) ✓; D2 (opt-in RUNTIME, no README default promotion) ✓; D3 (MODEL chain + `--yolo`) ✓; zero-dep (Node stdlib) ✓; additive manifest ✓; exit-code contract preserved ✓. |
| 8. Scope Reduction Detection | ✅ PASS | No hedging on in-scope criteria. SSH "dry-run / Phase 18+" = CONTEXT D1 locked waiver. 17-02 Task 2.5 "Optional" label = verification-only (I-flag). |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, `node -c`, `python3 -m json.tool`, regression suites, live E2E present. W2: stub fixture can't reach dispatch (missing ROADMAP). W3: test 3 still pollutes live repo. No template-gate E2E against a real phase dir → B1 invisible to verification. |
| 10. Fact-check load-bearing claims | ⚠️ partial | All cited gsd-dispatch.sh / finalize.sh / install.sh line refs re-verified accurate. W4: pre-check HINT cites invented install URLs (verified real: `hermes-agent.nousresearch.com`, `brew install hermes-agent`). |

## 4. Issues

### Blockers

**B1 — (persists, reformulated) Workflow gate semantics still broken: `check_file_exists_find_based` matches phase *directories* and misses real SUMMARY filename variants**
The it-7 fix replaced literal-paths with a find-based helper, but the prescribed implementation (17-02 Task 1 step 3) is defective against the real tree:
1. **Directory false-positive**: `find .planning/phases -type d -name '${phase}-*' -o -name '${phase}-*-SUMMARY.md' -o -name '${phase}-*-VERIFICATION.md'` — the `-type d -name '<phase>-*'` term matches the phase directory itself (e.g. `11-dispatch-prompts-alignment/`, `16-opencode-codex-runtime-expansion/`), which exists for every phase regardless of completion. In the no-`expect_content` branch, `result.trim()` is non-empty → returns 0 ("exists"). So `when.file_exists` (phase-chain step 2) always passes and any inverted `file_not_exists` is always false — the gate is a no-op.
2. **Filename-pattern mismatch**: `-name '<phase>-*-SUMMARY.md'` requires two hyphens, so it matches `11-01-SUMMARY.md` but NOT `16-SUMMARY.md`, `07-SUMMARY.md`, or the unpadded `2-SUMMARY.md` / `3-SUMMARY.md` / `9-SUMMARY.md` (all verified present in the tree). The `expect_content` branch (`.endsWith('.md')` filter) therefore finds zero files for most phases → returns 1.

Consequences per template: `phase-chain.json` gate can't gate (phase N+1 dispatches before N completes — "phase 1→2→3 自動化" not real); `failure-recovery.json` check-result fails and retry-max never fires on genuine failure (or, under literal-path `file_not_exists`, always fires → duplicate dispatch on success) — the required 13.2 failure-recovery workflow is functionally dead; `verify-gate.json` never sends gate-pass. The plan's verification (`python3 -m json.tool` + `--dry-run` DAG parse) never evaluates a gate against a real phase dir, so execution would "pass" while the deliverable is broken.
- dimension: Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 1 step 3 (`check_file_exists_find_based`) + Task 2 templates 1/2/4
- suggested_fix: make the existence check file-scoped and filename-tolerant: drop `-type d` (or filter dirs out always, not only in the `expect_content` branch), and match the full filename family `find .planning/phases -path '*<N>-*/' -name '*-SUMMARY.md' -o -path '*<N>-*/' -name '*-VERIFICATION.md'` (or `gsd-dispatch.sh:781`-style `-path "*<phase>*" -name '*-SUMMARY.md'`), then filter `-type f`. Anchor the find to `TARGET_DIR`, not cwd. Add a real-tree E2E assertion (e.g. run phase-chain's gate against completed phase 11 and an uncompleted phase 16, assert gate-pass/gate-block) so the bug is visible to verification.

### Warnings

**W1 — (carried, unresolved) 17-01 Task 1 session-capture mechanism is still self-contradictory (steps 5 vs 6)**
Step 5 prescribes `spawn('hermes', args, { stdio: ['inherit','pipe','pipe'] })` + stdout buffer + `session_id:` regex + `HERMES_SESSION_ID=` print. Step 6 prescribes `spawn('hermes', args, { detached:true, stdio:'inherit' })` for process-group cleanup. Two different spawn configs for the same child; `stdio:'inherit'` bypasses the pipe capture entirely. An executor following both literally gets either no session-id capture or no group kill. This chain feeds the load-bearing manifest field (`HERMES_SESSION_ID=` → `runtime_session_id`).
- dimension: Task Completeness / Key Links / Wiring
- affected_field: 17-01-PLAN.md Task 1 steps 5 and 6
- suggested_fix: collapse to one spawn: `{ detached:true, stdio:['ignore','pipe','inherit'] }`, buffer stdout in Node, regex `^session_id:\s*(\S+)`, print `HERMES_SESSION_ID=<id>` on process stdout, and register the SIGTERM/SIGINT process-group kill handler on that same child.

**W2 — (new) 17-02 Task 2.5 stub test 1 fixture is missing `.planning/ROADMAP.md` → gsd-dispatch.sh aborts pre-flight → test fails deterministically**
The fixture only creates `$FIXTURE_DIR/.planning/phases/17-fixture` + `git init`. gsd-dispatch.sh pre-flight requires `.planning/ROADMAP.md` (:583-587) and fails with "✗ FAIL: 找不到 GSD 專案" before any manifest is written. Test 1 does `… || true` then greps for `"runtime": "hermes"` in the fixture's soldier-logs → no file → `return 1`. The established fixture convention (test-gsd-dispatch.sh:362-367) creates ROADMAP.md with a matching Phase section; this plan omits it.
- dimension: Verification Plan Quality
- affected_field: 17-02-PLAN.md Task 2.5 `test_hermes_manifest_fields`
- suggested_fix: write a `.planning/ROADMAP.md` into the fixture containing `### Phase 17: Fixture` (mirror test-gsd-dispatch.sh:362-367) before dispatching.

**W3 — (carried, partial) 17-02 Task 2.5 stub test 3 (`test_opencode_default`) still runs against the live repo, polluting the real audit trail**
Test 1 was moved to a TMPDIR fixture, but test 3 runs `MODE=execute ./scripts/gsd-dispatch.sh 17` from the repo root → writes real `.planning/soldier-logs/phase-17-*.log` + `*-manifest.json` (`finalized:false`). gsd-dispatch-finalize picks the closest unfinalized manifest (:91), so a later finalize can consume this stub residue and corrupt the audit trail — exactly what the test-gsd-dispatch.sh fixture convention (:358+) exists to prevent.
- dimension: Verification Plan Quality / Key Links / Wiring
- affected_field: 17-02-PLAN.md Task 2.5 `test_opencode_default`
- suggested_fix: run test 3 through the same `$FIXTURE_DIR` + `TARGET_DIR` isolation and grep the fixture's soldier-logs.

**W4 — (carried, partially addressed) hermes.cjs pre-check HINT still cites invented install info**
Step 1 now prints `https://github.com/n-gpt/hermes`, `brew install n-gpt/hermes/hermes`, `https://hermes.n-gpt.io/install.sh`. Verified reality (research + web): Hermes is Nous Research `NousResearch/hermes-agent`; install is `curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash`, and the Homebrew formula is `brew install hermes-agent`. The plan re-introduces the exact fictional-Hermes misinformation the research corrected, and the snippet is still bash syntax inside a Node `.cjs`.
- dimension: Fact-check / Task Completeness
- affected_field: 17-01-PLAN.md Task 1 step 1
- suggested_fix: replace HINT with verified info (`Nous Research Hermes — hermes-agent.nousresearch.com`, `~/.local/bin/hermes`, `brew install hermes-agent`), and express the pre-check in Node (`spawnSync('hermes',['--version'])`).

**W5 — (new) `workflows/` template library is not installed by install.sh — installed gsd-addon cannot resolve `workflows/*.json`**
install.sh copies `dispatch/` (:32-38), `scripts/` (:44-52), `prompts/`, `gsd-test/` — but not the new top-level `workflows/`. `gsd-dispatch.sh`/`hermes.cjs` resolve `PROJECT_DIR` from `BASH_SOURCE`/`__dirname` → `~/.claude/gsd-addon` after install, so `hermes.cjs workflow workflows/phase-chain.json` fails there. 17-01 Task 3 (install.sh chmod + wrapper) and 17-03 Task 4 (docs) don't add the copy step.
- dimension: Key Links / Wiring
- affected_field: 17-01-PLAN.md Task 3 / 17-02-PLAN.md Task 2 (templates)
- suggested_fix: add a `workflows/` copy + chmod step to install.sh (mirror the scripts/ block) and assert it in 17-01 Task 3's verification.

### Info

**I1 — (carried) "v3.0 版本發佈" success criterion has no covering plan task.** Milestone/release workflow (gsd-complete-milestone / ship) expected to handle it; confirm it is not dropped.

**I2 — (carried) dry-run flag not unified.** 17-02 Task 1 驗證 still uses `WORKFLOW_DRY_RUN=1 node … --phases 11,12` while Task 2 驗證 uses `--dry-run`; the "統一" claim has not converged.

**I3 — (carried) `--prompt-file <(printf '%s' "$FULL_PROMPT")` process substitution deviates from RESEARCH D2's "written to a temp file by bash" contract.** Works under bash but note the fd-inheritance subtlety, or use the temp file.

**I4 — (carried) pre-check exit 127 sits outside the 0/124/125 contract and RESEARCH P6's "exit 1".** Fail-fast with clear HINT, acceptable — document it in the exit-code contract note.

**I5 — (carried) 17-03 Task 3 says "finalize.py :129-142" and "原本只讀 manifest".** The code is the python heredoc inside `scripts/gsd-dispatch-finalize.sh` (:128-144), and finalize already reads the debug log for session id — pin the file name, drop the "only reads manifest" phrasing.

**I6 — (carried) Alert hook defaults ON (`HERMES_ALERT_ENABLED=1`) vs RESEARCH D6's opt-in.** Every RUNTIME=hermes dispatch sends telegram by default. Confirm the default-on intent.

**I7 — (new) Retirement grep misses `hermes execute --phase` at DISPATCH-COMPLETE-GUIDE.md:376.** 17-02 Task 3's greps cover `hermes task execute` / `hermes workflow create` / `hermes schedule` / `DISPATCH_BACKEND` but not the bare `hermes execute` form on :376, so it survives retirement.

**I8 — (new) 17-01 Task 2 驗證 runs `RUNTIME=hermes MODE=execute ./scripts/gsd-dispatch.sh 17` live.** During wave 1a execution this dispatches phase 17's own (in-flight) plan again via real hermes, creating a duplicate run + cost. Consider a stub-based E2E (Task 2.5) as the gate and keep the live run manual.

## 5. Recommendation

**1 blocker(s) found — plan needs revision before execution.** This is a closure iteration (8/3, past max). Per revision-loop.md, with blockers remaining past the 3-iteration cap, escalate to the user (gate prompt) and route to `MODE=revise` for B1 before any execution — or gate with "Proceed anyway" only after explicit user consent.

**Priority order:**
1. **B1 (must fix before execute)** — rewrite `check_file_exists_find_based` to be file-scoped and filename-family-tolerant (drop `-type d` from the match or always filter non-files), anchor to TARGET_DIR, and add a real-tree gate E2E (completed phase → gate passes; uncompleted phase → gate blocks) so the plan's verification actually exercises the templates.
2. **W1** — collapse 17-01 Task 1 steps 5/6 into one spawn spec (`detached` + stdout pipe + group-kill on signal).
3. **W2** — add `.planning/ROADMAP.md` with a Phase 17 section to the stub-test fixture.
4. **W3** — route `test_opencode_default` through the fixture too.
5. **W4** — replace the HINT with verified Nous Research Hermes install info.
6. **W5** — add `workflows/` to install.sh.
Remaining items are INFO.

## Issues

- dimension: Key Links / Wiring
  severity: BLOCKER
  finding: 17-02 的 check_file_exists_find_based 用 `find .planning/phases -type d -name '<N>-*' -o -name '<N>-*-SUMMARY.md' ...` —— `-type d` 使 phase 目錄本身(如 11-dispatch-prompts-alignment/)即讓存在檢查回 true(gate 空轉);且 `-name '<N>-*-SUMMARY.md'` 需要兩個連字號,匹配不到真實樹的 `16-SUMMARY.md`、`07-SUMMARY.md`、`2-SUMMARY.md`/`9-SUMMARY.md` 等變異 —— phase-chain gate 失效、failure-recovery 對真失敗不會重試、verify-gate 永不發 gate-pass;dry-run/JSON 驗證抓不到。
  affected_field: 17-02-PLAN.md Task 1 step 3 + Task 2 templates 1/2/4
  suggested_fix: 檢查改 file-scoped 且容忍檔名變異(不讓目錄參與匹配、用 `-path '*<N>-*/' -name '*-SUMMARY.md'` 家族或對標 gsd-dispatch.sh:781 的 `-path "*<phase>*"`)、錨定 TARGET_DIR;加真實樹 gate E2E(已完成的 phase → gate 過;未完成 → gate 擋)。
- dimension: Task Completeness / Key Links / Wiring
  severity: WARNING
  finding: 17-01 Task 1 step 5(stdio pipe 捕 session_id)與 step 6(detached + stdio:'inherit')給同一個 hermes child 兩份互相矛盾的 spawn 規格;照抄任一份都導致 session-id 捕獲或 process-group 清理失效,manifest runtime_session_id 鏈受影響。
  affected_field: 17-01-PLAN.md Task 1 steps 5/6
  suggested_fix: 合併為單一 spawn: detached:true + stdout pipe + Node buffer + session_id regex + 印 HERMES_SESSION_ID,並在同一 child 上註冊 SIGTERM/SIGINT group-kill。
- dimension: Verification Plan Quality
  severity: WARNING
  finding: 17-02 Task 2.5 stub test 1 fixture 只有 .planning/phases/17-fixture + git init,沒有 .planning/ROADMAP.md —— gsd-dispatch.sh 在 :583-587 前置檢查直接 exit 1,不產生 manifest,test 1 必然失敗(對標慣例 test-gsd-dispatch.sh:362-367 有建 ROADMAP)。
  affected_field: 17-02-PLAN.md Task 2.5 test_hermes_manifest_fields
  suggested_fix: fixture 先寫 .planning/ROADMAP.md(含 `### Phase 17: Fixture`)再派工。
- dimension: Verification Plan Quality / Key Links / Wiring
  severity: WARNING
  finding: stub test 3 test_opencode_default 仍直接對 live repo 執行 MODE=execute ./scripts/gsd-dispatch.sh 17,產生真實 soldier-log + finalized:false manifest;後續 gsd-dispatch-finalize 可能誤消費污染審計軌跡。
  affected_field: 17-02-PLAN.md Task 2.5 test_opencode_default
  suggested_fix: 同 test 1 走 fixture + TARGET_DIR 隔離,grep fixture 的 soldier-logs。
- dimension: Fact-check / Task Completeness
  severity: WARNING
  finding: hermes.cjs pre-check HINT 引用未驗證的 https://github.com/n-gpt/hermes、brew install n-gpt/hermes/hermes、hermes.n-gpt.io —— 真實是 Nous Research hermes-agent(hermes-agent.nousresearch.com / brew install hermes-agent);且片段是 bash-in-Node。
  affected_field: 17-01-PLAN.md Task 1 step 1
  suggested_fix: HINT 改用已驗證的 Nous Research 資訊;pre-check 用 Node API(spawnSync('hermes',['--version']))。
- dimension: Key Links / Wiring
  severity: WARNING
  finding: install.sh 只裝 dispatch/、scripts/、prompts/、gsd-test/,沒裝新的頂層 workflows/ —— 安裝後的 PROJECT_DIR(~/.claude/gsd-addon)下 hermes.cjs workflow 解析不到 templates,13.2 交付在分發環境失效。
  affected_field: 17-01-PLAN.md Task 3 / 17-02-PLAN.md Task 2
  suggested_fix: install.sh 加 workflows/ 複製 + chmod(對標 scripts/ 區塊),並在 17-01 Task 3 驗證。
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈成功標準無 covering task;疑似 milestone/release workflow 處理。
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: 確認 release 由 gsd-complete-milestone/ship 涵蓋。
- dimension: Task Completeness
  severity: INFO
  finding: dry-run 旗標未統一: 17-02 Task 1 驗證仍用 WORKFLOW_DRY_RUN=1 env,Task 2 用 --dry-run。
  affected_field: 17-02-PLAN.md Task 1 / Task 2
  suggested_fix: 統一為 --dry-run。
- dimension: Key Links / Wiring
  severity: INFO
  finding: --prompt-file <(...) process substitution 偏離 RESEARCH D2 temp-file 契約(可運作但注意 fd 繼承)。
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
  finding: alert hook 預設啟用(HERMES_ALERT_ENABLED=1)與 RESEARCH D6 opt-in 不同;每次 hermes 派工都發 telegram。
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