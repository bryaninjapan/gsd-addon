---
phase: 8
type: context
title: "Phase 8 Design Decisions — Dispatch Reliability Hardening"
date: 2026-08-20
---

# Phase 8 Context: Dispatch Reliability Hardening

## Phase Overview

**Goal**: Close two dispatch-reliability gaps found while diagnosing the opencode "process does not auto-exit" bug (`.planning/debug/opencode-not-auto-exit.md`): zero internal diagnostic visibility when a dispatch hangs, and no defense against a hang short of the existing 3600s hard timeout. Also add a `MODE=pattern-map` dispatch capability that this phase's own item 3 will use.

**Scope**: `scripts/gsd-dispatch.sh`, new `prompts/pattern-map.md`, `scripts/gsd-dispatch-debug.sh`, related tests.

**Not in scope** (handled outside this phase — see ROADMAP.md Phase 8 section): the broken `pencil` MCP entry (fixed directly 2026-08-20, file lives outside any git repo) and tracking the upstream opencode bug itself (backlog 999.1, not phase-plannable work).

---

## Design Decisions

### Decision 1: This planning pass (08-01) covers ONLY ROADMAP items 8.1 + 8.2 — item 8.3 is explicitly deferred

**Question**: The phase section spans three sub-scopes (8.1 debug-log visibility, 8.2 pattern-map dispatch mode, 8.3 soft idle timeout). Should one planning pass cover all three?

**Chosen**: No. 8.1 and 8.2 are well-understood, single-file, low-uncertainty changes — plan them directly, no research needed (`--skip-research` was used for this planning pass). 8.3 (the idle-timeout design) has real open design questions (what idle threshold? per-MODE thresholds, since research/plan/execute have very different expected durations? how to avoid false-killing a legitimately long-running dispatch?) that warrant a dedicated research pass before planning — and per the user's explicit direction, that research (plus the pattern-mapping step, using the new `MODE=pattern-map` this same phase's 8.2 delivers) will be dispatched to opencode rather than run locally, with the resulting `08-02-PLAN.md` written locally by `gsd-planner` afterward. This is a **sequencing dependency**, not just a scope split: 8.3's own research/pattern-map dispatch cannot run until 8.2 is executed AND reinstalled (`bash install.sh`) into the global `gsd-dispatch` command — otherwise `MODE=pattern-map` doesn't exist yet to dispatch.

**How to apply**: This planning pass (`08-01-PLAN.md`) must cover ONLY 8.1 (debug log visibility) and 8.2 (pattern-map dispatch mode) tasks. Do NOT include 8.3 (soft idle timeout) tasks in this plan — that is deliberately deferred to a second planning pass (`08-02-PLAN.md`) that happens after 8.1+8.2 are executed and reinstalled, and after a dedicated research dispatch. See Deferred Ideas below.

### Decision 2: Execution routing for 08-01 (this plan)

**Chosen**: After `08-01-PLAN.md` is written and passes `gsd-plan-checker`, execution is dispatched to opencode via `gsd-dispatch` (execute mode against `TARGET_DIR=/Users/bryan/Documents/gsd-addon`), NOT executed locally by a Claude `gsd-executor` subagent. This mirrors how Phase 7's plans were executed and keeps cheap/mechanical implementation work off the more expensive local model.

**How to apply**: Do not spawn a local executor for this plan. After plan-check passes, the orchestrator (or the user) runs `gsd-dispatch 8` (or the appropriate MODE=execute invocation) against gsd-addon.

### Decision 3: New `MODE=pattern-map` prompt content

**Question**: What should `prompts/pattern-map.md` instruct the dispatched agent to do?

**Chosen**: Mirror the existing `prompts/research.md` / `prompts/check.md` structure (Working directory / Phase / Today's date header, "Read first, in this order" list, `{{PHASE_SECTION}}` block, explicit output contract) and give it the same responsibility as the local `gsd-pattern-mapper` subagent: analyze the existing codebase for patterns closest to what the phase will touch, and write `.planning/phases/<phase-dir>/<PHASE>-PATTERNS.md` mapping new/changed files to their closest existing analogs — so a subsequent `gsd-planner` run (local or dispatched) can extend existing conventions instead of reinventing them.

**How to apply**: `prompts/pattern-map.md` is a new template file; `gsd-dispatch.sh` needs a new `MODE=pattern-map` branch (mirroring the `MODE=research`/`MODE=check` branches already present) that selects this template, builds the prompt the same way, and routes output/log paths identically to the other read-only analysis modes.

---

## Deferred Ideas

- **8.3 — Soft idle timeout** (layered under the existing 3600s hard `run_with_timeout`, detecting "log file stopped growing for N minutes" and terminating early). Explicitly deferred to `08-02-PLAN.md`, which will be written after: (a) this plan (8.1+8.2) executes and is reinstalled via `install.sh`, (b) `MODE=research` and the new `MODE=pattern-map` are dispatched to opencode to investigate threshold design, and (c) `gsd-planner` (local) writes the plan from that output, followed by a dispatched `MODE=check` plan-check.
