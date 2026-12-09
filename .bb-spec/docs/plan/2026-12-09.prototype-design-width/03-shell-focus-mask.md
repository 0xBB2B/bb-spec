---
name: 03-shell-focus-mask
description: 点改动后目标元素以外盖黑色 60% 遮罩约 1.3 秒，替换紫色闪烁色块
---
# 点改动时盖遮罩

## 目标
点改动列表里的一条后，框里页面滚到目标元素，目标以外盖一层黑色半透明遮罩，约 1.3 秒后淡出；目标元素上没有紫色色块。

## 业务规则（来源：PRD 02-focus-mask）
- 点一条可点的改动 → 这条改动所在的页面滚动到目标元素，使它在页面区域竖直居中（滚不到时停在最近的位置）。
- 滚动后目标元素以外盖黑色、60% 透明度遮罩；目标元素四周各多留 4px 不盖，目标元素保持原样显示。
- 时间：从点击起 120ms 内淡入；第 1300ms 开始淡出，淡出 200ms；之后遮罩元素不存在。
- 遮罩还在时再点另一条：旧遮罩立即去掉，对新目标重新开始计时。
- 遮罩只盖页面本身：单个视图不盖页面两边露出的外壳深色底；并排视图只盖这条改动所属方案的那一格，其他格不变暗（现有 `locateChange` 只给所属那一格的 iframe 发 `locate` 消息，遮罩画在 iframe 里面，天然满足）。
- 遮罩不挡鼠标：显示期间点击、滚动页面和没有遮罩时一样。
- 系统开了"减少动态效果"：页面直接跳到目标位置（不平滑滚动）；遮罩直接出现，第 1300ms 直接消失，没有淡入淡出。
- 目标元素上不出现紫色半透明色块，也不闪烁；原来的 `.mk-flash` 样式、`mk-flash` 动画和 1200ms 闪烁一并删掉。

## 涉及文件
- `plugins/bb-spec-workflow/templates/ui-preview-shell.html` 修改

## 成品定义
`MARK_CSS` 里删掉 `.mk-flash` 规则、`@keyframes mk-flash` 和它的 `prefers-reduced-motion` 规则，换成下面这段（原样写入；`.mk-flash-layer` 改名为 `.mk-mask-layer`，和 `.mk-layer` 共用的定位规则同步改名）：

```css
.mk-mask { position: fixed; box-sizing: border-box; box-shadow: 0 0 0 100000px rgba(0, 0, 0, .6); pointer-events: none; animation: mk-mask-in 120ms ease-out both, mk-mask-out 200ms ease-in 1300ms forwards; }
@keyframes mk-mask-in { from { opacity: 0; } to { opacity: 1; } }
@keyframes mk-mask-out { from { opacity: 1; } to { opacity: 0; } }
@media (prefers-reduced-motion: reduce) { .mk-mask { animation: none; } }
```

遮罩元素是一个透明矩形，按目标元素在视口里的位置外扩 4px 摆放（`position: fixed`），四周靠 `box-shadow` 铺满变暗；它挂在 `.mk-mask-layer` 里。遮罩还在时，任何元素滚动（捕获阶段的 scroll）或窗口大小变化都重新摆放，所以整页滚动、内部容器滚动、固定或吸顶的目标都能框住。

## 函数清单
### plugins/bb-spec-workflow/templates/ui-preview-shell.html（`MARK_BRIDGE` 框内脚本）
| 函数名 | 职责 |
|---|---|
| `locate` | 修改：滚动到目标（减少动态效果时直接跳）；去掉上一个遮罩和它的计时器；按目标位置外扩 4px 建遮罩元素放进遮罩层；减少动态效果时 1300ms 后移除，否则 1500ms 后移除 |
| `clearMask` | 新增：立即移除当前遮罩元素并取消它的移除计时器 |
| 初始化（建图层处） | 修改：建 `.mk-mask-layer` 替代 `.mk-flash-layer` |
| `MARK_CSS` | 修改：按成品定义替换闪烁样式 |

## 协作关系
- 外壳 `changeEntry` 点击 → `locateChange` → `tellFrame(所属格子或 #stage, { locate: id })` → 框内消息监听 → `locate` → `clearMask` → 建遮罩
- 遮罩坐标按框内页面坐标计算；01 的缩放在 iframe 外部用 `transform` 实现，不影响框内坐标
- 无外部依赖

## 验证方式
- 测试入口：`bash tests/ui-preview-shell.test.sh`（文本检查 + node `vm` 假 DOM 跑框内脚本）
- 测试输入：一个带 3 处 `data-chg` 的页面；向框内脚本发 `{ locate: 0 }`，再在 1500ms 内发 `{ locate: 1 }`；分别模拟 `prefers-reduced-motion: reduce` 匹配与不匹配
- 预期结果：
  - [ ] 外壳文本含 `rgba(0, 0, 0, .6)`、`120ms`、`1300ms`、`200ms`，不含 `mk-flash`、`rgba(99, 102, 241, .35)`
  - [ ] `{ locate: 0 }` 后遮罩层里恰好一个 `.mk-mask`，位置等于目标元素矩形四周各外扩 4px，`pointer-events` 为 `none`
  - [ ] 目标元素上没有新增任何带紫色背景的元素
  - [ ] 第二次 `locate` 后遮罩层里仍只有一个 `.mk-mask`，对应第二个目标
  - [ ] 不减少动态效果：`scrollIntoView` 用 `smooth`、`center`；1500ms 后遮罩元素不存在
  - [ ] 减少动态效果：`scrollIntoView` 用 `auto`；1300ms 后遮罩元素不存在
