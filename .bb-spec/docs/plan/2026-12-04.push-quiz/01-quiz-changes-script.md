---
name: 01-quiz-changes-script
description: 新增 quiz-changes.sh：按文件内容比对本分支改动文件和上次记录的指纹，列出改过、新增、移出的文件
---
# 改动文件指纹比对脚本

## 目标
`/quiz` 能用一条命令知道"上次记录之后，本分支哪些改动文件的内容变了、多了、少了"，并且 rebase 只改 commit 号、不改文件内容时，结果为空。

## 业务规则（来源：PRD 01-question-list）
- 代码改没改按出处文件的**内容**判断，不按 commit 号判断。`/git-push` 会先 rebase，rebase 后 commit 号全变；按 commit 号比较，刚考完的进度一推送就会被退回（OVERVIEW 决策记录）。
- 出处文件内容和记录时不一样 → 对应核心点退回"没考"，题目和标准答案按现在的代码重新出。
- 本分支在上次记录之后有新改动、带出了清单里没有的核心点 → 补进清单。
- 核心点对应的代码已经删掉 → 从清单里去掉。
- rebase 后出处文件内容没变 → 核心点状态全部保留。
- 题目清单按分支分开保存在本地缓存目录，不进 git。
- 多仓库工作区：一个需求只有一份题目清单，各仓库的改动分别比对。
- 本脚本只负责"哪些文件变了"；哪些核心点受影响、怎么重出题，由 `/quiz` 规程按题目清单里的出处判断（plan 02）。

## 涉及文件
- `plugins/bb-spec-workflow/skills/quiz/scripts/quiz-changes.sh` — 新建
- `tests/quiz-changes.test.sh` — 新建

## 成品定义

脚本用法与输出（写进脚本头部注释，原样落盘）：

```bash
#!/usr/bin/env bash
# 用法：quiz-changes.sh <仓库目录> <基线> <指纹表路径> [--write]
# 比对「本分支相对基线改过的文件」在 HEAD 上的内容和指纹表里记录的内容，每行输出一条，字段用制表符分隔：
#   changed<TAB><路径>   指纹表里有、HEAD 上内容不同（文件在 HEAD 上被删掉也算，指纹记为 deleted）
#   new<TAB><路径>       本分支改过、指纹表里没有
#   gone<TAB><路径>      指纹表里有、已经不在本分支的改动里（比如改动被撤回）
#   summary<TAB>changed=<N> new=<M> gone=<K>   最后一行，总是输出
# 指纹表不存在时，本分支改过的文件全部按 new 输出。
# 带 --write 时，输出之后用当前状态整份覆盖指纹表（先写同目录的临时文件再改名，中途失败不留半个文件）。
# 出错（不是 git 仓库、找不到基线、写指纹表失败）时往 stderr 写一句原因，退出码 2；其余情况退出码 0。
```

指纹表格式（数据格式，`/quiz` 和本脚本共同读写）：

```text
# 每行一个文件：<指纹><TAB><相对仓库根的路径>
# 指纹是这个文件在 HEAD 上的 git blob 号（git rev-parse HEAD:<路径>）；文件在 HEAD 上已删除时写 deleted
# 只记本分支相对基线改过的文件（git diff --name-only <基线>...HEAD），按路径排序；没有表头、没有空行
3b18e512dba79e4c8300dd08aeb37f8e728b8dad	export/handler.go
deleted	export/legacy.go
9f2c4b7e0a1d3c5b6e8f7a9b0c1d2e3f4a5b6c7d	.bb-spec/docs/prd/2026-11-28.order-export/01-export.md
```

## 函数清单
### plugins/bb-spec-workflow/skills/quiz/scripts/quiz-changes.sh
| 函数名 | 职责 |
|---|---|
| `die` | 往 stderr 写原因，退出码 2 |
| `current_state` | 列出本分支相对基线改过的每个文件及其 HEAD 指纹（`-c core.quotePath=false`，中文路径不转义），按路径排序 |
| `compare` | 用 `current_state` 的结果和指纹表比对，输出 changed / new / gone 行和 summary 行 |
| `write_table` | `--write` 时把 `current_state` 的结果写进同目录临时文件，再 `mv` 覆盖指纹表；`mktemp` 失败直接 `die`，不往下执行 |

## 协作关系
脚本自身目录用 `CDPATH= cd -- "$(dirname "$0")"` 求（同 `branch-prds.sh` 写法）。只调 `git`、`sort`、`awk`、`mktemp`、`mv`，不用 jq。`/quiz` 规程（plan 02）对每个相关仓库各跑一次：单仓库跑一次；多仓库工作区对文档仓库和每个代码仓库各跑一次，指纹表分别存。

## 验证方式
- 测试入口：`bash tests/quiz-changes.test.sh`（在临时目录里建 git 仓库：`main` 上一个提交，再切出功能分支做改动）
- 测试输入与预期结果：
- [ ] 指纹表不存在 → 本分支改过的每个文件都输出 `new`，最后一行 `summary	changed=0 new=<N> gone=0`，退出码 0
- [ ] 带 `--write` 运行后再不带 `--write` 运行、期间不改文件 → 只输出 `summary	changed=0 new=0 gone=0`
- [ ] 指纹表文件内容逐行是 `<40 位 blob 号或 deleted><TAB><路径>`，按路径排序
- [ ] 改动一个已记录文件的内容并提交 → 输出 `changed	<该路径>`
- [ ] 在 HEAD 上删掉一个已记录的文件并提交 → 输出 `changed	<该路径>`，`--write` 后它的指纹是 `deleted`
- [ ] 新改一个之前没改过的文件并提交 → 输出 `new	<该路径>`
- [ ] 把某个文件的改动撤回到和基线一样并提交 → 输出 `gone	<该路径>`
- [ ] 在 `main` 上新加一个无关文件，把功能分支 rebase 上去 → 输出 `summary	changed=0 new=0 gone=0`（commit 号变了，结果仍为空）
- [ ] 路径含中文时，输出里的路径是原样中文，不带引号和八进制转义
- [ ] 仓库目录不是 git 仓库、或基线不存在 → stderr 有原因，退出码 2
- [ ] 指纹表所在目录不可写时带 `--write` → 退出码 2，原指纹表内容不变
- [ ] 测试脚本求自身目录用 `CDPATH= cd -- "$(dirname "$0")/.."` 写法，`mktemp -d` 失败直接 `exit 1`（仓库已有的 cdpath-safety、mktemp-failure-safety 测试会扫这两点）
