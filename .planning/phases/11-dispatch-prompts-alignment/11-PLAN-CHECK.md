# Phase 11 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward, adversarial)
**Date**: 2026-09-02
**Phase**: 11 — Dispatch Prompts Alignment (Phase 2: High-Impact)
**Plan(s) verified**: `11-01-PLAN.md` (Wave 1, 2 tasks), `11-02-PLAN.md` (Wave 2, 3 tasks)
**Status**: **ISSUES FOUND — 0 blocker(s), 4 warning(s), 4 info**

Ground truth verified against: `.planning/ROADMAP.md` §Phase 11, `.planning/phases/11-dispatch-prompts-alignment/11-REQUIREMENT.md`, `11-CONTEXT.md`, `.planning/PROJECT.md`, `.planning/adr/0002-prompt-alignment-with-gsd-core.md`, and actual source at HEAD `c275123`: `scripts/gsd-dispatch.sh`, `prompts/{check,code-review,execute}.md`, `tests/*.sh`, `.planning/phases/12-dispatch-prompts-alignment-p3/12-01-PLAN.md`, plus real gsd-core consumers (`~/.claude/gsd-core/workflows/{code-review,execute-phase,plan-review-convergence}.md`, `templates/summary*.md`, `references/revision-loop.md`).

No RESEARCH file exists for this phase (ADR-0002 is the design source) — consistent with prior check.

---

## 1. Coverage Summary

| Requirement | Covering Task(s) | Method | Coverage |
|---|---|---|---|
| R1.1 check.md → canonical `{{PHASE}}-PLAN-CHECK.md` + versioned audit `-{{ITERATION}}.md` | 11-01 T2 step 4 | grep | ✅ |
| R1.2 code-review.md → canonical `{{PHASE}}-REVIEW.md` + versioned audit | 11-02 T3 step 5 | grep | ✅ |
| R1.3 execute.md → SUMMARY.md gsd-core-schema frontmatter | 11-02 T4 step 1 | grep | ✅ |
| R1.4 All 3 prompts frontmatter | 11-01 T2 / 11-02 T3+T4 | Task 5 step 2 | ✅ |
| R2.1 check.md → revision-loop + thinking-models-verification | 11-01 T2 step 2-3 | grep (abs path) | ✅ |
| R2.2 code-review.md → thinking-models-verification + verification-patterns | 11-02 T3 step 3 | grep (abs path) | ✅ |
| R2.3 execute.md → thinking-models-execution | 11-02 T4 step 2 | grep (abs path) | ✅ |
| R2.4 prompts use `{{ITERATION}}`/`{{MAX_ITERATIONS}}` | 11-01 T2 / 11-02 T3+T4 | grep ×6 | ✅ |
| R3.1 validate DISPATCH_DEPTH (shallow/standard/deep) | 11-01 T1 step 1 | test A4 | ✅ |
| R3.2 track ITERATION (auto-infer next round from versioned outputs) | 11-01 T1 step 2 | test A3/A8 | ✅ |
| R3.3 pass `{{CONFIG}}` block | 11-01 T1 step 2-3 | test A6 (7 lines) | ✅ |
| R3.4 build_prompt substitutes 4 new placeholders | 11-01 T1 step 3 | test A2 | ✅ |
| R4.1 REVIEW.md consumable by gsd-core (execute-phase gate + code-review workflow; **plan-review-convergence re-scoped out — evidence-verified**) | 11-02 T3 step 1 | Task 5 step 4 (reads gsd-core files) | ⚠️ re-scoped, needs sign-off (W2) |
| R4.2 PLAN-CHECK feeds revision-loop (`## Issues` + YAML contract) | 11-01 T2 step 5 | Task 5 step 4 | ✅ |
| R4.3 SUMMARY.md frontmatter for gsd-core verification | 11-02 T4 step 1 | Task 5 step 4 (vs `templates/summary*.md`) | ⚠️ `exit_code` demoted to optional, untraced (W3) |
| REQ SC4 revision-loop aware | 11-01 T2 step 2 | grep iteration:/max_iterations: | ⚠️ sentence not directly grepped (I3) |
| REQ SC5 thinking-models references | 11-01 T2 / 11-02 T3+T4 | Task 5 step 7 | ✅ |
| REQ SC6 all references resolve | 11-02 T5 step 7 | `test -f` ×4 | ⚠️ partial scan (W4) |
| REQ SC7 Phase 12 unblocking | 11-02 T5 step 5 | grep 12-01 depends_on | ✅ |

No requirement has **zero** coverage. R1–R3 fully covered with concrete, greppable verify steps.

---

## 2. Success Criteria Traceability (ROADMAP ground truth)

| Success Criterion | Delivering Task(s) | Verdict |
|---|---|---|
| **SC1** 所有 prompts 有 YAML frontmatter | 11-01 T2 (check) + 11-02 T3 (code-review) + 11-02 T4 (execute) → Task 5 step 2 (verify) | ✅ Covered |
| **SC2** gsd-dispatch 正確傳遞配置 | 11-01 T1 (plumbing) → Task 5 step 3 (3-mode dry-run, `PROMPT_PLACEHOLDERS_LEFT=0`) | ✅ Covered |
| **SC3** Phase 12 派工輸出與 gsd-core 相容 | 11-01 T2 + 11-02 T3+T4 (output contracts) → Task 5 step 4 (verification **reads real gsd-core consumer files**: `execute-phase.md:1225-1226`, `templates/summary*.md`, `revision-loop.md:46`) | ✅ Covered (was B1 blocker in prior check; now directly verified against consumers) |

---

## 3. Dimension Results

| # | Dimension | Result |
|---|---|---|
| 1 | Requirement Coverage | ✅ all R1.1–R3.4 fully covered; R4.x covered with documented re-scoping (W2/W3) |
| 2 | Task Completeness | ✅ 5/5 tasks have concrete files, specific actions, verify commands, done criteria |
| 3 | Dependency Correctness | ✅ acyclic; 11-02 `depends_on: [11-01]`; T2/3/4 gated on T1 substitution; T5 gated on T1-4 |
| 4 | Key Links / Wiring | ✅ find globs widened (B2 fixed, test A7); SC3 verification wired to real gsd-core consumers; tracer dry-runs close the loop |
| 5 | Scope Sanity | ✅ 2 plans × 2-3 tasks, each 0.25-0.5 day; within 2-3 tasks/plan target |
| 6 | Success-Criteria Traceability | ✅ SC1/SC2/SC3 each have delivering + verifying tasks |
| 7 | Locked Decision Compliance | ⚠️ reconciliation contradicts CONTEXT D1/D2 + PROJECT.md L1/L2 + C1 — evidence-backed but requires explicit user sign-off (W1) |
| 8 | Scope Reduction Detection | ⚠️ R4.1 re-scoped (plan-review-convergence → execute-phase gate); R4.3 `exit_code` demoted — both evidence-backed, neither hidden, but not formally signed off (W2/W3) |
| 9 | Verification Plan Quality | ✅ Task 5 provides automated commands (greps, dry-runs, yaml-safe_load, `test -f`) proving SC1/SC2/SC3; no typed code involved so no type-check step required |
| 10 | Fact-check load-bearing claims | ✅ all cited line numbers/paths/schemas verified accurate against current source (details §4 I1) |

---

## 4. Issues

### Blockers (0)

None. Prior-check blockers resolved: B1 (gsd-core consumers don't read versioned filenames / custom schemas) → reconciliation + SC3 verification now reads real consumer files; B2 (find globs miss versioned files) → Task 1 step 5 + test A7.

### Warnings (4)

**W1 — Locked-decision reconciliation requires sign-off BEFORE execution begins, not at Task 5 step 8**
The plan's reconciliation changes CONTEXT D1 (pure versioned filenames → canonical + audit copy), D2 (custom SUMMARY schema → gsd-core schema), PROJECT.md L1/L2, and C1 (adds 4 new substitutions despite "no new `{{VARIABLES}}`"). The evidence is strong and verified (gsd-core reads deterministic `REVIEW_PATH` at `code-review.md:515`, `REVIEW_FILE` + `status:` at `execute-phase.md:1225-1226`, `status: complete|halted`/`key-files`/`requirements-completed` in `templates/summary*.md`; `exit_code`/`key_files` appear nowhere in gsd-core). However, the sign-off is hard-gated only at Task 5 step 8 (the CONTEXT/ADR **write-back**), while the reconciliation itself is applied unconditionally in Tasks 2/3/4. If the user declines sign-off mid-execution, the output contracts are already changed.
- *fix_hint*: Obtain explicit user sign-off on the reconciliation as part of plan approval, BEFORE starting Tasks 2/3/4 (the plan's own 11-01 "需簽核風險" section says 執行前需使用者簽核 — make that a hard execution gate, and record the approval in SUMMARY.md).

**W2 — R4.1 re-scoping not formally closed in requirement traceability**
R4.1 as written ("REVIEW.md consumable by plan-review-convergence") is re-scoped to "execute-phase gate + code-review workflow" because `plan-review-convergence.md` actually consumes `${padded_phase}-REVIEWS.md` (plural, line 346) + `CYCLE_SUMMARY` (line 493) — verified correct. But the traceability row for R4.1 does not state the re-scope; the REQUIREMENT record will silently diverge.
- *fix_hint*: In the R4.1 traceability row (11-02 T5 §Acceptance), state explicitly "R4.1 re-scoped to execute-phase gate + code-review workflow; plan-review-convergence out (reads REVIEWS.md plural)" and fold into the W1 sign-off.

**W3 — R4.3 `exit_code` demoted to optional without traceability note**
R4.3 requires SUMMARY.md frontmatter with `status`, `exit_code`, `key_files`. The plan adopts gsd-core schema (`status`/`key-files`/`requirements-completed`) and demotes `exit_code`/`timestamp_*` to a comment ("選用附加欄位(gsd-core 忽略)"). Evidence-backed (gsd-core templates read none of these), but the R4.3 traceability row doesn't flag the deviation.
- *fix_hint*: Either keep `exit_code:` as an actual (optional) field in the prompt's frontmatter spec so the literal requirement is satisfied (gsd-core ignores it harmlessly), or add an explicit "exit_code made optional" note to the R4.3 traceability row + sign-off.

**W4 — SC6 verification is partial: only the 4 whitelisted references are resolved**
Task 5 step 7 validates that `revision-loop`/`thinking-models-verification`/`thinking-models-execution`/`verification-patterns` exist on disk and are cited somewhere in `prompts/*.md`. SC6 requires "no prompt refers to undefined gsd-core paths; all references resolve." A prompt that accidentally cites a 5th non-existent `~/.claude/gsd-core/...` path would pass step 7.
- *fix_hint*: Add a scan that extracts every `~/.claude/gsd-core/[^ )`]+` path from `prompts/check.md`, `code-review.md`, `execute.md` and `test -f` each, e.g. `grep -hoE '~/.claude/gsd-core/[^ )`]+' prompts/check.md prompts/code-review.md prompts/execute.md | sort -u | while read p; do test -f "$p" || echo "ENOENT: $p"; done`.

### Info (4)

**I1 — Line-number citations off by 1-3 (cosmetic)**
Verified against current source: `build_prompt()` :373-386 ✅, placeholders :380-383 ✅, DRY_RUN block :547-563 ✅ (`DRY_RUN: MODE=` :556, `PROMPT_PLACEHOLDERS_LEFT` :561), `FULL_PROMPT` :598 ✅, VARIANT :213-220 ✅, DISPATCH_LOG_LEVEL :240-248 ✅, DISPATCH_IDLE_TIMEOUT :249-254 ✅, MODE enforcement ~:258-281 + default :279 + case :282 ✅, PROJECT_DIR :221 ✅, TARGET_DIR :225 ✅, PHASE :195 ✅, `prompts/check.md:35` / `code-review.md:40` / `execute.md:106` ✅, gsd-core `code-review.md:515` ✅, `execute-phase.md:1225-1226` ✅, revision-loop contract ~:46-52 ✅, assertion baselines 50/11/11/10/7/7/5 ✅ (match exactly), `12-01-PLAN.md` `depends_on: []` ✅, CONFIG_BLOCK_LINES=7 ✅ (7 fields). Only `:727`/`:752` find glob citations are off (actual find lines :728 / :755) — the patterns themselves are correct.
- *fix_hint*: Update `:727`→`:728`, `:752`→`:755` in 11-01 Task 1 for precision.

**I2 — check.md will contain both `## 4. Issues` and `## Issues` headings**
Existing template has `## 4. Issues (Blockers / Warnings / Info...)` (:42); Task 2 step 5 adds a `## Issues` heading + YAML block. gsd-core parses the YAML block after the `## Issues` heading (revision-loop.md:46; plan-phase.md:1156 counts BLOCKER+WARNING in the YAML). `grep '## Issues'` won't false-match `## 4. Issues`, but confirm the downstream parse targets the exact heading/YAML block.
- *fix_hint*: During Task 5, run the actual revision-loop parse snippet from `plan-phase.md:1156` against a sample PLAN-CHECK to confirm the YAML block is extracted, not the human-readable section.

**I3 — SC4 iteration sentence not directly grepped**
Task 2 verify greps frontmatter keys `iteration:`/`max_iterations:` but not the sentence "這是本次檢查的 iteration {{ITERATION}} of max {{MAX_ITERATIONS}}". SC4 ("PLAN-CHECK references iteration N of max 3 pattern") is covered indirectly.
- *fix_hint*: Add `grep -q 'iteration {{ITERATION}} of max {{MAX_ITERATIONS}}' prompts/check.md` (and the code-review variant) to make SC4 airtight.

**I4 — `{{CONFIG}}` block is inert in check.md/code-review.md**
Task 1 substitutes `{{CONFIG}}`, but only execute.md references it (T4 step 3); check/code-review consume individual placeholders (`{{DEPTH}}`/`{{ITERATION}}`/`{{MAX_ITERATIONS}}`). Functionally the config reaches agents (same values), so SC2/SC3 are unaffected — but R3.3's wording ("pass {{CONFIG}} block to prompts") is only literally true for execute.
- *fix_hint*: Optionally have check.md/code-review.md reference `{{CONFIG}}` (e.g., in a "本次派工配置" line) for uniformity.

---

## 5. Recommendation

**APPROVE with mandatory gates.** The prior check's two blockers (B1 gsd-core consumption, B2 find globs) are fully resolved: output contracts now match verified gsd-core consumers (deterministic REVIEW path, `status:` gate, gsd-core SUMMARY schema, revision-loop `## Issues` YAML contract), and SC3 verification reads the actual consumer files rather than self-written strings. All cited line numbers, schemas, and assertion baselines were independently verified accurate against the current source. The four warnings are process/verification-completeness items, not technical defects — the most important (W1) requires explicit user sign-off on the D1/D2/L1/L2 reconciliation **before** Tasks 2/3/4 execute; the plan already requests this but gates it at Task 5 step 8 instead of the start of execution. W4 (SC6 partial scan) is a cheap grep to add. No blocker found.