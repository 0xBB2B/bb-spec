#!/usr/bin/env bash
# 测试静音规则校验：silent-testing skill 原文，以及 tdd-workflow、plugin.json、五份 README 里的配套内容
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

SKILL_REL=plugins/bb-spec-core/skills/silent-testing/SKILL.md
SKILL="$ROOT/$SKILL_REL"
TDD_REL=plugins/bb-spec-core/skills/tdd-workflow/SKILL.md
PLUGIN_REL=plugins/bb-spec-core/.claude-plugin/plugin.json

has() {
  local rel="$1" text="$2"
  if [[ ! -r "$ROOT/$rel" ]]; then fail "读不到 ${rel}，无法检查：${text}"; return; fi
  if grep -qF -- "$text" "$ROOT/$rel"; then pass; else fail "${rel} 缺少：${text}"; fi
}

section() {
  md_section "$SKILL" "$1" '^## '
}

part_has() {
  local name="$1" body="$2" text="$3"
  if grep -qF -- "$text" <<<"$body"; then pass; else fail "「${name}」节缺少：${text}"; fi
}

part_match() {
  local name="$1" body="$2" re="$3"
  if grep -qE -- "$re" <<<"$body"; then pass; else fail "「${name}」节没有匹配：${re}"; fi
}

echo "[frontmatter]"
FM="$(awk 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } { print }' "$SKILL" 2>/dev/null || true)"
for line in 'name: silent-testing' 'user-invocable: false'; do
  if grep -qxF -- "$line" <<<"$FM"; then pass; else fail "frontmatter 缺少整行：${line}"; fi
done
DESC="$(grep '^description:' <<<"$FM" || true)"
for text in '触发：' '跳过：'; do
  if grep -qF -- "$text" <<<"$DESC"; then pass; else fail "description 缺少：${text}"; fi
done

echo "[怎么静音]"
MUTE="$(section '## 怎么静音')"
for t in \
  '跑测试、起服务、拿实际界面和原型对比、为画原型打开现有页面时，声音不得从用户的扬声器放出来' \
  '新写或修改启动浏览器、App、播放器的测试代码时，启动方式应默认静音' \
  '派 script-runner 时，把静音参数或环境变量写进传给它的命令' \
  '不显示窗口不等于静音' \
  'Playwright、Puppeteer 启动的无头 Chrome/Chromium，含用它们的无头浏览器 MCP → 自带静音，不用加' \
  '有窗口的 Chrome/Chromium → 加 --mute-audio' \
  '自己写代码启动的 Chrome/Chromium，带不带 --headless 都一样 → 加 --mute-audio' \
  'Firefox，无头也不带静音 → 把偏好设置 media.volume_scale 设成字符串 "0.0"' \
  '连接用户正在用的浏览器 → 改用上面几种；改不了的算静不了音' \
  'WebKit（无头也不带静音）和其他程序 → 用程序自带的静音开关；没有开关就换成模拟的播放器或模拟的声音设备' \
  '不得改系统音量，不得切换系统的声音输出设备，不得为了静音改产品代码' \
  '能静音的声音测试应照常跑，不得为了静音删掉、跳过或放宽判断标准。判断对错看声音送到扬声器之前的数据、播放状态或输出的音频文件' \
  '用户明确说要听时，只有这一次放出声音，之后恢复静音' \
  '项目和这次要跑的测试都不播放声音时，照原来的方式跑，不为声音提问，报告里不写声音' \
  '加启动参数或环境变量就能静音 → 直接加，不问' \
  '要改测试代码才能静音 → 先不改，算静不了音；记下 `文件:行号` 和改法，问的时候列出来，用户同意才改'; do
  part_has '怎么静音' "$MUTE" "$t"
done

OLD='Playwright、Puppeteer 的无头模式'
if [[ ! -r "$SKILL" ]]; then
  fail "读不到 ${SKILL_REL}"
elif grep -qF -- "$OLD" "$SKILL"; then
  fail "${SKILL_REL} 不应含：${OLD}"
else
  pass
fi

echo "[用词：静不了音的测试]"
TERMS="$(section '## 用词')"
for t in '静不了音的测试' '找不到静音办法' '静音后测的东西会变' '还没同意'; do
  part_has '用词' "$TERMS" "$t"
done
part_match '用词' "$TERMS" '改.*原有测试代码.*静音'

echo "[静不了音的测试：处理办法]"
CANT="$(section '## 静不了音的测试')"
for t in \
  '先跳过它，其他测试和后面的工作照常进行，中途不问' \
  'N 条通过，K 条没跑（静不了音）' \
  '没跑的不得算进通过，也不得写"全部通过"' \
  '没跑（静不了音）：<测试名> — <原因>' \
  '没跑不算失败，不挡后面的步骤' \
  '子代理跳过后不自己问' \
  '要改测试代码的再写 `文件:行号` 和改法，由主窗口问' \
  'prototype-designer 写进「待用户确认的问题」' \
  '1. <测试名> — <原因>' \
  '运行命令：<命令>' \
  '改法：<文件:行号> <改成什么>（只有要改测试代码的才写这一行）' \
  '/exec；用户直接调用，或由 /exec、/git-push 以外的流程（如 /test-webview）调起的 /revise → 发完简报后问，和「收尾时的常驻服务」「无关发现」放进同一次 AskUserQuestion；之后调起的 /revise 又交回新的，再问一次，只问新的' \
  '被 /exec、/git-push 调起的 /revise → 不问，把清单写在简报后面交回调用方' \
  '/git-push → 全量测试里其他测试都通过后、推送前理解检查之前问；选过"这次不跑"的，本次 /git-push 重跑测试时不再问；之后 /revise 又交回新的，或选过"现在放声音跑"的要重跑，推送前再问一次，只问这些' \
  '/test-webview 的浏览器没法静音：连的是用户正在用的浏览器，或启动的 Firefox、WebKit 找不到静音办法 → 用例全都静不了音，没有别的可先跑，开跑之前问' \
  '不在流程里 → 发完最后一条回复的结果后问' \
  '改成静音再跑 → 只改清单里列出的位置，再跑这几条' \
  '现在放声音跑 → 只跑这几条；同意只管这一次，下次照常先跳过再问' \
  '/git-push 继续往下走，PR 描述的「测试」段写明哪几条没跑、为什么' \
  '跑了有失败的 → 按所在流程里测试失败的规定处理'; do
  part_has '静不了音的测试' "$CANT" "$t"
done
part_match '静不了音的测试' "$CANT" '这次不跑 +→ 补进简报「待解决」：测试名、原因、运行命令'

echo "[静不了音的测试：两个问题的选项]"
part_has '静不了音的测试' "$CANT" '两类都有时是两个问题，只有一类时只问那一个'
Q1="$(grep -F -- '上面 N 条测试要改测试代码才能静音，怎么办？' <<<"$CANT" || true)"
if [[ -z "$Q1" ]]; then
  fail "缺少问题：上面 N 条测试要改测试代码才能静音，怎么办？"
elif grep -qE '改成静音再跑.*现在放声音跑.*这次不跑' <<<"$Q1"; then
  pass
else
  fail "第一个问题那一行应按顺序有选项：改成静音再跑、现在放声音跑、这次不跑"
fi
Q2="$(grep -F -- '上面 N 条测试没法静音，现在能放声音跑吗？' <<<"$CANT" || true)"
if [[ -z "$Q2" ]]; then
  fail "缺少问题：上面 N 条测试没法静音，现在能放声音跑吗？"
else
  if grep -qE '现在放声音跑.*这次不跑' <<<"$Q2"; then pass; else fail "第二个问题那一行应按顺序有选项：现在放声音跑、这次不跑"; fi
  if grep -qF '改成静音再跑' <<<"$Q2"; then fail "第二个问题那一行不应有选项：改成静音再跑"; else pass; fi
fi

echo "[tdd-workflow：写测试、跑测试前加载]"
has "$TDD_REL" '项目会播放声音时，写测试、跑测试之前先加载 `silent-testing` skill，照它静音。'

echo "[plugin.json：description]"
if grep -F '"description"' "$ROOT/$PLUGIN_REL" 2>/dev/null | grep -F '测试不出声' >/dev/null; then pass; else fail "${PLUGIN_REL} 的 description 缺少：测试不出声"; fi

echo "[五份 README]"
for e in 'README.md|测试静音' 'README.en.md|silent testing' 'README.zh-TW.md|測試靜音' 'README.ja.md|テストの消音' 'README.ko.md|테스트 음소거'; do
  f="${e%%|*}"
  word="${e#*|}"
  nums="$(awk 'index($0, "- **`silent-testing`**") == 1 { print NR }' "$ROOT/$f" 2>/dev/null || true)"
  prev="$(awk 'index($0, "- **`code-constraints`**") == 1 { print NR; exit }' "$ROOT/$f" 2>/dev/null || true)"
  if [[ -n "$nums" && "$nums" != *$'\n'* ]]; then pass; else fail "${f} 应恰好有一行以 - **\`silent-testing\`** 开头"; fi
  if [[ -n "$nums" && -n "$prev" && "$nums" == "$((prev + 1))" ]]; then pass; else fail "${f} 的 silent-testing 行应紧跟在 code-constraints 行后面"; fi
  row="$(grep '^| \*\*bb-spec-core\*\*' "$ROOT/$f" 2>/dev/null || true)"
  if grep -qF -- "$word" <<<"$row"; then pass; else fail "${f} 的 bb-spec-core 表格行缺少：${word}"; fi
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
