---
name: 02-subagent-process-cleanup
description: 子代理默认用前台方式跑命令，交回报告时自己启动的进程都已结束
---
# 子代理交回报告前结束自己启动的进程

## 目标
所有子代理交回报告时，自己启动的进程都已结束；除原型子代理开服务外，子代理不用后台方式跑命令。

## 业务规则（来源：PRD 02-subagent-process-cleanup）
- 除原型子代理（prototype-designer）外的 7 个子代理，跑命令一律用前台方式：Bash 不用后台参数（`run_in_background`），不用 Monitor。
- 要等超过 10 分钟的脚本：在一次 Bash 调用里启动它、输出写进文件，再用前台 Bash 分段等（每次最多 10 分钟）直到结束——和跑脚本子代理现有做法相同。
- 原型子代理只为出原型或做对比启动常驻服务时可以用后台方式，交回报告前停掉并确认端口不在监听；其他命令同样用前台方式。
- 所有子代理交回报告时，自己启动的进程都已结束；交回前发现还有在运行的，先停掉再交回。
- 决策理由：子代理反正要等结果，后台跑没有好处；不开后台命令就不会漏关。记录里一个测试子代理交报告后，它开的后台等待循环又挂了约 4 小时。

## 涉及文件
- 修改 `plugins/bb-spec-workflow/agents/code-investigator.md`
- 修改 `plugins/bb-spec-workflow/agents/impl-engineer.md`
- 修改 `plugins/bb-spec-workflow/agents/prd-reviewer.md`
- 修改 `plugins/bb-spec-workflow/agents/pre-reviewer.md`
- 修改 `plugins/bb-spec-workflow/agents/script-runner.md`
- 修改 `plugins/bb-spec-workflow/agents/test-engineer.md`
- 修改 `plugins/bb-spec-workflow/agents/webview-test-runner.md`
- 修改 `plugins/bb-spec-workflow/agents/prototype-designer.md`
- 新建 `tests/subagent-process-rules.test.sh`（Test Agent 写）

## 成品定义（规程原文，原样落盘）

**A. 上面前 7 个文件**：各自在 `## 安全基线` 这一行之前插入下面这一节（每个文件内容完全相同）：

```markdown
## 后台进程

- 跑命令一律用前台方式：Bash 不用后台参数（`run_in_background`），不用 Monitor
- 要等超过 10 分钟的脚本：在一次 Bash 调用里启动它，把输出写进文件，再用前台 Bash 分段等，每次最多等 10 分钟，直到它结束
- 交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回

```

**B. `prototype-designer.md`**：在 `## 安全基线` 这一行之前插入：

```markdown
## 后台进程

- 只有为出原型或做对比启动常驻服务时可以用后台方式；其他命令一律用前台方式，不用 Monitor
- 交回报告前停掉自己启动的服务，并确认端口已不在监听
- 交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回

```

## 函数清单
本 plan 只改规程文字，没有函数。测试脚本由 Test Agent 按下面的契约写。

## 协作关系
子代理定义在被派工时整份加载，新节和「安全基线」并列生效。`script-runner.md` 第 3、4 步现有的"一次调用里启动、前台分段等"做法与新节一致，不改。

## 验证方式
- 测试入口：`bash tests/subagent-process-rules.test.sh`（CI 按 `tests/*.sh` 自动跑）；写法沿用 `tests/script-runner-rules.test.sh` 的断言函数与 `tests/lib/md.sh` 的 `md_section`
- 测试输入：`plugins/bb-spec-workflow/agents/*.md`
- 预期结果（全部通过时退出码 0）：
  - [ ] `agents/` 下每个文件都有 `## 后台进程` 一节，且这一节出现在 `## 安全基线` 之前
  - [ ] 每个文件的 `## 后台进程` 节都含 `交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回`
  - [ ] 除 `prototype-designer.md` 外的每个文件，`## 后台进程` 节含 `跑命令一律用前台方式：Bash 不用后台参数（\`run_in_background\`），不用 Monitor` 和 `每次最多等 10 分钟，直到它结束`
  - [ ] `prototype-designer.md` 的 `## 后台进程` 节含 `只有为出原型或做对比启动常驻服务时可以用后台方式` 和 `交回报告前停掉自己启动的服务，并确认端口已不在监听`
  - [ ] 测试按 `agents/*.md` 遍历，新增子代理定义时自动纳入检查
