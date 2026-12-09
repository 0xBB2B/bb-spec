---
name: git-clone
description: 把一个或多个远程仓库 clone 到本地并落 .bb-spec.yaml——先 AskUserQuestion 询问「单 repo 还是多 repo 工作区」+「base_dir 用默认还是自定义」；github.com 上的仓库 clone 前按写权限选定 gh 账号并记进新仓库（不切全局账号）；多 repo 模式建统一父目录 + 各成员独立 clone（不嵌套）+ 可选生成 workspace 根文件；落盘后写入 .bb-spec.yaml（base_dir 字段）。触发：clone 一下、把项目拉下来、初始化本地副本、新机器拉代码、接入 bb-spec 工作流。跳过：仓库已存在于目标路径（应走 git pull / 重置而非重新 clone）、纯私有 fork 临时实验（用裸 git clone 更轻）。
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)
---

# Git Clone 与项目初始化

把远程仓库拉到本地，并按「单 repo / 多 repo 工作区」摆好目录结构，写入 `.bb-spec.yaml`，让后续所有 bb-spec skill（`/prd` / `/plan` / `/exec` / `/git-push` …）能直接使用。

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- **`<project-parent>`**：多 repo 工作区模式下放各成员仓库的统一父目录。
- **workspace 根文件**：`go.work`、`pnpm-workspace.yaml` 这类放在多 repo 父目录、把成员仓库串起来的构建文件。
- **base_dir**：`.bb-spec.yaml` 里的字段，决定 bb-spec 交付物（`docs/`）和临时产物（`.cache/`）落在哪个目录下。

## 职责边界

本 skill 只做「拿代码 + 写 base_dir」。技术栈识别交给各 constraints skill；本 skill 不得触发它们、不得读代码、不得装依赖或跑测试。

## 参数

```
/git-clone <url> [<url> ...] [target=<本地路径>]
```

- 无 `<url>`：用 AskUserQuestion 问用户要远程地址（支持一次贴多条）。
- 无 `target=`：默认落到 `$PWD/<repo-name>`（单 repo）或 `$PWD/<project-name>`（多 repo 父目录）。
- 不得在 `~/.bb-spec/worktrees/` 下 clone：那里是 worktree 专用，普通 clone 落 `$PWD` 或用户指定路径。

## 1. 询问项目模式

不论 URL 有几个，都应用 AskUserQuestion 问一次模式。原因：贴了 2 个 URL 的用户可能只是想顺序 clone 两个无关单仓。

| 选项 | 说明 |
|---|---|
| 单 repo（默认） | 每个 URL 独立 clone 到各自目录，互不关联。 |
| 多 repo 工作区 | 所有 URL 是同一项目的成员仓库（典型场景：`go.work` / `pnpm-workspace.yaml` / Cargo workspace / Gradle composite）；建一个统一父目录把它们摆在同一层，复原构建工具期待的相对路径。 |

URL 只 1 个时只展示「单 repo」选项 + 提示「如果这是多 repo 工作区的第一个成员，可改用多 repo 模式并补齐其余 URL」。

## 2. 询问 base_dir

用 AskUserQuestion 让用户选 `.bb-spec.yaml` 的 `base_dir`：

| 选项 | 说明 |
|---|---|
| `.bb-spec`（默认） | 交付物落 `.bb-spec/docs/{prd,plan,test}/`，瞬态产物落 `.bb-spec/.cache/`。绝大多数项目用这个。 |
| `./`（项目根） | 交付物直接落项目根的 `docs/` 与 `.cache/`，适合已有 `docs/` 习惯的项目。 |
| 自定义路径 | 让用户输入一个相对路径（如 `my/bb`），落 `<base_dir>/docs/` 与 `<base_dir>/.cache/`。 |

基线分支、PR 平台、测试入口、包管理器等其它项不在这里问：后续各 skill 都能自动探测或按需问。

## 3. 执行 clone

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
| `readonly=<账号>` | HTTPS 地址用这个账号 clone；SSH 地址照原样 `git clone`；都不 record |
| `denied` | SSH 地址照原样 `git clone`，不 record、不报告；HTTPS 地址不 clone、不建目录；把每行 `checked=<账号>:<结果>` 写成「<账号>：<结果说明>」逐行报告，结果说明：`read` 只能读、没有写权限，`none` 看不到这个仓库，`bad-token` 登录已失效；最后写「用 `gh auth login` 登录对这个仓库有权限的账号后，重跑 /git-clone」；按下面「任一失败停下报告」处理 |
| 退出码非 0 | 停下，把 stderr 原文报告给用户 |

目标目录：单 repo 模式是 `<target>`；多 repo 模式是 `<project-parent>/<成员目录名>`，成员目录名取用户在 URL 后给的 `<dirname>`，没给就取 URL 最后一段去掉 `.git`。record 的目录就是这个目标目录。选了账号、地址是 HTTPS 时，下面两种模式的 clone 命令都换成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) gh repo clone --no-upstream <url> <目标目录>`（`--no-upstream`：clone 的是 fork 时不额外加 upstream 远程，结果和 `git clone` 一致）；SSH 地址照原样 `git clone`。不得把 clone 命令写成以插件 `scripts/` 下的脚本开头的包装形式。全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout`。自动选中时不输出额外文字。多 repo 工作区模式先对所有地址跑完 select，没有 HTTPS 地址的 `denied` 和报错才建父目录；每个成员仓库各自 record。

### 单 repo 模式

```bash
git clone <url> <target>
```

- `<target>` 已存在且非空 → 停下报告，让用户决定是删、是 pull 还是换路径；不得静默覆盖。
- 多个 URL：每个独立 clone 到 `$PWD/<repo-name>`，逐个执行；任一失败停下报告（已成功的不回滚）。

### 多 repo 工作区模式

```bash
mkdir -p <project-parent>             # 统一父目录（普通目录、非 git repo）
git -C <project-parent> clone <url-1>  # → <project-parent>/<repo-1>/
git -C <project-parent> clone <url-2>  # → <project-parent>/<repo-2>/
...
```

- `<project-parent>` 已存在且非空 → 停下报告；不得静默覆盖。
- 成员目录命名沿用 git clone 默认（URL 最后一段）；用户要自定义时在 URL 后用 `<url> <dirname>` 语法显式给出。
- 不得替用户生成 `go.work` / `pnpm-workspace.yaml` 等 workspace 根文件：这些文件的字段与构建工具强耦合，且远程仓库通常已经带模板。clone 完成后用 AskUserQuestion 询问「是否要从某个成员仓库拷一份 workspace 根文件到父目录」，给出探测到的候选（按文件存在性列出），用户选「不用」即跳过。

## 4. 写入 `.bb-spec.yaml`

落点：

- 单 repo：写入 `<target>/.bb-spec.yaml`（每个 repo 各一份）。
- 多 repo：写入 `<project-parent>/.bb-spec.yaml`（父目录一份，所有成员共享；后续 bb-spec skill 从 cwd 向上找）。

内容（仅 `base_dir` 一个字段，其余靠默认/探测）：

```yaml
# bb-spec 工作根目录
# {base_dir}/docs/   —— prd / plan / test 交付物（随仓库提交）
# {base_dir}/.cache/ —— 运行时瞬态产物（自动 gitignore）
base_dir: <用户在步骤 2 选的值>
```

- 用户选默认 `.bb-spec` 时也应显式写入文件。原因：后续 skill 不必区分「文件不存在」和「base_dir 等于默认」，用户以后改也有迹可循。
- 目标路径已存在 `.bb-spec.yaml` → 用 AskUserQuestion 让用户选 `保留现有 / 覆盖 / 跳过本步`；不得静默覆盖。

## 5. 完成简报

```
## /git-clone 完成简报

- 模式：单 repo / 多 repo 工作区
- 父目录：<path>（仅多 repo）
- 已 clone：
  - <repo-1>: <local-path>（默认分支 <branch>，<n> commits）
  - <repo-2>: ...
- base_dir：<value>（已写入 <.bb-spec.yaml 路径>）
- workspace 根文件：已拷 <file> / 跳过 / 不适用
- 下一步建议：
  - cd <落点> 开始工作
  - 新需求开工 → /prd（存量项目和用过 spec 的老项目都直接从下一个需求接入，无需迁移）
```
