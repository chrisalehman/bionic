# shellcheck shell=bash
# payload/scripts/lib/host.sh — the host's calls, made as the account the project names (`host-account:` in its
# .bionic/config.yaml). Its token is asked of gh once, held in HOST_TOKEN and handed to each call in GH_TOKEN, never in
# an argument, so every write a run makes on the host is that account's. The publish and the close load it. Needs
# lib/roots.sh's config_value, which both load first. Bash 3.2.
#
# [WALL: tests/pr-route.test.sh]
# [WALL: tests/close-out-1.test.sh]

HOST_ACCOUNT=""
HOST_TOKEN=""
HOST_WHY=""

# host_gh <gh arguments> -> gh as the account once its token is held, else as gh's own login; it never prompts.
host_gh() {
  if [ -n "$HOST_TOKEN" ]; then GH_TOKEN="$HOST_TOKEN" GH_PROMPT_DISABLED=1 gh "$@"; else GH_PROMPT_DISABLED=1 gh "$@"; fi
}

# host_account <repository> [push] -> HOST_ACCOUNT, the account <repository> names, and HOST_TOKEN, its token; 0 when
# it names none (both empty) or gh gave the token. With `push`, 3 when origin's push address (HOST_WHY) is not
# https://github.com/, before the token is asked: a push as the account is steered by a credential helper for that
# address alone. 1 when gh gave no token, HOST_WHY its words.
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
