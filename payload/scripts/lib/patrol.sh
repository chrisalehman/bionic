#!/bin/bash
# patrol.sh — each live session's supervision, read from disk: its state files, its roster against the dispatches its
# transcript shows, the tick's digest and running record, and the watch record and wake line. Sourced, never executed.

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

# _patrol_clean <value> [max-chars] -> one line with no `|`, which would forge a field. No `cut`: a diagnosis must
# not need coreutils.
_patrol_clean() {
  local v
  v="$(printf '%s' "${1:-}" \
    | tr '\n\r\t|' '    ' \
    | sed -e 's/[[:cntrl:]]/ /g' -e 's/  */ /g' -e 's/^ *//' -e 's/ *$//')"
  printf '%s' "${v:0:${2:-200}}"
}

# patrol_live_sessions -> `session=<sid>|pid=<pid>|cwd=<path>` per live session, by lib/alive.sh alone.
patrol_live_sessions() {
  declare -F alive_sessions >/dev/null 2>&1 || return 0
  alive_sessions
}

# ─── SESSION-KEYED STATE UNDER .bionic/tmp ───
#
# `<class>-<sid>.state`, one definition for the sweep (hooks/session-poker.sh) and doctor (lib/checks.sh). Writers:
#   roster dispatch-preflight · preflight preflight-probe · engaged lib/binding · sweeper session-sweeper ·
#   patrol none (an older build's stamp and `.armed`) · stop-orders stop-orders · tick-digest session-poker ·
#   workspaces lib/worktree · gate permission-answer · start-clock execution-recorder, `start-clock-<sid>.<agent>.state`
#   · owed lib/owed · tick-run poker/tick · watch watch · duty lib/refuse · stop-said lib/stop
# No class is another's prefix followed by `-`, or its glob would read the other's files. The owner is the name up to
# its first dot: a session id holds none, an agent id may. A per-start file is a regular file or nothing.
PATROL_STATE_CLASSES="roster preflight engaged sweeper patrol stop-orders tick-digest workspaces gate start-clock owed tick-run watch duty stop-said"
PATROL_STATE_ARMED_SUFFIX=".armed"
# The load record (`loaded-<sid>.state`) is no sweep class: close-out reads it after its session ends, and wipes it.
PATROL_LOAD_CLASS="loaded"

# patrol_state_session_ids <root> -> each session id with state here, once. A link counts, dangling or not, so a
# planted one is refused out loud.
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

# patrol_session_state_files <root> <sid> [<per-start list>] -> one path a line, built by exact concatenation so a
# strange id reaches only its own file; per-start files only for an id of a session id's shape.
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

# patrol_dead_sessions <root> [<also-live id>...] -> each id with state here and no live session. The caller names
# itself, so a claude home it cannot read never sweeps its own state.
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

# patrol_rows_out <plan> -> `<id>\t<name>\t<sid>` per row a live writer holds open (lib/fill.sh `fill_held_ids`);
# rc 2, silent, when the rows or rosters cannot be read, never "nobody is out".
patrol_rows_out() {
  local plan="${1:-}" rows
  [ -n "$plan" ] && [ -f "$plan" ] || return 2
  bionic_need units.sh units_rows || return 2
  declare -F _units_roster_libs >/dev/null 2>&1 && _units_roster_libs || return 2
  declare -F fill_held_ids >/dev/null 2>&1 || return 2
  rows="$(units_rows "$plan" 2>/dev/null)" || return 2
  fill_held_ids "$plan" "$(printf '%s\n' "$rows" | awk -F'\t' '$1 != "" { print $1 }')"
}

# patrol_transcript <sid> -> the transcript's path, or rc 1; scanned for, since the slug rule is the CLI's.
patrol_transcript() {
  local sid="${1:-}" d
  [ -n "$sid" ] || return 1
  for d in "$(transcripts_dir)"/*/; do
    [ -f "${d}${sid}.jsonl" ] && { printf '%s' "${d}${sid}.jsonl"; return 0; }
  done
  return 1
}

# One streaming pass, the records the join reads; main thread only, by hooks/session-poker.sh's rule: `isSidechain`
# not true, and no agent-id key anywhere in the entry.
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

# Counted as session-poker.sh `count_refused_dispatches` counts: a refusal only when the marker's tool_result joins an
# `Agent` tool_use (the marker is ordinary text in any file read), tested untruncated; both only from `since` (empty:
# the whole transcript; an entry with no timestamp is in).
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

# patrol_window <repo-root> <sid> -> the roster's creation instant (never its mtime, the last dispatch), or empty for
# the whole transcript.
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

# patrol_roster_state <repo-root> <sid> -> `rows=…|open=…|closed=…|present=…|path=…`: dispatches are the
# `status=intended` rows; open and closed are lib/roster.sh `roster_open_names`'s.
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
# `tick-run-<sid>.state`: `pid=` and `start=` (lib/alive.sh `alive_since`), claimed before the tick decides, removed
# as it exits. A record with no start is none, since a reused pid passes `kill -0`.
#
# _patrol_claim <holder> <root> <sid> <pid> <record> <first line> [<line>...] -> 0 the record names <pid>; 1 a live
# holder's `<pid> <start>` on stdout; 2 not written. Hard-linked in, or renamed over a dead holder's.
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
# Exits: quiet, nothing owed; refused, its reason on stderr (any other code too); wake, the owed act on stdout (2,
# the code an `asyncRewake` hook wakes on); rest, the run waits only on the person (3, no code bash uses).
WATCH_RC_QUIET=0
WATCH_RC_REFUSED=1
WATCH_RC_WAKE=2
WATCH_RC_REST=3
# The wake line's ceiling, ASCII; it is the hook's whole message.
WATCH_LINE_MAX=120
# `watch-interval:` in .bionic/config.yaml; never past the patrol period.
WATCH_INTERVAL_DEFAULT=300
WATCH_INTERVAL_MAX=1200
# The hook's `timeout` in hooks/hooks.json ends it silently, so the watcher ends first, its last pass by a margin.
WATCH_LIFE_MAX=86400
WATCH_LIFE_MARGIN=600
WATCH_PASS_MIN=900
WATCH_FAILS_WAKE=3
WATCH_WITNESS_LIMIT=600

# WIDTH wakes from this pass in a row.
WATCH_WIDTH_PASSES=2

# watch_wake_line <tick print file> [<told restart>] [<room_n>] -> one ASCII line of at most WATCH_LINE_MAX, or rc 1. Only
# lines asking an act wake, in `order`: the lead kind with its subjects and act, then `; also` the rest; a told restart is not.
# With BIONIC_WATCH_KEYS set, a second line keys each act `<KIND>:<subjects>` whole: the cut shortens only what is shown.
watch_wake_line() {
  [ -f "${1:-}" ] || return 1
  local line
  line="$(LC_ALL=C awk -v em="—" -v ar="→" -v max="$WATCH_LINE_MAX" -v told="${2:-}" -v room="${3:-0}" -v rooms="$WATCH_WIDTH_PASSES" "$_LINE_FIELDS_AWK"'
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
      if (substr(s, 1, index(s, " changed after ") - 1) "|" r != told) mark("restart")
      next
    }
    $2 == "GOAL" { add("GOAL", $3); next }
    $2 ~ /^(GONE[?]?|DUPLICATE-SESSION|DUPLICATE-START|NOT-LANDED|RETURNED|LANDED|DUE)$/ { add($2, $3); next }
    $2 == "NOTIFY" && $4 == "quieter" {
      s = $0
      while (match(s, /[^ ;]+: no line for [0-9]+s against cadence [0-9]+s [(]/)) {
        r = substr(s, RSTART, RLENGTH); q[substr(r, 1, index(r, ": ") - 1)] = 1; s = substr(s, RSTART + RLENGTH)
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
    $2 == "WIDTH" && room + 0 >= rooms {
      n = split($3, w, ","); for (i = 1; i <= n; i++) add("WIDTH", w[i])
      wf = substr($0, index($0, em) + length(em) + 1); sub(/waits on a run/, "on a run", wf)
      while (i = index(wf, ar)) wf = substr(wf, 1, i - 1) ">" substr(wf, i + length(ar))
      next
    }
    $2 == "RECONCILE" { mark("RECONCILE"); next }
    END {
      if ("FILL" in seen && fill != "") { n = split(fill, w, " "); for (i = 1; i <= n; i++) add("FILL", w[i]) }
      if ("NOTIFY" in seen && rows != "") {
        n = split(rows, w, ","); nq = 0; nd = 0
        for (i = 1; i <= n; i++) { add("NOTIFY", w[i]); nq += (w[i] in q); nd += (index(dur, "; " w[i] ": ") > 0) }
        if (nq) why = "quiet past its cadence"; else if (nd) why = "past its duration"
      }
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
      act["DUE"] = "start it: session-poker.sh regression-run --detach --for <row>"
      act["LANDED"] = "mark its task completed: TaskUpdate, then TaskList"
      act["FILL"] = "ready with room: dispatch each row now"
      act["WIDTH"] = "split, reorder or width --why: " wf
      act["RECONCILE"] = "TaskList and bring the task list in line with the plan"
      k = split("GATE restart GOAL DUPLICATE-SESSION DUPLICATE-START GONE? GONE NOTIFY STANDDOWN LOAD RETURNED NOT-LANDED DUE LANDED FILL WIDTH RECONCILE", order, " ")
      lead = ""; tail = ""; keys = ""
      for (i = 1; i <= k; i++) {
        if (!(order[i] in seen)) continue
        s = subj[order[i]]; gsub(/ /, ",", s); keys = keys (keys == "" ? "" : " ") order[i] ":" s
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
      if (ENVIRON["BIONIC_WATCH_KEYS"] != "") print keys
    }' "$1" 2>/dev/null)"
  [ -n "$line" ] || return 1
  printf '%s\n' "$line"
}

# ─── THE WATCH RECORD ───
#
# `watch-<sid>.state`, written only by hooks/watch.sh, `key=value` lines: `state=watching` `pid=` `start=`
# (alive_since) [`wait=person`]; `state=resting` `why=<woke|limit|cleared|lost|killed>`; `at=<ISO>`; `told=<the restart
# woken for>`; `lost=<the pid of a watcher that died unsaid>`; `said=<the lost pid the turn-end wall said>`;
# `owed=` `owed_at=` `owed_n=` an act; `fails=<n>`; `room_n=` (watch_room_count). A killed watcher leaves `watching` over a dead pid, read `stopped`.
# The record is the lock: claimed before the first pass, asked (`watch_holds`) before each; `told=`, `lost=`, `said=`, `owed*=`, `fails=`, `room_n=` carry over.
watch_record_path() {  # <root> <sid> -> path
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  case "$2" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/watch-%s.state' "$1" "$2"
}

_watch_read() {  # <record> -> the _WR_ fields; rc 1 when no record
  local l nl=$'\n'
  _WR_STATE=''; _WR_PID=''; _WR_START=''; _WR_WHY=''; _WR_AT=''; _WR_TOLD=''; _WR_LOST=''; _WR_SAID=''; _WR_WAIT=''
  _WR_OWED=''; _WR_FAILS=''; _WR_ROOM_N=''
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  while IFS= read -r l; do
    case "$l" in
      state=*) _WR_STATE="${l#state=}" ;; pid=*) _WR_PID="${l#pid=}" ;; start=*) _WR_START="${l#start=}" ;;
      why=*) _WR_WHY="${l#why=}" ;; at=*) _WR_AT="${l#at=}" ;; told=*) _WR_TOLD="${l#told=}" ;;
      lost=*) _WR_LOST="${l#lost=}" ;; said=*) _WR_SAID="${l#said=}" ;; wait=*) _WR_WAIT="${l#wait=}" ;;
      owed=*) _WR_OWED="$_WR_OWED${_WR_OWED:+$nl}${l#owed=}" ;;
      owed_at=*|owed_n=*) [ -z "$_WR_OWED" ] || _WR_OWED="$_WR_OWED ${l#*=}" ;;
      fails=*) _WR_FAILS="${l#fails=}" ;;
      room_n=*) _WR_ROOM_N="${l#room_n=}" ;;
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

# watch_state <root> <sid> -> `watching <pid> <start>`, `stopped <pid>`, or `resting <why>`; rc 1 when no record.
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

_watch_carry() {  # _WR_OWED: a line `<key> <at> <n>` an act
  local k a n
  _WC=()
  set -- told "$_WR_TOLD" lost "$_WR_LOST" said "$_WR_SAID" fails "$_WR_FAILS" room_n "$_WR_ROOM_N"
  while [ "$#" -ge 2 ]; do [ -z "$2" ] || _WC+=("$1=$2"); shift 2; done
  while read -r k a n; do [ -z "$k" ] || _WC+=("owed=$k" "owed_at=$a" "owed_n=$n"); done <<EOF
$_WR_OWED
EOF
}

# watch_claim <root> <sid> <pid> -> `_patrol_claim`'s answers, a live watcher the holder.
watch_claim() {
  local f s
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 2
  _WC=()
  if s="$(watch_state "$1" "$2")"; then
    # A watcher that died unsaid stays `lost=` until the turn-end wall says it.
    _watch_read "$f" || :
    case "$s" in stopped\ *) _WR_LOST="${s#stopped }" ;; esac
    _watch_carry
  fi
  _patrol_claim _watch_holder "$1" "$2" "${3:-}" "$f" state=watching "at=$(iso_now)" ${_WC[@]+"${_WC[@]}"}
}
_watch_holder() {  # <root> <sid> -> `<pid> <start>` while a live watcher holds the record
  local s
  s="$(watch_state "$1" "$2")" && case "$s" in watching\ *) printf '%s\n' "${s#watching }" ;; *) false ;; esac
}

# watch_holds <root> <sid> <pid> -> rc 0 while the record says <pid> is watching.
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
  [ "${4:-}" != lost ] || _WR_LOST="$3"
  _watch_carry
  _watch_write "$f" "${f%/*}/.watch-$2" "state=resting" "why=${4:-unsaid}" "at=$(iso_now)" ${_WC[@]+"${_WC[@]}"}
}

# watch_mend <root> <sid> -> watching over a dead pid rewritten `resting why=lost`; a record with no `start=` is left.
watch_mend() {
  local s
  s="$(watch_state "${1:-}" "${2:-}")" || return 1
  _watch_read "$(watch_record_path "$1" "$2")" && [ -n "$_WR_START" ] || return 1
  case "$s" in stopped\ [0-9]*) watch_rest "$1" "$2" "${s#stopped }" lost ;; *) return 1 ;; esac
}

# watch_wait <root> <sid> <pid> <person or nothing> -> `wait=` on the record <pid> holds, written only when it changes.
watch_wait() {
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1
  [ "${4:-}" != "$_WR_WAIT" ] || return 0
  _WR_WAIT="${4:-}"; _watch_keep "$1" "$2" "$3"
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
# watch_told <root> <sid> <pid> <key> -> `told=<key>`, the restart woken for.
watch_told() { watch_holds "${1:-}" "${2:-}" "${3:-}" || return 1; _WR_TOLD="${4:-}"; _watch_keep "$1" "$2" "$3"; }
_watch_keep() {  # <root> <sid> <pid> -> the watching record rewritten from the _WR_ fields
  local f
  f="$(watch_record_path "$1" "$2")" || return 1
  _watch_carry
  _watch_write "$f" "${f%/*}/.watch-$2" "state=watching" "pid=$_WR_PID" "start=$_WR_START" \
    "at=$(iso_now)" ${_WC[@]+"${_WC[@]}"} ${_WR_WAIT:+"wait=$_WR_WAIT"}
}

# watch_owed <root> <sid> <pid> <keys> <interval> -> rc 0, each act's key `<KIND>:<subjects>` stamped, if one is new or
# past its last wake plus the interval doubled per wake, to WATCH_GAP_MAX; rc 1 inside. An act not keyed leaves.
WATCH_GAP_MAX=3600
watch_owed() {
  local k o oa on at n g now keep="" stamp="" rc=1 nl=$'\n' ks=()
  watch_holds "${1:-}" "${2:-}" "${3:-}" || return 0
  now="$(date +%s)"; read -ra ks <<< "${4:-}"
  for k in ${ks[@]+"${ks[@]}"}; do
    at=-; n=0
    while read -r o oa on; do [ "$o" != "$k" ] || { at="${oa:--}"; n="${on:--}"; }; done <<EOF
$_WR_OWED
EOF
    case "$at$n$5" in *[!0-9]*) rc=0; n=0 ;; *)
      g="$5"; o="$n"
      while [ "$o" -gt 1 ] && [ "$g" -lt "$WATCH_GAP_MAX" ]; do g=$(( g * 2 )); o=$(( o - 1 )); done
      [ "$g" -le "$WATCH_GAP_MAX" ] || g="$WATCH_GAP_MAX"
      [ "$now" -lt $(( at + g )) ] || rc=0 ;;
    esac
    keep="$keep${keep:+$nl}$k $at $n"; stamp="$stamp${stamp:+$nl}$k $now $(( n + 1 ))"
  done
  [ "$rc" = 1 ] || keep="$stamp"
  [ "$keep" = "$_WR_OWED" ] || { _WR_OWED="$keep"; _watch_keep "$1" "$2" "$3"; }
  return "$rc"
}

# watch_witness <root> <sid> <pid> -> of gone <pid>: claimed, gone (no rest), `woke <at> <owed_at> <owed;...>`, or done.
watch_witness() {
  _watch_read "$(watch_record_path "${1:-}" "${2:-}")" || { echo done; return 0; }
  case "$_WR_STATE:$_WR_WHY" in
    watching:*) [ "$_WR_PID" = "${3:-}" ] && echo gone || echo claimed ;;
    resting:woke) echo "woke $_WR_AT $(printf '%s\n' "$_WR_OWED" | awk 'NF { k = k (k == "" ? "" : ";") $1; if (a == "") a = $2 }
      END { print (a == "" ? "-" : a), (k == "" ? "-" : k) }')" ;;
    resting:killed) echo gone ;;
    resting:lost) [ "$_WR_LOST" = "${3:-}" ] && echo gone || echo claimed ;;
    *) echo done ;;
  esac
}

# watch_told_key <root> <sid> -> the `told=` the session's record carries, or nothing.
watch_told_key() {
  local f
  f="$(watch_record_path "${1:-}" "${2:-}")" || return 0
  _watch_read "$f" && printf '%s' "$_WR_TOLD"
  return 0
}

# watch_lost <root> <sid> -> the pid of a watcher that died unsaid; rc 1 when none.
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

# watch_room_count <root> <sid> <tick print> -> passes in a row printing WIDTH, kept on the record (the pass is no holder).
watch_room_count() {
  local f n=0
  f="$(watch_record_path "${1:-}" "${2:-}")" && _watch_read "$f" || { echo 0; return 0; }
  case "$_WR_ROOM_N" in *[!0-9]*) _WR_ROOM_N='' ;; esac
  ! /usr/bin/grep -q '^poker: WIDTH ' "${3:-}" 2>/dev/null || n=$(( ${_WR_ROOM_N:-0} + 1 ))
  [ "$n" = "${_WR_ROOM_N:-0}" ] || _watch_set "$f" "$2" room_n "${n#0}" || :
  echo "$n"
}

# ─── WHETHER A DISPATCH IS WATCHED ───
#
# watch_verdict <root> <sid> <engaged-at ISO> <transcript> -> one line; rc 0 admits a dispatch, 1 refuses:
#   watching <pid> <start> 0 · resting <why> 0 · stopped <pid> 1 · unstarted 0, no record and no turn end since the
#   engagement · never 1, no record and a turn ended since, or unreadable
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
