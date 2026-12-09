---
name: api-design
description: REST API 设计规范——URL 用复数+kebab、单资源直返不包 data、集合带 items/meta/links 分页、错误码 A-BBB-CCCC 结构化、查询参数写法、限额与版本数。触发：设计/审查 API 端点与契约、实现分页/过滤/排序、设计错误响应、规划 API 版本。跳过：GraphQL/gRPC/事件流（非 REST）、内部 RPC 协议、纯前端路由。
user-invocable: false
---

# REST API 设计规范

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。

## URL 结构

- 资源应用复数名词，kebab-case：`/api/v1/team-members`
- 不得：URL 中带动词（`/getUsers`）、单数资源名、snake_case

## 响应格式

单资源：直接返回资源对象，不得用 `data` 包装。
```json
{ "id": "abc", "name": "...", "created_at": "..." }
```

集合（带分页）：
```json
{
  "items": [...],
  "meta": { "total": 142, "page": 1, "per_page": 20, "total_pages": 8 },
  "links": { "self": "...", "next": "...", "last": "..." }
}
```

错误：
```json
{
  "error": {
    "code": "1-001-0001",
    "message": "Request validation failed",
    "details": [{ "field": "email", "message": "Must be valid" }]
  }
}
```

错误码格式 `A-BBB-CCCC`：`A` = 来源（1 用户端 / 2 系统 / 3 第三方），`BBB` = 三位模块号，`CCCC` = 四位模块内编号。`error.code` 只允许此格式；不得用自由格式（`validation_error` 等语义字符串）、不得跨模块复用编号、不得两套错误码体系并存。

## 分页

- Offset：`?page=2&per_page=20`
- Cursor：`?cursor=xxx&limit=20`

## 过滤、排序、搜索

- 过滤：`?status=active&price[gte]=10&price[lte]=100`
- 排序：`?sort=-created_at,price`（`-` 前缀降序）
- 搜索：`?q=wireless+headphones`
- 稀疏字段：`?fields=id,name,email`

## 认证

- API key（server-to-server）：`X-API-Key: sk_live_xxx`

## 限流

| 层级 | 限额 | 维度 |
|---|---|---|
| 匿名 | 30/min | Per IP |
| 认证用户 | 100/min | Per user |
| 付费 | 1000/min | Per API key |
| 内部服务 | 10000/min | Per service |

## 版本策略

最多维护 2 个活跃版本。

## 上线检查清单

- [ ] URL 命名规范（复数、kebab-case、无动词）
- [ ] 错误响应标准格式（`error.code` 用 `A-BBB-CCCC`）
- [ ] 限流配置
