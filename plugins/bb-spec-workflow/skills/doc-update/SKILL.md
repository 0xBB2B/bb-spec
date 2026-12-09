---
name: doc-update
description: 文档与代码一致性维护——代码是事实，让仓库根目录下名单固定的根文档（README*.md、CLAUDE.md、AGENTS.md、CONTRIBUTING.md、ARCHITECTURE.md、DESIGN.md，名单外的不碰）追平代码（没有 ARCHITECTURE.md 时全仓模式读代码起草），并检查代码是否违反 AGENTS.md 项目约束；/exec、/revise 收尾时以 --tail 收尾模式调用，额外核对本分支 PRD 与交付是否一致；不碰已合并的 PRD；改代码先问用户、转 /revise。触发：/doc-update、文档和代码不一致、README 过期、维护一下文档。跳过：单点 bug 或定向修复（→/revise）、新需求（→/prd）。
argument-hint: [--tail | 可选：限定范围，如某目录 / 某文档]
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)
---

# Doc-Update 文档与代码一致性维护

默认认为「代码是事实」，让根文档追平代码；DESIGN.md 例外：它是设计规范，和代码对不上时请用户裁决。

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- **根文档**：仓库根目录下名单内的文档，名单在步骤 1。
- **全仓模式 / 收尾模式**：本 skill 的两种运行方式，区别在「两种模式」。
- **基线分支**：main 或 master。
- **本分支 PRD**：`${CLAUDE_PLUGIN_ROOT}/scripts/branch-prds.sh <基线分支>` 输出的 `new=` 行里列出的 PRD，即本分支新增、还没合并的 PRD。
- **A / B / C / D 类**：四类发现，定义在「四类发现」。
- **挂单**：交给 `/revise` 的待修问题，格式在步骤 4。

## 核心原则（兼硬约束）

1. 代码是事实，文档追平代码：不得凭文档反推代码该怎么写（DESIGN.md 除外，归 C 类）。
2. 不改代码：本 skill 只改文档，单点 bug 或定向修复走 `/revise`。代码明显违反 AGENTS.md 项目约束时，应停下用 `AskUserQuestion` 请用户拍板，用户同意后产出挂单交给 `/revise`。
3. 已合并的 PRD 只读：PRD 是需求记录，合并后冻结，两种模式都不得改、不得删；唯一能改的是收尾模式下的本分支 PRD。本 skill 不新增需求，新需求走 `/prd`。
4. 批改前先汇总（收尾模式的 A 类除外）：应把所有发现分类列出，连同默认动作和待裁决项一次展示，用户批准后才落盘。
5. 最小影响：用 `Edit` 精准替换过期的 symbol / 路径 / 命令 / 配置，只改确实过期的那几行，不得借机整理排版、调整标题层级。
6. 只写最新结果：文档只写当前代码的行为；不得加"原来是 X、现在改为 Y""已废弃保留兼容"这类过渡表述，废弃的内容直接删。

## 两种模式

| | 全仓模式（手动 `/doc-update`） | 收尾模式（`--tail`，由 `/exec`、`/revise` 调用） |
|---|---|---|
| 范围 | 名单内的全部根文档 + 全部代码对照 AGENTS.md；本分支 PRD 不处理 | 根文档中引用了本分支改动文件、命令、配置项的段落 + 本分支改动的代码对照 AGENTS.md + 本分支 PRD |
| A 类 | 汇总后经用户批准再改 | 直接改，在简报中逐条列出 |
| commit | 不 commit、不 push，改动留在工作区，由用户决定何时提交 | 不 commit、不 push，由调用方连同其他收尾改动一起提交 |

## 四类发现

| 编号 | 类别 | 含义 | 默认动作 |
|---|---|---|---|
| A | `doc-stale` | 名单内的 README*.md / CLAUDE.md / AGENTS.md / CONTRIBUTING.md 引用了已改名、删除或行为变了的函数、路径、命令、配置项；或 ARCHITECTURE.md 没写到新增的模块、目录、数据表、API 分组，仍写着已删除、已搬走的，关键流程经过的模块变了 | 改文档追平代码 |
| B | `prd-stale`（仅收尾模式） | 本分支 PRD 的约束或验收与实际交付不一致，且没有经用户同意的修改记录 | AskUserQuestion：改 PRD 认可代码 / 转 `/revise` 改代码 |
| C | `code-violation` | 代码明显违反 AGENTS.md 的项目约束，或界面代码和项目根 DESIGN.md 对不上（DESIGN.md 是规范，不按 A 类改成代码的样子；DESIGN.md 里任何和代码不一致的地方都归 C 类，包括颜色、尺寸、组件写法里的结构和类名） | AskUserQuestion：改代码（转 `/revise`）/ 改项目约束或 DESIGN.md / 跳过；选之前两边都不改 |
| D | `agents-conflict` | AGENTS.md 的约束之间互相矛盾，或与已激活的技术栈 skill 冲突 | 不得自行裁决，AskUserQuestion：选保留哪条 |

每条发现应写出具体 `文件:行号` 和一句话说明哪里不一致；说不出位置的丢弃。性能、可读性、口味偏好不算 C 类。

## 工作流

### 步骤 0：读取配置 + 确定范围

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/bbspec-paths.sh
```

`${DOCS_DIR}` 取输出的 `docs_dir`，文档仓库取 `docs_repo`。

```
$ARGUMENTS 是 --tail       → 收尾模式
    本分支改动文件：在本次改动的每个仓库里 git diff <基线分支>...HEAD --name-only
    本分支 PRD：${CLAUDE_PLUGIN_ROOT}/scripts/branch-prds.sh <基线分支> 输出的 new= 行
$ARGUMENTS 是其他非空内容 → 全仓模式，只处理参数指定的目录或文档
$ARGUMENTS 为空           → 全仓模式
```

### 步骤 1：盘点

主 agent 自己做，不得派子代理：

1. 读根文档：只认下面这份名单，名单外的文档不得读、不得改。
   - 名单：每个仓库根目录下的 `README*.md`（含各语言版本）、`CLAUDE.md`、`AGENTS.md`、`CONTRIBUTING.md`、`ARCHITECTURE.md`、`DESIGN.md`，不存在的跳过。单仓库就是项目根；多仓库工作区包括每个成员仓库的根和文档仓库的根。
   - 名单外的例子：`CHANGELOG.md`（发版工具生成）、`docs/` 等子目录里的文档、子目录里的 `README.md`。
   - 例外：全仓模式下用户在参数里点名的文档照样处理，即使在名单外。
2. 抽取可核对的引用：文档里出现的函数名、文件路径、命令、env var、CLI flag、配置 key、默认值、超时阈值。
3. 对照代码，确认每个引用在代码里是否还成立：

   ```
   codegraph 可用 → codegraph_explore
   不可用         → grep -rnE + 读相关文件
   ```

4. 项目约束核对：逐条读 AGENTS.md「项目约束」，在范围内的代码里找违反项。
   - DESIGN.md 核对：项目根有 DESIGN.md 时，在范围内的界面代码里找用到的颜色、字号、间距、圆角、阴影不在 DESIGN.md 里、或和 DESIGN.md 写的值不同的地方，记为 C 类，写出代码 文件:行号 和 DESIGN.md 里的值。
5. 对照 ARCHITECTURE.md：

   | | 全仓模式 | 收尾模式 |
   |---|---|---|
   | 有 ARCHITECTURE.md | 整份核对模块地图、关键流程、数据表、API 与代码现状 | 看本分支是否新增、删除、搬迁了模块目录，增删了数据表（migration / DDL），增删了 API 分组（路由定义），或改变了关键流程经过的模块；有则记为 A 类，随本分支的结构变化追平 |
   | 没有 ARCHITECTURE.md | 读代码按「ARCHITECTURE.md 模板」起草，记为 A 类的一条（附完整草稿），随 A 类一起批准后落盘 | 跳过，在简报「待用户后续处理」写"可运行 /doc-update 起草 ARCHITECTURE.md" |

6. 收尾模式额外：读本分支 PRD 的每条约束与验收，对照本分支的实现和测试，确认是否都已交付、行为是否一致。

### 步骤 2：分类

把发现按「四类发现」归为 A / B / C / D 类。

### 步骤 3：汇总 + 裁决

```
## /doc-update 发现清单（共 N 条）

### A. doc-stale（X 条）
- README.md:42 引用 `oldFunc()` → 已改名为 `newFunc()`（internal/order/export.go:15）
  → 改 README
- 项目根没有 ARCHITECTURE.md → 按模板起草 N 行（草稿附后）
  → 新建 ARCHITECTURE.md

### B. prd-stale（X 条，仅收尾模式）
- prd/2026-10-08.order-export/01-csv.md:20 约束「最多导出 1 万行」→ 实现为 5 万行（internal/order/export.go:88）
  → 需裁决：改 PRD / 转 /revise 改代码

### C. code-violation（X 条）
- AGENTS.md「禁止泛型」→ internal/util/map.go:12 定义了泛型函数
  → 需裁决：转 /revise 改代码 / 改项目约束 / 跳过

### D. agents-conflict（X 条）
- AGENTS.md 第 8 行与第 15 行对同一件事要求相反
  → 需裁决：保留哪条
```

```
B / C / D 类   → 逐条 AskUserQuestion（两种模式相同）
A 类，全仓模式 → 一次 AskUserQuestion，请用户选「全部批准 / 逐条裁决 / 取消」
A 类，收尾模式 → 直接进入步骤 4
```

未获批准的条目不得改动。

### 步骤 4：落盘

1. 改根文档：按「核心原则」里的「最小影响」改；改动处新写的文字用这份文档原文的语言。
2. 改本分支 PRD（B 类选「改 PRD」）：只改不一致的约束、验收或用例，应保证约束与验收仍一一对应。
3. 改 AGENTS.md 或 DESIGN.md（C 类选「改项目约束或 DESIGN.md」、D 类裁决结果）：AGENTS.md 只动「项目约束」节的相关条目；DESIGN.md 只动不一致的那一项。
4. C / B 类选「改代码」：不改实现，产出挂单交给 `/revise`：

   ```
   - <涉及文件:行号>
     期望行为：<项目约束或 PRD 要求什么>
     不符点：<代码实际怎样>
     建议测试切入：<从哪个测试入口先写 Red>
   ```

5. 不得改：已合并的 PRD、plan 正文、测试、代码、commit 历史。

每改一处应先回显一行 `✏️ <文件>: <一句话变更>`，便于用户中途叫停。

### 步骤 5：回归校验

1. 被改过的文档里引用的相对路径真实存在；ARCHITECTURE.md 里写的目录、文件、类型、函数名在代码里都找得到。
2. 被改过的本分支 PRD 约束与验收仍一一对应。
3. `git diff --stat` 里没有代码文件、没有已合并的 PRD。

```
全部通过     → 进入步骤 6
有一项不通过 → 当场修；修不了列入简报「待用户后续处理」
```

### 步骤 6：完成简报

```
## /doc-update 完成简报
- 模式：<全仓 / 限定范围 $ARGUMENTS / 收尾>
- 发现：A/B/C/D 各 N 条
- 已落盘：根文档 X 处 / 本分支 PRD Y 处 / AGENTS.md Z 处（逐条列出）
- 待用户后续处理：<转 /revise 的挂单 / 未裁决项 / 无>
- 回归校验：✅ 全部通过 / ⚠️ <说明>
```

## ARCHITECTURE.md 模板

项目大纲：有哪些模块、各在哪、怎么协作。单仓库放项目根，多仓库工作区放文档仓库根（与 AGENTS.md 同处）。

```markdown
# ARCHITECTURE.md

> 项目大纲：有哪些模块、各在哪、怎么协作。只写不常变的内容，代码细节以代码为准。由 /doc-update 维护。

## 项目做什么
<两三句：解决什么问题、给谁用>

## 整体设计
<分几层或几块、数据怎么流动；每个关键选择一句话说为什么>

## 模块地图
| 模块 | 职责 | 目录 | 关键文件 / 类型 |
|---|---|---|---|

## 关键流程
### <流程名>
<入口> → <模块：做什么（关键函数名）> → <模块：做什么> → <结果>

## 数据表
字段以 `<migration 目录或 DDL 文件>` 为准。
| 表 | 用途 | 关键关系 |
|---|---|---|

## API
参数以 `<路由定义文件>` 为准。
| 路径前缀 | 所属模块 | 用途 |
|---|---|---|

## 公共机制
- <鉴权 / 日志 / 错误处理 / 配置等跨模块机制：在哪、怎么接入>
```

写作规矩：

- 只写不常变的：模块、目录、流程经过哪些模块、表和 API 分组；不得写函数内部逻辑、字段、参数、配置值。原因：细节一变就要改的文档很快会过时。
- 目录、文件、类型、函数用反引号写名字，不得写超链接。
- 项目没有的节整节省略（如没有数据库就不写「数据表」）。
- `必须` / `禁止` 类规则不得写进 ARCHITECTURE.md，应写进 AGENTS.md「项目约束」。
- 整份超过 300 行时应先检查是否写进了细节。
- 多仓库工作区：模块地图应加「仓库」列，关键流程跨仓库时应写明经过哪个仓库。
