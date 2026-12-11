---
name: 02-shell-example
description: 外壳模板示例原型只含有改动的状态和整页新加的页面，填写区说明写明只放有改动的页面和状态
---
# 外壳模板示例只放有改动的页面和状态

## 目标

`ui-preview-shell.html` 填写区里的示例原型守新规则：画出来的每个状态都至少有一处改动标记，或者所在页面是整页新加的；填写区说明写明 `pages`、`states` 只放和现在产品不一样的。原型子代理照这个示例学，不会再画没改动的状态。

## 业务规则（来源：PRD 01-changed-only）

- C8：示例原型里每个画出的状态都至少有一个 `data-chg`，或者所在页面写了 `isNew: true`；示例里没有整页都没改动的页面。要有测试检查这一点。
- 背景：原示例里「订单详情」整页没改动，订单列表的空数据、加载中、出错三个状态也没改动（导出按钮只在正常状态出现），终端页三步也没改动，都画了出来，子代理照着学。
- 不改外壳的界面和代码：只改 `PROTOTYPE-START` 到 `PROTOTYPE-END` 之间的填写区（说明注释和示例数据）。外壳里「这个状态没有改动」的提示在多方案时仍要用，留着。
- 示例的页面数、每页状态数和顺序保持 `[3, [4, 3, 3]]`，标题、方案、页面名、状态名都不变，`data-go` 跳转（列表行进入详情、详情返回列表、出错重试）保留：已有的外壳测试按这些位置点按钮，不应改动。

## 涉及文件

- `plugins/bb-spec-workflow/templates/ui-preview-shell.html`（修改：只改填写区）
- `tests/ui-preview-shell.test.sh`（修改：加一个测试组）

## 成品定义

以下是填写区成品，原样落盘。

### A. 填写区说明：`pages` 和 `states` 两行

把 `   pages：要设计的页面，每页一项。` 替换为：

```
   pages：要设计的页面，每页一项。只放和现在产品不一样的页面，所有状态都和现在一样的页面不放。
```

把 `     states：这页的状态或步骤，每项有 id、name、html（框里的内容）。` 替换为：

```
     states：这页的状态或步骤，每项有 id、name、html（框里的内容）。
       只放和现在产品不一样的状态，每个状态至少有一处 data-chg；整页新加的页面放它自己的各种状态。
```

### B. 示例数据

`listHead` 一行替换为：

```js
const exportBtn = {
  normal: '<button data-chg="add" data-note="导出按钮">导出</button>',
  empty: '<button disabled data-chg="add" data-note="导出按钮（没有订单时不能点）">导出</button>',
  loading: '<button disabled data-chg="add" data-note="导出按钮（加载中不能点）">导出</button>',
  error: '<button disabled data-chg="add" data-note="导出按钮（加载失败时不能点）">导出</button>',
};
const listHead = (state) => `<header><h1>订单</h1>${exportBtn[state]}</header>`;
```

订单列表四个状态里的调用依次改成 `listHead('normal')`、`listHead('empty')`、`listHead('loading')`、`listHead('error')`（原来是 `listHead(true)` 和三处 `listHead(false)`），其余 html 不变。

「订单详情」页对象在 `name: '订单详情',` 之后加一行 `isNew: true,`；「终端界面（举例）」页对象在 `name: '终端界面（举例）',` 之后加一行 `isNew: true,`。两页其余内容不变。

## 函数清单

只改示例数据和说明注释，没有外壳函数改动。

### tests/ui-preview-shell.test.sh

| 函数名 | 职责 |
|---|---|
| `group('示例数据：每个状态都有改动或属于整页新增', …)` | 加载默认示例，检查 C8，并检查填写区说明含 A 的两句 |

## 协作关系

测试用文件里已有的 `load()`（不带参数即加载模板默认示例）和 `a.run(code)`（在外壳页面里执行表达式取值）、`HTML.slice(HTML.indexOf(START), HTML.indexOf(END))`（取填写区原文）。

## 验证方式

- 测试入口：`bash tests/ui-preview-shell.test.sh`
- 测试输入：模板 `plugins/bb-spec-workflow/templates/ui-preview-shell.html` 的默认示例
- 预期结果：
  - 新测试组：对 `PROTOTYPE.pages` 每页，`isNew` 为真，或该页每个状态的 `html`（字符串，或对象里每个方案的值）都含 `data-chg`；结果为真。
  - 新测试组：填写区原文含 `只放和现在产品不一样的页面，所有状态都和现在一样的页面不放。` 和 `只放和现在产品不一样的状态，每个状态至少有一处 data-chg；整页新加的页面放它自己的各种状态。`
  - 新测试组：示例页面里 `isNew` 为真的页面 id 是 `['detail', 'cli']`。
  - 原有全部测试组照常通过，包括「默认数据：初始画面」的按钮数 `[2, 3, 4]` 和示例结构 `[3, [4, 3, 3], true]`。
- [ ] `bash tests/ui-preview-shell.test.sh` 全部通过
