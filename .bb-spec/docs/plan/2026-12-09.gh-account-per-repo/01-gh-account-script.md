---
name: 01-gh-account-script
description: 共用脚本 gh-account.sh：按记录或写权限选 gh 账号，记账号并在仓库装上现取该账号 token 的凭据助手
---
# gh-account.sh 选账号脚本

## 目标
提供 /git-push 和 /git-clone 共用的脚本：给出远程地址就能选出该用哪个 gh 账号；选定后把账号记进仓库本地 git 配置，并装上只对 `https://github.com` 生效、每次现取该账号 token 的凭据助手，之后在这个仓库里原样执行的 git 远程命令就用这个账号。脚本不提供"以某账号执行任意命令"的入口。

## 业务规则（来源：PRD 01-push-account、02-clone-account）
- 只处理 github.com：取 token、查权限都显式指定主机 github.com，不受环境变量 `GH_HOST` 影响；远程地址的主机不是 `github.com`（GitLab、自建站点等）→ 输出 `skip`
- 有记录时：仓库本地 git 配置 `bb-spec.gh-account` 有值，且这个账号仍在 gh 已登录的 github.com 账号里、对该仓库 `permissions.push` 为 true → 直接选它，不查其他账号，并重新写一遍记录和凭据助手（凭据助手被手动删掉时补回来）
- 没有记录或记录失效：按 `gh auth status` 列出的顺序逐个查
  - 恰好 1 个能写 → 选它；给了仓库目录时写记录并装凭据助手（覆盖旧值）
  - 2 个及以上能写 → 输出 `ask=`，由调用方问用户后调 `record`
  - 0 个能写、有能读的 → `readonly=<第一个能读的>`，不写记录
  - 一个都读不到（含一个账号都没登录）→ `denied`
- 记录：账号写进仓库本地 git 配置；凭据助手也写进本地 git 配置，先放一条空值清掉更外层配置里的 github.com 凭据助手，再放现取该账号 token 的那条；重新记录时旧的这两类配置全部换掉；worktree 和主仓库共用；不改任何被 git 跟踪的文件
- 账号名只认 GitHub 登录名的写法（字母或数字开头，其后字母、数字、连字符）；别的一律拒绝（防止账号名被拼进凭据助手的 shell 里执行，或以 `-` 开头被 gh 当成选项）
- 凭据助手取不到 token（账号已退出登录、token 失效）时不输出任何凭据，不交出空密码
- token 不落地：token 不写进任何文件、git 配置值、remote 地址，也不打印到 stdout / stderr；凭据助手里只写取 token 的命令
- 不执行 `gh auth switch`、`gh auth login`、`gh auth logout`
- 决策理由：曾用 `run <账号> -- <命令>` 包装执行，但插件免确认白名单 `Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)` 的 `*` 匹配任意文字，包装后的任意命令都免确认，还绕过使用者的 `Bash(git push *)` 禁止规则；所以去掉 `run`，git 靠仓库级凭据助手，gh 由调用方在命令前加 `GH_TOKEN=$(...)`

## 涉及文件
- `plugins/bb-spec-workflow/scripts/gh-account.sh` — 修改（已存在；删 `run`，`record` 增加装凭据助手和账号名校验）
- `tests/gh-account.test.sh` — 修改（删 run 相关用例，补记录和凭据助手用例）

## 成品定义

### 命令行接口与输出格式（数据格式）
```text
用法：
  gh-account.sh select <远程地址> [<仓库目录>]
  gh-account.sh record <仓库目录> <账号>

select 认得的远程地址写法（主机必须正好是 github.com，末尾 .git 可有可无）：
  https://github.com/<owner>/<repo>
  https://<用户名>@github.com/<owner>/<repo>
  git@github.com:<owner>/<repo>
  ssh://git@github.com/<owner>/<repo>

select 的 stdout，每行一条，按下面顺序出现：
  skip                       主机不是 github.com；只有这一行
  account=<账号>             选定的能写账号；给了仓库目录时已写好记录和凭据助手
  ask=<账号1>,<账号2>[,...]  2 个及以上能写，逗号分隔，按 gh auth status 的顺序
  readonly=<账号>            没有能写的，<账号> 是第一个能读的
  denied                     一个都读不到，或 github.com 上一个账号都没登录
  checked=<账号>:<结果>      只在 readonly、denied 时出现，每个查过的账号一行，
                             按 gh auth status 的顺序；<结果> 取值：
                               push       能写
                               read       能读不能写
                               none       看不到这个仓库（HTTP 404 / 403）
                               bad-token  登录已失效（HTTP 401，或取不到 token）

record：把 <账号> 写进 <仓库目录> 的本地 git 配置并装凭据助手，无输出。
<账号> 不匹配 ^[A-Za-z0-9][A-Za-z0-9-]*$ → 退出 2，什么都不写。
任何一步 git config 写入失败 → stderr 说明，退出 2（可重跑 select 恢复）。

退出码：
  0  正常（包括 skip、readonly、denied）
  2  用法错误（参数缺失、子命令未知，包括已去掉的 run）；账号名不合法；record 写配置失败；
     select 查权限时出现 401/403/404 以外的错误（如网络不通）。原因写到 stderr，不含 token
```

### 仓库本地 git 配置（配置）
```ini
# record 写入仓库本地 .git/config（worktree 共用的那一份）。
# 写入前先 --unset-all 这两个键，再按下面顺序写，保证只有这三行。
[bb-spec]
	gh-account = 0xBB2B
[credential "https://github.com"]
	# 空值：清掉全局等更外层配置里给 github.com 设的凭据助手
	helper =
	# 每次要密码时现取该账号的 token，token 本身不写进配置
	helper = "!f(){ test \"$1\" = get && t=$(gh auth token --hostname github.com -u 0xBB2B) && echo username=x-access-token && echo \"password=$t\"; }; f"
```
（`git config --local --get-all credential.https://github.com.helper` 读出两行：第一行空，第二行是 `!f(){ test "$1" = get && t=$(gh auth token --hostname github.com -u <账号>) && echo username=x-access-token && echo "password=$t"; }; f`。取不到 token 时助手什么都不输出，git 会按没有凭据处理。）

### 脚本依赖的 gh 调用（测试桩按这几种参数模拟）
```text
gh auth status --json hosts --jq '.hosts["github.com"][]?.login'      # 已登录账号，每行一个；命令退出码非 0 时仍读 stdout
gh auth token --hostname github.com -u <账号>                          # 取 token（凭据助手里也是这条）
gh api repos/<owner>/<repo> --hostname github.com --jq .permissions.push   # 环境变量 GH_TOKEN 已设为该账号 token；输出 true/false，失败时 stderr 含 "HTTP 401" / "HTTP 403" / "HTTP 404"
```

## 函数清单
### plugins/bb-spec-workflow/scripts/gh-account.sh
| 函数名 | 职责 |
|---|---|
| `parse_slug` | 从远程地址解析出 `owner/repo`，主机不是 github.com 时返回失败（不变） |
| `list_accounts` | 列出 gh 在 github.com 上已登录的账号（不变） |
| `probe` | 用某账号的 token 查对仓库的权限，归成 push / read / none / bad-token，其他错误让脚本退出 2（不变） |
| `cmd_select` | 读记录并校验，有效时重写记录和凭据助手；失效则逐个 probe，按规则输出并在需要时调 `cmd_record` |
| `cmd_record` | 校验账号名，按成品定义写账号和凭据助手（先清旧值） |
| `main` | 分派 select / record，其余参数报用法、退出 2 |
删除：`cmd_run`。

## 协作关系
`main` → `cmd_select`（→ `parse_slug`、`list_accounts`、`probe`、`cmd_record`）/ `cmd_record`。外部依赖：gh、git。装好的凭据助手由 git 在之后的远程命令里调用，它再调 gh。

## 验证方式
- 测试入口：`bash plugins/bb-spec-workflow/scripts/gh-account.sh <子命令> ...`；假 `gh` 放 PATH 最前，按上面三种调用返回预设结果；仓库目录用 `git init` 建的临时仓库；凭据助手是否生效用 `printf 'protocol=https\nhost=github.com\n\n' | git -C <仓库> credential fill` 验证
- 预期结果：
  - [ ] 原有 select 用例全部保留并通过（skip、四种地址、记录有效/失效、1 个/多个/只读/读不到、checked 行、网络错误退出 2、GH_HOST 不影响）
  - [ ] `record <目录> a` 后：`bb-spec.gh-account` 为 `a`；`--get-all credential.https://github.com.helper` 正好两行，第一行空、第二行等于成品定义里的命令（账号为 `a`）；`git credential fill` 输出 `username=x-access-token` 和 `password=<a 的假 token>`
  - [ ] 全局（测试隔离的 HOME）配置里另设了 `credential.https://github.com.helper=store` 时，`git credential fill` 仍拿到 a 的 token（空值清掉了外层助手）
  - [ ] 再 `record <目录> b` → 账号和凭据助手都换成 b，helper 仍只有两行
  - [ ] select 自动选中且给了目录 → 记录和凭据助手都已写好；记录有效时把凭据助手删掉再 select → 凭据助手被补回
  - [ ] `ask`、`readonly`、`denied`、`skip` 时不写记录也不写凭据助手
  - [ ] `record <目录> 'a;touch /tmp/x'`、`record <目录> 'a b'`、`record <目录> -a` → 退出 2，配置没有变化
  - [ ] 全局 store 助手里存了一条 github.com 凭据（`$HOME/.git-credentials` 写 `https://x-access-token:GLOBALPW@github.com`）时，record 后 `credential fill` 拿到的是 a 的 token 而不是 GLOBALPW
  - [ ] record 后让假 gh 对该账号取 token 失败 → `credential fill`（`GIT_TERMINAL_PROMPT=0`）不输出 `password=`
  - [ ] 仓库 `.git/config` 不可写时 record → 退出 2
  - [ ] `run a -- env` → 退出码 2（子命令已去掉），没有执行 env
  - [ ] 在 linked worktree 里读到同样的记录和凭据助手；`git status --porcelain` 为空
  - [ ] 全部用例跑完后，临时仓库 `.git/config` 和全部 stdout+stderr 里搜不到任何假 token 值（`git credential fill` 的输出除外，单独断言）；假 gh 没收到 `auth switch` / `auth login` / `auth logout`
