# Exp 2 Preparation: Prompt Optimization Analysis

**Date**: 2026-08-23  
**Status**: Ready for Exp 1 findings

---

## Current Prompt Analysis

Reviewed three key dispatch prompts:
- `prompts/plan.md` — planner role
- `prompts/execute.md` — executor role  
- `prompts/research.md` — researcher role

### Gaps Identified (Pre-Exp 1)

#### plan.md gaps:
```
MISSING CONSTRAINTS:
1. Task size budgeting
   - No mention of "max 2-3 tasks per plan file"
   - No time budget guidance ("expected time < 2 hours per task")
   
2. Decomposition strategy
   - No explicit "vertical slice first" guidance
   - No priority ordering when multiple approaches exist
   
3. Conflict resolution
   - No guidance for "phase goal vs locked decisions conflict"
   - No handling for "requirements too large to fit in phase"
   
4. Dependency management
   - Plan files must be acyclic, but no explicit "check for cycles" step
   - No clear guidance on "when to split into multiple plan files"
```

#### execute.md gaps:
```
MISSING DECISION RULES:
1. Error handling
   - "If task fails, fix code not verify command" is stated
   - But no guidance: "How to decide if it's truly code vs verify command bug?"
   - No prioritization: "Fail fast or retry? Skip and continue?"
   
2. Scope boundaries
   - "Do not touch files outside plan scope" stated
   - But no rule: "What if fixing task X requires touching files outside scope?"
   
3. Ambiguity resolution
   - "Make smallest deviation" stated
   - But no guidance: "What counts as 'smallest'? Code lines? Files changed?"
   
4. Task skipping
   - No explicit rule for: "When can a task be skipped? (unsupported env, missing prereq)"
```

#### research.md gaps:
```
MISSING CRITERIA:
1. Completeness standard
   - "Answer these 6 questions" stated
   - But no guidance: "What if I can't answer #5 (open questions)? Stop or continue?"
   
2. Evidence requirements
   - "Cite real file paths" requested
   - But no rule: "If file doesn't exist, assume it or flag as unknown?"
   
3. Handling ambiguity
   - "Do not re-derive what RESEARCH already answered" stated
   - But no rule: "If RESEARCH contradicts current code, which wins?"
```

---

## Expected Additions After Exp 1

Once Exp 1 identifies open question types, Exp 2 will:

1. **Map open questions to prompt gaps**
   - E.g., "too many task size options" → add time budget constraint
   - E.g., "how to prioritize conflicting approaches" → add decision rules

2. **Rewrite prompt sections with explicit rules**
   - Add constraint sections (time, scope, dependencies)
   - Add decision trees (if X then Y, else Z)
   - Add examples for ambiguous cases

3. **Test optimization**
   - Run optimized prompts on known failure cases
   - Verify: no new open questions
   - Verify: correctness unchanged

---

## Metrics to Track

- **Before**: Baseline open questions per dispatch (from Exp 1)
- **After**: Open questions per dispatch with optimized prompts
- **Target**: ≥80% reduction (i.e., >80% of open questions eliminated)

---

## Ready for: Exp 1 Completion

Once Exp 1 returns open question classification (types, triggers, examples), Exp 2 can:
1. Map each type to root cause (prompt gap vs task structure)
2. Write targeted constraint sections
3. Verify optimization via test dispatch

