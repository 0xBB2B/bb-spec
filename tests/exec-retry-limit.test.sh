#!/usr/bin/env bash
# exec 重试与自修上限校验：实现重试每个 plan 最多 2 次、impl-defect 自修每个 plan 最多 2 轮，插件与测试目录里无旧上限句子
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PL="$ROOT/plugins"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local file="$1" text="$2"
  if grep -qF -- "$text" "$PL/$file" 2>/dev/null; then pass; else fail "${file} 缺少：${text}"; fi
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

EXEC=bb-spec-workflow/skills/exec/SKILL.md
PLAN=bb-spec-workflow/skills/plan/SKILL.md

echo "[exec：实现重试]"
for t in '反馈错误给 Impl Agent 重试，每个 plan 最多 2 次（重试前后都记进「重试与自修」区）' \
  '第 2 次重试后仍失败 → 报告用户' \
  '其余 → 不重试，进「归因」'; do
  has "$EXEC" "$t"
done

echo "[exec：impl-defect 自修轮数]"
for t in 'impl-defect 且根因确凿（不触碰 PRD）→ 自修，不打断用户' \
  '每个 plan 最多 2 轮；每轮 = 补测试(Red) → 改实现(Green) → 重新 Review（前后都记进「重试与自修」区，计入简报）' \
  '重新 Review 的 ❌ 不论是否同一条都计入这 2 轮；第 2 轮后仍不过 → 标 blocked 上报用户' \
  '按 impl-defect 改实现，占 1 轮自修' \
  '同类位置和测试缺口随当轮自修一起做，不另算轮次；2 轮后复查仍有 ❌ 按上面标 blocked'; do
  has "$EXEC" "$t"
done

lacks "$EXEC" '「当前」区如实记一笔'
lacks "$EXEC" '这一区只追加'

echo "[exec：重试与自修记录区]"
for t in '每次实现重试、每轮自修开始前在「重试与自修」区追加一行' \
  '结束后在这一行补上结果' \
  '已记的行不删，步骤完成时不清' \
  '只记了开头、没补结果的行也算一次' \
  '步骤完成时只改三处' \
  '不整个重写' \
  '「无关发现」「重试与自修」两区随发生随记' \
  '先读出 PROGRESS.md「重试与自修」「无关发现」两区，再 `git rm -r` 删除本主题 plan 目录' \
  '续接时每个 plan 已用的实现重试次数和自修轮数从「重试与自修」区接着数' \
  '- 重试与自修：<每个 plan 实现重试 N 次 / 自修 M 轮（各轮结果）/ 无>' \
  '收尾删 plan 目录前读出，写进简报「重试与自修」一行' \
  '## 重试与自修（每次记一条）'; do
  has "$EXEC" "$t"
done
has "$PLAN" '## 重试与自修（每次记一条）'
if grep -F -- '续接时' "$PL/$EXEC" | grep -qF -- '已记的无关发现从「无关发现」区恢复'; then pass; else fail "exec 续接时那一行缺少：已记的无关发现从「无关发现」区恢复"; fi

echo "[exec：测试缺口处理时机]"
has "$EXEC" '每条测试缺口（⚠️「实现合规但测试未覆盖」和「遗漏」一节）应在这次 Review 之后补'
lacks "$EXEC" '都在本轮补上'

echo "[插件与测试目录：旧上限句子]"
for t in '最多 1 次' '一次自修'; do
  rc=0
  grep -rqF --exclude=exec-retry-limit.test.sh -- "$t" "$PL" "$ROOT/tests" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "plugins/ 或 tests/ 不应含：${t}" ;;
    1) pass ;;
    *) fail "搜索 ${t} 出错" ;;
  esac
done

echo ""
echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
