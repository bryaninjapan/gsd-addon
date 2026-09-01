# 派工 Playbook — 異常情況處理指南

**日期**：2026-08-24  
**目的**：定義派工中常見問題的標準處理流程  
**受眾**：軍師（Claude Code）在派工遇到問題時的操作指南

---

## 什麼是 Playbook？

### 定義

```
Playbook = 標準劇本 = 針對特定問題的逐步解決方案

特徵：
  ✓ 針對已知問題（不是探索性調查）
  ✓ 經過驗證的解決步驟（不是猜測）
  ✓ 可重複執行（不是一次性特例）
  ✓ 明確的檢查點（知道何時成功）
```

### 類比

```
飛行員遇到引擎故障：
  ✗ 冷靜思考「該怎麼做？」（不夠）
  ✓ 按照「引擎故障 Playbook」的步驟執行（正確做法）
  
派工遇到 execute 失敗：
  ✗ 分析「為什麼失敗？該怎麼做？」（低效）
  ✓ 按照「Execute 失敗 Playbook」執行（高效）
```

---

## 派工 Playbook 的結構

### 標準格式

```
# Playbook 名稱
**名稱**：<簡短描述>
**觸發條件**：<何時使用此 playbook>
**預期結果**：<解決後應該達成的狀態>

## 檢查清單（Pre-flight）
- [ ] <檢查項 1>
- [ ] <檢查項 2>
- [ ] <檢查項 3>

## 步驟（逐步執行）
1. <第一步>
2. <第二步>
3. <第三步>

## 驗證（確認成功）
- [ ] <驗證項 1>
- [ ] <驗證項 2>

## 失敗時的備選方案
如果上述步驟不成功，執行備選流程...

## 相關 Playbook
- 類似問題：[Playbook Name]
- 後續步驟：[Playbook Name]
```

---

## 派工常見異常情況 Playbook 集

### Playbook 1：MODE=execute 中途失敗

**名稱**：Execute 失敗恢復  
**觸發條件**：
```
MODE=execute 產出 SUMMARY.md
Status = BLOCKED 或 IN_PROGRESS
（部分任務完成，部分失敗）
```

**預期結果**：
```
✓ 識別失敗原因（Type A/B/C 中的哪一類）
✓ 解決 blocking issue
✓ 重新執行派工
✓ SUMMARY.md Status = COMPLETE
```

---

#### 檢查清單（Pre-flight）

```
☐ 有 SUMMARY.md（知道哪些任務失敗）
☐ 已讀 SUMMARY.md 的「Blocking Issues」段落
☐ git 工作目錄清潔（無未提交改動）
☐ 已備份重要檔案（萬一需要回滾）
```

---

#### 步驟 1：分析失敗原因

```bash
# 1.1 讀取 SUMMARY.md
cat .planning/phases/<phase>/SUMMARY.md | grep -A 10 "Blocking Issues"

# 1.2 檢查失敗類型
# ✓ Type A（安全問題）— 應自動修復
# ✓ Type B（死代碼）— 應自動清理
# ✓ Type C（業務決策）— 需人工決策
# ❓ Type D（系統錯誤）— 需檢查派工系統

# 1.3 讀 git log 查看已完成的任務
git log --oneline | grep "<phase>" | head -10
```

---

#### 步驟 2：根據失敗類型應對

##### 2a. 如果是 Type A 失敗（安全問題未修復）

```
症狀：
  "DEV_SKIP_AUTH 未被移除"
  或
  "Hardcoded secrets 仍存在"

應對：
  ☐ 檢查 execute.md 的 Section A 邏輯
  ☐ 確認 Exp 2 版本已使用
  ☐ 檢查代碼是否符合掃描模式
  ☐ 如不符合，更新 execute.md
  ☐ 重新執行 MODE=execute

預期：
  [security] commits 應自動產出
```

##### 2b. 如果是 Type B 失敗（死代碼未清理）

```
症狀：
  "未使用的 imports 仍在代碼中"
  或
  "廢棄函數未被刪除"

應對：
  ☐ 檢查 execute.md 的 Section A.2 邏輯
  ☐ 驗證 grep 檢查是否準確
  ☐ 手動檢查是否有誤判（仍被引用）
  ☐ 若有誤判，更新 execute.md 的檢查條件
  ☐ 重新執行 MODE=execute

預期：
  [cleanup] commits 應自動產出
```

##### 2c. 如果是 Type C 失敗（業務決策需人工）

```
症狀：
  "SUMMARY.md 列舉了決策點，等待人工選擇"
  例：ID 生成策略選擇

應對：
  ☐ 閱讀 SUMMARY.md 中的「Open Questions」
  ☐ 了解決策選項和各選項的影響
  ☐ 根據 PROJECT.md 或 business 需求做決策
  ☐ 在 PLAN.md 或 PROJECT.md 中記錄決策
  ☐ 重新執行 MODE=execute（executor 會應用新決策）

預期：
  SUMMARY.md Status 轉為 COMPLETE
  決策不再作為 blocking issue
```

##### 2d. 如果是 Type D 失敗（派工系統錯誤）

```
症狀：
  "命令執行失敗"
  "檔案權限問題"
  "git 錯誤"

應對：
  ☐ 檢查錯誤訊息（看 debug log）
  ☐ 驗證 TARGET_DIR 權限
  ☐ 驗證 git 狀態（是否在 detached HEAD）
  ☐ 檢查磁碟空間
  ☐ 確認網路連線（若涉及遠端派工）
  ☐ 修復系統問題
  ☐ 重新執行 MODE=execute

預期：
  系統錯誤消除，派工繼續
```

---

#### 步驟 3：重新執行派工

```bash
# 3.1 重新執行（executor 會 skip 已完成的任務）
MODE=execute TARGET_DIR=/path bash ./scripts/gsd-dispatch.sh <phase>

# 3.2 監測執行進度
tail -f .planning/soldier-logs/phase-<phase>-*.log

# 3.3 等待完成
# 派工可能需要 5-30 分鐘（取決於任務複雜度）
```

---

#### 驗證（確認成功）

```
☐ SUMMARY.md Status = COMPLETE（無遺留 blocking issues）
☐ 新的 git commits 產出（已完成的任務）
☐ 代碼改動正確（檢查 git diff）
☐ 無新的 error（檢查 debug log）
```

---

#### 失敗時的備選方案

##### 如果重新執行仍然失敗

```
方案 A：清除中間狀態，重新開始
  ☐ git reset --hard <last-known-good-commit>
  ☐ rm .planning/phases/<phase>/SUMMARY.md
  ☐ 重新執行 MODE=execute
  ❌ 風險：丟失已完成的任務

方案 B：降級計劃，縮小範圍
  ☐ 修改 PLAN.md，移除失敗的任務
  ☐ MODE=revise 重新規劃
  ☐ 重新執行 MODE=execute
  ✅ 推薦：保留進度，分階段完成

方案 C：人工介入
  ☐ 檢查 debug log 深度診斷
  ☐ 修改代碼直接完成任務（跳過派工）
  ☐ 後續派工只驗收（MODE=code-review）
  ⚠️ 謹慎：破壞派工流程完整性
```

---

#### 相關 Playbook

- 後續：[Playbook 2: CODE-REVIEW 發現嚴重問題]
- 參考：[Playbook 4: 派工完全失敗排查]

---

### Playbook 2：CODE-REVIEW 發現 [CRITICAL] 問題

**名稱**：代碼審查失敗恢復  
**觸發條件**：
```
MODE=code-review 產出 REVIEW.md
Status = NEEDS_FIXES
有 [CRITICAL] 或 [HIGH] 級別的問題
```

**預期結果**：
```
✓ 修復所有 CRITICAL 問題
✓ 重新執行 MODE=code-review
✓ REVIEW.md Status = PASS
```

---

#### 檢查清單

```
☐ 有 REVIEW.md（知道發現了什麼問題）
☐ 已分類問題（CRITICAL / HIGH / MEDIUM / LOW）
☐ 已評估修復難度和影響
☐ 已設定修復優先級
```

---

#### 步驟

```
1. 讀 REVIEW.md 中的 [CRITICAL] 問題列表

2. 對每個 [CRITICAL] 問題：
   ☐ 理解問題根源
   ☐ 評估修復方案
   ☐ 修改代碼修復
   ☐ 本地測試（若可能）
   ☐ git add & commit

3. 重新執行 MODE=code-review
   MODE=code-review bash ./scripts/gsd-dispatch.sh <phase>

4. 驗證
   ☐ REVIEW.md Status = PASS
   ☐ 無新的 [CRITICAL] 問題
```

---

#### 失敗時的備選方案

```
如果 [HIGH] 問題無法解決：
  ☐ 評估業務影響
  ☐ 如影響不大（如性能微調），可進行 MODE=verify
  ☐ 如影響大（如功能缺陷），必須修復

如果發現問題是計劃錯誤（不是實現錯誤）：
  ☐ 更新 PLAN.md
  ☐ 執行 MODE=check 重新驗證
  ☐ 可能需要回到 MODE=revise
```

---

### Playbook 3：VERIFY 未達成所有 Criteria

**名稱**：驗收不通過恢復  
**觸發條件**：
```
MODE=verify 產出 VERIFICATION.md
Status = PARTIAL 或 FAILED
（部分或全部 success criteria 未達成）
```

**預期結果**：
```
✓ 根據失敗 criteria 進行改進
✓ 重新驗收
✓ Status = VERIFIED
```

---

#### 步驟

```
1. 分析失敗 criteria
   ☐ 讀 VERIFICATION.md
   ☐ 識別哪些 criteria 未達成
   ☐ 評估是「實現問題」還是「規劃問題」

2. 根據問題類型應對：

   2a. 實現問題（代碼未完成功能）
       → 修改代碼 → git commit → 重新 MODE=verify
   
   2b. 規劃問題（計劃本身有缺陷）
       → 更新 PLAN.md → MODE=revise → MODE=execute → MODE=verify
   
   2c. 測試問題（驗收標準本身有問題）
       → 修改 VERIFICATION.md 中的 criteria → 重新 MODE=verify

3. 重新執行 MODE=verify
   MODE=verify bash ./scripts/gsd-dispatch.sh <phase>
```

---

#### 何時可以接受 Status = PARTIAL

```
✓ 可接受情況：
  ├─ 次要功能未完成（後續 sprint 改進）
  ├─ 性能優化尚未進行（功能正確但速度可改進）
  └─ 文檔尚未完成（功能已正確）

❌ 不可接受情況：
  ├─ 核心功能未達成
  ├─ 已知 bug 未修復
  └─ 安全問題未解決
```

---

### Playbook 4：派工完全失敗（exit code ≠ 0）

**名稱**：派工系統故障排查  
**觸發條件**：
```
派工脚本 exit code 非 0
無 log 產出或 log 為空
派工無任何產出（SUMMARY.md 不存在）
```

---

#### 檢查清單

```
☐ 派工指令是否正確（MODE、PHASE、TARGET_DIR）
☐ TARGET_DIR 存在且是 git 倉庫
☐ git 工作目錄清潔
☐ ROADMAP.md 存在
☐ 磁碟空間充足
☐ 網路連線正常（若涉及遠端派工）
```

---

#### 排查步驟

```
1. 檢查派工指令
   bash ./scripts/gsd-dispatch.sh <phase>
   # 是否有拼寫錯誤？

2. 檢查環境
   ls -la <TARGET_DIR>/.planning/
   # ROADMAP.md 是否存在？
   
   git -C <TARGET_DIR> status
   # 是否是有效的 git 倉庫？

3. 用 debug 模式執行派工
   bash -x ./scripts/gsd-dispatch.sh <phase> 2>&1 | head -100
   # 卡在哪一步？

4. 檢查派工脚本修復
   grep "PHASE_SECTION" ./scripts/gsd-dispatch.sh | head -5
   # 是否使用了修復版本（允許空 section）？

5. 檢查前置條件
   # MODE=plan 需要 RESEARCH.md？
   # MODE=execute 需要 PLAN.md Status = PASS？
```

---

#### 常見原因與修復

| 症狀 | 原因 | 修復 |
|------|------|------|
| exit code 1，無輸出 | ROADMAP section 空 | 確認派工脚本已修復 |
| permission denied | 檔案權限問題 | `chmod +x ./scripts/gsd-dispatch.sh` |
| PHASE not found | PHASE 格式錯誤 | 檢查 PHASE 是否符合 `^[0-9]+(\.[0-9]+)?$` |
| git: not a repository | TARGET_DIR 不是 git 倉庫 | 檢查路徑，或執行 `git init` |
| opencode: command not found | 環境問題 | 檢查 opencode 安裝，運行 `which opencode` |

---

## 派工 Playbook 快速索引

| Playbook | 觸發條件 | 解決時間 | 難度 |
|----------|---------|---------|------|
| Execute 失敗恢復 | SUMMARY.md Status ≠ COMPLETE | 5-30 分 | 中 |
| Code-Review 失敗恢復 | REVIEW.md 有 [CRITICAL] 問題 | 30-120 分 | 高 |
| Verify 未通過 | VERIFICATION.md Status = PARTIAL/FAILED | 30-120 分 | 中 |
| 派工完全失敗 | exit code ≠ 0，無日誌 | 10-30 分 | 高 |
| Plan 驗證失敗 | PLAN-CHECK.md Status = FAILED | 60-180 分 | 高 |

---

## 如何使用 Playbook

### 當派工遇到問題時

```
1. 確認現象（STATUS、錯誤訊息）
   ↓
2. 查找匹配的 Playbook（依據觸發條件）
   ↓
3. 執行 Pre-flight 檢查清單
   ↓
4. 依序執行 Playbook 步驟
   ↓
5. 執行驗證檢查
   ↓
6. ✅ 問題解決 或 ⚠️ 執行備選方案
```

---

## Playbook 的維護

### 什麼時候更新 Playbook？

```
✓ 發現 Playbook 中的步驟不適用
✓ 遇到新的異常情況
✓ 找到更快的解決方法
✓ 環境或工具有變化
```

### 如何記錄新 Playbook？

```
每次派工遇到異常情況：
  ☐ 記錄症狀（STATUS、錯誤訊息）
  ☐ 記錄應對步驟（什麼做法最終成功）
  ☐ 記錄耗時（評估難度）
  ☐ 定期回顧並正式化成 Playbook
```

---

## 結論

**Playbook 的價值**：

```
沒有 Playbook：
  派工失敗 → 停頓 → 分析 → 嘗試 → 重複
  效率低，容易出錯

有 Playbook：
  派工失敗 → 查找 Playbook → 按步驟執行 → 快速恢復
  效率高，流程清晰
```

**建議**：
1. 先用理論 Playbook 運作派工
2. 遇到實際問題時，記錄差異
3. 每月更新一次 Playbook
4. 建立「派工異常情況日誌」作為 Playbook 源頭

