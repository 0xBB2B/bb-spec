---
name: 02-guard-tests
description: 写法检查、大小检查纳入 8 个文件，「子代理报告」一致检查加上 prototype、test-webview
---
# 守护测试：写法、大小、子代理报告一致

## 目标
8 个改写过的文件被写法检查和大小检查守住，prototype、test-webview 的「子代理报告」被一致性检查守住。

## 业务规则（来源：PRD 02-rewrite-tests）
- `tests/clause-style.test.sh` 的 `REQUIRED` 名单加上这 8 个文件，检查规则和第 ② 批的 26 个文件相同：缺「用词」一节、或这一节没有"应""不得""可"三个词，失败并打印文件名；正文出现"必须""禁止""禁"、`**`、"§"、"依第 N 条"、"第 N 节"，失败并打印文件名、行号和这一行。「用词」一节到下一个任意级别的标题为止，代码块里以 `#` 开头的行不算标题。
- `tests/skill-size.test.sh` 的 `LIMITS` 加 8 项，超过就失败并打印实际字节数：
  - `bb-spec-workflow/skills/git-clone/SKILL.md|8300`
  - `bb-spec-workflow/skills/prototype/SKILL.md|9600`
  - `bb-spec-workflow/skills/test-api/SKILL.md|12700`
  - `bb-spec-workflow/skills/test-api/references/api-testcase-format.md|8300`
  - `bb-spec-workflow/skills/test-api/references/runner-ts-template.md|11400`
  - `bb-spec-workflow/skills/test-api/references/test-only-endpoints.md|9200`
  - `bb-spec-workflow/skills/test-webview/SKILL.md|12300`
  - `bb-spec-workflow/skills/test-webview/references/webview-testcase-format.md|5300`
- `tests/shared-paragraph.test.sh` 的「子代理报告」比较（现在是 `check 子代理报告 para_report revise git-push`）加上 prototype、test-webview；这两处找不到、或代码块外以 `子代理报告：` 开头的行不止一行，也失败，打印段落名和文件名。

## 涉及文件
- 修改：`tests/clause-style.test.sh`、`tests/skill-size.test.sh`、`tests/shared-paragraph.test.sh`

## 函数清单
### tests/
| 函数名 | 职责 |
|---|---|
| `REQUIRED`（clause-style） | 名单加 8 个文件 |
| `LIMITS`（skill-size） | 加 8 项上限 |
| `check 子代理报告`（shared-paragraph） | 比较名单加 prototype、test-webview |

## 协作关系
复用三个测试里已有的检查逻辑，只扩名单。

## 验证方式
- 测试入口：`bash tests/clause-style.test.sh`、`bash tests/skill-size.test.sh`、`bash tests/shared-paragraph.test.sh`，以及全量 `for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done`
- 测试输入：仓库当前文件；破坏验证在 /private/tmp 下的副本里做
- 预期结果：当前文件全部通过；下面每次破坏，对应测试失败并打印文件名（有行号的打印行号）
- [ ] 在 `test-api/references/test-only-endpoints.md` 正文里加"禁止" → clause-style 失败
- [ ] 在 `test-webview/SKILL.md` 正文里加 `**加粗**` → clause-style 失败
- [ ] 删掉 `git-clone/SKILL.md` 的 `## 用词` 标题 → clause-style 失败
- [ ] 往任一文件末尾追加内容超过上限 → skill-size 失败并打印字节数
- [ ] 改 prototype「子代理报告」里一个字 → shared-paragraph 失败
- [ ] 删掉 test-webview 的「子代理报告」一行 → shared-paragraph 失败
