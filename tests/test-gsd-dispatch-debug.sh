#!/usr/bin/env bash
# test-gsd-dispatch-debug.sh — gsd-dispatch-debug.sh cross-project + TARGET_DIR-aware logs
#
# Standalone bash test suite (bats not installed).
# Covers (plan 07-03):
#   - cross-project runs as a routed mode (not the usage fallback)
#   - TARGET_DIR=<fixture> ... cross-project mentions the fixture path + ROADMAP presence
#   - TARGET_DIR=<fixture> ... logs surfaces the fixture's log file (D-04 reconciliation)
#   - cross-project is listed in the help/usage output
# No opencode process is spawned (all modes tested are read-only/fast).
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-debug.sh"
PASS_COUNT=0
FAIL_COUNT=0

pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPDIR_FIXTURES="$(mktemp -d /tmp/gsd-dispatch-debug-test.XXXXXX)"
trap 'rm -rf "$TMPDIR_FIXTURES"' EXIT

FIX="$TMPDIR_FIXTURES/fix"
mkdir -p "$FIX/.planning/soldier-logs"
git init -q "$FIX"
cat > "$FIX/.planning/ROADMAP.md" <<'EOF'
# Fixture Roadmap

### Phase 1: Fixture Phase
Fixture text.
EOF
printf 'test log content\nsecond line\n' > "$FIX/.planning/soldier-logs/phase-1-test.log"

# --- (1) cross-project runs as a routed mode (from inside fixture, no TARGET_DIR) ---
OUT_1="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" cross-project 2>&1)"
RC_1=$?
if [[ "$RC_1" -eq 0 || "$RC_1" -eq 1 ]] \
   && printf '%s\n' "$OUT_1" | grep -q '跨專案派工診斷' \
   && ! printf '%s\n' "$OUT_1" | grep -q 'GSD Dispatch Debug Tool'; then
  pass "cross-project routed as a mode (rc=$RC_1, header shown)"
else
  fail "cross-project: rc=$RC_1 output=$OUT_1"
fi

# --- (2) TARGET_DIR=<fixture> cross-project mentions fixture path + ROADMAP presence ---
OUT_2="$(cd "$FIX" && env -u RUNTIME_DIR TARGET_DIR="$FIX" bash "$SCRIPT" cross-project 2>&1)"
RC_2=$?
if [[ "$RC_2" -eq 0 || "$RC_2" -eq 1 ]] \
   && printf '%s\n' "$OUT_2" | grep -q "$FIX" \
   && printf '%s\n' "$OUT_2" | grep -q 'ROADMAP.md'; then
  pass "cross-project with TARGET_DIR surfaces fixture path + ROADMAP presence"
else
  fail "cross-project with TARGET_DIR: rc=$RC_2 output=$OUT_2"
fi

# --- (3) TARGET_DIR=<fixture> logs surfaces the fixture's log file (D-04 reconciliation) ---
OUT_3="$(cd "$FIX" && env -u RUNTIME_DIR TARGET_DIR="$FIX" bash "$SCRIPT" logs 2>&1)"
RC_3=$?
if printf '%s\n' "$OUT_3" | grep -q 'phase-1-test.log'; then
  pass "logs honors TARGET_DIR and surfaces fixture log (rc=$RC_3)"
else
  fail "logs with TARGET_DIR: rc=$RC_3 output=$OUT_3"
fi

# --- (4) cross-project is discoverable in help/usage output ---
OUT_4="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" bogus-mode 2>&1)"
if printf '%s\n' "$OUT_4" | grep -q 'cross-project'; then
  pass "help/usage lists cross-project mode"
else
  fail "help/usage missing cross-project: $OUT_4"
fi

# default diagnose output also mentions cross-project
OUT_5="$(cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR bash "$SCRIPT" 2>&1)"
if printf '%s\n' "$OUT_5" | grep -q 'cross-project'; then
  pass "default diagnose suggests cross-project mode"
else
  fail "default diagnose missing cross-project: $OUT_5"
fi

# --- (5) by-name prompt verification (plan 08-01 Task 3) ---
# complete install: run the repo installer into a throwaway prefix, discard output
GSD_ADDON_HOME="$TMPDIR_FIXTURES/addon" BIN_DIR="$TMPDIR_FIXTURES/bin" bash "$REPO_ROOT/install.sh" >/dev/null 2>&1 || true
OUT_INSTALL="$(GSD_ADDON_HOME="$TMPDIR_FIXTURES/addon" bash "$SCRIPT" install || true)"
if printf '%s\n' "$OUT_INSTALL" | grep -q '必要 8 個全部齊全'; then
  pass "install reports all 8 required prompt templates present"
else
  fail "install prompt-completeness: $OUT_INSTALL"
fi

# after deleting pattern-map.md, the same check names it as missing
rm -f "$TMPDIR_FIXTURES/addon/prompts/pattern-map.md"
OUT_MISSING_PM="$(GSD_ADDON_HOME="$TMPDIR_FIXTURES/addon" bash "$SCRIPT" install || true)"
if printf '%s\n' "$OUT_MISSING_PM" | grep -q 'pattern-map.md'; then
  pass "install names pattern-map.md as missing after deletion"
else
  fail "install missing-template detection: $OUT_MISSING_PM"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0