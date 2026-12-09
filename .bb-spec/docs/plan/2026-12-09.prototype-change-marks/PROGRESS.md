# 执行进度
| 序号 | Plan | 状态 | 完成时间 |
|---|---|---|---|
| 01 | 01-shell-change-marks | done | 2026-12-09 |
| 02 | 02-shell-side-by-side | done | 2026-12-09 |
| 03 | 03-designer-rules | done | 2026-12-09 |
## 当前
全部 plan 完成，进入收尾。
## 阻塞
（无）

## 用户决定不补的测试缺口
- 01：角标位置、悬停提示方向、闪 3 次和减少动态效果、新增类角标无提示——模拟页面没有排版引擎，用户 2026-12-09 选"不补"，收尾时浏览器对比人眼核对
## 重试与自修（每次记一条）
- 01-shell-change-marks 自修第 1 轮：标记关着时闪烁色块被一起隐藏；「标记关着」提示应跟在每条删除条目下；不带值或大写的 data-chg 被当成没有声明 → 结果：补 Red 用例后修复，复查通过
- 02-shell-side-by-side 自修第 1 轮：滚动位置被回报覆盖成 0、角标离顶判断没乘放大倍数、并排时隐藏框多余加载、多余 try/catch、resize 每次重画、scrollTo 未指定 instant；补开关顺序/竖线、并排开关通知各格、短页面同步测试 → 结果：修复 5 处；try/catch 经审查认可保留，复查通过
- 03-designer-rules 同根因：出原型改号后 tests/ui-preview-rules.test.sh 仍取第 8 步，9 条失败 → 结果：已改 ui-preview-rules、section-fence-guard 两个测试的步骤号，全过
## 无关发现（发现一条记一条）
（无）
