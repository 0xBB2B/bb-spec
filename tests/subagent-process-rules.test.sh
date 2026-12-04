#!/usr/bin/env bash
# 子代理定义的「后台进程」一节：位置、交回前停进程、前台跑命令、原型子代理的常驻服务例外
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PL="$ROOT/plugins"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

sec_has() {
  local name="$1" sec="$2" text="$3"
  if printf '%s\n' "$sec" | grep -qF -- "$text"; then pass; else fail "${name} 的「后台进程」缺少：${text}"; fi
}

sec_lacks() {
  local name="$1" sec="$2" text="$3"
  if printf '%s\n' "$sec" | grep -qF -- "$text"; then fail "${name} 的「后台进程」不应含有：${text}"; else pass; fi
}

shopt -s nullglob
AGENTS=("$PL"/bb-spec-workflow/agents/*.md)
if [ "${#AGENTS[@]}" -eq 0 ]; then fail "没找到子代理定义"; fi

echo "子代理「后台进程」一节"
for f in "${AGENTS[@]}"; do
  name="$(basename "$f")"
  sec="$(md_section "$f" '## 后台进程')"
  bg="$(md_line "$f" '## 后台进程')"
  safe="$(md_line "$f" '## 安全基线')"

  if [ -n "$bg" ] && [ -n "$safe" ] && [ "$bg" -lt "$safe" ]; then pass; else fail "${name} 缺少「## 后台进程」或它不在「## 安全基线」之前"; fi

  sec_has "$name" "$sec" '交回报告时，你启动的进程都已结束；交回前发现还有在运行的，先停掉再交回'

  sec_has "$name" "$sec" '停进程只停自己启动的进程组，不用 `pkill -f`、`killall`'
  sec_has "$name" "$sec" '`kill` 的目标不能是 0、1、-1 或空值，`kill -- -1` 会停掉当前用户的所有进程'
  sec_has "$name" "$sec" '运行测试或脚本前先读它会对哪些进程发信号，有这类目标就不运行，在报告里写明'
  sec_has "$name" "$sec" '测试要验证程序拒绝这类值时，只检查代码文字，不实际运行'
  sec_lacks "$name" "$sec" 'kill -0'
  sec_has "$name" "$sec" 'Bash 不用后台参数（`run_in_background`），不用 Monitor'

  if [ "$name" = "script-runner.md" ]; then
    sec_has "$name" "$sec" '脚本按「指令」第 3～7 步启动、等待和判定卡死'
  else
    sec_has "$name" "$sec" '${CLAUDE_PLUGIN_ROOT}/scripts/run-in-group.sh'
    sec_has "$name" "$sec" 'run-in-group.sh wait <输出文件>'
    sec_has "$name" "$sec" 'Bash 的 timeout 设成 600000'
    sec_has "$name" "$sec" '非 0 就是失败'
    sec_has "$name" "$sec" '在报告里写明卡死'
    sec_has "$name" "$sec" '`gone`'
    sec_has "$name" "$sec" 'run-in-group.sh stop'
    sec_has "$name" "$sec" 'run-in-group.sh start <输出文件> --cwd <目录> -- <命令> <参数…>'
    sec_has "$name" "$sec" '`done <退出码>` 或 `stuck` 下面再多一行 `still-running`，是组里有进程停不掉，在报告里写明'
  fi

  if [ "$name" = "prototype-designer.md" ]; then
    sec_has "$name" "$sec" '只有为出原型或做对比启动常驻服务时可以让进程留着运行'
    sec_has "$name" "$sec" '交回报告前用 `run-in-group.sh stop` 停掉自己启动的服务，并确认端口已不在监听'
  fi
done

if [ -x "$PL/bb-spec-workflow/scripts/run-in-group.sh" ]; then pass; else fail "plugins/bb-spec-workflow/scripts/run-in-group.sh 不存在或不可执行"; fi

echo "通过：${PASS}，失败：${FAIL}"
[ "$FAIL" -eq 0 ]
