# GSD Addon Development Workflow

---

## 🚀 使用 gsd-dispatch 執行 Phase (新手必讀)

### 快速開始

**從 Claude Code 執行 Phase：**

```bash
# 執行 Phase 11
/gsd-dispatch MODE=execute PHASE=11

# 執行 Phase 16（便宜模式）
/gsd-dispatch MODE=execute PHASE=16 VARIANT=minimal

# 執行 Phase 16.1 (子版本)
/gsd-dispatch MODE=execute PHASE=16.1
```

### MODE 是必須的

`gsd-dispatch` 要求 `MODE` 環境變數必須明確設定，**沒有預設值**：

| MODE | 用途 |
|------|------|
| `research` | 研究 phase 實現方式 |
| `plan` | 規劃 phase（生成 PLAN.md） |
| `check` | 檢查 PLAN.md 品質 |
| `revise` | 修訂 PLAN.md |
| `execute` | 執行 PLAN.md（最常用） |
| `code-review` | 審查已執行的 commits |
| `verify` | 驗證完成標準 |

**常見錯誤**：
```bash
# ❌ 會報錯
./scripts/gsd-dispatch.sh 11

# ✅ 正確
MODE=execute ./scripts/gsd-dispatch.sh 11
```

### 完整操作流程

```bash
# 1. 規劃 phase
MODE=plan ./scripts/gsd-dispatch.sh 16

# 2. 檢查計劃品質
MODE=check ./scripts/gsd-dispatch.sh 16

# 3. 如果有問題，修訂
MODE=revise ./scripts/gsd-dispatch.sh 16

# 4. 執行計劃
MODE=execute ./scripts/gsd-dispatch.sh 16

# 5. 審查 commits
MODE=code-review ./scripts/gsd-dispatch.sh 16

# 6. 驗證完成標準
MODE=verify ./scripts/gsd-dispatch.sh 16
```

### 日誌位置

Dispatch 執行的 log 會存在：
```
.planning/soldier-logs/phase-N-YYYYMMDD-HHMMSS.log
```

檢查執行進度：
```bash
tail -f .planning/soldier-logs/phase-16-*.log
```

### Claude Code Integration

gsd-dispatch 已註冊為 Claude Code Skill，在任何 Claude Code session 中都可使用：

```
/gsd-dispatch MODE=execute PHASE=16
```

**優點**：
- 無需輸入完整路徑
- 自動環境偵測
- 與 Claude Code 上下文集成

**詳細指南**: 見 [GSD-DISPATCH-QUICK-GUIDE.md](./GSD-DISPATCH-QUICK-GUIDE.md)

### Runtime 特定腳本（Phase 18 起）

Phase 18 把派工腳本拆分為 runtime 專用版本。`gsd-dispatch.sh` 是 shim（路由器），
實際派工邏輯在 `gsd-dispatch-opencode.sh`（opencode）與 `gsd-dispatch-hermes.sh`（hermes）。

```bash
# 方式 A：shim（RUNTIME 環境變數路由，預設 opencode）
RUNTIME=opencode MODE=execute ./scripts/gsd-dispatch.sh 16
RUNTIME=hermes MODE=execute ./scripts/gsd-dispatch.sh 16

# 方式 B：直接呼叫 runtime 特定腳本（推薦，行為最明確）
MODE=execute ./scripts/gsd-dispatch-opencode.sh 16
MODE=execute ./scripts/gsd-dispatch-hermes.sh 16

# 方式 C：已安裝的全局命令
gsd-dispatch-opencode 16        # 需先設 MODE
gsd-dispatch-hermes 16          # Phase 17 遺產，硬編碼 MODE=execute
```

> RUNTIME 值不是 `hermes` 時一律路由到 opencode（含拼寫錯誤，by design）。

---

## Q: 如果修改 gsd-addon，需要重新安裝嗎？

**A: 取決於修改位置和環境。**

---

## 修改場景

### 場景 1: 本地開發 (推薦方式)

**情況**: 在 `~/Documents/gsd-addon` 修改程式碼，準備測試

**流程**:
```bash
cd ~/Documents/gsd-addon

# 1. 修改程式碼
# vim gsd-test/engine/workflow_engine.py
# vim gsd-test/workflows/booking-e2e.workflow.yml
# ...

# 2. 在 soapwavehealing 測試
cd ~/Documents/soapwavehealing
gsd-test --workflow booking-e2e.workflow.yml

# 3. 修改生效立即反映 ✅ (不需要重新安裝)
```

**原因**: 
- `install.sh` 安裝的是 **symlink** 或 **copy** 指向 `~/.claude/gsd-addon/`
- 如果修改 `~/Documents/gsd-addon` 本身，**本地測試直接讀取源目錄**
- 只要 `gsd-test` 指向正確的源路徑，修改立即生效

### 場景 2: 發佈到 GitHub 後

**情況**: 提交修改到 GitHub，其他人或其他機器拉取

**流程**:
```bash
# 在 ~/Documents/gsd-addon 修改
cd ~/Documents/gsd-addon
vim gsd-test/engine/workflow_engine.py

# 提交到 GitHub
git add -A
git commit -m "feat: improve workflow execution"
git push origin main

# 發佈新版本（可選）
git tag -a v1.0.1 -m "Bug fix: improve error handling"
git push origin v1.0.1

# ======================================

# 其他機器或其他項目更新
cd ~/Documents/gsd-addon
git pull origin main
bash install.sh  # ← 現在需要重新安裝，同步到 ~/.claude/gsd-addon/
```

**重新安裝的原因**:
- GitHub 上的版本 vs 本地 `~/.claude/gsd-addon/` 可能不同步
- `install.sh` 確保兩者一致

### 場景 3: 在 ~/.claude/gsd-addon/ 直接修改 (不推薦)

**情況**: 直接編輯全域安裝目錄

```bash
# ❌ 不推薦
cd ~/.claude/gsd-addon/
vim gsd-test/engine/workflow_engine.py

# 修改生效，但:
# - 本地倉庫 ~/Documents/gsd-addon 不同步
# - GitHub 上沒有記錄
# - 其他機器無法獲得修改
# - 下次 install.sh 會覆蓋修改
```

**結論**: 總是在 `~/Documents/gsd-addon` 修改，不要直接編輯 `~/.claude/gsd-addon/`

---

## 開發工作流 (推薦)

### 步驟 1: 在本地開發環境修改

```bash
cd ~/Documents/gsd-addon

# 修改源代碼
vim gsd-test/engine/workflow_engine.py
vim gsd-test/workflows/booking-e2e.workflow.yml
vim gsd-config.sh
# ... 等等
```

### 步驟 2: 在 soapwavehealing (或其他項目) 測試

```bash
cd ~/Documents/soapwavehealing

# 修改自動生效 ✅
gsd-test --workflow booking-e2e.workflow.yml

# 如果有錯，回到 ~/Documents/gsd-addon 修改並重新測試
```

### 步驟 3: 驗證沒有問題

```bash
# 1. 所有工作流都通過
gsd-test --workflow booking-e2e.workflow.yml ✅
gsd-test --workflow api-smoke.workflow.yml ✅

# 2. 命令都正常
gsd-config verify ✅
gsd-dispatch --help ✅

# 3. 其他項目也能用
cd ~/Documents/another-project
gsd-test --workflow booking-e2e.workflow.yml ✅
```

### 步驟 4: 提交到本地 git

```bash
cd ~/Documents/gsd-addon

git status  # 查看修改
git add -A  # 暫存所有修改
git commit -m "feat: improve workflow engine

- Add support for dynamic job scheduling
- Fix variable interpolation edge cases
- Update documentation

Co-Authored-By: Bryan Lee <gn01968711@gmail.com>"
```

### 步驟 5: 推送到 GitHub

```bash
git push origin main
```

### 步驟 6: 創建 release (如果是重要更新)

```bash
# 標記版本
git tag -a v1.0.1 -m "Release v1.0.1

- Improved workflow execution
- Bug fixes

Ready for production."

# 推送標籤
git push origin v1.0.1
```

### 步驟 7: 其他機器更新 (可選)

```bash
# 在其他機器/其他項目
cd ~/Documents/gsd-addon
git pull origin main
bash install.sh

# 現在 ~/.claude/gsd-addon/ 同步最新版本
```

---

## 版本管理策略

### 本地開發版本

```
~/Documents/gsd-addon/
    ↓ (修改並測試)
    ↓ 
    git commit + git push (to GitHub)
```

**特點**:
- 本地修改立即生效（無需重新安裝）
- 測試通過後提交
- 推送到 GitHub

### 全域安裝版本

```
GitHub gsd-addon repo
    ↓ (git pull)
~/.claude/gsd-addon/
    ↓ (由 install.sh 管理)
    ↓
所有項目使用此版本
```

**特點**:
- 安裝時才更新
- 所有項目共用同一版本
- 推薦定期更新 (`bash install.sh`)

---

## 修改清單

| 修改位置 | 位置 | 需要重新安裝？ | 何時同步？ |
|---------|------|-------------|---------|
| 本地開發 | `~/Documents/gsd-addon/` | ❌ 不需要 | 立即生效 |
| 全域安裝 | `~/.claude/gsd-addon/` | ❌ (自動) | 下次 install.sh |
| GitHub | repo | ✅ 需要 | git pull + install.sh |
| 其他項目 | project/.gsd-test/ | ❌ 不需要 | 立即生效 |

---

## 常見情況

### 情況 A: 修改引擎，在 soapwavehealing 測試

```bash
# 1. 修改
cd ~/Documents/gsd-addon
vim gsd-test/engine/workflow_engine.py

# 2. 測試 (自動讀取最新版本)
cd ~/Documents/soapwavehealing
gsd-test --workflow booking-e2e.workflow.yml ✅

# 3. 成功 → 提交
cd ~/Documents/gsd-addon
git add -A
git commit -m "fix: improve job dependency resolution"
git push origin main
```

**重新安裝？** ❌ 不需要

---

### 情況 B: 修改工作流定義

```bash
# 1. 修改全域工作流
cd ~/Documents/gsd-addon
vim gsd-test/workflows/booking-e2e.workflow.yml

# 2. soapwavehealing 立即看到新定義 ✅
cd ~/Documents/soapwavehealing
gsd-test --workflow booking-e2e.workflow.yml

# 3. 提交
cd ~/Documents/gsd-addon
git add gsd-test/workflows/booking-e2e.workflow.yml
git commit -m "feat: add phone validation to booking workflow"
git push origin main
```

**重新安裝？** ❌ 不需要

---

### 情況 C: 更新 GitHub，其他人要拉取

```bash
# 你的機器
cd ~/Documents/gsd-addon
git push origin main

# ======================================

# 其他人的機器
cd ~/Documents/gsd-addon
git pull origin main     # 同步代碼
bash install.sh          # 同步到全域 ~/.claude/gsd-addon/

# 現在可以用最新版本
gsd-test --workflow booking-e2e.workflow.yml ✅
```

**重新安裝？** ✅ 需要（git pull 之後）

---

### 情況 D: 同時修改多個項目的工作流

```bash
# 修改全域工作流
cd ~/Documents/gsd-addon
vim gsd-test/workflows/booking-e2e.workflow.yml

# 在 soapwavehealing 測試 ✅
cd ~/Documents/soapwavehealing
gsd-test --workflow booking-e2e.workflow.yml

# 切換到 another-project，也自動看到最新版本 ✅
cd ~/Documents/another-project
gsd-test --workflow booking-e2e.workflow.yml

# 兩個項目都用同一個全域工作流，自動同步
```

**重新安裝？** ❌ 不需要

---

## 最佳實踐

✅ **DO**:
1. 在 `~/Documents/gsd-addon` 修改
2. 立即在項目中測試（自動生效）
3. 測試通過後 commit
4. 定期 git push 到 GitHub
5. 創建 release tags (v1.0.0, v1.0.1, etc.)

❌ **DON'T**:
1. 不要直接編輯 `~/.claude/gsd-addon/`
2. 不要跳過本地測試
3. 不要在全域目錄手動修改後就以為完成
4. 不要忘記 git push（修改只在本地）

---

## 總結

| 問題 | 答案 |
|------|------|
| **修改後需要重新安裝嗎？** | ❌ 本地開發不需要；GitHub 更新需要 |
| **何時重新安裝？** | git pull 新版本後 (`bash install.sh`) |
| **本地修改何時生效？** | 立即生效（直接讀取源目錄） |
| **如何分發修改給其他人？** | git push + 他們執行 `bash install.sh` |
| **多個項目能共用修改嗎？** | ✅ 是的，全域 `~/.claude/gsd-addon/` 自動同步 |

---

**開發時在本地修改+測試，GitHub 同步時才需要重新安裝。**

---

## 派工配置傳遞

`gsd-dispatch.sh` 在派工前會解析三個配置環境變數，並以 `{{CONFIG}}` 聚合塊 + 個別佔位符注入 prompt：

| 環境變數 | 值域 | 預設 | 說明 |
|---------|------|------|------|
| `DISPATCH_DEPTH` | `quick` / `standard` / `deep` | `standard` | check/code-review 的深度配置 |
| `DISPATCH_ITERATION` | 正整數（最小 1） | 自動推斷（未設時取 phase 目錄最高版本化輸出 `*-PLAN-CHECK-<N>.md`/`*-REVIEW-<N>.md` 的 N + 1，無則 1） | 第 N 輪 check/review（revision-loop 追蹤）；驗證總是運行，但僅在 check/code-review 中有意義 |
| `DISPATCH_MAX_ITERATIONS` | 正整數 | `3` | revision-loop 上限 |

**注入機制**: `gsd-dispatch.sh` 組出 7 行 `{{CONFIG}}` 塊（`mode`/`model`/`variant`/`depth`/`iteration`/`max_iterations`/`today`），並在 `build_prompt()` 中個別代換 `{{DEPTH}}`/`{{ITERATION}}`/`{{MAX_ITERATIONS}}`/`{{CONFIG}}`。非法值（如 `DISPATCH_DEPTH=bogus`、`DISPATCH_MAX_ITERATIONS=0`）在派工前被拒絕（exit 1）。`DRY_RUN` 會印出 `DRY_RUN: DEPTH=`/`ITERATION=`/`MAX_ITERATIONS=`/`CONFIG_BLOCK_LINES=` 供驗證。

**輸出 frontmatter（與 gsd-core 相容）**:
- **check** → `{{PHASE}}-PLAN-CHECK.md`（canonical）+ `{{PHASE}}-PLAN-CHECK-{{ITERATION}}.md`（審計副本）;frontmatter 含 `status`/`blockers`/`warnings`/`info`/`iteration`/`max_iterations`;返回訊息含 `## Issues` + YAML 契約（`dimension`/`severity`/`finding`/`affected_field`/`suggested_fix`），供 gsd-core revision-loop 解析。
- **code-review** → `{{PHASE}}-REVIEW.md`（canonical,gsd-core 以 `printf "%02d"` 零填充後用確定性路徑 `REVIEW_FILE="${PHASE_DIR}/${PADDED}-REVIEW.md"` 讀取,並解析 `status:` gate）+ `{{PHASE}}-REVIEW-{{ITERATION}}.md`（審計副本）。
- **execute** → per-plan `{{PHASE}}-{{PLAN}}-SUMMARY.md`;frontmatter 採 gsd-core schema（`status: complete|halted`/`key-files`/`requirements-completed`(REQUIRED)/可選 `coverage`）。

**注意**: prompts 內對 gsd-core 的引用一律用絕對路徑 `~/.claude/gsd-core/...`（revision-loop、thinking-models-verification、thinking-models-execution、verification-patterns）。canonical REVIEW/SUMMARY 檔名依 phase 號解析——`gsd-dispatch.sh` 的 `build_prompt()` 自動零填充 `{{PHASE}}`（`printf "%02d"`），故 canonical 檔名對所有 phase（1-9 及 10+）都採零填充格式（e.g. `03-REVIEW.md`、`11-REVIEW.md`），與 gsd-core 的 PADDED 解析相符。此填充也影響 `check.md` 的輸出檔名和 `code-review.md` 的 commit-search fallback；Agent 因此會看到所有輸出都採零填充格式（Phase 3 → `03-REVIEW.md`、`03-PLAN-CHECK.md` 等），需確保 commit message 搜尋同時涵蓋零填充和未填充的形式。

---

## 派工排障與重試機制

### 什麼時候派工失敗？

派工（`gsd-dispatch`）可能在以下情況失敗：
- **參數錯誤**: 無效的 phase 編號、TARGET_DIR 不存在
- **權限問題**: 檔案無讀寫權限、OpenCode 認證過期
- **網路問題**: OpenCode 伺服器暫時故障、curl 連線超時
- **超時**: 派工耗時超過 3600s (opencode) 或 5s (curl 檢查)

### 啟用重試機制

派工內建智能重試機制，可在失敗時自動重試（最多 3 次）。

**啟用方式**:
```bash
# 預設（無重試）
gsd-dispatch <phase>

# 啟用重試（自動重試最多 3 次）
RETRY=true gsd-dispatch <phase>
```

### 重試策略

| 失敗類型 | 自動重試？ | 理由 |
|---------|----------|------|
| 參數錯誤 (usage/arg) | ❌ | 快速失敗，允許修正 |
| 權限錯誤 (permission denied) | ❌ | 環境配置問題，重試無效 |
| 用户中斷 (Ctrl+C) | ❌ | 用户明確中止 |
| 超時 (exit 124) | ✅ | 暫時故障，可能恢復 |
| OpenCode 伺服器錯誤 (err_xxxxxxxx) | ✅ | 伺服器暫時故障 |
| 網路失敗 (curl failed) | ✅ | 網路抖動 |

**重試延遲**:
```
嘗試 1 → 失敗 → 延遲 1s
嘗試 2 → 失敗 → 延遲 2s
嘗試 3 → 失敗 → 放棄
```

### 超時設置

派工包含四層超時保護，防止永久卡住：

| 操作 | 超時時限 | 原因 |
|------|--------|------|
| `opencode run` (硬性) | 3600s (1小時) | 派工通常 5-30 分鐘，給予緩衝 |
| `opencode run` 軟性 idle | 600s (預設, 可設 DISPATCH_IDLE_TIMEOUT) | 日誌停止增長超過閾值即判定卡住並提前終止 |
| `curl` (檢查) | 5s | 網路檢查通常 <1s |
| `git diff` | 無明確超時 | git repo 無響應時降級訊息 |

超時不會誤觸發：正常派工遠小於 3600s，網路檢查遠小於 5s。軟性 idle 的 600s 預設值遠高於已觀察到的派工最長合理靜默期（~2.5 分鐘），因此正常長時間思考或大型 tool call 不會被誤殺；`DISPATCH_IDLE_TIMEOUT=0` 可完全停用 idle 層（回溯相容）。

### 常見錯誤與排查

#### 錯誤 1: err_xxxxxxxx (OpenCode 伺服器錯誤)

```
ERROR: err_13bbe49a: Unexpected server error
```

**原因**: OpenCode 伺服器暫時故障（網路抖動、過載等）

**排查**:
```bash
# 1. 查看 log（跨專案派工時請用 TARGET_DIR 指到被派工專案）
tail -100 ~/.claude/gsd-addon/.planning/soldier-logs/phase-*.log

# 2. 啟用重試
RETRY=true gsd-dispatch <phase>

# 3. 如果重試 3 次後仍失敗，稍等後重試
```

#### 錯誤 2: Permission denied

```
ERROR: permission denied: ~/.claude/gsd-addon/scripts/dispatch-with-retry.sh
```

**原因**: 檔案缺少執行權限

**排查**:
```bash
# 檢查檔案權限
ls -la ~/.claude/gsd-addon/scripts/dispatch-with-retry.sh

# 修復（重新安裝）
bash ~/Documents/gsd-addon/install.sh
```

#### 錯誤 3: Timeout (exit 124)

```
[retry] attempt 1/3 failed (exit 124). Retrying in 1s...
```

**原因**: 派工超過 3600s（罕見，通常表示伺服器完全無響應）

**排查**:
```bash
# 1. 檢查 OpenCode 伺服器狀態
# 2. 查看 log 最後部分看是否卡在某個操作（跨專案時用 TARGET_DIR 指到目標專案）
tail -50 ~/.claude/gsd-addon/.planning/soldier-logs/phase-*.log | grep -A5 "超時\|timeout"

# 3. 使用 RETRY=true 重試
RETRY=true gsd-dispatch <phase>
```

#### 錯誤 4: Idle Timeout (exit 125)

```
✗ IDLE TIMEOUT: 日誌已停止增長,判定卡住並提前終止 (600s)
```

**原因**: `opencode` 進程在工作完成後未自動退出（上游非決定性 bug，見 Backlog 999.1），log 已停止增長但進程仍在 — 與 exit 124（真的跑滿 3600s）不同。

**排查**:
```bash
# 1. 確認是 idle 而非 3600s：看 stderr debug log 最後時間戳
# 2. 檢視 debug log 確認是否卡在單一 tool call 讀取
tail -50 ~/.claude/gsd-addon/.planning/soldier-logs/phase-*-debug.log
# 3. 調整閾值（預設 600s；0=停用 idle watcher）
DISPATCH_IDLE_TIMEOUT=300 RETRY=true gsd-dispatch <phase>
```

### 如何排查 Log 檔案

派工的完整執行記錄存放在 log 檔案中。

**Log 檔案位置**：

- **本地派工**（gsd-addon 自己）：
  ```
  ~/.claude/gsd-addon/.planning/soldier-logs/phase-N-YYYYMMDD-HHMMSS.log
  ```
- **跨專案派工**（Phase 7 起）：log 一律落在「被派工專案」底下：
  ```
  <TARGET_DIR>/.planning/soldier-logs/phase-N-YYYYMMDD-HHMMSS.log
  ```
  例：從 soapwavehealing 派工，log 會在 `soapwavehealing/.planning/soldier-logs/`，而不是 gsd-addon。

```bash
# 查看最新 log（本地）
LATEST_LOG=$(ls -t ~/.claude/gsd-addon/.planning/soldier-logs/phase-*.log | head -1)
tail -100 "$LATEST_LOG"

# 查看特定專案的跨專案 log
TARGET_DIR=/path/to/project gsd-dispatch-debug logs

# 搜尋特定錯誤（跨專案時先用 TARGET_DIR 指到目標專案）
grep -n "ERROR\|err_\|timeout\|permission" "$LATEST_LOG"

# 查看特定 phase 的 log
ls -lh "$(printf '%s' "${TARGET_DIR:-$HOME/.claude/gsd-addon}/.planning/soldier-logs/phase-<N>-*.log")"
```

### 最佳實踐

✅ **DO**:
1. 派工失敗時先查看 log
2. 如果是伺服器錯誤，用 `RETRY=true` 重試
3. 超時時稍等後重試
4. 定期更新 `bash install.sh` 保持最新版本

❌ **DON'T**:
1. 不要在參數錯誤時重試（快速失敗更好）
2. 不要無限重試（3 次失敗後檢查根本原因）
3. 不要直接編輯 `dispatch-with-retry.sh`（改用 source repo）
4. 不要忽略 permission 錯誤（重新安裝是最快的修復）

---

**派工失敗時：先查 log → 判斷失敗類型 → 決定是否重試**

---

## 跨專案派工（自動偵測專案根目錄）

自 Phase 7 起，`gsd-dispatch` 不再固定在 gsd-addon 自己的目錄解析目標專案，而是自動偵測「被派工專案」的根目錄。soapwavehealing Wave 2-5 派工失敗（0-byte 靜默輸出）的根因，就是目標專案被錯誤解析到 gsd-addon——現在用與 GSD Core 相同的模式解決。

### 目標專案解析順位

```
RUNTIME_DIR (環境變數,最高優先)
    > TARGET_DIR (環境變數,次高)
    > git 根目錄  git rev-parse --show-toplevel（從目前目錄往上游找）
    > pwd（最後手段,非 git 目錄時）
```

- **從 GSD 專案內執行時,不需要再設 TARGET_DIR**：直接 `cd /path/to/project` 再 `gsd-dispatch 3` 就會自動指到該專案。
- **TARGET_DIR 仍然優先**：`TARGET_DIR=/other/project gsd-dispatch 3` 會無條件使用 `/other/project`（向後相容,既有工作流不變）。

### 前置驗證（fail-fast）

派工前會先檢查以下項目，一項不過就立即停止，**不會**進入 opencode（省下每次 100+ 秒的失敗派工）：

1. 第一個參數不能是旗標（`--cwd` / `--plan` / `--target` 等）→ 拒絕
2. PHASE 必須是數字（支援 wave 記號，例如 `3`、`6.2`）→ 拒絕
3. 目標專案必須存在且是目錄
4. 目標專案必須有 `.planning/ROADMAP.md`（GSD 專案）→ 拒絕
5. PHASE 必須有定義在目標 ROADMAP 中（H2 `## Phase N:` 或 H3 `### Phase N:` 皆可）→ 拒絕並列出可用 phase

所有錯誤訊息都附一行以 `HINT:` 開頭的修復建議——這是穩定的、可 grep 的標記，人類與 AI 呼叫端都能直接照做。

範例（錯誤訊息）：
```text
✗ FAIL: gsd-dispatch 不接受旗標作為第一個參數: --cwd
HINT: gsd-dispatch <phase> [model] — phase 是純數字 (例 3、6.2),不要用 --cwd/--plan/--target 之類旗標

✗ FAIL: Phase 99 不在 ROADMAP 中: /path/to/project/.planning/ROADMAP.md
HINT: 可用的 phase: 1 2 3
```

### 日誌位置

Phase 7 起，派工 log 落在**被派工專案**底下（見上方「Log 檔案位置」）：

```
<TARGET_DIR>/.planning/soldier-logs/phase-N-YYYYMMDD-HHMMSS.log
```

跨專案派工後，照慣例人類會去目標專案找 log：`ls <TARGET_DIR>/.planning/soldier-logs/`。

### 診斷

跨專案派工失敗時，第一站工具是 `gsd-dispatch-debug cross-project [phase]`，它會走一遍唯讀檢查清單：TARGET_DIR 環境變數、git 根目錄、ROADMAP 存在、PHASE 對應、日誌目錄可存取性，並在失敗項目附 `HINT:` 建議。

```bash
cd /path/to/project && gsd-dispatch-debug cross-project 3
TARGET_DIR=/path/to/project gsd-dispatch-debug logs   # 查看該專案的 log
```

### 驗證解析（不實際派工）

`DISPATCH_DRY_RUN=1` 會跑完整解析+驗證後印出解析結果並退出，不會呼叫 opencode、不會建立任何目錄——適合確認解析結果：

```bash
cd /path/to/project && DISPATCH_DRY_RUN=1 gsd-dispatch 3
# DRY_RUN: TARGET_DIR=/path/to/project
# DRY_RUN: LOG_DIR=/path/to/project/.planning/soldier-logs
# DRY_RUN: PHASE=3
# DRY_RUN: MODE=execute
# DRY_RUN: PHASE_SECTION_LINES=12
```

---

## 派工鏈（自動順序執行）

### 用途

自動執行 `research → plan → check` 的完整流程，無需手動逐個派工。

### 使用方式

```bash
# 本地派工（當前專案）
gsd-dispatch-chain.sh <PHASE>

# 跨專案派工
TARGET_DIR=/path/to/project gsd-dispatch-chain.sh <PHASE>
```

### 例子

#### 本地派工
```bash
cd /Users/bryan/Documents/soapwavehealing

# 自動順序執行：research → plan → check
gsd-dispatch-chain.sh 3

# 若需要重試（啟用 RETRY 邏輯）
RETRY=true gsd-dispatch-chain.sh 3
```

#### 跨專案派工
```bash
# 在任何目錄執行，但指定目標專案
TARGET_DIR=/Users/bryan/Documents/soapwavehealing \
  gsd-dispatch-chain.sh 3
```

### 工作流程

```
派工鏈啟動
  ↓
[1] MODE=research → 產出 *-RESEARCH.md ✓
  ↓
[2] MODE=plan     → 產出 *-PLAN.md ✓
  ↓
[3] MODE=check    → 產出 *-PLAN-CHECK.md ✓
  ↓
派工鏈完成

任何階段失敗 → 立即停止（fail-fast）
```

### 失敗排查

若派工鏈失敗：

```bash
# 1. 檢查錯誤訊息
#    - 若是「RESEARCH.md 未產出」→ research 派工失敗，查看 log
#    - 若是「PLAN.md 未產出」 → plan 派工失敗，查看 log
#    - 若是「PLAN-CHECK.md 未產出」 → check 派工失敗，查看 log

# 2. 單獨執行失敗的 mode 進行診斷
MODE=plan TARGET_DIR=/path gsd-dispatch.sh 3

# 3. 檢查 log 並根據錯誤類型決定是否重試（跨專案時用 TARGET_DIR 指到目標專案）
LATEST_LOG=$(ls -t "${TARGET_DIR:-$HOME/.claude/gsd-addon}/.planning/soldier-logs"/phase-*.log | head -1)
tail -50 "$LATEST_LOG"

# 4. 若為暫時性錯誤（timeout、server error），用 RETRY 重試
RETRY=true gsd-dispatch-chain.sh 3
```

### 已知限制

- **Check mode 卡頓**（Layer 5 問題）：
  - 若派工鏈在 check 階段卡頓 > 120 秒，這是已知問題
  - 解決方案：
    1. 設置 timeout（使用 `timeout` 命令，macOS 需要 `gtimeout`）
    2. 或手動分開執行 check，給予足夠時間（3600s）

- **TARGET_DIR 驗證**：
  - 必須確保 TARGET_DIR 包含 `.planning/ROADMAP.md`
  - 若路徑錯誤，派工鏈會立即停止並報告（並提示 `gsd-dispatch-debug cross-project`）

### 更新派工鏈

派工鏈腳本位於：
```
~/.claude/gsd-addon/scripts/gsd-dispatch-chain.sh
```

若需要更新，重新執行安裝：
```bash
cd ~/Documents/gsd-addon
bash install.sh
```

---

**最佳實踐**：

✅ 用派工鏈進行完整 research→plan→check 流程  
✅ 若單個 mode 失敗，改用單個派工進行診斷  
✅ 保存派工鏈的完整輸出以便查証  
❌ 不要在派工鏈層面設置重試邏輯（用 `RETRY=true` 環境變數代替）  
❌ 不要修改派工鏈腳本本身（改用 source repo）

---

## 派工審計日誌工作流

自 Phase 9 起，每次派工（`gsd-dispatch`）都會在目標專案的 `.planning/soldier-logs/` 寫入一份 `phase-<PHASE>-<LOG_TS>-manifest.json`（中央審計 manifest），由 `gsd-dispatch-finalize` 讀取並彙整成結構化 event YAML。Phase 10 強化這個流程的容錯、列出待驗證派工的工具、與多派工場景的驗證。

### 本地派工 → finalize → YAML 流程

```
gsd-dispatch 3                     # 派工:寫入 manifest(start 段)+ soldier log + debug log
  ↓
士兵執行完成                       # manifest 補上 end 段(exit_code / session id / git_after)
  ↓
gsd-dispatch-finalize              # 讀未 finalize 的 manifest → 產出 event YAML
  ↓
.planning/dispatch-logs/phase-3-<LOG_TS>.yaml   # 並把 manifest 標記 finalized:true
```

```bash
# 完整流程(預設目錄解析:TARGET_DIR > RUNTIME_DIR > git 根目錄 > pwd)
gsd-dispatch 3
gsd-dispatch-finalize                              # 依賴目錄解析,也可 --project 指定
gsd-dispatch-finalize --project /path/to/project --dry-run   # 只印 YAML,零副作用
gsd-dispatch-finalize --status failed              # 覆寫 auto 推斷的 final_status
```

### 列出待驗證派工（mode_pending）

`gsd-dispatch-debug mode_pending` 掃描 `.planning/soldier-logs/*-manifest.json`，只列出 `finalized: false` 的派工：

```bash
# 在專案內執行(自動解析到該專案的 git 根目錄)
gsd-dispatch-debug mode_pending
# dispatch_id | started | status | git_before
# 9-20260827-010136-1001 | 2026-08-27T01:01:36Z | in_progress | aaa111

# 跨專案(指定被派工專案)
TARGET_DIR=/path/to/project gsd-dispatch-debug mode_pending

# JSON 輸出(可被後續指令消費)
gsd-dispatch-debug mode_pending --json | jq '.[] | .dispatch_id'
```

### 常見問題排查

#### Manifest 缺失(finalize 報錯)

若 manifest 被誤刪或從未產生,`gsd-dispatch-finalize` 會回傳友好錯誤並提示：

```
✗ 沒有找到未 finalize 的 manifest: <log_dir> Tip: run 'gsd-dispatch-debug mode_pending' to see pending dispatches.
```

排查：
```bash
# 1. 看有哪些待 finalize 的派工
gsd-dispatch-debug mode_pending
# 2. 如果完全沒有,表示該專案尚未派工,或 manifest 被外部刪除
```

#### Session ID 提取失敗

`extract_session_id` 有三層 fallback：debug log 的 `message=created id=ses_...` → `session.id=ses_...` → `$OPENCODE_SESSION_ID` 環境變數。全部失敗時回傳 `ses_unknown-<timestamp>` sentinel，manifest 仍可追蹤：

```bash
OPENCODE_SESSION_ID=ses_manual gsd-dispatch 3   # 環境變數當 session id fallback
```

#### Unborn branch 的 git 版本記錄

在沒有 commit 的 repo（unborn branch）派工時,`git rev-parse HEAD` 會失敗。manifest 的 `git_before` / `git_after` 會精確記錄為 `no-git`(不會再出現 `HEAD\nno-git` 垃圾值)。Detached HEAD 與正常 branch 都會記錄實際 SHA。

### Cross-project 調用（wrapper）

`install.sh` 會安裝 `gsd-dispatch-finalize` 全局命令(預設 `$HOME/.local/bin`),跨專案可直接調用：

```bash
cd /path/to/another-project
gsd-dispatch-finalize --dry-run          # 解析到目前專案
TARGET_DIR=/path/to/another-project gsd-dispatch-finalize
gsd-dispatch-finalize --project /path/to/another-project --status success
```

### Baseline 持久化模式（gsd-core 反模式 #1478 的正確實踐）

當測試數量的「成功標準」是相對比較時(例如「比前一階段多 N 條 assertion」),不要在文件裡硬編絕對數字——baseline 必須在執行時量測並持久化,否則文件會隨時間失真：

```bash
# 量測並持久化 baseline(數 PASS 行,涵蓋 ✅ 前綴與常規格式)
BASELINE=$(for f in tests/test-*.sh; do bash "$f" 2>&1; done | grep -c 'PASS:')
echo "$BASELINE" > /tmp/gsd-baseline-phase10-$(date +%s).txt

# 最終驗證:從保存的 baseline 讀取,證明只增加了 net-new
BASELINE_SAVED=$(cat /tmp/gsd-baseline-phase10-*.txt | tail -1)
TOTAL=$(for f in tests/test-*.sh; do bash "$f" 2>&1; done | grep -c 'PASS:')
[[ "$TOTAL" -ge $((BASELINE_SAVED + 3)) ]] && echo "net-new assertions 符合"
```

計數命令在量測與驗證兩端必須完全相同(避免漂移)。
