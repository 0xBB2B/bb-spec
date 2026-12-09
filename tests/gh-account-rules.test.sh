#!/usr/bin/env bash
# gh 账号按仓库选定规则校验
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PUSH_DIR="$ROOT/plugins/bb-spec-workflow/skills/git-push"
PUSH_SKILL="$PUSH_DIR/SKILL.md"
PUSH_REF="$PUSH_DIR/references/gh-account.md"
PUSH_CREATE_PR="$PUSH_DIR/references/create-pr.md"
PUSH_HANDLE_PR="$PUSH_DIR/references/handle-pr.md"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

has() {
  local target="$1" text="$2"
  local rc=0
  grep -rqF -- "$text" "$target" 2>/dev/null || rc=$?
  case "$rc" in
    0) pass ;;
    1) fail "${target##*/} 缺少：${text}" ;;
    *) fail "读不到 ${target}" ;;
  esac
}

lacks() {
  local target="$1" text="$2"
  local rc=0
  grep -rqF -- "$text" "$target" 2>/dev/null || rc=$?
  case "$rc" in
    0) fail "${target##*/} 不应含：${text}" ;;
    1) pass ;;
    *) fail "读不到 ${target}" ;;
  esac
}

line_of() {
  grep -nF -- "$2" "$1" 2>/dev/null | head -n1 | cut -d: -f1 || true
}

before() {
  local file="$1" a="$2" b="$3"
  local la lb
  la="$(line_of "$file" "$a")"
  lb="$(line_of "$file" "$b")"
  if [ -n "$la" ] && [ -n "$lb" ] && [ "$la" -lt "$lb" ]; then
    pass
  else
    fail "${file##*/} 标题顺序不对：「${a}」应在「${b}」之前"
  fi
}

echo "[git-push 选账号规则]"
has "$PUSH_SKILL" '## 1.5 选定 GitHub 账号'
before "$PUSH_SKILL" '## 1. 识别范围' '## 1.5 选定 GitHub 账号'
before "$PUSH_SKILL" '## 1.5 选定 GitHub 账号' '## 2. 确认分支'
has "$PUSH_SKILL" '每条 gh 命令（含 `pr-status.sh`）前加 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) `'
has "$PUSH_SKILL" '之后 git 命令照原样写'
has "$PUSH_SKILL" '走到这一步先读 `references/gh-account.md`'
has "$PUSH_SKILL" '按仓库选定有写权限的 gh 账号（不切全局账号）'
has "$PUSH_SKILL" '**选 GitHub 账号** →'
has "$PUSH_SKILL" '每个仓库独立执行 1.5-8'

if [ -f "$PUSH_REF" ]; then
  first="$(head -n1 "$PUSH_REF")"
  case "$first" in
    '> 用在 /'*) pass ;;
    *) fail "gh-account.md 第一行应以「> 用在 /」开头" ;;
  esac
else
  fail "读不到 ${PUSH_REF}"
fi
has "$PUSH_REF" 'gh-account.sh select "$(git remote get-url origin)" .'
has "$PUSH_REF" 'gh-account.sh record . <账号>'
has "$PUSH_REF" '选项只列这几个账号'
has "$PUSH_REF" '不做步骤 2 及之后的任何事'
has "$PUSH_REF" '`bad-token` 登录已失效'
has "$PUSH_REF" '用 `gh auth login` 登录对这个仓库有写权限的账号后，重跑 /git-push'
has "$PUSH_REF" 'bb-spec.gh-account'
has "$PUSH_REF" 'GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令>'
has "$PUSH_REF" '`&&` 串起来的多条 gh 命令每条都加'
has "$PUSH_REF" '不得把命令写成以插件 `scripts/` 下的脚本开头的包装形式'
has "$PUSH_REF" '全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout`'
has "$PUSH_REF" '合并对象是 upstream 时'
has "$PUSH_REF" '| `skip` | origin 不在 github.com 上，跳过本步，后续命令照原样执行 |'
has "$PUSH_REF" '| `account=<账号>` | 用这个账号往下走，不输出额外文字 |'
has "$PUSH_REF" '有效就直接用'
has "$PUSH_REF" '包括 `&&` 串起来的'
has "$PUSH_REF" 'origin 是 SSH 地址时照旧走 SSH 密钥'
for f in "$PUSH_CREATE_PR" "$PUSH_HANDLE_PR"; do
  has "$f" '本节的 gh 命令（包括 `pr-status.sh`）按步骤 1.5 写成 `GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) <原命令>`'
done

lacks "$PUSH_DIR" 'gh-account.sh run'
lacks "$PUSH_DIR" 'gh auth switch -u'
lacks "$PUSH_DIR" '-u <账号>) '

echo
echo "通过 ${PASS}，失败 ${FAIL}"
[ "$FAIL" -eq 0 ] || exit 1
