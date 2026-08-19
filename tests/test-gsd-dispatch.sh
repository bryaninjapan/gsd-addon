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

### Phase 6.2: H3 Wave Two
Wave two text.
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

# --- (2) fail-fast input rejection (plan 07-01 Task 2) ---
assert_fail_with_hint() {
  # usage: assert_fail_with_hint <label> <args...> <optional_env_pairs...>
  local label="$1"; shift
  local out rc
  out="$(env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" "$@" 2>&1)"
  rc=$?
  if [[ $rc -eq 0 ]]; then
    fail "$label: expected non-zero exit, got 0"
    return
  fi
  if printf '%s\n' "$out" | grep -q '^HINT:'; then
    pass "$label: rejected with HINT: line (exit $rc)"
  else
    fail "$label: no HINT: line in output: $out"
  fi
}

assert_fail_with_hint "--cwd flag" --cwd
assert_fail_with_hint "--plan flag" --plan x
assert_fail_with_hint "--target flag" --target opencode

# non-numeric phase: must mention numeric format with examples 3 and 6.2
OUT_BADPHASE="$(env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" abc 2>&1)"
RC_BADPHASE=$?
if [[ $RC_BADPHASE -ne 0 ]] \
   && printf '%s\n' "$OUT_BADPHASE" | grep -q '3、6.2' \
   && printf '%s\n' "$OUT_BADPHASE" | grep -q '^HINT:'; then
  pass "non-numeric phase 'abc' rejected with format examples + HINT"
else
  fail "non-numeric phase 'abc': rc=$RC_BADPHASE output=$OUT_BADPHASE"
fi

# wave notation 6.2 passes the format gate and reaches the DRY_RUN block
OUT_62="$(run_dry "$FIX_H3" 6.2)"
RC_62=$?
if [[ $RC_62 -eq 0 ]] && printf '%s\n' "$OUT_62" | grep -q '^DRY_RUN: PHASE=6.2'; then
  pass "wave notation '6.2' passes format gate and reaches DRY_RUN"
else
  fail "wave notation '6.2': rc=$RC_62 output=$OUT_62"
fi

# --help / -h still exit 0 (ordering guard)
for flag in --help -h; do
  out_help="$(env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" "$flag" 2>&1)"
  rc_help=$?
  if [[ $rc_help -eq 0 ]] && printf '%s\n' "$out_help" | grep -q '用法'; then
    pass "$flag still exits 0 and prints usage"
  else
    fail "$flag: rc=$rc_help output=$out_help"
  fi
done

# --- (3) cross-project pre-flight (plan 07-01 Task 3) ---
# missing ROADMAP: git repo but not a GSD project → exit 1 + HINT
OUT_NOGSD="$(cd "$FIX_NOGSD" && env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" 1 2>&1)"
RC_NOGSD=$?
if [[ $RC_NOGSD -ne 0 ]] && printf '%s\n' "$OUT_NOGSD" | grep -q '^HINT:' \
   && printf '%s\n' "$OUT_NOGSD" | grep -q 'ROADMAP.md'; then
  pass "non-GSD target (no ROADMAP.md) rejected with HINT"
else
  fail "non-GSD target: rc=$RC_NOGSD output=$OUT_NOGSD"
fi

# phase not in ROADMAP: only Phases 1/2/6.2 defined → phase 99 rejected, HINT lists 1
OUT_99="$(run_dry "$FIX_H3" 99)"
RC_99=$?
if [[ $RC_99 -ne 0 ]] && printf '%s\n' "$OUT_99" | grep -q '^HINT: 可用的 phase:' \
   && printf '%s\n' "$OUT_99" | grep -q '1'; then
  pass "undefined phase 99 rejected; HINT lists available phases including 1"
else
  fail "undefined phase 99: rc=$RC_99 output=$OUT_99"
fi

# non-GSD plain directory (no git, no ROADMAP) → rejected instead of silently dispatching
mkdir -p "$TMPDIR_FIXTURES/plain-dir"
OUT_MISSING="$(cd "$TMPDIR_FIXTURES/plain-dir" && env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" 1 2>&1)"
RC_MISSING=$?
if [[ $RC_MISSING -ne 0 ]] && printf '%s\n' "$OUT_MISSING" | grep -q 'ROADMAP.md'; then
  pass "non-GSD plain directory (no git, no ROADMAP) rejected"
else
  fail "plain directory: rc=$RC_MISSING output=$OUT_MISSING"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0