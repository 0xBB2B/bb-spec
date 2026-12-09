# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-shell-design-width | done | 2026-12-09 |
| 02 | 02-shell-change-list-below | done | 2026-12-09 |
| 03 | 03-shell-focus-mask | done | 2026-12-09 |
| 04 | 04-designer-rules | done | 2026-12-09 |
## 当前
全部 plan 完成，进入收尾。
## 阻塞
（无）
## 重试与自修（每次记一条）
- 01-shell-design-width 第 1 轮自修：Review 发现原型报错后拉伸窗口会把报错标题盖掉、报错页被按设计宽度缩放；补测试 + 改实现 → 通过，复查 10/10 合规
- 02-shell-change-list-below 第 1 轮自修：Review 发现报错页下面留着旧改动列表、LIST_MIN 24px 只为测试改了真实排版；补测试 + 改实现 → 通过，复查 11/11 合规
- 03-shell-focus-mask 第 1 轮自修：Review 发现页面在内部容器里滚动时遮罩停在原处、盖住目标；改成按视口位置摆放并在滚动时重摆，补测试 + 改实现 → 通过，复查 8/8 合规（真实 Chrome 实测内滚、整页滚、缩放均框住目标）
## 无关发现（发现一条记一条）
- plugins/bb-spec-workflow/templates/ui-preview-shell.html:546 改动角标只在 body 尺寸变化时重新摆放，页面在内部容器里滚动后「新增」「修改」角标留在原处、不跟着元素走；本分支之前就有。不处理：内滚布局的原型角标对不上元素。估计 20 分钟。
