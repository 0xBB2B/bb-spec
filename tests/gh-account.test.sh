#!/usr/bin/env bash
# gh-account.sh 行为校验：账号解析、记录读写、仓库本地凭据助手、token 不落地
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
      ratelimit) echo "gh: API rate limit exceeded for user ID 1. (HTTP 403)" >&2; exit 1 ;;
      404) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
      *) echo "dial tcp: lookup api.github.com: connection refused" >&2; exit 1 ;;
    esac
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$FIX/bin/gh"
cat > "$FIX/bin/ssh" <<'STUB'
#!/usr/bin/env bash
[[ "$(cat "$FAKE_SSH_RC" 2>/dev/null || echo 0)" == 0 ]] || exit 255
host="${*: -1}"
echo "$*" >> "$FAKE_SSH_LOG"
printf 'user git\n'
case "$host" in
  github-work) printf 'hostname github.com\n' ;;
  gl-work) printf 'hostname gitlab.com\n' ;;
  *) printf 'hostname %s\n' "$host" ;;
esac
printf 'port 22\n'
STUB
chmod +x "$FIX/bin/ssh"
export FAKE_SSH_RC="$FIX/ssh_rc"
export FAKE_SSH_LOG="$FIX/ssh.log"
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
HKEY=credential.https://github.com.helper
helpers() { git -C "$1" config --local --get-all "$HKEY" 2>/dev/null || true; }
want_helpers() { printf '\n!f(){ test "$1" = get && t=$(gh auth token --hostname github.com -u %s) && echo username=x-access-token && echo "password=$t"; }; f' "$1"; }
cfill() { printf 'protocol=https\nhost=github.com\n\n' | git -C "$1" credential fill 2>/dev/null || true; }
fill_has_token() { local o; o=$(cfill "$1"); [[ "$o" == *"username=x-access-token"* && "$o" == *"password=$(tok "$2")"* ]]; }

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

echo "[带端口的 github.com 地址解析出同一个仓库]"
for u in "ssh://git@github.com:22/own/rep.git" "https://github.com:443/own/rep"; do
  gh_setup a:true
  select_ "$u"
  expect "$OUT" "account=a" "带端口账号输出 $u"
  paths=$(grep -o 'api repos/[^ ]*' "$FAKE_GH_DIR/log" | sort -u || true)
  expect "$paths" "api repos/own/rep" "带端口仓库路径 $u"
done

echo "[owner/repo 含非法字符或为 . / .. → skip，不查账号]"
for u in "https://github.com/../x" "https://github.com/own/.." "https://github.com/./rep" "https://github.com/o%2e/r"; do
  gh_setup a:true
  select_ "$u"
  expect "$OUT" "skip" "非法路径输出 $u"
  expect "$RC" "0" "非法路径退出码 $u"
  if grep -q '^api' "$FAKE_GH_DIR/log"; then fail "非法路径仍查了账号 $u"; else pass; fi
done

echo "[owner/repo 合法特殊字符仍正常解析]"
for pair in "own/rep.name" "own-1/re_p"; do
  gh_setup a:true
  select_ "https://github.com/$pair"
  expect "$OUT" "account=a" "合法字符账号输出 $pair"
  paths=$(grep -o 'api repos/[^ ]*' "$FAKE_GH_DIR/log" | sort -u || true)
  expect "$paths" "api repos/$pair" "合法字符仓库路径 $pair"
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

echo "[SSH 主机别名按 ssh -G 解析]"
for u in "git@github-work:own/rep.git" "ssh://git@github-work/own/rep"; do
  gh_setup a:true
  select_ "$u"
  expect "$OUT" "account=a" "别名指向 github.com $u"
  paths=$(grep -o 'api repos/[^ ]*' "$FAKE_GH_DIR/log" | sort -u || true)
  expect "$paths" "api repos/own/rep" "别名仓库路径 $u"
done
gh_setup a:true
select_ "git@gl-work:own/rep"
expect "$OUT" "skip" "别名指向 gitlab.com"
if grep -q '^api' "$FAKE_GH_DIR/log"; then fail "别名指向其他主机时仍查了账号"; else pass; fi
echo 1 > "$FAKE_SSH_RC"
select_ "git@github-work:own/rep"
expect "$OUT" "skip" "ssh -G 失败输出 skip"
rm -f "$FAKE_SSH_RC"

echo "[slug：认得出 GitHub 仓库就输出 owner/repo]"
call_quiet slug "https://github.com/own/rep.git"
expect "$OUT" "own/rep" "slug https 输出"
expect "$RC" "0" "slug https 退出码"
call_quiet slug "git@github-work:own/rep"
expect "$OUT" "own/rep" "slug 别名输出"
expect "$RC" "0" "slug 别名退出码"
call_quiet slug "https://gitlab.com/o/r"
expect "$OUT" "" "slug 非 GitHub 无输出"
expect "$RC" "1" "slug 非 GitHub 退出码"

echo "[以 - 开头的主机不交给 ssh]"
for u in "git@-oProxyCommand=x:own/rep" "ssh://git@-x/own/rep"; do
  gh_setup a:true
  : > "$FAKE_SSH_LOG"
  select_ "$u"
  expect "$OUT" "skip" "危险主机输出 $u"
  expect "$(cat "$FAKE_SSH_LOG")" "" "ssh 没被调用 $u"
done

echo "[主机名大小写不敏感]"
for u in "https://GitHub.com/own/rep" "git@GITHUB.COM:own/rep"; do
  gh_setup a:true
  select_ "$u"
  expect "$OUT" "account=a" "大小写主机名 $u"
  paths=$(grep -o 'api repos/[^ ]*' "$FAKE_GH_DIR/log" | sort -u || true)
  expect "$paths" "api repos/own/rep" "大小写仓库路径 $u"
done

echo "[地址自带密码 → skip；只有用户名照常]"
gh_setup a:true
select_ "https://u:p@github.com/own/rep"
expect "$OUT" "skip" "带密码输出"
if grep -q '^api' "$FAKE_GH_DIR/log"; then fail "带密码地址仍查了账号"; else pass; fi
gh_setup a:true
select_ "https://u@github.com/own/rep"
expect "$OUT" "account=a" "只有用户名照常解析"

echo "[限流 → 退出码 2，stderr 提示 rate limit]"
gh_setup a:ratelimit
select_ "$URL"
expect "$RC" "2" "限流退出码"
if [[ "$ERR" == *"rate limit"* ]]; then pass; else fail "限流时 stderr 不含 rate limit：[$ERR]"; fi

echo "[记录账号已不能写 → 对该仓库只查 1 次]"
gh_setup a:false b:true
R=$(mkrepo rec-once)
git -C "$R" config --local bb-spec.gh-account a
select_ "$URL" "$R"
expect "$OUT" "account=b" "改选 b"
expect "$(grep -c "^api repos/own/rep .*GH_TOKEN=$(tok a)\$" "$FAKE_GH_DIR/log" || true)" "1" "记录账号 a 的查询次数"

echo "[GH_HOST 不影响：始终指定 github.com]"
gh_setup a:false b:true
R=$(mkrepo ghhost)
export GH_HOST=ghe.example.invalid
select_ "$URL" "$R"
expect "$OUT" "account=b" "GH_HOST 下 select 输出"
expect "$RC" "0" "GH_HOST 下 select 退出码"
expect "$(helpers "$R")" "$(want_helpers b)" "GH_HOST 下凭据助手"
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
expect "$(helpers "$HOME/linked-wt")" "$(want_helpers a)" "linked worktree 读到同样的助手"
call record "$R" b
expect "$(rec "$R")" "b" "record 覆盖旧值"

echo "[run 子命令已去掉：退出码 2，命令不执行]"
gh_setup a:true
rm -f "$FIX/marker"
call run a -- touch "$FIX/marker"
expect "$RC" "2" "run 退出码"
if [[ -e "$FIX/marker" ]]; then fail "run 仍执行了命令"; else pass; fi

echo "[record：写凭据助手，旧值先清掉]"
gh_setup a:true b:true
R=$(mkrepo helper-rec)
call record "$R" a
expect "$RC" "0" "record 退出码"
expect "$(rec "$R")" "a" "记录为 a"
expect "$(helpers "$R")" "$(want_helpers a)" "助手内容为 a"
expect "$(helpers "$R" | wc -l | tr -d ' ')" "2" "助手行数"
if fill_has_token "$R" a; then pass; else fail "credential fill 没给出 a 的 token"; fi
call record "$R" b
expect "$(rec "$R")" "b" "记录换成 b"
expect "$(helpers "$R")" "$(want_helpers b)" "助手换成 b"
expect "$(helpers "$R" | wc -l | tr -d ' ')" "2" "换账号后助手仍两行"
if fill_has_token "$R" b; then pass; else fail "换账号后 credential fill 没给出 b 的 token"; fi

echo "[record：全局凭据助手被空值清掉]"
printf '[credential "https://github.com"]\n\thelper = store\n' > "$FIX/global.gitconfig"
printf 'https://x-access-token:GLOBALPW@github.com\n' > "$HOME/.git-credentials"
R=$(mkrepo helper-global)
o=$(printf 'protocol=https\nhost=github.com\n\n' | GIT_CONFIG_GLOBAL="$FIX/global.gitconfig" git -C "$R" credential fill 2>/dev/null || true)
if [[ "$o" == *"password=GLOBALPW"* ]]; then pass; else fail "全局 store 没生效，用例无意义：[$o]"; fi
call record "$R" a
o=$(printf 'protocol=https\nhost=github.com\n\n' | GIT_CONFIG_GLOBAL="$FIX/global.gitconfig" git -C "$R" credential fill 2>/dev/null || true)
if [[ "$o" == *"username=x-access-token"* && "$o" == *"password=$(tok a)"* && "$o" != *GLOBALPW* ]]; then pass; else fail "全局设了 store 时没拿到 a 的 token 或仍用了全局密码"; fi
rm -f "$HOME/.git-credentials"

echo "[select：自动选中写记录和凭据助手；记录有效时补回被删的助手]"
gh_setup a:false b:true
R=$(mkrepo sel-auto)
select_ "$URL" "$R"
expect "$OUT" "account=b" "自动选中输出"
expect "$(rec "$R")" "b" "自动选中写记录"
expect "$(helpers "$R")" "$(want_helpers b)" "自动选中写助手"
if fill_has_token "$R" b; then pass; else fail "自动选中后 credential fill 没给出 b 的 token"; fi
gh_setup a:true b:true
R=$(mkrepo sel-valid-helper)
git -C "$R" config --local bb-spec.gh-account b
select_ "$URL" "$R"
expect "$OUT" "account=b" "记录有效输出"
expect "$(helpers "$R")" "$(want_helpers b)" "记录有效时写入助手"
git -C "$R" config --local --unset-all "$HKEY" || true
expect "$(helpers "$R")" "" "助手已被手动删掉"
select_ "$URL" "$R"
expect "$(rec "$R")" "b" "记录有效时记录仍为 b"
expect "$(helpers "$R")" "$(want_helpers b)" "助手被补回"

echo "[ask / readonly / denied / skip：不写助手]"
gh_setup b:true a:true
R=$(mkrepo nohelper-ask)
select_ "$URL" "$R"
expect "$OUT" "ask=b,a" "ask 输出"
expect "$(helpers "$R")" "" "ask 不写助手"
gh_setup a:404 b:false
R=$(mkrepo nohelper-ro)
select_ "$URL" "$R"
expect "$(helpers "$R")" "" "readonly 不写助手"
gh_setup a:404 b:403
R=$(mkrepo nohelper-denied)
select_ "$URL" "$R"
expect "$(helpers "$R")" "" "denied 不写助手"
gh_setup a:true
R=$(mkrepo nohelper-skip)
select_ "https://gitlab.com/own/rep.git" "$R"
expect "$OUT" "skip" "skip 输出"
expect "$(helpers "$R")" "" "skip 不写助手"
expect "$(rec "$R")" "" "skip 不写记录"

echo "[record：账号名不合法 → 退出码 2，配置不变，不执行注入的命令]"
gh_setup a:true
R=$(mkrepo bad-name)
call record "$R" a
rm -f "$FIX/marker"
for bad in "-a" "a;touch $FIX/marker" "a b" 'a$(touch '"$FIX"'/marker)' ""; do
  call_quiet record "$R" "$bad"
  expect "$RC" "2" "非法账号名退出码 [$bad]"
  expect "$(rec "$R")" "a" "非法账号名不改记录 [$bad]"
  expect "$(helpers "$R")" "$(want_helpers a)" "非法账号名不改助手 [$bad]"
done
if [[ -e "$FIX/marker" ]]; then fail "非法账号名里的命令被执行了"; else pass; fi

echo "[record 之后取不到 token → credential fill 不输出密码]"
gh_setup a:true
R=$(mkrepo helper-notoken)
call record "$R" a
rm -f "$FAKE_GH_DIR/token.a"
o=$(printf 'protocol=https\nhost=github.com\n\n' | git -C "$R" credential fill 2>/dev/null || true)
if [[ "$o" == *"password="* ]]; then fail "取不到 token 时 fill 仍输出了 password"; else pass; fi

echo "[record：仓库配置不可写 → 退出码 2，stderr 非空]"
gh_setup a:true
R=$(mkrepo readonly-cfg)
chmod a-w "$R/.git" "$R/.git/config"
call_quiet record "$R" a
chmod u+w "$R/.git" "$R/.git/config"
expect "$RC" "2" "配置不可写退出码"
if [[ -n "$ERR" ]]; then pass; else fail "配置不可写时 stderr 为空"; fi

echo "[record：清完旧值后写新值失败 → 退出码 2，stderr 非空]"
gh_setup a:true
R=$(mkrepo write-fail)
REAL_GIT=$(command -v git)
mkdir -p "$FIX/failbin"
cat > "$FIX/failbin/git" <<WRAP
#!/usr/bin/env bash
cfg=0; key=0; unset_all=0
for a in "\$@"; do
  [[ "\$a" == config ]] && cfg=1
  [[ "\$a" == bb-spec.gh-account ]] && key=1
  [[ "\$a" == --unset-all ]] && unset_all=1
done
if [[ \$cfg == 1 && \$key == 1 && \$unset_all == 0 ]]; then exit 1; fi
exec "$REAL_GIT" "\$@"
WRAP
chmod +x "$FIX/failbin/git"
OLD_PATH="$PATH"
PATH="$FIX/failbin:$PATH"
call_quiet record "$R" a
PATH="$OLD_PATH"
expect "$RC" "2" "写新值失败退出码"
if [[ -n "$ERR" ]]; then pass; else fail "写新值失败时 stderr 为空"; fi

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

echo "[token 不落地、不切换账号]"
leaks=$(grep -rlF "FAKETOKEN_" "$FIX"/*/.git "$ALLOUT" 2>/dev/null || true)
expect "$leaks" "" "仓库配置与输出里的 token"
if grep -Eq 'auth (switch|login|logout)' "$FAKE_GH_ALL"; then fail "调用了 gh auth switch/login/logout"; else pass; fi

echo ""
echo "==============================="
echo "通过: $PASS  |  失败: $FAIL"
echo "==============================="

[[ $FAIL -eq 0 ]] && exit 0 || exit 1
