#!/usr/bin/env bash
# 技术决策留痕规则校验：exec 收尾把技术变更搬进 TECH.md、中途新技术写 TECH.md、revise 改技术先确认、新技术表来源是 TECH.md
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
WF="$ROOT/plugins/bb-spec-workflow"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local file="$1" text="$2"
  if grep -qF -- "$text" "$file" 2>/dev/null; then pass; else fail "${file#"$ROOT"/} 缺少：${text}"; fi
}

lacks() {
  local file="$1" text="$2"
  local rc=0
  grep -qF -- "$text" "$file" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "${file#"$ROOT"/} 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${file}" ;;
  esac
}

EXEC="$WF/skills/exec/SKILL.md"
IMPL="$WF/agents/impl-engineer.md"
TEST="$WF/agents/test-engineer.md"
VP="$ROOT/plugins/bb-spec-core/skills/version-policy/SKILL.md"
FBT="$WF/skills/revise/references/fix-by-type.md"
REVISE="$WF/skills/revise/SKILL.md"

echo "[exec：新技术边界来自 TECH.md]"
for t in '本分支 PRD 的 TECH.md 里定下的新技术之外的新技术' \
  '| 新技术表（TECH.md 里定下的新技术，如有） | ✅ | ✅ | ❌ |' \
  '先写进本分支 TECH.md「技术选型」（不存在就按 /prd 的 TECH.md 模板新建）' '本步骤写过的 TECH.md'; do
  has "$EXEC" "$t"
done

echo "[exec：收尾把技术变更搬进 TECH.md]"
MOVE='上一行写着「决策人：…」的代码块原文搬进本次 PRD 的 TECH.md「数据结构」一节'
for t in "$MOVE" '把 doc-update 改动、TECH.md 与 plan 删除做一次本地 commit' \
  '没有「决策人：」行的内容不搬），再读出 PROGRESS.md「重试与自修」「无关发现」两区，再 `git rm -r` 删除本主题 plan 目录'; do
  has "$EXEC" "$t"
done

echo "[plugins 下不再有「新增技术」表]"
while IFS= read -r f; do
  for t in '「新增技术」' '新增技术表'; do lacks "$f" "$t"; done
done < <(find "$ROOT/plugins" -type f -name '*.md' ! -name 'GLOSSARY*' | sort)

echo "[子代理：新技术表]"
for f in "$IMPL" "$TEST"; do
  for t in '「新技术表」' '没有这张表就一项都不能引入'; do has "$f" "$t"; done
done

echo "[version-policy：TECH.md 是批准来源]"
for t in '- **TECH.md**：' '用户在弹窗里选中它就是同意引入，不另弹本节的窗' \
  '已在本分支 PRD 的 TECH.md 里定下的项 → 已批准' '上面 N 项新技术，你同意引入吗？'; do
  has "$VP" "$t"
done

echo "[revise：改技术先确认，决策写进 TECH.md]"
for t in '新技术表（如有）' '选定的写进本分支 TECH.md「技术选型」' \
  '先按 /plan 步骤 8 的逐字段简报和弹窗请用户确认，确认前不改这些文件' \
  '/revise 改了：<改了什么>' 'tech-discussion.md'; do
  has "$FBT" "$t"
done
has "$FBT" 'TECH.md 不存在就按 /prd 的 TECH.md 模板新建，没有对应项就新加一项'
has "$FBT" '修复要用 TECH.md 以外的技术（判定按 `version-policy` skill）时，按 `${CLAUDE_PLUGIN_ROOT}/skills/prd/references/tech-discussion.md`「从别的流程调用」请用户选定'
algo_line="$(grep -F -- '算法：' "$FBT" | head -1 || true)"
if [[ -z "$algo_line" ]]; then fail "fix-by-type 缺少「算法：」一段"
else
  for t in '「从别的流程调用」请用户选定，写进本分支 TECH.md' '本分支没有 PRD 时写进 commit 正文「决策」段'; do
    if grep -qF -- "$t" <<<"$algo_line"; then pass; else fail "fix-by-type「算法」一段缺少：${t}"; fi
  done
fi
has "$FBT" '同样按它请用户选定，不进归因'
lacks "$FBT" '先停下按新技术清单列出、弹窗请用户批准'
has "$REVISE" '记进它的「决策记录」，每条标决策人'

echo "[GLOSSARY：技术决策术语]"
GLOSSARY="$ROOT/.bb-spec/docs/prd/GLOSSARY.md"
has "$GLOSSARY" '| tech-decision |'
has "$GLOSSARY" '| tech-doc |'
has "$GLOSSARY" '新技术在 /prd「技术方案讨论」里选定'

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
