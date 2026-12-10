#!/usr/bin/env bash
# test-webview 和 test-api 的用例格式文档，代码块都能按 Markdown 规则正确开闭
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
DOCS=(
  "$ROOT/plugins/bb-spec-workflow/skills/test-webview/references/webview-testcase-format.md"
  "$ROOT/plugins/bb-spec-workflow/skills/test-api/references/api-testcase-format.md"
)
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

for DOC in "${DOCS[@]}"; do
  name="$(basename "$DOC")"

  echo "[${name}：文件结尾不在代码块里]"
  open_at_end="$(awk "$MD_CB_AWK"'END { print (fence > 0) ? "open" : "closed" }' "$DOC")"
  if [[ "$open_at_end" == closed ]]; then pass; else fail "${name} 结尾还有没关上的代码块"; fi

  echo "[${name}：「## JSON 流字段约定」是代码块外的真标题]"
  if [[ -n "$(md_line "$DOC" '## JSON 流字段约定' exact)" ]]; then pass; else fail "${name} 代码块外找不到「## JSON 流字段约定」"; fi

  echo "[${name}：示例里的「## 如何验收」在示例代码块里]"
  outside="$(md_grep_n "$DOC" '^## 如何验收')"
  if [[ -z "$outside" ]]; then pass; else fail "${name} 的「## 如何验收」跑到了代码块外：$outside"; fi
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
