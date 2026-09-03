# GSD Dispatch Quick Guide

Complete reference for using `gsd-dispatch.sh` and the Claude Code skill integration.

---

## 📋 Table of Contents

1. [Quick Start](#quick-start)
2. [Modes](#modes)
3. [Using with Claude Code](#using-with-claude-code)
4. [Model & Reasoning Configuration](#model--reasoning-configuration)
5. [Cross-Project Dispatch](#cross-project-dispatch)
6. [Advanced Options](#advanced-options)
7. [Troubleshooting](#troubleshooting)
8. [Examples](#examples)
9. [Hermes Runtime](#hermes-runtime-phase-18)

---

## Quick Start

### Most Common Use Case: Execute a Phase

```bash
# Execute phase 11
MODE=execute ./scripts/gsd-dispatch.sh 11

# Execute phase 16 with cheap reasoning
MODE=execute VARIANT=minimal ./scripts/gsd-dispatch.sh 16

# Execute phase 16.1 (decimal version)
MODE=execute ./scripts/gsd-dispatch.sh 16.1
```

**Result**: Dispatch runs as a background soldier agent, logs go to `.planning/soldier-logs/phase-11-*.log`

---

## Modes

Each mode requires explicit `MODE=<value>`:

| Mode | Purpose | Output | Use Case |
|------|---------|--------|----------|
| `research` | Research implementation approach | RESEARCH.md | Before planning phase |
| `plan` | Create PLAN.md | PLAN.md + dependencies | After research |
| `check` | Validate plan quality | PLAN-CHECK.md | After plan generation |
| `revise` | Revise plan based on checks | PLAN.md (updated) | After check fails |
| `execute` | Execute PLAN.md | SUMMARY.md + git commits | Main execution |
| `code-review` | Review executed commits | REVIEW.md | After execute |
| `verify` | Verify success criteria | VERIFICATION.md | After execute |
| `pattern-map` | Analyze existing patterns | PATTERNS.md | Before plan (optional) |

**CRITICAL**: MODE must be set via environment variable. No defaults allowed.

```bash
# ✅ CORRECT
MODE=execute ./scripts/gsd-dispatch.sh 11

# ❌ WRONG — will fail
./scripts/gsd-dispatch.sh 11
```

---

## Using with Claude Code

### Claude Code Skill Integration

The `gsd-dispatch` skill is pre-registered and available from any Claude Code session:

```bash
# From Claude Code, invoke skill
/gsd-dispatch MODE=execute PHASE=16
/gsd-dispatch MODE=plan PHASE=11
/gsd-dispatch MODE=check PHASE=16a
```

**Advantages**:
- No need to type full script path
- Automatic environment detection
- Integrated logging in Claude context
- Can be invoked from any project

### Direct Bash Invocation

If not using the skill system:

```bash
# Must set MODE environment variable
MODE=execute bash -c "cd /Users/bryan/Documents/gsd-addon && ./scripts/gsd-dispatch.sh 16"

# Or in the gsd-addon project directory
cd /Users/bryan/Documents/gsd-addon
MODE=execute ./scripts/gsd-dispatch.sh 16
```

---

## Model & Reasoning Configuration

### Model Selection Priority

1. **CLI argument** (one-time override)
   ```bash
   MODE=execute ./scripts/gsd-dispatch.sh 8 opencode-go/kimi-k2.6
   ```

2. **Environment variable** (temporary session)
   ```bash
   MODE=execute MODEL="opencode-go/deepseek-v4-flash" ./scripts/gsd-dispatch.sh 8
   ```

3. **OpenCode config** (persistent default, recommended)
   ```json
   // ~/.config/opencode/opencode.json
   {
     "model": "opencode-go/deepseek-v4-flash"
   }
   ```

4. **Default fallback**
   ```
   agnes-2.5-flash
   ```

### Reasoning Effort

Control reasoning depth and cost with `VARIANT`:

```bash
# Fast & cheap (5min total)
VARIANT=minimal ./scripts/gsd-dispatch.sh 16

# Balanced (10-15min total, default)
VARIANT=high ./scripts/gsd-dispatch.sh 16

# Maximum reasoning (20-30min, most expensive)
VARIANT=max ./scripts/gsd-dispatch.sh 16
```

**When to use**:
- `minimal` — Re-execute a well-understood phase, simple fixes
- `high` (default) — Normal phase execution
- `max` — Complex architecture decisions, tricky bugs

---

## Cross-Project Dispatch

Dispatch phases in a different project:

```bash
# Set TARGET_DIR to the target project
MODE=execute TARGET_DIR=/path/to/other-project ./scripts/gsd-dispatch.sh 16

# Logs go to the target project
# .planning/soldier-logs/phase-16-*.log (in target project)
```

**Use cases**:
- Batch dispatch across multiple projects
- Distribute work to different machines
- Share phase execution across teams

---

## Advanced Options

### Environment Variables

```bash
# Soft idle timeout (kill stalled processes after N seconds)
DISPATCH_IDLE_TIMEOUT=300 MODE=execute ./scripts/gsd-dispatch.sh 11

# Dry-run: parse + validate only, don't dispatch
DISPATCH_DRY_RUN=1 MODE=plan ./scripts/gsd-dispatch.sh 11

# Debug logging
DISPATCH_LOG_LEVEL=DEBUG MODE=execute ./scripts/gsd-dispatch.sh 16

# Attach to shared server (multi-user TUI)
SERVER_URL=http://localhost:4096 MODE=execute ./scripts/gsd-dispatch.sh 16
```

### Log Locations

Logs are always written to the target project:

```
.planning/soldier-logs/
├── phase-16-20260903-120000-12345.log          # Main dispatch log
├── phase-16-20260903-120000-12345-debug.log    # Opencode debug
└── phase-16-20260903-120000-12345-manifest.json # Audit trail
```

To inspect:

```bash
# View latest dispatch
cat .planning/soldier-logs/phase-16-*.log | tail -50

# View manifest (structured)
cat .planning/soldier-logs/phase-16-*-manifest.json | jq .
```

---

## Troubleshooting

### Problem: "MODE 環境變數未設置"

**Cause**: You forgot to set `MODE=`

```bash
# ❌ WRONG
./scripts/gsd-dispatch.sh 11

# ✅ CORRECT
MODE=execute ./scripts/gsd-dispatch.sh 11
```

### Problem: Phase Number Not Recognized

**Cause**: Phase might not have PLAN.md yet (for execute mode)

```bash
# First, plan the phase
MODE=plan ./scripts/gsd-dispatch.sh 16

# Then execute
MODE=execute ./scripts/gsd-dispatch.sh 16
```

### Problem: Dispatch Stalls or Hangs

**Cause**: Soldier agent is idle or blocked

```bash
# Reduce idle timeout
DISPATCH_IDLE_TIMEOUT=300 MODE=execute ./scripts/gsd-dispatch.sh 16

# Check logs
tail -f .planning/soldier-logs/phase-16-*.log

# Debug the dispatch
gsd-dispatch-debug status
gsd-dispatch-debug logs
```

### Problem: Model Not Found

**Cause**: OpenCode doesn't have that model installed

```bash
# Check available models
~/.local/bin/opencode --version

# Override with working model
MODE=execute MODEL="agnes-2.5-flash" ./scripts/gsd-dispatch.sh 16
```

### Problem: Permission Denied on Cross-Project

**Cause**: TARGET_DIR doesn't exist or isn't a git repo

```bash
# Verify target exists
ls -la /path/to/other-project
cd /path/to/other-project && git rev-parse --show-toplevel

# Try again
TARGET_DIR=/path/to/other-project MODE=execute ./scripts/gsd-dispatch.sh 16
```

---

## Examples

### Example 1: Plan Phase 11

```bash
cd /Users/bryan/Documents/gsd-addon
MODE=plan ./scripts/gsd-dispatch.sh 11

# Outputs:
# .planning/phases/11-*/PLAN.md
# .planning/soldier-logs/phase-11-*.log
```

### Example 2: Execute Phase 16 (Cheap Mode)

```bash
MODE=execute VARIANT=minimal ./scripts/gsd-dispatch.sh 16
```

**Timing**: ~5 minutes, significantly cheaper than high-reasoning

### Example 3: Execute Sub-Phase with Custom Model

```bash
MODE=execute MODEL="opencode-go/deepseek-v4-flash" ./scripts/gsd-dispatch.sh 16.1
```

**Note**: Decimal versions like `16.1` are fully supported

### Example 4: Verify Phase with Timeout Protection

```bash
DISPATCH_IDLE_TIMEOUT=600 MODE=verify ./scripts/gsd-dispatch.sh 16

# If no output for 10 minutes, dispatch auto-kills
```

### Example 5: Cross-Project Dispatch from Claude Code

```bash
# In Claude Code, execute Phase 11 of a different project
MODE=execute TARGET_DIR=/Users/bryan/Documents/soapwavehealing /Users/bryan/Documents/gsd-addon/scripts/gsd-dispatch.sh 11
```

### Example 6: Research Before Planning

```bash
# Research implementation options
MODE=research ./scripts/gsd-dispatch.sh 8

# Review RESEARCH.md output
cat .planning/phases/8-*/RESEARCH.md

# Plan the phase
MODE=plan ./scripts/gsd-dispatch.sh 8
```

### Example 7: Complete Check-Revise-Execute Loop

```bash
# 1. Plan
MODE=plan ./scripts/gsd-dispatch.sh 16

# 2. Check quality
MODE=check ./scripts/gsd-dispatch.sh 16

# 3. If issues found, revise
MODE=revise ./scripts/gsd-dispatch.sh 16

# 4. Execute
MODE=execute ./scripts/gsd-dispatch.sh 16

# 5. Review commits
MODE=code-review ./scripts/gsd-dispatch.sh 16

# 6. Verify success criteria
MODE=verify ./scripts/gsd-dispatch.sh 16
```

---

## Integration with GSD Workflow

### Before Dispatch

1. **Plan Phase** using Claude Code `/gsd-plan-phase`
2. **Check Plan** to ensure quality
3. **Revision Loop** if needed (check → revise → check)

### Dispatch Decision

- **Light phase** (docs, refactoring) → `VARIANT=minimal`
- **Medium phase** (features) → `VARIANT=high` (default)
- **Complex phase** (architecture) → `VARIANT=max`

### After Dispatch

1. **Review Summary** from `.planning/phases/N-*/SUMMARY.md`
2. **Code Review** with `MODE=code-review`
3. **Verify** with `MODE=verify`
4. **Accept** by committing finalized work

---

## Performance Tips

### Reduce Costs

```bash
# Use minimal reasoning for straightforward phases
VARIANT=minimal MODE=execute ./scripts/gsd-dispatch.sh 16
# Cost: ~60-70% of normal
# Time: ~5 minutes

# Reuse existing patterns
MODE=pattern-map ./scripts/gsd-dispatch.sh 8
# Then reference patterns in PLAN.md

# Batch-execute related phases
for phase in 16 16.1 16.2; do
  MODE=execute VARIANT=minimal ./scripts/gsd-dispatch.sh "$phase"
done
```

### Reduce Latency

```bash
# Reduce idle timeout for stuck phases
DISPATCH_IDLE_TIMEOUT=300 MODE=execute ./scripts/gsd-dispatch.sh 16
# Default: 600s, now: 300s

# Kill at hard timeout (3600s default)
# No DISPATCH_IDLE_TIMEOUT override needed
```

---

## Hermes Runtime (Phase 18)

Phase 18 把 `gsd-dispatch.sh` 拆分為 runtime 特定腳本。`gsd-dispatch.sh` 變成 shim（路由器），
`gsd-dispatch-opencode.sh` 與 `gsd-dispatch-hermes.sh` 各自獨立、自給自足。

```bash
# 預設（opencode）：直接跑 opencode 實作
MODE=execute ./scripts/gsd-dispatch.sh 16
MODE=execute ./scripts/gsd-dispatch-opencode.sh 16

# Hermes opt-in：shim 路由或直接呼叫 hermes 實作
RUNTIME=hermes MODE=execute ./scripts/gsd-dispatch.sh 16
MODE=execute ./scripts/gsd-dispatch-hermes.sh 16
```

> **RUNTIME 路由**：RUNTIME 值為 `hermes` 時走 hermes 實作；**其他任何值（含拼寫錯誤）
> 預設路由至 opencode**（by design，向下相容）。

### Hermes 與 OpenCode 的差異

| 面向 | OpenCode | Hermes |
|------|----------|--------|
| 派工呼叫 | `opencode run` | `hermes chat --query-file ... --oneshot --quiet --source tool` |
| Model 來源 | `~/.config/opencode/opencode.json` | `~/.hermes/config.yaml`（`model.default`） |
| Session ID | `ses_...`（debug log 擷取） | `YYYYMMDD_HHMMSS_xxxxxx`（RESULT 或 agent.log） |
| Idle watcher | ✅ 有（`DISPATCH_IDLE_TIMEOUT`） | ❌ 無（hermes `--quiet` 不寫 stdout，監控無效） |
| Debug log | 獨立 debug log | 無（debug 輸出在 `~/.hermes/logs/agent.log`） |
| Node.js | 不需要 | 不需要（純 bash） |
| Manifest | opencode 欄位 | opencode 欄位 + `runtime: "hermes"` + `runtime_session_id` |

**注意**：
- `gsd-dispatch-hermes` 全局命令（install.sh Phase 17 遺產）硬編碼 `MODE=execute`，
  只能用來執行 phase；要用其他 MODE 請直接呼叫 `gsd-dispatch-hermes.sh`。
- Hermes 無 idle watcher，退出碼直接轉發 `hermes chat` 原值（124/125 不適用）。
- 真實 hermes dispatch 驗證排入 Phase 19（見 CONTEXT D6 Option B CHOSEN）。

---

## Reference

**Script Location**: `/Users/bryan/Documents/gsd-addon/scripts/gsd-dispatch.sh`

**For help**: See comments in script header or run:
```bash
grep "^# 用法\|^# 範例\|^#   MODE" /Users/bryan/Documents/gsd-addon/scripts/gsd-dispatch.sh
```

**Related Docs**:
- [README.md](./README.md) — Project overview
- [DEVELOPMENT-WORKFLOW.md](./DEVELOPMENT-WORKFLOW.md) — Development guide
- [.planning/ROADMAP.md](./.planning/ROADMAP.md) — Project phases and timeline
- [dispatch/README.md](./dispatch/README.md) — Dispatch system architecture
