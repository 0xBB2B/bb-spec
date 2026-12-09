---
name: 02-guard-tests
description: 写法检查纳入 26 个文件并修正「用词」截止规则，每个文件各有大小上限，新增共用段落和 exec 一致的检查
---
# 守住写法、大小和共用段落

## 目标
以后有人把这 26 个文件改回旧写法、改大，或只改一处共用段落，测试会失败。

## 业务规则（来源：PRD 02-rewrite-tests）
- `tests/clause-style.test.sh` 的检查名单加上这 26 个文件（路径前缀 `plugins/bb-spec-workflow/skills/`，见下表）。名单里的文件缺「用词」一节（以 `## 用词` 开头的行），或这一节里没有同时出现"应""不得""可"，测试失败并打印文件名。
- 正文检查：去掉不算正文的部分后，出现"必须""禁止""禁"、`**`、"一律""务必""绝对""任何情况下"、"§"、"依第 N 条"、"第 N 节"（N 为阿拉伯或中文数字）任一项就失败，打印文件名、行号和这一行。不算正文的部分：「用词」一节（从 `## 用词` 那一行到下一个任意级别的标题之前，`#`、`##`、`###`、`####` 都算结束；代码块里以 `#` 开头的行不算标题，如 revise/references/brief.md 模板里的 `## 修订完成简报`）、frontmatter、代码块、行内代码、以 ❌ 或 ✅ 开头的示例行；标题算正文。现在的实现只认下一个 `## ` 标题结束「用词」，git-push 的 cleanup、create-pr、handle-pr、ocr-review、pre-review 和 revise 的 collect 这几个 references 在「用词」后面紧跟 `###` 小节，整份会被当成「用词」漏查，所以要改。
- `tests/skill-size.test.sh` 里 git-push、revise 的 12,000 字节上限和 prd 的 `PRD_LIMIT`，换成下表每个文件各自的上限；26 个文件各有一项大小检查，超过上限就失败，并打印文件名和实际字节数。
- 新增 `tests/shared-paragraph.test.sh`：拿下面 6 处和 `plugins/bb-spec-workflow/skills/exec/SKILL.md` 的同名段落逐字比较，不同就失败，打印段落名和两个文件名；这 6 处或 exec 里任何一段找不到，也失败。
  - 「跑脚本」：revise、git-push 的 SKILL.md；
  - 「调查交给子代理」：revise、prd 的 SKILL.md；
  - 「子代理报告」：revise、git-push 的 SKILL.md。
  - 段落范围按 exec 的实际写法定：「跑脚本」从 `跑脚本（测试、构建、类型检查、审查）：` 那一行到其后代码块下面那句"主窗口不得循环等待脚本结束…"为止；「调查交给子代理」从 `调查交给子代理：` 那一行到其后两个列表项为止；「子代理报告」是以 `子代理报告：` 开头的那一行。

| 文件 | 上限（字节） |
|---|---|
| `doc-update/SKILL.md` | 12,300 |
| `git-push/SKILL.md` | 11,200 |
| `git-push/references/branch.md` | 2,000 |
| `git-push/references/cleanup.md` | 3,800 |
| `git-push/references/create-pr.md` | 2,500 |
| `git-push/references/gh-account.md` | 2,800 |
| `git-push/references/handle-pr.md` | 5,700 |
| `git-push/references/ocr-review.md` | 4,600 |
| `git-push/references/pre-review.md` | 5,900 |
| `git-push/references/unrelated-findings.md` | 2,800 |
| `plan/SKILL.md` | 18,500 |
| `prd/SKILL.md` | 16,000 |
| `prd/references/repo-layout.md` | 1,900 |
| `prd/references/source-import.md` | 7,500 |
| `prd/references/templates.md` | 4,400 |
| `prd/references/write-files.md` | 5,700 |
| `quiz/SKILL.md` | 10,700 |
| `quiz/references/asking.md` | 12,300 |
| `quiz/references/question-list.md` | 9,200 |
| `revise/SKILL.md` | 11,700 |
| `revise/references/brief.md` | 3,000 |
| `revise/references/collect.md` | 1,200 |
| `revise/references/diagnose.md` | 5,900 |
| `revise/references/fix-by-type.md` | 7,300 |
| `revise/references/locate.md` | 4,100 |
| `revise/references/unrelated-findings.md` | 2,800 |

## 涉及文件
- 修改：`tests/clause-style.test.sh`、`tests/skill-size.test.sh`
- 新建：`tests/shared-paragraph.test.sh`
- 可能修改：上表 26 个文件中被新检查拦下的那几处措辞（只改措辞，不改规则意思）

## 函数清单
### tests/
| 函数名 | 职责 |
|---|---|
| （clause-style 的检查名单与「用词」截止） | 名单加 26 个文件；「用词」遇任意级别标题结束 |
| （skill-size 的每文件上限） | 按上表逐个检查字节数 |
| （shared-paragraph） | 6 处共用段落和 exec 逐字比较 |

## 协作关系
测试复用 `tests/lib/md.sh` 已有的取节、去代码块工具。

## 验证方式
- 测试入口：`bash tests/clause-style.test.sh`、`bash tests/skill-size.test.sh`、`bash tests/shared-paragraph.test.sh`，最后全量 `for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done`
- 测试输入：仓库当前文件，以及在临时副本里做的破坏
- 预期结果：当前文件全部通过；下面每次破坏都让对应测试失败并打印文件名（有行号的打印行号），恢复后通过
- [ ] 在一个 references 正文里加"禁止"；在一个 SKILL.md 正文里加 `**加粗**`；在一个文件正文里加"依第三条"；删掉 `revise/references/collect.md` 的 `## 用词` 标题；在 `git-push/references/cleanup.md`「用词」后第一个 `###` 小节里加"禁止" → clause-style 失败
- [ ] 往任一文件末尾追加内容超过上限 → skill-size 失败并打印字节数
- [ ] 改 revise「跑脚本」里一个字；改 prd「调查交给子代理」里一个字；删掉 git-push 的「子代理报告」一行；删掉 exec 的「子代理报告」一行 → shared-paragraph 失败并打印段落名和文件名
