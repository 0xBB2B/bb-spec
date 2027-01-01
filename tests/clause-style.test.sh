#!/usr/bin/env bash
# 条文式写法检查：含「用词」的插件文档和 REQUIRED 名单里的文件，正文只用"应/不得"，不出现禁用词（含一律、务必、绝对、任何情况下）、加粗、§、依第 N 条、第 N 节
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

REQUIRED=(
  plugins/bb-spec-core/skills/code-constraints/SKILL.md
  plugins/bb-spec-core/skills/silent-testing/SKILL.md
  plugins/bb-spec-core/skills/git-workflow/SKILL.md
  plugins/bb-spec-core/skills/tdd-workflow/SKILL.md
  plugins/bb-spec-core/skills/version-policy/SKILL.md
  plugins/bb-spec-frontend/skills/frontend-constraints/SKILL.md
  plugins/bb-spec-frontend/skills/vue-constraints/SKILL.md
  plugins/bb-spec-backend/skills/api-design/SKILL.md
  plugins/bb-spec-backend/skills/auth-constraints/SKILL.md
  plugins/bb-spec-backend/skills/authz-constraints/SKILL.md
  plugins/bb-spec-backend/skills/config-constraints/SKILL.md
  plugins/bb-spec-backend/skills/database-constraints/SKILL.md
  plugins/bb-spec-backend/skills/golang-constraints/SKILL.md
  plugins/bb-spec-backend/skills/golang-testing/SKILL.md
  plugins/bb-spec-backend/skills/observability-constraints/SKILL.md
  plugins/bb-spec-backend/skills/service-constraints/SKILL.md
  plugins/bb-spec-workflow/skills/doc-update/SKILL.md
  plugins/bb-spec-workflow/skills/git-push/SKILL.md
  plugins/bb-spec-workflow/skills/git-push/references/branch.md
  plugins/bb-spec-workflow/skills/git-push/references/cleanup.md
  plugins/bb-spec-workflow/skills/git-push/references/create-pr.md
  plugins/bb-spec-workflow/skills/git-push/references/gh-account.md
  plugins/bb-spec-workflow/skills/git-push/references/handle-pr.md
  plugins/bb-spec-workflow/skills/git-push/references/ocr-review.md
  plugins/bb-spec-workflow/skills/git-push/references/pre-review.md
  plugins/bb-spec-workflow/skills/git-push/references/unrelated-findings.md
  plugins/bb-spec-workflow/skills/plan/SKILL.md
  plugins/bb-spec-workflow/skills/prd/SKILL.md
  plugins/bb-spec-workflow/skills/prd/references/repo-layout.md
  plugins/bb-spec-workflow/skills/prd/references/source-import.md
  plugins/bb-spec-workflow/skills/prd/references/templates.md
  plugins/bb-spec-workflow/skills/prd/references/write-files.md
  plugins/bb-spec-workflow/skills/quiz/SKILL.md
  plugins/bb-spec-workflow/skills/quiz/references/asking.md
  plugins/bb-spec-workflow/skills/quiz/references/question-list.md
  plugins/bb-spec-workflow/skills/revise/SKILL.md
  plugins/bb-spec-workflow/skills/revise/references/brief.md
  plugins/bb-spec-workflow/skills/revise/references/collect.md
  plugins/bb-spec-workflow/skills/revise/references/diagnose.md
  plugins/bb-spec-workflow/skills/revise/references/fix-by-type.md
  plugins/bb-spec-workflow/skills/revise/references/locate.md
  plugins/bb-spec-workflow/skills/revise/references/unrelated-findings.md
  plugins/bb-spec-workflow/skills/git-clone/SKILL.md
  plugins/bb-spec-workflow/skills/prototype/SKILL.md
  plugins/bb-spec-workflow/skills/test-api/SKILL.md
  plugins/bb-spec-workflow/skills/test-api/references/api-testcase-format.md
  plugins/bb-spec-workflow/skills/test-api/references/runner-ts-template.md
  plugins/bb-spec-workflow/skills/test-api/references/test-only-endpoints.md
  plugins/bb-spec-workflow/skills/test-webview/SKILL.md
  plugins/bb-spec-workflow/skills/test-webview/references/webview-testcase-format.md
  plugins/bb-spec-workflow/agents/code-investigator.md
  plugins/bb-spec-workflow/agents/impl-engineer.md
  plugins/bb-spec-workflow/agents/prd-reviewer.md
  plugins/bb-spec-workflow/agents/pre-reviewer.md
  plugins/bb-spec-workflow/agents/prototype-designer.md
  plugins/bb-spec-workflow/agents/script-runner.md
  plugins/bb-spec-workflow/agents/test-engineer.md
  plugins/bb-spec-workflow/agents/webview-test-runner.md
)

# 正文里的违规行，输出 行号:内容。跳过：frontmatter、「用词」一节（到下一个任意级别标题前）、代码块、❌/✅ 开头的行；行内代码先去掉
body_violations() {
  awk "$MD_CB_AWK"'
    BEGIN {
      n = "([0-9]|一|二|三|四|五|六|七|八|九|十|百)+"
      re = "必须|禁止|禁|一律|务必|绝对|任何情况下|\\*\\*|§|依第 ?" n " ?条|第 ?" n " ?节"
    }
    NR == 1 && $0 == "---" { fm = 1; next }
    fm { if ($0 == "---") fm = 0; next }
    !cb && index($0, "## 用词") == 1 { ys = 1; next }
    !cb && /^#+ / { ys = 0 }
    ys || cb { next }
    /^[ \t]*([-*+]|[0-9]+\.)?[ \t]*(❌|✅)/ { next }
    { line = $0; gsub(/`[^`]*`/, "", line); if (line ~ re) print NR ":" $0 }
  ' "$1"
}

# 「用词」一节的文字（代码块外，从 ## 用词 行到下一个任意级别标题前）
word_section() {
  md_section "$1" '## 用词' '^#+ '
}

LIST="$(
  {
    find "$ROOT/plugins" -name '*.md' -type f | while IFS= read -r f; do
      if grep -q '^## 用词' "$f"; then echo "$f"; fi
    done
    for r in "${REQUIRED[@]}"; do echo "$ROOT/$r"; done
  } | sort -u
)"

echo "[名单里的文件有「用词」一节，且里面有 应、不得、可]"
for r in "${REQUIRED[@]}"; do
  f="$ROOT/$r"
  if [[ ! -r "$f" ]]; then fail "$r 读不到"; continue; fi
  sec="$(word_section "$f")"
  ok=1
  if [[ -z "$sec" ]]; then ok=0; else
    for w in 应 不得 可; do
      if ! printf '%s\n' "$sec" | grep -qF -- "$w"; then ok=0; fi
    done
  fi
  if [[ "$ok" -eq 1 ]]; then pass; else fail "$r 缺「用词」一节，或这一节没有同时出现 应、不得、可"; fi
done

echo "[正文没有 必须/禁止/禁、加粗、§、依第 N 条、第 N 节]"
while IFS= read -r f; do
  [[ -n "$f" ]] || continue
  [[ -r "$f" ]] || continue
  rel="${f#"$ROOT"/}"
  hits="$(body_violations "$f")"
  if [[ -z "$hits" ]]; then pass; continue; fi
  while IFS= read -r h; do
    fail "${rel}:${h%%:*}: ${h#*:}"
  done <<<"$hits"
done <<<"$LIST"

echo "[缩进代码块里的加粗和禁用词不报违规]"
INDENT_TMP="$(mktemp)"
trap 'rm -f "$INDENT_TMP"' EXIT
printf '%s\n' '## 用词' '应 = 必须做' '## 做法' '- 步骤' '   ```md' '   **加粗** 禁止' '   ```' '正文' >"$INDENT_TMP"
indent_hits="$(body_violations "$INDENT_TMP")"
if [[ -z "$indent_hits" ]]; then pass; else fail "缩进代码块里的行被报违规：${indent_hits//$'\n'/ ⏎ }"; fi
printf '%s\n' '## 做法' '- 步骤' '  ```' '**加粗**' '  ```' '**块外加粗**' >"$INDENT_TMP"
indent_hits="$(body_violations "$INDENT_TMP")"
if [[ "$indent_hits" == "6:**块外加粗**" ]]; then pass; else fail "缩进代码块外的违规应只报第 6 行，实际「${indent_hits//$'\n'/ ⏎ }」"; fi

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
