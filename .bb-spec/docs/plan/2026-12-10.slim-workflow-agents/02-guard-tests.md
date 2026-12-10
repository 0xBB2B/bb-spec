---
name: 02-guard-tests
description: 写法检查和大小检查纳入 8 个子代理说明，6 份「后台进程」加逐字一致检查
---
# 守护测试

## 目标
以后有人把这 8 个文件改回旧写法、写超篇幅，或只改了 6 份「后台进程」中的一份，测试会失败。

## 业务规则（来源：PRD 02-rewrite-tests）
- 8 个文件加进 `tests/clause-style.test.sh` 的检查名单，规则和名单里已有的文件相同：有 `## 用词` 和三个情态词说明；正文（去掉 frontmatter、「用词」一节、代码块、行内代码、❌/✅ 行）不出现"必须""禁止""禁"、`**`、"一律""务必""绝对""任何情况下"、§、"依第 N 条""第 N 节"。违规时打印文件名，有行号的打印行号。
- `tests/skill-size.test.sh` 给 8 个文件各加一项上限，超过就失败并打印实际字节数：code-investigator 4,500；impl-engineer 7,600；prd-reviewer 9,400；pre-reviewer 7,700；prototype-designer 31,500；script-runner 5,000；test-engineer 7,000；webview-test-runner 9,800。
- `tests/shared-paragraph.test.sh` 加一项「后台进程」比较：code-investigator、impl-engineer、prd-reviewer、pre-reviewer、test-engineer、webview-test-runner 这 6 个文件的「## 后台进程」一节（从这一行到下一个 `## ` 标题之前）逐字相同；任一份找不到这一节或和其他几份不同，失败并打印段落名和文件名。
- 检查别的文件的断言不改。

## 涉及文件
- tests/clause-style.test.sh（修改：名单加 8 行）
- tests/skill-size.test.sh（修改：LIMITS 加 8 项）
- tests/shared-paragraph.test.sh（修改：加「后台进程」比较；开头注释补上 agents）

## 成品定义
clause-style 名单追加（放在 `test-webview/references/webview-testcase-format.md` 那一行后面）：
```
  plugins/bb-spec-workflow/agents/code-investigator.md
  plugins/bb-spec-workflow/agents/impl-engineer.md
  plugins/bb-spec-workflow/agents/prd-reviewer.md
  plugins/bb-spec-workflow/agents/pre-reviewer.md
  plugins/bb-spec-workflow/agents/prototype-designer.md
  plugins/bb-spec-workflow/agents/script-runner.md
  plugins/bb-spec-workflow/agents/test-engineer.md
  plugins/bb-spec-workflow/agents/webview-test-runner.md
```
skill-size LIMITS 追加：
```
  "bb-spec-workflow/agents/code-investigator.md|4500"
  "bb-spec-workflow/agents/impl-engineer.md|7600"
  "bb-spec-workflow/agents/prd-reviewer.md|9400"
  "bb-spec-workflow/agents/pre-reviewer.md|7700"
  "bb-spec-workflow/agents/prototype-designer.md|31500"
  "bb-spec-workflow/agents/script-runner.md|5000"
  "bb-spec-workflow/agents/test-engineer.md|7000"
  "bb-spec-workflow/agents/webview-test-runner.md|9800"
```

## 函数清单
### tests/shared-paragraph.test.sh
| 函数名 | 职责 |
|---|---|
| `para_agent_bg` | 输出一个子代理说明里代码块外 `## 后台进程` 这一行起、到下一个代码块外 `## ` 标题之前的内容；找不到输出空 |
| `check_agents` | 以 code-investigator 的「后台进程」为基准，逐个比较其余 5 份；基准为空、某份为空或不同时 fail，信息含「后台进程」和文件名 |

## 协作关系
沿用文件里已有的 `pass`、`fail`、`MD_CB_AWK`（tests/lib/md.sh）；在 `check 子代理报告 …` 之后调用 `check_agents`。

## 验证方式
- 测试入口：`bash tests/clause-style.test.sh`、`bash tests/skill-size.test.sh`、`bash tests/shared-paragraph.test.sh`
- 测试输入：plan 01 落盘后的 8 个文件；在副本里做破坏
- 预期结果：
- [ ] 三个测试都通过
- [ ] 在 prototype-designer.md 正文加"禁止"、在 prd-reviewer.md 正文加 `**加粗**`、删掉 script-runner.md 的 `## 用词`：clause-style 每次失败并打印文件名（有行号的打印行号）
- [ ] 往任一文件末尾追加内容超过上限：skill-size 失败并打印字节数
- [ ] 改 test-engineer「后台进程」里一个字、删掉 webview-test-runner 的「## 后台进程」一节：shared-paragraph 每次失败并打印「后台进程」和文件名
