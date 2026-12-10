#!/usr/bin/env bash
# revise、git-push、prd、prototype、test-webview 的 SKILL.md 里和 exec 同名的段落，逐字和 exec 的一致；
# 6 个子代理说明（agents/）里的「后台进程」一节，逐字和 code-investigator 的一致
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

# 「调查交给子代理」：标题行、空行、代码块、空行、其后整个连续列表（列表项和缩进续行，遇到第一个别的行为止）
para_investigate() {
  awk "$MD_CB_AWK"'
    !on { if (!cb && index($0, "调查交给子代理：") == 1) { on = 1; buf = $0 "\n" } next }
    cb { buf = buf $0 "\n"; next }
    !inlist && /^- / { inlist = 1 }
    inlist { if ($0 ~ /^- / || $0 ~ /^[ \t]+[^ \t]/) { buf = buf $0 "\n"; next } print buf; done = 1; exit }
    $0 ~ /^[ \t]*$/ { buf = buf $0 "\n"; next }
    { exit }
    END { if (!done && inlist) print buf }
  ' "$1" 2>/dev/null || true
}

# 「子代理报告」：代码块外以 子代理报告： 开头的行，必须恰好一行
para_report() {
  local lines
  lines="$(awk "$MD_CB_AWK"'!cb && index($0, "子代理报告：") == 1' "$1" 2>/dev/null || true)"
  if [[ -n "$lines" && "$(printf '%s\n' "$lines" | wc -l | tr -d ' ')" -eq 1 ]]; then printf '%s\n' "$lines"; fi
}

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
check 子代理报告 para_report revise git-push prototype test-webview

echo "[子代理说明的「后台进程」一节逐字一致]"
AG="$ROOT/plugins/bb-spec-workflow/agents"
bg_section() { md_section "$AG/$1.md" '## 后台进程' '^## '; }
bg_ref="$(bg_section code-investigator)"
if [[ -z "$bg_ref" ]]; then fail "「后台进程」在 code-investigator.md 找不到"; fi
for a in code-investigator impl-engineer prd-reviewer pre-reviewer test-engineer webview-test-runner; do
  got="$(bg_section "$a")"
  if [[ -z "$got" ]]; then fail "「后台进程」在 ${a}.md 找不到"; continue; fi
  if [[ -z "$bg_ref" ]]; then continue; fi
  if [[ "$got" == "$bg_ref" ]]; then pass; else fail "「后台进程」${a}.md 和 code-investigator.md 不一致"; fi
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
