# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-gh-account-script | done | 2026-12-09 |
| 02 | 02-git-push-rules | done | 2026-12-09 |
| 03 | 03-git-clone-rules | done | 2026-12-09 |
## 当前
全部完成，进入收尾。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 01-gh-account-script 自修第 1 轮：Review 报设了 GH_HOST 时取 token / 查权限连错主机（gh-account.sh:29,34,96），补测试缺口 2 条 — 已修复，复查 15/15 合规
- 02-git-push-rules 方案问题：SKILL.md 超出 push-branch-rules 的 11000 字节上限 196 字节；用户 2026-12-09 选「压缩新增文字」，已改 plan 02 — 已解决（SKILL.md 10981 字节）
- 02-git-push-rules 合规审查：run 包装命中插件免确认白名单、绕过使用者禁止规则；&& 串联只包第一条；upstream 账号权限无保证。用户 2026-12-09 改定：仓库级凭据助手 + GH_TOKEN 前缀、upstream 写进非目标；PRD 已改（大改）并经用户确认，plan 01~03 重写，01 改回 pending
- 01-gh-account-script（重写后）自修第 1 轮：Review 报凭据助手取不到 token 时交出空密码、record 中途失败留半套配置、空值清外层助手的测试无效；顺带收紧账号名不得以 - 开头 — 已修复，补测试缺口 1 条，复查 12/12 合规
- 02-git-push-rules（重写后）自修第 1 轮：Review 报 GH_TOKEN 前缀在 token 取不到时为空、gh 悄悄改用全局账号；create-pr/handle-pr 里的 gh 命令无前缀提示；测试缺口 4 条。按鲁棒性修复直接改 plan 02/03 — 已修复，复查 12/12 合规
- 03-git-clone-rules 自修第 1 轮：Review 报 gh repo clone 对 fork 会自动加 upstream 远程（和 git clone 不一致）、目标目录和 record 目录写法不清、测试缺口 4 条。按鲁棒性修复加 --no-upstream 并写清目录 — 已修复，复查 7/7 合规
## 无关发现（发现一条记一条）
- plugins/bb-spec-workflow/scripts/gh-account.sh:16 仓库路径正则接受 `..`（如 https://github.com/../x 会查 repos/../x 被判 readonly）；远程地址来自本仓库配置，不处理的后果是这种畸形地址报错信息不准；约 10 分钟
- plugins/bb-spec-workflow/scripts/gh-account.sh:15 地址正则不认带端口的写法（如 ssh://git@github.com:22/o/r），会输出 skip、整个流程不选账号；不处理的后果是这类地址退回用全局账号；约 10 分钟
- 插件 11 个 skill 的 allowed-tools `Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)` 也放行 `scripts/run-in-group.sh start <文件> -- <任意命令>`，包一层即可免确认执行任意命令（本次之前就存在）；不处理的后果是权限确认可被绕过；收窄到具体脚本名约 30 分钟，属行为改动要另开需求
