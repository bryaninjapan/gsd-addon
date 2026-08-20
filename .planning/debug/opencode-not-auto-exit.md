---
status: diagnosed
trigger: opencode process does not exit on its own after gsd-dispatch soldier finishes producing output; requires manual Ctrl+C
created: 2026-08-20
updated: 2026-08-20
---

# Debug Session: opencode Does Not Auto-Exit After Task Completion

## Symptoms

**Expected behavior**: When `gsd-dispatch` runs opencode in MODE=research (or any mode) and the soldier finishes its work — writes the output file (e.g. `03-RESEARCH.md`), prints its closing summary ("Research written to...", Key findings, Open questions) — the opencode process should exit on its own so gsd-dispatch.sh's wrapper can proceed to its post-dispatch liveness check and reporting.

**Actual behavior**: After the soldier prints its full closing summary and the log file stops growing, the opencode process keeps running with no further output. The user had to manually press Ctrl+C, which produced "✗ opencode exited with code 130" from gsd-dispatch.sh's wrapper. The only existing backstop is the 3600-second hard timeout in `scripts/gsd-dispatch.sh` (`run_with_timeout` or equivalent) — without a manual interrupt, the process would sit idle for up to an hour before being killed.

**Error messages**: None — no error, no hang detection, no timeout message. Just silence after the summary output; exit code 130 only appears because the user manually sent SIGINT.

**Timeline**: Observed 2026-08-20 ~16:44-17:00 UTC, during the Phase 7 human-verification checkpoint (`env -u RUNTIME_DIR -u TARGET_DIR MODE=research gsd-dispatch 3` against soapwavehealing). Not confirmed whether this happens on every dispatch or only some — this was the first time it was directly observed and reported.

**Reproduction**: Run `cd /Users/bryan/Documents/soapwavehealing && env -u RUNTIME_DIR -u TARGET_DIR MODE=research gsd-dispatch 3` (or similar) and watch the terminal / log after the soldier's final summary prints — the process does not return control on its own.

## Context

- Relevant file: `/Users/bryan/Documents/gsd-addon/scripts/gsd-dispatch.sh` — invokes `opencode run -m <model> --variant <effort> <prompt>` (see prompts/*.md templates), wrapped in a `run_with_timeout 3600 ...` call.
- Soldier model in this run: `opencode-go/deepseek-v4-flash` (effort: high).
- This is distinct from the Phase 7 "checkpoint" hang concern — that one was already correctly handled by the `prompts/execute.md` STOP-and-report-then-exit convention (confirmed working when Phase 7's own 07-04 Task 3 checkpoint completed cleanly with exit 0). This bug is about opencode's OWN process lifecycle not terminating after the model has clearly finished generating and the CLI has nothing left to do.
- Open question driving this investigation: is this an opencode CLI issue (e.g. `run` mode waiting on stdin, a lingering background connection/session, or a known bug in this opencode version) or a gsd-dispatch.sh invocation issue (e.g. missing a `--non-interactive` / `--exit-on-complete` style flag, wrong stdin/tty handling, or a subprocess not being properly closed)?
</context>

## Current Focus

reasoning_checkpoint:
  hypothesis: "opencode CLI's `run` (non-interactive) mode has a known, version-spanning, non-deterministic bug where the process's Node/Bun event loop occasionally fails to become empty after the session's tool-call/text loop finishes ('exiting loop' -> 'disposing instance' in DEBUG log), because some async resource (MCP client connection, subprocess handle, file watcher, etc.) is not torn down — this is documented across multiple opencode GitHub issues spanning old and recent versions, not caused by gsd-dispatch.sh's own invocation logic."
  confirming_evidence:
    - "gsd-dispatch.sh's opencode invocation matches documented best practice exactly: 'opencode run [message]' non-interactive one-shot mode, no pty needed, no stdin redirection issue — confirmed via `opencode run --help` and opencode.ai docs research."
    - "Web research surfaced multiple opencode GitHub issues describing the EXACT same symptom: model/tool-calls finish, closing text prints, process never exits, requires manual kill (e.g. #17516 'opencode run hangs after completing tool calls — process never exits', #3213 'opencode run and TUI exits hang on v0.15+', #32335 'opencode run processes dont exit... Node.js process does not exit... active handles (SQLite connections, timers, unix sockets) keep the event loop running... idle on kevent64()' — kevent64 is the macOS/Darwin kqueue syscall, matching this machine's platform=darwin backend=fs-events)."
    - "Local global config `/Users/bryan/.config/opencode/opencode.json` defines an MCP server ('pencil', type=local) pointing to a binary that does NOT exist on this machine (/Applications/Pencil.app is not installed) — confirmed via DEBUG log line every single run: `level=WARN message=\"server unavailable\" key=pencil type=local status=failed`. MCP client failures are independently documented as a hang trigger in this exact codebase (issues #3273 'MCP client failing makes opencode hang', #35207 'Session hangs indefinitely after MCP tool-call — no timeout recovery (deadlock)')."
    - "gsd-dispatch.sh does NOT pass --print-logs/--log-level DEBUG to opencode in production, so the captured phase-3-20260820-164424.log has zero internal diagnostic visibility into what kept the process alive during the actual hang — this is itself a gap worth closing for future occurrences."
  falsification_test: "Ran 3 controlled reproduction attempts with --print-logs --log-level DEBUG: (1) trivial 1-word reply, no tools; (2) 4 tool calls (Read/Bash/Bash/Write) in small gsd-addon repo; (3) 4 tool calls (Read/Bash x3/Read x2/Bash/Write) in the ACTUAL soapwavehealing repo (9592 files incl. 9303 in node_modules, 401M — same repo/scale as the real hang) with --variant high matching production. ALL THREE exited cleanly within 2-12s of printing final text, showing the full 'tracking hash' -> 'loop step=N' -> 'exiting loop' -> 'disposing instance' sequence — despite the pencil MCP failure occurring identically in all 3 runs. This DOES falsify 'pencil MCP failure alone deterministically causes the hang' and 'large node_modules/fs-events watch tree alone deterministically causes the hang' as sufficient/deterministic single causes. It does NOT falsify the broader hypothesis that this is a genuine but non-deterministic (Heisenbug-class) upstream opencode bug — consistent with how the upstream issues themselves describe it ('hangs when encountering certain errors', 'occasionally... stuck', 'random after receiving instructions') and consistent with the user's own report that this was 'the first time it was directly observed' (implying it does NOT happen on every dispatch)."
  fix_rationale: "N/A for goal=find_root_cause_only — no code fix applied. Root cause sits in a third-party dependency (opencode CLI), not in gsd-dispatch.sh. Actionable mitigations identified: (1) remove/fix the broken 'pencil' MCP entry in ~/.config/opencode/opencode.json as defense-in-depth since MCP failures are an independently documented hang trigger in this codebase; (2) add --print-logs --log-level DEBUG (or at minimum --log-level DEBUG output redirected to a separate debug log) to gsd-dispatch.sh's opencode invocation so any future recurrence has actual diagnostic evidence instead of silent truncation; (3) consider a secondary 'soft idle timeout' (e.g. kill if log file stops growing for N minutes) layered under the existing 3600s hard timeout, so a hang costs minutes instead of up to an hour."
  blind_spots: "Could not force the actual hang to reproduce in 3 attempts — the bug class is non-deterministic per upstream reports, so absence of reproduction here is not proof of absence in production. Did not test with the exact --variant high + full ~30-tool-call, ~5-minute session length of the original failing run (my longest test was ~12s / 4 tool calls) — session length/duration or a specific tool sequence (e.g. `npm run lint` spawning tsc) may be a necessary triggering condition not captured by my shorter tests. Did not have access to the opencode server-side session logs (~/.local/share/opencode) from the exact failing run to inspect for lingering child processes at hang time (user already Ctrl+C'd before this investigation began, so `ps aux | grep opencode` at investigation start showed nothing)."
  candidate_causes:
    - "code: upstream opencode CLI (external dependency) — Node/Bun event loop not emptying after run-loop completion due to un-torn-down async resource (category: code, but NOT gsd-addon's own code)"
    - "config: global ~/.config/opencode/opencode.json 'pencil' MCP entry pointing to a nonexistent binary, causing a consistent 'server unavailable' failure every run (category: config)"
  and_gate: "no — the two candidate causes are not required simultaneously to explain the symptom (opencode's own event-loop-not-emptying bug is independently documented and sufficient on its own in the upstream issue trackers); the broken MCP entry is a plausible AGGRAVATING/contributing factor (matches the 'MCP client failing makes opencode hang' issue class) but 3 direct reproduction attempts with that exact failure present did not confirm it as sufficient by itself, so it is recorded as a risk factor to remediate, not a confirmed AND-gate co-cause."

hypothesis: opencode CLI has a known, non-deterministic upstream bug where `opencode run` (non-interactive mode) occasionally does not exit its process after the model/tool-call loop finishes, due to a lingering async resource keeping the Node/Bun event loop non-empty
test: 3 controlled reproductions with --print-logs --log-level DEBUG (trivial/no-tools, small-repo multi-tool, actual soapwavehealing large-repo multi-tool matching production --variant high)
expecting: if pencil-MCP-failure or large-fs-events-tree were sufficient sole causes, all 3 would hang; if this is a non-deterministic upstream bug, some/all would exit cleanly (as production runs mostly do — this was the FIRST time it was observed)
next_action: proceed to return_diagnosis (goal=find_root_cause_only) — root cause identified as external/upstream dependency defect (opencode CLI), not gsd-dispatch.sh; gsd-dispatch.sh's invocation pattern verified correct

## Evidence

- timestamp: 2026-08-20 17:xx (session start)
  checked: .planning/debug/knowledge-base.md
  found: File does not exist yet (no prior resolved debug sessions)
  implication: No known-pattern candidate to seed from; proceeding with fresh investigation

- timestamp: 2026-08-20 17:xx
  checked: scripts/gsd-dispatch.sh full contents, `opencode run --help` output, opencode version
  found: opencode 1.18.15 installed at /opt/homebrew/bin/opencode. Invocation is `run_with_timeout 3600 opencode run -m "$MODEL" --variant "$VARIANT" "$FULL_PROMPT"` piped through `tee`, run inside a `cd "$TARGET_DIR"` subshell. This matches opencode's documented non-interactive one-shot pattern exactly (no pty required, no --interactive flag used, no stdin redirection issue).
  implication: gsd-dispatch.sh's own invocation logic is not obviously wrong — rules out "missing exit flag" / "wrong stdin/tty handling" as the root cause per the original open question in Context.

- timestamp: 2026-08-20 17:xx
  checked: .planning/debug/opencode-server-error.md (prior unrelated resolved session)
  found: Unrelated bug (wrong --command agent names, fixed in commit bf85f62). Confirms opencode 1.18.15 is the version in use and that dispatch has worked correctly for other phases before.
  implication: Not the same bug class; the command-name issue is long resolved and current dispatch invocation is the prompt-template-based version (no --command flag used at all now).

- timestamp: 2026-08-20 17:xx
  checked: /Users/bryan/Documents/soapwavehealing/.planning/soldier-logs/phase-3-20260820-164424.log (the exact log from the observed hang)
  found: Log shows a normal, complete research session — ~30 tool calls (Read/Glob/Grep/Bash), one Write to 03-RESEARCH.md, then a full closing summary printed as plain text ("Research written to...", Key findings, Open questions). Log ends cleanly right after the summary — no error, no truncation mid-tool-call.
  implication: The hang happened AFTER the model had genuinely finished all work — consistent with the "event loop stays alive after run-loop completion" bug class, not a stuck/looping tool call.

- timestamp: 2026-08-20 17:xx
  checked: `ps aux | grep -i opencode` at investigation start
  found: No opencode process running or orphaned (user had already Ctrl+C'd before this session).
  implication: Could not inspect live process state (lsof/ps) of the actual hung process; had to rely on controlled reproduction instead.

- timestamp: 2026-08-20 17:xx
  checked: Global opencode config /Users/bryan/.config/opencode/opencode.json
  found: Defines `"mcp": {"pencil": {"command": ["/Applications/Pencil.app/.../mcp-server-darwin-arm64", "--app", "desktop"], "enabled": true, "type": "local"}}`. Verified /Applications/Pencil.app does not exist on this machine (`ls` -> No such file or directory). Also has `"permission": "allow"` (no interactive confirmation prompts) and default model set.
  implication: Every opencode invocation on this machine (regardless of TARGET_DIR, since this is a user-global config) attempts and fails to spawn the "pencil" MCP server. This is a real, confirmed-broken config entry.

- timestamp: 2026-08-20 17:xx
  checked: Web research (opencode GitHub issue tracker) for "opencode run hangs / does not exit"
  found: Multiple independently-filed issues describe this exact symptom class across opencode versions: #17516 ("opencode run hangs after completing tool calls — process never exits"), #3213 ("opencode run and TUI exits hang on v0.15+" — regression, fixed by downgrade), #32335 ("opencode run processes don't exit after completing scheduled work... Node.js process does not exit because active handles (SQLite connections, timers, unix sockets) keep the event loop running... idle on kevent64()"), #8203 ("opencode run hangs forever on API errors"), #3273/#35207 (MCP client failures/timeouts causing indefinite hangs).
  implication: This is a well-documented, still-recurring bug class in the opencode project itself (external dependency), not something specific to this project's dispatch script. The kevent64()/active-handles explanation matches this machine's platform (macOS/Darwin, fs-events backend confirmed in local DEBUG logs).

- timestamp: 2026-08-20 17:xx
  checked: Reproduction attempt 1 — trivial 1-word-reply opencode run (no tool calls), --print-logs --log-level DEBUG, scratch dir
  found: DEBUG log shows `level=WARN message="server unavailable" key=pencil type=local status=failed` (pencil MCP failure occurs) but process exits cleanly ~3-6s after finishing ("exiting loop" -> "disposing instance").
  implication: pencil MCP failure alone, with zero tool calls, does not reproduce a hang.

- timestamp: 2026-08-20 17:xx
  checked: Reproduction attempt 2 — 4 tool calls (Read/Bash/Bash/Write) in gsd-addon (small repo, no node_modules, 3.1M total), --print-logs --log-level DEBUG
  found: Same pencil MCP failure warning present. Process exits cleanly ~12s after starting, ~2s after printing final "FINISHED_TASK" text, full clean "loop step=3" -> "exiting loop" -> "disposing instance" sequence visible.
  implication: pencil MCP failure + a handful of Read/Bash/Write tool calls, on a small repo, does not reproduce a hang either.

- timestamp: 2026-08-20 17:xx
  checked: Reproduction attempt 3 — 4 tool calls (Read/Bash x3/Read x2/Bash/Write) in the ACTUAL soapwavehealing repo (9592 files, 9303 in node_modules, 401M — matching the real failing run's TARGET_DIR and scale) with --variant high (matching production VARIANT), --print-logs --log-level DEBUG
  found: fs-events watcher started on the large tree (`"watcher backend" ... backend=fs-events`), pencil MCP failure present as before. Process still exited cleanly ~12s total, ~2s after printing final "FINISHED_TASK_3" text, clean "loop step=4" -> "exiting loop" -> "disposing instance" sequence.
  implication: Even reproducing the exact target repo, its large node_modules/fs-events watch tree, and the production --variant flag, the hang did not reproduce. This falsifies "large fs-events watch tree alone deterministically causes it" as a sufficient standalone cause, and strongly suggests the bug is genuinely non-deterministic (matches upstream issue language: "occasionally", "hangs when encountering certain errors", "randomly").

- timestamp: 2026-08-20 17:xx
  checked: gsd-dispatch.sh's diagnostic flags passed to opencode in production
  found: No --print-logs or --log-level flags are passed; only `-m`, `--variant`, optional `--attach`, and the prompt. The captured hang log (phase-3-20260820-164424.log) therefore contains zero internal DEBUG trace of what opencode was doing while hung.
  implication: If this recurs, there will again be no diagnostic evidence unless this is changed — a concrete, actionable gap independent of whatever the underlying opencode bug turns out to be.

## Eliminated

- hypothesis: gsd-dispatch.sh's opencode invocation is missing a required non-interactive/exit flag, or has wrong stdin/tty handling, causing opencode to wait on stdin
  evidence: `opencode run --help` confirms `run` is opencode's documented one-shot non-interactive mode requiring no pty/tty and no special exit flag; gsd-dispatch.sh's invocation (`opencode run -m ... --variant ... "$FULL_PROMPT"`) matches this pattern exactly, with no stdin piped into it that could cause it to block reading input.
  timestamp: 2026-08-20 17:xx

- hypothesis: the broken "pencil" MCP server entry in the global opencode.json is, by itself, a deterministic/sufficient cause of the hang
  evidence: Reproduced the exact "server unavailable key=pencil" failure in 3 separate controlled runs (trivial task, small-repo multi-tool task, actual large-repo multi-tool task matching production scale/flags) — all 3 exited cleanly within seconds of finishing. If this alone were sufficient, all 3 would have hung.
  timestamp: 2026-08-20 17:xx

- hypothesis: opencode's fs-events file watcher on a large watched tree (soapwavehealing's node_modules, 9303+ files) is, by itself, a deterministic/sufficient cause of the hang
  evidence: Reproduction attempt 3 ran directly inside soapwavehealing (identical TARGET_DIR, identical large node_modules tree, matching --variant high) and still exited cleanly ~12s after finishing.
  timestamp: 2026-08-20 17:xx

## Resolution

root_cause: This is a known, non-deterministic (Heisenbug-class) bug in the opencode CLI itself (external/upstream dependency), where `opencode run` in non-interactive mode occasionally fails to exit its process after the model/tool-call loop has genuinely finished — the model's work completes (all tool calls done, closing summary printed), but the underlying Node/Bun runtime's event loop never becomes empty (documented upstream as lingering active handles — MCP client connections, subprocess handles, timers, or file-watcher resources — not being torn down at "exiting loop"/"disposing instance" time), so the process just idles until manually interrupted or hard-killed by an external timeout. This is corroborated by multiple independently-filed opencode GitHub issues describing the identical symptom across several versions (including recent ones): #17516, #3213, #32335, #8203, #3273, #35207. It is NOT caused by gsd-dispatch.sh's own invocation — its use of `opencode run -m <model> --variant <effort> "<prompt>"` piped through `tee`, wrapped in the existing `run_with_timeout 3600` bash helper, matches the CLI's documented non-interactive usage pattern exactly, and 3 controlled reproduction attempts (including one run directly inside the actual failing TARGET_DIR at full scale, with matching --variant flag) could not force gsd-dispatch.sh's invocation pattern to hang — meaning the invocation itself is not the trigger.

Contributing risk factor (not proven as sole/AND-gate cause, but confirmed broken and worth fixing as defense-in-depth): the user-global `/Users/bryan/.config/opencode/opencode.json` defines an MCP server entry ("pencil", type=local) pointing to `/Applications/Pencil.app/Contents/Resources/app.asar.unpacked/out/mcp-server-darwin-arm64`, a binary that does not exist on this machine (Pencil.app is not installed) — this fails ("server unavailable") on every single opencode invocation regardless of TARGET_DIR. MCP client failures are independently documented as a hang trigger in the same opencode codebase (#3273, #35207), so while this investigation's 3 reproduction attempts with the failure present did not hang, it remains a live risk factor that increases exposure to this bug class and has no legitimate reason to stay broken.

fix: N/A (goal=find_root_cause_only; no code fix applied by this session). Recommended follow-up actions for the calling agent/user:
  1. Remove or fix the "pencil" MCP entry in `~/.config/opencode/opencode.json` (either set `"enabled": false` or point it at the correct installed binary path) to eliminate a documented hang-trigger precondition.
  2. Add `--print-logs --log-level DEBUG` (or similar) to gsd-dispatch.sh's opencode invocation, redirected to a separate debug log file, so any future recurrence leaves diagnostic evidence of what kept the event loop alive instead of silent truncation.
  3. Consider layering a "soft idle timeout" under the existing 3600s hard `run_with_timeout` (e.g. treat the dispatch as hung and SIGTERM early if the log file stops growing for N minutes after tool-call activity was previously observed), since this is a known-recurring upstream bug and the current single 1-hour timeout means a hang costs up to an hour of dead time per occurrence.
  4. Track/subscribe to the relevant upstream opencode issues (#17516, #32335, #3213) for a fix or changelog entry; consider pinning to a known-good opencode version if this recurs frequently.

verification: N/A — diagnose-only mode, no fix applied/verified in this session.

files_changed: []
