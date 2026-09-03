# MACHINES-GUIDE — 多機器派工機器表

**Status**: Phase 17 scaffold — 本地 cluster E2E 已驗證;真實 VM 派工為 Phase 18+
checkpoint(需人工確認 VM 已預置 hermes + gsd-addon)。

## 用途

`machines.json` 定義多機器派工的機器表(唯一全局位置
`~/.config/gsd-addon/machines.json`)。工作流 step 可指定 `machine` 欄位路由:

```json
{
  "version": "1.0",
  "machines": {
    "localhost": { "name": "Local Development", "type": "local", "url": "localhost", "ssh_key": null },
    "oracle-mcp-tunnel": { "name": "Oracle Cloud Instance", "type": "ssh",
      "url": "158.179.178.105", "ssh_user": "ubuntu",
      "ssh_key": "~/.ssh/oracle_instance_key.pem", "ssh_port": 22,
      "hermes_installed": false }
  },
  "default_machine": "localhost"
}
```

- `type: local` → 本機派工(standard dispatch)
- `type: ssh` → SSH 派工 scaffold(Phase 17 dry-run,workflow-state 記 `dry-run`;
  真實 ssh dispatch 於 Phase 18+ 啟用)
- 未指定 `machine` 或機器表不存在 → 預設本機(向後相容)

## 驗證

```bash
bash scripts/dispatch/machines.sh validate ~/.config/gsd-addon/machines.json
bash scripts/dispatch/machines.sh validate ~/.config/gsd-addon/machines.json --list
```

檢查項目:JSON 格式有效、所有 ssh 類型 machine 的 `ssh_key` 路徑存在(解析 `~`)、
`ssh_key` 權限 chmod 600、無硬編碼密碼/credential。

## 🔒 SSH Key 安全

- **不要把 ssh key commit 進 repo**;`machines.json` 存的是 key 路徑,不是 key 內容
- 確保 `~/.ssh/*.pem` 在 `.gitignore`(或至少不在任何 git repo 內)
- key 權限:600(`machines.sh validate` 會自動修正)

## 工作流進度追蹤

每份 workflow 產出 `workflow-state.json`(per-step status / exit_code / session_id /
machine),加上 Phase 9/10 的 manifest + event YAML,形成多機器派工的統一審計軌跡。

## 未來擴展(Phase 18+)

- 真實 SSH dispatch driver(`ssh <host> "cd <TARGET_DIR> && gsd-dispatch ..."`)
- `hermes peer add` 跨機器 agent messaging + `hermes peer dm`
- `hermes kanban` 跨機器狀態追蹤

## 測試

`tests/test-hermes-workflow.sh` 涵蓋 machine routing 3 個 case:
localhost(本機派工成功)、oracle-mcp-tunnel(ssh → dry-run)、未指定(預設本機)。