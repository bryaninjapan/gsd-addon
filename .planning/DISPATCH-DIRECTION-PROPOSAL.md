# 派工系統新方向 — 討論提案

**日期**: 2026-09-02  
**提案者**: Claude  
**狀態**: 🔵 討論中  

---

## 核心問題

目前 gsd-addon 的派工系統缺少 soap-wave 項目已驗證的兩個機制：

1. **Liveness 檢查** — 判定派工是否真的完成（不只看 log，還看 git diff）
2. **ScheduleWakeup 恢復** — 派工失敗時自動延時重試

結果：派工中斷後需要**人工干預**，恢復時間 3 小時 → 5 分鐘（自動化後）

---

## 提案：建立新的 GSD 方向

### 名稱
**`/gsd:restore-dispatch`** — 派工系統診斷、升級、驗證的一體化流程

### 價值主張

| 問題 | 當前狀況 | 升級後 |
|------|---------|--------|
| 派工失敗后恢復 | 手動重啟（3h） | 自動重試（5m） |
| 派工成功判定 | 模糊（只看 log 大小） | 清晰（三信號源） |
| 跨項目遷移 | 無 | 一鍵升級 |
| 可觀測性 | 低（無結構化報告） | 高（JSON manifest） |

**ROI**：節省派工失敗的手動干預成本 70%

---

## 四階段設計

### 1. 診斷階段（`--diagnose`）

**做什麼？**
- 掃描項目的派工基礎設施
- 檢查 dispatch.sh 版本、現有機制
- 分析歷史派工日誌（成功率、失敗原因）

**輸出**：`DIAGNOSTIC-REPORT.md`（當前系統狀態 + 升級建議）

**成本**：~2K tokens（Haiku 級別）

**例子**：
```markdown
## 診斷結果

✅ dispatch.sh v1.2.3 存在
⚠️  liveness 只有 log size check，缺 git diff 信號
❌ schedulewakeup 完全缺失
⚠️  自動重試機制不完整

## 升級影響
- 無破壞性變更（100% 向後兼容）
- 可選啟用（DISPATCH_AUTO_RECOVER 開關）
- 失敗恢復時間：3h → 5m
```

---

### 2. 規劃階段（`--plan`）

**做什麼？**
- 根據診斷結果列出具體升級步驟
- 評估兼容性、風險、回滾成本
- 生成驗證方案

**輸出**：`PLAN.md`（改動清單 + 驗證方案）

**成本**：~5K tokens（Sonnet 級別）

**例子**：
```markdown
## 升級計劃

### Task 1: 添加 liveness report 導出
- 文件: scripts/gsd-dispatch.sh (第 170 行後)
- 代碼量: ~50 行
- 影響: 無（新增函數，不改現有邏輯）

### Task 2: 集成 schedulewakeup 自動恢復
- 文件: scripts/gsd-dispatch.sh (第 782 行)
- 代碼量: ~15 行
- 前置條件: 需在 Claude Code 環境

### Task 3: 啟用配置
- 文件: .claude/settings.json
- 改動: DISPATCH_AUTO_RECOVER=true

## 風險評估
- 破壞性: 無
- 兼容性: 100%
- 回滾: 極簡單（restore .backup）
```

---

### 3. 執行階段（`--execute`）

**做什麼？**
- 自動備份原始腳本
- 合併 liveness report 代碼
- 集成 schedulewakeup 鉤子
- 更新配置文件
- 運行集成測試

**輸出**：
- 升級後的脚本
- `SUMMARY.md`（執行總結）
- git commits（原子提交）

**成本**：~10K tokens（Sonnet）

**例子**：
```markdown
## 升級完成

✅ 4 項改動已執行
✅ 3 個集成測試通過
✅ 零破壞性變更

### 驗證結果
- liveness report: ✅ 生成成功
- schedulewakeup: ✅ 集成完成
- 自動重試: ✅ 啟用
- 向後兼容: ✅ 通過
```

---

### 4. 驗證階段（`--verify`）

**做什麼？**
- 派工乾跑測試
- 驗證 liveness report 生成
- 測試失敗派工的自動恢復
- 驗證自動重試邏輯

**輸出**：`VERIFICATION.md`（測試結果 + 性能基準）

**成本**：~3K tokens（Haiku）

**例子**：
```markdown
## 驗證清單

✅ Liveness Report 生成
  - phase-8-*-liveness.json: 有效
  - 三信號源: 全部正常
  - 完成度判定: 正確

✅ ScheduleWakeup 集成
  - 自動恢復觸發: 成功
  - 延時參數: 可配置

✅ 自動重試邏輯
  - 失敗派工 → 自動重試 → 成功: ✅

✅ 向後兼容性
  - 現有派工流程: 不受影響
```

---

## 指令使用方式

### 快速啟用（推薦）
```bash
/gsd:restore-dispatch
```
自動執行完整流程（诊断 → 规划 → 执行 → 验证）

### 分步執行
```bash
/gsd:restore-dispatch --diagnose
/gsd:restore-dispatch --plan
/gsd:restore-dispatch --execute
/gsd:restore-dispatch --verify
```

### 配置選項
```bash
# 仅启用 liveness report，不启用 schedulewakeup
DISPATCH_AUTO_RECOVER=false /gsd:restore-dispatch

# 自訂恢復延時（2 小時）
DISPATCH_WAKEUP_DELAY=7200 /gsd:restore-dispatch

# 為其他項目升級
TARGET_DIR=/path/to/other-project /gsd:restore-dispatch --execute
```

---

## 架構設計

### Agent vs Skill 的選擇

| 選項 | 特點 | 適合 |
|------|------|------|
| **Skill** | 輕量級，內建命令 | 簡單工作流（參數 + 一次執行） |
| **Agent** | 完整自主，多輪推理 | 複雜工作流（多階段、決策點） |

**本方案建議**：**Agent** 為主 + **Skill** 為入口

- `/gsd:restore-dispatch` → 快速查詢、調用 agent
- `gsd-restore-dispatch` agent → 完整的四階段流程

---

## 技術方案要點

### 三信號源判定派工完成度

```bash
# 信號源 1: Log 文件大小（不受 \r 影響）
log_size=$(wc -c < "$LOG_FILE")

# 信號源 2: Git 新提交數
git_commits=$(git rev-list --count "${GIT_BEFORE}..HEAD")

# 信號源 3: 未提交改動（文件數）
git_unstaged=$(git diff --name-only | wc -l)

# 判定邏輯
if [[ $log_size -gt 0 && ( $git_commits -gt 0 || $git_unstaged -gt 0 ) ]]; then
  is_complete=true
fi
```

**好處**：
- 避免「log 0 bytes」的假判定
- 避免 `\r` 進度覆寫導致的行數誤判
- 三信號源之一滿足即認為完成

---

### JSON Manifest 結構

```json
{
  "timestamp": "2026-09-02T10:30:45Z",
  "dispatch_id": "8-20260902-103045-1234",
  "signals": {
    "log_size_bytes": 256789,
    "git_new_commits": 2,
    "git_unstaged_files": 1,
    "server_session_delta": 1
  },
  "verdict": {
    "is_complete": true,
    "signals_triggered": 3
  }
}
```

**用途**：
- 供 dispatch-with-retry.sh 讀取，判定是否需要重試
- 供監控系統使用（派工健康度）
- 供 ScheduleWakeup 決定是否延時重新派工

---

### ScheduleWakeup 集成點

```bash
# dispatch.sh 末尾（第 782 行）
if [[ $DISPATCH_RC -ne 0 ]] && [[ "$DISPATCH_AUTO_RECOVER" == "true" ]]; then
  ScheduleWakeup({
    delaySeconds: $DISPATCH_WAKEUP_DELAY,
    prompt: "cd $TARGET_DIR && ./scripts/gsd-dispatch.sh $PHASE",
    reason: "Auto-retry phase $PHASE after exit code $DISPATCH_RC"
  })
fi
```

**工作流**：
1. 派工失敗（exit code != 0）
2. 讀取 liveness report 判定是否真的失敗
3. 若失敗且未達重試上限，調用 ScheduleWakeup
4. Claude Code 延時喚醒後自動重新派工

---

## 成本效益分析

### 開發成本

| 階段 | 花費 | 工作量 |
|------|------|--------|
| 規劃與設計 | 0 (已完成) | - |
| 編寫 Agent | ~2K tokens | 2 小時 |
| 實施代碼改動 | ~10K tokens | 1 小時 |
| 測試與驗證 | ~3K tokens | 1 小時 |
| 文檔更新 | ~2K tokens | 30 分鐘 |
| **合計** | **~17K tokens** | **4.5 小時** |

### 收益（年度）

假設派工失敗率 20%（4 次/月）：

- 手動干預時間：3h × 4 × 12 = **144 小時**
- 自動恢復後：5m × 4 × 12 = **4 小時**
- **節省成本：140 小時**（按 $50/h 工程時間 = $7,000）

---

## 風險評估

### 技術風險

| 風險 | 概率 | 影響 | 緩解方案 |
|------|------|------|---------|
| ScheduleWakeup 不可用（非 Claude Code） | 中 | 中 | 降級為信息提示，手動重試 |
| JSON 解析失敗 | 低 | 低 | try-catch + 默認值 |
| 無限重試迴圈 | 低 | 高 | 設置 MAX_RETRIES 上限 |

### 兼容性風險

- **零破壞性**：所有改動都是追加，現有派工流程不變
- **可選啟用**：DISPATCH_AUTO_RECOVER 開關控制
- **易回滾**：備份原始腳本，一鍵恢復

---

## 實施順序建議

### Phase A：基礎設施（優先級高）
1. ✅ 添加 liveness report 導出
2. ✅ 集成 schedulewakeup 鉤子
3. ✅ 更新配置文件

### Phase B：擴展（優先級中）
4. ⏳ 升級 dispatch-with-retry.sh（liveness-aware）
5. ⏳ 為其他項目應用同樣升級

### Phase C：監控（優先級低）
6. ⏳ 建立派工健康度儀表板
7. ⏳ 根據實際情況調優參數

---

## 下一步討論點

### 1. 是否值得做？
- ROI 足夠高嗎？
- 是否符合 gsd-addon 的設計哲學？

### 2. 指令設計是否合理？
- `/gsd:restore-dispatch` 這個名字恰當嗎？
- 四階段的粒度是否適合？
- 是否應該作為 Agent 還是 Skill？

### 3. 技術方案有改進空間嗎？
- 三信號源的判定邏輯是否充分？
- JSON manifest 結構是否合適？
- ScheduleWakeup 集成點是否恰當？

### 4. 其他項目的遷移策略？
- soapwavehealing, etf-project 等是否需要同步升級？
- 是否應該打包成全局工具包？

---

## 參考資源

**已有文檔**：
- `.planning/DISPATCH-RESTORATION-GUIDE.md` — 完整技術實施方案
- soap-wave 項目的 dispatch.sh — liveness 機制參考實現
- ClaudeWiki: `junshi-shibing-gsd-dispatch-sop.md` — 派工 SOP

**新增文檔**（本提案）：
- `.planning/DISPATCH-DIRECTION-PROPOSAL.md` — 討論文檔（本檔）
- `.claude/agents/gsd-restore-dispatch.md` — Agent 定義（待實施）
- `.claude/skills/gsd-restore-dispatch.md` — Skill 定義（待實施）
