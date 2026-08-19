# Phase 07 Summary — Cross-Runtime Dispatch Robustness

**Phase**: 07 — Cross-Runtime Dispatch Robustness
**Status**: ✅ Plans 01-03 complete + 04 Tasks 1-2 complete | ⏳ Plan 04 Task 3 (human checkpoint) blocked
**Date**: 2026-08-20
**Commit range**: `fe3c3d4..d8084fe` (baseline HEAD before Phase 7 execution)

## What was built

### Scripts (modified)

| File | Purpose |
|------|---------|
| `scripts/gsd-dispatch.sh` | Dispatcher now auto-detects the target project (RUNTIME_DIR > TARGET_DIR-env > git root > pwd), rejects invented flags and malformed phases with `HINT:` lines, validates the target is a GSD project with the requested phase defined, routes logs under `<TARGET_DIR>/.planning/soldier-logs`, and exposes a `DISPATCH_DRY_RUN` seam; dual-header (H2/H3) ROADMAP parsing |
| `scripts/gsd-dispatch-chain.sh` | Chain validation reports file count + total size on success and prints a 診斷下一步 block with `gsd-dispatch-debug logs/check-env/diagnose` HINT: lines on failure; fail-fast preserved |
| `scripts/gsd-dispatch-debug.sh` | New `cross-project` diagnostic mode (5-item read-only checklist with HINT: remediation), wired into dispatch table + help + default diagnose; `status`/`logs` honor TARGET_DIR so cross-project logs are findable |

### Tests (new)

| File | Purpose |
|------|---------|
| `tests/test-gsd-dispatch.sh` | 21 assertions: auto-detection, TARGET_DIR override, log routing, H2+H3 extraction, dry-run side-effect freeness, flag/format rejection, usage ordering, non-GSD/undefined-phase rejection |
| `tests/test-gsd-dispatch-chain.sh` | 11 assertions: missing-TARGET_DIR / missing-.planning guards + per-arm structural checks (gsd-dispatch-debug refs, du size, exit-1 preservation) |
| `tests/test-gsd-dispatch-debug.sh` | 5 assertions: cross-project routability, fixture path/ROADMAP surfacing, D-04 log lookup, help discoverability |
| `tests/test-cross-project-e2e.sh` | 7 assertions: fixture E2E + conditional real-soapwavehealing E2E via DISPATCH_DRY_RUN (auto-detect root, LOG_DIR routing, Phase 3 defined; no writes/opencode) |

### Docs

| File | Purpose |
|------|---------|
| `DEVELOPMENT-WORKFLOW.md` | New 跨專案派工（自動偵測專案根目錄） section: resolution precedence, fail-fast validation, HINT: convention, TARGET_DIR-based logging, DISPATCH_DRY_RUN; updated stale log-path references |

## Tasks completed

- 07-01 Task 1 (tracer): auto-detection + log routing + dual-header awk + dry-run seam — commit `d8fe50d`
- 07-01 Task 2: unknown-flag guard + PHASE regex — commit `29e80dc`
- 07-01 Task 3: ROADMAP presence + phase-defined pre-flight — commit `e386e18`
- 07-02 Task 1: chain size reporting + failure diagnostics — commit `d351d00`
- 07-02 Task 2: chain test suite — `d351d00`
- 07-03 Task 1: mode_cross_project() — commit `c7935ae`
- 07-03 Task 2: dispatch table/help wiring + TARGET_DIR-aware status/logs — `c7935ae`
- 07-03 Task 3: debug tool test suite — `c7935ae`
- 07-04 Task 1: cross-project E2E test — commit `fa83e56`
- 07-04 Task 2: DEVELOPMENT-WORKFLOW.md docs — commit `d8084fe`

Plan summaries written: `07-01-SUMMARY.md`, `07-02-SUMMARY.md`, `07-03-SUMMARY.md`.

## Blocked checkpoint

- **07-04 Task 3 (human-verify, blocking): live cross-runtime dispatch into soapwavehealing.** The one thing no automated test can cover: a real `opencode run` into soapwavehealing without a manual TARGET_DIR. All read-only prerequisites are verified green (see below).

### What the human needs to do

1. **Confirm auto-detection resolves correctly (safe, read-only)** ✅ already verified by executor:
   ```bash
   cd /Users/bryan/Documents/soapwavehealing && env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_DRY_RUN=1 gsd-dispatch 3
   # DRY_RUN: TARGET_DIR=/Users/bryan/Documents/soapwavehealing
   # DRY_RUN: LOG_DIR=/Users/bryan/Documents/soapwavehealing/.planning/soldier-logs
   # DRY_RUN: PHASE_SECTION_LINES=12
   ```

2. **Confirm the original bad command is rejected (safe)** ✅ already verified by executor:
   ```bash
   cd /Users/bryan/Documents/soapwavehealing && env -u RUNTIME_DIR -u TARGET_DIR gsd-dispatch --cwd
   # ✗ FAIL: gsd-dispatch 不接受旗標作為第一個參數 --cwd
   # HINT: gsd-dispatch <phase> [model] ...（no opencode launched）
   ```

3. **⚠️ Run the live cross-runtime E2E (the blocking gate):**
   ```bash
   cd /Users/bryan/Documents/soapwavehealing && env -u RUNTIME_DIR -u TARGET_DIR MODE=research gsd-dispatch 3
   ```
   Confirm: banner 目標專案 shows soapwavehealing, and the log lands at
   `/Users/bryan/Documents/soapwavehealing/.planning/soldier-logs/phase-3-*.log`.
   > **Environment note:** your shell exports `TARGET_DIR=/Users/bryan/Documents/gsd-addon`; the `env -u TARGET_DIR` prefix (or `unset TARGET_DIR`) is REQUIRED for this run to actually exercise auto-detection — without it, TARGET_DIR wins by design (D-08) and the dispatch would go to gsd-addon.

4. **Run the cross-project diagnostic (safe, read-only)** ✅ already verified by executor:
   ```bash
   cd /Users/bryan/Documents/soapwavehealing && env -u RUNTIME_DIR -u TARGET_DIR gsd-dispatch-debug cross-project 3
   # all checklist items green; exit 0
   ```

Also re-run the full automated suite (no opencode) to confirm the delivery end-to-end:

```bash
cd ~/Documents/gsd-addon
bash -n scripts/gsd-dispatch.sh && bash -n scripts/gsd-dispatch-chain.sh && bash -n scripts/gsd-dispatch-debug.sh
bash tests/test-gsd-dispatch.sh
bash tests/test-gsd-dispatch-chain.sh
bash tests/test-gsd-dispatch-debug.sh
bash tests/test-cross-project-e2e.sh
```

**Resume signal:** type "approved" once step 3 confirms the banner targets soapwavehealing and the log lands under soapwavehealing/.planning/soldier-logs (steps 1, 2, 4 are already verified green).

## Deviations from plan

1. **07-03 Task 2 verify command**: the plan's verify ran `bash scripts/gsd-dispatch-debug.sh 2>&1 | grep -q 'cross-project'` with no args, which enters default `diagnose` mode (never mentions cross-project). Fixed by adding a 4th troubleshooting line to `mode_diagnose` mentioning `gsd-dispatch-debug cross-project <phase>` — plan-allowed (it was optional whether mode_diagnose surfaces the mode) and consistent with Decision 7's first-support-tool intent.
2. **07-02 Task 1** `TOTAL_SIZE` computed via `du -ch ... | tail -1 | cut -f1` per plan verbatim; chain test slices arms by awk instead of `grep -A<N>` for stronger per-arm coverage.
3. **07-01 header comments** in gsd-dispatch.sh updated to document the new resolution precedence, RUNTIME_DIR, and DISPATCH_DRY_RUN (same file, documentation only).
4. **Test fixtures**: 07-01 H3 fixture gained a `### Phase 6.2:` header so the wave-notation dry-run assertion remains valid after the PHASE-defined check was added.
5. **Environmental caveat (not a code deviation)**: `TARGET_DIR` is globally exported in the user's shell to gsd-addon; documented in the checkpoint instructions so the human unset it for the live auto-detection test.