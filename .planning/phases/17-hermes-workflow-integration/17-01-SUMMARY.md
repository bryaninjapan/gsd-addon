---
phase: 17
plan: 01
status: complete
key-files:
  created:
    - scripts/dispatch/hermes.cjs
  modified:
    - scripts/gsd-dispatch.sh
    - install.sh
requirements-completed: [13.1]
coverage:
  - id: D1
    description: "scripts/dispatch/hermes.cjs dispatch 子命令 — 包裝 hermes chat,捕獲 session_id,印 HERMES_SESSION_ID,exit-code 傳播(0/非零),SIGTERM/SIGINT process-group 清理"
    requirement: "13.1"
    verification:
      - kind: e2e
        ref: "tests/test-hermes-dispatch.sh (RUNTIME=hermes manifest fields, stub hermes)"
        status: pass
      - kind: other
        ref: "node scripts/dispatch/hermes.cjs dispatch --prompt-file <stub> → HERMES_SESSION_ID=…, rc=0"
        status: pass
    human_judgment: false
  - id: D2
    description: "gsd-dispatch.sh RUNTIME 開關(opencode/hermes 驗證)+ run_soldier 分支 + runtime/runtime_session_id manifest 欄位 + HERMES_SESSION_ID 捕獲"
    requirement: "13.1"
    verification:
      - kind: e2e
        ref: "RUNTIME=hermes MODE=execute TARGET_DIR=<fixture> ./scripts/gsd-dispatch.sh 17 → manifest runtime=hermes + 真實 runtime_session_id"
        status: pass
      - kind: other
        ref: "RUNTIME=invalid ./scripts/gsd-dispatch.sh 17 → exit 1"
        status: pass
    human_judgment: false
  - id: D3
    description: "install.sh .cjs chmod + gsd-dispatch-hermes 全局 wrapper + workflows/ 安裝區塊"
    requirement: "13.1"
    verification:
      - kind: other
        ref: "bash -n install.sh (syntax OK)"
        status: pass
    human_judgment: false
---
# Phase 17-01 Summary — Hermes 派工核心(Wave 1a)

**Outcome**: `RUNTIME=hermes` opt-in 派工路徑完整可用——`scripts/dispatch/hermes.cjs`
dispatch 適配器包裝 `hermes chat`,gsd-dispatch.sh 保留 0/124/125 exit-code 契約與
Phase 9/10 審計系統,manifest 新增 additive `runtime` / `runtime_session_id` 欄位。

## 完成 Tasks

- **T1** — `scripts/dispatch/hermes.cjs` dispatch 子命令(PLAN-CHECK W1 修正:單一
  spawn `detached:true` + stdout pipe + group-kill;W4 修正:Nous Research HINT + Node
  pre-check)。驗證:stub E2E 捕獲 `HERMES_SESSION_ID=20260903_stub_*`。
- **T2** — gsd-dispatch.sh:RUNTIME 驗證、`run_soldier()` 分支(opencode/hermes 都包在
  `run_with_timeout` 內)、hermes prompt 走 temp file(RESEARCH I3)、session 捕獲、
  manifest start/end env-prefix(W5)。驗證:stub hermes E2E manifest `runtime=hermes` +
  `runtime_session_id=20260903_stub_*`。
- **T3** — install.sh `.cjs` chmod + `gsd-dispatch-hermes` wrapper(workflows/ 區塊為
  out-of-band 既存編輯,一併提交)。

## Deviations

- **T2 hermes prompt**:plan 用 `--prompt-file <(printf …)` process substitution;改用
  `mktemp` temp file(RESEARCH I3 / PLAN-CHECK 建議),避免 `/dev/fd` pipe 在 spawn 邊界失效。
- **T3 全局 wrapper**:實作 `gsd-dispatch-hermes`(非 `gsd-hermes`,避免與 hermes CLI 混淆)。
- **Alert hook(17-03 T2)**在 17-01 T2 的 gsd-dispatch.sh 編輯期間一併落地(方案 A,
  write_manifest_end 內部),於 17-03 SUMMARY 追蹤。

## Verify Commands

```bash
bash tests/test-hermes-dispatch.sh          # 3 PASS
bash tests/test-gsd-dispatch.sh             # 58 PASS (回歸)
bash tests/test-gsd-dispatch-finalize.sh    # 12 PASS (回歸)
RUNTIME=invalid ./scripts/gsd-dispatch.sh 17   # exit 1
RUNTIME=hermes MODE=execute TARGET_DIR=/tmp/fix ./scripts/gsd-dispatch.sh 17  # manifest runtime=hermes
```