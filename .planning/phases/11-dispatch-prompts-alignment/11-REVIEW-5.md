---
status: issues_found
files_reviewed: 13
critical: 0
high: 0
medium: 1
low: 2
total: 3
iteration: 5
max_iterations: 3
---

# Phase 11 Code Review Report
**Date / Reviewer / Commit range reviewed**
2026-09-03 / gsd-code-reviewer (iteration 5, terminal) / `9b9fea2..a6b21f2` (15 commits: c7e74db, e3f906d, 2d1df44, 597e74d, 8b4e5d0, a2f68e9, 1680535, 70f0e5b, f05b488, 2578ec5, e0985d6, 0faeee3, a6b21f2 — 11-01-SUMMARY range + 11-02-SUMMARY range + subsequent LOW-fix/doc commits). Working tree at HEAD `a6b21f2`; only untracked/modified review artifacts (`11-REVIEW-5.md` untracked, `11-REVIEW.md` working-tree rewrite). Focus re-review: `f05b488..a6b21f2` (iteration-4 LOW resolutions: A9 single-digit test, DEVELOPMENT-WORKFLOW doc fixes) + independent re-verification of all iteration-1..4 findings at HEAD.

## Summary
[0 CRITICAL, 0 HIGH, 1 MEDIUM, 2 LOW]

**Scope reviewed:** `scripts/gsd-dispatch.sh` (DISPATCH_DEPTH/ITERATION/MAX_ITERATIONS parsing + validation, mode-scoped + zero-padded iteration auto-inference, `{{DEPTH}}`/`{{ITERATION}}`/`{{MAX_ITERATIONS}}`/`{{CONFIG}}` substitution, `{{PHASE}}` zero-padding, widened find globs), `scripts/dispatch-with-retry.sh` (non-retryable classification), `prompts/check.md` / `code-review.md` / `execute.md` (frontmatter specs, revision-loop + thinking-models + verification-patterns references, canonical + versioned outputs, gsd-core SUMMARY schema), `tests/test-dispatch-config-block.sh` (9 assertions incl. new A9), `tests/test-gsd-dispatch.sh`, `tests/test-model-default.sh`, `DEVELOPMENT-WORKFLOW.md`, and planning write-backs (`12-01-PLAN.md` depends_on, `11-CONTEXT.md`, `11-REQUIREMENT.md`, ADR-0002).

**Iteration-4 findings re-verified (all 3 LOWs resolved at HEAD):**
- LOW-1 (single-digit inference had no automated assertion) → **RESOLVED**: `tests/test-dispatch-config-block.sh:127-137` A9 added (`03-single-digit-test/03-REVIEW-2.md` + `MODE=code-review` phase 3 → `ITERATION=3`). Suite now 9/9 PASS; independent runtime probe reproduced `DRY_RUN: ITERATION=3`.
- LOW-2 (padding cross-mode side effect only documented for REVIEW/SUMMARY) → **RESOLVED**: `DEVELOPMENT-WORKFLOW.md:456` now documents `build_prompt()` zero-padding affects all modes incl. check.md output filenames and code-review.md's commit-search fallback, and instructs padded+unpadded commit search.
- LOW-3 (`DISPATCH_ITERATION` validation unconditional for all modes) → **Documented as intended**: `DEVELOPMENT-WORKFLOW.md:446` now states 「驗證總是運行，但僅在 check/code-review 中有意義」. Code unchanged by design.

**Independently re-run at HEAD:**
- All 8 test suites PASS (config-block 9/9; dispatch 58/0 — also 58/0 with `MODE=verify` exported, confirming the `env -u MODE` fix; chain 11/0; debug 11/0; finalize 10/0; cross-project-e2e 10/0; model-default 6/0; opencode-config).
- Three-mode dry-run (phases 1 & 11): `DRY_RUN: DEPTH/ITERATION=1/MAX_ITERATIONS=3/CONFIG_BLOCK_LINES=7/PROMPT_PLACEHOLDERS_LEFT=0`.
- Real phase-11 `MODE=code-review` dry-run auto-infers `ITERATION=5` (REVIEW-1..4 exist); `MODE=check` infers 1 (no versioned PLAN-CHECK).
- Single-digit phase 3 code-review dry-run: zero-padded `{{PHASE}}` + `ITERATION=3` + 0 leftover placeholders.
- ADR-0003 MODE gate: unset MODE on real dispatch rejected (`✗ FAIL: MODE 環境變數未設置` + help); DRY-RUN default works.
- Plan Task 3 (12) + Task 4 (11) verify greps all pass against current prompt files; `depends_on: [11-01, 11-02]` present in 12-01-PLAN.md.
- gsd-core consumers confirmed on disk: `execute-phase.md:1225` `REVIEW_FILE="${PHASE_DIR}/${PADDED}-REVIEW.md"` + `:1226` `status:` gate; `code-review.md:515` `REVIEW_PATH="${PHASE_DIR}/${PADDED_PHASE}-REVIEW.md"`; `templates/summary.md:36/48/71` `key-files`/`requirements-completed`/`status: complete`; `references/revision-loop.md:46-51` `## Issues` + `affected_field`/`suggested_fix`. All 5 cited reference files exist on disk.
- **No secrets in the diff; substitution is python `str.replace` via env vars (no eval/shell injection); rendered prompt passed to `opencode run` as a single quoted argv.**

## Issues

### CRITICAL
None.

### HIGH
None.

### MEDIUM

- **`prompts/check.md:50` (also ADR-0002:80)** — The prompt instructs writing the canonical `.planning/phases/<phase-dir>/{{PHASE}}-PLAN-CHECK.md` and calls it 「canonical file — **gsd-core revision-loop** and the dispatcher read this one」. Verified against the actual gsd-core installation: **gsd-core never reads PLAN-CHECK files** — a recursive grep for `PLAN-CHECK` across `~/.claude/gsd-core/` (workflows/, references/, contexts/, bin/) returns zero matches. gsd-core's revision-loop consumes the checker's **return message**: `references/revision-loop.md:46` ("The checker's output contains a `## Issues` heading followed by a YAML block. Parse this block and pass it verbatim to the revision agent") and `workflows/plan-phase.md:1156` ("Parse issue count from **checker return**"). The `dispatcher` half of the claim is true (gsd-dispatch.sh:789 + gsd-dispatch-chain.sh:100 read `*-PLAN-CHECK*.md`), and — critically — the real consumption path is already correctly specified in the same prompt (the `## Issues` block must appear "in BOTH the file and your final printed summary return message"), so runtime consumption works. The problem is claim accuracy: this phase's entire purpose is accurate gsd-core alignment (it already re-scoped R4.1 when plan-review-convergence turned out not to read REVIEW.md), and Task 5 step 4 verified the return-message contract but never the file-consumption claim — the same false claim is now baked into ADR-0002:80. Every future gsd-plan-checker agent and ADR reader is told gsd-core reads a file it never reads. *Fix hint: one-line text change in `prompts/check.md:50` — e.g. "canonical file — the gsd-addon dispatcher reads this one; gsd-core's revision-loop parses the `## Issues` YAML block from your return message below" — and mirror it in ADR-0002:80. No code change required.*

### LOW

- **`scripts/gsd-dispatch.sh:304-322`** — Auto-inference is not bounded by `DISPATCH_MAX_ITERATIONS`, so the rendered prompt can show "iteration N of max 3" with N > 3 (the real phase-11 dir now infers `ITERATION=5` for code-review because `11-REVIEW-1..4.md` exist, while the revision-loop cap is 3). Harmless display quirk (gsd-core's loop stops on iteration exhaustion regardless), but the prompt's "iteration N of max M" then reads oddly. *Fix hint (optional): clamp inferred iteration to `DISPATCH_MAX_ITERATIONS`, or document that N can exceed the cap when tracking accumulated audit copies.*

- **`tests/test-dispatch-config-block.sh:87`** — Comment 「unset MODE to ensure validation runs (scoped to check/code-review modes)」 misdescribes the code: `DISPATCH_ITERATION` validation at `gsd-dispatch.sh:234` runs **unconditionally before MODE resolution** (it is not scoped to check/code-review — the iteration-4 LOW-3 note), so `env -u MODE` is unnecessary for A5a/b/c to reject. The test is correct either way; the comment will mislead future maintainers about why the env was unset. *Fix hint: update the comment to state validation is unconditional, or scope validation to check/code-review (which would then actually require the `env -u MODE`).*

## Recommendation

**Mergeable — no CRITICAL/HIGH issues.** All three ROADMAP success criteria are met and independently re-verified against real gsd-core consumer files: SC1 (frontmatter spec in all 3 in-scope prompts), SC2 (config block plumbed, 3-mode dry-run clean, iteration tracking works for both 2-digit and zero-padded single-digit phases), SC3 (canonical padded filenames + gsd-core SUMMARY schema + genuine `## Issues` return-message contract). Iteration-4's 3 LOWs are confirmed fixed at HEAD; the suite is 9/9 (config-block) and 8/8 suites green including under an exported MODE.

Priority for the residual items (none blocking):
1. **MEDIUM** — one-line accuracy fix in `prompts/check.md:50` (and ADR-0002:80): gsd-core's revision-loop reads the checker's return-message `## Issues` block, not the PLAN-CHECK.md file. This is a claims/documentation correction, not a functional break; safe to land in Phase 13 polish if preferred.
2. LOW-1/LOW-2 — optional clamp/doc for inferred iteration vs. cap; fix the misleading test comment. Both trivially deferrable.

1 MEDIUM issue found (claims accuracy, no functional or security impact) — no CRITICAL/HIGH; mergeable with the one-line text fix applied at the earliest convenient commit.