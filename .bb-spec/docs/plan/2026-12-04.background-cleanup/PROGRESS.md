# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-main-window-service-cleanup | done | 2026-12-04 |
| 02 | 02-subagent-process-cleanup | done | 2026-12-04 |
## 当前
全部 plan 已完成，准备收尾：全量测试 → doc-update → 删 plan 目录。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 02-subagent-process-cleanup 自修第 1 轮：Review 报原型子代理漏 10 分钟等待规定、前台等待无卡死判定和停进程范围；用户 2026-12-04 选改 PRD（小改 C2、C4）后重走 Test→Impl→Review。结果：测试 65/65 通过，复审 PRD 4/4 合规，另报 2 条鲁棒性问题
- 02-subagent-process-cleanup 自修第 2 轮：kill -0 只查组长、结束后组里可能留子进程；原型子代理起服务没拿进程组号；补测试→改实现→复审。结果：测试 74/74 通过，复审 PRD 4/4 合规，两条都修到位；另报 1 条：超过 10 分钟的脚本拿不到退出码（2 轮自修已用完；用户 2026-12-04 同意再修一轮）
- 02-subagent-process-cleanup 自修第 3 轮（用户同意超出上限）：超过 10 分钟的脚本拿不到退出码；补测试→改实现→复审。结果：测试 98/98 通过，复审又报单引号、不理会 TERM 两条；连续 3 轮未收敛，停下问用户
- 02-subagent-process-cleanup 改做法（用户 2026-12-04 选定）：长脚本和常驻服务改用共用脚本 run-in-group.sh，plan 02 重写后重走 Test→Impl→Review。结果：测试全过；复审报 Linux 上取修改时间出错、cd 失败仍执行命令、输出目录不存在仍报启动成功、Bash 默认 2 分钟超时 4 条
- 02-subagent-process-cleanup 共用脚本自修第 1 轮：修上面 4 条并补测试。结果：macOS、Linux 都 28/28，复审确认到位；又报 1 号进程不回收的容器里已退出进程被当成活着
- 02-subagent-process-cleanup 共用脚本自修第 2 轮：Linux 上判断组里有没有进程时跳过已退出、未回收的进程。结果：三处环境 28/28；复审又报读 /proc 时报错漏出、等待按循环次数计时会超时 2 条，属本轮代码引入的鲁棒性问题，直接修（报错整体静默、改按时间截止），macOS、Linux 两种容器均 28/28，未再复审
- 01-main-window-service-cleanup 自修第 1 轮：Review 报 PRD C2 时机写反（用户 2026-12-04 选改 PRD 为「简报之后」）、exec 收不回 revise 交回的服务、lsof 缺失误判、补发段漏写仍在监听、git-push 选项说明不准、测试缺口 3 条；补测试→改实现→复审。结果：测试 48/48 通过，复审 PRD 8/8 合规；复审另报 2 条测试缺口已补（51/51）
## 无关发现（发现一条记一条）
- plugins/bb-spec-workflow/skills/prototype/SKILL.md:54（及第 5 行 allowed-tools）用 `stat -f %m` 判断原型文件改没改，Linux 上输出的是文件系统信息，比较不可信；后果：Linux 用户的原型改动检测失效；估计 10 分钟
