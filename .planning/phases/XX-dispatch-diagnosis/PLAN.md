# Phase XX: Dispatch Diagnosis System

**狀態**: 🔄 規劃中（編號待定，預期 Phase 12）

**目標**: 建立派工失敗自動診斷系統，派工失敗時自動告訴用戶根本原因和解決方案

**背景**: Phase 1-11 完成了派工執行、日誌記錄、中央審計系統。現在需要建立派工失敗的自動診斷能力，讓用戶不再需要手動翻 log 推斷原因。

---

## 現狀分析

**派工統計**（104 個派工）:
- 總派工數：104
- 失敗派工數：6（失敗率 5.8%）
- 涉及項目：gsd-addon、btcethdivergence

**已發現的失敗 pattern**：
1. E-OPENCODE-SERVER-ERROR（3 次，HIGH 優先級）
2. E-HARD-TIMEOUT（2 次，MEDIUM 優先級）
3. E-BASH-SYNTAX-ERROR（1 次，MEDIUM 優先級）
4. E-ACCOUNT-FRAUD-DETECTION（1 次，HIGH 優先級）

**相關 wiki 文檔**：
- gsd-dispatch-opencode-server-error.md
- 2026-08-20-gsd-addon-opencode-not-auto-exit.md
- gsd-dispatch-wrapper-bug-fix.md
- wave-1-partial-execution-diagnosis.md

---

## 成功標準

- [x] 掃描 104 個派工記錄，發現 4 個 pattern（已完成）
- [ ] patterns/dispatch-errors.json 包含 ≥10 個已知 error pattern（目前 4 個，可擴展）
- [ ] gsd-test 診斷準確率 ≥90%
- [ ] dispatch-diagnose.workflow.yml 能自動給出根本原因 + 解決方案
- [ ] 覆蓋 gsd-addon 和 btcethdivergence 遇過的所有派工失敗情況（6/6）
- [ ] 支持多個項目的派工診斷（gsd-addon、soapwavehealing、btcethdivergence、etf-flow-database 等）

---

## Wave 計劃

### Wave 1: 數據整理與 Pattern 庫建立（Tracer）

**目標**: 掃描所有派工日誌，建立完整的 error pattern 庫

**任務**:

1. **Task 1.1**: 整理初版 pattern 庫
   - 輸入：已發現的 4 個 pattern + wiki 文檔
   - 輸出：`.gsd-test/patterns/dispatch-errors.json`
   - 包含：pattern ID、name、description、symptoms、source、severity

2. **Task 1.2**: 掃描 ClaudeWiki 補充 pattern
   - 讀取 wiki 的派工失敗記錄（日期 MD、project 子文件夾）
   - 從 wiki 提取額外的 pattern（如有）
   - 補充到 patterns 庫

3. **Task 1.3**: 建立 pattern 匹配規則
   - 定義 error signature（如何從 log 提取關鍵信息）
   - 定義匹配邏輯（如何找到相似的 pattern）
   - 定義置信度計算（TOP 1 vs TOP 3 vs TOP 5）

**交付物**:
- `.gsd-test/patterns/dispatch-errors.json`（5-10 個 pattern）
- `.gsd-test/patterns/match-rules.md`（匹配規則文檔）

**時間估算**: 2-3 小時

---

### Wave 2: 診斷工具實現（Core Implementation）

**目標**: 實現自動診斷引擎和 workflow

**任務**:

1. **Task 2.1**: 實現 log 分析工具
   - 檔案：`.gsd-test/engine/log_analyzer.py`
   - 功能：
     - 讀取 manifest.json（派工元數據）
     - 讀取 debug.log（派工過程詳情）
     - 提取 error signature（exit code、錯誤信息、timestamps）
   - 輸出：結構化的 error object

2. **Task 2.2**: 實現 pattern 匹配器
   - 檔案：`.gsd-test/engine/pattern_matcher.py`
   - 功能：
     - 根據 error signature 匹配已知 pattern
     - 計算置信度
     - 返回 TOP N 個可能的 pattern（根據置信度）
   - 輸出：診斷結果（pattern ID + 置信度 + 根本原因 + 解決方案）

3. **Task 2.3**: 實現診斷 workflow
   - 檔案：`.gsd-test/workflows/dispatch-diagnose.workflow.yml`
   - 功能：
     - 接收派工停止後的 manifest.json 路徑
     - 自動調用 log_analyzer + pattern_matcher
     - 生成可讀的診斷報告
   - 輸出：diagnostic-report.md

**交付物**:
- log_analyzer.py（自動提取 error signature）
- pattern_matcher.py（自動匹配 pattern）
- dispatch-diagnose.workflow.yml（診斷 workflow）

**時間估算**: 6-8 小時

---

### Wave 3: 測試、驗證與文檔（Hardening）

**目標**: 確保診斷準確率 ≥90%，編寫使用指南

**任務**:

1. **Task 3.1**: 單元測試
   - 測試 log_analyzer 能正確提取 error signature
   - 測試 pattern_matcher 能正確匹配已知 pattern
   - 覆蓋所有 6 個派工失敗情況
   - 目標：≥90% 準確率

2. **Task 3.2**: E2E 測試
   - 測試完整的診斷流程（manifest → diagnostic-report）
   - 測試多項目場景（gsd-addon、btcethdivergence 等）
   - 驗證輸出報告的可讀性

3. **Task 3.3**: 誤判處理
   - 當置信度 <50% 時，如何處理？
   - 是否要返回多個可能？TOP 幾個？
   - 建立「未知錯誤」的上報機制

4. **Task 3.4**: 編寫使用指南
   - 檔案：`docs/DISPATCH-DIAGNOSIS-GUIDE.md`
   - 內容：
     - 快速開始（一句話說明）
     - 使用方式（如何跑診斷）
     - 理解診斷結果（如何看 diagnostic-report）
     - 常見問題（FAQ）

**交付物**:
- tests/test-dispatch-diagnose.sh（診斷測試套件）
- docs/DISPATCH-DIAGNOSIS-GUIDE.md（使用指南）
- diagnostic-report.md 範例（展示輸出格式）

**時間估算**: 3-4 小時

---

## 關鍵決策

### 1. Diagnosis 只在失敗時運行
- 派工成功 → 不診斷
- 派工失敗 → 用戶手動運行 gsd-test --workflow dispatch-diagnose.workflow.yml
- 原因：用戶習慣是派工停止後才會想診斷

### 2. 多項目支持
- gsd-test 在目標項目（soapwavehealing、btcethdivergence 等）運行
- 自動讀取 `.planning/soldier-logs/`
- 診斷結果如果是 gsd-addon bug，會告訴用戶「需要在 gsd-addon 修復」

### 3. 置信度和返回數量
```
置信度 >80%  → 返回 TOP 1（最相似）
置信度 50-80% → 返回 TOP 3（可能相似）
置信度 <50%  → 返回 TOP 5 + 建議提交 issue
```

### 4. 與 gsd-dispatch 的關係
- gsd-dispatch 負責「執行派工」
- gsd-test 負責「診斷派工失敗」
- 兩者獨立，各司其職

---

## 依賴關係

- ✅ Phase 9: Dispatch Central Audit Log - Tracer（manifest.json 結構）
- ✅ Phase 10: Dispatch Audit System - Hardening（log 收集機制）
- ✅ Phase 1-11: 所有歷史派工記錄（pattern 初始化數據）

---

## 交付物清單

**Wave 1**:
- [ ] `.gsd-test/patterns/dispatch-errors.json`（初版 pattern 庫，5-10 個 pattern）
- [ ] `.gsd-test/patterns/match-rules.md`（匹配規則文檔）

**Wave 2**:
- [ ] `.gsd-test/engine/log_analyzer.py`（log 分析工具）
- [ ] `.gsd-test/engine/pattern_matcher.py`（pattern 匹配器）
- [ ] `.gsd-test/workflows/dispatch-diagnose.workflow.yml`（診斷 workflow）

**Wave 3**:
- [ ] `tests/test-dispatch-diagnose.sh`（測試套件）
- [ ] `docs/DISPATCH-DIAGNOSIS-GUIDE.md`（使用指南）
- [ ] `docs/DISPATCH-DIAGNOSIS-EXAMPLES.md`（示例和常見問題）

---

## 時間估算

| Wave | 任務 | 時間 |
|------|------|------|
| Wave 1 | 數據整理 + Pattern 庫 | 2-3 小時 |
| Wave 2 | 工具實現 | 6-8 小時 |
| Wave 3 | 測試 + 文檔 | 3-4 小時 |
| **總計** | | **11-15 小時** |

預期完成時間：**1-2 天**（全職）

---

## 風險與緩解

| 風險 | 影響 | 緩解 |
|------|------|------|
| Pattern 庫不夠完整 | 無法診斷某些失敗 | 設置「未知錯誤」上報機制，逐步補充 |
| 誤判率高 | 診斷結果不可信 | 使用置信度 + 返回多個可能 |
| 跨項目兼容性 | 某個項目無法診斷 | 提前測試所有 4 個項目 |

---

## 下一步

1. **確認本 PLAN**（與用戶確認）
2. **開始 Wave 1**（數據整理）
3. **迭代反饋**（每個 Wave 後評估進度）

---

**詳細規劃**: 本文檔
**相關文檔**: 見 .planning/phases/ 目錄
**進度追蹤**: 見 STATE.md
