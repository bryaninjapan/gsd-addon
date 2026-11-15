#!/usr/bin/env bash
# test-dispatch-config-block.sh — gsd-dispatch.sh config block passing tests (Phase 11)
#
# Standalone bash test suite (bats not installed).
# Covers (plan 11-01 Task 1):
#   A1  script parses DISPATCH_DEPTH / DISPATCH_ITERATION / DISPATCH_MAX_ITERATIONS
#   A2  build_prompt() python substitutes {{DEPTH}}/{{ITERATION}}/{{MAX_ITERATIONS}}/{{CONFIG}}
#   A3  dry-run prints DRY_RUN: DEPTH=standard and DRY_RUN: ITERATION=1 (no versioned files)
#   A4  DISPATCH_DEPTH=bogus is rejected with a non-zero exit and clear message
#   A5  DISPATCH_ITERATION=abc and DISPATCH_MAX_ITERATIONS=0 are rejected
#   A6  dry-run prints CONFIG_BLOCK_LINES=7 and PROMPT_PLACEHOLDERS_LEFT=0
#   A7  check/code-review find globs widened to *-PLAN-CHECK*.md / *-REVIEW*.md
#   A8  existing versioned PLAN-CHECK-1.md → ITERATION auto-inferred to 2
#   A9  single-digit phase (3) with zero-padded dir (03-*) → inference works
#   A10 decimal phase (16.1) with 16.1-REVIEW-2.md → ITERATION auto-inferred to 3
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch.sh"
# Structural/content checks target the implementation script (not the shim; Phase 18 split)
_IMPL_SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-opencode.sh"
[[ -f "$_IMPL_SCRIPT" ]] || _IMPL_SCRIPT="$SCRIPT"
PASS_COUNT=0
FAIL_COUNT=0

# Canonical physical path (resolves macOS /var → /private/var symlink).
canon() {
  (cd "$1" 2>/dev/null && pwd -P) || echo "$1"
}

pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPDIR_FIXTURES="$(mktemp -d /tmp/gsd-config-block-test.XXXXXX)"
trap 'rm -rf "$TMPDIR_FIXTURES"' EXIT

# Fixture: H2-header ROADMAP with a Phase 11 section (gsd-addon's own style)
FIX="$TMPDIR_FIXTURES/fix"
mkdir -p "$FIX/.planning/phases/11-dummy"
git init -q "$FIX"
cat > "$FIX/.planning/ROADMAP.md" <<'EOF'
# Fixture Roadmap

## Phase 3: Single Digit Test
Goal text.

## Phase 11: Dispatch Prompts Alignment
Goal text.

## Phase 12: Next Phase
Next text.

## Phase 16.1: Decimal Phase Test
Decimal text.
EOF

# --- A1: script parses the three new env vars ---
if grep -q 'DISPATCH_DEPTH=' "$_IMPL_SCRIPT" \
   && grep -q 'DISPATCH_ITERATION=' "$_IMPL_SCRIPT" \
   && grep -q 'DISPATCH_MAX_ITERATIONS=' "$_IMPL_SCRIPT"; then
  pass "config-block-1: script parses DISPATCH_DEPTH/ITERATION/MAX_ITERATIONS"
else
  fail "config-block-1: missing DISPATCH_DEPTH/ITERATION/MAX_ITERATIONS parsing"
fi

# --- A2: build_prompt() python substitutes the four new placeholders ---
if grep -q '{{DEPTH}}' "$_IMPL_SCRIPT" \
   && grep -q '{{ITERATION}}' "$_IMPL_SCRIPT" \
   && grep -q '{{MAX_ITERATIONS}}' "$_IMPL_SCRIPT" \
   && grep -q '{{CONFIG}}' "$_IMPL_SCRIPT"; then
  pass "config-block-2: build_prompt substitutes DEPTH/ITERATION/MAX_ITERATIONS/CONFIG"
else
  fail "config-block-2: missing {{DEPTH}}/{{ITERATION}}/{{MAX_ITERATIONS}}/{{CONFIG}} substitution"
fi

# --- A3: dry-run default depth=standard, iteration=1 ---
OUT_A3="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR MODE=check DISPATCH_DRY_RUN=1 bash "$SCRIPT" 11 2>&1)"
if printf '%s\n' "$OUT_A3" | grep -q '^DRY_RUN: DEPTH=standard$' \
   && printf '%s\n' "$OUT_A3" | grep -q '^DRY_RUN: ITERATION=1$'; then
  pass "config-block-3: dry-run DEPTH=standard ITERATION=1 defaults"
else
  fail "config-block-3: dry-run defaults wrong: $(printf '%s\n' "$OUT_A3" | grep '^DRY_RUN: DEPTH=\|^DRY_RUN: ITERATION=' | tr '\n' ' ')"
fi

# --- A4: DISPATCH_DEPTH=bogus rejected ---
OUT_A4="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_DEPTH=bogus DISPATCH_DRY_RUN=1 bash "$SCRIPT" 11 2>&1)"
RC_A4=$?
if [[ $RC_A4 -ne 0 ]] && printf '%s\n' "$OUT_A4" | grep -q '必須是 quick、standard 或 deep'; then
  pass "config-block-4: DISPATCH_DEPTH=bogus rejected (exit $RC_A4)"
else
  fail "config-block-4: DISPATCH_DEPTH=bogus not rejected (rc=$RC_A4)"
fi

# --- A5: DISPATCH_ITERATION=abc and DISPATCH_MAX_ITERATIONS=0 rejected ---
# Note: DISPATCH_ITERATION validation runs globally on explicit values (auto-inference is scoped to check/code-review modes)
OUT_A5a="$(cd "$FIX" && env -u MODE -u RUNTIME_DIR -u TARGET_DIR DISPATCH_ITERATION=abc DISPATCH_DRY_RUN=1 bash "$SCRIPT" 11 2>&1)"
RC_A5a=$?
OUT_A5b="$(cd "$FIX" && env -u MODE -u RUNTIME_DIR -u TARGET_DIR DISPATCH_MAX_ITERATIONS=0 DISPATCH_DRY_RUN=1 bash "$SCRIPT" 11 2>&1)"
RC_A5b=$?
OUT_A5c="$(cd "$FIX" && env -u MODE -u RUNTIME_DIR -u TARGET_DIR DISPATCH_ITERATION=0 DISPATCH_DRY_RUN=1 bash "$SCRIPT" 11 2>&1)"
RC_A5c=$?
if [[ $RC_A5a -ne 0 ]] && [[ $RC_A5b -ne 0 ]] && [[ $RC_A5c -ne 0 ]]; then
  pass "config-block-5: DISPATCH_ITERATION=abc/0 and DISPATCH_MAX_ITERATIONS=0 rejected"
else
  fail "config-block-5: iteration/max_iterations validation failed (rc_a=$RC_A5a rc_b=$RC_A5b rc_c=$RC_A5c)"
fi

# --- A6: CONFIG_BLOCK_LINES=7 and PROMPT_PLACEHOLDERS_LEFT=0 ---
if printf '%s\n' "$OUT_A3" | grep -q '^DRY_RUN: CONFIG_BLOCK_LINES=7$' \
   && printf '%s\n' "$OUT_A3" | grep -q '^DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=0$'; then
  pass "config-block-6: CONFIG_BLOCK_LINES=7 and PROMPT_PLACEHOLDERS_LEFT=0"
else
  fail "config-block-6: config block/placeholder check failed: $(printf '%s\n' "$OUT_A3" | grep '^DRY_RUN: CONFIG_BLOCK_LINES=\|^DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=' | tr '\n' ' ')"
fi

# --- A7: check/code-review find globs widened ---
if grep -Fq "name '*-PLAN-CHECK*.md'" "$_IMPL_SCRIPT" \
   && grep -Fq "name '*-REVIEW*.md'" "$_IMPL_SCRIPT"; then
  pass "config-block-7: find globs widened to *-PLAN-CHECK*.md / *-REVIEW*.md"
else
  fail "config-block-7: find globs not widened"
fi

# --- A8: existing versioned PLAN-CHECK-1.md → ITERATION auto-inferred to 2 ---
cat > "$FIX/.planning/phases/11-dummy/11-PLAN-CHECK-1.md" <<'EOF'
# Phase 11 Plan Check
EOF
OUT_A8="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR MODE=check DISPATCH_DRY_RUN=1 bash "$SCRIPT" 11 2>&1)"
if printf '%s\n' "$OUT_A8" | grep -q '^DRY_RUN: ITERATION=2$'; then
  pass "config-block-8: versioned PLAN-CHECK-1.md → ITERATION=2 auto-inferred"
else
  fail "config-block-8: iteration auto-inference failed: $(printf '%s\n' "$OUT_A8" | grep '^DRY_RUN: ITERATION=' | tr '\n' ' ')"
fi

# --- A9: single-digit phase (3) with zero-padded dir (03-*) → inference works ---
mkdir -p "$FIX/.planning/phases/03-single-digit-test"
cat > "$FIX/.planning/phases/03-single-digit-test/03-REVIEW-2.md" <<'EOF'
# Phase 3 Code Review
EOF
OUT_A9="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR MODE=code-review DISPATCH_DRY_RUN=1 bash "$SCRIPT" 3 2>&1)"
if printf '%s\n' "$OUT_A9" | grep -q '^DRY_RUN: ITERATION=3$'; then
  pass "config-block-9: single-digit phase 3 with 03-REVIEW-2.md → ITERATION=3 auto-inferred"
else
  fail "config-block-9: single-digit inference failed: $(printf '%s\n' "$OUT_A9" | grep '^DRY_RUN: ITERATION=' | tr '\n' ' ')"
fi

# --- A10: decimal phase (16.1) with 16.1-REVIEW-2.md → ITERATION auto-inferred to 3 (MEDIUM-1 fix) ---
mkdir -p "$FIX/.planning/phases/16.1-decimal-test"
cat > "$FIX/.planning/phases/16.1-decimal-test/16.1-REVIEW-2.md" <<'EOF'
# Phase 16.1 Code Review
EOF
OUT_A10="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR MODE=code-review DISPATCH_DRY_RUN=1 bash "$SCRIPT" 16.1 2>&1)"
if printf '%s\n' "$OUT_A10" | grep -q '^DRY_RUN: ITERATION=3$'; then
  pass "config-block-10: decimal phase 16.1 with 16.1-REVIEW-2.md → ITERATION=3 auto-inferred"
else
  fail "config-block-10: decimal phase inference failed: $(printf '%s\n' "$OUT_A10" | grep '^DRY_RUN: ITERATION=' | tr '\n' ' ')"
fi

echo ""
echo "Results: $PASS_COUNT passed, $FAIL_COUNT failed"
[[ $FAIL_COUNT -eq 0 ]]