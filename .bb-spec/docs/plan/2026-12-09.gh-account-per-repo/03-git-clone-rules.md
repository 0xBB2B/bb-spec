---
name: 03-git-clone-rules
description: /git-clone 在 clone 前按仓库选 gh 账号，HTTPS 用带 GH_TOKEN 的 gh repo clone，能写时把账号记进新仓库
---
# /git-clone 按仓库选账号的规程

## 目标
/git-clone 对 github.com 地址先选好账号再 clone；选中能写的账号时把账号和凭据助手记进新仓库，之后 /git-push 和在仓库里原样执行的 git 远程命令都用它；GitLab 地址行为不变。

## 业务规则（来源：PRD 02-clone-account）
- D1 地址在 github.com 上时 clone 前先选账号；GitLab 行为不变
- D2 1 个能写自动用；多个能写弹一次窗、只列能写的；0 个能写但有能读的，用能读的 clone、不弹窗；都读不到时这个仓库不 clone、不建目录，逐个报告账号和结果，提示 `gh auth login`
- D3 选中能写的账号时 clone 成功后写记录并装凭据助手（和 /git-push 写的完全相同，由 `gh-account.sh record` 完成）；只能读时不记录、不装
- D4 HTTPS 地址以选定账号 clone：用 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) gh repo clone --no-upstream <地址> <目标目录>`（gh 2.106.1 帮助原文：clone fork 时默认加 upstream 远程，`--no-upstream` 关掉，保证结果和 `git clone` 一致）（实测完整地址原样使用、不往 `.git/config` 写凭据）；SSH 地址照旧 `git clone`，能写的账号照样记录；clone 命令不以插件 `scripts/` 下的脚本开头，权限确认和禁止规则照常生效
- token 取不到时 clone 必须失败，不得因 `GH_TOKEN` 为空而改用全局当前账号
- D5 不执行 `gh auth switch` / `login` / `logout`；token 不落地
- D6 多 repo 工作区每个成员各自选、各自记录
- D7 自动选中时不输出额外文字
- `select` 不带仓库目录时不读也不写记录（plan 01 脚本）

## 涉及文件
- `plugins/bb-spec-workflow/skills/git-clone/SKILL.md` — 修改
- `tests/gh-account-rules.test.sh` — 修改（追加 git-clone 段）[依赖: 02-git-push-rules 已建该文件]

## 成品定义（规程文本，原样落盘）

### SKILL.md：frontmatter
在 `description:` 行之后加一行：
```yaml
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)
```
description 里 `多 repo 模式建统一父目录 + 各成员独立 clone（不嵌套）` 改成 `github.com 上的仓库 clone 前按写权限选定 gh 账号并记进新仓库（不切全局账号）；多 repo 模式建统一父目录 + 各成员独立 clone（不嵌套）`，其余不变。

### SKILL.md：在「## 3. 执行 clone」标题下、「### 单 repo 模式」之前插入
````markdown
### 选 GitHub 账号

每个地址在 clone 前先运行：

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh select <url>
```

| 输出 | 处理 |
|---|---|
| `skip` | 地址不在 github.com 上，照下面的命令原样 clone |
| `account=<账号>` | 用这个账号 clone；clone 成功后运行 `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh record <clone 出来的目录> <账号>` |
| `ask=<账号1>,<账号2>…` | 用 AskUserQuestion 问一次用哪个账号，选项只列这几个账号；用选中的账号 clone，成功后同样 record |
| `readonly=<账号>` | 用这个账号 clone，不 record |
| `denied` | 这个地址不 clone、不建目录；把每行 `checked=<账号>:<结果>` 写成「<账号>：<结果说明>」逐行报告，结果说明：`read` 只能读、没有写权限，`none` 看不到这个仓库，`bad-token` 登录已失效；最后写「用 `gh auth login` 登录对这个仓库有权限的账号后，重跑 /git-clone」；按下面「任一失败停下报告」处理 |
| 退出码非 0 | 停下，把 stderr 原文报告给用户 |

目标目录：单 repo 模式是 `<target>`；多 repo 模式是 `<project-parent>/<成员目录名>`，成员目录名取用户在 URL 后给的 `<dirname>`，没给就取 URL 最后一段去掉 `.git`。record 的目录就是这个目标目录。选了账号、地址是 HTTPS 时，下面两种模式的 clone 命令都换成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) gh repo clone --no-upstream <url> <目标目录>`（`--no-upstream`：clone 的是 fork 时不额外加 upstream 远程，结果和 `git clone` 一致）；SSH 地址照原样 `git clone`。不得把 clone 命令写成以插件 `scripts/` 下的脚本开头的包装形式。全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout`。自动选中时不输出额外文字。多 repo 工作区模式先对所有地址跑完 select，没有 `denied` 和报错才建父目录；每个成员仓库各自 record。
````

## 函数清单
本 plan 只改规程文本和规则测试，无函数。

### tests/gh-account-rules.test.sh
| 段落 | 职责 |
|---|---|
| `[git-clone 选账号规则]` | 按上面成品定义逐句检查 git-clone/SKILL.md 含这些原文 |

## 协作关系
git-clone SKILL.md 步骤 3 → `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh`（select / record）；记下的账号和凭据助手由 /git-push 步骤 1.5 和之后的 git 远程命令使用。

## 验证方式
- 测试入口：`bash tests/gh-account-rules.test.sh`；另跑 `bash tests/validate.sh`
- 测试输入：仓库里的 git-clone/SKILL.md
- 预期结果：
  - [ ] frontmatter 含 `allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)`，description 含 `clone 前按写权限选定 gh 账号并记进新仓库（不切全局账号）`
  - [ ] 含 `### 选 GitHub 账号`，位于 `## 3. 执行 clone` 之后、`### 单 repo 模式` 之前
  - [ ] 含 `gh-account.sh select <url>`、`gh-account.sh record <clone 出来的目录> <账号>`、`` | `readonly=<账号>` | 用这个账号 clone，不 record | ``、`这个地址不 clone、不建目录`
  - [ ] 含 `` GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) gh repo clone --no-upstream <url> <目标目录> ``、`单 repo 模式是 \`<target>\``、`没给就取 URL 最后一段去掉 \`.git\``、`record 的目录就是这个目标目录`、`` | `skip` | 地址不在 github.com 上，照下面的命令原样 clone | ``、`按下面「任一失败停下报告」处理`、`` | 退出码非 0 | 停下，把 stderr 原文报告给用户 | ``、`用选中的账号 clone，成功后同样 record`、`` SSH 地址照原样 `git clone` ``、`不得把 clone 命令写成以插件 \`scripts/\` 下的脚本开头的包装形式`、`` 全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout` ``、`` 没有 `denied` 和报错才建父目录 ``、`每个成员仓库各自 record`
  - [ ] git-clone skill 目录里没有 `gh-account.sh run`
  - [ ] `tests/validate.sh` 通过
