#!/usr/bin/env bash
# 技术决策读取方规则校验：doc-update 的「技术栈和算法」、pre-reviewer 核对新技术、quiz 读 TECH.md
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
WF="$ROOT/plugins/bb-spec-workflow"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local file="$1" text="$2"
  if grep -qF -- "$text" "$WF/$file" 2>/dev/null; then pass; else fail "${file} 缺少：${text}"; fi
}

DOC=skills/doc-update/SKILL.md
PRE=agents/pre-reviewer.md
QL=skills/quiz/references/question-list.md

echo "[doc-update：技术栈和算法]"
for t in '## 技术栈和算法' '- 关键算法：<名字：一句话说用在哪>' \
  '「技术栈和算法」只写名字，不写版本号、字段、参数、配置值' \
  '没写到本分支 TECH.md 新定下的技术或算法' \
  'PRD 目录里的 TECH.md 是技术决策，不按约束和验收核对'; do
  has "$DOC" "$t"
done

echo "[doc-update：对照 ARCHITECTURE.md 表格]"
for t in '整份核对模块地图、关键流程、数据表、API、技术栈和算法与代码现状' \
  '或本分支 TECH.md 定下了「技术栈和算法」一节没写的技术或算法，或这一节仍写着本分支已不用的'; do
  has "$DOC" "$t"
done

echo "[doc-update：模板中节的顺序]"
tpl="$(grep -nxF '## ARCHITECTURE.md 模板' "$WF/$DOC" | head -1 | cut -d: -f1 || true)"
tpl="${tpl:-0}"
line_after() { awk -v s="$tpl" -v t="$1" 'NR > s && $0 == t { print NR; exit }' "$WF/$DOC"; }
a="$(line_after '## 整体设计')"; b="$(line_after '## 技术栈和算法')"; c="$(line_after '## 模块地图')"
if [[ -n "$a" && -n "$b" && -n "$c" && "$a" -lt "$b" && "$b" -lt "$c" ]]; then pass
else fail "模板里「技术栈和算法」应在「整体设计」之后、「模块地图」之前（${a:-无}/${b:-无}/${c:-无}）"; fi

echo "[pre-reviewer：核对新技术]"
for t in '**核对新技术**' '都应在 {prd_dirs} 下某个 TECH.md 里定下' '目录里的 TECH.md 是技术决策，不是子文档'; do
  has "$PRE" "$t"
done

echo "[quiz：读 TECH.md]"
has "$QL" '目录里有 TECH.md 时也读，它记的是技术决策，不是子需求。'

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
