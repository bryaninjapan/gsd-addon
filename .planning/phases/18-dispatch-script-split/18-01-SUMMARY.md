---
phase: 18-dispatch-script-split
plan: 01
status: complete
key-files:
  created:
    - scripts/gsd-dispatch-hermes.sh
    - scripts/dispatch/archive/hermes.cjs
    - tests/test-gsd-dispatch-hermes.sh
    - .planning/phases/18-dispatch-script-split/18-01-SUMMARY.md
  modified:
    - scripts/gsd-dispatch.sh
    - scripts/gsd-dispatch-opencode.sh
    - install.sh
    - tests/test-gsd-dispatch.sh
    - tests/test-hermes-workflow.sh
    - tests/test-hermes-dispatch.sh
    - tests/test-dispatch-config-block.sh
    - tests/test-model-default.sh
    - tests/test-dispatch-opencode-config.sh
    - GSD-DISPATCH-QUICK-GUIDE.md
    - DEVELOPMENT-WORKFLOW.md
    - .planning/ROADMAP.md
    - .planning/PROJECT.md
    - .planning/phases/17-hermes-workflow-integration/17-REFACTOR-ANALYSIS.md
requirements-completed:
  - R18.1
  - R18.2
  - R18.3
  - R18.4
  - R18.5
coverage:
  - id: D1
    description: gsd-dispatch-hermes.sh 可獨立運作 — 純 bash 直接呼叫 hermes chat，無 idle watcher/heartbeat/Node.js；model 從 ~/.hermes/config.yaml 讀取；session ID 從 RESULT 或 agent.log 捕獲；manifest 帶 runtime+runtime_session_id；保留 manifest/telegram/git before-after
    requirement: R18.1
    verification:
      - kind: unit
        ref: bash tests/test-gsd-dispatch-hermes.sh (13/13 PASS)
        status: pass
      - kind: integration
        ref: stub-hermes E2E — manifest runtime=hermes + runtime_session_id + exit-code forwarding (3→3) verified
        status: pass
      - kind: manual_procedural
        ref: bash -n scripts/gsd-dispatch-hermes.sh; line count = 250 (≤250)
        status: pass
    human_judgment: false
  - id: D2
    description: gsd-dispatch-opencode.sh 可獨立運作 — opencode-only，0 hermes/agent.log 參考；現有 opencode 測試零退步
    requirement: R18.2
    verification:
      - kind: unit
        ref: bash tests/test-gsd-dispatch.sh (58/58 PASS)
        status: pass
      - kind: other
        ref: grep hermes/agent.log refs = 0; wc -l = 905 (≤950)
        status: pass
    human_judgment: false
  - id: D3
    description: gsd-dispatch.sh shim 向下兼容 — RUNTIME=hermes→hermes.sh，其他→opencode.sh；所有現有命令零改動
    requirement: R18.3
    verification:
      - kind: manual_procedural
        ref: 'RUNTIME=hermes MODE=plan DISPATCH_DRY_RUN=1 ./scripts/gsd-dispatch.sh 18 → exit 0 + "RUNTIME=hermes"; RUNTIME=opencode 同 → opencode dry-run; --help 兩路徑皆路由正確'
        status: pass
    human_judgment: false
  - id: D4
    description: 測試與驗證 — 既有套件全數通過 + 新 hermes 套件 + test-hermes-workflow.sh 11/11 + test-hermes-dispatch.sh 明確棄用
    requirement: R18.4
    verification:
      - kind: unit
        ref: 'bash tests/test-gsd-dispatch.sh (58/58) + tests/test-gsd-dispatch-hermes.sh (13/13) + tests/test-gsd-dispatch-finalize.sh (12/12) + tests/test-hermes-workflow.sh (11/11)'
        status: pass
      - kind: unit
        ref: '輔助套件 test-cross-project-e2e (10) + test-dispatch-config-block (9) + test-gsd-dispatch-chain (11) + test-gsd-dispatch-debug (11) + test-model-default (6) + test-dispatch-opencode-config (6)'
        status: pass
    human_judgment: false
  - id: D5
    description: 文件更新 — GSD-DISPATCH-QUICK-GUIDE.md Hermes runtime 章節、DEVELOPMENT-WORKFLOW.md 派工命令、install.sh gsd-dispatch-opencode 全局命令
    requirement: R18.5
    verification:
      - kind: manual_procedural
        ref: GSD-DISPATCH-QUICK-GUIDE.md 含「Hermes Runtime (Phase 18)」+ RUNTIME fallback 說明;DEVELOPMENT-WORKFLOW.md 含 runtime 特定腳本;install.sh 安裝 gsd-dispatch-opencode 成功 (RC=0)
        status: pass
    human_judgment: false
---
# Phase 18 — 01 Plan Summary (Dispatch Script Split, Wave 1: Code)

## What Was Built

`gsd-dispatch.sh` 從單一 monolith 拆分為 runtime 特定腳本 + shim：

| File | Purpose |
|------|---------|
| `scripts/gsd-dispatch-hermes.sh` (250 行) | Hermes 專用派工：純 bash 直接 `hermes chat --query-file ... --oneshot --quiet --source tool --yolo`；無 idle watcher/heartbeat/Node/tee；model 讀 `~/.hermes/config.yaml`；session ID RESULT grep → agent.log fallback；manifest 帶 `runtime: hermes` + `runtime_session_id`；exit code 轉發原值；telegram alert |
| `scripts/gsd-dispatch-opencode.sh` (905 行) | OpenCode 專用派工（pre-Phase-17 乾淨基底，0 hermes 參考） |
| `scripts/gsd-dispatch.sh` (17 行 shim) | RUNTIME 路由器：`hermes`→hermes.sh、`opencode\|*`→opencode.sh（含 fallback 註解） |
| `scripts/dispatch/archive/hermes.cjs` | Phase 17 Node 適配層移入 archive（加 ARCHIVED 標頭；workflow/DAG engine 測試保留） |
| `tests/test-gsd-dispatch-hermes.sh` | 新 hermes 套件：13 assertions（解析/model/dry-run/session/manifest/exit-code） |
| `install.sh` | 新增 `gsd-dispatch-opencode` 全局命令；`gsd-dispatch`（RETRY）與 `gsd-dispatch-hermes` 保留原樣 |
| `GSD-DISPATCH-QUICK-GUIDE.md` / `DEVELOPMENT-WORKFLOW.md` | Hermes runtime 章節 + runtime 特定派工命令 |

## Tasks Completed vs Blocked

全部 Task 完成（Task 5「真實 hermes dispatch 驗證」依 D6 Option B CHOSEN defer 至 Phase 19）：

- ✅ Task 1: gsd-dispatch-hermes.sh（含 `--help` branch + `--dry-run` 旗標，W1 修復）
- ✅ Task 2.1: hermes.cjs → `scripts/dispatch/archive/`（+ ARCHIVED 標頭）
- ✅ Task 2.2: test-hermes-workflow.sh HERMES_CJS 路徑更新
- ✅ Task 3: install.sh `gsd-dispatch-opencode` 命令
- ✅ Task 4: tests/test-gsd-dispatch-hermes.sh（13/13）
- ✅ Task 6a: QUICK-GUIDE + DEVELOPMENT-WORKFLOW 文件
- ✅ Task 6b: 全測試套件驗證 + test-hermes-dispatch.sh DEPRECATED + shim 路由驗證
- ⏳ Task 5（真實 hermes dispatch）→ Phase 19（D6 Option B CHOSEN，ROADMAP L724）

## Deviations from Plan

1. **Shim 路由驗證方法**（W1）：改用 `DISPATCH_DRY_RUN=1` env + `--help` 兩種路由檢查，而非 plan 字面的 `MODE=plan ... --dry-run`——後者會把 `--dry-run` 當成 opencode 的 CLI model（`$2`）且未設 DISPATCH_DRY_RUN，會觸發真實派工。hermes.sh 仍支援 `--dry-run` CLI 旗標。
2. **hermes.cjs PROJECT_DIR 深度修復**（額外 fix commit 4b91297）：搬入 `archive/` 後 `__dirname` 深度改變，`../..` 解析到 `scripts/` 造成 spawn ENOENT；改為 `../../..`。這是 archive 搬移的直接副作用，修復後 test-hermes-workflow.sh 11/11 恢復。
3. **三個輔助測試套件 seam 修復**：test-dispatch-config-block.sh / test-model-default.sh / test-dispatch-opencode-config.sh 原本結構性 grep 舊 monolith `gsd-dispatch.sh`，拆分後必須指向 `gsd-dispatch-opencode.sh`（沿用 test-gsd-dispatch.sh L16 的 `_IMPL_SCRIPT` seam 模式）。
4. **hermes.sh 行數**：初版 322 行 → 壓縮至 250 行（≤250 target）。
5. **shim 17 行而非 15**：PLAN-CHECK I1 已確認（含 INFO-3 fallback 註解）。
6. **finalize 12/12**：實測 12 assertions（plan 6b 標 12/12，I5 以測量確認）。

## [SECURITY] / [CLEANUP] Fixes Applied

- 無 [SECURITY]（掃描無 DEV_* flag、無硬編碼 secret）。
- 無 [CLEANUP] commits。

## Checkpoints / Open Items

無 blocking checkpoint。Phase 19 待辦：真實 hermes dispatch 驗證（`RUNTIME=hermes MODE=verify ./gsd-dispatch.sh 18`，需真實 hermes 執行環境）。

## Verify the Phase Goal End-to-End

```bash
# 1. 語法
bash -n scripts/gsd-dispatch-hermes.sh && bash -n scripts/gsd-dispatch-opencode.sh && bash -n scripts/gsd-dispatch.sh

# 2. 四核心套件
bash tests/test-gsd-dispatch.sh            # 58/58 (opencode)
bash tests/test-gsd-dispatch-hermes.sh     # 13/13 (hermes)
bash tests/test-gsd-dispatch-finalize.sh   # 12/12 (finalize)
bash tests/test-hermes-workflow.sh         # 11/11 (workflow engine, archive path)

# 3. Shim 路由
RUNTIME=hermes MODE=plan DISPATCH_DRY_RUN=1 ./scripts/gsd-dispatch.sh 18   # exit 0, 印 DRY_RUN: RUNTIME=hermes
RUNTIME=opencode MODE=plan DISPATCH_DRY_RUN=1 ./scripts/gsd-dispatch.sh 18 # exit 0, opencode dry-run

# 4. 獨立性
grep -c hermes scripts/gsd-dispatch-opencode.sh   # 0
grep -c 'idle\|heartbeat\|node' scripts/gsd-dispatch-hermes.sh  # 0 (hermes.sh 無這些機制)

# 5. install.sh
bash install.sh   # 成功安裝 gsd-dispatch-opencode 命令

# 6. Phase 19 (deferred): 真實 hermes dispatch
# RUNTIME=hermes MODE=verify ./scripts/gsd-dispatch.sh 18
```