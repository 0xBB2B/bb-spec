---
name: 01-gh-account-script
description: 新增共用脚本 gh-account.sh：按记录或写权限选 gh 账号、写记录、以指定账号执行命令
---
# gh-account.sh 选账号脚本

## 目标
提供一个 /git-push 和 /git-clone 共用的脚本：给出远程地址就能选出该用哪个 gh 账号，能把选中的账号记进仓库本地 git 配置，并能以指定账号执行任意 gh / git 命令，全程不改 gh 的全局当前账号。

## 业务规则（来源：PRD 01-push-account、02-clone-account）
- 只处理 github.com：取 token、查权限都显式指定主机 github.com，不受环境变量 `GH_HOST` 影响；远程地址的主机不是 `github.com`（GitLab、自建站点等）→ 输出 `skip`，调用方照原流程走
- 有记录时：仓库本地 git 配置 `bb-spec.gh-account` 有值，且这个账号仍在 gh 已登录的 github.com 账号里、对该仓库 `permissions.push` 为 true → 直接选它，不查其他账号
- 没有记录或记录失效：按 `gh auth status` 列出的顺序逐个查每个账号对该仓库的权限
  - 恰好 1 个能写 → 选它；给了仓库目录时写进记录（覆盖旧值）
  - 2 个及以上能写 → 输出 `ask=`，由调用方问用户后调 `record`
  - 0 个能写、有能读的 → 输出 `readonly=<第一个能读的>`，不写记录
  - 一个都读不到（含一个账号都没登录）→ 输出 `denied`
- 以指定账号执行：gh 命令靠环境变量 `GH_TOKEN`；访问 `https://github.com` 的 git 命令靠只在本次进程生效的凭据助手；SSH 地址的 git 命令不受影响
- token 不落地：token 不写进任何文件、git 配置值、remote 地址，也不打印到 stdout / stderr；凭据助手配置里只写字面量 `$GH_TOKEN`，由进程环境变量提供值
- 不执行 `gh auth switch`、`gh auth login`、`gh auth logout`
- 记录写在仓库本地 git 配置（`git config --local`），worktree 和主仓库共用同一份，不改任何被 git 跟踪的文件
- 决策理由：本机实测带 `GH_TOKEN` 的 `gh api user` 返回指定账号；在 URL 里写用户名仍 403（gh 凭据助手不看用户名），所以 git 侧必须临时换凭据助手

## 涉及文件
- `plugins/bb-spec-workflow/scripts/gh-account.sh` — 新建（加可执行权限）
- `tests/gh-account.test.sh` — 新建

## 成品定义

### 命令行接口与输出格式（数据格式）
```text
用法：
  gh-account.sh select <远程地址> [<仓库目录>]
  gh-account.sh record <仓库目录> <账号>
  gh-account.sh run <账号> -- <命令> [参数...]

select 认得的远程地址写法（主机必须正好是 github.com，末尾 .git 可有可无）：
  https://github.com/<owner>/<repo>
  https://<用户名>@github.com/<owner>/<repo>
  git@github.com:<owner>/<repo>
  ssh://git@github.com/<owner>/<repo>

select 的 stdout，每行一条，按下面顺序出现：
  skip                       主机不是 github.com；只有这一行
  account=<账号>             选定的能写账号；给了仓库目录且是新选出来的，已写进记录
  ask=<账号1>,<账号2>[,...]  2 个及以上能写，逗号分隔，按 gh auth status 的顺序
  readonly=<账号>            没有能写的，<账号> 是第一个能读的
  denied                     一个都读不到，或 github.com 上一个账号都没登录
  checked=<账号>:<结果>      只在 readonly、denied 时出现，每个查过的账号一行，
                             按 gh auth status 的顺序；<结果> 取值：
                               push       能写
                               read       能读不能写
                               none       看不到这个仓库（HTTP 404 / 403）
                               bad-token  登录已失效（HTTP 401，或取不到 token）

record：把 <账号> 写进 <仓库目录> 的本地 git 配置，无输出。
run：以 <账号> 身份执行 -- 后面的命令，退出码、stdout、stderr 都是该命令自己的。

退出码：
  0  正常（包括 skip、readonly、denied）
  2  用法错误；select 查权限时出现 401/403/404 以外的错误（如网络不通）；
     run 时取不到该账号的 token。原因写到 stderr，不含 token
```

### 记录用的 git 配置项（配置）
```ini
# 仓库本地 .git/config（worktree 共用的那一份），由 record 或 select 自动写入
[bb-spec]
	gh-account = 0xBB2B
```

### run 注入的进程级 git 配置（配置）
```text
# 在已有 GIT_CONFIG_COUNT 的基础上追加两条（没有则从 0 开始），只对本次进程生效：
credential.https://github.com.helper =                       # 先清空已有的 github.com 凭据助手
credential.https://github.com.helper = !f(){ test "$1" = get && echo username=x-access-token && echo "password=$GH_TOKEN"; }; f
# 同时导出 GH_TOKEN=<gh auth token --hostname github.com -u <账号> 的输出>
```

### 脚本依赖的 gh 调用（测试桩按这几种参数模拟）
```text
gh auth status --json hosts --jq '.hosts["github.com"][]?.login'   # 已登录账号，每行一个；命令退出码非 0 时仍读 stdout
gh auth token --hostname github.com -u <账号>                       # 取 token
gh api repos/<owner>/<repo> --hostname github.com --jq .permissions.push   # 环境变量 GH_TOKEN 已设为该账号 token；输出 true/false，失败时 stderr 含 "HTTP 401" / "HTTP 403" / "HTTP 404"
```

## 函数清单
### plugins/bb-spec-workflow/scripts/gh-account.sh
| 函数名 | 职责 |
|---|---|
| `parse_slug` | 从远程地址解析出 `owner/repo`，主机不是 github.com 时返回失败 |
| `list_accounts` | 列出 gh 在 github.com 上已登录的账号 |
| `probe` | 用某账号的 token 查对仓库的权限，归成 push / read / none / bad-token，其他错误让脚本退出 2 |
| `cmd_select` | 读记录并校验，失效则逐个 probe，按规则输出并在需要时写记录 |
| `cmd_record` | 写仓库本地 git 配置 `bb-spec.gh-account` |
| `cmd_run` | 导出 GH_TOKEN、追加进程级凭据助手配置后 exec 目标命令 |
| `main` | 按第一个参数分派子命令，参数不对时报用法、退出 2 |

## 协作关系
`main` → `cmd_select`（→ `parse_slug`、`list_accounts`、`probe`、`cmd_record`）/ `cmd_record` / `cmd_run`。外部依赖：gh、git。

## 验证方式
- 测试入口：`bash plugins/bb-spec-workflow/scripts/gh-account.sh <子命令> ...`；测试在临时目录放一个假的 `gh` 可执行文件并放到 PATH 最前，按上面「脚本依赖的 gh 调用」的参数返回预设结果（账号列表、token、各账号对仓库的权限或 HTTP 错误）；仓库目录用 `git init` 建的临时仓库
- 预期结果：
  - [ ] GitLab 地址、`https://github.example.com/...` → 只输出 `skip`，退出码 0
  - [ ] 四种 github.com 地址写法都能解析出同一个 `owner/repo`（假 gh 收到的 `repos/<owner>/<repo>` 一致）
  - [ ] 记录有效 → 输出 `account=<记录的账号>`，假 gh 没有收到对其他账号的 `gh api` 调用
  - [ ] 记录的账号已不在登录列表、或对仓库 push=false → 重新逐个查，结果正确并覆盖记录
  - [ ] 只有 1 个能写 → `account=<它>`；给了仓库目录时 `git config --local bb-spec.gh-account` 等于它；没给目录时不写任何配置
  - [ ] 2 个能写 → `ask=a,b`，顺序同登录列表，不写记录
  - [ ] 都不能写、有能读的 → `readonly=<第一个能读的>` + 每个账号一行 `checked=`，不写记录
  - [ ] 都读不到 → `denied` + `checked=`；401 的账号结果为 `bad-token`；没有登录任何账号时只输出 `denied`
  - [ ] 假 gh 返回网络错误 → 退出码 2，stderr 有原因
  - [ ] `record <目录> <账号>` 后，在该仓库的 linked worktree 里 `git config bb-spec.gh-account` 读到同一个值；`git status` 无变化
  - [ ] `run <账号> -- env` 输出里 `GH_TOKEN` 等于假 token；`run <账号> -- git config --get-all credential.https://github.com.helper` 最后一行含字面量 `$GH_TOKEN`、不含 token 值
  - [ ] 调用前环境已有 `GIT_CONFIG_COUNT=1` 时，`run` 之后原有那条配置仍生效
  - [ ] 所有子命令跑完后，临时仓库 `.git/config` 和全部输出（stdout + stderr）里搜不到假 token 值；假 gh 没收到 `auth switch` / `auth login` / `auth logout`
  - [ ] 参数缺失或子命令未知 → 退出码 2；`run` 时取不到 token → 退出码 2，目标命令没有执行
