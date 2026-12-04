> 用在 /quiz 第 2 步：题目清单的格式，第一次运行时怎么数核心点、出题，之后每次运行怎么按代码改动更新。

## 题目清单格式（`list.json`）

```json
{
  "version": 1,
  "branch": "feat/order-export",
  "materials": {
    "prd_dirs": ["2026-11-28.order-export"],
    "files_changed": 9,
    "insertions": 412,
    "deletions": 37,
    "commits": 6
  },
  "rounds": [
    { "date": "2026-12-04", "mode": "quiz", "asked": 10, "passed_after": 10 }
  ],
  "core_points": [
    {
      "id": "cp-01",
      "name": "导出哪些订单",
      "kind": "feature",
      "status": "untested",
      "question": "运营导出「已发货」订单时，其中有一笔后来全额退款了，它会出现在导出文件里吗？",
      "answer": "不会。只导出已发货、而且没有退款记录的订单。",
      "explanation": "查询先按状态筛出已发货的订单，再排除有退款记录的。",
      "sources": [
        { "type": "code", "repo": "order-service", "path": "export/query.go", "line": 21 },
        { "type": "prd", "path": ".bb-spec/docs/prd/2026-11-28.order-export/01-export.md", "quote": "只导出已发货、未退款的订单" },
        { "type": "commit", "sha": "8d02e17", "quote": "退款订单不进导出文件，财务另有退款报表" }
      ],
      "asked_questions": [],
      "deviation": null,
      "withdrawn": false
    }
  ]
}
```

| 字段 | 含义 |
|---|---|
| `version` | 格式版本，现在是 `1` |
| `branch` | 分支名，原样写，不替换 `/` |
| `materials` | 第一次生成时的出题材料：`prd_dirs` 是用到的 PRD 目录名（没有 PRD 时是空数组），其余是代码改动的文件数、增删行数和 commit 数 |
| `rounds` | 每轮一条：`date` 日期；`mode` 是 `quiz`（单独运行）、`push`（推送前门槛）、`only-changed`（只重考受影响的）、`skipped`（选了本次跳过）之一；`asked` 这一轮出了几题（换题不算）；`passed_after` 这一轮结束后状态为通过的核心点个数 |
| `core_points[].id` | `cp-` 加两位以上序号，生成后不变，新补进的接着往后编 |
| `core_points[].name` | 核心点的名字，用一句白话说考的是什么，如"导出到一半失败怎么办" |
| `core_points[].kind` | `feature` 功能点、`algorithm` 算法点、`branch` 分支判断点 |
| `core_points[].status` | `untested` 没考、`passed` 通过、`failed` 没答对、`deviation` 偏差 |
| `question` / `answer` / `explanation` | 这个核心点的主题目、标准答案、一两句解析。选项在出题时现编，不存 |
| `sources` | 出处，至少一条。`code` 写仓库目录名、相对仓库根的路径和行号；`prd` 写相对文档仓库根的路径和原句；`commit` 写 commit 号和正文原句 |
| `asked_questions` | 这个核心点出过的每道题的题干原文，换题时用来避免重复 |
| `deviation` | 不是偏差时为 `null`；是偏差时写 `{"question_no": 3, "user_choice": "<用户选的答案>", "destination": "revise" 或 "prd", "reason": "<去向的理由，三种之一>"}` |
| `withdrawn` | 用户在推送前门槛里撤回过这处偏差时为 `true`；这个核心点之后因代码改动退回"没考"时改回 `false` |

## 第一次运行：生成题目清单

`list.json` 不存在时生成。

1. **收集材料**：
   - PRD：运行 `${CLAUDE_PLUGIN_ROOT}/scripts/branch-prds.sh <基线>`；多仓库工作区对每个代码仓库各跑一次 `branch-prds.sh <这个仓库的基线> <仓库目录>`，结果合并去重。`new=` 和 `merged=` 行的目录都读（在 `prd_dir` 下），读 OVERVIEW 和全部子文档。一个都没有时出题材料写"没有 PRD"。
   - 代码改动：`git diff --stat <基线>...HEAD` 和 `git diff <基线>...HEAD`；多仓库工作区对每个代码仓库各跑一次。
   - commit 正文：`git log <基线>..HEAD --format='%h %s%n%b'`。
   - 不读 plan，也不从 git 历史里取回 plan。plan 只是"打算怎么做"，代码可能偏离它。
2. **数核心点**，分三类：
   - 功能点：PRD 里每条 P0 用户故事算一个；
   - 算法点：代码改动里每段新增或改过的计算、排序、匹配、判定规则算一个；
   - 分支判断点：代码改动里每个新增的分支判断（满足什么条件走哪条路），以及出错时怎么处理，各算一个。
   函数名、文件名、文案措辞、配置值、文档改动都不算核心点。一个功能点和某个算法点或分支判断点考的是同一件事时，只算一个，归到功能点。
3. **出主题目**：每个核心点写一道题，考"某个具体场景下系统会怎么做"：先写一个具体场景（谁、在什么情况下、做了什么），再问系统会怎么做。
4. **写标准答案**：标准答案以本分支当前的代码为准。代码和 PRD 不一致时，标准答案按代码写，解析里写明 PRD 怎么写的。每个标准答案至少附一处出处：代码写 `文件:行号`，规格写 PRD 原句，原因写 commit 正文原句。多仓库工作区的代码出处写成 `仓库名/文件:行号`。写出处前先按行号读一遍那段代码，确认和答案一致。
5. **数不出任何核心点**（比如这次只改了文档措辞）→ 不生成清单，告诉用户"没有可出的题"和原因。
6. 先 `mkdir -p <cache_dir>/quiz/<分支>`，再写 `list.json`，`rounds` 为空数组，所有核心点状态为 `untested`。
7. **记指纹**：写完 `list.json` 之后，对每个相关仓库（单仓库就是当前仓库；多仓库工作区是文档仓库和每个代码仓库）运行 `${CLAUDE_SKILL_DIR}/scripts/quiz-changes.sh <仓库目录> <这个仓库的基线> <cache_dir>/quiz/<分支>/files-<仓库目录名>.tsv --write`。先写清单、后写指纹：两步之间被打断时，下次运行还能查出变化。

## 之后每次运行：按代码改动更新

`list.json` 已存在时，不重新数核心点，只按代码改动更新。

1. 对每个相关仓库运行 `quiz-changes.sh`（先不带 `--write`），收集 `changed`、`new`、`gone` 三类文件。三类都为 0 → 清单不用更新，跳到第 6 步。
2. **退回"没考"**：`sources` 里有 `code` 或 `prd` 出处落在 `changed` 或 `gone` 文件上的核心点，状态改为 `untested`，`deviation` 改为 `null`，`withdrawn` 改为 `false`，`asked_questions` 清空。按现在的代码重新写主题目、标准答案、解析和出处。按文件内容比较，不按 commit 号比较：rebase 之后文件内容没变，就不会出现在 `changed` 里。
3. **去掉**：第 2 步里，对应的代码已经删掉、场景已经不存在的核心点，从清单里去掉，记下名字和原因。
4. **补进**：读 `changed` 和 `new` 文件里本分支的改动（`git diff <基线>...HEAD -- <文件>`），按第一次运行第 2 步的规则找出清单里还没有的核心点，补进清单，状态为 `untested`，`id` 接着往后编，题目和标准答案照第一次运行第 3、4 步写。PRD 文件出现在 `changed` 或 `new` 里时，同样检查有没有新的 P0 用户故事。
5. 先写回 `list.json`，再对每个相关仓库带 `--write` 运行一次 `quiz-changes.sh`，更新指纹表。顺序不能反：先更新指纹再被打断，下次就查不出这些变化了。
6. 记下这次退回"没考"、补进、去掉的核心点名字，开头说明要用。
