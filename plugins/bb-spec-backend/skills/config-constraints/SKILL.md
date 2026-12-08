---
name: config-constraints
description: 后端配置载体三分——env/secret 装启动必需且不热更、yaml/configmap 装可热更且有默认值、DB+API 装业务方可改的动态配置；核心凭据下沉 DB 必须 envelope encryption；首次加载与热更同源。触发：设计/实现配置加载、密钥存储、热更机制、新增 env/yaml/DB 配置项、k8s secret/configmap 编排。跳过：配置加载后的运行时治理（→service-constraints）、可观测性脱敏（→observability-constraints）。
user-invocable: false
---

# 后端配置载体约束

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 【硬】【软】标在小节标题上，表示整节的级别：【硬】必守，【软】由项目自己定；节里条文仍用应、不得、可写。
- 载体：配置存放和注入进程的方式，本 skill 分 env / yaml / DB 三类。
- 核心凭据：DB 密码、JWT 签名密钥、加密主密钥 KEK、跨服务 mTLS 私钥、CA 私钥。
- 热更：进程不重启，运行中读入新配置。

适用于后端服务配置的载体选择、密钥分层、热更机制的设计、实现、编排（k8s manifest / Helm values）与 review。原则技术栈无关，示例用 Go + k8s。

## 分工边界

配置加载完成后的"优雅关闭 / 幂等 / 超时重试"等运行时治理 → `service-constraints`；日志中凭证脱敏 → `observability-constraints`；DB schema 与访问 → `database-constraints`。本 skill 只管"配置放哪里、密钥怎么分层、热更怎么 fail-safe"。

## 配置三类载体【硬】

应按「是否热更 + 是否涉密 + 是否业务方维护」三个维度二选一落到对应载体，不得混用：

- env / k8s secret：启动期必需、运行期不热更的基础配置。例：DB 连接串、`APP_ENV`、JWT 签名密钥、第三方 API 凭据。env 注入后进程内固化，刷新只能重启。
- yaml / k8s configmap：需要运行期热更、且缺该文件能用代码默认值裸启动的运维参数。例：代理 IP 白名单、HTTP 超时阈值、限流参数、特性开关。configmap 挂载为 volume 文件，kubelet 同步后由应用 reload。
- DB + 后台 API：业务方/管理员通过后台界面修改、需要审计与回滚的动态配置。例：租户级费率表、白名单条目、动态规则表。

判定流程：

```
启动必需 且 不热更                → env
热更 且 运维改 且 有默认值        → yaml
业务方改 或 需审计/回滚 或 量大   → DB
```

```go
// ❌ yaml 缺失直接 panic，违反"有默认值裸启动"
cfg := MustLoadYAML("/etc/app/rate.yaml")

// ✅ 缺失走代码默认，存在则覆盖
cfg := DefaultRateConfig()
if data, err := os.ReadFile("/etc/app/rate.yaml"); err == nil {
    _ = yaml.Unmarshal(data, &cfg)
}
```

## yaml vs DB 判定矩阵【硬】

热更场景下两者边界：

| 维度 | yaml (configmap) | DB + API |
|---|---|---|
| 改动主体 | 运维 / SRE | 业务方 / 管理员 |
| 变更频率 | 低（按发布或工单） | 中高（按业务节奏） |
| 变更入口 | git PR + CI | 后台界面 |
| 审计与回滚 | 走 git 历史 | 走业务审计表 |
| 条目规模 | 小（几行到几十行） | 大（几百到百万行） |

满足"业务方改 / 后台界面 / 审计回滚 / 大量条目"任一项 → 应走 DB+API，不得塞 configmap。

## 涉密分层【硬】

- 业务侧凭据（第三方 API token、webhook secret、业务方维护的代理账号等）→ 可走 yaml / DB，但仍应走环境隔离与最小权限。
- 核心凭据（DB 密码、JWT 签名密钥、KEK、mTLS 私钥、CA 私钥）仅当出现「多租户独立密钥 / 多版本轮换共存 / 业务流程颁发」等扩展需求时可下沉 DB，且应用 envelope encryption：DB 只存 `KMS.Encrypt(key)` 密文，KEK 留在 secret/KMS/HSM。KEK 本身不得落 DB，CA 根私钥不得落 DB。

## 热更 fail-safe【硬】

- 首次加载与热更应走同一路径：启动期解析失败仍然 fail-fast，运行期解析失败仅保留旧值，两种行为分流但代码同源。

## 留给项目的【软】

框架不钉死，由各项目按业务定：具体配置项归类、yaml/DB 各自的 schema、reload 机制选型（fsnotify / SIGHUP / Watch API / TTL）、热更轮询周期、KMS 选型（云厂商 KMS / Vault Transit / HSM）、envelope 加密算法。

## 自检清单

- [ ] 配置项按"启动必需+不热更 / 热更+有默认值 / 业务方改"三选一落到 env / yaml / DB，无混用
- [ ] 核心凭据下沉 DB 的场景，DB 只存密文，KEK 留在 secret/KMS；KEK 与 CA 根私钥未落 DB
- [ ] yaml/DB 判定按"改动主体/频率/审计/规模"矩阵选择，未把业务方改的条目塞 configmap
- [ ] yaml 缺失能用代码默认值裸启动；configmap 仅装真正需要热更的项
- [ ] 热更 reload 与首次加载同源
- [ ] 具体配置项归类、reload 机制选型、KMS 选型已按项目定
