---
phase: 9
wave: 1
type: research
title: "Phase 9 RESEARCH — Dispatch Central Audit Log — Tracer (manifest + finalize + event YAML)"
date: 2026-08-24
status: ready-for-plan
---

# Phase 9 Research: Dispatch Central Audit Log — Tracer

## Executive Summary

Phase 9 ships the **local half** of the 方案 B (manual-finalize) audit system, end-to-end, with **no
push and no hardening** (both explicitly out of scope — ROADMAP Phase 9 boundaries:
`❌ 不改 marker namespace`, `❌ 不做中央 repo 推送（Phase 10）`, `❌ 不做容錯處理（Phase 10）`).

The deliverable is a **tracer**: every `gsd-dispatch` run writes a per-dispatch `-manifest.json`
(start + end sections), and a new `gsd-dispatch-finalize.sh` command turns that manifest + the
existing logs into a structured **event YAML** (Golden Path 7 stages + Playbook pointers), currently
`--dry-run`-capable and locally staged. Fully specified below so the planner writes `09-01-PLAN.md`
without re-deriving anything.

This research re-uses the two converged research documents from the Dispatch Central Audit Log work
that was scoped inside Phase 8.3 and then split into Phase 9-11:
- `08-RESEARCH-STANDARD.md` (Decisions **D1-D7**) — the canonical, implementable design.
- `08-RESEARCH-PRECISE.md` (:21-35 executive summary, :105-129 session-id live evidence).

All facts below are verified against the live codebase today (opencode 1.18.15, 2026-08-24).

**Four headline findings the planner must honour:**
1. `LOG_TS` is 1-second precision with **no PID** (`scripts/gsd-dispatch.sh:196`) — the ROADMAP
   task "改 LOG_TS（加 PID）" is exactly the `"$(date +%Y%m%d-%H%M%S)-$$"` shape already converged
   in `08-RESEARCH-STANDARD.md` D1. Done as a suffix on the stem, **every existing glob still
   matches and lexicographic `sort | tail -1` semantics survive** (`dispatch-with-retry.sh:62,76`).
2. Session ID is obtainable, reliably, **today** — parse `id=ses_[A-Za-z0-9]+` from the `-debug.log`
   that Phase 8.1 guarantees (`--print-logs`). Verified live in gsd-addon's own
   `.planning/soldier-logs/phase-8-20260824-033959-debug.log`:
   `run=635882d0 message=created id=ses_fd013d91dffeL7zTMOnUv4YPyx`. Present even on failure runs.
3. **Raw logs + manifest live in `soldier-logs/`; finalized event YAML goes to a new
   `dispatch-logs/` staging dir.** The earlier "`.planning/dispatch-logs/` does not exist" warning
   was about *soldier* logs being misplaced in the ROADMAP text — the converged design
   (`08-RESEARCH-STANDARD.md` D6) deliberately uses `dispatch-logs/` **as the finalize staging
   location**. Both 09-CONTEXT.md:38,84 and the standard research agree here; do not move soldier
   logs.
4. `*.json` / `*.yaml` are **not** gitignored (only `*.log` is, `.gitignore:6`), so the manifest
   and local staging YAML will pollute `git status` in every consumer project unless Phase 9 adds
   ignore entries. Recommend `.gitignore` entries in gsd-addon and a documented one-liner for
   consumer projects.

---

## Technical Requirements

| # | Capability | What it implies (tracer scope) |
|---|-----------|-------------------------------|
| R1 | Concurrency-safe log naming | `LOG_TS` gains `-$$` so two same-second dispatches (same or different phase) never collide on `phase-<P>-<TS>.log` / `-debug.log`. **Only the stem changes; the marker namespace stays untouched (Phase 9 boundary).** |
| R2 | Per-dispatch manifest, start + end | `gsd-dispatch.sh` writes `<LOG_DIR>/phase-<P>-<TS>-<PID>-manifest.json` **after** `mkdir -p LOG_DIR` (start section) and **before** the final `exit` (end section). Atomic write (temp + mv). Written even when opencode fails (0/124/125/non-zero all funnel through `DISPATCH_RC`, `:443-449`). |
| R3 | Session correlation | End section parses `opencode_session_id` from the `-debug.log` (`id=ses_...`). 1 dispatch = 1 session. |
| R4 | Finalize command | New `scripts/gsd-dispatch-finalize.sh`: resolves project (same precedence as `gsd-dispatch.sh:188-189`), picks a manifest (default = most recent), merges manifest + debug log + SUMMARY.md, infers `final_status`, emits event YAML. `--dry-run` prints to stdout with **zero mutations**. |
| R5 | Local event YAML staging | Non-dry-run finalize writes `<TARGET_DIR>/.planning/dispatch-logs/phase-<P>-<TS>-<PID>.yaml` and stamps the manifest `"finalized": true`. No push anywhere (Phase 11). |
| R6 | Event schema locked | Golden-Path-mapped event schema (listed below), stable for Phase 10 hardening and Phase 11 aggregation. Only events that actually occurred; no empty `if_xxx` fields. |
| R7 | Unit test coverage | Extend `tests/test-gsd-dispatch.sh` (manifest + stem-uniqueness) and add `tests/test-gsd-dispatch-finalize.sh`. All existing assertions (40 dispatch + 8 debug + 11 chain + 7 e2e) stay green. |
| R8 | No regression + install zero-drift | Dry-run still creates nothing (`:360-375`); exit-code contract, liveness, strays, -debug.log split unchanged. `bash install.sh && diff -q scripts/` must show no drift (per 08-02 pattern). |

Non-goals (Phase 10): manifest-missing resilience, `--list-pending`, session.id parse
fault-tolerance, `gsd-dispatch-debug` integration, git_before/after commit attribution accuracy,
install.sh global-command wrapper. Non-goals (Phase 11): central repo, multi-project aggregation,
INDEX.md.

---

## Current State

### 1. The exact lines Phase 9 will touch (`scripts/gsd-dispatch.sh`)

| What | Where | Current state → required change |
|------|-------|--------------------------------|
| `LOG_TS` (1 s precision, no PID) | `:196` | `LOG_TS="$(date +%Y%m%d-%H%M%S)"` → `LOG_TS="$(date +%Y%m%d-%H%M%S)-$$"`. Both `LOG_FILE` (`:197`) and `DEBUG_LOG_FILE` (`:198`) inherit it automatically. |
| `LOG_DIR` | `:195` | `${TARGET_DIR}/.planning/soldier-logs` — **correct**, keep. |
| DRY_RUN block (exits before mkdir) | `:360-375` | Manifest must **not** be written here. Consider adding `DRY_RUN: LOG_TS=` for test-greppability (same idiom as `IDLE_TIMEOUT` in 08-02). |
| `mkdir -p "$LOG_DIR"` | `:378` | Manifest **start** write goes immediately after here. |
| `GIT_BEFORE` | `:381` | Already a manifest field; no change. |
| opencode invocation | `:425-441` | Untouched. Manifest start is written before this. |
| exit-code mapping 0/124/125 | `:443-449` | This is the hook where **end** section data is computed (`exit_code`, idle/hard flag). |
| liveness log-size + session check | `:458-484` | Sold separately; end-section write goes after artifact discovery. |
| per-MODE artifact discovery (finite if/elif) | `:520-587` | Reuse the same suffix keys (`-SUMMARY.md` default `:580-586`; note `find \| head -1` non-determinism `:581`) for `summary_md` in the manifest + event `decision_point` parse. |
| final `exit $DISPATCH_RC` | `:644` | End-section manifest write + `status` stamp happens just before this. |
| `IDLE_MARKER` shared path | `:433` | **Do not touch** (Phase 9 boundary). The PID stem already prevents same-second collisions; marker namespace change is Phase 10. |
| `OPENCODE_SELF` stray regex | `:504` | Already exempts `\.planning/soldier-logs/` (covers `-manifest.json`). `dispatch-logs/` intentionally NOT exempted (it is a real deliverable dir, see pitfalls). |

### 2. What already "exists but is scattered" (verified evidence)

- Soldier + debug logs already carry everything needed *after the fact*: session id
  (`message=created id=ses_...` / repeated `session.id=ses_...` lines), `run=<8-hex>` per
  invocation, `err_<hex>` error refs, `message="disposing instance"` clean-end marker — all in
  `-debug.log`. Sample (our own repo):
  `timestamp=2026-08-24T... run=635882d0 message=created id=ses_fd013d91dffeL7zTMOnUv4YPyx ...`.
  Extraction (bash): `grep -m1 -oE 'm1essage=created id=ses_[A-Za-z0-9]+' ...` → primary;
  `grep -m1 -oE 'session\.id=ses_[A-Za-z0-9]+'` → fallback. (08-RESEARCH-PRECISE:105-129,
  08-RESEARCH-STANDARD:121-127.)
- `.gitignore` root ignores `*.log` only (`.gitignore:6`). Manifest `.json` + event `.yaml` are
  NOT ignored → they appear as untracked files in every TARGET_DIR. gsd-addon itself should gain
  ` .planning/soldier-logs/*.manifest.json` and `.planning/dispatch-logs/` entries.
- `install.sh` copies `scripts/*` wholesale (`install.sh:46`) and has a per-script global wrapper
  pattern for `gsd-dispatch-debug` (`install.sh:178-184`). Phase 9 only needs the script to land in
  `scripts/` (auto-copied); the global `gsd-dispatch-finalize` command wrapper is Phase 10 per
  ROADMAP (item "install.sh 安裝 finalize 命令").
- `dispatch-with-retry.sh` uses `LOG_DIR="${PROJECT_DIR}/.planning/soldier-logs"` (`:42-43`) —
  PROJECT_DIR-based, wrong for cross-project; pre-existing latent bug, **not Phase 9 scope** (fix is
  Phase 10 / optional). Its `sort | tail -1` on `phase-${PHASE}-*.log` (`:62,76`) must keep sorting
  correctly after `-$$` — it does (timestamp prefix unchanged).
- `tests/test-gsd-dispatch.sh` stem-equality assertion
  `"${DEBUG_LOG_FILE_DB%-debug.log}.log" == "$LOG_FILE_DB"` (`:283`) remains valid after `-$$`
  (the suffix lives inside the stem, before `-debug.log`).
- Concurrency: same-second two dispatches collide today (verified statically — no lock, no PID,
  shared `.idle-fired` at `:433`). Phase 9 fixes the **filename** half with `-$$`; the shared
  marker half is Phase 10.

### 3. What must be built

| Artifact | Status |
|----------|--------|
| `-manifest.json` (start+end)	write in `gsd-dispatch.sh` | ❌ new |
| `LOG_TS` `+$$` | ❌ new (small) |
| `scripts/gsd-dispatch-finalize.sh` | ❌ new |
| Event YAML schema (`dispatch-logs/`) | 🟡 designed (09-CONTEXT + 08-RESEARCH-STANDARD 3.4) → implement |
| `tests/test-gsd-dispatch-finalize.sh` | ❌ new |
| `tests/test-gsd-dispatch.sh` additions | ❌ new |
| `.gitignore` entries | ❌ new (gsd-addon root) |

---

## Recommended Approach

All decisions below are made here for the planner; they follow the already-converged D1-D7 design.

### D1. `LOG_TS` += PID (ROADMAP: "gsd-dispatch.sh 改 LOG_TS（加 PID）")

```bash
LOG_TS="$(date +%Y%m%d-%H%M%S)-$$"
```
- Filenames become `phase-9-20260824-104500-1234.log` / `-debug.log`. `$$` = the dispatcher PID →
  same-second, same-phase concurrent runs (multi-wave, background `nohup`, different terminals) get
  distinct files. bash 3.2-safe (`$$` is core), no `%N`, no `uuidgen` needed for the tracer.
- Compatibility proof: all glob consumers (`gsd-dispatch-debug.sh:54` `phase-*.log`;
  `dispatch-with-retry.sh:62,76`; `tests/test-gsd-dispatch.sh:355`) match `phase-*` patterns;
  lexicographic ordering preserved. No consumer change required. **Marker namespace untouched.**
- Add `echo "DRY_RUN: LOG_TS=$LOG_TS"` to the DRY_RUN block (`:360-375`) so tests can assert the
  PID suffix without a live dispatch.

### D2. Manifest: `<LOG_DIR>/phase-<PHASE>-<LOG_TS>-manifest.json` (start + end)

One file per dispatch (concurrency-safe by construction), atomically written (temp file + `mv`),
JSON via **python3** (precedent `gsd-dispatch.sh:303-316`; never hand-quote bash JSON).

- **dispatch_id** := `"${PHASE}-${LOG_TS}"` (e.g. `9-20260824-104500-1234`); reused by finalize and
  the event YAML `dispatch.id`.
- **Start section** — write right after `mkdir -p "$LOG_DIR"` (`:378`), before the opencode run:
  ```json
  {
    "dispatch_id": "9-20260824-104500-1234",
    "project": "<TARGET_DIR>",
    "phase": "9", "mode": "execute",
    "model": "...", "variant": "high",
    "timestamp_start": "2026-08-24T10:45:00Z",
    "soldier_log": ".planning/soldier-logs/phase-9-20260824-104500-1234.log",
    "debug_log":   ".planning/soldier-logs/phase-9-20260824-104500-1234-debug.log",
    "git_before": "<sha>",
    "timeout_hard": 3600, "timeout_idle": 600,
    "status": "in_progress",
    "finalized": false
  }
  ```
  (`dispatch_id`/`project`/paths relative to TARGET_DIR per 09-CONTEXT.md:59-78.)
- **End section** — one `python3` re-open that merges the following fields, executed after
  artifact discovery (`:520-587`), before `exit` (`:644`):
  ```json
  "timestamp_end": "...Z",
  "duration_seconds": N,
  "exit_code": 0,
  "opencode_session_id": "ses_...",     // parsed from DEBUG_LOG_FILE; "" if none
  "git_after": "<sha>",
  "summary_md": ".planning/phases/09/09-01-SUMMARY.md",  // per-MODE discovery; "" if none
  "status": "completed|failed",          // exit 0+artifacts => completed; else failed
  "finalized": false
  ```
  Reopen+merge (not rewrite) so a start-only manifest survives a SIGTERM'd script — the missing end
  section is exactly how finalize distinguishes `interrupted`. (Interruption resilience beyond that
  is Phase 10.)
- **Idle/hard flag**: end section records `"idle_fired": true|false` from `DISPATCH_RC==125`
  (`:443-449`) / marker `:467`, so the event schema can emit `error_detected.idle_timeout`.

### D3. Session id extraction (shared helper)

Add one small function in `gsd-dispatch.sh` (end section) mirrored in `gsd-dispatch-finalize.sh`:

```bash
extract_session_id() {  # arg: debug_log path → stdout ses_... or ""
  grep -m1 -oE 'message=created id=ses_[A-Za-z0-9]+' "$1" | sed 's/.*id=//' \
    || grep -m1 -oE 'session\.id=ses_[A-Za-z0-9]+' "$1" | sed 's/.*id=//' \
    || true
}
```
Parse the **first** `message=created` only (attach mode can mix external session tokens —
08-RESEARCH-STANDARD:127). Works even on failed runs (verified). Do not change the `| tee` / `2>>`
split (08-01 contract).

### D4. Event YAML schema (ROADMAP: "event YAML schema 定確")

Locked per 09-CONTEXT.md:88-136 + 08-RESEARCH-STANDARD 3.4. Flat header + `events` array of only
occurred events (no empty conditionals). **Wave-1 event types** (5): `dispatch_start`,
`golden_path_stage_start`, `decision_point`, `error_detected`, `dispatch_end`.

```yaml
dispatch:
  id: "9-20260824-104500-1234"            # = dispatch_id
  opencode_session_id: "ses_..."          # from D3
  project: "gsd-addon"
  phase: "9"
  mode: "execute"                          # = the Golden Path stage this dispatch ran
  model: "opencode-go/deepseek-v4-flash"
  timestamp_start: "2026-08-24T10:45:00Z"
  timestamp_end:   "2026-08-24T10:50:12Z"
  duration_seconds: 312
  exit_code: 0
  final_status: "success"                  # success | failed | interrupted (auto-inferred, --status overrides)

events:
  - timestamp: "2026-08-24T10:45:00Z"
    type: "dispatch_start"
    mode: "execute"
  - timestamp: "2026-08-24T10:45:00Z"
    type: "golden_path_stage_start"
    stage: "5-execute"                    # MODE→stage: research=1 plan=2 check=3 revise=4 execute=5 code-review=6 verify=7 pattern-map=companion
  - timestamp: "2026-08-24T10:50:12Z"
    type: "error_detected"
    error_type: "idle_timeout"            # idle_timeout|hard_timeout|opencode_exit_N
    playbook_applies: "4-dispatch-failure-diagnosis"
  - timestamp: "2026-08-24T10:50:12Z"
    type: "dispatch_end"
    final_status: "failed"

artifacts:
  manifest: ".planning/soldier-logs/phase-9-20260824-104500-1234-manifest.json"
  phase_log: ".planning/soldier-logs/phase-9-20260824-104500-1234.log"
  debug_log: ".planning/soldier-logs/phase-9-20260824-104500-1234-debug.log"
  summary_md: ".planning/phases/09/09-01-SUMMARY.md"
```

- **Stage/Playbook enums** reused from 08-RESEARCH-STANDARD 3.4 (Playbooks
  `1-execute-recovery | 2-code-review-recovery | 3-verify-recovery | 4-dispatch-failure-diagnosis`).
- **`decision_point`** (Wave-1 best-effort): derive from SUMMARY.md `Status: BLOCKED` /
  `Blocking Issues:` non-empty (soldier-written per `prompts/execute.md`; 09-CONTEXT U3). Bodies
  may contain `: ` / quotes → see Pitfall 9 (python3 quoting).
- **`final_status` inference** (auto, overridable): `exit 0` + SUMMARY found → `success`; `exit 125`
  → `failed` (idle_timeout); `exit 124` → `failed` (hard_timeout); manifest missing end section →
  `interrupted`; else `failed`. `--status success|failed|interrupted` overrides.

### D5. `scripts/gsd-dispatch-finalize.sh` (ROADMAP: "gsd-dispatch-finalize 命令（--dry-run）")

- **Interface (Wave 1):**
  ```
  gsd-dispatch-finalize [--project <dir>] [--status auto|success|failed|interrupted] [--note "…"] [--dry-run]
  ```
  No positional = most recent unfinalized manifest under the project's `soldier-logs/`.
  `--list-pending`, `--no-push`, dispatch-id positional, and the central push are Phase 10/11.
- **Project resolution:** same precedence as `gsd-dispatch.sh:188-189`
  (`TARGET_DIR > RUNTIME_DIR > git root > pwd`), so cross-project use is uniform.
- **Most-recent manifest:** `ls -t` or `sort | tail -1` on `phase-*-manifest.json` in `soldier-logs/`
  (lexicographic works; do NOT rely on mtime — retry-wrapper's `-mmin -15` window explicitly
  excludes old interrupted dispatches, `dispatch-with-retry.sh:62`).
- **Assembly:** read manifest JSON → parse session id from `debug_log` (D3, if not already in
  manifest end section) → read SUMMARY.md `Status` → infer `final_status` (auto) or `--status` →
  emit event YAML.
- **`--dry-run`:** print the YAML to stdout, **make zero mutations** — no `dispatch-logs/` dir, no
  staging file, no manifest stamp. This satisfies both "gsd-dispatch-finalize 命令（--dry-run）"
  and the success criterion "本地 event YAML 生成".
- **Default (non-dry-run):** `mkdir -p .planning/dispatch-logs/`; write
  `phase-<PHASE>-<LOG_TS>.yaml`; stamp manifest `"finalized": true`. **No push**, no
  `--list-pending` index (Phase 10).
- **YAML emission via python3** (see Pitfall 9); never hand-rolled bash YAML.
- Install: file lives in `scripts/` (auto-copied by `install.sh:46`). Global command wrapper is
  Phase 10 — but the Phase 9 success criterion "install.sh 零 drift" must still be proven via
  `bash install.sh && diff -q scripts/...` (08-02 pattern).

### D6. Event ordering / timestamps (answers 09-CONTEXT research Q5)

- `dispatch_start` / `dispatch_end` / `error_detected` timestamps = real script times (manifest
  start/end), so the timeline is trustworthy for the script-level lifecycle.
- `golden_path_stage_start` = dispatch start time (stage derived from MODE).
- `decision_point` timestamp = **SUMMARY.md file mtime** (best-effort; SUMMARY is written at the end
  of the soldier run, so "decision point" time ≈ dispatch end). Document this caveat in the YAML
  schema docs — it is honest for a tracer and offloaded for Phase 10/11 refinement.

### D7. Tests

- **`tests/test-gsd-dispatch.sh` (extend):**
  - DRY_RUN prints `DRY_RUN: LOG_TS=` and its value ends `-$$` (or matches `^[0-9-]+-[0-9]+$`).
  - Stubbed-opencode run (existing pattern `:331-345`) → manifest exists with start fields; after
    run, end fields populated incl. `exit_code:0`, `opencode_session_id`, `finalized:false`.
  - Two rapid successive stub runs → distinct filenames/stems (same-second uniqueness).
  - Dry-run still creates no `soldier-logs/` dir (`:134-138` contract) and no manifest.
  - Existing 40+ assertions untouched and green (esp. stem-equality `:283`, glob E2E `:355`).
- **`tests/test-gsd-dispatch-finalize.sh` (new, standalone bash like the siblings):**
  - Fixture project with a fabricated start+end manifest + fake `-debug.log` + fake SUMMARY.md.
  - `--dry-run`: valid YAML on stdout (assert header keys `dispatch:`, `events:`,
    `final_status:`), **no** `dispatch-logs/` dir created, manifest still `finalized:false`.
  - Default mode: YAML written to `.planning/dispatch-logs/`, manifest stamped `finalized:true`.
  - Inference: end-complete + exit 0 + summary → `success`; exit 125 → `failed`;
    start-only manifest → `interrupted`; missing manifest → friendly error listing available ones.
  - `--status failed` override wins over inferred `success`.
- **Regression:** `bash tests/test-gsd-dispatch-debug.sh`, `tests/test-gsd-dispatch-chain.sh`,
  `tests/test-cross-project-e2e.sh` all stay green.

### D8. Verification across other projects (soapwavehealing)

- Fixture/stubbed manifest-producing dispatch with `TARGET_DIR=$HOME/Documents/soapwavehealing`
  proves the LOG_TS change + manifest write don't conflict with the 28 existing legacy-named log
  files there (`soldier-logs/` stays untouched, naming unchanged).
- `--dry-run` finalize against a soapwavehealing manifest verifies no local conflicts.
- `install.sh` re-run + `diff -q` on `scripts/` = zero drift.

---

## Common Pitfalls

1. **`.planning/dispatch-logs/` confusion.** Original scope text and the spike put *soldier* logs in
   `dispatch-logs/`; the verified reality is soldier logs live in `soldier-logs/` (gsd-dispatch.sh:195,
   29 files here, 28 in soapwavehealing). Finalize's **staging** directory is `dispatch-logs/`
   (09-CONTEXT.md:38,84; 08-RESEARCH-STANDARD D6). Keep raw logs where they are; only *new* finalize
   output goes to `dispatch-logs/`.
2. **`.gitignore` only covers `*.log`** (`.gitignore:6`). `-manifest.json` and staging `.yaml` will
   show up as untracked in every TARGET_DIR's `git status`. Add ` .planning/soldier-logs/*.manifest.json`
   and `.planning/dispatch-logs/` to gsd-addon's `.gitignore`; document the one-liner for consumers.
   Note the stray-check regex (`gsd-dispatch.sh:504`) already exempts `soldier-logs/`; `dispatch-logs/`
   intentionally stays inside the 越界檢查 (uncommitted audits being flagged is *correct* behaviour).
3. **Shell PID vs fork.** Set `LOG_TS` inside `gsd-dispatch.sh` itself (it is, `:196`) so `$$` is the
   dispatcher's own PID, not a wrapper's. Retry wrapper `exec`s → still correct.
4. **macOS bash 3.2.** No associative arrays, no `date %N`, no `jq` dependency (except SERVER_URL
   visualisation already uses it via python). All new code: positional args / env, `$$`, python3 for
   JSON+YAML. Any new background watcher must redirect fds to `/dev/null` (pipe-hold lesson,
   `:66-70`) — **not needed here**: manifest writes are foreground.
5. **`--format json` temptation.** Richer metadata but replaces the human-readable soldier log and
   breaks tests/UX. Parse `-debug.log` for session id instead (08-RESEARCH-PRECISE pitfall 4).
6. **Debug log is large + logfmt not strict-schema.** `-debug.log` routinely 100-250 KB and soldier
   log can be 0 bytes (2026-08-24 03:36-03:38 runs). Anchor session id on the **first**
   `message=created id=ses_` only; treat `session.id=` repeats as fallback. Never grep the word
   `session` broadly.
7. **Don't break the retry wrapper's `sort | tail -1`.** Adding `-$$` keeps names lexicographically
   ordered (verify `dispatch-with-retry.sh:62,76` still resolve the newest log). Also: retry wrapper
   reads `PROJECT_DIR /  .planning` (`:42-43`) — that latent cross-project bug is out of Phase 9
   scope; do not copy the pattern into finalize (use `TARGET_DIR` precedence like `gsd-dispatch.sh:189`).
8. **Finalize must not use mtime to find manifests** — old interrupted dispatches fall outside
   `-mmin -15` recency; use filename sort. Record mtime for display only.
9. **Hand-rolled YAML quoting.** `decision_point` summaries can contain `:`, `#`, brackets.
   Generate event YAML with **python3** (use a tiny emitter that quotes any string with special
   chars, or emit JSON which is valid YAML 1.2 — but keep block style for readability and test
   round-trip by re-reading with python3). Same for manifest JSON (python3 `json` module).
10. **`find | head -1` non-determinism** (`gsd-dispatch.sh:581`) for SUMMARY discovery — fine for a
    single dispatch's manifest; do not copy into finalize's "most recent" resolution.
11. **Keep exit-code contract stable:** manifest/audit must not swallow 0/124/125. End-section writes
    happen before `exit $DISPATCH_RC` (`:644`); the script still exits with the dispatch's code.
12. **`set -euo pipefail` (`:55`)** is active — end-section writes after the `|| DISPATCH_RC=$?`
    guard (`:441`) are in the safe region; keep the manifest merge wrapped so a parse failure of an
    external variable (e.g. missing debug log) degrades to `""`, not abort.

---

## Architectural Responsibility Map

Phase 9 is single-repo (gsd-addon) bash + python3; the "tiers" are the three scripts + local store.

| Capability | Tier / Component | Why there |
|-----------|------------------|-----------|
| `LOG_TS` `+$$` uniqueness, manifest start+end write, session-id extract helper, idle_fired flag | `scripts/gsd-dispatch.sh` (dispatcher core) | Only it sees start/end/exit; owns log naming and the 0/124/125 exit contract. Foreground writes — no watchers. |
| Manifest storage (`soldier-logs/`) | `TARGET_DIR/.planning/soldier-logs/` (local per-project store) | Survives interruption (start-only file); the same dir the raw logs live in; discoverable per project. |
| Event-log assembly, status inference, YAML emission, staging write, `--dry-run` empty-mutation contract | `scripts/gsd-dispatch-finalize.sh` (new) | User-triggered per 方案 B; owns the schema (Golden Path 7 + Playbook enums). |
| Event YAML staging (`dispatch-logs/`) | `TARGET_DIR/.planning/dispatch-logs/` (local staging) | Feeds Phase 11 central push; deliberately separate from raw soldier logs. |
| Schema / enums single source of truth | Docs: `09-CONTEXT.md`, this file, later GLOBAL-SETUP/DEVELOPMENT-WORKFLOW | Consumers (Phase 10 finalize modes, Phase 11 aggregation/INDEX) read the same enums. |
| Install/no-drift | `install.sh` (`scripts/*` glob `:46`) | Zero-drift proof = `bash install.sh` + `diff -q scripts/`; global wrapper deferred to Phase 10. |
| Tests | `tests/test-gsd-dispatch.sh` (extend), `tests/test-gsd-dispatch-finalize.sh` (new) | Standalone bash, no bats, same fixture/assert helpers as siblings. |

---

## Open Questions

Resolved in this research (planner does not need to re-derive):
- ✅ **LOG_TS format** (ROADMAP task): `$(date +%Y%m%d-%H%M%S)-$$` — matches 08-RESEARCH-STANDARD D1.
- ✅ **Session id source**: `-debug.log` `message=created id=ses_...`, first match, fallback
  `session.id=`; verified live (opencode 1.18.15). (09-CONTEXT U1 RESOLVED.)
- ✅ **tmp/.output role** (09-CONTEXT U2): Wave 1 ignores it; soldier/debug logs + SUMMARY.md + git
  are sufficient for the tracer. Phase 10 may revisit.
- ✅ **Manifest + YAML locations**: manifest in `soldier-logs/`; finalized event YAML staged in
  `dispatch-logs/` — both match 09-CONTEXT.md:59,84 and 08-RESEARCH-STANDARD 3.2/3.6. The old
  "dispatch-logs doesn't exist" pitfall applied to *soldier* logs only.
- ✅ **Event ordering** (CONTEXT Q5): script-lifecycle events carry real timestamps; `decision_point`
  uses SUMMARY.md mtime (documented caveat).
- ✅ **Concurrency**: filename half fixed by `-$$` in Phase 9; marker namespace change explicitly
  deferred (Phase 9 boundary). Not an open question.
- ✅ **final_status**: auto-infer + `--status` override; never block on a missing flag.

Open / for the human:
1. **(Confirm-optional) `.gitignore` policy for the audit artifacts.** Recommended default: add
   ` .planning/soldier-logs/*.manifest.json` and `.planning/dispatch-logs/` to gsd-addon and
   document for consumers. If instead the user wants local YAML *committed* to each project repo
   (visibility in history), skip the second entry. Non-blocking — choose in PLAN.
2. **(Confirm-optional) Manifest-friendly summary discovery.** Phase 9 records `summary_md` via the
   existing per-MODE find. Multi-wave same-phase SUMMARY discovery is `head -1` non-deterministic
   (pitfall 10); the honest fallback is "record what we found, don't fix discovery in Wave 1".
   Confirm acceptable. Non-blocking.
3. **Phase 10/11 carry-overs** (NOT Phase 9): `--list-pending`, `--no-push`, install.sh global
   `gsd-dispatch-finalize` wrapper, marker namespace, `dispatch-with-retry.sh:42-43` log-dir fix,
   central repo URL + auth (already flagged in `08-RESEARCH-PRECISE.md` Open Questions) — flagging
   so the planner doesn't pull them into 09-01 and so Phase 10 boots cleanly.

No credential/account items block Phase 9 (no push, no remote, no auth).

---

## References

- `scripts/gsd-dispatch.sh` (`LOG_TS:196`, `LOG_FILE/DEBUG_LOG_FILE:197-198`, `LOG_DIR:195`,
  `DRY_RUN:360-375`, `mkdir:378`, `GIT_BEFORE:381`, `invocation+run_with_timeout:425-441`,
  `exit mapping:443-449`, `liveness:458-484`, `artifact discovery:520-587`, `OPENCODE_SELF:504`,
  `final exit:644`)
- `scripts/dispatch-with-retry.sh` (`PROJECT_DIR LOG_DIR:42-43`, `-mmin -15`+`sort|tail -1`:62,76)
- `scripts/gsd-dispatch-debug.sh` (`mode_status` log glob:54)
- `install.sh` (`scripts/*` copy:46, global-wrapper pattern:178-184)
- `tests/test-gsd-dispatch.sh` (stem-equality:283, dry-run no-write:134-138, stub-opencode:331-345,
  glob E2E:355)
- `.gitignore` (`*.log`:6)
- `.planning/phases/09-dispatch-central-audit-log/09-CONTEXT.md` (manifest:59-78, YAML:84-136,
  event types:129-136, unknowns U1/U2)
- `.planning/phases/08-dispatch-reliability-hardening/08-RESEARCH-STANDARD.md` (D1-D7, session-id
  :121-127, :199-203; schema 3.4; CLI 3.6; pitfalls)
- `.planning/phases/08-dispatch-reliability-hardening/08-RESEARCH-PRECISE.md` (:21-35, :105-129)
- `.planning/phases/08-dispatch-reliability-hardening/08-03-DISCUSS-FINAL.md` (方案 B, schema)
- `.planning/spikes/dispatch-log-architecture.md` + `-discussion-round1.md` (approach A/B/C)
- Live evidence: `gsd-addon/.planning/soldier-logs/` files; `soapwavehealing/.planning/soldier-logs/`
  legacy names; `opencode --version` = 1.18.15