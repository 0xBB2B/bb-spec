#!/usr/bin/env bash
# git-push 确认分支规则校验：当前窗口分支、用户点名、无分支时的处理、旧选分支规则已移除、description
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PUSH_DIR="$ROOT/plugins/bb-spec-workflow/skills/git-push"
SKILL="$PUSH_DIR/SKILL.md"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local text="$1"
  local rc=0
  grep -rqF -- "$text" "$PUSH_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) pass ;;
    1) fail "git-push skill 缺少：${text}" ;;
    *) fail "读不到 ${PUSH_DIR}" ;;
  esac
}

lacks() {
  local text="$1"
  local rc=0
  grep -rqF -- "$text" "$PUSH_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "git-push skill 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${PUSH_DIR}" ;;
  esac
}

echo "[确认分支规则]"
has '## 2. 确认分支'
has '**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）'
has '开头输出「推送分支：<分支>（用户指定）」'
has '开头输出「推送分支：<分支>（当前窗口分支）」'
has '处理过多个分支时取最后一个'
has '不用 AskUserQuestion 问推哪个分支'
has '步骤 3-8 全部在该 worktree 目录执行'

echo "[没有当前窗口分支]"
has '工作区有未提交的改动 → 先从 main 开新分支再继续'
has '输出「当前窗口没有处理过的分支，可以直接说出要推的分支名。」'
has '不新建分支、不提交、不推送'

echo "[旧规则已移除]"
lacks '列出让用户选推哪棵'
lacks '就绪 worktree'
lacks 'git rev-list --count main..<branch>'
lacks 'worktree 模式自动定位目标'

echo "[SKILL.md description]"
if [[ ! -f "$SKILL" ]]; then
  fail "读不到 ${SKILL}"
else
  desc="$(awk '/^---$/{n++; next} n==1 && /^description:/{print; exit}' "$SKILL")"
  if [[ "$desc" == *'确认分支（默认当前窗口分支，用户点名才换）'* ]]; then pass; else fail "description 缺少：确认分支（默认当前窗口分支，用户点名才换）"; fi
fi

echo "[点名参数、切换分支与 worktree 清理]"
has '参数不是已存在的目录时当分支名'
has '不把别的分支列成候选、不在输出里提到'
has '当前目录是主仓库且工作区干净 → 先 `git switch <分支>`'
has '当前目录是别的分支的 worktree），不切换、不提交、不推送'
has '**worktree 模式标志**：只要最终在 linked worktree 里执行'
has '步骤 8 按 worktree-aware 清理'
lacks '当前分支不是它就先 `git switch <分支>`'

echo "[分支已删除与清理时主仓库不在 main]"
has '都算处理过；已删掉的分支不算。'
has '本地没有就说明原因后停下'
has '主仓库不在 main 时跳过 pull'
lacks '# 回到主仓库根（已在 main）'
lacks '主仓库本就停在 main'
GW="$ROOT/plugins/bb-spec-core/skills/git-workflow/SKILL.md"
if grep -qF -- '主仓库不在 main 时跳过 pull' "$GW" && ! grep -qF -- '主仓库本就停在 main' "$GW"; then pass; else fail "git-workflow worktree 清理仍假定主仓库在 main"; fi

echo "[第 2 步规则放在 references/branch.md]"
BRANCH_MD="$PUSH_DIR/references/branch.md"
if [[ -f "$BRANCH_MD" ]] && [[ "$(head -n 1 "$BRANCH_MD")" == '> 用在 /git-push 第 2 步'* ]]; then pass; else fail "branch.md 不存在或第一行不以「> 用在 /git-push 第 2 步」开头"; fi
file_has() {
  local file="$1" text="$2" rc=0
  grep -qF -- "$text" "$file" 2>/dev/null || rc=$?
  if [[ "$rc" -eq 0 ]]; then pass; else fail "${file} 缺少：${text}"; fi
}
file_lacks() {
  local file="$1" text="$2" rc=0
  [[ -f "$file" ]] || { fail "读不到 ${file}"; return; }
  grep -qF -- "$text" "$file" 2>/dev/null || rc=$?
  if [[ "$rc" -eq 1 ]]; then pass; else fail "${file} 不应含：${text}"; fi
}
file_has "$SKILL" '走到这一步先读 `references/branch.md`（相对本 skill 目录）。'
file_has "$SKILL" '## 2. 确认分支'
file_lacks "$SKILL" '**当前窗口分支**：'
file_has "$BRANCH_MD" '**当前窗口分支**：'
file_has "$BRANCH_MD" '**worktree 模式标志**：'
if [[ -f "$SKILL" ]] && [[ "$(wc -c < "$SKILL")" -le 11000 ]]; then pass; else fail "SKILL.md 超过 11000 字节或读不到"; fi

echo "[定位现场说明不假定主仓库一定在 main]"
for f in plugins/bb-spec-workflow/skills/plan/SKILL.md plugins/bb-spec-workflow/skills/exec/SKILL.md plugins/bb-spec-workflow/skills/revise/references/locate.md; do
  file_lacks "$ROOT/$f" '始终停在 main'
  file_lacks "$ROOT/$f" '常年停在 main'
  file_has "$ROOT/$f" '通常停在 main'
done

echo ""
echo "通过: $PASS  |  失败: $FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
