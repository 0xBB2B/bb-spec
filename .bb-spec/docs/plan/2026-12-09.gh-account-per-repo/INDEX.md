# gh-account-per-repo 实施计划
## 阶段 1：共用脚本
- [01-gh-account-script](01-gh-account-script.md) — 新增 gh-account.sh：选账号、写记录、以指定账号执行命令
## 阶段 2：接入 skill
- [02-git-push-rules](02-git-push-rules.md) — /git-push 新增步骤 1.5，命令经 gh-account.sh run 执行 [依赖: 01-gh-account-script]
- [03-git-clone-rules](03-git-clone-rules.md) — /git-clone clone 前选账号并记录 [依赖: 01-gh-account-script, 02-git-push-rules]
