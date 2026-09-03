# Hermes 運行時指南（實驗性）

**Status**: Experimental — Phase 17 交付(13.1/13.2)。個人 opt-in 運行時,不推廣為預設
(CONTEXT D2);opencode 仍是預設運行時。

## 這是什麼

Hermes = **Nous Research Hermes Agent v0.20.6+**(`hermes-agent.nousresearch.com`,
CLI 位於 `~/.local/bin/hermes`)。它**沒有**「工作流語言」;分散式能力由真實原語提供:
`hermes chat` / `hermes cron` / `hermes kanban` / `hermes peer` / `hermes send`。

gsd-addon 的集成方式:`RUNTIME=hermes` opt-in → `scripts/dispatch/hermes.cjs` 適配器
包裝 `hermes chat`,其餘派工生命週期(timeout / idle watcher / manifest / liveness /
audit)與 opencode 完全共用。

## 安裝前置

```bash
hermes --version   # Hermes Agent v0.20.6+
```

未安裝時 `RUNTIME=hermes` 會 fail-fast(exit 127)並印 HINT;不影響預設 opencode 派工。

## 單次派工

```bash
RUNTIME=hermes MODE=execute ./scripts/gsd-dispatch.sh 17
gsd-dispatch-hermes 17        # 安裝後的快捷 wrapper
```

背後呼叫(由 `hermes.cjs dispatch` 執行):

```bash
hermes chat --query-file <prompt-file> -m <model> --in <dir> \
  --oneshot --quiet --source tool --yolo --run-budget <secs> --reasoning <level>
```

| 旗標 | 為什麼 |
|------|--------|
| `--query-file` | 安全傳遞任意長 prompt(RESEARCH D2) |
| `--oneshot --quiet --source tool` | 避免 TTY spinner 污染 soldier log / idle watcher |
| `--yolo` | 自動執行工具;否則停在 approval 提示被 idle watcher 判 125 |
| `--run-budget <secs>` | 與外層硬超時同值,double-safety |
| `--reasoning <level>` | VARIANT 映射:`minimal→low`、`high→medium`、`max→max` |

### Session 追蹤

`hermes.cjs` 從 stdout 捕獲 `session_id:` 並印 `HERMES_SESSION_ID=<id>`;gsd-dispatch.sh
把它寫進 manifest 的 `runtime_session_id`(additive 欄位,opencode 不變)。`hermes.chat`
輸出 `session_id: 20260903_165737_e08e54` 這種格式(無 `ses_` 前綴)。

### Exit-code 契約

`RUNTIME=hermes` 保留 0/124/125:`run_with_timeout` 超時 → SIGTERM → hermes.cjs
殺整個 process group → 143 → 映射 124(硬超時)/ 125(idle)。Hermes 未安裝 → 127(fail-fast)。

## 複雜工作流(條件 / 平行 / 重試)

自包含 JSON DAG runner(零依賴,不需 kanban daemon):

```bash
node scripts/dispatch/hermes.cjs workflow workflows/phase-chain.json --in . --dry-run
node scripts/dispatch/hermes.cjs workflow workflows/phase-chain.json --in . --phases 11,12,13
```

Step 支援:`action`(`dispatch` / `check_file` / `send_telegram`)、`depends_on`、
`when`(`file_exists` / `file_not_exists` / `exit_code_last_step`)、`retry {max, backoff_ms}`、
`machine`。`parallel` 陣列定義平行 batch。輸出 `workflow-state.json`(per-step 進度)。
範本:5 個在 `workflows/`(phase-chain、failure-recovery、cost-optimized-night、verify-gate、parallel-waves)。

## 排程與成本優化(凌晨派工)

```bash
hermes cron create "0 2 * * *" \
  "RUNTIME=hermes VARIANT=minimal gsd-dispatch <phase>" \
  --deliver telegram --model <cheap> --workdir <TARGET_DIR>
```

注意:`hermes cron` 只在 gateway 運行時生效(`hermes cron status`;launchd 監督)。

## 多機器協調

`machines.json`(`~/.config/gsd-addon/machines.json`)定義機器表;工作流 step 可指定
`machine`。`type: local` → 本機派工;`type: ssh` → SSH scaffold(Phase 17 dry-run,
真實 VM 派工為 Phase 18+ checkpoint)。見 [MACHINES-GUIDE](./MACHINES-GUIDE.md)。

## 監控與告警

`RUNTIME=hermes` 派工完成/失敗時,gsd-dispatch.sh 內建 alert hook 自動發 telegram:

```bash
# 預設啟用;關閉:
HERMES_ALERT_ENABLED=0 RUNTIME=hermes MODE=execute ./scripts/gsd-dispatch.sh 17
```

```bash
hermes send --to telegram "<message>"   # 已在機器上配置 telegram 目標
hermes monitoring status                # OTLP(預設關閉)
```

## 真實原語速查

| 需求 | 原語 |
|------|------|
| 單次無頭派工 | `hermes chat -q <prompt> --oneshot --quiet --source tool --yolo` |
| 條件 / 平行 / 重試(原生重) | `hermes kanban swarm` / `task depend` / `daemon --failure-limit N` |
| 凌晨排程 | `hermes cron create "<cron>" "<cmd>" --deliver telegram` |
| 多機器 | `hermes peer add <name> --url <host> --key <key>` + `hermes peer dm` |
| 告警 | `hermes send --to telegram "<msg>"` |