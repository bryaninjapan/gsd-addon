---
phase: 3
type: research
title: "Source/Install Drift Fix — technical research, parity audit, and re-sync remediation"
date: 2026-08-20
status: complete+re-audit
---

# Phase 3 Research: Source/安裝副本分岔修復

## Executive Summary

Phase 3 (Source/Install Drift Fix) is **already complete** as of 2026-08-19 (commits `34123d7`, `67070d9`, `a9d58e7`; UAT 5/5 — see `.planning/STATE.md:63` and `03-UAT.md`). Its deliverable was: backport the install copy's **prompts-based dispatch design** into the source repo (Option A), make `install.sh` treat `prompts/` as mandatory, and achieve byte-for-byte source↔install parity.

This research was re-run on 2026-08-20 because the dispatch that produced it drove the researcher work **from the installed copy itself** (`~/.claude/gsd-addon`), where `.planning/ROADMAP.md` does not exist — and the extracted Phase 3 section therefore came back "(找不到 ROADMAP.md)". Auditing the two trees surfaced three important findings:

1. **Parity has re-drifted since Phase 3.** `scripts/gsd-dispatch.sh` differs between source and install (source has Phase 6/7 hardening — git-root auto-detection, `RUNTIME_DIR`, flag rejection, PHASE format validation, TARGET_DIR-based logging — that the install home still lacks). `scripts/gsd-dispatch-chain.sh` and `scripts/gsd-dispatch-debug.sh` exist **only in source**; the `~/.local/bin/gsd-dispatch-debug` wrapper was never created.
2. **The addon's own ROADMAP uses `## Phase N:` (H2) headings**, while `extract_phase_section()` matches only `### Phase N:` (H3). So even with a correct `TARGET_DIR`, self-dispatch `{{PHASE_SECTION}}` substitution returns empty for every phase.
3. **The correct self-dispatch target is the source repo** (`/Users/bryan/Documents/gsd-addon`), which is a git repo with `.planning/`. The install home is a deploy artifact (not a git repo, no ROADMAP) and is only ever written by `install.sh`.

Planner-ready output: the phase's locked design decisions (Section 4), plus a concrete **re-sync remediation package** (Section 5, tasks R1–R6) to close the re-drift and prevent silent recurrence.

---

## 1. Technical Requirements

Decomposed from the ROADMAP Milestone 1.2 Phase 3 goal (`.planning/ROADMAP.md:34`, background at `:45`) and the completed plan (`03-PLAN.md`, tasks 3.1–3.4):

1. **Single source of truth**: the dispatch logic lives in the source repo; the install home (`~/.claude/gsd-addon`) is a generated deployment copy, never authored directly. (Drift history: `.planning/debug/opencode-server-error.md:274-329`; lessons learned "two-location maintenance" at `:270`.)
2. **Prompts-based templating**: every MODE maps to `prompts/<mode>.md`; substitution of `{{PHASE}} / {{TARGET_DIR}} / {{TODAY}} / {{PHASE_SECTION}}` must be safe for arbitrary ROADMAP content (Python env-var substitution — never sed/heredoc). Confirmed safe in `3-SUMMARY.md:42,67`.
3. **ROADMAP phase-section extraction**: `extract_phase_section()` pulls the matching phase paragraph from `TARGET_DIR/.planning/ROADMAP.md` and injects it into the prompt.
4. **Install pipeline**: `install.sh` copies `scripts/`, `prompts/`, `dispatch/`, `gsd-test/.gsd-test/`, `gsd-config.sh` into `$GSD_ADDON_HOME`; creates bin wrappers (`gsd-dispatch`, `gsd-test`, `gsd-addon-config`, `gsd-dispatch-debug`); fails hard (exit 1) if `prompts/` is missing (`install.sh:58-65`).
5. **Parity verification**: after each change+install, source and install must be byte-identical for every shipped file (diff/MD5), `bash -n` clean, and a real dispatch must return an exit code that reflects actual outcome (no phantom failures).
6. **Self-dispatch correctness**: dispatching the addon's own phases must target the source repo so ROADMAP/phases resolve; the install home must never be a dispatch target.
7. **`build_prompt()` interpolation robustness**: the class of bug that produced `MPLATE 2 /path 2026-08-18 ): No such file or directory` must be impossible by construction (structured substitution, no eval-style interpolation). Current implementation is safe (`gsd-dispatch.sh` `build_prompt()`, `3-SUMMARY.md:100-103`).

---

## 2. Current State

### 2.1 Phase 3 as delivered (2026-08-19)

| Artifact | Location | Note |
|---|---|---|
| Plan | `.planning/phases/03-dispatch-source-install-drift/03-PLAN.md` | 4 tasks, Option A recommended |
| Review | `03-REVIEW.md` + `03-REVIEW-FIX.md` | CR-01..CR-03, WR-01..WR-05, IN-01..IN-04 → all applied |
| Summary | `3-SUMMARY.md` | ~18 min, Option A locked |
| UAT | `03-UAT.md` | 5/5 pass |
| Drift recount | `.planning/debug/opencode-server-error.md:274-329` | table of the original fork |

Locked decisions from Phase 3 (carry into all downstream work):
- **Option A** (backport prompts-based design to source) over Option B (reinstall from source) — `3-SUMMARY.md:41,91-94`.
- `build_prompt()` = Python env vars (safe for special chars) — `3-SUMMARY.md:42`.
- `cd TARGET_DIR` replaces `opencode.json` cross-dir whitelisting — `3-SUMMARY.md:43`.
- `prompts/` enforced at install time (exit 1) — `3-SUMMARY.md:44`.

### 2.2 Parity audit performed 2026-08-20 (this research)

| File (shipped) | Source | Install | Verdict |
|---|---|---|---|
| `scripts/gsd-dispatch.sh` | 490 lines (Phase 6/7) | 437 lines (pre-Phase-7) | **DIFF** md5 `b7f51ef0c35c` vs `209bae047492` |
| `scripts/dispatch-with-retry.sh` | present | present | SAME |
| `scripts/gsd-permission-audit.sh` | present | present | SAME |
| `scripts/gsd-dispatch-chain.sh` | present | **absent** | ONLY-SOURCE (Phase 6 deliverable, never installed) |
| `scripts/gsd-dispatch-debug.sh` | present | **absent** | ONLY-SOURCE (Phase 6 deliverable, never installed) |
| `gsd-config.sh` | present | present | SAME (md5 `9b445eb768a1`) |
| `prompts/*.md` (7) | present | present | SAME (diff -rq empty) |
| `dispatch/` | present | present | SAME |
| `gsd-test/` | `gsd-test/.gsd-test/` | `gsd-test/` | SAME (source dotdir == install top-level) |
| `install.sh` | present | **absent** | ONLY-SOURCE (source repo only, by design) |
| `~/.local/bin/gsd-dispatch-debug` | n/a | **absent** | wrapper never created |
| `.planning/`, git | git repo `main` HEAD `bbca108` | **not a git repo**, no ROADMAP | DISPLACED install artifact |

Key source-file line citations (Phase 7 hardening present in source but missing from install):
- `scripts/gsd-dispatch.sh:24-26` — env docs for `TARGET_DIR`/`RUNTIME_DIR`/`DISPATCH_DRY_RUN`.
- `:95-98` — TARGET_DIR resolution priority `TARGET_DIR(env) > RUNTIME_DIR > git 根目錄 > pwd`.
- `:102` — `LOG_DIR="${TARGET_DIR}/.planning/soldier-logs"` (logs land in the dispatched project).
- `:150` — rejects `--*` flag as first arg (prevents LLM pattern-matching of GSD Core flags).
- `:161` — PHASE format guard `^[0-9]+(\.[0-9]+)?$`.
- `:174` — `extract_phase_section()` (see pitfall #12 for H2/H3 mismatch).
- `:232-233` — pre-flight validates ROADMAP exists and PHASE is defined, reusing the extractor.
- `:250` — `DISPATCH_DRY_RUN` seam for non-dispatch E2E testing.

Install copy (`~/.claude/gsd-addon/scripts/gsd-dispatch.sh`) still has: `TARGET_DIR="${TARGET_DIR:-$PROJECT_DIR}"` `:94`, `LOG_DIR="${PROJECT_DIR}/.planning/soldier-logs"` `:97`, no flag/PHASE guards, and no pre-flight — i.e. it is the version shipped by the last `install.sh` run ~2026-08-19 21:00.

### 2.3 Live proof the drift matters

This research session was launched via the installed `gsd-dispatch.sh` with default `TARGET_DIR` (= install home `~/.claude/gsd-addon`). Because that directory has no `.planning/ROADMAP.md`, `extract_phase_section()` printed the fallback "(找不到 ROADMAP.md)" that appears in `{{PHASE_SECTION}}` of the research prompt. Counterfactual: with the source version (git-root detection + ROADMAP pre-flight) and a correct target, this dispatch would have self-routed to `/Users/bryan/Documents/gsd-addon` and extracted a real Phase 3 section.

---

## 3. Recommended Approach

### 3.1 For the (completed) Phase 3 plan — reconfirmed decisions

Nothing to re-derive: the 4-task plan (`03-PLAN.md`) and its decisions are validated by UAT 5/5. A planner working this phase again should reuse `03-PLAN.md` verbatim and only add the remediation below.

### 3.2 Remediation package to close the current re-drift (planner-ready)

This is the actionable part. Sequence matters; R1–R3 are the minimum to restore the Phase 3 contract; R4–R6 harden against recurrence.

- **R1 — Resync install copy from source**: from `/Users/bryan/Documents/gsd-addon`, run `./install.sh` (source `install.sh:44-52` copies all of `scripts/*`, `:56-65` prompts, `:71-79` gsd-test, `:81-90` gsd-config, `:94-187` bin wrappers incl. `gsd-dispatch-debug`). This restores `scripts/gsd-dispatch.sh`, adds `gsd-dispatch-chain.sh`/`gsd-dispatch-debug.sh`, and creates the missing `~/.local/bin/gsd-dispatch-debug`.
- **R2 — Verify parity** after R1: for the 5 scripts, `gsd-config.sh`, `prompts/*`, `gsd-test/*`, `dispatch/*` — `diff -rq` must return empty; print an MD5 table. Do **not** compare `install.sh`, `.planning/`, `.git` (install-only artifacts by design).
- **R3 — Establish the self-dispatch convention**: addon self-dispatch must use `TARGET_DIR=/Users/bryan/Documents/gsd-addon` (or run from inside that git root). Document in `dispatch/README.md`; never target `~/.claude/gsd-addon`.
- **R4 — Fix `extract_phase_section()` for the addon's own ROADMAP**: the addon ROADMAP uses `## Phase N:` (H2) headings (`ROADMAP.md:49,145,180,243,271`) while the extractor matches `### Phase N:` (H3) (`gsd-dispatch.sh:157-162` install / `:174` source). Recommend the regex accept both `^## Phase` and `^### Phase` and, for Milestone-listed phases like 3 (only a Milestone 1.2 bullet at `ROADMAP.md:34`), fall back to the milestone section. At minimum, the pre-flight at `:232-233` should warn "PHASE_SECTION empty" instead of silently proceeding.
- **R5 — Add a parity guard** so drift fails loudly: extend `gsd_verify_setup()` (`gsd-config.sh:101-154`) with a `diff -rq` against `$GSD_ADDON_HOME` for the shipped-file manifest, or add a tiny `scripts/gsd-sync-check.sh`. Coordinate with Phase 7 (which is actively editing `gsd-dispatch.sh`): do **one** final `install.sh` after Phase 7 lands, not incrementally.
- **R6 — Regression checks** (cheap, catch the known bug classes): `bash -n` on all 5 scripts; `DISPATCH_DRY_RUN=1` run of `gsd-dispatch.sh 3 research` (source `:250`) asserting the DRY_RUN block prints, the resolved `TARGET_DIR` is the source repo, and `PHASE_SECTION` is non-empty; a `find` dry-run asserting liveness lookups use `*-RESEARCH.md` / `*-SUMMARY.md` globs (CR-02/CR-03 fix, `gsd-dispatch.sh:354-360` install).

---

## 4. Common Pitfalls (stack-specific)

1. **Two-location maintenance** — the global `gsd-dispatch` runs `$GSD_ADDON_HOME/scripts/gsd-dispatch.sh` (install home). Any source-side edit is invisible until `install.sh` re-runs; any install-side hot-fix is lost on next install unless backported. Root cause of the entire phase. (`opencode-server-error.md:270`)
2. **Using the install home as a dispatch target** — `~/.claude/gsd-addon` is not a git repo and has no ROADMAP; its `.planning/phases/` only contains the accidental `---version` mis-dispatch artifact (`--version-SUMMARY.md`). It must never be `TARGET_DIR` for the addon's own phases.
3. **`set -euo pipefail` swallowing failures** — the dispatch pipeline must capture `opencode`'s exit code via `|| DISPATCH_RC=$? ` (`gsd-dispatch.sh:248-256`) or failure/timeout silences all diagnostic output (CR-01).
4. **Liveness `find` patterns must match the agent filename convention** — `*-SUMMARY.md`, `*-RESEARCH.md`, `-name 'SUMMARY.md'` never matches `3-SUMMARY.md` (CR-02/CR-03). Convention: `{{PHASE}}-SUMMARY.md`, `{{PHASE}}-RESEARCH.md`, `{{NN}}-PLAN.md`.
5. **`stat -f%z` is macOS-only** — breaks `LOG_SIZE` on Linux and false-fails the liveness gate (`LOG_SIZE=0`). Use `wc -c < file` (WR-03).
6. **Unvalidated `$PHASE` into awk** — `[` aborts awk (`nonterminated character class`), `.` acts as regex wildcard (WR-01); and `/` poisons `LOG_FILE` path (IN-03). Guard with `^[0-9]+(\.[0-9]+)?$` before any use.
7. **`opencode run` has no documented `--` separator** — the CLI takes positional `[message..]` (opencode 1.18.15 docs). Prompt must be the last positional arg **without** a `--` (IN-04's proposed fix is not supported by the CLI contract).
8. **`--command` + `--dir` crash on older opencode (v1.17.5)** — the prompts-based `cd TARGET_DIR` approach was chosen precisely to avoid this; do not reintroduce `--command`.
9. **Zero-width spaces (U+200B)** — one was found in `prompts/plan.md:11` and broke path globs copied by agents (IN-01). Scan prompts for invisible characters.
10. **PID-reuse race in `run_with_timeout`** — collapse the watcher kill to its process group to shrink the window (WR-05); do not fully remove without a pipe/lockfile design.
11. **`opencode-go/deepseek-v4-flash` needs a one-time opt-in** at `opencode.ai/workspace/<id>/go` before first dispatch (from wiki hot-cache); first dispatch on a fresh machine will fail with a consent error, not a code bug.
12. **The addon ROADMAP heading style (H2) doesn't match the extractor (H3)** — self-dispatch `{{PHASE_SECTION}}` is silently empty today even with a valid ROADMAP target. See R4.

---

## 5. Architectural Responsibility Map

| Layer | Path | Owns | Never does |
|---|---|---|---|
| **Source repo (canonical)** | `/Users/bryan/Documents/gsd-addon` | All code, `prompts/`, `gsd-test/.gsd-test/`, `install.sh`, `.planning/` docs; parity checks (R2/R5/R6) | Is not the runtime entry point |
| **Install home (deploy artifact)** | `~/.claude/gsd-addon` | The copy the global commands actually execute | Is authored/edited directly; **never** a dispatch TARGET_DIR |
| **Bin wrappers (public API)** | `~/.local/bin/gsd-dispatch`, `gsd-test`, `gsd-addon-config`, `gsd-dispatch-debug` | Routing/env (`GSD_ADDON_HOME`, `RETRY`) | Duplicate logic (thin exec only) |
| **Target project (dispatched)** | `<project>/.planning/` | ROADMAP/PROJECT/STATE + `phases/<NN-*>/` artifacts (`*-RESEARCH.md`, `*-PLAN.md`, `*-SUMMARY.md`) | Host addon runtime code |
| **Verification placement** | source side via `gsd_verify_setup`/`gsd-sync-check.sh`; behavior via `DISPATCH_DRY_RUN` | Parity + regression gates (R5/R6) | Act on install-home state without re-install |

---

## 6. Open Questions

- **Q1 (OPEN)** — When to re-run `install.sh`? Phase 7 is actively editing `scripts/gsd-dispatch.sh`. Recommendation: **one final install after Phase 7 implementation lands** (not now, not repeatedly). Needs human sign-off since it overwrites the install home.
- **Q2 (OPEN)** — Is overwriting `~/.claude/gsd-addon/scripts/*` wholesale acceptable, or are there local customizations in the install home that must be preserved/backported first? (Audit showed none beyond the stale copy.)
- **Q3 (OPEN)** — Should Phase 3's remediation (R3–R5) be tracked as a small follow-up plan here, or folded into Phase 7 scope (which already covers ROADMAP pre-flight at `:232-233` and log-path reconciliation)? Avoid duplicating Phase 7 work.
- **Q4 (RESOLVED)** — Why did `{{PHASE_SECTION}}` come back "找不到 ROADMAP.md"? Because this dispatch defaulted `TARGET_DIR` to the install home, which has no `.planning/ROADMAP.md`. Correct usage for addon self-dispatch is `TARGET_DIR=/Users/bryan/Documents/gsd-addon`.
- **Q5 (RESOLVED)** — Which heading style will the addon ROADMAP use? It currently uses `## Phase N:` (H2) only. The extractor must be widened (R4) or the ROADMAP re-headed; either is a one-line change, needs the repo owner's preference.