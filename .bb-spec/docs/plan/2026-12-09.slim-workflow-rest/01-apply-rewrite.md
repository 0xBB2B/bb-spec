---
name: 01-apply-rewrite
description: 8 个 workflow 文件换成定稿草稿，测试里检查这些文件文字的断言改查新文字
---
# 落盘定稿并改写旧断言

## 目标
`plugins/bb-spec-workflow/skills/` 下 prototype、test-api、test-webview、git-clone 的 8 个文件换成条文式定稿，`tests/` 里检查它们文字的断言改成检查新文字，全部测试通过。

## 业务规则（来源：PRD 01-rewrite-rest-skills、02-rewrite-tests）
- 新版原文（期望内容）就是 `.bb-spec/.cache/slim-workflow-rest/draft/<skill>/` 下的 8 个文件，目录结构和插件里一致。测试按这些文字写断言。
- 1 条规则经用户 2026-12-09 批准删除，新版里没有它：test-api `references/test-only-endpoints.md` 的「3. 多语言隔离 / 时钟实现样板」表（Go / Python / Node-TS / Java Spring / Kotlin Ktor / Rust / C# / Ruby-PHP 8 行），以及指向它的"（见 §3 样板表）"。这一节里其余规则并进「隔离契约」「接口契约」。tests/ 下没有断言检查这张表。
- `tests/` 下检查这 8 个文件文字的断言改成检查新版里的对应文字；检查 8 个文件以外的断言不改。
- 旧断言检查的是整句时，新断言不丢其中的条件、对象、范围或结果；旧断言限定在某一节里查的，新断言仍限定在对应那一节。
- 检查"某句话不许出现"的断言保留，检查范围不变。
- 「子代理报告」在 prototype、test-webview 的新版里和 `exec/SKILL.md` 第 78 行逐字相同：`子代理报告：超过上限照常使用，不退回重写；缺细节只读细节文件里需要的那一段。`。旧版这一段多出的规则在新版的流程步骤里：prototype 派工给 `reports_dir`（新版第 62 行）、做完删细节文件（第 100、112 行"这一步做完后应删掉本次产生的细节文件（`${CACHE_DIR}/reports/` 下）。"）；test-webview 步骤 6 的"删掉 `${CACHE_DIR}/reports/` 下本次产生的细节文件。"（第 175 行）。
- 已知要改的断言（草稿放进副本后实跑得到，只有这几处失败）：
  - `tests/prototype-dispatch-rules.test.sh:66` 的 `'必须写全 6 项'` → `'应写全 6 项'`；`:71` 的 `'必须写全 3 项'` → `'应写全 3 项'`。
  - `tests/report-limit-rules.test.sh:136` 的 test-webview 三项里，`'**子代理报告**'` → `'子代理报告：超过上限照常使用，不退回重写；缺细节只读细节文件里需要的那一段。'`，`'删掉本次产生的细节文件'` → `'删掉 `${CACHE_DIR}/reports/` 下本次产生的细节文件'`（和同文件 revise 一行的写法一致），`'${CACHE_DIR}/reports/'` 不变。
  - `tests/report-limit-rules.test.sh:174` 的 prototype 四项里，`'**子代理报告**'` 和 `'报告超过上限照常使用，不退回重写'` 换成上面那一整行 exec 原文；`'${CACHE_DIR}/reports/'`、`'删掉本次产生的细节文件'` 不变。
  - `tests/section-fence-guard.test.sh` 会跟着上面两个测试一起恢复，不用改。
- README：4 个 skill 的 `description` 都没改，五份 README 不动。

## 涉及文件
- 修改：`plugins/bb-spec-workflow/skills/` 下 8 个文件（git-clone/SKILL.md、prototype/SKILL.md、test-api/SKILL.md 和 references 下 api-testcase-format.md、runner-ts-template.md、test-only-endpoints.md、test-webview/SKILL.md 和 references/webview-testcase-format.md）
- 修改：`tests/prototype-dispatch-rules.test.sh`、`tests/report-limit-rules.test.sh`

## 成品定义
8 个文件的最终全文就是 `.bb-spec/.cache/slim-workflow-rest/draft/` 下的同名文件（规程文本即规则本身，篇幅约 77 KB，不内联进 plan）。exec 原样复制，一个字节不改：
```bash
D=.bb-spec/.cache/slim-workflow-rest/draft
for f in $(cd "$D" && find . -name '*.md'); do cp "$D/$f" "plugins/bb-spec-workflow/skills/$f"; done
```

## 函数清单
### plugins/bb-spec-workflow/skills/
| 函数名 | 职责 |
|---|---|
| （复制定稿） | 按成品定义把 8 个草稿原样复制到插件目录 |

## 协作关系
无代码调用关系；测试通过 `tests/lib/md.sh` 等已有工具读插件文件。

## 验证方式
- 测试入口：`for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done`
- 测试输入：仓库当前文件
- 预期结果：落盘前（Red）改写后的断言对旧文字失败；落盘后（Green）没有任何 `FAIL`
- [ ] 改过的断言逐条能在新版里找到对应原文，整句断言没丢条件、对象、范围、结果
- [ ] `git diff main -- tests/` 改动的行只和这 8 个文件有关
- [ ] `diff -r .bb-spec/.cache/slim-workflow-rest/draft plugins/bb-spec-workflow/skills` 只报插件目录里多出的其他 skill，8 个文件无差异
- [ ] 规则对照表 `.bb-spec/.cache/slim-workflow-rest/rule-map/` 里「旧断言」不为 `—` 的「保留」「合并」行，「断言位置」填新断言的 `测试文件:行号`；「删除」行填"已随规则删除"
