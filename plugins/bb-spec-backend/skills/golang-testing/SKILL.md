---
name: golang-testing
description: Go 测试惯用法（配合 tdd-workflow）——测试文件必须 1:1 对应实现文件（foo_test.go 必有 foo.go）；默认 table-driven + t.Run 子测试；函数字段式 mock；覆盖率目标；test 入口串联 lint。触发：编写/审查 Go 函数或方法、新增 *_test.go、补充测试覆盖、创建 benchmark/fuzz test。跳过：生成代码、vendor、纯配置、非 Go 项目。
user-invocable: false
---

# Go 测试模式

## 用词

- 应 = 必须做；不得 = 禁止做；可 = 允许做。
- 游离测试文件：同目录下没有同名实现文件的 `*_test.go`。

## 适用范围

Go 语言测试的组织方式，配合 `tdd-workflow` skill 的通用纪律使用。

## 测试文件 1:1 对应实现文件

每个 `*_test.go` 应有同目录、同 basename 的实现文件 `*.go`，且只测这个文件里的导出/包内符号。

- `foo.go` ↔ `foo_test.go`（同包白盒）或 `foo_test.go` 声明 `package foo_test`（黑盒），二者都合法，但都应存在 `foo.go`
- 不得创建无对应实现的 `*_test.go`：例如单开 `helpers_test.go` / `extra_test.go` / `integration_test.go` / `utils_test.go` 把多文件的测试塞进去，应拆回各自的 `<原文件>_test.go`
- 同名实现文件被合并 / 重命名时，对应的 `_test.go` 应同步合并 / 重命名，不得留游离测试
- 跨文件共享的测试夹具（fixture / mock / builder）放在被测包内的正式 `.go` 文件里（如 `testing.go`，用 `//go:build test` 或单独子包），不得藏在游离的 `_test.go`

原因：一一对应才能让"删 `foo.go` 时 `foo_test.go` 也跟着删"成为机械动作，不留指向已死代码的孤儿测试。

例外（应有明确理由，并在 PR 描述里说明）：
- `main_test.go` 承载 `TestMain` 入口，仍对应 `main.go` / package main
- 集成 / e2e 测试集中在专门目录（如 `test/integration/`、`e2e/`），与单测分离；该目录下的 `_test.go` 不要求对应同名 `.go`，但应有清晰的目录约定

## Table-driven 测试

新写的 Go 测试应优先写成 table-driven：用例列成表，每行用 `t.Run(tt.name, ...)` 跑成子测试。项目里已有的测试是平铺写法时，新加的用例同样应写成 table-driven。

```go
func TestParseConfig(t *testing.T) {
    tests := []struct {
        name    string
        input   string
        want    *Config
        wantErr bool
    }{
        {"valid", `{"host":"localhost"}`, &Config{Host: "localhost"}, false},
        {"invalid JSON", `{bad}`, nil, true},
        {"empty", "", nil, true},
    }
    for _, tt := range tests {
        t.Run(tt.name, func(t *testing.T) {
            got, err := ParseConfig(tt.input)
            if tt.wantErr {
                if err == nil { t.Error("expected error") }
                return
            }
            if err != nil { t.Fatalf("unexpected error: %v", err) }
            if !reflect.DeepEqual(got, tt.want) {
                t.Errorf("got %+v; want %+v", got, tt.want)
            }
        })
    }
}
```

原因：真实项目里模型倾向照抄已有测试的写法，不写这条就很少用 table-driven。

## Mock 写法

定义 interface → 写 mock struct（字段为 `XxxFunc func(...)`）→ 测试中注入。mock 策略（优先级、不得做的事）遵循 `golang-constraints` 的「测试」小节。

## 覆盖率

```bash
go test -coverprofile=coverage.out ./...   # 生成
go tool cover -html=coverage.out            # 浏览器查看
go tool cover -func=coverage.out            # 按函数查看
```

| 代码类型 | 目标 |
|---|---|
| 核心业务逻辑 | 100% |
| 公共 API | 90%+ |
| 一般代码 | 80%+ |
| 生成代码 | 排除 |

## 常用命令速查

```bash
go test ./...                    # 全量
go test -v ./...                 # 详细输出
go test -run TestAdd ./...       # 按名过滤
go test -run "TestUser/Create"   # 子测试
go test -race ./...              # 竞态检测
go test -short ./...             # 跳过慢测试
go test -count=10 ./...          # 重复运行（检测 flaky）
golangci-lint run ./...          # lint（详见 golang-constraints 的「Lint 工具」）
```

`test` 入口应串联 lint：项目级"跑测试"的统一入口（`Makefile` 的 `test` target / `package.json` 的 `test` script / CI 的 `test` job）应把 `golangci-lint run` 和 `go test` 一起跑，任一失败即整体失败。原因：lint 单开 job 容易在赶进度时被关掉或被忽视。示例 Makefile：

```makefile
.PHONY: test
test:
	golangci-lint run ./...
	go test -race ./...
```

## 核心纪律

TDD 流程（Red-Green-Refactor、先测试后实现）遵循 `tdd-workflow` skill。Go 特有补充：
- 测试名格式 `TestUser_CreateUser`（`Test<类型>_<方法>`）
