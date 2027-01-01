---
name: git-push
description: 推送本地代码到远程并开 PR 全流程——识别仓库→按仓库选定有写权限的 gh 账号（不切全局账号）→确认分支（默认当前窗口分支，用户点名才换）→提交未暂存改动（不得 git add .）→同步基线（origin+upstream 双 remote 时先问合并对象、默认 origin/main；分支落后基线则 rebase）→本机装了 ocr 则跑一次 ocr review，Claude 逐条读代码核实后按 🔴/🔶/🔷 列出建议修复项、用户勾选后交 /revise 修→在同步后的代码上跑全量测试→调用 /quiz 做推送前理解检查（按 PRD 和代码改动出选择题，有未处理的偏差或答题未通过就停下，结果写进 PR 描述）→若存在 AGENTS.md、本分支有新增 PRD 或本分支 commit 指向已合并 PRD 则 subagent 比对项目约束、PRD 与 commit 正文的改动说明跑分支规范自查（违规走 /revise 循环复审，测试缺口交 /revise 补上）→起草 PR 标题（跟随仓库 commit 风格）与 6 段 PR 描述（末尾带 `Requirement:` 标记）→推送前把无关发现合成一张清单一次问→推送→创建 PR→squash 合并并核对基线上的 commit 说明带 `Requirement:`→清理本地与远程。触发：push 一下、提个 PR、代码推上去、准备发 PR、开 PR 前自查、对照规范看分支。跳过：未本地验证完成的功能、main/master 上无新提交。
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*), Bash(${CLAUDE_SKILL_DIR}/scripts/*)
---

# 仓库提交与 PR 流程

## 用词

- **基线**：PR 要合并进去的那个分支，`origin/main` 或 `upstream/main`，步骤 4 选定后全程生效。
- **`${CACHE_DIR}`**：`${CLAUDE_PLUGIN_ROOT}/scripts/bbspec-paths.sh` 输出的 `cache_dir`，下文 `<cache_dir>` 同义。
- **细节文件目录**：`${CACHE_DIR}/reports/`，派工时交给子代理放细节。
- **核心点**：`/quiz` 从本分支改动里数出来的考点，一个核心点出一道题。
- **`<账号>`**：步骤 1.5 选定的 gh 账号，本 skill 和 references 里命令中的 `<账号>` 都换成它。
- 应 = 必须做；不得 = 禁止做；可 = 允许做。

## 概览

选 GitHub 账号 → 确认分支（默认当前窗口分支）→ 提交 → 同步基线（落后则 rebase）→ ocr 审查（仅当本机装了 ocr）→ 跑测试 → 推送前理解检查（调用 `/quiz`）→ 分支规范自查（仅当仓库根存在 `AGENTS.md`、本分支有新增 PRD 或本分支 commit 指向已合并 PRD）→ PR 草稿 → 无关发现一次问 → 推送 → 创建 PR → 处理 PR（squash 合并）→ 清理分支 / worktree。

## 参数

```
/git-push ./my-project   → 参数是已存在的目录：只处理该目录
/git-push <分支名>        → 参数不是已存在的目录时当分支名；消息里说"推 <分支名>"也算点名
不带参数                  → 自动检测当前目录
```

---

## 1. 识别范围

```
当前目录是 git 仓库         → 单仓库处理
当前目录下多个 git 子目录   → 列出，询问用户选哪些
```

## 1.5 选定 GitHub 账号

origin 在 github.com 上时，第一条访问远程的命令之前选定 gh 账号；之后 git 命令照原样写，每条 gh 命令（含 `pr-status.sh`）前加 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) `。

走到这一步先读 `references/gh-account.md`（相对本 skill 目录）。

## 2. 确认分支

默认只处理当前窗口分支，用户点名才换；都没有时停下说明，不列候选、不问推哪个分支。

走到这一步先读 `references/branch.md`（相对本 skill 目录）。

## 3. 提交未暂存改动

有改动时逐个暂存相关文件再 commit，不得 `git add .`。提交应在步骤 4 之前：rebase 要求工作区干净。

## 4. 同步基线（rebase）

### 合并对象确认（fork / 双 remote 场景）

```
`git remote` 同时有 origin 与 upstream，且两者都有 main/master（`git ls-remote --heads <remote> main master` 探测）
    → 先用 AskUserQuestion 问 PR 合并到哪个仓库，`origin/main` 放首位标（Recommended）
只有 origin → 直接以 origin 为合并对象，不问
```

选定结果记为 base repo，其 main/master 记为基线，本步及后续全程生效。

### 检查落后并 rebase

```bash
git fetch <base remote>
git rev-list --count HEAD..<基线>   # > 0 即基线已领先、分支落后
```

```
= 0 → 分支已基于最新基线，跳过
> 0 → git rebase <基线>
      机械性冲突（格式化、lockfile、相邻行改动）→ 自行解决后 git rebase --continue
      业务性冲突 → git rebase --abort，停下报告
```

## 4.2 ocr 审查（仅当本机装了 ocr）

本机装了 ocr 时，在全量测试之前对本分支改动跑一次 ocr 审查，逐条读代码核实、分 🔴/🔶/🔷 列出，用户勾选要修的后交 `/revise` 修；没装 ocr 就跳过。

走到这一步先读 `references/ocr-review.md`（相对本 skill 目录）。

### 运行（只跑一次）

```bash
ocr review --from <基线> --to <当前分支> --format json --audience agent \
  --output <cache_dir>/ocr/<branch>.json
```

- `<基线>` 用步骤 4 选定的基线，不写死 `main`：ocr 审的是 `merge-base(from, to)..to`，rebase 之后正好是本分支自己的改动。
- `<branch>` 中的 `/` 替换为 `__`。写入前确认 `<cache_dir>/.gitignore` 存在且内容为单行 `*`，不存在则连目录一并创建。
- 派 `bb-spec-workflow:script-runner` 跑 ocr，`extract` 写审查结果文件 `<cache_dir>/ocr/<branch>.json` 的路径，输出文件目录给细节文件目录 `${CACHE_DIR}/reports/`；审查结果文件的路径随报告交回，主窗口再照 `references/ocr-review.md` 里的规则逐条读代码核实。

| 结果 | 处理 |
|---|---|
| 退出码 1 | 报告「ocr 没跑成功：<stderr 里的原因>」，不拦推送，跳到「收尾」 |
| `status` 为 `skipped` | 报告「本分支没有 ocr 支持审查的文件」，跳到「收尾」 |
| `comments` 为空 | 报告「ocr 审了 N 个文件，没有发现问题」，跳到「收尾」 |
| `comments` 非空 | 进入核实 |

`status` 为 `partial`（部分文件超时或超预算没审完，退出码仍为 0）时照常处理 `comments`，并在总结行后注明哪些文件没审到（取自 `warnings`）。

## 4.3 跑全量测试

跑脚本（测试、构建、类型检查、审查）：

```
预计 2 分钟内跑完     → 主窗口前台 Bash 直接跑
超过 2 分钟或拿不准   → 派 bb-spec-workflow:script-runner，给命令、工作目录、要摘取的内容、细节文件目录
常驻服务（dev server、watch、tail -f） → 主窗口自己后台启动
```

项目会播放声音时，跑脚本、起服务、派工之前先加载 `Skill silent-testing`，照它静音，派工时写明项目会播放声音；静不了音的测试先跳过，按它写的时机问。

主窗口不得循环等待脚本结束：等子代理时做不依赖结果的事，没有就结束回合，报告交回后继续。

全量测试按上面「跑脚本」分流，放在同步基线之后跑：本分支改动和基线新改动各自都能通过，叠加后仍可能失败，只有在 rebase 后的代码上测才算数，也只需测一次。

测试命令按顺序取第一个可用的：Makefile `test`/`tests`/`check`/`ci`/`test-all` → 项目类型推断（`go test ./...` / `bun test` / `cargo test` / `pytest`）→ 问用户。

```
失败 → 立即停止，报告给用户；用户修好后重跑 /git-push，修复由步骤 3 提交
用户明确说"跳过测试" → 才可略过
有静不了音的测试没跑 → 其他测试都通过后、进 4.4 之前照 `silent-testing` 问；用户选"这次不跑" → 可继续，记下测试名和原因，写进 PR 描述
```

## 4.4 推送前理解检查

全量测试通过后，用 Skill 工具调用 `quiz`，参数 `--push --base <步骤 4 选定的基线>`。它按本分支的 PRD、代码改动和 commit 正文出选择题，考用户清不清楚这个分支实际做了什么、是不是他想要的。测试失败时不做这一步。

```
输出最后一行是 `理解检查结论：停下` → /git-push 停在这一步，不做 4.5 及之后的步骤，把 /quiz 给出的下一步转告用户
输出最后一行是 `理解检查结论：放行` → 记下它上面「PR 描述里会写：」后面的内容（一到两行，第二行是「撤回偏差 N 处：…」），继续 4.5
```

4.5.3 把记下的几行写进 PR 描述。4.4 之后又调用过 `/revise` 的（4.5.2 修违规或补测试缺口、4.6 处理无关发现），按 `references/pre-review.md` 4.5.3 开头的规则只考"没考"和"没答对"的核心点。

## 4.5 分支规范自查与 PR 草稿（pre-review）

仓库根有 `AGENTS.md`、本分支有新增 PRD 或本分支 commit 指向已合并 PRD 时，派 `pre-reviewer` 子代理自查，违规交 `/revise` 修；最后起草 PR 标题和 6 段描述（末尾带 `Requirement:` 行）。

走到这一步先读 `references/pre-review.md`（相对本 skill 目录）。

子代理报告：超过上限照常使用，不退回重写；缺细节只读细节文件里需要的那一段。

/git-push 结束时（走完清理，或停在某一步）删掉本次产生的细节文件。

## 4.6 无关发现（推送之前问一次）

推送之前，把本次过程中冒出来的无关发现合成一张清单，用 AskUserQuestion 问一次处理哪些。

走到这一步先读 `references/unrelated-findings.md`（相对本 skill 目录）。

## 5. 推送到远程

```
默认                                  → git push -u origin <branch>
分支此前已推过且步骤 4 做过 rebase    → git push --force-with-lease origin <branch>
失败                                  → 停止报告
```

## 6. 创建 PR

按 `origin` 的地址判断平台（GitHub 用 `gh`，GitLab 用 `glab`），向步骤 4 选定的合并对象创建 PR，创建后提醒用户核对仓库的 squash 合并设置。

走到这一步先读 `references/create-pr.md`（相对本 skill 目录）。

## 7. 处理 PR

PR 创建后让用户选自动合并、已合并或关闭；合并是否完成只认 `pr-status.sh` 输出的 `state=merged`，合并后核对基线上的 commit 说明带 `Requirement:`。

走到这一步先读 `references/handle-pr.md`（相对本 skill 目录）。

## 8. 合并后清理（按步骤 2 的模式分流）

合并后清理本地与远程分支，普通模式和 worktree 模式的命令不同。

走到这一步先读 `references/cleanup.md`（相对本 skill 目录）。

## 多仓库处理

- 每个仓库独立执行 1.5-8（含各自选定的 GitHub 账号、4.2 ocr 审查、测试和 4.5 自查）。一个失败不影响其他。步骤 7 逐仓库分别询问。
- 4.6 的无关发现各仓库合成一张清单只问一次（各仓库都走到 4.6 再统一问，问完才推送）。
- 4.4 理解检查等所有仓库都跑完 4.3 后只做一次，`--base` 写成 `<仓库目录名>=<基线>`、多个用逗号隔开；结论停下时所有仓库都不推送，放行时把 PR 描述行写进每个仓库的 PR。
- 4.5.3 开头的重考同样等所有仓库都修完后只做一次。

## 不得做的操作

`git push --force` / `git reset --hard` / `git checkout -- .` / 未授权合并 PR / 非 squash 策略（rebase 或 merge commit）
