# prototype-design-width 实施计划
## 阶段 1：外壳
- [01-shell-design-width](01-shell-design-width.md) — 按设计宽度排版单个和并排视图，拉伸窗口只重算缩放
- [02-shell-change-list-below](02-shell-change-list-below.md) — 改动列表挪到框下面，并排时每格下面各一条 [依赖: 01-shell-design-width]
- [03-shell-focus-mask](03-shell-focus-mask.md) — 点改动时目标以外盖黑色遮罩，替换紫色闪烁 [依赖: 02-shell-change-list-below]
## 阶段 2：子代理规则
- [04-designer-rules](04-designer-rules.md) — 子代理每页写设计宽度、改动列表位置说法与外壳一致
