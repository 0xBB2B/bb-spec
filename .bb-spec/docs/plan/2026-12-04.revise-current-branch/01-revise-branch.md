---
name: 01-revise-branch
description: 把 revise 定位修复现场改成按点名分支、当前窗口分支、已合入代码选修复分支，都没有时停下
---
# /revise 选修复分支

## 目标
用户直接运行 `/revise` 时，只在点名分支或当前窗口分支上修，问题出在已合入 main 的代码时先开新分支；比 main 多出提交的其他分支不列成候选。

## 业务规则（来源：PRD 01-revise-branch）
- 当前窗口分支：本次对话里 Claude 最后处理过的功能分支（main、master 以外）；改过文件、提交过代码，或对话一开始所在目录就在这个分支上都算；本地已删掉的不算。
- C1：点名分支 → 只在它上面修，开头写「修复分支：<分支>（用户指定）」；本地没有就说明原因后停下。
- C2：没点名、有当前窗口分支、问题和它的改动有关 → 在它上面修，开头写「修复分支：<分支>（当前窗口分支）」；处理过多个分支取最后一个；不弹窗问分支。
- C3：没点名、问题出在 main 上已合入的代码、和当前窗口分支无关（或没有当前窗口分支）→ 先开新分支再修，开头写明修复分支和原因；不在 main 工作区直接改代码。
- C4：没点名、问题和当前窗口分支无关（或没有）、main 上也找不到 → 停下不改代码；没有当前窗口分支时输出"当前窗口没有处理过的分支，可以直接说出要修的分支名"，有时输出"这个问题和当前窗口分支 <分支> 无关，main 上也没找到相关代码，可以直接说出要修的分支名"。
- C5：不点名时，比 main 多出提交但不是当前窗口分支的分支不出现在任何候选、弹窗和输出里。
- C6：要修的分支有 worktree → 全部在该 worktree 里做；没有 worktree、当前目录又不在它上面：主仓库且工作区干净 → 先切过去并输出「已切到 <分支>，修完后主仓库目录会停在这个分支上」；否则说明原因后停下，不切换、不改代码。
- C7：被 `/exec`、`/git-push` 调用时就地修，不重新选分支。
- 约束：`revise/SKILL.md` ≤ 12000 字节（现 11945），规则正文只放 `references/locate.md`。

## 涉及文件
- `plugins/bb-spec-workflow/skills/revise/references/locate.md` — 修改
- `plugins/bb-spec-workflow/skills/revise/SKILL.md` — 修改
- `tests/revise-branch-rules.test.sh` — 新建
- `tests/push-branch-rules.test.sh` — 修改（它断言 locate.md 含「通常停在 main」，这句随本次改写消失，去掉对 locate.md 的这项检查）

## 成品定义
规程文本，不是技术变更。exec 原样落盘。

**A. locate.md**：把第 3 行 `**先定位修复现场（worktree 感知）**：…` 起，到第 7 行 `- **问题针对 main 上已合入的代码** → …**禁止直接在 main 工作区改代码**` 为止的整段替换为下面内容；之后的「现场确定后，在**该目录**下运行…」段不动：

```markdown
**先定位修复现场**：被 `/exec`、`/git-push` 调用时，调用方已经在要修的分支目录里，就地修，跳过下面的选择。用户直接运行 `/revise` 时，先跑 `git branch --show-current` + `git worktree list --porcelain`，再按下面选修复分支。

**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）。在上面改过文件、提交过代码，或对话一开始所在的目录就在这个分支上，都算处理过；已删掉的分支不算。

按顺序取第一条成立的：

1. 用户点名了分支 → 在它上面修，开头输出「修复分支：<分支>（用户指定）」；本地没有就说明原因后停下。
2. 有当前窗口分支，且问题和它的改动有关 → 在它上面修，开头输出「修复分支：<分支>（当前窗口分支）」；处理过多个分支时取最后一个。
3. 问题出在 main 上已合入的代码里 → 属新修复任务，按 git-workflow 先确定开分支方式再动手，开头输出「修复分支：<新分支>（问题出在已合入 main 的代码）」，有当前窗口分支时括号里写成「（问题出在已合入 main 的代码，和当前窗口分支无关）」；**禁止直接在 main 工作区改代码**。
4. 都不成立 → 停下，不改代码：没有当前窗口分支时输出「当前窗口没有处理过的分支，可以直接说出要修的分支名。」；有当前窗口分支时输出「这个问题和当前窗口分支 <分支> 无关，main 上也没找到相关代码，可以直接说出要修的分支名。」

只按这四条选，不把别的分支列成候选、不在输出里提到，不用 AskUserQuestion 问在哪个分支修。要修的分支在 `git worktree list --porcelain` 里有 worktree 时，后续读资产、修代码、跑测试、commit **全部在该 worktree 内执行**（`cd` 进去或全程用其绝对路径）。没有 worktree、当前目录又不在它上面时：当前目录是主仓库且工作区干净 → 先 `git switch <分支>`，输出「已切到 <分支>，修完后主仓库目录会停在这个分支上」；否则停下，说明原因（工作区有未提交的改动，或当前目录是别的分支的 worktree），不切换、不改代码。
```

**B. revise/SKILL.md**（两处，其余字不动）：
- frontmatter description：`启动先 worktree 感知定位修复现场（主仓库停在 main 时自动定位到进行中的 worktree）` → `启动先定位修复现场（默认当前窗口分支，用户点名才换）`
- 步骤 1 正文：`定位修复现场（找到进行中的 worktree），` → `定位修复现场（默认当前窗口分支，用户点名才换），`

**C. tests/push-branch-rules.test.sh**：`[定位现场说明不假定主仓库一定在 main]` 分组的 `for f in …` 循环里去掉 `plugins/bb-spec-workflow/skills/revise/references/locate.md`，只留 plan、exec 两个文件。

## 函数清单
### tests/revise-branch-rules.test.sh
| 函数名 | 职责 |
|---|---|
| `has` | revise skill 目录里能找到给定原文则记通过 |
| `lacks` | revise skill 目录里找不到给定原文则记通过 |

## 协作关系
写法照 `tests/push-branch-rules.test.sh`：`set -euo pipefail`、`ROOT`、pass/fail 计数、分组 echo、结尾打印并在失败时 exit 1。CI 用 `for t in tests/*.sh` 自动跑到它。

## 验证方式
- 测试入口：`bash tests/revise-branch-rules.test.sh`；回归 `bash tests/push-branch-rules.test.sh`、`bash tests/skill-size.test.sh`、`bash tests/validate.sh`
- 测试输入：`plugins/bb-spec-workflow/skills/revise/` 目录
- 预期结果（逐字原文）：
- [ ] 含 ``被 `/exec`、`/git-push` 调用时，调用方已经在要修的分支目录里，就地修``（C7）
- [ ] 含 `**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）`、`都算处理过；已删掉的分支不算。`
- [ ] 含 `开头输出「修复分支：<分支>（用户指定）」；本地没有就说明原因后停下。`（C1）
- [ ] 含 `有当前窗口分支，且问题和它的改动有关 → 在它上面修，开头输出「修复分支：<分支>（当前窗口分支）」；处理过多个分支时取最后一个。`（C2）
- [ ] 含 `开头输出「修复分支：<新分支>（问题出在已合入 main 的代码）」`、`**禁止直接在 main 工作区改代码**`（C3）
- [ ] 含 `没有当前窗口分支时输出「当前窗口没有处理过的分支，可以直接说出要修的分支名。」`、`有当前窗口分支时输出「这个问题和当前窗口分支 <分支> 无关，main 上也没找到相关代码，可以直接说出要修的分支名。」`、`按顺序取第一条成立的`（C4、C3）
- [ ] 含 `不把别的分支列成候选、不在输出里提到，不用 AskUserQuestion 问在哪个分支修`（C5）
- [ ] 含 `**全部在该 worktree 内执行**`、`当前目录是主仓库且工作区干净 → 先 \`git switch <分支>\``、`工作区有未提交的改动`、`输出「已切到 <分支>，修完后主仓库目录会停在这个分支上」`、`当前目录是别的分支的 worktree），不切换、不改代码。`（C6）
- [ ] 不含 `或分支领先 main`、`多棵候选 → AskUserQuestion 让用户选`、`自动定位到进行中的 worktree`、`找到进行中的 worktree`
- [ ] revise/SKILL.md frontmatter description 含 `启动先定位修复现场（默认当前窗口分支，用户点名才换）`
- [ ] revise/SKILL.md ≤ 12000 字节；push-branch-rules、validate 照常通过
