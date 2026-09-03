---
phase: 17
plan: 03
status: complete
key-files:
  created:
    - scripts/dispatch/machines.sh
    - dispatch/MACHINES-GUIDE.md
    - ~/.config/gsd-addon/machines.json
  modified:
    - scripts/gsd-dispatch.sh
    - scripts/gsd-dispatch-finalize.sh
    - tests/test-gsd-dispatch-finalize.sh
    - dispatch/README.md
    - dispatch/HERMES-RUNTIME-GUIDE.md
requirements-completed: [13.3]
coverage:
  - id: D1
    description: "machines.json 機器表(schema local/ssh)+ machines.sh validate 工具(JSON 格式、ssh_key 存在、chmod 600、--list);本地 cluster dispatch E2E 通過 machines registry 路由到 localhost 成功(B2)"
    requirement: "13.3"
    verification:
      - kind: other
        ref: "bash scripts/dispatch/machines.sh validate ~/.config/gsd-addon/machines.json (exit 0)"
        status: pass
      - kind: e2e
        ref: "node scripts/dispatch/hermes.cjs workflow /tmp/test-cluster-dispatch.json --in <fixture> → workflow-state status=complete"
        status: pass
    human_judgment: false
  - id: D2
    description: "RUNTIME=hermes 派工路徑 telegram alert hook(方案 A:write_manifest_end 內部,成功/失敗皆發送);HERMES_ALERT_ENABLED 控制"
    requirement: "13.3"
    verification:
      - kind: other
        ref: "grep -c 'hermes send --to telegram' scripts/gsd-dispatch.sh → 2"
        status: pass
      - kind: e2e
        ref: "RUNTIME=hermes stub E2E → hermes send --to telegram '✅ Phase 17 dispatch COMPLETE' invoked"
        status: pass
    human_judgment: false
  - id: D3
    description: "gsd-dispatch-finalize Hermes 支持:runtime 欄位 + runtime_session_id 優先解析(hermes 不再用 ses_unknown sentinel);event YAML 含 runtime;新增 hermes/legacy fixtures"
    requirement: "13.3"
    verification:
      - kind: e2e
        ref: "bash tests/test-gsd-dispatch-finalize.sh (12 PASS, +2 hermes/legacy assertions)"
        status: pass
      - kind: other
        ref: "gsd-dispatch-finalize --project <hermes-e2e> --dry-run → runtime: hermes + 真實 session id"
        status: pass
    human_judgment: false
  - id: D4
    description: "文檔:dispatch/README runtime matrix + Hermes alert/machines 章節 + MACHINES-GUIDE.md + HERMES-RUNTIME-GUIDE telegram/alert 說明"
    requirement: "13.3"
    verification:
      - kind: other
        ref: "grep -c 'machines.json' dispatch/README.md → 4 (≥2);grep -c 'telegram' dispatch/HERMES-RUNTIME-GUIDE.md → 6 (≥1)"
        status: pass
    human_judgment: false
---
# Phase 17-03 Summary — 集群派工 + 監控告警(Wave 1c)

**Outcome**: machines.json 機器表 + ssh-key 驗證(machines.sh)+ 本地 cluster dispatch E2E
(B2:透過 registry 路由到 localhost 成功)+ RUNTIME=hermes telegram alert hook +
finalize Hermes 支持,完成 ROADMAP 13.3。真實 VM 派工為 CONTEXT D1 鎖定的人工 checkpoint,
延後到 Phase 18+。

## 完成 Tasks

- **T1** — `~/.config/gsd-addon/machines.json`(唯一全局位置,W10)+ `scripts/dispatch/machines.sh`
  validate/--list;本地 cluster E2E(`/tmp/test-cluster-dispatch.json` machine=localhost,
  fixture 隔離)成功,B2 解決。
- **T2** — Alert hook 實作於 write_manifest_end 內部(I11 方案 A,liveness 失敗也執行);
  成功/失敗皆 `hermes send --to telegram`;`HERMES_ALERT_ENABLED` 預設 1。
  *註:I6 提示 RESEARCH D6 建議 opt-in;依 plan(17-03 修訂版)預設啟用,可用 env 關閉。*
- **T3** — finalize.sh:runtime 欄位、`runtime_session_id` 優先(hermes)後退
  `opencode_session_id`(opencode 行為不變)、dispatch_obj 加 runtime;
  test-gsd-dispatch-finalize.sh +2 assertions(hermes fixture / legacy 預設 opencode)。
- **T4** — dispatch/README.md(runtime matrix + RUNTIME env + alert/machines 章節)、
  MACHINES-GUIDE.md、HERMES-RUNTIME-GUIDE.md(alert + telegram 說明)。

## Deviations

- **T2 alert 預設**:plan `HERMES_ALERT_ENABLED=1` 預設開;RESEARCH D6 建議 `HERMES_ALERT`
  opt-in。依 17-03 plan(較晚修訂)預設啟用——每次 RUNTIME=hermes 派工都發 telegram。
- **T1 cluster E2E 目標**:plan 對 live repo phase 11 派工;改為 fixture + stub hermes
  隔離(避免污染真實審計軌跡與成本,I8 精神)。machines.json 含 oracle-mcp-tunnel
  ssh_key 路徑(已驗證存在),未含任何憑證內容。
- **Alert E2E**:stub 驗證 `hermes send` 被呼叫(marker 檔);`>/dev/null` 抑制 send 輸出避免
  污染 soldier log。

## Open Checkpoint(人工)

**Live VM dispatch(oracle-mcp-tunnel)**:需 VM 預置 hermes + gsd-addon。驗證:
`ssh ubuntu@158.179.178.105 "hermes status"`。此 checkpoint 在 Phase 18+ 或使用者明確要求時啟用
(CONTEXT D1 鎖定,非本 phase 阻塞項)。

## Verify Commands

```bash
bash tests/test-gsd-dispatch-finalize.sh    # 12 PASS (含 hermes fixture)
bash tests/test-hermes-dispatch.sh          # 3 PASS
bash tests/test-hermes-workflow.sh          # 11 PASS (machine routing)
bash tests/test-gsd-dispatch.sh             # 58 PASS (回歸)
bash scripts/dispatch/machines.sh validate ~/.config/gsd-addon/machines.json --list
grep -c "hermes send --to telegram" scripts/gsd-dispatch.sh   # 2
```