---
name: 02-wire-into-flows
description: 让 /exec、/revise、/git-push、/test-webview 和相关子代理在项目会播放声音时加载 silent-testing
---
# 各流程和子代理接上 silent-testing

## 目标
会播放声音的项目走 bb-spec 流程时，主窗口和会跑测试、起服务、审查测试的子代理都先加载 `silent-testing` skill，照它静音。

## 业务规则（来源：PRD 01-muted-run、02-unmutable-tests）
- 通过流程跑测试、启动服务、拿实际界面和原型对比、为画原型打开现有页面时，声音都不从用户的扬声器放出来，主窗口和子代理一样。
- 启动方式没静音的测试代码，审查时算违规。
- 静不了音的测试先跳过，子代理写进报告，主窗口收尾时一次问。
- `/git-push` 里其他测试都通过后、推送前理解检查之前问；选"这次不跑"可以继续推送，PR 描述写明哪几条没跑、为什么。
- 项目不播放声音时不多问、不多报告，所以每处都带"项目会播放声音时"这个条件。
- 规则全文只在 `silent-testing` skill 里，各处只写什么时候加载它，不抄规则。

## 涉及文件
`plugins/bb-spec-workflow/` 下，全部修改：
- `skills/exec/SKILL.md`、`skills/revise/SKILL.md`、`skills/git-push/SKILL.md`、`skills/test-webview/SKILL.md`
- `skills/revise/references/fix-by-type.md`、`skills/revise/references/brief.md`、`skills/git-push/references/pre-review.md`
- `agents/test-engineer.md`、`agents/impl-engineer.md`、`agents/prd-reviewer.md`、`agents/prototype-designer.md`

测试：
- `tests/silent-testing-workflow.test.sh` 新建
- `tests/skill-size.test.sh`、`tests/push-branch-rules.test.sh` 修改（字节上限）

## 成品定义
规程文字，原样写入，不是技术变更。

A. `skills/exec/SKILL.md`、`skills/revise/SKILL.md`、`skills/git-push/SKILL.md`：「跑脚本（测试、构建、类型检查、审查）：」下面的代码块之后、「主窗口不得循环等待脚本结束」之前，加一段，前后各空一行，三份逐字一致：

```markdown
项目会播放声音时，跑脚本、起服务、派工之前先加载 `Skill silent-testing`，照它静音，派工时写明项目会播放声音；静不了音的测试先跳过，按它写的时机问。
```

B. `skills/git-push/SKILL.md`「4.3 跑全量测试」最后那个代码块（以「失败 → 立即停止」开头）末尾加一行：

```text
有静不了音的测试没跑 → 其他测试都通过后、进 4.4 之前照 `silent-testing` 问；用户选"这次不跑" → 可继续，记下测试名和原因，写进 PR 描述
```

C. `skills/git-push/references/pre-review.md`，「「规范」段写本次涉及的 PRD 目录……」那一段之前加一段，后面空一行：

```markdown
有静不了音的测试没跑时，「测试」段写明哪几条没跑、为什么，不写"全部通过"。
```

D. `skills/revise/references/fix-by-type.md`「轻量修复判断」代码块里，「修代码前应调用 `Skill code-constraints` 加载代码纪律约束并遵守」下面加一行，缩进和它相同：

```text
       项目会播放声音时再加载 `Skill silent-testing`，照它静音
```

另外，`skills/revise/references/fix-by-type.md`「派发：」那一段末尾接上：项目会播放声音时，在每个 prompt 里写明。

E. `skills/test-webview/SKILL.md` 步骤 1 的代码块：「无头模式」一项保持基线原文（「含 --headless，或 chrome-devtools 以 --browserUrl/--wsEndpoint 连接既有浏览器 → 通过」和「缺失 → 中止；给出上一条带 --headless 的重装命令……」两行），在它后面、「Docker 可用」之前加一项：

```text
静音：只在项目会播放声音时查，看同一份启动参数，从上往下取第一条符合的
    连接既有浏览器（chrome-devtools 的 --browserUrl/--wsEndpoint/--autoConnect，playwright 的 --cdp-endpoint/--endpoint/--extension），带了 --headless 也算
        → 用例静不了音，开跑之前照 `Skill silent-testing` 问用户；选"这次不跑" → 中止，给出上面带 --headless 的重装命令
    启动的是 Firefox 或 WebKit → 无头也不带静音，照 `Skill silent-testing` 静音，改了启动参数的提示重启会话后重跑；找不到静音办法 → 同上一条，开跑之前问用户
    启动的是无头 Chrome/Chromium → 自带静音，通过
```

F. 子代理说明：

```text
agents/test-engineer.md、agents/impl-engineer.md
  「## 指令」第 0 步末尾接上：；项目会播放声音时再加载 `Skill silent-testing`，照它静音
  「## 产出报告」模板里，test-engineer 在「- Red 状态：」那一行后面、impl-engineer 在「- 测试结果：」那一行后面加一行：
  - 没跑（静不了音）：<测试名> — <原因>（没有时不写这一行）
agents/impl-engineer.md
  「- 测试结果：✅ 全部 PASS / ❌ 失败（只列失败用例 + 错误信息）」末尾接上： / ⏭️ N 条通过，K 条没跑（静不了音）
agents/prd-reviewer.md
  「## 指令」第 0 步末尾接上：；项目会播放声音时再加载 `Skill silent-testing`，本次新写或修改的启动代码没静音算违规，和项目级约束同级报告；项目原有的启动代码没静音不算违规，也不列进同类位置，原因：改它要先经用户同意
agents/prototype-designer.md
  「### 跑服务（只在用户同意后）」和「## 对比」两节的列表里，各在"启动前先看……端口……"那一条之前加一条：
  - 项目会播放声音时，启动服务或打开页面之前先加载 `Skill silent-testing`，照它静音；静不了音的写进「待用户确认的问题」，用户答复前不打开会出声的页面
```

G. 简报模板：

```text
skills/exec/SKILL.md
  「- 测试结果：✅ 全部通过（N 个测试） / ❌ 失败列表」末尾接上： / ⏭️ N 条通过，K 条没跑（静不了音）
skills/revise/references/brief.md
  「- 测试结果：✅ 全部通过 / ❌ 仍有失败（列出）」末尾接上： / ⏭️ N 条通过，K 条没跑（静不了音）
```

## 函数清单
### tests/silent-testing-workflow.test.sh
| 函数名 | 职责 |
|---|---|
| `has` | 断言某文件含某段文字 |
| `sec_has` | 断言某文件某一节含某段文字 |

## 协作关系
加载的 `silent-testing` skill 在 `bb-spec-core` 里，写法和现有的 `Skill code-constraints` 相同。`tests/shared-paragraph.test.sh` 已经检查 A 段三份逐字一致，不用改。

## 验证方式
- 测试入口：`bash tests/silent-testing-workflow.test.sh`，写法照 `tests/background-cleanup-rules.test.sh`
- 测试输入：上面列出的 10 份规程文件
- 预期结果：下面每项都有断言，检查整句；文件缺失时报失败
- [ ] exec、revise、git-push 都有 A 段整句，位置在「跑脚本」之后、「主窗口不得循环等待脚本结束」之前
- [ ] git-push「4.3 跑全量测试」一节有 B 整行：其他测试通过后、进 4.4 之前问，选"这次不跑"可继续并写进 PR 描述
- [ ] pre-review.md 有 C 整句；fix-by-type.md 有 D 整句，在 `code-constraints` 那一行之后
- [ ] test-webview 步骤 1：含 `--headless` 通过，指定了 Firefox 或 WebKit 且项目会播放声音时照 `silent-testing` 静音；连接既有浏览器时按项目会不会播放声音分两种处理；旧的「含 --headless，或 chrome-devtools 以」整句不再出现
- [ ] test-engineer、impl-engineer、prd-reviewer 第 0 步指到 `silent-testing`；prd-reviewer 写明没静音算违规
- [ ] prototype-designer 的「跑服务」「对比」两节各有一条，都在端口检查那一条之前
- [ ] 上面每一处都带"项目会播放声音"这个条件
- [ ] `tests/skill-size.test.sh` 的上限随改动放宽，`tests/push-branch-rules.test.sh` 的 git-push 上限同步
- [ ] `tests/` 下其他测试全部通过
