---
status: issues_found
files_reviewed: 12
critical: 0
high: 0
medium: 0
low: 7
total: 7
iteration: 3
max_iterations: 3
---

# Phase 11 Code Review Report
**Date / Reviewer / Commit range reviewed**
2026-09-03 / gsd-code-reviewer (iteration 3) / `9b9fea2..70f0e5b` (8 commits: c7e74db, e3f906d, 2d1df44, 597e74d, 8b4e5d0, a2f68e9, 1680535, 70f0e5b). Adjacent infra `c275123` (ADR-0003 MODE gate) is outside the range but validated by this phase's verification track and reviewed for interaction.

## Summary
[0 CRITICAL, 0 HIGH, 0 MEDIUM, 7 LOW]

**Scope reviewed (HEAD `70f0e5b`, clean working tree):** `scripts/gsd-dispatch.sh` (DISPATCH_DEPTH/ITERATION/MAX_ITERATIONS parsing + validation, iteration auto-inference, `{{DEPTH}}`/`{{ITERATION}}`/`{{MAX_ITERATIONS}}`/`{{CONFIG}}` substitution, `{{PHASE}}` zero-padding, find-glob widening), `prompts/check.md` / `code-review.md` / `execute.md` (frontmatter specs, revision-loop + thinking-models + verification-patterns references, canonical + versioned outputs, SUMMARY gsd-core schema), `tests/test-dispatch-config-block.sh` (new, 8 assertions), `tests/test-gsd-dispatch.sh`, `tests/test-model-default.sh` (cleanup), `DEVELOPMENT-WORKFLOW.md`, and planning write-backs (`11-CONTEXT.md`, `11-REQUIREMENT.md`, ADR-0002, `12-01-PLAN.md` depends_on).

**Iteration-2 findings re-verified against current content (all resolved or confirmed as follows):**
- MEDIUM-1 (execute.md frontmatter broke plan verify greps) → **RESOLVED**: `70f0e5b` kept execute.md's literal `status: complete | halted  # write exactly one of these two values` (line 116), so the plan's documented greps (`grep -q '^status: complete | halted' prompts/execute.md`, 11-02-PLAN.md:148/265) pass again. check.md:42 and code-review.md:46 use the `<write exactly one of: ...>` form. Verified both plan greps match the current file.
- MEDIUM-2 (uncommitted working tree) → **RESOLVED**: `70f0e5b` committed all fixes; `git status` clean (only untracked review artifacts). No drift.
- LOW-1 (iteration-inference glob still unpadded) → **CONFIRMED STILL PRESENT** (see LOW-1 below; runtime-probed).
- LOW-2 (no `DISPATCH_ITERATION=0` test) → **CONFIRMED STILL PRESENT** (LOW-2).
- LOW-3 (padded commit-search heuristic) → **CONFIRMED STILL PRESENT** (LOW-3).

**Runtime verified:** all 8 test suites PASS (config-block 8/8; dispatch 58/0; chain 11/0; debug 11/0; finalize 10/0; cross-project-e2e 10/0; model-default 6/0; opencode-config 6/0). Three-mode dry-run `PROMPT_PLACEHOLDERS_LEFT=0` + `CONFIG_BLOCK_LINES=7` (phase 1 and 11). Single-digit phase 3 dry-run: `{{PHASE}}` renders zero-padded (0 leftover placeholders) — the gsd-core PADDED canonical-path alignment (`08-REVIEW.md`) is fixed.

## Issues

### CRITICAL
None.

### HIGH
None.

### MEDIUM
None.

### LOW

- **`scripts/gsd-dispatch.sh:306`** — Iteration auto-inference glob `-path "*/${PHASE}-*"` uses the **raw unpadded** phase. Phase dirs are zero-padded (`03-dispatch-source-install-drift`), so for phases 1-9 the glob never matches (`*/3-*` ≠ `/03-*`, and `*/1-*` doesn't match `01-*` either since the `/` must immediately precede `1-`). Runtime probe: fixture with `03-REVIEW-2.md` + `MODE=code-review` → `DRY_RUN: ITERATION=1` (should be 3). Consequence: for 1-9 phases the versioned audit copy stays `-1.md` (overwritten each round), `iteration:` in frontmatter never advances, and the prompt always shows "iteration 1 of max 3". The zero-padding fix in `build_prompt` (line 424) fixed the **canonical** filename half (the gsd-core consumption path), but this tracking half is still broken. Phases 11+ (2-digit) are unaffected. *Fix hint: `PADDED=$(printf "%02d" "$PHASE")` and use `-path "*/${PADDED}-*"`, or add an alternate `-path "*/0${PHASE}-*"`.*

- **`tests/test-dispatch-config-block.sh:83-92`** — The `DISPATCH_ITERATION=0` rejection added in `70f0e5b` (`^[1-9][0-9]*$`) is untested. A5 covers `DISPATCH_ITERATION=abc` and `DISPATCH_MAX_ITERATIONS=0` only; the "0 is rejected" branch (a deliberate validation tightening) has no assertion. *Fix hint: add a `DISPATCH_ITERATION=0` dry-run rejection assertion (mirror A5b).*

- **`prompts/code-review.md:25`** — The commit-search fallback patterns `"(Phase {{PHASE}})"` / `"{{PHASE}}-C1"` now render **zero-padded** (`(Phase 03)`, `03-C1`) after the `build_prompt` padding change, while this repo's real commit messages use unpadded `(phase-3)` / `(3-C1)` style. Fallback-only heuristic (SUMMARY commit range is primary), so impact is minimal, but the padding widens the mismatch for phases 1-9. *Fix hint: use the padded form in the grep too, or instruct the agent to try both padded and unpadded forms.*

- **`DEVELOPMENT-WORKFLOW.md:446`** — Documents `DISPATCH_ITERATION` value domain as 「非負整數」 (non-negative), but the code rejects 0 (`scripts/gsd-dispatch.sh:234`, `^[1-9][0-9]*$`). Doc/code drift on an env var this phase introduced. *Fix hint: change to 「正整數（最小 1）」.*

- **`DEVELOPMENT-WORKFLOW.md:455`** — The single-digit-phase caveat says canonical REVIEW/SUMMARY filenames only apply to 10+ phases and that "改 prompts 也採零填充" would be needed to match gsd-core's PADDED. Since `70f0e5b`, `build_prompt` **already** zero-pads `{{PHASE}}` for 1-9, so this note is stale and now misdescribes the shipped behavior. *Fix hint: update the note to state padding is applied in `build_prompt` and matches gsd-core `PADDED` for all phases.*

- **`scripts/gsd-dispatch.sh:305-310`** — Artifact conflation in inference: the glob matches both `*-PLAN-CHECK-[0-9]*.md` and `*-REVIEW-[0-9]*.md` regardless of the current MODE. A phase with `*-REVIEW-2.md` but no PLAN-CHECK gets its first `check` labeled iteration 3 (and vice versa). Cosmetic (label only), but contradicts the documented 「第 N 輪 check/review」 semantics. *Fix hint: scope the glob to the current mode's artifact type (`PLAN-CHECK` only for check, `REVIEW` only for code-review).*

- **`scripts/dispatch-with-retry.sh:68` × `scripts/gsd-dispatch.sh:284`** — (interaction with ADR-0003 gate, commit `c275123` outside the reviewed range but validated by this phase's track) The new MODE-unset failure message `✗ FAIL: MODE 環境變數未設置` is not matched by `_is_non_retryable`'s grep pattern (`✗ MODE 必須是`), so running the retry wrapper without `MODE` retries 3× with backoff instead of failing fast on a permanent config error. *Fix hint: add `✗ FAIL: MODE 環境變數未設置` to the non-retryable grep list.*

## Recommendation

**Merge as-is — no CRITICAL/HIGH/MEDIUM issues.** All three ROADMAP success criteria are met (frontmatter specs in all three prompts, config-block passing verified end-to-end, gsd-core-compatible canonical outputs). The iteration-2 MEDIUMs are confirmed resolved at HEAD; the working tree is committed and clean.

The 7 LOWs are non-blocking. If fixing, priority order:
1. LOW-1 (one-line padded inference glob) — closes the single-digit iteration-tracking gap and makes the audit-copy versioning actually work for phases 1-9; safe to do now or fold into Phase 13.
2. LOW-7 (retry classification) — one-line add to the grep list; prevents 3× pointless retries.
3. LOW-2/LOW-4/LOW-5 (test + doc hygiene) — quick, self-contained.
4. LOW-3/LOW-6 — cosmetic, can be deferred or closed as won't-fix.

No CRITICAL/HIGH issues — ready to merge.