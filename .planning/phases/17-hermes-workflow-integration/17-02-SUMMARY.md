---
phase: 17
plan: 02
status: complete
key-files:
  created:
    - workflows/phase-chain.json
    - workflows/failure-recovery.json
    - workflows/cost-optimized-night.json
    - workflows/verify-gate.json
    - workflows/parallel-waves.json
    - tests/test-hermes-dispatch.sh
    - tests/test-hermes-workflow.sh
    - dispatch/HERMES-RUNTIME-GUIDE.md
  modified:
    - scripts/dispatch/hermes.cjs
    - SCHEDULE-WAKEUP-GUIDE.md
    - dispatch/DISPATCH-COMPLETE-GUIDE.md
requirements-completed: [13.1, 13.2]
coverage:
  - id: D1
    description: "hermes.cjs workflow 子命令 — 自包含 JSON DAG runner:{{ }} 插值(含 padded 多 pass)、循環/缺失依賴驗證、when 條件、retry、parallel batch(Promise.allSettled)、machine 路由、workflow-state.json"
    requirement: "13.1"
    verification:
      - kind: unit
        ref: "tests/test-hermes-workflow.sh (interpolation/topo/when/parallel/state/gate/machine × 11 assertions)"
        status: pass
    human_judgment: false
  - id: D2
    description: "workflows/ ≥5 範本(phase-chain、failure-recovery、cost-optimized-night、verify-gate、parallel-waves),全部通過 JSON 驗證 + engine dry-run"
    requirement: "13.2"
    verification:
      - kind: other
        ref: "for f in workflows/*.json; do python3 -m json.tool < $f; done"
        status: pass
      - kind: other
        ref: "node scripts/dispatch/hermes.cjs workflow workflows/*.json --in . --dry-run"
        status: pass
    human_judgment: false
  - id: D3
    description: "測試套件(test-hermes-dispatch.sh 3 assertions + test-hermes-workflow.sh 11 assertions);含 real-tree gate 驗證(phase 12 過、phase 16 擋,PLAN-CHECK W5)"
    requirement: "13.1"
    verification:
      - kind: e2e
        ref: "bash tests/test-hermes-dispatch.sh && bash tests/test-hermes-workflow.sh"
        status: pass
    human_judgment: false
  - id: D4
    description: "退休虛構 Hermes CLI(hermes task execute / workflow create / schedule / DISPATCH_BACKEND),以真實原語替換;新增 HERMES-RUNTIME-GUIDE.md"
    requirement: "13.1"
    verification:
      - kind: other
        ref: "grep -in 'hermes task execute|hermes workflow create|hermes schedule|DISPATCH_BACKEND' SCHEDULE-WAKEUP-GUIDE.md dispatch/ → no match"
        status: pass
      - kind: other
        ref: "grep 'hermes chat|hermes cron|hermes kanban|hermes peer|hermes send' → found"
        status: pass
    human_judgment: false
---
# Phase 17-02 Summary — Hermes 工作流庫(Wave 1b)

**Outcome**: 自包含 JSON DAG 工作流引擎 + ≥5 範本,完成 ROADMAP 13.1(條件/平行/重試)
與 13.2(工作流範本庫)要求;不依賴 hermes kanban daemon(零依賴,D3 決策)。

## 完成 Tasks

- **T1** — `hermes.cjs workflow` 引擎:多 pass 插值(`{{ phase }}` / `{{ phases[i] }}` /
  `{{ padded }}` 裸與 indexed,I10 修正)、DAG 驗證(cycle/缺失依賴)、step 執行
  (`dispatch` / `check_file` / `send_telegram`)、`when`(file_exists / file_not_exists /
  exit_code_last_step)、`retry {max, backoff_ms}`、`parallel` batch、`machine` 路由
  (localhost→本機、ssh→dry-run scaffold,B1 修正)、error_policy 預設 continue(W6)、
  `workflow-state.json`(per-step status/exit/session/machine)。**修正**:literal-number
  phase 時裸 `{{ padded }}` 解析(stepPhase 從 interpolated phase 推得)。
- **T2** — 5 個範本全部建置 + JSON/dry-run 驗證;`--phases` CLI 覆寫。
- **T2.5** — `tests/test-hermes-dispatch.sh`(W2:fixture 含 ROADMAP;W3:opencode 回歸也走
  fixture 隔離)。
- **T3** — `tests/test-hermes-workflow.sh`(含 machine routing TDD 3 case + real-tree gate
  W5);SCHEDULE-WAKEUP-GUIDE / DISPATCH-COMPLETE-GUIDE 退休虛構 CLI(含 I7 `hermes execute`);
  新建 HERMES-RUNTIME-GUIDE.md。

## Deviations

- **W5 修法**:不新增 `--check-gate` flag;改經真實引擎跑 check_file gate(phase 12 過 /
  phase 16 擋)並從 `workflow-state.json` 斷言(test_workflow_gate_real_phase)。
- **machine routing test** 用 `GSD_MACHINES_JSON` env 覆寫 registry 位置(hermetic 測試,
  不依賴使用者 ~/.config)。
- **phase-chain gate**:第 3 步也加 `when: file_exists` gate(對齊 13.2「phase 1→2→3 自動化」
  的 gate 語意,phase 1/2 完成才跑 phase 3)。

## Verify Commands

```bash
bash tests/test-hermes-workflow.sh          # 11 PASS
bash tests/test-hermes-dispatch.sh          # 3 PASS
bash tests/test-gsd-dispatch.sh             # 58 PASS (回歸)
bash tests/test-gsd-dispatch-finalize.sh    # 12 PASS (回歸)
for f in workflows/*.json; do python3 -m json.tool < "$f" > /dev/null; done
node scripts/dispatch/hermes.cjs workflow workflows/phase-chain.json --in . --dry-run
```