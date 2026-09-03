#!/usr/bin/env bash
# DEPRECATED: Phase 18 — Replaced by test-gsd-dispatch-hermes.sh
# This test is no longer used. Hermes dispatch tests now in test-gsd-dispatch-hermes.sh
# (RUNTIME=invalid rejection retired: shim opencode|* fallback accepts any non-hermes value;
#  opencode manifest intentionally omits runtime field since gsd-dispatch-opencode.sh is opencode-only)
# test-hermes-dispatch.sh — RUNTIME=hermes dispatch path tests (Phase 17)
#
# Standalone bash suite (no bats), sibling of test-gsd-dispatch.sh.
# Covers (17-02 Task 2.5):
#   1. RUNTIME=hermes branch writes manifest runtime=hermes + real runtime_session_id
#   2. RUNTIME=invalid is rejected (exit != 0)
#   3. opencode default branch unchanged (opencode_session_id captured)
#
# Stub hermes + opencode binaries on PATH (mirrors test-gsd-dispatch.sh:358+ stub
# convention). All dispatches run against a TMPDIR fixture (not the live repo) so
# the audit trail is never polluted (PLAN-CHECK W3).
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch.sh"
PASS_COUNT=0
FAIL_COUNT=0
pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPD="$(mktemp -d /tmp/gsd-hermes-test.XXXXXX)"
trap 'rm -rf "$TMPD"' EXIT

# stub binaries
STUB_BIN="$TMPD/stub-bin"
mkdir -p "$STUB_BIN"
cat > "$STUB_BIN/hermes" <<'EOF'
#!/bin/bash
case "$*" in
  *"chat"*)
    echo "session_id: 20260903_stub_$$"
    echo "PONG"
    exit 0
    ;;
  *"send"*)
    echo "STUB_SEND ok"
    exit 0
    ;;
  *)
    echo "Unknown hermes command: $*" >&2
    exit 1
    ;;
esac
EOF
chmod +x "$STUB_BIN/hermes"

cat > "$STUB_BIN/opencode" <<'EOF'
#!/bin/bash
echo "STUB_STDOUT_MARKER opencode-stub"
echo "message=created id=ses_opencode_stub_$$" >&2
exit 0
EOF
chmod +x "$STUB_BIN/opencode"

export PATH="$STUB_BIN:$PATH"

# fixture(mirror test-gsd-dispatch.sh:362-374 convention — ROADMAP.md is REQUIRED
# by the pre-flight gate at gsd-dispatch.sh:586, PLAN-CHECK W2 fix)
FIX="$TMPD/fixture"
mkdir -p "$FIX/.planning/phases/17-fixture"
git init -q "$FIX"
cat > "$FIX/.planning/ROADMAP.md" <<'EOF'
# Fixture Roadmap

### Phase 17: Fixture
Fixture phase for RUNTIME=hermes dispatch tests.
EOF

run_dispatch() {  # runtime=$1
  local runtime="$1"
  ( cd "$FIX" && env -u RUNTIME_DIR RUNTIME="$runtime" MODE=execute TARGET_DIR="$FIX" \
    DISPATCH_IDLE_TIMEOUT=0 bash "$SCRIPT" 17 >/dev/null 2>&1 )
}

latest_manifest() {
  ls -t "$FIX"/.planning/soldier-logs/phase-17-*-manifest.json 2>/dev/null | head -1
}

# test 1: RUNTIME=hermes → manifest has runtime=hermes + real runtime_session_id (not ses_unknown)
run_dispatch hermes
HERMES_MANIFEST="$(latest_manifest)"
T1_PASS=1
if [[ -z "$HERMES_MANIFEST" ]]; then
  T1_PASS=0
else
  grep -q '"runtime": "hermes"' "$HERMES_MANIFEST" || T1_PASS=0
  grep -q '"runtime_session_id": "20260903_stub_' "$HERMES_MANIFEST" || T1_PASS=0
  if grep -q '"runtime_session_id": "ses_unknown' "$HERMES_MANIFEST"; then T1_PASS=0; fi
fi
if [[ $T1_PASS -eq 1 ]]; then
  pass "RUNTIME=hermes: manifest writes runtime=hermes + real runtime_session_id (not ses_unknown)"
else
  fail "hermes manifest fields: manifest=$HERMES_MANIFEST"
fi

# test 2: RUNTIME=invalid rejected(只檢查 exit code,不依賴訊息內容 — W2 fix)
RUNTIME=invalid "$SCRIPT" 17 >/dev/null 2>&1
if [[ $? -ne 0 ]]; then
  pass "RUNTIME=invalid rejected (exit != 0)"
else
  fail "RUNTIME=invalid was NOT rejected"
fi

# test 3: opencode default branch unchanged — via fixture isolation (W3 fix)
run_dispatch opencode
OPENCODE_MANIFEST="$(latest_manifest)"
T3_PASS=1
if [[ -z "$OPENCODE_MANIFEST" ]]; then
  T3_PASS=0
else
  grep -q '"opencode_session_id": "ses_opencode_stub_' "$OPENCODE_MANIFEST" || T3_PASS=0
  grep -q '"runtime": "opencode"' "$OPENCODE_MANIFEST" || T3_PASS=0
fi
if [[ $T3_PASS -eq 1 ]]; then
  pass "opencode default: opencode_session_id captured + runtime=opencode (fixture isolated)"
else
  fail "opencode default: manifest=$OPENCODE_MANIFEST"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0