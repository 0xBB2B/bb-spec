#!/usr/bin/env bash
# plan 技术边界与逐字段确认规则校验：读 TECH.md、技术只限已在用和 TECH.md 定下的、简报逐字段列、决策人标记
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
WF="$ROOT/plugins/bb-spec-workflow"
PASS=0
FAIL=0

source "$(dirname "$0")/lib/md.sh"

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local file="$1" text="$2"
  if grep -qF -- "$text" "$WF/$file" 2>/dev/null; then pass; else fail "${file} 缺少：${text}"; fi
}

lacks() {
  local file="$1" text="$2"
  local rc=0
  grep -qF -- "$text" "$WF/$file" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "${file} 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${WF}/${file}" ;;
  esac
}

sec_has() {
  local name="$1" body="$2" text="$3"
  if [[ -z "$body" ]]; then fail "${name} 截不到"; return; fi
  if grep -qF -- "$text" <<<"$body"; then pass; else fail "${name} 缺少：${text}"; fi
}

PLAN=skills/plan/SKILL.md

echo "[plan：技术边界]"
for t in '### 步骤 3：核对技术边界' \
  'plan 用到的技术只限项目里已在用的和 TECH.md 里定下的' \
  'tech-discussion.md' \
  '选定后写进本分支 TECH.md（没有就新建）；在此之前不写 plan 文档' \
  'exec 引入新技术不得超出 TECH.md 里定下的新技术。' \
  '- **TECH.md**：' \
  '它是技术决策，不是子需求文档'; do
  has "$PLAN" "$t"
done
for t in '上面 N 项新技术，你同意引入吗？' \
  '## 新增技术（仅本 plan 引入新技术时存在）' \
  '写 plan 前要引入新技术时单独弹窗问用户' \
  '新技术已在步骤 3 单独确认' \
  '「新增技术」'; do
  lacks "$PLAN" "$t"
done

echo "[plan：步骤 8 逐字段简报与弹窗]"
S7="$(md_section "$WF/$PLAN" '### 步骤 7：判定技术变更')"
S8="$(md_section "$WF/$PLAN" '### 步骤 8：技术变更清单 + 弹窗确认')"
for t in '     字段（N 个）：' \
  '       新增 <名字>：类型 <…>；<必填 / 选填>；默认值 <…>；用途：<…>' \
  '       修改 <名字>：<改了的那一样> <旧> → <新>；<其余几样>没改' \
  '       没改的 N 个：<a>、<b>、<c>' \
  '       删除 <名字>：原来是 <类型、必填与否、用途>；<为什么删>' \
  '请求参数：' \
  '返回字段：' \
  '- 下一步：请逐个字段看上面 N 项，想看完整的成品定义就按每项的 文件:行号 打开 plan；看完在弹窗里确认' \
  '上面技术变更清单（N 项）的每个字段我都看过了，plan 通过并开始执行吗？' \
  '（本轮改过：原来是 …）' \
  '决策人：用户指定' \
  'header 写「技术变更」' \
  '| 已阅读，通过并执行（标推荐） | 提交 plan，然后自动跑 /exec → /doc-update；表、接口、数据格式、配置照 plan 里的成品定义原样写进项目 | 进步骤 9 |' \
  '| 需要修改 | 告诉我哪一项要改，改完重新自检、重新列清单、重新弹窗确认 |'; do
  sec_has "步骤 8" "$S8" "$t"
done

echo "[plan：TECH.md 改动和 PRD 改动同一个 commit]"
S9="$(md_section "$WF/$PLAN" '### 步骤 9：本地 commit + 自动执行')"
sec_has "步骤 9" "$S9" '步骤 3 写过本分支 TECH.md 或步骤 8 改过本分支 PRD 时，这些改动放进同一个 commit'
if grep -qF -- '步骤 8 改过本分支 PRD 时，PRD 的改动放进同一个 commit' <<<"$S9"; then fail "步骤 9 不应含旧句：步骤 8 改过本分支 PRD 时，PRD 的改动放进同一个 commit"; else pass; fi
sec_has "步骤 8" "$S8" '步骤 3 写过本分支 TECH.md 或这次确认流程里改过本分支 PRD、改动还没提交时，选项 1 的说明开头换成「提交 PRD 改动和 plan」'

echo "[plan：算法边界与字段分组写法]"
has "$PLAN" '用到的算法只限 TECH.md 里定下的'
has "$PLAN" '数据格式按它的层级列，子字段写成「父.子」；配置项直接列'
has "$PLAN" '清单和字段都不画成表格'

echo "[plan：约束分组]"
has "$PLAN" '表分「字段（N 个）」「索引（N 个）」「约束（N 个）」，约束写外键和 CHECK 约束'
sec_has "步骤 8" "$S8" '     约束（N 个）：'

echo "[plan：步骤 3 超出技术边界]"
S3="$(md_section "$WF/$PLAN" '### 步骤 3：核对技术边界 + 进行中的 plan')"
if [[ -z "$S3" ]]; then fail "步骤 3 截不到"
else
  l_ask="$(grep -nF -- '弹窗请用户选定' <<<"$S3" | head -1 | cut -d: -f1 || true)"
  l_write="$(grep -nF -- '选定后写进本分支 TECH.md（没有就新建）；在此之前不写 plan 文档' <<<"$S3" | head -1 | cut -d: -f1 || true)"
  l_redo="$(grep -nF -- '按用户的选择重新设计；做不到则停下说明卡在哪一项需求' <<<"$S3" | head -1 | cut -d: -f1 || true)"
  if [[ -n "$l_ask" && -n "$l_write" && -n "$l_redo" && "$l_ask" -lt "$l_write" && "$l_write" -lt "$l_redo" ]]; then pass
  else fail "步骤 3 应依次写：弹窗请用户选定、选定后写进 TECH.md 再写 plan、用户不要时重新设计做不到就停下（${l_ask:-无}/${l_write:-无}/${l_redo:-无}）"; fi
fi

echo "[plan：步骤 7 记字段、步骤 8 一字段一行]"
sec_has "步骤 7" "$S7" '以及每个字段的名字、类型、必填与否、默认值、用途（修改的字段记旧值和新值，删除的记原来的样子和为什么删）'
sec_has "步骤 8" "$S8" '一个字段一行，修改项里没改的字段压成一行「没改的 N 个：…」只列名字'

echo "[plan：步骤 7 决策人与新技术]"
for t in '决策人：用户采纳 AI 建议' '新技术在 TECH.md 里定下，不算技术变更。'; do
  sec_has "步骤 7" "$S7" "$t"
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
