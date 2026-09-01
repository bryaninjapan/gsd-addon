# 派工流程模式分析（Pattern Mapper）

**分析日期**：2026-08-24  
**範圍**：gsd-dispatch.sh 完整流程 + executor prompt  
**目的**：理解派工的輸入/處理/輸出結構

---

## 派工流程概覽

```
┌─────────────────────────────────────────────────────────────────┐
│                        派工流程全景圖                              │
└─────────────────────────────────────────────────────────────────┘

  [輸入層]                [流程層]              [輸出層]
     ↓                      ↓                    ↓
  PHASE                 gsd-dispatch.sh        SUMMARY.md
  TARGET_DIR            ├─ 驗證               git commits
  MODE                  ├─ 構建 prompt        VERIFICATION.md
  PROMPT_TEMPLATE       ├─ 派工執行           code changes
  PLAN.md               └─ 驗收               log 檔
  PROJECT.md
  ROADMAP.md
  Code files
```

---

## 第一層：輸入（Prerequisites）

### 🔹 必要輸入

#### 1. 環境參數
```bash
MODE         = execute | research | plan | check | revise | code-review | verify | pattern-map
PHASE        = <number> | <number.wave>  (例: 8, 9.2, 3.1)
TARGET_DIR   = /path/to/project           (跨專案派工時指定)
MODEL        = opencode-go/deepseek-v4-flash (預設)
VARIANT      = high | max | minimal       (reasoning effort)
SERVER_URL   = http://localhost:4096      (optional: attach 到共享 server)
```

**來源**：
- 環境變數或命令列參數
- gsd-dispatch.sh 第 38-45 行設定

#### 2. 專案檔案結構

```
TARGET_DIR/
├── .planning/
│   ├── ROADMAP.md              ← 派工讀取（phase section 提取）
│   ├── PROJECT.md              ← executor 讀取（鎖定決策）
│   ├── phases/
│   │   ├── <phase>-dir/
│   │   │   ├── <phase>-PLAN.md ← executor 主要工作檔
│   │   │   ├── <phase>-PLAN-CHECK.md (optional)
│   │   │   └── SUMMARY.md      ← executor 產出（若完成）
│   │   └── ...
│   └── soldier-logs/           ← executor 日誌落地點
├── .opencode/
│   └── opencode.json           ← 權限定義（跨專案派工用）
├── code files (*.ts, *.tsx, etc.)
└── git repository
```

**來源位置**：
- ROADMAP.md：`TARGET_DIR/.planning/ROADMAP.md` （第 288 行）
- PLAN.md：`TARGET_DIR/.planning/phases/<phase>/*-PLAN.md` （executor 自動發現）
- PROJECT.md：`TARGET_DIR/.planning/PROJECT.md` （executor 第 11 行引用）

#### 3. Prompt Template

```
PROJECT_DIR/prompts/
├── plan.md       ← gsd-planner 用（MODE=plan）
├── execute.md    ← gsd-executor 用（MODE=execute） ← Exp 2 版本
├── research.md   ← gsd-phase-researcher 用（MODE=research）
├── check.md      ← gsd-plan-checker 用（MODE=check）
├── revise.md     ← gsd-planner revise 用（MODE=revise）
├── code-review.md ← gsd-code-reviewer 用（MODE=code-review）
└── verify.md     ← gsd-verifier 用（MODE=verify）
```

**特點**：
- Template 包含 `{{PHASE}}`, `{{TARGET_DIR}}`, `{{TODAY}}`, `{{PHASE_SECTION}}` 變數
- 派工前進行字符串替換（第 304-311 行 `build_prompt()` 函數）
- 替換後的 prompt 作為 freeform text 傳給 opencode

---

## 第二層：流程（Processing）

### 🔹 派工腳本流程（gsd-dispatch.sh）

#### 階段 1：解析與驗證（第 136-352 行）

```bash
1. 參數驗證
   ├─ PHASE 格式（必須是 /^[0-9]+(\.[0-9]+)?$/）
   ├─ PHASE 非空
   └─ 選擇 GSD_COMMAND（planner/executor/researcher）

2. 目錄驗證
   ├─ TARGET_DIR 存在且是目錄
   ├─ TARGET_DIR 是 git 倉庫
   └─ TARGET_DIR 有 .planning/ROADMAP.md

3. ROADMAP 解析
   ├─ 執行 extract_phase_section()（awk 提取 "## Phase X" 段落）
   ├─ 如果段落為空 → 設定預設訊息（修復後）
   └─ PHASE_SECTION 準備好供 executor 讀

4. 跨專案權限檢查（若 TARGET_DIR != PROJECT_DIR）
   ├─ 執行 gsd-permission-audit.sh
   └─ 驗證目標專案白名單
```

**修復點**（2026-08-24）：
```bash
# 原始（導致 exit 1）
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  exit 1
fi

# 修復後（允許繼續）
if [[ -z "${PHASE_SECTION//[[:space:]]/}" ]]; then
  PHASE_SECTION="(Phase $PHASE — ROADMAP section not found; executor will read PLAN.md directly)"
fi
```

#### 階段 2：Prompt 構建（第 304-311 行）

```bash
build_prompt() {
  local template="$1" phase="$2" target_dir="$3" today="$4" phase_section="$5"
  
  TPL="$template" PHASE="$phase" TARGET_DIR="$target_dir" TODAY="$today" PHASE_SECTION="$phase_section" \
    python3 -c '
    import os
    with open(os.environ["TPL"], "r") as f:
        text = f.read()
    text = text.replace("{{PHASE}}", os.environ["PHASE"])
    text = text.replace("{{TARGET_DIR}}", os.environ["TARGET_DIR"])
    text = text.replace("{{TODAY}}", os.environ["TODAY"])
    text = text.replace("{{PHASE_SECTION}}", os.environ["PHASE_SECTION"])
    print(text)
    '
}
```

**輸出**：Freeform prompt（shell 通過管道傳給 opencode）

#### 階段 3：派工執行（第 355-390 行）

```bash
opencode run \
  -m "$MODEL" \
  ${VARIANT:+--variant "$VARIANT"} \
  ${SERVER_URL:+--attach "$SERVER_URL"} \
  "<freeform prompt from build_prompt()>" 2>&1 | tee "$LOG_FILE"
```

**特徵**：
- 無 `--command` 參數（改為 freeform prompt）
- 派工**在 PROJECT_DIR 中執行**（不 cd 進 TARGET_DIR）
- 士兵（opencode）會 cd 進 TARGET_DIR 執行（prompt 指示）
- stdout/stderr 同時落地到 LOG_FILE 和終端

#### 階段 4：驗收與報告（第 393-450 行）

```bash
# Liveness 檢查
├─ 檢查 LOG_FILE 大小（應 > 0 bytes）
├─ 檢查 server session 數（若有 attach）

# Git 差異摘要
├─ git diff --stat
├─ git log <before>..HEAD（新提交列表）
└─ 越界檢查（排除 .opencode 自我改寫）

# 產出檔案驗收
├─ 根據 MODE 查找 PLAN.md 或 SUMMARY.md
└─ 列出路徑供軍師檢查
```

---

### 🔹 Executor 流程（execute.md prompt + soldier 實行）

#### 主要步驟

```
1. 初始化
   ├─ cd $TARGET_DIR
   ├─ 讀取 ROADMAP.md（phase section，由派工傳入）
   ├─ 讀取 .planning/phases/<phase>/*-PLAN.md
   ├─ 讀取 PROJECT.md（鎖定決策）
   └─ 讀取現有代碼（確認狀態）

2. 執行決策樹 Section A（SECURITY & CODE QUALITY）
   ├─ 掃描 DEV_* 標誌 → 移除 + [security] commit
   ├─ 掃描 hardcoded secrets → 刪除 + [security] commit
   ├─ 掃描未使用 imports → 刪除 + [cleanup] commit
   └─ 應用 linting 規則 → auto-fix + commit

3. 執行決策樹 Section B（TASK EXECUTION）
   ├─ 逐個讀取計劃中的 task
   ├─ 檢查 prerequisites（依賴）
   ├─ 執行 task（按 plan 描述）
   ├─ 執行 task.verify 指令
   ├─ 若失敗 → 應用 failure handling 邏輯
   └─ task 完成 → 產出 atomic commit

4. 執行決策樹 Section C（CONFLICTS）
   ├─ 檢查代碼 vs 計劃衝突
   ├─ 檢查 [PLAN-GATE] 標記
   └─ 若衝突 → 產出 [CONFLICT] 標記在 SUMMARY.md

5. 產出與完成
   ├─ 寫入 SUMMARY.md（執行摘要）
   ├─ git add && git commit（所有 atomic commits）
   └─ 如無任務 → 產出診斷報告（如這次派工）
```

**Exp 2 新增**：
- Section A：DEV_* 掃描 + 自動移除
- Section B：詳細 failure handling 邏輯
- Section C：清晰衝突列舉（而非嘗試修復）

---

## 第三層：輸出（Deliverables）

### 🔹 文件產出

#### 1. 執行日誌

```
TARGET_DIR/.planning/soldier-logs/
├── phase-<phase>-<timestamp>.log        ← 主日誌（stdout 重定向）
└── phase-<phase>-<timestamp>-debug.log  ← 調試日誌（opencode 完整輸出）
```

**特性**：
- 主日誌：executor 標準輸出（人類可讀）
- 調試日誌：opencode 完整日誌（含模型推理、決策過程）
- 落地時機：派工期間即時寫入（tee 機制）

#### 2. 執行結果文件

##### 2a. SUMMARY.md（必產出）
```
TARGET_DIR/.planning/phases/<phase>[-<wave>]/SUMMARY.md
```

**結構**：
```markdown
# Summary

## Status
- COMPLETE / BLOCKED / IN_PROGRESS / FAILED

## Achievements
- 完成的 tasks 列表
- 代碼改動摘要
- 安全/清理修復統計

## Blocking Issues
- 遇到的 open questions（Type C 決策）
- 衝突列表（Type C 衝突）

## Next Steps
- 需要人工決策的項目
- 未來執行的依賴
```

**範例**（這次派工）：
```
位置：/Users/bryan/Documents/etf-flow-database/.planning/phases/09.2-monitoring/9.2-SUMMARY.md

內容：
- Status: BLOCKED (no plan exists)
- Blocking Issues: Phase 9.2 plan not found
- Next Steps: Create 09.2-PLAN.md or confirm scope
```

##### 2b. Git Commits（條件產出）

```
git log --oneline <before>..HEAD

格式（per 改寫 prompt）：
- [security] <描述>        ← Type A 安全修復
- [cleanup] <描述>         ← Type B 死代碼清理
- <task-name>: <描述>      ← 正常 task 完成
- [CONFLICT] <描述>        ← Type C 衝突標記（通常無 commit）
```

**特性**：
- 每個 task 一個 atomic commit
- 安全修復單獨 commit（可審計）
- 若無任務完成 → 無新 commit

##### 2c. 代碼改動（條件產出）

```
實際改動（取決於 task 內容）：
├── 新檔案（若 task 要求建檔）
├── 修改檔案（若 task 要求編輯）
└── 刪除檔案（若 task 要求移除或 Type B 清理）

範圍：TARGET_DIR 內的檔案（git 追蹤）

排除（由派工驗收忽略）：
├── .opencode/opencode.json（opencode 自我改寫）
├── .opencode/package.json
├── .opencode/*.lock
└── .planning/soldier-logs/（日誌檔）
```

#### 3. 驗收報告（派工腳本產出）

```
派工腳本輸出（第 393-450 行）：

┌─────────────────────────────────────────┐
│ 軍師士兵派工 — Phase X                    │
├─────────────────────────────────────────┤
│ ✓ log 檔大小: XXX bytes                  │
│ ✓ git diff --stat                       │
│ ✓ 新增提交                               │
│ ✓ 越界檢查                               │
│ ✓ SUMMARY.md 路徑                        │
└─────────────────────────────────────────┘
```

**用途**：軍師快速確認派工是否成功，決定是否深入檢查 log

---

## 第四層：存儲（Storage Layout）

### 🔹 完整目錄樹

```
[派工方專案] (PROJECT_DIR = gsd-addon)
├── scripts/
│   └── gsd-dispatch.sh              ← 派工腳本（中樞）
├── prompts/
│   ├── plan.md                      ← 讀取（MODE=plan）
│   ├── execute.md                   ← 讀取（MODE=execute）← Exp 2 版
│   ├── research.md                  ← 讀取（MODE=research）
│   └── ...
└── .opencode/
    └── opencode.json                ← 權限定義（跨專案派工）

[目標專案] (TARGET_DIR = etf-flow-database 或本機)
├── .planning/
│   ├── ROADMAP.md                   ← 派工讀取
│   ├── PROJECT.md                   ← executor 讀取
│   ├── phases/
│   │   ├── 08-continuous-data-ingestion/
│   │   │   ├── 08-01-PLAN.md
│   │   │   ├── 08-02-PLAN.md
│   │   │   └── SUMMARY.md           ← executor 寫入（若完成）
│   │   ├── 09-monitoring/
│   │   │   ├── 09-PLAN.md
│   │   │   ├── 09-CONTEXT.md
│   │   │   └── SUMMARY.md           ← executor 寫入（若完成）
│   │   ├── 09.2-monitoring/         ← 新建（若派工產出）
│   │   │   └── 9.2-SUMMARY.md       ← executor 寫入（這次派工）
│   │   └── ...
│   └── soldier-logs/
│       ├── phase-9.2-20260824-015538.log        ← 主日誌
│       └── phase-9.2-20260824-015538-debug.log  ← 調試日誌
├── code files (*.ts, *.tsx, etc.)
└── git repository
```

### 🔹 輸出檔案時間線

```
T0: 派工啟動
├─ 建立 LOG_DIR（如不存在）
├─ 建立 LOG_FILE（stdout 重定向開啟）
└─ 派工傳入 PHASE, TARGET_DIR, PROMPT_TEMPLATE

T1-Tn: 派工執行中
├─ executor 進程執行（在 TARGET_DIR 工作目錄）
├─ stdout 即時寫入 LOG_FILE（tee 機制）
├─ 代碼修改（git working tree）
├─ git add/commit（atomic commits）
└─ SUMMARY.md 寫入（任務完成時）

Tn+1: 派工完成
├─ 派工腳本讀取並驗收
├─ 列出 git diff、commits、SUMMARY.md 路徑
└─ 終止

T∞: 事後驗收
├─ 軍師讀 SUMMARY.md 確認成果
├─ 軍師讀 git log 確認改動
├─ 必要時讀 LOG_FILE 深入檢查
└─ 確認無越界改動
```

---

## 派工流程的五個"黑盒"

### 1️⃣ **gsd-dispatch.sh**（派工管理）
```
Input:  PHASE, TARGET_DIR, MODE, PROMPTS
Process: 驗證 → 構建 prompt → 呼叫 opencode
Output: 日誌、驗收報告
```

### 2️⃣ **execute.md Prompt**（Exp 2 版）
```
Input:  PLAN.md, ROADMAP section, PROJECT.md, code files
Process: 決策樹（Section A/B/C）
Output: SUMMARY.md, atomic commits, code changes
```

### 3️⃣ **opencode 士兵**
```
Input:  Freeform prompt (from build_prompt)
Process: LLM 推理執行
Output: stdout → LOG_FILE
```

### 4️⃣ **git**（變版管理）
```
Input:  文件修改、commit 指令
Process: 追蹤變化、記錄 atomic commits
Output: .git/objects, git log, diff
```

### 5️⃣ **派工驗收**（派工腳本最後階段）
```
Input:  git state, LOG_FILE, SUMMARY.md 路徑
Process: Liveness check, git diff 摘要
Output: 軍師可讀報告
```

---

## 數據流圖

```
                   ┌──────────────────────────┐
                   │   派工輸入層              │
                   │ PHASE, TARGET_DIR, MODE  │
                   └────────────┬─────────────┘
                                │
                   ┌────────────▼──────────────┐
                   │  讀取專案檔案             │
                   │ ROADMAP, PLAN, PROJECT   │
                   └────────────┬──────────────┘
                                │
                   ┌────────────▼──────────────┐
                   │  構建 Prompt              │
                   │ template + 變數替換       │
                   └────────────┬──────────────┘
                                │
                   ┌────────────▼──────────────┐
                   │  opencode run             │
                   │ (士兵執行，freeform)      │
                   └────────────┬──────────────┘
                                │
          ┌─────────────────────┼─────────────────────┐
          │                     │                     │
    ┌─────▼────┐         ┌─────▼────┐         ┌─────▼────┐
    │ SUMMARY   │         │ Git Log  │         │ Code     │
    │ .md       │         │ Commits  │         │ Changes  │
    └──────────┘         └──────────┘         └──────────┘
          │                     │                     │
          └─────────────────────┼─────────────────────┘
                                │
                   ┌────────────▼──────────────┐
                   │  派工驗收                 │
                   │ 軍師檢查報告              │
                   └───────────────────────────┘
```

---

## 實踐示例：這次派工（Wave 2 驗證）

### 輸入
```bash
MODE=execute
PHASE=9.2
TARGET_DIR=/Users/bryan/Documents/etf-flow-database
PROMPT_TEMPLATE=/Users/bryan/Documents/gsd-addon/prompts/execute.md (Exp 2 版)
```

### 處理
```
1. 派工驗證
   ✓ PHASE 格式正確 (9.2)
   ✓ TARGET_DIR 存在且有 ROADMAP.md
   ✓ PHASE_SECTION 為空 → 設定預設訊息（修復後流程）

2. Prompt 構建
   {{PHASE}} → 9.2
   {{TARGET_DIR}} → /Users/bryan/Documents/etf-flow-database
   {{TODAY}} → 2026-08-24
   {{PHASE_SECTION}} → (Phase 9.2 — ROADMAP section not found...)

3. opencode 派工
   模型: deepseek-v4-flash (effort: high)
   命令: opencode run -m ... "execute.md content + 替換後的變數"

4. Executor 決策樹
   ├─ Section A: 無代碼 → 無安全掃描
   ├─ Section B: 無 PLAN.md → Prerequisites Check 失敗
   └─ Section C: 無 code/plan 衝突 (無代碼)
   
   決策: BLOCKED (no plan exists)
```

### 輸出
```
檔案:
├─ /Users/bryan/Documents/etf-flow-database/.planning/soldier-logs/phase-9.2-20260824-015538.log
├─ /Users/bryan/Documents/etf-flow-database/.planning/soldier-logs/phase-9.2-20260824-015538-debug.log
└─ /Users/bryan/Documents/etf-flow-database/.planning/phases/09.2-monitoring/9.2-SUMMARY.md

Commits: 0
代碼改動: 0

結論: 派工成功執行決策樹，正確停止於無計劃。
```

---

## 結論

派工流程的關鍵特徵：

| 層級 | 職責 | 核心機制 |
|------|------|---------|
| **輸入** | 提供 phase 與環境 | 環境變數 + 檔案系統 |
| **流程** | 驗證、構建、派工 | 派工腳本 → prompt 替換 → opencode |
| **執行** | 決策樹邏輯 | Exp 2 自動決策（A/B）+ 人工決策（C） |
| **輸出** | 結果交付 | SUMMARY.md, commits, code changes |
| **驗收** | 軍師確認 | Liveness check, git diff, log 檢查 |

**核心流程**：
```
環境參數 → 檔案讀取 → Prompt 構建 → Opencode 派工 
→ Executor 執行 → 決策樹判斷 → 產出檔案 → 派工驗收 → 軍師檢查
```

