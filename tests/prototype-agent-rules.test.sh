#!/usr/bin/env bash
# 原型子代理定义校验：prototype-designer.md 含固定做法文本
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
AGENT="$ROOT/plugins/bb-spec-workflow/agents/prototype-designer.md"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

has() {
  if grep -qF -- "$1" "$AGENT" 2>/dev/null; then pass; else fail "缺少：$1"; fi
}

lacks() {
  if grep -qF -- "$1" "$AGENT" 2>/dev/null; then fail "不应含：$1"; else pass; fi
}

hasall() {
  local t
  for t in "$@"; do has "$t"; done
}

echo "[frontmatter]"
FM="$(awk '/^---[[:space:]]*$/{n++; next} n==1{print} n>=2{exit}' "$AGENT" 2>/dev/null || true)"
for line in 'name: prototype-designer' 'model: fable' 'agent-type: general-purpose'; do
  if printf '%s\n' "$FM" | grep -xF -- "$line" >/dev/null; then pass; else fail "frontmatter 缺少：${line}"; fi
done
if printf '%s\n' "$FM" | grep -E '^[[:space:]]*inputs:' >/dev/null; then pass; else fail "frontmatter 缺少 inputs"; fi
INPUTS="$(printf '%s\n' "$FM" | awk '/^[[:space:]]*inputs:/{on=1; next} on{print}')"
for key in mode topic prototype_file caller requirement design_md_path design_draft_path templates_dir screenshots_dir resume_note; do
  if printf '%s\n' "$INPUTS" | grep -E "^[[:space:]]+- ${key}([[:space:]]|$)" >/dev/null; then pass; else fail "inputs 缺少：${key}"; fi
done

echo "[报告]"
hasall '这一轮改了什么' '依据' '假数据和假操作' '可能不准' '待用户确认的问题' \
  '没有内容的部分写"无"' '不贴 HTML' '不贴源码原文' '不贴 DESIGN.md 全文'

echo "[等答复]"
hasall '拿到主对话转来的用户答复之后才做' '新建 DESIGN.md' '修改 DESIGN.md' '不达标项' \
  '加不加进 DESIGN.md' '选哪个' '要不要把项目跑起来' '完整命令' '用不用现有的服务'
hasall '用户不接受某条修改建议 → 在草稿「无障碍」一节的「例外」表记下哪一项、实际值、用户确认的日期'

echo "[接着改]"
hasall '原型文件已存在，接着改' '只改用户提到的地方' '其他内容保持原样'

echo "[确认内容清单]"
hasall '确认内容清单' '原型里画出的每个状态下用户看到什么' '每个交互操作后发生什么' '各主题的差异' '不写外壳'

echo "[对比结果]"
hasall '- 一致' '- 不一致：' '- 没跑起来：' '附截图路径'

echo "[可写范围]"
hasall '.DESIGN.draft.md' '不改产品代码' '不操作 git'

echo "[搬来的做法：DESIGN.md 写法标准]"
hasall '风格定位、颜色、字体与字号、间距、「圆角、边框、阴影」、布局与断点、组件、动效、无障碍、终端界面' \
  '不适用' '按用途命名' '明暗两套' 'WCAG 2.2 AA' '4.5:1' '3:1' '24px 及以上，或 18.66px 及以上加粗' \
  '相对亮度公式' '4 的倍数' '9999px' '形容词' '按钮、输入框、表格、卡片、弹窗、提示条' \
  '写法（HTML 结构和类名）' '默认、悬停、按下、禁用、聚焦' '页面框架' '「例外」表里的项，检查时不再报'

echo "[搬来的做法：取证顺序]"
hasall '前一步够用就不往下走' '只按 DESIGN.md 画，不读源码' '只读这一部分对应的源码' \
  '整理成 DESIGN.md 的补充内容' '仍定不下来样子' '问用户要不要把项目跑起来看' '哪些部分可能不准'

echo "[搬来的做法：跑服务取底稿]"
hasall '只在用户同意后' '完整的启动命令和它的出处' '哪个文件、哪一行' '依赖没装时一并说明' '用户再次同意才执行' \
  '最终生效的样式' '去掉其中的 `<script>`、内联事件属性' '真实用户数据' '不改的部分保持原样' \
  '立即关掉为出原型启动的服务' '没有能打开网页的工具' '卡在哪一步'

echo "[搬来的做法：画什么]"
hasall '整个页面，包括顶栏、侧边栏、导航、页面标题和周围的组件' '照 DESIGN.md 的写法写' 'HTML 结构和类名' \
  '读了哪些源码文件' '底稿来自哪个地址'

echo "[搬来的做法：终端原型]"
hasall 'DESIGN.md「终端界面」' '实际运行命令看输出' 'terminalCss' '外壳默认终端配色只在项目没有命令行输出代码时使用'

echo "[外壳与模板]"
hasall 'PROTOTYPE-START' 'PROTOTYPE-END' '外壳不得改' '框里不得放说明或切换控件' \
  '{templates_dir}/ui-preview-shell.html' '{templates_dir}/DESIGN.md'

section() {
  md_section "$AGENT" "$1" '^## ' | tail -n +2
}

line_of() {
  grep -nF -- "$1" "$AGENT" 2>/dev/null | head -n1 | cut -d: -f1 || true
}

echo "[补充：等答复、改成写进报告、接着改、确认清单、可写范围]"
hasall '多套风格、多个方案选哪个' '写进报告的「待用户确认的问题」' \
  '先读已有的原型文件和 DESIGN.md' '有草稿读草稿' \
  '收到"用户已确认"后' '按页面逐页写出布局、每处文案' \
  '截图目录' '用户同意后才写 DESIGN.md'

L_RESUME="$(line_of '原型文件已存在，接着改')"
L_READ="$(line_of '先读已有的原型文件和 DESIGN.md')"
if [[ -n "$L_RESUME" && -n "$L_READ" ]] && (( L_READ - L_RESUME <= 3 && L_RESUME - L_READ <= 3 )); then
  pass
else
  fail "「原型文件已存在，接着改」和「先读已有的原型文件和 DESIGN.md」应在同一行或相邻 3 行内"
fi

if section '## 确认内容清单' | grep -F -- '收到"用户已确认"后' >/dev/null; then pass; else fail "「## 确认内容清单」一节应含：收到\"用户已确认\"后"; fi

lacks '回到调用方继续'
if section '## 出原型' | grep -F -- '缓存目录' >/dev/null; then fail "「## 出原型」一节不应含：缓存目录"; else pass; fi

echo "[两个设计规范临时文件]"
hasall '.DESIGN.md' '启动服务、运行命令或安装依赖' '会改动哪些文件' \
  '用户还没同意' '把草稿改名成 `.DESIGN.md`' '写成项目的 DESIGN.md，删掉草稿' \
  '不把它当作已同意的规范' '以它为准' '不重复报已经确认过的问题'
lacks '`revise-` 开头'
lacks '原型文件旁边的草稿存在时'
has '先复制原型文件旁边的 `.DESIGN.md`，没有就复制项目里的 DESIGN.md'
has '都按上面的规则做：先存成草稿，用户同意后再按调用方改名或写入'
lacks '接着请用户确认'

echo "[不含的写法]"
lacks 'AskUserQuestion'
lacks 'open <文件路径>'
lacks '${CLAUDE_PLUGIN_ROOT}/templates'

echo "[打开时机]"
hasall '需要用户看页面：是 / 否（compare 模式不写这一行）' '写在细节文件那一行之后' \
  '这一轮请用户看展示页' '这一轮请用户在几个方案里选一个' '页面已经画完' \
  '不用看页面就能回答' 'compare 模式的报告不写这一行' '「需要用户看页面」一行'
hasall '这一轮没有展示页、要设计的页面也还没画完' '"是"和"否"的情况同时符合时填"是"'
lacks '要不要把源码补充内容写进 DESIGN.md'

echo "[改动标记：声明规则]"
hasall '每一处本次改动' '整页都是新加的页面在页面上写 `isNew: true`' \
  '每个方案各自声明自己的改动'
STEP7="$(section '## 出原型' | grep -E '^7\. ' || true)"
STEP10="$(section '## 出原型' | grep -E '^10\. ' || true)"
if printf '%s\n' "$STEP7" | grep -F -- '本轮' >/dev/null; then fail "「出原型」第 7 步不应含：本轮"; else pass; fi
for t in '对照现在产品重新核对' \
  '修改的「原来」始终写现在产品里的样子' '页面上都要有对应的改动声明'; do
  if printf '%s\n' "$STEP10" | grep -F -- "$t" >/dev/null; then pass; else fail "「出原型」第 10 步应含：${t}"; fi
done
lacks '本轮改动'
lacks '上一版的样子'

echo "[改动标记：对比与确认清单]"
if section '## 对比' | grep -F -- '改动标记和删除占位条也不参与对比' >/dev/null; then pass; else fail "「## 对比」一节应含：改动标记和删除占位条也不参与对比"; fi
if section '## 确认内容清单' | grep -F -- '不写成产品要做的功能' >/dev/null; then pass; else fail "「## 确认内容清单」一节应含：不写成产品要做的功能"; fi

echo "[设计宽度与改动列表位置]"
hasall '设计宽度 `width`' '手机页 390' \
  '缩放由外壳负责' '不得在页面里写按窗口宽度放大或缩小页面的脚本'
lacks '电脑页 1280'
if section '## 对比' | grep -F -- '框下面（并排时每格下面）的改动列表不参与对比' >/dev/null; then pass; else fail "「## 对比」一节应含：框下面（并排时每格下面）的改动列表不参与对比"; fi
if section '## 确认内容清单' | grep -F -- '框下面的改动列表和「标出改动」「并排」两个开关都属于外壳' >/dev/null; then pass; else fail "「## 确认内容清单」一节应含：框下面的改动列表和「标出改动」「并排」两个开关都属于外壳"; fi
lacks '左栏的改动列表'
lacks '外壳的左栏和框上方一行不参与对比'

echo "[改动标记：description]"
DESC="$(printf '%s\n' "$FM" | grep -E '^description:' || true)"
for t in '页面上标出相对现在产品的改动' '多方案默认并排'; do
  if printf '%s\n' "$DESC" | grep -F -- "$t" >/dev/null; then pass; else fail "frontmatter description 缺少：${t}"; fi
done

echo "[改动标记：补充规则]"
for t in '修改的再写现在产品里原来的样子' '删除的在原来的位置放占位元素，写明删的是什么'; do
  if section '## 出原型' | grep -F -- "$t" >/dev/null; then pass; else fail "「## 出原型」一节应含：${t}"; fi
done
has '不声明方案之间的差别'

echo "[只画有改动的页面和状态]"
hasall '页面和状态只画和现在产品不一样的' \
  '状态和现在产品一模一样 → 不画这个状态' \
  '页面的所有状态都和现在产品一样 → 整页不画' \
  '整页新加的页面（写 isNew: true） → 画它自己的各种状态' \
  '只要有一个方案在这个状态里有改动，就画这个状态' \
  '有改动的元素点击后进入的页面没画时，这个元素不得加 `data-go`，应在它的改动描述里写一句点击后进入哪个页面' \
  '状态里至少有一处本次改动 → 画这个状态' \
  '不得画这个状态，应在报告「待用户确认的问题」里用一句话请用户确认' \
  '和现在产品一样的步骤按上面判断状态的办法同样不画' \
  '某个状态因此和现在产品一模一样 → 从原型里删掉这个状态；页面的状态都删光了，删掉这个页面' \
  '补画这个状态或页面' \
  '原型里画出的每个状态下用户看到什么' \
  '框里画出改动所在的整个页面，包括顶栏、侧边栏、导航、页面标题和周围的组件，不只画改动的那一块'
lacks '画出正常、空数据、加载中、出错这几种状态'
if grep -qx -- '- 每种状态下用户看到什么' "$AGENT" 2>/dev/null; then fail "不应有整行：- 每种状态下用户看到什么"; else pass; fi

echo "[出原型：编号连续]"
NUMS="$(section '## 出原型' | grep -oE '^[0-9]+\. ' | tr -d '. ' | tr '\n' ' ' || true)"
if [[ "$NUMS" == "1 2 3 4 5 6 7 8 9 10 " ]]; then pass; else fail "「## 出原型」编号应为 1 到 10 连续，实际：${NUMS}"; fi

echo "[二选一判断写成代码块：复制模板、跑项目]"
cb_line() {
  section "$1" | awk "$MD_CB_AWK"'cb && !($0 ~ /^[ \t]*```/) { sub(/^[ \t]+/, ""); print }' | grep -E -- "^$2" | head -n1 || true
}
check_cb_line() {
  local sec="$1" prefix="$2" line t
  line="$(cb_line "$sec" "$prefix")"
  if [[ -z "$line" ]]; then fail "「${sec}」一节的代码块里应有以「${prefix}」开头的行"; return; fi
  shift 2
  for t in "$@"; do
    if printf '%s\n' "$line" | grep -F -- "$t" >/dev/null; then pass; else fail "「${sec}」代码块里「${prefix}」行应含：${t}"; fi
  done
}
check_cb_line '## 出原型' '文件不存在' '{templates_dir}/ui-preview-shell.html' '→'
check_cb_line '## 出原型' '文件已存在' '直接改它' '用户确认过的内容留着' '→'
check_cb_line '## 对比' '用户同意' '→' '才跑'
check_cb_line '## 对比' '用户不同意' '→' '没跑起来' '写明原因'
if md_grep_n <(section '## 对比') '^- 需要跑项目时，按「要等用户答复的事」问过' | grep . >/dev/null; then pass; else fail "「## 对比」一节代码块外应有以「- 需要跑项目时，按「要等用户答复的事」问过」开头的列表项"; fi
check_cb_line '## 出原型' '宽度固定或有最大宽度的页面' '→' '`width`' '布局与断点'
check_cb_line '## 出原型' '随窗口变宽而铺满的页面' '→' '不写设计宽度'
check_cb_line '## 出原型' '这一轮改出来、和现在产品不一样' '→' '补上声明'
check_cb_line '## 出原型' '改回和现在产品一样' '→' '去掉声明'
check_cb_line '## 对比' '声明为删除的元素在实际界面里不存在' '→' '一致'
check_cb_line '## 对比' '声明为删除的元素在实际界面里存在' '→' '不一致'
outside_cb() {
  section "$1" | awk "$MD_CB_AWK"'!cb { print }'
}
if outside_cb '## 对比' | grep -E -- '^- 需要跑项目时，按「要等用户答复的事」问过.*拿到用户同意的答复才跑' >/dev/null; then fail "「## 对比」一节代码块外的列表项不应再含：拿到用户同意的答复才跑"; else pass; fi
for t in '文件不存在时，把' '用户不同意时返回' '不存在算一致' '会随窗口变宽而铺满' '改回和现在产品一样的地方去掉声明'; do
  if { outside_cb '## 出原型'; outside_cb '## 对比'; } | grep -F -- "$t" >/dev/null; then fail "代码块外不应含旧散文句：${t}"; else pass; fi
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
