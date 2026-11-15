---
status: issues_found
blockers: 8
warnings: 5
info: 3
iteration: 1
max_iterations: 3
---

# Phase 17 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward adversarial)
**Date**: 2026-09-03
**Phase**: 17 — Hermes 工作流集成
**Plan(s) verified**: `17-01-PLAN.md` (Wave 1, ready-for-execute), `17-02-PLAN.md` (Wave 2, deferred-optional)
**Status**: **ISSUES FOUND — 8 blocker(s), 5 warning(s), 3 info**

Verification baseline: ROADMAP.md Phase 17 section (:644-675), 17-CONTEXT.md (D1/D2/D3), 17-RESEARCH.md, PROJECT.md, and the live source tree (`scripts/gsd-dispatch.sh:905`, `scripts/gsd-dispatch-finalize.sh:269`, `install.sh:286`, tests). All load-bearing line refs in the plan were checked against real files.

---

## 1. Coverage Summary

| ROADMAP task | Plan coverage | Verdict |
|---|---|---|
| 13.1 研究 Hermes 工作流語言 | Task 6 (retire fictional CLI, document chat/cron/kanban/peer/send) | ✅ covered |
| 13.1 實現 `scripts/dispatch/hermes.cjs` | Task 1 (dispatch) + Task 3 (workflow) | ✅ covered (wiring broken — B4/B5) |
| 13.1 支持複雜工作流（條件、平行、重試） | Task 3: 條件+重試 yes; **平行 no** | ⚠️ partial (W3) |
| 13.2 phase 工作流範本 | Task 4 `phase-chain.json` | ✅ covered |
| 13.2 失敗恢復工作流 | Task 4 `failure-recovery.json` | ✅ file exists, ❌ engine can't run it (B6) |
| 13.2 成本優化工作流 | Task 4 `cost-optimized-night.json` | ✅ file exists, ❌ not a cron/2am schedule, ❌ send_telegram unimplemented (B6) |
| 13.3 多機器派工協調 | 17-02 (deferred, "本 PLAN 不執行") | ❌ zero coverage in executed scope (B3) |
| 13.3 工作流進度追蹤 | Task 3 `workflow-state.json` | ✅ covered (single-machine) |
| 13.3 集成監控與告警 | none | ❌ zero coverage (B2) |

## 2. Success Criteria Traceability

| Success criterion (ROADMAP) | Delivering task(s) | Verdict |
|---|---|---|
| Hermes 完整集成 | Task 1, 2, 7 | ⚠️ planned, but E2E gate broken (B7) and session wiring broken (B4) |
| 工作流範本庫完成（≥5 個範本） | Task 4 delivers **3** | ❌ BLOCKER (B1) |
| 集群派工驗證成功 | none (17-02 deferred) | ❌ BLOCKER (B3) |
| v3.0 版本發佈 | none | ⚠️ no task; likely milestone workflow (I1) |

## 3. Dimension Results

| Dimension | Result | Notes |
|---|---|---|
| 1. Requirement Coverage | ❌ FAIL | R7/R9 zero coverage (B2, B3); R4 under-delivered (B1) |
| 2. Task Completeness | ❌ FAIL | Task 7 commands wrong (B7); Task 6 verify vacuous (W5) |
| 3. Dependency Correctness | ✅ PASS | acyclic; ordering sound (Task 1→7) |
| 4. Key Links / Wiring | ❌ FAIL | session capture (B4), engine↔template (B6), cross-project path (W2) |
| 5. Scope Sanity | ❌ FAIL | 7 tasks in one plan (B8); tasks 1/3/4/5 are ~150-200 lines each |
| 6. Success-Criteria Traceability | ❌ FAIL | ≥5 templates and cluster-dispatch criteria uncovered (B1, B3) |
| 7. Locked Decision Compliance | ❌ FAIL | D1 scaffold not delivered (B3); D2/D3 OK |
| 8. Scope Reduction Detection | ❌ FAIL | R4 hedged ≥5→≥3 (B1); R3 drops 平行 (W3) |
| 9. Verification Plan Quality | ❌ FAIL | can't prove success criteria (B7); no `bash -n`, no regression run (W4); vacuous doc check (W5) |
| 10. Fact-check load-bearing claims | ❌ FAIL | finalize.sh note false (W1); install.sh line refs off (I2) |

## 4. Issues

### Blockers

**B1 — 工作流範本庫 under-delivered (≥5 required, 3 planned)**
ROADMAP.md:674 success criterion is "工作流範本庫完成（≥5 個範本）"; RESEARCH D5 mandates ≥5 (phase-chain, recovery, cost-optimized-night, verify-gate, parallel-waves). Plan Task 4 creates only 3, and 17-01's own success list hedges to "≥3 工作流範本（R4）". This is scope reduction on an in-scope success criterion.
- affected_field: 17-01-PLAN.md Task 4 / Success Criteria
- suggested_fix: add `verify-gate.json` + `parallel-waves.json` (per RESEARCH D5) so ≥5 templates are delivered and E2E-validated.

**B2 — 13.3「集成監控與告警」(R9) has zero coverage**
No executed task implements the `hermes send --to telegram` alert hook (RESEARCH R9/D6: post-dispatch notify hook in gsd-dispatch.sh when `RUNTIME=hermes`). CONTEXT defers only OTLP, not telegram alerts. The cost-optimized-night template's `send_telegram` action is never implemented in the engine (B6).
- affected_field: 17-01-PLAN.md (no task)
- suggested_fix: add a task wiring a `HERMES_ALERT`-gated `hermes send --to telegram` notification into the `RUNTIME=hermes` dispatch path, with a verify step.

**B3 — 13.3 多機器協調 (R7) scaffold contradicts locked decision D1 and is not executed**
CONTEXT D1 impact states Phase 17 includes "machines.json schema + ssh-key validation" with only live VM dispatch gated by a user checkpoint. 17-01 contains no machine-driver work and 17-02 (which contains it) is `status: deferred-optional` / "本 PLAN 不執行". Therefore R7 scaffold is entirely absent from executed scope and the ROADMAP success criterion「集群派工驗證成功」has no covering task.
- affected_field: 17-01-PLAN.md (no task) / 17-02-PLAN.md status
- suggested_fix: move the `machines.json` + ssh-key-validation scaffold into the executed Wave 1 scope (matching D1), keep only real VM dispatch as the human checkpoint; or get an explicit human sign-off that the ROADMAP criterion is waived and update ROADMAP.

**B4 — session-id correlation wiring is broken by design**
Three independent defects guarantee the manifest's session id is never the real Hermes session:
(a) A `node hermes.cjs` child process cannot export `HERMES_SESSION_ID` to the parent bash shell (Task 1 step 4 "寫入環境變量 HERMES_SESSION_ID，供 gsd-dispatch.sh:472-476 讀取" is impossible — child env does not propagate).
(b) `write_manifest_end` (gsd-dispatch.sh:525-567) writes `opencode_session_id` from `extract_session_id "$DEBUG_LOG_FILE"` (:527, :554) using opencode-only regexes (`message=created id=ses_…`, :467-469). Task 2 step 4 explicitly leaves :462-478 unchanged. The Hermes `session_id:` line is on stdout (soldier LOG_FILE, not DEBUG_LOG_FILE) and its format `20260903_165737_e08e54` matches neither regex anyway.
(c) The plan adds `"runtime_session_id"` to the manifest **start** block (:497-512) — but start is written at :630 before dispatch, so the field is always empty; `write_manifest_end` is never modified to populate it.
Net: every Hermes run lands `ses_unknown-<ts>` in the manifest, and `gsd-dispatch-finalize.sh` (:129-142, opencode-only regexes) propagates the bogus id into the event YAML. The "Session ID 捕獲" success criterion is not delivered; existing tests would pass vacuously.
- affected_field: 17-01-PLAN.md Task 1 step 4 / Task 2 step 3-4
- suggested_fix: have hermes.cjs print `HERMES_SESSION_ID=<id>` on stdout; capture it in bash from the tee'd soldier log (or a dedicated capture file) into a variable; pass that variable into `write_manifest_end` via the existing `SESSION_ID` env (which writes `opencode_session_id`), or add a `runtime_session_id` write to the end block. Do NOT write it to the start block.

**B5 — `run_soldier` snippet aborts under `set -e`, breaking the 0/124/125 exit-code contract**
gsd-dispatch.sh:57 is `set -euo pipefail`. The current code explicitly uses `... || DISPATCH_RC=$?` (:698, comment :681) to survive non-zero exits. The plan's replacement `run_soldier; DISPATCH_RC=$?` (Task 2 step 2) terminates the script the moment the soldier exits non-zero, so liveness checks, error mapping, and `write_manifest_end` never run and DISPATCH_RC (0/124/125 contract, locked in CONTEXT) is lost.
- affected_field: 17-01-PLAN.md Task 2 step 2
- suggested_fix: call `run_soldier || DISPATCH_RC=$?` (or wrap in `if run_soldier; then DISPATCH_RC=0; else DISPATCH_RC=$?; fi`).

**B6 — workflow templates reference engine capabilities that Task 3 never implements**
Task 4 templates use `action: "check_file"` (failure-recovery.json), `action: "send_telegram"` (cost-optimized-night.json), boolean `when: {"file_exists": false}`, per-step `variant`/`model` overrides, and `{{ phases[0] }}`/`{{ phase }}`/`{{ padded }}` parameter interpolation. Task 3's engine spec implements only serial dispatch steps, `when.file_exists: "<path>"` (truthy), and retry. R3/R4 therefore cannot execute; Task 4's own E2E (`workflow workflows/phase-chain.json`) would fail on the very first `{{ phases[0] }}` step.
- affected_field: 17-01-PLAN.md Task 3 (engine) vs Task 4 (templates)
- suggested_fix: define in Task 3: (1) template parameter interpolation (`{{ }}`), (2) a `check_file` step action, (3) a `send_telegram` action (or replace the telegram step with the B2 alert hook), (4) per-step `variant`/`model`; then E2E each template, not just phase-chain.

**B7 — Task 7 E2E gate cannot run as written (phase 999 + wrong manifest glob)**
(a) `gsd-dispatch.sh 999` fails the ROADMAP phase validation (:589-596 — `extract_phase_section` empty → exit 1). No `## Phase 999` exists (only backlog `999.1`). No manifest is ever written, so the success criterion「Hermes 完整集成」is unverifiable by the plan's own gate.
(b) `jq .runtime .planning/soldier-logs/phase-999-*.log` — manifests are `phase-<PHASE>-<TS>-manifest.json` (:260); the `*.log` glob matches soldier/debug logs (plain text), not JSON → jq error.
- affected_field: 17-01-PLAN.md Task 7
- suggested_fix: dispatch a phase that exists in ROADMAP (e.g. an added test phase or a real phase in `MODE=plan`/verify-safe mode) or temporarily add a throwaway test phase; glob `phase-<PHASE>-*-manifest.json` for the jq assertion.

**B8 — 7 tasks in one plan exceeds the 2-3 task granularity target**
Per the revision-loop rubric, 5+ tasks in a single plan is a blocker-level split problem. Tasks 1/3/4/5 are each non-trivial (~150-200 LOC). Execution, review, and rollback are harder to isolate.
- affected_field: 17-01-PLAN.md (task count)
- suggested_fix: split Wave 1 into two plans — (A) dispatch core: Task 1 (hermes.cjs dispatch) + Task 2 (RUNTIME/manifest) + E2E; (B) workflow library: Task 3 (engine) + Task 4 (templates) + Task 5/6 (tests/docs) — each ≤3 tasks.

### Warnings

**W1 — "finalize.sh 無須更新（query 改為寬鬆 glob）" is factually wrong**
`gsd-dispatch-finalize.sh:129` reads `manifest.get("opencode_session_id")` and :137-142 re-derives the id from the debug log with opencode-only regexes; `tests/test-gsd-dispatch-finalize.sh:74` asserts that field. The `runtime` field addition is safe (additive), but for Hermes runs the event-YAML session id will be `ses_unknown-<ts>` (see B4) unless finalize is updated.
- affected_field: 17-01-PLAN.md Notes (Manifest 向後相容)
- suggested_fix: correct the note; after fixing B4, add a Hermes session-format regex (or `runtime_session_id` read) to finalize so event YAML carries the real id; extend finalize tests with a `runtime: hermes` fixture.

**W2 — `run_soldier` snippet regresses the opencode path and breaks cross-project Hermes dispatch**
(a) opencode branch drops the `--attach "$SERVER_URL"` argument (original :696) → `${SERVER_URL:+--attach}` expands to bare `--attach`, changing behavior whenever SERVER_URL is set.
(b) hermes branch invokes `node scripts/dispatch/hermes.cjs` with a **relative** path from within `( cd "$TARGET_DIR" … )`; RESEARCH D2 specified `node "${PROJECT_DIR}/scripts/dispatch/hermes.cjs"`. For cross-project dispatch (TARGET_DIR ≠ gsd-addon) the module won't be found.
- affected_field: 17-01-PLAN.md Task 2 step 2
- suggested_fix: restore `--attach "$SERVER_URL"`; use the absolute `"$PROJECT_DIR"/scripts/dispatch/hermes.cjs`.

**W3 — engine lacks parallel fan-out; ROADMAP 13.1「條件、平行、重試」partially uncovered**
Task 3 runs steps in topological order serially. RESEARCH R3/D3 required `parallel` (Promise.allSettled fan-out). The plan's own success list also drops 平行 from R3.
- affected_field: 17-01-PLAN.md Task 3 / Success Criteria
- suggested_fix: add a `parallel: true` / per-batch parallel execution capability to the engine and E2E it (research `parallel-waves.json` template fits).

**W4 — existing regression suites never re-run; no syntax gate after a core refactor**
The plan edits the invocation block (:691-697) and manifest writing in gsd-dispatch.sh — the exact areas `tests/test-gsd-dispatch.sh` (833 lines) and `tests/test-gsd-dispatch-finalize.sh` (213 lines) cover. The plan only dry-runs; it never re-runs these suites, and there's no `bash -n scripts/gsd-dispatch.sh` gate.
- affected_field: 17-01-PLAN.md Verification Track
- suggested_fix: add `bash -n scripts/gsd-dispatch.sh` and `bash tests/test-gsd-dispatch.sh && bash tests/test-gsd-dispatch-finalize.sh` to the verification track (must stay green for opencode default).

**W5 — Task 6 doc verification is vacuous**
`grep -c "fictional" dispatch/README.md` expecting 0 passes trivially — the docs never contain the word "fictional"; the fictional CLI is written in Chinese ("預期設計", "規劃中"). The fictional `hermes task execute` / `hermes workflow create` text would survive the grep undetected.
- affected_field: 17-01-PLAN.md Task 6 驗證
- suggested_fix: grep for actual fictional commands (`hermes task execute`, `hermes workflow create`, `hermes schedule`) and assert the real primitives (`hermes chat`, `hermes cron`, `hermes kanban`, `hermes peer`, `hermes send`) are present.

### Info

**I1 — 「v3.0 版本發佈」success criterion has no covering task.** Likely handled by the milestone/release workflow (gsd-complete-milestone / ship) rather than a phase plan; confirm before execution so it isn't silently dropped.

**I2 — RESEARCH install.sh line refs are off.** scripts copy is at `install.sh:44-52`, chmod `*.sh` at :48 (research cites :34-40/:37). The plan doesn't cite these lines, so no execution impact; correct the research if it's reused.

**I3 — Minor deviations from research.** (a) hermes.cjs ENOENT→exit 127 (Task 1) vs RESEARCH P6's fail-fast `command -v hermes` + `HINT:` pre-check in gsd-dispatch.sh — consider the cleaner pre-check. (b) `cost-optimized-night.json` hardcodes `"model": "opencode-go/deepseek-v4-flash"` — a provider-prefixed opencode model used as a Hermes default, contradicting the D3 "reuse MODEL chain" spirit; use the `MODEL` placeholder instead. (c) Task 3 says `workflow <file.yml>` but templates are `.json`; align the doc wording.

## 5. Recommendation

**Do not execute.** The plan has the right shape (opt-in `RUNTIME`, thin adapter, additive manifest, self-contained DAG) and honors D2/D3, but 8 blockers mean the phase's own success criteria — ≥5 templates, cluster scaffold, monitoring, real session capture, exit-code contract, verifiable E2E — would not be met. Highest-priority fixes before re-check: B1 (add 2 templates), B3 (move scaffold into scope per D1), B4 (fix session capture end-to-end), B5 (set -e-safe dispatch), B7 (fix E2E phase/glob). B6, B2, B8 are structural and should be resolved in the same revision. Resubmit for iteration 2.

## Issues

- dimension: Requirement Coverage / Success-Criteria Traceability
  severity: BLOCKER
  finding: ROADMAP requires ≥5 workflow templates (ROADMAP.md:674); Task 4 delivers only 3 and hedges R4 to "≥3". RESEARCH D5 requires verify-gate + parallel-waves.
  affected_field: 17-01-PLAN.md Task 4 / Success Criteria Checklist
  suggested_fix: Add verify-gate.json and parallel-waves.json (per RESEARCH D5) and E2E all templates.
- dimension: Requirement Coverage
  severity: BLOCKER
  finding: 13.3 集成監控與告警 (R9) has zero coverage in any executed task; telegram alert hook never planned; send_telegram in template unimplemented.
  affected_field: 17-01-PLAN.md (no task)
  suggested_fix: Add a task wiring a HERMES_ALERT-gated `hermes send --to telegram` hook into the RUNTIME=hermes path with verification.
- dimension: Locked Decision Compliance / Success-Criteria Traceability
  severity: BLOCKER
  finding: CONTEXT D1 locks machines.json + ssh-key validation scaffold as in-scope, but 17-02 (which contains it) is deferred "本 PLAN 不執行" and 17-01 has none; ROADMAP criterion 集群派工驗證成功 has no covering task.
  affected_field: 17-01-PLAN.md (no task) / 17-02-PLAN.md status
  suggested_fix: Move the machines.json + ssh-key-validation scaffold into executed Wave 1 scope per D1; gate only live VM dispatch; or obtain explicit human waiver and update ROADMAP.
- dimension: Key Links / Wiring
  severity: BLOCKER
  finding: Session-id capture cannot work: child node process cannot export HERMES_SESSION_ID to parent bash; write_manifest_end stays opencode-only regexes on the wrong file; runtime_session_id added to manifest START block where it is always empty.
  affected_field: 17-01-PLAN.md Task 1 step 4 / Task 2 steps 3-4
  suggested_fix: hermes.cjs prints HERMES_SESSION_ID=... on stdout; bash captures it; feed into write_manifest_end's SESSION_ID (opencode_session_id) or add runtime_session_id to the END block.
- dimension: Dependency Correctness / Exit-code contract
  severity: BLOCKER
  finding: run_soldier; DISPATCH_RC=$? aborts under set -euo pipefail (:57) on non-zero soldier exit, breaking 0/124/125 contract, liveness, and manifest end writing.
  affected_field: 17-01-PLAN.md Task 2 step 2
  suggested_fix: Use `run_soldier || DISPATCH_RC=$?` (preserve existing pattern at :698).
- dimension: Key Links / Wiring
  severity: BLOCKER
  finding: Templates use check_file/send_telegram actions, boolean when, per-step variant/model, and {{ }} interpolation that Task 3 engine never implements; Task 4 E2E (phase-chain) fails at first interpolated step.
  affected_field: 17-01-PLAN.md Task 3 vs Task 4
  suggested_fix: Specify interpolation, check_file, send_telegram (or alert hook), per-step overrides in Task 3; E2E each template.
- dimension: Verification Plan Quality
  severity: BLOCKER
  finding: Task 7 dispatches phase 999 which fails ROADMAP phase validation (:589-596), so no manifest is produced; jq glob `phase-999-*.log` never matches the -manifest.json file.
  affected_field: 17-01-PLAN.md Task 7
  suggested_fix: Use an existing ROADMAP phase (or temporarily add a test phase); glob `phase-<PHASE>-*-manifest.json`.
- dimension: Scope Sanity
  severity: BLOCKER
  finding: 7 tasks in a single plan exceeds the 2-3 task target; 4 tasks are ~150-200 LOC each.
  affected_field: 17-01-PLAN.md (task count)
  suggested_fix: Split into dispatch-core plan (Task 1-2 + E2E) and workflow-library plan (Task 3-6), each ≤3 tasks.
- dimension: Fact-check load-bearing claims
  severity: WARNING
  finding: Note claims "finalize.sh 無須更新（query 改為寬鬆 glob）" but finalize reads opencode_session_id and re-parses debug log with opencode-only regexes (gsd-dispatch-finalize.sh:129-142); hermes session ids will be bogus in event YAML.
  affected_field: 17-01-PLAN.md Notes
  suggested_fix: Correct the note; update finalize + finalize tests with a runtime:hermes fixture after B4 fix.
- dimension: Key Links / Wiring
  severity: WARNING
  finding: run_soldier opencode branch drops `--attach "$SERVER_URL"` value; hermes branch uses relative `scripts/dispatch/hermes.cjs` breaking cross-project dispatch.
  affected_field: 17-01-PLAN.md Task 2 step 2
  suggested_fix: Restore `--attach "$SERVER_URL"`; use `"$PROJECT_DIR"/scripts/dispatch/hermes.cjs`.
- dimension: Requirement Coverage
  severity: WARNING
  finding: ROADMAP 13.1 lists 條件、平行、重試; engine implements 條件+重試 only, no parallel fan-out (RESEARCH R3/D3 required Promise.allSettled).
  affected_field: 17-01-PLAN.md Task 3
  suggested_fix: Add parallel execution capability + E2E (parallel-waves template).
- dimension: Verification Plan Quality
  severity: WARNING
  finding: No `bash -n` and existing regression suites (test-gsd-dispatch.sh, test-gsd-dispatch-finalize.sh) are never re-run despite core refactor of :691-697 and manifest writing.
  affected_field: 17-01-PLAN.md Verification Track
  suggested_fix: Add `bash -n scripts/gsd-dispatch.sh` and run both existing suites; must stay green.
- dimension: Verification Plan Quality
  severity: WARNING
  finding: Task 6 doc check `grep -c fictional` is vacuous; fictional CLI is written in Chinese (預期設計/規劃中), so grep passes with fictional content intact.
  affected_field: 17-01-PLAN.md Task 6 驗證
  suggested_fix: Grep for fictional commands (hermes task execute / hermes workflow create / hermes schedule) and assert real primitives are documented.
- dimension: Success-Criteria Traceability
  severity: INFO
  finding: ROADMAP criterion v3.0 版本發佈 has no covering task; likely handled by milestone/release workflow.
  affected_field: 17-01-PLAN.md
  suggested_fix: Confirm release is outside phase scope; otherwise add a release task.
- dimension: Fact-check load-bearing claims
  severity: INFO
  finding: RESEARCH install.sh line refs are stale (scripts copy :44-52, chmod :48 vs cited :34-40/:37); plan unaffected.
  affected_field: 17-RESEARCH.md
  suggested_fix: Update research line refs if reused.
- dimension: Locked Decision Compliance
  severity: INFO
  finding: cost-optimized-night.json hardcodes opencode-go/deepseek-v4-flash as model, contradicting D3 "reuse MODEL chain"; hermes.cjs ENOENT→127 vs RESEARCH P6 fail-fast HINT pre-check.
  affected_field: 17-01-PLAN.md Task 4 / Task 1
  suggested_fix: Use MODEL placeholder in template; add `command -v hermes` pre-check per P6.