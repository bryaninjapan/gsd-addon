# Spike MANIFEST

**Title**: GSD Dispatch 派工協作流程優化 — 避免互相阻塞

**Status**: 🔄 In Progress (Exp 1 queued)

---

## Spike Scope

| Item | Status | Purpose |
|------|--------|---------|
| dispatch-collaboration-spike.md | ✅ | Main spike document (hypothesis + experiments) |
| exp1-parallel-dispatch.md | ✅ | Exp 1: Concurrency safety probe |
| (exp2, exp3 docs) | ⏳ | Queued after Exp 1 results |
| MANIFEST.md | ✅ | This file |

---

## Critical Path

```
Exp 1 (parallel safety)
  ├─ YES (safe) → Exp 2 (checkpoint design) → Exp 3 (scheduler PoC)
  └─ NO (unsafe) → Jump to "Mitigation analysis" (backlog / Phase 9)
```

---

## Observability

### Logging
- **Spike logs**: `.planning/spikes/*.md` (this directory)
- **Experiment outputs**:
  - Exp 1: baseline-{research,patterns}.md vs parallel run
  - Exp 2: checkpoint format design doc + integration estimate
  - Exp 3: PoC scheduler code + timing comparison

### Checkpoints
- [ ] Exp 1 complete → decision point (parallel safe?)
- [ ] Exp 2 (if safe) → design feasibility
- [ ] Exp 3 (if Exp 2 viable) → time savings validated
- [ ] Synthesis → recommendation for Phase 9

---

## Commitment & Handoff

**If spike succeeds** (all exps 🟢):
→ Write `.planning/spikes/SUMMARY.md`
→ Recommend Phase 9: Parallel Dispatch + Scheduler Implementation
→ Spike becomes project skill via `/gsd-spike --wrap-up`

**If spike blocked** (any exp 🔴):
→ Document blocker in SUMMARY.md
→ Add to backlog with mitigation notes
→ Reference in next spike or Phase 9 planning

---

## Timeline Estimate

- Exp 1: 5 min (simple parallel probe)
- Exp 2: 30 min (design doc + integration estimate)
- Exp 3: 45 min (minimal PoC + timing measurement)
- Synthesis: 15 min (recommendations + handoff)

**Total**: ~95 min

**Execution**: Can run in one focused session or split over checkpoints.

---

## Known Risks & Mitigations

| Risk | Severity | Mitigation |
|------|----------|-----------|
| Exp 1 fails (parallel unsafe) | HIGH | Stop here, document for backlog |
| opencode instance hang | MEDIUM | 5min timeout per dispatch in Exp 1 |
| Context overflow in synthesis | LOW | Keep spike docs concise, hand off to Phase 9 planner |

---

## Next Action

**Ready to execute Exp 1?** → Run `bash .planning/spikes/exp1-parallel-dispatch.sh`

(Note: Shell script version of Exp 1 to be created below)
