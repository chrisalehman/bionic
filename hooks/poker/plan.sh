# shellcheck shell=bash
# hooks/poker/plan.sh — the plan verbs: amend, task-add, brief, start, release-approval, reply, order, check-from
# and promote. A part of hooks/session-poker.sh, which sets every global and loads it: functions only.

bionic_need english.sh english_plural

# lib/brief.sh `brief_contract`, the one reader of a brief's lines, reads what `amend` and `task-add` are given, so a
# value is recorded as a dispatch carrying it would record it. Loaded on first use: the tick needs none of it.
# poker_fold_ask <var> <verb and arguments to run again> <plan> <reader question's function> [args] -> <var> set to the
# question's answer over the run's facts, its own no (exit 1) an answer. A failed fold is the verb's refusal, exit 2
# and nothing written: a page drawn over no facts reads as a run with none.
poker_fold_ask() {
  local _pfa_v="$1" _pfa_run="$2" _pfa_a _pfa_rc=0; shift 2
  _pfa_a="$(_proof_ask "$1" "$2" "$1" "${@:3}")" || _pfa_rc=$?
  [ "$_pfa_rc" -lt 2 ] || poker_fold_unread "$_pfa_run"
  printf -v "$_pfa_v" '%s' "$_pfa_a"
}
# poker_say_notes <reason> <units_judged lines>: each note said; past three, the first and a count of the rest.
poker_say_notes() {
  local _psn_n _psn_t _psn_i=0
  _psn_n="$(printf '%s\n' "$2" | sed -n 's/^note\t//p' | /usr/bin/grep -c .)"
  while IFS= read -r _psn_t; do
    _psn_i=$((_psn_i + 1))
    if [ "$_psn_n" -le 3 ] || [ "$_psn_i" -eq 1 ]; then say "note — $1: $_psn_t"; fi
  done < <(printf '%s\n' "$2" | sed -n 's/^note\t//p')
  [ "$_psn_n" -le 3 ] || say "note — $((_psn_n - 1)) more faults the same way, $1."
}
# run_calls <plan> <project root> <until> [<units_growth lines>] -> the hand-holds line over the window from the plan's approval
# to <until>, then the calls the release approval prints: a `call` fact per call, amendment and raise of the person's, with its
# minutes (its event's, else its row's size, else "-"), an amendment's words those its ask's close holds; then an
# `overrun`, `waiver`, `instruction` or `repeat` line per overrun, waiver, standing instruction and repeat of the person's, then
# run_weighed's. A fact written after <until> is not read; 2 when the run's facts cannot be read.
run_calls() {
  local plan="$1" root="$2" until="$3" since hh calls="" callp="" ruled a growth
  bionic_need proof.sh _proof_ask && bionic_need worktree.sh _wt_proofs_path && bionic_need units.sh units_growth \
    && bionic_need plan-read.sh plan_row_minutes || return 2
  a="$(hand_holds_window "$plan")" || return 2
  IFS=$'\t' read -r since _ _ <<< "$a"; [ "${since:--}" != - ] || since=""
  hh="$(hand_holds_report "$(_wt_proofs_path "$root" "$plan")" "$root" "$plan" ${since:+--since "$since"} --until "$until" --calls)" \
    || return 2
  case "$hh" in *$'\n'*) calls="${hh#*$'\n'}"; hh="${hh%%$'\n'*}" ;; esac
  if [ -n "$calls" ]; then
    a="$(_proof_ask "$plan" reader_q_reviews "$plan")"; [ $? -lt 2 ] || return 2
    callp="$(printf '%s\n' "$a" | awk -F'|' -v u="$until" "$_LINE_FIELDS_AWK"'line_kv("ev") == "proof" && line_kv("question") == "structure" && line_kv("at") <= u { c = line_kv("calls") } END { print c }')"
  fi
  ruled="$(_proof_ask "$plan" _run_ruled "$plan")"; [ $? -lt 2 ] || return 2
  if [ $# -ge 4 ]; then growth="$4"; else growth="$(units_growth "$plan" 2>/dev/null)"; fi
  printf '%s\n' "$hh"
  printf '%s\n' "$ruled" | RC="$calls" RO="$(printf '%s\n' "$growth" | awk -F'\t' '$2 == "added" { print $1 "\t" $3 "\t" $4 }')" RM="$(plan_row_minutes "$plan" 2>/dev/null)" awk -F'|' -v p="$callp" -v u="$until" "$_READER_AWK$_PLAN_RAISE_AWK"'
    function call(s, j, w, y, a, m) { printf "call\t%s\t%s\t%s\t%s\t%s\t%s\n", s, j, w, y, a, m }
    function mins(x) { return (x ~ /^[0-9]+$/) ? x : "-" }
    function row_mins(r) { return (r in SZ) ? SZ[r] : "-" }
    function rows_mins(l,   n, A, i, t) { n = split(l, A, ","); for (i = 1; i <= n; i++) { if (!(A[i] in SZ)) return "-"; t += SZ[A[i]] } return t + 0 }
    function row_of(r) { return (r == "-") ? "" : r }
    BEGIN { n = split(ENVIRON["RM"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") == 2) SZ[f[1]] = f[2] }
    ev() == "born" && line_kv("reason") == "own" { ANY[line_kv("row")] = 1 }
    (t = line_kv("at")) != "" && t > u { next }
    ev() == "overrun" { r = row_of(line_kv("row")); printf "overrun\t%s\t%s\t%s\t%s\n", line_kv("budget"), line_kv("n"), line_kv("amount"), (r == "" ? "no row" : "row " r) }
    ev() == "waiver" { r = line_kv("ac"); if (r == "") r = "the " line_kv("question") " review at " substr(line_kv("head"), 1, 8)
      printf "waiver\t%s\t%s: %s%s\n", r, line_kv("by"), line_kv("why"), line_kv("said") }
    ev() == "instruct" { o = o "instruction\t" line_kv("id") "\t" line_kv("said") "\n" }
    ev() == "raise" { w = raise_of() " " line_kv("from") " to " line_kv("to"); r = row_of(line_kv("row"))
      if (line_kv("by") == "orchestrator") call("raise", (r == "" ? "no row" : r), w, line_kv("why"), "-", mins(line_kv("adds")))
      else call("person-raise", w (r == "" ? "" : ", row " r), "-", line_kv("by") " raised it: \"" line_kv("said") "\"", "-", mins(line_kv("adds"))) }
    ev() == "repeat" { j = "at " substr(line_kv("head"), 1, 8); w = "a full run again, past " substr(line_kv("from"), 1, 8)
      if (line_kv("by") == "orchestrator") call("repeat", j, w, line_kv("why"), "-", mins(line_kv("adds")))
      else o = o "repeat\t" j ": " w "\t" line_kv("by") ": " line_kv("why") "\n" }
    ev() == "born" && line_kv("reason") == "own" && !((r = line_kv("row")) in OWN) { OWN[r] = 1; oo[++no] = r }
    ev() == "born" && (r = line_kv("row")) != "" && line_kv("judged") != "" && !(r in J) { J[r] = line_kv("judged"); jo[++nj] = r }
    ev() == "ruling" && line_kv("id") != "" && line_kv("by") != "" { by[line_kv("id")] = line_kv("by") }
    ev() == "ruling" && line_kv("by") == "diagnosis" { DQ[line_kv("id")] = line_kv("question"); DM[line_kv("id")] = line_kv("missed") }
    ev() == "ruling" && line_kv("by") == "task-add" && (r = line_kv("row")) != "" && line_kv("cause") != "" { BC[r] = line_kv("cause"); BT[r] = line_kv("text"); BA[r] = line_kv("adds") }
    ev() == "ask" { TY[line_kv("message")] = line_kv("typed") }
    ev() == "approval" && line_kv("via") == "amend" { w = ""; if ((s = TY[line_kv("message")]) == "") s = line_kv("said")
      split("added changed dropped allowances", F, " ")
      for (i = 1; i <= 4; i++) if ((v = line_kv(F[i])) != "") { gsub(/,/, ", ", v); w = w (w == "" ? "" : "; ") (i == 4 ? "allowances added " : F[i] " ") v }
      call("amend", (w == "" ? "the plan'"'"'s text alone" : w), "-", line_kv("by") " approved it: \"" s "\"", "-", rows_mins(line_kv("added"))) }
    END {
      n = split(p, A, ","); for (i = 1; i <= n; i++) { split(A[i], b, ":"); rv[b[1]] = b[2] }
      n = split(ENVIRON["RC"], L, "\n")
      for (i = 1; i <= n; i++) { if (split(L[i], f, "\t") < 8 || by[f[1]] == "task-add") continue
        a = "opinion " (f[6] == "-" ? "not asked" : f[6]) (f[7] != "-" ? " · kept " f[7] " · fallback " f[8] : "")
        if (by[f[1]] == "fourth-fix") call("fourth-fix", f[2], f[4], f[3], a, mins(f[9]))
        else if (by[f[1]] == "diagnosis") call("diagnosis", f[1] ", " DQ[f[1]], f[4], f[3] "; the last attempt missed it: " DM[f[1]], a " · review " (f[1] in rv ? rv[f[1]] : "unanswered"), mins(f[9]))
        else call("design", f[1] (row_of(f[2]) != "" ? ", row " f[2] : ""), f[4], f[3], a " · review " (f[1] in rv ? rv[f[1]] : "unanswered"), mins(f[9])) }
      n = split(ENVIRON["RO"], L, "\n")
      for (i = 1; i <= n; i++) if (split(L[i], f, "\t") == 3) { CL[f[1]] = f[3]; CA[f[1]] = f[2]; if (f[3] == "own") ro[++nr] = f[1] }
      # An own birth of a row the plan no longer holds is still a call made.
      for (i = 1; i <= no; i++) if (!(oo[i] in CL)) ro[++nr] = oo[i]
      for (i = 1; i <= nr; i++) { r = ro[i]; c = (BC[r] != "") ? BC[r] : CA[r]; sub(/ · .*/, "", c)
        if (r in OWN) call("born", r ", born on its own call", BT[r], c, "-", (mins(BA[r]) != "-" ? BA[r] : row_mins(r)))
        else if (!(r in ANY)) call("born", r ", added to the plan after its approval", "-", c, "-", row_mins(r)) }
      for (i = 1; i <= nj; i++) call("born", jo[i] ", born of a finding the fix policy leaves out", "-", J[jo[i]], "-", row_mins(jo[i]))
      printf "%s", o }'
  run_weighed "$plan" "$root" "$until"
}
# run_weighed <plan> <project root> <until> -> a `weighed` line per cause called to ship, then per cause called to fix: the
# cause, its rating, its sentence, who meets it, the call, whose and why, the least a fix cost then, and the command that turns
# round a call that stands. A cause two reads registered is listed once, by its newest id; one whose call no longer stands is
# not. 2 unread.
run_weighed() (
  set -o pipefail
  bionic_need owed.sh owed_findings_said && st="$(owed_findings_said "$1" "$2")" && _proof_restated_load "$1" "$2" || return 2
  docs="$(docs_root "$2")"; _proof_heads "$docs"
  { printf '%s\n\034\n' "$_PROOF_REVIEWS" "$_PROOF_RESTATED" "$st"
    PROOF_AT="$_PROOF_AT" proof_findings_each ${_PROOF_RECS[@]+"${_PROOF_RECS[@]}"}; printf '\034\n'
    reader_kinds "$(reader_log "$1")" finding 1; } | awk -F'|' -v d="$docs/" -v u="$3" "$_READER_AWK"'
    function newest(i,   k) { while ((i in N) && k++ < 32) i = N[i]; return i }
    function plain(w) { gsub(/\\"/, "\"", w); gsub(/\\\\/, "\\", w); return w }
    function cost(   i, k, v, s, w, t, a, b) {
      k = split(line_kv("shared"), a, " "); for (i = 1; i <= k; i++) { v = index(a[i], ":"); b[substr(a[i], 1, v - 1)] = " owed already by " substr(a[i], v + 1) }
      for (i = 1; i <= 3; i++) if ((v = line_kv(P[i])) != "") { if (v ~ /^[0-9]+$/) { t += v; s = 1; v = v " s" b[P[i]] }
        w = w (w == "" ? "" : ", ") L[i] " " (v == "none" ? "not taken yet" : v == "unread" ? "not read" : v) }
      return w == "" ? "what a fix cost is not recorded" : "a fix costs " (s ? "at least " t " s: " : "what is not known: ") w }
    BEGIN { split("check run read", P, " "); split("merge check,whole run,read", L, ",") }
    $0 == "\034" { part++; next }
    part < 4 { split($0, f, part == 2 ? " " : "\t") }
    !part { if (f[1] ~ /^[RP]$/) Q[f[2]] = f[f[1] == "R" ? 7 : 4]; next }
    part == 1 { if (f[2] != "") N[f[2]] = f[1]; next }
    part == 2 { S[f[1]] = f[4]; next }
    part == 3 { r = substr(f[1], length(d) + 1); i = r "#" f[2]; R[i] = f[3]; K[i] = Q[r] "|" f[7]; T[i] = f[8] == "" ? f[7] : f[8]; W[i] = f[12]; next }
    line_kv("at") > u { next }
    { i = newest(line_kv("ref")); c = line_kv("to"); sub(/^deferred$/, "defer", c); if ((w = line_kv("stated")) != "") T[i] = plain(w)
      # A sentence given again repeats where the cause stands, and is no call.
      if (c !~ /^(fix|defer)$/ || (w = plain(line_kv("why"))) == "" && line_kv("severity") == "" && C[i] == c) next
      if (!(i in C)) o[++n] = i
      b = line_kv("by"); C[i] = c; Y[i] = (b == "" || b == "orchestrator" ? "the run\047s" : "your") " call: " (c == "fix" ? "fix it first" : "ship it as a known limit")
      B[i] = " — because " (w == "" ? "no reason was recorded" : w); G[i] = cost() }
    END { for (j = 1; j <= n; j++) { i = o[j]; c = C[i]; s = S[i]; if (s ~ /^(unweighed|asked)$/ || (i in K) && z[K[i], c]++) continue
        l = "weighed\t" i "\t" R[i] "\t" T[i] "\t" (W[i] ~ /^-?$/ ? "" : "met by: " W[i]) "\t" Y[i] (s == c ? "" : " (" (s == "" ? "settled since" : s) ")") B[i] "\t" G[i]
        if (s == c) l = l "\tto turn it round: session-poker.sh finding-move " i " " (c == "fix" ? "defer" : "fix") " --why \047<why>\047 --starter person"
        if (c == "fix") x = x l "\n"; else printf "%s\n", l }
      printf "%s", x }' || return 2
)
_run_ruled() {  # <plan> -> the facts the calls are drawn from, the asks' typed closes, then the amendments
  _reader_of "$1" overrun; reader_q_instructions "$1" undisposed
  _reader_of "$1" waiver,raise,repeat,born,ruling
  # One read of the log: the amendments are held to the end, so each follows any close that holds its words.
  reader_kinds "$(reader_log "$1")" ask,approval 'line_kv("ev") == "ask" { if (line_kv("typed") != "") print; next }
    line_kv("key") == "step3" && line_kv("via") == "amend" { A[++n] = $0 } END { for (i = 1; i <= n; i++) print A[i] }'
}

# run_counts <plan> <project root> [<instant> [<calls> [<units_growth lines>]]] -> the counts over the facts written by <instant>, else now:
# `run: tasks=<n> landed=<n>[ dropped=<n>] planned=<n> added=<n> · full-runs=<n> · criteria=<n> met=<n> waived=<n>[ yours=<n>
# yours-met=<n> yours-waived=<n>] · calls=<n>` and each sort's `<sort>=<n>`, in name order. A criterion only the person can
# approve counts under yours alone. The tasks are the plan's rows as they stand, added those `units_growth` reads
# added; the log is cut there before the fold, so a fact given again later leaves the earlier one standing. A full run is
# a `follow` event with a result; a waived or a refuted criterion is never met; the calls are run_calls's at
# <instant>, which a caller holding them passes, as it passes the growth it read. 2 unread.
run_counts() {
  local plan="$1" root="$2" on="${3:-}" ev cut facts cells calls rc growth
  bionic_need proof.sh _proof_ask && bionic_need units.sh units_growth || return 2
  [ -n "$on" ] || on="$(iso_now)"
  ev="$(reader_events "$plan")" || return 2
  cut="$(printf '%s\n' "$ev" | awk -F'|' -v t="$on" "$_LINE_FIELDS_AWK"'(a = line_kv("at")) == "" || a <= t')"
  if [ "$cut" = "$ev" ]; then facts="$(_proof_ask "$plan" reader_facts "$plan")"
  else facts="$(reader_events() { printf '%s\n' "$cut"; }; reader_facts "$plan")"; fi || return 2
  cells="$(reader_facts() { printf '%s\n' "$facts"; }; reader_cells "$plan")"; rc=$?; [ "$rc" -le 1 ] || return 2
  if [ $# -ge 5 ]; then growth="$5"; else growth="$(units_growth "$plan" 2>/dev/null)"; fi
  if [ $# -ge 4 ]; then calls="$4"; else calls="$(run_calls "$plan" "$root" "$on" "$growth")" || return 2; fi
  printf '%s\n' "$facts" | UNITS="$(units_rows "$plan" 2>/dev/null)" ROWS="$growth" CELLS="$cells" CALLS="$calls" awk -F'|' "$_READER_AWK$_READER_DROP_AWK"'
    BEGIN {
      n = split(ENVIRON["UNITS"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") >= 10) { t++; row[f[1]] = 1 }
      n = split(ENVIRON["ROWS"], L, "\n"); for (i = 1; i <= n; i++) { split(L[i], f, "\t"); if (f[2] == "added") ad++ }
      n = split(ENVIRON["CELLS"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\037") >= 4) { y = (f[4] == "T4"); nc[y]++; if (f[3] == "waiver") w[y]++; else if (f[2] == "discharged") m[y]++ }
      n = split(ENVIRON["CALLS"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") >= 2 && f[1] == "call") { k++; if (!(f[2] in s)) o[++ns] = f[2]; s[f[2]]++ }
    }
    (e = line_kv("ev")) == "published" && ((r = line_kv("row")) in row) && !(r in ld) { ld[r] = 1; nl++ }
    e == "follow" && (line_kv("result") == "red" || line_kv("result") == "green") { fr++ }
    END {
      for (i = 2; i <= ns; i++) { x = o[i]; for (j = i - 1; j >= 1 && o[j] > x; j--) o[j + 1] = o[j]; o[j + 1] = x }
      for (r in row) if (dropped(r)) nd++
      printf "run: tasks=%d landed=%d%s planned=%d added=%d · full-runs=%d · criteria=%d met=%d waived=%d%s · calls=%d", t, nl, (nd ? " dropped=" nd : ""), t - ad, ad, fr, nc[0], m[0], w[0],
        (nc[1] ? sprintf(" yours=%d yours-met=%d yours-waived=%d", nc[1], m[1], w[1]) : ""), k
      for (i = 1; i <= ns; i++) printf " %s=%d", o[i], s[o[i]]
      printf "\n" }'
}

# release_figures <plan> <project root> <head> <instant> -> the entry's measured figures, a line each: `figure: <label> ·
# 2.12.0 <was> · now <now>`, `-` for a figure that cannot be read. The six the tool measures come first: the follower's
# newest green result at or before <instant> (lib/past.sh `past_whole`) gives the run's seconds and the files', and the
# files over 300 from the `.sec` file beside the log; the tests' characters are counted at <head>; the alerts answered
# are the `answer` and `width` events; the time runs from the newest queue landing of a row born in the run to the first
# `ready` of a release row after it, to <instant> while none stands, `none` when no such row landed. The one-off figures
# follow, a line of the record's `figures.tsv` each (label, 2.12.0's, this release's, tab-separated). 2 when the log
# cannot be read.
release_figures() {
  local plan="$1" root="$2" head="$3" on="$4" ev log sec wall over t n s tsv
  bionic_need past.sh past_whole && bionic_need line.sh _line_release_rows || return 2
  ev="$(reader_q_log "$plan" --ev answer,width,published,born,ready 2>/dev/null)" || return 2
  ev="$(printf '%s\n' "$ev" | awk -F'|' -v t="$on" "$_LINE_FIELDS_AWK"'(a = line_kv("at")) == "" || a <= t')"
  log="$(past_whole "$plan" "$on" 2>/dev/null)" || return 2
  sec="${log%.log}.sec"
  wall="$(past_wall "$log")" || wall=""
  over="$(awk -F'\t' '$2 ~ /^[0-9]+$/ { m = 1; if ($2 > 300) n++ } END { if (m) print n + 0 }' "$sec" 2>/dev/null)"
  t="$(git -C "$root" grep -h -I -e '' "$head" -- 'tests/*.sh' 2>/dev/null | LC_ALL=C tr -d '[:space:]' | wc -c | tr -d ' ')"
  n="$(printf '%s\n' "$ev" | awk -F'|' "$_LINE_FIELDS_AWK"'line_kv("ev") == "answer" || line_kv("ev") == "width" { n++ } END { print n + 0 }')"
  s="$(printf '%s\n' "$ev" | RR="$(_line_release_rows "$plan")" awk -F'|' -v on="$on" "$_TIME_ISO_AWK$_LINE_FIELDS_AWK"'
    BEGIN { n = split(ENVIRON["RR"], L, "\n"); for (i = 1; i <= n; i++) R[L[i]] = 1 }
    { e = line_kv("ev"); r = line_kv("row"); a = line_kv("at") }
    e == "born" && r != "" { B[r] = 1 }
    e == "published" && line_kv("kind") == "queue" && r != "" { P[r] = a }
    e == "ready" && (r in R) { D[++nd] = a }
    END { for (r in P) if ((r in B) && !(r in R) && P[r] > lf) lf = P[r]
      if (lf == "") { print "none"; exit }
      for (i = 1; i <= nd; i++) if (D[i] > lf) { on = D[i]; break }
      print iso2epoch(on) - iso2epoch(lf) }')"
  printf 'figure: %s · 2.12.0 %s · now %s\n' run-seconds 1846 "${wall%% *}" file-seconds 21088 "${wall##* }" \
    files-over-300 25 "$over" tests-characters 3683271 "$([ "${t:-0}" -gt 0 ] && echo "$t")" alerts-answered 43 "$n" \
    fix-to-ready-seconds 1163 "$s" | sed 's/now $/now -/'
  tsv="$(reader_record "$plan" 2>/dev/null)/figures.tsv"
  [ ! -f "$tsv" ] || awk -F'\t' '$1 != "" { printf "figure: %s · 2.12.0 %s · now %s\n", $1, ($2 == "" ? "-" : $2), ($3 == "" ? "-" : $3) }' "$tsv"
}

poker_unkept() {
  bionic_need plan-read.sh budget_unkept; die "REFUSED — $(budget_unkept "$1" "$2" "nothing was written") Fix: $BUDGET_WAY_BACK"
  exit 1
}

# poker_additions_judged <files lines> -> rc 0, or rc 1 with POKER_BRIEF_WORDS one line per `--files+` value the
# brief reader reads no path from, named as typed.
poker_additions_judged() {
  local v
  POKER_BRIEF_WORDS=""
  while IFS= read -r v; do
    [ -n "$v" ] || continue
    [ -n "$(brief_field "$(brief_contract "Files: $v")" files)" ] \
      || POKER_BRIEF_WORDS="${POKER_BRIEF_WORDS}  Files: $(clean "$v") — not a path"$'\n'
  done <<< "$1"
  [ -z "$POKER_BRIEF_WORDS" ]
}

# born_floor_backing <plan> <suite> -> BFB_OF (`break@<12-hex>`, `regression`) and rc 0 when a red the machine recorded
# backs a floor-born marker for <suite>; rc 1 otherwise, with BFB_OWED and BFB_UNITS set for the refusal. Asked in order:
# an owed break of the unit, which the follower writes for each file its red run names, BFB_ROWS the merge's rows; then
# the newest regression proof, which a red run made by hand leaves owing the suite.
born_floor_backing() {
  local plan="$1" suite="$2" h=""
  BFB_OF=""; BFB_OWED="$(_proof_last_read "$plan" regression owed)"; BFB_ROWS=""; BFB_UNITS=""
  if bionic_need follow.sh follow_owed && h="$(follow_owed "$plan" 2>/dev/null | awk -F'|' -v s="$suite" "$_LINE_FIELDS_AWK"'
      { k = split(line_kv("test"), o, ","); for (i = 1; i <= k; i++) { if (!((o[i]) in u)) { u[o[i]] = 1; l = l (l == "" ? "" : ", ") o[i] }
          if (o[i] == s) f = (line_kv("merge") == "-" ? line_kv("head") : line_kv("merge")) "\t" line_kv("rows") } }
      END { print l; if (f != "") { print f; exit 0 } exit 1 }')"; then
    h="${h#*$'\n'}"; BFB_OF="break@${h:0:12}"; BFB_ROWS="${h#*$'\t'}"; [ "$BFB_ROWS" != - ] || BFB_ROWS=""; return 0
  fi
  BFB_UNITS="${h%%$'\n'*}"
  case ",$BFB_OWED," in *",$(proof_test_id "$suite"),"*) BFB_OF=regression; return 0 ;; esac
  return 1
}

# poker_review_last <proof lines> <question> -> the number of the record a later read of the question adds its range
# to: the newest registered reading's, a record `<stem>-<question>-<n>.md` being n from 2, any other reading or none 1.
poker_review_last() {
  printf '%s\n' "$1" | awk -v q="$2" "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "review" && PROOF_QUESTION == q {
      b = PROOF_EVIDENCE; sub(/^.*\//, "", b); k = 1
      if (b ~ ("-" q "-([2-9]|[1-9][0-9]+)\\.md$")) { sub("\\.md$", "", b); sub(".*-", "", b); k = b + 0 }
      if (k > top) top = k }
    END { print (top ? top : 1) }'
}


# poker_review_records <plan> <repo> [<questions>] -> a review row's Files, comma-joined: one `<record dir>/critic-<q>.md`
# per question owed, or `critic-<q>-<n>.md` (`poker_review_last`) where the plan's newest reading of it is that record, so a
# later read adds its range there. Nothing and rc 1 when no question is owed.
poker_review_records() {
  local plan="$1" repo="$2" qs dir q out="" lines="" n
  qs="$(units_review_owed "$plan" "${3:-}")"
  [ -n "$qs" ] || return 1
  dir="$(docs_root "$repo")/record/$(proof_plan_slug "$plan")"
  case "$dir" in "$repo"/*) dir="${dir#"$repo"/}" ;; esac
  bionic_need proof.sh proof_lines || return 1
  lines="$(proof_lines "$plan" 2>/dev/null)" || lines=""
  for q in $qs; do
    n="$(poker_review_last "$lines" "$q")"
    case "$n" in 1|'') out="${out:+$out, }$dir/critic-$q.md" ;; *) out="${out:+$out, }$dir/critic-$q-$n.md" ;; esac
  done
  printf '%s\n' "$out"
}

# poker_review_reread <plan> <repo> <questions> <text> -> the comma-separated paths <text> with each record of a question
# that has a reading renamed to the record its newest reading is (`poker_review_last`), stem kept; any other entry keeps its
# words.
poker_review_reread() {
  local n q spec="" lines=""
  if bionic_need proof.sh proof_lines && lines="$(proof_lines "$1" 2>/dev/null)"; then
    for q in $(units_review_owed "$1" "$3"); do
      n="$(poker_review_last "$lines" "$q")"
      case "$n" in 1|'') ;; *) spec="$spec $q:$n" ;; esac
    done
  fi
  [ -n "$spec" ] || { printf '%s' "$4"; return 0; }
  printf '%s' "$4" | awk -F',' -v OFS=',' -v spec="$spec" '
    BEGIN { m = split(spec, S, " ") }
    { for (i = 1; i <= NF; i++) {
        e = $i; gsub(/[ \t`]/, "", e); if (index(e, "record/") == 0) continue
        b = e; sub(/^.*\//, "", b)
        for (j = 1; j <= m; j++) {
          split(S[j], qn, ":")
          if (b ~ ("^.+-" qn[1] "(-[0-9]+)?\\.md$") && !done[qn[1]]++) {
            nb = b; sub(("-" qn[1] "(-[0-9]+)?\\.md$"), "-" qn[1] "-" qn[2] ".md", nb)
            p = index($i, b); $i = substr($i, 1, p - 1) nb substr($i, p + length(b)); break } } }
      print }'
}

# poker_files_cell <id> <kind> <agent> <Files cell> <repo> <plan> -> PFC_OUT (the cell to write) and PFC_ART (the
# record a reader row gained, or empty): a reader row (verify, walk, test, review) naming no record owes
# <record dir>/<id>.md. Whether each entry is a path is lib/units.sh `units_runnable`'s.
poker_files_cell() {
  local id="$1" kind="$2" files="$4" repo="$5" plan="$6"
  PFC_OUT="$files"; PFC_ART=""
  if poker_reader_kind "$kind" && [ -z "$(poker_brief_record_entry "$files" artifact "$id")" ]; then
    PFC_ART="$(docs_root "$repo")/record/$(proof_plan_slug "$plan")/$id.md"
    case "$PFC_ART" in "$repo"/*) PFC_ART="${PFC_ART#"$repo"/}" ;; esac
    case "$files" in ''|'—'|'-') PFC_OUT="$PFC_ART" ;; *) PFC_OUT="$files, $PFC_ART" ;; esac
  fi
}

poker_added() {  # <, or space> <old> <new> -> new members, comma-joined
  printf '%s\n%s\n' "$2" "$3" | awk -v sep="$1" '
    function parts(s, a) { return sep == "," ? split(s, a, ",") : split(s, a, /[ \t]+/) }
    NR == 1 { n = parts($0, a); for (i = 1; i <= n; i++) old[a[i]] = 1; next }
    { n = parts($0, a); for (i = 1; i <= n; i++) if (a[i] != "" && !(a[i] in old) && !(a[i] in seen)) { seen[a[i]] = 1; out = out (out == "" ? "" : ",") a[i] } }
    END { print out }'
}

# ---- BEGIN the brief rendered from its row ----
# `brief <row>` writes the dispatch brief from the row, leaving the orchestrator only the judgment. The labels are
# the shipped ones, read from skills/canonical-sdlc/dispatch.md's `### Scaffold` fence; a label the row cannot fill
# is named on the verb's line as the orchestrator's. Each is the row's own cell or a function of it:
#   Expected duration   the row's size, in minutes
#   Expected artifact   the row's or the ledger's artifact cell, else the Files' record entry
#                       (`poker_brief_record_entry`), else the record the task names, else a reader row's
#                       <record dir>/<row>.md, else the slot, marked
#   Progress artifact   the Files entry ending .progress.md, else <record dir>/<row>.progress.md, with Cadence; both
#                       only for a size of 15 or more
#   Files               the row's Files cell, verbatim, then each path its shell suites pin, marked
#                       `(pinned by <suite>)`
#   Row                 the row's id
# A re-render keeps everything from `## Judgment` on, the orchestrator's; the verb writes there only the two marked
# slots of a first render.

# poker_brief_cell <plan> <section heading> <row id> <header> -> that cell of the row, trimmed; rc 1 when the
# section, the column or the row is not there. For the cells units.sh's fixed columns do not carry.
poker_brief_cell() {
  awk -v sect="$2" -v id="$3" -v want="$4" '
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    BEGIN { SEP = sprintf("%c", 1) }
    /^[[:space:]]*```/ { fence = !fence; next }
    fence { next }
    /^##[[:space:]]/ { insec = (tolower(trim(substr($0, 3))) == tolower(sect)); hdr = 0; col = 0; next }
    !insec || $0 !~ /^[[:space:]]*\|/ { next }
    {
      # AN ESCAPED PIPE IS TEXT, NOT A CELL EDGE: units.sh reads `\|` so, and a task cell carrying
      # a case label `(a\|b)` shifted every cell after it one to the left here, so the suites cell of a row read as its status.
      line = $0; gsub(/\\\|/, SEP, line)
      n = split(line, c, "|")
      if (!hdr) { hdr = 1; for (i = 2; i < n; i++) if (tolower(trim(c[i])) == tolower(want)) col = i; next }
      if (c[2] ~ /^[ \t]*:?-+:?[ \t]*$/) next
      if (col && trim(c[2]) == id) { v = trim(c[col]); gsub(SEP, "|", v); print v; found = 1; exit }
    }
    END { exit !found }' "$1"
}

poker_brief_labels() {
  local file="${HOOK_DIR}/../skills/canonical-sdlc/dispatch.md"
  [ -r "$file" ] || return 1
  /usr/bin/awk '
    /^### Scaffold/            { inb = 1; next }
    inb && /^```/              { fence++; if (fence == 2) exit; next }
    inb && fence == 1          { sub(/:.*$/, ""); print }
  ' "$file"
}

# poker_verbs_listed -> the verbs this script's usage lists, one per line, which every verb a brief names is held to.
poker_verbs_listed() {
  ( usage ) 2>&1 | sed -n 's/.*session-poker\.sh \([a-z][a-z0-9-]*\).*/\1/p'
}

poker_brief_none() {
  case "$1" in ''|'—'|'-'|'–') return 0 ;; esac
  return 1
}

# poker_brief_suites <Files cell> -> the suites its *.test.sh entries name, by file name, in order, once each, comma-joined.
poker_brief_suites() {
  printf '%s' "$1" | awk -F',' '{
    for (i = 1; i <= NF; i++) {
      e = $i; gsub(/`/, "", e); sub(/^[ \t]+/, "", e); sub(/[ \t]+$/, "", e)
      if (e == "" || e ~ /[ \t]/ || index(e, "*") || index(e, "?") || index(e, "[")) continue
      n = split(e, p, "/"); b = p[n]
      if (length(b) <= 8 || substr(b, length(b) - 7) != ".test.sh") continue
      if (!(b in seen)) { seen[b] = 1; out = out (out == "" ? "" : ", ") b }
    }
    print out }'
}

# poker_brief_record_entry <Files cell> <artifact|progress|named> <row id> -> an entry under record/ for the row, or
# nothing. `named`: the entry whose basename is <row>.md or starts <row>-, never a progress file; `artifact`: the named
# entry, else the first that is neither a progress file nor assumptions.md; `progress`: the first ending .progress.md.
poker_brief_record_entry() {
  printf '%s' "$1" | awk -F',' -v kind="$2" -v row="$3" '{
    for (i = 1; i <= NF; i++) {
      e = $i; gsub(/`/, "", e); sub(/^[ \t]+/, "", e); sub(/[ \t]+$/, "", e)
      if (e == "" || e ~ /[ \t]/ || index(e, "record/") == 0 || substr(e, length(e) - 2) != ".md") continue
      n = split(e, p, "/"); b = p[n]
      isprog = (length(b) > 12 && substr(b, length(b) - 11) == ".progress.md")
      if (kind == "progress") { if (isprog) { print e; exit } continue }
      if (isprog || b == "assumptions.md") continue
      if (row != "" && (b == row ".md" || index(b, row "-") == 1)) { print e; hit = 1; exit }
      if (fb == "") fb = e
    }
  } END { if (!hit && kind == "artifact" && fb != "") print fb }'
}

poker_brief_walk_record() {
  printf '%s,%s' "$1" "$2" | awk -F',' '{ for (i = 1; i <= NF; i++) { e = $i; gsub(/[ \t`]/, "", e); n = split(e, p, "/")
    if (n >= 3 && p[n] == "walk.md" && p[n - 2] == "record") f = 1 } } END { exit !f }'
}

poker_brief_task_record() {
  printf '%s\n' "$1" | awk '{
    n = split($0, w, /[ \t,;()"\047`]+/)
    for (i = 1; i <= n; i++) if (index(w[i], "record/") > 0 && w[i] ~ /\.md$/) { print w[i]; exit }
  }'
}

# poker_brief_pins <root> <at> <suite> -> the paths the suite pins, one per line: every `# pins: <path> [<path>…]` line
# of its opening comment block, from the repository root, read at <at> when given, else under <root>. Only the header
# declares, so a body line quoting the shape is none; an unreadable suite yields nothing.
poker_brief_pins() {
  { if [ -n "$2" ]; then git -C "$1" show "$2:tests/${3##*/}" 2>/dev/null
    else cat "$1/tests/${3##*/}" 2>/dev/null; fi; } | awk '
    /^[ \t]*$/ { next }
    /^#/ { if ($0 ~ /^# pins:[ \t]/) { sub(/^# pins:[ \t]+/, ""); for (i = 1; i <= NF; i++) print $i } next }
    { exit }'
}

# poker_brief_pinned <root> <at> <Files cell> <suites, comma-joined> -> one line per pinned path the cell does not
# name: `<path>  # (pinned by <suite>[, <suite>])`, first-seen order, each once. The Files reader strips the mark.
poker_brief_pinned() {
  local s
  printf '%s\n' "$4" | tr ',' '\n' | sed 's/^[ \t]*//; s/[ \t]*$//' | while IFS= read -r s; do
    case "$s" in ''|*[[:space:]]*|*'<'*) continue ;; esac
    poker_brief_pins "$1" "$2" "$s" | awk -v s="${s##*/}" '{ print $0 "\t" s }'
  done | awk -F'\t' -v files="$3" '
    BEGIN {
      n = split(files, f, ",")
      for (i = 1; i <= n; i++) { e = f[i]; gsub(/`/, "", e); gsub(/^[ \t]+|[ \t]+$/, "", e); if (e != "") held[e] = 1 }
    }
    ($1 in held) { next }
    { if (!($1 in by)) order[++m] = $1
      if (index(", " by[$1] ",", ", " $2 ",") == 0) by[$1] = by[$1] (by[$1] == "" ? "" : ", ") $2 }
    END { for (i = 1; i <= m; i++) print order[i] "  # (pinned by " by[order[i]] ")" }'
}

poker_brief_grants() {
  printf '%s\n' "$1" | awk -F'|' -v r="$2" -v k="$3" "$_LINE_FIELDS_AWK"'
    line_kv("ev") == "ruling" && line_kv("row") == r && line_kv("recorded") != "" {
      n = split(line_kv(k), g, ","); for (i = 1; i <= n; i++) if (g[i] != "" && !seen[g[i]]++) o = o (o == "" ? "" : ", ") g[i] }
    END { if (o != "") print o }'
}
# poker_reader_kind <kind> -> 0 for a reader row's kind (verify, walk, test, review): its artifact is a record it writes.
poker_reader_kind() { case "$1" in verify|walk|test|review) return 0 ;; esac; return 1; }
# ---- END the brief rendered from its row ----

# amend_unplaced is called by nothing. The released copy check lists it as a kept copy and refuses a tree in which
# a kept entry admits no line, so it stays as it was until a release's check no longer lists it.
amend_unplaced() {  # <agent id> <the last row carrying it, or empty> -> the verb's exit status
  local aid="$1" prior="$2" tr sub old_sa="" old_runs="" decl add sa new_runs r row pick
  case "$aid" in
    ''|*[!A-Za-z0-9._@-]*)
      die_run "REFUSED — no row is named $(clean "$aid"), and it is not an agent id; nothing was written." "bash ${HOOK_DIR}/session-poker.sh adopt"
      return 1 ;;
  esac
  if [ -z "$prior" ]; then
    tr="$(session_transcript "$SESSION_ID")" || tr=""
    if [ -z "$tr" ]; then
      die_run "REFUSED — no row is named or carries the agent id $aid, and this session's transcript cannot be found to check it is one of its agents; nothing was written." "bash ${HOOK_DIR}/session-poker.sh adopt"
      return 1
    fi
    sub="${tr%.jsonl}/subagents/agent-${aid}.jsonl"
    if [ ! -f "$sub" ] || [ -L "$sub" ]; then
      die_run "REFUSED — no row is named or carries the agent id $aid, and no agent $aid ran in this session (no transcript at $sub); nothing was written." "bash ${HOOK_DIR}/session-poker.sh adopt"
      return 1
    fi
  fi
  if [ -n "${AMEND_NARROW:-}${AMEND_LANDS:-}" ]; then
    die "REFUSED — $aid is an agent its start did not place, and it holds no suite set to narrow or land; add suites with --suites+ here, or amend its dispatched row by name. Nothing was written."
    return 1
  fi
  if [ -n "$AMEND_FILES" ]; then
    die "REFUSED — $aid is an agent its start did not place, and a Files: contract belongs to its dispatched row; add suites or runs here, or amend that row by name. Nothing was written."
    return 1
  fi
  if ! bionic_need brief.sh brief_contract; then
    poker_unloaded "lib/brief.sh" "amend with the same arguments"
  fi
  if [ -n "$prior" ]; then
    old_sa="$(line_field "$prior" suites_allowed)"
    row_has_key "$prior" re_executes && old_runs="$(clean "$(line_field "$prior" re_executes)" re_executes)"
  fi
  [ "$old_sa" = none ] && old_sa=""
  decl="$(poker_union ' ' "$old_sa" "$(printf '%s' "$AMEND_SUITES" | tr '\n,' '  ')")"
  if ! poker_additions_judged "" "$AMEND_SUITES" "$AMEND_RUNS" "$REPO_REAL" "$old_sa" ""; then
    die "REFUSED — no contract could carry these additions for $aid; nothing was written:"
    printf '%s' "$POKER_BRIEF_WORDS" >&2
    return 1
  fi
  add="$(brief_contract "$(poker_brief_span "" "$decl" "" "$AMEND_RUNS")")"
  sa="$(brief_field "$add" suites)"; [ -n "$sa" ] || sa="$old_sa"
  new_runs="$old_runs"
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    grep -qxF -- "$r" <<< "$(poker_marked_runs "$old_runs")" && continue
    new_runs="${new_runs:+$new_runs }\`${r}\`"
  done <<EOF
$(poker_marked_runs "$(brief_field "$add" re_executes)")
EOF
  if [ "$sa" = "$old_sa" ] && [ "$new_runs" = "$old_runs" ]; then
    die "REFUSED — this amend changes nothing: every addition is already on the set recorded for $aid, or is not a suite or run a brief's contract records. Nothing was written."
    return 1
  fi
  row="$(roster_row status=unplaced "session=$SESSION_ID" "name=$aid" "agent_id=$aid" \
    "launched_at=$(iso_now)" "waiver=the suite set of an agent its start did not place; no contract" \
    "suites_allowed=$sa" suites_source=declared ${new_runs:+"re_executes=$new_runs"} \
    "amended=$(iso_now) $(clean "$AMEND_REASON")")" || row=""
  if [ -z "$row" ]; then
    die "REFUSED — could not build the row for $aid."
    return 2
  fi
  printf '%s\n' "$row" >> "$ROSTER_FILE" 2>/dev/null || {
    poker_unwritten "$ROSTER_FILE" "amend with the same arguments"
  }
  poker_hand amend "$AMEND_REASON" "name=$aid" 2>/dev/null || :
  pick="$(roster_row_for_id "$ROSTER_FILE" "$aid")" || pick=""
  if [ "$pick" != "$row" ]; then
    die "amend written, but the budget wall reads another row for $aid — a later row carrying that id was written after it"
    return 1
  fi
  say "amended — $aid, an agent its start did not place: suites=${sa:-(none)}${new_runs:+ runs=$new_runs}; the budget wall reads this row from now on."
  return 0
}

# ---------------------------------------------------------------- a table's header cells

# pv_header_cells <plan> <tasks|ledger> -> the trimmed header cells of the table `units_table_cells` edits (the first
# under the heading whose header carries an id cell), one per line.
pv_header_cells() {
  PH_SECT="$2" awk '
    function trim(v) { sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); return v }
    BEGIN { sect = ENVIRON["PH_SECT"] }
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^[ \t]*#/ {
      if (st) exit
      if (sect == "tasks" && $0 ~ /^##[ \t]+[Tt]asks([ \t].*)?$/) st = 1
      if (sect == "ledger" && $0 ~ /^##[ \t]+[Dd]ispatch[ \t]+[Ll]edger([ \t].*)?$/) st = 1
      next
    }
    st && /^[ \t]*\|/ {
      n = split($0, c, "|"); ok = 0
      for (i = 2; i < n; i++) if (tolower(trim(c[i])) == "id") ok = 1
      if (!ok) next
      for (i = 2; i < n; i++) if (trim(c[i]) != "") print trim(c[i])
      exit
    }' "$1" 2>/dev/null
}

  # amend: a writer's Files: are its roster row's, captured at dispatch. `amend` appends a successor row copied from
  # the name's latest (`row_copy_args`), each addition merged in as a union, old members first; its identity is the
  # agent's latest identified self (`identity_args`), since the walls key on the id, not the name.
  # `amended=<iso> <reason>` and `session=` record it. Each addition is judged by `poker_additions_judged`, and the
  # merged list read back through `brief_contract`. The target is a name, or the agent id a named row carries.
  # REFUSED: no session key (3); an unengaged session decides nothing (0); no row of the name and no agent of the id,
  # a closed row (`roster_open_names`), a change the row already carries, or anything the grammar refuses (1).
  poker_verb_amend() {
    RUN_DEFAULT="bash ${HOOK_DIR}/session-poker.sh amend $(clean "$AMEND_NAME") --files+ <path> --reason '<why>'"
    poker_session_engaged "An amendment answers for ONE session's roster, so without the key there is nothing to write."
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    ROSTER_FILE="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    # A plan row no roster row carries is undispatched.
    if plan_verb_id_ok "$AMEND_NAME" && ! { [ -f "$ROSTER_FILE" ] && grep -qE "\|(name|row)=${AMEND_NAME}(\||$)" "$ROSTER_FILE"; }; then
      AM_RUN="$(session_run "$REPO_REAL" "$SESSION_ID")"
      if [ "${AM_RUN%% *}" = bound-open ] && plan_read_row "${AM_RUN#bound-open }" Tasks id "$AMEND_NAME" >/dev/null 2>&1; then
        die_run "REFUSED — $AMEND_NAME is not dispatched yet: its Files cell in the plan is its contract before dispatch; edit that cell, then start it. Nothing was written." "bash ${HOOK_DIR}/session-poker.sh start $AMEND_NAME"
        exit 1
      fi
    fi
    if [ ! -f "$ROSTER_FILE" ] || [ -L "$ROSTER_FILE" ]; then
      die_run "REFUSED — no row named $AMEND_NAME: this session has no roster at $ROSTER_FILE." "bash ${HOOK_DIR}/session-poker.sh adopt"
      exit 1
    fi
    # Any `roster-state/` row, as `identity_args` reads.
    AM_ROW="$(grep '^roster-state/' "$ROSTER_FILE" 2>/dev/null \
      | grep -F "|name=${AMEND_NAME}|" | tail -1)"
    # A refusal names an agent by its id, so an id a named row carries amends that row.
    if [ -z "$AM_ROW" ]; then
      AM_IDROW="$(roster_row_for_id "$ROSTER_FILE" "$AMEND_NAME")" || AM_IDROW=""
      AM_IDNAME="$(line_field "$AM_IDROW" name)"
      if [ -n "$AM_IDNAME" ]; then
        AMEND_NAME="$AM_IDNAME"
        AM_ROW="$(grep '^roster-state/' "$ROSTER_FILE" 2>/dev/null \
          | grep -F "|name=${AMEND_NAME}|" | tail -1)"
      fi
    fi
    if [ -z "$AM_ROW" ]; then
      die_run "REFUSED — no row named $AMEND_NAME on this session's roster ($ROSTER_FILE)." "bash ${HOOK_DIR}/session-poker.sh adopt"
      exit 1
    fi
    AM_OPEN="$(roster_open_names "$ROSTER_FILE" "$REPO_REAL/.bionic/tmp/sweeper-${SESSION_ID}.state" "$SESSION_ID")"
    # A closed contract holds no cell: once acked, the row's Files are the plan's, so the refusal names the plan edit.
    if ! grep -qxF -- "$AMEND_NAME" <<< "$AM_OPEN"; then
      AM_CROW="$(line_field "$AM_ROW" row)"
      plan_verb_id_ok "$AM_CROW" || AM_CROW="<row>"
      die_run "REFUSED — $AMEND_NAME is closed: it was acked after its latest launch, or holds no live row. A closed contract is not amended; its row's Files are the plan's cell: edit the Files cell of $AM_CROW in the plan, $PLAN_EDIT_HOW. Nothing was written." "bash ${HOOK_DIR}/session-poker.sh brief $AM_CROW"
      exit 1
    fi
    if ! bionic_need brief.sh brief_contract; then
      poker_unloaded "lib/brief.sh" "amend with the same arguments"
    fi

    AM_OLD_FILES="$(line_field "$AM_ROW" files)"
    # Each `--files+` value is judged alone, as the wall reads one line, so a ` #` note in one hides no later one.
    if ! poker_additions_judged "$AMEND_FILES"; then
      die "REFUSED — no contract could carry $AMEND_NAME's additions; nothing was written:"
      printf '%s' "$POKER_BRIEF_WORDS" >&2
      exit 1
    fi
    AM_ADD_FILES=""
    while IFS= read -r AM_F; do
      [ -n "$AM_F" ] || continue
      AM_ADD_FILES="$(poker_union , "$AM_ADD_FILES" "$(brief_field "$(brief_contract "Files: $AM_F")" files)")"
    done <<< "$AMEND_FILES"
    AM_NEW_FILES="$(poker_union , "$AM_OLD_FILES" "$AM_ADD_FILES")"

    if [ "$AM_NEW_FILES" = "$AM_OLD_FILES" ]; then
      die "REFUSED — this amend changes nothing: every addition is already on $AMEND_NAME's row, or is not a path a brief's contract records. Nothing was written."
      exit 1
    fi

    row_copy_args "$AM_ROW" "$SESSION_ID"
    identity_args "$ROSTER_FILE" "$AMEND_NAME" "$AM_ROW"
    AM_ARGS=("${ROW_COPY_ARGS[@]}")
    AM_ARGS+=(${POKER_ID_ARGS[@]+"${POKER_ID_ARGS[@]}"})
    { [ -n "$AM_NEW_FILES" ] || row_has_key "$AM_ROW" files; } && AM_ARGS+=("files=$AM_NEW_FILES")
    AM_ARGS+=("amended=$(iso_now) ${AMEND_BY:+widened-by: $AMEND_BY }$(clean "$AMEND_REASON")")
    AM_NEW_ROW="$(roster_row "${AM_ARGS[@]}")" || AM_NEW_ROW=""
    if [ -z "$AM_NEW_ROW" ]; then
      die "REFUSED — could not build the amended row for $AMEND_NAME."
      exit 2
    fi
    printf '%s\n' "$AM_NEW_ROW" >> "$ROSTER_FILE" 2>/dev/null || {
      poker_unwritten "$ROSTER_FILE" "amend with the same arguments"
    }
    # The widening is recorded once, as a grant of the added files with its reason: the person's hand did not make it,
    # and every later brief of the row carries it. The row is widened first, so a grant that cannot be written says so
    # and exits non-zero: an act with no record is not a success to its caller.
    AM_A="$(poker_added , "$AM_OLD_FILES" "$AM_NEW_FILES")"
    ruling_grant "$ROSTER_FILE" "$AMEND_NAME" "files=$AM_A" "why=$(clean "$AMEND_REASON")" >/dev/null 2>&1 \
      || poker_unwritten "the grant of $AM_A to $AMEND_NAME (its row is widened, its grant unwritten; bind this session to the run with: bash ${HOOK_DIR}/session-poker.sh bind <plan>, before the next widening)" ""
    # The success line asks `roster_row_for_id`, the walls' own pick, whether the row just written is the one
    # the wall reads for this id. No id yet: no wall keys on the agent before it is identified, and the recorder's
    # `identified` row inherits this successor, so the line says when, not now.
    if [ -z "$POKER_ID" ]; then
      say "amended — the walls read this row once $AMEND_NAME is identified, at its start or its launch call's return"
      exit 0
    fi
    AM_PICK="$(roster_row_for_id "$ROSTER_FILE" "$POKER_ID")" || AM_PICK=""
    if [ "$AM_PICK" != "$AM_NEW_ROW" ]; then
      AM_WROTE_ID="$(line_field "$AM_NEW_ROW" agent_id)"
      if [ -z "$AM_PICK" ]; then
        AM_WHY="no row carries that id"
      elif [ "$AM_WROTE_ID" != "$POKER_ID" ]; then
        AM_WHY="the row amend wrote carries agent_id=${AM_WROTE_ID:-(empty)}, so a wall keyed on $POKER_ID never reaches it"
      else
        AM_WHY="a later row carrying that id was written after it"
      fi
      die "amend written, but the walls read $(line_field "$AM_PICK" status) row for $POKER_ID — $AM_WHY"
      exit 1
    fi
    # The stop wall and observe read an id's row from `confirmed|identified` rows only (`_sg_roster_walk`), so a
    # successor of a `duplicate-start` row is the Bash wall's alone, and the line names only the walls that read it.
    case "$(line_field "$AM_NEW_ROW" status)" in
      confirmed|identified) AM_WALLS="the stop and Bash walls read" ;;
      *)                    AM_WALLS="the Bash wall reads" ;;
    esac
    say "amended — $AMEND_NAME: files=${AM_NEW_FILES:-(none)}; $AM_WALLS this row from now on."
    exit 0
  }

  # ta_line <id> [<column>=<value>]... -> row <id>'s ## Tasks line, each named cell replaced and a bar escaped as the
  # table writes it.
  ta_line() {
    local id="$1" kv k v o out="|"; shift
    while IFS= read -r kv; do
      [ -n "$kv" ] || continue
      k="${kv%%=*}"; v="${kv#*=}"
      for o in "$@"; do [ "${o%%=*}" != "$k" ] || v="${o#*=}"; done
      out="$out ${v//|/\\|} |"
    done <<EOF
$(plan_read_row "$TA_PLAN" Tasks id "$id")
EOF
    printf '%s\n' "$out"
  }

  # task-add <id> --drop --why '<why>': one drop event with the why given and who dropped it (`poker_note`), the plan
  # unwritten, the row's budget asks closed.
  # Only a pending row past Step-3 approval: a landed row is done, a row in flight has a writer to stand down first,
  # and before approval a row is removed by an edit.
  poker_verb_task_drop() {
    local st who tree
    [ -z "$TA_BORN$TA_BORN_IDS$TA_BORN_SUITE" ] || { die "task-add: --drop and --born are two acts; name one."; exit 2; }
    plan_verb_open task-add
    TA_PLAN="$PV_PLAN"; TA_CUR="${PV_CUR%[ab]}"
    case "$TA_CUR" in ''|*[!0-9]*) TA_CUR=0 ;; esac
    if [ "$TA_CUR" -lt 4 ]; then
      die "REFUSED — $TA_PLAN is at current: ${PV_CUR:-(none)}; before Step-3 approval a row is taken out by an edit of the plan, $PLAN_EDIT_HOW. Nothing is dropped; needs: the person — that edit."; exit 1
    fi
    plan_read_row "$TA_PLAN" Tasks id "$TA_ID" >/dev/null 2>&1 \
      || { die "REFUSED — $TA_PLAN holds no row $TA_ID in its ## Tasks table. Nothing is dropped; name a row it holds: task-add <id> --drop."; exit 1; }
    # Its state is the fill's (`units_rows`), so in flight is what holds a slot, not an agent cell.
    st="$(units_rows "$TA_PLAN" 2>/dev/null)" || poker_fold_unread "task-add $TA_ID --drop"
    IFS=$'\037' read -r st who tree <<< "$(printf '%s\n' "$st" | awk -F'\t' -v r="$TA_ID" '$1 == r { print $10 "\037" $5 "\037" $11; exit }')"
    case "$st" in
      pending|dropped) ;;
      landed) die "REFUSED — $TA_ID has landed: its work is done, not dropped. Nothing is dropped; work owed again is a new row, written by an edit and born by task-add <id>. The edit is made $PLAN_EDIT_HOW."; exit 1 ;;
      *) die "REFUSED — $TA_ID is ${st:-unread}: a writer holds it. Stop $who, run: bash ${HOOK_DIR}/stop-orders.sh stopped $who, then: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID --drop --why '<why>'. Nothing is dropped."; exit 1 ;;
    esac
    poker_note "$TA_PLAN" "a new row, written by an edit and born by task-add <id>"
    units_drop_event "$TA_PLAN" "$TA_ID" "$TA_WHY" "" "${PK_FIELDS[@]}" \
      || { die "task-add — the drop of $TA_ID could not be appended to the run's log; it reads $st until it is. Run task-add $TA_ID --drop again."; exit 1; }
    owed_settle "$TA_PLAN" "$PV_REPO"
    say "task-add — $TA_ID is dropped: its drop is in the run's log with its why, and $TA_PLAN is unchanged."
    poker_undo_say
    if tree="$(_wt_cell_tree "$PV_REPO" "$tree")" && [ -d "$tree" ]; then
      say "task-add — $tree stands; removing it keeps its branch: bash ${BIONIC_LIB%/lib}/spawn-worktree.sh remove $(refuse_shell_word "$tree")"
    fi
    say "task-add — owed: mark the task-list entry of $TA_ID deleted."
    exit 0
  }

  # ta_called <record>#<n>, after finding_read -> 0 when that cause is called to be fixed; 1 with TA_NOT, why it is not, and
  # TA_MAKE, the call that makes it so; 2 unread. A move that only names the row of a fix is no call.
  ta_called() {
    local call why
    _proof_finding_item "$TA_PLAN" "$1" || return 2
    line_field_v call "$_PROOF_ITEM" mcall; line_field_v why "$_PROOF_ITEM" mwhy
    TA_NOT="unweighed: no call says it is fixed or ships"
    TA_MAKE="finding-move $(clean "$1") fix --why '<why>'"
    case "$FR_P:$call" in
      fix:fix:*) return 0 ;;
      unweighed:*|fix:) return 1 ;;
      asked:*) TA_NOT="asked as $_PROOF_ASKED"; TA_MAKE="$(finding_decide "$1")"; return 1 ;;
    esac
    TA_NOT="called to ship${call:+, by ${call#*:}}${why:+: $(ta_said "$why")}"
    case "${call#*:}" in ''|orchestrator) ;; *) TA_MAKE="$TA_MAKE --starter person" ;; esac
    return 1
  }
  ta_said() { clean "$(printf '%s' "$1" | sed 's/\\\(.\)/\1/g')"; }  # <a logged field> -> it as typed
  # ta_call_said -> the call ta_called read: who made it, why, and the least a fix cost then, each part as the call holds it.
  ta_call_said() {
    local by why shared k v w sum="" parts=""
    line_field_v by "$_PROOF_ITEM" mby; line_field_v why "$_PROOF_ITEM" mwhy; line_field_v shared "$_PROOF_ITEM" mshared
    why="$(ta_said "$why")"
    for k in "check merge check" "run whole run" "read read"; do
      line_field_v v "$_PROOF_ITEM" "m${k%% *}"
      case "$v" in '') continue ;; none) v="not taken yet" ;; *[!0-9]*) v="not read" ;; *) sum=$(( ${sum:-0} + v )); v="$v s" ;; esac
      w=" $shared"
      case "$w" in *" ${k%% *}:"*) w="${w##* "${k%% *}":}"; v="$v, owed already by ${w%% *}" ;; esac
      parts="$parts, ${k#* } $v"
    done
    printf 'Called to be fixed by %s: %s.' "$by" "${why%.}"
    [ -z "$parts" ] || printf ' The least a fix cost then: %s (%s).' "${sum:-not known}${sum:+ s}" "${parts#, }"
  }

  # task-add --findings <record>: a cause called to be fixed is born once a row's section answers it, as start births
  # a row; for one no row answers, one row and one section to paste are printed, every place in them, and the verb exits 1.
  # The printed row holds every cell a start reads: a complexity, which names its role, and its own record as artifact and
  # among its Files. A fix of an S1 or S2 is complex, since harm or a broken core function wants the senior builder; a
  # milder one is standard. A cause left without a row is named with the reason.
  # The findings are the registered reading's (`proof_registered`), and a newer one is named.
  poker_verb_task_findings() {
    local rec="$TA_FINDINGS" got n w t f at b cx art settled born keep="" id ids="" k m ans rows owed="" again="task-add --findings $TA_FINDINGS"
    bionic_need owed.sh owed_findings_settled || poker_unloaded owed.sh "$again"
    proof_registered "$TA_PLAN" "$(docs_root "$REPO_REAL")" "$rec"
    case $? in
      0) got="$_PROOF_GOT" ;;
      2) poker_fold_unread "$again" ;;
      *) die "task-add refused — $(clean "${_PROOF_GOT:-$rec is no review the run registered: proof-add review $rec --question <question> --reader <name>}"); nothing is born. Fix: bash ${HOOK_DIR}/session-poker.sh task-add --findings <a review's record>"; exit 1 ;;
    esac
    [ -z "$_PROOF_NEWER" ] || say "task-add — the newest reading in $(clean "$rec") is not registered, so its findings are left out: proof-add review $(clean "$rec") --question <question> --reader <name>."
    settled="$(owed_findings_settled "$TA_PLAN" "$REPO_REAL")" && born=$'\n'"$(_units_born_firsts "$TA_PLAN")" || poker_fold_unread "$again"
    for n in $(printf '%s\n' "$got" | cut -f1); do
      id="$rec#$n"
      finding_read "$TA_PLAN" "$REPO_REAL" "$id" || { die "task-add refused — $FR_WHY; nothing is born, so run again: bash ${HOOK_DIR}/session-poker.sh $again"; exit 1; }
      # A move to fix or defer is the call itself, which ta_called reads.
      IFS=$'\t' read -r k w <<< "$(printf '%s\n' "$settled" | awk -F'\t' -v f="$id" '$1 == f && $3 !~ /^moved to (fix|defer)$/ { print $2 "\t" $3; exit }')"
      case "$w" in
        '') ta_called "$id"
            case $? in
              0) cx=standard; case "$FR_S" in S[12]) cx=complex ;; esac
                 # Its places: the first, then every further one, and each file of them once.
                 f=""; at=""
                 for w in $FR_W $(printf '%s\n' "$got" | awk -F'\t' -v n="$n" '$1 == n { print $9 }'); do
                   [ "$w" != - ] || continue
                   at="$at, $w"; case ", $f, " in *", ${w%:*}, "*) ;; *) f="$f${f:+, }${w%:*}" ;; esac
                 done
                 keep="$keep$n	$cx	${f:-$rec}	${at:+, at ${at#, }}.	$FR_T	$(ta_call_said)"$'\n'; continue ;;
              1) w="$TA_NOT; to fix it, $TA_MAKE" ;;
              *) poker_fold_unread "$again" ;;
            esac ;;
        "task-add "*) w="born already, as ${w#task-add }" ;;
        "waived "*) w="what it refutes is waived, ${w#waived }" ;;
        "moved to fixed") [ "$k" = - ] || w="$k is named as its fix" ;;
      esac
      say "task-add — left $(clean "$id"): $w."
    done
    rows="$(plan_read_rows "$TA_PLAN" Tasks id 2>/dev/null | sed -n 's/^id=\([^	]*\).*/\1/p')"
    m="$(printf '%s\n' "$rows" | sed -n 's/^T\([0-9][0-9]*\)$/\1/p' | sort -n | tail -1)"
    # The section says what it answers before anything else, and a row born already is no answer: it was dropped or it landed.
    ans="$(for k in $rows; do case "$born" in (*$'\n'"$k"$'\t'*) continue ;; esac
      plan_read_section "$TA_PLAN" "$k" 2>/dev/null | sed -n "s/.*It answers \([^ ,]*#[0-9][0-9]*\)[,.].*/\1	$k/p" | head -1; done)"
    b="${rec##*/}"; b="Fix ${b%.md}#"
    while IFS='	' read -r n cx f at t w; do
      [ -n "$n" ] || continue
      id="$(printf '%s\n' "$ans" | awk -F'\t' -v f="$rec#$n" '$1 == f { print $2; exit }')"
      if [ -n "$id" ]; then
        ( TA_FINDINGS="" TA_ID="$id" TA_BORN_IDS="$rec#$n"; poker_verb_task_add ) \
          || { TA_RC=$?; die "task-add — $id stands unborn; mend it, then run again: bash ${HOOK_DIR}/session-poker.sh $again"; exit "$TA_RC"; }
        ids="$ids $id"; continue
      fi
      m=$((m + 1)); id="T$m"
      t="${t//\`/}"; t="${t// · /, }"; t="${t%.}"; t="$(printf '%s' "${t:0:1}" | tr '[:lower:]' '[:upper:]')${t:1}"
      art="record/$(proof_plan_slug "$TA_PLAN")/$id.md"
      set --
      for k in $(plan_read_rows "$TA_PLAN" Tasks id 2>/dev/null | sed -n '1{s/=[^	]*//g;p;}'); do
        case "$k" in id) k="id=$id" ;; step) k="step=$TA_CUR" ;; kind) k=kind=build ;; task) k="task=$b$n. $t. · complexity: $cx · born: review" ;; files) k="files=$f, $art" ;;
          artifact) k="artifact=$art" ;; size) k=size=30 ;; status) k=status=pending ;; *) k="$k=—" ;; esac
        set -- "$@" "$k"
      done
      owed="$owed$(ta_line "${rows%%$'\n'*}" "$@")"$'\n'"## $id — $b$n"$'\n\n'"$t. It answers $rec#$n$at"$'\n\n'"$w"$'\n\n'"cause: $t · belongs: $f"$'\n'"changes: none"$'\n'"${UNITS_REUSE_FORMS%%$'\n'*}"$'\n\n'"Fill reuse:, or end it none fits: <why>. Set changes: and the row's deps before start when two fixes touch one function."$'\n\n'
    done <<< "$keep"
    say "task-add — born of $(clean "$rec"):${ids:- none}."
    [ -n "$owed" ] || exit 0
    printf '%s' "$owed" >&2
    die "task-add — owed: the rows and sections above are not in the plan, so none of them is born. Fix: add each row to ## Tasks and each section after it, $PLAN_EDIT_HOW, then run again: bash ${HOOK_DIR}/session-poker.sh $again"
    exit 1
  }

  # task-add records the birth of a row an edit of the plan added; the verb writes no plan. It reads the row back,
  # judges it as a mid-run row, appends its born event and closes the asks its findings held. A row the plan lacks is
  # refused; a row short of a cell the verb would have written (a reader row's record, a review row's records and
  # artifact, the born and questions tags, deps in a table with no reads column) is refused with the lines it would
  # accept, and stands unborn, the person's to remove.
  poker_verb_task_add() {
    [ -z "${TA_DROP:-}" ] || poker_verb_task_drop
    plan_verb_open task-add
    TA_PLAN="$PV_PLAN"; REPO_REAL="$PV_REPO"
    poker_need proof.sh proof_question_ok "task-add $TA_ID with the same arguments"
    TA_CUR="${PV_CUR%[ab]}"
    case "$TA_CUR" in
      ''|*[!0-9]*)
        die "REFUSED — $TA_PLAN has current: ${TA_CUR:-(none)}; task-add records a row born past Step-3 approval, whose current: is a step number."
        exit 1 ;;
    esac
    if [ "$TA_CUR" -lt 4 ]; then
      die "REFUSED — $TA_PLAN is at current: $TA_CUR; before Step-3 approval the plan is written by hand and reviewed, and no row is born."
      exit 1
    fi
    [ -z "${TA_FINDINGS:-}" ] || poker_verb_task_findings
    if ! TA_ROW="$(plan_read_row "$TA_PLAN" Tasks id "$TA_ID" 2>/dev/null)"; then
      die "REFUSED — $TA_PLAN holds no row $TA_ID in its ## Tasks table. A row is added by an edit of the plan, then task-add $TA_ID records its birth: write the row first, $PLAN_EDIT_HOW. Nothing is born."
      exit 1
    fi
    # One born line a row: a second registration would leave the log holding two, of which every reader keeps the first.
    poker_fold_ask TA_REGISTERED "task-add $TA_ID" "$TA_PLAN" _reader_of born row "$TA_ID"
    if [ -n "$TA_REGISTERED" ]; then
      die "REFUSED — $TA_ID is registered already: its born line is in the run's log of $TA_PLAN, and a row is born once. Nothing was written. Fix: to change the row, edit the plan, show the change with plan-amend, and approve plan on the person's words typed after it."
      exit 1
    fi
    # Every refusal from here is a refused birth: its first clause is the row's unborn event, which the tick names.
    ta_unborn() {
      local w="${DIE_SAID#*— }"; w="${w%%[.;] *}"; w="${w%%$'\n'*}"
      [ "$1" -eq 0 ] || units_drop_event "$TA_PLAN" "$TA_ID" "${w//|//}" unborn || :
      [ -n "${ST_ID:-}" ] || run_last "$1"
    }
    DIE_SAID=""; trap 'ta_unborn $?' EXIT
    ta_cell() { printf '%s\n' "$TA_ROW" | sed -n "s/^$1=//p" | head -1; }
    TA_STEP="$(ta_cell step)"; TA_KIND="$(ta_cell kind)"; TA_CELL="$(ta_cell task)"; TA_AGENT="$(ta_cell agent)"
    TA_FILES="$(ta_cell files)"; TA_READ_FILES="$TA_FILES"
    # The task cell carries ` · born: review|own|regression` and ` · questions: <q>[,<q>]`, each lifted wherever it
    # stands; the accepted cell ends on them in that order.
    TA_TASK="$TA_CELL"; TA_QUESTIONS=""; TA_TAG=""
    for TA_T in " · born: review" " · born: own" " · born: regression"; do
      case "$TA_TASK" in *"$TA_T"|*"$TA_T · "*) TA_TAG="${TA_T# · }"; TA_TASK="${TA_TASK/"$TA_T"/}" ;; esac
    done
    case "$TA_TASK" in
      *" · questions: "*)
        TA_QUESTIONS="${TA_TASK#*" · questions: "}"; TA_QUESTIONS="${TA_QUESTIONS%%" · "*}"
        TA_TASK="${TA_TASK/" · questions: $TA_QUESTIONS"/}" ;;
    esac
    case "$TA_TAG:${TA_BORN}${TA_BORN_IDS}:$TA_BORN_SUITE" in
      'born: '*'::')
        die "REFUSED — the task cell of $TA_ID says $TA_TAG, and task-add names no --born: name what it was born of (--born <record>#<n>, own or regression:<name>), or take the tag out of the cell. Nothing is born."
        exit 1 ;;
    esac
    # A row born of anything but a regression (its suite is its cause), or added after approval, states its cause:
    # line first. start holds to it a row the approved text lacks.
    TA_OF=""
    if [ -n "$TA_BORN_IDS" ]; then TA_OF="born of $TA_BORN_IDS"
    elif [ "$TA_BORN" = own ]; then TA_OF="born of the orchestrator's own call"
    elif [ -z "$TA_BORN_SUITE" ]; then
      if [ -z "${ST_ID:-}" ] || owed_plan_rows "$TA_PLAN" 2>/dev/null | awk -F'\t' -v r="$TA_ID" '$1 == r && $2 == "added" { f = 1 } END { exit !f }'; then
        TA_OF="added to the plan after its approval"
      fi
    fi
    TA_CAUSE="$(plan_read_section "$TA_PLAN" "$TA_ID" cause 2>/dev/null)"
    if [ -n "$TA_OF" ] && [ -z "$TA_CAUSE" ]; then
      die "REFUSED — $TA_ID is $TA_OF, and its section states no cause line. The plan is unchanged and nothing is born. The edit is made $PLAN_EDIT_HOW. Write this line in its section, ## $TA_ID — <its title>, in your words, then task-add $TA_ID again:"$'\n'"cause: <the cause> · belongs: <where the thing belongs> · removed by: <the design that removes it> · smaller because: <why, when the row builds the smaller fix>"
      exit 1
    fi
    # A fix, born of a finding or the orchestrator's own call, says which shared functions its change alters
    # the meaning of, or none, so every file that uses one is in its Files (searched below, once they are final). A
    # regression-born row is bounded by its suite. An absent line is never read as none.
    TA_CHANGES=""
    if [ -n "$TA_BORN_IDS$TA_BORN" ]; then
      TA_CHANGES="$(units_changes "$TA_PLAN" "$TA_ID")"
      case $? in
        0) ;;
        1) die "REFUSED — $TA_ID is $TA_OF, and its section states no changes line, so which shared functions its change alters is not said. The plan is unchanged and nothing is born. The edit is made $PLAN_EDIT_HOW. Write one of these lines in its section, ## $TA_ID — <its title>, then task-add $TA_ID again:"$'\n'"changes: <function>[, <function>]   (each shared function whose meaning the fix changes)"$'\n'"changes: none"
           exit 1 ;;
        *) die "REFUSED — $TA_ID's section reads changes: $(clean "$(plan_read_section "$TA_PLAN" "$TA_ID" changes 2>/dev/null)"), which is neither none nor a list of function names. The plan is unchanged and nothing is born. Write changes: <function>[, <function>], each name letters, digits and _, or changes: none, then task-add $TA_ID again."
           exit 1 ;;
      esac
    fi
    if [ -n "$TA_QUESTIONS" ]; then
      [ "$TA_KIND" = review ] || { die "REFUSED — the task cell of $TA_ID declares questions: $TA_QUESTIONS, and only a review row is dealt questions; $TA_ID is a $TA_KIND row. Nothing is born."; exit 1; }
      TA_QSEEN=""
      for TA_QW in $(printf '%s' "$TA_QUESTIONS" | tr ',' ' '); do
        proof_question_ok "$TA_QW" || { TA_QSEEN=bad; break; }
        case " $TA_QSEEN " in *" $TA_QW "*) TA_QSEEN=bad; break ;; esac
        TA_QSEEN="$TA_QSEEN $TA_QW"
      done
      case "$TA_QUESTIONS" in *[!a-z,]*|,*|*,|*,,*) TA_QSEEN=bad ;; esac
      if [ "$TA_QSEEN" = bad ]; then
        die "REFUSED — the task cell of $TA_ID declares questions: $TA_QUESTIONS, which is no list of questions: write evidence, adversarial or structure, each once, comma-separated with no space. Nothing is born."
        exit 1
      fi
      TA_QUESTIONS=""
      for TA_QW in $PROOF_QUESTIONS; do
        case " $TA_QSEEN " in *" $TA_QW "*) TA_QUESTIONS="${TA_QUESTIONS:+$TA_QUESTIONS,}$TA_QW" ;; esac
      done
    fi

    # A reader row (verify, test, review) whose Files name no record owes <record dir>/<id>.md, so a row reading it
    # waits on this one.
    # The Files cell is read as the dispatch wall will read the brief's `Files:` line, so a template slot or a bare word
    # is refused now, in the grammar's words. `—` declares nothing.
    # A review row's Files are its questions' records, one each: a cell naming none owes the rendered list
    # (`poker_review_records`). The first record named is the one deliver takes.
    TA_REV_ART=""
    if [ "$TA_KIND" = review ] && TA_REVIEW="$(poker_review_records "$TA_PLAN" "$REPO_REAL" "$TA_QUESTIONS")"; then
      TA_HAVE="$(printf '%s\n' "$TA_FILES" | tr ',' '\n' | awk '
        { gsub(/`/, ""); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "") }
        index($0, "record/") && /\.md$/ { n = split($0, p, "/"); b = p[n]; if (b !~ /\.progress\.md$/ && b != "assumptions.md" && !seen[$0]++) print $0 }')"
      if [ -z "$TA_HAVE" ]; then
        case "$TA_FILES" in ''|'—'|'-') TA_FILES="$TA_REVIEW" ;; *) TA_FILES="$TA_FILES, $TA_REVIEW" ;; esac
        TA_REV_ART="${TA_REVIEW%%,*}"
      else
        TA_REV_ART="$(printf '%s\n' "$TA_HAVE" | sed -n 1p)"
      fi
    fi
    poker_files_cell "$TA_ID" "$TA_KIND" "$TA_AGENT" "$TA_FILES" "$REPO_REAL" "$TA_PLAN"
    TA_FILES="$PFC_OUT"; TA_ART="$PFC_ART"
    # Each function the changes line names is searched by whole word in the tracked tree at the working head, outside
    # the docs root: a name no file holds is a misspelling, and every file that uses one must be in the Files.
    if [ -n "$TA_CHANGES" ]; then
      TA_AT="$(git -C "$REPO_REAL" rev-parse --verify -q "refs/heads/$(plan_working_branch "$TA_PLAN" 2>/dev/null)^{commit}" 2>/dev/null)" || TA_AT=HEAD
      # shellcheck disable=SC2086 # the names split on their line breaks: each is a function name, no space or glob in it
      if ! TA_USES="$(units_uses "$REPO_REAL" "$TA_AT" $TA_CHANGES)"; then
        die "task-add refused — git cannot search $TA_AT in $REPO_REAL for the functions $TA_ID changes; nothing is born. Run again: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID with the same operands"
        exit 2
      fi
      TA_NONE="$(printf '%s\n' "$TA_USES" | awk -F'\t' '$2 == "-" { printf "%s%s", (n++ ? ", " : ""), $1 }')"
      if [ -n "$TA_NONE" ]; then
        die "REFUSED — no tracked file outside the docs root holds $TA_NONE at ${TA_AT:0:12}, so $TA_ID's changes line names no function the code has: correct the spelling in its section, ## $TA_ID, then task-add $TA_ID again. The edit is made $PLAN_EDIT_HOW. Nothing is born."
        exit 1
      fi
      TA_OUTSIDE="$(printf '%s\n' "$TA_USES" | awk -F'\t' -v c="$TA_FILES" "$(_units_files_awk)"'
        NF < 3 || $2 == "-" || cell_covers(c, $2) { next }
        { if (!($2 in u)) o[++n] = $2; u[$2] = u[$2] (u[$2] == "" ? "" : ", ") $1 " at " $2 ":" $3 }
        END { for (i = 1; i <= n; i++) printf "%s%s (%s)", (i > 1 ? ", " : ""), o[i], u[o[i]] }')"
      if [ -n "$TA_OUTSIDE" ]; then
        die "REFUSED — $TA_ID changes $(printf '%s\n' "$TA_CHANGES" | paste -sd, - | sed 's/,/, /g'), and its Files do not hold: $TA_OUTSIDE; a fix that changes what a function means covers every file that uses it. The plan is unchanged and nothing is born. Add each file to its Files cell, then task-add $TA_ID again. The edit is made $PLAN_EDIT_HOW."
        exit 1
      fi
    fi

    # A review-born row passes two guards or is refused with the plan unchanged: (1) each cause it answers is called to be
    # fixed (`ta_called`), whatever its rating; (2) a fix whose section names the fix it follows (`units_returns`) is held at
    # a fault's second return. No count of fixes holds a fix: a run states its added tasks by cause. Each finding is read
    # from a registered reading's record (`finding_read`); the rating is the gravest, lowest S then on before off.
    TA_RETURN=""; TA_REMEDY=""; TA_CALL_ID=""; TA_DIAG=""
    if [ -n "$TA_BORN_IDS" ]; then
      TA_BEST=""
      for TA_BID in $(printf '%s' "$TA_BORN_IDS" | tr ',' ' '); do
        if ! finding_read "$TA_PLAN" "$REPO_REAL" "$TA_BID"; then
          die "task-add refused — $FR_WHY; nothing is born."
          exit 1
        fi
        ta_called "$TA_BID"
        case $? in
          0) ;;
          1) die "task-add refused — $(clean "$TA_BID") is $TA_NOT; nothing is born. To fix it: $TA_MAKE, then task-add $TA_ID again."
             exit 1 ;;
          *) poker_fold_unread "task-add $TA_ID with the same arguments" ;;
        esac
        # An S1, rated by finding_read above, is born whatever the passes, with no diagnosis past them.
        units_loop_stop "$TA_PLAN" "${TA_BID%#*}"; TA_LS=$?
        if [ "$TA_LS" = 0 ] && [ "$FR_S" != S1 ]; then
          poker_loop_ask "$TA_PLAN" "$REPO_REAL" task-add
          die "task-add refused — $POKER_LOOP_SAID No fix of a $UNITS_DIAG_Q finding is born before the person chooses, so nothing is born; then task-add $TA_ID again."
          exit 1
        fi
        units_diagnosis "$TA_PLAN" "${TA_BID%#*}"; TA_LS="$?:$TA_LS"
        case "$TA_LS" in
          *2*) poker_fold_unread "task-add $TA_ID with the same arguments" ;;
          0:*) case ",$TA_DIAG," in *",${UNITS_DIAG%%$'\t'*},"*) ;; *) [ -z "$UNITS_DIAG" ] || TA_DIAG="${TA_DIAG:+$TA_DIAG,}${UNITS_DIAG%%$'\t'*}" ;; esac ;;
          1:0) ;;
          1:*) die "task-add refused — $(clean "$UNITS_DIAG_REC") is a failed confirming read of $UNITS_DIAG_Q, after $(clean "$UNITS_DIAG_BEFORE") failed, and no diagnosis of $UNITS_DIAG_Q is recorded since its proof at $UNITS_DIAG_AT; nothing is born. Record the diagnosis, then task-add $TA_ID again: bash ${HOOK_DIR}/session-poker.sh diagnose $UNITS_DIAG_Q '<what the next fix changes>' --cause '<the cause behind the failures>' --belongs '<where it belongs>' --missed '<why the last attempt missed it>' --adds <minutes>"
             exit 1 ;;
        esac
        TA_RANK="${FR_S#S}$( [ "$FR_R" = on ] && printf 0 || printf 1 )"
        if [ -z "$TA_BEST" ] || [ "$TA_RANK" -lt "$TA_BEST" ]; then TA_BEST="$TA_RANK"; TA_BORN="review $FR_S $FR_R"; fi
      done
    fi
    TA_CELL_TASK="$TA_TASK"; TA_BY=""
    if [ -n "$TA_BORN$TA_BORN_SUITE" ]; then
      # A row on the orchestrator's own call stays before the release approval and inside the files the other rows
      # name, its tests aside: any tests/<name>.test.sh and any file under tests/lib/ is the fix's own to name. Past
      # either the fix is the person's.
      TA_THEIRS="so the fix is the person's to rule; $TA_ID stands in the plan unborn, the person's to remove"
      if [ "$TA_BORN" = own ]; then
        TA_BY=orchestrator
        if proof_approved "$TA_PLAN" release; then
          die "task-add refused — born: own comes after the release approval, $TA_THEIRS; needs: the person — their ruling."
          exit 1
        fi
        TA_IN=$'\n'"$(_units_files_tokens "$(units_rows "$TA_PLAN" 2>/dev/null | awk -F'\t' -v r="$TA_ID" '$1 != r { printf "%s, ", $9 }')")"$'\n'
        TA_OUT=""
        while IFS= read -r TA_PATH; do
          case "$TA_PATH" in ''|.bionic/*|record/*|tests/lib/?*) continue ;; tests/*/*) ;; tests/?*.test.sh) continue ;; esac
          case " $REGISTRY_FILES " in *" $TA_PATH "*) continue ;; esac
          case "$TA_IN" in *$'\n'"$TA_PATH"$'\n'*) ;; *) TA_OUT="${TA_OUT:+$TA_OUT, }$TA_PATH" ;; esac
        done <<EOF
$(_units_files_tokens "$TA_FILES")
EOF
        # Files outside the plan's change what the release contains, which only an amended plan the person approves
        # admits; inside them the row is reported, never amended.
        if [ -n "$TA_OUT" ]; then
          TA_RED="$(_proof_last_read "$TA_PLAN" regression owed)"
          die "task-add refused — born: own names files outside the plan's: $TA_OUT, so it changes what the release contains, the person's to approve: take ' · born: own' out of $TA_ID's task cell, show the change with bash ${HOOK_DIR}/session-poker.sh plan-amend, and on the person's approve plan, task-add $TA_ID again. $TA_ID stands in the plan unborn until then. A fix born of a failed whole run is born of it: end its task cell with ' · born: regression' and run: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID --born regression:${TA_RED%%,*}"
          exit 1
        fi
      fi
      TA_RETURN=""; TA_REMEDY=""
      # A fix's section may say `follows: <row>`, the earlier fix it answers; the fixes it names in turn make the chain.
      # A row that follows a fix which itself follows one is a fault's second return: refused until its section states
      # the cause and the remedy, it goes ahead on a call the second opinion has weighed. Any other fix is unasked.
      TA_CHAIN="$(units_returns "$TA_PLAN" "$TA_ID")"; TA_RC=$?
      case "$TA_RC" in
        0) ;;
        2) poker_fold_unread "task-add $TA_ID with the same arguments" ;;
        3) die "task-add refused — the section of $TA_ID reads follows: $(clean "$(plan_read_section "$TA_PLAN" "$TA_ID" follows 2>/dev/null)"), which names no row; nothing is born. Write follows: <row>, the earlier fix this one answers, or take the line out, then task-add $TA_ID again. The edit is made $PLAN_EDIT_HOW."
           exit 1 ;;
        4) die "task-add refused — the section of $TA_ID says it follows $(clean "$TA_CHAIN"), and no born event of the run names that row as a fix; nothing is born. Name the fix this one answers, or take the follows: line out, then task-add $TA_ID again. The edit is made $PLAN_EDIT_HOW."
           exit 1 ;;
        *) die "task-add refused — the section of $TA_ID says it follows $(clean "$TA_CHAIN"), which is itself or a fix that follows $TA_ID; nothing is born. Name an earlier fix, then task-add $TA_ID again. The edit is made $PLAN_EDIT_HOW."
           exit 1 ;;
      esac
      if [ "$(printf '%s' "$TA_CHAIN" | awk 'NF { n++ } END { print n + 0 }')" -ge 2 ]; then
        TA_F1="$(printf '%s\n' "$TA_CHAIN" | sed -n 1p)"; TA_F0="$(printf '%s\n' "$TA_CHAIN" | sed -n 2p)"
        TA_REMEDY="$(plan_read_section "$TA_PLAN" "$TA_ID" remedy 2>/dev/null)" || TA_REMEDY=""
        TA_RETURN="a second return of one fault: $TA_ID follows $TA_F1, which follows $TA_F0"
        TA_LACK=""; [ -n "$TA_CAUSE" ] || TA_LACK="cause"; [ -n "$TA_REMEDY" ] || TA_LACK="${TA_LACK:+$TA_LACK or }remedy"
        if [ -n "$TA_LACK" ]; then
          die "task-add refused — $TA_RETURN, and its section states no $TA_LACK line; $TA_ID stands in the plan unborn, the person's to remove. The edit is made $PLAN_EDIT_HOW. Write these lines in its section, ## $TA_ID — <its title>, in your words, then task-add $TA_ID again:"$'\n'"cause: <why the fault came back after $TA_F1>"$'\n'"remedy: <the change to the design that removes the fault, not another patch of it>"
          exit 1
        fi
        if [ -z "${TA_CALL:-}" ]; then
          die "task-add refused — $TA_RETURN; $TA_ID stands in the plan unborn, the person's to remove; register it on your call, once the second opinion is asked whether its remedy changes the design: task-add $TA_ID --born … --call '<what changed in the approach>' --cause '<why>' --belongs '<where>'"
          exit 1
        fi
      fi
      if [ -n "${TA_CALL:-}" ] && [ -z "$TA_RETURN" ]; then
        die "task-add refused — --call registers a second return of one fault, and $TA_ID is none: its section names no fix that follows a fix; task-add $TA_ID again without --call, --cause, --belongs and --kept."
        exit 1
      fi
      [ -z "$TA_BORN" ] || TA_CELL_TASK="$TA_CELL_TASK · born: ${TA_BORN%% *}"
    fi
    # A floor-born marker is admitted only with a recorded red behind it (`born_floor_backing`), and names it:
    # ` of=regression` or ` of=break@<12-hex>`.
    TA_BORN_OF=""
    if [ -n "$TA_BORN_SUITE" ]; then
      if ! born_floor_backing "$TA_PLAN" "$TA_BORN_SUITE"; then
        die "task-add refused — born: regression $TA_BORN_SUITE names no red the machine recorded${BFB_UNITS:+; the breaks on record name $BFB_UNITS}; it is admitted when a break the follower named holds $TA_BORN_SUITE, or when the plan's regression proof owes it (it owes ${BFB_OWED:-nothing}; bash ${HOOK_DIR}/session-poker.sh proof-add regression <log>, of a whole run made by hand that left it red); $TA_ID stands in the plan unborn, the person's to remove."
        exit 1
      fi
      TA_BORN_OF="$BFB_OF"; TA_CELL_TASK="$TA_CELL_TASK · born: regression"
    fi

    [ -z "$TA_QUESTIONS" ] || TA_CELL_TASK="$TA_CELL_TASK · questions: $TA_QUESTIONS"
    TA_ART_CELL=""
    if [ -n "$TA_REV_ART" ] && pv_header_cells "$TA_PLAN" tasks | /usr/bin/grep -ix artifact >/dev/null; then TA_ART_CELL="$TA_REV_ART"; fi
    ta_none() { case "$1" in ''|'—'|'-') printf '—' ;; *) printf '%s' "$1" ;; esac; }
    TA_SHORT=""
    [ "$(ta_none "$TA_FILES")" = "$(ta_none "$TA_READ_FILES")" ] || TA_SHORT="${TA_SHORT}, its Files"
    [ "$TA_CELL_TASK" = "$TA_CELL" ] || TA_SHORT="${TA_SHORT}, its task cell's tags"
    [ -z "$TA_ART_CELL" ] || [ "$TA_ART_CELL" = "$(ta_cell artifact)" ] || TA_SHORT="${TA_SHORT}, its artifact"
    # The row as task-add accepts it meets the plan's own write check before anything is written, its faults named at
    # once; a fault in a row the approved plan holds unchanged was judged at its approval, so it is noted, not refused.
    if [ -n "$TA_SHORT" ]; then
      TA_COPY="$(mktemp "${TMPDIR:-/tmp}/bionic-row.XXXXXX")" || poker_unwritten "a scratch file in ${TMPDIR:-/tmp}" "task-add $TA_ID"
      TA_LINE="$(ta_line "$TA_ID" files="$(ta_none "$TA_FILES")" task="$TA_CELL_TASK" ${TA_ART_CELL:+artifact="$TA_ART_CELL"})"
      awk -v id="$TA_ID" -v line="$TA_LINE" '/^## / { t = ($0 ~ /^## [Tt]asks[ \t]*$/) }
        t && $0 ~ /^[ \t]*[|]/ { c = $0; sub(/^[ \t]*[|][ \t]*/, "", c); sub(/[ \t]*[|].*/, "", c); if (c == id) { print line; next } } { print }' \
        "$TA_PLAN" > "$TA_COPY"
      TA_VIOL="$(units_runnable_of "$TA_PLAN" "$TA_COPY")"; TA_RC=$?; rm -f "$TA_COPY"
    else
      TA_VIOL="$(units_runnable "$TA_PLAN")"; TA_RC=$?
    fi
    [ "$TA_RC" -lt 2 ] || { die "REFUSED — $TA_VIOL; nothing is born. Fix: reinstall bionic, then task-add $TA_ID again."; exit 1; }
    TA_JROW="$TA_ID"
    if bionic_need owed.sh owed_plan_rows && TA_CHG="$(owed_plan_rows "$TA_PLAN" 2>/dev/null)" \
       && ! printf '%s\n' "$TA_CHG" | awk -F'\t' -v r="$TA_ID" '$1 == r && ($2 == "added" || $2 == "changed") { f = 1 } END { exit !f }'; then
      TA_JROW=""
    fi
    TA_FAULTS="$(printf '%s\n' "$TA_VIOL" | units_judged "$TA_JROW" "$TA_VIOL")"
    if case "$TA_FAULTS" in refuse*|*$'\n'refuse*) true ;; *) false ;; esac; then
      die "REFUSED — $TA_ID cannot run as written; nothing is born. Edit it $PLAN_EDIT_HOW, then task-add $TA_ID again:"
      printf '%s\n' "$TA_FAULTS" | sed -n 's/^refuse\t//p' >&2
      exit 1
    fi
    if [ -n "$TA_SHORT" ]; then
      die "REFUSED — $TA_ID is short of the row task-add accepts: ${TA_SHORT#, }. The plan is unchanged and nothing is born. The edit is made $PLAN_EDIT_HOW. Edit the ## Tasks table to these lines, $TA_ID first, then task-add $TA_ID again:"
      ta_line "$TA_ID" files="$(ta_none "$TA_FILES")" task="$TA_CELL_TASK" ${TA_ART_CELL:+artifact="$TA_ART_CELL"} >&2
      exit 1
    fi
    TA_VIOL="$(units_validate "$TA_PLAN" 2>&1)"
    if [ -n "$TA_VIOL" ]; then
      die "REFUSED — the ## Tasks table holding $TA_ID breaks the Task invariants; nothing is born:"
      printf '%s\n' "$TA_VIOL" >&2
      exit 1
    fi
    poker_say_notes "judged at the plan's approval, so not refused" "$TA_FAULTS"

    TA_MIN=""
    if [ "$TA_BORN" = own ] || { [ -n "${TA_CALL:-}" ] && [ -n "$TA_RETURN" ]; }; then
      TA_MIN="$(plan_row_minutes "$TA_PLAN" "$TA_ID")" || {
        die "task-add refused — $TA_ID's size cell states no minutes, and the call that registers it records the minutes it adds; $TA_ID stands in the plan unborn until its size is a whole number of minutes. Nothing was written. Fix: write its minutes in that cell, then run it again: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID with the same flags."
        exit 1
      }
    fi
    if [ "$TA_BORN" = own ]; then
      TA_DECIDED="$(plan_read_section "$TA_PLAN" "$TA_ID" | awk 'NF { sub(/\. .*/, "."); print; exit }')"
      TA_BELONGS="$(printf '%s\n' "$TA_CAUSE" | awk -F' · ' '{ for (i = 2; i <= NF; i++) if (sub(/^belongs: */, "", $i)) print $i }')"
      ruling_call "$TA_PLAN" - "$TA_DECIDED" "row=$TA_ID" "cause=${TA_CAUSE%%" · "*}" "belongs=$TA_BELONGS" "adds=$TA_MIN" by=task-add >/dev/null \
        || { TA_RC=$?; DIE_SAID="— its own call is not recorded"; exit "$TA_RC"; }
    fi
    if [ -n "${TA_CALL:-}" ] && [ -n "$TA_RETURN" ]; then
      TA_CALL_ID="$(ruling_call "$TA_PLAN" - "$TA_CALL — remedy: $TA_REMEDY" "row=$TA_ID" ${TA_CALL_FACTS[@]+"${TA_CALL_FACTS[@]}"} "adds=$TA_MIN" by=fourth-fix)" \
        || { TA_RC=$?; DIE_SAID="— its call on a second return is not recorded"; exit "$TA_RC"; }
    fi
    if ! units_born_event "$TA_PLAN" "$TA_ID" "${TA_BORN}${TA_BORN_SUITE:+regression ${TA_BORN_SUITE//|/%7C}}" \
         "${TA_BORN_IDS}${TA_BORN_SUITE:+$TA_BORN_OF}" "${TA_BORN_SUITE:+$BFB_ROWS}" "$TA_BY" \
         "$(units_section_sum "$TA_PLAN" "$TA_ID")" "$TA_DIAG"; then
      die "task-add — the born event of $TA_ID could not be appended to the run's log; the row reads as born by no review or regression until it is. Run task-add $TA_ID again."
      exit 1
    fi
    say "task-add — $TA_ID is born: its born event is in the run's log, and $TA_PLAN is unchanged."
    [ -z "$TA_RETURN" ] || say "task-add — $TA_ID is $TA_RETURN."
    [ -z "$TA_DIAG" ] || say "task-add — $TA_ID carries the diagnosis ${TA_DIAG//,/, }: the next review brief of its question holds it."
    [ -z "$TA_CALL_ID" ] || say "task-add — $TA_ID's second return is the orchestrator's call $TA_CALL_ID; the release approval lists it."
    [ -z "$TA_ART" ] || say "task-add — $TA_ID is a $TA_KIND row: its Files carry its record artifact, $TA_ART."
    [ -z "$TA_REV_ART" ] || say "task-add — $TA_ID is a review row: its Files carry one record per question it is dealt${TA_ART_CELL:+, its artifact cell the first, $TA_ART_CELL}."
    [ -z "$TA_BORN" ] || [ "$TA_BORN" = own ] || say "task-add — $TA_ID is review-born ($TA_BORN); say so in the review findings disposition."
    [ -z "$TA_BORN_SUITE" ] || say "task-add — $TA_ID is regression-born ($TA_BORN_SUITE), backed by of=$TA_BORN_OF: its landing holds every review's cover (D9)."
    for TA_BID in $(printf '%s' "$TA_BORN_IDS" | tr ',' ' '); do
      poker_owed_close "$REPO_REAL" "$(finding_owed_key "$TA_BID")" "task-add $TA_ID"
      say "task-add — $TA_ID answers $(clean "$TA_BID")"
    done
    # The last line names the task-list entry the turn owes, by the row's title, appended at the end. Under start,
    # start says it last.
    [ -n "${ST_ID:-}" ] || say "task-add — owed: create the task-list entry $TA_STEP/$TA_ID: $(clean_whole "$(plan_task_title "$TA_CELL_TASK")") at the end of the list."
    exit 0
  }

  # diagnose: the orchestrator's call on why a question's fixes do not converge, owed once its confirming read fails
  # (`units_diagnosis`) and written by the one writer of calls, which asks the second opinion first. 1 refused, 2 unread.
  poker_verb_diagnose() {
    plan_verb_open diagnose
    if ! bionic_need proof.sh proof_question_ok || ! proof_question_ok "$DG_Q"; then
      die "REFUSED — '$(clean "$DG_Q")' is no question a review reads. Nothing was written. Run again naming evidence, adversarial or structure: bash ${HOOK_DIR}/session-poker.sh diagnose <question> with the same facts"
      exit 1
    fi
    units_loop_stop "$PV_PLAN" "$DG_Q"; DG_RC=$?
    if [ "$DG_RC" = 2 ]; then
      poker_fold_unread "diagnose with the same arguments"
    fi
    if [ -z "$UNITS_DIAG_Q" ]; then
      die "REFUSED — no failed confirming read of $DG_Q is the newest reading: a first failed reading's findings are fixed directly, and a diagnosis answers a reading that failed again after them. Nothing was written. Fix the findings directly: bash ${HOOK_DIR}/session-poker.sh task-add --findings <record>"
      exit 1
    fi
    if [ "$DG_RC" = 0 ]; then
      poker_loop_ask "$PV_PLAN" "$PV_REPO" diagnose
      die "REFUSED — $POKER_LOOP_SAID Nothing was written. needs: the person — their grant of passes or the waiver."
      exit 1
    elif [ -n "$UNITS_LOOP_FULL" ]; then
      die "REFUSED — the passes of $DG_Q are full: $UNITS_LOOP_N diagnoses, the cap of $UNITS_LOOP_CAP. Nothing was written. The fixes of ${UNITS_DIAG%%$'\t'*} go ahead: bash ${HOOK_DIR}/session-poker.sh task-add --findings <record>; if the next reading fails, the person is asked."
      exit 1
    fi
    DG_ID="$(ruling_call "$PV_PLAN" - "$DG_TEXT" "question=$DG_Q" "missed=$DG_MISSED" ${RULE_PARTS[@]+"${RULE_PARTS[@]}"} by=diagnosis)" \
      || exit "$?"
    say "diagnose — $DG_ID recorded for $DG_Q, after $(clean "$UNITS_DIAG_REC") failed: each fix of its findings born from now carries it, the next review brief of $DG_Q holds it, and the release approval lists it."
    exit 0
  }

  # poker_loop_ask <plan> <repo> [<verb>] -> after units_loop_stop's 0, the review's one passes ask: 0, POKER_LOOP_SAID
  # and OWED_PROMPT while it is open, its first text kept; 1 unread. A question waived since its last failed reading
  # owes no fix and no diagnosis, so POKER_LOOP_SAID says so and <verb>, if named, is refused and the process exits 1.
  poker_loop_ask() {
    local q="$UNITS_DIAG_Q" ev rs fs ds said
    OWED_PROMPT=""; POKER_LOOP_SAID=""
    if [ -n "$UNITS_LOOP_WAIVED" ]; then
      POKER_LOOP_SAID="$q is waived: the person waived it after $UNITS_DIAG_REC failed, and is asked again only once a reading of $q fails after that."
      [ -n "${3:-}" ] || return 0
      die "$3 refused — $POKER_LOOP_SAID No fix and no diagnosis of $q is owed after the waiver, so nothing was written. Go on: bash ${HOOK_DIR}/session-poker.sh tick says what is next."
      exit 1
    fi
    bionic_need owed.sh owed_findings_said && ev="$(reader_events "$1")" || return 1
    rs="$(printf '%s\n' "$ev" | awk -F'|' -v q="$q" "$_LINE_FIELDS_AWK"'line_kv("ev") == "proof" && line_kv("question") == q { printf " %s ", line_kv("evidence") }')"
    fs="$(owed_findings_said "$1" "$2" 2>/dev/null | awk -v rs="$rs" '{ r = $1; sub(/#[0-9]+$/, "", r) }
      index(rs, " " r " ") && $4 !~ /^(fixed|waived)$/ { t = $0; sub(/^[^"]*"/, "", t); sub(/"$/, "", t); printf "%s%s %s %s %s", (n++ ? "; " : ""), $1, $2, $3, t }')"
    ds="$(printf '%s\n' "$UNITS_LOOP" | awk -F'\t' 'NF { printf "%s%s (%s)", (n++ ? "; " : ""), $1, $4 }')"
    OWED_ROOT="$2" OWED_PLAN="$1" owed_open --answers "passes <n>" budget:passes "passes of the review loop" \
      "$q failed again at $UNITS_DIAG_REC, the review's passes of the loop spent ($UNITS_LOOP_N of $UNITS_LOOP_CAP). Diagnoses: ${ds:-none}. Open findings: ${fs:-none}. More passes for every question of the review, or waive $q?" >/dev/null 2>&1
    said="$(OWED_ROOT="$2" OWED_PLAN="$1" owed_said budget:passes)" || said=""
    POKER_LOOP_SAID="The review's passes are spent: $UNITS_DIAG_REC failed past the cap of $UNITS_LOOP_CAP.${said:+ $said} The grant: bash ${HOOK_DIR}/session-poker.sh approve raise passes --to <n> --adds <minutes>; or the waiver: bash ${HOOK_DIR}/session-poker.sh waive $q --why '<reason>'."
    [ -n "${3:-}" ] || say "$POKER_LOOP_SAID"
  }

  # poker_finding_lines <plan> <docs root> <record> [<fixes>] [<numbers>] -> `finding <record>#<n>: <S> <reach> <where> <title>`
  # per finding of its registered reading in order, each followed by a `fix <row>: <record>#<n>, landed at <commit>` line per fix
  # of it among <fixes> (proof_fixed's lines); <numbers>, comma-joined, keeps those findings alone. Nothing unread.
  poker_finding_lines() {
    proof_registered "$1" "$2" "$3" || return 0
    printf '%s\n' "$_PROOF_GOT" | PBF_E="$3" PBF_F="${4:-}" PBF_N="${5:-}" awk -F'\t' '
      BEGIN { e = ENVIRON["PBF_E"]; n = split(ENVIRON["PBF_F"], L, "\n")
        for (i = 1; i <= n; i++) if (split(L[i], f, "\t") >= 3) fx[f[1]] = fx[f[1]] "\nfix " f[2] ": " f[1] ", landed at " f[3]
        m = split(ENVIRON["PBF_N"], W, ","); for (i = 1; i <= m; i++) want[W[i]] = 1 }
      NF >= 6 && (!m || ($1 in want)) { printf "finding %s#%s: %s %s %s %s%s\n", e, $1, $2, $3, $4, $6, fx[e "#" $1] }'
  }

  # poker_fix_class_words -> the words a fix is briefed with, read from the builder role page that carries them, so the
  # brief and the page say one text (agents-src/blocks/fix-class.md); 1 when the page holds none.
  poker_fix_class_words() {
    local file="${HOOK_DIR}/../agents/implementor.md" w
    [ -r "$file" ] || return 1
    w="$(awk '/^<!-- FIX-CLASS-END -->$/ { f = 0 } f; /^<!-- FIX-CLASS-BEGIN -->$/ { f = 1 }' "$file")"
    [ -n "$w" ] && printf '%s\n' "$w"
  }

  # poker_brief_fix_class <plan> <row> <docs root> -> PBF_LINES: each finding the row's birth names, by its record in the
  # record's order, then the words that ask for the finding's class and every case of it; nothing for a row born of no
  # finding. 1 when the words cannot be read.
  poker_brief_fix_class() {
    local born rec ns got w
    PBF_LINES=""
    bionic_need units.sh units_born_findings && bionic_need proof.sh proof_registered || return 1
    born="$(units_born_findings "$1" 2>/dev/null | awk -F'\t' -v r="$2" '
      $1 == r { k = $3; n = k; sub(/#[0-9]+$/, "", k); sub(/^.*#/, "", n); if (!(k in ns)) { o[++c] = k; ns[k] = n } else ns[k] = ns[k] "," n }
      END { for (i = 1; i <= c; i++) print o[i] "\t" ns[o[i]] }')"
    [ -n "$born" ] || return 0
    w="$(poker_fix_class_words)" && _proof_reviews_load "$1" || return 1
    while IFS='	' read -r rec ns; do
      [ -n "$rec" ] || continue
      got="$(poker_finding_lines "$1" "$3" "$rec" "" "$ns")"
      [ -z "$got" ] || PBF_LINES="$PBF_LINES${PBF_LINES:+$'\n'}$got"
    done <<PBF_BORN
$born
PBF_BORN
    PBF_LINES="$PBF_LINES${PBF_LINES:+$'\n'}$w"
  }

  # poker_brief_fixes <plan> <repo> <head> <questions> <docs root> -> PBF_FROM, `<question>\t<head>` for each
  # question whose failed reading every fix answers, and PBF_LINES, that reading with each finding and the fix tasks that
  # landed for it; 1 when the judge cannot read the run. Such a question is read again over the fixes alone.
  poker_brief_fixes() {
    local fs fixed u q ev h got
    PBF_FROM=""; PBF_LINES=""
    bionic_need proof.sh facts_state && got="$(proof_readings_derived "$1" "$2")" || return 1
    got="$(printf '%s\n' "$got" | awk -F'|' -v qs=",$4," "$_LINE_FIELDS_AWK"'
      line_kv("ev") == "proof" && line_kv("result") ~ /^(fail|unweighed)$/ && index(qs, "," line_kv("question") ",") { print line_kv("question") "\t" line_kv("evidence") "\t" line_kv("head") }')"
    [ -n "$3" ] && [ -n "$got" ] || return 0
    # Loaded in this shell, so every answer below shares the one read of the reviews.
    _proof_reviews_load "$1" || return 1
    fs="$(facts_state "$1" "$3" 2>/dev/null)"; [ $? -ne 2 ] && fixed="$(proof_fixed "$1" "$2")" || return 1
    u="$(printf '%s\n' "$fs" | awk -F'\t' -v qs=",$4," '$1 == "review" && $5 == "failing" && $7 == "unconfirmed" && index(qs, "," $2 ",") && !s[$2]++ { print $2 "\t" $6 }')"
    [ -n "$u" ] || return 0
    u="$(printf '%s\n' "$got" | PBF_U="$u" awk -F'\t' '
      BEGIN { n = split(ENVIRON["PBF_U"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], x, "\t") == 2) { o[++k] = x[1]; ev[x[1]] = x[2] } }
      ($1 in ev) && $2 == ev[$1] { h[$1] = $3 }
      END { for (i = 1; i <= k; i++) if (o[i] in h) print o[i] "\t" ev[o[i]] "\t" h[o[i]] }')"
    while IFS='	' read -r q ev h; do
      [ -n "$q" ] || continue
      PBF_FROM="$PBF_FROM$q	$h"$'\n'
      got="$(poker_finding_lines "$1" "$5" "$ev" "$fixed")"
      PBF_LINES="$PBF_LINES${PBF_LINES:+$'\n'}Failed reading ($q): $ev at $h${got:+$'\n'$got}"
      # A failed confirming read's diagnosis is what its fixes set out to remove, so the reader is asked of it too.
      units_diagnosis "$1" "$ev" || [ $? -eq 1 ] || return 1
      [ -z "$UNITS_DIAG" ] || PBF_LINES="$PBF_LINES$(printf '%s\n' "$UNITS_DIAG" | awk -F'\t' '{ printf "\nDiagnosis %s (%s): the cause, %s · where it belongs, %s · why the last attempt missed it, %s · what the fixes change, %s", $1, $2, $4, $5, $6, $7 }')"$'\n'"Is the cause gone? Say in your record whether the working head still holds this cause, beside each finding above."
    done <<PBF_EOF
$u
PBF_EOF
  }

  # brief: one file per dispatch, record/<wave>/briefs/<name>.md, <name> the agent's (given, else the one the fill
  # hands the row on this session's roster). All rendered: the scaffold from the cells, the judgment from the task's
  # section (`plan_read_section`), the review range, Questions and Lands-red from the reader. A judgment the plan
  # lacks is said in words; supply it by writing the section and rendering again. The plan is never changed.
  # A refusal writes nothing: exit 1 for what the plan, the log or the name holds, 2 for what cannot be had.
  poker_verb_brief() {
    plan_verb_open brief
    if ! plan_verb_id_ok "$BRF_ID"; then
      die "REFUSED — '$(clean "$BRF_ID")' is not one row id: an id is one token of letters, digits, '.', '_' or '-', beginning with a letter or a digit. Nothing was written."
      exit 1
    fi
    if ! bionic_need plan-read.sh plan_read_section; then
      poker_unloaded "lib/plan-read.sh" "brief $BRF_ID"
    fi
    BRF_ROWS="$(plan_read_rows "$PV_PLAN" Tasks 2>/dev/null)" || BRF_ROWS=""
    if [ -z "$BRF_ROWS" ]; then
      die "REFUSED — $PV_PLAN carries no ## Tasks table with a row, so there is nothing to render. Nothing was written."
      exit 1
    fi
    BRF_N="$(printf '%s\n' "$BRF_ROWS" | awk -F'\t' -v k="id=$BRF_ID" '$1 == k' | wc -l | tr -d ' ')"
    if [ "$BRF_N" -ne 1 ]; then
      BRF_IDS="$(printf '%s\n' "$BRF_ROWS" | awk -F'\t' '{ sub(/^id=/, "", $1); printf "%s%s", (n++ ? ", " : ""), $1 }')"
      BRF_EG="$(printf '%s\n' "$BRF_ROWS" | awk -F'\t' '{ for (i = 2; i <= NF; i++) if ($i == "status=pending") { sub(/^id=/, "", $1); print $1; exit } }')"
      [ -n "$BRF_EG" ] || BRF_EG="$(printf '%s\n' "$BRF_ROWS" | awk -F'\t' 'NR == 1 { sub(/^id=/, "", $1); print $1 }')"
      if [ "$BRF_N" -eq 0 ]; then
        die "REFUSED — the plan has no row $(clean "$BRF_ID"). Its rows: $BRF_IDS. Write: bash ${HOOK_DIR}/session-poker.sh brief $BRF_EG. Nothing was written."
      else
        die "REFUSED — the ## Tasks table carries the row $BRF_ID $BRF_N times; which one is meant is not the verb's to guess. Nothing was written."
      fi
      exit 1
    fi
    BRF_LABELS="$(poker_brief_labels)" || BRF_LABELS=""
    if [ -z "$BRF_LABELS" ]; then
      poker_unread "the shipped scaffold (${HOOK_DIR}/../skills/canonical-sdlc/dispatch.md, its ### Scaffold fence, which a brief is rendered from)" "brief $BRF_ID $BRF_NAME"
    fi
    BRF_CELLS="$(plan_read_row "$PV_PLAN" Tasks id "$BRF_ID")"
    brf_cell() { printf '%s\n' "$BRF_CELLS" | awk -v k="$1=" 'index($0, k) == 1 { print substr($0, length(k) + 1); exit }'; }
    BRF_TASK="$(brf_cell task)"; BRF_KIND="$(brf_cell kind)"; BRF_STEP="$(brf_cell step)"; BRF_SIZE="$(brf_cell size)"
    BRF_FILES="$(brf_cell files)"; BRF_SERVES="$(brf_cell serves)"; BRF_DEPS="$(brf_cell deps)"
    BRF_QS=""
    if [ "$BRF_KIND" = review ]; then
      BRF_QS="$(units_questions "$(printf '%s\t%s\t%s\t%s' "$BRF_ID" "$BRF_STEP" "$BRF_KIND" "$BRF_TASK")")"
      BRF_FILES="$(poker_review_reread "$PV_PLAN" "$PV_REPO" "$BRF_QS" "$BRF_FILES")"
    fi
    BRF_WAVE="$(proof_plan_slug "$PV_PLAN")"
    BRF_DOCS="$(docs_root "$PV_REPO")"
    BRF_RECDIR="$BRF_DOCS/record/$BRF_WAVE"
    case "$BRF_RECDIR" in "$PV_REPO"/*) BRF_RECREL="${BRF_RECDIR#"$PV_REPO"/}" ;; *) BRF_RECREL="$BRF_RECDIR" ;; esac
    bionic_need line.sh line_held && bionic_need reader.sh reader_kept_read

    # A re-dispatch gets its own file, so the record keeps what each agent was given; the name must be one the
    # dispatch wall binds to this row (the id, or the id behind a prefix).
    [ -n "${BRF_NAME:-}" ] || BRF_NAME="$(fill_name "$(roster_path "$PV_REPO" "$(session_id)")" "$BRF_ID")"
    if ! plan_verb_id_ok "$BRF_NAME" || ! fill_row_launched "$BRF_ID" "$BRF_NAME"; then
      die "REFUSED — '$(clean "$BRF_NAME")' is not a name of row $BRF_ID: the dispatch wall binds a name to the row it ends with (the id, or <prefix>-$BRF_ID, with -r<n> for a re-dispatch). Nothing was written. Run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID <prefix>-$BRF_ID"
      exit 1
    fi
    BRF_OUT="$BRF_RECDIR/briefs/$BRF_NAME.md"
    if ! bionic_need brief.sh brief_contract || ! declare -F brief_mark >/dev/null 2>&1; then
      poker_unloaded "lib/brief.sh" "brief $BRF_ID $BRF_NAME"
    fi
    # The mark names the row and the name; a file this verb wrote is known by the mark's opening words whatever its sum.
    BRF_MARKED="<!-- brief: rendered from row $BRF_ID for $BRF_NAME;"
    if [ -e "$BRF_OUT" ] && case "$(head -1 "$BRF_OUT" 2>/dev/null)" in "$BRF_MARKED"*) false ;; *) true ;; esac; then
      die "REFUSED — ${BRF_OUT#"$PV_REPO"/} was not rendered by this verb for row $BRF_ID: it is part of the run's record and is kept as written. Render the row under the name its agent is dispatched as: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID <name>. Nothing was written."
      exit 1
    fi

    # The section is the judgment, every line; a label typed there would be a second answer.
    BRF_SEC="$(plan_read_section "$PV_PLAN" "$BRF_ID")" && BRF_HASSEC=1 || BRF_HASSEC=""
    units_section_kept "$PV_PLAN" "$BRF_ID"; BRF_KEPT=$?
    [ "$BRF_KEPT" -ne 3 ] || poker_unkept "$PV_PLAN" "$BRF_ID's section has no approved text to be judged against"
    [ "$BRF_KEPT" -lt 2 ] || poker_fold_unread "brief $BRF_ID $BRF_NAME"
    if [ "$BRF_KEPT" -eq 1 ]; then
      die "REFUSED — $BRF_ID's section differs from the one $UNITS_KEPT, and a brief is rendered only from what was approved or recorded. Nothing was written. Put the section back as it was $UNITS_KEPT and render again; a change reaches its writer as a ruling: bash ${HOOK_DIR}/session-poker.sh rule $BRF_NAME '<the change>' --cause '<why>' --belongs '$BRF_ID' --adds <minutes>"
      exit 1
    fi
    BRF_JUDG="$(printf '%s\n' "$BRF_SEC" | awk 'NF { n++ } n')"
    BRF_TYPED="$(printf '%s\n' "$BRF_JUDG" | awk -v labs="$(printf '%s\n' "$BRF_LABELS" | tr '\n' '|')" '
      BEGIN { n = split(labs, L, "|"); for (i = 1; i <= n; i++) if (L[i] != "") lab[tolower(L[i])] = L[i] }
      { s = $0; sub(/^[ \t]*/, "", s); e = index(s, ":"); if (e > 1 && (tolower(substr(s, 1, e - 1)) in lab)) { print substr(s, 1, e); exit } }')"
    if [ -n "$BRF_TYPED" ]; then
      die "REFUSED — the plan's section for $BRF_ID types the contract label $BRF_TYPED, and a brief's contract is rendered, never typed: take the line out of the section (widen a live dispatch with amend <name>). Nothing was written. Then run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID $BRF_NAME"
      exit 1
    fi

    # The artifact: the row's `artifact` cell, the ledger's, the Files entry named for the row, the first record
    # entry, then the record the task names. One path or nothing.
    BRF_ART=""
    BRF_ACELL="$(brf_cell artifact)"
    if ! poker_brief_none "$BRF_ACELL"; then
      case "$BRF_ACELL" in *[[:space:],]*) : ;; *) BRF_ART="$BRF_ACELL" ;; esac
    fi
    BRF_LEDGER="$(plan_read_row "$PV_PLAN" "Dispatch ledger" id "$BRF_ID" 2>/dev/null | sed -n 's/^artifact=//p')"
    if [ -z "$BRF_ART" ] && ! poker_brief_none "$BRF_LEDGER"; then
      case "$BRF_LEDGER" in *[[:space:],]*) : ;; *) BRF_ART="$BRF_LEDGER" ;; esac
    fi
    [ -n "$BRF_ART" ] || BRF_ART="$(poker_brief_record_entry "$BRF_FILES" artifact "$BRF_ID")"
    [ -n "$BRF_ART" ] || BRF_ART="$(poker_brief_task_record "$BRF_TASK")"
    [ "$BRF_KIND" != review ] || BRF_ART="$(poker_review_reread "$PV_PLAN" "$PV_REPO" "$BRF_QS" "$BRF_ART")"
    BRF_FILES_LINE="$BRF_FILES"
    if [ -z "$BRF_ART" ] && poker_reader_kind "$BRF_KIND"; then
      BRF_ART="$BRF_RECREL/$BRF_ID.md"
      if poker_brief_none "$BRF_FILES"; then BRF_FILES_LINE="$BRF_ART"; else BRF_FILES_LINE="$BRF_FILES, $BRF_ART"; fi
    fi

    BRF_WB="$(plan_working_branch "$PV_PLAN")"; BRF_SHA=""
    if [ -z "$BRF_WB" ]; then
      BRF_HEAD="(the plan names no working branch)"
    else
      BRF_SHA="$(git -C "$PV_REPO" rev-parse --verify -q "refs/heads/$BRF_WB^{commit}" 2>/dev/null)" || BRF_SHA=""
      if [ -n "$BRF_SHA" ]; then BRF_HEAD="$BRF_SHA ($(clean "$BRF_WB"))"; else BRF_HEAD="(no branch $(clean "$BRF_WB") in this repository)"; fi
    fi

    # A ruling's grants ride every later brief of the row.
    BRF_ALL="$(reader_q_log "$PV_PLAN" --ev ruling 2>/dev/null)" || BRF_ALL=""
    BRF_GF="$(poker_brief_grants "$BRF_ALL" "$BRF_ID" files)"
    if [ -n "$BRF_GF" ]; then poker_brief_none "$BRF_FILES_LINE" && BRF_FILES_LINE="$BRF_GF" || BRF_FILES_LINE="$BRF_FILES_LINE, $BRF_GF"; fi

    # Each shell suite of the Files cell has its `# pins:` paths follow the Files on lines of their own, each marked
    # with the suite; the Files reader strips the mark.
    BRF_PINNED="$(poker_brief_pinned "$PV_REPO" "$BRF_SHA" "$BRF_FILES" "$(poker_brief_suites "$BRF_FILES")")"
    if [ -n "$BRF_PINNED" ]; then
      if poker_brief_none "$BRF_FILES_LINE"; then BRF_FILES_LINE="$BRF_PINNED"; else BRF_FILES_LINE="$BRF_FILES_LINE
$BRF_PINNED"; fi
    fi

    # A review row's questions are its task's, held to the deal at its birth (lib/units.sh `units_runnable`); each range
    # starts at the head of the question's last review proof, the failed one where its fixes are unconfirmed, else at
    # the run's base, and ends at the working head.
    BRF_QLINE=""; BRF_RANGE=""; BRF_RULES=""; PBF_LINES=""
    if [ "$BRF_KIND" = review ]; then
      BRF_QLINE="${BRF_QS//,/, }"
      case ",$BRF_QS," in *,structure,*)
        BRF_CALLS="$(calls_since "$PV_PLAN")" || poker_fold_unread "brief $BRF_ID $BRF_NAME"
        [ -z "$BRF_CALLS" ] || { BRF_RULES="$(bionic_need line.sh line_row_landings && line_row_landings "$PV_PLAN")" || poker_fold_unread "brief $BRF_ID $BRF_NAME"
          BRF_RULES="$(printf '%s\n' "$BRF_RULES" | BRF_C="$BRF_CALLS" awk -F'\t' '
          NF == 3 { b[$1] = $2; c[$1] = $3 }
          END { n = split(ENVIRON["BRF_C"], L, "\n"); for (i = 1; i <= n; i++) { split(L[i], f, "\t"); r = f[2]
              g = (r in c) ? (b[r] != "-" ? substr(b[r], 1, 12) ".." : "") substr(c[r], 1, 12) : "-"
              printf "call %s: %s · %s · %s · %s\n", f[1], f[3], f[4], f[5], g } }')"; } ;;
      esac
      poker_fold_ask BRF_ANS "brief $BRF_ID $BRF_NAME" "$PV_PLAN" reader_q_header base-sha; BRF_BASE="$(printf '%s\n' "$BRF_ANS" | sed -n 's/^base-sha=//p')"
      poker_fold_ask BRF_ANS "brief $BRF_ID $BRF_NAME" "$PV_PLAN" reader_q_reviews
      # The scope rides beside each range: whole only from the run's base (in full or the plan's prefix), else piece,
      # and piece with no base commit.
      BRF_BASEF=""
      case "$BRF_BASE" in ''|*[!0-9a-fA-F]*) : ;; *) BRF_BASEF="$(git -C "$PV_REPO" rev-parse --verify -q "$BRF_BASE^{commit}" 2>/dev/null)" || BRF_BASEF="" ;; esac
      poker_brief_fixes "$PV_PLAN" "$PV_REPO" "$BRF_SHA" "$BRF_QS" "$BRF_DOCS" || poker_fold_unread "brief $BRF_ID $BRF_NAME"
      BRF_RANGE="$(printf '%s\n' "$BRF_ANS" | BRF_U="$PBF_FROM" awk -F'|' -v qs=",$BRF_QS," -v base="${BRF_BASE:-(no review proof and no base-sha)}" \
        -v bf="$BRF_BASEF" -v end="${BRF_SHA:-$BRF_HEAD}" "$_LINE_FIELDS_AWK"'
        function scope(a) { return (bf != "" && length(a) >= 7 && index(bf, a) == 1) ? "whole" : "piece" }
        BEGIN { m = split(ENVIRON["BRF_U"], U, "\n"); for (i = 1; i <= m; i++) if (split(U[i], u, "\t") == 2) from[u[1]] = u[2] }
        line_kv("ev") == "proof" && index(qs, "," line_kv("question") ",") { last[line_kv("question")] = line_kv("head") }
        END {
          n = split(substr(qs, 2, length(qs) - 2), q, ",")
          for (i = 1; i <= n; i++) { a[i] = (q[i] in from) ? from[q[i]] : (q[i] in last) ? last[q[i]] : base; if (a[i] != a[1]) mixed = 1 }
          if (!mixed) print "Reviewed range: " a[1] ".." end " (scope: " scope(a[1]) ")"
          else for (i = 1; i <= n; i++) print "Reviewed range (" q[i] "): " a[i] ".." end " (scope: " scope(a[i]) ")"
        }')"
    else
      poker_brief_fix_class "$PV_PLAN" "$BRF_ID" "$BRF_DOCS" \
        || poker_unread "the words a fix is briefed with (${HOOK_DIR}/../agents/implementor.md, between its FIX-CLASS markers)" "brief $BRF_ID $BRF_NAME"
    fi
    # Each use of a shared function the row's changes line names, at the working head, by file and line: the places
    # task-add held its Files to, for its writer to reach.
    BRF_USES=""
    if BRF_CHG="$(units_changes "$PV_PLAN" "$BRF_ID")" && [ -n "$BRF_CHG" ]; then
      # shellcheck disable=SC2086 # the names split on their line breaks: each is a function name, no space or glob in it
      if BRF_USES="$(units_uses "$PV_REPO" "${BRF_SHA:-HEAD}" $BRF_CHG)"; then
        BRF_USES="$(printf '%s\n' "$BRF_USES" | awk -F'\t' '$2 == "-" { print "use " $1 ": no tracked file outside the docs root holds it"; next } NF >= 3 { print "use " $1 ": " $2 ":" $3 }')"
      else
        BRF_USES="use: git cannot search ${BRF_SHA:-HEAD} for $(printf '%s\n' "$BRF_CHG" | paste -sd, - | sed 's/,/, /g'); search it by whole word before the change"
      fi
    fi
    # A red the row may land with is one admitted for it that the reader holds open; the brief names the evidence path.
    poker_fold_ask BRF_ANS "brief $BRF_ID $BRF_NAME" "$PV_PLAN" reader_q_debts
    BRF_RED="$(printf '%s\n' "$BRF_ANS" | awk -F'|' -v r="$BRF_ID" "$_LINE_FIELDS_AWK"'
      line_kv("ev") == "admitted" && line_kv("row") == r { l = line_kv("suite") " until " line_kv("token") } END { if (l != "") print l }')"

    BRF_RET="$(reader_kept_read "$PV_PLAN" state -v r="$BRF_ID" '$1 == "row" && line_kv("row") == r && line_kv("open") == "" \
      && line_kv("close") == "returned" { print line_kv("closed") "\t" line_kv("why") " · log " line_kv("log") }')"
    case "$BRF_RET" in *$'\t'*) poker_return_new "$PV_PLAN" "$BRF_ID" "${BRF_RET%%$'\t'*}" && BRF_RET="${BRF_RET#*$'\t'}" || BRF_RET="" ;; *) BRF_RET="" ;; esac

    BRF_SHAPE=""
    if poker_brief_walk_record "$BRF_ART" "$BRF_FILES"; then
      if bionic_need proof.sh proof_verdicts; then BRF_SHAPE="$PROOF_RECORD_SHAPE"
      else BRF_SHAPE="<ORCHESTRATOR: proof.sh did not load; write the record's shape>"; fi
    fi

    # The scaffold, in the shipped order; a label with no source on this row is not written.
    poker_fold_ask BRF_ANS "brief $BRF_ID $BRF_NAME" "$PV_PLAN" reader_q_status "$BRF_ID"; BRF_STATUS="$(printf '%s\n' "$BRF_ANS" | sed -n 's/^state=//p')"
    # The landing script by its path, a sibling of the library's directory, so the brief's command runs as written.
    BRF_LANDSH="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/spawn-worktree.sh"
    # The builders' checks page by its path, beside the library's `scripts/`, where the start push reads it.
    BRF_CHECKS="$(cd "$BIONIC_LIB/../.." 2>/dev/null && pwd -P)/context/checks-build.md"
    BRF_BODY="$(mktemp "${TMPDIR:-/tmp}/brief.XXXXXX")" || poker_unwritten "a scratch file in ${TMPDIR:-/tmp}" "brief $BRF_ID $BRF_NAME"
    case "$BRF_SIZE" in ''|*[!0-9]*) BRF_BIG=no ;; *) if [ "$BRF_SIZE" -ge 15 ]; then BRF_BIG=yes; else BRF_BIG=no; fi ;; esac
    BRF_PROG="$(poker_brief_record_entry "$BRF_FILES" progress "$BRF_ID")"
    [ -n "$BRF_PROG" ] || BRF_PROG="$BRF_RECREL/$BRF_ID.progress.md"
    {
      printf '<!-- brief -->\n'
      while IFS= read -r BRF_L; do
        case "$BRF_L" in
          "Expected duration")
            case "$BRF_SIZE" in
              ''|*[!0-9]*) printf '%s: <ORCHESTRATOR: the row'"'"'s size is %s; write the minutes>\n' "$BRF_L" "${BRF_SIZE:-empty}" ;;
              *) printf '%s: %s minutes\n' "$BRF_L" "$BRF_SIZE" ;;
            esac ;;
          "Expected artifact") printf '%s: %s\n' "$BRF_L" "${BRF_ART:-<ORCHESTRATOR: the row has none; write it>}"
            [ -z "$BRF_SHAPE" ] || printf 'Record shape: %s\n' "$BRF_SHAPE" ;;
          "Progress artifact") [ "$BRF_BIG" = yes ] && printf '%s: %s\n' "$BRF_L" "$BRF_PROG" ;;
          "Cadence")           [ "$BRF_BIG" = yes ] && printf '%s: 15 min\n' "$BRF_L" ;;
          "Files")             poker_brief_none "$BRF_FILES_LINE" || printf '%s: %s\n' "$BRF_L" "$BRF_FILES_LINE" ;;
          "Questions")         [ "$BRF_KIND" != review ] || printf '%s: %s\n' "$BRF_L" "${BRF_QLINE:-<ORCHESTRATOR: the row declares no questions>}" ;;
          "Row")               printf '%s: %s\n' "$BRF_L" "$BRF_ID" ;;
          "Lands-by")          printf '%s: bash %s ready --within <seconds under your Bash timeout>\n' "$BRF_L" "$BRF_LANDSH" ;;
          "Lands-red")         [ -z "$BRF_RED" ] || printf '%s: %s\n' "$BRF_L" "$BRF_RED" ;;
          "Red-evidence")      [ -z "$BRF_RED" ] || printf '%s: %s/%s-red.md\n' "$BRF_L" "$BRF_RECREL" "$BRF_NAME" ;;
        esac
      done <<BRF_EOF
$BRF_LABELS
BRF_EOF
      printf '\n## The row\n\n%s\n\n' "$BRF_TASK"
      printf 'Row %s: kind %s, step %s, serves %s, waits on %s, status %s.\n' "$BRF_ID" "$BRF_KIND" "$BRF_STEP" "$BRF_SERVES" "${BRF_DEPS:-—}" "${BRF_STATUS:-pending}"
      printf 'Working head: %s\n' "$BRF_HEAD"
      [ -z "$BRF_RET" ] || printf 'Returned: %s\n' "$BRF_RET"
      [ -z "$BRF_RANGE" ] || printf '%s\n' "$BRF_RANGE"
      [ -z "$PBF_LINES" ] || printf '%s\n' "$PBF_LINES"
      [ -z "$BRF_RULES" ] || printf '%s\n' "$BRF_RULES"
      [ -z "$BRF_USES" ] || printf '%s\n' "$BRF_USES"
      [ "$BRF_KIND" != build ] || printf 'Your work is read against the checks in %s, pushed to you at your start: hold it to each before you say it ready.\n' "$BRF_CHECKS"
      printf 'Plan: %s\n\n## Judgment\n\n' "$(clean "${PV_PLAN#"$PV_REPO"/}")"
      if [ -n "$BRF_JUDG" ]; then
        printf '%s\n' "$BRF_JUDG"
      else
        if [ -n "$BRF_HASSEC" ]; then printf 'NO JUDGMENT: the plan'"'"'s section for %s holds nothing' "$BRF_ID"
        else printf 'NO JUDGMENT: the plan has no section for %s' "$BRF_ID"; fi
        if [ -n "$UNITS_KEPT" ]; then
          printf ', as when %s, so this brief carries no research to read and no rulings, and a section written now is refused. Give them to its writer as a ruling once it runs: bash %s/session-poker.sh rule %s '"'"'<the change>'"'"' --cause '"'"'<why>'"'"' --belongs '"'"'%s'"'"'\n' \
            "$UNITS_KEPT" "$HOOK_DIR" "$BRF_NAME" "$BRF_ID"
        else
          printf ', so this brief carries no research to read and no rulings. Write them into the plan under a heading whose first word is %s (## %s — <title>), then render again: bash %s/session-poker.sh brief %s %s\n' \
            "$BRF_ID" "$BRF_ID" "$HOOK_DIR" "$BRF_ID" "$BRF_NAME"
        fi
      fi
    } > "$BRF_BODY"

    # Every verb the brief's own words name must be one the usage lists; the calls it quotes are not read. The one row
    # whose Files name hooks/session-poker.sh adds verbs: its brief is drawn, and says which it names that are not built.
    BRF_UNKNOWN="$(comm -23 <(grep -vxF -e "$BRF_RULES" "$BRF_BODY" | grep -o 'session-poker\.sh[[:space:]][[:space:]]*[a-z][a-z0-9-]*' | awk '{ print $2 }' | LC_ALL=C sort -u) \
      <(poker_verbs_listed | LC_ALL=C sort -u) | paste -sd, - | sed 's/,/, /g')"
    BRF_FNORM=",$(printf '%s' "$BRF_FILES" | tr -d '` '),"
    if [ -n "$BRF_UNKNOWN" ]; then
      case "$BRF_FNORM" in
        *,hooks/session-poker.sh,*) printf '\nVerbs this brief names that are not built yet: %s\n' "$BRF_UNKNOWN" >> "$BRF_BODY"; BRF_UNKNOWN="" ;;
      esac
    fi
    if [ -n "$BRF_UNKNOWN" ]; then
      rm -f "$BRF_BODY"
      if [ -n "$UNITS_KEPT" ]; then
        die "REFUSED — the brief for $BRF_ID would name session-poker.sh $BRF_UNKNOWN, which the verb listing does not hold, and the section stands as $UNITS_KEPT, so it is not corrected now. Nothing was written. The change reaches its writer as a ruling once it runs; next call: bash ${HOOK_DIR}/session-poker.sh rule $BRF_NAME '<the change>' --cause '<why>' --belongs '$BRF_ID' --adds <minutes>"
      else
        die "REFUSED — the brief for $BRF_ID would name session-poker.sh $BRF_UNKNOWN, which the verb listing does not hold; correct the plan's section for $BRF_ID. Nothing was written. Then run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID $BRF_NAME"
      fi
      exit 1
    fi
    # The sum is of every line below the mark, which goes on the first line last.
    BRF_SUMV="$(brief_sum "$BRF_BODY")" || BRF_SUMV=""
    if [ -z "$BRF_SUMV" ] || ! { brief_mark "$BRF_ID" "$BRF_NAME" "$BRF_SUMV"; printf '\n'; tail -n +2 "$BRF_BODY"; } > "$BRF_BODY.m" 2>/dev/null; then
      rm -f "$BRF_BODY" "$BRF_BODY.m"
      die "REFUSED — the brief's sum cannot be taken (neither shasum nor sha256sum answers). Nothing was written. Install one, then run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID $BRF_NAME"
      exit 2
    fi
    mv -f "$BRF_BODY.m" "$BRF_BODY"
    mkdir -p "${BRF_OUT%/*}" 2>/dev/null
    if ! mv -f "$BRF_BODY" "$BRF_OUT" 2>/dev/null; then
      rm -f "$BRF_BODY"
      poker_unwritten "$BRF_OUT" "brief $BRF_ID $BRF_NAME"
    fi
    if [ -n "$BRF_JUDG" ]; then BRF_SAID="the plan's section for $BRF_ID"; elif [ -n "$UNITS_KEPT" ]; then BRF_SAID="NONE — $BRF_ID had no words when $UNITS_KEPT; give its writer a ruling"
    else BRF_SAID="NONE — the plan has no words for $BRF_ID; write its section and render again"; fi
    say "brief — $BRF_ID: written to ${BRF_OUT#"$PV_REPO"/} for the dispatch named $BRF_NAME; the dispatch prompt's first line names that file. Its judgment: $BRF_SAID."
    exit 0
  }

  # start: the row's words stand in the plan first; start takes every act after them, in order: the birth, by
  # task-add's path, so a refusal stops it; the brief, rendered under the name; the tree, by spawn-worktree.sh create
  # --for the name, at the working head on wt/<epic n>-<wave n>-<id>. Then it prints the Agent call, one JSON object the
  # dispatch wall admits as printed, and last the task-list entry the row owes. A standing act is not taken again: a
  # logged birth is kept, and a linked worktree the row recorded is marked for the new name. Each act runs in a
  # subshell, since each verb exits. A row whose Files write no tracked path takes no tree.
  poker_verb_start() {
    ST_AGAIN="bash ${HOOK_DIR}/session-poker.sh start $(clean "$ST_ID")${ST_NAME:+ $(clean "$ST_NAME")}"; RUN_DEFAULT="$ST_AGAIN"
    plan_verb_open start
    if ! plan_verb_id_ok "$ST_ID" || ! ST_ROW="$(plan_read_row "$PV_PLAN" Tasks id "$ST_ID" 2>/dev/null)"; then
      if [[ "$ST_ID" =~ ^(T[0-9]+)-r[0-9]+$ ]] && ST_B="${BASH_REMATCH[1]}" && plan_read_row "$PV_PLAN" Tasks id "$ST_B" >/dev/null 2>&1; then
        die_run "REFUSED — $ST_ID is a name, not a row: start $ST_B $ST_ID starts row $ST_B under that name. Nothing was done." "bash ${HOOK_DIR}/session-poker.sh start $ST_B $ST_ID"
        exit 1
      fi
      die "REFUSED — $PV_PLAN holds no row $(clean "$ST_ID") in its ## Tasks table: write the row, then start again. Nothing was done."
      exit 1
    fi
    # Nothing is made for an agent the dispatch wall would refuse.
    if bionic_need follow.sh follow_hold && follow_hold "$PV_PLAN"; then
      die_run "REFUSED — $(clean_whole "$(follow_hold_said "$PV_PLAN")"); start $ST_ID once it has a result. Nothing was done." "$ST_AGAIN"
      exit 1
    fi
    st_cell() { printf '%s\n' "$ST_ROW" | sed -n "s/^$1=//p" | head -1; }
    ST_KIND="$(st_cell kind)"; ST_TASK="$(st_cell task)"; ST_STEP="$(st_cell step)"; ST_FILES="$(st_cell files)"
    ST_TITLE="$(clean_whole "$(plan_task_title "$ST_TASK")")"
    # The role: --role, else the agent cell, else the one the kind draws from the row's own words (`units_kind_role`):
    # its complexity tag, or for a review row the one role its questions are dealt to; never guessed. The refusal
    # offers the kind's role (`units_kind_offer`): the critic for a review row, the implementor where the role is the tag.
    [ -n "$ST_ROLE" ] || { ST_ROLE="$(st_cell agent)"; ! poker_brief_none "$ST_ROLE" || ST_ROLE=""; }
    [ -n "$ST_ROLE" ] || ST_ROLE="$(units_kind_role "$ST_KIND" "$ST_TASK" "$PV_PLAN")"
    if [ -z "$ST_ROLE" ]; then
      ST_OFFER="$(units_kind_offer "$ST_KIND")"
      if [ "$ST_OFFER" = questions ]; then
        units_reader "$PV_PLAN" "$(units_questions "$(printf '%s\t%s\t%s\t%s' "$ST_ID" "$ST_STEP" "$ST_KIND" "$ST_TASK")")"
        ST_OFFER=critic
        ST_SAID="no agent cell, and its questions are no one role's: $UNITS_READER_SAID. Nothing was done. Make its questions one role's, or name the role: bionic:critic, the role of a review row whose questions no one role holds."
      elif [ "$ST_OFFER" = implementor ]; then
        ST_SAID="no agent cell, and its kind ($(clean "$ST_KIND")) or its task cell names no complexity a role is drawn from. Nothing was done. Name one, bionic:implementor for a standard row or bionic:senior-implementor for a complex one."
      else
        ST_SAID="no agent cell, and its kind ($(clean "$ST_KIND")) or its task cell names no complexity a role is drawn from. Nothing was done. Name one: bionic:$ST_OFFER, the role a $(clean "$ST_KIND") row is run by."
      fi
      die_run "REFUSED — row $ST_ID names no role: $ST_SAID" "$ST_AGAIN --role bionic:$ST_OFFER"
      exit 1
    fi
    # The tick's waits, a pending row's alone, and the decisions holding any row; start reads a correction's merge itself.
    sched_budget_read "$PV_REPO" "$(session_id)"
    ST_W="$(set -o pipefail; { units_waiting "$PV_PLAN" "$(fill_step_token "$PV_PLAN")" 2>/dev/null
      owed_held_by "$PV_PLAN" | sed $'s/\t/&approval:/' || printf '%s\ta decision not read\n' "$ST_ID"; } | awk -F'\t' -v r="$ST_ID" -v k="$ST_KIND" \
      '$1 == r && $2 != "unborn" && ($2 != "merge" || k != "correction") && !s[$2]++ { printf "%s; ", $2 }')"
    [ -z "$ST_W" ] || { die_run "REFUSED — row $ST_ID waits on ${ST_W%; }; start it once that is met. Nothing was done." "bash ${HOOK_DIR}/session-poker.sh start $ST_ID"; exit 1; }
    # A reading its reader finished and nobody registered is what the question waits on, so no second reader is started.
    if [ "$ST_KIND" = review ] && bionic_need proof.sh proof_unregistered && bionic_need owed.sh owed_reading_act; then
      while IFS=$'\t' read -r ST_Q ST_HOW ST_R ST_BY; do
        case "$ST_HOW" in first|confirming) ;; *) continue ;; esac
        ST_ACT="$(owed_reading_act "$ST_HOW" "$ST_R" "$ST_Q" "$ST_BY")"
        die_run "REFUSED — row $ST_ID's reading of $ST_Q is written and not registered: $ST_ACT. Nothing was done." "bash ${HOOK_DIR}/${ST_ACT#*: }"
        exit 1
      done <<< "$(proof_unregistered "$PV_PLAN" "$(units_questions "$(printf '%s\t%s\t%s\t%s' "$ST_ID" "$ST_STEP" "$ST_KIND" "$ST_TASK")")")"
    fi
    case "$ST_ROLE" in *:*) : ;; *) ST_ROLE="bionic:$ST_ROLE" ;; esac
    ST_SID="$(session_id)"; ST_TR="$(session_transcript "$ST_SID")"
    if fill_takes_room "$PV_PLAN" "$ST_ID" "$ST_ROLE" \
      && ! fill_start_free "$PV_PLAN" "$ST_ID" "$(roster_path "$PV_REPO" "$ST_SID")" "$ST_SID" "$ST_TR" "$HOOK_DIR"; then
      ST_SAID="$(clean_whole "$FILL_SAID")"; DISPATCH_DETAIL=""
      [ -z "${FILL_BUDGET:-}" ] || ! bionic_need dispatch.sh dispatch_say \
        || { dispatch_say budget "${FILL_BUDGET[@]}"; ST_SAID="$ST_SAID${ST_SAID:+; }$DISPATCH_FACT ($DISPATCH_FIX)"; }
      die_run "REFUSED — $ST_SAID. Row $ST_ID is ready: the tick offers it once it may start. Nothing was done.${DISPATCH_DETAIL:+$'\n'$DISPATCH_DETAIL}" "$ST_AGAIN"
      exit 1
    fi
    [ -n "$ST_NAME" ] || ST_NAME="$(fill_name "$(roster_path "$PV_REPO" "$(session_id)")" "$ST_ID")"
    if ! plan_verb_id_ok "$ST_NAME" || ! fill_row_launched "$ST_ID" "$ST_NAME"; then
      die_run "REFUSED — '$(clean "$ST_NAME")' is not a name of row $ST_ID: the dispatch wall binds a name to the row it ends with (the id, or <prefix>-$ST_ID, with -r<n> for a re-dispatch). Nothing was done." "bash ${HOOK_DIR}/session-poker.sh start $ST_ID" 
      exit 1
    fi

    poker_fold_ask ST_ANS "start $ST_ID $ST_NAME" "$PV_PLAN" _reader_of born row "$ST_ID"
    ST_BORN_NOW=""
    if [ -z "$ST_ANS" ]; then
      ( TA_ID="$ST_ID" TA_BORN="" TA_BORN_IDS="" TA_BORN_SUITE="" TA_DROP=""; poker_verb_task_add ) \
        || { ST_RC=$?; die "start — $ST_ID stopped at its birth; no brief, tree or call was made."; exit "$ST_RC"; }
      ST_BORN_NOW=1
    else
      say "start — $ST_ID is born already: its birth stands in the run's log."
    fi
    ( BRF_ID="$ST_ID" BRF_NAME="$ST_NAME"; poker_verb_brief ) \
      || { ST_RC=$?; die "start — $ST_ID stopped at its brief; its birth stands, and no tree or call was made. Once the brief renders, start again."; exit "$ST_RC"; }

    ST_SW="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/spawn-worktree.sh"
    ST_TREE=""; ST_BRANCH=""; ST_BASE=""
    if units_writes_head "$ST_FILES"; then
      poker_fold_ask ST_ANS "start $ST_ID $ST_NAME" "$PV_PLAN" reader_q_status "$ST_ID"
      st_fact() { printf '%s\n' "$ST_ANS" | sed -n "s/^$1=//p" | head -1; }
      ST_TREE="$(st_fact tree)"
      if [ -n "$ST_TREE" ] && [ -f "$ST_TREE/.git" ]; then
        ST_BRANCH="$(st_fact branch)"; ST_BASE="$(st_fact base)"
        ST_OK="$(cd "$PV_REPO" && bash "$ST_SW" mark "$ST_TREE" --for "$ST_NAME" 2>&1)"
      else
        ST_WB="$(plan_working_branch "$PV_PLAN")"
        ST_BASE="$(git -C "$PV_REPO" rev-parse --verify -q "refs/heads/${ST_WB:-?}^{commit}" 2>/dev/null)" || ST_BASE=""
        # A correction comes after the merge, so its base is the merged branch.
        if [ "$ST_KIND" = correction ]; then
          ST_SEEN="$(bionic_need line.sh line_merge_seen && line_merge_seen "$PV_PLAN" "$PV_REPO")" || {
            die "REFUSED — $ST_ID is a correction row, whose tree is made off the merged integration branch, and the merge is not read: $(clean "$(printf '%s' "$ST_SEEN" | cut -f4)"). Its birth and its brief stand. Before the merge, a change to this release's entry is recorded with bash ${HOOK_DIR}/session-poker.sh correction; after it, start again."
            exit 1
          }
          ST_M="$(git -C "$PV_REPO" rev-parse --verify -q "$(printf '%s' "$ST_SEEN" | cut -f3)^{commit}" 2>/dev/null)" || ST_M=""
          # A squash leaves the working head off the merged branch; a base holding the merged tree over both heads
          # lands as a plain merge.
          [ -z "$ST_M" ] || [ -z "$ST_BASE" ] || git -C "$PV_REPO" merge-base --is-ancestor "$ST_BASE" "$ST_M" 2>/dev/null \
            || ST_M="$(git -C "$PV_REPO" commit-tree "$ST_M^{tree}" -p "$ST_BASE" -p "$ST_M" -m "merge the merged $(printf '%s' "$ST_SEEN" | cut -f3) into $ST_WB" 2>/dev/null)" || ST_M=""
          ST_BASE="$ST_M"
        fi
        if [ -z "$ST_BASE" ]; then
          die "REFUSED — the plan's working branch (${ST_WB:-none named}) has no head in $PV_REPO, so the tree has no base; the brief stands. Name the branch in the plan's working-branch:, then start again."
          exit 1
        fi
        # The branch is named by its epic, wave and task: wave numbers restart in each epic, so a branch an older epic's
        # wave of the same number kept, with its commits, must not meet this start.
        ST_N="$(proof_plan_slug "$PV_PLAN")"; case "$ST_N" in wave-[0-9]*) ST_N="${ST_N#wave-}"; ST_N="${ST_N%%-*}" ;; esac
        ST_E="$(plan_frontmatter_get "$PV_PLAN" epic)"; case "$ST_E" in epic-[0-9]*) ST_E="${ST_E#epic-}"; ST_E="${ST_E%%-*}-" ;; *) ST_E="" ;; esac
        ST_BRANCH="wt/$ST_E$ST_N-$ST_ID"
        ST_OK="$(cd "$PV_REPO" && bash "$ST_SW" create "$ST_BASE" "$ST_BRANCH" --for "$ST_NAME" 2>&1)"
        ST_TREE="$(printf '%s\n' "$ST_OK" | awk "$_LINE_FIELDS_AWK"'/^spawn-worktree: OK / && (p = line_kv("path")) != "" { print p; exit }')"
      fi
      case "$ST_OK" in
        'spawn-worktree: OK '*) : ;;
        *) die "REFUSED — spawn-worktree.sh made no tree for $ST_NAME: $(clean "$(printf '%s' "$ST_OK" | tail -n 1)"). Its birth and its brief stand. When the cause is gone, start again."; exit 1 ;;
      esac
    fi

    # The call: the brief's path on the prompt's first line, as the dispatch wall reads it, then the tree, its branch
    # and base, and the project.
    ST_BRIEF="$(docs_root "$PV_REPO")/record/$(proof_plan_slug "$PV_PLAN")/briefs/$ST_NAME.md"; ST_BRIEF="${ST_BRIEF#"$PV_REPO"/}"
    if [ -n "$ST_TREE" ]; then
      ST_WHERE="Your tree is $ST_TREE, branch $ST_BRANCH, made from $ST_BASE. Write code only there, and open every command with \`cd $ST_TREE || exit 1\`."
    else
      ST_WHERE="This row writes no tracked path and has no tree; work from the project root."
    fi
    if ! ST_CALL="$(jq -cn --arg n "$ST_NAME" --arg r "$ST_ROLE" --arg d "$ST_ID: $ST_TITLE" \
         --arg p "$ST_BRIEF"$'\n'"Read the brief first, whole: it is your contract."$'\n'"Project root $PV_REPO. $ST_WHERE" \
         '{name: $n, subagent_type: $r, description: $d, prompt: $p, run_in_background: true}' 2>/dev/null)"; then
      die "REFUSED — the call cannot be printed (no jq on PATH); the birth, the brief and the tree stand. Install jq, then start again."
      exit 2
    fi
    # The dispatch wall judges the call as it will meet it, so its checks are listed there alone.
    if ! ST_SAID="$(jq -cn --arg s "$ST_SID" --arg t "$ST_TR" --arg c "$PWD" --argjson i "$ST_CALL" '{session_id: $s, transcript_path: $t, cwd: $c,
         hook_event_name: "PreToolUse", tool_name: "Agent", tool_input: $i}' | bash "$HOOK_DIR/dispatch-preflight.sh" --judge 2>&1 >/dev/null)"; then
      [ -z "$ST_BORN_NOW" ] || say "start — owed: add the task-list entry $ST_STEP/$ST_ID: $ST_TITLE at the end of the list."
      die_run "REFUSED — the dispatch of $ST_NAME would be refused, so no call is printed; its birth, its brief and any tree stand. Start again once this is mended:"$'\n'"${ST_SAID:-the dispatch check gave no answer}" "$ST_AGAIN"
      exit 1
    fi
    say "start — dispatch: $ST_CALL"
    if [ -n "$ST_BORN_NOW" ]; then
      say "start — owed: add the task-list entry $ST_STEP/$ST_ID: $ST_TITLE at the end of the list, and mark it in progress."
    else
      say "start — owed: mark the task-list entry $ST_STEP/$ST_ID: $ST_TITLE in progress."
    fi
    exit 0
  }

  # ---------------------------------------------------------------- the release approval
  #
  # `release-approval [--preview] [--against <key>]... [<plan>]`: `rr_facts` gathers the run's facts and `rr_said`
  # prints each as one plain line, `<kind>: <its fields>`: how the print is shown, its title, the decisions, the rest.
  #
  # A decision: an approval an open row reads, not given; a question waiver owed; a criterion neither proved nor waived;
  # a finding only under `--against finding:<record>#<n>`. Its sentence is its record's, and each answer says what it
  # does; any other ask on the person is listed in its own text, for their words. The default is recommended unless
  # `--against` names it, or a row to fix first. The regression is never a decision.
  #
  # On the bound run, when `release_early` (lib/release-early.sh) holds, the page is printed, its asks opened, and written beside the records
  # as `release-approval-<head8>.md` with its replay table:
  #
  #   release-approval/v1|plan=<plan>|head=<40-hex>|at=<ISO>|decisions=<n>
  #   release-approval/v1|dec=<k>|key=<key>|default=<verb args…|->|other=<verb args…|->|pick=<default|other>|choices=<word>/<word>|why=<why|->[|stated=<sentence>]
  #
  # `choices=` holds each label's first word, the word a reply names it by. Early: `RELEASE-EARLY — <reason>` on stderr,
  # exit 0, nothing written. `--preview` writes and opens nothing. REFUSED (1), nothing written: a plan not the
  # bound run, a branch naming no commit, an `--against` naming nothing. A page named `$RR_OLD_VERB` is read, never written.
  rr_field() {  # <disposition line> <name> -> the value of name="…" or of name=<word>
    local l="$1" n="$2" v
    case "$l" in
      *" $n=\""*) v="${l#* "$n"=\"}"; if [ "$n" = title ]; then v="${v%\"}"; else v="${v%%\"*}"; fi ;;
      *" $n="*) v="${l#* "$n"=}"; v="${v%% *}" ;;
      *) v="" ;;
    esac
    printf '%s' "$v"
  }

  # rr_rows <plan> <current> -> `<AC>\037<tier>\037<status>\037<auditor>\037<ruled 1|0|owed:<step>>\037<awaits|->\037<matrix_row_person_owes>`
  # per criterion, in the reader's order. Unruled where the gate settles `row:<AC>`; an early page holds no settle, so
  # there as walls.sh rules it at Step 8. Deferred at <current>: `owed:<step>`. Exit 2 when the facts cannot be read.
  rr_rows() {
    [ -f "$BIONIC_LIB/walls.sh" ] || return 2
    ( . "$BIONIC_LIB/walls.sh" >/dev/null 2>&1 && declare -F matrix_row_awaits >/dev/null 2>&1 \
        && declare -F matrix_row_deferred >/dev/null 2>&1 || exit 2
      PLAN="$1"; unruled="$RR_SETTLE"; RIGOR="$(plan_frontmatter_get "$1" rigor)"
      matrix_load "$PLAN" || exit 2
      matrix_owing_load "$PLAN" >/dev/null 2>&1
      if [ -n "$RR_EARLY" ]; then
        unruled="$(matrix_unruled_held "$PLAN" 8)" || exit 2
        unruled="$(printf '%s\n' "$unruled" | sed 's/^/row:/')"
      fi
      while IFS=$'\037' read -r ac tier status ev aud conf waiver; do
        [ -n "$ac" ] || continue
        ruled=1; case $'\n'"$unruled"$'\n' in *$'\n'"row:$ac"$'\n'*) ruled=0 ;; esac
        person=-; ! matrix_row_awaits "$tier" "$status" "$aud" "$conf" "$waiver" || person=awaits
        owes="$(matrix_row_person_owes "$tier" "$status" "$aud" "$conf" "$waiver")"
        _matrix_owing "$PLAN" "$ac"; owe="$_MO_STEP"
        ! matrix_row_deferred "$PLAN" "$owe" "$2" "$status" "$_MO_OPEN" || ruled="owed:$owe"
        aud="$(placeholder_cell "$aud")"
        printf '%s\037%s\037%s\037%s\037%s\037%s\037%s\n' "$ac" "$tier" "$status" "${aud:--}" "$ruled" "$person" "$owes"
      done <<RR_MATRIX
$(matrix_table_rows)
RR_MATRIX
    )
  }

  # rr_measures <plan> -> a `measure` fact per measure row whose record stands: the criterion, its target, its
  # measured number and the word met or missed. Exit 2 when the facts cannot be read.
  rr_measures() {
    [ -f "$BIONIC_LIB/walls.sh" ] || return 2
    ( . "$BIONIC_LIB/walls.sh" >/dev/null 2>&1 && declare -F matrix_measure_facts >/dev/null 2>&1 || exit 2
      DOCS_ROOT="$(docs_root "$PV_REPO")"
      matrix_load "$1" || exit 2
      matrix_measure_facts )
  }

  rr_since() {  # <approved head> -> `approved at <head8>, <n> commit(s) landed since[ (<rows>)]`, the rows from the landing record
    local n rows
    n="$(git -C "$PV_REPO" rev-list --first-parent --count "$1..$RR_HEAD" 2>/dev/null)" || n=""
    rows="$(git -C "$PV_REPO" rev-list --first-parent "$1..$RR_HEAD" 2>/dev/null \
      | units_rows_in_range "$PV_PLAN" "$1..$RR_HEAD" "$(proof_debt_record "$PV_PLAN" "$PV_REPO" 2>/dev/null)" 2>/dev/null | cut -f1 | paste -sd' ' -)"
    printf 'approved at %s' "${1:0:8}"
    [ -z "$n" ] || printf ', %s landed since' "$(english_plural "$n" commit commits)"
    [ -z "$rows" ] || printf ' (%s)' "$rows"
  }

  rr_proof_field() {  # <proof line> <name> -> the value of name=<word> on it, or nothing
    case " $1 " in *" $2="*) local v="${1#* "$2"=}"; [ "$v" != "$1" ] || v="${1#"$2"=}"; printf '%s' "${v%% *}" ;; esac
  }

  # A carry the person answered on a replied page is read from that page's replay record; no reader question holds it.
  rr_carried() {  # <record dir> <finding id> -> 0 when a replied page of this run applied its carry
    local f
    for f in "$1"/release-approval-*.md "$1/$RR_OLD_VERB"-*.md; do
      [ -f "$f" ] || continue
      /usr/bin/grep -qxF "applied: finding:$2 carried" "$f" 2>/dev/null && return 0
    done
    return 1
  }

  rr_gap() {  # <what is missing> <the command that states it>
    die_run "REFUSED — $1: ${3:-state it} before the release approval, then ask it again; no page is recorded and no approval is put." "bash ${HOOK_DIR}/session-poker.sh $2"
    [ "$RR_PREVIEW" = yes ] || exit 1
  }
  rr_unstated() {
    rr_gap "$1, and no finding${2:+ ($2)} states what you would see go wrong if it is waived" "finding-move ${2:-<record>#<n>} stated '<what goes wrong>'"
  }
  # An early draw withdraws the newest unanswered page and closes its asks.
  rr_withdraw() {
    local f k; f="$(ls -t "$RR_DIR"/release-approval-*.md 2>/dev/null | head -1)"
    [ -f "$f" ] && ! /usr/bin/grep -q '^replied: ' "$f" || return 0
    for k in $(sed -n 's/.*|dec=.*|key=\([^|]*\).*/\1/p' "$f"); do OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$k" withdrawn >/dev/null 2>&1; done
    printf 'replied: withdrawn, %s\n' "$RR_EARLY" >> "$f"
  }
  # rr_ref <finding|criterion> <1|2> -> each criterion the finding refutes, or the first finding that refutes the criterion
  rr_ref() { printf '%s\n' "$RR_REFS" | awk -v k="$1" -v c="$2" '$c == k { print $(3 - c); if (c == 2) exit }'; }

  rr_add() {  # <kind> <key> <default verb> <other verb> <why> <sentence> <default label> <other label> <what the default does> <what the other does>
    RR_KIND[RR_N]="$1"; RR_KEY[RR_N]="$2"; RR_DO[RR_N]="$3"; RR_ELSE[RR_N]="$4"; RR_WHYS[RR_N]="$5"
    RR_SUBJ[RR_N]="$6"; RR_DLAB[RR_N]="$7"; RR_OLAB[RR_N]="$8"; RR_DDO[RR_N]="$9"; RR_ODO[RR_N]="${10}"
    RR_PICK[RR_N]=default
    printf '%s' "$RR_AGAINST" | /usr/bin/grep -qxF -- "$2" && RR_PICK[RR_N]=other
    RR_N=$((RR_N + 1))
  }

  rr_dec_of() {  # <key> -> the decision number the page gives it, or nothing
    local i
    for ((i = 0; i < RR_N; i++)); do [ "${RR_KEY[$i]}" != "$1" ] || { printf '%s' "$((i + 1))"; return 0; }; done
    return 1
  }

  # Decisions go hardest to undo first; a kind keeps its gathered order.
  rr_weight() {  # <kind> <key> -> the call's weight, 0 the heaviest
    case "$1:$2" in
      approve:approve:release) printf 1 ;;
      approve:approve:merge) printf 2 ;;
      approve:*) printf 3 ;;
      finding:*) printf 4 ;;
      waive:*) printf 5 ;;
      row:*) printf 6 ;;
      *) printf 7 ;;
    esac
  }

  rr_order() {  # -> the decisions gathered so far, put heaviest first; the numbers a finding's line names follow them
    local w i a n=0 map=""
    local -a ord=() tmp=()
    for w in 0 1 2 3 4 5 6 7; do
      for ((i = 0; i < RR_N; i++)); do
        [ "$(rr_weight "${RR_KIND[$i]}" "${RR_KEY[$i]}")" = "$w" ] || continue
        ord[n]="$i"; n=$((n + 1))
      done
    done
    [ "$n" -eq "$RR_N" ] || return 0
    for a in KIND KEY DO ELSE WHYS SUBJ DLAB OLAB DDO ODO PICK; do
      eval 'for ((i = 0; i < RR_N; i++)); do tmp[i]="${RR_'"$a"'[${ord[i]}]:-}"; done
            for ((i = 0; i < RR_N; i++)); do RR_'"$a"'[i]="${tmp[i]}"; done'
    done
    for ((i = 0; i < RR_N; i++)); do map="$map $((ord[i] + 1)):$((i + 1))"; done
    # A finding's sentence named its decision by its gathered number, which is now another.
    [ -z "$RR_FLINES" ] || RR_FLINES="$(printf '%s' "$RR_FLINES" | awk -F'\t' -v OFS='\t' -v m="$map" '
      BEGIN { n = split(m, a, " "); for (i = 1; i <= n; i++) { split(a[i], p, ":"); to[p[1]] = p[2] } }
      match($3, / \(decision [0-9]+\)$/) { d = substr($3, RSTART + 11, RLENGTH - 12); $3 = substr($3, 1, RSTART - 1) " (decision " to[d] ")" }
      { print }')"$'\n'
  }

  rr_criterion_says() {  # <criterion> <why> -> the decision's sentence
    local c ap="" fw=""
    c="$(plan_read_criterion "$PV_PLAN" "$1" 2>/dev/null)" || c=""
    ap="$(printf '%s\n' "$c" | sed -n 's/^approach=//p')"; fw="$(printf '%s\n' "$c" | sed -n 's/^fails-when=//p')"
    case "$ap" in -|—) ap="" ;; esac; case "$fw" in -|—) fw="" ;; esac
    printf '%s%s, %s' "$1" "${ap:+ (${ap%.})}" "$2"
    [ -z "$fw" ] || printf '. Its test fails when: %s' "${fw%.}"
    printf '.'
  }

  # An ask's answers by its kind, `<answer>\t<what it does>` a line; a budget's is the raise of its allowance.
  rr_ask_answers() {  # <key>
    case "$1" in
      budget:passes) printf 'raise\tapprove raise passes --to <n> --adds <minutes> grants every question n more passes, and this ask closes\n' ;;
      budget:?*)
        printf 'raise\tapprove raise overrun-%s --to <n> --adds <minutes> raises it, and this ask closes\n' "${1#budget:}"
        printf 'keep\tthe rule stands, and the row past it lands only once its change fits under it\n' ;;
      approve:size-room) printf 'state the room\tapprove size-room --to <n> records it\n' ;;
      *) printf 'answer\tsay what to do; the orchestrator acts on your words, and the ask closes once that is done\n' ;;
    esac
  }

  rr_item_answers() {  # <index> -> RR_ANS, `;`-joined: `<n> <choice>` for each choice the page offers decision n
    local n=$(( $1 + 1 )) w c
    RR_ANS=""
    for c in "${RR_DLAB[$1]}" "${RR_OLAB[$1]}" default recommended; do
      w="$(rr_word "$c")"; case "$w" in ''|-) continue ;; esac
      RR_ANS="${RR_ANS:+$RR_ANS;}$n $w"
    done
  }
  rr_word() {  # <label> -> the one word a reply names that choice by: its first, in lower case
    local w="${1%% *}"; w="${w%,}"
    printf '%s' "$w" | tr '[:upper:]' '[:lower:]'
  }

  rr_fact() {  # <tag> <field>... -> one fact line, its fields tab-separated; a tab or newline inside a field is a space
    local f out="$1"; shift
    for f in "$@"; do f="${f//$'\t'/ }"; out="$out"$'\t'"${f//$'\n'/ }"; done
    printf '%s\n' "$out"
  }

  # rr_before -> a `before <label> <rc=<rc> at <head8>|not run>` fact per check owed before the release approval, its newest run at or past the
  # head: the release check whose log's `base=` is RR_RB; a declared name, a log booked.sh named
  # `<agent>-<name>[-<n>].log`.
  rr_before() {
    local runs ok=" " h rc ev k w heads after arc
    runs="$(reader_kept_read "$PV_PLAN" both '
      _pl && $1 == "whole" { n = line_kv("log"); sub(/.*\//, "", n); sub(/\.log$/, "", n); sub(/-[0-9]+$/, "", n)
        print line_kv("head") "\t" line_kv("rc") "\t-" n "\twhole" }
      !_pl && $1 == "proof" && line_kv("kind") == "check" { print line_kv("head") "\t-\t" line_kv("evidence") "\tcheck" }')" || return 2
    heads="$(printf '%s\n' "$runs" | awk -F'\t' '$1 != "" && !s[$1]++ { print $1 }')"
    after="$(git -C "$PV_REPO" rev-list --ancestry-path "^$RR_HEAD" $heads 2>/dev/null)"; arc=$?
    for h in $heads; do
      case "$h" in "$RR_HEAD") ;; *) case $'\n'"$after"$'\n' in *$'\n'"$h"$'\n'*) ;; *)
        [ "$arc" != 0 ] || [ "${#h}" != 40 ] || continue
        git -C "$PV_REPO" merge-base --is-ancestor "$RR_HEAD" "$h" 2>/dev/null || continue ;; esac ;; esac
      ok="$ok$h "
    done
    if [ -n "$RR_RB" ]; then
      h=""; rc=""
      while IFS=$'\t' read -r w _ ev k; do
        [ "$k" = check ] && [ "${ok/ $w /}" != "$ok" ] || continue
        ev="$(docs_root "$PV_REPO")/$ev"
        [ "$(sed -n 's/^base=\([0-9a-f]*\).*/\1/p' "$ev" 2>/dev/null)" = "$RR_RB" ] || continue
        h="$w"; rc="$(sed -n 's/^head=[0-9a-f]* rc=\([0-9]*\)$/\1/p' "$ev" 2>/dev/null | head -1)"
      done <<< "$runs"
      if [ -n "$h" ] && /usr/bin/grep -qx "$(git -C "$PV_REPO" rev-parse -q --verify "$h^{commit}")" <<< "$(proof_check_passes "$PV_PLAN" "$PV_REPO")"; then rc=0
      elif [ "${rc:-0}" = 0 ]; then rc=""; fi
      [ -z "$h" ] || h="rc=${rc:-?} at ${h:0:8}"
      rr_fact before "release check over ${RR_RB:0:8}..$RR_H8" "${h:-not run}"
    fi
    plan_before_card "$PV_PLAN" 2>/dev/null | while IFS= read -r w; do
      [ -n "$w" ] || continue
      rr_fact before "$w" "$(printf '%s\n' "$runs" | awk -F'\t' -v ok="$ok" -v w="$w" '
        index(ok, " " $1 " ") && $4 != "check" && substr($3, length($3) - length(w)) == "-" w { r = "rc=" ($2 == "" ? "?" : $2) " at " substr($1, 1, 8) }
        END { print (r == "" ? "not run" : r) }')"
    done
  }

  # rr_verdict -> the verdict in one sentence, then the number of decisions owed; RR_STANDS is what stands in the way.
  rr_verdict() {
    local i k="" w="${RR_EARLY#"$RELEASE_EARLY_LINE" }"
    for ((i = 0; i < RR_N; i++)); do
      case "${RR_KEY[$i]}:$RR_FAILED " in approve:*|waive:*" ${RR_KEY[$i]#waive:} "*) ;; *) k="$k ${RR_KEY[$i]#row:}" ;; esac
    done
    # shellcheck disable=SC2086  # one word a decision
    w="$w${RR_UNP:+; $RR_UNP}${RR_FAILED:+; failing review:$RR_FAILED}${k:+; not decided yet: $(english_list 6 $k)}"
    w="$w$(printf '%s\n' "$RR_BEFORE" | awk -F'\t' 'NF && $3 !~ /^rc=0 / { printf "; %s: %s", $2, $3 }')"
    RR_STANDS="${w#; }"
    if [ -n "$RR_STANDS" ]; then rr_fact verdict "Not ready: $RR_STANDS"
    else rr_fact verdict "Ready: every check holds at $RR_H8, and every criterion due is proved or waived"; fi
    # A release not asked, its version unproven, is no decision of the person's.
    i="$(printf '%s' "$RR_ASIDE" | awk -F'\t' '$2 != "" && $1 != "approve:release" { n++ } END { print n + 0 }')"
    rr_fact you-owe "$(english_plural $((RR_N + i)) decision decisions)"
  }

  rr_facts() {  # -> the RR_* facts the verb gathered, one tagged line a fact, its fields tab-separated, in the print's order
    local i l x o k m lab mark all
    local -a aw=()
    rr_fact show "the whole print to the person in one fenced block, every line as printed, before the decision and any other words, which restate no number from it"
    rr_verdict
    rr_fact title "$RR_PROJ" "$RR_REL" "$(sitrep_date "$(sitrep_now)" '%A %-I:%M %p')" "head $RR_H8" \
      "$([ "$RR_TOTAL" -eq 0 ] || printf '%d of %d tasks landed' "$RR_LANDED" "$RR_TOTAL")${RR_DROPPED:+, $RR_DROPPED dropped}"
    # What a yes stands for: each waiver, each raised limit, then each other call with its reason and the minutes it adds,
    # and each cause weighed.
    all="$(printf '%s\n' "${RR_CALLF:-}" | awk -F'\t' '$1 == "waiver" { print; next } $1 == "weighed" { c = c $0 "\n"; next } $1 != "call" { next }
      { e = $3 (($4 != "" && $4 != "-") ? ": " $4 : "") (($5 != "" && $5 != "-") ? " — because " $5 : " — no reason recorded")
        e = e (($6 != "" && $6 != "-") ? " · " $6 : "") (($7 ~ /^[0-9]+$/) ? " · adds " $7 " min" : " · adds not recorded")
        e = "call\t" $2 "\t" e "\n"; if ($2 ~ /raise$/) r = r e; else c = c e }
      END { printf "%s%s", r, c }')"
    [ -z "$all" ] || printf '%s\n' "$all"
    for ((i = 0; i < RR_N; i++)); do
      if [ "${RR_PICK[$i]}" = default ]; then lab="recommended, default"; mark=""; else lab="default"; mark=" (recommended)"; fi
      x=""; [ "${RR_KEY[$i]}" != approve:release ] || x="${RR_D:-}"
      rr_fact decision "$x$((i + 1)). ${RR_SUBJ[$i]}" "${RR_KEY[$i]}" "${RR_DLAB[$i]} ($lab): ${RR_DDO[$i]}" \
        "$([ -z "${RR_OLAB[$i]}" ] || printf '%s%s: %s' "${RR_OLAB[$i]}" "$mark" "${RR_ODO[$i]}")"
    done
    printf '%s\n' "$RR_ASIDE" | while IFS='	' read -r k l; do
      [ -n "$l" ] || continue
      aw=(); while IFS='	' read -r x o; do [ -z "$x" ] || aw[${#aw[@]}]="$x: $o"; done <<< "$(rr_ask_answers "$k")"
      rr_fact aside "Asked of you: ${l%.}." "${aw[@]}"
    done
    [ -z "$RR_EARLY" ] || rr_fact early "${RR_EARLY#"$RELEASE_EARLY_LINE" }"
    [ "$RR_PREVIEW" != yes ] || rr_fact preview "nothing is recorded or asked"
    rr_fact criteria "$(english_plural "$RR_ACT" criterion criteria) in the matrix" "$RR_ACW waived by you"
    [ "${RR_ACT[1]}" -eq 0 ] || rr_fact criteria "yours, counted apart: $(english_plural "${RR_ACT[1]}" criterion criteria) in the matrix" "${RR_ACW[1]} waived by you"
    for l in $RR_MISS; do rr_fact miss "$l"; done
    [ -z "${RR_MEASURES:-}" ] || printf '%s\n' "$RR_MEASURES"
    for l in $RR_FAILED; do rr_fact failed "$l"; done
    for l in $RR_OWED; do rr_fact owed "${l%:*}" "owed by ${l##*:}"; done
    printf '%s\n' "${RR_CHG//,/$'\n'}" | while IFS= read -r l; do [ -z "$l" ] || rr_fact check "$l"; done
    # each goal's mark is plan_goal_status's, as the sitrep prints it; a theme's fifth field, its opener, is cut
    [ -z "$RR_GOALS" ] || printf '%s\n' "$RR_GOALS" | while IFS= read -r l; do
      [ -n "$l" ] || continue
      [ "${l%%	*}" != mapping ] || continue
      case "$(plan_goal_status "${l%%	*}")" in
        met) m="$SITREP_MARK_WITHIN" ;;
        'not met') m="$SITREP_MARK_OVER" ;;
        'on course') m="${SITREP_MARK_COURSE:-⬜}" ;;
        *) m="$SITREP_MARK_NONE" ;;
      esac
      x="${l#*	}"; o=""
      for k in 1 2 3; do case "$x" in *"	"*) o="$o${x%%	*}	"; x="${x#*	}" ;; *) o="$o$x	"; break ;; esac; done
      printf 'goal\t%s\t%s\t%s\n' "${l%%	*}" "$m" "${o%	}"
    done
    [ -z "${RR_SOFAR:-}" ] || rr_fact sofar "$RR_SOFAR"
    [ -z "${RR_HFACTS:-}" ] || printf '%s\n' "$RR_HFACTS"
    printf '%s\n' "${RR_CALLF:-}" | awk -F'\t' 'NF && $1 !~ /^(call|waiver|weighed)$/'
    printf '%s\n' "$RR_GROWTH" | units_growth_said | awk 'NR == 1 { print "tasks\t" $0; next } NF { print "own\t" $0 }'
    sitrep_standing "$PV_PLAN" | while IFS= read -r l || [ -n "$l" ]; do printf 'standing\t%s\n' "$l"; done
    awk -F'|' "$_READER_AWK"'ev() == "asked" && line_kv("permit") != "" {
      print "permitted\t" line_kv("act") " on " line_kv("object") "\t" line_kv("permit") ", " line_kv("said") "\t" substr(line_kv("at"), 1, 10) }' <<< "$RR_EVS"
    # Every correction of a criterion's test, the last of each as it stands.
    [ -z "${RR_PLACES:-}" ] || P="$RR_PLACES" awk -F'|' "$_READER_AWK"'
      BEGIN { for (i = split(ENVIRON["P"], L, "\n"); i; i--) { split(L[i], f, "\t"); S[f[1]] = f[4] } }
      ev() == "place" { a[++n] = line_kv("ac"); last[a[n]] = n; w[n] = line_kv("was") " is corrected to " line_kv("test"); y[n] = line_kv("by") ", " substr(line_kv("at"), 1, 10) "\t" line_kv("why") }
      END { for (i = 1; i <= n; i++) print "corrected\t" a[i] ": " w[i] "\t" (last[a[i]] == i ? S[a[i]] : "replaced by a later correction") "\t" y[i] }' <<< "$RR_EVS"
    # A record in the person's name rests on the call it holds only when the gate's event of that call stands.
    person_name "$PV_REPO" || PERSON_NAME=-
    W="$PERSON_NAME" awk -F'|' "$_READER_AWK"'{ t = ev(); b = line_kv("by"); u = line_kv("use"); v = "" }
      t == "asked" { if (b == "lead") S[u]; next }
      b != ENVIRON["W"] && (t !~ /^(approval|waiver|override|correction|order)$/ || b ~ /^(standing[.]|orchestrator)/) { next }
      { for (i = split("act row id d ref allowance setting ac question key", k, " "); i && v == ""; i--) v = line_kv(k[i])
        if (u in S) y = y ", " t " " v " in " u; else x = x ", " t " " v }
      END { if (y) print "word\tyours, typed by the lead\t" substr(y, 3); if (x) print "word\tin your name with no event from the gate\t" substr(x, 3) }' <<< "$RR_EVS"
    [ -z "${RR_PROWS:-}" ] || printf '%s\n' "$RR_PROWS" | awk -F'\t' 'NF { print "planrow\t" $1 "\t" $2 }'
    [ -z "${RR_HH:-}" ] || rr_fact handholds "$RR_HH"
    [ -z "${RR_TR:-}" ] || rr_fact ratio "$RR_TR"
    [ -z "${RR_CP:-}" ] || rr_fact ratio "$RR_CP"
    rr_fact acceptance "$RR_TACC"
    rr_fact regression "$RR_TREG"
    bionic_need line.sh line_standing_open && line_standing_open "$(line_record "$PV_PLAN")" 2>/dev/null | while IFS='	' read -r l x _; do [ -z "$l" ] || rr_fact standing-red "$(line_open_said standing "$l" "${x:0:8}")"; done
    bionic_need line.sh line_slow_open && line_slow_open "$(line_record "$PV_PLAN")" 2>/dev/null | while IFS='	' read -r l x; do [ -z "$l" ] || rr_fact slow-suite "$(line_open_said slow "$l" "$x")"; done
    [ -z "$RR_PROOF" ] || printf '%s\n' "$RR_PROOF" | awk -F'\t' '$1 != "landed"'
    [ -z "$RR_BEFORE" ] || printf '%s\n' "$RR_BEFORE"
    printf '%s\n' "$RR_REVIEWS" | while IFS= read -r l; do [ -z "$l" ] || printf 'review\t%s\n' "$l"; done
    # A finding's code not run again is said with the landings since the last whole run that read it.
    printf '%s' "$RR_FLINES" | while IFS='	' read -r k l x o m i _; do
      [ -n "$k" ] || continue
      case "$i" in "not run again: "?*) i="$(rr_unrun "${i#not run again: }")" ;; esac
      rr_fact "$k" "$l" "$x" "$o" "$m" "$i"
    done
    rr_fact findings "$(printf '%s' "$RR_FLINES" | /usr/bin/grep -c .)"
    m="asks you at Claude Code's permission screen"
    ! bionic_need seal.sh screen_state || ! screen_state "$PV_REPO" || m="runs unasked, by permission-screen: off"
    x="${RR_REL:+$RR_REL approves $RR_H8, pushes the working branch and opens}"
    x="${x:---by-hand <address> approves $RR_H8, once a person has pushed and opened}"
    rr_fact yes "${RR_STANDS:+what the verdict names is settled first; then }release $x its pull request against $RR_INTO, with no screen; the merge then $m${all:+. It stands for each waiver, raised limit and call listed first}"
  }

  # rr_unrun <path or suite> -> `not run again: <it> — ` the landings since the last whole run whose suites, or those
  # suites' census lines, name it, or that none reads it.
  rr_unrun() {
    local c="$PV_REPO/tests/CENSUS.md"; [ -f "$c" ] || c=/dev/null
    printf '%s\n' "$RR_PROOF" | awk -F'\t' '$1 == "landed" { print $2, $3, $4, $5 }' | awk -v w="$1" -v c="$c" '
      FILENAME == c { if (split($0, f, / [|] /) >= 4 && index(f[4], w)) s[f[1]] = 1; next }
      { n = split($3, u, ","); for (i = 1; i <= n; i++) { sub(/^tests\//, "", u[i]); if (u[i] == w || u[i] in s) { r = r (r ? "; " : "") $2 " at " $1 " (" u[i] ", " $4 ")"; break } } }
      END { printf "not run again: %s — %s\n", w, r ? "read since the last whole run by " r : "no landing since the last whole run reads it" }' "$c" -
  }

  # rr_said < facts -> each fact as one plain line, `<kind>: <its fields joined by " · ">`, an empty or `-` field left out.
  rr_said() {
    awk -F'\t' 'NF { o = ""; for (i = 2; i <= NF; i++) if ($i != "" && $i != "-") o = o (o == "" ? "" : " · ") $i
      print $1 (o == "" ? "" : ": " o) }'
  }

  # A check that ran late is no act: the release approval says it on its own line.
  rr_hand_list() {  # -> writes RR_HAP, never at a preview, and RR_HFACTS, its kinds' counts and the late ends
    local f="$RR_DIR/hand-acts.md" o=""
    if [ "$RR_PREVIEW" != yes ]; then
      [ -d "$RR_DIR" ] || mkdir -p "$RR_DIR" 2>/dev/null
      [ ! -d "$RR_DIR" ] || [ -L "$f" ] || ! bionic_need root.sh bionic_new || ! bionic_new "$f.new" || o="$BIONIC_NEW"
    fi
    RR_HFACTS="$(reader_kept_read "$PV_PLAN" both -v o="$o" -v p="$RR_HAP" -v t="${RR_DIR##*/} at $RR_H8" '
      BEGIN { if (o != "") printf "# Hand acts — %s\n\nEach act taken by hand, from the run\047s log: kind · when · what it was done to · why. The checks that ran\nlate are not acts and are said on their own line.\n\n", t > o }
      !_pl && $1 == "count" && $2 == "of=late" { late = line_kv("n") }
      _pl && $1 == "hand" {
        if (line_kv("ev") == "published") { k = "landing"; d = line_kv("row") }
        else { k = line_kv("what"); d = line_kv("act"); if (d == "") d = line_kv("name"); if (d == "") d = line_kv("row"); if (d == "") d = line_kv("who") }
        if (k == "") k = "unnamed"
        if (o != "") printf "- %s · %s · %s · %s\n", k, line_kv("at"), (d == "" ? "-" : d), line_kv("why") > o
        if (!(k in c)) ko[++n] = k; c[k]++ }
      END { for (i = 1; i <= n; i++) printf "handcount\t%s\t%d\t%s\n", ko[i], c[ko[i]], p; if (late > 0) printf "lateends\t%d\n", late }')" || { [ -z "$o" ] || rm -f "$o"; poker_fold_unread "$RR_AGAIN"; }
    [ -n "$o" ] && mv -f "$o" "$f" 2>/dev/null || [ -z "$o" ] || rm -f "$o" 2>/dev/null
    return 0
  }

  rr_record() {  # <page text> -> writes the page and its replay table beside the run's records; prints nothing
    local f n=2 i
    f="$RR_DIR/release-approval-$RR_H8.md"
    while [ -f "$f" ] && /usr/bin/grep -q '^replied: ' "$f" 2>/dev/null; do
      f="$RR_DIR/release-approval-$RR_H8-$n.md"; n=$((n + 1))
    done
    mkdir -p "$RR_DIR" 2>/dev/null || return 0
    [ ! -L "$f" ] || return 0
    bionic_need root.sh bionic_new && bionic_new "$f.new" || return 0
    {
      printf '%s\n\n## Replay\n\n' "$1"
      printf 'release-approval/v1|plan=%s|head=%s|at=%s|decisions=%s\n' "$PV_PLAN" "$RR_HEAD" "${RR_AT:-$(iso_now)}" "$RR_N"
      for ((i = 0; i < RR_N; i++)); do
        printf 'release-approval/v1|dec=%s|key=%s|default=%s|other=%s|pick=%s|choices=%s/%s|why=%s\n' "$((i + 1))" "${RR_KEY[$i]}" \
          "${RR_DO[$i]}" "${RR_ELSE[$i]}" "${RR_PICK[$i]}" "$(rr_word "${RR_DLAB[$i]}")" "$(rr_word "${RR_OLAB[$i]}")" "${RR_WHYS[$i]}"
      done
      printf '%s' "$RR_CARRY" | while IFS= read -r i; do [ -z "$i" ] || printf 'carried: %s\n' "$i"; done
    } >| "$BIONIC_NEW" 2>/dev/null && mv -f "$BIONIC_NEW" "$f" 2>/dev/null
    rm -f "$BIONIC_NEW" 2>/dev/null
    return 0
  }

  poker_verb_release_approval() {
    local wv nm line key reply ac tier st au ruled person owes why fid sev reach state rows stated ttl sent ev q num dec grp h r role behind again ad od mk fk ftl u ua ub uc
    if ! bionic_need proof.sh proof_last_line || ! _proof_reader_load; then
      poker_unloaded "lib/proof.sh or lib/reader.sh" "release-approval with the same arguments"
    fi
    plan_verb_open release-approval
    _proof_facts_libsum || :; plan_read_hold "$PV_PLAN" || :
    if [ -n "$RR_ARG" ]; then
      if [ "$(sitrep_plan_real "$RR_ARG")" != "$(sitrep_plan_real "$PV_PLAN")" ]; then
        die "REFUSED — '$(clean "$RR_ARG")' is not the run this session is bound to ($PV_PLAN); the release approval is the bound run's, and nothing is written."
        exit 1
      fi
    fi
    RR_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || RR_HEAD=""
    case "$RR_HEAD" in
      [0-9a-f]*) : ;;
      *) die "REFUSED — the plan's working branch names no commit, so there is no head to put the release approval at; nothing is written."; exit 1 ;;
    esac
    RR_H8="${RR_HEAD:0:8}"
    RR_DIR="$(docs_root "$PV_REPO")/record/$(proof_plan_slug "$PV_PLAN")"
    bionic_need release-early.sh release_early || poker_unloaded "lib/release-early.sh" "release-approval with the same arguments"
    RR_EOUT="$( cd "$PV_REPO" && release_early "$PV_PLAN" 2>&1 )"; RR_ERC=$?
    # `release_early` answers 0 when early too, non-zero only when it could not ask, its first line the reason.
    if [ "$RR_ERC" -ne 0 ]; then
      RR_EARLY="$(printf '%s\n' "$RR_EOUT" | awk '!/^settles: / && NF { print; exit }')"
      RR_EARLY="${RR_EARLY:-release_early exited $RR_ERC}"
    else
      RR_EARLY="$(printf '%s\n' "$RR_EOUT" | awk -v e="$RELEASE_EARLY_LINE " 'index($0, e) == 1 { print; exit }')"
    fi
    if [ -n "$RR_EARLY" ] && [ "$RR_PREVIEW" != yes ]; then
      printf '%s\n' "$RR_EARLY" >&2
      case "$RR_EARLY" in "$RELEASE_EARLY_LINE "*) rr_withdraw; exit "$(refuse_ordinary_exit release-approval 1)" ;; esac
      exit 1
    fi
    RR_SETTLE="$(printf '%s\n' "$RR_EOUT" | sed -n 's/^settles: //p')"
    if ! known_limits_part "$PV_PLAN" >/dev/null && [ -n "$KL_UNSTATED" ]; then
      rr_gap "$(clean "$KL_UNSTATED") is carried with no Known-limits sentence, and the release entry cannot list it" \
        "finding-move $(clean "$KL_UNSTATED") stated '<its sentence>'"
    fi

    # Every fact is a reader answer over the kept fold, so the page says what the log holds now; rows are
    # `units_rows`'s.
    RR_PROJ="$(git_common_dir "$PV_REPO")"
    case "$RR_PROJ" in */.git) RR_PROJ="${RR_PROJ%/.git}"; RR_PROJ="${RR_PROJ##*/}" ;; *) RR_PROJ="${PV_REPO##*/}" ;; esac
    RR_AGAIN="release-approval$([ "$RR_PREVIEW" != yes ] || printf ' --preview') $PV_PLAN"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_header release; RR_REL="$(printf '%s\n' "$RR_ANS" | sed -n 's/^release=//p')"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_landed; RR_LANDED_IDS=" $(printf '%s\n' "$RR_ANS" | sed -n 's/.*|row=\([^|]*\)|.*/\1/p' | tr '\n' ' ')"
    # The hand-holds run from the plan's approval (`hand_holds_window`) to this render, whose instant is the page's
    # end and the replay line's `at=`; acts after it count in landing-report, not here.
    RR_AT="$(iso_now)"
    RR_PROWS="$(owed_plan_rows "$PV_PLAN")" || RR_PROWS=""
    # The plan's growth is read once, for the calls, the counts and the by-cause line.
    bionic_need units.sh units_growth || poker_unloaded "lib/units.sh" "$RR_AGAIN"
    RR_GROWTH="$(units_growth "$PV_PLAN" 2>/dev/null)"
    RR_HH="$(run_calls "$PV_PLAN" "$PV_REPO" "$RR_AT" "$RR_GROWTH")" || poker_fold_unread "$RR_AGAIN"
    # The tasks and criteria are the run's counts at the page's instant, the ones the entry and the pull request print.
    RR_COUNTS="$(run_counts "$PV_PLAN" "$PV_REPO" "$RR_AT" "$RR_HH" "$RR_GROWTH")" || poker_fold_unread "$RR_AGAIN"
    RR_TOTAL=0; RR_LANDED=0; RR_DROPPED=""; RR_ACT=(0 0); RR_ACW=(0 0)
    for line in ${RR_COUNTS%% · calls=*}; do
      case "$line" in tasks=*) RR_TOTAL="${line#*=}" ;; landed=*) RR_LANDED="${line#*=}" ;; dropped=*) RR_DROPPED="${line#*=}" ;;
        criteria=*) RR_ACT[0]="${line#*=}" ;; waived=*) RR_ACW[0]="${line#*=}" ;;
        yours=*) RR_ACT[1]="${line#*=}" ;; yours-waived=*) RR_ACW[1]="${line#*=}" ;; esac
    done
    RR_CALLF=""
    case "$RR_HH" in *$'\n'*) RR_CALLF="${RR_HH#*$'\n'}"; RR_HH="${RR_HH%%$'\n'*}" ;; esac

    RR_N=0; RR_ASIDE=""; RR_FASKS=""
    RR_KIND=(); RR_KEY=(); RR_DO=(); RR_ELSE=(); RR_WHYS=(); RR_SUBJ=(); RR_DLAB=(); RR_OLAB=(); RR_DDO=(); RR_ODO=(); RR_PICK=()

    # Waivers: the run's open waive: asks, then the ones the red check owes, each once, never the regression; one
    # another session raised is owed too. A gate's ask is an aside in its own words (`owed_list_plan`).
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_asks
    RR_WAIVE="$(printf '%s\n' "$RR_ANS" | sed -n 's/.*|key=\(waive:[^|]*\)|.*/\1/p' | /usr/bin/grep -vx 'waive:regression')"
    RR_OWEDL="$(owed_list_plan "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
    while IFS='	' read -r key _ _ reply; do
      case "$key" in gate:?*) RR_ASIDE="${RR_ASIDE}$key	${reply#poker: }"$'\n' ;; esac
    done <<RR_OWED
$RR_OWEDL
RR_OWED
    RR_WAIVE="$(printf '%s\n%s\n' "$RR_WAIVE" "$(printf '%s\n' "$RR_SETTLE" | /usr/bin/grep '^waive:' | /usr/bin/grep -vx 'waive:regression')" | awk 'NF && !seen[$0]++')"
    RR_JUDGED=""
    if [ -n "$RR_WAIVE" ]; then RR_JUDGED="$(facts_state "$PV_PLAN" "$RR_HEAD" 2>/dev/null)"; [ $? -ne 2 ] || RR_JUDGED=""; fi
    while IFS= read -r key; do
      [ -n "$key" ] || continue
      q="${key#waive:}"
      if [ -n "$RR_JUDGED" ] && facts_question_covered "$RR_JUDGED" "$q"; then
        [ "$RR_PREVIEW" = yes ] || poker_owed_close "$PV_REPO" "$key" "passing reading"
        continue
      fi
      line="$(proof_last_line "$PV_PLAN" review "$q" 2>/dev/null)"; why="not held at this head"; fid=""; wv="waive $q"
      # A failing review's waiver is the sentence of the worst cause it still owes.
      IFS=$'\t' read -r ev reply <<< "$(printf '%s\n' "$RR_JUDGED" | awk -F'\t' -v q="$q" '$1 == "review" && $2 == q && $5 == "failing" { print $6 "\t" $7; exit }')"
      # One held by its causes with no call alone waits on those, and one that failed is released over by a decision.
      case "$reply" in unweighed|asked) continue ;; esac
      if [ -n "$ev" ]; then why="failing at this head"; [ -n "$reply" ] || wv="$OWED_OVER"
        fid="$(proof_findings_standing "$PV_PLAN" 2>/dev/null | awk -v e="$ev#" \
          'index($1, e) == 1 && $4 ~ /^(fix|unweighed|asked)$/ && (f == "" || $2 < b) { f = $1; b = $2 } END { print f }')"; fi
      sent="$(proof_finding_stated "$PV_PLAN" "$fid")"; sent="${sent%.}"
      [ -z "$fid" ] || [ -n "$sent" ] || rr_unstated "the $q review fails at this head" "$fid"
      rr_add waive "$key" "$wv" "-" "-" "${sent:-The $q review, $why}." waive withhold \
        "the release goes without a passing $q review at this head, and the waiver is recorded as yours" \
        "the $q review must pass at this head before the release"
    done <<RR_WAIVES
$RR_WAIVE
RR_WAIVES

    # Rows, as `rr_rows` rules them: proved when discharged and ruled, waived when ruled waived. Every other row is a
    # decision: a discharged `awaits` row the user's to confirm or waive, any other waived or run.
    # Each count is held twice: 0 the run's criteria, 1 the person's own.
    RR_ACP=(0 0); RR_ACU=(0 0); RR_ACA=(0 0); RR_ACR=(0 0); RR_ACC=(0 0); RR_ACL=(0 0); RR_MISS=""; RR_OWED=""
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_step; RR_CUR="$(printf '%s\n' "$RR_ANS" | sed -n 's/^n=//p')"
    RR_REFS="$(proof_refutes "$PV_PLAN")" && RR_EVS="$(reader_events "$PV_PLAN")" || poker_fold_unread "$RR_AGAIN"
    if ! RR_ROWS="$(rr_rows "$PV_PLAN" "${RR_CUR:-$PV_CUR}")"; then
      poker_unread "each matrix row's ruling (lib/walls.sh, over the run's facts)" "$RR_AGAIN"
    fi
    poker_fold_ask RR_REFD "$RR_AGAIN" "$PV_PLAN" reader_refuted
    RR_PLACES=""; case "$RR_EVS" in *'|ev=place|'*) poker_fold_ask RR_PLACES "$RR_AGAIN" "$PV_PLAN" reader_places ;; esac
    RR_WAITS=" "; while IFS=$'\t' read -r ac _ _ st; do [ "$st" != waiting ] || RR_WAITS="$RR_WAITS$ac "; done <<< "$RR_PLACES"
    if ! RR_MEASURES="$(rr_measures "$PV_PLAN")"; then
      poker_unread "each measure row's record (lib/walls.sh, over the run's facts)" "$RR_AGAIN"
    fi
    while IFS=$'\037' read -r ac tier st au ruled person owes; do
      [ -n "$ac" ] || continue
      g=0; [ "$tier" != T4 ] || g=1
      if [ "$ruled" = 1 ] && [ "$st" = discharged ] && [ -z "$owes" ]; then
        RR_ACP[g]=$((RR_ACP[g] + 1))
        continue
      fi
      [ "$ruled" != 1 ] || [ "$st" != waived ] || continue
      # A row owed at a later step is no decision; the bottom line names it, so it never says every criterion is
      # proved while one is pending.
      case "$ruled" in
        owed:9) RR_ACC[g]=$((RR_ACC[g] + 1)); RR_OWED="${RR_OWED:+$RR_OWED }$ac:close"; continue ;;
        owed:*) RR_ACL[g]=$((RR_ACL[g] + 1)); RR_OWED="${RR_OWED:+$RR_OWED }$ac:later"; continue ;;
      esac
      RR_MISS="${RR_MISS:+$RR_MISS }$ac"
      # A refuted row the gate owes no ruling on is no decision, and no proof either.
      if [ "$ruled" = 1 ] && [ "$st" = refuted ]; then RR_ACU[g]=$((RR_ACU[g] + 1)); continue; fi
      if [ "$person" = awaits ] && [ "$st" = discharged ]; then
        RR_ACA[g]=$((RR_ACA[g] + 1))
        rr_add row "row:$ac" "approve $ac" "waive $ac" "a T4 criterion, the user's own check" \
          "$(rr_criterion_says "$ac" "your own check, not confirmed yet")" confirm waive \
          "$ac is confirmed on your word, and counts as proved" "$ac is waived on your word, and the release goes without it"
        continue
      fi
      if [ "$st" != pending ]; then RR_ACU[g]=$((RR_ACU[g] + 1)); else RR_ACR[g]=$((RR_ACR[g] + 1)); fi
      behind=""; case "$au"$'\n'"$RR_REFD" in REFUTED*|*$'\n'"$ac"$'\t'*) behind=yes ;; esac
      if [ "$au" = REFUTED ]; then why="refuted by the auditor"
      elif [ -n "$behind" ]; then why="refuted by a review"
      elif [ -n "$owes" ]; then why="which still owes $owes"
      elif [[ "$st$RR_WAITS" == pending*" $ac "* ]]; then why="its corrected test waits for the evidence review to confirm it"
      elif [ "$st" != discharged ]; then why="not run on this release"
      else why="not confirmed by the auditor on this release"; fi
      sent=""; wv="waive $ac"
      if [ -n "$behind" ]; then
        # A refutation is waived by the person's call on its cause, and by nothing else.
        fid="$(rr_ref "$ac" 2)"; [ -z "$fid" ] || { sent="$(proof_finding_stated "$PV_PLAN" "$fid")"; wv="finding-move $fid defer --why '<why>' --starter person"; }
        [ -n "$sent" ] || rr_unstated "$ac is refuted" "$fid"
      fi
      sent="${sent:-$(rr_criterion_says "$ac" "$why")}"
      rr_add row "row:$ac" "$wv" "-" "$why" "${sent%.}." waive "run it" \
        "$ac is waived on your word, and the release goes without it" "$ac stays open, and the release waits until its test passes at this head"
    done <<RR_ROWS_EOF
$RR_ROWS
RR_ROWS_EOF
    if [ "$((RR_ACT[0] + RR_ACT[1]))" -eq 0 ]; then
      RR_TACC="❔ acceptance — the matrix holds no criterion"
    else
      x=""
      for g in 0 1; do
        [ "${RR_ACT[g]}" -gt 0 ] || continue
        line=""
        # One of the person's own counts as proved only once they confirmed it.
        [ "$((g * RR_ACP[g]))" -eq 0 ] || line="${RR_ACP[g]} confirmed by you"
        [ "${RR_ACW[g]}" -eq 0 ] || line="${line:+$line, }${RR_ACW[g]} waived by you"
        [ "${RR_ACU[g]}" -eq 0 ] || line="${line:+$line, }${RR_ACU[g]} not confirmed by the auditor"
        [ "${RR_ACA[g]}" -eq 0 ] || line="${line:+$line, }${RR_ACA[g]} awaiting your confirmation"
        [ "${RR_ACR[g]}" -eq 0 ] || line="${line:+$line, }${RR_ACR[g]} not run"
        [ "${RR_ACC[g]}" -eq 0 ] || line="${line:+$line, }${RR_ACC[g]} owed by the close"
        [ "${RR_ACL[g]}" -eq 0 ] || line="${line:+$line, }${RR_ACL[g]} owed at a later step"
        [ "$g" = 0 ] || x="${x:+$x; }yours, counted apart: "
        x="$x${RR_ACP[g]} of $(english_plural "${RR_ACT[g]}" criterion criteria) proved${line:+; $line}"
      done
      # An early page holds only the settles the gate gave before it stopped, so its rows are not the gate's whole answer.
      if [ -n "$RR_EARLY" ]; then RR_TACC="❔"; elif [ -z "$RR_MISS" ]; then RR_TACC="✅"; else RR_TACC="✖️"; fi
      RR_TACC="$RR_TACC acceptance — $x"
    fi

    # Findings: one fact each, no decision but to take back a carry; one that owes a sentence and has none is counted by its title.
    RR_FLINES=""; RR_FIDS=""; RR_CARRY=""; RR_FKEYS=""
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_reviews
    RR_QOF="$(printf '%s\n' "$RR_ANS" | awk -F'|' "$_LINE_FIELDS_AWK"'
      line_kv("ev") == "proof" { print line_kv("evidence") "\t" line_kv("question") }')"
    # A preview opens nothing: the findings' reader gets a ledger key no file can carry.
    if [ "$RR_PREVIEW" = yes ]; then
      RR_DISP="$( cd "$PV_REPO" && OWED_SID="preview/none" finding_disposition 2>&1 )"
    else
      RR_DISP="$( cd "$PV_REPO" && finding_disposition 2>&1 )"
    fi
    while IFS= read -r line; do
      case "$line" in "poker: finding "*) : ;; *) continue ;; esac
      line="${line#poker: }"
      fid="$(printf '%s' "$line" | awk '{ print $2 }')"; sev="$(printf '%s' "$line" | awk '{ print $3 }')"
      state="$(rr_field "$line" state)"; rows="$(rr_field "$line" row)"; ev="$(rr_field "$line" record)"
      stated="$(rr_field "$line" stated)"; [ "$stated" != - ] || stated=""
      sent="${stated:-$(rr_field "$line" sentence)}"; sent="${sent%.}"; ftl="$(rr_field "$line" title)"
      fk=""; [ -n "$sent" ] || { sent="${ftl%.}"
        case "$(proof_finding_sentence "$PV_PLAN" "$fid" 2>/dev/null)" in never$'\t'*) ;; *) fk=finding-unstated ;; esac; }
      q="$(printf '%s\n' "$RR_QOF" | awk -F'\t' -v e="$ev" '$1 == e { q = $2 } END { print q }')"; num="${fid##*#}"
      RR_FIDS="${RR_FIDS}finding:$fid"$'\n'
      [ "$state" != deferred ] || RR_CARRY="${RR_CARRY}$fid"$'\n'
      # A finding a piece pass and a whole pass of one question both raise is one finding: the first is kept.
      proof_finding_key key "$q" "$ftl"; case $'\n'"$RR_FKEYS" in *$'\n'"$key"$'\n'*) continue ;; esac
      RR_FKEYS="$RR_FKEYS$key"$'\n'
      dec=""; grp=C
      [ "$rows" != "—" ] || rows=""
      if [ "$state" = fixed ] || [ -n "$rows" ]; then
        grp=F; dec=""
        for ac in $(printf '%s' "$rows" | tr ',' ' '); do
          case "$RR_LANDED_IDS" in *" $ac "*) : ;; *) dec=open ;; esac
        done
        [ "$state" = fixed ] || [ -z "$dec" ] || sent="$sent (not landed yet)"
        dec=""
      elif [ "$state" = waived ]; then grp=A
      elif for ac in $(rr_ref "$fid" 1); do ! dec="$(rr_dec_of "row:$ac")" || break; done; [ -n "$dec" ]; then
        grp=A
      elif [ "$state" = deferred ] && printf '%s' "$RR_AGAINST" | /usr/bin/grep -qxF -- "finding:$fid" && ! rr_carried "$RR_DIR" "$fid"; then
        rr_add finding "finding:$fid" "-" "finding-move $fid fix --why '<why>' --starter person" "the release approval: fixed instead of carried" \
          "$sent (${q:-a review} #$num)." carry "fix now, one row" "it stays carried as a known limit of this release" \
          "a row is added to fix it, and the release waits until that row lands"
        grp=A; dec="$RR_N"
      elif case "$state" in unweighed) line="no call yet" ;; asked) line="asked of you" ;; fix) line="called to fix" ;; *) false ;; esac; then
        grp=A; dec="$(rr_dec_of "waive:$q")" || { dec=""; sent="$sent ($line)"; }
      fi
      case "$grp" in
        F) [ -n "$fk" ] || fk=finding-fixed; ftl="${q:-a review} #$num${rows:+ · fixed by $(printf '%s' "$rows" | sed 's/,/, /g')}" ;;
        A) [ -n "$fk" ] || fk=finding; ftl="${q:-a review} #$num"; [ "$state" != waived ] || ftl="$ftl · waived by you" ;;
        C) [ -n "$fk" ] || fk=finding-carried; ftl="${q:-a review} #$num"; [ -z "$stated" ] || sent="$stated" ;;
      esac
      # A reviewer's `unrun: <n> <path or suite>` note rides with its finding, with the census that maps code to suites.
      u=""; while read -r ua ub uc; do [ "$ua $ub" != "unrun: $num" ] || u="$uc"; done 2>/dev/null < "${RR_DIR%/record/*}/$ev"
      RR_FLINES="${RR_FLINES}$(rr_fact "$fk" "$sev" "$sent${dec:+ (decision $dec)}" "$fid" "$ftl" "${u:+not run again: $u}" "$([ -z "$u" ] && printf %s - || printf %s "$PV_REPO/tests/CENSUS.md")")"$'\n'
      [ -z "$dec" ] || RR_FASKS="${RR_FASKS}$(finding_owed_key "$fid")"$'\n'
    done <<RR_DISP_EOF
$RR_DISP
RR_DISP_EOF

    # Approvals: every name an open row reads, release and merge first, each not yet given. The release is put only
    # on a proven version (`proof_unproven`), and the page says why it is not asked on another. A release approval
    # the head moved past is put again: `release_early` settles the advance's refusal as this page's decision
    # (`settles: approve:release`), and the reply writes a second line. Only the judge says it is stale: its refusal,
    # or its test of the approved head (`cur8_release_holds`). The merge is put again beside it when its newest line
    # names another head (`proof_approved_head`); a merge given at this head stands.
    RR_NAMES=""; RR_RELAGAIN=""
    RR_INTO="$(plan_integration_branch "$PV_PLAN")"
    RR_ANAMES="$(units_approval_names "$PV_PLAN" 2>/dev/null)"
    RR_UNP="$(proof_unproven "$PV_PLAN" "$PV_REPO" "$RR_HEAD")" || RR_UNP=""
    for nm in release merge $RR_ANAMES; do
      [ "$nm" != plan ] || continue
      case " $RR_NAMES " in *" $nm "*) continue ;; esac
      case $'\n'"$RR_ANAMES"$'\n' in *$'\n'"$nm"$'\n'*) : ;; *) continue ;; esac
      RR_NAMES="$RR_NAMES $nm"
      [ "$nm" != release ] || [ -z "$RR_UNP" ] || continue
      again=""
      if proof_approved "$PV_PLAN" "$nm"; then
        h="$(proof_approved_head "$PV_PLAN" "$nm" 2>/dev/null)" || h=""
        case "$nm" in
          release)
            case $'\n'"$RR_SETTLE"$'\n' in
              *$'\n'approve:release$'\n'*) RR_RELAGAIN=yes ;;
              *) { [ -n "$h" ] && ! cur8_release_holds "$h" "$RR_HEAD"; } || continue; RR_RELAGAIN=yes ;;
            esac ;;
          merge) [ -n "$RR_RELAGAIN" ] && [ "$h" != "$RR_HEAD" ] || continue ;;
          *) continue ;;
        esac
        again="again at this head${h:+: $(rr_since "$h")}"
      fi
      case "$nm" in
        release) line="Release${RR_REL:+ $RR_REL}${again:+ $again}"; ad="it is approved at $RR_H8, and what waits on it goes on"
          od="nothing is released, and the run waits at this head" ;;
        merge) line="Merge${RR_INTO:+ into $RR_INTO}${again:+ $again}"; ad="the branch is approved to merge${RR_INTO:+ into $RR_INTO}"
          od="the branch stays unmerged" ;;
        *) line="Approval $nm"; ad="$nm is approved, and the rows that wait on it go on"; od="the rows that wait on $nm stay held" ;;
      esac
      if [ "$nm" = size-room ]; then
        RR_ASIDE="${RR_ASIDE}approve:$nm	Approval $nm: the rows that wait on it stay held until it is given"$'\n'
        RR_FASKS="${RR_FASKS}approve:$nm"$'\n'; continue
      fi
      rr_add approve "approve:$nm" "approve $nm" "-" "-" "$line." approve withhold "$ad" "$od"
    done

    [ -z "$RR_UNP" ] || { RR_ASIDE="${RR_ASIDE}approve:release	Release${RR_REL:+ $RR_REL} is not asked: $RR_UNP"$'\n'; RR_FASKS="${RR_FASKS}approve:release"$'\n'; }

    # A floor the whole run left red is named on the Tests line with its exit; no approval settles it.
    RR_WHOLE="$(proof_whole_text "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
    RR_REDS="$(proof_merge_ask "$PV_PLAN" "$PV_REPO" "$RR_HEAD" 2>/dev/null)"
    case $? in 2) : ;; 3) RR_REDS=""; RR_WHOLE="$(bionic_unread "the whole run's proof at ${RR_HEAD:0:8}")" ;; *) RR_REDS="" ;; esac
    rr_order

    # Every ask waiting on the person (`ask_waits_on`) is on the page: one not numbered above is an aside in its own
    # words. Never the regression's waiver.
    while IFS='	' read -r key _ ttl line; do
      case "$key" in ''|gate:*|finding:*|waive:regression|decide:goal:*) continue ;; esac
      rr_dec_of "$key" >/dev/null && continue
      case $'\n'"$RR_FASKS" in *$'\n'"$key"$'\n'*) continue ;; esac
      { declare -F ask_waits_on >/dev/null 2>&1 && [ "$(ask_waits_on "$key" "$PV_PLAN" "$PV_REPO")" = user ]; } || continue
      line="${line:-${ttl:-$key}}"; RR_ASIDE="${RR_ASIDE}$key	${line#poker: }"$'\n'
    done <<RR_USER_ASKS
$RR_OWEDL
RR_USER_ASKS

    # An --against naming nothing on the page or in the run is refused before anything is written; one naming a row
    # or criterion and no decision is a fix first (RR_FIX).
    RR_FIX=""
    while IFS= read -r key; do
      [ -n "$key" ] || continue
      rr_dec_of "$key" >/dev/null && continue
      printf '%s' "$RR_FIDS" | /usr/bin/grep -qxF -- "$key" && continue
      case "$key" in row:?*)
        { case $'\n'"$RR_ROWS" in *$'\n'"${key#row:}"$'\037'*) ;; *) plan_read_row "$PV_PLAN" Tasks id "${key#row:}" >/dev/null 2>&1 ;; esac; } \
          && { RR_FIX="${RR_FIX:+$RR_FIX }${key#row:}"; continue; } ;;
      esac
      die "REFUSED — --against $(clean "$key") names nothing the release approval or the run holds; nothing is written."
      exit 1
    done <<RR_AGAINST_EOF
$RR_AGAINST
RR_AGAINST_EOF
    [ -z "$RR_FIX" ] || for ((num = 0; num < RR_N; num++)); do
      [ "${RR_KIND[$num]}" = approve ] || continue
      # shellcheck disable=SC2086  # the fixes, one word each
      RR_PICK[num]=other; [ -z "$RR_FIX" ] || RR_ODO[num]="nothing is approved, and $(english_list 6 $RR_FIX) is fixed first"; RR_FIX=""
    done

    RR_GOALS="$(plan_goals_read "$PV_PLAN" "$(_wt_proofs_path "$PV_REPO" "$PV_PLAN")" \
      "$(landing_report "$(_wt_proofs_path "$PV_REPO" "$PV_PLAN")" "$PV_REPO" yes 2>/dev/null)")"
    # A matrix row no theme can read (no serves: and no dotted id) refuses the page before anything is written: the
    # Goals block would print a theme short. The criterion's Test design row names its requirement.
    RR_UNMAPPED="$(printf '%s\n' "$RR_GOALS" | awk -F'\t' '$1 == "mapping" && index($2, "not mapped: ") == 1 {
      n = split($3, a, " "); s = ""; for (i = 1; i <= n && i <= 5; i++) s = s (i > 1 ? ", " : "") a[i]
      if (n > 5) s = s " and " (n - 5) " more"
      print n "\t" s; exit }')"
    if [ -n "$RR_UNMAPPED" ]; then
      die "release-approval refused — ${RR_UNMAPPED%%	*} criteria map to no requirement (none named, and no dotted id): write each one's requirement in the Requirement cell of its row under ## Test design (${RR_UNMAPPED#*	})"
      exit 1
    fi

    # The regression is `proof_whole_text`'s line: green at a green run, or in its place when no red stands.
    RR_TREG="$RR_WHOLE"
    if bionic_need follow.sh follow_run_words; then RR_RUN="$(follow_run_words "$PV_REPO")"; else RR_RUN="$(bionic_unread "the whole run's command")"; fi
    case "$RR_TREG" in
      *" not since"*) RR_TREG="✖️ $RR_RUN: $RR_TREG" ;;
      "green at "*|"no whole run at "*) RR_TREG="✅ $RR_RUN: $RR_TREG" ;;
      *) RR_TREG="✖️ $RR_RUN: ${RR_TREG:-none}" ;;
    esac
    [ -z "$RR_REDS" ] || RR_TREG="$RR_TREG · $(proof_owed_needs "$RR_REDS")"
    # Under it, what proves the head (`proof_head`), its state being the line above's.
    RR_PROOF="$(proof_head "$PV_PLAN" "$PV_REPO" "$RR_HEAD" 2>/dev/null | awk '$1 == "state" { next }
      { for (i = 2; i <= NF; i++) if (length($i) == 40 && $i ~ /^[0-9a-f]+$/) $i = substr($i, 1, 8) }
      $1 != "landing" { print "run\t" $0; next }
      { n++; k[$5]++; print "landed\t" $2 "\t" substr($3, 5) "\t" substr($4, 8) "\t" $5 }
      END { if (!n) exit; t = n - k["code"]
        printf "regression\t  %d %s since the whole run: %d of code%s\n", n, (n == 1 ? "landing" : "landings"),
          k["code"], (t > 0 ? ", " t " prose or release" : "") }')"

    # The reviews: each question's newest reading, by the role the rigor deals it, covered or failing as
    # `facts_reviews` reads it at the head, with its reason. Only
    # a passed newest reading draws the pass mark. A plan the judge cannot deal shows the recorded result.
    # Each question counts its readings (review proofs) and its passes of the loop (diagnoses).
    RR_REVIEWS=""; RR_FAILED=""; RR_READ=""
    RR_COV="$(facts_reviews "$PV_PLAN" "$RR_HEAD" 2>/dev/null)"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_header rigor; RR_RIGOR="$(printf '%s\n' "$RR_ANS" | sed -n 's/^rigor=//p')"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_reviews
    while IFS= read -r line; do
      line_field_v r "$line" question && line_field_v h "$line" result && RR_READ="$RR_READ $r/$h"
    done <<< "$RR_ANS"
    for q in $PROOF_QUESTIONS; do
      role=critic
      [ "$q" != evidence ] || [ "$RR_RIGOR" != double ] || role=auditor
      line="$(proof_last_line "$PV_PLAN" review "$q" 2>/dev/null)"
      wat="$(proof_chain_head "$PV_PLAN" "$q")" || poker_fold_unread "$RR_AGAIN"
      case "$wat" in *" waiver "*) wat="${wat##* }" ;; *) wat="" ;; esac
      if [ -z "$line$wat" ]; then RR_REVIEWS="${RR_REVIEWS}❔ $q — not read yet"$'\n'; continue; fi
      IFS=$'\t' read -r _ _ cst _ cwhy <<< "$(printf '%s\n' "$RR_COV" | awk -F'\t' -v q="$q" '$1 == q { print; exit }')"
      r="$(rr_proof_field "$line" result)"
      case "$(facts_review_mark "${cst:-}" "$r")" in pass) mk="✅" ;; fail) mk="✖️" ;; *) mk="➖" ;; esac
      nr=0; np=0; cnt=""
      for r2 in $RR_READ; do case "$r2" in "$q/"*) nr=$((nr + 1)) ;; esac; done
      while IFS= read -r r2; do case "$r2" in "call	diagnosis	"*", $q	"*) np=$((np + 1)) ;; esac; done <<< "$RR_CALLF"
      if [ "$np" -gt 0 ]; then cnt="$(english_plural "$nr" reading readings), $(english_plural "$np" "pass of the loop" "passes of the loop"); "
      elif [ "$nr" -gt 0 ]; then cnt="$(english_plural "$nr" reading readings), no loop; "; fi
      said=""; why=""
      if [ -n "$line" ]; then
        h="$(rr_proof_field "$line" head)"
        behind="$(git -C "$PV_REPO" rev-list --count "$h..$RR_HEAD" 2>/dev/null)" || behind=""
        if [ "$h" = "$RR_HEAD" ] || [ "$behind" = 0 ]; then nm="$role at this head"
        elif [ -n "$behind" ]; then nm="$role at ${h:0:8}, $(english_plural "$behind" commit commits) behind"
        else nm="$role at ${h:0:8}"; fi
        case "${cst:-}:$r" in
          failing:*|:fail) why="$(facts_failing_words "${cwhy:-}")"; why="${why:+; $why}"; why="${why:-, failing}"; RR_FAILED="$RR_FAILED $q" ;;
          covered:pass) why="" ;;
          covered:*) why=", result ${r:-none}, covered at this head" ;;
          uncovered:pass) why=", passed, and owes one reading of what landed since"; [ "${cwhy:-}" != check ] || why=", passed, and owes the release check" ;;
          uncovered:*) why=", not covered at this head" ;;
          absent:*) why=", a review still owed at this head" ;;
          :pass) why="" ;;
          *) why=", ${r:-no result}" ;;
        esac
        said="$nm$why"
      elif [ "${cst:-}" = uncovered ]; then why=", not covered at this head"
      fi
      # The person's waiver, after the reading's words where there is one, at its time in the machine's zone.
      if [ -n "$wat" ]; then
        said="${said:+$said, }waived by you, $(sitrep_date "$(iso_epoch "$wat")" '%Y-%m-%d %-I:%M %p')"
        [ -n "$line" ] || said="$said$why"
      fi
      RR_REVIEWS="${RR_REVIEWS}$mk $q — $cnt$said"$'\n'
    done

    RR_SOFAR="$(sitrep_so_far "$PV_PLAN" --no-rows)"
    RR_HAP="record/$(proof_plan_slug "$PV_PLAN")/hand-acts.md"; rr_hand_list

    # The cap on tests and the copies, from the newest check proof's log; one at an earlier head says which.
    RR_TR=""; RR_CP=""
    if sitrep_check_log "$PV_PLAN" "$PV_REPO"; then
      RR_TR="$(sitrep_check_quote test-size "$RR_HEAD")"; RR_CP="$(sitrep_check_quote copies "$RR_HEAD")"
    fi

    # The release check's declared files (`release-check-files:`) the range from `release_base` to the head changes
    # (`_wt_check_judge`).
    RR_CHG=""; RR_RB=""
    line="$(config_value "$PV_REPO" release-check "" 2>/dev/null)"
    # A judge set by the person's word (RB_WORD) is named on the Tests line, with whose word it was.
    if [ -n "$line" ] && release_base "$PV_PLAN" "$PV_REPO" "$RR_HEAD"; then
      RR_RB="$RB_BASE"
      RR_CHG="$(_wt_check_judge "$PV_REPO" "$RB_BASE" "$RR_HEAD")" || RR_CHG=""
      [ -z "$RR_TR" ] || [ -z "$RB_WORD" ] || RR_TR="$RR_TR · judged by ${RB_BASE:0:8}, set by $RB_WORD"
    fi
    RR_BEFORE="$(rr_before)" || poker_fold_unread "$RR_AGAIN"

    # Each decision's ask is opened with the page's head and decisions, so a page put again opens it anew, and
    # before the print, which holds the release's number.
    RR_DRAWN="$( { echo "$RR_HEAD"; for ((num = 0; num < RR_N; num++)); do printf '%s %s %s %s\n' "${RR_KEY[$num]}" "${RR_PICK[$num]}" \
      "$(rr_word "${RR_DLAB[$num]}")" "$(rr_word "${RR_OLAB[$num]}")"; done; } | cksum)"
    RR_PUT=""; RR_D=""
    for ((num = 0; num < RR_N; num++)); do
      [ "$RR_PREVIEW" != yes ] || break
      key="${RR_KEY[$num]}"
      case "$key" in
        approve:*|waive:*|row:*) rr_item_answers "$num"
          OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$RR_ANS" "$key" "${key%%:*}: ${key#*:}" \
            "${key#*:} is decision $((num + 1)) on the release approval at $RR_H8" "$RR_DRAWN" >/dev/null 2>&1 && RR_PUT=yes
          case "$key:$OWED_PROMPT" in approve:release:D[1-9]*) RR_D="${OWED_PROMPT%% *} · " ;; esac ;;
      esac
    done
    RR_TEXT="$(rr_facts | rr_said)"
    [ "$RR_PREVIEW" = yes ] || rr_record "$RR_TEXT"
    printf '%s\n' "$RR_TEXT"
    [ -z "${RR_PUT:-}" ] || ! declare -F owed_unheard >/dev/null 2>&1 || owed_unheard >&2
    exit 0
  }

  # order records the order every suite obeys, its words; `order lift` ends it. Each says its way back. A bound run gets
  # one order event, else one line of record/orders.log:
  #
  #   order: given <ISO-UTC> "<words>"
  #   order: lifted <ISO-UTC> ""
  #
  # tests/run.sh asks `gate_order`, the one reader of both. A newer order replaces the open one. REFUSED (1),
  # nothing written: a lift with nothing open, the log a link.
  poker_verb_order() {
    local sid mode=log root log open plan="" run line
    if ! declare -F gate_order_of >/dev/null 2>&1; then
      poker_unloaded "lib/gate.sh" order
    fi
    sid="$(session_id 2>/dev/null)" || sid=""
    root="$(project_root_or_refuse "$PWD")" || exit 2
    if [ -n "$sid" ] && engaged_session "$root" "$sid"; then
      run="$(session_run "$root" "$sid")"
      case "$run" in 'bound-open '*) mode=plan; plan="${run#bound-open }" ;; esac
    fi
    if [ "$mode" = plan ]; then
      open="$(gate_order_plan "$plan")" || open=""
    else
      log="$(docs_root "$root")/record/orders.log"
      if [ -L "$log" ]; then
        die "REFUSED — $log is a link, and an order is not written through one; nothing was written."
        exit 1
      fi
      open="$(gate_order_of "$log")" || open=""
    fi
    if [ -n "$OR_LIFT" ]; then
      if [ -z "$open" ]; then
        die "REFUSED — no order is open$([ "$mode" = plan ] && printf ' in the run of %s' "$plan" || printf ' in %s' "$log"), so there is nothing to lift; nothing was written."
        exit 1
      fi
    fi
    OR_KIND=given; [ -z "$OR_LIFT" ] || OR_KIND=lifted
    OR_SAID=""; [ -n "$OR_LIFT" ] || OR_SAID="${OR_WORDS//|/ }"
    OR_WAS="${open#*\"}"; OR_WAS="${OR_WAS%\"}"
    OR_AT="$OR_KIND $(iso_now)"; line="order: $OR_AT \"$OR_SAID\""
    if [ "$mode" = log ]; then
      # A bionic folder made here gets its ignore file, as the handoff's does: the log is never tracked.
      [ -d "$root/.bionic" ] || { mkdir -p "$root/.bionic" 2>/dev/null && printf '*\n' > "$root/.bionic/.gitignore"; }
      if ! mkdir -p "${log%/*}" 2>/dev/null || ! printf '%s\n' "$line" >> "$log" 2>/dev/null; then
        poker_unwritten "$log" order
      fi
      say "order — $OR_AT, in $log (no run is bound)."
      order_undo; exit 0
    fi
    if ! bionic_need proof.sh proof_order_event \
       || ! proof_order_event "$plan" "$OR_KIND" "$OR_SAID"; then
      poker_unwritten "the order in the run's log of $plan" order
    fi
    say "order — $OR_AT, in the run's log of $plan; the plan is unchanged."
    order_undo; exit 0
  }
  order_undo() {  # a given order's way back is its lift; a lift's, the order it lifted
    if [ -z "$OR_LIFT" ]; then poker_undo "session-poker.sh order"; else say "order — undo: bash ${HOOK_DIR}/session-poker.sh order $(printf '%q' "$OR_WAS")"; fi
  }

  # check-from [<commit>] names the commit whose release check judges every landing and the release
  # check after it, in place of the release base (`release_base`). It loosens a protection, so it goes on the person's word; one
  # approval of key `judge`, read by the reader's `judge`: `head=` (the working head unless given) and `by=`. A commit
  # the working head does not hold is refused.
  poker_verb_check_from() {
    local head jc
    plan_verb_open check-from
    if ! bionic_need proof.sh proof_approval_event; then
      poker_unloaded "lib/proof.sh" check-from
    fi
    head="$(proof_branch_head "$PV_PLAN" "$PV_REPO" 2>/dev/null)" || head=""
    jc="$head"; [ -z "$CF_AT" ] || jc="$(git -C "$PV_REPO" rev-parse --verify -q "${CF_AT}^{commit}" 2>/dev/null)" || jc=""
    if [ -z "$head" ] || [ -z "$jc" ] || ! git -C "$PV_REPO" merge-base --is-ancestor "$jc" "$head" 2>/dev/null; then
      die "REFUSED — ${CF_AT:-the working head} is no commit the working head ${head:-<none: the plan names no working-branch head>} holds, and the judge is a commit that stands on the working branch; nothing was written. run again: session-poker.sh check-from <a commit the working head holds>"
      exit 1
    fi
    approval_who
    if ! proof_approval_event "$PV_PLAN" judge "by=$AP_WHO" "head=$jc"; then
      poker_unwritten "the judge event in the run's log of $PV_PLAN" check-from
    fi
    say "check-from — the release check is judged by ${jc:0:12}'s copy from now on, on the word of $AP_WHO, appended to the run's log of $PV_PLAN."
    exit 0
  }

  # promote: copies one durable record, an adr, a design or a requirement, into the project's tracked home under a
  # stable name (`promote_target` owns the destination and every refusal). It reads and writes no plan. The source is
  # absolute, else project-root-relative, else docs-root-relative, read against the state home; the copy goes under
  # the top level of the checkout the verb runs in, so from a row's tree it lands in that tree. A second promotion
  # replaces the first.
  # REFUSED (1), nothing copied: no such file, or anything promote_target refuses. REFUSED (2): no project root.
  poker_verb_promote() {
    local root top src to err
    root="$(cd "$(project_root "$PWD")" 2>/dev/null && pwd -P)"
    if [ -z "$root" ]; then
      die "REFUSED — cannot resolve the project root from the working directory. Nothing was copied."
      exit 2
    fi
    top="$(git -C "$PWD" rev-parse --show-toplevel 2>/dev/null)" && top="$(cd "$top" 2>/dev/null && pwd -P)" || top=""
    [ -n "$top" ] || top="$root"
    src="$(docs_path "$root" "$PR_ARG")"
    if [ ! -f "$src" ]; then
      die "REFUSED — no file $(clean "$PR_ARG") (read as $src). Nothing was copied."
      exit 1
    fi
    src="$(cd "${src%/*}" 2>/dev/null && pwd -P)/${src##*/}"
    err="$(mktemp "${TMPDIR:-/tmp}/bionic-promote.XXXXXX")" || err=/dev/null
    if ! to="$(promote_target "$top" "$PR_KIND" "$src" 2>"$err")"; then
      die "REFUSED — $(sed 's/^promote: //' "$err" 2>/dev/null). Nothing was copied."
      rm -f "$err"
      exit 1
    fi
    rm -f "$err"
    if [ -f "$to" ] && cmp -s "$src" "$to"; then
      say "promote — ${to#"$top"/} already holds ${src#"$root"/}; nothing changed.$([ "$top" = "$root" ] || printf ' The tree is %s.' "$top")"
      exit 0
    fi
    BIONIC_NEW=""
    if ! { mkdir -p "${to%/*}" && bionic_need root.sh bionic_new && bionic_new "$to.promote" \
           && cp "$src" "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$to"; }; then
      [ -z "$BIONIC_NEW" ] || rm -f "$BIONIC_NEW"
      poker_unwritten "$to (nothing was copied)" "promote with the same arguments"
    fi
    if [ "$top" = "$root" ]; then
      say "promote — ${src#"$root"/} is promoted to ${to#"$root"/}."
    else
      say "promote — ${src#"$root"/} is promoted to ${to#"$top"/} in $top."
    fi
    exit 0
  }
