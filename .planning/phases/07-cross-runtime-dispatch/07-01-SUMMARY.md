# Plan 07-01 Summary — gsd-dispatch.sh Core Hardening (tracer)

**Phase**: 07 — Cross-Runtime Dispatch Robustness
**Plan**: 01 (Wave 1, tracer)
**Status**: ✅ Complete (2026-08-20)
**Commits**: `d8fe50d`, `29e80dc`, `e386e18`

## What was built

### `scripts/gsd-dispatch.sh`

| Change | Decision | Purpose |
|---|---|---|
| Git-root auto-detection: `_GSD_RUNTIME_ROOT="${RUNTIME_DIR:-$(git rev-parse --show-toplevel 2>/dev/null \|\| pwd)}"` then `TARGET_DIR="${TARGET_DIR:-$_GSD_RUNTIME_ROOT}"` | D-01, D-08 | Cross-project dispatch now resolves the target automatically with precedence `TARGET_DIR-env > RUNTIME_DIR > git-root > pwd`; TARGET_DIR still wins when set |
| `LOG_DIR` moved to `${TARGET_DIR}/.planning/soldier-logs` | D-04 | Logs land in the dispatched project, not gsd-addon |
| `extract_phase_section()` awk broadened to `$0 ~ "^##+ Phase " phase "[:.]"` with section-end `found && /^##+ Phase /` | D-03 | Both H2 (`## Phase N:`, gsd-addon's own ROADMAP) and H3 (`### Phase N:`, GSD-standard/soapwavehealing) headers are matched; `[:.]` anchors prevent Phase 3 matching Phase 30 |
| `mkdir -p "$LOG_DIR"` relocated after pre-flight validation | D-03, D-04 | No `.planning/soldier-logs` is created under an invalid target |
| `DISPATCH_DRY_RUN` seam | — | Prints `DRY_RUN: TARGET_DIR/LOG_DIR/PHASE/MODE/PHASE_SECTION_LINES` and `exit 0` before any opencode call or dir creation; additive, default behavior unchanged |
| Unknown-flag rejection (`[[ "${1:-}" == --* ]]`) right after `--help`/`-h` | D-02, A2 | Rejects LLM-invented flags (`--cwd`, `--plan`, `--target`) with a `HINT:` line |
| PHASE-format regex (`^[0-9]+(\.[0-9]+)?$`) after the empty-PHASE check | D-02, D-06 | Non-numeric phases fail with examples (`3`, `6.2`) + `HINT:` |
| ROADMAP existence check (`.planning/ROADMAP.md`) | D-03 | Non-GSD targets fail fast with `HINT: TARGET_DIR=/path/to/project` guidance |
| PHASE-defined-in-ROADMAP check (reuses `extract_phase_section`, lists available phases on failure) | D-03, D-06 | Undefined phases stop before dispatch |

### `tests/test-gsd-dispatch.sh` (new)

Standalone bash suite (21 assertions, no bats): auto-detection (canonical-path aware for macOS `/var`→`/private/var`), TARGET_DIR override, LOG_DIR routing, H2+H3 dual-header extraction, dry-run side-effect freeness, flag rejection, format rejection, wave-notation pass, `--help`/`-h` ordering guard, non-GSD/undefined-phase rejection. All PASS.

## Deviations

None material. Minor: the H3 test fixture was extended with a `### Phase 6.2:` header so the wave-notation dry-run assertion stays valid after Task 3's PHASE-defined check; header comments in the script were updated to document the new resolution precedence, `RUNTIME_DIR`, and `DISPATCH_DRY_RUN` (same file, documentation only).

## Verification

```bash
bash -n scripts/gsd-dispatch.sh
bash tests/test-gsd-dispatch.sh   # 21 PASS / 0 FAIL
```