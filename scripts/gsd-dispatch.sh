#!/usr/bin/env bash
# gsd-dispatch.sh — shim，根據 RUNTIME 路由到對應腳本
set -euo pipefail

RUNTIME="${RUNTIME:-opencode}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$RUNTIME" in
  hermes)
    exec "$SCRIPT_DIR/gsd-dispatch-hermes.sh" "$@"
    ;;
  opencode|*)
    # INFO 3: RUNTIME=invalid silently defaults to opencode (backward compat)
    # To enforce strict runtime validation, set RUNTIME explicitly
    exec "$SCRIPT_DIR/gsd-dispatch-opencode.sh" "$@"
    ;;
esac
