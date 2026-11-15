# Phase 11 Research — Dispatch Prompts Alignment (Phase 2: High-Impact)

**Researcher**: gsd-phase-researcher
**Date**: 2026-09-03
**Phase dir**: `.planning/phases/11-dispatch-prompts-alignment/`
**Ground truth sources**: ROADMAP.md Phase 11 section, PROJECT.md locked decisions, ADR-0001/0002/0003, 11-REQUIREMENT.md, 11-CONTEXT.md, live source tree, real `~/.claude/gsd-core/` installation.

> **State caveat (read first)**: Unlike a greenfield phase, Phase 11 was **already planned and executed today** (commits `e3f906d..966e0e2`, two waves: `11-01` config plumbing + check.md, `11-02` code-review.md + execute.md + verification track). The three ROADMAP success criteria are verified 3/3 PASS (`11-VERIFICATION.md`). What remains is a small, well-defined set of residual defects surfaced by the phase's own review/verification gates. This research therefore documents (a) what the phase technically requires, (b) the **implemented** state with evidence, and (c) the precise remaining work a planner can turn into a short Wave 3 (or defer per ADR-0002). It does not re-derive what already exists.

---

## Executive Summary

Phase 11 aligns gsd-addon's three highest-impact dispatch prompts (`check.md`, `code-review.md`, `execute.md`) and the dispatcher (`gsd-dispatch.sh`) with gsd-core's output contracts, per ADR-0002 Phase 2. The goal: Phase 12+ dispatch outputs must be consumable by gsd-core workflows (execute-phase gate, code-review, revision-loop, verify-work).

**Implemented and verified as of 2026-09-03 (evidence in `11-VERIFICATION.md`, 3/3 criteria PASS):**
- YAML frontmatter specs in all three prompts (`prompts/check.md:40-48`, `prompts/code-review.md:44-55`, `prompts/execute.md:112-131`).
- gsd-core reference integration (revision-loop, thinking-models-verification, thinking-models-execution, verification-patterns) — all 5 cited `~/.claude/gsd-core/...` paths resolve on disk.
- Config passing: `DISPATCH_DEPTH`/`DISPATCH_ITERATION`/`DISPATCH_MAX_ITERATIONS` parsed+validated (`scripts/gsd-dispatch.sh:225-243`), `{{DEPTH}}`/`{{ITERATION}}`/`{{MAX_ITERATIONS}}`/`{{CONFIG}}` substituted (`:423-444`), 7-line `CONFIG_BLOCK` (`:323-329`).
- Iteration auto-inference from existing versioned outputs for check/code-review (`:304-322`).
- Canonical + versioned audit-copy output contract (D1 reconciliation) and gsd-core SUMMARY schema (D2 reconciliation).
- Phase 12 dependency declared (`12-01-PLAN.md:10` → `depends_on: [11-01, 11-02]`); full test suite green (config-block 9/9; dispatch 58/0; chain 11/0; debug 11/0; finalize 10/0; cross-project-e2e 10/0).

**Remaining work (this is what a planner must break down):**
1. **MEDIUM-1** (`11-VERIFICATION.md:94`, `scripts/gsd-dispatch.sh:307`): wave-notation phase (`16.1`) iteration auto-inference silently wrong — `printf "%02d" 16.1` prints `16` with stderr suppressed → `ITERATION=1` instead of 3. Fix specified below (pad only purely-numeric phases + add A10 regression test).
2. **MEDIUM** (`11-REVIEW.md:47`, `prompts/check.md:50`, `ADR-0002:80`): false claim "gsd-core revision-loop reads PLAN-CHECK.md" — gsd-core never reads PLAN-CHECK files; its revision-loop parses the checker's **return-message** `## Issues` YAML block (`~/.claude/gsd-core/references/revision-loop.md:46-52`). One-line text correction (no code change).
3. **LOWs** (deferrable): double-pad in `prompts/code-review.md:25`; inferred-iteration-not-clamped display quirk (`gsd-dispatch.sh:304-322`); misleading test comment (`tests/test-dispatch-config-block.sh:87`).

**Research status**: COMPLETE — no blocking unknowns; 1 non-critical open decision (whether to close the residuals inside Phase 11 vs. defer to Phase 13).

---

## 1. Technical Requirements

The ROADMAP goal decomposes into these concrete capabilities. Each is verified against live source.

| # | Capability | Evidence (live code) | Status |
|---|-----------|----------------------|--------|
| TR1 | All 3 in-scope prompts carry YAML frontmatter (status + severity/count fields) | `prompts/check.md:40-48`, `prompts/code-review.md:44-55`, `prompts/execute.md:112-131` | ✅ DONE |
| TR2 | check.md references revision-loop + thinking-models-verification | `prompts/check.md:17-18` | ✅ DONE |
| TR3 | code-review.md references thinking-models-verification + verification-patterns | `prompts/code-review.md:16` | ✅ DONE |
| TR4 | execute.md references thinking-models-execution | `prompts/execute.md:106` | ✅ DONE |
| TR5 | execute.md specifies gsd-core-schema SUMMARY.md (status/key-files/requirements-completed REQUIRED/optional coverage) | `prompts/execute.md:112-131` + `~/.claude/gsd-core/templates/summary.md` | ✅ DONE |
| TR6 | Dispatcher parses+validates `DISPATCH_DEPTH` (quick/standard/deep) | `scripts/gsd-dispatch.sh:225-233` | ✅ DONE |
| TR7 | Dispatcher parses+validates `DISPATCH_ITERATION`, `DISPATCH_MAX_ITERATIONS` (positive ints) | `scripts/gsd-dispatch.sh:234-243` | ✅ DONE |
| TR8 | Dispatcher tracks/infers iteration from existing versioned outputs (check/code-review only) | `scripts/gsd-dispatch.sh:304-322` | ⚠️ DONE WITH DEFECT (MEDIUM-1, wave-notation) |
| TR9 | `{{CONFIG}}` block (mode/model/variant/depth/iteration/max_iterations/today, 7 lines) built and passed | `scripts/gsd-dispatch.sh:323-329` | ✅ DONE |
| TR10 | `build_prompt()` substitutes `{{DEPTH}}`/`{{ITERATION}}`/`{{MAX_ITERATIONS}}`/`{{CONFIG}}` (in addition to original 4) | `scripts/gsd-dispatch.sh:423-444` | ✅ DONE |
| TR11 | Canonical + versioned audit-copy output (`{{PHASE}}-PLAN-CHECK.md` / `{{PHASE}}-REVIEW.md` + `-{{ITERATION}}.md`) | `prompts/check.md:50`, `prompts/code-review.md:57` | ✅ DONE |
| TR12 | `## Issues` + YAML block contract (dimension/severity/finding/affected_field/suggested_fix) in check output | `prompts/check.md:60-68` | ✅ DONE |
| TR13 | Phase 12 unblocked (dependency declared) | `.planning/phases/12-dispatch-prompts-alignment-p3/12-01-PLAN.md:10` | ✅ DONE |
| TR14 | Residual review defects resolved (MEDIUM-1 + claim MEDIUM + LOWs) | see Recommended Approach §3.2 | ❌ REMAINING |

Scope note (ROADMAP I10): "所有 prompts 有 YAML frontmatter" means the **3 in-scope prompts**; `plan/revise/research/pattern-map` → Phase 13, `code-fixer/verify` → Phase 12. Not an ambiguity — confirmed by ROADMAP 改動清單 and ADR-0002.

---

## 2. Current State

### 2.1 What already exists (implemented, verified)

**prompts/check.md** (70 lines) — aligned:
- L15-16: revision-loop iteration context ("This is check iteration {{ITERATION}} of max {{MAX_ITERATIONS}}...").
- L17-18: cites `~/.claude/gsd-core/references/revision-loop.md` and `thinking-models-verification.md`.
- L40-48: YAML frontmatter spec `status: issues_found|verification_passed`, `blockers/warnings/info`, `iteration/max_iterations`.
- L50: output spec — canonical `{{PHASE}}-PLAN-CHECK.md` + identical audit copy `{{PHASE}}-PLAN-CHECK-{{ITERATION}}.md`.
- L60-68: `## Issues` + YAML block (dimension/severity/finding/affected_field/suggested_fix) "in BOTH the file and your final printed summary return message".

**prompts/code-review.md** (82 lines) — aligned:
- L14: `Review depth: {{DEPTH}} (quick | standard | deep)`.
- L15: iteration context; L16: thinking-models-verification + verification-patterns refs.
- L25: commit-search fallback patterns (contains the LOW double-pad defect — see §4).
- L44-55: frontmatter spec `status: clean|issues_found`, `files_reviewed`, `critical/high/medium/low/total`, `iteration/max_iterations`.
- L57: canonical `{{PHASE}}-REVIEW.md` + audit copy `{{PHASE}}-REVIEW-{{ITERATION}}.md`.

**prompts/execute.md** (134 lines) — aligned:
- L106: thinking-models-execution ref; L108: `{{CONFIG}}` block consumption + iteration context.
- L110: per-plan artifact spec `{{PHASE}}-NN-SUMMARY.md` (strict gsd-core `{phase}-{plan}-SUMMARY.md`).
- L112-131: gsd-core SUMMARY schema (phase/plan/status complete|halted/key-files/requirements-completed REQUIRED/optional coverage/human_judgment; exit_code/timestamps as ignored optional extras).

**scripts/gsd-dispatch.sh** (905 lines) — config plumbing:
- L225-233: `DISPATCH_DEPTH` parse + validate (quick/standard/deep; else exit 1).
- L234-238: `DISPATCH_ITERATION` validate `^[1-9][0-9]*$`.
- L239-243: `DISPATCH_MAX_ITERATIONS` validate `^[1-9][0-9]*$` (default 3).
- L282-302: ADR-0003 MODE gate (real dispatch rejects unset MODE; DRY-RUN defaults to execute).
- L304-322: iteration auto-inference (check/code-review only; **L307 is MEDIUM-1** — `PADDED_PHASE=$(printf "%02d" "$PHASE" 2>/dev/null || echo "$PHASE")`).
- L323-329: 7-line `CONFIG_BLOCK` (mode/model/variant/depth/iteration/max_iterations/today).
- L423-444: `build_prompt()` python substitution — zero-pads `{{PHASE}}` via `f"{int(phase):02d}" if phase.isdigit() else phase` (L433; note: this one handles wave-notation correctly, the L307 shell one does not), substitutes the original 4 + 4 new placeholders.
- L605-625: DRY_RUN block prints DEPTH/ITERATION/MAX_ITERATIONS/CONFIG_BLOCK_LINES/PROMPT_PLACEHOLDERS_LEFT.

**tests/test-dispatch-config-block.sh** (141 lines) — 9 assertions A1-A9 (env parsing, 4 new substitutions, defaults, invalid-value rejection, CONFIG_BLOCK_LINES=7, glob widening, single-digit A9 regression).

**gsd-core consumers confirmed on disk** (external, read-only):
- `~/.claude/gsd-core/workflows/execute-phase.md:1225-1226` — `REVIEW_FILE="${PHASE_DIR}/${PADDED}-REVIEW.md"` + `status:` frontmatter gate.
- `~/.claude/gsd-core/workflows/code-review.md:515` — `REVIEW_PATH="${PHASE_DIR}/${PADDED_PHASE}-REVIEW.md"`.
- `~/.claude/gsd-core/templates/summary.md` — key-files/requirements-completed(REQUIRED)/coverage/status.
- `~/.claude/gsd-core/references/revision-loop.md:46-52` — `## Issues` + YAML block consumed from **checker return message**, not the file.

### 2.2 Gaps (what still needs to change)

| Gap | Location | Severity | Why |
|-----|----------|----------|-----|
| Wave-notation phase iteration inference silently wrong | `scripts/gsd-dispatch.sh:307` | MEDIUM-1 | `printf "%02d" 16.1` → `16` (stderr suppressed); fixture `16.1-REVIEW-2.md` → `ITERATION=1`, expected 3. Real defect in a Phase 11 deliverable (R3.2); affects only check/code-review dispatch of sub-phases (e.g. `16.1`) without explicit `DISPATCH_ITERATION`. Integer phases (11/12) correct. |
| False gsd-core consumption claim | `prompts/check.md:50` + `ADR-0002:80` | MEDIUM | "canonical file — gsd-core revision-loop ... read this one" — gsd-core never greps for PLAN-CHECK files (0 matches recursive). Real consumption = dispatcher reads file; gsd-core parses the return-message `## Issues` block. Runtime works; claim accuracy is the phase's core purpose, so fix the text. |
| `(Phase 0{{PHASE}})` double-pads | `prompts/code-review.md:25` | LOW | Zero-padded PHASE already → `Phase 001`/`Phase 011`; commit messages are unpadded `(phase-3)`. |
| Inferred iteration not clamped to MAX_ITERATIONS | `scripts/gsd-dispatch.sh:304-322` | LOW | Phase 11 dir now infers `ITERATION=5` for code-review while revision-loop cap is 3; display-only quirk. |
| Misleading test comment | `tests/test-dispatch-config-block.sh:87` | LOW | Comment says "unset MODE ... scoped to check/code-review" but validation at `gsd-dispatch.sh:234` is unconditional. |

---

## 3. Recommended Approach

### 3.1 Alternatives considered

- **Alt A — Close Phase 11 as-is; fold residuals into Phase 13 polish.** ADR-0002 explicitly permits the claim MEDIUM to "land in Phase 13 polish"; the LOWs are deferrable. Cheapest; but leaves a verified-real R3.2 defect (MEDIUM-1) unshipped and two documents (`ADR-0002`, `prompts/check.md`) carrying a false statement about the very alignment this phase exists to do — undermines the phase's intent and misleads every future gsd-plan-checker agent.
- **Alt B — Small Wave 3 (plan `11-03`) inside Phase 11: fix MEDIUM-1 + claim MEDIUM + LOWs, add A10 regression test, re-run verification, tick ROADMAP checkboxes.** ~1-2h. Fully honors the review gate ("fix MEDIUM-1 before merge-ready" per `11-VERIFICATION.md:107`) and leaves the ADR/docs correct. **RECOMMENDED.**
- **Alt C — Re-plan the entire phase from scratch.** Wasteful; all 3 criteria already verified PASS. Rejected.

### 3.2 Architecture decisions (locked here, planner implements)

1. **MEDIUM-1 fix** — in `scripts/gsd-dispatch.sh:307`, change to pad only purely-numeric phases:
   ```bash
   PADDED_PHASE="$PHASE"
   [[ "$PHASE" =~ ^[0-9]+$ ]] && PADDED_PHASE="$(printf "%02d" "$PHASE")"
   ```
   Add A10 to `tests/test-dispatch-config-block.sh` mirroring A9: fixture `16.1-REVIEW-2.md` under a `16.1-...` phase dir + `MODE=code-review DISPATCH_DRY_RUN=1 gsd-dispatch.sh 16.1` → expect `DRY_RUN: ITERATION=3`. Re-run suite (9→10 assertions) + 3-mode dry-run.
2. **Claim MEDIUM fix** — one-line text correction at `prompts/check.md:50` and `ADR-0002:80`: gsd-core's revision-loop parses the checker's **return-message** `## Issues` YAML block (`revision-loop.md:46-52`); the canonical file is read by the **gsd-addon dispatcher** (`gsd-dispatch.sh` + `gsd-dispatch-chain.sh` glob `*-PLAN-CHECK*.md`). No code change.
3. **LOW fixes** (do in same wave, each a one-liner): drop literal `0` in `prompts/code-review.md:25`; optionally clamp inferred iteration to `DISPATCH_MAX_ITERATIONS` or document N-can-exceed-cap in `DEVELOPMENT-WORKFLOW.md`; correct the comment at `tests/test-dispatch-config-block.sh:87`.
4. **Close-out** — after Wave 3 passes: re-run `bash tests/test-dispatch-config-block.sh` (10/10) + full suite; re-run the 3-mode dry-run; mark ROADMAP Phase 11 success criteria checked; update `STATE.md`.

### 3.3 Trade-offs

- Alt B vs Alt A: +1-2h cost buys claim accuracy (the phase's raison d'être), a fixed R3.2 defect, and a clean merge verdict — low cost, high alignment value. No downside beyond schedule; residuals are small and independent of Phase 12 start (Phase 12 depends only on the prompt output contracts, already delivered).
- Clamping inferred iteration (LOW): document-vs-clamp — clamping is cleaner UX but masks the fact that audit copies accumulate beyond the revision-loop cap; documenting is zero-risk. Either is acceptable; **planner should pick document** to keep behavior transparent.

---

## 4. Common Pitfalls (project-specific)

1. **`printf "%02d"` mangles non-numeric/wave phases** (`gsd-dispatch.sh:307`, verified MEDIUM-1). `printf "%02d" 16.1` → `16` silently. Fix: pad only `^[0-9]+$` phases (already done correctly at `build_prompt()` L433 — use the same guard). Every new `printf "%02d"` on PHASE must carry the `^[0-9]+$` guard.
2. **Zero-padding must be globally consistent with gsd-core's `PADDED` path** (LEARNING LOW-1/ITERATION-1, `execute-phase.md:1225`). gsd-addon `{{PHASE}}` is zero-padded; gsd-core reads `${PADDED}-REVIEW.md` = `01-`/`11-`. A single-digit phase written unpadded (`3-REVIEW.md`) is silently never found → gate treats phase as "clean" (worst silent-failure mode). Fixed in current code; any new prompt/glob must match.
3. **Line-count assertions on `CONFIG_BLOCK` are trailing-newline-sensitive** (LEARNING B1: 8 vs 7, burned 3 check rounds). `grep -c ''` counts lines +1 for trailing newline. Assert `CONFIG_BLOCK_LINES=7`; if the block changes, recount via `printf '%s\n' "$CONFIG_BLOCK" | grep -c ''` **and** `wc -l` and keep the plan's assertions in sync.
4. **The revision-loop contract is the checker's *return message*, not the PLAN-CHECK file** (`revision-loop.md:46-52`, current MEDIUM). Do not claim gsd-core reads PLAN-CHECK files; the `## Issues` block must appear in the printed summary. The file is for the gsd-addon dispatcher's glob.
5. **`~` is not expanded inside `test -f "$ref"`** (VERIFICATION §Deviations). Any verification scanning gsd-core refs must `~`→`$HOME` first, and strip trailing CJK/ASCII punctuation (`sed 's/[.,:;)]*$//'`) or refs "fail" to resolve.
6. **`grep` BRE quirk: unescaped `*` after a quote is a quantifier** (11-01 A7). `grep -q "name '*-PLAN-CHECK\\*.md'"` never matches; use `grep -Fq` for literal patterns.
7. **Frontmatter option values read as literals by agents** (LEARNING LOW-4 / REVIEW-1 LOW-4). `status: clean | issues_found` can be treated as a literal string. Current prompts mitigate with `<write exactly one of: ...>`; keep that phrasing — it also means verify greps must match the new form, not the old bare form (REVIEW iteration-2 MEDIUM-1 lesson).
8. **Verification greps are promises** — every prompt-text edit must be re-checked against the plan's own verify commands (iteration-2 MEDIUM-1: changing `status: complete | halted` broke `grep -q '^status: complete | halted'`). Grep the *new* canonical phrasing.

---

## 5. Architectural Responsibility Map

| Capability | Layer | File(s) | Notes |
|-----------|-------|---------|-------|
| Prompt content contracts (frontmatter, refs, output spec) | Prompt layer | `prompts/check.md`, `prompts/code-review.md`, `prompts/execute.md` | Owned by gsd-addon; contents must match gsd-core contracts but never modify gsd-core |
| Config env parsing/validation | Orchestrator | `scripts/gsd-dispatch.sh:225-243` | bash; rejects invalid depth/iteration |
| Config injection (`{{CONFIG}}` + 4 substitutions) | Orchestrator | `scripts/gsd-dispatch.sh:323-329, 423-444` | python `str.replace`, no eval (no injection vector) |
| Iteration state tracking (auto-inference) | Orchestrator | `scripts/gsd-dispatch.sh:304-322` | **MEDIUM-1 fix site** |
| Dry-run verification surface | Orchestrator | `scripts/gsd-dispatch.sh:605-625` | DRY_RUN block = test surface |
| Test coverage | Test layer | `tests/test-dispatch-config-block.sh` (+ existing 7 suites) | A10 to add |
| Downstream consumption (execute-phase gate, REVIEW path, SUMMARY schema, revision-loop) | External consumer (READ-ONLY) | `~/.claude/gsd-core/workflows/execute-phase.md:1225-1226`, `code-review.md:515`, `templates/summary.md`, `references/revision-loop.md:46-52` | **Never modify** (PROJECT.md constraint); compatibility target only |
| Phase 12 dependency | Planning | `.planning/phases/12-.../12-01-PLAN.md:10` | Already `depends_on: [11-01, 11-02]` |
| Docs | Documentation | `DEVELOPMENT-WORKFLOW.md` 派工配置傳遞 section, `ADR-0002`, `11-CONTEXT.md` | ADR-0002:80 claim fix in scope |

Cross-layer dependency: prompts → dispatch config vars (orchestrator must provide `{{ITERATION}}` etc.); orchestrator → gsd-core path contracts (deterministic filenames); verification → PyYAML (`python3 -c 'import yaml'`) present on host. No tier ambiguity.

---

## 6. Open Questions

`OPEN_QUESTION_RATIO: 1/10 (10%)`
`RESEARCH_STATUS: COMPLETE`

| # | Question | Status | Rationale / Impact |
|---|----------|--------|--------------------|
| Q1 | Should the residual fixes (MEDIUM-1 + claim MEDIUM + LOWs) be closed inside Phase 11 as a Wave 3, or deferred to Phase 13 polish? | **[OPEN]** | This is a planner/product decision, not a research answer. `11-VERIFICATION.md:107` says "fix MEDIUM-1 before treating the phase as merge-ready"; `11-REVIEW.md:60` says "safe to land in Phase 13 polish if preferred." Both fixes are specified in §3.2. **Impact: non-blocking for planning** — the recommended plan (Alt B) covers both branches; the only difference is ROADMAP checkbox closure timing and whether the false ADR-0002:80 claim ships unshipped. |
| Q2 | Meaning of "所有 prompts 有 YAML frontmatter" (all 8 or in-scope 3)? | RESOLVED | ROADMAP 改動清單 scopes to check/code-review/execute; plan/revise/research/pattern-map → Phase 13, code-fixer/verify → Phase 12 (LEARNING I10). Not open. |
| Q3 | How to reconcile "versioned outputs" with gsd-core's deterministic paths? | RESOLVED | Canonical file + identical versioned audit copy (D1, signed off 2026-09-03 14:45 in `11-01-PLAN.md`). |
| Q4 | Which SUMMARY schema does gsd-core read? | RESOLVED | `~/.claude/gsd-core/templates/summary.md` — status complete|halted, key-files, requirements-completed (REQUIRED), optional coverage; exit_code/timestamps ignored (D2). |
| Q5 | Does gsd-core read PLAN-CHECK.md files? | RESOLVED | No — recursive grep returns zero; revision-loop parses the checker's return message (`revision-loop.md:46-52`). The current `check.md:50`/`ADR-0002:80` claim is wrong (→ Q1's MEDIUM). |
| Q6 | Is wave-notation iteration inference correct? | RESOLVED | No — MEDIUM-1 (`gsd-dispatch.sh:307`); exact fix + A10 test in §3.2. |
| Q7 | Any credentials/accounts/external dashboards needed? | RESOLVED | None — `11-02-SUMMARY.md:45` "no external credentials/dashboards required; no remaining human checkpoint." |
| Q8 | Any remaining design decisions? | RESOLVED | None — all locked via ADR-0001/0002/0003 + CONTEXT D1-D5 (`11-CONTEXT.md:180-182`). |
| Q9 | Does Phase 12 have its dependency on Phase 11 satisfied? | RESOLVED | Yes — `12-01-PLAN.md:10` `depends_on: [11-01, 11-02]` (SC7). |
| Q10 | Does the MODE gate (ADR-0003) interfere with Phase 11 work? | RESOLVED | No — real dispatch requires MODE; DRY-RUN defaults to execute (TDD-verified 58/58; `gsd-dispatch.sh:282-302`). |

---

## References

- `.planning/ROADMAP.md:471-492` (Phase 11), `:536-579` (legacy Phase 11 — Central Repo, superseded by renumbering)
- `.planning/PROJECT.md:173-198` (Phase 11-13 overview + locked decisions)
- `.planning/adr/0001`, `0002`, `0003`
- `.planning/phases/11-dispatch-prompts-alignment/11-REQUIREMENT.md`, `11-CONTEXT.md`, `11-01/11-02-SUMMARY.md`, `11-PLAN-CHECK.md`, `11-LEARNING.md`, `11-REVIEW.md`, `11-VERIFICATION.md`
- Live source: `prompts/check.md`, `prompts/code-review.md`, `prompts/execute.md`, `scripts/gsd-dispatch.sh`, `tests/test-dispatch-config-block.sh`
- External: `~/.claude/gsd-core/workflows/execute-phase.md:1225-1226`, `workflows/code-review.md:515`, `templates/summary.md`, `references/revision-loop.md:46-52`, `references/thinking-models-verification.md`, `references/thinking-models-execution.md`, `references/verification-patterns.md`

---

## Research Completeness Checklist

### 1. Technical Requirements
- [x] Each requirement decomposed into concrete technical capabilities (TR1-TR14 table)
- [x] Each capability has at least one file:line citation from the actual codebase
- [x] Open questions research cannot answer marked [OPEN] (Q1 only)
- [x] For Q1: documented WHY — planner/product decision (deploy vs defer), not researchable

### 2. Current State
- [x] ≥3 file:line citations from actual source (10+ cited: prompts, gsd-dispatch.sh, tests, gsd-core consumers)
- [x] Gaps between current state and requirements explicitly identified (§2.2 table)
- [x] Code examples/configurations cited with exact line numbers
- [x] Incomplete items documented with reason (MEDIUM-1 defect, claim MEDIUM, 3 LOWs)

### 3. Recommended Approach
- [x] ≥2 alternative approaches considered (Alt A/B/C in §3.1)
- [x] Rationale for recommended approach documented (review gate + claim accuracy)
- [x] Architecture decisions made explicit (exact fix code in §3.2, not left to inference)
- [x] Trade-offs between alternatives documented (§3.3)

### 4. Common Pitfalls
- [x] ≥3 pitfalls specific to this stack/version (8 documented)
- [x] Each pitfall has a concrete fix (or documented [OPEN] where research can't resolve — none needed; all resolvable)
- [x] Pitfalls are project-specific (trailing-newline counting, `printf "%02d"` wave mangling, grep BRE quirk, gsd-core return-message contract, `~` expansion) — not generic framework advice

### 5. Architectural Responsibility Map
- [x] Each capability explicitly assigned to a layer/service (§5 table)
- [x] Cross-layer dependencies documented (prompts↔orchestrator↔gsd-core↔PyYAML)
- [x] Tier placement verified against PROJECT.md locked decisions (gsd-core is READ-ONLY consumer; prompts/orchestrator/tests are gsd-addon-owned — matches LOCKED D1-D5)
- [x] No unclear assignments [OPEN] — all tiers unambiguous

### 6. Open Questions Summary
- [x] All [OPEN] questions consolidated in a single section (Q1)
- [x] For Q1: reason documented (planner/product decision)
- [x] For Q1: impact on downstream phases documented (non-blocking; affects only merge-verdict timing / ROADMAP closure)

**OPEN_QUESTION_RATIO: 1/10 (10%) ≤ 20% → research is complete; planner can proceed.**