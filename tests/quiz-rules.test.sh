#!/usr/bin/env bash
# quiz skill 规则校验：frontmatter、references 结构、体积上限和出题、答题、推送闸门的固定短语
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
QUIZ_DIR="$ROOT/plugins/bb-spec-workflow/skills/quiz"
SKILL="$QUIZ_DIR/SKILL.md"
PASS=0
FAIL=0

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
  '每轮最多 10 题' \
  '先出状态是"没答对"的核心点'; do
  has "$t"
done

echo "[选项与答案保密]"
for t in '每题随意挑，不要有能看出来的规律' \
  '连续 10 题不能总在同一个位置' \
  '不用 Bash 或任何会显示在屏幕上的命令来决定位置' \
  '弹窗里不标推荐项' \
  '用户作答前，Claude 输出的任何内容里都不出现这道题的答案'; do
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
  '不管还有没有没考的核心点，最后都写"接着做下一步：分支规范自查。"' \
  '之前几轮各考了几题（按 `rounds`）' \
  '还有几处偏差没处理' \
  '先 `mkdir -p <cache_dir>/quiz/<分支>`' \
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
  '其余情况 → 输出开头说明，然后直接弹第 1 题。' \
  '只出这次退回"没考"的核心点' \
  '有 `withdrawn` 为 `true` 且状态为"通过"的核心点时' \
  '写入前确认 `<cache_dir>/.gitignore` 存在且内容是单行 `*`' \
  '代码出处写成 `仓库名/文件:行号`' \
  '一个都没有时出题材料写"没有 PRD"' \
  '出题材料**（只在这次新生成题目清单时写）'; do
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
  '不把别的分支列成候选、不在输出里提到，不用 AskUserQuestion 问考哪个分支' \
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
  '输出「✓ 第 N 题答对」' \
  '第 N/M 题（第 K 次换题）' \
  '换题不增加这一轮的总题数' \
  '已记下偏差 <K>：<核心点名字>（第 N 题）' \
  '用户在「其他」里自己写答案：意思和标准答案一致，算答对' \
  '"是哪种情况"弹窗里用户选「其他」：按内容归到两种情况之一；归不了就再弹一次同一个弹窗' \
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

echo "[不含推荐标记与随机数命令]"
lacks 'Recommended'
lacks 'RANDOM'
lacks '连续两题不放在同一个位置'

echo ""
echo "通过: $PASS  |  失败: $FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
