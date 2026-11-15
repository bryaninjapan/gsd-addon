---
status: issues_found
blockers: 2
warnings: 7
info: 5
iteration: 2
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1a, dispatch core), `17-02-PLAN.md` (Wave 1b, workflow engine + ≥5 templates), `17-03-PLAN.md` (Wave 1c, cluster + alert)
**Status**: **ISSUES FOUND — 2 blocker(s), 7 warning(s), 5 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-676), 17-CONTEXT.md (D1/D2/D3 + locked constraints), 17-RESEARCH.md (R1-R9, D1-D7), PROJECT.md, and live source (`scripts/gsd-dispatch.sh` 905 lines, `scripts/gsd-dispatch-finalize.sh` 269 lines, `install.sh` 286 lines, `tests/*`, `SCHEDULE-WAKEUP-GUIDE.md`, `dispatch/DISPATCH-COMPLETE-GUIDE.md`, `~/.ssh/config`, `~/.local/bin/hermes`, `node v22.22.2`). All load-bearing line refs checked against real files.

---

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | RESEARCH done; 17-02 Task 3 retires fictional CLI, documents real primitives (chat/cron/kanban/send) | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | 17-01 Task 1 (dispatch) + 17-02 Task 1 (workflow subcommand) | ✅ covered (B1 wiring) |
| 13.1 條件/平行/重試 | 17-02 Task 1: `when` + `retry` + `parallel` (Promise.allSettled) | ✅ covered (W6 partial) |
| 13.2 phase 工作流範本 | 17-02 Task 2 `phase-chain.json` | ✅ covered |
| 13.2 失敗恢復工作流 | 17-02 Task 2 `failure-recovery.json` | ✅ covered (W2) |
| 13.2 成本優化工作流（凌晨） | 17-02 Task 2 `cost-optimized-night.json` (+ `hermes cron create` in docs) | ✅ covered (I5) |
| 13.3 多機器派工協調 | 17-03 Task 1 machines.json + ssh-key validation (per D1 scaffold) | ✅ covered (B2 criterion gap) |
| 13.3 工作流進度追蹤 | 17-02 Task 1 `workflow-state.json` + 17-01 manifest runtime field | ✅ covered |
| 13.3 集成監控與告警 | 17-03 Task 2 `hermes send --to telegram` hook | ✅ covered (W3) |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | 17-01 Tasks 1-3, 17-02 Tasks 1-3, 17-03 Tasks 2-3 | ⚠️ planned, E2E wiring OK except B1 (timeout contract) |
| 工作流範本庫完成（≥5 個範本） | 17-02 Task 2 (phase-chain, failure-recovery, cost-optimized-night, verify-gate, parallel-waves = 5) | ✅ covered |
| 集群派工驗證成功 | 17-03 Task 1 = scaffold + ssh-key validation only; no task demonstrates cluster dispatch | ❌ BLOCKER (B2 — needs waiver or localhost E2E) |
| v3.0 版本發佈 | none | ⚠️ milestone/release workflow (I1) |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ✅ PASS | All 9 ROADMAP tasks have covering tasks now (B1/B2/B3 from it-1 resolved in form) |
| 2. Task Completeness | ⚠️ PASS w/ gaps | 17-02 Task 1 `run_dispatch` contract unspecified (W5); 17-01 Task 1 `-m/--in` passthrough missing (W7) |
| 3. Dependency Correctness | ❌ FAIL | hermes branch drops `run_with_timeout` → timeout/idle/124-125 contract broken (B1) |
| 4. Key Links / Wiring | ⚠️ partial | runtime field literal `{{ RUNTIME }}` in python block (W1); `padded` undefined (W2); parallel list not interpolated (W6) |
| 5. Scope Sanity | ✅ PASS | 3/3/4 tasks per plan; 17-03 acknowledges 4-task overflow, each small |
| 6. Success-Criteria Traceability | ❌ FAIL | 集群派工驗證成功 has no covering task (B2) |
| 7. Locked Decision Compliance | ⚠️ partial | D1/D2/D3 honored (opt-in, scaffold, MODEL chain); B1 violates CONTEXT locked exit-code contract |
| 8. Scope Reduction Detection | ✅ PASS | ≥5 templates delivered; no hedging on in-scope criteria |
| 9. Verification Plan Quality | ⚠️ partial | `bash -n`, regression suites, `node -c`, `jq` present; DRY_RUN alert check vacuous (W3), `grep fictional` row stale (W4) |
| 10. Fact-check load-bearing claims | ✅ PASS | install.sh:48, gsd-dispatch.sh:497-512/525-567/554/589-596/605-625, finalize:129-142, SCHEDULE-WAKEUP-GUIDE.md:264-295, ~/.ssh/config + key — all verified correct |

## 4. Issues

### Blockers

**B1 — `RUNTIME=hermes` branch drops `run_with_timeout`: hard timeout, idle watcher, and 0/124/125 exit-code contract are lost**
17-01 Task 2 step 2 (`run_soldier()`) wraps only the `opencode` branch in `run_with_timeout 3600`; the `hermes` branch is a bare `node "${PROJECT_DIR}/scripts/dispatch/hermes.cjs" dispatch …`. Consequences verified against `gsd-dispatch.sh`: the hard timeout (`:64-120`) and the idle watcher (`:688-690` sets `IDLE_SECS/IDLE_LOG_FILES/IDLE_MARKER` as a command-prefix consumed by `run_with_timeout`) are the *only* timeout mechanisms (RESEARCH P3: macOS has no `timeout` binary). Without them a hung Hermes agent never terminates, `DISPATCH_RC` never maps to 124/125, and the manifest `exit_code`/liveness pipeline is never reached. CONTEXT locks "Exit-code contract (gsd-dispatch.sh:900-905): must preserve 0/124/125 semantics"; RESEARCH D2 explicitly requires the adapter run "inside the same run_with_timeout and tee pipeline so timeouts, log capture, and DISPATCH_RC handling are untouched". The plan's own Success Criteria Checklist claims "Exit-code 契約保留（0/124/125）" but the implementation spec omits it. Additionally, the block-rewrite is under-specified: if `:683-698` (the `( cd "$TARGET_DIR"; IDLE…; run_with_timeout … ) 2>&1 | tee "$LOG_FILE" || DISPATCH_RC=$?` pipeline) is replaced literally, `LOG_FILE` no longer receives soldier stdout → liveness check 1 (`:715-723`) fails and the `HERMES_SESSION_ID=` echo never reaches `LOG_FILE` for the step-3 capture.
- affected_field: 17-01-PLAN.md Task 2 step 2 (`run_soldier` snippet, `:104-125`)
- suggested_fix: wrap BOTH branches in `run_with_timeout 3600 …` (e.g. `run_with_timeout 3600 node …` for hermes) and keep the outer structure intact: `( cd "$TARGET_DIR"; IDLE_SECS=… IDLE_LOG_FILES=… IDLE_MARKER=… run_soldier ) 2>&1 | tee "$LOG_FILE" || DISPATCH_RC=$?`. State explicitly that the tee/pipeline and IDLE env must be preserved so soldier stdout (incl. `HERMES_SESSION_ID=` echo) lands in `LOG_FILE`.

**B2 — ROADMAP success criterion「集群派工驗證成功」has no covering task**
17-03 Task 1 delivers `machines.json` schema + `ssh-key` validation only (per CONTEXT D1, correct for the locked scaffold scope), but no task demonstrates cluster dispatch of any kind — not even a localhost-simulated one. The ROADMAP criterion is therefore unverified at phase end, and ROADMAP.md:675 was not updated to record the D1 re-scope (iteration-1 B3 suggested "get explicit human sign-off the criterion is waived and update ROADMAP"). Per the check rubric, a success criterion with no covering task is a BLOCKER.
- affected_field: 17-03-PLAN.md Task 1 / ROADMAP.md:675
- suggested_fix: (a) add a local cluster E2E — a workflow step or test that dispatches through the registry to the `localhost` machine entry (or `ssh localhost`) and asserts success, giving 集群派工 a verifiable local deliverable; AND/OR (b) record the human waiver: update ROADMAP.md:675 to「集群派工 scaffold + 本地驗證（真實 VM 派工於 Phase 18）」per locked D1. Do one or both before execution.

### Warnings

**W1 — manifest `runtime` value is specified as a python literal `{{ RUNTIME }}`, and RUNTIME/RUNTIME_SESSION_ID env-passing into `write_manifest_start/end` is unspecified**
17-01 Task 2 step 4 shows `"runtime": "{{ RUNTIME }}"` inside the python manifest dict (start block `:497-512`). That python block reads only env vars via `os.environ[…]`; a `{{ RUNTIME }}` literal would be written verbatim into the manifest, breaking 17-03 Task 3's `.runtime // "opencode"` dispatch (hermes fallback never triggers). The end-block snippet also writes `"runtime"`/`"runtime_session_id"` from `$RUNTIME`/`$RUNTIME_SESSION_ID` without specifying the env-prefix change needed at the python3 call site (`:535`).
- affected_field: 17-01-PLAN.md Task 2 step 4 (`:140-151`)
- suggested_fix: add `RUNTIME=…` / `RUNTIME_SESSION_ID=…` to the env prefix of both write_manifest_start and write_manifest_end python invocations, and use `os.environ.get("RUNTIME", "opencode")` in the dict (no `{{ }}` literal).

**W2 — `padded` interpolation variable is used by 3 templates but never defined**
`phase-chain.json` (`when.file_exists` uses `{{ padded[phases[0]] }}`), `failure-recovery.json` and `verify-gate.json` use `{{ padded }}` for `.planning/phases/<pad>/<pad>-SUMMARY.md` paths. 17-02 Task 1's interpolation spec supports `{{ var }}`, `{{ array[i] }}`, `{{ obj.field }}` from `parameters` + env (PHASE, MODEL, VARIANT, TARGET_DIR) — `padded` is none of these. Undefined interpolation → empty/garbage paths → when-conditions silently skip → E2E passes (dry-run only validates DAG, not path resolution) while real runs skip steps.
- affected_field: 17-02-PLAN.md Task 2 templates / Task 1 interpolation spec (`:67-71`)
- suggested_fix: specify that the engine precomputes a `padded` helper (zero-padded phase, mirroring `build_prompt`'s `f"{int(phase):02d}"` at gsd-dispatch.sh:433) and supports `padded[phases[i]]`, OR replace `{{ padded }}` in templates with a defined parameter.

**W3 — 17-03 Task 2 verification expects DRY_RUN to show alert logic that is never planned**
`DISPATCH_DRY_RUN=1 RUNTIME=hermes ./scripts/gsd-dispatch.sh 17` exits at the DRY_RUN block (`gsd-dispatch.sh:605-625`) before the alert hook (placed "在 manifest end write 之後", `:904`) can run; the plan adds no alert output to the DRY_RUN block. Both the task step (line 145) and Verification Track row (line 251) would fail.
- affected_field: 17-03-PLAN.md Task 2 (`:142-161`) / Verification Track (`:251`)
- suggested_fix: add an alert-hook DRY_RUN print (e.g. `DRY_RUN: ALERT_HOOK=hermes send --to telegram`) or replace the check with a unit assertion (`grep -n "hermes send --to telegram" scripts/gsd-dispatch.sh`).

**W4 — 17-02 Verification Track still uses the vacuous `grep fictional` row**
Task 3 step 3 correctly greps for real fictional commands (`hermes task execute`, `hermes workflow create`) and real primitives, but the Verification Track table row (`:435`) still reads `grep fictional SCHEDULE-WAKEUP-GUIDE.md` → exit 1 — passes trivially (the word "fictional" never appears; fictional CLI is written in Chinese「預期設計」). Same defect flagged as W5 in iteration 1.
- affected_field: 17-02-PLAN.md Verification Track (`:435`)
- suggested_fix: replace the row with the actual checks from Task 3 step 3 (`grep -i "hermes task execute"` → no match; `grep "hermes chat\|hermes cron"` → match).

**W5 — engine `run_dispatch(step.phase, …)` invocation contract unspecified**
17-02 Task 1 step 3 shells out to `run_dispatch(step.phase, step.variant, step.model)` without defining the command/env: which mode (MODE=execute?), which runtime (RUNTIME=hermes, or opencode default?), TARGET_DIR, VARIANT/MODEL override propagation. RESEARCH D3 says "Each step shells out to gsd-dispatch.sh (or hermes.cjs dispatch)". Left unspecified, the "Hermes workflow" steps may silently dispatch via the opencode default runtime, undermining the Hermes-integration story and the RUNTIME_ALERT semantics.
- affected_field: 17-02-PLAN.md Task 1 step 3 (`:78-94`)
- suggested_fix: state the exact dispatch invocation for a step, e.g. `RUNTIME=hermes MODE=execute VARIANT=<v> MODEL=<m> TARGET_DIR=<dir> gsd-dispatch.sh <phase>`, and note the retry/exit-code handling.

**W6 — `parallel` list interpolation omitted from the engine preprocessing spec**
17-02 Task 1 step 1 lists interpolated fields as "phase/variant/model/when/depends_on"; the top-level `parallel` array (used by `parallel-waves.json` with `{{ wave1[0] }}` ids) is not preprocessed. Uninterpolated step ids in the `parallel` list → DAG validation "step not found" → the parallel-waves E2E fails at first parse.
- affected_field: 17-02-PLAN.md Task 1 step 1 / `parallel-waves.json`
- suggested_fix: add the `parallel` array to the interpolation preprocessing step.

**W7 — 17-01 Task 1 `hermes chat` invocation omits `-m`/`--in` passthrough**
The adapter parses `--model`/`--in` (step 2) but the internal `hermes chat` call (step 3, `:51-55`) shows no `-m "$MODEL"` / `--in "$DIR"`. When `MODEL` is overridden (D3: reuse the MODEL chain, not only the default), the override would be silently ignored. RESEARCH D2 step 3 specifies `-m <MODEL> --in <TARGET_DIR>`.
- affected_field: 17-01-PLAN.md Task 1 step 3 (`:51-55`)
- suggested_fix: pass `-m "$model" --in "$workdir"` to `hermes chat` in the adapter.

### Info

**I1 —「v3.0 版本發佈」success criterion has no covering task.** Likely handled by the milestone/release workflow (gsd-complete-milestone / ship); confirm so it isn't silently dropped. (carried from iteration-1 I1)

**I2 — 17-02 Task 3 step 3 header says "Task 6 Doc 驗證修復".** This plan has 3 tasks; the reference is stale from the iteration-1 7-task layout. Cosmetic.

**I3 — 17-01 Task 1 hermes.cjs hardcodes `/tmp/hermes-out.log`.** Concurrent dispatches (or parallel-waves workflow) collide on the same temp file → session-id cross-contamination. Use a per-dispatch temp path (e.g. `mktemp`).

**I4 — 17-03 Task 1 machines.json location ambiguous.** "新建：`.gsd-addon-machines.json`（或 `machines.json`，全局共用）" vs the `bash scripts/dispatch/machines.sh validate machines.json` relative-path command. Pin one location (recommend `<TARGET_DIR>/machines.json` for project-scoped, or `~/.config/gsd-addon/machines.json` global) and make the validate command resolve it consistently.

**I5 — `cost-optimized-night.json` does not itself create the 凌晨 cron schedule.** The "凌晨派工" aspect rides external `hermes cron create "0 2 * * *"` (documented as a real primitive in 17-02 Task 3). Acceptable per RESEARCH R6/D6 (cron is native Hermes, already live), but note in the template header that the cron schedule is a separate step.

## 5. Recommendation

**Do not execute yet — 2 blockers remain.** This revision converged well: iteration-1 blockers B1(≥5 templates)/B3(scaffold)/B4(session capture)/B5(set -e)/B6(engine-templates)/B7(E2E phase)/B8(split) are resolved in form; warnings W1(finalize)/W2(attach+cross-project)/W3(parallel)/W4(regression)/W5(doc grep) are addressed. Remaining: **B1** — the `RUNTIME=hermes` dispatch path must run inside `run_with_timeout` (preserving the hard/idle timeout and the CONTEXT-locked 0/124/125 contract, plus the tee→LOG_FILE pipeline that session capture depends on); **B2** — give「集群派工驗證成功」a covering task (localhost cluster E2E) or record the D1 waiver in ROADMAP. Both have concrete, low-cost fixes; fix, then re-check (iteration 3). The 7 warnings and 5 info should be addressed opportunistically in the same revision (W1-W7 are all small spec additions; none require new architecture).

## Issues

- dimension: Dependency Correctness / Locked Decision Compliance
  severity: BLOCKER
  finding: hermes branch of run_soldier (17-01 Task 2) calls `node hermes.cjs` WITHOUT run_with_timeout; hard timeout (gsd-dispatch.sh:64-120), idle watcher (:688-690), and 0/124/125 exit mapping are lost for RUNTIME=hermes, violating the CONTEXT-locked exit-code contract and RESEARCH D2; under-specified block rewrite also risks losing `2>&1 | tee "$LOG_FILE"` (LOG_FILE empty → liveness fail + HERMES_SESSION_ID capture broken).
  affected_field: 17-01-PLAN.md Task 2 step 2
  suggested_fix: wrap both branches in `run_with_timeout 3600 …` and keep the `( cd "$TARGET_DIR"; IDLE_SECS=… IDLE_LOG_FILES=… IDLE_MARKER=… run_soldier ) 2>&1 | tee "$LOG_FILE" || DISPATCH_RC=$?` structure intact; state this explicitly.
- dimension: Success-Criteria Traceability
  severity: BLOCKER
  finding: ROADMAP criterion 集群派工驗證成功 (ROADMAP.md:675) has no covering task — 17-03 Task 1 is scaffold + ssh-key validation only; no localhost/local cluster dispatch E2E exists and no waiver was recorded in ROADMAP.
  affected_field: 17-03-PLAN.md Task 1 / ROADMAP.md:675
  suggested_fix: add a localhost cluster-dispatch E2E (dispatch through the machines registry to the localhost entry, assert success) and/or record the D1 waiver in ROADMAP (criterion → scaffold + local validation; real VM dispatch in Phase 18).
- dimension: Key Links / Wiring
  severity: WARNING
  finding: manifest start block adds literal `"runtime": "{{ RUNTIME }}"` in python (writes the string verbatim); RUNTIME/RUNTIME_SESSION_ID not added to the env-prefix at the write_manifest_start/end python call sites (:490-493, :535); finalize .runtime dispatch breaks for hermes.
  affected_field: 17-01-PLAN.md Task 2 step 4
  suggested_fix: pass RUNTIME/RUNTIME_SESSION_ID via env prefix; use `os.environ.get("RUNTIME", "opencode")`.
- dimension: Key Links / Wiring
  severity: WARNING
  finding: `{{ padded }}` / `{{ padded[phases[0]] }}` used in 3 templates but not in parameters/env nor the interpolation spec; undefined → wrong paths → when-conditions silently skip; dry-run E2E won't catch it.
  affected_field: 17-02-PLAN.md Task 2 templates / Task 1 interpolation spec
  suggested_fix: engine precomputes padded (zero-pad like build_prompt :433) and supports `padded[phases[i]]`, or use a defined parameter.
- dimension: Verification Plan Quality
  severity: WARNING
  finding: 17-03 Task 2 verifies alert hook via `DISPATCH_DRY_RUN=1 … | grep "alert hook"`, but DRY_RUN exits at :605-625 before the hook (placed after write_manifest_end :904); no DRY_RUN alert print is planned.
  affected_field: 17-03-PLAN.md Task 2 / Verification Track
  suggested_fix: add DRY_RUN alert print or assert via `grep -n "hermes send --to telegram" scripts/gsd-dispatch.sh`.
- dimension: Verification Plan Quality
  severity: WARNING
  finding: 17-02 Verification Track still uses vacuous `grep fictional` (fictional CLI is written in Chinese 預期設計); row would pass with fictional content intact.
  affected_field: 17-02-PLAN.md Verification Track :435
  suggested_fix: use Task 3 step 3's greps (`hermes task execute`/`hermes workflow create` absent; `hermes chat|hermes cron` present).
- dimension: Task Completeness
  severity: WARNING
  finding: engine `run_dispatch(step.phase, …)` has no defined command/env contract (MODE, RUNTIME, TARGET_DIR, VARIANT, MODEL), so workflow steps may dispatch on the opencode default instead of hermes.
  affected_field: 17-02-PLAN.md Task 1 step 3
  suggested_fix: specify e.g. `RUNTIME=hermes MODE=execute VARIANT=<v> MODEL=<m> TARGET_DIR=<dir> gsd-dispatch.sh <phase>`.
- dimension: Key Links / Wiring
  severity: WARNING
  finding: `parallel` array ids (`{{ wave1[0] }}` etc.) not included in interpolation preprocessing → parallel-waves E2E DAG validation fails.
  affected_field: 17-02-PLAN.md Task 1 step 1 / parallel-waves.json
  suggested_fix: add the parallel array to interpolation preprocessing.
- dimension: Task Completeness
  severity: WARNING
  finding: hermes.cjs parses --model/--in but the internal `hermes chat` call omits `-m`/`--in`; non-default MODEL (D3) silently ignored.
  affected_field: 17-01-PLAN.md Task 1 step 3
  suggested_fix: pass `-m "$model" --in "$workdir"` to hermes chat.
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: v3.0 版本發佈 criterion has no covering task; likely milestone/release workflow. Confirm it isn't dropped.
  affected_field: 17-01/02/03-PLAN.md
  suggested_fix: confirm release handled by gsd-complete-milestone/ship.
- dimension: Fact-check / consistency
  severity: INFO
  finding: 17-02 Task 3 step 3 header references stale "Task 6 Doc 驗證修復" (this plan has 3 tasks).
  affected_field: 17-02-PLAN.md Task 3
  suggested_fix: rename to Task 3.
- dimension: Key Links / Wiring
  severity: INFO
  finding: hermes.cjs hardcodes /tmp/hermes-out.log — concurrent/parallel dispatches collide.
  affected_field: 17-01-PLAN.md Task 1
  suggested_fix: per-dispatch temp file via mktemp.
- dimension: Locked Decision Compliance
  severity: INFO
  finding: machines.json location ambiguous (.gsd-addon-machines.json vs machines.json, global vs project root) vs relative validate command.
  affected_field: 17-03-PLAN.md Task 1
  suggested_fix: pin one location and make validate resolve it consistently.
- dimension: Requirement Coverage
  severity: INFO
  finding: cost-optimized-night.json delivers the minimal+alert workflow but not the 2am cron schedule itself; cron is external `hermes cron create` (documented). Acceptable, note in template.
  affected_field: 17-02-PLAN.md Task 2
  suggested_fix: add template header noting cron scheduling is a separate native step.