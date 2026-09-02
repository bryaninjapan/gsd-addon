# Phase 10 Code Review Report

**Date**: 2026-09-02
**Reviewer**: gsd-code-reviewer (opencode / deepseek-v4-flash)
**Commit range reviewed**: `bf0e49d..46bc174` (8 commits, Tasks 1-7 + SUMMARY)

Changed files in range:
`scripts/gsd-dispatch.sh`, `scripts/gsd-dispatch-finalize.sh`, `scripts/gsd-dispatch-debug.sh`,
`install.sh`, `tests/test-gsd-dispatch.sh`, `tests/test-gsd-dispatch-finalize.sh`,
`tests/test-gsd-dispatch-debug.sh`, `tests/test-cross-project-e2e.sh`,
`DEVELOPMENT-WORKFLOW.md`, `README.md`.

## Summary

**0 CRITICAL, 0 HIGH, 3 MEDIUM, 4 LOW**

Verification performed during review (read-only; temp-dir fixtures only):
- `tests/test-gsd-dispatch.sh` → 54 PASS / 0 FAIL
- `tests/test-gsd-dispatch-finalize.sh` → 9 PASS / 0 FAIL
- `tests/test-gsd-dispatch-debug.sh` → 11 PASS / 0 FAIL
- `tests/test-cross-project-e2e.sh` → 10 PASS / 0 FAIL (soapwavehealing section is `DISPATCH_DRY_RUN=1`, read-only)
- Confirmed the `HEAD\nno-git` unborn-branch fix and session-id 3-tier fallback behave as claimed.
- Confirmed `.gitignore` does **not** ignore the actual manifest filenames (see M-2).
- Confirmed legacy `HEAD\nno-git` manifests garble `mode_pending` table output (see M-3).

Locked-decision compliance: no marker-namespace changes, no central-repo push; install/README/docs
updates match ROADMAP/CONTEXT. Boundary respected.

## Issues

### CRITICAL

None.

### HIGH

None.

### MEDIUM

- **`scripts/gsd-dispatch-finalize.sh:86-105` (+ `scripts/gsd-dispatch.sh:448-471`) — finalize-vs-in-flight-dispatch lost-update race is unmitigated, and Phase 10 is the hardening phase for exactly this.** `finalize` picks the newest `finalized:false` manifest with no check that the dispatch process is still alive. If it runs while a dispatch is in progress (realistic once Phase 11 auto-finalizes, or a human runs it eagerly), it stamps a start-only manifest `finalized:true` and writes an event YAML labeled `interrupted`. The still-running dispatch then reopens the manifest at `write_manifest_end`, appends the end section, and sets `finalized` back to `false` (`gsd-dispatch.sh:467`) — leaving a stale `interrupted` YAML and requiring a second manual finalize. The phase's own E2E sidesteps this by deliberately serializing finalize after the dispatches finish (`依序 finalize …避免競態;finalize.sh 無鎖機制`), so it is a known gap, but no guard ships with this phase. *Fix hint*: have finalize refuse to finalize a manifest whose dispatch is still running (derive PID from the `LOG_TS` suffix and `pgrep` it), or require `timestamp_end` before stamping `finalized:true`, or add a per-project lockfile.

- **`.gitignore:5` — the manifest-ignore pattern never matches real files.** The rule is `/.planning/soldier-logs/*.manifest.json`, but actual manifest names are `phase-<PHASE>-<LOG_TS>-manifest.json` (dash separator). Verified: `git check-ignore -v` returns rc=1 for real files, and `git status` shows them as untracked (`??`). Every dispatch therefore leaves an unignored manifest (containing the full project path, model, and git SHAs) in the tree, and any `git add .` during phase commits can sweep them in — exactly the class of staging artifact Phase 9's commit `62b9710` meant to ignore. *Fix hint*: change the pattern to `/.planning/soldier-logs/*-manifest.json` (or `**/-manifest.json`).

- **`scripts/gsd-dispatch-debug.sh:427-429` — `mode_pending` table output garbles legacy manifests.** Manifests written before the Task 4 fix can carry `git_before` = the two-line `HEAD\nno-git` garbage (json-escaped `\n`, so they parse fine). `mode_pending` prints the value verbatim in the table, producing a broken split row (verified empirically; `--json` is unaffected because it escapes). Since `mode_pending` is precisely the tool for inspecting pending/legacy dispatches, it should tolerate them. *Fix hint*: normalize `git_before` to its first line before rendering, e.g. `m.get("git_before", "").splitlines()[0] if …`.

### LOW

- **`scripts/gsd-dispatch.sh:382-384` — fabricated session-id sentinel enters audit data.** When no session can be derived (e.g. `DISPATCH_LOG_LEVEL=INFO` suppresses the `message=created` line and `OPENCODE_SESSION_ID` is unset), the manifest/YAML now records `ses_unknown-<epoch>` instead of empty. This is the plan's documented choice (CONTEXT #2, 「仍可追蹤」) and is defensible, but it (a) does not match the `ses_[A-Za-z0-9_]+` session pattern (contains `-`), and (b) will be counted as a real session by Phase 11 aggregators unless they filter the prefix. Also note the env fallback can misattribute a *stale* user-exported `OPENCODE_SESSION_ID` to a dispatch whose log merely lacks the line. *Fix hint*: keep the sentinel but make it unambiguously non-session (e.g. `unknown-<epoch>`), and document that aggregators must exclude it.

- **`scripts/gsd-dispatch.sh:370` — stale function comment.** `extract_session_id()`'s inline comment still says `→ stdout ses_... 或 ""`, but the function now always returns a value (sentinel when nothing found). Comment drift; harmless but misleading to the next maintainer.

- **`tests/test-gsd-dispatch.sh:624` — the "cross-project call from /tmp" assertion couples to the real `$HOME/.claude/gsd-addon` install.** The call runs the freshly installed wrapper without `GSD_ADDON_HOME`, so the wrapper's default path resolves to the real pre-existing install rather than the isolated `INSTALL_PREFIX/addon` created by the test. It passes on this machine (which has the real install) but will fail on a clean environment even though the code under test is correct. *Fix hint*: run the assertion with `GSD_ADDON_HOME="$INSTALL_PREFIX/addon"`.

- **`scripts/gsd-dispatch.sh:594` (+ `:97-99`, `:114-116`) — parallel dispatches in one project share the single `$LOG_DIR/.idle-fired` marker (pre-existing).** Concurrent dispatches write/remove the same marker path, so under unlucky interleaving one dispatch's cleanup can delete another's marker between the idle-watcher's write and the parent's `-f` check, misclassifying an idle-kill (125) as a hard timeout (124). Not introduced here, but Phase 10's new parallel E2E (7a) exercises this path. Impact is log-classification only. *Fix hint*: make the marker per-dispatch (e.g. `.idle-fired-$$`).

## Recommendation

**No CRITICAL/HIGH issues — the phase can merge as-is**; the new code is additive, the tests are strong (all four touched suites pass, assertions genuinely exercise the fallback paths), and no locked decisions are violated.

If you want to ship the hardening phase with its own findings closed, fix in this order:
1. **M-2 (.gitignore pattern)** — one-line change, highest bang-for-buck; prevents audit manifests from being accidentally committed.
2. **M-1 (finalize race)** — add a small guard now while the concurrency behavior is fresh, or explicitly defer to Phase 11 and note it in the audit workflow doc (it is the one gap that can produce silently-wrong audit data).
3. **M-3 (mode_pending legacy rows)** — normalize `git_before` before printing.
4. LOW items can be batched later; none block merge.

Reviewed read-only — no source files were modified during this review.