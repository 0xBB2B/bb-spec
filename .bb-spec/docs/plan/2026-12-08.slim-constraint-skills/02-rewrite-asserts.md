---
name: 02-rewrite-asserts
description: 现有测试里检查这 15 个文件旧文字的断言，改成检查新版文字，断言查整句
---
# 跟着改写现有测试的断言

## 目标
15 个 skill 换成新版后，现有测试全部通过；每条被测试守过的保留规则仍有一条查整句的断言。

## 业务规则（来源：PRD 02-rewrite-tests）
- 新版落盘后，下面 7 条断言因为文字变化而失败，要改成检查新版里的对应句子：
  - `tests/fix-scope-rules.test.sh`：查 `code-constraints` 的"修问题时，同根因位置属于必须改的范围"。新版把"必须"写成了"应"。
  - `tests/new-tech-policy.test.sh`：查 `version-policy` 的"本次没有新技术时跳过前三条"。新版删掉了自检清单，这条意思并进了正文，在新版里找表达同一意思的句子来查。
  - `tests/new-tech-policy.test.sh`：查 `vue-constraints` 包管理器判定表的 5 行（bun.lock、package-lock、yarn.lock、pnpm-lock、新建项目）。新版去掉了 `**` 加粗，表格行内容和意思没变。
- `tests/section-fence-guard.test.sh`、`tests/rule-test-missing-file.test.sh` 是因为调用了上面失败的测试才跟着失败，上面改好后应自动通过，不改它们本身的断言。
- 旧断言查的是整句时，新断言不丢其中的条件、对象、范围或结果，不只查一半。测试文件的字节数不设上限。
- 检查"某句话不许出现"的断言保留，范围和旧版相同。
- 测试里检查这 15 个文件以外的断言不改。
- 被删除的 117 条规则在 `tests/` 里没有旧断言，不用删断言。
- 规则对照表 `.bb-spec/.cache/slim-constraint-skills/rule-map/<skill>.md` 加一列「断言位置」：旧版有断言（「旧断言」列不是"无"）的保留规则，写新断言的 `测试文件:行号`。

## 涉及文件
- 修改：`tests/fix-scope-rules.test.sh`、`tests/new-tech-policy.test.sh`
- 修改：`.bb-spec/.cache/slim-constraint-skills/rule-map/*.md`（缓存，不进 git）

## 函数清单
不新增函数；只改上面两个测试文件里的断言字符串。

## 协作关系
断言用各测试文件里已有的 `has` / `lacks` / `section_has` 等辅助函数。

## 验证方式
- 测试入口：`for t in tests/*.sh; do bash "$t" >/dev/null 2>&1 || echo "FAIL $t"; done`
- 测试输入：已经换成新版的 15 个 SKILL.md。
- 预期结果：
  - 没有任何 `FAIL` 行。
  - 在副本里删掉新版 `code-constraints` 里被改写的那句，`fix-scope-rules` 失败。
  - 在副本里删掉新版 `vue-constraints` 判定表的 bun 那一行，`new-tech-policy` 失败。
  - 对照表里每个旧断言不是"无"的保留规则，「断言位置」都已填写，按位置打开能看到查这条规则的断言。
- [ ] 全量测试无 FAIL
- [ ] 两次破坏各失败一次
- [ ] 对照表「断言位置」填全
