---
name: test-api
description: 后端 API e2e 验证——Docker 整栈拉起→md 用例渲染为单文件 TS runner→`bun run` 顺序跑完→报告与 /revise 闭环；时间敏感规则（token 过期 / 订单超时 / 积分过期）经协议契约 /test/advance-time、/test/backdate、/test/trigger-job 测，应用侧用什么语言/库实现自选；零 subagent、零并发；跑完无条件 docker compose down -v。触发：/test-api、跑后端接口测试、API e2e 验收、验证后端业务流。跳过：Docker 不可用、Bun 不可用、应用未暴露 /test/healthz 协议。
argument-hint: [scope]
disable-model-invocation: true
allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)
---

# Test-API 后端 API e2e 验证

用项目自带 Docker 整栈拉起后端服务，把 md 用例渲染为单文件 TS runner 后用 `bun run` 顺序跑完。

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- `/test/*` 协议：被测应用按 `references/test-only-endpoints.md` 暴露的一组测试专用 HTTP 接口，用来推进时钟、回填数据、触发后台 job。
- testapi 模式：应用启用了 `/test/*` 协议的运行状态，`GET /test/healthz` 返回 200 且 body 里 `mode === "testapi"`。
- scope：一个被测后端服务，名字取 INDEX.md frontmatter `env.backends` 里的服务名。
- 全量模式 / 定向模式：不带参数跑全部用例是全量模式；`/test-api <scope>` 只跑一个 scope 是定向模式。
- 应有场景集：从本分支新增 PRD 归纳出的、应当有 API 用例覆盖的场景清单。
- 覆盖缺口：应有场景集里还没有用例覆盖的场景。
- 渲染：把 md 用例机械转成 `runner.ts` 和 `cases.json` 两个文件。

## 核心原则

1. 零 subagent：API 调用是确定性 HTTP，不需要 LLM 逐步介入。主 agent 只做生成、调度、解析报告：一次渲染完整 runner（包括步骤 4 的渲染），一条命令跑完，再解析 JSON 报告；真正执行交给 bun。编排不得派 Agent，不得用 Workflow 工具。
2. md 是 source of truth：用例 md 是产物和评审基线。`runner.ts`、`cases.json`、`result.json` 是每次执行前按 md 重新渲染或运行出来的机械派生物，落 `${CACHE_DIR}/test-api-gen/`，不得手改，不得纳入版本控制。
3. 时钟串行：时间敏感测试通过 `/test/advance-time` 等接口共享应用时钟，用例间不得有任何并行。runner 应 `await` 顺序执行每个用例，不得用 `Promise.all` 等并发调用。
4. 后端语言无关：被测应用用什么语言、框架、时钟库实现都可以，只需暴露 `references/test-only-endpoints.md` 约定的 `/test/*` 协议。skill 和 runner 自身用 Bun + TS，只依赖 host 上有 bun，不依赖任何 Go / Python / Java 工具链。
5. 环境只用项目自己的：只复用项目提供的 `compose.e2e.yaml`，不得自动生成。它应在测试镜像里启用 `/test/*` 接口，启用机制由应用按本语言惯例自选（build tag / env / profile / feature flag 均可）。
6. 应用侧契约前置：应用应按 `references/test-only-endpoints.md` 暴露 `/test/*` 接口，并保证生产构建默认不开启这些接口。skill 启动时探测 `/test/healthz`，没有进入 testapi 模式就立刻中止，不得降级为缩短 TTL 兜底，也不得降级为无环境跑。
7. 跑完无条件清理：通过、失败、中断都应执行 `docker compose -f <compose_file> down -v`，删容器和数据卷。
8. 默认全量：`$ARGUMENTS` 为空时跑全部用例；`/test-api <scope>` 只跑该 scope。
9. 只验证不改业务代码：失败修复走 `/revise`。
10. 输出中文。

## 工作流

### 步骤 0：上下文探测 + 读取配置

1. 探测 root：

```
当前目录有 .git                    → 单 repo 模式，root = 当前目录
无 .git，有 workspace 标记
（.bb-workspace 或用户 git-workflow
约定的标记）                       → 多 repo 模式，root 待步骤 2 与用户确认是落工作区根（跨 repo 整栈）还是某个 repo 内
无 .git，无 workspace 标记          → 报错中止：「需要在 git 仓库或 bb-workspace 内运行」，不自动 git init
```

2. 定位目录：运行 `${CLAUDE_PLUGIN_ROOT}/scripts/bbspec-paths.sh`，`${DOCS_DIR}` 取输出的 `docs_dir`、`${CACHE_DIR}` 取 `cache_dir`。
3. 缓存目录：本 skill 的临时产物（生成的 `runner.ts` / `cases.json`、runner 输出 `result.json`、docker logs）落 `${CACHE_DIR}/test-api-gen/`、`${CACHE_DIR}/test-api-logs/`。首次写入前应确保 `${CACHE_DIR}/.gitignore` 存在，不存在则连目录一并创建、内容写单行 `*`。

### 步骤 1：前置检查

任一项不过即中止并给指引：

- Docker 可用：`docker info` 探测；不可用 → 报错中止（提示安装 / 启动 Docker）。
- Bun 可用：`bun --version` 探测；不可用 → 报错中止并给一行安装指引（macOS / Linux：`curl -fsSL https://bun.sh/install | bash`；Windows：`powershell -c "irm bun.sh/install.ps1 | iex"`）。

本步骤不检查被测应用的语言。能否跑测试只看步骤 2 拉起后 `/test/healthz` 是否返回 200 且 `mode === "testapi"`；应用是 Go / Python / Node / Java / Rust 哪一种都行，只要按 `references/test-only-endpoints.md` 暴露 `/test/*` 接口。

### 步骤 2：拉起测试环境（Docker，确认一次后记住）

读 `${DOCS_DIR}/test/api/INDEX.md` frontmatter 的已确认环境配置：

```
已有配置     → 直接用，不询问
无配置（首次）→ 用 AskUserQuestion 按下面 1–4 顺序确认
```

1. `compose.e2e.yaml` 落点（推荐顺序作 default：① 后端单服务 → `backend/compose.e2e.yaml`；② 后端多服务 / 跨 frontend → `<root>/compose.e2e.yaml`；③ 已有 deploy 约定 → `deploy/e2e/compose.e2e.yaml`；多 repo + 跨 repo 整栈 → 强制落工作区根）。文件不存在 → 引导用户按 `references/test-only-endpoints.md` 创建后再继续，不得自动生成。
2. 后端 service 名 + 端口：从 compose 文件解析候选，让用户确认要测的 API service 与 published port。
3. 健康检查 URL：缺省 `<base_url>/test/healthz`（与 `references/test-only-endpoints.md` 约定一致）。
4. 确认后持久化到 INDEX.md frontmatter（首次跑时一并落 INDEX），之后的运行直接读它。

用确认的命令整栈 `up`（`docker compose -f <compose_file> up -d --build`），然后轮询 `/test/healthz`（默认超时 60s）：

```
响应 200 且 body mode === "testapi"   → 就绪
探测失败                              → 收集 docker compose logs 落 ${CACHE_DIR}/test-api-logs/ 后中止
缺 mode 字段或值不为 "testapi"         → 视为「应用未按协议接入 testapi 模式」，中止，提示用户按 references/test-only-endpoints.md 接入后重试
```

### 步骤 3：覆盖对齐 + 收集用例

API e2e 用例的生成和覆盖完整性由本 skill 独占负责。

覆盖对齐：全量模式跑前应做，定向模式跳过。

1. 读本分支新增 PRD（`${CLAUDE_PLUGIN_ROOT}/scripts/branch-prds.sh <基线分支>` 输出的 `new=` 行）的验收与验证路径；没有则读项目其他文档。不得读已合并的历史 PRD：其中的用例可能已被后续需求改掉，混进来会生成过时用例。
2. 把其中的 API 行为验收点 + 时间敏感规则归纳为应有场景集，与 `${DOCS_DIR}/test/api/` 现有用例（已有用例目录即历史需求的回归集）比对，算出覆盖缺口：

```
现有用例为空 → 缺口即全部，按 references/api-testcase-format.md 生成全部用例
有缺口       → AskUserQuestion 展示清单，二选一：①补全后再跑 ②先跑现有、缺口记入报告（步骤 5 显式列出）
无缺口       → 直接进入收集
```

覆盖缺口不得静默漏测：要么补全，要么在报告里列出。

新生成的用例按后端 scope 建顶层文件夹、其下按 category 分（格式见 `references/api-testcase-format.md`），落盘前应先向用户展示清单确认。

收集：全量模式收集所有 scope 下所有用例；定向模式只收 `$ARGUMENTS` 指定的 scope。

### 步骤 4：渲染为 TS runner → 一次性执行

渲染：

1. 指纹命中复用：对入选用例的所有 md 文件按路径排序、内容拼接，与 `references/runner-ts-template.md` 内容一并求 SHA-256 得 `current_fingerprint`。读 `${CACHE_DIR}/test-api-gen/.fingerprint`：

```
等于 current_fingerprint 且目录下 runner.ts + cases.json 齐全 → 跳过渲染，直接进入执行
否则 → 清空 ${CACHE_DIR}/test-api-gen/，按下一步重新渲染，渲染完把 current_fingerprint 写入 .fingerprint
```

2. 按 `references/runner-ts-template.md` 把入选用例渲染为：

```
${CACHE_DIR}/test-api-gen/
  .fingerprint                 # 命中复用指纹：入选 md + runner-ts-template.md 的 SHA-256
  runner.ts                    # 单文件 TS runner：读 cases.json 顺序跑 → 写 result.json
  cases.json                   # 入选用例的 JSON 流原样拼接 + INDEX 注入的 backends 映射
```

依赖拓扑：`cases.json` 里的用例已由渲染阶段按 `dependsOn` 拓扑序排好。runner 在每个用例执行前查 `status` map：任一上游不是 `pass`（`fail` / `error` / `skipped`）→ 本用例标 `skipped` 并级联。依赖成环 → 渲染阶段报错点名、不进入执行。

执行：
```bash
cd ${CACHE_DIR}/test-api-gen
bun run runner.ts > ${CACHE_DIR}/test-api-logs/runner.log 2>&1
# runner 自身把结果写到 ./result.json（schema 见 runner-ts-template.md）
```

### 步骤 5：聚合报告 + 回写状态 + 下一步

解析 `${CACHE_DIR}/test-api-gen/result.json`（runner 自定义 schema，见 `references/runner-ts-template.md`），汇总写报告，更新 `${DOCS_DIR}/test/api/INDEX.md` last-run 状态列。

报告格式：

```
## Test-API 完成简报
- 环境：<compose_file> ｜ 后端：<service→base_url 列表>
- 范围：<全部 N 用例 / scope=X>
- 覆盖缺口（仅全量且暂不补全时，否则省略）：⚠️ E 个应有 API 场景本轮未覆盖：<场景名列表>
- 结果：✅ 通过 A ｜ ❌ 失败 B ｜ ⚠️ 错误 C ｜ ⏭️ 跳过 D
- 失败明细：
  | 用例 | scope | 失败步骤 | 期望 vs 实际 |
  |---|---|---|---|
  | <caseId> | <scope> | step#K <action> | <断言摘要> |
- 跳过明细（仅 D>0）：
  | 用例 | 因哪个上游失败 |
  |---|---|
  | <caseId> | <dependsOn 中失败的 caseId> |
- 下一步：<见下>
```

下一步：

```
全通过        → 收尾完成
有失败 / 错误 → AskUserQuestion 询问是否 /revise 修复
                同意 → 用 Skill 工具调用 revise，把失败用例的标题 / scope / 失败步骤 / 期望 vs 实际 / 相关 docker logs 片段作为输入传入
```

本 skill 不得自行改代码。

### 步骤 6：清理（无条件执行）

无论通过、失败、中断，都执行 `docker compose -f <compose_file> down -v`。生成的 `runner.ts` / `cases.json` / `result.json` 保留在 `${CACHE_DIR}/test-api-gen/` 供二次调试（`.cache` 已被 gitignore，不污染版本控制）。

## 测试产物目录与用例规格

```
${DOCS_DIR}/test/api/
  INDEX.md                          # frontmatter 存已确认环境配置；正文为 scope→category→用例表 + last-run 状态
  <scope>/<category>/<case>.md      # <scope> = INDEX env.backends 的 service 名；<category> = 功能领域
```

顶层应按 scope 分，即便当前只有一个后端。原因：加第 N 个后端只是新建一个 `<scope>/` 顶层目录，已有用例零迁移；不同 scope 下的同名 category（如各自的 `auth`）天然隔离，报告按 scope 聚合。

INDEX.md frontmatter（环境记忆，确认后写入）：

```yaml
---
env:
  compose_file: backend/compose.e2e.yaml   # 相对 root
  backends:                                        # 服务名 → base_url
    api: http://localhost:8080
  health_path: /test/healthz                       # 健康检查路径（拼到各 base_url）
  test_endpoints_prefix: /test                     # 协议契约的测试接口前缀
---
```

三份规范：

| 内容 | 文件 |
|---|---|
| 用例 md 骨架、JSON 流字段、action 词表 | `references/api-testcase-format.md` |
| 应用侧 `/test/*` 协议契约、隔离契约 | `references/test-only-endpoints.md` |
| md → 单文件 TS runner 的渲染模板 | `references/runner-ts-template.md` |

三份规范与本 SKILL.md 共用同一事实源，改格式只改对应 references。
