# shellcheck shell=bash
# hooks/poker/roster.sh — the verbs adopt, sweep, bind, extend, hold, rule, ruling-ack, rulings and stop-run, and
# the run readers. A part of hooks/session-poker.sh, which sets every global and loads it.
#
# A run is a detached shim's (payload/scripts/booked.sh --detach): `<id>.log` (last line `rc=<n>`), `.log.pid`,
# `.log.rc` and `.log.progress.tsv` under `.bionic/tmp/runs`, and `run_*=` fields on the row --agent names. It is
# FINISHED (`run_rc`, or `<log>.rc`), RUNNING (the pid is still booked.sh with `--run-log <log>`) or LOST.

# run_find <project root> <name | run id | log path> -> RUN_* for that run; 1 when none. A name is looked up on
# every roster, the newest start winning; a run id or a log path is read off the runs directory.
run_find() {
  local repo="$1" arg="$2" rf row best="" bestrf="" s bs=""
  RUN_OUT=""; RUN_PID=""; RUN_NAME=""; RUN_ROSTER=""; RUN_ROW_RC=""; RUN_STARTED=""
  [ -n "$arg" ] || return 1
  case "$arg" in
    /*.log)
      [ -f "$arg" ] || return 1
      RUN_OUT="$arg"; RUN_NAME="$(basename "$arg" .log)" ;;
    *)
      for rf in "$repo/.bionic/tmp"/roster-*.state; do
        row="$(run_row_of "$rf" "$arg")" || continue
        [ -n "$row" ] || continue
        s="$(line_field "$row" run_started_at)"
        if [ -z "$best" ] || [ "$s" \> "$bs" ]; then best="$row"; bestrf="$rf"; bs="$s"; fi
      done
      if [ -n "$best" ]; then
        run_load_row "$best" "$bestrf" || return 1
      else
        case "$arg" in */*|.*) return 1 ;; esac
        [ -f "$repo/.bionic/tmp/runs/$arg.log" ] || return 1
        RUN_OUT="$repo/.bionic/tmp/runs/$arg.log"; RUN_NAME="$arg"
      fi ;;
  esac
  [ -n "$RUN_PID" ] || { read -r RUN_PID < "$RUN_OUT.pid"; } 2>/dev/null
  return 0
}

# run_groups <pid> -> the process groups of <pid> and every process below it, one per line: the shim runs its
# command in a group of its own (set -m), so its own group alone is not the whole run.
run_groups() {
  ps -ax -o pid= -o ppid= -o pgid= 2>/dev/null | awk -v root="$1" '
    { pp[$1] = $2; pg[$1] = $3; n[NR] = $1 }
    END {
      keep[root] = 1; changed = 1
      while (changed) { changed = 0
        for (i in n) { p = n[i]; if (!(p in keep) && (pp[p] in keep)) { keep[p] = 1; changed = 1 } } }
      for (p in keep) if (p in pg) g[pg[p]] = 1
      for (x in g) print x
    }'
}

# stop_run_request <operand> -> SR_REQ and rc 0 when the operand names a gate request: a number is its id, a
# name the one open request it holds. rc 1 none; rc 2, the ids in SR_REQS, when a name holds several.
stop_run_request() {
  local arg="$1" gd f
  SR_REQ=""; SR_REQS=""
  declare -F _gate_read >/dev/null 2>&1 && declare -F gate_dir >/dev/null 2>&1 || return 1
  gd="$(gate_dir)"
  case "$arg" in
    ''|*[!0-9]*) : ;;
    *) [ -f "$gd/requests/$arg" ] || return 1; SR_REQ="$arg"; return 0 ;;
  esac
  for f in "$gd"/requests/[0-9]*; do
    [ -f "$f" ] && [ ! -L "$f" ] || continue
    _gate_read "$f" 2>/dev/null || continue
    [ "${_R_who#*:}" = "$arg" ] || continue
    _gate_open || continue
    SR_REQS="$SR_REQS ${f##*/}"
  done
  SR_REQS="$(printf '%s\n' $SR_REQS | sort -n | tr '\n' ' ')"; SR_REQS="${SR_REQS% }"
  case "$SR_REQS" in '') return 1 ;; *' '*) return 2 ;; esac
  SR_REQ="$SR_REQS"
  return 0
}

# poker_hand <what> <why> [<key=value>...] -> one hand event in the bound open run's log; rc 1 with no such run,
# rc 2 with no reason.
poker_hand() {
  local sid
  sid="$(session_id 2>/dev/null)" || sid=""
  [ -n "$sid" ] || return 1
  resolve_run "${REPO_REAL:-$(project_root "$PWD")}" "$sid" 2>/dev/null
  [ "${POKER_RUN_OPEN:-}" = yes ] && [ -n "$POKER_RUN_PLAN" ] && [ -f "$POKER_RUN_PLAN" ] || return 1
  # This part is also sourced alone, beside libraries loaded without the loader, so a loaded writer is taken first.
  declare -F line_hand_event >/dev/null 2>&1 || bionic_need line.sh line_hand_event || return 1
  line_hand_event "$POKER_RUN_PLAN" "$@" "by=$sid"
}

# stop_run_gate <id> -> ends gate request <id>, then TERMs its holder's group (KILL after 5 s); rc 0,
# or 2 when the end could not be written. The end goes first, so the TERMed shim finds it ended. SR_MACHINE: no hand
# event.
stop_run_gate() {
  local id="$1" gd f sid who kind key state hp hs pg self what i rec="" ge
  gd="$(gate_dir)"; f="$gd/requests/$id"
  _gate_read "$f" 2>/dev/null || { die "stop-run — gate request $id cannot be read"; return 2; }
  who="${_R_who#*:}"; kind="$_R_kind"; key="${_R_key//|/ }"
  if [ -n "$_R_ended" ]; then
    say "stop-run request $id ${who:--} $kind $key — ended rc=${_R_rc:--}; nothing to stop"
    return 0
  fi
  _R_state=""; _gate_open 2>/dev/null || :
  state="$_R_state"
  hp=""; hs=""
  if _gate_alive; then hp="${_R_holder%%:*}"; hs="${_R_holder#*:}"; fi
  if [ "$SR_REPORT_ONLY" = yes ]; then
    if [ -n "$hp" ]; then what="would end it and TERM its holder's process group (pid $hp)"; else what="would end it; its holder is gone"; fi
    say "stop-run request $id ${who:--} $kind $key — $state; $what (report-only: nothing was sent)"
    return 0
  fi
  sid="$(session_id 2>/dev/null)" || sid=""; sid="${sid:-none}"
  gate_end "$id" 143 --by "$sid" --why "${SR_WHY:--}" 2>/dev/null; ge=$?
  if [ "$ge" -ne 0 ]; then
    die "stop-run — gate request $id could not be ended (the gate's store or lock); nothing was sent"
    return 2
  fi
  what="its holder is gone, so nothing was sent"
  if [ -n "$hp" ]; then
    self="$(ps -o pgid= -p $$ 2>/dev/null | tr -d ' ')"
    pg="$(ps -o pgid= -p "$hp" 2>/dev/null | tr -d ' ')"
    case "$pg" in ''|0|1|*[!0-9]*) pg="" ;; esac
    [ "$pg" != "$self" ] || pg=""
    if [ -n "$pg" ]; then kill -TERM -- "-$pg" 2>/dev/null || kill -TERM "$hp" 2>/dev/null
    else kill -TERM "$hp" 2>/dev/null; fi
    what="TERM"
    i=0
    while [ "$i" -lt 50 ] && _slots_live "$hp" "$hs"; do sleep 0.1; i=$((i + 1)); done
    if _slots_live "$hp" "$hs"; then
      if [ -n "$pg" ]; then kill -KILL -- "-$pg" 2>/dev/null; fi
      kill -KILL "$hp" 2>/dev/null
      what="TERM, then KILL"
    fi
    what="its holder's process group stopped ($what)"
  fi
  [ -n "${SR_MACHINE:-}" ] || poker_hand stop-run "$SR_WHY" "request=$id" "who=${_R_who//|/ }" "kind=$kind" "key=$key" 2>/dev/null \
    || rec="; no hand event was written (no bound run, or no reason)"
  say "stop-run request $id ${who:--} $kind $key — $state; ended by=$sid why=${SR_WHY:--}, $what$rec"
  return 0
}

# The last assistant text over ADOPT_TAIL_MIN (else the last), one JSON string per entry since text spans lines.
# Untrusted text bound for a terminal: control characters go, tab and newline excepted.
agent_report_tail() {  # <transcript> -> the tail on stdout, nonzero if nothing to quote
  local raw
  [ -f "$1" ] || return 1
  command -v jq >/dev/null 2>&1 || {
    printf '(report tail unavailable: jq is not on PATH)'
    return 0
  }
  raw="$(jq -r 'select(.type == "assistant")
                | ((.message.content // []) | map(select(.type == "text") | .text) | join("\n"))
                | select(length > 0)
                | @json' "$1" 2>/dev/null \
    | awk -v min="$ADOPT_TAIL_MIN" '
        { any = $0 }
        length($0) - 2 >= min { last = $0 }
        END { if (last != "") print last; else if (any != "") print any }')"
  [ -n "$raw" ] || return 1
  # C1 controls (CSI among them) are the pairs 0xC2 0x80-0x9F, which `tr` cannot name: `sed` deletes them first.
  printf '%s' "$raw" | jq -r '.' 2>/dev/null \
    | LC_ALL=C sed 's/'"$(printf '\302')"'['"$(printf '\200')"'-'"$(printf '\237')"']//g' \
    | tr -d '\000-\010\013-\037\177' | head -c "$ADOPT_TAIL_CAP"
}

# adopt_fold: the open names (`roster_open_names`) of a roster, each field the last value its rows state; the id
# off `identified`/`confirmed` rows only; the origin `adopted_from=` over `session=`, the session that dispatched.
# `|`-joined, since the shell merges two empty tab-separated fields.
adopt_fold() {  # <roster file> <ack ledger> -> name|id|type|deliverable|progress|cadence|launched_at|origin|plan|waiver|suites_source|done|lands_red|red_evidence|row|<source row: the merged list fields, row-shaped>
  # The open set and the lists go through the environment: `-v` would read a backslash in a name as an escape.
  AF_OPEN="$(roster_open_names "$1" "$2")" AF_LISTS="$ROSTER_LIST_FIELDS" AF_SCHEMA="roster-state/${ROSTER_SCHEMA_VERSION}" awk "$_LINE_FIELDS_AWK"'
    BEGIN {
      no = split(ENVIRON["AF_OPEN"], ol, "\n")
      for (i = 1; i <= no; i++) if (ol[i] != "") isopen[ol[i]] = 1
      nl = split(ENVIRON["AF_LISTS"], lf, " ")
    }
    /^roster-state\/v1\|/ {
      n = line_kv_of($0, "name"); if (n == "") next
      if (!(n in seen)) { seen[n] = 1; order[++cnt] = n }
      v = line_kv_of($0, "subagent_type"); if (v != "") stype[n] = v
      v = line_kv_of($0, "deliverable");   if (v != "") deliv[n] = v
      v = line_kv_of($0, "progress");      if (v != "") prog[n]  = v
      v = line_kv_of($0, "cadence");       if (v != "") cad[n]   = v
      v = line_kv_of($0, "launched_at");   if (v != "") launch[n] = v
      v = line_kv_of($0, "session");       if (v != "") sess[n]   = v
      v = line_kv_of($0, "adopted_from");  if (v != "") afrom[n]  = v
      # The waiver, the list fields, the done marker and the landing keys travel as the contract does.
      v = line_kv_of($0, "waiver");        if (v != "") waiv[n]   = v
      for (li = 1; li <= nl; li++) { v = line_kv_of($0, lf[li]); if (v != "") lv[n, lf[li]] = v }
      v = line_kv_of($0, "suites_source");  if (v != "") ssrc[n]   = v
      v = line_kv_of($0, "done");           if (v != "") dmark[n]  = v
      v = line_kv_of($0, "lands_red");      if (v != "") lred[n]   = v
      v = line_kv_of($0, "red_evidence");   if (v != "") revid[n]  = v
      v = line_kv_of($0, "row");            if (v != "") lrow[n]   = v
      # No plan key prints empty; an empty plan prints none.
      if (index($0, "|plan=") > 0) { plan[n] = line_kv_of($0, "plan"); hasplan[n] = 1 }
      st = line_kv_of($0, "status")
      if (st == "identified" || st == "confirmed") {
        v = line_kv_of($0, "agent_id"); if (v != "") id[n] = v
      }
      next
    }
    END {
      for (i = 1; i <= cnt; i++) {
        n = order[i]
        if (!(n in isopen)) continue
        # The source row goes last, row-shaped, so the tail of the caller read takes it whole.
        src = ENVIRON["AF_SCHEMA"]
        for (li = 1; li <= nl; li++) if ((n, lf[li]) in lv) src = src "|" lf[li] "=" lv[n, lf[li]]
        printf "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n", n, id[n], stype[n], deliv[n], prog[n], cad[n], \
               launch[n], ((n in afrom) ? afrom[n] : sess[n]), \
               ((n in hasplan) ? (plan[n] == "" ? "none" : plan[n]) : ""), waiv[n], \
               ssrc[n], dmark[n], lred[n], revid[n], lrow[n], src
      }
    }
  ' "$1" 2>/dev/null
}

# Growth of a transcript across a cadence is the evidence an agent works, an mtime alone is not. The reads
# (`adopt-read/v1|id=|size=|epoch=`) keep a week, eight per agent, in `.bionic/tmp/adopt-reads.state`.
adopt_read_baseline() {  # <reads> <id> <oldest epoch allowed> -> "<size> <epoch>" of the newest read at or before it
  [ -n "$1" ] || return 0
  printf '%s\n' "$1" | awk -v id="$2" -v lim="$3" "$_LINE_FIELDS_AWK"'
    index($0, "adopt-read/v1|") == 1 && line_kv_of($0, "id") == id {
      e = line_kv_of($0, "epoch"); z = line_kv_of($0, "size")
      if (e ~ /^[0-9]+$/ && z ~ /^[0-9]+$/ && e + 0 <= lim + 0 && e + 0 >= best + 0) { best = e; bz = z; got = 1 }
    }
    END { if (got) print bz " " best }'
}

adopt_reads_write() {  # <file> <new lines> <now epoch> -> 0 written, 1 not
  local f="$1" tmp
  [ -n "$2" ] || return 0
  tmp_dir_ok "${f%/*}" || return 1
  [ -L "$f" ] && return 1
  bionic_need root.sh bionic_new && bionic_new "$f" || return 1
  tmp="$BIONIC_NEW"
  { [ -f "$f" ] && cat "$f"; printf '%s\n' "$2"; } 2>/dev/null | awk -v now="$3" "$_LINE_FIELDS_AWK"'
    index($0, "adopt-read/v1|") == 1 {
      id = line_kv_of($0, "id"); e = line_kv_of($0, "epoch")
      if (id == "" || e !~ /^[0-9]+$/ || e + 0 < now - 604800) next
      k = ++c[id]; r[id, k] = $0; if (!(id in seen)) { seen[id] = 1; ids[++n] = id }
    }
    END { for (i = 1; i <= n; i++) { id = ids[i]; for (k = (c[id] > 8 ? c[id] - 7 : 1); k <= c[id]; k++) print r[id, k] } }' \
    >| "$tmp" 2>/dev/null && mv -f "$tmp" "$f" 2>/dev/null && return 0
  rm -f "$tmp" 2>/dev/null
  return 1
}

# A handoff is STALE once the plan has a dispatch after it (an agent it never saw). The handoff is the file
# `handoff_pointer_of` names, its instant the file's own.
handoff_instant_pick() {  # stdin: a handoff's lines -> its `instant:` ISO, else the first ISO `written:`, empty when neither
  awk -v re="$_HANDOFF_ISO_RE" '$0 ~ re { v = substr($0, index($0, ": ") + 2); if (index($0, "instant: ") == 1) { print v; got = 1; exit } if (w == "") w = v }
    END { if (!got && w != "") print w }' 2>/dev/null
}
handoff_written_at() {  # <plan file> -> the handoff's instant (the file's, through the pointer), empty when none
  local f
  f="$(handoff_pointer_of "$1")"
  [ -n "$f" ] && [ -f "$f" ] && [ ! -L "$f" ] || return 0
  handoff_instant_pick < "$f"
}

adopt_handoff_note() {  # <bound plan, raw> <repo root> <state dir>
  local plan at names="" n=0 nm la
  [ -n "$1" ] || return 0
  plan="$(adopt_abs "$1" "$2")"
  [ -f "$plan" ] && [ -r "$plan" ] || return 0
  at="$(handoff_written_at "$plan")"
  [ -n "$at" ] || return 0
  while IFS="$(printf '\t')" read -r nm la; do
    [ -n "$nm" ] || continue
    names="${names:+$names, }$nm"; n=$((n + 1))
  done <<EOF
$(handoff_dispatches_since "$1" "$3" "$at")
EOF
  if [ "$n" -eq 0 ]; then
    say "handoff written $at — current: no dispatch of this plan since"
  else
    say "handoff written $at — STALE: $n dispatch(es) of this plan since ($(clean "$names")); rewrite it: bash ${HOOK_DIR}/session-poker.sh handoff"
  fi
}

# adopt_write_row appends the row the stop gates take ownership from: `status=identified`, the transcript id,
# `teammate_id=` (the launching session's `<name>@session-<id8>`), `adopted_from=` and `plan=` the adopter's
# binding. One O_APPEND `printf`, no lock. An id already adopted here is left alone; no id, no row.
adopt_write_row() {  # <roster file> <sid> <name> <id> <type> <deliverable> <progress> <cadence> <launched> <from-sid> <teammate address> <plan|none> <waiver> [<source row> [<suites_source> [<done> [<lands_red> <red_evidence> <row>]]]] -> 0 written/already there (ADOPT_WROTE yes/no), 1 not
  local f="$1" sid="$2" name="$3" id="$4" typ="$5" deliv="$6" prog="$7" cad="$8"
  local launch="$9" osid="${10}" addr="${11}" plan="${12:-none}" waiver="${13:-}" d
  local src="${14:-}" ssrc="${15:-}" dmark="${16:-}"
  local lred="${17:-}" revid="${18:-}" lrow="${19:-}"
  local -a RR_ARGS
  local ROW=""
  local -a LIST_FIELDS_ARGS
  local lf
  [ -n "$id" ] || return 1
  [ -n "$sid" ] || return 1
  d="${f%/*}"
  tmp_dir_ok "$d" || return 1
  [ -L "$f" ] && return 1
  ADOPT_WROTE=no
  if [ -f "$f" ] && awk -v k="|agent_id=${id}|" '
        index($0, k) > 0 && index($0, "|adopted_from=") > 0 { found = 1 }
        END { exit !found }' "$f" 2>/dev/null; then
    return 0
  fi
  # A name live under another id is written under `fill_name`'s `-r<n>` name.
  local ROSTER_FILE="$f"
  if [ -n "$(live_ids_of_name "$name")" ]; then
    local renamed
    renamed="$(fill_name "$f" "$name")"
    if [ -n "$renamed" ] && [ "$renamed" != "$name" ]; then
      echo "adopt: '${name}' is already live on this session's roster — writing this row as '${renamed}'" >&2
      name="$renamed"
    fi
  fi
  mkdir -p "$d" 2>/dev/null || return 1
  if [ ! -e "$f" ]; then
    roster_header >> "$f" 2>/dev/null && chmod 600 "$f" 2>/dev/null
  fi
  # Every value goes through `clean`: a `|` or newline would forge a field. A list field passes whole, its name
  # given to `clean`. `files=`, `suites_allowed=` and `suites_source=` go as a group, only when the source had it:
  # an empty budget and no budget key are different rows.
  LIST_FIELDS_ARGS=()
  for lf in $ROSTER_LIST_FIELDS; do
    if row_has_key "$src" "$lf"; then
      LIST_FIELDS_ARGS+=("$lf=$(clean "$(line_field "$src" "$lf")" "$lf")")
    fi
  done
  if [ -n "$ssrc" ] || row_has_key "$src" files || row_has_key "$src" suites_allowed; then
    row_has_key "$src" files || LIST_FIELDS_ARGS+=("files=")
    row_has_key "$src" suites_allowed || LIST_FIELDS_ARGS+=("suites_allowed=")
    LIST_FIELDS_ARGS+=("suites_source=$(clean "$ssrc")")
  fi
  # Empty fields are named: an omitted key and an empty one differ to a by-key reader.
  RR_ARGS=(
    status=identified
    "session=$(clean "$sid")"
    "name=$(clean "$name")"
    "agent_id=$(clean "$id")"
    "launched_at=$(clean "$launch")"
    "subagent_type=$(clean "$typ")"
    model=
    "deliverable=$(clean "$deliv")"
    source=adopted
    duration=
    "progress=$(clean "$prog")"
    "cadence=$(clean "$cad")"
    absent=
    "waiver=$(clean "$waiver")"
    ${LIST_FIELDS_ARGS[@]+"${LIST_FIELDS_ARGS[@]}"}
    ${dmark:+"done=$(clean "$dmark")"}
    "teammate_id=$(clean "$addr")"
    "adopted_from=$(clean "$osid")"
    tool_use_id=
    "plan=$(clean "$plan")"
    ${lred:+"lands_red=$(clean "$lred")"}
    ${revid:+"red_evidence=$(clean "$revid")"}
    ${lrow:+"row=$(clean "$lrow")"}
  )
  ROW="$(roster_row "${RR_ARGS[@]}")" || return 1
  [ -n "$ROW" ] || return 1
  printf '%s\n' "$ROW" >> "$f" 2>/dev/null || return 1
  ADOPT_WROTE=yes
  return 0
}

# adopt_copy_marker copies a name's latest landing marker verbatim, once, so hooks/session-start.sh `open_rows`
# reads the same on the successor; it computes no verdict.
adopt_copy_marker() {  # <source roster> <own roster> <name> -> 0 copied/already there, 1 nothing to copy
  local src="$1" own="$2" name="$3" line
  [ -n "$name" ] && [ -f "$src" ] && [ ! -L "$src" ] || return 1
  line="$(grep "^${SWEPT_SCHEMA}|" "$src" 2>/dev/null | grep -F "|name=${name}|" | tail -1)"
  [ -n "$line" ] || return 1
  grep -qF "$line" "$own" 2>/dev/null && return 0
  [ -f "$own" ] && [ ! -L "$own" ] || return 1
  printf '%s\n' "$line" >> "$own" 2>/dev/null || return 1
  return 0
}

# `adopt` lets a session act on agents a predecessor dispatched: a `/clear` loses the agent id, but the id stays
# on the predecessor's row. It prints each open row of another roster with its id, addresses and a verdict from
# disk, and writes only adopted rows to this session's roster, which every stop wall asks; this session's own rows
# are never adopted.

  poker_verb_adopt() {
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "adopt answers 'what did the OTHER sessions launch here', and without this session's"
      die "own key it cannot tell their rows from ours."
      exit 3
    fi

    # An unengaged session is not bionic's: one line, exit 0, nothing read.
    # [WALL: tests/session-poker.test.sh]
    if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
      say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
      exit 0
    fi

    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    ADOPT_DIR="$REPO_REAL/.bionic/tmp"
    # The one file this verb writes.
    ADOPT_OWN_ROSTER="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    ADOPT_ROWS=0
    ADOPT_SESSIONS=0
    ADOPT_NOW="$(now_epoch)"

    # A bound caller adopts rows of its own plan and lists the rest; an unbound one adopts all. The raw
    # binding: a session owns what it dispatched under a plan since closed.
    ADOPT_OWN_PLAN="$(session_plan "$REPO_REAL" "$SESSION_ID")" || ADOPT_OWN_PLAN=""
    ADOPT_OWN_KEY=""
    [ -n "$ADOPT_OWN_PLAN" ] && ADOPT_OWN_KEY="$(adopt_plan_key "$ADOPT_OWN_PLAN")"
    # A bound run reads only the rosters of its own bind events' sessions.
    ADOPT_LINEAGE=""
    if [ -n "$ADOPT_OWN_KEY" ]; then
      ADOPT_OWN_ABS="$(adopt_abs "$ADOPT_OWN_PLAN" "$REPO_REAL")"
      ADOPT_LINEAGE="$(run_bind_lineage "$ADOPT_OWN_ABS" "$SESSION_ID")"
    fi
    ADOPT_ADOPTED=0
    ADOPT_LISTED=0
    ADOPT_CLOSED=0
    ADOPT_UNREADABLE=0
    ADOPT_DUPES=0
    ADOPT_LAST_PART=""
    # An agent adopted N times has a row on N rosters, and is offered once.
    ADOPT_SEEN_IDS="|"
    ADOPT_LIVE_IDS="$(patrol_live_session_ids)"
    ADOPT_LIVE_IDS="${ADOPT_LIVE_IDS}${ADOPT_LIVE_IDS:+
}${SESSION_ID}"
    ADOPT_WINDOW="$(poker_interval_seconds 2>/dev/null)"
    case "$ADOPT_WINDOW" in ''|*[!0-9]*) ADOPT_WINDOW="$(parse_seconds "$POKER_INTERVAL_DEFAULT" 2>/dev/null)" ;; esac
    case "$ADOPT_WINDOW" in ''|*[!0-9]*) ADOPT_WINDOW=1200 ;; esac

    # The evidence: the newest ListAgents answer less later TaskStops, transcript growth, and the sweeper's
    # completion signal, the one source of LANDED.
    ADOPT_SWEEPER="$HOOK_DIR/session-sweeper.sh"
    ADOPT_PANEL_RC=4; ADOPT_PANEL=""
    ADOPT_TR="$(session_transcript "$SESSION_ID")" || ADOPT_TR=""
    if [ -n "$ADOPT_TR" ]; then
      _la_ensure "$ADOPT_TR" 2>/dev/null; ADOPT_PANEL_RC=$?
      if [ "$ADOPT_PANEL_RC" -eq 0 ]; then
        ADOPT_PANEL="$(printf '%s\n' "$_LA_CACHE_OUT" | ADOPT_GONE="$(live_agents_since_answer "$ADOPT_TR" 2>/dev/null \
          | awk -F'\t' '$1 == "stopped" { print $2 }')" awk -F'|' '
            BEGIN { n = split(ENVIRON["ADOPT_GONE"], g, "\n"); for (i = 1; i <= n; i++) if (g[i] != "") gone[g[i]] = 1 }
            $1 != "" && !($1 in gone) { print $1 "|" $3 }')"
      fi
    fi
    ADOPT_READS_FILE="$ADOPT_DIR/adopt-reads.state"
    ADOPT_READS_OLD=""
    [ -f "$ADOPT_READS_FILE" ] && [ ! -L "$ADOPT_READS_FILE" ] && ADOPT_READS_OLD="$(cat "$ADOPT_READS_FILE" 2>/dev/null)"
    ADOPT_READS_NEW=""
    roster_closure_begin "$ADOPT_DIR" "$ADOPT_LIVE_IDS" "$ADOPT_WINDOW" "$ADOPT_NOW"
    adopt_handoff_note "$ADOPT_OWN_PLAN" "$REPO_REAL" "$ADOPT_DIR"
    # An acked reader named on an `active` row of the bound plan stays open: its reading is not registered.
    ADOPT_ACTIVE=""
    [ -z "$ADOPT_OWN_PLAN" ] || ADOPT_ACTIVE="$(units_rows "$(adopt_abs "$ADOPT_OWN_PLAN" "$REPO_REAL")" 2>/dev/null \
      | awk -F'\t' '$10 == "active" && $5 ~ /[A-Za-z0-9]/ { print $5 }')"

    # Every other roster with its ledger, on fd 3 so nothing in the body eats it.
    while IFS=$'\t' read -r OSID ADOPT_RF ADOPT_LEDGER <&3; do
      [ -n "$OSID" ] || continue
      # Newline-bounded, so a session id that prefixes another is not taken for it.
      if [ -n "$ADOPT_OWN_KEY" ]; then
        case "
$ADOPT_LINEAGE
" in *"
$OSID
"*) ;; *) continue ;; esac
      fi
      ADOPT_OUT="$(adopt_fold "$ADOPT_RF" "$ADOPT_LEDGER")"
      if [ -n "$ADOPT_ACTIVE" ]; then
        # The fold with no acks, kept to the active readers the open fold left out.
        while IFS= read -r ADOPT_AR; do
          ADOPT_AR_N="${ADOPT_AR%%|*}"; ADOPT_AR_T="${ADOPT_AR#*|*|}"; ADOPT_AR_T="${ADOPT_AR_T%%|*}"
          [ -n "$ADOPT_AR_N" ] && role_is_readonly "$ADOPT_AR_T" || continue
          case "
$ADOPT_ACTIVE
" in *"
$ADOPT_AR_N
"*) ;; *) continue ;; esac
          case "
$ADOPT_OUT" in *"
$ADOPT_AR_N|"*) continue ;; esac
          ADOPT_AR_P="$(printf '%s' "$ADOPT_AR" | cut -d'|' -f9)"
          [ -n "$ADOPT_OWN_KEY" ] && [ "$(adopt_plan_key "$ADOPT_AR_P")" = "$ADOPT_OWN_KEY" ] || continue
          ADOPT_OUT="${ADOPT_OUT}${ADOPT_OUT:+
}${ADOPT_AR}"
        done <<ADOPT_READERS
$(adopt_fold "$ADOPT_RF" "")
ADOPT_READERS
      fi
      [ -n "$ADOPT_OUT" ] || continue
      # A session is counted when it contributes an open row, not when it is read.
      ADOPT_SESSION_COUNTED=no

      OSUB="$(session_subagent_dir "$OSID")" || OSUB=""
      ADOPT_VERDICTS=""; ADOPT_VERDICTS_READ=no

      while IFS='|' read -r RNAME RID RTYPE RDELIV RPROG RCAD RLAUNCH RORIG RPLAN RWAIVER \
                            RSSRC RDONE RLRED RREVID RLROW RSRC; do
        [ -n "$RNAME" ] || continue
        RSALLOW="$(line_field "$RSRC" suites_allowed)"
        RREX="$(line_field "$RSRC" re_executes)"

        # Closure comes before the partition, our own rows included; an unreadable plan (2) is never adopted
        # nor counted closed.
        ADOPT_ROW_CLOSED=no
        ADOPT_ROW_UNREADABLE=""
        roster_row_open "$OSID" "$RNAME" "$RID" "$RLAUNCH" "$RPLAN"
        case $? in
          1) ADOPT_ROW_CLOSED=yes ;;
          2) ADOPT_ROW_UNREADABLE="$ROSTER_ROW_WHY" ;;
        esac
        if [ "$ADOPT_ROW_CLOSED" = yes ]; then
          ADOPT_CLOSED=$((ADOPT_CLOSED + 1))
          continue
        fi

        # One id, one offer; an empty id is never deduped.
        if [ -n "$RID" ]; then
          case "$ADOPT_SEEN_IDS" in
            *"|${RID}|"*) ADOPT_DUPES=$((ADOPT_DUPES + 1)); continue ;;
          esac
          ADOPT_SEEN_IDS="${ADOPT_SEEN_IDS}${RID}|"
        fi

        if [ "$ADOPT_SESSION_COUNTED" = no ]; then
          ADOPT_SESSIONS=$((ADOPT_SESSIONS + 1))
          ADOPT_SESSION_COUNTED=yes
        fi
        ADOPT_ROWS=$((ADOPT_ROWS + 1))

        # The launching session's eight, never ours: the teammate table keys on the session that dispatched.
        ADOPT_ADDR_SID="${RORIG:-$OSID}"
        ADOPT_ADDR=""
        [ -n "$RID" ] \
          && ADOPT_ADDR="$(clean "$RNAME")@session-$(printf '%s' "$ADOPT_ADDR_SID" | cut -c1-8)"

        RDELIV_ABS="$(adopt_abs "$RDELIV" "$REPO_REAL")"
        DELIV_PRESENT=no
        [ -n "$RDELIV_ABS" ] && [ -e "$RDELIV_ABS" ] && DELIV_PRESENT=yes

        RPROG_ABS="$(adopt_abs "$RPROG" "$REPO_REAL")"
        PROG_AGE=""
        PROG_MTIME=0
        if [ -n "$RPROG_ABS" ] && [ -f "$RPROG_ABS" ]; then
          PROG_MTIME="$(file_mtime "$RPROG_ABS" || echo 0)"
          PROG_AGE=$(( ADOPT_NOW - PROG_MTIME ))
        fi
        CAD_S="$(parse_seconds "$RCAD")" || CAD_S=""

        # The newest transcript copy in any session, as `row_quiet` reads it.
        TX=""
        TX_PRESENT=no
        TX_AGE=""
        TX_MTIME=0
        if [ -n "$RID" ]; then
          TX_PROJ="$(agent_project_dir_for "$SESSION_ID")" || TX_PROJ=""
          [ -n "$TX_PROJ" ] || TX_PROJ="$(agent_project_dir_for "$OSID")" || TX_PROJ=""
          TX=""
          [ -n "$TX_PROJ" ] && { TX="$(agent_log_newest "$RID" "$TX_PROJ")" || TX=""; }
          if [ -n "$TX" ]; then
            TX_PRESENT=yes
            TX_MTIME="$(file_mtime "$TX" || echo 0)"
            TX_AGE=$(( ADOPT_NOW - TX_MTIME ))
          elif [ -n "$OSUB" ]; then
            # No transcript yet: the launcher's path, where it will land.
            TX="$OSUB/agent-${RID}.jsonl"
          else
            # No slug: a glob of where to look, never a path that reads as a fact.
            TX="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/*/${OSID}/subagents/agent-${RID}.jsonl"
          fi
        fi

        # LIVE is `observe_class`, as the stop gates ask it, its inputs set by hand: `observe_agent` would
        # resolve against this roster. Delivery is asked below.
        LIVE=no
        OBS_DELIV_STATE=none
        OBS_PROGRESS_STATE=unnamed; OBS_PROGRESS_AGE=0
        OBS_LOG_MTIME=0; OBS_LOG_AGE=0
        OBS_CADENCE_S="${CAD_S:-$OBSERVE_CADENCE_DEFAULT_S}"
        if [ -n "$PROG_AGE" ]; then
          OBS_PROGRESS_STATE=present; OBS_PROGRESS_AGE="$PROG_AGE"
        fi
        if [ -n "$TX_AGE" ]; then
          OBS_LOG_MTIME="$TX_MTIME"; OBS_LOG_AGE="$TX_AGE"
        fi
        [ "$(observe_class)" = alive ] && LIVE=yes

        # Reported: the sweeper reads MET with `said=`; asked once per roster.
        REPORTED=no
        if [ -n "$RID" ] && [ "$DELIV_PRESENT" = yes ]; then
          if [ "$ADOPT_VERDICTS_READ" = no ]; then
            ADOPT_VERDICTS_READ=yes
            [ -f "$ADOPT_SWEEPER" ] && ADOPT_VERDICTS="$( cd "$REPO_REAL" 2>/dev/null \
              && CLAUDE_CODE_SESSION_ID="$OSID" bash "$ADOPT_SWEEPER" verdict 2>/dev/null )"
          fi
          printf '%s\n' "$ADOPT_VERDICTS" | awk -v k="|name=$(clean "$RNAME")|" \
            'index($0, "landing-verdict/v1|") == 1 && index($0, k) && index($0, "|state=MET|") && index($0, "said=") { f = 1 } END { exit !f }' \
            && REPORTED=yes
        fi
        # Reachable by name: the fresh answer lists it, with its status.
        PANEL_ST=""
        [ -n "$RID" ] && [ "$ADOPT_PANEL_RC" -eq 0 ] \
          && PANEL_ST="$(printf '%s\n' "$ADOPT_PANEL" | awk -F'|' -v n="$(clean "$RNAME")" '$1 == n { s = $2 } END { print s }')"
        # Growth against the newest kept read at least a cadence old.
        GREW=""; TX_SIZE=""; BASE_LINE=""
        if [ "$TX_PRESENT" = yes ]; then
          TX_SIZE="$(stat -f %z "$TX" 2>/dev/null || stat -c %s "$TX" 2>/dev/null)"
          case "$TX_SIZE" in ''|*[!0-9]*) TX_SIZE="" ;; esac
        fi
        if [ -n "$TX_SIZE" ]; then
          BASE_LINE="$(adopt_read_baseline "$ADOPT_READS_OLD" "$RID" $(( ADOPT_NOW - OBS_CADENCE_S )))"
          if [ -n "$BASE_LINE" ]; then
            GREW=no; [ "$TX_SIZE" -gt "${BASE_LINE%% *}" ] && GREW=yes
          fi
          ADOPT_READS_NEW="${ADOPT_READS_NEW}${ADOPT_READS_NEW:+
}${ADOPT_READS_SCHEMA}|id=${RID}|size=${TX_SIZE}|epoch=${ADOPT_NOW}"
        fi

        if [ -z "$RID" ]; then
          VERDICT=UNADDRESSABLE
        elif [ -n "$RWAIVER" ]; then
          VERDICT=WAIVED
        elif [ "$DELIV_PRESENT" = yes ] && [ "$REPORTED" = yes ]; then
          VERDICT=LANDED
        elif [ -n "$PANEL_ST" ] && [ "$PANEL_ST" != "$_LA_ROW_CLOSED_STATUS" ]; then
          VERDICT=RUNNING
        elif [ "$GREW" = yes ]; then
          VERDICT=RUNNING
        elif [ -n "$PANEL_ST" ]; then
          VERDICT=IDLE
        elif [ "$GREW" = no ]; then
          VERDICT=SILENT
        elif [ "$LIVE" = yes ]; then
          VERDICT=UNCONFIRMED
        else
          VERDICT=SILENT
        fi
        # The evidence that decided it, printed under the row.
        case "$ADOPT_PANEL_RC" in
          0) PANEL_WORDS="not on this session's fresh ListAgents answer" ;;
          *) PANEL_WORDS="this session has no fresh ListAgents answer to find it on" ;;
        esac
        case "$VERDICT" in
          LANDED)  EVIDENCE="its report is on record, beside the deliverable" ;;
          RUNNING) if [ -n "$PANEL_ST" ]; then EVIDENCE="on this session's fresh ListAgents answer, $PANEL_ST"
                   else EVIDENCE="its transcript grew from ${BASE_LINE%% *} to $TX_SIZE bytes since a read $(( ADOPT_NOW - ${BASE_LINE##* } ))s ago"; fi ;;
          IDLE)    EVIDENCE="on this session's fresh ListAgents answer, idle: it finished its turn with no report on record — message it" ;;
          UNCONFIRMED) EVIDENCE="written within its cadence, but $PANEL_WORDS and no read a cadence old to compare — run ListAgents, or adopt again after ${OBS_CADENCE_S}s" ;;
          SILENT)  if [ "$GREW" = no ]; then EVIDENCE="no growth since a read $(( ADOPT_NOW - ${BASE_LINE##* } ))s ago, and $PANEL_WORDS"
                   else EVIDENCE="nothing written within its cadence, and $PANEL_WORDS"; fi ;;
          *)       EVIDENCE="" ;;
        esac

        # `plan=none` names no run: unattributed, not another run.
        if [ -n "$ADOPT_ROW_UNREADABLE" ]; then
          PARTITION=unreadable
        elif [ -z "$ADOPT_OWN_KEY" ]; then
          PARTITION=all
        elif [ -z "$RPLAN" ] || [ "$RPLAN" = none ]; then
          PARTITION=unattributed
        elif [ "$(adopt_plan_key "$RPLAN")" = "$ADOPT_OWN_KEY" ]; then
          PARTITION=own
        else
          PARTITION=other
        fi
        case "$PARTITION" in
          own|all)    ADOPT_ADOPTED=$((ADOPT_ADOPTED + 1)) ;;
          unreadable) ADOPT_UNREADABLE=$((ADOPT_UNREADABLE + 1)) ;;
          *)          ADOPT_LISTED=$((ADOPT_LISTED + 1)) ;;
        esac

        # A heading at each change of partition.
        if [ "$PARTITION" != "$ADOPT_LAST_PART" ]; then
          case "$PARTITION" in
            other)        say "other runs in this root — listed, never adopted" ;;
            unattributed) say "unattributed rows (pre-wave rosters) — listed, never adopted" ;;
            unreadable)   say "UNREADABLE — rows whose plan is there and cannot be read — listed, never adopted, never counted closed" ;;
          esac
        fi
        ADOPT_LAST_PART="$PARTITION"

        # `plan=` and `partition=` trail, for readers that count fields.
        printf '%s|at=%s|session=%s|from=%s|name=%s|verdict=%s|agent_id=%s|address=%s|subagent_type=%s|deliverable=%s|deliverable_present=%s|progress=%s|progress_age=%s|cadence=%s|transcript=%s|transcript_present=%s|transcript_age=%s|plan=%s|partition=%s\n' \
          "$ADOPT_SCHEMA" "$(iso_now)" "$SESSION_ID" "$OSID" "$(clean "$RNAME")" "$VERDICT" \
          "$RID" "$ADOPT_ADDR" "$(clean "$RTYPE")" "$(clean "$RDELIV_ABS")" "$DELIV_PRESENT" \
          "$(clean "$RPROG_ABS")" "${PROG_AGE:-unknown}" "${CAD_S:-unknown}" \
          "$(clean "$TX")" "$TX_PRESENT" "${TX_AGE:-unknown}" \
          "$(clean "${RPLAN:-none}")" "$PARTITION"

        # Written before printed: the row makes the stop address true, so a failed write prints none.
        ROW_JOURNALLED=no
        ROW_LISTED_ONLY=no
        case "$PARTITION" in
          own|all)
            if [ -n "$RID" ] && [ "$ADOPT_REPORT_ONLY" = yes ]; then
              ROW_JOURNALLED=yes
            elif [ -n "$RID" ]; then
              if adopt_write_row "$ADOPT_OWN_ROSTER" "$SESSION_ID" "$RNAME" "$RID" "$RTYPE" \
                   "$RDELIV" "$RPROG" "$RCAD" "$RLAUNCH" "$OSID" "$ADOPT_ADDR" \
                   "${ADOPT_OWN_PLAN:-none}" "$RWAIVER" \
                   "$RSRC" "$RSSRC" "$RDONE" "$RLRED" "$RREVID" "$RLROW"; then
                ROW_JOURNALLED=yes
                # A first adoption is an act by hand.
                [ "$ADOPT_WROTE" = no ] || poker_hand adopt "${ADOPT_WHY:-the session $OSID was cleared and this session took over its agents}" \
                  "name=$(clean "$RNAME")" "agent=$RID" "from=$OSID" 2>/dev/null || :
                adopt_copy_marker "$ADOPT_RF" "$ADOPT_OWN_ROSTER" "$(clean "$RNAME")"
                ruling_adopt "$ADOPT_RF" "$ADOPT_OWN_ROSTER" "$(clean "$RNAME")" \
                  || die "WARN — a ruling for $RNAME on $ADOPT_RF could not be written to its run."
              else
                die "WARN — this row could not be journalled to $ADOPT_OWN_ROSTER; the stop gate will not treat $RNAME as ours."
              fi
            fi ;;
          *) ROW_LISTED_ONLY=yes ;;
        esac

        ADOPT_ROLE_WORD=""
        role_is_readonly "$RTYPE" && ADOPT_ROLE_WORD=" · read-only"
        say "$(clean "$RNAME") ($(clean "$RTYPE")) from session $OSID — ${VERDICT}${ADOPT_ROLE_WORD}"
        [ "$PARTITION" = unreadable ] \
          && printf '  plan        : UNREADABLE — %s is there and cannot be read\n' "$(clean "$ADOPT_ROW_UNREADABLE")"
        if [ -n "$RID" ] && [ "$ROW_JOURNALLED" = yes ]; then
          printf '  agent id    : %s\n' "$RID"
          printf '  observe     : %s (%s)\n' "$TX" \
            "$([ "$TX_PRESENT" = yes ] && echo 'on disk' || echo 'not on disk')"
          # The name, never the id: a SendMessage to a re-keyed id resumes a copy beside the original.
          printf '  message     : SendMessage to:%s\n' "$(clean "$RNAME")"
          # The bare name follows: both stop gates resolve on it, so it holds when the suffix is stale.
          printf '  stop        : TaskStop %s\n' "$ADOPT_ADDR"
          printf '                TaskStop %s — the bare name, the address that always survives\n' \
            "$(clean "$RNAME")"
        elif [ "$ROW_LISTED_ONLY" = yes ] && [ -n "$RID" ]; then
          # Listed only: the stop line, which needs ownership, says why it is missing.
          printf '  agent id    : %s\n' "$RID"
          printf '  observe     : %s (%s)\n' "$TX" \
            "$([ "$TX_PRESENT" = yes ] && echo 'on disk' || echo 'not on disk')"
          printf '  message     : SendMessage to:%s\n' "$(clean "$RNAME")"
          if [ "$PARTITION" = unreadable ]; then
            printf '  stop        : not adopted — this row'"'"'s plan cannot be read, so there is no\n'
            printf '                run to take ownership against. Restore read access and re-run adopt.\n'
          elif [ "$PARTITION" = other ]; then
            printf '  stop        : not adopted — this row belongs to another run in this root\n'
            printf '                (%s), and ownership stays with the session working it.\n' "${RPLAN:-none}"
          else
            printf '  stop        : not adopted — this row carries no plan= attribution\n'
            printf '                (a roster written before session-bound runs existed), so it\n'
            printf '                cannot be told from another run in this root.\n'
          fi
        elif [ -n "$RID" ]; then
          printf '  agent id    : %s\n' "$RID"
          printf '  observe     : %s (%s)\n' "$TX" \
            "$([ "$TX_PRESENT" = yes ] && echo 'on disk' || echo 'not on disk')"
          printf '  message     : SendMessage to:%s\n' "$(clean "$RNAME")"
          printf '  stop        : unavailable — this adoption was NOT journalled to\n'
          printf '                %s\n' "$ADOPT_OWN_ROSTER"
          printf '  cure        : both stop gates take ownership from THIS session'"'"'s roster, so\n'
          printf '                until that write lands every stop of %s is refused as\n' "$(clean "$RNAME")"
          printf '                FOREIGN. Clear that path — a symlink where the roster goes, or\n'
          printf '                a .bionic/tmp that is not a writable real directory — and re-run adopt.\n'
        else
          printf '  agent id    : (none — no identified row on that roster)\n'
          printf '  observe     : unavailable without an id\n'
          printf '  message     : unavailable without an id\n'
          printf '  stop        : unavailable without an id\n'
          printf '  cure        : the predecessor'"'"'s dispatch wall or execution recorder was dead when\n'
          printf '                this row was written — re-invoke /bionic:canonical-sdlc before\n'
          printf '                dispatching, or the same thing happens again.\n'
        fi
        printf '  launched    : %s\n' "${RLAUNCH:-unknown}"
        [ -z "$EVIDENCE" ] || printf '  evidence    : %s\n' "$EVIDENCE"
        if run_load_row "$(run_row_of "$ADOPT_RF" "$RNAME")" "$ADOPT_RF"; then
          run_read
          printf '  run         : %s\n' "$(run_state_words)"
        fi
        # Both cells: a row may carry declared runs alone.
        _AD_RUNS="$(clean "$RREX" re_executes)"
        if [ -z "$RSALLOW" ] && [ -z "$_AD_RUNS" ]; then
          printf '  budget      : none\n'
        else
          printf '  budget      : suites=%s runs=%s\n' "${RSALLOW:-none}" "${_AD_RUNS:-none}"
        fi
        printf '  deliverable : %s (%s)\n' "${RDELIV_ABS:-none declared}" \
          "$([ "$DELIV_PRESENT" = yes ] && echo 'on disk' || echo 'not on disk')"
        printf '  progress    : %s (%s)\n' "${RPROG_ABS:-none declared}" \
          "$([ -n "$PROG_AGE" ] && printf '%ss old, cadence %ss' "$PROG_AGE" "${CAD_S:-unknown}" || echo 'not on disk')"
        if [ "$TX_PRESENT" = yes ]; then
          TAIL_TEXT="$(agent_report_tail "$TX")" || TAIL_TEXT=""
          if [ -n "$TAIL_TEXT" ]; then
            printf '  report tail (last long assistant block, capped at %s chars — quote it into\n' "$ADOPT_TAIL_CAP"
            printf '  the record before acting on it; a transcript is not an artifact):\n'
            printf '%s\n' "$TAIL_TEXT" | sed 's/^/    | /'
          fi
        fi
        printf '\n'
      done <<EOF
$ADOPT_OUT
EOF
    done 3<<ADOPT_WALK
$(fill_roster_walk "$ADOPT_DIR" "$SESSION_ID")
ADOPT_WALK

    if [ "$ADOPT_REPORT_ONLY" != yes ] && ! adopt_reads_write "$ADOPT_READS_FILE" "$ADOPT_READS_NEW" "$ADOPT_NOW"; then
      die "WARN — the transcript reads could not be kept in $ADOPT_READS_FILE; the next adopt has no read to judge growth against."
    fi

    # Dropped rows are counted, so a drop is told from a walk that found nothing.
    printf '%s|at=%s|session=%s|scanned=%s|open=%s|adopted=%s|listed=%s|closed=%s|dupes=%s|unreadable=%s\n' \
      "$ADOPT_SCHEMA" "$(iso_now)" "$SESSION_ID" "$ADOPT_SESSIONS" "$ADOPT_ROWS" \
      "$ADOPT_ADOPTED" "$ADOPT_LISTED" "$ADOPT_CLOSED" "$ADOPT_DUPES" "$ADOPT_UNREADABLE"
    [ "$ADOPT_CLOSED" -gt 0 ] \
      && say "$ADOPT_CLOSED row(s) skipped: their run is closed, their session is dead and its state files are already sweepable, or an ack taken in another session closed them — there is nothing left to take over."
    [ "$ADOPT_UNREADABLE" -gt 0 ] \
      && say "$ADOPT_UNREADABLE row(s) UNREADABLE: their plan is there and cannot be read, so they are neither adopted nor counted closed — restore read access and re-run adopt."
    [ "$ADOPT_DUPES" -gt 0 ] \
      && say "$ADOPT_DUPES duplicate row(s) folded: one agent id is one agent, however many rosters carry a row for it."
    if [ "$ADOPT_ROWS" -eq 0 ]; then
      say "nothing to adopt — no other session has an open row on this project's rosters."
      exit 0
    fi
    say "$ADOPT_ROWS open row(s) from $ADOPT_SESSIONS predecessor session(s) — ledger every one BY AGENT ID before dispatching anything new."
    [ "$ADOPT_LISTED" -gt 0 ] \
      && say "$ADOPT_ADOPTED adopted onto this session's roster, $ADOPT_LISTED listed only — a row belonging to another run in this root is never adopted."
    [ "$ADOPT_REPORT_ONLY" = yes ] \
      && say "report-only: nothing was written — run 'adopt' to take these rows onto this session's roster."
    exit 1
  }

  # ---------------------------------------------------------------- sweep
  #
  # Not engagement-gated: the engaged marker is one of the files it removes, and it judges no session, only
  # files whose owners are dead. It takes no session id: the question is about the directory. Without
  # `--window`, liveness alone decides and every dead session goes in one pass; with it, a dead session whose
  # newest file is younger than the poker interval is deferred and named, that session alone.
  # Exit 0 swept (or nothing to sweep, or only deferred sessions left); 1 every session with state here is
  # live; 2 usage, or a `.bionic/tmp` it will not delete inside.
  poker_verb_sweep() {
    # This session is live by construction, added by hand so an unreadable claude home never sweeps it.
    SESSION_ID="$(session_id)" || SESSION_ID=""

    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    SWEEP_DIR="$REPO_REAL/.bionic/tmp"

    # A delete is a write: the writers' guard, `tmp_dir_ok`, refuses a linked `.bionic` or `tmp`.
    if ! tmp_dir_ok "$SWEEP_DIR"; then
      die "REFUSED — $SWEEP_DIR is not a directory this verb will delete inside."
      die "A .bionic or a tmp that is a symlink out of this repo is refused, never followed."
      exit 2
    fi
    if [ ! -d "$SWEEP_DIR" ]; then
      say "nothing to sweep — this project has no .bionic/tmp."
      exit 0
    fi

    # The live set, asked once and compared inline against the one walk of the ids below
    # (`patrol_dead_sessions` would walk them twice).
    SWEEP_LIVE_IDS="$(patrol_live_session_ids)"
    [ -z "$SESSION_ID" ] || SWEEP_LIVE_IDS="${SWEEP_LIVE_IDS}${SWEEP_LIVE_IDS:+
}${SESSION_ID}"

    # The window, read only under `--window`: the poker interval, a malformed override falling back to the
    # default so a typo never stops the pruning.
    SWEEP_WINDOW=0
    SWEEP_NOW=0
    SWEEP_STAT_GNU=no
    if [ "$SWEEP_WINDOWED" = yes ]; then
      SWEEP_WINDOW="$(poker_interval_seconds 2>/dev/null)"
      case "$SWEEP_WINDOW" in ''|*[!0-9]*) SWEEP_WINDOW="$(parse_seconds "$POKER_INTERVAL_DEFAULT" 2>/dev/null)" ;; esac
      case "$SWEEP_WINDOW" in ''|*[!0-9]*) SWEEP_WINDOW=1200 ;; esac
      SWEEP_NOW="$(now_epoch)"

      # The stat flavour, probed once with the GNU form: GNU `-f` is `--file-system`, so trying BSD first
      # would read a filesystem report as a timestamp.
      case "$(stat -c %Y /dev/null 2>/dev/null)" in
        ''|*[!0-9]*) SWEEP_STAT_GNU=no ;;
        *) SWEEP_STAT_GNU=yes ;;
      esac
    fi

    SWEEP_SCANNED=0
    SWEEP_DEAD=0
    SWEEP_KEPT=0
    SWEEP_YOUNG=0
    SWEEP_FILES=0
    SWEEP_REMOVED=0
    SWEEP_REFUSED=0

    # One pass decides and writes the report (`SWEEP_OUT`), a `?` placeholder for each file queued in
    # `SWEEP_BULK`; one `xargs -0 rm -f` deletes the queue; the placeholders are then resolved against disk.
    # Re-listing after the delete would count every dead session at zero files.
    SWEEP_OUT=""
    SWEEP_BULK=""
    # The per-start files, read once for the walk rather than globbed per class per session.
    SWEEP_PER_START="$(patrol_per_start_files "$REPO_REAL")"
    while IFS= read -r SWEEP_SID; do
      [ -n "$SWEEP_SID" ] || continue
      SWEEP_SCANNED=$((SWEEP_SCANNED + 1))

      # Live only as a whole line, so an id that prefixes a live one is not taken for it.
      case "
$SWEEP_LIVE_IDS
" in
        *"
$SWEEP_SID
"*)
          SWEEP_KEPT=$((SWEEP_KEPT + 1))
          SWEEP_OUT="${SWEEP_OUT}$SWEEP_SID — live, kept
"
          continue
          ;;
        *) ;;
      esac

      SWEEP_DEAD=$((SWEEP_DEAD + 1))
      SWEEP_SESSION_FILES="$(patrol_session_state_files "$REPO_REAL" "$SWEEP_SID" "$SWEEP_PER_START")"

      # Under `--window`, the newest mtime among this session's own files, one `xargs stat` per session.
      if [ "$SWEEP_WINDOWED" = yes ]; then
        SWEEP_NEWEST=0
        if [ -n "$SWEEP_SESSION_FILES" ]; then
          if [ "$SWEEP_STAT_GNU" = yes ]; then
            SWEEP_SESSION_MTS="$(printf '%s\n' "$SWEEP_SESSION_FILES" | tr '\n' '\0' | xargs -0 stat -c %Y 2>/dev/null)"
          else
            SWEEP_SESSION_MTS="$(printf '%s\n' "$SWEEP_SESSION_FILES" | tr '\n' '\0' | xargs -0 stat -f %m 2>/dev/null)"
          fi
          while IFS= read -r SWEEP_MT; do
            case "$SWEEP_MT" in ''|*[!0-9]*) continue ;; esac
            [ "$SWEEP_MT" -gt "$SWEEP_NEWEST" ] && SWEEP_NEWEST="$SWEEP_MT"
          done <<EOF
$SWEEP_SESSION_MTS
EOF
        fi

        # Younger than the window: this session alone is deferred. One with no readable mtime counts as old
        # enough, never deferred for ever.
        if [ "$SWEEP_NEWEST" -gt 0 ] && [ $(( SWEEP_NOW - SWEEP_NEWEST )) -lt "$SWEEP_WINDOW" ]; then
          SWEEP_YOUNG=$((SWEEP_YOUNG + 1))
          SWEEP_N=0
          while IFS= read -r SWEEP_F; do
            [ -n "$SWEEP_F" ] || continue
            SWEEP_N=$((SWEEP_N + 1))
          done <<EOF
$SWEEP_SESSION_FILES
EOF
          SWEEP_OUT="${SWEEP_OUT}$SWEEP_SID — dead, deferred ($SWEEP_N file(s) younger than the ${SWEEP_WINDOW}s window)
"
          continue
        fi
      fi

      SWEEP_N=0
      SWEEP_LINES=""
      while IFS= read -r SWEEP_F; do
        [ -n "$SWEEP_F" ] || continue
        SWEEP_FILES=$((SWEEP_FILES + 1))
        SWEEP_N=$((SWEEP_N + 1))
        if [ "$SWEEP_REPORT_ONLY" = yes ]; then
          # A link is named as a link here too, so the report matches what a sweep does.
          if [ -L "$SWEEP_F" ]; then
            SWEEP_REFUSED=$((SWEEP_REFUSED + 1))
            SWEEP_LINES="${SWEEP_LINES}  refused (symlink, left alone): $SWEEP_F
"
          else
            SWEEP_LINES="${SWEEP_LINES}  $SWEEP_F
"
          fi
          continue
        fi
        # A symlink is left alone, never followed: readers treat it as absent, and a repo must gain no delete
        # through a path it aimed. The rest is queued for the one delete.
        if [ -L "$SWEEP_F" ]; then
          SWEEP_REFUSED=$((SWEEP_REFUSED + 1))
          SWEEP_LINES="${SWEEP_LINES}  refused (symlink or not a file, left alone): $SWEEP_F
"
        else
          SWEEP_BULK="${SWEEP_BULK}${SWEEP_F}
"
          SWEEP_LINES="${SWEEP_LINES}?${SWEEP_F}
"
        fi
      done <<EOF
$SWEEP_SESSION_FILES
EOF

      SWEEP_OUT="${SWEEP_OUT}$SWEEP_SID — dead, $SWEEP_N file(s)
${SWEEP_LINES}"
    done <<EOF
$(patrol_state_session_ids "$REPO_REAL")
EOF

    # The one delete; report-only and deferred sessions queue nothing.
    if [ -n "$SWEEP_BULK" ]; then
      printf '%s' "$SWEEP_BULK" | tr '\n' '\0' | xargs -0 rm -f -- 2>/dev/null
    fi

    # Each placeholder resolves to removed, or refused when the file is still there.
    if [ -n "$SWEEP_OUT" ]; then
      SWEEP_RESOLVED=""
      while IFS= read -r SWEEP_L; do
        case "$SWEEP_L" in
          '?'*)
            SWEEP_RF="${SWEEP_L#?}"
            if [ ! -e "$SWEEP_RF" ]; then
              SWEEP_REMOVED=$((SWEEP_REMOVED + 1))
              SWEEP_RESOLVED="${SWEEP_RESOLVED}  $SWEEP_RF
"
            else
              SWEEP_REFUSED=$((SWEEP_REFUSED + 1))
              SWEEP_RESOLVED="${SWEEP_RESOLVED}  refused (symlink or not a file, left alone): $SWEEP_RF
"
            fi
            ;;
          *)
            SWEEP_RESOLVED="${SWEEP_RESOLVED}${SWEEP_L}
"
            ;;
        esac
      done <<EOF
$SWEEP_OUT
EOF
      SWEEP_OUT="$SWEEP_RESOLVED"
    fi

    printf '%s' "$SWEEP_OUT" | while IFS= read -r SWEEP_L; do
      [ -n "$SWEEP_L" ] && say "$SWEEP_L"
    done

    # `deferred=` trails: readers match the fields before it as adjacent substrings.
    printf '%s|at=%s|session=%s|mode=%s|scanned=%s|dead=%s|live=%s|files=%s|removed=%s|refused=%s|deferred=%s\n' \
      "$SWEEP_SCHEMA" "$(iso_now)" "${SESSION_ID:-none}" \
      "$([ "$SWEEP_REPORT_ONLY" = yes ] && printf 'report-only' || printf 'sweep')" \
      "$SWEEP_SCANNED" "$SWEEP_DEAD" "$SWEEP_KEPT" "$SWEEP_FILES" "$SWEEP_REMOVED" "$SWEEP_REFUSED" "$SWEEP_YOUNG"

    if [ "$SWEEP_SCANNED" -eq 0 ]; then
      say "nothing to sweep — no session-keyed state under $SWEEP_DIR."
      exit 0
    fi

    if [ "$SWEEP_DEAD" -eq 0 ]; then
      die "REFUSED — nothing swept: all $SWEEP_KEPT session(s) with state under $SWEEP_DIR are LIVE."
      die "A live session's state is its own to keep; this verb removes only what nobody can act on."
      exit 1
    fi

    # `SWEEP_DEAD` counts deferred sessions too, so an all-deferred batch is not refused as all live; the
    # summaries count the sessions acted on, `SWEEP_DEAD - SWEEP_YOUNG`.
    if [ "$SWEEP_REPORT_ONLY" = yes ]; then
      say "report-only: $SWEEP_FILES file(s) across $((SWEEP_DEAD - SWEEP_YOUNG)) dead session(s) would be deleted — nothing was written."
      [ "$SWEEP_YOUNG" -gt 0 ] \
        && say "$SWEEP_YOUNG dead session(s) deferred — their files are younger than the ${SWEEP_WINDOW}s window."
      say "run 'sweep' to delete them."
      exit 0
    fi

    say "swept $SWEEP_REMOVED file(s) across $((SWEEP_DEAD - SWEEP_YOUNG)) dead session(s); $SWEEP_KEPT live session(s) kept."
    [ "$SWEEP_YOUNG" -gt 0 ] \
      && say "$SWEEP_YOUNG dead session(s) deferred — their files are younger than the ${SWEEP_WINDOW}s window."
    [ "$SWEEP_REFUSED" -gt 0 ] \
      && say "$SWEEP_REFUSED path(s) refused and left alone — a symlink under .bionic/tmp is never followed."
    exit 0
  }

  # ---------------------------------------------------------------- bind
  #
  # `bind` declares this session's run: engagement binds only a root with one open run, so a session in a
  # root with several stays unbound until it says. Besides the governing skill's bind-on-first-write it is the
  # one way a binding changes. `bind_plan` (payload/scripts/lib/binding.sh) owns the marker and its membership
  # in `open_runs`; this verb says which refusal happened, since `bind_plan` answers only 0/1/2.
  poker_verb_bind() {
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "A binding answers for ONE session, so without the key there is nothing to write."
      exit 3
    fi

    # The engagement guard, as in `adopt`; it also refuses a symlink at the marker path before it is followed.
    if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
      say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
      exit 0
    fi

    REPO="$(project_root "$PWD")"
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2

    # The marker holds an absolute path. A relative operand is taken against the project root, else, when that
    # is no file, the docs root (session-start lists runs docs-relative); a miss names the project-root
    # spelling. Trailing slashes go first, `/` excepted, so both spellings of one file reach the same probe.
    BIND_ARG_P="$BIND_ARG"
    while [ ${#BIND_ARG_P} -gt 1 ]; do
      case "$BIND_ARG_P" in */) BIND_ARG_P="${BIND_ARG_P%/}" ;; *) break ;; esac
    done
    BIND_PATH="$(docs_path "$REPO" "$BIND_ARG_P")"

    BIND_RC=0
    bind_plan "$REPO_REAL" "$SESSION_ID" "$BIND_PATH" bind || BIND_RC=$?
    if [ "$BIND_RC" -eq 0 ]; then
      say "bound $BIND_PATH"
      # A delivered run is bound and read bound-closed: every verb keeps its closed-run refusal.
      [ "${BIND_DELIVERED:-}" != yes ] \
        || say "$BIND_PATH is delivered: this session reads it bound-closed, and no verb writes it; a cell of it is changed by an edit of the file, $PLAN_EDIT_HOW"
      # `bind_plan` appends the bind event to the run log; a failed append is said.
      case "${BIND_SESSION:-}" in
        recorded) say "session $SESSION_ID recorded in the run's log of $BIND_PATH" ;;
        failed) die "the session's bind event could not be appended to the run's log of $BIND_PATH; bind again to append it" ;;
      esac
      exit 0
    else
      if [ "$BIND_RC" -ge 2 ] && [ "${BIND_REFUSAL:-}" = record-failed ]; then
        die "REFUSED — the binding record could not be written; once the git directory of the repository is writable, run again: bash $HOOK_DIR/session-poker.sh bind $BIND_PATH"
        die "The marker names $BIND_PATH, and the record beside the seal could not be written."
        exit 2
      fi
      if [ "$BIND_RC" -ge 2 ]; then
        die "REFUSED — marker write failed"
        die "The binding was valid; the marker could not be written. Check that"
        die "$REPO_REAL/.bionic/tmp is a writable real directory."
        exit 2
      fi
      # Which refusal, from where the path is: a file in a plan directory of this root is a run not open;
      # anything else is no plan of this root.
      BIND_MARKER="$(engaged_marker_path "$REPO_REAL" "$SESSION_ID")" || BIND_MARKER=""
      BIND_DOCS="$(docs_root "$REPO_REAL")"
      # The canonicalizer `bind_plan` used; a directory that does not resolve is its own reason.
      BIND_REAL=""
      BIND_RESOLVED=yes
      BIND_REAL="$(_bind_resolve "$BIND_PATH")" || { BIND_REAL=""; BIND_RESOLVED=no; }
      if [ -n "$BIND_MARKER" ] && [ -L "$BIND_MARKER" ]; then
        BIND_WHY="marker is a symlink"
      elif [ "$BIND_RESOLVED" = no ]; then
        BIND_WHY="its directory does not resolve"
      else
        # The depth `open_runs` walks (`-maxdepth 2`): `BIND_TAIL`, the path below `plans/` or `incidents/`,
        # with two slashes or more is outside it. A `case` glob alone matches across `/`.
        BIND_TAIL=""
        case "$BIND_REAL" in
          "$BIND_DOCS"/plans/*|"$BIND_DOCS"/incidents/*)
            BIND_TAIL="${BIND_REAL#"$BIND_DOCS"/}"
            BIND_TAIL="${BIND_TAIL#*/}" ;;
        esac
        case "$BIND_TAIL" in
          ''|*/*/*)
            BIND_WHY="not a plan under this root" ;;
          *)
            if [ -f "$BIND_PATH" ]; then
              # A run that cannot be read (rc 3) is not called closed: the fold's own line is said.
              BIND_RO=0; BIND_FOLD="$(run_open "$BIND_PATH" 2>&1 >/dev/null)" || BIND_RO=$?
              BIND_WHY="not an open run"
              [ "$BIND_RO" -ne 3 ] || BIND_WHY="the run's state could not be read (its facts did not fold)${BIND_FOLD:+ — ${BIND_FOLD%%$'\n'*}}"
            else
              BIND_WHY="not a plan under this root"
            fi ;;
        esac
      fi
      die "REFUSED — $BIND_WHY: $BIND_PATH"
      die "A binding names a member of this root's OPEN-RUN SET — a plan under"
      die "$BIND_DOCS/{plans,incidents} whose run is still open. This session's binding is unchanged."
      exit 1
    fi
  }

  # `extend` re-opens a MET row: it appends a copy of the name's last row launched now, with
  # `extended=<iso> <reason>` (the reason is data, never in `claims=`, the pattern the sweeper hands to
  # `pgrep -f`). The written deliverable then predates the launch, so the sweeper's verdict (which reads the
  # last row alone) leaves MET and the name is open again. Append-only, as every roster writer.
  poker_verb_extend() {
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "An extension answers for ONE session's roster, so without the key there is nothing to write."
      exit 3
    fi

    if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
      say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
      exit 0
    fi

    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    ROSTER_FILE="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    if [ ! -f "$ROSTER_FILE" ] || [ -L "$ROSTER_FILE" ]; then
      die "REFUSED — no row named $EXTEND_NAME: this session has no roster at $ROSTER_FILE."
      exit 1
    fi

    # The last row of the name is its contract; any `roster-state/` row, the prefix `identity_args` reads, so
    # the copy and the id stamp come from one row.
    EXTEND_ROW="$(grep '^roster-state/' "$ROSTER_FILE" 2>/dev/null \
      | grep -F "|name=${EXTEND_NAME}|" | tail -1)"
    if [ -z "$EXTEND_ROW" ]; then
      die "REFUSED — no row named $EXTEND_NAME on this session's roster ($ROSTER_FILE)."
      exit 1
    fi

    EXTEND_NOW="$(iso_now)"
    # `row_copy_args`, shared with `amend`, with the launch and the reason overridden.
    row_copy_args "$EXTEND_ROW" "$SESSION_ID" drop-done
    identity_args "$ROSTER_FILE" "$EXTEND_NAME" "$EXTEND_ROW"
    EXTEND_RR_ARGS=("${ROW_COPY_ARGS[@]}")
    EXTEND_RR_ARGS+=(${POKER_ID_ARGS[@]+"${POKER_ID_ARGS[@]}"})
    EXTEND_RR_ARGS+=("launched_at=$EXTEND_NOW" "extended=$EXTEND_NOW $(clean "$EXTEND_REASON")")

    EXTEND_NEW_ROW="$(roster_row "${EXTEND_RR_ARGS[@]}")" || EXTEND_NEW_ROW=""
    if [ -z "$EXTEND_NEW_ROW" ]; then
      die "REFUSED — could not build the extended row for $EXTEND_NAME."
      exit 2
    fi
    printf '%s\n' "$EXTEND_NEW_ROW" >> "$ROSTER_FILE" 2>/dev/null || {
      die "REFUSED — could not write to $ROSTER_FILE."
      exit 2
    }
    poker_hand extend "$EXTEND_REASON" "name=$EXTEND_NAME" 2>/dev/null || :
    say "extended — $EXTEND_NAME is open again: $ROSTER_FILE"
    exit 0
  }

  # `hold` is the standing answer to a stand-down, for a finished agent kept up on purpose: a copy of the
  # name's row carrying `held=<at> <reason> fp=<fingerprint>`. While the fingerprint holds, the tick prints
  # `held <name>` and orders no stop; a new launch, a rewritten deliverable or a new completion message voids
  # it. The launch is copied, so the row stays MET.
  # With `--until <fact>` (HOLD_UNTIL) the hold is the row's: a `held` event of the run's log names the name's row and
  # the fact, and the tick owes that row nothing until the fact arrives (lib/units.sh `units_held_fact`). The row need
  # not be MET, since a writer may be held before it is done; a fact naming nothing the run holds is refused.
  # Exit 3 no session key; 0 unengaged; 1 no row of the name, or a row not MET (without --until), already closed,
  # with no plan row, or held for a fact naming nothing; 2 the event could not be written. The Bash wall refuses it
  # to a subagent.
  poker_verb_hold() {
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "A hold answers for ONE session's roster, so without the key there is nothing to write."
      exit 3
    fi
    if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
      say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
      exit 0
    fi
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    ROSTER_FILE="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    if [ ! -f "$ROSTER_FILE" ] || [ -L "$ROSTER_FILE" ]; then
      die "REFUSED — no row named $HOLD_NAME: this session has no roster at $ROSTER_FILE."
      exit 1
    fi
    HOLD_ROW="$(grep '^roster-state/' "$ROSTER_FILE" 2>/dev/null \
      | grep -F "|name=${HOLD_NAME}|" | tail -1)"
    if [ -z "$HOLD_ROW" ]; then
      die "REFUSED — no row named $HOLD_NAME on this session's roster ($ROSTER_FILE)."
      exit 1
    fi
    # The sweeper verdict, as the tick reads it: only a MET, unacked row is stood down.
    SWEEPER="$(cd "$(dirname "$0")" 2>/dev/null && pwd)/session-sweeper.sh"
    HOLD_VERDICT="$( cd "$REPO_REAL" 2>/dev/null && CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
      bash "$SWEEPER" verdict "$HOLD_NAME" 2>/dev/null | grep -F "landing-verdict/v1|" | tail -1 )"
    HOLD_STATE="$(line_field "$HOLD_VERDICT" state)"
    if [ "$(line_field "$HOLD_VERDICT" acked)" = yes ] || { [ -z "$HOLD_UNTIL" ] && [ "$HOLD_STATE" != MET ]; }; then
      die "REFUSED — $HOLD_NAME reads ${HOLD_STATE:-no verdict}$( [ "$(line_field "$HOLD_VERDICT" acked)" = yes ] && printf ', closed'); a hold answers a stand-down, and only a MET, open row is stood down."
      exit 1
    fi
    HOLD_PLAN_ROW=""
    if [ -n "$HOLD_UNTIL" ]; then
      HOLD_PLAN_ROW="$(line_field "$HOLD_ROW" row)"
      if [ -z "$HOLD_PLAN_ROW" ]; then
        die "REFUSED — $HOLD_NAME's roster row names no plan row, so there is no row to hold for $HOLD_UNTIL. Nothing was written."
        exit 1
      fi
      resolve_run "$REPO_REAL" "$SESSION_ID" 2>/dev/null
      if [ "${POKER_RUN_OPEN:-}" != yes ] || [ -z "${POKER_RUN_PLAN:-}" ] || [ ! -f "$POKER_RUN_PLAN" ]; then
        die "REFUSED — this session is bound to no open run, so no log can hold $HOLD_PLAN_ROW for $HOLD_UNTIL. Nothing was written."
        exit 1
      fi
      HOLD_FACT_RC=0
      units_held_fact "$POKER_RUN_PLAN" "$HOLD_UNTIL" "$REPO_REAL" "$(docs_root "$REPO_REAL" 2>/dev/null)" || HOLD_FACT_RC=$?
      case "$HOLD_FACT_RC" in
        2) die "REFUSED — $HOLD_UNTIL names nothing this run holds: no row of the plan's Tasks table, or no decision of its register. Nothing was written."; exit 1 ;;
        3) die "REFUSED — the run's facts cannot be read, so $HOLD_UNTIL cannot be checked. Nothing was written."; exit 2 ;;
      esac
    fi
    HOLD_TR="$(session_transcript "$SESSION_ID")" || HOLD_TR=""
    HOLD_FP="$(hold_fingerprint "$HOLD_ROW" "$REPO_REAL" "$HOLD_TR")"
    HOLD_NOW="$(iso_now)"
    row_copy_args "$HOLD_ROW" "$SESSION_ID"
    identity_args "$ROSTER_FILE" "$HOLD_NAME" "$HOLD_ROW"
    HOLD_RR_ARGS=("${ROW_COPY_ARGS[@]}")
    HOLD_RR_ARGS+=(${POKER_ID_ARGS[@]+"${POKER_ID_ARGS[@]}"})
    HOLD_RR_ARGS+=("held=$HOLD_NOW $(clean "$HOLD_REASON") fp=$HOLD_FP")
    HOLD_NEW_ROW="$(roster_row "${HOLD_RR_ARGS[@]}")" || HOLD_NEW_ROW=""
    if [ -z "$HOLD_NEW_ROW" ]; then
      die "REFUSED — could not build the held row for $HOLD_NAME."
      exit 2
    fi
    printf '%s\n' "$HOLD_NEW_ROW" >> "$ROSTER_FILE" 2>/dev/null || {
      die "REFUSED — could not write to $ROSTER_FILE."
      exit 2
    }
    if [ -n "$HOLD_UNTIL" ]; then
      if ! { declare -F line_event >/dev/null 2>&1 || bionic_need line.sh line_event; } \
         || ! line_event "$POKER_RUN_PLAN" held "row=$HOLD_PLAN_ROW" "until=$HOLD_UNTIL" "by=$SESSION_ID"; then
        die "REFUSED — the roster holds $HOLD_NAME, but the run's log did not take the held event: the tick still owes $HOLD_PLAN_ROW its landing; run the same hold again."
        exit 2
      fi
      say "held — $HOLD_PLAN_ROW ($HOLD_NAME) is held for $HOLD_UNTIL: the tick owes it no landing until that fact arrives: $(line_log "$POKER_RUN_PLAN" 2>/dev/null)"
      exit 0
    fi
    poker_hand hold "$HOLD_REASON" "name=$HOLD_NAME" 2>/dev/null || :
    say "held — $HOLD_NAME stays up while its launch, deliverable and messages are unchanged (fp=$HOLD_FP); the tick prints it held and orders no stop: $ROSTER_FILE"
    exit 0
  }

  # `rule` records the orchestrator's binding instruction to one live writer, a `ruling` event of the writer's
  # run (lib/roster.sh `ruling_record`); hooks/ruling-push.sh carries it on the writer's next tool result, and
  # its commit and `ready` refuse while it is unread. `rulings` reads them; `ruling-ack` is the writer's own
  # acknowledgement (a teammate shell carries the orchestrator's session key, so it finds this roster).
  # Exit 2 for a name no row carries or a closed row (`roster_open_names`), where it would never be shown;
  # 3 with no session key.
  poker_verb_rule() {
    [ "$VERB" != rule ] || RUN_DEFAULT="${RUN_DEFAULT/<writer>/$(clean "$RULE_WRITER")}"
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "A ruling lives on ONE session's roster, so without the key there is nothing to read or write."
      exit 3
    fi
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    ROSTER_FILE="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    if [ ! -f "$ROSTER_FILE" ] || [ -L "$ROSTER_FILE" ]; then
      die_run "REFUSED — this session has no roster at $ROSTER_FILE, so it has no writer to rule for." "bash ${HOOK_DIR}/session-poker.sh adopt"
      exit 2
    fi
    case "$VERB" in
      rule)
        if ! grep '^roster-state/' "$ROSTER_FILE" 2>/dev/null | grep -qF "|name=${RULE_WRITER}|"; then
          die_run "REFUSED — no row named $RULE_WRITER on this session's roster ($ROSTER_FILE); a ruling names one live writer." "bash ${HOOK_DIR}/session-poker.sh adopt"
          exit 2
        fi
        if ! roster_open_names "$ROSTER_FILE" "$(roster_ack_ledger "$ROSTER_FILE")" | grep -qxF "$RULE_WRITER"; then
          die "REFUSED — $RULE_WRITER's row is closed (ended, or acked after its launch): a ruling for it would never be shown. Nothing written."
          exit 2
        fi
        if [ -n "$RULE_WORDS" ]; then
          # The user words, looked for in every session the bound plan records, then this one.
          RULE_PLAN="$(session_plan "$REPO_REAL" "$SESSION_ID" 2>/dev/null)" || RULE_PLAN=""
          said_check "$RULE_WORDS" "$RULE_PLAN" "a ruling's quote" || exit 2
          RULE_TEXT="$RULE_TEXT words=\"$(said_fold "$RULE_WORDS" | tr '"' "'")\" session=$SAID_SESSION"
        fi
        # A grant widens the row first through `amend` itself, every check made and nothing written on a refusal;
        # the ruling then carries what it granted, where later briefs read it (`poker_brief_grants`).
        RULE_GRANT=()
        if [ -n "$RULE_FILES$RULE_SUITES" ]; then
          RULE_AM="$(AMEND_NAME="$RULE_WRITER" AMEND_FILES="$RULE_FILES" AMEND_SUITES="$RULE_SUITES" AMEND_NARROW="" \
            AMEND_RUNS="" AMEND_BY="" AMEND_RULED=1 AMEND_REASON="granted by ruling: $(ruling_clean "$RULE_TEXT")" \
            poker_verb_amend 2>&1)"; RULE_AM_RC=$?
          case "$RULE_AM_RC:$RULE_AM" in
            0:*"amended — "*) : ;;
            *) die "REFUSED — the grant could not widen $RULE_WRITER's row, so neither it nor the ruling is written:"
               printf '%s\n' "${RULE_AM:-(amend said nothing)}" >&2
               exit 2 ;;
          esac
          RULE_GF="$(printf '%s' "$RULE_FILES" | awk 'NF' | paste -sd, -)"; RULE_GS="$(printf '%s' "$RULE_SUITES" | awk 'NF' | paste -sd, -)"
          RULE_GRANT=(${RULE_GF:+"files=$RULE_GF"} ${RULE_GS:+"suites=$RULE_GS"})
          RULE_TEXT="$RULE_TEXT — granted:${RULE_GF:+ files $RULE_GF}${RULE_GS:+ suites $RULE_GS}"
        fi
        RULE_ID="$(ruling_record "$ROSTER_FILE" "$RULE_WRITER" "$RULE_TEXT" "${RULE_PARTS[@]}" by=rule ${RULE_GRANT[@]+"${RULE_GRANT[@]}"})" || RULE_ID=""
        if [ -z "$RULE_ID" ]; then
          die "REFUSED — could not write the ruling to the run $RULE_WRITER's row names, or this session is bound to."
          exit 2
        fi
        say "ruling $RULE_ID recorded for $RULE_WRITER${RULE_GRANT[0]+, its row widened by the grant} — its next tool result carries it, and its commit and ready are refused until it is shown; read it with: rulings $RULE_WRITER"
        exit 0 ;;
      ruling-ack)
        RA_LINE="$(ruling_fold "$ROSTER_FILE" | awk -F"$RULING_US" -v id="$RULING_ID" '$1 == id { print; exit }')"
        if [ -z "$RA_LINE" ]; then
          die "REFUSED — no ruling $RULING_ID on this session's roster ($ROSTER_FILE)."
          exit 2
        fi
        IFS="$RULING_US" read -r RA_ID RA_W RA_REC RA_P RA_C RA_S RA_B RA_T <<< "$RA_LINE"
        if [ -n "$RA_S" ]; then
          say "ruling $RA_ID was already shown to $RA_W (shown=$RA_S by=${RA_B:-?}); nothing to do"
          exit 0
        fi
        RA_NOW="$(date +%s)"
        ruling_stamp "$ROSTER_FILE" "$RA_ID" "$RA_W" "shown=$RA_NOW" "by=ack" || {
          die "REFUSED — could not write to $ROSTER_FILE."
          exit 2
        }
        say "ruling $RA_ID acknowledged — shown=$RA_NOW; your commit and ready no longer wait on it"
        exit 0 ;;
      rulings)
        RS_ANY=no
        while IFS="$RULING_US" read -r RS_ID RS_W RS_REC RS_P RS_C RS_S RS_B RS_T; do
          [ -n "$RS_ID" ] || continue
          RS_ANY=yes
          RS_STATE="unread"
          [ -z "$RS_S" ] || RS_STATE="shown=$RS_S by=${RS_B:-?}"
          say "ruling $RS_ID $RS_W recorded=$RS_REC${RS_P:+ pushed=$RS_P} $RS_STATE — $RS_T"
        done <<< "$(ruling_fold "$ROSTER_FILE" "$RULE_WRITER")"
        [ "$RS_ANY" = yes ] || say "no ruling for $RULE_WRITER in this session's runs"
        exit 0 ;;
    esac
  }

  # `stop-run` stops a detached run, which no TaskStop reaches: TERM to its group (the shim traps end it at the
  # gate and write its end), then after 5 s KILL to every group at or below its pid. A run that wrote no end
  # gets `rc=137` on its log, `<log>.rc` and its row, so it reads FINISHED, not LOST. A run already ended or
  # LOST is left alone; `--report-only` sends nothing.
  poker_verb_stop_run() {
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    SR_FOUND=no
    if run_find "$REPO_REAL" "$SR_ARG"; then run_read; SR_FOUND=yes; fi
    # With no running detached run, the operand may name a gate request: its id, or its holder.
    if [ "$SR_FOUND" = no ] || [ "$RUN_STATE" != RUNNING ]; then
      stop_run_request "$SR_ARG"; _sr_rc=$?
      if [ "$_sr_rc" -eq 2 ]; then
        die "stop-run — $SR_ARG holds more than one open gate request ($SR_REQS); name the one to stop by its id"
        exit 2
      fi
      if [ "$_sr_rc" -eq 0 ]; then stop_run_gate "$SR_REQ"; exit $?; fi
    fi
    if [ "$SR_FOUND" = no ]; then
      die "stop-run — no run named $SR_ARG: no roster row of this project carries a run for it, there is no $REPO_REAL/.bionic/tmp/runs/$SR_ARG.log, and no gate request is $SR_ARG or held by it"
      exit 2
    fi
    case "$RUN_STATE" in
      FINISHED) say "stop-run $RUN_NAME run=$RUN_ID — FINISHED rc=$RUN_RC; nothing to stop"; exit 0 ;;
      LOST)     say "stop-run $RUN_NAME run=$RUN_ID — LOST last-written=$RUN_LAST_WRITTEN; no process of it is left to stop"; exit 0 ;;
    esac
    if [ "$SR_REPORT_ONLY" = yes ]; then
      say "stop-run $RUN_NAME run=$RUN_ID pid=$RUN_PID — RUNNING; would TERM its process group, then KILL every group below it still alive after 5 s (report-only: nothing was sent)"
      exit 0
    fi
    # Never the caller group: whoever runs the verb is not the run.
    SR_SELF="$(ps -o pgid= -p $$ 2>/dev/null | tr -d ' ')"
    SR_GROUPS="$(run_groups "$RUN_PID")"
    kill -TERM -- "-$RUN_PID" 2>/dev/null || kill -TERM "$RUN_PID" 2>/dev/null
    _sr_i=0
    while [ "$_sr_i" -lt 50 ] && alive_shim "$RUN_PID" "$RUN_OUT"; do sleep 0.1; _sr_i=$((_sr_i + 1)); done
    SR_HOW="TERM"
    if alive_shim "$RUN_PID" "$RUN_OUT"; then
      SR_GROUPS="$SR_GROUPS
$(run_groups "$RUN_PID")"
      for _sr_g in $(printf '%s\n' "$SR_GROUPS" | sort -u); do
        case "$_sr_g" in ''|0|1|*[!0-9]*) continue ;; esac
        [ "$_sr_g" != "$SR_SELF" ] || continue
        kill -KILL -- "-$_sr_g" 2>/dev/null
      done
      kill -KILL "$RUN_PID" 2>/dev/null
      SR_HOW="TERM, then KILL"
    fi
    _sr_i=0
    while [ "$_sr_i" -lt 30 ] && [ ! -s "$RUN_OUT.rc" ]; do sleep 0.1; _sr_i=$((_sr_i + 1)); done
    SR_RC=""; { read -r SR_RC < "$RUN_OUT.rc"; } 2>/dev/null
    case "$SR_RC" in
      ''|*[!0-9]*)
        [ -z "$(tail -c 1 "$RUN_OUT" 2>/dev/null)" ] || printf '\n' >> "$RUN_OUT"
        printf 'rc=137\n' >> "$RUN_OUT"
        printf '137\n' > "$RUN_OUT.rc"
        if [ -n "$RUN_ROSTER" ] && [ -z "$RUN_ROW_RC" ]; then
          roster_mark_run "$RUN_ROSTER" "$RUN_NAME" "$RUN_OUT" run_rc=137 "run_ended_at=$(iso_now)" 2>/dev/null || :
        fi
        say "stop-run $RUN_NAME run=$RUN_ID pid=$RUN_PID — stopped ($SR_HOW); it wrote no end, so rc=137 was recorded for it" ;;
      *)
        say "stop-run $RUN_NAME run=$RUN_ID pid=$RUN_PID — stopped ($SR_HOW); the run wrote its own end, rc=$SR_RC" ;;
    esac
    [ -n "${SR_MACHINE:-}" ] || poker_hand stop-run "$SR_WHY" "run=$RUN_ID" "name=$RUN_NAME" 2>/dev/null || :
    exit 0
  }
