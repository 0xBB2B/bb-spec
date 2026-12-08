---
name: authz-constraints
description: 授权（authZ）约束——默认拒绝；集中决策禁散落 `if role==`；两级检查 = 角色/权限 + 资源 ownership；多租户过滤下沉数据层。触发：设计/实现权限校验、角色或权限模型、资源 ownership、多租户隔离、管理员鉴权。跳过：身份认证（→auth-constraints）、纯公开资源、与权限无关的业务逻辑。
user-invocable: false
---

# 授权约束（authZ）

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 【硬…】【软】标在小节标题上，表示整节的级别：【硬】必守，【软】由项目按业务自己选，【硬 · 条件适用】只在条件成立时必守；节里条文仍用应、不得、可写。
- enforcer：统一做授权判定的组件，业务代码把「谁要对什么做什么」交给它，它回答放行或拒绝。
- ownership：资源归属，即这一条数据属于哪个用户或租户。

适用于后端服务的权限校验、角色/权限模型、资源归属、多租户隔离等授权相关的设计、实现、文档与 review。本约束接在 `auth-constraints`（认证 authN）之后：authN 确认「你是谁」，本约束判定「你能不能做这件事」。原则技术栈无关，示例用 Go + SQL。

## 默认拒绝【硬】

- 无显式授权即拒绝：新端点默认视为「需授权」，应显式声明放行规则才可访问；漏配的后果是拒绝，不是放行。

## 集中决策【硬】

- 授权判定应走统一 enforcer / policy 层，不得在业务代码里散落 `if user.Role == "admin"`、`if user.ID == owner`。
- 判定入参应标准化为 (subject, action, resource, context) 四元组，规则集中定义、单点维护，同 `observability` 的"级别映射单点维护"。
- 业务侧只声明「这个操作需要什么权限」，不自己实现判定逻辑。
- 权限点 / 规则应集中定义，不得以字面量散布在各 handler。

```go
// ✅ 集中判定
if err := authz.Enforce(ctx, sub, "order:delete", order); err != nil {
    return err // 统一返回 403 错误码
}
// ❌ 业务代码散落角色判断，规则漂移、漏点难查
if sub.Role != "admin" && sub.ID != order.OwnerID { ... }
```

## 两级检查【硬】

授权应同时覆盖两个粒度，缺一不可：

| 粒度 | 校验内容 | 位置 | 漏掉的后果 |
|---|---|---|---|
| 粗粒度 | 角色/权限：有没有「删除订单」这个能力 | 入口中间件 / 拦截器 | 越权调用受限接口 |
| 细粒度 | 资源 ownership：这一单是不是你的 / 在你租户内 | service / 数据层（中间件拿不到具体资源） | 横向越权（IDOR）：有权限但操作了别人的数据 |

ownership 应在取到资源后、在业务/数据层显式校验，因为中间件只能拦"有没有这类权限"，拦不住"操作了不属于你的那一个"。

## 多租户隔离【硬 · 条件适用】

仅当系统是多租户（SaaS）时适用，但一旦适用即为硬约束：

- 租户过滤应下沉到数据层默认作用域：在 repository / ORM 全局 scope 强制 `WHERE tenant_id = ?`，不得靠每个 handler 记得手写 `if`，因为漏一个就跨租户泄露；同 `database-constraints` 软删除"所有查询带 `deleted = 0`"的思路。
- 跨租户访问应视为越权，按 403 处理并审计。

## 错误码【硬】

- 授权错误码应并入 `api-design` 的 `A-BBB-CCCC`，不得另起体系。

## 授权审计【硬】

- 授权日志字段应含 `subject` / `action` / `resource` / `decision` / `reason`；授权拒绝用 WARN（业务非阻断），不得污染 ERROR 告警。

## 实现边界【硬】

- 授权依赖 authN 的产出（会话身份）、产出审计交给 observability、错误码用 api-design，不重复造。

## 留给项目的【软】

框架不钉死，由各项目按业务定：

- 策略引擎：自研 / Casbin / OPA（OpenPolicyAgent）等，由规模与复杂度决定。
- 具体角色、权限点清单、角色-权限映射。
- 租户模型：是否多租户、隔离粒度（共享库带 `tenant_id` / 独立 schema / 独立库）。

## 自检清单

- [ ] 默认拒绝：新端点未显式放行即不可访问
- [ ] 授权判定集中在 enforcer，无业务代码散落 `if role==` / `if id==owner`
- [ ] 粗粒度（角色/权限）+ 细粒度（资源 ownership）两级都覆盖，无 IDOR 横向越权
- [ ] 多租户（如适用）：`tenant_id` 强制过滤下沉数据层默认作用域，非逐 handler 手写
- [ ] 错误码走 `api-design` 的 `A-BBB-CCCC`
- [ ] 授权日志用 WARN 记拒绝，含 subject/action/resource/decision
- [ ] 权限模型 / 策略引擎 / 角色定义已按业务明确选定（框架不替你选）
