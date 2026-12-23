# 答过的题，答案没变就不重考：技术决策

## 算法
### 1. 怎么判断要不要重考
- 定下的：先按文件内容找出改过的出处文件，再由 Claude 拿现在的代码核对原来的标准答案，不成立或拿不准才重考 — 用户采纳 AI 建议
- 候选：
  - 核对标准答案（AI 推荐）：行为 文件变了先核对答案，答案变了才重考；代价 由 Claude 判断，可能判错，每次要多读几处代码；适用场景 改动频繁、多数改动不影响考过的行为
  - 答对一次永久通过：行为 行为变了只告诉用户，不重考；代价 用户可能扫一眼就过，失去把关作用；适用场景 只想要提醒
  - 把答题挪到推送前最后一步：行为 仍按文件变没变重考，只是考得晚；代价 重新推送时仍会重复答题，做偏了发现得更晚；适用场景 重复只发生在同一次推送里
- 推荐理由：重复答题的根源是用"文件变没变"代替了"用户答过的行为变没变"，核对标准答案直接判断后者。
- 取代：2026-12-04.push-quiz 的「代码改没改按出处文件的内容判断，不按 commit 号」里"文件变了就退回没考"这一部分；按文件内容比较、不按 commit 号的做法继续用

## 数据结构

### [数据格式] 题目清单 `list.json` — 用户采纳 AI 建议
写在 `plugins/bb-spec-workflow/skills/quiz/references/question-list.md`「题目清单格式」。

JSON 示例里，`"branch": "feat/order-export",` 下面加三行：
```json
  "all_passed": false,
  "code_changed": false,
  "removed": [],
```
JSON 示例里，核心点的 `"withdrawn": false` 换成：
```json
      "withdrawn": false,
      "change": null
```
字段表里，`branch` 一行下面加三行，`withdrawn` 一行换成下面第四行，它下面加第五行：
```markdown
| `all_passed` | 这个分支考过并全部通过时为 `true`。每次写回 `list.json` 时，`core_points` 不为空且状态全是"通过"就写 `true`；写成 `true` 之后不改回 `false` |
| `code_changed` | 最后一轮之后本分支的代码或 PRD 改过时为 `true` |
| `removed` | 最后一轮之后去掉的核心点，没有时是空数组；每条写 `{"kind": "<同 core_points[].kind>", "name": "<核心点名字>", "location": "<删掉的位置>"}` |
| `withdrawn` | 用户在推送前门槛里撤回过这处偏差时为 `true`；这个核心点之后退回"没考"时改回 `false` |
| `change` | 最后一轮之后这个核心点的出处文件改过时，记怎么处理的，没改过是 `null`：`kept` 答案没变；`answer_changed` 答案变了或拿不准；`deviation_changed` 原来是偏差；`failed_changed` 原来是没答对；`rewritten` 原来就没考 |
```
`rounds` 一行，在末尾"`passed_after` 这一轮结束后状态为通过的核心点个数"后面接上：
```markdown
。每追加一条（选了本次跳过的也算），同时把 `code_changed` 改回 `false`、`removed` 清空、每个核心点的 `change` 改回 `null`
```
第一次运行第 7 步换成：
```markdown
7. 写 `list.json`，`rounds` 为空数组，所有核心点状态为 `untested`，`all_passed`、`code_changed` 为 `false`，`removed` 为空数组，`change` 为 `null`。
```
