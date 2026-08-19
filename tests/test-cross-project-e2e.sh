#!/usr/bin/env bash
# test-cross-project-e2e.sh — cross-project dispatch resolution E2E (D-01/D-04)
#
# Standalone bash test suite (bats not installed) proving the corrected
# cross-project path end-to-end via the DISPATCH_DRY_RUN seam (no opencode).
# Reproduces the soapwavehealing Wave 2-5 failure scenario: dispatch from
# inside a project with no TARGET_DIR must resolve to that project's git root
# and route logs under its .planning/soldier-logs.
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch.sh"
PASS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }
skip() { echo "SKIP: $1"; SKIP_COUNT=$((SKIP_COUNT + 1)); }

# Canonical physical path (resolves macOS /var → /private/var symlink).
canon() {
  (cd "$1" 2>/dev/null && pwd -P) || echo "$1"
}

TMPDIR_FIXTURES="$(mktemp -d /tmp/cross-project-e2e.XXXXXX)"
trap 'rm -rf "$TMPDIR_FIXTURES"' EXIT

# --- (1) portable fixture E2E (always runs) ---
FIX="$TMPDIR_FIXTURES/fixture"
mkdir -p "$FIX/.planning"
git init -q "$FIX"
cat > "$FIX/.planning/ROADMAP.md" <<'EOF'
# Fixture Roadmap

### Phase 3: Fixture Phase
Fixture Phase 3 text.
EOF

OUT_FIX="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_DRY_RUN=1 bash "$SCRIPT" 3 2>&1)"
RC_FIX=$?
if [[ $RC_FIX -ne 0 ]]; then
  fail "fixture dry-run exited $RC_FIX: $OUT_FIX"
else
  TARGET_FIX="$(printf '%s\n' "$OUT_FIX" | grep '^DRY_RUN: TARGET_DIR=' | cut -d= -f2-)"
  LOG_FIX="$(printf '%s\n' "$OUT_FIX" | grep '^DRY_RUN: LOG_DIR=' | cut -d= -f2-)"
  LINES_FIX="$(printf '%s\n' "$OUT_FIX" | grep '^DRY_RUN: PHASE_SECTION_LINES=' | cut -d= -f2-)"
  EXPECT_FIX="$(cd "$FIX" && pwd -P)"
  if [[ "$(canon "$TARGET_FIX")" == "$EXPECT_FIX" ]]; then
    pass "fixture: auto-detected TARGET_DIR == fixture git root"
  else
    fail "fixture: TARGET_DIR=$TARGET_FIX expected $EXPECT_FIX"
  fi
  if [[ "${LOG_FIX%/.planning/soldier-logs}" != "$LOG_FIX" ]] \
     && [[ "$(canon "${LOG_FIX%/.planning/soldier-logs}")" == "$EXPECT_FIX" ]]; then
    pass "fixture: LOG_DIR routes under fixture .planning/soldier-logs"
  else
    fail "fixture: LOG_DIR=$LOG_FIX expected under $EXPECT_FIX/.planning/soldier-logs"
  fi
  if [[ "$LINES_FIX" -gt 0 ]]; then
    pass "fixture: PHASE_SECTION_LINES=$LINES_FIX (>0) for Phase 3"
  else
    fail "fixture: PHASE_SECTION_LINES=$LINES_FIX expected > 0"
  fi
  if [[ ! -d "$FIX/.planning/soldier-logs" ]]; then
    pass "fixture: dry-run created no soldier-logs dir"
  else
    fail "fixture: dry-run created soldier-logs dir"
  fi
fi

# --- (2) real soapwavehealing E2E (conditional, read-only) ---
SOA_SH="/Users/bryan/Documents/soapwavehealing"
if [[ -f "$SOA_SH/.planning/ROADMAP.md" ]]; then
  OUT_SOA="$(cd "$SOA_SH" && env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_DRY_RUN=1 bash "$SCRIPT" 3 2>&1)"
  RC_SOA=$?
  if [[ $RC_SOA -ne 0 ]]; then
    fail "soapwavehealing dry-run exited $RC_SOA: $OUT_SOA"
  else
    TARGET_SOA="$(printf '%s\n' "$OUT_SOA" | grep '^DRY_RUN: TARGET_DIR=' | cut -d= -f2-)"
    LOG_SOA="$(printf '%s\n' "$OUT_SOA" | grep '^DRY_RUN: LOG_DIR=' | cut -d= -f2-)"
    LINES_SOA="$(printf '%s\n' "$OUT_SOA" | grep '^DRY_RUN: PHASE_SECTION_LINES=' | cut -d= -f2-)"
    EXPECT_SOA="$(git -C "$SOA_SH" rev-parse --show-toplevel)"
    if [[ "$(canon "$TARGET_SOA")" == "$EXPECT_SOA" ]] || [[ "$(canon "$TARGET_SOA")" == "$(canon "$EXPECT_SOA")" ]]; then
      pass "soapwavehealing: auto-detected TARGET_DIR == its git root ($TARGET_SOA)"
    else
      fail "soapwavehealing: TARGET_DIR=$TARGET_SOA expected $EXPECT_SOA"
    fi
    if [[ "${LOG_SOA%/.planning/soldier-logs}" != "$LOG_SOA" ]] \
       && [[ "$(canon "${LOG_SOA%/.planning/soldier-logs}")" == "$(canon "$EXPECT_SOA")" ]]; then
      pass "soapwavehealing: LOG_DIR routes under its .planning/soldier-logs"
    else
      fail "soapwavehealing: LOG_DIR=$LOG_SOA expected under $EXPECT_SOA/.planning/soldier-logs"
    fi
    if [[ "$LINES_SOA" -gt 0 ]]; then
      pass "soapwavehealing: PHASE_SECTION_LINES=$LINES_SOA (>0) for Phase 3"
    else
      fail "soapwavehealing: PHASE_SECTION_LINES=$LINES_SOA expected > 0"
    fi
  fi
else
  skip "soapwavehealing not present (keeps suite portable/CI-safe)"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL / $SKIP_COUNT SKIP ──────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0