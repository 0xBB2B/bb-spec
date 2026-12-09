# prototype-change-marks 实施计划
## 阶段 1：外壳标出改动
- [01-shell-change-marks](01-shell-change-marks.md) — 外壳画改动标记和删除占位条，左栏改动列表，「标出改动」开关
## 阶段 2：并排与规则
- [02-shell-side-by-side](02-shell-side-by-side.md) — 多方案默认并排、滚动同步、放大；切方案保持滚动 [依赖: 01-shell-change-marks]
- [03-designer-rules](03-designer-rules.md) — 子代理声明本次改动和本轮改动，对比和确认清单不算标记 [依赖: 01-shell-change-marks]
