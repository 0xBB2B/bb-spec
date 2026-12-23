> 用在 /quiz 第 2 步：题目清单的格式，第一次运行时怎么数核心点、出题，之后每次运行怎么按代码改动更新。

## 用词

- **题目清单**：文件名是 `list.json`。
- **指纹表**：`files-<仓库目录名>.tsv`，`quiz-changes.sh` 记下的本分支改过的文件的内容指纹，用来查出哪些文件变了。
- **相关仓库**：单仓库就是当前仓库；多仓库工作区是文档仓库和每个代码仓库。
- 应 = 必须做；不得 = 禁止做；可 = 允许做。

## 题目清单格式（`list.json`）

```json
{
  "version": 1,
  "branch": "feat/order-export",
  "all_passed": false,
  "code_changed": false,
  "removed": [],
  "materials": {
    "prd_dirs": ["2026-11-28.order-export"],
    "files_changed": 9,
    "insertions": 412,
    "deletions": 37,
    "commits": 6
  },
  "rounds": [
    { "date": "2026-12-04", "mode": "quiz", "asked": 3, "correct": 3, "passed_after": 3 }
  ],
  "core_points": [
    {
      "id": "cp-01",
      "name": "导出哪些订单",
      "kind": "feature",
      "status": "untested",
      "question": "运营导出「已发货」订单时，其中有一笔后来全额退款了，它会出现在导出文件里吗？",
      "answer": "不会。只导出已发货、而且没有退款记录的订单。",
      "sources": [
        { "type": "code", "repo": "order-service", "path": "export/query.go", "line": 21 },
        { "type": "prd", "path": ".bb-spec/docs/prd/2026-11-28.order-export/01-export.md", "quote": "只导出已发货、未退款的订单" },
        { "type": "commit", "sha": "8d02e17", "quote": "退款订单不进导出文件，财务另有退款报表" }
      ],
      "asked_questions": [],
      "deviation": null,
      "withdrawn": false,
      "change": null
    }
  ]
}
```

`core_points` 只存挑中的核心点，最多 3 个；没挑中的核心点不写题、不进清单。

| 字段 | 含义 |
|---|---|
| `version` | 格式版本，现在是 `1` |
| `branch` | 分支名，原样写，不替换 `/` |
| `all_passed` | 这个分支考过并全部通过时为 `true`。每次写回 `list.json` 时，`core_points` 不为空且状态全是"通过"就写 `true`；写成 `true` 之后不改回 `false` |
| `code_changed` | 最后一轮之后本分支的代码或 PRD 改过时为 `true` |
| `removed` | 最后一轮之后去掉的核心点，没有时是空数组；每条写 `{"kind": "<同 core_points[].kind>", "name": "<核心点名字>", "location": "<删掉的位置>"}` |
| `materials` | 第一次生成时的出题材料：`prd_dirs` 是用到的 PRD 目录名（没有 PRD 时是空数组），其余是代码改动的文件数、增删行数和 commit 数 |
| `rounds` | 每轮一条：`date` 日期；`mode` 是 `quiz`（单独运行）、`push`（推送前门槛）、`only-changed`（只重考受影响的）、`skipped`（选了本次跳过）之一；`asked` 这一轮出了几题（换题不算）；`correct` 这一轮答对几题（换题后答对算答对，换了 2 次题还没答对的、选了「这不是我要的」的不算）；`passed_after` 这一轮结束后状态为通过的核心点个数。每追加一条（选了本次跳过的也算），同时把 `code_changed` 改回 `false`、`removed` 清空、每个核心点的 `change` 改回 `null` |
| `core_points[].id` | `cp-` 加两位以上序号，生成后不变，新补进的接着往后编 |
| `core_points[].name` | 核心点的名字，用一句白话说考的是什么，如"导出到一半失败怎么办" |
| `core_points[].kind` | `feature` 功能点、`algorithm` 算法点、`branch` 分支判断点 |
| `core_points[].status` | `untested` 没考、`passed` 通过、`failed` 没答对、`deviation` 偏差 |
| `question` / `answer` | 这个核心点的主题目、标准答案。选项在出题时现编，不存 |
| `sources` | 出处，至少一条。`code` 写仓库目录名、相对仓库根的路径和行号；`prd` 写相对文档仓库根的路径和原句；`commit` 写 commit 号和正文原句 |
| `asked_questions` | 这个核心点出过的每道题的题干原文，换题时用来避免重复 |
| `deviation` | 不是偏差时为 `null`；是偏差时写 `{"question_no": 3, "user_choice": "<用户选的答案>", "destination": "revise" 或 "prd", "reason": "<去向的理由，四种之一>"}` |
| `withdrawn` | 用户在推送前门槛里撤回过这处偏差时为 `true`；这个核心点之后退回"没考"时改回 `false` |
| `change` | 最后一轮之后这个核心点的出处文件改过时，记怎么处理的，没改过是 `null`：`kept` 答案没变；`answer_changed` 答案变了或拿不准；`deviation_changed` 原来是偏差；`failed_changed` 原来是没答对；`rewritten` 原来就没考 |

## 第一次运行：生成题目清单

`list.json` 不存在时生成。

1. 收集材料：
   - PRD：运行 `${CLAUDE_PLUGIN_ROOT}/scripts/branch-prds.sh <基线>`；多仓库工作区对每个代码仓库各跑一次 `branch-prds.sh <这个仓库的基线> <仓库目录>`，结果合并去重。`new=` 和 `merged=` 行的目录都读（在 `prd_dir` 下），读 OVERVIEW 和全部子文档；目录里有 TECH.md 时也读，它记的是技术决策，不是子需求。一个都没有时出题材料写"没有 PRD"。
   - 代码改动：`git diff --stat <基线>...HEAD` 和 `git diff <基线>...HEAD`；多仓库工作区对每个代码仓库各跑一次。
   - commit 正文：`git log <基线>..HEAD --format='%h %s%n%b'`。
   - 不读 plan，也不从 git 历史里取回 plan。plan 只是"打算怎么做"，代码可能偏离它。
2. 数核心点，分三类：
   - 功能点：PRD 里每条 P0 用户故事算一个；
   - 算法点：代码改动里每段新增或改过的计算、排序、匹配、判定规则算一个；
   - 分支判断点：代码改动里每个新增的分支判断（满足什么条件走哪条路），以及出错时怎么处理，各算一个。
   函数名、文件名、文案措辞、配置值、文档改动都不算核心点。一个功能点和某个算法点或分支判断点考的是同一件事时，只算一个，归到功能点。
3. 数不出任何核心点（比如这次只改了文档措辞）→ 不生成清单，告诉用户"没有可出的题"和原因。
4. 挑核心点：从数出的核心点里挑出要出题的，最多 3 个：
   - 功能点、算法点、分支判断点每类挑 1 个，挑"做错了用户损失最大"的那个；
   - 某一类没有核心点时，空出的名额从剩下没挑中的核心点里挑最重要的补上，不限类别；
   - 全部核心点不到 3 个时全部挑中；
   - 给每个挑中的核心点写一句"为什么挑它"，只写这处关系到谁、影响多大，不写系统怎么做。
   数出的总数、各类个数、哪个是补位的、"为什么挑它"只用在这次的开头说明里，不写进 `list.json`。
5. 出主题目：每个挑中的核心点写一道题，考"某个具体场景下系统会怎么做"：先写一个具体场景（谁、在什么情况下、做了什么），再问系统会怎么做。
6. 写标准答案：标准答案以本分支当前的代码为准。代码和 PRD 不一致时，标准答案按代码写，答错讲解的依据段写明 PRD 怎么写的。每个标准答案至少附一处出处：代码写 `文件:行号`，规格写 PRD 原句，原因写 commit 正文原句。多仓库工作区的代码出处写成 `仓库名/文件:行号`。写出处前先按行号读一遍那段代码，确认和答案一致。
7. 写 `list.json`，`rounds` 为空数组，所有核心点状态为 `untested`，`all_passed`、`code_changed` 为 `false`，`removed` 为空数组，`change` 为 `null`。
8. 记指纹：写完 `list.json` 之后，对每个相关仓库运行 `${CLAUDE_SKILL_DIR}/scripts/quiz-changes.sh <仓库目录> <这个仓库的基线> <cache_dir>/quiz/<分支>/files-<仓库目录名>.tsv --write`。先写清单、后写指纹：两步之间被打断时，下次运行还能查出变化。

## 之后每次运行：按代码改动更新

`list.json` 已存在时，不重新数核心点，只按代码改动更新。

先补字段：清单里没有 `all_passed`（旧版本生成的）时，`core_points` 不为空且状态全是"通过"就写 `true`，否则写 `false`；没有 `code_changed` 时写 `false`，没有 `removed` 时写空数组，没有 `change` 时写 `null`。

再看清单里的核心点个数：超过 3 个（旧版本生成的）时，按第一次运行第 4 步的挑选规则从清单里的核心点中留 3 个，留下的保持原来的状态，其余从清单里删掉，写回 `list.json`。

1. 对每个相关仓库运行 `quiz-changes.sh`（先不带 `--write`），收集 `changed`、`new`、`gone` 三类文件。三类都为 0 → 清单不用更新，跳到第 6 步；否则 `code_changed` 写 `true`。按文件内容比较，不按 commit 号比较：rebase 之后文件内容没变，就不会出现在 `changed` 里。
2. 处理出处文件改过的核心点，即 `sources` 里有 `code` 或 `prd` 出处落在这三类文件上的核心点。逐个读现在的代码，取第一条成立的：
   ```
   对应的代码已经删掉、场景已经不存在的核心点，从清单里去掉 → 在 `removed` 里追加一条
   状态是"偏差"或"没答对" → 退回"没考"，不核对答案；`change` 写 `deviation_changed` 或 `failed_changed`
   状态是"没考"           → 仍是"没考"，按退回"没考"的写法重写题目；`change` 是 `null` 时写 `rewritten`，已有值就保留
   状态是"通过"           → 按 `question` 的场景走一遍现在的代码，核对原来的 `answer`：
       仍然成立       → 保持"通过"，`change` 写 `kept`；`question`、`answer`、`withdrawn` 不变，`sources` 改成现在的位置和原句
       不成立或拿不准 → 退回"没考"，`change` 写 `answer_changed`
   ```
   答案成不成立只看现在的代码：PRD 措辞变了、代码做法没变，仍然成立。
   退回"没考"的写法：状态改为 `untested`，`deviation` 改为 `null`，`withdrawn` 改为 `false`，`asked_questions` 清空，按现在的代码重新写主题目、标准答案和出处。
3. 补挑：`all_passed` 为 `true` 时跳过这一步。第 2 步每去掉一个，按第一次运行第 4 步的规则补挑一个：按第一次运行第 1 步重新收集材料，优先挑和去掉的那个同一类的核心点，不能和清单里已有的重复；补进的状态为 `untested`，`id` 接着往后编，题目和标准答案照第一次运行第 5、6 步写。现在的改动里挑不出就不补。
4. 补进：`all_passed` 为 `true` 时跳过这一步，只在清单不到 3 个核心点时做。读 `changed` 和 `new` 文件里本分支的改动（`git diff <基线>...HEAD -- <文件>`），按第一次运行第 2 步的规则找出清单里还没有的核心点，再按第 4 步的挑选规则补到 3 个为止，状态为 `untested`，`id` 接着往后编，题目和标准答案照第一次运行第 5、6 步写。PRD 文件出现在 `changed` 或 `new` 里时，同样检查有没有新的 P0 用户故事。清单已有 3 个时跳过这一步。
5. 先写回 `list.json`，再对每个相关仓库带 `--write` 运行一次 `quiz-changes.sh`，更新指纹表。顺序不得反：先更新指纹再被打断，下次就查不出这些变化了。
6. 记下这次退回"没考"、保持通过、补挑或补进、去掉的核心点，写给用户的说明要用。
