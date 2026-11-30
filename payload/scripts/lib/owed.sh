# payload/scripts/lib/owed.sh — WHAT THE PERSON OWES THE RUN (ADR-052).
#
# [WALL: tests/notify.test.sh]
#
# What the person owes the run, declared at the source: the code that leaves the person a decision opens
# an item, the verb that records the answer closes it, and the one sender (lib/notify.sh) sends each open
# item at least once.
#
# THE STORE IS THE RUN'S. Each act on an ask (an opening, an answer, a send marked or taken back, a close)
# is one `ask` event appended through lib/log.sh to the run's log, `<docs>/record/<run>/run.log`, the one
# store of asks, so an ask answered in one session is closed for all; it survives the tmp wipe. A session
# acting for no run keeps `.bionic/tmp/owed-<session>.state`, written the same way; a session's own file is
# never read as its run's.
#
# THE ONE LIST (`_owed_lines`, from lib/reader.sh `reader_ask_rounds`) is one line per round of an item in
# the order the rounds opened. From the second on an event names its round by `round=<n>`; its fields are
# `sent=`, `title=`, `prompt=` (the line the run printed), `answer=` and `event=`, and `reply=`, the
# closer's words, which close the round. A key holds at most one open round, always its last, and closed
# rounds stay, since the minutes the person stood on each are the run's clock (`owed_rounds`).
#
# An append is one write, so no lock is held; a `|`, tab, CR or LF in a value is folded to a space. A key
# is `<kind>:<id>`, letters, digits and `:._-`. `owed_key` folds `approve:D<n>` onto `decide:D<n>`, so the
# approval and the decision are one item. The title is a short ASCII label (a push Title header); what the
# person decided is recorded by the verb that heard it, in the plan.
#
# WHERE IT RESOLVES. The root is `OWED_ROOT`, else `BIONIC_ROOT`, else `project_root` of the working
# directory; the session `OWED_SID`, else `BIONIC_SID`, else `CLAUDE_CODE_SESSION_ID`; the run the plan
# `OWED_PLAN` names, else the session's bound plan. A plan names a run while its name ends `.plan.md` and
# it is a file, or once gone while its seal stands. No session, no root, or a store or its directory that
# is a symlink: every function returns 1 and writes nothing. Nothing prints on stderr.
#
# bash 3.2, no associative arrays.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh project_root || :
bionic_need run.sh session_plan || :
bionic_need notify.sh notify_send || :
bionic_need reader.sh reader_ask_rounds || :
bionic_need time.sh _time_epoch || :

# owed_register <root> <plan> -> the run's log on stdout; rc 1 when <plan> names no run. A gone plan's log is
# the one its seal names.
owed_register() {
  local root="${1:-}" plan="${2:-}" run docs
  [ -n "$root" ] && [ -n "$plan" ] || return 1
  case "$plan" in *.plan.md) ;; *) return 1 ;; esac
  if [ ! -f "$plan" ]; then
    bionic_need seal.sh seal_verify || return 1
    seal_verify "$plan" >/dev/null 2>&1
    [ -n "$SEAL_LOG" ] && printf '%s\n' "$SEAL_LOG"; return
  fi
  run="$(reader_slug "$plan")" || return 1
  case "$run" in ''|.*|*[!A-Za-z0-9._-]*) return 1 ;; esac
  declare -F docs_root >/dev/null 2>&1 || return 1
  docs="$(docs_root "$root" 2>/dev/null)" && [ -n "$docs" ] || return 1
  reader_log_in "$docs/record/$run"
}

# owed_file -> the store's path: the run's log, else the session's own file; rc 1 with no session or root,
# even where the run names the store, so a preview that sets an invalid session writes nothing.
owed_file() { _owed_at && printf '%s\n' "$_OWED_F"; }
# _owed_at sets it in _OWED_F, the run's plan in _OWED_P (empty for a session file), the root in _OWED_R.
_owed_at() {
  local root sid plan
  _OWED_F=""; _OWED_P=""; _OWED_R=""
  sid="${OWED_SID:-${BIONIC_SID:-${CLAUDE_CODE_SESSION_ID:-}}}"
  [ -n "$sid" ] || return 1
  case "$sid" in *[!A-Za-z0-9._-]*|.|..) return 1 ;; esac
  root="${OWED_ROOT:-${BIONIC_ROOT:-}}"
  if [ -z "$root" ] && declare -F project_root >/dev/null 2>&1; then
    root="$(project_root "$PWD" 2>/dev/null)"
  fi
  [ -n "$root" ] || return 1
  _OWED_R="$root"
  plan="${OWED_PLAN:-}"
  if [ -z "$plan" ] && declare -F session_plan >/dev/null 2>&1; then
    plan="$(session_plan "$root" "$sid" 2>/dev/null)" || plan=""
  fi
  _owed_run "$root" "$plan" && return 0
  _OWED_F="$root/.bionic/tmp/owed-$sid.state"
}
_owed_run() {  # <root> <plan> -> 0 with the run's log and its plan set as _owed_at sets them; 1 when <plan> names no run
  _OWED_F="$(owed_register "$1" "$2")" || return 1
  _OWED_P="$2"
}

# finding_owed_key <record>#<n> -> `finding:` and the identity with each character a key may not hold written
# `:`; `record/w/st.md#2` is `finding:record:w:st.md:2`.
finding_owed_key() {
  printf 'finding:%s' "$(printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9._-' ':')"
}

_owed_key_ok() {  # <key>
  case "${1:-}" in
    ''|*[!A-Za-z0-9:._-]*) return 1 ;;
    *:*) return 0 ;;
  esac
  return 1
}

# owed_key <key> -> the key the store files it under, by the reader's `ask_key`: `approve:D<n>` is `decide:D<n>`.
owed_key() {
  _OWED_KEY="${1:-}" awk "$_READER_KEY_AWK"'BEGIN { print ask_key(ENVIRON["_OWED_KEY"]) }'
}

_owed_clean() {  # <value> -> the value with | TAB CR LF folded to a space
  printf '%s' "${1:-}" | tr '|\t\r\n' '    '
}

# owed_now -> the instant every line here is stamped with, ISO-UTC (BIONIC_NOW_EPOCH when a number).
owed_now() { epoch_iso "$(time_now)"; }

# _owed_dir_ok <store path> -> 0 when neither the store nor its directory is a link.
_owed_dir_ok() {
  local d="${1%/*}"
  [ -L "$d" ] && return 1
  [ -L "$1" ] && return 1
  return 0
}

# _owed_lines -> the one list of the store _owed_at set; rc 1 when it cannot be read. A link is not read.
_owed_lines() {
  if [ -f "$_OWED_P" ]; then [ ! -L "$_OWED_F" ] && reader_ask_rounds "$_OWED_P"; return; fi
  [ -f "$_OWED_F" ] && [ ! -L "$_OWED_F" ] || return 0
  reader_ask_rounds - < "$_OWED_F"
}

# _owed_last <key> -> the key's last round as <state> TAB <round> TAB <sent>; rc 1 when unreadable.
_owed_last() {
  local l
  l="$(_owed_lines)" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$1" "$_READER_AWK"'
    line_kv("key") == key { s = line_kv("state") "\t" line_kv("round") "\t" line_kv("sent") } END { if (s != "") print s }'
}

# _owed_act <store> <ISO-UTC or -> <key> <round> <field>... -> one ask event appended; rc 1, nothing written,
# on a link or a failed append.
_owed_act() {
  local f="$1" at="$2" key="$3" r="$4"
  shift 4
  _owed_dir_ok "$f" || return 1
  bionic_need log.sh log_append || return 1
  [ "$at" != - ] || at="$(owed_now)"
  [ "$r" -gt 1 ] 2>/dev/null && set -- "round=$r" "$@"
  RUN_LOG="$f" LOG_AT="$at" log_append ask "key=$key" "$@" >/dev/null 2>&1
}
_owed_round() { local r="${1#*	}"; printf '%s\n' "${r%%	*}"; }  # <_owed_last line> -> its round

# owed_open <key> <title> <reply> [<plan sum>] -> rc 0, idempotent per key: an open item is left as it is,
# so a card rendered twice is one item and one send; a closed key opens a new round, unsent. <plan sum> is
# kept as `plan_sum=`; an open round drawn at another sum is written again at this one.
owed_open() {
  local key="${1:-}" title reply f st r s=-
  _owed_key_ok "$key" || return 1
  key="$(owed_key "$key")"
  title="$(_owed_clean "${2:-}")"
  reply="$(_owed_clean "${3:-}")"
  _owed_at || return 1; f="$_OWED_F"
  _owed_dir_ok "$f" || return 1
  st="$(_owed_last "$key")" || return 1
  case "$st" in
    open*) [ -n "${4:-}" ] && [ "$(owed_drawn "$key")" != "$4" ] || return 0
      r="$(_owed_round "$st")"; s="${st##*	}" ;;
    *) r=$(( ${st:+$(_owed_round "$st")} + 1 )) ;;
  esac
  _owed_act "$f" - "$key" "$r" "sent=$s" "title=$title" "prompt=$reply" ${4:+"plan_sum=$4"}
}

# owed_drawn <key> [<plan> <root>] -> the `plan_sum=` of the key's open round, nothing when it holds none or is closed
owed_drawn() {
  _owed_store_for "${2:-}" "${3:-}" || return 1
  { if [ -f "$_OWED_P" ]; then reader_events "$_OWED_P"; else cat "$_OWED_F" 2>/dev/null; fi; } \
    | awk -F'|' -v k="$1" "$_READER_AWK$_READER_ASK_AWK"'
    ev() == "ask" && ask_key(line_kv("key")) == ask_key(k) { l = ask_round(); if ((v = line_kv("plan_sum")) != "") S[l] = v
      if (line_kv("reply") != "") C[l] = 1 }
    END { if (l != "" && !(l in C)) print S[l] }'
}

# owed_close <key> <by> [<at ISO-UTC>] -> rc 0; closes the key's open round at <at>, else now, keeping its
# `opened=` and its answer. A key that is not open is left alone.
owed_close() {
  local key="${1:-}" by at f st
  _owed_key_ok "$key" || return 1
  key="$(owed_key "$key")"
  by="$(_owed_clean "${2:-}")"
  at="${3:-}"
  case "$at" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) ;; *) at="$(owed_now)" ;; esac
  _owed_at || return 1; f="$_OWED_F"
  st="$(_owed_last "$key")" || return 1
  case "$st" in open*) ;; *) return 0 ;; esac
  _owed_act "$f" "$at" "$key" "$(_owed_round "$st")" "reply=${by:--}"
}

_owed_list() {  # -> owed_list's lines for the store _owed_at set
  local l
  l="$(_owed_lines)" || return 1
  printf '%s\n' "$l" | awk -F'|' "$_READER_AWK"'
    line_kv("state") == "open" { printf "%s\t%s\t%s\t%s\n", line_kv("key"), line_kv("sent"), line_kv("title"), line_kv("prompt") }'
}

# owed_lines [<plan> <root>] -> the one list of the run <plan> names, else of `owed_file`.
owed_lines() {
  _owed_store_for "${1:-}" "${2:-}" || return 1
  _owed_lines
}

# owed_list -> one line per OPEN item: <key> TAB <sent ISO or -> TAB <title> TAB <reply>.
owed_list() {
  _owed_at || return 1
  _owed_list
}

# owed_rounds <key ERE> [<plan> <root>] -> per round of every key the ERE matches whole, in opening order:
# <key> TAB <round> TAB <open|closed> TAB <opened ISO or -> TAB <closed ISO, or - while open>.
owed_rounds() {
  local l
  [ -n "${1:-}" ] || return 1
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | OWED_P="^(${1})\$" awk -F'|' "$_READER_AWK"'
    { k = line_kv("key"); r = line_kv("round") }
    k == "" || k !~ ENVIRON["OWED_P"] { next }
    line_kv("state") == "open" { printf "%s\t%s\topen\t%s\t-\n", k, r, line_kv("at"); next }
    { o = line_kv("opened"); printf "%s\t%s\tclosed\t%s\t%s\n", k, r, (o == "" ? "-" : o), line_kv("at") }'
}

# owed_list_plan <plan> <root> -> owed_list's lines for the run <plan> names, never the caller's session;
# rc 1 with no plan or root.
owed_list_plan() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _owed_run "$2" "$1" || return 0
  _owed_list
}

# THE ANSWER is what the user said to an ask not yet closed (`no` to a waiver, `carry` to a finding), the
# open round's last fields, `answer=<word>|answered=<ISO-UTC>|event=<what or ->`; it never closes the ask,
# which closes at the event the answer names. What an ask waits on is never stored: `ask_waits_on` derives it.

# _owed_store_for [<plan> <root>] -> the run's log <plan> names when both are given, else `owed_file`'s.
_owed_store_for() {
  if [ -n "${1:-}" ] && [ -n "${2:-}" ]; then _OWED_F=""; _OWED_P=""; _owed_run "$2" "$1"; return; fi
  _owed_at
}

# owed_answer <key> <word> [<event>] -> rc 0 with the answer on the open round, replacing an earlier one;
# rc 1, nothing written, when the key is not open or the word is not one word of letters, digits and `._-`.
owed_answer() {
  local key="${1:-}" word="${2:-}" event f st
  _owed_key_ok "$key" || return 1
  case "$word" in ''|*[!A-Za-z0-9._-]*) return 1 ;; esac
  key="$(owed_key "$key")"
  event="$(_owed_clean "${3:-}")"
  _owed_at || return 1; f="$_OWED_F"
  st="$(_owed_last "$key")" || return 1
  case "$st" in open*) ;; *) return 1 ;; esac
  _owed_act "$f" - "$key" "$(_owed_round "$st")" "answer=$word" "event=${event:--}"
}

_owed_answers() {  # -> owed_answers' lines for the store _owed_at set
  local l
  l="$(_owed_lines)" || return 1
  printf '%s\n' "$l" | awk -F'|' "$_READER_AWK"'
    line_kv("state") == "open" && line_kv("answer") != "" {
      printf "%s\t%s\t%s\t%s\n", line_kv("key"), line_kv("answer"), line_kv("answered"), line_kv("event") }'
}

# owed_answers [<plan> <root>] -> per open answered item: <key> TAB <word> TAB <answered ISO> TAB <event or ->.
owed_answers() {
  _owed_store_for "${1:-}" "${2:-}" || return 1
  _owed_answers
}

# owed_answer_of <key> [<plan> <root>] -> `<word> TAB <answered ISO> TAB <event or ->` from the key's last
# line, open or closed; a new round starts with none.
owed_answer_of() {
  local key l
  key="$(owed_key "${1:-}")"
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$key" "$_READER_AWK"'
    line_kv("key") == key { a = line_kv("answer"); s = a "\t" line_kv("answered") "\t" line_kv("event") }
    END { if (a != "") print s }'
}

# ask_waits_on <key> [<plan> <root>] -> `user` or `event <what>`. Every kind the user rules, an unanswered
# waiver or finding, and an unknown kind wait on the user. A waiver answered no waits on its review's next
# run; a finding answered carry on its event, else the release card; a carry on the release card; a
# delivery on the close-out; a held merge on its open waivers' events, the user while one is unanswered.
ask_waits_on() {
  local key ans word ev
  key="$(owed_key "${1:-}")"
  case "$key" in
    carry:*) printf 'event release card\n'; return 0 ;;
    delivered:*) printf 'event close-out\n'; return 0 ;;
    hold:merge) _owed_hold_waits "${2:-}" "${3:-}"; return 0 ;;
    waive:*|finding:*) : ;;
    *) printf 'user\n'; return 0 ;;
  esac
  ans="$(owed_answer_of "$key" "${2:-}" "${3:-}")"
  word="${ans%%	*}"; ev="${ans##*	}"; [ "$ev" != - ] || ev=""
  case "$key|$word" in
    waive:*\|no) printf 'event %s\n' "${ev:-review ${key#waive:} re-run}" ;;
    finding:*\|carry) printf 'event %s\n' "${ev:-release card}" ;;
    *) printf 'user\n' ;;
  esac
  return 0
}

_owed_hold_waits() {  # [<plan> <root>] -> what hold:merge waits on: the open waivers' events, or user
  local k w out="" any="" ks=""
  ! _owed_store_for "${1:-}" "${2:-}" 2>/dev/null || ks="$(_owed_list | cut -f1)"
  for k in $ks; do
    case "$k" in waive:*) : ;; *) continue ;; esac
    any=1
    w="$(ask_waits_on "$k" "${1:-}" "${2:-}")"
    case "$w" in event\ *) out="${out:+$out, }${w#event }" ;; *) printf 'user\n'; return 0 ;; esac
  done
  if [ -n "$any" ]; then printf 'event %s\n' "$out"; else printf 'user\n'; fi
}

# owed_unsent [<key prefix>] -> the keys of the open unsent items, in opening order (the suites' reading).
owed_unsent() {
  owed_list | awk -F'\t' -v p="${1:-}" '$2 == "-" && index($1, p) == 1 { print $1 }'
}

# owed_mark_sent <key> -> stamps an open unsent item sent now; rc 1 when the key has no round. For the suites.
owed_mark_sent() {
  local key="${1:-}" f st
  _owed_key_ok "$key" || return 1
  key="$(owed_key "$key")"
  _owed_at || return 1; f="$_OWED_F"
  st="$(_owed_last "$key")" && [ -n "$st" ] || return 1
  case "$st" in "open	"*"	-") _owed_act "$f" - "$key" "$(_owed_round "$st")" "sent=$(owed_now)" ;; esac
}

# owed_send [<key prefix>] -> rc 0, silent. Every open unsent item is marked sent, then handed to
# notify_send, so a caller killed mid-send never sends one twice. A failed send puts its mark back and
# stops the loop, so a dead network costs one attempt a turn. No channel declared: the store is not read.
owed_send() { _owed_push "${1:-}" ""; }

# THE REPEAT. A held ask is sent again at gaps that shrink: `notify-repeat:` in the project's config, the
# last gap repeating, counted from the round's opening (default 0, 30, 45, 55, 65 minutes, then every ten).
# Due is read from the round's own `at=` and `sent=`. Held OWED_HIGH_AFTER seconds a send goes high,
# OWED_URGENT_AFTER urgent, saying how long it held and what waits behind it.
OWED_REPEAT_DEFAULT="30m 15m 10m"
OWED_HIGH_AFTER=3600
OWED_URGENT_AFTER=7200

# owed_resend <asks> -> rc 0, silent: owed_send's loop over the rounds the sitrep's ask lines (key TAB holds
# TAB title TAB raised TAB waits) list as waiting on the person and the repeat says are due.
owed_resend() { [ -z "${1:-}" ] || _owed_push "" "$1"; }

_owed_gaps() {  # <words> -> _OWED_GAPS, the seconds of each word; rc 1 when one is no duration
  local w s; _OWED_GAPS=""
  for w in $1; do s="$(parse_seconds "$w")" || return 1; _OWED_GAPS="$_OWED_GAPS $s"; done
  [ -n "$_OWED_GAPS" ]
}

_owed_push() {  # <key prefix> <asks or empty> -> owed_send's sends, or with <asks> owed_resend's
  local asks="$2" due now="" key r prev age holds title prompt pri body
  declare -F notify_send >/dev/null 2>&1 || return 0
  notify_declared || return 0
  _owed_at || return 0
  _OWED_GAPS=""
  if [ -n "$asks" ]; then
    bionic_need observe.sh parse_seconds && bionic_need roots.sh config_value || return 0
    _owed_gaps "$(config_value "$_OWED_R" notify-repeat "$OWED_REPEAT_DEFAULT")" || _owed_gaps "$OWED_REPEAT_DEFAULT" || return 0
    now="$(time_now)"
  fi
  due="$({ printf '%s\n\034\n' "$asks"; _owed_lines; } | OWED_GAPS="$_OWED_GAPS" OWED_NOW="$now" OWED_PREFIX="$1" \
    awk -F'|' "$_READER_AWK$_TIME_ISO_AWK"'
    function nz(v) { return v == "" ? "-" : v }
    BEGIN { OFS = "\t"; n = split(ENVIRON["OWED_GAPS"], g, " "); now = ENVIRON["OWED_NOW"] + 0 }
    !rd { if ($0 == "\034") rd = 1; else if (split($0, a, "\t") >= 5 && a[5] == "user") H[a[1]] = a[2]; next }
    line_kv("state") != "open" { next }
    { k = line_kv("key"); se = line_kv("sent"); o = iso2epoch(line_kv("at")); if (o < 0) o = now }
    !n && (se != "-" || index(k, ENVIRON["OWED_PREFIX"]) != 1) { next }
    n && !(k in H) { next }
    n && se != "-" && (s = iso2epoch(se)) >= 0 {
      for (j = 1; j < n && (off += g[j]) <= s - o; j++) ;
      off = 0; if (now < s + g[j]) next }
    { print k, line_kv("round"), se, now - o, nz(H[k]), nz(line_kv("title")), nz(line_kv("prompt")) }')"
  while IFS=$'\t' read -r key r prev age holds title prompt; do
    [ -n "$key" ] || continue
    [ "$title" != - ] || title=""; [ "$prompt" != - ] || prompt=""
    _owed_act "$_OWED_F" - "$key" "$r" "sent=$(owed_now)" || continue
    pri=""; body="$prompt"
    if [ -n "$asks" ]; then
      [ "$age" -lt "$OWED_HIGH_AFTER" ] || pri=high
      [ "$age" -lt "$OWED_URGENT_AFTER" ] || pri=urgent
      body="$prompt (held $(fmt_age "$age"); holds $holds)"
    fi
    NOTIFY_KEY="$key" NOTIFY_PRIORITY="$pri" notify_send "$title" "$body" >/dev/null 2>&1
    if [ "${NOTIFY_RC:-0}" = 2 ]; then
      _owed_act "$_OWED_F" - "$key" "$r" "sent=$prev" >/dev/null 2>&1
      break
    fi
  done <<OWED_DUE
$due
OWED_DUE
  return 0
}

# owed_unheard -> `notify: <OWED_UNHEARD>`, rc 0, when no channel is declared (silenced under
# BIONIC_NOTIFY=off); nothing, rc 1, when one is. Every printer of a holding ask calls it beside the ask.
OWED_UNHEARD='none — no channel is declared, so an ask reaches the person only in this chat'
owed_unheard() {
  declare -F notify_declared >/dev/null 2>&1 && notify_declared && return 1
  local w="$OWED_UNHEARD"
  [ "${BIONIC_NOTIFY:-}" != off ] || w="off — sends are silenced${w#*declared}"
  printf 'notify: %s\n' "$w"
}
