---
name: 01-rewrite-exec-and-tests
description: 按成品定义重写 exec/SKILL.md，跟着改写逐字检查它的测试，产出规则对照表
---
# 重写 exec/SKILL.md 及其测试

## 目标
`exec/SKILL.md` 换成成品定义里的新版（20,928 字节），检查它的测试全部改成检查新版文字并全部通过，产出规则对照表供用户核对。

## 业务规则（来源：PRD 01-rewrite-exec、02-rewrite-tests）
1. `plugins/bb-spec-workflow/skills/exec/SKILL.md` 总字节数（含 frontmatter）不超过 21,000。
2. 不新增文件；`plugins/` 下除 `exec/SKILL.md` 外的文件都不改。内容只能删减改写，不能搬去别的文件。
3. 旧版每条规则（一条 = 一个"什么情况 → 做什么 / 不做什么"）在新版都能找到，意思不变。
4. 旧版里有两个以上出路的判断，在新版里写在代码块或表格里。
5. 每条规则的"为什么"最多一句话。
6. 旧版所有代码块（worktree 定位的两行 bash、完成简报模板、无关发现清单模板、PROGRESS.md 初始化模板）在新版逐字保留。
7. frontmatter 的 `name`、`argument-hint`、`allowed-tools` 三行不变。
8. description 里"触发："和"跳过："后列的每一项在新版 description 里逐字保留。
9. 旧版出现的每个 `bb-spec-workflow:` 子代理名、`.sh` 脚本名、`.md` 文件名、`Requirement:` 标记格式在新版逐字保留。
10. 新版有「用词」一节：定义执行组、本 plan 测试、表外新技术、细节文件目录，说明"应 = 必须做、不得 = 禁止做、可 = 允许做"；「用词」之外的正文不出现"必须""禁止""禁 "。
11. 新版不用条款编号互相引用（"§""依第 N 条"），引用别处只写小节名。
12. 弹窗问题、选项文字、完成简报和清单模板是用户看得到的输出，逐字不变。
13. 测试：旧版测试检查过的每条 exec 规则，改写后至少一条断言检查它；"某句话不许出现"的断言保留，范围不变；检查 exec 以外文件的断言不改；本 plan 改到的测试文件总字节数不超过改写前。
14. 规则对照表放 `.bb-spec/.cache/slim-exec-skill/rule-map.md`，每行四列：旧版原文、旧版行号、新版行号、断言位置（旧版有断言的写新断言的 `测试文件:行号`，没有写"—"）；旧版每个非空、非代码块的段落至少出现在一行的"旧版行号"里；旧版有两个以上出路的规则在第一列前标「分支」。用户验收前不删。

决策理由：上限 21,000 是按新写法实际改写后量出来的（20,928 字节），到一半要删规则或改用户看到的文字，会改变行为。

## 涉及文件
- `plugins/bb-spec-workflow/skills/exec/SKILL.md` — 修改（整份替换为成品定义）
- `tests/skill-size.test.sh` — 修改（加 exec 上限一项）
- `tests/background-cleanup-rules.test.sh`、`tests/design-doc-rules.test.sh`、`tests/exec-retry-limit.test.sh`、`tests/fix-scope-rules.test.sh`、`tests/investigation-rules.test.sh`、`tests/new-tech-workflow.test.sh`、`tests/push-branch-rules.test.sh`、`tests/report-limit-rules.test.sh`、`tests/script-runner-rules.test.sh`、`tests/section-fence-guard.test.sh`、`tests/ui-preview-rules.test.sh` — 修改（只改检查 exec 的断言）
- `.bb-spec/.cache/slim-exec-skill/rule-map.md` — 新建（不进 git）

## 成品定义
`plugins/bb-spec-workflow/skills/exec/SKILL.md` 的完整新内容，原样落盘，一个字节都不改（外层五个反引号不属于文件内容）：

`````markdown
---
name: exec
description: 三 Agent 隔离执行 plan：Test→Impl→Review 串行、互不可见，互不依赖的 plan 并行；进度存 PROGRESS.md 可断点续接；完成后自动 /doc-update 收尾并删除 plan 目录；commit 带 `Requirement: <PRD 目录名>`，不自动 push。触发：/exec、开始实施 plan、继续执行 plan、从断点继续、按 plan 把代码做出来。跳过：还没 /plan 产出实施计划、纯调研/方案讨论、要改已合并的行为（需求变了 →/prd，bug →/revise）。
argument-hint: <YYYY-MM-DD.主题>[/<plan名>]
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)
---

# Exec 计划执行

## 用词

- **执行组**（简称组）：一次并行推进的若干 plan，编法见步骤 1。
- **本 plan 测试**：本 plan 的测试文件，加上修复时新加或改过用例的测试文件。
- **表外新技术**：本主题全部 plan「新增技术」表合起来之外的新技术，按 `version-policy` 判定（`golang.org/x/*` 这类官方扩展库、代码里直接引用的间接依赖都算）。
- **细节文件目录**：`${CACHE_DIR}/reports/`，派工时交给子代理放细节。
- 应 = 必须做；不得 = 禁止做；可 = 允许做。

## 硬约束

1. 应一组结束（含阻塞项）再进下一组：下一组可能依赖本组产出。组内每个 plan 应严格按 Test → Impl → Review。
2. 三个 Agent 只得看隔离矩阵给它的输入，Review 不得修改文件；prompt 应自包含。
3. PROGRESS.md 是唯一进度事实源，每步完成应立即更新。
4. 只做 plan 函数清单里的事，额外需求走 `/prd`；不得自行引入表外新技术。
5. 验证失败不得标 done；阻塞应记录并告知用户，不得静默跳过。
6. 本地 commit 后不得自动 push；在 main 分支上不得自动 commit。
7. 应遵守已激活 skill 的约束（如 golang-testing、golang-constraints）。输出中文。

## Agent 与派工

| Agent | subagent_type | 做什么 |
|---|---|---|
| Test | `bb-spec-workflow:test-engineer` | 只读 PRD 约束写测试 |
| Impl | `bb-spec-workflow:impl-engineer` | 只看测试写实现 |
| Review | `bb-spec-workflow:prd-reviewer` | 对照 PRD 约束与验收检查产出 |
| 调查 | `bb-spec-workflow:code-investigator` | 替主窗口搜索和翻读代码，交回带 `文件:行号` 的结论 |
| 脚本 | `bb-spec-workflow:script-runner` | 启动并等完会自己结束的脚本，交回几行结论和输出文件路径 |

**跑脚本**（测试、构建、类型检查、审查）：

```
预计 2 分钟内跑完     → 主窗口前台 Bash 直接跑
超过 2 分钟或拿不准   → 派 script-runner，给命令、工作目录、要摘取的内容、细节文件目录
常驻服务（dev server、watch、tail -f） → 主窗口自己后台启动
```

主窗口不得循环等待脚本结束：等子代理时做不依赖结果的事，没有就结束回合，报告交回后继续。

**调查交给子代理**：

```
不知道答案在哪个文件，或预计要读 3 个以上源码文件
    → 派 bb-spec-workflow:code-investigator，给要回答的问题、已知线索（功能名、相关 PRD 目录、报错文字）、项目根路径、细节文件目录
已知文件和大概位置 → 主窗口自己读那一段（定点读）
```

- 主窗口只读：PRD、plan、AGENTS.md 等文档；`git diff`（验收子代理改动）；定点读。
- 调查子代理交回的带 `文件:行号` 的结论算读过代码。要据此写进 PRD 或改代码时，应先按行号定点读核对；不一致以代码为准，重新调查这一点。

**信息隔离矩阵**：

| 输入 | Test | Impl | Review |
|---|---|---|---|
| PRD 约束（plan「业务规则」区） | ✅ | ❌ | ✅ |
| 行为预期（plan「验证方式」区） | ✅ | ❌ | ✅ |
| 函数清单 + 文件路径 | ❌ | ✅ | ❌ |
| 成品定义（plan「成品定义」区，如有） | ❌ | ✅ | ❌ |
| 新增技术表（plan「新增技术」区，如有） | ✅ | ✅ | ❌ |
| 协作关系 | ❌ | ✅ | ❌ |
| 项目约束（语言/框架/架构） | ✅ | ✅ | ❌ |
| 项目级约束（项目根 `AGENTS.md`「项目约束」节，如有） | ✅ | ✅ | ✅ |
| 设计规范（项目根 `DESIGN.md`，改动界面代码时，如有） | ❌ | ✅ | ✅ |
| 项目测试惯例 | ✅ | ❌ | ❌ |
| Test Agent 写的测试文件 | — | ✅ | ✅ |
| Impl Agent 写的代码 | — | — | ✅ |

DESIGN.md 只在本 plan 改动界面代码（页面、组件、样式，或命令行输出的颜色和格式）且项目有 DESIGN.md 时传；Impl 应按它写，Review 应在报告里写「DESIGN.md 对照」。

**子代理报告**：超过上限照常使用，不退回重写；缺的细节只读细节文件里需要的那一段。

## 工作流

### 步骤 0：定位现场、读配置、解析参数

主仓库目录通常停在 main，功能分支常在 `~/.bb-spec/worktrees/` 下；直接用 cwd 会从 main 读 plan、往 main 写代码。读任何文件前先跑：

```bash
git branch --show-current
git worktree list --porcelain
```

```
在 linked worktree 或非 main/master 分支 → cwd 即现场
主仓库在 main/master →
    候选 = 非 main 分支的 worktree 中，plan 目录（`${CLAUDE_PLUGIN_ROOT}/scripts/bbspec-paths.sh <worktree 路径>` 的 docs_dir 下 plan/）
           有未全完成的 PROGRESS.md、且未登记在根 plan/INDEX.md 的主题（指定了主题时须匹配）
    恰一个 → 即现场，之后所有读写、测试、commit 都在它里面
    多个   → AskUserQuestion 让用户选
    没有   → 按 git-workflow 先开分支；不得把产出落在 main 工作区
```

在现场运行 `${CLAUDE_PLUGIN_ROOT}/scripts/bbspec-paths.sh`：`${DOCS_DIR}` = `docs_dir`，`${CACHE_DIR}` = `cache_dir`。多仓库工作区：PRD / plan 的 git 命令在 `docs_repo` 执行、路径相对文档仓库根，测试、`git log -L`、代码 commit 在各代码仓库执行。

进行中的主题 = `${DOCS_DIR}/plan/` 下 `PROGRESS.md` 含非 `done` 行的主题目录。根 `plan/INDEX.md`、它登记的主题、全部 `done` 的主题是旧版本遗留：不执行，提示用户可 `git rm -r` 清掉。

| 调用方式 | 行为 |
|---|---|
| `/exec` | 自动选主题 → 从第一个非 `done` 步骤起依次执行到最后 |
| `/exec <YYYY-MM-DD>.<主题>` | 指定主题 → 从第一个非 `done` 步骤起依次执行到最后 |
| `/exec <YYYY-MM-DD>.<主题>/<plan名>` | 指定主题 + 单个 plan，只执行该 plan |

```
无参数时
    没有进行中的主题 → 告知"没有待执行的 plan，新需求请先运行 `/prd`"并结束
    一个 → 自动选
    多个 → 让用户选
```

### 步骤 1：确定范围、编组

读 `PROGRESS.md`，不存在按末尾模板初始化。续接时每个 plan 已用的实现重试次数和自修轮数从「重试与自修」区接着数；只记了开头、没补结果的行也算一次。

```
指定单个 plan → 只跑它，不动其他状态
否则 → 展示进度（已完成 N/M 步），从第一个非 `done` 起全部执行，按下面编组

依据主题 INDEX.md 的 `## <阶段>` 和 `[依赖: <name>]`
多个 plan 可同组 ⇔ 同时满足：
    互不依赖：不在彼此依赖链上，且各自依赖的 plan 都已 done
    目录不重叠：「函数清单」路径在不同目录   # 同目录即同编译单元，一个的半成品会让别的编译失败
能编组的并行，否则逐个
```

### 步骤 2：执行当前组

读组内每个 plan，按矩阵拆三份输入；扫已有测试提取惯例（框架、目录、命名）。组内各 plan 各自走 2a → 2b → 2c，并发推进。

测试只跑本 plan 测试（如 `go test ./internal/xxx`、`vitest run tests/xxx.test.ts`），派工不得要求跑全量：全量可能十几分钟，且同组别的 plan 可能还在 Red。plan 之间互相改坏留给收尾的全量测试发现。

每次 2a、2b 的子代理返回后，应先做**新技术守卫**：

```
查 ① 本步骤对依赖和配置文件（如 go.mod、package.json、Dockerfile、compose.yaml、.github/workflows/*）的 diff
   ② 子代理「方案问题」里要用的技术
发现表外新技术 →
    这一步不算完成，不进「归因」
    撤回本步骤引入的表外项：依赖和配置条目，以及本 plan 文件里引用它们的代码（同组其他 plan 的改动不动）
    按 version-policy 的新技术清单格式列出，弹窗请用户批准，按其「批准方式」处理：
        最终"同意"         → 先补进对应 plan 的「新增技术」表，再重派这一步
        不要任何新技术     → 令子代理改用标准库或项目已在用的技术重跑；做不到标 blocked 上报
```

**2a. Test — Red**：派 test-engineer，传「业务规则」+「验证方式」+ 新增技术表（如有）+ 项目测试惯例。

```
编译通过 + 断言失败 → ✅ 进 2b
编译失败           → 主 Agent 修 import/类型后重跑
意外全 PASS        → 行为已存在就跳过；测试写错就修正
报「方案问题」（约束矛盾、无法写成可判定测试） → 带证据进「归因」
```

**2b. Impl — Green**：派 impl-engineer，传「函数清单 + 文件路径 + 协作关系 + 成品定义（如有）+ 新增技术表（如有）」+ 测试文件路径。

```
全部通过 → 审视简洁性（有无 plan 未要求的抽象/防御/功能）
    过度设计 → 反馈简化后重跑
    否则     → ✅ 进 2c
有失败 → 反馈错误给 Impl Agent 重试，每个 plan 最多 2 次（重试前后都记进「重试与自修」区）
    第 2 次重试后仍失败 → 报告用户
报「方案问题」（按函数清单或成品定义无法让测试通过，附证据）
    要用表外新技术 → 已由新技术守卫处理
    其余 → 不重试，进「归因」
```

**2c. Review — 合规**：派 prd-reviewer，传「业务规则」+「验证方式」+ AGENTS.md 项目级约束（如有）+ 所有变更文件路径。

```
全 ✅                   → 步骤 3
只有测试缺口、没有 ❌    → 「测试缺口当轮补」，不进归因
有 ❌ 或 ⚠️             → 「归因」；不是设计判断的自行解决，不打断用户
```

**归因**：对照 PRD → plan → 实现 → 测试，定根因为 prd-defect（本次 PRD 或 plan 写错、写漏、矛盾）、impl-defect（PRD 对、实现不符）或 requirement-change（用户实际要的和 PRD 不同）。

```
impl-defect 且根因确凿（不触碰 PRD）→ 自修，不打断用户
    每个 plan 最多 2 轮；每轮 = 补测试(Red) → 改实现(Green) → 重新 Review（前后都记进「重试与自修」区，计入简报）
    重新 Review 的 ❌ 不论是否同一条都计入这 2 轮；第 2 轮后仍不过 → 标 blocked 上报
prd-defect / requirement-change / 归因存疑或证据不足 → 设计判断，应停下
    展示归因 + 证据，AskUserQuestion：改代码（保持 PRD）/ 改本次 PRD（认可新的行为）/ 暂停（标 blocked）
    改 PRD 即改需求，只得由用户决定
    小改（只改已有约束、验收、用例、决策记录）→ 就地改本次 PRD；用到它的 plan：pending 直接改，done 改回 pending 重走
    大改（增删子需求、改目标或非目标）→ 暂停，回 /prd 重新对齐，用户弹窗确认后重新生成剩下的 plan
```

**同类位置**（Review 每条问题下列的）：主 Agent 应逐个读代码核实。

```
成立   → 和问题同一轮修完，不用另请批准；每个位置至少补一个用例（给 Test Agent 传受影响的行为和入口场景，不传 `文件:行号`）
不成立 → 在简报「同类位置」写明位置和理由
在同组其他 plan 的目录里 → 等那个 plan 做完再修；它 blocked 则记为本 plan 的阻塞项
```

**测试缺口当轮补**：Review 报的每条测试缺口（⚠️「实现合规但测试未覆盖」和「遗漏」一节）应在这次 Review 之后补：派 Test Agent 补测试 → 跑本 plan 测试 → 交 Review Agent 复查。

```
补的测试直接通过 → 补完
失败 → 按 impl-defect 改实现，占 1 轮自修
写不出能自动跑的测试（要真实外部服务，或环境超出本次范围）
    → 说明卡在哪，AskUserQuestion「这 N 条测试缺口当轮补不了，怎么办？」，选项依次是"不补"（说明：简报里记下没补和原因）、"换个办法补"（说明：你告诉我用什么办法测）
    → 选"不补"：简报「待解决」写哪一条、原因、用户哪天定的；此外「待解决」不得留测试缺口
```

同类位置和测试缺口随当轮自修一起做，不另算轮次；2 轮后复查仍有 ❌ 按上面标 blocked。修复后的回归只跑本 plan 测试 + PRD 合规检查。

### 步骤 3：持久化与 commit

验证通过后应立即按「PROGRESS.md 规范」更新，再本地 commit：

```
当前分支是 main        → 跳过自动 commit，提示按 git-workflow 先建分支
blocked / 未通过的步骤 → 不 commit
否则 → 逐个路径 git add：实现 + 测试 + PROGRESS.md + 本步骤补过「新增技术」表的 plan 文件
```

- 不得 `git add .` / `git add -A`：工作区里有同组其他 plan 的半成品。
- 多仓库：实现与测试在各自代码仓库提交，`PROGRESS.md` 在文档仓库提交，每个 commit 都带标记。
- message 跟仓库历史风格（先 `git log --oneline -10`），不硬编码类型前缀，末尾单独一行 `Requirement: <本次 PRD 目录名>`。

### 步骤 4：循环或收尾

```
单个 plan 模式
    是本主题最后一个未完成的 plan → 按「全部完成」收尾，只在第 ⑦ 步弹窗
    否则 → 输出简报，按「无关发现」弹窗，停
还有后续组 → 本组整组结束后回步骤 2
全部完成   → ①~⑦
```

① 全量测试确认无回归（按「跑脚本」分流） ② 界面对比（见下） ③ 调用 `Skill bb-spec-workflow:doc-update`，参数 `--tail`（让本次 PRD 与 README、AGENTS.md 等文档追平交付，其他 PRD 不碰） ④ 先读出 PROGRESS.md「重试与自修」「无关发现」两区，再 `git rm -r` 删除本主题 plan 目录（多仓库在文档仓库执行；plan 复述了 PRD，历史靠 git），再删本次的细节文件 ⑤ 把 doc-update 改动与 plan 删除做一次本地 commit（守卫同步骤 3）⑥ 输出完成简报 ⑦ 按下方「收尾时的常驻服务」和「无关发现」弹窗，两个问题都要问时放进同一次 AskUserQuestion

**界面对比**：`${CACHE_DIR}/ui-preview/<本次 PRD 目录名>.html` 存在时，调用 `Skill bb-spec-workflow:prototype`，参数 `--compare <预览页路径>`：

| 返回结果 | 处理 |
|---|---|
| 全部一致 | 删掉预览页和本次截图 |
| 有不一致 | 逐条写进简报（预览 → 实际），保留预览页和截图；修不修由用户定，要修走 `/revise` |
| 实际界面跑不起来（缺服务、缺账号等） | 简报写清卡在哪，保留预览页，请用户自己对比 |

**遇阻塞**：当前步骤标 `blocked`，「阻塞」区记原因，告知用户等指示。组内单个 plan 阻塞不中断整组，其余照常跑完并 commit，阻塞项汇总进简报。

**完成简报格式**（单个 plan 模式和全部完成均用）：

```
## Exec 完成简报
- 主题：<YYYY-MM-DD.主题>
- 执行范围：<全部 N 步 / 单步 plan-name>
- 执行方式：<逐个串行 / 并行组：<组内 plan 列表>>
- 完成情况：成功 N 步 / 跳过 M 步 / 阻塞 K 步
- 变更文件：实现<路径> / 测试<路径>
- 测试结果：✅ 全部通过（N 个测试） / ❌ 失败列表
- Review 结论：✅ 全部合规 / ⚠️ 经用户同意改了本次 PRD 的条目
- 同类位置：<核实成立并已修 N 处 / 不成立 M 处（位置 + 理由）/ 无>
- 重试与自修：<每个 plan 实现重试 N 次 / 自修 M 轮（各轮结果）/ 无>
- 待解决：<阻塞项、用户选了"不补"的测试缺口（哪一条 + 原因 + 用户哪天定的）/ 无>
- 文档同步：<doc-update 收尾改了哪些文档 / 无>
- 界面对比：<✅ 与预览一致 / ⚠️ 不一致项（预览 → 实际），附预览页与截图路径 / 没跑起来，卡在 X / 无预览>
- 无关发现：<见下方清单 / 无>
- 下一步：<如"运行 /git-push 开 PR" / "继续执行剩余步骤" / 前端主题："**运行 `/test-webview` 跑一遍网页交互验收**" / "无">
```

## 收尾时的常驻服务

范围：本次 `/exec` 运行期间主窗口后台启动、仍在运行的常驻服务。运行 `/exec` 之前就开着的不列、不停；只在全部完成收尾时处理，单个 plan 完成或阻塞停下时不处理（后面可能还要用）。

```
没有 → 第 ⑦ 步不加这个问题
有 → 简报后逐个编号列出（启动命令、端口（不知道写"端口不明"）、启动目录）
     第 ⑦ 步问「本次开的 N 个常驻服务还在运行，要留下哪些？」，选项依次是"全部停掉"（说明：停掉后不再占用端口和内存，标推荐）、"全部留下"（说明：留着接着试用）
     「其他」里填编号（如 `1,3`）→ 只留这几个，其余停掉
     和「无关发现」的问题放进同一次 AskUserQuestion；「无关发现」不弹窗时只问这一个
```

- 停服务：用 TaskStop，只停主窗口自己启动的。知道端口的，先 `command -v lsof` 确认有 lsof，再跑 `lsof -nP -iTCP:<端口> -sTCP:LISTEN`：

  ```
  无输出 → 算停掉
  有输出 → 端口还在监听
  没有 lsof → 记为「没法确认端口」
  ```

- 弹窗后补发「常驻服务」一段：停掉了哪些（启动命令），留下了哪些（启动命令和端口），停了但端口还在监听或没法确认端口的（启动命令和端口）。

## 无关发现

定义：执行中发现、和本需求根因不同的问题（含无关的安全、鲁棒、性能问题），来源包括主 Agent 读代码所见、子代理和 Review 报告的「无关发现」小节。同根因位置和「同类位置」不算，它们当轮修完。

- **发现时只记不改**：主 Agent 和子代理都不得动手。应记位置（`文件:行号`）、一句话问题、不处理的后果、估计用时；推测标"未验证"并写怎么验证；同时追加到 PROGRESS.md「无关发现」区。
- **收尾时**在简报后输出清单：

  ````
  ## 无关发现
  **能在当前分支修的**
  | # | 位置 | 问题 | 不处理的后果 | 估计用时 |
  |---|---|---|---|---|
  | 1 | <文件:行号> | <一句话> | <一句话> | <如 10 分钟> |

  **要另开需求的**
  - <文件:行号> <一句话问题> — <为什么要另开需求>
  ````

  ```
  修代码错误、清过期内容、改不准的文档 → 能在当前分支修
  新增功能或改已有行为 → 要另开需求
  ```

```
「能在当前分支修的」为空 → 不弹窗；两段都空时简报写「无关发现：无」
否则 → AskUserQuestion「上面 N 条无关发现，处理哪些？」，选项依次是"全部处理"（说明：在当前分支修完，进同一个 PR）、"都不处理"（说明：留在简报的待解决里）
       「其他」里填编号（如 `1,3`）→ 只取这几条；本会话里已经问过的条目不再问
选中的 → 一次全部交 `Skill bb-spec-workflow:revise`（注明 /exec 收尾调用），在当前分支修完并本地 commit，不新开分支
         revise 交回新的无关发现或常驻服务清单 → 这一轮修完再问一次，只问新的
没选中的、要另开需求的 → 弹窗后补进简报「待解决」，逐条带位置；要另开需求的标明要走 `/prd`
```

## PROGRESS.md 规范

**初始化**（步骤 1）：

```markdown
# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | <name-from-index> | pending | — |
| 02 | <name-from-index> | pending | — |
## 当前
准备执行 `01-<name>.md`。
## 阻塞
（无）
## 重试与自修（每次记一条）
（无）
## 无关发现（发现一条记一条）
（无）
```

**更新**：

- 步骤完成时只改三处：状态行（`done` + 完成时间）、"当前"区（更新为下一步骤）、"阻塞"区（清除已解决的），不重写整个文件。组内某个 plan 完成就单独更新它的状态行；"当前"区列出组内每个 plan 的阶段。
- 「无关发现」「重试与自修」两区随发生随记。每次实现重试、每轮自修开始前在「重试与自修」区追加一行（plan 名 + 第几次重试或第几轮自修），结束后在这一行补上结果；已记的行不删，步骤完成时不清；收尾删 plan 目录前读出，写进简报「重试与自修」一行。
`````

## 函数清单
### plugins/bb-spec-workflow/skills/exec/SKILL.md
| 函数名 | 职责 |
|---|---|
| （整份文档） | 按成品定义原样替换 |

### .bb-spec/.cache/slim-exec-skill/rule-map.md
| 函数名 | 职责 |
|---|---|
| （对照表） | 按业务规则 14 从旧版 `git show main:plugins/bb-spec-workflow/skills/exec/SKILL.md` 逐段拆规则，填新版行号和断言位置 |

## 协作关系
测试文件（Test Agent 已改好）读 `exec/SKILL.md` 判定；对照表在 SKILL.md 落盘、测试全绿后填写，断言位置取自 Test Agent 改好的测试文件。不依赖外部服务。

## 验证方式
本 plan 的产物是给模型读的文档，"行为"就是文档里写了什么，所以测试的预期文字取自定稿文本。主 Agent 派 Test Agent 时，除「业务规则」「验证方式」外，把成品定义整段作为"预期文档"一起传入，测试断言用的短语逐字从中摘取（理由：不给定稿，测试只能猜新文字）。

- 测试入口：`for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done`，以及单跑上面列出的 12 个测试文件。
- 测试输入：仓库里的 `plugins/bb-spec-workflow/skills/exec/SKILL.md`。
- 预期结果：
  - 文件是旧版（main 上的版本）时，改过的断言失败（Red）。
  - 文件是预期文档时，全部测试通过。
- [ ] 旧版断言在新版找不到原句时，改成预期文档里表达同一规则的句子；新版把规则移到别的小节时（如 DESIGN.md 传法从 2b、2c 移到「信息隔离矩阵」下方一段），改断言的取段范围。
- [ ] 旧版断言检查"exec 和 revise / git-push 用同一句话"的循环，exec 的文字不同了就把 exec 拆出循环单独断言，revise、git-push 的断言不动。
- [ ] `section-fence-guard` 往 exec 里插代码块的锚点行，改成新版仍存在的行（如 `**信息隔离矩阵**`）。
- [ ] `skill-size.test.sh` 新增：`exec/SKILL.md` 超过 21,000 字节时失败并打印实际字节数。
- [ ] `exec-retry-limit` 里检查旧上限句子（"最多 1 次""一次自修"）不许出现在 `plugins/`、`tests/` 的断言保留。
- [ ] 改动的测试文件总字节数 ≤ 改写前（`git diff --stat main -- tests/` 对应文件 `wc -c` 求和比较）。
- [ ] 破坏性验证：往新版 exec 末尾追加文字超过 21,000 字节 → `skill-size` 失败；删掉"每个 plan 最多 2 轮" → `exec-retry-limit` 失败；把"最多 1 次"写回 exec → `exec-retry-limit` 失败。
