# payload/scripts/lib/owed.sh — WHAT THE PERSON OWES THE RUN (ADR-052).
#
# [WALL: tests/notify.test.sh]
#
# WHY IT EXISTS. No code decided "this turn ends blocked on the person": the blocks lived as
# separate printed lines (a Step card's question, the tick's GATE, an approval a row reads), and
# nothing remembered which of them the person had already been told about. This is that memory,
# declared at the source: the code that leaves the person a decision opens an item, the verb
# that records the answer closes it, and the one sender (lib/notify.sh) sends each open item
# at least once: a send that fails, a timeout after the service accepted it included, is sent
# again by the next caller, so the person may hear of an item twice and never not at all.
#
# THE STORE IS THE RUN'S. An ask belongs to the run it holds, not to the session that raised it. Each act on it (an
# opening, an answer, a send marked or taken back, a close) is one `ask` event appended to the run's log,
# `<docs>/record/<run>/run.log`, <run> the plan's file name less `.plan.md`, through the one appender (lib/log.sh) and
# at this library's clock. The log is the run's one store of asks, and no other file is read for one. Every session acting for the run, a helper's stand-in session
# included, writes there and reads there, so an ask answered in one session is closed for all of them. It lives under
# record/, not tmp/, so an ask raised late in a run survives the tmp wipe and the close-out can still read it. A session
# acting for no run keeps `.bionic/tmp/owed-<session>.state`, session-keyed like every other `<class>-<session>.state`
# there, wiped with them, and written the same way; only its events are read. A session's own file is never read as its
# run's, bound or not.
#
# THE ONE LIST (`_owed_lines`) is one line per round of an item in the order the rounds opened, the last line of a key
# its current state: the reader's rounds (lib/reader.sh `reader_ask_rounds`, which holds the line's shape), of the run's
# plan, or of a session's own file. An event names its round by `round=<n>`
# from the second on and sets on it the fields it carries: `sent=` and `title=`; `prompt=`, the line the run printed;
# `answer=` and `event=`, answered at the event's instant; and `reply=`, the closer's words, which close the round.
#
# A line's answer fields are an answer the user gave the open ask (THE ANSWER, below); a closed line keeps them.
#
# EVERY ROUND IS KEPT. An item opened again after it closed (a decision put again after its ruling) is a new round
# beside the closed one, carrying `round=<n>`, the first round's 1 implicit. A key holds at most ONE OPEN round, always
# its last, so every reader of the current state reads a key's last line, and the closer closes that round. The closed
# rounds stay, because the minutes the person stood on each are the run's clock (`owed_rounds`).
#
# An append is one write, so two writers never interleave and no lock is held: two writers of one act write one round
# twice and the list reads it once. A `|`, a tab, a CR or a LF in a value is folded to a space on the way in: no value
# can forge a field. A key is
# `<kind>:<id>` (`approve:step1`, `gate:<hash>`), letters, digits and `:._-` only.
#
# A DECISION HAS ONE KEY, `decide:D<n>`. A row that waits on a numbered decision reads it as
# `approval:D<n>`, so the tick and the dispatch wall open `approve:D<n>` and the approve verb closes
# it, while the pages owe the same decision from the design ledger's put. One reply answers both,
# so `owed_key` folds the approval spelling onto the decision's key on every read and write here:
# every writer opens the same item, every closer closes it, and the person is owed it once.
#
# THE ITEM IS A NEED, NEVER THE DECISION. The title is a short ASCII label (it becomes a push
# notification's Title header), the reply is the one line the run printed for the block. What
# the person decided is recorded by the verb that heard it, in the plan.
#
# WHERE IT RESOLVES. The root is `OWED_ROOT`, else `BIONIC_ROOT` (a hook's context), else
# `project_root` of the working directory; the session is `OWED_SID`, else `BIONIC_SID`, else
# `CLAUDE_CODE_SESSION_ID`. The run is the plan `OWED_PLAN` names, else the session's bound plan
# (lib/run.sh `session_plan`); a caller that acts for a plan under a session no marker binds to it
# (the close-out's dry commits) names the plan. A plan names a run only while its name ends `.plan.md`
# and it is a file, or, once it is gone, while a seal still stands for it (lib/seal.sh): a changed run's
# asks outlive its plan, in the log the seal names. A scratch copy, or an archived run, whose seal the
# close lifted, names none, and its asks stay with the session. No session, no root, or a store or its directory that is a symlink: every
# function returns 1 and writes nothing. Silent at source time; nothing here prints on stderr, so a
# caller's output is the same with or without a store.
#
# BASH 3.2. No associative arrays.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh project_root || :
bionic_need run.sh session_plan || :
bionic_need notify.sh notify_send || :
bionic_need reader.sh reader_ask_rounds || :
bionic_need time.sh _time_epoch || :

# owed_register <root> <plan> -> the run's log, `<docs>/record/<run>/run.log`, where its asks are kept, on stdout; rc 1
# when <plan> names no run: a name that does not end `.plan.md` (a scratch copy's does not), or a plan gone with no
# seal standing. A gone plan's log is the one its seal names, since nothing else still leads to it.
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

# owed_file -> the store's absolute path on stdout: the run's log, else the session's own file; rc 1
# when there is no session or no root. The session is required even where the run names the store, so a
# caller that sets an invalid session to write nothing (a preview) writes nothing.
owed_file() { _owed_at && printf '%s\n' "$_OWED_F"; }
# _owed_at -> owed_file's store in _OWED_F, and in _OWED_P the plan of the run whose log it is (empty for a
# session's own file), in this shell; rc as owed_file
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

# finding_owed_key <record>#<n> -> the key of the finding's ruling: `finding:` and the identity with each character a
# key may not hold (`_owed_key_ok`: letters, digits and `:._-`) written `:`; `record/w/st.md#2` is
# `finding:record:w:st.md:2`. Here, in the asks library, so the poker and a landing's writes key an ask alike.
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

# owed_now -> the instant every line here is stamped with, ISO-UTC: BIONIC_NOW_EPOCH when it is a number (the clock
# seam the poker's readers honour, so a suite fixes every instant it reads), else the clock. A verb that writes an
# instant beside the log's own (the plan's approval) takes it from here, so the two agree to the second.
owed_now() { epoch_iso "$(time_now)"; }

# _owed_dir_ok <store path> -> 0 when its directory may be written: neither it nor the store is a
# link. The worktree's `.bionic` link to the main checkout is the one link a tree carries, and it
# is followed as the rest of bionic's writers follow it; the store's own directory (tmp/, or the
# run's record directory) may not be.
_owed_dir_ok() {
  local d="${1%/*}"
  [ -L "$d" ] && return 1
  [ -L "$1" ] && return 1
  return 0
}

# _owed_lines -> THE ONE LIST (above) of the store _owed_at set: a run's rounds from its plan, by the plan it holds, a
# session's, or a gone plan's, from the file. rc 1 when it cannot be read. A home that is a link is not read.
_owed_lines() {
  if [ -f "$_OWED_P" ]; then [ ! -L "$_OWED_F" ] && reader_ask_rounds "$_OWED_P"; return; fi
  [ -f "$_OWED_F" ] && [ ! -L "$_OWED_F" ] || return 0
  reader_ask_rounds - < "$_OWED_F"
}

# _owed_last <key> -> the key's last round in the store _owed_at set, as <state> TAB <round> TAB <sent>; nothing when
# it has none; rc 1 when the store cannot be read
_owed_last() {
  local l
  l="$(_owed_lines)" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$1" "$_READER_AWK"'
    line_kv("key") == key { s = line_kv("state") "\t" line_kv("round") "\t" line_kv("sent") } END { if (s != "") print s }'
}

# _owed_act <store> <ISO-UTC or -> <key> <round> <field>... -> rc 0 with one ask event on <key>'s round appended to the
# store, which is a log: the run's, or a session's own file, at <ISO-UTC> or this library's clock. rc 1, nothing
# written, when the store or its directory is a link or the append fails.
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

# owed_open <key> <title> <reply> [<plan sum>] -> rc 0. IDEMPOTENT PER KEY: an item already open is left as it
# is (sent or not) and nothing is written, so a card rendered twice is one item and one send. A key that
# was never seen is opened unsent; a key whose last round is closed is opened as a new round, unsent,
# after the rounds before it, which stay as they are: a new block on an old key is a new need, and the
# old one's minutes are kept. <plan sum> is the plan's `cksum` as a Step card drew it, kept on the round as
# `plan_sum=`: an open round drawn at another sum is written again, whole, at this one (`owed_drawn`).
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

# owed_close <key> <by> [<at ISO-UTC>] -> rc 0. Closes an open item, its one open round, at <at> when given (a verb that
# wrote the same instant elsewhere), else now; a key that is not open is left alone. The closed round keeps its opening
# as `opened=`, so the minutes the item stood open can still be counted once it is closed, and its answer, so what the
# item waited on once answered reads the same once it is closed.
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

# owed_lines [<plan> <root>] -> THE ONE LIST (above) of the run <plan> names under <root>, else of
# `owed_file`; rc 1 when there is no store or it cannot be read.
owed_lines() {
  _owed_store_for "${1:-}" "${2:-}" || return 1
  _owed_lines
}

# owed_list -> one line per OPEN item: <key> TAB <sent ISO or -> TAB <title> TAB <reply>.
owed_list() {
  _owed_at || return 1
  _owed_list
}

# owed_rounds <key ERE> [<plan> <root>] -> one line per round of every key the extended regular expression matches
# whole, open or closed, in the order they were opened: <key> TAB <round> TAB <open|closed> TAB <opened ISO or -> TAB
# <closed ISO, or - while open>; read as one list from the run <plan> names under <root>, else from `owed_file`. A round's
# number is its line's round=, else its place among the key's lines. A closed line written before closed lines kept
# their opening reads `-` for it.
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

# owed_list_plan <plan> <root> -> owed_list's lines for the run <plan> names, read from its log under <root>,
# never the caller's session. rc 1 when there is no plan or no root; nothing printed when <plan> names no run or its
# log holds no open item.
owed_list_plan() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _owed_run "$2" "$1" || return 0
  _owed_list
}


# THE ANSWER AND WHAT AN ASK WAITS ON. An answer is what the user has said to an ask that is not yet closed: `no` to a
# waiver, `carry` to a finding. It is stored on the open round, its line's last fields, and it never closes the ask:
#
#   …|key=<key>|state=open|…|answer=<word>|answered=<ISO-UTC>|event=<what or ->
#
# The ask closes at the event the answer names, where it closes today: a waiver when its review passes, is waived or a
# born row's landing settles it; a finding carried to a row at that row's landing (lib/line.sh); a finding carried with
# no row at the release approval card's reply. Because `owed_open` leaves an open line as it is, the re-open a failing
# pass makes keeps the answer, and a fresh open after a close starts with none. What an ask waits on is never stored:
# `ask_waits_on` derives it from the key's kind and its answer, so every reader asks the one function and no opener
# has a field to forget.

# _owed_store_for [<plan> <root>] -> the store a reader reads, set as _owed_at sets it: the run's log <plan> names
# under <root> when both are given, else `owed_file`'s. rc 1 when there is none.
_owed_store_for() {
  if [ -n "${1:-}" ] && [ -n "${2:-}" ]; then _OWED_F=""; _OWED_P=""; _owed_run "$2" "$1"; return; fi
  _owed_at
}

# owed_answer <key> <word> [<event>] -> rc 0 with the answer on the key's open round, the instant it was given and the
# event it waits on (`-` when none is named); a later answer replaces an earlier one. rc 1, nothing written, when the
# key is not open, the word is not one word of letters, digits and `._-`, or there is no store.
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

# owed_answers [<plan> <root>] -> one line per OPEN item that holds an answer: <key> TAB <word> TAB <answered ISO> TAB
# <event or ->, read as one list from the run <plan> names under <root>, else from `owed_file`.
owed_answers() {
  _owed_store_for "${1:-}" "${2:-}" || return 1
  _owed_answers
}

# owed_answer_of <key> [<plan> <root>] -> the key's answer, `<word> TAB <answered ISO> TAB <event or ->`, from its last
# line, open or closed, since a closed line keeps the answer it was given; nothing when it was never answered. A new
# round after a close is the key's last line and starts with no answer, so it reads none.
owed_answer_of() {
  local key l
  key="$(owed_key "${1:-}")"
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$key" "$_READER_AWK"'
    line_kv("key") == key { a = line_kv("answer"); s = a "\t" line_kv("answered") "\t" line_kv("event") }
    END { if (a != "") print s }'
}

# ask_waits_on <key> [<plan> <root>] -> `user` or `event <what>` on one line, rc 0, from the key's kind and its answer,
# read from its line open or closed.
# An unanswered waiver or finding, and every kind the user rules (a decision, a goal declared missed, an approval, a
# gate, a ruling, a matrix row), wait on the user; so does a kind this function does not know, because doubt is the
# user's. A waiver answered no waits on its review's next run; a finding answered carry on the event its answer names,
# else on the release card; a carry the run chose on the release card; a delivery on the close-out; a held merge on
# what the open waivers holding it wait on, the user while one is unanswered or none is open.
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

# owed_unsent [<key prefix>] -> the keys of the open items not yet sent, one per line, in the order
# they were opened; with a prefix, only the keys that start with it. No shipped reader asks it: it is the suites'
# reading of what a send marked.
owed_unsent() {
  owed_list | awk -F'\t' -v p="${1:-}" '$2 == "-" && index($1, p) == 1 { print $1 }'
}

# owed_mark_sent <key> -> rc 0. Stamps an open item not yet sent as sent, now; rc 1 when the key has no round.
# No verb calls it (a send marks its own rounds, `_owed_push`): the suites mark a round sent with it, no channel declared.
owed_mark_sent() {
  local key="${1:-}" f st
  _owed_key_ok "$key" || return 1
  key="$(owed_key "$key")"
  _owed_at || return 1; f="$_OWED_F"
  st="$(_owed_last "$key")" && [ -n "$st" ] || return 1
  case "$st" in "open	"*"	-") _owed_act "$f" - "$key" "$(_owed_round "$st")" "sent=$(owed_now)" ;; esac
}

# owed_send [<key prefix>] -> rc 0, always, and nothing on stdout or stderr. THE ONE SEND LOOP:
# every open item not yet sent (with a prefix, only its keys) is marked sent and then handed to
# notify_send, title and the line the run printed. Marked BEFORE the send, so a caller killed
# mid-send (the Stop's ten seconds) never sends one twice. A failed send is logged by notify_send,
# its mark is put back and the loop stops: that item and the ones after it stay unsent for the next
# caller, so a dead network costs one bounded attempt per turn, not one per item, and a working one
# sends each item at least once: curl's timeout can expire after ntfy accepted the message, and that
# send is retried like any failure. No channel declared: returns before reading the store, so
# nothing is marked and an item still open when a channel is declared later is sent then.
owed_send() { _owed_push "${1:-}" ""; }

# THE REPEAT. A hold costs more the longer it lasts, so a held ask is sent again at gaps that shrink and a priority
# that rises with its age. `notify-repeat:` in the project's config names the gaps, the last repeating, counted from
# the round's opening (default: sent at 0, 30, 45, 55, 65 minutes, then every ten); an unreadable one is not taken.
# A round is due unsent, or once the gap after the slot its last send fell in has passed since that send: both
# instants are the round's own `at=` and `sent=`, so a watcher that dies loses no place. Held OWED_HIGH_AFTER seconds
# a send goes at high priority, OWED_URGENT_AFTER urgent, saying how long it has held and what waits behind it.
OWED_REPEAT_DEFAULT="30m 15m 10m"
OWED_HIGH_AFTER=3600
OWED_URGENT_AFTER=7200

# owed_resend <asks> -> rc 0, always, nothing printed: owed_send's loop over the open rounds <asks> lists as waiting on
# the person and the repeat says are due. <asks> is the sitrep's ask lines, key TAB holds TAB title TAB raised TAB
# waits, so what a send says it holds is what the sitrep says.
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

# owed_unheard -> `notify: <OWED_UNHEARD>`, rc 0, when no channel is declared, worded silenced under BIONIC_NOTIFY=off;
# nothing, rc 1, when one is. Every printer
# of an ask that holds the run calls it beside the ask it prints, and the Step 0 card prints the text as its notify
# row, so the person's one way of learning that a send reaches nobody reads the same everywhere. A sender that cannot
# be loaded cannot say a channel is there, so the line prints.
OWED_UNHEARD='none — no channel is declared, so an ask reaches the person only in this chat'
owed_unheard() {
  declare -F notify_declared >/dev/null 2>&1 && notify_declared && return 1
  local w="$OWED_UNHEARD"
  [ "${BIONIC_NOTIFY:-}" != off ] || w="off — sends are silenced${w#*declared}"
  printf 'notify: %s\n' "$w"
}
