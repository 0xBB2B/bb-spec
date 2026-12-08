# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-place-skills | done | 2026-12-08 |
| 02 | 02-rewrite-asserts | pending | — |
## 当前
准备执行 `02-rewrite-asserts.md`。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 01-place-skills 自修第 1 轮：Review 报 config-constraints:21 悬空指向 service「启动 fail-fast」、clause-style 漏查一律/务必/绝对/任何情况下；主窗口删掉悬空的那几个字，测试缺口交 Test Agent 补。结果：复查通过
## 无关发现（发现一条记一条）
- plugins/bb-spec-backend/skills/config-constraints/SKILL.md 旧版自检清单写"三选一"、正文写"二选一"，疑似笔误；新版照抄正文"二选一"。未验证，核对上下文即可判断。估计 5 分钟。
- plugins/bb-spec-core/skills/code-constraints/SKILL.md:98（R1.8）有两个出路（加 CI 检查，否则删掉），但写成了一段散文，没写成表格或代码块。不改的后果：轻，只是不符合写法规矩。估计 5 分钟。
