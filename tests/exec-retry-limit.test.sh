#!/usr/bin/env bash
# exec 重试与自修上限校验：实现重试、impl-defect 自修每个 plan 各最多 2 次，无旧上限句子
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
for t in '重试，每个 plan 最多 2 次' \
  '第 2 次重试后仍失败 → 报告用户' \
  '其余 → 不重试，进「归因」'; do
  has "$EXEC" "$t"
done

echo "[exec：impl-defect 自修轮数]"
for t in '每个 plan 最多 2 轮' \
  '每轮 = 补测试(Red) → 改实现(Green) → 重新 Review' \
  '不论是否同一条都计入' \
  '第 2 轮后仍不过 → 标 blocked' \
  '前后都记进「重试与自修」区，计入简报' \
  '按 impl-defect 改实现，占 1 轮自修' \
  '随当轮自修一起做，不另算轮次' \
  '2 轮后复查仍有 ❌'; do
  has "$EXEC" "$t"
done

lacks "$EXEC" '「当前」区如实记一笔'
lacks "$EXEC" '这一区只追加'

echo "[exec：重试与自修记录区]"
for t in '开始前在「重试与自修」区追加一行' \
  '结束后在这一行补上结果' \
  '已记的行不删，步骤完成时不清' \
  '只记了开头、没补结果的行也算一次' \
  '步骤完成时只改三处' \
  '两区随发生随记' \
  '先读出 PROGRESS.md「重试与自修」「无关发现」两区，再 `git rm -r`' \
  '已用的实现重试次数和自修轮数从「重试与自修」区接着数' \
  '- 重试与自修：<每个 plan 实现重试 N 次' \
  '收尾删 plan 目录前读出，写进简报「重试与自修」一行' \
  '## 重试与自修（每次记一条）'; do
  has "$EXEC" "$t"
done
has "$PLAN" '## 重试与自修（每次记一条）'

echo "[exec：测试缺口处理时机]"
has "$EXEC" '应在这次 Review 之后补'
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
