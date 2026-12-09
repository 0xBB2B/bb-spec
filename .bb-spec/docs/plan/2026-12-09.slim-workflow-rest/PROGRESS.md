# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-apply-rewrite | done | 2026-12-09 |
| 02 | 02-guard-tests | pending | — |
## 当前
准备执行 `02-guard-tests.md`。
## 阻塞
（无）
## 重试与自修（每次记一条）
（无）
## 无关发现（发现一条记一条）
- plugins/bb-spec-workflow/skills/git-clone/SKILL.md 第 1 步：一句说"不论 URL 有几个都问一次模式"，一句说"只有 1 个 URL 时只展示单 repo 选项"，只给一个选项还要问，前后不顺（旧版就有，改写照原样保留）
- plugins/bb-spec-workflow/skills/test-api：上游哪些状态让下游 skipped，三处说法不一（SKILL.md 依赖拓扑写 fail / skipped；runner 代码是 !== "pass"、含 error；api-testcase-format 写 fail / error / 被跳过）
- plugins/bb-spec-workflow/skills/test-api：resetTime 在 api-testcase-format 写 teardown 里要带，test-only-endpoints 写"默认带"，完整示例的 teardown 里却没有
- plugins/bb-spec-workflow/skills/test-api/references/api-testcase-format.md：依赖成环写"编译阶段"检测，别处都写"渲染阶段"
- plugins/bb-spec-workflow/skills/prototype/SKILL.md:20：「用词」里"应 = 必须做……"放在最后一行，其他 7 个文件都放在第一行，格式不统一
