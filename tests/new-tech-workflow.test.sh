#!/usr/bin/env bash
# 新技术审批规则校验：plan 列清单并一次弹窗、exec 与 impl-engineer 遇到表外新技术先停、prd 确认说明写明会中途停下
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
WF="$ROOT/plugins/bb-spec-workflow"
PASS=0
FAIL=0

source "$(dirname "$0")/lib/md.sh"

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

skill_scope() {
  case "$1" in
    */skills/git-push/SKILL.md|*/skills/prd/SKILL.md|*/skills/revise/SKILL.md) dirname "$1" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

has() {
  local file="$1" text="$2"
  if grep -rqF -- "$text" "$(skill_scope "$WF/$file")" 2>/dev/null; then pass; else fail "${file} 缺少：${text}"; fi
}

lacks() {
  local file="$1" text="$2"
  local rc=0
  grep -rqF -- "$text" "$(skill_scope "$WF/$file")" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "${file} 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${WF}/${file}" ;;
  esac
}

section_has() {
  local file="$1" head="$2" text="$3" body
  body="$(md_section "$WF/$file" "$head" '^## ' | tail -n +2 || true)"
  if grep -qF -- "$text" <<<"$body"; then pass; else fail "${file} 的「${head}」节缺少：${text}"; fi
}

PLAN=skills/plan/SKILL.md
EXEC=skills/exec/SKILL.md
IMPL=agents/impl-engineer.md
PRD=skills/prd/SKILL.md

echo "[plan 列清单并一次弹窗]"
for t in '写 plan 前要引入新技术时单独弹窗问用户' '上面 N 项新技术，你同意引入吗？' \
  '## 新增技术（仅本 plan 引入新技术时存在）' \
  '| 名称 | 类别 | 来源 | 用途 | 现有手段为什么不够 | 替代方案为什么不选 | 版本策略 |'; do
  lacks "$PLAN" "$t"
done
for t in '新增第三方依赖' '| 库名 | 用途 | 版本策略 |' '全部同意，继续' '否决其中几项'; do lacks "$PLAN" "$t"; done

echo "[exec 的新技术守卫]"
for t in '新技术守卫' 'compose.yaml' '.github/workflows/*' '这一步不算完成'; do has "$EXEC" "$t"; done
for t in '新增第三方依赖' '依赖守卫'; do lacks "$EXEC" "$t"; done
for t in '按 version-policy 的新技术清单格式列出，弹窗请用户批准，按其「批准方式」处理' \
  '先写进本分支 TECH.md「技术选型」' \
  '不要任何新技术     → 令子代理改用标准库或项目已在用的技术'; do
  has "$EXEC" "$t"
done
lacks "$EXEC" '用户不同意 → 令子代理改用标准库'
lacks "$EXEC" '先补进对应 plan 的「新增技术」表'
lacks "$EXEC" '「新增技术」表'

echo "[impl-engineer 只引入表内技术]"
for t in '「新技术表」' '没有这张表就一项都不能引入' '方案问题'; do has "$IMPL" "$t"; done
lacks "$IMPL" '「新增技术」表'
for t in '新增第三方库' '装清单外依赖'; do lacks "$IMPL" "$t"; done

echo "[prd 确认弹窗说明]"
has "$PRD" '提交 PRD，然后自动跑 /plan → /exec → /doc-update；plan 里新增或修改表结构、接口、数据格式、配置时请你逐字段确认一次，要用 TECH.md 以外的技术或算法、遇到设计判断时也会停下问你'
lacks "$PRD" '要引入新技术时先问你'
lacks "$PRD" '需要新增第三方依赖'

TEST=agents/test-engineer.md
REVISE=skills/revise/SKILL.md

echo "[exec：整份清单一次批准、子代理上报表外新技术]"
for t in '| 新技术表（TECH.md 里定下的新技术，如有） | ✅ | ✅ | ❌ |' '每次 2a、2b 的子代理返回后，应先做' \
  '本分支 PRD 的 TECH.md 里定下的新技术之外的新技术' '这一步不算完成，不进「归因」' '先写进本分支 TECH.md「技术选型」' \
  '本步骤写过的 TECH.md' 'golang.org/x/*'; do
  has "$EXEC" "$t"
done
step2="$(md_section "$WF/$EXEC" '### 步骤 2：执行当前组')"
for d in '2a. Test — Red：派 test-engineer' '2b. Impl — Green：派 impl-engineer'; do
  line="$(grep -F -- "$d" <<<"$step2" | head -1 || true)"
  if [[ -z "$line" ]]; then fail "exec 步骤 2 找不到派工行：${d}"
  elif grep -qF -- '新技术表（如有）' <<<"$line"; then pass
  else fail "exec 步骤 2「${d}」行没有传新技术表（如有）"; fi
done
guard="$(md_section "$WF/$EXEC" '### 步骤 2：执行当前组' | grep -F -- '最终"同意"' | head -1 || true)"
if [[ -z "$guard" ]]; then fail 'exec 新技术守卫缺少「最终"同意"」分支'
elif grep -qE -- 'TECH\.md「技术选型」.*，再重派这一步$' <<<"$guard"; then pass
else fail 'exec 新技术守卫「最终"同意"」分支里，写进 TECH.md 之后没有紧接「再重派这一步」'; fi
lacks "$EXEC" '| 新增技术表（plan「新增技术」区，如有） | ✅ | ✅ | ❌ |'
lacks "$EXEC" '新增技术表'
has "$EXEC" '撤回本步骤引入的表外项：依赖和配置条目，以及本 plan 文件里引用它们的代码（同组其他 plan 的改动不动）'
lacks "$EXEC" '只撤这些项'

echo "[plan：改清单、写文档时机、自检]"
for t in '只替换提到的项，整份清单再列一遍' '直到用户选"同意"；在此之前不写 plan 文档' '用户已选"同意"（没有新技术则未询问）' '没有新技术 → 不列清单、不问' \
  '七栏内容和清单一致' '弹窗前先自查' '不合格的先改好'; do
  lacks "$PLAN" "$t"
done
has "$PLAN" '代码里直接引用的间接依赖也算'
has "$PLAN" '插件默认栈和用户点名的也列'

echo "[impl-engineer：新技术判定范围]"
for t in 'golang.org/x/*' '间接依赖' '升级已在用依赖的版本不算'; do has "$IMPL" "$t"; done

echo "[test-engineer 只引入表内技术]"
for t in 'new_tech_table' '「新技术表」' '测试库、测试工具也算' '没有这张表就一项都不能引入'; do has "$TEST" "$t"; done
lacks "$TEST" '「新增技术」表'
section_has "$TEST" '## 输入' '### 新技术表'
NEW_TECH_SEC="$(md_section "$WF/$TEST" '### 新技术表' | tail -n +2 || true)"
if [[ -n "$(md_grep_n - '^\{new_tech_table\}$' <<<"$NEW_TECH_SEC")" ]]; then pass; else fail "${TEST} 的「### 新技术表」小节代码块外没有单独一行 {new_tech_table}"; fi

echo "[revise 拦新技术]"
for t in '+ 不引入新技术。' 'version-policy' '新技术表（如有）'; do
  has "$REVISE" "$t"
done
for t in '「新增技术」表' '新增技术表'; do lacks "$REVISE" "$t"; done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
