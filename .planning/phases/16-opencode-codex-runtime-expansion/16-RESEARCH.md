---
phase: 16
type: research
title: "Phase 16 RESEARCH — OpenCode/Codex Runtime Expansion (opencode schedule-wakeup + codex dispatch)"
date: 2026-09-03
status: ready-for-plan
---

# Phase 16 Research: OpenCode/Codex Runtime Expansion

## Executive Summary

Phase 16 has two deliverables (ROADMAP.md:616-641):

1. **12.1 OpenCode ScheduleWakeup** — `scripts/schedule-wakeup/opencode.sh` + docs/examples.
2. **12.2 Codex 派工支持** — "design Codex dispatch API", `scripts/dispatch/codex.sh`, integration tests.

**Headline finding:** OpenCode **has no native scheduling API** in the installed version (opencode 1.18.20, verified 2026-09-03). There is no `schedule`/`task` subcommand, no `--schedule` flag on `run`, and the `opencode serve` HTTP server serves the SPA shell at `/automation` (no JSON API). Native scheduling is an open upstream feature request (anomalyco/opencode#11232); scheduled automations exist only in an unreviewed PR branch. The ecosystem answer is third-party plugins (opencode-supertask, opencode-scheduled-tasks, opencode-scheduler) — all of which violate the project's locked **zero-dependency pure-bash** principle (PROJECT.md:127). Therefore `opencode.sh` must implement scheduling at the **OS level** (delay/sleep + documented cron/launchd), delegating execution to the existing `gsd-dispatch.sh` — exactly the "separate dispatch from orchestration" rule already codified in SCHEDULE-WAKEUP-GUIDE.md:430-441.

**Second finding:** "Codex" as a real, installable artifact is the **OpenAI Codex CLI** (`codex exec`), which is **not installed on this machine** (`which codex` → not found). The project's own docs describe "Codex" as an unpublished Anthropic tool with a fictional Python API (SCHEDULE-WAKEUP-GUIDE.md:232-254; PROJECT.md:143) — stale design fiction. The concrete design target is OpenAI's `codex exec` headless mode. `codex exec` is scriptable but has hard requirements that differ from opencode: **must run in a git repo**, **non-interactive runs fail on approval prompts unless `--ask-for-approval never` + `--sandbox workspace-write` are set**, prompt is a positional arg/stdin (not a freeform message like `opencode run`), and it uses **OpenAI model names** (the project's default `agnes-2.5-flash` at gsd-dispatch.sh:200 is an opencode-config provider, invalid for codex).

**Recommended architecture** (made here, not left to the planner):
- **12.1** = a new pure-bash orchestration layer `scripts/schedule-wakeup/opencode.sh` supporting `--delay <secs>` / `--at <HH:MM>` / `--print-cron`, with `--background` (nohup+disown) and `--dry-run`. It computes a delay, waits, then `exec`s `gsd-dispatch.sh` (reusing its timeout/idle-watch/manifest/liveness machinery at gsd-dispatch.sh:64-120, 480-567, 683-698). It does **not** call `opencode run` itself.
- **12.2** = add a `DISPATCH_BACKEND` env abstraction (`opencode` default | `codex`) to `gsd-dispatch.sh`, extracting the soldier invocation (gsd-dispatch.sh:683-698) into a backend-switching function, and make `scripts/dispatch/codex.sh` a thin wrapper (`export DISPATCH_BACKEND=codex` + `exec gsd-dispatch.sh`). This reuses every hard-won subsystem instead of duplicating ~200 lines (the anti-pattern Phases 7-10 deliberately avoided).

All facts below verified against the live tree today (opencode 1.18.20 via `/opt/homebrew/bin/opencode`).

---

## Technical Requirements

| # | Capability | Concrete implications | Codebase anchor |
|---|-----------|----------------------|-----------------|
| R1 | OpenCode **scheduling** primitive | New script must compute a delay from `--delay`/`--at`, wait, then dispatch. No native opencode API exists → OS-level wait. | SCHEDULE-WAKEUP-GUIDE.md:192-224 (current "規劃" stub); no script exists today (glob `**/schedule*/**` = 0 files) |
| R2 | Schedule must **reuse** gsd-dispatch.sh, not re-invoke opencode | Prevents re-introducing the upstream "opencode run doesn't auto-exit" hang (backlog 999.1). Dispatch exit codes 0/124/125 must propagate. | gsd-dispatch.sh:64-120 (run_with_timeout + idle watcher), :683-698 (the only opencode invocation), :900-905 (exit contract) |
| R3 | Backgoundable / inspectable | `--background` must survive caller terminal close (nohup + disown; `setsid` is absent on macOS). Wrapper's own echo must land in a log under `<TARGET_DIR>/.planning/soldier-logs/` so existing `OPENCODE_SELF` stray-exemption (gsd-dispatch.sh:763) keeps it out of git-diff noise. | gsd-dispatch.sh:763; install.sh:44-48 (log dir ownership lives in dispatch) |
| R4 | Codex backend selection | `DISPATCH_BACKEND` env validated `opencode\|codex`, default `opencode` (zero behavior change today). DRY_RUN block must print it for test-greppability. | gsd-dispatch.sh:282-302 (MODE/DRY_RUN idiom), :605-625 (DRY_RUN block) |
| R5 | Codex **invocation** | `codex exec` branch: `--sandbox workspace-write --ask-for-approval never`, prompt via **stdin** (`-`), wrapped in existing `run_with_timeout 3600`. opencode-only flags (`--print-logs`, `--log-level`, `--variant`, `--attach`) must NOT be passed to codex. | gsd-dispatch.sh:683-698 (opencode call site to extract); `opencode run --help` (verified: variant/print-logs/log-level exist only there) |
| R6 | Codex **model policy** | codex requires explicit `MODEL` (OpenAI naming). When backend=codex, skip `read_opencode_config_model` and the `agnes-2.5-flash` default; hard-error if MODEL unset. | gsd-dispatch.sh:177-212 (MODEL resolution chain, default at :200) |
| R7 | Codex **git-repo requirement** | `codex exec` hard-requires a git repo. Current check is only a warning (gsd-dispatch.sh:577-580); must hard-fail for backend=codex. | gsd-dispatch.sh:577-580; web: `codex exec` docs |
| R8 | Codex stable entry API | `scripts/dispatch/codex.sh` = thin wrapper: `export DISPATCH_BACKEND=codex`; verify codex binary; require MODEL; `exec gsd-dispatch.sh "$@"`. This IS the "Codex 派工 API" the ROADMAP asks to design. | ROADMAP.md:632-634; install.sh:171-210 (global-wrapper pattern to mirror) |
| R9 | Manifest/session handling for codex | `extract_session_id` (gsd-dispatch.sh:462-478) will return the `ses_unknown-<ts>` sentinel for codex runs (no `ses_` ids in codex output). Keep sentinel in v1; finalize still works because status comes from exit_code, not session id. | gsd-dispatch.sh:462-478, :553-558 (manifest end section) |
| R10 | Docs + runtime matrix | Update SCHEDULE-WAKEUP-GUIDE.md OpenCode section (:192-224) + Codex section (:228-261), dispatch/README.md matrix (:148-156), DISPATCH-COMPLETE-GUIDE.md (:329-369), PROJECT.md matrix (:83). Mark OpenCode/Codex ScheduleWakeup ✅. | see cited lines |
| R11 | Tests | New `tests/test-schedule-wakeup.sh` (delay/at computation, cron print, background, arg rejection — all via `--dry-run`, zero sleep); extend `tests/test-gsd-dispatch.sh` with DISPATCH_BACKEND=codex DRY_RUN assertions (validation, MODEL required); new `tests/test-dispatch-codex.sh` (mock codex in PATH + DISPATCH_DRY_RUN). Live codex integration test gated on user install (see Open Questions). | tests/test-gsd-dispatch.sh:25-29 (run_dry seam), :34 (fixture idiom); tests are standalone bash, no bats |

Non-goals (explicit): no native opencode plugin/daemon (violates zero-dep); no `--variant`/`--attach` mapping for codex in v1; no launchd/cron **installers** (documented examples only in v1); no Hermes (Phase 17).

---

## Current State

### 1. The exact lines this phase will touch

| Location | Current state → required change |
|----------|--------------------------------|
| `scripts/gsd-dispatch.sh:683-698` | The **only** opencode invocation (`run_with_timeout 3600 opencode run -m "$MODEL" --print-logs --log-level ... ${VARIANT:+--variant} ${SERVER_URL:+--attach} "$FULL_PROMPT"`). Extract into `run_soldier()` switching on `DISPATCH_BACKEND`. opencode branch byte-identical. |
| `scripts/gsd-dispatch.sh:197-212` | MODEL chain: `CLI_MODEL > ENV_MODEL > OPENCODE_CONFIG_MODEL > DEFAULT_MODEL("agnes-2.5-flash")`. Add: when backend=codex, error if `MODEL` unset (skip opencode-config + agnes fallback). |
| `scripts/gsd-dispatch.sh:577-580` | git-repo check currently **warns only**. Escalate to hard fail when backend=codex (message: codex exec requires a git repo). |
| `scripts/gsd-dispatch.sh:605-625` | DRY_RUN block. Add `DRY_RUN: BACKEND=$DISPATCH_BACKEND` and `DRY_RUN: MODEL_RESOLVED=$MODEL` for test-greppability. |
| `scripts/gsd-dispatch.sh:462-478` | `extract_session_id` — no change needed; codex runs naturally fall to `ses_unknown-<ts>` sentinel (:474-476). Document in header comment. |
| `scripts/gsd-dispatch.sh:23` | Stale doc comment claims default `opencode-go/deepseek-v4-flash`; actual default is `agnes-2.5-flash` (:200). Fix the comment while touching MODEL handling. |
| `scripts/dispatch/codex.sh` | **New** (~25 lines). Thins to gsd-dispatch.sh with backend+model enforcement. |
| `scripts/schedule-wakeup/opencode.sh` | **New** (~150-180 lines pure bash). Scheduling orchestration only. |
| `install.sh:44-48` | `cp -r scripts/*` wholesale → new scripts auto-deploy. `install.sh:171-210` pattern → add `gsd-dispatch-codex` global wrapper (optional but consistent). |
| `SCHEDULE-WAKEUP-GUIDE.md:192-224` | OpenCode "規劃" stub → real usage (--delay/--at/--background/--cron examples, incl. midnight cost-optimized dispatch from :94-110). |
| `SCHEDULE-WAKEUP-GUIDE.md:228-261` | Codex fictional Python API → real `codex exec` design. |
| `PROJECT.md:83` / `dispatch/README.md:148-156` / `DISPATCH-COMPLETE-GUIDE.md:329-369` | ScheduleWakeup matrix rows OpenCode ⏳→✅, Codex ⏳→✅(dispatch) / ⏳(wakeup, same wrapper). |
| `.gitignore:5-6` | Already ignores `*-manifest.json` and `.planning/dispatch-logs/`. schedule-wakeup log reuses soldier-logs (ignored via `*.log` at :4) → no new ignore entries needed. |

### 2. What already exists and can be reused (verified)

- **The entire dispatch engine** — timeout (`run_with_timeout`, gsd-dispatch.sh:64-120), idle watcher (:131-173), manifest start/end (:480-567), phase-section extraction (:407-419), prompt builder (:423-444), liveness + strays (:714-772), exit contract (:900-905). Codex support must ride on this, not fork it.
- **Runtime-agnostic prompts** — `prompts/*.md` reference local `~/.claude/gsd-core/references/*.md` files (prompts/execute.md:106, prompts/check.md:17-18, prompts/code-review.md:16) which any agent (opencode or codex) reads off disk. No runtime-specific wording found → same templates work for codex.
- **Dry-run test seam** — every test suite uses `DISPATCH_DRY_RUN=1` (tests/test-gsd-dispatch.sh:28) and fixtures with H2/H3 ROADMAPs (:37-59). Codex tests can assert validation/model-resolution without a real codex binary.
- **Install pattern** — scripts wholesale-copied (install.sh:46); per-command global wrappers (install.sh:171-210).

### 3. Gaps vs. requirements

- **No scheduling layer exists** — `**/schedule*/**` and `**/dispatch/*.sh` globs return zero files. The SCHEDULE-WAKEUP-GUIDE.md:373-383 "未來擴展點" tree is aspirational.
- **No backend abstraction** — `opencode run` is hardcoded at gsd-dispatch.sh:691.
- **Codex not installed** — `which codex` → not found; `codex --version` → not found. Live integration testing (ROADMAP 12.2 task 3) is impossible until the user installs + authenticates (Open Questions Q2).
- **No test file** for either new script.
- **Docs out of date** — Codex described as unpublished Anthropic tool (SCHEDULE-WAKEUP-GUIDE.md:232, PROJECT.md:143); model default doc-comment stale (gsd-dispatch.sh:23).

---

## Recommended Approach

### 12.1 — OpenCode ScheduleWakeup (`scripts/schedule-wakeup/opencode.sh`)

**Alternative A (chosen): pure-bash delay/at orchestrator, no native opencode API.**
```
Usage:
  schedule-wakeup/opencode.sh --delay <secs> [--background] [--dry-run] -- <dispatch-args...>
  schedule-wakeup/opencode.sh --at <HH:MM>   [--background] [--dry-run] -- <dispatch-args...>
  schedule-wakeup/opencode.sh --print-cron --at <HH:MM> -- <dispatch-args...>
```
- Resolve dispatch script: `$GSD_ADDON_HOME/scripts/gsd-dispatch.sh`, else repo `scripts/gsd-dispatch.sh`.
- `--delay N` → `sleep N`. `--at HH:MM` → compute `target_epoch - now`; if ≤ 0, schedule for next day (documented); `--print-cron` prints a `crontab` line with `PATH=/opt/homebrew/bin:/usr/bin:/bin` (see Pitfall P4).
- `--background` → wrap the whole wait+exec in `nohup bash -c '...' >/dev/null 2>&1 & disown` (macOS has no `setsid`).
- `--dry-run` → print resolved dispatch script, computed delay (or cron line), exact command; exit 0, zero side effects (matches the `DISPATCH_DRY_RUN` idiom at gsd-dispatch.sh:605-625).
- Dispatch passthrough: `MODE/VARIANT/MODEL/TARGET_DIR` env + positional `gsd-dispatch.sh <phase> [model]`. Because execution goes through gsd-dispatch.sh, timeout/idle-watch/manifest/logging/exit-codes come for free.
- Wrapper's own scheduling echo → `<TARGET_DIR>/.planning/soldier-logs/schedule-wakeup-<ts>.log`.

**Alternative B (rejected): a background daemon / opencode plugin** (opencode-supertask, opencode-scheduled-tasks, opencode-scheduler). All add npm/bun/daemon dependencies and break PROJECT.md:127 "代碼無依賴（dispatch.sh 通用 bash）". Would also fight gsd-dispatch.sh's own timeout/idle machinery.

**Alternative C (rejected): re-invoke `opencode run` directly from opencode.sh.** Re-introduces the upstream auto-exit hang (backlog 999.1) and duplicates manifest/liveness logic. Rejected per SCHEDULE-WAKEUP-GUIDE.md:430-441 separation rule.

Rationale: A satisfies "OpenCode ScheduleWakeup 工作" (the success criterion) with zero new dependencies, matches the project's separation-of-concerns doctrine, and makes cron/launchd purely a documented hardening path (the doc already prescribes cron at SCHEDULE-WAKEUP-GUIDE.md:215-224).

### 12.2 — Codex 派工支持

**Alternative A (chosen): `DISPATCH_BACKEND` abstraction inside gsd-dispatch.sh + thin `scripts/dispatch/codex.sh`.**
1. Add `DISPATCH_BACKEND="${DISPATCH_BACKEND:-opencode}"`; validate in the same style as MODE (gsd-dispatch.sh:332-345).
2. Extract `run_soldier()` from :683-698. opencode branch unchanged. codex branch:
   ```bash
   printf '%s' "$FULL_PROMPT" | run_with_timeout 3600 codex exec \
     --sandbox workspace-write --ask-for-approval never \
     ${MODEL:+-m "$MODEL"} -   2>>"$DEBUG_LOG_FILE"
   ```
   (prompt via stdin avoids ARG_MAX; `-` sentinel; stdout → soldier log tee stays).
3. MODEL policy (:197-212): if backend=codex and MODEL unset → error "DISPATCH_BACKEND=codex 需要顯式 MODEL (OpenAI 模型名)". Do not read opencode config / agnes default.
4. git check (:577-580): hard-fail for backend=codex.
5. `scripts/dispatch/codex.sh`:
   ```bash
   #!/usr/bin/env bash
   # Codex 派工 API: DISPATCH_BACKEND=codex + MODEL 必填,其餘委派 gsd-dispatch.sh
   set -euo pipefail
   command -v codex >/dev/null 2>&1 || { echo "✗ codex CLI 未安裝"; echo "HINT: npm i -g @openai/codex && codex login (或設 CODEX_API_KEY)"; exit 1; }
   [[ -n "${MODEL:-}" ]] || { echo "✗ DISPATCH_BACKEND=codex 需要 MODEL (例 gpt-5.4-mini)"; exit 1; }
   export DISPATCH_BACKEND=codex
   exec "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/gsd-dispatch.sh" "$@"
   ```
6. install.sh: add `gsd-dispatch-codex` global wrapper (copy of :171-210 pattern).

**Alternative B (rejected): standalone `scripts/dispatch/codex.sh` duplicating prompt-build/phase-extract/manifest/liveness.** ~150-200 duplicated lines, two sources of truth for exit codes/DRY_RUN, and diverges from the established "centralize in gsd-dispatch.sh" pattern (Phases 7-10 all modified gsd-dispatch.sh).

Rationale: A gives full MODE support (research/plan/check/revise/execute/code-review/verify/pattern-map) for codex for free, reuses prompts, keeps a single exit-code/DRY_RUN contract, and keeps the opencode path byte-identical (regression safety: unit tests only exercise DRY_RUN, so no opencode runs in CI anyway).

### Sequencing (wave plan for the planner)
- **Wave 1 (tracer):** opencode.sh skeleton + `--delay`/`--dry-run`/`--background` + tests/test-schedule-wakeup.sh. (No gsd-dispatch.sh changes.)
- **Wave 2:** gsd-dispatch.sh `DISPATCH_BACKEND` refactor + MODEL/git policy + codex.sh wrapper + DRY_RUN test additions + tests/test-dispatch-codex.sh (mocked codex).
- **Wave 3:** docs (SCHEDULE-WAKEUP-GUIDE, README matrices, PROJECT.md) + install.sh wrapper + live codex integration test (gated on Q2) + regression run of all existing suites (~105+ assertions).

---

## Common Pitfalls

- **P1 (critical): opencode's "run finished but process doesn't auto-exit" upstream bug** (backlog 999.1, ROADMAP.md:811-817). Any schedule wrapper that calls `opencode run` directly re-inherits the hang. Fix: opencode.sh must delegate to gsd-dispatch.sh, whose `run_with_timeout`+idle watcher (gsd-dispatch.sh:64-120) already mitigates this. This is the single strongest reason for the "orchestration-only" design.
- **P2: `codex exec` fails non-interactively on approval prompts.** If `--ask-for-approval never` + `--sandbox workspace-write` are missing, exec terminates when a tool needs approval. Fix: hardcode both flags in the codex branch (verified against official `codex exec` docs). Note `--sandbox workspace-write` sets *technical* access; `approval_policy=never` only suppresses prompts — do not confuse them.
- **P3: MODEL namespace mismatch.** Default is `agnes-2.5-flash` (gsd-dispatch.sh:200), an opencode-config provider; `codex exec -m agnes-2.5-flash` will fail. Fix: codex backend requires explicit OpenAI-named MODEL (Pitfall resolved by requiring MODEL).
- **P4: cron PATH starvation.** `gsd-dispatch.sh` calls bare `opencode` (:691) and the wrapper will call bare `codex`; crontab runs with a minimal PATH, so scheduled runs fail with "command not found" unless the crontab line sets `PATH=/opt/homebrew/bin:/usr/bin:/bin` (opencode lives at /opt/homebrew/bin/opencode on this machine). Fix: `--print-cron` must emit the PATH prefix.
- **P5: `sleep` vs machine sleep / long delays.** `sleep N` does not survive system sleep and long delays accumulate drift; also nohup alone doesn't detach from the controlling terminal (use `nohup ... & disown`; macOS lacks `setsid`). Fix: document cron/launchd as the durable path; keep `--delay` for the Claude-Code-equivalent short/mid-range wakeup semantics (matches ScheduleWakeup `delaySeconds` usage in SCHEDULE-WAKEUP-GUIDE.md:85-109).
- **P6: opencode 1.18.20 has no scheduling API — do not build one.** `opencode --help` (verified) has no `schedule`/`task`; `opencode serve` serves the SPA at `/automation` (no JSON route); feature request #11232 is open and PR #26916 is not in this release. Third-party plugins (supertask/scheduled-tasks/scheduler) exist but add dependencies. Fix: OS-level scheduling; note `POST /automation/{id}/run` as a possible future hook if a newer opencode ships automations — but pin nothing now.
- **P7: codex session correlation is a known gap.** `extract_session_id` (gsd-dispatch.sh:462-478) finds no `ses_` ids in codex output → `ses_unknown-<ts>` sentinel in the manifest (finalize still classifies via exit_code). Fix: accept the sentinel in v1 and document the limitation in the manifest header comment; do not block on it.
- **P8: doc/comment drift in this repo.** gsd-dispatch.sh:23 says default model `opencode-go/deepseek-v4-flash`, actual is `agnes-2.5-flash` (:200); SCHEDULE-WAKEUP-GUIDE.md:232 calls Codex an "Anthropic unpublished tool". Fix: correct both while editing.
- **P9: backgrounded schedule's log location.** If opencode.sh logs outside `<TARGET_DIR>/.planning/soldier-logs/`, its files appear as strays in the dispatch git-diff (the `OPENCODE_SELF` exemption at gsd-dispatch.sh:763 only covers `.planning/soldier-logs/`). Fix: reuse soldier-logs (already `*.log`-ignored, .gitignore:4).
- **P10: ROADMAP numbering inconsistency.** Phase header is 16 but tasks are labeled 12.1/12.2 and the success block says "Phase 12 成功標準" (ROADMAP.md:616-641; also :691, :718). Fix: rename task/success labels to 16.x during the doc wave so downstream phases/verifiers match.

---

## Architectural Responsibility Map

Tier check against PROJECT.md locked decisions: zero-dep pure bash (PROJECT.md:127), multi-runtime scheduling matrix (PROJECT.md:83), dispatch↔orchestration separation (SCHEDULE-WAKEUP-GUIDE.md:430-441), runtime-agnostic gsd-dispatch.sh core.

| Capability | Layer | Owner | Depends on |
|-----------|-------|-------|-----------|
| Delay/at scheduling + background + cron-print | **Orchestration** (new) | `scripts/schedule-wakeup/opencode.sh` | gsd-dispatch.sh exit-code contract (0/124/125) |
| OpenCode execution | **Dispatch core** (existing) | `gsd-dispatch.sh:683-698` (unchanged) | opencode CLI |
| Codex execution | **Dispatch core** (extended) | `gsd-dispatch.sh` new `run_soldier()` codex branch | codex CLI, git repo, explicit MODEL |
| Codex stable entry API | **Dispatch facade** (new) | `scripts/dispatch/codex.sh` (thin wrapper) | gsd-dispatch.sh backend abstraction |
| Prompt building, phase extraction, manifest, liveness, strays, timeout/idle | **Dispatch core** (existing) | `gsd-dispatch.sh:407-444, 480-567, 714-772, 64-120` | prompts/*.md (runtime-agnostic) |
| MODEL resolution policy | **Dispatch core** | `gsd-dispatch.sh:197-212` (opencode unchanged; codex requires explicit) | — |
| Install/deploy | **Packaging** | `install.sh:44-48` (auto-copy) + new `gsd-dispatch-codex` wrapper (mirror :171-210) | — |
| Docs/matrix | **Docs** | SCHEDULE-WAKEUP-GUIDE.md, dispatch/README.md, DISPATCH-COMPLETE-GUIDE.md, PROJECT.md | implementation |
| Tests | **Tests** | `tests/test-schedule-wakeup.sh` (new), `tests/test-dispatch-codex.sh` (new), `tests/test-gsd-dispatch.sh` (extend) | DISPATCH_DRY_RUN seam |

Cross-layer dependencies: orchestration must NOT call opencode (P1) — only gsd-dispatch.sh; codex backend must not leak opencode-only flags (R5); schedule-wakeup logs belong in soldier-logs (P9).

---

## Open Questions

```
OPEN_QUESTION_RATIO: 2/12 (17%)
RESEARCH_STATUS: COMPLETE
```

Questions below that are not marked `[OPEN]` were **resolved by research** (verified against the live codebase/tooling today, or settled by the architecture decisions in this document).

| # | Question | Status | Why research can/can't answer | Impact |
|---|----------|--------|-------------------------------|--------|
| Q1 | **Which "Codex" is the target?** This research designs for the **OpenAI Codex CLI** (`codex exec`, github.com/openai/codex), the only real installable artifact with that name. The project's docs (SCHEDULE-WAKEUP-GUIDE.md:232, PROJECT.md:143) describe "Codex" as an unpublished Anthropic tool with a fictional `from codex import Agent, Schedule` API. | **[OPEN]** — user/product decision | Docs are internally contradictory with reality; only the human knows their intent. Default assumption (OpenAI codex CLI) is the only concrete option; if the human means something else, only the `run_soldier()` codex branch changes (the `DISPATCH_BACKEND` abstraction isolates it). | **Critical for 12.2** — but low blast radius given the abstraction. |
| Q2 | **Is the codex CLI going to be installed + authenticated for live integration tests?** Not present today (`which codex` → not found). Needs `npm i -g @openai/codex` (or brew) + `codex login` or `CODEX_API_KEY`. | **[OPEN]** — credentials/account/environment | Research cannot install/auth on the human's machine. | **Blocks ROADMAP 12.2 task 3 (集成測試)** live half. Unit/DRY_RUN tests + mocked-PATH tests can still be written and shipped. |
| Q3 | Does opencode 1.18.20 (or newer) expose a native scheduling API worth depending on? | RESOLVED — **No** | Verified `opencode --help` (no schedule/task), `serve` API (SPA at /automation), web research (feature request #11232 open, automations PR unreleased). Design targets OS-level scheduling. | Non-blocking; revisit only if user upgrades to a release containing automations. |
| Q4 | Should `opencode.sh` ship launchd/cron **installers** or just documented examples? | RESOLVED — documented examples (`--print-cron`) in v1, no installers | Scope call made in Recommended Approach (keeps the script pure-bash, matches SCHEDULE-WAKEUP-GUIDE.md:215-224 cron precedent). | Non-blocking. |
| Q5 | Duplicate gsd-dispatch.sh machinery vs. add a backend abstraction? | RESOLVED — `DISPATCH_BACKEND` abstraction (Alternative A) | Architecture decision made in Recommended Approach (reuse every subsystem, single exit-code/DRY_RUN contract). | — |
| Q6 | Which codex invocation flags? | RESOLVED — `--sandbox workspace-write --ask-for-approval never`, prompt via stdin `-`, wrapped in `run_with_timeout 3600` | Verified against official `codex exec` docs (P2/P5 handling). | — |
| Q7 | Codex session correlation in the audit manifest? | RESOLVED — accept `ses_unknown-<ts>` sentinel in v1; document limitation | `extract_session_id` fallback already covers it (gsd-dispatch.sh:474-476); finalize keys off exit_code (gsd-dispatch.sh:553-558). | Non-blocking. |
| Q8 | Codex default model? | RESOLVED — no default; require explicit `MODEL` for backend=codex; suggest `gpt-5.4-mini` in docs/examples | Avoiding a wrong-name fallback (P3); user picks per-auth at run time (covered by Q2). | — |
| Q9 | Non-git target for codex? | RESOLVED — hard fail (codex exec requires git repo); keep warning for opencode | Verified codex requirement; escalation point is gsd-dispatch.sh:577-580. | — |
| Q10 | Regression protection for the gsd-dispatch.sh refactor? | RESOLVED — opencode branch byte-identical; all tests use DISPATCH_DRY_RUN seam (tests/test-gsd-dispatch.sh:28), so no live opencode runs in CI; E2E suite also DRY_RUN-only (tests/test-cross-project-e2e.sh:32) | Verified test architecture. | — |
| Q11 | Install/deploy integration? | RESOLVED — scripts/ wholesale-copy (install.sh:46) covers new files; add `gsd-dispatch-codex` global wrapper mirroring install.sh:171-210 | Follows the established per-command wrapper pattern. | — |
| Q12 | Docs/runtime matrix scope? | RESOLVED — update the 4 doc surfaces listed in R10; fix ROADMAP 16.x numbering (P10) | — | — |

**Blocking assessment:** Q1 and Q2 are the only open items; both gate the *live* half of 12.2 only. The full 12.1 deliverable and the 12.2 design + script + unit tests can be planned and shipped without either. Recommend: plan Phase 16 now; route the codex *live* integration test to a human checkpoint after the user installs/auths codex.

---

## Research Completeness Checklist

### 1. Technical Requirements
- [x] Each requirement decomposed into concrete technical capabilities (R1-R11, each with codebase anchor)
- [x] Each capability has at least one file:line citation from the actual codebase
- [x] Open questions research cannot answer marked [OPEN] (Q1, Q2) with documented WHY (user/product decision; credentials/environment)
- [x] Q1/Q2 documented: user intent ambiguity; missing install/auth — neither resolvable by research

### 2. Current State
- [x] 3+ file:line citations from actual source: gsd-dispatch.sh:683-698, :197-212, :577-580, :462-478, :605-625; install.sh:44-48, :171-210; SCHEDULE-WAKEUP-GUIDE.md:192-224, :228-261, :430-441; PROJECT.md:83, :127; .gitignore:4-6; tests/test-gsd-dispatch.sh:28
- [x] Gaps explicitly identified: no scheduling layer, no backend abstraction, codex not installed, no tests, stale docs
- [x] Config/examples cited with exact line numbers
- [x] Incomplete areas documented with reasons (codex absent → live tests blocked)

### 3. Recommended Approach
- [x] ≥2 alternatives considered (12.1: plugin/daemon A, direct-opencode B; 12.2: standalone duplicate B)
- [x] Rationale documented for each selection
- [x] Architecture decisions made explicit (DISPATCH_BACKEND, run_soldier, orchestrator-only, MODEL-required-for-codex)
- [x] Trade-offs documented (dependency-freedom vs. persistence; DRY vs. isolation)

### 4. Common Pitfalls
- [x] 10 pitfalls specific to this stack/version (opencode 1.18.20, codex exec, macOS launchd/cron, this repo's OWN config/drift)
- [x] Each has a concrete fix (P1-P10), none left [OPEN]
- [x] Project-specific, not generic (auto-exit bug, agnes default, OPENCODE_SELF exemption, PATH, ROADMAP numbering)

### 5. Architectural Responsibility Map
- [x] Each capability assigned to a layer/service (orchestration / dispatch core / facade / packaging / docs / tests)
- [x] Cross-layer dependencies documented (orchestration→dispatch only, flag isolation, log location)
- [x] Tier placement verified against PROJECT.md locked decisions (zero-dep :127, runtime matrix :83, separation doctrine)
- [x] No unclear assignments; codex "which product" ambiguity isolated behind DISPATCH_BACKEND

### 6. Open Questions Summary
- [x] All [OPEN] consolidated (Q1, Q2) with reasons and impact
- [x] Non-open questions resolved with evidence/decisions inline
- [x] Impact stated: Q1/Q2 block only the live half of 12.2; 12.1 fully plan-ready

**Ratio:** 2 OPEN / 12 total = **17%** → ≤ 20% → **Research COMPLETE** — planner may proceed.