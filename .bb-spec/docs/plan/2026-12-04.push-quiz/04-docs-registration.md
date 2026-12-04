---
name: 04-docs-registration
description: 五份 README、插件描述、marketplace 描述登记 /quiz；README 结构测试的命令表加 /quiz
---
# 登记 /quiz

## 目标
用户在 README 和插件描述里能看到 `/quiz` 是什么、什么时候用，以及 `/git-push` 测试后会做推送前理解检查。

## 业务规则（来源：PRD OVERVIEW、AGENTS.md 项目约束）
- 新增 `/quiz` 理解检查：按本分支 PRD、代码改动和 commit 正文出选择题，考"某个场景下系统会怎么做"；可以多次运行分批考完；`/git-push` 跑完全量测试后自动调用，有未处理的偏差或答题未通过就不推送，结果写进 PR 描述。
- 项目约束：五份 README（`README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md`）章节结构和内容保持一致，改一份时其余四份在同一次改动里一起改。
- `site/` 介绍主页不在本次范围内。

## 涉及文件
- `README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md` — 修改
- `plugins/bb-spec-workflow/.claude-plugin/plugin.json` — 修改（只改 `description`）
- `.claude-plugin/marketplace.json` — 修改（只改 bb-spec-workflow 那一项的 `description`）
- `tests/readme-structure.test.sh` — 修改

## 成品定义

`README.md`（简体）改四处，原样落盘；其余四份 README 在相同位置写同样的内容，译成各自的语言，要点条数和结构完全一样。

1. 「日常要手动敲的 6 条命令」改成「日常要手动敲的 7 条命令」，命令表在 `/git-push` 那一行后面加一行：

```markdown
| `/quiz` | 按本分支 PRD 和代码改动出选择题，考你清不清楚这个分支实际做了什么、是不是你要的;答错时你选是自己没看懂,还是 AI 做偏了;可以多跑几次分批考完 | 推送前想确认 AI 做的就是你要的;`/git-push` 测试后也会自动考一轮 |
```

2. 「核心流水线」代码块里，在 `(可选) /test-webview · /test-api` 那一段之后、`/revise(随时介入` 那一行之前，插入一段（前后各留一个空行）：

```text
 /quiz(随时自测)— 按 PRD 和代码改动出选择题,答错分清是没看懂还是 AI 做偏了
        /git-push 跑完测试后自动考一轮,有没处理的偏差或没答对就不推送
```

3. `- **`/git-push`**` 条目 `<details>` 里，第一个要点之前加一条：

```markdown
  - 全量测试通过后调用 `/quiz` 做**推送前理解检查**:有你标过、还没处理的偏差或这一轮没答对就停下;偏差可以选去修,或撤回、接受现在的做法,撤回的写进 PR 描述;可以选「本次跳过」(有没处理的偏差时不给跳过);结果写进 PR 描述,如「推送前理解检查:通过(10/25)」
```

4. 阶段一览里，`- **`/git-push`**` 条目整段之前，新增一个条目（`<details>` 前 3 条要点，`<details>` 里 2 条）：

```markdown
- **`/quiz`** — 理解检查:用选择题确认你清楚这个分支实际做了什么、是不是你要的。
  - 出题材料只有本分支 PRD、代码改动和 commit 正文;标准答案取自实际代码,附 `文件:行号` 或 PRD 原句
  - 答错时你自己选:「我理解错了」换一道题再答(同一处最多换 2 次),「这不是我要的」记成偏差,给出 `/revise` 或 `/prd` 去向
  - 核心点只数一次、存成题目清单,每轮最多 10 题,多跑几次就能考完;代码改了只重考受影响的
  <details><summary>更多细节</summary>

  - 题目清单存在本地缓存目录,不进 git;代码改没改按文件内容比较,rebase 不会让进度丢失
  - 拦不住你自己去翻清单文件或另问 AI,它只是提醒你去弄懂,不是强制

  </details>
```

`plugin.json` 的 `description`：把 `→ revise 修订 → git-push` 替换为：

```text
→ revise 修订 → quiz 推送前理解检查（按 PRD 和代码改动出选择题，答错分清是没看懂还是 AI 做偏了）→ git-push
```

`marketplace.json` bb-spec-workflow 的 `description`：把 `、revise、git-push、` 替换为：

```text
、revise、quiz（推送前理解检查）、git-push、
```

`tests/readme-structure.test.sh`：`COMMANDS` 列表在 `"/git-push"` 后面加 `"/quiz"`。

## 函数清单
无新函数。

## 协作关系
`tests/readme-structure.test.sh` 按 `COMMANDS` 检查五份 README 的阶段一览都有这个命令条目、`<details>` 前不超过 3 条要点、五份要点总数一致。

## 验证方式
- 测试入口：`bash tests/readme-structure.test.sh`、`bash tests/validate.sh`
- 测试输入：五份 README、两个 json 文件
- 预期结果：
- [ ] 五份 README 的阶段一览都有 `/quiz` 条目，`<details>` 前 3 条要点、总共 5 条
- [ ] 五份 README 的 `/git-push` 条目要点总数一致（各多 1 条）
- [ ] 五份 README 的命令表都有 `/quiz` 一行，命令数写成 7
- [ ] `plugin.json`、`marketplace.json` 仍是合法 JSON，description 含 `quiz`
- [ ] `readme-structure.test.sh`、`validate.sh` 全部通过
