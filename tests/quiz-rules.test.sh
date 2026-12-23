#!/usr/bin/env bash
# quiz skill 规则校验：frontmatter、references 结构、体积上限和出题、答题、推送闸门的固定短语
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
QUIZ_DIR="$ROOT/plugins/bb-spec-workflow/skills/quiz"
SKILL="$QUIZ_DIR/SKILL.md"
PASS=0
FAIL=0
source "$(dirname "$0")/lib/md.sh"

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local text="$1"
  local rc=0
  grep -rqF -- "$text" "$QUIZ_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) pass ;;
    1) fail "quiz skill 缺少：${text}" ;;
    *) fail "读不到 ${QUIZ_DIR}" ;;
  esac
}

has_in() {
  local file="$1"
  local text="$2"
  local rc=0
  grep -qF -- "$text" "$file" 2>/dev/null || rc=$?
  case "$rc" in
    0) pass ;;
    1) fail "${file##*/} 缺少：${text}" ;;
    *) fail "读不到 ${file}" ;;
  esac
}

lacks() {
  local text="$1"
  local rc=0
  grep -rqF -- "$text" "$QUIZ_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "quiz skill 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${QUIZ_DIR}" ;;
  esac
}

echo "[SKILL.md frontmatter]"
if [[ ! -f "$SKILL" ]]; then
  fail "读不到 ${SKILL}"
else
  if [[ "$(head -n 1 "$SKILL")" == "---" ]]; then pass; else fail "SKILL.md 第一行应为 ---"; fi
  FM="$(awk 'NR==1&&$0=="---"{f=1;next} f&&$0=="---"{exit} f{print}' "$SKILL")"
  if grep -qx 'name: quiz' <<<"$FM"; then pass; else fail "frontmatter 应含 name: quiz"; fi
  if grep -q '^description:[[:space:]]*[^[:space:]]' <<<"$FM"; then pass; else fail "frontmatter 应含非空 description"; fi
fi

echo "[references 结构]"
REFS=()
if [[ -d "$QUIZ_DIR/references" ]]; then
  for f in "$QUIZ_DIR"/references/*.md; do [[ -e "$f" ]] && REFS+=("$f"); done
fi
if [[ ${#REFS[@]} -ge 1 ]]; then pass; else fail "references/ 下应至少有一个 .md"; fi
for f in ${REFS[@]+"${REFS[@]}"}; do
  if [[ "$(head -n 1 "$f")" == '> 用在 /quiz'* ]]; then pass; else fail "$(basename "$f") 第一行应以「> 用在 /quiz」开头"; fi
done
if [[ -f "$SKILL" ]]; then
  while IFS= read -r p; do
    if [[ -f "$QUIZ_DIR/$p" ]]; then pass; else fail "SKILL.md 引用的 ${p} 不存在"; fi
  done < <(grep -oE 'references/[A-Za-z0-9._-]+\.md' "$SKILL" | sort -u)
fi

echo "[SKILL.md 体积]"
if [[ -f "$SKILL" ]] && [[ "$(wc -c <"$SKILL")" -le 12000 ]]; then pass; else fail "SKILL.md 应存在且不超过 12000 字节"; fi

echo "[出题范围与标准答案]"
for t in '不读 plan' \
  '函数名、文件名、文案措辞、配置值、文档改动都不算核心点' \
  '标准答案以本分支当前的代码为准'; do
  has "$t"
done

echo "[题目清单与出题顺序]"
for t in '按文件内容比较，不按 commit 号比较' \
  '先出状态是"没答对"的核心点'; do
  has "$t"
done

echo "[选项与答案保密]"
for t in '每题随意挑，不要有能看出来的规律' \
  '不用 Bash 或任何会显示在屏幕上的命令来决定位置' \
  '弹窗里不标推荐项' \
  '用户交卷前，Claude 输出的任何内容里都不出现这几道题的答案'; do
  has "$t"
done

echo "[答错后的选择]"
for t in '我理解错了，现在明白了' '这不是我要的' '同一个核心点最多换 2 次题'; do
  has "$t"
done

echo "[被 /git-push 调用时的弹窗]"
for t in '去修' '撤回，接受现在的做法' '这一步不给「本次跳过」' '开始答题' '本次跳过'; do
  has "$t"
done

echo "[PR 描述行与结论行]"
for t in '推送前理解检查：通过（X/Y）' '推送前理解检查：已跳过' '推送前理解检查：没有可出的题' \
  '撤回偏差 N 处：' '理解检查结论：放行' '理解检查结论：停下'; do
  has "$t"
done

echo "[流程细节与缓存写入顺序]"
for t in '用户每选一次「撤回，接受现在的做法」，就立刻把这个核心点记为"通过"' \
  '还有几处偏差没处理' \
  '先写清单、后写指纹' \
  '先写回 `list.json`，再对每个相关仓库带 `--write`' \
  '任何一个退出码不是 0' \
  '：没跑成' \
  '这两个弹窗里用户选「其他」' \
  '多仓库工作区对每个代码仓库各跑一次 `branch-prds.sh <这个仓库的基线> <仓库目录>`'; do
  has "$t"
done

echo "[状态、偏差去向、标题与重考]"
for t in '没考、通过、没答对（换了 2 次题还是答错）、偏差' \
  '代码没按 PRD 做 → `/revise`' \
  '相关的 PRD 已经合并 → `/prd` 新开一份需求' \
  '本分支没有 PRD → `/revise`' \
  '单独运行时写「理解检查」' \
  '被 `/git-push` 调用时写「推送前理解检查」' \
  '其余情况 → 输出开头说明，然后弹题目弹窗。' \
  '有 `withdrawn` 为 `true` 且状态为"通过"的核心点时' \
  '写入前确认 `<cache_dir>/.gitignore` 存在且内容是单行 `*`' \
  '代码出处写成 `仓库名/文件:行号`' \
  '一个都没有时出题材料写"没有 PRD"' \
  '出题材料（只在这次新生成题目清单时写）'; do
  has "$t"
done

echo "[核心点三类与出处]"
for t in '功能点：PRD 里每条 P0 用户故事算一个' \
  '算法点：代码改动里每段新增或改过的计算、排序、匹配、判定规则算一个' \
  '分支判断点：代码改动里每个新增的分支判断' \
  '每个标准答案至少附一处出处'; do
  has "$t"
done

echo "[清单更新]"
for t in '不重新数核心点，只按代码改动更新' \
  '对应的代码已经删掉、场景已经不存在的核心点，从清单里去掉'; do
  has "$t"
done

echo "[基线、worktree 选择与开始答题]"
for t in '成功就用 `main`，不成功用 `master`' \
  '问「现在开始答题吗？」'; do
  has "$t"
done

echo "[选分支]"
for t in '**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）' \
  '都算处理过；已删掉的分支不算。' \
  '被 `/git-push` 调用（带 `--push`）→ 就地考' \
  '用户点名了分支 → 考它；本地没有就说明原因后结束。' \
  '处理过多个分支时考最后一个' \
  '原因写"当前窗口没有处理过的分支，可以说出要考的分支名"' \
  '不得把别的分支列成候选、不得在输出里提到，不得用 AskUserQuestion 问考哪个分支' \
  '到它的目录里考，后面所有命令都在那里执行' \
  '没有 worktree、当前目录又不在这个分支上时：说明原因，提示先切到这个分支或给它开 worktree，然后结束。' \
  '| `/quiz <分支名>` | 单独运行，考点名的分支 |'; do
  has "$t"
done
lacks '当前在主分支上，没有找到进行中的分支'
lacks 'git rev-list --count <基线>..<分支>'
lacks '有多棵 → 用 AskUserQuestion 列出来让用户选'
lacks 'git switch <分支>'

echo "[弹题格式与判分]"
for t in '问题第一行是「第 N/M 题 · <核心点名字>」' \
  '3～4 个选项' \
  '「✓ 第 N 题答对 · <核心点名字>」' \
  '第 N/M 题（第 K 次换题）' \
  '已记下偏差 <K>：<核心点名字>（第 N 题）' \
  '用户在「其他」里自己写答案：意思和标准答案一致，算答对' \
  '"是哪种情况"弹窗里用户选「其他」：按内容归到两种情况之一；归不了的，只把归不了的那几问再弹一次' \
  '这份 PRD 是本分支新增、还没合并的 → `/revise`'; do
  has "$t"
done

echo "[偏差条目四行]"
ASKING="$QUIZ_DIR/references/asking.md"
DEV="$(awk '/\*\*偏差条目\*\*/{f=1;print;next} f&&/^  - /{print;next} f{exit}' "$ASKING" 2>/dev/null || true)"
for t in '现在的做法：' 'PRD 的写法：' '偏差在哪：' '去向：'; do
  if grep -qF -- "$t" <<<"$DEV"; then pass; else fail "asking.md「偏差条目」缺少：${t}"; fi
done

echo "[停下时的交回行]"
if [[ -f "$SKILL" ]]; then
  if grep -qF -- '结论是停下时只写一行 `理解检查结论：停下`，不写 PR 描述行' "$SKILL"; then pass; else fail "SKILL.md 缺少：结论是停下时只写一行 \`理解检查结论：停下\`，不写 PR 描述行"; fi
  if grep -qF -- '或者把第二行换成' "$SKILL"; then fail "SKILL.md 不应含：或者把第二行换成"; else pass; fi
else
  fail "读不到 ${SKILL}"
fi

echo "[汇总最后几行的写法]"
for pair in "$ASKING|放行时写 PR 描述行和结论行，停下时只写结论行|has" \
  "$ASKING|汇总最后两行按 SKILL.md 第 5 步写 PR 描述行和结论行|lacks" \
  "$SKILL|两行中间多一行撤回偏差|has" \
  "$SKILL|最后两行固定是|lacks"; do
  IFS='|' read -r file text mode <<<"$pair"
  rc=0
  grep -qF -- "$text" "$file" 2>/dev/null || rc=$?
  case "$mode:$rc" in
    has:0|lacks:1) pass ;;
    has:1) fail "$(basename "$file") 缺少：${text}" ;;
    lacks:0) fail "$(basename "$file") 不应含：${text}" ;;
    *) fail "读不到 ${file}" ;;
  esac
done

echo "[只挑 3 个核心点]"
for t in '每个分支只挑 3 个出题，每类挑做错了用户损失最大的那个' \
  '这个分支挑中的核心点（最多 3 个）的记录' \
  '题目清单里状态是"没答对"和"没考"的核心点每轮全部出完，最多 3 题' \
  '一轮出 2 题以上时，正确选项不能都在同一个位置' \
  '空出的名额从剩下没挑中的核心点里挑最重要的补上，不限类别' \
  '全部核心点不到 3 个时全部挑中' \
  '`core_points` 只存挑中的核心点，最多 3 个' \
  '超过 3 个（旧版本生成的）时，按第一次运行第 4 步的挑选规则从清单里的核心点中留 3 个' \
  '优先挑和去掉的那个同一类的核心点' \
  '只在清单不到 3 个核心点时做' \
  '"为什么挑它"只写这处关系到谁、影响多大，不写系统怎么做、哪种做法对或错' \
  '（补<类别>的空位）' \
  '这个分支一共只有 <N> 个核心点，不到 3 个，<N> 个都出题。' \
  '"题目清单沿用之前的。"' \
  '"挑中的 <Y> 个核心点都已通过。"' \
  '挑中的 N 个核心点都已通过：' \
  '被 `/git-push` 调用时，最后写"接着做下一步：分支规范自查。"'; do
  has "$t"
done
for t in '每轮最多 10 题' '连续 10 题' '可多次运行分批考完' '没考到的核心点不用这次考完' \
  'Y 是核心点总数' '再运行一次 /quiz，接着考剩下的' '想接着考剩下的'; do
  lacks "$t"
done

echo "[进度行与补挑]"
for t in '**进度行**：题目清单里挑中的核心点都是"通过"时写"挑中的 <Y> 个核心点都已通过。"；否则写"挑中的 <Y> 个核心点里已通过 <X> 个。"' \
  '标准答案的出处，写进度行，建议先读这几处出处。' \
  '两部分都列出，写进度行。' \
  '算出这次退回"没考"、补挑或补进、去掉的核心点' \
  '按第一次运行第 1 步重新收集材料'; do
  has "$t"
done
lacks '、新补进、去掉的核心点'
lacks '读本分支现在的改动（`git diff <基线>...HEAD`）'
lacks '再写"挑中的 <Y> 个核心点都已通过。"。'

echo "[开头说明与原文]"
for t in '从这个分支的改动里数出 <N> 个核心点（功能点 <a> 个、算法点 <b> 个、分支判断点 <c> 个）' \
  '"题目清单是这次新生成的。"' \
  '不写"为什么挑它"。' \
  '选择题，这一轮的题放在同一个弹窗里，选完一起交卷，全部答对才算通过。交卷后一次列出每道题的对错和标准答案：答对的附出处，答错的讲清为什么错。答错的题再选是理解错了（换一道题再答，同一个核心点最多换 2 次），还是这不是你要的（记下偏差）。' \
  '这一轮 M 题，全部答对后接着推送' \
  '之前考过 1 轮：2026-12-04 单独运行，出了 3 题。' \
  '"没考"的按功能点、算法点、分支判断点的顺序取' \
  '核心点是从这个分支的改动里数出来的考点。每个分支只挑 3 个出题：功能点、算法点、分支判断点各 1 个，挑的是做错了你损失最大的那个。' \
  '这一轮出 <M> 题' \
  '最后一轮之后代码有没有改动'; do
  has "$t"
done

echo "[PR 描述行只由第 5 步写]"
has '选「本次跳过」→ 输出"已跳过推送前理解检查。"，往 `rounds` 追加一条 `mode` 为 `skipped`、`asked` 和 `correct` 为 0 的记录。结论放行。'
lacks '以及"PR 描述里会写：推送前理解检查：没有可出的题"'
lacks '最后一轮之后代码没有改动，以及 PR 描述行'
lacks '输出"已跳过推送前理解检查。PR 描述里会写'
lacks 'PR 描述行按题目清单现在的状态写'

echo "[一次问完]"
for t in '这一轮的题放进同一个 AskUserQuestion，每道题占一个问题，页签短标题写「第 N 题」' \
  '同一个换题弹窗里的几道新题也一样' \
  '弹窗前把这几道题的题干都追加进各自核心点的 `asked_questions`' \
  '用户交卷后一起判' \
  '先输出「交卷结果：<M> 题答对 <A> 题」' \
  '「✗ 第 N 题答错 · <核心点名字>」' \
  '用一个 AskUserQuestion 问，每道答错的题占一个问题' \
  '记下偏差；这一轮结束后本分支不能推送' \
  '然后把要换的新题放进同一个弹窗一起出' \
  '换题弹窗交卷后，照「判题」一起判、一起处理' \
  '这次交卷的其他题照常处理，都处理完出汇总' \
  '已记下偏差 <K>：<核心点名字>（第 N 题）。这一轮结束后一起给出处理去向。' \
  '每次交卷判完，立刻把这几道题的核心点新状态一起写回 `list.json`' \
  '这一轮的题放在一个弹窗里一次问完' \
  '先给每道选「这不是我要的」的题写偏差行' \
  '再给每道选「我理解错了，现在明白了」的题写一行' \
  '沿用原题号' \
  '<核心点名字>已经换过 2 次题，3 次都没答对，这个核心点记为没答对。' \
  '不再为它弹"是哪种情况"' \
  '「✓ 第 N 题答对 · <核心点名字>」，下面两行「标准答案：<…>」「出处：<文件:行号>」' \
  '题目行在"答对""答错"后面加「（第 K 次换题）」'; do
  has "$t"
done
for t in '每个 AskUserQuestion 只放一道题' '一次一题' '一次一道' '然后弹下一题' '接着答剩下的' '接着出下一题' '直接出下一题' '每答完一题' '直接弹第 1 题'; do
  lacks "$t"
done

echo "[答错讲解]"
for t in '下面两行「你选的：<选项简称——说明>」「标准答案：<…>」，然后空一行写讲解' \
  'commit 正文也没写原因 → 写"本分支没有写明原因，依据只有代码。"' \
  '「- <标准答案的做法>（现在的做法）：<用这些数字推出的结果>」' \
  '「- <用户选的做法>（你选的做法）：<用同样的数字推出的结果>」' \
  '不得自己编理由。' \
  '这样做的原因是：' \
  '代码做法（<文件:行号>）：<一句白话说明代码怎么做>' \
  '「这里容易和<第 K 题或核心点名字>混在一起：<混在哪、两处为什么用不同做法>」' \
  '没有就不写这一段' \
  '「你选的」写用户写的内容，对比段推演用户写的做法' \
  '「我理解错了，现在明白了」' \
  '「这不是我要的」'; do
  has_in "$ASKING" "$t"
done
lacks '「解析：<一两句>」'
has_in "$QUIZ_DIR/references/question-list.md" '标准答案按代码写，答错讲解的依据段写明 PRD 怎么写的。'
has_in "$QUIZ_DIR/references/question-list.md" '按现在的代码重新写主题目、标准答案和出处。'
dev_row="$(grep -F -- '| `deviation` |' "$QUIZ_DIR/references/question-list.md" || true)"
if grep -qF -- '三种' <<<"$dev_row"; then fail "question-list.md deviation 的 reason 说明不应含：三种"; else pass; fi
dest_block="$(md_section "$ASKING" '- 偏差的去向按下面的情况定' '^## ' | awk '/^ *```/{n++; next} n==1 && NF' )"
dest_n="$(grep -c . <<<"$dest_block" || true)"
zh_n="$(sed -n 's/.*去向的理由，\(.*\)种之一.*/\1/p' <<<"$dev_row")"
case "$zh_n" in 一) zh_v=1 ;; 二|两) zh_v=2 ;; 三) zh_v=3 ;; 四) zh_v=4 ;; 五) zh_v=5 ;; 六) zh_v=6 ;; 七) zh_v=7 ;; 八) zh_v=8 ;; 九) zh_v=9 ;; *) zh_v=0 ;; esac
if [[ "$zh_v" -gt 0 && "$zh_v" -eq "$dest_n" ]]; then pass; else fail "question-list.md deviation 的 reason 写「${zh_n}种之一」，和 asking.md「偏差」去向块的 ${dest_n} 行情况对不上"; fi
done_block="$(md_section "$ASKING" '- 全部列完后：' '^- ' | awk '/^ *```/{n++; next} n==1')"
wrong_ln="$(grep -nF -- '有答错的题（第 2 次换题还答错的除外，见「换题」）' <<<"$done_block" | head -n1 | cut -d: -f1 || true)"
if [[ -z "$wrong_ln" ]]; then fail "asking.md「全部列完后：」块里缺少：有答错的题（第 2 次换题还答错的除外，见「换题」）"
elif sed -n "$((wrong_ln + 1)),\$p" <<<"$done_block" | grep -m1 -F -- '→' | grep -qF -- 'AskUserQuestion'; then pass
else fail "asking.md「全部列完后：」块里，「有答错的题」分支后面没有引出 AskUserQuestion"; fi
for t in '标准答案按现在的代码写：PRD 写的是<…>，代码做的是<…>。' \
  '有 PRD → 引 PRD 约束或决策记录的原句' \
  '没有 PRD → 引 commit 正文的原句' \
  '全部列完后：' \
  '用题里的<数字或输入>算一下：' \
  '照常列出答错的反馈'; do
  has_in "$ASKING" "$t"
done
for t in 'explanation' '解析里写明 PRD 怎么写的' '标准答案、解析和出处' \
  '「出处：<文件:行号>」「解析」'; do
  lacks "$t"
done
first_line() { grep -nF -- "$1" "$ASKING" 2>/dev/null | head -n 1 | cut -d: -f1 || true; }
L_WRONG="$(first_line '  - 答错：')"
L_BASIS="$(first_line '1. 依据：')"
L_CMP="$(first_line '2. 对比：')"
L_CODE="$(first_line '3. 代码做法：')"
L_CONF="$(first_line '4. 容易混淆：')"
L_DONE="$(first_line '全部列完后：')"
if [[ -n "$L_BASIS" && -n "$L_CMP" && -n "$L_CODE" && -n "$L_CONF" && "$L_BASIS" -lt "$L_CMP" && "$L_CMP" -lt "$L_CODE" && "$L_CODE" -lt "$L_CONF" ]]; then pass; else fail "asking.md 讲解段顺序应为 依据 < 对比 < 代码做法 < 容易混淆（行号：${L_BASIS:-无} ${L_CMP:-无} ${L_CODE:-无} ${L_CONF:-无}）"; fi
if [[ -n "$L_WRONG" && -n "$L_BASIS" && "$L_WRONG" -lt "$L_BASIS" ]]; then pass; else fail "asking.md 应先写「  - 答错：」这一条再写「1. 依据：」（行号：${L_WRONG:-无} ${L_BASIS:-无}）"; fi
WRONG_ITEM="$(awk '/^  - 答错：/{f=1; print; next} f && /^  - /{exit} f{print}' "$ASKING" 2>/dev/null || true)"
if [[ -z "$WRONG_ITEM" ]]; then fail "asking.md 抽不到「  - 答错：」这一条"
elif grep -qF -- '出处：' <<<"$WRONG_ITEM"; then fail "asking.md 答错那一条不应出现「出处：」"
else pass; fi
if [[ -n "$L_CONF" && -n "$L_DONE" && "$L_CONF" -lt "$L_DONE" ]]; then pass; else fail "asking.md 应先讲完「4. 容易混淆：」再到「全部列完后：」（行号：${L_CONF:-无} ${L_DONE:-无}）"; fi

echo "[弹窗前先交代前情]"
if [[ -f "$SKILL" ]]; then
  for t in '## 弹窗前先交代前情' \
    '每次用 AskUserQuestion 之前，先确认紧挨着弹窗的那段输出已经写了这次的前情概要：刚发生了什么、结果是什么、要用户选什么。没写就先补上，再弹窗。' \
    '弹窗的问题文字只写问题本身。'; do
    if grep -qF -- "$t" "$SKILL"; then pass; else fail "SKILL.md 缺少：${t}"; fi
  done
  L_PARAM="$(grep -nxF '## 参数' "$SKILL" | head -n 1 | cut -d: -f1 || true)"
  L_CTX="$(grep -nxF '## 弹窗前先交代前情' "$SKILL" | head -n 1 | cut -d: -f1 || true)"
  L_LOC="$(grep -nF '## 1. 定位现场' "$SKILL" | head -n 1 | cut -d: -f1 || true)"
  if [[ -n "$L_PARAM" && -n "$L_CTX" && -n "$L_LOC" && "$L_PARAM" -lt "$L_CTX" && "$L_CTX" -lt "$L_LOC" ]]; then pass; else fail "「## 弹窗前先交代前情」应在「## 参数」之后、「## 1. 定位现场」之前"; fi
else
  fail "读不到 ${SKILL}"
fi

echo "[通过按这一轮题数算]"
for t in 'X 是这一轮答对的题数（换题后答对也算答对），Y 是这一轮的题数（换题不增加题数）' \
  '这一轮没出题时，按 `rounds` 里最近一条 `asked` 大于 0 的记录写，X 取它的 `correct`，Y 取它的 `asked`' \
  '`correct` 写这一轮答对的题数' \
  '"asked": 3, "correct": 3, "passed_after": 3' \
  '`correct` 这一轮答对几题（换题后答对算答对，换了 2 次题还没答对的、选了「这不是我要的」的不算）' \
  '那条记录没有 `correct`（旧版本留下的）时，X 也取它的 `asked`' \
  '换题不增加这一轮的题数。换的题答对 → 这一题算这一轮答对' \
  'PR 描述行应是下面三种之一：' \
  '这一轮最后一次写回 `list.json` 时（没有要换的题了），在同一次写回里往 `rounds` 追加一条记录'; do
  has "$t"
done
for t in '每轮结束后在 `rounds` 里追加一条记录' '按这一轮结束时题目清单的状态写' '也不增加累计通过数' 'Y 是题目清单里挑中的核心点个数' 'X 是题目清单里状态为"通过"的核心点个数' 'X 是题目清单里状态为通过的核心点个数'; do
  lacks "$t"
done

echo "[偏差立刻写回]"
has '这个核心点记为"偏差"，立刻写回 `list.json`。'

echo "[不含推荐标记与随机数命令]"
lacks 'Recommended'
lacks 'RANDOM'
lacks '连续两题不放在同一个位置'

QL="$QUIZ_DIR/references/question-list.md"
in_text() {
  local label="$1" text="$2" want="$3"
  if grep -qF -- "$want" <<<"$text"; then pass; else fail "${label} 缺少：${want}"; fi
}
line_with() {
  local label="$1" text="$2"
  shift 2
  local want rest="$text"
  for want in "$@"; do rest="$(grep -F -- "$want" <<<"$rest" || true)"; done
  if [[ -n "$rest" ]]; then pass; else fail "${label} 没有同时含这些内容的行：$*"; fi
}

echo "[核对状态字段]"
json="$(awk '/^```json/{f=1;next} f&&/^```/{exit} f' "$QL" 2>/dev/null || true)"
for pair in '.all_passed|顶层布尔 all_passed' \
  '.code_changed|顶层布尔 code_changed'; do
  if jq -e "${pair%%|*} | type == \"boolean\"" >/dev/null 2>&1 <<<"$json"; then pass; else fail "question-list.md 的 JSON 示例缺少：${pair#*|}"; fi
done
if jq -e '.removed == []' >/dev/null 2>&1 <<<"$json"; then pass; else fail "question-list.md 的 JSON 示例顶层应含空数组 removed"; fi
if jq -e '(.core_points | length > 0) and all(.core_points[]; has("change") and .change == null)' >/dev/null 2>&1 <<<"$json"; then pass; else fail "question-list.md 的 JSON 示例里每个核心点应含 change: null"; fi
for field in all_passed code_changed removed change; do
  if grep -qE "^\| \`(core_points\[\]\.)?${field}\` \|" "$QL"; then pass; else fail "question-list.md 字段表缺少 ${field} 的行"; fi
done
rounds_row="$(grep -F -- '| `rounds` |' "$QL" || true)"
line_with 'question-list.md 的 rounds 行' "$rounds_row" 'code_changed' 'false' '`removed` 清空' '`change` 改回 `null`'
change_row="$(grep -E '^\| `(core_points\[\]\.)?change` \|' "$QL" || true)"
line_with 'question-list.md 的 change 行' "$change_row" 'kept' 'answer_changed' 'deviation_changed' 'failed_changed' 'rewritten'
lacks 'answer_kept'
all_row="$(grep -F -- '| `all_passed` |' "$QL" || true)"
line_with 'question-list.md 的 all_passed 行' "$all_row" '写成 `true` 之后不改回 `false`'

echo "[改过的出处先核对答案]"
UPDATE="$(md_section "$QL" '## 之后每次运行')"
line_with 'question-list.md 之后每次运行' "$UPDATE" '仍然成立' '通过'
line_with 'question-list.md 之后每次运行' "$UPDATE" '不成立或拿不准' '没考'
line_with 'question-list.md 之后每次运行' "$UPDATE" '状态是"偏差"或"没答对"' '退回"没考"，不核对答案'
for t in '不核对答案' '答案成不成立只看现在的代码' '清单里没有 `all_passed`（旧版本生成的）时'; do
  in_text 'question-list.md 之后每次运行' "$UPDATE" "$t"
done
skip_n="$({ grep -oF -- '`all_passed` 为 `true` 时跳过这一步' <<<"$UPDATE" || true; } | grep -c . || true)"
if [[ "$skip_n" -eq 2 ]]; then pass; else fail "补挑、补进两步都应写「\`all_passed\` 为 \`true\` 时跳过这一步」，实际 ${skip_n} 处"; fi

echo "[改动说明]"
L_NOTE="$(md_line "$ASKING" '## 改动说明' exact)"
L_PICK="$(md_line "$ASKING" '## 选题' exact)"
if [[ -n "$L_NOTE" && -n "$L_PICK" && "$L_NOTE" -lt "$L_PICK" ]]; then pass; else fail "asking.md「## 改动说明」应在「## 选题」之前（行号：${L_NOTE:-无} ${L_PICK:-无}）"; fi
NOTE="$(md_section "$ASKING" '## 改动说明')"
for t in '文件改过，答案没变（<代码位置>）' \
  '答案变了，要重考' \
  '你上次标过「这不是我要的」，之后出处文件改过，要重考' \
  '上次没答对，之后出处文件改过，要重考' \
  '最后一轮之后代码有改动，没有改到核心点的出处文件。' \
  '最后一轮之后代码没有改动。' \
  '规范自查的修复改到了 <N> 个核心点的出处文件。' \
  '规范自查的修复没有改到核心点的出处文件，不用重考' \
  '题目清单保持剩下的 <K> 个核心点。' \
  '挑中的核心点都已去掉。' \
  '不写代码位置，不写原来或现在的做法'; do
  in_text 'asking.md「改动说明」' "$NOTE" "$t"
done

echo "[指向改动说明与全部去掉的分支]"
for sec in '### 单独运行' '### 推送前门槛' '### 只重考受影响的'; do
  line_with "SKILL.md「${sec}」" "$(md_section "$SKILL" "$sec")" 'references/asking.md' '改动说明'
done
for sec in '### 单独运行' '### 推送前门槛'; do
  in_text "SKILL.md「${sec}」" "$(md_section "$SKILL" "$sec")" '清单里的核心点全被去掉'
done

echo "[去掉、保留与清空撤回记录、标题个数]"
for t in '逐个读现在的代码，取第一条成立的：' '`withdrawn` 改为 `false`' \
  '`core_points` 不为空且状态全是"通过"就写 `true`' \
  '在 `removed` 里追加一条' \
  '`change` 写 `deviation_changed` 或 `failed_changed`' \
  '`change` 是 `null` 时写 `rewritten`，已有值就保留'; do
  in_text 'question-list.md 之后每次运行' "$UPDATE" "$t"
done
line_with 'question-list.md 之后每次运行' "$UPDATE" '仍然成立' '`question`、`answer`、`withdrawn` 不变'
first_in_update() { { grep -nF -- "$1" <<<"$UPDATE" || true; } | head -n 1 | cut -d: -f1; }
L_DROP="$(first_in_update '从清单里去掉')"
L_DEV="$(first_in_update '状态是"偏差"或"没答对"')"
L_PASSED="$(first_in_update '状态是"通过"')"
if [[ -n "$L_DROP" && -n "$L_DEV" && -n "$L_PASSED" && "$L_DROP" -lt "$L_DEV" && "$L_DROP" -lt "$L_PASSED" ]]; then pass; else fail "场景不存在就去掉应排在按状态分流之前（行号：${L_DROP:-无} ${L_DEV:-无} ${L_PASSED:-无}）"; fi
in_text 'asking.md「改动说明」' "$NOTE" '<K> 是剩下的个数'
line_with 'question-list.md 之后每次运行' "$UPDATE" '仍然成立' '`change` 写 `kept`'
line_with 'question-list.md 之后每次运行' "$UPDATE" '不成立或拿不准' '`change` 写 `answer_changed`'

echo "[改动说明按 change 写]"
for t in '还没考，出处文件改过，题目已按现在的代码重写' \
  '最后一轮之后，去掉了 <N> 个核心点：' \
  '答案没变，保持通过：' \
  '已经拿现在的代码核对过原来的标准答案：' \
  '有 <N> 个核心点的出处文件改过：' \
  '多仓库工作区写成 `仓库名/文件:行号`'; do
  in_text 'asking.md「改动说明」' "$NOTE" "$t"
done

echo "[跳过也算一轮、分支顺序与偏差分支]"
has_in "$SKILL" '选「本次跳过」也算一轮'
has_in "$SKILL" '往 `rounds` 追加一条 `mode` 为 `skipped`'
for sec in '### 单独运行' '### 推送前门槛'; do
  body="$(md_section "$SKILL" "$sec")"
  L_GONE="$({ grep -nF -- '清单里的核心点全被去掉' <<<"$body" || true; } | head -n 1 | cut -d: -f1)"
  L_NONE="$({ grep -nF -- '数不出任何核心点' <<<"$body" || true; } | head -n 1 | cut -d: -f1)"
  if [[ -n "$L_GONE" && -n "$L_NONE" && "$L_GONE" -lt "$L_NONE" ]]; then pass; else fail "SKILL.md「${sec}」里核心点全被去掉应排在数不出核心点之前（行号：${L_GONE:-无} ${L_NONE:-无}）"; fi
  in_text "SKILL.md「${sec}」" "$body" '`code_changed` 为 `true` 时再按'
done

echo "[改回 null、只重考按状态选题、去掉的核心点]"
lacks '判题或撤回偏差改了这个核心点的状态时，在同一次写回里改回 `null`'
for t in '`change` 为其他值、状态已经变了的，说明重新答过或撤回过，不列' \
  '一个都没有，`removed` 是空的，`change` 也全是 `null`' \
  '这次没有，但清单里有 `change` 为 `kept` 的'; do
  in_text 'asking.md「改动说明」' "$NOTE" "$t"
done
ONLY="$(md_section "$SKILL" '### 只重考受影响的')"
for t in '只出状态是"没考"或"没答对"的核心点' \
  '有状态是"偏差"的核心点 → 和推送前门槛里' \
  '没有"没考"和"没答对"的核心点 →'; do
  in_text 'SKILL.md「### 只重考受影响的」' "$ONLY" "$t"
done
first_in() { { grep -nF -- "$2" <<<"$1" || true; } | head -n 1 | cut -d: -f1; }
L_ONLY_DEV="$(first_in "$ONLY" '有状态是"偏差"的核心点 →')"
L_ONLY_NONE="$(first_in "$ONLY" '没有"没考"和"没答对"的核心点 →')"
if [[ -n "$L_ONLY_DEV" && -n "$L_ONLY_NONE" && "$L_ONLY_DEV" -lt "$L_ONLY_NONE" ]]; then pass; else fail "SKILL.md「### 只重考受影响的」里有偏差应排在没有要考的题之前（行号：${L_ONLY_DEV:-无} ${L_ONLY_NONE:-无}）"; fi
GATE="$(md_section "$SKILL" '### 推送前门槛')"
L_GATE_DEV="$(first_in "$GATE" '有状态是"偏差"的核心点')"
L_GATE_ASK="$(first_in "$GATE" '还有"没考"或"没答对"的核心点')"
if [[ -n "$L_GATE_DEV" && -n "$L_GATE_ASK" && "$L_GATE_DEV" -lt "$L_GATE_ASK" ]]; then pass; else fail "SKILL.md「### 推送前门槛」里有偏差应排在还有要考的题之前（行号：${L_GATE_DEV:-无} ${L_GATE_ASK:-无}）"; fi
L_GATE_GONE="$(first_in "$GATE" '清单里的核心点全被去掉')"
L_GATE_NONE="$(first_in "$GATE" '数不出任何核心点')"
if [[ -n "$L_GATE_GONE" && -n "$L_GATE_NONE" && -n "$L_GATE_DEV" && "$L_GATE_GONE" -lt "$L_GATE_NONE" && "$L_GATE_NONE" -lt "$L_GATE_DEV" ]]; then
  gone_branch="$(sed -n "${L_GATE_GONE},$((L_GATE_NONE - 1))p" <<<"$GATE")"
  in_text 'SKILL.md 推送前门槛「核心点全被去掉」分支' "$gone_branch" '推送前理解检查：没有可出的题，直接放行'
  line_with 'SKILL.md 推送前门槛「核心点全被去掉」分支' "$gone_branch" '结论放行'
  line_with 'SKILL.md 推送前门槛「数不出任何核心点」分支' "$(sed -n "${L_GATE_NONE},$((L_GATE_DEV - 1))p" <<<"$GATE")" '结论放行'
else
  fail "SKILL.md「### 推送前门槛」分支顺序应为 全被去掉 < 数不出 < 有偏差（行号：${L_GATE_GONE:-无} ${L_GATE_NONE:-无} ${L_GATE_DEV:-无}）"
fi
line_with 'SKILL.md「### 推送前门槛」' "$GATE" '只要有一处选了「去修」' '结论停下'
line_with 'SKILL.md「### 推送前门槛」' "$GATE" '不出题，不弹窗' '结论放行'
line_with 'SKILL.md「### 推送前门槛」' "$GATE" '选「开始答题」' '全部答对、没有偏差 → 结论放行'
line_with 'SKILL.md「### 推送前门槛」' "$GATE" '选「开始答题」' '有偏差或有核心点没答对 → 结论停下'
line_with 'SKILL.md「### 只重考受影响的」' "$ONLY" '没有"没考"和"没答对"的核心点 →' '结论放行'
in_text 'asking.md「## 选题」' "$(md_section "$ASKING" '## 选题')" '`--only-changed` 时也按状态选题'
for sec in '### 单独运行' '### 推送前门槛'; do
  in_text "SKILL.md「${sec}」" "$(md_section "$SKILL" "$sec")" '`removed` 不为空时再按'
done
lacks '只出这次退回"没考"的核心点'

echo "[出处改过不直接重考]"
lacks '代码改了只重考出处文件变了的核心点'
lacks '只重考出处文件被这次修复改过的核心点'
only_row="$(grep -F -- '| `--push --base <基线> --only-changed` |' "$SKILL" || true)"
line_with 'SKILL.md 参数表的 --only-changed 行' "$only_row" '被 `/git-push` 在规范自查的修复之后调用，只出状态是"没考"或"没答对"的核心点'
lacks '只重考标准答案被这次修复改变的核心点'
lacks '最后一轮之后代码没有改动。不出题，不弹窗'

echo ""
echo "通过: $PASS  |  失败: $FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
