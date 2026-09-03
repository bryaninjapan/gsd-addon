#!/usr/bin/env bash
# test-model-default.sh — 验证 gsd-dispatch.sh 的默认模型配置
#
# 测试场景：
# 1. 源代码版本应该用 agnes-2.5-flash
# 2. 全局版本应该也用 agnes-2.5-flash（同步后）
# 3. 环境变量可以覆盖默认值
# 4. 命令行参数可以覆盖默认值

set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
# Phase 18: gsd-dispatch.sh is now a shim; structural checks target the opencode implementation
SRC_SCRIPT="$REPO_ROOT/scripts/gsd-dispatch-opencode.sh"
[[ -f "$SRC_SCRIPT" ]] || SRC_SCRIPT="$REPO_ROOT/scripts/gsd-dispatch.sh"
GLOBAL_SCRIPT="$HOME/.claude/gsd-addon/scripts/gsd-dispatch.sh"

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

# 测试 1: 源代码版本的默认模型
test_source_default_model() {
  local expected="agnes-2.5-flash"
  if grep -q 'DEFAULT_MODEL="agnes-2.5-flash"' "$SRC_SCRIPT"; then
    pass "Source script default model is $expected"
  else
    fail "Source script default model: expected '$expected'"
  fi
}

# 测试 2: 验证全局版本是否存在
test_global_script_exists() {
  if [[ -f "$GLOBAL_SCRIPT" ]]; then
    pass "Global script exists at $GLOBAL_SCRIPT"
  else
    fail "Global script not found at $GLOBAL_SCRIPT"
  fi
}

# 测试 3: 环境变量覆盖
test_env_override() {
  # 这是一个验证逻辑的测试（不实际执行）
  local script_content=$(cat "$SRC_SCRIPT")

  if echo "$script_content" | grep -q 'ENV_MODEL="\${MODEL:-}"'; then
    pass "Script supports MODEL environment variable override"
  else
    fail "Script does not properly support MODEL env override"
  fi
}

# 测试 4: 命令行参数覆盖
test_cli_override() {
  local script_content=$(cat "$SRC_SCRIPT")

  if echo "$script_content" | grep -q 'PHASE="\${1:-}"'; then
    if echo "$script_content" | grep -q 'CLI_MODEL="\${2:-}"'; then
      pass "Script supports MODEL as second CLI argument"
    else
      fail "Script does not support MODEL as second argument"
    fi
  else
    fail "Script structure check failed"
  fi
}

# 测试 5: README 文档已更新
test_readme_updated() {
  local readme="$REPO_ROOT/README.md"

  if grep -q "agnes-2.5-flash" "$readme"; then
    pass "Main README.md mentions agnes-2.5-flash"
  else
    fail "Main README.md does not mention agnes-2.5-flash"
  fi
}

# 测试 6: Dispatch README 文档已更新
test_dispatch_readme_updated() {
  local readme="$REPO_ROOT/dispatch/README.md"

  if grep -q "agnes-2.5-flash" "$readme"; then
    pass "Dispatch README.md mentions agnes-2.5-flash"
  else
    fail "Dispatch README.md does not mention agnes-2.5-flash"
  fi
}

# 执行所有测试
echo "🧪 Running Model Configuration Tests"
echo "===================================="
echo ""

test_source_default_model
test_global_script_exists
test_env_override
test_cli_override
test_readme_updated
test_dispatch_readme_updated

echo ""
echo "===================================="
echo "Results: $PASS_COUNT passed, $FAIL_COUNT failed"

if [[ $FAIL_COUNT -eq 0 ]]; then
  echo "✅ All tests passed!"
  exit 0
else
  echo "❌ Some tests failed"
  exit 1
fi
