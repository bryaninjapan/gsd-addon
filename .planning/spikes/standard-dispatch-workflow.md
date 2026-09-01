# 標準派工業務流程（Golden Path）

**日期**：2026-08-24  
**目的**：定義派工的標準工作流程  
**受眾**：軍師（Claude Code）使用派工時的操作指南

---

## 完整派工工作流（標準路徑）

```
┌─────────────────────────────────────────────────────────────────┐
│                     派工工作流總覽                               │
└─────────────────────────────────────────────────────────────────┘

階段 1：研究（Research Phase）
  └─ MODE=research → RESEARCH.md

階段 2：規劃（Planning Phase）
  ├─ MODE=plan → PLAN.md
  └─ MODE=check → PLAN-CHECK.md

階段 3：修訂（Revision Phase，可選）
  └─ MODE=revise → 修訂 PLAN.md

階段 4：執行（Execution Phase）
  └─ MODE=execute → git commits + 代碼改動 + SUMMARY.md

階段 5：審查（Review Phase）
  └─ MODE=code-review → REVIEW.md

階段 6：驗收（Verification Phase）
  ├─ MODE=verify → VERIFICATION.md
  └─ MODE=pattern-map → 更新 PATTERNS.md（可選）

完成 ✅ Phase 已交付
```

---

## 分項流程詳解

### 階段 1：研究（Research Phase）

#### 何時需要
```
✅ 新 phase 或全新需求
✅ 需要了解現有代碼狀態
✅ 需要調查技術方案

❌ 已有 RESEARCH.md 且仍然適用
❌ 需求極度明確（簡單 bug fix）
```

#### 派工指令
```bash
MODE=research TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 派工前檢查清單
```
☐ TARGET_DIR 存在且是 git 倉庫
☐ .planning/ROADMAP.md 存在
☐ .planning/PROJECT.md 存在（建議有）
☐ requirements 或 REQUIREMENTS.md 存在
```

#### 產出物
```
.planning/phases/<phase>/<phase>-RESEARCH.md
內容：
  ├─ 1. Technical Requirements（技術需求）
  ├─ 2. Current State（現狀分析）
  ├─ 3. Recommended Approach（推薦方案，含 2+ 替代方案）
  ├─ 4. Common Pitfalls（常見陷阱）
  ├─ 5. Architectural Responsibility Map（架構責任圖）
  └─ 6. Open Questions（開放問題）
```

#### 驗收標準
```
✅ 所有 6 個段落都有內容
✅ 推薦方案有 2+ 替代方案
✅ 常見陷阱列有至少 3 個
✅ 開放問題 ≤ 20%（否則研究不完整）
✅ 結論清晰（能被 planner 使用）
```

#### 下一步
```
✅ 執行 MODE=plan 建立計劃
或
❌ 開放問題太多 → 回到 MODE=research 補充研究
```

---

### 階段 2a：規劃（Plan Mode）

#### 何時需要
```
✅ 已有 RESEARCH.md
✅ 需要建立執行計劃
✅ requirements 明確

❌ 已有 PLAN.md 且計劃仍適用
❌ 規模太大無法一次規劃
```

#### 派工指令
```bash
MODE=plan TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 派工前檢查清單
```
☐ RESEARCH.md 存在
☐ 開放問題已解決到 ≤ 20%
☐ .planning/PROJECT.md 存在（鎖定決策）
☐ .planning/ROADMAP.md 存在
```

#### 產出物
```
.planning/phases/<phase>/<phase>-PLAN.md
或
.planning/phases/<phase>/<phase>-<wave>-PLAN.md（波段式規劃）

格式：
  ├─ Frontmatter（元數據：phase, goal, waves）
  ├─ Architecture（架構圖）
  ├─ Wave 1 Tasks
  │  ├─ Task 1.1
  │  ├─ Task 1.2
  │  └─ ...
  ├─ Wave 2 Tasks
  └─ Success Criteria
```

#### 驗收標準
```
✅ 所有 tasks 都有 verify 命令
✅ 所有 tasks 都有清晰的依賴（depends_on）
✅ 波段式規劃時，各波清晰分層
✅ Success Criteria 明確且可測試
✅ Tasks 總數 ≤ 20（超過則需分解）
```

#### 下一步
```
✅ 執行 MODE=check 驗證計劃
```

---

### 階段 2b：計劃驗證（Check Mode）

#### 何時需要
```
✅ PLAN.md 已產出
✅ 需要驗證計劃品質（必須）

❌ PLAN.md 不存在
```

#### 派工指令
```bash
MODE=check TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 派工前檢查清單
```
☐ PLAN.md 存在
☐ .planning/PROJECT.md 存在
☐ 無 PLAN-CHECK.md（若有則 MODE=revise）
```

#### 產出物
```
.planning/phases/<phase>/PLAN-CHECK.md
內容：
  ├─ Status: PASS / FAIL / NEEDS_REVISION
  ├─ 發現的問題（若有）
  │  ├─ 問題 1：原因、修復方案
  │  ├─ 問題 2：...
  │  └─ ...
  └─ 建議（可選）
```

#### 驗收標準
```
✅ PLAN-CHECK.md Status = PASS 或 NEEDS_REVISION
❌ Status = FAIL 時需要重新規劃
```

#### 下一步
```
✅ Status = PASS → 執行 MODE=execute
⚠️ Status = NEEDS_REVISION → 執行 MODE=revise
```

---

### 階段 3：修訂（Revise Mode，可選）

#### 何時需要
```
✅ PLAN-CHECK.md Status = NEEDS_REVISION
✅ 需要根據檢查結果修訂計劃

❌ PLAN-CHECK.md Status = PASS
❌ PLAN-CHECK.md 不存在
```

#### 派工指令
```bash
MODE=revise TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 派工前檢查清單
```
☐ PLAN.md 存在
☐ PLAN-CHECK.md 存在（包含修訂建議）
☐ PLAN-CHECK.md Status = NEEDS_REVISION
```

#### 產出物
```
修訂後的 PLAN.md
新的 PLAN-CHECK.md（驗證修訂後的計劃）
```

#### 下一步
```
✅ 執行 MODE=check（驗證修訂後的計劃）
👉 重複 MODE=revise 直到 Status = PASS
```

---

### 階段 4：執行（Execute Mode）

#### 何時需要
```
✅ PLAN.md Status = PASS（MODE=check 通過）
✅ 需要實現計劃中的任務
✅ 代碼準備就緒（有可寫檔案）

❌ PLAN.md 不存在
❌ PLAN-CHECK.md Status ≠ PASS
```

#### 派工指令
```bash
MODE=execute TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>

# 或波段式執行
MODE=execute TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>.<WAVE>
```

#### 派工前檢查清單
```
☐ PLAN.md 存在且 Status = PASS
☐ .planning/PROJECT.md 存在（鎖定決策）
☐ git 倉庫清潔（無未提交改動，或已 stash）
☐ 代碼檔案可寫
```

#### 產出物
```
git commits：
  ├─ [security] 安全修復（若有）
  ├─ [cleanup] 死代碼清理（若有）
  ├─ <task-name>: 任務完成 commits（按順序）
  └─ ...

SUMMARY.md：
  ├─ Status: COMPLETE / BLOCKED / IN_PROGRESS
  ├─ Achievements: 完成的 tasks
  ├─ Blocking Issues: 遇到的 open questions
  └─ Next Steps: 下一步

代碼改動：
  └─ 按計劃實現的功能
```

#### 驗收標準（Exp 2 決策樹）
```
✅ Section A（安全 & 代碼質量）：DEV_*、secrets、死代碼自動修復
✅ Section B（任務執行）：所有 tasks 依序執行，verify 通過
✅ Section C（衝突列舉）：code/plan 衝突清晰列舉（非嘗試修復）
✅ SUMMARY.md Status = COMPLETE（無遺留問題）
```

#### 下一步
```
✅ Status = COMPLETE → 執行 MODE=code-review
⚠️ Status = BLOCKED → 解決 blocking issues 後重新執行
```

---

### 階段 5：程式審查（Code-Review Mode）

#### 何時需要
```
✅ MODE=execute 已完成（有 git commits）
✅ 需要審查實現的代碼品質

❌ git commits 不存在
❌ MODE=execute Status ≠ COMPLETE
```

#### 派工指令
```bash
MODE=code-review TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 派工前檢查清單
```
☐ PHASE 已執行（有 commits）
☐ git log 顯示新 commits
☐ SUMMARY.md 存在
```

#### 產出物
```
REVIEW.md：
  ├─ Status: PASS / NEEDS_FIXES / FAILED
  ├─ Findings（按嚴重程度排序）
  │  ├─ [CRITICAL]：必須修復
  │  ├─ [HIGH]：應該修復
  │  ├─ [MEDIUM]：建議修復
  │  └─ [LOW]：可選改進
  └─ Summary: 整體評估
```

#### 驗收標準
```
✅ Status = PASS：代碼符合標準
⚠️ Status = NEEDS_FIXES：有 HIGH/CRITICAL 需修復
❌ Status = FAILED：代碼質量不可接受
```

#### 下一步
```
✅ Status = PASS → 執行 MODE=verify
⚠️ Status = NEEDS_FIXES → 修復發現的問題 → 重新 MODE=code-review
```

---

### 階段 6a：驗收（Verify Mode）

#### 何時需要
```
✅ MODE=code-review Status = PASS
✅ 需要驗證 phase 目標達成
✅ 代碼已執行（有改動）

❌ MODE=execute 未完成
❌ MODE=code-review Status ≠ PASS
```

#### 派工指令
```bash
MODE=verify TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 派工前檢查清單
```
☐ PHASE 已執行
☐ SUMMARY.md 存在
☐ git commits 存在
☐ 代碼已部署或已測試
```

#### 產出物
```
VERIFICATION.md：
  ├─ Status: VERIFIED / PARTIAL / FAILED
  ├─ Success Criteria Coverage
  │  ├─ Criterion 1: ✅ PASS
  │  ├─ Criterion 2: ⚠️ PARTIAL
  │  └─ Criterion 3: ❌ FAIL
  ├─ Evidence（測試結果、日誌等）
  └─ Sign-Off（軍師確認）
```

#### 驗收標準
```
✅ Status = VERIFIED：所有 criteria 都達成
⚠️ Status = PARTIAL：大多數 criteria 達成，小問題
❌ Status = FAILED：主要 criteria 未達成
```

#### 下一步
```
✅ Status = VERIFIED → Phase 交付完成
⚠️ Status = PARTIAL → 記錄進度，後續改進
❌ Status = FAILED → 分析問題，決定是否回到 MODE=execute
```

---

### 階段 6b：模式更新（Pattern-Map Mode，可選）

#### 何時需要
```
✅ PHASE 執行完成
✅ 需要更新代碼模式参考（可選）
✅ 未來 phase 會參考這些模式

❌ PATTERNS.md 已經很新
❌ 沒有後續 phases
```

#### 派工指令
```bash
MODE=pattern-map TARGET_DIR=/path/to/project bash ./scripts/gsd-dispatch.sh <PHASE>
```

#### 產出物
```
PATTERNS.md：
  ├─ 新增加的代碼模式
  ├─ 最接近的類比（既有代碼中的相似實現）
  └─ 後續 phases 應採用的模式
```

#### 下一步
```
✅ 後續 phases 參考 PATTERNS.md 加快規劃
```

---

## 派工流程決策樹

### 何時執行哪個 MODE？

```
新 Phase
  ├─ 有 RESEARCH.md 且仍適用?
  │  ├─ YES → 跳過 research，執行 plan
  │  └─ NO  → 執行 research
  │
  ├─ 執行完 research 後
  │  └─ 執行 plan
  │
  ├─ 執行完 plan 後
  │  └─ 執行 check
  │
  ├─ check 結果?
  │  ├─ PASS → 執行 execute
  │  └─ NEEDS_REVISION → 執行 revise
  │
  ├─ revise 後
  │  └─ 重新執行 check
  │
  ├─ execute 完成後
  │  ├─ Status = COMPLETE → 執行 code-review
  │  └─ Status = BLOCKED → 解決問題後重新 execute
  │
  ├─ code-review 完成後
  │  ├─ Status = PASS → 執行 verify
  │  └─ Status = NEEDS_FIXES → 修復後重新 code-review
  │
  └─ verify 完成
     ├─ Status = VERIFIED → Phase 交付 ✅
     ├─ Status = PARTIAL → 記錄進度
     └─ Status = FAILED → 回到 execute 或 revise

可選：
  └─ 執行 pattern-map 更新模式参考
```

---

## 標準派工流程速查表

| 步驟 | MODE | 前置條件 | 產出 | 下一步 |
|------|------|---------|------|--------|
| 1 | research | requirements | RESEARCH.md | plan（或補充研究） |
| 2 | plan | RESEARCH.md | PLAN.md | check |
| 3 | check | PLAN.md | PLAN-CHECK.md | execute 或 revise |
| 3b | revise | PLAN-CHECK.md | 修訂的 PLAN.md | check |
| 4 | execute | PLAN.md (PASS) | commits + 代碼 | code-review 或 解決 |
| 5 | code-review | commits | REVIEW.md | verify 或 修復 |
| 6 | verify | 代碼改動 | VERIFICATION.md | 交付或 改進 |
| 6b | pattern-map | 代碼庫 | PATTERNS.md | 後續 phase |

---

## 異常情況處理

### 情況 1：RESEARCH.md 已存在，仍然適用

```
跳過 research：
  ✅ 直接執行 MODE=plan
  └─ 節省時間

何時跳過是安全的：
  ✅ RESEARCH.md 上次更新 < 1 周
  ✅RESEARCH.md 覆蓋的需求仍然有效
  ✅ 代碼庫變化不大

何時不能跳過：
  ❌ 需求已變化
  ❌ 代碼庫有重大重構
  ❌ 上次研究距今 > 2 周
```

### 情況 2：PLAN.md 已存在，需要重新規劃

```
刪除舊 PLAN.md，重新規劃：
  ✅ rm .planning/phases/<phase>/*-PLAN.md
  ✅ MODE=plan bash ./scripts/gsd-dispatch.sh <PHASE>
  
或修訂現有計劃：
  ✅ 保留 PLAN.md
  ✅ MODE=check 驗證
  ✅ MODE=revise 修訂
```

### 情況 3：Execute 中途失敗

```
部分任務完成，部分失敗：
  ✅ 檢查 SUMMARY.md（哪些 tasks 完成，哪些 blocked）
  ✅ 解決 blocking issues
  ✅ 重新執行 MODE=execute
  └─ executor 會 skip 已完成的 tasks
```

### 情況 4：Code-Review 發現多個問題

```
如果是 [CRITICAL] 或 [HIGH]：
  ✅ 修復所有 CRITICAL/HIGH 問題
  ✅ 重新執行 MODE=code-review
  └─ 確保沒有遺留問題

如果是 [MEDIUM] 或 [LOW]：
  ✅ 可選修復（根據優先級）
  ✅ 繼續進行 MODE=verify
  └─ 後續 phase 改進
```

### 情況 5：Verify 未達成所有 Criteria

```
如果大多數 criteria 通過（Status = PARTIAL）：
  ✅ 記錄進度（VERIFICATION.md）
  ✅ Phase 視為已交付，記錄改進項
  ✅ 後續 phase 或 sprint 改進

如果主要 criteria 未通過（Status = FAILED）：
  ✅ 分析根本原因
  ✅ 決定：重新執行 execute 或 revise plan
  └─ 取決於問題是實現問題還是規劃問題
```

---

## 派工工作流檢查清單

### 完整派工流程檢查

```
☐ 1. Research 完成
  ☐ RESEARCH.md 存在
  ☐ 開放問題 ≤ 20%

☐ 2. Planning 完成
  ☐ PLAN.md 存在
  ☐ 所有 tasks 有 verify 命令

☐ 3. Plan Verification 完成
  ☐ PLAN-CHECK.md 存在
  ☐ Status = PASS

☐ 4. Execution 完成
  ☐ SUMMARY.md 存在
  ☐ Status = COMPLETE
  ☐ git commits 存在
  ☐ 代碼改動正確

☐ 5. Code Review 完成
  ☐ REVIEW.md 存在
  ☐ Status = PASS（所有 CRITICAL/HIGH 問題已修復）

☐ 6. Verification 完成
  ☐ VERIFICATION.md 存在
  ☐ Status = VERIFIED 或 PARTIAL
  ☐ 所有 success criteria 已測試

Phase 已交付 ✅
```

---

## 快速參考：各 MODE 的關鍵檢查

```
MODE=research:
  ✓ 6 個段落完整
  ✓ 開放問題 ≤ 20%

MODE=plan:
  ✓ 所有 tasks 有 verify 指令
  ✓ dependencies 清晰

MODE=check:
  ✓ PLAN-CHECK.md Status 明確
  ✓ 問題清晰列舉

MODE=execute:
  ✓ SUMMARY.md Status 明確
  ✓ [security] & [cleanup] commits 正確

MODE=code-review:
  ✓ REVIEW.md Status 明確
  ✓ CRITICAL/HIGH 問題清單完整

MODE=verify:
  ✓ VERIFICATION.md Status 明確
  ✓ 所有 criteria 都測試過
```

---

## 結論

**標準派工業務流程**（Golden Path）：

```
研究 → 規劃 → 驗證 → 修訂(可選) → 執行 → 審查 → 驗收 → 完成
```

**關鍵原則**：
1. ✅ 各階段產出明確
2. ✅ 前置條件清晰
3. ✅ 下一步決定依據明確
4. ✅ 異常情況有應對方案
5. ✅ 全流程可追蹤與驗收

