---
phase: 17
type: analysis
title: "Refactor 分析 — gsd-dispatch 拆分規格"
date: 2026-09-04
---

# Refactor 分析：gsd-dispatch 拆分規格

本文件精確說明 Phase 18 重構的內容：
- `gsd-dispatch-hermes.sh` 要什麼、不要什麼
- `gsd-dispatch-opencode.sh` 要還原什麼

---

## 參考基線

### hermes-check（Hermes 官方腳本，88 行）

```bash
# ~/.hermes/scripts/hermes-check 核心模式
USER_MSG="$(cat "$PROMPT_FILE")"
RESULT=$(hermes chat -q "$USER_MSG" --model "$MODEL" --max-turns 3 --quiet 2>&1)
# ANSI 清理
RESULT=$(echo "$RESULT" | sed -E 's/\x1b\[[0-9;]*m//g')
echo "$RESULT" > "$OUTPUT_FILE"
```

特點：
- 不用 Node.js 適配器
- 不需要 idle watcher
- 所有輸出用 shell 變數捕獲（`2>&1`），不需要 tee 到 LOG_FILE
- 29 行實際邏輯（去掉變數定義和幫助文字）

### gsd-dispatch.sh hermes 分岔現況（Phase 17 後）

- `run_soldier()` 中有 `if [[ "$RUNTIME" == "hermes" ]]` 分岔
- 分岔呼叫 `node scripts/dispatch/hermes.cjs`（Node.js 適配層）
- hermes.cjs 有 30s heartbeat（idle watcher workaround）
- hermes.cjs 改 stderr capture（`stdio: ['ignore', 'pipe', 'pipe']`）
- `read_hermes_config_model()` 讀 `~/.hermes/config.yaml`
- session ID 有兩個 fallback 路徑（stdout/stderr 捕獲 + agent.log 讀取）
- Telegram alert 有 `if [[ "$RUNTIME" == "hermes" ]]` 條件

---

## 1. gsd-dispatch-hermes.sh — 要什麼

### 1.1 必要功能（從 gsd-dispatch.sh 移植）

| 功能 | 原位置 | 移植方式 |
|------|--------|---------|
| Phase/Mode 解析 | gsd-dispatch.sh:50-120 | 直接複製（PHASE、MODE、VARIANT） |
| Manifest 寫入（start） | gsd-dispatch.sh:600-650 | 直接複製（dispatch_id、timestamp_start 等） |
| Manifest 寫入（end） | gsd-dispatch.sh:850-900 | 直接複製（exit_code、duration、status） |
| Prompt 建構 | gsd-dispatch.sh:300-400 | 直接複製（build_prompt 函數） |
| Phase context 讀取 | gsd-dispatch.sh:250-300 | 直接複製（讀 CONTEXT.md、PLAN.md 等） |
| Telegram alert | gsd-dispatch.sh:920-950 | 直接複製（不含 RUNTIME 條件） |
| Git before/after 記錄 | gsd-dispatch.sh:800-830 | 直接複製 |

### 1.2 Hermes 原生核心（新寫，不從 gsd-dispatch.sh 繼承）

```bash
run_soldier_hermes() {
  local PROMPT_FILE="$1"
  local OUTPUT_FILE="$2"
  
  # 從 ~/.hermes/config.yaml 讀取 model
  local MODEL
  MODEL=$(python3 -c "
import re
with open('$HOME/.hermes/config.yaml') as f:
    m = re.search(r'^\s*default:\s*(\S+)', f.read(), re.MULTILINE)
    if m: print(m.group(1))
" 2>/dev/null || echo "agnes-2.5-flash")
  
  # 直接呼叫 hermes chat（bash，不經 Node.js）
  RESULT=$(hermes chat \
    --quiet \
    --source tool \
    --max-turns "${MAX_TURNS:-50}" \
    --model "$MODEL" \
    "$(cat "$PROMPT_FILE")" 2>&1)
  
  # ANSI 清理
  RESULT=$(echo "$RESULT" | sed -E 's/\x1b\[[0-9;]*m//g')
  
  # 寫出結果
  echo "$RESULT" > "$OUTPUT_FILE"
}
```

### 1.3 Session ID 捕獲（hermes 原生方式）

```bash
get_hermes_session_id() {
  # 方法 1：從 RESULT 字串捕獲
  local sid
  sid=$(echo "$RESULT" | grep -o 'session_id: [A-Za-z0-9_-]*' | head -1 | awk '{print $2}')
  
  # 方法 2：從 agent.log 讀取（fallback）
  if [[ -z "$sid" ]]; then
    sid=$(grep "agent.turn_context" "$HOME/.hermes/logs/agent.log" 2>/dev/null \
      | grep "platform=cli" | tail -1 \
      | grep -o 'session=[A-Za-z0-9_-]*' | cut -d= -f2)
  fi
  
  echo "${sid:-ses_unknown-$(date +%s)}"
}
```

### 1.4 完整腳本結構

```
gsd-dispatch-hermes.sh
├── 參數解析（PHASE、MODE、VARIANT、MODEL override）
├── 環境驗證（hermes 是否安裝、~/.hermes/config.yaml 是否存在）
├── Phase/Mode context 讀取（CONTEXT.md、PLAN.md、ROADMAP.md）
├── Prompt 建構（build_prompt 函數，與 opencode 版共用邏輯）
├── Manifest 初始化（dispatch_id、timestamp_start）
├── run_soldier_hermes()（核心：直接 bash 呼叫 hermes chat）
├── Session ID 捕獲（從 RESULT 或 agent.log）
├── Manifest 完成（timestamp_end、exit_code、status、session_id）
├── Git after 記錄
└── Telegram alert（成功/失敗）
```

估計行數：200-250 行（vs 現有 gsd-dispatch.sh 的 1000+ 行）

---

## 2. gsd-dispatch-hermes.sh — 不要什麼

### 2.1 明確排除（OpenCode 專用機制）

| 機制 | 原因 |
|------|------|
| **idle watcher** | hermes `--quiet` 不寫 stdout/stderr；監控無效 |
| **30s heartbeat** | 是 idle watcher 的 workaround；根本不需要 |
| **Node.js 適配器（hermes.cjs）** | bash 直接呼叫 `hermes chat` 更簡單 |
| **stdio: ['ignore', 'pipe', 'pipe']** | Node.js 的東西；bash 不適用 |
| **tee LOG_FILE** | hermes 無 stdout 輸出；tee 到空檔案沒意義 |
| **debug.log 獨立分流** | hermes 的 debug 輸出在 agent.log；不需要第二個 debug file |
| **opencode `--print-logs --log-level DEBUG`** | opencode 旗標，hermes 不認識 |
| **read_opencode_config_model()** | 讀 opencode JSON，格式不兼容 |
| **RUNTIME 驗證邏輯** | 這個腳本就是 hermes，不需要驗證 RUNTIME |
| **opencode 伺服器 URL** | hermes 不需要伺服器 URL |

### 2.2 暫不包含（未來 Phase 可加）

- `hermes kanban` 整合（OTLP 監控）
- 多機器 dispatch（VM → hermes remote）
- 真正的 streaming 輸出（目前全部等 hermes 完成後輸出）

---

## 3. gsd-dispatch-opencode.sh — 要還原什麼

### 3.1 還原（移除 hermes 分岔）

以下是 Phase 17 commit `e2e18bd` 引入的 hermes 相關代碼，要從 opencode 版本移除：

#### 移除：read_hermes_config_model()

```bash
# 刪除整個函數（gsd-dispatch.sh 約 180-200 行）
read_hermes_config_model() {
  local config_file="$HOME/.hermes/config.yaml"
  if [[ -f "$config_file" ]]; then
    python3 -c "..." 2>/dev/null || true
  fi
}
```

#### 移除：Model 選擇的 RUNTIME 條件

```bash
# 現在（有 hermes 分岔）：
if [[ "$RUNTIME" == "hermes" ]]; then
  HERMES_CONFIG_MODEL="$(read_hermes_config_model)"
  MODEL="${HERMES_CONFIG_MODEL:-$DEFAULT_MODEL}"
else
  OPENCODE_CONFIG_MODEL="$(read_opencode_config_model)"
  MODEL="${OPENCODE_CONFIG_MODEL:-$DEFAULT_MODEL}"
fi

# 還原為（opencode only）：
OPENCODE_CONFIG_MODEL="$(read_opencode_config_model)"
MODEL="${MODEL:-${OPENCODE_CONFIG_MODEL:-$DEFAULT_MODEL}}"
```

#### 移除：run_soldier() 中的 hermes 分岔

```bash
# 現在（有 hermes 分岔）：
if [[ "$RUNTIME" == "hermes" ]]; then
  node scripts/dispatch/hermes.cjs "$prompt_file" "$LOG_FILE" "$VARIANT" "$MODEL"
else
  opencode run --model "$MODEL" ...
fi

# 還原為（opencode only）：
opencode run --model "$MODEL" ...
```

#### 移除：session ID 的 hermes fallback

```bash
# 刪除這段（只在 hermes 情況下有用）：
if [[ -z "$HERMES_SESSION_ID" || "$HERMES_SESSION_ID" == ses_unknown* ]]; then
  HERMES_AGENT_LOG="$HOME/.hermes/logs/agent.log"
  HERMES_SESSION_ID="$(grep "agent.turn_context" "$HERMES_AGENT_LOG" 2>/dev/null \
    | grep "platform=cli" | tail -1 \
    | grep -o 'session=[A-Za-z0-9_-]*' | cut -d= -f2)"
fi
```

#### 移除：Telegram alert 的 RUNTIME 條件

```bash
# 移除 if [[ "$RUNTIME" == "hermes" ]] 條件，回到統一 alert 邏輯
```

#### 移除：RUNTIME 早期設置（或保留但不作任何影響）

```bash
# 可以保留 RUNTIME="${RUNTIME:-opencode}" 但移除所有 if [[ "$RUNTIME" == "hermes" ]] 分岔
```

### 3.2 保持不變（opencode 原有功能）

| 功能 | 狀態 |
|------|------|
| idle watcher（LOG_FILE 監控） | ✅ 保留，opencode 需要 |
| `opencode run --print-logs --log-level DEBUG` | ✅ 保留 |
| tee LOG_FILE + debug.log 分流 | ✅ 保留 |
| read_opencode_config_model() | ✅ 保留 |
| 所有現有測試（test-gsd-dispatch.sh） | ✅ 必須全部繼續通過 |
| manifest schema | ✅ 保留（向下兼容） |
| gsd-dispatch-finalize.sh | ✅ 不動 |
| gsd-dispatch-debug.sh | ✅ 不動 |

---

## 4. gsd-dispatch.sh 的命運

### 選項 A：刪除

直接刪除，要求所有人改用 `gsd-dispatch-opencode.sh` 或 `gsd-dispatch-hermes.sh`。
- 破壞性更改；ROADMAP.md 和所有文件裡的範例都要更新

### 選項 B：保留為 Shim

```bash
#!/usr/bin/env bash
# gsd-dispatch.sh — shim，路由到正確腳本
RUNTIME="${RUNTIME:-opencode}"
SCRIPT_DIR="$(dirname "$0")"

case "$RUNTIME" in
  hermes)
    exec "$SCRIPT_DIR/gsd-dispatch-hermes.sh" "$@"
    ;;
  opencode|*)
    exec "$SCRIPT_DIR/gsd-dispatch-opencode.sh" "$@"
    ;;
esac
```

優點：向下兼容所有現有命令（所有文件不用改）
缺點：多一層間接，使用者可能繼續依賴這個 shim 而不是直接用正確的腳本

**推薦：選項 B（保留 shim）**。
理由：ROADMAP、QUICK-GUIDE、技能腳本裡有大量 `gsd-dispatch.sh` 引用。shim 讓遷移零摩擦，可以在之後某個 phase 再正式棄用。

---

## 5. hermes.cjs 的命運

Phase 17 引入的 `scripts/dispatch/hermes.cjs` 在新架構下不再被 `gsd-dispatch-hermes.sh` 呼叫。

選項：
1. **保留但不使用**：git history 保留，但不被任何腳本呼叫
2. **移到 archive**：移至 `scripts/dispatch/archive/hermes.cjs`
3. **刪除**：乾淨，但丟失 Phase 17 的工作成果

**推薦：保留但不使用**（Phase 18 初期）。
理由：hermes.cjs 的 session capture 邏輯（regex、fallback）值得保留為參考，同時可以觀察新的純 bash 版本是否需要它的某些功能。在 Phase 18 驗證通過後再決定刪除。

---

## 6. 測試策略

### 現有測試

```bash
# 必須全部通過（opencode 功能不能退步）
bash tests/test-gsd-dispatch.sh          # 目前 ~58+ assertions
bash tests/test-gsd-dispatch-finalize.sh # 目前 ~8 assertions
```

### 新增測試

```bash
# tests/test-gsd-dispatch-hermes.sh（新建）
# 測試 gsd-dispatch-hermes.sh 的：
# - 參數解析
# - Model 讀取（~/.hermes/config.yaml）
# - run_soldier_hermes() dry-run
# - Session ID 捕獲 fallback
# - Manifest 寫入格式
```

---

## 7. 實施順序（Phase 18）

1. 建立 `gsd-dispatch-hermes.sh`（全新，參考 hermes-check 模式）
2. 建立 `gsd-dispatch-opencode.sh`（複製 gsd-dispatch.sh，移除 hermes 分岔）
3. 修改 `gsd-dispatch.sh` 為 shim
4. 跑現有測試套件確認 opencode 功能不退步
5. 建立新的 hermes 測試套件
6. ⏳ 用真實 hermes dispatch 驗證（`RUNTIME=hermes MODE=verify`）→ **defer 到 Phase 19**（見 Phase 18 CONTEXT D6 Option B CHOSEN）
7. 更新文件（ROADMAP.md 已更新、QUICK-GUIDE、DEVELOPMENT-WORKFLOW）
