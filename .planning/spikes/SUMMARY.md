# Spike Summary: 派工協作可靠性 — 解決 Hang + 反饋問題

**Date**: 2026-08-23  
**Status**: 🔄 IN PROGRESS (Exp 1-3 設計完成，待執行)

---

## Executive Summary

**Real Problem**: 其他項目通過派工執行 GSD 指令時，**無法可靠反饋** — 派工執行中本地無進度，完成後進程 hang，被迫等待 3600s 或人工干預。

**Root Cause**: opencode 派工執行完後進程不自動退出（已知上游 bug），加上本地無實時反饋機制。

**Solution Path**: 三層機制
1. **派工反饋通道** — 即時反饋進度 + 完成信號
2. **狀態 Checkpoint** — 中斷後可恢復執行
3. **Liveness 檢查** — 自動檢測 hang 並強制終止

**Scope**: 並非優化性能，而是**確保派工可靠性**

---

## Why This Matters

🔴 **現況**:
- gsd-addon: 可本地使用 GSD，派工作備選
- soapwavehealing: 完全依賴派工，目前不可靠 ❌
- 其他項目: 想用派工執行 GSD 的場景全部受阻 ❌

🟢 **Spike 目標**:
- 讓所有項目能**可靠地**通過派工執行 GSD 指令
- 不再依賴人工監控和強制超時

---

## Experiments

### Exp 1: 派工反饋機制
**問題**: opencode 派工能否提供即時反饋？

**驗證點**:
- [ ] Stdout/stderr 是否實時流向本地（非 buffer）
- [ ] Checkpoint 檔案（RESEARCH.md）何時對本地可見
- [ ] Exit code 何時返回（派工完成時）
- [ ] 進程何時退出（成功/失敗/hang）

**預期結果**: 
- ✅ 反饋通道可用 → 本地能檢測派工進度 + 完成
- ❌ 反饋不可用 → 需要設計替代方案（共享存儲 polling）

---

### Exp 2: Checkpoint 恢復設計
**問題**: 派工中斷後能否恢復而非重新開始？

**驗證點**:
- [ ] Checkpoint 格式定義（JSON / YAML / 自訂）
- [ ] 中斷檢測機制（進程死亡 / timeout）
- [ ] Resume 邏輯（skip 已完成 task）
- [ ] 恢復時間 vs 完全重跑的比較

**預期結果**:
- ✅ Checkpoint 恢復 < 50% 完全重跑時間 → 值得實施
- ❌ Overhead 太高 → 考慮其他方案

---

### Exp 3: Liveness 檢查 + 強制終止
**問題**: 派工 hang 時能否自動檢測並終止？

**驗證點**:
- [ ] 監測方式（進程存活 / 檔案增長 / 心跳）
- [ ] 檢測延遲（ideally <5 min vs 3600s hard timeout）
- [ ] 終止信號有效性（SIGTERM / SIGKILL）
- [ ] 清理邏輯（子進程 / 臨時檔案）

**預期結果**:
- ✅ Liveness 檢查有效 → 派工 hang 時自動終止
- ❌ 檢查不可靠 → 回退到現有 3600s hard timeout

---

## Research Direction

### 核心問題
1. **opencode 派工模型**: 是否支持即時反饋？
2. **檔案系統可見性**: 中途檔案何時對本地可見？
3. **進程監控**: 本地能否可靠監控遠端進程？

### 預期發現
根據 Exp 1-3 結果，決策派工可靠性解決方案的複雜度：

| 難度 | 方案 | 時間成本 | 效果 |
|------|------|---------|------|
| 🟢 低 | 實時 stdout + polling | 50-100 行 | 完全解決 |
| 🟡 中 | Checkpoint + resume | 150-200 行 | 部分解決（恢復） |
| 🔴 高 | Distributed coordinator | 500+ 行 | 完整解決 |

---

## Next Steps

### 立即執行
1. **Exp 1**: 驗證派工反饋通道（最關鍵）
2. **Exp 2**: 設計 checkpoint 格式
3. **Exp 3**: 設計 liveness 檢查

### 基於結果決策
- ✅ Exp 1 通過 → 實施反饋機制
- ✅ Exp 2 通過 → 實施 checkpoint 恢復
- ✅ Exp 3 通過 → 實施自動 hang 檢測

### 實施 Phase（待確定）
- **Phase 9** 或 **Phase 10**: 派工可靠性強化
- **其他項目**: 享受可靠的派工執行

---

## Conclusion

**Spike 方向已澄清**: 不是性能優化，而是**派工可靠性**

關鍵成果: 
- 讓其他項目能**可靠地**通過派工執行 GSD
- 消除 3600s 等待 + 人工干預
- 為分佈式 GSD 執行奠定基礎

**需要你的反饋**: 這個方向是否符合你的需求？還是需要進一步調整？
