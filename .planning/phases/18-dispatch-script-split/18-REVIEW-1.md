---
status: issues_found
files_reviewed: 15
critical: 0
high: 2
medium: 3
low: 4
total: 9
iteration: 1
max_iterations: 3
---

# Phase 18 Code Review Report
**Date / Reviewer / Commit range reviewed**

2026-09-04 / gsd-code-reviewer / `4c9a5c8..a0135a9` (9 commits: baseline artifacts → 18-01-SUMMARY; confirmed via SUMMARY key-files + `git log --oneline 4c9a5c8..a0135a9`)

## Summary

0 CRITICAL, 2 HIGH, 3 MEDIUM, 4 LOW.

Review focused on the three runtime scripts + shim + install.sh + test changes, since `scripts/gsd-dispatch-opencode.sh` is byte-identical to the already-reviewed `e0985d6` baseline (verified: `diff` against `e0985d6:scripts/gsd-dispatch.sh` → IDENTICAL). All 4 core test suites and the shim routing were re-run and pass (58/58, 13/13, 12/12, 11/11).

## Issues

### CRITICAL

(none)

### HIGH

- **`scripts/gsd-dispatch-hermes.sh:210-213`** — `set -euo pipefail` abort in the agent.log fallback: line 210 (RESULT grep) is guarded with `|| true`, but the fallback at lines 212-213 is NOT. When `hermes chat` produces no session_id in RESULT **and** `~/.hermes/logs/agent.log` has no `platform=cli` match (or the file doesn't exist — the common fresh-install case), `grep` returns 1, the pipefail pipeline fails, the `SESSION_ID="$(...)"` assignment returns non-zero, and `set -e` terminates the script **after the dispatch already ran**, skipping `write_manifest_end`, telegram alert, and exit-code forwarding. I verified this empirically: a stub hermes that returns "PONG"/exit 0 with no agent.log produced `EXIT=1`, a manifest stuck at `status: in_progress`, and no end section. The `ses_unknown-$(date +%s)` sentinel at line 215 is dead code in this path. fix_hint: append `|| true` inside the fallback substitution (`... | cut -d= -f2 || true)`) or wrap the fallback in `SESSION_ID="${SESSION_ID:-...}"` defensively — matching the guard style already used on line 210.

- **`scripts/gsd-dispatch-hermes.sh:219-225`** — 0-byte log check can never fire for an empty hermes result: `LOG_FILE` is written by `printf '%s\n' "$RESULT" | sed ... > "$LOG_FILE"` (line 206). If hermes returns empty output, `printf` still emits a single newline → `LOG_SIZE` = 1, so the `-eq 0` "士兵執行失敗" branch is unreachable for genuinely empty output. Combined with the exit-code-forwarding design (0→0), a hermes run that exits 0 but produces no output is treated as success — the liveness guard silently no-ops. Verified: `printf '%s\n' "" | wc -c` → 1. fix_hint: capture log size before the forced newline (e.g. `LOG_SIZE=${#RESULT}` or `wc -c` on RESULT), or treat `DISPATCH_RC -eq 0 && [[ -z "$RESULT" ]]` as suspicious.

### MEDIUM

- **`scripts/gsd-dispatch-hermes.sh:11,17`** — `--dry-run` first-position flag rejected: the arg-scan loop (line 11) explicitly accepts `--dry-run` in any position and strips it into `DISPATCH_DRY_RUN`, but the flag-rejection guard (line 17) rejects any `--*` in `$1`. `bash scripts/gsd-dispatch-hermes.sh --dry-run 18` → exit 1 "不接受旗標作為第一個參數", while `18 --dry-run` → works. The parser and the guard contradict each other; the documented/tested path uses `DISPATCH_DRY_RUN=1` env so this inconsistency is silent in CI. fix_hint: check `--dry-run` before the `--*` guard, or drop the CLI flag entirely and rely on env (document it).

- **`scripts/gsd-dispatch-hermes.sh:234-242`** — `SUMMARY` is never assigned before `write_manifest_end`, so hermes manifests always record `summary_md: ""` even on successful execute (opencode.sh sets `SUMMARY=` at line 840 before end-write). finalize reads `summary_md` to locate and embed the SUMMARY content (and to infer success via content), so hermes dispatches lose the audit-trail linkage that opencode dispatches have. Verified: no `SUMMARY=` assignment exists in hermes.sh. fix_hint: assign `SUMMARY="$OUT_FILE"` when `MODE=execute` before calling `write_manifest_end` (or set the env directly).

- **`scripts/gsd-dispatch-hermes.sh:245-248`** — telegram alert relies on `hermes send --to telegram`, which is a hermes-CLI capability that is stubbed in tests but unverified against the real binary (Phase 19 defers real dispatch). A `hermes send` failure is swallowed by `|| true` with no log, so a silently-broken alert path is indistinguishable from success. This is a verification gap rather than a defect, but it's the alert that ops depends on. fix_hint: log a one-line warning when `hermes send` fails (e.g. `|| echo "⚠️ telegram alert failed" >> "$LOG_FILE"`), and confirm `hermes send` exists in Phase 19.

### LOW

- **`scripts/gsd-dispatch-hermes.sh:210-213`** — session-ID attribution race: `grep "platform=cli" | tail -1` picks the *last* cli turn in agent.log; concurrent hermes dispatches can attribute another dispatch's session. Acknowledged fallback design; primary RESULT grep usually wins. (LOW, documented.)

- **`scripts/gsd-dispatch-hermes.sh:25-35`** — `read_hermes_config_model()` embeds `$HERMES_CONFIG` directly into a python3 `-c` string; a `$HOME` path containing a quote/backslash breaks the Python source (silently swallowed by `2>/dev/null || true` → default model). Also called twice when non-empty (line 34). Prefer passing the path via env like `build_prompt` does. (LOW, robustness.)

- **`scripts/gsd-dispatch.sh:5,8-16`** — shim silently routes any non-`hermes` value (including typos like `Hermes`/`hermes `) to opencode. This is a deliberate, documented INFO-3 fallback, but a `RUNTIME=hermes ` (trailing space) typo would silently launch an opencode dispatch — opposite of the fail-closed MODE gate elsewhere. Acceptable per locked decision; flagging for awareness. (LOW.)

- **`scripts/dispatch/archive/hermes.cjs`** (moved + `PROJECT_DIR` depth fix `4b91297`) — archived adapter is now only exercised by `test-hermes-workflow.sh` (11/11 PASS). The `dispatch` subcommand and its heartbeat/idle-watcher interplay are dead code kept for reference; if Phase 19 revives hermes workflow usage, note that `--run-budget` semantics in the archived path were never real-verified either. (LOW, informational.)

## Verification of plan claims

- `grep -c hermes scripts/gsd-dispatch-opencode.sh` → 0 ✓ (independence claim holds)
- `grep -c 'idle|heartbeat|node' scripts/gsd-dispatch-hermes.sh` → the only match is a header *comment* line 4 ("不經 Node.js"), not code ✓ (the SUMMARY's grep claim is technically off by 1 but the substance — no such mechanisms in the implementation — is correct)
- Shim routing `RUNTIME=hermes`/`opencode`/invalid → all verified dry-run routes correctly ✓
- All 4 core suites re-run green (58/58 + 13/13 + 12/12 + 11/11) ✓
- `bash -n` on all three scripts ✓

## Locked-decision compliance

- D1 (shim) ✓, D2 (archive) ✓, D3 (accepted duplication — note the `session_id` fallback and manifest-logic duplication between the two runtime scripts is by-design per D3) ✓, D4 (install) ✓, D5 (docs) ✓, D6 (defer real hermes dispatch to Phase 19) ✓. No CONTEXT.md or PROJECT.md locked decision is violated.

## Recommendation

Do **not** merge as-is. Fix the 2 HIGH issues first — both are in `gsd-dispatch-hermes.sh` and both are small, low-risk one-liners:

1. Guard the agent.log fallback against `set -e` (`|| true` / defensive assignment) — this is the highest-risk item because it can abort a dispatch *after* the soldier ran, leaving a permanently `in_progress` manifest and a false failure exit.
2. Fix the 0-byte-log liveness check so an empty hermes result is actually detected.

Then apply the MEDIUMs (order: summary_md linkage for audit completeness, telegram-failure logging, `--dry-run` position handling). No opencode/finalize/install-side changes are required — the opencode script is an untouched reviewed baseline, finalize consumes hermes manifests correctly (`runtime_session_id` → `runtime` precedence verified), and install.sh adds the new command cleanly with an existence check. After the 2 HIGH fixes, re-run `test-gsd-dispatch-hermes.sh` (13/13) and the other three suites before shipping; real hermes dispatch verification stays deferred to Phase 19 as locked.