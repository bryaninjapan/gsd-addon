# Spike Refocus — 派工反饋 + 可靠性

**Date**: 2026-08-23 22:50  
**Status**: 🔄 Reframing from parallel optimization → feedback reliability

---

## 原始誤解

❌ **舊焦點**: 派工協作 hang → 解決方案：並行派工 + 預處理

**問題**: 這只解決了**時間成本**，沒解決**根本的反饋 hang 問題**

---

## 真實問題

當其他項目（如 soapwavehealing）想通過派工執行 GSD 指令時：

```
Local (Claude Code)              Remote (opencode)
    |                                |
    +-- MODE=plan gsd-dispatch 8 --→ [士兵執行 gsd-planner]
    |    (派工開始)                   |
    |                                ├─ 分析 codebase (30s)
    |   [等待...]                     ├─ 生成 PLAN.md (20s)
    |   [等待...]                     ├─ 返回？ ❓
    |   [hang 3600s...]              |
    |                                ❌ 無反饋，進程不自動退出
    |                                   (opencode 上游 bug)
```

**症狀**:
- 派工執行中無進度信息
- 完成後無通知（opencode 進程 hang）
- 本地被迫等待 3600s 或人工終止
- 其他項目無法可靠使用派工執行 GSD

---

## 真實解決方案

需要三層機制：

### 1. 反饋通道 (Feedback Channel)
```
遠端執行中 → 即時反饋進度
  ├─ Stdout/stderr 流式傳輸
  ├─ 中間檔案（RESEARCH.md 完成、PATTERNS.md 完成）
  └─ 檢測點通知
```

### 2. 狀態持久化 (Checkpoint)
```
派工中斷 → 恢復執行而非重新開始
  ├─ 保存中間狀態（已完成的 task）
  ├─ 保存計畫進度
  └─ 支援增量執行
```

### 3. 可靠性保證 (Reliability)
```
派工完成 → 本地必定收到反饋
  ├─ 檢測 opencode 進程狀態
  ├─ 強制終止（如進程 hang）
  └─ 驗證輸出檔案完整性
```

---

## 新 Spike 方向

### Exp 1: 派工反饋機制
**Q**: opencode 派工能否 stream 即時輸出到本地？

**Design**: 
- 探測 opencode 的 stdout/stderr 重定向能力
- 設計反饋協議（JSON lines、progress 事件等）
- 驗證本地能否實時監測派工進度

### Exp 2: 狀態持久化設計
**Q**: 派工中斷後能否恢復而非重新開始？

**Design**:
- Checkpoint 文件格式
- 中間狀態保存策略
- Resume 邏輯（skip 已完成的 task）

### Exp 3: 進程監控 + 強制終止
**Q**: 派工 hang 時能否檢測並強制終止？

**Design**:
- 監測 opencode 進程狀態
- Liveness 檢查（進程是否存活 + 輸出增長）
- 強制終止 + 清理邏輯

---

## 預期成果

**Spike 成功** → 其他項目能**可靠地**通過派工執行 GSD 指令：
- ✅ 即時進度反饋（不再漫長等待）
- ✅ 中斷恢復（派工斷線可恢復）
- ✅ 進程監控（hang 自動檢測 + 終止）

---

## Next Step

確認方向後，重新執行 Spike Exp 1-3（針對派工反饋 + 可靠性）
