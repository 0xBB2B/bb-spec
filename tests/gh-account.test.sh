#!/usr/bin/env bash
# gh-account.sh 行为校验：账号解析、记录读写、run 注入凭据、token 不落地
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." >/dev/null && pwd)"
SCRIPT="$ROOT/plugins/bb-spec-workflow/scripts/gh-account.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

FIX="$(mktemp -d)"
FIX="$(cd "$FIX" && pwd -P)"
trap 'rm -rf "$FIX"' EXIT

export HOME="$FIX/home"
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_TERMINAL_PROMPT=0
unset GIT_CONFIG_COUNT GH_TOKEN
mkdir -p "$HOME" "$FIX/bin" "$FIX/gh"

export FAKE_GH_DIR="$FIX/gh"
export FAKE_GH_ALL="$FIX/gh-all.log"
: > "$FAKE_GH_ALL"
cat > "$FIX/bin/gh" <<'STUB'
#!/usr/bin/env bash
d="$FAKE_GH_DIR"
host_ok=1
if [[ -n "${GH_HOST:-}" ]]; then
  host_ok=0
  prev=""
  for a in "$@"; do
    [[ "$prev" == "--hostname" && "$a" == "github.com" ]] && host_ok=1
    prev="$a"
  done
fi
printf '%s | GH_TOKEN=%s\n' "$*" "${GH_TOKEN:-}" | tee -a "$d/log" >> "$FAKE_GH_ALL"
case "$1" in
  auth)
    case "$2" in
      status)
        cat "$d/accounts"
        exit "$(cat "$d/status_rc" 2>/dev/null || echo 0)"
        ;;
      token)
        if [[ "$host_ok" == 0 ]]; then echo "no oauth token found for $GH_HOST" >&2; exit 1; fi
        user=""; prev=""
        for a in "$@"; do
          [[ "$prev" == "-u" ]] && user="$a"
          prev="$a"
        done
        [[ -n "$user" && -f "$d/token.$user" ]] || exit 1
        cat "$d/token.$user"
        ;;
      *) exit 1 ;;
    esac
    ;;
  api)
    if [[ "$host_ok" == 0 ]]; then echo "error connecting to $GH_HOST" >&2; exit 1; fi
    acct=""
    for f in "$d"/token.*; do
      [[ -f "$f" && "$(cat "$f")" == "${GH_TOKEN:-}" ]] && acct="${f##*/token.}"
    done
    if [[ -z "$acct" ]]; then echo "gh: Bad credentials (HTTP 401)" >&2; exit 1; fi
    case "$(cat "$d/perm.$acct")" in
      true | false) cat "$d/perm.$acct" ;;
      401) echo "gh: Bad credentials (HTTP 401)" >&2; exit 1 ;;
      403) echo "gh: Forbidden (HTTP 403)" >&2; exit 1 ;;
      404) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
      *) echo "dial tcp: lookup api.github.com: connection refused" >&2; exit 1 ;;
    esac
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$FIX/bin/gh"
export PATH="$FIX/bin:$PATH"

ALLOUT="$FIX/all.out"
: > "$ALLOUT"

tok() { printf 'FAKETOKEN_%s_s3cr3t' "$1"; }

# 参数形如 a:true b:404；perm 写 notoken 表示该账号取不到 token
gh_setup() {
  rm -f "$FAKE_GH_DIR"/token.* "$FAKE_GH_DIR"/perm.* "$FAKE_GH_DIR/status_rc"
  : > "$FAKE_GH_DIR/accounts"
  : > "$FAKE_GH_DIR/log"
  local kv a p
  for kv in "$@"; do
    a="${kv%%:*}"; p="${kv#*:}"
    echo "$a" >> "$FAKE_GH_DIR/accounts"
    if [[ "$p" != notoken ]]; then
      tok "$a" > "$FAKE_GH_DIR/token.$a"
      echo "$p" > "$FAKE_GH_DIR/perm.$a"
    fi
  done
}

g() { git -C "$1" -c user.email=t@t.local -c user.name=t "${@:2}"; }
mkrepo() { git init -q -b main "$FIX/$1"; g "$FIX/$1" commit -q --allow-empty -m init; echo "$FIX/$1"; }
rec() { git -C "$1" config --local --get bb-spec.gh-account 2>/dev/null || true; }

RC=0; OUT=""; ERR=""
call_quiet() {
  RC=0
  OUT=$(bash "$SCRIPT" "$@" 2>"$FIX/err") || RC=$?
  ERR=$(cat "$FIX/err")
}
call() {
  call_quiet "$@"
  printf '%s\n%s\n' "$OUT" "$ERR" >> "$ALLOUT"
}
select_() { call select "$1" ${2:+"$2"}; }

expect() {
  local got="$1" want="$2" label="$3"
  if [[ "$got" == "$want" ]]; then pass; else fail "${label}：预期 [$want]，实际 [$got]"; fi
}

URL="https://github.com/own/rep"

echo "[非 github.com 主机 → skip]"
gh_setup a:true
for u in "https://gitlab.com/own/rep.git" "git@gitlab.com:own/rep.git" "https://github.example.com/own/rep"; do
  select_ "$u"
  expect "$OUT" "skip" "skip 输出 $u"
  expect "$RC" "0" "skip 退出码 $u"
done

echo "[四种 github.com 地址写法解析出同一个仓库]"
for u in "https://github.com/own/rep" "https://github.com/own/rep.git" \
  "https://someone@github.com/own/rep.git" "git@github.com:own/rep" \
  "git@github.com:own/rep.git" "ssh://git@github.com/own/rep.git"; do
  gh_setup a:true
  select_ "$u"
  expect "$OUT" "account=a" "账号输出 $u"
  paths=$(grep -o 'api repos/[^ ]*' "$FAKE_GH_DIR/log" | sort -u || true)
  expect "$paths" "api repos/own/rep" "仓库路径 $u"
done

echo "[记录有效 → 直接用，不查其他账号]"
gh_setup a:true b:true
R=$(mkrepo rec-valid)
git -C "$R" config --local bb-spec.gh-account b
select_ "$URL" "$R"
expect "$OUT" "account=b" "记录有效输出"
if grep -q "api .*GH_TOKEN=$(tok a)" "$FAKE_GH_DIR/log"; then fail "记录有效时查了其他账号"; else pass; fi
expect "$(rec "$R")" "b" "记录保持不变"

echo "[记录失效 → 重新查并覆盖]"
gh_setup a:true b:false
R=$(mkrepo rec-gone)
git -C "$R" config --local bb-spec.gh-account c
select_ "$URL" "$R"
expect "$OUT" "account=a" "记录账号已不在登录列表"
expect "$(rec "$R")" "a" "覆盖为新账号（不在列表）"
gh_setup a:true b:false
R=$(mkrepo rec-nopush)
git -C "$R" config --local bb-spec.gh-account b
select_ "$URL" "$R"
expect "$OUT" "account=a" "记录账号 push=false"
expect "$(rec "$R")" "a" "覆盖为新账号（push=false）"

echo "[恰好 1 个能写：给目录写记录，不给目录不写]"
gh_setup a:false b:true
R=$(mkrepo one-writer)
select_ "$URL" "$R"
expect "$OUT" "account=b" "唯一可写账号"
expect "$(rec "$R")" "b" "写入记录"
R=$(mkrepo one-writer-nodir)
select_ "$URL"
expect "$OUT" "account=b" "无目录输出"
expect "$(rec "$R")" "" "无目录不写记录"
if grep -rq 'bb-spec' "$R/.git/config" "$HOME" 2>/dev/null; then fail "无目录时写了配置"; else pass; fi

echo "[2 个及以上能写 → ask，不写记录]"
gh_setup b:true a:true c:false
R=$(mkrepo two-writers)
select_ "$URL" "$R"
expect "$OUT" "ask=b,a" "ask 顺序同登录列表"
expect "$RC" "0" "ask 退出码"
expect "$(rec "$R")" "" "ask 不写记录"

echo "[都不能写但有能读 → readonly + checked]"
gh_setup a:404 b:false c:false
R=$(mkrepo readonly)
select_ "$URL" "$R"
expect "$OUT" "$(printf 'readonly=b\nchecked=a:none\nchecked=b:read\nchecked=c:read')" "readonly 输出"
expect "$(rec "$R")" "" "readonly 不写记录"
gh_setup a:403 b:false
select_ "$URL"
expect "$OUT" "$(printf 'readonly=b\nchecked=a:none\nchecked=b:read')" "403 记为 none"

echo "[都读不到 → denied + checked]"
gh_setup a:404 b:403
R=$(mkrepo denied)
select_ "$URL" "$R"
expect "$OUT" "$(printf 'denied\nchecked=a:none\nchecked=b:none')" "denied 输出"
expect "$(rec "$R")" "" "denied 不写记录"
gh_setup a:401 b:404
select_ "$URL"
expect "$OUT" "$(printf 'denied\nchecked=a:bad-token\nchecked=b:none')" "401 记为 bad-token"
gh_setup a:notoken b:404
select_ "$URL"
expect "$OUT" "$(printf 'denied\nchecked=a:bad-token\nchecked=b:none')" "取不到 token 记为 bad-token"
gh_setup
select_ "$URL"
expect "$OUT" "denied" "没登录任何账号只输出 denied"
expect "$RC" "0" "denied 退出码"

echo "[gh auth status 退出码非 0 时仍读 stdout]"
gh_setup a:true
echo 1 > "$FAKE_GH_DIR/status_rc"
select_ "$URL"
expect "$OUT" "account=a" "status 非 0 仍读账号列表"

echo "[网络错误 → 退出码 2]"
gh_setup a:net
select_ "$URL"
expect "$RC" "2" "网络错误退出码"
if [[ -n "$ERR" ]]; then pass; else fail "网络错误时 stderr 为空"; fi
gh_setup a:false b:net
select_ "$URL"
expect "$RC" "2" "后一个账号网络错误退出码"

echo "[记录账号查权限遇网络错误 → 退出码 2]"
gh_setup a:net
R=$(mkrepo rec-net)
git -C "$R" config --local bb-spec.gh-account a
select_ "$URL" "$R"
expect "$RC" "2" "记录账号网络错误退出码"
if [[ -n "$ERR" ]]; then pass; else fail "记录账号网络错误时 stderr 为空"; fi
expect "$(rec "$R")" "a" "网络错误不改记录"

echo "[GH_HOST 不影响：始终指定 github.com]"
gh_setup a:false b:true
R=$(mkrepo ghhost)
export GH_HOST=ghe.example.invalid
select_ "$URL" "$R"
expect "$OUT" "account=b" "GH_HOST 下 select 输出"
expect "$RC" "0" "GH_HOST 下 select 退出码"
call_quiet run b -- env
if printf '%s\n' "$OUT" | grep -Fxq "GH_TOKEN=$(tok b)"; then pass; else fail "GH_HOST 下 run env 没有正确 GH_TOKEN"; fi
expect "$RC" "0" "GH_HOST 下 run 退出码"
unset GH_HOST

echo "[record：linked worktree 共用、不改被跟踪文件]"
R=$(mkrepo rec-main)
git -C "$R" worktree add -q "$HOME/linked-wt" -b wtb
call record "$R" a
expect "$OUT" "" "record 无输出"
expect "$RC" "0" "record 退出码"
expect "$(git -C "$HOME/linked-wt" config bb-spec.gh-account)" "a" "linked worktree 读到同值"
expect "$(git -C "$R" status --porcelain)" "" "主仓库 status 干净"
expect "$(git -C "$HOME/linked-wt" status --porcelain)" "" "linked worktree status 干净"
call record "$R" b
expect "$(rec "$R")" "b" "record 覆盖旧值"

echo "[run：注入 GH_TOKEN 与进程级凭据助手]"
gh_setup a:true
cd "$FIX"
call_quiet run a -- env
if printf '%s\n' "$OUT" | grep -Fxq "GH_TOKEN=$(tok a)"; then pass; else fail "run env 里没有 GH_TOKEN"; fi
call_quiet run a -- git config --get-all credential.https://github.com.helper
expect "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')" "2" "助手配置行数"
expect "$(printf '%s\n' "$OUT" | head -n1)" "" "第一行为空值"
last=$(printf '%s\n' "$OUT" | tail -n1)
if [[ "$last" == *'$GH_TOKEN'* ]]; then pass; else fail "最后一行不含字面量 \$GH_TOKEN：[$last]"; fi
if [[ "$OUT" == *"$(tok a)"* ]]; then fail "git 配置值里出现了 token"; else pass; fi
call_quiet run a -- sh -c "printf 'protocol=https\nhost=github.com\n\n' | git credential fill"
if [[ "$OUT" == *"username=x-access-token"* && "$OUT" == *"password=$(tok a)"* ]]; then pass; else fail "凭据助手没有给出 x-access-token 与 token：[$OUT]"; fi
call_quiet run a -- sh -c 'echo out; exit 7'
expect "$RC" "7" "run 透传退出码"
expect "$OUT" "out" "run 透传输出"
call run a -- true
expect "$OUT$ERR" "" "run 不额外输出"

echo "[run：保留已有的 GIT_CONFIG_COUNT 配置]"
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=preset
call_quiet run a -- git config --get user.name
expect "$OUT" "preset" "已有配置仍可读"
call_quiet run a -- git config --get-all credential.https://github.com.helper
last=$(printf '%s\n' "$OUT" | tail -n1)
if [[ "$last" == *'$GH_TOKEN'* ]]; then pass; else fail "已有计数时凭据助手丢失：[$last]"; fi
unset GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0

echo "[run：取不到 token → 退出码 2，命令不执行]"
gh_setup a:true
rm -f "$FIX/marker"
call run z -- touch "$FIX/marker"
expect "$RC" "2" "取不到 token 退出码"
if [[ -e "$FIX/marker" ]]; then fail "取不到 token 时命令仍被执行"; else pass; fi

echo "[参数缺失与未知子命令 → 退出码 2]"
call_quiet
expect "$RC" "2" "无子命令"
call_quiet bogus
expect "$RC" "2" "未知子命令"
call_quiet select
expect "$RC" "2" "select 缺参数"
call_quiet record
expect "$RC" "2" "record 缺目录与账号"
call_quiet record "$FIX/rec-main"
expect "$RC" "2" "record 缺账号"
call_quiet run
expect "$RC" "2" "run 缺账号"
call_quiet run a
expect "$RC" "2" "run 缺 --"
call_quiet run a --
expect "$RC" "2" "run 缺命令"

echo "[token 不落地、不切换账号]"
leaks=$(grep -rlF "FAKETOKEN_" "$FIX"/*/.git "$ALLOUT" 2>/dev/null || true)
expect "$leaks" "" "仓库配置与输出里的 token"
if grep -Eq 'auth (switch|login|logout)' "$FAKE_GH_ALL"; then fail "调用了 gh auth switch/login/logout"; else pass; fi

echo ""
echo "==============================="
echo "通过: $PASS  |  失败: $FAIL"
echo "==============================="

[[ $FAIL -eq 0 ]] && exit 0 || exit 1
