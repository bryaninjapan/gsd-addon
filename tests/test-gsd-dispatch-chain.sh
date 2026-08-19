#!/usr/bin/env bash
# test-gsd-dispatch-chain.sh — gsd-dispatch-chain.sh diagnostics tests
#
# Standalone bash test suite (bats not installed).
# Covers (plan 07-02):
#   - Parameter-validation guards (missing TARGET_DIR, missing .planning) fail fast
#   - Each research/plan/check validation arm references gsd-dispatch-debug
#     in its failure branch and computes a du size on success
#
# NOTE: full research→plan→check execution is covered by the human-verify
# checkpoint in plan 07-04 because it depends on a live opencode dispatch
# (the chain calls the installed ~/.claude/gsd-addon/scripts/gsd-dispatch.sh).
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-chain.sh"
PASS_COUNT=0
FAIL_COUNT=0

pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPDIR_FIXTURES="$(mktemp -d /tmp/gsd-dispatch-chain-test.XXXXXX)"
trap 'rm -rf "$TMPDIR_FIXTURES"' EXIT

# --- (1) parameter-validation guards (real run, no opencode) ---
# missing TARGET_DIR
OUT_MISSING="$(env TARGET_DIR="$TMPDIR_FIXTURES/does-not-exist" bash "$SCRIPT" 1 2>&1)"
RC_MISSING=$?
if [[ $RC_MISSING -ne 0 ]] && printf '%s\n' "$OUT_MISSING" | grep -q 'TARGET_DIR'; then
  pass "missing TARGET_DIR rejected (exit $RC_MISSING)"
else
  fail "missing TARGET_DIR: rc=$RC_MISSING output=$OUT_MISSING"
fi

# directory exists but lacks .planning
PLAIN_DIR="$TMPDIR_FIXTURES/plain-project"
mkdir -p "$PLAIN_DIR"
OUT_NOPLAN="$(env TARGET_DIR="$PLAIN_DIR" bash "$SCRIPT" 1 2>&1)"
RC_NOPLAN=$?
if [[ $RC_NOPLAN -ne 0 ]] && printf '%s\n' "$OUT_NOPLAN" | grep -q '\.planning'; then
  pass "directory without .planning rejected (exit $RC_NOPLAN)"
else
  fail "directory without .planning: rc=$RC_NOPLAN output=$OUT_NOPLAN"
fi

# --- (2) structural assertions on the validation block (per-arm, no opencode) ---
extract_arm() {
  local mode="$1"
  awk -v m="$mode" '
    $0 ~ "^[[:space:]]*" m "\\)$" { on=1; next }
    on && /;;/ { exit }
    on { print }
  ' "$SCRIPT"
}

for mode in research plan check; do
  BLOCK="$(extract_arm "$mode")"
  NOREFS="$(printf '%s\n' "$BLOCK" | grep -v '^[[:space:]]*#')"
  if printf '%s\n' "$NOREFS" | grep -q 'gsd-dispatch-debug'; then
    pass "$mode arm: failure branch references gsd-dispatch-debug"
  else
    fail "$mode arm: no gsd-dispatch-debug reference in: $BLOCK"
  fi
  if printf '%s\n' "$NOREFS" | grep -q 'du -ch'; then
    pass "$mode arm: success branch computes du size"
  else
    fail "$mode arm: no du size computation in: $BLOCK"
  fi
  if printf '%s\n' "$NOREFS" | grep -q '^[[:space:]]*exit 1'; then
    pass "$mode arm: fail-fast exit 1 preserved"
  else
    fail "$mode arm: no exit 1 in failure branch: $BLOCK"
  fi
done

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0