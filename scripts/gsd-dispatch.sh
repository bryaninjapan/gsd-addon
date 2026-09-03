#!/usr/bin/env bash
#
# gsd-dispatch.sh — 軍師士兵派工腳本
#
# 軍師(Claude Code)跑完 /gsd:plan-phase N 產出 PLAN.md 後,
# 用這個腳本把「執行」轉嫁給士兵(OpenCode + 便宜模型),
# 軍師最後只讀 SUMMARY.md + git diff 驗收,省下大量 token。
#
# 用法（MODE 必須顯式指定，不允許默認執行）:
#   MODE=plan ./scripts/gsd-dispatch.sh 11                   # 規劃 phase
#   MODE=execute ./scripts/gsd-dispatch.sh 11                # 執行 PLAN.md
#   MODE=check ./scripts/gsd-dispatch.sh 11                  # 檢查 PLAN.md 品質
#   MODE=revise ./scripts/gsd-dispatch.sh 11                 # 修訂 PLAN.md
#   MODE=code-review ./scripts/gsd-dispatch.sh 11            # 審查已執行的 commits
#   MODE=verify ./scripts/gsd-dispatch.sh 11                 # 驗證 success criteria
#   MODE=research ./scripts/gsd-dispatch.sh 8                # 研究 phase 實現方式
#   MODE=pattern-map ./scripts/gsd-dispatch.sh 8             # 分析既有碼庫
#   MODE=plan ./scripts/gsd-dispatch.sh 6.3 opencode/kimi-k2.6
#   MODE=execute VARIANT=minimal ./scripts/gsd-dispatch.sh 7 # 便宜模式
#
# 環境變數:
#   MODE     派工模式:research | plan | check | revise | execute | code-review | verify | pattern-map(必須顯式指定，無默認值)
#   MODEL    士兵模型(預設 opencode-go/deepseek-v4-flash)
#   VARIANT  reasoning effort:high / max / minimal(預設 high)
#   SERVER_URL  共享 server URL(設了就 attach)
#   TARGET_DIR  跨專案派工的目標專案(預設=自動偵測:git 根目錄)
#   RUNTIME_DIR  專案根目錄覆寫(最高優先順位,與 GSD Core 一致)
#   DISPATCH_DRY_RUN  非空時僅解析+驗證,印出 DRY_RUN 區塊後退出(不派工)
#   DISPATCH_LOG_LEVEL  opencode debug log 等級:DEBUG(預設)|INFO|WARN|ERROR
#   DISPATCH_IDLE_TIMEOUT  軟性 idle 逾時秒數:600(預設)|非負整數秒|0=停用 idle watcher
#
# 範例:
#   ./scripts/gsd-dispatch.sh 7
#   MODE=research ./scripts/gsd-dispatch.sh 8
#   MODE=pattern-map ./scripts/gsd-dispatch.sh 8
#   MODE=plan ./scripts/gsd-dispatch.sh 2
#   MODE=check ./scripts/gsd-dispatch.sh 2
#   ./scripts/gsd-dispatch.sh 6.3 opencode/kimi-k2.6
#   SERVER_URL=http://localhost:4096 TARGET_DIR=/etf-project ./scripts/gsd-dispatch.sh 8
#   DISPATCH_IDLE_TIMEOUT=300 MODE=plan ./scripts/gsd-dispatch.sh 8
#
# 注意:MODE=plan 一次只會產出「下一份」缺的 PLAN.md(gsd-plan-phase 的標準行為
# 是規劃整個 phase 的所有 plan)。若某個 phase 已經有部分 PLAN.md 在磁碟上
# (例如前一次派工中途失敗),gsd-plan-phase 會偵測已存在的 plan 並接著補完,
# 不會重新覆寫。
#
# 派工提示詞(prompt)不再依賴 `opencode run --command`(該機制需要目標端有
# ClaudeWiki 的 .opencode/command + gsd-tools CLI,跨專案派工時常常解析不到,
# 士兵會讀不到指令而空手而回或中途卡住)。改為:每個 MODE 對應
# scripts/../prompts/<mode>.md 一份自包含的詳細提示詞範本(角色、檢查維度、
# 產出檔案格式全部寫在範本裡),用 {{PHASE}} / {{TARGET_DIR}} / {{TODAY}} /
# {{PHASE_SECTION}}(從 TARGET_DIR/.planning/ROADMAP.md 動態擷取的 phase 段落)
# 做變數代換後,直接當作 freeform prompt 派給士兵,並且會先 cd 進 TARGET_DIR
# 再執行,讓士兵能用專案內的相對路徑讀寫檔案。修改 prompts/*.md 就能讓某個
# mode 的檢查更嚴謹,不需要改這支腳本本身。
#
set -euo pipefail

# ---- 純 bash 逾時保護 helper ----
# 用法: run_with_timeout <秒數> <command...>
# 背景執行命令 + watcher 計時器,逾時以 SIGTERM 終止命令,
# 回傳 exit code 124(與 GNU timeout 慣例一致)。
# 不依賴外部 timeout/gtimeout(macOS 預設沒有),任何 bash 3.2+ 環境皆可跑。
run_with_timeout() {
  local secs="$1"; shift
  "$@" &
  local cmd_pid=$!
  # Watcher fds are redirected to /dev/null so that, even if this watcher (or its
  # `sleep` child) is still alive, it can never hold upstream pipe fds open — which
  # would otherwise keep a `| tee` downstream from reaching EOF after the command
  # finishes naturally (08-01 Task 1 stub-E2E fix). The idle watcher must follow
  # the same discipline so it too can never hold the pipe open (8.3, Pipe-hold #1).
  ( sleep "$secs" && kill -TERM "$cmd_pid" 2>/dev/null ) >/dev/null 2>&1 &
  local watcher_pid=$!
  local idle_watcher_pid=""
  local exit_code=0
  # Optional second watcher: soft idle timeout. When both log files stop growing
  # for IDLE_SECS seconds, it writes a marker and TERMs the child, so a dispatch
  # that has genuinely finished (upstream opencode auto-exit bug) is cut short
  # long before the 3600s hard timeout. Guarded on non-empty IDLE_MARKER so an
  # unset env never spawns the watcher.
  IDLE_SECS="${IDLE_SECS:-0}"
  IDLE_LOG_FILES="${IDLE_LOG_FILES:-}"
  IDLE_MARKER="${IDLE_MARKER:-}"
  if [[ "$IDLE_SECS" -gt 0 && -n "$IDLE_LOG_FILES" && -n "$IDLE_MARKER" ]]; then
    rm -f "$IDLE_MARKER" 2>/dev/null || true
    ( _idle_watch "$IDLE_SECS" "$IDLE_LOG_FILES" "$IDLE_MARKER" "$cmd_pid" ) >/dev/null 2>&1 &
    idle_watcher_pid=$!
  fi
  if wait "$cmd_pid" 2>/dev/null; then
    exit_code=0
  else
    # wait 回傳 128+15=143(SIGTERM)代表被 watcher 終止。此刻 exit_code 仍是
    # 原始 143、marker 仍存在(尚未被消費),所以在任何 124 強制轉換之前判斷:
    # 若 idle marker 存在 => 是 idle watcher 終止,映射成 125(區隔「卡住」與
    # 「跑滿 3600s」);否則 => 真正的硬性逾時,維持 124(此等價不能變)。
    exit_code=$?
    if [[ "$exit_code" -eq 143 ]]; then
      if [[ -n "$IDLE_MARKER" && -f "$IDLE_MARKER" ]]; then
        exit_code=125                        # idle-kill(卡住,marker 存在)
        rm -f "$IDLE_MARKER" 2>/dev/null || true
      else
        exit_code=124                        # 真正的硬性逾時 / 非 idle SIGTERM
      fi
    fi
  fi
  # Kill both watchers now that the command has finished, so this function returns
  # promptly instead of waiting out the full $secs sleep on natural completion.
  # (The prior form targeted the watcher's process group via "-$watcher_pid",
  # which silently failed under non-interactive bash where the watcher is not a
  # process-group leader, leaving the timeout lingering for the whole window.)
  kill -TERM "$watcher_pid" ${idle_watcher_pid:+-TERM "$idle_watcher_pid"} 2>/dev/null || true
  wait "$watcher_pid" 2>/dev/null || true
  [[ -n "$idle_watcher_pid" ]] && wait "$idle_watcher_pid" 2>/dev/null || true
  # Cleanup path: never leave a stale marker behind in the target tree.
  if [[ -n "$IDLE_MARKER" ]]; then
    rm -f "$IDLE_MARKER" 2>/dev/null || true
  fi
  return "$exit_code"
}

# ---- 軟性 idle timeout watcher ----
# 背景輪詢兩個 log 檔的位元組大小;當兩個檔都 >= <secs> 秒沒有位元組增長時,
# 寫入 marker 並 kill -TERM <cmd_pid>,判定派工卡住並提前終止。只以 wc -c 的
# 位元組大小判斷(不 grep/tail/數行數——\r 進度 spinner 會讓行數計數失準)。
# 尚未存在的檔視為 size 0(不視為卡住,避免誤殺慢啟動的派工);只有在「上一個
# 觀察到的位元組數」與本次相同(未增長)時才推進卡住時鐘——因此第一個 poll 是
# 觀察/寬限期,之後持續無增長 >= secs 才觸發。
# fds 全部導向 /dev/null;由 run_with_timeout 以 PID 終止並 reap,絕不 hold pipe。
# 僅用位置參數 / env(無 -A,相容 bash 3.2)。
_idle_watch() {
  local secs="$1" log_spec="$2" marker="$3" cmd_pid="$4"
  local poll="${IDLE_POLL:-30}"
  local -a files=()
  local -a prev_size=()
  local -a last_growth=()
  local f size now delta newest i
  for f in $log_spec; do
    files+=("$f")
    prev_size+=(-1)      # -1 = 尚未觀察
    last_growth+=(0)
  done
  while :; do
    sleep "$poll" 2>/dev/null || true
    now="$(date +%s 2>/dev/null || echo 0)" || true
    newest=-1
    for i in "${!files[@]}"; do
      f="${files[$i]}"
      size="$(wc -c < "$f" 2>/dev/null || echo 0)" || true
      # 位元組數與上次不同 => 有增長,重設該檔的卡住時鐘
      if [[ "${prev_size[$i]}" -ne "$size" ]]; then
        prev_size[$i]="$size"
        last_growth[$i]="$now"
      fi
      # 取「最近一次活動(last_growth 的最大值)」:任何一個檔近期有增長就不判定卡住。
      # 只有當所有檔(士兵 + debug)都靜止 >= secs 才 fir——「兩者都 flat」的語義。
      if [[ "$newest" -eq -1 || "${last_growth[$i]}" -gt "$newest" ]]; then
        newest="${last_growth[$i]}"
      fi
    done
    # 所有檔至少被觀察過一次(首次 poll 已設 last_growth=now)才可能判定卡住
    if [[ "$newest" -gt 0 ]]; then
      delta=$(( now - newest ))
      if [[ "$delta" -ge "$secs" ]]; then
        printf x > "$marker" 2>/dev/null || true
        kill -TERM "$cmd_pid" 2>/dev/null || true
        exit 0
      fi
    fi
  done
}



# ---- 讀取 OpenCode 配置中的模型 ----
# 優先級: CLI 參數 > 環境變數 > OpenCode 配置 > 默認值
read_opencode_config_model() {
  local config_file="$HOME/.config/opencode/opencode.json"
  if [[ -f "$config_file" ]]; then
    python3 -c "
import json, sys
try:
    with open('$config_file', 'r') as f:
        config = json.load(f)
        model = config.get('model', '')
        if model:
            print(model)
except Exception as e:
    pass
" 2>/dev/null || true
  fi
}

read_hermes_config_model() {
  local config_file="$HOME/.hermes/config.yaml"
  if [[ -f "$config_file" ]]; then
    python3 -c "
import re, sys
try:
    with open('$config_file', 'r') as f:
        content = f.read()
    m = re.search(r'^\s*default:\s*(\S+)', content, re.MULTILINE)
    if m:
        print(m.group(1))
except Exception:
    pass
" 2>/dev/null || true
  fi
}

# ---- 參數 ----
PHASE="${1:-}"
RUNTIME="${RUNTIME:-opencode}"
# 優先級: CLI > ENV > runtime 配置 > 默認值
CLI_MODEL="${2:-}"
ENV_MODEL="${MODEL:-}"
DEFAULT_MODEL="agnes-2.5-flash"
# MODE 初始化為空（會在後續驗證）
MODE="${MODE:-}"

if [[ -n "$CLI_MODEL" ]]; then
  MODEL="$CLI_MODEL"
elif [[ -n "$ENV_MODEL" ]]; then
  MODEL="$ENV_MODEL"
elif [[ "$RUNTIME" == "hermes" ]]; then
  HERMES_CONFIG_MODEL="$(read_hermes_config_model)"
  MODEL="${HERMES_CONFIG_MODEL:-$DEFAULT_MODEL}"
else
  OPENCODE_CONFIG_MODEL="$(read_opencode_config_model)"
  MODEL="${OPENCODE_CONFIG_MODEL:-$DEFAULT_MODEL}"
fi
VARIANT="${VARIANT:-high}"
case "$VARIANT" in
  high|max|minimal) ;;
  *)
    echo "✗ VARIANT 必須是 high、max 或 minimal,得到: $VARIANT"
    exit 1
    ;;
esac
# RUNTIME 選擇(Phase 17):opencode 預設;hermes 為 opt-in 實驗性運行時(CONTEXT D2)。
# 只有 invocation 區塊被 runtime 切換,其餘(timeout/idle/manifest/liveness)完全共用。
RUNTIME="${RUNTIME:-opencode}"
case "$RUNTIME" in
  opencode|hermes) ;;
  *)
    echo "✗ RUNTIME 必須是 opencode 或 hermes,得到: $RUNTIME"
    echo "HINT: RUNTIME=hermes gsd-dispatch ${PHASE}  (實驗性;預設 opencode 不需設定)"
    exit 1
    ;;
esac
# ---- 派工配置傳遞(Phase 11 R3):解析並驗證 DISPATCH_DEPTH / ITERATION / MAX_ITERATIONS ----
# DISPATCH_DEPTH:review 深度(quick/standard/deep,預設 standard)
# DISPATCH_ITERATION:第 N 輪 check/review;未設定時依 phase 目錄既有版本化輸出自動推斷下一輪
# DISPATCH_MAX_ITERATIONS:revision-loop 上限(預設 3)
DISPATCH_DEPTH="${DISPATCH_DEPTH:-standard}"
case "$DISPATCH_DEPTH" in
  quick|standard|deep) ;;
  *)
    echo "✗ DISPATCH_DEPTH 必須是 quick、standard 或 deep,得到: $DISPATCH_DEPTH"
    echo "HINT: DISPATCH_DEPTH=deep gsd-dispatch ${PHASE}  (預設 standard)"
    exit 1
    ;;
esac
if [[ -n "${DISPATCH_ITERATION:-}" ]] && ! echo "$DISPATCH_ITERATION" | grep -Eq '^[1-9][0-9]*$'; then
  echo "✗ DISPATCH_ITERATION 必須是正整數(第 N 輪 check/review，最小 1),得到: $DISPATCH_ITERATION"
  echo "HINT: 未設定時自動取 phase 目錄最高版本化輸出 +1(預設 1)"
  exit 1
fi
DISPATCH_MAX_ITERATIONS="${DISPATCH_MAX_ITERATIONS:-3}"
if ! echo "$DISPATCH_MAX_ITERATIONS" | grep -Eq '^[1-9][0-9]*$'; then
  echo "✗ DISPATCH_MAX_ITERATIONS 必須是正整數(revision-loop 上限,預設 3),得到: $DISPATCH_MAX_ITERATIONS"
  exit 1
fi
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# 跨專案派工:被執行 phase 的目標專案(預設=自動偵測)
# 解析順位(與 GSD Core 一致): TARGET_DIR(env) > RUNTIME_DIR > git 根目錄 > pwd
_GSD_RUNTIME_ROOT="${RUNTIME_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
TARGET_DIR="${TARGET_DIR:-$_GSD_RUNTIME_ROOT}"
# 共享 server:設了就 attach,session 對使用者 TUI 可見(脫離 cwd 分群)
SERVER_URL="${SERVER_URL:-}"
# 日誌一律落在被派工專案(TARGET_DIR)底下,跨專案派工時使用者能在自己專案看到 log
# 士兵 log 與 debug log 共用同一個 LOG_TS(單次 date 呼叫),保證兩個檔名共享
# 同一時間戳 stem,才不會因跨秒鐘導致兩個檔對不上。
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
# -$$(dispatcher PID)確保同一秒、同 phase 的並發派工檔名不互撞(Phase 9 R1)
LOG_TS="$(date +%Y%m%d-%H%M%S)-$$"
LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}.log"
DEBUG_LOG_FILE="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-debug.log"
# 每份派工的中央審計 manifest(start+end 兩段),由 gsd-dispatch-finalize.sh 讀取
MANIFEST_PATH="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-manifest.json"
PROMPTS_DIR="${PROJECT_DIR}/prompts"
TODAY="$(date +%Y-%m-%d)"
DISPATCH_LOG_LEVEL="${DISPATCH_LOG_LEVEL:-DEBUG}"
case "$DISPATCH_LOG_LEVEL" in
  DEBUG|INFO|WARN|ERROR) ;;
  *)
    echo "✗ DISPATCH_LOG_LEVEL 必須是 DEBUG、INFO、WARN 或 ERROR,得到: $DISPATCH_LOG_LEVEL"
    echo "HINT: DISPATCH_LOG_LEVEL=INFO gsd-dispatch ${PHASE}  (預設 DEBUG,debug 流寫入 ${DEBUG_LOG_FILE})"
    exit 1
    ;;
esac
DISPATCH_IDLE_TIMEOUT="${DISPATCH_IDLE_TIMEOUT:-600}"
if ! echo "$DISPATCH_IDLE_TIMEOUT" | grep -Eq '^[0-9]+$'; then
  echo "✗ DISPATCH_IDLE_TIMEOUT 必須是非負整數(秒),0=停用 idle watcher,得到: $DISPATCH_IDLE_TIMEOUT"
  echo "HINT: DISPATCH_IDLE_TIMEOUT=300 gsd-dispatch ${PHASE}  (預設 600s;0 停用 idle watcher)"
  exit 1
fi

# ---- MODE 規則:實際派工時必須顯式指定（防止誤操作） ----
# DRY-RUN 模式(測試): MODE 可選，默認 execute
# 實際派工: MODE 必須顯式指定
DISPATCH_DRY_RUN="${DISPATCH_DRY_RUN:-}"
if [[ -z "$DISPATCH_DRY_RUN" ]] && [[ -z "$MODE" ]]; then
  echo "✗ FAIL: MODE 環境變數未設置（必須顯式指定）"
  echo ""
  echo "可用的 MODE："
  echo "  MODE=research      — 研究 phase 實現方式"
  echo "  MODE=plan          — 規劃 phase（生成 PLAN.md）"
  echo "  MODE=check         — 檢查 PLAN.md 品質（生成 PLAN-CHECK.md）"
  echo "  MODE=revise        — 修訂 PLAN.md（基於 PLAN-CHECK.md）"
  echo "  MODE=execute       — 執行 PLAN.md（生成 SUMMARY.md + commits）"
  echo "  MODE=code-review   — 審查已執行的 commits（生成 REVIEW.md）"
  echo "  MODE=verify        — 驗證 success criteria（生成 VERIFICATION.md）"
  echo "  MODE=pattern-map   — 分析既有碼庫（生成 PATTERNS.md）"
  echo ""
  echo "範例："
  echo "  MODE=plan ./scripts/gsd-dispatch.sh 11"
  echo "  MODE=execute ./scripts/gsd-dispatch.sh 11"
  exit 1
fi
# DRY-RUN 時提供默認值
MODE="${MODE:-execute}"

# R3.2:未顯式設定時,從 phase 目錄既有版本化輸出推斷下一輪(無則 1)——僅限 check/code-review modes
if [[ -z "${DISPATCH_ITERATION:-}" ]] && [[ "$MODE" =~ ^(check|code-review)$ ]]; then
  # Use zero-padded phase to match dir naming (e.g., 03-dispatch-source-install-drift)
  PADDED_PHASE=$(printf "%02d" "$PHASE" 2>/dev/null || echo "$PHASE")
  # Scope glob to current mode's artifact type (PLAN-CHECK for check, REVIEW for code-review)
  if [[ "$MODE" == "check" ]]; then
    DISPATCH_ITERATION="$(find "${TARGET_DIR}/.planning/phases" -path "*/${PADDED_PHASE}-*" \
      -name '*-PLAN-CHECK-[0-9]*.md' 2>/dev/null \
      | grep -oE 'PLAN-CHECK-[0-9]+\.md$' | grep -oE '[0-9]+' | sort -n | tail -1 || true)"
  elif [[ "$MODE" == "code-review" ]]; then
    DISPATCH_ITERATION="$(find "${TARGET_DIR}/.planning/phases" -path "*/${PADDED_PHASE}-*" \
      -name '*-REVIEW-[0-9]*.md' 2>/dev/null \
      | grep -oE 'REVIEW-[0-9]+\.md$' | grep -oE '[0-9]+' | sort -n | tail -1 || true)"
  fi
  DISPATCH_ITERATION="${DISPATCH_ITERATION:-0}"
  DISPATCH_ITERATION=$((DISPATCH_ITERATION + 1))
elif [[ -z "${DISPATCH_ITERATION:-}" ]]; then
  DISPATCH_ITERATION="${DISPATCH_ITERATION:-1}"
fi
CONFIG_BLOCK="mode: ${MODE}
model: ${MODEL}
variant: ${VARIANT:-high}
depth: ${DISPATCH_DEPTH}
iteration: ${DISPATCH_ITERATION}
max_iterations: ${DISPATCH_MAX_ITERATIONS}
today: ${TODAY}"

# 選擇指令(GSD_COMMAND 僅供顯示/log 用,實際派工一律用 prompts/<mode>.md 範本)
case "$MODE" in
  research)     GSD_COMMAND="gsd-phase-researcher" ;;
  plan)         GSD_COMMAND="gsd-planner" ;;
  check)        GSD_COMMAND="gsd-plan-checker" ;;
  revise)       GSD_COMMAND="gsd-planner (revision)" ;;
  execute)      GSD_COMMAND="gsd-executor" ;;
  code-review)  GSD_COMMAND="gsd-code-reviewer" ;;
  verify)       GSD_COMMAND="gsd-verifier" ;;
  pattern-map)  GSD_COMMAND="gsd-pattern-mapper" ;;
  *)
    echo "✗ MODE 必須是 research、plan、check、revise、execute、code-review、verify 或 pattern-map,得到: $MODE"
    exit 1
    ;;
esac

PROMPT_TEMPLATE="${PROMPTS_DIR}/${MODE}.md"
if [[ ! -f "$PROMPT_TEMPLATE" ]]; then
  echo "✗ 找不到 prompt 範本: $PROMPT_TEMPLATE"
  exit 1
fi

# ---- 用法/--help ----
show_usage() {
  echo "用法: MODE=<mode> $0 <phase> [model]"
  echo ""
  echo "❌ 不支持: $0 7    （缺少 MODE，會被拒絕）"
  echo ""
  echo "✅ 正確用法:"
  echo "      MODE=plan $0 11               (規劃 phase)"
  echo "      MODE=execute $0 11            (執行 PLAN.md)"
  echo "      MODE=check $0 11              (檢查 PLAN.md 品質)"
  echo "      MODE=revise $0 11             (修訂 PLAN.md)"
  echo "      MODE=code-review $0 11        (審查 commits)"
  echo "      MODE=verify $0 11             (驗證目標達成)"
  echo "      MODE=pattern-map $0 8         (分析碼庫 patterns)"
  echo "      MODE=research $0 8            (研究實現方式)"
  echo ""
  echo "進階:"
  echo "      MODE=plan $0 11 opencode/kimi-k2.6"
  echo "      SERVER_URL=http://localhost:4096 TARGET_DIR=/etf MODE=execute $0 8"
  echo "      DISPATCH_IDLE_TIMEOUT=300 MODE=plan $0 8"
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  show_usage
  exit 0
fi

# ---- 旗標拒絕(最先執行):gsd-dispatch 的第一個參數只有 phase 數字,不接受任何旗標 ----
# 防止 LLM 呼叫端把 GSD Core 的 --cwd/--plan/--target 等內部旗標 pattern-match 過來
# (soapwavehealing 事件根因,見 07-RESEARCH.md Addendum A2)。
if [[ "${1:-}" == --* ]]; then
  echo "✗ FAIL: gsd-dispatch 不接受旗標作為第一個參數: $1"
  echo "HINT: gsd-dispatch <phase> [model] — phase 是純數字 (例 3、6.2),不要用 --cwd/--plan/--target 之類旗標"
  exit 1
fi

if [[ -z "$PHASE" ]]; then
  show_usage
  exit 1
fi

# ---- PHASE 格式驗證:只接受數字或 wave 記號(例 3、6.2)----
if [[ ! "$PHASE" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
  echo "✗ FAIL: PHASE 必須是數字 (例: 3、6.2),得到: $PHASE"
  echo "HINT: gsd-dispatch 3   或   TARGET_DIR=/path gsd-dispatch 3"
  exit 1
fi

# ---- 從 TARGET_DIR/.planning/ROADMAP.md 動態擷取「## Phase N」段落 ----
# 擷取範圍:從符合 "^##+ Phase <PHASE>[:.]" 的標題(H2 或 H3 皆可)開始,到下一個
# "^##+ Phase " 標題(不含)為止。soapwavehealing 等 GSD-standard ROADMAP 用 H3
# 「### Phase N:」,gsd-addon 自己的 ROADMAP 用 H2「## Phase N:」,兩者都必須匹配,
# 否則本地自派工會回傳空段落(soapwavehealing Wave 2-5 失敗主因之一)。
# [:. 錨定後綴,避免 Phase 3 同時匹配到 Phase 30。
extract_phase_section() {
  local roadmap="${TARGET_DIR}/.planning/ROADMAP.md"
  if [[ ! -f "$roadmap" ]]; then
    echo "(找不到 ${roadmap},請確認 TARGET_DIR 底下有 .planning/ROADMAP.md)"
    return
  fi
  awk -v phase="$PHASE" '
    BEGIN { found=0 }
    $0 ~ "^##+ Phase " phase "[:.]" { found=1; print; next }
    found && /^##+ Phase / { exit }
    found { print }
  ' "$roadmap"
}

# ---- 用 prompts/<mode>.md 範本 + 變數代換,組出士兵的 freeform prompt ----
# 用 python3 做替換(避免 ROADMAP 內容含 / 或特殊字元弄壞 sed)。
build_prompt() {
  local template="$1" phase="$2" target_dir="$3" today="$4" phase_section="$5"
  TPL="$template" PHASE="$phase" TARGET_DIR="$target_dir" TODAY="$today" PHASE_SECTION="$phase_section" \
  DEPTH="${DISPATCH_DEPTH:-standard}" ITERATION="${DISPATCH_ITERATION:-1}" \
  MAX_ITERATIONS="${DISPATCH_MAX_ITERATIONS:-3}" CONFIG_BLOCK="${CONFIG_BLOCK}" \
    python3 -c '
import os
with open(os.environ["TPL"], "r") as f:
    text = f.read()
phase = os.environ["PHASE"]
padded_phase = f"{int(phase):02d}" if phase.isdigit() else phase
text = text.replace("{{PHASE}}", padded_phase)
text = text.replace("{{TARGET_DIR}}", os.environ["TARGET_DIR"])
text = text.replace("{{TODAY}}", os.environ["TODAY"])
text = text.replace("{{PHASE_SECTION}}", os.environ["PHASE_SECTION"])
text = text.replace("{{DEPTH}}", os.environ["DEPTH"])
text = text.replace("{{ITERATION}}", os.environ["ITERATION"])
text = text.replace("{{MAX_ITERATIONS}}", os.environ["MAX_ITERATIONS"])
text = text.replace("{{CONFIG}}", os.environ["CONFIG_BLOCK"])
print(text)
'
}

# NOTE: preflight_external_perms() was removed (WR-02).
# It was only relevant to --command dispatch mode (required TARGET_DIR paths to be
# whitelisted in PROJECT_DIR's opencode.json). Now dispatch always cd's into TARGET_DIR
# and uses relative paths in prompt templates, so cross-directory whitelisting is no
# longer needed. The function was never called; it has been deleted rather than retained
# as dead code.

# ---- 派工中央審計 manifest(Phase 9 R2/R3)----
# 每次派工寫一份 phase-<PHASE>-<LOG_TS>-manifest.json(start + end 兩段),
# 由 gsd-dispatch-finalize.sh 讀取並彙整成結構化 event YAML。
# 一律用 python3 寫 JSON(避免手刻 bash JSON),原子寫入(temp + mv);
# 失敗時僅警告、不中斷派工(partial manifest 仍有價值)。

# 從 -debug.log 擷取 opencode session id(Phase 9 R3)。
# 錨定第一個 `message=created id=ses_...`;附帶時才用 `session.id=` fallback。
# 即使失敗的派工也能取到(已在 08-RESEARCH-PRECISE 驗證)。
extract_session_id() {  # arg: debug_log 路徑 → stdout ses_... 或 ""
  # 三層 fallback(Phase 10-01 Task 2):log 的 primary regex → log 的 session.id
  # regex → $OPENCODE_SESSION_ID env;全無時回傳 ses_unknown-TIMESTAMP sentinel,
  # 讓 finalize 仍能追蹤(不讀 env 的下游 finalize.py 直接沿用 manifest 值)。
  local sid
  sid="$(grep -m1 -oE 'message=created id=ses_[A-Za-z0-9_]+' "$1" 2>/dev/null | sed 's/.*id=//' || true)"
  if [[ -z "$sid" ]]; then
    sid="$(grep -m1 -oE 'session\.id=ses_[A-Za-z0-9_]+' "$1" 2>/dev/null | sed 's/.*id=//' || true)"
  fi
  if [[ -z "$sid" ]]; then
    sid="${OPENCODE_SESSION_ID:-}"
  fi
  if [[ -z "$sid" ]]; then
    sid="ses_unknown-$(date +%s)"
  fi
  printf '%s\n' "$sid"
}

write_manifest_start() {
  local git_before
  # 只在 git 成功時取 stdout:unborn branch 時 git rev-parse HEAD 會把 "HEAD\n"
  # 寫到 stdout 再 exit 128,若用 `cmd || echo no-git` 會產生 "HEAD\nno-git"
  # 垃圾值(Phase 10-01 Task 4)。
  if git_before="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then
    git_before="$(printf '%s' "$git_before")"
  else
    git_before="no-git"
  fi
  if ! TARGET_DIR="$TARGET_DIR" PHASE="$PHASE" LOG_TS="$LOG_TS" MODE="$MODE" MODEL="$MODEL" \
       VARIANT="${VARIANT:-}" LOG_FILE="$LOG_FILE" DEBUG_LOG_FILE="$DEBUG_LOG_FILE" \
       GIT_BEFORE="$git_before" TIMEOUT_HARD="3600" TIMEOUT_IDLE="$DISPATCH_IDLE_TIMEOUT" \
       RUNTIME="$RUNTIME" MANIFEST_PATH="$MANIFEST_PATH" python3 -c '
import json, os
from datetime import datetime
tgt = os.environ["TARGET_DIR"]
manifest = {
    "dispatch_id": "%s-%s" % (os.environ["PHASE"], os.environ["LOG_TS"]),
    "project": tgt,
    "phase": os.environ["PHASE"],
    "mode": os.environ["MODE"],
    "model": os.environ["MODEL"],
    "variant": os.environ.get("VARIANT", ""),
    "timestamp_start": datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
    "soldier_log": os.path.relpath(os.environ["LOG_FILE"], tgt),
    "debug_log": os.path.relpath(os.environ["DEBUG_LOG_FILE"], tgt),
    "git_before": os.environ["GIT_BEFORE"],
    "timeout_hard": int(os.environ["TIMEOUT_HARD"]),
    "timeout_idle": int(os.environ["TIMEOUT_IDLE"]),
    "runtime": os.environ.get("RUNTIME", "opencode"),
    "status": "in_progress",
    "finalized": False,
}
mp = os.environ["MANIFEST_PATH"]
tmp = mp + ".tmp"
with open(tmp, "w") as f:
    json.dump(manifest, f, indent=2)
os.rename(tmp, mp)
'; then
    echo "⚠️  警告: 無法寫入 manifest start 段 ($MANIFEST_PATH)" >&2
  fi
}

# end 段:重新開啟 + 合併(而非覆寫),讓被 SIGTERM 中斷的派工保有 start-only manifest,
# 以便 finalize 用「缺 end 段」判別 interrupted。在任何 exit 之前都要呼叫。
write_manifest_end() {
  local mpath="${1:-$MANIFEST_PATH}" session_id git_after idle_fired
  session_id="$(extract_session_id "$DEBUG_LOG_FILE")"
  # 同上(Phase 10-01 Task 4):unborn branch 不能產生 "HEAD\nno-git" 垃圾值
  if git_after="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then
    git_after="$(printf '%s' "$git_after")"
  else
    git_after="no-git"
  fi
  idle_fired="false"; [[ $DISPATCH_RC -eq 125 ]] && idle_fired="true"
  if ! MANIFEST_PATH="$mpath" EXIT_CODE="$DISPATCH_RC" SESSION_ID="$session_id" \
       GIT_AFTER="$git_after" SUMMARY_MD="${SUMMARY:-}" IDLE_FIRED="$idle_fired" \
       RUNTIME_SESSION_ID="${RUNTIME_SESSION_ID:-}" python3 -c '
import json, os
from datetime import datetime
mp = os.environ["MANIFEST_PATH"]
with open(mp) as f:
    m = json.load(f)
start = m.get("timestamp_start")
duration = None
if start:
    try:
        t0 = datetime.strptime(start, "%Y-%m-%dT%H:%M:%SZ")
        duration = int((datetime.utcnow() - t0).total_seconds())
    except Exception:
        duration = None
m["timestamp_end"] = datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")
if duration is not None:
    m["duration_seconds"] = duration
m["exit_code"] = int(os.environ["EXIT_CODE"])
m["opencode_session_id"] = os.environ["SESSION_ID"]
m["runtime_session_id"] = os.environ.get("RUNTIME_SESSION_ID", "")
m["git_after"] = os.environ["GIT_AFTER"]
m["summary_md"] = os.environ["SUMMARY_MD"]
m["idle_fired"] = os.environ["IDLE_FIRED"] == "true"
m["status"] = "completed" if int(os.environ["EXIT_CODE"]) == 0 else "failed"
m["finalized"] = False
tmp = mp + ".tmp"
with open(tmp, "w") as f:
    json.dump(m, f, indent=2)
os.rename(tmp, mp)
'; then
    echo "⚠️  警告: 無法寫入 manifest end 段 ($mpath)" >&2
  fi
  # Alert hook(17-03 Task 2,方案 A):放 write_manifest_end 內部,確保 liveness 失敗路徑
  # 也會執行。RUNTIME=hermes 時派工完成/失敗皆發 telegram(HERMES_ALERT_ENABLED 預設開)。
  if [[ "$RUNTIME" == "hermes" && "${HERMES_ALERT_ENABLED:-1}" == "1" ]]; then
    if [[ "$DISPATCH_RC" != "0" ]]; then
      hermes send --to telegram "❌ Phase ${PHASE} dispatch FAILED (exit ${DISPATCH_RC}, runtime=hermes)" >/dev/null 2>&1 || true
    else
      hermes send --to telegram "✅ Phase ${PHASE} dispatch COMPLETE (runtime=hermes)" >/dev/null 2>&1 || true
    fi
  fi
}

# ---- 派工前檢查:TARGET_DIR 有效性(本地 + 跨專案都驗證) ----
# 驗證 TARGET_DIR 存在且是目錄
if [[ ! -d "$TARGET_DIR" ]]; then
  echo "✗ FAIL: TARGET_DIR not found or not a directory: $TARGET_DIR"
  exit 1
fi

# 驗證是 git 倉庫
if ! git -C "$TARGET_DIR" rev-parse --git-dir >/dev/null 2>&1; then
  echo "⚠️  Warning: TARGET_DIR is not a git repository: $TARGET_DIR"
  echo "   (派工可能仍會執行,但 git diff 驗收會失敗)"
fi

# 驗證 TARGET_DIR 是 GSD 專案(有 .planning/ROADMAP.md)
if [[ ! -f "$TARGET_DIR/.planning/ROADMAP.md" ]]; then
  echo "✗ FAIL: 找不到 GSD 專案 (缺少 .planning/ROADMAP.md): $TARGET_DIR"
  echo "HINT: 確認你在正確的專案目錄,或設定 TARGET_DIR=/path/to/project"
  exit 1
fi

# 驗證 PHASE 有定義在目標 ROADMAP 中(reuse extract_phase_section,與派工時讀的段落一致)
PHASE_SECTION="$(extract_phase_section)"
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  AVAILABLE="$(grep -oE '^##+ Phase [0-9]+(\.[0-9]+)?' "$TARGET_DIR/.planning/ROADMAP.md" | grep -oE '[0-9]+(\.[0-9]+)?' | sort -u | tr '\n' ' ')"
  echo "✗ FAIL: Phase $PHASE 不在 ROADMAP 中: $TARGET_DIR/.planning/ROADMAP.md"
  echo "HINT: 可用的 phase: $AVAILABLE"
  exit 1
fi

# 註:先前這裡會呼叫 gsd-permission-audit.sh 檢查 opencode.json 跨目錄白名單。
# 現在派工一律 cd 進 TARGET_DIR 執行(見下方 opencode run),TARGET_DIR 底下
# 的檔案對士兵來說就是 cwd 內的檔案,不再需要外部目錄白名單,故跳過此檢查。

# ---- DISPATCH_DRY_RUN:解析驗證模式 ----
# 設定 DISPATCH_DRY_RUN 時,跑完整解析+前置驗證,印出 DRY_RUN 區塊後 exit 0——不建立
# 任何目錄、不呼叫 opencode。供測試與解析驗證使用(預設行為不變,D-08)。
if [[ -n "${DISPATCH_DRY_RUN:-}" ]]; then
  echo "DRY_RUN: TARGET_DIR=$TARGET_DIR"
  echo "DRY_RUN: LOG_DIR=$LOG_DIR"
  echo "DRY_RUN: LOG_FILE=$LOG_FILE"
  echo "DRY_RUN: DEBUG_LOG_FILE=$DEBUG_LOG_FILE"
  echo "DRY_RUN: LOG_LEVEL=$DISPATCH_LOG_LEVEL"
  echo "DRY_RUN: LOG_TS=$LOG_TS"
  echo "DRY_RUN: IDLE_TIMEOUT=$DISPATCH_IDLE_TIMEOUT"
  echo "DRY_RUN: PHASE=$PHASE"
  echo "DRY_RUN: MODE=$MODE"
  echo "DRY_RUN: RUNTIME=$RUNTIME"
  echo "DRY_RUN: RUNTIME_SESSION_ID=${RUNTIME_SESSION_ID:-pending}"
  echo "DRY_RUN: DEPTH=$DISPATCH_DEPTH"
  echo "DRY_RUN: ITERATION=$DISPATCH_ITERATION"
  echo "DRY_RUN: MAX_ITERATIONS=$DISPATCH_MAX_ITERATIONS"
  echo "DRY_RUN: CONFIG_BLOCK_LINES=$(printf '%s\n' "$CONFIG_BLOCK" | grep -c '')"
  echo "DRY_RUN: PHASE_SECTION_LINES=$(printf '%s\n' "$PHASE_SECTION" | grep -c '')"
  DRY_PROMPT="$(build_prompt "$PROMPT_TEMPLATE" "$PHASE" "$TARGET_DIR" "$TODAY" "$PHASE_SECTION")"
  echo "DRY_RUN: PROMPT_TEMPLATE=$PROMPT_TEMPLATE"
  echo "DRY_RUN: PROMPT_LINES=$(printf '%s\n' "$DRY_PROMPT" | grep -c '')"
  echo "DRY_RUN: PROMPT_PLACEHOLDERS_LEFT=$(printf '%s\n' "$DRY_PROMPT" | grep -c '{{' || true)"
  exit 0
fi

# 前置檢查通過後才建立日誌目錄(避免在無效 TARGET_DIR 下誤建 .planning/soldier-logs)
mkdir -p "$LOG_DIR"
# 派工前寫入 manifest start 段(緊接 mkdir,在 opencode 執行之前;Phase 9 R2)
write_manifest_start

# ---- 派工前快照(供軍師事後比對) ----
# 同上(Phase 10-01 Task 4):unborn branch 時避免 "HEAD\nno-git" 垃圾值
if GIT_BEFORE="$(git -C "$TARGET_DIR" rev-parse HEAD 2>/dev/null)"; then
  GIT_BEFORE="$(printf '%s' "$GIT_BEFORE")"
else
  GIT_BEFORE="no-git"
fi

echo "════════════════════════════════════════════════════════"
echo "  軍師士兵派工 — Phase ${PHASE}"
echo "════════════════════════════════════════════════════════"
echo "  士兵模型 : ${MODEL}${VARIANT:+  (effort: ${VARIANT})}"
echo "  目標專案 : ${TARGET_DIR}${SERVER_URL:+   (attach: ${SERVER_URL})}"
echo "  cwd/config: ${PROJECT_DIR}  (vault,保住白名單)"
  echo "  日誌落地 : ${LOG_FILE}"
  echo "  Debug 日誌: ${DEBUG_LOG_FILE}  (opencode --print-logs,level=${DISPATCH_LOG_LEVEL})"
  echo "  起始提交 : ${GIT_BEFORE:0:8}"
echo "────────────────────────────────────────────────────────"
echo "  士兵執行中…(完整過程寫入 log,可另開終端 tail -f 觀看)"
echo "════════════════════════════════════════════════════════"
echo ""

# ---- 派工:士兵執行 prompts/<mode>.md 組出的自包含 prompt ----
# default 格式(人類可讀)+ tee 落地;軍師不讀這個流,只讀下方 SUMMARY+diff
# 一律 cd 進 TARGET_DIR 再執行(prompt 範本用的是相對路徑),這樣士兵讀寫的
# 就是專案內的真實檔案,不需要 opencode.json 的跨目錄白名單,也不依賴
# --command 解析(該機制在 TARGET_DIR 沒有 .opencode/command 時常常失敗)。

FULL_PROMPT="$(build_prompt "$PROMPT_TEMPLATE" "$PHASE" "$TARGET_DIR" "$TODAY" "$PHASE_SECTION")"

echo "士兵執行中…(完整過程寫入 log,可另開終端 tail -f 觀看)"
echo "  MODE: $MODE → $GSD_COMMAND  (prompt: ${PROMPT_TEMPLATE#$PROJECT_DIR/})"
if [[ -n "$SERVER_URL" ]]; then
  echo "  Session 監看: curl -s http://localhost:4096/session | jq '.[] | .title'"
fi
echo ""

# 記錄派工前的 session 數(用於 liveness 檢查)
SESSIONS_BEFORE=0
if [[ -n "$SERVER_URL" ]]; then
  # --max-time 5: 避免 SERVER_URL 無回應導致腳本卡住；失敗時降級為 0
  SESSIONS_BEFORE=$(curl -s --max-time 5 "$SERVER_URL/session" 2>/dev/null | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo 0)
fi

# Timeout: 3600s(1 小時)避免伺服器無回應導致腳本永不返回，逾時回傳 exit code 124
# 軟性 idle timeout 疊加在硬性 timeout 之下(run_with_timeout 內部的第二個 watcher):
# 兩個 log(士兵 + debug)都停止增長 >= DISPATCH_IDLE_TIMEOUT 秒即判定卡住並提前
# SIGTERM,映射成 exit 125(與 124「跑滿 3600s」區隔)。這裡把 idle 設定餵給
# run_with_timeout 讀取的 env;0 秒 = 停用 idle watcher。
# Capture the dispatch exit code without letting set -e abort the script
DISPATCH_RC=0

# run_soldier — runtime-selected dispatch invocation(Phase 17 RUNTIME switch)。
# 兩個分支都在 run_with_timeout 內,保留硬超時 + idle watcher + tee log 捕獲 +
# 0/124/125 exit-code 契約完全一致(17-01 B1/W1/W3)。
run_soldier() {
  case "$RUNTIME" in
    opencode)
      # --print-logs/--log-level 讓 opencode 的 debug 流輸出到 stderr,再以 2>> 導進獨立的
      # DEBUG_LOG_FILE;士兵 log 仍只收 stdout。2>> 必須掛在 inner command(而非外層 2>&1),
      # 否則 debug 流會混進士兵 log,兩者的分流就失效了(I1)。
      run_with_timeout 3600 opencode run \
        -m "$MODEL" \
        --print-logs \
        --log-level "$DISPATCH_LOG_LEVEL" \
        ${VARIANT:+--variant "$VARIANT"} \
        ${SERVER_URL:+--attach "$SERVER_URL"} \
        "$FULL_PROMPT" 2>>"$DEBUG_LOG_FILE"
      ;;
    hermes)
      # RESEARCH D2/I3:prompt 先寫 temp file(不用 <(...) process substitution,
      # 避免 /dev/fd pipe 在 node→hermes spawn 邊界失效)。--budget 與外層硬超時同值,
      # 作為 double-safety(hermes --run-budget 3600)。node 絕對路徑支持跨專案派工。
      local hermes_prompt_file
      hermes_prompt_file="$(mktemp /tmp/hermes-prompt-XXXXXX.md)" || exit 127
      printf '%s' "$FULL_PROMPT" > "$hermes_prompt_file"
      run_with_timeout 3600 node "${PROJECT_DIR}/scripts/dispatch/hermes.cjs" dispatch \
        --prompt-file "$hermes_prompt_file" \
        -m "$MODEL" \
        -v "$VARIANT" \
        --in "$TARGET_DIR" \
        --budget 3600 2>>"$DEBUG_LOG_FILE"
      local rc=$?
      rm -f "$hermes_prompt_file" 2>/dev/null || true
      return "$rc"
      ;;
  esac
}

(
  cd "$TARGET_DIR"
  IDLE_SECS="$DISPATCH_IDLE_TIMEOUT" \
  IDLE_LOG_FILES="$LOG_FILE $DEBUG_LOG_FILE" \
  IDLE_MARKER="${LOG_DIR}/.idle-fired" \
  run_soldier
) 2>&1 | tee "$LOG_FILE" || DISPATCH_RC=$?

# Session-id 捕獲(Phase 17):RUNTIME=hermes 時優先從 hermes agent.log 捕獲，
# fallback 到 soldier log 的 HERMES_SESSION_ID 行;opencode 沿用既有 extract_session_id。
RUNTIME_SESSION_ID=""
if [[ "$RUNTIME" == "hermes" ]]; then
  HERMES_AGENT_LOG="$HOME/.hermes/logs/agent.log"
  # 從 hermes agent.log 找本次 dispatch 開始時間後的 session（最後一個 gsd-verifier/executor 等）
  HERMES_SESSION_ID="$(grep "HERMES_SESSION_ID=" "$LOG_FILE" 2>/dev/null | tail -1 | cut -d= -f2)"
  if [[ -z "$HERMES_SESSION_ID" || "$HERMES_SESSION_ID" == ses_unknown* ]]; then
    # fallback: 從 hermes agent.log 找最近 dispatch prompt 的 session_id
    HERMES_SESSION_ID="$(grep "agent.turn_context" "$HERMES_AGENT_LOG" 2>/dev/null | grep "platform=cli" | tail -1 | grep -o 'session=[A-Za-z0-9_-]*' | cut -d= -f2)"
  fi
  RUNTIME_SESSION_ID="${HERMES_SESSION_ID:-ses_unknown-${LOG_TS}}"
fi

if [[ $DISPATCH_RC -ne 0 ]]; then
  [[ $DISPATCH_RC -eq 125 ]] \
    && echo "✗ IDLE TIMEOUT: 日誌已停止增長,判定卡住並提前終止 (${DISPATCH_IDLE_TIMEOUT}s, exit 125)" \
    || { [[ $DISPATCH_RC -eq 124 ]] \
         && echo "✗ TIMEOUT: opencode did not finish within 3600s (exit 124)" \
         || echo "✗ opencode exited with code $DISPATCH_RC"; }
fi
# Continue to liveness checks regardless

echo ""
echo "════════════════════════════════════════════════════════"
echo "  Liveness 檢查 — 確認士兵真的有產出"
echo "════════════════════════════════════════════════════════"

# ---- Liveness 檢查 1:log 檔大小 ----
LOG_SIZE=$(wc -c < "$LOG_FILE" 2>/dev/null || echo 0)
if [[ $LOG_SIZE -eq 0 ]]; then
  echo "✗ FAIL: log 檔 0 bytes — 士兵執行失敗或 process 被殺"
  echo "  檔案: $LOG_FILE"
  echo "  Debug 日誌($(wc -c < "$DEBUG_LOG_FILE" 2>/dev/null || echo 0) bytes): $DEBUG_LOG_FILE"
  # W6:即使 log 0-byte 也要寫 manifest end(歸類 failed,因派工確實跑了但無產出)
  write_manifest_end
  exit 1
else
  echo "✓ log 檔大小: $LOG_SIZE bytes"
  echo "  debug log 大小: $(wc -c < "$DEBUG_LOG_FILE" 2>/dev/null || echo 0) bytes"
  if [[ $DISPATCH_RC -eq 125 || -f "${LOG_DIR}/.idle-fired" ]]; then
    echo "  idle-timeout fired: 派工因日誌停止增長而被提前終止 (${DISPATCH_IDLE_TIMEOUT}s 閾值)"
  fi
fi

# ---- Liveness 檢查 2:server session 數(若有 attach) ----
if [[ -n "$SERVER_URL" ]]; then
  # --max-time 5: 避免 SERVER_URL 無回應導致腳本卡住；失敗時降級為 0
  SESSIONS_AFTER=$(curl -s --max-time 5 "$SERVER_URL/session" 2>/dev/null | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo 0)
  if [[ $SESSIONS_AFTER -gt $SESSIONS_BEFORE ]]; then
    SESSION_DIFF=$((SESSIONS_AFTER - SESSIONS_BEFORE))
    echo "✓ server session: $SESSIONS_BEFORE → $SESSIONS_AFTER (+$SESSION_DIFF)"
    echo "  派工已上線至 shared server"
  else
    echo "⚠️  server session 無增加: $SESSIONS_BEFORE → $SESSIONS_AFTER"
    echo "  (可能: --attach 不起作用,或派工還未產出 session)"
  fi
fi

echo ""
echo "════════════════════════════════════════════════════════"
echo "  士兵回報 — 以下是軍師需要讀的兩樣東西"
echo "════════════════════════════════════════════════════════"

# ---- 軍師驗收材料 1:git diff 摘要 ----
echo ""
echo "── git diff --stat(軍師看改了什麼)──────────────────────"
# --ignore-all-space 加速大型 diff；失敗時顯示降級訊息而非卡住
git -C "$TARGET_DIR" diff --stat --ignore-all-space "${GIT_BEFORE}" HEAD 2>/dev/null || echo "（git diff 逾時或失敗）"
echo ""
echo "── 新增的提交 ───────────────────────────────────────────"
git -C "$TARGET_DIR" log --oneline "${GIT_BEFORE}..HEAD" 2>/dev/null || echo "（無新提交,或士兵未自動 commit）"

# ---- 越界檢查(扣掉 OpenCode 自我改寫白名單)----
# OpenCode 每次啟動會自動改寫自己的這些檔,不是士兵的越界,需排除以免假警報
echo ""
echo "── 越界檢查(士兵有沒有動非預期的檔)────────────────────"
OPENCODE_SELF='\.opencode/opencode\.json|\.opencode/package\.json|\.opencode/.*\.lock|\.planning/soldier-logs/'
STRAY="$(git -C "$TARGET_DIR" diff --name-only "${GIT_BEFORE}" HEAD 2>/dev/null | grep -Ev "$OPENCODE_SELF" || true)"
STRAY_UNSTAGED="$(git -C "$TARGET_DIR" diff --name-only 2>/dev/null | grep -Ev "$OPENCODE_SELF" || true)"
ALL_STRAY="$(printf '%s\n%s\n' "$STRAY" "$STRAY_UNSTAGED" | sort -u | grep -v '^$' || true)"
if [[ -n "$ALL_STRAY" ]]; then
  echo "$ALL_STRAY" | sed 's/^/  改動: /'
  echo "  （以上為士兵實際觸及的檔,已自動排除 OpenCode 自我改寫;請軍師確認都在 PLAN 範圍內）"
else
  echo "  ✓ 無改動,或僅 OpenCode 自我改寫(已排除)"
fi

# ---- 軍師驗收材料 2:產出檔案路徑(依 MODE 找不同的檔)----
# 注意:log 檔內容可能大量夾雜 \r(進度覆寫符),用 tail 人工檢查行數會誤判
# 成「卡住」——判斷是否真的完成,以下面的「檔案是否存在」+ git log 為準,
# 不要單憑 tail 看 log 判斷派工死活。
echo ""
if [[ "$MODE" == "plan" ]]; then
  echo "── 士兵產出的 PLAN.md(軍師讀結論)───────────────────────"
  PLAN_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name '*-PLAN.md' 2>/dev/null | sort)"
  if [[ -n "$PLAN_FILES" ]]; then
    echo "$PLAN_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 PLAN.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
elif [[ "$MODE" == "check" ]]; then
  echo "── 士兵產出的 PLAN-CHECK.md(軍師讀結論)─────────────────"
  CHECK_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name '*-PLAN-CHECK*.md' 2>/dev/null | sort)"
  if [[ -n "$CHECK_FILES" ]]; then
    echo "$CHECK_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 PLAN-CHECK.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
elif [[ "$MODE" == "revise" ]]; then
  echo "── 修訂後的 PLAN.md(軍師看 git diff 確認修法)────────────"
  PLAN_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name '*-PLAN.md' 2>/dev/null | sort)"
  if [[ -n "$PLAN_FILES" ]]; then
    echo "$PLAN_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 PLAN.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
elif [[ "$MODE" == "research" ]]; then
  echo "── 士兵產出的 RESEARCH.md(軍師讀結論)────────────────────"
  RESEARCH_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" \
    -name "*-RESEARCH.md" 2>/dev/null | sort)"
  if [[ -n "$RESEARCH_FILES" ]]; then
    echo "$RESEARCH_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 RESEARCH.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
elif [[ "$MODE" == "code-review" ]]; then
  echo "── 士兵產出的 REVIEW.md(軍師讀結論)──────────────────────"
  REVIEW_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name '*-REVIEW*.md' 2>/dev/null | sort)"
  if [[ -n "$REVIEW_FILES" ]]; then
    echo "$REVIEW_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 REVIEW.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
elif [[ "$MODE" == "verify" ]]; then
  echo "── 士兵產出的 VERIFICATION.md(軍師讀結論)────────────────"
  VERIFY_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" \( -name '*-VERIFICATION.md' -o -name 'VERIFICATION.md' \) 2>/dev/null | sort)"
  if [[ -n "$VERIFY_FILES" ]]; then
    echo "$VERIFY_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 VERIFICATION.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
elif [[ "$MODE" == "pattern-map" ]]; then
  echo "── 士兵產出的 PATTERNS.md(軍師讀結論)───────────────────"
  PATTERN_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" \
    -name '*-PATTERNS.md' 2>/dev/null | sort)"
  if [[ -n "$PATTERN_FILES" ]]; then
    echo "$PATTERN_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 PATTERNS.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
else
  # execute mode
  echo "── 士兵產出的 SUMMARY.md(軍師讀結論)────────────────────"
  SUMMARY="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" -name '*-SUMMARY.md' 2>/dev/null | head -1)"
  if [[ -n "$SUMMARY" ]]; then
    echo "找到: ${SUMMARY#$PROJECT_DIR/}"
  else
    echo "（未找到 Phase ${PHASE} 的 SUMMARY.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
fi

echo ""
echo ""
echo "════════════════════════════════════════════════════════"
echo "  下一步(軍師):"
if [[ "$MODE" == "plan" ]]; then
  echo "    1. 讀上面的 PLAN.md + git log 確認 requirements 覆蓋完整"
  echo "    2. 有疑慮才深入看 log 或特定檔案"
  echo "    3. 滿意 → MODE=check $0 ${PHASE} 驗證,再 /gsd:execute-phase ${PHASE}"
elif [[ "$MODE" == "research" ]]; then
  echo "    1. 讀上面產出的 RESEARCH.md + git log"
  echo "    2. 有疑慮才深入看 log 或特定檔案"
  echo "    3. 滿意 → MODE=plan $0 ${PHASE}"
elif [[ "$MODE" == "check" ]]; then
  echo "    1. 讀上面的 PLAN-CHECK.md,看有沒有 blocker"
  echo "    2. 0 blocker → 直接執行;有 warning → 視情況先修 PLAN.md 再執行"
  echo "    3. 有 blocker → MODE=revise $0 ${PHASE} 自動修訂,再 MODE=check 重新驗證"
  echo "    4. 滿意 → $0 ${PHASE}(execute mode)"
elif [[ "$MODE" == "revise" ]]; then
  echo "    1. 讀 git diff 確認 PLAN.md 的修法符合 PLAN-CHECK.md 的 fix_hint"
  echo "    2. 有疑慮才深入看 log 或特定檔案"
  echo "    3. 滿意 → MODE=check $0 ${PHASE} 重新驗證,確認 blocker 歸零"
elif [[ "$MODE" == "code-review" ]]; then
  echo "    1. 讀上面的 REVIEW.md,看有沒有 CRITICAL/HIGH"
  echo "    2. 0 CRITICAL/HIGH → 可以 merge;有的話先修再重跑 code-review"
  echo "    3. 滿意 → MODE=verify $0 ${PHASE} 做最終 goal-backward 驗證"
elif [[ "$MODE" == "verify" ]]; then
  echo "    1. 讀上面的 VERIFICATION.md,看每條 success criterion 的 verdict"
  echo "    2. 全部 PASS → phase 完成,可以 commit+push、進下一個 phase"
  echo "    3. 有 FAIL → 依報告裡的 Recommendation 修復,再重跑 MODE=verify"
elif [[ "$MODE" == "pattern-map" ]]; then
  echo "    1. 讀上面產出的 PATTERNS.md + git log"
  echo "    2. 有疑慮才深入看 log 或特定檔案"
  echo "    3. 滿意 → MODE=plan $0 ${PHASE}"
else
  echo "    1. 讀上面的 SUMMARY.md + git diff 驗收"
  echo "    2. 有疑慮才深入看 log 或特定檔案"
  echo "    3. 滿意 → /gsd:verify-work ${PHASE}"
fi
echo ""
if [[ -n "$SERVER_URL" ]]; then
  echo "  可視化(實時監看 session):"
  echo "    終端 1: curl -s $SERVER_URL/session | jq '.[] | {title, time}' | head"
  echo "    終端 2: opencode attach $SERVER_URL"
  echo "    終端 3: tail -f $LOG_FILE"
  echo "    終端 4: tail -f $DEBUG_LOG_FILE"
else
  echo "  可視化(本地 log):"
  echo "    tail -f $LOG_FILE"
  echo "    tail -f $DEBUG_LOG_FILE"
fi
echo "════════════════════════════════════════════════════════"

# ---- 回傳派工結果(供 retry wrapper / 呼叫方判斷成敗)----
# 之前這裡一律隱式 exit 0,即使 opencode 失敗也傳 0,retry wrapper 因而
# 無法偵測失敗。現在把 DISPATCH_RC 傳出去:成功=0,逾時=124,其他=opencode exit code。
# 寫入 manifest end 段(含 summary_md / session id / status;Phase 9 R2/R3)後再回傳。
write_manifest_end
exit "$DISPATCH_RC"
