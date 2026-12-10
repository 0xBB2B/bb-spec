---
name: 04-readers-architecture
description: ARCHITECTURE.md 模板加「技术栈和算法」一节并由 doc-update 核对；pre-reviewer、quiz 读 PRD 时单独处理 TECH.md
---
# 读 PRD 的地方认得 TECH.md + ARCHITECTURE 现状一节

## 目标
ARCHITECTURE.md 有一节写项目现在在用的技术和算法名字，/doc-update 按 TECH.md 追平它；pre-reviewer、quiz 把 TECH.md 当技术决策读，pre-reviewer 核对新技术都在 TECH.md 里定下过。

## 业务规则（来源：PRD 03-tech-record-keep 约束 6、8）
- ARCHITECTURE.md 模板新增「技术栈和算法」一节，列语言、数据库、中间件、主要库、关键算法，只写名字，不写版本号、字段、参数、配置值；项目没有的类别不写。
- /doc-update：本分支 TECH.md 新定的技术或算法没写进这一节、或这一节仍写着已不用的，记为 A 类（文档过期）并追平。
- 收尾模式核对本分支 PRD 时，TECH.md 不按约束和验收核对，只用来核对「技术栈和算法」一节。
- pre-reviewer 读 PRD 目录时 TECH.md 是技术决策、不是子文档；本分支 diff 在依赖文件和配置文件里引入的新技术（判定按 version-policy），都应在 {prd_dirs} 下某个 TECH.md 里定下，不在的记为违规，file:line 指向依赖文件里那一行；{prd_dirs} 为空时跳过这一项。
- quiz 读 PRD 时 TECH.md 存在也读，它记的是技术决策，不是子需求。
- 条文式写法。

## 涉及文件
- `plugins/bb-spec-workflow/skills/doc-update/SKILL.md` 修改
- `plugins/bb-spec-workflow/agents/pre-reviewer.md` 修改
- `plugins/bb-spec-workflow/skills/quiz/references/question-list.md` 修改
- `tests/tech-readers-rules.test.sh` 新建

## 成品定义

### `doc-update/SKILL.md`
1. 「四类发现」表 A 行「含义」列末尾（「关键流程经过的模块变了」之后）追加「；或 ARCHITECTURE.md「技术栈和算法」没写到本分支 TECH.md 新定下的技术或算法，仍写着已不用的」。
2. 步骤 1 第 5 条表格「收尾模式 / 有 ARCHITECTURE.md」格中「或改变了关键流程经过的模块」之后插入「，或本分支 TECH.md 定下了「技术栈和算法」一节没写的技术或算法」。
3. 步骤 1 第 6 条改为：「6. 收尾模式额外：读本分支 PRD 的每条约束与验收，对照本分支的实现和测试，确认是否都已交付、行为是否一致。PRD 目录里的 TECH.md 是技术决策，不按约束和验收核对，只用来核对 ARCHITECTURE.md「技术栈和算法」一节。」
4. 「## ARCHITECTURE.md 模板」代码块中，「## 整体设计」一节之后、「## 模块地图」之前插入：
```markdown
## 技术栈和算法
- 语言：<名字>
- 数据库：<名字>
- 中间件：<名字>
- 主要库：<名字>
- 关键算法：<名字：一句话说用在哪>
```
5. 模板下「写作规矩」列表末尾追加一条：「- 「技术栈和算法」只写名字，不写版本号、字段、参数、配置值；项目没有的类别不写。为什么选它写在对应需求的 TECH.md 里，不写在这里。」

### `agents/pre-reviewer.md`
1. 指令第 2 条末尾追加「；目录里的 TECH.md 是技术决策，不是子文档，不按第 4 条逐条找实现」。
2. 指令第 5 条之后插入新的一条（原第 6 条顺延为第 7 条）：
```markdown
6. **核对新技术**：本分支 diff 在依赖文件和配置文件（如 `go.mod`、`package.json`、`Dockerfile`、`compose.yaml`、`.github/workflows/*`）里引入的新技术（判定按 version-policy：项目里原来没有的外部东西），都应在 {prd_dirs} 下某个 TECH.md 里定下；不在的 → 违规，`file:line` 指向依赖文件里那一行。{prd_dirs} 为空时跳过这一项
```
3. 原第 6 条（顺延后第 7 条）「规范来源**仅限** {agents_md}「项目约束」节与 {prd_dirs}、…」保持原文，不改。

### `quiz/references/question-list.md`
- 第一次运行第 1 步 PRD 一条中「读 OVERVIEW 和全部子文档。」改为「读 OVERVIEW 和全部子文档；目录里有 TECH.md 时也读，它记的是技术决策，不是子需求。」

## 函数清单
### 规程文件（Markdown，无函数）
| 位置 | 职责 |
|---|---|
| 上列 3 个文件 | 照成品逐处替换或插入 |

## 协作关系
TECH.md 格式由 01 的模板定义；doc-update 由 /exec 收尾 `--tail` 调用。

## 验证方式
- 测试入口：`bash tests/tech-readers-rules.test.sh`（新建，has/lacks 写法同 `tests/new-tech-workflow.test.sh`）、`bash tests/clause-style.test.sh`、`bash tests/quiz-rules.test.sh`、`bash tests/quiz-docs.test.sh`
- 测试输入：上列规程文件
- 预期结果：
- [ ] doc-update 含 `## 技术栈和算法`、`- 关键算法：<名字：一句话说用在哪>`、`「技术栈和算法」只写名字，不写版本号、字段、参数、配置值`、`没写到本分支 TECH.md 新定下的技术或算法`、`PRD 目录里的 TECH.md 是技术决策，不按约束和验收核对`；`## 技术栈和算法` 在模板的 `## 整体设计` 之后、`## 模块地图` 之前
- [ ] pre-reviewer 含 `**核对新技术**`、`都应在 {prd_dirs} 下某个 TECH.md 里定下`、`目录里的 TECH.md 是技术决策，不是子文档`
- [ ] question-list 含 `目录里有 TECH.md 时也读，它记的是技术决策，不是子需求。`
- [ ] 本 plan 改过的规程文件超出 `tests/skill-size.test.sh` 的字节上限时，把该文件的上限改为改后实测字节向上取到整百（项目惯例，见已合并 PRD 2026-12-08.slim-constraint-skills），其他上限不动；`bash tests/skill-size.test.sh`、`bash tests/prd-body-steps-guard.test.sh` 通过
- [ ] 全部 tests 通过
