#!/usr/bin/env bash
# /prd 技术方案讨论规则校验：tech-discussion.md 的原文、SKILL 步骤 5b、模板、AGENTS.md 查询规矩、完成简报
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
# shellcheck source=lib/md.sh
source "$ROOT/tests/lib/md.sh"
PRD_DIR="$ROOT/plugins/bb-spec-workflow/skills/prd"
SKILL="$PRD_DIR/SKILL.md"
TD="$PRD_DIR/references/tech-discussion.md"
TPL="$PRD_DIR/references/templates.md"
WF="$PRD_DIR/references/write-files.md"
AGENTS="$ROOT/AGENTS.md"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has_in() {
  local label="$1" text="$2" content="$3"
  if grep -qF -- "$text" <<<"$content"; then pass; else fail "${label} 缺少：${text}"; fi
}

has() {
  local file="$1" text="$2"
  if [[ ! -r "$file" ]]; then fail "读不到 ${file}"; return; fi
  if grep -qF -- "$text" "$file"; then pass; else fail "${file#"$ROOT"/} 缺少：${text}"; fi
}

lacks() {
  local file="$1" text="$2"
  if [[ ! -r "$file" ]]; then fail "读不到 ${file}"; return; fi
  if grep -qF -- "$text" "$file"; then fail "${file#"$ROOT"/} 不应含：${text}"; else pass; fi
}

lacks_dir() {
  local text="$1" rc=0
  grep -rqF -- "$text" "$PRD_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "prd 目录不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${PRD_DIR}" ;;
  esac
}

echo "[tech-discussion.md]"
has "$TD" '## 用词'
for t in '需求已经对齐。写 PRD 之前，下面 N 项技术决策要你来定：技术选型 X 项、算法 Y 项。' \
  '标「新技术」的候选是项目里原来没有的，它下面带着七项说明；你在弹窗里选它，就是同意引入它。' \
  '一个弹窗最多问 4 项，所以分 K 批问：' '<这一项>用哪个？' '新技术，选它就是同意引入。' \
  '第 K 批（第 a–b 项）已经选完。接着问第 K+1 批（第 c–d 项）。' '<这一项>用 <X> 吗？' \
  '「不用，我来指定」' '第 N 项「<名字>」你想用什么？' '你指定的：<名字>（新技术）' '（你写的）' \
  '选了 AI 推荐的候选' '## 技术决策清单（N 项，随 PRD 一起写进 TECH.md）' \
  '/plan 和 /exec 引入新技术以这 N 项为界。' '表、接口、数据格式、配置的每个字段，到 /plan 再逐个请你确认。' \
  '下一步：落盘 PRD 和 TECH.md' '这次没有引入新技术。' '不得画成表格' \
  '项目里已在用、本需求不改的技术不列' '每项列出候选方案和我的推荐。' 'N 项放在一个弹窗里问完。' \
  '候选 A：<名字>（新技术） ✅ 推荐' '推荐理由：<为什么是它>' '新技术七项：' '现有手段为什么不够：' \
  '替代方案为什么不选：' '版本策略：<最新稳定版 / 最新 LTS>' \
  '不按 `version-policy` 的「批准方式」另弹"同意/不同意"窗' \
  '第 N 项「<名字>」你写的是：<原话>。' '来源写「用户点名」' \
  '新技术：选它时已同意引入，七项说明一起写进 TECH.md' '这次同意引入的新技术（N 项）：' \
  '- PRD 目录下的 TECH.md：各项的候选、推荐、定下的和决策人' \
  '- ARCHITECTURE.md「技术栈和算法」一节：现在在用的，只写名字' \
  '选了列出但没推荐的候选、写了候选之外的   → 用户指定'; do
  has "$TD" "$t"
done
lacks "$TD" '**'

echo "[tech-discussion.md 列哪些：没有技术决策]"
LIST="$(md_section "$TD" '## 列哪些')"
none_line="$(grep -F -- '没有任何技术决策' <<<"$LIST" | head -1 || true)"
if [[ -z "$none_line" ]]; then fail '「列哪些」一节缺少「没有任何技术决策」分支'
else
  has_in '「列哪些」没有技术决策分支' '不弹窗' "$none_line"
  has_in '「列哪些」没有技术决策分支' '不建 TECH.md' "$none_line"
fi

echo "[tech-discussion.md 用户写了候选之外的]"
OWN="$(md_section "$TD" '## 用户写了候选之外的')"
new_branch="$(awk '/^写的是项目里没有的新技术/ { f = 1; next } /^写的是项目里已在用/ { f = 0 } f' <<<"$OWN")"
used_branch="$(grep -F -- '写的是项目里已在用的技术' <<<"$OWN" || true)"
if [[ -z "$new_branch" ]]; then fail '「用户写了候选之外的」一节缺少新技术分支'
else
  has_in '新技术分支' '只把这一项再弹窗问一次' "$new_branch"
  if grep -qF -- '直接记下' <<<"$new_branch"; then fail '新技术分支不应写「直接记下」'; else pass; fi
fi
if [[ -z "$used_branch" ]]; then fail '「用户写了候选之外的」一节缺少已在用技术或算法分支'
else
  has_in '已在用技术或算法分支' '一种算法做法' "$used_branch"
  has_in '已在用技术或算法分支' '直接记下' "$used_branch"
  if grep -qF -- '弹窗' <<<"$used_branch"; then fail '已在用技术或算法分支不应再弹窗'; else pass; fi
fi

echo "[tech-discussion.md 从别的流程调用]"
CALL="$(md_section "$TD" '## 从别的流程调用')"
has_in '「从别的流程调用」一节' '${CLAUDE_PLUGIN_ROOT}/skills/prd/references/templates.md' "$CALL"
if grep -qF -- '按 `references/templates.md`' <<<"$CALL"; then fail '「从别的流程调用」一节不应含：按 `references/templates.md`'; else pass; fi

echo "[prd/SKILL.md 步骤 5b]"
has "$SKILL" '### 步骤 5b：技术方案讨论'
l5=$(md_line "$SKILL" '### 步骤 5：方案质检')
l5b=$(md_line "$SKILL" '### 步骤 5b：技术方案讨论')
l6=$(md_line "$SKILL" '### 步骤 6：确认落盘现场')
if [[ -n "$l5" && -n "$l5b" && -n "$l6" && "$l5" -lt "$l5b" && "$l5b" -lt "$l6" ]]; then pass; else fail "步骤 5b 不在步骤 5 与步骤 6 之间（${l5:-无}/${l5b:-无}/${l6:-无}）"; fi
has_in '步骤 5b 一节' 'references/tech-discussion.md' "$(md_section "$SKILL" '### 步骤 5b：技术方案讨论')"
has "$SKILL" '质检通过后进步骤 5b。'
has "$SKILL" '每条标决策人「用户指定」或「用户采纳 AI 建议」'
lacks "$SKILL" '质检通过后直接进步骤 6 落盘。'

echo "[templates.md 与 AGENTS.md]"
for t in '## `TECH.md`' '## 数据结构' '- 取代：<PRD 目录名> 的「<决策项名字>」' \
  '— <用户指定 / 用户采纳 AI 建议>' '该 PRD 目录的 TECH.md（存在时）'; do
  has "$TPL" "$t"
done
has "$AGENTS" '该 PRD 目录的 TECH.md（存在时）'
has "$AGENTS" '读「非目标」「决策记录」和 TECH.md（存在时）'

echo "[templates.md TECH.md 一节]"
TECH_SEC="$(md_section "$TPL" '## `TECH.md`')"
for t in '- 用户的理由：<用户说了才写>' '- 推荐理由：<…>' '- 新技术七项：'; do has_in 'TECH.md 一节' "$t" "$TECH_SEC"; done
for t in '## 约束' '## 验收'; do
  if grep -qF -- "$t" <<<"$TECH_SEC"; then fail "TECH.md 一节不应含：${t}"; else pass; fi
done

echo "[write-files.md 弹窗与简报]"
has "$WF" '| 已阅读，通过并执行（标推荐） | 提交 PRD，然后自动跑 /plan → /exec → /doc-update；plan 里新增或修改表结构、接口、数据格式、配置时请你逐字段确认一次，要用 TECH.md 以外的技术或算法、遇到设计判断时也会停下问你 | 进步骤 10 |'
has "$WF" '- 技术决策：<N 项，写在 <TECH.md 的完整路径> / 本需求没有技术决策>'
has "$WF" '没有技术决策不建'
has "$WF" '改的是技术决策时，按 references/tech-discussion.md 重问这一项，同步改 TECH.md，决策人重新判定'
lacks_dir '要引入新技术时先问你'

echo "[tech-discussion.md：只供 /prd、/plan、/revise 调用]"
has_in "tech-discussion.md 第 1 行" '/plan、/revise 遇到 TECH.md 以外的技术或算法时' "$(head -n 1 "$TD")"
call_sec="$(md_section "$TD" '## 从别的流程调用')"
has_in "「从别的流程调用」一节" '/plan、/revise 发现要用 TECH.md 以外的技术或算法时' "$call_sec"
has_in "「从别的流程调用」一节" '继续<写 plan / 修复>' "$call_sec"
lacks "$TD" '/plan、/exec、/revise'

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
