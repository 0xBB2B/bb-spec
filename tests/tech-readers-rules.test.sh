#!/usr/bin/env bash
# 技术决策读取方规则校验：doc-update 的「技术栈和算法」、pre-reviewer 核对新技术、quiz 读 TECH.md
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
WF="$ROOT/plugins/bb-spec-workflow"
PASS=0
FAIL=0

source "$(dirname "$0")/lib/md.sh"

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
tpl_block="$(md_section "$WF/$DOC" '## ARCHITECTURE.md 模板' | awk '/^```/ { n++; next } n == 1 { print NR ":" $0 }')"
if [[ -z "$tpl_block" ]]; then
  fail "doc-update 找不到「## ARCHITECTURE.md 模板」或其代码块"
else
  line_in_tpl() { awk -F: -v t="$1" '{ l = $0; sub(/^[0-9]+:/, "", l); if (l == t) { print $1; exit } }' <<<"$tpl_block"; }
  a="$(line_in_tpl '## 整体设计')"; b="$(line_in_tpl '## 技术栈和算法')"; c="$(line_in_tpl '## 模块地图')"
  if [[ -n "$a" && -n "$b" && -n "$c" && "$a" -lt "$b" && "$b" -lt "$c" ]]; then pass
  else fail "模板代码块里「技术栈和算法」应在「整体设计」之后、「模块地图」之前（${a:-无}/${b:-无}/${c:-无}）"; fi
fi

echo "[pre-reviewer：核对新技术]"
for t in '**核对新技术**' '都应在 {prd_dirs} 下某个 TECH.md 里定下' '目录里的 TECH.md 是技术决策，不是子文档'; do
  has "$PRE" "$t"
done

pre_item="$(grep -F -- '**核对新技术**' "$WF/$PRE" | head -1 || true)"
if [[ -z "$pre_item" ]]; then fail "${PRE} 缺少「核对新技术」条目"
else
  for t in '不在的 → 违规' '指向依赖文件里那一行' '{prd_dirs} 为空时跳过这一项'; do
    if grep -qF -- "$t" <<<"$pre_item"; then pass; else fail "${PRE}「核对新技术」条目缺少：${t}"; fi
  done
fi

echo "[quiz：读 TECH.md]"
has "$QL" '目录里有 TECH.md 时也读，它记的是技术决策，不是子需求。'

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
