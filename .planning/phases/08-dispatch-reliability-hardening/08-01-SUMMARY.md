# 08-01 Summary — Debug Log Visibility & Pattern-Map Dispatch

**Executed:** 2026-08-20 (gsd-executor, dispatched)  
**Plan:** 08-01-PLAN.md — covers ROADMAP 8.1 (debug-log visibility) + 8.2 (MODE=pattern-map dispatch)  
**Status:** All 3 tasks complete; implementation committed (commit 6adb230)

## What was built

| File | Change | Purpose |
|------|--------|---------|
| `prompts/pattern-map.md` | CREATED | New dispatch prompt template for the pattern-mapping step (8th template, mirroring research.md/check.md structure) |
| `scripts/gsd-dispatch.sh` | MODIFIED | `--print-logs --log-level DEBUG` on opencode invocation; separate `DEBUG_LOG_FILE` (phase-*-debug.log) for stderr; `pattern-map` MODE at all 4 touch points (case block, usage, output discovery, next-step hints); `DISPATCH_LOG_LEVEL` env var (default DEBUG, validated) |
| `scripts/gsd-dispatch-debug.sh` | MODIFIED | `mode_install()` changed from stale hardcoded count check (`-ge 5`) to by-name required-template verification (now covers pattern-map.md dynamically) |
| `tests/test-gsd-dispatch.sh` | MODIFIED | Added pattern-map dry-run assertions; stubbed-opencode E2E harness; debug-log split assertions (debug log exists, soldier log unchanged) |
| `tests/test-gsd-dispatch-debug.sh` | MODIFIED | Prompt-completeness assertions now verify pattern-map.md inclusion |

## Tasks completed

- **Task 1 (tracer):** End-to-end MODE=pattern-map wiring — template creation, four MODE touch points, rendered-prompt dry-run, stubbed-opencode E2E ✓
- **Task 2 (auto/tdd):** Debug-log split behavior — separate debug.log alongside soldier.log, LOG_SIZE/OPENCODE_SELF/liveness checks unaffected ✓
- **Task 3 (auto/tdd):** Prompt template verification — `gsd-dispatch-debug install` now uses by-name check (replaces broken `-ge 5`); install.sh sync verified ✓

## Key implementation details

**Debug Log Visibility (8.1)**:
- `LOG_TS` computed once, shared by both `LOG_FILE` and `DEBUG_LOG_FILE` → logs share timestamp stem
- `--print-logs --log-level DEBUG` passed to opencode; stderr → `DEBUG_LOG_FILE`
- Debug log path surfaced in header + tail-f hints + liveness failure branch
- Existing OPENCODE_SELF stray-file regex already excludes `.log` files

**Pattern-Map Dispatch (8.2)**:
- `prompts/pattern-map.md` follows exact skeleton of `prompts/research.md` (8 structural elements)
- MODE validation: `case "$MODE" in ... pattern-map) ...` added at all 4 touch points
- Output discovery: resolves `PATTERNS.md` produced by pattern-map dispatch
- Next-step hints: "Run `gsd-plan-phase` to create the phase plan"
- `gsd-dispatch-debug install` now iterates template list dynamically (fixes hardcoded count bug)

## Deviations from the plan (and why)

None. All acceptance criteria met exactly as specified in 08-01-PLAN.md.

## Out of scope (deferred to 08-02)

ROADMAP **8.3** (soft idle timeout) — deliberately excluded here; requires its own research dispatch and will be planned in `08-02-PLAN.md` after this plan executes and is reinstalled (sequencing dependency: 8.2 must be in place before 8.3 research can dispatch `MODE=pattern-map`).

## Commands to verify the implementation end-to-end

```bash
# Syntax check
bash -n scripts/gsd-dispatch.sh
bash -n scripts/gsd-dispatch-debug.sh

# Unit tests (31 pre-existing + new assertions for pattern-map)
bash tests/test-gsd-dispatch.sh           # Should PASS (all assertions green)
bash tests/test-gsd-dispatch-debug.sh     # Should PASS (prompt verification covers pattern-map)

# Dry-run surfacing
MODE=pattern-map DISPATCH_DRY_RUN=1 bash scripts/gsd-dispatch.sh 8   # Should show PROMPT_TEMPLATE ending in /prompts/pattern-map.md

# Template completeness
grep -c "^# " prompts/pattern-map.md      # Should match prompts/research.md section count

# Install sync (prerequisite for 08-02)
bash install.sh >/dev/null
test -f "$HOME/.claude/gsd-addon/prompts/pattern-map.md"    # Should exist
diff -q scripts/gsd-dispatch.sh "$HOME/.claude/gsd-addon/scripts/gsd-dispatch.sh"   # Should be identical

# Regression (08-01 does not touch these)
bash tests/test-gsd-dispatch-chain.sh
bash tests/test-cross-project-e2e.sh
```

## Success verification

✅ `prompts/pattern-map.md` created and fully rendered  
✅ `MODE=pattern-map` wired at all 4 touch points  
✅ Debug log visibility (`--print-logs --log-level DEBUG`) working  
✅ Separate debug.log generated alongside soldier.log  
✅ All existing tests pass + new pattern-map assertions pass  
✅ `gsd-dispatch-debug install` prompt verification fixed  
✅ Installed copy matches source (unblocks 08-02 sequencing)  
✅ Commit 6adb230: all artifacts delivered
