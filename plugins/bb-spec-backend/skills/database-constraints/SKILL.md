---
name: database-constraints
description: 关系型数据库 schema 与访问约定——UUIDv7 应用层主键；`deleted` 微秒时间戳软删 + UNIQUE 联合；created_at/updated_at 由 DB 管理；全链路 UTC。触发：编写/修改 .sql、migration、DDL；设计表结构或数据模型。跳过：非关系型存储（Redis/MongoDB/ES）、不动 schema 的查询调优、代码生成物。
user-invocable: false
---

# 数据库规范约束

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 软删除：删除时不删行，只在 `deleted` 列写入删除时间。

## 适用范围

适用于：关系型数据库的表结构设计、migration / DDL 编写，以及文档 / PRD / 设计 / review 中涉及数据模型的部分。只约束 DB 侧。

## 通用原则（方言无关）

1. 主键 = 应用层生成的 UUIDv7：时间有序、利于索引局部性。不得由 DB 端生成主键，不得对外暴露自增 ID。
2. 软删除：`deleted BIGINT NOT NULL DEFAULT 0`，删除标记 = UTC 微秒时间戳。所有 UNIQUE KEY 应与 `deleted` 联合。不得用 `is_deleted BOOL`（同一自然键只能软删一次，第二次撞联合 UNIQUE）或 `deleted_at DATETIME NULL`（NULL 不参与唯一性比较，活跃行约束失效）。
3. 时间戳由 DB 管理：`created_at` / `updated_at` 由数据库自动维护。不得在 INSERT / UPDATE 里显式写入，不得由应用层手动赋值；写入后应回读获取 DB 生成值。
4. 全链路 UTC：连接会话、SQL 函数、应用层取时三处统一 UTC，不得依赖服务器本地时区。
5. 字符集：建库建表应按下表显式声明，不得依赖实例默认配置。

## 方言落地

| 约定 | MySQL | PostgreSQL |
|---|---|---|
| UUIDv7 主键列 | `BINARY(16)` | `uuid` |
| 时间戳列 | `DATETIME(6)` | `timestamptz(6)` |
| created_at | `DEFAULT CURRENT_TIMESTAMP(6)` | `DEFAULT now()` |
| updated_at | `DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6)` | `moddatetime` trigger（见下） |
| 会话时区 | `time_zone = '+00:00'` | `TimeZone = 'UTC'` |
| SQL 取当前 UTC | `UTC_TIMESTAMP(6)` | `now()`（`timestamptz` 存储即瞬时值） |
| 字符集 | 库表声明 `utf8mb4` + `utf8mb4_0900_ai_ci` | 建库声明 `ENCODING 'UTF8'` |

PostgreSQL 维护 updated_at：PG 没有 `ON UPDATE` 的等价写法，统一用 contrib 扩展 `moddatetime`。

```sql
CREATE EXTENSION IF NOT EXISTS moddatetime;
CREATE TRIGGER set_updated_at BEFORE UPDATE ON <table>
  FOR EACH ROW EXECUTE FUNCTION moddatetime(updated_at);
```

## 建表示例（MySQL）

```sql
CREATE TABLE user (
  id         BINARY(16)   NOT NULL,
  email      VARCHAR(255) NOT NULL,
  deleted    BIGINT       NOT NULL DEFAULT 0,
  created_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  UNIQUE KEY uk_email (email, deleted)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
```
