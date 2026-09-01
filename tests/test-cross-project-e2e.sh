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

# --- (3) Phase 10 Task 6 (10-02): concurrent dispatch + sequential finalize E2E ---
# 7a: 3 parallel stub dispatches (same second) → 3 distinct manifests (PID suffix),
#     then sequential finalize → 3 correct YAMLs
STUB_BIN7="$TMPDIR_FIXTURES/stub-bin7"
mkdir -p "$STUB_BIN7"
cat > "$STUB_BIN7/opencode" <<'EOF'
#!/bin/bash
echo "STUB7_STDOUT_MARKER dispatch-complete"
echo "STUB7_STDERR debug-stream" >&2
exit 0
EOF
chmod +x "$STUB_BIN7/opencode"

FIX_CONC="$TMPDIR_FIXTURES/fix-conc"
mkdir -p "$FIX_CONC/.planning/phases/10-fixture"
git init -q "$FIX_CONC"
cat > "$FIX_CONC/.planning/ROADMAP.md" <<'EOF'
# Concurrent Roadmap

### Phase 10: Concurrent Phase
Text.
EOF
(
  cd "$FIX_CONC"
  git add .planning/ROADMAP.md
  git -c user.email=t@t -c user.name=t commit -qm init
)

PIDS=()
for i in 1 2 3; do
  ( cd "$FIX_CONC" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN7:$PATH" MODE=execute bash "$SCRIPT" 10 >/dev/null 2>&1 ) &
  PIDS+=($!)
done
for p in "${PIDS[@]}"; do wait "$p"; done

CONC_MANIFESTS="$(ls "$FIX_CONC"/.planning/soldier-logs/phase-10-*-manifest.json 2>/dev/null | wc -l | tr -d ' ')"
CONC_UNIQ="$(ls "$FIX_CONC"/.planning/soldier-logs/phase-10-*-manifest.json 2>/dev/null | xargs -n1 basename | sort -u | wc -l | tr -d ' ')"
A7_PASS=1
if [[ "$CONC_MANIFESTS" -lt 3 ]]; then A7_PASS=0; fi
if [[ "$CONC_UNIQ" -lt 3 ]]; then A7_PASS=0; fi
for m in "$FIX_CONC"/.planning/soldier-logs/phase-10-*-manifest.json; do
  bash "$REPO_ROOT/scripts/gsd-dispatch-finalize.sh" --project "$FIX_CONC" >/dev/null 2>&1 || { A7_PASS=0; break; }
done
CONC_YAML="$(ls "$FIX_CONC"/.planning/dispatch-logs/phase-10-*.yaml 2>/dev/null | wc -l | tr -d ' ')"
if [[ "$CONC_YAML" -lt 3 ]]; then A7_PASS=0; fi
if [[ $A7_PASS -eq 1 ]]; then
  pass "concurrent-7a-gsd-addon ($CONC_MANIFESTS distinct manifests → $CONC_YAML YAMLs)"
else
  fail "concurrent-7a: manifests=$CONC_MANIFESTS uniq=$CONC_UNIQ yaml=$CONC_YAML"
fi

# 7b: second-project tolerance via fixture → 2 concurrent dispatches, finalize both,
#     delete manifests → finalize returns friendly error with the Task 1 Tip
FIX_SECOND="$TMPDIR_FIXTURES/fix-second"
mkdir -p "$FIX_SECOND/.planning/phases/10-fixture"
git init -q "$FIX_SECOND"
cat > "$FIX_SECOND/.planning/ROADMAP.md" <<'EOF'
# Second Project Roadmap

### Phase 10: Second Project Phase
Text.
EOF
(
  cd "$FIX_SECOND"
  git add .planning/ROADMAP.md
  git -c user.email=t@t -c user.name=t commit -qm init
)
PIDS2=()
for i in 1 2; do
  ( cd "$FIX_SECOND" && env -u RUNTIME_DIR -u TARGET_DIR PATH="$STUB_BIN7:$PATH" MODE=execute bash "$SCRIPT" 10 >/dev/null 2>&1 ) &
  PIDS2+=($!)
done
for p in "${PIDS2[@]}"; do wait "$p"; done
SECOND_MAN="$(ls "$FIX_SECOND"/.planning/soldier-logs/phase-10-*-manifest.json 2>/dev/null | wc -l | tr -d ' ')"
for m in "$FIX_SECOND"/.planning/soldier-logs/phase-10-*-manifest.json; do
  bash "$REPO_ROOT/scripts/gsd-dispatch-finalize.sh" --project "$FIX_SECOND" >/dev/null 2>&1 || true
done
SECOND_YAML="$(ls "$FIX_SECOND"/.planning/dispatch-logs/phase-10-*.yaml 2>/dev/null | wc -l | tr -d ' ')"
SECOND_FIN="$(grep -l '"finalized": true' "$FIX_SECOND"/.planning/soldier-logs/phase-10-*-manifest.json 2>/dev/null | wc -l | tr -d ' ')"
rm -f "$FIX_SECOND"/.planning/soldier-logs/phase-10-*-manifest.json
OUT_7B="$(bash "$REPO_ROOT/scripts/gsd-dispatch-finalize.sh" --project "$FIX_SECOND" --dry-run 2>&1)"
RC_7B=$?
B7_PASS=1
if [[ "$SECOND_MAN" -lt 2 ]]; then B7_PASS=0; fi
if [[ "$SECOND_YAML" -lt 2 ]]; then B7_PASS=0; fi
if [[ "$SECOND_FIN" -lt 2 ]]; then B7_PASS=0; fi
if [[ $RC_7B -eq 0 ]] || ! printf '%s\n' "$OUT_7B" | grep -q "Tip: run 'gsd-dispatch-debug mode_pending'"; then B7_PASS=0; fi
if [[ $B7_PASS -eq 1 ]]; then
  pass "concurrent-7b-second-project ($SECOND_MAN manifests → $SECOND_YAML YAMLs; missing-manifest Tip verified)"
else
  fail "concurrent-7b: man=$SECOND_MAN yaml=$SECOND_YAML fin=$SECOND_FIN rc=$RC_7B out=$OUT_7B"
fi

# 7c: cross-project mode_pending — each project lists its own pending via directory
#     resolution, and --json output is consumable downstream
mk_pending() {
  local dir="$1" id="$2" ph="$3" ts="$4" st="$5" gb="$6"
  mkdir -p "$dir/.planning/soldier-logs"
  python3 - "$dir" "$id" "$ph" "$ts" "$st" "$gb" <<'PY'
import json, os, sys
d, id_, ph, ts, st, gb = sys.argv[1:]
m = {"dispatch_id": id_, "project": d, "phase": ph, "timestamp_start": ts,
     "status": st, "git_before": gb, "finalized": False}
phase_part, _, logts = id_.partition("-")
p = os.path.join(d, ".planning", "soldier-logs", "phase-%s-%s-manifest.json" % (phase_part, logts))
os.makedirs(os.path.dirname(p), exist_ok=True)
with open(p, "w") as f:
    json.dump(m, f)
PY
}
mk_pending "$FIX_CONC"    "10-20260901-120000-7001" "10" "2026-09-01T12:00:00Z" "in_progress" "aaa111"
mk_pending "$FIX_SECOND"  "10-20260901-120100-7002" "10" "2026-09-01T12:01:00Z" "completed"   "bbb222"
DEBUG_SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-debug.sh"
OUT_PA="$(cd "$FIX_CONC" && env -u RUNTIME_DIR -u TARGET_DIR bash "$DEBUG_SCRIPT" mode_pending 2>&1)"
OUT_PB="$(cd "$FIX_SECOND" && env -u RUNTIME_DIR -u TARGET_DIR bash "$DEBUG_SCRIPT" mode_pending 2>&1)"
OUT_PJ="$(cd "$FIX_CONC" && env -u RUNTIME_DIR -u TARGET_DIR bash "$DEBUG_SCRIPT" mode_pending --json 2>&1)"
C7_PASS=1
if ! printf '%s\n' "$OUT_PA" | grep -q '10-20260901-120000-7001'; then C7_PASS=0; fi
if ! printf '%s\n' "$OUT_PB" | grep -q '10-20260901-120100-7002'; then C7_PASS=0; fi
if ! printf '%s\n' "$OUT_PJ" | python3 -c 'import json,sys; rows=json.load(sys.stdin); assert any(r["dispatch_id"]=="10-20260901-120000-7001" for r in rows)' 2>/dev/null; then C7_PASS=0; fi
if [[ $C7_PASS -eq 1 ]]; then
  pass "concurrent-7c-cross-project (mode_pending resolves per-project; --json consumable)"
else
  fail "concurrent-7c: PA=$OUT_PA PB=$OUT_PB PJ=$OUT_PJ"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL / $SKIP_COUNT SKIP ──────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0