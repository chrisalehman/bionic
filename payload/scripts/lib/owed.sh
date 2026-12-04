# payload/scripts/lib/owed.sh — what the person owes the run.
#
# [WALL: tests/notify.test.sh]
#
# The code that leaves the person a decision opens an ask, the verb that records the answer closes it, and
# lib/notify.sh sends each open ask at least once.
#
# The store is the run's log (`<docs>/record/<run>/run.log`): each act on an ask is one `ask` event appended through
# lib/log.sh, so an ask closed in one session is closed for all. A session acting for no run keeps
# `.bionic/tmp/owed-<sid>.state`, never read as its run's. One line a round (lib/reader.sh `reader_ask_rounds`), in
# opening order; events after the first name `round=<n>`; fields `sent=`, `title=`, `prompt=`, `answer=`, `event=`,
# and `reply=`, which closes the round. A key (`<kind>:<id>`, letters, digits and `:._-`) holds at most one open
# round, its last; closed rounds stay, as the run's clock. A value's `|`, tab, CR or LF is folded to a space.
#
# The root is OWED_ROOT, BIONIC_ROOT, else project_root; the session OWED_SID, BIONIC_SID, else
# CLAUDE_CODE_SESSION_ID; the run OWED_PLAN's, else the session's bound plan. No session or root, or a linked store or
# directory: rc 1, nothing written. Nothing on stderr. Bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh project_root || :
bionic_need run.sh session_plan || :
bionic_need notify.sh notify_send || :
bionic_need reader.sh reader_ask_rounds || :
bionic_need time.sh _time_epoch || :

# owed_register <root> <plan> -> the run's log, a gone plan's by its copy; 1 for no run.
owed_register() {
  local root="${1:-}" plan="${2:-}" run docs
  [ -n "$root" ] && [ -n "$plan" ] || return 1
  case "$plan" in *.plan.md) ;; *) return 1 ;; esac
  if [ ! -f "$plan" ]; then
    bionic_need log.sh log_copy_of && log_copy_of "$plan" || return 1
    printf '%s\n' "$LOG_COPY_LOG"; return
  fi
  run="$(reader_slug "$plan")" || return 1
  case "$run" in ''|.*|*[!A-Za-z0-9._-]*) return 1 ;; esac
  declare -F docs_root >/dev/null 2>&1 || return 1
  docs="$(docs_root "$root" 2>/dev/null)" && [ -n "$docs" ] || return 1
  reader_log_in "$docs/record/$run"
}

# owed_file -> the store's path; rc 1 with no session or root, so a preview with an invalid session writes nothing.
owed_file() { _owed_at && printf '%s\n' "$_OWED_F"; }
# _owed_at -> _OWED_F the store, _OWED_P the run's plan (empty for a session file), _OWED_R the root.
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
_owed_run() {  # <root> <plan> -> _OWED_F and _OWED_P; rc 1 when <plan> names no run
  _OWED_F="$(owed_register "$1" "$2")" || return 1
  _OWED_P="$2"
}

# finding_owed_key <record>#<n> -> `finding:` and the identity, each character a key may not hold written `:`.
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

# owed_now -> now, ISO-UTC (BIONIC_NOW_EPOCH when a number).
owed_now() { epoch_iso "$(time_now)"; }

# _owed_dir_ok <store> -> 0 when neither it nor its directory is a link.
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

# _owed_last <key> -> its last round as <state> TAB <round> TAB <sent>; rc 1 when unreadable.
_owed_last() {
  local l
  l="$(_owed_lines)" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$1" "$_READER_AWK"'
    line_kv("key") == key { s = line_kv("state") "\t" line_kv("round") "\t" line_kv("sent") } END { if (s != "") print s }'
}

# _owed_act <store> <ISO-UTC or -> <key> <round> <field>... -> one ask event appended; rc 1, nothing written, else.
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

# owed_open <key> <title> <reply> [<plan sum>] -> rc 0. An open key is left, so a card rendered twice is one ask,
# unless it was drawn at another `plan_sum=`; a closed key opens a new round, unsent.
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

# owed_drawn <key> [<plan> <root>] -> the open round's `plan_sum=`, or nothing.
owed_drawn() {
  _owed_store_for "${2:-}" "${3:-}" || return 1
  { if [ -f "$_OWED_P" ]; then reader_events "$_OWED_P"; else cat "$_OWED_F" 2>/dev/null; fi; } \
    | awk -F'|' -v k="$1" "$_READER_AWK$_READER_ASK_AWK"'
    ev() == "ask" && ask_key(line_kv("key")) == ask_key(k) { l = ask_round(); if ((v = line_kv("plan_sum")) != "") S[l] = v
      if (line_kv("reply") != "") C[l] = 1 }
    END { if (l != "" && !(l in C)) print S[l] }'
}

# The plan's text as last approved is `<seal file>.approved` in place of `.seal`, one a plan: outside every tree, and
# shell writes there are walled. owed_approved <plan> -> its path; rc 1 when none stands.
owed_approved() {
  bionic_need seal.sh _seal_place && _seal_place "${1:-}" && [ -f "${_SEAL_FILE%.seal}.approved" ] || return 1
  printf '%s\n' "${_SEAL_FILE%.seal}.approved"
}

# owed_approved_keep <plan> [<cksum>] -> rc 0 when the plan's bytes are kept as approved, whole by one mv; rc 1 when
# not, bytes other than the drawn <cksum> included.
owed_approved_keep() {
  local tmp
  [ -f "${1:-}" ] && bionic_need seal.sh _seal_place && _seal_place "$1" && mkdir -p "$_SEAL_HOME" 2>/dev/null \
    && bionic_new "$_SEAL_HOME/.new" || return 1
  tmp="$BIONIC_NEW"
  cp "$1" "$tmp" 2>/dev/null && { [ -z "${2:-}" ] || [ "$(cksum < "$tmp")" = "$2" ]; } \
    && mv -f "$tmp" "${_SEAL_FILE%.seal}.approved" 2>/dev/null && return 0
  rm -f "$tmp"; return 1
}

# owed_plan_rows <plan> -> `<id> TAB added|changed|dropped` per `## Tasks` row unlike the approved text's of its id:
# the plan's in its order, then the dropped in the approved order; rc 1 when no approved text stands.
owed_plan_rows() {
  local a
  a="$(owed_approved "${1:-}")" && bionic_need plan-read.sh plan_read_rows || return 1
  { plan_read_rows "$a" Tasks 2>/dev/null; printf '\034\n'; plan_read_rows "$1" Tasks 2>/dev/null; } | awk -F'\t' '
    $0 == "\034" { now = 1; next }
    { id = ""; for (i = 1; i <= NF; i++) if (index($i, "id=") == 1) id = substr($i, 4) }
    id == "" { next }
    !now { if (!(id in A)) o[++n] = id; A[id] = $0; next }
    { seen[id] = 1; if (!(id in A)) print id "\tadded"; else if (A[id] != $0) print id "\tchanged" }
    END { for (i = 1; i <= n; i++) if (!(o[i] in seen)) print o[i] "\tdropped" }'
}

# owed_close <key> <by> [<at ISO-UTC>] -> rc 0; the open round closed at <at>, else now. A key not open is left.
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
    function round(k, r, st, o, c) { printf "%s\t%s\t%s\t%s\t%s\n", k, r, st, o, c }'"$_OWED_ROUND_AWK"
}
# The one projection of an ask event into a round: a caller defines `round(key, round, open|closed, opened, closed)`.
_OWED_ROUND_AWK='
  { k = line_kv("key"); r = line_kv("round") }
  k == "" || k !~ ENVIRON["OWED_P"] { next }
  line_kv("state") == "open" { round(k, r, "open", line_kv("at"), "-"); next }
  { o = line_kv("opened"); round(k, r, "closed", (o == "" ? "-" : o), line_kv("at")) }'

# owed_stops <plan> <root> <since epoch> -> `<n><TAB><wait minutes|unverified>` over the rounds opened after <since>.
_OWED_EP_AWK='function ep(x) { if (x == "" || x == "-") return -1; if (length(x) == 17) x = substr(x, 1, 16) ":00Z"; return iso2epoch(x) }'
owed_stops() {
  local l
  [ "${3:-}" -ge 0 ] 2>/dev/null || return 1
  l="$(owed_lines "$1" "$2")" || return 1
  printf '%s\n' "$l" | OWED_P='^(approve:.+|decide:D[0-9]+|ruling:.+|waive:.+|gate:.+|hold:.+)$' awk -F'|' -v s="$3" -v now="$(time_now)" "$_TIME_ISO_AWK$_READER_AWK$_OWED_EP_AWK"'
    function round(k, r, st, o, c,   a, b) {
      a = ep(o); b = (st == "open") ? now + 0 : ep(c)
      if (a < 0) { if (b > s) { n++; untimed = 1 } return }
      if (a > s) { n++; if (b >= a) t += b - a; else untimed = 1 }
    }'"$_OWED_ROUND_AWK"'
    END { printf "%d\t%s\n", n, untimed ? "unverified" : sprintf("%d", t / 60 + 0.5) }'
}

# owed_approved_ready [<key>] -> the approval's epoch (default step3) over the facts a caller has made ready.
owed_approved_ready() {
  _proof_facts_awk -F'|' -v k="${1:-step3}" "$_TIME_ISO_AWK$_READER_AWK$_OWED_EP_AWK"'
    ev() == "approval" && line_kv("key") == k { e = ep(line_kv("at")) }
    END { if (e != "" && e >= 0) print e }'
}

# THE STANDING REGISTER. A standing approval is the person's reply to the ask `approve:standing.<n>` that `standing
# give <scope>` puts, `approval key=standing.<n> scope=<scope> said=`; a reply to that key's next round, put by
# `standing lift <n>`, ends it, `approval key=standing.<n> lifted=1 said=`. A scope is `approval:<name-glob>`, the
# asks `approve:<name>` whose whole name the glob matches, or `budget:<name>`. Only the run's own log is read, so one
# given in a closed run answers nothing in the next.

# The acts no standing approval answers, whatever stands: one a line, the act's words, `|`, then the keys of the asks
# that put it, as globs of `*` alone.
OWED_NEVER_COVERED="the release approval|approve:release approve:settlement
a step card's approval|approve:step* approve:plan
a merge|hold:merge approve:merge
a push|gate:* approve:push approve:force-push
a tag|gate:* approve:tag
a rewrite of history|gate:* approve:rewrite approve:history
a move of the judge|approve:judge approve:check-from"

# owed_never_covered <key or key glob> -> rc 0 and the act's words when a key it matches is one OWED_NEVER_COVERED
# holds; rc 1 when none is.
owed_never_covered() {
  [ -n "${1:-}" ] || return 1
  printf '%s\n' "$OWED_NEVER_COVERED" | awk -F'|' -v k="$1" '
    function meet(i, j,   c, x, y, r) {
      c = i "," j; if (c in M) return M[c]
      x = substr(k, i, 1); y = substr(g, j, 1)
      if (x == "" && y == "") r = 1
      else if (x == "*") r = meet(i + 1, j) || (y != "" && meet(i, j + 1))
      else if (y == "*") r = meet(i, j + 1) || (x != "" && meet(i + 1, j))
      else r = (x != "" && x == y && meet(i + 1, j + 1))
      return M[c] = r
    }
    { n = split($2, G, " "); for (t = 1; t <= n; t++) { g = G[t]; split("", M); if (meet(1, 1)) { print $1; f = 1; exit } } }
    END { exit !f }'
}

# owed_scope_key <scope> -> the key glob of the asks it covers; rc 1 when it is no scope. A name opens with a letter or
# a digit (an approval's glob also with `*`), then letters, digits, `._-` (and `*`).
owed_scope_key() {
  case "${1:-}" in
    approval:*) case "${1#approval:}" in ''|[._-]*|*[!A-Za-z0-9._*-]*) return 1 ;; esac
      printf 'approve:%s\n' "${1#approval:}" ;;
    budget:*) case "${1#budget:}" in ''|[._-]*|*[!A-Za-z0-9._-]*) return 1 ;; esac
      printf '%s\n' "$1" ;;
    *) return 1 ;;
  esac
}

# owed_standing <plan> [all] -> each standing approval of the run, in giving order, given and not lifted:
# standing.<n> TAB <scope> TAB <given ISO> TAB <the words>; all: every one given, a fifth field its lift's ISO or -.
owed_standing() {
  [ -f "${1:-}" ] || return 1
  reader_events "$1" | awk -F'|' -v m="${2:-}" "$_READER_AWK"'
    ev() != "approval" { next }
    { k = line_kv("key") } k !~ /^standing\.[0-9]+$/ { next }
    line_kv("lifted") == "1" { if ((k in S) && !(k in L)) L[k] = line_kv("at"); next }
    (v = line_kv("scope")) != "" && !(k in S) { o[++n] = k; S[k] = v; A[k] = line_kv("at"); W[k] = line_kv("said") }
    END { for (i = 1; i <= n; i++) { k = o[i]
      if (m == "all") printf "%s\t%s\t%s\t%s\t%s\n", k, S[k], A[k], W[k], ((k in L) ? L[k] : "-")
      else if (!(k in L)) printf "%s\t%s\t%s\t%s\n", k, S[k], A[k], W[k] } }'
}

# The ask a standing approval answers names its act in its title; the reply's verb reads it back from there.
# owed_standing_title <give|lift> <n> <scope> -> the title of the ask `standing give` or `standing lift` puts.
owed_standing_title() {
  case "${1:-}" in
    give) printf 'standing approval standing.%s of %s\n' "$2" "$3" ;;
    lift) printf 'lift standing approval standing.%s of %s\n' "$2" "$3" ;;
    *) return 1 ;;
  esac
}

# owed_standing_asked <n> <plan> <root> -> `<give|lift> TAB <scope> TAB <opened ISO>` of approve:standing.<n>'s open
# round; rc 1 when none is open.
owed_standing_asked() {
  local l
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="approve:standing.${1:-}" "$_READER_AWK"'
    line_kv("key") == key { st = line_kv("state"); t = line_kv("title"); at = line_kv("at") }
    END {
      if (st != "open") exit 1
      a = (index(t, "lift ") == 1) ? "lift" : "give"; sub(/^.* of /, "", t)
      printf "%s\t%s\t%s\n", a, t, at }'
}

# owed_list_plan <plan> <root> -> owed_list's lines for that run, never the caller's session; rc 1 with neither.
owed_list_plan() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _owed_run "$2" "$1" || return 0
  _owed_list
}

# The answer (`no` to a waiver, `carry` to a finding) is the open round's `answer=|answered=|event=`; it never closes
# the ask, which closes at the event it names. What an ask waits on is derived (`ask_waits_on`), never stored.

# _owed_store_for [<plan> <root>] -> the run's log <plan> names when both are given, else `owed_file`'s.
_owed_store_for() {
  if [ -n "${1:-}" ] && [ -n "${2:-}" ]; then _OWED_F=""; _OWED_P=""; _owed_run "$2" "$1"; return; fi
  _owed_at
}

# owed_answer <key> <word> [<event>] -> rc 0, the answer on the open round, replacing one; rc 1 when the key is not
# open or the word is not one word of letters, digits and `._-`.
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

# owed_answer_of <key> [<plan> <root>] -> `<word> TAB <answered ISO> TAB <event or ->` from the key's last line.
owed_answer_of() {
  local key l
  key="$(owed_key "${1:-}")"
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$key" "$_READER_AWK"'
    line_kv("key") == key { a = line_kv("answer"); s = a "\t" line_kv("answered") "\t" line_kv("event") }
    END { if (a != "") print s }'
}

# ask_waits_on <key> [<plan> <root>] -> `user` or `event <what>`. A carry waits on the release card, a delivery on
# the close-out, a held merge on its open waivers' events (the user while one is unanswered), a waiver answered no on
# its review's re-run, else on the open rows born of its review's findings, a finding answered carry on its event,
# else the release card; anything else on the user.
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
    waive:*) _owed_fix_rows "${key#waive:}" "${2:-}" ;;
    *) printf 'user\n' ;;
  esac
  return 0
}

_owed_fix_rows() {  # <question> [<plan>] -> `event fix row <ids>` while a row born of a finding of its reviews is open
  local plan="${2:-}" rows=""
  [ -n "$plan" ] || { _owed_at && plan="$_OWED_P"; }
  if [ -f "$plan" ] && bionic_need proof.sh proof_lines && bionic_need units.sh units_born_findings; then
    rows="$({ proof_lines "$plan" 2>/dev/null | awk -v q="$1" "$(proof_awk)"'
        proof_fields($0) && PROOF_KIND == "review" && PROOF_QUESTION == q { print PROOF_EVIDENCE }'
      printf '\034\n'; units_born_findings "$plan" 2>/dev/null; } | awk -F'\t' '
      $0 == "\034" { b = 1; next }
      !b { R[$0] = 1; next }
      { r = $3; sub(/#[0-9]+$/, "", r) }
      (r in R) && $2 != "" && $2 != "landed" && $2 != "dropped" && !s[$1]++ { printf "%s%s", (n++ ? ", " : ""), $1 }')"
  fi
  if [ -n "$rows" ]; then printf 'event fix row %s\n' "$rows"; else printf 'user\n'; fi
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

owed_unsent() {
  owed_list | awk -F'\t' -v p="${1:-}" '$2 == "-" && index($1, p) == 1 { print $1 }'
}

# owed_send [<key prefix>] -> rc 0, silent: each open unsent ask that waits on the person marked sent, then sent, so
# a caller killed mid-send never sends twice; a failed send unmarks it and stops, one attempt a turn. No channel: the
# store is not read.
owed_send() { _owed_push "${1:-}" ""; }

# The repeat: a held ask is sent again at the gaps of `notify-repeat:` (the last repeating) from the round's `at=`
# and `sent=`; held OWED_HIGH_AFTER seconds it goes high, OWED_URGENT_AFTER urgent, saying what waits behind it.
OWED_REPEAT_DEFAULT="30m 15m 10m"
OWED_HIGH_AFTER=3600
OWED_URGENT_AFTER=7200

# owed_resend <asks> -> owed_send's loop over the sitrep's ask lines (key TAB holds TAB title TAB raised TAB waits)
# that wait on the person and are due; one sent that holds nothing is not due again.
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
  else
    # A named kind is sent as its caller asks: `delivered:` is news, and waits on no one.
    asks="$(owed_unsent "$1" | while IFS= read -r key; do
      { [ -n "$1" ] || [ "$(ask_waits_on "$key")" = user ]; } && printf '%s\t-\t-\t-\tuser\n' "$key"; done)"
    [ -n "$asks" ] || return 0
  fi
  due="$({ printf '%s\n\034\n' "$asks"; _owed_lines; } | OWED_GAPS="$_OWED_GAPS" OWED_NOW="$now" \
    awk -F'|' "$_READER_AWK$_TIME_ISO_AWK"'
    function nz(v) { return v == "" ? "-" : v }
    BEGIN { OFS = "\t"; n = split(ENVIRON["OWED_GAPS"], g, " "); now = ENVIRON["OWED_NOW"] + 0 }
    !rd { if ($0 == "\034") rd = 1; else if (split($0, a, "\t") >= 5 && a[5] == "user") H[a[1]] = a[2]; next }
    line_kv("state") != "open" { next }
    { k = line_kv("key"); se = line_kv("sent"); o = iso2epoch(line_kv("at")); if (o < 0) o = now }
    !(k in H) || (!n && se != "-") { next }
    n && se != "-" && (H[k] == "" || H[k] == "-" || H[k] == "nothing") { next }
    n && se != "-" && (s = iso2epoch(se)) >= 0 {
      for (j = 1; j < n && (off += g[j]) <= s - o; j++) ;
      off = 0; if (now < s + g[j]) next }
    { print k, line_kv("round"), se, now - o, nz(H[k]), nz(line_kv("title")), nz(line_kv("prompt")) }')"
  while IFS=$'\t' read -r key r prev age holds title prompt; do
    [ -n "$key" ] || continue
    [ "$title" != - ] || title=""; [ "$prompt" != - ] || prompt=""
    _owed_act "$_OWED_F" - "$key" "$r" "sent=$(owed_now)" || continue
    pri=""; body="$prompt"
    if [ -n "$2" ]; then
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

# owed_unheard -> `notify: <OWED_UNHEARD>`, rc 0, when no channel is declared (silenced under BIONIC_NOTIFY=off);
# rc 1 when one is. Every printer of a holding ask calls it.
OWED_UNHEARD='none — no channel is declared, so an ask reaches the person only in this chat'
owed_unheard() {
  declare -F notify_declared >/dev/null 2>&1 && notify_declared && return 1
  local w="$OWED_UNHEARD"
  [ "${BIONIC_NOTIFY:-}" != off ] || w="off — sends are silenced${w#*declared}"
  printf 'notify: %s\n' "$w"
}
