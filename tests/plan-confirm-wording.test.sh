#!/usr/bin/env bash
# /prd 确认弹窗、五份 README、流水线图、插件描述里的批准说法一致，旧说法清除
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local file="$1" text="$2"
  if [[ ! -r "$ROOT/$file" ]]; then fail "读不到 ${file}"; return; fi
  if grep -qF -- "$text" "$ROOT/$file"; then pass; else fail "${file} 缺少：${text}"; fi
}

lacks_in() {
  local text="$1"; shift
  local rc=0
  grep -rqF -- "$text" "$@" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到搜索范围" ;;
  esac
}

echo "[write-files 弹窗说明]"
has plugins/bb-spec-workflow/skills/prd/references/write-files.md '| 已阅读，通过并执行（标推荐） | 提交 PRD，然后自动跑 /plan → /exec → /doc-update；plan 里新增或修改表结构、接口、数据格式、配置时请你逐字段确认一次，要用 TECH.md 以外的技术或算法、遇到设计判断时也会停下问你 | 进步骤 10 |'

echo "[README 新文字]"
has README.md '落盘 PRD(有技术决策时连同 TECH.md)+ AGENTS.md 后请你读完批准需求'
has README.md ' ══► 自动衔接(plan 有技术变更、要用 TECH.md 以外的技术或需设计裁决时停下)'
has README.md '写进 PRD 目录的 TECH.md'
has README.md '(DDL / API 契约 / 数据格式 / 配置)'
has README.md '(在 `/prd` 技术方案讨论里选定、写进 TECH.md 的视为已批准)'
has README.md '把每项的字段逐行列在简报里(修改的标出旧 → 新)请你逐字段确认后再跑 `/exec`'

has README.zh-TW.md '落盤 PRD(有技術決策時連同 TECH.md)+ AGENTS.md 後請你讀完核可需求'
has README.zh-TW.md '(DDL / API 契約 / 資料格式 / 設定)'
has README.zh-TW.md '把每項的欄位逐行列在簡報裡(修改的標出舊 → 新)請你逐欄位確認後再跑 `/exec`'

has README.en.md 'writes the PRD (plus TECH.md when there are tech decisions) + AGENTS.md for you to read and approve the requirement'
has README.en.md '(DDL / API contracts / data formats / config)'
has README.en.md 'the summary lists every field of each item line by line (changes shown as old → new) for you to confirm before running `/exec`, and with no tech change it runs `/exec` straight away'

has README.ja.md 'PRD(技術決定がある時は TECH.md も)+ AGENTS.md を書き出し'
has README.ja.md '(DDL / API 契約 / データ形式 / 設定)'
has README.ja.md '各項目のフィールドを 1 行ずつサマリーに並べ(変更は旧 → 新で示す)、フィールドごとに確認を取ってから `/exec` を実行'

has README.ko.md 'PRD(기술 결정이 있으면 TECH.md도)+ AGENTS.md를 작성하고'
has README.ko.md '(DDL / API 계약 / 데이터 형식 / 설정)'
has README.ko.md '각 항목의 필드를 한 줄씩 요약에 나열하고(변경은 이전 → 이후로 표시) 필드별로 확인을 받은 뒤 `/exec`를 실행'

echo "[五份 README 的 /plan 条目 TECH.md 次数与整份旧说法]"
for f in README.md README.zh-TW.md README.en.md README.ja.md README.ko.md; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "读不到 ${f}"; continue; fi
  block="$(awk '/^- \*\*`\/plan`\*\*/ { found = 1; print; next } found && /^- \*\*/ { exit } found' "$ROOT/$f")"
  if [[ -z "$block" ]]; then fail "${f} 截不到 /plan 条目"; continue; fi
  n="$( (grep -oF -- 'TECH.md' <<<"$block" || true) | wc -l | tr -d ' ')"
  if [[ "$n" -ge 3 ]]; then pass; else fail "${f} 的 /plan 条目中 TECH.md 只出现 ${n} 次，应不少于 3 次"; fi
  for t in '新增技术」表' 'new-tech table' '要引入新技术时先问你' '要**引入新技术**时在写 plan 前停下' 'when **new tech** is needed it stops before writing the plan' '新技術」表' '新技術表' '新技術の導入や plan の技術変更' '새 기술 도입이나 plan의 기술 변경' '新技術、plan 有技術變更' '要用新技術、plan 有技術變更' 'new tech, plan tech changes'; do
    if grep -qF -- "$t" "$ROOT/$f"; then fail "${f} 不应含：${t}"; else pass; fi
  done
done

echo "[速查表 /prd 行不写无条件的 TECH.md]"
for f in README.zh-TW.md README.en.md README.ja.md README.ko.md; do
  if [[ ! -r "$ROOT/$f" ]]; then fail "读不到 ${f}"; continue; fi
  if grep -qF -- 'PRD + TECH.md + AGENTS.md' "$ROOT/$f"; then fail "${f} 不应含：PRD + TECH.md + AGENTS.md"; else pass; fi
done

echo "[/plan 要点缩进]"
for entry in 'README.md|由 `/prd` 自动调用' 'README.zh-TW.md|由 `/prd` 自動呼叫' 'README.en.md|Auto-invoked by `/prd`' 'README.ja.md|`/prd` から自動呼び出し' 'README.ko.md|`/prd`가 자동 호출'; do
  f="${entry%%|*}"; t="${entry#*|}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "读不到 ${f}"; continue; fi
  if grep -F -- "- ${t}" "$ROOT/$f" | grep -qE '^ {2}- '; then pass; else fail "${f} 的 /plan 要点「${t}」行首应为恰好 2 个空格 + \"- \""; fi
done

echo "[流水线图 →Review 列位]"
for entry in README.md:20 README.zh-TW.md:20 README.en.md:21 README.ja.md:20 README.ko.md:20; do
  f="${entry%%:*}"; n="${entry##*:}"
  if [[ ! -r "$ROOT/$f" ]]; then fail "读不到 ${f}"; continue; fi
  lines="$(grep -F -- '→Review' "$ROOT/$f" || true)"
  if [[ "$lines" =~ ^\ {$n}→Review$ ]]; then pass; else fail "${f} 的 →Review 行应为 ${n} 个空格 + →Review，实际：${lines}"; fi
done

echo "[插件描述]"
has .claude-plugin/marketplace.json '技术选型和算法由用户选定并记进 TECH.md'
has .claude-plugin/marketplace.json '技术变更逐字段请用户确认'
has plugins/bb-spec-workflow/.claude-plugin/plugin.json '技术选型和算法由用户选定并记进 TECH.md'
has plugins/bb-spec-workflow/.claude-plugin/plugin.json '技术变更逐字段请用户确认'
lacks_in '新技术、技术变更先请用户确认' "$ROOT/.claude-plugin/marketplace.json" "$ROOT/plugins/bb-spec-workflow/.claude-plugin/plugin.json"
for f in .claude-plugin/marketplace.json plugins/bb-spec-workflow/.claude-plugin/plugin.json; do
  if python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$ROOT/$f" 2>/dev/null; then pass; else fail "${f} 不是合法 JSON"; fi
done

echo "[旧说法清除]"
SCOPE=("$ROOT/plugins" "$ROOT/README.md" "$ROOT/README.zh-TW.md" "$ROOT/README.en.md" "$ROOT/README.ja.md" "$ROOT/README.ko.md" "$ROOT/site" "$ROOT/DESIGN.md" "$ROOT/.claude-plugin/marketplace.json")
for t in 只批准这一次 只批准一次 唯一一次批准 一次批准 批准一次 读完确认一次 只有要引入新技术时才停下 只在需要引入新技术时停下 '只有需要**引入新技术**时才停下' 仅需引入新技术或需设计裁决时停下 \
  只核可這一次 唯一一次核可 讀完確認一次 一次核准 '只有需要**引入新技術**時才停下' 僅需引入新技術或需設計裁決時停下 \
  'approve once' 'the only approval' 'Stops only when new tech' 'stops only for new tech' 'it stops only when **new tech**' 'for a single approval' \
  '1 回承認' '承認はこの 1 回だけ' 唯一の承認 必要な時だけ止まり '新技術の導入や設計判断が必要な時のみ停止' 一度で承認 \
  '한 번 승인' '이 한 번만 승인' '유일한 승인' '필요할 때만 멈추고' '새 기술 도입이나 설계 판단이 필요할 때만 멈춤' '한 번에 승인'; do
  lacks_in "$t" "${SCOPE[@]}"
done

echo "[DESIGN.md：标签只在表格一节]"
source "$(dirname "$0")/lib/md.sh"
PIPE="$(md_section "$ROOT/DESIGN.md" '### 流水线图')"
TABLE="$(md_section "$ROOT/DESIGN.md" '### 表格')"
if [[ -z "$TABLE" ]]; then fail "DESIGN.md「表格」一节截不到"
elif grep -qF -- '子插件名后面的标签 `<span class="badge">`：1px primary 边框、primary 文字、圆角 4px、内边距 0 8px、12px/20px；全站只有这里用标签' <<<"$TABLE"; then pass
else fail "DESIGN.md「表格」一节缺少标签规格"; fi
if [[ -z "$PIPE" ]]; then fail "DESIGN.md「流水线图」一节截不到"
elif grep -qF -- 'badge' <<<"$PIPE"; then fail "DESIGN.md「流水线图」一节不应含 badge"
else pass; fi

echo "通过 ${PASS}，失败 ${FAIL}"
[[ "$FAIL" -eq 0 ]]
