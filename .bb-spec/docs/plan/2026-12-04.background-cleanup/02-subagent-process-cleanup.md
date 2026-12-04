---
name: 02-subagent-process-cleanup
description: 子代理默认前台跑命令，长脚本和常驻服务用共用脚本按进程组启动、等待、停止，交回时进程都已结束
---
# 子代理交回报告前结束自己启动的进程

## 目标
所有子代理交回报告时，自己启动的进程都已结束。长脚本和原型子代理的常驻服务统一用插件自带的 `run-in-group.sh` 启动、等待和停止，规程只写"用它"，细节由脚本保证、由真实进程测试验证。

## 业务规则（来源：PRD 02-subagent-process-cleanup）
- 除原型子代理（prototype-designer）外的子代理，跑命令一律用前台方式：Bash 不用后台参数（`run_in_background`），不用 Monitor。
- 所有子代理（含原型子代理）要等超过 10 分钟的脚本：作为单独的进程组启动、输出写进文件，再分段用前台方式等到结束；看退出码判断成败，非 0 是失败；输出连续 30 分钟没变化、还没结束 → 判定卡死，停掉这个进程组，报告里写明。
- 原型子代理只为出原型或做对比启动常驻服务时可以让它留着运行，同样按进程组启动和停止；交回报告前停掉并确认端口不在监听。
- 所有子代理交回报告时，自己启动的进程都已结束；停进程只停自己启动的进程组，不用 `pkill -f`、`killall`。
- 必须处理的情况（前 3 轮审查实测出来的）：命令里带单引号；脚本带头的进程退出后组里还留着子进程；进程不理会停止信号（TERM）；包着命令的外层进程被强杀、没留下退出码。
- 决策理由：把这套流程写成文字复制进 8 个子代理，连续 3 轮审查都找出新漏洞，测试也只能查"写没写这句话"。用户 2026-12-04 选定改成共用脚本：一处实现，用真实进程测试。跑脚本子代理（script-runner）的「指令」第 3～7 步本次不动，它是否改用共用脚本另外问用户。

## 涉及文件
- 新建 `plugins/bb-spec-workflow/scripts/run-in-group.sh`（可执行）
- 修改 `plugins/bb-spec-workflow/agents/` 下 8 个文件的 `## 后台进程` 一节（整节替换）
- 新建 `tests/run-in-group.test.sh`、重写 `tests/subagent-process-rules.test.sh`（Test Agent 写）

## 成品定义

### A. `run-in-group.sh` 的命令行用法（脚本对外的约定，原样实现）

```text
run-in-group.sh start <输出文件> [--cwd <目录>] -- <命令> [参数...]
  在新的进程组里运行命令；命令和参数原样执行，不再经过一层 shell 解析。
  标准输出和错误输出写进 <输出文件>；命令结束时把退出码写进 <输出文件>.exit；
  进程组号写进 <输出文件>.pgid，并打印到标准输出。立即返回，退出码 0。
  启动前删掉上一次留下的 <输出文件>.exit、<输出文件>.pgid。
  --cwd 给出时在该目录里运行；目录不存在 → 不启动，错误信息写到标准错误，退出码 2。

run-in-group.sh wait <输出文件>
  前台最多等 RUN_IN_GROUP_SLICE 秒（默认 540），期间每秒检查一次，打印一行结果，退出码 0：
    done <退出码>  <输出文件>.exit 出现了；先把组里剩下的进程按 stop 的方式清掉再打印
    stuck          还没结束，<输出文件> 已连续 RUN_IN_GROUP_STUCK 秒（默认 1800）没有变化；
                   已按 stop 的方式停掉整个进程组
    gone           进程组里已经没有进程，也没有 <输出文件>.exit（外层被强杀等）
    running        到时间了还在运行，也没卡死
  找不到 <输出文件>.pgid → 错误信息写到标准错误，退出码 2。

run-in-group.sh stop <输出文件>
  给整个进程组发 TERM，最多等 RUN_IN_GROUP_GRACE 秒（默认 10）；组里还有进程就发 KILL，
  再确认组里已经没有进程。组已空 → 打印 stopped，退出码 0；仍有进程 → 打印 still-running，退出码 1。
  找不到 <输出文件>.pgid → 错误信息写到标准错误，退出码 2。

参数不对（子命令未知、缺 <输出文件>、start 缺 -- 或命令）→ 用法写到标准错误，退出码 2。
"组里还有没有进程"用 `kill -0 -- -<进程组号>` 判断（发给整个组），不用只看组长的 `kill -0 <进程组号>`。
"<输出文件> 多久没变化"按文件修改时间算，macOS 和 Linux 都要能用。
```

### B. code-investigator、impl-engineer、prd-reviewer、pre-reviewer、test-engineer、webview-test-runner 这 6 个文件，`## 后台进程` 整节替换为：

```markdown
## 后台进程

- 跑命令一律用前台方式：Bash 不用后台参数（`run_in_background`），不用 Monitor
- 预计超过 10 分钟的脚本，用 `${CLAUDE_PLUGIN_ROOT}/scripts/run-in-group.sh` 跑：
  1. `run-in-group.sh start <输出文件> --cwd <目录> -- <命令> <参数…>` 启动，命令和参数原样跟在 `--` 后面；要用管道或 `&&` 时，先把命令写进 `<输出文件>.sh`，再传 `bash <输出文件>.sh`
  2. 反复运行 `run-in-group.sh wait <输出文件>`（每次最多等 9 分钟，Bash 的 timeout 设成 600000）：输出 `running` 就接着等；`done <退出码>` 是结束了，非 0 就是失败；`stuck` 是输出连续 30 分钟没有变化，已判定卡死并停掉，在报告里写明卡死；`gone` 是没留下退出码就结束了，按失败报告
  3. 要提前停：运行 `run-in-group.sh stop <输出文件>`，输出 `stopped` 才算停干净
- 交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回
- 停进程只停自己启动的进程组，不用 `pkill -f`、`killall`

```

### C. `script-runner.md`，`## 后台进程` 整节替换为：

```markdown
## 后台进程

- 跑命令一律用前台方式：Bash 不用后台参数（`run_in_background`），不用 Monitor
- 脚本按「指令」第 3～7 步启动、等待和判定卡死
- 交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回
- 停进程只停自己启动的进程组，不用 `pkill -f`、`killall`

```

### D. `prototype-designer.md`，`## 后台进程` 整节替换为：

```markdown
## 后台进程

- 只有为出原型或做对比启动常驻服务时可以让进程留着运行；其他命令一律用前台方式，Bash 不用后台参数（`run_in_background`），不用 Monitor
- 常驻服务和预计超过 10 分钟的脚本，都用 `${CLAUDE_PLUGIN_ROOT}/scripts/run-in-group.sh` 跑：
  1. `run-in-group.sh start <输出文件> --cwd <目录> -- <命令> <参数…>` 启动，命令和参数原样跟在 `--` 后面；要用管道或 `&&` 时，先把命令写进 `<输出文件>.sh`，再传 `bash <输出文件>.sh`
  2. 等脚本：反复运行 `run-in-group.sh wait <输出文件>`（每次最多等 9 分钟，Bash 的 timeout 设成 600000）：输出 `running` 就接着等；`done <退出码>` 是结束了，非 0 就是失败；`stuck` 是输出连续 30 分钟没有变化，已判定卡死并停掉，在报告里写明卡死；`gone` 是没留下退出码就结束了，按失败报告
  3. 停服务或提前停脚本：运行 `run-in-group.sh stop <输出文件>`，输出 `stopped` 才算停干净
- 交回报告前用 `run-in-group.sh stop` 停掉自己启动的服务，并确认端口已不在监听
- 交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回
- 停进程只停自己启动的进程组，不用 `pkill -f`、`killall`

```

## 函数清单
### plugins/bb-spec-workflow/scripts/run-in-group.sh
| 函数名 | 职责 |
|---|---|
| `main` | 按第一个参数分发到 start / wait / stop，参数不对时打印用法、退出码 2 |
| `cmd_start` | 解析 `<输出文件>`、`--cwd`、`--` 后的命令，开新进程组运行，写 `.pgid`，打印进程组号 |
| `cmd_wait` | 按 SLICE、STUCK 分段等待，打印 done / stuck / gone / running |
| `cmd_stop` | TERM → 等 GRACE 秒 → KILL → 确认组已空，打印 stopped / still-running |
| `group_alive` | 用 `kill -0 -- -<进程组号>` 判断组里还有没有进程 |
| `file_mtime` | 取文件修改时间（秒），兼容 macOS `stat -f %m` 与 Linux `stat -c %Y` |

## 协作关系
子代理定义加载时 `${CLAUDE_PLUGIN_ROOT}` 被替换成插件安装目录；子代理用 Bash 前台调用 `run-in-group.sh`。`cmd_wait` 结束或卡死时调用 `cmd_stop` 的逻辑清组。不依赖外部服务。

## 验证方式
- 测试入口：`bash tests/run-in-group.test.sh`（真实进程，临时目录用 `mktemp -d` 并在退出时清理；用环境变量把 SLICE/STUCK/GRACE 调成几秒）与 `bash tests/subagent-process-rules.test.sh`（文字断言）；CI 按 `tests/*.sh` 自动跑
- run-in-group.test.sh 预期：
  - [ ] `start` 对 `sleep 30` 在 3 秒内返回，打印的号码等于 `.pgid` 里的号码；之后 `stop` 打印 `stopped` 且组里没有进程
  - [ ] 参数里带单引号：`start out -- printf '%s\n' "a 'b' c"` 后 `wait` 打印 `done 0`，输出文件内容是 `a 'b' c`
  - [ ] `-- sh -c 'exit 3'` → `wait` 打印 `done 3`
  - [ ] `-- sh -c 'sleep 300 & echo hi'`：`wait` 打印 `done 0`，之后组里没有进程（`sleep 300` 被清掉）
  - [ ] `RUN_IN_GROUP_STUCK=2` 跑 `sleep 60`：`wait` 打印 `stuck`，组里没有进程
  - [ ] `RUN_IN_GROUP_SLICE=1` 跑 `sleep 30`：`wait` 打印 `running`
  - [ ] 不理会 TERM 的进程组（如 `bash -c 'trap "" TERM; while :; do sleep 1; done'`）：`RUN_IN_GROUP_GRACE=1` 时 `stop` 打印 `stopped`，组里没有进程
  - [ ] 整组被外部 `kill -9` 后：`wait` 打印 `gone`
  - [ ] `--cwd <目录> -- pwd`：输出文件内容是该目录；`--cwd` 指向不存在的目录 → 退出码 2
  - [ ] 未知子命令、缺参数、没有 `.pgid` 时 `wait`/`stop` → 退出码 2
- subagent-process-rules.test.sh 预期（遍历 agents/*.md）：
  - [ ] 每个文件 `## 后台进程` 在 `## 安全基线` 之前；节内含 `交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回` 和 `停进程只停自己启动的进程组，不用 \`pkill -f\`、\`killall\``；节内不含 `kill -0`
  - [ ] 每个文件节内含 `Bash 不用后台参数（\`run_in_background\`），不用 Monitor`
  - [ ] 除 script-runner.md 外，节内含 `${CLAUDE_PLUGIN_ROOT}/scripts/run-in-group.sh`、`run-in-group.sh wait <输出文件>`、`非 0 就是失败`、`在报告里写明卡死`、`` `gone` ``、`run-in-group.sh stop`
  - [ ] script-runner.md 节内含 `脚本按「指令」第 3～7 步启动、等待和判定卡死`
  - [ ] prototype-designer.md 节内含 `只有为出原型或做对比启动常驻服务时可以让进程留着运行` 和 `交回报告前用 \`run-in-group.sh stop\` 停掉自己启动的服务，并确认端口已不在监听`
  - [ ] `plugins/bb-spec-workflow/scripts/run-in-group.sh` 存在且可执行
