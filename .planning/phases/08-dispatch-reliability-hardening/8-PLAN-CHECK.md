# Phase 8 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward, adversarial)
**Date**: 2026-08-21
**Phase**: 8 — Dispatch Reliability Hardening
**Plan(s) verified**: `08-01-PLAN.md` (8.1 + 8.2), `08-02-PLAN.md` (8.3)
**Status**: **ISSUES FOUND — 0 blocker(s), 1 warning(s), 2 info**

> Scope note: `08-01-PLAN.md` (8.1 debug-log visibility + 8.2 `MODE=pattern-map`) is **already implemented and committed** — confirmed against the current source (`scripts/gsd-dispatch.sh` has `pattern-map` at all four touch points, `--print-logs/--log-level` + `DEBUG_LOG_FILE`, by-name prompt verification; `prompts/pattern-map.md` exists as the 8th template; git log `1aab8bc b40c112 3804602`). It is therefore verified post-hoc as *delivering* its stated artifacts. `08-02-PLAN.md` (8.3 soft idle timeout) is the **pending** plan and receives full pre-execution scrutiny. Every line-number claim below was re-checked against the actual current source.
>
> This check supersedes the earlier `8-PLAN-CHECK.md`, which reviewed a *prior revision* of `08-02-PLAN.md` and reported B-1 (exit-code mapping) + W-1 (marker lifecycle) + I-1/2/3. All four were fixed in the current revision; they are re-confirmed resolved below, and this check adds one new finding (the `IDLE_POLL` vs unit-seam timing contradiction).

---

## 1. Coverage Summary

| Requirement | Plan | Task(s) | Covered? |
|---|---|---|---|
| 8.1 — Dispatch debug-log visibility (`--print-logs/--log-level` + separate `-debug.log`; liveness/stray/log-path unaffected) | 08-01 | Task 2 (flags + shared `LOG_TS` + stream split + `DISPATCH_LOG_LEVEL` validation + header/tail surfacing + additive liveness names) | ✅ (already shipped) |
| 8.2 — `MODE=pattern-map` (prompt template + four MODE touch points + debug tool + tests) | 08-01 | Task 1 (template + touch points + dry-run seam + stubbed-opencode E2E), Task 3 (by-name prompt check + install sync) | ✅ (already shipped) |
| 8.3 — Soft idle timeout (research → implementation layered under hard timeout → both test scenarios) | 08-02 | Task 1 (idle watcher + `DISPATCH_IDLE_TIMEOUT` + exit-125 mapping), Task 2 (validation + idle-kill + no-false-kill + `run_with_timeout` seam), Task 3 (docs delta + install sync) | ✅ (research delivered by `8-RESEARCH.md`); **one warning in Task 2 unit seam timing** |

All three ROADMAP requirements trace to concrete tasks. No zero-coverage requirement.

---

## 2. Success Criteria Traceability

| Phase 8 Success Criterion | Delivering plan/task | Covered? |
|---|---|---|
| 1. 派工失敗或卡住時，debug log 提供足夠的內部追蹤證據 | 08-01 Task 2 (debug log + surface); 08-02 Task 1 step 5 (liveness names the idle mechanism + distinct banner), Task 2 idle-kill asserts `-debug.log` exists | ✅ |
| 2. `gsd-dispatch MODE=pattern-map <phase>` 可正常運作，產出 PATTERNS.md | 08-01 Task 1 (+ Task 3 debug-tool awareness) | ✅ (shipped) |
| 3. 卡住的派工在軟性閾值內被偵測並終止（不再等 3600s） | 08-02 Task 1 (impl) + Task 2 (idle-kill test asserts **125** + banner + elapsed ≪ 3600s) | ✅ (production mechanism sound) |
| 4. 既有測試套件（50 斷言）+ 新增測試全數通過 | 08-02 Task 2 + plan `<verification>`; 08-01 Tasks 1/2/3 | ✅ (count verified = 50) |
| 5. 已安裝副本與 source 同步（`bash install.sh` 驗證） | 08-01 Task 3 step 3; 08-02 Task 3 step 3 | ✅ |

---

## 3. Dimension Results

| Dimension | Result |
|---|---|
| 1. Requirement Coverage | ✅ all 8.1/8.2/8.3 covered across the two plans |
| 2. Task Completeness | ✅ every task has files + specific action + automated verify + acceptance + done criteria, both plans |
| 3. Dependency Correctness | ✅ 08-02 `depends_on: 08-01`; intra-plan 1→2→3 acyclic; idle watcher correctly assumes 08-01's `DEBUG_LOG_FILE`/`LOG_TS` exist; no assumed-uncreated output |
| 4. Key Links / Wiring | ✅ template→MODE branch→output-discovery→next-step wired (verified in source); logs share `LOG_TS`; install copies `scripts/*`,`prompts/*` |
| 5. Scope Sanity | ✅ 3 tasks per plan (target 2–3) |
| 6. Success-Criteria Traceability | ✅ all 5 criteria traced; criterion #3 (idle detection/termination) is the one with a test-design caveat (W-1) |
| 7. Locked Decision Compliance | ✅ consistent with CONTEXT D-01 (08-01 = 8.1+8.2, 8.3 deferred), D-02 (dispatched execution), D-03 (pattern-map content); PROJECT.md has no contradicting L-decision |
| 8. Scope Reduction Detection | ✅ no “v1 / for now / placeholder / stub / not wired yet” applied to any required deliverable |
| 9. Verification Plan Quality | ⚠️ bash `-n` + full suites + both required scenarios + install `diff -q` are strong; **one unit-seam assertion (Task 2 step 4) is miscalibrated against the fixed 30s poll** (W-1) |
| 10. Fact-check load-bearing claims | ✅ all `08-02` line numbers verified correct against current source (`run_with_timeout` 60-86, log block 110-113, `DISPATCH_LOG_LEVEL` 116-124, invocation 336-343, banner 345-349, liveness 357-367, DRY_RUN 270-284, DEBUG-WORKFLOW 387-397/437-453, retry 54-60/72, install 46/58-63); no build-breaking mismatch |

---

## 4. Issues

### Blockers

None.

### Warnings

**W-1 (08-02 Task 2 step 4 / Task 1 step 2) — Fixed `IDLE_POLL=30` contradicts the isolated unit-seam test, which expects the idle watcher to fire at ≈1s inside a 3s hard timeout.**
`_idle_watch` is specified to “Poll every fixed `IDLE_POLL=30` seconds” with no knob to change it (“needs no user-facing knob in v1” — research Q4/Decision 4). But Task 2 step 4's seam test runs:
```
IDLE_SECS=1 IDLE_LOG_FILES="$TMP/inert.log" IDLE_MARKER="$TMP/.idle-fired" run_with_timeout 3 sleep 30
```
and asserts rc **125**, marker present, elapsed **≈1s (≪ 30s)**. With the first idle poll at t=30s and a **hard timeout of 3s**, the hard watcher TERMs `sleep` at t=3s → `wait` returns raw 143 → the marker has *not* been written yet (idle watcher hasn't polled) → the corrected 143→124/125 block maps to **124**. So the seam would actually return 124 at ≈3s, not 125 at ≈1s — its own acceptance criterion (Task 2 AC#5) cannot pass as written. The related no-false-kill E2E (stub writes a marker every 2s for 12s) finishes at 12s, *before* the first 30s poll, so it never truly exercises “watcher observes sustained growth and declines to fire” — weaker coverage than intended.
- **Why not a blocker**: the *production* mechanism is sound — with the real 3600s hard timeout and default 600s idle, the idle watcher fires at the 30s poll long before 3600s, and the E2E idle-kill test still returns 125 correctly. The defect is confined to a miscalibrated test assertion, not to shipped behavior.
- **fix_hint**: make `IDLE_POLL` env-overridable (default 30), e.g. `IDLE_POLL="${IDLE_POLL:-30}"` read inside `_idle_watch`; set `IDLE_POLL=1` (or `>=` a value < the hard timeout) in the Task 2 seam and no-false-kill tests so the watcher actually polls during the run. Alternatively raise the seam's hard timeout to `run_with_timeout 60 sleep 30` so a 30s poll can fire before it. Update Task 1 step 2 to permit a testable poll interval (either env-overridable or stated as “first check immediate, then every 30s”).

### Info

**I-1 — Internal anti-corollary about `.idle-fired` and the stray check.** The 08-02 threat-model row T-08-301 says the marker is “already covered by the `OPENCODE_SELF` stray-file regex and `*.log` gitignore,” while Task 1 step 3 correctly says it “has no `.log` extension, and is therefore NOT covered by `*.log` gitignore nor the tracked-only `OPENCODE_SELF` stray check.” The Task 1 statement is the accurate one: `OPENCODE_SELF` only filters `git diff --name-only` (tracked modifications), and the runtime-created `.idle-fired` is untracked, so it would not be caught. No functional impact because Task 1 enforces marker cleanup (entry clear + post-decision `rm` + cleanup-path clear), so no `soldier-logs/.idle-fired` survives a dispatch. **fix_hint**: align the threat-model wording with Task 1 step 3 rather than claiming regex coverage.

**I-2 — No-false-kill scenario is weaker than its label.** As described in W-1, the “log keeps growing” stub exits (12s) before the first idle poll (30s), so the test verifies “a quickly-finishing process isn't killed,” not “a process whose log keeps growing across multiple polls isn't killed.” **fix_hint**: lower `IDLE_POLL` in that test (per W-1) so at least one poll observes sustained growth, or extend the stub's activity window past a poll.

> **Resolved from the prior revision (re-confirmed).** B-1 (idle-exit mapping unreachable): current Task 1 step 3 makes the idle decision while `exit_code` is still raw 143 and the marker still exists, *before* any 124 coercion, with full marker lifecycle — fixed. W-1 (marker lifecycle): now specifies entry-clear + write-on-fire + consume-`rm` + cleanup-path-clear — fixed. I-1 (stale “44” count): now litigates “50 (31+7+5+7)” — correct. I-2 (empty-arg `kill`): now uses `${idle_watcher_pid:+-TERM "$idle_watcher_pid"}` — fixed. I-3 (stale “Plans: 1 plan”): ROADMAP now reads “Plans: 2 plans” — fixed.

---

## 5. Recommendation

**Ready to execute** (0 blockers). The two-plan, three-requirement structure fully covers the phase and all five success criteria; `08-01` is already shipped and byte-in-sync, and `08-02`'s design (uniform 600s default, `0`-disables escape hatch, exit-125 via `.idle-fired` marker written before the 143→124 coercion, byte-size polling of both logs, `dispatch-with-retry.sh` untouched) is sound and consistent with `8-RESEARCH.md` and the locked CONTEXT decisions. Every pinned line number was verified against the actual source.

Apply **W-1** before executing `08-02` (make `IDLE_POLL` env-overridable, or raise the seam's hard timeout, so the unit seam can genuinely exercise the idle path) and fold in the two Info cleanups (align the threat-model marker-coverage wording; strengthen the no-false-kill scenario with a faster poll). These are small, localized corrections to test harness and doc text — the implementation design and success-criteria wiring need no change. After W-1, re-run the check for a clean `08-02` green.
