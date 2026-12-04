---
name: 03-git-push-gate
description: /git-push 新增 4.4 推送前理解检查：测试后调用 /quiz，按结论停下或放行；修复后只重考受影响的；PR 描述写结果；合并后删题目清单
---
# /git-push 接入推送前理解检查

## 目标
`/git-push` 跑完全量测试后调用 `/quiz` 当推送前门槛；有偏差或答题未通过就停下；之后的修复改到核心点出处时只重考这些；PR 描述写理解检查结果；合并清理时删掉这个分支的题目清单。

## 业务规则（来源：PRD 03-push-gate、01-question-list）
- 理解检查在跑完全量测试之后、规范自查之前做。测试失败时 `/git-push` 照原样停下，不做理解检查。
- 门槛的判断（没有可出的题 / 有偏差先问「去修 / 撤回」且不给跳过 / 全部已通过直接放行 / 弹「开始答题 / 本次跳过」）都在 `/quiz` 里，`/git-push` 只看它最后一行结论：`理解检查结论：停下` 就停，`理解检查结论：放行` 就往下走。
- 规范自查交 `/revise` 修复后，如果有核心点的出处文件被这次修复改了，推送前只重考这些核心点；没改到就不再考。PR 描述按推送前最后的状态写。
- 4.6 无关发现交 `/revise` 修完后也会改代码、也会按 4.5.3 重新生成 PR 草稿。它和规范自查的修复是同一个问题（理解检查之后代码又变了），一并按"只重考受影响的"处理，否则 PR 描述写的是改之前的状态。
- PR 描述里的理解检查行只能是「推送前理解检查：通过（X/Y）」「推送前理解检查：已跳过」「推送前理解检查：没有可出的题」之一；有撤回的偏差时下面多一行「撤回偏差 N 处：<核心点名字>」。
- 多仓库工作区：所有仓库都跑完全量测试后只做一次理解检查，结果写进每个仓库的 PR 描述；理解检查停下时所有仓库都不推送。
- `/git-push` 在分支合并后清理时，删掉这个分支的题目清单。
- 用户在 2026-12-04 确认这次按 BREAKING CHANGE 提交：同样运行 `/git-push`，现在多了一道可能拦住推送的门槛。

## 涉及文件
- `plugins/bb-spec-workflow/skills/git-push/SKILL.md` — 修改
- `plugins/bb-spec-workflow/skills/git-push/references/pre-review.md` — 修改
- `plugins/bb-spec-workflow/skills/git-push/references/cleanup.md` — 修改
- `tests/push-quiz-gate.test.sh` — 新建

## 成品定义

以下段落原样落盘。

**SKILL.md frontmatter `description`**：把其中的 `→在同步后的代码上跑全量测试→` 替换为：

```text
→在同步后的代码上跑全量测试→调用 /quiz 做推送前理解检查（按 PRD 和代码改动出选择题，有未处理的偏差或答题未通过就停下，结果写进 PR 描述）→
```

**SKILL.md「概览」**：把 `→ 跑测试 →` 替换为：

```text
→ 跑测试 → **推送前理解检查**（调用 `/quiz`）→
```

**SKILL.md 新增一节**，放在 `## 4.3 跑全量测试` 一节之后、`## 4.5 分支规范自查与 PR 草稿（pre-review）` 之前：

```markdown
## 4.4 推送前理解检查

全量测试通过后，用 Skill 工具调用 `quiz`，参数 `--push --base <步骤 4 选定的基线>`。它按本分支的 PRD、代码改动和 commit 正文出选择题，考用户清不清楚这个分支实际做了什么、是不是他想要的。测试失败时不做这一步。

- 输出最后一行是 `理解检查结论：停下` → `/git-push` 停在这一步，不做 4.5 及之后的步骤，把 `/quiz` 给出的下一步转告用户。
- 输出最后一行是 `理解检查结论：放行` → 记下它上面「PR 描述里会写：」后面的内容（一到两行，第二行是「撤回偏差 N 处：…」），继续 4.5。4.5.3 把这几行写进 PR 描述。

4.4 之后又调用过 `/revise` 的（4.5.2 修违规或补测试缺口、4.6 处理无关发现），按 `references/pre-review.md` 4.5.3 开头的规则只重考受影响的核心点。
```

**SKILL.md「多仓库处理」**：在这一节现有段落后面追加一句：

```text
4.4 理解检查等所有仓库都跑完 4.3 后只做一次，`--base` 写成 `<仓库目录名>=<基线>`、多个用逗号隔开；结论停下时所有仓库都不推送，放行时把 PR 描述行写进每个仓库的 PR。
```

**pre-review.md**：在 `### 4.5.3 生成 PR 标题与描述草稿（6 段，≤ 50 行）` 标题下面、`squash 合并后` 那一段之前，插入：

```markdown
**先重考受影响的核心点**：本次 `/git-push` 在 4.4 之后调用过 `revise`（4.5.2 修违规或补测试缺口、4.6 处理无关发现），生成或重新生成草稿之前，先用 Skill 工具调用 `quiz`，参数 `--push --base <基线> --only-changed`。它只重考出处文件被这些修复改过的核心点。结论是 `理解检查结论：停下` → 停下 `/git-push`，把 `/quiz` 给出的下一步转告用户；是 `理解检查结论：放行` → 用它给出的 PR 描述行替换 4.4 记下的那几行。
```

**pre-review.md**：把 `「规范」段写本次涉及的 PRD 目录与相关项目约束（无则写"无"）；跳过了 4.5.1、4.5.2 时注明「未跑分支规范自查」。` 替换为：

```text
「规范」段写本次涉及的 PRD 目录与相关项目约束（无则写"无"）；跳过了 4.5.1、4.5.2 时注明「未跑分支规范自查」。「规范」段最后原样写 4.4 记下的理解检查结果（如「推送前理解检查：通过（10/25）」，有撤回时下一行是「撤回偏差 1 处：导出到一半失败怎么办」）。
```

**cleanup.md**：在「普通模式」的代码块第一行 `git checkout main && git pull origin main` 之前，以及「worktree 模式」的代码块第一行 `WT="$(git rev-parse --show-toplevel)"` 之后，各插入一行：

```bash
rm -rf -- "<cache_dir>/quiz/<branch>"           # 删掉这个分支的题目清单；<cache_dir> 取 bbspec-paths.sh 输出，<branch> 里的 / 换成 __
```

## 函数清单
### tests/push-quiz-gate.test.sh
| 函数名 | 职责 |
|---|---|
| `has` / `lacks` | 在 `skills/git-push/` 目录下按固定短语查有无（同 `ocr-fix-options.test.sh` 写法） |
| `order_ok` | 检查 SKILL.md 里 `## 4.3`、`## 4.4`、`## 4.5` 三个标题按这个顺序出现 |

## 协作关系
`/git-push` 用 Skill 工具调用 `quiz`（plan 02），只读它输出的最后两行。题目清单路径的规则（`<cache_dir>/quiz/<分支，/ 换成 __>/`）和 plan 02 的 SKILL.md 第 1 步一致。

## 验证方式
- 测试入口：`bash tests/push-quiz-gate.test.sh`，以及仓库现有的 `bash tests/skill-size.test.sh`、`tests/fix-scope-rules.test.sh`、`tests/script-runner-rules.test.sh`、`tests/report-limit-rules.test.sh`、`tests/section-fence-guard.test.sh`
- 测试输入：`plugins/bb-spec-workflow/skills/git-push/` 目录
- 预期结果：
- [ ] SKILL.md 有 `## 4.4 推送前理解检查`，位置在 `## 4.3` 之后、`## 4.5` 之前
- [ ] 含固定短语：`参数 \`--push --base <步骤 4 选定的基线>\``、`理解检查结论：停下`、`理解检查结论：放行`、`测试失败时不做这一步`
- [ ] 含固定短语：`--only-changed`、`4.5.2 修违规或补测试缺口、4.6 处理无关发现`
- [ ] 含固定短语：`推送前理解检查：通过（10/25）`、`撤回偏差 1 处：`
- [ ] 含固定短语：`4.4 理解检查等所有仓库都跑完 4.3 后只做一次`
- [ ] cleanup.md 两种模式的代码块里都有 `rm -rf -- "<cache_dir>/quiz/<branch>"`
- [ ] description 含 `调用 /quiz 做推送前理解检查`
- [ ] git-push/SKILL.md 不超过 12000 字节；上面列出的现有测试全部通过
