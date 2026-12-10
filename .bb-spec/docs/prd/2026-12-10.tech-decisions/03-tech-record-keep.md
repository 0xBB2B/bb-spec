---
name: 03-tech-record-keep
description: 执行中、修正中新定的技术决策和确认过的字段都进 TECH.md；ARCHITECTURE.md 写现状；回查规矩与说明文档跟上
date: 2026-12-10
---

# 技术决策留档

## 用户故事
### P0：作为使用 bb-spec 的开发者，我想要需求做完后仍能查到当时定下的技术、算法和每个表字段，以及是谁定的，以便回查和比对

**用例（主路径）**
- 场景：图书借阅系统的 /exec 全部跑完，进入收尾。
- 操作：/exec 收尾。
- 预期：删 plan 目录之前，plan「成品定义」里属于技术变更的代码块（`borrow_record` 的建表语句、`GET /books` 的接口定义、`fine.daily_cents` 配置）原文搬进 TECH.md 的「数据结构」一节，每项标决策人；随后 plan 目录被删除；ARCHITECTURE.md「技术栈和算法」一节列出 Go、PostgreSQL、Redis 和"逾期罚金：按天累计封顶"这几个名字；这些改动进同一个收尾 commit。

**用例（边界 / 异常）**
- 场景：/exec 中途 impl-engineer 上报要用 TECH.md 以外的库，用户同意。预期：该库按 /prd「技术方案讨论」的格式写进本分支 TECH.md，决策人按选择判定，再重派这一步。
- 场景：功能分支上用 /revise 修 bug，需要给 `borrow_record` 加一个索引。预期：/revise 按 /plan 的逐字段简报和弹窗请用户确认，确认后更新本分支 TECH.md「数据结构」里该表的内容并标出这次改了什么。
- 场景：PRD 已合并后有人问"借阅表为什么有 due_at 字段、是谁定的"。预期：按 AGENTS.md 查询规矩从 commit 的 `Requirement:` 找到 PRD 目录，读 TECH.md 得到答案。

## 约束
1. /exec 收尾删除 plan 目录之前，把各 plan「成品定义」里属于技术变更（表、接口、数据格式、配置）的代码块原文搬进本主题 PRD 的 TECH.md「数据结构」一节，按类别分组；每项标决策人：用户在 /plan 弹窗里直接通过的是「用户采纳 AI 建议」，经用户在「需要修改」里改过的是「用户指定」。TECH.md 不存在时新建。成品定义里不属于技术变更的内容（如规程文本）不搬。
2. 搬进 TECH.md 的改动和 plan 目录的删除放进同一个收尾 commit。
3. /exec 中途经用户同意引入的表外新技术，写进本分支 TECH.md（格式同 /prd「技术方案讨论」写入 TECH.md 的格式），不写进 plan。
4. /revise 在本分支修改表、接口、数据格式、配置时，按 /plan 的逐字段简报和弹窗请用户确认，确认后同步更新本分支 TECH.md「数据结构」里对应内容，决策人按约束 1 判定；/revise 要用 TECH.md 以外的技术或算法时，按 /prd「技术方案讨论」的格式请用户选定并写进本分支 TECH.md。
5. 已合并 PRD 的 TECH.md 不改；在已合并功能上改技术决策时按现有规矩走 /prd，新 PRD 的 TECH.md 里写明取代了哪个 PRD 目录的哪条决策。
6. ARCHITECTURE.md 模板新增「技术栈和算法」一节，列出项目现在在用的语言、数据库、中间件、主要库和关键算法，只写名字，不写字段、参数、配置值。/doc-update 把它纳入核对：本分支 TECH.md 新定的技术或算法没写进这一节、或这一节仍写着已不用的，记为文档过期（A 类）并追平。
7. AGENTS.md 查询规矩模板的"查为什么"和"查为什么没做"两条，在读 PRD「决策记录」之外，加上读该 PRD 目录的 TECH.md（存在时）。
8. 读本分支 PRD 的子代理和 skill（plan、pre-reviewer、quiz、doc-update 收尾核对）把 TECH.md 当作技术决策，不当作带约束和验收的子需求文档；pre-reviewer 额外核对：本分支 diff 引入的新技术都在 TECH.md 里定下过。
9. 本仓库说明文档跟上新流程：五份 README 里描述"PRD 只写需求 / 新技术在 plan 前审批 / plan 执行完删除"的段落、`site/` 主页流水线文案、插件 `plugin.json` 和 `marketplace.json` 的描述，改成新流程的说法；五份 README 同一次改动里一起改。
10. GLOSSARY 新增术语「技术决策」「TECH.md」，修改「技术变更」「新技术清单」的定义，使之与新流程一致。

## 验收
- [ ] 1：exec SKILL.md 收尾步骤在删除 plan 目录之前有"搬成品定义进 TECH.md「数据结构」"一步，写明搬哪些、不搬哪些、决策人怎么判定、TECH.md 不存在时新建。
- [ ] 2：exec 收尾 commit 的文件范围包含 TECH.md。
- [ ] 3：exec 新技术守卫在用户同意后写进 TECH.md。
- [ ] 4：revise 规程写明改四类技术变更时的逐字段确认和 TECH.md 更新，以及用 TECH.md 以外技术或算法时的处理。
- [ ] 5：prd 的 TECH.md 模板有"取代了哪条旧决策"的写法；规程写明已合并的 TECH.md 不改。
- [ ] 6：doc-update 的 ARCHITECTURE.md 模板有「技术栈和算法」一节和"只写名字"的写作规矩；A 类判定含这一节和 TECH.md 不一致的情形。
- [ ] 7：prd templates 里 AGENTS.md 查询规矩第 3、4 条含读 TECH.md；本仓库 AGENTS.md 该节随之更新。
- [ ] 8：plan、pre-reviewer、quiz、doc-update 中读 PRD 子文档的写法对 TECH.md 有单独说明；pre-reviewer 有新技术是否在 TECH.md 里的核对。
- [ ] 9：五份 README、`site/`、`plugin.json`、`marketplace.json` 的流程描述与新流程一致，五份 README 章节结构测试通过。
- [ ] 10：GLOSSARY 有「技术决策」「TECH.md」两条，「技术变更」「新技术清单」定义已更新。

## 验证路径
1. 读 `plugins/bb-spec-workflow/skills/exec/SKILL.md` 收尾步骤 → 搬 TECH.md 在删 plan 之前，提交范围含 TECH.md。
2. 读 revise、doc-update、pre-reviewer、quiz 相关规程 → 各自对 TECH.md 的处理与约束 4、6、8 一致。
3. 在 README 五份和 `site/` 里搜旧说法 → 没有残留；`bash tests/readme-structure.test.sh` 通过。
4. 运行 `tests/` 下全部测试 → 全部通过。
