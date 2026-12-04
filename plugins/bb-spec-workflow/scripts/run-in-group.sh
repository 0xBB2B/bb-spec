#!/usr/bin/env bash
# 用法：
#   run-in-group.sh start <输出文件> [--cwd <目录>] -- <命令> [参数...]
#   run-in-group.sh wait <输出文件>
#   run-in-group.sh stop <输出文件>
set -uo pipefail

SLICE="${RUN_IN_GROUP_SLICE:-540}"
STUCK="${RUN_IN_GROUP_STUCK:-1800}"
GRACE="${RUN_IN_GROUP_GRACE:-10}"

usage() {
  echo "用法：run-in-group.sh start <输出文件> [--cwd <目录>] -- <命令> [参数...] | wait <输出文件> | stop <输出文件>" >&2
  exit 2
}

group_alive() {
  [ -d /proc/self ] || { kill -0 -- "-$1" 2>/dev/null; return; }
  local f line rest
  for f in /proc/[0-9]*/stat; do
    { read -r line <"$f"; } 2>/dev/null || continue
    rest="${line##*) }"
    set -- "$1" $rest
    # 已退出但没被回收的进程（容器里 1 号进程不回收时）不算组里还活着
    [ "$4" = "$1" ] && [ "$2" != Z ] && return 0
  done
  return 1
}

file_mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1"; }

read_pgid() {
  PGID="$(cat "$1.pgid" 2>/dev/null)" || { echo "找不到 $1.pgid" >&2; exit 2; }
  case "$PGID" in
    # 1 会让 kill -- -1 发给当前用户的所有进程
    ""|*[!0-9]*|0*|1) echo "$1.pgid 内容不是大于 1 的整数" >&2; exit 2 ;;
  esac
}

kill_group() {
  local end
  kill -TERM -- "-$PGID" 2>/dev/null
  end=$((SECONDS + GRACE))
  while [ "$SECONDS" -lt "$end" ]; do
    group_alive "$PGID" || return 0
    sleep 0.1
  done
  kill -KILL -- "-$PGID" 2>/dev/null
  end=$((SECONDS + 5))
  while [ "$SECONDS" -lt "$end" ]; do
    group_alive "$PGID" || return 0
    sleep 0.1
  done
  return 1
}

cmd_start() {
  local out="${1:-}" cwd=""
  [ -n "$out" ] || usage
  shift
  if [ "${1:-}" = "--cwd" ]; then
    [ $# -ge 2 ] || usage
    cwd="$2"
    shift 2
  fi
  [ "${1:-}" = "--" ] && [ $# -ge 2 ] || usage
  shift
  if [ -n "$cwd" ] && ! (cd -- "$cwd") 2>/dev/null; then
    echo "进不去目录：$cwd" >&2
    exit 2
  fi
  rm -f "$out.exit" "$out.pgid"
  : >"$out" || exit 2
  set -m
  (
    if [ -n "$cwd" ]; then cd -- "$cwd" || exit; fi
    "$@"
    echo $? >"$out.exit"
  ) </dev/null >"$out" 2>&1 &
  local pgid=$!
  set +m
  if ! echo "$pgid" >"$out.pgid"; then
    PGID="$pgid"
    kill_group
    echo "写不进 $out.pgid" >&2
    exit 2
  fi
  echo "$pgid"
}

cmd_wait() {
  local out="${1:-}" end last now
  [ -n "$out" ] || usage
  read_pgid "$out"
  last="$(file_mtime "$out" 2>/dev/null || date +%s)"
  end=$((SECONDS + SLICE))
  while [ "$SECONDS" -lt "$end" ]; do
    if [ -f "$out.exit" ]; then
      kill_group
      local stopped=$?
      echo "done $(cat "$out.exit")"
      [ "$stopped" -eq 0 ] || echo still-running
      return 0
    fi
    if ! group_alive "$PGID"; then
      echo gone
      return 0
    fi
    now="$(date +%s)"
    last="$(file_mtime "$out" 2>/dev/null || echo "$last")"
    if [ $((now - last)) -ge "$STUCK" ]; then
      kill_group
      local stopped=$?
      echo stuck
      [ "$stopped" -eq 0 ] || echo still-running
      return 0
    fi
    sleep 1
  done
  echo running
}

cmd_stop() {
  local out="${1:-}"
  [ -n "$out" ] || usage
  read_pgid "$out"
  if kill_group; then
    echo stopped
  else
    echo still-running
    return 1
  fi
}

main() {
  local sub="${1:-}"
  [ $# -ge 1 ] && shift
  case "$sub" in
    start) cmd_start "$@" ;;
    wait) cmd_wait "$@" ;;
    stop) cmd_stop "$@" ;;
    *) usage ;;
  esac
}

main "$@"
