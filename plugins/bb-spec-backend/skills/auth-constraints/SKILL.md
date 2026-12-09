---
name: auth-constraints
description: 认证与会话约束（authN，不含 authZ）——双 token、refresh 原地轮换 + 重放即吊销、滑动续期、密码 argon2id。触发：实现/设计登录注册、token 签发/刷新/校验、会话或设备管理、密码哈希、登出/吊销、前端 token 携带与刷新。跳过：权限判定（→authz-constraints）、第三方 SSO 托管、与认证无关的业务端点。
user-invocable: false
---

# 认证与会话约束（authN）

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 【硬…】【软…】标在小节标题上，表示整节的级别：【硬】必守，【软】由项目按业务自己选；节里条文仍用应、不得、可写。条文和表格里的【软取值】【软参数】表示这个数值是建议值，项目可调，机制本身仍要守。
- access / refresh：access 是每次请求携带的短期 token；refresh 是只用来换新 token 对的长期 token。
- 轮换（rotation）：每次用 refresh 换 token 时，把 refresh 也换成新的。
- 宽限窗口：轮换后的一小段时间，旧 refresh 仍按网络重试处理，不当作攻击。

适用于登录/登出、token 签发与校验、会话与设备管理、密码存储等认证相关的设计、实现、文档与 review。只做认证（authN），不含授权（authZ）：RBAC / 资源 ownership / 权限模型不在本约束范围。

## 双 token 机制【硬】

| token | 形态 | TTL | 内容 / 落库 |
|---|---|---|---|
| access | JWT（无状态、不查库） | 5–15min【软取值】 | 最小 claim：`sub`(user_id)、`device_id`、`jti`、`iat`、`exp` |
| refresh | 不透明随机串（≥256 bit） | 7–30d【软取值】 | 落库，且只存哈希（如 SHA-256），不得存明文 |

- 滑动续期：每次用 refresh 刷新时应把 `expires_at` 顺延到 `now + refresh TTL`。只要用户活跃间隔 < refresh TTL，会话滚动有效。
- 会话最长寿命：项目应就「会话是否设最长寿命上限」显式决策，框架不替项目选，但不得跳过这个决策；上限取值由项目定。

| 决策 | 做法 |
|---|---|
| 设上限 | `absolute_expires_at` = 首次登录起最长寿命（如 30–90d），与滑动续期取先到，到点强制重登 |
| 显式不设（`absolute_expires_at` 留空） | 活跃即永久，活跃用户永不被动踢出（消费级常见）。此时应靠 rotation + 重放检测（「refresh 会话落库 + 轮换」一节）防泄露，因为长期有效的 refresh 被盗后只有这样才可被察觉并吊销 |

## refresh 会话落库 + 轮换【硬】

- 一行 / 会话，原地更新：一个 `(user_id, device_id)` 登录会话就是一行。rotation = 在同一行上把 `refresh_token_hash` 换新、`expires_at` 顺延，不得插新行，这样表大小 = 活跃设备数，与刷新次数无关。
- 轮换 + 宽限窗口 + 泄露吊销：应保留上一个 token 哈希（`prev_token_hash`）以容错网络重试 / 并发。收到 refresh，比对哈希分三种：

| 命中 | 判定 | 动作 |
|---|---|---|
| = `refresh_token_hash`（current） | 正常刷新 | `prev ← current`、`current ← 新`、`rotated_at ← now`、顺延 `expires_at`，返回新 token 对 |
| = `prev_token_hash` 且 `now - rotated_at ≤ 宽限窗口`（如 30–60s【软取值】） | 网络重试 / 并发，非攻击 | 幂等放行、签发可用 token，不踢人 |
| 两者都不命中，或 = prev 但超窗口 | 真重放 / 泄露 | 吊销该 `(user_id, device_id)` 全部会话（置 `deleted`） |

- 会话表应遵循 `database-constraints`（UUIDv7 主键、`deleted` 软删除、DB 管理时间戳、全链路 UTC）。`deleted != 0` 表达会话作废/登出/吊销：单设备登出置当前会话 `deleted`，全端登出置该 user 所有会话 `deleted`，管理员踢出置指定会话 / 用户 `deleted`。有效会话 = `deleted = 0 AND now < expires_at AND (absolute_expires_at IS NULL OR now < absolute_expires_at)`。

```sql
CREATE TABLE auth_session (
  id                  BINARY(16)   NOT NULL,             -- UUIDv7（应用层生成）
  user_id             BINARY(16)   NOT NULL,
  device_id           VARCHAR(128) NOT NULL,             -- 客户端持有的稳定唯一设备标识，不强制 UUID（Android ID / IDFV / 自生成随机串等）
  refresh_token_hash  BINARY(32)   NOT NULL,             -- 当前有效 refresh 哈希（原地更新，禁存明文）
  prev_token_hash     BINARY(32)   NULL,                 -- 上一个 refresh 哈希，配合宽限窗口容错
  rotated_at          DATETIME(6)  NULL,                 -- 上次轮换时间，判是否在宽限窗口内
  user_agent          VARCHAR(512) NULL,                 -- 仅展示用，禁做安全判定
  expires_at          DATETIME(6)  NOT NULL,             -- 滑动过期
  absolute_expires_at DATETIME(6)  NULL,                 -- 会话最长寿命；NULL = 不设上限（活跃即永久）
  deleted             BIGINT       NOT NULL DEFAULT 0,   -- 作废/登出/吊销，UTC 微秒
  created_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  UNIQUE KEY uk_refresh (refresh_token_hash, deleted),
  KEY idx_user_device (user_id, device_id, deleted)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
```

## 设备识别【硬机制】

- `device_id` = 客户端持有的稳定唯一设备标识，首次确定后应持久化（Web 存本地、移动端存原生存储），每次刷新随 refresh 绑定上送。要求稳定、唯一、客户端持久化，格式不强制 UUID：Web 可自生成 UUIDv4，移动端可用平台 ID（Android ID、iOS identifierForVendor）或自生成随机串。

## 多设备策略【软 — 项目自选】

同一套 `auth_session` 机制天然支持三种策略，skill 给能力、不强制选哪种，但项目应按业务明确选定：

| 策略 | 实现（同一套机制） |
|---|---|
| 多设备并存 | 每 `(user_id, device_id)` 一条有效会话，互不影响 |
| 单设备互踢 | 新登录时把该 user 其余会话 `deleted` 掉 |
| 限最多 N 台 | 登录时统计有效会话数，超 N 删最旧 |

## 密码与登录凭证【硬下限】

- 哈希应用 argon2id：推荐 `m=19456 KiB, t=2, p=1` 起步【软参数，按硬件压测调】。
- 登录失败限流 / 锁定：应有失败计数 + 退避或锁定防爆破，阈值与策略由项目定。

## token 存储【硬】

- Web 端 token 应存 `localStorage`。

## 登出与吊销【硬机制 / 软范围】

JWT access 的取舍：access 无状态，吊销后仍有效至自然过期（≤ access TTL），靠短 TTL 缩小这段窗口。如需即时吊销 access，需另上 `jti` 黑名单；本框架默认不做，需要时项目自行扩展。

## 错误码【硬】

认证类错误应归入一个模块号，统一走 `api-design` 的 `A-BBB-CCCC`，不得另起体系。模块号 `BBB` 由项目按 `api-design` 分配（下表占位 `0xx`）：

| 场景 | HTTP | code 示例 |
|---|---|---|
| access 过期 | 401 | `1-0xx-0001` |
| token 签名无效 | 401 | `1-0xx-0002` |
| refresh 失效 / 已轮换 / 重放 | 401 | `1-0xx-0003` |
| 设备不匹配 | 401 | `1-0xx-0004` |
| 账号或密码错误 | 401 | `1-0xx-0005` |
| 登录失败过多 / 锁定 | 429 | `1-0xx-0006` |

## 自检清单

- [ ] access=JWT 短期（5–15min、最小 claim）；refresh=不透明串落库且只存哈希
- [ ] 滑动续期；已就会话最长寿命显式决策（设上限值，或显式不设 = 活跃即永久）
- [ ] refresh 轮换 = 原地更新同一行（不插行）；prev_token_hash + 宽限窗口容错网络重试；超窗口重放 → 吊销整链
- [ ] 会话表遵循 `database-constraints`（UUIDv7 / `deleted` 软删除 / DB 时间戳 / UTC）
- [ ] device_id 为客户端持有的稳定唯一标识（不强制 UUID，移动端可用平台 ID）
- [ ] 多设备策略已按业务明确选定（机制不替你选）
- [ ] 密码用 argon2id；有登录失败限流/锁定
- [ ] 认证错误码并入 `api-design` 的 `A-BBB-CCCC`，未另起体系
