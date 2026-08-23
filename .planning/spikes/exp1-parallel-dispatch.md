# Experiment 1: 並行派工安全性驗證

**Objective**: 測試同時發起多個 dispatch MODE 是否會導致文件衝突或狀態破壞

---

## Hypothesis

**H1.1**: Research + Pattern-map 可以並行執行，而不會產生文件 I/O 衝突
**H1.2**: 並行輸出與順序執行的結果相同（byte-identical RESEARCH.md 和 PATTERNS.md）
**H1.3**: 並行時間 = max(research_time, pattern_map_time)，≪ sequential 時間

---

## Test Design

### 受控環境
- 使用 **Phase 8** 作為測試對象（已知會執行 research + pattern-map）
- 測試目錄：`/Users/bryan/Documents/gsd-addon`
- 命令的輸出會進入：`.planning/phases/08-dispatch-reliability-hardening/`

### 測試策略
```bash
# Setup: clean slate
rm -f .planning/phases/08-dispatch-reliability-hardening/{RESEARCH,PATTERNS}.md

# Variant A: Sequential (baseline)
time MODE=research gsd-dispatch 8
time MODE=pattern-map gsd-dispatch 8

# Capture outputs
cp .planning/phases/08-dispatch-reliability-hardening/RESEARCH.md baseline-research.md
cp .planning/phases/08-dispatch-reliability-hardening/PATTERNS.md baseline-patterns.md

# Variant B: Parallel (concurrent)
rm -f .planning/phases/08-dispatch-reliability-hardening/{RESEARCH,PATTERNS}.md
time { MODE=research gsd-dispatch 8 & MODE=pattern-map gsd-dispatch 8 & wait; }

# Verify outputs match
diff baseline-research.md .planning/phases/08-dispatch-reliability-hardening/RESEARCH.md
diff baseline-patterns.md .planning/phases/08-dispatch-reliability-hardening/PATTERNS.md
```

### Success Criteria
- [ ] **No file errors**: No `EACCES`, `EEXIST`, or file-lock errors in stderr
- [ ] **Output identical**: Both RESEARCH.md and PATTERNS.md are byte-identical to sequential run
- [ ] **Both complete**: Both dispatch commands exit code 0
- [ ] **Time savings**: Wall-clock time ≤ 1.2× max(seq1, seq2) (≤20% overhead acceptable)

---

## Key Observations to Capture

1. **Concurrency model of opencode CLI**
   - Does opencode lock the checkout during execution?
   - Can multiple opencode instances write to the same `.planning/` simultaneously?

2. **File I/O patterns in gsd-dispatch**
   - Where are outputs written? (`.planning/phases/08-*/RESEARCH.md`, etc.)
   - Are there any temp files or shared state?

3. **Timing baseline**
   - Time each dispatch individually (sequential baseline)
   - Compare to parallel wall-clock time
   - Calculate speedup factor

---

## Risk Mitigation

| Risk | Mitigation |
|------|-----------|
| Parallel dispatch fails → fallback to sequential | This experiment is low-cost probe; safe to fail |
| File corruption → lose current state | Use `baseline-*.md` copies to restore |
| Opencode instance hang → blocks test | Set aggressive timeout (5min per dispatch) |

---

## Expected Outcomes

### Scenario A: Parallel Safe ✅
- Both MODE outputs are produced correctly
- No conflicts, no errors
- **Outcome**: Proceed to Exp 2 (checkpoint design)
- **Implication**: Phase 9 can implement parallel dispatch wrapper

### Scenario B: Parallel Unsafe ❌
- File conflicts (`EACCES` / `EEXIST`)
- One or both outputs corrupted/missing
- **Outcome**: Parallel dispatch blocked
- **Implication**: Explore alternative (e.g., file locking, sequential but pre-cached)

### Scenario C: Parallel Slow 🐢
- Runs without errors, but overhead > 20%
- **Outcome**: Evaluate cost-benefit
- **Implication**: May not be worth complexity; stick with sequential

---

## Findings

*To be populated after test run...*
