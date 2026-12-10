# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-rewrite-agents | done | 2026-12-10 |
| 02 | 02-guard-tests | pending | — |
## 当前
准备执行 `02-guard-tests.md`。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 01-rewrite-agents 实现重试第 1 次：plan 漏列 tests/section-fence-guard.test.sh:180 场景 17 的旧写法锚点（PRD 02 约束 1 已要求改），补进 plan 后派 Test Agent 改锚点 → 结果：section-fence-guard 通过 18/0
- 01-rewrite-agents 自修第 1 轮：Review 指出 prototype-designer.md:156 合并后把旧版"草稿「无障碍」一节的例外表"写成了"DESIGN.md「无障碍」一节"，丢了"草稿"这个对象（impl-defect）；补断言 + 改回"草稿" → 结果：复查合规 4/4，prototype-agent-rules 158/0
## 无关发现（发现一条记一条）
- plugins/bb-spec-workflow/agents/script-runner.md「指令」第 4 步：每次调用最多等 10 分钟，正好等于 Bash 前台超时上限 600000 毫秒，「后台进程」里同类等待写的是 9 分钟；不处理可能被 Bash 先掐断；估计 10 分钟
- plugins/bb-spec-workflow/agents/test-engineer.md：inputs 有 `new_tech_table`，正文没有 `{new_tech_table}` 占位符，却要求按「新增技术」表判断；不处理时子代理可能拿不到这张表；估计 10 分钟（未验证：要看 exec 派工时怎么传）
- plugins/bb-spec-workflow/agents/prd-reviewer.md：description 写"问题必经 /revise 修复"，正文没有对应条文；不处理时只是说明和正文不一致；估计 5 分钟
- plugins/bb-spec-workflow/agents/pre-reviewer.md「指令」第 4 步："两样都找不到 = 未实现"没覆盖"有测试、没有实现"；不处理时这种情况判定不明；估计 10 分钟
