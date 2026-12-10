# Webview 测试用例格式（规范）

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- **前端**：面向浏览器的网页服务，取 `test/webview/INDEX.md` frontmatter `env.frontends` 里的服务名。
- **独立用例**：没有 `dependsOn` 字段的用例。
- **持久应用状态**：后端、DB 里的数据，整轮测试结束才随 `down -v` 清掉。

本文件是 `/test-webview`（生成用例 + 派发）、`webview-test-runner` agent（执行）共用的单一事实源。改格式只改本文件，两方自动对齐。

## 用例文档骨架

每个用例一个 md，落盘到 `${DOCS_DIR}/test/webview/<前端>/<类别>/<用例>.md`（`<前端>` = INDEX `env.frontends` 服务名，顶层按前端分，即便只有一个前端）：

````markdown
---
name: <kebab-case>
description: <一句话>
category: <category>
---
# <测试名称>
## 简介
<这个用例测什么交互场景>
## 测试目的
<验证哪条业务行为 / 验收点>
## 测试流程（固定 JSON，subagent 原样消费）
```json
{
  "id": "login-success",
  "category": "auth",
  "target": "admin-frontend",
  "dependsOn": ["register-success"],   // 可选；无依赖则省略。上游失败则本用例 skipped
  "setup":  [],
  "steps": [
    { "action": "navigate", "target": "/login" },
    { "action": "fill", "selector": "input[name=email]", "value": "user@example.com" },
    { "action": "fill", "selector": "input[name=password]", "value": "secret" },
    { "action": "click", "selector": "button[type=submit]" },
    { "action": "waitFor", "text": "Dashboard" },
    { "action": "assertUrl", "contains": "/dashboard" },
    { "action": "assertVisible", "selector": ".user-menu" },
    { "action": "screenshot", "name": "after-login" }
  ],
  "teardown": []
}
```
## 如何验收
- [ ] <验收项>
````

## JSON 流字段约定

| 字段 | 约定 |
|---|---|
| `id` | 用例唯一标识（kebab-case，与文件名一致）。 |
| `category` | 功能领域，与所在子文件夹一致。 |
| `target` | 打哪个前端服务（对应 `test/webview/INDEX.md` frontmatter `env.frontends` 的服务名）；应始终填写，且应与落盘路径的 `<前端>` 顶层目录段一致。 |
| `setup` / `teardown` | 可选的前置 / 清理步骤，结构同 `steps`。 |
| `steps` | 声明式步骤序列：一串可被独立执行的步骤，subagent 顺序执行、断言失败即停。 |
| `dependsOn` | 可选，前置用例的 `id` 列表（可跨类别），声明"本用例依赖这些用例先成功"。没有这个字段的是独立用例。规则见「执行顺序与依赖」。 |

没有 `baseUrl` 字段：运行时由 Docker 拉起后 `target` 前端的 published port 注入；仅当某步要访问外部 / 跨源地址时，才在该 step 里写带协议和域名的完整 URL。

## 执行顺序与依赖

UI 测试的"先后顺序"分两个层级：

- 用例内（强顺序）：`setup → steps → teardown` 严格按序执行、断言失败即停、不跳步。紧耦合的 UI 连续操作（如"填表 → 提交 → 校验跳转"）应写成同一个用例里的有序 steps：同一 subagent、同一浏览器上下文，天然共享登录态与中间数据。
- 用例间（依赖 + 跳过）：默认用例自包含、互相独立，各自 `setup` 建立前置；执行按依赖拓扑序串行（`dependsOn` 的用例先跑，无依赖关系按 INDEX 顺序）。失败策略：

```
有依赖：上游用例 fail / error / 被跳过 → 下游用例不运行、标 skipped，并级联到其传递依赖者
        （依赖已失败用例的结果不可信，跑了也是假阳/假阴）
无依赖：某用例失败不影响其它独立用例，继续跑完全部，最后汇总
依赖成环（属编写错误）：环内用例全标 skipped，并在报告点名
```

跨用例依赖只解决"要不要跑"（上游挂了下游别跑）；它依赖的是持久应用状态（整轮测试结束才 `down -v`，期间不清理，故上游写入的数据下游可见）。浏览器会话态（登录等）不保证跨用例延续，下游需要时应在自己的 `setup` 里重建；真正紧耦合的会话连续操作应合并成单个用例的有序 steps。

## 抽象 action 词表

仅定义语义（与具体浏览器 MCP 无关，便于跨 playwright / chrome-devtools 复用）；各 action 到 MCP 工具的执行映射见 `agents/webview-test-runner.md`。

| action | 语义 |
|---|---|
| `navigate` | 跳转到 `target`（相对路径基于注入的 baseUrl） |
| `click` | 点击 `selector` 命中的元素 |
| `fill` | 向 `selector` 输入框填 `value` |
| `fillForm` | 一次性批量填多个字段 |
| `hover` | 悬停 `selector` |
| `press` | 按下某个键（`key`） |
| `select` | 在下拉框 `selector` 选 `value` |
| `waitFor` | 等待元素 / 文本 / 网络空闲出现（`selector` 或 `text`） |
| `assertVisible` | 断言 `selector` 元素可见 |
| `assertText` | 断言页面 / 元素含 `text` |
| `assertUrl` | 断言当前 URL `contains` 给定片段 |
| `assertConsoleNoError` | 断言执行至此无 console error |
| `screenshot` | 截图，命名 `name`（取证 / 留档） |
| `evaluate` | 执行脚本片段做自定义断言 |
