#!/usr/bin/env bash
# /quiz 在五份 README、插件描述里的呈现校验
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

READMES=(README.md README.en.md README.zh-TW.md README.ja.md README.ko.md)

echo "[日常命令表有 /quiz 行]"
for f in "${READMES[@]}"; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -q '^| `/quiz` |' "$ROOT/$f"; then pass; else fail "$f 命令表缺少以 | \`/quiz\` | 开头的行"; fi
done

echo "[阶段一览 /quiz 条目有 5 条要点]"
for f in "${READMES[@]}"; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  n="$(awk '
    /^- \*\*/ { if (in_q) exit; if ($0 ~ /^- \*\*`\/quiz`\*\*/) { in_q = 1; next } }
    in_q && /^  - / { c++ }
    END { print c + 0 }' "$ROOT/$f")"
  if [[ "$n" -eq 5 ]]; then pass; else fail "$f 的 /quiz 条目要点数为 ${n}，应为 5"; fi
done

echo "[核心流水线代码块出现 /quiz]"
for f in "${READMES[@]}"; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  n="$(awk '
    /^## 🔁/ { sec = 1; next }
    /^## / { sec = 0 }
    sec && /^```/ { if (blk) { blk = 0; seen = 1 } else if (!seen) { blk = 1 } ; next }
    blk && /\/quiz/ { c++ }
    END { print c + 0 }' "$ROOT/$f")"
  if [[ "$n" -ge 1 ]]; then pass; else fail "$f 核心流水线代码块里没有 /quiz"; fi
done

echo "[插件描述]"
for j in plugins/bb-spec-workflow/.claude-plugin/plugin.json .claude-plugin/marketplace.json; do
  if [[ ! -r "$ROOT/$j" ]]; then fail "$j 读不到"; continue; fi
  if python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$ROOT/$j" 2>/dev/null; then pass; else fail "$j 不是合法 JSON"; continue; fi
  if python3 -I -c '
import json, sys
d = json.load(open(sys.argv[1]))
items = d["plugins"] if "plugins" in d else [d]
sys.exit(0 if any(p.get("name") == "bb-spec-workflow" and "quiz" in p.get("description", "") for p in items) else 1)
' "$ROOT/$j"; then pass; else fail "$j 中 bb-spec-workflow 的 description 不含 quiz"; fi
done

echo "[五份 README 命令数都是 7]"
COUNT_PHRASES=("README.md|日常要手动敲的 7 条命令" "README.en.md|The 7 commands" "README.zh-TW.md|7 條命令" "README.ja.md|手動で打つ 7 コマンド" "README.ko.md|직접 입력하는 7개 명령")
for item in "${COUNT_PHRASES[@]}"; do
  f="${item%%|*}"; phrase="${item#*|}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -qF -- "$phrase" "$ROOT/$f"; then pass; else fail "$f 缺少「${phrase}」"; fi
done

echo "[简体 README 的推送门槛写法]"
if [[ ! -r "$ROOT/README.md" ]]; then
  fail "README.md 读不到"
else
  for phrase in '有没处理的偏差或没答对就不推送' '偏差可以选去修,或撤回、接受现在的做法,撤回的写进 PR 描述'; do
    if grep -qF -- "$phrase" "$ROOT/README.md"; then pass; else fail "README.md 缺少「${phrase}」"; fi
  done
  if grep -qF -- '有偏差就不推送' "$ROOT/README.md"; then fail "README.md 不应含「有偏差就不推送」"; else pass; fi
fi

echo "[git-push 条目的 /quiz 要点写明撤回进 PR 描述]"
for f in "${READMES[@]}"; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  n="$(awk '
    /^- \*\*/ { if (in_g) exit; if ($0 ~ /^- \*\*`\/git-push`\*\*/) { in_g = 1; next } }
    in_g && /^  - / && /\/quiz/ { c += gsub(/PR/, "&") }
    END { print c + 0 }' "$ROOT/$f")"
  if [[ "$n" -ge 2 ]]; then pass; else fail "$f 的 /git-push 条目里 /quiz 要点只出现 ${n} 次 PR，应至少 2 次"; fi
done

echo "[README.ja.md 不含 推送前]"
if [[ ! -r "$ROOT/README.ja.md" ]]; then
  fail "README.ja.md 读不到"
elif grep -qF -- '推送前' "$ROOT/README.ja.md"; then fail "README.ja.md 不应含「推送前」"; else pass; fi

echo "[子插件表 bb-spec-workflow 行含 quiz]"
for f in "${READMES[@]}"; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -F '| **bb-spec-workflow**' "$ROOT/$f" | grep -q 'quiz'; then pass; else fail "$f 子插件表的 bb-spec-workflow 行不含 quiz"; fi
done

echo "[README 的 /git-push 测试后检查写法]"
if [[ ! -r "$ROOT/README.md" ]]; then
  fail "README.md 读不到"
else
  for phrase in '`/git-push` 测试后也会自动检查,还有没考或没答对的题就考一轮' '/git-push 跑完测试后自动检查,还有没考或没答对的题就考一轮;有没处理的偏差或没答对就不推送'; do
    if grep -qF -- "$phrase" "$ROOT/README.md"; then pass; else fail "README.md 缺少「${phrase}」"; fi
  done
fi
for item in "README.md|自动考一轮" "README.zh-TW.md|自動考一輪" "README.en.md|runs one round automatically" "README.ja.md|自動で 1 回出題" "README.ko.md|자동으로 한 라운드를 진행하고" "README.ko.md|자동으로 한 라운드 진행 |"; do
  f="${item%%|*}"; phrase="${item#*|}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -qF -- "$phrase" "$ROOT/$f"; then fail "$f 不应含「${phrase}」"; else pass; fi
done

echo "[只挑 3 个核心点]"
OLD_PHRASES=('10/25' '分批考完' 'cover everything in batches' '最多 10 题' '最多 10 題' 'up to 10 questions' '最大 10 問' '최대 10문제' '나눠서 풀' '何度かに分けて' '何度か実行すれば出し切れる'
  '3 题都答对就算通过' '3 題都答對就算通過' 'answering all 3 correctly passes' '3 問すべて正解で合格' '3문제를 모두 맞히면 통과' '最も重要な重要点' '(feature, algorithm, branch)')
for f in "${READMES[@]}"; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  for phrase in "${OLD_PHRASES[@]}"; do
    if grep -qF -- "$phrase" "$ROOT/$f"; then fail "$f 不应含「${phrase}」"; else pass; fi
  done
done
THREE_PHRASES=("README.md|(3/3)" "README.zh-TW.md|(3/3)" "README.ja.md|(3/3)" "README.ko.md|(3/3)" "README.en.md|passed (3/3)" "README.md|每个分支最多挑 3 个最重要的核心点出题,尽量功能点、算法点、分支判断点各一道" "README.zh-TW.md|每個分支最多挑 3 個最重要的核心點出題,盡量功能點、演算法點、分支判斷點各一道" "README.en.md|each branch asks about at most 3 of its most important points, ideally one feature point, one algorithm point and one decision point" "README.ja.md|最も重要なポイントを最大 3 つ選んで出題" "README.ko.md|가장 중요한 핵심 포인트를 최대 3개 골라 출제")
for item in "${THREE_PHRASES[@]}"; do
  f="${item%%|*}"; phrase="${item#*|}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -qF -- "$phrase" "$ROOT/$f"; then pass; else fail "$f 缺少「${phrase}」"; fi
done

echo "[代码改了先核对答案,答案变了才重考]"
RECHECK_PHRASES=("README.md|代码改了先核对原来的答案,答案变了才重考;全部通过后不补新题" "README.zh-TW.md|程式碼改了先核對原來的答案,答案變了才重考;全部通過後不補新題" "README.en.md|when code changes, the original answers are checked first and only points whose answer changed are asked again; once all have passed, no new questions are added" "README.ja.md|コードが変わったら元の答えをまず確認し、答えが変わったものだけ再出題。すべて合格した後は新しい問題を追加しない" "README.ko.md|코드가 바뀌면 기존 정답을 먼저 확인하고 정답이 바뀐 것만 다시 출제. 모두 통과한 뒤에는 새 문제를 추가하지 않음")
for item in "${RECHECK_PHRASES[@]}"; do
  f="${item%%|*}"; phrase="${item#*|}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -qF -- "$phrase" "$ROOT/$f"; then pass; else fail "$f 缺少「${phrase}」"; fi
done
AFFECTED_PHRASES=("README.md|代码改了只重考受影响的" "README.zh-TW.md|程式碼改了只重考受影響的" "README.en.md|only the affected points are asked again" "README.ja.md|コードが変わったら影響を受けた分だけ再出題" "README.ko.md|코드가 바뀌면 영향받은 것만 다시 출제")
for item in "${AFFECTED_PHRASES[@]}"; do
  f="${item%%|*}"; phrase="${item#*|}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "$f 读不到"; continue; fi
  if grep -qF -- "$phrase" "$ROOT/$f"; then fail "$f 不应含「${phrase}」"; else pass; fi
done

echo
echo "通过: $PASS  |  失败: $FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
