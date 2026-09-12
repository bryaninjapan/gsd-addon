---
phase: 19
plan: 01
status: complete
key-files:
  created:
    - .planning/phases/19-real-hermes-dispatch-verification/19-01-VERIFICATION.md
  modified:
    - tests/test-gsd-dispatch-hermes.sh
    - scripts/gsd-dispatch-finalize.sh
requirements-completed:
  - 19.2-empty-output-failure
  - 19.2-telegram-alert-on-failure
  - 19.2-finalize-failure-inference
  - 18-verification-empty-output-regression
coverage:
  - id: 19.2-empty-output
    description: 空輸出失敗路徑 — dispatch_rc=1 在 manifest write 前設定;manifest status=failed/exit_code=1;process exit 1
    requirement: 19.2-empty-output-failure
    verification:
      - kind: unit
        ref: bash tests/test-gsd-dispatch-hermes.sh (section 7, 4 assertions; total 17/17 PASS)
        status: pass
      - kind: integration
        ref: hermetic stub CHAT_EMPTY=1 dispatch → RC=1 + manifest exit_code:1/status:failed/finalized:false/runtime:hermes
        status: pass
    human_judgment: false
  - id: 19.2-telegram-alert
    description: Telegram alert 失敗分支被觸發(✗ [hermes] ... 失敗)且成功分支(✓)對照成立(stub send capture)
    requirement: 19.2-telegram-alert-on-failure
    verification:
      - kind: integration
        ref: stub send-log capture — CHAT_EXIT=3 → "✗ [hermes] Phase 19 execute 失敗 (exit 3)" + no ✓; CHAT_EXIT=0 → "✓ [hermes] ... 完成"
        status: pass
    human_judgment: false
  - id: 19.2-finalize-failure
    description: gsd-dispatch-finalize --dry-run 對失敗 manifest 推斷 final_status: failed + error_detected event
    requirement: 19.2-finalize-failure-inference
    verification:
      - kind: integration
        ref: scripts/gsd-dispatch-finalize.sh --project <fixture> --dry-run → final_status: failed + error_detected (error_type: exit_3); success contrast → final_status: success
        status: pass
    human_judgment: false
  - id: 18-verification-open-item
    description: Phase 18 VERIFICATION open item — empty-output 失敗路徑回歸測試(CHAT_EMPTY stub mode)
    requirement: 18-verification-empty-output-regression
    verification:
      - kind: unit
        ref: tests/test-gsd-dispatch-hermes.sh section 7 (4/4 PASS) + 13 existing zero-regression = 17/17
        status: pass
    human_judgment: false
---

# Phase 19 — Plan 19-01 Summary (Wave 1: Error Path)

**Status: COMPLETE** — Task 1 + Task 2 both done, all verification passed.

## What was built

| File | Action | Purpose |
|------|--------|---------|
| `tests/test-gsd-dispatch-hermes.sh` | 修改 | stub hermes 加 `CHAT_EMPTY` 模式 + section 7（4 個 empty-output 失敗路徑 assertions） |
| `scripts/gsd-dispatch-finalize.sh` | 修改（mode only） | `chmod +x` — 修復缺少 executable bit（直接路徑呼叫失敗；見 Deviations） |
| `.planning/phases/19-.../19-01-VERIFICATION.md` | 新建 | Wave 1 驗證證據（8/8 檢查 + manifest/event YAML 原始輸出） |

## Tasks

- **Task 1** ✅ — `CHAT_EMPTY` stub mode + section 7 回歸測試。套件 **17/17 PASS**（原 13 + 新增 4），commit `097c106`。
- **Task 2** ✅ — 三條失敗路徑端到端驗證（全部 hermetic：stub hermes + temp HOME + fixture git repo，不觸碰真實 ~/.hermes / 不呼叫真實 API / 不指向 live repo）：
  1. 空輸出路徑：process exit 1、manifest `exit_code:1`/`status:failed`/`finalized:false`/`runtime:hermes`
  2. Telegram 失敗分支（stub send 捕獲 `✗ [hermes] ... 失敗 (exit 3)`，無 ✓）+ 成功對照（✓）→ 8/8 PASS
  3. finalize `--dry-run` 推斷 `final_status: failed` + `error_detected`（成功對照 `final_status: success`）
  - commit `7814980`。回歸：hermes 17/17、finalize 12/12。

## Human checkpoint (deferred to Wave 2)

- **真實 Telegram 投遞**無法自動化（第三方服務）— 19-01 僅驗證 stub 的 `send` 分支參數建構。真實投遞確認由 19-02 Task 3 真實派工執行時進行（人工檢查 Telegram 是否收到）。

## Deviations

- **[deviation] `scripts/gsd-dispatch-finalize.sh` 缺 executable bit**（`-rw-r--r--`）。plan 的 verify 命令以直接路徑呼叫（`"$REPO/scripts/gsd-dispatch-finalize.sh"`），因權限失敗；既有測試皆以 `bash` 呼叫故未暴露。修復：`chmod +x`（無內容改動，與 sibling scripts 一致、使 plan 命令原樣可跑）。已記錄並隨 Task 2 commit。

## Conflicts / PLAN-GATE

- 無。

## Verify commands

```bash
bash tests/test-gsd-dispatch-hermes.sh          # 期望 17/17 PASS
bash tests/test-gsd-dispatch-finalize.sh        # 期望 12/12 PASS (regression)
```