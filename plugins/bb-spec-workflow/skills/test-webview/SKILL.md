---
name: test-webview
description: 网页项目全量交互验证——Docker 整栈拉起→经浏览器 MCP（playwright/chrome-devtools）逐个跑完 webview 测试用例；每用例派隔离串行 subagent，主上下文只留 verdict 摘要；全程零并发；跑完无条件 docker compose down -v；失败转 /revise。触发：/test-webview、跑网页交互测试、端到端验证网页、webview 验收。跳过：无可用 HTTP 网页服务、无浏览器 MCP、Docker 不可用。
argument-hint: [category]
disable-model-invocation: true
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)
---

# Test-Webview 网页交互验证

用项目自带 Docker 整栈拉起应用，经浏览器 MCP 驱动真实浏览器逐用例验证。每个用例派一个隔离串行 subagent，主上下文只留 INDEX + 各用例 verdict 摘要，几百上千用例也不爆窗口。

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- **全量模式**：`/test-webview` 不带参数，跑全部用例。**定向模式**：`/test-webview <category>`，只跑这一类。
- **前端**：逻辑名，泛指任何面向浏览器的网页服务（SPA dev server、静态站、后端模板直出、反向代理等都算），不绑定技术栈。
- **verdict**：用例执行者交回的结构化结果，字段见步骤 4。
- **应有场景集**：从 PRD 验收里归纳出的、应该有 UI 用例覆盖的交互场景。**缺口**：应有场景集里没有对应用例的场景。
- **依赖闸门**：派某用例前按它 `dependsOn` 的上游结果决定派不派，规则见步骤 4。
- **细节文件**：子代理放在细节文件目录下、报告里装不下的细节。**细节文件目录**：`${CACHE_DIR}/reports/`，派工时交给子代理放细节。

## 核心原则

- 全程串行、零并发：主 agent 一次只派一个 subagent，等其返回 verdict 再派下一个。原因：浏览器 MCP 是单会话共享实例，并发会互相踩状态。
- 上下文隔离：冗长的 MCP 交互全留在 subagent 内，主上下文只累积 verdict 摘要。这是 subagent 化的真实收益（不是提速）。
- 不得调用 Workflow 工具：派发用普通 Agent 工具逐个串行调用（参照 `/exec` 的逐步执行节奏）。
- 环境只用项目自己的，不得生成：只检测项目能否用 Docker 整栈拉起；首次确认拉起方式后持久化，之后直接用；不判断它是不是测试环境。
- 每次跑完都应清理干净（含失败、中断路径），规则见步骤 6。
- 默认全量模式；定向模式只跑某类。
- 只验证，不得改业务代码：失败修复走 `/revise`。
- 输出中文。

## Agent 定义

通过 plugin 注册的 `subagent_type` 派工，数据通过 `prompt` 自包含传入（subagent 看不到本对话）：

| Agent | subagent_type | 角色 |
|---|---|---|
| 用例执行者 | `bb-spec-workflow:webview-test-runner` | 解析单个用例 JSON，映射浏览器 MCP 工具执行，返回 verdict |

子代理报告：超过上限照常使用，不退回重写；缺细节只读细节文件里需要的那一段。

## 工作流

### 步骤 0：读取配置

运行 `${CLAUDE_PLUGIN_ROOT}/scripts/bbspec-paths.sh`，`${DOCS_DIR}` 取输出的 `docs_dir`、`${CACHE_DIR}` 取 `cache_dir`。`$ARGUMENTS` 非空 → 仅跑该 category，否则全量。

缓存约定：本 skill 的临时产物（截图）落 `${CACHE_DIR}/`（截图落 `${CACHE_DIR}/webview-shots/`），与交付物目录 `${DOCS_DIR}/` 平级、不混入。首次写入前应确保 `${CACHE_DIR}/.gitignore` 存在：不存在则连目录一并创建、内容写单行 `*`（把整个 `.cache` 含其自身排除出 git，上层 `.gitignore` 不用动）。

### 步骤 1：前置检查

任一项不过即中止并给指引，不得降级为无环境跑。

```
浏览器 MCP：当前工具列表含 mcp__playwright__* 或 mcp__chrome-devtools__* 任一
    有   → 选定（优先 playwright），记为 ${MCP_FAMILY}
    都没有 → 提示安装，中止：
             claude mcp add playwright -- npx @playwright/mcp@latest --headless --isolated
             或 claude mcp add chrome-devtools -- npx chrome-devtools-mcp@latest --headless=true --isolated=true
无头模式：claude mcp get <server 名> 查选定 MCP 的启动参数
    含 --headless，或 chrome-devtools 以 --browserUrl/--wsEndpoint 连接既有浏览器 → 通过
    缺失 → 中止；给出上一条带 --headless 的重装命令（先 claude mcp remove <server 名> 再 add），提示重启会话后重跑
静音：只在项目会播放声音时查，看同一份启动参数，从上往下取第一条符合的
    连接既有浏览器（chrome-devtools 的 --browserUrl/--wsEndpoint/--autoConnect，playwright 的 --cdp-endpoint/--endpoint/--extension），带了 --headless 也算
        → 用例静不了音，开跑之前照 `Skill silent-testing` 问用户；选"这次不跑" → 中止，给出上面带 --headless 的重装命令
    启动的是 Firefox 或 WebKit → 无头也不带静音，照 `Skill silent-testing` 静音，改了启动参数的提示重启会话后重跑；找不到静音办法 → 同上一条，开跑之前问用户
    启动的是无头 Chrome/Chromium → 自带静音，通过
Docker 可用：docker info 探测
    不可用 → 报错终止，提示安装 / 启动 Docker
```

要 headless 的原因：无渲染开销、跑得更快，也不会弹窗打断用户。

「项目是否对外提供 HTML 网页」交给步骤 2 判断：用户在那里显式声明面向浏览器的服务及其端口，这一步不做语言/栈探测。

### 步骤 2：拉起测试环境（Docker，确认一次后记住）

读 `${DOCS_DIR}/test/webview/INDEX.md` frontmatter 的已确认环境配置（`up` / `down` 命令 + 前端服务→端口映射）：

```
已有配置 → 直接用，不问用户
首次（无配置）→
    探测项目 docker 拉起方式（compose*.y*ml / Makefile 目标 / Dockerfile）
    + 识别面向浏览器的 HTTP 服务及其端口（不限技术栈：SPA dev server、静态文件容器、后端模板直出、反向代理等）
    探测出来   → 把"拉起命令 + 各网页服务→端口"呈现给用户，用 AskUserQuestion 让其确认是否正确（可纠正命令 / 端口 / 增删服务）
    探测不出拉起方式或网页服务 → 让用户直接给出
    无任何对外网页服务 → 中止，告知本命令需至少一个 HTTP 网页服务
    确认后持久化到 INDEX.md frontmatter（INDEX 不存在则在步骤 3 生成时一并写入）
```

首次探测时不判断是否测试环境，不得生成任何环境。

用确认的命令整栈 `up`（如 `docker compose up -d`）→ 等各服务就绪（健康检查 / 端口探活）→ 由每个网页服务的 published port 推出对应 `${BASE_URL}`，建立 `服务名 → BASE_URL` 映射。

### 步骤 3：覆盖对齐 + 定位用例

UI 验证用例的生成与覆盖完整性都由本 skill 独占负责。

覆盖对齐只在全量模式执行；定向模式跳过这一环节，直接收集该类现有用例。

全量模式跑前应做覆盖对齐：读本分支新增 PRD（`${CLAUDE_PLUGIN_ROOT}/scripts/branch-prds.sh <基线分支>` 输出的 `new=` 行）的验收与验证路径（没有则读项目其他文档）。不得读已合并的历史 PRD：其中的用例可能已被后续需求改掉，混进来会生成过时用例。把其中的 UI 交互验收点归纳为应有场景集，与 `${DOCS_DIR}/test/webview/` 现有用例（已有用例目录即历史需求的回归集）比对，算出缺口：

```
现有用例为空 → 缺口即全部，按规范生成全部用例
有缺口       → 用 AskUserQuestion 展示缺口清单，让用户二选一：
                 ① 补全后再跑（按规范生成缺口用例）
                 ② 先跑现有、缺口记入报告（步骤 5 显式列出）
无缺口       → 直接进入收集
```

缺口不得静默漏测：要么补全，要么显式记入报告。

新生成的用例按前端建顶层文件夹、其下按类别分（格式见「测试产物目录与用例规格」），落盘前应先向用户展示清单确认。

收集执行：全量模式收集所有 category 下所有用例；定向模式仅收 `$ARGUMENTS` 指定的 category。

### 步骤 4：串行派发执行

按依赖拓扑序串行派工（`dependsOn` 的用例先跑，无依赖关系按 INDEX 顺序）：一次一个，用 Agent 工具派 `bb-spec-workflow:webview-test-runner`，等返回再派下一个。

派发前的依赖闸门（执行顺序与依赖规范见 `references/webview-testcase-format.md`）：

```
任一上游 fail / error / skipped → 本用例不派发、直接标 skipped，并级联到其传递依赖者
上游全 pass，或本用例无依赖     → 正常派发
检测到依赖成环                  → 环内用例全标 skipped，并在报告点名
```

独立用例的失败不影响其它独立用例，继续跑完全部。

每个 subagent 的 prompt 自包含，填充：

- `test_case_json`：该用例 md 里的 JSON 流原文
- `base_url`：该用例 `target` 前端对应的 `${BASE_URL}`（`target` 即用例所在顶层目录段）
- `mcp_family`：`${MCP_FAMILY}`（playwright | chrome-devtools）
- `project_context`：技术栈一句话（供选择器 / 等待策略参考）
- `screenshots_dir`：`${CACHE_DIR}/webview-shots/`（截图统一落此；派发首个用例前已按步骤 0 缓存约定确保该目录与 `.cache/.gitignore` 就位）
- `reports_dir`：`${CACHE_DIR}/reports/`

subagent 返回结构化 verdict：`{ caseId, category, status: pass|fail|error, failedStep, evidence, screenshots[] }`（`skipped` 由主 agent 在依赖闸门处赋予，不派发）。主 agent 只把 verdict 摘要记入内存，不得回读 MCP 交互细节。

### 步骤 5：聚合报告 + 回写状态 + 下一步

汇总各 verdict 写报告，更新 `${DOCS_DIR}/test/webview/INDEX.md` 的 last-run 状态列。

报告格式：

```
## Test-Webview 完成简报
- 环境：<up 命令> ｜ 前端：<服务名→URL 列表>
- 范围：<全部 N 用例 / category=X>
- 覆盖缺口（仅全量模式且用户选择暂不补全时，否则省略本行）：⚠️ E 个应有 UI 场景本轮未覆盖：<场景名列表>
- 结果：✅ 通过 A ｜ ❌ 失败 B ｜ ⚠️ 错误 C ｜ ⏭️ 跳过 D
- 失败明细：
  | 用例 | target | 失败步骤 | 证据 |
  |---|---|---|---|
  | <caseId> | <前端> | step#K <action> | <一句话 + 截图名> |
- 跳过明细（仅 D>0）：
  | 用例 | 因哪个上游失败 |
  |---|---|
  | <caseId> | <dependsOn 中失败的 caseId> |
- 下一步：<见下>
```

下一步：

```
全通过（无失败 / 错误 / 跳过）→ 收尾完成
有失败 / 错误 → 用 AskUserQuestion 询问是否 /revise 修复
    用户同意 → 用 Skill 工具调用 revise，把失败用例的标题 / target / 失败步骤 / evidence / 截图作为输入传入，
               由 revise 诊断归因（PRD / impl / 需求哪层）并闭环修复；本 skill 不自行改代码
```

跳过项是其上游失败的连带，修好上游后重跑即可恢复。

### 步骤 6：清理（无条件执行）

删掉 `${CACHE_DIR}/reports/` 下本次产生的细节文件。

无论通过、失败还是中断，都应执行环境清理：用记忆的 `down` 命令（缺省 `docker compose down -v`）拆容器 + 删数据卷，保证下次拉起的是干净环境与数据。

## 测试产物目录与用例规格

在目标项目 `${DOCS_DIR}/test/` 下，按前端建顶层文件夹、其下按类别分，根 `INDEX.md` 索引：

```
${DOCS_DIR}/test/webview/
  INDEX.md                          # frontmatter 存已确认拉起配置；正文为前端→类别→用例表 + last-run 状态
  <frontend>/<category>/<case>.md   # <frontend> = INDEX env.frontends 的服务名；<category> = 功能领域
```

顶层应按前端分，即便当前只有一个前端。原因：结构不随前端数量变化，加第 N 个前端只是新建一个 `<frontend>/` 顶层目录，已有用例零迁移；不同前端下的同名 category（如各自的 `auth`）天然隔离、报告按前端聚合。

INDEX.md frontmatter（环境记忆，确认后写入）：

```yaml
---
env:
  up: docker compose up -d          # 已确认的整栈拉起命令
  down: docker compose down -v      # 清理命令（缺省即此）
  frontends:                        # 前端服务 → published port
    admin-frontend: 8080
    frontend: 8081
---
```

每个用例 md 的骨架、JSON 流字段约定、抽象 action 词表：见 `references/webview-testcase-format.md`，与 `webview-test-runner` 执行共用同一事实源；生成用例时应按该规范产出。INDEX `env.frontends` 的服务名同时是用例 `target` 取值与落盘路径的 `<frontend>` 顶层目录段，二者应一致。
