# Plan 07-03 Summary — gsd-dispatch-debug.sh Cross-Project Mode

**Phase**: 07 — Cross-Runtime Dispatch Robustness
**Plan**: 03 (Wave 2)
**Status**: ✅ Complete (2026-08-20)
**Commit**: `c7935ae`

## What was built

### `scripts/gsd-dispatch-debug.sh`

| Change | Decision | Purpose |
|---|---|---|
| `mode_cross_project()` (new) | D-07 | Read-only 5-item checklist: (1) TARGET_DIR env setting, (2) git root via `git -C "$TD" rev-parse --show-toplevel`, (3) `.planning/ROADMAP.md` presence, (4) PHASE correspondence matching gsd-dispatch.sh's dual-header `^##+ Phase <PHASE>[:.]` matcher (only when a PHASE arg is given), (5) log-dir accessibility. Ends with a 建議 block with `HINT:` lines; returns 1 if any check failed |
| `cross-project)` dispatch-table arm calling `mode_cross_project "${2:-}"` + help entry + default `diagnose` troubleshooting line | D-07 | The mode is first-class, discoverable, and routed (not the usage fallback) |
| `mode_status` / `mode_logs` log path derived from `${TARGET_DIR:-$HOME/.claude/gsd-addon}` | D-04 reconciliation, D-08 | Cross-project logs (now under `<TARGET_DIR>/.planning/soldier-logs` per plan 07-01) are findable with `TARGET_DIR=/path gsd-dispatch-debug logs`; default behavior unchanged when TARGET_DIR is unset |

### `tests/test-gsd-dispatch-debug.sh` (new)

Standalone bash suite (5 assertions, no bats): routability of `cross-project` (header shown, not the usage fallback), fixture path + ROADMAP surfacing under `TARGET_DIR=<fixture>`, D-04 log lookup surfacing the fixture's `phase-1-test.log`, and `cross-project` discoverability in both help/usage and default diagnose output.

## Deviations

None material. `mode_diagnose` was given a 4th troubleshooting line referencing `gsd-dispatch-debug cross-project <phase>` — the plan left it optional for `mode_diagnose` to surface the mode, and the plan's Task 2 verify command (`bash scripts/gsd-dispatch-debug.sh 2>&1 | grep -q 'cross-project'`) invokes the tool with no args (default `diagnose`), so this line is what makes that verify meaningful. It is consistent with the plan's Architecture Decision 2 (debug tool as first-level support) and does not add `cross-project` to the aggregate calls it runs.

## Verification

```bash
bash -n scripts/gsd-dispatch-debug.sh
bash scripts/gsd-dispatch-debug.sh 2>&1 | grep -q 'cross-project'
bash tests/test-gsd-dispatch-debug.sh   # 5 PASS / 0 FAIL
```