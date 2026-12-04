# background-cleanup 实施计划
## 阶段 1：规程与测试（两份可并行）
- [01-main-window-service-cleanup](01-main-window-service-cleanup.md) — /exec、/revise 收尾和 /git-push 清理时处理主窗口开的常驻服务
- [02-subagent-process-cleanup](02-subagent-process-cleanup.md) — 子代理默认前台跑命令，交回报告时自己启动的进程都已结束
