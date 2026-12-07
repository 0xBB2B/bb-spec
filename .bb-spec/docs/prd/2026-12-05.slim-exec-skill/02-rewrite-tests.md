---
name: 02-rewrite-tests
description: 检查 exec 文字的测试跟着新写法改写，每条规则仍有完整断言
date: 2026-12-05
---

# 跟着改写相关测试

## 用户故事
### P0：作为维护者，我想要改写后的 exec 规则仍被测试守住，以便以后有人误删规则时测试会失败

**用例（主路径）**
- 场景：以后有人改 exec，误删了"实现重试每个 plan 最多 2 次"。
- 操作：运行 `bash tests/exec-retry-limit.test.sh`。
- 预期：测试失败，失败信息指出 exec 缺了这条规则。

**用例（边界）**
- 场景：有人把旧版"实现重试上限"的旧说法重新写回插件。
- 操作：运行 `bash tests/exec-retry-limit.test.sh`。
- 预期：和旧版一样失败，检查"旧句子不许出现"的断言照常有效。

## 约束
1. 下列测试里检查 `exec/SKILL.md` 文字的断言，改成检查新版里的对应文字：`background-cleanup-rules`、`design-doc-rules`、`exec-retry-limit`、`fix-scope-rules`、`investigation-rules`、`new-tech-workflow`、`push-branch-rules`、`report-limit-rules`、`script-runner-rules`、`section-fence-guard`、`skill-size`、`ui-preview-rules`（均在 `tests/` 下，后缀 `.test.sh`）；改写后其他测试因 exec 文字变化而失败的，同样按这条处理。
2. 旧版测试里检查过的每条 exec 规则，改写后至少有一条断言检查它：规则对照表（`.bb-spec/.cache/slim-exec-skill/rule-map.md`）加第四列「断言位置」，旧版有断言的规则在这一列写新断言的 `测试文件:行号`。
3. 检查"某句话不许出现"的断言（如旧上限句子）保留，检查范围和旧版相同。
4. `tests/skill-size.test.sh` 增加一项：`exec/SKILL.md` 不超过 21,000 字节，超过时失败并打印实际字节数。
5. 旧版断言检查的是整句时，新断言不丢其中的条件、对象、范围或结果，不只查其中一半。测试文件的字节数不设上限。
6. 测试里检查 exec 以外文件的断言不改。

## 验收
- [ ] 约束 1：`for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done` 没有输出 `FAIL`。
- [ ] 约束 2：对照表里旧版有断言的每一行都填了「断言位置」，打开该行能看到检查这条规则的断言；随机删掉新版 exec 里 3 条带断言的规则文字，对应测试都失败。
- [ ] 约束 3：把旧版的一句旧上限句子写回 `exec/SKILL.md`，`bash tests/exec-retry-limit.test.sh` 失败。
- [ ] 约束 4：往 `exec/SKILL.md` 末尾追加内容使它超过 21,000 字节，`bash tests/skill-size.test.sh` 失败并打印字节数。
- [ ] 约束 5：对照 main 上的旧断言逐条检查，旧断言是整句的，新断言的条件、对象、范围和结果都不缺。
- [ ] 约束 6：`git diff main -- tests/` 里改动的行都只和 exec 有关。

## 验证路径
1. 运行全部测试 → 全部通过。
2. 按验收 2、3、4 的做法各做一次破坏 → 对应测试失败；恢复后再跑 → 全部通过。
