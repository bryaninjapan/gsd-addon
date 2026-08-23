# Experiment 2: 非同步 Checkpoint 設計

**Objective**: 設計一個 checkpoint 機制，讓本地 Claude 在等待並行派工時執行前置工作

---

## 問題重述

即使派工並行執行，本地 Claude 仍在**被動等待** dispatch 完成：

```
Timeline (sequential wait):
  T=0s    ┌─ dispatch research ──→ [opencode running, local idle]
  T=60s   ├─ receive RESEARCH.md
          ├─ dispatch pattern-map ──→ [opencode running, local idle]
  T=100s  ├─ receive PATTERNS.md
          ├─ read both, write PLAN.md
  T=130s  └─ done

  Total: 130s (本地 idle 100s)
```

**Opportunity**: 本地可在等待期間執行哪些工作?

---

## 非同步 Checkpoint 架構

### Design Concept

```
Local                          Checkpoint Files                Remote
──────────────────────────────────────────────────────────────────────

T=0s  ┌─ write
      │  wave-1-request.json
      │  {dispatch: [research]}
      └→ (no wait, continue immediately)
      │
      ├─ skeleton PLAN.md gen
      │  (structure, TOC, placeholders)
      │
      ├─ prepare CONTEXT.md
      │  (static inputs, ROADMAP snippet)
      │
      ├─ start unit tests (pre-flight)
      │
      ├─ poll wave-1-results.json
      │  (read RESEARCH.md exists?)
      │
T=60s ├─ write
      │  wave-2-request.json
      │  {dispatch: [pattern-map]}
      │  (can start **while** research still running)
      │
      ├─ continue PLAN.md draft
      │  (sections that don't need RESEARCH/PATTERNS)
      │
      ├─ poll wave-1-results.json
      │  → received RESEARCH.md ✓
      │
T=100s├─ poll wave-2-results.json
      │  → received PATTERNS.md ✓
      │
      ├─ finalize PLAN.md
      │  (merge RESEARCH + PATTERNS sections)
      │
T=120s└─ done

Local actively working: 120s (vs 100s waiting)
Speedup: +20s concurrent preprocessing
```

### Checkpoint File Format

**Wave Request** (local → remote):
```json
{
  "wave": 1,
  "timestamp": "2026-08-23T10:30:00Z",
  "dispatches": [
    {
      "id": "research",
      "mode": "research",
      "phase": 8,
      "timeout_sec": 300
    }
  ],
  "cancel_if_exists": ["wave-1-results.json"]
}
```

**Wave Results** (remote → local):
```json
{
  "wave": 1,
  "status": "completed",
  "timestamp": "2026-08-23T10:31:30Z",
  "results": {
    "research": {
      "exit_code": 0,
      "file": ".planning/phases/08-dispatch-reliability-hardening/RESEARCH.md",
      "size_bytes": 12345
    }
  }
}
```

---

## Implementation Strategy

### Phase 0: Framework (minimal)
- Checkpoint directory: `.planning/checkpoints/`
- Polling logic: `test -f wave-N-results.json`
- Timeout: 5min (give remote plenty of time)

### Phase 1: Local Preprocessing (easy)
- Skeleton PLAN.md generation (headers, structure)
- CONTEXT.md partial build (static sections)
- Cost estimate: ~30s

### Phase 2: Dispatch via Checkpoint (medium)
- gsd-dispatch wrapper that:
  1. Writes wave-N-request.json
  2. Returns immediately (no wait)
  3. Returns checkpoint path for caller to poll

### Phase 3: Remote Checkpoint Reader (hard)
- opencode side: monitor for wave-N-request.json
- Execute dispatch when requested
- Write wave-N-results.json with exit code + file info

---

## Success Criteria

- [ ] **E2E timing**: Checkpoint overhead ≤ 30% (120s vs optimal 93s)
- [ ] **Correctness**: Final PLAN.md identical to non-checkpoint run
- [ ] **Resilience**: Can recover after interruption (checkpoint is golden source)
- [ ] **Simplicity**: Local preprocessing < 100 lines of shell

---

## Design Risks

| Risk | Severity | Mitigation |
|------|----------|-----------|
| Checkpoint file stale/corrupt | HIGH | Timestamp validation + CRC check |
| Remote never writes results | MEDIUM | Timeout polling, fallback to sync dispatch |
| Parallelism gains < overhead | MEDIUM | Measure Phase 1 preprocessing time first |

---

## Recommended Path Forward

1. **Quick Win**: Implement Phase 1 (skeleton + context) in gsd-plan-phase
   - No checkpoint infrastructure needed
   - ~20s speedup with <5 lines added
   - Low risk

2. **Optional**: Full checkpoint framework (Phase 2-3)
   - Only if Phase 1 speedup insufficient
   - Requires opencode-side changes (harder)
   - Consider for Phase 9+

---

## Conclusion

**Checkpoint design is viable** but adds complexity. Recommend:

**Short-term**: Use **Exp 1 parallelism** (40% speedup) + **Phase 1 preprocessing** (10-20% speedup) = **50%+ total improvement**

**Long-term**: Full checkpoint framework (Phase 9+) for advanced scheduling

This gives Phase 8 a clear, implementable path without overengineering.
