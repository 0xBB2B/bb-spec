---
name: 02-clone-account
description: /git-clone 对 GitHub 仓库按写权限选账号 clone，并把选中的账号记进新仓库的本地 git 配置
date: 2026-12-09
---

# /git-clone 按仓库选账号

## 用户故事
### P1：作为同时登录了多个 GitHub 账号的使用者，我想要 /git-clone 用有权限的账号 clone，并记下这个账号，以便 clone 私有仓库不报错、之后 /git-push 不用再选

**用例（主路径）**
- 场景：本机 gh 登录了 `BB-5XGames`（当前账号）和 `0xBB2B`；私有仓库 `0xBB2B/demo` 只有 `0xBB2B` 能读写
- 操作：运行 `/git-clone https://github.com/0xBB2B/demo.git`
- 预期：不弹账号选择，clone 成功；新仓库的本地 git 配置里记下 `0xBB2B`；`gh auth status` 的当前账号仍是 `BB-5XGames`；之后在新仓库里跑 `/git-push` 直接用 `0xBB2B`，不弹窗

**用例（只能读不能写）**
- 场景：别人的公开仓库，两个账号都能读、都不能写
- 操作：运行 `/git-clone <该仓库地址>`
- 预期：不弹窗，用一个能读的账号 clone 成功，不记录账号

**用例（都读不到）**
- 场景：私有仓库，两个账号都没有权限
- 操作：运行 `/git-clone <该仓库地址>`
- 预期：clone 前停下，逐个列出查过的账号和结果，提示用 `gh auth login` 登录有权限的账号；不建目录

## 约束
- D1 适用范围：仓库地址指向 github.com（主机名不分大小写；SSH 地址的主机是 `~/.ssh/config` 里 HostName 为 github.com 的主机别名也算）时，clone 前先选账号；指向 GitLab，或 HTTPS 地址里自带密码时，行为和改动前完全相同
- D2 选账号：逐个查本机已用 gh 登录的每个 github.com 账号对这个仓库的权限 →
  - 恰好 1 个能写 → 用它，不弹窗
  - 2 个及以上能写 → 弹一次窗，选项只列能写的账号
  - 0 个能写但至少 1 个能读 → 用其中一个能读的账号 clone，不弹窗
  - 一个都读不到 → 停下，不执行 clone、不建目录；报告逐个列出查过的账号和结果，并提示用 `gh auth login` 登录有权限的账号
  - SSH 地址遇到 0 个能写（只能读或都读不到）→ 不停下、不报告，照原样 `git clone`，不记录
- D3 记录：选中的是能写的账号时，clone 成功后写进新仓库的本地 git 配置并装上凭据助手，和 /git-push 选定账号后写的完全相同；选中的是只能读的账号时不记录、不装
- D4 用选定账号 clone：HTTPS 地址用选定账号的身份 clone；SSH 地址照旧走 SSH 密钥 clone，但能写的账号照样按 D3 记录；clone 命令不以插件 `scripts/` 下的脚本开头，权限确认和禁止规则照常生效
- D5 不动全局、token 不落地：运行前后 `gh auth status` 的当前账号相同；token 不写进新仓库的 `.git/config`、remote 地址或其他任何文件，也不出现在输出里
- D6 多仓库工作区：每个成员仓库各自按 D1~D5 选账号、各自记录
- D7 不额外显示：自动选中时不输出额外的账号说明，只有 D2 弹窗和读不到时的报告会出现账号名

## 验收
- [ ] D1：GitHub 地址（含大写主机名、HostName 为 github.com 的 SSH 主机别名）先选账号再 clone；GitLab 地址、自带密码的 HTTPS 地址行为和改动前相同
- [ ] D2：1 个能写时自动用；2 个及以上能写时弹一次窗且只列能写的；只能读时不弹窗、用能读的账号 clone 成功；都读不到时停下，不建目录，逐个列出账号和结果，提示 `gh auth login`；SSH 地址没有能写的账号时照原样 clone、不记录、不报告
- [ ] D3：选中能写的账号时新仓库的本地 git 配置里有记录和凭据助手，随后在新仓库里跑 `/git-push` 不弹窗、直接用它；只能读时都没有
- [ ] D4：当前账号没有权限的私有仓库，用 HTTPS 地址能 clone 成功；用 SSH 地址照旧 clone 成功，并且记录了能写的账号；/git-clone 规程里的 clone 命令不以插件 `scripts/` 下的脚本开头
- [ ] D5：运行前后 `gh auth status` 的当前账号相同；新仓库 `.git/config` 和 remote 地址里搜不到 token；输出里没有 token
- [ ] D6：多仓库工作区里每个成员仓库各自有自己的记录
- [ ] D7：自动选中时输出里没有额外的账号说明

## 验证路径
1. gh 登录 `BB-5XGames`（当前账号）和 `0xBB2B`，用 `/git-clone` clone 一个只有 `0xBB2B` 能读写的私有仓库（HTTPS 地址）→ clone 成功，不弹窗
2. 在新仓库里读本地 git 配置 → 记录是 `0xBB2B`；`grep` `.git/config` 搜不到 token；`gh auth status` 当前账号仍是 `BB-5XGames`
3. 在新仓库里提交一个改动并运行 `/git-push` → 不弹账号选择，直接用 `0xBB2B` 推送
4. clone 一个两个账号都不能写的公开仓库 → 成功，不弹窗，本地 git 配置里没有记录
5. clone 一个两个账号都没有权限的私有仓库 → clone 前停下，没有建目录，报告列出两个账号和结果
