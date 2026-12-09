# gh-account-per-repo 实施计划
## 阶段 1：共用脚本
- [01-gh-account-script](01-gh-account-script.md) — gh-account.sh：选账号，记账号并装仓库级凭据助手（去掉 run）
## 阶段 2：接入 skill
- [02-git-push-rules](02-git-push-rules.md) — /git-push 新增步骤 1.5，git 命令照原样写、gh 命令加 GH_TOKEN 前缀 [依赖: 01-gh-account-script]
- [03-git-clone-rules](03-git-clone-rules.md) — /git-clone clone 前选账号并记录 [依赖: 01-gh-account-script, 02-git-push-rules]
