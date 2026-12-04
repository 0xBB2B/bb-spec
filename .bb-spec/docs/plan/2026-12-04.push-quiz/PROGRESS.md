# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-quiz-changes-script | done | 2026-12-04 |
| 02 | 02-quiz-skill | done | 2026-12-04 |
| 03 | 03-git-push-gate | pending | — |
| 04 | 04-docs-registration | pending | — |
## 当前
准备执行 `03-git-push-gate.md`。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 01-quiz-changes-script 自修第 1 轮：路径含引号/反斜杠指纹错、无共同祖先退出码 128、指纹表不可读被当空表、写失败残留临时文件无测试 —— 已修，复审 20/20 合规；另补 mv 失败用例
- 02-quiz-skill 自修第 1 轮（用户 2026-12-04 选「按建议全部修改」）：RANDOM 泄露答案、部分撤回未记通过、通过时漏写下一步、没有可出的题内容不全、首次运行缺 mkdir、脚本出错无结论、先写指纹后写清单、两个弹窗未处理「其他」、多仓库漏跑 branch-prds —— 已修，复审 42/43；位置轮换规则本身可被推断
- 02-quiz-skill 自修第 2 轮（用户 2026-12-04 选方案 A「随意挑、不写规律」）：选项位置规则改回 PRD 原文；补主分支找 worktree、出题材料只在新生成时写两条测试 —— 已修，复审 43/43 合规
## 无关发现（发现一条记一条）
- plugins/bb-spec-workflow/scripts/branch-prds.sh:26 基线与 HEAD 无共同祖先时以 git 的 128 退出（stderr 有 git 原因）；契约只写了找不到基线退出 1；后果：调用方按退出码分流时看到意外的 128；约 10 分钟；未实测
- plugins/bb-spec-workflow/skills/quiz/scripts/quiz-changes.sh:15 少传参数时退出码 1（契约只定 0/2），第 4 个参数拼错被静默忽略；后果：误用时不报错；约 10 分钟
