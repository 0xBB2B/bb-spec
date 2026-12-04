# push-quiz 实施计划
## 阶段 1：基础
- [01-quiz-changes-script](01-quiz-changes-script.md) — 新增 quiz-changes.sh：按文件内容比对本分支改动文件和上次记录的指纹
## 阶段 2：规程
- [02-quiz-skill](02-quiz-skill.md) — 新增 /quiz skill 规程与题目清单格式 [依赖: 01-quiz-changes-script]
- [03-git-push-gate](03-git-push-gate.md) — /git-push 新增 4.4 推送前理解检查、修复后只重考受影响的、PR 描述与合并清理 [依赖: 02-quiz-skill]
## 阶段 3：文档
- [04-docs-registration](04-docs-registration.md) — 五份 README、插件描述登记 /quiz [依赖: 02-quiz-skill]
