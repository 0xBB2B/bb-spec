---
name: 01-rewrite-skills
description: 15 个约束类 SKILL.md 改成条文式写法，不变大，规则一条不丢
date: 2026-12-08
---

# 改写 15 个约束类 skill

## 用户故事
### P0：作为 review 插件改动的维护者，我想要约束类 skill 和 exec 用同一套写法，以便 review 时不用在两套写法之间切换

**用例（主路径）**
- 场景：维护者要确认 `service-constraints` 对"下游调用重试"怎么规定。
- 操作：打开新版 `plugins/bb-spec-backend/skills/service-constraints/SKILL.md`，先读开头的「用词」，再找到重试那一节。
- 预期：「用词」写明"应 = 必须做、不得 = 禁止做、可 = 允许做"，以及【硬】【软】和这三个词的关系；重试规则用"应""不得"写，有两个以上出路的判断（可重试错误重试、不可重试错误直接失败）写在代码块或表格里。

### P0：作为插件使用者，我想要模型照新版 skill 写出的代码守的规矩和以前一样，以便升级插件后不用重新检查

**用例（主路径）**
- 场景：使用者在 Go 项目里让 Claude 加一个 POST 接口。
- 操作：Claude 加载新版 `service-constraints` 和 `golang-constraints`。
- 预期：和旧版一样，非幂等写支持幂等键、跨进程调用设超时、事务只在 service 层；旧版的每条规则新版都有。

**用例（边界）**
- 场景：使用者说"帮我设计一下表结构"，没有提数据库 skill 的名字。
- 操作：Claude 判断要不要加载 `database-constraints`。
- 预期：和旧版一样加载，因为"设计表结构或数据模型"仍在 description 的触发条件里。

## 约束
1. 改写的是下面 15 个文件，`plugins/` 下其他文件不改：
   - `plugins/bb-spec-core/skills/` 下的 `code-constraints`、`git-workflow`、`tdd-workflow`、`version-policy`
   - `plugins/bb-spec-frontend/skills/` 下的 `frontend-constraints`、`vue-constraints`
   - `plugins/bb-spec-backend/skills/` 下的 `api-design`、`auth-constraints`、`authz-constraints`、`config-constraints`、`database-constraints`、`golang-constraints`、`golang-testing`、`observability-constraints`、`service-constraints`
   - 以上每个都是目录下的 `SKILL.md`。
2. 每个文件的总字节数（含 frontmatter）不超过 plan 里定的上限，上限经用户在 plan 的弹窗里确认，并且不超过这个文件原来的字节数。
3. 改写前从旧版逐条拆出规则，写成规则对照表。一条规则就是一个"什么情况 → 做什么 / 不做什么"。对照表每行四列：所在文件、旧版原文、旧版行号、新版行号。每一行的新版行号指向的内容和旧版原文意思相同。对照表放在 `.bb-spec/.cache/slim-constraint-skills/rule-map.md`，用户验收完之前不删。
4. 每个文件开头有一节「用词」，至少说明三件事：
   - "应 = 必须做、不得 = 禁止做、可 = 允许做"。
   - 这个文件用了【硬】【软】标记时，说明【硬】【软】标在小节标题上、表示整节的级别，节里的条文仍用应、不得、可写。
   - 文中反复出现、读者可能不懂的词。
5. 正文表示必须和禁止时只用"应""不得"，不用"必须""禁止""禁"。以下地方不算正文：「用词」一节、frontmatter、代码块、行内代码（反引号括起来的内容），以及以 ❌ 或 ✅ 开头的示例行。
6. 不用条款编号互相引用，包括"§2""依第 3 条""见第 3 节""§二"，也包括指向其他 skill 的编号，比如"golang-testing §9"。引用别处时写小节名，比如"golang-testing 的「lint 串联」"。像"→ config-constraints"这样只写 skill 名的指向保留。
7. 旧版里有两个以上出路的判断（"如果 A 就 X，否则 Y"），在新版里写在代码块或表格里，不写成散文段落。对照表里这类规则标「分支」，它的新版行号落在代码块或表格内。
8. 每条规则的"为什么"在新版里最多一句话。
9. 下面这些内容在新版里逐字保留：
   - 旧版的全部代码块（用 ``` 包起来的内容）。
   - 以 ❌ 或 ✅ 开头的示例行。
   - 表格里的示例值。
   - 其他 skill 名、命令、文件名、错误码格式（如 `A-BBB-CCCC`）。
10. frontmatter 里除 `description` 以外的字段都不变。`description` 里"触发："后面列的每一项、"跳过："后面列的每一项，在新版 description 里逐字保留，其余说明可以压缩。
11. 小节标题前面的【硬】【软】标记保留在原来的小节上。
12. `plugins/` 下其他文件按小节名指向这 15 个文件的地方（如"version-policy 的「批准方式」"、"version-policy 的新技术清单格式"），指向的小节名在新版里仍然存在。

## 验收
- [ ] 约束 1：`git diff --stat main -- plugins/` 只列出这 15 个 SKILL.md。
- [ ] 约束 2：15 个文件逐个 `wc -c`，每个都不超过 plan 里的上限，也不超过 main 上的字节数。
- [ ] 约束 3：`rule-map.md` 存在。逐行按新版行号打开新版文件，内容和旧版原文意思相同。每个旧版文件里非空、不在代码块里的段落，都至少出现在对照表一行的"旧版行号"里。
- [ ] 约束 4：15 个文件都有「用词」一节，含三个情态词的说明；用了【硬】【软】的文件，这一节写了它们和情态词的关系。
- [ ] 约束 5：每个文件去掉「用词」一节、frontmatter、代码块、行内代码、❌/✅ 示例行后，`grep -E '必须|禁止|禁'` 无结果。
- [ ] 约束 6：15 个文件里 `grep -E '§|依第 ?[0-9一二三四五六七八九十]+ ?条|第 ?[0-9一二三四五六七八九十]+ ?节'` 无结果。
- [ ] 约束 7：对照表里标「分支」的每一行，新版行号都落在代码块或表格内。
- [ ] 约束 8：对照表里带原因的规则全部检查一遍，新版原因都只有一句。
- [ ] 约束 9：旧版每个代码块、每个 ❌/✅ 示例行，用 `grep -F` 在新版里都能找到。
- [ ] 约束 10：新旧 frontmatter 除 `description` 外逐行相同；旧版 description 中"触发："和"跳过："后列出的每一项，用 `grep -F` 在新版 description 里都能找到。
- [ ] 约束 11：旧版带【硬】或【软】的小节，在新版里同名小节仍带同样的标记。
- [ ] 约束 12：`plugins/` 下 15 个文件以外的文件里，指向这 15 个 skill 的「小节名」，在被指向的新版文件里都能找到同名小节。

## 验证路径
1. 15 个文件逐个 `wc -c` → 都不超过上限。
2. 打开 `.bb-spec/.cache/slim-constraint-skills/rule-map.md`，从第一行起按新版行号核对 → 每行意思相同，「分支」行都在代码块或表格里。
3. 打开新版 `service-constraints/SKILL.md` → 先看到「用词」，重试规则在代码块或表格里。
