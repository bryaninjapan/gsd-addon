---
phase: 8.3
type: research
title: "Dispatch Central Audit Log System — Log Structure, Session ID Availability, Concurrency & Architecture"
date: 2026-08-24
status: ready-for-plan
---

# Phase 8.3 Research: Dispatch Central Audit Log System

## Executive Summary

Phase 8.3 builds a **central dispatch audit log system**: capture every dispatch's events into a
structured per-dispatch record, track it locally while it is "in flight", and push it to an
**independent central repository** via a user-triggered `gsd-dispatch-finalize` command (方案 B,
already locked in `08-03-DISCUSS-FINAL.md`).

This research resolves the four open verification items from that discussion with **hard evidence
from the live codebase and logs**, and settles the architecture questions a planner would otherwise
have to re-derive:

1. **Log location**: the ROADMAP's research scope says `soapwavehealing/.planning/dispatch-logs/`
   — **that directory does not exist**. All dispatch logs live in `<project>/.planning/soldier-logs/`.
   The planner should target `soldier-logs/`, not `dispatch-logs/`.
2. **OpenCode session ID is obtainable, reliably, today** — via the `-debug.log` that Phase 8.1
   already produces (`--print-logs`). Extracted as `id=ses_...` / `session.id=ses_...`. The biggest
   previously-open unknown is RESOLVED. `--format json` is a richer (unused) alternative; see
   Recommended Approach.
3. **Concurrent same-project multi-wave dispatch is NOT safe today**: shared 1-second-precision
   log timestamp and a **globally shared `.idle-fired` marker** create cross-dispatch races. The
   audit system must make every per-dispatch artifact unique (uuidgen-based) or waves collide.
4. **Retry is manual-only**: `gsd-dispatch-debug.sh` has no auto-retry; a separate
   `dispatch-with-retry.sh` wrapper does error-classified auto-retry but **reads logs from the
   wrong directory for cross-project dispatch** (PROJECT_DIR instead of TARGET_DIR) — a latent bug
   the audit-log work must not copy.

**Recommended architecture** (all decisions made here for the planner):

- `gsd-dispatch.sh` gains an append-only per-dispatch audit trail
  `<LOG_DIR>/phase-<PHASE>-<TS>-<uid>.audit.jsonl`, recording mechanical facts it alone can detect:
  start, session-id (from the debug log), exit code, idle/hard timeout, artifacts found, summary
  status. A unique dispatch id (`uuidgen`) is generated once and shared by the log stem, the
  audit file, and the `.idle-fired` marker — fixing the concurrency race as a side effect.
- New `scripts/gsd-dispatch-finalize.sh`: `[--last | <dispatch-id> | --status pending] [,]
  [--status <...>] [--note <text>]` — reads the local audit trail + debug log, writes a
  structured YAML event log per the `08-03-DISCUSS-FINAL.md` schema (Golden Path 7 stages +
  Playbook triggers), commits + pushes to the central repo, updates the pending index.
- New external repo `github.com/bryaninjapan/dispatch-logs` (user-approved split, RESOLVED in
  DISCUSS; exact repo URL is the one genuine credential/account open item).
- Local pending tracking via a small JSON index under `<LOG_DIR>`; `--status pending` lists
  unfinalised dispatches.
- `gsd-dispatch-debug.sh` gains a `finalize-status` view so diagnosis and auditing are one tool.

Everything below is cited to real files/lines/logs so the planner can write `08-03-PLAN.md`
without re-deriving.

---

## Technical Requirements

Decomposing the ROADMAP 8.3 goal ("集中管理、自動聚合、Playbook 有效性追蹤；解決派工日誌分散、無法交叉分析、
中斷派工丟失信息") into concrete capabilities:

| # | Capability | What it implies |
|---|-----------|-----------------|
| R1 | Per-dispatch structured capture | A per-dispatch record (with a stable unique id) is created the moment a dispatch starts, independent of how it ends (success / failed / idle / hard timeout / user-killed / checkpoint / open-question). |
| R2 | Session correlation | The OpenCode session id (`ses_...`) is captured and attached to the record so a dispatch maps 1:1 to its OpenCode session. |
| R3 | Local in-flight tracking | Records for dispatches that were interrupted and never finalised remain locally discoverable (`--status pending`). |
| R4 | User-triggered finalize | `gsd-dispatch-finalize` merges the local audit trail + debug log evidence into a structured event log and pushes it to the central repo (方案 B — the script cannot detect "dispatch done" itself). |
| R5 | Central aggregation | One independent repo holds all projects' event logs (monthly archive per DISCUSS: 保留一個月按月歸檔), push-authenticated like gsd-addon. |
| R6 | Playbook / Golden Path mapping | Events carry `golden_path_stage` (7 stages) and `playbook_applies` pointers so "why did it stall" is answered by reading one file. |
| R7 | No regression to existing behavior | Liveness check, stray-file check, `-debug.log` split, idle watcher, exit-code contract (0/124/125), and the existing 40+ test assertions stay green. |

Non-goals (already scoped out): real-time auto-push on completion (方案 A — rejected because the
script cannot detect checkpoint/open-question/user-kill), encryption, auto-notification, and
tracking of the upstream opencode auto-exit bug (backlog 999.1).

---

## Current State

### 5.1 Where dispatch logs actually live (correcting the ROADMAP premise)

- `gsd-dispatch.sh:195` — `LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"` (TARGET_DIR-based since
  Phase 7; NOT `PROJECT_DIR`).
- `gsd-dispatch.sh:196-198` — one shared timestamp stem:
  `LOG_TS="$(date +%Y%m%d-%H%M%S)"`, `LOG_FILE="phase-${PHASE}-${LOG_TS}.log"`,
  `DEBUG_LOG_FILE="phase-${PHASE}-${LOG_TS}-debug.log"`.
- **`.planning/dispatch-logs/` does not exist anywhere**: verified `ls` returns "No such file or
  directory" for both `soapwavehealing/.planning/dispatch-logs/` and
  `gsd-addon/.planning/dispatch-logs/`. The ROADMAP 8.3 research scope and
  `.planning/spikes/dispatch-log-architecture.md:11` both reference this non-existent directory.
  All 29 log files in gsd-addon and 28 in soapwavehealing's `.planning/soldier-logs/` are under
  `soldier-logs/`.
- soapwavehealing's logs show an **older, less uniform naming** (historical):
  `research-architecture-20260817-160822.log`, `plan-phase1-03-20260817-213859.log`,
  `plan-checker-phase1-...log`, then the current `phase-3-20260824-010523.log` + `-debug.log`.
  gsd-addon's current convention is uniform `phase-<PHASE>-<TS>[.log|-debug.log]`. Any audit
  parser must be written against the **current** convention and tolerate the legacy names.
- `.gitignore` has `*.log` (repo root), so soldier/debug logs are never committed. The `OPENCODE_SELF`
  stray-file regex `gsd-dispatch.sh:504` (`\.opencode/...|\.planning/soldier-logs/`) also excludes
  them from the 越界檢查. **New audit files must be covered by one of these two or they will pollute
  `git status` in every target project.**

### 5.2 Session ID: RESOLVED — available from the Phase-8 debug log

Real extraction targets (opencode 1.18.15, `--print-logs --log-level DEBUG`):

- Session creation line (`soapwavehealing/.planning/soldier-logs/phase-3-20260824-010523-debug.log`):
  ```
  timestamp=2026-08-23T16:05:24.115Z level=INFO run=c85023ad message=created
  id=ses_fd0a165ecffeR3r3QbhY6Zf5fF slug=clever-wolf version=1.18.15 projectID=fe7345ffa6d0266a744d454a041c03735a80e13e
  directory=/Users/bryan/Documents/soapwavehealing path="" ... permission="[{"permission":"question",...}]"
  cost=0 tokens.input=0...
  ```
- Per-loop lines: `message=loop session.id=ses_fd0a165ecffeR3r3QbhY6Zf5fF step=0` — every streaming line carries `session.id=`.
- The `run=<hex>` field is a per-invocation run id (1:1 with one `opencode run` = 1 session).
- **Reliable across all MODEs**: every mode funnels through the single opencode invocation at
  `gsd-dispatch.sh:434-440`. Verified on gsd-addon's own failed dispatch
  (`phase-8.3-20260824-033617-debug.log`): the `created id=ses_...` line exists **even when the
  run then fails** (`message=failed ref=err_13c085fd error="ProviderModelNotFoundError: Model not
  found: research/."`); the log ends with `message="disposing instance"` — a clean end marker.
- Extraction recommendation (bash-friendly): `grep -oE 'id=ses_[A-Za-z0-9]+' <debug.log> | head -1`
  or `grep -oE 'session\.id=ses_[A-Za-z0-9]+' <debug.log> | head -1`. The debug log is always
  produced (Phase 8.1 guarantees `--print-logs`), so this is reliable; the window before the
  `created` line is a few ms and near-zero in practice.
- **Caveat**: sessions carry no human title — gsd-dispatch passes no `--title`, opencode defaults
  to `title="New session - <timestamp>"`. Adding `--title "dispatch-<phase>-<uid>"` would make
  sessions greppable in the future but is optional; the debug log correlation is sufficient.

### 5.3 OpenCode CLI capabilities relevant to the audit design (v1.18.15, verified live)

- `opencode run --help` (verified): `--format json` produces **NDJSON events** on stdout with
  `sessionID` on every line and `step_finish` carrying tokens/cost/`reason` (`stop`). Live sample
  (`opencode run --format json ... "OKJSON"`) captured: one `step_start` / one `text` / one
  `step_finish` line, `sessionID=ses_fd012d959ffe3j0x3aChuxBb0l`, `cost=0.007353724`.
  → If gsd-dispatch ever wants rich structured capture, `--format json` is available; **but do not
  replace the default format** (breaks the human-readable soldier log and existing tests).
- `opencode session list` (per-directory), `opencode export <sessionID>` (JSON),
  `opencode db` (SQLite tool; storage `~/.local/share/opencode/opencode.db`). These confirm
  sessions are queryable post-hoc if needed; not needed for v1.
- macOS has **no `timeout`/`gtimeout`** and `date` lacks `%N` — the project already self-enforces
  this (own `run_with_timeout`, bash-3.2-safe idioms, see below).

### 5.4 Dispatch lifecycle facts the audit system can rely on (gsd-dispatch.sh)

- Start-time mechanical facts are all materialised before dispatch: header echo (`:383-395`),
  `mkdir -p "$LOG_DIR"` (`:378`), `GIT_BEFORE` (`:381`), `DRY_RUN` block (`:360-375`) that proves
  parseable "key=value" output convention the audit trail can copy.
- End-time facts: exit-code contract already established — `0` success, `124` hard timeout,
  `125` idle timeout (`:443-449`), liveness log-size check (`:458-470`), `DISPATCH_IDLE_TIMEOUT`
  (`:210-215`), optional `SESSIONS_BEFORE/AFTER` attach check (`:472-484`).
- Per-MODE artifact discovery is a **finite if/elif chain** (`:520-587`) keyed on file suffix:
  `*-PLAN.md`, `*-PLAN-CHECK.md`, `*-RESEARCH.md`, `*-REVIEW.md`, `*-VERIFICATION.md`,
  `*-PATTERNS.md`, else `*-SUMMARY.md` (`:580-586`). The audit finalize can reuse the same
  discovery by mirroring it against `<phase>` dirs.
- SUMMARY.md (written by the soldier per `prompts/execute.md:106`) carries parseable `Status:
  COMPLETE/BLOCKED/IN_PROGRESS/FAILED`, `Blocking Issues`, `Next Steps` — the source for "ended at
  a checkpoint / open question" classification.

### 5.5 Retry reality (RESOLVED in DISCUSS, now evidenced)

- `gsd-dispatch-debug.sh` (the "retry.sh" the user meant) has **six** modes — `status`, `install`,
  `retry`, `logs`, `check-env`, `cross-project`, `diagnose` (`:407-453`) — **no auto-retry loop**.
  Workflow is diagnose-then-manual-redispatch.
- Actual auto-retry lives in `scripts/dispatch-with-retry.sh`: `MAX_RETRIES=3` (`:35`),
  error classification `_is_non_retryable` (`:49-73`), exponential backoff (`:103`).
- **Bug found during this research** (`dispatch-with-retry.sh:42-43`):
  `LOG_DIR="${PROJECT_DIR}/.planning/soldier-logs"` — PROJECT_DIR-based, while gsd-dispatch since
  Phase 7 writes logs to **TARGET_DIR**/.planning/soldier-logs. For any cross-project dispatch,
  `_latest_log()` (`:76`) and `_is_non_retryable` find nothing → misclassified as
  "never started" → **aborts without retrying**. In-scope for this phase's audit work only insofar
  as the audit tool must resolve log dirs the same way gsd-dispatch does (TARGET_DIR first); fixing
  the retry wrapper itself is a small adjacent bug worth a Plan task.

### 5.6 Concurrency: same-project multi-wave is NOT safe today (semi-verified by static analysis)

Evidence from code — two shared, non-unique artifacts:

1. **Timestamp collision** — `gsd-dispatch.sh:196` `LOG_TS` has 1-second precision. Two waves of
   the same phase started in the same second produce the *same* `LOG_FILE`/`DEBUG_LOG_FILE`; each
   `| tee "$LOG_FILE"` (server-side `>` truncation on open) + `2>>"$DEBUG_LOG_FILE"` (append) then
   interleave/overwrite each other's streams.
2. **Shared idle marker** — `gsd-dispatch.sh:433` `IDLE_MARKER="${LOG_DIR}/.idle-fired"` is one
   global file under the shared `LOG_DIR`. `run_with_timeout` `rm -f`s it at every start
   (`:84,114-115`) and its watcher sets it (`:163`). Concurrent dispatches race: wave A starting
   can delete wave B's fired-marker while B is mid-kill, and a hard-timeout kill on A in the window
   when B already set it would be mis-mapped to 125 instead of 124.

Neither is exercised by the test suite (all tests use a single dispatch per fixture). So the risk is
"latent", not "observed failing today" — but the audit system *must* make each dispatch's artifacts
unique by construction, which incidentally fixes both races. Recommendation: generate one
`DISPATCH_ID="$(uuidgen)"` per run (macOS has `/usr/bin/uuidgen`; do not rely on `%N`), embed it in
the log stem and in a per-dispatch idle marker path (e.g. `${DEBUG_LOG_FILE}.idle`), and suffix the
audit file with it.

### 5.7 What already exists vs. must be built

| Artifact | Status | Location |
|---|---|---|
| Debug log with session id / error refs / end marker | ✅ exists (8.1) | `soldier-logs/phase-<P>-<TS>-debug.log` |
| Per-dispatch structured audit trail | ❌ new | `soldier-logs/phase-<P>-<TS>-<uid>.audit.jsonl` |
| Local pending index | ❌ new | `soldier-logs/.dispatch-index.json` (or per-file `.finalized`) |
| `gsd-dispatch-finalize.sh` | ❌ new | `scripts/` |
| Central repo | ❌ new | external `dispatch-logs` repo |
| Event schema (Golden Path 7 + Playbook) | 🟡 designed in DISCUSS-FINAL | to be implemented |
| Debug-tool finalize/status view | ❌ new | `gsd-dispatch-debug.sh` new mode |

---

## Recommended Approach

### A1. Per-dispatch audit trail written by gsd-dispatch.sh (append-only JSONL)

- Generate once at start: `DISPATCH_ID="$(uuidgen)"` and `AUDIT_FILE="phase-${PHASE}-${LOG_TS}-${DISPATCH_ID%%-*}.audit.jsonl"` under `LOG_DIR` (use the short uuid head; keeps filenames short and unique).
- Append JSON objects as events occur (all mechanical, nothing guessed):
  1. `{"ts":..., "type":"dispatch_start", "dispatch_id":..., "phase":..., "mode":..., "target_dir":..., "git_root":..., "git_before":..., "model":..., "variant":..., "idle_timeout":...}`
  2. On idle/hard kill or natural exit: `{"ts":..., "type":"dispatch_done", "exit_code":0|124|125|rc, "idle_fired":bool, "log_bytes":..., "debug_bytes":..., "session_id":"ses_..."}` — session id parsed from `DEBUG_LOG_FILE` at this point (log is finished, parse is cheap and reliable).
  3. After liveness/artifact discovery: `{"ts":..., "type":"artifacts", "summary_md":"...","summary_status":"COMPLETE|BLOCKED|...", "plans":[...], "new_commits":[...], "stray_files":[...]}`.
- Concurrency side-fix: embed `DISPATCH_ID` in the idle marker path so watchers never share state; keep the public log names/stems unchanged (tests glob `phase-8-*.log` and `grep -v -debug.log` — a suffix added *after* the stem is compatible).
- Add `*.audit.jsonl` (or `*.audit.*`) to `.gitignore` so the trail never dirties `git status` (the `OPENCODE_SELF` regex already exempts it from the stray check).

### A2. `gsd-dispatch-finalize.sh` (方案 B — user-triggered)

- Interface: `gsd-dispatch-finalize [--last | <dispatch-id>] [--status success|failed|interrupted|checkpoint] [--note <text>]` and `gsd-dispatch-finalize --status pending`.
- Behavior:
  1. Resolve target dispatch (default `--last` = newest `*.audit.jsonl` in `$TARGET_DIR/.planning/soldier-logs/`, TARGET_DIR resolved with the same precedence as `gsd-dispatch.sh:189`).
  2. Merge evidence: audit JSONL → session id, exit code, idle flag; debug log → error refs (`err_...`), clean-end marker (`disposing instance`); SUMMARY.md → Status; optional user classification overrides inferred final_status (infer: exit 0+COMPLETE→success; exit 124→hard_timeout; 125→idle_timeout; no summary/nonzero→failed; Status BLOCKED/open questions→checkpoint).
  3. Emit structured YAML per the DISCUSS-FINAL schema (`golden_path_stage` derived from MODE: research=1, plan=2, check=3, revise=4, execute=5, code-review=6, verify=7, pattern-map=companion; `error_type` mapped to Playbook: idle_timeout→P1-type, exit≠0+no log→Playbook 4, git_error→Playbook 4, checkpoint/open_question→Playbook 1, review [CRITICAL]→Playbook 2, verify partial→Playbook 3).
  4. Push to central repo: `git add YYYY-MM/<dispatch-id>.yaml` + update monthly index, then a **bounded push with conflict recovery** — `git fetch origin && git rebase origin/main || create a uniquely-named file` — mirroring Phase 2's timeout/retry discipline (never a bare unbounded `git push`).
  5. Mark local dispatch finalised (remove from pending index / stamp `.finalized`).
- YAML/JSON generation must use **python3** (already a dependency, `gsd-dispatch.sh:303-316`), never hand-rolled bash escaping.

### A3. Central repo + local pending index

- Separate repo `github.com/bryaninjapan/dispatch-logs` (RESOLVED — user chose independent repo over gsd-addon subdir). Layout `2026-08/<dispatch-id>.yaml`; README; optional `index.yaml`.
- Config: env `DISPATCH_LOGS_REPO` (or a small config line in `gsd-config.sh`), documented in GLOBAL-SETUP.md.
- `--status pending` reads `soldier-logs/.dispatch-index.json` (or absence of `.finalized` marker).

### A4. Debug-tool integration

- Add `gsd-dispatch-debug finalize-status [phase]` listing recent dispatches + pending/finalized, so diagnosis and audit live in one tool (DISCUSS Q3.1 integration point).

### A5. Testing

- Extend `tests/test-gsd-dispatch.sh` (unique-id/AUDIT_FILE presence, session-id parse from a stubbed debug log, shared-marker removal → per-dispatch marker), new `tests/test-gsd-dispatch-finalize.sh` (last/pending/status-override, YAML emit, push enabled by a local fake remote), `tests/test-gsd-dispatch-debug.sh` (new view). Keep all 40 existing assertions green.

---

## Common Pitfalls

1. **`.planning/dispatch-logs/` does not exist** — write/ship nothing that hardcodes it; the real dir is `soldier-logs/`. (Evidence above; the ROADMAP 8.3 scope and spike doc carry the wrong name.)
2. **Retry wrapper log-dir mismatch** — `dispatch-with-retry.sh:42-43` uses PROJECT_DIR; cross-project RETRY silently never finds the log. Do not replicate; fix it if touched.
3. **Unique-id engineering under macOS Bash 3.2** — no `timeout`, no `date %N`, no `-A`/assoc-arrays in background watchers (the code already follows: `_idle_watch`, `:129-169`). Use `/usr/bin/uuidgen` and `${RANDOM}`. Any new background watcher must redirect its fds to `/dev/null` or it holds the `| tee` pipe open (the documented 08-01 "Pipe-hold" lesson, `gsd-dispatch.sh:66-70`).
4. **`--format json` temptation** — richer (tokens/cost) but it *replaces* stdout; the soldier log becomes machine-speak and existing tests/UX break. Keep default format; parse the debug log for v1. Optionally add a second json stream later (out of scope).
5. **Hand-rolled YAML** — quoting hell in bash (`[` `]` `:` lists, Unicode). Use python3 (already present).
6. **Bare `git push` in scripts** — the exact class of unbounded command Phase 2 hardened against (curl/git timeouts). Finalize's push needs `--max-time`-style bounds + fetch/rebase fallback + retry backoff.
7. **Shared idle marker / second-precision timestamp** — concurrent waves collide today (5.6). Unique id per dispatch fixes both; do not "serialize waves" instead (gsd-addon itself runs waves in parallel, and doing so would contradict the user's real workflow).
8. **Session id edge**: the `created id=ses_...` line exists even on model errors but the *stream* lines may be absent if it fails immediately — always fall back to the `created` line; parse order: `created id=` → `session.id=` → empty.
9. **SUMMARY discovery is `find | head -1`** (`:581`) — non-deterministic under multi-wave; finalize should resolve by phase dir + latest mtime, not `head -1`.
10. **Don't break the install-sync invariant** — anything new in `scripts/` must be picked up by install.sh (it copies `scripts/*` glob, `install.sh:46`); the finalize script and `gsd-dispatch-debug` mode need an `install.sh` + `~/.claude/gsd-addon` re-sync check like Phase 7/8 did, or the source/install drift bug resurfaces.

---

## Architectural Responsibility Map

| Capability | Tier / Component | Why there |
|-----------|------------------|-----------|
| Dispatch id generation, audit-trail write, per-dispatch idle marker | `scripts/gsd-dispatch.sh` (dispatcher core) | It owns the process lifecycle, log naming, and exit-code contract; only it sees the run start/end. |
| Session-id & error-ref extraction from debug log | `scripts/gsd-dispatch.sh` (end-of-run) + finalize | Parsing happens after the log is closed; re-usable helper shared by both. |
| Pending index + `--status pending` | Local store in `TARGET_DIR/.planning/soldier-logs/` | Per-project locality; survives interruption; the user's own project is where they look. |
| Event-log assembly + YAML emission + final status inference | `scripts/gsd-dispatch-finalize.sh` | User-triggered; owns the schema (Golden Path 7 + Playbook mapping). |
| Central aggregation + auth + monthly archive | External `dispatch-logs` repo (git) | Approved split; independent backup/retention/auth; finalize is the only writer. |
| Visibility of lifecycle status in diagnostics | `scripts/gsd-dispatch-debug.sh` (new view) | One tool for diagnosis + audit (user workflow). |
| Schema conventions (stage enum, error types, playbook refs) | `.planning/spikes` + this doc → doc in GLOBAL-SETUP/DEVELOPMENT-WORKFLOW | Single source of truth for consumers (Playbook matching). |
| Install/deployment of the new tooling | `install.sh` (`~/.claude/gsd-addon`, `~/.local/bin/gsd-dispatch-finalize`) | Must not reintroduce source/install drift. |

---

## Open Questions

- **Central repo URL + push auth** — `DISPATCH_LOGS_REPO` value (e.g. `https://github.com/bryaninjapan/dispatch-logs.git`) and credential reuse: does the existing GitHub (https) auth used by gsd-addon's origin (`git remote -v` → github.com/bryaninjapan/gsd-addon.git) cover a sibling repo, or is a `gh auth`/ssh key/PAT needed? **FLAGGED OPEN — account/credential item, only the human can confirm.** Not required for local capture + pending tracking; blocks only the push step.
- **Retention roll-off mechanics** — "保留一個月按月歸檔" is decided; whether monthly archive = a git tag/branch, or a separate `archive/` dir, is a small product choice. **Recommend (planner decision, not user): monthly directory + annual `archive/` move; no auto-delete in v1.** Marked for confirmation in DISCUSS if preferred.
- **Finalize status granularity** — auto-infer vs. mandatory user `--status` flag. **Recommend (decided here): infer + allow override; never block on a missing flag.** If the user wants mandatory classification, the plan can flag it — noted as DEFAULT=infer.
- **`dispatch-with-retry.sh` TARGET_DIR fix** — small adjacent bug (5.5); recommend a separate Plan task in the same phase; confirm it doesn't belong to a different workstream. **DEFAULT=include as its own task.**

Resolved items (from earlier DISCUSS/spike rounds, restated for the planner):
- ✅ Approach choice: 方案 B (manual finalize) + process monitoring, not 方案 A/C.
- ✅ Central repo separate from gsd-addon.
- ✅ Retention: one month, monthly archive.
- ✅ Sensitive info: not considered.
- ✅ No auto retry/notification; each dispatch logs independently.
- ✅ Event schema: Golden Path 7 stages + Playbook trigger points (08-03-DISCUSS-FINAL.md).
- ✅ Session id acquisition: **RESOLVED in this research** — debug log (`id=ses_...`/`session.id=ses_...`).

---

## Key Findings Summary

| Finding | Evidence | Action |
|---------|----------|--------|
| `.planning/dispatch-logs/` does not exist; logs are in `soldier-logs/` | ls (both repos); `gsd-dispatch.sh:195-198` | Correct ROADMAP/spike references; target `soldier-logs/` |
| OpenCode session id is extractable & reliable | `message=created id=ses_...` in both projects' `-debug.log`; present even on failures | Parse debug log at end-of-run; map dispatch 1:1 to session |
| `--format json` gives richer per-event NDJSON (tokens/cost/sessionID) | live `opencode run --format json` capture, v1.18.15 | Do NOT replace default format; optional future second stream |
| Concurrent same-project waves collide today (shared 1s timestamp + shared `.idle-fired`) | `gsd-dispatch.sh:196`,`:433`, `run_with_timeout` `:84,114-115,163` | Add `uuidgen`-keyed artifacts; per-dispatch idle marker |
| Retry is manual (`gsd-dispatch-debug`) + separate auto-retry wrapper with wrong log dir for cross-project | `gsd-dispatch-debug.sh:407-453`; `dispatch-with-retry.sh:42-43` | Debug tool gains finalize-status view; fix wrapper log-dir; no auto-retry in audit |
| Summary status / checkpoints are the only "why it stalled" signal | `prompts/execute.md:106`; live SUMMARY.md samples | finalize parses `Status`; infer checkpoint/open-question; human override |
| Golden Path 7 stages + Playbook trigger mapping is the event backbone | `08-03-DISCUSS-FINAL.md`; `standard-dispatch-workflow.md` | Implement as schema; MODE→stage enum |

## References

- `scripts/gsd-dispatch.sh` (log paths `:195-198`, dry-run `:357-375`, invocation `:425-441`, exit mapping `:443-449`, artifact discovery `:520-587`)
- `scripts/gsd-dispatch-debug.sh` (`status/logs/retry/cross-project` modes)
- `scripts/dispatch-with-retry.sh` (log-dir mismatch `:42-43`, classification `:49-73`)
- `scripts/gsd-dispatch-chain.sh`, `install.sh` (`scripts/*` + `prompts/*` globs)
- `tests/test-gsd-dispatch.sh` (existing 40 assertions, `-debug.log` split, idle E2E)
- `.planning/phases/08-dispatch-reliability-hardening/08-03-DISCUSS-FINAL.md` (方案 B, schema, resolution status)
- `.planning/spikes/dispatch-log-architecture.md` + `-discussion-round1.md` (approach A/B/C)
- `.planning/spikes/standard-dispatch-workflow.md`, `golden-path-verification-status.md`, `dispatch-playbook-guide.md` (Golden Path 7 stages, Playbook inventory)
- `.planning/debug/opencode-not-auto-exit.md` (upstream hang bug, mitigation lineage)
- Live evidence: log samples in `soapwavehealing/.planning/soldier-logs/` and `gsd-addon/.planning/soldier-logs/`; `opencode --version` (1.18.15), `opencode run --help`, `--format json` sample