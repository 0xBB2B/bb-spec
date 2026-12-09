---
name: slim-workflow-rest
description: workflow 插件的 prototype、test-api、test-webview、git-clone 及 references 改成条文式，删实测确认的通用做法
date: 2026-12-09
features: [skill-slimming]
---

# 第 ③ 批：workflow 其余 4 个 skill 改成条文式

## 背景与问题
插件文档精简分 4 批做（用户 2026-12-07 定）：① core、frontend、backend 的 15 个约束 skill（PR #349）；② workflow 的 prd、plan、revise、doc-update、git-push、quiz（PR #353）；③ workflow 其余的 prototype、test-api、test-webview、git-clone；④ workflow 的 agents。exec 已在试点（PR #347）改好。

这一批共 8 个文件、78,363 字节，都还没有「用词」一节，正文是旧写法：加粗、"必须""禁止""一律"这类加重语气，有两个以上出路的判断写成散文。test-api 和 test-webview 最密，旧写法的行分别有 122 行和 50 行。prototype 和 test-webview 各有一段「子代理报告」，两段写法互不相同，也和 exec 的同名段落不同，以后改这条规矩容易漏改。

## 目标
- 8 个文件都改成条文式写法，守 AGENTS.md「项目约束」里定的写法规矩。
- 通用做法经真实项目副本里的删前实测、用户批准删除清单后删掉；其余规则一条不丢。
- prototype、test-webview 的「子代理报告」和 exec 的版本逐字相同，有测试守着。
- 去掉新加的「用词」一节后，8 个文件的正文合计比原来小；每个文件有自己的字节上限。

## 非目标
- 不改 workflow 的 agents，它们在第 ④ 批。
- 不改已经改写过的 skill（exec 和第 ② 批的 6 个）。
- 不改 `scripts/` 下的脚本、`templates/` 下的模板文件、hooks。
- 不删除任何文件，不改已合并的 PRD、CHANGELOG。
- 不做 SessionStart 注入，用户 2026-12-09 定为另开需求。

## 子需求清单
| 序号 | 子需求 | 解决的子问题 | 优先级 |
|---|---|---|---|
| 01 | [改写 8 个 workflow 文件并统一「子代理报告」](01-rewrite-rest-skills.md) | 旧写法和通用做法占篇幅，「子代理报告」几处写法不一 | P0 |
| 02 | [跟着改写测试，并守住「子代理报告」一致](02-rewrite-tests.md) | 测试逐字检查旧文字；新文件和这两处共用段落没有测试守着 | P0 |

## 依赖与交付顺序
01 → 02：测试按 01 定稿的新文字改写。

## 整体验证路径
1. 运行 `for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done` → 没有任何一行 `FAIL`。
2. 对 8 个文件逐个运行 `wc -c` → 每个都不超过 01 约束 2 里的上限。
3. 打开规则对照表：标「删除」的每条都有真实项目副本里的实测记录，并且在用户批准的删除清单里；标「保留」的每条在新版里都找得到，意思相同。
4. 打开 prototype、test-webview 的 SKILL.md → 「子代理报告」和 exec 里的逐字相同。

## 决策记录
- 质疑结论：值得做，是用户 2026-12-07 定的 4 批计划中的第 ③ 批。AGENTS.md 规定还没有「用词」的文件由所属批次整份改写，没有更省事的替代。
- 照第 ② 批删通用做法：用户 2026-12-09 选择，和前两批标准一致。否决了"只改写法、一条不删"：省时省钱，但通用做法留在文件里，和前两批标准不一致。
- 统一「子代理报告」并纳入测试：用户 2026-12-09 选择。exec 的版本（`子代理报告：超过上限照常使用，不退回重写；缺细节只读细节文件里需要的那一段。`）之外的两条规则，这两个 skill 的流程步骤里已经写了：派工时给出细节文件目录（prototype 派工的 `reports_dir`、test-webview 的 `reports_dir`），收尾删掉细节文件（prototype 两处、test-webview 步骤 6）。所以直接换成 exec 版本，不用挪规则。否决了"各自改写法、不统一"：以后改一处容易漏改别处。
- 以下做法沿用第 ② 批（PRD 2026-12-09.slim-workflow-skills），用户 2026-12-09 在调用 /prd 时写明：删前实测在真实项目副本里做、用隔离的 `claude -p`（空配置目录、Sonnet）、每条跑 3 次都守住才算通过；写不成实测任务的流程规则直接保留；示例、模板、弹窗文字、子代理名、description 的触发与跳过项逐字保留；规则对照表逐条核对；每个文件按实测定字节上限；测试断言查整句、不丢条件和范围；「用词」一节到下一个任意级别的标题为止；接受合计字节因「用词」变大，去掉「用词」后正文变小即可。
- 一个 PR 做完（沿用第 ② 批）：「子代理报告」要同时改 prototype、test-webview，拆开会出现一半新文字、一半旧文字。
- 测试断言查整句要特别注意：第 ② 批 ocr 审查抓出 10 处断言在拆句改写后丢了条件或范围，测试变松。这一批改写断言时逐条和 main 上的旧断言对照。
- 在 worktree 开发：用户 2026-12-09 选择，分支 `feat/slim-workflow-rest`。
