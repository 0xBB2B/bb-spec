#!/usr/bin/env bash
# revise 确认修复分支规则校验：当前窗口分支、用户点名、新开分支、无分支时的处理、worktree 与切换、旧规则已移除、description
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
REVISE_DIR="$ROOT/plugins/bb-spec-workflow/skills/revise"
SKILL="$REVISE_DIR/SKILL.md"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local text="$1"
  local rc=0
  grep -rqF -- "$text" "$REVISE_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) pass ;;
    1) fail "revise skill 缺少：${text}" ;;
    *) fail "读不到 ${REVISE_DIR}" ;;
  esac
}

lacks() {
  local text="$1"
  local rc=0
  grep -rqF -- "$text" "$REVISE_DIR" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "revise skill 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${REVISE_DIR}" ;;
  esac
}

echo "[被调用时就地修]"
has '被 /exec、/git-push 调用 → 调用方已经在要修的分支目录里，就地修，跳过下面的选择'
has '用户直接运行 /revise，或由 /exec、/git-push 以外的流程（如 /test-webview）调起 → 先跑 git branch --show-current + git worktree list --porcelain，再按下面选修复分支'

echo "[当前窗口分支与用户点名]"
has '**当前窗口分支**：本次对话里 Claude 最后处理过的功能分支（main、master 以外）'
has '都算处理过；已删掉的分支不算。'
has '开头输出「修复分支：<分支>（用户指定）」；本地没有就说明原因后停下。'
has '有当前窗口分支，且问题和它的改动有关 → 在它上面修，开头输出「修复分支：<分支>（当前窗口分支）」；处理过多个分支时取最后一个。'

echo "[问题出在已合入 main 的代码]"
has '开头输出「修复分支：<新分支>（问题出在已合入 main 的代码）」'
has '有当前窗口分支时括号里写成「（问题出在已合入 main 的代码，和当前窗口分支无关）」'
has '不得直接在 main 工作区改代码'

echo "[找不到要修的分支]"
has '按顺序取第一条成立的'
has '没有当前窗口分支时输出「当前窗口没有处理过的分支，可以直接说出要修的分支名。」'
has '有当前窗口分支时输出「这个问题和当前窗口分支 <分支> 无关，main 上也没找到相关代码，可以直接说出要修的分支名。」'
has '不把别的分支列成候选、不在输出里提到，不用 AskUserQuestion 问在哪个分支修'

echo "[选分支四条规则按序编号]"
RULES_FILE="$(grep -rlF -e '1. 用户点名了分支 → ' "$REVISE_DIR" 2>/dev/null | head -n 1 || true)"
has '1. 用户点名了分支 → '
has '2. 有当前窗口分支，且问题和它的改动有关 → '
has '3. 问题出在 main 上已合入的代码里 → '
has '4. 都不成立 → '
if [[ -z "$RULES_FILE" ]]; then
  fail "revise 目录里找不到含「1. 用户点名了分支 → 」的文件"
else
  n1="$(grep -nF -m1 -- '1. 用户点名了分支 → ' "$RULES_FILE" | cut -d: -f1 || true)"
  n2="$(grep -nF -m1 -- '2. 有当前窗口分支，且问题和它的改动有关 → ' "$RULES_FILE" | cut -d: -f1 || true)"
  n3="$(grep -nF -m1 -- '3. 问题出在 main 上已合入的代码里 → ' "$RULES_FILE" | cut -d: -f1 || true)"
  n4="$(grep -nF -m1 -- '4. 都不成立 → ' "$RULES_FILE" | cut -d: -f1 || true)"
  if [[ -n "$n1" && -n "$n2" && -n "$n3" && -n "$n4" && "$n1" -lt "$n2" && "$n2" -lt "$n3" && "$n3" -lt "$n4" ]]; then pass; else fail "四条选分支规则没有在同一文件里按 1→2→3→4 先后出现（${n1:-无} ${n2:-无} ${n3:-无} ${n4:-无}）"; fi
fi

echo "[SKILL.md 指向 locate.md]"
if grep -qF -- '走到这一步先读 `references/locate.md`（相对本 skill 目录）。' "$SKILL" 2>/dev/null; then pass; else fail "SKILL.md 缺少：走到这一步先读 \`references/locate.md\`（相对本 skill 目录）。"; fi

echo "[worktree 与切换分支]"
has '全部在该 worktree 内执行（cd 进去或全程用其绝对路径）'
has '当前目录是主仓库且工作区干净 → 先 git switch <分支>'
has '工作区有未提交的改动'
has '输出「已切到 <分支>，修完后主仓库目录会停在这个分支上」'
has '当前目录是别的分支的 worktree），不切换、不改代码'

echo "[旧规则已移除]"
lacks '或分支领先 main'
lacks '多棵候选 → AskUserQuestion 让用户选'
lacks '自动定位到进行中的 worktree'
lacks '找到进行中的 worktree'
lacks '始终停在 main'
lacks '常年停在 main'

echo "[SKILL.md description 与体积]"
if [[ ! -f "$SKILL" ]]; then
  fail "读不到 ${SKILL}"
else
  desc="$(awk '/^---$/{n++; next} n==1 && /^description:/{print; exit}' "$SKILL")"
  case "$desc" in
    *'修复现场默认当前窗口分支，用户点名才换'*) pass ;;
    *) fail "SKILL.md description 缺少：修复现场默认当前窗口分支，用户点名才换" ;;
  esac
  case "$desc" in
    *'无关发现收尾合成一张清单一次问'*) pass ;;
    *) fail "SKILL.md description 缺少：无关发现收尾合成一张清单一次问" ;;
  esac
  if [[ "$(wc -c < "$SKILL")" -le 12000 ]]; then pass; else fail "SKILL.md 超过 12000 字节"; fi
fi

echo ""
echo "通过: $PASS  |  失败: $FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
