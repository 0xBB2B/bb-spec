#!/usr/bin/env bash
# 用法：
#   gh-account.sh select <远程地址> [<仓库目录>]
#   gh-account.sh record <仓库目录> <账号>
#   gh-account.sh slug <远程地址>
# select 输出 skip / account=<账号> / ask=<a,b> / readonly=<账号> / denied，
# readonly、denied 后附 checked=<账号>:<push|read|none|bad-token>；退出码 2 表示用法错误或查权限失败。
set -euo pipefail

usage() {
  echo "用法：gh-account.sh select <远程地址> [<仓库目录>] | record <仓库目录> <账号> | slug <远程地址>" >&2
  exit 2
}

is_github_host() {
  local host="$1" real
  host=$(printf '%s' "$host" | tr 'A-Z' 'a-z')
  [[ $host == github.com ]] && return 0
  [[ $host =~ ^[A-Za-z0-9._][A-Za-z0-9._-]*$ ]] || return 1
  real=$(ssh -G "$host" 2>/dev/null | awk '$1 == "hostname" { print tolower($2); exit }') || return 1
  [[ $real == github.com ]]
}

parse_slug() {
  local name='[A-Za-z0-9._-]+'
  local re_https="^https://([^/@:]+@)?([^/:@]+)(:[0-9]+)?/($name)/($name)\$"
  local re_scp="^git@($name):($name)/($name)\$"
  local re_ssh="^ssh://git@($name)(:[0-9]+)?/($name)/($name)\$"
  local u="${1%/}" host owner repo
  u="${u%.git}"
  if [[ $u =~ $re_https ]]; then
    host=${BASH_REMATCH[2]} owner=${BASH_REMATCH[4]} repo=${BASH_REMATCH[5]}
    [[ $(printf '%s' "$host" | tr 'A-Z' 'a-z') == github.com ]] || return 1
  elif [[ $u =~ $re_scp ]]; then
    host=${BASH_REMATCH[1]} owner=${BASH_REMATCH[2]} repo=${BASH_REMATCH[3]}
    is_github_host "$host" || return 1
  elif [[ $u =~ $re_ssh ]]; then
    host=${BASH_REMATCH[1]} owner=${BASH_REMATCH[3]} repo=${BASH_REMATCH[4]}
    is_github_host "$host" || return 1
  else
    return 1
  fi
  [[ $owner == . || $owner == .. || $repo == . || $repo == .. ]] && return 1
  echo "$owner/$repo"
}

list_accounts() {
  gh auth status --json hosts --jq '.hosts["github.com"][]?.login' 2>/dev/null || true
}

probe() {
  local account="$1" slug="$2" token out
  token=$(gh auth token --hostname github.com -u "$account" 2>/dev/null) || token=""
  if [[ -z $token ]]; then
    echo bad-token
    return 0
  fi
  if out=$(GH_TOKEN="$token" gh api "repos/$slug" --hostname github.com --jq .permissions.push 2>&1); then
    if [[ $out == true ]]; then echo push; else echo read; fi
    return 0
  fi
  case $out in
    *[Rr][Aa][Tt][Ee]\ [Ll][Ii][Mm][Ii][Tt]*)
      echo "$out" >&2
      return 2
      ;;
    *"HTTP 401"*) echo bad-token ;;
    *"HTTP 403"* | *"HTTP 404"*) echo none ;;
    *)
      echo "查询账号 $account 对 $slug 的权限失败：$out" >&2
      return 2
      ;;
  esac
}

cmd_record() {
  local dir="$1" account="$2" key=credential.https://github.com.helper rc=0
  if [[ ! $account =~ ^[A-Za-z0-9][A-Za-z0-9-]*$ ]]; then
    echo "账号名不合法：$account" >&2
    exit 2
  fi
  local k
  for k in bb-spec.gh-account "$key"; do
    git -C "$dir" config --local --unset-all "$k" 2>/dev/null || rc=$?
    # 退出码 5 是键本来就不存在
    [[ $rc -eq 0 || $rc -eq 5 ]] || { echo "清除 $k 失败" >&2; exit 2; }
    rc=0
  done
  git -C "$dir" config --local bb-spec.gh-account "$account" &&
    git -C "$dir" config --local --add "$key" "" &&
    git -C "$dir" config --local --add "$key" "!f(){ test \"\$1\" = get && t=\$(gh auth token --hostname github.com -u $account) && echo username=x-access-token && echo \"password=\$t\"; }; f" ||
    { echo "写入仓库 $dir 的 git 配置失败，可重跑 select 恢复" >&2; exit 2; }
}

cmd_select() {
  local url="$1" dir="${2:-}" slug accounts account res recorded recorded_res=""
  slug=$(parse_slug "$url") || { echo skip; return 0; }
  accounts=$(list_accounts)

  if [[ -n $dir ]]; then
    recorded=$(git -C "$dir" config --local --get bb-spec.gh-account 2>/dev/null || true)
    if [[ -n $recorded ]] && grep -Fxq -- "$recorded" <<<"$accounts"; then
      recorded_res=$(probe "$recorded" "$slug") || exit 2
      if [[ $recorded_res == push ]]; then
        cmd_record "$dir" "$recorded"
        echo "account=$recorded"
        return 0
      fi
    fi
  fi

  local writers="" first_read="" checked=""
  while IFS= read -r account; do
    [[ -n $account ]] || continue
    if [[ $account == "${recorded:-}" && -n ${recorded_res:-} ]]; then
      res=$recorded_res
    else
      res=$(probe "$account" "$slug") || exit 2
    fi
    checked+="checked=$account:$res"$'\n'
    case $res in
      push) writers+="$account"$'\n' ;;
      read) [[ -n $first_read ]] || first_read="$account" ;;
    esac
  done <<<"$accounts"

  local count
  count=$(grep -c . <<<"$writers" || true)
  if [[ $count -eq 1 ]]; then
    account="${writers%$'\n'}"
    [[ -z $dir ]] || cmd_record "$dir" "$account"
    echo "account=$account"
  elif [[ $count -ge 2 ]]; then
    echo "ask=$(printf '%s' "${writers%$'\n'}" | paste -sd, -)"
  else
    if [[ -n $first_read ]]; then echo "readonly=$first_read"; else echo denied; fi
    printf '%s' "$checked"
  fi
}

main() {
  local sub="${1:-}"
  [[ $# -eq 0 ]] || shift
  case $sub in
    select) [[ $# -ge 1 ]] || usage; cmd_select "$@" ;;
    record) [[ $# -ge 2 ]] || usage; cmd_record "$@" ;;
    slug) [[ $# -eq 1 ]] || usage; parse_slug "$1" ;;
    *) usage ;;
  esac
}

main "$@"
