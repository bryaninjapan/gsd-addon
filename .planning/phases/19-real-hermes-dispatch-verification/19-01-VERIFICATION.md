---
phase: 19
wave: 1
status: passed
passed_count: 8
failed_count: 0
verified_date: 2026-09-13
---

# Phase 19 Wave 1 Verification Report (Error Path)

**Goal:** 驗證 `gsd-dispatch-hermes.sh` 的失敗路徑端到端運作（hermetic，stub hermes，無真實 API 呼叫），並補上 Phase 18 遺留的 empty-output 失敗路徑回歸測試。

**Scope:** 全部 hermetic — stub hermes on PATH + temp HOME + fixture git repo。不觸碰真實 `~/.hermes`、不呼叫真實 hermes/API、不指向 live repo。

## Success Criteria Verification

### ✅ Criterion 1: Empty-output failure path (dispatch_rc=1 before manifest write)

**Requirement:** 空輸出路徑：script 在 manifest write 前設 `dispatch_rc=1`，manifest `status=failed, exit_code=1`，process exit 1
**Verification Method:** stub `CHAT_EMPTY=1 CHAT_EXIT=0` 真實執行（非 dry-run） + 自動化回歸測試
**Status:** PASS

- 回歸測試 `tests/test-gsd-dispatch-hermes.sh` section 7（4 assertions）: **17/17 PASS** ✓
  - `empty-output: exit 0 + no output → process exit 1 with FAIL message` ✓
  - `empty-output: manifest exit_code=1 + status=failed` ✓
  - `empty-output: timing contract — exit 1 + manifest exit_code:1/status:failed hold together` ✓
  - `empty-output: soldier log written with ≤1 byte` ✓
- 端到端（獨立 hermetic 驗證 block）: process exit code = **1** ✓
- manifest `"exit_code": 1`、`"status": "failed"`、`"finalized": false`、`"runtime": "hermes"`（失敗也照樣記錄）✓
- 時序契約可觀察結果成立：DISPATCH_RC=1 在 `write_manifest_end` 之前設定（manifest 無 `dispatch_rc` 欄位，以 exit_code/status/process exit 三者同時成立驗證）✓

原始 manifest 內容：
```json
{
  "dispatch_id": "19-20260913-085300-7654",
  "project": "/tmp/gsd-errpath-fixture.TV8sTg",
  "phase": "19",
  "mode": "execute",
  "model": "agnes-2.5-flash",
  "variant": "high",
  "runtime": "hermes",
  "timestamp_start": "2026-09-12T23:53:00Z",
  "soldier_log": ".planning/soldier-logs/phase-19-20260913-085300-7654.log",
  "debug_log": "",
  "git_before": "no-git",
  "status": "failed",
  "finalized": false,
  "timestamp_end": "2026-09-12T23:53:00Z",
  "duration_seconds": 0,
  "exit_code": 1,
  "runtime_session_id": "ses_unknown-1789257180",
  "git_after": "no-git",
  "summary_md": ""
}
```

---

### ✅ Criterion 2: Telegram alert failure branch (+ success contrast)

**Requirement:** Telegram alert 在失敗時正常發送；成功分支對照成立
**Verification Method:** 捕獲式 stub（`send` 分支把 argv 寫入 `$SEND_LOG`）
**Status:** PASS

- `CHAT_EXIT=3` dispatch → `send.log` 捕獲：`send --to telegram ✗ [hermes] Phase 19 execute 失敗 (exit 3)`，且**無** `✓` 完成訊息 ✓
- 成功對照（`$FIX2`, `CHAT_EXIT=0 CHAT_SESSION=yes`）→ `send.log` 追加：`send --to telegram ✓ [hermes] Phase 19 execute 完成 (session 20260904_stub_8002)` ✓

```
send --to telegram ✗ [hermes] Phase 19 execute 失敗 (exit 3)
send --to telegram ✓ [hermes] Phase 19 execute 完成 (session 20260904_stub_8002)
```

⚠️ **Human checkpoint**: 真實 Telegram 投遞無法自動化（第三方服務）。stub 已驗證 `send` 分支的參數建構正確；真實投遞由 Wave 2 真實派工執行時人工確認（見 19-02-VERIFICATION.md）。

---

### ✅ Criterion 3: finalize failure inference

**Requirement:** finalize.sh 正確推斷失敗狀態（final_status: failed + error_detected event）
**Verification Method:** `gsd-dispatch-finalize.sh --project <fixture> --dry-run`
**Status:** PASS

- 失敗 manifest（exit_code=3）→ `final_status: failed` ✓
- `error_detected` event：`error_type: exit_3`、`playbook_applies: 4-dispatch-failure-diagnosis` ✓
- 成功 manifest（exit_code=0）→ `final_status: success` ✓（`dispatch_end.final_status` 正確）

失敗 manifest 的 event YAML（節錄）：
```yaml
dispatch:
  id: 19-20260913-085300-7772
  runtime: hermes
  opencode_session_id: 20260904_stub_7839
  ...
  exit_code: 3
  final_status: failed
events:
- timestamp: '2026-09-12T23:53:00Z'
  type: dispatch_start
  mode: execute
- timestamp: '2026-09-12T23:53:01Z'
  type: error_detected
  error_type: exit_3
  playbook_applies: 4-dispatch-failure-diagnosis
- timestamp: '2026-09-12T23:53:01Z'
  type: dispatch_end
  final_status: failed
```

成功 manifest 的 event YAML（節錄）：
```yaml
dispatch:
  id: 19-20260913-085301-7936
  runtime: hermes
  opencode_session_id: 20260904_stub_8002
  exit_code: 0
  final_status: success
events:
- timestamp: '2026-09-12T23:53:01Z'
  type: dispatch_end
  final_status: success
```

---

## 驗證命令

自包含 hermetic 驗證 block 已作為腳本執行（stub hermes heredoc + temp HOME + fixture git repo + cleanup trap），共 **8/8 檢查全 PASS**：

```bash
REPO="$(git rev-parse --show-toplevel)"
STUB_BIN="$(mktemp -d /tmp/gsd-errpath-stub.XXXXXX)"
# ... stub hermes（chat 支援 CHAT_EMPTY/CHAT_EXIT/CHAT_SESSION；send 寫入 $SEND_LOG）...
export PATH="$STUB_BIN:$PATH"
FIX_HOME="$(mktemp -d /tmp/gsd-errpath-home.XXXXXX)"
FIX="$(mktemp -d /tmp/gsd-errpath-fixture.XXXXXX)"   # git init + ROADMAP Phase 19

# 1) 空輸出失敗
OUT="$( cd "$FIX" && HOME="$FIX_HOME" TARGET_DIR="$FIX" MODE=execute \
  CHAT_EMPTY=1 CHAT_EXIT=0 bash "$REPO/scripts/gsd-dispatch-hermes.sh" 19 2>&1 )"
RC=$?   # → 1
MANIFEST="$(ls -t "$FIX"/.planning/soldier-logs/phase-19-*-manifest.json | head -1)"
grep -q '"exit_code": 1' "$MANIFEST" && grep -q '"status": "failed"' "$MANIFEST"
grep -q '"runtime": "hermes"' "$MANIFEST" && grep -q '"finalized": false' "$MANIFEST"

# 2) Telegram 失敗分支 + 立即 finalize
SEND_LOG="$FIX_HOME/send.log"
( cd "$FIX" && HOME="$FIX_HOME" TARGET_DIR="$FIX" MODE=execute CHAT_EXIT=3 \
  SEND_LOG="$SEND_LOG" bash "$REPO/scripts/gsd-dispatch-hermes.sh" 19 >/dev/null 2>&1 )
grep -q "✗ \[hermes\].*失敗 (exit 3)" "$SEND_LOG" && ! grep -q "✓" "$SEND_LOG"
"$REPO/scripts/gsd-dispatch-finalize.sh" --project "$FIX" --dry-run | grep -q 'final_status: failed'
"$REPO/scripts/gsd-dispatch-finalize.sh" --project "$FIX" --dry-run | grep -q 'error_detected'

# 3) 成功分支對照（另一 fixture）
FIX2="$(mktemp -d /tmp/gsd-errpath-fixture2.XXXXXX)"
( cd "$FIX2" && HOME="$FIX_HOME" TARGET_DIR="$FIX2" MODE=execute CHAT_EXIT=0 CHAT_SESSION=yes \
  SEND_LOG="$SEND_LOG" bash "$REPO/scripts/gsd-dispatch-hermes.sh" 19 >/dev/null 2>&1 )
grep -q "✓ \[hermes\].*完成" "$SEND_LOG"
"$REPO/scripts/gsd-dispatch-finalize.sh" --project "$FIX2" --dry-run | grep -q 'final_status: success'
```

（驗證 block 加了 `trap 'rm -rf "$STUB_BIN" "$FIX_HOME" "$FIX" "$FIX2"' EXIT` — PLAN-CHECK I2 建議，避免 /tmp residue。）

## 套件回歸

| 套件 | 結果 |
|------|------|
| `tests/test-gsd-dispatch-hermes.sh` | **17/17 PASS**（原 13 + 新增 4 empty-output）✓ |
| `tests/test-gsd-dispatch-finalize.sh` | **12/12 PASS** ✓ |

## 執行期間發現並處理

- **`scripts/gsd-dispatch-finalize.sh` 缺少 executable bit**（`-rw-r--r--`，其他所有 dispatch scripts 皆 `-rwxr-xr-x`）。plan 的 verify 命令以直接路徑呼叫，因權限失敗。已 `chmod +x` 修復（無內容改動，[deviation] 記錄於 SUMMARY）。既有測試以 `bash` 呼叫故未暴露此問題。