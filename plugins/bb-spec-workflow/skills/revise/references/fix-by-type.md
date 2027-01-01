> 用在 /revise 步骤 3：三个子代理各自的可见信息，以及按类型修复。

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- **一起修的位置**：步骤 2「同根因位置」表里处理为「一起修」的位置，和用户报的那一处是同一个问题。
- **新技术表**：本分支 TECH.md 里定下的新技术，加上用户在本次 revise 里批准的，派工时传给子代理。

## Agent 隔离规则

修复阶段复用 exec 的三 Agent 隔离，信息边界不变：

| Agent | 可见 | 不可见 |
|---|---|---|
| Test Agent | 期望行为 + 验证预期 + 项目测试惯例 + 新技术表（如有） | 函数清单、实现路径、现有实现代码 |
| Impl Agent | 函数清单 + 文件路径 + 成品定义（如有）+ 新技术表（如有）+ 测试文件 + 项目约束 + DESIGN.md（改动界面代码且有时） | PRD 原文 |
| Review Agent | 期望行为 + 验证预期 + AGENTS.md 项目级约束（如有）+ 所有变更文件 + DESIGN.md（改动界面代码且有时） | 不修改任何文件 |

派发：涉及代码修改的修复路径（下方「轻量修复判断」通过的除外）应通过 `Agent` 工具派 `bb-spec-workflow:test-engineer` → `bb-spec-workflow:impl-engineer` → `bb-spec-workflow:prd-reviewer` 三个 subagent 串行完成，主 agent 不得直接动手写测试或实现代码。主 agent 只做：拆分输入、按隔离矩阵传 prompt、验证每步产物、衔接下一步。项目会播放声音时，在每个 prompt 里写明。

多 repo 派发节律（修复涉及 ≥ 2 个 repo 时）：以「单 repo 的 PRD/code/test 链路」为最小派发单元，按 repo 顺序逐个走完整 Test→Impl→Review 循环，不得把多 repo 路径塞进一个 subagent。全部完成后才进入步骤 4 回归验证。

新技术：修复要用 TECH.md 以外的技术（判定按 `version-policy` skill）时，按 `${CLAUDE_PLUGIN_ROOT}/skills/prd/references/tech-discussion.md`「从别的流程调用」请用户选定，选定前不改依赖文件和配置文件；选定的写进本分支 TECH.md「技术选型」，本分支没有 PRD 时写进 commit 正文「决策」段。派 test-engineer、impl-engineer 时把新技术表一起传过去；子代理在「方案问题」里上报要用表外新技术时，同样按它请用户选定，不进归因。

算法：修复要换一种算法（换做法会让同样输入得出不同结果，或耗时、存储换一个量级），而新做法不在 TECH.md 里时，按 `${CLAUDE_PLUGIN_ROOT}/skills/prd/references/tech-discussion.md`「从别的流程调用」请用户选定，写进本分支 TECH.md；本分支没有 PRD 时写进 commit 正文「决策」段。

技术变更：修复要新增或修改表、接口、数据格式、配置时，先按 /plan 步骤 8 的逐字段简报和弹窗请用户确认，确认前不改这些文件。确认后按下表记录，用户直接通过的决策人为「用户采纳 AI 建议」，按意见改过的为「用户指定」：

| 情形 | 记到哪 |
|---|---|
| plan 还在执行中 | 改 plan「成品定义」和它上一行的「决策人：」，收尾时由 /exec 搬进 TECH.md |
| plan 已删除、本分支有 PRD | 更新本分支 TECH.md「数据结构」对应项（TECH.md 不存在就按 /prd 的 TECH.md 模板新建，没有对应项就新加一项），在该项下加一行「<YYYY-MM-DD> /revise 改了：<改了什么>」 |
| 本分支没有 PRD | 写进 commit 正文「决策」段 |

同根因位置一起修：一起修的位置和用户报的那一处同一轮修完。

- Test Agent 的输入逐个位置写出受影响的行为和入口场景（不传 `文件:行号`，它看不到实现路径），每个位置至少一个先失败的用例。
- Impl Agent 的函数清单覆盖全部位置；Review Agent 逐个位置给结论。
- 全部改动进同一次本地 commit（多仓库时每个仓库各一次）。

```
Impl Agent 在报告「表外同根因位置」里上报了位置
    → 主 agent 读代码核实，成立的补进步骤 2 的表，为它们再派一轮 Test → Impl → Review，在本轮修完
走轻量修复、主 agent 自己改时发现表外位置
    → 同样读代码核实后补进表里一起修，由主 agent 逐个位置核对
    → 合计超出轻量修复条件的改走三 Agent 流程
```

## 处理 Review 结果

有 ❌ 的在本轮修完再复查。

每条问题下的「同类位置」逐个读代码核实：

```
成立   → 补进步骤 2 的「同根因位置」表，同一轮修完（给 test-engineer 传受影响的行为和入口场景，不传 `文件:行号`）
不成立 → 也补进步骤 2 的表，处理写「不用修」；写进完成简报「同根因位置」一行的「不用修」，带位置和理由
```

每条测试缺口（⚠️「实现合规但测试未覆盖」和「遗漏」一节的条目，以及 `/git-push` 分支自查传来的「测试缺口」）都在本轮补上：派 test-engineer 补测试 → 跑相关测试文件 → 把这几条交 prd-reviewer 复查。

```
补出来的测试直接通过 → 算补完
失败 → 说明实现有问题，按 impl-defect 改实现直到通过
写不出能自动跑的测试（如要依赖真实的外部服务，或要搭的环境超出本次改动范围）
    → 停下说明卡在哪，AskUserQuestion 问「这 N 条测试缺口当轮补不了，怎么办？」，选项依次是"不补"（说明：简报里记下没补和原因）、"换个办法补"（说明：你告诉我用什么办法测）
    → 用户选"不补"的，在完成简报「待解决」写明哪一条、补不了的原因、用户在哪天定的；除此之外「待解决」里不留测试缺口
```

## 轻量修复判断

同时满足全部条件时，可向用户提议跳过 3-Agent 隔离直接修：归因为 impl-defect + 改动 ≤ 1 个文件 ≤ 10 行（用户报的那一处和全部「一起修」位置合计）+ 修复逻辑显而易见（拼写错误、off-by-one、条件取反）+ 不引入新技术。不满足时不得提议跳过，直接走标准流程。

提议话术：`"这个修复只改 <文件>，约 <N> 行，是否跳过 3-Agent 隔离直接修？"`

```
同意 → 主 agent 直接 TDD 修复（仍先补失败测试再改实现），跳过 Agent 派发
       修代码前应调用 `Skill code-constraints` 加载代码纪律约束并遵守
       项目会播放声音时再加载 `Skill silent-testing`，照它静音
拒绝或未回应 → 走标准流程
```

## 按类型修复

#### 3a. prd-defect

只处理本分支 PRD；已合并 PRD 的 prd-defect 已在步骤 2 转 `/prd`。

1. 编辑本分支 PRD 修正约束 / 验收 / 用例，保持约束与验收一一对应，并在「决策记录」记一条：改了什么、为什么、否掉了哪些做法。
2. 检查 plan 影响：有进行中的 plan 用到这条约束 → 原地修正其业务规则 / 验证方式，`done` 的步骤改回 `pending`；没有 → 跳过。
3. TDD 修复实现（三 Agent 派发）：
   - 派 `bb-spec-workflow:test-engineer`，prompt 传「期望行为 + 验证预期 + 新技术表（如有）+ 项目测试惯例」→ 主 agent 验证 Red
   - 派 `bb-spec-workflow:impl-engineer`，prompt 传「函数清单 + 文件路径 + 成品定义（如有）+ 测试文件路径 + 新技术表（如有）+ 项目约束 + DESIGN.md 路径（改动界面代码且项目有 DESIGN.md 时）」→ 主 agent 验证 Green
   - 派 `bb-spec-workflow:prd-reviewer`，prompt 传「期望行为 + 验证预期 + AGENTS.md 项目级约束（如有）+ 所有变更文件路径 + DESIGN.md 路径（同上，要求报告里写「DESIGN.md 对照」）」→ 主 agent 处理 review 结果

#### 3b. impl-defect（三 Agent 派发）

1. 派 `bb-spec-workflow:test-engineer`，prompt 传「被违反的期望行为 + 验证预期 + 新技术表（如有）+ 项目测试惯例」→ 主 agent 验证测试能暴露 bug（Red）
2. 派 `bb-spec-workflow:impl-engineer`、`bb-spec-workflow:prd-reviewer`，prompt 和验证同 3a 第 3 步

#### 3c. requirement-change

只处理本分支 PRD；PRD 已合并或没有 PRD 时已在步骤 2 转 `/prd`。

1. 确认新行为：与用户对话明确新的期望行为（一次 2-3 个关键问题）；超出 SKILL.md 步骤 1「流程归属判定」的范围 → 退出转 `/prd`。
2. 改本分支 PRD：同步改约束 / 验收 / 用例，并在「决策记录」记一条：新行为是什么、为什么改、否掉了哪些做法。
3. 级联修复：按 3a 步骤 2-3 执行。
