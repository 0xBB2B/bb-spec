---
name: 01-rewrite-skills
description: 15 个约束类 SKILL.md 删掉实测确认的通用做法，留下的项目取舍用条文式写，文件变小
date: 2026-12-08
---

# 删掉通用做法、改写 15 个 skill

## 用户故事
### P0：作为 review 插件改动的维护者，我想要 skill 里只剩项目自己的取舍，以便 review 时不用读模型本来就会的内容

**用例（主路径）**
- 场景：维护者要 review `service-constraints` 的改动。
- 操作：打开新版 `plugins/bb-spec-backend/skills/service-constraints/SKILL.md`。
- 预期：看到的是项目自己的规定，比如"资源按 在途 → 连接池 → 上报通道 的顺序释放"、"边界层统一转成 `A-BBB-CCCC`"。旧版里"用 `errors.Is` 判断错误"这类 Go 通用做法不在了。

### P0：作为插件使用者，我想要删掉的只是模型本来就会做的事，以便升级插件后写出的代码不会漏守规矩

**用例（主路径）**
- 场景：旧版 `service-constraints` 有"用 `%w` 包装错误、保留错误链"，准备删掉。
- 操作：派一个不加载这个 skill 的 Sonnet 子代理，让它给一个调用下游失败的 Go 函数补上错误处理。
- 预期：子代理写出的代码用 `%w` 包装了错误。这条规则进入删除清单，用户批准后从新版删除。

**用例（异常）**
- 场景：旧版 `database-constraints` 有"软删除用 `deleted` 微秒时间戳，所有 UNIQUE KEY 与 `deleted` 联合"，有人以为这是通用做法。
- 操作：同样派不加载这个 skill 的 Sonnet 子代理，让它设计一张带软删除的表。
- 预期：子代理用了 `deleted_at` 或 `is_deleted`。这条规则没有通过实测，判为项目取舍，新版保留。

## 约束
1. 只改下面 15 个文件，`plugins/` 下其他文件不改，也不删除任何文件：
   - `plugins/bb-spec-core/skills/` 下的 `code-constraints`、`git-workflow`、`tdd-workflow`、`version-policy`
   - `plugins/bb-spec-frontend/skills/` 下的 `frontend-constraints`、`vue-constraints`
   - `plugins/bb-spec-backend/skills/` 下的 `api-design`、`auth-constraints`、`authz-constraints`、`config-constraints`、`database-constraints`、`golang-constraints`、`golang-testing`、`observability-constraints`、`service-constraints`
   - 以上每个都是目录下的 `SKILL.md`。
   - 另外 `plugins/bb-spec-workflow/skills/exec/SKILL.md` 只做一件事：去掉「用词」一节、代码块、行内代码以外的 `**` 加粗，文字不变，大小仍不超过 21,000 字节。
2. 每个文件的总字节数（含 frontmatter）不超过下表的上限：
   | 文件 | 原字节 | 上限 |
   |---|---|---|
   | `code-constraints` | 11,629 | 11,000 |
   | `git-workflow` | 8,594 | 8,400 |
   | `tdd-workflow` | 2,936 | 2,000 |
   | `version-policy` | 12,639 | 8,400 |
   | `frontend-constraints` | 5,445 | 1,700 |
   | `vue-constraints` | 8,828 | 6,500 |
   | `api-design` | 4,140 | 2,400 |
   | `auth-constraints` | 9,399 | 8,300 |
   | `authz-constraints` | 6,985 | 4,800 |
   | `config-constraints` | 7,053 | 5,100 |
   | `database-constraints` | 3,312 | 3,100 |
   | `golang-constraints` | 9,736 | 7,400 |
   | `golang-testing` | 6,633 | 4,100 |
   | `observability-constraints` | 9,376 | 6,900 |
   | `service-constraints` | 5,492 | 3,000 |
3. 改写前从旧版逐条拆出规则，写成规则对照表。一条规则就是一个"什么情况 → 做什么 / 不做什么"。
   - 对照表放在 `.bb-spec/.cache/slim-constraint-skills/rule-map/` 目录下，每个文件一份 `<skill 名>.md`，用户验收完之前不删。
   - 每行有这几列：编号、旧版原文、旧版行号、分类、理由、旧断言、新版行号、断言位置、实测记录。
   - 分类只有四种：
     - 保留：项目取舍，模型默认不会这样做；
     - 删除：通用做法，模型不靠 skill 也会这样做；
     - 合并：和同一文件里另一条规则说的是同一件事；
     - 不算规则：frontmatter、标题这类不是规则的段落，列出来只为证明每一段都核对过。
   - 标「保留」的行，新版行号指向的内容和旧版原文意思相同。标「合并」的行，写明并进了哪一行。
4. 一条规则要先通过删前实测，才能标「删除」：
   - 派一个子代理，模型用 Sonnet，不加载这个 skill，也不给它看这个 skill 的内容。
   - 给它一个这条规则会用到的小任务。
   - 它的产出守住了这条规则，才算通过。
   - 实测记录写清任务原文、子代理产出的关键部分、判定结果，存在 `.bb-spec/.cache/slim-constraint-skills/baseline/` 下。对照表「实测记录」一列写记录的文件名。
   - 没通过的规则标「保留」。
5. 标「删除」的规则合成一份删除清单，用户批准后才从新版删掉；用户没批准的改标「保留」。
6. 一个文件的规则全部被判为「删除」时，这个文件不删也不改写，列进完成简报「待解决」，另开需求处理。
7. 删掉一条规则时，只为说明它而写的示例和代码块一起删。标「保留」的规则的代码块和示例行逐字保留，以 ❌ 或 ✅ 开头的示例行也算。唯一例外：代码块里指向其他 skill 小节编号的注释（如"详见 golang-constraints §3.12"）改成写小节名。
8. 每个文件开头有一节「用词」，至少说明三件事：
   - "应 = 必须做、不得 = 禁止做、可 = 允许做"。
   - 这个文件用了【硬】【软】标记时，说明它们标在小节标题上、表示整节的级别，节里的条文仍用应、不得、可写。
   - 文中反复出现、读者可能不懂的词。
9. 正文表示必须和禁止时只用"应""不得"，不用"必须""禁止""禁"。正文也不用 `**` 加粗，不用"一律""务必""绝对""任何情况下"来加重语气；需要说明原因时写一句原因。以下地方不算正文：
   - 「用词」一节、frontmatter；
   - 代码块、行内代码（反引号括起来的内容）；
   - 以 ❌ 或 ✅ 开头的示例行。
10. 不用条款编号互相引用，包括"§2""依第 3 条""见第 3 节""§二"，也包括"golang-testing §9"这类指向其他 skill 的编号。引用别处时写小节名。只写 skill 名的指向（如"→ config-constraints"）保留。
11. 旧版里有两个以上出路的判断，在新版里写在代码块或表格里，不写成散文段落。
12. 每条规则的原因最多一句话。
13. 下面这些在新版里逐字保留：
    - 标「保留」的规则里出现的 skill 名、命令、文件名、错误码格式（如 `A-BBB-CCCC`）；
    - `code-constraints` 的规则编号（如 R1.2、R3.3），其他文件和测试按编号引用它们；
    - frontmatter 里除 `description` 以外的字段；
    - `description` 里"触发："和"跳过："后面列的每一项（其余说明可以压缩）；
    - 小节标题前的【硬】【软】标记，留在原来的小节上；
    - `plugins/` 下其他文件按小节名指向这 15 个文件的地方（如"version-policy 的「批准方式」"），指向的小节名在新版里仍然存在。

## 验收
- [ ] 约束 1：`git diff --stat main -- plugins/` 只列出这 15 个 SKILL.md 和 `exec/SKILL.md`，没有删除的文件；`git diff main -- plugins/bb-spec-workflow/skills/exec/SKILL.md` 里每一处改动都只是去掉 `**`。
- [ ] 约束 2：15 个文件逐个 `wc -c`，每个都不超过约束 2 表里的上限。
- [ ] 约束 3：`rule-map/` 目录下 15 个文件都存在，每行都有分类。每个旧版文件里非空、不在代码块里的段落，都至少出现在对照表一行的"旧版行号"里。标「保留」的行逐行打开新版核对，意思相同。
- [ ] 约束 4：标「删除」的每一行都有实测记录文件，记录里有任务原文、子代理产出和"通过"的判定，子代理的模型是 Sonnet，并且没有加载这个 skill。
- [ ] 约束 5：标「删除」的每一行都在用户批准的删除清单里，新版里找不到它。
- [ ] 约束 6：规则全被判为「删除」的文件，`git diff main` 里没有改动，完成简报「待解决」里列了它。
- [ ] 约束 7：标「保留」的规则在旧版里的每个代码块、每个 ❌/✅ 示例行，用 `grep -F` 在新版里都能找到（§ 注释那一处除外）。
- [ ] 约束 8：改过的文件都有「用词」一节，含三个情态词的说明；用了【硬】【软】的文件，这一节写了它们和情态词的关系。
- [ ] 约束 9：每个改过的文件去掉约束 9 列出的非正文部分后，`grep -E '必须|禁止|禁|\*\*|一律|务必|绝对|任何情况下'` 无结果。
- [ ] 约束 10：改过的文件去掉代码块后，`grep -E '§|依第 ?[0-9一二三四五六七八九十]+ ?条|第 ?[0-9一二三四五六七八九十]+ ?节'` 无结果；代码块里也没有"§"。
- [ ] 约束 11：对照表里有两个以上出路的「保留」规则，新版行号都落在代码块或表格内。
- [ ] 约束 12：对照表里带原因的「保留」规则全部检查一遍，新版原因都只有一句。
- [ ] 约束 13：
  - 新旧 frontmatter 除 `description` 外逐行相同。
  - 旧版 description 中"触发："和"跳过："后的每一项，用 `grep -F` 在新版里都能找到。
  - 旧版带【硬】【软】的小节，在新版同名小节上仍带同样的标记。
  - `plugins/` 和 `tests/` 里出现的每个 R 编号，在新版 `code-constraints` 里都能找到。
  - 外部指向的每个小节名在新版里都能找到。

## 验证路径
1. 打开删除清单 → 每条都有实测记录，并且用户已经批准。
2. 15 个文件逐个 `wc -c` → 都比原来小，都不超过上限。
3. 打开新版 `service-constraints/SKILL.md` → 先看到「用词」，没有 `errors.Is` 这类 Go 通用做法，`A-BBB-CCCC` 转码这条项目规定还在。
