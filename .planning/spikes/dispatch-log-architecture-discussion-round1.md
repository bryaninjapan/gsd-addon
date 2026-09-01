---
title: Dispatch Log Architecture — Discussion Round 1 Results
date: 2026-08-24
phase: 8-03-discuss
status: discovery-in-progress
---

# Discussion Round 1: Implementation Reality Check

## Overview

Asked 7 implementation questions to surface the gap between "architecture design" and "what actually works in practice." Results reveal significant unknowns and manual processes currently in use.

---

## Q1: 派工脚本何时知道"派工完成"？

### 问题
派工脚本执行 opencode，需要判断以下场景中何时算"派工完成"：
- success (exit 0)
- failure (exit 1)
- idle timeout
- checkpoint
- open_question
- opencode hangs
- user kills opencode

### 答案
**"都回答不到"**

### 现实含义
- 派工脚本**无法自动检测** checkpoint / open_question / user_kill 这些状态
- 派工脚本依赖于 **opencode 的返回码或 log 内容** 来推断状态
- 如果 opencode "正常退出但没有完全完成"（上游 bug），派工脚本无法区分

### 对架构的影响
- **方案 A（自动 push）变得不可靠** — 派工脚本无法判断何时真正完成，可能提交不完整的日志
- **方案 B（手动 finalize）变得必要** — 需要用户显式告诉系统"派工已停止"，脚本才能提交

---

## Q2: Event-based log 的来源

### 问题
event-based log 是从哪里来？
- 从 phase-*.log 解析？
- 实时派工脚本写入？
- 其他来源？

### 答案
**"可以检查 soapwavehealing 的项目，阅读里面的 .planning/ 看，还可以从 opencode 里面读取 session，还有一个 tmp 的文件（不太确定）也有 log"**

### 现实含义
- 派工日志**至少有 3 个来源**：
  1. `<project>/.planning/phases/*/phase-*.log` （派工脚本产出）
  2. `opencode` session metadata（opencode 内部状态）
  3. 某个 `tmp/` 文件（位置和内容不确定）
- 需要**实际查看** soapwavehealing 来理解日志结构

### 对架构的影响
- 不能假设单一的 log 源，需要**多源聚合**
- event-based log 需要**融合多个来源**的信息
- 需要一个**日志解析/合并工具**

### 行动项
**立即**：去 soapwavehealing 项目 `.planning/` 下查看实际派工日志结构

---

## Q3: OpenCode session ID 的获取

### 问题
如何从 opencode 获取 session ID？
- 环境变量 `$CLAUDE_SESSION_ID`？
- opencode 启动时的输出？
- 其他？

### 答案
**"不知道。`$CLAUDE_SESSION_ID` 不清楚"**

### 现实含义
- 派工脚本**无法自动获取** opencode session ID
- opencode 可能没有暴露 session ID（或方式不明显）
- 可能需要 opencode 团队澄清或阅读 opencode 文档

### 对架构的影响
- 如果派工脚本无法获取 session ID，**日志无法与 opencode 会话关联**
- 这是**可追溯性的重大损失**

### 行动项
1. 检查 opencode 文档/源代码
2. 看 opencode 是否提供 --output-json 或类似的 metadata 输出
3. 或者问 opencode 团队

---

## Q4: 中断检测与派工脚本健康监控

### 问题
派工脚本如何知道 opencode 已经消失？谁来 kill 派工脚本？

### 答案
**"我人工去检查的"** + **"我在 Claude Code 命令 kill 它"**

### 现实含义
- 派工脚本**没有自动中断检测** — 用户人工检查 opencode 是否还活着
- 派工脚本**没有自动清理** — 用户手动 kill 卡住的派工脚本
- **当前是完全手动的过程**

### 对架构的影响
- **方案 A（自动 push）完全不可行** — 没有自动中断检测，脚本无法知道何时 push
- **方案 B（手动 finalize）是唯一实际可行的方案** — 用户本来就在人工干预，再加一个 `gsd-dispatch-finalize` 命令成本很低
- 需要**增强派工脚本的健康监控** — 自动检测 opencode 进程状态，自动 kill 卡住的脚本

### 可改进的地方
```
current flow (manual):
用户启动派工 → opencode 运行 → 用户检查是否还活 → 人工 kill

desired flow (with monitoring):
用户启动派工 → opencode 运行 → 派工脚本自动监控 opencode 进程
  → 若进程消失，自动 exit → gsd-dispatch-finalize 提交日志
  → 若卡住超过 N 分钟，自动 kill
```

---

## Q5: 追踪 Pending Dispatch

### 问题
如何可靠地追踪"哪些 dispatch 还没提交到中央 repo"？

### 答案
**"这个真不知道"**

### 现实含义
- 没有 pending dispatch 的追踪机制
- 如果用户 finalize 后忘记确认是否真的 push 了，无法验证
- 可能存在"本地有日志但中央 repo 没有"的情况

### 对架构的影响
- 需要**显式的状态追踪机制** — 记录哪些 dispatch 已提交，哪些还未提交
- `gsd-dispatch-finalize --status pending` 需要一个**数据库或索引**来工作

### 可能的方案
1. **Local state file** — `<project>/.planning/dispatch-sync-state.json` 记录哪些已提交
2. **Git-based tracking** — 通过 git diff 对比本地和中央 repo
3. **Metadata in YAML** — 每个日志文件里记录"是否已提交"的字段

---

## Q6: 中央 Repo 设计

### 问题
中央 dispatch log repo 应该是什么？
- gsd-addon 本身的子目录？
- 分开的独立 repo？

### 答案
**"应该分开"** — 独立的 dispatch-logs repo

### 现实含义
- gsd-addon repo 本身保持轻量
- dispatch logs 可以独立管理（backup、retention policy、权限）
- 便于派工脚本只关心"是否能 push 到特定 repo"

### 对架构的影响
- 派工脚本/finalize 工具需要配置指向独立 dispatch-logs repo
- 需要**认证机制**（git token 或 ssh key）

### 副问题（未完全回答）
**Retry 机制是否必要？** — 答："不清楚，也許非必要"

---

## Q7: 现实中的中断场景

### 问题
最常见的派工中断场景是什么？

### 答案
**"A 和 B"** — 即：
- **A: 用户主动 stop opencode** — 用户决定不再等待
- **B: OpenCode 网络超时** — opencode 进程卡住

**"D 的确有可能发生"** — 派工日志输出混乱或不完整（garbled text）

### 现实含义
- 用户**经常主动中止派工** — 这不是异常，是常规操作
- 派工脚本需要**优雅地处理中断** — 记录已有信息，等待用户 finalize
- **日志质量可能不完整** — 需要 robust 的解析/验证机制

### 对架构的影响
- **方案 B（手动 finalize）完全符合用户的真实工作流**
- 需要**增强派工脚本的日志收集** — 即使派工中断，也要保留已有的诊断信息
- 需要**日志验证工具** — 检测是否有 garbled text 或缺失的事件

---

## 综合分析：架构方案的可行性

| 方案 | 基于实际回答的可行性 | 理由 |
|------|------------------|------|
| **方案 A（自动 push）** | ❌ 不可行 | 派工脚本无法自动判断派工何时完成；当前完全依赖手动检查 |
| **方案 B（手动 finalize）** | ✅ 可行 | 与用户当前工作流一致（人工检查 → 人工 kill）；只需加一个 finalize 命令 |
| **方案 C（混合）** | ⚠️ 部分可行 | 需要增强派工脚本的自动检测能力；目前缺乏基础设施 |

---

## 建议方向

### 短期（Phase 8.3 可行）：方案 B + 增强

采用**方案 B（手动 finalize）**，但同时加入：

1. **派工脚本增强**（小改动）
   - 记录 opencode 进程 PID
   - 定期检查进程是否还活着
   - 若进程消失，立即产出"interrupted"状态
   - 等待 gsd-dispatch-finalize

2. **Finalize 工具**（新工具）
   - 读取本地派工日志
   - 检查 opencode session metadata（若存在）
   - 生成 structured event log
   - Push 到独立的 dispatch-logs repo
   - 更新 local tracking state

3. **日志格式标准化**（实现细节）
   - 必须查看 soapwavehealing 实际日志结构
   - 支持多源日志融合（phase-*.log + opencode metadata + tmp files）

### 中期（Phase 9 或后续）：自动化增强

一旦有了实际的派工日志数据，可以：
- 自动检测派工中断（开发更聪明的模式识别）
- 自动 retry （如果 push 失败）
- 建立派工异常情况日誌

---

## 待确认/待发现的信息

| # | 信息 | 来源 | 优先级 |
|---|------|------|--------|
| 1 | soapwavehealing `.planning/` 的实际日志结构 | 查看项目 | 🔴 高 |
| 2 | tmp 文件的位置和内容 | 查看项目或 opencode 文档 | 🔴 高 |
| 3 | opencode 如何暴露 session ID | opencode 文档/源代码 | 🔴 高 |
| 4 | 派工脚本是否可以检测 opencode 进程消失 | 技术验证（15 min） | 🟡 中 |
| 5 | Dispatch logs 保留周期/清理策略 | 用户偏好 | 🟡 中 |
| 6 | 多项目并行派工时的竞争条件 | 架构分析 | 🟡 中 |

---

## 下一步行动

### 立即（今天）
- [ ] 查看 soapwavehealing `.planning/` 的实际派工日志结构
- [ ] 找出 tmp 文件是什么
- [ ] 记录发现到本文档

### 本周
- [ ] 查阅 opencode 文档，确认 session ID 如何获取
- [ ] 技术验证：派工脚本如何检测 opencode 进程消失

### Phase 8.3 规划
- [ ] 基于实际日志结构，设计 event log schema
- [ ] 设计 gsd-dispatch-finalize 的确切行为
- [ ] 设计 local state tracking 机制

---

## 讨论记录

**日期**: 2026-08-24  
**参与者**: Bryan (用户) + Claude  
**成果**: 明确了方案 B（手动 finalize）是实际可行的；架构设计需要基于真实的日志结构和工作流

**决策点**：确认是否继续深入方案 B 的细节规划，或是否需要先进行技术验证。
