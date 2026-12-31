# shellcheck shell=bash
# hooks/poker/tick.sh — the tick and the watcher's pass (tick, tick --watch): the scheduler, why each row waits,
# whether a row's agent is running, and the decision line. A part of hooks/session-poker.sh; it defines functions only.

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

# --- the scheduler
# FILL is sized at the gate (`fill_gate_width`, lib/fill.sh), and every tick prints one gate line:
#   gate share=<n> used=<n>% cores=<n> busy=<in use> promised=<let in, not in use yet> held=<back> free=<n> admitted=<n> waiting=<n> room=<yes|no> widths: <key>=<n>[,<key>=<n>…]|none
# A FILL is advisory: the orchestrator dispatches, and hooks/patrol-duties-gate.sh holds its turn until it does.

# tick_words <command…> -> its lines joined by spaces, each followed by one; its stderr dropped
tick_words() { local x; x="$("$@" 2>/dev/null)"; x="${x//$'\n'/ }"; printf '%s' "${x:+$x }"; }
space_field() { line_field "${1// /|}" "$2"; }  # <record> <key> -> value on stdout, empty if absent

# --- the gate report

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
  SCHED_GATE_ROOM=no; SCHED_OVER=no
  SCHED_OWED="$(sched_owed)"
  if ! declare -F gate_room >/dev/null 2>&1 || ! declare -F fill_gate_width >/dev/null 2>&1; then
    say "gate unreadable — lib/gate.sh did not load, so no row is offered"
    return 0
  fi
  _RES_BUSY_ONCE=''; _res_busy_once
  st="$(gate_state 2>/dev/null)"
  rm="$(gate_room --plan "${SCHED_PLAN:-}" --owed "$SCHED_OWED" 2>/dev/null)"
  share="$(space_field "$st" share)"; used="$(space_field "$st" used)"
  SCHED_GATE_ROOM="$(space_field "$rm" room)"
  say "gate share=${share:--} used=${used:--}% cores=$(space_field "$rm" cores) busy=$(space_field "$rm" busy) promised=$(space_field "$rm" promised) held=$(space_field "$rm" held) free=$(space_field "$rm" free) admitted=$(space_field "$st" admitted) waiting=$(space_field "$st" waiting) room=${SCHED_GATE_ROOM:-no} widths: $(gate_widths)"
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

# What the open writers are still promised.
sched_owed() {
  if ! declare -F fill_gate_owed >/dev/null 2>&1; then printf '0'; return 0; fi
  printf '%s' "${TICK_OCC_NAMES:-}" | fill_gate_owed "${SCHED_PLAN:-}" "${ROSTER_FILE:-}" "${SESSION_ID:-}"
}

# tick_started -> an act owed for each started task never dispatched: its place stands until then.
tick_started() {
  local s n r at c way
  fill_started "${SCHED_PLAN:-}"
  while IFS=$'\t' read -r s n r at c; do
    [ -n "$n" ] || continue
    way="dispatch its agent under that name"
    [ "$r" = - ] || way="dispatch it (session-poker.sh start $r $n prints the call), or drop the task (task-add $r --drop --why '<why>')"
    tick_owe UNDISPATCHED "$n" "$way" "UNDISPATCHED $n — started at $(time_local "$(iso_epoch "$at")" '%-I:%M %p') and no agent dispatched, its place holds $c cores: $way"
  done <<< "$FILL_STARTED"
}

# --- the plan report
# The HELD (`ext:<slug>`), LEDGER (`units_findings`) and UNBORN (`units_unborn_holds`) lines, said once by every arm that
# decides; the step holds stay in `SCHED_HOLDS` for the no-FILL line. An unborn row that holds a row or was refused is
# owed, so the watch wakes on it; one only written and holding nothing, or whose plan change the person has yet to answer,
# is said. Called under `tick_plan_memoised`.
# Set in hooks/session-poker.sh, before any part loads: SCHED_HOLDS.
tick_plan_report() {
  local step hold finding kind rest val held line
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
  while IFS=$'\t' read -r hold finding held; do
    [ -n "$hold" ] || continue
    line="UNBORN $hold — holds ${held:-nothing}${finding:+; refused: $(clean "$finding")}"
    if [ -n "$held$finding" ] && [ -n "$(tick_open_asks approve:amend)" ]; then
      say "$line; it waits on the person's answer to approve:amend"
    elif [ -n "$held$finding" ]; then
      tick_owe UNBORN "$hold" "register it (task-add $hold), or drop it on the person's word (task-add $hold --drop --why '<why>')" "$line" "$held"
    else
      say "$line"
    fi
  done <<EOF
$(units_unborn_holds "$SCHED_PLAN" "$step" 2>/dev/null)
EOF
  return 0
}

# --- the run's facts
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

# --- why each row waits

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
  done <<< "${1//; /$'\n'}"
  bionic_need owed.sh owed_approval_answers || return 0
  for c in $names; do
    OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open --answers "$(owed_approval_answers "$c")" "approve:$c" "approval: $c" "$2" >/dev/null 2>&1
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
  bionic_need line.sh line_held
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
    [ -z "$TICK_MARKS" ] || OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open --answers "keep the target;change course" "$k" "Goal missed: $t" "poker: GOAL $t missed — $m: $rd." >/dev/null 2>&1
    tick_owe GOAL "${t%% *}" "missed; put it to the person" "GOAL $t missed — $m: $rd; owed: $k" "round-$(( ${gr%%|*} + 1 ))"
  done <<TOG
$(plan_goals_read "$1" "$2" "$(landing_report "$2" "$REPO_REAL" yes 2>/dev/null)")
TOG
  return 0
}

# Says the release approval's early line (lib/release-early.sh) beside the WAIT lines while an integrate row is open;
# the library judges steps 6 to 8 in this process, reusing the readings state the tick holds at its head.
tick_release_early() {  # <units_rows output> -> always 0; says the early line when one fact fails
  local why c=$'[^\t\n]*\t'
  [[ $'\n'"$1" =~ $'\n'$c${c}integrate$'\t'($c){6}(pending|active) ]] || return 0
  bionic_need release-early.sh release_early || return 0
  why="$( cd "$REPO_REAL" 2>/dev/null && CLAUDE_CODE_SESSION_ID="$SESSION_ID" release_early "$SCHED_PLAN" 2>/dev/null )"
  # Early is an ordinary answer, so its line is read, never its exit.
  case "${why%%$'\n'*}" in "$RELEASE_EARLY_LINE "*) say "${why%%$'\n'*}" ;; esac
  return 0
}

# What each criterion only the person approves still owes, from step 5, which proves them: a NOTE, which an
# unchanged tick prints, told once.
tick_person_owes() {
  local ac owes k
  [ -n "$TICK_MARKS" ] && [ "${SCHED_STEP%[ab]}" -ge 5 ] 2>/dev/null || return 0
  while IFS=$'\t' read -r ac owes; do
    k="owes/v1|$ac|$owes"
    ! /usr/bin/grep -qxF "$k" "$LT_TOLD" 2>/dev/null || continue
    say "NOTE $ac — every other criterion is settled, and it still owes $owes"
    tick_told "$k"
  done < <(DOCS_ROOT="$(docs_root "$REPO_REAL")"; bionic_need walls.sh matrix_person_owes && matrix_person_owes "$SCHED_PLAN")
}

tick_wait_report() {  # -> says the WAIT and CHAIN lines from the FILL arm's SCHED_*; sets SCHED_BEHIND (ready rows parked for width), SCHED_WAITING, SCHED_CHAIN
  local rows waiting all offered held line chain ids mins edges split sp_id sp_sz sp_nf sp_k wl mhold mh_title mh_id own said
  SCHED_WAITING=""; SCHED_CHAIN=""
  [ -n "${SCHED_PLAN:-}" ] && [ -n "${SCHED_STEP:-}" ] || return 0
  rows="$(units_rows "$SCHED_PLAN" 2>/dev/null)" || return 0
  [ -n "$rows" ] || return 0
  waiting="$(units_waiting "$SCHED_PLAN" "$SCHED_STEP" 2>/dev/null)"; SCHED_WAITING="$waiting"
  all="${SCHED_READY_ALL:-}"
  own="$(units_orchestrator_ids "$SCHED_PLAN" integrate)"
  offered="$(printf '%s' "${SCHED_READY:-}" | tr '\n' ' ')"
  held="$(fill_held_ids "$SCHED_PLAN" "$(printf '%s\n' "$rows" | awk -F'\t' '$10 == "pending" { print $1 }')" 2>/dev/null)"
  mhold=""
  if mh_title="$(fill_merge_hold "$SCHED_PLAN" 2>/dev/null)"; then
    for mh_id in $(fill_integrate_ids "$SCHED_PLAN"); do mhold="${mhold}${mh_id}"$'\t'"${mh_title}"$'\n'; done
  fi
  said=""; case "$waiting" in *approval:D[0-9]*) ! bionic_need owed.sh owed_refused || said="$(owed_refused "$SCHED_PLAN" words)" ;; esac
  SCHED_BEHIND=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case "$line" in *" — ready; no writer slot free (gap "*) SCHED_BEHIND="${SCHED_BEHIND}${SCHED_BEHIND:+ }${line%% *}" ;; esac
    wl="WAIT $(clean "$line")"
    say "$wl"
    tick_owed_approval "${line#* — }" "poker: $wl"
  done <<TICK_WAIT
$(printf '\034rows\n%s\n\034wait\n%s\n\034held\n%s\n\034mhold\n%s\n\034said\n%s' "$rows" "$waiting" "$held" "$mhold" "$said" | awk -F'\t' \
    -v offered=" $offered " -v all=" $all " -v own=" $own" -v gap="${SCHED_GAP:-0}" '
  $0 == SUBSEP "rows" { part = 1; next }
  $0 == SUBSEP "wait" { part = 2; next }
  $0 == SUBSEP "held" { part = 4; next }
  $0 == SUBSEP "mhold" { part = 5; next }
  $0 == SUBSEP "said" { part = 6; next }
  part == 6 && $1 != "" { no["approval:" $1] = ", " $2 ": " $3 }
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
            if (r in no) t = r no[r]
          } else if (nw[key] == 1 && wid[key, 1] == r) {
            t = "waits for " r " (" wst[key, 1] ")"
          } else {
            t = "reads " r ", written by "
            for (w = 1; w <= nw[key]; w++) t = t (w > 1 ? ", " : "") wid[key, w] " (" wst[key, w] ")"
          }
          reason = reason (reason == "" ? "" : "; ") t
        }
      } else if (index(all, " " i " ") && !index(own, " " i " ")) {
        reason = "ready; no writer slot free (gap " gap ")"
      } else if (i in hold) {
        reason = hold[i]
      } else continue
      printf "%s — %s\n", i, reason
    }
  }')
TICK_WAIT
  tick_release_early "$rows"
  tick_person_owes
  edges="$(units_edges "$SCHED_PLAN" 2>/dev/null)"
  chain="$(sitrep_chain "$SCHED_PLAN" "$rows" "" "$edges")" || { say "CHAIN unknown — the chain could not be read"; return 0; }
  case "$chain" in
    cycle$'\t'*) say "CHAIN unknown — a cycle among ${chain#cycle$'\t'}"; return 0 ;;
    chain$'\t'*) chain="${chain#chain$'\t'}" ;;
    *) return 0 ;;
  esac
  ids="${chain%%$'\t'*}"; mins="${chain##*$'\t'}"
  say "CHAIN ${ids//,/→} (${mins} min)"
  split="$(units_split_candidate "$SCHED_PLAN" "$ids" "$edges" 2>/dev/null)"
  SCHED_CHAIN="${ids//,/→} (${mins} min)"$'\t'"${split%%$'\t'*}"
  case "${SCHED_IDLE_AT:-}" in ''|*[!0-9]*) return 0 ;; esac
  [ -n "$split" ] || return 0
  IFS=$'\t' read -r sp_id sp_sz sp_nf sp_k <<< "$split"
  gate_room --plan "$SCHED_PLAN" --owed "$SCHED_OWED" --owed "$SCHED_GAP" >/dev/null 2>&1 || return 0
  say "SPLIT $(clean "$sp_id") — ${sp_sz} min, ${sp_nf} files, ${sp_k} rows wait on it; width idles at ${SCHED_IDLE_AT}"
}

# With room, writer rows waiting and none ready, WIDTH names the longest chain and the split candidate. Run by the pass, the room is appended as `room` whenever it moves, in
# TICK_ROOM_OWN when the log is no newer than BIONIC_WATCH_STAMP.
tick_width_report() {  # -> reads SCHED_* the FILL arm and tick_wait_report set
  local n m ids chain split cur last log own="" wkey=""
  read -r n m ids <<< "$(printf '%s\n' "$SCHED_WAITING" | awk -F'\t' -v rooms="$(fill_rooms "$SCHED_PLAN")" '
    $1 == "" || index(rooms, " " $1 "=r ") { next }
    !($1 in w) { id[++n] = $1; w[$1] = 1 }
    $2 !~ /^approval:/ { c[$1] = 1 }
    END { for (k = 1; k <= n; k++) if (c[id[k]]) { m++; a = a "," id[k] }
      print n + 0, m + 0, substr(a, 2) "-" }')"
  if [ "$SCHED_GAP" -gt 0 ] && [ "$SCHED_READY_W" = 0 ] && [ "$m" -gt 0 ]; then
    wkey="$(tick_width_key "$SCHED_PLAN" "$SCHED_STEP")"
    chain="${SCHED_CHAIN%%$'\t'*}"; split="${SCHED_CHAIN#*$'\t'}"
    ids="${ids%-}"; tick_owe WIDTH "${ids//,/ }" "split, reorder or answer it: chain ${chain//→/>}; split: ${split:-none}" \
      "WIDTH ${ids} — chain ${chain:-unknown}; split: ${split:-none}" "$wkey"
  fi
  cur="free=$SCHED_GAP|waiting=$n|running=$TICK_OCCUPIED|key=$wkey"
  [ -n "${BIONIC_WATCH_FACTS:-}" ] && bionic_need reader.sh reader_log && bionic_need log.sh log_append \
    && log="$(reader_log "$SCHED_PLAN" 2>/dev/null)" && last="$(tick_room_last "$SCHED_PLAN")" || return 0
  [ "$last" = "$cur" ] && return 0
  [ -f "${BIONIC_WATCH_STAMP:-}" ] && { ! log_file "$log" || ! log_newer "$_LOG_FILE" "$BIONIC_WATCH_STAMP"; } && own=1
  RUN_LOG="$log" log_append room "free=$SCHED_GAP" "waiting=$n" "running=$TICK_OCCUPIED" "key=$wkey" && [ -n "$own" ] \
    && log_file "$log" && TICK_ROOM_OWN="$(reader_size "$_LOG_FILE") $_LOG_FILE" || :
}

tick_room_last() {  # <plan> -> the run's newest room event, its four fields
  bionic_need reader.sh reader_kept_read && reader_kept_read "$1" state '$1 == "last" && line_kv("of") == "room" {
    print "free=" line_kv("free") "|waiting=" line_kv("waiting") "|running=" line_kv("running") "|key=" line_kv("key") }'
}

# tick_width_key <plan> <step> -> the WIDTH question's facts: each waiting row, what it waits on and that wait's writer.
# Not the rows landed nor the room, which leave every wait as it was.
tick_width_key() {
  local a b
  read -r a b _ <<< "$(units_waiting "$1" "$2" 2>/dev/null | cut -f1-3 | cksum)"
  printf '%s-%s' "$a" "$b"
}

# One line per standing finding the plan defers, owes a fix for or had waived (`owed_findings_said`):
#   poker: FINDING <record>#<n> <S> <reach> <fix|waived|defer> "<title>"
tick_finding_report() {  # -> says one FINDING line per standing finding rated defer, fix or waived
  local id s r p t
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] || return 0
  [ -n "$(tick_ask reader_q_findings)" ] && bionic_need owed.sh owed_findings_said || return 0
  while read -r id s r p t; do
    case "$p" in fix|waived|defer) say "FINDING $(clean "$id $s $r $p $t")" ;; esac
  done <<TICK_FINDINGS
$(owed_findings_said "$SCHED_PLAN" "$REPO_REAL" 2>/dev/null)
TICK_FINDINGS
}

tick_holder_state() {
  local n st at
  while IFS=$'\t' read -r n st at; do [ "$n" != "$1" ] || { printf '%s' "$st"; return 0; }; done <<< "${TICK_HOLDERS:-}"
}
# tick_held <KIND> <subjects> -> rc 0, TICK_HELD the open questions holding every subject of a task's act.
TICK_HELD_KINDS="GONE NOT-LANDED"
tick_held() {
  local s k t ids rows
  TICK_HELD=""
  case " $TICK_HELD_KINDS " in *" ${1:-} "*) ;; *) return 1 ;; esac
  if [ -z "${TICK_HOLDS+set}" ]; then
    TICK_HOLDS=""; rows="$(units_rows "${POKER_RUN_PLAN:-}" 2>/dev/null)"
    while IFS= read -r k; do
      case "$k" in
        decide:D[0-9]*) ids="$(decision_waiters "$POKER_RUN_PLAN" "${k#decide:}" "$REPO_REAL" 2>/dev/null)" ;;
        approve:?*) ids="$(sitrep_approval_rows "$POKER_RUN_PLAN" "$rows" "${k#approve:}" 2>/dev/null)" ;;
        *) continue ;;
      esac
      for t in $ids; do TICK_HOLDS="$TICK_HOLDS$t $k"$'\n'; done
    done <<< "$(tick_open_asks decide:; tick_open_asks approve:)"
  fi
  for s in ${2:-}; do
    ids=""
    while read -r t k; do
      [ "$t" = "$s" ] || continue
      ids=1; case ",$TICK_HELD," in *",$k,"*) ;; *) TICK_HELD="${TICK_HELD:+$TICK_HELD,}$k" ;; esac
    done <<< "$TICK_HOLDS"
    [ -n "$ids" ] || { TICK_HELD=""; return 1; }
  done
  [ -n "$TICK_HELD" ]
}
# tick_owe <KIND> <subjects> <act> <line> [<fact>] -> the line said, the act on the owed list (BIONIC_WATCH_OWED); an
# answered alert says its answer, owes nothing and sets TICK_ANSWERED. Always 0.
tick_owe() {
  TICK_ANSWERED=""
  watch_answers_load "${POKER_RUN_PLAN:-}"
  tick_held "$1" "$2" || :
  watch_owe "${BIONIC_WATCH_OWED:-}" "$1" "$2" "$3" "${5:-}" "$TICK_HELD"
  [ "$?" = 3 ] || { say "$4"; return 0; }
  TICK_ANSWERED=1; say "ANSWERED $1${2:+ $2} — $WATCH_WHY; it stays down while its facts are the same"
}
tick_standing_lines() {
  local s h c l
  [ -n "${LT_REC:-}" ] && bionic_need line.sh line_standing_open || return 0
  while IFS=$'\t' read -r s h c l; do
    [ -n "$s" ] || continue
    [ "$TICK_UNCHANGED" = yes ] || case "${TICK_STANDING_NAMED:-}" in *"|$s@$h|"*) continue ;; esac
    say "$(line_open_said standing "$s" "$h")"
  done < <(line_standing_open "$LT_REC" 2>/dev/null)
  return 0
}
# One line each pass per suite whose last landing run went past the limit: it lands, and the line asks the split.
tick_slow_lines() {
  local s n
  [ -n "${LT_REC:-}" ] && bionic_need line.sh line_slow_open || return 0
  while IFS=$'\t' read -r s n; do
    [ -z "$s" ] || say "$(line_open_said slow "$s" "$n")"
  done < <(line_slow_open "$LT_REC" 2>/dev/null)
  return 0
}
tick_told() {  # [<line>] -> told in LT_TOLD by the session's own tick, never through a link; a pass tells nothing
  [ -n "${TICK_MARKS:-}" ] && [ -n "${LT_TOLD:-}" ] && [ ! -L "$LT_TOLD" ] && tmp_dir_ok "${LT_TOLD%/*}" || return 0
  { [ -z "${1:-}" ] || printf '%s\n' "$1"; } >> "$LT_TOLD" 2>/dev/null
  return 0
}
# tick_restart <root> <plan> <agents working> -> TICK_RESTART and its _FILES and _KEY when files the run still loads
# (lib/patrol.sh `restart_used`) changed, no agent works and no tick of this session said it. The session's own tick
# records it held while agents work, and drops the record once nothing the run loads has changed.
tick_restart() {
  local row pid reload files p g names="" key told rl
  local -a fl=() gl=()
  row="$(bash "$BIONIC_LIB/../doctor.sh" --restart-lines 2>/dev/null \
    | awk -F'\t' -v s="$SESSION_ID" 'NF >= 6 && $2 == s { print; exit }')"
  [ -n "$row" ] && IFS=$'\t' read -r pid _ _ _ reload files <<< "$row" && [ "${files:--}" != - ] && IFS=, read -ra fl <<< "$files"
  while IFS=$'\t' read -r p g; do
    [ -n "$p" ] || continue
    names="${names:+$names,}$p"; gl[${#gl[@]}]="$g"
  done < <([ "${#fl[@]}" -eq 0 ] || restart_used "$2" "${fl[@]}")
  if [ -z "$names" ]; then [ -z "$TICK_MARKS" ] || restart_write "$1" "$SESSION_ID"; return 0; fi
  key="$(printf '%s|%s' "$names" "$reload" | cksum | awk '{ print "r" $1 "-" $2 }')"
  restart_read "$1" "$SESSION_ID" || :
  told="$RESTART_TOLD"
  [ "$told" != "$key" ] || return 0
  if [ "${3:-0}" -gt 0 ]; then
    [ -z "$TICK_MARKS" ] || restart_write "$1" "$SESSION_ID" held "$3" "$names" "$told" \
      || die "WARN — the restart record could not be written; the situation report does not show the restart waiting."
    return 0
  fi
  rl=""; [ "${reload:--}" = - ] || rl=", or reloaded since $reload"
  bionic_need english.sh english_list || :
  TICK_RESTART="restart needed — $(restart_changed "$names")${rl} (pid ${pid}); a restart gives $(english_list 9 "${gl[@]}"). Exit claude, then resume the run with: $RESTART_RESUME $SESSION_ID"
  TICK_RESTART_FILES="$names"; TICK_RESTART_KEY="$key"; TICK_RESTART_ROOT="$1"
}
poker_return_new() {  # <plan> <row> <at> -> 1 when the answers hold a later dispatch of the row: its brief has it
  local d r
  d="$(reader_kept_read "$1" state -v r="$2" '$1 == "one" && line_kv("of") == "dispatch" && line_kv("row") == r { print line_kv("at") }')"
  d="$(iso_epoch "$d")" r="$(iso_epoch "$3")"
  case "$d:$r" in *[!0-9:]*|:*|*:) return 0 ;; esac
  [ "$d" -le "$r" ]
}
# tick_returns -> per new return: a closed writer's row goes to pending, tree kept; a live one is owed it while its tree
# is clean at the ready's commit (`tick_returned_owed`).
tick_returns() {
  local ev r nm
  bionic_need units.sh units_row_back || TICK_RETURNS=""
  while IFS= read -r ev; do
    r="$(line_field "$ev" row)"; [ -n "$r" ] && poker_return_new "$POKER_RUN_PLAN" "$r" "$(line_field "$ev" at)" || continue
    nm="$(clean "$(_units_live "$POKER_RUN_PLAN" 2>/dev/null | awk -F'\t' -v id="$r" '$1 == id && $2 == "active" { print $3 }')")"
    case "$TICK_ACKED_NAMES" in *"|$nm|"*) ;; *) case $'\n'"$TICK_UNACKED_NAMES" in *$'\n'"$nm"$'\n'*) nm="" ;; esac ;; esac
    if [ -n "$nm" ] && units_row_back "$POKER_RUN_PLAN" "$r"; then
      say "BACK $r — returned $(line_field "$ev" why), its writer stopped: pending in its own tree for a fresh writer"; continue
    fi
    tick_returned_owed "$r" || continue
    tick_owe RETURNED "$r" "send its writer the RETURNED line; it fixes and says ready again" "RETURNED $r $(line_field "$ev" why) $(line_field "$ev" log)" "$ev"
  done <<< "$TICK_RETURNS"
}
tick_ready_of() {
  reader_kept_read "$POKER_RUN_PLAN" state -v r="$1" '$1 == "row" && line_kv("row") == r { print line_kv("commit") "\t" line_kv("tree") }' 2>/dev/null
}
tick_returned_owed() {
  local c t
  IFS=$'\t' read -r c t <<< "$(tick_ready_of "$1")"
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
tick_start_acked() {
  local n
  for n in $(awk -F'|' -v k="|agent_id=$1|" "$_LINE_FIELDS_AWK"'index($0, "roster-state/") == 1 && index($0 "|", k) { print line_kv("name") }' "$ROSTER_FILE" 2>/dev/null); do
    case "$TICK_ACKED_NAMES" in *"|$(clean "$n")|"*) return 0 ;; esac
  done
  return 1
}
_TICK_PUB_AWK='function pub() { print "run/v1|ev=published|row=" line_kv("row") "|commit=" line_kv("commit") "|kind=" line_kv("kind") "|at=" line_kv("at") (line_kv("numbers") == "" ? "" : "|numbers=" line_kv("numbers")) (line_kv("suites") == "" ? "" : "|suites=" line_kv("suites")) (line_kv("asked") == "" ? "" : "|asked=" line_kv("asked")) }
  function pk() { return "P" line_kv("row") "|" line_kv("commit") "|" line_kv("kind") "|" line_kv("at") "|" line_kv("numbers") }'
tick_published_of() {
  reader_kept_read "$POKER_RUN_PLAN" state -v r="$1" "$_TICK_PUB_AWK"'$1 == "pub" && line_kv("row") == r { pub() }'
}
tick_untold() {
  reader_kept_read "$POKER_RUN_PLAN" state -v tf="$1" "$_TICK_PUB_AWK"'
    BEGIN { if (tf != "") { while ((getline < tf) > 0) { t[$0] = 1; if (line_ev() == "published") t[pk()] = 1; else t["S" line_kv("seq")] = 1 }; close(tf) } }
    $1 ~ /^(standing|told)$/ && !(("S" line_kv("seq")) in t) { print ($1 == "told" ? "" : "run/v1|ev=standing|") $0 }
    $1 == "pub" { p = 1; if (!(pk() in t)) pub() }
    $1 == "ret" { r = r substr($0, length($1 $2) + 3) "\n" }
    $1 == "wait" { l = substr($0, length($1 $2) + 3); if (!(l in t)) w = w l "\n" }
    END { printf "%s%s", r, w; if (p) print "landed" }' 2>/dev/null
}
# tick_row_land <row> [<writer>] -> 0 with BS_OUT, its landing's words, the writer's roster row marked as `ready` marks one
# · 1 with BS_WHY, its refusal
tick_row_land() {
  BS_OUT="$( cd "$REPO_REAL" && PV_PLAN="$POKER_RUN_PLAN" PV_REPO="$REPO_REAL" record_row_land "$1" 2>&1 )" || {
    BS_WHY="$(printf '%s\n' "$BS_OUT" | /usr/bin/grep -m1 'REFUSED' | sed 's/^poker: //')"; return 1; }
  BS_OUT="$(clean "$(printf '%s\n' "$BS_OUT" | sed -n 's/^poker: landed [^ ]* — //p' | head -1)")"
  [ -z "${2:-}" ] || roster_mark_landed "$ROSTER_FILE" "$2" "${BS_OUT##* }" "$(iso_now)" || :
}
# tick_landed <row> <words> -> `LANDED <row> <commit>` owed, as a writer is sent it; its words said apart
tick_landed() {
  local ev="" c
  declare -F reader_kept_read >/dev/null 2>&1 && [ -n "${LT_REC:-}" ] && ev="$(tick_published_of "$1")"
  c="$(line_field "$ev" commit 2>/dev/null)"
  tick_owe LANDED "$1" "mark its task completed: TaskUpdate, then TaskList" "LANDED $1 ${c:-(its commit unread)}" "$c"
  say "landed $1 — $2"
  [ -z "$ev" ] || tick_told "$ev"
}

# tick_unlanded_tree <row> <writer> <Files cell> <tree> -> one NOT-LANDED line, on every tick, for a writer
# whose tree holds its record and a clean commit past the working head, not landing.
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

tick_plan_memoised() {
  if [ -n "${SCHED_PLAN:-}" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
    units_memoised "$SCHED_PLAN" "$@"
  else
    "$@"
  fi
}

# --- is this row's agent running?

# A writer blocked in `ready --within` is running: a row with a landing carrier or an open gate request is ACTIVE
# (`row_live_run`).
# Set in hooks/session-poker.sh, before any part loads: TICK_CARRIERS, TICK_CARRIERS_READ.
#
# Starts a check for an open entry with a check log, no live holder, no stop at its commit.
tick_check_revive() {
  local rec r m o c
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] && bionic_need line.sh line_check_ensure || return 0
  rec="$(_wt_proofs_path "$REPO_REAL" "$SCHED_PLAN" 2>/dev/null)" && line_held "$rec" || return 0
  tick_line_entries "$SCHED_PLAN"
  while IFS=$'\t' read -r r _ m _ _ _ o _ c _; do
    [ "$c" = - ] && [ "$o" != stalled ] && [ -f "$(_line_check_log "$rec" "$r")" ] || continue
    _line_held_live "$(_line_check_lock "$rec" "$r")" && continue
    if _line_check_stopped "$rec" "$r" "$m"; then
      tick_owe NOT-LANDED "$r" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED ${r} — its check stopped: its return could not be recorded ($(_line_check_log "$rec" "$r")); repair the run's log, then ready again" "${m:0:12}"
      continue
    fi
    line_check_ensure "$SCHED_PLAN" "$rec" "$r" && say "CHECK ${r} — no check was running for its open entry; pid ${DETACH_PID} checks it now"
  done <<EOF
$TICK_CARRIERS
EOF
}
# Starts the due run once it may start (lib/follow.sh `follow_ensure`), which needs nobody, so it says nothing. BUSY: an
# agent open holds a run that is due, or none is and two looks in a row found the machine busy. TICK_WHOLE: the run is
# started, due or running, or waits.
tick_follow() {
  local who act
  TICK_WHOLE=""
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] && bionic_need follow.sh follow_ensure && bionic_need patrol.sh watch_owe || return 0
  if follow_hold "$SCHED_PLAN"; then
    TICK_WHOLE=1; who="${FOLLOW_ENDED:-$FOLLOW_OPEN}"
    act="holds the due $FOLLOW_KIND run until it ends: if it may be gone, ListAgents"
    [ -z "$FOLLOW_ENDED" ] || act="ended, holds the due $FOLLOW_KIND run: register its work, or close its row"
    [ -z "$who" ] || tick_owe BUSY "${who//, / }" "$act" "BUSY $who — $act; $(follow_hold_said "$SCHED_PLAN")"
  fi
  # A run takes no machine an agent shares: with one open here, nothing is asked further.
  if follow_ensure "$SCHED_PLAN" >/dev/null 2>&1 || [ -n "$FOLLOW_WAITS" ]; then TICK_WHOLE=1; fi
  [ -z "$FOLLOW_BUSY" ] || tick_owe BUSY "${FOLLOW_WAITS:0:8}" "the $FOLLOW_KIND run waits for a quiet machine" \
    "BUSY ${FOLLOW_WAITS:0:8} — the $FOLLOW_KIND run waits for a quiet machine: $(clean "$FOLLOW_BUSY")" "${FOLLOW_WAITS:0:12}"
}
# One BREAK for each break event lib/follow.sh follow_owed prints.
tick_breaks() {
  local rec ev h
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] && bionic_need follow.sh follow_owed \
    && rec="$(_wt_proofs_path "$REPO_REAL" "$SCHED_PLAN")" || return 0
  while IFS= read -r ev; do
    h="$(line_field "$ev" head)"
    [ -n "$h" ] || continue
    tick_owe BREAK "$(line_field "$ev" test)" "open the fix task it names" "BREAK $(line_break_said "$ev")" "${h:0:12}"
  done < <(follow_owed "$SCHED_PLAN" "$rec" 2>/dev/null)
}
tick_line_entries() {  # <plan> -> TICK_ENTRIES, the line's entries, and TICK_CARRIERS, its present ones, as `_line_entries` prints them, read once a tick
  local rec
  [ "$TICK_CARRIERS_READ" = yes ] && return 0
  TICK_CARRIERS_READ=yes; TICK_ENTRIES=""
  bionic_need line.sh _line_entries || return 0
  rec="$(_wt_proofs_path "$REPO_REAL" "$1" 2>/dev/null)" || rec=""
  [ -n "$rec" ] && line_held "$rec" || return 0
  TICK_ENTRIES="$(_line_entries "$rec" "" 2>/dev/null)"
  TICK_CARRIERS="$(printf '%s\n' "$TICK_ENTRIES" | awk -F'\t' '$4 == "yes"')"
}
landing_carrier_names() {  # <plan> -> the names of the entries the line holds present, one a line
  tick_line_entries "$1"
  [ -z "$TICK_CARRIERS" ] || printf '%s\n' "$TICK_CARRIERS" | awk -F'\t' '$2 != "" { print $2 }'
}
row_live_run() {  # <roster-state row> -> 0 when the row's agent has a live landing carrier or an open gate request
  local name names
  name="$(line_field "$1" name)"
  [ -n "$name" ] || return 1
  if [ -n "${POKER_RUN_PLAN:-}" ] && [ -f "$POKER_RUN_PLAN" ]; then
    landing_carrier_names "$POKER_RUN_PLAN" | /usr/bin/grep -qxF -- "$name" && return 0
  fi
  declare -F gate_asked >/dev/null 2>&1 || return 1
  names="$(agent_sids "$1")"; gate_name "" "$name"; name=":$GATE_NAME"
  names=${names//$'\n'/$name$'\n'}$name
  gate_asked <<< "$names" >/dev/null 2>&1
}
# row_at_work <roster-state row> -> 0, ROW_WORK saying what shows it, when the row's agent has a live run, or its transcript
# moved within a call's length (`watch_at_work`).
row_at_work() {
  local f t
  ! row_live_run "$1" || { ROW_WORK="its run is live"; return 0; }
  f="$(agent_log_newest "$(line_field "$1" agent_id)" "$(agent_project_dir_for "$SESSION_ID")")" || return 1
  t="$(file_mtime "$f")" || return 1
  t=$(( $(now_epoch) - t ))
  watch_at_work "$t" && ROW_WORK="its transcript moved $(fmt_age "$t") ago"
}

tick_turn_ended() {  # <name> -> 0 when the roster holds the name's turn end since its last (re)start, read once a tick
  [ "$TICK_ENDED_READ" = yes ] || { TICK_ENDED="|$(roster_turn_ends "$ROSTER_FILE" | awk -F'\t' '{ printf "%s|", $1 }')"; TICK_ENDED_READ=yes; }
  case "$TICK_ENDED" in *"|$1|"*) return 0 ;; esac
  return 1
}

# A role that cannot write owes nothing: no line sent to it brings a file.
# An agent the session stopped since its last start owes no UNMET: the stop is the act UNMET names, and a stop's own
# turn end, judged before its report is read, is no news of it. Nor one a later message or its live run set to work.
tick_unmet_ends() {  # -> UNMET owed per unacked name whose turn ended unmet, keyed on its at
  local n id at st ends stopped="" sent="" said
  ends="$(roster_turn_ends "$ROSTER_FILE")"
  case "$ends" in *$'\t'UNMET*) ;; *) return 0 ;; esac
  [ -n "${TICK_TR:-}" ] || TICK_TR="$(session_transcript "$SESSION_ID")" || TICK_TR=""
  [ -z "$TICK_TR" ] || { stopped="$(tick_stopped_since_start "$(live_stops "$TICK_TR")")"; sent="$(live_messages "$TICK_TR")"; }
  while IFS=$'\t' read -r n id at st; do
    n="$(clean "$n")"
    case "$stopped" in *"|$n|"*) continue ;; esac
    case "${TICK_RUNS_KEY:-}" in "RUNNING $n "*|*$'\n'"RUNNING $n "*) continue ;; esac
    printf '%s\n' "$sent" | awk -v n="$n" -v at="$(_la_norm_ts "$at")" '$1 == n && $2 > at { f = 1 } END { exit !f }' && continue
    case "$st|"$'\n'"$TICK_UNACKED_NAMES" in UNMET\|*$'\n'"$n"$'\n'*) ;; *) continue ;; esac
    said="UNMET $n — its turn ended at $at and its contract is unmet"
    if role_is_readonly "$(line_field "$(roster_row_for_id "$ROSTER_FILE" "$id")" subagent_type)"; then say "$said; its role writes nothing, so it owes nothing"
    else tick_owe UNMET "$n" "stopped without its deliverable: send it the UNMET line, or stop it" "$said" "$at"; fi
  done <<< "$ends"
}
# tick_stopped_since_start <live_stops lines> -> `|<name>|...` for each roster name a TaskStop named, by name, address or
# id, at or after the name's last (re)start.
tick_stopped_since_start() {
  [ -n "${1:-}" ] || return 0
  TICK_STOPS="$1" awk -F'|' "$_LINE_FIELDS_AWK"'
    BEGIN { m = split(ENVIRON["TICK_STOPS"], sl, "\n") }
    index($0, "roster-state/") == 1 { n = line_kv("name"); if (n == "") next
      s = line_kv("restarted_at"); l = line_kv("launched_at"); if (l > s) s = l
      if (substr(s, 1, 19) > go[n]) go[n] = substr(s, 1, 19)
      a = line_kv("agent_id"); if (a != "") who[a] = n; who[n] = n }
    END { out = "|"
      for (i = 1; i <= m; i++) { t = sl[i]; sub(/ .*$/, "", t); sub(/@.*$/, "", t); at = substr(sl[i], index(sl[i], " ") + 1, 19)
        if (!(t in who)) continue; n = who[t]
        if (at >= go[n] && index(out, "|" n "|") == 0) out = out n "|" }
      print out }' "$ROSTER_FILE" 2>/dev/null
}

# --- the decision line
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

# --- the run waits only on the person
# tick_waits_only_on_person -> rc 0 when only the person can move the run: QUIET, nothing open, ready, filled or
# detached, undelivered, its plan readable, no pull request open, and every open ask on the person (the sitrep's
# gather, so the status line agrees). Else rc 1, TICK_REST_WHY the first fact. Prints nothing.
tick_waits_only_on_person() {
  local o
  TICK_REST_WHY=""
  [ "${TICK_DECISION:-}" = QUIET ] || { TICK_REST_WHY=decision; return 1; }
  [ "${OPEN_ROSTER:-1}" = 0 ] || { TICK_REST_WHY=open-row; return 1; }
  for o in ${TICK_ORPHANS:-}; do tick_held GONE "$o" || { TICK_REST_WHY=orphan-row; return 1; }; done
  case "${SCHED_READY_ALL:-}${SCHED_FILL:-}" in *[!\ ]*) TICK_REST_WHY=ready; return 1 ;; esac
  if [ -n "${TICK_RUNS_KEY:-}" ] || tick_runs_out || tick_drainer_out; then TICK_REST_WHY=detached-run; return 1; fi
  ! tick_run_delivered || { TICK_REST_WHY=delivered; return 1; }
  [ -z "${TICK_WHOLE:-}" ] || { TICK_REST_WHY=whole-run; return 1; }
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

# tick_late <event> [<deep>] -> 0 when nothing in motion brings the event a task waits on (units.sh `units_state`):
# proven while no follower runs, can start or waits to start; a cover while no reviewer lives and no open row writes
# the code, whose settling the reading waits for; an approval while none is asked of the person; a task while its own
# wait is late.
tick_late() {
  local s
  case "$1" in
    proven) bionic_need follow.sh follow_state || return 0
      case "$(follow_state "$POKER_RUN_PLAN" "$REPO_REAL")" in running*) return 1 ;; esac
      ! _follow_due "$POKER_RUN_PLAN" "$REPO_REAL" >/dev/null 2>&1 ;;
    cover*) ! units_rows "$POKER_RUN_PLAN" 2>/dev/null | awk -F'\t' "$(_units_files_awk)"'
        ($10 == "pending" || $10 == "active") && writes_head($9) { f = 1 } END { exit !f }' || return 1
      while IFS= read -r s; do
        [ -n "$s" ] || continue
        case "$(line_field "$(grep -F "|name=$s|" "$ROSTER_FILE" 2>/dev/null | grep -F 'roster-state/v1|' | tail -1)" subagent_type)" in
          *critic|*auditor) return 1 ;; esac
      done <<< "${OPEN_NAMES:-}"
      return 0 ;;
    approval:*) [ -z "$(tick_open_asks approve:)" ] ;;
    *) [ -z "${2:-}" ] || return 1
      s="$(units_state "$POKER_RUN_PLAN" "$1" 2>/dev/null)"
      case "$s" in "waiting "*) tick_late "${s#waiting }" deep ;; *) return 1 ;; esac ;;
  esac
}
# tick_review_act <question> <plan> [<state>] -> what its review waits on (lib/owed.sh `owed_review_act`): TICK_ACT the act
# owed, or TICK_WAIT the event that comes by itself; both empty when a reader can be dispatched. Asked once a tick (TICK_ACTS);
# a question whose state is not failing owes more than a reader only where its row's reading waits, asked there.
tick_review_act() {
  local a=$'\n'"${TICK_ACTS:-}"
  TICK_ACT=""; TICK_WAIT=""
  case "$a" in *$'\n'"$1	"*) a="${a#*$'\n'"$1	"}"; a="${a%%$'\n'*}"; TICK_ACT="${a%%	*}"; TICK_WAIT="${a#*	}"; return 0 ;; esac
  [ "${3:-failing}" = failing ] || return 0
  bionic_need owed.sh owed_review_act || return 0
  a="$(owed_review_act "$1" "$2" "$REPO_REAL")"
  case "$?:$a" in
    0:*"	") TICK_WAIT="${a%%	*}" ;;
    0:*) TICK_ACT="${a#*	}" ;;
    1:*) if [ -n "$(tick_open_asks "waive:$1")" ]; then TICK_WAIT="the person's waiver of $1"
      else TICK_ACT="put its waiver to the person (session-poker.sh waive $1 records it)"; fi ;;
  esac
  TICK_ACTS="${TICK_ACTS:-}$1	$TICK_ACT	$TICK_WAIT"$'\n'
}
# tick_waits <row> <words> -> 0 when the row is waiting (`units_state`): said as WAITING while its event is in motion,
# else owed NOT-LANDED naming the event and the act it owes, once a tick (TICK_WAITED); 1 when it is not waiting.
tick_waits() {
  local s ev act="" q
  case " ${TICK_WAITED:-} " in *" $1 "*) return 0 ;; esac
  # A walk owes its registration, which its refusal names.
  s=$'\n'"$1"$'\t[^\t]*\twalk\t'; [[ ! $'\n'"$(units_rows "$POKER_RUN_PLAN")" =~ $s ]] || return 1
  s="$(units_state "$POKER_RUN_PLAN" "$1" 2>/dev/null)"
  case "$s" in "waiting "*) ev="${s#waiting }"; TICK_WAITED="${TICK_WAITED:-} $1" ;; *) return 1 ;; esac
  tick_late "$ev" || { say "WAITING $1 on $ev — $2"; return 0; }
  # Each question's own act is named, so two lines of one tick never name two; one that waits owes no reader.
  case "$ev" in cover*)
    s="${ev#cover}"; ev=""
    for q in ${s//,/ }; do
      tick_review_act "$q" "$POKER_RUN_PLAN"
      act="$act${TICK_ACT:+${act:+; }$TICK_ACT}"; ev="${TICK_WAIT:-$ev}"
    done
    if [ -n "$act" ] || [ -z "$ev" ]; then ev="cover$s"; act="${act:-dispatch a reviewer to read the head (${s# })}"
    else
      case "$ev" in "whole run"*) tick_late proven ;; *) false ;; esac || { say "WAITING $1 on $ev — $2"; return 0; }
    fi ;;
  esac
  case "$ev" in
    proven|"whole run"*) act="see where the follower stands (session-poker.sh regression-run); at a red, the fix owed" ;;
    cover*) ;;
    approval:*) act="put ${ev#approval:}'s approval to the person" ;;
    *) act="move $ev, whose own wait is late" ;;
  esac
  tick_owe NOT-LANDED "$1" "$act" "NOT-LANDED $1 — it waits on $ev and nothing in motion brings it: $act; $2" "$ev"
}

# Each open waiver whose review the orchestrator can still pass by work (lib/owed.sh `owed_review_act`) owes that act,
# whatever else runs: the fixes' registration, the diagnosis, or a reading's own act while no reader is on the head and
# no open task still writes it.
tick_review_acts() {
  local k q a
  [ -n "${SCHED_PLAN:-}" ] && bionic_need owed.sh owed_review_act || return 0
  for k in $(tick_open_asks waive:); do
    q="${k#waive:}"
    a="$(owed_review_act "$q" "$SCHED_PLAN" "$REPO_REAL")" || continue
    case "$a" in *"	") continue ;; "confirming read"*|registering*) tick_late cover || continue ;; esac
    tick_owe STUCK "$q" "${a#*	}" "STUCK $q — its review has not passed and its next act is yours, not the person's: ${a#*	}" "${a%%	*}"
  done
}

# tick_read_held <question> -> TICK_WAIT, the pending review row that carries it and cannot start, with why.
tick_read_held() {
  local id r t
  while IFS=$'\t' read -r id r _; do
    t="${r%%: *}"
    case "$t" in live:head) ;; live:head:*) case "+${t#live:head:}+" in *"+$1+"*) ;; *) continue ;; esac ;; *) continue ;; esac
    TICK_WAIT="$id (${r#*: })"; return 0
  done <<< "${SCHED_WAITING:-}"
}

# Before the plan is approved a step waits once its document is written and no approval stands over it. Written means a
# file of its own at the requirements and the design, and a task at the plan, which the plan's check does not ask for.
# The one reading of the step's checks says what moves it: TICK_FAULT, the first fault they find, or empty when the put
# is taken (a check nobody has asked yet is the put's own to ask).
tick_step_written() {  # <plan> -> 0 when the current step, TICK_STEP, waits on its facts
  local n; n="$(sched_plan_current "$1")"
  TICK_STEP="$n"; TICK_FAULT=""
  case "$n" in
    0) ;;
    1|2) [ "$(plan_step_document "$1" "$n")" != "$1" ] || return 1 ;;
    3) [ -n "$(units_rows "$1" 2>/dev/null)" ] || return 1 ;;
    *) return 0 ;;
  esac
  bionic_need plan-read.sh plan_step_faults && ! plan_step_past "$n" "$1" || return 1
  TICK_FAULT="$(plan_step_faults "$n" "$1" unasked)"
  TICK_FAULT="${TICK_FAULT%%$'\n'*}"
}

# The line names no act the tool would refuse: a review is listed to dispatch only when one can start, a question that
# waits is named with its event, and the whole run is asked for only where the plan runs one. The alert's fact is where
# the run stands (the step, or the head) and the act, so an answer covers that act alone; the line is said before the
# tick takes its digest, which hashes it, so a moved act prints once.
tick_stuck_report() {
  local head st q s why subj="" run="" qs="" wait="" chk=""
  [ "${TICK_DECISION:-}" = QUIET ] && [ "${OPEN_ROSTER:-1}" = 0 ] && [ "${TICK_REST_WHY:-}" = no-ask ] || return 0
  tick_line_entries "$SCHED_PLAN"; [ -z "${TICK_CARRIERS:-}" ] || return 0
  # Before the plan is approved the run waits on the step's facts: nothing is asked of the person, and the act is the
  # put, or first the fault that would refuse it, folded uncut since a fault may name its act last.
  if tick_ask reader_q_approved step3; [ $? = 1 ]; then
    tick_step_written "$SCHED_PLAN" || return 0
    run="put the step's facts to the person"
    [ -z "$TICK_FAULT" ] || run="clear the step's fault: $(clean_whole "$TICK_FAULT")"
    tick_owe STUCK approval:plan "$run" "STUCK — the run waits on the step's facts, and nothing is asked of the person: $run" "step$TICK_STEP:$run"
    return 0
  fi
  bionic_need proof.sh facts_reviews && bionic_need units.sh _units_floor_state && bionic_need run.sh plan_regression || return 0
  _proof_roots_load
  head="$(proof_branch_head "$SCHED_PLAN" "$REPO_REAL" 2>/dev/null)" || return 0
  st="$(_units_floor_state "$SCHED_PLAN")"
  # A follower that runs or can start brings the whole run: that wait is not late.
  case "$st" in covered*) ;; *) [ "$(plan_regression "$SCHED_PLAN")" != no ] && tick_late proven || st=covered ;; esac
  case "$st" in covered*) ;; owed"	"*) subj=regression; run="run the regression (${st#owed	})" ;;
    *) subj=regression; run="run the regression (the whole run)" ;; esac
  while IFS=$'\t' read -r q _ s _ why; do
    case "$s" in uncovered|absent|failing) ;; *) continue ;; esac
    [ "$why" != check ] || { subj="${subj:+$subj }$q"; chk="$chk $q"; continue; }
    tick_review_act "$q" "$SCHED_PLAN" "$s"
    case "$TICK_WAIT$TICK_ACT" in ""|dispatch*) tick_read_held "$q" ;; esac
    # The whole run is asked for above or comes by itself, so a question that waits on it owes nothing more.
    case "$TICK_WAIT" in "whole run"*) continue ;; esac
    subj="${subj:+$subj }$q"
    # A question's own act comes first and a wait last: the wake's one line is cut at its end.
    if [ -n "$TICK_WAIT" ]; then wait="$wait, $q waits on $TICK_WAIT"
    elif [ -n "$TICK_ACT" ]; then run="$q: $TICK_ACT${run:+, $run}"
    else qs="${qs:+$qs }$q"; fi
  done <<< "$(facts_reviews "$SCHED_PLAN" "$head" 2>/dev/null)"
  [ -n "$subj" ] || return 0
  [ -z "$chk" ] || run="${run:+$run, }run the release check for$chk: session-poker.sh release-check"
  [ -z "$qs" ] || run="${run:+$run, }dispatch the reviews ($qs)"
  run="$run$wait"; run="${run#, }"
  tick_owe STUCK "$subj" "only you can move it: $run" "STUCK at ${head:0:8} — no row open, nothing ready, no ask, and the head owes $subj: $run" "${head:0:12}:$run"
}

tick_orphan_report() {
  local out rc id nm
  TICK_ORPHANS=""
  [ "${OPEN_ROSTER:-1}" = 0 ] && [ -n "${SCHED_PLAN:-}" ] && [ "${POKER_RUN_OPEN:-}" != unreadable ] || return 0
  out="$(bionic_need patrol.sh patrol_rows_orphan \
    && tick_plan_memoised patrol_rows_orphan "$SCHED_PLAN" "$(landing_carrier_names "$SCHED_PLAN")")"; rc=$?
  [ "$rc" -ne 0 ] || [ -n "$out" ] || return 0
  ! { bionic_need reader.sh reader_main && reader_main "$SCHED_PLAN" pr >/dev/null 2>&1; } || return 0
  [ "$rc" -eq 0 ] || { TICK_ORPHANS=unread; tick_owe "GONE?" unread ListAgents "GONE? — the rosters cannot be read"; return 0; }
  # A task that did its part and waits is not gone: stopping its agent raises nothing until its wait is late.
  while IFS=$'\t' read -r id nm; do
    id="$(clean "$id")"
    tick_waits "$id" "on no roster, its work done" && continue
    TICK_ORPHANS="${TICK_ORPHANS:+$TICK_ORPHANS }$id"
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

# tick_drainer_out -> rc 0 when a row's check on the bound plan's line lives: a landing is work out.
tick_drainer_out() {
  local rec lk
  [ -n "${SCHED_PLAN:-}" ] && bionic_need line.sh _line_held_live || return 1
  rec="$(_wt_proofs_path "$REPO_REAL" "$SCHED_PLAN" 2>/dev/null)" && [ -n "$rec" ] || return 1
  for lk in "${rec%/*}"/check-*.lock; do _line_held_live "$lk" && return 0; done
  return 1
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

# tick_watch_facts <file> -> the person's unsent asks sent; `watch-facts/v1|rest=yes` (ON-YOU, the asks due resent) or
# `|rest=no|why=<fact>`, with `|plan=unreadable`, `|pr=open`, `|still=yes` (no clock can move it), `|room=waits` (a
# ready writer row waits for a place: a finished agent is an act, not news), `|ended=holds` (an ended agent's work holds
# the due run: BUSY is an act, not news), then `root=`, `plan=` and, after its
# own room append, `own=<bytes> <log>` lines, for the watcher's pass.
tick_watch_facts() {  # <file>
  local f="${1:-}" line more="" still="" l
  [ -n "$f" ] && [ ! -L "$f" ] || return 0
  # An agent may have started since the tick read who is at work, so a writer's offer is asked again on a fresh read, as
  # its start asks it; one refused leaves the list, and the next pass asks anew.
  _FILL_HOLDS_PLAN=""
  [ -z "${SCHED_FILL:-}" ] || [ "$SCHED_GAP" = 0 ] || [ "$SCHED_READY_W" = 0 ] \
    || fill_start_free "$SCHED_PLAN" "${SCHED_OFFERED##* }" "$ROSTER_FILE" "$SESSION_ID" "${TICK_TR:-}" \
    || { l="$(/usr/bin/grep -v ^FILL "$BIONIC_WATCH_OWED")"; printf '%s\n' "$l" >| "$BIONIC_WATCH_OWED"; }
  ! declare -F owed_send >/dev/null 2>&1 || OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_send
  if [ "${TICK_DECIDED:-}" = ON-YOU ]; then line="watch-facts/v1|rest=yes"
    ! declare -F owed_resend >/dev/null 2>&1 || OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_resend "${SG_ASKS:-}"
    declare -F notify_declared >/dev/null 2>&1 && ! notify_declared && still=1
  else line="watch-facts/v1|rest=no|why=${TICK_REST_WHY:-unknown}"
    case "${TICK_REST_WHY:-}" in pull-request|no-ask|ask-on-event) still=1 ;; esac
  fi
  [ "${POKER_RUN_OPEN:-}" != unreadable ] || line="${line}|plan=unreadable"
  tick_pr_watched && line="${line}|pr=open" && more=1
  [ -z "$still" ] || line="${line}|still=yes"
  [ -z "${TICK_ROOM_WAITS:-}" ] || line="${line}|room=waits"
  [ -z "${FOLLOW_ENDED:-}" ] || line="${line}|ended=holds"
  [ -z "$more$still" ] || more="root=${REPO_REAL}"$'\n'"plan=${SCHED_PLAN}"$'\n'
  [ -z "${TICK_ROOM_OWN:-}" ] || more="${more}own=${TICK_ROOM_OWN}"$'\n'
  printf '%s\n%s' "$line" "$more" > "$f" 2>/dev/null || :
}

  poker_verb_tick() {
    poker_session_engaged "A tick answers for ONE session's roster, so without the key there is nothing to read."

    # The walk, before anything is written: the claim below may create a state directory the walk would choose.
    TICK_ROOT_WALK="$(project_root_candidates "$PWD")"
    TICK_ROOT_TAG="${TICK_ROOT_WALK##*$'\n'}"; case "$TICK_ROOT_TAG" in *$'\t'*) TICK_ROOT_TAG="${TICK_ROOT_TAG#*$'\t'}"; TICK_ROOT_TAG="${TICK_ROOT_TAG%%$'\t'*}" ;; *) TICK_ROOT_TAG="" ;; esac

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
    # The restart to raise, set once the roster is read (`tick_restart`), said first.
    TICK_LIST=""; TICK_RESTART=""; TICK_RESTART_FILES=""; TICK_RESTART_KEY=""; TICK_RESTART_ROOT=""
    tick_emit() {
      local rc=$?
      [ -n "$TICK_BUF" ] || { [ -z "$TICK_RUN_ROOT" ] || tick_run_release "$TICK_RUN_ROOT" "$SESSION_ID" "$$"; exit "$rc"; }
      exec 1>&3 3>&-
      # Said once: the session's own tick records it told; a watcher's pass owes it until then.
      if [ -n "$TICK_RESTART" ]; then
        tick_owe restart "${TICK_RESTART_FILES//,/ }" "$WATCH_RESTART_ACT" "$TICK_RESTART" "$TICK_RESTART_KEY"
        [ -z "$TICK_MARKS" ] || restart_write "$TICK_RESTART_ROOT" "$SESSION_ID" raised 0 "$TICK_RESTART_FILES" "$TICK_RESTART_KEY" \
          || die "WARN — the restart record could not be written; the next tick raises it again."
      fi
      if [ -n "$TICK_LIST" ]; then
        if [ "$rc" -le 1 ] && mv -f "$BIONIC_WATCH_OWED" "$TICK_LIST" 2>/dev/null; then watch_wake_answer "$REPO_REAL" "$SESSION_ID" "$TICK_LIST"
        else rm -f "$BIONIC_WATCH_OWED"; fi
      fi
      [ -z "${TICK_DECIDED:-}" ] || sitrep_tick_line "${SCHED_PLAN:-}"  # THE TICK'S ONE-LINE SITREP, EVERY TICK
      [ -z "${TICK_DECIDED:-}" ] || tick_reach_say
      [ -z "${TICK_DECIDED:-}" ] || tick_standing_lines
      [ -z "${TICK_DECIDED:-}" ] || tick_slow_lines
      [ -z "${BIONIC_WATCH_FACTS:-}" ] || [ -z "${TICK_DECIDED:-}" ] || tick_watch_facts "$BIONIC_WATCH_FACTS" >/dev/null 2>&1
      if [ "$TICK_UNCHANGED" = yes ]; then
        # Nothing changed since this session's last print but a landing or its note, each told once.
        /usr/bin/grep -E '^poker: (LANDED|NOTE) ' "$TICK_BUF" 2>/dev/null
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
      printf 'ready=%s\n' "$(tick_words fill_ready_ids "$SCHED_PLAN")"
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
            $2 == "BREAK" { print $2, $3, $6, $7 }
            $2 == "BUSY" { print $2, $3 }
            $2 == "NOT-LANDED" { print }
            # A stall or a failed review keeps its subject while its next act moves, so the whole line is hashed.
            $2 == "STUCK" { print }
            $2 == "UNMET" { print $2, $3, $9 }
            $2 == "WAITING" { print $2, $3, $7 }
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
      return 0
    }

    # The ranked band, shared by both arms that decide.
    tick_band() { tick_plan_memoised _tick_band; }
    _tick_band() {  # -> TICK_DECISION, the band left standing once tick_conclude has run
      tick_orphan_report
      tick_review_acts
      TICK_DECISION=QUIET
      [ -n "$SD_ORDER_NAMES" ] && TICK_DECISION=STANDDOWN
      [ -n "${SCHED_FILL:-}" ] && TICK_DECISION=FILL
      [ -n "$NOTIFY_ROWS" ] && TICK_DECISION=NOTIFY
      # ON-YOU: a QUIET only the person can end.
      if [ "$TICK_DECISION" = QUIET ] && [ -z "$TICK_GATE_NEW" ] && tick_waits_only_on_person; then
        TICK_DECISION=ON-YOU; tick_on_you_ask
      fi
      # A session with no roster has dispatched nothing yet: it is told of no stall, and pays for reading none.
      [ ! -e "$ROSTER_FILE" ] || tick_stuck_report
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
    tick_on_you_say() { say "ON-YOU — the run waits only on you: ${TICK_ONYOU}"; }
    # tick_reach_say -> owed_unheard's line; an ask waits where this tick prints ON-YOU or a new gate request.
    tick_reach_say() {
      local u w=no
      case "$TICK_UNCHANGED:$TICK_DECIDED:$TICK_GATE_NEW" in no:ON-YOU:*|*:?*:?*) w=yes ;; esac
      ! declare -F owed_unheard >/dev/null 2>&1 || ! u="$(owed_unheard "${SG_ASKS:-}" "$w")" || say "$u"
    }
    # The FILL sentence, naming too the ready rows the width parked, which the stop wall asks for once a FILL row waits.
    tick_fill_sentence() {
      say "FILL — ${SCHED_FILL} named for dispatch; the decision line carries them${SCHED_BEHIND:+ · behind the gap: ${SCHED_BEHIND} — a FILL row made to wait frees its slot for them; dispatch them, or make each wait, in the same turn}."
    }

    # The stop orders, written before the slot count so the owner reads them; a name it reads ordered gets none.
    SD_ORDER_NAMES=""
    tick_write_orders() {
      local n out
      [ -n "$SD_ORDER_NAMES" ] || return 0
      for n in $SD_ORDER_NAMES; do
        [ "$(tick_holder_state "$n")" != ordered ] || continue
        if [ -f "$ORDERS" ]; then
          out=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                 CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                 bash "$ORDERS" order "$n" --by patrol 2>&1 ) \
            || tick_owe STANDDOWN "$n" "met: TaskStop it, or answer it to keep it up" "STANDDOWN ${n} — the order could NOT be written, so the stop gate will still ask: $(clean "$(printf '%s' "$out" | head -1)")"
        else
          tick_owe STANDDOWN "$n" "met: TaskStop it, or answer it to keep it up" "STANDDOWN ${n} — sibling hooks/stop-orders.sh not found, so no order was written; order it yourself before stopping."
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
    # The list is built apart and moved in whole as the tick ends, so none reads half of it; a refused tick's is dropped
    # and the last one stands.
    if [ -n "$TICK_MARKS" ] && [ -n "$TICK_BUF" ] && [ -z "${BIONIC_WATCH_OWED:-}" ]; then
      TICK_LIST="$(watch_owed_list "$REPO_REAL" "$SESSION_ID")" && [ ! -L "$TICK_LIST" ] \
        && bionic_new "$TICK_LIST" && BIONIC_WATCH_OWED="$BIONIC_NEW" || TICK_LIST=""
    fi
    TICK_ACKS="$REPO_REAL/.bionic/tmp/sweeper-${SESSION_ID}.state"; TICK_ORDERS="$REPO_REAL/.bionic/tmp/stop-orders-${SESSION_ID}.state"
    LT_TOLD="$REPO_REAL/.bionic/tmp/line-told-${SESSION_ID}.state"

    # The line's `standing` and `stalled` events, each told once as a note, then kept in the told file.
    resolve_run "$REPO_REAL" "$SESSION_ID"

    # What a turn end kept for this tick, told once.
    [ -z "$TICK_MARKS" ] || while IFS= read -r TN_LINE; do [ -z "$TN_LINE" ] || say "NOTE $(clean_whole "$TN_LINE")"; done < <(watch_notes "$REPO_REAL" "$SESSION_ID")

    # `poker: RUNNING <name> run=<id> pid=<pid> elapsed=<s>s progress: <line>` per live run, hashed.
    TICK_RUNS_LINES=""; TICK_RUNS_KEY=""
    if [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ]; then
      for TR_NAME in $(awk -F'|' "$_LINE_FIELDS_AWK"'/[|]run_log=/ && (n = line_kv("name")) != "" { print n }' "$ROSTER_FILE" | LC_ALL=C sort -u); do
        TR_ROW="$(run_row_of "$ROSTER_FILE" "$TR_NAME")"
        run_load_row "$TR_ROW" "$ROSTER_FILE" || continue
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
    [ -z "$LT_REC" ] || { bionic_need line.sh line_held && bionic_need reader.sh reader_kept_read; }
    # One read of the record: standing, stalled and published events and unanswered returns, less those told.
    LT_EVS=""; LT_SEED=""; LT_STOPEN=""; LT_QW=""; TICK_STANDING_NAMED=""; TICK_RETURNS=""; LT_TF="$LT_TOLD"; [ ! -L "$LT_TOLD" ] || LT_TF=""
    if [ -n "$LT_REC" ] && declare -F reader_kept_read >/dev/null 2>&1 && line_held "$LT_REC"; then
      LT_EVS="$(tick_untold "$LT_TF")"
      # A session's first read of the line tells no landing that stood before it.
      [ -e "$LT_TOLD" ] || { LT_SEED=1; tick_told; }
    fi
    if [ -n "$LT_EVS" ] && [ -n "$LT_TF" ] && tmp_dir_ok "${LT_TOLD%/*}" && declare -F line_field >/dev/null 2>&1; then
      LT_STOPEN="$(line_standing_open "$LT_REC" 2>/dev/null)"
      lt_f() { line_field "$LT_EV" "$1"; }   # <key> -> its value in the event
      while IFS= read -r LT_EV; do
        line_field_v LT_E "$LT_EV" ev || continue
        case "$LT_E" in
          standing) LT_H="$(lt_f head)"
            case $'\n'"$LT_STOPEN" in *$'\n'"$(lt_f suite)"$'\t'"$LT_H"$'\t'*)
              TICK_STANDING_NAMED="$TICK_STANDING_NAMED|$(lt_f suite)@$LT_H|"
              note "$(line_open_said standing "$(lt_f suite)" "$LT_H"); log $(lt_f log)" ;; esac ;;
          stalled) note "stalled $(lt_f row) — two runs ended with no verdict and no third starts; logs $(lt_f logs)" ;;
          returned) TICK_RETURNS="$TICK_RETURNS$LT_EV"$'\n'; continue ;;
          check) say "WAITING $(lt_f row) — on the publish, held by request $(lt_f req); it goes on when that ends" ;;
          *) LT_ON=""; [ "$(lt_f suites)" != none ] || [ -n "$(lt_f command)" ] || { [ -n "$LT_QW" ] || LT_QW="$(line_quick_words "$POKER_RUN_PLAN")"; LT_ON=" — $LT_QW"; }
             case "$(lt_f kind)" in queue|record) [ -n "$LT_SEED" ] || tick_owe LANDED "$(lt_f row)" "mark its task completed: TaskUpdate, then TaskList" "LANDED $(lt_f row) $(lt_f commit)${LT_ON}" "$(lt_f commit)" ;; esac
             [ -n "$LT_SEED" ] || [ -z "$(lt_f asked)" ] || say "NOTE $(lt_f row) $(lt_f commit) — a fresh model asked about its change $(lt_f asked)" ;;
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

    TOTAL=0; OPEN=0; NOTIFY_ROWS=""; NOTIFY_DETAIL=""; TICK_NOTIFY_ARMS=""; TICK_LATE=""
    STANDDOWN_NAMES=""
    TICK_ACKED_NAMES="|"
    OPEN_NAMES=""
    # Every row not acked, the stop wall's predicate. `OPEN` drops a met row whose agent has ended (lib/fill.sh
    # `fill_open_agents`), kept in TICK_LEFT: it does no work, and may hold a due whole run until its work is registered.
    TICK_LEFT=""
    TICK_AT="$(fill_open_agents "$ROSTER_FILE" "$REPO_REAL/.bionic/tmp/sweeper-$SESSION_ID.state" "$SESSION_ID")"
    TICK_UNACKED_NAMES=""
    # Unacked UNMET, STILL-LIVE or AMBIGUOUS rows a fresh panel may show gone; the report never acks.
    GONE_CANDIDATE_NAMES=""
    # `name|state|detail` per candidate, as `stopped` refuses.
    GONE_CANDIDATE_INFO=""
    while IFS= read -r LINE; do
      case "$LINE" in "landing-verdict/v1|"*) : ;; *) continue ;; esac
      TOTAL=$((TOTAL + 1))
      RNAME="$(line_field "$LINE" name)"
      RSTATE="$(line_field "$LINE" state)"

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
          case $'\n'"$TICK_AT"$'\n' in
            *$'\n'"$RNAME"$'\t'$'\n'*) OPEN=$((OPEN + 1)) ;;
            *$'\n'"$RNAME"$'\t'*) TICK_LEFT="${TICK_LEFT}${TICK_LEFT:+, }$(clean "$RNAME")" ;;
          esac
          continue ;;
        *)          OPEN=$((OPEN + 1))        # STILL-LIVE, UNMET, AMBIGUOUS — open
                    OPEN_NAMES="${OPEN_NAMES}${RNAME}
"
                    # A GONE candidate: unacked and not MET/WAIVED.
                    GONE_CANDIDATE_NAMES="${GONE_CANDIDATE_NAMES}${GONE_CANDIDATE_NAMES:+ }$(clean "$RNAME")"
                    GONE_CANDIDATE_INFO="${GONE_CANDIDATE_INFO}$(clean "$RNAME")|${RSTATE}|$(clean "$(line_field "$LINE" detail)")
"
                    ;;
      esac
      # An agent whose turn ended is not past its time: it stopped.
      tick_turn_ended "$RNAME" && continue

      # Duration is an advisory second read, of the last roster-state/v1 line: a swept marker names the row too.
      ROW_LINE="$(agent_row "$RNAME")"
      [ -n "$ROW_LINE" ] || continue

      DUR_RAW="$(line_field "$ROW_LINE" duration)"
      LAUNCHED_RAW="$(line_field "$ROW_LINE" launched_at)"
      DUR_S="$(parse_seconds "$DUR_RAW")" || DUR_S=""
      LE="$(iso_epoch "$LAUNCHED_RAW")"
      if [ -n "$DUR_S" ] && [ -n "$LE" ]; then
        AGE=$(( $(now_epoch) - LE ))
        if [ "$AGE" -gt "$DUR_S" ]; then
          NOTIFY_ROWS="${NOTIFY_ROWS}${NOTIFY_ROWS:+,}$(clean "$RNAME")"
          ROW_WORK="$(line_field "$LINE" detail)"
          [ "$RSTATE" = STILL-LIVE ] || ! row_at_work "$ROW_LINE" || RSTATE=STILL-LIVE
          ROW_SAID="$(clean "$RNAME"): $ROW_WORK (elapsed ${AGE}s past declared duration \"$DUR_RAW\" (${DUR_S}s))"
          NOTIFY_DETAIL="${NOTIFY_DETAIL}${NOTIFY_DETAIL:+; }$ROW_SAID"
          TICK_NOTIFY_ARMS="${TICK_NOTIFY_ARMS} $(clean "$RNAME"):overdue"
          TICK_LATE="${TICK_LATE}${RSTATE}"$'\t'"$(clean "$RNAME")"$'\t'"$ROW_SAID"$'\n'
        fi
      fi

    done <<EOF
$VERDICT_OUT
EOF
    tick_unmet_ends
    tick_returns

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
      say "gate act — ${TICK_GATE_FIELD%%:*} reserved request(s) bionic denied, each a GATE line below, asked of the person by this tick: do not perform it."
      while IFS="$(printf '\t')" read -r k st a c h; do
        [ -n "$k" ] || continue
        tick_owe GATE "$c" "put it to the person as a gate act; never perform it" "GATE ${a} — ${c}: ${h}" "$k"
        if declare -F owed_open >/dev/null 2>&1; then
          OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open --answers - "gate:$k" "gate act: ${c}" "poker: GATE ${a} — ${c}: ${h}" >/dev/null 2>&1
        fi
      done <<EOF
$TICK_GATE_NEW
EOF
      if declare -F owed_send >/dev/null 2>&1; then
        OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_send gate: >/dev/null 2>&1
      fi
      return 0
    }

    # ---------- the landing of a record row: its writer ended with its contract met
    # A row with no tree whose roster row reads MET while the plan row is `active` is landed by the tick
    # (`record_row_land`, in a subshell); a failed check is said on every tick. A row with a tree lands by `ready`.
    if poker_run_open "$REPO_REAL" "$SESSION_ID"; then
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
                OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_open --answers - "ruling:$BS_RID" "ruling unread: $BS_ID" "poker: $BS_LINE" >/dev/null 2>&1
              done
            fi
            continue
          fi
          if tick_row_land "$BS_ID" "$BS_AGENT"; then
            tick_landed "$BS_ID" "$(clean "$BS_AGENT") ended (MET); the tick landed its row: $BS_OUT"
          else
            tick_waits "$BS_ID" "$(clean "$BS_AGENT") ended (MET): $(clean "$BS_WHY")" \
              || tick_owe NOT-LANDED "$BS_ID" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED $BS_ID — $(clean "$BS_AGENT") ended (MET), and its landing waits: $(clean "$BS_WHY")" "$BS_WHY"
          fi
        done <<BACKSTOP_ROWS
$(units_rows "$POKER_RUN_PLAN" 2>/dev/null | awk -F'\t' -v met="$TICK_MET" '$10 == "active" && $5 != "" && index(met, " " $5 " ") { printf "%s\t%s\t%s\t%s\n", $1, $5, ($9 == "" ? "-" : $9), ($11 == "" ? "-" : $11) }')
BACKSTOP_ROWS
        if declare -F owed_send >/dev/null 2>&1; then
          OWED_ROOT="$REPO_REAL" OWED_SID="$SESSION_ID" owed_send ruling: >/dev/null 2>&1
        fi
      fi
      # A record row nobody launches lands the same way once ready and its record stands; a reason is said on every tick.
      TICK_OWN="$(units_orchestrator_rows "$POKER_RUN_PLAN")"
      TICK_OWN_STANDS=""; TICK_DOCS="$(docs_root "$REPO_REAL" 2>/dev/null)"
      while IFS=$'\t' read -r BS_ID BS_KIND BS_FILES; do
        [ -n "$BS_ID" ] && units_record_stands "$POKER_RUN_PLAN" "$BS_ID" "$BS_FILES" "$REPO_REAL" "$TICK_DOCS" && TICK_OWN_STANDS="${TICK_OWN_STANDS}${BS_ID}"$'\t'"${BS_KIND}"$'\n'
      done <<< "$TICK_OWN"
      if [ -n "$TICK_OWN_STANDS" ]; then
        # The facts are judged first: an integrate row waits on that judgment.
        sched_budget_read "$REPO_REAL" "$SESSION_ID"; fill_merge_hold_keep "${SCHED_PLAN:-}"
        TICK_OWN_READY=" $(tick_words fill_ready_ids "$POKER_RUN_PLAN") "
        while IFS=$'\t' read -r BS_ID BS_KIND; do
          [ -n "$BS_ID" ] || continue
          case "$TICK_OWN_READY" in *" $BS_ID "*) : ;; *) continue ;; esac
          if tick_row_land "$BS_ID"; then
            tick_landed "$BS_ID" "the orchestrator's $BS_KIND row; the tick landed it: $BS_OUT"
          else
            case "$BS_WHY" in *"lands through ready"*) continue ;; esac
            tick_waits "$BS_ID" "the orchestrator's $BS_KIND row: $(clean "$BS_WHY")" \
              || tick_owe NOT-LANDED "$BS_ID" "its landing waits: read the refusal the tick prints and repair it" "NOT-LANDED $BS_ID — the orchestrator's $BS_KIND row waits: $(clean "$BS_WHY")" "$BS_WHY"
          fi
        done <<< "$TICK_OWN_STANDS"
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
      # Every other open ask the run's log already settles closes here, by the event that settled it.
      ! declare -F owed_settle >/dev/null 2>&1 || owed_settle "$POKER_RUN_PLAN" "$REPO_REAL"
    fi

    # ---------- the live set trims `open=` and the fill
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

        # ---------- the duplicate-session tell
        # A live agent no roster of the project carries, by `name=` or `agent_id=`, is named and nothing more. It
        # reads the cache slot the priming line filled.
        TICK_DUP_SET="$_LA_CACHE_OUT"
        if [ -n "$TICK_DUP_SET" ]; then
          while IFS='|' read -r TICK_DUP_NAME TICK_DUP_TYPE TICK_DUP_STATUS; do
            [ -n "$TICK_DUP_NAME" ] || continue
            # An idle agent holds no slot (the reading `live_row_open` makes), so it is no second session's start.
            [ "$TICK_DUP_STATUS" != "$_LA_ROW_CLOSED_STATUS" ] || continue
            TICK_DUP_FOUND=0
            for TICK_DUP_RF in "$REPO_REAL/.bionic/tmp"/roster-*.state; do
              [ -f "$TICK_DUP_RF" ] || continue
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

    tick_restart "$REPO_REAL" "${POKER_RUN_PLAN:-}" "$OPEN"

    # ---------- the duplicate-start tell
    # hooks/execution-recorder.sh's `status=duplicate-start` rows, one line each, from the roster alone, until an
    # ack or a swept marker closes the name.
    DUP_START_NAMES="|"
    if [ -f "$ROSTER_FILE" ] && [ ! -L "$ROSTER_FILE" ]; then
      DUP_START_ROWS="$(grep -F "|status=duplicate-start|" "$ROSTER_FILE" 2>/dev/null)"
      if [ -n "$DUP_START_ROWS" ]; then
        while IFS= read -r DS_LINE; do
          case "$DS_LINE" in "roster-state/v1|"*) : ;; *) continue ;; esac
          DS_NAME="$(clean "$(line_field "$DS_LINE" name)")"
          [ -n "$DS_NAME" ] || continue
          case "$TICK_ACKED_NAMES" in *"|${DS_NAME}|"*) continue ;; esac
          case "$(grep -F "$SWEPT_SCHEMA|" "$ROSTER_FILE" 2>/dev/null)" in *"|name=${DS_NAME}|"*) continue ;; esac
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

    # ---------- the stand-down: the tick names it, and writes the order
    # MET, on a fresh panel and landed (a read-only role: its record is its work): ordered (`stop-orders.sh order <name>
    # --by patrol`). A writer whose work is on the line is kept, its slot with it, so a return reaches the writer that
    # knows the change. MET and stopped or gone by the slot owner, or a gone duplicate start: acked. The tick stops
    # nothing. A stand-down's facts are its hold fingerprint.
    SD_KEPT="|"; SD_PANELLED=""; SD_CLOSED="|"
    SD_LINE=$'\n'"$(landing_carrier_names "${POKER_RUN_PLAN:-}")"$'\n'
    for SD_NAME in $STANDDOWN_NAMES; do
      case "$SD_LINE" in *$'\n'"$SD_NAME"$'\n'*) SD_KEPT="${SD_KEPT}${SD_NAME}|"; continue ;; esac
      SD_PANELLED="${SD_PANELLED} ${SD_NAME}"
    done
    if [ -n "$STANDDOWN_NAMES" ] || [ -n "$DUP_START_NAMES" ] || [ -n "$GONE_CANDIDATE_NAMES" ]; then
      # The parse primed above, or the tick's one parse.
      [ -n "$TICK_TR" ] || TICK_TR="$(session_transcript "$SESSION_ID")" || TICK_TR=""
      SD_PANEL=""; SD_PANEL_KNOWN=0; SD_STOPS=""; SD_ROWS=""
      if [ -n "$TICK_TR" ]; then
        SD_LRC=0
        live_agents "$TICK_TR" >/dev/null 2>&1 || SD_LRC=$?
        SD_STOPS="$(live_stops "$TICK_TR")"
        case "$SD_LRC" in
          0)
            SD_PANEL_KNOWN=1; SD_ROWS="$_LA_CACHE_OUT"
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
      TICK_HOLDERS="$(roster_slot_holders "$ROSTER_FILE" "$TICK_ACKS" "$SESSION_ID" "$TICK_ORDERS" "$SD_STOPS" "$SD_ROWS")"

      # One ack per name per tick; a stopped name is acked on any panel.
      for SD_NAME in $STANDDOWN_NAMES; do
        SD_ST="$(tick_holder_state "$SD_NAME")"
        [ "$SD_ST" = stopped ] || [ "$SD_PANEL_KNOWN" -eq 1 ] || continue
        [ -n "$SD_ST" ] || case "$SD_PANEL" in *"|${SD_NAME}|"*) ;; *) SD_ST=gone ;; esac
        case "$SD_ST" in
          stopped|gone)
            case "$SD_CLOSED" in *"|${SD_NAME}|"*) continue ;; esac
            [ "$SD_ST" = stopped ] || ! tick_panel_unseen "$SD_NAME" || continue
            SD_CLOSED="${SD_CLOSED}${SD_NAME}|"; SD_PANELLED=" ${SD_PANELLED} "; SD_PANELLED="${SD_PANELLED/ ${SD_NAME} / }"
            case "$TICK_ACKED_NAMES" in *"|${SD_NAME}|"*) continue ;; esac
            SD_REASON=moot-and-gone
            SD_ROW="$(agent_row "$SD_NAME")"
            [ -n "$(line_field "$SD_ROW" deliverable)" ] && SD_REASON=landed
            SD_OUT=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                      CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                      bash "$SWEEPER" ack "$SD_NAME" --by patrol --reason "$SD_REASON" 2>&1 ) \
              || tick_owe NOTIFY "$SD_NAME" "needs a look: ListAgents and message the agent" "NOTIFY ${SD_NAME} — contract MET, the agent is gone, and the row could NOT be closed: $(clean "$(printf '%s' "$SD_OUT" | head -1)")"
            ;;
          *)
            case "$SD_KEPT" in *"|${SD_NAME}|"*) continue ;; esac
            SD_ROW="$(agent_row "$SD_NAME")"
            if ! role_is_readonly "$(line_field "$SD_ROW" subagent_type)" \
              && ! roster_landed "$ROSTER_FILE" "$SD_NAME" >/dev/null 2>&1; then
              continue
            fi
            tick_owe STANDDOWN "$SD_NAME" "met: TaskStop it, or answer it to keep it up" "STANDDOWN ${SD_NAME} — contract MET and the agent is still on the panel; TaskStop it (the order is written), or keep it up with: bash ${POKER_WORD} answer STANDDOWN ${SD_NAME} --why ${HOLD_REASON_SLOT}" \
              "$(hold_fingerprint "$SD_ROW" "$REPO_REAL" "$TICK_TR")"
            [ -n "$TICK_ANSWERED" ] || SD_ORDER_NAMES="${SD_ORDER_NAMES}${SD_ORDER_NAMES:+ }${SD_NAME}"
            ;;
        esac
      done

      if [ "$SD_PANEL_KNOWN" -eq 1 ]; then
        SD_DUPS="${DUP_START_NAMES}"
        SD_DUPS="${SD_DUPS//|/ }"
        for SD_NAME in $SD_DUPS; do
          case "$SD_PANEL" in *"|${SD_NAME}|"*) continue ;; esac
          case "$SD_CLOSED" in *"|${SD_NAME}|"*) continue ;; esac
          ! tick_panel_unseen "$SD_NAME" || continue
          SD_CLOSED="${SD_CLOSED}${SD_NAME}|"
          SD_OUT=$( cd "$REPO_REAL" 2>/dev/null || exit 9
                    CLAUDE_CODE_SESSION_ID="$SESSION_ID" \
                    bash "$SWEEPER" ack "$SD_NAME" --by patrol --reason moot-and-gone 2>&1 ) \
            || tick_owe NOTIFY "$SD_NAME" "needs a look: ListAgents and message the agent" "NOTIFY ${SD_NAME} — a duplicate start whose agent is gone could NOT be closed: $(clean "$(printf '%s' "$SD_OUT" | head -1)")"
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
        SD_DEFERRED="$(poker_union ' ' "$SD_PANELLED" "${DUP_START_NAMES//|/ }" "$GONE_CANDIDATE_NAMES")"
        SD_WHY=absent
        [ -n "$TICK_TR" ] && [ "${SD_LRC:-4}" -eq 3 ] && SD_WHY=stale
        [ -z "$SD_DEFERRED" ] || note "stand-down deferred for ${SD_DEFERRED} — the panel reading is ${SD_WHY}; ListAgents and the next tick decides"
      fi
    fi
    tick_write_orders

    # A run outlives its agent, and a tick ends none: each left by an agent stopped, or closed, is named to be ended.
    TICK_ENDED_NAMES="$TICK_ACKED_NAMES$SD_CLOSED"; TICK_ENDED_NAMES=${TICK_ENDED_NAMES//|/$'\n'}
    while IFS=$'\t' read -r SD_NAME SD_ST _; do
      [ "$SD_ST" != stopped ] || TICK_ENDED_NAMES="$TICK_ENDED_NAMES$SD_NAME"$'\n'
    done <<< "${TICK_HOLDERS:-}"
    agent_runs "$TICK_ENDED_NAMES"
    while IFS=$'\t' read -r TL_KEY SD_NAME; do
      TL_ID="${TL_KEY%% *}" TL_KEY="${TL_KEY#* }"
      [ -z "$TL_ID" ] || tick_owe NOTIFY "$SD_NAME" "end the run it left with session-poker.sh stop-run" "NOTIFY $SD_NAME — stopped or closed, and its run $TL_KEY goes on; end it: bash ${POKER_WORD} stop-run $TL_ID --why 'its agent stopped'" "$TL_ID"
    done <<< "$AGENT_RUNS"

    # The fill's occupancy: the writers that hold a slot, as the owner counts them after this tick's acks and orders.
    TICK_OCC_NAMES="$(roster_slot_writers "$ROSTER_FILE" "$TICK_ACKS" "$SESSION_ID" "$TICK_ORDERS" "${SD_STOPS:-}")"
    TICK_OCCUPIED="$(printf '%s' "$TICK_OCC_NAMES" | /usr/bin/grep -c .)"
    case "$TICK_OCCUPIED" in ''|*[!0-9]*) TICK_OCCUPIED=0 ;; esac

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
    # This tick's acks and orders are written, so its rosters, and the hold they make, are read once for every fill below.
    [ -z "${SCHED_PLAN:-}" ] || { fill_plan_holds "$SCHED_PLAN" keep; _fill_held "$SCHED_PLAN"; }
    tick_started

    tick_plan_report

    # The untrimmed ready set: "nothing ready" is said only when it is empty.
    SCHED_READY_ALL=""; SCHED_IDLE_AT=""; SCHED_IDLE_SLOTS=""
    if [ -n "${SCHED_PLAN:-}" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
      SCHED_READY_ALL="$(tick_words fill_ready_ids "$SCHED_PLAN")"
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
      say "no FILL — plan at current: ${SCHED_CURRENT:-$(_sched_plan_current_field "$SCHED_PLAN")}, Step-3 approval pending: the run's log holds no approval of the plan; on the user's word, session-poker.sh approve plan"
    elif [ -n "$SCHED_PLAN" ] && [ "$SCHED_STEP" -lt 4 ]; then
      say "no FILL — plan at current: ${SCHED_CURRENT:-$SCHED_STEP}; a row is ready only from Step 4, and the plan's approval alone readies none"
    elif [ -n "$SCHED_PLAN" ] && SCHED_ORDER="$(fill_order_open "$SCHED_PLAN")"; then
      say "no FILL — an order of the user stands: $(clean_whole "$SCHED_ORDER"); order lift, on their word, ends it"
      tick_wait_report
    elif [ -n "$SCHED_PLAN" ] && bionic_need follow.sh follow_hold && follow_hold "$SCHED_PLAN"; then
      say "no FILL — $(clean_whole "$(follow_hold_said "$SCHED_PLAN")"); no new task starts until it has a result"
      tick_wait_report
    elif [ -z "$SCHED_PLAN" ]; then
      note "no FILL — this session's run has no plan to read a budget or a task table from; write its plan under the docs root's plans/ and bind it: session-poker.sh bind <plan>."
    else
      # No cap is not a fault: the width is the gate's.
      SCHED_CAP="$(fill_cap "$SCHED_PLAN")"
      # The batch's places, read here so each `$( )` below has them.
      fill_places "$SCHED_PLAN"
      # The writer rows are offered one gate ask at a time, up to the first no or the cap.
      SCHED_READY_W="$(fill_ready_tagged "$SCHED_PLAN" 2>/dev/null | awk -F'\t' '$2 == "w" { n++ } END { print n + 0 }')"
      SCHED_WIDTH="$(fill_gate_width "$TICK_OCCUPIED" "$SCHED_OWED" "$SCHED_READY_W" "$SCHED_CAP")"
      case "$SCHED_WIDTH" in ''|*[!0-9]*) SCHED_WIDTH="$TICK_OCCUPIED" ;; esac
      SCHED_GAP=$(( SCHED_WIDTH - TICK_OCCUPIED ))
      [ "$SCHED_GAP" -lt 0 ] && SCHED_GAP=0
      # Width may idle: room, every ready writer offered, the cap not reached; SPLIT is then asked.
      if [ "${SCHED_GATE_ROOM:-}" = yes ] && [ "$SCHED_GAP" -ge "$SCHED_READY_W" ] \
         && { [ -z "$SCHED_CAP" ] || [ "$SCHED_WIDTH" -lt "$SCHED_CAP" ]; }; then
        SCHED_IDLE_AT="$SCHED_WIDTH"
        [ -z "$SCHED_CAP" ] || SCHED_IDLE_SLOTS=$(( SCHED_CAP - SCHED_WIDTH ))
      fi
      # Read-only rows take no writer slot, so a closed gap still offers them.
      SCHED_RO_READY=""
      [ "$SCHED_GAP" -eq 0 ] && SCHED_RO_READY="$(fill_ready_set "$SCHED_PLAN" "$SCHED_WIDTH" "$TICK_OCCUPIED")"
      if [ "$SCHED_GAP" -eq 0 ] && [ -z "$SCHED_RO_READY" ] && { [ "$SCHED_READY_W" -gt 0 ] || [ "${FOLLOW_FREE:-}" = 0 ]; }; then
        SCHED_READY=""; TICK_ROOM_WAITS=1
        if [ "${FOLLOW_FREE:-}" = 0 ]; then
          say "no FILL — $(clean_whole "$(follow_places_said)")."
        elif [ -n "$SCHED_CAP" ] && [ $((TICK_OCCUPIED + FILL_STARTED_N)) -ge "$SCHED_CAP" ]; then
          say "no FILL — the cap writers=${SCHED_CAP} is reached by ${TICK_OCCUPIED} unacked roster row(s) and ${FILL_STARTED_N} started task(s); ${SCHED_READY_W} writer row(s) wait."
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
    fi
    tick_check_revive
    tick_follow
    tick_breaks

    }
    tick_plan_memoised tick_schedule
    }

    # No roster is not an empty one: usually the wrong root, and DISARM is terminal.
    if [ "$TOTAL" -eq 0 ] && [ ! -e "$ROSTER_FILE" ]; then
      # Under the root the walk chose, an engaged session with nothing dispatched is QUIET; elsewhere, refused.
      if [ "$TICK_ROOT_TAG" = "chosen" ]; then
        tick_scheduler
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
      die "The root came from this walk over the ancestors of $PWD (path, then verdict):"
      printf '%s\n' "$TICK_ROOT_WALK" | while IFS= read -r ROOT_CAND; do
        die "  $ROOT_CAND"
      done
      exit 2
    fi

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
    tick_band

    if [ "$TICK_DECISION" = NOTIFY ]; then
      tick_gate_report
      # A silent agent wakes: its time alone names a hang.
      while IFS=$'\t' read -r st n said; do
        case "$st" in
          '') ;;
          STILL-LIVE) tick_owe OVERDUE "$n" "at work: leave it" "OVERDUE — at work past declared duration: $said" ;;
          *) tick_owe NOTIFY "$n" "past its duration: ListAgents and message the agent" "NOTIFY — past declared duration: $said" ;;
        esac
      done <<< "$TICK_LATE"
      tick_decision_line NOTIFY "$TOTAL" "$OPEN" "$NOTIFY_ROWS" \
        "$(clean "$NOTIFY_DETAIL")" \
        "$SCHED_FILL" "$LEASE_TREES" "$TICK_GATE_FIELD"
      # The notice is an ordinary answer (lib/refuse.sh, the list): exit 0, read from the decision line.
      exit "$(refuse_ordinary_exit tick 1)"
    fi

    # The QUIET line names the run state on an empty roster, keyed on the roster's count.
    if [ "$TICK_DECISION" = FILL ]; then
      tick_fill_sentence
    elif [ "$TICK_DECISION" = STANDDOWN ]; then
      say "STANDDOWN — ${SD_ORDER_NAMES} met, its work done; TaskStop each, or hold it."
    elif [ "$TICK_DECISION" = ON-YOU ]; then
      tick_on_you_say
    elif [ "$OPEN_ROSTER" -eq 0 ]; then
      TICK_LEFT_SAID="no open row"; [ -z "$TICK_LEFT" ] || TICK_LEFT_SAID="$TICK_LEFT ended with its work not registered, and no agent is at work"
      say "QUIET — $TICK_LEFT_SAID on this roster, but the run is not delivered (${RUN_STATE_WHY}); the watch goes on."
    else
      say "QUIET — $OPEN_ROSTER open row(s) on this roster, none past their declared duration."
      # WAITING only when nothing is ready; a ready row not offered has its WAIT line.
      case "${SCHED_READY_ALL:-}" in
        *[!\ ]*) : ;;
        *) say "WAITING — ${OPEN_ROSTER} running, nothing ready" ;;
      esac
    fi
    tick_decision_line "$TICK_DECISION" "$TOTAL" "$OPEN" "" "" "$SCHED_FILL" "$LEASE_TREES"
    exit 0
  }

  # --- the watcher's pass
  #
  # One pass of the tick with no model, exiting with lib/patrol.sh's codes: owed prints each act of the owed list
  # (`watch_owed_acts`), which the tick, then the pass, put each on, and the list becomes the session's; a refused tick is
  # a refused pass, a run resting on the person rests, and while the run's pull request is open the merge is looked for
  # (`watch_merge_look`). BIONIC_WATCH_LOOK, when the watcher names it, holds the look kept.
  poker_verb_watch_pass() {
    local out facts rc acts="" rest=no pr=no pr_root="" pr_plan="" look="" root stamp="" tok="" fl="" k v own="" mf="" kl=""
    local news="$WATCH_NEWS"
    [ -n "${BIONIC_WATCH_LOOK:-}" ] && [ -f "$BIONIC_WATCH_LOOK" ] && [ ! -L "$BIONIC_WATCH_LOOK" ] && look="$BIONIC_WATCH_LOOK"
    out="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pass.XXXXXX" 2>/dev/null)" \
      && facts="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pass.XXXXXX" 2>/dev/null)" \
      || poker_unwritten "a scratch file for the owed list in ${TMPDIR:-/tmp} (the pass did not run)" "tick --watch" "$WATCH_RC_REFUSED"
    if watch_pass_kept; then root="$WP_ROOT"
      # No tick runs: the last list stands, less what this pass, or a failed one, puts on it.
      kl="$(watch_owed_list "$root" "${CLAUDE_CODE_SESSION_ID:-}")" && [ ! -L "$kl" ] && [ -s "$kl" ] \
        && /usr/bin/grep -vE "^(${WATCH_PASS_KINDS// /|})"$'\t' "$kl" > "$out" 2>/dev/null
      acts="$(watch_owed_acts "$out")"
      pr="$WL_PR"; rest="$WL_REST"; pr_root="$WL_REPO"; pr_plan="$WL_PLAN"; mf="$WL_MERGE"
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
      case "$fl" in *'|room=waits'*) news="${news//STANDDOWN/}" ;; esac
      case "$fl" in *'|ended=holds'*) news="${news//BUSY/}" ;; esac
      case "$fl" in *'|plan=unreadable'*)
        watch_owe "$out" PLAN unreadable "only the person can restore read access to the bound plan: tell them" ;; esac
      acts="$(watch_owed_acts "$out" "$news")"
      # KEPT ONLY over a tick that owed nothing and named its answer still, whose own writes moved nothing it reads.
      # With the request open, the merge facts are read before the stillness check, and kept with the look.
      if [ -n "$stamp" ] && [ -z "$acts" ]; then
        case "$fl" in *'|still=yes'*)
          watch_look_token "$root" && [ "$WL_TOKEN" = "$tok" ] \
            && { [ "$pr" != open ] || ! bionic_need line.sh line_merge_facts || mf="$(line_merge_facts "$pr_plan" "$pr_root" --fetch)" || mf=""; } \
            && ! watch_look_docs_moved "$pr_plan" "$stamp" "$own" \
            && watch_look_keep "$look" "$stamp" "$tok" "$root" "$pr_root" "$pr_plan" "${pr#no}" "$rest" "$own" "$mf" || mf="" ;;
        esac
      fi
      rm -f ${stamp:+"$stamp"}
    fi
    if [ -z "$acts" ]; then
      poker_watch_interval_seconds >/dev/null \
        || watch_owe "$out" watch-interval refused "set watch-interval: to $((WATCH_INTERVAL_MAX / 60))m or less in .bionic/config.yaml"
      [ -n "$(watch_owed_acts "$out" "$news")" ] || [ "$pr" = no ] || watch_merge_look "$pr_root" "$pr_plan" "$out" "$mf"
      acts="$(watch_owed_acts "$out" "$news")"
    fi
    kl="$(watch_owed_list "$root" "${CLAUDE_CODE_SESSION_ID:-}")" && [ ! -L "$kl" ] && mv -f "$out" "$kl" 2>/dev/null || rm -f "$out"
    rm -f "$facts"
    if [ -n "$acts" ]; then
      printf '%s\n' "$acts"
      exit "$WATCH_RC_OWED"
    fi
    [ "$rest" = no ] || exit "$WATCH_RC_REST"
    exit "$WATCH_RC_QUIET"
  }

  # answer <KIND> [<subject>…] --why '<reason>': the alert on the session's last owed list, keyed as the pass keys it,
  # stays down until its facts change. A stand-down's answer also holds its slot (`poker_hold_row`).
  poker_verb_answer() {
    local root sid plan log list fact row
    sid="${CLAUDE_CODE_SESSION_ID:-}"; root="$(project_root "$PWD")"
    poker_needs_open_run "to answer an alert on" "$root" "$sid"; plan="$POKER_RUN_PLAN"
    bionic_need reader.sh reader_log && bionic_need log.sh log_append && log="$(reader_log "$plan" 2>/dev/null)" \
      && list="$(watch_owed_list "$root" "$sid")" || { die "the run's log for $plan cannot be read; nothing was written."; exit 2; }
    row="$(LC_ALL=C awk -F'\t' -v k="$AN_KIND" -v s="$AN_SUBJ" '
      BEGIN { n = split(s, W, " "); for (i = 1; i <= n; i++) want[W[i]] = 1; for (x in want) nw++ }
      $1 != k { next }
      { m = split($2, w, " "); split("", got); ng = 0; ok = 1
        for (i = 1; i <= m; i++) { if (!(w[i] in want)) ok = 0; if (!(w[i] in got)) { got[w[i]] = 1; ng++ } }
        if (ok && ng == nw + 0) { print $2 "\t" $4; exit } }' "$list" 2>/dev/null)"
    if [ -z "$row" ]; then
      die "REFUSED — no $AN_KIND alert${AN_SUBJ:+ on $AN_SUBJ} stands in this session's last tick or pass, or it is answered at these facts already; nothing was written. Fix: answer one the next tick names. Its alerts there: $(awk -F'\t' -v k="$AN_KIND" '$1 == k { printf "%s%s", (n++ ? "; " : ""), ($2 == "" ? "(no subject)" : $2) } END { if (!n) printf "none" }' "$list" 2>/dev/null)"
      exit 1
    fi
    fact="${row#*$'\t'}"; row="${row%%$'\t'*}"
    RUN_LOG="$log" log_append answer "kind=$AN_KIND" "key=$(watch_key "$AN_KIND" "$row" "$fact")" "why=$AN_WHY" \
      || poker_unwritten "the answer in $log" "answer $AN_KIND${row:+ $row} --why '<reason>'"
    if [ "$AN_KIND" = STANDDOWN ]; then poker_hold_row "$row" "$AN_WHY" "$fact" || exit $?; fi
    say "answer — $AN_KIND${row:+ $row}: $AN_WHY; it stays down while its facts are the same, and the next change of them raises it again."
    exit 0
  }

  # --- the look a pass keeps over a still run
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
        ! -name 'line-told-*' ! -name 'watch-*' \) -exec stat "$@" {} + 2>/dev/null
    } | cksum)
    WL_TOKEN="$a-$b"
  }
  # watch_look_docs_moved <plan> <reference file> [<bytes> <log>] -> rc 0 when the run's log or anything under the plan's
  # docs root is newer than the reference, or no root is found. The plan's own folder is left out: the judge's dry copy
  # is made there each tick. So are a log still <bytes> long and its folder: the tick's own room append.
  watch_look_docs_moved() {
    local docs="${1:-}" own="${3:-}" hl
    own="${own#* }"; [ -n "${3:-}" ] && [ "$(wc -c < "$own" 2>/dev/null)" -eq "${3%% *}" ] 2>/dev/null || own=""
    bionic_need log.sh log_file && log_file "$(reader_log "$docs" 2>/dev/null)" && hl="$_LOG_FILE" || hl=.
    docs="${docs%/*}"; docs="${docs%/*}"
    [ "${docs##*/}" = plans ] || return 0
    docs="${docs%/*}"
    [ -d "$docs" ] && [ -f "${2:-}" ] || return 0
    case "$2" in /*) ;; *) return 0 ;; esac
    case "$own" in "$docs"/*) own="./${own#"$docs"/}" ;; esac
    case "$hl" in "$docs"/*) hl=. ;; esac
    set -- "${1%/*}" "$2" "${own:--}"
    [ -n "$(cd "$docs" && find -H . "$hl" -newer "$2" ! -path "./${1#"$docs"/}" ! -path "$3" ! -path "${3%/*}" -print -quit 2>/dev/null)" ]
  }
  # watch_look_keep <look> <stamp> <token> <root> <repo> <plan> <pr> <rest> <own> <merge facts> -> the look written, its
  # mtime the stamp's; the merge facts are lib/line.sh `line_merge_facts`' line, or empty.
  watch_look_keep() {
    { printf 'watch-look/v2\ntoken=%s\nroot=%s\nrepo=%s\nplan=%s\npr=%s\nrest=%s\nown=%s\nmerge=%s\n' "$3" "$4" "$5" "$6" "$7" "$8" "$9" "${10:-}" > "$1" \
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
  # with WL_REPO, WL_PLAN, WL_PR (`open` or `no`), WL_REST (`yes` or `no`) and WL_MERGE (the merge facts, or empty) set
  # from it
  watch_look_still() {
    local f="${1:-}" tok="" r="" h="" k v own=""
    WL_REPO=""; WL_PLAN=""; WL_PR=""; WL_REST=""; WL_MERGE=""
    [ -s "$f" ] && [ ! -L "$f" ] && [ -n "${2:-}" ] || return 1
    while IFS='=' read -r k v; do
      case "$k" in watch-look/v2) h=1 ;; token) tok="$v" ;; root) r="$v" ;; repo) WL_REPO="$v" ;; plan) WL_PLAN="$v" ;;
        pr) WL_PR="$v" ;; rest) WL_REST="$v" ;; own) own="$v" ;; merge) WL_MERGE="$v" ;; esac
    done < "$f"
    WL_PR="${WL_PR:-no}"; WL_REST="${WL_REST:-no}"
    [ -n "$h" ] && [ -n "$tok" ] && [ "$r" = "$2" ] && [ -d "$WL_REPO" ] && [ -f "$WL_PLAN" ] || return 1
    watch_look_token "$r" && [ "$WL_TOKEN" = "$tok" ] && ! watch_look_docs_moved "$WL_PLAN" "$f" "$own"
  }

  # watch_merge_look <root> <plan> <owed list> [<merge facts>] -> MERGED owed with the close's command, on every pass, once
  # the run's pull request is merged (`line_merge_seen --fetch`, handed the facts the look kept). The close refuses while a
  # row has a live writer, so the act waits for it; a roster that cannot be read holds nothing, since the close says why.
  watch_merge_look() {
    local held
    [ -d "${1:-}" ] && [ -f "${2:-}" ] && bionic_need line.sh line_merge_seen || return 0
    line_merge_seen "$2" "$1" --fetch --kept "${4:-}" >/dev/null 2>&1 || return 0
    held="$(bionic_need patrol.sh patrol_rows_out && patrol_rows_out "$2" 2>/dev/null)" || held=""
    [ -z "$held" ] || return 0
    watch_owe "$3" MERGED "" "close the run: bash <plugin-root>/scripts/close-out.sh <plan> run"
  }
