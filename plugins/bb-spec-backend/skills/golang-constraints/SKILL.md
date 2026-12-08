---
name: golang-constraints
description: Go 后端全生命周期规范——统一三层 handler→service→repository（禁 manager/facade/usecase）；事务只在 service；禁单实现 interface、禁过渡方案。触发：编辑 .go/go.mod/go.sum；写 Go 项目的文档/PRD/规划/设计/review。跳过：vendor、代码生成物（*_gen.go/protobuf）、非 Go 项目。
user-invocable: false
---

# Go 项目规范约束

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 扁平分层包：`handler`、`service` 这类按层划分、多个领域共用的包，领域按文件区分。
- 独立单领域包：只服务一个领域的包，如 `config`。

## 适用范围

适用于：Go 后端项目从需求到上线全生命周期内 AI 产出的所有产出物（代码 / 文档 / PRD / 规划 / 设计 / review）。

## 核心原则

- 根源方案优先于过渡方案：不得写"保留旧 X 兼容""新旧并列""暂时保留"等过渡式写法；文档不得描述未落地的设计，不得留无时间表的 TODO。
- 一份推荐优先于并列多方案：任何场景只给一个推荐 + 理由。

## 分层契约

### 允许的包

业务分层（构成 handler → service → repository 调用链）：`handler` / `service` / `repository` / `model`（或 `entity`）/ `dto`

支撑包（不参与分层调用链，任何层可用）：`config` / `pkg`

未经批准不得引入 `manager` / `facade` / `adapter` / `domain` / `application` / `controller`；`usecase` 不得引入，经批准也不行。文档、PRD、设计里的分层词汇应与本节一致，不得描述未授权的分层。

### service 的两种形态

| 形态 | 定位 | 持有的依赖 | 命名倾向 |
|---|---|---|---|
| 领域 service | 单一领域业务规则 | 只持有本领域 repository | 名词：`User` / `Order` |
| 编排 service | 跨领域流程编排 + 事务一致性 | 多个领域 service + `TxManager`；不持有 repository | 动词：`Checkout` / `Refund` |

- 领域 service 不得持有别领域的 repository 或别的 service，不得依赖框架对象。
- 编排 service 不得写业务规则；依赖方向只能是编排 → 领域，不得循环依赖。
- 事务只能在 service 层发起；handler / repository 不得发起事务。
- 编排 service 应用 `TxManager.InTx(ctx, fn)` 闭包；事务句柄通过 `ctx` 传递，不通过方法参数，repository 方法签名不得显式传 `*sql.Tx` 等事务句柄。

何时抽编排 service：

| 情况 | 做法 |
|---|---|
| 修改 ≥ 2 个领域数据 / 需跨领域事务一致性 / 语义本身是动词流程，满足其一 | 抽编排 service |
| 都不满足 | 放在领域 service |

### 目录结构与命名

| 仓库现状 | 目录结构 |
|---|---|
| 已有目录结构 | 遵守现有结构 |
| 没有 | 用扁平分层包：业务分层落 `internal/`，支撑包提到仓库根、与 `internal` 平级，如下 |

```
/config            # 配置加载与默认值（仓库内唯一来源）
/pkg               # 跨项目可复用的支撑代码（无业务语义）
/internal/{handler,service,repository,dto,model}
```

config / pkg 提到根的原因：两者不参与调用链、属于跨业务的支撑，放进 `internal/` 会被误认为某一层的下属包。

同包按领域拆文件（`user.go` / `order.go`），不强制拆子包。

命名贯彻 avoid stuttering，包名已表达的语义不在标识符里重复：

| 包形态 | 类型名 | 构造函数 | 方法名 |
|---|---|---|---|
| 扁平分层包（多领域共存） | `User` / `Checkout`（不加 Handler/Service 后缀） | `NewUser` / `NewCheckout` | 保留领域词：`CreateUser` / `DoCheckout` |
| 独立单领域包（`config` 等） | `Config` | `New(...)` | 省略领域词：`Load()`（不是 `LoadConfig`） |

不得写成：`UserHandler` / `NewUserService` / `config.LoadConfig()` / `user_handler.go`。

## 编码规则

### interface

默认不创建。仅以下情况可创建：已有代码依赖 interface 注入 / 需要 mock 且已有低层注入点无法满足 / 仓库内已有 ≥ 2 个落地实现。新增前应列出 ≥ 2 个已落地实现的文件路径。依赖注入默认注入具体类型。

### 构造函数

入参 ≥ 3 个或含可选项时，应用 functional options。

### 并发

没有明确性能需求时默认不用。优先级：`errgroup` > `sync.Mutex` > `channel`。不得在 handler 中裸起 goroutine。

### 第三方库

默认：标准库 → 项目已有依赖 → 不新增。官方库优先（`database/sql`、`net/http` 等），不得用第三方封装替代。确需引入新技术（含 `golang.org/x/*` 这类不在标准库里的官方扩展库）时，按 `version-policy` skill 的新技术清单逐项列出理由，用户批准后才能写入 `import` 或 `go.mod`，用户点名的库也一样。涉及版本号遵循 `version-policy` skill。

### 测试

- 命名：`TestUser_CreateUser`
- 测试文件 1:1 对应实现文件：`foo_test.go` 应有同目录同 basename 的 `foo.go`；不得建 `helpers_test.go` / `extra_test.go` / `integration_test.go` 等游离测试文件。完整规则与例外在 `golang-testing` 的「测试文件 1:1 对应实现文件」。
- 测试服从生产设计，不得反向破坏生产。需要 mock 时按优先级：
  1. 利用已有低层接口注入点（repository 接口、`http.Client`、外部 SDK 接口）
  2. 重构生产代码补依赖注入
  3. 仅当低层确有 ≥ 2 实现时才在低层加 interface
- 不得为上层包加 interface，不得用 var monkey-patch（`var timeNow = time.Now`）。

### Lint 工具

唯一指定 lint 工具：`golangci-lint`。配置落在仓库根 `.golangci.yml`（或 `.golangci.yaml`），版本通过 CI 钉死。

- 不得并存第二套 lint 入口（`go vet` 单跑、`staticcheck` 独立、`revive` 独立等），这些 linter 收归 `.golangci.yml` 的 `linters` 段统一开关。
- 本地与 CI 应用同一份 `.golangci.yml`；本地直跑 `golangci-lint run ./...`。
- lint 应与单元测试串在同一个 `test` 入口下（写法在 `golang-testing` 的「常用命令速查」），不得放在测试通道之外的独立 job 里跑。原因：CI 漏跑 lint 等于零成本破窗。

## 数据库访问（Go 侧绑定）

### UUIDv7 主键

应用层生成 UUIDv7：Go 层 `uuid.UUID` / 接口层 `string`。handler 层做双向转换，service/repository 只接受 `uuid.UUID`。

### 软删除

软删除标记用 `time.Now().UTC().UnixMicro()` 写入 `deleted` 列。常规查询应带 `WHERE deleted = 0`。

### 时间戳

`created_at` / `updated_at` 由 DB 自动管理。不得在 INSERT/UPDATE 里显式写，不得在 Service 层手动赋值。写入后应回读获取 DB 生成值。

### 时区

MySQL DSN 固定 `?parseTime=true&loc=UTC&time_zone=%27%2B00:00%27`。Go 用 `time.Now().UTC()`，SQL 用 `UTC_TIMESTAMP(6)`。

## 跨场景通用约束

以下规则不仅适用于编码，也适用于文档 / PRD / 规划 / 设计 / review：

- 文档 / 代码示例应满足上述编码规则
- PRD 行为先行（可测试句式），不得预指定实现细节
- 规划垂直切分，不得"先框架后业务"
- 设计应显式标注事务边界、错误模型；interface 应列 ≥ 2 实现
- Review 每条建议应是根源解；发现范围外违规只标注不扩大 diff
