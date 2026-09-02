# Phase 10 Code Review Report

**Date**: 2026-09-02 (re-review after `c23e468`)
**Reviewer**: gsd-code-reviewer (opencode / deepseek-v4-flash)
**Commit range reviewed**: `bf0e49d..c23e468` (base `63d08b1`; Tasks 1-7 + SUMMARY + review-fix commit)

Changed files in range:
`scripts/gsd-dispatch.sh`, `scripts/gsd-dispatch-finalize.sh`, `scripts/gsd-dispatch-debug.sh`,
`install.sh`, `.gitignore`, `tests/test-gsd-dispatch.sh`, `tests/test-gsd-dispatch-finalize.sh`,
`tests/test-gsd-dispatch-debug.sh`, `tests/test-cross-project-e2e.sh`,
`DEVELOPMENT-WORKFLOW.md`, `README.md`.

## Summary

**0 CRITICAL, 0 HIGH, 1 MEDIUM, 6 LOW**

This is the re-review of the follow-up commit `c23e468`, which resolved the 3 MEDIUM items
from the prior review. Verification performed (read-only; temp-dir fixtures only):

- `tests/test-gsd-dispatch.sh` → 54 PASS / 0 FAIL
- `tests/test-gsd-dispatch-finalize.sh` → 9 PASS / 0 FAIL
- `tests/test-gsd-dispatch-debug.sh` → 11 PASS / 0 FAIL
- `tests/test-cross-project-e2e.sh` → 10 PASS / 0 FAIL (soapwavehealing block is `DISPATCH_DRY_RUN=1`, read-only)
- `git check-ignore -v .planning/soldier-logs/phase-9-...-manifest.json` → rc=0 (M-2 fixed)
- Empirically confirmed `mode_pending` renders a legacy `git_before:"HEAD\nno-git"` manifest as a single clean row (M-3 fixed)
- Confirmed the `HEAD\nno-git` unborn-branch fix and 3-tier session-id fallback behave as claimed

Prior MEDIUMs status:
- **M-2 (.gitignore)** — FIXED. Pattern now `/-manifest.json`, matches real manifest names; verified.
- **M-3 (mode_pending legacy row garbling)** — FIXED. `git_before` newlines normalized before table render; verified.
- **M-1 (finalize race)** — DOCUMENTED, still unmitigated (carried as MEDIUM below).

Locked-decision compliance: no marker-namespace changes, no central-repo push; install/README/docs
match ROADMAP/CONTEXT. Boundary respected.

## Issues

### CRITICAL

None.

### HIGH

None.

### MEDIUM

- **`scripts/gsd-dispatch-finalize.sh:86-100` (+ `scripts/gsd-dispatch.sh:467`) — finalize-vs-in-flight-dispatch race is acknowledged but still unmitigated.** The fix commit only added a NOTE documenting it; no guard ships. `finalize` picks the newest `finalized:false` manifest with no check that the dispatch process is still alive (no `timestamp_end`, no PID check). If it runs while a dispatch is in progress — realistic once Phase 11 auto-finalizes, or a human runs it eagerly — it stamps the start-only manifest `finalized:true` and writes an event YAML labeled `interrupted`; the still-running dispatch then reopens the manifest at `write_manifest_end`, appends the end section and sets `finalized` back to `false`, leaving a stale `interrupted` YAML that requires a second manual finalize. Phase 10 is the hardening phase for exactly this path, and its own E2E (7a/7b) deliberately serializes finalize to avoid it. *Fix hint*: have finalize refuse to finalize a manifest whose dispatch is still alive (derive the PID from the `LOG_TS` suffix and `pgrep` it), or require `timestamp_end` before stamping `finalized:true`, or add a per-project `flock`/lockfile. If deferred to Phase 11, keep the NOTE and record it in the audit-workflow doc as an explicit open risk.

### LOW

- **`scripts/gsd-dispatch.sh:382-384` — fabricated session-id sentinel enters audit data.** When no session can be derived, the manifest/YAML records `ses_unknown-<epoch>`. This is the plan's documented choice (CONTEXT #2, 「仍可追蹤」) and defensible, but (a) it does not match the `ses_[A-Za-z0-9_]+` session pattern (contains `-`), and (b) will be counted as a real session by downstream aggregators unless they filter the prefix. *Fix hint*: keep the sentinel but make it unambiguously non-session (e.g. `unknown-<epoch>`), and document that aggregators must exclude it.
- **`scripts/gsd-dispatch.sh:379-381` — env fallback can misattribute a stale user-exported `OPENCODE_SESSION_ID`** to a dispatch whose log merely lacks the session line (e.g. `DISPATCH_LOG_LEVEL=INFO`). Acceptable per design, but the manifest value is not obviously marked as env-derived. *Fix hint*: record a provenance flag (e.g. `session_source: env|log|unknown`) so aggregators can weigh trust.
- **`scripts/gsd-dispatch.sh:370` — stale function comment.** `extract_session_id()`'s inline comment still says `→ stdout ses_... 或 ""`, but it now always returns a value (sentinel when nothing found). Harmless comment drift; misleading to the next maintainer.
- **`tests/test-gsd-dispatch.sh:624` — the "cross-project call from /tmp" assertion couples to the real `$HOME/.claude/gsd-addon` install.** It runs the freshly installed wrapper without `GSD_ADDON_HOME`, so the wrapper's default path resolves to the real pre-existing install rather than the isolated `INSTALL_PREFIX/addon` created by the test. Passes on this machine (which has the real install) but will false-fail on a clean environment even though the code under test is correct. *Fix hint*: run the assertion with `GSD_ADDON_HOME="$INSTALL_PREFIX/addon"`.
- **`scripts/gsd-dispatch.sh:594` — parallel dispatches in one project share the single `$LOG_DIR/.idle-fired` marker (pre-existing).** Concurrent dispatches write/remove the same marker path, so under unlucky interleaving one dispatch's cleanup can delete another's marker between the idle-watcher's write and the parent's `-f` check, misclassifying an idle-kill (125) as a hard timeout (124). Not introduced here, but Phase 10's new parallel E2E (7a) exercises this path. Impact is log-classification only. *Fix hint*: make the marker per-dispatch (e.g. `.idle-fired-$$`).
- **`scripts/gsd-dispatch-finalize.sh:88` — candidate selection sorts reverse-lexicographically on the full path, so the phase prefix dominates the timestamp.** Among two unfinalized manifests from different phases, a stale earlier-phase one sorts before a newer later-phase one and is finalized first (e.g. a lingering phase-9 pending is picked ahead of a fresh phase-10). Pre-existing (Phase 9) and normally masked because finalize is run right after each dispatch, but it surfaces now that `mode_pending`/multi-project use the same scan. *Fix hint*: sort by the parsed `LOG_TS`/`dispatch_id` timestamp (or mtime), not by path.

## Recommendation

**No CRITICAL/HIGH issues — the phase can merge as-is.** The three prior MEDIUM findings were
addressed: two fixed in code (verified), one (the finalize race) now explicitly documented with a
workaround. The new code is additive, the four touched suites are green, assertions genuinely
exercise the fallback/fault paths, and no locked decisions are violated.

Optional follow-ups, in priority order (none block merge):
1. **M-1 finalize race** — add a `flock`/in-flight guard now while the concurrency behavior is fresh, or explicitly carry it to Phase 11 in the audit-workflow doc (the one gap that can produce silently-wrong audit data).
2. **LOW-4 test isolation** — set `GSD_ADDON_HOME="$INSTALL_PREFIX/addon"` in the `/tmp` wrapper call so it tests the code under test, not the real install.
3. **LOW-6 finalize sort** — sort by timestamp so stale cross-phase manifests don't preempt newer ones.
4. Remaining LOW items can be batched; none block merge.

Reviewed read-only — no source files were modified during this review.
