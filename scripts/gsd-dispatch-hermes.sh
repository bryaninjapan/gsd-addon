#!/usr/bin/env bash
#
# gsd-dispatch-hermes.sh — 軍師士兵派工(Hermes runtime 專用,Phase 18)
# 純 bash 直接呼叫 `hermes chat`(不經 Node.js)。差異:無 idle watcher/debug log,
# model 讀 ~/.hermes/config.yaml,manifest 帶 runtime+runtime_session_id,exit 轉發原值。
# 用法(MODE 必須顯式指定): MODE=plan|execute|... $0 <phase> [model]
set -euo pipefail

POSITIONAL=()
for arg in "$@"; do
  [[ "$arg" == "--dry-run" ]] && DISPATCH_DRY_RUN=1 || POSITIONAL+=("$arg")
done
PHASE="${POSITIONAL[0]:-}"
CLI_MODEL="${POSITIONAL[1]:-}"
show_usage() { echo "用法: MODE=<mode> $0 [--dry-run] <phase> [model]"; echo "  MODE=plan $0 18 | MODE=execute $0 18 | --dry-run $0 18"; }
[[ "${1:-}" == "-h" || "${1:-}" == "--help" ]] && { show_usage; exit 0; }
# MEDIUM 1 fix: exempt --dry-run from the "no flags in first position" guard (already stripped by loop above)
[[ "${1:-}" == --* && "${1:-}" != "--dry-run" ]] && { echo "✗ FAIL: 不接受旗標作為第一個參數: $1"; exit 1; }
[[ -z "$PHASE" ]] && { show_usage; exit 1; }
[[ "$PHASE" =~ ^[0-9]+(\.[0-9]+)?$ ]] || { echo "✗ FAIL: PHASE 必須是數字 (例: 18、18.1),得到: $PHASE"; exit 1; }
command -v hermes >/dev/null 2>&1 || { echo "✗ hermes CLI 未安裝 (HINT: https://hermes-agent.nousresearch.com)"; exit 127; }
HERMES_CONFIG="$HOME/.hermes/config.yaml"
[[ -f "$HERMES_CONFIG" ]] || echo "⚠️  找不到 $HERMES_CONFIG,使用預設 model agnes-2.5-flash" >&2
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
[[ "$VARIANT" =~ ^(high|max|minimal)$ ]] || { echo "✗ VARIANT 必須是 high、max 或 minimal,得到: $VARIANT"; exit 1; }
case "$VARIANT" in minimal) REASONING="low" ;; high) REASONING="medium" ;; max) REASONING="max" ;; esac
MODE="${MODE:-}"
DISPATCH_DRY_RUN="${DISPATCH_DRY_RUN:-}"
if [[ -z "$DISPATCH_DRY_RUN" ]] && [[ -z "$MODE" ]]; then
  echo "✗ FAIL: MODE 環境變數未設置(必須顯式指定)"
  echo "可用的 MODE: research | plan | check | revise | execute | code-review | code-fixer | verify | pattern-map"
  exit 1
fi
MODE="${MODE:-execute}"
[[ "$MODE" =~ ^(research|plan|check|revise|execute|code-review|code-fixer|verify|pattern-map)$ ]] || { echo "✗ MODE 無效: $MODE"; exit 1; }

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
[[ -f "$PROMPT_TEMPLATE" ]] || { echo "✗ 找不到 prompt 範本: $PROMPT_TEMPLATE"; exit 1; }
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

build_prompt() {
  TPL="$1" PHASE="$2" TARGET_DIR="$3" TODAY="$4" PHASE_SECTION="$5" \
  DEPTH="${DISPATCH_DEPTH}" ITERATION="${DISPATCH_ITERATION}" \
  MAX_ITERATIONS="${DISPATCH_MAX_ITERATIONS}" CONFIG_BLOCK="${CONFIG_BLOCK}" \
    python3 -c '
import os
with open(os.environ["TPL"], "r") as f: text = f.read()
phase = os.environ["PHASE"]
padded = f"{int(phase):02d}" if phase.isdigit() else phase
mapping = {"PHASE": padded, "TARGET_DIR": os.environ["TARGET_DIR"], "TODAY": os.environ["TODAY"],
           "PHASE_SECTION": os.environ["PHASE_SECTION"], "DEPTH": os.environ["DEPTH"],
           "ITERATION": os.environ["ITERATION"], "MAX_ITERATIONS": os.environ["MAX_ITERATIONS"],
           "CONFIG": os.environ["CONFIG_BLOCK"]}
for k, v in mapping.items():
    text = text.replace("{{"+k+"}}", v)
print(text)
'
}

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
    # Issue 5: hermes uses --run-budget 3600 (no idle watcher), so no timeout_hard/timeout_idle fields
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
[[ -d "$TARGET_DIR" ]] || { echo "✗ FAIL: TARGET_DIR not found: $TARGET_DIR"; exit 1; }
git -C "$TARGET_DIR" rev-parse --git-dir >/dev/null 2>&1 || echo "⚠️  Warning: TARGET_DIR 不是 git 倉庫: $TARGET_DIR" >&2
[[ -f "$TARGET_DIR/.planning/ROADMAP.md" ]] || { echo "✗ FAIL: 找不到 GSD 專案 (缺少 .planning/ROADMAP.md): $TARGET_DIR"; exit 1; }
PHASE_SECTION="$(extract_phase_section)"
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  AVAILABLE="$(grep -oE '^##+ Phase [0-9]+(\.[0-9]+)?' "$TARGET_DIR/.planning/ROADMAP.md" | grep -oE '[0-9]+(\.[0-9]+)?' | sort -u | tr '\n' ' ')"
  echo "✗ FAIL: Phase $PHASE 不在 ROADMAP 中: $TARGET_DIR/.planning/ROADMAP.md (可用: $AVAILABLE)"
  exit 1
fi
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

mkdir -p "$LOG_DIR"
write_manifest_start
if GIT_BEFORE="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then GIT_BEFORE="$(printf '%s' "$GIT_BEFORE")"; else GIT_BEFORE="no-git"; fi
echo "════════════════════════════════════════════════════════"
echo "  軍師士兵派工(Hermes)— Phase ${PHASE}"
echo "  士兵模型 : ${MODEL}${VARIANT:+  (effort: ${VARIANT})}"
echo "  目標專案 : ${TARGET_DIR}   起始提交 : ${GIT_BEFORE:0:8}"
echo "  日誌落地 : ${LOG_FILE}"
echo "  士兵執行中…(hermes 完成後整段寫入 log)"
echo "════════════════════════════════════════════════════════"

FULL_PROMPT="$(build_prompt "$PROMPT_TEMPLATE" "$PHASE" "$TARGET_DIR" "$TODAY" "$PHASE_SECTION")"
PROMPT_FILE="$(mktemp "${TMPDIR:-/tmp}/gsd-hermes-prompt.XXXXXX")"
trap 'rm -f "$PROMPT_FILE"' EXIT
printf '%s\n' "$FULL_PROMPT" > "$PROMPT_FILE"

DISPATCH_RC=0
run_soldier_hermes() {
  # --query-file 避免 argv escaping;--oneshot/--quiet/--source tool 避免 TTY spinner;
  # --yolo 避免 approval 卡住;--run-budget 對應硬性 timeout 語意。
  RESULT="$(cd "$TARGET_DIR" && hermes chat \
    --query-file "$PROMPT_FILE" -m "$MODEL" --in "$TARGET_DIR" \
    --oneshot --quiet --source tool --yolo --run-budget 3600 --reasoning "$REASONING" 2>&1)" || DISPATCH_RC=$?
  # ANSI 清理 + 寫 soldier log(格式同 opencode)
  printf '%s\n' "$RESULT" | sed -E 's/\x1b\[[0-9;]*m//g; s/\x1b\[[0-9;]*[A-Za-z]//g' > "$LOG_FILE"
}
run_soldier_hermes

SESSION_ID="$(printf '%s\n' "$RESULT" | grep -m1 -oE '(session_id:|Session:)[[:space:]]+[A-Za-z0-9_-]+' | sed 's/.*:[[:space:]]*//' || true)"
if [[ -z "$SESSION_ID" ]]; then
  # Issue 2: Fallback to agent.log; subshell contains all failures, so $SESSION_ID becomes empty if grep/pipe chain fails (safe under set -e)
  SESSION_ID="$(grep "agent.turn_context" "$HOME/.hermes/logs/agent.log" 2>/dev/null \
    | grep "platform=cli" | tail -1 | grep -o 'session=[A-Za-z0-9_-]*' | cut -d= -f2)" || SESSION_ID=""
fi
SESSION_ID="${SESSION_ID:-ses_unknown-$(date +%s)}"

[[ $DISPATCH_RC -ne 0 ]] && echo "✗ hermes chat exited with code $DISPATCH_RC" >&2

# HIGH fix: compute LOG_SIZE before ANSI-cleaned output to detect truly empty result (e.g. hermes exit 0 with no output)
LOG_SIZE="${#RESULT}"
if [[ $DISPATCH_RC -eq 0 && -z "$RESULT" ]]; then
  echo "✗ FAIL: hermes returned exit 0 but empty output — soldier produced nothing"
  echo "  檔案: $LOG_FILE"
  DISPATCH_RC=1  # HIGH fix (iteration 3): set exit code before manifest to avoid phantom success
  write_manifest_end
  exit 1
fi
echo "✓ log 檔大小: $LOG_SIZE bytes"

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
[[ "$MODE" == "code-fixer" ]] && OUT_GLOB="*-REVIEW-FIX*.md"
[[ "$MODE" == "pattern-map" ]] && OUT_GLOB="*-PATTERNS.md"
OUT_FILE="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name "$OUT_GLOB" 2>/dev/null | sort | head -1)"
echo "── 士兵產出: ${OUT_FILE:-（未找到 ${OUT_GLOB},請查 log: ${LOG_FILE}）}"
# Issue 1 & 4 fix: Set SUMMARY from OUT_FILE for manifest (same as opencode.sh L840)
SUMMARY="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name '*-SUMMARY.md' 2>/dev/null | head -1)"

if [[ $DISPATCH_RC -eq 0 ]]; then
  hermes send --to telegram "✓ [hermes] Phase ${PHASE} ${MODE} 完成 (session ${SESSION_ID})" >/dev/null 2>&1 || echo "⚠️ hermes telegram alert failed" >> "$LOG_FILE"
else
  hermes send --to telegram "✗ [hermes] Phase ${PHASE} ${MODE} 失敗 (exit ${DISPATCH_RC})" >/dev/null 2>&1 || echo "⚠️ hermes telegram alert failed (dispatch already failed)" >> "$LOG_FILE"
fi

write_manifest_end
exit "$DISPATCH_RC"