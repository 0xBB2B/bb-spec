---
name: 03-exec-revise-tech-record
description: exec 以 TECH.md 为新技术边界、中途批准写进 TECH.md、收尾搬成品定义；revise 逐字段确认并更新 TECH.md；子代理与 version-policy 跟上
---
# 执行与修正时的技术决策留档

## 目标
/exec、/revise 中新定的技术决策和确认过的字段都进本分支 TECH.md；新技术的边界从 plan「新增技术」表换成 TECH.md。

## 业务规则（来源：PRD 03-tech-record-keep 约束 1–5，02 约束 3）
- /exec 收尾删 plan 目录之前，把各 plan「成品定义」里上一行写着「决策人：…」的代码块（即技术变更：表、接口、数据格式、配置）原文搬进本次 PRD 的 TECH.md「数据结构」一节，按类别分组，标题写「### [<类别>] <名字> — <决策人>」；TECH.md 不存在时按 TECH.md 模板新建；没有「决策人：」行的内容（如规程文本）不搬。搬入和 plan 删除进同一个收尾 commit。
- /exec 中途经用户同意的表外新技术写进本分支 TECH.md「技术选型」，不写进 plan；决策人：Claude 提议、用户同意 → 用户采纳 AI 建议；用户点名替换的 → 用户指定。
- /revise 修复要新增或修改表、接口、数据格式、配置时，先按 /plan 步骤 8 的逐字段简报和弹窗请用户确认，确认前不改这些文件；确认后：plan 还在执行中 → 改 plan 成品定义和它上面的「决策人：」行；plan 已删除 → 直接更新 TECH.md「数据结构」对应项并在该项下加一行「<YYYY-MM-DD> /revise 改了：<改了什么>」；本分支没有 PRD → 写进 commit 正文「决策」段。用户直接通过 → 用户采纳 AI 建议，按意见改过 → 用户指定。
- /revise 要用 TECH.md 以外的技术或算法时，按 `prd/references/tech-discussion.md`「从别的流程调用」请用户选定，写进本分支 TECH.md；本分支没有 PRD 时写进 commit 正文「决策」段。
- revise 改本分支 PRD 时，「决策记录」新增的每条标决策人。
- 子代理收到的新技术边界叫「新技术表」：主对话从 TECH.md 摘出定下的新技术（名称和七项说明），加上本次中途批准的。
- version-policy：引入新技术的前提是用户选了"同意"、或在 /prd「技术方案讨论」弹窗里选中了它、或它已在本分支 PRD 的 TECH.md 里定下。
- 已合并的 TECH.md 不改。
- 条文式写法：只用"应""不得"表必须和禁止，不加粗、不用"一律""务必""绝对"。

## 涉及文件
- `plugins/bb-spec-workflow/skills/exec/SKILL.md` 修改
- `plugins/bb-spec-workflow/agents/impl-engineer.md`、`plugins/bb-spec-workflow/agents/test-engineer.md` 修改
- `plugins/bb-spec-core/skills/version-policy/SKILL.md` 修改
- `plugins/bb-spec-workflow/skills/revise/SKILL.md`、`plugins/bb-spec-workflow/skills/revise/references/fix-by-type.md` 修改
- `tests/tech-record-rules.test.sh` 新建；`tests/new-tech-workflow.test.sh`、`tests/new-tech-policy.test.sh`、`tests/skill-size.test.sh`（第 150–151 行把「新增技术表」换成「新技术表」）修改

## 成品定义

### `exec/SKILL.md` 逐处替换
1. 用词「- **表外新技术**：本主题全部 plan「新增技术」表合起来之外的新技术，…」改为「- **表外新技术**：本分支 PRD 的 TECH.md 里定下的新技术之外的新技术，按 `version-policy` 判定（`golang.org/x/*` 这类官方扩展库、代码里直接引用的间接依赖算）。」其后插入一行「- **新技术表**：主对话从本分支 TECH.md 摘出的定下的新技术（名称和七项说明），派工时传给 Test、Impl。」
2. 隔离矩阵行「| 新增技术表（plan「新增技术」区，如有） | ✅ | ✅ | ❌ |」改为「| 新技术表（TECH.md 里定下的新技术，如有） | ✅ | ✅ | ❌ |」。
3. 新技术守卫代码块中「最终"同意"         → 先补进对应 plan 的「新增技术」表，再重派这一步」改为「最终"同意"         → 先写进本分支 TECH.md「技术选型」（决策人：Claude 提议的为「用户采纳 AI 建议」，用户点名替换的为「用户指定」），再重派这一步」。
4. 2a、2b 派工说明中的「新增技术表（如有）」均改为「新技术表（如有）」。
5. 步骤 3 中「否则 → 逐个路径 git add：实现 + 测试 + PROGRESS.md + 本步骤补过「新增技术」表的 plan 文件」改为「否则 → 逐个路径 git add：实现 + 测试 + PROGRESS.md + 本步骤写过的 TECH.md」。
6. 收尾 ④ 原文「④ 先读出 PROGRESS.md「重试与自修」「无关发现」两区，再 `git rm -r` 删除本主题 plan 目录」改为「④ 先把各 plan「成品定义」里上一行写着「决策人：…」的代码块原文搬进本次 PRD 的 TECH.md「数据结构」一节（按类别分组，标题写「### [<类别>] <名字> — <决策人>」；TECH.md 不存在就按 /prd 的 TECH.md 模板新建；没有「决策人：」行的内容不搬），再读出 PROGRESS.md「重试与自修」「无关发现」两区，再 `git rm -r` 删除本主题 plan 目录」，该句其余部分不动；⑤ 中「把 doc-update 改动与 plan 删除做一次本地 commit」改为「把 doc-update 改动、TECH.md 与 plan 删除做一次本地 commit」。

### `impl-engineer.md`
- description 中「引入新技术限 plan「新增技术」表内」改为「引入新技术限派工给的新技术表（取自 TECH.md）内」。
- 输入行「函数清单 + 文件路径 + 协作关系 + 成品定义（如有）+ 新增技术表（如有）」改为「… + 新技术表（TECH.md 里定下的新技术，如有）」。
- 第 8 条开头「只能引入「新增技术」表里的新技术」改为「只能引入派工给的「新技术表」里的新技术」，其余不动（保留「没有这张表就一项都不能引入」）。

### `test-engineer.md`
- 输入行「new_tech_table        # plan「新增技术」表（如有）」改为「new_tech_table        # 新技术表：TECH.md 里定下的新技术（如有）」。
- 第 6 条开头「只能引入「新增技术」表里的新技术」改为「只能引入派工给的「新技术表」里的新技术」，其余不动。

### `version-policy/SKILL.md`
- 用词「- **「新增技术」表**：经用户批准的实施计划里列出本次可引入的新技术的那张表。」改为「- **TECH.md**：bb-spec 需求目录里记录技术决策的文件，其中定下的新技术都经用户选定。」
- 「### 批准方式」一节末尾（「- ❌ 未经批准直接引入新技术，再事后告知」之前）插入一段：「在 bb-spec 的 /prd「技术方案讨论」里，新技术候选带七项说明列出，用户在弹窗里选中它就是同意引入，不另弹本节的窗。」
- 「### 已批准的清单」首句改为「引入新技术的前提：用户已选"同意"，或在 /prd「技术方案讨论」的弹窗里选中了它，或它已在本分支 PRD 的 TECH.md 里定下。」；代码块第一行改为「已在本分支 PRD 的 TECH.md 里定下的项 → 已批准，执行时直接引入（版本仍按「查最新版本」查最新）」。

### `revise/references/fix-by-type.md`
- 用词「- **新增技术表**：用户在本次 revise 里批准的新技术清单，派工时以「新增技术」表传给子代理。」改为「- **新技术表**：本分支 TECH.md 里定下的新技术，加上用户在本次 revise 里批准的，派工时传给子代理。」
- 隔离表、3a、3b 中的「新增技术表（如有）」「新增技术表（本次批准的，如有）」全部改为「新技术表（如有）」。
- 「新技术：」一段整段替换为：
```markdown
新技术：修复要用项目里原来没有的新技术（判定和清单格式按 `version-policy` skill）时，先停下按新技术清单列出、弹窗请用户批准，同意前不改依赖文件和配置文件。批准的项写进本分支 PRD 的 TECH.md「技术选型」（Claude 提议的决策人为「用户采纳 AI 建议」，用户点名替换的为「用户指定」）；本分支没有 PRD 时写进 commit 正文「决策」段。派 test-engineer、impl-engineer 时把新技术表一起传过去；子代理在「方案问题」里上报要用表外新技术时，同样先列清单弹窗，不进归因。

算法：修复要换一种算法（换做法会让同样输入得出不同结果，或耗时、存储换一个量级），而新做法不在 TECH.md 里时，按 `${CLAUDE_PLUGIN_ROOT}/skills/prd/references/tech-discussion.md`「从别的流程调用」请用户选定，写进本分支 TECH.md；本分支没有 PRD 时写进 commit 正文「决策」段。

技术变更：修复要新增或修改表、接口、数据格式、配置时，先按 /plan 步骤 8 的逐字段简报和弹窗请用户确认，确认前不改这些文件。确认后按下表记录，用户直接通过的决策人为「用户采纳 AI 建议」，按意见改过的为「用户指定」：

| 情形 | 记到哪 |
|---|---|
| plan 还在执行中 | 改 plan「成品定义」和它上一行的「决策人：」，收尾时由 /exec 搬进 TECH.md |
| plan 已删除、本分支有 PRD | 更新本分支 TECH.md「数据结构」对应项，在该项下加一行「<YYYY-MM-DD> /revise 改了：<改了什么>」 |
| 本分支没有 PRD | 写进 commit 正文「决策」段 |
```

### `revise/SKILL.md`
- 核心原则「决策应落盘」代码块第一行「改了本分支 PRD       → 记进它的「决策记录」」改为「改了本分支 PRD       → 记进它的「决策记录」，每条标决策人「用户指定」或「用户采纳 AI 建议」」。

## 函数清单
### 规程文件（Markdown，无函数）
| 位置 | 职责 |
|---|---|
| 上列 7 个文件 | 照成品逐处替换 |

## 协作关系
exec 收尾读 02 在 plan 成品定义上方写的「决策人：」行；exec、revise 引用 01 的 `tech-discussion.md` 与 TECH.md 模板。

## 验证方式
- 测试入口：`bash tests/tech-record-rules.test.sh`（新建，has/lacks 写法同 `tests/new-tech-workflow.test.sh`）、`bash tests/new-tech-workflow.test.sh`、`bash tests/new-tech-policy.test.sh`、`bash tests/skill-size.test.sh`、`bash tests/exec-retry-limit.test.sh`、`bash tests/fix-scope-rules.test.sh`、`bash tests/clause-style.test.sh`
- 测试输入：上列规程文件
- 预期结果：
- [ ] exec 含 `本分支 PRD 的 TECH.md 里定下的新技术之外的新技术`、`| 新技术表（TECH.md 里定下的新技术，如有） | ✅ | ✅ | ❌ |`、`先写进本分支 TECH.md「技术选型」`、`本步骤写过的 TECH.md`、`上一行写着「决策人：…」的代码块原文搬进本次 PRD 的 TECH.md「数据结构」一节`、`把 doc-update 改动、TECH.md 与 plan 删除做一次本地 commit`；仍含 `先读出 PROGRESS.md「重试与自修」「无关发现」两区，再 \`git rm -r\` 删除本主题 plan 目录`；搬 TECH.md 的句子在 `git rm -r` 之前
- [ ] plugins 下（排除 GLOSSARY、PRD）不含 `「新增技术」`、`新增技术表`
- [ ] impl-engineer、test-engineer 含 `「新技术表」`、`没有这张表就一项都不能引入`
- [ ] version-policy 含 `- **TECH.md**：`、`用户在弹窗里选中它就是同意引入，不另弹本节的窗`、`已在本分支 PRD 的 TECH.md 里定下的项 → 已批准`；仍含 `上面 N 项新技术，你同意引入吗？`
- [ ] fix-by-type 含 `新技术表（如有）`、`批准的项写进本分支 PRD 的 TECH.md「技术选型」`、`先按 /plan 步骤 8 的逐字段简报和弹窗请用户确认，确认前不改这些文件`、`/revise 改了：<改了什么>`、`tech-discussion.md`；revise/SKILL.md 含 `记进它的「决策记录」，每条标决策人`
- [ ] 本 plan 改过的规程文件超出 `tests/skill-size.test.sh` 的字节上限时，把该文件的上限改为改后实测字节向上取到整百（项目惯例，见已合并 PRD 2026-12-08.slim-constraint-skills），其他上限不动；`bash tests/skill-size.test.sh`、`bash tests/prd-body-steps-guard.test.sh` 通过
- [ ] 全部 tests 通过
