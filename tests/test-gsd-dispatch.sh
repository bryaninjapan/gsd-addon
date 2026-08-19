#!/usr/bin/env bash
# test-gsd-dispatch.sh — gsd-dispatch.sh resolution + validation tests
#
# Standalone bash test suite (bats not installed).
# Covers (plan 07-01):
#   (a) git-root auto-detection: no TARGET_DIR/RUNTIME_DIR → resolve to the git root
#   (b) TARGET_DIR env override still wins over auto-detection (backwards compat)
#   (c) LOG_DIR routes under <target>/.planning/soldier-logs (D-04)
#   (d) dual-header ROADMAP support: H2 "## Phase N:" and H3 "### Phase N:" both extract
#   (e) dry-run creates no log dir/file and never reaches opencode
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch.sh"
PASS_COUNT=0
FAIL_COUNT=0

# Canonical physical path (resolves macOS /var → /private/var symlink).
canon() {
  (cd "$1" 2>/dev/null && pwd -P) || echo "$1"
}

# Run the repo copy of gsd-dispatch.sh in dry-run mode from a given dir.
# usage: run_dry <dir> [phase] [extra_env...]
run_dry() {
  local dir="$1" phase="${2:-1}"
  shift 2
  ( cd "$dir" && env -u RUNTIME_DIR -u TARGET_DIR "$@" DISPATCH_DRY_RUN=1 bash "$SCRIPT" "$phase" 2>&1 )
}

pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPDIR_FIXTURES="$(mktemp -d /tmp/gsd-dispatch-test.XXXXXX)"
trap 'rm -rf "$TMPDIR_FIXTURES"' EXIT

# Fixture A: H3-header ROADMAP (GSD-standard / soapwavehealing style)
FIX_H3="$TMPDIR_FIXTURES/fix-h3"
mkdir -p "$FIX_H3/.planning"
git init -q "$FIX_H3"
cat > "$FIX_H3/.planning/ROADMAP.md" <<'EOF'
# Fixture H3 Roadmap

### Phase 1: H3 First Phase
Text one.

### Phase 2: H3 Second Phase
Text two.
EOF

# Fixture B: H2-header ROADMAP (gsd-addon's own style)
FIX_H2="$TMPDIR_FIXTURES/fix-h2"
mkdir -p "$FIX_H2/.planning"
git init -q "$FIX_H2"
cat > "$FIX_H2/.planning/ROADMAP.md" <<'EOF'
# Fixture H2 Roadmap

## Phase 1: H2 First Phase
Text one.

## Phase 2: H2 Second Phase
Text two.
EOF

# Fixture C: git repo but NOT a GSD project (no .planning/ROADMAP.md)
FIX_NOGSD="$TMPDIR_FIXTURES/fix-nogsd"
mkdir -p "$FIX_NOGSD"
git init -q "$FIX_NOGSD"

# --- (a) auto-detection: from inside H3 fixture, TARGET_DIR = fixture git root ---
OUT_A="$(run_dry "$FIX_H3" 1)"
RC_A=$?
if [[ $RC_A -eq 0 ]]; then
  TARGET_A="$(printf '%s\n' "$OUT_A" | grep '^DRY_RUN: TARGET_DIR=' | cut -d= -f2-)"
  EXPECT_A="$(canon "$FIX_H3")"
  if [[ "$(canon "$TARGET_A")" == "$EXPECT_A" ]]; then
    pass "auto-detect: TARGET_DIR resolves to git root ($TARGET_A)"
  else
    fail "auto-detect: TARGET_DIR=$TARGET_A, expected git root $EXPECT_A"
  fi
else
  fail "auto-detect: dry-run exited $RC_A: $OUT_A"
fi

# --- (b) TARGET_DIR override: TARGET_DIR=<fixtureB> from inside fixture A wins ---
OUT_B="$(cd "$FIX_H3" && env -u RUNTIME_DIR TARGET_DIR="$FIX_H2" DISPATCH_DRY_RUN=1 bash "$SCRIPT" 1 2>&1)"
RC_B=$?
if [[ $RC_B -eq 0 ]]; then
  TARGET_B="$(printf '%s\n' "$OUT_B" | grep '^DRY_RUN: TARGET_DIR=' | cut -d= -f2-)"
  if [[ "$(canon "$TARGET_B")" == "$(canon "$FIX_H2")" ]]; then
    pass "TARGET_DIR override: explicit env still wins ($TARGET_B)"
  else
    fail "TARGET_DIR override: TARGET_DIR=$TARGET_B, expected $FIX_H2"
  fi
else
  fail "TARGET_DIR override: dry-run exited $RC_B: $OUT_B"
fi

# --- (c) LOG_DIR: ends with <target>/.planning/soldier-logs ---
LOG_DIR_A="$(printf '%s\n' "$OUT_A" | grep '^DRY_RUN: LOG_DIR=' | cut -d= -f2-)"
TARGET_A2="$(printf '%s\n' "$OUT_A" | grep '^DRY_RUN: TARGET_DIR=' | cut -d= -f2-)"
if [[ -n "$LOG_DIR_A" ]] && [[ "${LOG_DIR_A%/.planning/soldier-logs}" != "$LOG_DIR_A" ]] \
   && [[ "$(canon "${LOG_DIR_A%/.planning/soldier-logs}")" == "$(canon "$TARGET_A2")" ]]; then
  pass "LOG_DIR routes under TARGET_DIR: $LOG_DIR_A"
else
  fail "LOG_DIR=$LOG_DIR_A; expected <TARGET_DIR>/.planning/soldier-logs (TARGET_DIR=$TARGET_A2)"
fi

# --- (d) dual-header: H3 and H2 fixtures both extract a phase section ---
LINES_H3="$(printf '%s\n' "$OUT_A" | grep '^DRY_RUN: PHASE_SECTION_LINES=' | cut -d= -f2-)"
if [[ "$LINES_H3" -gt 0 ]]; then
  pass "H3 header (### Phase 1:) extracted $LINES_H3 lines"
else
  fail "H3 header: PHASE_SECTION_LINES=$LINES_H3, expected > 0"
fi

OUT_H2="$(run_dry "$FIX_H2" 1)"
RC_H2=$?
if [[ $RC_H2 -ne 0 ]]; then
  fail "H2 header: dry-run exited $RC_H2: $OUT_H2"
else
  LINES_H2="$(printf '%s\n' "$OUT_H2" | grep '^DRY_RUN: PHASE_SECTION_LINES=' | cut -d= -f2-)"
  if [[ "$LINES_H2" -gt 0 ]]; then
    pass "H2 header (## Phase 1:) extracted $LINES_H2 lines"
  else
    fail "H2 header: PHASE_SECTION_LINES=$LINES_H2, expected > 0"
  fi
fi

# --- (e) dry-run creates no log dir/file under the fixture ---
if [[ ! -d "$FIX_H3/.planning/soldier-logs" ]]; then
  pass "dry-run created no soldier-logs dir"
else
  fail "dry-run created $FIX_H3/.planning/soldier-logs"
fi

# DRY_RUN block must contain all five lines
for key in TARGET_DIR LOG_DIR PHASE MODE PHASE_SECTION_LINES; do
  if printf '%s\n' "$OUT_A" | grep -q "^DRY_RUN: $key="; then
    pass "dry-run prints DRY_RUN: $key"
  else
    fail "dry-run missing DRY_RUN: $key"
  fi
done

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0