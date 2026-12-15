# shellcheck shell=bash
# payload/scripts/lib/host.sh — host calls as the project's `host-account:`: its token, asked once, goes in GH_TOKEN, never argv.

HOST_ACCOUNT=""
HOST_TOKEN=""
HOST_WHY=""

host_gh() {
  if [ -n "$HOST_TOKEN" ]; then GH_TOKEN="$HOST_TOKEN" GH_PROMPT_DISABLED=1 gh "$@"; else GH_PROMPT_DISABLED=1 gh "$@"; fi
}

# host_account <repo> [push] -> HOST_ACCOUNT, HOST_TOKEN; 1 no token, 3 origin not https (push); HOST_WHY says
host_account() {
  local url ef
  HOST_TOKEN=""; HOST_WHY=""
  HOST_ACCOUNT="$(config_value "$1" host-account "" 2>/dev/null)"
  [ -n "$HOST_ACCOUNT" ] || return 0
  if [ "${2:-}" = push ]; then
    url="$(git -C "$1" remote get-url --push origin 2>/dev/null)"
    case "$url" in
      https://github.com/*|https://*@github.com/*) ;;
      *) HOST_WHY="${url:-(none)}"; return 3 ;;
    esac
  fi
  ef="$(mktemp "${TMPDIR:-/tmp}/host.XXXXXX")" || ef=/dev/null
  HOST_TOKEN="$(GH_TOKEN="" GITHUB_TOKEN="" host_gh auth token --user "$HOST_ACCOUNT" 2> "$ef" < /dev/null)" || HOST_TOKEN=""
  HOST_WHY="$(cat "$ef" 2>/dev/null)"; [ "$ef" = /dev/null ] || rm -f "$ef"
  if [ -z "$HOST_TOKEN" ]; then HOST_WHY="${HOST_WHY:-no cause given}"; return 1; fi
  HOST_WHY=""
  return 0
}
