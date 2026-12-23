#!/usr/bin/env bash
# git-push 推送前理解检查规则校验：4.4 节位置、quiz 调用与结论处理、重考、PR 描述、多仓库、清理题目清单、description
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
GIT_PUSH="$ROOT/plugins/bb-spec-workflow/skills/git-push/SKILL.md"
CLEANUP="$ROOT/plugins/bb-spec-workflow/skills/git-push/references/cleanup.md"
PASS=0
FAIL=0

# shellcheck source=lib/md.sh
source "$ROOT/tests/lib/md.sh"

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local text="$1"
  if [[ ! -r "$GIT_PUSH" ]]; then fail "读不到 ${GIT_PUSH}"; return; fi
  if grep -rqF -- "$text" "$(dirname "$GIT_PUSH")" 2>/dev/null; then pass; else fail "git-push 缺少：${text}"; fi
}

lacks() {
  local text="$1"
  if [[ ! -r "$GIT_PUSH" ]]; then fail "读不到 ${GIT_PUSH}"; return; fi
  if grep -rqF -- "$text" "$(dirname "$GIT_PUSH")" 2>/dev/null; then fail "git-push 不应含：${text}"; else pass; fi
}

echo "[4.4 节标题与顺序]"
if [[ ! -r "$GIT_PUSH" ]]; then
  fail "读不到 ${GIT_PUSH}"
else
  l43="$(md_line "$GIT_PUSH" '## 4.3 ')"
  l44="$(md_line "$GIT_PUSH" '## 4.4 推送前理解检查' exact)"
  l45="$(md_line "$GIT_PUSH" '## 4.5 ')"
  if [[ -n "$l44" ]]; then pass; else fail "SKILL.md 缺少标题 ## 4.4 推送前理解检查"; fi
  if [[ -n "$l43" && -n "$l44" && -n "$l45" && "$l43" -lt "$l44" && "$l44" -lt "$l45" ]]; then pass; else fail "4.3、4.4、4.5 标题应按顺序出现（${l43:-无}/${l44:-无}/${l45:-无}）"; fi
fi

echo "[调用 quiz 与结论处理]"
for t in '参数 `--push --base <步骤 4 选定的基线>`' '理解检查结论：停下' '理解检查结论：放行' '测试失败时不做这一步'; do
  has "$t"
done

echo "[4.4 之后改动的重考]"
for t in '--only-changed' '4.5.2 修违规或补测试缺口、4.6 处理无关发现'; do
  has "$t"
done

echo "[PR 描述]"
for t in '推送前理解检查：通过（3/3）' '撤回偏差 1 处：'; do
  has "$t"
done
lacks '通过（10/25）'

echo "[多仓库工作区]"
for t in '4.4 理解检查等所有仓库都跑完 4.3 后只做一次' '4.5.3 开头的重考同样等所有仓库都修完后只做一次' \
  '等所有仓库的 4.5.2、4.6 修复都做完后只重考一次'; do
  has "$t"
done

echo "[重考的跳过条件]"
has '4.4 的结果是「已跳过」或「没有可出的题」时不重考，结果行保持不变'

echo "[按节检查]"
PRE_REVIEW="$ROOT/plugins/bb-spec-workflow/skills/git-push/references/pre-review.md"
section_has() {
  local file="$1" start="$2" text="$3"
  if [[ ! -r "$file" ]]; then fail "读不到 ${file}"; return; fi
  if md_section "$file" "$start" | grep -qF -- "$text"; then pass; else fail "${file##*/} 的「${start}」节缺少：${text}"; fi
}
section_has "$GIT_PUSH" '## 4.4 推送前理解检查' '不做 4.5 及之后的步骤'
section_has "$GIT_PUSH" '## 多仓库处理' '结论停下时所有仓库都不推送'
section_has "$PRE_REVIEW" '### 4.5.3' '「规范」段最后原样写 4.4 记下的理解检查结果'
section_has "$PRE_REVIEW" '### 4.5.3' '用它给出的 PR 描述行替换 4.4 记下的那几行'

echo "[修复后只考没考和没答对的]"
if grep -qF -- '它只重考出处文件被这些修复改过的核心点' "$PRE_REVIEW" 2>/dev/null; then fail "pre-review.md 不应含：它只重考出处文件被这些修复改过的核心点"; else pass; fi
if grep -qF -- '标准答案变了的才重考' "$PRE_REVIEW" 2>/dev/null; then fail "pre-review.md 不应含：标准答案变了的才重考"; else pass; fi
if grep -qF -- '它核对出处文件被这些修复改过的核心点，再只考"没考"和"没答对"的' "$PRE_REVIEW" 2>/dev/null; then pass; else fail 'pre-review.md 缺少：它核对出处文件被这些修复改过的核心点，再只考"没考"和"没答对"的'; fi
if grep -qF -- '4.5.3 开头的规则只考"没考"和"没答对"的核心点' "$GIT_PUSH" 2>/dev/null; then pass; else fail 'SKILL.md 缺少：4.5.3 开头的规则只考"没考"和"没答对"的核心点'; fi
if grep -qF -- '只重考受影响的核心点' "$GIT_PUSH" 2>/dev/null; then fail "SKILL.md 不应含：只重考受影响的核心点"; else pass; fi

echo "[合并后清理题目清单]"
CMD='rm -rf -- "<cache_dir>/quiz/<branch>"'
if [[ ! -r "$CLEANUP" ]]; then
  fail "读不到 ${CLEANUP}"
else
  n="$(grep -cF -- "$CMD" "$CLEANUP" || true)"
  if [[ "$n" -eq 2 ]]; then pass; else fail "cleanup.md 中 ${CMD} 应出现 2 次，实际 ${n} 次"; fi
  DOC='多仓库工作区在文档仓库目录下运行它取，只删一次'
  n="$(grep -cF -- "$DOC" "$CLEANUP" || true)"
  if [[ "$n" -eq 2 ]]; then pass; else fail "cleanup.md 中「${DOC}」应出现 2 次，实际 ${n} 次"; fi
  for sec in '### 普通模式' '### worktree 模式'; do
    if md_section "$CLEANUP" "$sec" | grep -qF -- "$CMD"; then pass; else fail "cleanup.md 的「${sec}」节缺少 ${CMD}"; fi
  done
fi

echo "[frontmatter description 与文件大小]"
if [[ ! -r "$GIT_PUSH" ]]; then
  fail "读不到 ${GIT_PUSH}"
else
  if awk 'NR==1 && $0=="---" {in_fm=1; next} in_fm && $0=="---" {exit} in_fm && /^description:/ {print}' "$GIT_PUSH" | grep -qF -- '调用 /quiz 做推送前理解检查'; then pass; else fail "SKILL.md frontmatter 的 description 缺少：调用 /quiz 做推送前理解检查"; fi
  size="$(wc -c < "$GIT_PUSH" | tr -d ' ')"
  if [[ "$size" -le 12000 ]]; then pass; else fail "SKILL.md 应不超过 12000 字节，实际 ${size}"; fi
fi

echo ""
echo "通过: $PASS  |  失败: $FAIL"
[[ "$FAIL" -eq 0 ]]
