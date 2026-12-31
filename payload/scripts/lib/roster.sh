# payload/scripts/lib/roster.sh — the one writer of the `roster-state/v1` row, the readers of a roster, and the
# orchestrator's rulings.
#
#     BIONIC_LIB_WANT="… roster.sh"
#     . "$BIONIC_LIB/roster.sh"
#
# A row is `key=value` fields on one `|`-delimited line, read by key, the first match winning, so `roster_row` refuses
# an unknown key and folds `|` and line breaks in a value to spaces. Field order is the order on disk, held by
# tests/fixtures/roster-row.captured. A field after `waiver=`, bar `tool_use_id=` and `plan=`, is written when the
# caller names it, even empty, so a row naming none matches an older one. `held=` is never copied to a successor row;
# `done=` is copied by hold and amend, dropped by extend. Length caps are the callers'.

ROSTER_SCHEMA_VERSION="v1"

# The one read-only role set, an allow-list, so an unknown type is a writer: the bionic roles whose files disallow
# Write and Edit, plugin-qualified, and the harness's bare `Explore` and `Plan`. A constant: walls.sh asks per Bash call.
ROLE_READONLY_SET="bionic:researcher bionic:test-runner bionic:auditor bionic:critic Explore Plan"

# No word splitting, since walls.sh moves IFS; the quoted `$want` matches literally.
role_is_readonly() {  # <subagent_type> -> 0 a read-only role · 1 anything else, empty included
  local want="${1-}"
  case "$want" in ''|*[[:space:]]*) return 1 ;; esac
  case " $ROLE_READONLY_SET " in *" $want "*) return 0 ;; esac
  return 1
}

# The names that take a writer's place, by the task, plan and role of the latest row (lib/fill.sh `fill_takes_room`); no
# row, an empty or unknown role or an unreadable roster is a writer. Given `working`, less each that has ended
# (`roster_ended`): it starts no test, so it is promised no room.
roster_writer_names() {  # <roster file> [working]; stdin: names, one a line -> the writers among them, in order
  local f="${1:-}" names="" nm types type row plan nn=0 nt=0 out="" ver="${ROSTER_VERSION:-$ROSTER_SCHEMA_VERSION}"
  while IFS= read -r nm || [ -n "$nm" ]; do
    case "$nm" in *[![:space:]]*) names="${names}${nm}"$'\n'; nn=$((nn + 1)) ;; esac
  done
  [ "$nn" -gt 0 ] || return 0
  if [ -z "$f" ] || [ ! -f "$f" ] || [ -L "$f" ] || [ ! -r "$f" ] || ! bionic_need fill.sh fill_takes_room; then
    printf '%s' "$names"
    return 0
  fi
  types="$(ROSTER_BOW_NAMES="$names" ROSTER_BOW_F="$f" awk -v rpfx="roster-state/${ver}|" -v working="${2:-}" "$_ROSTER_OPEN_AWK"'
    BEGIN {
      nn = split(ENVIRON["ROSTER_BOW_NAMES"], ask, "\n")
      for (i = 1; i <= nn; i++) want[ask[i]] = 1
      f = ENVIRON["ROSTER_BOW_F"]
      while ((getline line < f) > 0) {
        if (working != "") roster_ended(line)
        if (index(line, rpfx) != 1) continue
        np = split(line, p, "|"); nm = ""; st = ""; rw = ""; pl = ""
        for (i = 1; i <= np; i++) {
          if (substr(p[i], 1, 5) == "name=") nm = substr(p[i], 6)
          else if (substr(p[i], 1, 4) == "row=") rw = substr(p[i], 5)
          else if (substr(p[i], 1, 5) == "plan=") pl = substr(p[i], 6)
          else if (substr(p[i], 1, 14) == "subagent_type=") st = substr(p[i], 15)
        }
        if (nm in want) last[nm] = st "|" rw "|" pl
      }
      close(f)
      for (i = 1; i <= nn; i++) if (ask[i] != "") print ((ask[i] in ENDED) ? "X:" : "T:") ((ask[i] in last) ? last[ask[i]] : "")
    }' </dev/null 2>/dev/null)"
  while IFS= read -r nm <&3 && IFS='|' read -r type row plan; do
    case "$type" in T:*) nt=$((nt + 1)) ;; X:*) nt=$((nt + 1)); continue ;; *) break ;; esac
    ! fill_takes_room "$plan" "${row:-$nm}" "${type#T:}" || out="${out}${nm}"$'\n'
  done 3<<ROSTER_WN_NAMES <<ROSTER_WN_TYPES
$names
ROSTER_WN_NAMES
$types
ROSTER_WN_TYPES
  [ "$nt" -eq "$nn" ] || out="$names"
  printf '%s' "$out"
}

roster_header() {  # -> the roster file's first line
  printf '# bionic session roster — schema roster-state/%s — machine-local, safe to delete\n' \
    "$ROSTER_SCHEMA_VERSION"
}

# List fields: never cut, copied byte for byte to an adopting successor.
ROSTER_LIST_FIELDS="files questions claims"

roster_row() {  # <key>=<value> ... -> the row on stdout; 2 on an unknown key or a bare word
  local status="" session="" name="" agent_id="" launched_at="" subagent_type=""
  local model="" deliverable="" source="" duration="" progress="" claims=""
  local cadence="" absent="" waiver="" teammate_id="" adopted_from="" tool_use_id="" plan=""
  local files="" amended="" extended=""
  local held="" done_marker="" questions="" lands_red="" red_evidence="" pushed="" row="" reason=""
  local landed="" landed_at="" has_landed=0 has_landed_at=0
  local run_pid="" run_log="" run_head="" run_cmd="" run_started_at="" run_rc="" run_ended_at=""
  local has_run_pid=0 has_run_log=0 has_run_head=0 has_run_cmd=0 has_run_started_at=0 has_run_rc=0 has_run_ended_at=0
  local has_teammate_id=0 has_adopted_from=0 has_amended=0 has_extended=0
  local has_reason=0
  local has_held=0 has_done=0 has_questions=0 has_lands_red=0 has_red_evidence=0 has_pushed=0
  local has_row=0 brief="" brief_sum="" has_brief=0 has_brief_sum=0
  local has_files=0
  local arg key val out

  for arg in "$@"; do
    case "$arg" in
      *=*) : ;;
      *) return 2 ;;
    esac
    key="${arg%%=*}"
    val="${arg#*=}"
    val="${val//|/ }"
    val="${val//$'\n'/ }"
    val="${val//$'\r'/ }"
    val="${val//$'\t'/ }"
    case "$key" in
      status)        status="$val" ;;
      session)       session="$val" ;;
      name)          name="$val" ;;
      agent_id)      agent_id="$val" ;;
      launched_at)   launched_at="$val" ;;
      subagent_type) subagent_type="$val" ;;
      model)         model="$val" ;;
      deliverable)   deliverable="$val" ;;
      source)        source="$val" ;;
      duration)      duration="$val" ;;
      progress)      progress="$val" ;;
      claims)        claims="$val" ;;
      cadence)       cadence="$val" ;;
      absent)        absent="$val" ;;
      waiver)        waiver="$val" ;;
      tool_use_id)   tool_use_id="$val" ;;
      plan)          plan="$val" ;;
      teammate_id)   teammate_id="$val"; has_teammate_id=1 ;;
      adopted_from)  adopted_from="$val"; has_adopted_from=1 ;;
      amended)       amended="$val";      has_amended=1 ;;
      extended)      extended="$val";     has_extended=1 ;;
      held)          held="$val";         has_held=1 ;;
      done)          done_marker="$val";  has_done=1 ;;
      reason)        reason="$val";       has_reason=1 ;;
      questions)     questions="$val";    has_questions=1 ;;
      lands_red)     lands_red="$val";    has_lands_red=1 ;;
      red_evidence)  red_evidence="$val"; has_red_evidence=1 ;;
      pushed)        pushed="$val";       has_pushed=1 ;;
      row)           row="$val";          has_row=1 ;;
      brief)         brief="$val";        has_brief=1 ;;
      brief_sum)     brief_sum="$val";    has_brief_sum=1 ;;
      landed)        landed="$val";       has_landed=1 ;;
      landed_at)     landed_at="$val";    has_landed_at=1 ;;
      run_pid)        run_pid="$val";        has_run_pid=1 ;;
      run_log)        run_log="$val";        has_run_log=1 ;;
      run_head)       run_head="$val";       has_run_head=1 ;;
      run_cmd)        run_cmd="$val";        has_run_cmd=1 ;;
      run_started_at) run_started_at="$val"; has_run_started_at=1 ;;
      run_rc)         run_rc="$val";         has_run_rc=1 ;;
      run_ended_at)   run_ended_at="$val";   has_run_ended_at=1 ;;
      files)          files="$val";          has_files=1 ;;
      *) return 2 ;;
    esac
  done

  out="roster-state/${ROSTER_SCHEMA_VERSION}"
  out="$out|status=$status|session=$session|name=$name|agent_id=$agent_id"
  out="$out|launched_at=$launched_at|subagent_type=$subagent_type|model=$model"
  out="$out|deliverable=$deliverable|source=$source|duration=$duration"
  out="$out|progress=$progress|claims=$claims|cadence=$cadence"
  out="$out|absent=$absent|waiver=$waiver"
  if [ "$has_files" -eq 1 ]; then          out="$out|files=$files"; fi
  if [ "$has_teammate_id" -eq 1 ]; then out="$out|teammate_id=$teammate_id"; fi
  if [ "$has_adopted_from" -eq 1 ]; then out="$out|adopted_from=$adopted_from"; fi
  if [ "$has_amended" -eq 1 ]; then  out="$out|amended=$amended"; fi
  if [ "$has_extended" -eq 1 ]; then out="$out|extended=$extended"; fi
  if [ "$has_held" -eq 1 ]; then     out="$out|held=$held"; fi
  if [ "$has_done" -eq 1 ]; then     out="$out|done=$done_marker"; fi
  if [ "$has_reason" -eq 1 ]; then   out="$out|reason=$reason"; fi
  out="$out|tool_use_id=$tool_use_id|plan=$plan"
  if [ "$has_questions" -eq 1 ]; then out="$out|questions=$questions"; fi
  if [ "$has_lands_red" -eq 1 ]; then out="$out|lands_red=$lands_red"; fi
  if [ "$has_red_evidence" -eq 1 ]; then out="$out|red_evidence=$red_evidence"; fi
  if [ "$has_pushed" -eq 1 ]; then out="$out|pushed=$pushed"; fi
  if [ "$has_row" -eq 1 ]; then      out="$out|row=$row"; fi
  if [ "$has_brief" -eq 1 ]; then    out="$out|brief=$brief"; fi
  if [ "$has_brief_sum" -eq 1 ]; then out="$out|brief_sum=$brief_sum"; fi
  if [ "$has_run_pid" -eq 1 ]; then        out="$out|run_pid=$run_pid"; fi
  if [ "$has_run_log" -eq 1 ]; then        out="$out|run_log=$run_log"; fi
  if [ "$has_run_head" -eq 1 ]; then       out="$out|run_head=$run_head"; fi
  if [ "$has_run_cmd" -eq 1 ]; then        out="$out|run_cmd=$run_cmd"; fi
  if [ "$has_run_started_at" -eq 1 ]; then out="$out|run_started_at=$run_started_at"; fi
  if [ "$has_run_rc" -eq 1 ]; then         out="$out|run_rc=$run_rc"; fi
  if [ "$has_run_ended_at" -eq 1 ]; then   out="$out|run_ended_at=$run_ended_at"; fi
  if [ "$has_landed" -eq 1 ]; then out="$out|landed=$landed"; fi
  if [ "$has_landed_at" -eq 1 ]; then out="$out|landed_at=$landed_at"; fi
  printf '%s\n' "$out"
  return 0
}

# The ids under an open contract of a name `roster_open_names` answers open, counted distinct; an id is discharged
# by an ack later than its row's occupancy stamp.
live_ids_of_name() {  # <name> -> the agent ids currently under an open contract, one per line
  local f="$ROSTER_FILE" ver="${ROSTER_VERSION:-$ROSTER_SCHEMA_VERSION}" ledger open nl='
'
  [ -f "$f" ] || return 0
  [ -L "$f" ] && return 0
  [ -r "$f" ] || return 0
  ledger="$(roster_ack_ledger "$f")"
  open="$(roster_open_names "$f" "$ledger")"
  case "$nl$open$nl" in *"$nl$1$nl"*) : ;; *) return 0 ;; esac
  ROSTER_OPEN_F="$f" ROSTER_OPEN_LEDGER="$ledger" \
  awk -v want="$1" -v rpfx="roster-state/${ver}|" "$_ROSTER_OPEN_AWK"'
    BEGIN {
      _roster_acks(ENVIRON["ROSTER_OPEN_LEDGER"], ACK)
      f = ENVIRON["ROSTER_OPEN_F"]
      while ((getline line < f) > 0) {
        if (index(line, rpfx) != 1) continue
        if (_roster_kv(line, "name") != want) continue
        if (!_roster_live(_roster_kv(line, "status"))) continue
        id = _roster_kv(line, "agent_id")
        if (id == "" || (id in seen)) continue
        if ((want in ACK) && _roster_discharged(_roster_occupied_at(line), ACK[want])) continue
        seen[id] = 1
        print id
      }
      close(f)
    }' </dev/null 2>/dev/null
  return 0
}

# An id's contract is its last row, no status filter: an amended or extended successor copies the identity.
roster_row_for_id() {  # <roster> <id> -> the last roster-state/ row whose agent_id= is <id>; 1 when none
  local f="$1" id="$2"
  [ -n "$id" ] || return 1
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || return 1
  ROSTER_FOR_ID_F="$f" ROSTER_FOR_ID="$id" \
  awk "$_ROSTER_OPEN_AWK"'
    BEGIN {
      f = ENVIRON["ROSTER_FOR_ID_F"]; want = ENVIRON["ROSTER_FOR_ID"]; found = 0
      while ((getline line < f) > 0) {
        if (index(line, "roster-state/") != 1) continue
        if (_roster_kv(line, "agent_id") != want) continue
        last = line; found = 1
      }
      close(f)
      if (!found) exit 1
      print last
      exit 0
    }' </dev/null 2>/dev/null
}

# The text every open-name reader's awk begins with, functions only, so the close rule is spelled once. It carries
# lib/fields.sh's; `_roster_kv` is `line_kv_of`. Paths come through ENVIRON or a field, never `-v`, which reads
# backslashes as escapes.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need fields.sh line_field_v
# shellcheck disable=SC2016  # awk source, expanded by awk and never by the shell
_ROSTER_OPEN_AWK="$_LINE_FIELDS_AWK"'
  function _roster_kv(line, key) { return line_kv_of(line, key) }
  function _roster_live(st) { return (st == "intended" || st == "confirmed" || st == "identified") }
  # The one stamp shape, without `{4}`, which the one-true-awk does not repeat.
  function _roster_stamp_ok(s) {
    return (s ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/)
  }
  # ACK[name] = the latest well-stamped ack of that name in the ledger ("" reads nothing).
  function _roster_acks(ledger, ACK,   aline, anm, aat) {
    if (ledger == "") return
    while ((getline aline < ledger) > 0) {
      if (index(aline, "sweeper-ledger/v1|") != 1) continue
      if (_roster_kv(aline, "event") != "ack") continue
      anm = _roster_kv(aline, "name"); if (anm == "") continue
      aat = _roster_kv(aline, "at");   if (!_roster_stamp_ok(aat)) continue
      if (!(anm in ACK) || aat "" > ACK[anm] "") ACK[anm] = aat
    }
    close(ledger)
  }
  # An ack discharges a launch only when both stamps are readable and the ack is strictly later.
  function _roster_discharged(born, ack) {
    return (_roster_stamp_ok(born) && _roster_stamp_ok(ack) && ack "" > born "")
  }
  # A restart after an ack stamps `restarted_at`.
  function _roster_occupied_at(line,   cand) {
    cand = _roster_kv(line, "restarted_at")
    if (cand == "") cand = _roster_kv(line, "launched_at")
    return cand
  }
  # roster_ended(line), fed a roster in order -> the name of the line, its ENDED the state its last turn ended in, absent at
  # work, ENDED_AT and ENDED_ID that end. The one test of ended. An open agent returns to work by a `duplicate-start` copy
  # of its row, its start time unmoved. No teammate: it ends at its swept mark.
  function roster_ended(line,   nm, b) {
    if (line !~ /^(roster-state|turn-end|landing-swept)\//) return ""
    nm = _roster_kv(line, "name")
    if (line !~ /^roster-state/) {
      if (line ~ /^turn-end/ || (nm in ENDED) || _ENDED_ROW[nm] !~ /\|teammate_id=[^|]/) {
        ENDED[nm] = _roster_kv(line, "state"); ENDED_AT[nm] = _roster_kv(line, "at"); ENDED_ID[nm] = _roster_kv(line, "agent_id") }
      return nm
    }
    b = line; sub(/\|status=[^|]*/, "", b)
    if ((nm in ENDED) && ((line ~ /\|status=duplicate-start\|/ && b == _ENDED_ROW[nm]) || _roster_occupied_at(line) "" >= ENDED_AT[nm] "")) delete ENDED[nm]
    _ENDED_ROW[nm] = b
    return nm
  }
  function _roster_live_name(line, sid, rpfx,   rs, nm) {
    if (index(line, rpfx) != 1 || !_roster_live(_roster_kv(line, "status"))) return ""
    rs = _roster_kv(line, "session")
    if (sid != "" && rs != "" && rs != sid) return ""
    nm = _roster_kv(line, "name"); if (nm == "") nm = "(unnamed)"
    gsub(/\t/, " ", nm)
    return nm
  }
  function _roster_open_of(f, ledger, sid, rpfx,   ACK, seen, order, born, n, line, nm, i, out, cand) {
    _roster_acks(ledger, ACK)
    n = 0
    while ((getline line < f) > 0) {
      if ((nm = _roster_live_name(line, sid, rpfx)) == "") continue
      if (!(nm in seen)) { seen[nm] = 1; order[++n] = nm }
      cand = _roster_occupied_at(line)
      # The latest stamp, not the last row, since adoption appends older rows; an unreadable stamp sticks.
      if (!(nm in born) || (_roster_stamp_ok(born[nm]) && (!_roster_stamp_ok(cand) || cand "" > born[nm] ""))) born[nm] = cand
    }
    close(f)
    out = ""
    for (i = 1; i <= n; i++) {
      nm = order[i]
      if ((nm in ACK) && _roster_discharged(born[nm], ACK[nm])) continue
      out = out nm "\n"
    }
    return out
  }
'

# A name is closed when an ack of it is strictly later than its latest live row's occupancy stamp,
# and by nothing else: not a MET marker, not an older ack, not an unreadable stamp on either side (stamps compare
# lexically). Open names print in first-seen order, an unnamed row as `(unnamed)`; [session id] keeps that session's
# rows and rows with none. An unreadable roster answers nothing; an unreadable ledger reads as no ack.
roster_open_names() {  # <roster> [ack ledger] [session id] -> the open names, one per line
  local f="${1:-}" ledger="${2:-}" sid="${3:-}" ver="${ROSTER_VERSION:-$ROSTER_SCHEMA_VERSION}"
  [ -n "$f" ] && [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ] || return 0
  if [ -n "$ledger" ]; then
    { [ -f "$ledger" ] && [ ! -L "$ledger" ] && [ -r "$ledger" ]; } || ledger=""
  fi
  ROSTER_OPEN_F="$f" ROSTER_OPEN_LEDGER="$ledger" \
  awk -v sid="$sid" -v rpfx="roster-state/${ver}|" "$_ROSTER_OPEN_AWK"'
    BEGIN { printf "%s", _roster_open_of(ENVIRON["ROSTER_OPEN_F"], ENVIRON["ROSTER_OPEN_LEDGER"], sid, rpfx) }
  ' </dev/null 2>/dev/null
  return 0
}

# Per target, its latest by=patrol order of this session.
roster_patrol_orders() {  # <orders file> <sid> -> <target>\t<epoch>\t<at> per target
  local f="${1:-}" sid="${2:-}"
  { [ -n "$f" ] && [ -f "$f" ] && [ ! -L "$f" ]; } || return 0
  ROSTER_PO_F="$f" awk -v sid="$sid" '
    BEGIN {
      f = ENVIRON["ROSTER_PO_F"]; n = 0
      while ((getline line < f) > 0) {
        if (index(line, "stop-order/v1|") != 1) continue
        np = split(line, p, "|"); by = ""; s = ""; t = ""; e = ""; at = ""
        for (i = 2; i <= np; i++) { j = index(p[i], "="); k = substr(p[i], 1, j - 1); v = substr(p[i], j + 1)
          if (k == "by") by = v; else if (k == "session") s = v; else if (k == "target") t = v
          else if (k == "epoch") e = v; else if (k == "at") at = v }
        if (by != "patrol" || (s != "" && s != sid) || t !~ /^[A-Za-z0-9_.-]+$/ || t ~ /^[0-9]+$/ || e !~ /^[0-9]+$/) continue
        if (!(t in m)) order[++n] = t
        if (!(t in m) || e + 0 > m[t] + 0) { m[t] = e; a[t] = at }
      }
      close(f)
      for (i = 1; i <= n; i++) printf "%s\t%s\t%s\n", order[i], m[order[i]], a[order[i]]
    }' </dev/null 2>/dev/null
  return 0
}

# One state per open name, the first that applies: stopped, gone (a non-empty <panel> lacks it), held, ordered,
# holds. L, the occupancy stamp, voids an older order or stop.
roster_slot_holders() {  # <roster> <ack ledger> <sid> <orders file> [<stops>] [<panel>] -> <name>\t<state>\t<at|->
  local f="${1:-}" sid="${3:-}" open ver="${ROSTER_VERSION:-$ROSTER_SCHEMA_VERSION}"
  open="$(roster_open_names "$f" "${2:-}" "$sid")"
  [ -n "$open" ] || return 0
  ROSTER_SH_F="$f" ROSTER_SH_OPEN="$open" ROSTER_SH_ORDERS="$(roster_patrol_orders "${4:-}" "$sid")" \
  ROSTER_SH_STOPS="${5:-}" ROSTER_SH_PANEL="${6:-}" \
  awk -v sid="$sid" -v rpfx="roster-state/${ver}|" "$_ROSTER_OPEN_AWK"'
    BEGIN {
      nn = split(ENVIRON["ROSTER_SH_OPEN"], name, "\n")
      for (i = 1; i <= nn; i++) if (name[i] != "") want[name[i]] = 1
      f = ENVIRON["ROSTER_SH_F"]
      while ((getline line < f) > 0) {
        if ((k = _roster_live_name(line, sid, rpfx)) == "" || !(k in want)) continue
        cand = _roster_occupied_at(line)
        # A later row wins a tie, so a hold row is read.
        if ((k in la) && !(_roster_stamp_ok(la[k]) && (!_roster_stamp_ok(cand) || cand "" >= la[k] ""))) continue
        la[k] = cand; id[k] = _roster_kv(line, "agent_id"); hd[k] = _roster_kv(line, "held")
      }
      close(f)
      n = split(ENVIRON["ROSTER_SH_ORDERS"], ol, "\n")
      for (i = 1; i <= n; i++) if (split(ol[i], q, "\t") == 3) ord[q[1]] = q[3]
      ns = split(ENVIRON["ROSTER_SH_STOPS"], sl, "\n")
      for (i = 1; i <= ns; i++) { split(sl[i], q, " "); st[i] = q[1]; ts[i] = q[2] }
      np = split(ENVIRON["ROSTER_SH_PANEL"], pl, "\n")
      for (i = 1; i <= np; i++) if (pl[i] != "") { split(pl[i], q, "|"); onpanel[q[1]] = 1; panel = 1 }
      for (i = 1; i <= nn; i++) {
        k = name[i]; if (k == "") continue
        l = substr(la[k], 1, 19); state = "holds"; at = "-"; best = ""
        for (j = 1; j <= ns; j++) {
          if (ts[j] == "" || !(st[j] == k || (id[k] != "" && st[j] == id[k]))) continue
          if (substr(ts[j], 1, 19) > l && (best == "" || substr(ts[j], 1, 19) > substr(best, 1, 19))) best = ts[j]
        }
        o = ((k in ord) ? ord[k] : "")
        h = hd[k]; sub(/[ \t].*$/, "", h)
        if (best != "") { state = "stopped"; at = best }
        else if (panel && !(k in onpanel)) state = "gone"
        else if (o != "" && substr(o, 1, 19) >= l) {
          if (h != "" && substr(h, 1, 19) >= substr(o, 1, 19)) { state = "held"; at = h }
          else { state = "ordered"; at = o }
        }
        printf "%s\t%s\t%s\n", k, state, at
      }
    }' </dev/null 2>/dev/null
  return 0
}

# The writers that take a slot: every count of them.
roster_slot_writers() {  # <roster> <ack ledger> <sid> <orders file> [<stops>] [<panel>] -> one name a line
  local nm st at taking=""
  while IFS=$'\t' read -r nm st at; do
    case "$st" in holds|held) taking="${taking}${nm}"$'\n' ;; esac
  done <<ROSTER_SLOT_WRITERS
$(roster_slot_holders "$@")
ROSTER_SLOT_WRITERS
  printf '%s' "$taking" | roster_writer_names "${1:-}"
  return 0
}

# The same predicate over many rosters in one awk, for hooks/session-start.sh's hook timeout; no session filter.
roster_open_counts() {  # stdin: key<TAB>roster<TAB>ledger -> key<TAB>count<TAB>roster
  local ver="${ROSTER_VERSION:-$ROSTER_SCHEMA_VERSION}"
  awk -F'\t' -v rpfx="roster-state/${ver}|" "$_ROSTER_OPEN_AWK"'
    $2 != "" {
      s = _roster_open_of($2, $3, "", rpfx)
      c = gsub(/\n/, "", s)
      if (c > 0) printf "%s\t%d\t%s\n", $1, c, $2
    }
  ' 2>/dev/null
  return 0
}

# The name's latest row copied with `landed=` and `landed_at=` last, appended by one `printf`.
roster_mark_landed() {  # <roster> <name> <40-hex commit> <ISO-UTC> -> 0 · 1 · 2
  local f="${1:-}" name="${2:-}" c="${3:-}" at="${4:-}" last
  case "$c" in *[!0-9a-f]*|'') return 2 ;; esac
  [ "${#c}" -eq 40 ] || return 2
  case "$at" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) : ;; *) return 2 ;; esac
  case "$name" in ''|*'|'*|*$'\n'*) return 2 ;; esac
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || return 1
  last="$(awk -v k="|name=${name}|" 'index($0, "roster-state/") == 1 && index($0 "|", k) { l = $0 } END { print l }' "$f" 2>/dev/null)"
  [ -n "$last" ] || return 1
  case "${last}|" in *"|landed=${c}|"*) return 0 ;; esac
  last="$(printf '%s\n' "$last" | awk -F'|' '{ o = $1; for (i = 2; i <= NF; i++) if (index($i, "landed=") != 1 && index($i, "landed_at=") != 1) o = o "|" $i; print o }')"
  printf '%s|landed=%s|landed_at=%s\n' "$last" "$c" "$at" >> "$f"
}

# The name's latest row copied with its run fields replaced, before the landing's mark, appended by one `printf`.
# A start names `run_pid=` and drops the old run fields. An end names none, adds its fields, and needs the row still
# naming <run_log>, so it never overwrites a newer start. rc 1 no row or another run; rc 2 a key, word, name or log
# refused.
_ROSTER_RUN_KEYS="run_pid run_log run_head run_cmd run_started_at run_rc run_ended_at"
roster_mark_run() {  # <roster> <name> <run_log> run_<key>=<value>... -> 0 · 1 · 2
  local f="${1:-}" name="${2:-}" log="${3:-}" last arg key val start=0 given="" k cur
  case "$name" in ''|*'|'*|*$'\n'*) return 2 ;; esac
  case "$log" in ''|*'|'*|*$'\n'*) return 2 ;; esac
  shift 3 2>/dev/null || return 2
  for arg in "$@"; do
    case "$arg" in *=*) : ;; *) return 2 ;; esac
    key="${arg%%=*}"
    case " $_ROSTER_RUN_KEYS " in *" $key "*) : ;; *) return 2 ;; esac
    [ "$key" != run_pid ] || start=1
  done
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || return 1
  last="$(awk -v k="|name=${name}|" 'index($0, "roster-state/") == 1 && index($0 "|", k) { l = $0 } END { print l }' "$f" 2>/dev/null)"
  [ -n "$last" ] || return 1
  if [ "$start" -eq 0 ]; then
    case "${last}|" in *"|run_log=${log}|"*) : ;; *) return 1 ;; esac
  fi
  if [ "$start" -eq 0 ]; then
    given="$(printf '%s\n' "$last" | awk -F'|' '{ for (i = 2; i <= NF; i++) if (index($i, "run_") == 1) print $i }')"
  fi
  given="${given:+$given
}run_log=${log}"
  for arg in "$@"; do
    val="${arg#*=}"; val="${val//|/ }"; val="${val//$'\n'/ }"; val="${val//$'\r'/ }"; val="${val//$'\t'/ }"
    given="$given
${arg%%=*}=$val"
  done
  printf '%s\n' "$last" | ROSTER_RUN_GIVEN="$given" ROSTER_RUN_KEYS="$_ROSTER_RUN_KEYS" awk -F'|' '
    BEGIN {
      n = split(ENVIRON["ROSTER_RUN_GIVEN"], g, "\n")
      for (i = 1; i <= n; i++) { p = index(g[i], "="); if (p > 1) v[substr(g[i], 1, p - 1)] = substr(g[i], p + 1) }
      nk = split(ENVIRON["ROSTER_RUN_KEYS"], keys, " ")
    }
    {
      o = $1; m = ""
      for (i = 2; i <= NF; i++) {
        if (index($i, "run_") == 1) continue
        if (index($i, "landed=") == 1 || index($i, "landed_at=") == 1) { m = m "|" $i; continue }
        o = o "|" $i
      }
      for (j = 1; j <= nk; j++) if (keys[j] in v) o = o "|" keys[j] "=" v[keys[j]]
      print o m
    }' >> "$f"
}

# The mark of <name>'s current work: the latest `landed=` since its latest launch (a `status=intended` row no verb
# copied) and its latest extend row; an extend row repeating a commit already seen clears it.
roster_landed() {  # <roster> <name> -> commit<TAB>at; 1 when the current work carries no mark
  local f="${1:-}" name="${2:-}"
  [ -n "$name" ] || return 1
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || return 1
  awk -F'|' -v k="|name=${name}|" "$_LINE_FIELDS_AWK"'
    index($0, "roster-state/") != 1 || !index($0 "|", k) { next }
    { c = line_kv("landed") }
    c != "" && !index($0, "|extended=") { m = c "\t" line_kv("landed_at"); seen[c] = 1; next }
    c != "" && !(c in seen) { m = c "\t" line_kv("landed_at"); seen[c] = 1; next }
    c != "" { seen[c] = 1 }
    index($0, "|extended=") || (index($0, "|status=intended|") && !index($0, "|amended=") && !index($0, "|held=") && !index($0, "|adopted_from=")) { m = "" }
    END { if (m == "") exit 1; print m }' "$f" 2>/dev/null
}

roster_turn_ends() {  # <roster> -> name TAB agent_id TAB at TAB state, each name `roster_ended` reads as ended
  local f="${1:-}"
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || return 0
  awk "$_ROSTER_OPEN_AWK"'
    { nm = roster_ended($0); if ((nm in ENDED) && !(nm in seen)) { seen[nm] = 1; o[++k] = nm } }
    END { for (i = 1; i <= k; i++) if ((nm = o[i]) in ENDED) print nm "\t" ENDED_ID[nm] "\t" ENDED_AT[nm] "\t" ENDED[nm] }' "$f" 2>/dev/null
  return 0
}

# Every `roster-*.state` of a state directory, this session's and a dead one's included, asked for a row of the name,
# so a writer a predecessor's roster holds is not unrostered. One `<session-id>|<status>` per roster, its last row's.
roster_sessions_with_name() {  # <state dir> <name> -> "<session-id>|<status>" per roster holding a row of the name
  local dir="$1" name="$2" f sid st
  [ -n "$name" ] || return 0
  for f in "$dir"/roster-*.state; do
    [ -f "$f" ] || continue
    [ -L "$f" ] && continue
    sid="${f##*/}"; sid="${sid#roster-}"; sid="${sid%.state}"
    [ -n "$sid" ] || continue
    st="$(ROSTER_WN="$name" awk "$_ROSTER_OPEN_AWK"'
      index($0, "roster-state/") == 1 && _roster_kv($0, "name") == ENVIRON["ROSTER_WN"] { found = 1; last = _roster_kv($0, "status") }
      END { if (found) print "=" last }' "$f" 2>/dev/null)"
    case "$st" in "="*) printf '%s|%s\n' "$sid" "${st#=}" ;; esac
  done
  return 0
}

roster_path() { printf '%s/.bionic/tmp/roster-%s.state' "$1" "$2"; }   # <project root> <session id>

# roster_state_dir <root> <who> -> STATE_DIR · 1, said as <who>, on a linked .bionic or tmp: a repo controls its own.
roster_state_dir() {
  local d l
  STATE_DIR="$1/.bionic/tmp"
  for d in "$1/.bionic" "$STATE_DIR"; do
    [ -L "$d" ] || continue
    for l in "REFUSED — $d is a symbolic link." "The state directory must be a real directory inside the repo. Remove the link" \
      "and re-run; nothing was written."; do printf '%s: %s\n' "$2" "$l" >&2; done
    return 1
  done
}

# One `dispatch` event in the log of the run whose `<record>/briefs/<name>.md` the launch was given; nothing for a
# launch with no row or brief. `cancel` takes back a launch the wall refused after recording it. It keeps the
# questions, deliverable and files past the roster.
roster_dispatch_event() {  # <roster row> [cancel] -> 0 always
  local r="$1" row brief name abs q d f
  line_field_v row "$r" row; line_field_v brief "$r" brief; line_field_v name "$r" name
  [ -n "$row" ] && [ -n "$brief" ] && [ -n "$name" ] || return 0
  case "$brief" in /*) abs="$brief" ;; *) abs="$BIONIC_ROOT/$brief" ;; esac
  case "$abs" in */briefs/*.md) ;; *) return 0 ;; esac
  [ -d "${abs%/briefs/*}" ] || return 0
  # The criteria summed as the plan reads now, so a landing sees one restated since.
  # shellcheck source=/dev/null
  ( . "$_RULING_LIB_DIR/log.sh" >/dev/null 2>&1 && . "$_RULING_LIB_DIR/reader.sh" >/dev/null 2>&1 || exit 0
    RUN_LOG="$(reader_log_in "${abs%/briefs/*}")"; [ ! -L "$RUN_LOG" ] || exit 0
    if [ "${2:-}" = cancel ]; then
      _rde_plan="$(line_field "$r" plan)"; case "$_rde_plan" in ''|/*) ;; *) _rde_plan="$BIONIC_ROOT/$_rde_plan" ;; esac
      declare -F units_dispatch_back >/dev/null 2>&1 && units_dispatch_back "$_rde_plan" "$row" "$name"
      exit
    fi
    plan="$(line_field "$r" plan)"; case "$plan" in ''|/*) ;; *) plan="$BIONIC_ROOT/$plan" ;; esac; crit=""
    if [ -f "$plan" ] && . "$_RULING_LIB_DIR/plan-read.sh" >/dev/null 2>&1; then
      crit="$(plan_read_criterion_sums "$plan" | awk -F'\t' '{ printf "%s%s:%s", (NR > 1 ? "," : ""), $1, $2 }')"
    fi
    q="$(line_field "$r" questions)"; d="$(line_field "$r" deliverable)"; f="$(line_field "$r" files)"
    log_append dispatch "row=$row" "name=$name" \
      "role=$(line_field "$r" subagent_type)" "session=$BIONIC_SID" "tool_use_id=$(line_field "$r" tool_use_id)" \
      "brief=$brief" "sum=$(line_field "$r" brief_sum)" ${crit:+"criteria=$crit"} \
      ${q:+"questions=$q"} ${d:+"deliverable=$d"} ${f:+"files=$f"} ) >/dev/null 2>&1
  return 0
}

roster_ack_ledger() {  # <roster> -> the sweeper ledger beside it, or nothing
  local f="${1:-}" base ledger=""
  base="${f##*/}"
  case "$base" in
    roster-*.state) case "$f" in */*) ledger="${f%/*}/" ;; esac
                    ledger="${ledger}sweeper-${base#roster-}" ;;
    *) return 0 ;;
  esac
  { [ -f "$ledger" ] && [ ! -L "$ledger" ] && [ -r "$ledger" ]; } || return 0
  printf '%s' "$ledger"
}

# A ruling is the orchestrator's binding instruction to one live writer. A message is read only at idle, so it rides
# the writer's calls (hooks/ruling-push.sh), and its commit and `ready` refuse while it is unread. Its state is
# append-only events in its row's run log:
#
#     ev=ruling|id=<id>|row=<row>|writer=<name>|recorded=<epoch>|<call or grant>|text=<one line>
#     ev=ruling|id=<id>|row=<row>|writer=<name>|pushed=<epoch>|call=<tool_use_id>  a push claimed (the hook)
#     ev=ruling|id=<id>|row=<row>|writer=<name>|shown=<epoch>|shown-by=<push|commit|ready|deliver|message> read
#
# The first stamp of each kind wins, so a push claimed by appending then reading is exactly-once. An older roster's
# `ruling/v1` lines are still read. The flag `ruling-pending-<sid>.state`, the push hook's fast path, stands while a
# ruling is neither pushed nor shown; a stale one costs a slow read, a missing one the push, never the guard.
RULING_TEXT_MAX=4000
RULING_US=$'\037'
case "${BASH_SOURCE[0]}" in
  /*/*) _RULING_LIB_DIR="${BASH_SOURCE[0]%/*}" ;;
  */*)  _RULING_LIB_DIR="$PWD/${BASH_SOURCE[0]%/*}" ;;
  *)    _RULING_LIB_DIR="$PWD" ;;
esac

ruling_pending_flag() {  # <roster> -> the session's pending flag, beside it; 1 when it is no roster-<sid>.state
  local f="${1:-}" base dir=.
  base="${f##*/}"
  case "$f" in */*) dir="${f%/*}" ;; esac
  case "$base" in roster-?*.state) printf '%s/ruling-pending-%s' "$dir" "${base#roster-}" ;; *) return 1 ;; esac
}

# One line: line breaks, tabs, `|` and the separator folded, trimmed, at most RULING_TEXT_MAX characters.
ruling_clean() {  # <text> -> the text as a ruling carries it
  local t="${1-}" nl='
'
  t="${t//$nl/ }"; t="${t//$'\r'/ }"; t="${t//$'\t'/ }"; t="${t//|/ }"; t="${t//$RULING_US/ }"
  t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  [ "${#t}" -le "$RULING_TEXT_MAX" ] || t="${t:0:$RULING_TEXT_MAX}"
  printf '%s' "$t"
}

# opinion_read <plan> <sum> -> HELD_*: the newest answer the run holds at <sum>, HELD_ID empty when none, and HELD_KEPT, why
# an objection of it was kept over. It asks nothing, so an approval may read it. 2 unread. No answer takes no answer's
# place, so asking again never lifts an objection.
opinion_read() {
  local got
  HELD_ID="" HELD_ANSWER="" HELD_SECS="" HELD_COST="" HELD_BUILT="" HELD_SEARCHED="" HELD_READ="" HELD_FOLLOWS="" HELD_KEPT="" HELD_REASON='the run could not be read'
  { bionic_need reader.sh reader_events && got="$(reader_events "$1")"; } || return 2
  got="$(printf '%s\n' "$got" | awk -F'|' -v s="$2" "$_LINE_FIELDS_AWK"'
    index($0, "run/v1|ev=opinion|") != 1 || line_kv("sum") != s { next }
    line_kv("answer") == "kept" { if (line_kv("over") == id) why = line_kv("reason"); next }
    line_kv("answer") == "none" && said { next }
    { id = line_kv("id"); why = ""; o = id; said = line_kv("answer") != "none"
      n = split("answer reason secs cost built searched read follows", k, " "); for (i = 1; i <= n; i++) o = o "\037" line_kv(k[i]) }
    END { print o "\037" why }')"
  [ "$got" = "$RULING_US" ] || IFS="$RULING_US" read -r HELD_ID HELD_ANSWER HELD_REASON HELD_SECS HELD_COST HELD_BUILT HELD_SEARCHED HELD_READ HELD_FOLLOWS HELD_KEPT <<< "$got"
}
# opinion_design_reads <plan> -> each read of the design that gave an answer, oldest first, joined by RULING_US:
# <which read> <id> <pass|object> <reason> <why its objection was kept over>; 2 unread.
opinion_design_reads() {
  local got
  { bionic_need reader.sh reader_events && got="$(reader_events "$1")"; } || return 2
  printf '%s\n' "$got" | awk -F'|' "$_LINE_FIELDS_AWK"'
    index($0, "run/v1|ev=opinion|") != 1 || line_kv("form") != "design" || (a = line_kv("answer")) == "none" { next }
    a == "kept" { why[line_kv("over")] = line_kv("reason"); next }
    { id[++n] = line_kv("id"); o[n] = a "\037" line_kv("reason") }
    END { for (i = 1; i <= n; i++) print i "\037" id[i] "\037" o[i] "\037" why[id[i]] }'
}

# One text's second opinion: the answer the run holds at <sum>, else one asked for and logged. <sum> covers the text, the
# question and the model, so a change to any of them is asked about anew; `none` is no answer, so it is never reused.
# rc 1 objected · 2 not read or written · 3 <kept> with no objection held; HELD_REASON says why and the caller words it.
opinion_held() {  # <plan> <sum> <kept> <ask> <its arguments>... -> HELD_*, as opinion_read gives them
  opinion_read "$1" "$2" || return 2
  [ "$HELD_ANSWER" != none ] || HELD_ID="" HELD_ANSWER="" HELD_REASON=""
  if [ -n "$3" ]; then
    [ "$HELD_ANSWER" = object ] || { HELD_REASON='--kept needs an objection to these facts; none is recorded'; return 3; }
    # A call's reason stands in its ruling; a design has none, so it is kept here.
    case "${5-}" in --design*) [ "$3" = "$HELD_KEPT" ] || _opinion_log "$1" "sum=$2" answer=kept "over=$HELD_ID" "reason=$3" form=design || return 2 ;; esac
    HELD_KEPT="$3"
    return 0
  fi
  [ -n "$HELD_ID" ] || { opinion_new "$1" "$2" "${@:4}"; return; }
  [ "$HELD_ANSWER" != object ] || [ -n "$HELD_KEPT" ]
}
# opinion_new <plan> <sum> <ask> <its arguments>... -> HELD_*, asked for and logged whatever is held; 1 objected, 2 not written.
# A design's answer names which read it is and, asked about a change, the read it follows: the newest that gave an answer.
opinion_new() {
  local got model form=""
  HELD_KEPT="" HELD_READ="" HELD_FOLLOWS="" HELD_REASON='no id could be made'
  bionic_need root.sh bionic_id && bionic_id || return 2
  HELD_ID="o$(date +%s)-${BIONIC_ID//./-}"
  case "${4-}" in
    --change) form=change ;;
    --design*) form=design
      got="$(opinion_design_reads "$1")" || { HELD_REASON='the run could not be read'; return 2; }
      IFS="$RULING_US" read -r HELD_READ HELD_FOLLOWS got <<< "${got##*$'\n'}"
      HELD_READ=$((HELD_READ + 1)); [ "$4" = --design-change ] || HELD_FOLLOWS="" ;;
  esac
  if bionic_need opinion.sh "$3"; then got="$("${@:3}")"; else got=$'none\tno opinion library\t0\t-'; fi
  IFS="$RULING_US" read -r HELD_ANSWER HELD_REASON HELD_SECS model HELD_COST HELD_BUILT HELD_SEARCHED <<< "${got//$'\t'/$RULING_US}"
  case "$HELD_ANSWER" in pass|object) ;; *) HELD_ANSWER=none; HELD_REASON="${HELD_REASON:-unreadable answer}" ;; esac
  HELD_REASON="$(ruling_clean "$HELD_REASON")"; HELD_BUILT="$(ruling_clean "$HELD_BUILT")"; HELD_SEARCHED="$(ruling_clean "$HELD_SEARCHED")"
  _opinion_log "$1" "id=$HELD_ID" "sum=$2" "answer=$HELD_ANSWER" "reason=$HELD_REASON" "model=${model:--}" \
    "secs=${HELD_SECS:-0}" ${form:+"form=$form"} ${HELD_READ:+"read=$HELD_READ"} ${HELD_FOLLOWS:+"follows=$HELD_FOLLOWS"} \
    ${HELD_COST:+"cost=$HELD_COST"} ${HELD_BUILT:+"built=$HELD_BUILT"} ${HELD_SEARCHED:+"searched=$HELD_SEARCHED"} \
    || return 2
  [ "$HELD_ANSWER" != object ]
}
# The one writer of an opinion's line, an answer or why one was kept over; HELD_REASON says a write that failed.
_opinion_log() { _ruling_ev "$1" opinion "${@:2}" || { HELD_REASON='the run log could not be written'; return 2; }; }  # <plan> <key=value>...

# The one writer of a design call; rc 1 objected, 2 refused. adds= is the whole minutes it adds, required. A diagnosis
# (by=diagnosis) also names its question and why the last attempt missed the cause, and the second opinion is asked the
# cause with that miss, so it judges whether the decision reaches what the fixes before it did not.
ruling_call() {  # <plan> <writer|-> <text> <key=value>... -> the id
  local plan="${1:-}" w="${2:-}" t kv k cause="" belongs="" adds="" row="" d="" by="" kept="" question="" missed="" rc=0 now sum=0 id asked
  t="$(ruling_clean "${3-}")"
  for kv in "${@:4}"; do
    k="${kv%%=*}"
    case "$k" in
      cause|belongs|adds|row|d|by|kept|question|missed) printf -v "$k" '%s' "$(ruling_clean "${kv#*=}")" ;;
      *) _call_refused "$kv is no fact of a call"; return 2 ;;
    esac
  done
  [ -n "$cause" ] || { _call_refused 'no cause'; rc=2; }
  [ -n "$t" ] || { _call_refused 'no decision'; rc=2; }
  [ -n "$belongs" ] || { _call_refused 'no belongs'; rc=2; }
  case "$adds" in '') _call_refused 'no minutes it adds'; rc=2 ;; *[!0-9]*) _call_refused "$adds is no whole number of minutes"; rc=2 ;; esac
  if [ "$by" = diagnosis ]; then
    { bionic_need proof.sh proof_question_ok && proof_question_ok "$question"; } || { _call_refused 'a diagnosis names its question: evidence, adversarial or structure'; rc=2; }
    [ -n "$missed" ] || { _call_refused 'no missed: why the last attempt missed the cause'; rc=2; }
  elif [ -n "$question$missed" ]; then
    _call_refused "question and missed are a diagnosis's facts"; rc=2
  fi
  [ "$rc" -eq 0 ] || return 2
  asked="$cause${missed:+; the last attempt missed it: $missed}"
  ! bionic_need opinion.sh opinion_sum || sum="$(opinion_sum "$asked" "$t" "$belongs")"
  now="$(date +%s)"
  opinion_held "$plan" "$sum" "$kept" opinion_ask "$asked" "$t" "$belongs" || rc=$?
  case "$rc$HELD_ANSWER" in
    1*) printf 'bionic: the second opinion objects — %s\n%s\n' "$HELD_REASON" \
          "change the call and run again, or keep it with --kept '<why the design it names does not fit>'" >&2
        return 1 ;;
    2*) _call_refused "$HELD_REASON"; return 2 ;;
    3*) printf 'bionic: %s\n' "$HELD_REASON" >&2; return 2 ;;
    0none) printf 'bionic: the second opinion gave no answer (%s); the call is recorded unchallenged and the card lists it\n' \
             "$HELD_REASON" >&2 ;;
  esac
  bionic_need root.sh bionic_id && bionic_id || { _call_refused 'no id could be made'; return 2; }
  id="r${now}-${BIONIC_ID//./-}"
  _ruling_log "$plan" "id=$id" "row=$row" "writer=$w" ${d:+"d=$d"} ${question:+"question=$question"} "recorded=$now" "cause=$cause" \
    "belongs=$belongs" ${missed:+"missed=$missed"} "adds=$adds" "opinion=$HELD_ID" "answer=$HELD_ANSWER" ${kept:+kept=over-objection "fallback=$kept"} ${by:+"by=$by"} "text=$t" \
    || { _call_refused 'the run log could not be written'; return 2; }
  printf '%s' "$id"
}
_call_refused() { printf 'bionic: call refused — %s\n' "$1" >&2; }

# The calls with an id since the plan's approval, from the kept answers, tab-joined; 2 unread.
calls_since() {  # <plan> -> <id> <row> <cause> <decided> <belongs> <answer> <kept|-> <fallback|-> <adds|->
  local log at out
  { bionic_need proof.sh proof_facts_at && bionic_need owed.sh owed_approved_ready && proof_facts_at "${1:-}" 2>/dev/null \
    && at="$(owed_approved_ready)"; } || return 2
  [ -n "$at" ] || return 0
  out="$(_ruling_ones "$1" -v at="$at" "$_ROSTER_CALL_AWK"'(c = ruling_call(at)) != "" { print c }')" || return 2
  [ -z "$out" ] || printf '%s\n' "$out"
}
# Each diagnosis call in recorded order, tab-joined; 2 unread.
diagnoses() {  # <plan> -> <id> <question> <recorded> <cause> <belongs> <missed> <decided> <answer> <adds>
  _ruling_ones "${1:-}" '$1 == "one" && line_kv("by") == "diagnosis" && line_kv("id") != "" {
    printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", line_kv("id"), line_kv("question"), line_kv("recorded") + 0, line_kv("cause"),
      line_kv("belongs"), line_kv("missed"), line_kv("text"), line_kv("answer"), line_kv("adds") }'
}
# ruling_call(at) -> the call line of a kept answer recorded at or after <at>, else "".
# _ruling_ones <plan> [awk options] <program> -> it over the reader's `one|of=ruling` records, in recorded order; 2 unread
_ruling_ones() {
  local log
  bionic_need reader.sh reader_filter || return 2
  log="$(reader_log "$1" 2>/dev/null)" || return 0
  ( set -o pipefail
    reader_filter "$log" ruling both '$1 == "ruling" { $0 = "one|of=" $0 }
      $1 == "one" && line_kv("of") == "ruling" && line_kv("id") != "" { print line_kv("recorded") + 0 "\t" $0 }' \
      | LC_ALL=C sort -s -t "$(printf '\t')" -k1,1n | cut -f2- | awk -F'|' "${@:2:$#-2}" "$_LINE_FIELDS_AWK${!#}" )
}
_ROSTER_CALL_AWK='function ruling_call(at) {
  if ($1 != "one" || line_kv("of") != "ruling" || line_kv("id") == "" || line_kv("cause") == "" \
    || line_kv("recorded") !~ /^[0-9]+$/ || line_kv("recorded") + 0 < at + 0) return ""
  return sprintf("%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s", line_kv("id"), line_kv("row"), line_kv("cause"), line_kv("text"), line_kv("belongs"),
    (line_kv("answer") != "" ? line_kv("answer") : "-"), (line_kv("kept") != "" ? line_kv("kept") : "-"), (line_kv("fallback") != "" ? line_kv("fallback") : "-"),
    (line_kv("adds") != "" ? line_kv("adds") : "-")) }
'

ruling_grant() {  # <roster> <writer> files=<a,b> [why=<reason>] -> the id, never judged; the reason rides in the text
  local f="${1:-}" w="${2:-}" kv files="" why="" now id
  for kv in "${@:3}"; do
    case "$kv" in files=*) files="$(ruling_clean "${kv#*=}")" ;; why=*) why="$(ruling_clean "${kv#*=}")" ;; *) return 1 ;; esac
  done
  [ -n "$files" ] && _ruling_writer "$f" "$w" || return 1
  now="$(date +%s)"
  bionic_need root.sh bionic_id && bionic_id || return 1
  id="r${now}-${BIONIC_ID//./-}"
  _ruling_put "$f" "$w" "id=$id" "recorded=$now" "files=$files" by=grant "text=granted: files $files${why:+; why: $why}" || return 1
  _ruling_raise "$f" "$w"
  printf '%s' "$id"
}

# A message to a writer is its ruling, written unjudged: a second opinion takes longer than the hook that calls this may.
# A writer whose turn has ended reads the message as its next turn, so the ruling is stamped read at once; one still
# working reads a message only when its turn ends, so its ruling stays unread for the push on its next tool result.
ruling_message() {  # <roster> <writer> <text> -> the id; 3 no writer or run, 1 not written
  local f="${1:-}" w="${2:-}" now id
  _ruling_writer "$f" "$w" || return 3
  now="$(date +%s)"
  bionic_need root.sh bionic_id && bionic_id || return 1
  id="r${now}-${BIONIC_ID//./-}"
  _ruling_put "$f" "$w" "id=$id" "recorded=$now" by=message "text=$(ruling_clean "${3-}")" || return 3
  _ruling_raise "$f" "$w"
  if roster_turn_ends "$f" | awk -F'\t' -v w="$w" '$1 == w { f = 1 } END { exit !f }'; then
    ruling_stamp "$f" "$id" "$w" "shown=$now" shown-by=message || return 1
  fi
  printf '%s' "$id"
}

ruling_record() {  # <roster> <writer> <text> <key=value>... -> the id; 3 no writer or run
  local f="${1:-}" w="${2:-}" id
  _ruling_writer "$f" "$w" || return 3
  _ruling_run "$f" "$w"
  [ -n "$_RULING_PLAN" ] || return 3
  id="$(ruling_call "$_RULING_PLAN" "$w" "${3-}" "row=$_RULING_ROW" "${@:4}")" || return
  _ruling_raise "$f" "$w"
  printf '%s' "$id"
}

_ruling_writer() { case "${2:-}" in ''|*'|'*|*[[:space:]]*) return 1 ;; esac; [ -f "${1:-}" ] && [ ! -L "$1" ]; }
_ruling_raise() {  # <roster> <writer>: the pending flag of each roster holding the writer
  local r flag
  for r in "${1%/*}"/roster-*.state; do
    [ "$r" = "$1" ] || /usr/bin/grep '^roster-state/' "$r" 2>/dev/null | /usr/bin/grep -F "|name=${2}|" >/dev/null || continue
    flag="$(ruling_pending_flag "$r")" && : >> "$flag" 2>/dev/null
  done
  return 0
}

# The plan and row of the writer's last row naming a plan, else the roster's, else the session's bound plan.
_ruling_run() {  # <roster> <writer> -> _RULING_PLAN, _RULING_ROW
  local f="$1" sid
  _RULING_PLAN=""; _RULING_ROW=""
  IFS="$RULING_US" read -r _RULING_PLAN _RULING_ROW <<RULING_RUN
$(awk -v w="$2" -v us="$RULING_US" "$_ROSTER_OPEN_AWK"'
    index($0, "roster-state/") != 1 { next }
    { p = _roster_kv($0, "plan"); if (p == "" || p == "none") next; any = p }
    _roster_kv($0, "name") == w { mine = p; if (_roster_kv($0, "row") != "") row = _roster_kv($0, "row") }
    END { print (mine != "" ? mine : any) us row }' "$f" 2>/dev/null)
RULING_RUN
  [ -z "$_RULING_PLAN" ] || return 0
  sid="${f##*/roster-}"; sid="${sid%.state}"
  bionic_need run.sh session_plan
  case "$f" in */.bionic/tmp/roster-?*.state) _RULING_PLAN="$(session_plan "${f%/.bionic/tmp/*}" "$sid" 2>/dev/null)" ;; esac
}

# 0 written; 1 the writer belongs to no run, or the append failed.
_ruling_put() {  # <roster> <writer> id=<id> <key=value>...
  local f="$1" w="$2"
  shift 2
  _ruling_run "$f" "$w"
  [ -n "$_RULING_PLAN" ] || return 1
  _ruling_log "$_RULING_PLAN" "$1" "row=$_RULING_ROW" "writer=$w" "${@:2}"
}

_ruling_log() { _ruling_ev "$1" ruling "${@:2}"; }
_ruling_ev() {  # <plan> <event type> <key=value>...
  bionic_need log.sh log_append || return 1
  bionic_need reader.sh reader_log || return 1
  RUN_LOG="$(reader_log "$1" 2>/dev/null)" || return 1
  RUN_LOG="$RUN_LOG" log_append "${@:2}"
}

# A `shown=` stamp settles the flag and closes the page.
ruling_stamp() {  # <roster> <id> <writer> <key=value>...
  local f="${1:-}" id="${2:-}" w="${3:-}" line kv
  local -a kvs=()
  line="ruling/v1|id=${id}|writer=${w}"
  shift 3
  for kv in "$@"; do line="${line}|${kv//|/ }"; kvs+=("${kv//|/ }"); done
  { [ -f "$f" ] && [ ! -L "$f" ]; } || return 1
  _ruling_put "$f" "$w" "id=$id" "${kvs[@]}" || { [ -z "$_RULING_PLAN" ] && printf '%s\n' "$line" >> "$f"; } || return 1
  case "$line" in *'|shown='*) ruling_flag_settle "$f"; ruling_page_close "$f" "$id" ;; esac
  return 0
}

# The backstop's `ruling:<id>` page closes when the ruling is shown, found through lib/owed.sh `owed_list`.
ruling_page_close() {  # <roster> <id>
  local f="${1:-}" base sid root
  case "$f" in */.bionic/tmp/roster-?*.state) ;; *) return 0 ;; esac
  base="${f##*/}"; sid="${base#roster-}"; sid="${sid%.state}"; root="${f%/.bionic/tmp/*}"
  bionic_need owed.sh owed_close || return 0
  [ -n "$(OWED_ROOT="$root" OWED_SID="$sid" owed_list 2>/dev/null | cut -f1 | /usr/bin/grep -xF "ruling:${2:-}")" ] || return 0
  OWED_ROOT="$root" OWED_SID="$sid" owed_close "ruling:$2" "ruling read" >/dev/null 2>&1
  return 0
}

# Down, read, up when a ruling is pending, so a ruling appended meanwhile keeps its flag.
ruling_flag_settle() {  # <roster>
  local flag
  flag="$(ruling_pending_flag "${1:-}")" || return 0
  rm -f "$flag" 2>/dev/null
  ruling_fold "$1" | awk -F"$RULING_US" '$4 == "" && $6 == "" { found = 1 } END { exit !found }' \
    && : >> "$flag" 2>/dev/null
  return 0
}

# One line per ruling in recorded order, joined by RULING_US:
#   <id> <writer> <recorded> <pushed> <call> <shown> <by> <text>
# The roster's own lines first, then each run its rows name and its session's bound run.
ruling_fold() {  # <roster> [<writer>]
  local f="${1:-}" p
  { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || return 0
  {
    cat "$f"
    _ruling_run "$f" ""
    { awk -v us="$RULING_US" "$_ROSTER_OPEN_AWK"'
        index($0, "roster-state/") == 1 { p = _roster_kv($0, "plan"); if (p != "" && p != "none") print p }' "$f"
      printf '%s\n' "$_RULING_PLAN"; } | awk 'NF && !seen[$0]++' | while IFS= read -r p; do
      _ruling_ones "$p" '$1 == "one" && line_kv("of") == "ruling" && line_kv("id") != "" {
        i = "ruling/v1|id=" line_kv("id")
        if (line_kv("recorded") != "") print i "|writer=" line_kv("writer") "|recorded=" line_kv("recorded") "|text=" line_kv("text")
        if (line_kv("pushed") != "") print i "|pushed=" line_kv("pushed") "|call=" line_kv("call")
        if (line_kv("shown") != "") print i "|shown=" line_kv("shown") "|shown-by=" line_kv("shown-by") }' 2>/dev/null
    done
  } | awk -F'|' -v want="${2:-}" -v us="$RULING_US" "$_LINE_FIELDS_AWK"'
    index($0, "ruling/v1|") != 1 { next }
    { id = line_kv("id"); if (id == "") next }
    line_kv("recorded") != "" { if (!(id in W) && line_kv("writer") != "-") { W[id] = line_kv("writer"); R[id] = line_kv("recorded"); T[id] = line_kv("text"); order[++n] = id }; next }
    { p = line_kv("pushed"); if (p != "" && !(id in P)) { P[id] = p; C[id] = line_kv("call") }
      s = line_kv("shown");  if (s != "" && !(id in S)) { S[id] = s; B[id] = line_kv("shown-by") } }
    END {
      for (i = 1; i <= n; i++) {
        id = order[i]
        if (want != "" && W[id] != want) continue
        print id us W[id] us R[id] us P[id] us C[id] us S[id] us B[id] us T[id]
      }
    }' 2>/dev/null
}

# A predecessor's `ruling/v1` lines of <writer> written into the writer's run; a line written twice reads as one.
ruling_adopt() {  # <predecessor roster> <own roster> <writer>
  local from="${1:-}" own="${2:-}" w="${3:-}" l id
  local -a kvs
  [ -n "$w" ] || return 0
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    id="${l#ruling/v1|id=}"; id="${id%%|*}"
    l="${l#ruling/v1|id=*|writer=${w}}"; l="${l#|}"
    kvs=(); IFS='|' read -r -a kvs <<< "$l"
    _ruling_put "$own" "$w" "id=$id" "${kvs[@]}" || return 1
  done <<RULING_ADOPT
$(/usr/bin/grep -F "|writer=${w}|" "$from" 2>/dev/null | /usr/bin/grep '^ruling/v1|id=')
RULING_ADOPT
  ruling_flag_settle "$own"
}

ruling_render() {  # <id> <text> -> one line
  printf 'bionic ruling %s from the orchestrator (binding): %s' "${1:-}" "${2:-}"
}

# 0 when this call's `pushed=` stamp came first.
ruling_push_claim() {  # <roster> <id> <writer> <call>
  local first
  [ -n "${4:-}" ] || return 1
  ruling_stamp "${1:-}" "${2:-}" "${3:-}" "pushed=$(date +%s)" "call=$4" || return 1
  first="$(ruling_fold "$1" "$3" | awk -F"$RULING_US" -v id="$2" '$1 == id { print $5; exit }')"
  [ "$first" = "$4" ]
}

# The guard's read: unshown rulings stamped shown and printed; the refusal that prints them is the reading.
ruling_take_unread() {  # <roster> <writer> <by> -> the rendered rulings
  _ruling_unread "${1:-}" "${2:-}" "${3:-}"
}

# The Patrol's read: nothing stamped, since nobody reads what the backstop prints.
ruling_unread() {  # <roster> <writer> -> the rendered rulings
  _ruling_unread "${1:-}" "${2:-}" ""
}

_ruling_unread() {  # <roster> <writer> <by, or empty: stamp nothing>
  local f="$1" w="$2" by="$3" now id wr rec p c s b t
  [ -n "$w" ] || return 0
  now="$(date +%s)"
  while IFS="$RULING_US" read -r id wr rec p c s b t; do
    [ -n "$id" ] && [ -z "$s" ] || continue
    [ -z "$by" ] || ruling_stamp "$f" "$id" "$w" "shown=$now" "shown-by=$by" || continue
    ruling_render "$id" "$t"; printf '\n'
  done <<RULING_FOLD
$(ruling_fold "$f" "$w")
RULING_FOLD
  return 0
}

# The wall's refusal stages `fold_block` and returns 2, or returns 0 silently; it reads no payload.

ruling_unread_refusal() {  # <writer> <rendered unread rulings> -> 0 nothing · 2 block
  [ -n "${2:-}" ] || return 0
  fold_block exit2 commit "an orchestrator ruling for you is unread" "read it below, commit again" \
    "${1:-this writer}, shown now:
$2"
  return 2
}
