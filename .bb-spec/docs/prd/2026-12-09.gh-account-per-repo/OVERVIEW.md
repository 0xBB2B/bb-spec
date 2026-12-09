---
name: gh-account-per-repo
description: /git-push 和 /git-clone 按仓库自动挑有写权限的 gh 账号并记住，全程不切换全局当前账号
date: 2026-12-09
features: [push-branch, git-clone]
---

# 按仓库自动选 GitHub 账号

## 背景与问题
使用者在同一台机器上用 gh 登录了好几个 github.com 账号，不同仓库只有其中某个账号有写权限。比如 bb-spec 仓库只有 `0xBB2B` 能写，而全局当前账号（`gh auth status` 里标 `Active account: true` 的那个，所有项目共用）是 `BB-5XGames`。

`/git-push` 现在推送、开 PR、查 PR 状态、合并、删除远程分支，用的都是全局当前账号。账号不对时 `git push` 直接报 403（`Permission ... denied to BB-5XGames`）。使用者只能手动执行 `gh auth switch` 切换账号，切完又会影响其他项目，下次在别的仓库推送还得再切回去。`/git-clone` clone 私有仓库时也有同样的问题。

已在本机验证过两件事：给单条 gh 命令带上 `GH_TOKEN`（gh 认的环境变量，设了它这条命令就用这个 token），它就以指定账号身份执行；给 git 换一个凭据助手（git 要密码时调用的小程序），让它现取指定账号的 token，git 就用指定账号推送。两者都不改全局当前账号。

## 目标
- 在使用者已用 gh 登录了有写权限账号的 GitHub 仓库里，`/git-push` 全程不报"账号不对"的 403，也不需要使用者切换账号
- `/git-push`、`/git-clone` 跑完后，全局当前账号和开始前相同
- 每个仓库最多问一次"用哪个账号"，选过之后直接用

## 非目标
- GitLab：glab 一个站点只存一份凭据（官方文档 docs.gitlab.com/cli/authentication 的 token precedence 一节），同一站点做不到多账号，GitLab 仓库的行为保持原样
- 让使用者在 skill 之外手动执行的 gh 命令也自动选账号（手动执行的 git 远程命令会因为仓库里装了凭据助手而用上选定账号，这是连带效果，不是目标）
- upstream 仓库单独选账号：PR 合并到 upstream（fork 的上游仓库）时，gh 命令仍用为 origin 选定的账号；它对 upstream 没有写权限时合并失败，按 /git-push 现有的合并失败处理报告。fork 场景通常由上游维护者合并
- 替使用者登录新账号（`gh auth login` 由使用者自己执行）
- 其他 skill（如 /revise、/exec）里零散的 git 远程命令

## 子需求清单
| 序号 | 子需求 | 解决的子问题 | 优先级 |
|---|---|---|---|
| 01 | [/git-push 按仓库选账号](01-push-account.md) | 推送、开 PR、合并、清理时用对账号，不改全局当前账号 | P0 |
| 02 | [/git-clone 按仓库选账号](02-clone-account.md) | clone 时用对账号，并把选中的账号记给以后的 /git-push | P1 |

## 依赖与交付顺序
01 → 02（02 记下的账号要由 01 读取使用，两边对"记在哪"必须一致）

## 整体验证路径
1. 本机 gh 登录 `BB-5XGames`（当前账号）和 `0xBB2B`，在一个只有 `0xBB2B` 能写的仓库里，确认本地 git 配置里没有记录过账号 → 运行 `/git-push` → 不弹账号选择，推送和开 PR 成功，PR 作者是 `0xBB2B`
2. 运行结束后执行 `gh auth status` → 当前账号仍是 `BB-5XGames`
3. 该仓库的本地 git 配置里记下了 `0xBB2B`；再跑一次 `/git-push` → 不重新逐个查账号，直接用 `0xBB2B`；在该仓库手动执行 `git push --dry-run` 也以 `0xBB2B` 通过
4. 用 `/git-clone` clone 一个只有 `0xBB2B` 能读写的私有仓库 → clone 成功，新仓库的本地 git 配置里记下了 `0xBB2B`；随后在里面跑 `/git-push` → 直接用 `0xBB2B`

## 决策记录
- **不切全局当前账号**：gh 命令前加 `GH_TOKEN` 赋值，git 靠装在仓库本地 git 配置里的凭据助手现取选定账号的 token。被否决：替使用者执行 `gh auth switch`（会影响使用者同时在做的其他项目）；在远程地址里写用户名（`https://0xBB2B@github.com/...`）——已实测仍报 403，因为 gh 的凭据助手不看用户名，永远给当前账号的 token
- **不用包装脚本执行命令**（2026-12-09 实施中由使用者改定）：原方案把每条远程命令写成 `gh-account.sh run <账号> -- <命令>`。Claude Code 权限规则里的 `*` 匹配包括空格的任意文字（code.claude.com/docs/en/permissions），插件的免确认白名单 `Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)` 会让包装后的任意命令免确认，使用者设的 `Bash(git push *)` 禁止规则也匹配不到；而禁止规则会跳过命令开头的 `变量=值` 再匹配，白名单不会。另外 `&&` 串起来的多条命令只有第一条被包装。所以改成：git 远程命令照原样写，由仓库级凭据助手提供账号；gh 命令前加 `GH_TOKEN=$(...)`。代价是使用者在该仓库手动 `git push` 也会用这个账号
- **/git-clone 用 `gh repo clone`**：clone 时仓库还不存在，装不了仓库级凭据助手；HTTPS 地址改用带 `GH_TOKEN` 前缀的 `gh repo clone <地址>`（实测完整地址原样使用、不往 `.git/config` 写凭据；私有仓库鉴权未实测），SSH 地址照旧 `git clone`
- **upstream 不单独选账号**：使用者选择写进非目标，避免多一套规则
- **不换掉 gh 改用 curl 直接调接口**：用哪个 token 的问题照样存在，还要多写一套调用代码，没有解决根本问题
- **用 SSH 主机别名区分账号也被否决**：只管得了 `git push`，开 PR、合并 PR 仍要靠 gh
- **挑账号规则**：没有记录时逐个查每个已登录账号对 origin 仓库有没有写权限，不优先当前账号；多个能写就问一次。使用者明确选了"总是逐个查"，并要求选定后记下来，以后直接用、不再问
- **记录放在仓库自己的本地 git 配置里**：不进 git、只对本机有效、同一仓库的 worktree 自动共用。被否决：写进 `.bb-spec.yaml`（会提交进仓库，协作者的账号和使用者不同）；本机统一一个文件按 owner/repo 记（要多维护一种文件格式）
- **SSH 地址的 /git-clone 不被权限查询拦住**（2026-12-09 推送前审查时由使用者定）：SSH clone 只用密钥、不用 gh 的 token，gh 账号看不到仓库不代表 SSH 密钥也不行；所以没有能写的账号时照原样 `git clone`、不记录。/git-push 仍然拦，因为开 PR、合并都要 gh 账号
- **认 SSH 主机别名**（同上）：多账号常用 `~/.ssh/config` 里的主机别名（如 `git@github-work:o/r`），只认字面 github.com 会让这类仓库开 PR 时回到用全局账号；按 ssh 解析出的 HostName 判断
- **选中账号不额外显示**：只在要问使用者和出错时才提账号名，推送流程的输出保持不变
- **所有账号都不能写时停下报告**，不退回用当前账号硬推（那样大概率还是 403）
- **/git-clone 也纳入**：使用者要求 clone 时就用同一套规则选好账号并记下，之后 /git-push 直接用
- 质疑结论：值得做。使用者每次推送 bb-spec 都会碰到这个问题；用 direnv 按目录设环境变量的替代方案依赖交互式 shell 切换目录时触发，Claude 执行命令时不一定加载，而且管不了 git 推送
