# shellcheck shell=bash
# hooks/poker/charter.sh — what the next release is chartered from: where a run's time went (account). A part of
# hooks/session-poker.sh, which sets every global and loads it; defines functions only.

# THE ACCOUNT. One line a figure, in this order: `<key>: <value> — <what it measures> · from: <n> <events>, …`, the
# events by their names in the run's log. A figure whose events the log holds none of is `not recorded`, never 0: a
# landing proves that a return would have been recorded, and nothing proves it of a wake. A figure another reader
# computes is that reader's. No roster and no transcript is read, so a finished run gives the figures it gave at its end.

# _account_events <run log> <the approval's epoch, or empty> <the tasks that fix a review's finding, blank-split> -> the
# figures no other reader computes: `n TAB <event> TAB <count>` for each event read, then `<key> TAB <value>`, and
# `why TAB <row> TAB <causes>` per task sent back
_account_events() {
  reader_kinds "$1" abandon,ask,begin,cancel,decision,dispatch,follow,hand,opinion,proof,published,ready,returned,run,step,stop,wake \
    -v since="${2:-}" -v fixes=" $3 " "$_TIME_ISO_AWK"'
    function add(S, k) { if (!((S, k) in N)) O[S, ++M[S]] = k; N[S, k]++ }
    # The commonest first, and of two as common the one met first.
    function tally(S,   i, j, k, o) {
      for (i = 2; i <= M[S]; i++) { k = O[S, i]; for (j = i - 1; j >= 1 && N[S, O[S, j]] < N[S, k]; j--) O[S, j + 1] = O[S, j]; O[S, j + 1] = k }
      for (i = 1; i <= M[S]; i++) o = o ", " O[S, i] " " N[S, O[S, i]]
      return substr(o, 3) }
    { e = line_ev(); t = iso2epoch(line_kv("at")); r = line_kv("row"); v = "" }
    e == "proof" { v = "kind" } e ~ /^(begin|hand)$/ { v = "what" } e == "cancel" { v = "of" }
    { C[v == "" ? e : e " " v "=" line_kv(v)]++ }
    e == "returned" { w = line_kv("why"); add("why", w); if (!((r, w) in had)) { had[r, w] = 1; if (!(r in W)) R[++nr] = r; W[r] = W[r] (W[r] == "" ? "" : " and ") w } }
    e == "proof" && line_kv("kind") == "review" && first == "" { first = t }
    e == "published" && first != "" && index(fixes, " " r " ") { nf++; last = t }
    e == "follow" { nw++; add("run", line_kv("result")); if ((s = line_kv("secs")) ~ /^[0-9]+$/) { nt++; secs += s; if ((w = line_kv("width")) != "") { if (!(w in S)) WO[++wn] = w; S[w] += s } } }
    e == "wake" { add("wake", line_kv("kind")); add("how", line_kv("how")) }
    e == "opinion" { no++; if ((c = line_kv("cost")) != "") { nc++; cost += c } }
    e == "decision" && line_kv("verb") == "put" { rec[line_kv("d")] = line_kv("rec") }
    e == "decision" && line_kv("verb") ~ /^(ruled|withdrawn)$/ && since != "" && t > since + 0 { nd++; s = line_kv("said")
      add("said", line_kv("verb") == "withdrawn" ? "the question rejected" : line_kv("by") == "orchestrator" ? "the orchestrator'"'"'s own" \
        : (s == "yes" || s == rec[line_kv("d")]) ? "as recommended" : "another answer") }
    END {
      for (k in C) print "n\t" k "\t" C[k]
      for (i = 1; i <= nr; i++) print "why\t" R[i] "\t" W[R[i]]
      if (C["returned"]) print "returns\t" C["returned"] ": " tally("why"); else if (C["ready"]) print "returns\t0"
      if (first != "") { print "review\t" (nf ? sprintf("%.1f h", (last - first) / 3600) : "no fix landed"); print "fixes\t" nf + 0 }
      for (i = 1; i <= wn; i++) x = x sprintf(", %d at width %s", S[WO[i]] / 60 + 0.5, WO[i])
      if (nw) print "whole\t" nw ": " ((g = N["run", "green"]) ? g " green" : "") (g && N["run", "red"] ? ", " : "") (N["run", "red"] ? N["run", "red"] " red" : "") "; " \
        (nt ? sprintf("%d min", secs / 60 + 0.5) (nt < nw ? " over the " nt " that recorded their length" : "") x : "length not recorded")
      if (nd) print "decisions\t" nd ": " tally("said")
      if (C["wake"]) print "wakes\t" C["wake"] ": " tally("wake") "; " tally("how")
      if (nc) print "money\t" sprintf("%.2f dollars, %d of %d asks with a cost", cost, nc, no)
    }'
}

# _account_landings <`landing_report`'s rows on stdin>, ACCOUNT_WHY `_account_events`'s `why` lines -> `rework` and
# `waits` lines, each a key and its value: the hours a task was out of its landing under its causes, and each task's waits once
_account_landings() {
  awk '
    BEGIN { n = split(ENVIRON["ACCOUNT_WHY"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") == 3) W[f[2]] = f[3] }
    { for (i = 2; i <= NF; i++) {
        if ($i ~ /^rework=[0-9]/) { q = 1; m = substr($i, 8) + 0; T += m; if (m > 0) { if (!((w = W[$1]) in H)) O[++k] = w; H[w] += m } }
        if ($i ~ /^room=[0-9]/ && !($1 in seen)) { seen[$1] = 1; nt++; room += substr($i, 6) } } }
    END {
      for (i = 2; i <= k; i++) { w = O[i]; for (j = i - 1; j >= 1 && H[O[j]] < H[w]; j--) O[j + 1] = O[j]; O[j + 1] = w }
      for (i = 1; i <= k; i++) x = x sprintf("%s %s %.1f", (i == 1 ? ":" : ","), O[i], H[O[i]] / 60)
      if (q) printf "rework\t%.1f h%s\n", T / 60, x
      if (nt) printf "waits\t%.1f h over %d %s\n", room / 3600, nt, (nt == 1 ? "task" : "tasks")
    }'
}

_account_of() {  # <key> -> its value in ACCOUNT_READ; nothing when it holds none
  local v=$'\n'"$ACCOUNT_READ"$'\n'
  case "$v" in *$'\n'"$1"$'\t'*) v="${v#*$'\n'"$1"$'\t'}"; printf '%s' "${v%%$'\n'*}" ;; esac
}
account_line() {  # <key> <value, or empty> <what it measures> <event>... -> the line; an event `<n> <name>` is its own count
  local k="$1" v="$2" w="$3" f="" e n
  shift 3
  for e in "$@"; do
    case "$e" in [0-9]*) ;; *) n="$(_account_of "n"$'\t'"$e")"; e="${n:-0} $e" ;; esac
    f="$f${f:+, }$e"
  done
  printf '%s: %s — %s · from: %s\n' "$k" "${v:-not recorded}" "$w" "$f"
}

# account_report <plan> <project root> -> the twelve lines; 2, nothing printed, when a part of the log cannot be read
account_report() {
  local plan="$1" root="$2" log s e now hours="" ended="" fixes="" tasks rounds="" late rows ACCOUNT_READ
  now="$(sitrep_now)"
  log="$(reader_log "$plan")" && s="$(sitrep_approved_at "$plan")" && e="$(past_end "$plan")" && tasks="$(past_tasks "$plan")" || return 2
  if [ -n "$s" ]; then
    hours="$(awk -v s="$s" -v e="${e:-$now}" 'BEGIN { printf "%.1f h", (e - s) / 3600 }')"; [ -n "$e" ] || hours="$hours so far"
    rounds="$(owed_stops "$plan" kinds)" || return 2
    rounds="$(printf '%s\n' "$rounds" | awk -F'\t' '{ print $1 ($3 == "" ? "" : ": " $3) "; " ($2 == "unverified" ? "minutes not recorded" : $2 " min") }')"
  fi
  if [ -n "$e" ]; then
    ended="$(past_end "$plan" delivered)" || return 2
    if [ -n "$ended" ]; then ended="1 step"; else ended="1 abandon"; fi
  fi
  # units_rows answers 1 for a plan with no table of tasks, and none of those fixes a finding; any other failure is unread.
  if rows="$(units_rows "$plan" 2>/dev/null)"; then
    fixes="$(units_growth "$plan" "$rows" 2>/dev/null)" || return 2
    fixes="$(awk -F'\t' '$4 == "review" { printf "%s ", $1 }' <<< "$fixes")"
  else [ $? -eq 1 ] || return 2; fi
  late="$(sitrep_turn_ends "$plan" "$now")"; [ "$late" != unverified ] || return 2
  ACCOUNT_READ="$(_account_events "$log" "$s" "$fixes")" && rows="$(landing_report "$plan" "$root" yes 2>/dev/null)" || return 2
  ACCOUNT_READ="$ACCOUNT_READ"$'\n'"$(ACCOUNT_WHY="$ACCOUNT_READ" _account_landings <<< "$rows")" || return 2
  fixes="$(_account_of fixes)"
  tasks="$(awk -F'\t' 'NF == 3 { n++; p += $2; r += $3 }
    END { if (n) printf "%d %s, %d min against %d planned%s", n, (n == 1 ? "task" : "tasks"), r + 0.5, p, (p ? sprintf(" (%.2f)", r / p) : "") }' <<< "$tasks")" || return 2
  account_line run.hours "$hours" "from the plan's approval to the run's end" "${s:+1 }approval" ${ended:+"$ended"}
  account_line rework.returns "$(_account_of returns)" "landings sent back, by cause" returned ready
  account_line rework.hours "$(_account_of rework)" "from each return to the task's next ready, added up task by task" returned ready published
  account_line review.to-last-fix "$(_account_of review)" "from the first review recorded to the last landing of a task that fixes a finding" \
    "proof kind=review" "${fixes:-0} published"
  account_line whole-runs "$(_account_of whole)" "runs of the whole suite, the minutes each held the machine and how many files ran at a time" follow
  account_line tests.waiting "$(_account_of waits)" "the landed tasks' waits for room to run a test, added up task by task, not hours of the clock" run dispatch
  account_line tasks.real-against-planned "$tasks" "each landed task's time at work, from its start to its first landing, against its plan" \
    dispatch "cancel of=dispatch" published
  account_line person.rounds "$rounds" "questions the person answered since the plan's approval, by kind; the minutes each stood open, added up" ask
  account_line person.decisions "$(_account_of decisions)" "numbered decisions answered since the plan's approval, by the answer" decision
  account_line wakes "$(_account_of wakes)" "turns the watcher asked for or handed over, by what was owed" wake
  account_line turn-ends.late "$late" "turn ends whose checks ran out of time" "begin what=stop" stop "hand what=turn-end-unjudged"
  account_line money.asks "$(_account_of money)" "what the tool's own questions to a model cost" opinion
}

# account [<plan>]: the plan named; else the run this session is bound to, open or closed; else the last closed one.
# A run nobody named is said by name.
poker_verb_account() {
  local root plan="" said log
  root="$(project_root_or_refuse "$PWD")" || exit 2
  poker_need past.sh past_runs "account with the same arguments"
  poker_need owed.sh owed_stops "account with the same arguments"
  if [ -n "$AC_ARG" ]; then
    plan="$(docs_path "$root" "$AC_ARG")"
  else
    said="$(session_run "$root" "$(session_id 2>/dev/null)" 2>/dev/null)" || :
    case "$said" in bound-*) plan="${said#* }" ;; *)
      said="$(past_runs "$root")" || poker_unread "the project's past runs" account
      [ "$said" != "$PAST_NONE" ] || { die "REFUSED — this session is bound to no run and the project has no closed run; name one: bash ${HOOK_DIR}/session-poker.sh account <plan>."; exit 2; }
      plan="${said##*$'\n'}"; plan="${plan%$'\t'*}" ;;
    esac
    die "the account of ${plan##*/}"
  fi
  [ -f "$plan" ] && [ ! -L "$plan" ] || { die "REFUSED — no plan file at $(clean "$plan"); needs: the caller — the plan of the run to account for."; exit 2; }
  log="$(reader_log "$plan" 2>/dev/null)" && bionic_need log.sh log_file && log_file "$log" \
    || { die "REFUSED — ${plan##*/} has no run log to account for; needs: the caller — the plan of a run that began."; exit 2; }
  said="$(cd "$(project_root "${plan%/*}")" 2>/dev/null && pwd -P)" || said="$root"
  account_report "$plan" "$said" || poker_fold_unread "account $plan"
  exit 0
}
