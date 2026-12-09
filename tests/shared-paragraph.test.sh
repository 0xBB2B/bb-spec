#!/usr/bin/env bash
# revise、git-push、prd 的 SKILL.md 里和 exec 同名的段落，逐字和 exec 的一致
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
SK="$ROOT/plugins/bb-spec-workflow/skills"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

# 从代码块外以 $2 开头的行起，到代码块外以 $3 开头的行止（含）；缺起点或止点输出空
para_range() {
  P_START="$2" P_STOP="$3" awk "$MD_CB_AWK"'
    BEGIN { s = ENVIRON["P_START"]; e = ENVIRON["P_STOP"] }
    !cb && !on && index($0, s) == 1 { on = 1 }
    on { buf = buf $0 "\n" }
    on && !cb && index($0, e) == 1 { print buf; exit }
  ' "$1" 2>/dev/null || true
}

# 「跑脚本」：到其后代码块下面那句"主窗口不得循环等待脚本结束"为止
para_script() { para_range "$1" '跑脚本（测试、构建、类型检查、审查）：' '主窗口不得循环等待脚本结束'; }

# 「调查交给子代理」：标题行、空行、代码块、空行、两个列表项
para_investigate() {
  awk "$MD_CB_AWK"'
    !cb && !on && index($0, "调查交给子代理：") == 1 { on = 1 }
    on && !cb && /^- / { items++ }
    on { buf = buf $0 "\n" }
    on && items == 2 && !cb { print buf; exit }
  ' "$1" 2>/dev/null || true
}

# 「子代理报告」：以 子代理报告： 开头的那一行
para_report() { grep -m1 '^子代理报告：' "$1" 2>/dev/null || true; }

check() {
  local name="$1" fn="$2"; shift 2
  local ref
  ref="$($fn "$SK/exec/SKILL.md")"
  if [[ -z "$ref" ]]; then fail "「${name}」在 exec/SKILL.md 找不到"; fi
  local s got
  for s in "$@"; do
    got="$($fn "$SK/$s/SKILL.md")"
    if [[ -z "$got" ]]; then fail "「${name}」在 ${s}/SKILL.md 找不到"; continue; fi
    if [[ -z "$ref" ]]; then continue; fi
    if [[ "$got" == "$ref" ]]; then pass; else fail "「${name}」${s}/SKILL.md 和 exec/SKILL.md 不一致"; fi
  done
}

echo "[和 exec 的同名段落逐字一致]"
check 跑脚本 para_script revise git-push
check 调查交给子代理 para_investigate revise prd
check 子代理报告 para_report revise git-push

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
