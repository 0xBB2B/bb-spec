---
name: readme
description: 五份 README 把"代码改了只重考受影响的"改成答案变了才重考
---
# 五份 README 同步
## 目标
五种语言的 README 都说明：代码改了先核对答案，答案变了才重考；全部通过后不补新题。
## 业务规则（来源：PRD）
来自 02-messages：五份 README 里说到"代码改了只重考受影响的"的地方，都改成答案变了才重考。五份 README 的章节结构和内容要保持一致，同一次改动里一起改。
## 涉及文件
- `README.md`、`README.en.md`、`README.zh-TW.md`、`README.ja.md`、`README.ko.md` 修改
- `tests/quiz-docs.test.sh` 修改（测试）
## 成品定义
每份只换一处，下面是"原文 → 换成"：
```text
README.md
  代码改了只重考受影响的
  → 代码改了先核对原来的答案,答案变了才重考;全部通过后不补新题
README.zh-TW.md
  程式碼改了只重考受影響的
  → 程式碼改了先核對原來的答案,答案變了才重考;全部通過後不補新題
README.en.md
  when code changes, only the affected points are asked again
  → when code changes, the original answers are checked first and only points whose answer changed are asked again; once all have passed, no new questions are added
README.ja.md
  コードが変わったら影響を受けた分だけ再出題
  → コードが変わったら元の答えをまず確認し、答えが変わったものだけ再出題。すべて合格した後は新しい問題を追加しない
README.ko.md
  코드가 바뀌면 영향받은 것만 다시 출제
  → 코드가 바뀌면 기존 정답을 먼저 확인하고 정답이 바뀐 것만 다시 출제. 모두 통과한 뒤에는 새 문제를 추가하지 않음
```
## 函数清单
无函数。
## 协作关系
无。
## 验证方式
- 测试入口：`bash tests/quiz-docs.test.sh`、`bash tests/readme-structure.test.sh`
- 测试输入：五份 README
- 预期结果：
  - [ ] 每份都含上面对应语言的新句子
  - [ ] 每份都没有对应语言的旧句子
  - [ ] README 结构检查通过
