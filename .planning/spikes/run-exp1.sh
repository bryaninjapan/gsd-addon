#!/bin/bash
# Experiment 1: Parallel Dispatch Safety Test

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PHASE_DIR="$REPO_ROOT/.planning/phases/08-dispatch-reliability-hardening"
SPIKE_DIR="$(dirname "$0")"
TIMEOUT_PER_DISPATCH=300  # 5 minutes per dispatch

echo "============================================"
echo "Exp 1: Parallel Dispatch Safety Test"
echo "============================================"
echo

# Cleanup old runs
echo "[1/5] Cleanup old baseline files..."
rm -f "$SPIKE_DIR"/baseline-*.md "$SPIKE_DIR"/parallel-*.md
rm -f "$PHASE_DIR"/RESEARCH.md "$PHASE_DIR"/PATTERNS.md
echo "  ✓ Cleaned"
echo

# Variant A: Sequential baseline
echo "[2/5] Sequential baseline (research)..."
start_time=$(date +%s)
if MODE=research bash "$REPO_ROOT/scripts/gsd-dispatch.sh" 8 >/dev/null 2>&1; then
  research_time=$(($(date +%s) - start_time))
  cp "$PHASE_DIR"/RESEARCH.md "$SPIKE_DIR"/baseline-research.md
  echo "  ✓ Completed in ${research_time}s"
else
  echo "  ✗ FAILED (exit code $?)"
  exit 1
fi
rm -f "$PHASE_DIR"/RESEARCH.md
echo

echo "[3/5] Sequential baseline (pattern-map)..."
start_time=$(date +%s)
if MODE=pattern-map bash "$REPO_ROOT/scripts/gsd-dispatch.sh" 8 >/dev/null 2>&1; then
  pattern_time=$(($(date +%s) - start_time))
  cp "$PHASE_DIR"/PATTERNS.md "$SPIKE_DIR"/baseline-patterns.md
  echo "  ✓ Completed in ${pattern_time}s"
else
  echo "  ✗ FAILED (exit code $?)"
  exit 1
fi
rm -f "$PHASE_DIR"/PATTERNS.md

sequential_total=$((research_time + pattern_time))
echo "  → Sequential total: ${sequential_total}s"
echo

# Variant B: Parallel dispatch
echo "[4/5] Parallel dispatch (research + pattern-map concurrently)..."
start_time=$(date +%s)

# Run both in background
( export MODE=research; bash "$REPO_ROOT/scripts/gsd-dispatch.sh" 8 ) >/dev/null 2>&1 &
research_pid=$!

( export MODE=pattern-map; bash "$REPO_ROOT/scripts/gsd-dispatch.sh" 8 ) >/dev/null 2>&1 &
pattern_pid=$!

# Wait for both to complete
research_rc=0
pattern_rc=0
wait "$research_pid" 2>/dev/null || research_rc=$?
wait "$pattern_pid" 2>/dev/null || pattern_rc=$?

parallel_time=$(($(date +%s) - start_time))

if [[ $research_rc -eq 0 ]] && [[ $pattern_rc -eq 0 ]]; then
  cp "$PHASE_DIR"/RESEARCH.md "$SPIKE_DIR"/parallel-research.md
  cp "$PHASE_DIR"/PATTERNS.md "$SPIKE_DIR"/parallel-patterns.md
  echo "  ✓ Both completed in ${parallel_time}s"
else
  echo "  ✗ One or both failed (research rc=$research_rc, pattern rc=$pattern_rc)"
  exit 1
fi
echo

# Verify output identity
echo "[5/5] Verify output integrity..."
if diff -q "$SPIKE_DIR"/baseline-research.md "$SPIKE_DIR"/parallel-research.md >/dev/null 2>&1; then
  echo "  ✓ RESEARCH.md identical"
else
  echo "  ✗ RESEARCH.md DIFFERS (content changed by concurrency!)"
  exit 1
fi

if diff -q "$SPIKE_DIR"/baseline-patterns.md "$SPIKE_DIR"/parallel-patterns.md >/dev/null 2>&1; then
  echo "  ✓ PATTERNS.md identical"
else
  echo "  ✗ PATTERNS.md DIFFERS (content changed by concurrency!)"
  exit 1
fi
echo

# Analysis
echo "============================================"
echo "RESULTS"
echo "============================================"
echo "Sequential: ${sequential_total}s (research ${research_time}s + pattern-map ${pattern_time}s)"
echo "Parallel:   ${parallel_time}s"

speedup=$(( (sequential_total * 100) / parallel_time ))
speedup_pct=$(( speedup - 100 ))

echo "Speedup:    ${speedup}% of sequential (${speedup_pct:+$speedup_pct}% faster)"
echo

if [[ $speedup_pct -ge 20 ]]; then
  echo "✅ VERDICT: Parallel dispatch VIABLE"
  echo "   - Outputs identical to sequential"
  echo "   - Time savings: ${speedup_pct}%"
  echo "   - Recommendation: Proceed to Exp 2"
  exit 0
else
  echo "⚠️  VERDICT: Parallel possible but minimal time savings"
  echo "   - Outputs identical"
  echo "   - Time savings: ${speedup_pct}% (< 20% threshold)"
  echo "   - Recommendation: Evaluate if worth complexity"
  exit 0
fi
