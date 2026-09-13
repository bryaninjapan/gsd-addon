# GSD Addon — 統一派工與測試框架

**Project Code**: GSD-ADDON  
**Version**: v1.2  
**Initiative**: Unified dispatch, test orchestration, and dynamic scheduling across GSD runtimes  
**Scope**: Complete test framework + dispatch system + multi-runtime scheduling support  
**Timeline**: 2 milestones, 4 phases  
**Status**: ✅ Phase 1-19 Complete | Phase 19: Real Hermes Dispatch Verification（✅ 完成 2026-09-13）
**GitHub**: https://github.com/bryaninjapan/gsd-addon  

---

## 願景

建立 GSD 的**補充工具層**，為軍師士兵派工模式提供：

- 🧪 **測試編排框架** — YAML 工作流定義、環境抽象、assertion 系統
- 📦 **Dispatch 系統** — 完整的派工包裝層（research/plan/execute 三模式）
- 🌍 **跨項目派工** — 自動化權限審計、本地與跨項目無縫支援
- ⚙️ **動態編排** — 立即/背景/延時派工，ScheduleWakeup + cron 支援
- 🔄 **多運行時** — Claude Code（完全支援）+ OpenCode（完全支援）+ Hermes（完成，experimental 獨立腳本）+ Codex（規劃中）

**核心價值**：
- ✅ 統一派工系統，減少維護負擔（不與 gsd-framework 衝突）
- ✅ 測試與派工分離，各運行時可獨立實現
- ✅ 為未來運行時預留擴展空間
- ✅ 所有已知陷阱文檔化，降低採用門檻

---

## 關鍵特性

### 1️⃣ 測試編排框架

| 特性 | 說明 | 狀態 |
|------|------|------|
| YAML Workflow 定義 | 聲明式測試流程 | ✅ 完成 |
| 環境抽象 | local/docker/staging/production | ✅ 完成 |
| Assertion 系統 | 結果驗證 | ✅ 完成 |
| Python CLI | 獨立可執行，無依賴 | ✅ 完成 |
| 全局命令 | `gsd-test` | ✅ 完成 |

**狀態**: Production Ready

---

### 2️⃣ Dispatch 系統

| 特性 | 說明 | 狀態 |
|------|------|------|
| 軍師士兵模式 | gsd-dispatch.sh 包裝層 | ✅ 完成 |
| 8 種模式 | research / plan / check / revise / execute / code-review / verify / pattern-map | ✅ 完成 |
| Claude Code Skill | `/gsd-dispatch MODE=... PHASE=...` 集成 | ✅ 完成 |
| 跨項目派工 | TARGET_DIR 支援 + 自動專案偵測 | ✅ 完成 |
| 權限審計 | 自動化 opencode.json 修復 | ✅ 完成 |
| 模型選擇 | MODEL + VARIANT (high/max/minimal) 支援 | ✅ 完成 |
| Liveness 檢查 | 派工死活判斷 + Idle Watcher | ✅ 完成 |

**狀態**: Production Ready

**使用方式**:

```bash
# From Claude Code (推薦)
/gsd-dispatch MODE=execute PHASE=16

# Direct invocation
MODE=execute ./scripts/gsd-dispatch.sh 11
MODE=plan ./scripts/gsd-dispatch.sh 16
MODE=verify ./scripts/gsd-dispatch.sh 16.1
```

**CRITICAL**: MODE 環境變數必須明確設定，無預設值。見 [GSD-DISPATCH-QUICK-GUIDE.md](../GSD-DISPATCH-QUICK-GUIDE.md)。

---

### 3️⃣ 動態編排

| 特性 | 說明 | Claude Code | OpenCode | Codex | Hermes |
|------|------|---|---|---|---|
| 立即派工 | 同步執行 | ✅ | ✅ | ✅ | ✅ |
| 背景派工 | nohup ... & | ✅ | ✅ | ✅ | ✅ |
| ScheduleWakeup | 原生延時派工 | ✅ | ⏳ | ⏳ | ⏳ |
| 系統 cron | 通用排程 | ✅ | ✅ | ✅ | ✅ |
| 條件派工 | 失敗重試 | ✅ | ✅ | ⏳ | ✅ |
| 平行派工 | 多 phase 同時 | ✅ | ✅ | ✅ | ✅ |

**狀態**: Claude Code 完全、其他運行時設計完成

---

## 內容層級

### Tier 1：快速上手
- README.md — 項目概述 + 5 分鐘快速開始
- QUICK-START.md — 基本命令範例
- INTEGRATION-GUIDE.md — 與 gsd-framework 的集成

### Tier 2：深度使用
- DISPATCH-COMPLETE-GUIDE.md — 三種派工模式 + 跨項目 + 陷阱
- SCHEDULE-WAKEUP-GUIDE.md — 動態編排 + 多運行時規劃
- GLOBAL-SETUP.md — 安裝與配置

### Tier 3：進階參考
- dispatch/README.md — 派工系統設計
- gsd-test/ 內文檔 — 測試框架詳細設計
- test-orchestration-guide.md — 工作流寫法與最佳實踐

---

## 成功標準

✅ **功能完整**:
- [x] 測試框架立即可用（`gsd-test` 命令）
- [x] 派工系統支援三種模式
- [x] 跨項目派工有權限自動修復
- [x] 動態編排支援立即/背景/延時
- [x] 多運行時設計完成

✅ **文檔完整**:
- [x] 所有 Gotcha 文檔化（4 個已知陷阱）
- [x] 每個功能有使用範例
- [x] 多運行時路線圖清晰
- [x] 疑難排解指南完成

✅ **質量**:
- [x] 代碼無依賴（dispatch.sh 通用 bash）
- [x] 與 gsd-framework 零衝突
- [x] 安裝腳本驗證正確
- [x] Git 提交歷史清晰

---

## 內容來源

### 一級來源（已驗證）
- ✅ gsd-framework（～/.claude/gsd-framework/）— 完整的 GSD 主框架
- ✅ ClaudeWiki 派工經驗（junshi-shibing-*.md）— 真實派工案例與陷阱
- ✅ soapwavehealing 項目驗證 — 生產環境測試
- ✅ OpenCode 官方文檔 — 無頭模式行為 + bug workaround

### 二級來源（規劃中）
- 🔍 Codex 設計文檔（待發佈）
- 🔍 Hermes 工作流引擎（內部）
- 🔍 社區反饋（GitHub issues）

---

## 假設與風險

### 假設
1. gsd-core 的派工指令穩定（research/plan/execute）
2. OpenCode 無頭模式行為保持一致
3. Claude Code ScheduleWakeup 能力穩定

### 風險
| 風險 | 影響 | 緩解 |
|------|------|------|
| OpenCode 更新改變無頭模式行為 | 中 | 版本偵測、graceful fallback |
| gsd-core Phase 命名變更 | 中 | 環境變數化模式名稱 |
| 未來運行時的調度機制不同 | 低 | 模塊化設計，各運行時可實現自己的 schedule-wakeup |

---

## 相關項目

- [[gsd-framework]] — 主 GSD 方法論與框架
- [[soapwavehealing]] — 生產驗證專案
- [[ClaudeWiki]] — 派工經驗與陷阱記錄

---

## 當前專案：Phase 18 Dispatch Script Split (2026-09-04 ~)

### 概要
拆分 `gsd-dispatch.sh` 為 `gsd-dispatch-opencode.sh` + `gsd-dispatch-hermes.sh`。
根本原因：Phase 17 真實 dispatch 測試暴露 OpenCode 和 Hermes 行為模型根本不同，強行共用是 bug 溫床。

| 狀態 | 項目 |
|------|------|
| ✅ 完成 | `gsd-dispatch-opencode.sh` 建立（opencode-only，58/58 測試通過） |
| ✅ 完成 | `gsd-dispatch-hermes.sh` 建立（純 bash，250 行，13/13 測試通過） |
| ✅ 完成 | `gsd-dispatch.sh` shim 路由（RUNTIME=hermes→hermes.sh，其他→opencode.sh） |
| ✅ 完成 | hermes.cjs 移入 `scripts/dispatch/archive/`（test-hermes-workflow.sh 11/11 保留） |
| ✅ 完成 | Phase 18 文件（QUICK-GUIDE、DEVELOPMENT-WORKFLOW）+ install.sh opencode 命令 |
| ✅ 完成 | **Phase 19**：真實 hermes dispatch 驗證（D6 Option B CHOSEN）— error-path（Wave 1）+ 真實 hermes v0.21.2 三 mode dispatch + finalize integration（Wave 2），2026-09-13 完成 |

詳見 [Phase 18 CONTEXT](.planning/phases/18-dispatch-script-split/18-CONTEXT.md) 與 [Phase 19](.planning/phases/19-real-hermes-dispatch-verification/)。

---

## 歷史：Phase 11-13 派工 Prompts 對齐 (2026-09-03 ~ 2026-09-24)

### 概要
對齐 gsd-addon派工 system 8 個 prompts 與 gsd-core 標準。

| Phase | 日期 | 焦點 | 檔案 |
|-------|------|------|------|
| **Phase 11** | 09-03~09-10 | 高影響對齐：check.md, code-review.md, execute.md + dispatch 配置 | [REQUIREMENT.md](./phases/11-dispatch-prompts-alignment/11-REQUIREMENT.md) \| [CONTEXT.md](./phases/11-dispatch-prompts-alignment/11-CONTEXT.md) |
| **Phase 12** | 09-10~09-17 | 新建 prompts：code-fixer.md, verify.md | [REQUIREMENT.md](./phases/12-dispatch-prompts-alignment-p3/12-REQUIREMENT.md) \| [CONTEXT.md](./phases/12-dispatch-prompts-alignment-p3/12-CONTEXT.md) |
| **Phase 13** | 09-17~09-24 | 波蘭：plan.md, revise.md, research.md, pattern-map.md + revision-loop 框架 | [REQUIREMENT.md](./phases/13-dispatch-prompts-alignment-polish/13-REQUIREMENT.md) \| [CONTEXT.md](./phases/13-dispatch-prompts-alignment-polish/13-CONTEXT.md) |

### 關鍵決策 (LOCKED)
1. **版本化輸出**: PLAN-CHECK-01/02/03.md （不是單一檔案）
2. **YAML frontmatter**: 所有輸出含 status/severity/count fields
3. **配置傳遞**: gsd-dispatch.sh 傳 DISPATCH_DEPTH/ITERATION/MAX_ITERATIONS via {{CONFIG}}
4. **gsd-core 引用**: 所有 prompts 引用相關 gsd-core/references/ 文檔
5. **Revision-Loop 框架**: 完整 check→revise→check 循環（max 3 iterations）

### 成功標準
✅ 所有 8 prompts 對齐 gsd-core 標準  
✅ 派工輸出可被 gsd-core workflows 消費  
✅ Revision-loop 框架完整實裝  
✅ Phase 1-10 無迴歸  
✅ Phase 11+ 能執行完整 check-fix-review-execute-verify 循環  

見 [ADR-0001](./adr/0001-dispatch-versioning-and-state-tracking.md) 與 [ADR-0002](./adr/0002-prompt-alignment-with-gsd-core.md) 詳細決策。

---

## 下一步

**Phase 11** (待執行): Dispatch Central Audit Log — Central Repo  
**Phase 12** (09-10+): 依 Phase 11 完成情況開始  
**Phase 13** (09-17+): 依 Phase 12 完成情況開始  
**Phase 14+**: 派工系統後續用途（Dispatch Audit 等）  
**Phase 19** ✅: Real Hermes Dispatch Verification（2026-09-13 完成）  

見 [ROADMAP.md](./ROADMAP.md) 詳細計畫。
