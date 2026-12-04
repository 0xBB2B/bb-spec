#!/usr/bin/env bash
# quiz-changes.sh 行为校验：按文件内容比对本分支改动与指纹表，输出 changed/new/gone
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
SCRIPT="$ROOT/plugins/bb-spec-workflow/skills/quiz/scripts/quiz-changes.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

FIXROOT="$(mktemp -d)" || exit 1
trap 'chmod -R u+w "$FIXROOT" 2>/dev/null; rm -rf "$FIXROOT"' EXIT

g() { git -C "$1" -c user.email=t@t.local -c user.name=t "${@:2}"; }
put() { mkdir -p "$(dirname "$1/$2")"; printf '%s\n' "${3:-x}" > "$1/$2"; g "$1" add -A; }
TAB=$'\t'

# 基线 main 有 a/b/c/gone.txt；feat 上改 a、c，删 gone.txt，新增 n.txt
mkfix() {
  R="$FIXROOT/$1"
  T="$FIXROOT/$1.tbl"
  git init -q -b main "$R"
  put "$R" a.txt a0; put "$R" b.txt b0; put "$R" c.txt c0; put "$R" gone.txt g0
  g "$R" commit -q -m base
  g "$R" switch -q -c feat
  put "$R" a.txt a1; put "$R" c.txt c1; put "$R" n.txt n1
  g "$R" rm -q gone.txt
  g "$R" commit -q -m work
}

# 结果存 OUT / ERR / RC；脚本不存在或失败都不中断后续用例
run() {
  RC=0
  OUT=$(bash "$SCRIPT" "$@" 2>"$FIXROOT/err") || RC=$?
  ERR=$(cat "$FIXROOT/err")
}

expect_eq() {
  if [[ "$1" == "$2" ]]; then pass; else fail "$3：预期 [$2]，实际 [$1]"; fi
}
sorted() { printf '%s\n' "$1" | LC_ALL=C sort; }

echo "[指纹表不存在：改过的文件全按 new 输出]"
mkfix s1
run "$R" main "$T"
expect_eq "$RC" 0 "退出码"
want=$(printf 'new\ta.txt\nnew\tc.txt\nnew\tgone.txt\nnew\tn.txt\nsummary\tchanged=0 new=4 gone=0')
expect_eq "$(sorted "$OUT")" "$(sorted "$want")" "全部 new"
expect_eq "$(printf '%s\n' "$OUT" | tail -n 1)" "summary${TAB}changed=0 new=4 gone=0" "最后一行是 summary"
if [[ ! -e "$T" ]]; then pass; else fail "不带 --write 不应创建指纹表"; fi

echo "[--write 后再比对：没有变化]"
mkfix s2
run "$R" main "$T" --write
run "$R" main "$T"
expect_eq "$RC" 0 "退出码"
expect_eq "$OUT" "summary${TAB}changed=0 new=0 gone=0" "无变化输出"

echo "[指纹表格式：blob 号或 deleted + 制表符 + 路径，按路径排序]"
mkfix s3
run "$R" main "$T" --write
want=""
for p in a.txt c.txt gone.txt n.txt; do
  if [[ "$p" == gone.txt ]]; then fp=deleted; else fp=$(git -C "$R" rev-parse "HEAD:$p"); fi
  want+="${fp}${TAB}${p}"$'\n'
done
got=$(cat "$T" 2>/dev/null || true)
expect_eq "$got" "${want%$'\n'}" "指纹表内容"
if [[ -f "$T" ]] && ! grep -qvE "^([0-9a-f]{40}|deleted)${TAB}[^${TAB}]+\$" "$T"; then pass; else fail "指纹表有不符合格式的行"; fi

echo "[已记录文件内容改了 → changed]"
mkfix s4
run "$R" main "$T" --write
put "$R" a.txt a2; g "$R" commit -q -m edit
run "$R" main "$T"
expect_eq "$RC" 0 "退出码"
expect_eq "$OUT" "$(printf 'changed\ta.txt\nsummary\tchanged=1 new=0 gone=0')" "changed 输出"

echo "[已记录文件在 HEAD 上被删 → changed，写表后指纹为 deleted]"
mkfix s5
run "$R" main "$T" --write
g "$R" rm -q a.txt; g "$R" commit -q -m rm
run "$R" main "$T" --write
expect_eq "$OUT" "$(printf 'changed\ta.txt\nsummary\tchanged=1 new=0 gone=0')" "删除算 changed"
if grep -qx "deleted${TAB}a.txt" "$T" 2>/dev/null; then pass; else fail "指纹表应含 deleted${TAB}a.txt"; fi

echo "[新改一个没记录过的文件 → new]"
mkfix s6
run "$R" main "$T" --write
put "$R" b.txt b1; g "$R" commit -q -m edit-b
run "$R" main "$T"
expect_eq "$OUT" "$(printf 'new\tb.txt\nsummary\tchanged=0 new=1 gone=0')" "new 输出"

echo "[改动撤回到和基线一样 → gone]"
mkfix s7
run "$R" main "$T" --write
g "$R" checkout -q main -- c.txt; g "$R" commit -q -m revert-c
run "$R" main "$T"
expect_eq "$OUT" "$(printf 'gone\tc.txt\nsummary\tchanged=0 new=0 gone=1')" "gone 输出"

echo "[main 上加无关文件，feat rebase 后内容没变 → 无差异]"
mkfix s8
run "$R" main "$T" --write
g "$R" switch -q main; put "$R" other.txt o; g "$R" commit -q -m other
g "$R" switch -q feat; g "$R" rebase -q main
run "$R" main "$T"
expect_eq "$RC" 0 "退出码"
expect_eq "$OUT" "summary${TAB}changed=0 new=0 gone=0" "rebase 后无差异"

echo "[中文路径原样输出，不带引号和转义]"
mkfix s9
put "$R" "中文/文件.md" zh; g "$R" commit -q -m zh
run "$R" main "$T"
if printf '%s\n' "$OUT" | grep -qxF "new${TAB}中文/文件.md"; then pass; else fail "输出里没有原样中文路径：[$OUT]"; fi
run "$R" main "$T" --write
if grep -qxF "$(git -C "$R" rev-parse 'HEAD:中文/文件.md')${TAB}中文/文件.md" "$T" 2>/dev/null; then pass; else fail "指纹表里中文路径不是原样"; fi

echo "[出错：不是 git 仓库、基线不存在 → stderr 有原因、退出码 2]"
mkdir -p "$FIXROOT/plain"
run "$FIXROOT/plain" main "$FIXROOT/plain.tbl"
expect_eq "$RC" 2 "非仓库退出码"
if [[ -n "$ERR" ]]; then pass; else fail "非仓库时 stderr 为空"; fi
mkfix s10
run "$R" no-such-base "$T"
expect_eq "$RC" 2 "基线不存在退出码"
if [[ -n "$ERR" ]]; then pass; else fail "基线不存在时 stderr 为空"; fi

echo "[指纹表目录不可写 + --write → 退出码 2，原表不变]"
if [[ "$(id -u)" -eq 0 ]]; then
  pass
else
  mkfix s11
  mkdir "$FIXROOT/ro"
  RT="$FIXROOT/ro/t.tbl"
  printf 'old\n' > "$RT"
  chmod 555 "$FIXROOT/ro"
  run "$R" main "$RT" --write
  chmod 755 "$FIXROOT/ro"
  expect_eq "$RC" 2 "写失败退出码"
  if [[ -n "$ERR" ]]; then pass; else fail "写失败时 stderr 为空"; fi
  expect_eq "$(cat "$RT")" "old" "原指纹表内容"
fi

echo "[路径含双引号和反斜杠：原样输出，指纹是真实 blob 号]"
mkfix s12
QP='q"x'; BP='b\s'
put "$R" "$QP" q0; put "$R" "$BP" b0; g "$R" commit -q -m special
run "$R" main "$T"
if printf '%s\n' "$OUT" | grep -qxF "new${TAB}${QP}" && printf '%s\n' "$OUT" | grep -qxF "new${TAB}${BP}"; then pass; else fail "输出里的特殊字符路径不是原样：[$OUT]"; fi
run "$R" main "$T" --write
for p in "$QP" "$BP"; do
  if grep -qxF "$(git -C "$R" rev-parse "HEAD:$p")${TAB}${p}" "$T" 2>/dev/null; then pass; else fail "指纹表里 [$p] 不是原样或指纹不是 blob 号"; fi
done
put "$R" "$QP" q1; put "$R" "$BP" b1; g "$R" commit -q -m special-edit
run "$R" main "$T"
if printf '%s\n' "$OUT" | grep -qxF "changed${TAB}${QP}" && printf '%s\n' "$OUT" | grep -qxF "changed${TAB}${BP}"; then pass; else fail "改内容后应输出原样路径的 changed：[$OUT]"; fi

echo "[基线和 HEAD 没有共同祖先 → stderr 有原因、退出码 2]"
mkfix s13
g "$R" checkout -q --orphan orph
g "$R" rm -rfq --ignore-unmatch .
g "$R" commit -q --allow-empty -m orphan-root
g "$R" switch -q feat
run "$R" orph "$T"
expect_eq "$RC" 2 "无共同祖先退出码"
if [[ -n "$ERR" ]]; then pass; else fail "无共同祖先时 stderr 为空"; fi

echo "[指纹表存在但不可读 → 退出码 2，--write 时原表不变]"
if [[ "$(id -u)" -eq 0 ]]; then
  pass
else
  mkfix s14
  printf 'old\n' > "$T"
  chmod 000 "$T"
  run "$R" main "$T"
  expect_eq "$RC" 2 "不可读退出码"
  if [[ -n "$ERR" ]]; then pass; else fail "不可读时 stderr 为空"; fi
  run "$R" main "$T" --write
  expect_eq "$RC" 2 "不可读且 --write 退出码"
  chmod 644 "$T"
  expect_eq "$(cat "$T")" "old" "不可读时原指纹表内容"
fi

echo "[指纹表路径是目录 → 退出码 2，不留 .quiz-changes.* 临时文件]"
mkfix s15
TD="$FIXROOT/tbldir"
mkdir -p "$TD/occupied"
printf 'keep\n' > "$TD/occupied/f"
run "$R" main "$TD/occupied" --write
expect_eq "$RC" 2 "指纹表路径是目录时退出码"
if [[ -n "$ERR" ]]; then pass; else fail "指纹表路径是目录时 stderr 为空"; fi
left=$(find "$TD" -name '.quiz-changes.*' 2>/dev/null)
expect_eq "$left" "" "残留临时文件"

echo "[改名失败（mv 失败）→ 退出码 2，原表不变，不留 .quiz-changes.* 临时文件]"
mkfix s16
FD="$FIXROOT/tbl16"
mkdir -p "$FD" "$FIXROOT/fakebin"
printf '#!/bin/sh\nexit 1\n' > "$FIXROOT/fakebin/mv"
chmod +x "$FIXROOT/fakebin/mv"
printf 'old\n' > "$FD/t.tbl"
RC=0
OUT=$(PATH="$FIXROOT/fakebin:$PATH" bash "$SCRIPT" "$R" main "$FD/t.tbl" --write 2>"$FIXROOT/err") || RC=$?
ERR=$(cat "$FIXROOT/err")
expect_eq "$RC" 2 "mv 失败退出码"
if [[ -n "$ERR" ]]; then pass; else fail "mv 失败时 stderr 为空"; fi
expect_eq "$(cat "$FD/t.tbl")" "old" "mv 失败时原指纹表内容"
left=$(find "$FD" -name '.quiz-changes.*' 2>/dev/null)
expect_eq "$left" "" "mv 失败后残留临时文件"

echo "[参数少于 3 个 → 退出码 2，stderr 非空]"
run
expect_eq "$RC" 2 "0 个参数退出码"
if [[ -n "$ERR" ]]; then pass; else fail "0 个参数时 stderr 为空"; fi
mkfix s17
run "$R"
expect_eq "$RC" 2 "1 个参数退出码"
if [[ -n "$ERR" ]]; then pass; else fail "1 个参数时 stderr 为空"; fi
run "$R" main
expect_eq "$RC" 2 "2 个参数退出码"
if [[ -n "$ERR" ]]; then pass; else fail "2 个参数时 stderr 为空"; fi

echo "[第 4 个参数不是 --write → 退出码 2，stderr 含原文，不创建指纹表]"
for bad in --wrtie write; do
  rm -f "$T"
  run "$R" main "$T" "$bad"
  expect_eq "$RC" 2 "第 4 个参数 ${bad} 退出码"
  if [[ "$ERR" == *"$bad"* ]]; then pass; else fail "stderr 不含 ${bad}：[$ERR]"; fi
  if [[ ! -e "$T" ]]; then pass; else fail "第 4 个参数 ${bad} 时不应创建指纹表"; fi
done

echo "[参数多于 4 个 → 退出码 2]"
run "$R" main "$T" --write extra
expect_eq "$RC" 2 "5 个参数退出码"
if [[ -n "$ERR" ]]; then pass; else fail "5 个参数时 stderr 为空"; fi
if [[ ! -e "$T" ]]; then pass; else fail "5 个参数时不应创建指纹表"; fi

echo "[HEAD 在还没有任何 commit 的 orphan 分支上 → 退出码 2，stderr 说「还没有任何 commit」，不创建指纹表]"
mkfix s18
g "$R" checkout -q --orphan unborn
rm -f "$T"
run "$R" main "$T"
expect_eq "$RC" 2 "无 commit 退出码"
if [[ "$ERR" == *还没有任何\ commit* && "$ERR" != *没有共同祖先* ]]; then pass; else fail "stderr 应含「还没有任何 commit」且不含「没有共同祖先」：[$ERR]"; fi
if [[ ! -e "$T" ]]; then pass; else fail "无 commit 时不应创建指纹表"; fi

echo "[HEAD 就是基线，没有任何改动 → 只有 summary，不出现空路径的 new 行]"
mkfix s19
g "$R" switch -q main; g "$R" switch -q -c nochange
run "$R" main "$T"
expect_eq "$RC" 0 "无改动退出码"
expect_eq "$OUT" "summary${TAB}changed=0 new=0 gone=0" "无改动输出"

echo "[记下改动后全部撤回 → 只有 gone 行和 summary，没有空路径 new]"
mkfix s20
run "$R" main "$T" --write
g "$R" checkout -q main -- a.txt c.txt gone.txt; g "$R" rm -q n.txt; g "$R" commit -q -m revert-all
run "$R" main "$T"
expect_eq "$RC" 0 "全撤回退出码"
want=$(printf 'gone\ta.txt\ngone\tc.txt\ngone\tgone.txt\ngone\tn.txt\nsummary\tchanged=0 new=0 gone=4')
expect_eq "$OUT" "$want" "全撤回输出"

echo "[gone 行按路径字节序升序，summary 最后一行]"
R="$FIXROOT/s21"; T="$FIXROOT/s21.tbl"
git init -q -b main "$R"
for p in Z.txt _u.txt a b c d e f g h; do put "$R" "$p" "${p}0"; done
g "$R" commit -q -m base
g "$R" switch -q -c feat
for p in Z.txt _u.txt a b c d e f g h; do put "$R" "$p" "${p}1"; done
g "$R" commit -q -m edit-all
run "$R" main "$T" --write
g "$R" checkout -q main -- Z.txt _u.txt a b c d e f g h; g "$R" commit -q -m revert-all
run "$R" main "$T"
want=$(printf 'gone\tZ.txt\ngone\t_u.txt\ngone\ta\ngone\tb\ngone\tc\ngone\td\ngone\te\ngone\tf\ngone\tg\ngone\th\nsummary\tchanged=0 new=0 gone=10')
expect_eq "$OUT" "$want" "gone 顺序"

echo "[指纹表所在目录名含字面反斜杠加 t → 只报真正改过的文件]"
mkfix s22
T="$FIXROOT/"'a\tb'"/t.tbl"
mkdir -p "$(dirname "$T")"
run "$R" main "$T" --write
put "$R" a.txt a2; put "$R" c.txt c2; g "$R" commit -q -m edit-two
run "$R" main "$T"
expect_eq "$RC" 0 "反斜杠目录退出码"
expect_eq "$OUT" "$(printf 'changed\ta.txt\nchanged\tc.txt\nsummary\tchanged=2 new=0 gone=0')" "反斜杠目录输出"

echo "[改动文件名含制表符或换行 → 退出码 2，stderr 含「文件名」，指纹表不变]"
n=0
for name in $'t\tab.txt' $'n\nl.txt'; do
  n=$((n + 1))
  mkfix "s23_$n"
  put "$R" "$name" odd; g "$R" commit -q -m odd
  printf 'old\n' > "$T"
  run "$R" main "$T" --write
  expect_eq "$RC" 2 "特殊文件名退出码"
  if [[ "$ERR" == *文件名* ]]; then pass; else fail "stderr 不含「文件名」：[$ERR]"; fi
  expect_eq "$(cat "$T")" "old" "特殊文件名时原指纹表内容"
done

echo "[同一次输出里有 changed、new、gone → summary 在最后一行，三个计数都对]"
R="$FIXROOT/s24"; T="$FIXROOT/s24.tbl"
git init -q -b main "$R"
for p in a b c d; do put "$R" "$p.txt" "${p}0"; done
g "$R" commit -q -m base
g "$R" switch -q -c feat
for p in a b c; do put "$R" "$p.txt" "${p}1"; done
g "$R" commit -q -m work
run "$R" main "$T" --write
put "$R" a.txt a2; g "$R" checkout -q main -- b.txt; put "$R" d.txt d1; g "$R" commit -q -m mixed
run "$R" main "$T"
expect_eq "$RC" 0 "混合退出码"
want=$(printf 'changed\ta.txt\ngone\tb.txt\nnew\td.txt\nsummary\tchanged=1 new=1 gone=1')
expect_eq "$(sorted "$OUT")" "$(sorted "$want")" "混合输出内容"
expect_eq "$(printf '%s\n' "$OUT" | tail -n 1)" "summary${TAB}changed=1 new=1 gone=1" "混合输出最后一行是 summary"

echo ""
echo "================================"
echo "通过: $PASS  |  失败: $FAIL"
[[ $FAIL -eq 0 ]] && exit 0 || exit 1
