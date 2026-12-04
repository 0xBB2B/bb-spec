#!/usr/bin/env bash
# run-in-group.sh 行为校验：用真实进程检查启动、等待（done/stuck/gone/running）、按进程组停止和参数错误
set -uo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
SCRIPT="$ROOT/plugins/bb-spec-workflow/scripts/run-in-group.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

TMP="$(mktemp -d)" && [ -n "$TMP" ] || exit 1
TMP="$(cd "$TMP" && pwd -P)"
GROUPS_FILE="$TMP/groups"
: >"$GROUPS_FILE"
safe_id() { case "$1" in ""|*[!0-9]*|0*|1) return 1 ;; esac; }
cleanup() {
  local g
  while read -r g; do
    safe_id "$g" && kill -9 -- "-$g" 2>/dev/null
  done <"$GROUPS_FILE"
  rm -rf "$TMP"
}
trap cleanup EXIT

export RUN_IN_GROUP_SLICE=20 RUN_IN_GROUP_STUCK=1000 RUN_IN_GROUP_GRACE=2

run() {
  OUT="$("$SCRIPT" "$@" 2>"$TMP/err")"
  RC=$?
}

start() {
  local out="$1"
  shift
  run start "$out" "$@"
  if [ -f "$out.pgid" ]; then cat "$out.pgid" >>"$GROUPS_FILE"; fi
}

group_empty() {
  [ -d /proc/self ] || { ! kill -0 -- "-$1" 2>/dev/null; return; }
  local f line rest
  for f in /proc/[0-9]*/stat; do
    { read -r line <"$f"; } 2>/dev/null || continue
    rest="${line##*) }"
    set -- "$1" $rest
    [ "$4" = "$1" ] && [ "$2" != Z ] && return 1
  done
  return 0
}

expect_eq() {
  if [ "$2" = "$3" ]; then pass; else fail "$1：期望「$3」，实际「$2」"; fi
}

echo "[start 立即返回，stop 停干净]"
O="$TMP/sleep"
( "$SCRIPT" start "$O" -- sleep 30 >"$TMP/start.out" 2>&1; echo done >"$TMP/start.flag" ) &
for _ in 1 2 3 4 5 6; do [ -f "$TMP/start.flag" ] && break; sleep 0.5; done
if [ -f "$TMP/start.flag" ]; then pass; else fail "start 3 秒内没有返回"; fi
[ -f "$O.pgid" ] && cat "$O.pgid" >>"$GROUPS_FILE"
PGID="$(cat "$O.pgid" 2>/dev/null || true)"
expect_eq "start 打印的号码等于 .pgid" "$(tr -d '[:space:]' <"$TMP/start.out" 2>/dev/null)" "$PGID"
run stop "$O"
expect_eq "stop 输出" "$OUT" "stopped"
if [ -n "$PGID" ] && group_empty "$PGID"; then pass; else fail "stop 后组里还有进程"; fi

echo "[参数里带单引号]"
O="$TMP/quote"
start "$O" -- printf '%s\n' "a 'b' c"
run wait "$O"
expect_eq "wait 输出" "$OUT" "done 0"
expect_eq "输出文件内容" "$(cat "$O" 2>/dev/null)" "a 'b' c"

echo "[非 0 退出码]"
O="$TMP/exit3"
start "$O" -- sh -c 'exit 3'
run wait "$O"
expect_eq "wait 输出" "$OUT" "done 3"

echo "[带头进程退出后清掉组里留下的子进程]"
O="$TMP/child"
start "$O" -- sh -c 'sleep 300 & echo hi'
PGID="$(cat "$O.pgid" 2>/dev/null || true)"
run wait "$O"
expect_eq "wait 输出" "$OUT" "done 0"
if [ -n "$PGID" ] && group_empty "$PGID"; then pass; else fail "done 后组里还留着子进程"; fi

echo "[输出长时间不变判定卡死]"
O="$TMP/stuck"
start "$O" -- sleep 60
PGID="$(cat "$O.pgid" 2>/dev/null || true)"
OUT="$(RUN_IN_GROUP_STUCK=2 "$SCRIPT" wait "$O" 2>/dev/null)"
expect_eq "wait 输出" "$OUT" "stuck"
if [ -n "$PGID" ] && group_empty "$PGID"; then pass; else fail "stuck 后组里还有进程"; fi

echo "[到时间还在跑]"
O="$TMP/running"
start "$O" -- sleep 30
OUT="$(RUN_IN_GROUP_SLICE=1 "$SCRIPT" wait "$O" 2>/dev/null)"
expect_eq "wait 输出" "$OUT" "running"
"$SCRIPT" stop "$O" >/dev/null 2>&1

echo "[不理会 TERM 的进程组]"
O="$TMP/noterm"
start "$O" -- bash -c 'trap "" TERM; while :; do sleep 1; done'
PGID="$(cat "$O.pgid" 2>/dev/null || true)"
sleep 1
OUT="$(RUN_IN_GROUP_GRACE=1 "$SCRIPT" stop "$O" 2>/dev/null)"
expect_eq "stop 输出" "$OUT" "stopped"
if [ -n "$PGID" ] && group_empty "$PGID"; then pass; else fail "不理会 TERM 的组没停干净"; fi

echo "[整组被强杀，没有退出码]"
O="$TMP/gone"
start "$O" -- sleep 30
PGID="$(cat "$O.pgid" 2>/dev/null || true)"
safe_id "$PGID" && kill -9 -- "-$PGID" 2>/dev/null
sleep 0.5
run wait "$O"
expect_eq "wait 输出" "$OUT" "gone"

echo "[--cwd]"
D="$TMP/dir"
mkdir -p "$D"
O="$TMP/cwd"
start "$O" --cwd "$D" -- pwd -P
run wait "$O"
expect_eq "输出文件内容" "$(cat "$O" 2>/dev/null)" "$D"
start "$TMP/nodir" --cwd "$TMP/missing" -- pwd
expect_eq "目录不存在时退出码" "$RC" "2"
if [ ! -f "$TMP/nodir.pgid" ]; then pass; else fail "目录不存在时不应生成 .pgid"; fi

echo "[进不去的目录不执行命令]"
if [ "$(id -u)" = 0 ]; then
  echo "  跳过：root 不受 chmod 限制"
else
  D2="$TMP/locked"
  mkdir -p "$D2"
  chmod 600 "$D2"
  O="$TMP/locked-run"
  start "$O" --cwd "$D2" -- sh -c 'echo ran'
  if [ "$RC" = "2" ]; then pass; else
    run wait "$O"
    if [ "$OUT" != "done 0" ] && ! grep -q ran "$O" 2>/dev/null; then pass; else fail "进不去 --cwd 目录时命令仍被执行"; fi
  fi
  chmod 700 "$D2"
fi

echo "[输出文件所在目录不存在]"
start "$TMP/nope/out" -- sleep 30
expect_eq "退出码" "$RC" "2"
if [ ! -f "$TMP/nope/out.pgid" ]; then pass; else fail "不应生成 .pgid"; fi

echo "[.pgid 写不进去时停掉刚启动的组]"
O="$TMP/pgidfail"
mkdir "$O.pgid"
MARK="$TMP/pgidfail-marker"
run start "$O" -- sh -c 'sleep 37; true' "$MARK"
expect_eq "退出码" "$RC" "2"
expect_eq "start 标准输出" "$OUT" ""
for _ in $(seq 1 50); do pgrep -f "$MARK" >/dev/null || break; sleep 0.1; done
LEFT="$(pgrep -f "$MARK" | head -1)"
if [ -n "$LEFT" ]; then
  fail ".pgid 写不进去后命令还在运行"
  G="$(ps -o pgid= -p "$LEFT" | tr -d ' ')"
  safe_id "$G" && kill -9 -- "-$G" 2>/dev/null
else pass; fi

echo "[.pgid 内容不是正整数]"
for bad in abc; do
  O="$TMP/badpgid"
  printf '%s' "$bad" >"$O.pgid"
  for sub in wait stop; do
    OUT="$( set -m; RUN_IN_GROUP_SLICE=1 "$SCRIPT" "$sub" "$O" 2>/dev/null </dev/null & wait $!; echo $? >"$TMP/rc" )"
    expect_eq "pgid「${bad}」时 ${sub} 退出码" "$(cat "$TMP/rc")" "2"
  done
done

# 0、空值、1 只查代码文字：脚本没挡住时运行它会对 0 或 -1 发信号，1 会停掉当前用户的所有进程
if grep -Eq '^[[:space:]]*""\|\*\[!0-9\]\*\|0\*\|1\)' "$SCRIPT"; then pass; else fail "read_pgid 没有拒绝 .pgid 内容为 1"; fi

echo "[wait 停不掉组时输出 still-running]"
STILL="$(grep -c 'still-running' "$SCRIPT")"
if [ "$STILL" -ge 3 ]; then pass; else fail "run-in-group.sh 里 still-running 只出现 ${STILL} 处，stop、wait 的 done 分支、wait 的 stuck 分支各需一处"; fi

echo "[只有外层进程被强杀，里面的命令还在]"
O="$TMP/outer"
start "$O" -- sleep 2
PGID="$(cat "$O.pgid" 2>/dev/null || true)"
safe_id "$PGID" && kill -9 "$PGID" 2>/dev/null
OUT="$(RUN_IN_GROUP_SLICE=6 "$SCRIPT" wait "$O" 2>/dev/null)"
expect_eq "wait 输出" "$OUT" "gone"

echo "[启动前删掉上次留下的文件]"
O="$TMP/rerun"
echo 9 >"$O.exit"
start "$O" -- sleep 30
if [ ! -f "$O.exit" ]; then pass; else fail "start 没有删掉旧的 .exit"; fi
"$SCRIPT" stop "$O" >/dev/null 2>&1

echo "[参数错误]"
run bogus "$TMP/x"
expect_eq "未知子命令退出码" "$RC" "2"
run start "$TMP/x"
expect_eq "start 缺命令退出码" "$RC" "2"
run wait "$TMP/none"
expect_eq "没有 .pgid 时 wait 退出码" "$RC" "2"
run stop "$TMP/none"
expect_eq "没有 .pgid 时 stop 退出码" "$RC" "2"
run
expect_eq "缺子命令退出码" "$RC" "2"

echo
echo "通过：${PASS}，失败：${FAIL}"
[ "$FAIL" -eq 0 ]
