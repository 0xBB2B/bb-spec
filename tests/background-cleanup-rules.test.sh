#!/usr/bin/env bash
# 收尾时的常驻服务规则校验：exec、revise、git-push 三个流程对主窗口后台启动的服务的处理
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PL="$ROOT/plugins"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

skill_cat() {
  cat "$1" || return
  case "$1" in
    */skills/git-push/SKILL.md|*/skills/prd/SKILL.md|*/skills/revise/SKILL.md)
      local r
      for r in "$(dirname "$1")"/references/*.md; do
        if [ -f "$r" ]; then cat "$r"; fi
      done ;;
  esac
  return 0
}

has() {
  local file="$1" text="$2"
  if grep -qF -- "$text" "$PL/$file" 2>/dev/null; then pass; else fail "${file} 缺少：${text}"; fi
}

part_has() {
  local file="$1" body="$2" text="$3"
  if grep -qF -- "$text" <<<"$body"; then pass; else fail "${file} 的常驻服务段缺少：${text}"; fi
}

lacks() {
  local file="$1" text="$2"
  local rc=0
  grep -qF -- "$text" "$PL/$file" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "${file} 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${PL}/${file}" ;;
  esac
}

section_has() {
  local file="$1" head="$2" text="$3" body
  body="$(skill_cat "$PL/$file" 2>/dev/null | md_section - "$head" '^## ' | tail -n +2 || true)"
  if grep -qF -- "$text" <<<"$body"; then pass; else fail "${file} 的「${head}」节缺少：${text}"; fi
}

SK=bb-spec-workflow/skills
EX="$SK/exec/SKILL.md"
BRIEF="$SK/revise/references/brief.md"
UNREL="$SK/revise/references/unrelated-findings.md"
CLEAN="$SK/git-push/references/cleanup.md"

echo "[exec：收尾时的常驻服务]"
for t in '范围：本次 `/exec` 运行期间主窗口后台启动、仍在运行的常驻服务。运行 `/exec` 之前就开着的不列、不停' \
  '阻塞停下时不处理' '第 ⑦ 步不加这个问题' '"全部停掉"' '"全部留下"' \
  '和「无关发现」「静不了音的测试」的问题放进同一次 AskUserQuestion；那两样都不用问时只问这一个' '只停主窗口自己启动的' \
  'lsof -nP -iTCP:<端口> -sTCP:LISTEN' '留下了哪些（启动命令和端口）'; do
  section_has "$EX" '## 收尾时的常驻服务' "$t"
done

echo "[exec：第 ⑦ 步弹窗]"
has "$EX" '⑦ 按下方「收尾时的常驻服务」和「无关发现」弹窗，有静不了音的测试没跑时也问，要问的都放进同一次 AskUserQuestion'
lacks "$EX" '⑦ 按下方「无关发现」弹窗'

BRIEF_SVC="$(md_section "$PL/$BRIEF" '## 收尾时的常驻服务' '^#+ ')"
CLEAN_SVC="$(md_section "$PL/$CLEAN" '### 先处理常驻服务')"

echo "[revise：简报里的常驻服务]"
for t in '## 收尾时的常驻服务' '本次 `/revise` 运行期间主窗口用后台方式启动' \
  '不弹窗、不停服务，把这些服务的清单写在简报后面交回调用方' '"全部停掉"' \
  '和「无关发现」「静不了音的测试」的问题放进同一次 AskUserQuestion；那两样都不用问时只问这一个问题' 'lsof -nP -iTCP:<端口> -sTCP:LISTEN'; do
  part_has "$BRIEF" "$BRIEF_SVC" "$t"
done
UNREL_CASE="$(md_section "$PL/$UNREL" '## 问用户' | awk '/^用户直接调用/{on=1; print; next} on && /^[ \t]/{print; next} on{exit}')"
UNREL_LINE='    上面的"不弹窗"只管无关发现 → 静不了音的测试、完成简报规定的「收尾时的常驻服务」照样问，和这一问放进同一次 AskUserQuestion'
if grep -qxF -- "$UNREL_LINE" <<<"$UNREL_CASE"; then pass; else fail "${UNREL} 的「用户直接调用」分支下缺少整行：${UNREL_LINE}"; fi
lacks "$EX" '「无关发现」不弹窗时只问这一个'
lacks "$BRIEF" '「无关发现」不弹窗时只问这一个'
if grep -qxF -- '用户直接调用 /revise，或由 /exec、/git-push 以外的流程（如 /test-webview）调起' <<<"$BRIEF_SVC"; then pass; else fail "${BRIEF} 的常驻服务段缺少整行：用户直接调用 /revise，或由 /exec、/git-push 以外的流程（如 /test-webview）调起"; fi

echo "[git-push：清理前先处理常驻服务]"
for t in '### 先处理常驻服务（两种模式都先做）' '本会话里主窗口从本仓库目录' \
  '在 `git worktree remove` 之前全部停掉，不问用户' '在 `git checkout main` 之前' \
  '"全部停掉"' 'lsof -nP -iTCP:<端口> -sTCP:LISTEN'; do
  part_has "$CLEAN" "$CLEAN_SVC" "$t"
done
SVC_LINE="$(md_line "$PL/$CLEAN" '### 先处理常驻服务')"
NORMAL_LINE="$(md_line "$PL/$CLEAN" '### 普通模式')"
if [[ -n "$SVC_LINE" && -n "$NORMAL_LINE" && "$SVC_LINE" -lt "$NORMAL_LINE" ]]; then pass; else fail "${CLEAN} 的「### 先处理常驻服务」应在「### 普通模式」之前"; fi

echo "[exec：无关发现里 revise 交回的服务清单]"
section_has "$EX" '## 无关发现' 'revise 交回常驻服务清单 → 这一轮修完按「收尾时的常驻服务」再问一次'

echo "[三处：确认端口是否还在监听]"
for t in 'command -v lsof' '没法确认端口'; do
  section_has "$EX" '## 收尾时的常驻服务' "$t"
  part_has "$BRIEF" "$BRIEF_SVC" "$t"
  part_has "$CLEAN" "$CLEAN_SVC" "$t"
done

echo "[exec 与 revise：停了但还在监听的写进补发段]"
section_has "$EX" '## 收尾时的常驻服务' '停了但端口还在监听或没法确认端口的（启动命令和端口）'
part_has "$BRIEF" "$BRIEF_SVC" '停了但端口还在监听或没法确认端口的（启动命令和端口）'

echo "[revise 与 git-push：没有服务时跳过；git-push 停了但还在监听的写进待解决]"
part_has "$BRIEF" "$BRIEF_SVC" '没有这样的服务 → 跳过这一段'
part_has "$CLEAN" "$CLEAN_SVC" '没有这样的服务 → 跳过这一段'
part_has "$CLEAN" "$CLEAN_SVC" '停了但端口还在监听或没法确认端口的，写进「待解决」'

echo "[revise 与 git-push：问法和停法]"
for t in '"全部留下"' '端口不明' '时只留这几个，其余停掉' '只停主窗口自己启动的' \
  '留下了哪些（启动命令和端口）'; do
  part_has "$BRIEF" "$BRIEF_SVC" "$t"
  part_has "$CLEAN" "$CLEAN_SVC" "$t"
done

echo "[git-push：普通模式推荐项说明]"
has "$CLEAN" '切回 main 后服务和当前代码对不上'
lacks "$CLEAN" '跑的还是分支上的旧代码'

echo
echo "通过：${PASS}，失败：${FAIL}"
[ "$FAIL" -eq 0 ]
