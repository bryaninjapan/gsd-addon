# Phase 8: Dispatch Reliability Hardening - Pattern Map

**Mapped:** 2026-08-20
**Scope:** ROADMAP items 8.1 (debug-log visibility) + 8.2 (pattern-map dispatch mode) ONLY. 8.3 (soft idle timeout) is explicitly deferred and NOT pattern-mapped here.
**Files analyzed:** 4
**Analogs found:** 4 / 4

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `scripts/gsd-dispatch.sh` (add debug-log flags to opencode invocation) | script/config | request-response (CLI invocation) | Existing `opencode run` invocation, same file, lines 302-309 | exact (self-modification) |
| `scripts/gsd-dispatch.sh` (new `MODE=pattern-map` branch) | controller (mode router) | request-response | Existing `MODE=research` / `MODE=check` branches, same file | exact |
| `prompts/pattern-map.md` | config/template | request-response (prompt template) | `prompts/research.md` and `prompts/check.md` | exact |
| `scripts/gsd-dispatch-debug.sh` (`mode_install` prompt count check, `diagnose` hints) | utility (diagnostics) | CRUD-ish (read-only status/inspect) | `mode_install()` (lines 74-118), `mode_status()`/`mode_logs()` | role-match |
| `tests/test-gsd-dispatch.sh` (new pattern-map assertions) | test | request-response (dry-run assertions) | Existing dry-run/MODE assertions in same file (lines 141-147, 182-189) | exact |

## Pattern Assignments

### 1. `scripts/gsd-dispatch.sh` — debug-log flags on opencode invocation (8.1)

**Analog:** same file, the `run_with_timeout` opencode call block.

**Current invocation** (`scripts/gsd-dispatch.sh` lines 299-309):
```bash
# Timeout: 3600s(1 小時)避免伺服器無回應導致腳本永不返回，逾時回傳 exit code 124
# Capture the dispatch exit code without letting set -e abort the script
DISPATCH_RC=0
(
  cd "$TARGET_DIR"
  run_with_timeout 3600 opencode run \
    -m "$MODEL" \
    ${VARIANT:+--variant "$VARIANT"} \
    ${SERVER_URL:+--attach "$SERVER_URL"} \
    "$FULL_PROMPT"
) 2>&1 | tee "$LOG_FILE" || DISPATCH_RC=$?
```

**Pattern to follow when adding debug flags:**
- Follow the existing conditional-flag idiom already used for `VARIANT` and `SERVER_URL`: `${VAR:+--flag "value"}`. Add a new `DEBUG_LOG_FILE` (or similarly named) variable alongside `LOG_FILE` (declared at line 102-103, same block as `LOG_DIR`), so debug output routes to a separate file per the ROADMAP requirement ("輸出導向獨立的 debug log，與現有的士兵 log 分開").
- Add `--print-logs --log-level DEBUG` (or equivalent opencode flags — verify actual flag names against installed opencode CLI `--help` before finalizing) to the `opencode run` invocation the same way `--variant`/`--attach` are added — as literal flags in the command array, not via `${VAR:+...}` unless the flags should be togglable via env var.
- Keep the existing `2>&1 | tee "$LOG_FILE"` pattern for the primary human-readable log; the debug log is a second, additional output stream/redirect layered on top, not a replacement.
- Preserve the `DISPATCH_RC=0` / `|| DISPATCH_RC=$?` exit-code capture pattern exactly — do not let any new redirection reintroduce `set -e` abort risk (see lines 300-301 comment explaining why this pattern exists).

**Naming/log-path convention to mirror** (lines 101-104):
```bash
# 日誌一律落在被派工專案(TARGET_DIR)底下,跨專案派工時使用者能在自己專案看到 log
LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"
LOG_FILE="${LOG_DIR}/phase-${PHASE}-$(date +%Y%m%d-%H%M%S).log"
PROMPTS_DIR="${PROJECT_DIR}/prompts"
```
A new debug log file should follow the same `${LOG_DIR}/phase-${PHASE}-<timestamp>-debug.log` naming convention (same directory, same timestamp component, distinct suffix) so it stays discoverable via the same `LOG_DIR` and is covered by the existing `mkdir -p "$LOG_DIR"` at line 258.

**Liveness-check non-interference constraint:** the "確認新增旗標不影響現有的 liveness 檢查／越界檢查／log 路徑邏輯" requirement means: do NOT touch `LOG_SIZE` check (lines 323-331), the `OPENCODE_SELF` stray-file exclusion regex (line 365), or `SESSIONS_BEFORE`/`SESSIONS_AFTER` (lines 292-297, 333-345). The new debug log file, if placed under `LOG_DIR` (`.planning/soldier-logs/`), is already covered by the existing `OPENCODE_SELF` exclusion pattern `\.planning/soldier-logs/` (line 365) — confirm this before finalizing so the debug log doesn't trip the 越界檢查 (stray-file check).

---

### 2. `scripts/gsd-dispatch.sh` — new `MODE=pattern-map` branch (8.2)

**Analog:** existing `MODE=research` and `MODE=check` branches (both read-only analysis modes with no PLAN.md dependency), same file.

**Pattern site 1 — MODE validation + GSD_COMMAND mapping** (lines 107-119):
```bash
case "$MODE" in
  research)     GSD_COMMAND="gsd-phase-researcher" ;;
  plan)         GSD_COMMAND="gsd-planner" ;;
  check)        GSD_COMMAND="gsd-plan-checker" ;;
  revise)       GSD_COMMAND="gsd-planner (revision)" ;;
  execute)      GSD_COMMAND="gsd-executor" ;;
  code-review)  GSD_COMMAND="gsd-code-reviewer" ;;
  verify)       GSD_COMMAND="gsd-verifier" ;;
  *)
    echo "✗ MODE 必須是 research、plan、check、revise、execute、code-review 或 verify,得到: $MODE"
    exit 1
    ;;
esac
```
Add a `pattern-map)  GSD_COMMAND="gsd-pattern-mapper" ;;` line, and update the error message to list `pattern-map` in the allowed set.

**Pattern site 2 — `show_usage()` help text** (lines 128-140): add a line mirroring the existing `MODE=check`/`MODE=research` usage examples, e.g.:
```bash
echo "      MODE=pattern-map $0 8         (pattern-map mode — 分析既有碼庫,產出 PATTERNS.md)"
```

**Pattern site 3 — post-dispatch output-file discovery** (lines 405-413, the `MODE == "research"` branch, structurally identical to `MODE == "check"` at lines 389-396):
```bash
elif [[ "$MODE" == "research" ]]; then
  echo "── 士兵產出的 RESEARCH.md(軍師讀結論)────────────────────"
  RESEARCH_FILES="$(find "${TARGET_DIR}/.planning/phases" -path "*${PHASE}*" \
    -name "*-RESEARCH.md" 2>/dev/null | sort)"
  if [[ -n "$RESEARCH_FILES" ]]; then
    echo "$RESEARCH_FILES" | sed "s#^#找到: #; s#${PROJECT_DIR}/##"
  else
    echo "（未找到 Phase ${PHASE} 的 RESEARCH.md,請查 log: ${LOG_FILE#$PROJECT_DIR/}）"
  fi
```
Add an `elif [[ "$MODE" == "pattern-map" ]]; then` branch that `find`s `*-PATTERNS.md` instead of `*-RESEARCH.md`, otherwise identical structure (same `find ... -path "*${PHASE}*"`, same found/not-found echo format).

**Pattern site 4 — "下一步(軍師)" next-step hints** (lines 444-474, e.g. the `research` branch at 449-452):
```bash
elif [[ "$MODE" == "research" ]]; then
  echo "    1. 讀上面產出的 RESEARCH.md + git log"
  echo "    2. 有疑慮才深入看 log 或特定檔案"
  echo "    3. 滿意 → MODE=plan $0 ${PHASE}"
```
Add a matching `elif [[ "$MODE" == "pattern-map" ]]; then` block, e.g. pointing to reading PATTERNS.md then `MODE=plan $0 ${PHASE}`.

**No changes needed:** `extract_phase_section()` (lines 174-186), `build_prompt()` (lines 190-203), `DISPATCH_DRY_RUN` block (lines 248-255), and all pre-flight validation (TARGET_DIR/git/ROADMAP checks, lines 212-239) are MODE-agnostic and require zero modification — `pattern-map` gets these for free once `PROMPT_TEMPLATE="${PROMPTS_DIR}/${MODE}.md"` (line 121) resolves to `prompts/pattern-map.md`.

---

### 3. `prompts/pattern-map.md` (new file, config/template, request-response)

**Analogs:** `prompts/research.md` (full text above) and `prompts/check.md` (full text above) — both share this exact structural skeleton:

1. Opening line: "You are acting as `<gsd-subagent-name>`: `<one-line responsibility>`."
2. `Working directory is the target project root: {{TARGET_DIR}}` / `Phase: {{PHASE}}` / `Today's date: {{TODAY}}`
3. "Read first, in this order:" numbered list of files to read before acting
4. `Phase section from ROADMAP.md:` followed by `---` / `{{PHASE_SECTION}}` / `---`
5. "Your job" or "Verify these dimensions" — the core task, numbered
6. `Output: write \`.planning/phases/<phase-dir>/{{PHASE}}-<SUFFIX>.md\`` with explicit instruction to find/create the exact phase directory
7. Structure section listing required headings in the output file
8. Closing constraint line(s) (e.g. "Do not write any application code") + instruction to print a short summary when done, with an exact ending phrase/condition (see `check.md` line 45: ends with either of two exact phrases)

**Concrete excerpt to copy the shape from** (`prompts/research.md` lines 1-18, this is the closest analog since pattern-mapping, like research, is read-only codebase analysis with no existing artifact to verify against):
```
You are acting as gsd-phase-researcher: research how to implement a phase before it gets planned. Produce a RESEARCH.md that a planner (human or agent) can turn directly into a task breakdown, without re-deriving anything you could have nailed down now.

Working directory is the target project root: {{TARGET_DIR}}
Phase: {{PHASE}}
Today's date: {{TODAY}}

Read first, in this order:
1. .planning/ROADMAP.md — find the phase section below and read it fully for goal, requirements, success criteria, dependencies
2. .planning/PROJECT.md — locked architecture decisions (L1-L8 style) that any research finding must respect
3. .planning/STATE.md — current project state, what prior phases already delivered
4. Any existing .planning/phases/*/RESEARCH.md or SUMMARY.md from prior phases — for established patterns/conventions to stay consistent with
5. The actual source tree relevant to this phase (grep/glob for the files this phase will likely touch)

Phase section from ROADMAP.md:
---
{{PHASE_SECTION}}
---
```

**Content substance to adapt from (not copy verbatim):** the local `gsd-pattern-mapper` subagent definition at `/Users/bryan/.claude/agents/gsd-pattern-mapper.md` — per CONTEXT.md Decision 3, `prompts/pattern-map.md` should give the dispatched agent "the same responsibility as the local `gsd-pattern-mapper` subagent": classify files by role/data-flow, find closest existing analog per file, extract concrete code excerpts with line numbers, and write `.planning/phases/<phase-dir>/<PHASE>-PATTERNS.md`. Read that subagent file directly when drafting `prompts/pattern-map.md` to port its `<output_format>` section (File Classification table, Pattern Assignments, Shared Patterns, No Analog Found) into the freeform prompt's "Structure the file with these sections" instruction — this is the same technique `check.md` uses at lines 35-45 to embed a full section-by-section report structure inline.

**Output line to write, following the exact convention of both analogs** (`research.md` line 28, `check.md` line 35):
```
Output: write `.planning/phases/<phase-dir>/{{PHASE}}-PATTERNS.md` (find the exact phase directory name under .planning/phases/ that matches phase {{PHASE}}; create it if it doesn't exist yet, following the existing naming convention of sibling phase directories).
```

**Closing convention** (mirror `research.md` line 32: "Do not write any application code. Research and documentation only. When you're done, print a short summary..."): add an equivalent constraint that pattern-mapping must not modify any source files (read-only), only write PATTERNS.md, and must print a short summary ending in a clear "ready for planning" signal, matching the pattern established across all read-only-mode prompts.

---

### 4. `scripts/gsd-dispatch-debug.sh` (possibly modified, 8.2 support)

**Analog:** `mode_install()` (lines 74-118) — the prompt-count check:
```bash
# 檢查 prompts
echo ""
PROMPT_COUNT=$(ls "$GSD_ADDON_HOME/prompts"/*.md 2>/dev/null | wc -l)
if [[ $PROMPT_COUNT -ge 5 ]]; then
  log_success "Prompts 目錄（$PROMPT_COUNT 個範本）"
else
  log_error "Prompts 不完整（僅 $PROMPT_COUNT 個，需要 5 個）"
fi
```
Currently there are 7 prompt files on disk (`check.md`, `code-review.md`, `execute.md`, `plan.md`, `research.md`, `revise.md`, `verify.md`) but the threshold check still says `-ge 5` / "需要 5 個" (stale count, pre-existing drift unrelated to this phase — do not "fix" unless explicitly asked). Adding `prompts/pattern-map.md` makes the count 8; if this file is touched, update the hardcoded `5` → `8` (or better, count MODE branches in `gsd-dispatch.sh` dynamically) to keep it accurate, and this is the only place in `gsd-dispatch-debug.sh` that materially interacts with the new prompt file.

**Also touch, if updating help text:** `mode_diagnose()` common-problems hint list (lines 386-392) is generic and MODE-agnostic; no MODE-specific listing exists elsewhere in this file, so no other section needs a `pattern-map` entry.

---

### 5. `tests/test-gsd-dispatch.sh` (possibly modified, new MODE assertions)

**Analog:** the DRY_RUN key-presence loop (lines 140-147) and the `run_dry` helper (lines 25-29), both MODE-agnostic already — `MODE=pattern-map` dry-run assertions can reuse `run_dry` unchanged since it doesn't special-case MODE:
```bash
run_dry() {
  local dir="$1" phase="${2:-1}"
  shift 2
  ( cd "$dir" && env -u RUNTIME_DIR -u TARGET_DIR "$@" DISPATCH_DRY_RUN=1 bash "$SCRIPT" "$phase" 2>&1 )
}
```
To add a `MODE=pattern-map` dry-run test, pass `MODE=pattern-map` as one of the trailing `"$@"` env-pairs, e.g.:
```bash
OUT_PM="$(run_dry "$FIX_H3" 1 MODE=pattern-map)"
```
then assert `DRY_RUN: MODE=pattern-map` appears in output (same grep-for-`^DRY_RUN: MODE=` idiom already used implicitly by the key-presence loop at line 141-147, which checks the literal string `DRY_RUN: MODE=` exists but not its value — a new pattern-map-specific test should additionally assert the value itself, following the style of the `wave notation '6.2'` assertion at lines 182-189):
```bash
OUT_62="$(run_dry "$FIX_H3" 6.2)"
RC_62=$?
if [[ $RC_62 -eq 0 ]] && printf '%s\n' "$OUT_62" | grep -q '^DRY_RUN: PHASE=6.2'; then
  pass "wave notation '6.2' passes format gate and reaches DRY_RUN"
else
  fail "wave notation '6.2': rc=$RC_62 output=$OUT_62"
fi
```
This also validates that an invalid MODE is still rejected — mirror the `*)` case error path in `gsd-dispatch.sh` (lines 115-118) by adding a rejection test analogous to `assert_fail_with_hint` (lines 150-165) if desired, though this is optional since MODE validation logic itself is exercised implicitly by any passing dry-run test.

## Shared Patterns

### Conditional CLI flag pattern
**Source:** `scripts/gsd-dispatch.sh` lines 305-307 (`${VARIANT:+--variant "$VARIANT"}`, `${SERVER_URL:+--attach "$SERVER_URL"}`)
**Apply to:** any new debug-log CLI flags added to the `opencode run` invocation for 8.1, if made conditionally togglable via env var.

### MODE-branch four-touch-point pattern
**Source:** `scripts/gsd-dispatch.sh` — every existing MODE (research/plan/check/revise/execute/code-review/verify) touches exactly four places in the file: (1) `case "$MODE"` GSD_COMMAND mapping (~line 107-119), (2) `show_usage()` (~line 128-140), (3) post-dispatch output-file discovery `if/elif` chain (~line 380-439), (4) "下一步(軍師)" next-step hints `if/elif` chain (~line 444-474).
**Apply to:** `MODE=pattern-map` — all four touch points must be added for consistency; missing any one leaves an existing structural symmetry broken (e.g. help text mentions a mode with no next-step hint).

### Read-only-mode prompt template skeleton
**Source:** `prompts/research.md` (full file, 32 lines) and `prompts/check.md` (full file, 45 lines) — both structurally identical: role statement → working-dir/phase/date header → ordered "read first" list → `{{PHASE_SECTION}}` block → numbered task questions → explicit `Output: write ...` line with phase-dir-discovery instruction → required-sections list → closing read-only constraint + summary-on-completion instruction.
**Apply to:** `prompts/pattern-map.md` — follow this skeleton exactly; substitute the "read first" list and task questions with the pattern-mapping equivalent (per Decision 3, mirror the local `gsd-pattern-mapper` subagent's responsibilities).

## No Analog Found

None — all 5 files/changes in this scope have a close, structurally exact analog already in the codebase.

## Metadata

**Analog search scope:** `scripts/gsd-dispatch.sh`, `scripts/gsd-dispatch-debug.sh`, `prompts/*.md`, `tests/test-gsd-dispatch*.sh`, `/Users/bryan/.claude/agents/gsd-pattern-mapper.md`
**Files scanned:** 4 primary target files + 7 existing prompt templates + 1 pattern-mapper agent definition
**Pattern extraction date:** 2026-08-20
**Out of scope (not analyzed):** 8.3 soft idle timeout — deferred per CONTEXT.md Decision 1, will get its own pattern-mapping pass (dispatched via the new `MODE=pattern-map` this phase delivers) in a later planning pass (`08-02-PLAN.md`).
