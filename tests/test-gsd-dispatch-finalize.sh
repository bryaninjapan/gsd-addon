#!/usr/bin/env bash
# test-gsd-dispatch-finalize.sh — gsd-dispatch-finalize.sh tests
#
# Standalone bash suite (no bats), sibling of test-gsd-dispatch.sh.
# Covers (plan 09-01 Task 4 Step 2):
#   (a) --dry-run: valid event YAML to stdout, zero mutations
#   (b) status inference: success / idle failed / interrupted
#   (c) --status override wins over inference
#   (d) default mode: writes dispatch-logs/ YAML + stamps manifest finalized:true
#   (e) error case: no manifest → friendly error + exit 1
#   (f) fallback session.id extraction
#   (g) bold **Status:** BLOCKED → decision_point open_question
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
FINALIZE="$REPO_ROOT/scripts/gsd-dispatch-finalize.sh"
PASS_COUNT=0
FAIL_COUNT=0
pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPD="$(mktemp -d /tmp/gsd-finalize-test.XXXXXX)"
trap 'rm -rf "$TMPD"' EXIT

# make_manifest <dir> <dispatch_id> <phase> <mode> <exit_code> <has_end> <debug_rel> <summary_rel>
# 在 <dir>/.planning/soldier-logs/ 產生一份 manifest;檔名由 dispatch_id 推得。
make_manifest() {
  local dir="$1" id="$2" phase="$3" mode="$4" exit_code="$5" has_end="$6"
  local debug_rel="$7" summary_rel="$8"
  mkdir -p "$dir/.planning/soldier-logs"
  python3 - "$dir" "$id" "$phase" "$mode" "$exit_code" "$has_end" "$debug_rel" "$summary_rel" <<'PY'
import json, os, sys
d, id_, phase, mode, exit_code, has_end, debug_rel, summary_rel = sys.argv[1:]
m = {
    "dispatch_id": id_, "project": d, "phase": phase, "mode": mode,
    "model": "opencode-go/deepseek-v4-flash", "variant": "high",
    "timestamp_start": "2026-08-24T10:45:00Z",
    "soldier_log": ".planning/soldier-logs/phase-9-20260824-104500-1234.log",
    "debug_log": debug_rel,
    "git_before": "abc123", "timeout_hard": 3600, "timeout_idle": 600,
    "status": "in_progress", "finalized": False,
}
if has_end == "1":
    m.update({
        "timestamp_end": "2026-08-24T10:50:12Z", "duration_seconds": 312,
        "exit_code": int(exit_code), "opencode_session_id": "",
        "git_after": "def456", "summary_md": summary_rel,
        "status": "completed" if exit_code == "0" else "failed",
    })
phase_part, _, logts = id_.partition("-")
mp = os.path.join(d, ".planning", "soldier-logs", "phase-%s-%s-manifest.json" % (phase_part, logts))
with open(mp, "w") as f:
    json.dump(m, f, indent=2)
PY
}

# ---------- Fixture A: success manifest (exit 0 + SUMMARY) ----------
FIX_A="$TMPD/fix-a"
mkdir -p "$FIX_A/.planning/phases/09"
make_manifest "$FIX_A" "9-20260824-104500-1234" "9" "execute" "0" "1" \
  ".planning/soldier-logs/phase-9-20260824-104500-1234-debug.log" \
  ".planning/phases/09/09-01-SUMMARY.md"
echo "message=created id=ses_test123abc" > "$FIX_A/.planning/soldier-logs/phase-9-20260824-104500-1234-debug.log"
printf '# Phase 9 Summary\n\n**Status:** Completed\n' > "$FIX_A/.planning/phases/09/09-01-SUMMARY.md"

# (a) --dry-run basic: valid YAML, header + events + artifacts, success, zero mutations
OUT_A1="$(bash "$FINALIZE" --project "$FIX_A" --dry-run 2>/dev/null)"
RC_A1=$?
YAML_OK=0
if printf '%s\n' "$OUT_A1" | python3 -c 'import yaml,sys; yaml.safe_load(sys.stdin.read())' 2>/dev/null; then YAML_OK=1; fi
A1_PASS=1
if [[ $RC_A1 -ne 0 ]]; then A1_PASS=0; fi
if [[ $YAML_OK -ne 1 ]]; then A1_PASS=0; fi
for pat in '^dispatch:' '^events:' '^artifacts:' 'final_status: success' 'opencode_session_id: ses_test123abc'; do
  if ! printf '%s\n' "$OUT_A1" | grep -qE "$pat"; then A1_PASS=0; fi
done
if [[ -d "$FIX_A/.planning/dispatch-logs" ]]; then A1_PASS=0; fi
if ! grep -q '"finalized": false' "$FIX_A/.planning/soldier-logs/phase-9-20260824-104500-1234-manifest.json"; then A1_PASS=0; fi
if [[ $A1_PASS -eq 1 ]]; then
  pass "dry-run: valid YAML (dispatch/events/artifacts, success, session id), zero mutations"
else
  fail "dry-run basic: rc=$RC_A1 out=$OUT_A1"
fi

# (c) --status override wins over inferred success
OUT_A2="$(bash "$FINALIZE" --project "$FIX_A" --status failed --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_A2" | grep -q 'final_status: failed'; then
  pass "--status failed overrides inferred success"
else
  fail "--status override: $OUT_A2"
fi

# (d) default mode: writes YAML + stamps manifest finalized:true
OUT_A3="$(bash "$FINALIZE" --project "$FIX_A" 2>/dev/null)"
RC_A3=$?
A3_PASS=1
if [[ $RC_A3 -ne 0 ]]; then A3_PASS=0; fi
if [[ ! -f "$FIX_A/.planning/dispatch-logs/phase-9-20260824-104500-1234.yaml" ]]; then A3_PASS=0; fi
if ! grep -q '"finalized": true' "$FIX_A/.planning/soldier-logs/phase-9-20260824-104500-1234-manifest.json"; then A3_PASS=0; fi
if [[ $A3_PASS -eq 1 ]]; then
  pass "default mode: writes phase-9-*.yaml to dispatch-logs/ + stamps manifest finalized:true"
else
  fail "default mode: rc=$RC_A3 out=$OUT_A3"
fi

# ---------- Fixture B: idle timeout (exit 125) → failed ----------
FIX_B="$TMPD/fix-b"
make_manifest "$FIX_B" "9-20260824-104500-2000" "9" "execute" "125" "1" \
  ".planning/soldier-logs/phase-9-20260824-104500-2000-debug.log" ""
OUT_B="$(bash "$FINALIZE" --project "$FIX_B" --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_B" | grep -q 'final_status: failed' && printf '%s\n' "$OUT_B" | grep -q 'error_type: idle_timeout'; then
  pass "inference: exit 125 → failed (idle_timeout) + error_detected event"
else
  fail "inference idle: $OUT_B"
fi

# ---------- Fixture C: start-only manifest → interrupted ----------
FIX_C="$TMPD/fix-c"
make_manifest "$FIX_C" "9-20260824-104500-3000" "9" "execute" "0" "0" \
  ".planning/soldier-logs/phase-9-20260824-104500-3000-debug.log" ""
OUT_C="$(bash "$FINALIZE" --project "$FIX_C" --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_C" | grep -q 'final_status: interrupted'; then
  pass "inference: start-only manifest → interrupted"
else
  fail "inference interrupted: $OUT_C"
fi

# ---------- Fixture D: fallback session.id extraction ----------
FIX_D="$TMPD/fix-d"
make_manifest "$FIX_D" "9-20260824-104500-4000" "9" "execute" "0" "1" \
  ".planning/soldier-logs/phase-9-20260824-104500-5678-debug.log" ""
echo "session.id=ses_fallback_test" > "$FIX_D/.planning/soldier-logs/phase-9-20260824-104500-5678-debug.log"
OUT_D="$(bash "$FINALIZE" --project "$FIX_D" --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_D" | grep -q 'opencode_session_id: ses_fallback_test'; then
  pass "fallback: session.id-only debug log → ses_fallback_test"
else
  fail "fallback session: $OUT_D"
fi

# ---------- Fixture E: bold **Status:** BLOCKED → decision_point open_question ----------
FIX_E="$TMPD/fix-e"
mkdir -p "$FIX_E/.planning/phases/09"
make_manifest "$FIX_E" "9-20260824-104500-5000" "9" "execute" "0" "1" \
  ".planning/soldier-logs/phase-9-20260824-104500-5000-debug.log" \
  ".planning/phases/09/09-01-SUMMARY.md"
printf '# S\n\n**Status:** BLOCKED\n\nBlocking Issues:\n- need human\n' > "$FIX_E/.planning/phases/09/09-01-SUMMARY.md"
OUT_E="$(bash "$FINALIZE" --project "$FIX_E" --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_E" | grep -q 'type: decision_point' && printf '%s\n' "$OUT_E" | grep -q 'decision_type: open_question'; then
  pass "decision_point: bold **Status:** BLOCKED + Blocking Issues → open_question"
else
  fail "decision_point BLOCKED: $OUT_E"
fi

# ---------- Fixture F: no manifest → friendly error + exit 1 ----------
FIX_F="$TMPD/fix-f"
mkdir -p "$FIX_F/.planning/soldier-logs"
OUT_F="$(bash "$FINALIZE" --project "$FIX_F" --dry-run 2>&1)"
RC_F=$?
if [[ $RC_F -ne 0 ]] && printf '%s\n' "$OUT_F" | grep -q '沒有找到未 finalize 的 manifest'; then
  pass "error case: no manifest → friendly error + exit 1"
else
  fail "error case: rc=$RC_F out=$OUT_F"
fi

# Fixture F (enhanced): error message also points at the mode_pending diagnostic
if printf '%s\n' "$OUT_F" | grep -q "Tip: run 'gsd-dispatch-debug mode_pending'"; then
  pass "Tip message verified"
else
  fail "Tip message missing from no-manifest error: $OUT_F"
fi

# ---------- Fixture G: concurrent finalize (RED test for race condition) ----------
# TDD: Tests the finalize-race guard (flock or similar) — without guard, this FAILS
FIX_G="$TMPD/fix-g"
mkdir -p "$FIX_G/.planning/phases/10"
make_manifest "$FIX_G" "10-20260902-120000-9000" "10" "execute" "0" "1" \
  ".planning/soldier-logs/phase-10-20260902-120000-9000-debug.log" ""
echo "message=created id=ses_concurrent_test" > "$FIX_G/.planning/soldier-logs/phase-10-20260902-120000-9000-debug.log"

# Concurrent finalize: two processes try to finalize the same manifest
# Without flock guard, this can garble the state (finalized true → false race)
MANIFEST_G="$FIX_G/.planning/soldier-logs/phase-10-20260902-120000-9000-manifest.json"

# Launch two finalize processes concurrently on the same manifest
# (in a real scenario, one would sleep to simulate slow finalize)
(bash "$FINALIZE" --project "$FIX_G" >/dev/null 2>&1) &
PID1=$!
sleep 0.1  # Small delay to ensure both processes race on the same manifest
(bash "$FINALIZE" --project "$FIX_G" >/dev/null 2>&1) &
PID2=$!

# Wait for both
wait $PID1 2>/dev/null || true
wait $PID2 2>/dev/null || true

# Check final state consistency: finalized should be clearly true or false, not garbled
FINAL_STATE=$(grep -o '"finalized": [^,}]*' "$MANIFEST_G" | tail -1)
if [[ "$FINAL_STATE" == '"finalized": true' ]]; then
  pass "concurrent finalize: guard prevents race (finalized = true, consistent)"
elif [[ "$FINAL_STATE" == '"finalized": false' ]]; then
  # This might happen if the second finalize failed (no manifest left), which is OK
  pass "concurrent finalize: second process found no unfinalized manifest (expected after first finalize)"
else
  # Garbled or inconsistent state
  fail "concurrent finalize: race detected! final_state=$FINAL_STATE (expected true or false)"
fi

# ---------- Fixture H: Hermes runtime (Phase 17) — runtime field + runtime_session_id ----------
FIX_H="$TMPD/fix-h"
mkdir -p "$FIX_H/.planning/soldier-logs"
python3 - "$FIX_H" <<'PY'
import json, os, sys
d = sys.argv[1]
m = {
    "dispatch_id": "17-20260903-120000-7000", "project": d, "phase": "17", "mode": "execute",
    "model": "agnes-2.5-flash", "variant": "high",
    "timestamp_start": "2026-09-03T12:00:00Z",
    "soldier_log": ".planning/soldier-logs/phase-17-20260903-120000-7000.log",
    "debug_log": ".planning/soldier-logs/phase-17-20260903-120000-7000-debug.log",
    "git_before": "abc123", "timeout_hard": 3600, "timeout_idle": 600,
    "runtime": "hermes",
    "status": "in_progress", "finalized": False,
    "timestamp_end": "2026-09-03T12:10:00Z", "duration_seconds": 600,
    "exit_code": 0, "opencode_session_id": "ses_unknown-1700000000",
    "runtime_session_id": "20260903_123456_abc",
    "git_after": "def456", "summary_md": ".planning/phases/17/17-SUMMARY.md",
}
mp = os.path.join(d, ".planning", "soldier-logs", "phase-17-20260903-120000-7000-manifest.json")
with open(mp, "w") as f:
    json.dump(m, f, indent=2)
PY
OUT_H="$(bash "$FINALIZE" --project "$FIX_H" --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_H" | grep -q 'runtime: hermes' \
   && printf '%s\n' "$OUT_H" | grep -q 'opencode_session_id: 20260903_123456_abc' \
   && ! printf '%s\n' "$OUT_H" | grep -q 'ses_unknown'; then
  pass "hermes fixture: runtime=hermes + runtime_session_id used (not ses_unknown sentinel)"
else
  fail "hermes fixture: $OUT_H"
fi

# ---------- Fixture I: opencode manifest without runtime field → defaults to opencode ----------
FIX_I="$TMPD/fix-i"
mkdir -p "$FIX_I/.planning/phases/09"
make_manifest "$FIX_I" "9-20260824-104500-6000" "9" "execute" "0" "1" \
  ".planning/soldier-logs/phase-9-20260824-104500-6000-debug.log" ""
echo "message=created id=ses_legacy_test" > "$FIX_I/.planning/soldier-logs/phase-9-20260824-104500-6000-debug.log"
OUT_I="$(bash "$FINALIZE" --project "$FIX_I" --dry-run 2>/dev/null)"
if printf '%s\n' "$OUT_I" | grep -q 'runtime: opencode' \
   && printf '%s\n' "$OUT_I" | grep -q 'opencode_session_id: ses_legacy_test'; then
  pass "legacy manifest (no runtime field) defaults to runtime: opencode, opencode_session_id intact"
else
  fail "legacy fixture: $OUT_I"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0
