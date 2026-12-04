---
name: 01-git-push-branch
description: 把 git-push 第 2 节改成按点名分支、当前窗口分支选，都没有时停下，不列候选
---
# /git-push 选分支

## 目标
`/git-push` 只推用户点名的分支或当前窗口分支，不再把比 main 多出提交的其他分支列成候选来问。

## 业务规则（来源：PRD 01-git-push-branch）
- 当前窗口分支：本次对话里 Claude 最后处理过的功能分支（main、master 以外）；在上面改过文件、提交过代码，或对话一开始所在的目录就在这个分支上，都算处理过。
- C1：用户在参数或消息里点名了分支 → 只处理它，开头输出「推送分支：<分支>（用户指定）」。
- C2：没有点名、有当前窗口分支 → 只处理它，开头输出「推送分支：<分支>（当前窗口分支）」；不弹窗问推哪个分支。
- C3：处理过多个分支时取最后处理的那个。
- C4：要处理的分支有 worktree 时，后面所有步骤在该 worktree 目录执行，按 worktree 模式清理。
- C5：不点名时，比 main 多出提交但不是当前窗口分支的分支（如 deploy），不出现在任何候选、弹窗和输出里。
- C6：没点名、没有当前窗口分支、当前目录在 main/master 且工作区有未提交的改动 → 先从 main 开新分支再继续。
- C7：没点名、没有当前窗口分支、当前目录在 main/master 且工作区干净 → 输出"当前窗口没有处理过的分支"和"可以直接说出要推的分支名"后停下；不列候选、不新建分支、不提交、不推送。
- 非目标：选仓库、选 PR 合并到 origin 还是 upstream 的提问保持原样。

## 涉及文件
- `plugins/bb-spec-workflow/skills/git-push/SKILL.md` — 修改
- `tests/push-branch-rules.test.sh` — 新建

## 成品定义
这是规程文本，不是技术变更。exec 原样落盘。

**A. SKILL.md 第 2 节**：把从 `## 2. 确认分支（worktree 感知）` 到 `- **无任何就绪 worktree** → …再继续。` 这一段（含 `git worktree list --porcelain` / `git rev-list --count main..<branch>` 代码块）整段替换为下面内容；其后的「**worktree 模式标志**」段保持不变：

```markdown
## 2. 确认分支

**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）。在上面改过文件、提交过代码，或对话一开始所在的目录就在这个分支上，都算处理过。

按顺序取第一条成立的：

1. 用户在参数或消息里点名了分支 → 处理它，开头输出「推送分支：<分支>（用户指定）」。
2. 有当前窗口分支 → 处理它，开头输出「推送分支：<分支>（当前窗口分支）」；处理过多个分支时取最后一个。
3. 当前目录在 main/master，工作区有未提交的改动 → 先从 main 开新分支再继续。
4. 都不成立 → 输出「当前窗口没有处理过的分支，可以直接说出要推的分支名。」，然后停下：不新建分支、不提交、不推送。

只按这四条选，不把别的分支列成候选，不用 AskUserQuestion 问推哪个分支。要处理的分支在 `git worktree list --porcelain` 里有 worktree 时，步骤 3-8 全部在该 worktree 目录执行（`cd` 进去，或全程 `git -C <worktree>`）；没有时在当前目录执行，当前分支不是它就先 `git switch <分支>`。
```

**B. SKILL.md frontmatter description**：`确认分支（worktree 模式自动定位目标分支）` 改成 `确认分支（默认当前窗口分支，用户点名才换）`，其余字不动。

**C. SKILL.md 开头流程行（第 11 行附近）**：`确认分支（worktree 模式自动定位目标）` 改成 `确认分支（默认当前窗口分支）`，其余字不动。

**D. 参数节**：`## 参数` 下现有那句之后加一句：`也可以点名分支：`/git-push <分支名>`，或在消息里说"推 <分支名>"。`

## 函数清单
### tests/push-branch-rules.test.sh
| 函数名 | 职责 |
|---|---|
| `has` | git-push 目录里能找到给定原文则记通过，否则记失败 |
| `lacks` | git-push 目录里找不到给定原文则记通过，否则记失败 |

## 协作关系
测试脚本照 `tests/push-quiz-gate.test.sh` 的写法：`set -euo pipefail`、`ROOT` 取仓库根、`pass`/`fail` 计数，结尾打印通过/失败数，有失败时退出码非 0。CI 用 `for t in tests/*.sh` 自动跑到它。

## 验证方式
- 测试入口：`bash tests/push-branch-rules.test.sh`，以及 `bash tests/skill-size.test.sh`、`bash tests/push-quiz-gate.test.sh`
- 测试输入：仓库里的 `plugins/bb-spec-workflow/skills/git-push/` 目录
- 预期结果：
- [ ] 含原文 `## 2. 确认分支`、`**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）`（定义、C3）
- [ ] 含 `开头输出「推送分支：<分支>（用户指定）」`（C1）、`开头输出「推送分支：<分支>（当前窗口分支）」`、`处理过多个分支时取最后一个`（C2、C3）
- [ ] 含 `工作区有未提交的改动 → 先从 main 开新分支再继续`（C6）、`输出「当前窗口没有处理过的分支，可以直接说出要推的分支名。」`、`不新建分支、不提交、不推送`（C7）
- [ ] 含 `不把别的分支列成候选，不用 AskUserQuestion 问推哪个分支`（C5）、`步骤 3-8 全部在该 worktree 目录执行`（C4）
- [ ] 不含旧原文 `列出让用户选推哪棵`、`就绪 worktree`、`git rev-list --count main..<branch>`、`worktree 模式自动定位目标`
- [ ] description 含 `确认分支（默认当前窗口分支，用户点名才换）`
- [ ] `skill-size.test.sh` 通过（git-push/SKILL.md ≤ 12000 字节），`push-quiz-gate.test.sh` 照常通过
