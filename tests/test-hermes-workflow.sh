#!/usr/bin/env bash
# test-hermes-workflow.sh — hermes.cjs workflow engine unit tests (Phase 17-02 Task 3)
#
# Standalone bash suite (no bats). Covers:
#   interpolation, topo sort / cycle detection, when conditions, parallel batch,
#   workflow-state.json, machine routing (localhost / ssh-scaffold / default),
#   real-tree gate semantics (completed phase 12 → pass, uncompleted phase 16 → block).
#
# check_file / gate tests run against the real repo tree (--in REPO_ROOT); the
# machine-routing dispatch tests run against a TMPDIR fixture + stub hermes so the
# live audit trail is never polluted.
set -u

REPO_ROOT="$(git rev-parse --show-toplevel)"
HERMES_CJS="$REPO_ROOT/scripts/dispatch/archive/hermes.cjs"
PASS_COUNT=0
FAIL_COUNT=0
pass() { echo "PASS: $1"; PASS_COUNT=$((PASS_COUNT + 1)); }
fail() { echo "FAIL: $1"; FAIL_COUNT=$((FAIL_COUNT + 1)); }

TMPD="$(mktemp -d /tmp/gsd-hermes-workflow-test.XXXXXX)"
trap 'rm -rf "$TMPD"' EXIT

# --- stub hermes (chat → canned session, send → ok) for machine-routing dispatch tests ---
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

# --- fixture for machine-routing dispatch (ROADMAP + git, mirror test-gsd-dispatch-hermes.sh) ---
FIX="$TMPD/fixture"
mkdir -p "$FIX/.planning/phases/11-fixture"
git init -q "$FIX"
cat > "$FIX/.planning/ROADMAP.md" <<'EOF'
# Fixture Roadmap

### Phase 11: Fixture
Fixture phase for machine-routing dispatch tests.

### Phase 17: Fixture
Fixture phase for machine-routing dispatch tests.
EOF

write_state() { # cleanup helper — remove repo-root state file written by real-tree runs
  rm -f "$REPO_ROOT/workflow-state.json" "$TMPD/workflow-state.json"
}

assert_state_status() {  # statefile=$1 expected=$2 → grep step id:status in json
  local file="$1" expected="$2"
  python3 - "$file" "$expected" <<'PY'
import json, sys
try:
    s = json.load(open(sys.argv[1]))
except Exception:
    sys.exit(1)
ok = True
for line in sys.argv[2].split(';'):
    line = line.strip()
    if not line: continue
    sid, _, want = line.partition(':')
    step = next((x for x in s.get("steps", []) if x.get("id") == sid), None)
    if not step or step.get("status") != want:
        ok = False
sys.exit(0 if ok else 1)
PY
}

# ---------- 1. interpolation ----------
cat > "$TMPD/interpolation.json" <<'EOF'
{
  "name": "interpolation-test",
  "parameters": { "phases": [1, 12], "model": "{{ MODEL }}" },
  "steps": [
    { "id": "phase-{{ phases[0] }}", "action": "check_file", "phase": "{{ phases[0] }}",
      "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
    { "id": "phase-{{ phases[1] }}", "action": "check_file", "phase": "{{ phases[1] }}",
      "depends_on": ["phase-{{ phases[0] }}"],
      "when": { "file_exists": ".planning/phases/{{ padded[phases[1]] }}/{{ padded[phases[1]] }}-SUMMARY.md" } }
  ]
}
EOF
MODEL=agnes-2.5-flash node "$HERMES_CJS" workflow "$TMPD/interpolation.json" --in . --dry-run > "$TMPD/interp.out" 2>&1
I_RC=$?
I_PASS=1
if [[ $I_RC -ne 0 ]]; then I_PASS=0; fi
if grep -q '{{' "$TMPD/interp.out"; then I_PASS=0; fi
if ! grep -q 'phase-1 \[action=check_file phase=1' "$TMPD/interp.out"; then I_PASS=0; fi
if ! grep -q 'parameters=.*"model":"agnes-2.5-flash"' "$TMPD/interp.out"; then I_PASS=0; fi
if ! grep -q 'file=.planning/phases/01/01-SUMMARY.md' "$TMPD/interp.out"; then I_PASS=0; fi
if [[ $I_PASS -eq 1 ]]; then
  pass "interpolation: {{ phases[i] }} / {{ padded }} (01) / {{ model }} resolved, no leftover {{ }}"
else
  fail "interpolation: rc=$I_RC out=$(cat "$TMPD/interp.out")"
fi

# ---------- 2. topo sort ----------
cat > "$TMPD/topo_valid.json" <<'EOF'
{
  "name": "topo-valid",
  "parameters": { "phases": [2, 3] },
  "steps": [
    { "id": "a", "action": "check_file", "phase": "{{ phases[0] }}", "file": "x.md" },
    { "id": "b", "action": "check_file", "phase": "{{ phases[1] }}", "depends_on": ["a"], "file": "y.md" }
  ]
}
EOF
node "$HERMES_CJS" workflow "$TMPD/topo_valid.json" --in . --dry-run >/dev/null 2>&1
if [[ $? -eq 0 ]]; then pass "topo: valid DAG accepted (exit 0)"; else fail "topo: valid DAG rejected"; fi

cat > "$TMPD/topo_cycle.json" <<'EOF'
{
  "name": "topo-cycle",
  "steps": [
    { "id": "a", "action": "check_file", "depends_on": ["b"], "file": "x" },
    { "id": "b", "action": "check_file", "depends_on": ["a"], "file": "y" }
  ]
}
EOF
node "$HERMES_CJS" workflow "$TMPD/topo_cycle.json" --in . --dry-run >/dev/null 2>&1
if [[ $? -ne 0 ]]; then pass "topo: cycle detected (exit != 0)"; else fail "topo: cycle NOT detected"; fi

cat > "$TMPD/topo_missing.json" <<'EOF'
{
  "name": "topo-missing",
  "steps": [ { "id": "a", "action": "check_file", "depends_on": ["zzz"], "file": "x" } ]
}
EOF
node "$HERMES_CJS" workflow "$TMPD/topo_missing.json" --in . --dry-run >/dev/null 2>&1
if [[ $? -ne 0 ]]; then pass "topo: missing depends_on rejected (exit != 0)"; else fail "topo: missing depends_on accepted"; fi

# ---------- 3. when conditions + parallel batch + workflow-state.json (real tree) ----------
cat > "$TMPD/when_parallel.json" <<'EOF'
{
  "name": "when-parallel",
  "steps": [
    { "id": "p1", "action": "check_file", "phase": 12, "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
    { "id": "p2", "action": "check_file", "phase": 13, "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
    { "id": "run-on-zero", "action": "check_file", "phase": 12, "depends_on": ["p1", "p2"],
      "when": { "exit_code_last_step": 0 }, "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
    { "id": "skip-on-five", "action": "check_file", "phase": 12, "depends_on": ["run-on-zero"],
      "when": { "exit_code_last_step": 5 }, "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
    { "id": "run-on-missing", "action": "check_file", "phase": 16, "depends_on": ["skip-on-five"],
      "when": { "file_not_exists": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
      "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" }
  ],
  "parallel": [ ["p1", "p2"] ]
}
EOF
write_state
node "$HERMES_CJS" workflow "$TMPD/when_parallel.json" --in "$REPO_ROOT" >/dev/null 2>&1
WP_RC=$?
if [[ $WP_RC -eq 0 ]] && [[ -f "$REPO_ROOT/workflow-state.json" ]]; then
  if assert_state_status "$REPO_ROOT/workflow-state.json" "p1:success;p2:success;run-on-zero:success;skip-on-five:skipped;run-on-missing:failed"; then
    pass "when conditions (exit_code_last_step=0/=5, file_not_exists) + parallel batch + dependency wait"
  else
    fail "when/parallel state mismatch: $(cat "$REPO_ROOT/workflow-state.json")"
  fi
  python3 - "$REPO_ROOT/workflow-state.json" <<'PY' && pass "workflow-state.json has workflow/status/duration fields" || fail "workflow-state.json schema missing fields"
import json, sys
s = json.load(open(sys.argv[1]))
assert s.get("workflow") and s.get("status") in ("complete","partial","failed")
assert s.get("started_at") and s.get("completed_at") and s.get("duration_ms") is not None
assert all("status" in x and "action" in x for x in s.get("steps", []))
PY
else
  fail "when/parallel: rc=$WP_RC state=$(ls "$REPO_ROOT/workflow-state.json" 2>/dev/null)"
fi
write_state

# ---------- 4. real-tree gate (PLAN-CHECK W5): completed 12 → pass, uncompleted 16 → block ----------
cat > "$TMPD/gate_real.json" <<'EOF'
{
  "name": "gate-real-phase",
  "steps": [
    { "id": "gate-pass", "action": "check_file", "phase": 12, "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" },
    { "id": "gate-block", "action": "check_file", "phase": 16, "file": ".planning/phases/{{ padded }}/{{ padded }}-SUMMARY.md" }
  ]
}
EOF
write_state
node "$HERMES_CJS" workflow "$TMPD/gate_real.json" --in "$REPO_ROOT" >/dev/null 2>&1
if [[ $? -eq 0 ]] && assert_state_status "$REPO_ROOT/workflow-state.json" "gate-pass:success;gate-block:failed"; then
  pass "real-tree gate: completed phase 12 passes, uncompleted phase 16 blocks"
else
  fail "real-tree gate: $(cat "$REPO_ROOT/workflow-state.json" 2>/dev/null)"
fi
write_state

# ---------- 5. machine routing ----------
# temp machines registry (GSD_MACHINES_JSON env override keeps the test hermetic)
cat > "$TMPD/machines.json" <<'EOF'
{
  "version": "1.0",
  "machines": {
    "localhost": { "name": "Local Development", "type": "local", "url": "localhost", "ssh_key": null },
    "oracle-mcp-tunnel": { "name": "Oracle Cloud Instance", "type": "ssh", "url": "158.179.178.105",
      "ssh_user": "ubuntu", "ssh_key": "~/.ssh/oracle_instance_key.pem", "ssh_port": 22, "hermes_installed": false }
  },
  "default_machine": "localhost"
}
EOF

# 5a. machine=localhost → local dispatch against fixture (stub hermes)
cat > "$TMPD/cluster_local.json" <<'EOF'
{
  "name": "cluster-local",
  "steps": [ { "id": "dispatch-localhost", "action": "dispatch", "phase": 11, "machine": "localhost" } ]
}
EOF
rm -rf "$FIX/.planning/soldier-logs"
( cd "$FIX" && PATH="$STUB_BIN:$PATH" GSD_MACHINES_JSON="$TMPD/machines.json" \
  DISPATCH_IDLE_TIMEOUT=0 node "$HERMES_CJS" workflow "$TMPD/cluster_local.json" --in "$FIX" >/dev/null 2>&1 )
if [[ $? -eq 0 ]] && assert_state_status "$FIX/workflow-state.json" "dispatch-localhost:success" \
   && ls "$FIX"/.planning/soldier-logs/phase-11-*-manifest.json >/dev/null 2>&1; then
  pass "machine routing: localhost → local dispatch success (workflow-state + manifest)"
else
  fail "machine routing localhost: $(cat "$FIX/workflow-state.json" 2>/dev/null)"
fi

# 5b. machine=oracle-mcp-tunnel (type ssh) → dry-run scaffold, no real execution
cat > "$TMPD/cluster_ssh.json" <<'EOF'
{
  "name": "cluster-ssh",
  "steps": [ { "id": "dispatch-ssh", "action": "dispatch", "phase": 11, "machine": "oracle-mcp-tunnel" } ]
}
EOF
rm -rf "$FIX/.planning/soldier-logs"
( cd "$FIX" && GSD_MACHINES_JSON="$TMPD/machines.json" \
  node "$HERMES_CJS" workflow "$TMPD/cluster_ssh.json" --in "$FIX" >/dev/null 2>&1 )
if [[ $? -eq 0 ]] && assert_state_status "$FIX/workflow-state.json" "dispatch-ssh:dry-run" \
   && [[ ! -e "$FIX/.planning/soldier-logs" ]]; then
  pass "machine routing: ssh machine → dry-run scaffold recorded (no live execution)"
else
  fail "machine routing ssh: $(cat "$FIX/workflow-state.json" 2>/dev/null)"
fi

# 5c. no machine field → default localhost (backwards compat)
cat > "$TMPD/cluster_default.json" <<'EOF'
{
  "name": "cluster-default",
  "steps": [ { "id": "dispatch-default", "action": "dispatch", "phase": 11 } ]
}
EOF
rm -rf "$FIX/.planning/soldier-logs"
( cd "$FIX" && PATH="$STUB_BIN:$PATH" GSD_MACHINES_JSON="$TMPD/machines.json" \
  DISPATCH_IDLE_TIMEOUT=0 node "$HERMES_CJS" workflow "$TMPD/cluster_default.json" --in "$FIX" >/dev/null 2>&1 )
if [[ $? -eq 0 ]] && assert_state_status "$FIX/workflow-state.json" "dispatch-default:success"; then
  pass "machine routing: no machine field → default localhost dispatch"
else
  fail "machine routing default: $(cat "$FIX/workflow-state.json" 2>/dev/null)"
fi

# ---------- 6. runtime env passthrough (RUNTIME=hermes reaches gsd-dispatch.sh) ----------
rm -rf "$FIX/.planning/soldier-logs"
( cd "$FIX" && PATH="$STUB_BIN:$PATH" GSD_MACHINES_JSON="$TMPD/machines.json" \
  DISPATCH_IDLE_TIMEOUT=0 node "$HERMES_CJS" workflow "$TMPD/cluster_local.json" --in "$FIX" >/dev/null 2>&1 )
RUNTIME_MANIFEST="$(ls -t "$FIX"/.planning/soldier-logs/phase-11-*-manifest.json 2>/dev/null | head -1)"
if [[ -n "$RUNTIME_MANIFEST" ]] && grep -q '"runtime": "hermes"' "$RUNTIME_MANIFEST"; then
  pass "runtime env passthrough: engine dispatch step runs gsd-dispatch.sh with RUNTIME=hermes"
else
  fail "runtime env passthrough: manifest=$RUNTIME_MANIFEST"
fi

echo ""
echo "── 結果: $PASS_COUNT PASS / $FAIL_COUNT FAIL ──────────────"
if [[ $FAIL_COUNT -gt 0 ]]; then
  exit 1
fi
exit 0