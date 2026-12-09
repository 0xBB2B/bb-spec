# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-apply-rewrite | done | 2026-12-09 |
| 02 | 02-guard-tests | done | 2026-12-09 |
## 当前
全部完成，进入收尾。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 01-apply-rewrite 归因改 PRD（用户 2026-12-09 选"先 rebase，并入本批"）：Review 发现 main 新合进 #350，草稿缺 #350 的 git-push 规则；rebase 后把 #350 并进草稿、gh-account.md 作第 26 个文件，PRD 01/02、OVERVIEW 和 plan 同步改。结果：#350 已并入，复审通过；复审又发现 main 合进 #351（quiz），同样 rebase 并入；第三次复审 5/5 合规，通过
- 02-guard-tests 自修第 1 轮：Review 报 clause-style 的「用词」完整性检查只认 `## ` 结束（同类：skill-size 查 exec 处）、shared-paragraph 有没人读的变量、clause-style 头注释写死文件数；已改 4 处，破坏验证通过。结果：复审 4/4 合规，补上 skill-size 查 exec 时跳过代码块，通过
## 无关发现（发现一条记一条）
- `plugins/bb-spec-workflow/skills/revise/references/fix-by-type.md` 隔离规则表写 Impl 能看「成品定义」、派工清单没给；派工给 Test、Impl 传「新增技术表」，表里没列 — 规则互相矛盾，派工的子代理可能漏传或多传；约 15 分钟；改它会改变规则，不在本次写法改写范围
- `plugins/bb-spec-workflow/skills/quiz/references/question-list.md` 字段表写 `deviation.reason` 三种之一，`asking.md` 列了 4 种偏差去向 — 偏差理由可能写不进字段；约 10 分钟
- `plugins/bb-spec-workflow/skills/doc-update/SKILL.md` 步骤 5 写"列入简报「待处理」"，完成简报模板那一栏叫「待用户后续处理」— 名字对不上；约 5 分钟
- `tests/section-fence-guard.test.sh` 在 02 的一次全量循环里失败过一次，没留下输出；之后单跑 3 次、全量两轮都通过 — 偶发失败会让 /git-push 的全量测试误停；约 20 分钟；未验证，验证方法：循环跑 50 次统计失败率并抓输出
