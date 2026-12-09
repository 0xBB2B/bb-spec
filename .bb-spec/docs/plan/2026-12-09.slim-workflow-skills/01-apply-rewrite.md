---
name: 01-apply-rewrite
description: 26 个 workflow 文件换成定稿草稿，测试里检查这些文件文字的断言改查新文字
---
# 落盘定稿并改写旧断言

## 目标
`plugins/bb-spec-workflow/skills/` 下 prd、plan、revise、doc-update、git-push、quiz 的 26 个文件换成条文式定稿，`tests/` 里检查它们文字的断言改成检查新文字，全部测试通过。

## 业务规则（来源：PRD 01-rewrite-workflow-skills、02-rewrite-tests）
- 新版原文（期望内容）就是 `.bb-spec/.cache/slim-workflow-skills/draft/<skill>/` 下的 26 个文件，目录结构和插件里一致。测试按这些文字写断言。
- 13 条规则经用户 2026-12-09 批准删除，新版里没有它们：git-push 的"Shell 变量名不用 status、path、PATH、SECONDS 等保留名""提交前先 git status --short""不确定的文件（.env、凭据）先问用户""禁止提交敏感文件"；revise、prd、plan 的"commit message 遵循仓库历史风格（先 git log --oneline -10）"；doc-update、prd 的"语言跟随用户"；plan 的"摸现状顺序 技术栈→目录结构→可复用基础设施→命名风格""尊重现有代码""命名风格与项目一致"；quiz 的"每个选项都是看起来合理的做法""先 `mkdir -p <cache_dir>/quiz/<分支>` 再写 list.json"。
- `tests/` 下检查这 26 个文件文字的断言改成检查新版里的对应文字；检查 26 个文件以外的断言不改。
- 旧断言检查的是整句时，新断言不丢其中的条件、对象、范围或结果，不只查一半。例：旧断言查"跑脚本"段的"预计 2 分钟内能跑完 → 主窗口用前台 Bash 直接跑"，新断言查新版同一段的"预计 2 分钟内跑完     → 主窗口前台 Bash 直接跑"（exec 版共用段落的原文）。
- 旧版测试检查过、仍保留的规则，改写后至少有一条断言检查它；检查已删规则原文的断言删掉（目前只有 `tests/quiz-rules.test.sh` 查 `先 \`mkdir -p <cache_dir>/quiz/<分支>\`` 那一条）。
- 检查"某句话不许出现"的断言保留，检查范围不变。
- 断言里的 `**加粗**` 定位标记改成新版里不加粗的同一段文字或改名后的标题（如 `## 禁止操作` → `## 不得做的操作`，`**7d. DESIGN.md**` → `### 7d. DESIGN.md`，`**收尾时的常驻服务**` → `## 收尾时的常驻服务`）。按标题截节的断言，截节方式跟着新标题层级改，截出来的范围要和旧版那一节对应。
- 共用段落「跑脚本」（revise、git-push）、「调查交给子代理」（revise、prd）、「子代理报告」（revise、git-push）在新版里和 `plugins/bb-spec-workflow/skills/exec/SKILL.md` 同名段落逐字相同；`tests/script-runner-rules.test.sh`、`investigation-rules.test.sh`、`report-limit-rules.test.sh` 里查 revise、git-push、prd 这三段的断言改成和它们查 exec 时一样的写法。旧版这三段多出的规则在新版里挪到了别处（如 revise 的"收尾时删掉本次产生的细节文件"在步骤 5，git-push 的在「子代理报告」下一行"/git-push 结束时…删掉本次产生的细节文件"），断言跟去新位置。
- README：五份 README（`README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md`）里介绍这 6 个 skill 的文字和新版 description 意思一致；只在对不上时改，五份一起改、意思相同。

## 涉及文件
- 修改：`plugins/bb-spec-workflow/skills/` 下 26 个文件（prd、plan、revise、doc-update、git-push、quiz 的 SKILL.md 和 references/*.md）
- 修改：`tests/` 下检查这 26 个文件文字的测试，至少包括 background-cleanup-rules、design-doc-rules、fix-scope-rules、investigation-rules、plan-confirm-rules、prd-import-rules、prototype-dispatch-rules、quiz-rules、report-limit-rules、revise-branch-rules、script-runner-rules、skill-size（各 `.test.sh`）
- 可能修改：五份 README

## 成品定义
26 个文件的最终全文就是 `.bb-spec/.cache/slim-workflow-skills/draft/` 下的同名文件（规程文本即规则本身，篇幅约 169 KB，不内联进 plan）。exec 原样复制，一个字节不改：
```bash
D=.bb-spec/.cache/slim-workflow-skills/draft
for f in $(cd "$D" && find . -name '*.md'); do cp "$D/$f" "plugins/bb-spec-workflow/skills/$f"; done
```

## 函数清单
### plugins/bb-spec-workflow/skills/
| 函数名 | 职责 |
|---|---|
| （复制定稿） | 按成品定义把 26 个草稿原样复制到插件目录 |
### README*.md
| 函数名 | 职责 |
|---|---|
| （核对 README） | 对照 6 个 skill 的新 description，五份 README 对不上的地方一起改 |

## 协作关系
无代码调用关系；测试通过 `tests/lib/md.sh` 等已有工具读插件文件。

## 验证方式
- 测试入口：`for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done`
- 测试输入：仓库当前文件
- 预期结果：落盘前（Red）改写后的断言对旧文字失败；落盘后（Green）没有任何 `FAIL`
- [ ] 改过的断言逐条能在新版里找到对应原文，整句断言没丢条件、对象、范围、结果
- [ ] `tests/quiz-rules.test.sh` 里不再查 `mkdir -p <cache_dir>/quiz/<分支>`
- [ ] `git diff main -- tests/` 改动的行只和这 26 个文件有关
- [ ] `diff -r .bb-spec/.cache/slim-workflow-skills/draft plugins/bb-spec-workflow/skills` 只报插件目录里多出的其他 skill，26 个文件无差异
- [ ] 规则对照表 `.bb-spec/.cache/slim-workflow-skills/rule-map/` 里「旧断言」不为 `—` 的「保留」「合并」行，「断言位置」填新断言的 `测试文件:行号`；「删除」行填"已随规则删除"
