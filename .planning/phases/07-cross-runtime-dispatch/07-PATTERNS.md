# Phase 7: Cross-Runtime Dispatch Robustness - Pattern Map

**Mapped:** 2026-08-20
**Files analyzed:** 4 (3 scripts modified in-place + 1 doc)
**Analogs found:** 4 / 4 (all in-repo, self-referential — this phase modifies existing scripts rather than creating new ones)

## File Classification

| Modified File | Role | Data Flow | Closest Analog | Match Quality |
|----------------|------|-----------|-----------------|----------------|
| `scripts/gsd-dispatch.sh` | CLI script / dispatcher | request-response (shell → OpenCode subprocess) | itself (existing validation blocks, lines 142-204) | exact (add new validation stages to existing pre-flight chain) |
| `scripts/gsd-dispatch-chain.sh` | CLI script / orchestrator | batch (sequential mode chaining) | itself (existing per-mode output-validation `case` block, lines 71-97) | exact |
| `scripts/gsd-dispatch-debug.sh` | CLI diagnostic tool | request-response (mode dispatch table) | itself (existing `mode_*` functions + `case "$MODE"` router, lines 40-359) | exact (add new `mode_cross_project` following established mode function pattern) |
| `DEVELOPMENT-WORKFLOW.md` | documentation | n/a | itself (existing sections describing dispatch usage) | exact |

No new files are created in Phase 7 — CONTEXT.md's scope boundaries (lines 320-327) list only edits to these three scripts plus documentation. All patterns to copy come from these same files' existing code, not from unrelated modules.

## Pattern Assignments

### `scripts/gsd-dispatch.sh` (CLI dispatcher, request-response)

**Analog:** itself — existing "派工前檢查" (pre-flight check) block

**1. Argument/env var setup pattern** (lines 80-99):
```bash
PHASE="${1:-}"
MODEL="${2:-${MODEL:-opencode-go/deepseek-v4-flash}}"
VARIANT="${VARIANT:-high}"
case "$VARIANT" in
  high|max|minimal) ;;
  *)
    echo "✗ VARIANT 必須是 high、max 或 minimal,得到: $VARIANT"
    exit 1
    ;;
esac
MODE="${MODE:-execute}"  # research | plan | execute
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# 跨專案派工:被執行 phase 的目標專案(預設=派工方自己=vault)
TARGET_DIR="${TARGET_DIR:-$PROJECT_DIR}"
```
**Change needed (Decision 1):** Replace the `TARGET_DIR="${TARGET_DIR:-$PROJECT_DIR}"` line with git-root auto-detection, following the exact `${VAR:-$(cmd || fallback)}` idiom already used elsewhere in this file (e.g. line 207 `GIT_BEFORE="$(git ... || echo 'no-git')"`):
```bash
_GSD_RUNTIME_ROOT="${RUNTIME_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
TARGET_DIR="${TARGET_DIR:-$_GSD_RUNTIME_ROOT}"
```
Keep `PROJECT_DIR` computation unchanged (still used for `cwd`/config, prompts dir, and display per Decision 1's backwards-compat requirement).

**2. Validated-exit-with-message pattern** (lines 84-90, VARIANT validation — this is the closest existing exact analog for the new PHASE-format and TARGET_DIR-structure validations):
```bash
case "$VARIANT" in
  high|max|minimal) ;;
  *)
    echo "✗ VARIANT 必須是 high、max 或 minimal,得到: $VARIANT"
    exit 1
    ;;
esac
```
Also see MODE validation (lines 102-114) which uses the same `case ... *) echo "✗ ..."; exit 1 ;; esac` shape for a whitelist check. **Copy this exact shape** for:
- Decision 2's PHASE format regex check (`[[ ! "$PHASE" =~ ^[0-9]+(\.[0-9]+)?$ ]]`)
- Decision 2's unknown-flag rejection (`if [[ "$1" == --* ]]`) — must run **before** the PHASE regex check per CONTEXT.md scope item 8
- Decision 3's TARGET_DIR structure validation (missing dir / missing ROADMAP.md / phase not found)

**3. Existing pre-flight validation block to extend** (lines 189-204):
```bash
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
```
This block already implements the "check exists → check git repo" pattern from Decision 3's Option B. **Extend it in place** by adding the two remaining checks (ROADMAP.md exists, PHASE section exists in ROADMAP) using the same `if [[ ... ]]; then echo "✗ FAIL: ..."; exit 1; fi` shape, right after the existing `-d "$TARGET_DIR"` check and before/after the git-repo warning.

**4. `extract_phase_section()` — reuse, don't duplicate** (lines 149-163):
```bash
extract_phase_section() {
  local roadmap="${TARGET_DIR}/.planning/ROADMAP.md"
  if [[ ! -f "$roadmap" ]]; then
    echo "(找不到 ${roadmap},請確認 TARGET_DIR 底下有 .planning/ROADMAP.md)"
    return
  fi
  awk -v phase="$PHASE" '
    BEGIN { found=0 }
    $0 == "### Phase " phase ":" || $0 == "### Phase " phase "." { found=1; print; next }
    found && /^### Phase / { exit }
    found { print }
  ' "$roadmap"
}
```
Decision 3's "PHASE defined in target's ROADMAP" pre-flight check should reuse this function's `awk` matching logic (`$0 == "### Phase " phase ":"` / `"."`) rather than reimplementing with `grep -q "^### Phase $PHASE"` as RESEARCH.md's snippet shows — grep would not correctly anchor on the `:`/`.` suffix the way this existing awk does. Prefer calling `extract_phase_section` (or a shared helper extracted from it) and checking for non-empty output over a separate grep.

**5. Log directory change (Decision 4):** Line 97 currently:
```bash
LOG_DIR="${PROJECT_DIR}/.planning/soldier-logs"
```
Change to:
```bash
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
```
Note: this must happen **after** TARGET_DIR is resolved (after the auto-detection change above), and `mkdir -p "$LOG_DIR"` (line 147) already handles directory creation — no change needed there.

**6. Existing usage/help pattern to extend** (lines 123-135, `show_usage()`):
```bash
show_usage() {
  echo "用法: $0 <phase> [model]"
  echo "範例: $0 7                         (execute mode)"
  ...
}
```
Decision 6's "examples + next steps" error messages should follow this same multi-line `echo` block style, and per Decision 2's addendum, use a stable `HINT:` prefix on remediation lines for agent-parseability — this is a new convention not yet in the file, introduce it consistently across all new validation error blocks.

---

### `scripts/gsd-dispatch-chain.sh` (orchestrator, batch)

**Analog:** itself — existing per-mode validation `case` block

**Core pattern to extend** (lines 71-97):
```bash
case "$mode" in
  research)
    if ! ls "$TARGET_DIR/.planning/phases/$PHASE"/*-RESEARCH.md 2>/dev/null | grep -q .; then
      echo -e "${RED}✗ RESEARCH.md 未產出（位置：$TARGET_DIR/.planning/phases/$PHASE/*-RESEARCH.md）${RESET}"
      exit 1
    fi
    FILE_COUNT=$(ls "$TARGET_DIR/.planning/phases/$PHASE"/*-RESEARCH.md 2>/dev/null | wc -l)
    echo -e "${GREEN}✓ research 完成（$FILE_COUNT 個 RESEARCH.md）${RESET}"
    ;;
  ...
esac
```
Decision 5's "detailed diagnostics on failure" should be added inside each `if ... exit 1; fi` branch, following the file's existing `${RED}...${RESET}` / `${GREEN}...${RESET}` color-echo convention (colors defined lines 38-42). Add diagnostic hint lines (pointing to `gsd-dispatch-debug logs` / `check-env` / `diagnose`) directly after the existing `echo -e "${RED}✗ ... 未產出..."` line, before `exit 1`, matching RESEARCH.md's proposed snippet but keeping the file's Traditional Chinese + color-code style consistent with the rest of the script.

**TARGET_DIR/PHASE arg pattern already present** (lines 21-32) — no changes needed, already matches Decision 3/8 (TARGET_DIR honored, backwards compatible):
```bash
PHASE="${1:?Error: Phase number required. Usage: $0 <PHASE>}"
TARGET_DIR="${TARGET_DIR:-.}"

if [[ ! -d "$TARGET_DIR" ]]; then
  echo "✗ Error: TARGET_DIR not found: $TARGET_DIR"
  exit 1
fi

if [[ ! -d "$TARGET_DIR/.planning" ]]; then
  echo "✗ Error: .planning directory not found in $TARGET_DIR"
  exit 1
fi
```
Note this script hardcodes the call to `~/.claude/gsd-addon/scripts/gsd-dispatch.sh` (line 65) — this is unaffected by Phase 7's auto-detection change in gsd-dispatch.sh itself (TARGET_DIR is passed through explicitly as an env var here), so no change needed to this invocation line.

---

### `scripts/gsd-dispatch-debug.sh` (diagnostic tool, request-response)

**Analog:** itself — existing `mode_*` function pattern + dispatch table

**Core pattern for new `mode_cross_project()`** (best matching existing analog: `mode_check_env`, lines 224-273):
```bash
mode_check_env() {
  echo -e "${BOLD}環境檢查${RESET}"
  echo ""

  GSD_ADDON_HOME="${GSD_ADDON_HOME:-$HOME/.claude/gsd-addon}"
  BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"

  # 檢查 GSD_ADDON_HOME
  if [[ -d "$GSD_ADDON_HOME" ]]; then
    log_success "GSD_ADDON_HOME：$GSD_ADDON_HOME"
  else
    log_error "GSD_ADDON_HOME 不存在：$GSD_ADDON_HOME"
  fi
  ...
}
```
Uses the shared logging helpers already defined at the top of the file (lines 27-34):
```bash
check_mark() { echo -e "${GREEN}✓${RESET}"; }
cross_mark() { echo -e "${RED}✗${RESET}"; }
warning_mark() { echo -e "${YELLOW}⚠${RESET}"; }

log_success() { echo -e "${GREEN}✓ $1${RESET}"; }
log_error() { echo -e "${RED}✗ $1${RESET}"; }
log_warning() { echo -e "${YELLOW}⚠ $1${RESET}"; }
log_info() { echo -e "${BLUE}ℹ $1${RESET}"; }
```
Decision 7's `cross-project` mode should be implemented as `mode_cross_project()` using these same `log_success`/`log_error`/`log_warning` helpers for its checklist items (TARGET_DIR env var, git root, ROADMAP.md presence in both locations, PHASE match, log dir accessibility) — do not invent new echo formatting.

**Dispatch table pattern to extend** (lines 318-359):
```bash
MODE="${1:-diagnose}"

case "$MODE" in
  status)
    mode_status
    ;;
  install)
    mode_install
    ;;
  ...
  diagnose)
    mode_diagnose
    ;;
  *)
    echo -e "${BOLD}GSD Dispatch Debug Tool${RESET}"
    echo ""
    echo "用法：gsd-dispatch-debug.sh [mode]"
    echo ""
    echo "模式："
    echo "  status      — 派工進程和最後狀態"
    ...
    exit 1
    ;;
esac
```
Add `cross-project) mode_cross_project ;;` as a new case arm, and add a corresponding line to the help text's mode list (both the `*)` fallback block and ideally `mode_diagnose`'s aggregate call if cross-project checks should also run as part of full diagnosis — CONTEXT.md Decision 7 treats it as a standalone mode, so it is optional whether `mode_diagnose` also calls it).

**Note on LOG_DIR path hardcoding:** `mode_status` (line 53) and `mode_logs` (line 180) currently hardcode `~/.claude/gsd-addon/.planning/soldier-logs` as the log location. Since Decision 4 moves dispatch logs to `TARGET_DIR/.planning/soldier-logs`, these two existing modes will look in the wrong place for cross-project dispatches after Phase 7 ships. This isn't explicitly listed in CONTEXT.md decisions but is a direct consequence of Decision 4 — flag for the planner to decide whether `mode_status`/`mode_logs` should also accept a `TARGET_DIR` override, or whether this is deferred as a known gap for `mode_cross_project` to surface instead.

---

## Shared Patterns

### Validated-exit error messages (all 3 scripts)
**Source:** `scripts/gsd-dispatch.sh` lines 84-90 (VARIANT case) and lines 102-114 (MODE case)
**Apply to:** All new validation blocks across gsd-dispatch.sh (PHASE format, unknown-flag, TARGET_DIR structure) and gsd-dispatch-chain.sh (per-mode diagnostics)
```bash
case "$X" in
  valid1|valid2) ;;
  *)
    echo "✗ X 必須是 ...,得到: $X"
    exit 1
    ;;
esac
```
For non-whitelist checks (regex/file-existence), the equivalent shape already used at lines 191-194 and 197-200:
```bash
if [[ <condition> ]]; then
  echo "✗ FAIL: <what> : <value>"
  exit 1
fi
```

### Colored diagnostic output (gsd-dispatch-chain.sh, gsd-dispatch-debug.sh)
**Source:** `scripts/gsd-dispatch-chain.sh` lines 38-42; `scripts/gsd-dispatch-debug.sh` lines 16-34
```bash
BOLD='\033[1m'
GREEN='\033[32m'
RED='\033[31m'
YELLOW='\033[33m'
RESET='\033[0m'
```
Any new diagnostic output (Decision 5, Decision 7) must use `echo -e "${COLOR}...${RESET}"`, consistent with the rest of each file. `gsd-dispatch.sh` itself does NOT use color codes (plain `echo "✗ ..."` / `echo "✓ ..."` throughout) — keep that script's new validation messages colorless to match its existing convention (do not introduce color codes into gsd-dispatch.sh).

### `${VAR:-fallback}` / `$(cmd || fallback)` idiom (all scripts)
**Source:** `scripts/gsd-dispatch.sh` line 94 (`TARGET_DIR="${TARGET_DIR:-$PROJECT_DIR}"`), line 207 (`GIT_BEFORE="$(git ... || echo 'no-git')"`)
Apply this exact idiom for the new `_GSD_RUNTIME_ROOT` auto-detection (Decision 1) — do not introduce an `if/then` block where the existing codebase already prefers inline `${VAR:-...}` / `$(cmd || fallback)`.

### Greppable `HINT:` prefix for agent-parseable remediation (NEW convention, all 3 scripts)
Not present in current code — this is a new convention CONTEXT.md's Decision 2 addendum (A2) mandates. Introduce consistently:
```bash
echo "✗ FAIL: PHASE must be a number (e.g., 3, 6.2)"
echo "HINT: gsd-dispatch <phase> [model] — no flags, phase is a plain number"
```
Apply to every new validation failure message across gsd-dispatch.sh (unknown-flag rejection, PHASE format, TARGET_DIR structure checks) so stderr is self-correctable by an LLM caller, not just a human reader.

## No Analog Found

None — Phase 7 is scoped entirely to editing 3 existing scripts + 1 doc (CONTEXT.md scope boundaries, lines 320-327). No new files are created, so every pattern assignment above is self-referential (extend existing code in the same file using that file's own established conventions).

## Metadata

**Analog search scope:** `/Users/bryan/Documents/gsd-addon/scripts/` (gsd-dispatch.sh, gsd-dispatch-chain.sh, gsd-dispatch-debug.sh), `/Users/bryan/Documents/gsd-addon/DEVELOPMENT-WORKFLOW.md`
**Files scanned:** 3 scripts (907 lines total) + CONTEXT.md + RESEARCH.md
**Pattern extraction date:** 2026-08-20
</content>
</invoke>
