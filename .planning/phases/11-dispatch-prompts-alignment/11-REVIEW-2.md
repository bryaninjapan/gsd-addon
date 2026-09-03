---
status: issues_found
files_reviewed: 12
critical: 0
high: 0
medium: 2
low: 3
total: 5
iteration: 2
max_iterations: 3
---

# Phase 11 Code Review Report
**Date / Reviewer / Commit range reviewed**
2026-09-03 / gsd-code-reviewer (iteration 2) / committed `9b9fea2..1680535` (7 commits: c7e74db, e3f906d, 2d1df44, 597e74d, 8b4e5d0, a2f68e9, 1680535) **+ uncommitted working-tree fixes** to `prompts/check.md`, `prompts/code-review.md`, `prompts/execute.md`, `scripts/gsd-dispatch.sh`, `tests/test-gsd-dispatch.sh`

## Summary
[0 CRITICAL, 0 HIGH, 2 MEDIUM, 3 LOW]

**Scope reviewed (working tree, current state):** `scripts/gsd-dispatch.sh` (config plumbing, iteration auto-inference, `build_prompt` substitutions incl. the new zero-padding, find-glob widening), `prompts/check.md` / `code-review.md` / `execute.md` (frontmatter, revision-loop, thinking-models refs, canonical+versioned outputs), `tests/test-dispatch-config-block.sh`, `tests/test-gsd-dispatch.sh`, `tests/test-model-default.sh`, `DEVELOPMENT-WORKFLOW.md`, and doc write-backs (`11-CONTEXT.md`, `11-REQUIREMENT.md`, ADR-0002, `12-01-PLAN.md`).

**Iteration-1 findings re-verified against current content:**
- LOW-3 (`DISPATCH_ITERATION=0` accepted) → **FIXED**: validation now `^[1-9][0-9]*$` (rejects 0).
- LOW-2 (iteration inference ran for all modes) → **FIXED (partial)**: inference now scoped to `check|code-review`; other modes default to 1.
- LOW-4 (`run_dry` env sensitivity) → **FIXED**: `env -u MODE` added; full suite now 58/0 even with MODE exported.
- LOW-5 (frontmatter alternative notation) → **FIXED**: now `<write exactly one of: ...>` — but see MEDIUM-1 (verify-grep regression).
- MEDIUM (single-digit phase zero-padding) → **FIXED (partial)**: `{{PHASE}}` is now zero-padded in `build_prompt` (matches gsd-core `PADDED`), so 1-9 phases write `03-REVIEW.md` which gsd-core's deterministic `REVIEW_FILE="${PHASE_DIR}/${PADDED}-REVIEW.md"` can read — the dangerous silent-clean is gone. The iteration auto-inference glob is **not** fixed (see LOW-1).

**Runtime verified (working tree):** config-block suite 8/8 PASS; all 8 suites PASS; three-mode dry-run `PROMPT_PLACEHOLDERS_LEFT=0` + `CONFIG_BLOCK_LINES=7`; gsd-core consumers confirmed on disk (`execute-phase.md:1225-1226`, `code-review.md:515`, `templates/summary.md`, `revision-loop.md`).

## Issues

### CRITICAL
None.

### HIGH
None.

### MEDIUM

- **`prompts/execute.md:116` + `11-02-PLAN.md:148,265`** — The frontmatter fix changed `status: complete | halted` to `status: <write exactly one of: complete | halted>`, which **breaks the phase's own documented verify greps**. The plan's Task 4 verify (`grep -q '^status: complete | halted' prompts/execute.md`) and Task 5 step 4 (`grep -q 'status: complete | halted' prompts/execute.md && ...`) now return non-zero against the fixed file, so the "11/11 grep assertions PASS" claim in 11-02-SUMMARY.md and the SC3 evidence in 11-VERIFICATION.md ("OK: execute.md has `status: complete | halted`") are no longer reproducible. Since the whole phase is about making verify commands prove their criterion, shipping this fix without updating those commands leaves the verification track failing. *Fix hint: update the plan's verify greps to match the new phrasing (e.g. `grep -q '^status: <write exactly one of: complete | halted>'` or `grep -q '^status:'` + a separate value grep), or keep a literal `status: complete | halted` marker comment in the prompt spec; also refresh the stale quote in 11-VERIFICATION.md.*

- **Operational / commit state** — All five iteration-1 fixes (zero-padding, `DISPATCH_ITERATION` `^[1-9][0-9]*$`, mode-scoped inference, frontmatter phrasing, `env -u MODE`) exist **only in the uncommitted working tree**; `git status` shows 5 modified files and 3 untracked review artifacts. HEAD (`1680535`) still ships the pre-fix state. If the phase is merged without committing these changes, the delivered code silently regresses to the review-1 flagged state (unpadded `{{PHASE}}` → single-digit silent-clean, `DISPATCH_ITERATION=0` accepted, env-sensitive suite). *Fix hint: commit the working-tree fixes (suggest atomic per-file or one fix commit) before the phase gate; verify `git diff` is empty of these fixes after commit.*

### LOW

- **`scripts/gsd-dispatch.sh:306`** — Residual of review-1 MEDIUM: iteration auto-inference uses `-path "*/${PHASE}-*"` with the **raw (unpadded)** `${PHASE}`. Phase dirs are zero-padded (`03-dispatch-source-install-drift`), so for phases 1-9 the glob cannot match (`*/3-*` ≠ `/03-*`), and inference always returns 1 — the versioned audit copy stays `-1.md` (overwritten each round) and `{{ITERATION}}` never advances. The canonical-filename half is fixed by padding, but this half isn't. *Fix hint: derive the padded phase (`PADDED=$(printf "%02d" "$PHASE")`) and use `-path "*/${PADDED}-*"`, or add `-path "*/0${PHASE}-*"` as an alternative.*

- **`tests/test-dispatch-config-block.sh` A5** — The new `DISPATCH_ITERATION` rejection of `0` (`^[1-9][0-9]*$`) is untested: A5 covers `DISPATCH_ITERATION=abc` and `DISPATCH_MAX_ITERATIONS=0` but not `DISPATCH_ITERATION=0`. *Fix hint: add a `DISPATCH_ITERATION=0` rejection assertion.*

- **`prompts/code-review.md:25`** — The commit-search fallback pattern `"(Phase {{PHASE}})"` / `"{{PHASE}}-C1"` now renders zero-padded (`(Phase 03)`, `03-C1`), while real commit messages in this repo use unpadded `(phase-3)` / `(3-C1)` style; this heuristic is a fallback only (SUMMARY commit range is primary), so impact is minimal, but the padding widens the mismatch for phases 1-9.

## Recommendation

**Mergeable with the MEDIUMs fixed first.** No CRITICAL/HIGH. Priority order:

1. **MEDIUM-1** — decide the frontmatter wording and update the plan's verify greps (Task 4 + Task 5 step 4) + 11-VERIFICATION.md quote so the documented verification track passes against the fixed `execute.md`. This is the phase's core deliverable (verify-command correctness) and is currently self-inconsistent.
2. **MEDIUM-2** — commit the working-tree fixes so the shipped state matches what was reviewed and verified; otherwise the phase silently ships the pre-fix state.
3. LOW-1 (padded inference glob) — one-line fix closes the single-digit iteration-tracking gap; safe to do now or defer to Phase 13.
4. LOW-2/LOW-3 (test coverage, padding-aware commit heuristic) — hygiene, non-blocking.

2 MEDIUM issue(s) found — must fix before merge.