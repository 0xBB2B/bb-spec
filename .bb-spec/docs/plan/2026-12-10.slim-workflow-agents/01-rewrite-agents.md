---
name: 01-rewrite-agents
description: 8 个子代理说明换成定稿草稿，跟着改写检查旧文字的断言
---
# 落盘 8 份定稿草稿并改写断言

## 目标
`plugins/bb-spec-workflow/agents/` 下 8 个子代理说明换成条文式定稿，检查它们旧文字的测试断言改查新文字，全部测试通过。

## 业务规则（来源：PRD 01-rewrite-agents、02-rewrite-tests）
- plugins/ 下只改这 8 个文件，不删除任何文件：code-investigator.md、impl-engineer.md、prd-reviewer.md、pre-reviewer.md、prototype-designer.md、script-runner.md、test-engineer.md、webview-test-runner.md。
- 删除清单为空（用户 2026-12-10 选"不实测，全部保留"），对照表里「保留」的每条规则新版都找得到、意思相同。
- 每个文件不超过字节上限：code-investigator 4,500；impl-engineer 7,600；prd-reviewer 9,400；pre-reviewer 7,700；prototype-designer 31,500；script-runner 5,000；test-engineer 7,000；webview-test-runner 9,800。
- frontmatter 整段、报告模板代码块、子代理名、脚本路径、命令、`{reports_dir}` 这类占位符、被别处按名字引用的小节名逐字保留。
- 每个文件在标题和角色说明之后有 `## 用词`，第一行"应 = 必须做；不得 = 禁止做；可 = 允许做。"；正文不用"必须""禁止""禁"、`**`、"一律""务必""绝对""任何情况下"，不用条款编号互相引用。
- code-investigator、impl-engineer、prd-reviewer、pre-reviewer、test-engineer、webview-test-runner 的「## 后台进程」逐字相同。
- 断言改写：旧断言是整句的，新断言不丢条件、对象、范围、结果；旧断言限定小节的，新断言仍限定对应小节；检查这 8 个文件以外的断言不改。

## 涉及文件
- plugins/bb-spec-workflow/agents/ 下 8 个文件（修改）
- tests/design-doc-rules.test.sh（修改）
- tests/fix-scope-rules.test.sh（修改）
- tests/prototype-agent-rules.test.sh（修改）
- tests/ui-preview-rules.test.sh（修改）
- tests/section-fence-guard.test.sh（修改：场景 17 的锚点）

## 成品定义
8 份新版文件的成品是主窗口在 /plan 阶段写好、逐行核对过的定稿草稿，放在 `.bb-spec/.cache/slim-workflow-agents/draft/<子代理名>.md`。落盘时逐个 `cp` 到 `plugins/bb-spec-workflow/agents/<子代理名>.md`，不改一个字。落盘后 sha256 应和下面一致：

```
  30c31a3994969b70c9a4af224c63df08e996ba0ab360e58986d1314a3f639cdc  code-investigator.md
  c74283a9944a7daeb7753d3fefe015cf5251344eb899452dc3971ad8a77e5df8  impl-engineer.md
  9930e44fc91fc317a9ad0f085e88e30c4eb09096bf293c03f5a3af29bf4e0c89  prd-reviewer.md
  5b3a19b562b709ae06342492e59f186e35441f6cb6820c5e19d79dbf5516d7e8  pre-reviewer.md
  90517d8458ee8a270f8e808174b4e5a0bf137086e879f24d714ce0531c8b61a2  prototype-designer.md
  241db5682e77c39fbc324b44e3b82e2502b991be879fd5affa05820a0909702b  script-runner.md
  f083ed5671405b65189c30380bc2f88e52dad3a2e376ba4f154e8a27ee45be9a  test-engineer.md
  ba9b12bfa2030854d587edc134aee368a7e13b237c682f785e5d86171c5f6b96  webview-test-runner.md
```

断言改写（左边是旧断言里的文字，右边是新断言要查的文字，检查范围不变）：

```
tests/design-doc-rules.test.sh:263  line_has 审查员第6条 找行用的文字
  '**DESIGN.md 对照**（设计规范不为空时）' → '6. DESIGN.md 对照（设计规范不为空时）：'（同一行仍查 'file:line' '算作需要修的问题'）
tests/fix-scope-rules.test.sh:122,124  prd-reviewer 整份
  '7. **同类位置**' → '7. 同类位置：'
  '**不修改任何文件、不操作 git**' → '不得修改文件，不得操作 git'
tests/prototype-agent-rules.test.sh:81  和 tests/ui-preview-rules.test.sh:51-52  prototype-designer 整份
  '外壳一律不改' → '外壳不得改'
  '框里禁止放说明或切换控件' → '框里不得放说明或切换控件'
tests/ui-preview-rules.test.sh:176  prototype-designer 整份
  '需要跑项目时，同样先列出完整命令和出处' → '对比时要跑项目，要跑时的完整命令和它的出处（哪个文件、哪一行）'
  并在「## 对比」一节（到下一个 '## ' 标题）里查 '需要跑项目时，按「要等用户答复的事」问过、拿到用户同意的答复才跑'
tests/ui-preview-rules.test.sh:180-182  「## 取证顺序」一节里三步的先后
  '1\. \*\*DESIGN\.md\*\*：' → '1\. DESIGN\.md：'
  '2\. \*\*源码\*\*：' → '2\. 源码：'
  '3\. \*\*问用户要不要跑\*\*：' → '3\. 问用户要不要跑：'
tests/ui-preview-rules.test.sh:186  prototype-designer 整份
  '用户选定风格但不想建 DESIGN.md 时同第 2 条' → '用户答复这次不想建 DESIGN.md（包括选定风格但不想建）→ 删掉「设计规范」一页'
tests/section-fence-guard.test.sh:180  场景 17 往副本里注入嵌套代码块用的锚点
  '1. **DESIGN.md**：' → '1. DESIGN.md：'
  '3. **问用户要不要跑**：' → '3. 问用户要不要跑：'
```

## 函数清单
无新函数，只改断言里的字面文字。

## 协作关系
tests/section-fence-guard.test.sh 会重跑 design-doc-rules、prototype-agent-rules、ui-preview-rules；它的场景 17 用旧写法当注入锚点，要跟着改。

## 验证方式
- 测试入口：`for t in tests/*.sh; do bash "$t" >/dev/null 2>&1 || echo "FAIL $t"; done`
- 测试输入：落盘后的 8 个文件
- 预期结果：
- [ ] 没有任何一行 FAIL
- [ ] 8 个文件的 sha256 和成品定义一致
- [ ] `git diff --stat main -- plugins/` 只列出这 8 个文件
- [ ] 把 prototype-designer 里"外壳不得改"改回"外壳一律不改"，prototype-agent-rules 失败；恢复后通过
