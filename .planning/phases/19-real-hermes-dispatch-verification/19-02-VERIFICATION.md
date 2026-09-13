---
phase: 19
wave: 2
status: passed
passed_count: 14
failed_count: 0
verified_date: 2026-09-13
---

# Phase 19 Wave 2 Verification Report (Real Dispatch + Finalize Integration)

**Goal:** 用**真實 hermes binary**（v0.21.2，已安裝）對**可丟棄 fixture 專案**執行真實端到端派工（MODE=plan/execute/verify），驗證 manifest 記錄、exit codes 轉發、session ID 捕獲，並驗證 `gsd-dispatch-finalize` 正確讀取 hermes manifest、產生 event YAML、記錄 git before/after。

**Scope:** 真實 `hermes chat` API 呼叫（agnes-2.5-flash, VARIANT=minimal），target 為 disposable fixture git repo（非 live gsd-addon）。失敗狀態對照用 stub hermes（CHAT_EXIT=3，hermetic）。

## Success Criteria Verification

### ✅ Criterion 1: Real hermes dispatch (MODE=plan/execute/verify) all exit 0

**Requirement:** 真實 hermes 三 mode dispatch 全部 exit 0
**Verification Method:** 真實 `hermes chat`（`--query-file ... --oneshot --quiet --source tool --yolo --run-budget 3600 --reasoning low`）
**Status:** PASS

| MODE | exit code | 產出 artifact | 備註 |
|------|-----------|---------------|------|
| plan | **0** | `19-01-PLAN.md` | — |
| execute | **0** | `19-01-SUMMARY.md` | 士兵自動 commit 2 個（b208455, 55184b4） |
| verify | **0** | `19-VERIFICATION.md` | — |

### ✅ Criterion 2: Manifest records `runtime: hermes` + non-sentinel `runtime_session_id` (3/3)

**Requirement:** 每個 manifest 含 `runtime: "hermes"` 且 `runtime_session_id` 非空、非 `ses_unknown-*` 哨兵
**Verification Method:** python3 JSON 解析三個 manifest + plan Verify loop（`TOTAL>=3 && N>=1`）
**Status:** PASS（TOTAL=3, N(non-sentinel)=**3**）

```
plan    session_id: 20260913_085838_9649a9
execute session_id: 20260913_090044_96ec1a
verify  session_id: 20260913_090331_1eb65d
```

三個 manifest 的 `runtime_session_id` 皆為真實 hermes session（格式 `YYYYMMDD_HHMMSS_xxxxxx`），**無一**是 `ses_unknown-*` 哨兵。

### ✅ Criterion 3: Exit codes forwarded correctly

**Requirement:** exit codes 正確轉發（成功 exit 0；實測 manifest exit_code 對應）
**Verification Method:** 記錄每次 dispatch 的 `$?` 並與 manifest `exit_code` 對照
**Status:** PASS

| MODE | 實際 `$?` | manifest `exit_code` | manifest `status` |
|------|-----------|----------------------|-------------------|
| plan | 0 | 0 | completed |
| execute | 0 | 0 | completed |
| verify | 0 | 0 | completed |

### ✅ Criterion 4: Session ID capture (RESULT grep primary path)

**Requirement:** RESULT grep 或 agent.log fallback 二路徑中至少一路成功
**Verification Method:** 從第一個 soldier log grep `(session_id:|Session:)[:space:]+...`
**Status:** PASS — RESULT grep 主路徑成功：

```
$ grep -m1 -oE '(session_id:|Session:)[[:space:]]+[A-Za-z0-9_-]+' .../phase-19-20260913-085837-13812.log
session_id: 20260913_085838_9649a9
```

與 manifest `runtime_session_id` 完全一致。agent.log fallback（`platform=cli` turns 存在，`~/.hermes/logs/agent.log` 有 2 個）未觸發即被主路徑滿足。

### ✅ Criterion 5: finalize reads hermes manifest → event YAML (success)

**Requirement:** `gsd-dispatch-finalize --dry-run` 產生 event YAML：`runtime: hermes`、`opencode_session_id` 帶真 session、`final_status` 正確
**Verification Method:** `./scripts/gsd-dispatch-finalize.sh --project "$FIX_SUCCESS" --dry-run`
**Status:** PASS

```yaml
dispatch:
  id: 19-20260913-090330-16533
  runtime: hermes
  opencode_session_id: 20260913_090331_1eb65d
  phase: '19'
  mode: verify
  exit_code: 0
  final_status: success
events:
- timestamp: '2026-09-13T00:03:30Z'
  type: dispatch_start
  mode: verify
- timestamp: '2026-09-13T00:03:30Z'
  type: golden_path_stage_start
  stage: 7-verify
- timestamp: '2026-09-13T00:04:47Z'
  type: dispatch_end
  final_status: success
```

`dispatch.opencode_session_id` = 真實 `runtime_session_id`（finalize 優先讀 hermes 欄位，L132-137）。成功狀態含 `dispatch_start`/`golden_path_stage_start`/`dispatch_end` events。

### ✅ Criterion 6: finalize failure inference (contrast)

**Requirement:** 失敗狀態 `final_status: failed` + `error_detected`
**Verification Method:** 新造 CHAT_EXIT=3 失敗 fixture（stub hermes，真實 session，符合 PLAN-CHECK I1 建議）→ `--dry-run`
**Status:** PASS

```yaml
dispatch:
  id: 19-20260913-090527-17954
  runtime: hermes
  opencode_session_id: 20260913_stubfail_18022
  exit_code: 3
  final_status: failed
events:
- timestamp: '2026-09-13T00:05:27Z'
  type: error_detected
  error_type: exit_3
  playbook_applies: 4-dispatch-failure-diagnosis
- timestamp: '2026-09-13T00:05:27Z'
  type: dispatch_end
  final_status: failed
```

失敗 fixture 同時再驗證 Telegram 失敗分支（stub send capture）：`✗ [hermes] Phase 19 execute 失敗 (exit 3)`，無 `✓`。PASS。

### ✅ Criterion 7: git before/after valid SHAs

**Requirement:** `git_before`/`git_after` 皆為有效 commit SHA
**Verification Method:** python3 `git rev-parse --verify <sha>^{commit}` on all 3 success manifests
**Status:** PASS（3/3 manifests 皆有效 40-char SHA）

```
OK phase-19-20260913-085837-13812-manifest.json: git_before/git_after valid
OK phase-19-20260913-090043-14960-manifest.json: git_before/git_after valid
OK phase-19-20260913-090330-16533-manifest.json: git_before/git_after valid
```

**Git log 增長（best-effort，已成立）**：execute manifest `git_before=b6bab358 → git_after=b208455`（不同 SHA），`git log b6bab358..b208455` 顯示士兵新增 2 個 commit：
```
b208455 docs(19-01): add phase execution summary
55184b4 fix(phase-19): add fixture phase for hermes runtime verification
```

### ✅ Criterion 8: Non-dry-run finalize write + finalized stamp

**Requirement:** 非 dry-run 產出 `.planning/dispatch-logs/phase-19-*.yaml` + manifest `finalized: true`
**Verification Method:** 對成功 fixture 跑真實 finalize
**Status:** PASS

```
✓ 已寫入 .planning/dispatch-logs/phase-19-20260913-090330-16533.yaml (manifest 標記 finalized:true)
```

- `ls "$FIX/.planning/dispatch-logs/"` → `phase-19-20260913-090330-16533.yaml` ✓
- 選中 manifest `finalized: True | status: completed | exit_code: 0` ✓

### ✅ Criterion 9: Telegram alert (real, human checkpoint)

**Requirement:** 真實 Telegram 投遞驗證 — 確認 hermes 真實 dispatch 後 Telegram alert 正常送出
**Verification Method:** script 在成功時呼叫 `hermes send --to telegram "✓ [hermes] Phase 19 <mode> 完成 (session ...)"`（失敗時 `✗` 訊息）；失敗時 log 追加 `⚠️ hermes telegram alert failed`（L252/254）
**Status:** PASS（CLI 層）— 三個真實 dispatch 的 soldier logs 皆**無** `telegram alert failed` 警告，即 `hermes send` 三次皆 exit 0。

> ⚠️ **Human checkpoint**: 實際 Telegram 訊息的第三方投遞無法由自動化確認。`hermes send --to telegram` 於 3 次真實 dispatch（plan/execute/verify）皆 exit 0（無失敗警告）；**需人工確認 Telegram 是否收到「✓ [hermes] Phase 19 ... 完成」訊息**。

---

## 驗證命令（Task 3 Verify loop）

```bash
FIX="$(cat /tmp/gsd-19-fix-path)"
N=0; TOTAL=0
for m in "$FIX"/.planning/soldier-logs/phase-19-*-manifest.json; do
  TOTAL=$((TOTAL+1))
  grep -q '"runtime": "hermes"' "$m" && echo "PASS: runtime=hermes in $(basename "$m")"
  if python3 -c "import json,sys;m=json.load(open('$m'));assert m['runtime_session_id'] and not m['runtime_session_id'].startswith('ses_unknown')" 2>/dev/null; then
    N=$((N+1))
  fi
done
echo "TOTAL=$TOTAL N(non-sentinel session)=$N"
[[ $TOTAL -ge 3 ]] && [[ $N -ge 1 ]] && echo "PASS: verify loop (>=3 manifests, >=1 real session)"
# 輸出: TOTAL=3 N=3 PASS
```

## 驗證命令（Task 4）

```bash
./scripts/gsd-dispatch-finalize.sh --project "$FIX_SUCCESS" --dry-run | grep -q 'runtime: hermes'     # PASS
./scripts/gsd-dispatch-finalize.sh --project "$FIX_SUCCESS" --dry-run | grep -q 'final_status: success' # PASS
./scripts/gsd-dispatch-finalize.sh --project "$FIX_FAILURE" --dry-run | grep -q 'final_status: failed'  # PASS
./scripts/gsd-dispatch-finalize.sh --project "$FIX_FAILURE" --dry-run | grep -q 'error_detected'        # PASS
python3 - "$FIX" <<'PY'
import json, glob, subprocess, sys
fix = sys.argv[1]
mp = sorted(glob.glob(fix + "/.planning/soldier-logs/phase-19-*-manifest.json"), reverse=True)[0]
m = json.load(open(mp))
for f in ("git_before", "git_after"):
    sha = m.get(f)
    assert sha and len(sha) == 40, (f, sha)
    subprocess.run(["git", "-C", fix, "rev-parse", "--verify", sha + "^{commit}"],
                   check=True, capture_output=True)
    print("OK: %s = %s" % (f, sha))
PY
# 輸出: OK git_before / OK git_after (全部 manifests 通過)
```

## 套件回歸

| 套件 | 結果 |
|------|------|
| `tests/test-gsd-dispatch-hermes.sh` | **17/17 PASS** ✓ |
| `tests/test-gsd-dispatch-finalize.sh` | **12/12 PASS** ✓ |

## 執行環境

- hermes: **Hermes Agent v0.21.2** (2026.9.11) — `/Users/bryan/.local/bin/hermes`
- model: `agnes-2.5-flash`（`~/.hermes/config.yaml` default，VARIANT=minimal → REASONING=low）
- fixture: `/tmp/gsd-real-hermes.kkWwS1`（成功）、`/tmp/gsd-real-hermes-fail.uEa4HW`（失敗，stub）
- `~/.hermes/logs/agent.log`: 有 2 個 `platform=cli` turns（fallback 可行但未觸發，主路徑 RESULT grep 已成功）

## 已知結果 / 說明

- 三個真實 dispatch 全部 exit 0 → 成功路徑驗證完整；失敗路徑（exit 3 / empty-output）已由 Wave 1（19-01）與本 wave 的 failure contrast fixture 驗證。
- 真實 Telegram 投遞為 human checkpoint（見 Criterion 9）— 待人工確認。