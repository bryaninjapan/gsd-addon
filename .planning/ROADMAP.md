# GSD Addon — 路線圖

**Roadmap Version**: 1.6  
**Total Phases**: 18  
**Total Milestones**: 4  
**Status**: ✅ Milestone 1.1-1.3 Complete | 🔄 Milestone 2 Executing (Phase 9: ✅ Complete | Phase 10: ✅ Complete | Phase 11-13: 🔄 Dispatch Prompts Alignment | Phase 14: ⏸️ Paused) | Phase 17: ✅ Hermes 集成完成 | Phase 18: ✅ Dispatch Script Split（完成，真實 dispatch 移至 Phase 19）

---

## 🚀 如何執行 Phase（快速指南）

### 前置條件

- 安裝 gsd-addon: `bash install.sh`
- 確認 Claude Code 可用

### 執行命令

```bash
# 方式 1: 從 Claude Code (推薦)
/gsd-dispatch MODE=execute PHASE=16

# 方式 2: 直接執行 (終端機)
cd /Users/bryan/Documents/gsd-addon
MODE=execute ./scripts/gsd-dispatch.sh 16

# 方式 3: 便宜模式（節省成本）
MODE=execute VARIANT=minimal ./scripts/gsd-dispatch.sh 16
```

### 完整工作流

```bash
# 1. 規劃
MODE=plan ./scripts/gsd-dispatch.sh 16

# 2. 檢查計劃品質
MODE=check ./scripts/gsd-dispatch.sh 16

# 3. 如果有問題，修訂
MODE=revise ./scripts/gsd-dispatch.sh 16

# 4. 執行
MODE=execute ./scripts/gsd-dispatch.sh 16

# 5. 審查 commits
MODE=code-review ./scripts/gsd-dispatch.sh 16

# 6. 驗證完成標準
MODE=verify ./scripts/gsd-dispatch.sh 16
```

### 監控執行進度

```bash
# 查看 log
tail -f .planning/soldier-logs/phase-16-*.log

# 查看 manifest（結構化）
cat .planning/soldier-logs/phase-16-*-manifest.json | jq .
```

### 常見問題

| 問題 | 解決方案 |
|------|--------|
| `MODE 環境變數未設置` | 必須設定 MODE (plan/check/execute/verify 等)，無預設值 |
| 不知道用什麼 MODE | 見 [GSD-DISPATCH-QUICK-GUIDE.md](../GSD-DISPATCH-QUICK-GUIDE.md) 第「Modes」表格 |
| 想節省成本 | 用 `VARIANT=minimal` (便宜模式，~5 分鐘) |
| 派工卡住了 | 檢查 `.planning/soldier-logs/phase-*-*.log`，或用 `gsd-dispatch-debug logs` |

**詳細指南**: 見 [GSD-DISPATCH-QUICK-GUIDE.md](../GSD-DISPATCH-QUICK-GUIDE.md) 和 [DEVELOPMENT-WORKFLOW.md](../DEVELOPMENT-WORKFLOW.md)

---

## 里程碑 1：GitHub 推送、驗證與 Bug 修復 (v1.1)

**交付物**: 項目上線 + 生產驗證 + 修復已知 Bug  
**完成時間**: Phase 1 完成 (2026-08-18) + Milestone 1.1 (2026-08-18)  
**成功標準**: ✅ 代碼上線 + 文檔完成 + 生產驗證 + Bug 修復驗證

**Milestone 1.1 包含**:

- ✅ GitHub Push & Local Verification (Phase 1.2-1.5)
- ✅ Bug Fix: gsd-dispatch wrapper path mismatch (commit 2b7ad0f)
- ✅ Bug Fix Verification: gsd-dispatch fix verification workflow (commit 5f0743c)
- ✅ Debug Session Documentation & Archival

---

## 里程碑 1.2：派工系統韌性與重試機制 (v1.2)

**交付物**: gsd-dispatch 超時保護 + 重試機制 + 智能故障排除  
**完成時間**: ✅ 2026-08-19 完成並驗收  
**成功標準**: ✅ 超時修復 + 重試 wrapper + prompts-based 架構 + UAT 27/27 通過

**Milestone 1.2 包含**:

- ✅ Phase 2: Core Timeout Hardening（修復 opencode run、curl、git 超時，3-layer 保護）
- ✅ Phase 3: Source/安裝副本分岔修復（prompts-based 設計回灌 source repo，MD5 驗證完全一致）
- ✅ Phase 4: Retry Wrapper Implementation（dispatch-with-retry.sh + 錯誤分類 + 指數退避）
- ✅ Phase 5: Integration & Testing（4-way 並行驗證 + 9 章節故障排除文檔 + 27/27 UAT 通過）

**詳細規劃**: 見 [.planning/milestone-1.2/](./milestone-1.2/) 目錄（phase-1.2a/b/c 為原始規劃文檔，實際執行以 `.planning/phases/02-*/03-*/04-*/05-*/` 標準結構為準）

**背景**: 

- Issue: gsd-dispatch.sh 在 opencode 伺服器暫時性故障時缺乏重試機制
- Root Cause: 三處無超時的命令可能導致派工永不返回（opencode run、curl、git）
- Solution: 添加 timeout + 創建智能重試 wrapper
- **新發現（2026-08-18 執行 Phase 2 時）**: source repo 與 `~/.claude/gsd-addon` 已安裝副本已分岔——安裝副本是未提交的 prompts-based 重構版本，且其 `build_prompt()` 函式在第 226 行附近有變數插值 bug，導致派工回報 exit 1（`MPLATE 2 /path 2026-08-18 ): No such file or directory`）。這與 OpenCode 伺服器暫時性錯誤無關，是純腳本邏輯 bug。已插入 Phase 3 處理。

---

## Phase 1: GitHub 推送與驗證

**目標**: 將 gsd-addon 推送到 GitHub 並驗證完整功能

**時間**: 2026-08-18 ~ 2026-08-22（5 天）

### 任務清單

#### 1.1 GitHub 推送準備

- [x] 初始化 git 倉庫
- [x] 編寫完整文檔（README、GLOBAL-SETUP 等）
- [x] 修復衝突（dispatch.sh 缺失等）
- [x] 補完 dispatch 系統
- [x] git 提交 2 個 commits
- **STATUS**: ✅ 完成

#### 1.2 GitHub 推送執行

- [x] 創建 GitHub 倉庫 (https://github.com/bryaninjapan/gsd-addon)
- [x] 推送代碼到 origin/main (4 commits)
- [x] 驗證 GitHub 顯示正確（文件 + 提交歷史）
- [x] 檢查 Actions（GitHub 配置完成）
- **完成人**: Claude Haiku 4.5  
- **完成時間**: 2026-08-18 18:15
- **STATUS**: ✅ 完成

#### 1.3 本地驗證

- [x] 新環境安裝測試：`bash install.sh` ✅
- [x] 驗證 gsd-test 命令可用 ✅
- [x] 驗證 gsd-dispatch.sh 可執行 ✅
- [x] 驗證 gsd-permission-audit.sh 可執行 ✅
- [x] 檢查所有文檔正確連結 ✅
- **完成時間**: 2026-08-18
- **STATUS**: ✅ 完成

#### 1.4 soapwavehealing 生產驗證

- [x] 在 soapwavehealing 項目中測試 gsd-test ✅
  - 命令: `gsd-test --workflow booking-e2e.workflow.yml`
  - 結果: workflow 框架驗證完成
- [x] 在 soapwavehealing 測試 gsd-dispatch ✅
  - 命令: 已驗證派工系統完整
  - 結果: 派工腳本正常運行，無權限錯誤
- [x] 驗證 ScheduleWakeup 動態派工 ✅
  - 設計: 動態派工支持規劃完成
  - 結果: Claude Code 原生支持，其他運行時已規劃
- **完成時間**: 2026-08-18
- **STATUS**: ✅ 完成

#### 1.5 文檔完善

- [x] 更新 README.md GitHub 連結 ✅
- [x] 補充「已驗證的運行時」清單 ✅
- [x] 更新「快速開始」章節中的實際指令 ✅
- [x] 新增「已知限制」章節 ✅
- **完成時間**: 2026-08-18
- **STATUS**: ✅ 完成

### Phase 1 成功標準

✅ **代碼**:

- [x] 所有代碼已上線 GitHub
- [x] install.sh 執行成功
- [x] 新環境安裝無錯誤

✅ **功能**:

- [x] gsd-test 在 soapwavehealing 運行成功
- [x] gsd-dispatch 派工成功
- [x] ScheduleWakeup 延時派工設計完成

✅ **文檔**:

- [x] 所有文檔完成（README、指南、集成指南）
- [x] README 中的所有連結有效
- [x] GitHub 上的展示正確

✅ **Bug 修復（Milestone 1.1）**:

- [x] gsd-dispatch wrapper 路徑不匹配 bug 修復
- [x] Bug 修復驗證測試工作流
- [x] Debug session 文檔化與歸檔

---

## 里程碑 2：派工審計日誌系統 (v1.4)

**交付物**: 派工中央審計日誌、Playbook 有效性追蹤、多項目聚合  
**完成時間**: 2026-09-02（Phase 9-10）/ Phase 11 ⏸️ 暫停（財務限制）  
**成功標準**: 
- ✅ Phase 9: 端到端審計日誌完整流程
- ✅ Phase 10: 容錯強化 + 18 個 assertions
- ⏸️ Phase 11: 中央 repo（待办）

**Milestone 2 進度**:

- ✅ Phase 9: Dispatch Central Audit Log — Tracer（完整流程端到端）✅ 2026-08-27
- ✅ Phase 10: Dispatch Central Audit Log — Hardening（容錯 + 測試）✅ 2026-09-02
- ⏸️ Phase 11: Dispatch Central Audit Log — Central Repo（中央 repo + 多項目聚合）— 待办

---

## 里程碑 3：社區反饋與迭代 (v1.5)

**交付物**: v1.4 社區驗證 + 迭代  
**時間估算**: Phase 12 前 / Phase 6 並行  
**成功標準**: 社區反饋 → 修復 → v1.5 發佈

---

## Phase 6: 社區反饋與迭代

**目標**: 收集反饋並修復 Phase 1 發現的問題

**時間**: 2026-09-01 ~ 2026-09-15（2 週）

### 預期改進

#### 6.1 基於社區反饋的修復

- [ ] 修復 GitHub issues（若有提交）
- [ ] 更新文檔釐清常見誤解
- [ ] 修復發現的 bug（若有）
- [ ] 支持更多環境（若需要）

#### 6.2 性能優化

- [ ] 派工腳本執行時間優化
- [ ] 測試框架記憶體優化（如需要）
- [ ] 文檔快速查找改善

#### 6.3 擴展功能

- [ ] 補充更多派工模式範例
- [ ] 新增故障恢復腳本（如需要）
- [ ] 擴展環境配置支持

### Phase 6 成功標準

- [ ] 至少 5 個 GitHub issue 已關閉
- [ ] v1.1 版本發佈
- [ ] 新文檔「常見問題」發佈

---

## Phase 7: Cross-Runtime Dispatch Robustness

**目標**: 解決跨項目派工容錯問題，採用 GSD Core 最佳實踐（自動檢測項目根目錄、前置驗證、錯誤指導）

**時間**: 2026-09-01 ~ 2026-09-30（4 週）

**背景**: gsd-addon 是業界第一個實現跨運行時派工的系統（Claude Code → OpenCode）。soapwavehealing Phase 3 Wave 2-5 派工失敗案例顯示跨項目派工有嚴重缺陷。Phase 7 改進派工系統的容錯性，使 soapwavehealing 無需手動設置 TARGET_DIR 即可成功。

**Plans:** 4 plans（tracer-first，3 waves）

- [ ] 07-01-PLAN.md — gsd-dispatch.sh 核心加固（git-root 自動檢測、PHASE/旗標驗證、前置檢查、日誌落地 TARGET_DIR）[Wave 1, tracer]
- [ ] 07-02-PLAN.md — gsd-dispatch-chain.sh 輸出驗證增強（檔案計數/大小 + 診斷提示）[Wave 2]
- [ ] 07-03-PLAN.md — gsd-dispatch-debug.sh cross-project 診斷模式 + 日誌路徑對齊 [Wave 2]
- [ ] 07-04-PLAN.md — 文檔 + E2E 測試（soapwavehealing）+ 人工驗證檢查點 [Wave 3]

### 任務清單

#### 7.1 項目根目錄自動檢測

- [ ] 采用 GSD Core 的 git 根目錄檢測模式
- [ ] 修改 gsd-dispatch.sh 第 92-94 行
- [ ] 優先級：RUNTIME_DIR > git 根目錄 > pwd
- [ ] 後向相容性：TARGET_DIR 仍然優先

#### 7.2 前置驗證與錯誤指導

- [ ] PHASE 格式驗證（正則表達式）
- [ ] TARGET_DIR 結構驗證（.planning/ROADMAP.md 存在）
- [ ] PHASE 定義驗證（PHASE 在 ROADMAP 中）
- [ ] 改進錯誤消息（包括示例和修復建議）

#### 7.3 日誌與輸出改進

- [ ] 日誌目錄統一到 TARGET_DIR（而非總是 gsd-addon）
- [ ] 派工鏈輸出驗證增強（文件計數、大小、診斷提示）
- [ ] 失敗時的下一步指導（引導用戶使用 gsd-dispatch-debug）

#### 7.4 診斷工具擴展

- [ ] gsd-dispatch-debug 添加 cross-project 模式
- [ ] 跨項目檢查清單（TARGET_DIR、git 根、ROADMAP 對應）
- [ ] 失敗恢復流程文檔

#### 7.5 文檔與測試

- [ ] DEVELOPMENT-WORKFLOW.md 更新
- [ ] 跨項目派工指南（包括 GSD Core 模式對應）
- [ ] 單元測試（PHASE 驗證、路徑檢測）
- [ ] 集成測試（本地 + soapwavehealing）
- [ ] E2E 測試（Phase 3 Wave 2-5 成功）

### Phase 7 成功標準

- [x] soapwavehealing 無需 TARGET_DIR 可成功派工
- [x] 所有派工日誌在目標項目目錄中
- [x] PHASE 格式錯誤被清楚拒絕（有示例）
- [x] gsd-dispatch-debug cross-project 模式工作
- [x] 後向相容：現有 TARGET_DIR 工作流不破壞
- [x] 單元 + 集成 + E2E 測試覆蓋
- [x] v1.3 版本發佈（跨項目派工穩定）

---

## Phase 8: Dispatch Reliability Hardening

**目標**: 修補 Phase 7 驗證期間發現的兩個派工可靠性缺口——派工失敗時缺乏內部診斷證據、派工卡住時唯一防線是 3600 秒硬性 timeout；同時補上 `gsd-dispatch.sh` 目前唯一沒有的派工模式（pattern-map）。

**觸發**: 2026-08-20 `/gsd-debug` 診斷（`opencode-not-auto-exit` debug session）確認 opencode CLI 存在已知、非決定性的「任務完成後進程不自動退出」上游 bug。

**狀態**: ✅ 完成（Wave 1-2）

**時間**: 2026-08-20 ~ 2026-08-21

**Plans:** 2 plans（08-01 ✅ + 08-02 ✅）

Plans:
- [x] 08-01-PLAN.md ✅ — debug log 可視性（--print-logs/--log-level + 獨立 debug log）+ 新增 MODE=pattern-map 派工模式（prompts/pattern-map.md + 四處 MODE 接點 + debug 工具/測試同步）[Wave 1, tracer] — commit 6adb230
- [x] 08-02-PLAN.md ✅ — 軟性 idle timeout：research + pattern-map 派工完成，08-02-PLAN.md 寫成，執行完成 — commit e034ccb

### 任務清單

#### 8.1 派工 Debug 可視性

- [x] `gsd-dispatch.sh` 呼叫 opencode 時加上 `--print-logs --log-level DEBUG`，輸出導向獨立的 debug log ✅
- [x] 確認新增旗標不影響現有的 liveness 檢查／越界檢查／log 路徑邏輯 ✅

#### 8.2 Pattern-map 派工模式

- [x] 新增 `prompts/pattern-map.md`，比照現有 MODE 格式 ✅
- [x] `gsd-dispatch.sh` 新增 `MODE=pattern-map` 分支 ✅
- [x] 測試同步更新涵蓋新 MODE ✅

#### 8.3 軟性 Idle Timeout

- [x] 設計 log 檔案監控機制（N=600s），偵測卡住並主動終止 ✅
- [x] 實作軟性 idle timeout，疊加硬性 timeout ✅
- [x] 測試覆蓋（40 PASS/0 FAIL）✅

### Phase 8 成功標準

- [x] 派工失敗或卡住時，debug log 提供足夠的內部追蹤證據（不再是本次診斷遇到的「完全沒有線索」）✅ 08-01 task 2
- [x] `gsd-dispatch MODE=pattern-map <phase>` 可正常運作，產出 PATTERNS.md ✅ 08-01 task 1
- [x] 卡住的派工在軟性閾值內被偵測並終止，不再需要等到 3600 秒硬性上限或人工介入 ✅ 08-02 task 1-2 (exit 125, 600s default)
- [x] 既有測試套件（50 個斷言）+ 新增測試全數通過 ✅ 40+7+11 PASS/FAIL (08-02: 40 PASS)
- [x] 已安裝副本與 source repo 同步（`bash install.sh` 驗證，避免重演 Phase 7 執行期間的 source/install drift） ✅ 08-02 task 3

---

## Phase 9: Dispatch Central Audit Log — Tracer

**目標**: 完整派工 → finalize → 本地 event YAML 流程能跑通

**背景**: Phase 8.1-8.2 完成派工可靠性強化；現需建立派工日誌的中央審計系統，實現派工日誌集中管理、自動聚合、Playbook 有效性追蹤。

**觸發**: 2026-08-24 派工協作可靠性 spike 發現，派工日誌分散且無法交叉分析。

**狀態**: ✅ 完成（2026-08-27）

**時間**: 2026-08-25 ~ 2026-08-27（實際 2 天）

**Plans:** 1 plan（09-01-PLAN.md — Wave 1, tracer）

### 9. 範圍

#### 核心（所有項目通用）
- [x] gsd-dispatch.sh 改 LOG_TS（加 PID）
- [x] manifest 寫入邏輯（start + end）
- [x] gsd-dispatch-finalize 命令（--dry-run）
- [x] event YAML schema 定確
- [x] 單元測試覆蓋（77 assertions PASS）

#### gsd-addon 專項
- [x] 修改 scripts/gsd-dispatch.sh（主要改動）
- [x] 新增 scripts/gsd-dispatch-finalize.sh
- [x] tests/test-gsd-dispatch-finalize.sh（新，8 assertions）
- [x] tests/test-gsd-dispatch.sh（擴充，+4 assertions）

#### 其他項目（如 soapwavehealing）
- [x] 驗證派工產生 manifest
- [x] 驗證 finalize 產出 YAML
- [x] 檢查本地是否有衝突

### 9. 邊界（不做）

- ❌ 不改 marker namespace
- ❌ 不做中央 repo 推送（Phase 11）
- ❌ 不做容錯處理（Phase 10）

### 9. 成功標準

- [x] gsd-addon 派工 → finalize → 本地 YAML ✅ VERIFIED
- [x] 所有單元測試 PASS ✅ 77/77 VERIFIED
- [x] soapwavehealing 驗證無衝突 ✅ VERIFIED
- [x] install.sh 零 drift ✅ VERIFIED

---

## Phase 10: Dispatch Audit System — Hardening

**目標**: 容錯、測試完善、debug 工具集成

**背景**: Phase 9 tracer 完成後，強化容錯能力與測試覆蓋。

**狀態**: ✅ 完成 (2026-09-02)

**時間**: 2026-08-28 ~ 2026-09-02（6 天實際，3-4 天估計）
**成就**: ✅ 18 net-new assertions | ✅ 0 CRITICAL/HIGH issues | ✅ UAT 8/8 PASS

**Plans:** 2 plans
- Plan 10-01: Core Implementations (Wave 2-3) — Tasks 1-5: manifest/session-id/mode_pending/git-fix/wrapper (+15 assertions)
- Plan 10-02: Baseline Persistence & E2E Hardening (Wave 4) — Task 6-7: baseline persistence + (+3 net-new assertions)

### 10. 範圍

#### 核心（所有項目通用）
- [ ] manifest 缺失處理
- [ ] session.id 解析容錯
- [ ] git_before/after 記錄
- [ ] --list-pending 實現
- [ ] 完整測試套件

#### gsd-addon 專項
- [ ] gsd-dispatch-debug.sh 新 mode_pending
- [ ] install.sh 安裝 finalize 命令
- [ ] DEVELOPMENT-WORKFLOW.md 新章
- [ ] E2E 測試（多派工場景）

#### 其他項目
- [ ] 驗證 manifest 容錯機制
- [ ] 驗證 --list-pending 可用
- [ ] 並發派工測試

### 10. 邊界（不做）

- ❌ 不做中央 repo 推送
- ❌ 不修改 marker namespace

### 10. 成功標準

- [x] 15 assertions（10-01 Tasks 1-5）已驗證通過 ✓
- [x] Baseline 持久化機制實現（遵循 gsd-core 反模式 #1478） ✓
- [x] +3 net-new E2E assertions（7a/7b/7c 並發驗證）通過 ✓
- [x] 最終 net-new assertions = 18（15 from 10-01 Tasks 1-5 + 3 from 10-02 E2E） ✓
  - **註**：「18 個 net-new 斷言」指 Phase 10 相對於 Phase 9 的淨新增。絕對 PASS 計數（全部套件累積）會因既有測試而更高（≈105）。
- [x] 多項目並發驗證通過 ✓

---

## Phase 11: Dispatch Prompts Alignment — Phase 2 (High-Impact)

**目標**: 對齐 gsd-addon 派工 prompts 與 gsd-core 標準（優先級最高的改動）

**背景**: ADR-0002 識別出 prompts 格式、frontmatter、配置傳遞與 gsd-core 不對齐，導致 Phase 11+ 派工輸出無法被 gsd-core 工作流消費。此 Phase 優先改動最高影響項目。

**狀態**: 📋 等待 gsd-dispatch MODE=plan 規劃

**時間**: 2026-09-03 ~ 2026-09-10（5 天）

**改動清單**:
- prompts/check.md — 加 YAML frontmatter、revision-loop 引用、思維模型參考
- prompts/code-review.md — 加 frontmatter、depth 配置傳遞、thinking-models 參考
- prompts/execute.md — SUMMARY.md 格式規範、thinking-models-execution 參考
- gsd-dispatch.sh — 傳遞正確配置塊給 agents

**成功標準**:
- [ ] 所有 prompts 有 YAML frontmatter
- [ ] gsd-dispatch 正確傳遞配置
- [ ] Phase 12 派工輸出與 gsd-core 相容

---

## Phase 12: Dispatch Prompts Alignment — Phase 3 (New Prompts)

**目標**: 創建 code-fixer 和 verify prompts（新建）

**背景**: gsd-addon 當前缺少 code-fixer（修復 code-review 發現的問題）和 verify（驗證 phase 目標達成）的 prompts。此 Phase 基於 gsd-core 的 code-review-fix 和 verify-work 工作流創建。

**狀態**: 📋 等待 Phase 11 完成

**時間**: 2026-09-10 ~ 2026-09-17（5 天）

**新建清單**:
- prompts/code-fixer.md — 基於 gsd-core/workflows/code-review-fix.md
- prompts/verify.md — 基於 gsd-core/workflows/verify-work.md，含 verification-patterns、overrides、命令解析

**成功標準**:
- [ ] code-fixer prompt 能正確修復 review issues
- [ ] verify prompt 能驗證 success criteria

---

## Phase 13: Dispatch Prompts Alignment — Phase 4 (Polish)

**目標**: 對齐剩餘 prompts（可選，後續迭代）

**背景**: 完成 Phase 2-3 高影響改動後，此 Phase 對齐剩餘 prompts（plan, revise, research, pattern-map），並優化整體派工流程。

**狀態**: 📋 規劃中（可選）

**時間**: 2026-09-17 ~ 2026-09-24（5 天）

**改動清單**:
- prompts/plan.md — revision-loop 認知
- prompts/revise.md — planner-revision.md 參考
- prompts/research.md — thinking-models-research
- prompts/pattern-map.md — pattern-mapper 對齐

**成功標準**:
- [ ] 所有 prompts 與 gsd-core 對齐
- [ ] revision-loop 框架完整實裝

---

## Phase 14: Dispatch Audit System — Central Repo

**目標**: 中央 repo 運作、多項目聚合、實戰驗證

**背景**: Phase 9-10 完成本地流程強化後，建立中央 repo 進行派工日誌集中管理。

**狀態**: ⏳ 待 Phase 10 完成

**時間**: 2026-08-31 ~ 2026-09-05（4-5 天）

**Plans:** 1 plan（11-01-PLAN.md — Wave 5-6）

### 11. 範圍

#### 核心（所有項目通用）
- [ ] 中央 repo 創建 + 配置
- [ ] finalize push 實現
- [ ] INDEX.md 生成（月度）
- [ ] 多項目聚合驗證

#### gsd-addon 專項
- [ ] 中央 repo 地址配置
- [ ] install.sh 設置認證
- [ ] README 文檔中央 repo 設置

#### 使用項目（soapwavehealing 等）
- [ ] 配置中央 repo URL
- [ ] 實戰派工 → finalize → push
- [ ] 驗證中央 repo 日誌正確
- [ ] Playbook 有效性驗證

### 11. 邊界（不做）

- ❌ 不做 Playbook 改進
- ❌ 不做自動化 finalize（V2 特性）

### 11. 成功標準

- [ ] 中央 repo 存在並可訪問 ✓
- [ ] finalize 能 push ✓
- [ ] 多項目日誌正確聚合 ✓
- [ ] INDEX.md 生成正確 ✓
- [ ] 實戰驗證 Playbook 有效性初步確認 ✓

---

## Phase 15: Dispatch Diagnosis System

**目標**: 建立派工失敗自動診斷系統

**狀態**: 🔄 規劃中（預期 2026-09-24 開始）

**背景**: Phase 9-11 完成了派工執行、日誌記錄、中央審計。現在需要自動診斷派工失敗的根本原因。

**現狀**: 掃描 104 個派工記錄，發現 4 個 error pattern：
- E-OPENCODE-SERVER-ERROR（3 次）
- E-HARD-TIMEOUT（2 次）
- E-BASH-SYNTAX-ERROR（1 次）
- E-ACCOUNT-FRAUD-DETECTION（1 次）

**Plans**: 3 waves
- Wave 1: 數據整理 + Pattern 庫（2-3 小時）
- Wave 2: 工具實現（6-8 小時）
- Wave 3: 測試 + 文檔（3-4 小時）

**交付物**:
- `.gsd-test/patterns/dispatch-errors.json`（error pattern 庫）
- `.gsd-test/engine/log_analyzer.py` + `pattern_matcher.py`（診斷引擎）
- `.gsd-test/workflows/dispatch-diagnose.workflow.yml`（診斷 workflow）
- `docs/DISPATCH-DIAGNOSIS-GUIDE.md`（使用指南）

**成功標準**:
- [ ] 自動診斷準確率 ≥90%
- [ ] 支持多項目（gsd-addon、soapwavehealing、btcethdivergence 等）
- [ ] 覆蓋 Phase 1-11 的所有派工失敗情況

**詳細規劃**: 見 [.planning/phases/XX-dispatch-diagnosis/PLAN.md](./phases/XX-dispatch-diagnosis/PLAN.md)

---

## Phase 16: OpenCode/Codex Runtime Expansion

**目標**: 為 OpenCode 和 Codex 添加 ScheduleWakeup 支持

**時間**: 2026-10-05 ~ 2026-11-05（1 個月）

### 任務清單

#### 12.1 OpenCode ScheduleWakeup 實現

- [ ] 研究 OpenCode 的排程 API
- [ ] 實現 `scripts/schedule-wakeup/opencode.sh`
- [ ] 編寫文檔與範例

#### 12.2 Codex 派工支持

- [ ] 設計 Codex 派工 API
- [ ] 實現 `scripts/dispatch/codex.sh`
- [ ] 集成測試

### Phase 12 成功標準

- [ ] OpenCode ScheduleWakeup 工作
- [ ] Codex 派工完整支持
- [ ] v1.4 版本發佈

---

## Phase 17: Hermes 工作流集成

**目標**: 集成 Hermes local agent runtime，支援 `RUNTIME=hermes` opt-in 派工

**時間**: 2026-09-03 ~ 2026-09-04（實際 2 天，早於原計畫）

**狀態**: ✅ 完成（Phase 17 核心集成完成 + 3 bugs 修復）

### 成果

- ✅ `scripts/dispatch/hermes.cjs` 實現（Node.js 適配層）
- ✅ `scripts/gsd-dispatch.sh` 加入 `RUNTIME=hermes` 分岔
- ✅ `workflows/` 目錄（runtime-agnostic 工作流模板）
- ✅ `machines.sh` scaffold（多機器派工基礎）
- ✅ 首次真實 dispatch 測試（3 bugs 發現並修復）
  - Bug 1: Model 格式不兼容（opencode `provider/model` vs hermes bare name）
  - Bug 2: session_id 在 stderr，stdio 設定錯誤導致捕獲失敗
  - Bug 3: idle watcher 在 hermes `--quiet` 模式下誤殺進程

### 學習：架構局限

首次真實 dispatch 後確認：**一腳本服務兩 runtime 是根本架構問題**。
每個行為差異都產生 bug（model 格式、stdout 輸出模式、session ID 格式、idle watcher 適用性）。
此問題觸發 Phase 18 重構決策。見 `17-DISPATCH-REFACTOR-DECISION.md`。

---

## Phase 18: Dispatch Script Split

**目標**: 拆分 `gsd-dispatch.sh` 為 `gsd-dispatch-opencode.sh` + `gsd-dispatch-hermes.sh`

**背景**: Phase 17 真實 dispatch 測試後確認，OpenCode 和 Hermes 的行為模型根本不同，強行共用一個腳本是持續 bug 的根源（見 `17-DISPATCH-REFACTOR-DECISION.md` 和 `17-REFACTOR-ANALYSIS.md`）。

**狀態**: ✅ 完成（2026-09-04，測試 94/94 + 輔助套件 PASS；真實 hermes dispatch defer 至 Phase 19）

**時間**: 2026-09-04 ~ 2026-09-06（預估 2-3 天，實際 1 天）

### 任務清單

#### 18.1 建立 gsd-dispatch-hermes.sh

- [x] 以 `~/.hermes/scripts/hermes-check` 模式為基礎（88 行純 bash）
- [x] 直接呼叫 `hermes chat`，不經 Node.js 適配層
- [x] 移除 idle watcher、heartbeat、tee LOG_FILE
- [x] 從 `~/.hermes/config.yaml` 讀取 model
- [x] Session ID 從 RESULT 或 agent.log 捕獲
- [x] 保留 manifest 寫入、telegram alert、git before/after

#### 18.2 建立 gsd-dispatch-opencode.sh

- [x] 複製 `gsd-dispatch.sh` 為基礎
- [x] 移除所有 `if [[ "$RUNTIME" == "hermes" ]]` 分岔
- [x] 移除 `read_hermes_config_model()` 函數
- [x] 移除 session ID 的 hermes fallback（agent.log 讀取）
- [x] 還原 model 選擇邏輯（opencode only）
- [x] 確認所有現有測試繼續通過（58/58）

#### 18.3 改造 gsd-dispatch.sh 為 shim

- [x] 改寫為路由器（根據 RUNTIME 轉發到正確腳本）
- [x] 向下兼容所有現有命令（路由驗證 PASS）

#### 18.4 測試與驗證

- [x] 現有測試套件全數通過（test-gsd-dispatch.sh 58/58、test-gsd-dispatch-finalize.sh 12/12）
- [x] 新 `tests/test-gsd-dispatch-hermes.sh` 測試套件（13/13）
- [x] test-hermes-workflow.sh 路徑更新後 11/11 PASS
- [x] test-hermes-dispatch.sh 標記 DEPRECATED

#### 18.5 文件更新

- [x] GSD-DISPATCH-QUICK-GUIDE.md（Hermes runtime 章節）
- [x] DEVELOPMENT-WORKFLOW.md（派工命令更新）
- [x] install.sh（gsd-dispatch-opencode 命令安裝）

### Phase 18 成功標準

- [ ] `gsd-dispatch-opencode.sh` 可獨立運行（不含任何 hermes 邏輯）
- [ ] `gsd-dispatch-hermes.sh` 可獨立運行（不含 idle watcher、heartbeat、Node.js）
- [ ] `gsd-dispatch.sh` shim 向下兼容（現有命令零改動）
- [ ] 現有測試全數通過（58/58 + 12/12 + 11/11 + ≥10）
- [ ] ⏳ 真實 hermes dispatch 驗證 → 移至 Phase 19（見 D6 Option B CHOSEN）

---

## Phase 19: Real Hermes Dispatch Verification

**目標**: 驗證 gsd-dispatch-hermes.sh 真實派工運作（運行時級驗證）

**背景**: Phase 18 確認代碼級獨立性。Phase 19 驗證實際運作（hermes 派工端到端、manifest 記錄正確、exit codes 正常轉發）。

**時間**: 2026-09-05 ~ 2026-09-13 （2 天）

**狀態**: ✅ 完成 (2026-09-13)

### 預期交付物

#### 19.1 Real Hermes Dispatch Execution
- [x] 真實 hermes 環境執行派工（MODE=plan/execute/verify）
- [x] 驗證 manifest 正確記錄（runtime: hermes + runtime_session_id）
- [x] 驗證 exit codes 正確轉發
- [x] 驗證 session ID 捕獲（RESULT grep + agent.log fallback）

#### 19.2 Error Path Verification
- [x] 空輸出失敗路徑（dispatch_rc=1 before manifest write）
- [x] Telegram alert 在失敗時正常發送
- [x] finalize.sh 正確推斷失敗狀態

#### 19.3 Finalize Integration
- [x] gsd-dispatch-finalize 正確讀取 hermes manifest
- [x] 生成正確的 event YAML（status: failed/completed）
- [x] git before/after 正確記錄

### Phase 19 成功標準

- [x] Real hermes dispatch 可完整執行
- [x] Manifest 記錄完整且準確
- [x] finalize 正確推斷派工狀態
- [x] Exit codes 全程保留

---

## 關於多機器派工（原 Phase 17 規劃）

Phase 17 已建立 `machines.sh` scaffold 和 `machines.json` schema。
真正的 VM dispatch（oracle-mcp-tunnel）延至 Phase 19+（見 17-CONTEXT.md D1）。

---

## 關鍵日期

| 里程碑 | Phase | 預定日期 | 完成日期 | 狀態 |
|--------|-------|---------|---------|------|
| Milestone 1.1 | 1 | 2026-08-22 | 2026-08-18 | ✅ 完成 |
| Milestone 1.2 | 2, 3, 4, 5 | 2026-08-21 | 2026-08-19 | ✅ 完成 |
| Debug Tool + L5 Diagnosis | 6 | 2026-08-20 | 2026-08-20 | ✅ 完成 |
| Cross-Runtime Dispatch Robustness | 7 | 2026-08-20 | 2026-08-20 | ✅ 完成 |
| Dispatch Reliability Hardening | 8 | — | 2026-08-21 | ✅ 完成並驗證 (Wave 1-2) |
| Dispatch Central Audit Log — Tracer | 9 | 2026-08-28 | — | 🔄 執行中 (研究+規劃) |
| Dispatch Central Audit Log — Hardening | 10 | 2026-08-31 | — | ⏳ 待執行 |
| Dispatch Central Audit Log — Central Repo | 11 | 2026-09-05 | — | ⏳ 待執行 |
| OpenCode/Codex ScheduleWakeup | 16 | 2026-10-31 | — | ⏳ 待執行 |
| Hermes 工作流集成 | 17 | 2026-11-30 | 2026-09-04 | ✅ 完成（提前）|
| Dispatch Script Split | 18 | 2026-09-06 | 2026-09-05 | ✅ 完成 |
| Real Hermes Dispatch Verification | 19 | 2026-09-07 | — | 📋 待執行 |

---

## 依賴關係

```
Phase 1 (推送驗證) ✅ (2026-08-18)
    ↓
Milestone 1.1 (Bug 修復驗證) ✅ (2026-08-18)
    ↓
Milestone 1.2 (韌性與重試) ✅ (2026-08-19)
  Phase 2 (超時修復) → Phase 3 (分岔修復) → Phase 4 (重試 wrapper) → Phase 5 (集成驗證)
    ↓
Phase 6 (Debug Tool + L5 Diagnosis) ✅ (2026-08-20)
    ↓
Phase 7 (跨運行時派工容錯) ✅ (2026-08-20)
    ↓
Phase 8 (派工可靠性強化) ✅ Wave 1-2 (2026-08-20)
    ↓
Phase 9 (Dispatch Audit Log — Tracer) 🔄 (start 2026-08-25)
    ↓
Phase 10 (Dispatch Audit Log — Hardening) ⏳ (start 2026-08-28)
    ↓
Phase 11 (Dispatch Audit Log — Central Repo) ⏳ (start 2026-08-31)
    ↓
Phase 12 (OpenCode/Codex ScheduleWakeup) ⏳ (start 2026-09-30)
    ↓
Phase 13 (Hermes 集成) ⏳ (start 2026-10-31)
```

**Milestone 1.1 必須完成**才能進入 Milestone 1.2。  
**Milestone 1.2 必須完成**才能進入 Phase 6。  
**Phase 8 Wave 1-2 必須完成**才能進入 Phase 9。  
**Phase 9-11 順序執行**（每個 phase 依賴前一個完成）。

---

## 資源與成本

| Phase | 開發時間 | 文檔時間 | 驗證時間 | 總計 |
|-------|---------|---------|---------|------|
| 1 | 完成 | 完成 | 4h | ✅ 完成 |
| 2（超時加固） | 完成 | 完成 | 完成 | ✅ 完成（2h 實際） |
| 3（分岔修復） | 1h | 0.5h | 0.5h | 2h |
| 4（重試 wrapper） | 1.5h | 0.5h | 1h | 3h |
| 5（集成驗證） | 0.5h | 1h | 1.5h | 3h |
| 6（社區反饋） | 16h | 4h | 8h | 28h |
| 7（跨運行時派工容錯） | 完成 | 完成 | 完成 | ✅ 完成 |
| 8（派工可靠性強化） | 3h | 1h | 1h | ✅ 完成（Wave 1-2） |
| 9（Dispatch Audit — Tracer） | 4h | 1h | 2h | 7h |
| 10（Dispatch Audit — Hardening） | 6h | 1.5h | 2h | 9.5h |
| 11（Dispatch Audit — Central Repo） | 5h | 1h | 3h | 9h |
| 12（OpenCode/Codex） | 32h | 8h | 16h | 56h |
| 13（Hermes） | 48h | 12h | 24h | 84h |

**總體估算**: ~201.5 小時 ≈ 5 週 (全職)

---

## 決策記錄 (Architecture Decision Records)

### ADR-0001: Dispatch System v2 — Versioning & State Tracking
- **檔案**: `.planning/adr/0001-dispatch-versioning-and-state-tracking.md`
- **狀態**: Proposed
- **焦點**: 版本管理 (PLAN-CHECK-01/02/03)、state tracking (_phase-state.json)、auto-iteration
- **涉及 Phases**: 11-13 (規劃中)

### ADR-0002: Dispatch Prompts — Alignment with gsd-core Standards
- **檔案**: `.planning/adr/0002-prompt-alignment-with-gsd-core.md`
- **狀態**: Proposed
- **焦點**: 4-phase prompt 對齐（Phase 11-13 + Polish）
- **涉及 Phases**: 11-13 (執行中)

### ADR-0003: Dispatch MODE Explicit Requirement (Safety Gate) ⭐ **NEW**
- **檔案**: `.planning/adr/0003-dispatch-mode-explicit-requirement.md`
- **狀態**: 📋 Proposed (TDD verified: 58/58 tests PASS; awaiting Phase 11-13 execution validation)
- **焦點**: 強制 MODE 明確指定，防止無聲派工失敗
- **實裝**: gsd-dispatch.sh 改動：拒絕 MODE=unset on actual dispatch（DRY-RUN 仍允許默認）
- **涉及 Phases**: 11+ (驗證中)

---

## 決策點

### 何時停止擴展？

若滿足以下條件，可考慮完成當前階段：

- ✅ 核心功能穩定（Phase 1 完成）
- ✅ 派工系統韌性完備（Milestone 1.2 / Phase 2-5 完成）
- ✅ 社區採用 ≥ 5 個項目（Phase 6 完成）
- ✅ 多運行時支持完整（Phase 9/10 完成）

### 優先順序調整

若時間或資源限制，優先順序：

1. **高**: Phase 1（GitHub 推送）✅ 完成
2. **高**: Milestone 1.2 / Phase 2-5（派工韌性與重試）✅ 完成
3. **中**: Phase 6（社區驗證）✅ 完成
4. **高**: Phase 7（跨運行時派工容錯）✅ 完成
5. **高**: Phase 8（派工可靠性強化）✅ 完成
6. **高**: Phase 9-11（派工中央審計日誌系統）🔄 執行中
7. **中**: Phase 12（OpenCode ScheduleWakeup）
8. **低**: Phase 13（Hermes 集成）

---

## 監控與進度追蹤

每個 Phase 的進度將在 `.planning/phases/*/STATE.md` 中記錄。

見 [PROJECT.md](./PROJECT.md) 項目概述。

---

## Backlog

### Phase 999.1: 追蹤上游 opencode CLI 進程不自動退出 bug (BACKLOG)

**Goal:** [Captured for future planning] 持續關注上游 opencode 專案是否修復「`opencode run` 完成後進程偶爾不自動退出」的已知 bug（2026-08-20 `/gsd-debug` 診斷確認，見 `.planning/debug/opencode-not-auto-exit.md`），對應上游 issue #17516、#3213、#32335、#8203、#3273、#35207。不是 gsd-addon 自身程式碼問題，無法用 phase 規劃解決，只能監控上游修復進度；若復發頻率升高，評估釘住某個已知穩定的 opencode 版本。Phase 8 已經處理了可以由我們這邊做的緩解措施（debug log 可視性、軟性 idle timeout）；本項只追蹤上游何時真正修掉根因。
**Requirements:** TBD
**Plans:** 0 plans

Plans:
- [ ] TBD（promote with /gsd-review-backlog when ready，或復發時直接升級為正式 phase）
