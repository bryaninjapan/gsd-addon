#!/usr/bin/env bash
#
# gsd-dispatch-finalize.sh — 把派工的 manifest + logs + SUMMARY 彙整成結構化 event YAML
#
# 這是方案 B(手動 finalize)的本地一半:讀取 TARGET_DIR/.planning/soldier-logs/ 底下
# 最接近的「未 finalize」manifest,合併 debug log 的 session id 與 SUMMARY.md 的狀態,
# 推斷 final_status,輸出 Golden-Path 映射的 event YAML。
#
# 用法:
#   gsd-dispatch-finalize [--project <dir>] [--status auto|success|failed|interrupted] [--dry-run]
#
#   --project <dir>  目標專案(預設:TARGET_DIR > RUNTIME_DIR > git root > pwd,與 gsd-dispatch.sh 同順位)
#   --status <v>     final_status 覆寫:auto(預設,自動推斷) | success | failed | interrupted
#   --dry-run        只把 event YAML 印到 stdout,不做任何寫入(零副作用)
#
# 非 --dry-run(預設)會:
#   1. mkdir -p <TARGET_DIR>/.planning/dispatch-logs/
#   2. 寫出 phase-<PHASE>-<LOG_TS>.yaml
#   3. 把 manifest 標記 "finalized": true
#
# 事件 YAML 一律用 python3 產生(避免手刻 YAML 引號問題);PyYAML 不可用時退化成
# JSON(JSON 是合法的 YAML 1.2)。不做中央 repo 推送(Phase 11),不做容錯(Phase 10)。
#
set -euo pipefail

usage() {
  cat <<'EOF'
用法: gsd-dispatch-finalize [--project <dir>] [--status auto|success|failed|interrupted] [--dry-run]

  --project <dir>  目標專案(預設:TARGET_DIR > RUNTIME_DIR > git root > pwd)
  --status <v>     final_status 覆寫:auto(預設) | success | failed | interrupted
  --dry-run        只印 event YAML 到 stdout,零副作用
EOF
}

PROJECT=""
STATUS="auto"
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --project) PROJECT="${2:-}"; shift 2 ;;
    --status) STATUS="${2:-}"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "✗ 未知參數: $1" >&2; usage; exit 1 ;;
  esac
done

# ---- 專案解析(與 gsd-dispatch.sh:188-189 相同順位:TARGET_DIR > RUNTIME_DIR > git root > pwd) ----
_RUNTIME_ROOT="${RUNTIME_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
TARGET_DIR="${PROJECT:-${TARGET_DIR:-$_RUNTIME_ROOT}}"
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"

case "$STATUS" in
  auto|success|failed|interrupted) ;;
  *) echo "✗ --status 必須是 auto|success|failed|interrupted,得到: $STATUS" >&2; exit 1 ;;
esac

# ---- 委派給 python3:選 manifest、彙整、輸出 YAML、寫入 + stamp ----
# 傳路徑/旗標走 env;python 負責 JSON/YAML 的正確引號處理(W5、Pitfall 9)。
# 加入 flock 防護確保並發 finalize 不會競態 (Phase 10-MEDIUM: finalize race)
PROJECT="$TARGET_DIR" LOG_DIR="$LOG_DIR" STATUS="$STATUS" DRY_RUN="$DRY_RUN" python3 - <<'PY'
import json
import os
import fcntl
import glob
import re
import sys
from datetime import datetime
import glob

project = os.environ["PROJECT"]
log_dir = os.environ["LOG_DIR"]
status_override = os.environ["STATUS"]
dry_run = os.environ["DRY_RUN"] == "1"

# PyYAML 是第三方依賴(W5):不可用時退化成 JSON(合法 YAML 1.2,避開 Pitfall 9)
try:
    import yaml
except ImportError:
    yaml = None

def reljoin(base, p):
    return p if os.path.isabs(p) else os.path.join(base, p)

# 1. 找「最接近的未 finalize」manifest(W5:掃到第一個 finalized:false 為止,
#    不用 mtime——retry wrapper 的 -mmin -15 會排除舊的中斷派工)
# NOTE: Known issue — concurrent finalize can race on same manifest (Phase 10-REVIEW MEDIUM).
#   Workaround: E2E/retry path serializes finalize via sleep/retry. Future: consider flock.
candidates = sorted(glob.glob(os.path.join(log_dir, "phase-*-manifest.json")), reverse=True)
manifest_path = None
manifest = None
for path in candidates:
    try:
        with open(path) as f:
            m = json.load(f)
    except Exception:
        continue
    if not m.get("finalized", False):
        manifest_path = path
        manifest = m
        # Acquire flock on manifest to prevent concurrent finalize race
        try:
            lock_file = open(path, 'r')
            fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
            # Locked successfully; re-read to ensure no race
            lock_file.seek(0)
            manifest = json.load(lock_file)
            if manifest.get("finalized", False):
                # Another process finalized this between our check and lock; try next
                fcntl.flock(lock_file.fileno(), fcntl.LOCK_UN)
                lock_file.close()
                continue
            # Hold lock through the rest of finalize
        except (IOError, OSError):
            # Another process has the lock; try next manifest
            continue
        break

if manifest is None:
    avail = ", ".join(os.path.basename(p) for p in candidates)
    sys.stderr.write("✗ 沒有找到未 finalize 的 manifest: %s Tip: run 'gsd-dispatch-debug mode_pending' to see pending dispatches.\n" % log_dir)
    if avail:
        sys.stderr.write("  現有 manifest: %s\n" % avail)
    sys.exit(1)

# 2. 從 debug_log 擷取 session id(manifest 已存 end 段時直接沿用)
#    Phase 17:runtime=hermes 時優先讀 runtime_session_id(真實 hermes session,
#    opencode_session_id 對 hermes 是 sentinel ses_unknown-...);opencode 回退到
#    opencode_session_id(行為不變)。
runtime = manifest.get("runtime", "opencode")
session_id = (
    manifest.get("runtime_session_id") or
    manifest.get("opencode_session_id") or
    ""
)
debug_log_rel = manifest.get("debug_log", "")
if debug_log_rel:
    dp = reljoin(project, debug_log_rel)
    if os.path.isfile(dp):
        try:
            with open(dp, errors="replace") as f:
                dc = f.read()
            m1 = re.search(r"message=created id=ses_[A-Za-z0-9_]+", dc)
            m2 = re.search(r"session\.id=ses_[A-Za-z0-9_]+", dc)
            if not session_id and m1:
                session_id = m1.group(0).split("id=")[-1]
            elif not session_id and m2:
                session_id = m2.group(0).split("id=")[-1]
        except Exception:
            pass

# 3. 讀 SUMMARY.md 內容與狀態(W2:檢查 file content 而非路徑字串)
summary_md = manifest.get("summary_md", "")
summary_content = ""
summary_mtime = manifest.get("timestamp_end")
if summary_md:
    sp = reljoin(project, summary_md)
    if os.path.isfile(sp):
        try:
            with open(sp, errors="replace") as f:
                summary_content = f.read()
            summary_mtime = datetime.utcfromtimestamp(os.path.getmtime(sp)).strftime("%Y-%m-%dT%H:%M:%SZ")
        except Exception:
            pass

# 4. 推斷 final_status(auto)或採用 --status 覆寫
has_end = "timestamp_end" in manifest
exit_code = manifest.get("exit_code")
if status_override != "auto":
    inferred = status_override
elif not has_end:
    inferred = "interrupted"
elif exit_code == 125 or exit_code == 124:
    inferred = "failed"
elif exit_code == 0 and summary_content:
    inferred = "success"
elif exit_code == 0:
    inferred = "success"
else:
    inferred = "failed"

# 5. 組 events(只有真正發生的事件,不放空欄位)
mode = manifest.get("mode", "")
stage_map = {
    "research": "1-research", "plan": "2-plan", "check": "3-check",
    "revise": "4-revise", "execute": "5-execute", "code-review": "6-code-review",
    "code-fixer": "6.5-code-fixer",
    "verify": "7-verify", "pattern-map": "companion",
}
stage = stage_map.get(mode, "")

events = []
ts_start = manifest.get("timestamp_start")
ts_end = manifest.get("timestamp_end")
if ts_start:
    events.append({"timestamp": ts_start, "type": "dispatch_start", "mode": mode})
    if stage:
        events.append({"timestamp": ts_start, "type": "golden_path_stage_start", "stage": stage})

# decision_point(Phase 9 為 best-effort):由 SUMMARY.md 的 Status / Blocking Issues 推得
sm = re.search(r"\*\*?Status:\*?\s*(\S+)", summary_content)
summary_status = sm.group(1).upper() if sm else ""
checkpoint_detected = False
if summary_status == "BLOCKED" or "Blocking Issues" in summary_content:
    events.append({"timestamp": summary_mtime, "type": "decision_point",
                   "decision_type": "open_question", "playbook_applies": "1-execute-recovery"})
    checkpoint_detected = True
elif summary_status == "CHECKPOINT":
    events.append({"timestamp": summary_mtime, "type": "decision_point",
                   "decision_type": "checkpoint", "playbook_applies": "2-code-review-recovery"})
    checkpoint_detected = True

if exit_code not in (0, None) and not checkpoint_detected:
    if exit_code == 125:
        error_type = "idle_timeout"
    elif exit_code == 124:
        error_type = "hard_timeout"
    else:
        error_type = "exit_%s" % exit_code
    events.append({"timestamp": ts_end, "type": "error_detected",
                   "error_type": error_type, "playbook_applies": "4-dispatch-failure-diagnosis"})

if ts_end:
    events.append({"timestamp": ts_end, "type": "dispatch_end", "final_status": inferred})

# 6. 組 dispatch header + artifacts
dispatch_obj = {
    "dispatch": {
        "id": manifest.get("dispatch_id"),
        "runtime": runtime,
        "opencode_session_id": session_id,
        "project": manifest.get("project"),
        "phase": manifest.get("phase"),
        "mode": mode,
        "model": manifest.get("model"),
        "timestamp_start": ts_start,
        "timestamp_end": ts_end,
        "duration_seconds": manifest.get("duration_seconds"),
        "exit_code": exit_code,
        "final_status": inferred,
    },
    "events": events,
    "artifacts": {
        "manifest": os.path.relpath(manifest_path, project),
        "phase_log": manifest.get("soldier_log", ""),
        "debug_log": debug_log_rel,
        "summary_md": summary_md,
    },
}

if yaml is not None:
    text = yaml.dump(dispatch_obj, default_flow_style=False, sort_keys=False)
else:
    text = json.dumps(dispatch_obj, indent=2)

if dry_run:
    sys.stdout.write(text)
    sys.exit(0)

# 7. 預設(非 --dry-run):寫入 dispatch-logs/ + stamp manifest finalized:true
dispatch_id = manifest.get("dispatch_id", "")
phase, _sep, logts = dispatch_id.partition("-")
out_dir = os.path.join(project, ".planning", "dispatch-logs")
os.makedirs(out_dir, exist_ok=True)
out_path = os.path.join(out_dir, "phase-%s-%s.yaml" % (phase, logts))
with open(out_path, "w") as f:
    f.write(text)

manifest["finalized"] = True
tmp = manifest_path + ".tmp"
with open(tmp, "w") as f:
    json.dump(manifest, f, indent=2)
os.rename(tmp, manifest_path)

sys.stderr.write("✓ 已寫入 %s (manifest 標記 finalized:true)\n" % os.path.relpath(out_path, project))
sys.exit(0)
PY
