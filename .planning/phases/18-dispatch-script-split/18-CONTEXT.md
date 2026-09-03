---
phase: 18
type: context
title: "Phase 18 CONTEXT — Dispatch Script Split"
date: 2026-09-04
status: LOCKED — 所有決策已確定，見 PLAN.md
---

# Phase 18 Context: Dispatch Script Split

## 觸發原因

Phase 17 首次真實 dispatch 暴露的 3 個 bugs，根源是 OpenCode 和 Hermes 的行為模型根本不同，強行共用一個腳本是持續 bug 的溫床。
詳見 `.planning/phases/17-hermes-workflow-integration/17-DISPATCH-REFACTOR-DECISION.md`。

## 已確認的工作項目

| 項目 | 決定 | 依據 |
|------|------|------|
| 建立 `gsd-dispatch-hermes.sh` | ✅ 確認 | Phase 17 REFACTOR-ANALYSIS |
| 建立 `gsd-dispatch-opencode.sh` | ✅ 完成（e0985d6 版本，58/58 測試通過） | Phase 18 TDD 驗證 |
| hermes 腳本使用純 bash（不經 Node.js） | ✅ 確認 | hermes-check 模式驗證 |
| hermes 腳本不含 idle watcher / heartbeat | ✅ 確認 | Phase 17 bug 根因分析 |
| 現有測試套件對 opencode 腳本全數通過 | ✅ 驗證（58/58） | 本 session TDD |

## 已知邊界（不做）

- 多機器 VM dispatch（Phase 19+）
- OTLP monitoring 整合（Phase 19+）
- hermes kanban 整合（Phase 19+）

## Open Questions（需要決定才能寫 PLAN）

見下方「Decisions Needed」章節。

---

## Decisions Needed

### D1: gsd-dispatch.sh 的命運
**問題**: Phase 18 後，原來的 `gsd-dispatch.sh` 變成什麼？
- **Option A（Shim）**: 改寫為路由器，根據 `RUNTIME` 轉發到正確腳本，保持向下兼容 ✅ **CHOSEN**
- **Option B（刪除）**: 直接刪除，所有呼叫改用明確的腳本名稱
- **分析文件推薦**: A（shim），理由是 ROADMAP/QUICK-GUIDE 等大量引用

### D2: hermes.cjs 的命運
**問題**: Phase 17 建的 `scripts/dispatch/hermes.cjs`，Phase 18 後不再被呼叫，要怎麼處理？
- **Option A（保留）**: 留著但不使用，git history 記錄 Phase 17 成果
- **Option B（Archive）**: 移到 `scripts/dispatch/archive/hermes.cjs` ✅ **CHOSEN**
- **Option C（刪除）**: 直接刪，乾淨

### D3: 共用邏輯的處理方式
**問題**: manifest 寫入、telegram alert、build_prompt、phase context 讀取——opencode 和 hermes 兩個腳本都需要。
- **Option A（接受重複）**: 兩腳本各自有完整邏輯，自給自足，不共享 ✅ **CHOSEN**
- **Option B（lib.sh）**: 抽取共用邏輯到 `scripts/dispatch/lib.sh`，兩腳本 source 它
- **分析**: Option A 更簡單、腳本獨立；Option B 維護性更好但增加依賴

### D4: install.sh — hermes 腳本是否安裝為全局命令
**問題**: 安裝後，用戶是否有 `gsd-dispatch-hermes` 全局命令？
- **Option A（安裝）**: `install.sh` 安裝 `gsd-dispatch-hermes` 到 PATH ✅ **CHOSEN**（Phase 17 遺產已安裝，Task 3 保持）
- **Option B（不安裝）**: hermes 腳本只能用 `./scripts/gsd-dispatch-hermes.sh` 或透過 shim 呼叫，不單獨安裝
- **分析**: Phase 17 D2 定位 hermes 為 "experimental opt-in"；install.sh L228-245 已有 legacy wrapper

### D5: Phase 18 文件更新範圍
**問題**: GSD-DISPATCH-QUICK-GUIDE.md、DEVELOPMENT-WORKFLOW.md、README.md 要在 Phase 18 更新，還是獨立 phase？
- **Option A（Phase 18 內做）**: 腳本 + 測試 + 文件一起，一個 phase 完結 ✅ **CHOSEN**
- **Option B（Phase 18 只做腳本，文件另立 phase）**: Phase 18 聚焦代碼，文件是 Phase 19 的一部分

### D6: hermes 腳本的驗證標準
**問題**: Phase 18 算完成，hermes 部分的標準是什麼？
- **Option A（真實 dispatch 成功）**: 跑 `gsd-dispatch-hermes.sh 18 verify`，exit 0，VERIFICATION.md 產出
- **Option B（測試套件通過 + dry-run）**: `test-gsd-dispatch-hermes.sh` 全數通過，不需要真實 dispatch ✅ **CHOSEN**
- **分析**: Option B 符合「一個個來」（one by one）的節奏；真實 dispatch 延至 Phase 19

---

## 已確認的 Locked Constraints（繼承自 Phase 17）

- **Opencode-first**：Phase 18 不把 hermes 推廣為預設 runtime
- **Zero-dependency**：hermes.sh 純 bash，不需要 npm install
- **Exit-code contract**：0/124/125 語意不變
- **Manifest schema**：additive only，不破壞 finalize pipeline
- **現有測試全數通過**：opencode 功能零退步
