#!/usr/bin/env bash
# 同根因位置规则校验：revise 修问题前搜同根因位置并分三种处理、code-constraints 把它们划进必改范围、impl-engineer 表外发现只上报
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PL="$ROOT/plugins"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
source "$(dirname "$0")/lib/md.sh"

skill_scope() {
  case "$1" in
    */skills/git-push/SKILL.md|*/skills/prd/SKILL.md|*/skills/revise/SKILL.md) dirname "$1" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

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
  if grep -rqF -- "$text" "$(skill_scope "$PL/$file")" 2>/dev/null; then pass; else fail "${file} 缺少：${text}"; fi
}

lacks() {
  local file="$1" text="$2"
  local rc=0
  grep -rqF -- "$text" "$(skill_scope "$PL/$file")" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "${file} 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${PL}/${file}" ;;
  esac
}

REVISE=bb-spec-workflow/skills/revise/SKILL.md
CC=bb-spec-core/skills/code-constraints/SKILL.md
IMPL=bb-spec-workflow/agents/impl-engineer.md

echo "[revise：搜索时机、范围与三种处理]"
for t in '## 同根因搜索' '去向是转 `/prd` 的跳过' '同一个文件里的另一种缺陷不算' \
  '每个用到这段代码的代码仓库都搜' '| 一起修 |' '| 不用修 |' '| 另开需求 |' \
  '用 AskUserQuestion 只问这一处' '通报后直接进步骤 3'; do
  has "$REVISE" "$t"
done

echo "[revise：诊断模板]"
for t in '## 同根因位置（去向是转 /prd 时不写这一节）' '| # | 位置 | 类别 | 处理 | 理由 |' \
  '共 N 处：一起修 A 处，不用修 B 处，另开需求 C 处。' \
  '同根因位置：搜过了，没有其他位置（搜了：<函数名或关键词>）'; do
  has "$REVISE" "$t"
done

echo "[revise：授权、测试、提交、多处合并、简报]"
for t in '改它们不用另外请用户批准' '用户一次报了多处：先各自定根因' '根因相同 → 合并成一个问题，步骤 2 只搜一次同根因位置' \
  '每个位置至少一个先失败的用例' '全部改动进同一次本地 commit' \
  '（用户报的那一处和全部「一起修」位置合计）' \
  '- 同根因位置：共 N 处，修了 A 处，不用修 B 处，另开需求 C 处'; do
  has "$REVISE" "$t"
done

echo "[revise：旧用词清除]"
for t in '兄弟位点' '主位点' '多位点同类问题'; do lacks "$REVISE" "$t"; done

echo "[code-constraints：同根因位置属必改范围]"
for t in '修问题时，同根因位置属于应改的范围' '同根因位置在清单之内，改它们不用另外批准' \
  '由派工方核实后并入本轮'; do
  has "$CC" "$t"
done

echo "[impl-engineer：表外同根因位置只上报]"
for t in '### 表外同根因位置（无则写"无"）' '不自己改，在报告「表外同根因位置」小节写明'; do
  has "$IMPL" "$t"
done

echo "[revise：搜索范围、核实与分歧处理]"
for t in '调用了出问题的那段代码，或读了出问题的那份数据，会受同一个缺陷影响' \
  '在别处独立写了同样的错误写法' '出问题的代码所在的整个仓库' \
  '搜到的每个位置应读过代码再下结论' '本轮不改它，其他位置照常修' \
  '根因不同 → 各自诊断、各搜各的' 'Review Agent 逐个位置给结论' \
  '主 agent 读代码核实，成立的补进步骤 2 的表' '另开需求的逐条列位置和原因'; do
  has "$REVISE" "$t"
done

echo "[revise：停下提问条件、表范围、派工与提交]"
for t in '诊断阶段只在三种情况停下' \
  '期望行为本身有分歧、需附「冲突分析简报」 → 等用户裁决' \
  '某个同根因位置有多种合理修法、用户看到的结果不同 → 只就这一处提问' \
  '在通报诊断结果之后、进步骤 3 之前，用 AskUserQuestion 只问这一处' \
  '位置在另一个仓库、且要两边协调着改的也算' \
  '用户报的那一处不进表、不算在内' \
  '逐个位置写出受影响的行为和入口场景（不传 `文件:行号`，它看不到实现路径）' \
  '全部改动进同一次本地 commit（多仓库时每个仓库各一次）' \
  '走轻量修复、主 agent 自己改时发现表外位置'; do
  has "$REVISE" "$t"
done
for t in '为它们再派一轮 Test → Impl → Review' '合计超出轻量修复条件的改走三 Agent 流程'; do has "$REVISE" "$t"; done
lacks "$REVISE" '仅两种情况停下'

echo "[code-constraints：表外同根因位置上报]"
has "$CC" '同一个文件里的另一种缺陷不算，清单没列到的同根因位置按 R3.3 上报'

PRD_REVIEWER=bb-spec-workflow/agents/prd-reviewer.md
PRE_REVIEWER=bb-spec-workflow/agents/pre-reviewer.md
EXEC=bb-spec-workflow/skills/exec/SKILL.md
GIT_PUSH=bb-spec-workflow/skills/git-push/SKILL.md

echo "[prd-reviewer：同类位置搜索与报告]"
for t in '7. 同类位置：' '都要在变更文件之外搜整个仓库' '同类位置：已搜，无' \
  '代码纪律违规和 DESIGN.md 对照的问题不搜' '只列出，不修改' '  - 同类位置：' \
  '并附上变更文件之外的同类位置' '不得修改文件，不得操作 git'; do
  has "$PRD_REVIEWER" "$t"
done

echo "[pre-reviewer：测试缺口]"
for t in '找到实现、找不到测试 = 测试缺口' '不计入违规，不影响 PASS|FAIL' '## 测试缺口（无则写"无"）'; do
  has "$PRE_REVIEWER" "$t"
done

echo "[exec：同类位置核实与测试缺口当轮补]"
for t in '同类位置（Review 每条问题下列的）' '测试缺口当轮补' \
  '这 N 条测试缺口当轮补不了，怎么办？' '选项依次是"不补"（说明：简报里记下没补和原因）、"换个办法补"（说明：你告诉我用什么办法测）' \
  '- 同类位置：<核实成立并已修 N 处' \
  '只有测试缺口、没有 ❌    → 「测试缺口当轮补」，不进归因' \
  '- **本 plan 测试**：本 plan 测试文件，加上修复时新加或改过用例的测试文件。' \
  '同类位置和测试缺口随当轮自修一起做，不另算轮次；2 轮后复查仍有 ❌ 按上面标 blocked。修复后的回归只跑本 plan 测试 + PRD 合规检查。'; do
  has "$EXEC" "$t"
done
SEC_SIM="$(md_section "$PL/$EXEC" '同类位置（Review 每条问题下列的）' '^测试缺口当轮补')"
for t in '成立   → 和问题同一轮修完，不用另请批准；每个位置至少补一个用例（给 Test Agent 传受影响的行为和入口场景，不传 `文件:行号`）' \
  '不成立 → 在简报「同类位置」写明位置和理由' \
  '在同组其他 plan 的目录里 → 等那个 plan 做完再修；它 blocked 则记为本 plan 的阻塞项'; do
  if grep -qF -- "$t" <<<"$SEC_SIM"; then pass; else fail "exec「同类位置」段缺少：${t}"; fi
done
SEC_GAP="$(md_section "$PL/$EXEC" '测试缺口当轮补' '^## ')"
for t in '每条测试缺口（⚠️「实现合规但测试未覆盖」和「遗漏」一节）应在这次 Review 之后补：派 Test Agent 补测试 → 跑本 plan 测试 → 交 Review Agent 复查' \
  '补的测试直接通过 → 补完' '失败 → 按 impl-defect 改实现，占 1 轮自修' \
  '→ 选"不补"：简报「待解决」写哪一条、原因、用户哪天定的；此外「待解决」不得留测试缺口'; do
  if grep -qF -- "$t" <<<"$SEC_GAP"; then pass; else fail "exec「测试缺口当轮补」段缺少：${t}"; fi
done
lacks "$EXEC" '改实现直到通过'

echo "[revise：Review 结果处理与测试缺口]"
for t in '## 处理 Review 结果' '成立   → 补进步骤 2 的「同根因位置」表' \
  '这 N 条测试缺口当轮补不了，怎么办？' \
  '选项依次是"不补"（说明：简报里记下没补和原因）、"换个办法补"（说明：你告诉我用什么办法测）' \
  '除此之外「待解决」里不留测试缺口' '给 test-engineer 传受影响的行为和入口场景，不传 `文件:行号`'; do
  has "$REVISE" "$t"
done

echo "[git-push：测试缺口分流]"
for t in 'PASS 且「测试缺口」为无 → 跳到 4.5.3' 'PASS 但有测试缺口' '和全部测试缺口作为参数传入'; do
  has "$GIT_PUSH" "$t"
done

echo "[审查后补：revise 的测试缺口来源与不成立位置的去处]"
for t in '以及 `/git-push` 分支自查传来的「测试缺口」' \
  '按 impl-defect 改实现直到通过' \
  '把这几条交 prd-reviewer 复查' \
  'Review 报的同类位置核实不成立的算进「不用修」' \
  '不成立 → 也补进步骤 2 的表，处理写「不用修」；写进完成简报「同根因位置」一行的「不用修」' \
  '⚠️「实现合规但测试未覆盖」和「遗漏」一节的条目' \
  '传进来的只有测试缺口（如 `/git-push` 分支自查传来的）：跳过步骤 2 的归因和同根因搜索' \
  '直接按步骤 3「处理 Review 结果」补测试'; do
  has "$REVISE" "$t"
done
lacks "$REVISE" '不成立的同类位置（位置 + 理由）'

echo "[审查后补：git-push 读测试缺口一节；prd-reviewer 两类位置]"
has "$GIT_PUSH" '`## 违规项` → `## 测试缺口` → `## 备注`'
has "$GIT_PUSH" '测试缺口交 /revise 补上'
has "$PRD_REVIEWER" '调用了出问题的那段代码、会受同一缺陷影响的位置；别处独立写的同样错误写法'
has "$PRD_REVIEWER" '  - 同类位置：写法同上一条'

TEST_ENGINEER=bb-spec-workflow/agents/test-engineer.md

echo "[无关发现：exec、revise、git-push 共有]"
for f in "$EXEC" "$REVISE" "$GIT_PUSH"; do
  for t in '上面 N 条无关发现，处理哪些？' \
    '选项依次是"全部处理"（说明：在当前分支修完，进同一个 PR）、"都不处理"（说明：留在简报的待解决里）' \
    '| # | 位置 | 问题 | 不处理的后果 | 估计用时 |' \
    '能在当前分支修的' '要另开需求的' \
    '本会话里已经问过的条目不再问' '只问新的'; do
    if [[ "$t" == '能在当前分支修的' || "$t" == '要另开需求的' ]]; then
      if grep -rqxE -- "[[:space:]]*${t}" "$(skill_scope "$PL/$f")" 2>/dev/null; then pass; else fail "${f} 缺少不加粗的整行小标题：${t}"; fi
    else
      has "$f" "$t"
    fi
  done
done

echo "[无关发现：exec、revise 共有]"
for f in "$EXEC" "$REVISE"; do
  for t in '发现时只记不改' '标"未验证"并写怎么验证' \
    '不新开分支' '标明要走 `/prd`' '- 无关发现：<见下方清单 / 无>'; do
    has "$f" "$t"
  done
done
for t in '两段都为空                 → 简报写「无关发现：无」，不弹窗' '只有「要另开需求的」有内容 → 不弹窗'; do has "$REVISE" "$t"; done
for t in '「能在当前分支修的」为空 → 不弹窗；两段都空时简报写「无关发现：无」'; do has "$EXEC" "$t"; done

echo "[无关发现：exec]"
for t in '## 无关发现' '⑥ 输出完成简报 ⑦ 按下方「收尾时的常驻服务」和「无关发现」弹窗' \
  '一次全部交 `Skill bb-spec-workflow:revise`'; do
  has "$EXEC" "$t"
done

echo "[无关发现：revise]"
for t in '### 无关发现' '本次 `/revise` 是 `/exec`、`/git-push` 的某一步用 Skill 工具调起的' '不是用户直接输入的' \
  '本流程不弹窗'; do
  has "$REVISE" "$t"
done
UF="$PL/$(dirname "$REVISE")/references/unrelated-findings.md"
UF_CASE="$(awk '/^```/{n++; next} n % 2 == 1' "$UF" 2>/dev/null | awk '/^用户直接调用/{on=1; print; next} on && /^[ \t]/{print; next} on{exit}')"
if grep -qF -- '→ 弹一次窗：AskUserQuestion' <<<"$UF_CASE" && [[ -n "$UF_CASE" ]]; then pass; else fail "revise/references/unrelated-findings.md 判断块里「用户直接调用」分支下缺少：→ 弹一次窗：AskUserQuestion"; fi
if grep -qxF -- '用户直接调用，或由 /exec、/git-push 以外的流程（如 /test-webview）调起' <<<"$UF_CASE"; then pass; else fail "revise/references/unrelated-findings.md 判断块缺少整行：用户直接调用，或由 /exec、/git-push 以外的流程（如 /test-webview）调起"; fi

echo "[无关发现：git-push]"
for t in '## 4.6 无关发现（推送之前问一次）' '修完重跑 4.3 全量测试' '### 合并之后才发现的' \
  '进同一个 PR' '→ 无关发现一次问 →' '→推送前把无关发现合成一张清单一次问→推送'; do
  has "$GIT_PUSH" "$t"
done
GP_BODY="$(skill_cat "$PL/$GIT_PUSH" 2>/dev/null || true)"
c46=$(md_grep_n - '^## 4\.6 ' <<<"$GP_BODY" | wc -l | tr -d ' ')
c5=$(md_grep_n - '^## 5\. 推送到远程$' <<<"$GP_BODY" | wc -l | tr -d ' ')
n46=$(md_grep_n - '^## 4\.6 ' <<<"$GP_BODY" | head -1 | cut -d: -f1 || true)
n5=$(md_grep_n - '^## 5\. 推送到远程$' <<<"$GP_BODY" | head -1 | cut -d: -f1 || true)
if [[ "$c46" == 1 && "$c5" == 1 && -n "$n46" && -n "$n5" && "$n46" -lt "$n5" ]]; then pass; else fail "git-push 中 ## 4.6 应在 ## 5. 推送到远程 之前（4.6 行=${n46:-无}，5 行=${n5:-无}）"; fi

echo "[无关发现：code-constraints]"
has "$CC" '记进产出报告的「无关发现」小节'
has "$CC" '由派工方收尾时合成清单一次问用户'
lacks "$CC" '提出后续单独处理'
lacks "$CC" '列清单写入产出报告，经用户批准后再清'

echo "[无关发现：子代理报告小节]"
has "$IMPL" '### 无关发现（无则写"无"）'
has "$TEST_ENGINEER" '### 无关发现（无则写"无"）'
has "$PRD_REVIEWER" '## 无关发现（无则写"无"）'

echo "[审查后补：无关发现的边界、多仓库、弹窗后的记录]"
for t in '同根因位置和 Review 报告的「同类位置」不算' \
  '修代码错误、清过期内容、改不准的文档 → 能在当前分支修的' \
  '要新增功能，或要改变已有功能的行为   → 要另开需求的' \
  '用户在「其他」里填编号（如 `1,3`）时只取这几条' \
  '弹窗之后补进完成简报的「待解决」' \
  '收尾时合成一张清单，跟在完成简报后面'; do has "$REVISE" "$t"; done
for t in '修代码错误、清过期内容、改不准的文档 → 能在当前分支修' '新增功能或改已有行为 → 要另开需求' \
  '「其他」里填编号（如 `1,3`）→ 只取这几条' \
  '没选中的、要另开需求的 → 弹窗后补进简报「待解决」，逐条带位置；要另开需求的标明要走 `/prd`' \
  '是本主题最后一个未完成的 plan → 按「全部完成」收尾，只在第 ⑦ 步弹窗' \
  '否则 → 输出简报，按「无关发现」弹窗，有静不了音的测试没跑时一起问，停' \
  'revise 交回新的无关发现、静不了音的测试 → 这一轮修完再问一次，只问新的' \
  '- 收尾时在简报后输出清单：' \
  '否则 → AskUserQuestion「上面 N 条无关发现，处理哪些？」，选项依次是"全部处理"（说明：在当前分支修完，进同一个 PR）、"都不处理"（说明：留在简报的待解决里）' \
  '⑥ 输出完成简报 ⑦ 按下方「收尾时的常驻服务」和「无关发现」弹窗，有静不了音的测试没跑时也问，要问的都放进同一次 AskUserQuestion'; do has "$EXEC" "$t"; done
has "$REVISE" '跟在完成简报后面'
for t in '还没验证的推测标"未验证"并写怎么验证' \
  '能在当前分支修的：修代码错误、清过期内容、改不准的文档。要另开需求的：要新增功能，或要改变已有功能的行为' \
  '多仓库时把各仓库的无关发现合成一张清单，只问一次' \
  '把选中的条目一次全部传入' \
  '修完重跑 4.3 全量测试和 4.5 分支自查' \
  '重新生成 PR 草稿（含 `Requirement:` 行）' \
  '在 `/git-push` 结束时的回复里列进「待解决」' \
  '步骤 8 清理完之后' \
  '修完再运行一次 `/git-push`' \
  '4.6 的无关发现各仓库合成一张清单只问一次'; do
  has "$GIT_PUSH" "$t"
done
lacks "$GIT_PUSH" '写进最后的总结'

echo "[无关的安全 / 鲁棒性 / 性能问题也只记不改]"
has "$CC" '唯一例外是本次改动涉及的代码里的安全性 / 鲁棒性 / 性能修复'
has "$CC" '和本次问题无关的安全性 / 鲁棒性 / 性能问题同样记进「无关发现」'
lacks "$CC" '唯一例外是安全性 / 鲁棒性 / 性能修复'
for f in "$REVISE" "$GIT_PUSH"; do has "$f" '无关的安全性、鲁棒性、性能问题也算'; done
has "$EXEC" '定义：执行中发现、和本需求根因不同的问题（含无关的安全、鲁棒、性能问题），来源包括主 Agent 读代码所见、子代理和 Review 报告的「无关发现」小节。同根因位置和「同类位置」不算，它们当轮修完。'

echo "[复查后补：边界、断点续接、合并后的选项]"
PLAN=bb-spec-workflow/skills/plan/SKILL.md
has "$CC" '本次改动涉及的代码里的安全性 / 鲁棒性 / 性能问题按 R3.3 处理'
has "$REVISE" '子代理和 Review 报告「无关发现」小节里的都算'
for f in "$EXEC" "$REVISE"; do lacks "$f" 'Review 报告里的都算'; done
has "$EXEC" '- 发现时只记不改：主 Agent 和子代理不得动手。应记位置（`文件:行号`）、一句话问题、不处理的后果、估计用时；推测标"未验证"并写怎么验证；并追加到 PROGRESS.md「无关发现」区。'
has "$EXEC" '## 无关发现（发现一条记一条）'
has "$PLAN" '## 无关发现（发现一条记一条）'
has "$GIT_PUSH" '用户在「其他」里填编号（如 `1,3`）时只取这几条'
has "$GIT_PUSH" '下文说的简报，指 `/git-push` 结束时的那条回复'
has "$GIT_PUSH" '所有选中的条目进同一个新 PR'
has "$GIT_PUSH" '"全部处理"的说明改成"开一个新分支修完，进同一个新 PR"'
has "$GIT_PUSH" '各仓库都走到 4.6 再统一问，问完才推送'

echo "[分支自查后补]"
has "$REVISE" '用户在哪天定的'
has "$EXEC" '- 待解决：<阻塞项、用户选了"不补"的测试缺口（哪一条 + 原因 + 用户哪天定的）/ 无>'
has "$REVISE" '理由带那段代码的 `文件:行号`'
has "$REVISE" '要新增设计、或要改变用户原本想要的行为才能修'
has "$REVISE" '通报不阻断，展示后直接进入步骤 3。诊断阶段只在三种情况停下：'
has "$REVISE" '附「冲突分析简报」           → 等用户裁决方向'
has "$REVISE" '不成立 → 也补进步骤 2 的表，处理写「不用修」'
has "$REVISE" '由主 agent 逐个位置核对'

echo "[code-constraints：R1.8 自证语出路写成表格]"
has "$CC" '| 真的关心这项保证 | 在 CI / lint 里做检查（如凭据扫描、goleak） |'
has "$CC" '| 其他情况 | 删掉 |'
has "$CC" '自证语对读者零信息量，还随项目策略变化漂移'
lacks "$CC" '真的关心 → 在 CI / lint 里做检查（如凭据扫描、goleak）；否则删掉'

echo "[config-constraints：载体三选一]"
CFG=bb-spec-backend/skills/config-constraints/SKILL.md
has "$CFG" '应按「是否热更 + 是否涉密 + 是否业务方维护」三个维度三选一落到对应载体，不得混用：'
lacks "$CFG" '三个维度二选一落到对应载体'

echo "[golang-testing：table-driven 规则]"
GT=bb-spec-backend/skills/golang-testing/SKILL.md
has "$GT" '测试文件必须 1:1 对应实现文件（foo_test.go 必有 foo.go）；默认 table-driven + t.Run 子测试；'
has "$GT" '## Table-driven 测试'
has "$GT" '新写的 Go 测试应优先写成 table-driven：用例列成表，每行用 `t.Run(tt.name, ...)` 跑成子测试。项目里已有的测试是平铺写法时，新加的用例同样应写成 table-driven。'
has "$GT" '原因：真实项目里模型倾向照抄已有测试的写法，不写这条就很少用 table-driven。'
lacks "$GT" 't.Parallel'
has "$GT" 'func TestParseConfig(t *testing.T) {'
has "$GT" '{"invalid JSON", `{bad}`, nil, true},'
has "$GT" 't.Run(tt.name, func(t *testing.T) {'
has "$GT" 'if !reflect.DeepEqual(got, tt.want) {'

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
