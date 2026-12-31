#!/bin/bash
# patrol.sh — each live session's supervision, read from disk: state files, roster against dispatches, the tick's
# digest and running record, the watch record and what is owed. Sourced.

PATROL_SCHEMA="patrol-session/v1"
PATROL_ROSTER_SCHEMA="patrol-roster/v1"
PATROL_WALL_SCHEMA="patrol-wall/v1"

# Seconds, its one copy; readers ask the poker's `interval` first.
PATROL_INTERVAL_DEFAULT=1200

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need roots.sh claude_home
bionic_need fields.sh line_field_v
bionic_need roster.sh roster_open_names
# Without lib/alive.sh the live and dead sets are empty, so nothing is swept.
bionic_need alive.sh alive_sessions || :
bionic_need time.sh _time_epoch || :

# _patrol_clean <value> [max-chars] -> one line with no `|`, which would forge a field; no coreutils.
_patrol_clean() {
  local v
  v="$(printf '%s' "${1:-}" \
    | tr '\n\r\t|' '    ' \
    | sed -e 's/[[:cntrl:]]/ /g' -e 's/  */ /g' -e 's/^ *//' -e 's/ *$//')"
  printf '%s' "${v:0:${2:-200}}"
}

# patrol_live_sessions -> `session=<sid>|pid=<pid>|cwd=<path>` per live session.
patrol_live_sessions() {
  declare -F alive_sessions >/dev/null 2>&1 || return 0
  alive_sessions
}

# ─── SESSION-KEYED STATE UNDER .bionic/tmp ───
#
# `<class>-<sid>.state`, one definition for the sweep (hooks/session-poker.sh) and doctor (lib/checks.sh). Writers:
#   roster dispatch-preflight · preflight preflight-probe · engaged lib/binding · sweeper session-sweeper ·
#   patrol none (an old stamp and `.armed`) · stop-orders stop-orders · tick-digest session-poker ·
#   workspaces lib/worktree · gate permission-answer · start-clock execution-recorder, `start-clock-<sid>.<agent>.state`
#   · owed lib/owed · tick-run poker/tick · watch watch · duty lib/refuse · stop-said lib/stop · admit bash-walls ·
#   typed lib/acts
# No class is another's prefix followed by `-`, or its glob would read the other's files. The owner is the name up to
# its first dot: a session id holds none, an agent id may. A per-start file is a regular file or nothing.
PATROL_STATE_CLASSES="roster preflight engaged sweeper patrol stop-orders tick-digest workspaces gate start-clock owed tick-run watch duty stop-said admit typed"
PATROL_STATE_ARMED_SUFFIX=".armed"
# The load record (`loaded-<sid>.state`) is no sweep class: close-out reads it after its session ends, and wipes it.
PATROL_LOAD_CLASS="loaded"

# patrol_state_session_ids <root> -> each session id with state here, once; a link counts, and is refused.
patrol_state_session_ids() {
  local d c f base sid ids=""; d="$(tmp_root "${1:-}")"
  [ -d "$d" ] || return 0
  for c in $PATROL_STATE_CLASSES; do
    for f in "$d/$c"-*.state "$d/$c"-*.state"$PATROL_STATE_ARMED_SUFFIX"; do
      [ -e "$f" ] || [ -L "$f" ] || continue
      base="${f##*/}"
      sid="${base#"$c"-}"
      case "$sid" in
        *.*.state) { [ -f "$f" ] && [ ! -L "$f" ]; } || continue ;;   # a per-start file
      esac
      sid="${sid%%.*}"
      [ -n "$sid" ] || continue
      case "$sid" in *"/"*|.|..) continue ;; esac
      ids="${ids}${sid}
"
    done
  done
  [ -n "$ids" ] || return 0
  printf '%s' "$ids" | sort -u
}

# patrol_per_start_files <root> -> `<class>|<path>` per per-start regular file, so patrol_session_state_files can be
# handed the directory read once.
patrol_per_start_files() {
  local d c f; d="$(tmp_root "${1:-}")"
  [ -d "$d" ] || return 0
  for c in $PATROL_STATE_CLASSES; do
    for f in "$d/$c"-*.*.state; do
      [ -f "$f" ] && [ ! -L "$f" ] || continue
      printf '%s|%s\n' "$c" "$f"
    done
  done
}

# patrol_session_state_files <root> <sid> [<per-start list>] -> one path a line, by exact concatenation, so a strange
# id reaches only its own file.
patrol_session_state_files() {
  local d sid="${2:-}" c f l; d="$(tmp_root "${1:-}")"
  [ -n "$sid" ] || return 0
  for c in $PATROL_STATE_CLASSES; do
    for f in "$d/$c-$sid.state" "$d/$c-$sid.state$PATROL_STATE_ARMED_SUFFIX"; do
      [ -e "$f" ] || [ -L "$f" ] || continue
      printf '%s\n' "$f"
    done
  done
  case "$sid" in *[!A-Za-z0-9_-]*) return 0 ;; esac
  if [ $# -ge 3 ]; then
    [ -n "$3" ] || return 0
    while IFS= read -r l; do
      c="${l%%|*}"
      case "$l" in "$c|$d/$c-$sid".*.state) printf '%s\n' "${l#*|}" ;; esac
    done <<EOF
$3
EOF
    return 0
  fi
  for c in $PATROL_STATE_CLASSES; do
    for f in "$d/$c-$sid".*.state; do
      [ -f "$f" ] && [ ! -L "$f" ] || continue
      printf '%s\n' "$f"
    done
  done
}

# patrol_live_session_ids -> the live ids, any cwd: only the pid decides who can act on a file.
patrol_live_session_ids() {
  local l
  patrol_live_sessions 2>/dev/null | while IFS= read -r l; do
    case "$l" in
      session=*) l="${l#session=}"; printf '%s\n' "${l%%|*}" ;;
    esac
  done
}

# patrol_dead_sessions <root> [<also-live id>...] -> each id with state here and no live session; the caller names
# itself, so an unreadable claude home never sweeps its state.
patrol_dead_sessions() {
  local root="${1:-}" live sid; shift 2>/dev/null || :
  declare -F alive_sessions >/dev/null 2>&1 || return 0
  live="$(patrol_live_session_ids)"
  for sid in "$@"; do
    [ -n "$sid" ] && live="${live}${live:+
}${sid}"
  done
  # Newline-bounded, so a prefix of a live id is not taken for it.
  while IFS= read -r sid; do
    [ -n "$sid" ] || continue
    case "
$live
" in
      *"
$sid
"*) continue ;;
    esac
    printf '%s\n' "$sid"
  done <<EOF
$(patrol_state_session_ids "$root")
EOF
}

# patrol_rows_out <plan> -> `<id>\t<name>\t<sid>` per row, landed and dropped ones apart, a live writer holds open; rc 2 when unreadable, never "none".
patrol_rows_out() {
  local plan="${1:-}" rows
  [ -n "$plan" ] && [ -f "$plan" ] || return 2
  bionic_need units.sh units_rows || return 2
  declare -F _units_roster_libs >/dev/null 2>&1 && _units_roster_libs || return 2
  declare -F fill_held_ids >/dev/null 2>&1 || return 2
  rows="$(units_rows "$plan" 2>/dev/null)" || return 2
  fill_held_ids "$plan" "$(printf '%s\n' "$rows" | awk -F'\t' '$1 != "" && tolower($10) !~ /landed|dropped/ { print $1 }')"
}
# patrol_rows_out_stop <path> -> the stop clause; builtins only
patrol_rows_out_stop() { printf 'to stop one: bash %s order <name>, then %s stopped <name> once it is gone' "$1" "$1"; }

patrol_rows_orphan() {
  local rows held rc
  [ -f "${1:-}" ] && bionic_need units.sh units_rows || return 2
  rows="$(units_rows "$1" 2>/dev/null)"; rc=$?
  case "$rc" in 0) : ;; 1) return 0 ;; *) return 2 ;; esac
  case "$rows" in *$'\t'active$'\t'*) held="$(patrol_rows_out "$1")" || return 2 ;; *) return 0 ;; esac
  printf '%s\n' "$rows" | awk -F'\t' -v h=" $(printf '%s\n' "${2:-}" "$held" | cut -f1 | tr '\n' ' ') " '
    $10 == "active" && !index(h, " " $1 " ") && !index(h, " " $5 " ") { print $1 "\t" $5 }'
}

# patrol_transcript <sid> -> the transcript's path, scanned for (the slug rule is the CLI's), or rc 1.
patrol_transcript() {
  local sid="${1:-}" d
  [ -n "$sid" ] || return 1
  for d in "$(transcripts_dir)"/*/; do
    [ -f "${d}${sid}.jsonl" ] && { printf '%s' "${d}${sid}.jsonl"; return 0; }
  done
  return 1
}

# One streaming pass over the main thread's records: `isSidechain` not true, and no agent-id key in the entry.
_patrol_scan_jq='
  select(type == "object")
  | select(.isSidechain != true)
  | select((tostring | test("\"agent_?[Ii][dD]\"[ \t]*:[ \t]*\"[^\"]")) | not)
  | select((.message.content? | type) == "array")
  | . as $entry
  | $entry.message.content[]
  | if (.type == "tool_use" and .name == "Agent") then
      # The ENTRY timestamp rides along (a tool_use block has none), the field session-poker.sh window-scopes against.
      ["A", .id, ($entry.timestamp // "")]
    elif (.type == "tool_result") then
      ((if (.content | type) == "string" then .content
        elif (.content | type) == "array" then ([.content[]? | select(.type == "text") | .text] | join(" "))
        else "" end) | gsub("[\n\r\t|]"; " ")) as $full
      | ["R", (.tool_use_id // ""),
         (if ($full | test("PreToolUse:Agent hook error:")) then "1" else "0" end),
         ($full | .[0:200]), ($entry.timestamp // "")]
    else empty end
  | @tsv
'

# Counted as `count_refused_dispatches` counts: a refusal only when the marker's tool_result joins an `Agent` tool_use,
# untruncated, from `since` (empty: all; an entry with no timestamp is in).
_patrol_join_awk='
  BEGIN { FS = "\t"; n = 0; agents = 0; refused = 0 }
  function in_window(ts,   d) {
    if (since == "") return 1
    if (ts == "") return 1
    d = substr(ts, 1, 19)
    return (d >= substr(since, 1, 19))
  }
  $1 == "R" { if ($3 == "1" && ($2 in isagent) && in_window($5)) refused++ }
  $1 == "A" { if (in_window($3)) { agents++; isagent[$2] = 1 } }
  END {
    printf "AGENTS\t%d\n", agents
    printf "REFUSED\t%d\n", refused
  }
'

_patrol_scan() {  # <transcript> [<since ISO>] -> AGENTS/REFUSED records
  local t="${1:-}" since="${2:-}" secs
  [ -f "$t" ] || return 1
  command -v jq >/dev/null 2>&1 || return 1
  secs="${BIONIC_DOCTOR_PROBE_SECONDS:-15}"
  if command -v detect_bounded >/dev/null 2>&1; then
    detect_bounded "$secs" jq -r "$_patrol_scan_jq" "$t" 2>/dev/null | awk -v since="$since" "$_patrol_join_awk"
  else
    jq -r "$_patrol_scan_jq" "$t" 2>/dev/null | awk -v since="$since" "$_patrol_join_awk"
  fi
}

# patrol_interval <repo-root> -> `<seconds> <configured|default>`, as the dispatch wall reads it.
patrol_interval() {
  local repo="${1:-}" poker secs=""
  poker="$(plugin_root 2>/dev/null)/hooks/session-poker.sh"
  if [ -f "$poker" ]; then
    secs=$( cd "$repo" 2>/dev/null && bash "$poker" interval 2>/dev/null )
    case "$secs" in ''|*[!0-9]*) secs="" ;; esac
  fi
  if [ -n "$secs" ] && [ "$secs" -gt 0 ]; then printf '%s configured' "$secs"; return 0; fi
  printf '%s default' "$PATROL_INTERVAL_DEFAULT"
}

# patrol_window <repo-root> <sid> -> the roster's creation instant (never its mtime), or empty for all.
patrol_window() {
  local repo="${1:-}" sid="${2:-}" f b=""
  [ -n "$repo" ] && [ -n "$sid" ] || return 0
  f="$(roster_path "$repo" "$sid" 2>/dev/null)" || return 0
  b="$(stat -f %B "$f" 2>/dev/null || stat -c %W "$f" 2>/dev/null)" || b=""
  case "$b" in ''|*[!0-9]*|0) b="" ;; esac
  [ -n "$b" ] || return 0
  epoch_iso "$b"
  return 0
}

_patrol_mtime() { file_mtime "$1"; }

_PATROL_ISO_AWK="${_TIME_ISO_AWK:-}"

# patrol_roster_state <repo-root> <sid> -> `rows=…|open=…|closed=…|present=…|path=…`, `rows` the intended dispatches.
patrol_roster_state() {
  local repo="${1:-}" sid="${2:-}" f ledger rows names closed open open_names nm nl='
'
  f="$(roster_path "$repo" "$sid")"
  if [ ! -f "$f" ] || [ -L "$f" ]; then
    printf 'rows=0|open=0|closed=0|present=no|path=%s' "$f"
    return 0
  fi
  ledger="$(tmp_root "$repo")/sweeper-${sid}.state"
  rows=$(grep -c '^roster-state/v1|status=intended|' "$f" 2>/dev/null || true)
  case "$rows" in ''|*[!0-9]*) rows=0 ;; esac
  names="$(grep '^roster-state/v1|status=intended|' "$f" 2>/dev/null \
           | tr '|' '\n' | sed -n 's/^name=//p' | sort -u)"
  # No readable ledger leaves every name open.
  open_names="$(roster_open_names "$f" "$ledger")"
  closed=0; open=0
  while IFS= read -r nm; do
    [ -n "$nm" ] || continue
    case "$nl$open_names$nl" in
      *"$nl$nm$nl"*) open=$((open + 1)) ;;
      *)             closed=$((closed + 1)) ;;
    esac
  done <<EOF
$names
EOF
  printf 'rows=%s|open=%s|closed=%s|present=yes|path=%s' "$rows" "$open" "$closed" "$f"
}

# patrol_report -> a patrol-session/v1, patrol-roster/v1 and patrol-wall/v1 line per live session.
patrol_report() {
  local sess sid pid cwd repo here_repo tr scan since agents refused cause blind
  local rline dispatches tag a

  here_repo="$(project_root "$PWD")"

  while IFS= read -r sess; do
    [ -n "$sess" ] || continue
    sid="$(line_field "$sess" session)"
    pid="$(line_field "$sess" pid)"
    cwd="$(line_field "$sess" cwd)"
    repo="$(project_root "$cwd")"

    tr="$(patrol_transcript "$sid")" || tr=""
    cause=""
    if [ -z "$tr" ]; then cause="no transcript under projects/"
    elif ! command -v jq >/dev/null 2>&1; then cause="jq is not on PATH"
    fi

    printf '%s|session=%s|pid=%s|cwd=%s|repo=%s|here=%s|cause=%s\n' \
      "$PATROL_SCHEMA" "$sid" "$pid" "$cwd" "$repo" \
      "$( [ "$repo" = "$here_repo" ] && echo yes || echo no )" "$cause"

    agents=""; refused=""
    if [ -n "$tr" ] && [ -z "$cause" ]; then
      since="$(patrol_window "$repo" "$sid")"
      scan="$(_patrol_scan "$tr" "$since")"
      while IFS=$'\t' read -r tag a; do
        case "$tag" in
          AGENTS) agents="$a" ;;
          REFUSED) refused="$a" ;;
        esac
      done <<EOF
$scan
EOF
    fi
    case "$refused" in ''|*[!0-9]*) refused=0 ;; esac

    rline="$(patrol_roster_state "$repo" "$sid")"
    printf '%s|session=%s|%s\n' "$PATROL_ROSTER_SCHEMA" "$sid" "$rline"

    dispatches="$(line_field "$rline" rows)"
    case "$agents" in ''|*[!0-9]*) agents="" ;; esac
    if [ -z "$agents" ]; then
      printf '%s|session=%s|dispatched=|rostered=%s|blind=|refused=%s|cause=%s\n' \
        "$PATROL_WALL_SCHEMA" "$sid" "$dispatches" "$refused" "${cause:-the transcript could not be read}"
    else
      # Net of refusals: a refused dispatch is a tool_use the roster never saw, and the wall doing its job.
      blind=$(( agents - dispatches - refused ))
      [ "$blind" -lt 0 ] && blind=0
      printf '%s|session=%s|dispatched=%s|rostered=%s|blind=%s|refused=%s|cause=\n' \
        "$PATROL_WALL_SCHEMA" "$sid" "$agents" "$dispatches" "$blind" "$refused"
    fi
  done <<EOF
$(patrol_live_sessions)
EOF
}

# ─── THE TICK'S DIGEST ───
# tick_digest_path <root> <sid> -> its path: session-poker.sh tick writes it, lib/stop.sh reads it.
tick_digest_path() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  printf '%s/.bionic/tmp/tick-digest-%s.state' "$1" "$2"
}

# tick_digest_field <digest file> <key> -> the key's value, or empty. A symlink is no file.
tick_digest_field() {
  [ -f "$1" ] && [ ! -L "$1" ] || return 0
  sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1
}

# ─── A TICK OF THIS SESSION IS RUNNING ───
#
# `tick-run-<sid>.state`: `pid=` and `start=` (alive_since), claimed before the tick decides, removed as it exits; a
# record with no start is none, as a reused pid passes `kill -0`.
# _patrol_claim <holder> <root> <sid> <pid> <record> <first line> [<line>...] -> 0 mine; 1 a live holder's `<pid> <start>`; 2 not written.
_patrol_claim() {
  local ask="$1" root="$2" sid="$3" pid="$4" f="$5" head="$6" start tmp held
  shift 6
  case "$pid" in ''|*[!0-9]*) return 2 ;; esac
  [ -L "$f" ] && return 2
  declare -F alive_since >/dev/null 2>&1 || return 2
  start="$(alive_since "$pid")"
  [ -n "$start" ] || return 2
  [ -d "${f%/*}" ] || mkdir -p "${f%/*}" 2>/dev/null || return 2
  tmp="${f%/*}/.${f##*/}"
  bionic_need root.sh bionic_new && bionic_new "${tmp%.state}" || return 2
  tmp="$BIONIC_NEW"
  { [ -z "$head" ] || printf '%s\n' "$head"; printf 'pid=%s\nstart=%s\n' "$pid" "$start"; [ "$#" -eq 0 ] || printf '%s\n' "$@"; } \
    >| "$tmp" 2>/dev/null || { rm -f "$tmp"; return 2; }
  if [ ! -e "$f" ] && ln "$tmp" "$f" 2>/dev/null; then rm -f "$tmp"; return 0; fi
  if held="$("$ask" "$root" "$sid")"; then
    rm -f "$tmp"
    [ "${held%% *}" = "$pid" ] && return 0
    printf '%s\n' "$held"
    return 1
  fi
  [ -L "$f" ] && { rm -f "$tmp"; return 2; }
  mv -f "$tmp" "$f" 2>/dev/null || { rm -f "$tmp"; return 2; }
}

tick_run_path() {  # <root> <sid> -> path
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  printf '%s/.bionic/tmp/tick-run-%s.state' "$1" "$2"
}

_tick_run_read() {  # <record> -> _TR_PID, _TR_START; rc 1 when no record or no pid
  local l
  _TR_PID=''; _TR_START=''
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  while IFS= read -r l; do
    case "$l" in pid=*) _TR_PID="${l#pid=}" ;; start=*) _TR_START="${l#start=}" ;; esac
  done < "$1"
  case "$_TR_PID" in ''|*[!0-9]*) return 1 ;; esac
}

# tick_running <root> <sid> -> `<pid> <start>` while a live process holds the record; rc 1 otherwise.
tick_running() {
  local f
  f="$(tick_run_path "${1:-}" "${2:-}")" || return 1
  _tick_run_read "$f" && [ -n "$_TR_START" ] || return 1
  declare -F alive_run >/dev/null 2>&1 || return 1
  alive_run "$_TR_PID" "$_TR_START" || return 1
  printf '%s %s\n' "$_TR_PID" "$_TR_START"
}

# tick_run_claim <root> <sid> <pid> -> `_patrol_claim`'s answers, a live tick the holder.
tick_run_claim() {
  local f
  f="$(tick_run_path "${1:-}" "${2:-}")" || return 2
  _patrol_claim tick_running "$1" "$2" "${3:-}" "$f" ''
}

# tick_run_release <root> <sid> <pid> -> the record removed when it names <pid>.
tick_run_release() {
  local f
  f="$(tick_run_path "${1:-}" "${2:-}")" || return 0
  _tick_run_read "$f" || return 0
  [ "$_TR_PID" = "${3:-}" ] && rm -f "$f" 2>/dev/null
  return 0
}

# ─── THE WATCHER'S PASS ───
#
# Exits: quiet; refused, its reason on stderr; owed, each act on stdout (`watch_owed_acts`); rest, on the person.
WATCH_RC_QUIET=0
WATCH_RC_REFUSED=1
WATCH_RC_OWED=2
WATCH_RC_REST=3
# `watch-interval:`, never past the patrol period.
WATCH_INTERVAL_DEFAULT=300
WATCH_INTERVAL_MAX=1200
WATCH_PASS_MIN=900
# stop.sh's timeout in hooks.json.
WATCH_POKE_WAIT=10
WATCH_FAILS_OWED=3

# Kinds owing no act before the next turn: they are handed over with the acts, and none alone makes a pass owed.
WATCH_NEWS="LANDED STANDDOWN OVERDUE BUSY WIDTH restart"
# Kinds the pass raises and a tick of the session's own cannot see.
WATCH_PASS_KINDS="MERGED watch-interval FAILED PLAN"
WATCH_FACT_MAX=40

_WATCH_KEY_AWK='
  function ascii(s) { gsub(/[^ -~]+/, "?", s); return s }
  function fact(s,   h, i, n) {
    if (s ~ /^[A-Za-z0-9._\/+-]+$/ && length(s) <= fmax) return s
    if (!("a" in ord)) for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i
    h = 0; n = length(s)
    for (i = 1; i <= n; i++) h = (h * 31 + ord[substr(s, i, 1)]) % 2147483647
    return h "-" n
  }
  function rowkey(k, subj, f,   w, n, i, s, out, has) {
    n = split(subj, w, " "); out = ""
    for (i = 1; i <= n; i++) { s = ascii(w[i]); if (!(s in has)) { has[s] = 1; out = out (out == "" ? "" : ",") s } }
    return k ":" out (f == "" ? "" : "@" fact(f))
  }'

# watch_key <KIND> <subjects> [<fact>] -> `KIND:<subjects,>[@<fact>]`, an act's key.
watch_key() {
  LC_ALL=C awk -v k="${1:-}" -v s="${2:-}" -v f="${3:-}" -v fmax="$WATCH_FACT_MAX" "$_WATCH_KEY_AWK"'BEGIN { print rowkey(k, s, f) }'
}

# watch_answers_load <plan> -> WATCH_ANSWERS, `<key> TAB <why>` lines, read once.
WATCH_ANSWERS=""; _WATCH_ANSWERS_OF=""
watch_answers_load() {
  [ -n "${1:-}" ] && [ "$1" != "$_WATCH_ANSWERS_OF" ] || return 0
  _WATCH_ANSWERS_OF="$1"
  bionic_need reader.sh reader_kept_read || return 0
  WATCH_ANSWERS="$(reader_kept_read "$1" state '$1 == "one" && line_kv("of") == "answer" { print line_kv("key") "\t" line_kv("why") }' 2>/dev/null)"
}
# watch_answered <KIND> <subjects> [<fact>] -> 0 and WATCH_WHY while an answer stands at the row's key.
watch_answered() {
  local k l
  WATCH_WHY=""
  case $'\n'"$WATCH_ANSWERS" in *$'\n'"${1:-}:"*) ;; *) return 1 ;; esac
  k="$(watch_key "$1" "${2:-}" "${3:-}")"
  while IFS= read -r l; do [ "${l%%$'\t'*}" != "$k" ] || { WATCH_WHY="${l#*$'\t'}"; return 0; }; done <<< "$WATCH_ANSWERS"
  return 1
}

# watch_owe <list> <KIND> <subjects> <act> [<fact>] [<held>] -> a tab-separated line on its list; rc 3, nothing written, if answered.
watch_owe() {
  local f="${5:-}"; f="${f//$'\t'/ }"; f="${f//$'\n'/ }"
  ! watch_answered "$2" "$3" "$f" || return 3
  [ -n "${1:-}" ] && [ ! -L "$1" ] || return 0
  printf '%s\t%s\t%s\t%s\t%s\n' "$2" "$3" "$4" "$f" "${6:-}" >> "$1" 2>/dev/null || :
}
# watch_owed_list <root> <sid> -> the session's last owed list.
watch_owed_list() { local f; f="$(watch_record_path "${1:-}" "${2:-}")" && printf '%s\n' "${f%.state}.owed"; }
# watch_note <root> <sid> <words> -> one line for the session's next tick; `watch_notes` prints and empties.
watch_note() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" && f="${f%.state}.notes" && [ -d "${f%/*}" ] && [ ! -L "$f" ] || return 0
  printf '%s\n' "${3//$'\n'/ }" >> "$f" 2>/dev/null || :
}
watch_notes() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" && f="${f%.state}.notes" && [ -s "$f" ] && [ ! -L "$f" ] || return 0
  printf '%s\n' "$(<"$f")"; : >| "$f"
}
WATCH_RESTART_ACT="run session-poker.sh tick and tell the person its restart line"

# watch_owed_acts <owed list> [<news>] -> `<key> TAB <KIND> <subjects> - <act>` per act on the list, none of a <news>
# kind (WATCH_NEWS; empty leaves none out): the key watch_key's, `<held>>` before one an open question holds.
watch_owed_acts() {
  [ -s "${1:-}" ] && [ ! -L "$1" ] || return 1
  LC_ALL=C awk -F'\t' -v fmax="$WATCH_FACT_MAX" -v news=" ${2-$WATCH_NEWS} " "$_WATCH_KEY_AWK"'
    $1 == "" || index(news, " " $1 " ") { next }
    { l = ($5 == "" ? "" : $5 ">") rowkey($1, $2, $4) "\t" ascii($1 ($2 == "" ? "" : " " $2) " - " $3); if (!said[l]++) print l }' "$1" 2>/dev/null
}

# ─── THE WATCH RECORD ───
#
# `watch-<sid>.state`, hooks/watch.sh's: `state=watching` `pid=` `start=` [`wait=person`]; `state=resting`
# `why=<cleared|delivered|gone|lost|killed>`; `at=`; `lost=`, `said=`; `owed=` `owed_at=` [`owed_phoned=`] an act;
# `fails=`. The lock: claimed before the first pass, asked before each.
watch_record_path() {  # <root> <sid> -> path
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  case "$2" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/watch-%s.state' "$1" "$2"
}

_watch_read() {  # <record> -> the _WR_ fields; rc 1 when no record
  local l nl=$'\n'
  _WR_STATE=''; _WR_PID=''; _WR_START=''; _WR_WHY=''; _WR_AT=''; _WR_LOST=''; _WR_SAID=''; _WR_WAIT=''
  _WR_OWED=''; _WR_FAILS=''; _WR_PASS_AT=''; _WR_PASS_S=''; _WR_PASS_IV=''
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  while IFS= read -r l; do
    case "$l" in
      state=*) _WR_STATE="${l#state=}" ;; pid=*) _WR_PID="${l#pid=}" ;; start=*) _WR_START="${l#start=}" ;;
      why=*) _WR_WHY="${l#why=}" ;; at=*) _WR_AT="${l#at=}" ;;
      lost=*) _WR_LOST="${l#lost=}" ;; said=*) _WR_SAID="${l#said=}" ;; wait=*) _WR_WAIT="${l#wait=}" ;;
      owed=*) _WR_OWED="$_WR_OWED${_WR_OWED:+$nl}${l#owed=}" ;;
      owed_at=*|owed_phoned=*) [ -z "$_WR_OWED" ] || _WR_OWED="$_WR_OWED ${l#*=}" ;;
      fails=*) _WR_FAILS="${l#fails=}" ;;
      pass_at=*) _WR_PASS_AT="${l#pass_at=}" ;; pass_s=*) _WR_PASS_S="${l#pass_s=}" ;; pass_iv=*) _WR_PASS_IV="${l#pass_iv=}" ;;
    esac
  done < "$1"
  [ -n "$_WR_STATE" ]
}

_watch_write() {  # <record> <tmp prefix> <line>... -> written beside, moved in; rc 1 not written
  local f="$1" tmp; shift
  [ -L "$f" ] && return 1
  bionic_need root.sh bionic_new && bionic_new "$1" || return 1
  tmp="$BIONIC_NEW"; shift
  printf '%s\n' "$@" >| "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  [ -L "$f" ] && { rm -f "$tmp"; return 1; }
  mv -f "$tmp" "$f" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# watch_state <root> <sid> -> `watching <pid> <start>`, `stopped <pid>` or `resting <why>`.
watch_state() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  _watch_read "$f" || return 1
  case "$_WR_STATE" in
    watching)
      case "$_WR_PID" in ''|*[!0-9]*) printf 'stopped %s\n' "$_WR_PID"; return 0 ;; esac
      if [ -n "$_WR_START" ] && declare -F alive_run >/dev/null 2>&1 && alive_run "$_WR_PID" "$_WR_START"; then
        printf 'watching %s %s\n' "$_WR_PID" "$_WR_START"
      else
        printf 'stopped %s\n' "$_WR_PID"
      fi ;;
    resting)
      if [ "$_WR_WHY" = lost ] && [ -n "$_WR_LOST" ]; then printf 'stopped %s\n' "$_WR_LOST"
      else printf 'resting %s\n' "${_WR_WHY:-unsaid}"; fi ;;
    *) printf 'stopped %s\n' "$_WR_PID" ;;
  esac
}

_watch_carry() {  # _WR_OWED: a line `<key> <at> [1]` an act
  local k a p
  _WC=()
  set -- lost "$_WR_LOST" said "$_WR_SAID" fails "$_WR_FAILS" \
    pass_at "$_WR_PASS_AT" pass_s "$_WR_PASS_S" pass_iv "$_WR_PASS_IV"
  while [ "$#" -ge 2 ]; do [ -z "$2" ] || _WC+=("$1=$2"); shift 2; done
  while read -r k a p; do [ -z "$k" ] || _WC+=("owed=$k" "owed_at=$a" ${p:+"owed_phoned=$p"}); done <<EOF
$_WR_OWED
EOF
}

# watch_claim <root> <sid> <pid> -> `_patrol_claim`'s answers, a live watcher the holder. The last one's ask for a turn goes.
watch_claim() {
  local f s
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 2
  _WC=()
  if s="$(watch_state "$1" "$2")"; then
    # A watcher that died unsaid stays `lost=` until a turn end notes it.
    _watch_read "$f" || :
    case "$s" in stopped\ *) _WR_LOST="${s#stopped }" ;; esac
    _WR_PASS_AT=''; _WR_PASS_S=''; _WR_PASS_IV=''
    _watch_carry
  fi
  _patrol_claim _watch_holder "$1" "$2" "${3:-}" "$f" state=watching "at=$(iso_now)" ${_WC[@]+"${_WC[@]}"} \
    && rm -f "${f%.state}.turn"
}
_watch_holder() {  # <root> <sid> -> `<pid> <start>` while a live watcher holds the record
  local s
  s="$(watch_state "$1" "$2")" && case "$s" in watching\ *) printf '%s\n' "${s#watching }" ;; *) false ;; esac
}

watch_poke() {
  local h
  h="$(_watch_holder "${1:-}" "${2:-}")" && alive_run "${h%% *}" "${h#* }" && kill -USR1 "${h%% *}" 2>/dev/null
}
# watch_holds <root> <sid> <pid> -> rc 0 while <pid> watches.
watch_holds() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  _watch_read "$f" && [ "$_WR_STATE" = watching ] && [ "$_WR_PID" = "${3:-}" ]
}

# watch_rest <root> <sid> <pid> <why> -> the record resting while it names <pid>.
watch_rest() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  watch_holds "$1" "$2" "${3:-}" || return 1
  [ "${4:-}" != lost ] || _WR_LOST="$3"
  _watch_carry
  _watch_write "$f" "${f%/*}/.watch-$2" "state=resting" "why=${4:-unsaid}" "at=$(iso_now)" ${_WC[@]+"${_WC[@]}"}
}

# watch_mend <root> <sid> -> a dead pid's watching rewritten `resting why=lost`.
watch_mend() {
  local s
  s="$(watch_state "${1:-}" "${2:-}")" || return 1
  _watch_read "$(watch_record_path "$1" "$2")" && [ -n "$_WR_START" ] || return 1
  case "$s" in stopped\ [0-9]*) watch_rest "$1" "$2" "${s#stopped }" lost ;; *) return 1 ;; esac
}

# watch_wait <root> <sid> <pid> <person or nothing> -> `wait=`, written when it changes.
watch_wait() {
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1
  [ "${4:-}" != "$_WR_WAIT" ] || return 0
  _WR_WAIT="${4:-}"; _watch_keep "$1" "$2" "$3"
}
watch_pass() {
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1
  case "${4:-}${5:-}${6:-}" in ''|*[!0-9]*) return 1 ;; esac
  _WR_PASS_AT="$4"; _WR_PASS_S="$5"; _WR_PASS_IV="$6"; _watch_keep "$1" "$2" "$3" same
}
watch_pass_age() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" && _watch_read "$f" || return 1
  case "$_WR_PASS_AT$_WR_PASS_S$_WR_PASS_IV" in ''|*[!0-9]*) return 1 ;; esac
  [ -n "$_WR_PASS_AT" ] || return 1
  printf '%s %s\n' "$(( $(date +%s) - _WR_PASS_AT ))" "$(( 3 * (_WR_PASS_S > _WR_PASS_IV ? _WR_PASS_S : _WR_PASS_IV) ))"
}
# watch_fails <root> <sid> <pid> [+] -> `fails=` one more with +, else none; the count.
watch_fails() {
  local n=''
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1
  case "$_WR_FAILS" in ''|*[!0-9]*) _WR_FAILS='' ;; esac
  [ "${4:-}" != + ] || n=$(( ${_WR_FAILS:-0} + 1 ))
  [ "$n" = "$_WR_FAILS" ] || { _WR_FAILS="$n"; _watch_keep "$1" "$2" "$3" || return 1; }
  printf '%s\n' "${n:-0}"
}
_watch_keep() {  # <root> <sid> <pid> [same] -> the record rewritten from _WR_
  local f at
  f="$(watch_record_path "$1" "$2")" || return 1
  at="$(iso_now)"; [ -z "${4:-}" ] || at="$_WR_AT"
  _watch_carry
  _watch_write "$f" "${f%/*}/.watch-$2" "state=watching" "pid=$_WR_PID" "start=$_WR_START" \
    "at=$at" ${_WC[@]+"${_WC[@]}"} ${_WR_WAIT:+"wait=$_WR_WAIT"}
}

# watch_turn_end <root> <sid> <epoch> -> watch-<sid>.ended, apart from the record.
watch_turn_end() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  case "${3:-}" in ''|*[!0-9]*) return 1 ;; esac
  _watch_write "${f%.state}.ended" "${f%/*}/.watch-$2.ended" "$3"
}
# watch_at_work <seconds> -> 0 when a transcript still that long may be in one call: BASH_MAX_TIMEOUT_MS and an interval.
watch_at_work() {
  local ms="${BASH_MAX_TIMEOUT_MS:-600000}"; case "$ms" in *[!0-9]*) ms=600000 ;; esac
  [ "$1" -le $(( ms / 1000 + WATCH_INTERVAL_DEFAULT )) ]
}
# watch_turn_over <root> <sid> <now> -> 0 when the session is in no turn: none of a turn's own entries is newer
# than the last end, or the newest is past a call's length, as an interrupted turn records no end. The file's own time says
# nothing here: a message queued for a session that takes no turn moves it.
watch_turn_over() {
  local at e=0
  { read -r e < "$1/.bionic/tmp/watch-$2.ended"; } 2>/dev/null; case "$e" in ''|*[!0-9]*) e=0 ;; esac
  at="$(tail -n "$PATROL_VERDICT_SCAN_LINES" "$(patrol_transcript "$2")" 2>/dev/null | jq -Rr '(fromjson? // empty)
    | select((.type == "assistant" or .type == "user") and .isSidechain != true) | .timestamp // empty | .[0:19] + "Z"' 2>/dev/null | LC_ALL=C sort | tail -n 1)"
  at="$(_time_epoch "$at" 2>/dev/null)" || return 0
  [ "$at" -le "$e" ] || ! watch_at_work $(( $3 - at ))
}

repeat_gap() {  # <first> <max> <n> -> <first> doubled n-1 times to <max>
  local g="$1" n="$3"
  while [ "$n" -gt 1 ] && [ "$g" -lt "$2" ]; do g=$(( g * 2 )); n=$(( n - 1 )); done
  [ "$g" -le "$2" ] || g="$2"
  printf '%s\n' "$g"
}

# watch_parts <key> -> _WP, its ` KIND:<subject>` and ` KIND@<fact>` parts.
watch_parts() {
  local s="${1##*>}" k f=""
  k="${1%"$s"}${s%%:*}"; s="${s#*:}"
  case "$s" in *@*) f=" $k@${s#*@}"; s="${s%%@*}" ;; esac
  _WP=" $k:${s//,/ $k:}${f//,/ $k@} "
}

# _watch_mark <lines> <key> -> _WM, what follows the first line's key that holds every part of <key>; rc 1, no line.
_watch_mark() {
  local o a w
  watch_parts "$2"; a="$_WP"
  while read -r o _WM; do
    [ "${o%%:*}" = "${2%%:*}" ] || continue
    watch_parts "$o"
    for w in $a; do case "$_WP" in *" $w "*) ;; *) continue 2 ;; esac; done
    return 0
  done <<< "$1"
  return 1
}

# watch_owed <root> <sid> <pid> <acts> -> the pass's acts, `watch_owed_acts`' lines, on the record: `owed=` the key,
# `owed_at=` when it was first named; a key not given leaves. One handed over since the pass before was owed by then, and
# one that pass left out is owed anew. An act is phoned once, with no turn under way: owed WATCH_IDLE_MAX and handed to no
# turn, or WATCH_GAP_MAX and handed to one.
WATCH_GAP_MAX=3600
WATCH_IDLE_MAX=600
watch_owed() {
  local f now k w at m p keep="" ph="" idle="" over="" marks nl=$'\n'
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 0
  f="$(watch_record_path "$1" "$2")"; f="${f%.state}"
  now="$(date +%s)"; marks="$(cat "$f.handed" 2>/dev/null)"
  while IFS=$'\t' read -r k w; do
    [ -n "$k" ] || continue
    at=""; p=""; ! _watch_mark "$_WR_OWED" "$k" || read -r at p <<< "$_WM"
    case "$at" in ''|*[!0-9]*) at="$now"
      ! _watch_mark "$marks" "$k" || [ "${_WM%% *}" -lt "${_WR_PASS_AT:-0}" ] || at="${_WM%% *}" ;;
    esac
    case "$k" in decide:*'>'*|approve:*'>'*) ;; *)
      m=0; ! _watch_mark "$marks" "$k" || m="${_WM%% *}"
      if [ -z "$p" ] && [ "$now" -ge $(( at + (m < at ? WATCH_IDLE_MAX : WATCH_GAP_MAX) )) ]; then
        [ -n "$over" ] || { watch_turn_over "$1" "$2" "$now"; over=$?; }
        if [ "$over" != 0 ]; then :; elif [ "$m" -lt "$at" ]; then p=1; idle="$idle${idle:+; }$w"; else p=1; ph="$ph${ph:+; }$w"; fi
      fi ;;
    esac
    keep="$keep${keep:+$nl}$k $at${p:+ $p}"
  done <<< "${4:-}"
  [ "$keep" = "$_WR_OWED" ] || { _WR_OWED="$keep"; _watch_keep "$1" "$2" "$3"; }
  [ -z "$idle" ] || watch_phone "$1" "$2" "an act no turn has taken" \
    "$idle; due $(( WATCH_IDLE_MAX / 60 )) min and no turn has taken it: look at the session"
  [ -z "$ph" ] || watch_phone "$1" "$2" "an act still owed" \
    "$ph; owed $(( WATCH_GAP_MAX / 60 )) min and handed to a turn that is over, it is still owed: look at the session"
}

_watch_marks() {  # <record less .state> -> iv, now, marks
  iv="$_WR_PASS_IV"; case "$iv" in ''|*[!0-9]*) iv="$WATCH_INTERVAL_DEFAULT" ;; esac
  now="$(date +%s)"; marks="$(cat "$1.handed" 2>/dev/null)"
}
_watch_due() {  # <key> -> 0 when a hand-over gives the act now, by its caller's _watch_marks; at and n, its mark's
  at=""; n=""; ! _watch_mark "$marks" "$1" || read -r at n <<< "$_WM"
  case "$at,$n" in ,*|*,|*[!0-9,]*) at="" ;; esac
  [ -z "$at" ] || ! _watch_mark "$_WR_OWED" "$1" || [ "${_WM%% *}" -le "$at" ] || at=""
  [ -n "$at" ] || { n=0; return 0; }
  case "$1" in decide:*'>'*|approve:*'>'*) return 1 ;; esac
  [ "$now" -ge $(( at + $(repeat_gap "$iv" "$WATCH_GAP_MAX" "$n") )) ]
}

# watch_ask <root> <sid> <pid> -> a turn asked for: an act on the record WATCH_JOIN seconds that a hand-over would give, no
# question holding it, and no turn under way. The ask is `watch-<sid>.turn`, its time, then the words the person sees; watch.ts
# submits it, and watch_hand takes it. One stands at a time, and goes when nothing is due.
WATCH_JOIN=60
watch_ask() {
  local f iv now marks k w at n said="" keys=()
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 0
  f="$(watch_record_path "$1" "$2")"; f="${f%.state}"; _watch_marks "$f"
  while IFS=$'\t' read -r k w; do
    case "$k" in decide:*'>'*|approve:*'>'*) continue ;; esac
    _watch_mark "$_WR_OWED" "$k" && [ "$now" -ge $(( ${_WM%% *} + WATCH_JOIN )) ] && _watch_due "$k" || continue
    keys+=("$k"); [ -n "$said" ] || said="$(_watch_said "$w")"
  done < <(watch_owed_acts "$f.owed" "")
  [ -n "$said" ] || { rm -f "$f.turn"; return 0; }
  [ ! -e "$f.turn" ] && watch_turn_over "$1" "$2" "$now" || return 0
  [ "${#keys[@]}" = 1 ] || said="$said $(( ${#keys[@]} - 1 )) more due."
  _watch_write "$f.turn" "${f%/*}/.watch-$2.turn" "$now" "$said" && watch_wake "$1" "$2" asked "${keys[@]}"
}
_watch_said() {  # <an act's words> -> what is happening, for the person
  local s="${1%% - *}"
  case "$s" in *' '*) s="${s#* }"; s="${s:0:80}" ;; *) s="" ;; esac
  case "$1" in
    *' - past its duration'*) echo "$s is past its time and shows no work. Checking on it." ;;
    UNMET*) echo "$s stopped without its work. Looking into it." ;;
    FILL*) echo "Ready to start: $s. Starting now." ;;
    BREAK*) echo "A test broke: $s. Opening its fix." ;;
    *) echo "The run needs its next act${s:+: $s}. Taking it up." ;;
  esac
}

# watch_hand <root> <sid> -> the words of each act and news on the list that is due, one a line; rc 1, none. Its mark,
# `<key> <handed at> <times>` in `watch-<sid>.handed`, is written here alone. Due is never handed, or its repeat_gap past
# the mark, or owed anew since it (watch_owed); one an open question holds is handed once, since its question is put
# again. A key an older mark's covers is that act. The file is written each time, so a list newer than it is unread. The
# turn that was asked for has started, so its ask goes.
watch_hand() {
  local f iv now marks k w at n out="" keep=() given=()
  f="$(watch_record_path "${1:-}" "${2:-}")" && f="${f%.state}" && rm -f "$f.turn" && [ -s "$f.owed" ] || return 1
  _watch_read "$f.state"; _watch_marks "$f"
  while IFS=$'\t' read -r k w; do
    if _watch_due "$k"; then
      at="$now"; n=$(( n + 1 )); out="$out- $w"$'\n'
      case " $WATCH_NEWS " in *" ${w%% *} "*) _watch_mark "$_WR_OWED" "$k" ;; esac && given+=("$k")
    fi
    keep+=("$k $at $n")
  done < <(watch_owed_acts "$f.owed" "")
  _watch_write "$f.handed" "${f%/*}/.watch-$2.handed" ${keep[@]+"${keep[@]}"}
  [ "${#given[@]}" = 0 ] || watch_wake "$1" "$2" handed "${given[@]}" >/dev/null 2>&1
  [ -n "$out" ] && printf '%s' "$out"
}

# watch_wake <root> <sid> <asked|handed> <key>... -> one `wake` line on the run's log; the keys wait, each beside its
# log, in `watch-<sid>.wakes` for the session's next tick.
watch_wake() {
  local f log how="${3:-}" kinds="" k IFS=' '
  f="$(watch_record_path "${1:-}" "${2:-}")" && f="${f%.state}.wakes" && [ ! -L "$f" ] && log="$(_watch_log "$1" "$2")" || return 1
  shift 3
  for k; do k="${k##*>}"; k="${k%%:*}"; case ",$kinds," in *",$k,"*) ;; *) kinds="$kinds${kinds:+,}$k" ;; esac; done
  bionic_need log.sh log_append && RUN_LOG="$log" log_append wake "how=$how" "kind=$kinds" "keys=${*//|/?}" || return 1
  for k; do printf '%s\t%s\n' "$log" "$k"; done >> "$f"
}
_watch_log() {  # <root> <sid> -> its run's log
  local p
  bionic_need run.sh session_plan && bionic_need reader.sh reader_log && p="$(session_plan "$1" "$2")" && reader_log "$p"
}
# watch_wake_answer <root> <sid> <list> -> `woke` for the keys that wait: `owed=yes` with those on the tick's list,
# or on the record for WATCH_PASS_KINDS, `owed=no` with the rest. A question put or ruled leaves an act the same.
watch_wake_answer() {
  local f w log now l k yes="" no=""
  f="$(watch_record_path "${1:-}" "${2:-}")" && w="${f%.state}.wakes" && [ -s "$w" ] && log="$(_watch_log "$1" "$2" 2>/dev/null)" || return 0
  _watch_read "$f"; f="$w"; w="$(<"$f")"; rm -f "$f"
  now="$(watch_owed_acts "$3" "" | cut -f1 | sed 's/.*>//'; /usr/bin/grep -E "^(${WATCH_PASS_KINDS// /|}):" <<< "$_WR_OWED")"
  while IFS=$'\t' read -r l k; do
    [ "$l" = "$log" ] || continue
    case " $yes $no " in *" $k "*) continue ;; esac
    if _watch_mark "$now" "${k##*>}"; then yes="$yes${yes:+ }$k"; else no="$no${no:+ }$k"; fi
  done <<< "$w"
  bionic_need log.sh log_append || return 0
  [ -z "$yes" ] || RUN_LOG="$log" log_append woke "keys=${yes//|/?}" owed=yes
  [ -z "$no" ] || RUN_LOG="$log" log_append woke "keys=${no//|/?}" owed=no
}

watch_phone() {  # <root> <sid> <what> <body> -> one ask naming the run, sent
  local OWED_ROOT="$1" OWED_SID="$2" run
  bionic_need owed.sh owed_open && notify_declared || return 0
  run="$(reader_slug "$(session_plan "$1" "$2" 2>/dev/null)" 2>/dev/null)" || run="session $2"
  owed_open --answers - "watch:$2" "watch: $run: $3" "bionic watch: $run: $4" || return 0
  owed_send watch:
  owed_close "watch:$2" witness
}

# watch_witness <root> <sid> <pid> -> claimed, gone, or done.
watch_witness() {
  _watch_read "$(watch_record_path "${1:-}" "${2:-}")" || { echo done; return 0; }
  case "$_WR_STATE:$_WR_WHY" in
    watching:*) [ "$_WR_PID" = "${3:-}" ] && echo gone || echo claimed ;;
    resting:killed) echo gone ;;
    resting:lost) [ "$_WR_LOST" = "${3:-}" ] && echo gone || echo claimed ;;
    *) echo done ;;
  esac
}

# watch_lost <root> <sid> -> the pid of a watcher that died unsaid, or rc 1.
watch_lost() {
  local s p
  s="$(watch_state "${1:-}" "${2:-}")" || return 1
  _watch_read "$(watch_record_path "$1" "$2")" || return 1
  case "$s" in stopped\ *) p="${s#stopped }" ;; *) p="$_WR_LOST" ;; esac
  [ -n "$p" ] && [ "$p" != "$_WR_SAID" ] || return 1
  printf '%s\n' "$p"
}

# watch_lost_said <root> <sid> <pid> -> `said=<pid>` on the record.
watch_lost_said() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  case "${3:-}" in ''|*[!0-9]*) return 1 ;; esac
  _watch_read "$f" && _watch_set "$f" "$2" said "$3"
}
_watch_set() {  # <record> <sid> <key> [<value>] -> that line replaced, or dropped
  local tmp
  bionic_need root.sh bionic_new && bionic_new "${1%/*}/.watch-$2.$3" || return 1
  tmp="$BIONIC_NEW"
  { /usr/bin/grep -v "^$3=" "$1"; [ -z "${4:-}" ] || printf '%s=%s\n' "$3" "$4"; } >| "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  [ -L "$1" ] && { rm -f "$tmp"; return 1; }
  mv -f "$tmp" "$1" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# ─── THE RESTART ───
#
# The CLI loads its pages at start; doctor.sh `--restart-lines` names each file changed since. A restart ends every
# agent, so it is asked only while none works, for a file the run still loads, once. `restart-<sid>.state`, the
# session's own tick's, holds it `held` or `raised` (`told=` the key raised) for the situation report.
RESTART_SKILL_PAGE=skills/canonical-sdlc/SKILL.md
RESTART_RESUME="claude --resume"

# restart_used <plan> <path>... -> `<path>\t<gain>` per path the run still loads.
restart_used() {
  local plan="${1:-}" p r ids roles=""
  shift
  for p in "$@"; do
    case "$p" in
      hooks/hooks.json) printf '%s\tthe hooks as they now stand\n' "$p" ;;
      "$RESTART_SKILL_PAGE") printf "%s\tthis skill's page as it now stands\n" "$p" ;;
      agents/*.md)
        [ -n "$roles" ] || { roles="$(_restart_roles "$plan")"; [ -n "$roles" ] || roles=-; }
        r="${p#agents/}"; r="${r%.md}"
        ids="$(printf '%s\n' "$roles" | awk -F'\t' -v r="$r" '$1 == r { printf "%s%s", (n++ ? ", " : ""), $2 }')"
        [ -z "$ids" ] || printf '%s\tthe %s page for %s\n' "$p" "$r" "$ids" ;;
    esac
  done
}

# _restart_roles <plan> -> `<role>\t<id>` per pending row, the role session-poker.sh start gives it or offers.
_restart_roles() {
  local id kind task r
  [ -n "${1:-}" ] && [ -f "$1" ] && bionic_need units.sh units_rows || return 0
  while IFS=$'\t' read -r id kind task; do
    r="$(units_kind_role "$kind" "$task" "$1")"
    [ -n "$r" ] || r="$(units_kind_offer "$kind")"
    [ "$r" != questions ] || r=critic
    printf '%s\t%s\n' "${r#bionic:}" "$id"
  done < <(units_rows "$1" 2>/dev/null | awk -F'\t' '$10 == "pending" { print $1 "\t" $3 "\t" $4 }')
}

# restart_read <root> <sid> -> RESTART_STATE, _AGENTS, _FILES (","-joined), _TOLD, _AT (epoch); rc 1 with no record.
restart_read() {
  local f="${1:-}/.bionic/tmp/restart-${2:-}.state" l=""
  RESTART_STATE=""; RESTART_AGENTS=""; RESTART_FILES=""; RESTART_TOLD=""; RESTART_AT=""
  [ -f "$f" ] && [ ! -L "$f" ] && { IFS= read -r l < "$f"; } 2>/dev/null
  case "$l" in 'restart/v1|'*) ;; *) return 1 ;; esac
  line_field_v RESTART_STATE "$l" state; line_field_v RESTART_AGENTS "$l" agents; line_field_v RESTART_FILES "$l" files
  line_field_v RESTART_TOLD "$l" told; line_field_v RESTART_AT "$l" at
}

# restart_write <root> <sid> [<held|raised> <agents> <files> <told>] -> the record; no state removes it.
restart_write() {
  local f="${1:-}/.bionic/tmp/restart-${2:-}.state"
  [ -n "${1:-}" ] && [ -n "${2:-}" ] && [ -d "${f%/*}" ] && [ ! -L "$f" ] || return 1
  [ -n "${3:-}" ] || { rm -f "$f" 2>/dev/null; return 0; }
  _watch_write "$f" "${f%/*}/.restart-$2" "restart/v1|state=$3|agents=$4|files=$5|told=$6|at=$(date +%s)"
}

restart_changed() {  # <files ","-joined> -> `<a, b> changed since this session loaded <it|them>`
  case "${1:-}" in *,*) printf '%s changed since this session loaded them' "${1//,/, }" ;;
    *) printf '%s changed since this session loaded it' "${1:-}" ;; esac
}

# restart_sheet_line <root> <sid> -> the situation report's `restart:` line, waiting on the agents or asked.
restart_sheet_line() {
  local at w
  restart_read "${1:-}" "${2:-}" || return 0
  case "$RESTART_AT" in ''|*[!0-9]*) at="?" ;; *) at="$(time_local "$RESTART_AT" %H:%M)" ;; esac
  case "$RESTART_STATE" in
    held) w="agents work"; [ "$RESTART_AGENTS" != 1 ] || w="agent works"
      printf 'restart: waiting — %s; held while %s %s, as of %s\n' "$(restart_changed "$RESTART_FILES")" "$RESTART_AGENTS" "$w" "$at" ;;
    raised) printf 'restart: asked at %s — %s; resume the run with: %s %s\n' "$at" "$(restart_changed "$RESTART_FILES")" "$RESTART_RESUME" "$2" ;;
  esac
}

# ─── WHETHER A DISPATCH IS WATCHED ───
#
# watch_verdict <root> <sid> <engaged-at ISO> <transcript> -> one line, rc 0 admits a dispatch: watching, resting or
#   unstarted (no record, no turn end since the engagement) 0; stopped or never (a turn ended since, or unreadable) 1
# A turn end is `type: system`, `subtype: stop_hook_summary`, in the transcript's last PATROL_VERDICT_SCAN_LINES.
PATROL_VERDICT_SCAN_LINES=2000
watch_verdict() {
  local s at tr="${4:-}" ae n out
  if s="$(watch_state "${1:-}" "${2:-}")"; then
    printf '%s\n' "$s"
    case "$s" in watching\ *|resting\ *) return 0 ;; *) return 1 ;; esac
  fi
  at="${3:-}"
  ae="$(_TIME_ISO="$at" awk "${_TIME_ISO_AWK:-}"'BEGIN { if (ENVIRON["_TIME_ISO"] == "") exit 1; e = iso2epoch(ENVIRON["_TIME_ISO"]); if (e < 0) exit 1; print e }' 2>/dev/null)" \
    || ae=""
  if [ -z "$ae" ] || [ -z "$tr" ] || [ -L "$tr" ] || [ ! -f "$tr" ] || ! command -v jq >/dev/null 2>&1; then
    printf 'never\n'; return 1
  fi
  n="$(wc -l < "$tr" 2>/dev/null | tr -d ' ')"
  out="$(tail -n "$PATROL_VERDICT_SCAN_LINES" "$tr" 2>/dev/null | jq -Rr '
      (fromjson? // null) as $r
      | if $r == null or (($r.isSidechain // false) == true) then empty
        elif $r.type == "system" and $r.subtype == "stop_hook_summary" then "E\t" + (($r.timestamp // "") | tostring)
        else "R\t" + (($r.timestamp // "") | tostring) end' 2>/dev/null \
    | awk -F'\t' -v ae="$ae" -v whole="$([ "${n:-0}" -le "$PATROL_VERDICT_SCAN_LINES" ] && echo 1 || echo 0)" \
        "${_TIME_ISO_AWK:-}"'
      { t = $2; if (substr(t, 20, 1) == ".") t = substr(t, 1, 19) "Z"; e = iso2epoch(t) }
      e >= 0 && (first == "" || e < first) { first = e }
      $1 == "E" && e > ae { ended = 1 }
      END { if (ended) print "never"; else if (!whole && (first == "" || ae < first)) print "never"; else print "unstarted" }')"
  case "$out" in unstarted) printf 'unstarted\n'; return 0 ;; esac
  printf 'never\n'; return 1
}
