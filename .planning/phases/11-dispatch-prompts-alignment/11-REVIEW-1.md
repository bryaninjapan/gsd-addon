---
status: issues_found
files_reviewed: 12
critical: 0
high: 0
medium: 1
low: 4
total: 5
iteration: 1
max_iterations: 3
---

# Phase 11 Code Review Report
**Date / Reviewer / Commit range reviewed**
2026-09-03 / gsd-code-reviewer / `9b9fea2..a2f68e9` (6 commits: c7e74db, e3f906d, 2d1df44, 597e74d, 8b4e5d0, a2f68e9)

## Summary
[0 CRITICAL, 0 HIGH, 1 MEDIUM, 4 LOW]

Scope reviewed: `scripts/gsd-dispatch.sh` (config plumbing, iteration auto-inference, `build_prompt` substitutions, find glob widening), `prompts/check.md`, `prompts/code-review.md`, `prompts/execute.md`, `tests/test-dispatch-config-block.sh` (new), `tests/test-model-default.sh` (cleanup), `DEVELOPMENT-WORKFLOW.md`, and the doc write-backs (`11-CONTEXT.md`, `11-REQUIREMENT.md`, ADR-0002, `12-01-PLAN.md`, deleted stale `11-SUMMARY.md`).

Verified against real gsd-core consumers, not just the repo's own strings:
- `~/.claude/gsd-core/workflows/execute-phase.md:1225` `REVIEW_FILE="${PHASE_DIR}/${PADDED}-REVIEW.md"` + `:1226` `status:` gate (`clean`/`skipped`/empty pass) — confirmed.
- `~/.claude/gsd-core/workflows/code-review.md:515` `REVIEW_PATH="${PHASE_DIR}/${PADDED_PHASE}-REVIEW.md"` — confirmed.
- `~/.claude/gsd-core/templates/summary.md` `key-files`/`requirements-completed`(REQUIRED)/`coverage`/`status: complete|halted` — confirmed; the execute.md schema matches.
- `~/.claude/gsd-core/references/revision-loop.md:46` `## Issues` YAML contract (dimension/severity/finding/affected_field/suggested_fix) — confirmed.

Verified runtime behavior (working tree):
- `tests/test-dispatch-config-block.sh`: 8/8 PASS.
- All 3 modes dry-run: `PROMPT_PLACEHOLDERS_LEFT=0`, `CONFIG_BLOCK_LINES=7`, iteration default/auto-inference path correct.
- Existing suites pass except `test-gsd-dispatch.sh` which fails identically at base commit `9b9fea2` (57/1) — pre-existing, environment-caused (see LOW-4), not a Phase 11 regression.
- Edge cases: `DISPATCH_ITERATION=0` accepted (see LOW-3); nonexistent TARGET_DIR correctly rejected by pre-existing validation; iteration inference works for a 2-digit phase and increments correctly on existing versioned files.

## Issues

### CRITICAL
None.

### HIGH
None.

### MEDIUM

- **`prompts/code-review.md:57`, `prompts/check.md:50`, `scripts/gsd-dispatch.sh:306`** — Single-digit phase (1-9) alignment gap with gsd-core zero-padding: the prompts instruct writing `{{PHASE}}-REVIEW.md` / `{{PHASE}}-PLAN-CHECK.md`, but gsd-core reads the canonical REVIEW at a **zero-padded** deterministic path (`PADDED=$(printf "%02d" ...)`, `execute-phase.md:1225` → `08-REVIEW.md`). For phases 1-9, `{{PHASE}}`=8 produces `8-REVIEW.md`; gsd-core finds nothing, `REVIEW_STATUS` is empty, and the gate **silently treats the phase as clean without a review** — exactly the silent-clean failure mode this phase exists to prevent. Same root cause breaks R3.2 iteration auto-inference (`-path "*/${PHASE}-*"` cannot match zero-padded dirs like `03-dispatch-source-install-drift/`, so 1-9 phases always infer iteration=1). The repo already shows the mixed state (`3-PLAN-CHECK.md` vs `03-REVIEW.md`). Documented as a caveat in `DEVELOPMENT-WORKFLOW.md` but shipped with the silent failure intact. *Fix hint: zero-pad `{{PHASE}}` in the prompts' output filenames (match gsd-core `PADDED`), or widen the inference glob to also match `0*${PHASE}-*` dirs / match on the filename phase-prefix regardless of dir; add a guard in check/code-review prompts telling the agent to derive the canonical filename from the actual phase dir name.*

### LOW

- **`scripts/gsd-dispatch.sh:304-311`** — Iteration auto-inference runs for **all** MODEs and conflates check + review counts in one counter. A phase with `11-REVIEW-1.md` but no PLAN-CHECK gets its first check labeled iteration=2; MODE=execute/plan/revise get a mostly meaningless iteration injected into their prompt. Harmless (prompts only display it), but confusing. *Fix hint: scope inference to the current MODE's artifact type (`PLAN-CHECK` only for check, `REVIEW` only for code-review), or skip inference entirely for non-check/code-review modes.*

- **`scripts/gsd-dispatch.sh:234`** — `DISPATCH_ITERATION=0` passes validation (`^[0-9]+$`), producing "iteration 0 of max 3" in prompts — contradicts the "第 N 輪" (1-based) semantics and is inconsistent with `DISPATCH_MAX_ITERATIONS` which requires `^[1-9][0-9]*$`. *Fix hint: validate `^[1-9][0-9]*$` for DISPATCH_ITERATION too.*

- **`tests/test-gsd-dispatch.sh:25-28`** — Pre-existing fragility (fails identically at base `9b9fea2`, not a Phase 11 regression): `run_dry()` does not `env -u MODE`, so when the caller's environment exports MODE (e.g. running inside a dispatch session) the "DRY-RUN 無 MODE → MODE=execute" assertion fails spuriously. The phase's claimed "full suite 8/8 PASS" is therefore environment-sensitive. *Fix hint: add `-u MODE` to the `env` invocation in `run_dry`, mirroring the config-block suite which sets MODE explicitly.*

- **`prompts/execute.md:116`, `prompts/code-review.md:46`, `prompts/check.md:42`** — Frontmatter specs use alternative notation (`status: clean | issues_found`, `status: complete | halted`). An agent copying the block verbatim into its output would emit a literal `clean | issues_found` status string, which gsd-core's exact-match gate (`clean`/`skipped`/empty) would flag as "issues found" on a clean review. Low probability (agents are instructed to choose), and gsd-core's own template uses the same notation — but the failure is silent and directionally wrong. *Fix hint: phrase as "write exactly one of: `clean` | `issues_found`" to make the alternative nature explicit.*

## Recommendation

**Mergeable.** No CRITICAL or HIGH issues. The config plumbing (`{{CONFIG}}` + 4 substitutions), env validation, widened globs, and all three prompt alignments are correct, backward-compatible, and verified end-to-end (0 leftover placeholders, 8/8 new assertions, gsd-core consumer contracts confirmed against real files).

Fix in priority order (non-blocking, all small):
1. **MEDIUM** — resolve the single-digit phase zero-padding gap (canonical filename + iteration inference). Phase 11+ (2-digit) is unaffected, so this does not block the current phase; a one-line `printf "%02d"`-style alignment removes a future silent-review-skip footgun for phases 1-9.
2. LOW-2 (scope iteration inference to check/code-review and its own artifact type), LOW-3 (reject DISPATCH_ITERATION=0).
3. LOW-4 (add `env -u MODE` to `run_dry`) and LOW-5 (make frontmatter alternatives explicit) are hygiene; safe to defer.

No CRITICAL/HIGH issues — ready to merge.