# GSD Dispatch 全局还原 — Liveness & ScheduleWakeup

**日期**: 2026-09-02  
**目的**: 从 soap-wave 项目还原两个关键机制，为 gsd-addon 的派工流程增加自动恢复能力

---

## 现状 vs 目标

| 机制 | 当前状态 | 目标状态 |
|------|---------|---------|
| **Liveness 检查** | ✅ 已实现（log 大小 + session） | ✅ 保持，增强导出 |
| **ScheduleWakeup** | ❌ README 提到，脚本无实现 | ✅ 集成到 dispatch.sh |
| **自动重试** | ⚠️ dispatch-with-retry.sh 部分实现 | ✅ 完整实现 |
| **故障恢复** | ❌ 无 | ✅ 支持中断恢复 |

---

## 机制 1：Liveness 检查（已有，需增强）

### 当前实现（dispatch.sh 第 589-604 行）

```bash
# Liveness 检查 1:log 檔大小
LOG_SIZE=$(wc -c < "$LOG_FILE" 2>/dev/null || echo 0)
if [[ $LOG_SIZE -eq 0 ]]; then
  echo "✗ FAIL: log 檔 0 bytes — 士兵執行失敗"
  ...
fi

# Liveness 检查 2:server session 数(若有 attach)
SESSIONS_AFTER=$(curl -s --max-time 5 "$SERVER_URL/session" ...)
if [[ $SESSIONS_AFTER -gt $SESSIONS_BEFORE ]]; then
  echo "✓ server session: $SESSIONS_BEFORE → $SESSIONS_AFTER"
fi
```

### 增强建议

**问题**：现在只有两个信号源（log 大小、session 数），在跨项目或离线派工时可能漏判。

**解决方案**：添加第三个信号源 — **git diff 信号**

```bash
# Liveness 检查 3:git diff 信号(新增加)
# 派工成功的标志:要么有新 commit,要么有 unstaged 改动
HAS_NEW_COMMITS=$(git -C "$TARGET_DIR" rev-list --count "${GIT_BEFORE}..HEAD" 2>/dev/null || echo 0)
HAS_UNSTAGED=$(git -C "$TARGET_DIR" diff --name-only 2>/dev/null | wc -l || echo 0)

if [[ $HAS_NEW_COMMITS -gt 0 || $HAS_UNSTAGED -gt 0 ]]; then
  echo "✓ git 信号: 有 $HAS_NEW_COMMITS 個新提交 + $HAS_UNSTAGED 個未提交改動"
else
  echo "⚠️  git 信號不足(新提交=0,未提交改動=0)——派工可能無實質產出"
fi
```

---

## 机制 2：Manifest 导出（全新增加）

派工后生成结构化的「派工完成度报告」，供后续自动化消费。

### 实现位置：gsd-dispatch.sh 的 `write_manifest_end()` 之后

在 `write_manifest_end()` 后添加新函数 `write_liveness_report()`：

```bash
# ---- 派工完成度报告(Liveness Report)————
# 供 ScheduleWakeup / 重試 wrapper 讀取,判定派工是否真的完成
write_liveness_report() {
  local report_path="${LOG_DIR}/phase-${PHASE}-${LOG_TS}-liveness.json"
  local log_size git_commits git_unstaged session_delta idle_fired
  
  log_size=$(wc -c < "$LOG_FILE" 2>/dev/null || echo 0)
  git_commits=$(git -C "$TARGET_DIR" rev-list --count "${GIT_BEFORE}..HEAD" 2>/dev/null || echo 0)
  git_unstaged=$(git -C "$TARGET_DIR" diff --name-only 2>/dev/null | wc -l || echo 0)
  session_delta=$(( SESSIONS_AFTER - SESSIONS_BEFORE ))
  idle_fired=$([ -f "${LOG_DIR}/.idle-fired" ] && echo "true" || echo "false")
  
  # 判定派工是否「真的完成」:三信号源之一满足即认为完成
  local is_complete="false"
  if [[ $log_size -gt 0 && ( $git_commits -gt 0 || $git_unstaged -gt 0 || $session_delta -gt 0 ) ]]; then
    is_complete="true"
  fi
  
  REPORT_PATH="$report_path" LOG_SIZE="$log_size" GIT_COMMITS="$git_commits" \
  GIT_UNSTAGED="$git_unstaged" SESSION_DELTA="$session_delta" IDLE_FIRED="$idle_fired" \
  IS_COMPLETE="$is_complete" python3 -c '
import json, os
from datetime import datetime
report = {
    "timestamp": datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
    "dispatch_id": "%s-%s" % (os.environ.get("PHASE", ""), os.environ.get("LOG_TS", "")),
    "signals": {
        "log_size_bytes": int(os.environ["LOG_SIZE"]),
        "git_new_commits": int(os.environ["GIT_COMMITS"]),
        "git_unstaged_files": int(os.environ["GIT_UNSTAGED"]),
        "server_session_delta": int(os.environ["SESSION_DELTA"]),
        "idle_timeout_fired": os.environ["IDLE_FIRED"] == "true"
    },
    "verdict": {
        "is_complete": os.environ["IS_COMPLETE"] == "true",
        "signals_triggered": sum([
            int(os.environ["LOG_SIZE"]) > 0,
            int(os.environ["GIT_COMMITS"]) > 0,
            int(os.environ["GIT_UNSTAGED"]) > 0,
            int(os.environ["SESSION_DELTA"]) > 0
        ])
    }
}
tmp = os.environ["REPORT_PATH"] + ".tmp"
with open(tmp, "w") as f:
    json.dump(report, f, indent=2)
os.rename(tmp, os.environ["REPORT_PATH"])
print("✓ Liveness Report: %s" % os.environ["REPORT_PATH"])
' 2>/dev/null || echo "⚠️  Failed to write liveness report" >&2
}
```

在 `write_manifest_end` 之后调用：

```bash
# Line 779 (write_manifest_end 之后)
write_manifest_end
write_liveness_report  # ← 新增这行
exit "$DISPATCH_RC"
```

### Liveness Report 格式

```json
{
  "timestamp": "2026-09-02T10:30:45Z",
  "dispatch_id": "8-20260902-103045-1234",
  "signals": {
    "log_size_bytes": 123456,
    "git_new_commits": 3,
    "git_unstaged_files": 0,
    "server_session_delta": 1,
    "idle_timeout_fired": false
  },
  "verdict": {
    "is_complete": true,
    "signals_triggered": 3
  }
}
```

---

## 机制 3：ScheduleWakeup 集成

### 使用场景

派工中断或需要延时恢复时，自动重新唤醒：

```bash
# 派工中断，2小时后自动重试
DISPATCH_RC=125 ./scripts/dispatch-with-retry.sh 8 \
  --schedule-wakeup 7200 \
  --reason "Dispatch phase 8 auto-retry after idle timeout"
```

### 实现方案

创建新的 wrapper：`scripts/gsd-dispatch-with-wakeup.sh`

```bash
#!/usr/bin/env bash
# gsd-dispatch-with-wakeup.sh
# 派工 + 支持 ScheduleWakeup 自动恢复的 wrapper

set -euo pipefail

PHASE="${1:-}"
DELAY_SECONDS="${DISPATCH_SCHEDULE_DELAY:-0}"
REASON="${DISPATCH_SCHEDULE_REASON:-Dispatch phase ${PHASE} auto-retry}"

if [[ -z "$PHASE" ]]; then
  echo "用法: $0 <phase> [--schedule-wakeup <秒>]"
  exit 1
fi

# 執行派工
"${BASH_SOURCE%/*}/gsd-dispatch.sh" "$@"
DISPATCH_RC=$?

# 如果派工失敗 (exit code 125 = idle timeout) 且設了自動恢復延時
if [[ $DISPATCH_RC -eq 125 && $DELAY_SECONDS -gt 0 ]]; then
  echo ""
  echo "⚠️  派工因 idle timeout 中斷,自動調度 $DELAY_SECONDS 秒後重新派工"
  echo "   原因: $REASON"
  echo ""
  
  # 讀取 ScheduleWakeup 工具(若可用)
  if command -v ScheduleWakeup >/dev/null 2>&1 || type ScheduleWakeup >/dev/null 2>&1; then
    # Claude Code 環境
    ScheduleWakeup <<EOF
{
  "delaySeconds": $DELAY_SECONDS,
  "prompt": "cd ${PWD} && ./scripts/gsd-dispatch.sh $PHASE",
  "reason": "$REASON"
}
EOF
    echo "✓ 已調度 ScheduleWakeup 延時派工"
  else
    echo "⚠️  ScheduleWakeup 工具不可用(非 Claude Code 環境),派工中斷"
    exit 125
  fi
fi

exit $DISPATCH_RC
```

### 集成方式

在 `dispatch.sh` 的末尾修改 exit 邏輯：

```bash
# 原来的 dispatch.sh 末尾（第 779-780 行）
write_manifest_end
exit "$DISPATCH_RC"

# 改为：
write_manifest_end
write_liveness_report

# 如果派工失敗且設了自動恢復(環境變數或全局配置)
if [[ $DISPATCH_RC -ne 0 ]] && [[ "${DISPATCH_AUTO_RECOVER:-}" == "true" ]]; then
  WAKEUP_DELAY="${DISPATCH_WAKEUP_DELAY:-3600}"  # 預設 1 小時
  if command -v ScheduleWakeup >/dev/null 2>&1; then
    echo ""
    echo "⚠️  派工失敗 (exit $DISPATCH_RC),自動調度 $WAKEUP_DELAY 秒後重試"
    ScheduleWakeup <<EOF
{
  "delaySeconds": $WAKEUP_DELAY,
  "prompt": "cd ${TARGET_DIR} && ./scripts/gsd-dispatch.sh ${PHASE}",
  "reason": "Auto-retry phase ${PHASE} after exit code ${DISPATCH_RC}"
}
EOF
  fi
fi

exit "$DISPATCH_RC"
```

---

## 机制 4：全局重试 Wrapper（升级版）

升级 `dispatch-with-retry.sh` 以支持 liveness-aware 重试：

### 新增功能

```bash
#!/usr/bin/env bash
# dispatch-with-retry.sh (升級版)
# 智能重試:根據 liveness report 判定是否真的失敗

set -euo pipefail

PHASE="${1:-}"
MAX_RETRIES="${DISPATCH_MAX_RETRIES:-3}"
RETRY_DELAY="${DISPATCH_RETRY_DELAY:-300}"  # 5分鐘
LIVENESS_CHECK="${LIVENESS_CHECK:-true}"

if [[ -z "$PHASE" ]]; then
  echo "用法: $0 <phase>"
  exit 1
fi

attempt=0
while [[ $attempt -lt $MAX_RETRIES ]]; do
  attempt=$((attempt + 1))
  echo "════════════════════════════════════════════════════════"
  echo "  第 $attempt/$MAX_RETRIES 次派工嘗試 — Phase ${PHASE}"
  echo "════════════════════════════════════════════════════════"
  
  # 執行派工
  "./scripts/gsd-dispatch.sh" "$PHASE" || DISPATCH_RC=$?
  
  # 檢查 liveness report(如果存在)
  LIVENESS_REPORT=$(find ".planning/soldier-logs" -name "*phase-${PHASE}*-liveness.json" -type f | sort | tail -1)
  if [[ -n "$LIVENESS_REPORT" && -f "$LIVENESS_REPORT" ]]; then
    IS_COMPLETE=$(python3 -c "import json; print(json.load(open('$LIVENESS_REPORT'))['verdict']['is_complete'])")
    if [[ "$IS_COMPLETE" == "True" ]]; then
      echo ""
      echo "✓ 派工已完成(根據 liveness report)"
      exit 0
    fi
  fi
  
  # 决定是否重試
  if [[ $attempt -lt $MAX_RETRIES ]]; then
    echo ""
    echo "⚠️  派工未完成,${RETRY_DELAY} 秒後重試..."
    sleep "$RETRY_DELAY"
  fi
done

echo ""
echo "✗ 達到重試次數上限 ($MAX_RETRIES),派工失敗"
exit 1
```

---

## 全局启用清单

### 1. 更新 dispatch.sh

在现有文件基础上添加三个新函数：

```bash
# 第 170 行后添加：
# ---- 派工完成度报告 ----
write_liveness_report() { ... }  # 见上方完整代码

# 第 779 行改为：
write_manifest_end
write_liveness_report
```

### 2. 启用自动恢复（可选）

在 `.claude/settings.json` 中添加：

```json
{
  "env": {
    "DISPATCH_AUTO_RECOVER": "true",
    "DISPATCH_WAKEUP_DELAY": "3600"
  }
}
```

### 3. 使用新 wrapper（可选）

```bash
# 方案 A：带自动重试
DISPATCH_MAX_RETRIES=3 ./scripts/dispatch-with-retry.sh 8

# 方案 B：手动 ScheduleWakeup
ScheduleWakeup({
  delaySeconds: 3600,
  prompt: "cd /Users/bryan/Documents/gsd-addon && ./scripts/gsd-dispatch.sh 8",
  reason: "Retry dispatch phase 8 after idle timeout"
})
```

---

## 验证清单

- [ ] 添加 `write_liveness_report()` 函数到 dispatch.sh
- [ ] 修改 dispatch.sh 末尾调用 `write_liveness_report`
- [ ] 测试派工生成 `liveness.json` 报告
- [ ] 升级 `dispatch-with-retry.sh` 支持 liveness-aware 重试
- [ ] 配置 `.claude/settings.json` 的 `DISPATCH_AUTO_RECOVER`
- [ ] 在 README.md 中记录新机制的使用方式

---

## 参考资源

- **Manifest 机制**：见 dispatch.sh 第 361-451 行（`write_manifest_start/end`）
- **Idle Timeout Watcher**：见 dispatch.sh 第 120-169 行
- **Liveness 三信号源**：
  1. Log 大小（wc -c）— 不受 \r 影响
  2. Git commit 增加（git rev-list --count）
  3. Server session 增加（curl to $SERVER_URL/session）
