#!/bin/bash
# patrol.sh — the supervision of each live session, read from disk: which sessions live, what state each keeps
# in the state directory, what its roster holds against the dispatches its transcript shows, the tick's digest and
# running record, and the watcher's record and wake line.
#
# Sessions are read from `${CLAUDE_CONFIG_DIR}/sessions/<pid>.json` and each transcript from
# `${CLAUDE_CONFIG_DIR}/projects/<slug>/<sid>.jsonl`.
#
# Sourced, never executed. Uses detect.sh's `detect_bounded` when present, else runs unbounded.

PATROL_SCHEMA="patrol-session/v1"
PATROL_ROSTER_SCHEMA="patrol-roster/v1"
PATROL_WALL_SCHEMA="patrol-wall/v1"

# The default poker interval in seconds, its one copy: every reader asks the poker's `interval` first.
PATROL_INTERVAL_DEFAULT=1200

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need roots.sh claude_home
bionic_need fields.sh line_field_v
bionic_need roster.sh roster_open_names
# Without lib/alive.sh the live set is empty and the dead set names nothing, so no session's state is swept.
bionic_need alive.sh alive_sessions || :
bionic_need time.sh _time_epoch || :

# A value with a pipe or newline would forge a field on a `|` line read by key. No `cut`: a diagnosis that
# needs coreutils dies on the broken machine it exists for.
_patrol_clean() {  # <value> [max-chars]
  local v
  v="$(printf '%s' "${1:-}" \
    | tr '\n\r\t|' '    ' \
    | sed -e 's/[[:cntrl:]]/ /g' -e 's/  */ /g' -e 's/^ *//' -e 's/ *$//')"
  printf '%s' "${v:0:${2:-200}}"
}

# Every live session, by lib/alive.sh's one rule; a session file's `kind`/`status` are not read.
patrol_live_sessions() {  # -> session=<sid>|pid=<pid>|cwd=<path>, one per line
  declare -F alive_sessions >/dev/null 2>&1 || return 0
  alive_sessions
}

# ─── SESSION-KEYED STATE UNDER .bionic/tmp ───────────────────────────────────
#
# One definition of which files belong to a session, read by the sweep (hooks/session-poker.sh) and by
# doctor's dead-session detector (lib/checks.sh), so a named cure clears what it names. Each class is
# `<class>-<session id>.state` under `<root>/.bionic/tmp`:
#
#   roster       hooks/dispatch-preflight.sh   the dispatch ledger
#   preflight    hooks/preflight-probe.sh      the budget attestation
#   engaged      scripts/lib/binding.sh        the engagement marker
#   sweeper      hooks/session-sweeper.sh      the ack ledger
#   patrol       (none now)                    an older build's stamp and `.armed` sibling, still cleared
#   stop-orders  hooks/stop-orders.sh          the per-session order queue
#   tick-digest  hooks/session-poker.sh        the tick's digest and duty
#   workspaces   scripts/lib/worktree.sh       the run's workspace record, one line per tree
#   gate         hooks/permission-answer.sh    the reserved requests the tick escalates
#   start-clock  hooks/execution-recorder.sh   one clock reading per agent start, `start-clock-<sid>.<agent id>.state`
#   owed         scripts/lib/owed.sh           what the person owes the run
#   tick-run     hooks/poker/tick.sh           the running tick's process (`tick_running`)
#   watch        hooks/watch.sh                the watch record (`watch_state`)
#   duty         scripts/lib/refuse.sh         the refusal the turn-end hook last kept for the duty verb
#   stop-said    scripts/lib/stop.sh           the tick digest the stop line was last said for
#
# No class name is another's prefix followed by `-` (hence `tick-digest`, `tick-run`), or its glob would read
# the other's file as a session. The owner is the name up to its first dot, for every class: a session id
# holds none, an agent id may. A per-start file is a regular file or nothing. Files with no session id in
# their names (`context-spend.state`, `farm-out.state`) are unreachable here by their shape.
PATROL_STATE_CLASSES="roster preflight engaged sweeper patrol stop-orders tick-digest workspaces gate start-clock owed tick-run watch duty stop-said"
PATROL_STATE_ARMED_SUFFIX=".armed"
# The load record (`loaded-<sid>.state`, hooks/session-start.sh) is no sweep class: close-out reads it after
# its session ends, and close-out's wipe owns it.
PATROL_LOAD_CLASS="loaded"

# patrol_state_session_ids <root> -> every session id with state here, once each (one `sort -u`, read as a
# set). A symlink counts, dangling or not, so a planted link is seen and refused out loud.
patrol_state_session_ids() {  # <root> -> one session id per line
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

# patrol_per_start_files <root> -> `<class>|<path>` per per-start file, regular files only, class by class; a
# caller asking about many sessions passes it to patrol_session_state_files to read the directory once.
patrol_per_start_files() {  # <root> -> one <class>|<path> line per per-start file
  local d c f; d="$(tmp_root "${1:-}")"
  [ -d "$d" ] || return 0
  for c in $PATROL_STATE_CLASSES; do
    for f in "$d/$c"-*.*.state; do
      [ -f "$f" ] && [ ! -L "$f" ] || continue
      printf '%s|%s\n' "$c" "$f"
    done
  done
}

# patrol_session_state_files <root> <sid> [<per-start list>] -> one session's files, each path built back by
# exact concatenation so a strange id addresses only the file it came from; the per-start glob is taken only
# for an id of a session id's shape, or picked from the list when given.
patrol_session_state_files() {  # <root> <session id> [<per-start list>] -> one path per line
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

# The live set as bare ids. The cwd is not consulted: a session live in another project still owns its
# files here, and only the pid decides whether anyone can act on them.
patrol_live_session_ids() {  # -> one live session id per line
  local l
  patrol_live_sessions 2>/dev/null | while IFS= read -r l; do
    case "$l" in
      session=*) l="${l#session=}"; printf '%s\n' "${l%%|*}" ;;
    esac
  done
}

# patrol_dead_sessions <root> [<also-live id>...] -> the sessions that left state here nobody can act on. The
# caller names itself live, so a claude home this process cannot read never sweeps its own state.
patrol_dead_sessions() {  # <root> [<also-live id>...] -> one session id per line
  local root="${1:-}" live sid; shift 2>/dev/null || :
  declare -F alive_sessions >/dev/null 2>&1 || return 0
  live="$(patrol_live_session_ids)"
  for sid in "$@"; do
    [ -n "$sid" ] && live="${live}${live:+
}${sid}"
  done
  # Newline-delimited containment, so an id that is a prefix of a live one is not taken for it.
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

# patrol_rows_out <plan> -> `<id><TAB><name><TAB><session id>` per row a live writer holds open, by the
# dispatch wall's closure rule (lib/fill.sh `fill_held_ids`), every row of the table asked; rc 2, nothing
# printed, when the rows or the rosters' reader cannot be had, never read as "nobody is out".
patrol_rows_out() {  # <plan>
  local plan="${1:-}" rows
  [ -n "$plan" ] && [ -f "$plan" ] || return 2
  bionic_need units.sh units_rows || return 2
  declare -F _units_roster_libs >/dev/null 2>&1 && _units_roster_libs || return 2
  declare -F fill_held_ids >/dev/null 2>&1 || return 2
  rows="$(units_rows "$plan" 2>/dev/null)" || return 2
  fill_held_ids "$plan" "$(printf '%s\n' "$rows" | awk -F'\t' '$1 != "" { print $1 }')"
}

# The transcript file for a session id, scanned rather than derived from a slug: the slug rule is the CLI's.
patrol_transcript() {  # <sid> -> path, or empty
  local sid="${1:-}" d
  [ -n "$sid" ] || return 1
  for d in "$(transcripts_dir)"/*/; do
    [ -f "${d}${sid}.jsonl" ] && { printf '%s' "${d}${sid}.jsonl"; return 0; }
  done
  return 1
}

# One streaming pass over the transcript (a long one is tens of megabytes), emitting the records the join
# reads. Main thread only, by hooks/session-poker.sh's two rules, so the two readers partition the
# transcript alike: `isSidechain` is not true, and no explicit agent-id key anywhere in the serialized
# entry (every such key is nested).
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

# The dispatches and refusals of one pass, by the same rule as hooks/session-poker.sh's
# `count_refused_dispatches`. A refusal is credited only when the tool_result carrying the CLI's marker joins
# by tool_use_id to an `Agent` tool_use, since the marker is ordinary text in any file read; it is tested on
# the untruncated content, as a real marker sits past the 200-character cut. Both kinds count only from
# `since`, the roster's window (empty: the whole transcript); an entry with no timestamp is in.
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

# patrol_interval <repo-root> -> "<seconds> <configured|default>": the poker's `interval`, else
# PATROL_INTERVAL_DEFAULT, as the dispatch wall reads it.
patrol_interval() {  # <repo-root> -> "<seconds> <configured|default>"
  local repo="${1:-}" poker secs=""
  poker="$(plugin_root 2>/dev/null)/hooks/session-poker.sh"
  if [ -f "$poker" ]; then
    secs=$( cd "$repo" 2>/dev/null && bash "$poker" interval 2>/dev/null )
    case "$secs" in ''|*[!0-9]*) secs="" ;; esac
  fi
  if [ -n "$secs" ] && [ "$secs" -gt 0 ]; then printf '%s configured' "$secs"; return 0; fi
  printf '%s default' "$PATROL_INTERVAL_DEFAULT"
}

# patrol_window <repo-root> <sid> -> the roster file's creation instant (`stat %B`, `%W` on GNU, 0 for none),
# never its mtime, which is the last dispatch. Every failure is empty: the counters read the whole transcript.
patrol_window() {  # <repo-root> <sid> -> ISO instant on stdout, empty for "the whole transcript"
  local repo="${1:-}" sid="${2:-}" f b=""
  [ -n "$repo" ] && [ -n "$sid" ] || return 0
  f="$(roster_path "$repo" "$sid" 2>/dev/null)" || return 0
  b="$(stat -f %B "$f" 2>/dev/null || stat -c %W "$f" 2>/dev/null)" || b=""
  case "$b" in ''|*[!0-9]*|0) b="" ;; esac
  [ -n "$b" ] || return 0
  epoch_iso "$b"
  return 0
}

_patrol_mtime() { file_mtime "$1"; }   # <file>

# lib/time.sh's date functions, for splicing into an awk program.
_PATROL_ISO_AWK="${_TIME_ISO_AWK:-}"

# patrol_roster_state <repo-root> <sid> -> rows=…|open=…|closed=…|present=…|path=…. A row is appended per
# status transition, so dispatches are the `status=intended` rows. Open and closed are lib/roster.sh
# `roster_open_names`'s, the one close predicate every wall asks; a MET marker closes nothing.
patrol_roster_state() {  # <repo-root> <sid> -> rows=…|open=…|closed=…|names=…|path=…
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
  # An absent, unreadable or linked ledger leaves every name open, the generous direction.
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

# patrol_report -> every patrol record for every live session on this machine, as keyed lines; the renderer
# decides what a reader sees.
patrol_report() {  # -> patrol-session/v1 … patrol-roster/v1 … patrol-wall/v1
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

# ─── THE TICK'S DIGEST FILE: ITS PATH AND ITS READER ──────────────
#
# `session-poker.sh tick` writes it; the stop library reads its `at=`, `head=` and `facts_state=`. Both source
# this file, so a renamed path moves for both.
tick_digest_path() {  # <project root> <session-id> -> absolute path, or nothing
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  printf '%s/.bionic/tmp/tick-digest-%s.state' "$1" "$2"
}

# tick_digest_field <digest file> <key> -> the key's value, or empty. A symlink is no file.
tick_digest_field() {  # <digest file> <key>
  [ -f "$1" ] && [ ! -L "$1" ] || return 0
  sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1
}

# ─── A TICK OF THIS SESSION IS RUNNING: ITS RECORD AND THE ONE QUESTION ───────────────────────
#
# `tick-run-<sid>.state`: `pid=<pid>` and `start=<start>` (lib/alive.sh `alive_since`). The tick claims it
# before it decides and removes it as it exits; the tick and the stop wall both ask `tick_running`, whose
# answer is lib/alive.sh's rule, never the file's age. A record with no start is no tick's, since a reused
# pid passes `kill -0`.
#
# _patrol_claim <holder> <root> <sid> <pid> <record> <first line> [<line>...], the tick's claim and the
# watcher's: a whole file hard-linked into place, or renamed over a record no live holder has (two racing
# over one dead record can both rename). rc 0 the record names <pid>; rc 1 a live holder's `<pid> <start>`
# on stdout; rc 2 not written. The caller judged the directory safe.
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

tick_run_path() {  # <project root> <session-id> -> absolute path, or nothing
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  printf '%s/.bionic/tmp/tick-run-%s.state' "$1" "$2"
}

_tick_run_read() {  # <record> — sets _TR_PID and _TR_START; rc 1 when it is no record or names no pid
  local l
  _TR_PID=''; _TR_START=''
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  while IFS= read -r l; do
    case "$l" in pid=*) _TR_PID="${l#pid=}" ;; start=*) _TR_START="${l#start=}" ;; esac
  done < "$1"
  case "$_TR_PID" in ''|*[!0-9]*) return 1 ;; esac
}

# tick_running <root> <sid> -> rc 0 with `<pid> <start>` while a live process holds the record; rc 1
# otherwise, and when lib/alive.sh is not loaded.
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

# tick_run_release <root> <sid> <pid> — removes the record when it names <pid>; one another tick took is left.
tick_run_release() {
  local f
  f="$(tick_run_path "${1:-}" "${2:-}")" || return 0
  _tick_run_read "$f" || return 0
  [ "$_TR_PID" = "${3:-}" ] && rm -f "$f" 2>/dev/null
  return 0
}

# ─── THE WATCHER'S PASS: ITS EXITS, ITS LINE AND ITS INTERVAL ────────────────────────────────
#
# Every number the watch is built on; its hook, walls and suites read these names, never the digits.
# Quiet: nothing asks for an act, nothing printed. Wake: one line on stdout saying the act owed; 2, the code
# an `asyncRewake` hook wakes the model on. Rest: the run waits only on the person; 3, no code bash uses for
# a failed command. Refused: the pass could not run the tick, its reason on stderr; any other code too.
WATCH_RC_QUIET=0
WATCH_RC_REFUSED=1
WATCH_RC_WAKE=2
WATCH_RC_REST=3
# The wake line's ceiling in characters (plain ASCII); it is the whole of the hook's message.
WATCH_LINE_MAX=120
# The watch interval: `watch-interval:` in .bionic/config.yaml, default five minutes, never longer than the
# twenty-minute patrol period. Read and refused by `session-poker.sh interval --watch`.
WATCH_INTERVAL_DEFAULT=300
WATCH_INTERVAL_MAX=1200
# The watcher's day: its `timeout` in hooks/hooks.json, which ends the hook silently, so the watcher ends
# itself first; its last pass starts while WATCH_LIFE_MARGIN is left.
WATCH_LIFE_MAX=86400
WATCH_LIFE_MARGIN=600

# watch_wake_line <tick print file> [<told file>] -> the one wake line and rc 0, or nothing and rc 1.
#
# Only lines that ask an act of the model or the person wake, led in this order: GATE, restart, GOAL,
# DUPLICATE-SESSION, DUPLICATE-START, GONE?, GONE, NOTIFY, STANDDOWN, LOAD (a stand-down for the load), RETURNED,
# NOT-LANDED, DUE, FILL (IDLE rides it), RECONCILE. Advice, what the tick did itself, DISARM and the quiet
# lines wake nothing, nor does a print ending `unchanged since`.
#
# One ASCII line of at most WATCH_LINE_MAX: the leading kind with its subjects and its act, then `; also` and
# the other kinds; subjects are cut before the line, so the leading act survives.
#
# A cause is said once. A cause <told file> lists is left out: `NOTIFY:quiet:<row>:<mtime it went quiet at>`,
# `NOTIFY:overdue:<row>`, `<GONE|GONE?>:<row>`, `DUE:<row>:<h8>`, and `restart:<classes>|<reloaded-since>`.
# The file is rewritten with the causes this print holds, so one that leaves and comes back is told again.
watch_wake_line() {  # <tick print file> [<told file>]
  [ -f "${1:-}" ] || return 1
  local line tf="${2:-}"
  { [ -n "$tf" ] && [ -f "$tf" ] && [ ! -L "$tf" ]; } || tf=""
  line="$(LC_ALL=C awk -v em="—" -v max="$WATCH_LINE_MAX" -v tf="$tf" "$_LINE_FIELDS_AWK"'
    BEGIN { if (tf != "") { while ((getline l < tf) > 0) told[l] = 1; close(tf) } }
    function cause(k) { have[k] = 1; return !(k in told) }
    function ascii(s) { gsub(/[^ -~]+/, "?", s); return s }
    function dash(s) { return index(s, em) == 1 && length(s) == length(em) }
    function add(k, s) {
      if (!(k in seen)) { seen[k] = 1 }
      s = ascii(s); if (s == "" || ((k, s) in has)) return
      has[k, s] = 1; subj[k] = subj[k] (subj[k] == "" ? "" : " ") s
    }
    function mark(k) { seen[k] = 1 }
    function cap(s, n,   w, i, c, out, more) {
      c = split(s, w, " "); out = ""; more = 0
      for (i = 1; i <= c; i++) {
        if (length(out) + length(w[i]) + 1 > n && out != "") { more = c - i + 1; break }
        out = out (out == "" ? "" : " ") (length(w[i]) > n ? substr(w[i], 1, n - 3) "..." : w[i])
      }
      return out (more ? " +" more : "")
    }
    /^poker: unchanged since / { unchanged = 1 }
    /^[a-z-]+\/v[0-9]+[|]/ && index($0, "|decision=") {
      if ((v = line_kv_of($0, "fill")) != "") fill = v
      if ((v = line_kv_of($0, "rows")) != "") rows = v
      next
    }
    $1 != "poker:" { next }
    $2 == "GATE" { s = $5; sub(/:$/, "", s); add("GATE", s); next }
    $2 == "restart" && $3 == "needed" {
      s = substr($0, index($0, em) + length(em) + 1); r = "-"
      if (i = index(s, ", or reloaded since ")) { r = substr(s, i + 20); r = substr(r, 1, index(r, " ") - 1) }
      if (cause("restart:" substr(s, 1, index(s, " changed after ") - 1) "|" r)) mark("restart")
      next
    }
    $2 == "GOAL" { add("GOAL", $3); next }
    $2 == "GONE?" || $2 == "GONE" { if (cause($2 ":" $3)) add($2, $3); next }
    $2 == "DUPLICATE-SESSION" || $2 == "DUPLICATE-START" || $2 == "NOT-LANDED" || $2 == "RETURNED" { add($2, $3); next }
    $2 == "DUE" { if (cause("DUE:" $3 ":" $5)) add("DUE", $3); next }
    $2 == "NOTIFY" && $4 == "quieter" {
      s = $0
      while (match(s, /[^ ;]+: no line for [0-9]+s against cadence [0-9]+s [(]/)) {
        r = substr(s, RSTART, RLENGTH); r = substr(r, 1, index(r, ": ") - 1); s = substr(s, RSTART + RLENGTH)
        q[r] = substr(s, index(s, ", mtime ") + 8); q[r] = "NOTIFY:quiet:" r ":" substr(q[r], 1, index(q[r], ")") - 1)
      }
    }
    $2 == "NOTIFY" && $4 == "past" && $5 == "declared" { dur = "; " substr($0, index($0, "duration: ") + 10) }
    $2 == "NOTIFY" {
      if (!dash($3)) add("NOTIFY", $3); else mark("NOTIFY")
      if (!dash($3) || !($4 == "quieter" || ($4 == "past" && $5 == "declared"))) other = 1
      if (index($0, "quieter than the declared cadence")) why = "quiet past its cadence"
      else if (index($0, "past declared duration") && why == "") why = "past its duration"
      else if (index($0, "started without its checks") && why == "") why = "started without its checks"
      next
    }
    $2 == "STANDDOWN" && $5 == "load" { add("LOAD", $3); ld = $6 " over " $8; sub(/;$/, "", ld); next }
    $2 == "STANDDOWN" { if (!dash($3)) add("STANDDOWN", $3); else mark("STANDDOWN"); next }
    $2 == "FILL" { if (!dash($3)) for (i = 3; i <= NF; i++) add("FILL", $i); else mark("FILL"); next }
    $2 == "IDLE" { mark("FILL"); next }
    $2 == "RECONCILE" { mark("RECONCILE"); next }
    END {
      if (unchanged) exit
      if ("FILL" in seen && fill != "") { n = split(fill, w, ","); for (i = 1; i <= n; i++) add("FILL", w[i]) }
      if ("NOTIFY" in seen && rows != "") {
        n = split(rows, w, ","); nq = 0; nd = 0
        for (i = 1; i <= n; i++) {
          a = (w[i] in q) ? cause(q[w[i]]) : 0; d = index(dur, "; " w[i] ": ") ? cause("NOTIFY:overdue:" w[i]) : 0
          if (a || d || (!(w[i] in q) && !index(dur, "; " w[i] ": "))) add("NOTIFY", w[i])
          nq += a; nd += d
        }
        if (nq) why = "quiet past its cadence"; else if (nd) why = "past its duration"
        if (!("NOTIFY" in subj) && !other) delete seen["NOTIFY"]
      }
      if (tf != "") { printf "" > tf; for (k in have) print k > tf; close(tf) }
      act["GATE"] = "put it to the person as a gate act; never perform it"
      act["restart"] = "tell the person: exit claude and start it again"
      act["GOAL"] = "missed; put it to the person"
      act["DUPLICATE-SESSION"] = "ListAgents and look at it; never stop it silently"
      act["DUPLICATE-START"] = "ListAgents and look at it; never stop it silently"
      act["GONE?"] = "ListAgents; close its row only if it is gone"
      act["GONE"] = "close its row with stop-orders.sh stopped"
      act["NOTIFY"] = (why == "" ? "needs a look" : why) ": ListAgents and message the agent"
      act["STANDDOWN"] = "met: TaskStop it, or keep it up with the hold verb"
      act["LOAD"] = "load " ld "; its row is pending again: TaskStop it"
      if ("LOAD" in seen && !("STANDDOWN" in subj)) delete seen["STANDDOWN"]
      act["NOT-LANDED"] = "its landing waits: read the refusal the tick prints and repair it"
      act["RETURNED"] = "SendMessage its writer the reason and the log; it fixes and says ready again"
      act["DUE"] = "start it: session-poker.sh regression-run --detach [--point <row>]"
      act["FILL"] = "ready with room: dispatch each row now"
      act["RECONCILE"] = "TaskList and bring the task list in line with the plan"
      k = split("GATE restart GOAL DUPLICATE-SESSION DUPLICATE-START GONE? GONE NOTIFY STANDDOWN LOAD RETURNED NOT-LANDED DUE FILL RECONCILE", order, " ")
      lead = ""; tail = ""
      for (i = 1; i <= k; i++) {
        if (!(order[i] in seen)) continue
        if (lead == "") {
          s = cap(subj[order[i]], 40)
          lead = "bionic watch: " order[i] (s == "" ? "" : " " s) " - " act[order[i]]
        } else {
          s = cap(subj[order[i]], 16)
          tail = tail (tail == "" ? "; also " : ", ") order[i] (s == "" ? "" : " " s)
        }
      }
      if (lead == "") exit
      out = ascii(lead tail)
      if (length(out) > max) out = substr(out, 1, max - 3) "..."
      print out
    }' "$1" 2>/dev/null)"
  [ -n "$line" ] || return 1
  printf '%s\n' "$line"
}

# ─── THE WATCH RECORD: WHETHER THIS SESSION IS WATCHED, AND THE WATCHER'S LOCK ──────────────────
#
# `watch-<sid>.state` in the project's tmp directory, written only by hooks/watch.sh, `key=value` lines:
#
#   state=watching   pid=<the watcher's process>   start=<its start, lib/alive.sh `alive_since`>
#                    wait=person while the run waits only on the person
#   state=resting    why=<woke|refused|limit|cleared>
#   at=<ISO, when this state was written>          told=<the restart it already woke for>
#   lost=<the pid of a watcher that died without a word, whose record this one's claim replaced>
#   said=<the lost pid the turn-end wall has already said is gone>
#   woke=<the causes the passes have told, space-separated, in watch_wake_line's key shape>
#
# Watching is a process, judged by lib/alive.sh's rule: a killed watcher leaves `watching` over a dead pid,
# read `stopped`. A watcher ending on purpose writes why first. The record is the lock: a watcher claims it
# before its first pass (`_patrol_claim`), ends when a live one holds it, and asks `watch_holds` before every
# pass. `told=` and `woke=` carry from record to record, so a cause is told once across watchers.
watch_record_path() {  # <project root> <session-id> -> absolute path, or nothing
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  case "$2" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/watch-%s.state' "$1" "$2"
}

_watch_read() {  # <record> — sets _WR_STATE _WR_PID _WR_START _WR_WHY _WR_AT _WR_TOLD _WR_LOST _WR_SAID _WR_WOKE _WR_WAIT; rc 1 when no record
  local l
  _WR_STATE=''; _WR_PID=''; _WR_START=''; _WR_WHY=''; _WR_AT=''; _WR_TOLD=''; _WR_LOST=''; _WR_SAID=''; _WR_WOKE=''; _WR_WAIT=''
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  while IFS= read -r l; do
    case "$l" in
      state=*) _WR_STATE="${l#state=}" ;; pid=*) _WR_PID="${l#pid=}" ;; start=*) _WR_START="${l#start=}" ;;
      why=*) _WR_WHY="${l#why=}" ;; at=*) _WR_AT="${l#at=}" ;; told=*) _WR_TOLD="${l#told=}" ;;
      lost=*) _WR_LOST="${l#lost=}" ;; said=*) _WR_SAID="${l#said=}" ;; woke=*) _WR_WOKE="${l#woke=}" ;;
      wait=*) _WR_WAIT="${l#wait=}" ;;
    esac
  done < "$1"
  [ -n "$_WR_STATE" ]
}

_watch_write() {  # <record> <tmp prefix> <lines...> — the whole record beside it, then moved in; rc 1 not written
  local f="$1" tmp; shift
  [ -L "$f" ] && return 1
  bionic_need root.sh bionic_new && bionic_new "$1" || return 1
  tmp="$BIONIC_NEW"; shift
  printf '%s\n' "$@" >| "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  [ -L "$f" ] && { rm -f "$tmp"; return 1; }
  mv -f "$tmp" "$f" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# watch_state <root> <sid> -> `watching <pid> <start>`, `stopped <pid>` (process gone, or lib/alive.sh not
# loaded), or `resting <why>`, rc 0; rc 1 and nothing when the session has no record.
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
    resting) printf 'resting %s\n' "${_WR_WHY:-unsaid}" ;;
    *) printf 'stopped %s\n' "$_WR_PID" ;;
  esac
}

# watch_claim <root> <sid> <pid> -> `_patrol_claim`'s answers, a live watcher the holder.
watch_claim() {
  local f s told='' lost='' said='' woke=''
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 2
  if s="$(watch_state "$1" "$2")"; then
    # A watcher that died without a word stays named (`lost=`) until the turn-end wall has said it.
    _watch_read "$f" && { told="$_WR_TOLD"; said="$_WR_SAID"; lost="$_WR_LOST"; woke="$_WR_WOKE"; }
    case "$s" in stopped\ *) lost="${s#stopped }" ;; esac
  fi
  _patrol_claim _watch_holder "$1" "$2" "${3:-}" "$f" state=watching "at=$(iso_now)" \
    ${told:+"told=$told"} ${lost:+"lost=$lost"} ${said:+"said=$said"} ${woke:+"woke=$woke"}
}
_watch_holder() {  # <root> <sid> -> `<pid> <start>` while a live watcher holds the record
  local s
  s="$(watch_state "$1" "$2")" && case "$s" in watching\ *) printf '%s\n' "${s#watching }" ;; *) false ;; esac
}

# watch_holds <root> <sid> <pid> -> rc 0 while the record says <pid> is watching; a watcher asks before every pass.
watch_holds() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  _watch_read "$f" && [ "$_WR_STATE" = watching ] && [ "$_WR_PID" = "${3:-}" ]
}

# watch_rest <root> <sid> <pid> <why> -> the record rewritten resting, only while it names <pid>.
watch_rest() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  watch_holds "$1" "$2" "${3:-}" || return 1
  set -- "$f" "${f%/*}/.watch-$2" "state=resting" "why=${4:-unsaid}" "at=$(iso_now)" \
    ${_WR_TOLD:+"told=$_WR_TOLD"} ${_WR_LOST:+"lost=$_WR_LOST"} ${_WR_SAID:+"said=$_WR_SAID"} ${_WR_WOKE:+"woke=$_WR_WOKE"}
  _watch_write "$@"
}

# watch_wait <root> <sid> <pid> <person or nothing> -> `wait=` on the record <pid> holds, written only when it changes.
watch_wait() {
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1
  [ "${4:-}" != "$_WR_WAIT" ] || return 0
  _WR_WAIT="${4:-}"; _watch_keep "$1" "$2" "$3"
}
# watch_told <root> <sid> <pid> <key> -> `told=<key>`, the restart woken for. watch_woke ... <told file> -> its
# causes, the restart's left out, as `woke=`. watch_causes <root> <sid> -> both, one a line, for the next pass.
watch_told() { watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1; _WR_TOLD="${4:-}"; _watch_keep "$1" "$2" "$3"; }
watch_woke() {
  local w
  w="$(/usr/bin/grep -v '^restart:' "${4:-}" 2>/dev/null | LC_ALL=C sort | tr '\n' ' ')"; w="${w% }"
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1
  [ "$w" != "$_WR_WOKE" ] || return 0
  _WR_WOKE="$w"; _watch_keep "$1" "$2" "$3"
}
_watch_keep() {  # <root> <sid> <pid> -> the watching record rewritten from the _WR_ fields watch_holds read
  local f
  f="$(watch_record_path "$1" "$2")" || return 1
  _watch_write "$f" "${f%/*}/.watch-$2" "state=watching" "pid=$_WR_PID" "start=$_WR_START" \
    "at=$(iso_now)" ${_WR_TOLD:+"told=$_WR_TOLD"} ${_WR_LOST:+"lost=$_WR_LOST"} \
    ${_WR_SAID:+"said=$_WR_SAID"} ${_WR_WOKE:+"woke=$_WR_WOKE"} ${_WR_WAIT:+"wait=$_WR_WAIT"}
}
watch_causes() {
  _watch_read "$(watch_record_path "${1:-}" "${2:-}")" || return 0
  [ -z "$_WR_TOLD" ] || printf 'restart:%s\n' "$_WR_TOLD"
  [ -z "$_WR_WOKE" ] || printf '%s\n' "$_WR_WOKE" | tr ' ' '\n'
}

# watch_told_key <root> <sid> -> the `told=` the session's record carries, or nothing.
watch_told_key() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 0
  _watch_read "$f" && printf '%s' "$_WR_TOLD"
  return 0
}

# watch_lost <root> <sid> -> the pid of a watcher that died without a word and is not yet said, from a
# record still watching a dead process or from `lost=`; rc 1 when none.
watch_lost() {
  local s p
  s="$(watch_state "${1:-}" "${2:-}")" || return 1
  _watch_read "$(watch_record_path "$1" "$2")" || return 1
  case "$s" in stopped\ *) p="${s#stopped }" ;; *) p="$_WR_LOST" ;; esac
  [ -n "$p" ] && [ "$p" != "$_WR_SAID" ] || return 1
  printf '%s\n' "$p"
}

# watch_lost_said <root> <sid> <pid> -> `said=<pid>` on the record, every other line kept.
watch_lost_said() {
  local f tmp
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 1
  case "${3:-}" in ''|*[!0-9]*) return 1 ;; esac
  _watch_read "$f" || return 1
  bionic_need root.sh bionic_new && bionic_new "${f%/*}/.watch-$2.said" || return 1
  tmp="$BIONIC_NEW"
  { /usr/bin/grep -v '^said=' "$f"; printf 'said=%s\n' "$3"; } >| "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  [ -L "$f" ] && { rm -f "$tmp"; return 1; }
  mv -f "$tmp" "$f" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# ─── WHETHER A DISPATCH IS WATCHED: the dispatch wall's and doctor's one reading of the record ───────────────────────
#
# watch_verdict <root> <sid> <engaged-at ISO> <transcript> -> one line, rc 0 when it admits a dispatch, rc 1 when not:
#   watching <pid> <start>   the recorded watcher lives                                   admits
#   resting <why>            it ended on purpose, and the turn's end starts the next one   admits
#   stopped <pid>            the record says watching and the process is gone              refuses
#   unstarted                no record, and no turn has ended since the session engaged    admits
#   never                    no record, and a turn has ended since it engaged              refuses
#
# No record is not yet a fault in the turn that engaged, since the watcher starts at a turn's end. A turn end
# is the transcript's `type: system`, `subtype: stop_hook_summary`; one after the engagement means the hook
# started no watch. Unreadable (no transcript, no instant, an engagement before the scanned tail, no jq):
# `never`. The tail is a line count, the stop library's 2000.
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
