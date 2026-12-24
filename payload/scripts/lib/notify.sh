# payload/scripts/lib/notify.sh — THE ONE SENDER.
#
# [WALL: tests/notify.test.sh]
#
# The only code that sends anything off the machine on the person's behalf (to ntfy.sh). The channel
# is declared once, in `<claude home>/bionic/notify`:
#
#   topic-from=cron.env:BIONIC_NTFY_TOPIC
#   title-prefix=<a word or two>
#   asked=<sum> | confirmed=<sum>        setup's own line
#
# A good send proves the server took it, not that anyone read it: only the word a test message carried, typed back at
# setup, confirms the channel. `asked` sums the topic and that word, `confirmed` the topic, so a changed topic reads
# as unconfirmed.
#
# The topic is never stored here: `topic-from=<file>:<VAR>` names a file in the claude home, read at
# send time and never sourced. A topic is letters, digits, `_` and `-`, or the send fails.
#
# notify_send never fails and prints nothing, so it changes no verb's exit or output. NOTIFY_RC: 0 sent,
# 1 no channel declared, 2 failed; a failure is one `notify-failed` line in the project's audit stream
# naming NOTIFY_KEY. curl is bounded at five seconds and `--data-raw` (`-d @x` would read a file). Any
# nonzero exit is a failure, a late acceptance included, so delivery is at least once.
#
# Sourced, never executed, silent at source time. bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh _time_epoch || :
bionic_need roots.sh claude_home || :

NOTIFY_RC=1

# notify_file -> the channel file's path.
notify_file() { printf '%s/bionic/notify\n' "$(claude_home)"; }

# notify_declared -> rc 0 when a send may be tried, whether or not the person is known to read it: the channel file is
# there to read. BIONIC_NOTIFY=off answers no and moves no path.
notify_declared() {
  [ "${BIONIC_NOTIFY:-}" = off ] && return 1
  local f; f="$(notify_file)"
  [ -f "$f" ] && [ -r "$f" ]
}

# notify_state -> whether the person can be reached: off, absent (no channel file), failing (its topic cannot be had, so
# no send can go), unconfirmed, or confirmed. Each tick asks it, so only a kept word's sum starts a program.
notify_state() {
  local topic kept s=unconfirmed
  if [ "${BIONIC_NOTIFY:-}" = off ]; then s=off
  elif ! notify_declared; then s=absent
  elif ! topic="$(_notify_topic)"; then s=failing
  elif kept="$(_notify_value "$(notify_file)" confirmed)" && [ -n "$kept" ] && [ "$kept" = "$(_notify_sum "$topic")" ]; then s=confirmed; fi
  printf '%s' "$s"
}

# notify_why [<file>:<VAR>] -> why the topic cannot be had, and never the topic.
notify_why() { local w; w="$(_notify_topic "$@")" || printf '%s' "$w"; }

_notify_sum() { local s; s="$(printf '%s' "$*" | cksum)"; printf '%s' "${s// /-}"; }  # <topic> [<word>]

_notify_value() {  # <file> <name> -> what its last `<name>=` line sets, an `export ` before it allowed
  local l v="" cr=$'\r'
  while IFS=$' \t' read -r l || [ -n "$l" ]; do
    case "$l" in export[[:blank:]]*) l="${l#export}"; l="${l#"${l%%[![:blank:]]*}"}" ;; esac
    case "$l" in "$2="*) v="${l#*=}" ;; esac
  done 2>/dev/null < "$1"
  printf '%s' "${v//$cr/}"
}

# _notify_topic [<file>:<VAR>] -> the topic on stdout, read through that name, else the channel file's `topic-from=`;
# rc 1 with the reason on stdout when it cannot be had.
_notify_topic() {
  local from src var path val
  from="${1:-$(_notify_value "$(notify_file)" topic-from)}"
  src="${from%%:*}"; var="${from#*:}"
  if [ -z "$from" ] || [ "$src" = "$from" ] || [ -z "$src" ] || [ -z "$var" ]; then
    printf 'the channel file names no topic-from=<file>:<VAR>'; return 1
  fi
  case "$src" in */*|.|..) printf 'topic-from names %s, not a file in the claude home' "$src"; return 1 ;; esac
  case "$var" in [A-Za-z_]*) : ;; *) printf 'topic-from names no variable'; return 1 ;; esac
  case "$var" in *[!A-Za-z0-9_]*) printf 'topic-from names no variable'; return 1 ;; esac
  path="$(claude_home)/$src"
  [ -r "$path" ] || { printf '%s is not readable' "$src"; return 1; }
  val="$(_notify_value "$path" "$var")"
  val="${val%\"}"; val="${val#\"}"; val="${val%\'}"; val="${val#\'}"
  case "$val" in
    '') printf '%s carries no %s' "$src" "$var"; return 1 ;;
    *[!A-Za-z0-9_-]*) printf '%s in %s is not an ntfy topic (letters, digits, _ and -)' "$var" "$src"; return 1 ;;
  esac
  printf '%s' "$val"
}

_notify_fail() {  # <why> -> one line in the project's audit stream; nothing printed
  local root f line
  declare -F audit_path >/dev/null 2>&1 || return 0
  root="${OWED_ROOT:-${BIONIC_ROOT:-}}"
  if [ -z "$root" ] && declare -F project_root >/dev/null 2>&1; then
    root="$(project_root "$PWD" 2>/dev/null)"
  fi
  [ -n "$root" ] || return 0
  f="$(audit_path "$root" 2>/dev/null)" || return 0
  line="- $(iso_now) notify notify-failed: $1 key=${NOTIFY_KEY:--}"
  mkdir -p "${f%/*}" 2>/dev/null && printf '%s\n' "$(printf '%s' "$line" | tr '\r\n' '  ')" >> "$f" 2>/dev/null
  return 0
}

# notify_send <title> <body> -> rc 0, always; NOTIFY_RC says what happened. NOTIFY_PRIORITY: high|urgent.
notify_send() {
  local title body topic prefix t rc=0 pri=""
  title="$(printf '%s' "${1:-}" | tr '\r\n' '  ')"
  body="${2:-}"
  NOTIFY_RC=1
  notify_declared || return 0
  if ! topic="$(_notify_topic)"; then
    NOTIFY_RC=2
    _notify_fail "$topic"
    return 0
  fi
  prefix="$(_notify_value "$(notify_file)" title-prefix)"
  # One space joins the prefix to the title.
  prefix="${prefix%"${prefix##*[![:space:]]}"}"
  t="${prefix:+$prefix }${title}"
  case "${NOTIFY_PRIORITY:-}" in high|urgent) pri="$NOTIFY_PRIORITY" ;; esac
  curl -s -f --max-time 5 -o /dev/null -H "Title: ${t}" ${pri:+-H "Priority: $pri"} --data-raw "$body" \
    "https://ntfy.sh/${topic}" >/dev/null 2>&1 || rc=$?
  if [ "$rc" -eq 0 ]; then
    NOTIFY_RC=0
  else
    NOTIFY_RC=2
    _notify_fail "curl exited $rc"
  fi
  return 0
}
