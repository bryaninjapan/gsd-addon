---
phase: 17
type: context
title: "Phase 17 CONTEXT — Hermes 工作流集成"
date: 2026-09-03
---

# Phase 17 Context: Hermes 工作流集成

## User Decisions (LOCKED)

### D1: Multi-machine dispatch scope (O1)
**Decision**: Local E2E + scaffold only; real VM dispatch is a human checkpoint  
**Rationale**: Avoids infra/credential complexity in Phase 17 v1; oracle-mcp-tunnel execution deferred  
**Impact**: 13.3 machine-driver work includes `machines.json` schema + ssh-key validation, but live VM dispatch gated by user checkpoint  
**Implements**: R7 (scaffold complete), real execution in Phase 18+

### D2: Public vs personal scope (O2)
**Decision**: Personal/experimental opt-in (`RUNTIME=hermes` only)  
**Rationale**: Matches ROADMAP priority "低"; Hermes is personal tool, not product-tier  
**Impact**: 
- No README.md edits promoting Hermes as default runtime
- `RUNTIME=hermes` documented in dispatch guides with "experimental" label
- install.sh handles `.cjs` files silently; no separate hermes setup step

### D3: Default model/provider (O3)
**Decision**: Reuse current `MODEL` chain; default remains `agnes-2.5-flash`  
**Rationale**: Already configured, verified working in both OpenCode and Hermes contexts  
**Impact**: No provider changes; `--yolo` flag handles Hermes approvals  
**Implements**: R8 (MODEL resolution unchanged)

---

## Deferred to Phase 18+

- **Real multi-machine execution** — Live dispatch to oracle-mcp-tunnel (158.179.178.105); requires VM provisioning + hermes/gsd-addon install validation
- **Public documentation upgrade** — README.md Hermes section, GLOBAL-SETUP.md runtime section, training for external users
- **OTLP monitoring** — `hermes monitoring` enable + export to observability stack
- **Kanban-based workflow UX** — `hermes kanban` dashboard integration (currently phase 17 uses self-contained JSON DAG runner)

---

### D4: Dispatch 腳本拆分（由首次真實 dispatch 觸發）
**Decision**: 拆分 `gsd-dispatch.sh` → `gsd-dispatch-opencode.sh` + `gsd-dispatch-hermes.sh`  
**Rationale**: Phase 17 首次真實 dispatch（2026-09-04）發現 3 個 bug，根源是 OpenCode 和 Hermes 行為模型根本不同（stdout 模式、session ID 格式、model 格式、idle watcher 適用性）。強行共用一個腳本是持續 bug 的溫床。  
**Impact**:
- `gsd-dispatch.sh` 改為 shim（RUNTIME 路由器），保持向下兼容
- `gsd-dispatch-opencode.sh`：原 gsd-dispatch.sh 去掉所有 hermes 分岔
- `gsd-dispatch-hermes.sh`：全新腳本，純 bash，直接呼叫 `hermes chat`，無 idle watcher/heartbeat/Node.js
- Phase 17 commits（含 e2e18bd）保留在 git history，不丟棄
**Implements**: Phase 18 Dispatch Script Split  
**詳細分析**: 見 `17-DISPATCH-REFACTOR-DECISION.md` 和 `17-REFACTOR-ANALYSIS.md`

---

## Locked Constraints

- **Zero-dependency principle** (PROJECT.md:127): `hermes.cjs` is Node v22 native, no npm install during dispatch
- **Exit-code contract** (gsd-dispatch.sh:900-905): Phase 17 must preserve 0/124/125 semantics
- **Manifest schema evolution** (Pitfall 7): additive `runtime` field only; no breaking changes to finalize pipeline
- **Opencode-first README** (PROJECT.md:127): Phase 17 does not make Hermes default; opt-in only
