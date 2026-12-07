---
name: 01-rewrite-exec
description: exec/SKILL.md 压到一半，分支判断写成伪代码或决策表，规则一条不丢
date: 2026-12-05
---

# 改写 exec/SKILL.md

## 用户故事
### P0：作为 review 插件改动的维护者，我想要 exec 的说明短一半、分支一眼看清，以便 review 时不用读大段文字

**用例（主路径）**
- 场景：维护者要确认"测试没全过时 exec 会怎么做"。
- 操作：打开新版 `exec/SKILL.md`，找到实现重试那一段。
- 预期：看到一段伪代码或一张决策表，列出"测试没全过 → 发回实现子代理重试；重试到上限仍不过 → 停下告诉用户"这样的条件和出路，旁边最多一句话说明为什么；不用读多段文字拼出逻辑。

### P0：作为插件使用者，我想要 `/exec` 的行为和以前一样，以便升级插件后不用重新适应

**用例（主路径）**
- 场景：使用者在自己的项目里 `/prd` 确认后自动跑到 `/exec`。
- 操作：让 `/exec` 跑完一个有两个 plan 的需求。
- 预期：和旧版一样，每个 plan 依次 Test → Impl → Review，每步后更新 PROGRESS.md 并本地 commit，全部完成后跑 `/doc-update` 收尾、删掉 plan 目录、给出完成简报。

**用例（边界）**
- 场景：使用者说"继续执行 plan"，没有说 `/exec`。
- 操作：Claude 判断要不要启用 exec skill。
- 预期：和旧版一样启用 exec，因为"继续执行 plan"仍在 description 的触发条件里。

## 约束
1. `plugins/bb-spec-workflow/skills/exec/SKILL.md` 总字节数（含 frontmatter）不超过 13,863。
2. 本次不新增文件，`plugins/` 下除 `exec/SKILL.md` 以外的文件都不变长：内容只能删减改写，不能搬去别的文件。
3. 改写前从旧版逐条拆出规则（一条规则 = 一个"什么情况 → 做什么 / 不做什么"），写成规则对照表，每行三列：旧版原文、旧版行号、新版行号。每一行的新版行号指向的内容和旧版原文意思相同。对照表放在 `.bb-spec/.cache/slim-exec-skill/rule-map.md`，用户验收完之前不删。
4. 旧版里有两个以上出路的判断（如"如果 A 就 X，否则 Y"），在新版里写在伪代码代码块或表格里，不写成散文段落。对照表里这类规则标「分支」，它的新版行号落在代码块或表格内。
5. 每条规则的"为什么"在新版里最多一句话。
6. 旧版的所有代码块（``` 包起来的内容，共 1,558 字节）在新版里逐字保留。
7. frontmatter 的 `name`、`argument-hint`、`allowed-tools` 不变。
8. `description` 里"触发："后面列的每一项、"跳过："后面列的每一项，在新版 description 里逐字保留；其余说明可以压缩。
9. 旧版里写的子代理名（`bb-spec-workflow:test-engineer` 等）、脚本路径、文件名（PROGRESS.md 等）、`Requirement:` 标记格式，在新版里逐字保留。

## 验收
- [ ] 约束 1：`wc -c` 结果不超过 13,863。
- [ ] 约束 2：`git diff --stat main -- plugins/` 只列出 `exec/SKILL.md`。
- [ ] 约束 3：`rule-map.md` 存在；逐行按新版行号打开新版文件，内容和旧版原文意思相同；旧版每个非空、非代码块的段落至少出现在一行的"旧版行号"里。
- [ ] 约束 4：对照表里标「分支」的每一行，新版行号都落在代码块或表格内。
- [ ] 约束 5：抽查对照表里所有带原因的规则，新版原因都只有一句。
- [ ] 约束 6：旧版每个代码块的内容用 `grep -F` 在新版里都能找到。
- [ ] 约束 7：新旧 frontmatter 的 `name`、`argument-hint`、`allowed-tools` 三行完全相同。
- [ ] 约束 8：旧版 description 中"触发："和"跳过："后列出的每一项，用 `grep -F` 在新版 description 里都能找到。
- [ ] 约束 9：旧版里出现的每个 `bb-spec-workflow:` 子代理名、`.sh` 脚本名、`.md` 文件名，用 `grep -F` 在新版里都能找到。

## 验证路径
1. `wc -c plugins/bb-spec-workflow/skills/exec/SKILL.md` → 不超过 13,863。
2. 打开 `.bb-spec/.cache/slim-exec-skill/rule-map.md`，从第一行起按新版行号核对 → 每行意思相同，「分支」行都在代码块或表格里。
3. 在一个真实项目里用本分支插件跑 `/exec` → 用户故事 2 列出的每一步都发生。
