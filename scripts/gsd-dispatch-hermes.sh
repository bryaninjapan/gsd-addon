#!/usr/bin/env bash
#
# gsd-dispatch-hermes.sh — 軍師士兵派工腳本(Hermes runtime 專用,Phase 18)
#
# 純 bash,直接呼叫 `hermes chat`,不經 Node.js 適配層。Phase 18 拆分決策(D3):
# OpenCode 與 Hermes 行為模型不同(idle watcher、session ID、model 讀取),強行
# 共用一腳本是 Phase 17 bug 根源,故各自獨立、自給自足(接受重複邏輯)。
#
# 用法(MODE 必須顯式指定): MODE=plan|execute|check|... ./gsd-dispatch-hermes.sh <phase> [model]
# 環境變數: MODE / MODEL / VARIANT(high|max|minimal) / TARGET_DIR / RUNTIME_DIR / DISPATCH_DRY_RUN
#
# 與 opencode 版差異:無 idle watcher/heartbeat(hermes --quiet 不寫 stdout);
# 無獨立 debug log(hermes debug 在 ~/.hermes/logs/agent.log);model 讀 ~/.hermes/config.yaml;
# manifest 多 runtime + runtime_session_id;exit code 轉發 hermes 原值(124/125 不適用)。
#
set -euo pipefail

# ---- 參數 ----
POSITIONAL=()
for arg in "$@"; do
  if [[ "$arg" == "--dry-run" ]]; then DISPATCH_DRY_RUN=1; else POSITIONAL+=("$arg"); fi
done
PHASE="${POSITIONAL[0]:-}"
CLI_MODEL="${POSITIONAL[1]:-}"

show_usage() {
  echo "用法: MODE=<mode> $0 <phase> [model]"
  echo "  MODE=plan $0 18 | MODE=execute $0 18 | MODE=check $0 18 | MODE=verify $0 18"
  echo "Hermes runtime: 無 idle watcher/Node;model 從 ~/.hermes/config.yaml 讀取"
}
if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then show_usage; exit 0; fi
if [[ "${1:-}" == --* ]]; then
  echo "✗ FAIL: 不接受旗標作為第一個參數: $1 (gsd-dispatch-hermes <phase> [model])"
  exit 1
fi
if [[ -z "$PHASE" ]]; then show_usage; exit 1; fi
if [[ ! "$PHASE" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
  echo "✗ FAIL: PHASE 必須是數字 (例: 18、18.1),得到: $PHASE"
  exit 1
fi

# ---- 環境驗證 ----
if ! command -v hermes >/dev/null 2>&1; then
  echo "✗ hermes CLI 未安裝 (HINT: https://hermes-agent.nousresearch.com;CLI 位於 ~/.local/bin/hermes)"
  exit 127
fi
HERMES_CONFIG="$HOME/.hermes/config.yaml"
[[ -f "$HERMES_CONFIG" ]] || echo "⚠️  找不到 $HERMES_CONFIG,使用預設 model agnes-2.5-flash" >&2

# ---- Model:CLI > ENV > ~/.hermes/config.yaml > 預設 ----
read_hermes_config_model() {
  [[ -f "$HERMES_CONFIG" ]] || return 0
  python3 -c "
import re
with open('$HERMES_CONFIG') as f:
    m = re.search(r'^\s*default:\s*(\S+)', f.read(), re.MULTILINE)
    if m: print(m.group(1))
" 2>/dev/null || true
}
if [[ -n "$CLI_MODEL" ]]; then MODEL="$CLI_MODEL"
elif [[ -n "${MODEL:-}" ]]; then MODEL="$MODEL"
elif [[ -n "$(read_hermes_config_model)" ]]; then MODEL="$(read_hermes_config_model)"
else MODEL="agnes-2.5-flash"; fi

VARIANT="${VARIANT:-high}"
case "$VARIANT" in high|max|minimal) ;; *) echo "✗ VARIANT 必須是 high、max 或 minimal,得到: $VARIANT"; exit 1;; esac
case "$VARIANT" in minimal) REASONING="low" ;; high) REASONING="medium" ;; max) REASONING="max" ;; esac

# ---- MODE:實際派工必須顯式指定;DRY-RUN 允許默認 execute ----
MODE="${MODE:-}"
DISPATCH_DRY_RUN="${DISPATCH_DRY_RUN:-}"
if [[ -z "$DISPATCH_DRY_RUN" ]] && [[ -z "$MODE" ]]; then
  echo "✗ FAIL: MODE 環境變數未設置(必須顯式指定)"
  echo "可用的 MODE: research | plan | check | revise | execute | code-review | verify | pattern-map"
  exit 1
fi
MODE="${MODE:-execute}"
case "$MODE" in
  research|plan|check|revise|execute|code-review|verify|pattern-map) ;;
  *) echo "✗ MODE 必須是 research|plan|check|revise|execute|code-review|verify|pattern-map,得到: $MODE"; exit 1 ;;
esac

# ---- 專案 / 路徑解析 ----
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="${TARGET_DIR:-${RUNTIME_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}}"
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
LOG_TS="$(date +%Y%m%d-%H%M%S)-$$"
LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}.log"
MANIFEST_PATH="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-manifest.json"
PROMPTS_DIR="${PROJECT_DIR}/prompts"
TODAY="$(date +%Y-%m-%d)"
DISPATCH_DEPTH="${DISPATCH_DEPTH:-standard}"
DISPATCH_ITERATION="${DISPATCH_ITERATION:-1}"
DISPATCH_MAX_ITERATIONS="${DISPATCH_MAX_ITERATIONS:-3}"
CONFIG_BLOCK="mode: ${MODE}
model: ${MODEL}
variant: ${VARIANT}
depth: ${DISPATCH_DEPTH}
iteration: ${DISPATCH_ITERATION}
max_iterations: ${DISPATCH_MAX_ITERATIONS}
today: ${TODAY}"

PROMPT_TEMPLATE="${PROMPTS_DIR}/${MODE}.md"
if [[ ! -f "$PROMPT_TEMPLATE" ]]; then
  echo "✗ 找不到 prompt 範本: $PROMPT_TEMPLATE"
  exit 1
fi

# ---- 從 TARGET_DIR/.planning/ROADMAP.md 擷取 phase 段落 ----
extract_phase_section() {
  local roadmap="${TARGET_DIR}/.planning/ROADMAP.md"
  [[ -f "$roadmap" ]] || { echo "(找不到 ${roadmap})"; return; }
  awk -v phase="$PHASE" '
    BEGIN { found=0 }
    $0 ~ "^##+ Phase " phase "[:.]" { found=1; print; next }
    found && /^##+ Phase / { exit }
    found { print }
  ' "$roadmap"
}

# ---- prompts/<mode>.md 範本 + 變數代換(用 python3 避免 sed 特殊字元問題) ----
build_prompt() {
  TPL="$1" PHASE="$2" TARGET_DIR="$3" TODAY="$4" PHASE_SECTION="$5" \
  DEPTH="${DISPATCH_DEPTH}" ITERATION="${DISPATCH_ITERATION}" \
  MAX_ITERATIONS="${DISPATCH_MAX_ITERATIONS}" CONFIG_BLOCK="${CONFIG_BLOCK}" \
    python3 -c '
import os
with open(os.environ["TPL"], "r") as f: text = f.read()
phase = os.environ["PHASE"]
padded = f"{int(phase):02d}" if phase.isdigit() else phase
mapping = {
    "PHASE": padded,
    "TARGET_DIR": os.environ["TARGET_DIR"],
    "TODAY": os.environ["TODAY"],
    "PHASE_SECTION": os.environ["PHASE_SECTION"],
    "DEPTH": os.environ["DEPTH"],
    "ITERATION": os.environ["ITERATION"],
    "MAX_ITERATIONS": os.environ["MAX_ITERATIONS"],
    "CONFIG": os.environ["CONFIG_BLOCK"],
}
for k, v in mapping.items():
    text = text.replace("{{"+k+"}}", v)
print(text)
'
}

# ---- 派工中央審計 manifest(Phase 9 schema + Phase 17 runtime 欄位)----
write_manifest_start() {
  local git_before
  if git_before="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then git_before="$(printf '%s' "$git_before")"; else git_before="no-git"; fi
  if ! TARGET_DIR="$TARGET_DIR" PHASE="$PHASE" LOG_TS="$LOG_TS" MODE="$MODE" MODEL="$MODEL" \
       VARIANT="${VARIANT:-}" LOG_FILE="$LOG_FILE" GIT_BEFORE="$git_before" \
       MANIFEST_PATH="$MANIFEST_PATH" python3 -c '
import json, os
from datetime import datetime
tgt = os.environ["TARGET_DIR"]
manifest = {
    "dispatch_id": "%s-%s" % (os.environ["PHASE"], os.environ["LOG_TS"]),
    "project": tgt, "phase": os.environ["PHASE"], "mode": os.environ["MODE"],
    "model": os.environ["MODEL"], "variant": os.environ.get("VARIANT", ""),
    "runtime": "hermes",
    "timestamp_start": datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
    "soldier_log": os.path.relpath(os.environ["LOG_FILE"], tgt),
    "debug_log": "", "git_before": os.environ["GIT_BEFORE"],
    "status": "in_progress", "finalized": False,
}
mp = os.environ["MANIFEST_PATH"]
tmp = mp + ".tmp"
with open(tmp, "w") as f: json.dump(manifest, f, indent=2)
os.rename(tmp, mp)
'; then
    echo "⚠️  警告: 無法寫入 manifest start 段 ($MANIFEST_PATH)" >&2
  fi
}

write_manifest_end() {
  local mpath="${1:-$MANIFEST_PATH}" git_after
  if git_after="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then git_after="$(printf '%s' "$git_after")"; else git_after="no-git"; fi
  if ! MANIFEST_PATH="$mpath" EXIT_CODE="$DISPATCH_RC" SESSION_ID="${SESSION_ID:-}" \
       GIT_AFTER="$git_after" SUMMARY_MD="${SUMMARY:-}" python3 -c '
import json, os
from datetime import datetime
mp = os.environ["MANIFEST_PATH"]
with open(mp) as f: m = json.load(f)
start = m.get("timestamp_start")
duration = None
if start:
    try:
        t0 = datetime.strptime(start, "%Y-%m-%dT%H:%M:%SZ")
        duration = int((datetime.utcnow() - t0).total_seconds())
    except Exception: duration = None
m["timestamp_end"] = datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")
if duration is not None: m["duration_seconds"] = duration
m["exit_code"] = int(os.environ["EXIT_CODE"])
m["runtime_session_id"] = os.environ["SESSION_ID"]
m["git_after"] = os.environ["GIT_AFTER"]
m["summary_md"] = os.environ["SUMMARY_MD"]
m["status"] = "completed" if int(os.environ["EXIT_CODE"]) == 0 else "failed"
m["finalized"] = False
tmp = mp + ".tmp"
with open(tmp, "w") as f: json.dump(m, f, indent=2)
os.rename(tmp, mp)
'; then
    echo "⚠️  警告: 無法寫入 manifest end 段 ($mpath)" >&2
  fi
}

# ---- 派工前檢查 ----
if [[ ! -d "$TARGET_DIR" ]]; then echo "✗ FAIL: TARGET_DIR not found: $TARGET_DIR"; exit 1; fi
if ! git -C "$TARGET_DIR" rev-parse --git-dir >/dev/null 2>&1; then echo "⚠️  Warning: TARGET_DIR 不是 git 倉庫: $TARGET_DIR" >&2; fi
if [[ ! -f "$TARGET_DIR/.planning/ROADMAP.md" ]]; then
  echo "✗ FAIL: 找不到 GSD 專案 (缺少 .planning/ROADMAP.md): $TARGET_DIR"; exit 1
fi
PHASE_SECTION="$(extract_phase_section)"
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  AVAILABLE="$(grep -oE '^##+ Phase [0-9]+(\.[0-9]+)?' "$TARGET_DIR/.planning/ROADMAP.md" | grep -oE '[0-9]+(\.[0-9]+)?' | sort -u | tr '\n' ' ')"
  echo "✗ FAIL: Phase $PHASE 不在 ROADMAP 中: $TARGET_DIR/.planning/ROADMAP.md (可用: $AVAILABLE)"
  exit 1
fi

# ---- DISPATCH_DRY_RUN:解析驗證模式(不建目錄、不派工) ----
if [[ -n "${DISPATCH_DRY_RUN:-}" ]]; then
  DRY_PROMPT="$(build_prompt "$PROMPT_TEMPLATE" "$PHASE" "$TARGET_DIR" "$TODAY" "$PHASE_SECTION")"
  echo "DRY_RUN: RUNTIME=hermes"
  echo "DRY_RUN: TARGET_DIR=$TARGET_DIR"
  echo "DRY_RUN: LOG_FILE=$LOG_FILE"
  echo "DRY_RUN: LOG_TS=$LOG_TS"
  echo "DRY_RUN: PHASE=$PHASE MODE=$MODE MODEL=$MODEL VARIANT=$VARIANT REASONING=$REASONING"
  echo "DRY_RUN: DEPTH=$DISPATCH_DEPTH ITERATION=$DISPATCH_ITERATION MAX_ITERATIONS=$DISPATCH_MAX_ITERATIONS"
  echo "DRY_RUN: CONFIG_BLOCK_LINES=$(printf '%s\n' "$CONFIG_BLOCK" | grep -c '')"
  echo "DRY_RUN: PHASE_SECTION_LINES=$(printf '%s\n' "$PHASE_SECTION" | grep -c '')"
  echo "DRY_RUN: PROMPT_TEMPLATE=$PROMPT_TEMPLATE"
  echo "DRY_RUN: PROMPT_LINES=$(printf '%s\n' "$DRY_PROMPT" | grep -c '')"
  echo "DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=$(printf '%s\n' "$DRY_PROMPT" | grep -c '{{' || true)"
  exit 0
fi

# ---- 派工前置 ----
mkdir -p "$LOG_DIR"
write_manifest_start
if GIT_BEFORE="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then GIT_BEFORE="$(printf '%s' "$GIT_BEFORE")"; else GIT_BEFORE="no-git"; fi

echo "════════════════════════════════════════════════════════"
echo "  軍師士兵派工(Hermes)— Phase ${PHASE}"
echo "  士兵模型 : ${MODEL}${VARIANT:+  (effort: ${VARIANT})}"
echo "  目標專案 : ${TARGET_DIR}   起始提交 : ${GIT_BEFORE:0:8}"
echo "  日誌落地 : ${LOG_FILE}"
echo "────────────────────────────────────────────────────────"
echo "  士兵執行中…(hermes 完成後整段寫入 log)"
echo "════════════════════════════════════════════════════════"

# ---- 派工:直接呼叫 hermes chat(純 bash,不經 Node.js)----
FULL_PROMPT="$(build_prompt "$PROMPT_TEMPLATE" "$PHASE" "$TARGET_DIR" "$TODAY" "$PHASE_SECTION")"
PROMPT_FILE="$(mktemp "${TMPDIR:-/tmp}/gsd-hermes-prompt.XXXXXX")"
trap 'rm -f "$PROMPT_FILE"' EXIT
printf '%s\n' "$FULL_PROMPT" > "$PROMPT_FILE"

DISPATCH_RC=0
run_soldier_hermes() {
  # --query-file 避免 argv escaping;--oneshot/--quiet/--source tool 避免 TTY spinner;
  # --yolo 避免 approval 卡住;--run-budget 對應硬性 timeout 語意。
  RESULT="$(
    cd "$TARGET_DIR" && hermes chat \
      --query-file "$PROMPT_FILE" -m "$MODEL" --in "$TARGET_DIR" \
      --oneshot --quiet --source tool --yolo --run-budget 3600 --reasoning "$REASONING" \
      2>&1
  )" || DISPATCH_RC=$?
  # ANSI 清理 + 寫 soldier log(格式同 opencode)
  printf '%s\n' "$RESULT" | sed -E 's/\x1b\[[0-9;]*m//g; s/\x1b\[[0-9;]*[A-Za-z]//g' > "$LOG_FILE"
}
run_soldier_hermes

# ---- Session ID:方法 1 RESULT grep,方法 2 agent.log fallback ----
SESSION_ID="$(printf '%s\n' "$RESULT" | grep -m1 -oE 'session_id: [A-Za-z0-9_-]+' | sed 's/.*: //' || true)"
if [[ -z "$SESSION_ID" ]]; then
  SESSION_ID="$(printf '%s\n' "$RESULT" | grep -m1 -oE 'Session: +[A-Za-z0-9_-]+' | sed 's/.*: //' || true)"
fi
if [[ -z "$SESSION_ID" ]]; then
  SESSION_ID="$(grep "agent.turn_context" "$HOME/.hermes/logs/agent.log" 2>/dev/null \
    | grep "platform=cli" | tail -1 | grep -o 'session=[A-Za-z0-9_-]*' | cut -d= -f2)"
fi
SESSION_ID="${SESSION_ID:-ses_unknown-$(date +%s)}"

[[ $DISPATCH_RC -ne 0 ]] && echo "✗ hermes chat exited with code $DISPATCH_RC" >&2

# ---- Liveness 檢查:log 檔大小 ----
LOG_SIZE=$(wc -c < "$LOG_FILE" 2>/dev/null || echo 0)
if [[ $LOG_SIZE -eq 0 ]]; then
  echo "✗ FAIL: log 檔 0 bytes — 士兵執行失敗或 process 被殺"
  echo "  檔案: $LOG_FILE"
  write_manifest_end
  exit 1
fi
echo "✓ log 檔大小: $LOG_SIZE bytes"

# ---- 軍師驗收材料 ----
echo ""
echo "── git diff --stat(軍師看改了什麼)──────────────────────"
git -C "$TARGET_DIR" diff --stat --ignore-all-space "${GIT_BEFORE}" HEAD 2>/dev/null || echo "（git diff 逾時或失敗）"
echo "── 新增的提交 ───────────────────────────────────────────"
git -C "$TARGET_DIR" log --oneline "${GIT_BEFORE}..HEAD" 2>/dev/null || echo "（無新提交,或士兵未自動 commit）"

echo ""
OUT_GLOB="*-SUMMARY.md"
[[ "$MODE" == "plan" ]] && OUT_GLOB="*-PLAN.md"
[[ "$MODE" == "check" ]] && OUT_GLOB="*-PLAN-CHECK*.md"
[[ "$MODE" == "verify" ]] && OUT_GLOB="*-VERIFICATION.md"
[[ "$MODE" == "research" ]] && OUT_GLOB="*-RESEARCH.md"
[[ "$MODE" == "code-review" ]] && OUT_GLOB="*-REVIEW*.md"
[[ "$MODE" == "pattern-map" ]] && OUT_GLOB="*-PATTERNS.md"
OUT_FILE="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name "$OUT_GLOB" 2>/dev/null | sort | head -1)"
echo "── 士兵產出: ${OUT_FILE:-（未找到 ${OUT_GLOB},請查 log: ${LOG_FILE}）}"

# ---- Telegram alert(Phase 17 遺產保留;best-effort)----
if [[ $DISPATCH_RC -eq 0 ]]; then
  hermes send --to telegram "✓ [hermes] Phase ${PHASE} ${MODE} 完成 (session ${SESSION_ID})" >/dev/null 2>&1 || true
else
  hermes send --to telegram "✗ [hermes] Phase ${PHASE} ${MODE} 失敗 (exit ${DISPATCH_RC})" >/dev/null 2>&1 || true
fi

# ---- 寫 manifest end 段後回傳派工結果 ----
write_manifest_end
exit "$DISPATCH_RC"