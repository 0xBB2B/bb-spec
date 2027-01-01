---
name: 01-silent-testing-skill
description: 在 bb-spec-core 新建 silent-testing skill，写全静音和静不了音测试的规则，并登记到 README 等处
---
# 新建 silent-testing skill

## 目标
bb-spec-core 有一个 `silent-testing` skill，写全"测试不出声"的规则；不走流程、直接让 AI 写测试时也会按描述自动加载。

## 业务规则（来源：PRD 01-muted-run、02-unmutable-tests）
- 跑测试、起服务、界面对比、为画原型打开现有页面，都不从用户的扬声器出声，主窗口和子代理一样；不走流程时也一样。
- 新写或修改启动浏览器、App、播放器的测试代码时默认静音。只让浏览器不显示窗口不算静音：自己写代码启动的 Chrome 要加 `--mute-audio`；Playwright、Puppeteer 只有启动无头 Chrome/Chromium 时自带静音，Firefox、WebKit 无头也不带。
- 静音办法的顺序：程序自带的静音开关 → 模拟的播放器或模拟的声音设备。不改系统音量，不切换声音输出设备，不为静音改产品代码。
- 能静音的声音测试照常跑，不删、不跳过、不放宽；靠送到扬声器之前的数据、播放状态或输出的音频文件判断。
- 项目原有测试：加参数或环境变量能静音 → 直接加不问；要改测试代码 → 先不改，列出文件、行号、改法，用户同意才改。
- 用户明确说要听 → 只有这一次放出声音。项目不播放声音 → 照原来的方式跑，不提问、不报告。
- 静不了音的测试有三种：找不到静音办法、静音后测的东西会变、要改原有测试代码而用户还没同意。先跳过，其他照跑，收尾时一次问；没跑的写"没跑"，不算通过，不写"全部通过"。
- 子代理遇到 → 跳过并写进报告，由主窗口问。`/git-push` 在推送前问，选"这次不跑"仍可推送，PR 描述写明。
- 项目约束：五份 README 同一次改动里一起改，内容一致；skill 用条文式写法（「用词」一节外不用"必须、禁止、一律、务必、绝对"和加粗）。

## 涉及文件
- `plugins/bb-spec-core/skills/silent-testing/SKILL.md` 新建
- `plugins/bb-spec-core/skills/tdd-workflow/SKILL.md` 修改
- `plugins/bb-spec-core/.claude-plugin/plugin.json` 修改
- `README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md` 修改
- `tests/silent-testing-skill.test.sh` 新建（测试）
- `tests/clause-style.test.sh`、`tests/skill-size.test.sh` 修改（测试：登记新文件和字节上限）

## 成品定义
规程文字，原样写入，不是技术变更。

`plugins/bb-spec-core/skills/silent-testing/SKILL.md` 全文：

`````markdown
---
name: silent-testing
description: 测试不出声——项目会播放声音时，跑测试、起服务、对比界面都不从用户的扬声器放出来，声音测试照常判断对错；静不了音的测试先跳过，收尾时一次问用户。触发：写或跑会播放声音的测试（网页音视频、Web Audio、App 音效、游戏、语音、音频库）、写启动浏览器或 App 的测试代码、启动会出声的服务；被 test-engineer/impl-engineer/prd-reviewer/prototype-designer 及 /exec、/revise、/git-push、/test-webview 显式加载。跳过：项目和这次要跑的测试都不播放声音、用户自己试用产品。
user-invocable: false
---

# 测试不出声

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- **静不了音的测试**：没法在不出声的情况下跑的测试，有三种：找不到静音办法；静音后测的东西会变，如把音箱放出的声音录回来；要改项目原有测试代码才能静音，用户还没同意。
- **主窗口**：用户直接对话的会话，子代理由它派出。
- **简报**：流程结束时发给用户的总结；不在流程里时，指这次任务的最后一条回复。

## 怎么静音

跑测试、起服务、拿实际界面和原型对比、为画原型打开现有页面时，声音不得从用户的扬声器放出来。原因：用户正在同一台电脑上做别的事。

新写或修改启动浏览器、App、播放器的测试代码时，启动方式应默认静音。不显示窗口不等于静音：

```
Playwright、Puppeteer 启动的无头 Chrome/Chromium，含用它们的无头浏览器 MCP → 自带静音，不用加
有窗口的 Chrome/Chromium → 加 --mute-audio
自己写代码启动的 Chrome/Chromium，带不带 --headless 都一样 → 加 --mute-audio
Firefox，无头也不带静音 → 把偏好设置 media.volume_scale 设成字符串 "0.0"
连接用户正在用的浏览器 → 改用上面几种；改不了的算静不了音
WebKit（无头也不带静音）和其他程序 → 用程序自带的静音开关；没有开关就换成模拟的播放器或模拟的声音设备
```

- 派 script-runner 时，把静音参数或环境变量写进传给它的命令。
- 不得改系统音量，不得切换系统的声音输出设备，不得为了静音改产品代码。
- 能静音的声音测试应照常跑，不得为了静音删掉、跳过或放宽判断标准。判断对错看声音送到扬声器之前的数据、播放状态或输出的音频文件。
- 用户明确说要听时，只有这一次放出声音，之后恢复静音。
- 项目和这次要跑的测试都不播放声音时，照原来的方式跑，不为声音提问，报告里不写声音。

项目原有的测试会出声时：

```
加启动参数或环境变量就能静音 → 直接加，不问
要改测试代码才能静音 → 先不改，算静不了音；记下 `文件:行号` 和改法，问的时候列出来，用户同意才改
```

## 静不了音的测试

- 先跳过它，其他测试和后面的工作照常进行，中途不问。没跑不算失败，不挡后面的步骤。
- 测试结果写"N 条通过，K 条没跑（静不了音）"。没跑的不得算进通过，也不得写"全部通过"。
- 子代理跳过后不自己问，在报告里写一行「没跑（静不了音）：<测试名> — <原因>」，要改测试代码的再写 `文件:行号` 和改法，由主窗口问；prototype-designer 写进「待用户确认的问题」。

主窗口什么时候问：

```
/exec、用户直接调用的 /revise → 发完简报后问，和「收尾时的常驻服务」「无关发现」放进同一次 AskUserQuestion；之后调起的 /revise 又交回新的，再问一次，只问新的
被 /exec、/git-push 调起的 /revise → 不问，把清单写在简报后面交回调用方
/git-push → 全量测试里其他测试都通过后、推送前理解检查之前问；选过"这次不跑"的，本次 /git-push 重跑测试时不再问；之后 /revise 又交回新的，或选过"现在放声音跑"的要重跑，推送前再问一次，只问这些
/test-webview 的浏览器没法静音：连的是用户正在用的浏览器，或启动的 Firefox、WebKit 找不到静音办法 → 用例全都静不了音，没有别的可先跑，开跑之前问
不在流程里 → 发完最后一条回复的结果后问
```

提问之前先在正文列清单：

```
## 静不了音的测试
1. <测试名> — <原因>
   运行命令：<命令>
   改法：<文件:行号> <改成什么>（只有要改测试代码的才写这一行）
```

再用 AskUserQuestion 问，两类都有时是两个问题，只有一类时只问那一个：

| 哪一类 | 问题 | 选项，按顺序 |
|---|---|---|
| 要改测试代码才能静音的 | 上面 N 条测试要改测试代码才能静音，怎么办？ | "改成静音再跑"（说明：只改清单里列出的位置，标推荐）、"现在放声音跑"（说明：会从扬声器出声）、"这次不跑"（说明：记进待解决） |
| 其余的 | 上面 N 条测试没法静音，现在能放声音跑吗？ | "现在放声音跑"（说明：会从扬声器出声）、"这次不跑"（说明：记进待解决） |

```
改成静音再跑 → 只改清单里列出的位置，再跑这几条；改动按所在流程的 commit 规定提交
现在放声音跑 → 只跑这几条；同意只管这一次，下次照常先跳过再问
这次不跑     → 补进简报「待解决」：测试名、原因、运行命令
               /git-push 继续往下走，PR 描述的「测试」段写明哪几条没跑、为什么
跑了有失败的 → 按所在流程里测试失败的规定处理
```
`````

`plugins/bb-spec-core/skills/tdd-workflow/SKILL.md`，在文件最后一段后面空一行加：

```markdown
项目会播放声音时，写测试、跑测试之前先加载 `silent-testing` skill，照它静音。
```

`plugins/bb-spec-core/.claude-plugin/plugin.json` 的 `description`：把「代码纪律（注释、反过度设计、外科手术式改动）；」换成：

```text
代码纪律（注释、反过度设计、外科手术式改动）、测试不出声；
```

五份 README 各改两处。第一处是 bb-spec-core 那一行表格，在「代码纪律」后面加一项；第二处是在 `code-constraints` 那一条下面加一条：

```text
README.md
  「代码纪律 + 3 个被动 hook」 → 「代码纪律 / 测试静音 + 3 个被动 hook」
  - **`silent-testing`** — 测试不出声:项目会播放声音时,跑测试、起服务、对比界面都不从扬声器放出来,声音测试照常判断对错;静不了音的测试先跳过,收尾时一次问用户
README.zh-TW.md
  「程式碼紀律 + 3 個被動 hook」 → 「程式碼紀律 / 測試靜音 + 3 個被動 hook」
  - **`silent-testing`** — 測試不出聲:專案會播放聲音時,跑測試、起服務、對比介面都不從喇叭放出來,聲音測試照常判斷對錯;無法靜音的測試先跳過,收尾時一次問使用者
README.en.md
  「code discipline + 3 passive hooks」 → 「code discipline / silent testing + 3 passive hooks」
  - **`silent-testing`** — Silent testing: when a project plays sound, running tests, starting services and comparing UI never play through the speakers, while sound tests still run and judge results as usual; tests that cannot be muted are skipped first and raised with the user once at the end
README.ja.md
  「コード規律 + 3 つの受動 hook」 → 「コード規律 / テストの消音 + 3 つの受動 hook」
  - **`silent-testing`** — テストの消音:音を鳴らすプロジェクトでは、テスト実行・サービス起動・画面比較のどれもスピーカーから音を出さず、音のテストは通常どおり合否を判定;消音できないテストは先に飛ばし、最後にまとめて一度だけユーザーに確認
README.ko.md
  「코드 규율 + 3개 수동 hook」 → 「코드 규율 / 테스트 음소거 + 3개 수동 hook」
  - **`silent-testing`** — 테스트 음소거: 소리를 재생하는 프로젝트에서 테스트 실행·서비스 시작·화면 비교 모두 스피커로 소리를 내지 않으며, 소리 테스트는 평소대로 합격 여부를 판정; 음소거할 수 없는 테스트는 먼저 건너뛰고 마지막에 한 번에 사용자에게 확인
```

## 函数清单
### tests/silent-testing-skill.test.sh
| 函数名 | 职责 |
|---|---|
| `has` | 断言某文件含某段文字 |
| `sec_has` | 断言某文件某一节含某段文字 |

## 协作关系
测试用 `tests/lib/md.sh` 的 `md_section` 取小节。无外部依赖。

## 验证方式
- 测试入口：`bash tests/silent-testing-skill.test.sh`，写法照 `tests/background-cleanup-rules.test.sh`（`PASS`/`FAIL` 计数，结尾打印"通过 N，失败 M"，有失败退出码非 0）
- 测试输入：`plugins/bb-spec-core/skills/silent-testing/SKILL.md`、`tdd-workflow/SKILL.md`、五份 README
- 预期结果：下面每项都有断言，检查整句，不只查半句；文件缺失时报失败，不报错退出
- [ ] frontmatter：`name: silent-testing`、`user-invocable: false`，description 含触发和跳过两部分
- [ ] 「怎么静音」一节：不得从用户的扬声器放出来；不显示窗口不等于静音；自己写代码启动的 Chrome/Chromium，带不带 `--headless` 都一样，加 `--mute-audio`；Playwright、Puppeteer 启动的无头 Chrome/Chromium 自带静音；Firefox 设 `media.volume_scale`；没有开关换成模拟的播放器或模拟的声音设备
- [ ] 同一节：不得改系统音量、不得切换声音输出设备、不得为了静音改产品代码；能静音的声音测试不得删掉、跳过或放宽判断标准；用户明确说要听时只有这一次；不播放声音时不提问、报告里不写
- [ ] 同一节：加参数或环境变量 → 直接加，不问；要改测试代码 → 先不改，用户同意才改
- [ ] 「静不了音的测试」一节：先跳过、中途不问；"N 条通过，K 条没跑（静不了音）"；不得写"全部通过"；子代理报告「没跑（静不了音）：<测试名> — <原因>」
- [ ] 同一节的提问时机：`/exec` 和直接调用的 `/revise` 发完简报后、和常驻服务、无关发现同一次问；被调起的 `/revise` 不问、交回清单；`/git-push` 在推送前理解检查之前问
- [ ] 同一节的两个问题原文和选项：改成静音再跑 / 现在放声音跑 / 这次不跑；四种答复各自的处理
- [ ] tdd-workflow 指到 `silent-testing`；五份 README 都有 `silent-testing` 一条，位置都在 `code-constraints` 之后
- [ ] `tests/clause-style.test.sh` 的 REQUIRED 登记新 skill；`tests/skill-size.test.sh` 的上限：新 skill 5900 字节，tdd-workflow 从 2000 改成 2100
- [ ] `tests/validate.sh`、`tests/readme-structure.test.sh` 通过
