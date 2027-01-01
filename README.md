<p align="center">
  <img src="./assets/banner.jpg" alt="bb-spec — A light-weight protocol for building trust" width="100%" />
</p>

<h1 align="center">📐 BB-Spec</h1>

<p align="center">
  <strong>一条 PRD 驱动的 Claude Code 流水线,把模糊需求一路带到可交付的代码。</strong>
</p>

<p align="center">
  每个阶段可追溯、可断点恢复、经对抗验证 —— 辅以 Go / Vue + bun / TDD / Git 纪律的技术栈约束套件。
</p>

<p align="center">
  <a href="https://github.com/0xBB2B/bb-spec/actions/workflows/ci.yml?query=branch%3Amain"><img src="https://img.shields.io/github/actions/workflow/status/0xBB2B/bb-spec/ci.yml?branch=main&style=for-the-badge&logo=github&label=CI" alt="CI 状态" /></a>
  <a href="https://github.com/0xBB2B/bb-spec/releases"><img src="https://img.shields.io/github/v/release/0xBB2B/bb-spec?include_prereleases&style=for-the-badge&logo=github&color=blue" alt="GitHub release" /></a>
  <a href="https://github.com/0xBB2B/bb-spec/stargazers"><img src="https://img.shields.io/github/stars/0xBB2B/bb-spec?style=for-the-badge&color=yellow&logo=github" alt="GitHub Stars" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge" alt="MIT License" /></a>
  <a href="https://docs.anthropic.com/en/docs/claude-code/overview"><img src="https://img.shields.io/badge/Claude%20Code-Plugin-D97757?style=for-the-badge&logo=anthropic&logoColor=white" alt="Claude Code Plugin" /></a>
  <a href="https://bb-spec.0xbb.me/"><img src="https://img.shields.io/badge/Homepage-bb--spec.0xbb.me-D97757?style=for-the-badge" alt="主页" /></a>
</p>

<p align="center">
  <strong>简体中文</strong> · <a href="./README.en.md">English</a> · <a href="./README.zh-TW.md">繁體中文</a> · <a href="./README.ja.md">日本語</a> · <a href="./README.ko.md">한국어</a>
</p>

<p align="center">
  <a href="#-它解决什么问题">它解决什么问题</a> ·
  <a href="#-安装">安装</a> ·
  <a href="#-日常命令">日常命令</a> ·
  <a href="#-核心流水线-prd--ship">核心流水线</a> ·
  <a href="#-阶段一览">阶段一览</a> ·
  <a href="#-配套约束-skills">约束 Skills</a> ·
  <a href="#-默认启用的-hooks">Hooks</a> ·
  <a href="#-设计渊源借鉴与对比">设计渊源</a>
</p>

---

## ✨ 它解决什么问题

**为什么这条流水线靠得住**——每次交接物都是**磁盘上的文档**、不是会话里的临时记忆,这是它能断点续、能换 AI 接手、能逐级追溯的根本。

- **三 Agent 隔离执行**——Impl Agent *物理上看不到 PRD*,只看测试,无法「照着意图蒙混」;测试、实现、审查由互相看不见的三方分别完成。
- **磁盘文档作为唯一交接物**——每阶段交接的是文件而非会话记忆,因此跨会话、`/clear` 乃至换一个模型接手都能无损续接。
- **代码 ⇄ PRD 经 git 双向可查**——代码是唯一事实来源,PRD 只写为什么,同目录的 TECH.md 记技术决策和是谁定的;每个 commit 带需求标记,从功能能找到代码,从函数能查回当时的需求与取舍,中间没有需要人工同步、会过时的规则文档。

---

## 📦 安装

BB-Spec 拆成**四个可独立安装的子 plugin**——只装你需要的约束层。

先添加一次 marketplace(在 Claude Code 里执行):

```bash
/plugin marketplace add 0xBB2B/bb-spec
```

再按需安装对应层:

| 子 plugin | 装了得到什么 | 安装命令 |
|---|---|---|
| **bb-spec-core** _(推荐基座)_ | TDD / 版本策略 / Git 纪律 / 代码纪律 / 测试静音 + 3 个被动 hook | `/plugin install bb-spec-core@0xbb2b` |
| **bb-spec-workflow** _(核心功能)_ | prd → plan → exec → doc-update → revise → git-push(+ 可选 test-webview / test-api e2e)、quiz 理解检查、git-clone 一次性初始化 + 8 个 subagent | `/plugin install bb-spec-workflow@0xbb2b` |
| **bb-spec-backend** | Go / REST API / 数据库 / 认证 / 授权 / 可观测性 / 服务治理 / 配置约束 | `/plugin install bb-spec-backend@0xbb2b` |
| **bb-spec-frontend** | Vue 3 + TS + Vite + Tailwind + bun 技术栈与工程约定 | `/plugin install bb-spec-frontend@0xbb2b` |

按需取用——例如只要纪律与工作流、不要技术栈意见:装 `bb-spec-core` + `bb-spec-workflow`;想要全套:四个全装。

或手动添加到 `~/.claude/settings.json`(只 enable 你想要的):

```json
{
  "extraKnownMarketplaces": {
    "0xbb2b": {
      "source": { "source": "github", "repo": "0xBB2B/bb-spec" }
    }
  },
  "enabledPlugins": {
    "bb-spec-core@0xbb2b": true,
    "bb-spec-workflow@0xbb2b": true,
    "bb-spec-backend@0xbb2b": false,
    "bb-spec-frontend@0xbb2b": false
  }
}
```

---

## 🚀 日常命令

还没装？先看[安装](#-安装)。

日常要手动敲的 7 条命令:

| 命令 | 做什么 | 何时用 |
|---|---|---|
| `/prd` | 质疑→澄清→拆解,需求对齐后请你选定技术选型和算法,落盘 PRD(有技术决策时连同 TECH.md)+ AGENTS.md 后请你读完批准需求,通过就自动跑 plan → exec → doc-update;plan 有技术变更时再停下请你逐字段确认 | 新需求开工、要改已合并功能的行为 |
| `/prototype` | 先读项目根的 DESIGN.md(没有就起草),照项目整体界面画出改动所在的整个页面,派原型子代理用统一的蓝图外壳出 HTML 原型(主对话只派工和传话),新建或修改 DESIGN.md 时先画一页「设计规范」给你确认,改到你说"可以";`/prd`、`/revise` 改界面时自动调用 | 想先看样子,不走完整需求流程 |
| `/revise` | 按根因诊断→定向修正→回归验证,修完自动跑 doc-update | 有 bug、结果和预期不符 |
| `/git-push` | pre-review 自查 + 推 + 开 PR | 准备提 PR |
| `/quiz` | 按本分支 PRD 和代码改动出选择题,考你清不清楚这个分支实际做了什么、是不是你要的;答错时你选是自己没看懂,还是 AI 做偏了;每个分支最多挑 3 个最重要的核心点出题,尽量功能点、算法点、分支判断点各一道 | 推送前想确认 AI 做的就是你要的;`/git-push` 测试后也会自动检查,还有没考或没答对的题就考一轮 |
| `/exec` | 从断点接着执行 plan | 中断或 `/clear` 之后 |
| `/doc-update` | 检查整个仓库的文档与代码是否一致 | 想把整个仓库查一遍时(`/exec`、`/revise` 收尾已自动查本分支范围) |

首次接入用 `/git-clone`(拉远程项目到本地 + 落 `.bb-spec.yaml`);可选命令:`/test-webview` / `/test-api`(前端 / 后端 e2e)。

---

## 🔁 核心流水线 `prd → ship`

```
 (可选) /git-clone ──► 拉远程 + 落 .bb-spec.yaml
   │
 /prd ══► /plan ══► /exec ══► /doc-update ──► /git-push
 做什么   怎么做    Red→Green 文档追平代码    pre-review+开 PR
                    →Review

 ══► 自动衔接(plan 有技术变更、要用 TECH.md 以外的技术或需设计裁决时停下)
 ──► 由你手动触发

 (可选) /test-webview · /test-api — 提 PR 前多加一道检查:
        前端 e2e / 后端 e2e,挂在 /doc-update 与 /git-push 之间

 /quiz(随时自测)— 按 PRD 和代码改动出选择题,答错分清是没看懂还是 AI 做偏了
        /git-push 跑完测试后自动检查,还有没考或没答对的题就考一轮;有没处理的偏差或没答对就不推送

 /revise(随时介入,按根因路由,修完自动跑 /doc-update)
   PRD 缺陷 → 改本分支 PRD   ·   实现偏离 → TDD 修复   ·   大的需求变更 → /prd

 /doc-update(手动)— 扫整个仓库的文档与代码漂移 → 默认改文档,代码违反项目约束才停下问 → 挂 /revise
```

### 🎯 阶段一览

- **`/git-clone`** — *一次性 onboarding*:把远程仓库拉到本地、写好 `.bb-spec.yaml`。
  - **AskUserQuestion 两连**:① 单 repo / 多 repo 工作区(决定目录结构) ② `base_dir`(决定后续所有 bb-spec 交付物落点)
  - **多 repo 工作区**建统一父目录 + 各成员仓库独立 clone(复原构建工具期待的相对布局),禁嵌套、禁覆盖
  <details><summary>更多细节</summary>

  - 职责严格收敛:**只**拿代码 + 写 `base_dir`,不读代码、不装依赖

  </details>

- **`/prd`** — 新需求的唯一入口,回答**「做什么、为什么」**。要改已合并功能或老代码的行为时也从这里开始(再小也算,例如把超时从 120 秒改成 600 秒、把按钮文字从「提交」改成「保存」),新开一份 PRD 记下这次的取舍。
  - 质疑前置(允许结论是「不值得做」)→ 递进澄清 → 拆解,对齐阶段**只读**,需求涉及界面时先出 HTML 预览页请你确认;落盘 PRD 后弹窗请你读完**批准需求**,通过后自动跑 `/plan` → `/exec` → `/doc-update`;落盘前先列出技术选型和算法的候选与推荐请你逐项选定(选中新技术即同意引入),结果连同决策人(用户指定 / 用户采纳 AI 建议)写进 PRD 目录的 TECH.md;plan 里新增或修改表结构、接口、数据格式、配置时再请你逐字段确认一次
  - 落盘 **PRD**(`docs/prd/<日期>.<主题>/`:背景、目标、非目标、用户故事、可测的约束与验收、决策记录)和 **AGENTS.md**(对整个项目生效的约束,如「禁止泛型」)
  - 之后每个 commit 带 `Requirement: <PRD 目录名>` 标记:`git log -L :函数:文件` 就能列出改过这个函数的需求,读对应 PRD 的决策记录就知道当时为什么这样设计
  <details><summary>更多细节</summary>

  - 拿到别人写的需求文档时,用 `/prd @文档.md` 导入(支持本地 `.md`、`.txt`、`.pdf`,可一次带多份):原文拆成带出处的条目,逐条核查和现有代码、AGENTS.md、约束类 skill 有没有冲突,按章节分批请你逐条确认,有问题的逐条追问,再整理成 PRD;原文每条的去向记在决策记录的原文对照表里
  - PRD 在本分支内可改(实施中发现方案问题直接改它),合并后冻结;**代码是「现在做什么」的唯一来源**,PRD 只回答「为什么」,技术决策查同目录的 TECH.md
  - 支持多仓库工作区(如 `docs/` 与各服务是独立仓库):PRD 与 AGENTS.md 放在文档仓库,每个仓库的 commit 都带标记

  </details>

- **`/plan`** — PRD → 自包含、**函数级**实施计划,回答**「怎么做」**。
  - 每文件一独立问题,详细到函数名与职责;声明式产物(DDL / API 契约 / 数据格式 / 配置)**直接内联最终成品**,exec 原样落盘
  - 由 `/prd` 自动调用;只用项目已在用的和 TECH.md 里定下的技术与算法,超出时停下请你选定并写进 TECH.md;plan 新增或修改表结构、接口、数据格式、配置(技术变更)时,把每项的字段逐行列在简报里(修改的标出旧 → 新)请你逐字段确认后再跑 `/exec`,没有技术变更就直接跑 `/exec`
  <details><summary>更多细节</summary>

  - plan 只在执行期间存在,全部完成后由 `/exec` 删除,避免和 PRD 重复;删除前把确认过的表、接口、数据格式、配置原文搬进 TECH.md 留档

  </details>

- **`/exec`** — **三 Agent 隔离执行**,核心反作弊设计。
  - *Test* Agent 只读 PRD 约束写失败测试(Red)
  - *Impl* Agent **看不到 PRD**,只看测试 + 函数清单写实现(Green),无法「照着意图作弊」;引入新技术以 TECH.md 里定下的为界
  - *Review* Agent 对照 PRD 验收与 AGENTS.md 检查并过一遍鲁棒性/安全视角,只读不写
  <details><summary>更多细节</summary>

  - *Review* 每指出一个问题,同时列出仓库里别处的同类位置;核实成立的当轮一起修,它指出的测试缺口也当轮补上
  - 每步进度写 `PROGRESS.md`,token 耗尽也能**无损续接**
  - 实施中发现方案有问题,停下让你选:改代码 / 改本次 PRD / 暂停;小改就地改,大改回到 `/prd` 重新批准
  - 全部完成后自动跑 `/doc-update` 收尾模式,让本次 PRD 和 README 等文档追平实际交付

  </details>

- **`/doc-update`** — 文档与代码**一致性体检**。
  - 四类发现:doc-stale(根文档过期)/ prd-stale(本分支 PRD 与交付不符)/ code-violation(代码违反 AGENTS.md,或和 DESIGN.md 对不上)/ agents-conflict(项目约束互相矛盾)
  - **代码是事实、文档追平代码**;改代码一律先问、挂回 `/revise` 走 TDD;已合并的 PRD 任何模式都不碰
  - **收尾模式**(`--tail`):`/exec`、`/revise` 结束时自动调用,只处理本分支改动涉及的范围
  <details><summary>更多细节</summary>

  - 维护项目根的 **ARCHITECTURE.md** 大纲(有哪些模块、各在哪、怎么协作,数据表与 API 只写概览,另有「技术栈和算法」一节只写名字):全仓模式没有时读代码起草,批准后落盘;收尾模式随本分支增删、搬迁模块或改动数据表、API 分组自动追平。AI 了解现状时先读它定位模块,再读代码

  </details>

- **`/quiz`** — 理解检查:用选择题确认你清楚这个分支实际做了什么、是不是你要的。
  - 出题材料只有本分支 PRD、代码改动和 commit 正文;标准答案取自实际代码,附 `文件:行号` 或 PRD 原句
  - 答错时你自己选:「我理解错了」换一道题再答(同一处最多换 2 次),「这不是我要的」记成偏差,给出 `/revise` 或 `/prd` 去向
  - 每个分支从改动里最多挑 3 个最重要的核心点存成题目清单,尽量功能点、算法点、分支判断点各一个,挑做错了损失最大的;挑中的都答对就算通过;代码改了先核对原来的答案,答案变了才重考;全部通过后不补新题
  <details><summary>更多细节</summary>

  - 题目清单存在本地缓存目录,不进 git;代码改没改按文件内容比较,rebase 不会让进度丢失
  - 拦不住你自己去翻清单文件或另问 AI,它只是提醒你去弄懂,不是强制

  </details>

- **`/git-push`** — 用户触发的推送 + PR 流程(单 / 多仓库)。
  - 本机装了 `ocr`([open-code-review](https://github.com/alibaba/open-code-review))时,rebase 后先跑一次 `ocr review`:Claude 逐条读代码核实,按 🔴/🔶/🔷 列出建议修复项,你勾选后交给 `/revise` 修
  - 存在 AGENTS.md、本分支 PRD 或本分支 commit 指向已合并 PRD 时先跑**分支规范自查(pre-review)**:subagent 比对项目约束、PRD 与 commit 正文的改动说明 vs 分支 diff,违规循环修复
  - 起草 **6 段 PR 描述**(背景 / 需求 / 方案 / 结果 / 测试 / 规范,< 50 行)直接用作 PR body
  <details><summary>更多细节</summary>

  - 全量测试通过后调用 `/quiz` 做**推送前理解检查**:有你标过、还没处理的偏差或这一轮没答对就停下;偏差可以选去修,或撤回、接受现在的做法,撤回的写进 PR 描述;可以选「本次跳过」(有没处理的偏差时不给跳过);结果写进 PR 描述,如「推送前理解检查:通过(3/3)」
  - PR 标题跟随仓库 commit 风格,描述带 `Requirement:` 标记;仓库需只允许 squash 合并(GitHub 只勾「Allow squash merging」并把默认说明设为「Default to pull request title and description」,主分支规则集的「Allowed merge methods」也只留 Squash;GitLab 选「Fast-forward merge」,squash 设为「Require」,squash 说明模板填 `%{title}`、空一行、`%{description}`),每个 PR 在主分支上只留一个 commit,说明就是 PR 标题和描述,开发中途推翻的 commit 不进主分支

  </details>

- **`/revise`** — 随时介入的异常处理。
  - 先读代码确认现状、经 `git log -L` 查回相关 PRD,再把偏差**归因**为三类:*PRD 缺陷*、*实现偏离*、*需求变更*
  - 需求变了(*PRD 缺陷*、*需求变更*):只在本分支 PRD 上改,并记进它的决策记录;PRD 已合并或没有 PRD 时停下,转 `/prd` 新开一份
  - bug、安全、鲁棒性问题(*实现偏离*):已合并的 PRD 也在这里修,修订原因和取舍(选了什么、否掉了什么、为什么)写进 commit 正文
  <details><summary>更多细节</summary>

  - 定出根因后先搜全同一个根因牵连的其他位置(调用处 + 同样的错误写法),列表通报后和你报的那一处同一轮修完;只有某一处需要你取舍时才停下问
  - 干活时碰到的无关问题只记不改:`/exec`、`/revise` 收尾和 `/git-push` 推送前各合成一张清单问你一次,选中的在当前分支修完,进同一个 PR
  - 本次在后台开的常驻服务(dev server、预览服务等):`/exec`、`/revise` 收尾和 `/git-push` 切回 main 前列出来问你留哪些,默认全部停掉;worktree 模式删 worktree 前直接停掉。子代理默认前台跑命令,交回报告前停掉自己启动的进程,超过 10 分钟的脚本用插件自带的 `run-in-group.sh` 按进程组启动、等待和停止
  - 所有需修复的 review 发现都汇入此处
  - 修完自动跑 `/doc-update` 收尾模式

  </details>

- **`/test-webview`** — (可选) 前端 / 网页项目的**交互验收**。
  - Docker 整栈拉起(首次确认后记住,跑完 `down -v` 清理),浏览器 MCP 驱动真实浏览器
  - **每个用例派隔离串行 subagent**,几百用例也不爆主上下文;全程串行(浏览器单实例)
  - 用例自动从本分支 PRD 的验收与验证路径归纳生成(不读已合并的历史 PRD);跑前**覆盖对齐**,缺口不静默漏测;失败转 `/revise`
  <details><summary>更多细节</summary>

  - 需浏览器 MCP(playwright / chrome-devtools)

  </details>

- **`/test-api`** — (可选) 后端**接口 e2e**。
  - `compose.e2e.yaml` 拉起整栈,md 用例**机械渲染为单文件 Bun TS runner**,`bun run` 一次跑完
  - **零 subagent、零并发**——HTTP 是确定性脚本,时钟共享禁并发
  - **时间敏感规则**(token 过期、订单超时、积分过期)经 `/test/advance-time`、`/test/backdate`、`/test/trigger-job` 协议测
  <details><summary>更多细节</summary>

  - 应用侧**产双 image**:test image 带 `/test/*` 路由 + `ENV TESTAPI=1`;生产 image **物理排除** `/test/*` 源码;`/test/healthz` 探测失败即中止、禁降级

  </details>

**附带产物**

- **8 个编排 subagent**(被上述环节驱动):`test-engineer` / `impl-engineer` / `prd-reviewer` / `webview-test-runner` / `pre-reviewer` / `prototype-designer` / `code-investigator` / `script-runner`
- **3 个被动 hook**(自动生效):拦截 main commit、依赖版本自检、后台脚本不循环等待

---

## 🧩 配套约束 Skills

向流水线灌入规则——只装你需要的层。

### bb-spec-core — 通用纪律

- **`tdd-workflow`** — Red-Green-Refactor 纪律,覆盖增 / 改 / 删三场景标准流程
- **`version-policy`** — 引入项目里原来没有的新技术(库、框架、语言、数据库、中间件、工具、镜像、CI Action、外部服务)前逐项列出用途和为什么非它不可,用户批准后才能用,插件默认栈和用户点名的也一样(在 `/prd` 技术方案讨论里选定、写进 TECH.md 的视为已批准);钉版本前先查依赖官方最新版,禁凭训练记忆
- **`git-workflow`** — 分支决策、阶段性 commit、六段式 PR 描述、合并后清理
- **`code-constraints`** — 代码纪律:默认不写注释、只在原因看不出来时写;禁未要求的功能、抽象和防御;只改必须改的代码
- **`silent-testing`** — 测试不出声:项目会播放声音时,跑测试、起服务、对比界面都不从扬声器放出来,声音测试照常判断对错;静不了音的测试先跳过,收尾时一次问用户

### bb-spec-backend — 后端技术框架约束

- **`golang-constraints`** — Go 全生命周期:三层架构、禁单实现 interface、测试服从生产设计
- **`golang-testing`** — Go 测试组织:测试文件与实现文件 1:1 对应、默认 table-driven + t.Run 子测试、函数字段式 mock、覆盖率目标
- **`api-design`** — REST 设计:资源命名、分页、`A-BBB-CCCC` 结构化错误码
- **`database-constraints`** — 应用层 UUIDv7 主键、软删除 + 联合 UNIQUE、DB 管理时间戳、全链路 UTC
- **`auth-constraints`** — 认证(authN):双 token(JWT + 不透明 refresh)轮换 + 重放检测、滑动续期、argon2id
- **`authz-constraints`** — 授权(authZ):默认拒绝、判定集中、粗粒度角色 + 细粒度资源 ownership 两级校验防 IDOR
- **`observability-constraints`** — 日志 / 链路 / 指标基于 OTel:一处装配、JSON 日志带稳定 trace_id、状态码→日志级别单点映射
- **`service-constraints`** — 运行时治理:关闭有超时兜底、写幂等、重试仅幂等且退避、错误码只在边界层转
- **`config-constraints`** — 配置载体三分:env/secret 装启动必需且不热更、yaml/configmap 装可热更默认值、DB 装动态业务配置;核心凭据下沉 DB 须 envelope encryption

### bb-spec-frontend — 前端技术框架约束

- **`vue-constraints`** — Vue 3 + TypeScript + Vite + Tailwind + bun 技术栈约束(默认栈引入前经用户批准,用户可否决)
- **`frontend-constraints`** — 工程约定:未识别的错误码显示通用提示、服务端状态与客户端状态分开

---

## 🔄 版本与更新 / Versioning

```bash
claude plugin update bb-spec-workflow@0xbb2b   # 在终端里更新某个子 plugin
```

一次更新全部:在会话里运行 `/plugin`,到 **Marketplaces** 页选 `0xbb2b`,再选 **Update marketplace**。

四个子 plugin 共用同一条同步版本线。

---

## 🪝 默认启用的 Hooks

每个 hook 随「负责该关注点的子 plugin」一起发布——装了对应 plugin 才有。

| Hook | 所属子 plugin | 触发时机 | 作用 |
|---|---|---|---|
| `git-workflow-guard` | bb-spec-core | PreToolUse(Bash) | 拦截 `main` / `master` 分支的 `git commit`;其余 git 流程动作(开分支 / push / worktree / merge / PR)放行并注入 git-workflow 纪律与实时 git 状态 |
| `dep-version-check` | bb-spec-core | PostToolUse(Write\|Edit\|MultiEdit) | 编辑依赖文件后注入「先查官方最新版」自检提示,并提醒没批准的新技术要撤回、先列清单请用户批准 |
| `background-script-wait` | bb-spec-core | Stop | 发现本会话没提示过的运行中后台命令时提示一次:Claude 不循环等待、直接结束回合,之后这类脚本交给跑脚本的子代理,常驻服务不等 |

### ⚙️ Hook 开关速查

| 场景 | 开关 |
|---|---|
| 临时允许 main commit | 临时禁用 `bb-spec-core` |
| 跳过后台脚本提示 | 临时禁用 `bb-spec-core` |

---

## 🛠️ 推荐配套

### AGENTS.md:项目约束与查询规矩

`/prd` 把对整个项目生效的约束(如「禁止泛型」「SQL join 不超过 3 张表」)写进项目根的 `AGENTS.md`,只属于某个功能的约束写进 PRD,同一条约束不会写两处。`AGENTS.md` 里还有一节「查功能、查问题的规矩」:回答「系统现在怎么做」必须先读代码并给出 `文件:行号`;查「为什么」用 `git log -L` 找到改过该函数的需求再读 PRD;PRD 和代码不一致时以代码为准。Claude Code 只读 `CLAUDE.md`、不直接读 `AGENTS.md`,所以 `/prd` 会确保项目根 `CLAUDE.md` 含一行 `@AGENTS.md` 把它导入。

### .bb-spec.yaml 项目配置

`/prd` 和 `/plan` 默认输出至 `.bb-spec/docs/` 下(`.bb-spec/docs/prd/`、`…/plan/`);运行时瞬态产物(如 webview 截图)落在与之平级的 `.bb-spec/.cache/`(自动 gitignore)。在项目根创建 `.bb-spec.yaml` 可覆盖 bb-spec 根目录:

```yaml
base_dir: my/bb  # → my/bb/docs/{prd,plan,test}/ 与 my/bb/.cache/;填 ./ 则直接落项目根
```

参考模板:[`.bb-spec.template.yaml`](./.bb-spec.template.yaml)。

---

## 💡 设计渊源:借鉴与对比

BB-Spec 站在三个优秀项目的肩上。它们各自塑造了 BB-Spec 设计的不同部分——下表致谢其所长,并说明 BB-Spec 借鉴了什么、又把这个想法推进到了哪一步。

| 项目 | 它最擅长 | BB-Spec 借鉴并强化的点 |
|---|---|---|
| [**Superpowers**](https://github.com/obra/Superpowers)(obra)—— 一套完整的编码代理方法论 | 端到端分阶段工作流、子代理驱动开发 + 分阶段审查、TDD 红-绿-重构、git worktree 隔离、苏格拉底式头脑风暴、可组合技能库 | 整条 `prd → ship` 流水线骨架、按角色拆分子 Agent 协作、强制 TDD、多阶段 / 对抗式审查、对话先行的需求澄清 |
| [**ECC**](https://github.com/affaan-m/ECC)(affaan-m)—— 一个 agent harness「操作系统」 | agents / skills / hooks / rules 的大规模分层体系、被动 hook 自动强制、规则即基础设施、跨会话记忆持久化 | 分层、可独立安装的子插件套件、用被动 hook 强制纪律、把工程规范沉淀为可加载的约束 skill |
| [**skills**](https://github.com/mattpocock/skills)(mattpocock)——「Skills For Real Engineers」 | 直击真实失败模式(需求不对齐 / 冗长 / 质量 / 架构)、深度提问对齐意图、共享域语言、用户调用 vs 模型调用双形态 skill、垂直切片 | 质疑前置、动手前先对话锁定需求、双触发 skill(slash 命令 + 模型自动触发)、只留一份事实来源的极简组织 |

---

## 🧪 测试

```bash
bash tests/validate.sh
```

校验多 plugin 结构:marketplace.json 有效性与 plugin 条目一致性(每个 `source` 都指向真实存在、且 name 匹配的 plugin 目录)、各子 plugin 的 plugin.json 字段、agent frontmatter 完整性(必填字段、name 一致性、agent-type 合法值、安全基线段落)、skill SKILL.md 格式、hooks.json 有效性及脚本存在性、个人路径泄露检测。

CI 在 PR 和 push 到 main 时自动运行(`.github/workflows/ci.yml`)。

---

## ⬆️ 从 13 及更早版本升级

不需要迁移。项目里旧的 `.bb-spec/` 目录删掉或保留都行,升级后直接用 `/prd` 开始下一个需求。

保留旧目录时(下面的 `.bb-spec/docs/` 是默认位置,在 `.bb-spec.yaml` 里改过 `base_dir` 的按你的配置):

- 旧的 `.bb-spec/docs/spec/`、`.bb-spec/docs/prd/.archive/`、`.bb-spec/docs/plan/INDEX.md` 都不会被读取,也不会被修改。
- 还没有 `.bb-spec/docs/prd/GLOSSARY.md` 时,`/prd` 沿用 `.bb-spec/docs/spec/GLOSSARY.md` 里的术语;第一次登记术语时会整份复制到新位置,旧表不动。
- 13 版本没做完的 plan 不能接着执行,请用 `/prd` 重新开始。`plan/INDEX.md` 和其中登记的主题目录不再需要时,可以用 `git rm -r` 删掉。

接入前写的老代码,commit 里没有 `Requirement:` 标记,查不到对应的 PRD。修它的 bug 用 `/revise`,以你描述的期望行为为准;要改它的设计或行为,用 `/prd` 新开一份 PRD。

`.bb-spec/` 以外有两处要手动处理:

1. 装过 `bb-spec-product` 的,运行 `/plugin uninstall bb-spec-product@0xbb2b` 卸载。`/prd` 已经移到 `bb-spec-workflow` 里。
2. 从旧的 `CLAUDE.template.md` 复制过 CLAUDE.md 的(全局 `~/.claude/CLAUDE.md` 或项目根),把「任务分流」第 4 条的 `/spec → /plan → /exec` 改成 `/prd`,第 3 条的「有现成 spec/plan/代码可对照」改成「有现成 PRD 或代码可对照」。

---

## 📜 License

MIT —— 详见 [LICENSE](./LICENSE)。

<p align="center">
  <sub>Built with ❤️ for the Claude Code community.</sub>
</p>
