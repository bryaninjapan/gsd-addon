---
name: Phase 10 Learning & Problem-Solving Journey
phase: 10
date: 2026-09-02
status: active
---

# Phase 10 Learning Document

## 問題發現與根本原因分析

### 第一輪：派工 Plan-Check（2026-09-01）

**發現**：原 10-01-PLAN.md（7 tasks）有 2 個 blockers + 5 warnings
- **B1**：Task 6 三份互相矛盾的測試規格 + `--list-pending` 字面引用
- **B2**：SC3 驗證命令 `tail -1 | grep "+ 20 PASS"` 結構性無法工作

**解決方案**：Plan split（10-01 Tasks 1-5 + 10-02 Tasks 6-7）✓

### 第二輪：修改 +20→+17（2026-09-02 早期）

**嘗試**：直接改 10-02-PLAN.md 的分配表從 +20→+17

**結果**：派工第三次檢查發現 **2 個新 blockers**（比之前還多！）
- **B1**（新）：G7 gate 結構性永遠失敗（`TOTAL == BASELINE` → 恆 false）
- **B2**（新）：10-01/10-02 測試重複定義，期別帳目不閉合（14/17/20 三個數字互相矛盾）

**啟發**：表面修改（改數字）無法解決根本的架構問題

---

## 根本原因根源調查

### 轉折點：查看 gsd-core

用戶建議查看 `gsd-core/references/` 以找到 baseline 持久化的現象。

**發現**：在 `planner-antipatterns.md` 中找到兩個關鍵反模式：

#### 反模式 #1478：Fabricated Numeric Baselines

```markdown
❌ 不要：grep '714 tests'（硬編碼數字）
✅ 應該：grep -E '[0-9]+ passed'（動態取得）

核心原則：
- 運行計數命令時，不要硬編碼數字
- 數字必須在本次會話中實測
```

**對我們的啟發**：
- B1 問題本質：沒有在 step 1 時持久化 BASELINE
- G7 gate 重新計算導致 `BASELINE == TOTAL`
- 解決方案：step 1 必須 `export BASELINE` 或寫檔持久化

#### 反模式 #1479：Error-Suppressing Fallbacks

```bash
❌ 不要：
EN=$(count en.json 2>/dev/null || echo "0")  # 掩蓋失敗
[[ "$EN" = "$DE" ]]  # 無法檢測真實問題

✅ 應該：
EN=$(count src/en.json)  # 讓失敗傳播
[[ "$EN" = "$DE" ]]
```

**對我們的啟發**：
- G7 gate 中的 `grep ... 2>&1 | awk ...` 掩蓋了失敗
- 導致 BASELINE 和 TOTAL 都不準確
- 解決方案：讓失敗傳播，不用 || 來掩蓋

---

## 問題的多層原因

### B1：G7 Gate 結構性失敗

**表層**：「改 +20→+17 就行」
**實層**：baseline 沒有持久化
**深層**：與 gsd-core 反模式 #1478 相同的缺陷

**根本原因鏈**：
1. Step 1 說「記下 baseline」但沒真的 export/寫檔
2. G7 gate 在同一個 shell 中重新計算 BASELINE 和 TOTAL
3. 兩個都是新計算的 → 相等 → 恆 false
4. 這違反了 gsd-core 的「Baseline 必須持久化」原則

### B2：測試所有權混亂

**表層**：「10-02 分配表總和 17，不是 20」
**實層**：10-01 和 10-02 各自聲稱要做同一批測試
**深層**：沒有明確的責任分工

**根本原因鏈**：
1. 原設計：10-01 Tasks 1-5 各有 step 3（測試）= 14 個 assertions
2. 同時 10-02 Task 6 分配表也列出 Tasks 1-5 的測試 = 14 個
3. 導致「誰應該寫這些測試？」的歧義
4. 期末帳目無法閉合（14 既定 + 17 計畫 ≠ 20 目標）

---

## 解決方案的推導過程

### 步驟 1：識別根本原因

不是數字錯誤，而是**架構設計缺陷**：
- B1：Baseline 管理不當（違反 gsd-core 反模式 #1478）
- B2：責任分工不清（違反 TDD 循環的明確性）

### 步驟 2：查找現成模式

在 gsd-core 中發現：
- **Baseline 持久化模式**：`export BASELINE` + 檔案備份
- **動態計數模式**：用 grep -E 而非硬編碼
- **失敗傳播模式**：不用 || 來掩蓋錯誤

### 步驟 3：應用到 Phase 10

**10-01：TDD 循環**
```
Task 1-5 各自的 step 3：
  3.1 RED（寫測試）
  3.2 GREEN（實現）
  3.3 VERIFY（確認通過）
結果：14 個 assertions，全部驗證完畢 ✓
```

**10-02：驗證層**
```
Step 1：量測 baseline，持久化
  export BASELINE
  echo "$BASELINE" > /tmp/gsd-baseline-phase10

Step 2-7：只做 net-new（3 個 assertions）
  7a/7b/7c 的 concurrent E2E 和跨項目驗證

Step 8：G7 gate 讀保存的 baseline
  [[ "$TOTAL" -ge $(($(cat /tmp/gsd-baseline-phase10) + 3)) ]]
```

結果帳目清晰：14 + 3 = 17（不是 20，ROADMAP 改為 17）

---

## 關鍵教訓

### 1. 不要猜測，要查找先例

❌ **我最初做的**：
- 看到「+20」報錯，直接改 +17
- 以為是數字計算問題

✅ **應該做的**：
- 查看 gsd-core 有沒有類似的問題
- 發現了反模式 #1478 和 #1479
- 直接指向根本原因

### 2. 派工報告是診斷工具，不是修復指南

❌ **我最初做的**：
- 派工說「分配表總和 17」，我就改成 17
- 派工說「G7 gate 有問題」，我沒深究

✅ **應該做的**：
- 派工報告指出「症狀」（數字不對）
- 但「根本原因」需要自己診斷（在 gsd-core 中找到）
- 診斷後的修復才有效

### 3. 架構設計比表面修改重要

❌ **表層修正**（只改數字）：
- 派工再次檢查發現新的 blockers
- 問題沒解決，反而暴露了更多

✅ **架構重設計**（明確分工 + baseline 持久化）：
- 根本解決 B1（baseline 問題）
- 根本解決 B2（責任分工）
- 帳目清晰、邏輯自洽

### 4. gsd-core 的反模式是跨 phase 的智慧

不是「Phase 10 特有的」問題，而是：
- 所有 phase 都可能犯反模式 #1478（硬編碼數字）
- 所有 phase 都可能犯反模式 #1479（掩蓋失敗）

**結論**：開發時主動查看 gsd-core/references，避免踩坑。

---

## 對未來 phase 的建議

### 當派工報告有 blockers 時：

1. **不要先改細節**（數字、文字）
2. **先診斷根本原因**
   - 查 gsd-core/references 有沒有相關反模式
   - 查本 phase 的前版計畫有沒有類似問題
3. **才做架構修復**

### 當數字不對時：

1. **檢查是否違反「Fabricated Numeric Baselines」**
   - Baseline 是否真的被持久化了？
   - 還是每次都重新計算？
2. **檢查是否違反「Error-Suppressing Fallbacks」**
   - 有沒有用 `|| echo "0"` 來掩蓋失敗？
   - 應該讓失敗傳播，而非掩蓋

---

## 時間軸

| 日期 | 事件 | 學到什麼 |
|------|------|--------|
| 2026-09-01 | 派工發現 B1/B2（Plan split） | 需要拆分計畫 |
| 2026-09-02 早 | 改 +20→+17，派工再檢查 | 表面修改無效 |
| 2026-09-02 中 | 派工發現新 B1/B2（更深層） | 根本原因還在 |
| 2026-09-02 晚 | 查 gsd-core，發現反模式 #1478/#1479 | 找到了根本原因 |
| 2026-09-02 晚 | 設計新方案（TDD + baseline 持久化） | 問題被根本解決 |

---

## 結論

Phase 10 的核心價值不只是「派工系統硬化」的功能交付，更重要的是學會了：

**如何從派工報告診斷出根本原因，而不是盲目改細節。**

下一次遇到類似問題，直接去 gsd-core 找反模式 ✓
