---
name: 01-place-skills
description: 15 个约束类 SKILL.md 换成已批准的新版草稿，新增条文式写法检查和 15 个字节上限
---
# 落盘 15 个新版 skill，并加上写法和大小检查

## 目标
15 个约束类 skill 换成新版：只剩项目取舍，用条文式写法；测试能拦住写法退回旧样、文件变大、「用词」一节被删。

## 业务规则（来源：PRD 01-rewrite-skills、02-rewrite-tests）
- 新版正文开头有 `## 用词` 一节，里面说明"应 = 必须做、不得 = 禁止做、可 = 允许做"；正文表示必须和禁止只用"应""不得"。
- 以下地方不算正文、不查禁用词：「用词」一节、frontmatter（文件开头两行 `---` 之间）、代码块（``` 之间）、行内代码（反引号之间）、以 ❌ 或 ✅ 开头的行。
- 正文里不得出现：
  - "必须""禁止""禁"；
  - `**`；
  - "§"；
  - "依第 N 条""第 N 节"（N 为阿拉伯数字或中文数字一二三四五六七八九十百）。
- 检查范围：`plugins/` 下所有含 `## 用词` 行的 `.md` 文件，以及下面 15 个文件（不论有没有 `## 用词`）。这 15 个文件缺 `## 用词` 一节，或这一节里没有同时出现"应""不得""可"三个词，就算失败。不在这 15 个里、也没有 `## 用词` 的文件不检查。
- 失败时打印：文件路径、行号、这一行内容（缺「用词」时只打印文件路径）。
- 15 个文件的字节上限（`wc -c`，含 frontmatter），超过就失败，并打印实际字节数：

| 文件 | 上限 |
|---|---|
| `plugins/bb-spec-core/skills/code-constraints/SKILL.md` | 10900 |
| `plugins/bb-spec-core/skills/git-workflow/SKILL.md` | 8400 |
| `plugins/bb-spec-core/skills/tdd-workflow/SKILL.md` | 2000 |
| `plugins/bb-spec-core/skills/version-policy/SKILL.md` | 8400 |
| `plugins/bb-spec-frontend/skills/frontend-constraints/SKILL.md` | 1700 |
| `plugins/bb-spec-frontend/skills/vue-constraints/SKILL.md` | 6500 |
| `plugins/bb-spec-backend/skills/api-design/SKILL.md` | 2400 |
| `plugins/bb-spec-backend/skills/auth-constraints/SKILL.md` | 8300 |
| `plugins/bb-spec-backend/skills/authz-constraints/SKILL.md` | 4800 |
| `plugins/bb-spec-backend/skills/config-constraints/SKILL.md` | 5100 |
| `plugins/bb-spec-backend/skills/database-constraints/SKILL.md` | 3100 |
| `plugins/bb-spec-backend/skills/golang-constraints/SKILL.md` | 7400 |
| `plugins/bb-spec-backend/skills/golang-testing/SKILL.md` | 3700 |
| `plugins/bb-spec-backend/skills/observability-constraints/SKILL.md` | 6900 |
| `plugins/bb-spec-backend/skills/service-constraints/SKILL.md` | 3000 |

- 新版内容以已批准的草稿为准：规则表 `.bb-spec/.cache/slim-constraint-skills/rule-map/<skill>.md` 里每条规则的分类和「新版行号」已经核对过；删除的只有 `.bb-spec/.cache/slim-constraint-skills/approved-deletions.txt` 里列出的 117 条。
- `plugins/bb-spec-workflow/skills/exec/SKILL.md` 也在检查范围里（它有「用词」一节），它的正文同样不得有 `**`。
- `exec/SKILL.md` 正文去掉 `**` 后，下面这些拿 exec 加粗词当断言内容或小节定位标记的地方要跟着改：断言里的加粗词改成不加粗的同一段文字；用 `md_section` / `file_section` 定位小节的，改用去掉加粗后的同一段文字定位（定位正则里的 `^\*\*` 一起改）。已知位置：`tests/design-doc-rules.test.sh:178`、`tests/investigation-rules.test.sh:116`、`tests/fix-scope-rules.test.sh:142、148、287`，以及 `tests/skill-size.test.sh` 里查 exec「用词」术语（`**执行组**` 等）的断言。改完后在 `tests/` 里搜一遍还有没有查 exec 加粗文字的地方。
- 已有的 exec 检查（`tests/skill-size.test.sh` 里 exec 的 21,000 字节上限和「用词」外禁用词检查）保持不变。

## 涉及文件
- 修改：上表 15 个 `SKILL.md`
- 修改：`plugins/bb-spec-workflow/skills/exec/SKILL.md`（只去掉「用词」一节、代码块、行内代码以外的 `**`，文字不变）
- 新建：`tests/clause-style.test.sh`
- 修改：`tests/skill-size.test.sh`（加 15 个上限，改查 exec 加粗词的断言）
- 修改：`tests/design-doc-rules.test.sh`、`tests/investigation-rules.test.sh`、`tests/fix-scope-rules.test.sh`（只改查 exec 加粗文字的断言和小节定位）

## 成品定义
15 个 SKILL.md 的最终内容就是草稿，原样落盘，一个字都不改：
- `.bb-spec/.cache/slim-constraint-skills/drafts/<skill>.md` → 上表里同名 skill 的 `SKILL.md`。

`exec/SKILL.md`：「用词」一节、代码块、行内代码以外的每一处 `**X**` 改成 `X`，其他一个字都不改。

## 函数清单
### `tests/clause-style.test.sh`
| 函数名 | 职责 |
|---|---|
| `strip_non_body` | 去掉文件里的 frontmatter、「用词」一节、代码块、行内代码、❌/✅ 开头的行，保留原行号输出剩下的正文 |
| `check_vocab_section` | 检查一个文件有 `## 用词` 一节且这一节同时含"应""不得""可" |
| `check_body` | 对正文逐行查禁用写法，命中时打印 文件:行号:内容 |

### `tests/skill-size.test.sh`
| 函数名 | 职责 |
|---|---|
| （新增一段循环） | 按上表逐个比较 15 个文件的字节数和上限 |

## 协作关系
`clause-style.test.sh` 用 `tests/lib/md.sh` 里已有的辅助函数（有就复用）；对 `plugins/` 下每个候选文件依次调 `check_vocab_section` 和 `strip_non_body` → `check_body`。

## 验证方式
- 测试入口：`bash tests/clause-style.test.sh`、`bash tests/skill-size.test.sh`
- 测试输入：仓库里的插件文档；破坏用例在副本里做（复制仓库到 `.bb-spec/.cache/red-check/`，只删这个目录）。
- 预期结果：
  - 落盘前（15 个文件还是旧版）：`clause-style` 失败，报出 15 个文件缺「用词」；`skill-size` 失败，报出超上限的文件。
  - 落盘后两者都通过。
  - 副本里每做一次破坏，都失败并打印文件和行号：
    - 正文加"禁止"；
    - 正文加 `**加粗**`；
    - 正文加"依第三条"；
    - 删掉一个文件的 `## 用词`；
    - 在 `exec/SKILL.md` 正文加"必须"；
    - 往一个文件末尾追加内容，使它超过上限。
  - 不在 15 个里、也没有「用词」的文件加"必须"，仍然通过。
- [ ] 6 种破坏各失败一次
- [ ] 落盘后两个测试都通过
- [ ] exec 去掉加粗后，`design-doc-rules`、`investigation-rules`、`fix-scope-rules` 里和 exec 有关的断言都通过
