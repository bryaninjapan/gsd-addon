---
status: Proposed
date: 2026-09-02
deciders: bryan
related: ADR-0001
---

# ADR-0002: Dispatch Prompts — Alignment with gsd-core Standards

## Context

The gsd-addon派工 system calls gsd-core agents (gsd-planner, gsd-executor, gsd-code-reviewer, gsd-verifier) but uses local prompt templates (`prompts/*.md`) that were hand-written and not systematically aligned with gsd-core's standard workflows.

This causes output format mismatches:
- REVIEW.md lacks YAML frontmatter + status field (gsd-core expects this)
- Code-review depth configuration not passed to agent
- Verification patterns not integrated
- Code-fixer prompt doesn't exist (must create)
- Verify prompt doesn't exist (must create)
- Plan-check doesn't reference revision-loop or thinking-models

## Problem Statement

Without prompt alignment:
-派工 outputs cannot be consumed by gsd-core workflows (e.g. plan-review-convergence expects specific REVIEW.md format)
- Agents lack context for gsd-core-standard patterns (verification-patterns, thinking-models, revision-loop)
- Phase 11+ cannot reliably compose派工 output with gsd-core tooling
- Code-fixer and verify modes are missing entirely

## Decision

Systematically align all派工 prompts with gsd-core standards. This is a multi-step initiative split into phases:

### Phase 1: Audit & Documentation (This ADR)
- [ ] Document current state of each prompt
- [ ] Map each prompt to corresponding gsd-core workflow/reference
- [ ] Identify specific misalignments
- [ ] Create implementation plan

### Phase 2: High-Impact Alignment (Phase 11 blocker)
- [ ] prompts/check.md — add revision-loop, thinking-models-verification reference
- [ ] prompts/code-review.md — YAML frontmatter, depth config, thinking-models-verification
- [ ] prompts/execute.md — SUMMARY.md format spec, thinking-models-execution
- [ ] gsd-dispatch.sh — pass correct config blocks to agents

### Phase 3: New Prompts (Phase 11 ready)
- [ ] prompts/code-fixer.md — new, based on gsd-core/workflows/code-review-fix.md
- [ ] prompts/verify.md — new, based on gsd-core/workflows/verify-work.md

### Phase 4: Polish (Phase 12+)
- [ ] prompts/plan.md — revision loop awareness
- [ ] prompts/revise.md — planner-revision.md reference
- [ ] prompts/research.md — thinking-models-research
- [ ] prompts/pattern-map.md — pattern-mapper alignment

---

## Implementation Detail: Phase 2 Alignment Specifics

### prompts/check.md
**Current state:**
- Line 35: Outputs `{{PHASE}}-PLAN-CHECK.md` (no version)
- No frontmatter requirement
- No reference to revision-loop or thinking-models

**Changes needed (as implemented in Phase 11, reconciled with gsd-core consumers):**
1. Add frontmatter block (YAML), with iteration tracking:
   ```yaml
   status: issues_found | verification_passed
   blockers: N
   warnings: M
   info: K
   iteration: {{ITERATION}}
   max_iterations: {{MAX_ITERATIONS}}
   ```
2. Reference revision-loop.md pattern:
   - "This is check iteration {{ITERATION}} of max {{MAX_ITERATIONS}}"
   - "If blockers remain and iteration < {{MAX_ITERATIONS}}, plan will be revised and re-checked"
3. Import thinking-models-verification.md guidance
4. Output: canonical `{{PHASE}}-PLAN-CHECK.md` (primary artifact read by gsd-core revision-loop / dispatcher) + identical versioned audit copy `{{PHASE}}-PLAN-CHECK-{{ITERATION}}.md`
5. Return message must end with a `## Issues` heading + YAML block (dimension/severity/finding/affected_field/suggested_fix) per gsd-core `references/revision-loop.md` contract

**gsd-core references:**
- gsd-core/references/revision-loop.md
- gsd-core/references/thinking-models-verification.md
- gsd-core/workflows/plan-phase.md (lines ~200+)

### prompts/code-review.md
**Current state:**
- Line 40: Outputs `{{PHASE}}-REVIEW.md` (no version)
- No frontmatter
- No depth configuration
- No thinking-models reference

**Changes needed (as implemented in Phase 11, reconciled with gsd-core consumers):**
1. Add frontmatter requirement, with iteration tracking:
   ```yaml
   status: clean | issues_found
   files_reviewed: N
   critical: C
   high: H
   medium: M
   low: L
   total: C+H+M+L
   iteration: {{ITERATION}}
   max_iterations: {{MAX_ITERATIONS}}
   ```
2. Accept `{{DEPTH}}` parameter (quick/standard/deep)
3. Reference thinking-models-verification.md + verification-patterns.md
4. Output: canonical `{{PHASE}}-REVIEW.md` (primary artifact — gsd-core reads this via deterministic `REVIEW_FILE="${PHASE_DIR}/${PADDED}-REVIEW.md"` + `status:` gate in execute-phase/code-review) + identical versioned audit copy `{{PHASE}}-REVIEW-{{ITERATION}}.md`

**gsd-core references:**
- gsd-core/workflows/code-review.md (lines ~594-612)
- gsd-core/workflows/execute-phase.md (REVIEW_FILE deterministic path + status gate)
- gsd-core/references/thinking-models-verification.md
- gsd-core/references/verification-patterns.md

### prompts/execute.md
**Current state:**
- No SUMMARY.md format specification
- No thinking-models-execution reference
- No artifact spec

**Changes needed (as implemented in Phase 11, reconciled with gsd-core templates/summary.md):**
1. Specify SUMMARY.md frontmatter using the actual gsd-core schema (`~/.claude/gsd-core/templates/summary.md`):
   ```yaml
   phase: <phase-slug>
   plan: <NN> 或 combined
   status: complete | halted
   key-files:
     created: [list]
     modified: [list]
   requirements-completed: [plan frontmatter 的所有 REQ-ID]   # REQUIRED
   coverage:   # 可選;驅動 verify-work 的確定性 UAT 路由
     - id: <D-ID>
       description: <human-readable description>
       requirement: <REQ-ID>
       verification:
         - kind: unit | integration | e2e | manual_procedural | other
           ref: <test path 或 command invocation>
           status: pass | fail | unknown
       human_judgment: false   # REQUIRED boolean
   ```
   - `status: completed|blocked|interrupted`、`key_files`（底線）是**自創 schema,gsd-core 不讀**——已廢棄
   - `exit_code`/`timestamp_start`/`timestamp_end` 保留為非衝突的選用附加欄位（gsd-core 忽略未讀欄位）
2. Reference thinking-models-execution.md
 3. Per-plan artifact: `{{PHASE}}-NN-SUMMARY.md`（gsd-core `{phase}-{plan}-SUMMARY.md` 慣例）,不用單一 `{{PHASE}}-SUMMARY.md`

**gsd-core references:**
- gsd-core/workflows/execute-phase.md
- gsd-core/references/thinking-models-execution.md

---

## New Prompts to Create: Phase 3

### prompts/code-fixer.md
**Purpose:** Fix code-review findings (CRITICAL/HIGH issues)

**Based on:** gsd-core/workflows/code-review-fix.md

**Structure:**
```
Given REVIEW.md findings:
1. Parse CRITICAL/HIGH issues
2. For each issue, read the affected file
3. Apply fix inline (1 commit per issue)
4. Verify fix doesn't break build/tests
5. Output: fixed code + commit messages
```

**Inputs from dispatcher:**
- {{PHASE}}
- {{TARGET_DIR}}
- {{REVIEW_MD}} (path or content)
- {{ITERATION}} (which fix cycle)

**Output:**
- Modified source files (via git commits)
- code-fixer report (optional)

**gsd-core reference:**
- gsd-core/workflows/code-review-fix.md

### prompts/verify.md
**Purpose:** Verify phase goal achievement (post-execution)

**Based on:** gsd-core/workflows/verify-work.md

**Structure:**
```
Given PLAN.md success criteria:
1. Parse each criterion
2. Run verification command (if plan specifies one)
3. Classify: PASS | FAIL | PARTIAL
4. Output VERIFICATION.md with evidence
```

**Inputs:**
- {{PHASE}}
- {{TARGET_DIR}}
- {{PLAN_MD}} (paths to all PLAN.md files)
- {{SUMMARY_MD}} (execution summary)

**Output:**
- VERIFICATION.md with:
  ```yaml
  status: all_criteria_pass | some_criteria_fail
  criteria_pass: N
  criteria_fail: M
  ```

**Must reference:**
- verification-patterns.md (how to verify different criterion types)
- verification-overrides.md (user can override auto-verify)
- verify-command-path-resolvability.md (resolving paths in verification commands)

**gsd-core references:**
- gsd-core/workflows/verify-work.md
- gsd-core/references/verification-patterns.md
- gsd-core/references/verification-overrides.md
- gsd-core/references/verify-command-path-resolvability.md

---

## Implementation Order

1. **Phase 2** — Required for Phase 11 派工 to work with gsd-core
   - check.md (highest impact — affects all check iterations)
   - code-review.md (high impact — affects merge gate)
   - execute.md (medium impact — currently works, but format spec needed)
   - gsd-dispatch.sh (glue — pass correct configs)

2. **Phase 3** — Unblock Phase 11 execution
   - code-fixer.md (needed for mode=code-review with issues)
   - verify.md (needed for mode=verify)

3. **Phase 4** — Polish (post-Phase 11)
   - Remaining prompts

---

## Risk & Mitigation

**Risk: Breaking change to prompt outputs**
- Mitigation: Phase 11 is the first phase using new prompts; old phases (1-10) are unaffected
- Mitigation: Test with Phase 11 派工 before rolling back

**Risk: Agents don't support new config blocks**
- Mitigation: Verify gsd-code-reviewer accepts `depth` config (should, it's standard)
- Mitigation: Test locally before Phase 11

**Risk: Timing — Phase 11 may start before prompts are ready**
- Mitigation: Do Phase 2 before Phase 11 planning; Phase 3 before Phase 11 execution
- Mitigation: Phase 11 can use old prompts (non-blocking fallback)

---

## Decision Criteria

Each aligned prompt must pass:
1. **Output format** — matches gsd-core expectations (frontmatter, fields)
2. **Agent contract** — agent receives required config and context
3. **Downstream consumption** — output can be read by plan-review-convergence, revision-loop, etc.
4. **Testing** — Phase 11 派工 produces valid output

---

## References

### gsd-core Workflows
- gsd-core/workflows/plan-phase.md — plan-check invocation
- gsd-core/workflows/code-review.md — code-review invocation
- gsd-core/workflows/execute-phase.md — executor invocation
- gsd-core/workflows/code-review-fix.md — code-fixer pattern
- gsd-core/workflows/verify-work.md — verifier pattern
- gsd-core/workflows/plan-review-convergence.md — uses REVIEWS.md

### gsd-core References
- gsd-core/references/revision-loop.md — check-revise-escalate pattern
- gsd-core/references/thinking-models-verification.md — verification reasoning
- gsd-core/references/thinking-models-execution.md — execution reasoning
- gsd-core/references/thinking-models-planning.md — planning reasoning
- gsd-core/references/verification-patterns.md — how to verify criteria
- gsd-core/references/verification-overrides.md — user override rules
- gsd-core/references/verify-command-path-resolvability.md — verification commands

### gsd-addon Current
- gsd-addon/prompts/ (8 files to align)
- gsd-addon/scripts/gsd-dispatch.sh (dispatcher logic)

---

## Next Steps

1. **Approve this ADR** — commit as proposed
2. **Phase 11 Planning** — reference this ADR during `/gsd-plan-phase 11`
3. **Execute Phase 2** — implement check/code-review/execute/dispatch changes
4. **Test with Phase 11** —派工 should produce aligned outputs
5. **Phase 3** — add code-fixer, verify prompts
6. **Phase 12+** — Phase 4 polish prompts

---

**Status**: Proposed → Accepted (after review of Phase 2 implementation)  
**Related**: ADR-0001 (versioning), future ADR-0003 (dispatch state management)
