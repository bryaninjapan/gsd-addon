# Spike Progress Tracker

**Date Started**: 2026-08-23  
**Status**: 🔄 IN PROGRESS (3 experiments running in parallel)

---

## Experiment Execution Status

### ✅ Exp 1: Open Question Detection & Classification
**Agent**: ab41423fc48bf2edb  
**Status**: 🔄 RUNNING  
**Started**: 2026-08-23 (current session)  

**Objectives**:
- [ ] Identify dispatch logs with open question evidence
- [ ] Classify open question types (≥3 types)
- [ ] Map each type to root cause (prompt gap vs task structure)
- [ ] Generate optimization recommendations

**Expected Deliverables**:
- Open question type classification
- Root cause analysis per type
- Prompt optimization direction

**Dependencies**: None (can run independently)

---

### ✅ Exp 2: Prompt Optimization (Waiting for Exp 1)
**Status**: 🟡 PREPARED (Waiting for Exp 1 results)  
**Prep Document**: `/Users/bryan/Documents/gsd-addon/.planning/spikes/exp2-prep.md`

**Objectives**:
- [ ] Map Exp 1 findings to prompt gaps
- [ ] Rewrite plan.md, execute.md, research.md with constraints
- [ ] Add explicit decision rules and priority orderings
- [ ] Test optimized prompts on historical failure cases
- [ ] Verify: ≥80% reduction in open questions

**Expected Deliverables**:
- Optimized dispatch prompts (3 files)
- Constraint + decision rule sections
- Test results showing open question reduction

**Dependencies**: Exp 1 findings

**Blocked Until**: Exp 1 completes

---

### ✅ Exp 3: Checkpoint + Fallback Design
**Agent**: a5797d96e9e35b136  
**Status**: 🔄 RUNNING  
**Started**: 2026-08-23 (current session)  

**Objectives**:
- [ ] Design checkpoint format (JSON schema + examples)
- [ ] Design open question detection + pause mechanism
- [ ] Design dispatch resume logic (skip completed work)
- [ ] Assess feasibility & implementation complexity
- [ ] Recommend priority based on Exp 2 pre-decision % 

**Expected Deliverables**:
- Checkpoint format specification
- Open question detection flow
- Pause + resume process design
- Feasibility assessment
- Implementation priority recommendations

**Dependencies**: Partial (can proceed, will integrate Exp 2 results when available)

---

## Key Metrics

| Metric | Target | Status |
|--------|--------|--------|
| **Open Question Types Identified** | ≥ 3 | Pending Exp 1 |
| **Root Causes Mapped** | 100% | Pending Exp 1 |
| **Prompt Pre-Decision Coverage** | ≥ 80% | Pending Exp 2 |
| **Checkpoint Design Feasibility** | ≥ 70% | Pending Exp 3 |

---

## Timeline

### Current Phase
- **Exp 1 (Parallel)**: Analyzing dispatch logs → Open question classification
- **Exp 3 (Parallel)**: Designing checkpoint + fallback mechanism
- **Prep (Sequential)**: Exp 2 prompt optimization (after Exp 1 complete)

### Phase 2 (After Exp 1)
- **Exp 2**: Optimize prompts based on Exp 1 findings
- **Verify**: Test optimized prompts on historical failures

### Phase 3 (Final)
- **Integration**: Combine Exp 1, 2, 3 results
- **Handoff**: Produce spike deliverables for Phase 9

---

## Handoff Checklist

Once all experiments complete, spike will produce:

- [ ] **Open Question Classification** (.md document)
  - Types identified
  - Examples per type
  - Root cause per type

- [ ] **Optimized Dispatch Prompts** (3 files)
  - plan.md (with constraints + decision rules)
  - execute.md (with error handling + skip rules)
  - research.md (with completeness criteria)

- [ ] **Checkpoint Design Document** (.md)
  - JSON schema
  - Detection + pause flow
  - Resume logic
  - Feasibility assessment

- [ ] **Phase 9 Implementation Guide**
  - Which improvements to prioritize
  - Estimated effort per improvement
  - Risk & mitigation strategies

---

## Notes

- **Exp 1 & 3 running in parallel** to save time; Exp 2 waits for Exp 1
- All three experiments feed into Phase 9 implementation planning
- If Exp 2 pre-decision % is high (>80%), Checkpoint design can be simplified
- User emphasizes: **DO NOT fall back to local Claude Code execution** — must maintain cost optimization via remote models

