# GSD Session Brief — 每日工作摘要

自動每天早上 7 點發送 Telegram 通知，摘要你昨天在所有專案的工作。

## 功能

- 📋 **自動摘要** — 掃描所有追蹤的 git 項目，提取昨天的 commits
- 📦 **按項目組織** — 每個項目一個區塊，清晰展示
- 🏷️ **按類型分類** — feat / fix / docs / other
- 🎯 **項目進度** — 自動讀取 `.planning/STATE.md`，顯示當前 Phase / Milestone
- ⏰ **自動定時** — 每天早上 7 點（Asia/Tokyo）發送
- 🔔 **Telegram 通知** — 實時推送到手機

## 安裝

已自動安裝在 `~/.gsd-session-brief/`：

```bash
# 查看狀態
crontab -l | grep gsd-session-brief

# 查看日誌
log stream --predicate 'process == "logger" and eventMessage contains "gsd-session-brief"'
```

## 使用

### 手動運行

```bash
# 生成並發送昨天的 brief
gsd-session-brief

# 發送測試消息
gsd-session-brief --test

# 重新設置 Telegram（如果需要）
gsd-session-brief --setup

# 重新安裝 cron（如果需要）
gsd-session-brief --install-cron
```

### 配置

編輯 `~/.gsd-session-brief/config.json`：

```json
{
  "telegram": {
    "bot_token": "YOUR_BOT_TOKEN",
    "user_id": "YOUR_USER_ID"
  },
  "schedule": {
    "hour": 7,
    "minute": 0,
    "timezone": "Asia/Tokyo"
  }
}
```

編輯 `~/.gsd-session-brief/projects.json` 來新增或移除專案：

```json
{
  "projects": [
    "/Users/bryan/Documents/gsd-addon",
    "/Users/bryan/Documents/soapwavehealing",
    "/Users/bryan/Documents/btcethdivergence"
  ]
}
```

## Brief 格式

```
📋 Session Brief - 2026-09-05

📦 gsd-addon
GSD: Phase 18 | Milestone: Dispatch Script Split
📝 Commits (3):
✨ Features:
  • feat: add new feature
🐛 Fixes:
  • fix: resolve issue
📚 Docs:
  • docs: update guide

📦 soapwavehealing
📝 Commits (2):
...
```

## Telegram 設置

首次運行前，確保：

1. 已創建 Telegram bot（@BotFather）
2. 已獲取 Bot Token 和 User ID
3. 已向 bot 發送至少一條消息（讓 bot 認識你的 chat ID）

```bash
gsd-session-brief --setup    # 輸入 token 和 user ID
gsd-session-brief --test     # 測試連接
```

## 故障排除

### "chat not found"
```
→ 在 Telegram 中搜索你的 bot (@claudesessionbriefbot)
→ 發送 /start 或任何消息
→ 重新運行 gsd-session-brief --test
```

### "Config file not found"
```
→ 運行 gsd-session-brief --setup
```

### Cron 不運行
```
# 檢查 cron 日誌
log stream --predicate 'process == "logger" and eventMessage contains "gsd-session-brief"'

# 檢查 cron 是否安裝
crontab -l | grep gsd-session-brief

# 重新安裝
gsd-session-brief --install-cron
```

## 工作原理

1. **每天早上 7 點** — cron 觸發
2. **讀取配置** — 載入 projects.json
3. **掃描 git 歷史** — 對每個項目運行 `git log --since="yesterday"`
4. **分析 commits** — 按類型（feat/fix/docs）分類
5. **讀取項目狀態** — 從 `.planning/STATE.md` 提取 Phase/Milestone
6. **生成 brief** — 格式化成 Telegram 消息
7. **發送通知** — 通過 Telegram Bot API 推送到你的聊天

## 全域使用

`gsd-session-brief` 命令可在任何地方運行：

```bash
cd ~/projects/any-project && gsd-session-brief
# 結果相同，掃描配置中的所有項目
```

## 隱私和安全

- Bot Token 和 User ID 存儲在 `~/.gsd-session-brief/config.json`（本地）
- 沒有遠程服務器，所有處理都在本地進行
- 只需要 Telegram Bot API 的網路連接

---

**配置完成？** 每天早上 7 點會自動收到 Telegram 通知！ 🎉
