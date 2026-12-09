---
name: observability-constraints
description: 可观测性约束（日志/链路/指标）——三信号一处装配 + OTel 统一标准；JSON 日志 + trace_id 从 ctx 自动注入（无 trace 输出空串）；指标 `<domain>_<noun>_<unit>`；状态码→级别单点映射。触发：搭建/修改日志/链路/指标、新增指标或日志字段、接入 OTel/OTLP、设计日志级别或告警。跳过：前端埋点/RUM、纯三方托管 APM。
user-invocable: false
---

# 可观测性约束（日志 / 链路 / 指标）

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 【硬】【软】标在小节标题上，表示整节的级别：【硬】是机制骨架，照做；【软】是业务策略，由项目自定。节里条文仍用应、不得、可写。
- 三信号：日志、链路、指标。
- 装配：进程启动时创建 Logger / Tracer / Meter 并注册到全局的那段代码。
- provider：进程内产生信号的 SDK 对象；exporter：把信号上报到远端的组件。

## 适用范围

适用于：后端服务的日志、分布式链路、指标三类可观测性信号的设计、装配、实现、文档与 review。原则技术栈无关，落地示例用 Go + OpenTelemetry（OTel）。

## 三信号统一装配【硬】

- 一处装配 + 全局注册：Logger / Tracer / Meter 由单一装配入口一次性创建并注册到进程全局，避免散装初始化导致的遗漏与顺序错误。业务层与基础设施层不得在装配入口之外另起 OTLP 连接或 provider / propagator / exporter，不得自行构造 TracerProvider、调 `SetTracerProvider` / `SetMeterProvider`；各服务通过全局 Tracer / Meter 使用。下游 client 要求 tracer 非 nil，nil 时 fail-fast。
- OTel 为统一标准：三信号统一走 OpenTelemetry SDK + OTLP 上报。
- exporter 可独立开关、本地 provider 常驻：每个信号的 OTLP 上报由开关（如环境变量 `OTEL_{LOGS,TRACES,METRICS}_EXPORTER=otlp`）控制，默认关闭；关闭的只是远端上报，对应本地 SDK provider 仍应装配。Traces 关仍维持 span 父子，让日志 `trace_id` / `span_id` 输出真值；Metrics 关仍保留 MeterProvider 避免 nil；exporter 全关时进程应正常启动。
- propagator 注册应先于任何下游客户端构造；自举/上报连接独立装配，不得复用业务 RPC client（防自我递归 instrument）。

## 结构化日志【硬】

JSON 输出，固定必填字段，让日志后端按固定 schema 检索：

| 字段 | 说明 |
|---|---|
| `service` | 服务名，装配时自动注入 |
| `level` | DEBUG / INFO / WARN / ERROR |
| `msg` | 日志消息 |
| `time` | RFC 3339 微秒精度 |
| `trace_id` / `span_id` | 从请求 context 提取，无 trace 时稳定输出 `""`，不得缺字段 |

- WARN / ERROR 追加：`error`（`err.Error()`）、`error_code`（结构化错误码，对齐 `api-design` 的 `A-BBB-CCCC`，不另起体系，无则 `""`），由统一 helper 生成，不得各处自行拼装。
- 不得用第三方日志库（Go：不得用 `log` / `logrus` / `zap`，统一 `log/slog`）。
- 身份字段时机：仅在身份可信化（验签 / identity 注入）之后，才可记录脱敏后的主体标识（如 `user_id`）；验签前不得带身份字段。

## 日志与 trace 关联【硬】

- `trace_id` / `span_id` 由日志 handler 从请求 context 自动注入，调用方不手动传、不逐层透传 logger 实例（全局 default logger + 包级写法）。
- 业务路径应携带 ctx：handler / service / repository / 中间件 / 拦截器等位置，日志调用应传入当前 ctx，否则 trace 字段为空、链路在日志侧断裂。
- CI 强制（Go：`slog.*Context` + golangci-lint `sloglint` `context: scope`）：在 ctx 已存在的现场漏传即报错。仅进程级启动/关闭、共享库无 ctx 处可例外。

```go
// ✅ 业务路径传 ctx —— trace_id 自动关联
slog.InfoContext(ctx, "order created", "order_id", order.ID)
// ❌ 漏 ctx —— trace_id 断裂，sloglint 报错
slog.Info("order created", "order_id", order.ID)
```

## 日志级别语义【硬】

避免业务预期反馈污染 ERROR 告警，也避免系统故障被降级漏告警：

| 级别 | 语义 | 例 |
|---|---|---|
| ERROR | 系统级阻断故障 | DB 不可达、panic、OOM、下游连接拒绝 |
| WARN | 业务非阻断错误（系统本身健康） | 参数不合法、token 过期、资源不存在、缓存 miss 回源 |
| INFO | 关键业务事件 | 订单创建、回调到达、配置变更成功 |
| DEBUG | 调试细节，默认不开 | dev/test 按需启用 |

状态码→级别映射单点维护：

| 状态码 | 级别 |
|---|---|
| HTTP `5xx` | ERROR |
| HTTP `4xx` | WARN |
| HTTP 其余 | INFO |
| RPC 系统类码（如 gRPC `Internal/Unavailable`） | ERROR |
| RPC 其余业务码 | WARN |

映射逻辑集中一处，入站中间件、出站、RPC 拦截器三处共用，不得在装配入口之外另派生级别映射函数。不得在调用点局部覆盖（如 `if status==404 { level=WARN }`）；改映射应改本体并补单测。

## 指标规范【硬】

- 命名：`<domain>_<noun>_<unit>`，全 snake_case，与 Prometheus 生态对齐。`_total` 用于 Counter、`_duration_ms` 用于 Histogram。不得用 CamelCase。例：`cache_get_total`、`order_create_duration_ms`。
- 所有业务指标应自定义前缀，不得与 OTel SDK 内置指标（`rpc.server.duration` 等）冲突。

## body 日志【硬】

按环境控量：

| 环境 | body 输出 |
|---|---|
| dev/test | 全量 body，便于排查 |
| sand/prod | 默认仅 WARN/ERROR 带 body，正常请求只输出占位（如 `[N bytes]`） |

- 开关在装配时一次性确定，不得运行期动态切换。同一字段始终输出（带内容或占位），便于上游按字段过滤。
- 跨协议统一截断：HTTP 与 RPC 路径共用同一截断上限常量（由基础设施层统一定义，服务侧不得覆写），超限截断并标记。

## 实现边界【硬】

- 可观测性装配封装在基础设施 / 共享库层，业务服务不维护装配代码。
- 装配原语（provider 构造、字段常量、脱敏、截断、错误码辅助）归基础设施层；业务指标与业务事件日志归服务自身，业务指标用全局 Meter 注册、定义与业务逻辑共处。

## 留给项目的【软】

以下由各项目按业务 / 规模 / 成本自定，框架不钉死：采样率与采样策略、collector 与后端选型（Jaeger / Tempo / Prometheus / Loki / 云厂商 APM）、具体业务指标集与告警阈值、各 profile（dev/test/sand/prod）的 body-on 与 exporter 开关取值、截断上限的具体数值（统一定义、服务侧不得覆写这一机制是硬，数值是软）。
