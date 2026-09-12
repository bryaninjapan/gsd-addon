#!/usr/bin/env bash
# test-gsd-dispatch-hermes.sh — gsd-dispatch-hermes.sh unit + integration tests (Phase 18 Task 4)
#
# Standalone bash suite (no bats), sibling of test-gsd-dispatch.sh.
# Covers:
#   1. Phase/Mode parsing (valid, invalid phase, MODE required)
#   2. Model read (config.yaml default, ENV override, CLI override, fallback)
#   3. run_soldier_hermes dry-run (no side effects, DRY_RUN block)
#   4. Session ID capture (RESULT grep, agent.log fallback)
#   5. Manifest write format (runtime=hermes, schema fields)
#   6. Exit-code forwarding (hermes chat failure propagates)
#
# Hermetic: stub hermes on PATH, temp HOME + fixture git repo. Never touches the
# live audit trail or the real ~/.hermes (PLAN-CHECK hermeticity requirement).
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-hermes.sh"
PASS_COUNT=0
FAIL_COUNT=0
pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPD="$(mktemp -d /tmp/gsd-hermes-suite.XXXXXX)"
trap 'rm -rf "$TMPD"' EXIT

# stub hermes — configurable: CHAT_MODE decides session output / exit code
STUB_BIN="$TMPD/stub-bin"
mkdir -p "$STUB_BIN"
cat > "$STUB_BIN/hermes" <<'EOF'
#!/bin/bash
case "$*" in
  *"chat"*)
    if [[ "${CHAT_EMPTY:-0}" == "1" ]]; then
      exit "${CHAT_EXIT:-0}"        # 模擬 hermes 回傳 exit 0 但完全無輸出
    fi
    if [[ "${CHAT_SESSION:-yes}" == "yes" ]]; then echo "session_id: 20260904_stub_$$"; fi
    echo "PONG"
    exit "${CHAT_EXIT:-0}"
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
export PATH="$STUB_BIN:$PATH"

# hermetic HOME: hermes config + agent.log live here (not the real ~/.hermes)
FAKE_HOME="$TMPD/home"
mkdir -p "$FAKE_HOME/.hermes/logs"

# fixture git repo (ROADMAP + git, mirror test-gsd-dispatch.sh convention)
FIX="$TMPD/fixture"
mkdir -p "$FIX/.planning/phases/18-fixture"
git init -q "$FIX"
cat > "$FIX/.planning/ROADMAP.md" <<'EOF'
# Fixture Roadmap

### Phase 18: Fixture
Fixture phase for hermes dispatch tests.

### Phase 19: Fixture
Second fixture phase.
EOF

run_dry() {  # [extra_env...] → runs dry-run against fixture, returns combined stdout
  local out
  out="$( cd "$FIX" && env -u RUNTIME_DIR -u TARGET_DIR -u MODE \
    HOME="$FAKE_HOME" DISPATCH_DRY_RUN=1 "$@" bash "$SCRIPT" 18 2>&1 )"
  echo "$out"
}

run_dispatch() {  # extra env + returns exit code; writes to fixture audit trail
  ( cd "$FIX" && env -u RUNTIME_DIR \
    HOME="$FAKE_HOME" TARGET_DIR="$FIX" MODE=execute "$@" bash "$SCRIPT" 18 >/dev/null 2>&1 )
  echo $?
}

latest_manifest() {
  ls -t "$FIX"/.planning/soldier-logs/phase-18-*-manifest.json 2>/dev/null | head -1
}

# ---------- 1. Phase / Mode parsing ----------
# 1a. valid phase + MODE in dry-run → exit 0
DRY_OUT="$(run_dry)"
if [[ $? -eq 0 ]] && echo "$DRY_OUT" | grep -q "DRY_RUN: RUNTIME=hermes"; then
  pass "parse: valid phase + MODE dry-run exits 0 with hermes marker"
else
  fail "parse: valid dry-run failed: $DRY_OUT"
fi

# 1b. invalid phase → exit != 0
( cd "$FIX" && HOME="$FAKE_HOME" MODE=plan DISPATCH_DRY_RUN=1 bash "$SCRIPT" abc >/dev/null 2>&1 )
if [[ $? -ne 0 ]]; then
  pass "parse: non-numeric PHASE rejected (exit != 0)"
else
  fail "parse: non-numeric PHASE was accepted"
fi

# 1c. MODE unset + no dry-run → exit != 0 (explicit MODE required)
( cd "$FIX" && env -u MODE HOME="$FAKE_HOME" bash "$SCRIPT" 18 >/dev/null 2>&1 )
if [[ $? -ne 0 ]]; then
  pass "parse: MODE unset rejected (exit != 0)"
else
  fail "parse: MODE unset was accepted"
fi

# ---------- 2. Model read ----------
# 2a. model from ~/.hermes/config.yaml default
cat > "$FAKE_HOME/.hermes/config.yaml" <<'EOF'
model:
  base_url: https://apihub.agnes-ai.com/v1
  default: hermes-test-model
EOF
DRY_OUT="$(run_dry)"
if echo "$DRY_OUT" | grep -q "DRY_RUN: PHASE=18 MODE=execute MODEL=hermes-test-model"; then
  pass "model: reads default from ~/.hermes/config.yaml"
else
  fail "model: config.yaml default not used: $(echo "$DRY_OUT" | grep DRY_RUN:)"
fi

# 2b. MODEL env override beats config
DRY_OUT="$(run_dry MODEL=env-override-model)"
if echo "$DRY_OUT" | grep -q "MODEL=env-override-model"; then
  pass "model: MODEL env overrides config.yaml"
else
  fail "model: env override not used"
fi

# 2c. CLI model arg beats env
DRY_OUT="$(cd "$FIX" && env -u MODE HOME="$FAKE_HOME" DISPATCH_DRY_RUN=1 MODE=execute MODEL=env-override-model bash "$SCRIPT" 18 cli-override-model 2>&1)"
if echo "$DRY_OUT" | grep -q "MODEL=cli-override-model"; then
  pass "model: CLI positional model overrides env"
else
  fail "model: CLI override not used"
fi

# 2d. no config → fallback default agnes-2.5-flash
rm -f "$FAKE_HOME/.hermes/config.yaml"
DRY_OUT="$(run_dry)"
if echo "$DRY_OUT" | grep -q "MODEL=agnes-2.5-flash"; then
  pass "model: no config.yaml → fallback agnes-2.5-flash"
else
  fail "model: fallback default not used: $(echo "$DRY_OUT" | grep DRY_RUN:)"
fi

# ---------- 3. run_soldier_hermes() dry-run ----------
# 3a. dry-run creates no log dir/file (zero side effects)
rm -rf "$FIX/.planning/soldier-logs"
run_dry >/dev/null
if [[ ! -d "$FIX/.planning/soldier-logs" ]]; then
  pass "dry-run: creates no soldier-logs dir/file"
else
  fail "dry-run: side effects detected (soldier-logs created)"
fi

# 3b. dry-run builds prompt from template (PROMPT_TEMPLATE + no leftover {{ }})
rm -f "$FAKE_HOME/.hermes/config.yaml"
cat > "$FAKE_HOME/.hermes/config.yaml" <<'EOF'
model:
  default: hermes-test-model
EOF
DRY_OUT="$(run_dry)"
if echo "$DRY_OUT" | grep -q "DRY_RUN: PROMPT_TEMPLATE=.*prompts/execute.md" \
   && echo "$DRY_OUT" | grep -q "DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=0"; then
  pass "dry-run: prompt built from execute.md template, 0 placeholders left"
else
  fail "dry-run: prompt build failed: $(echo "$DRY_OUT" | grep DRY_RUN: | tail -3)"
fi

# ---------- 4. Session ID capture ----------
# 4a. RESULT grep: stub hermes emits session_id → captured in manifest
cat > "$FAKE_HOME/.hermes/config.yaml" <<'EOF'
model:
  default: hermes-test-model
EOF
rm -rf "$FIX/.planning/soldier-logs"
CHAT_SESSION=yes CHAT_EXIT=0 run_dispatch >/dev/null
HM="$(latest_manifest)"
T4A_PASS=1
if [[ -z "$HM" ]]; then T4A_PASS=0; else
  grep -q '"runtime_session_id": "20260904_stub_' "$HM" || T4A_PASS=0
fi
if [[ $T4A_PASS -eq 1 ]]; then
  pass "session: RESULT grep captures stub session_id (20260904_stub_...)"
else
  fail "session: RESULT capture failed, manifest=$HM"
fi

# 4b. agent.log fallback: stub emits no session_id → last cli turn in agent.log
rm -rf "$FIX/.planning/soldier-logs"
cat > "$FAKE_HOME/.hermes/logs/agent.log" <<'EOF'
2026-09-04 00:00:00,000 INFO [20260904_000000_aaaaaa] agent.turn_context: conversation turn: session=20260904_000000_aaaaaa model=agnes-2.5-flash provider=custom platform=desktop history=1 msg='x'
2026-09-04 00:01:00,000 INFO [20260904_000001_bbbbbb] agent.turn_context: conversation turn: session=20260904_000001_bbbbbb model=agnes-2.5-flash provider=custom platform=cli history=1 msg='y'
EOF
CHAT_SESSION=no CHAT_EXIT=0 run_dispatch >/dev/null
HM="$(latest_manifest)"
if [[ -n "$HM" ]] && grep -q '"runtime_session_id": "20260904_000001_bbbbbb"' "$HM"; then
  pass "session: agent.log fallback picks last platform=cli session"
else
  fail "session: agent.log fallback failed, manifest=$HM"
fi

# ---------- 5. Manifest write format ----------
rm -rf "$FIX/.planning/soldier-logs"
CHAT_SESSION=yes CHAT_EXIT=0 run_dispatch >/dev/null
HM="$(latest_manifest)"
T5_PASS=1
if [[ -z "$HM" ]]; then T5_PASS=0; else
  grep -q '"runtime": "hermes"' "$HM" || T5_PASS=0
  python3 - "$HM" <<'PY' || T5_PASS=0
import json, sys
m = json.load(open(sys.argv[1]))
assert m["dispatch_id"].startswith("18-")
assert m.get("timestamp_start") and m.get("timestamp_end")
assert m.get("exit_code") == 0 and m.get("status") == "completed"
assert m.get("mode") == "execute" and m.get("model") == "hermes-test-model"
PY
fi
if [[ $T5_PASS -eq 1 ]]; then
  pass "manifest: runtime=hermes + schema (id, timestamps, exit_code, status, mode, model)"
else
  fail "manifest: schema check failed, manifest=$HM"
fi

# ---------- 6. Exit-code forwarding ----------
rm -rf "$FIX/.planning/soldier-logs"
RC="$(CHAT_SESSION=yes CHAT_EXIT=3 run_dispatch)"
HM="$(latest_manifest)"
if [[ $RC -eq 3 ]] && grep -q '"exit_code": 3' "$HM" && grep -q '"status": "failed"' "$HM"; then
  pass "exit-code: hermes chat exit 3 forwarded (RC=3, manifest failed)"
else
  fail "exit-code: rc=$RC manifest=$HM"
fi

# ---------- 7. Empty-output failure path (Phase 18 VERIFICATION open item) ----------
# 7a. hermes 回 exit 0 但完全無輸出 → script 設 dispatch_rc=1 並 exit 1(捕獲輸出,不用 --dry-run/|| true)
rm -rf "$FIX/.planning/soldier-logs"
OUT="$( cd "$FIX" && env -u RUNTIME_DIR HOME="$FAKE_HOME" TARGET_DIR="$FIX" \
  MODE=execute CHAT_EMPTY=1 CHAT_EXIT=0 bash "$SCRIPT" 18 2>&1 )"
RC=$?
if [[ $RC -eq 1 ]] && grep -q 'FAIL: hermes returned exit 0 but empty output' <<< "$OUT"; then
  pass "empty-output: exit 0 + no output → process exit 1 with FAIL message"
else
  fail "empty-output: rc=$RC out=$(echo "$OUT" | tail -1)"
fi

# 7b. 最新 manifest 記錄 exit_code:1 + status:failed
HM="$(latest_manifest)"
if [[ -n "$HM" ]] && grep -q '"exit_code": 1' "$HM" && grep -q '"status": "failed"' "$HM"; then
  pass "empty-output: manifest exit_code=1 + status=failed"
else
  fail "empty-output: manifest not failed, manifest=$HM"
fi

# 7c. 時序契約:DISPATCH_RC=1 在 write_manifest_end 之前設定 → 可觀察結果 = process exit 1
#     + manifest exit_code:1 + status:failed 三者同時成立(manifest 無 dispatch_rc 欄位,勿斷言)
if [[ $RC -eq 1 ]] && [[ -n "$HM" ]] \
   && grep -q '"exit_code": 1' "$HM" && grep -q '"status": "failed"' "$HM"; then
  pass "empty-output: timing contract — exit 1 + manifest exit_code:1/status:failed hold together"
else
  fail "empty-output: timing contract broken (rc=$RC manifest=$HM)"
fi

# 7d. 空輸出時 soldier_log 存在但內容 ≤1 byte(printf '%s\n' "" 只產生換行)
SOLDIER_LOG="$(python3 -c "import json,sys;print(json.load(open('$HM'))['soldier_log'])" 2>/dev/null)"
LOG_PATH="$FIX/$SOLDIER_LOG"
if [[ -n "$SOLDIER_LOG" ]] && [[ -f "$LOG_PATH" ]] && [[ "$(wc -c < "$LOG_PATH")" -le 1 ]]; then
  pass "empty-output: soldier log written with ≤1 byte"
else
  fail "empty-output: soldier log missing or non-empty ($LOG_PATH)"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0