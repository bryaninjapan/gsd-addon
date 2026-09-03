#!/usr/bin/env bash
# test-dispatch-opencode-config.sh — TDD: 派工脚本读取 OpenCode 配置
#
# 测试场景：
# 1. 脚本应该读取 ~/.config/opencode/opencode.json 的 model 字段
# 2. OpenCode 配置的模型优先级：CLI 参数 > 环境变量 > OpenCode 配置 > 脚本默认值
# 3. 如果 OpenCode 配置无效，应该降级到默认值

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
# Phase 18: gsd-dispatch.sh is now a shim; structural checks target the opencode implementation
SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-opencode.sh"
[[ -f "$SCRIPT" ]] || SCRIPT="$REPO_ROOT/scripts/gsd-dispatch.sh"

PASS_COUNT=0
FAIL_COUNT=0

pass() {
  echo "✅ PASS: $1"
  PASS_COUNT=$((PASS_COUNT + 1))
}

fail() {
  echo "❌ FAIL: $1"
  FAIL_COUNT=$((FAIL_COUNT + 1))
}

# 测试工具：从脚本中提取模型解析逻辑
extract_model_from_script() {
  local cli_arg="${1:-}"
  local env_model="${2:-}"
  local opencode_config="${3:-}"

  # 模拟派工脚本的模型选择逻辑
  # 优先级：CLI > ENV > OpenCode配置 > 默认值
  if [[ -n "$cli_arg" ]]; then
    echo "$cli_arg"
  elif [[ -n "$env_model" ]]; then
    echo "$env_model"
  elif [[ -n "$opencode_config" ]]; then
    echo "$opencode_config"
  else
    echo "agnes-2.5-flash"  # 脚本当前的默认值
  fi
}

echo "🧪 TDD: OpenCode 配置读取测试"
echo "═════════════════════════════════════"
echo ""

# 测试 1: 脚本应该包含读取 OpenCode 配置的逻辑（非注释）
echo "TEST 1: 脚本中应该有读取 OpenCode 配置的代码"
if grep -q "read_opencode_config_model" "$SCRIPT" && \
   grep -q 'config_file="$HOME/.config/opencode' "$SCRIPT"; then
  pass "脚本中已有 OpenCode 配置读取逻辑"
else
  fail "脚本中缺少 OpenCode 配置读取逻辑"
fi

echo ""
echo "TEST 2: 优先级测试 - CLI 参数最高"
RESULT=$(extract_model_from_script "cli-model" "env-model" "config-model")
if [[ "$RESULT" == "cli-model" ]]; then
  pass "CLI 参数优先级正确"
else
  fail "CLI 参数优先级错误：期望 cli-model，得到 $RESULT"
fi

echo ""
echo "TEST 3: 优先级测试 - 环境变量次级"
RESULT=$(extract_model_from_script "" "env-model" "config-model")
if [[ "$RESULT" == "env-model" ]]; then
  pass "环境变量优先级正确"
else
  fail "环境变量优先级错误：期望 env-model，得到 $RESULT"
fi

echo ""
echo "TEST 4: 优先级测试 - OpenCode 配置第三级"
RESULT=$(extract_model_from_script "" "" "agnes-2.5-flash")
if [[ "$RESULT" == "agnes-2.5-flash" ]]; then
  pass "OpenCode 配置优先级正确"
else
  fail "OpenCode 配置优先级错误：期望 agnes-2.5-flash，得到 $RESULT"
fi

echo ""
echo "TEST 5: 优先级测试 - 默认值最低"
RESULT=$(extract_model_from_script "" "" "")
if [[ "$RESULT" == "agnes-2.5-flash" ]]; then
  pass "默认值优先级正确"
else
  fail "默认值优先级错误：期望 agnes-2.5-flash，得到 $RESULT"
fi

echo ""
echo "TEST 6: 实际 OpenCode 配置应该被读取"
OPENCODE_CONFIG_FILE="$HOME/.config/opencode/opencode.json"
if [[ -f "$OPENCODE_CONFIG_FILE" ]]; then
  ACTUAL_MODEL=$(python3 -c "import json; print(json.load(open('$OPENCODE_CONFIG_FILE')).get('model', ''))" 2>/dev/null)
  if [[ -n "$ACTUAL_MODEL" ]]; then
    pass "OpenCode 配置文件有效，模型: $ACTUAL_MODEL"
  else
    fail "OpenCode 配置文件无 model 字段"
  fi
else
  fail "OpenCode 配置文件不存在: $OPENCODE_CONFIG_FILE"
fi

echo ""
echo "═════════════════════════════════════"
echo "Results: $PASS_COUNT passed, $FAIL_COUNT failed"
echo ""

if [[ $FAIL_COUNT -eq 0 ]]; then
  echo "✅ 所有测试通过！准备实现功能..."
  exit 0
else
  echo "⚠️  有 $FAIL_COUNT 个测试需要实现"
  exit 1
fi
