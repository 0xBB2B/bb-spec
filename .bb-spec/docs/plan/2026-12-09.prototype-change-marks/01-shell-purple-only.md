---
name: shell-purple-only
description: 外壳只画相对现在产品的紫色改动标记，去掉本轮改动的声明、样式、角标、提示和左栏分组
---
# 外壳只标相对现在产品的改动

## 目标
外壳 `ui-preview-shell.html` 只认 `data-chg` 一种改动声明，页面上只有紫色标记和灰色删除占位条，左栏改动列表不分组。

## 业务规则（来源：PRD 01-change-marks）
- 标的是这次需求相对现在产品的改动（「本次改动」），用紫色；原型改了几轮都对照现在产品标。
- C1：新增、修改的元素外画 2px `#6366F1` 虚线框，角标 `#C7D2FE` 底 `#1E1B4B` 字，文字「新增」「修改」。
- C2：删除的元素原位一条 `#E2E8F0` 底、灰色虚线边、文字带删除线的占位条，文字「已删除：<元素名>」。
- C6：悬停或 Tab 聚焦「修改」角标 → 同一行出现「原来：……」；右边放不下放左边，两边都放不下折到角标下面。C7：「新增」角标没有提示。
- C9：开关关着时标记和删除占位条全部不显示，开着时全部显示，滚动位置不变。
- C11：左栏标题「本次改动 N 处」，N 是当前页面、当前状态的改动数。
- C12：标题下面直接列出每一条改动，不分组，没有分组小标题和图例。并排时仍按方案分段「<短名> · N 处」（PRD 02 C10），每段下面直接列。
- C13：每条前面是类型角标（新增、修改、删除），后面一句描述。
- C14～C16、C17、C18（定位闪烁、删除条目在标记关着时不能点、没有改动、整页新增、终端页）行为不变。
- 填写区的声明格式只剩 `data-chg`、`data-was`、`data-note`；页面里其他 data- 属性（如 `data-round`）按普通属性对待，不画标记、不报错。
- 与 ocr 修复一起保留：标记描边只在标记开着时生效；根元素 class 只增减 `marks-off`。

## 涉及文件
- 修改 `plugins/bb-spec-workflow/templates/ui-preview-shell.html`
- 修改 `tests/ui-preview-shell.test.sh`

## 成品定义
填写区注释里「改动标记」一段替换为下面的原文（从「改动标记：」到「…缺 data-note。」整段，缩进照原文件）：

```text
   改动标记：外壳按下面的声明在框里画标记、在左栏列出改动，标记不属于正式页面。
     标的是这次需求相对现在产品的改动（紫色）：给改了的元素加属性
       data-chg="add"：新增；data-chg="mod"：修改，再加 data-was="现在产品里原来的样子"，如 data-was="按钮文字是「提交」"；
       data-chg="del"：删除，在原来的位置放一个空元素 <div data-chg="del" data-note="打印按钮"></div>，外壳把它画成占位条。
     每个带 data-chg 的元素都要加 data-note="一句描述"，左栏改动列表显示这句话。
     终端页面写在 <span> 上，如 <span data-chg="mod" data-was="原来写「导出中」" data-note="进度提示改字">…</span>。
     整页都是新加的页面：在页面上写 isNew: true，页面里不写 data-chg。
     填写有误（框里显示「原型填写有误」）：data-chg 的值不是 add、mod、del；
       mod 缺 data-was；带 data-chg 的元素缺 data-note。
```

## 函数清单
### plugins/bb-spec-workflow/templates/ui-preview-shell.html
| 函数 / 位置 | 职责 |
|---|---|
| 外壳样式 `.chg-group`、`.swatch`、`.swatch.round`、`.chg-badge.round` | 删掉 |
| `MARK_CSS` | 只保留 `data-chg` 的描边、占位条、`::before`、标记关着时隐藏规则；删掉 `data-round`、`.mk-round` 相关规则 |
| `MARK_BRIDGE` 里的 `read` | 只读 `data-chg`/`data-was`/`data-note`；查询选择器只找 `[data-chg]` |
| `MARK_BRIDGE` 里建角标、闪烁、回报 `changes` | 去掉 `round` 分支和 `ROUND_NAMES`；回报只带 `id`、`kind`、`note` |
| `hasMarks`、`frameDoc` 的缩放描边覆盖 | 只认 `data-chg` |
| `changeEntry` | 去掉 `ROUND_KIND_NAME` 和 round 样式 |
| `changeNodes` | 直接列出条目（含标记关着时删除条目下的小字），删掉 `groupHead` |
| `groupHead` | 删掉 |

## 协作关系
框里 `MARK_BRIDGE` 读声明 → `postMessage` 回报 `changes` → 外壳 `renderChangeList` → `changeNodes` → `changeEntry`。

## 验证方式
- 测试入口：`bash tests/ui-preview-shell.test.sh`（假 DOM + node vm 运行外壳）
- 测试输入：填写区页面只带 `data-chg` 的新增、修改、删除各一处；另一页同时带 `data-round="mod" data-prev="…"` 的元素
- 预期结果：
- [ ] 外壳文件和框里注入的样式、脚本里没有 `data-round`、`data-prev`、`#0D9488`、`本轮`、`上一版`、`chg-group`、`swatch`
- [ ] 带 `data-round` 的元素不画标记、不进改动列表、不触发「原型填写有误」
- [ ] 有新增、修改、删除时左栏「本次改动 3 处」下直接 3 条，没有「相对现在的产品」「这一轮按意见改的」小标题
- [ ] 并排时按方案分段，每段直接列
- [ ] 填写区注释与成品定义一致
- [ ] 其余已有用例（紫色样式、悬停提示、开关、定位、整页新增、终端页、并排）全部仍通过
