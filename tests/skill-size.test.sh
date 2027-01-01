#!/usr/bin/env bash
# 各 skill 文件的字节上限，以及搬到 references/ 的内容与正文的对应关系
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
SK="$ROOT/plugins/bb-spec-workflow/skills"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

SKILLS=(git-push prd revise)

echo "[references 目录有 .md 文件，每个第一行以「> 用在 /」开头]"
for s in "${SKILLS[@]}"; do
  refs=()
  for r in "$SK/$s"/references/*.md; do
    if [[ -f "$r" ]]; then refs+=("$r"); fi
  done
  if [[ "${#refs[@]}" -gt 0 ]]; then pass; else fail "$s/references/ 下没有 .md 文件"; continue; fi
  for r in "${refs[@]}"; do
    first="$(head -n1 "$r")"
    if [[ "$first" == '> 用在 /'* ]]; then pass; else fail "$s/references/$(basename "$r") 第一行不是以「> 用在 /」开头"; fi
  done
done

echo "[正文指到的 references 路径都存在]"
for s in "${SKILLS[@]}"; do
  f="$SK/$s/SKILL.md"
  paths="$(grep -o 'references/[A-Za-z0-9._-]*\.md' "$f" 2>/dev/null | sort -u || true)"
  if [[ -z "$paths" ]]; then fail "$s/SKILL.md 没有指向 references/ 的路径"; continue; fi
  while IFS= read -r p; do
    if [[ -f "$SK/$s/$p" ]]; then pass; else fail "$s/SKILL.md 指向的 $p 不存在"; fi
  done <<<"$paths"
done

echo "[每个 references 文件名都在正文里出现]"
for s in "${SKILLS[@]}"; do
  for r in "$SK/$s"/references/*.md; do
    [[ -f "$r" ]] || continue
    b="$(basename "$r")"
    if grep -qF -- "$b" "$SK/$s/SKILL.md" 2>/dev/null; then pass; else fail "$s/SKILL.md 没有提到 $b"; fi
  done
done

echo "[正文含「走到这一步先读」]"
for s in "${SKILLS[@]}"; do
  if grep -qF -- '走到这一步先读' "$SK/$s/SKILL.md" 2>/dev/null; then pass; else fail "$s/SKILL.md 缺少：走到这一步先读"; fi
done

echo "[正文仍含核心段落标题]"
has_skill() {
  local s="$1" text="$2"
  if grep -qF -- "$text" "$SK/$s/SKILL.md" 2>/dev/null; then pass; else fail "$s/SKILL.md 缺少：${text}"; fi
}
has_skill git-push '## 不得做的操作'
has_skill prd '## 核心原则'
has_skill revise '## 核心原则'
has_skill revise '## 三类归因'

echo "[exec 大小与用词]"
E="$SK/exec/SKILL.md"
n="$(wc -c <"$E" | tr -d ' ')"
if [[ "$n" -le 22000 ]]; then pass; else fail "exec/SKILL.md ${n} 字节 > 22000"; fi
for t in '**执行组**' '**本 plan 测试**' '**表外新技术**' '**细节文件目录**' '应 = 必须做；不得 = 禁止做；可 = 允许做'; do
  has_skill exec "$t"
done
OUT="$(awk "$MD_CB_AWK"'!cb && /^## 用词/{s=1;next} !cb && /^#+ /{s=0} !s' "$E")"
if grep -qE '必须|禁止|禁|§|依第 ?[0-9一二三四五六七八九十百]+ ?条' <<<"$OUT"; then fail "exec/SKILL.md「用词」外有禁用词"; else pass; fi

echo "[prd 正文保留的总览段落]"
for t in '## 四样东西各管什么' '一条约束放哪：'; do
  has_skill prd "$t"
done

echo "[正文仍含前三份需求加的段落标题]"
for t in '子代理报告：' '跑脚本（测试、构建、类型检查、审查）：'; do has_skill git-push "$t"; done
has_skill prd '调查交给子代理：'
for t in '子代理报告：' '调查交给子代理：' '跑脚本（测试、构建、类型检查、审查）：'; do has_skill revise "$t"; done

# 只读 SKILL.md：从以 $2 开头的标题行到下一个同级或更高级标题之前（不含）
skill_section() {
  md_section "$SK/$1/SKILL.md" "$2"
}

section_has() {
  local s="$1" head="$2" text="$3" body
  body="$(skill_section "$s" "$head")"
  if [[ -z "$body" ]]; then fail "$s/SKILL.md 找不到标题：${head}"; return; fi
  if printf '%s\n' "$body" | grep -F -- "$text" >/dev/null; then pass; else fail "$s/SKILL.md「${head}」一节缺少：${text}"; fi
}

echo "[先读提示放在对应步骤]"
section_has prd '### 步骤 7：落盘' 'references/write-files.md'
section_has prd '### 步骤 7：落盘' 'references/templates.md'
section_has prd '### 步骤 0：读取配置 + 现状扫描' 'references/repo-layout.md'
section_has prd '### 步骤 5b：技术方案讨论' '走到这一步先读 `references/tech-discussion.md`'
section_has revise '### 步骤 3' 'references/fix-by-type.md'
has_skill git-push 'references/ocr-review.md'

# 每项是「步骤标题|这一步的关键句」；关键句必须在这一步自己的小节里
PRD_STEPS=(
  '### 步骤 0：读取配置 + 现状扫描|重叠判定：'
  '### 步骤 1：意图定性|用一句话复述要解决的问题'
  '### 步骤 2：质疑（对用户可见）|有没有更便宜的替代'
  '### 步骤 3：澄清与发散|怎么呈现选项：'
  '### 步骤 4：收敛与拆解|钉死目标与非目标'
  '### 步骤 5：方案质检|是否可证伪'
)

echo "[prd 步骤 0 到 5 的关键句在各自小节里]"
for e in "${PRD_STEPS[@]}"; do
  section_has prd "${e%%|*}" "${e#*|}"
done

echo "[prd 步骤 1 到 5 的小节里没有先读提示]"
for e in "${PRD_STEPS[@]:1}"; do
  head="${e%%|*}"
  body="$(skill_section prd "$head")"
  if [[ -z "$body" ]]; then fail "prd/SKILL.md 找不到标题：${head}"; continue; fi
  if printf '%s\n' "$body" | grep -F -- '走到这一步先读' >/dev/null; then
    fail "prd/SKILL.md「${head}」一节不应出现：走到这一步先读"
  else
    pass
  fi
done

echo "[revise 不单独拆短文件]"
for n in verify.md route.md agent-isolation.md; do
  if [[ -e "$SK/revise/references/$n" ]]; then fail "revise/references/$n 不应存在"; else pass; fi
done

echo "[revise 正文保留每次必走的内容]"
has_skill revise '流程归属判定'
has_skill revise '写完简报后删掉 `${CACHE_DIR}/reports/` 下本次产生的细节文件'

echo "[fix-by-type.md 讲信息隔离]"
fbt="$SK/revise/references/fix-by-type.md"
if grep -qF -- '信息隔离' "$fbt" 2>/dev/null || grep -qF -- '隔离矩阵' "$fbt" 2>/dev/null; then pass; else fail "revise/references/fix-by-type.md 缺少：信息隔离 或 隔离矩阵"; fi

echo "[fix-by-type.md 隔离表和派工清单与 exec 隔离矩阵一致]"
iso="$(md_section "$fbt" '## Agent 隔离规则')"
test_row="$(grep -F -- '| Test Agent |' <<<"$iso" || true)"
impl_row="$(grep -F -- '| Impl Agent |' <<<"$iso" || true)"
for pair in "Test Agent:$test_row" "Impl Agent:$impl_row"; do
  who="${pair%%:*}"; row="${pair#*:}"
  col_visible="$(awk -F'|' '{ gsub(/^[ \t]+|[ \t]+$/, "", $3); print $3 }' <<<"$row")"
  col_hidden="$(awk -F'|' '{ gsub(/^[ \t]+|[ \t]+$/, "", $4); print $4 }' <<<"$row")"
  if grep -qF -- '新技术表' <<<"$col_visible"; then pass; else fail "fix-by-type.md 隔离表 ${who} 行「可见」列缺少：新技术表"; fi
  if grep -qF -- '新技术表' <<<"$col_hidden"; then fail "fix-by-type.md 隔离表 ${who} 行「不可见」列不应含：新技术表"; else pass; fi
done
impl_dispatch="$(md_section "$fbt" '#### 3a.' | grep -F -- 'bb-spec-workflow:impl-engineer' || true)"
if grep -qF -- '成品定义（如有）' <<<"$impl_dispatch"; then pass; else fail "fix-by-type.md 3a 派 impl-engineer 的 prompt 缺少：成品定义（如有）"; fi

echo "[doc-update 回归校验栏名与完成简报一致]"
du="$SK/doc-update/SKILL.md"
if grep -qF -- '修不了列入简报「待用户后续处理」' "$du" 2>/dev/null; then pass; else fail "doc-update/SKILL.md 回归校验缺少：修不了列入简报「待用户后续处理」"; fi
if grep -q -- '^- 待用户后续处理：' "$du" 2>/dev/null; then pass; else fail "doc-update/SKILL.md 完成简报模板缺少：- 待用户后续处理："; fi
if grep -qF -- '修不了列入简报「待处理」' "$du" 2>/dev/null; then fail "doc-update/SKILL.md 回归校验不应含：修不了列入简报「待处理」"; else pass; fi

echo "[无关发现清单模板小标题不加粗]"
for f in "$SK/revise/references/unrelated-findings.md" "$SK/git-push/references/unrelated-findings.md"; do
  for t in '能在当前分支修的' '要另开需求的'; do
    if grep -qxF -- "$t" "$f" 2>/dev/null; then pass; else fail "$(basename "$(dirname "$(dirname "$f")")")/references/unrelated-findings.md 缺少不加粗的小标题行：$t"; fi
    if grep -qxF -- "**$t**" "$f" 2>/dev/null; then fail "$(basename "$(dirname "$(dirname "$f")")")/references/unrelated-findings.md 不应含加粗小标题：**$t**"; else pass; fi
  done
done

echo "[ocr-review.md 各节与「时机」同级]"
ocr="$SK/git-push/references/ocr-review.md"
for h in 核实与定级 输出 用户勾选 修复 收尾; do
  if [[ -n "$(md_line "$ocr" "## $h" exact)" ]]; then pass; else fail "ocr-review.md 缺少二级标题：## $h"; fi
  if [[ -n "$(md_line "$ocr" "### $h" exact)" ]]; then fail "ocr-review.md 不应有三级标题：### $h"; else pass; fi
done
if [[ "$(md_grep_n "$ocr" '^#+ ' | sed -n 2p | cut -d: -f2-)" == '## 时机' ]]; then pass; else fail "ocr-review.md「用词」之后第一个标题不是：## 时机"; fi

echo "[git-push 正文不含已搬走的核实规则]"
if grep -qF -- '照下面的规则逐条读代码核实' "$SK/git-push/SKILL.md" 2>/dev/null; then fail "git-push/SKILL.md 不应含：照下面的规则逐条读代码核实"; else pass; fi

echo "[references 每个文件不小于 600 字节]"
for s in "${SKILLS[@]}"; do
  for r in "$SK/$s"/references/*.md; do
    [[ -f "$r" ]] || continue
    n="$(wc -c <"$r" | tr -d ' ')"
    if [[ "$n" -ge 600 ]]; then pass; else fail "$s/references/$(basename "$r") 只有 ${n} 字节，不足 600"; fi
  done
done

echo "[字节上限]"
LIMITS=(
  "bb-spec-core/skills/code-constraints/SKILL.md|11000"
  "bb-spec-core/skills/silent-testing/SKILL.md|5900"
  "bb-spec-core/skills/git-workflow/SKILL.md|8400"
  "bb-spec-core/skills/tdd-workflow/SKILL.md|2100"
  "bb-spec-core/skills/version-policy/SKILL.md|8600"
  "bb-spec-frontend/skills/frontend-constraints/SKILL.md|1700"
  "bb-spec-frontend/skills/vue-constraints/SKILL.md|6500"
  "bb-spec-backend/skills/api-design/SKILL.md|2400"
  "bb-spec-backend/skills/auth-constraints/SKILL.md|8300"
  "bb-spec-backend/skills/authz-constraints/SKILL.md|4800"
  "bb-spec-backend/skills/config-constraints/SKILL.md|5100"
  "bb-spec-backend/skills/database-constraints/SKILL.md|3100"
  "bb-spec-backend/skills/golang-constraints/SKILL.md|7400"
  "bb-spec-backend/skills/golang-testing/SKILL.md|4900"
  "bb-spec-backend/skills/observability-constraints/SKILL.md|6900"
  "bb-spec-backend/skills/service-constraints/SKILL.md|3000"
  "bb-spec-workflow/skills/doc-update/SKILL.md|13000"
  "bb-spec-workflow/skills/git-push/SKILL.md|11600"
  "bb-spec-workflow/skills/git-push/references/branch.md|2000"
  "bb-spec-workflow/skills/git-push/references/cleanup.md|3800"
  "bb-spec-workflow/skills/git-push/references/create-pr.md|2500"
  "bb-spec-workflow/skills/git-push/references/gh-account.md|2800"
  "bb-spec-workflow/skills/git-push/references/handle-pr.md|5700"
  "bb-spec-workflow/skills/git-push/references/ocr-review.md|4700"
  "bb-spec-workflow/skills/git-push/references/pre-review.md|6100"
  "bb-spec-workflow/skills/git-push/references/unrelated-findings.md|2800"
  "bb-spec-workflow/skills/plan/SKILL.md|19500"
  "bb-spec-workflow/skills/prd/SKILL.md|16700"
  "bb-spec-workflow/skills/prd/references/repo-layout.md|1900"
  "bb-spec-workflow/skills/prd/references/tech-discussion.md|7300"
  "bb-spec-workflow/skills/prd/references/source-import.md|7500"
  "bb-spec-workflow/skills/prd/references/templates.md|6000"
  "bb-spec-workflow/skills/prd/references/write-files.md|6300"
  "bb-spec-workflow/skills/quiz/SKILL.md|12000"
  "bb-spec-workflow/skills/quiz/references/asking.md|15800"
  "bb-spec-workflow/skills/quiz/references/question-list.md|11900"
  "bb-spec-workflow/skills/revise/SKILL.md|12000"
  "bb-spec-workflow/skills/revise/references/brief.md|3100"
  "bb-spec-workflow/skills/revise/references/collect.md|1200"
  "bb-spec-workflow/skills/revise/references/diagnose.md|5900"
  "bb-spec-workflow/skills/revise/references/fix-by-type.md|8700"
  "bb-spec-workflow/skills/revise/references/locate.md|4200"
  "bb-spec-workflow/skills/revise/references/unrelated-findings.md|2900"
  "bb-spec-workflow/skills/git-clone/SKILL.md|8300"
  "bb-spec-workflow/skills/prototype/SKILL.md|9700"
  "bb-spec-workflow/skills/test-api/SKILL.md|12700"
  "bb-spec-workflow/skills/test-api/references/api-testcase-format.md|8300"
  "bb-spec-workflow/skills/test-api/references/runner-ts-template.md|11400"
  "bb-spec-workflow/skills/test-api/references/test-only-endpoints.md|9200"
  "bb-spec-workflow/skills/test-webview/SKILL.md|13200"
  "bb-spec-workflow/skills/test-webview/references/webview-testcase-format.md|5300"
  "bb-spec-workflow/agents/code-investigator.md|4500"
  "bb-spec-workflow/agents/impl-engineer.md|7900"
  "bb-spec-workflow/agents/prd-reviewer.md|9800"
  "bb-spec-workflow/agents/pre-reviewer.md|8200"
  "bb-spec-workflow/agents/prototype-designer.md|34000"
  "bb-spec-workflow/agents/script-runner.md|5100"
  "bb-spec-workflow/agents/test-engineer.md|7300"
  "bb-spec-workflow/agents/webview-test-runner.md|9800"
)
for e in "${LIMITS[@]}"; do
  rel="plugins/${e%%|*}"
  limit="${e#*|}"
  if [[ ! -r "$ROOT/$rel" ]]; then fail "读不到 $rel"; continue; fi
  n="$(wc -c <"$ROOT/$rel" | tr -d ' ')"
  if [[ "$n" -le "$limit" ]]; then pass; else fail "$rel 是 ${n} 字节，超过 ${limit}"; fi
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
