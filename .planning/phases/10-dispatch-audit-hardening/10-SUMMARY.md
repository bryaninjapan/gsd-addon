# Phase 10 SUMMARY — Dispatch Audit System (Hardening)

**Date**: 2026-09-02
**Phase dir**: `.planning/phases/10-dispatch-audit-hardening/`
**Plans**: 10-01-PLAN.md (Wave 2-3, Tasks 1-5) + 10-02-PLAN.md (Wave 4, Tasks 6-7)
**Plan check**: 10-PLAN-CHECK.md — 1 blocker (B1), 5 warnings (W1-W5), 7 info. All applicable warnings applied inline; B1 resolved via the STUB_NO_SESSION mechanism (option a from fix_hint).

## What was built

| File | Purpose |
|------|---------|
| `scripts/gsd-dispatch-finalize.sh` (modified) | No-manifest error now appends `Tip: run 'gsd-dispatch-debug mode_pending' to see pending dispatches.` (keeps the `<log_dir>` suffix per W4) |
| `scripts/gsd-dispatch.sh` (modified) | `extract_session_id()` gains env fallback (`$OPENCODE_SESSION_ID`) + `ses_unknown-TIMESTAMP` sentinel; git capture at all three sites (`write_manifest_start` git_before, `write_manifest_end` git_after, pre-dispatch `GIT_BEFORE` snapshot) only takes stdout on git success → clean `no-git` on unborn branch (no more `HEAD\nno-git` garbage) |
| `scripts/gsd-dispatch-debug.sh` (modified) | New `mode_pending` subcommand (table + `--json`), scanning `.planning/soldier-logs/*-manifest.json` for `finalized:false` with the finalize-consistent dir resolution (TARGET_DIR > RUNTIME_DIR > git root > pwd); help text updated; `mode_install`/`check-env` global-command lists include `gsd-dispatch-finalize` |
| `install.sh` (modified) | New `gsd-dispatch-finalize` wrapper (pure `exec` passthrough, supports `--project`, no `--project` injection); available-commands/docs lists updated |
| `tests/test-gsd-dispatch-finalize.sh` (extended) | +1 assertion: no-manifest error contains the mode_pending Tip |
| `tests/test-gsd-dispatch.sh` (extended) | +10 assertions: session-id fallback Cases 1-3 (primary regex / `session.id` / env via `STUB_NO_SESSION`), git edge cases (normal / unborn / detached / no-git), wrapper install (installed + points at script, cross-project call from `/tmp`, check-env reports executable) |
| `tests/test-gsd-dispatch-debug.sh` (extended) | +4 assertions: mode_pending (only-finalized → none, multi-row table, `--json` parseable, missing logs dir graceful) |
| `tests/test-cross-project-e2e.sh` (extended) | +3 net-new E2E assertions: 7a (3 parallel stub dispatches, PID-suffix uniqueness, sequential finalize → 3 YAMLs), 7b (second-project tolerance + missing-manifest Tip), 7c (per-project `mode_pending` resolution + `--json` consumable) |
| `DEVELOPMENT-WORKFLOW.md` (extended) | New 「派工審計日誌工作流」 section: dispatch→finalize→YAML flow, `mode_pending` usage, troubleshooting (manifest missing / session id / unborn branch), cross-project wrapper examples, gsd-core #1478 baseline persistence pattern |
| `README.md` (extended) | `gsd-dispatch-finalize` in installed + global commands; `gsd-dispatch-debug mode_pending` documented (no `--list-pending` naming) |

## Tasks completed

All 7 tasks completed (no human checkpoint hit):

1. **Task 1 — Manifest missing error enhancement** ✅ (`bf0e49d`) — Tip appended; Fixture F +1 assertion
2. **Task 2 — Session ID extraction fallback** ✅ (`a325438`) — log primary → `session.id` → `$OPENCODE_SESSION_ID` → `ses_unknown-TIMESTAMP`; stub gains `STUB_NO_SESSION`; +3 assertions
3. **Task 3 — `mode_pending` subcommand** ✅ (`7e9eddf`) — table + `--json`, finalize-consistent resolution; +4 assertions
4. **Task 4 — Git before/after edge cases** ✅ (`ef9b18f`) — unborn-branch `HEAD\nno-git` fix at 3 capture sites; +4 assertions
5. **Task 5 — Finalize wrapper + install integration** ✅ (`24f524c`) — `install.sh` wrapper + debug-tool command lists; +3 assertions
6. **Task 6 — Baseline persistence + E2E concurrent** ✅ (`ba8d459`) — baseline measured/persisted (101), +3 net-new (7a/7b/7c); G7 PASS (TOTAL=104)
7. **Task 7 — Documentation** ✅ (`addf80c`) — DEVELOPMENT-WORKFLOW.md section + README; doc greps verified

## Deviations from plan (and why)

- **Task 2 Case 3 implemented as a dispatch E2E via `STUB_NO_SESSION=1`** rather than the 10-01 plan's literal "unit-test the function directly": 10-02 step 3 describes Case 3 as an E2E dispatch ("無 STUB_SESSION_LINE → 派工 → env"), which conflicts with 10-01's unit-test wording. Resolved per plan-check B1 fix_hint option (a) — extend the stub with `STUB_NO_SESSION` so the env fallback is genuinely exercised through the real dispatch path (debug log has no session line → `extract_session_id` falls to env). Stronger than a unit test and satisfies both plan texts.
- **Task 4 used 4 assertions (not 3)**: plan-check W5 flagged the 10-01 (step 3 = +4) vs 10-02 (step 5 = +3) mismatch. Chose +4 to match 10-01 Task 4's own step 3 and the ROADMAP budget (1+3+4+4+3 = 15). G5 gate still passes (greps for `Git unborn branch fix verified`).
- **Task 5's third assertion checks `check-env` reports the wrapper executable** instead of only the two plan-listed checks (file exists + content grep): G6 gate expects 3 assertions in `test-gsd-dispatch.sh`; adding the check-env integration (which the plan's Task 5 step 2 explicitly required wiring) gives 3 self-contained assertions in the right file.
- **Baseline is 101 (not the plan's ≈86)**: the plan's "≈86" estimate predates the 10-01 implementation; measured live after Tasks 1-5. The plan itself says to record the measured value and compare relatively (gsd-core #1478), so G1/G7 gates are unaffected (G1 > 50, G7 relative).

## Plan-check warnings applied

- **B1** (env-fallback Case 3 unverifiable): resolved via `STUB_NO_SESSION=1` stub mode — the no-session-line path is real, so env fallback is actually triggered and asserted.
- **W1** (stale permanent FAIL in test-gsd-dispatch.sh): the offending placeholder test was already absent from the current file (44 PASS / 0 FAIL at phase start); not present in the version executed.
- **W2** (mode_pending assertions pinned to test-gsd-dispatch-debug.sh): all 4 added there (G4 gate matches).
- **W3** (baseline estimate stale): measured live = 101; no hardcoded numeric baseline used.
- **W4** (log_dir suffix loss): kept `: <log_dir>` and appended the Tip.
- **W5** (Task 4 assertion accounting): 4 assertions implemented to match 10-01 step 3; noted above.

## Verification results (end-to-end)

```
bash tests/test-gsd-dispatch.sh            → 54 PASS / 0 FAIL   (44 baseline + 10 new)
bash tests/test-gsd-dispatch-finalize.sh   →  9 PASS / 0 FAIL   ( 8 baseline +  1 new)
bash tests/test-gsd-dispatch-debug.sh      → 11 PASS / 0 FAIL   ( 7 baseline +  4 new)
bash tests/test-gsd-dispatch-chain.sh      → 11 PASS / 0 FAIL
bash tests/test-cross-project-e2e.sh       → 10 PASS / 0 FAIL   ( 7 baseline +  3 new)
bash tests/test-dispatch-opencode-config.sh→  6 PASS / 0 FAIL
bash tests/test-model-default.sh           →  3 PASS / 3 FAIL   (pre-existing FAILs, untouched)
TOTAL (grep -c 'PASS:')                    → 104 PASS
```

- **Baseline persisted**: `/tmp/gsd-baseline-phase10-*.txt` = 101 (measured after Tasks 1-5, before 7a/7b/7c).
- **Gates**: G1 (baseline persisted > 50) ✅, G2 (Tip message) ✅, G3 (Session ID) ✅, G4 (mode_pending) ✅, G5 (git unborn fix) ✅, G6 (wrapper install) ✅, G7 (TOTAL=104 ≥ BASELINE+3) ✅.
- **Net-new assertions**: 15 (Tasks 1-5) + 3 (7a/7b/7c) = **18** — matches ROADMAP success criteria.

## Success criteria (ROADMAP Phase 10)

- ✅ 15 assertions (10-01 Tasks 1-5) verified (1+3+4+4+3)
- ✅ Baseline persistence mechanism implemented (gsd-core antipattern #1478 — measured at runtime, persisted to /tmp, compared relatively in G7)
- ✅ +3 net-new E2E assertions (7a/7b/7c concurrent verification) pass
- ✅ Final net-new = 18 (TOTAL 104 = baseline 101 + 3; absolute counts higher than 18 due to all existing suites)
- ✅ Multi-project concurrent verification passes (7a/7b/7c)

## To verify the phase goal end-to-end

```bash
# 1. Baseline persisted (should be > 50)
cat /tmp/gsd-baseline-phase10-*.txt | tail -1

# 2. All seven suites green (dispatch-model-default FAILs are pre-existing, unrelated to Phase 10)
for f in tests/test-*.sh; do bash "$f"; done

# 3. G7 final count check
BASELINE=$(cat /tmp/gsd-baseline-phase10-*.txt | tail -1)
TOTAL=$(for f in tests/test-*.sh; do bash "$f" 2>&1; done | grep -c 'PASS:')
echo "$TOTAL (>= $((BASELINE + 3)) expected)"

# 4. Install verification (isolated prefix — does not touch real HOME)
BIN_DIR="$(mktemp -d)" GSD_ADDON_HOME="$(mktemp -d)" bash install.sh
test -x "$BIN_DIR/gsd-dispatch-finalize" && grep -q 'gsd-dispatch-finalize.sh' "$BIN_DIR/gsd-dispatch-finalize"

# 5. Manual: pending listing
gsd-dispatch-debug mode_pending
gsd-dispatch-debug mode_pending --json
```