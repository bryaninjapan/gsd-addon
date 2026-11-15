---
phase: 17
type: adr
title: "ADR — gsd-dispatch.sh 拆分決策"
date: 2026-09-04
status: DECIDED
---

# ADR: gsd-dispatch.sh → gsd-dispatch-opencode.sh + gsd-dispatch-hermes.sh

## 背景

Phase 17 完成後進行首次真實 Hermes dispatch 測試，發現 3 個根本 bug（見 17-LEARNING.md）。
Bug 根源分析後得出結論：**一個腳本服務兩個行為完全不同的 runtime 是錯誤的架構**。

## 問題根因

### OpenCode 行為模型

```
opencode run → 持續寫入 stdout/stderr
gsd-dispatch.sh LOG_FILE = stdout/stderr 的 tee 副本
idle watcher 監控 LOG_FILE 增長 → 偵測卡住
```

### Hermes 行為模型（`--quiet --source tool`）

```
hermes chat → 完全靜默，stdout/stderr 無任何輸出
所有 agent 活動 → ~/.hermes/logs/agent.log（內部）
session_id → stderr（--quiet 模式），格式不同
```

**根本矛盾**：gsd-dispatch.sh 的 idle watcher 依賴 LOG_FILE 增長，但 hermes 永遠不往 LOG_FILE 寫東西。
每一個行為差異都是潛在 bug：

| 項目 | OpenCode | Hermes |
|------|---------|--------|
| stdout 輸出 | 持續串流 | 完全靜默 |
| session ID 位置 | stdout（ses_...） | stderr（--quiet 模式） |
| session ID 格式 | `ses_xxxxxxxx` | `20260904_HHMMSS_xxxxxx` |
| model 格式 | `provider/model` | bare name（`agnes-2.5-flash`） |
| config 位置 | `~/.config/opencode/opencode.json` | `~/.hermes/config.yaml` |
| 進度可見性 | LOG_FILE 增長 | `~/.hermes/logs/agent.log` |
| Node.js 適配器 | 必要（hermes.cjs） | 可用 bash 直接呼叫 |
| idle watcher | 核心機制 | 完全不適用（誤殺） |

## 方案比較

### Option A: RUNTIME switch（在同一腳本中分岔）

每個行為差異加一個 `if [[ "$RUNTIME" == "hermes" ]]`。
問題：Phase 17 的 bug 就是這樣修的。每次 if 都是技術債。
隨著 hermes 功能擴充，分岔點只會增加。

### Option B: 完全拆分（兩個獨立腳本）

`gsd-dispatch-opencode.sh`：原 gsd-dispatch.sh 去掉 hermes 分岔，恢復乾淨
`gsd-dispatch-hermes.sh`：全新腳本，以 hermes-check 模式為基礎

優點：
- 每個腳本只有一個 runtime 的邏輯，可讀性高
- hermes 腳本可以直接呼叫 `hermes chat`，不需要 Node.js 適配器
- opencode 腳本不再有 if 分岔污染
- 未來 hermes 新功能（kanban、OTLP）可獨立加入，不影響 opencode

缺點：
- 共用邏輯重複（manifest 寫入、telegram alert、phase/mode 解析）
- 已完成的 Phase 17 commits 需要「再做一次」（hermes 分岔從 opencode 腳本移除）

## 決策

**選擇 Option B（完全拆分）**。

理由：
1. 行為模型根本不同，強行共用必然持續產生 bug
2. 已提交的 Phase 17 commits 保留在 git history，不丟棄（只是 hermes 分岔從 opencode 腳本裡移除）
3. hermes-check 模式（89 行純 bash）證明 hermes runtime 根本不需要 Node.js 適配層

## 已提交 Commits 的處理

```
Phase 17 commits (11 個) → 保留，historical record
e2e18bd (3 bug fixes)    → 保留，historical record

新 commit（Phase 18 執行）：
  - gsd-dispatch-opencode.sh = gsd-dispatch.sh 去掉 hermes 分岔
  - gsd-dispatch-hermes.sh = 全新乾淨腳本
  - gsd-dispatch.sh = 刪除（或改為 shim 指向兩者之一）
```

## 影響範圍

- `scripts/gsd-dispatch.sh` → 重命名 + 清理
- `scripts/gsd-dispatch-opencode.sh` → 新增（opencode 乾淨版）
- `scripts/gsd-dispatch-hermes.sh` → 新增（hermes 原生版）
- `scripts/dispatch/hermes.cjs` → 可保留但不再被 dispatch 腳本使用
- `.planning/ROADMAP.md` → 加入 Phase 18
- `GSD-DISPATCH-QUICK-GUIDE.md` → 更新指令
- `DEVELOPMENT-WORKFLOW.md` → 更新指令
- `install.sh` → 更新安裝路徑

## 實施 Phase

此決策觸發 **Phase 18: Dispatch Script Split**（見 ROADMAP.md）。

---

_決策日期：2026-09-04_  
_決策者：Bryan_
