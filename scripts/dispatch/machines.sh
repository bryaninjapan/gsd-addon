#!/usr/bin/env bash
# machines.sh — machines.json 機器表驗證工具 (Phase 17-03 Task 1)
#
# 用法:
#   machines.sh validate [<path>] [--list]
#     validate  檢查 JSON 格式 + 所有 ssh 類型 machine 的 ssh_key 存在 + readable
#     --list    列出機器表(標記 hermes_installed / ssh_key_valid 狀態)
#
# 預設路徑: ~/.config/gsd-addon/machines.json(唯一全局位置,W10 修正)
set -euo pipefail

MACHINES_JSON="${MACHINES_JSON:-$HOME/.config/gsd-addon/machines.json}"
ACTION="validate"
LIST=0
PATH_ARG=""

for a in "$@"; do
  case "$a" in
    --list) LIST=1 ;;
    validate) ACTION="validate" ;;
    *) PATH_ARG="$a" ;;
  esac
done
if [[ -n "$PATH_ARG" ]]; then
  MACHINES_JSON="$PATH_ARG"
fi

if [[ ! -f "$MACHINES_JSON" ]]; then
  echo "✗ machines.json 不存在: $MACHINES_JSON"
  echo "HINT: 建立 $MACHINES_JSON(見 dispatch/MACHINES-GUIDE.md;或設定 MACHINES_JSON 指向其他路徑)"
  exit 1
fi

MACHINES_JSON="$MACHINES_JSON" LIST="$LIST" python3 <<'EOPYTHON'
import json
import os
import sys

mp = os.environ["MACHINES_JSON"]
try:
    with open(mp) as f:
        data = json.load(f)
except Exception as e:
    print("✗ machines.json JSON 格式無效: %s" % e, file=sys.stderr)
    sys.exit(1)

machines = data.get("machines", {})
if not machines:
    print("✗ machines.json 缺少 machines 欄位", file=sys.stderr)
    sys.exit(1)

ok = True
for name, spec in machines.items():
    mtype = spec.get("type", "local")
    key = spec.get("ssh_key")
    expanded = os.path.expanduser(key) if key and key != "null" else None
    key_valid = False
    if mtype == "ssh":
        if not expanded:
            print("✗ machine '%s': ssh 類型必須提供 ssh_key" % name, file=sys.stderr)
            ok = False
            continue
        if not os.path.isfile(expanded):
            print("✗ machine '%s': ssh_key 不存在: %s" % (name, expanded), file=sys.stderr)
            ok = False
        else:
            key_valid = True
            try:
                os.chmod(expanded, 0o600)
            except OSError as e:
                print("Warning: chmod %s failed: %s" % (expanded, e), file=sys.stderr)
    if os.environ.get("LIST") == "1":
        print("machine: %-20s type=%-6s hermes_installed=%-5s ssh_key_valid=%s" % (
            name, mtype, spec.get("hermes_installed", False), key_valid))

sys.exit(0 if ok else 1)
EOPYTHON