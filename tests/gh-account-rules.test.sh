#!/usr/bin/env bash
# gh 账号按仓库选定规则校验
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
PUSH_DIR="$ROOT/plugins/bb-spec-workflow/skills/git-push"
PUSH_SKILL="$PUSH_DIR/SKILL.md"
PUSH_REF="$PUSH_DIR/references/gh-account.md"
PUSH_CREATE_PR="$PUSH_DIR/references/create-pr.md"
PUSH_HANDLE_PR="$PUSH_DIR/references/handle-pr.md"
CLONE_DIR="$ROOT/plugins/bb-spec-workflow/skills/git-clone"
CLONE_SKILL="$CLONE_DIR/SKILL.md"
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
echo "[git-clone 选账号规则]"
has "$CLONE_SKILL" 'allowed-tools: Bash(${CLAUDE_PLUGIN_ROOT}/scripts/*)'
has "$CLONE_SKILL" 'clone 前按写权限选定 gh 账号并记进新仓库（不切全局账号）'
has "$CLONE_SKILL" '### 选 GitHub 账号'
before "$CLONE_SKILL" '## 3. 执行 clone' '### 选 GitHub 账号'
before "$CLONE_SKILL" '### 选 GitHub 账号' '### 单 repo 模式'
has "$CLONE_SKILL" 'gh-account.sh select <url>'
has "$CLONE_SKILL" 'gh-account.sh record <clone 出来的目录> <账号>'
has "$CLONE_SKILL" '选项只列这几个账号'
has "$CLONE_SKILL" '用 `gh auth login` 登录对这个仓库有权限的账号后，重跑 /git-clone'
has "$CLONE_SKILL" '自动选中时不输出额外文字'
has "$CLONE_SKILL" 'GH_TOKEN=$(gh auth token --hostname github.com -u <账号> || echo invalid) gh repo clone --no-upstream <url> <目标目录>'
has "$CLONE_SKILL" 'SSH 地址照原样 `git clone`'
has "$CLONE_SKILL" '不得把 clone 命令写成以插件 `scripts/` 下的脚本开头的包装形式'
has "$CLONE_SKILL" '全程不执行 `gh auth switch`、`gh auth login`、`gh auth logout`'
has "$CLONE_SKILL" '每个成员仓库各自 record'
has "$CLONE_SKILL" '单 repo 模式是 `<target>`'
has "$CLONE_SKILL" '没给就取 URL 最后一段去掉 `.git`'
has "$CLONE_SKILL" 'record 的目录就是这个目标目录'
has "$CLONE_SKILL" '| `skip` | 地址不在 github.com 上，照下面的命令原样 clone |'
has "$CLONE_SKILL" '按下面「任一失败停下报告」处理'
has "$CLONE_SKILL" '| 退出码非 0 | 停下，把 stderr 原文报告给用户 |'
has "$CLONE_SKILL" '用选中的账号 clone，成功后同样 record'
lacks "$CLONE_DIR" 'gh repo clone <url>'
lacks "$CLONE_DIR" 'gh-account.sh run'
lacks "$CLONE_DIR" '-u <账号>) '

echo "[凭据助手与别名补充规则文本]"
has "$PUSH_REF" 'gh-account.sh select "$(git remote get-url --push origin)" .'
lacks "$PUSH_REF" '"$(git remote get-url origin)"'
has "$PUSH_REF" '| 退出码非 0 | 停下，把 stderr 原文报告给用户 |'
has "$PUSH_REF" '推送报 403 而这个账号有写权限时，告诉用户它可能是用只读的细粒度 token 登录的，用 `gh auth login` 重新登录后重跑 /git-push'
has "$PUSH_CREATE_PR" '步骤 1.5 输出 `skip` 时照原样执行'
has "$PUSH_HANDLE_PR" '步骤 1.5 输出 `skip` 时照原样执行'

has "$CLONE_SKILL" '| `readonly=<账号>` | HTTPS 地址用这个账号 clone；SSH 地址照原样 `git clone`；都不 record |'
has "$CLONE_SKILL" '| `denied` | SSH 地址照原样 `git clone`，不 record、不报告；HTTPS 地址不 clone、不建目录；'
has "$CLONE_SKILL" '多 repo 工作区模式先对所有地址跑完 select，没有 HTTPS 地址的 `denied` 和报错才建父目录'
lacks "$CLONE_SKILL" '没有 `denied` 和报错才建父目录'
has "$PUSH_CREATE_PR" '步骤 1.5 输出了账号时就是 GitHub，包括 `git@github-work:o/r` 这类 SSH 主机别名地址；`<owner/repo>` 用 `${CLAUDE_PLUGIN_ROOT}/scripts/gh-account.sh slug "$(git remote get-url --push origin)"` 的输出'
has "$PUSH_CREATE_PR" '根据 `git remote get-url --push origin` 判断平台'
has "$PUSH_CREATE_PR" 'gh-account.sh slug "$(git remote get-url --push origin)"'
lacks "$PUSH_DIR" 'git remote get-url origin'
lacks "$PUSH_DIR" 'git remote get-url "$REMOTE"'

echo
echo "通过 ${PASS}，失败 ${FAIL}"
[ "$FAIL" -eq 0 ] || exit 1
