> 用在 /git-push 步骤 1.5：选定这个仓库用哪个 gh 账号。

## 用词

- **凭据助手**：git 访问远程、要登录信息时调用的程序。脚本把它装在仓库本地 git 配置里，用的时候现取 `<账号>` 的 token。
- 应 = 必须做；不得 = 禁止做；可 = 允许做。

## 选账号

在仓库目录运行：

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh select "$(git remote get-url --push origin)" .
```

按输出处理：

| 输出 | 处理 |
|---|---|
| `skip` | origin 不在 github.com 上，跳过本步，后续命令照原样执行 |
| `account=<账号>` | 用这个账号往下走，不输出额外文字 |
| `ask=<账号1>,<账号2>…` | 用 AskUserQuestion 问一次用哪个账号，选项只列这几个账号；选完运行 `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh record . <账号>` 记下，再用它往下走 |
| `readonly=<账号>` 或 `denied` | 停下，不做步骤 2 及之后的任何事；把每行 `checked=<账号>:<结果>` 写成「<账号>：<结果说明>」逐行报告，结果说明：`read` 只能读、没有写权限，`none` 看不到这个仓库，`bad-token` 登录已失效；最后写「用 `gh auth login` 登录对这个仓库有写权限的账号后，重跑 /git-push」 |
| 退出码非 0 | 停下，把 stderr 原文报告给用户 |

推送报 403 而这个账号有写权限时，告诉用户它可能是用只读的细粒度 token 登录的，用 `gh auth login` 重新登录后重跑 /git-push。

## 账号记在哪

- 选定的账号记在仓库本地 git 配置的 `bb-spec.gh-account` 里。脚本同时在本地 git 配置里装好凭据助手（只对 `https://github.com` 生效，不进 git，同一仓库的 worktree 共用）。
- 所以 git 远程命令（fetch、pull、push、ls-remote，包括 `&&` 串起来的）照原样写就用这个账号；origin 是 SSH 地址时照旧走 SSH 密钥。
- 脚本先检查记录的账号是否仍已登录、仍能写：有效就直接用；失效就重新逐个查，并覆盖记录。

## 写 gh 命令

- 每条 gh 命令（包括 `pr-status.sh`）应写成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令>`；`&&` 串起来的多条 gh 命令每条都加。
- 不得把命令写成以插件 `scripts/` 下的脚本开头的包装形式。原因：那样会命中免确认白名单，绕过使用者设的拒绝规则。
- 全程不得执行 `gh auth switch`、`gh auth login`、`gh auth logout`。
- 合并对象是 upstream 时，gh 命令也用这个账号；它对 upstream 没有写权限导致合并失败时，按「处理 PR」的合并失败处理报告。
- 多仓库时每个仓库各自运行一次 select，各用各的账号。
