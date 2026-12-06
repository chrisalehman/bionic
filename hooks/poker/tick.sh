# shellcheck shell=bash
# hooks/poker/tick.sh — the tick and the watcher's pass (tick, tick --watch): the scheduler, why each row waits,
# whether a row is too quiet, and the decision line. A part of hooks/session-poker.sh; it defines functions only.

# The digest file's path, under the root the pass resolved once (`TICK_ROOT`), never asked again at the write.
tick_digest_file() {  # <session-id> -> absolute path, or empty
  [ -n "${TICK_ROOT:-}" ] || return 1
  tick_digest_path "$TICK_ROOT" "$1"
}

# Rewrites the digest whole: `at=` marks it this turn's, `since=` is when the facts last changed.
write_tick_digest() {  # <session-id> <digest> <since> <decision> <duty> [<change> [<live head> [<plan current> <plan rows> [<facts state> [<reconcile cause> [<plan ids>]]]]]] -> 0 written, 1 not
  local f d
  f="$(tick_digest_file "$1")" || return 1
  [ -n "$f" ] || return 1
  d="${f%/*}"
  tmp_dir_ok "$d" || return 1
  # A root whose `.bionic` is gone by the write is a project removed during the pass: nothing is written.
  [ -d "${d%/tmp}" ] || return 1
  mkdir -p "$d" 2>/dev/null || return 1
  [ -L "$f" ] && return 1
  {
    printf '%s\n' "$PATROL_DIGEST_SCHEMA"
    printf 'digest=%s\nsince=%s\ndecision=%s\nduty=%s\nat=%s\n' "$2" "$3" "$4" "$5" "$(iso_now)"
    if [ -n "${6:-}" ]; then
      printf 'change=%s\n' "$6"
    fi
    # head=, facts_state= and reconcile= are for the turn-end wall, which reads no git and runs no judge;
    # plan_current=, plan_rows= and plan_ids= for the next tick's reconcile.
    if [ -n "${7:-}" ]; then
      printf 'head=%s\n' "$7"
    fi
    if [ -n "${8:-}" ]; then
      printf 'plan_current=%s\n' "${8}"
    fi
    if [ -n "${9:-}" ]; then
      printf 'plan_rows=%s\n' "${9}"
    fi
    if [ -n "${10:-}" ]; then
      printf 'facts_state=%s\n' "$(printf '%s' "${10}" | tr '\n' ' ')"
    fi
    if [ -n "${11:-}" ]; then
      printf 'reconcile=%s\n' "${11}"
    fi
    if [ -n "${12:-}" ]; then
      printf 'plan_ids=%s\n' "${12}"
    fi
  } > "$f" 2>/dev/null || return 1
  chmod 600 "$f" 2>/dev/null
  return 0
}

# The gate requests hooks/permission-answer.sh appends to `.bionic/tmp/gate-<lead sid>.state`:
#   gate/v1|at=<ISO-UTC>|session=<lead sid>|asker=<name or lead>|category=<category>|head=<command head>
# A request stands while its asker does; it is new until its key, a hash of asker, category and head, is an ask sent.
gate_requests() {  # <gate file> <session id> <sent keys, comma-separated> <standing askers, comma-separated>
                   # -> one line per distinct standing request: <key> TAB <new|sent> TAB <asker> TAB <category> TAB <head>
  LC_ALL=C awk -v sid="$2" -v raised=",$3," -v live=",$4," '
    BEGIN { for (i = 1; i < 256; i++) ord[sprintf("%c", i)] = i }
    function key(s,   h, i, n) {
      h = 0; n = length(s)
      for (i = 1; i <= n; i++) h = (h * 31 + ord[substr(s, i, 1)]) % 2147483647
      return h "-" n
    }
    index($0, "gate/v1|") != 1 { next }
    {
      se = ""; a = ""; c = ""; hd = ""; has_head = 0
      nf = split($0, f, "|")
      for (i = 2; i <= nf; i++) {
        if (index(f[i], "session=") == 1) se = substr(f[i], 9)
        else if (index(f[i], "asker=") == 1) a = substr(f[i], 7)
        else if (index(f[i], "category=") == 1) c = substr(f[i], 10)
        else if (index(f[i], "head=") == 1) { hd = substr(f[i], 6); has_head = 1 }
      }
      if (se != sid || a == "" || c !~ /^[a-z][a-z-]*$/ || !has_head || !index(live, "," a ",")) next
      k = key(a "|" c "|" hd)
      if (k in seen) next
      seen[k] = 1
      print k "\t" (index(raised, "," k ",") ? "sent" : "new") "\t" a "\t" c "\t" hd
    }' "$1" 2>/dev/null
}

# ---------------------------------------------------------------- the scheduler
#
# FILL is sized at the gate (`fill_gate_width`, lib/fill.sh), and every tick prints one gate line:
#   gate share=<n> used=<n>% load=<1m>/<5m> of <cores> promised=<n> admitted=<n> waiting=<n> room=<yes|no> widths: <key>=<n>[,<key>=<n>…]|none
# A FILL is advisory: the orchestrator dispatches, and hooks/patrol-duties-gate.sh holds its turn until it does.

# tick_words <command…> -> its lines joined by spaces, each followed by one, as `| tr '\n' ' '` gives them; its stderr dropped
tick_words() { local x; x="$("$@" 2>/dev/null)"; x="${x//$'\n'/ }"; printf '%s' "${x:+$x }"; }
space_field() { line_field "${1// /|}" "$2"; }  # <record> <key> -> value on stdout, empty if absent

# ---------------------------------------------------------------- the gate report

# No row is offered before Step 4. A wrapper of lib/fill.sh's reader, kept by name: the suites drive it as text.
_sched_plan_current_field() {  # <plan path> -> the run's step as the reader answers it, or ""
  _fill_current_field "$@"
}

# A trailing a/b sub-step letter is stripped (`current: 3b`), as run.sh does; the rest must be digits.
sched_plan_current() {  # <plan path> -> the current: value (digits only, sub-step letter
                        # stripped), or "" if the raw value is unreadable
  local plan="$1" current step
  current="$(_sched_plan_current_field "$plan")"
  step="${current%[ab]}"
  case "$step" in ''|*[!0-9]*) printf '' ;; *) printf '%s' "$step" ;; esac
}

# The gate line, from every exit path; a gate.sh that did not load is no room.
gate_report() {  # <project root> <session id> -> sets SCHED_GATE_ROOM/SCHED_OWED, says one line
  local st rm used share keys
  sched_budget_read "$1" "${2:-}"
  # The run's step, approval and order, loaded once for the whole tick.
  [ -z "${SCHED_PLAN:-}" ] || [ "$POKER_RUN_OPEN" = unreadable ] || [ "${_FILL_ORDER_PLAN:-}" = "$SCHED_PLAN" ] \
    || ! declare -F fill_facts_load >/dev/null 2>&1 || fill_facts_load "$SCHED_PLAN"
  SCHED_GATE_ROOM=no; SCHED_OVER=no; SCHED_GATE_LOAD=""
  SCHED_OWED="$(sched_owed)"
  if ! declare -F gate_room >/dev/null 2>&1 || ! declare -F fill_gate_width >/dev/null 2>&1; then
    say "gate unreadable — lib/gate.sh did not load, so no row is offered"
    return 0
  fi
  st="$(gate_state 2>/dev/null)"
  rm="$(gate_room --owed "$SCHED_OWED" 2>/dev/null)"
  share="$(space_field "$st" share)"; used="$(space_field "$st" used)"
  SCHED_GATE_ROOM="$(space_field "$rm" room)"; SCHED_GATE_LOAD="$(space_field "$rm" load)"
  say "gate share=${share:--} used=${used:--}% load=$(space_field "$rm" load) of $(space_field "$rm" cores) promised=$(space_field "$rm" promised) admitted=$(space_field "$st" admitted) waiting=$(space_field "$st" waiting) room=${SCHED_GATE_ROOM:-no} widths: $(gate_widths)"
  case "$used$share" in *[!0-9]*|'') return 0 ;; esac
  [ "$used" -gt "$share" ] || return 0
  SCHED_OVER=yes
  keys="$(gate_list 2>/dev/null | awk '$2 == "admitted" && match($0, / key=/) { printf "%s%s", (n++ ? ", " : ""), substr($0, RSTART + 5) }')"
  say "over share — used=${used}% admitted: ${keys:-none}"
}

# gate_widths -> `<key>=<n>[,…]` per held landing lease, oldest first, as `gate_width_ask` answers it, or `none`.
gate_widths() {
  local d f k n out="" held
  declare -F gate_width_ask >/dev/null 2>&1 && declare -F _gate_lease_read >/dev/null 2>&1 \
    && declare -F _gate_lease_state >/dev/null 2>&1 || { printf 'none'; return 0; }
  d="$(gate_dir 2>/dev/null)"
  [ -n "$d" ] && [ -d "$d/leases" ] || { printf 'none'; return 0; }
  held="$(for f in "$d"/leases/*.lease; do
      _gate_lease_read "$f" || continue
      _gate_lease_state
      [ "$_L_state" = held ] && printf '%s\t%s\t%s\n' "$_L_first" "$_L_seq" "$_L_landing"
    done | sort -t "$(printf '\t')" -k1,1n -k2,2n | cut -f3)"
  [ -n "$held" ] || { printf 'none'; return 0; }
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    n="$(gate_width_ask "$k" 2>/dev/null)" || n='-'
    out="${out}${out:+,}$(clean "$k")=${n:--}"
  done <<GATE_WIDTHS
$held
GATE_WIDTHS
  printf '%s' "${out:-none}"
}

# The open writer rows whose agent has not asked the gate for a run.
sched_owed() {
  if ! declare -F fill_gate_owed >/dev/null 2>&1; then printf '0'; return 0; fi
  printf '%s' "${TICK_OCC_NAMES:-}" | fill_gate_owed "${ROSTER_FILE:-}" "${SESSION_ID:-}"
}

# ---------------------------------------------------------------- the plan report
#
# The HELD (`ext:<slug>`), LEDGER (`units_findings`) and UNBORN (`units_unborn`, a refusal on record) lines, said once by every arm that decides; the step holds
# stay in `SCHED_HOLDS` for the no-FILL line. Called under `tick_plan_memoised`.
# Set in hooks/session-poker.sh, before any part loads: SCHED_HOLDS.
tick_plan_report() {  # -> says the HELD and LEDGER lines; sets SCHED_HOLDS
  local step hold finding kind rest val
  SCHED_HOLDS=""
  [ -n "${SCHED_PLAN:-}" ] && [ "$POKER_RUN_OPEN" != unreadable ] || return 0
  step="$(fill_step_token "$SCHED_PLAN")"
  [ -z "$step" ] || SCHED_HOLDS="$(units_held "$SCHED_PLAN" "$step" 2>/dev/null)"
  while IFS= read -r hold; do
    case "$hold" in
      *": held by ext:"*) say "HELD ${hold%%: held by *} ${hold#*: held by }" ;;
    esac
  done <<EOF
$SCHED_HOLDS
EOF
  while IFS= read -r finding; do
    [ -n "$finding" ] || continue
    kind="${finding%% *}"
    rest="${finding#* }"
    val=""
    case "$rest" in *" "*) val="${rest#* }" ;; esac
    say "LEDGER ${rest%% *} ${kind}${val:+ $(clean "$val")}"
  done <<EOF
$(units_findings "$SCHED_PLAN" "$(units_run_rosters "${ROSTER_FILE%/*}" "$SCHED_PLAN" "$ROSTER_FILE")" 2>/dev/null)
EOF
  while IFS=$'\t' read -r hold finding; do
    [ -z "$finding" ] || say "UNBORN $hold — refused: $(clean "$finding")"
  done <<EOF
$(units_unborn "$SCHED_PLAN" 2>/dev/null)
EOF
  return 0
}

# ---------------------------------------------------------------- the run's facts
# The bound run's facts are lib/reader.sh's answers over lib/proof.sh's fold.
tick_ask() {  # <reader question's function> [args] -> its answer over the bound run; rc 1 when no run or no reader
  [ -n "${POKER_RUN_PLAN:-}" ] && [ -f "$POKER_RUN_PLAN" ] && [ "${POKER_RUN_OPEN:-}" != unreadable ] || return 1
  bionic_need proof.sh _proof_ask || return 1
  local q="$1"; shift
  _proof_ask "$POKER_RUN_PLAN" "$q" "$POKER_RUN_PLAN" "$@"
}

# The keys of the open asks beginning <prefix>; with no run, the session's own file (lib/owed.sh).
tick_open_asks() {  # <prefix> -> one key a line
  local a l f x
  if a="$(tick_ask reader_q_asks)"; then
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      IFS='|' read -r -a f <<< "$l"
      for x in "${f[@]:1}"; do case "$x" in "key=$1"*) printf '%s\n' "${x#key=}" ;; esac; done
    done <<< "$a"
    return 0
  fi
  declare -F owed_list >/dev/null 2>&1 || return 0
  OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_list 2>/dev/null | cut -f1 | /usr/bin/grep "^$1"
}

# ---------------------------------------------------------------- why each row waits

# A WAIT on nothing but `approval:<name>` opens `approve:<name>` on the person's ledger, once per key.
tick_owed_approval() {  # <reason> <printed line> -> always 0, prints nothing
  local c names=""
  declare -F owed_open >/dev/null 2>&1 || return 0
  while IFS= read -r c; do
    c="${c# }"; c="${c% }"; c="${c#live:}"
    case "$c" in
      approval:plan) return 0 ;;
      approval:[A-Za-z0-9]*) case "${c#approval:}" in *[!A-Za-z0-9._-]*) return 0 ;; esac ;;
      *) return 0 ;;
    esac
    names="$names ${c#approval:}"
  done <<TOA
$(printf '%s\n' "$1" | awk '{ n = split($0, a, /; /); for (i = 1; i <= n; i++) print a[i] }')
TOA
  for c in $names; do
    OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open "approve:$c" "approval: $c" "$2" >/dev/null 2>&1
  done
  return 0
}

# A goal missed is said on every tick, and owed while `decide:goal:<theme>` has no round, or its last closed as reached;
# the session's own tick opens one. A miss by a red the plan declared as a debt is said not at all.
tick_owed_goals() {  # <plan> <landing record> -> always 0; one line said per goal missed
  local st t m rd k s reds gr
  declare -F owed_open >/dev/null 2>&1 && declare -F plan_goals_read >/dev/null 2>&1 || return 0
  OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_file >/dev/null 2>&1 || return 0
  # the suites a standing debt declares red
  bionic_need line.sh line_lines
  reds=" $(tick_ask reader_q_debts | awk -F'|' "${_LINE_FIELDS_AWK:-}"'line_kv("ev") == "admitted" { id = line_kv("id"); s = line_kv("suite")
      sub(/.*\//, "", s); if (id != "" && s != "") printf "%s ", s }') "
  while IFS='	' read -r st t m rd; do
    k="decide:goal:$(plan_goal_slug "$t")"
    if [ "$st" = reached ]; then
      declare -F owed_close >/dev/null 2>&1 && OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_close "$k" "goal reached" >/dev/null 2>&1
      continue
    fi
    [ "$st" = missed ] || continue
    s="${rd%% red at *}"; case "$s" in *.test.sh) case "$reds" in *" ${s##*/} "*) continue ;; esac ;; esac
    # Its last round open, or closed by the person's ruling on this miss: said, and owed no more.
    gr="$(OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_lines 2>/dev/null | awk -F'|' -v k="$k" "${_READER_AWK:-}"'
        line_kv("key") == k { r = line_kv("state") ":" line_kv("by"); n++ } END { print n + 0 "|" r }')"
    case "${gr#*|}" in
      ''|'closed:goal reached') ;;
      *) say "GOAL $t missed — $m: $rd; owed: $k"; continue ;;
    esac
    [ -z "$TICK_MARKS" ] || OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open "$k" "Goal missed: $t" "poker: GOAL $t missed — $m: $rd; keep the target or change course" >/dev/null 2>&1
    tick_owe GOAL "${t%% *}" "missed; put it to the person" "GOAL $t missed — $m: $rd; owed: $k" "round-$(( ${gr%%|*} + 1 ))"
  done <<TOG
$(plan_goals_read "$1" "$2" "$(landing_report "$2" "$REPO_REAL" yes 2>/dev/null)")
TOG
  return 0
}

# Says card.sh `early`'s CARD-EARLY line beside the WAIT lines while an integrate row is open, from the judge's
# answer the tick already holds.
tick_card_early() {  # <units_rows output> -> always 0; says the card's CARD-EARLY line when one fact fails
  local card why
  printf '%s\n' "$1" | awk -F'\t' '$3 == "integrate" && ($10 == "pending" || $10 == "active") { f = 1 } END { exit !f }' || return 0
  card="$(cd "$BIONIC_LIB" 2>/dev/null && pwd -P)/../card.sh"
  [ -f "$card" ] || return 0
  why="$( cd "$REPO_REAL" 2>/dev/null && env CLAUDE_CODE_SESSION_ID="$SESSION_ID" UNITS_LIVE_HEAD="${UNITS_LIVE_HEAD:-}" \
    UNITS_READINGS_STATE="${UNITS_READINGS_STATE:-}" "${BASH:-bash}" "$card" early "$SCHED_PLAN" 2>&1 >/dev/null )"
  # The card exits 0 when it is early too (an ordinary answer), so its line is read, never its exit.
  why="$(printf '%s\n' "$why" | head -1)"
  case "$why" in "CARD-EARLY — "*) say "$why" ;; esac
  return 0
}

tick_wait_report() {  # -> says the WAIT lines and the CHAIN line; reads SCHED_* the FILL arm set; sets SCHED_BEHIND (the ready rows parked for width), SCHED_WAITING and SCHED_CHAIN
  local rows waiting all offered held line chain ids mins edges split sp_id sp_sz sp_nf sp_k wl mhold mh_title mh_id
  SCHED_WAITING=""; SCHED_CHAIN=""
  [ -n "${SCHED_PLAN:-}" ] && [ -n "${SCHED_STEP:-}" ] || return 0
  rows="$(units_rows "$SCHED_PLAN" 2>/dev/null)" || return 0
  [ -n "$rows" ] || return 0
  waiting="$(units_waiting "$SCHED_PLAN" "$SCHED_STEP" 2>/dev/null)"; SCHED_WAITING="$waiting"
  all="${SCHED_READY_ALL:-}"
  offered="$(printf '%s' "${SCHED_READY:-}" | tr '\n' ' ')"
  # A pending row open on any roster waits on that writer (`fill_held_ids`).
  held="$(fill_held_ids "$SCHED_PLAN" "$(printf '%s\n' "$rows" | awk -F'\t' '$10 == "pending" { print $1 }')" 2>/dev/null)"
  # While `hold:merge` is open the integrate row waits on it alone.
  mhold=""
  if mh_title="$(fill_merge_hold "$SCHED_PLAN" 2>/dev/null)"; then
    for mh_id in $(fill_integrate_ids "$SCHED_PLAN"); do mhold="${mhold}${mh_id}"$'\t'"${mh_title}"$'\n'; done
  fi
  SCHED_BEHIND=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in *" — ready; no writer slot free (gap "*) SCHED_BEHIND="${SCHED_BEHIND}${SCHED_BEHIND:+ }${line%% *}" ;; esac
    wl="WAIT $(clean "$line")"
    say "$wl"
    tick_owed_approval "${line#* — }" "poker: $wl"
  done <<TICK_WAIT
$(printf '\034rows\n%s\n\034wait\n%s\n\034held\n%s\n\034mhold\n%s' "$rows" "$waiting" "$held" "$mhold" | awk -F'\t' \
    -v offered=" $offered " -v all=" $all " -v gap="${SCHED_GAP:-0}" '
  $0 == SUBSEP "rows" { part = 1; next }
  $0 == SUBSEP "wait" { part = 2; next }
  $0 == SUBSEP "held" { part = 4; next }
  $0 == SUBSEP "mhold" { part = 5; next }
  part == 5 && $1 != "" { mh[$1] = $2; next }
  part == 4 && $1 != "" { hold[$1] = $2 " open on roster " substr($3, 1, 8); next }
  part == 1 && $1 != "" { n++; id[n] = $1; knd[$1] = $3; st[$1] = $10; next }
  part == 2 && $1 != "" {
    key = $1 SUBSEP $2
    if (!(key in seen)) { seen[key] = 1; nr[$1]++; rd[$1, nr[$1]] = $2 }
    if ($3 != "-") { nw[key]++; wid[key, nw[key]] = $3; wst[key, nw[key]] = $4 }
    next
  }
  END {
    for (k = 1; k <= n; k++) {
      i = id[k]
      if (st[i] != "pending" || index(offered, " " i " ")) continue
      reason = ""
      if (i in mh) {
        reason = "hold:merge open: " mh[i]
      } else if (nr[i] > 0) {
        for (m = 1; m <= nr[i]; m++) {
          r = rd[i, m]; key = i SUBSEP r
          if (substr(r, 1, 5) == "step:") {
            p = substr(r, 6); t = "step " p " " knd[i] " row waits for current: " p
          } else if (nw[key] == 0) {
            t = r
          } else if (nw[key] == 1 && wid[key, 1] == r) {
            t = "waits for " r " (" wst[key, 1] ")"
          } else {
            t = "reads " r ", written by "
            for (w = 1; w <= nw[key]; w++) t = t (w > 1 ? ", " : "") wid[key, w] " (" wst[key, w] ")"
          }
          reason = reason (reason == "" ? "" : "; ") t
        }
      } else if (index(all, " " i " ")) {
        reason = "ready; no writer slot free (gap " gap ")"
      } else if (i in hold) {
        reason = hold[i]
      } else continue
      printf "%s — %s\n", i, reason
    }
  }')
TICK_WAIT
  tick_card_early "$rows"
  edges="$(units_edges "$SCHED_PLAN" 2>/dev/null)"
  chain="$( { printf '%s\n' "$rows" | awk -F'\t' '$10 == "pending" || $10 == "active" {
                m = 0; if (match($7, /^[0-9]+/)) m = substr($7, RSTART, RLENGTH)
                printf "N\t%s\t%d\n", $1, m }'
              printf '%s\n' "$edges" | awk -F'\t' 'NF >= 2 { printf "E\t%s\t%s\n", $1, $2 }'
            } | units_chain "${SCHED_WRITERS:-$(printf '%s\n' "$rows" | grep -c .)}" 2>&1 )" || {
    say "CHAIN unknown — $(clean "$chain")"
    return 0
  }
  line="$(printf '%s\n' "$chain" | awk -F'\t' '$1 == "chain" { print $2 "\t" $3; exit }')"
  ids="${line%%$'\t'*}"; mins="${line##*$'\t'}"
  [ -n "$ids" ] || return 0
  say "CHAIN ${ids//,/→} (${mins} min)"
  split="$(units_split_candidate "$SCHED_PLAN" "$ids" "$edges" 2>/dev/null)"
  SCHED_CHAIN="${ids//,/→} (${mins} min)"$'\t'"${split%%$'\t'*}"
  case "${SCHED_IDLE_AT:-}" in ''|*[!0-9]*) return 0 ;; esac
  [ -n "$split" ] || return 0
  IFS=$'\t' read -r sp_id sp_sz sp_nf sp_k <<< "$split"
  gate_room --owed "$SCHED_IDLE_OWED" >/dev/null 2>&1 || return 0
  say "SPLIT $(clean "$sp_id") — ${sp_sz} min, ${sp_nf} files, ${sp_k} rows wait on it; width idles at ${SCHED_IDLE_AT}"
}

# With room, writer rows waiting and none ready, WIDTH names the longest chain, the rows whose every unmet wait is a
# whole run, and the split candidate. Run by the pass, the room is appended as `room` whenever it moves, in
# TICK_ROOM_OWN when the log is no newer than BIONIC_WATCH_STAMP.
tick_width_report() {  # -> reads SCHED_* the FILL arm and tick_wait_report set
  local n m ids onrun chain split cur last log own="" wkey=""
  read -r n m ids onrun <<< "$(printf '%s\n' "$SCHED_WAITING" | awk -F'\t' -v ro=" $(fill_readonly_ids "$SCHED_PLAN" 2>/dev/null) " \
    -v runs=" $(units_whole_runs "$SCHED_PLAN" 2>/dev/null | cut -f1 | tr '\n' ' ') " '
    $1 == "" || index(ro, " " $1 " ") { next }
    !($1 in w) { id[++n] = $1; w[$1] = 1 }
    $2 !~ /^approval:/ { c[$1] = 1 }
    !index(runs, " " $3 " ") { w[$1] = 0 }
    END { for (k = 1; k <= n; k++) if (c[id[k]]) { m++; a = a "," id[k]; if (w[id[k]]) b = b "," id[k] }
      print n + 0, m + 0, substr(a, 2) "-", (b == "" ? "none" : substr(b, 2)) }')"
  if [ "$SCHED_GAP" -gt 0 ] && [ "$SCHED_READY_W" = 0 ] && [ "$m" -gt 0 ]; then
    wkey="$(tick_width_key "$SCHED_PLAN" "$SCHED_STEP")"
    if ! tick_width_answered "$SCHED_PLAN" "$wkey"; then
      chain="${SCHED_CHAIN%%$'\t'*}"; split="${SCHED_CHAIN#*$'\t'}"
      tick_owe WIDTH "$(printf '%s' "${ids%-}" | tr ',' ' ')" "split, reorder or width --why: chain ${chain//→/>}; on a run: ${onrun}; split: ${split:-none}" \
        "WIDTH ${ids%-} — chain ${chain:-unknown}; waits on a run: ${onrun}; split: ${split:-none}"
    fi
  fi
  cur="free=$SCHED_GAP|waiting=$n|running=$TICK_OCCUPIED|key=$wkey"
  [ -n "${BIONIC_WATCH_FACTS:-}" ] && bionic_need reader.sh reader_log && bionic_need log.sh log_append \
    && log="$(reader_log "$SCHED_PLAN" 2>/dev/null)" && bionic_need line.sh line_lines && last="$(line_lines "$log")" || return 0
  [ "$(printf '%s\n' "$last" | awk -F'|' "${_LINE_FIELDS_AWK:-}"'line_ev() == "room" {
    l = "free=" line_kv("free") "|waiting=" line_kv("waiting") "|running=" line_kv("running") "|key=" line_kv("key") } END { print l }')" = "$cur" ] \
    && return 0
  [ -f "${BIONIC_WATCH_STAMP:-}" ] && [ -z "$(find "$log" -newer "$BIONIC_WATCH_STAMP" 2>/dev/null)" ] && own=1
  RUN_LOG="$log" log_append room "free=$SCHED_GAP" "waiting=$n" "running=$TICK_OCCUPIED" "key=$wkey" && [ -n "$own" ] \
    && TICK_ROOM_OWN="$(reader_size "$log") $log" || :
}

# tick_width_key <plan> <step> -> the WIDTH question's key: the waiting rows, their waits and the rows landed. Not the
# room: it is one row at every asking, so no answer is about it.
tick_width_key() {
  local a b
  read -r a b _ <<< "$( { units_waiting "$1" "$2" 2>/dev/null | cut -f1-3
    units_rows "$1" 2>/dev/null | awk -F'\t' '$10 == "landed" { n++ } END { print n + 0 }'; } | cksum)"
  printf '%s-%s' "$a" "$b"
}
tick_width_answered() {  # <plan> <key> -> rc 0 when the facts hold a width event at <key>
  tick_ask _tick_width_at "$2"
}
_tick_width_at() {
  local f; f="$(reader_facts)" || return
  awk -F'|' -v k="$2" "${_LINE_FIELDS_AWK:-}"'line_ev() == "width" && line_kv("key") == k { f = 1 } END { exit !f }' <<< "$f"
}

# One line per finding the plan defers or owes a check for (lib/proof.sh `proof_findings_owed`):
#   poker: FINDING <record>#<n> <S> <reach> <fix|defer|note> "<title>"
tick_finding_report() {  # -> says one FINDING line per finding the plan defers or owes a check for
  local line
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] || return 0
  [ -n "$(tick_ask reader_q_findings)" ] && declare -F proof_findings_owed >/dev/null 2>&1 || return 0
  while IFS= read -r line; do
    [ -n "$line" ] && say "FINDING $(clean "$line")"
  done <<TICK_FINDINGS
$(proof_findings_owed "$SCHED_PLAN" 2>/dev/null)
TICK_FINDINGS
}

# tick_order_stands <name> -> rc 0 while a patrol order newer than the name's launch names it.
tick_order_stands() {
  local ep la
  ep="$(tick_patrol_orders | awk -v n="$1" '$1 == n { print $2 }')"
  la="$(iso_epoch "$(line_field "$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null | grep -F "|name=$1|" | tail -1)" launched_at)")"
  [ -n "$ep" ] && [ "$ep" -ge "${la:-0}" ] 2>/dev/null
}
# tick_patrol_orders -> `<target> <epoch>` per name this session's patrol ordered stopped, its latest order.
tick_patrol_orders() {
  local f="$REPO_REAL/.bionic/tmp/stop-orders-${SESSION_ID}.state"
  [ -f "$f" ] && [ ! -L "$f" ] || return 0
  awk -v sid="$SESSION_ID" 'index($0, "stop-order/v1|") == 1 {
    n = split($0, p, "|"); by = ""; s = ""; t = ""; e = ""
    for (i = 2; i <= n; i++) { j = index(p[i], "="); k = substr(p[i], 1, j - 1); v = substr(p[i], j + 1)
      if (k == "by") by = v; else if (k == "session") s = v; else if (k == "target") t = v; else if (k == "epoch") e = v }
    if (by != "patrol" || (s != "" && s != sid) || t !~ /^[A-Za-z0-9_.-]+$/ || t ~ /^[0-9]+$/ || e !~ /^[0-9]+$/) next
    if (!(t in m) || e + 0 > m[t] + 0) m[t] = e
  }
  END { for (t in m) print t " " m[t] }' "$f" 2>/dev/null
}
# tick_owe <KIND> <subjects> <act> <line> [<fact>] -> the line said, the act on the owed list (BIONIC_WATCH_OWED).
tick_owe() { say "$4"; watch_owe "${BIONIC_WATCH_OWED:-}" "$1" "$2" "$3" "${5:-}"; }
tick_told() {  # [<line>] -> told in LT_TOLD by the session's own tick, never through a link; a pass tells nothing
  [ -n "${TICK_MARKS:-}" ] && [ -n "${LT_TOLD:-}" ] && [ ! -L "$LT_TOLD" ] && tmp_dir_ok "${LT_TOLD%/*}" || return 0
  { [ -z "${1:-}" ] || printf '%s\n' "$1"; } >> "$LT_TOLD" 2>/dev/null
  return 0
}
# tick_returned_owed <row> -> rc 0 while the writer's tree stands as its row's newest ready queued it: that event's
# `commit=` its head, its status clean. A tree or event that cannot be read leaves the return owed.
tick_returned_owed() {
  local ev c t
  ev="$(line_lines "$LT_REC" 2>/dev/null | /usr/bin/grep -F "|ev=ready|row=$1|" | tail -1)"
  c="$(line_field "$ev" commit)"; t="$(line_field "$ev" tree)"
  case "$t" in /*) ;; ''|-) return 0 ;; *) t="$REPO_REAL/${t#./}" ;; esac
  [ -d "$t" ] && [ -n "$c" ] || return 0
  [ "$(git -C "$t" rev-parse -q --verify HEAD 2>/dev/null)" = "$c" ] && [ -z "$(git -C "$t" status --porcelain --untracked-files=no 2>/dev/null)" ]
}
# tick_starts_unended -> each id's last `start-unchecked/v1|event=start` line with no `event=end` after it (hooks/stop.sh's,
# at the agent's stop). A panel, stale or absent, says nothing of an agent's end, so none is read.
tick_starts_unended() {
  awk -F'|' "$_LINE_FIELDS_AWK"'index($0, "start-unchecked/v1|") == 1 && (a = line_kv("agent_id")) != "" {
    e = line_kv("event"); if (e == "start") { if (!(a in s)) o[++n] = a; s[a] = $0 } else if (e == "end") s[a] = "" }
    END { for (i = 1; i <= n; i++) if (s[o[i]] != "") print s[o[i]] }' "$ROSTER_FILE" 2>/dev/null
}
# tick_start_acked <agent id> -> rc 0 when a roster row carrying the id is acked
tick_start_acked() {
  local n
  for n in $(awk -F'|' -v k="|agent_id=$1|" "$_LINE_FIELDS_AWK"'index($0, "roster-state/") == 1 && index($0 "|", k) { print line_kv("name") }' "$ROSTER_FILE" 2>/dev/null); do
    case "$TICK_ACKED_NAMES" in *"|$(clean "$n")|"*) return 0 ;; esac
  done
  return 1
}
# tick_landed <row> <words> -> said and owed, and its event told by the session's own tick
tick_landed() {
  local ev=""
  declare -F line_lines >/dev/null 2>&1 && [ -n "${LT_REC:-}" ] \
    && ev="$(line_lines "$LT_REC" | /usr/bin/grep -F "|ev=published|row=$1|" | tail -1)"
  tick_owe LANDED "$1" "mark its task completed: TaskUpdate, then TaskList" "LANDED $1 — $2" "$(line_field "$ev" commit 2>/dev/null)"
  [ -z "$ev" ] || tick_told "$ev"
}

# tick_delivered <root> -> DELIVERED owed while the account the closing pass left reads delivered and the session's
# told file holds no line for that delivery; the session's own tick alone writes it.
tick_delivered() {
  local rel d k
  rel="$(close_account "$SESSION_ID")"
  d="$(/usr/bin/grep -m1 '^step9: delivered: ' "$1/$rel" 2>/dev/null)" && k="delivered/v1|$d" || return 0
  ! /usr/bin/grep -qxF "$k" "$LT_TOLD" 2>/dev/null || return 0
  tick_owe DELIVERED "" "$(tick_delivered_act "$rel")" "DELIVERED — ${d#step9: }: do the acts in $rel"
  [ -n "${BIONIC_WATCH_FACTS:-}" ] || TICK_MARKS=1 tick_told "$k"
}
# tick_delivered_act <account> -> DELIVERED's act, ended by the session's own tick telling it
tick_delivered_act() { printf 'merged: do the acts in %s, then session-poker.sh tick' "$1"; }

# tick_point_land <row> <proof line> -> lands the point's row at the working head on its run's proof (lib/line.sh);
# prints what it landed on, rc 0, or why not, rc 1.
tick_point_land() {
  local id="$1" ph ev ow head
  IFS=$'\t' read -r _ ph ev ow <<< "$2"
  bionic_need line.sh line_published_event
  if ! declare -F line_published_event >/dev/null 2>&1 || ! declare -F proof_branch_head >/dev/null 2>&1; then
    printf 'the landing record (lib/line.sh) or the proof record cannot be loaded from %s' "$BIONIC_LIB"; return 1
  fi
  head="$(proof_branch_head "$POKER_RUN_PLAN" "$REPO_REAL" 2>/dev/null)" || head=""
  case "$head" in [0-9a-f]*) [ "${#head}" -eq 40 ] || head="" ;; *) head="" ;; esac
  [ -n "$head" ] || { printf 'the working branch names no commit, so there is no head to land %s at' "$id"; return 1; }
  line_published_event "$POKER_RUN_PLAN" "row=$id" "commit=$head" kind=record by=orchestrator "why=$ev" >/dev/null 2>&1 \
    || { printf 'the run'"'"'s log cannot take the landing of %s' "$id"; return 1; }
  line_landing_writes "$POKER_RUN_PLAN" "$id" "$head" "$(iso_now)" >/dev/null 2>&1 || :
  printf 'its run at %s, %s%s, at the working head %s' "${ph:0:12}" "$ev" "${ow:+, red: $ow owed to the rows born of it}" "${head:0:12}"
}

# tick_unlanded_tree <row> <writer> <Files cell> <tree> -> one NOT-LANDED line, on every tick, for a writer
# whose tree holds its record and a clean commit past the working head, and that is not landing.
tick_unlanded_tree() {
  local id="$1" writer="$2" tree="$4" recs th wh n sw
  case "$tree" in /*) ;; *) tree="$REPO_REAL/${tree#./}" ;; esac
  [ -d "$tree" ] && [ ! -L "$tree" ] || return 0
  recs="$(printf '%s\n' "$3" | tr ',' '\n' | /usr/bin/grep 'record/' | paste -sd, -)"
  units_record_stands "$POKER_RUN_PLAN" "$id" "$recs" "$tree" "$(docs_root "$tree" 2>/dev/null)" || return 0
  th="$(git -C "$tree" rev-parse --verify -q HEAD 2>/dev/null)" || return 0
  bionic_need proof.sh proof_branch_head >/dev/null 2>&1 || return 0
  wh="$(proof_branch_head "$POKER_RUN_PLAN" "$REPO_REAL" 2>/dev/null)" && [ -n "$wh" ] || return 0
  n="$(git -C "$tree" rev-list --count "$wh..$th" 2>/dev/null)"
  case "$n" in ''|*[!0-9]*|0) return 0 ;; esac
  [ -z "$(git -C "$tree" status --porcelain --untracked-files=no 2>/dev/null)" ] || return 0
  landing_carrier_names "$POKER_RUN_PLAN" | /usr/bin/grep -qxF -- "$writer" && return 0
  sw="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/spawn-worktree.sh"
  tick_owe NOT-LANDED "$id" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED $id — $(clean "$writer") met its record and committed ${th:0:12} in $(clean "$tree"), and has not landed: its last act, from that tree, is bash $sw ready --within <seconds under its Bash timeout>" "${th:0:12}"
}

# tick_plan_memoised <command> [args…] -> runs it with the bound plan's table parsed once (`units_memoised`).
tick_plan_memoised() {
  if [ -n "${SCHED_PLAN:-}" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
    units_memoised "$SCHED_PLAN" "$@"
  else
    "$@"
  fi
}

# ---------------------------------------------------------------- is this row too quiet?

# A live run is not a quiet one: a writer blocked in `ready --within` touches no mtime. A row with a landing
# carrier or an open gate request is ACTIVE (`row_live_run`); otherwise the mtimes decide.
# Set in hooks/session-poker.sh, before any part loads: TICK_CARRIERS, TICK_CARRIERS_READ.
#
# Starts a drainer, detached, when the line holds a queued entry and no drainer holds its lock.
tick_drain_revive() {
  local rec ent="" r o c
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] && bionic_need line.sh line_drain_ensure || return 0
  rec="$(_wt_proofs_path "$REPO_REAL" "$SCHED_PLAN" 2>/dev/null)" && line_held "$rec" || return 0
  [ -f "$(_line_drain_log "$rec")" ] || return 0
  _line_held_live "$(_line_drain_lock "$rec")" && return 0
  tick_line_entries "$SCHED_PLAN"
  while IFS=$'\t' read -r r _ _ _ _ _ o _ c _; do
    [ "$c" = - ] && [ "$o" != stalled ] && { ent="$r"; break; }
  done <<EOF
$TICK_CARRIERS
EOF
  [ -n "$ent" ] || return 0
  line_drain_ensure "$SCHED_PLAN" "$rec" && say "DRAIN ${ent} — no drainer carried the line's open entries; pid ${DETACH_PID} carries them now"
}
tick_line_entries() {  # <plan> -> TICK_CARRIERS, the line's present entries as `_line_entries` prints them, read once a tick
  local rec
  [ "$TICK_CARRIERS_READ" = yes ] && return 0
  TICK_CARRIERS_READ=yes
  bionic_need line.sh _line_entries || return 0
  rec="$(_wt_proofs_path "$REPO_REAL" "$1" 2>/dev/null)" || rec=""
  [ -n "$rec" ] && line_held "$rec" || return 0
  TICK_CARRIERS="$(_line_entries "$rec" "" 2>/dev/null | awk -F'\t' '$4 == "yes"')"
}
landing_carrier_names() {  # <plan> -> the names of the entries the line holds present, one a line
  tick_line_entries "$1"
  [ -z "$TICK_CARRIERS" ] || printf '%s\n' "$TICK_CARRIERS" | awk -F'\t' '$2 != "" { print $2 }'
}
row_live_run() {  # <roster-state row> -> 0 when the row's agent has a live landing carrier or an open gate request
  local row="$1" name who s names=""
  name="$(line_field "$row" name)"
  [ -n "$name" ] || return 1
  if [ -n "${POKER_RUN_PLAN:-}" ] && [ -f "$POKER_RUN_PLAN" ]; then
    landing_carrier_names "$POKER_RUN_PLAN" | /usr/bin/grep -qxF -- "$name" && return 0
  fi
  declare -F gate_asked >/dev/null 2>&1 || return 1
  # The gate spells the agent as booked.sh does (lib/gate.sh `_gate_marker`).
  who="${name//[!A-Za-z0-9._+-]/_}"
  for s in "$SESSION_ID" "$(line_field "$row" session)" "$(line_field "$row" adopted_from)"; do
    [ -n "$s" ] && names="${names}${s}:${who}
"
  done
  [ -n "$names" ] && printf '%s' "$names" | gate_asked >/dev/null 2>&1
}

# Set in hooks/session-poker.sh, before any part loads: TICK_QUIET_MTIME, TICK_QUIET_CHANNEL, TICK_QUIET_AGE,
# TICK_QUIET_CAD.
row_quiet() {  # <roster-state row> <now epoch> -> 0 quiet, 1 alive, 2 nothing to observe
  local row="$1" now="$2" cad cad_s prog pm=0 id proj tx lm=0

  TICK_QUIET_MTIME=""; TICK_QUIET_CHANNEL=""; TICK_QUIET_AGE=""; TICK_QUIET_CAD=""
  OBS_DELIV_STATE=none
  OBS_LOG_MTIME=0; OBS_LOG_AGE=0
  OBS_PROGRESS_STATE=unnamed; OBS_PROGRESS_AGE=0
  OBS_CADENCE_S="$OBSERVE_CADENCE_DEFAULT_S"

  # The declared cadence, or the library's default.
  cad="$(line_field "$row" cadence)"
  if [ -n "$cad" ]; then
    cad_s="$(parse_seconds "$cad")" && [ -n "$cad_s" ] && OBS_CADENCE_S="$cad_s"
  fi
  TICK_QUIET_CAD="$OBS_CADENCE_S"

  # CHANNEL 1 — the contracted progress artifact, as the row spells it.
  prog="$(adopt_abs "$(line_field "$row" progress)" "$REPO_REAL")"
  if [ -n "$prog" ] && [ -f "$prog" ]; then
    OBS_PROGRESS_STATE=present
    pm="$(file_mtime "$prog" || echo 0)"
    OBS_PROGRESS_AGE=$(( now - pm ))
    [ "$OBS_PROGRESS_AGE" -lt 0 ] && OBS_PROGRESS_AGE=0
  fi

  # CHANNEL 2 — the agent's transcript.
  tx=""
  id="$(line_field "$row" agent_id)"
  if [ -n "$id" ]; then
    # The newest copy anywhere in the project: after a second `/clear` it lives under an adopter no field names.
    proj="$(agent_project_dir_for "$SESSION_ID")" || proj=""
    tx=""
    [ -n "$proj" ] && { tx="$(agent_log_newest "$id" "$proj")" || tx=""; }
    if [ -n "$tx" ]; then
      OBS_LOG_MTIME="$(file_mtime "$tx" || echo 0)"
      lm="$OBS_LOG_MTIME"
      OBS_LOG_AGE=$(( now - OBS_LOG_MTIME ))
      [ "$OBS_LOG_AGE" -lt 0 ] && OBS_LOG_AGE=0
    fi
  fi

  [ "$OBS_PROGRESS_STATE" = present ] || [ "$lm" -gt 0 ] || return 2

  # The newer mtime is shown: the row is quiet only if both channels are.
  if [ "$lm" -gt "$pm" ]; then
    TICK_QUIET_CHANNEL="transcript $tx"
    TICK_QUIET_MTIME="$(epoch_iso "$lm")"
    TICK_QUIET_AGE="$OBS_LOG_AGE"
  else
    TICK_QUIET_CHANNEL="progress $prog"
    TICK_QUIET_MTIME="$(epoch_iso "$pm")"
    TICK_QUIET_AGE="$OBS_PROGRESS_AGE"
  fi

  [ "$(observe_class)" = idle ] && return 0
  return 1
}

# ---------------------------------------------------------------- the decision line
#
# The tick's last line. `decision=` is the ranked maximum DISARM > NOTIFY > FILL > QUIET; the trailing fields print
# only when they carry something, so the `decision=|total=|open=` run stays adjacent for its readers.
tick_decision_line() {  # <decision> <total> <open> [rows] [detail] [fill ids] [tree paths] [gate]
  local line
  line="$(printf '%s|at=%s|session=%s|decision=%s|total=%s|open=%s' \
    "$POKER_DECISION_SCHEMA" "$(iso_now)" "$SESSION_ID" "$1" "$2" "$3")"
  [ -n "${4:-}" ] && line="${line}|rows=${4}"
  [ -n "${5:-}" ] && line="${line}|detail=${5}"
  [ -n "${6:-}" ] && line="${line}|fill=${6}"
  [ -n "${7:-}" ] && line="${line}|trees=${7}"
  [ -n "${8:-}" ] && line="${line}|gate=${8}"
  printf '%s\n' "$line"
}

# ---------------------------------------------------------------- the run waits only on the person
#
# tick_waits_only_on_person -> rc 0 when only the person can move the run: QUIET, nothing open, ready, filled or
# detached, undelivered, its plan readable, no pull request open, and every open ask on the person (the sitrep's
# gather, so the status line agrees). rc 1 otherwise, TICK_REST_WHY naming the first fact. Prints nothing.
tick_waits_only_on_person() {
  TICK_REST_WHY=""
  [ "${TICK_DECISION:-}" = QUIET ] || { TICK_REST_WHY=decision; return 1; }
  [ "${OPEN_ROSTER:-1}" = 0 ] || { TICK_REST_WHY=open-row; return 1; }
  [ -z "${TICK_ORPHANS:-}" ] || { TICK_REST_WHY=orphan-row; return 1; }
  case "${SCHED_READY_ALL:-}${SCHED_FILL:-}" in *[!\ ]*) TICK_REST_WHY=ready; return 1 ;; esac
  if [ -n "${TICK_RUNS_KEY:-}" ] || tick_runs_out || tick_drainer_out; then TICK_REST_WHY=detached-run; return 1; fi
  ! tick_run_delivered || { TICK_REST_WHY=delivered; return 1; }
  [ -n "${SCHED_PLAN:-}" ] || { TICK_REST_WHY=no-plan; return 1; }
  [ "${POKER_RUN_OPEN:-}" != unreadable ] || { TICK_REST_WHY=plan-unreadable; return 1; }
  tick_run_pr_open "$SCHED_PLAN"
  [ $? -eq 1 ] || { TICK_REST_WHY=pull-request; return 1; }
  sitrep_tick_gather "$SCHED_PLAN"
  sitrep_waits_only_on_you && return 0
  if [ "${SG_UNREAD+set}" != set ] || [ -n "$SG_UNREAD" ]; then TICK_REST_WHY=asks-unread
  else
    case "$(sitrep_owed_counts)" in
      '0 '*) TICK_REST_WHY=no-ask ;;
      *) TICK_REST_WHY=ask-on-event ;;
    esac
  fi
  return 1
}

tick_stuck_report() {
  local head st q s subj="" run="" qs=""
  [ "${TICK_DECISION:-}" = QUIET ] && [ "${OPEN_ROSTER:-1}" = 0 ] && [ "${TICK_REST_WHY:-}" = no-ask ] || return 0
  tick_line_entries "$SCHED_PLAN"; [ -z "${TICK_CARRIERS:-}" ] || return 0
  bionic_need proof.sh facts_reviews && bionic_need units.sh _units_floor_state || return 0
  _proof_roots_load
  head="$(proof_branch_head "$SCHED_PLAN" "$REPO_REAL" 2>/dev/null)" || return 0
  st="$(_units_floor_state "$SCHED_PLAN")"
  case "$st" in covered*) ;; owed"	"*) subj=regression; run="run the regression (${st#owed	})" ;;
    *) subj=regression; run="run the regression (the whole run)" ;; esac
  while IFS=$'\t' read -r q _ s _; do
    case "$s" in uncovered|absent|failing) subj="${subj:+$subj }$q"; qs="${qs:+$qs }$q" ;; esac
  done <<< "$(facts_reviews "$SCHED_PLAN" "$head" 2>/dev/null)"
  [ -n "$subj" ] || return 0
  [ -z "$qs" ] || run="${run:+$run, }dispatch the reviews ($qs)"
  tick_owe STUCK "$subj" "only you can move it: $run" "STUCK at ${head:0:8} — no row open, nothing ready, no ask, and the head owes $subj: $run" "${head:0:12}"
}

tick_orphan_report() {
  local out rc id nm
  TICK_ORPHANS=""
  [ "${OPEN_ROSTER:-1}" = 0 ] && [ -n "${SCHED_PLAN:-}" ] && [ "${POKER_RUN_OPEN:-}" != unreadable ] || return 0
  out="$(bionic_need patrol.sh patrol_rows_orphan \
    && tick_plan_memoised patrol_rows_orphan "$SCHED_PLAN" "$(landing_carrier_names "$SCHED_PLAN")")"; rc=$?
  [ "$rc" -ne 0 ] || [ -n "$out" ] || return 0
  ! { bionic_need reader.sh reader_main && reader_main "$SCHED_PLAN" pr >/dev/null 2>&1; } || return 0
  TICK_ORPHANS="${out:-unread}"
  [ "$rc" -eq 0 ] || { tick_owe "GONE?" unread ListAgents "GONE? — the rosters cannot be read"; return 0; }
  while IFS=$'\t' read -r id nm; do
    id="$(clean "$id")"
    tick_owe GONE "$id" "on no roster: dispatch it again" "GONE $id — active under $(clean "$nm"), on no roster: dispatch it again"
  done <<EOF
$out
EOF
}

# tick_runs_out -> rc 0 when a row of this roster has a detached run alive. A subshell, to keep RUN_* unmoved.
tick_runs_out() (
  [ -f "${ROSTER_FILE:-}" ] && [ ! -L "$ROSTER_FILE" ] || exit 1
  for n in $(awk -F'|' "$_LINE_FIELDS_AWK"'/[|]run_log=/ && (n = line_kv("name")) != "" { print n }' "$ROSTER_FILE" | LC_ALL=C sort -u); do
    run_load_row "$(run_row_of "$ROSTER_FILE" "$n")" "$ROSTER_FILE" || continue
    run_read
    [ "$RUN_STATE" != RUNNING ] || exit 0
  done
  exit 1
)

# tick_drainer_out -> rc 0 when the bound plan's line has a live drainer: a landing being proved is work out.
tick_drainer_out() {
  local rec
  [ -n "${SCHED_PLAN:-}" ] && bionic_need line.sh _line_drain_lock || return 1
  rec="$(_wt_proofs_path "$REPO_REAL" "$SCHED_PLAN" 2>/dev/null)" && [ -n "$rec" ] || return 1
  _line_held_live "$(_line_drain_lock "$rec")"
}

# tick_run_delivered -> rc 0 when the run reads delivered, read once a tick.
tick_run_delivered() {
  [ -n "${TICK_RUN_STATE:-}" ] || TICK_RUN_STATE="${RUN_STATE_RAW:-}"
  [ -n "$TICK_RUN_STATE" ] || TICK_RUN_STATE="$(run_state "$REPO_REAL" "$SESSION_ID" 2>/dev/null)"
  [ "${TICK_RUN_STATE%%|*}" = delivered ]
}

# tick_run_pr_open <plan> -> rc 0 when the run's log holds its pull request and no unmerged close (the
# `pr-closed:<branch>` ask), 1 when it holds none or that close, 2 when the log cannot be read. Asks no host.
tick_run_pr_open() {
  local pr rc asks l b=""
  [ -n "${1:-}" ] && [ -f "$1" ] || return 2
  bionic_need reader.sh reader_main || return 2
  bionic_need line.sh line_merge_ask_key || return 2
  pr="$(reader_main "$1" pr 2>/dev/null)"; rc=$?
  [ "$rc" -ne 1 ] || return 1
  [ "$rc" -eq 0 ] || return 2
  asks="$(reader_main "$1" asks 2>/dev/null)" || return 2
  while IFS= read -r l; do case "$l" in branch=*) b="${l#branch=}"; break ;; esac; done <<< "$pr"
  case "$asks" in *"|key=$(line_merge_ask_key "$b")|"*) return 1 ;; esac
  return 0
}

# tick_pr_watched -> rc 0 when the run is undelivered, its plan readable and its pull request open.
tick_pr_watched() {
  [ -n "${SCHED_PLAN:-}" ] && [ "${POKER_RUN_OPEN:-}" != unreadable ] || return 1
  ! tick_run_delivered || return 1
  tick_run_pr_open "$SCHED_PLAN"
}

# tick_watch_facts <file> -> writes `watch-facts/v1|rest=yes` (ON-YOU, resending the asks due) or
# `watch-facts/v1|rest=no|why=<fact>`, with `|plan=unreadable`, `|pr=open`, `|still=yes` (no clock can move it),
# then `root=`, `plan=` and, after the tick's own room append, `own=<bytes> <log>` lines, for the watcher's pass.
tick_watch_facts() {  # <file>
  local f="${1:-}" line more="" still=""
  [ -n "$f" ] && [ ! -L "$f" ] || return 0
  if [ "${TICK_DECIDED:-}" = ON-YOU ]; then line="watch-facts/v1|rest=yes"
    ! declare -F owed_resend >/dev/null 2>&1 || OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_resend "${SG_ASKS:-}"
    declare -F notify_declared >/dev/null 2>&1 && ! notify_declared && still=1
  else line="watch-facts/v1|rest=no|why=${TICK_REST_WHY:-unknown}"
    case "${TICK_REST_WHY:-}" in pull-request|no-ask|ask-on-event) still=1 ;; esac
  fi
  [ "${POKER_RUN_OPEN:-}" != unreadable ] || line="${line}|plan=unreadable"
  tick_pr_watched && line="${line}|pr=open" && more=1
  [ -z "$still" ] || line="${line}|still=yes"
  [ -z "$more$still" ] || more="root=${REPO_REAL}"$'\n'"plan=${SCHED_PLAN}"$'\n'
  [ -z "${TICK_ROOM_OWN:-}" ] || more="${more}own=${TICK_ROOM_OWN}"$'\n'
  printf '%s\n%s' "$line" "$more" > "$f" 2>/dev/null || :
}

  poker_verb_tick() {
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "A tick answers for ONE session's roster, so without the key there is nothing to read."
      exit 3
    fi

    # A session that never invoked /bionic:canonical-sdlc is decided nothing about: one line, exit 0.
    # [WALL: tests/session-poker.test.sh]
    # The told file, read by a session no run engages (DELIVERED) and by an engaged one (the line's events).
    LT_TOLD="$(project_root "$PWD")/.bionic/tmp/line-told-${SESSION_ID}.state"
    if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
      tick_delivered "$(project_root "$PWD")"
      say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
      exit 0
    fi

    # The walk, before anything is written: the claim below may create a state directory the walk would choose.
    TICK_ROOT_WALK="$(project_root_candidates "$PWD")"
    TICK_ROOT_TAG="$(printf '%s\n' "$TICK_ROOT_WALK" | tail -1 | awk -F'\t' '{ print $2 }')"

    # One tick of a session at a time (`tick_run_claim`): a tick that finds a live one exits 0. Root resolved once.
    TICK_RUN_ROOT=""
    TICK_ROOT="$(tick_state_root)" || TICK_ROOT=""
    if [ -n "$TICK_ROOT" ] && tmp_dir_ok "$TICK_ROOT/.bionic/tmp"; then
      TICK_RUN_ROOT="$TICK_ROOT"
      _tr_held="$(tick_run_claim "$TICK_RUN_ROOT" "$SESSION_ID" "$$")"
      case $? in
        0) trap 'tick_run_release "$TICK_RUN_ROOT" "$SESSION_ID" "$$"' EXIT ;;
        1) say "TICK-RUNNING — pid ${_tr_held%% *}, started ${_tr_held#* }, is this session's tick; this one exits"
           exit 0 ;;
        *) TICK_RUN_ROOT=""
           die "WARN — the running tick's record could not be written; this tick runs unrecorded." ;;
      esac
    fi

    # The session's own tick alone writes its marks (the digest, the told file): a watcher's pass reads the run, never
    # what the session was shown.
    TICK_MARKS=1; [ -z "${BIONIC_WATCH_FACTS:-}" ] || TICK_MARKS=""
    [ -z "${BIONIC_COUNT:-}" ] || printf 'tick poker_verb_tick\n' 2>/dev/null >>"$BIONIC_COUNT" || :
    # Every line below is buffered; the exit trap prints it, or `poker: unchanged since <at> — decision=<band>` when
    # the decision hashes as the last tick's (under the whole buffer when the pass runs the tick), and writes the
    # digest. stderr is not held.
    TICK_BUF="$(mktemp "${TMPDIR:-/tmp}/bionic-poker-tick.XXXXXX" 2>/dev/null)" || TICK_BUF=""
    # One regression state per tick, for both memoised parses.
    [ -z "$TICK_BUF" ] || _UNITS_MEMO_FLOOR="$TICK_BUF.floor"
    TICK_DIGEST=""; TICK_UNCHANGED=no; TICK_SINCE=""; TICK_DECIDED=""; TICK_DUTY=owed; TICK_CHANGE=""; TICK_CHANGE_STORE=""
    TICK_REST_WHY=decision; TICK_ONYOU=""; TICK_ONYOU_KEY=""
    TICK_PLAN_CUR=""; TICK_PLAN_ROWS=""; TICK_PLAN_IDS=""
    TICK_GATE_KEYS=""; TICK_GATE_NEW=""; TICK_GATE_FIELD=""; TICK_LANDINGS=""; TICK_RUNS_LINES=""; TICK_RUNS_KEY=""
    TICK_DIGEST_FILE="$(tick_digest_file "$SESSION_ID")" || TICK_DIGEST_FILE=""
    # doctor.sh `--restart-lines`' row for this session, said first on every tick.
    TICK_RESTART=""; TICK_RESTART_KEY=""
    TICK_RESTART_ROW="$(bash "$BIONIC_LIB/../doctor.sh" --restart-lines 2>/dev/null \
      | awk -F'\t' -v s="$SESSION_ID" 'NF >= 5 && $2 == s { print; exit }')"
    if [ -n "$TICK_RESTART_ROW" ]; then
      IFS=$'\t' read -r _tr_pid _ _ _tr_classes _tr_reload <<< "$TICK_RESTART_ROW"
      TICK_RESTART_KEY="${_tr_classes}|${_tr_reload}"
      if [ "${_tr_reload:--}" != - ]; then
        TICK_RESTART="restart needed — ${_tr_classes} changed after this session loaded them, or reloaded since ${_tr_reload} (pid ${_tr_pid}): exit claude and start it again"
      else
        TICK_RESTART="restart needed — ${_tr_classes} changed after this session loaded them (pid ${_tr_pid}): exit claude and start it again"
      fi
    fi
    tick_emit() {
      local rc=$?
      [ -n "$TICK_BUF" ] || { [ -z "$TICK_RUN_ROOT" ] || tick_run_release "$TICK_RUN_ROOT" "$SESSION_ID" "$$"; exit "$rc"; }
      exec 1>&3 3>&-
      # The restart the watcher already woke for (its record's `told=`) is said, and owed no more.
      if [ -z "$TICK_RESTART" ]; then :
      elif [ -z "$TICK_MARKS" ] && [ "$TICK_RESTART_KEY" = "$(watch_told_key "$TICK_ROOT" "$SESSION_ID")" ]; then say "$TICK_RESTART"
      else tick_owe restart "" "$WATCH_RESTART_ACT" "$TICK_RESTART"; fi
      [ -z "${TICK_DECIDED:-}" ] || sitrep_tick_line "${SCHED_PLAN:-}"  # THE TICK'S ONE-LINE SITREP, EVERY TICK
      [ -z "${BIONIC_WATCH_FACTS:-}" ] || [ -z "${TICK_DECIDED:-}" ] || tick_watch_facts "$BIONIC_WATCH_FACTS" >/dev/null 2>&1
      if [ "$TICK_UNCHANGED" = yes ]; then
        # Nothing changed since this session's last print but a landing or a delivery, each marked once in its told file.
        /usr/bin/grep -E '^poker: (LANDED|DELIVERED) ' "$TICK_BUF" 2>/dev/null
        say "unchanged since ${TICK_SINCE} — decision=${TICK_DECIDED}"
      else
        # The landing line prints above the buffer; it never makes a tick changed.
        [ -z "$TICK_LANDINGS" ] || say "$TICK_LANDINGS"
        [ -z "${TICK_RUNS_LINES:-}" ] || printf '%s\n' "$TICK_RUNS_LINES"
        cat "$TICK_BUF" 2>/dev/null
      fi
      rm -f "$TICK_BUF" "$TICK_BUF.floor" 2>/dev/null
      if [ -n "$TICK_DIGEST" ] && [ -n "$TICK_MARKS" ]; then
        write_tick_digest "$SESSION_ID" "$TICK_DIGEST" "$TICK_SINCE" "$TICK_DECIDED" "$TICK_DUTY" "$TICK_CHANGE_STORE" "${UNITS_LIVE_HEAD:-}" "$TICK_PLAN_CUR" "$TICK_PLAN_ROWS" "${UNITS_FACTS_STATE:-}" "${TICK_RECONCILE:-}" "$TICK_PLAN_IDS" \
          || die "WARN — the tick digest could not be written; the next tick prints in full."
      fi
      [ -z "$TICK_RUN_ROOT" ] || tick_run_release "$TICK_RUN_ROOT" "$SESSION_ID" "$$"
      exit "$rc"
    }
    if [ -n "$TICK_BUF" ]; then
      exec 3>&1 1>"$TICK_BUF"
      trap tick_emit EXIT
    fi

    # The decision, hashed by whichever arm decides, before it prints its sentence: the band, the counts,
    # `current:`, every row's verdict and the named lines by kind and subject, never an instant or an age. A new
    # gate request raises NOTIFY. The task-list duty is owed only when a status or the ready set moved, or the plan.
    tick_change_rows() {  # -> the plan's id|status lines in table order, then its ready set
      units_rows "$SCHED_PLAN" 2>/dev/null | awk -F'\t' 'NF { print $1 "|" $10 }'
      printf 'ready=%s\n' "$(tick_words fill_ready_set "$SCHED_PLAN" 99999 0)"
    }
    # RECONCILE is owed when the digest's `current:` was 3 and is 4 now (`step4`), or the table grew (`grew`).
    TICK_RECONCILE=""
    tick_plan_moved() {  # -> 0 when the digest's last reading of the plan is behind this one
      local pc pr
      TICK_RECONCILE=""
      pc="$(tick_digest_field "$TICK_DIGEST_FILE" plan_current)"
      pr="$(tick_digest_field "$TICK_DIGEST_FILE" plan_rows)"
      if [ "$pc" = 3 ] && [ "$TICK_PLAN_CUR" = 4 ]; then TICK_RECONCILE=step4; return 0; fi
      case "$pr" in ''|*[!0-9]*) return 1 ;; esac
      [ -n "$TICK_PLAN_ROWS" ] && [ "$TICK_PLAN_ROWS" -gt "$pr" ] || return 1
      TICK_RECONCILE=grew
    }
    # The rows added since the last tick, by the ids the digest holds, or past its count; the list is never read.
    tick_grown_entries() {
      local n id step task e="" k=0 seen
      seen="$(tick_digest_field "$TICK_DIGEST_FILE" plan_ids)"
      n=$(( TICK_PLAN_ROWS - $(tick_digest_field "$TICK_DIGEST_FILE" plan_rows) ))
      while IFS=$'\t' read -r id step _ task _; do
        e="${e:+$e; }$step/$id: $(clean_whole "$(plan_task_title "$task")")"; k=$((k + 1))
      done <<< "$(units_rows "$SCHED_PLAN" 2>/dev/null | if [ -n "$seen" ]; then
        awk -F'\t' -v seen=",$seen," 'index(seen, "," $1 ",") == 0'
      else tail -n "$n"; fi)"
      say "RECONCILE — the ## Tasks table grew since the last tick: add the task-list $([ "$k" -gt 1 ] && echo entries || echo entry) $e at the end of the list"
    }
    tick_conclude() {  # <decision before the gate>
      local cur="" prev="" rows a b l
      TICK_DECIDED="$1"
      if [ -n "$TICK_GATE_NEW" ] && [ "$1" != DISARM ]; then
        TICK_DECIDED=NOTIFY
      fi
      if [ -n "${SCHED_PLAN:-}" ] && [ -f "${SCHED_PLAN:-}" ]; then
        cur="$(_sched_plan_current_field "$SCHED_PLAN")"
      fi
      TICK_CHANGE="none"
      if [ -n "${SCHED_PLAN:-}" ] && [ -f "${SCHED_PLAN:-}" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
        # The rows and the ready set are worked out once, and the fingerprint, the count and the ids read from them.
        rows="$(tick_plan_memoised tick_change_rows; printf x)"; rows="${rows%x}"
        read -r a b _ < <(printf '%s' "$rows" | cksum); TICK_CHANGE="$a-$b"
        TICK_PLAN_CUR="$(sched_plan_current "$SCHED_PLAN")"
        TICK_PLAN_ROWS=0; TICK_PLAN_IDS=""
        while IFS= read -r l || [ -n "$l" ]; do
          case "$l" in ready=*) continue ;; esac
          [ "$TICK_PLAN_ROWS" -eq 0 ] || TICK_PLAN_IDS="$TICK_PLAN_IDS,"
          TICK_PLAN_IDS="$TICK_PLAN_IDS${l%%|*}"; TICK_PLAN_ROWS=$((TICK_PLAN_ROWS + 1))
        done < <(printf '%s' "$rows")
      fi
      if [ -n "$TICK_BUF" ]; then
        TICK_DIGEST="$( {
          printf 'change=%s\n' "$TICK_CHANGE"
          printf 'decision=%s|total=%s|open=%s|notify=%s|fill=%s|trees=%s\n' "$1" "$TOTAL" "$OPEN" \
            "${NOTIFY_ROWS:-}" "${SCHED_FILL:-}" "${LEASE_TREES:-}"
          printf 'room=%s|current=%s\n' "${SCHED_GATE_ROOM:-}" "$cur"
          [ -z "$TICK_GATE_KEYS" ] || printf 'gate=%s\n' "$TICK_GATE_KEYS"
          # The ask an ON-YOU tick names is news when it changes; its age is not.
          [ -z "$TICK_ONYOU_KEY" ] || printf 'on-you=%s\n' "$TICK_ONYOU_KEY"
          [ -z "${TICK_RUNS_KEY:-}" ] || printf '%s\n' "$TICK_RUNS_KEY"
          # Which arm names each NOTIFY row: a second arm naming a row already named is news.
          [ -z "${TICK_NOTIFY_ARMS:-}" ] || printf 'arms=%s\n' "$TICK_NOTIFY_ARMS"
          printf '%s\n' "$VERDICT_OUT" | awk -F'|' "$_LINE_FIELDS_AWK"'
            $1 == "landing-verdict/v1" { print line_kv("name") "|" line_kv("state") "|" line_kv("acked") }' | LC_ALL=C sort
          [ -z "${US_NOTIFY_IDS:-}" ] || printf 'unchecked=%s\n' "$US_NOTIFY_IDS"
          awk '
            $1 != "poker:" { next }
            $2 == "note:" { print $3, $4, $5; next }
            $2 == "NOTIFY" && index($0, " started without its checks: ") > 0 { print; next }
            $2 ~ /^(STANDDOWN|held|GONE|GONE\?|DUPLICATE-SESSION|DUPLICATE-START|HELD|LEDGER|LAUNCHED|NOT-RECORDED|RANGE|NOTIFY|SPLIT|WIDTH)$/ { print $2, $3, $4 }
            $2 == "RETURNED" { print $2, $3, $4, $5 }
            $2 == "NOT-LANDED" { print }
            $2 == "WAITING" { print $2, $3, $7 }
            # A planned whole run due is news: its row and its head are in the line.
            $2 == "DUE" { print $2, $3, $5 }
            # An open check is told once: a new one, or one settled, moves the hash.
            $2 == "FINDING" && $6 == "check" { print $2, $3, $6 }
          ' "$TICK_BUF" | LC_ALL=C sort
        } | cksum )"
        read -r a b _ <<< "$TICK_DIGEST"; TICK_DIGEST="$a-$b"
      fi
      # A QUIET or ON-YOU tick owes nothing, so it stores the fingerprint it read: a move it saw stays owed.
      TICK_CHANGE_STORE="$TICK_CHANGE"
      if [ "$TICK_DECIDED" = QUIET ] || [ "$TICK_DECIDED" = ON-YOU ]; then
        prev="$(tick_digest_field "$TICK_DIGEST_FILE" change)"
        [ -n "$prev" ] && TICK_CHANGE_STORE="$prev"
      fi
      prev="$(tick_digest_field "$TICK_DIGEST_FILE" digest)"
      if [ -n "$TICK_DIGEST" ] && [ "$1" != DISARM ] && [ "${SCHED_OVER:-}" != yes ] \
         && [ "$TICK_DIGEST" = "$prev" ]; then
        TICK_UNCHANGED=yes
        TICK_SINCE="$(tick_digest_field "$TICK_DIGEST_FILE" since)"
        [ -n "$TICK_SINCE" ] || TICK_SINCE="$(iso_now)"
        TICK_DUTY=none
        return 0
      fi
      TICK_SINCE="$(iso_now)"
      TICK_DUTY=none
      # The duty is printed: the Patrol prompt and the stop wall name this line.
      if tick_plan_moved; then
        TICK_DUTY=owed
        case "$TICK_RECONCILE" in
          step4) say "RECONCILE — the plan moved from approval into Step 4 since the last tick: TaskList, and add an entry for each row the list lacks" ;;
          *)     tick_grown_entries ;;
        esac
      elif [ "$TICK_DECIDED" != QUIET ] && [ "$TICK_DECIDED" != ON-YOU ] && [ "$TICK_CHANGE" != "$(tick_digest_field "$TICK_DIGEST_FILE" change)" ]; then
        TICK_DUTY=owed
        say "RECONCILE — a ## Tasks status or the ready set changed since the last tick: TaskList, and bring the task list in line with the plan"
      fi
      tick_write_orders
      return 0
    }

    # The ranked band, shared by both arms that decide.
    tick_band() { tick_plan_memoised _tick_band; }
    _tick_band() {  # -> TICK_DECISION, the band left standing once tick_conclude has run
      tick_orphan_report
      TICK_DECISION=QUIET
      [ -n "$SD_ORDER_NAMES" ] && TICK_DECISION=STANDDOWN
      [ -n "${SCHED_FILL:-}" ] && TICK_DECISION=FILL
      [ -n "$NOTIFY_ROWS" ] && TICK_DECISION=NOTIFY
      # ON-YOU: a QUIET only the person can end.
      if [ "$TICK_DECISION" = QUIET ] && [ -z "$TICK_GATE_NEW" ] && tick_waits_only_on_person; then
        TICK_DECISION=ON-YOU; tick_on_you_ask
      fi
      # A gate request raises NOTIFY in tick_conclude.
      tick_conclude "$TICK_DECISION"
      TICK_DECISION="$TICK_DECIDED"
    }
    # tick_on_you_ask -> TICK_ONYOU, the oldest ask on the person as `<key> open <age>, holds <what>` and how many more,
    # and TICK_ONYOU_KEY its key, read from the gather the predicate just read.
    tick_on_you_ask() {
      local k h e n age=""
      IFS=$'\t' read -r k h e n <<< "$(printf '%s\n' "${SG_ASKS:-}" | awk -F'\t' '
        NF >= 2 && $1 != "" && ($5 == "" || $5 == "user") { n++
          if (k == "" || ($6 ~ /^[0-9]+$/ && (e !~ /^[0-9]+$/ || $6 + 0 < e + 0))) { k = $1; h = $2; e = $6 } }
        END { if (n) printf "%s\t%s\t%s\t%d\n", k, h, (e == "" ? "-" : e), n }')"
      case "$e" in ''|*[!0-9]*) ;; *) age=" $(fmt_age "$(( $(time_now) - e ))")" ;; esac
      TICK_ONYOU_KEY="$k"
      TICK_ONYOU="${k} open${age}, holds ${h:-nothing}"
      [ "${n:-1}" -le 1 ] || TICK_ONYOU="${TICK_ONYOU}; and $((n - 1)) more on you"
    }
    # tick_on_you_say -> the ON-YOU sentence, and the no-channel line when no channel is declared.
    tick_on_you_say() {
      local u
      say "ON-YOU — the run waits only on you: ${TICK_ONYOU}"
      declare -F owed_unheard >/dev/null 2>&1 && u="$(owed_unheard)" && say "$u"
      return 0
    }
    # The FILL sentence, naming too the ready rows the width parked, which the stop wall asks for once a FILL row waits.
    tick_fill_sentence() {
      say "FILL — ${SCHED_FILL} named for dispatch; the decision line carries them${SCHED_BEHIND:+ · behind the gap: ${SCHED_BEHIND} — a FILL row made to wait frees its slot for them; dispatch them, or make each wait, in the same turn}."
    }

    # The stop orders, written once the decision is known; an unchanged tick showed no STANDDOWN and writes none.
    SD_ORDER_NAMES=""; SD_LOAD_NAME=""
    tick_write_orders() {
      local n out
      for n in $SD_ORDER_NAMES; do
        # A pass orders a name no standing order names yet.
        [ -n "$TICK_MARKS" ] || ! tick_order_stands "$n" || continue
        if [ -f "$ORDERS" ]; then
          out=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                 CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                 bash "$ORDERS" order "$n" --by patrol 2>&1 ) \
            || tick_owe STANDDOWN "$n" "met: TaskStop it, or keep it up with the hold verb" "STANDDOWN ${n} — the order could NOT be written, so the stop gate will still ask: $(clean "$(printf '%s' "$out" | head -1)")"
        else
          tick_owe STANDDOWN "$n" "met: TaskStop it, or keep it up with the hold verb" "STANDDOWN ${n} — sibling hooks/stop-orders.sh not found, so no order was written; order it yourself before stopping."
        fi
      done
      return 0
    }

    # The sweeper is this script's sibling — same resolution as hooks/landing-gate.sh's.
    case "$0" in */*) TICK_HERE="${0%/*}" ;; *) TICK_HERE=. ;; esac
    SWEEPER="$(cd "$TICK_HERE" 2>/dev/null && pwd)/session-sweeper.sh"
    if [ ! -f "$SWEEPER" ]; then
      die "REFUSED — sibling hooks/session-sweeper.sh not found; nothing was read."
      exit 2
    fi
    # The order writer is optional: without it a stand-down says so and writes no order.
    ORDERS="$(cd "$TICK_HERE" 2>/dev/null && pwd)/stop-orders.sh"

    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    ROSTER_FILE="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    # A delivery is owed to the session engaged anew as to the one no run engages: engaging does none of its acts.
    tick_delivered "$REPO_REAL"

    # The line's `standing` and `stalled` events, each told once as a note, then kept in the told file.
    resolve_run "$REPO_REAL" "$SESSION_ID"

    # `poker: RUNNING <name> run=<id> pid=<pid> elapsed=<s>s progress: <line>` per live detached run; hashed.
    TICK_RUNS_LINES=""; TICK_RUNS_KEY=""
    if [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ]; then
      for TR_NAME in $(awk -F'|' "$_LINE_FIELDS_AWK"'/[|]run_log=/ && (n = line_kv("name")) != "" { print n }' "$ROSTER_FILE" | LC_ALL=C sort -u); do
        run_load_row "$(run_row_of "$ROSTER_FILE" "$TR_NAME")" "$ROSTER_FILE" || continue
        run_read
        [ "$RUN_STATE" = RUNNING ] || continue
        TICK_RUNS_LINES="${TICK_RUNS_LINES:+$TICK_RUNS_LINES
}poker: RUNNING $TR_NAME run=$RUN_ID pid=$RUN_PID elapsed=${RUN_ELAPSED:-?}s progress: ${RUN_PROGRESS:-none yet}"
        TICK_RUNS_KEY="${TICK_RUNS_KEY:+$TICK_RUNS_KEY
}RUNNING $TR_NAME $RUN_ID"
      done
    fi
    LT_REC=""
    [ -z "$POKER_RUN_PLAN" ] \
      || LT_REC="$(proof_debt_record "$POKER_RUN_PLAN" "$REPO_REAL" 2>/dev/null)" || LT_REC=""
    [ -z "$LT_REC" ] || { bionic_need line.sh line_lines && line_lines_keep "$LT_REC"; }
    # One read of the record: standing, stalled and published events and unanswered returns, less those told.
    LT_EVS=""; LT_SEED=""; LT_TF="$LT_TOLD"; [ ! -L "$LT_TOLD" ] || LT_TF=""
    if [ -n "$LT_REC" ] && declare -F line_lines >/dev/null 2>&1 && line_held "$LT_REC"; then
      LT_EVS="$(line_lines "$LT_REC" | awk -F'|' -v tf="$LT_TF" "${_LINE_FIELDS_AWK:-}"'
        BEGIN { if (tf != "") { while ((getline l < tf) > 0) t[l] = 1; close(tf) } }
        { e = line_ev() } e == "published" { p = 1 }
        (e == "standing" || e == "stalled" || e == "published") && !($0 in t)
        e == "ready" || e == "published" || e == "returned" { o[line_kv("row")] = (e == "returned" ? $0 : "") }
        e == "drain" && line_kv("state") == "waiting" { w[line_kv("row")] = "run/v1|ev=drain|state=waiting|row=" line_kv("row") "|on=" line_kv("on") "|req=" line_kv("req") }
        e ~ /^(ready|candidate|verdict|returned|published)$/ { delete w[line_kv("row")] }
        END { for (r in o) if (o[r] != "") print o[r]; for (r in w) if (!(w[r] in t)) print w[r]; if (p) print "landed" }' 2>/dev/null)"
      # A session's first read of the line tells no landing that stood before it.
      [ -e "$LT_TOLD" ] || { LT_SEED=1; tick_told; }
    fi
    if [ -n "$LT_EVS" ] && [ -n "$LT_TF" ] && tmp_dir_ok "${LT_TOLD%/*}" && declare -F line_field >/dev/null 2>&1; then
      lt_f() { line_field "$LT_EV" "$1"; }   # <key> -> its value in the event
      while IFS= read -r LT_EV; do
        line_field_v LT_E "$LT_EV" ev || continue
        case "$LT_E" in
          standing) LT_H="$(lt_f head)"
            note "standing $(lt_f suite) at ${LT_H:0:12} — $(lt_f lines) failing line(s) fail at the accepted head too: a red the branch carries, not one a row added; log $(lt_f log)" ;;
          stalled) note "stalled $(lt_f row) — two runs ended with no verdict and no third starts; logs $(lt_f logs)" ;;
          returned) tick_returned_owed "$(lt_f row)" || continue
            tick_owe RETURNED "$(lt_f row)" "SendMessage its writer the reason and the log; it fixes and says ready again" "RETURNED $(lt_f row) $(lt_f why) $(lt_f log)" "$LT_EV"
            continue ;;
          drain) LT_E="the whole run, request $(lt_f req)"
            [ "$(lt_f on)" = whole ] || LT_E="the publish, held by request $(lt_f req)"
            say "WAITING $(lt_f row) — on ${LT_E}; it goes on when that ends" ;;
          *) case "$(lt_f kind)" in queue|record) [ -n "$LT_SEED" ] || tick_owe LANDED "$(lt_f row)" "mark its task completed: TaskUpdate, then TaskList" "LANDED $(lt_f row) $(lt_f commit)" "$(lt_f commit)" ;; esac ;;
        esac
        tick_told "$LT_EV"
      done <<EOF
$LT_EVS
EOF
    fi
    # The run's landing line, once the record holds a landing; it enters no hash.
    if [ -n "$LT_REC" ] && { case "$LT_EVS" in landed|*$'\n'landed) true ;; *) false ;; esac || landing_unmeasured "$LT_REC"; }; then
      IFS= read -r TICK_LANDINGS < <(landing_report "$LT_REC" "$REPO_REAL" no 2>/dev/null)
    fi
    [ -z "$LT_REC" ] || tick_owed_goals "$POKER_RUN_PLAN" "$LT_REC"

    # One verdict read over the roster; `|| exit 9` keeps a failed `cd` apart from the read's own codes.
    VERDICT_OUT=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                   CLAUDE_CODE_SESSION_ID="$SESSION_ID" bash "$SWEEPER" verdict 2>&1 )
    VERDICT_RC=$?
    if [ "$VERDICT_RC" -eq 9 ]; then
      die "REFUSED — could not enter $REPO_REAL to read the roster."
      exit 2
    fi
    # 2 (the sweeper's refusal) and 3 (no session key) propagate.
    if [ "$VERDICT_RC" -eq 2 ] || [ "$VERDICT_RC" -eq 3 ]; then
      die "REFUSED — the verdict read did not complete: $VERDICT_OUT"
      exit "$VERDICT_RC"
    fi

    TOTAL=0; OPEN=0; NOTIFY_ROWS=""; NOTIFY_DETAIL=""; TICK_NOTIFY_ARMS=""
    QUIET_DETAIL=""
    # The MET rows to stand down.
    STANDDOWN_NAMES=""
    # The names the ledger closed; `clean` folded `|` out of each, so the blob cannot be forged.
    TICK_ACKED_NAMES="|"
    # Read once, and matched with a quoted `case` pattern, so `*` or `?` in a name stays literal.
    SWEPT_ALL="$(grep -F "$SWEPT_SCHEMA|" "$ROSTER_FILE" 2>/dev/null)"
    # The open rows, trimmed by the live set after the walk.
    OPEN_NAMES=""
    # The fill's occupancy, the stop wall's predicate: every row not acked. `OPEN` drops MET rows and is trimmed
    # by liveness.
    TICK_UNACKED_NAMES=""
    # Unacked UNMET, STILL-LIVE or AMBIGUOUS rows a fresh panel may show gone; the report never acks.
    GONE_CANDIDATE_NAMES=""
    # `name|state|detail` per candidate, so the report can mirror what `stopped` refuses.
    GONE_CANDIDATE_INFO=""
    while IFS= read -r LINE; do
      case "$LINE" in "landing-verdict/v1|"*) : ;; *) continue ;; esac
      TOTAL=$((TOTAL + 1))
      RNAME="$(line_field "$LINE" name)"
      RSTATE="$(line_field "$LINE" state)"

      # An acked row is closed: out of OPEN, DISARM and NOTIFY, though TOTAL still counts it.
      if [ "$(line_field "$LINE" acked)" = "yes" ]; then
        TICK_ACKED_NAMES="${TICK_ACKED_NAMES}$(clean "$RNAME")|"
        continue
      fi
      TICK_UNACKED_NAMES="${TICK_UNACKED_NAMES}$(clean "$RNAME")
"

      case "$RSTATE" in
        MET|WAIVED)
          # Every MET row is a candidate, swept or not: a swept marker says a landing was seen, not that the agent left.
          if [ "$RSTATE" = "MET" ]; then
            STANDDOWN_NAMES="${STANDDOWN_NAMES}${STANDDOWN_NAMES:+ }$(clean "$RNAME")"
          fi
          ;;                                  # closed — not open
        *)          OPEN=$((OPEN + 1))        # STILL-LIVE, UNMET, AMBIGUOUS — open
                    OPEN_NAMES="${OPEN_NAMES}${RNAME}
"
                    # A GONE candidate: unacked and not MET/WAIVED.
                    GONE_CANDIDATE_NAMES="${GONE_CANDIDATE_NAMES}${GONE_CANDIDATE_NAMES:+ }$(clean "$RNAME")"
                    # `clean` keeps the record to three fields.
                    GONE_CANDIDATE_INFO="${GONE_CANDIDATE_INFO}$(clean "$RNAME")|${RSTATE}|$(clean "$(line_field "$LINE" detail)")
"
                    ;;
      esac
      [ "$RSTATE" = "UNMET" ] || continue

      # Duration is an advisory second read, of the last roster-state/v1 line: a swept marker names the row too.
      ROW_LINE="$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null \
        | grep -F "|name=${RNAME}|" | tail -1)"
      [ -n "$ROW_LINE" ] || continue

      # ---- A live run comes first: ACTIVE, and neither arm reads its mtimes.
      row_live_run "$ROW_LINE" && continue

      # ---- ARM 1: past its declared DURATION.
      ROW_OVERDUE=no
      DUR_RAW="$(line_field "$ROW_LINE" duration)"
      LAUNCHED_RAW="$(line_field "$ROW_LINE" launched_at)"
      DUR_S="$(parse_seconds "$DUR_RAW")" || DUR_S=""
      LE="$(iso_epoch "$LAUNCHED_RAW")"
      if [ -n "$DUR_S" ] && [ -n "$LE" ]; then
        AGE=$(( $(now_epoch) - LE ))
        if [ "$AGE" -gt "$DUR_S" ]; then
          ROW_OVERDUE=yes
          NOTIFY_ROWS="${NOTIFY_ROWS}${NOTIFY_ROWS:+,}$(clean "$RNAME")"
          TICK_NOTIFY_ARMS="${TICK_NOTIFY_ARMS} $(clean "$RNAME"):overdue"
          NOTIFY_DETAIL="${NOTIFY_DETAIL}${NOTIFY_DETAIL:+; }$(clean "$RNAME"): $(line_field "$LINE" detail) (elapsed ${AGE}s past declared duration \"$DUR_RAW\" (${DUR_S}s))"
        fi
      fi

      # ---- ARM 2: quieter than its declared cadence; a row is named once however many arms found it.
      if row_quiet "$ROW_LINE" "$(now_epoch)"; then
        [ "$ROW_OVERDUE" = yes ] \
          || NOTIFY_ROWS="${NOTIFY_ROWS}${NOTIFY_ROWS:+,}$(clean "$RNAME")"
        TICK_NOTIFY_ARMS="${TICK_NOTIFY_ARMS} $(clean "$RNAME"):quiet"
        QUIET_DETAIL="${QUIET_DETAIL}${QUIET_DETAIL:+; }$(clean "$RNAME"): no line for ${TICK_QUIET_AGE}s against cadence ${TICK_QUIET_CAD}s (${TICK_QUIET_CHANNEL}, mtime ${TICK_QUIET_MTIME})"
      fi
    done <<EOF
$VERDICT_OUT
EOF

    # The gate requests, read above every arm once the open rows are known. A symlinked gate file is refused with a note
    # and raises nothing, and closes no ask.
    TICK_GATE_FILE="$REPO_REAL/.bionic/tmp/gate-${SESSION_ID}.state"
    if [ -L "$TICK_GATE_FILE" ] || ! tmp_dir_ok "${TICK_GATE_FILE%/*}"; then
      TICK_GATE_KEYS="$(tick_open_asks gate: | sed 's/^gate://' | paste -sd, -)"
      note "gate file ${TICK_GATE_FILE} is a symlink or sits under one — not read, so no reserved request is raised from it"
    elif [ -f "$TICK_GATE_FILE" ]; then
      TICK_GATE_ROWS="$(gate_requests "$TICK_GATE_FILE" "$SESSION_ID" \
        "$(OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_list 2>/dev/null | awk -F'\t' '$1 ~ /^gate:/ && $2 != "-" { printf "%s,", substr($1, 6) }')" \
        "lead,$(printf '%s' "$OPEN_NAMES" | paste -sd, -)")"
      TICK_GATE_KEYS="$(printf '%s\n' "$TICK_GATE_ROWS" | awk -F'\t' 'NF { printf "%s%s", (n++ ? "," : ""), $1 }')"
      TICK_GATE_NEW="$(printf '%s\n' "$TICK_GATE_ROWS" | awk -F'\t' '$2 == "new"')"
      printf '%s\n' "$TICK_GATE_ROWS" | while IFS=$'\t' read -r _ st a c h; do
        [ "$st" != sent ] || say "gate asked ${a} — ${c}: ${h}; put to the person, it waits on their answer"; done
    fi
    # Closes each `gate:<key>` item whose request no longer stands.
    tick_gate_close() {
      local gkey
      declare -F owed_list >/dev/null 2>&1 || return 0
      declare -F owed_close >/dev/null 2>&1 || return 0
      for gkey in $(tick_open_asks gate:); do
        case ",${TICK_GATE_KEYS}," in *",${gkey#gate:},"*) continue ;; esac
        OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_close "$gkey" "gate cleared" >/dev/null 2>&1
      done
      return 0
    }
    tick_gate_close
    # The field: the count, then the categories sorted once each: `gate=2:credentials,leaves-the-machine`.
    if [ -n "$TICK_GATE_NEW" ]; then
      TICK_GATE_FIELD="$(printf '%s\n' "$TICK_GATE_NEW" | awk -F'\t' '{ print $4 }' | LC_ALL=C sort -u \
        | awk -v n="$(printf '%s\n' "$TICK_GATE_NEW" | grep -c .)" '{ c = c (NR > 1 ? "," : "") $0 } END { printf "%d:%s", n, c }')"
    fi
    # The GATE lines, each opening `gate:<key>` on the person's ledger and sent once.
    tick_gate_report() {
      local k st a c h
      [ -n "$TICK_GATE_NEW" ] || return 0
      say "gate act — ${TICK_GATE_FIELD%%:*} reserved request(s) bionic denied: put each GATE line below to the human once, through the human's own notify channel, and do not perform it."
      while IFS="$(printf '\t')" read -r k st a c h; do
        [ -n "$k" ] || continue
        tick_owe GATE "$c" "put it to the person as a gate act; never perform it" "GATE ${a} — ${c}: ${h}" "$k"
        if declare -F owed_open >/dev/null 2>&1; then
          OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open "gate:$k" "gate act: ${c}" "poker: GATE ${a} — ${c}: ${h}" >/dev/null 2>&1
        fi
      done <<EOF
$TICK_GATE_NEW
EOF
      if declare -F owed_send >/dev/null 2>&1; then
        OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_send gate: >/dev/null 2>&1
      fi
      ! declare -F owed_unheard >/dev/null 2>&1 || ! k="$(owed_unheard)" || say "$k"
      return 0
    }

    # ---------- the landing of a record row: its writer ended with its contract met ----------
    # A row with no tree whose roster row reads MET while the plan row is `active` is landed by the tick
    # (`record_row_land`, in a subshell); a failed check is said on every tick. A row with a tree lands by `ready`.
    if [ "${POKER_RUN_OPEN:-}" = yes ] && [ -n "${POKER_RUN_PLAN:-}" ] && [ -f "$POKER_RUN_PLAN" ]; then
      TICK_MET="$(printf '%s\n' "$VERDICT_OUT" | awk -F'|' '$1 == "landing-verdict/v1" { n = ""; s = ""
          for (i = 2; i <= NF; i++) { if ($i ~ /^name=/) n = substr($i, 6); else if ($i ~ /^state=/) s = substr($i, 7) }
          if (s == "MET" && n != "") printf " %s", n }
        END { printf " " }')"
      if [ "$TICK_MET" != " " ]; then
        # An empty cell is printed `-`: a tab is white space to `read`, so two in a row would shift a field.
        while IFS=$'\t' read -r BS_ID BS_AGENT BS_FILES BS_WT; do
          [ -n "$BS_ID" ] || continue
          case "$BS_WT" in *[A-Za-z0-9]*) tick_unlanded_tree "$BS_ID" "$BS_AGENT" "$BS_FILES" "$BS_WT"; continue ;; esac
          ! units_writes_head "$BS_FILES" || continue
          # A ruling its ended writer never read holds the row and opens `ruling:<id>` for the person.
          if row_writer "$ROSTER_FILE" "$POKER_RUN_PLAN" "$BS_ID" "$BS_AGENT" \
             && BS_RULINGS="$(ruling_unread "$ROSTER_FILE" "$ROW_WRITER")" && [ -n "$BS_RULINGS" ]; then
            BS_IDS="$(printf '%s\n' "$BS_RULINGS" | sed -n 's/^bionic ruling \([^ ]*\) .*/\1/p')"
            BS_LINE="NOT-LANDED $BS_ID — $(clean "$ROW_WRITER") ended (MET) with an orchestrator ruling unread ($(printf '%s\n' "$BS_IDS" | paste -sd, - | sed 's/,/, /g')); the row holds until a writer reads it: re-dispatch the row, or drop it"
            tick_owe NOT-LANDED "$BS_ID" "its landing waits: read the refusal the tick prints and repair it" "$BS_LINE" "$BS_IDS"
            if declare -F owed_open >/dev/null 2>&1; then
              for BS_RID in $BS_IDS; do
                OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open "ruling:$BS_RID" "ruling unread: $BS_ID" "poker: $BS_LINE" >/dev/null 2>&1
              done
            fi
            continue
          fi
          BS_RC=0
          BS_OUT="$( cd "$REPO_REAL" && PV_PLAN="$POKER_RUN_PLAN" PV_REPO="$REPO_REAL" record_row_land "$BS_ID" 2>&1 )" || BS_RC=$?
          if [ "$BS_RC" -eq 0 ]; then
            tick_landed "$BS_ID" "$(clean "$BS_AGENT") ended (MET); the tick landed its row: $(clean "$(printf '%s\n' "$BS_OUT" | sed -n 's/^poker: landed [^ ]* — //p' | head -1)")"
          else
            BS_WHY="$(printf '%s\n' "$BS_OUT" | /usr/bin/grep -m1 'REFUSED' | sed 's/^poker: //')"
            tick_owe NOT-LANDED "$BS_ID" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED $BS_ID — $(clean "$BS_AGENT") ended (MET), and its landing waits: $(clean "$BS_WHY")" "$BS_WHY"
          fi
        done <<BACKSTOP_ROWS
$(units_rows "$POKER_RUN_PLAN" 2>/dev/null | awk -F'\t' -v met="$TICK_MET" '$10 == "active" && $5 != "" && index(met, " " $5 " ") { printf "%s\t%s\t%s\t%s\n", $1, $5, ($9 == "" ? "-" : $9), ($11 == "" ? "-" : $11) }')
BACKSTOP_ROWS
        if declare -F owed_send >/dev/null 2>&1; then
          OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_send ruling: >/dev/null 2>&1
        fi
      fi
      # A record row nobody launches lands the same way once ready and its record stands; a reason is said on every tick.
      TICK_OWN="$(units_rows "$POKER_RUN_PLAN" 2>/dev/null | awk -F'\t' "$(_units_cell_awk)"'$10 == "pending" && $11 !~ /[A-Za-z0-9]/ \
          && $3 ~ /^(test|verify|review|doc|integrate)$/ && !($3 == "test" && marked($4)) && ($5 == "" || $5 == "-" || $5 == "—" || tolower($5) == "orchestrator") {
        printf "%s\t%s\t%s\n", $1, $3, $9 }')"
      TICK_OWN_STANDS=""; TICK_DOCS="$(docs_root "$REPO_REAL" 2>/dev/null)"
      while IFS=$'\t' read -r BS_ID BS_KIND BS_FILES; do
        [ -n "$BS_ID" ] && units_record_stands "$POKER_RUN_PLAN" "$BS_ID" "$BS_FILES" "$REPO_REAL" "$TICK_DOCS" && TICK_OWN_STANDS="${TICK_OWN_STANDS}${BS_ID}"$'\t'"${BS_KIND}"$'\n'
      done <<< "$TICK_OWN"
      if [ -n "$TICK_OWN_STANDS" ]; then
        # The facts are judged first: an integrate row waits on that judgment.
        sched_budget_read "$REPO_REAL" "$SESSION_ID"; fill_merge_hold_keep "${SCHED_PLAN:-}"
        TICK_OWN_READY=" $(tick_words fill_ready_set "$POKER_RUN_PLAN" 99999 0) "
        while IFS=$'\t' read -r BS_ID BS_KIND; do
          [ -n "$BS_ID" ] || continue
          case "$TICK_OWN_READY" in *" $BS_ID "*) : ;; *) continue ;; esac
          BS_RC=0
          BS_OUT="$( cd "$REPO_REAL" && PV_PLAN="$POKER_RUN_PLAN" PV_REPO="$REPO_REAL" record_row_land "$BS_ID" 2>&1 )" || BS_RC=$?
          if [ "$BS_RC" -eq 0 ]; then
            tick_landed "$BS_ID" "the orchestrator's $BS_KIND row; the tick landed it: $(clean "$(printf '%s\n' "$BS_OUT" | sed -n 's/^poker: landed [^ ]* — //p' | head -1)")"
          else
            BS_WHY="$(printf '%s\n' "$BS_OUT" | /usr/bin/grep -m1 'REFUSED' | sed 's/^poker: //')"
            case "$BS_WHY" in *"lands through ready"*) continue ;; esac
            tick_owe NOT-LANDED "$BS_ID" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED $BS_ID — the orchestrator's $BS_KIND row waits: $(clean "$BS_WHY")" "$BS_WHY"
          fi
        done <<< "$TICK_OWN_STANDS"
      fi
      # An open point whose proof stands lands at the working head, red or green; a red is owed by its fix rows.
      if [ -n "$(units_points "$POKER_RUN_PLAN" 2>/dev/null)" ]; then
        bionic_need proof.sh proof_points
        TICK_PTS="$(proof_points "$POKER_RUN_PLAN" 2>/dev/null)"
        while IFS=$'\t' read -r BS_ID BS_ST; do
          case "$BS_ST" in pending|active) : ;; *) continue ;; esac
          BS_PL="$(printf '%s\n' "$TICK_PTS" | awk -F'\t' -v r="$BS_ID" '$1 == r { l = $0 } END { print l }')"
          [ -n "$BS_PL" ] || continue
          if BS_OUT="$( tick_point_land "$BS_ID" "$BS_PL" 2>&1 )"; then
            tick_landed "$BS_ID" "the point's run; the tick landed it: $(clean "$BS_OUT")"
          else
            tick_owe NOT-LANDED "$BS_ID" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED $BS_ID — the point's run is recorded, and its landing waits: $(clean "$BS_OUT")" "$BS_OUT"
          fi
        done <<< "$(units_points "$POKER_RUN_PLAN" 2>/dev/null)"
      fi
      # Closes `ruling:<id>` once read, or once no active row is its writer's. Silent, never fatal.
      tick_ruling_close() {
        local keys rk fold writers=" " r a rid w x1 x2 x3 s rest why
        declare -F owed_list >/dev/null 2>&1 && declare -F owed_close >/dev/null 2>&1 || return 0
        keys="$(tick_open_asks ruling:)"; [ -n "$keys" ] || return 0
        while IFS=$'\t' read -r r a; do
          [ -n "$r" ] || continue
          row_writer "$ROSTER_FILE" "$POKER_RUN_PLAN" "$r" "$a" && [ -n "$ROW_WRITER" ] && writers="${writers}${ROW_WRITER} "
        done <<TICK_RULING_ROWS
$(units_rows "$POKER_RUN_PLAN" 2>/dev/null | awk -F'\t' '$10 == "active" { print $1 "\t" $5 }')
TICK_RULING_ROWS
        fold="$(ruling_fold "$ROSTER_FILE")"
        for rk in $keys; do
          IFS="$RULING_US" read -r rid w x1 x2 x3 s rest <<< "$(printf '%s\n' "$fold" | awk -F"$RULING_US" -v id="${rk#ruling:}" '$1 == id { print; exit }')"
          [ -n "$rid" ] || continue
          if [ -n "$s" ]; then
            why="ruling read"
          else
            case "$writers" in *" $w "*) continue ;; esac
            why="no active row is $w's: re-dispatched, dropped or landed"
          fi
          OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_close "$rk" "$why" >/dev/null 2>&1
        done
        return 0
      }
      tick_ruling_close
    fi

    # ---------- the live set trims `open=` and the fill ----------
    # `open=` is the dispatch wall's number, from the same function; only the printed arithmetic is trimmed. On a
    # stale or missing answer the roster count stands: the wall is what refuses. A row dispatched after the newest
    # panel answer is not counted absent (`live_agents_since_answer`).
    TICK_PANEL_AT=""
    tick_panel_unseen() {  # <row name> -> 0 when the newest answer predates the row's dispatch
      local t
      if [ -z "$TICK_PANEL_AT" ]; then
        TICK_PANEL_AT=-; t="${_LA_CACHE_ANS_TS%%.*}"
        if [ -n "$t" ] && [ "$(live_agents_since_answer "$TICK_TR" 2>/dev/null | grep -c '^dispatched')" -gt 0 ]; then
          TICK_PANEL_AT="$(iso_epoch "${t%Z}Z")"; [ -n "$TICK_PANEL_AT" ] || TICK_PANEL_AT=-
        fi
      fi
      [ "$TICK_PANEL_AT" != - ] || return 1
      t="$(iso_epoch "$(line_field "$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null | grep -F "|name=${1}|" | tail -1)" launched_at)")"
      [ -n "$t" ] && [ "$t" -ge "$TICK_PANEL_AT" ]
    }
    OPEN_ROSTER="$OPEN"
    TICK_LIVE_STATE=""
    # The transcript, resolved once per tick.
    TICK_TR=""
    if [ "$OPEN_ROSTER" -gt 0 ]; then
      TICK_TR="$(session_transcript "$SESSION_ID")" || TICK_TR=""
      if [ -z "$TICK_TR" ]; then
        TICK_LIVE_STATE="none"
      else
        TICK_OPEN_LIVE=0
        # Primes the per-process parse here: the per-row calls run in subshells.
        live_agents "$TICK_TR" >/dev/null 2>&1 || :
        while IFS= read -r TICK_NAME; do
          [ -n "$TICK_NAME" ] || continue
          # The capture is the predicate's one stderr line: `live-agents: <state> age=<n|none>`.
          TICK_LRC=0
          TICK_LERR=$( { live_row_open "$TICK_TR" "$TICK_NAME"; } 2>&1 ) || TICK_LRC=$?
          case "$TICK_LRC" in
            0) TICK_OPEN_LIVE=$(( TICK_OPEN_LIVE + 1 )) ;;
            1) ! tick_panel_unseen "$TICK_NAME" || TICK_OPEN_LIVE=$(( TICK_OPEN_LIVE + 1 )) ;;
            *) # 3 STALE / 4 NONE. Freshness is a property of the TRANSCRIPT, not of any
               # one name, so every remaining row would read the same way: stop asking.
               TICK_LIVE_STATE="${TICK_LERR#live-agents: }"
               TICK_LIVE_STATE="${TICK_LIVE_STATE%% *}"
               break ;;
          esac
        done <<EOF
$OPEN_NAMES
EOF
        [ -n "$TICK_LIVE_STATE" ] || OPEN="$TICK_OPEN_LIVE"

        # ---------- the duplicate-session tell ----------
        # A live agent no roster of the project carries, by `name=` or `agent_id=`, is named and nothing more. It
        # reads the cache slot the priming line filled.
        TICK_DUP_SET="$_LA_CACHE_OUT"
        if [ -n "$TICK_DUP_SET" ]; then
          while IFS='|' read -r TICK_DUP_NAME TICK_DUP_TYPE TICK_DUP_STATUS; do
            [ -n "$TICK_DUP_NAME" ] || continue
            TICK_DUP_FOUND=0
            for TICK_DUP_RF in "$REPO_REAL/.bionic/tmp"/roster-*.state; do
              [ -f "$TICK_DUP_RF" ] || continue
              # Symlinks are not followed.
              [ -L "$TICK_DUP_RF" ] && continue
              if grep -qF "|name=${TICK_DUP_NAME}|" "$TICK_DUP_RF" 2>/dev/null \
                 || grep -qF "|agent_id=${TICK_DUP_NAME}|" "$TICK_DUP_RF" 2>/dev/null; then
                TICK_DUP_FOUND=1
                break
              fi
            done
            [ "$TICK_DUP_FOUND" -eq 1 ] \
              || tick_owe DUPLICATE-SESSION "$TICK_DUP_NAME" "ListAgents and look at it; never stop it silently" "DUPLICATE-SESSION ${TICK_DUP_NAME} — live here, on no roster of this project (another session's dispatch or a resumed copy); never stop it silently"
          done <<EOF
$TICK_DUP_SET
EOF
        fi
      fi
      if [ -n "$TICK_LIVE_STATE" ]; then
        say "live set $TICK_LIVE_STATE — open= counted from the roster"
      elif [ "$OPEN" -ne "$OPEN_ROSTER" ]; then
        # The trim is said only when it moved.
        say "live set fresh — ${OPEN_ROSTER} open row(s) on this roster, ${OPEN} still live; open= is sized from the live set, the fill from every row not yet acked"
      fi
    fi

    # ---------- the duplicate-start tell ----------
    # hooks/execution-recorder.sh's `status=duplicate-start` rows, one line each, from the roster alone, until an
    # ack or a swept marker closes the name.
    DUP_START_NAMES="|"
    if [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ]; then
      DUP_START_ROWS="$(grep -F "|status=duplicate-start|" "$ROSTER_FILE" 2>/dev/null)"
      if [ -n "$DUP_START_ROWS" ]; then
        while IFS= read -r DS_LINE; do
          # The schema prefix is checked.
          case "$DS_LINE" in "roster-state/v1|"*) : ;; *) continue ;; esac
          DS_NAME="$(clean "$(line_field "$DS_LINE" name)")"
          [ -n "$DS_NAME" ] || continue
          case "$TICK_ACKED_NAMES" in *"|${DS_NAME}|"*) continue ;; esac
          case "$SWEPT_ALL" in *"|name=${DS_NAME}|"*) continue ;; esac
          tick_owe DUPLICATE-START "$DS_NAME" "ListAgents and look at it; never stop it silently" "DUPLICATE-START ${DS_NAME} — a second start under an id that already has a live row; the dispatch wall is the door that closes"
          case "$DUP_START_NAMES" in
            *"|${DS_NAME}|"*) : ;;
            *) DUP_START_NAMES="${DUP_START_NAMES}${DS_NAME}|" ;;
          esac
        done <<EOF
$DUP_START_ROWS
EOF
      fi
    fi
    [ "$DUP_START_NAMES" = "|" ] && DUP_START_NAMES=""

    # ---- BEGIN a reader started without its checks ----
    # hooks/execution-recorder.sh's `start-unchecked/v1|event=start|…`: a reader started without its checks, owed until
    # its agent's end is recorded or a row of its id is acked, the agent its own subject.
    US_NOTIFY_IDS=""
    if [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ]; then
      [ -n "$TICK_TR" ] || TICK_TR="$(session_transcript "$SESSION_ID")" || TICK_TR=""
      while IFS= read -r US_LINE; do
        US_AID="$(line_field "$US_LINE" agent_id)"
        ! tick_start_acked "$US_AID" || continue
        tick_owe NOTIFY "$US_AID" "started without its checks: message it; once it is gone, stop-orders.sh stopped <its id>" "NOTIFY — a $(clean "$(line_field "$US_LINE" role)") started without its checks: candidates $(clean "$(line_field "$US_LINE" candidates)" | sed 's/,/, /g'); once it is gone: bash $HOOK_DIR/stop-orders.sh stopped $US_AID"
        US_NOTIFY_IDS="${US_NOTIFY_IDS:+$US_NOTIFY_IDS,}${US_AID}"
      done < <(tick_starts_unended)
    fi
    # ---- END a reader started without its checks ----

    # ---------- the stand-down: the tick names it, and writes the order ------
    # Off a fresh panel only. MET and still listed: named, with the stop order written (`stop-orders.sh order
    # <name> --by patrol`). MET and gone, or a gone duplicate start: acked by the sweeper. The tick stops nothing.
    TICK_ACKED_NOW="|"
    # A hold answers a stand-down while its recorded fingerprint is the one computed now.
    tick_hold_stands() {  # <roster row> -> 0 while its hold stands
      local held
      held="$(line_field "$1" held)"
      [ -n "$held" ] && [ "${held##* fp=}" != "$held" ] \
        && [ "${held##* fp=}" = "$(hold_fingerprint "$1" "$REPO_REAL" "$TICK_TR")" ]
    }
    if [ -n "$STANDDOWN_NAMES" ] || [ -n "$DUP_START_NAMES" ] || [ -n "$GONE_CANDIDATE_NAMES" ]; then
      # The parse primed above, or the tick's one parse.
      [ -n "$TICK_TR" ] || TICK_TR="$(session_transcript "$SESSION_ID")" || TICK_TR=""
      SD_PANEL=""; SD_PANEL_KNOWN=0
      if [ -n "$TICK_TR" ]; then
        SD_LRC=0
        live_agents "$TICK_TR" >/dev/null 2>&1 || SD_LRC=$?
        case "$SD_LRC" in
          0)
            SD_PANEL_KNOWN=1
            # The cache slot, read directly.
            while IFS='|' read -r SD_PN SD_PT SD_PS; do
              [ -n "$SD_PN" ] || continue
              SD_PANEL="${SD_PANEL}${SD_PN}|"
            done <<EOF
$_LA_CACHE_OUT
EOF
            [ -n "$SD_PANEL" ] && SD_PANEL="|${SD_PANEL}"
            ;;
        esac
      fi

      if [ "$SD_PANEL_KNOWN" -eq 1 ]; then
        # One ack per name per tick.
        SD_CLOSED="|"
        for SD_NAME in $STANDDOWN_NAMES; do
          case "$SD_PANEL" in
            *"|${SD_NAME}|"*)
              # A held row whose hold stands prints the hold and gets no order.
              SD_ROW="$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null \
                | grep -F "|name=${SD_NAME}|" | tail -1)"
              SD_HELD="$(line_field "$SD_ROW" held)"
              if tick_hold_stands "$SD_ROW"; then
                SD_HELD_REST="${SD_HELD#* }"
                say "held ${SD_NAME} since ${SD_HELD%% *} — ${SD_HELD_REST% fp=*}"
                continue
              fi
              # A writer is done when its row has landed; a read-only role's record is its whole work.
              if ! role_is_readonly "$(line_field "$SD_ROW" subagent_type)" \
                && ! roster_landed "$ROSTER_FILE" "$SD_NAME" >/dev/null 2>&1; then
                continue
              fi
              tick_owe STANDDOWN "$SD_NAME" "met: TaskStop it, or keep it up with the hold verb" "STANDDOWN ${SD_NAME} — contract MET and the agent is still on the panel; TaskStop it (the order is written), or keep it up with: bash ${POKER_WORD} hold ${SD_NAME} ${HOLD_REASON_SLOT}"
              SD_ORDER_NAMES="${SD_ORDER_NAMES}${SD_ORDER_NAMES:+ }${SD_NAME}"
              ;;
            *)
              case "$SD_CLOSED" in *"|${SD_NAME}|"*) continue ;; esac
              ! tick_panel_unseen "$SD_NAME" || continue
              SD_CLOSED="${SD_CLOSED}${SD_NAME}|"
              # The ack is the close, skipped only for a name the ledger closed.
              case "$TICK_ACKED_NAMES" in *"|${SD_NAME}|"*) continue ;; esac
              # A declared deliverable closes `landed`, none `moot-and-gone`.
              SD_REASON=moot-and-gone
              SD_ROW="$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null \
                | grep -F "|name=${SD_NAME}|" | tail -1)"
              [ -n "$(line_field "$SD_ROW" deliverable)" ] && SD_REASON=landed
              if SD_OUT=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                           CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                           bash "$SWEEPER" ack "$SD_NAME" --by patrol --reason "$SD_REASON" 2>&1 ); then
                TICK_ACKED_NOW="${TICK_ACKED_NOW}${SD_NAME}|"
              else
                tick_owe NOTIFY "$SD_NAME" "needs a look: ListAgents and message the agent" "NOTIFY ${SD_NAME} — contract MET, the agent is gone, and the row could NOT be closed: $(clean "$(printf '%s' "$SD_OUT" | head -1)")"
              fi
              ;;
          esac
        done
        # A writer stood down for the load is owed while its order, newer than its launch, stands and it is on the panel.
        while IFS=' ' read -r SD_NAME _; do
          case "$SD_PANEL" in *"|${SD_NAME}|"*) ;; *) continue ;; esac
          case " $STANDDOWN_NAMES |$TICK_ACKED_NAMES$TICK_ACKED_NOW" in *" $SD_NAME "*|*"|${SD_NAME}|"*) continue ;; esac
          SD_ROW="$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null | grep -F "|name=${SD_NAME}|" | tail -1)"
          ! tick_hold_stands "$SD_ROW" && tick_order_stands "$SD_NAME" || continue
          tick_owe LOAD "$SD_NAME" "stood down for the load; its row is pending again: TaskStop it" \
            "STANDDOWN ${SD_NAME} — stood down for the load and still on the panel; TaskStop it (the order is written)"
        done <<EOF
$(tick_patrol_orders)
EOF
        SD_DUPS="${DUP_START_NAMES}"
        SD_DUPS="${SD_DUPS//|/ }"
        for SD_NAME in $SD_DUPS; do
          case "$SD_PANEL" in *"|${SD_NAME}|"*) continue ;; esac
          case "$SD_CLOSED" in *"|${SD_NAME}|"*) continue ;; esac
          ! tick_panel_unseen "$SD_NAME" || continue
          SD_CLOSED="${SD_CLOSED}${SD_NAME}|"
          if SD_OUT=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                       CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                       bash "$SWEEPER" ack "$SD_NAME" --by patrol --reason moot-and-gone 2>&1 ); then
            TICK_ACKED_NOW="${TICK_ACKED_NOW}${SD_NAME}|"
          else
            tick_owe NOTIFY "$SD_NAME" "needs a look: ListAgents and message the agent" "NOTIFY ${SD_NAME} — a duplicate start whose agent is gone could NOT be closed: $(clean "$(printf '%s' "$SD_OUT" | head -1)")"
          fi
        done

        # The GONE report, never an ack or an order: a row absent from this fresh panel. `stopped`'s refusals are
        # mirrored here, so a row it would refuse prints `GONE?` with the reason.
        while IFS='|' read -r SD_GNAME SD_GSTATE SD_GDETAIL; do
          [ -n "$SD_GNAME" ] || continue
          case "$SD_PANEL" in *"|${SD_GNAME}|"*) continue ;; esac
          ! tick_panel_unseen "$SD_GNAME" || continue
          SD_REFUSE=0
          SD_WHY=""
          SD_VERDICT="$SD_GSTATE"
          case "$SD_GSTATE" in
            UNMET)
              SD_VERDICT="UNMET"
              ;;
            FOLLOW-UP)
              # FOLLOW-UP: met, the reply cannot come, and `stopped` closes it `landed`.
              SD_VERDICT="FOLLOW-UP (met; the follow-up went unanswered)"
              ;;
            STILL-LIVE)
              if grep -q 'claimed process pattern' <<< "$SD_GDETAIL"; then
                SD_REFUSE=1
                SD_WHY="a claimed process pattern still matches a live process; the panel showing it gone does not close this on its own"
              else
                SD_AGE="$(printf '%s' "$SD_GDETAIL" | grep -oE 'last changed [0-9]+s ago' | grep -oE '[0-9]+')"
                SD_CAD="$(printf '%s' "$SD_GDETAIL" | grep -oE '\([0-9]+s\)' | tr -d '()s')"
                SD_VERDICT="STILL-LIVE (progress ${SD_AGE:-?}s old, cadence ${SD_CAD:-?}s)"
              fi
              ;;
            *)
              # AMBIGUOUS: `stopped` refuses it before it reads a panel.
              SD_REFUSE=1
              SD_WHY="two or more contracts share this name; stopped always refuses ${SD_GSTATE}"
              ;;
          esac
          if [ "$SD_REFUSE" -eq 1 ]; then
            tick_owe "GONE?" "$SD_GNAME" "ListAgents; close its row only if it is gone" "GONE? ${SD_GNAME} — ${SD_VERDICT} and absent from a fresh panel; stopped will refuse it: ${SD_WHY}"
          else
            tick_owe GONE "$SD_GNAME" "close its row with stop-orders.sh stopped" "GONE ${SD_GNAME} — ${SD_VERDICT} and absent from a fresh panel; close it with: bash ${ORDERS} stopped ${SD_GNAME}"
          fi
        done <<EOF
$GONE_CANDIDATE_INFO
EOF
      else
        # A panel not fresh enough defers every candidate in one note: `stale` (rc 3) or `absent`.
        SD_DEFERRED="$(poker_union ' ' "$STANDDOWN_NAMES" "${DUP_START_NAMES//|/ }" "$GONE_CANDIDATE_NAMES")"
        SD_WHY=absent
        [ -n "$TICK_TR" ] && [ "${SD_LRC:-4}" -eq 3 ] && SD_WHY=stale
        note "stand-down deferred for ${SD_DEFERRED} — the panel reading is ${SD_WHY}; ListAgents and the next tick decides"
      fi
    fi

    # The fill's occupancy: the unacked names less this tick's acks, writers only (`budget_open_writers`, as the wall).
    TICK_OCC_NAMES=""
    while IFS= read -r OCC_NAME; do
      [ -n "$OCC_NAME" ] || continue
      case "$TICK_ACKED_NOW" in *"|${OCC_NAME}|"*) continue ;; esac
      TICK_OCC_NAMES="${TICK_OCC_NAMES}${OCC_NAME}
"
    done <<EOF
$TICK_UNACKED_NAMES
EOF
    TICK_OCCUPIED="$(printf '%s' "$TICK_OCC_NAMES" | budget_open_writers "$ROSTER_FILE")"
    case "$TICK_OCCUPIED" in ''|*[!0-9]*) TICK_OCCUPIED=0 ;; esac

    # tick_due_report -> one `DUE <row> at <h8>` line per planned whole run (`units_whole_runs`) ready with no proof
    # at the working head, judged as the step advance judges it: a head that owes a fix is no run due. The tick starts no run.
    tick_due_report() {
      local plan="${SCHED_PLAN:-}" head h8 id kind pts ph
      [ -n "$plan" ] && [ -n "${SCHED_READY_ALL:-}" ] && [ "$(plan_regression "$plan" 2>/dev/null)" != no ] || return 0
      bionic_need proof.sh proof_branch_head && declare -F proof_points >/dev/null 2>&1 || return 0
      head="$(proof_branch_head "$plan" "$REPO_REAL" 2>/dev/null)" || return 0
      case "$head" in [0-9a-f]*) h8="${head:0:8}" ;; *) return 0 ;; esac
      pts=" $(proof_points "$plan" 2>/dev/null | cut -f1 | tr '\n' ' ')"
      ph="$(proof_last "$plan" regression 2>/dev/null)"
      while IFS=$'\t' read -r id _ kind; do
        [ -n "$id" ] || continue
        case " $SCHED_READY_ALL " in *" $id "*) ;; *) continue ;; esac
        # A run in flight (RUNNING above) is a hold.
        case "$TICK_RUNS_KEY" in *"RUNNING regression@$h8 "*|*"RUNNING point-$id@$h8 "*) continue ;; esac
        if [ "$kind" = point ]; then
          case "$pts" in *" $id "*) continue ;; esac
        else
          if [ -n "$ph" ]; then case "$head" in "$ph"*) continue ;; esac; fi
          case "$(_proof_head_judged "$plan" "$REPO_REAL" "$head" 2>/dev/null)" in proved|owed*) continue ;; esac
        fi
        tick_owe DUE "$id" "start it: session-poker.sh regression-run --detach --for <row>" "DUE $id at $h8 — a planned whole run is due: start it: bash $HOOK_DIR/session-poker.sh regression-run --detach --for $id" "${head:0:12}"
      done <<< "$(units_whole_runs "$plan" 2>/dev/null)"
    }

    # ─────────────────────────────────────── the scheduler, defined once for two callers
    # Called once by whichever arm the tick takes, the armed first tick included.
    tick_scheduler() {
    SCHED_FILL=""
    SCHED_BEHIND=""

    # The plan and budget of the run `resolve_run` answered; either may be absent.
    sched_budget_read "$REPO_REAL" "$SESSION_ID"
    # The tick writes no merge hold, so its register is asked once for every fill below.
    fill_merge_hold_keep "${SCHED_PLAN:-}"

    # Run under one parse of the table, in this shell.
    tick_schedule() {
    gate_report "$REPO_REAL" "$SESSION_ID"

    tick_plan_report

    # The untrimmed ready set: "nothing ready" is said only when it is empty.
    SCHED_READY_ALL=""; SCHED_IDLE_AT=""; SCHED_IDLE_OWED=""; SCHED_IDLE_SLOTS=""
    if [ -n "${SCHED_PLAN:-}" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
      SCHED_READY_ALL="$(tick_words fill_ready_set "$SCHED_PLAN" 99999 0)"
    fi

    # ── FILL. gap = the gate's width − RUNNING, ready = pending tasks whose deps all landed. Below Step 4, or with
    # `current:` unreadable, nothing is offered: there is no safe guess at "did Step 3 pass".
    SCHED_CURRENT=""; SCHED_STEP=""
    if [ -n "$SCHED_PLAN" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
      # read in this shell first, so a place that cannot be read is named here and every $( ) below reads the memo
      _fill_current_load "$SCHED_PLAN" >/dev/null
      SCHED_CURRENT="$(sched_plan_current "$SCHED_PLAN")"
      SCHED_STEP="$(fill_step_token "$SCHED_PLAN")"
    fi
    if [ "$POKER_RUN_OPEN" = unreadable ]; then
      say "no FILL — bound plan unreadable — ${SCHED_PLAN}"
    elif [ -n "$SCHED_PLAN" ] && fill_place_unread "$SCHED_PLAN"; then
      say "no FILL — the run's step and approval could not be read — ${SCHED_PLAN}"
    elif [ -n "$SCHED_PLAN" ] && [ -z "$SCHED_STEP" ]; then
      SCHED_CURRENT_RAW="$(_sched_plan_current_field "$SCHED_PLAN")"
      say "no FILL — plan current: unreadable (${SCHED_CURRENT_RAW:-none})"
    elif [ -n "$SCHED_PLAN" ] && ! fill_plan_approved "$SCHED_PLAN"; then
      say "no FILL — plan at current: ${SCHED_CURRENT:-$(_sched_plan_current_field "$SCHED_PLAN")}, Step-3 approval pending: the run's log holds no approval of the plan; on the user's word, session-poker.sh approve plan '<their words>'"
    elif [ -n "$SCHED_PLAN" ] && [ "$SCHED_STEP" -lt 4 ]; then
      # Approval alone readies nothing before Step 4.
      say "no FILL — plan at current: ${SCHED_CURRENT:-$SCHED_STEP}; a row is ready only from Step 4, and the plan's approval alone readies none"
    elif [ -n "$SCHED_PLAN" ] && SCHED_ORDER="$(fill_order_open "$SCHED_PLAN")"; then
      # The user's order holds the fill; the WAIT lines still print.
      say "no FILL — an order of the user stands: $(clean_whole "$SCHED_ORDER"); order lift '<their words>' ends it"
      tick_wait_report
    elif [ -z "$SCHED_PLAN" ]; then
      note "no FILL — this session's run has no plan to read a budget or a task table from; write its plan under the docs root's plans/ and bind it: session-poker.sh bind <plan>."
    else
      # No cap is not a fault: the width is the gate's.
      SCHED_CAP="$(fill_cap "$SCHED_PLAN")"
      # The writer rows are offered one gate ask at a time, up to the first no or the cap.
      SCHED_READY_W="$(fill_ready_tagged "$SCHED_PLAN" 2>/dev/null | awk -F'\t' '$2 == "w" { n++ } END { print n + 0 }')"
      SCHED_WIDTH="$TICK_OCCUPIED"
      [ "${SCHED_GATE_ROOM:-}" = yes ] \
        && SCHED_WIDTH="$(fill_gate_width "$TICK_OCCUPIED" "$SCHED_OWED" "$SCHED_READY_W" "$SCHED_CAP")"
      case "$SCHED_WIDTH" in ''|*[!0-9]*) SCHED_WIDTH="$TICK_OCCUPIED" ;; esac
      SCHED_GAP=$(( SCHED_WIDTH - TICK_OCCUPIED ))
      [ "$SCHED_GAP" -lt 0 ] && SCHED_GAP=0
      # Width may idle: room, every ready writer offered, the cap not reached; SPLIT is then asked.
      if [ "${SCHED_GATE_ROOM:-}" = yes ] && [ "$SCHED_GAP" -ge "$SCHED_READY_W" ] \
         && { [ -z "$SCHED_CAP" ] || [ "$SCHED_WIDTH" -lt "$SCHED_CAP" ]; }; then
        case "$SCHED_OWED" in ''|*[!0-9]*) ;; *) SCHED_IDLE_AT="$SCHED_WIDTH"; SCHED_IDLE_OWED=$(( SCHED_OWED + SCHED_GAP )) ;; esac
        # With a cap, the slots left empty.
        [ -z "$SCHED_CAP" ] || SCHED_IDLE_SLOTS=$(( SCHED_CAP - SCHED_WIDTH ))
      fi
      # Read-only rows take no writer slot, so a closed gap still offers them.
      SCHED_RO_READY=""
      [ "$SCHED_GAP" -eq 0 ] && SCHED_RO_READY="$(fill_ready_set "$SCHED_PLAN" "$SCHED_WIDTH" "$TICK_OCCUPIED")"
      if [ "$SCHED_GAP" -eq 0 ] && [ -z "$SCHED_RO_READY" ] && [ "$SCHED_READY_W" -gt 0 ]; then
        SCHED_READY=""
        if [ -n "$SCHED_CAP" ] && [ "$TICK_OCCUPIED" -ge "$SCHED_CAP" ]; then
          say "no FILL — the cap writers=${SCHED_CAP} is reached by ${TICK_OCCUPIED} unacked roster row(s); ${SCHED_READY_W} writer row(s) wait."
        else
          say "no FILL — the gate gives no room (its line above); ${SCHED_READY_W} writer row(s) wait."
        fi
      else
        # The ready set is lib/fill.sh's, the one the stop wall's fill duty computes over the same width and occupancy.
        SCHED_READY="${SCHED_RO_READY:-$(fill_ready_set "$SCHED_PLAN" "$SCHED_WIDTH" "$TICK_OCCUPIED")}"
        SCHED_IDS=""; SCHED_N=0; SCHED_OFFERED=""
        while IFS= read -r TASK_ID; do
          [ -n "$TASK_ID" ] || continue
          # The agent name, which equals the task id until the id is spent (`fill_name`).
          SCHED_IDS="${SCHED_IDS}${SCHED_IDS:+ }$(fill_name "$ROSTER_FILE" "$(clean "$TASK_ID")")"
          SCHED_N=$((SCHED_N + 1)); SCHED_OFFERED="${SCHED_OFFERED} $(clean "$TASK_ID")"
        done <<EOF
$SCHED_READY
EOF
        if [ "$SCHED_N" -gt 0 ]; then
          # The duty wall reads this line (lib/stop.sh).
          tick_owe FILL "$SCHED_IDS" "ready with room: dispatch each row now" "FILL ${SCHED_IDS}"
          SCHED_FILL="$SCHED_IDS"
          [ "${SCHED_IDLE_SLOTS:-0}" -gt 0 ] \
            && say "IDLE ${SCHED_IDLE_SLOTS} of ${SCHED_CAP} writer slots — FILL names ${SCHED_IDS}, every row that is ready"
          # RANGE: the difference past an offered `live:head` row's last review proof. MOVED: the plan rows landed
          # in it when every commit is a recorded landing, else `MOVED unknown`; `MOVED none` for an empty range.
          while IFS="$(printf '\t')" read -r LR_ID _; do
            [ -n "$LR_ID" ] || continue
            case "$SCHED_OFFERED " in *" $LR_ID "*) ;; *) continue ;; esac
            SCHED_RANGE="$(units_live_range "$SCHED_PLAN" "$LR_ID" 2>/dev/null)"
            [ -n "$SCHED_RANGE" ] && say "RANGE $LR_ID ${SCHED_RANGE} — the review reads what landed past the last review proof, and no more"
            [ -n "$SCHED_RANGE" ] && units_whole_read "$SCHED_PLAN" "$LR_ID" || continue
            LR_REC="$(proof_debt_record "$SCHED_PLAN" "$REPO_REAL" 2>/dev/null)" || LR_REC=""
            if ! LR_IN="$(git -C "$REPO_REAL" rev-list --first-parent "$SCHED_RANGE" 2>/dev/null)"; then
              say "MOVED unknown — the range's commits cannot be listed"
              continue
            fi
            [ -n "$LR_IN" ] || { say "MOVED none"; continue; }
            LR_UNK="$(printf '%s\n' "$LR_IN" | units_unrecorded "$SCHED_PLAN" "$LR_REC" 2>/dev/null | awk 'NF { n++ } END { print n + 0 }')"
            LR_MOVED=""
            [ "$LR_UNK" = 0 ] && LR_MOVED="$(printf '%s\n' "$LR_IN" | units_rows_in_range "$SCHED_PLAN" "$SCHED_RANGE" "$LR_REC" 2>/dev/null)"
            if [ -z "$LR_MOVED" ]; then
              # No row's last landing in a fully recorded range is said the same way.
              [ "$LR_UNK" = 0 ] && LR_UNK="$(printf '%s\n' "$LR_IN" | awk 'NF { n++ } END { print n + 0 }')"
              say "MOVED unknown — ${LR_UNK} commit(s) in the range are no recorded landing"
              continue
            fi
            while IFS="$(printf '\t')" read -r LM_ID _ LM_CRIT; do
              [ -n "$LM_ID" ] && say "MOVED $LM_ID — ${LM_CRIT:-no criterion in the matrix}"
            done <<EOF_MV
$LR_MOVED
EOF_MV
          done <<EOF
$(units_live_rows "$SCHED_PLAN" 2>/dev/null)
EOF
        else
          say "no FILL — width=${SCHED_WIDTH} occupied=${TICK_OCCUPIED} gap=${SCHED_GAP}, and no pending task is ready."
        fi
      fi
      tick_wait_report
      tick_width_report
      tick_finding_report
      tick_due_report
    fi
    tick_drain_revive

    }
    tick_plan_memoised tick_schedule
    tick_load_standdown
    }

    # The dial-down: with the five-minute load over the share's line (`_gate_share_cores`) and no room, the newest
    # live writer of an `active` row is stood down, its row returned to pending first (`units_row_back`) and its
    # unadmitted asks withdrawn. Its admitted runs finish, and while they run no second writer is stood down.
    tick_load_standdown() {
      local b5 lim id name row la best="" best_id="" best_la="" out open held SR_WHY="stood down for the load" SR_MACHINE=tick SR_REPORT_ONLY=no
      [ "${SCHED_GATE_ROOM:-}" = no ] && declare -F _gate_share_cores >/dev/null 2>&1 || return 0
      [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] && [ "$POKER_RUN_OPEN" != unreadable ] || return 0
      b5="${SCHED_GATE_LOAD#*/}"
      case "$b5" in ''|.*|*.|*[!0-9.]*|*.*.*) return 0 ;; esac
      lim="$(_gate_share_cores)"
      b5="$(awk -v b="$b5" -v l="$lim" 'BEGIN { if (b + 0 <= l + 0) exit 1; printf "%.1f", b }')" || return 0
      open="|$(printf '%s' "$OPEN_NAMES" | tr '\n' '|')"
      while IFS="$(printf '\t')" read -r id name; do
        case "$open" in *"|${name}|"*) [ -n "$name" ] ;; *) false ;; esac || continue
        case "$TICK_ACKED_NOW" in *"|${name}|"*) continue ;; esac
        if [ "${SD_PANEL_KNOWN:-0}" -eq 1 ]; then case "$SD_PANEL" in *"|${name}|"*) ;; *) continue ;; esac; fi
        [ "$(printf '%s\n' "$name" | budget_open_writers "$ROSTER_FILE")" = 1 ] || continue
        ! roster_landed "$ROSTER_FILE" "$name" >/dev/null 2>&1 || continue
        row="$(grep -F "roster-state/v1|" "$ROSTER_FILE" 2>/dev/null | grep -F "|name=${name}|" | tail -1)"
        ! tick_hold_stands "$row" || continue
        la="$(line_field "$row" launched_at)"
        if [ -z "$best" ] || [ "$la" \> "$best_la" ]; then best="$name"; best_id="$id"; best_la="$la"; fi
      done <<EOF
$(units_rows "$SCHED_PLAN" 2>/dev/null | awk -F'\t' '$10 == "active" && $5 != "" { print $1 "\t" $5 }')
EOF
      [ -n "$best" ] || return 0
      if held="$(tick_load_held)"; then
        say "no STANDDOWN — load ${b5} over ${lim}; ${held}, stood down already, still runs an admitted run, and its load leaves when that run ends"
        return 0
      fi
      if ! units_row_back "$SCHED_PLAN" "$best_id"; then
        say "no STANDDOWN ${best} — load ${b5} over ${lim}, and its row ${best_id} could NOT be returned to pending (its launch could not be taken back), so no stop is ordered"
        return 0
      fi
      tick_owe LOAD "$best" "load ${b5} over ${lim}; its row is pending again: TaskStop it" "STANDDOWN ${best} — load ${b5} over ${lim}; its row ${best_id} is pending again with its tree kept, so TaskStop it (the order is written) and FILL offers the row when the room opens"
      SD_LOAD_NAME="$best"
      SD_ORDER_NAMES="${SD_ORDER_NAMES}${SD_ORDER_NAMES:+ }${best}"
      if declare -F stop_run_request >/dev/null 2>&1; then
        stop_run_request "$best" >/dev/null 2>&1
        for id in $SR_REQS; do stop_run_gate "$id" --waiting; done
      fi
      return 0
    }

    # tick_load_held -> the first name the tick ordered stopped that still holds an admitted request asked before
    # its latest order; rc 1 when none.
    tick_load_held() {
      local t ep id
      declare -F stop_run_request >/dev/null 2>&1 || return 1
      while IFS=' ' read -r t ep; do
        [ -n "$t" ] || continue
        stop_run_request "$t" >/dev/null 2>&1
        for id in $SR_REQS; do
          _gate_read "$(gate_dir)/requests/$id" 2>/dev/null && [ -n "$_R_admitted" ] && _gate_num "$_R_asked" \
            && [ "$_G_NUM" -le "$ep" ] && { printf '%s' "$t"; return 0; }
        done
      done <<EOF
$(tick_patrol_orders)
EOF
      return 1
    }
    # No roster is not an empty one: usually the wrong root, and DISARM is terminal.
    if [ "$TOTAL" -eq 0 ] && [ ! -e "$ROSTER_FILE" ]; then
      # Under the root the walk chose, an engaged session with nothing dispatched is QUIET; elsewhere, refused.
      if [ "$TICK_ROOT_TAG" = "chosen" ]; then
        tick_scheduler
        # The sentence first, the decision line last.
        tick_band
        if [ "$TICK_DECISION" = NOTIFY ]; then
          tick_gate_report
          tick_decision_line NOTIFY "$TOTAL" "$OPEN" "" "" "${SCHED_FILL:-}" "" "$TICK_GATE_FIELD"
          # A notice is the tick's answer, not a failure: it exits 0, and the decision line says NOTIFY.
          exit "$(refuse_ordinary_exit tick 1)"
        fi
        if [ "$TICK_DECISION" = FILL ]; then
          tick_fill_sentence
          tick_decision_line FILL "$TOTAL" "$OPEN" "" "" "$SCHED_FILL"
          exit 0
        fi
        if [ "$TICK_DECISION" = ON-YOU ]; then tick_on_you_say
        else say "QUIET — engaged, nothing dispatched yet on this session"; fi
        tick_decision_line "$TICK_DECISION" "$TOTAL" "$OPEN"
        exit 0
      fi
      die "REFUSED — no roster at $ROSTER_FILE; this is not the same as an empty one."
      die "An engaged session with nothing dispatched yet is QUIET under the root the walk chose, so"
      die "reaching this line means the wrong project root was resolved, and nothing was read to"
      die "decide DISARM from."
      # The walk, one line per ancestor with its verdict.
      die "The root came from this walk over the ancestors of $PWD (path, then verdict):"
      printf '%s\n' "$TICK_ROOT_WALK" | while IFS= read -r ROOT_CAND; do
        die "  $ROOT_CAND"
      done
      exit 2
    fi

    # The run state, read only when nothing is open.
    RUN_STATE=open
    RUN_STATE_WHY="the roster still carries open work"
    # DISARM keeps the roster's count, never the live set's.
    if [ "$OPEN_ROSTER" -eq 0 ]; then
      # Resolved in this shell: `run_state` runs in a subshell.
      resolve_run "$REPO_REAL" "$SESSION_ID"
      RUN_STATE_RAW="$(run_state "$REPO_REAL" "$SESSION_ID")"
      RUN_STATE="${RUN_STATE_RAW%%|*}"
      RUN_STATE_WHY="${RUN_STATE_RAW#*|}"
    fi

    # DISARM: nothing open and the run delivered after this session's binding; a lull between batches is no finish.
    if [ "$OPEN_ROSTER" -eq 0 ] && [ "$RUN_STATE" = delivered ]; then
      # The gate line and the plan report on the terminal tick too.
      gate_report "$REPO_REAL" "$SESSION_ID"
      tick_plan_memoised tick_plan_report
      tick_conclude DISARM
      tick_gate_report
      say "DISARM — no open row on this roster and the run is delivered (${RUN_STATE_WHY}); nothing is left to watch."
      tick_decision_line DISARM "$TOTAL" "$OPEN" "" "" "" "" "$TICK_GATE_FIELD"
      exit 0
    fi

    # ─────────────────────────────────────── the lease overrun
    # A tree standing after its row was discharged is a slot nobody holds (lib/worktree.sh): a note and `trees=`,
    # never a band, and nothing removed.
    LEASE_TREES=""
    LEASE_FILE="$(mktemp "${TMPDIR:-/tmp}/bionic-poker-verdict.XXXXXX" 2>/dev/null)" || LEASE_FILE=""
    if [ -n "$LEASE_FILE" ]; then
      printf '%s\n' "$VERDICT_OUT" > "$LEASE_FILE" 2>/dev/null
      while IFS= read -r LEASE_LINE; do
        [ -n "$LEASE_LINE" ] || continue
        LEASE_PATH="$(printf '%s' "$LEASE_LINE" | cut -f1)"
        LEASE_ROW="$(printf '%s' "$LEASE_LINE" | cut -f2)"
        [ -n "$LEASE_PATH" ] && [ -n "$LEASE_ROW" ] || continue
        note "tree stands $LEASE_PATH — row discharged; land or remove"
        LEASE_TREES="${LEASE_TREES}${LEASE_TREES:+,}$(clean "$LEASE_PATH")"
      done <<EOF
$(worktree_lease_overruns "$REPO_REAL" "$LEASE_FILE")
EOF
      rm -f "$LEASE_FILE" 2>/dev/null || :
    else
      die "WARN — no temporary file for the lease walk; standing worktrees were not checked."
    fi

    # ─────────────────────────────────────── the scheduler: pressure, then fills, after DISARM
    tick_scheduler

    # ─────────────────────────────────────── the ranked decision
    # Two NOTIFY contributors, both about a row: past its declared duration, or quieter than its declared cadence.
    tick_band

    if [ "$TICK_DECISION" = NOTIFY ]; then
      tick_gate_report
      [ -n "$NOTIFY_DETAIL" ] && tick_owe NOTIFY "${NOTIFY_ROWS//,/ }" "past its duration: ListAgents and message the agent" "NOTIFY — past declared duration: $NOTIFY_DETAIL"
      [ -n "$QUIET_DETAIL" ] && tick_owe NOTIFY "${NOTIFY_ROWS//,/ }" "quiet past its cadence: ListAgents and message the agent" "NOTIFY — quieter than the declared cadence: $QUIET_DETAIL"
      tick_decision_line NOTIFY "$TOTAL" "$OPEN" "$NOTIFY_ROWS" \
        "$(clean "${NOTIFY_DETAIL}${NOTIFY_DETAIL:+${QUIET_DETAIL:+; }}${QUIET_DETAIL}")" \
        "$SCHED_FILL" "$LEASE_TREES" "$TICK_GATE_FIELD"
      # The notice is an ordinary answer (lib/refuse.sh, the list): exit 0, read from the decision line.
      exit "$(refuse_ordinary_exit tick 1)"
    fi

    # The QUIET line names the run state on an empty roster, keyed on the roster's count.
    if [ "$TICK_DECISION" = FILL ]; then
      tick_fill_sentence
    elif [ "$TICK_DECISION" = STANDDOWN ] && [ -n "$SD_LOAD_NAME" ]; then
      say "STANDDOWN — ${SD_ORDER_NAMES}: each line above says why; TaskStop each."
    elif [ "$TICK_DECISION" = STANDDOWN ]; then
      say "STANDDOWN — ${SD_ORDER_NAMES} met and still on the panel; TaskStop each, or hold it."
    elif [ "$TICK_DECISION" = ON-YOU ]; then
      tick_on_you_say
    elif [ "$OPEN_ROSTER" -eq 0 ]; then
      say "QUIET — no open row on this roster, but the run is not delivered (${RUN_STATE_WHY}); the watch goes on."
      tick_stuck_report
    else
      say "QUIET — $OPEN_ROSTER open row(s) on this roster, none past their declared duration and none quieter than its declared cadence."
      # WAITING only when nothing is ready; a ready row not offered has its WAIT line.
      case "${SCHED_READY_ALL:-}" in
        *[!\ ]*) : ;;
        *) say "WAITING — ${OPEN_ROSTER} running, nothing ready" ;;
      esac
    fi
    tick_decision_line "$TICK_DECISION" "$TOTAL" "$OPEN" "" "" "$SCHED_FILL" "$LEASE_TREES"
    exit 0
  }

  # ---------------------------------------------------------------- the watcher's pass
  #
  # One pass of the tick with no model, exiting with lib/patrol.sh's codes: a wake prints its one line composed from the
  # owed list (`watch_wake_line`), which the tick, then the pass, put each act on; a refused tick is a refused pass, a
  # run resting on the person rests, and while the run's pull request is open the merge is looked for
  # (`watch_merge_look`). BIONIC_WATCH_PR and BIONIC_WATCH_LOOK, when the watcher names them, hold the request watched
  # and the look kept.
  poker_verb_watch_pass() {
    local out facts rc line="" room=0 rest=no pr=no pr_root="" pr_plan="" look="" root stamp="" tok="" fl="" k v own=""
    [ -n "${BIONIC_WATCH_LOOK:-}" ] && [ -f "$BIONIC_WATCH_LOOK" ] && [ ! -L "$BIONIC_WATCH_LOOK" ] && look="$BIONIC_WATCH_LOOK"
    out="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pass.XXXXXX" 2>/dev/null)" \
      && facts="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pass.XXXXXX" 2>/dev/null)" || {
      die "REFUSED — no scratch file for the owed list; the pass did not run. Once the temporary directory takes a file, run again: bash $HOOK_DIR/session-poker.sh tick --watch"
      exit "$WATCH_RC_REFUSED"
    }
    if watch_pass_kept; then root="$WP_ROOT"
      pr="$WL_PR"; rest="$WL_REST"; pr_root="$WL_REPO"; pr_plan="$WL_PLAN"
    else
      root="$WP_ROOT"
      # The look is emptied, and the stamp and token taken, before the tick reads anything.
      if [ -n "$look" ] && [ -n "$root" ]; then
        : > "$look" 2>/dev/null
        stamp="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pass.XXXXXX" 2>/dev/null)" && watch_look_token "$root" && tok="$WL_TOKEN" \
          || { [ -z "$stamp" ] || rm -f "$stamp"; stamp=""; }
      fi
      BIONIC_WATCH_OWED="$out" BIONIC_WATCH_FACTS="$facts" BIONIC_WATCH_STAMP="$stamp" bash "$HOOK_DIR/${0##*/}" tick > /dev/null
      rc=$?
      case "$rc" in
        0|1) ;;
        *) rm -f "$out" "$facts" ${stamp:+"$stamp"}
           die "REFUSED — the tick refused (exit $rc); this pass decided nothing. Its refusal is printed above; mend what it names, then run again: bash $HOOK_DIR/session-poker.sh tick --watch"
           exit "$WATCH_RC_REFUSED" ;;
      esac
      { IFS= read -r fl; while IFS='=' read -r k v; do case "$k" in root) pr_root="$v" ;; plan) pr_plan="$v" ;; own) own="$v" ;; esac; done; } < "$facts" 2>/dev/null
      case "$fl" in watch-facts/v[0-9]*) ;; *) fl="" ;; esac
      case "$fl" in *'|rest=yes'*) rest=yes ;; esac
      case "$fl" in *'|pr=open'*) pr=open ;; esac
      room="$(watch_room_count "$root" "${CLAUDE_CODE_SESSION_ID:-}" "$out")"; line="$(watch_wake_line "$out" "$room")"
      # Only the person can restore read access to the plan: owed while the facts say so.
      [ -n "$line" ] || case "$fl" in *'|plan=unreadable'*)
        watch_owe "$out" PLAN unreadable "only the person can restore read access to the bound plan: tell them"
        line="$(watch_wake_line "$out" "$room")" ;; esac
      # KEPT ONLY over a tick that woke nothing and named its answer still, whose own writes moved nothing it reads.
      if [ -n "$stamp" ] && [ -z "$line" ]; then
        case "$fl" in *'|still=yes'*)
          watch_look_token "$root" && [ "$WL_TOKEN" = "$tok" ] && ! watch_look_docs_moved "$pr_plan" "$stamp" "$own" \
            && watch_look_keep "$look" "$stamp" "$tok" "$root" "$pr_root" "$pr_plan" "${pr#no}" "$rest" "$own" ;;
        esac
      fi
      rm -f ${stamp:+"$stamp"}
    fi
    if [ -n "${BIONIC_WATCH_PR:-}" ] && [ ! -L "$BIONIC_WATCH_PR" ]; then
      if [ "$pr" = open ]; then printf 'open\n' > "$BIONIC_WATCH_PR"; else : > "$BIONIC_WATCH_PR"; fi
    fi 2>/dev/null
    if [ -z "$line" ]; then
      poker_watch_interval_seconds >/dev/null \
        || watch_owe "$out" watch-interval refused "set watch-interval: to $((WATCH_INTERVAL_MAX / 60))m or less in .bionic/config.yaml"
      [ -n "$(watch_wake_line "$out" "$room")" ] || [ "$pr" = no ] || watch_merge_look "$pr_root" "$pr_plan" "$out"
      line="$(watch_wake_line "$out" "$room")"
    fi
    rm -f "$out" "$facts"
    if [ -n "$line" ]; then
      printf '%s\n' "$line"
      exit "$WATCH_RC_WAKE"
    fi
    [ "$rest" = no ] || exit "$WATCH_RC_REST"
    exit "$WATCH_RC_QUIET"
  }

  # width --why '<reason>' answers WIDTH at the key the last pass wrote on its room event: the verb holds no live head
  # or readings to compute one, and the tick is quiet until the key moves.
  poker_verb_width() {
    local run plan ev key
    run="$(session_run "$(project_root "$PWD")" "${CLAUDE_CODE_SESSION_ID:-}" 2>/dev/null)"; plan="${run#bound-open }"
    [ "$plan" != "$run" ] && bionic_need reader.sh reader_log && bionic_need log.sh log_append \
      && ev="$(reader_events "$plan" 2>/dev/null)" && key="$(printf '%s\n' "$ev" | awk -F'|' "${_LINE_FIELDS_AWK:-}"'line_ev() == "room" { k = line_kv("key") } END { print k }')" \
      && [ -n "$key" ] && RUN_LOG="$(reader_log "$plan" 2>/dev/null)" \
      log_append width "key=$key" "why=$WD_WHY" \
      || { die "REFUSED — no WIDTH question stands: no open run bound here, or the last pass asked none; nothing was written. run again: session-poker.sh width --why '<reason>' after a pass that names WIDTH"; exit 1; }
    say "width — answered: $WD_WHY; WIDTH is quiet until a row lands, a wait moves or the room does."
    exit 0
  }

  # ---------------------------------------------------------------- the look a pass keeps over a still run
  #
  # Over a run no clock can move, the pass keeps a token of what the tick reads (git, the state directory but the
  # tick's and watcher's own files, the config), stamped before the tick began; a later pass with the same token
  # and nothing newer under the docs root runs no tick. Doubt runs the tick.
  _WL_STAT=""
  watch_look_token() {  # <root> -> WL_TOKEN, `<cksum>-<bytes>`; rc 1 with no root
    local root="${1:-}" a b
    WL_TOKEN=""
    [ -d "$root" ] || return 1
    [ -n "$_WL_STAT" ] || { _WL_STAT="-f %N|%z|%Fm"; ! stat -c %n / >/dev/null 2>&1 || _WL_STAT="-c %n|%s|%y"; }
    set -- ${_WL_STAT%% *} "${_WL_STAT#* }"
    read -r a b _ < <({
      git -C "$root" status --porcelain=v2 --branch 2>&1
      git -C "$root" for-each-ref 2>&1
      git -C "$root" diff --no-ext-diff --no-color HEAD 2>&1
      cd "$root/.bionic" 2>/dev/null && find . -mindepth 1 -maxdepth 3 -type d ! -path ./tmp ! -path './tmp/*' -prune \
        -o -type f \( -path ./config.yaml -o -path './tmp/*' ! -name 'tick-digest-*' ! -name 'tick-run-*' \
        ! -name 'line-told-*' ! -name 'watch-*' ! -name 'close-*' \) -exec stat "$@" {} + 2>/dev/null
    } | cksum)
    WL_TOKEN="$a-$b"
  }
  # watch_look_docs_moved <plan> <reference file> [<bytes> <log>] -> rc 0 when anything under the plan's docs root is
  # newer than the reference, or no root is found. The plan's own folder is left out: the judge's dry copy is made there
  # each tick. So are a log still <bytes> long and its folder: the tick's own room append.
  watch_look_docs_moved() {
    local docs="${1:-}" own="${3:-}"
    own="${own#* }"; [ -n "${3:-}" ] && [ "$(wc -c < "$own" 2>/dev/null)" -eq "${3%% *}" ] 2>/dev/null || own=""
    docs="${docs%/*}"; docs="${docs%/*}"
    [ "${docs##*/}" = plans ] || return 0
    docs="${docs%/*}"
    [ -d "$docs" ] && [ -f "${2:-}" ] || return 0
    case "$2" in /*) ;; *) return 0 ;; esac
    own="${own:+./${own#"$docs"/}}"
    set -- "${1%/*}" "$2" "${own:--}"
    [ -n "$(cd "$docs" && find -H . -newer "$2" ! -path "./${1#"$docs"/}" ! -path "$3" ! -path "${3%/*}" -print -quit 2>/dev/null)" ]
  }
  watch_look_keep() {  # <look> <stamp> <token> <root> <repo> <plan> <pr> <rest> <own> -> the look written, its mtime the stamp's
    { printf 'watch-look/v2\ntoken=%s\nroot=%s\nrepo=%s\nplan=%s\npr=%s\nrest=%s\nown=%s\n' "$3" "$4" "$5" "$6" "$7" "$8" "$9" > "$1" \
      && touch -r "$2" "$1"; } 2>/dev/null || : > "$1" 2>/dev/null
  }
  # watch_pass_kept -> rc 0 when the look still holds (`watch_look_still`), asked once a pass at WP_ROOT.
  watch_pass_kept() {
    if [ -z "${WP_KEPT:-}" ]; then
      WP_KEPT=1; WP_ROOT="$(tick_state_root)" || WP_ROOT=""
      [ -n "${BIONIC_WATCH_LOOK:-}" ] && [ -f "$BIONIC_WATCH_LOOK" ] && [ ! -L "$BIONIC_WATCH_LOOK" ] \
        && watch_look_still "$BIONIC_WATCH_LOOK" "$WP_ROOT" && WP_KEPT=0
    fi
    return "$WP_KEPT"
  }
  # watch_look_still <look> <root> -> rc 0 when the look was kept at this root and nothing it covers has moved since,
  # with WL_REPO, WL_PLAN, WL_PR (`open` or `no`) and WL_REST (`yes` or `no`) set from it
  watch_look_still() {
    local f="${1:-}" tok="" r="" h="" k v own=""
    WL_REPO=""; WL_PLAN=""; WL_PR=""; WL_REST=""
    [ -s "$f" ] && [ ! -L "$f" ] && [ -n "${2:-}" ] || return 1
    while IFS='=' read -r k v; do
      case "$k" in watch-look/v2) h=1 ;; token) tok="$v" ;; root) r="$v" ;; repo) WL_REPO="$v" ;; plan) WL_PLAN="$v" ;;
        pr) WL_PR="$v" ;; rest) WL_REST="$v" ;; own) own="$v" ;; esac
    done < "$f"
    WL_PR="${WL_PR:-no}"; WL_REST="${WL_REST:-no}"
    [ -n "$h" ] && [ -n "$tok" ] && [ "$r" = "$2" ] && [ -d "$WL_REPO" ] && [ -f "$WL_PLAN" ] || return 1
    watch_look_token "$r" && [ "$WL_TOKEN" = "$tok" ] && ! watch_look_docs_moved "$WL_PLAN" "$f" "$own"
  }

  # watch_merge_look <root> <plan> <owed list> -> MERGED or DELIVERED owed once the run's pull request is merged
  # (`line_merge_seen --fetch`) and no row is out (`watch_rows_out`): close-out's `run` closes the run, its account
  # at .bionic/tmp/close-<sid>.out. A close that holds is owed on every pass.
  watch_merge_look() {
    local root="${1:-}" plan="${2:-}" seen co tmp acct rel
    [ -d "$root" ] && [ -f "$plan" ] || return 0
    bionic_need line.sh line_merge_seen || return 0
    seen="$(line_merge_seen "$plan" "$root" --fetch 2>/dev/null)" || return 0
    rel="$(close_account "${CLAUDE_CODE_SESSION_ID:-}")"; acct="$root/$rel"
    watch_rows_out "$plan" "$seen" "$acct" && return 0
    tmp="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-close.XXXXXX" 2>/dev/null)" || return 0
    ( cd "$root" && bash "$BIONIC_LIB/../close-out.sh" "$plan" run ) > "$tmp" 2>&1 < /dev/null
    co=$?
    # A close whose last line is its refusal held, whatever it exited.
    case "$co|$(tail -1 "$tmp")" in
      "0|bionic: close-out refused — "*)
        co="$(refuse_ordinary 2>/dev/null | awk -F'|' '$1 == "close-out" { print $3; exit }')"
        case "$co" in ''|0|*[!0-9]*) co=1 ;; esac ;;
    esac
    if [ -d "$root/.bionic/tmp" ] && [ ! -L "$root/.bionic/tmp" ] && [ ! -L "$acct" ]; then cat "$tmp" > "$acct" 2>/dev/null; fi
    rm -f "$tmp"
    if [ "$co" -eq 0 ]; then
      watch_owe "$3" DELIVERED "" "$(tick_delivered_act "$rel")"
    else
      watch_owe "$3" MERGED "" "close-out held (exit $co): mend what $rel names"
    fi
  }

  # watch_rows_out <plan> <merge seen> <account> -> rc 0 while a row has a live writer, the account written, no wake (a
  # hold); rc 1 when nobody is out. The close wipes state a live writer reads, so it waits.
  watch_rows_out() {
    local plan="$1" acct="$3" held rc ids=""
    if bionic_need patrol.sh patrol_rows_out; then held="$(patrol_rows_out "$plan" 2>/dev/null)"; rc=$?; else held=""; rc=2; fi
    if [ "$rc" -ne 0 ]; then ids=unread; held="the rows or their rosters cannot be read"
    else ids="$(printf '%s\n' "$held" | awk -F'\t' '$1 != "" { printf "%s%s", (n++ ? " " : ""), $1 }')"; fi
    [ -n "$ids" ] || return 1
    if [ -d "${acct%/*}" ] && [ ! -L "${acct%/*}" ] && [ ! -L "$acct" ]; then
      { printf 'rows out: %s — the close waits until each writer is acked or gone\n' "$ids"
        printf '%s\n' "$held" | awk -F'\t' 'NF >= 3 { printf "  %s: %s open on roster %s\n", $1, $2, substr($3, 1, 8) } NF < 3 && $0 != "" { print "  " $0 }'
      } > "$acct" 2>/dev/null
    fi
    return 0
  }
