#!/usr/bin/env bash
# 各流程和子代理在项目会播放声音时加载 silent-testing 的规则校验
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PL="$ROOT/plugins/bb-spec-workflow"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

EXEC=skills/exec/SKILL.md
REVISE=skills/revise/SKILL.md
PUSH=skills/git-push/SKILL.md
PRE_REVIEW=skills/git-push/references/pre-review.md
FIX_BY_TYPE=skills/revise/references/fix-by-type.md
WEBVIEW=skills/test-webview/SKILL.md
TEST_ENG=agents/test-engineer.md
IMPL_ENG=agents/impl-engineer.md
REVIEWER=agents/prd-reviewer.md
DESIGNER=agents/prototype-designer.md
BRIEF=skills/revise/references/brief.md

readable() {
  if [[ -r "$PL/$1" ]]; then return 0; fi
  fail "读不到 $1"
  return 1
}

section() {
  md_section "$PL/$1" "$2" "${3:-}"
}

# TEXT 经环境变量传给 awk，避免 -v 解释反斜杠
line_of() {
  MD_TEXT="$2" awk 'index($0, ENVIRON["MD_TEXT"]) { print NR; exit }' <<<"$1"
}

line_start() {
  MD_TEXT="$2" awk 'index($0, ENVIRON["MD_TEXT"]) == 1 { print NR; exit }' <<<"$1"
}

echo "[exec / revise / git-push：跑脚本段里的加载句]"
LOAD='项目会播放声音时，跑脚本、起服务、派工之前先加载 `Skill silent-testing`，照它静音，派工时写明项目会播放声音；静不了音的测试先跳过，按它写的时机问。'
for f in "$EXEC" "$REVISE" "$PUSH"; do
  readable "$f" || continue
  n="$(md_line "$PL/$f" "$LOAD" exact)"
  from="$(md_line "$PL/$f" '跑脚本（测试、构建、类型检查、审查）：')"
  to="$(md_line "$PL/$f" '主窗口不得循环等待脚本结束')"
  if [[ -z "$n" ]]; then fail "$f 缺少整行：${LOAD}"; continue; fi
  pass
  if [[ -n "$from" && -n "$to" && "$n" -gt "$from" && "$n" -lt "$to" ]]; then
    pass
  else
    fail "$f 的加载句应在「跑脚本」行之后、「主窗口不得循环等待脚本结束」行之前"
  fi
done

echo "[git-push：4.3 静不了音的测试]"
ASK='有静不了音的测试没跑 → 其他测试都通过后、进 4.4 之前照 `silent-testing` 问；用户选"这次不跑" → 可继续，记下测试名和原因，写进 PR 描述'
if readable "$PUSH"; then
  body="$(section "$PUSH" '## 4.3 跑全量测试' '^## ')"
  if grep -qF -- "$ASK" <<<"$body"; then pass; else fail "$PUSH 的「## 4.3 跑全量测试」一节缺少：${ASK}"; fi
fi

echo "[pre-review：PR 描述写明没跑的测试]"
NOTE='有静不了音的测试没跑时，「测试」段写明哪几条没跑、为什么，不写"全部通过"。'
if readable "$PRE_REVIEW"; then
  text="$(cat "$PL/$PRE_REVIEW")"
  n="$(line_of "$text" "$NOTE")"
  before="$(line_start "$text" '「规范」段写本次涉及的 PRD 目录')"
  if [[ -z "$n" ]]; then
    fail "$PRE_REVIEW 缺少：${NOTE}"
  else
    pass
    if [[ -n "$before" && "$n" -lt "$before" ]]; then pass; else fail "$PRE_REVIEW 的这句应在「规范」段说明行之前"; fi
  fi
fi

echo "[fix-by-type：轻量修复时加载]"
LIGHT='项目会播放声音时再加载 `Skill silent-testing`，照它静音'
if readable "$FIX_BY_TYPE"; then
  body="$(section "$FIX_BY_TYPE" '## 轻量修复判断' '^## ')"
  n="$(line_of "$body" "$LIGHT")"
  code="$(line_of "$body" '`Skill code-constraints`')"
  if [[ -z "$n" ]]; then
    fail "$FIX_BY_TYPE 的「## 轻量修复判断」一节缺少：${LIGHT}"
  else
    pass
    if [[ -n "$code" && "$n" -gt "$code" ]]; then pass; else fail "$FIX_BY_TYPE 的这句应在含 Skill code-constraints 的那一行之后"; fi
  fi
fi

echo "[fix-by-type：派工时写明项目会播放声音]"
SEND='项目会播放声音时，在每个 prompt 里写明。'
if readable "$FIX_BY_TYPE"; then
  line="$(awk 'index($0, "派发：") == 1 { print; exit }' "$PL/$FIX_BY_TYPE")"
  if [[ "$line" == *"$SEND" ]]; then pass; else fail "$FIX_BY_TYPE 的「派发：」那一段末尾应是：${SEND}"; fi
fi

echo "[test-webview：步骤 1 前置检查]"
if readable "$WEBVIEW"; then
  body="$(section "$WEBVIEW" '### 步骤 1：前置检查')"
  for t in \
    '含 --headless，或 chrome-devtools 以 --browserUrl/--wsEndpoint 连接既有浏览器 → 通过' \
    '缺失 → 中止；给出上一条带 --headless 的重装命令（先 claude mcp remove <server 名> 再 add），提示重启会话后重跑'; do
    if grep -qF -- "$t" <<<"$body"; then pass; else fail "$WEBVIEW 的「步骤 1：前置检查」一节缺少：${t}"; fi
  done
  prev="$(line_of "$body" '缺失 → 中止；给出上一条带 --headless 的重装命令')"
  for t in \
    '静音：只在项目会播放声音时查，看同一份启动参数，从上往下取第一条符合的' \
    '连接既有浏览器（chrome-devtools 的 --browserUrl/--wsEndpoint/--autoConnect，playwright 的 --cdp-endpoint/--endpoint/--extension），带了 --headless 也算' \
    '→ 用例静不了音，开跑之前照 `Skill silent-testing` 问用户；选"这次不跑" → 中止，给出上面带 --headless 的重装命令' \
    '启动的是 Firefox 或 WebKit → 无头也不带静音，照 `Skill silent-testing` 静音，改了启动参数的提示重启会话后重跑；找不到静音办法 → 同上一条，开跑之前问用户' \
    '启动的是无头 Chrome/Chromium → 自带静音，通过'; do
    n="$(line_of "$body" "$t")"
    if [[ -z "$n" ]]; then
      fail "$WEBVIEW 的「步骤 1：前置检查」一节缺少：${t}"
    elif [[ -n "$prev" && "$n" -gt "$prev" ]]; then
      pass
    else
      fail "$WEBVIEW 的这一行顺序不对：${t}"
    fi
    prev="$n"
  done
  docker="$(line_of "$body" 'Docker 可用')"
  if [[ -n "$prev" && -n "$docker" && "$prev" -lt "$docker" ]]; then pass; else fail "$WEBVIEW 的「静音」一项应在「Docker 可用」之前"; fi
fi

echo "[子代理：指令第 0 步]"
suffix_check() {
  local f="$1" suffix="$2" line
  readable "$f" || return 0
  line="$(section "$f" '## 指令' '^## ' | awk 'index($0, "0. ") == 1 { print; exit }')"
  if [[ -n "$line" && "$line" == *"$suffix" ]]; then pass; else fail "${f}「## 指令」的第 0 步末尾应是：${suffix}"; fi
}
for f in "$TEST_ENG" "$IMPL_ENG"; do
  suffix_check "$f" '；项目会播放声音时再加载 `Skill silent-testing`，照它静音'
done
suffix_check "$REVIEWER" '；项目会播放声音时再加载 `Skill silent-testing`，本次新写或修改的启动代码没静音算违规，和项目级约束同级报告；项目原有的启动代码没静音不算违规，也不列进同类位置，原因：改它要先经用户同意'

echo "[prototype-designer：跑服务、对比两节]"
BULLET='- 项目会播放声音时，启动服务或打开页面之前先加载 `Skill silent-testing`，照它静音；静不了音的写进「待用户确认的问题」，用户答复前不打开会出声的页面'
if readable "$DESIGNER"; then
  for head in '### 跑服务（只在用户同意后）' '## 对比'; do
    body="$(section "$DESIGNER" "$head")"
    count="$(MD_TEXT="$BULLET" awk '$0 == ENVIRON["MD_TEXT"] { n++ } END { print n + 0 }' <<<"$body")"
    if [[ "$count" -eq 1 ]]; then pass; else fail "${DESIGNER}「${head}」应恰好有一条（现有 ${count} 条）：${BULLET}"; fi
    n="$(line_of "$body" "$BULLET")"
    before="$(line_start "$body" '- 启动前先看')"
    if [[ -n "$n" && -n "$before" && "$n" -lt "$before" ]]; then
      pass
    else
      fail "${DESIGNER}「${head}」的这一条应在「- 启动前先看」之前"
    fi
  done
fi

echo "[报告和简报模板能写没跑]"
SKIP_LINE='- 没跑（静不了音）：<测试名> — <原因>（没有时不写这一行）'
SKIP_TAIL=' / ⏭️ N 条通过，K 条没跑（静不了音）'
# 紧跟在以 $2 开头的行后面
skip_line_after() {
  local f="$1" head="$2" next
  readable "$f" || return 0
  next="$(section "$f" '## 产出报告' '^## ' | MD_TEXT="$head" awk 'found { print; exit } index($0, ENVIRON["MD_TEXT"]) == 1 { found = 1 }')"
  if [[ "$next" == "$SKIP_LINE" ]]; then pass; else fail "${f}「## 产出报告」里「${head}」行的下一行应是：${SKIP_LINE}"; fi
}
skip_line_after "$TEST_ENG" '- Red 状态：'
skip_line_after "$IMPL_ENG" '- 测试结果：'
for f in "$IMPL_ENG" "$EXEC" "$BRIEF"; do
  readable "$f" || continue
  if MD_TEXT='- 测试结果：' MD_TAIL="$SKIP_TAIL" awk '
    { l = $0; sub(/^[ \t]+/, "", l) }
    index(l, ENVIRON["MD_TEXT"]) == 1 {
      n++; t = ENVIRON["MD_TAIL"]
      if (length(l) < length(t) || substr(l, length(l) - length(t) + 1) != t) bad = 1
    }
    END { exit (n && !bad) ? 0 : 1 }
  ' "$PL/$f"; then pass; else fail "$f 的「- 测试结果：」行末尾应是：${SKIP_TAIL}"; fi
done

echo "[提到 silent-testing 的行都带条件]"
# test-webview 的 Firefox/WebKit 那一行，条件写在它上面的「静音」一项标题里
for f in "$EXEC" "$REVISE" "$PUSH" "$PRE_REVIEW" "$FIX_BY_TYPE" "$WEBVIEW" "$TEST_ENG" "$IMPL_ENG" "$REVIEWER" "$DESIGNER"; do
  readable "$f" || continue
  bad="$(awk -v webview="$([[ "$f" == "$WEBVIEW" ]] && echo 1 || echo 0)" '
    webview && /^ +启动的是 Firefox 或 WebKit → / { next }
    s = index($0, "silent-testing") {
      a = index($0, "项目会播放声音时"); b = index($0, "静不了音")
      if (!(a && a < s) && !(b && b < s)) print NR
    }
  ' "$PL/$f")"
  if [[ -n "$bad" ]]; then fail "$f 这些行提到 silent-testing 却没有条件：${bad//$'\n'/、}"; else pass; fi
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
