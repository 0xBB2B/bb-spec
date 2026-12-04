#!/usr/bin/env bash
# 用法：quiz-changes.sh <仓库目录> <基线> <指纹表路径> [--write]
# 比对「本分支相对基线改过的文件」在 HEAD 上的内容和指纹表里记录的内容，每行输出一条，字段用制表符分隔：
#   changed<TAB><路径>   指纹表里有、HEAD 上内容不同（文件在 HEAD 上被删掉也算，指纹记为 deleted）
#   new<TAB><路径>       本分支改过、指纹表里没有
#   gone<TAB><路径>      指纹表里有、已经不在本分支的改动里（比如改动被撤回）
#   summary<TAB>changed=<N> new=<M> gone=<K>   最后一行，总是输出
# 指纹表不存在时，本分支改过的文件全部按 new 输出。
# 带 --write 时，输出之后用当前状态整份覆盖指纹表（先写同目录的临时文件再改名，中途失败不留半个文件）。
# 出错（不是 git 仓库、找不到基线、文件名含制表符或换行、写指纹表失败）时往 stderr 写一句原因，退出码 2；其余情况退出码 0。
set -euo pipefail

die() { echo "quiz-changes: $1" >&2; exit 2; }

[ $# -eq 3 ] || [ $# -eq 4 ] || die "用法：quiz-changes.sh <仓库目录> <基线> <指纹表路径> [--write]"
[ $# -lt 4 ] || [ "$4" = "--write" ] || die "不认识的参数：$4"
REPO="$1"; BASE="$2"; TABLE="$3"; WRITE="${4:-}"

current_state() {
  local path fp
  git -C "$REPO" diff -z --name-only "$BASE...HEAD" | LC_ALL=C sort -z | while IFS= read -r -d '' path; do
    [[ "$path" != *[$'\t\n']* ]] || die "文件名含制表符或换行，无法记录：$(printf '%q' "$path")"
    fp=$(git -C "$REPO" rev-parse -q --verify "HEAD:$path" 2>/dev/null) || fp=deleted
    printf '%s\t%s\n' "$fp" "$path"
  done
}

compare() {
  local old=/dev/null
  [[ -f "$TABLE" ]] && old="$TABLE"
  TBL="$old" awk -F'\t' '
    BEGIN { tbl = ENVIRON["TBL"]; while ((getline line < tbl) > 0) { split(line, a, "\t"); old[a[2]] = a[1] } }
    NF == 0 { next }
    { seen[$2] = 1
      if (!($2 in old)) { print "new\t" $2; n++ }
      else if (old[$2] != $1) { print "changed\t" $2; c++ } }
    END {
      fflush()
      for (p in old) if (!(p in seen)) { print "gone\t" p | "LC_ALL=C sort"; g++ }
      close("LC_ALL=C sort")
      printf "summary\tchanged=%d new=%d gone=%d\n", c, n, g
    }' <<<"$STATE"
}

write_table() {
  local tmp
  [[ -d "$TABLE" ]] && die "指纹表路径是目录：$TABLE"
  tmp=$(mktemp "$(dirname "$TABLE")/.quiz-changes.XXXXXX") || die "无法在指纹表所在目录创建临时文件"
  if ! { [[ -z "$STATE" ]] || printf '%s\n' "$STATE" > "$tmp"; } || ! mv "$tmp" "$TABLE"; then
    rm -f "$tmp"
    die "写指纹表失败：$TABLE"
  fi
}

git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || die "不是 git 仓库：$REPO"
git -C "$REPO" rev-parse -q --verify "$BASE^{commit}" >/dev/null || die "找不到基线：$BASE"

git -C "$REPO" rev-parse -q --verify 'HEAD^{commit}' >/dev/null 2>&1 || die "HEAD 还没有任何 commit：$REPO"
git -C "$REPO" merge-base "$BASE" HEAD >/dev/null 2>&1 || die "基线和 HEAD 没有共同祖先：$BASE"
[[ -e "$TABLE" && ! -r "$TABLE" ]] && die "指纹表不可读：$TABLE"

STATE=$(current_state)
compare
[[ "$WRITE" == "--write" ]] && write_table
exit 0
