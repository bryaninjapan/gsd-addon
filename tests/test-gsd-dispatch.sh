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
# Structural/content tests target the implementation script (not the shim)
_IMPL_SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-opencode.sh"
[[ -f "$_IMPL_SCRIPT" ]] || _IMPL_SCRIPT="$SCRIPT"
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
  ( cd "$dir" && env -u RUNTIME_DIR -u TARGET_DIR -u MODE "$@" DISPATCH_DRY_RUN=1 bash "$SCRIPT" "$phase" 2>&1 )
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

# DRY_RUN block must contain all listed lines
for key in TARGET_DIR LOG_DIR PHASE MODE PHASE_SECTION_LINES IDLE_TIMEOUT; do
  if printf '%s\n' "$OUT_A" | grep -q "^DRY_RUN: $key="; then
    pass "dry-run prints DRY_RUN: $key"
  else
    fail "dry-run missing DRY_RUN: $key"
  fi
done

# --- MODE 強制指定（實際派工時）測試 ---
# TEST 1: DRY-RUN 時無 MODE 允許（默認 execute）
OUT_DRY_NO_MODE="$(run_dry "$FIX_H3" 1)"
RC_DRY_NO_MODE=$?
if [[ $RC_DRY_NO_MODE -eq 0 ]] && printf '%s\n' "$OUT_DRY_NO_MODE" | grep -q 'DRY_RUN: MODE=execute'; then
  pass "DRY-RUN 無 MODE: 允許，默認 execute"
else
  fail "DRY-RUN 無 MODE: rc=$RC_DRY_NO_MODE; 應該使用默認 MODE; output=$OUT_DRY_NO_MODE"
fi

# TEST 2 (GREEN): 實際派工時無 MODE 必須拒絕
OUT_NO_MODE="$(cd "$FIX_H3" && env -u MODE -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" 1 2>&1)"
RC_NO_MODE=$?
if [[ $RC_NO_MODE -ne 0 ]] \
   && printf '%s\n' "$OUT_NO_MODE" | grep -q 'MODE 環境變數未設置'; then
  pass "實際派工無 MODE: 拒絕執行，提示 MODE 必須設置"
else
  fail "實際派工無 MODE: rc=$RC_NO_MODE; 應該拒絕; output=$OUT_NO_MODE"
fi

# TEST 3: 指定 MODE 時應該通過驗證
OUT_WITH_MODE="$(run_dry "$FIX_H3" 1 MODE=plan)"
RC_WITH_MODE=$?
if [[ $RC_WITH_MODE -eq 0 ]] && printf '%s\n' "$OUT_WITH_MODE" | grep -q '^DRY_RUN: MODE=plan'; then
  pass "MODE=plan: 通過 MODE 驗證，進入 DRY_RUN"
else
  fail "MODE=plan: rc=$RC_WITH_MODE; 應該通過驗證; output=$OUT_WITH_MODE"
fi

# TEST 4: 無效的 MODE 也應該拒絕
OUT_BAD_MODE="$(cd "$FIX_H3" && env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" 1 MODE=invalid 2>&1)"
RC_BAD_MODE=$?
if [[ $RC_BAD_MODE -ne 0 ]]; then
  pass "MODE=invalid: 拒絕無效 MODE"
else
  fail "MODE=invalid: rc=$RC_BAD_MODE; 應該拒絕無效 MODE; output=$OUT_BAD_MODE"
fi

# --- (2) fail-fast input rejection (plan 07-01 Task 2) ---
assert_fail_with_hint() {
  # usage: assert_fail_with_hint <label> <args...> <optional_env_pairs...>
  local label="$1"; shift
  local out rc
  # 指定 MODE 以跳過派工的強制檢查（這些測試檢查標誌，不是派工）
  out="$(env -u RUNTIME_DIR -u TARGET_DIR MODE=execute bash "$SCRIPT" "$@" 2>&1)"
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
OUT_BADPHASE="$(env -u RUNTIME_DIR -u TARGET_DIR MODE=execute bash "$SCRIPT" abc 2>&1)"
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
  out_help="$(env -u RUNTIME_DIR -u TARGET_DIR MODE=execute bash "$SCRIPT" "$flag" 2>&1)"
  rc_help=$?
  if [[ $rc_help -eq 0 ]] && printf '%s\n' "$out_help" | grep -q '用法'; then
    pass "$flag still exits 0 and prints usage"
  else
    fail "$flag: rc=$rc_help output=$out_help"
  fi
done

# --- (3) cross-project pre-flight (plan 07-01 Task 3) ---
# missing ROADMAP: git repo but not a GSD project → exit 1 + HINT
OUT_NOGSD="$(cd "$FIX_NOGSD" && env -u RUNTIME_DIR -u TARGET_DIR MODE=execute bash "$SCRIPT" 1 2>&1)"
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
OUT_MISSING="$(cd "$TMPDIR_FIXTURES/plain-dir" && env -u RUNTIME_DIR -u TARGET_DIR MODE=execute bash "$SCRIPT" 1 2>&1)"
RC_MISSING=$?
if [[ $RC_MISSING -ne 0 ]] && printf '%s\n' "$OUT_MISSING" | grep -q 'ROADMAP.md'; then
  pass "non-GSD plain directory (no git, no ROADMAP) rejected"
else
  fail "plain directory: rc=$RC_MISSING output=$OUT_MISSING"
fi

# --- (4) MODE=pattern-map (plan 08-01 Task 1) ---
# dry-run: template resolves, renders fully substituted, still creates nothing
OUT_PM="$(run_dry "$FIX_H3" 1 MODE=pattern-map)"
RC_PM=$?
if [[ $RC_PM -eq 0 ]]; then
  PM_PASS=1
  if ! printf '%s\n' "$OUT_PM" | grep -q '^DRY_RUN: MODE=pattern-map'; then
    PM_PASS=0
  fi
  PM_TEMPLATE="$(printf '%s\n' "$OUT_PM" | grep '^DRY_RUN: PROMPT_TEMPLATE=' | cut -d= -f2-)"
  if [[ "${PM_TEMPLATE%/prompts/pattern-map.md}" == "$PM_TEMPLATE" ]]; then
    PM_PASS=0
  fi
  PM_LINES="$(printf '%s\n' "$OUT_PM" | grep '^DRY_RUN: PROMPT_LINES=' | cut -d= -f2-)"
  if [[ -z "$PM_LINES" ]] || [[ "$PM_LINES" -le 0 ]]; then
    PM_PASS=0
  fi
  if ! printf '%s\n' "$OUT_PM" | grep -q '^DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=0'; then
    PM_PASS=0
  fi
  if [[ $PM_PASS -eq 1 ]]; then
    pass "pattern-map dry-run: template ends /prompts/pattern-map.md, renders $PM_LINES lines, 0 placeholders left"
  else
    fail "pattern-map dry-run assertions failed: output=$OUT_PM"
  fi
else
  fail "pattern-map dry-run: exited $RC_PM: $OUT_PM"
fi

# invalid MODE still rejected, naming pattern-map among the allowed modes
OUT_BOGUS="$(env -u RUNTIME_DIR -u TARGET_DIR MODE=bogus-mode bash "$SCRIPT" 1 2>&1)"
RC_BOGUS=$?
if [[ $RC_BOGUS -ne 0 ]] && printf '%s\n' "$OUT_BOGUS" | grep -q 'pattern-map'; then
  pass "invalid MODE=bogus-mode rejected and message names pattern-map"
else
  fail "invalid MODE=bogus-mode: rc=$RC_BOGUS output=$OUT_BOGUS"
fi

# --- (5) debug-log visibility (plan 08-01 Task 2) ---
# dry-run default: LOG_LEVEL=DEBUG, DEBUG_LOG_FILE under LOG_DIR ending -debug.log,
# and DEBUG stem shares the soldier log stem
OUT_DB="$(run_dry "$FIX_H3" 1)"
LOG_LEVEL_DB="$(printf '%s\n' "$OUT_DB" | grep '^DRY_RUN: LOG_LEVEL=' | cut -d= -f2-)"
DEBUG_LOG_FILE_DB="$(printf '%s\n' "$OUT_DB" | grep '^DRY_RUN: DEBUG_LOG_FILE=' | cut -d= -f2-)"
LOG_FILE_DB="$(printf '%s\n' "$OUT_DB" | grep '^DRY_RUN: LOG_FILE=' | cut -d= -f2-)"
LOG_DIR_DB="$(printf '%s\n' "$OUT_DB" | grep '^DRY_RUN: LOG_DIR=' | cut -d= -f2-)"
DB_PASS=1
if [[ "$LOG_LEVEL_DB" != "DEBUG" ]]; then DB_PASS=0; fi
if [[ "${DEBUG_LOG_FILE_DB%-debug.log}" == "$DEBUG_LOG_FILE_DB" ]]; then DB_PASS=0; fi
if [[ "${DEBUG_LOG_FILE_DB%/*}" != "$LOG_DIR_DB" ]]; then DB_PASS=0; fi
if [[ "${DEBUG_LOG_FILE_DB%-debug.log}.log" != "$LOG_FILE_DB" ]]; then DB_PASS=0; fi
if [[ $DB_PASS -eq 1 ]]; then
  pass "debug-log dry-run: LOG_LEVEL=DEBUG, DEBUG shares LOG_DIR + stem with soldier log"
else
  fail "debug-log dry-run: level=$LOG_LEVEL_DB debug=$DEBUG_LOG_FILE_DB soldier=$LOG_FILE_DB"
fi

# DISPATCH_LOG_LEVEL=INFO overrides the default
OUT_DBINFO="$(run_dry "$FIX_H3" 1 DISPATCH_LOG_LEVEL=INFO)"
if printf '%s\n' "$OUT_DBINFO" | grep -q '^DRY_RUN: LOG_LEVEL=INFO'; then
  pass "DISPATCH_LOG_LEVEL=INFO yields LOG_LEVEL=INFO"
else
  fail "DISPATCH_LOG_LEVEL=INFO: $OUT_DBINFO"
fi

# DISPATCH_LOG_LEVEL=nonsense exits non-zero
OUT_DBBAD="$(run_dry "$FIX_H3" 1 DISPATCH_LOG_LEVEL=nonsense || true)"
RC_DBBAD=$?
OUT_DBBAD_RC="$(env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_LOG_LEVEL=nonsense bash "$SCRIPT" 1 2>&1 || true)"
if printf '%s\n' "$OUT_DBBAD_RC" | grep -q '^HINT:'; then
  pass "DISPATCH_LOG_LEVEL=nonsense rejected with HINT: line"
else
  fail "DISPATCH_LOG_LEVEL=nonsense: rc=$RC_DBBAD output=$OUT_DBBAD_RC"
fi

# structural: four MODE touch points for pattern-map, comment lines filtered out
FILTERED="$(grep -v '^[[:space:]]*#' "$_IMPL_SCRIPT")"
ARM_COUNT="$(printf '%s\n' "$FILTERED" | grep -c 'pattern-map)')"
USAGE_COUNT="$(printf '%s\n' "$FILTERED" | grep -c 'MODE=pattern-map')"
CMP_COUNT="$(printf '%s\n' "$FILTERED" | grep -c '"$MODE" == "pattern-map"')"
if [[ "$ARM_COUNT" -ge 1 ]] && [[ "$USAGE_COUNT" -ge 1 ]] && [[ "$CMP_COUNT" -ge 2 ]]; then
  pass "structural: pattern-map case arm ($ARM_COUNT), usage line ($USAGE_COUNT), \$MODE comparisons ($CMP_COUNT)"
else
  fail "structural: arm=$ARM_COUNT usage=$USAGE_COUNT cmp=$CMP_COUNT (need ≥1, ≥1, ≥2)"
fi

# --- (5) stubbed-opencode end-to-end (plan 08-01 Task 1) ---
FIX_LIVE="$TMPDIR_FIXTURES/fix-live"
mkdir -p "$FIX_LIVE/.planning/phases/08-fixture"
git init -q "$FIX_LIVE"
cat > "$FIX_LIVE/.planning/ROADMAP.md" <<'EOF'
# Fixture Live Roadmap

### Phase 8: Fixture Live Phase
Analyze the existing codebase.
EOF
printf '# Phase 8 Pattern Map\n\n**Mapped:** 2026-08-20\n' > "$FIX_LIVE/.planning/phases/08-fixture/08-PATTERNS.md"

STUB_BIN="$TMPDIR_FIXTURES/stub-bin"
mkdir -p "$STUB_BIN"
cat > "$STUB_BIN/opencode" <<EOF
#!/bin/bash
echo "STUB_STDOUT_MARKER dispatch-complete"
echo "STUB_STDERR_MARKER debug-stream" >&2
# Emit session line to debug log (for extract_session_id testing)
# STUB_NO_SESSION=1 suppresses the session line so the env fallback path
# (OPENCODE_SESSION_ID) is actually exercised instead of the log regex.
if [[ "\${STUB_NO_SESSION:-}" != "1" ]]; then
  if [[ -n "\${STUB_SESSION_LINE:-}" ]]; then
    echo "\$STUB_SESSION_LINE" >&2
  else
    # Default: emit opencode-style session line
    echo "message=created id=ses_$(date +%s%N)" >&2
  fi
fi
if [[ -n "\${STUB_ARGS_OUT:-}" ]]; then
  printf '%s\n' "\$@" > "\$STUB_ARGS_OUT"
fi
exit 0
EOF
chmod +x "$STUB_BIN/opencode"

STUB_ARGS_OUT="$TMPDIR_FIXTURES/stub-args.txt"
OUT_LIVE="$(cd "$FIX_LIVE" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=pattern-map STUB_ARGS_OUT="$STUB_ARGS_OUT" bash "$SCRIPT" 8 2>&1)"
RC_LIVE=$?
if [[ $RC_LIVE -eq 0 ]]; then
  LIVE_PASS=1
  if ! printf '%s\n' "$OUT_LIVE" | grep -q '08-PATTERNS.md'; then
    LIVE_PASS=0
  fi
  if ! printf '%s\n' "$OUT_LIVE" | grep -q 'MODE=plan' ; then
    LIVE_PASS=0
  fi
  SOLDIER_LOGS=("$FIX_LIVE"/.planning/soldier-logs/phase-8-*.log)
  SOLDIER_REAL=()
  for f in "${SOLDIER_LOGS[@]}"; do
    [[ "$f" != *-debug.log ]] && SOLDIER_REAL+=("$f")
  done
  if [[ ${#SOLDIER_REAL[@]} -eq 1 ]] && [[ -s "${SOLDIER_REAL[0]}" ]] \
     && grep -q 'STUB_STDOUT_MARKER' "${SOLDIER_REAL[0]}"; then
    :
  else
    LIVE_PASS=0
  fi
  if [[ $LIVE_PASS -eq 1 ]]; then
    pass "stubbed-opencode pattern-map E2E: reports 08-PATTERNS.md, hints MODE=plan, soldier log has stdout marker"
  else
    fail "stubbed-opencode E2E assertions failed: rc=$RC_LIVE output=$OUT_LIVE"
  fi
else
  fail "stubbed-opencode E2E: exited $RC_LIVE: $OUT_LIVE"
fi

# Task 2 E2E: stub argv carried --print-logs / --log-level / DEBUG
ARGS_LIVE="$(cat "$STUB_ARGS_OUT" 2>/dev/null)"
ARG_PASS=1
if ! printf '%s\n' "$ARGS_LIVE" | grep -qx -- '--print-logs'; then ARG_PASS=0; fi
if ! printf '%s\n' "$ARGS_LIVE" | grep -qx -- '--log-level'; then ARG_PASS=0; fi
if ! printf '%s\n' "$ARGS_LIVE" | grep -qx 'DEBUG'; then ARG_PASS=0; fi
if [[ $ARG_PASS -eq 1 ]]; then
  pass "stub argv includes --print-logs, --log-level, DEBUG"
else
  fail "stub argv missing debug flags: $ARGS_LIVE"
fi

# Task 2 E2E: debug log exists and holds only the stderr marker; soldier log holds only stdout
DEBUG_LOG_LIVE="$(ls "$FIX_LIVE"/.planning/soldier-logs/phase-8-*-debug.log 2>/dev/null | head -1)"
SOLDIER_LOG_LIVE="$(ls "$FIX_LIVE"/.planning/soldier-logs/phase-8-*.log 2>/dev/null | grep -v -- '-debug.log' | head -1)"
DB_PASS=1
if [[ -z "$DEBUG_LOG_LIVE" ]] || [[ ! -s "$DEBUG_LOG_LIVE" ]]; then DB_PASS=0; fi
if [[ -n "$DEBUG_LOG_LIVE" ]] && ! grep -q 'STUB_STDERR_MARKER' "$DEBUG_LOG_LIVE"; then DB_PASS=0; fi
if [[ -z "$SOLDIER_LOG_LIVE" ]]; then DB_PASS=0; fi
if [[ -n "$SOLDIER_LOG_LIVE" ]] && grep -q 'STUB_STDERR_MARKER' "$SOLDIER_LOG_LIVE"; then DB_PASS=0; fi
if [[ -n "$SOLDIER_LOG_LIVE" ]] && ! grep -q 'STUB_STDOUT_MARKER' "$SOLDIER_LOG_LIVE"; then DB_PASS=0; fi
if [[ $DB_PASS -eq 1 ]]; then
  pass "debug/soldier logs split: debug has stderr marker, soldier has only stdout marker"
else
  fail "log split: debug=$DEBUG_LOG_LIVE soldier=$SOLDIER_LOG_LIVE"
fi

# stray-check regex still excludes the log directory (OPENCODE_SELF)
if grep -v '^[[:space:]]*#' "$_IMPL_SCRIPT" | grep -q "soldier-logs"; then
  pass "OPENCODE_SELF regex still covers soldier-logs dir"
else
  fail "OPENCODE_SELF regex missing soldier-logs"
fi

# --- (5b) Phase 9: manifest lifecycle + finalize chain (plan 09-01 Task 4) ---
# fixture with an initial commit so git_before/after resolve to real SHAs
FIX_MAN="$TMPDIR_FIXTURES/fix-man"
mkdir -p "$FIX_MAN/.planning/phases/09-fixture"
git init -q "$FIX_MAN"
cat > "$FIX_MAN/.planning/ROADMAP.md" <<'EOF'
# Fixture Manifest Roadmap

### Phase 9: Fixture Manifest Phase
Analyze the existing codebase.
EOF
(
  cd "$FIX_MAN"
  git add .planning/ROADMAP.md
  git -c user.email=t@t -c user.name=t commit -qm init
)

# 1. DRY_RUN LOG_TS assertion: matches YYYYMMDD-HHMMSS-PID
OUT_MAN_DRY="$(run_dry "$FIX_MAN" 9)"
if printf '%s\n' "$OUT_MAN_DRY" | grep -qE '^DRY_RUN: LOG_TS=[0-9]{8}-[0-9]{6}-[0-9]+$'; then
  pass "LOG_TS dry-run: matches YYYYMMDD-HHMMSS-PID"
else
  fail "LOG_TS dry-run: $OUT_MAN_DRY"
fi

# 2. stub-opencode phase-9 dispatch → manifest created with start+end fields
OUT_MAN_LIVE="$(cd "$FIX_MAN" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute bash "$SCRIPT" 9 2>&1)"
RC_MAN_LIVE=$?
MANIFEST_MAN="$(ls "$FIX_MAN"/.planning/soldier-logs/phase-9-*-manifest.json 2>/dev/null | head -1)"
MAN_PASS=1
if [[ $RC_MAN_LIVE -ne 0 ]]; then MAN_PASS=0; fi
if [[ -z "$MANIFEST_MAN" ]] || [[ ! -f "$MANIFEST_MAN" ]]; then MAN_PASS=0; fi
if [[ -n "$MANIFEST_MAN" ]]; then
  if ! grep -q '"dispatch_id": "9-' "$MANIFEST_MAN"; then MAN_PASS=0; fi
  if grep -q '"finalized": true' "$MANIFEST_MAN"; then MAN_PASS=0; fi
  if ! grep -q '"timestamp_start"' "$MANIFEST_MAN"; then MAN_PASS=0; fi
  if ! grep -q '"timestamp_end"' "$MANIFEST_MAN"; then MAN_PASS=0; fi
  if ! grep -q '"exit_code": 0' "$MANIFEST_MAN"; then MAN_PASS=0; fi
fi
if [[ $MAN_PASS -eq 1 ]]; then
  pass "phase-9 stub dispatch: manifest with dispatch_id 9-..., start+end, exit 0, unfinalized"
else
  fail "manifest creation: rc=$RC_MAN_LIVE manifest=$MANIFEST_MAN"
fi

# 3. same-second uniqueness: second dispatch yields a distinct manifest (PID suffix)
( cd "$FIX_MAN" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute bash "$SCRIPT" 9 >/dev/null 2>&1 )
MAN_COUNT="$(ls "$FIX_MAN"/.planning/soldier-logs/phase-9-*-manifest.json 2>/dev/null | wc -l | tr -d ' ')"
if [[ "$MAN_COUNT" -ge 2 ]]; then
  pass "same-second uniqueness: $MAN_COUNT distinct phase-9 manifests (PID suffix)"
else
  fail "same-second uniqueness: only $MAN_COUNT manifest"
fi

# 4. chained dispatch→finalize: emitted YAML dispatch.id == manifest dispatch_id
MANIFEST_LATEST="$(ls "$FIX_MAN"/.planning/soldier-logs/phase-9-*-manifest.json 2>/dev/null | sort | tail -1)"
MAN_ID="$(python3 -c "import json,sys; print(json.load(open('$MANIFEST_LATEST'))['dispatch_id'])")"
OUT_FIN="$(bash "$REPO_ROOT/scripts/gsd-dispatch-finalize.sh" --project "$FIX_MAN" --dry-run 2>&1)"
RC_FIN=$?
if [[ $RC_FIN -eq 0 ]] && printf '%s\n' "$OUT_FIN" | grep -q "id: $MAN_ID"; then
  pass "chained dispatch→finalize: YAML dispatch.id == manifest dispatch_id ($MAN_ID)"
else
  fail "chained finalize: rc=$RC_FIN out=$OUT_FIN"
fi

# --- (5d) Phase 10 Task 2: session id extraction fallback (log primary > session.id > env) ---
# Case 1 (Normal): STUB_SESSION_LINE=message=created id=ses_normal → primary regex wins
( cd "$FIX_MAN" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute STUB_SESSION_LINE="message=created id=ses_normal" bash "$SCRIPT" 9 >/dev/null 2>&1 )
MANIFEST_C1="$(ls "$FIX_MAN"/.planning/soldier-logs/phase-9-*-manifest.json 2>/dev/null | sort | tail -1)"
SID_C1="$(python3 -c "import json; print(json.load(open('$MANIFEST_C1')).get('opencode_session_id',''))" 2>/dev/null)"
if [[ "$SID_C1" == "ses_normal" ]]; then
  pass "Session ID extraction verified (Case 1: log primary message=created regex)"
else
  fail "Session ID Case 1: got '$SID_C1', expected ses_normal"
fi

# Case 2 (Fallback): STUB_SESSION_LINE=session.id=ses_fallback → session.id regex wins
( cd "$FIX_MAN" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute STUB_SESSION_LINE="session.id=ses_fallback" bash "$SCRIPT" 9 >/dev/null 2>&1 )
MANIFEST_C2="$(ls "$FIX_MAN"/.planning/soldier-logs/phase-9-*-manifest.json 2>/dev/null | sort | tail -1)"
SID_C2="$(python3 -c "import json; print(json.load(open('$MANIFEST_C2')).get('opencode_session_id',''))" 2>/dev/null)"
if [[ "$SID_C2" == "ses_fallback" ]]; then
  pass "Session ID extraction verified (Case 2: log session.id regex)"
else
  fail "Session ID Case 2: got '$SID_C2', expected ses_fallback"
fi

# Case 3 (Env): STUB_NO_SESSION=1 + OPENCODE_SESSION_ID=ses_env → env fallback wins
# (debug log has no session line at all, so extract_session_id falls to the env)
( cd "$FIX_MAN" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute STUB_NO_SESSION=1 OPENCODE_SESSION_ID=ses_env bash "$SCRIPT" 9 >/dev/null 2>&1 )
MANIFEST_C3="$(ls "$FIX_MAN"/.planning/soldier-logs/phase-9-*-manifest.json 2>/dev/null | sort | tail -1)"
SID_C3="$(python3 -c "import json; print(json.load(open('$MANIFEST_C3')).get('opencode_session_id',''))" 2>/dev/null)"
if [[ "$SID_C3" == "ses_env" ]]; then
  pass "Session ID extraction verified (Case 3: env fallback OPENCODE_SESSION_ID)"
else
  fail "Session ID Case 3: got '$SID_C3', expected ses_env"
fi

# --- (5e) Phase 10 Task 4: git before/after edge cases (unborn-branch fix) ---
# git_before must be an exact SHA or 'no-git' — never the "HEAD\nno-git" garbage
git_before_of() {
  local dir="$1"
  local manifest
  manifest="$(ls "$dir"/.planning/soldier-logs/phase-10-*-manifest.json 2>/dev/null | sort | tail -1)"
  python3 -c "import json; print(json.load(open('$manifest')).get('git_before',''))" 2>/dev/null
}

# Case 1 (Normal): committed repo → real 40-char SHA, no newline garbage
FIX_GIT1="$TMPDIR_FIXTURES/fix-git1"
mkdir -p "$FIX_GIT1/.planning/phases/10-fixture"
git init -q "$FIX_GIT1"
cat > "$FIX_GIT1/.planning/ROADMAP.md" <<'EOF'
# Git Edge Roadmap 1

### Phase 10: Git Edge Phase 1
Text.
EOF
(
  cd "$FIX_GIT1"
  git add .planning/ROADMAP.md
  git -c user.email=t@t -c user.name=t commit -qm init
)
( cd "$FIX_GIT1" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute bash "$SCRIPT" 10 >/dev/null 2>&1 )
GB1="$(git_before_of "$FIX_GIT1")"
if echo "$GB1" | grep -qE '^[0-9a-f]{40}$'; then
  pass "Git unborn branch fix verified (case 1: committed repo → clean 40-char SHA)"
else
  fail "Git case 1: got '$GB1', expected 40-char SHA"
fi

# Case 2 (Unborn branch): HEAD doesn't exist yet → exact no-git
FIX_GIT2="$TMPDIR_FIXTURES/fix-git2"
mkdir -p "$FIX_GIT2/.planning/phases/10-fixture"
git init -q "$FIX_GIT2"
cat > "$FIX_GIT2/.planning/ROADMAP.md" <<'EOF'
# Git Edge Roadmap 2

### Phase 10: Git Edge Phase 2
Text.
EOF
( cd "$FIX_GIT2" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute bash "$SCRIPT" 10 >/dev/null 2>&1 )
GB2="$(git_before_of "$FIX_GIT2")"
if [[ "$GB2" == "no-git" ]]; then
  pass "Git unborn branch fix verified (case 2: unborn branch → exact no-git, no HEAD garbage)"
else
  fail "Git case 2: got '$GB2', expected exactly no-git"
fi

# Case 3 (Detached HEAD): direct SHA
FIX_GIT3="$TMPDIR_FIXTURES/fix-git3"
mkdir -p "$FIX_GIT3/.planning/phases/10-fixture"
git init -q "$FIX_GIT3"
cat > "$FIX_GIT3/.planning/ROADMAP.md" <<'EOF'
# Git Edge Roadmap 3

### Phase 10: Git Edge Phase 3
Text.
EOF
(
  cd "$FIX_GIT3"
  git add .planning/ROADMAP.md
  git -c user.email=t@t -c user.name=t commit -qm init
  git checkout -q --detach HEAD
)
( cd "$FIX_GIT3" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute bash "$SCRIPT" 10 >/dev/null 2>&1 )
GB3="$(git_before_of "$FIX_GIT3")"
if echo "$GB3" | grep -qE '^[0-9a-f]{40}$'; then
  pass "Git unborn branch fix verified (case 3: detached HEAD → direct SHA)"
else
  fail "Git case 3: got '$GB3', expected detached HEAD SHA"
fi

# Case 4 (No git repo): → exact no-git
FIX_GIT4="$TMPDIR_FIXTURES/fix-git4"
mkdir -p "$FIX_GIT4/.planning/phases/10-fixture"
cat > "$FIX_GIT4/.planning/ROADMAP.md" <<'EOF'
# Git Edge Roadmap 4

### Phase 10: Git Edge Phase 4
Text.
EOF
( cd "$FIX_GIT4" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN:$PATH" MODE=execute bash "$SCRIPT" 10 >/dev/null 2>&1 )
GB4="$(git_before_of "$FIX_GIT4")"
if [[ "$GB4" == "no-git" ]]; then
  pass "Git unborn branch fix verified (case 4: no git repo → exact no-git)"
else
  fail "Git case 4: got '$GB4', expected exactly no-git"
fi

# --- (5f) Phase 10 Task 5: gsd-dispatch-finalize global wrapper (install integration) ---
# isolated BIN_DIR + GSD_ADDON_HOME so the install never touches the real PATH
INSTALL_PREFIX="$TMPDIR_FIXTURES/install-prefix"
INSTALL_BIN="$INSTALL_PREFIX/bin"
mkdir -p "$INSTALL_PREFIX"
BIN_DIR="$INSTALL_BIN" GSD_ADDON_HOME="$INSTALL_PREFIX/addon" bash "$REPO_ROOT/install.sh" >/dev/null 2>&1
WRAP_PASS=1
if [[ ! -x "$INSTALL_BIN/gsd-dispatch-finalize" ]]; then WRAP_PASS=0; fi
if ! grep -q 'gsd-dispatch-finalize.sh' "$INSTALL_BIN/gsd-dispatch-finalize" 2>/dev/null; then WRAP_PASS=0; fi
if [[ $WRAP_PASS -eq 1 ]]; then
  pass "Wrapper install verified (gsd-dispatch-finalize installed and points at script)"
else
  fail "Wrapper install: $INSTALL_BIN/gsd-dispatch-finalize"
fi

# cross-project invocation from an unrelated cwd (/tmp) works via PATH
OUT_WRAP="$(cd /tmp && PATH="$INSTALL_BIN:$PATH" gsd-dispatch-finalize --help 2>&1)"
if [[ $? -eq 0 ]] && printf '%s\n' "$OUT_WRAP" | grep -q 'gsd-dispatch-finalize'; then
  pass "Wrapper install verified (cross-project call from /tmp works)"
else
  fail "Wrapper cross-project call: $OUT_WRAP"
fi

# the isolated BIN_DIR also satisfies the debug tool's check-env command list
OUT_CHKENV="$(PATH="$INSTALL_BIN:$PATH" BIN_DIR="$INSTALL_BIN" GSD_ADDON_HOME="$INSTALL_PREFIX/addon" bash "$REPO_ROOT/scripts/gsd-dispatch-debug.sh" check-env 2>&1)"
if printf '%s\n' "$OUT_CHKENV" | grep -q 'gsd-dispatch-finalize 可執行'; then
  pass "Wrapper install verified (check-env reports gsd-dispatch-finalize executable)"
else
  fail "Wrapper check-env: $OUT_CHKENV"
fi

# --- (6) soft idle timeout (plan 08-02 Task 2) ---
# config validation: DISPATCH_IDLE_TIMEOUT non-integer / negative rejected with HINT
OUT_IDLE_BAD="$(env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_IDLE_TIMEOUT=abc bash "$SCRIPT" 1 2>&1 || true)"
if printf '%s\n' "$OUT_IDLE_BAD" | grep -q '^HINT:'; then
  pass "DISPATCH_IDLE_TIMEOUT=abc rejected with HINT: line"
else
  fail "DISPATCH_IDLE_TIMEOUT=abc: $OUT_IDLE_BAD"
fi
OUT_IDLE_NEG="$(env -u RUNTIME_DIR -u TARGET_DIR DISPATCH_IDLE_TIMEOUT=-5 bash "$SCRIPT" 1 2>&1 || true)"
if printf '%s\n' "$OUT_IDLE_NEG" | grep -q '^HINT:'; then
  pass "DISPATCH_IDLE_TIMEOUT=-5 rejected with HINT: line"
else
  fail "DISPATCH_IDLE_TIMEOUT=-5: $OUT_IDLE_NEG"
fi

# default surfacing: DRY_RUN: IDLE_TIMEOUT=600
OUT_IDLE_DEF="$(run_dry "$FIX_H3" 1)"
if printf '%s\n' "$OUT_IDLE_DEF" | grep -q '^DRY_RUN: IDLE_TIMEOUT=600'; then
  pass "dry-run prints DRY_RUN: IDLE_TIMEOUT=600 by default"
else
  fail "default IDLE_TIMEOUT missing in dry-run: $OUT_IDLE_DEF"
fi

# DISPATCH_IDLE_TIMEOUT=0 disables the idle watcher
OUT_IDLE_ZERO="$(run_dry "$FIX_H3" 1 DISPATCH_IDLE_TIMEOUT=0)"
if printf '%s\n' "$OUT_IDLE_ZERO" | grep -q '^DRY_RUN: IDLE_TIMEOUT=0'; then
  pass "DISPATCH_IDLE_TIMEOUT=0 yields DRY_RUN: IDLE_TIMEOUT=0 (disabled)"
else
  fail "DISPATCH_IDLE_TIMEOUT=0: $OUT_IDLE_ZERO"
fi

# idle-kill E2E: log stops growing past threshold → exit 125 + banner, well before 3600s
FIX_IDLE="$TMPDIR_FIXTURES/fix-idle"
mkdir -p "$FIX_IDLE/.planning/phases/08-fixture"
git init -q "$FIX_IDLE"
cat > "$FIX_IDLE/.planning/ROADMAP.md" <<'EOF'
# Fixture Idle Roadmap

### Phase 8: Idle Fixture Phase
Research the codebase.
EOF
printf '# Phase 8 Pattern Map\n' > "$FIX_IDLE/.planning/phases/08-fixture/08-PATTERNS.md"

STUB_IDLE="$TMPDIR_FIXTURES/stub-idle-bin"
mkdir -p "$STUB_IDLE"
cat > "$STUB_IDLE/opencode" <<'EOF'
#!/bin/bash
echo "IDLE_STUB_MARKER start"
echo "IDLE_STUB_ERR began" >&2
# trap TERM to reap our own sleep so no stray child outlives the watcher's kill
trap 'kill "$!" 2>/dev/null; exit 143' TERM
sleep 60 & wait "$!"
exit 0
EOF
chmod +x "$STUB_IDLE/opencode"

T0_IDLE="$(date +%s)"
OUT_IDLE_LIVE="$(cd "$FIX_IDLE" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_IDLE:$PATH" MODE=research DISPATCH_IDLE_TIMEOUT=5 IDLE_POLL=1 bash "$SCRIPT" 8 2>&1)"
RC_IDLE_LIVE=$?
T1_IDLE="$(date +%s)"
ELAPSED_IDLE=$((T1_IDLE - T0_IDLE))
DEBUG_IDLE="$(ls "$FIX_IDLE"/.planning/soldier-logs/phase-8-*-debug.log 2>/dev/null | head -1)"
IDLE_PASS=1
if [[ $RC_IDLE_LIVE -ne 125 ]]; then IDLE_PASS=0; fi
if ! printf '%s\n' "$OUT_IDLE_LIVE" | grep -q 'IDLE TIMEOUT'; then IDLE_PASS=0; fi
if [[ -z "$DEBUG_IDLE" ]] || [[ ! -s "$DEBUG_IDLE" ]]; then IDLE_PASS=0; fi
if [[ "$ELAPSED_IDLE" -ge 60 ]]; then IDLE_PASS=0; fi
if [[ $IDLE_PASS -eq 1 ]]; then
  pass "idle-kill E2E: exit 125 + IDLE TIMEOUT banner + debug.log exists in ${ELAPSED_IDLE}s"
else
  fail "idle-kill E2E: rc=$RC_IDLE_LIVE elapsed=${ELAPSED_IDLE}s out=$(printf '%s' "$OUT_IDLE_LIVE" | head -3 | tr '\n' '|')"
fi
# belt-and-suspenders: reap any stray stub child scoped to the fixture
pkill -P "$RC_IDLE_LIVE" 2>/dev/null || true

# no-false-kill E2E: log keeps growing → exit 0, no idle banner, >= 5 markers, roughly activity window
FIX_GROW="$TMPDIR_FIXTURES/fix-grow"
mkdir -p "$FIX_GROW/.planning/phases/08-fixture"
git init -q "$FIX_GROW"
cat > "$FIX_GROW/.planning/ROADMAP.md" <<'EOF'
# Fixture Grow Roadmap

### Phase 8: Grow Fixture Phase
Research the codebase.
EOF
printf '# Phase 8 Pattern Map\n' > "$FIX_GROW/.planning/phases/08-fixture/08-PATTERNS.md"

STUB_GROW="$TMPDIR_FIXTURES/stub-grow-bin"
mkdir -p "$STUB_GROW"
cat > "$STUB_GROW/opencode" <<'EOF'
#!/bin/bash
for i in 1 2 3 4 5 6; do
  echo "NO_KILL_MARKER $i"
  sleep 2
done
exit 0
EOF
chmod +x "$STUB_GROW/opencode"

T0_GROW="$(date +%s)"
OUT_GROW_LIVE="$(cd "$FIX_GROW" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_GROW:$PATH" MODE=research DISPATCH_IDLE_TIMEOUT=5 IDLE_POLL=1 bash "$SCRIPT" 8 2>&1)"
RC_GROW_LIVE=$?
T1_GROW="$(date +%s)"
ELAPSED_GROW=$((T1_GROW - T0_GROW))
SOLDIER_GROW="$(ls "$FIX_GROW"/.planning/soldier-logs/phase-8-*.log 2>/dev/null | grep -v -- '-debug.log' | head -1)"
MKCOUNT=0
if [[ -n "$SOLDIER_GROW" ]]; then
  MKCOUNT="$(grep -c 'NO_KILL_MARKER' "$SOLDIER_GROW" 2>/dev/null || echo 0)"
fi
GROW_PASS=1
if [[ $RC_GROW_LIVE -ne 0 ]]; then GROW_PASS=0; fi
if printf '%s\n' "$OUT_GROW_LIVE" | grep -q 'IDLE TIMEOUT'; then GROW_PASS=0; fi
if [[ "$MKCOUNT" -lt 5 ]]; then GROW_PASS=0; fi
if [[ "$ELAPSED_GROW" -lt 10 ]]; then GROW_PASS=0; fi
if [[ $GROW_PASS -eq 1 ]]; then
  pass "no-false-kill E2E: exit 0, no idle banner, soldier log has $MKCOUNT markers in ${ELAPSED_GROW}s"
else
  fail "no-false-kill E2E: rc=$RC_GROW_LIVE elapsed=${ELAPSED_GROW}s markers=$MKCOUNT out=$(printf '%s' "$OUT_GROW_LIVE" | head -3 | tr '\n' '|')"
fi

# isolated run_with_timeout + _idle_watch unit seam (pipe-hold + 125-timing guard)
# Functions live in gsd-dispatch-opencode.sh; fall back to $SCRIPT if not split yet
_IMPL_SCRIPT="${SCRIPT%gsd-dispatch.sh}gsd-dispatch-opencode.sh"
[[ -f "$_IMPL_SCRIPT" ]] || _IMPL_SCRIPT="$SCRIPT"
eval "$(sed -n '/^run_with_timeout()/,/^}/p' "$_IMPL_SCRIPT")"
eval "$(sed -n '/^_idle_watch()/,/^}/p' "$_IMPL_SCRIPT")"
SEAM_INERT="$TMPDIR_FIXTURES/seam-inert.log"
: > "$SEAM_INERT"
T0_SEAM="$(date +%s)"
IDLE_POLL=1 IDLE_SECS=1 IDLE_LOG_FILES="$SEAM_INERT" IDLE_MARKER="$TMPDIR_FIXTURES/.seam-idle-fired" run_with_timeout 5 sleep 30
RC_SEAM_IDLE=$?
T1_SEAM="$(date +%s)"
SEAM_ELAPSED=$((T1_SEAM - T0_SEAM))
# Inert log + idle 1s → the watcher writes the marker and maps the kill to 125 well
# before the 5s hard timeout. The marker itself is consumed (rm'd) inside
# run_with_timeout's exit mapping, so we assert the 125 contract (which only
# happens when a marker was present) plus the fast elapsed time instead.
if [[ $RC_SEAM_IDLE -eq 125 ]] && [[ "$SEAM_ELAPSED" -lt 30 ]]; then
  pass "run_with_timeout seam: inert log + idle 1s → 125 in ${SEAM_ELAPSED}s (≪ 30s)"
else
  fail "run_with_timeout seam idle: rc=$RC_SEAM_IDLE elapsed=${SEAM_ELAPSED}s"
fi

T0_SEAM2="$(date +%s)"
IDLE_POLL=1 IDLE_SECS=1 IDLE_LOG_FILES="$SEAM_INERT" IDLE_MARKER="$TMPDIR_FIXTURES/.seam-idle-fired2" run_with_timeout 5 true
RC_SEAM_NAT=$?
T1_SEAM2="$(date +%s)"
SEAM_NAT_ELAPSED=$((T1_SEAM2 - T0_SEAM2))
if [[ $RC_SEAM_NAT -eq 0 ]] && [[ "$SEAM_NAT_ELAPSED" -lt 5 ]]; then
  pass "run_with_timeout seam: natural 'true' → 0 in ${SEAM_NAT_ELAPSED}s (watchers reaped)"
else
  fail "run_with_timeout seam natural: rc=$RC_SEAM_NAT elapsed=${SEAM_NAT_ELAPSED}s"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0