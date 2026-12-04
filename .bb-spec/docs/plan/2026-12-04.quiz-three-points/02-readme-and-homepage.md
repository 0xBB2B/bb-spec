---
name: 02-readme-and-homepage
description: 五份 README 和介绍主页里 /quiz 的说明改成每个分支只挑 3 个核心点出题
---
# README 与主页：/quiz 只考 3 个核心点

## 目标
五份 README 和介绍主页（`site/`）对 `/quiz` 的说明和新行为一致：每个分支挑 3 个最重要的核心点出题（功能点、算法点、分支判断点各一道），PR 描述示例写"通过（3/3）"，全文没有"每轮最多 10 题""分批考完"这类说法。

## 业务规则（来源：PRD OVERVIEW、02-intro-and-summary）
- 每个分支只挑 3 个核心点出题，功能点、算法点、分支判断点各一个，挑做错了损失最大的；挑中的都答对就算通过，没挑中的不考。
- PR 描述行"推送前理解检查：通过（X/Y）"里 Y 是挑中的核心点个数，最多 3。
- 项目约束：五份 README 章节结构和内容保持一致，同一次改动里一起改。
- 主页的静态 HTML（`site/index.html`）和脚本里的中文文案（`site/app.js` 的 zh `quiz`）必须逐字相同；`tests/homepage.test.sh` 里 `/quiz` 说明已有的断言短语必须保留。

## 涉及文件
- 修改 `README.md`、`README.zh-TW.md`、`README.en.md`、`README.ja.md`、`README.ko.md`
- 修改 `site/index.html`、`site/app.js`

## 成品定义
每处写"原文 → 新文"，原文是文件里现在的一段文字，原样替换，新文一字不改。README 用半角标点的地方保持半角。

### README.md
- 第 104 行 `可以多跑几次分批考完` → `每个分支只挑 3 个最重要的核心点出题,功能点、算法点、分支判断点各一道`
- 第 194 行整行 → `  - 每个分支从改动里挑 3 个最重要的核心点存成题目清单,功能点、算法点、分支判断点各一个,挑做错了损失最大的;3 题都答对就算通过;代码改了只重考受影响的`
- 第 208 行 `通过(10/25)` → `通过(3/3)`

### README.zh-TW.md
- 第 104 行 `可以多跑幾次分批考完` → `每個分支只挑 3 個最重要的核心點出題,功能點、演算法點、分支判斷點各一道`
- 第 194 行整行 → `  - 每個分支從改動裡挑 3 個最重要的核心點存成題目清單,功能點、演算法點、分支判斷點各一個,挑做錯了損失最大的;3 題都答對就算通過;程式碼改了只重考受影響的`
- 第 208 行 `通過(10/25)` → `通過(3/3)`

先在 README.zh-TW.md 里 `grep -n "算法點\|演算法點"` 看已有写法：已有"算法點"就把上面两处"演算法點"换成"算法點"，与全文一致。

### README.en.md
- 第 104 行 `can be run several times to cover everything in batches` → `each branch gets 3 questions on its most important points, one feature point, one algorithm point and one branch point`
- 第 195 行整行 → `  - Each branch picks its 3 most important key points into the question list, one per type (feature, algorithm, branch), choosing the ones that would hurt most if wrong; answering all 3 correctly passes; when code changes, only the affected points are asked again`
- 第 209 行 `passed (10/25)` → `passed (3/3)`

### README.ja.md
- 第 104 行 `何度かに分けて出題できる` → `各ブランチで最も重要な重要点を 3 つだけ選んで出題(機能・アルゴリズム・分岐判断から 1 つずつ)`
- 第 195 行整行 → `  - 各ブランチで最も重要な重要点を 3 つ選んで問題リストに保存(機能・アルゴリズム・分岐判断から 1 つずつ、間違えたときの損失が最も大きいもの)。3 問すべて正解で合格。コードが変わったら影響を受けた分だけ再出題`
- 第 209 行 `合格(10/25)` → `合格(3/3)`

### README.ko.md
- 第 104 行 `여러 번 나눠서 풀 수 있습니다` → `브랜치마다 가장 중요한 핵심 포인트 3개만 골라 출제합니다(기능·알고리즘·분기 판단에서 하나씩)`
- 第 195 行整行 → `  - 브랜치마다 가장 중요한 핵심 포인트 3개를 골라 문제 목록으로 저장(기능·알고리즘·분기 판단에서 하나씩, 틀렸을 때 손실이 가장 큰 것). 3문제를 모두 맞히면 통과. 코드가 바뀌면 영향받은 것만 다시 출제`
- 第 209 行 `통과(10/25)` → `통과(3/3)`

### site/index.html 与 site/app.js（zh）
两处 `quiz` 文案里的 `可以多跑几次分批考完。` → `每个分支只挑 3 个最重要的核心点出题，功能点、算法点、分支判断点各一道。`

### site/app.js（en）
`quiz` 文案里的 `run it several times to cover everything in batches.` → `each branch gets 3 questions on its most important points, one per type.`

## 函数清单
本 plan 只改文案，没有新函数。

| 文件 | 改动 |
|---|---|
| 五份 README | 按上面替换 3 处 |
| `site/index.html`、`site/app.js` | 按上面替换 quiz 文案 |

## 协作关系
`tests/homepage.test.sh` 校验主页静态 HTML 与脚本文案一致、`/quiz` 说明含固定短语；README 无自动测试，靠 grep 核对。

## 验证方式
- 测试入口：`bash tests/homepage.test.sh`；`grep` 命令
- 测试输入：仓库里的五份 README 和 `site/` 文件
- 预期结果：主页测试最后一行失败数为 0、退出码 0；下面 grep 都无结果
- [ ] `bash tests/homepage.test.sh` 退出码 0
- [ ] `grep -n "10/25\|分批考完\|分批考完\|in batches\|最多 10 题\|最多 10 題\|up to 10 questions\|最大 10 問\|최대 10문제\|나눠서 풀\|何度かに分けて" README*.md site/index.html site/app.js` 无结果
- [ ] 五份 README 都有 `(3/3)` 或 `(3/3)` 示例
