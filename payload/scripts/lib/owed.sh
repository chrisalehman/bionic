# payload/scripts/lib/owed.sh — what the person owes the run.
#
# [WALL: tests/notify.test.sh]
#
# Code that leaves the person a decision opens an ask, the verb recording the answer closes it, lib/notify.sh sends it.
#
# The store is the run's log (`<docs>/record/<run>/run.log`): each act on an ask is one `ask` event appended through
# lib/log.sh, so an ask closed in one session is closed for all. A session acting for no run keeps
# `.bionic/tmp/owed-<sid>.state`, never read as its run's. One line a round (lib/reader.sh `reader_ask_rounds`), in
# opening order; events after the first name `round=<n>`, and a `reply=` closes it. A key (`<kind>:<id>`) holds at
# most one open round, its last; closed rounds stay, as the run's clock.
#
# Nothing on stderr. Bash 3.2.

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

# owed_file -> the store's path; rc 1 with no session or root.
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
  local LC_ALL=C
  printf 'finding:%s' "${1//[!A-Za-z0-9._-]/:}"
}

# carry_owed_key <record>#<n> -> the key of a carry no person ruled, apart from the finding's own.
carry_owed_key() {
  local k; k="$(finding_owed_key "$1")"
  printf 'carry:%s' "${k#finding:}"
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
  case "${1:-}" in approve:D[0-9]*) ;; *) printf '%s\n' "${1:-}"; return 0 ;; esac
  _OWED_KEY="${1:-}" awk "$_READER_KEY_AWK"'BEGIN { print ask_key(ENVIRON["_OWED_KEY"]) }'
}

_owed_clean() {  # <value> -> the value with | TAB CR LF folded to a space
  printf '%s' "${1:-}" | tr '|\t\r\n' '    '
}

# owed_now -> now, ISO-UTC (BIONIC_NOW_EPOCH when a number).
owed_now() { epoch_iso "$(time_now)"; }

_owed_dir_ok() {
  local d="${1%/*}"
  [ -L "$d" ] && return 1
  [ -L "$1" ] && return 1
  return 0
}

# _owed_lines -> the one list of the store _owed_at set; rc 1 when it cannot be read. A link is not read.
_owed_lines() {
  if [ -f "$_OWED_P" ]; then
    [ ! -L "$_OWED_F" ] || return
    if declare -F _proof_ask >/dev/null 2>&1 && _proof_held_dir; then _proof_ask "$_OWED_P" reader_ask_rounds "$_OWED_P"; else reader_ask_rounds "$_OWED_P"; fi
    return
  fi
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

# _OWED_OPENED: the store and key of the ask OWED_PROMPT and OWED_ANSWERS hold; any act on an ask empties it.
# _OWED_NEW: `<store> <key>|` of each round this process opened.
_OWED_OPENED="" _OWED_NEW=""
# _owed_act <store> <ISO-UTC or -> <key> <round> <field>... -> one ask event appended; rc 1, nothing written, else.
_owed_act() {
  local f="$1" at="$2" key="$3" r="$4"
  shift 4; _OWED_OPENED=""
  _owed_dir_ok "$f" || return 1
  bionic_need log.sh log_append || return 1
  [ "$at" != - ] || at="$(owed_now)"
  [ "$r" -gt 1 ] 2>/dev/null && set -- "round=$r" "$@"
  RUN_LOG="$f" LOG_AT="$at" log_append ask "key=$key" "$@" >/dev/null 2>&1
}
_owed_round() { local r="${1#*	}"; printf '%s\n' "${r%%	*}"; }  # <_owed_last line> -> its round

# `answers=` holds an ask's replies, and its prompt ends on their sentence, so the shown is the recorded;
# `-` for an ask an event closes. An ask with none is older code's, never an error.
_OWED_REPLY_AWK='
function reply_line(s,   n, a, i, o) { n = split(s, a, ";"); if (!n || s == "-") return ""
  o = "\"" a[1] "\""; for (i = 2; i < n; i++) o = o ", \"" a[i] "\""; if (n > 1) o = o " or \"" a[n] "\""
  return "Reply " o "." }'

# Over reader_ask_rounds' lines: ask_open(k) -> 1 on k's round, OPEN its line while open; ask_held([t]) -> HELD[answer],
# the NR of the first round stating it, open now or at second t, HL[NR] its line.
_OWED_OPEN_AWK="$_READER_ASK_AWK"'
function ask_open(k) { if (ask_key(line_kv("key")) != ask_key(k)) return 0; OPEN = line_kv("state") == "open" ? $0 : ""; return 1 }
function ask_held(t,   v, n, w, i) { ask_open(line_kv("key"))
  if ((t == "" ? OPEN == "" : !(line_kv(OPEN == "" ? "opened" : "at") < t && (OPEN != "" || t <= line_kv("at")))) || (v = line_kv("answers")) == "" || v == "-") return 0
  HL[NR] = $0; n = split(v, w, ";"); for (i = 1; i <= n; i++) if (!(w[i] in HELD)) HELD[w[i]] = NR; return 1 }'

# owed_reply_line <answers> -> Reply "a", "b" or "c".; rc 1 for none.
owed_reply_line() {
  OWED_A="${1:-}" awk "$_OWED_REPLY_AWK"'BEGIN { s = reply_line(ENVIRON["OWED_A"]); if (s == "") exit 1; print s }'
}

# owed_numbers [<plan> <root>] -> `<n> TAB <key>` per number a decision, an ask's prompt or the design (key `design`) holds; 1 unread.
owed_numbers() {
  local doc=""
  _owed_store_for "${1:-}" "${2:-}" && [ ! -L "$_OWED_F" ] && bionic_need reader.sh reader_kinds || return 1
  reader_kinds "$_OWED_F" ask,decision "$_READER_KEY_AWK"'
    { p = line_kv("prompt"); k = line_kv("d"); k = k != "" ? "decide:" k : ask_key(line_kv("key"))
      if (k ~ /^decide:D[0-9]+$/) print substr(k, 9) "\t" k
      else if (p ~ /^D[0-9]+ / && index(p, " · ") == index(p, " ")) print substr(p, 2) + 0 "\t" k }' || return 1
  [ -z "$_OWED_P" ] || ! bionic_need plan.sh plan_step_document || doc="$(plan_step_document "$_OWED_P" 2)"
  [ -z "$doc" ] || awk '{ while (match($0, /(\(|\*\*)D[0-9]+(;| )/)) { s = substr($0, RSTART, RLENGTH); $0 = substr($0, RSTART + RLENGTH); gsub(/[^0-9]/, "", s); print s "\tdesign" } }' "$doc"
}
# decision_next [<plan> <root>] -> D<n>, one past the highest, so the numbers run in order.
decision_next() {
  local l
  l="$(owed_numbers "$@")" || return 1
  awk '$1 + 0 > m { m = $1 + 0 } END { print "D" m + 1 }' <<< "$l"
}

# owed_open [--answers <a>[;<b>…]|-] [--proposes] <key> <title> <question> [<plan sum>] -> rc 0; OWED_ANSWERS,
# OWED_PROMPT the open round's.
# An open key is left, so a card drawn twice is one ask; at another `plan_sum=` it closes as the new round opens. An
# answer another open ask holds is stated `D3: 1`, else by the whole key.
# An approval of a step, the plan's change or the release opens on `decision_next`'s number, kept while it is open.
# --proposes: the prompt offers yes for the first answer; never for the release, a standing approval or a waiver.
owed_open() {
  local key title reply f st r s=- ans="" given="" yes="" out pa pp ps na nr sup="" at=- num=""
  OWED_ANSWERS=""; OWED_PROMPT=""; _OWED_OPENED=""
  if [ "${1:-}" = --answers ]; then given=1; ans="${2:-}"; shift 2 || return 1; fi
  if [ "${1:-}" = --proposes ]; then yes=yes; shift; fi
  key="${1:-}"
  _owed_key_ok "$key" || return 1
  key="$(owed_key "$key")"
  case "$key" in approve:release|approve:standing.*|waive:*) yes="" ;; esac
  case "$key" in approve:step[0-3]|approve:step[12].amend|approve:amend|approve:release) num=next ;; esac
  case "$yes:$ans" in yes:|yes:-) yes="" ;; yes:*'<n>'*) case ";$ans;" in *';1;'*) ;; *) yes="yes;1" ;; esac ;; esac
  title="$(_owed_clean "${2:-}")"
  reply="$(_owed_clean "${3:-}")"
  _owed_at || return 1; f="$_OWED_F"
  _owed_dir_ok "$f" || return 1
  _owed_covered "$key" && return 0
  # An approval's opener asks nothing answered no.
  case "$1" in approve:D*) ! owed_refused "$_OWED_P" | /usr/bin/grep -x "${1#*:}" >/dev/null || return 0 ;; esac
  out="$(_owed_lines)" || return 1
  # US-separated: the key's last round, its answers, prompt and sum, this ask's answers cleaned, their sentence
  out="$(printf '%s\n' "$out" | OWED_K="$key" OWED_A="$ans" OWED_Y="$yes" OWED_S="${ans//[!<]/}" OWED_N="${key#*:}" awk -F'|' "$_READER_AWK$_OWED_OPEN_AWK$_OWED_REPLY_AWK"'
    ask_open(ENVIRON["OWED_K"]) { L = line_kv("state") "\t" line_kv("round") "\t" line_kv("sent"); A = line_kv("answers"); P = line_kv("prompt"); S = OPEN; next }
    { ask_held() }
    END { s = ENVIRON["OWED_A"]; o = s
      if (s != "-") { n = split(s, w, ";"); m = split(ENVIRON["OWED_Y"], Y, ";"); for (i = 1; i <= m; i++) { w[n + i] = Y[i]; YI[n + i] = 1 }; o = ""
        for (i = 1; i <= n + m; i++) { b = w[i]; gsub(/[|\t\r\n ]+/, " ", b); sub(/^ /, "", b); sub(/ $/, "", b)
          if (!(i in YI) && (tolower(b) == "yes" || (ENVIRON["OWED_S"] != "" && b == "1"))) continue
          if (b == "" || (b in D)) continue; D[b] = 1; a = b
          if (a in HELD) a = ENVIRON["OWED_N"] ": " b
          if (a in HELD) a = ENVIRON["OWED_K"] ": " b
          if (a != b && (a in D)) continue; D[a] = 1
          o = o (o != "" ? ";" : "") a } }
      $0 = S; printf "%s\037%s\037%s\037%s\037%s\037%s\n", L, A, P, line_kv("plan_sum"), o, reply_line(o) }')" || return 1
  IFS=$'\037' read -r st pa pp ps na nr <<< "$out"
  case "$num:$pp" in next:D[1-9]*' · '*) num="${pp%% *}" ;; esac
  case "$st" in
    open*)
      if [ "$num" != next ] && { [ -z "${4:-}" ] || [ "$ps" = "$4" ]; }; then OWED_ANSWERS="$pa"; OWED_PROMPT="$pp"; _OWED_OPENED="$f $key"; return 0; fi
      sup="$(_owed_round "$st")"; r=$((sup + 1)); at="$(owed_now)" ;;
    *) r=$(( ${st:+$(_owed_round "$st")} + 1 )) ;;
  esac
  [ -z "$given" ] || { [ -n "$na" ] || return 1; OWED_ANSWERS="$na"; [ -z "$nr" ] || reply="${reply:+$reply }$nr"; }
  [ "$num" != next ] || num="$(decision_next "$_OWED_P" "$_OWED_R")" || return 1
  reply="${num:+$num · }$reply"
  OWED_PROMPT="$reply"
  set -- "$f" "$at" "$key" "$r" "sent=$s" "title=$title" "prompt=$reply" ${4:+"plan_sum=$4"} ${given:+"answers=$OWED_ANSWERS"}
  _OWED_NEW="$_OWED_NEW$f $key|"
  [ -n "$sup" ] || { _owed_act "$@" && _OWED_OPENED="$f $key"; return; }
  bionic_need log.sh log_append && out="$(_log_put() { printf '%s\n' "$2" >&3; }
    { _owed_act "$1" "$2" "$3" "$sup" "reply=drawn again" && _owed_act "$@"; } 3>&1)" && _log_put "$f" "$out"
}

# owed_question <key> [<plan> <root>] -> the open round's question and reply whole, or the work a waiver waits on; rc 1 if
# none. The ask `owed_open` just left is said unread, spelt as the log keeps it.
owed_question() {
  local key l row q a r
  _owed_key_ok "${1:-}" || return 1
  key="$(owed_key "${1:-}")"
  if [ -n "$_OWED_OPENED" ] && _owed_store_for "${2:-}" "${3:-}" && [ "$_OWED_OPENED" = "$_OWED_F $key" ]; then
    row="${OWED_PROMPT//[${_LOG_CTL:- }]/ }"$'\037'"$OWED_ANSWERS"
  else
    l="$(owed_lines "${2:-}" "${3:-}")" || return 1
    row="$(printf '%s\n' "$l" | awk -F'|' -v key="$key" "$_READER_AWK$_OWED_OPEN_AWK"'
      { ask_open(key) } END { if (OPEN == "") exit 1; $0 = OPEN; printf "%s\037%s\n", line_kv("prompt"), line_kv("answers") }')" || return 1
  fi
  IFS=$'\037' read -r q a <<< "$row"
  if r="$(owed_reply_line "$a")"; then
    case "$q" in *"$r") ;; *) q="${q:+$q }$r" ;; esac
  else
    q="${q:+$q }Close it: $(owed_closer "$key" "${2:-}")."
  fi
  case "$key" in waive:*) if r="$(owed_review_said "${key#waive:}" "${2:-}" "${3:-}")"; then printf 'Not asked of the person (%s): %s\n' "$key" "$r"; return 0; fi ;; esac
  printf 'Asked the person (%s): %s\n' "$key" "$q"
}

# owed_said <key> [<plan> <root>] -> owed_question, but a round another process opened, asked already, is its key alone.
owed_said() {
  local s k
  s="$(owed_question "$@")" || return 1
  k="${s#Asked the person (}"; k="${k%%)*}"
  _owed_store_for "${2:-}" "${3:-}"
  case "$s|$_OWED_NEW" in
    *"|$_OWED_F $k|"*) ;;
    Asked*) s="Still open ($k): session-poker.sh decisions open shows it whole." ;;
  esac
  printf '%s\n' "$s"
}

# owed_answers_of <key> [<plan> <root>] -> the open round's answers, one a line; rc 1 none, rc 2 `-`.
owed_answers_of() {
  local key l
  key="$(owed_key "${1:-}")"
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | awk -F'|' -v key="$key" "$_READER_AWK$_OWED_OPEN_AWK"'
    { ask_open(key) } END { $0 = OPEN; a = line_kv("answers"); if (a == "") exit 1; if (a == "-") exit 2; n = split(a, w, ";"); for (i = 1; i <= n; i++) print w[i] }'
}

# owed_drawn <key> [<plan> <root>] -> the open round's `plan_sum=`, or nothing.
owed_drawn() {
  local l
  l="$(owed_lines "${2:-}" "${3:-}")" || return 1
  printf '%s\n' "$l" | awk -F'|' -v k="$1" "$_READER_AWK$_OWED_OPEN_AWK"'{ ask_open(k) } END { $0 = OPEN; print line_kv("plan_sum") }'
}

# The approved plan text is the seal file's `.approved`, or `.approving` before approval, walled to shell writes.
# owed_approved <plan> -> its path; 1 none stands, 2 none kept.
owed_approved() {
  local a s=""
  bionic_need seal.sh _seal_place && _seal_place "${1:-}" && a="${_SEAL_FILE%.seal}.approved" \
    && bionic_need proof.sh _proof_index && _proof_index "$1" || return 1
  ! _proof_index_find P || s="$_PROOF_HIT"
  [ -z "$s" ] || [ "$(cksum 2>/dev/null < "$a")" = "$s" ] || { a="${a%ed}ing"; [ "$(cksum 2>/dev/null < "$a")" = "$s" ] || return 2; }
  [ -f "$a" ] || return 1
  printf '%s\n' "$a"
}

# owed_approved_keep <plan> [<cksum> [approving]] -> 0 when the plan's bytes, of <cksum> if named, are kept by one mv.
owed_approved_keep() {
  _owed_keep "${1:-}" "${1:-}" "${2:-}" "${3:-approved}" && { [ -n "${3:-}" ] || rm -f "${_SEAL_FILE%.seal}.approving"; return 0; }
}
_owed_keep() {  # <plan> <file> <its cksum, or nothing> <the kept name's end>
  local tmp
  [ -f "$2" ] && bionic_need seal.sh _seal_place && _seal_place "$1" && mkdir -p "$_SEAL_HOME" 2>/dev/null \
    && bionic_new "$_SEAL_HOME/.new" || return 1
  tmp="$BIONIC_NEW"
  cp "$2" "$tmp" 2>/dev/null && { [ -z "$3" ] || [ "$(cksum < "$tmp")" = "$3" ]; } \
    && mv -f "$tmp" "${_SEAL_FILE%.seal}.$4" 2>/dev/null && return 0
  rm -f "$tmp"; return 1
}

# A document's approved text is kept beside the plan's, named by its sum: the standing approval's `doc=` says which is
# read, so one kept for an approval never written is not.
owed_document_keep() { _owed_keep "$1" "$2" "$3" "approved.${3// /-}"; }  # <plan> <document> <its cksum>
# owed_document_changed <plan> <step> -> 0 when that step's own document changed since its approval: PLAN_STEP_DOC it,
# OWED_DOC_KEPT its approved text, empty when none is kept.
owed_document_changed() {
  OWED_DOC_KEPT=""
  bionic_need plan.sh plan_step_changed && plan_step_changed "$1" "$2" && [ "$PLAN_STEP_DOC" != "$1" ] || return 1
  bionic_need seal.sh _seal_place && _seal_place "$1" || return 0
  OWED_DOC_KEPT="${_SEAL_FILE%.seal}.approved.${PLAN_STEP_WAS// /-}"
  [ "$(cksum 2>/dev/null < "$OWED_DOC_KEPT")" = "$PLAN_STEP_WAS" ] || OWED_DOC_KEPT=""
}

# owed_plan_rows <plan> -> `<id> TAB added|changed|dropped` per `## Tasks` row unlike the approved text's of its id:
# the plan's in its order, then the dropped in the approved order; rc 1 until the plan's approval stands.
owed_plan_rows() {
  local a
  a="$(owed_approved "${1:-}")" && bionic_need plan-read.sh plan_read_rows && bionic_need proof.sh proof_approved \
    && proof_approved "$1" step3 || return 1
  { plan_read_rows "$a" Tasks 2>/dev/null; printf '\034\n'; plan_read_rows "$1" Tasks 2>/dev/null; } | awk -F'\t' '
    $0 == "\034" { now = 1; next }
    { id = ""; for (i = 1; i <= NF; i++) if (index($i, "id=") == 1) id = substr($i, 4) }
    id == "" { next }
    !now { if (!(id in A)) o[++n] = id; A[id] = $0; next }
    { seen[id] = 1; if (!(id in A)) print id "\tadded"; else if (A[id] != $0) print id "\tchanged" }
    END { for (i = 1; i <= n; i++) if (!(o[i] in seen)) print o[i] "\tdropped" }'
}

# owed_close <key> <by> [<at ISO-UTC>] [<message>] -> rc 0; the open round closed at <at>, else now. A key not open is
# left. A message, `<id> <words typed>` or an id, is kept as `message=` and `typed=`.
owed_close() {
  local key="${1:-}" by at f st msg="${4:-}" typed=""
  msg="${msg%% *}"
  _owed_key_ok "$key" || return 1
  case "$msg" in *[!A-Za-z0-9-]*) return 1 ;; esac
  key="$(owed_key "$key")"
  by="$(_owed_clean "${2:-}")"
  at="${3:-}"
  case "$at" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) ;; *) at="$(owed_now)" ;; esac
  _owed_at || return 1; f="$_OWED_F"
  st="$(_owed_last "$key")" || return 1
  case "$st" in open*) ;; *) return 0 ;; esac
  [ "$msg" = "${4:-}" ] || ! bionic_need fields.sh line_field_clean || typed="$(line_field_clean "${4#* }")"
  _owed_act "$f" "$at" "$key" "$(_owed_round "$st")" "reply=${by:--}" ${msg:+"message=$msg"} ${typed:+"typed=$typed"}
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
# An ask event as a round: a caller defines `round(key, round, open|closed, opened, closed)`.
_OWED_ROUND_AWK='
  { k = line_kv("key"); r = line_kv("round") }
  k == "" || k !~ ENVIRON["OWED_P"] { next }
  line_kv("state") == "open" { round(k, r, "open", line_kv("at"), "-"); next }
  { o = line_kv("opened"); round(k, r, "closed", (o == "" ? "-" : o), line_kv("at")) }'

# owed_stops <plan> [kinds] -> `<n> TAB <minutes>[ TAB <kind> <n>, …]`: the person's asks since step 3
_OWED_EP_AWK='function ep(x) { if (x == "" || x == "-") return -1; if (length(x) == 17) x = substr(x, 1, 16) ":00Z"; return iso2epoch(x) }'
owed_stops() {
  local l
  bionic_need reader.sh reader_kept_read && l="$(reader_kept_read "$1" state -v by="${2:-}" '$1 == "run" { a = line_kv("step3") }
    $1 == "asked" && line_kv("kind") ~ /^(approve|decide|ruling|waive|gate|hold)$/ && (m = line_kv("n_after")) { n += m; t += line_kv("secs_after"); u += line_kv("untimed"); k = k ", " line_kv("kind") " " m }
    END { if (a != "") printf "%d\t%s%s\n", n, u ? "unverified" : sprintf("%d", t / 60 + 0.5), (by == "" ? "" : "\t" substr(k, 3)) }')" && [ -n "$l" ] && printf '%s\n' "$l"
}

# owed_approved_ready [<key>] -> the first approval's epoch (default step3) over the facts made ready.
owed_approved_ready() {
  _proof_facts_awk -F'|' -v k="${1:-step3}" "$_TIME_ISO_AWK$_READER_AWK$_OWED_EP_AWK"'
    ev() == "approval" && line_kv("key") == k { e = ep(line_kv("first") != "" ? line_kv("first") : line_kv("at")) }
    END { if (e != "" && e >= 0) print e }'
}


# owed_approval_answers <name> -> an approval ask's answers; a size room's holds a number.
owed_approval_answers() { case "${1:-}" in size-room) printf 'size-room <n>' ;; *) printf approved ;; esac; }

# The one way over a bad result, said by every verb that will not take it.
OWED_OVER="decisions put next '<what is decided>' … --grants <k>=release-over"
# Each kind's closing command: `<key globs>|<command>`, the first row a key matches.
OWED_CLOSERS="approve:release|release <version>
approve:amend|approve plan
approve:step1.amend|approve step1
approve:step2.amend|approve step2
approve:*|approve <id>
row:*|approve <id> or waive <id> --why '<why>'
waive:AC-*|waive <id> --why '<why>'
waive:*|$OWED_OVER
finding:* carry:*|finding-move <record>#<n> <fix|defer> --why '<why>' --starter person
decide:goal:*|asks close <key> --why '<reason>'
decide:*|decisions rule <id> --option <k>
budget:passes|approve raise passes --to <n> --adds <minutes>
budget:*|approve raise overrun-<id> --to <n> --adds <minutes>
gate:* ruling:* watch:* hold:* delivered:* pr*:*|asks close <key> --why '<reason>'"
OWED_CLOSER_ANY="asks close <key> --why '<reason>'"

# owed_closer <key> [<plan>] -> its command, a refuted criterion's the ruling that ends it; rc 1 and the generic one when no row names the kind.
owed_closer() {
  local k="${1:-}" g c rc=0 p gs hit="" pk='<key>' pi='<id>'
  case "$k" in waive:AC-*|row:AC-*)
    p="${2:-}"; [ -n "$p" ] || { _owed_at && p="$_OWED_P"; }
    if [ -f "$p" ] && bionic_need proof.sh refuted_ref && p="$(refuted_ref "$p" "${k#*:}")"; then printf "finding-move %s defer --why '<why>' --starter person\n" "$p"; return 0; fi ;;
  esac
  while IFS='|' read -r g c; do
    read -ra gs <<< "$g"
    for p in "${gs[@]}"; do case "$k" in $p) hit=1 ;; esac; done
    [ -z "$hit" ] || break
  done <<< "$OWED_CLOSERS"
  [ -n "$hit" ] || { c="$OWED_CLOSER_ANY"; rc=1; }
  c="${c//"$pk"/$k}"
  printf '%s\n' "${c//"$pi"/${k#*:}}"
  return "$rc"
}

owed_closer_kinds() {
  awk -F'|' '{ n = split($1, g, " "); for (i = 1; i <= n; i++) { k = g[i]; sub(/:.*/, "", k); if (!(k in s)) { s[k] = 1; print k } } }' <<< "$OWED_CLOSERS"
}

owed_never_covered() {
  local l
  # An early yes names no option, and a decision is answered on one.
  case "$1" in approve:D[1-9]*) case "${1#approve:D}" in *[!0-9]*) ;; *) echo "a decision, which is answered on an option"; return 0 ;; esac ;; esac
  bionic_need acts.sh acts_never_covered && l="$(acts_never_covered 2>/dev/null)" && [ -n "$l" ] \
    || { echo "the table of acts, unread"; return 0; }
  _owed_words "$l" "$1"
}
_owed_words() {
  local a g e
  while IFS='|' read -r a g; do
    read -ra g <<< "$g"
    for e in "${g[@]}"; do
      case "$2" in $e) echo "$a"; return ;; esac
    done
  done <<< "$1"
  return 1
}

# owed_waiting <plan> -> `<name> TAB <row> TAB <sum>` per approval a Tasks row waits on, the sum of its planned cells.
owed_waiting() (
  set -o pipefail
  bionic_need plan-read.sh plan_read_waits || exit 2
  { plan_read_rows "${1:-}" Tasks && printf '\034\n' && plan_read_waits "$1"; } 2>/dev/null | awk -F'\t' '
    $0 == "\034" { w = 1; next }
    !w { id = ""; s = ""
      for (i = 1; i <= NF; i++) { e = index($i, "="); k = substr($i, 1, e - 1)
        if (k == "id") id = substr($i, e + 1); else if (k ~ /^(step|kind|task|deps|files)$/) s = s "\037" $i }
      if (id != "") T[id] = s; next }
    $2 == "wait" && ($1 in T) && $3 ~ /^approval:[A-Za-z0-9][A-Za-z0-9._-]*$/ { print substr($3, 10) "\t" $1 "\t" T[$1] }' \
  | while IFS=$'\t' read -r name id text; do
      s="$(printf '%s' "$text" | cksum)" || exit 2
      printf '%s\t%s\t%s\n' "$name" "$id" "${s// /.}"
    done
)

owed_standing() {
  bionic_need reader.sh reader_kept_read || return 2
  reader_kept_read "$1" state '$1 == "rule" && line_kv("scope") != "" { u = line_kv("used"); gsub(",", " ", u)
      print line_kv("key") "\t" line_kv("scope") "\t" line_kv("at") "\t" line_kv("said") "\t" u "\t" line_kv("covers") "\t" line_kv("by") }'
}

# _owed_covered <key> -> 0 when an early yes lists <key> with each row now waiting on it, at its sum.
_owed_covered() {
  local n g a w u c st k="${1#approve:}" now="" e
  case "$1" in approve:standing.*|approve:*[!A-Za-z0-9._-]*) return 1 ;; approve:?*) ;; *) return 1 ;; esac
  [ -f "$_OWED_P" ] && ! owed_never_covered "$1" >/dev/null && bionic_need log.sh log_append || return 1
  while IFS=$'\037' read -r n g a w u c _; do
    case "$g|,$c" in approval:*",$k:"*) ;; *) continue ;; esac
    [ -n "$now" ] || now="$(owed_waiting "$_OWED_P" | awk -F'\t' -v k="$k" '$1 == k { print $1 ":" $2 ":" $3 }')" || return 1
    [ -n "$now" ] || return 1
    for e in $now; do case ",$c," in *",$e,"*) ;; *) continue 2 ;; esac; done
    case " $u" in *" $k@"*) ;; *) RUN_LOG="$_OWED_F" log_append approval "key=$k" "by=$n" ${w:+"said=$w"} >/dev/null 2>&1 || return 1 ;; esac
    st="$(_owed_last "$1")" && case "$st" in open*) _owed_act "$_OWED_F" - "$1" "$(_owed_round "$st")" "reply=$n" ;; esac
    return 0
  done <<< "$(owed_standing "$_OWED_P" | tr '\t' '\037')"
  return 1
}

# owed_standing_asked <n> <plan> <root> -> the fields its open ask gives the approval; 1 none.
owed_standing_asked() {
  owed_lines "$2" "$3" | awk -F'|' -v key="approve:standing.$1" "$_READER_AWK"'
    line_kv("key") == key { st = line_kv("state"); t = line_kv("title") }
    END { n = split(t, w, " "); if (st != "open") exit 1
      if (w[1] == "lift" && n > 2) print "lifted=1"; else if (w[1] == "give" && n == 4) print "scope=" w[3] " covers=" w[4]; else exit 1 }'
}

# owed_permit <standing.n> <plan> -> `<scope> TAB <act> TAB <words>` of the permission standing under it; 1 none.
owed_permit() {
  case "${1#standing.}" in "$1"|''|0*|*[!0-9]*) return 1 ;; esac
  owed_standing "$2" | awk -F'\t' -v k="$1" '$1 == k && $2 ~ /^act / { print $2 "\t" $6 "\t" $4; f = 1 } END { exit !f }'
}

# owed_list_plan <plan> <root> -> owed_list's lines for that run, never the caller's session; rc 1 with neither.
owed_list_plan() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _owed_run "$2" "$1" || return 0
  _owed_list
}

# An answer (`no` to a waiver, `carry` to a finding) never closes its ask, which closes at the event it names.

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

# ask_waits_on <key> [<plan> <root>] -> `user`, `event <what>` or `settled <event>`: a carry waits on the release,
# a delivery on the close-out, a held merge on its waivers' events, a waiver on its review's re-run or on
# `owed_review_act`, a finding answered carry on its event; anything else on the user, unless `_owed_settled` answers.
ask_waits_on() {
  local key="${1:-}" ans word ev plan="${2:-}"
  # Asked of every key a run has raised, so no process is started for one `owed_key` leaves alone.
  case "$key" in approve:D[0-9]*) key="$(owed_key "$key")" ;; esac
  case "$key" in
    carry:*) printf 'event release approval\n'; return 0 ;;
    delivered:*) printf 'event close-out\n'; return 0 ;;
    decide:D[0-9]*|approve:?*|budget:?*|finding:?*)
      [ -n "$plan" ] || { _owed_at && plan="$_OWED_P"; }
      _owed_settled "$key" "$plan" "${3:-}" && return 0 ;;
  esac
  case "$key" in
    hold:merge) _owed_hold_waits "${2:-}" "${3:-}"; return 0 ;;
    waive:*|finding:*) : ;;
    *) printf 'user\n'; return 0 ;;
  esac
  ans="$(owed_answer_of "$key" "${2:-}" "${3:-}")"
  word="${ans%%	*}"; ev="${ans##*	}"; [ "$ev" != - ] || ev=""
  case "$key|$word" in
    waive:*\|no) printf 'event %s\n' "${ev:-review ${key#waive:} re-run}" ;;
    finding:*\|carry) printf 'event %s\n' "${ev:-release approval}" ;;
    waive:*) if ans="$(owed_review_act "${key#waive:}" "$plan" "${3:-}")"; then printf 'event %s\n' "${ans%%	*}"; else printf 'user\n'; fi ;;
    *) printf 'user\n' ;;
  esac
  return 0
}

# _owed_settled <key> <plan> [<root>] -> `settled <event>` when the run's log settles the ask; rc 1 otherwise.
_owed_settled() {
  local key="$1" plan="$2" ids="" e="" r f s
  [ -f "$plan" ] || return 1
  case "$key" in
    decide:*)
      if [ "${OWED_DECISIONS_OF:-}" = "$plan" ]; then r="${OWED_DECISIONS:-}"; else r="$(owed_decisions "$plan")"; fi
      while IFS=$'\t' read -r f _ s; do
        [ "$f" = "${key#decide:}" ] && [ -n "$f" ] && { [ "$s" = open ] || e="$s $f"; break; }
      done <<< "$r" ;;
    approve:*)
      bionic_need proof.sh proof_approved || return 1
      if proof_approved "$plan" "${key#approve:}"; then
        # An approval logged before the round opened answered an earlier question, so it does not settle this one.
        r="$(reader_log "$plan")" && reader_kinds "$r" ask,approval -v k="$key" '
          line_kv("ev") == "approval" { if (("approve:" line_kv("key")) == k) a = 1; next }
          line_kv("key") == k && !((r = line_kv("round")) in s) { s[r]; a = 0 }
          END { exit !a }' && e="approved ${key#approve:}"
      else ids="$(owed_waiting "$plan" 2>/dev/null | awk -F'\t' -v k="${key#approve:}" '$1 == k { print $2 }')"; fi ;;
    budget:passes)
      bionic_need units.sh units_loop_stop || return 1
      for f in $PROOF_QUESTIONS; do ! units_loop_stop "$plan" "$f" || [ -n "$UNITS_LOOP_WAIVED" ] || return 1; done
      e="no question is past its passes" ;;
    budget:*) ids="$(owed_budget_row "$key" "$plan" "${3:-}")" ;;
    finding:*)
      # A deferral's ask stays, answered carry, until the release approval.
      while IFS=$'\t' read -r f _ s; do
        [ -n "$f" ] && [ "$s" != "moved to defer" ] && [ "$(finding_owed_key "$f")" = "$key" ] && { e="$s"; break; }
      done <<< "$(owed_findings_settled "$plan" "${3:-}" 2>/dev/null)" ;;
  esac
  [ -z "$ids" ] || { bionic_need units.sh units_rows && e="$(units_rows "$plan" 2>/dev/null | awk -F'\t' -v ids=" ${ids//$'\n'/ } " '
    index(ids, " " $1 " ") { n++; if ($10 != "landed" && $10 != "dropped") left = 1; o = o (o == "" ? "" : ", ") $10 " " $1 }
    END { if (n && !left) print o }')"; }
  [ -n "$e" ] || return 1
  printf 'settled %s\n' "$e"
}

# owed_findings_settled <plan> [<root>] -> `<record>#<n> TAB <its fix row|-> TAB <event>` per event settling a finding's
# question; 2 unread. `task-add <row>`: a fix task not dropped; `moved to <fix|defer|fixed>`, one to fix still wanting its
# task, and one its cause has changed under settling none; `waived <criteria>`: all it refutes; `review waived, <question>`:
# its record's question (`proof_waived`). A call to fix newer than either waiver outlives it. A fix landed green settles nothing while the newest reading holds the finding.
owed_findings_settled() {
  local k="" c
  bionic_need units.sh units_born_findings && bionic_need proof.sh proof_refutes || return 2
  # Kept once a held command, by the plan's sum too: its rows are read.
  ! _proof_derive_ready "$1" || ! c="$(cksum < "$1" 2>/dev/null)" || k="$1"$'\035'"${2:-}"$'\035'"plan=$c"
  _proof_derive owed_findings_settled "$k" _owed_findings_settled_made "$@"
}
_owed_findings_settled_made() {
  local born crit revs fixed="" stood="" held=""
  _proof_findings_load "$1" "${2:-}" && born="$(units_born_findings "$1")" && crit="$(proof_findings_waived "$1" "${2:-}")" \
    && revs="$(proof_waived "$1")" || return 2
  case "$born$_PROOF_FINDINGS" in *$'\tlanded\t'*|*"|mto=fixed"*) fixed="$(proof_fixed "$1" "${2:-}")" || return 2 ;; esac
  case $'\n'"$_PROOF_FINDINGS" in *"|mof="[!'|']*|*$'\n'"asked|"*) held=1 ;; esac
  [ -z "$revs$fixed$held" ] || stood="$(proof_findings_standing "$1" "${2:-}")" || return 2
  [ -n "$born$_PROOF_FINDINGS$crit$stood" ] || return 0
  printf '%s\n\034\n' "$stood" "$fixed" "$born" "$_PROOF_FINDINGS" "$revs" "$crit" | awk "$(proof_bind_awk)"'
    $0 == "\034" { if (++part == 5) for (i = 1; i <= n; i++) { r = id[i]; sub(/#[0-9]+$/, "", r)
        if (of[r] != "" && !(to[id[i]] == "fix" && mt[id[i]] >= wt[r])) print id[i] "\t-\treview waived, " of[r] }; next }
    !part { if (NF) { id[++n] = $1; st[$1] = $4; owes[$1] = $4 ~ /^(fix|unweighed|asked)$/ }; next }
    { split($0, b, "\t") }
    part == 1 { failed[b[1], b[2]] = owes[b[1]]; next }
    part == 2 { if (b[3] != "" && b[2] != "dropped" && !failed[b[3], b[1]]) print b[3] "\t" b[1] "\ttask-add " b[1]; next }
    part == 3 { if ((m = proof_move_of($0)) == "" || st[proof_bound($0)] ~ /^(unweighed|asked)$/) next
      f = proof_bound($0); to[f] = m; mt[f] = proof_fkv($0, "mat"); r = proof_move_row($0); if (!failed[f, r]) print f "\t" (r == "" ? "-" : r) "\tmoved to " m; next }
    part == 4 { of[b[2]] = b[1]; wt[b[2]] = b[3]; next }
    NF { print b[1] "\t-\twaived " b[2] }'
}

owed_findings_said() {
  local st by
  bionic_need proof.sh _proof_index && st="$(proof_findings_standing "$1" "${2:-}")" || return 2
  [ -n "$st" ] || return 0
  _proof_index "$1" || return 2
  _proof_index_find W || _proof_index_find V || { printf '%s\n' "$st"; return 0; }
  by="$(owed_findings_settled "$1" "${2:-}")" || return 2
  printf '%s\n\034\n%s\n' "$by" "$st" | awk -F'\t' '
    $0 == "\034" { said = 1; next }
    !said { if ($2 != "-") row[$1]; last[$1] = $3; next }
    { split($0, f, " ") }
    !(f[1] in row) && last[f[1]] ~ /^(review )?waived/ { sub(/ (fix|unweighed|asked) "/, " waived \"") }
    1'
}

owed_budget_row() {  # <key> [<plan> <root>] -> its open round's row
  owed_lines "${2:-}" "${3:-}" | awk -F'|' -v k="$1" "$_READER_AWK"'
    line_kv("key") == k { t = line_kv("state") == "open" ? line_kv("title") : "" } END { if (sub(/^budget: [a-z]+ of /, "", t)) print t }'
}

# owed_settle [<plan> <root>] -> rc 0, silent: each open ask answered settled is closed, its event as `by=`.
owed_settle() {
  local k w st
  _owed_store_for "${1:-}" "${2:-}" || return 0
  for k in $(_owed_list | cut -f1); do
    w="$(ask_waits_on "$k" "${1:-}" "${2:-}")" && [ "${w#settled }" != "$w" ] && st="$(_owed_last "$k")" || continue
    _owed_act "$_OWED_F" - "$k" "$(_owed_round "$st")" "reply=$(_owed_clean "${w#settled }")"
  done
  return 0
}

# A put opens a round and the next ruling of its number closes it; a ruling with no put open is a round of its own.
# A decision is open while its last put has no ruling after it, withdrawn when its last ruling is. Over `D<n> TAB
# <verb>` per entry, in order -> `D<n> TAB <rounds> TAB <ruled|withdrawn|open>` per decision, by first entry; then the
# rows its newest put holds, a put's ninth field, past those `decisions_list` prints.
OWED_ROUNDS_AWK='
  { d = $1; if (!(d in r)) { o[++n] = d; r[d] = 0 } }
  $2 == "put" { r[d]++; st[d] = "open"; h[d] = $9; next }
  { if (st[d] != "open") r[d]++; st[d] = ($2 == "withdrawn") ? "withdrawn" : "ruled" }
  END { for (i = 1; i <= n; i++) printf "%s\t%d\t%s%s\n", o[i], r[o[i]], st[o[i]], (h[o[i]] == "" ? "" : "\t" h[o[i]]) }'
owed_decisions() {  # <plan> -> its run's decisions' rounds, by whose answer each still waits
  bionic_need reader.sh reader_filter && reader_filter "$1" decision lists '$1 == "decision" { print line_kv("d") "\t" line_kv("verb") }' 2>/dev/null \
    | awk -F'\t' "$OWED_ROUNDS_AWK" | owed_unanswered "$1"
}
# Closed by the person with no approval, by a no or by rejecting the question: none is owed or asked, and the put's rows
# stay held.
_OWED_REFUSED=" no withdrawn "
owed_refused() {  # <plan> [words] -> D<n> each, with `words` a tab, what was said, a tab, the way on
  bionic_need reader.sh reader_filter && reader_filter "$1" decision lists -v R="$_OWED_REFUSED" -v W="${2:-}" '$1 == "decision" { v = line_kv("verb"); if (v == "ruled") v = line_kv("said")
      n[line_kv("d")] = (line_kv("by") != "orchestrator" && index(R, " " v " ")) ? v : "" }
      END { for (d in n) if (n[d] != "") print d (W == "" ? "" : n[d] == "no" ? "\tanswered no\tdrop the row, or put " d " again with new evidence" : "\trejected as framed\tput " d " again in new words") }' 2>/dev/null </dev/null
}
# owed_unanswered <plan> -> stdin's rounds, a decision reading open while an open row waits on its approval and none
# stands: the approval is the person's, so a ruling that did not write it, the orchestrator's own, leaves theirs owed.
owed_unanswered() {
  local d w=" "
  if /usr/bin/grep -q 'approval:D[0-9]' "${1:-}" 2>/dev/null && bionic_need units.sh units_approval_names && bionic_need proof.sh proof_approved; then
    for d in $(units_approval_names "$1" 2>/dev/null); do
      case "$d" in D[1-9]*) proof_approved "$1" "$d" || w="$w$d " ;; esac
    done
  fi
  [ "$w" = " " ] || for d in $(owed_refused "$1"); do w="${w/ $d / }"; done
  [ "$w" != " " ] || { while IFS= read -r d; do printf '%s\n' "$d"; done; return 0; }
  awk -F'\t' -v OFS='\t' -v w="$w" 'index(w, " " $1 " ") { $3 = "open" } { print }'
}

# decision_over <plan> <D<n>> <option> -> `<version> TAB <sum> TAB <its reason>`, then `<ground> <words>` a line, when that
# option of the newest put releases over bad results; `call TAB <record>#<n> TAB <fix|defer> TAB <its reason>` per cause it
# calls; 1 neither.
decision_over() {
  bionic_need reader.sh reader_filter && reader_filter "$1" decision lists -v d="$2" -v o="$3" '
    $1 == "decision" && line_kv("d") == d && line_kv("verb") == "put" { l = $0 }
    END { $0 = l; n = split(line_kv("grants"), g, ";")
      why = line_kv("rec") == o ? line_kv("why") : line_kv("opt" o) line_kv(o)
      for (i = 1; i <= n; i++) if (index(g[i], o "=finding:") == 1) { k = 1; w = substr(g[i], length(o) + 10)
        c = w; sub(/:[a-z]*$/, "", w); print "call\t" w "\t" substr(c, length(w) + 2) "\t" why }
      for (i = 1; i <= n && !k; i++) if (index(g[i], o "=release-over:") == 1) { split(g[i], v, ":")
        print v[2] "\t" v[3] "\t" why
        for (k = 1; (w = line_kv("over" k)) != ""; k++) print w }
      exit !k }' 2>/dev/null </dev/null
}

# owed_held_by <plan> [all] -> `<row> TAB D<n>` per row an open or refused decision's newest put holds, or any one's; 2 unread. Kept
# by the scheduler's memo, which asks at each pass.
owed_held_by() {
  bionic_need units.sh _units_once && bionic_need proof.sh proof_facts_at || return 2
  _units_once "held${2:-}" "$1" "" _owed_held_by_made "$@"
}
_owed_held_by_made() {
  local r d st h no IFS=$' \t\n'
  proof_facts_at "$1" || return 2
  [ -n "$_PROOF_FACTS_FILE" ] || case "$_PROOF_FACTS_TEXT" in *'|holds='*) ;; *) return 0 ;; esac
  r="$(_proof_facts_awk -F'|' -v R="$_OWED_REFUSED" "$_LINE_FIELDS_AWK"'!index($0, "|ev=decision|") { next }
    index(R, " " line_kv("said") " ") || index(R, " " line_kv("verb") " ") { said = 1 }
    { $0 = line_kv("d") "|" line_kv("verb") "|||||||" line_kv("holds") }'"$OWED_ROUNDS_AWK"' END { if (said) print "no" }')" || return 2
  case "$r" in *$'\t'*$'\t'*$'\t'*) ;; *) return 0 ;; esac
  # A log with no refusal starts no program for one.
  no=""; case "$r" in *$'\n'no) r="${r%$'\n'no}"; no=$'\n'"$(owed_refused "$1")"$'\n' ;; esac
  printf '%s\n' "$r" | owed_unanswered "$1" | while IFS=$'\t' read -r d _ st h; do
    [ "$st" = open ] || [ -n "${2:-}" ] || case "$no" in *$'\n'"$d"$'\n'*) ;; *) continue ;; esac
    for r in $h; do printf '%s\t%s\n' "$r" "$d"; done; done
}

# owed_decisions_read <plan> -> OWED_DECISIONS, `owed_decisions` of <plan>, and OWED_DECISIONS_OF, <plan>: the test of
# settled in this shell and its subshells reads a decision from it, so a loop over keys reads the run's decisions once.
# The reading goes stale as the log moves, so it is made just before the loop, inside the loop's own subshell.
owed_decisions_read() {
  OWED_DECISIONS_OF="$1"; OWED_DECISIONS="$(owed_decisions "$1")"
}

# owed_review_act <question|criterion> [<plan> <root>] -> `<what the failed review waits on> TAB <the orchestrator's
# act>`, the act empty while tasks bring it, a cause with no call and no fix weighed before any other act; rc 1 when only
# the person can answer: the loop's passes spent, or no finding to fix; a passing record's causes are owed nothing; rc 3 when no reading of it is registered or written. One written and not registered (`proof_unregistered`) is
# `registering of <question>`, first; the caller asks whether its reader still runs. A question whose newest reading
# passed, or whose fixes are waived, waits on a read, or on the ruling of the decision that holds the read's row, a
# criterion on the review whose finding refutes it. With the whole run off nothing will prove a landed fix its own suite
# did not, so the person is asked.
owed_review_act() {
  local q="$1" plan="${2:-}" k v w
  [ -n "$plan" ] || { _owed_at && plan="$_OWED_P"; }
  [ -f "$plan" ] && bionic_need proof.sh proof_findings_standing && bionic_need units.sh units_loop_stop || return 1
  case "$q" in AC-*)
    v="$(proof_refutes "$plan" 2>/dev/null | awk -v a="$q" '{ for (i = 2; i <= NF; i++) if ($i == a) { sub(/#[0-9]+$/, "", $1); print $1; exit } }')"
    [ -n "$v" ] && q="$(proof_lines "$plan" 2>/dev/null | awk -v e="$v" "$(proof_awk)"'proof_fields($0) && PROOF_EVIDENCE == e { q = PROOF_QUESTION } END { print q }')" && [ -n "$q" ] || return 1 ;;
  esac
  units_loop_stop "$plan" "$q"; [ $? = 1 ] || return 1
  IFS=$'\t' read -r k v w <<< "$(units_memoised "$plan" _owed_review_facts "$plan" "$q" "${3:-}" | awk -F'\t' -v ac="$1" -v q="$q" '
    $1 == q { un = $2 == "none" ? "" : $2 "\t" $3 "\t" $4; next }
    $1 == "R" { if ($3 != "pass") R[$2] = 1; rec = $2; read = $3 !~ /^(fail|unweighed)$/ && ac !~ /^AC-/ }
    $1 == "S" { S[$2] = $3; if ($4 != "") by = $4 }
    $1 == "H" { H[$2] = $3 }
    $1 == "Q" { Q[$2] = $3 }
    $1 == "L" && $4 != "dropped" { held = H[$2] }
    $1 == "B" { if ($3 != "-") { if (S[$3] != "dropped") B[$2] = B[$2] " " $3 } else if ($4 ~ /^(waived|review waived)/) W[$2] = 1 }
    $1 != "F" { next }
    { r = $2; sub(/#[0-9]+$/, "", r); if (!(r in R)) next }
    $3 == "fixed" { read = 1 }
    $3 == "asked" { ask = Q[$2]; next }
    $3 !~ /^(fix|unweighed)$/ { next }
    !($2 in B) { if ($2 in W) read = 1; else if ($3 == "unweighed") weigh = weigh (weigh == "" ? "" : ", ") $2; else if (new == "") new = r; next }
    { n = split(B[$2], b, " "); for (i = 1; i <= n; i++) if (!seen[b[i]]++) {
        if (S[b[i]] == "landed") land = land (land == "" ? "" : ", ") b[i]; else open = open (open == "" ? "" : ", ") b[i] } }
    END { if (un != "") print un; else if (weigh != "") print "weigh\t" weigh; else if (new != "") print "new\t" new; else if (open != "") print "open\t" open; else if (land != "") print "land\t" land; else if (ask != "") print "held\t" ask; else if (read && held != "") print "held\t" held; else if (read) print "read\t" rec "\t" by
      else if (rec == "") print "unread" }')"
  case "$k" in
    weigh) printf 'weighing of %s\tweigh each cause with no call, %s: session-poker.sh finding-move <record>#<n> fix|defer --why '"'<why>'"'\n' "$q" "$v" ;;
    new) if [ -n "$UNITS_DIAG_Q" ] && [ -z "$UNITS_DIAG" ]; then
        printf 'diagnosis of %s\tdiagnose why its fixes do not converge: session-poker.sh diagnose %s\n' "$q" "$q"
      else printf 'fix tasks of %s\tregister its fix tasks: session-poker.sh task-add --findings %s\n' "$v" "$v"; fi ;;
    open) printf 'fix row %s\t\n' "$v" ;;
    land) bionic_need run.sh plan_regression && [ "$(plan_regression "$plan")" != no ] || return 1
      printf 'whole run over %s\t\n' "$v" ;;
    held) printf 'ruling of %s\t\n' "$v" ;;
    read) printf 'confirming read of %s\t' "$q"
      if [ -z "$w" ]; then printf 'dispatch its confirming read: session-poker.sh brief <its review row>\n'
      else printf '%s (none written: dispatch it again)\n' "$(owed_reading_act confirming "$v" "$q" "$w")"; fi ;;
    first|confirming) printf 'registering of %s\t%s\n' "$q" "$(owed_reading_act "$k" "$v" "$q" "$w")" ;;
    unread) return 3 ;;
    *) return 1 ;;
  esac
}
# _owed_review_facts <plan> <question> <root> -> what owed_review_act weighs, each kind led by its letter
_owed_review_facts() {
  local h; h="$(owed_held_by "$1" 2>/dev/null)"
  [ -z "$h" ] || { printf 'H\t%s\n' "${h//$'\n'/$'\nH\t'}"; units_live_rows "$1" --question "$2" 2>/dev/null | sed 's/^/L	/'; }
  proof_unregistered "$1" "$2"
  proof_readings_derived "$1" "$3" 2>/dev/null | awk -F'|' -v q="$2" "$(proof_fact_awk)"'
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION == q { print "R\t" PROOF_EVIDENCE "\t" PROOF_RESULT }'
  units_rows "$1" 2>/dev/null | awk -F'\t' -v q="$2," '{ t = $4 ","; e = $3 == "review" && $10 == "active" ? index(t, " · questions: ") : 0
    print "S\t" $1 "\t" $10 "\t" (e && index(substr(t, e), q) ? $5 : "") }'
  owed_findings_settled "$1" "$3" 2>/dev/null | sed 's/^/B	/'
  _proof_calls_load "$1" "$3" 2>/dev/null
  case $'\n'"$_PROOF_FINDINGS" in *$'\n'"asked|"*) sed -n $'s/^asked|ref=\\(.*\\)|d=\\(D[0-9]*\\)|$/Q\t\\1\t\\2/p' <<< "$_PROOF_FINDINGS" ;; esac
  proof_findings_standing "$1" "$3" 2>/dev/null | awk '{ print "F\t" $1 "\t" $4 }'
}
owed_reading_act() {  # <first|confirming> <record> <question> <reader> -> the act a written reading owes
  printf 'register its %s read: session-poker.sh proof-add review %s --question %s --reader %s' "$@"
}

owed_review_said() {  # <question> [<plan> <root>] -> owed_review_act as one sentence; rc 1 with it
  local a n f=failed
  a="$(owed_review_act "$@")" || return 1
  n="${a#*	}"
  case "$a" in registering*) f="is read, not registered," ;; esac
  printf '%s %s and is yours to pass, not the person'"'"'s to waive, while work can pass it: it waits on the %s.%s\n' "$1" "$f" "${a%%	*}" "${n:+ Next: $n.}"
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

# owed_send [<key prefix>] -> rc 0, silent: each open unsent ask on the person marked sent, then sent, so a killed
# caller never sends twice; a failed send unmarks it and stops. No channel: the store is not read.
owed_send() { _owed_push "${1:-}" ""; }

# A held ask is resent at the `repeat_gap` of `notify-repeat:`; held OWED_HIGH_AFTER seconds it goes high,
# OWED_URGENT_AFTER urgent. A round gets OWED_SENDS_MAX sends, its first among them.
OWED_REPEAT_FIRST=1800
OWED_REPEAT_MAX=14400
OWED_SENDS_MAX=5
OWED_HIGH_AFTER=3600
OWED_URGENT_AFTER=7200

# owed_resend <asks> -> owed_send on the sitrep's due asks on the person.
owed_resend() { [ -z "${1:-}" ] || _owed_push "" "$1"; }

_owed_repeat() {  # -> _OWED_FIRST its first word, _OWED_MAX its largest
  local w s f="" m=0
  for w in $(config_value "$_OWED_R" notify-repeat ""); do
    s="$(parse_seconds "$w")" && [ "$s" -gt 0 ] 2>/dev/null || { f=""; break; }
    [ -n "$f" ] || f="$s"; [ "$s" -le "$m" ] || m="$s"
  done
  _OWED_FIRST="${f:-$OWED_REPEAT_FIRST}"; _OWED_MAX="$OWED_REPEAT_MAX"; [ -z "$f" ] || _OWED_MAX="$m"
}

# sent_add() takes an ask event; sent_n(), on its round's line, counts the sends that went.
_owed_events() { reader_kinds "$_OWED_F" ask '{ print }'; }
_OWED_SENT_AWK="$_READER_ASK_AWK"'
function sent_add(   i, v) { i = ask_round(); if ((v = line_kv("sent")) == "") return
  L[i] = v; if (v != "-" && !((i, v) in S)) { S[i, v] = 1; T[i] = T[i] " " v } }
function sent_n(   i, a, n, c) { i = ask_round(); for (n = split(T[i], a, " "); n > 0; n--) if (a[n] <= L[i]) c++; return c + 0 }
'
# owed_sends <plan> <root> -> <key> TAB <opened> TAB <sends> per open round
owed_sends() {
  _owed_store_for "$1" "$2" || return 0
  { _owed_events; printf '\034\n'; _owed_lines; } | awk -F'|' "$_READER_AWK$_OWED_SENT_AWK"'
    !rd { if ($0 == "\034") rd = 1; else sent_add(); next }
    line_kv("state") == "open" { printf "%s\t%s\t%d\n", line_kv("key"), line_kv("at"), sent_n() }'
}

_owed_push() {  # <key prefix> [<asks>] -> owed_send's sends, with <asks> owed_resend's
  local asks="$2" due now="" key r prev age holds s n title prompt pri body w
  declare -F notify_send >/dev/null 2>&1 || return 0
  notify_declared || return 0
  _owed_at || return 0
  if [ -n "$asks" ]; then
    bionic_need observe.sh parse_seconds && bionic_need roots.sh config_value && bionic_need patrol.sh repeat_gap || return 0
    _owed_repeat
    now="$(time_now)"
  else
    asks="$(owed_unsent "$1" | awk '{ print $0 "\t-\t-\t-\tuser" }')"
    [ -n "$asks" ] || return 0
  fi
  due="$({ printf '%s\n\034\n' "$asks"; [ -z "$now" ] || _owed_events; printf '\035\n'; _owed_lines; } | OWED_NOW="$now" \
    awk -F'|' "$_READER_AWK$_TIME_ISO_AWK$_OWED_SENT_AWK"'
    function nz(v) { return v == "" ? "-" : v }
    BEGIN { OFS = "\t"; now = ENVIRON["OWED_NOW"] + 0; rs = ENVIRON["OWED_NOW"] != "" }
    !rd { if ($0 == "\034") rd = 1; else if (split($0, a, "\t") >= 5 && a[5] == "user") H[a[1]] = a[2]; next }
    rd == 1 { if ($0 == "\035") rd = 2; else sent_add(); next }
    line_kv("state") != "open" { next }
    { k = line_kv("key"); se = line_kv("sent"); o = iso2epoch(line_kv("at")); if (o < 0) o = now; s = -1 }
    !(k in H) || (!rs && se != "-") { next }
    se != "-" && (H[k] == "" || H[k] == "-" || H[k] == "nothing") { next }
    se != "-" { s = iso2epoch(se) }
    { print k, line_kv("round"), se, now - o, nz(H[k]), s, sent_n(), nz(line_kv("title")), nz(line_kv("prompt")) }')"
  while IFS=$'\t' read -r key r prev age holds s n title prompt; do
    [ -n "$key" ] || continue
    [ "$n" -lt "$OWED_SENDS_MAX" ] || continue
    [ "$s" -lt 0 ] 2>/dev/null || [ "$now" -ge $(( s + $(repeat_gap "$_OWED_FIRST" "$_OWED_MAX" "$n") )) ] || continue
    # Asked at the send, as a list or a reading of the decisions made earlier may be stale. A kind its caller names
    # is sent: `delivered:` is news.
    w="$(OWED_DECISIONS_OF="" ask_waits_on "$key" </dev/null)"
    case "$w" in
      settled\ ?*) owed_close "$key" "${w#settled }" </dev/null >/dev/null 2>&1; continue ;;
      user) ;;
      *) [ -n "$1" ] || continue ;;
    esac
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

# owed_unheard [<asks> [<waits>]] -> `notify: <state> — <why>`, rc 0; rc 1 when the person can be reached. <asks> are
# the sitrep's, a line's last field its sends; <waits> `no` leaves out a channel absent or off.
OWED_UNHEARD='none — no channel is declared, so an ask reaches the person only in this chat'
owed_unheard() {
  local w="$OWED_UNHEARD" s=absent c="" f="" l may=', so the person may be unreachable'
  ! declare -F notify_state >/dev/null 2>&1 || s="$(notify_state)"
  while IFS= read -r l; do
    case "$l" in *$'\tuser\t'*) f="${l##*$'\t'}"; [ "${f:-0}" -lt "$OWED_SENDS_MAX" ] || c="$c, ${l%%$'\t'*}" ;; esac
  done <<< "${1:-}"
  [ -z "$c" ] || c="no answer after $OWED_SENDS_MAX sends of ${c#, }, and no more go out"
  case "$s:${2:-}:$c" in absent:no:|off:no:) return 1 ;; esac
  case "$s" in confirmed|unconfirmed) ! f="$(notify_failed)" || s=failed ;; esac
  case "$s" in
    failed) w="failing — the last send failed ($f)$may" ;;
    confirmed) [ -n "$c" ] || return 1; w="unanswered — $c$may"; c="" ;;
    off) w="off — sends are silenced${w#*declared}" ;;
    failing) w="failing — $(notify_why)${w#*declared}" ;;
    unconfirmed) w='unconfirmed — no test message to its address has been answered'"$may"'; /bionic:setup confirms the channel' ;;
  esac
  printf 'notify: %s\n' "$w${c:+ · $c}"
}
