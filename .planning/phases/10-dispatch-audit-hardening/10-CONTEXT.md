---
name: Phase 10 Context
phase: 10
wave: 1-4
status: planning
---

# Phase 10 Context — Dispatch Audit System Hardening

## 目標

強化 Phase 9 的本地派工 → finalize → YAML 流程：
1. 容錯機制（manifest 缺失、session id 提取失敗）
2. 完整 debug 工具（--list-pending）
3. 多派工並發測試
4. 全局命令安裝

## Phase 9 回顧

✅ **完成的基礎**：
- LOG_TS: YYYYMMDD-HHMMSS-PID 格式
- Manifest: start + end 段，atomically 寫入
- Finalize: 讀 manifest，輸出 event YAML，--dry-run 支持
- Event YAML schema: 5 event types (dispatch_start/stage_start/decision_point/error/dispatch_end)
- 77 assertions PASS（44+8+7+11+7）

## Phase 10 容錯五大領域

### 1. Manifest Missing（優先度 HIGH）
**問題**：如果 manifest 文件不存在（誤刪、權限、存儲故障），finalize 會失敗
**當前**：finalize glob 讀最新文件，無備用方案
**方案**：
- 檢查是否存在未 finalize 的 manifest
- 若無，輸出友好錯誤 + 建議 `--list-pending`
- 測試：無 manifest 的派工場景

### 2. Session ID 提取容錯（優先度 MEDIUM）
**問題**：debug log 中 session id 可能在多個位置，或格式變異
**當前**：primary regex `message=created id=ses_...` + fallback `session.id=`
**方案**：
- 驗證所有回歸測試覆蓋
- 添加更多 fallback 策略（command output、環境變數提取）
- 測試：session id 提取 edge cases

### 3. Git Before/After 邊界情況（優先度 LOW）
**問題**：unborn branch 時 `git rev-parse HEAD` 返回 `HEAD\nno-git`
**當前**：manifest 存儲為字串，會被誤讀
**方案**：
- 修正 git 解析邏輯（strip newlines、handle no-git）
- 在 finalize 中正確反序列化
- 測試：unborn branch fixtures

### 4. --list-pending 新命令（優先度 MEDIUM）
**問題**：沒辦法看有哪些派工還沒 finalize
**當前**：需要手動 `ls -la .planning/soldier-logs/`
**方案**：
- 新增 `gsd-dispatch-debug.sh mode_pending` 子命令
- 掃描所有 `*-manifest.json`，篩選 `finalized:false`
- 輸出表格：dispatch_id, timestamp_start, status, git_before
- 支持 `--json` 輸出

### 5. 完整測試覆蓋（優先度 MEDIUM）
**問題**：Phase 9 測試是單一派工，未涵蓋：
- 多派工（同秒並發、不同秒）
- 容錯路徑（manifest 缺失、session id 失敗、interrupted）
- 容器場景（root vs user、權限隔離）

**方案**：
- 4 個新測試文件或擴充現有
- 並發派工 E2E
- Manifest 缺失恢復
- Session id fallback 驗證

### 6. Install.sh 全局安裝（優先度 MEDIUM）
**問題**：finalize 只有 gsd-addon 項目能用，其他項目需要路徑
**當前**：install.sh 只安裝 `gsd-dispatch.sh`
**方案**：
- 在 `~/.claude/gsd-addon/` 下安裝 `gsd-dispatch-finalize.sh`
- 建立 `gsd-dispatch-finalize` wrapper (類似 gsd-dispatch)
- 修改 install.sh 執行安裝邏輯
- 驗證 cross-project 調用

## 規劃決策

### Wave 分組
- **Wave 1-2**：Manifest missing + session id 容錯（Task 1-2）
- **Wave 2-3**：--list-pending + git edge cases（Task 3-4）
- **Wave 3-4**：完整測試 + install wrapper（Task 5-6）

### 成功標準（4/4）
1. ✓ Manifest 缺失時 finalize 仍可用（友好錯誤）
2. ✓ --list-pending 列出所有未 finalize 派工
3. ✓ 新增 20+ 容錯測試，全部 PASS
4. ✓ gsd-dispatch-finalize 全局命令可用

### 邊界（不做）
- ❌ 不修改 marker namespace（Phase future）
- ❌ 不推送中央 repo（Phase 11）
- ❌ 不做 Playbook 改進（Phase 11/12）

## 風險與假設

### 假設
1. Manifest 文件系統可靠（非故障排除重點）
2. Session id regex 已覆蓋 99% 案例
3. 多派工測試可用 stub opencode

### 風險
1. **容器隔離**：cross-project finalize 可能有權限問題
   - 緩解：測試時驗證
2. **Manifest 競態**：同秒 2 個派工 PID 碰撞風險
   - 緩解：PID suffix 已在 Phase 9 實現
3. **Test 爆炸**：新增太多測試導致執行時間翻倍
   - 緩解：分離快速 + 慢速測試

## 依賴
- Phase 9 完成（✅ 已完成）
- PyYAML 6.0.3（✅ 已安裝）
- Bash 4.0+、Python 3.6+（✅ 已驗證）

## 時間估算
- 研究 + 規劃：1 天（包括現在）
- 實現：2 天
- 測試 + 驗收：1 天
- **總計**：3-4 天（符合 ROADMAP 2026-08-28 ~ 2026-08-31）
