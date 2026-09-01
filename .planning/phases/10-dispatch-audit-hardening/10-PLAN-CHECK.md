# Phase 10 Plan Check — Goal-Backward Verification Report

**Checker**: gsd-plan-checker (goal-backward, adversarial)
**Date**: 2026-09-02
**Phase**: 10 — Dispatch Audit System — Hardening
**Plan(s) verified**: 10-01-PLAN.md (Wave 2-3, Tasks 1-5) + 10-02-PLAN.md (Wave 4, Tasks 6-7)
**Status**: ISSUES FOUND — 1 blocker(s), 5 warning(s), 7 info

> 覆核說明：本報告針對現行版（10-01 / 10-02 @ 04:48-04:51）做 fresh check。所有 load-bearing 行號 / 欄位 / 訊息 / 腳本 / 測試格式 / git 行為逐一對照實際 source tree，並實測現行 7 套件 PASS 計數。未執行任何 plan，純靜態文本 + 原始碼 + 唯讀測試計數核對。前版報告的 B1/W1-W4 大多已在現行版修正（見下），本報告不沿用舊判決，聚焦**仍存在**與**新發現**的問題。

---

## 1. Coverage Summary

| ROADMAP Requirement | Covered by | Coverage Verdict |
|---|---|---|
| Core: manifest 缺失處理 | 10-01 Task 1 + 10-02 step 2/7b | ✅ Covered — finalize.sh:100-105、訊息於 :102 實測吻合；Fixture F（test-gsd-dispatch-finalize.sh:154-163）grep 前綴仍命中 |
| Core: session.id 解析容錯 | 10-01 Task 2 + 10-02 step 3 | ⚠️ Covered — extract_session_id 雙 regex（gsd-dispatch.sh:370-374）吻合；STUB_SESSION_LINE 機制現已存在（test-gsd-dispatch.sh:338-343）使 Case 1/2 可測；**Case 3 env fallback 仍無 session-less 機制（B1）** |
| Core: git_before/after 記錄 | 10-01 Task 4 + 10-02 step 5 | ✅ Covered — :378/:417/:513 吻合；unborn-branch `HEAD\nno-git`（git 實測成立）與 if/else 修法正確；Task 3 註解「start-only 的 git_before 非空」實測正確（write_manifest_start :396） |
| Core: --list-pending 實現 | 10-01 Task 3（mode_pending） | ✅ Covered — 目錄解析順位（TARGET_DIR>RUNTIME_DIR>git root>pwd）與 finalize.sh:51-52、debug.sh:296 一致；debug.sh case 分派 :409-453 現無 mode_pending（待加）；欄位 dispatch_id/status/git_before 實測存在 |
| Core: 完整測試套件 | 10-01 Tasks 1-5 step 3 + 10-02 Task 6 | ⚠️ Covered — 計數命令統一 `grep -c 'PASS:'`（涵蓋 ✅ 前綴）；G2/G3/G4/G5/G6 訊息現與 10-01 對齊；**但現行 test-gsd-dispatch.sh 已有 1 個永久 FAIL（W1）** |
| gsd-addon: debug.sh 新 mode_pending | 10-01 Task 3 | ✅ Covered — manifest 欄位實測存在；git_before 於 start 段即有（:396） |
| gsd-addon: install.sh 安裝 finalize 命令 | 10-01 Task 5 + 10-02 step 6 | ✅ Covered — BIN_DIR :17、cp :46、chmod :48、wrapper heredoc 慣例（:97-135/:172-186）吻合；隔離 BIN_DIR 可測 |
| gsd-addon: DEVELOPMENT-WORKFLOW.md 新章 | 10-02 Task 7 | ✅ Covered — 實測全檔零命中 finalize/mode_pending/baseline/審計，新章有明確落點；step 3 有自動化 grep |
| gsd-addon: E2E 測試（多派工場景） | 10-02 step 7a | ✅ Covered — 7a 現為「並行 dispatch + 依序 finalize」，無鎖競態已解 |
| 其他項目: 驗證 manifest 容錯機制 | 10-02 step 7b | ✅ Covered（fixture 模擬第二專案） |
| 其他項目: 驗證 --list-pending 可用 | 10-02 step 7c | ✅ Covered（`--json` 可被後續指令消費） |
| 其他項目: 並發派工測試 | 10-02 step 7a/7b | ✅ Covered（並發 dispatch 可行，PID suffix 實測存在 :230） |

**CONTEXT 四項成功標準覆蓋**：1(manifest 缺失 finalize 可用)→Task1 ✓；2(--list-pending 列出)→Task3 ✓；3(測試)→Task6（口徑 17，見 I2）✓；4(finalize 全局可用)→Task5 ✓。六項容錯領域全部有對應任務，零裸需求。

## 2. Success Criteria Traceability

| ROADMAP Success Criterion | Delivering Task(s) | Verdict |
|---|---|---|
| 14 assertions（10-01 Tasks 1-5）已驗證通過 | 10-01 Tasks 1-5 step 3（1+3+4+3+3=14） | ⚠️ Covered — 帳目 14 正確；**Task 2 的 +3 依賴 Case 3（B1），其中 1 條斷言無法按字面通過**；且現行同檔已有 1 個 FAIL（W1） |
| Baseline 持久化機制實現（遵循 #1478） | 10-02 step 1（量測+export+寫檔）+ G1 | ✅ Covered — step 1 持久化、step 8/G7 讀檔比較、計數命令統一；gsd-core #1478 實測存在於 ~/.claude/gsd-core/references/planner-antipatterns.md；G1 已改用 ls/wc 可容忍多檔（前 W4 已解） |
| +3 net-new E2E assertions（7a/7b/7c）通過 | 10-02 step 7 + G7 | ✅ Covered — G7 以 PASS 計數直接證明 +3；7a 依序 finalize 無競態 |
| 最終 net-new = 17 assertions（14 + 3） | 10-02 step 8 / G7 | ⚠️ Covered — G7 只證明「+3 vs post-10-01 baseline」；「14」靠 10-01 帳目，受 B1/W1 削弱 |
| 多項目並發驗證通過 | 10-02 step 7a/7b/7c | ✅ Covered |

**Boundary 合規**：無中央 repo 推送（全文無 push）✅；無 marker namespace 修改 ✅。**CONTEXT 合規**：mode_pending 欄位（git_before）符合 #4 ✅；wrapper+install 符合 #6 ✅；「20+」與 ROADMAP「17」口徑不一致見 I2。

## 3. Dimension Results

| Dimension | Result |
|---|---|
| 1. Requirement Coverage | ✅ 12/12 ROADMAP + 6/6 CONTEXT 需求均有覆蓋任務，零裸需求 |
| 2. Task Completeness | ⚠️ Tasks 均有檔案/動作/測試/驗收；Task 2 Case 3 驗證機制不可行（B1）、Task 4 帳目未對齊（W5）、Task 3 落地檔案未釘死（W2） |
| 3. Dependency Correctness | ✅ 無環、10-01 Task 1→5 線性、10-02 明確依賴 10-01；Task 1 Tip 引用 Task 3 mode_pending（I3 順序 interlock）；Task 7 依賴 Task 3/5 產物 |
| 4. Key Links / Wiring | ⚠️ Task 3 被 Task 1 Tip / Task 7 文檔 / 7c 消費；Task 5 wrapper 接線 install.sh；唯 G4 依賴 Task 3 斷言落在 test-gsd-dispatch-debug.sh，10-01 未明寫（W2） |
| 5. Scope Sanity | ⚠️ 10-01 恰 5 tasks（在 5+ 門檻上）；各 task 小且已跨 2 plan 拆分（10-02 2 tasks），接受為邊界（I7） |
| 6. Success-Criteria Traceability | ⚠️ 5/5 SC 均有任務；SC1 受 B1（Case 3 機制）+ W1（現行 FAIL）削弱 |
| 7. Locked Decision Compliance | ✅ 未越邊界、未抵觸 PROJECT.md / CONTEXT；CONTEXT「20+」與 ROADMAP「17」未同步見 I2 |
| 8. Scope Reduction Detection | ✅ 無 hedging 語言；「ses_unknown-TIMESTAMP」為明示 sentinel 非縮減；「stub 派工」指既有 stub-opencode 基建 |
| 9. Verification Plan Quality | ⚠️ G1-G7 命令式 gate 方向正確、計數統一、訊息已對齊；Case 3 驗證機制缺口（B1）；baseline 估算過時（W3）；無 type-checker/build 需求（純 bash + inline python，無 typed code） |
| 10. Fact-check load-bearing claims | ⚠️ 多數吻合（finalize.sh:100-105/:102/:51-52；gsd-dispatch.sh:370-374/:378/:417/:513/:396；debug.sh:409-453/:296；install.sh:17/:46/:48/:97-135/:172-186；Fixture F/A/D；STUB_SESSION_LINE :338-343；7 套件全存在；unborn-branch 成立；DEVELOPMENT-WORKFLOW.md 零命中）。**不符**：(a) Task 2 Case 3 需 session-less debug log，但現行 stub 恆輸出 session line（B1）；(b) baseline「≈63-75」實測為 86（W3）；(c) 現行 test-gsd-dispatch.sh 有 1 個 FAIL（W1） |

## 4. Issues

### Blockers

**B1 — Task 2 Case 3（env fallback）斷言無法執行：現行 stub 恆輸出 session line，無 session-less 機制**
- 10-01 Task 2 step 3 Case 3：「設 `export OPENCODE_SESSION_ID=ses_test` → 派工 → 驗證優先使用 env」；10-02 step 3 Case 3 同（「無 STUB_SESSION_LINE → 優先級最低用 env」）。
- 實測現行 stub-opencode（test-gsd-dispatch.sh:333-348）：`[[ -n "${STUB_SESSION_LINE:-}" ]]` 為真則輸出 STUB_SESSION_LINE；**否則輸出預設 `message=created id=ses_$(date +%s%N)` 到 stderr（debug log）**。因此「無 STUB_SESSION_LINE」時 debug log **仍會**含 session line。
- env fallback 語意（10-01/10-02 現已一致：log 優先 → env fallback）要求「debug log 無 session id」才會走 env。但按字面執行，「無 STUB_SESSION_LINE」仍讓 log 有 session id → `extract_session_id` 回 log 值 → **env 不會被用** → Case 3 斷言 FAIL。沒有旋鈕可關閉 stub 的 session line。
- 影響：Task 2 的 3 條斷言之一（SC1「14 assertions」的一部分）無可行驗證方式；session.id 容錯需求（ROADMAP Core #2）交付帳目不閉合。
- fix_hint: 二選一：(a) 擴充 stub，提供「不輸出 session line」的模式（如 `STUB_SESSION_LINE=""` 即輸出空、或獨立 `STUB_NO_SESSION=1` flag），使 Case 3 的 debug log 無 session id、env fallback 路徑被實際觸發；(b) 不以 stub 全流程測，改為 source-guard（`[[ "${BASH_SOURCE[0]}" == "$0" ]]`）直接單元呼叫 `extract_session_id` 配 crafted 無-session 的 debug-log fixture + `OPENCODE_SESSION_ID` env。10-02 step 3 Case 3 需同步使用同一機制。

### Warnings

**W1 — 現行 test-gsd-dispatch.sh 有 1 個永久 FAIL（Session ID placeholder），plan 未處理**
- 實測 test-gsd-dispatch.sh = 44 PASS / 1 FAIL。FAIL 位於 :632-660「Session ID extraction test (B1 verification)」：它用 `DISPATCH_DRY_RUN=1` 跑派工（stub 根本不會執行、不會產 debug log），卻 grep `message=created id=ses_test`，結構上**永遠無法通過**。
- 10-01 Task 2 明說「+3 斷言全部在 test-gsd-dispatch.sh」，但未提及移除/取代這個既有紅 test。若不處理，「完整測試套件」與 SC1「已驗證通過」無法乾淨達成（套件恆 exit 1）。
- fix_hint: 在 10-01 Task 2 step 3 明示「刪除/取代 :632-660 的 placeholder Session ID test」，由 Case 1/2/3 的三條新斷言承接，執行後套件恢復 green。

**W2 — Task 3 的 4 條 mode_pending 斷言落地檔案未釘死，但 G4 gate 只 grep test-gsd-dispatch-debug.sh**
- 10-02 6.2 G4：`bash tests/test-gsd-dispatch-debug.sh 2>&1 | grep -q "mode_pending subcommand verified"`。10-01 Task 3 step 4 只寫「添加 4 個新 assertions」未寫檔案名。若落到別檔（如 test-gsd-dispatch.sh），G4 gate 依字面 grep 錯檔 → 結構性失敗。
- fix_hint: 在 10-01 Task 3 step 4 明寫「4 條斷言全部加在 test-gsd-dispatch-debug.sh」；Task 4/5 同理建議釘死於 test-gsd-dispatch.sh（與 G5/G6 對齊）。

**W3 — Baseline 估算「≈63-75」過時：實測現行 7 套件 PASS 計數 = 86（含 1 FAIL）**
- 實測 `for f in tests/test-*.sh; do bash "$f"; done | grep -c 'PASS:'` = 86（cross 7 + opencode-config 6 + chain 11 + debug 7 + finalize 8 + dispatch 44 + model-default 3）。10-01 完成後將更高（≈100），10-02 後 ≈103。ROADMAP 註「≈77-80」亦過時。
- 因計數是動態、G1 只要求 >50、G7 相對比較，gate 不會破；但 plan 文本的數字具誤導性。
- fix_hint: 刪具體範圍，改「動態記錄，step 1 印實測值」；一併更新 ROADMAP 絕對值註記。

**W4 — Task 1 訊息替換會移除現行 `: <log_dir>` 後綴**
- 現行訊息 `✗ 沒有找到未 finalize 的 manifest: %s`（finalize.sh:102 帶 log_dir）。plan 替換文本不含 log_dir，會丟失「哪個目錄無 manifest」的資訊。Fixture F grep 前綴仍命中，不破；但屬行為回歸。
- fix_hint: 保留 `: %s` 再追加 Tip（如 `✗ 沒有找到未 finalize 的 manifest: %s Tip: run 'gsd-dispatch-debug mode_pending' ...`）。

**W5 — Task 4 列出 4 個 git case（Normal/Unborn/Detached/No-git）但只加 3 個 assertions**
- 帳目未對齊；未說明哪 3 個是 net-new（可能 Normal 已有既有 fixture 涵蓋）。
- fix_hint: 標明 3 條新斷言對應哪 3 個 case。

### Info

**I1 — 10-01 Task 4 step 2 引用「Task 6 step 2 git_before/after 反序列化」不存在**：10-02 Task 6 無此 step（其 step 5 是「Task 4 Git Edge Cases 驗證」）。實質正確（finalize.py :199-220 確不輸出 git_before/after），但交叉引用過時。建議改指「10-02 step 5 斷言 manifest 值」。

**I2 — ROADMAP「17」vs CONTEXT #3「20+」仍未同步**：ROADMAP SC 已更新為 17（14+3），CONTEXT 仍寫「新增 20+ 容錯測試」。建議更新 CONTEXT。

**I3 — Task 1 Tip 與 Task 3 順序 interlock**：Task 1 建議引用的 `gsd-dispatch-debug mode_pending` 於 Task 3 才存在；assertion 只 grep 文本不構成破壞，但 Task 3 前的真實用戶會指向不存在的子命令。建議註記「Tip 所指命令於 Task 3 生效」。

**I4 — 7a/7b/7c 加入 test-cross-project-e2e.sh，該檔現已輸出 4-7 條 PASS**：10-02 step 7 註「只需輸出 3 個 PASS: 行」易被誤讀為「整檔只有 3 條」。實為「新增 3 條 net-new，勿再加額外 summary 行」。建議措辭釐清。

**I5 — ROADMAP「--list-pending」vs plan「mode_pending」命名漂移**：CONTEXT #4 定義 mode_pending，plan 遵循；ROADMAP 核心需求仍寫「--list-pending 實現」。可接受，建議 ROADMAP 用語一致。

**I6 — env fallback 改變 extract_session_id 回傳語意**：現行函式（:370-374）完全不讀 env；加 env fallback + `ses_unknown-TIMESTAMP` sentinel 需改函式/呼叫方（write_manifest_end :416）。finalize.py（:108-123）獨立重提取、不讀 env——因 manifest 將先有 env 推得之值，finalize 直接沿用，下游一致；建議在 plan 註明此語意改動。

**I7 — Scope sanity：10-01 恰 5 tasks**：在「5+ 為 blocker」門檻上；但各 task 小且已跨 2 plan 拆分（10-02 2 tasks），總計 7 tasks / 2 plans = 3.5 平均，接受為邊界。

## 5. Recommendation

**1 blocker，5 warning，7 info。建議先解 B1、W1 後再執行。**

核心事實核對多數吻合：unborn-branch bug 真實存在（git 實測 `HEAD\nno-git`）且 if/else 修法正確；extract_session_id 雙 regex 吻合；mode_pending 目錄解析與 finalize.sh/debug.sh 一致；Task 1 改動不破壞 Fixture F；wrapper 用 install.sh heredoc 符合慣例；7 套件、stub（含 STUB_SESSION_LINE :338-343）、gsd-core #1478 引用全部實測吻合；計數命令已統一；7a 已改依序 finalize（競態已解）；mode_pending 欄位已對齊 CONTEXT #4；G2-G6 gate 訊息已與 10-01 對齊。

與前版相比，B1(Cases 1/2)、W1(G3 gate)、W2(env 語意)、W3(git_before 非空)、W4(G1 glob) 已在現行版解決。**仍存**的關鍵是 Task 2 Case 3 的 env-fallback 驗證機制缺口（B1）與現行 test-gsd-dispatch.sh 的既有紅 test（W1）。

執行前優先落地：
1. **B1**：為 Task 2 Case 3 指定「無 session line」的可行機制（stub 加 STUB_NO_SESSION/空 STUB_SESSION_LINE 語意，或 source-guard 單元呼叫 + crafted fixture），並讓 10-02 step 3 Case 3 使用同一機制。
2. **W1**：在 Task 2 明示刪除/取代 test-gsd-dispatch.sh:632-660 的 placeholder，恢復套件 green。
3. **W2**：釘死 Task 3 的 4 條 mode_pending 斷言落於 test-gsd-dispatch-debug.sh（配合 G4）。
4. **W3**：更新 baseline 估算（實測 86，非 63-75）。
5. **W4/W5/I1-I7**：低風險，隨實現順手修正。
