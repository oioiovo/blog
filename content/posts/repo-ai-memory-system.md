---
slug: repo-ai-memory-system
title: "Repo AI Memory System"
summary: "在设计一个长期运行的 AI Agent 系统时，Agent 需要看护某个代码仓库，并持续接受用户提出的任务，例如："
date: 2026-07-21
tags: [AI, 工程实践]
dir: ai
---
# Repo AI Memory System 技术设计文档

## 1. 文档信息

| 项目 | 内容 |
| --- | --- |
| 文档名称 | Repo AI Memory System 技术设计文档 |
| 当前版本 | v1.0 |
| 设计方向 | Feature-first Repository Memory System |
| 适用对象 | 长期看护代码仓库的 AI Agent / Coding Agent / Repo Agent |
| 核心目标 | 在保持任务上下文隔离的同时，实现项目知识、功能实现知识、代码索引和历史经验的长期复用 |
| 当前日期 | 2026-07-21 |

# 2. 背景与问题

## 2.1 背景

在设计一个长期运行的 AI Agent 系统时，Agent 需要看护某个代码仓库，并持续接受用户提出的任务，例如：

```latex
修复某个 Bug
实现某个新需求
解释某个功能如何工作
重构某段逻辑
补充测试
排查线上问题
```

为了避免上下文污染，每个任务都应该拥有独立的上下文空间。

但是，对于同一个代码仓库而言，不同任务之间往往会反复涉及相同的功能、模块、文件和业务规则。

例如：

```latex
任务 A：在订单支付功能上新增校验逻辑
任务 B：修复订单取消后仍然可以支付的问题
任务 C：咨询订单支付回调是如何处理的
```

这些任务都可能涉及：

```latex
订单支付功能
订单取消功能
支付回调功能
订单状态流转规则
order 模块
payment 模块
相关测试文件
历史 Bug 经验
```

如果每个任务都从零开始分析代码，会带来明显问题：

```latex
1. 重复消耗 token
2. 重复消耗执行时间
3. Agent 每次重新理解仓库，效率低
4. 难以复用历史任务中已经确认过的知识
5. 缺少长期项目认知沉淀
```

因此，需要设计一个面向代码仓库的长期 Memory 系统。

## 2.2 核心问题

本系统要解决的问题是：

如何在保证每个任务上下文独立、干净的前提下，让 AI Agent 能够复用项目级知识、功能实现知识、代码索引和历史任务经验，并确保这些知识可追溯、可验证、可过期、可更新？

## 2.3 设计转向：从 Module-first 到 Feature-first

传统设计容易以模块为中心，例如：

```latex
order 模块记忆
payment 模块记忆
user 模块记忆
```

但真实用户任务通常不是围绕模块提出，而是围绕功能、业务规则、用户流程或 Bug 提出。

例如用户更可能说：

```latex
修复订单取消后仍然可以支付的问题
新增邀请返利功能
优化登录态过期后的跳转体验
解释知识库批量导入流程
```

这些任务的核心对象不是模块，而是：

```latex
Feature
Use Case
Business Rule
System Capability
User Flow
```

因此，本系统采用：

```latex
Feature-first Repo Memory System
```

即：

```latex
Feature 是任务理解入口
Module 是代码组织单元
File / Symbol 是实现落点
Task 是历史来源
Code 是最终事实源
```

# 3. 目标与非目标

## 3.1 目标

本系统的目标包括：

```latex
1. 为每个任务提供独立上下文，避免历史任务污染当前任务。
2. 建立面向仓库的长期 Memory 系统。
3. 以 Feature 为核心组织可复用知识。
4. 帮助 Agent 快速理解某个功能的定义、规则、实现路径和测试方式。
5. 通过 Code Index 精确定位文件、函数、类、接口、调用关系和测试。
6. 通过 Task Summary 复用历史任务经验。
7. 通过 Bug Pattern 复用常见问题排查路径。
8. 通过 Decision Memory 保存架构和业务约束。
9. 通过 Staleness Checker 检测知识是否过期。
10. 通过 Knowledge Promotion 机制控制长期知识质量。
11. 降低 token 消耗和重复代码分析成本。
12. 支持后续扩展为知识图谱、自动测试影响分析和人工审核平台。
```

## 3.2 非目标

本阶段暂不追求：

```latex
1. 完全自动理解整个仓库的所有业务功能。
2. 将完整历史对话作为长期记忆保存。
3. 用 Memory 替代源码事实。
4. 一开始就构建完整知识图谱系统。
5. 一开始就实现 100% 准确的测试影响分析。
6. 一开始就自动晋升所有候选知识。
7. 让 Agent 无需阅读代码即可直接修改代码。
```

其中最重要的一点是：

Code Repository 永远是最终事实源，Memory 只是导航、索引、压缩缓存和经验沉淀。

# 4. 核心设计原则

## 4.1 任务上下文隔离

每个任务必须拥有独立的：

```latex
task_id
对话上下文
scratchpad
执行记录
工具调用记录
分支或工作区
Context Pack
token budget
```

任务之间不直接共享完整对话历史。

## 4.2 公共知识外置

公共知识不直接混入任务上下文，而是作为外部 Memory Store 存在。

任务开始时通过检索构建：

```latex
Task Context Pack
```

Agent 只获得当前任务所需的最小必要上下文。

## 4.3 Feature-first

任务理解优先从 Feature 出发。

标准路径：

```latex
User Task
  ↓
Feature Detection
  ↓
Feature Memory Retrieval
  ↓
Code Index Expansion
  ↓
Context Pack Build
  ↓
Isolated Execution
```

## 4.4 Code 是事实源

任何 Memory 中的知识都不能直接替代当前代码。

规则：

```latex
1. 修改代码前必须读取相关源文件。
2. stale 或 partially_stale 知识必须重新验证。
3. Memory 与代码冲突时，以代码为准。
4. 长期知识必须记录来源文件、commit、hash 和置信度。
```

## 4.5 Memory 可过期、可验证、可追溯

长期知识必须包含：

```latex
source_task_id
source_commit_hash
source_files
source_file_hashes
related_files
related_symbols
last_verified_at
status
confidence
```

状态包括：

```latex
active
partially_stale
stale
needs_review
deprecated
rejected
```

## 4.6 长期知识需要晋升机制

任务过程中的临时结论不能直接进入长期 Memory。

知识生命周期：

```latex
Task Scratchpad
  ↓
Task Summary
  ↓
Candidate Knowledge
  ↓
Validation / Review
  ↓
Project Memory
```

# 5. 总体架构

## 5.1 架构概览

```latex
                         ┌─────────────────────┐
                         │      User Task       │
                         └──────────┬──────────┘
                                    │
                                    ▼
                         ┌─────────────────────┐
                         │   Task Orchestrator  │
                         └──────────┬──────────┘
                                    │
                                    ▼
                         ┌─────────────────────┐
                         │     Task Intake      │
                         └──────────┬──────────┘
                                    │
                                    ▼
                         ┌─────────────────────┐
                         │  Feature Detection   │
                         └──────────┬──────────┘
                                    │
              ┌─────────────────────┼─────────────────────┐
              ▼                     ▼                     ▼
   ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐
   │ Feature Memory    │  │   Code Index      │  │   Task History    │
   │ Retrieval         │  │   Expansion       │  │   Retrieval       │
   └────────┬─────────┘  └────────┬─────────┘  └────────┬─────────┘
            │                     │                     │
            └─────────────────────┼─────────────────────┘
                                  ▼
                       ┌──────────────────────┐
                       │ Context Pack Builder  │
                       └──────────┬───────────┘
                                  ▼
                       ┌──────────────────────┐
                       │ Isolated Task Runtime │
                       └──────────┬───────────┘
                                  ▼
                       ┌──────────────────────┐
                       │ Tools / Code / Tests  │
                       └──────────┬───────────┘
                                  ▼
                       ┌──────────────────────┐
                       │  Task Result Summary  │
                       └──────────┬───────────┘
                                  ▼
                       ┌──────────────────────┐
                       │ Candidate Knowledge   │
                       └──────────┬───────────┘
                                  ▼
                       ┌──────────────────────┐
                       │ Feature/Memory Update │
                       └──────────┬───────────┘
                                  ▼
                       ┌──────────────────────┐
                       │  Project Memory Store │
                       └──────────────────────┘
```

## 5.2 核心组件说明

| 组件 | 职责 |
| --- | --- |
| Task Orchestrator | 创建任务、管理状态机、调度执行流程 |
| Task Intake | 解析用户任务，识别任务类型、关键词、风险、是否需要改代码 |
| Feature Detection | 判断任务是否命中已有 Feature，或是否为新 Feature |
| Feature Memory Retrieval | 检索相关 Feature Card、Feature Map、Feature Deep Note |
| Code Index Expansion | 根据 Feature、文件、符号扩展相关代码信息 |
| Task History Retrieval | 检索历史相关任务摘要 |
| Context Pack Builder | 构建当前任务的最小必要上下文 |
| Isolated Task Runtime | 执行当前任务，保持上下文隔离 |
| Tool Layer | 读文件、搜代码、改代码、运行测试、Git 操作等 |
| Verification Engine | 执行静态检查、单测、集成测试、影响面测试 |
| Knowledge Extractor | 从任务总结中提取候选长期知识 |
| Memory Updater | 更新 Feature Memory、Bug Pattern、Runbook、Task Summary |
| Staleness Checker | 根据文件 hash、commit、symbol 变化检测知识过期 |
| Project Memory Store | 存储长期 Memory、向量、元数据、状态信息 |

# 6. Memory 分层设计

系统 Memory 分为以下几类：

```latex
1. Project Profile Memory
2. Feature Memory
3. Module Card
4. Code Index Memory
5. Decision Memory
6. Task Memory
7. Bug Pattern Memory
8. Runbook Memory
```

## 6.1 Project Profile Memory

### 6.1.1 定义

项目级概览信息，用于让 Agent 快速知道仓库基础情况。

### 6.1.2 内容

```latex
项目名称
技术栈
包管理器
启动命令
测试命令
构建命令
主要目录结构
代码规范
提交规范
CI 流程
```

### 6.1.3 示例

```markdown
# Project Profile

- Runtime: Node.js 20
- Language: TypeScript
- Package Manager: pnpm
- Framework: Next.js + Fastify
- Test: Vitest
- Lint: ESLint

## Main Folders
- apps/web
- apps/api
- packages/core
- packages/db

## Common Commands
- Install: pnpm install
- Test: pnpm test
- Type Check: pnpm typecheck
- Lint: pnpm lint
```

### 6.1.4 使用方式

Project Profile 属于 Hot Memory。

每个任务默认注入简短版本。

## 6.2 Feature Memory

### 6.2.1 定义

Feature Memory 是系统最核心的长期记忆。

它描述某个功能、业务规则、用户流程或系统能力：

```latex
是什么
如何工作
涉及哪些模块
涉及哪些文件
涉及哪些关键函数
这些文件和函数分别承担什么角色
有哪些业务规则
有哪些测试
有哪些风险
历史上出过什么问题
```

### 6.2.2 Feature 类型

Feature 可以分为：

| 类型 | 说明 | 示例 |
| --- | --- | --- |
| product_feature | 用户可感知功能 | 订单支付、邀请返利 |
| business_rule | 业务规则 | 取消订单后禁止支付 |
| system_capability | 系统能力 | 文件上传、权限校验 |
| user_flow | 用户流程 | 注册登录流程、下单支付流程 |
| technical_feature | 技术能力 | RAG 检索、Agent 工具调用 |

### 6.2.3 Feature Memory 三层结构

Feature Memory 分为三层：

```latex
L1: Feature Card
L2: Feature Map
L3: Feature Deep Note
```

### 6.2.4 Feature Card

Feature Card 是默认检索和注入的内容。

建议大小：

```latex
300 ~ 800 tokens
```

包含：

```latex
功能定义
核心规则
核心文件
关键函数
相关测试
风险点
```

#### 示例

```markdown
# Feature: 订单取消后禁止支付

## Definition
当订单进入 cancelled 状态后，用户不能再发起支付；即使外部支付回调到达，也不能把订单状态改为 paid。

## Business Rules
- cancelled 是订单终态。
- cancelled 不能流转到 paid。
- payment 模块不能直接修改 order.status，必须通过 OrderService。

## Key Files
- src/order/order-state-machine.ts
  - 定义订单状态流转规则。
- src/order/order-service.ts
  - 提供 cancelOrder、payOrder 等订单操作入口。
- src/payment/payment-service.ts
  - 创建支付、处理支付结果。
- tests/order/order-state-machine.test.ts
  - 状态流转规则测试。

## Key Symbols
- canTransition
  - 判断状态流转是否合法。
- OrderService.payOrder
  - 订单支付状态变更入口。
- PaymentService.handleCallback
  - 外部支付回调处理入口。

## Tests
- pnpm test tests/order/order-state-machine.test.ts
- pnpm test tests/payment/payment-service.test.ts

## Risks
- 支付回调可能晚于订单取消到达。
- payment 模块不能绕过 OrderService 直接更新订单状态。
- 前端隐藏支付入口不能代替后端校验。
```

### 6.2.5 Feature Map

Feature Map 是结构化关系图，主要供系统使用，不一定直接注入给 LLM。

它描述：

```latex
Feature -> Module
Feature -> File
Feature -> Symbol
Feature -> Test
Feature -> Task
Feature -> Decision
Feature -> BugPattern
```

#### 示例

```json
{
  "feature": "订单取消后禁止支付",
  "modules": ["order", "payment"],
  "files": [
    {
      "path": "src/order/order-state-machine.ts",
      "role": "core_logic",
      "reason": "定义订单状态流转规则"
    },
    {
      "path": "src/payment/payment-service.ts",
      "role": "integration",
      "reason": "处理支付请求和支付回调"
    }
  ],
  "symbols": [
    {
      "name": "canTransition",
      "filePath": "src/order/order-state-machine.ts",
      "role": "state_transition",
      "reason": "判断状态流转是否合法"
    }
  ],
  "tests": [
    "tests/order/order-state-machine.test.ts"
  ]
}
```

### 6.2.6 Feature Deep Note

Feature Deep Note 只用于复杂功能。

包含：

```latex
完整业务流程
复杂状态机
边界条件
时序图
完整调用链
历史设计原因
重要历史变更
```

默认不注入，只在复杂需求、重构或深度咨询时按需读取。

## 6.3 Module Card

### 6.3.1 定义

Module Card 是轻量模块导航，不是模块百科。

它回答：

```latex
这个模块大概负责什么？
入口文件有哪些？
关键约束有哪些？
相关测试在哪里？
有哪些常见风险？
```

### 6.3.2 设计原则

```latex
1. 控制在 200 ~ 500 tokens。
2. 只放稳定、高价值的信息。
3. 不放完整实现细节。
4. 不解释每个函数。
5. 不替代 Code Index。
6. 不替代 Feature Memory。
```

### 6.3.3 示例

```markdown
# Module Card: payment

## Role
处理支付创建、支付回调、支付状态同步。

## Entry Files
- src/payment/payment-service.ts
- src/payment/payment-callback.ts
- src/payment/payment-types.ts

## Key Rules
- 支付成功后不能直接写 order.status，必须调用 OrderService。
- 支付回调需要幂等处理。
- 外部支付状态不能直接等同于内部订单状态。

## Related Modules
- order
- refund
- billing

## Tests
- tests/payment/payment-service.test.ts
- tests/payment/payment-callback.test.ts

## Risks
- 支付回调重复触发可能导致重复状态变更。
- payment 和 order 的状态同步容易产生跨模块 bug。
```

## 6.4 Code Index Memory

### 6.4.1 定义

Code Index 是结构化代码事实，不是自然语言总结。

它负责回答：

```latex
文件在哪里？
函数在哪里？
谁调用了谁？
谁导出了什么？
某个文件对应哪些测试？
某个函数被哪些 Feature 使用？
文件 hash 是否变化？
```

### 6.4.2 内容

```latex
文件树
文件 hash
符号定义
函数签名
类定义
接口定义
import/export 关系
调用关系
模块依赖关系
测试映射
Feature 到代码的关系
```

### 6.4.3 示例

```json
{
  "file": "src/order/order-service.ts",
  "hash": "abc123",
  "symbols": [
    {
      "name": "OrderService",
      "kind": "class",
      "exports": true,
      "methods": ["createOrder", "cancelOrder", "payOrder"]
    }
  ],
  "imports": [
    "src/order/order-repository.ts",
    "src/order/order-state-machine.ts"
  ],
  "tests": [
    "tests/order/order-service.test.ts"
  ],
  "relatedFeatures": [
    "订单取消",
    "订单支付",
    "订单取消后禁止支付"
  ]
}
```

### 6.4.4 实现建议

对于 TypeScript 仓库，可以使用：

```latex
ts-morph
TypeScript Compiler API
tree-sitter
ripgrep
LSP
```

其中：

```latex
ts-morph 适合 TS/JS 符号索引
ripgrep 适合快速文本搜索
tree-sitter 适合多语言 AST
LSP 适合跨语言定义、引用、诊断能力
```

## 6.5 Decision Memory

### 6.5.1 定义

Decision Memory 类似 ADR，用于保存长期有效的架构决策、业务约束和跨模块规则。

### 6.5.2 示例

```markdown
# ADR-003: 所有订单状态修改必须经过 OrderService

## Status
Active

## Decision
任何订单状态变更必须通过 OrderService 调用 order-state-machine 校验，不允许其他模块直接更新订单状态字段。

## Reason
避免 payment、shipment、refund 模块绕过状态约束导致数据不一致。

## Applies To
- Feature: 订单支付
- Feature: 订单取消
- Feature: 订单取消后禁止支付
- Modules:
  - order
  - payment
  - refund
  - shipment
```

### 6.5.3 审核策略

Decision Memory 是高影响知识。

通常需要人工审核，尤其涉及：

```latex
架构约束
权限模型
安全规则
数据库一致性规则
公共 API contract
跨模块调用约定
```

## 6.6 Task Memory

### 6.6.1 定义

Task Memory 保存每个任务完成后的摘要。

不保存完整对话。

### 6.6.2 内容

```latex
任务目标
任务类型
相关 Feature
相关模块
修改文件
根因分析
实现方案
验证结果
风险
候选知识
关联 commit / PR
```

### 6.6.3 示例

```markdown
# TASK-20260721-001

## Goal
修复订单取消后仍然可以支付的问题。

## Intent
bug_fix

## Related Features
- 订单取消后禁止支付
- 订单支付
- 支付回调幂等

## Related Modules
- order
- payment

## Changed Files
- src/order/order-state-machine.ts
- tests/order/order-state-machine.test.ts

## Root Cause
cancelled 状态下没有显式拒绝 pay 事件。

## Solution
在 transition rules 中增加 cancelled -> pay 的拒绝规则。

## Verification
- pnpm test tests/order/order-state-machine.test.ts passed

## Candidate Knowledge
- cancelled 是终态。
- 修改状态机必须补充回归测试。
- payment 回调必须校验订单当前状态。
```

## 6.7 Bug Pattern Memory

### 6.7.1 定义

Bug Pattern 记录某类问题如何发生、如何排查、如何验证。

Feature Memory 关注：

```latex
功能正常情况下应该如何工作
```

Bug Pattern Memory 关注：

```latex
这个功能通常会怎么坏
```

### 6.7.2 示例

```markdown
# Bug Pattern: 订单状态绕过状态机

## Symptom
订单状态出现非法流转，例如 cancelled 后仍然 paid。

## Common Cause
某些模块绕过 OrderService，直接更新 order.status。

## Related Features
- 订单支付
- 订单取消
- 订单取消后禁止支付
- 支付回调幂等

## Related Files
- src/order/order-service.ts
- src/order/order-state-machine.ts
- src/payment/payment-service.ts

## Debug Steps
1. 搜索对 order.status 的直接赋值。
2. 检查 payment/refund/shipment 是否调用 OrderService。
3. 检查支付回调是否校验订单当前状态。
4. 运行 order-state-machine 测试。
```

## 6.8 Runbook Memory

### 6.8.1 定义

Runbook 保存常用操作步骤，用于提高 Agent 执行效率。

### 6.8.2 示例

```markdown
# Runbook: Order and Payment Tests

## Run order state machine tests
pnpm test tests/order/order-state-machine.test.ts

## Run payment tests
pnpm test tests/payment/payment-service.test.ts

## Type check
pnpm typecheck

## Lint
pnpm lint
```

# 7. Memory 冷热分层

为了控制 token，Memory 需要冷热分层。

```latex
Hot Memory：每个任务默认注入
Warm Memory：任务相关时注入摘要
Cold Memory：按需检索，不直接注入
Raw Source：代码、测试、文档，必要时读取
```

## 7.1 Hot Memory

默认注入，必须很短。

内容：

```latex
项目技术栈
执行原则
安全规则
测试命令摘要
Memory 使用规则
```

建议大小：

```latex
500 ~ 1500 tokens
```

## 7.2 Warm Memory

任务相关时注入。

内容：

```latex
相关 Feature Card
相关 Module Card
相关 ADR
相关 Bug Pattern
相关测试策略
```

建议大小：

```latex
1500 ~ 4000 tokens
```

## 7.3 Cold Memory

不直接注入，只提供查询入口。

内容：

```latex
Feature Deep Note
完整历史任务
完整 ADR
复杂调用链
大型文件摘要
完整测试报告
```

## 7.4 Raw Source

原始代码、测试、配置、文档。

使用规则：

```latex
1. 修改代码前必须读取相关源文件。
2. 回答实现细节问题时应尽量引用当前代码。
3. Memory 和源码冲突时，以源码为准。
```

# 8. 数据模型设计

## 8.1 技术选型

建议使用：

```latex
PostgreSQL
pgvector
Git file hash
Markdown 文件
可选：Redis / BullMQ / Object Storage
```

## 8.2 projects

```sql
CREATE TABLE projects (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  repo_url TEXT,
  default_branch TEXT,
  created_at TIMESTAMP DEFAULT now(),
  updated_at TIMESTAMP DEFAULT now()
);
```

## 8.3 repo_snapshots

```sql
CREATE TABLE repo_snapshots (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  commit_hash TEXT NOT NULL,
  branch TEXT,
  created_at TIMESTAMP DEFAULT now()
);
```

## 8.4 files

```sql
CREATE TABLE files (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  path TEXT NOT NULL,
  language TEXT,
  hash TEXT NOT NULL,
  size_bytes INTEGER,
  last_indexed_commit TEXT,
  updated_at TIMESTAMP DEFAULT now()
);
```

## 8.5 symbols

```sql
CREATE TABLE symbols (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  file_id TEXT NOT NULL,
  name TEXT NOT NULL,
  kind TEXT NOT NULL,
  export_type TEXT,
  start_line INTEGER,
  end_line INTEGER,
  signature TEXT,
  doc TEXT
);
```

symbol kind 示例：

```latex
function
class
interface
type
method
const
enum
```

## 8.6 features

```sql
CREATE TABLE features (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  definition TEXT,
  status TEXT DEFAULT 'active',
  confidence FLOAT DEFAULT 0.7,
  source_task_id TEXT,
  source_commit_hash TEXT,
  created_at TIMESTAMP DEFAULT now(),
  updated_at TIMESTAMP DEFAULT now()
);
```

feature type 示例：

```latex
product_feature
business_rule
system_capability
user_flow
technical_feature
```

## 8.7 feature_files

```sql
CREATE TABLE feature_files (
  id TEXT PRIMARY KEY,
  feature_id TEXT NOT NULL,
  file_id TEXT NOT NULL,
  role TEXT NOT NULL,
  reason TEXT,
  file_hash_when_linked TEXT,
  created_at TIMESTAMP DEFAULT now()
);
```

file role 示例：

```latex
entry
core_logic
validation
persistence
api
ui
test
config
integration
```

## 8.8 feature_symbols

```sql
CREATE TABLE feature_symbols (
  id TEXT PRIMARY KEY,
  feature_id TEXT NOT NULL,
  symbol_id TEXT NOT NULL,
  role TEXT NOT NULL,
  reason TEXT,
  created_at TIMESTAMP DEFAULT now()
);
```

symbol role 示例：

```latex
entry_point
domain_model
state_transition
validation
side_effect
integration
test_helper
```

## 8.9 knowledge_items

用于保存 ADR、Bug Pattern、Runbook、规则、风险、Module Card 等通用知识。

```sql
CREATE TABLE knowledge_items (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  summary TEXT,
  related_feature_ids TEXT[],
  scope_modules TEXT[],
  scope_files TEXT[],
  scope_symbols TEXT[],
  source_task_id TEXT,
  source_commit_hash TEXT,
  source_file_hashes JSONB,
  confidence FLOAT DEFAULT 0.7,
  status TEXT DEFAULT 'active',
  review_status TEXT DEFAULT 'auto',
  claim_type TEXT,
  created_at TIMESTAMP DEFAULT now(),
  updated_at TIMESTAMP DEFAULT now()
);
```

knowledge type 示例：

```latex
architecture_decision
coding_convention
bug_pattern
test_strategy
runbook
task_learning
api_contract
data_model
risk_note
module_card
project_profile
```

claim_type 示例：

```latex
fact
inference
recommendation
convention
decision
```

## 8.10 embeddings

统一保存向量。

```sql
CREATE TABLE embeddings (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  embedding vector(1536),
  created_at TIMESTAMP DEFAULT now()
);
```

entity_type 示例：

```latex
feature
knowledge_item
task_summary
file_summary
module_card
```

## 8.11 tasks

```sql
CREATE TABLE tasks (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT,
  intent TEXT,
  status TEXT,
  branch TEXT,
  base_commit_hash TEXT,
  final_commit_hash TEXT,
  created_at TIMESTAMP DEFAULT now(),
  completed_at TIMESTAMP
);
```

## 8.12 task_summaries

```sql
CREATE TABLE task_summaries (
  task_id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL,
  summary TEXT NOT NULL,
  related_features TEXT[],
  related_modules TEXT[],
  changed_files TEXT[],
  root_cause TEXT,
  solution TEXT,
  verification TEXT,
  risks TEXT,
  created_at TIMESTAMP DEFAULT now()
);
```

## 8.13 task_events

```sql
CREATE TABLE task_events (
  id TEXT PRIMARY KEY,
  task_id TEXT NOT NULL,
  type TEXT NOT NULL,
  content JSONB,
  created_at TIMESTAMP DEFAULT now()
);
```

event type 示例：

```latex
task_created
repo_synced
feature_detected
context_built
llm_called
tool_called
file_read
file_modified
test_run
error
summary_created
knowledge_candidate_created
feature_updated
```

# 9. 工作流设计

## 9.1 总体流程

任务执行分为 10 个阶段：

```latex
Phase 0: Repo Sync / Index Update
Phase 1: Task Intake
Phase 2: Feature Detection
Phase 3: Context Retrieval
Phase 4: Context Pack Build
Phase 5: Isolated Execution
Phase 6: Verification
Phase 7: Task Summary
Phase 8: Knowledge Extraction
Phase 9: Feature / Memory Update
```

## 9.2 Phase 0：Repo Sync / Index Update

### 目标

确保当前代码索引、文件 hash、符号信息和 Memory 状态是最新的。

### 流程

```latex
1. 拉取最新代码。
2. 获取当前 commit hash。
3. 计算变更文件。
4. 更新文件 hash。
5. 对变更文件重新做符号索引。
6. 更新文件和符号关系。
7. 检查 Feature Memory / Knowledge Item 是否 stale。
```

### 伪代码

```typescript
async function syncRepo(projectId: string) {
  const currentCommit = await git.getHeadCommit();
  const changedFiles = await git.getChangedFilesSinceLastIndex();

  for (const file of changedFiles) {
    const hash = await hashFile(file);
    await upsertFileIndex(file, hash);
    await updateSymbols(file);
  }

  await markStaleFeatures(projectId, changedFiles);
  await markStaleKnowledge(projectId, changedFiles);
}
```

## 9.3 Phase 1：Task Intake

### 目标

把用户自然语言任务解析为结构化任务。

### 示例输入

```latex
修复订单取消后还能支付的问题
```

### 示例输出

```json
{
  "intent": "bug_fix",
  "keywords": ["订单", "取消", "支付"],
  "possibleFeatures": ["订单取消后禁止支付", "订单支付", "支付回调幂等"],
  "possibleModules": ["order", "payment"],
  "requiresCodeChange": true,
  "requiresTests": true,
  "riskLevel": "medium"
}
```

### Schema 示例

```typescript
const TaskIntentSchema = z.object({
  intent: z.enum([
    'feature',
    'bug_fix',
    'refactor',
    'test',
    'doc',
    'analysis',
    'consult'
  ]),
  keywords: z.array(z.string()),
  possibleFeatures: z.array(z.string()),
  possibleModules: z.array(z.string()),
  possibleFiles: z.array(z.string()),
  requiresCodeChange: z.boolean(),
  requiresTests: z.boolean(),
  riskLevel: z.enum(['low', 'medium', 'high']),
});
```

## 9.4 Phase 2：Feature Detection

### 目标

判断当前任务：

```latex
是否命中已有 Feature
是否是已有 Feature 的 Bug
是否是已有 Feature 的增强
是否涉及多个 Feature
是否是一个新 Feature
```

### 示例

任务：

```latex
修复订单取消后还能支付的问题
```

可能命中：

```latex
Feature: 订单取消后禁止支付
Feature: 订单支付
Feature: 支付回调幂等
Bug Pattern: 订单状态绕过状态机
```

如果没有命中已有 Feature，则标记：

```latex
new_feature_candidate = true
```

任务完成后生成候选 Feature Card。

## 9.5 Phase 3：Context Retrieval

### 检索来源

```latex
1. Project Profile
2. Feature Memory
3. Feature Map
4. Module Card
5. Decision Memory
6. Bug Pattern Memory
7. Task Summary
8. Code Index
9. Runbook
```

### 检索策略

使用 Hybrid Retrieval：

```latex
关键词检索
+ 向量检索
+ Feature 过滤
+ 文件过滤
+ 符号索引
+ 最近任务排序
+ stale 状态过滤
```

### 推荐优先级

```latex
1. Feature Card
2. Feature Map
3. 相关 Code Index
4. 相关 ADR
5. 相关 Bug Pattern
6. 相关 Task Summary
7. Module Card
8. Runbook
```

## 9.6 Phase 4：Context Pack Build

### 目标

为当前任务生成最小必要上下文。

Context Pack 应以 Feature 为中心，而不是以 Module 为中心。

### 示例

```markdown
# Task Context Pack

## Task
修复订单取消后仍然可以支付的问题。

## Relevant Feature
### 订单取消后禁止支付

Definition:
- 订单进入 cancelled 状态后，不能再发起支付。
- 支付回调不能把 cancelled 订单改成 paid。

Business Rules:
- cancelled 是终态。
- payment 不能直接修改 order.status，必须通过 OrderService。

Key Files:
- src/order/order-state-machine.ts: 状态流转规则。
- src/order/order-service.ts: 订单状态变更入口。
- src/payment/payment-service.ts: 支付请求和回调。
- tests/order/order-state-machine.test.ts: 状态机回归测试。

Key Symbols:
- canTransition: 判断状态流转是否合法。
- OrderService.payOrder: 支付状态更新入口。
- PaymentService.handleCallback: 处理支付回调。

Related Bug Patterns:
- 订单状态绕过状态机。
- 支付回调乱序。

Suggested Steps:
1. 查看 order-state-machine.ts 中 cancelled 的流转规则。
2. 查看 payment-service.ts 是否绕过 OrderService。
3. 增加 cancelled -> pay 的回归测试。
4. 运行 order-state-machine 和 payment 相关测试。

Suggested Verification:
- pnpm test tests/order/order-state-machine.test.ts
- pnpm test tests/payment/payment-service.test.ts
- pnpm typecheck

Warnings:
- Feature Memory 基于 commit abc123。
- 当前 payment-service.ts 已变化，需要重新验证。
```

## 9.7 Phase 5：Isolated Execution

### 目标

在隔离环境中执行任务。

每个任务拥有：

```latex
独立对话上下文
独立 scratchpad
独立分支
独立工作目录，可选
独立工具调用记录
独立 token budget
```

### 执行步骤

```latex
1. Understand
2. Plan
3. Inspect
4. Modify
5. Test
6. Review
```

### 强制约束

```latex
1. 不允许盲信 Memory。
2. 代码仓库是最终事实源。
3. 修改代码前必须读取相关源文件。
4. 如果知识标记 stale，必须重新验证。
5. 修改代码后必须运行相关测试。
6. 无法运行测试时必须说明原因。
7. 所有长期结论必须带来源。
```

## 9.8 Phase 6：Verification

### 分层验证

```latex
Level 1: 静态检查
- typecheck
- lint

Level 2: 相关测试
- 单元测试
- 模块测试
- Feature 相关测试

Level 3: 影响面测试
- 被影响 Feature 测试
- 被影响模块测试
- 集成测试

Level 4: 人工确认
- 高风险操作
- 数据迁移
- 安全相关修改
- 权限相关修改
```

### 测试选择依据

```latex
Feature -> Test
File -> Test
Symbol -> Test
Task Changed Files -> Test
```

## 9.9 Phase 7：Task Summary

### 示例

```markdown
# Task Summary

## Task
修复订单取消后仍然可以支付的问题。

## Intent
bug_fix

## Related Features
- 订单取消后禁止支付
- 订单支付

## Related Modules
- order
- payment

## Changed Files
- src/order/order-state-machine.ts
- tests/order/order-state-machine.test.ts

## Root Cause
cancelled 状态下缺少对 pay 事件的拒绝规则。

## Solution
在状态机 transition rules 中明确禁止 cancelled -> paid，并补充回归测试。

## Verification
- pnpm test tests/order/order-state-machine.test.ts passed
- pnpm typecheck passed

## Risks
需要确认 payment 模块没有绕过 OrderService 直接更新订单状态。

## Useful Findings
- cancelled 是订单终态。
- 修改状态机必须更新状态机测试。
- 支付回调必须重新校验订单当前状态。
```

## 9.10 Phase 8：Knowledge Extraction

### 候选知识类型

```latex
feature_card_update
feature_map_update
bug_pattern
test_strategy
architecture_rule
risk_note
runbook
api_contract
module_card_update
```

### 示例

```json
[
  {
    "type": "feature_card_update",
    "feature": "订单取消后禁止支付",
    "content": "cancelled 是订单终态，不能通过 pay 事件流转到 paid。",
    "scope_files": [
      "src/order/order-state-machine.ts",
      "tests/order/order-state-machine.test.ts"
    ],
    "confidence": 0.9
  },
  {
    "type": "bug_pattern",
    "title": "订单 cancelled 状态后仍可支付",
    "content": "如果 payment 模块绕过 OrderService 或状态机未显式拒绝 pay 事件，可能导致 cancelled 订单被支付。",
    "related_features": ["订单取消后禁止支付", "订单支付"],
    "scope_files": [
      "src/order/order-state-machine.ts",
      "src/payment/payment-service.ts"
    ],
    "confidence": 0.85
  }
]
```

## 9.11 Phase 9：Feature / Memory Update

### 自动更新条件

```latex
1. 有明确来源文件。
2. 测试通过。
3. confidence >= 0.8。
4. 类型是 feature_card_update / bug_pattern / test_strategy / runbook。
5. 与现有知识无明显冲突。
```

### 需要人工审核的情况

```latex
architecture_decision
coding_convention
API contract
权限规则
安全规则
数据一致性规则
与现有知识冲突的更新
confidence < 0.8
```

### 更新策略

更新不是简单追加，而是 merge 到现有 Memory。

例如：

```latex
cancelled 是终态
```

应该更新到：

```latex
Feature: 订单取消后禁止支付
  - Business Rules
  - Risks
  - Tests
```

而不是新增孤立知识。

# 10. Task 状态机设计

## 10.1 正常状态流转

```latex
created
  ↓
repo_syncing
  ↓
intake_analyzing
  ↓
feature_detecting
  ↓
context_retrieving
  ↓
context_ready
  ↓
planning
  ↓
executing
  ↓
verifying
  ↓
summarizing
  ↓
extracting_knowledge
  ↓
updating_memory
  ↓
completed
```

## 10.2 异常状态

```latex
blocked
failed
needs_human_review
cancelled
```

# 11. Staleness 过期检测设计

## 11.1 过期来源

Memory 可能因为以下原因过期：

```latex
相关文件发生变化
相关 symbol 不存在或签名变化
相关测试失败
相关 Feature 被重构
依赖的 ADR 被废弃
任务基于旧 commit 生成
```

## 11.2 Feature Memory 过期字段

Feature Memory 应记录：

```latex
source_commit_hash
related_files
related_symbols
file_hashes
last_verified_at
status
confidence
```

## 11.3 状态定义

| 状态 | 含义 |
| --- | --- |
| active | 当前可用 |
| partially_stale | 部分关联文件或 symbol 变化，需要局部验证 |
| stale | 相关代码已明显变化，只能作为线索 |
| needs_review | 需要人工或 Agent 重新确认 |
| deprecated | 已废弃，默认不使用 |
| rejected | 已拒绝，不进入检索 |

## 11.4 检索时处理方式

```latex
active：正常使用
partially_stale：可使用，但相关部分必须验证
stale：只能作为线索，必须验证
deprecated：默认不使用，除非查历史
needs_review：降低权重，需要确认
```

# 12. Retrieval 检索设计

## 12.1 Hybrid Retrieval

单纯向量检索不够可靠，推荐混合检索。

```latex
Hybrid Retrieval =
  关键词检索
  + 向量检索
  + Feature 过滤
  + 文件过滤
  + 符号索引
  + 最近任务排序
  + 状态过滤
  + 置信度排序
```

## 12.2 推荐评分

```typescript
score =
  semanticScore * 0.35 +
  keywordScore * 0.25 +
  featureMatchScore * 0.2 +
  freshnessScore * 0.1 +
  confidenceScore * 0.1;
```

对于 stale 知识：

```typescript
score *= 0.4;
```

对于 partially_stale：

```typescript
score *= 0.7;
```

# 13. Context Pack 设计

## 13.1 目标

Context Pack 是当前任务的初始上下文包。

它应该满足：

```latex
最小必要
以 Feature 为中心
可追溯
标记过期知识
给出建议阅读路径
给出建议验证方式
```

## 13.2 标准结构

```markdown
# Task Context Pack

## Task
任务描述。

## Task Intent
任务类型、风险等级、是否需要代码修改、是否需要测试。

## Relevant Features
相关 Feature Card 摘要。

## Relevant Business Rules
相关业务规则。

## Key Files
关键文件及原因。

## Key Symbols
关键函数、类、类型及其在 Feature 中的角色。

## Related Decisions
相关 ADR 或架构约束。

## Related Bug Patterns
相关历史 Bug 模式。

## Related Task Summaries
相关历史任务摘要。

## Suggested Inspection Steps
建议先看哪些文件、函数、测试。

## Suggested Verification
建议运行哪些测试或命令。

## Warnings
stale、partially_stale、needs_review 信息。
```

# 14. 文件组织建议

为了让 Memory 可版本化，可以在仓库中维护 Markdown 文件。

```latex
.ai/
  project.md

  features/
    order-cancel-disable-payment.md
    payment-callback-idempotency.md
    user-login.md

  modules/
    order.card.md
    payment.card.md

  decisions/
    ADR-001-service-layer.md
    ADR-002-error-handling.md
    ADR-003-order-status-through-service.md

  bug-patterns/
    order-status-bypass-state-machine.md

  runbooks/
    test.md
    local-dev.md

  tasks/
    TASK-001.md

  index/
    files.json
    symbols.json
    feature-map.json
```

数据库负责：

```latex
结构化 metadata
embedding
检索索引
任务事件
知识状态
stale 检测
```

Markdown 负责：

```latex
人类可读
可 code review
可随代码版本化
```

# 15. Agent Prompt 规则

系统提示应包含以下规则：

```latex
你是一个负责维护代码仓库的 AI Agent。

你会获得一个 Task Context Pack，其中可能包含 Feature Memory、Module Card、项目规则、历史任务和架构决策。

必须遵守：

1. 每个任务上下文独立，不得假设存在未提供的历史对话。
2. Feature Memory 和 Project Memory 只是辅助线索，代码仓库是最终事实源。
3. 如果某条知识标记为 stale 或 partially_stale，必须读取相关源文件验证。
4. 修改代码前必须查看相关文件。
5. 修改代码后必须运行相关测试；无法运行时要说明原因。
6. 不要把临时猜测写入长期知识。
7. 任务完成后必须输出 Task Summary 和 Candidate Knowledge。
8. Candidate Knowledge 必须包含来源文件、适用范围和置信度。
9. 对新功能任务，完成后应生成候选 Feature Card。
10. 对已有功能任务，完成后应判断是否需要更新 Feature Memory。
```

# 16. MVP 实现范围

## 16.1 MVP 目标

第一阶段不追求完整知识图谱，而是实现可用闭环：

```latex
任务隔离
Feature Card
Code Index
Task Summary
Context Pack
Stale Detection
```

## 16.2 MVP 功能列表

```latex
1. 每个任务独立 task_id + 独立上下文。
2. Project Profile 用 Markdown 存储。
3. Feature Card 用 Markdown 存储。
4. Task 完成后生成 Task Summary。
5. Code Index 至少支持文件路径、文件 hash、符号索引。
6. pgvector 做 Feature / Task / Knowledge 的语义检索。
7. 文件 hash 做 stale 检测。
8. Context Pack 以 Feature 为中心构建。
```

## 16.3 MVP 架构

```latex
Feature Card
+ Code Index
+ Task Summary
+ Project Profile
+ PostgreSQL / pgvector
+ Git file hash
+ Context Pack Builder
```

## 16.4 后续增强

```latex
Feature Graph
自动 Feature Detection
自动 Knowledge Promotion
人工审核 UI
测试影响分析
调用关系图
Module Card 自动生成
Feature Deep Note
多语言仓库支持
```

# 17. 安全与质量控制

## 17.1 Memory 污染防护

```latex
1. 只保存摘要，不保存完整对话。
2. 长期知识必须有来源。
3. 区分事实、推测、建议和决策。
4. 高影响知识必须人工审核。
5. stale 知识不能直接作为事实使用。
6. 任务结束后只沉淀候选知识。
7. 定期压缩、验证和重建 Feature Memory。
```

## 17.2 工具调用安全

Agent 工具调用应遵守：

```latex
1. 文件读写限制在仓库工作区。
2. 高风险命令需要确认。
3. 禁止默认访问敏感环境变量。
4. 禁止无授权访问外部系统。
5. 修改数据库、部署、删除文件等操作需要人工确认。
6. 所有工具调用记录到 task_events。
```

## 17.3 高风险知识审核

以下知识必须进入人工审核：

```latex
权限规则
安全策略
数据一致性规则
支付相关规则
账务相关规则
公共 API contract
跨模块架构约定
```

# 18. 示例完整流程

用户任务：

```latex
修复订单取消后仍然可以支付的问题
```

系统执行：

```latex
1. 创建 task_id = TASK-001。
2. 创建分支 ai/TASK-001。
3. 同步 repo，当前 commit = c1。
4. 解析任务：
   - intent = bug_fix
   - keywords = order, cancel, payment
5. Feature Detection：
   - 命中 Feature: 订单取消后禁止支付
   - 命中 Feature: 订单支付
   - 命中 Bug Pattern: 订单状态绕过状态机
6. 检索：
   - Feature Card: 订单取消后禁止支付
   - Feature Map: 相关文件和关键函数
   - ADR-003: 所有订单状态修改必须经过 OrderService
   - 最近相关任务 TASK-087
7. 构建 Context Pack。
8. Agent 读取：
   - order-state-machine.ts
   - order-service.ts
   - payment-service.ts
   - order-state-machine.test.ts
9. Agent 修改代码。
10. Agent 运行：
   - pnpm test tests/order/order-state-machine.test.ts
   - pnpm typecheck
11. 生成 Task Summary。
12. 提取候选知识：
   - 更新 Feature: 订单取消后禁止支付
   - 更新 Bug Pattern: 状态绕过状态机
   - 更新 Test Strategy: 修改状态机必须补测试
13. 更新 Memory。
14. 标记任务 completed。
```

# 19. 最佳实践总结

```latex
1. 任务上下文隔离，历史对话不共享。
2. 以 Feature 为任务理解入口，而不是以 Module 为入口。
3. Module Card 只做轻量导航，不做模块百科。
4. Code Index 负责精确代码事实。
5. Feature Memory 负责功能定义、业务规则、实现地图、关键文件、关键函数和测试。
6. Task Memory 只保存摘要，不保存完整对话。
7. Decision Memory 保存长期架构约束。
8. Bug Pattern Memory 保存高频问题模式。
9. Memory 按需检索，不默认全量注入。
10. 每条长期知识必须有来源、commit、scope、状态和置信度。
11. 代码仓库永远是最终事实源。
12. stale 知识只能作为线索，不能作为事实。
13. 任务结束后只沉淀经过整理的候选知识。
14. 高影响知识需要人工审核。
15. 用 Hybrid Retrieval，不要只依赖向量检索。
```

# 20. 总结

本系统的核心设计是：

```latex
Feature-first Repo Memory System
```

它把 Repo Agent 的长期记忆从模块视角调整为功能视角。

核心关系为：

```latex
Module 是代码组织单元
Feature 是任务理解单元
File / Symbol 是实现落点
Task 是历史来源
Code 是最终事实源
```

Agent 处理任务时的标准路径是：

```latex
用户任务
  ↓
识别相关 Feature
  ↓
理解功能定义和业务规则
  ↓
定位相关模块、文件、函数
  ↓
读取当前代码验证
  ↓
修改或回答
  ↓
运行相关测试
  ↓
沉淀 Task Summary
  ↓
更新 Feature Memory / Bug Pattern / Runbook
```

这种设计可以同时满足：

```latex
任务上下文干净
公共知识可复用
代码事实可验证
Memory 可过期
知识可追溯
Agent 越用越懂仓库
```
