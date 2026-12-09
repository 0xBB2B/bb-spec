---
name: 02-git-push-rules
description: /git-push 新增步骤 1.5 选定 GitHub 账号；git 命令照原样写，gh 命令前加 GH_TOKEN 赋值
---
# /git-push 按仓库选账号的规程

## 目标
/git-push 在 GitHub 仓库里自动用有写权限的账号推送、开 PR、查状态、合并、清理，不切全局当前账号，也不让命令绕过权限确认；GitLab 仓库行为不变。

## 业务规则（来源：PRD 01-push-account）
- C1 origin 在 github.com 上时，第一条访问远程的命令之前选定账号；GitLab 行为不变
- C2 有有效记录直接用，不查其他账号、不弹窗
- C3 没有记录或记录失效：1 个能写自动用；多个能写弹一次窗、只列能写的；0 个能写停下，逐个报告账号和结果（没有写权限 / 看不到仓库 / 登录失效），提示 `gh auth login`，不推送不开 PR
- C4 选定后记进仓库本地 git 配置，并装上现取该账号 token 的凭据助手；之后在该仓库原样执行的 git 远程命令都用这个账号
- C5 所有 gh 命令（含 `pr-status.sh`）和 HTTPS 地址下所有访问远程的 git 命令（含 `&&` 串起来的每一条）都以选定账号执行
- C6 SSH 地址的 git 命令照旧走密钥
- C7 不执行 `gh auth switch` / `login` / `logout`
- C9 自动选中时不输出额外文字
- token 取不到（账号中途退出登录、钥匙串读不出）时 gh 命令必须失败，不得因 `GH_TOKEN` 为空而改用全局当前账号（实测 `GH_TOKEN` 为空时 gh 当它没设）
- C10 不绕过权限确认：命令不以插件 `scripts/` 下的脚本开头；gh 命令以 `GH_TOKEN=` 赋值开头（Claude Code 的禁止规则会跳过开头的 `变量=值` 再匹配，免确认白名单不会）
- 非目标：upstream 不单独选账号；base 为 upstream 时 gh 命令也用这个账号，合并因权限失败按「处理 PR」现有的合并失败处理
- 选账号、写记录和凭据助手由共用脚本 `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh` 完成（plan 01）；`select` 输出 `skip` / `account=` / `ask=` / `readonly=` / `denied`，后两种附 `checked=<账号>:<push|read|none|bad-token>` 行；`record . <账号>` 写记录和凭据助手
- SKILL.md 正文受 `tests/push-branch-rules.test.sh` 的 11000 字节上限约束（来自已合并需求 2026-12-04.push-current-branch），细则放 references

## 涉及文件
- `plugins/bb-spec-workflow/skills/git-push/SKILL.md` — 修改（当前工作区已有上一版落盘，按下面成品定义改）
- `plugins/bb-spec-workflow/skills/git-push/references/gh-account.md` — 修改（当前工作区已有上一版，整份换成下面全文）
- `plugins/bb-spec-workflow/skills/git-push/references/create-pr.md` — 修改（第一行引言之后插入一句）
- `plugins/bb-spec-workflow/skills/git-push/references/handle-pr.md` — 修改（第一行引言之后插入一句）
- `tests/gh-account-rules.test.sh` — 修改（本 plan 写 git-push 部分，plan 03 追加 git-clone 部分）

## 成品定义（规程文本，原样落盘）

### SKILL.md：「## 1. 识别范围」整节之后、「## 2. 确认分支」之前的整节
```markdown
## 1.5 选定 GitHub 账号

origin 在 github.com 上时，第一条访问远程的命令之前选定 gh 账号；之后 git 命令照原样写，每条 gh 命令（含 `pr-status.sh`）前加 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) `。

走到这一步先读 `references/gh-account.md`（相对本 skill 目录）。
```

### SKILL.md：其余三处（保持上一版已落盘的文字，确认如下）
- frontmatter description 开头为 `推送本地代码到远程并开 PR 全流程——识别仓库→按仓库选定有写权限的 gh 账号（不切全局账号）→确认分支`
- 「## 概览」开头为 `**选 GitHub 账号** → 确认分支（默认当前窗口分支）→ 提交`
- 「## 多仓库处理」第一句为 `每个仓库独立执行 1.5-8（含各自选定的 GitHub 账号、4.2 ocr 审查、测试和 4.5 自查）。`

### references/gh-account.md（整份全文）
````markdown
> 用在 /git-push 步骤 1.5：选定这个仓库用哪个 gh 账号。

在仓库目录运行：

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh select "$(git remote get-url origin)" .
```

按输出处理：

| 输出 | 处理 |
|---|---|
| `skip` | origin 不在 github.com 上，跳过本步，后续命令照原样执行 |
| `account=<账号>` | 用这个账号往下走，不输出额外文字 |
| `ask=<账号1>,<账号2>…` | 用 AskUserQuestion 问一次用哪个账号，选项只列这几个账号；选完运行 `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh record . <账号>` 记下，再用它往下走 |
| `readonly=<账号>` 或 `denied` | 停下，不做步骤 2 及之后的任何事；把每行 `checked=<账号>:<结果>` 写成「<账号>：<结果说明>」逐行报告，结果说明：`read` 只能读、没有写权限，`none` 看不到这个仓库，`bad-token` 登录已失效；最后写「用 `gh auth login` 登录对这个仓库有写权限的账号后，重跑 /git-push」 |
| 退出码非 0 | 停下，把 stderr 原文报告给用户 |

选定的账号记在仓库本地 git 配置的 `bb-spec.gh-account` 里，脚本同时在本地 git 配置里装好现取这个账号 token 的凭据助手（只对 `https://github.com` 生效，不进 git，同一仓库的 worktree 共用）。所以 git 远程命令（fetch、pull、push、ls-remote，包括 `&&` 串起来的）照原样写就用这个账号；origin 是 SSH 地址时照旧走 SSH 密钥。脚本先检查记录的账号是否仍已登录、仍能写：有效就直接用；失效就重新逐个查，并覆盖记录。

每条 gh 命令（包括 `pr-status.sh`）写成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令>`；`&&` 串起来的多条 gh 命令每条都加。不得把命令写成以插件 `scripts/` 下的脚本开头的包装形式：那样会命中免确认白名单，绕过使用者设的禁止规则。

全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout`。

合并对象是 upstream 时，gh 命令也用这个账号；它对 upstream 没有写权限导致合并失败时，按「处理 PR」的合并失败处理报告。

多仓库时每个仓库各自运行一次 select，各用各的账号。
````

### references/create-pr.md、references/handle-pr.md：各在第一行（`> 用在 /` 那行）之后插入一个空行和下面这一段
```markdown
本节的 gh 命令（包括 `pr-status.sh`）按步骤 1.5 写成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令>`；步骤 1.5 输出 `skip` 时照原样执行。
```

## 函数清单
本 plan 只改规程文本和规则测试，无函数。

### tests/gh-account-rules.test.sh
| 段落 | 职责 |
|---|---|
| `[git-push 选账号规则]` | 按上面成品定义逐句检查 SKILL.md 和 references/gh-account.md 含这些原文，并检查旧的 run 包装写法已不存在 |

## 协作关系
SKILL.md 步骤 1.5 → references/gh-account.md → `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh`（select / record；frontmatter 的 `allowed-tools` 已含 `Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)`，不用改）。

## 验证方式
- 测试入口：`bash tests/gh-account-rules.test.sh`（写法照 `tests/push-branch-rules.test.sh`）；另跑 `bash tests/skill-size.test.sh`、`bash tests/validate.sh`、`bash tests/push-branch-rules.test.sh`
- 测试输入：仓库里的 git-push skill 文件
- 预期结果：
  - [ ] SKILL.md 含 `## 1.5 选定 GitHub 账号`，位于 `## 1. 识别范围` 之后、`## 2. 确认分支` 之前
  - [ ] SKILL.md 含 `` 每条 gh 命令（含 `pr-status.sh`）前加 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) ` `` 和 `之后 git 命令照原样写`
  - [ ] SKILL.md 含 `` 走到这一步先读 `references/gh-account.md` ``；description 含 `按仓库选定有写权限的 gh 账号（不切全局账号）`；含 `**选 GitHub 账号** →`；含 `每个仓库独立执行 1.5-8`
  - [ ] references/gh-account.md 第一行以 `> 用在 /` 开头；含 `gh-account.sh select "$(git remote get-url origin)" .`、`gh-account.sh record . <账号>`、`选项只列这几个账号`、`不做步骤 2 及之后的任何事`、`` `bad-token` 登录已失效 ``、`` 用 `gh auth login` 登录对这个仓库有写权限的账号后，重跑 /git-push ``、`bb-spec.gh-account`、`` GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令> ``、`` `&&` 串起来的多条 gh 命令每条都加 ``、`不得把命令写成以插件 \`scripts/\` 下的脚本开头的包装形式`、`` 全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout` ``、`合并对象是 upstream 时`
  - [ ] references/gh-account.md 还含：`` | `skip` | origin 不在 github.com 上，跳过本步，后续命令照原样执行 | ``、`| \`account=<账号>\` | 用这个账号往下走，不输出额外文字 |`、`有效就直接用`、`` 包括 `&&` 串起来的 ``、`origin 是 SSH 地址时照旧走 SSH 密钥`
  - [ ] references/create-pr.md 和 references/handle-pr.md 都含 ``本节的 gh 命令（包括 `pr-status.sh`）按步骤 1.5 写成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令>` ``
  - [ ] git-push skill 目录（递归）里没有 `gh-account.sh run`、没有 `gh auth switch -u`、没有不带 `|| echo invalid` 的 `-u <账号>) `
  - [ ] `tests/skill-size.test.sh`、`tests/push-branch-rules.test.sh` 通过（git-push/SKILL.md 不超过 11000 字节）
