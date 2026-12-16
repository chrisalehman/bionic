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
poker_fold_unread() {  # <verb and arguments to run again> -> the refusal, exit 2
  die "REFUSED — the run's facts could not be read, so nothing is written from them; run again: bash ${HOOK_DIR}/session-poker.sh $1"
  exit 2
}
# run_calls <plan> <project root> <until> [<plan rows>] -> the hand-holds line over the window from the plan's approval
# to <until>, then the calls the card draws: a `call` fact per call, amendment and raise of the person's, with its
# minutes (its event's, else its row's size, else "-"), an amendment's words those its ask's close holds; then an
# `overrun`, `instruction` or `repeat` line per overrun, standing instruction and repeat of the person's, which are
# recorded, not drawn. A fact written after <until> is not read. The plan rows are owed_plan_rows's, read when not
# given; 2 when the run's facts cannot be read.
run_calls() {
  local plan="$1" root="$2" until="$3" rows since hh calls="" callp="" ruled a
  bionic_need proof.sh _proof_ask && bionic_need worktree.sh _wt_proofs_path && bionic_need owed.sh owed_plan_rows \
    && bionic_need plan-read.sh plan_row_minutes || return 2
  if [ $# -ge 4 ]; then rows="$4"; else rows="$(owed_plan_rows "$plan")" || rows=""; fi
  a="$(hand_holds_window "$plan")" || return 2
  IFS=$'\t' read -r since _ _ <<< "$a"; [ "${since:--}" != - ] || since=""
  hh="$(hand_holds_report "$(_wt_proofs_path "$root" "$plan")" "$root" "$plan" ${since:+--since "$since"} --until "$until" --calls)" \
    || return 2
  case "$hh" in *$'\n'*) calls="${hh#*$'\n'}"; hh="${hh%%$'\n'*}" ;; esac
  # Only a call to list reads the review fold.
  if [ -n "$calls" ]; then
    a="$(_proof_ask "$plan" reader_q_reviews "$plan")"; [ $? -lt 2 ] || return 2
    callp="$(printf '%s\n' "$a" | awk -F'|' -v u="$until" "$_LINE_FIELDS_AWK"'line_kv("ev") == "proof" && line_kv("question") == "structure" && line_kv("at") <= u { c = line_kv("calls") } END { print c }')"
  fi
  ruled="$(_proof_ask "$plan" _run_ruled "$plan")"; [ $? -lt 2 ] || return 2
  printf '%s\n' "$hh"
  printf '%s\n' "$ruled" | RC="$calls" RO="$(sitrep_own_rows "$plan" "$rows")" RM="$(plan_row_minutes "$plan" 2>/dev/null)" awk -F'|' -v p="$callp" -v u="$until" "$_READER_AWK$_PLAN_RAISE_AWK"'
    function call(s, j, w, y, a, m) { printf "call\t%s\t%s\t%s\t%s\t%s\t%s\n", s, j, w, y, a, m }
    function mins(x) { return (x ~ /^[0-9]+$/) ? x : "-" }
    function row_mins(r) { return (r in SZ) ? SZ[r] : "-" }
    function rows_mins(l,   n, A, i, t) { n = split(l, A, ","); for (i = 1; i <= n; i++) { if (!(A[i] in SZ)) return "-"; t += SZ[A[i]] } return t + 0 }
    function row_of(r) { return (r == "-") ? "" : r }
    BEGIN { n = split(ENVIRON["RM"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") == 2) SZ[f[1]] = f[2] }
    (t = line_kv("at")) != "" && t > u { next }
    ev() == "overrun" { r = row_of(line_kv("row")); printf "overrun\t%s\t%s\t%s\t%s\n", line_kv("budget"), line_kv("n"), line_kv("amount"), (r == "" ? "no row" : "row " r) }
    ev() == "instruct" { o = o "instruction\t" line_kv("id") "\t" line_kv("said") "\n" }
    ev() == "raise" { w = raise_of() " " line_kv("from") " to " line_kv("to"); r = row_of(line_kv("row"))
      if (line_kv("by") == "orchestrator") call("raise", (r == "" ? "no row" : r), w, line_kv("why"), "-", mins(line_kv("adds")))
      else call("person-raise", w (r == "" ? "" : ", row " r), "-", line_kv("by") " raised it: \"" line_kv("said") "\"", "-", mins(line_kv("adds"))) }
    ev() == "repeat" { j = "at " substr(line_kv("head"), 1, 8); w = "a full run again, past " substr(line_kv("from"), 1, 8)
      if (line_kv("by") == "orchestrator") call("repeat", j, w, line_kv("why"), "-", mins(line_kv("adds")))
      else o = o "repeat\t" j ": " w "\t" line_kv("by") ": " line_kv("why") "\n" }
    ev() == "born" && line_kv("reason") == "own" { OWN[line_kv("row")] = 1 }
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
      for (i = 1; i <= n; i++) if (split(L[i], f, "\t") == 2) {
        if (f[2] == "own") { if (f[1] in OWN) call("born", f[1] ", born on its own call", BT[f[1]], BC[f[1]], "-", (mins(BA[f[1]]) != "-" ? BA[f[1]] : row_mins(f[1]))) }
        else call("born", f[1] ", added to the plan after its approval", "-", "", "-", row_mins(f[1])) }
      for (i = 1; i <= nj; i++) call("born", jo[i] ", born of a finding the fix policy leaves out", "-", J[jo[i]], "-", row_mins(jo[i]))
      printf "%s", o }'
}
_run_ruled() {  # <plan> -> the facts the calls are drawn from, the asks' typed closes, then the amendments
  local log
  _reader_of "$1" overrun; reader_q_instructions "$1" undisposed
  _reader_of "$1" raise,repeat,born,ruling
  log="$(reader_log "$1")"
  reader_kinds "$log" ask 'line_kv("typed") != ""'
  reader_kinds "$log" approval 'line_kv("key") == "step3" && line_kv("via") == "amend"'
}

# run_counts <plan> <project root> [<instant> [<plan rows> <calls>]] -> the run's counts over the facts written by
# <instant>, else now, one line: `run: tasks=<n> landed=<n> planned=<n> added=<n> · full-runs=<n> · criteria=<n> met=<n>
# waived=<n> · calls=<n>` and each sort's `<sort>=<n>`, in name order. The tasks are the plan's rows as they stand,
# planned those its approved text held; a full run is a log a point or regression proof cites; a waived criterion is
# never met; the calls are run_calls's at <instant>. A caller holding owed_plan_rows's rows and run_calls's output passes
# them, so neither is read twice. 2 unread.
run_counts() {
  local plan="$1" root="$2" on="${3:-}" facts cells rows calls rc
  bionic_need proof.sh _proof_ask && bionic_need units.sh units_rows && bionic_need owed.sh owed_plan_rows || return 2
  [ -n "$on" ] || on="$(iso_now)"
  facts="$(_proof_ask "$plan" reader_facts "$plan")" || return 2
  facts="$(printf '%s\n' "$facts" | awk -F'|' -v t="$on" "$_LINE_FIELDS_AWK"'(a = line_kv("at")) == "" || a <= t')"
  cells="$(reader_facts() { printf '%s\n' "$facts"; }; reader_cells "$plan")"; rc=$?; [ "$rc" -le 1 ] || return 2
  if [ $# -ge 5 ]; then rows="$4"; calls="$5"
  else rows="$(owed_plan_rows "$plan")" || rows=""; calls="$(run_calls "$plan" "$root" "$on" "$rows")" || return 2; fi
  printf '%s\n' "$facts" | UNITS="$(units_rows "$plan" 2>/dev/null)" ROWS="$rows" CELLS="$cells" CALLS="$calls" awk -F'|' "$_LINE_FIELDS_AWK"'
    BEGIN {
      n = split(ENVIRON["UNITS"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") >= 10) { t++; row[f[1]] = 1 }
      n = split(ENVIRON["ROWS"], L, "\n"); for (i = 1; i <= n; i++) { split(L[i], f, "\t"); if (f[2] == "added") ad++; else if (f[2] == "dropped") dr++ }
      n = split(ENVIRON["CELLS"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\037") >= 3) { nc++; if (f[3] == "waiver") w++; else if (f[2] == "discharged") m++ }
      n = split(ENVIRON["CALLS"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], f, "\t") >= 2 && f[1] == "call") { k++; if (!(f[2] in s)) o[++ns] = f[2]; s[f[2]]++ }
    }
    (e = line_kv("ev")) == "published" && ((r = line_kv("row")) in row) && !(r in ld) { ld[r] = 1; nl++ }
    e == "proof" && line_kv("kind") ~ /^(regression|point)$/ && !fl[line_kv("evidence")]++ { fr++ }
    END {
      for (i = 2; i <= ns; i++) { x = o[i]; for (j = i - 1; j >= 1 && o[j] > x; j--) o[j + 1] = o[j]; o[j + 1] = x }
      printf "run: tasks=%d landed=%d planned=%d added=%d · full-runs=%d · criteria=%d met=%d waived=%d · calls=%d", t, nl, t - ad + dr, ad, fr, nc, m, w, k
      for (i = 1; i <= ns; i++) printf " %s=%d", o[i], s[o[i]]
      printf "\n" }'
}

poker_unkept() {
  bionic_need plan-read.sh budget_unkept; die "REFUSED — $(budget_unkept "$1" "$2" "nothing was written") Fix: $BUDGET_WAY_BACK"
  exit 1
}

# poker_additions_judged <files lines> <suites lines> <runs lines> <root> <held suites> <files held> -> rc 0, or
# rc 1 with POKER_BRIEF_WORDS one line per addition no contract could carry, named as typed: a Files value the reader
# reads no path from, a suite that is no `<name>.test.sh`, a suite no file under <root>/tests carries (unless the row
# holds it, or its Files name it), and a run the reader keeps nothing of.
poker_additions_judged() {
  local fl="$1" sl="$2" rl="$3" root="$4" held="$5" fh="$6" v t listed
  POKER_BRIEF_WORDS=""
  while IFS= read -r v; do
    [ -n "$v" ] || continue
    [ -n "$(brief_field "$(brief_contract "Files: $v")" files)" ] \
      || POKER_BRIEF_WORDS="${POKER_BRIEF_WORDS}  Files: $(clean "$v") — not a path"$'\n'
  done <<< "$fl"
  listed="$(poker_suites_listed "$root" "$held")"
  for t in $(printf '%s' "$sl" | tr '\n,' '  '); do
    if [ -z "$(brief_field "$(brief_contract "Suites: $t")" suites)" ]; then
      POKER_BRIEF_WORDS="${POKER_BRIEF_WORDS}  Suites: $(clean "$t") — not a <name>.test.sh suite"$'\n'
    elif [ -n "$listed" ] && case " $listed " in *" ${t##*/} "*) false ;; *) true ;; esac \
         && case ",$fh," in *"/${t##*/},"*|*",${t##*/},"*) false ;; *) true ;; esac; then
      POKER_BRIEF_WORDS="${POKER_BRIEF_WORDS}  Suites: $(clean "$t") — no file in tests/ carries it"$'\n'
    fi
  done
  while IFS= read -r v; do
    [ -n "$v" ] || continue
    [ -n "$(brief_field "$(brief_contract "Re-executes: \`$v\`")" re_executes)" ] \
      || POKER_BRIEF_WORDS="${POKER_BRIEF_WORDS}  Re-executes: $(clean "$v") — not a run"$'\n'
  done <<< "$rl"
  [ -z "$POKER_BRIEF_WORDS" ]
}

# born_floor_backing <plan> <repo> <suite> -> BFB_OF (`landing@`, `point@`, `standing@` or `run@<12-hex>`, or
# `regression`) and rc 0 when a red the machine recorded backs a floor-born marker for <suite>; rc 1 otherwise, with
# BFB_OWED and BFB_BRANCH set for the refusal. Asked in order: (a0) a red traced to its landing, BFB_ROWS its row; (a)
# the newest regression proof owes the suite; (a2) the newest point proof owes it, setting BFB_POINT and BFB_ROWS, the
# rows it follows; (b) the landing record holds an `ev=standing` event for it at a commit on the working branch, newest
# first; (c) it holds the `ev=verdict row=regression result=red` line a whole run left for it at such a commit.
born_floor_backing() {
  local plan="$1" repo="$2" suite="$3" rec bh h
  BFB_OF=""; BFB_OWED="$(_proof_last_read "$plan" regression owed)"; BFB_BRANCH="$(plan_working_branch "$plan" 2>/dev/null)"
  BFB_POINT=""; BFB_ROWS=""
  bionic_need line.sh line_held
  rec="$(proof_debt_record "$plan" "$repo" 2>/dev/null)" && line_held "$rec" 2>/dev/null && bh="$(proof_branch_head "$plan" "$repo")" || rec=""
  [ -z "$rec" ] || ! h="$(_bfb_newest "$plan" "$repo" "$bh" "$suite" verdict commit whole)" \
    || { BFB_OF="landing@${h:0:12}"; BFB_ROWS="${h#*$'\t'}"; return 0; }
  case ",$BFB_OWED," in *",$suite,"*|*",${suite##*/},"*) BFB_OF=regression; return 0 ;; esac
  h="$(proof_points "$plan" 2>/dev/null | awk -F'\t' -v s="$suite" -v b="${suite##*/}" 'index("," $4 ",", "," s ",") || index("," $4 ",", "," b ",") { r = $1; h = $2 } END { if (r != "") print r "\t" h }')"
  if [ -n "$h" ]; then
    BFB_POINT="${h%%$'\t'*}"; BFB_OF="point@$(printf '%s' "${h#*$'\t'}" | cut -c1-12)"
    BFB_ROWS="$(units_point_rows "$plan" "$BFB_POINT")"
    return 0
  fi
  [ -n "$rec" ] || return 1
  h="$(_bfb_newest "$plan" "$repo" "$bh" "$suite" standing head)" && { BFB_OF="standing@${h:0:12}"; return 0; }
  h="$(_bfb_newest "$plan" "$repo" "$bh" "$suite" verdict commit)" && { BFB_OF="run@${h:0:12}"; return 0; }
  return 1
}

# _bfb_newest <plan> <repo> <branch head> <suite> <ev> <field> [<mark>] -> `<commit>\t<row>`, the newest commit <field>
# names on an <ev> line of the run's log for <suite> that is an ancestor of the branch head, rc 0; rc 1 when none. A
# verdict counts only red: the regression's own, or one with <mark>; the newest line is the last.
_bfb_newest() {
  local h r l
  bionic_need reader.sh reader_q_log && l="$(reader_q_log "$1" --ev "$5")" || return 1
  while IFS=$'\t' read -r h r; do
    [ -n "$h" ] || continue
    h="$(git -C "$2" rev-parse --verify -q "${h}^{commit}" 2>/dev/null)" || continue
    git -C "$2" merge-base --is-ancestor "$h" "$3" 2>/dev/null || continue
    printf '%s\t%s' "$h" "$r"; return 0
  done <<BFB_EVENTS
$(printf '%s\n' "$l" | awk -F'|' -v want="$4" -v ev="$5" -v fld="$6" -v m="${7:-}" "$_LINE_FIELDS_AWK"'
    BEGIN { wb = want; sub(/.*\//, "", wb) }
    ev != "verdict" || ((m == "" ? line_kv("row") == "regression" : line_kv(m) != "") && line_kv("result") == "red") {
      s = line_kv("suite"); b = s; sub(/.*\//, "", b); if ((s == want || b == want || s == wb) && line_kv(fld) != "") h[++n] = line_kv(fld) "\t" line_kv("row") }
    END { for (i = n; i; i--) if (!d[h[i]]++) print h[i] }')
BFB_EVENTS
  return 1
}

# born_red_log <plan> <repo> -> BFB_LOG, the docs-relative path of the newest `regression-run-*.log` in the plan's
# record whose header reads a clean head on the working branch and whose last line is a non-zero `rc=`; rc 1 and
# BFB_LOG empty when none stands. Its ends are read by `_proof_floor_ends`.
born_red_log() {
  local plan="$1" repo="$2" rec dir bh f ends hdr last sha
  BFB_LOG=""
  rec="$(proof_debt_record "$plan" "$repo" 2>/dev/null)" || return 1
  dir="$(dirname "$rec")"; [ -d "$dir" ] || return 1
  bh="$(proof_branch_head "$plan" "$repo")" || return 1
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    ends="$(_proof_floor_ends "$f")"; hdr="${ends%%$'\n'*}"; last="${ends#*$'\n'}"
    case "$hdr" in *\ 0) ;; *) continue ;; esac
    case "$last" in rc=0|rc=) continue ;; rc=[0-9]*) ;; *) continue ;; esac
    sha="${hdr%% *}"
    git -C "$repo" merge-base --is-ancestor "$sha" "$bh" 2>/dev/null || continue
    BFB_LOG="record/$(basename "$dir")/${f##*/}"; return 0
  done <<BFB_LOGS
$(ls -t "$dir"/regression-run-*.log 2>/dev/null)
BFB_LOGS
  return 1
}

# poker_review_next <proof lines> <question> -> the number of the question's next free record: one past the newest
# registered reading's, the first reading being 1 and a record `<stem>-<question>-<n>.md` being n from 2, whatever its
# stem. A reading named another way counts as a first.
poker_review_next() {
  printf '%s\n' "$1" | awk -v q="$2" "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "review" && PROOF_QUESTION == q {
      b = PROOF_EVIDENCE; sub(/^.*\//, "", b); k = 1
      if (b ~ ("-" q "-([2-9]|[1-9][0-9]+)\\.md$")) { sub("\\.md$", "", b); sub(".*-", "", b); k = b + 0 }
      if (k > top) top = k }
    END { print top + 1 }'
}

# poker_review_records <plan> <repo> [<questions>] -> the records a review row's Files name, comma-joined: one
# `<record dir>/critic-<q>.md` per question the row owes, in the dealing's order, once each. The questions are the
# declared ones (<questions>, from the task cell's ` · questions:` tag), else the rigor's full deal (`facts_owed`).
# A question the plan holds a registered reading of is named for its next free record, `critic-<q>-<n>.md`
# (`poker_review_next`): a later reading is its own record, never the first's, which a later pass is not accepted
# under. Nothing and rc 1 when nothing is dealt or declared: the caller keeps a reader row's one-record rule.
poker_review_records() {
  local plan="$1" repo="$2" decl="${3:-}" qs dir q out="" lines="" n
  if [ -n "$decl" ]; then
    qs="${decl//,/ }"
  else
    bionic_need proof.sh facts_owed || return 1
    qs="$(facts_owed "$(plan_frontmatter_get "$plan" rigor)" "$(plan_frontmatter_get "$plan" scale)" 2>/dev/null \
      | awk -F'\t' '$1 == "review" && !seen[$2]++ { print $2 }')"
  fi
  [ -n "$qs" ] || return 1
  dir="$(docs_root "$repo")/record/$(proof_plan_slug "$plan")"
  case "$dir" in "$repo"/*) dir="${dir#"$repo"/}" ;; esac
  bionic_need proof.sh proof_lines || return 1
  lines="$(proof_lines "$plan" 2>/dev/null)" || lines=""
  for q in $qs; do
    n="$(poker_review_next "$lines" "$q")"
    case "$n" in 1|'') out="${out:+$out, }$dir/critic-$q.md" ;; *) out="${out:+$out, }$dir/critic-$q-$n.md" ;; esac
  done
  printf '%s\n' "$out"
}

# poker_review_reread <plan> <repo> <questions> <text> -> <text>, a comma-separated list of paths, with each record entry
# of a question that has a registered reading renamed to its next free record (`poker_review_next`), its stem and
# folder kept: a reading started on the row again is told its own record, never the failed reading's. An entry of no
# question, and a question not yet read, keep their words.
poker_review_reread() {
  local want n q spec="" lines=""
  want="$3"
  if [ -z "$want" ]; then
    bionic_need proof.sh facts_owed || { printf '%s' "$4"; return 0; }
    want="$(facts_owed "$(plan_frontmatter_get "$1" rigor)" "$(plan_frontmatter_get "$1" scale)" 2>/dev/null \
      | awk -F'\t' '$1 == "review" && !seen[$2]++ { printf "%s%s", (n++ ? "," : ""), $2 }')"
  fi
  if [ -n "$want" ] && bionic_need proof.sh proof_lines && lines="$(proof_lines "$1" 2>/dev/null)"; then
    for q in ${want//,/ }; do
      n="$(poker_review_next "$lines" "$q")"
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

# poker_questions_dealt <plan> <questions> -> rc 0 when the declared questions (comma-joined) are one reader's at the
# plan's rigor and scale, with PQD_ROLE that role, unprefixed; else rc 1 with PQD_SAID the reason, naming the deal. At
# double the auditor holds `evidence` and the critic the other two; at single the critic holds all three.
poker_questions_dealt() {
  local plan="$1" decl="$2" rigor scale lvl owed role q deal fix="" r qs first="" mixed=""
  PQD_SAID=""; PQD_ROLE=""
  bionic_need proof.sh facts_owed
  rigor="$(plan_frontmatter_get "$plan" rigor)"; scale="$(plan_frontmatter_get "$plan" scale)"
  lvl="$(rigor_level "$rigor" 2>/dev/null)" || lvl="${rigor:-none}"
  if ! declare -F facts_owed >/dev/null 2>&1 || ! owed="$(facts_owed "$rigor" "$scale" 2>/dev/null)" || [ -z "$owed" ]; then
    PQD_SAID="the plan's rigor (${rigor:-none}) and scale (${scale:-none}) deal no question, so there is none to declare"
    return 1
  fi
  # One reader a line, `<role>:<its questions>`, in the dealing's order; the piece read writes the record.
  deal="$(printf '%s\n' "$owed" | awk -F'\t' '$1 == "review" && $4 == "piece" {
    r = $3; sub(/^bionic:/, "", r)
    if (!(r in a)) ord[++k] = r
    a[r] = a[r] (a[r] == "" ? "" : ",") $2 }
    END { for (i = 1; i <= k; i++) print ord[i] ":" a[ord[i]] }')"
  for q in ${decl//,/ }; do
    role="$(printf '%s\n' "$deal" | awk -F: -v q="$q" '{ n = split($2, w, ","); for (i = 1; i <= n; i++) if (w[i] == q) { print $1; exit } }')"
    if [ -z "$role" ]; then
      PQD_SAID="$q is dealt to no role at $lvl rigor, scale ${scale:-none}"
      return 1
    fi
    [ -n "$first" ] || first="$role"
    [ "$role" = "$first" ] || mixed=1
  done
  if [ -n "$mixed" ]; then
    while IFS=: read -r r qs; do
      [ -n "$r" ] || continue
      fix="${fix:+$fix, }${qs//,/ and } the $r's"
    done <<EOF
$deal
EOF
    PQD_SAID="${decl//,/ and } are dealt to different roles at $lvl rigor ($fix), and a review row is one role's"
    return 1
  fi
  PQD_ROLE="$first"
  return 0
}

# poker_files_cell <id> <kind> <agent> <Files cell> <repo> <plan> -> PFC_OUT (the cell to write) and PFC_ART (the
# record a reader row gained, or empty); 0, or 1 / 2 with the refusal printed. The one judge of a row's Files cell:
# a reader row (verify, walk, test, review) naming no record owes <record dir>/<id>.md; each entry is read as the dispatch
# wall reads a brief's `Files:` (`brief_contract`), and one it reads no path from is refused, named. `—`, `-` and
# empty declare nothing.
poker_files_cell() {
  local id="$1" kind="$2" files="$4" repo="$5" plan="$6"
  PFC_OUT="$files"; PFC_ART=""
  if poker_reader_kind "$kind" && [ -z "$(poker_brief_record_entry "$files" artifact "$id")" ]; then
    PFC_ART="$(docs_root "$repo")/record/$(proof_plan_slug "$plan")/$id.md"
    case "$PFC_ART" in "$repo"/*) PFC_ART="${PFC_ART#"$repo"/}" ;; esac
    case "$files" in ''|'—'|'-') PFC_OUT="$PFC_ART" ;; *) PFC_OUT="$files, $PFC_ART" ;; esac
  fi
  case "$PFC_OUT" in
    ''|'—'|'-') return 0 ;;
  esac
  if ! bionic_need brief.sh brief_contract; then
    die "REFUSED — the brief library (lib/brief.sh) cannot be loaded from $BIONIC_LIB; the plan is unchanged."
    return 2
  fi
  if ! poker_additions_judged "$(printf '%s' "$PFC_OUT" | tr ',' '\n')" "" "" "$repo" "" ""; then
    die "REFUSED — a dispatch of $id with Files: $PFC_OUT would carry an entry that is no path; the plan is unchanged:"
    printf '%s' "$POKER_BRIEF_WORDS" >&2
    return 1
  fi
  return 0
}

# A brief span from newline-joined additions: `Files:` and `Suites:` take the words as they are, `Re-executes:` marks
# each run with backticks, the spelling the lift reads a run from. <runs, marked> is a stored value already so.
poker_brief_span() {  # <files lines> <suites lines> <runs, marked> <runs lines> -> brief text
  local f s r="$3" line
  # Files: is a comma-separated list: two additions joined by a space would read as one item holding white space.
  f="$(printf '%s\n' "$1" | awk 'NF { printf "%s%s", (n++ ? ", " : ""), $0 }')"
  s="$(printf '%s' "$2" | tr '\n,' '  ')"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    r="${r:+$r }\`${line}\`"
  done <<EOF
$4
EOF
  case "$f" in *[![:space:]]*) printf 'Files: %s\n' "$f" ;; esac
  case "$s" in *[![:space:]]*) printf 'Suites: %s\n' "$s" ;; esac
  [ -n "$r" ] && printf 'Re-executes: %s\n' "$r"
  return 0
}

# The marked runs of a stored `re_executes=` value, one per line: the text between each pair of backticks.
poker_marked_runs() {  # <runs, marked> -> one run per line
  printf '%s' "$1" | awk -F'`' '{ for (i = 2; i <= NF; i += 2) if ($i != "") print $i }'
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
#   Files               the row's Files cell, verbatim, then each path its Suites pin, marked `(pinned by <suite>)`
#   Suites              `poker_row_suites`'s answer: the Files cell's shell suites, else `none`
#   Re-executes         the project's `landing-command:`, backticked, for a row writing code; absent with no setting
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

# poker_brief_labels -> the shipped scaffold's label names, one per line, in its order. rc 1 when the file is not there.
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

# poker_brief_none <cell> -> 0 when a table cell says nothing: empty, or a dash.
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

# poker_row_suites <plan> <row id> <Files cell> <repo> -> PRS_SUITES.
# The one reader of a row's suites, for the brief: the Files cell's *.test.sh entries and nothing a section says; a row
# naming none gets `none` whatever it writes, so a task with no shell suite starts with no hand edit; what its landing
# says then is `line_quick_words`'s.
poker_row_suites() {
  PRS_SUITES="$(poker_brief_suites "$3")"
  [ -n "$PRS_SUITES" ] || PRS_SUITES=none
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

# poker_brief_task_record <task text> -> the first record path the text names (a token holding record/ and ending .md); nothing when none.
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

# poker_brief_grants <facts> <row> <files|suites> -> what <row>'s rulings granted of that kind, `, `-joined, each once.
poker_brief_grants() {
  printf '%s\n' "$1" | awk -F'|' -v r="$2" -v k="$3" "$_LINE_FIELDS_AWK"'
    line_kv("ev") == "ruling" && line_kv("row") == r && line_kv("recorded") != "" {
      n = split(line_kv(k), g, ","); for (i = 1; i <= n; i++) if (g[i] != "" && !seen[g[i]]++) o = o (o == "" ? "" : ", ") g[i] }
    END { if (o != "") print o }'
}
# poker_reader_kind <kind> -> 0 for a reader row's kind (verify, walk, test, review): its artifact is a record it writes.
poker_reader_kind() { case "$1" in verify|walk|test|review) return 0 ;; esac; return 1; }
# ---- END the brief rendered from its row ----

# ---- BEGIN the set of an agent its start did not place ----
# `amend <agent id>` for an id no named row carries writes a row for the budget wall alone: named by the id,
# `status=unplaced` (no live-row reader counts it), waived so no verdict judges it, its set the union of the id's
# current one and the additions, judged as every amend's are.
# poker_suites_listed: the `*.test.sh` basenames under <root>/tests, space-separated, that an added suite is held to;
# none listed judges no membership. The row's own <held> suites count as listed, so a suite renamed since its
# dispatch blocks no amend.
poker_suites_listed() {  # <root> [<held suites>] -> the names on stdout
  local f out=""
  for f in "$1"/tests/*.test.sh; do
    [ -f "$f" ] && out="${out:+$out }${f##*/}"
  done
  [ -z "$out" ] || out="$out ${2:-}"
  printf '%s' "$out"
}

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
    die "REFUSED — the brief library (lib/brief.sh) cannot be loaded from $BIONIC_LIB; nothing was written."
    return 2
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
    die "REFUSED — could not write to $ROSTER_FILE."
    return 2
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
# ---- END the set of an agent its start did not place ----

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

  # amend: a writer's Files:, Suites: and Re-executes: are its roster row's, captured at dispatch. `amend` appends a
  # successor row copied from the name's latest (`row_copy_args`), each addition merged in as a union, old members
  # first; its identity is the agent's latest identified self (`identity_args`), since the budget wall keys on the
  # id, not the name. `amended=<iso> <reason>` and `session=` record it.
  # Each addition is judged by `poker_additions_judged`, and the merged set read back through `brief_contract`. The
  # old set plus the added suites is the budget; a `suites_source=` label stays.
  # The target is a name, or an agent id: an id a named row carries amends that row; an id no row carries, of an
  # agent of this session, goes to `amend_unplaced`.
  # REFUSED: no session key (3); an unengaged session decides nothing (0); no row of the name and no agent of the id,
  # a closed row (`roster_open_names`), a change the row already carries, or anything the grammar refuses (1).
  poker_verb_amend() {
    RUN_DEFAULT="bash ${HOOK_DIR}/session-poker.sh amend $(clean "$AMEND_NAME") --files+ <path> --reason '<why>'"
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
      die "An amendment answers for ONE session's roster, so without the key there is nothing to write."
      exit 3
    fi
    if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
      say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
      exit 0
    fi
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
    # ---- BEGIN amend by agent id ----
    # A budget refusal names an agent no row carries by its id: a start the recorder could not place has no row until
    # its launch call returns. So the target is read as a name, then as an id. An id a named row carries amends that
    # row; an id no row carries, of an agent of this session (its transcript on disk), gets a `status=unplaced` row,
    # named by the id, carrying the added suites and runs, which the budget wall reads from the next call. Anything
    # else is refused; the verb never exits 0 having changed nothing.
    # Once a placed row carries the id after an unplaced one, the amend goes to the placed row, with the unplaced
    # row's set as additions, and no second unplaced row is written.
    if [ -z "$AM_ROW" ] || [ "$(line_field "$AM_ROW" status)" = unplaced ]; then
      AM_IDROW="$(roster_row_for_id "$ROSTER_FILE" "$AMEND_NAME")" || AM_IDROW=""
      AM_IDNAME="$(line_field "$AM_IDROW" name)"
      if [ -n "$AM_IDNAME" ] && [ "$(line_field "$AM_IDROW" status)" != unplaced ] \
         && { [ -z "$AM_ROW" ] || [ "$AM_IDNAME" != "$AMEND_NAME" ]; }; then
        if [ -n "$AM_ROW" ]; then
          AM_UP_SA="$(line_field "$AM_ROW" suites_allowed)"
          [ "$AM_UP_SA" = none ] || AMEND_SUITES="${AMEND_SUITES}${AM_UP_SA}"$'\n'
          if row_has_key "$AM_ROW" re_executes; then
            AMEND_RUNS="${AMEND_RUNS}$(poker_marked_runs "$(clean "$(line_field "$AM_ROW" re_executes)" re_executes)")"$'\n'
          fi
        fi
        AMEND_NAME="$AM_IDNAME"
        AM_ROW="$(grep '^roster-state/' "$ROSTER_FILE" 2>/dev/null \
          | grep -F "|name=${AMEND_NAME}|" | tail -1)"
      else
        amend_unplaced "$AMEND_NAME" "$AM_IDROW"
        exit $?
      fi
    fi
    # ---- END amend by agent id ----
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
      die "REFUSED — the brief library (lib/brief.sh) cannot be loaded from $BIONIC_LIB; nothing was written."
      exit 2
    fi

    AM_OLD_FILES="$(line_field "$AM_ROW" files)"
    AM_OLD_SA="$(line_field "$AM_ROW" suites_allowed)"
    AM_OLD_SRC="$(line_field "$AM_ROW" suites_source)"
    AM_OLD_RUNS=""
    row_has_key "$AM_ROW" re_executes && AM_OLD_RUNS="$(clean "$(line_field "$AM_ROW" re_executes)" re_executes)"

    # Each `--files+` value is judged alone, as the wall reads one line, so a ` #` note in one hides no later one.
    if ! poker_additions_judged "$AMEND_FILES" "$AMEND_SUITES" "$AMEND_RUNS" "$REPO_REAL" "$AM_OLD_SA" \
         "$(poker_union , "$AM_OLD_FILES" "$(printf '%s' "$AMEND_FILES" | tr '\n' ',')")"; then
      die "REFUSED — no contract could carry $AMEND_NAME's additions; nothing was written:"
      printf '%s' "$POKER_BRIEF_WORDS" >&2
      exit 1
    fi
    AM_ADD="$(brief_contract "$(poker_brief_span "" "" "" "$AMEND_RUNS")")"
    AM_ADD_FILES=""
    while IFS= read -r AM_F; do
      [ -n "$AM_F" ] || continue
      AM_ADD_FILES="$(poker_union , "$AM_ADD_FILES" "$(brief_field "$(brief_contract "Files: $AM_F")" files)")"
    done <<< "$AMEND_FILES"
    AM_NEW_FILES="$(poker_union , "$AM_OLD_FILES" "$AM_ADD_FILES")"

    # The budget is the old set plus the added suites, whatever the label; `none` yields to the first suite added.
    AM_DECL="$(poker_union ' ' "$AM_OLD_SA" "$(printf '%s' "$AMEND_SUITES" | tr '\n,' '  ')")"
    # `--suites=<a,b>` narrows the budget to exactly those members the row holds; any other name is a widening, which
    # `--suites+` does.
    if [ -n "${AMEND_NARROW:-}" ]; then
      AM_NARROW="$(printf '%s' "${AMEND_NARROW:-}" | tr '\n,' '  ')"
      for AM_N in $AM_NARROW; do
        case " $AM_OLD_SA " in
          *" $AM_N "*|*" ${AM_N##*/} "*) : ;;
          *) die_run "REFUSED — $AMEND_NAME's row does not hold the suite $(clean "$AM_N"), so naming it would widen the set, and --suites= only narrows; add it with --suites+. Nothing was written." "bash ${HOOK_DIR}/session-poker.sh amend $AMEND_NAME --suites+ $(clean "$AM_N") --reason '<why>'"
             exit 1 ;;
        esac
      done
      AM_DECL="$(poker_union ' ' "$(printf '%s' "$AM_NARROW" | tr ' ' '\n' | sed 's#.*/##' | tr '\n' ' ')")"
    fi
    case " $AM_DECL " in
      *" none "*) [ "$AM_DECL" = none ] \
                    || AM_DECL="$(printf '%s' "$AM_DECL" | tr ' ' '\n' | awk '$0 != "none" && $0 != ""' | tr '\n' ' ')"
                  AM_DECL="${AM_DECL% }" ;;
    esac

    AM_SA=""; AM_SRC=""
    if [ -n "$AM_DECL" ]; then
      AM_SA="$(brief_field "$(brief_contract "Suites: $AM_DECL")" suites)"
      [ -z "$AM_SA" ] || AM_SRC=declared
    fi

    [ -n "$AM_SA" ] || AM_SA="$AM_OLD_SA"
    AM_SRC="${AM_OLD_SRC:-$AM_SRC}"
    AM_NEW_RUNS="$AM_OLD_RUNS"; AM_ADD_RUNS=""
    AM_OLD_RUN_SET="$(poker_marked_runs "$AM_OLD_RUNS")"
    while IFS= read -r AM_R; do
      [ -n "$AM_R" ] || continue
      grep -qxF -- "$AM_R" <<< "$AM_OLD_RUN_SET" && continue
      AM_NEW_RUNS="${AM_NEW_RUNS:+$AM_NEW_RUNS }\`${AM_R}\`"
      AM_ADD_RUNS="${AM_ADD_RUNS:+$AM_ADD_RUNS,}${AM_R}"
    done <<EOF
$(poker_marked_runs "$(brief_field "$AM_ADD" re_executes)")
EOF

    if [ "$AM_NEW_FILES" = "$AM_OLD_FILES" ] && [ "$AM_SA" = "$AM_OLD_SA" ] \
       && [ "$AM_NEW_RUNS" = "$AM_OLD_RUNS" ]; then
      die "REFUSED — this amend changes nothing: every addition is already on $AMEND_NAME's row, or is not a path, suite or run a brief's contract records. Nothing was written."
      exit 1
    fi

    row_copy_args "$AM_ROW" "$SESSION_ID"
    identity_args "$ROSTER_FILE" "$AMEND_NAME" "$AM_ROW"
    AM_ARGS=("${ROW_COPY_ARGS[@]}")
    AM_ARGS+=(${POKER_ID_ARGS[@]+"${POKER_ID_ARGS[@]}"})
    { [ -n "$AM_NEW_FILES" ] || row_has_key "$AM_ROW" files; } && AM_ARGS+=("files=$AM_NEW_FILES")
    if [ -n "$AM_SA" ] || row_has_key "$AM_ROW" suites_allowed; then
      AM_ARGS+=("suites_allowed=$AM_SA")
      [ -n "$AM_SRC" ] && AM_ARGS+=("suites_source=$AM_SRC")
    fi
    { [ -n "$AM_NEW_RUNS" ] || row_has_key "$AM_ROW" re_executes; } && AM_ARGS+=("re_executes=$AM_NEW_RUNS")
    AM_ARGS+=("amended=$(iso_now) ${AMEND_BY:+widened-by: $AMEND_BY }$(clean "$AMEND_REASON")")
    AM_NEW_ROW="$(roster_row "${AM_ARGS[@]}")" || AM_NEW_ROW=""
    if [ -z "$AM_NEW_ROW" ]; then
      die "REFUSED — could not build the amended row for $AMEND_NAME."
      exit 2
    fi
    # One hand line per amend, naming what it changed; a ruling's grant has its own.
    AM_EV=("name=$AMEND_NAME" "row=$(line_field "$AM_ROW" row)")
    AM_A="$(poker_added , "$AM_OLD_FILES" "$AM_NEW_FILES")"; [ -z "$AM_A" ] || AM_EV+=("files=+$AM_A")
    AM_A="$(poker_added ' ' "$AM_OLD_SA" "$AM_SA")"; [ -z "$AM_A" ] || AM_EV+=("suites=+$AM_A")
    [ -z "$AM_ADD_RUNS" ] || AM_EV+=("runs=+$AM_ADD_RUNS")
    printf '%s\n' "$AM_NEW_ROW" >> "$ROSTER_FILE" 2>/dev/null || {
      die "REFUSED — could not write to $ROSTER_FILE."
      exit 2
    }
    [ -n "${AMEND_RULED:-}" ] || poker_hand amend "$AMEND_REASON" "${AM_EV[@]}" 2>/dev/null || :
    # The success line asks `roster_row_for_id`, the budget wall's own pick, whether the row just written is the one
    # the wall reads for this id. No id yet: no wall keys on the agent before it is identified, and the recorder's
    # `identified` row inherits this successor, so the line says when, not now; an agent already running unplaced is
    # not that row's until then.
    if [ -z "$POKER_ID" ]; then
      say "amended — the walls read this row once $AMEND_NAME is identified, at its start or its launch call's return; an agent already running unplaced is amended by the agent id its refusal prints"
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
      die "amend written, but the budget wall reads $(line_field "$AM_PICK" status) row for $POKER_ID — $AM_WHY"
      exit 1
    fi
    # The stop wall and observe read an id's row from `confirmed|identified` rows only (`_sg_roster_walk`), so a
    # successor of a `duplicate-start` row is the budget wall's alone, and the line names only the walls that read it.
    case "$(line_field "$AM_NEW_ROW" status)" in
      confirmed|identified) AM_WALLS="the stop and budget walls read" ;;
      *)                    AM_WALLS="the budget wall reads" ;;
    esac
    say "amended — $AMEND_NAME: files=${AM_NEW_FILES:-(none)} suites=${AM_SA:-(none)}${AM_NEW_RUNS:+ runs=$AM_NEW_RUNS}; $AM_WALLS this row from now on."
    exit 0
  }

  # A Tasks cell the Step-3 card would refuse is refused here, before anything is written, by the card's own
  # `card.sh task-cell`; every refused cell of the call is named in one refusal.
  pv_task_cells_or_refuse() {  # <id> <cell> [<id> <cell>]... -> returns when the card would draw every cell, else exits 1
    local card out
    card="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/card.sh"
    if [ ! -f "$card" ]; then
      die "REFUSED — the Step-3 card's check ($card) cannot be found to judge the Tasks cell; the plan is unchanged."
      exit 1
    fi
    out="$("${BASH:-bash}" "$card" task-cell "$@" 2>&1 >/dev/null)" && return 0
    while IFS= read -r PV_TC_LINE; do
      [ -n "$PV_TC_LINE" ] && die "$PV_TC_LINE"
    done <<EOF
$out
EOF
    die "The Tasks cell opens on its title, then one plain sentence saying what the row makes true; the plan is unchanged."
    exit 1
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

  # task-add <id> --drop: one drop event on the person's latest message, the plan unwritten, the row's budget asks closed.
  # Only a pending row past Step-3 approval: a landed row is done, a row in flight has a writer to stand down first,
  # and before approval a row is removed by an edit.
  poker_verb_task_drop() {
    local st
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
    st="$(printf '%s\n' "$st" | awk -F'\t' -v r="$TA_ID" '$1 == r { print $10; exit }')"
    case "$st" in
      pending|dropped) ;;
      landed) die "REFUSED — $TA_ID has landed: its work is done, not dropped. Nothing is dropped; work owed again is a new row, written by an edit and born by task-add <id>. The edit is made $PLAN_EDIT_HOW."; exit 1 ;;
      *) die "REFUSED — $TA_ID is ${st:-unread}: a writer holds it. Stand it down first (its dispatch's cancel returns it to pending), then task-add $TA_ID --drop again. Nothing is dropped."; exit 1 ;;
    esac
    poker_latest "$TA_PLAN" || exit 1
    units_drop_event "$TA_PLAN" "$TA_ID" "$PK_SAID" "" "${PK_FIELDS[@]:1}" \
      || { die "task-add — the drop of $TA_ID could not be appended to the run's log; it reads $st until it is. Run task-add $TA_ID --drop again."; exit 1; }
    worktree_budget_close "$PV_REPO" "$TA_PLAN" "$TA_ID" dropped
    say "task-add — $TA_ID is dropped: its drop is in the run's log with the person's latest message, and $TA_PLAN is unchanged."
    say "task-add — owed: mark the task-list entry of $TA_ID deleted."
    exit 0
  }

  # task-add records the birth of a row an edit of the plan added; the verb writes no plan. It reads the row back,
  # judges it as a mid-run row, appends its born event and closes the asks its findings held. A row the plan lacks is
  # refused; a row short of a cell the verb would have written (a reader row's record, a review row's records and
  # artifact, the born and questions tags, deps in a table with no reads column) is refused with the lines it would
  # accept. A refused row stands unborn, the person's to remove.
  poker_verb_task_add() {
    [ -z "${TA_DROP:-}" ] || poker_verb_task_drop
    plan_verb_open task-add
    TA_PLAN="$PV_PLAN"; REPO_REAL="$PV_REPO"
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
        die "REFUSED — the task cell of $TA_ID says $TA_TAG, and task-add names no --born: name what it was born of (--born <record>#<n>, 'review S<n> <on|off>', own or regression:<name>), or take the tag out of the cell. Nothing is born."
        exit 1 ;;
    esac
    # A row born of anything but a regression (its suite is its cause), or added after approval, states its cause:
    # line first. start holds to it a row the approved text lacks.
    TA_OF=""
    if [ -n "$TA_BORN_IDS" ]; then TA_OF="born of $TA_BORN_IDS"
    elif [ "$TA_BORN" = own ]; then TA_OF="born of the orchestrator's own call"
    elif [ -n "$TA_BORN" ]; then TA_OF="born of $TA_BORN"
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
    # A fix, born of a finding, a rating or the orchestrator's own call, says which shared functions its change alters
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
        case " evidence adversarial structure " in *" $TA_QW "*) : ;; *) TA_QSEEN=bad; break ;; esac
        case " $TA_QSEEN " in *" $TA_QW "*) TA_QSEEN=bad; break ;; esac
        TA_QSEEN="$TA_QSEEN $TA_QW"
      done
      case "$TA_QUESTIONS" in *[!a-z,]*|,*|*,|*,,*) TA_QSEEN=bad ;; esac
      if [ "$TA_QSEEN" = bad ]; then
        die "REFUSED — the task cell of $TA_ID declares questions: $TA_QUESTIONS, which is no list of questions: write evidence, adversarial or structure, each once, comma-separated with no space. Nothing is born."
        exit 1
      fi
      TA_QUESTIONS=""
      for TA_QW in evidence adversarial structure; do
        case " $TA_QSEEN " in *" $TA_QW "*) TA_QUESTIONS="${TA_QUESTIONS:+$TA_QUESTIONS,}$TA_QW" ;; esac
      done
    fi

    # A reader row (verify, test, review) whose Files name no record owes <record dir>/<id>.md, so a row reading it
    # waits on this one.
    # The Files cell is read as the dispatch wall will read the brief's `Files:` line, so a template slot or a bare word
    # is refused now, in the grammar's words. `—` declares nothing.
    # A review row's Files are its questions' records, one each: a cell naming none owes the rendered list
    # (`poker_review_records`), one naming fewer is refused with it. The first record named is the one deliver takes.
    TA_REV_ART=""
    # Declared questions (`--questions`) are judged before the records render, so a row no single reader could answer is
    # refused in the deal's words with the plan unchanged.
    if [ -n "$TA_QUESTIONS" ] && ! poker_questions_dealt "$TA_PLAN" "$TA_QUESTIONS"; then
      die "REFUSED — $TA_ID declares questions: $TA_QUESTIONS, which is not dealt: $PQD_SAID. Edit its task cell to the questions one role holds, then task-add $TA_ID again. The edit is made $PLAN_EDIT_HOW. Nothing is born."
      exit 1
    fi
    if [ "$TA_KIND" = review ] && TA_REVIEW="$(poker_review_records "$TA_PLAN" "$REPO_REAL" "$TA_QUESTIONS")"; then
      TA_HAVE="$(printf '%s\n' "$TA_FILES" | tr ',' '\n' | awk '
        { gsub(/`/, ""); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "") }
        index($0, "record/") && /\.md$/ { n = split($0, p, "/"); b = p[n]; if (b !~ /\.progress\.md$/ && b != "assumptions.md" && !seen[$0]++) print $0 }')"
      if [ -z "$TA_HAVE" ]; then
        case "$TA_FILES" in ''|'—'|'-') TA_FILES="$TA_REVIEW" ;; *) TA_FILES="$TA_FILES, $TA_REVIEW" ;; esac
        TA_REV_ART="${TA_REVIEW%%,*}"
      else
        TA_QOWES="the plan's rigor deals"
        [ -z "$TA_QUESTIONS" ] || TA_QOWES="it declares (${TA_QUESTIONS//,/, })"
        TA_NHAVE="$(printf '%s\n' "$TA_HAVE" | awk 'NF' | wc -l | tr -d ' ')"
        TA_NWANT="$(printf '%s' "$TA_REVIEW" | tr ',' '\n' | awk 'NF' | wc -l | tr -d ' ')"
        if [ "$TA_NHAVE" -lt "$TA_NWANT" ]; then
          die "REFUSED — $TA_ID is a review row, whose Files name one record per question $TA_QOWES:$TA_NWANT, and its Files name $TA_NHAVE; its Files are: $TA_REVIEW (write that list in its Files cell, or name a record of your own for each question). Nothing is born."
          exit 1
        fi
        TA_REV_ART="$(printf '%s\n' "$TA_HAVE" | sed -n 1p)"
      fi
    fi
    poker_files_cell "$TA_ID" "$TA_KIND" "$TA_AGENT" "$TA_FILES" "$REPO_REAL" "$TA_PLAN" || exit $?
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

    # A review-born row, whatever the policy says, passes three guards or is refused with the plan unchanged: (1) its
    # rating is inside `fix-policy:` (`fix_policy_covers`; S1,S2-on when absent); (2) a counted row is under `fix-cap:`
    # (`units_fix_cap`), counted off the born: markers (`units_born_counted`): a row within the policy answering this
    # plan's own findings is exempt, a promoted or carried one counts; (3) no Files path outside the record or
    # REGISTRY_FILES already carries three review-born rows. In-diff and never-re-read are not this verb's.
    # Each finding the row answers is read from a registered reading's record (`finding_read`); the rating is the
    # gravest, lowest S then on before off. A finding the person moved to fix (FR_P) passes the policy guard by that
    # move; the marker keeps the reader's rating.
    TA_BORN_MARK=""; TA_OFF=""; TA_OFF_RATING=""; TA_CLASS=""; TA_COUNT_SAID=""; TA_FOURTHS=""; TA_CALL_ID=""; TA_DIAG=""
    TA_POL="$(units_fix_policy "$TA_PLAN")" || TA_POL=""
    # A finding the person moved to defer (`proof_move_line`, newest) is born no row, whatever its rating, refused
    # naming the move before the policy is asked.
    if [ -n "$TA_BORN_IDS" ]; then
      TA_BEST=""
      for TA_BID in $(printf '%s' "$TA_BORN_IDS" | tr ',' ' '); do
        if ! finding_read "$TA_PLAN" "$REPO_REAL" "$TA_BID"; then
          die "task-add refused — $FR_WHY; nothing is born."
          exit 1
        fi
        TA_MV="$(_proof_moved_to "$TA_PLAN" "$TA_BID")" \
          || { die "task-add refused — the run's facts could not be read, so the moves of $(clean "$TA_BID") are not known; nothing is born. Run again: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID with the same operands"; exit 2; }
        if [ "$TA_MV" = defer ]; then
          die "task-add refused — $(clean "$TA_BID") was moved to defer, and its newest move stands: $(clean "$(proof_move_line "$TA_PLAN" "$TA_BID")"); $TA_ID stands in the plan unborn, the person's to remove. To fix it after all: finding-move $(clean "$TA_BID") fix '<why>', then task-add again."
          exit 1
        fi
        units_loop_stop "$TA_PLAN" "${TA_BID%#*}"; TA_LS=$?
        if [ "$TA_LS" = 0 ]; then
          poker_loop_ask "$TA_PLAN" "$REPO_REAL" task-add
          die "task-add refused — $POKER_LOOP_SAID No fix of a $UNITS_DIAG_Q finding is born before the reply, so nothing is born. On another pass: diagnose $UNITS_DIAG_Q, then task-add $TA_ID again; on waive: bash ${HOOK_DIR}/session-poker.sh waive $UNITS_DIAG_Q"
          exit 1
        fi
        units_diagnosis "$TA_PLAN" "${TA_BID%#*}"; TA_LS="$?:$TA_LS"
        case "${TA_LS%:[01]}" in
          0) case ",$TA_DIAG," in *",${UNITS_DIAG%%$'\t'*},"*) ;; *) [ -z "$UNITS_DIAG" ] || TA_DIAG="${TA_DIAG:+$TA_DIAG,}${UNITS_DIAG%%$'\t'*}" ;; esac ;;
          1) die "task-add refused — $(clean "$UNITS_DIAG_REC") is a failed confirming read of $UNITS_DIAG_Q, after $(clean "$UNITS_DIAG_BEFORE") failed, and no diagnosis of $UNITS_DIAG_Q is recorded since its proof at $UNITS_DIAG_AT; nothing is born. Record the diagnosis, then task-add $TA_ID again: bash ${HOOK_DIR}/session-poker.sh diagnose $UNITS_DIAG_Q '<what the next fix changes>' --cause '<the cause behind the failures>' --belongs '<where it belongs>' --missed '<why the last attempt missed it>' --adds <minutes>"
             exit 1 ;;
          *) die "task-add refused — the run's facts could not be read, so whether $(clean "$TA_BID") owes a diagnosis is not known; nothing is born. Run again: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID with the same operands"
             exit 2 ;;
        esac
        TA_RANK="${FR_S#S}$( [ "$FR_R" = on ] && printf 0 || printf 1 )"
        if [ -z "$TA_BEST" ] || [ "$TA_RANK" -lt "$TA_BEST" ]; then TA_BEST="$TA_RANK"; TA_BORN="review $FR_S $FR_R"; fi
        if [ -z "$TA_OFF" ] && [ "$FR_P" != fix ] && ! fix_policy_covers "$TA_POL" "$FR_S" "$FR_R"; then
          TA_OFF="$TA_BID"; TA_OFF_RATING="review $FR_S $FR_R"
        fi
      done
      TA_BORN_MARK=" of=$TA_BORN_IDS"
      if [ -n "$TA_OFF" ] && [ -z "${TA_JUDGED:-}" ]; then
        die "task-add refused — born: $TA_OFF_RATING is outside fix-policy: $TA_POL; $TA_ID stands in the plan unborn, the person's to remove; the finding goes to the review findings disposition (AC-10.3). To fix $(clean "$TA_OFF") anyway: finding-move $(clean "$TA_OFF") fix '<why>' on the person's answer, then task-add again; or task-add $TA_ID --born $(clean "$TA_OFF") --judged '<why>' (yours, counted against fix-cap:)."
        exit 1
      fi
      # A gravest rating outside the policy got here by a move to fix or by the orchestrator's judgment: a move marks
      # the row promoted, a judgment does not; either counts against fix-cap whatever the policy later becomes.
      TA_RATING="${TA_BORN#review }"
      fix_policy_covers "$TA_POL" "${TA_RATING% *}" "${TA_RATING#* }" || [ -n "${TA_JUDGED:-}" ] || TA_BORN_MARK="$TA_BORN_MARK promoted"
    elif [ -n "$TA_BORN" ] && [ "$TA_BORN" != own ]; then
      # A typed rating names no question: while one owes a diagnosis, the fix names its finding.
      for TA_Q in evidence adversarial structure; do
        units_loop_stop "$TA_PLAN" "$TA_Q" || [ $? = 1 ] || poker_fold_unread "task-add $TA_ID --born '$TA_BORN'"
        [ -z "$UNITS_DIAG_Q" ] || [ -n "$UNITS_DIAG" ] || { die "task-add refused — $TA_BORN names no finding, while $TA_Q ${UNITS_LOOP_FULL:+is past its cap and }owes a diagnosis: task-add $TA_ID --born <record>#<n>. Nothing is born."; exit 1; }
      done
    fi
    TA_CELL_TASK="$TA_TASK"; TA_BY=""; [ -z "${TA_JUDGED:-}" ] || TA_BY=orchestrator
    if [ -n "$TA_BORN" ]; then
      TA_RATING="${TA_BORN#review }"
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
        if [ -n "$TA_OUT" ]; then
          die "task-add refused — born: own names files outside the plan's: $TA_OUT, $TA_THEIRS; needs: the person — their ruling."
          exit 1
        fi
      elif [ -z "$TA_BORN_IDS" ] && ! fix_policy_covers "$TA_POL" "${TA_RATING% *}" "${TA_RATING#* }"; then
        die "task-add refused — born: $TA_BORN is outside fix-policy: $TA_POL; $TA_ID stands in the plan unborn, the person's to remove; a typed rating carries no finding to judge: to fix one anyway: task-add $TA_ID --born <record>#<n> --judged '<why>' (yours, counted against fix-cap:)."
        exit 1
      fi
      if ! bionic_need line.sh _line_growth || ! TA_COUNTED="$(units_born_counted "$TA_PLAN")"; then
        die "task-add refused — the rows of $TA_PLAN cannot be counted against fix-cap: (lib/run.sh, which reads fix-policy:, or lib/line.sh, which names the count, is not loaded); nothing is born. Run /bionic:doctor to see which library answered."
        exit 1
      fi
      TA_NCOUNT="$(printf '%s\n' "$TA_COUNTED" | awk -F'\t' '$3 == "counted" { n++ } END { print n + 0 }')"
      TA_NEXEMPT="$(printf '%s\n' "$TA_COUNTED" | awk -F'\t' '$3 == "exempt" { n++ } END { print n + 0 }')"
      TA_CLASS="$(units_born_class "$TA_PLAN" "$TA_POL" "$TA_RATING" "${TA_BORN_MARK# }" "$TA_ID")"
      TA_COUNT_SAID="exempt under fix-policy: $TA_POL"; TA_RAISED=""; [ "$TA_BORN" != own ] || TA_COUNT_SAID="a document fix, not counted under fix-cap"
      if [ "$TA_CLASS" = counted ]; then
        TA_CAP="$(units_fix_cap "$TA_PLAN")" || case $? in 2) poker_unkept "$TA_PLAN" "no fix-cap: is read and $TA_ID stands in the plan unborn" ;; *)
          die "task-add refused — born: $TA_BORN has no cap to count against: fix-cap: '$(plan_frontmatter_get "$TA_PLAN" fix-cap)' is no count, or the plan names no rigor: to default it from; $TA_ID stands in the plan unborn, the person's to remove."
          exit 1 ;; esac
        if [ "$TA_NCOUNT" -ge "$TA_CAP" ]; then
          if [ "$(plan_frontmatter_get "$TA_PLAN" fix-cap-raiser)" != person ]; then
            TA_RAISED="$TA_NCOUNT"; TA_CAP=$((TA_NCOUNT + 1))
            [ -n "${TA_WHY:-}" ] || {
              die "task-add refused — $TA_NCOUNT of cap $TA_NCOUNT rows are counted, and a raise of fix-cap says why: task-add $TA_ID --born '${TA_BORN:-$TA_BORN_IDS}' --why '<why this fix is owed past the cap>'; $TA_ID stands in the plan unborn until then. Nothing was written."
              exit 1
            }
          else
            [ "$TA_BORN" != own ] || { die "task-add refused — born: own is past fix-cap: $TA_NCOUNT of cap $TA_CAP rows are counted, $TA_THEIRS; or the person raises the cap: set fix-cap=$((TA_NCOUNT + 1)) at the card."; exit 1; }
            die "task-add refused — $LINE_CAP_COUNTS: $TA_NCOUNT of cap $TA_CAP are counted ($TA_NEXEMPT exempt under fix-policy: $TA_POL); $TA_ID stands in the plan unborn, the person's to remove; this finding goes to the review findings disposition, or the person raises the cap: set fix-cap=$((TA_NCOUNT + 1)) at the card."
            exit 1
          fi
        fi
        TA_COUNT_SAID="counted $((TA_NCOUNT + 1)) of $TA_CAP${TA_RAISED:+ (cap raised from $TA_RAISED)}"
      fi
      TA_BORN_ROWS="$(units_born "$TA_PLAN")"; TA_RULED_AT=""; TA_RULED_MSG=""; TA_LANDS=""; TA_LANDS_READ=""
      # A fourth fix on one file goes ahead on the orchestrator's call (--call, recorded with the row below), or on the
      # person's reply to the ask `fourth-fix:<row>` its refusal opened.
      ta_ruled() {
        local rc
        bionic_need said.sh said_answer || { die "task-add refused — $1; lib/said.sh cannot be loaded, so no ruling is read; nothing is born. run again: task-add $TA_ID --born … --ruled"; return 1; }
        said_answer "fourth-fix:$TA_ID" "$TA_PLAN" "$REPO_REAL"; rc=$?
        case "$rc" in
          0) ;;
          1) die "task-add refused — $1; no answer to fourth-fix:$TA_ID yet: no message the person typed after its ask is one of its answers. Nothing is born; run again once they reply: task-add $TA_ID --born … --ruled"; return 1 ;;
          2) die "task-add refused — $1; the conversation's record could not be read, so no ruling is known; nothing is born. run again: task-add $TA_ID --born … --ruled"; return 1 ;;
          *) die "task-add refused — $1; no ask of $TA_ID's fourth fix is open, so the person was not asked: ask first, by task-add $TA_ID --born … without --ruled, which opens it."; return 1 ;;
        esac
        TA_BY="$(git -C "$REPO_REAL" config user.name 2>/dev/null)"
        case "$TA_BY" in ''|*'|'*) die "REFUSED — the project has no usable git user name (git config user.name) to record as the one who ruled; nothing is born. Fix: set it, then run task-add $TA_ID again."; return 1 ;; esac
        TA_RULED_AT=yes; TA_RULED="$SAID_WORDS"; TA_RULED_MSG="$SAID_REPLY"
      }
      while IFS= read -r TA_PATH; do
        [ -n "$TA_PATH" ] || continue
        case "$TA_PATH" in .bionic/*|record/*) continue ;; esac
        case " $REGISTRY_FILES " in *" $TA_PATH "*) continue ;; esac
        TA_FIXERS="$(printf '%s\n' "$TA_BORN_ROWS" | while IFS=$'\t' read -r TA_BID _ TA_BFILES; do
            [ -n "$TA_BID" ] || continue
            _units_files_tokens "$TA_BFILES" | grep -Fx -- "$TA_PATH" >/dev/null && printf '%s\n' "$TA_BID"
          done)"
        # An earlier row whose landed change to the file was comments alone, as the landing's lexer reads that change,
        # fixed nothing in it; a change the lexer cannot read counts.
        if [ "$(printf '%s' "$TA_FIXERS" | awk 'NF { n++ } END { print n + 0 }')" -ge 3 ]; then
          [ -n "$TA_LANDS_READ" ] || { TA_LANDS_READ=1; { bionic_need line.sh line_row_landings && TA_LANDS="$(line_row_landings "$TA_PLAN")"; } || TA_LANDS=""; }
          TA_FIXERS="$(printf '%s\n' "$TA_FIXERS" | while IFS= read -r TA_BID; do
              [ -n "$TA_BID" ] || continue
              TA_LAND="$(printf '%s\n' "$TA_LANDS" | awk -F'\t' -v r="$TA_BID" '$1 == r { print $2 " " $3 }')"
              if [ -n "$TA_LAND" ]; then
                TA_LB="${TA_LAND%% *}"; TA_LC="${TA_LAND#* }"; [ "$TA_LB" != - ] || TA_LB="$TA_LC^1"
                line_comments_only "$REPO_REAL" "$TA_LB" "$TA_LC" "$TA_PATH" && continue
              fi
              printf '%s\n' "$TA_BID"
            done)"
        fi
        if [ "$(printf '%s' "$TA_FIXERS" | awk 'NF { n++ } END { print n + 0 }')" -ge 3 ]; then
          TA_FOURTH="a fourth fix on $TA_PATH: $(printf '%s' "$TA_FIXERS" | paste -sd, - | sed 's/,/, /g') already fix it"
          if [ -n "$TA_RULED" ]; then
            [ -n "$TA_RULED_AT" ] || ta_ruled "$TA_FOURTH" || exit 1
          elif [ -z "${TA_CALL:-}" ]; then
            OWED_PROMPT=""; bionic_need owed.sh owed_open && bionic_need said.sh said_approval_answers && OWED_ROOT="$REPO_REAL" OWED_PLAN="$TA_PLAN" owed_open --answers "$(said_approval_answers fourth-fix)" --proposes \
              "fourth-fix:$TA_ID" "fourth fix: $TA_ID" "$TA_FOURTH: may $TA_ID fix it too?" >/dev/null 2>&1 || OWED_PROMPT=""
            die "task-add refused — $TA_FOURTH; $TA_ID stands in the plan unborn, the person's to remove; register it on your call, once the second opinion is asked: task-add $TA_ID --born … --call '<what changed in the approach>' --cause '<why>' --belongs '<where>'; or on the person's ruling${OWED_PROMPT:+, asked now: $OWED_PROMPT}: task-add $TA_ID --born … --ruled, once they reply"
            exit 1
          fi
          TA_FOURTHS="${TA_FOURTHS}${TA_FOURTH#a fourth fix on }"$'\n'
        fi
      done <<EOF
$(_units_files_tokens "$TA_FILES")
EOF
      if [ -n "${TA_CALL:-}" ] && [ -z "$TA_FOURTHS" ]; then
        die "task-add refused — --call registers a fourth fix on one file, and $TA_ID is no fourth fix on any file; task-add $TA_ID again without --call, --cause, --belongs and --kept."
        exit 1
      fi
      TA_CELL_TASK="$TA_CELL_TASK · born: ${TA_BORN%% *}"
    fi
    # A floor-born marker is admitted only with a recorded red behind it (`born_floor_backing`), and names it:
    # ` of=regression`, ` of=point@<12-hex>`, ` of=standing@<12-hex>` or ` of=run@<12-hex>`; a point's red also names
    # the point and the rows it follows.
    TA_BORN_OF=""
    if [ -n "$TA_BORN_SUITE" ]; then
      if ! born_floor_backing "$TA_PLAN" "$REPO_REAL" "$TA_BORN_SUITE"; then
        if born_red_log "$TA_PLAN" "$REPO_REAL"; then
          die "task-add refused — born: regression $TA_BORN_SUITE names no red the machine recorded; proof-add the red run's log first: bash ${HOOK_DIR}/session-poker.sh proof-add regression $BFB_LOG; $TA_ID stands in the plan unborn, the person's to remove."
        else
          die "task-add refused — born: regression $TA_BORN_SUITE names no red the machine recorded; it is admitted when the plan's regression proof owes $TA_BORN_SUITE (it owes ${BFB_OWED:-nothing}; proof-add regression, from a whole run that left it red) or when the landing record holds a standing event or a red verdict for $TA_BORN_SUITE at a commit on ${BFB_BRANCH:-the working branch}; $TA_ID stands in the plan unborn, the person's to remove."
        fi
        exit 1
      fi
      TA_BORN_OF="$BFB_OF"; TA_CELL_TASK="$TA_CELL_TASK · born: regression"
    fi

    # The declaration rides the task cell beside the born tag, where `units_questions` lifts it.
    [ -z "$TA_QUESTIONS" ] || TA_CELL_TASK="$TA_CELL_TASK · questions: $TA_QUESTIONS"
    pv_task_cells_or_refuse "$TA_ID" "$TA_CELL_TASK"
    TA_ART_CELL=""
    if [ -n "$TA_REV_ART" ] && pv_header_cells "$TA_PLAN" tasks | /usr/bin/grep -ix artifact >/dev/null; then TA_ART_CELL="$TA_REV_ART"; fi
    ta_none() { case "$1" in ''|'—'|'-') printf '—' ;; *) printf '%s' "$1" ;; esac; }
    TA_SHORT=""
    [ "$(ta_none "$TA_FILES")" = "$(ta_none "$TA_READ_FILES")" ] || TA_SHORT="${TA_SHORT}, its Files"
    [ "$TA_CELL_TASK" = "$TA_CELL" ] || TA_SHORT="${TA_SHORT}, its task cell's tags"
    [ -z "$TA_ART_CELL" ] || [ "$TA_ART_CELL" = "$(ta_cell artifact)" ] || TA_SHORT="${TA_SHORT}, its artifact"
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

    # The raise is written first, so a refused raise births no row; then one born event, through the one writer, carries
    # the rating and findings, or the regression and its record.
    case "$TA_BORN_MARK" in *" promoted") TA_PROMOTED=1 ;; *) TA_PROMOTED="" ;; esac
    # Each call and raise here names this row: its size is the minutes they add.
    TA_MIN=""
    if [ "$TA_BORN" = own ] || { [ -n "${TA_CALL:-}" ] && [ -n "$TA_FOURTHS" ]; } || [ -n "${TA_RAISED:-}" ]; then
      TA_MIN="$(plan_row_minutes "$TA_PLAN" "$TA_ID")" || {
        die "task-add refused — $TA_ID's size cell states no minutes, and the call or raise that registers it records the minutes it adds; $TA_ID stands in the plan unborn until its size is a whole number of minutes. Nothing was written. Fix: write its minutes in that cell, then run it again: bash ${HOOK_DIR}/session-poker.sh task-add $TA_ID with the same flags."
        exit 1
      }
    fi
    # An own row's call is what is decided, the section's first sentence, asked before the row is born.
    if [ "$TA_BORN" = own ]; then
      TA_DECIDED="$(plan_read_section "$TA_PLAN" "$TA_ID" | awk 'NF { sub(/\. .*/, "."); print; exit }')"
      TA_BELONGS="$(printf '%s\n' "$TA_CAUSE" | awk -F' · ' '{ for (i = 2; i <= NF; i++) if (sub(/^belongs: */, "", $i)) print $i }')"
      ruling_call "$TA_PLAN" - "$TA_DECIDED" "row=$TA_ID" "cause=${TA_CAUSE%%" · "*}" "belongs=$TA_BELONGS" "adds=$TA_MIN" by=task-add >/dev/null \
        || { TA_RC=$?; DIE_SAID="— its own call is not recorded"; exit "$TA_RC"; }
    fi
    # A fourth fix taken on the orchestrator's call is that call, recorded once the second opinion is asked.
    if [ -n "${TA_CALL:-}" ] && [ -n "$TA_FOURTHS" ]; then
      TA_CALL_ID="$(ruling_call "$TA_PLAN" - "$TA_CALL" "row=$TA_ID" ${TA_CALL_FACTS[@]+"${TA_CALL_FACTS[@]}"} "adds=$TA_MIN" by=fourth-fix)" \
        || { TA_RC=$?; DIE_SAID="— its call on a fourth fix is not recorded"; exit "$TA_RC"; }
    fi
    if [ -n "${TA_RAISED:-}" ] && ! { bionic_need plan-read.sh allowance_raise && allowance_raise "$TA_PLAN" fix-cap "$TA_RAISED" "$((TA_RAISED + 1))" "$TA_MIN" orchestrator "" "$TA_ID" "${TA_WHY:-}"; }; then
      die "task-add — the raise of fix-cap for $TA_ID could not be appended to the run's log; nothing is born. Run task-add $TA_ID again."
      exit 1
    fi
    if ! units_born_event "$TA_PLAN" "$TA_ID" "${TA_BORN}${TA_BORN_SUITE:+regression ${TA_BORN_SUITE//|/%7C}}" \
         "${TA_BORN_IDS}${TA_BORN_SUITE:+$TA_BORN_OF}" "$TA_PROMOTED" "${TA_BORN_SUITE:+$BFB_POINT}" "${TA_BORN_SUITE:+$BFB_ROWS}" "$TA_BY" "${TA_JUDGED:-}" \
         "${TA_RULED_AT:+$(said_recorded "$TA_RULED")}" "$(units_section_sum "$TA_PLAN" "$TA_ID")" "$TA_DIAG"; then
      die "task-add — the born event of $TA_ID could not be appended to the run's log; the row reads as born by no review or regression until it is. Run task-add $TA_ID again."
      exit 1
    fi
    [ -z "${TA_RULED_MSG:-}" ] || OWED_ROOT="$REPO_REAL" OWED_PLAN="$TA_PLAN" owed_close "fourth-fix:$TA_ID" "$TA_BY" "" "$TA_RULED_MSG" >/dev/null 2>&1
    say "task-add — $TA_ID is born: its born event is in the run's log, and $TA_PLAN is unchanged."
    while IFS= read -r TA_L; do [ -z "$TA_L" ] || say "task-add — $TA_ID is a fourth fix on $TA_L."; done <<EOF
$TA_FOURTHS
EOF
    [ -z "${TA_RULED_AT:-}" ] || say "task-add — $TA_ID's fourth fix is ruled by $TA_BY."
    [ -z "$TA_DIAG" ] || say "task-add — $TA_ID carries the diagnosis ${TA_DIAG//,/, }: the next review brief of its question holds it."
    [ -z "$TA_CALL_ID" ] || say "task-add — $TA_ID's fourth fix is the orchestrator's call $TA_CALL_ID; the release card lists it."
    [ -z "$TA_ART" ] || say "task-add — $TA_ID is a $TA_KIND row: its Files carry its record artifact, $TA_ART."
    [ -z "$TA_REV_ART" ] || say "task-add — $TA_ID is a review row: its Files carry one record per question it is dealt${TA_ART_CELL:+, its artifact cell the first, $TA_ART_CELL}."
    [ "$TA_BORN" != own ] || say "task-add — $TA_ID is born on the orchestrator's own call · $TA_COUNT_SAID; the release card lists it."
    [ -z "$TA_BORN" ] || [ "$TA_BORN" = own ] || say "task-add — $TA_ID is review-born ($TA_BORN); say so in the review findings disposition · $TA_COUNT_SAID"
    [ -z "$TA_BORN_SUITE" ] || say "task-add — $TA_ID is regression-born ($TA_BORN_SUITE), backed by of=$TA_BORN_OF${BFB_POINT:+, a red of the run of point $BFB_POINT, after ${BFB_ROWS//,/, }}: its landing holds every review's cover (D9), and it counts against no fix-cap."
    # The row answers each finding it names, so its owed item closes.
    for TA_BID in $(printf '%s' "$TA_BORN_IDS" | tr ',' ' '); do
      poker_owed_close "$REPO_REAL" "$(finding_owed_key "$TA_BID")" "task-add $TA_ID"
      say "task-add — $TA_ID answers $(clean "$TA_BID")"
    done
    # The last line names the task-list entry the turn owes, by the row's title, appended at the end. Under start,
    # start says it last.
    [ -n "${ST_ID:-}" ] || say "task-add — owed: create the task-list entry $TA_STEP/$TA_ID: $(clean_whole "$(plan_task_title "$TA_CELL_TASK")") at the end of the list."
    units_void "$TA_PLAN" "$TA_ID" "$REPO_REAL" "${HOOK_DIR}/session-poker.sh" || :
    exit 0
  }

  # diagnose: the orchestrator's call on why a question's fixes do not converge, owed once its confirming read fails
  # (`units_diagnosis`) and written by the one writer of calls, which asks the second opinion first. 1 refused, 2 unread.
  poker_verb_diagnose() {
    plan_verb_open diagnose
    case "$DG_Q" in
      evidence|adversarial|structure) ;;
      *) die "REFUSED — '$(clean "$DG_Q")' is no question a review reads. Nothing was written. Run again naming evidence, adversarial or structure: bash ${HOOK_DIR}/session-poker.sh diagnose <question> with the same facts"
         exit 1 ;;
    esac
    units_loop_stop "$PV_PLAN" "$DG_Q"; DG_RC=$?
    if [ "$DG_RC" = 2 ]; then
      die "REFUSED — the run's facts could not be read, so whether $DG_Q owes a diagnosis is not known. Nothing was written. Run again: bash ${HOOK_DIR}/session-poker.sh diagnose with the same operands"
      exit 2
    fi
    if [ -z "$UNITS_DIAG_Q" ]; then
      die "REFUSED — no failed confirming read of $DG_Q is the newest reading: a first failed reading's findings are fixed directly, and a diagnosis answers a reading that failed again after them. Nothing was written. Fix each finding directly: bash ${HOOK_DIR}/session-poker.sh task-add <row> --born <record>#<n>"
      exit 1
    fi
    DG_MSG=""
    if [ "$DG_RC" = 0 ]; then
      # Past the cap only the person's another pass admits one; neither refusal spends the message.
      poker_loop_ask "$PV_PLAN" "$PV_REPO" diagnose
      if bionic_need said.sh said_answer; then said_answer "waive:$DG_Q" "$PV_PLAN" "$PV_REPO"; DG_RC=$?; else DG_RC=2; fi
      case "$DG_RC:$SAID_WORDS" in
        "0:another pass"|"0:"*": another pass") DG_MSG="$SAID_REPLY" ;;
        0:*) die "REFUSED — the person answered waive:$DG_Q with waive, which no diagnosis takes. Nothing was written. It is the waiver's: bash ${HOOK_DIR}/session-poker.sh waive $DG_Q"
             exit 1 ;;
        1:*|3:*) die "REFUSED — $POKER_LOOP_SAID Nothing was written. Once they reply another pass, run the same diagnose again; on waive: bash ${HOOK_DIR}/session-poker.sh waive $DG_Q"
             exit 1 ;;
        *) die "REFUSED — the conversation's record could not be read, so the person's reply to waive:$DG_Q is not known. Nothing was written. Run again: bash ${HOOK_DIR}/session-poker.sh diagnose with the same operands"
           exit 2 ;;
      esac
    elif [ -n "$UNITS_LOOP_FULL" ]; then
      die "REFUSED — the passes of $DG_Q are full: $UNITS_LOOP_N diagnoses, review-loop-cap: $(units_review_loop_cap "$PV_PLAN")$( [ "$UNITS_LOOP_CAP" = "$(units_review_loop_cap "$PV_PLAN")" ] || printf ' and %s more passes the person allowed' "$(( UNITS_LOOP_CAP - $(units_review_loop_cap "$PV_PLAN") ))"). Nothing was written. The fixes of ${UNITS_DIAG%%$'\t'*} go ahead: bash ${HOOK_DIR}/session-poker.sh task-add <row> --born <record>#<n>; if the next reading fails, the person is asked."
      exit 1
    fi
    DG_ID="$(ruling_call "$PV_PLAN" - "$DG_TEXT" "question=$DG_Q" "missed=$DG_MISSED" ${RULE_PARTS[@]+"${RULE_PARTS[@]}"} by=diagnosis)" \
      || exit "$?"
    [ -z "$DG_MSG" ] || OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "waive:$DG_Q" diagnose "" "$DG_MSG" >/dev/null 2>&1
    say "diagnose — $DG_ID recorded for $DG_Q, after $(clean "$UNITS_DIAG_REC") failed: each fix of its findings born from now carries it, the next review brief of $DG_Q holds it, and the release card lists it."
    exit 0
  }

  # poker_loop_ask <plan> <repo> [<verb>] -> after units_loop_stop's 0, the question's waive ask at the cap: 0,
  # POKER_LOOP_SAID and OWED_PROMPT while a round is open; 1 unread. When the person's answer stands, POKER_LOOP_SAID
  # says so and <verb>, if named, is refused and the process exits 1: no fix and no diagnosis of the question is owed
  # after that answer, so the run goes on.
  # The person is asked when a failed reading of the question is newer than their last answer to its waive ask and no
  # round taking another pass is open. An answer is a close naming the person's message, and it covers every reading
  # registered before it, whichever reading its round named; an open round stands, its first text kept, until they
  # answer it. The waive ask from before the cap takes no another pass, so the round at the cap replaces it.
  poker_loop_ask() {
    local q="$UNITS_DIAG_Q" k="waive:$UNITS_DIAG_Q" ev rs fs ds by
    OWED_PROMPT=""; POKER_LOOP_SAID=""
    bionic_need owed.sh owed_open && bionic_need proof.sh proof_findings_standing && ev="$(reader_events "$1")" || return 1
    by="$(printf '%s\n' "$ev" | awk -F'|' -v k="$k" -v q="$q" "$_LINE_FIELDS_AWK"'
      line_kv("ev") == "proof" && line_kv("question") == q && line_kv("result") == "fail" { by = "" }
      line_kv("ev") == "ask" && line_kv("key") == k && line_kv("reply") != "" && line_kv("message") != "" { by = line_kv("reply") }
      END { print by }')"
    if [ -n "$by" ]; then
      if [ "$by" = waive ]; then POKER_LOOP_SAID="$q is waived: the person answered waive after $UNITS_DIAG_REC failed"
      else POKER_LOOP_SAID="the person answered the waive ask of $q ($by) after $UNITS_DIAG_REC failed"; fi
      POKER_LOOP_SAID="$POKER_LOOP_SAID, and is asked again only once a reading of $q fails after that answer."
      [ -n "${3:-}" ] || return 0
      die "$3 refused — $POKER_LOOP_SAID No fix and no diagnosis of $q is owed after that answer, so nothing was written. Go on: bash ${HOOK_DIR}/session-poker.sh tick says what is next."
      exit 1
    fi
    if ! owed_answers_of "$k" "$1" "$2" 2>/dev/null | awk '$0 == "another pass" || /: another pass$/ { f = 1 } END { exit !f }'; then
      rs="$(printf '%s\n' "$ev" | awk -F'|' -v q="$q" "$_LINE_FIELDS_AWK"'line_kv("ev") == "proof" && line_kv("question") == q { printf " %s ", line_kv("evidence") }')"
      fs="$(proof_findings_standing "$1" "$2" 2>/dev/null | awk -v rs="$rs" '{ r = $1; sub(/#[0-9]+$/, "", r) }
        index(rs, " " r " ") && $5 != "fixed" { t = $0; sub(/^[^"]*"/, "", t); sub(/"$/, "", t); printf "%s%s %s %s %s", (n++ ? "; " : ""), $1, $2, $3, t }')"
      ds="$(printf '%s\n' "$UNITS_LOOP" | awk -F'\t' 'NF { printf "%s%s (%s)", (n++ ? "; " : ""), $1, $4 }')"
      OWED_ROOT="$2" OWED_PLAN="$1" owed_close "$k" loop >/dev/null 2>&1
      OWED_ROOT="$2" OWED_PLAN="$1" owed_open --answers "another pass;waive" "$k" "waiver: $q" \
        "$q failed again at $UNITS_DIAG_REC, its passes of the loop spent ($UNITS_LOOP_N of $UNITS_LOOP_CAP). Diagnoses: ${ds:-none}. Open findings: ${fs:-none}. Another pass, or waive $q?" >/dev/null 2>&1
    fi
    owed_answers_of "$k" "$1" "$2" >/dev/null 2>&1 && OWED_ROOT="$2" OWED_PLAN="$1" owed_open --answers "another pass;waive" "$k" "waiver: $q" - >/dev/null 2>&1
    POKER_LOOP_SAID="$q is past its cap: $UNITS_DIAG_REC failed with its passes of the loop spent ($UNITS_LOOP_N of $UNITS_LOOP_CAP, review-loop-cap: $(units_review_loop_cap "$1")), and the person is asked${OWED_PROMPT:+: $OWED_PROMPT}"
  }

  # poker_brief_fixes <plan> <repo> <head> <questions> <reviews> <docs root> -> PBF_FROM, `<question>\t<head>` for each
  # question whose failed reading every fix answers, and PBF_LINES, that reading with each finding and the fix tasks that
  # landed for it; 1 when the judge cannot read the run. Such a question is read again over the fixes alone.
  poker_brief_fixes() {
    local fs fixed u q ev h got
    PBF_FROM=""; PBF_LINES=""
    [ -n "$3" ] && printf '%s\n' "$5" | awk -F'|' -v qs=",$4," "$_LINE_FIELDS_AWK"'
      line_kv("ev") == "proof" && line_kv("result") == "fail" && index(qs, "," line_kv("question") ",") { f = 1 } END { exit !f }' || return 0
    bionic_need proof.sh facts_state || return 1
    fs="$(facts_state "$1" "$3" 2>/dev/null)"; [ $? -ne 2 ] && fixed="$(proof_fixed "$1" "$2")" || return 1
    u="$(printf '%s\n' "$fs" | awk -F'\t' -v qs=",$4," '$1 == "review" && $5 == "failing" && $7 == "unconfirmed" && index(qs, "," $2 ",") && !s[$2]++ { print $2 "\t" $6 }')"
    [ -n "$u" ] || return 0
    u="$(printf '%s\n' "$5" | PBF_U="$u" awk -F'|' "$_LINE_FIELDS_AWK"'
      BEGIN { n = split(ENVIRON["PBF_U"], L, "\n"); for (i = 1; i <= n; i++) if (split(L[i], x, "\t") == 2) { o[++k] = x[1]; ev[x[1]] = x[2] } }
      line_kv("ev") == "proof" && ((q = line_kv("question")) in ev) && line_kv("evidence") == ev[q] { h[q] = line_kv("head") }
      END { for (i = 1; i <= k; i++) if (o[i] in h) print o[i] "\t" ev[o[i]] "\t" h[o[i]] }')"
    while IFS='	' read -r q ev h; do
      [ -n "$q" ] || continue
      PBF_FROM="$PBF_FROM$q	$h"$'\n'
      got="$(proof_findings "$6/$ev" 2>/dev/null)" || got=""
      PBF_LINES="$PBF_LINES${PBF_LINES:+$'\n'}Failed reading ($q): $ev at $h$(printf '%s\n' "$got" | PBF_E="$ev" PBF_F="$fixed" awk -F'\t' '
        BEGIN { e = ENVIRON["PBF_E"]; n = split(ENVIRON["PBF_F"], L, "\n")
          for (i = 1; i <= n; i++) if (split(L[i], f, "\t") >= 3) fx[f[1]] = fx[f[1]] "\nfix " f[2] ": " f[1] ", landed at " f[3] }
        NF >= 7 { printf "\nfinding %s#%s: %s %s %s %s%s", e, $1, $2, $3, $4, $7, fx[e "#" $1] }')"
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
      die "REFUSED — the plan parser (lib/plan-read.sh) cannot be loaded from $BIONIC_LIB. Nothing was written. Fix: reinstall the plugin, then run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID"
      exit 2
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
      die "REFUSED — the shipped scaffold cannot be read (${HOOK_DIR}/../skills/canonical-sdlc/dispatch.md, its ### Scaffold fence); a brief is rendered from it, never from a copy. Nothing was written."
      exit 2
    fi
    # The cells are named by the table's header; a cell the table lacks is empty.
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
      die "REFUSED — the brief's mark (lib/brief.sh) cannot be loaded from $BIONIC_LIB. Nothing was written. Fix: reinstall the plugin, then run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID $BRF_NAME"
      exit 2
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
    # A reader row naming no artifact writes <record dir>/<row>.md, which its Files line carries.
    BRF_FILES_LINE="$BRF_FILES"
    if [ -z "$BRF_ART" ] && poker_reader_kind "$BRF_KIND"; then
      BRF_ART="$BRF_RECREL/$BRF_ID.md"
      if poker_brief_none "$BRF_FILES"; then BRF_FILES_LINE="$BRF_ART"; else BRF_FILES_LINE="$BRF_FILES, $BRF_ART"; fi
    fi

    # The head: the working branch's tip, or what is missing, in words.
    BRF_WB="$(plan_working_branch "$PV_PLAN")"; BRF_SHA=""
    if [ -z "$BRF_WB" ]; then
      BRF_HEAD="(the plan names no working branch)"
    else
      BRF_SHA="$(git -C "$PV_REPO" rev-parse --verify -q "refs/heads/$BRF_WB^{commit}" 2>/dev/null)" || BRF_SHA=""
      if [ -n "$BRF_SHA" ]; then BRF_HEAD="$BRF_SHA ($(clean "$BRF_WB"))"; else BRF_HEAD="(no branch $(clean "$BRF_WB") in this repository)"; fi
    fi

    # The suites are `poker_row_suites`'s answer: the Files cell's.
    poker_row_suites "$PV_PLAN" "$BRF_ID" "$BRF_FILES" "$PV_REPO"
    BRF_SUITES="$PRS_SUITES"

    # A ruling's grants ride every later brief of the row; a landing's suites follow the row's change, not a grant.
    BRF_ALL="$(reader_q_log "$PV_PLAN" --ev ruling 2>/dev/null)" || BRF_ALL=""
    BRF_GF="$(poker_brief_grants "$BRF_ALL" "$BRF_ID" files)"; BRF_GS="$(poker_brief_grants "$BRF_ALL" "$BRF_ID" suites)"
    if [ -n "$BRF_GF" ]; then poker_brief_none "$BRF_FILES_LINE" && BRF_FILES_LINE="$BRF_GF" || BRF_FILES_LINE="$BRF_FILES_LINE, $BRF_GF"; fi
    if [ -n "$BRF_GS" ]; then
      case "$BRF_SUITES" in none) BRF_SUITES="$BRF_GS" ;; *) BRF_SUITES="$BRF_SUITES, $BRF_GS" ;; esac
    fi

    # Each suite's `# pins:` paths follow the Files on lines of their own, each marked with the suite; the Files reader
    # strips the mark.
    BRF_PINNED="$(poker_brief_pinned "$PV_REPO" "$BRF_SHA" "$BRF_FILES" "$BRF_SUITES")"
    if [ -n "$BRF_PINNED" ]; then
      if poker_brief_none "$BRF_FILES_LINE"; then BRF_FILES_LINE="$BRF_PINNED"; else BRF_FILES_LINE="$BRF_FILES_LINE
$BRF_PINNED"; fi
    fi

    # A review row's questions are its task's, held to the deal as task-add holds them; each range starts at the head
    # of the question's last review proof, the failed one where its fixes are unconfirmed, else at the run's base, and
    # ends at the working head.
    BRF_QLINE=""; BRF_RANGE=""; BRF_RULES=""; PBF_LINES=""
    if [ "$BRF_KIND" = review ]; then
      if [ -n "$BRF_QS" ] && ! poker_questions_dealt "$PV_PLAN" "$BRF_QS"; then
        die "REFUSED — row $BRF_ID declares the questions $BRF_QS, which are not dealt: $PQD_SAID. Nothing was written. Fix: make the row's questions one reviewer's, then run again: bash ${HOOK_DIR}/session-poker.sh brief $BRF_ID $BRF_NAME"
        exit 1
      fi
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
      poker_brief_fixes "$PV_PLAN" "$PV_REPO" "$BRF_SHA" "$BRF_QS" "$BRF_ANS" "$BRF_DOCS" || poker_fold_unread "brief $BRF_ID $BRF_NAME"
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
    BRF_BODY="$(mktemp "${TMPDIR:-/tmp}/brief.XXXXXX")" || { die "REFUSED — no scratch file can be made. Nothing was written."; exit 2; }
    case "$BRF_SIZE" in ''|*[!0-9]*) BRF_BIG=no ;; *) if [ "$BRF_SIZE" -ge 15 ]; then BRF_BIG=yes; else BRF_BIG=no; fi ;; esac
    BRF_PROG="$(poker_brief_record_entry "$BRF_FILES" progress "$BRF_ID")"
    # A writer of code may run the project's landing command, the one its landing runs (lib/roots.sh `landing_command`).
    BRF_CMD=""; ! units_writes_head "$BRF_FILES" || BRF_CMD="$(landing_command "$PV_REPO")"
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
          "Suites")            printf '%s: %s\n' "$BRF_L" "$BRF_SUITES" ;;
          "Re-executes")       [ -z "$BRF_CMD" ] || printf '%s: `%s`\n' "$BRF_L" "$BRF_CMD" ;;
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
      die "REFUSED — $BRF_OUT cannot be written. The plan is unchanged."
      exit 2
    fi
    if [ -n "$BRF_JUDG" ]; then BRF_SAID="the plan's section for $BRF_ID"; elif [ -n "$UNITS_KEPT" ]; then BRF_SAID="NONE — $BRF_ID had no words when $UNITS_KEPT; give its writer a ruling"
    else BRF_SAID="NONE — the plan has no words for $BRF_ID; write its section and render again"; fi
    say "brief — $BRF_ID: written to ${BRF_OUT#"$PV_REPO"/} for the dispatch named $BRF_NAME; the dispatch prompt's first line names that file. Its judgment: $BRF_SAID."
    exit 0
  }

  # start: the row's words stand in the plan first; start takes every act after them, in order: the birth, by
  # task-add's path, so a refusal stops it; the brief, rendered under the name; the tree, by spawn-worktree.sh create
  # --for the name, at the working head on wt/<wave n>-<id>. Then it prints the Agent call, one JSON object the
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
    st_cell() { printf '%s\n' "$ST_ROW" | sed -n "s/^$1=//p" | head -1; }
    ST_KIND="$(st_cell kind)"; ST_TASK="$(st_cell task)"; ST_STEP="$(st_cell step)"; ST_FILES="$(st_cell files)"
    ST_TITLE="$(clean_whole "$(plan_task_title "$ST_TASK")")"
    # The role: --role, else the agent cell, else the one the kind draws from its complexity tag (`units_kind_role`);
    # never guessed. The refusal offers the kind's role (`units_kind_offer`): for a review row the role the rigor deals
    # its questions, else the critic; the implementor where the role is the tag.
    [ -n "$ST_ROLE" ] || { ST_ROLE="$(st_cell agent)"; ! poker_brief_none "$ST_ROLE" || ST_ROLE=""; }
    [ -n "$ST_ROLE" ] || ST_ROLE="$(units_kind_role "$ST_KIND" "$ST_TASK")"
    if [ -z "$ST_ROLE" ]; then
      ST_OFFER="$(units_kind_offer "$ST_KIND")"; ST_WHY="the role a $(clean "$ST_KIND") row is run by"
      if [ "$ST_OFFER" = questions ]; then
        ST_QS="$(units_questions "$(printf '%s\t%s\t%s\t%s' "$ST_ID" "$ST_STEP" "$ST_KIND" "$ST_TASK")")"
        ST_OFFER=critic; ST_WHY="the role of a review row whose questions no one role holds"
        if [ -n "$ST_QS" ] && poker_questions_dealt "$PV_PLAN" "$ST_QS"; then
          ST_OFFER="$PQD_ROLE"; ST_WHY="the role the plan's rigor deals its questions (${ST_QS//,/, })"
        fi
      fi
      if [ "$ST_OFFER" = implementor ]; then
        ST_SAY="Name one, bionic:implementor for a standard row or bionic:senior-implementor for a complex one."
      else
        ST_SAY="Name one: bionic:$ST_OFFER, $ST_WHY."
      fi
      die_run "REFUSED — row $ST_ID names no role: no agent cell, and its kind ($(clean "$ST_KIND")) or its task cell names no complexity a role is drawn from. Nothing was done. $ST_SAY" "$ST_AGAIN --role bionic:$ST_OFFER"
      exit 1
    fi
    case "$ST_ROLE" in *:*) : ;; *) ST_ROLE="bionic:$ST_ROLE" ;; esac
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
        ST_N="$(proof_plan_slug "$PV_PLAN")"; case "$ST_N" in wave-[0-9]*) ST_N="${ST_N#wave-}"; ST_N="${ST_N%%-*}" ;; esac
        ST_BRANCH="wt/$ST_N-$ST_ID"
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
    say "start — dispatch: $ST_CALL"
    if [ -n "$ST_BORN_NOW" ]; then
      say "start — owed: add the task-list entry $ST_STEP/$ST_ID: $ST_TITLE at the end of the list, and mark it in progress."
    else
      say "start — owed: mark the task-list entry $ST_STEP/$ST_ID: $ST_TITLE in progress."
    fi
    exit 0
  }

  # ---------------------------------------------------------------- the release approval card
  #
  # `release-approval [--preview] [--against <key>]... [<plan>]`: `rr_facts` gathers the run's facts, `card.sh release`
  # draws them by its table of kinds, an acting draw writing what it counts or leaves out to `record/<slug>/release-facts.md`.
  #
  # A decision: an approval an open row reads, not given; a question waiver owed; a criterion neither proved nor waived;
  # a finding only under `--against finding:<record>#<n>`. Its sentence is its record's, and each answer says what it
  # does; any other ask on the person is listed in its own text, for their words. The default is recommended unless
  # `--against` names it, or a row to fix first. The regression is never a decision.
  #
  # On the bound run, when `card.sh early` holds, the page is printed, its asks opened, and written beside the records
  # as `release-approval-<head8>.md` with its replay table:
  #
  #   release-approval/v1|plan=<plan>|head=<40-hex>|at=<ISO>|decisions=<n>
  #   release-approval/v1|dec=<k>|key=<key>|default=<verb args…|->|other=<verb args…|->|pick=<default|other>|choices=<word>/<word>|why=<why|->[|stated=<sentence>]
  #
  # `choices=` holds each label's first word, the word a reply names it by. Early: `CARD-EARLY — <reason>` on stderr,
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

  # rr_rows <plan> <current> [head] -> `<AC>\037<tier>\037<status>\037<auditor>\037<ruled 1|0|owed:<step>>\037<person>\037<reason>`
  # per criterion, in the reader's order. Unruled exactly when the gate settles `row:<AC>` (RR_SETTLE). A row
  # deferred at <current> is `owed:<step>`. The person's part: `confirmed`, `awaits` or `-`. The reason is empty.
  # Exit 2 when walls.sh or the facts cannot be read.
  rr_rows() {
    [ -f "$BIONIC_LIB/walls.sh" ] || return 2
    ( . "$BIONIC_LIB/walls.sh" >/dev/null 2>&1 && declare -F matrix_row_awaits >/dev/null 2>&1 \
        && declare -F matrix_row_deferred >/dev/null 2>&1 || exit 2
      PLAN="$1"
      matrix_load "$PLAN" "${3:-}" || exit 2
      matrix_owing_load "$PLAN" >/dev/null 2>&1
      while IFS=$'\037' read -r ac tier status ev aud conf waiver; do
        [ -n "$ac" ] || continue
        ruled=1; case $'\n'"$RR_SETTLE"$'\n' in *$'\n'"row:$ac"$'\n'*) ruled=0 ;; esac
        person=-
        if [ "$tier" = T4 ] && user_confirmed_attributed "$conf"; then person=confirmed
        elif matrix_row_awaits "$tier" "$status" "$aud" "$conf" "$waiver"; then person=awaits; fi
        _matrix_owing "$PLAN" "$ac"; owe="$_MO_STEP"
        ! matrix_row_deferred "$PLAN" "$owe" "$2" "$status" "$_MO_OPEN" || ruled="owed:$owe"
        aud="$(placeholder_cell "$aud")"
        printf '%s\037%s\037%s\037%s\037%s\037%s\037\n' "$ac" "$tier" "$status" "${aud:--}" "$ruled" "$person"
      done <<RR_MATRIX
$(matrix_table_rows)
RR_MATRIX
    )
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
    for a in KIND KEY DO ELSE WHYS SUBJ DLAB OLAB DDO ODO PICK STATED; do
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

  # A criterion's sentence, from its Test design row's Approach and Fails when cells.
  rr_criterion_says() {  # <criterion> <why> -> the decision's sentence
    local c ap="" fw=""
    c="$(plan_read_row "$PV_PLAN" "$PLAN_READ_CRITERIA" criterion "$1" 2>/dev/null)" || c=""
    ap="$(printf '%s\n' "$c" | sed -n 's/^approach=//p')"; fw="$(printf '%s\n' "$c" | sed -n 's/^fails-when=//p')"
    case "$ap" in -|—) ap="" ;; esac; case "$fw" in -|—) fw="" ;; esac
    printf '%s%s, %s' "$1" "${ap:+ (${ap%.})}" "$2"
    [ -z "$fw" ] || printf '. Its test fails when: %s' "${fw%.}"
    printf '.'
  }

  # An ask's answers by its kind, `<answer>\t<what it does>` a line; a budget's is the raise of its allowance, its
  # number in the reply.
  rr_ask_answers() {  # <key>
    case "$1" in
      budget:?*)
        printf 'raise\treply "raise %s to <n>"; overrun-%s is raised to that number, and this ask closes\n' "${1#budget:}" "${1#budget:}"
        printf 'keep\tthe rule stands, and the row past it lands only once its change fits under it\n' ;;
      approve:size-room) printf 'state the room\treply "size-room <n>"; approve size-room records the number in your reply\n' ;;
      *) printf 'answer\tsay what to do; the orchestrator acts on your words, and the ask closes once that is done\n' ;;
    esac
  }

  rr_item_answers() {  # <index> -> RR_ANS, `;`-joined: `<n> <choice>` for each choice the card offers decision n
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

  # rr_before -> a `before <label> <rc|-> <head|-> [answered]` fact per check owed before the card, its newest run at or
  # past the head: the release check whose log's `base=` is RR_RB; a planned run, `answered` by a line or one behind
  # the head; a declared name, a log booked.sh named `<agent>-<name>[-<n>].log`.
  rr_before() {
    local runs ok=" " bk=" " h rc ev k id w heads after arc notin brc
    runs="$(reader_kept_read "$PV_PLAN" both '
      _pl && $1 == "whole" { n = line_kv("log"); sub(/.*\//, "", n); sub(/\.log$/, "", n); sub(/-[0-9]+$/, "", n)
        print line_kv("head") "\t" line_kv("rc") "\t-" n "\t," line_kv("answers") "," line_kv("for") "," line_kv("point") "," }
      !_pl && $1 == "proof" && line_kv("kind") == "check" { print line_kv("head") "\t-\t" line_kv("evidence") "\tcheck" }')" || return 2
    heads="$(printf '%s\n' "$runs" | awk -F'\t' '$1 != "" && !s[$1]++ { print $1 }')"
    after="$(git -C "$PV_REPO" rev-list --ancestry-path "^$RR_HEAD" $heads 2>/dev/null)"; arc=$?
    notin="$(git -C "$PV_REPO" rev-list "^$RR_HEAD" $heads 2>/dev/null)"; brc=$?
    for h in $heads; do
      case "$h" in "$RR_HEAD") ;; *) case $'\n'"$after"$'\n' in *$'\n'"$h"$'\n'*) ;; *)
        [ "$arc" != 0 ] || [ "${#h}" != 40 ] || { [ "$brc" != 0 ] || case $'\n'"$notin"$'\n' in *$'\n'"$h"$'\n'*) ;; *) bk="$bk$h " ;; esac; continue; }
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
      rr_fact before "release check over ${RR_RB:0:8}..$RR_H8" "${rc:-?}" "${h:--}"
    fi
    { units_whole_runs "$PV_PLAN" 2>/dev/null | awk -F'\t' 'NF { print "row\t" $1 "\t" $1 ", a planned " ($3 == "point" ? "point" : "whole") " run" }'
      plan_before_card "$PV_PLAN" 2>/dev/null | awk 'NF { print "name\t" $0 "\t" $0 }'
    } | while IFS=$'\t' read -r k id w; do
      rr_fact before "$w" $(printf '%s\n' "$runs" | awk -F'\t' -v ok="$ok" -v bk="$bk" -v k="$k" -v w="$id" '
        (index(ok, " " $1 " ") || (k == "row" && index(bk, " " $1 " "))) && $4 != "check" && (k == "row" ? index($4, "," w ",") : substr($3, length($3) - length(w)) == "-" w) { r = ($2 == "" ? "?" : $2) " " $1 (index(ok, " " $1 " ") ? "" : " answered") }
        END { print (r == "" ? "- -" : r) }')
    done
  }

  rr_facts() {  # -> the RR_* facts the verb gathered, in the tagged lines `card.sh release` draws the page from
    local i l x o k
    local -a aw=()
    rr_fact title "$RR_PROJ" "$RR_REL" "$(sitrep_date "$(sitrep_now)" '%A %-I:%M %p')" "$RR_H8" "$RR_LANDED" "$RR_TOTAL"
    [ -z "$RR_EARLY" ] || rr_fact early "${RR_EARLY#CARD-EARLY — }"
    [ "$RR_PREVIEW" != yes ] || rr_fact preview
    rr_fact criteria "$RR_ACT" "$RR_ACW"
    for l in $RR_MISS; do rr_fact miss "$l"; done
    for l in $RR_FAILED; do rr_fact failed "$l"; done
    for l in $RR_OWED; do rr_fact owed "${l%:*}" "${l##*:}"; done
    printf '%s\n' "${RR_CHG//,/$'\n'}" | while IFS= read -r l; do [ -z "$l" ] || rr_fact check "$l"; done
    printf '%s\n' "$RR_ASIDE" | while IFS='	' read -r k l; do
      [ -n "$l" ] || continue
      aw=(); while IFS='	' read -r x o; do aw[${#aw[@]}]="$x"; aw[${#aw[@]}]="$o"; done <<< "$(rr_ask_answers "$k")"
      rr_fact aside "$l" "${aw[@]}"
    done
    for ((i = 0; i < RR_N; i++)); do
      rr_fact decision "${RR_KIND[$i]}" "${RR_KEY[$i]}" "${RR_PICK[$i]}" "${RR_SUBJ[$i]}" "${RR_DLAB[$i]}" "${RR_OLAB[$i]}" \
        "${RR_DDO[$i]}" "${RR_ODO[$i]}"
    done
    local -a rf=(); [ -z "${RR_FORMS:-}" ] || IFS=';' read -r -a rf <<< "$RR_FORMS"
    [ "$RR_N" -eq 0 ] || rr_fact reply "$(rr_word "${RR_OLAB[0]}")" ${rf[@]+"${rf[@]}"}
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
    [ -z "${RR_CALLF:-}" ] || printf '%s\n' "$RR_CALLF"
    sitrep_standing "$PV_PLAN" | while IFS= read -r l || [ -n "$l" ]; do printf 'standing\t%s\n' "$l"; done
    [ -z "${RR_PROWS:-}" ] || printf '%s\n' "$RR_PROWS" | awk -F'\t' 'NF { print "planrow\t" $1 "\t" $2 }'
    [ -z "${RR_HH:-}" ] || rr_fact handholds "$RR_HH"
    [ -z "${RR_TR:-}" ] || rr_fact ratio "$RR_TR"
    [ -z "${RR_CP:-}" ] || rr_fact ratio "$RR_CP"
    rr_fact acceptance "$RR_TACC"
    rr_fact regression "$RR_TREG"
    bionic_need line.sh line_standing_open && line_standing_open "$(line_record "$PV_PLAN")" 2>/dev/null | while IFS='	' read -r l x _; do [ -z "$l" ] || printf 'standing-red\t%s\t%.8s\n' "$l" "$x"; done
    bionic_need line.sh line_slow_open && line_slow_open "$(line_record "$PV_PLAN")" 2>/dev/null | while IFS='	' read -r l x; do [ -z "$l" ] || printf 'slow-suite\t%s\t%s\n' "$l" "$x"; done
    [ -z "$RR_PROOF" ] || printf '%s\n' "$RR_PROOF"
    [ -z "$RR_BEFORE" ] || printf '%s\n' "$RR_BEFORE"
    printf '%s\n' "$RR_REVIEWS" | while IFS= read -r l; do [ -z "$l" ] || printf 'review\t%s\n' "$l"; done
    printf '%s' "$RR_FLINES"
  }

  # A late turn end is no act: it has its own line on the card.
  rr_hand_list() {  # -> writes RR_HAP, never at a preview, and RR_HFACTS, its kinds' counts and the late ends
    local f="$RR_DIR/hand-acts.md" o=""
    if [ "$RR_PREVIEW" != yes ]; then
      [ -d "$RR_DIR" ] || mkdir -p "$RR_DIR" 2>/dev/null
      [ ! -d "$RR_DIR" ] || [ -L "$f" ] || ! bionic_need root.sh bionic_new || ! bionic_new "$f.new" || o="$BIONIC_NEW"
    fi
    RR_HFACTS="$(reader_kept_read "$PV_PLAN" both -v o="$o" -v p="$RR_HAP" -v t="${RR_DIR##*/} at $RR_H8" '
      BEGIN { if (o != "") printf "# Hand acts — %s\n\nEach act taken by hand, from the run\047s log: kind · when · what it was done to · why. The late turn ends\nare not acts and are counted on the card\047s own line.\n\n", t > o }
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
        printf 'release-approval/v1|dec=%s|key=%s|default=%s|other=%s|pick=%s|choices=%s/%s|why=%s%s\n' "$((i + 1))" "${RR_KEY[$i]}" \
          "${RR_DO[$i]}" "${RR_ELSE[$i]}" "${RR_PICK[$i]}" "$(rr_word "${RR_DLAB[$i]}")" "$(rr_word "${RR_OLAB[$i]}")" "${RR_WHYS[$i]}" \
          "${RR_STATED[$i]:+|stated=${RR_STATED[$i]}}"
      done
      # Every finding the page shows deferred is a carry the reply rules.
      printf '%s' "$RR_CARRY" | while IFS= read -r i; do [ -z "$i" ] || printf 'carried: %s\n' "$i"; done
    } >| "$BIONIC_NEW" 2>/dev/null && mv -f "$BIONIC_NEW" "$f" 2>/dev/null
    rm -f "$BIONIC_NEW" 2>/dev/null
    return 0
  }

  poker_verb_release_approval() {
    local nm line key reply ac tier st au ruled person why fid sev reach state rows stated ttl sent ev q num dec grp h r role behind again fo fw fs fd ad od mk fk ftl u ua ub uc
    if ! bionic_need proof.sh proof_last_line || ! _proof_reader_load; then
      die "REFUSED — the release approval card is read through lib/proof.sh, which cannot be loaded from $BIONIC_LIB; nothing is written."
      exit 2
    fi
    plan_verb_open release-approval
    _proof_facts_libsum || :; plan_read_hold "$PV_PLAN" || :
    if [ -n "$RR_ARG" ]; then
      case "$RR_ARG" in */*) nm="${RR_ARG%/*}" ;; *) nm=. ;; esac
      nm="$(cd "${nm:-/}" 2>/dev/null && pwd -P)/${RR_ARG##*/}"
      case "$PV_PLAN" in */*) line="${PV_PLAN%/*}" ;; *) line=. ;; esac
      line="$(cd "${line:-/}" 2>/dev/null && pwd -P)/${PV_PLAN##*/}"
      if [ "$nm" != "$line" ]; then
        die "REFUSED — '$(clean "$RR_ARG")' is not the run this session is bound to ($PV_PLAN); the release approval card is the bound run's, and nothing is written."
        exit 1
      fi
    fi
    RR_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || RR_HEAD=""
    case "$RR_HEAD" in
      [0-9a-f]*) : ;;
      *) die "REFUSED — the plan's working branch names no commit, so there is no head to render the release approval card at; nothing is written."; exit 1 ;;
    esac
    RR_H8="${RR_HEAD:0:8}"
    RR_DIR="$(docs_root "$PV_REPO")/record/$(proof_plan_slug "$PV_PLAN")"
    # The three facts are `card.sh early`'s, asked as this session in the run's root.
    RR_EOUT="$( cd "$PV_REPO" && "${BASH:-bash}" "$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/card.sh" early "$PV_PLAN" 2>&1 )"; RR_ERC=$?
    # `card.sh early` exits 0 on CARD-EARLY, non-zero only when it could not ask, its first line the reason.
    RR_EARLY=""
    if [ "$RR_ERC" -ne 0 ]; then
      RR_EARLY="$(printf '%s\n' "$RR_EOUT" | awk '!/^settles: / && NF { print; exit }')"
      RR_EARLY="${RR_EARLY:-card.sh early exited $RR_ERC}"
    else
      RR_EARLY="$(printf '%s\n' "$RR_EOUT" | awk 'index($0, "CARD-EARLY — ") == 1 { print; exit }')"
    fi
    if [ -n "$RR_EARLY" ] && [ "$RR_PREVIEW" != yes ]; then
      printf '%s\n' "$RR_EARLY" >&2
      # Early is an ordinary answer; a card that could not ask refuses.
      case "$RR_EARLY" in "CARD-EARLY — "*) exit "$(refuse_ordinary_exit release-approval 1)" ;; esac
      exit 1
    fi
    RR_SETTLE="$(printf '%s\n' "$RR_EOUT" | sed -n 's/^settles: //p')"
    # Every deferral the release entry's Known limits will list (`known_limits_part`) states its sentence before the
    # card puts the approval.
    if ! known_limits_part "$PV_PLAN" >/dev/null && [ -n "$KL_UNSTATED" ]; then
      RR_GAP="REFUSED — $(clean "$KL_UNSTATED") is carried with no Known-limits sentence, and the release entry cannot list it: state it before the card, then render again; no page is recorded and no approval is put."
      [ "$RR_PREVIEW" = yes ] || { die_run "$RR_GAP" "bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$KL_UNSTATED") stated '<its sentence>'"; exit 1; }
      printf '%s\n' "$RR_GAP" >&2
    fi

    # Every fact is a reader answer over the kept fold, so the page says what the log holds now; rows are
    # `units_rows`'s.
    RR_PROJ="$(git_common_dir "$PV_REPO")"
    case "$RR_PROJ" in */.git) RR_PROJ="${RR_PROJ%/.git}"; RR_PROJ="${RR_PROJ##*/}" ;; *) RR_PROJ="${PV_REPO##*/}" ;; esac
    RR_AGAIN="release-approval$([ "$RR_PREVIEW" != yes ] || printf ' --preview') $PV_PLAN"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_header release; RR_REL="$(printf '%s\n' "$RR_ANS" | sed -n 's/^release=//p')"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_landed; RR_LANDED_IDS=" $(printf '%s\n' "$RR_ANS" | sed -n 's/.*|row=\([^|]*\)|.*/\1/p' | tr '\n' ' ')"
    # The hand-holds run from the plan's approval (`hand_holds_window`) to this render, whose instant is the page's
    # end and the replay line's `at=`; acts after the card count in landing-report, not here.
    RR_AT="$(iso_now)"
    # The plan's rows against its approved text, none when none is kept; the sheet's line takes them, asked first.
    RR_PROWS="$(owed_plan_rows "$PV_PLAN")" || RR_PROWS=""
    RR_HH="$(run_calls "$PV_PLAN" "$PV_REPO" "$RR_AT" "$RR_PROWS")" || poker_fold_unread "$RR_AGAIN"
    # The tasks and criteria are the run's counts at the page's instant, the ones the entry and the pull request print.
    RR_COUNTS="$(run_counts "$PV_PLAN" "$PV_REPO" "$RR_AT" "$RR_PROWS" "$RR_HH")" || poker_fold_unread "$RR_AGAIN"
    RR_TOTAL=0; RR_LANDED=0; RR_ACT=0; RR_ACW=0
    for line in ${RR_COUNTS%% · calls=*}; do
      case "$line" in tasks=*) RR_TOTAL="${line#*=}" ;; landed=*) RR_LANDED="${line#*=}" ;;
        criteria=*) RR_ACT="${line#*=}" ;; waived=*) RR_ACW="${line#*=}" ;; esac
    done
    RR_CALLF=""
    case "$RR_HH" in *$'\n'*) RR_CALLF="${RR_HH#*$'\n'}"; RR_HH="${RR_HH%%$'\n'*}" ;; esac

    RR_N=0; RR_ASIDE=""; RR_FASKS=""
    RR_KIND=(); RR_KEY=(); RR_DO=(); RR_ELSE=(); RR_WHYS=(); RR_SUBJ=(); RR_DLAB=(); RR_OLAB=(); RR_DDO=(); RR_ODO=(); RR_PICK=(); RR_STATED=()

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
      line="$(proof_last_line "$PV_PLAN" review "$q" 2>/dev/null)"
      if [ "$(rr_proof_field "$line" result)" = fail ]; then why="failing at this head"; else why="not held at this head"; fi
      rr_add waive "$key" "waive $q" "-" "-" "The $q review, $why." waive withhold \
        "the release goes without a passing $q review at this head, and the waiver is recorded as yours" \
        "the $q review must pass at this head before the release"
    done <<RR_WAIVES
$RR_WAIVE
RR_WAIVES

    # Rows, as `rr_rows` rules them: proved when discharged and ruled, waived when ruled waived. Every other row is a
    # decision: a discharged `awaits` row the user's to confirm or waive, any other waived or run. The step is the
    # reader's `step`, the plan's `current:` only where the log has none.
    RR_ACP=0; RR_ACY=0; RR_ACU=0; RR_ACA=0; RR_ACR=0; RR_ACC=0; RR_ACL=0; RR_MISS=""; RR_OWED=""
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_step; RR_CUR="$(printf '%s\n' "$RR_ANS" | sed -n 's/^n=//p')"
    if ! RR_ROWS="$(rr_rows "$PV_PLAN" "${RR_CUR:-$PV_CUR}" "$RR_HEAD")"; then
      die "REFUSED — the release approval card asks walls.sh for each matrix row's ruling, and $BIONIC_LIB/walls.sh cannot be loaded or the run's facts could not be read; nothing is written. Run again: bash ${HOOK_DIR}/session-poker.sh $RR_AGAIN"
      exit 2
    fi
    while IFS=$'\037' read -r ac tier st au ruled person reason; do
      [ -n "$ac" ] || continue
      if [ "$ruled" = 1 ] && [ "$st" = discharged ]; then
        RR_ACP=$((RR_ACP + 1))
        [ "$person" != confirmed ] || RR_ACY=$((RR_ACY + 1))
        continue
      fi
      [ "$ruled" != 1 ] || [ "$st" != waived ] || continue
      # A row owed at a later step is no decision; the bottom line names it, so it never says every criterion is
      # proved while one is pending.
      case "$ruled" in
        owed:9) RR_ACC=$((RR_ACC + 1)); RR_OWED="${RR_OWED:+$RR_OWED }$ac:close"; continue ;;
        owed:*) RR_ACL=$((RR_ACL + 1)); RR_OWED="${RR_OWED:+$RR_OWED }$ac:later"; continue ;;
      esac
      RR_MISS="${RR_MISS:+$RR_MISS }$ac"
      if [ "$person" = awaits ] && [ "$st" = discharged ]; then
        RR_ACA=$((RR_ACA + 1))
        rr_add row "row:$ac" "approve $ac" "waive $ac" "a T4 criterion, the user's own check" \
          "$(rr_criterion_says "$ac" "your own check, not confirmed yet")" confirm waive \
          "$ac is confirmed on your word, and counts as proved" "$ac is waived on your word, and the release goes without it"
        continue
      fi
      if [ "$st" = discharged ]; then RR_ACU=$((RR_ACU + 1)); else RR_ACR=$((RR_ACR + 1)); fi
      why="$reason"
      if [ -z "$why" ]; then
        if [ "$au" = REFUTED ]; then why="refuted by the auditor"
        elif [ "$st" != discharged ]; then why="not run on this release"
        elif [ "$tier" = T4 ] && [ "$au" != - ]; then why="the auditor's finding stands ($au)"
        else why="not confirmed by the auditor on this release"; fi
      fi
      rr_add row "row:$ac" "waive $ac" "-" "$why" "$(rr_criterion_says "$ac" "$why")" waive "run it" \
        "$ac is waived on your word, and the release goes without it" "$ac stays open, and the release waits until its test passes at this head"
    done <<RR_ROWS_EOF
$RR_ROWS
RR_ROWS_EOF
    if [ "$RR_ACT" -eq 0 ]; then
      RR_TACC="❔ acceptance — the matrix holds no criterion"
    else
      line=""
      [ "$RR_ACY" -eq 0 ] || line="$RR_ACY confirmed by you"
      [ "$RR_ACW" -eq 0 ] || line="${line:+$line, }$RR_ACW waived by you"
      [ "$RR_ACU" -eq 0 ] || line="${line:+$line, }$RR_ACU not confirmed by the auditor"
      [ "$RR_ACA" -eq 0 ] || line="${line:+$line, }$RR_ACA awaiting your confirmation"
      [ "$RR_ACR" -eq 0 ] || line="${line:+$line, }$RR_ACR not run"
      [ "$RR_ACC" -eq 0 ] || line="${line:+$line, }$RR_ACC owed by the close"
      [ "$RR_ACL" -eq 0 ] || line="${line:+$line, }$RR_ACL owed at a later step"
      # An early card holds only the settles the gate gave before it stopped, so its rows are not the gate's whole answer.
      if [ -n "$RR_EARLY" ]; then RR_TACC="❔"; elif [ -z "$RR_MISS" ]; then RR_TACC="✅"; else RR_TACC="✖️"; fi
      RR_TACC="$RR_TACC acceptance — $RR_ACP of $(english_plural "$RR_ACT" criterion criteria) proved${line:+; $line}"
    fi

    # Findings: one sentence each, a decision only when recommended against. The state is the disposition's, read from
    # lib/proof.sh `proof_findings_standing`; the newest finding event says only whether a move was made, and the
    # question is the newest review proof citing the record. Each is one fact of the kind its group gives, `finding`
    # when it awaits the person and a counted kind otherwise (`card.sh release-kinds`); one with no sentence is
    # counted, by its title.
    RR_FLINES=""; RR_FIDS=""; RR_CARRY=""; RR_FKEYS=""
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_findings
    RR_RFIND="$(printf '%s\n' "$RR_ANS" | awk -F'|' "$_LINE_FIELDS_AWK"'
      NF > 1 { print line_kv("ref") "\t" line_kv("to") }')"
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
      fk=""; [ -n "$sent" ] || { fk=finding-unstated; sent="${ftl%.}"; }
      IFS='	' read -r _ to <<< "$(printf '%s\n' "$RR_RFIND" | awk -F'\t' -v f="$fid" '$1 == f { l = $0 } END { print l }')"
      q="$(printf '%s\n' "$RR_QOF" | awk -F'\t' -v e="$ev" '$1 == e { q = $2 } END { print q }')"; num="${fid##*#}"
      RR_FIDS="${RR_FIDS}finding:$fid"$'\n'
      [ "$state" != deferred ] || RR_CARRY="${RR_CARRY}$fid"$'\n'
      # A finding a piece pass and a whole pass of one question both raise is one finding: the first is kept.
      proof_finding_key key "$q" "$ftl"; case $'\n'"$RR_FKEYS" in *$'\n'"$key"$'\n'*) continue ;; esac
      RR_FKEYS="$RR_FKEYS$key"$'\n'
      dec=""; grp=C
      [ "$rows" != "—" ] || rows=""
      if [ "$state" = fixed ] || [ -n "$rows" ]; then
        # Fixed by its rows: the disposition's own fixed, or a row born of it or moved to fix it; not landed yet, said.
        grp=F; dec=""
        for ac in $(printf '%s' "$rows" | tr ',' ' '); do
          case "$RR_LANDED_IDS" in *" $ac "*) : ;; *) dec=open ;; esac
        done
        [ "$state" = fixed ] || [ -z "$dec" ] || sent="$sent (not landed yet)"
        dec=""
      elif [ "$state" = open ] && [ -z "${to:-}" ] && ! rr_dec_of "waive:$q" >/dev/null; then
        # A finding open with no row and no move of the person's is a numbered decision, the policy's fix first. An S1
        # is never carried. A waiver of its question on the page answers it, so it waits on that decision. Its carry
        # is drawn with the sentence stated before the card.
        fs=""
        if [ "$sev" = S1 ]; then fo="-"; fw="hold"; fd="nothing moves, and the release waits until it is fixed"
        else fo="finding-move $fid defer"; fw="carry"; fs="$(proof_finding_stated "$PV_PLAN" "$fid" 2>/dev/null)"
          fd="it ships as a known limit of this release${fs:+, which reads: $fs}"; fi
        rr_add finding "finding:$fid" "finding-move $fid fix" "$fo" "the release approval card: fixed" "$sent (${q:-a review} #$num)." \
          "fix now, one row" "$fw" "a row is added to fix it, and the release waits until that row lands" "$fd"
        RR_STATED[RR_N - 1]="$fs"
        ! printf '%s' "$RR_AGAINST" | /usr/bin/grep -qxF -- "finding:$fid" || RR_PICK[RR_N - 1]=other
        grp=A; dec="$RR_N"
      elif printf '%s' "$RR_AGAINST" | /usr/bin/grep -qxF -- "finding:$fid" && ! rr_carried "$RR_DIR" "$fid"; then
        rr_add finding "finding:$fid" "-" "finding-move $fid fix" "the release approval card: fixed instead of carried" \
          "$sent (${q:-a review} #$num)." carry "fix now, one row" "it stays carried as a known limit of this release" \
          "a row is added to fix it, and the release waits until that row lands"
        grp=A; dec="$RR_N"
      else
        for ac in $(printf '%s' "$sent" | /usr/bin/grep -oE 'AC-[0-9]+\.[0-9]+'); do
          dec="$(rr_dec_of "row:$ac")" && { grp=A; break; }
        done
        if [ "$grp" = C ] && [ "$state" = open ]; then grp=A; dec="$(rr_dec_of "waive:$q")" || dec=""; fi
      fi
      # A carried finding the reader holds no deferral of is counted apart; nothing is written to the log to make the
      # two agree.
      if [ "$grp" = C ]; then case "${to:-}" in deferred|defer|carried) : ;; *) grp=R ;; esac; fi
      case "$grp" in
        F) [ -n "$fk" ] || fk=finding-fixed; ftl="${q:-a review} #$num${rows:+ · fixed by $(printf '%s' "$rows" | sed 's/,/, /g')}" ;;
        A) [ -n "$fk" ] || fk=finding; ftl="${q:-a review} #$num" ;;
        C) [ -n "$fk" ] || fk=finding-carried; ftl="${q:-a review} #$num" ;;
        R) [ -n "$fk" ] || fk=finding-unlogged; ftl="${q:-a review} #$num, with no deferral in the run's log" ;;
      esac
      # A reviewer's `unrun: <n> <path or suite>` note rides with its finding, with the census that maps code to suites.
      u=""; while read -r ua ub uc; do [ "$ua $ub" != "unrun: $num" ] || u="$uc"; done 2>/dev/null < "${RR_DIR%/record/*}/$ev"
      RR_FLINES="${RR_FLINES}$(rr_fact "$fk" "$sev" "$sent${dec:+ (decision $dec)}" "$fid" "$ftl" "${u:+not run again: $u}" "$([ -z "$u" ] && printf %s - || printf %s "$PV_REPO/tests/CENSUS.md")")"$'\n'
      [ -z "$dec" ] || RR_FASKS="${RR_FASKS}$(finding_owed_key "$fid")"$'\n'
    done <<RR_DISP_EOF
$RR_DISP
RR_DISP_EOF

    # Approvals: every name an open row reads, and the release wherever approve would settle the head by it
    # (`proof_settle_asked`), release and merge first, each not yet given. A release approval the head moved past, or
    # not settled at it, is put again: `card.sh early` settles the advance's refusal as this page's decision
    # (`settles: approve:release`), and the reply writes a second line. Only the judge says it is stale: its refusal,
    # or its test of the approved head (`cur8_release_holds`). The merge is put again beside it when its newest line
    # names another head (`proof_approved_head`); a merge given at this head stands.
    RR_NAMES=""; RR_RELAGAIN=""; RR_SET=""
    RR_INTO="$(plan_integration_branch "$PV_PLAN")"
    ! proof_settle_asked "$PV_PLAN" "$PV_REPO" "$RR_HEAD" || RR_SET=release
    RR_ANAMES="$(units_approval_names "$PV_PLAN" 2>/dev/null)"$'\n'"$RR_SET"
    for nm in release merge $RR_ANAMES; do
      [ "$nm" != plan ] || continue
      case " $RR_NAMES " in *" $nm "*) continue ;; esac
      case $'\n'"$RR_ANAMES"$'\n' in *$'\n'"$nm"$'\n'*) : ;; *) continue ;; esac
      RR_NAMES="$RR_NAMES $nm"
      again=""
      if proof_approved "$PV_PLAN" "$nm"; then
        h="$(proof_approved_head "$PV_PLAN" "$nm" 2>/dev/null)" || h=""
        case "$nm" in
          release)
            case $'\n'"$RR_SETTLE"$'\n' in
              *$'\n'approve:release$'\n'*) RR_RELAGAIN=yes ;;
              *) { [ -n "$h" ] && ! cur8_release_holds "$h" "$RR_HEAD"; } || [ -n "$RR_SET" ] || continue; RR_RELAGAIN=yes ;;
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

    # A floor the whole run left red is named on the Tests line with its exit; no approval settles it.
    RR_WHOLE="$(proof_whole_text "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
    RR_REDS="$(proof_merge_ask "$PV_PLAN" "$PV_REPO" "$RR_HEAD" 2>/dev/null)"; [ $? = 2 ] || RR_REDS=""
    rr_order

    # Every ask waiting on the person (`ask_waits_on`) is on the page: one not numbered above is an aside in its own
    # words. Never the regression's waiver.
    while IFS='	' read -r key _ ttl line; do
      case "$key" in ''|gate:*|waive:regression) continue ;; esac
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
      die "REFUSED — --against $(clean "$key") names nothing the release approval card or the run holds; nothing is written."
      exit 1
    done <<RR_AGAINST_EOF
$RR_AGAINST
RR_AGAINST_EOF
    # Every approval the page puts is then recommended withheld, the first naming the fixes.
    [ -z "$RR_FIX" ] || for ((num = 0; num < RR_N; num++)); do
      [ "${RR_KIND[$num]}" = approve ] || continue
      # shellcheck disable=SC2086  # the fixes, one word each
      RR_PICK[num]=other; [ -z "$RR_FIX" ] || RR_ODO[num]="nothing is approved, and $(english_list 6 $RR_FIX) is fixed first"; RR_FIX=""
    done

    # Goals: `plan_goals_read`, the reader the sitrep reads too.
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

    # The regression is `proof_whole_text`'s line: green at a green run, or in its place when its reds ran green since.
    RR_TREG="$RR_WHOLE"
    case "$RR_TREG" in
      *" not since"*) RR_TREG="✖️ whole suite: $RR_TREG" ;;
      "green at "*|"no whole run at "*) RR_TREG="✅ whole suite: $RR_TREG" ;;
      *) RR_TREG="✖️ whole suite: ${RR_TREG:-none}" ;;
    esac
    [ -z "$RR_REDS" ] || RR_TREG="$RR_TREG · $(proof_owed_needs "$RR_REDS")"
    # Under it, what proves the head (`proof_head`), its state being the line above's.
    RR_PROOF="$(proof_head "$PV_PLAN" "$PV_REPO" "$RR_HEAD" 2>/dev/null | awk '$1 == "state" { next }
      { for (i = 2; i <= NF; i++) if (length($i) == 40 && $i ~ /^[0-9a-f]+$/) $i = substr($i, 1, 8) }
      $1 != "landing" { print "run\t" $0; next }
      { n++; k[$5]++; print "landed\t" $2 "\t" substr($3, 5) "\t" substr($4, 8) "\t" $5 }
      END { if (!n) exit; t = n - k["green"] - k["red"] - k["none"]
        printf "regression\t  %d %s since the whole run: %d green, %d red, %d with no run%s\n", n, (n == 1 ? "landing" : "landings"),
          k["green"], k["red"], k["none"], (t > 0 ? ", " t " prose or release" : "") }')"

    # The reviews: each question's newest reading, by the role the rigor deals it, covered or failing as
    # `facts_reviews` reads it at the head, with its reason. Only
    # a passed newest reading draws the pass mark. A plan the judge cannot deal shows the recorded result.
    # Each question counts its readings (review proofs) and its passes of the loop (diagnoses).
    RR_REVIEWS=""; RR_FAILED=""; RR_READ=""
    RR_COV="$(facts_reviews "$PV_PLAN" "$RR_HEAD" --landings 2>/dev/null)"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_header rigor; RR_RIGOR="$(printf '%s\n' "$RR_ANS" | sed -n 's/^rigor=//p')"
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_reviews
    while IFS= read -r line; do
      line_field_v r "$line" ev && [ "$r" = proof ] && line_field_v r "$line" question && line_field_v h "$line" result \
        && RR_READ="$RR_READ $r/$h"
    done <<< "$RR_ANS"
    for q in evidence adversarial structure; do
      role=critic
      [ "$q" != evidence ] || [ "$RR_RIGOR" != double ] || role=auditor
      line="$(proof_last_line "$PV_PLAN" review "$q" 2>/dev/null)"
      if [ -z "$line" ]; then RR_REVIEWS="${RR_REVIEWS}❔ $q — not read yet"$'\n'; continue; fi
      h="$(rr_proof_field "$line" head)"; r="$(rr_proof_field "$line" result)"
      behind="$(git -C "$PV_REPO" rev-list --count "$h..$RR_HEAD" 2>/dev/null)" || behind=""
      if [ "$h" = "$RR_HEAD" ] || [ "$behind" = 0 ]; then nm="$role at this head"
      elif [ -n "$behind" ]; then nm="$role at ${h:0:8}, $(english_plural "$behind" commit commits) behind"
      else nm="$role at ${h:0:8}"; fi
      IFS=$'\t' read -r _ _ cst clands cwhy <<< "$(printf '%s\n' "$RR_COV" | awk -F'\t' -v q="$q" '$1 == q { print; exit }')"
      case "${clands:--}" in
        -) clands="" ;;
        *) clands="$(printf '%s' "$clands" | tr ',' '\n' | awk -F'@' 'NF == 2 { printf "\t%s", ($1 == "-" ? "" : $1 " at ") substr($2, 1, 8) }')" ;;
      esac
      # The mark is `facts_review_mark`'s; the words say why.
      case "$(facts_review_mark "${cst:-}" "$r")" in pass) mk="✅" ;; fail) mk="✖️" ;; *) mk="➖" ;; esac
      nr=0; np=0; cnt=""
      for r2 in $RR_READ; do case "$r2" in "$q/"*) nr=$((nr + 1)) ;; esac; done
      while IFS= read -r r2; do case "$r2" in "call	diagnosis	"*", $q	"*) np=$((np + 1)) ;; esac; done <<< "$RR_CALLF"
      if [ "$np" -gt 0 ]; then cnt="$(english_plural "$nr" reading readings), $(english_plural "$np" "pass of the loop" "passes of the loop"); "
      elif [ "$nr" -gt 0 ]; then cnt="$(english_plural "$nr" reading readings), no loop; "; fi
      case "${cst:-}:$r" in
        failing:*|:fail) why=", failing"; RR_FAILED="$RR_FAILED $q"
          [ "${cwhy:-}" != unconfirmed ] || why="; fixes landed after the last reading, and no reviewer has read them" ;;
        covered:pass) why="${clands:+, covered}" ;;
        covered:*) why=", result ${r:-none}, covered"; [ -n "$clands" ] || why="$why at this head" ;;
        uncovered:*) why=", not covered at this head" ;;
        absent:*) why=", a review still owed at this head" ;;
        :pass) why="" ;;
        *) why=", ${r:-no result}" ;;
      esac
      [ "${cst:-}" = covered ] || clands=""
      RR_REVIEWS="${RR_REVIEWS}$mk $q — $cnt$nm$why$clands"$'\n'
    done

    RR_SOFAR="$(sitrep_so_far "$PV_PLAN" "$RR_PROWS" --no-rows)"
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

    # Each ask is drawn with the card's head and decisions: drawn again at another head or with others, it opens anew,
    # so no message typed for another page answers it.
    RR_DRAWN="$( { echo "$RR_HEAD"; for ((num = 0; num < RR_N; num++)); do printf '%s %s %s %s\n' "${RR_KEY[$num]}" "${RR_PICK[$num]}" \
      "$(rr_word "${RR_DLAB[$num]}")" "$(rr_word "${RR_OLAB[$num]}")"; done; } | cksum)"
    # A card with no decision still records its page while a carry is an open ask, so the reply rules it.
    RR_CARRY_OPEN=""; RR_FORMS=""
    poker_fold_ask RR_ANS "$RR_AGAIN" "$PV_PLAN" reader_q_asks; RR_OPEN_ASKS="$(printf '%s\n' "$RR_ANS" | sed -n 's/.*|key=\([^|]*\)|.*/\1/p')"
    while IFS= read -r fid; do
      [ -n "$fid" ] || continue
      case $'\n'"$RR_OPEN_ASKS"$'\n' in *$'\n'"$(carry_owed_key "$fid")"$'\n'*) RR_CARRY_OPEN=yes ;; esac
    done <<< "$RR_CARRY"
    # The card's own ask, opened before the page is drawn, so the page names the forms the ask states.
    if [ "$RR_PREVIEW" != yes ] && { [ "$RR_N" -gt 0 ] || [ -n "$RR_CARRY_OPEN" ]; }; then
      OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$RELEASE_WHOLE" reply:release \
        "release approval card" "poker: the release approval card at $RR_H8, answered by number, as \"1 <choice>, rest default\", or whole." \
        "$RR_DRAWN" >/dev/null 2>&1 && RR_FORMS="$OWED_ANSWERS"
    fi
    # The page is `card.sh release`'s; a page it refuses is never written, and the ask opened for it is closed.
    if ! RR_TEXT="$(rr_facts | "${BASH:-bash}" "$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/card.sh" release \
        "$RR_DIR/release-facts.md" "${RR_HAP%/*}/release-facts.md")"; then
      [ -z "$RR_FORMS" ] || OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close reply:release "release-approval refused" >/dev/null 2>&1
      die "REFUSED — card.sh release could not draw the release approval card from its facts; no page is written, and its ask is closed."
      exit 2
    fi
    printf '%s\n' "$RR_TEXT"
    [ "$RR_PREVIEW" != yes ] || exit 0
    # The acting render opens what it puts on the ledger, and records it; the no-channel line goes to stderr.
    RR_PUT=""
    for ((num = 0; num < RR_N; num++)); do
      key="${RR_KEY[$num]}"
      case "$key" in
        # A decision's answers are the reply items that rule it alone: its number and a choice the card offers.
        approve:*|waive:*|row:*) rr_item_answers "$num"
          OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$RR_ANS" "$key" "${key%%:*}: ${key#*:}" \
          "poker: ${key#*:} is decision $((num + 1)) on the release approval card at $RR_H8" "$RR_DRAWN" >/dev/null 2>&1 && RR_PUT=yes ;;
      esac
    done
    [ -z "$RR_PUT" ] || ! declare -F owed_unheard >/dev/null 2>&1 || owed_unheard >&2
    [ "$RR_N" -eq 0 ] && [ -z "$RR_CARRY_OPEN" ] || rr_record "$RR_TEXT"
    exit 0
  }

  # reply: replays the person's replies to the release approval card into the record, each read from the
  # conversation (lib/said.sh `said_messages` over the card's ask `reply:release`), the earliest unused first. A
  # reply is one of the ask's whole answers (`approved` or `all recommended`, `all default`), or items split by
  # commas, `<n> <choice>` (one of the decision's `choices=`, `default` or `recommended`), a last `rest
  # default|recommended` ("1 run, 3 fix, rest default"). A message that names a decision the page lacks or one
  # already settled, a choice not offered, a decision twice, or rest before its end answers nothing. Items it does not
  # name stay open for a later message; the card's ask closes on the message that settles its last. Every decision's
  # verb is checked, held, before one write to the log and one append to the page. REFUSED (1), the plan unchanged:
  # no page for the bound run, a page at another head than the working one, a page already answered, no message
  # that answers it, or a decision its verb refuses.
  rp_items() {  # <normalised message> -> RP_PICKS (` <n>=<default|other|recommended>` per item) and RP_REST; 1 no answer
    local it n c row w dw ow i=0
    local -a items
    RP_PICKS=" "; RP_REST=""
    IFS=',' read -r -a items <<< "$1"
    for it in "${items[@]}"; do
      i=$((i + 1)); it="${it# }"; it="${it% }"
      case "$it" in
        'rest default'|'rest defaults'|'rest recommended')
          [ "$i" -eq "${#items[@]}" ] || return 1
          RP_REST="${it#rest }"; RP_REST="${RP_REST%s}"; continue ;;
      esac
      n="${it%% *}"; c="${it#* }"
      case "$n" in ''|*[!0-9]*) return 1 ;; esac
      [ "$c" != "$it" ] && [ "$c" = "${c%% *}" ] || return 1
      row="$(printf '%s\n' "$RP_TABLE" | /usr/bin/grep -m1 -F "|dec=$n|")"
      [ -n "$row" ] && line_field_v w "$row" key || return 1
      case "$RP_PICKS $RP_SETTLED " in *" $n="*|*$'\n'"$w "*) return 1 ;; esac
      dw=""; ow=""
      ! line_field_v w "$row" choices || { dw="${w%%/*}"; ow="${w#*/}"; }
      case "$c" in
        default|recommended) : ;;
        *) if [ -n "$dw" ] && [ "$c" = "$dw" ]; then c=default
           elif [ -n "$ow" ] && [ "$c" = "$ow" ]; then c=other
           else return 1; fi ;;
      esac
      RP_PICKS="$RP_PICKS$n=$c "
    done
  }

  rp_side() {  # <table line> -> RP_N, its decision's number, and RP_S, the side this message takes on it, or nothing
    RP_N="${1#*|dec=}"; RP_N="${RP_N%%|*}"
    case "$RP_PICKS" in *" $RP_N="*) RP_S="${RP_PICKS#* "$RP_N"=}"; RP_S="${RP_S%% *}" ;; *) RP_S="$RP_REST" ;; esac
    [ "$RP_S" != recommended ] || { RP_S="${1#*|pick=}"; RP_S="${RP_S%%|*}"; }
  }

  # A decision applied closes the ask the page numbered, a finding's under its register key, naming the message.
  rp_close() {  # <decision key> -> always 0, prints nothing
    local k="$1"
    case "$k" in finding:*'#'*) k="$(finding_owed_key "${k#finding:}")" ;; esac
    rp_owed_close "$k" "$RP_MSG"
  }
  rp_owed_close() {  # <key> [<message>]: an ask already closed in this reply's hold is not closed twice.
    declare -F owed_close >/dev/null 2>&1 || return 0
    local asked
    asked="$(/usr/bin/grep -F -- "|ev=ask|key=$(owed_key "$1")|" "$POKER_HOLD" 2>/dev/null)"
    case "$asked" in *'|reply='*) return 0 ;; esac
    OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$1" "release approval reply" "" "${2:-}" >/dev/null 2>&1
    return 0
  }
  rp_answer_no() {  # <waive:<question>>
    declare -F owed_answer >/dev/null 2>&1 || return 0
    OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_answer "$1" no "review ${1#waive:} re-run" >/dev/null 2>&1
    return 0
  }

  # rp_verb <command> -> RP_FN, its verb's lines form, and its operands; 1 for a command no card puts.
  rp_verb() {
    local -a a
    read -r -a a <<< "$1"
    RP_VERB="${a[0]:-}"; RP_FN=""
    case "$RP_VERB:${#a[@]}" in
      approve:2) RP_FN=approve_lines; AP_NAME="${a[1]}"; AP_REPLY=""; AP_WHY=""; AP_NUM=""; [ "$RP_WHY" = - ] || AP_WHY="$RP_WHY" ;;
      waive:2) RP_FN=waive_lines; WV_Q="${a[1]}"; WV_WHY_RAW=""
        proof_question_ok "$WV_Q" waive || [ "$RP_WHY" = - ] || WV_WHY_RAW="$RP_WHY" ;;
      finding-move:3)
        case "${a[2]}" in fix|defer) ;; *) return 1 ;; esac
        [ "$RP_WHY" != - ] || return 1
        RP_FN=finding_move_lines; FM_ID="${a[1]}"; FM_TO="${a[2]}"; FM_ROW=""; FM_WHY_RAW="$RP_WHY"
        FM_SENT_RAW=""; [ "$FM_TO" != defer ] || FM_SENT_RAW="$RP_ST" ;;
      *) return 1 ;;
    esac
  }

  # rp_message <message as the reader reads it> -> RP_HOW, RP_PICKS, RP_REST; 1 when it answers nothing on the page.
  rp_message() {
    case $'\n'"$RP_FORMS"$'\n' in
      *$'\n'"$1"$'\n'*) ! release_taken "$RP_TEXT" "$1" || { RP_TAKEN="$RT_SAID"; return 1; }
        RP_PICKS=" "
        case "$1" in *"${RELEASE_WHOLE##*;}") RP_HOW=all-default; RP_REST=default ;; *) RP_HOW=all-recommended; RP_REST=recommended ;; esac
        return 0 ;;
    esac
    RP_HOW=by-number; rp_items "$1"
  }

  # rp_apply <table line> -> one decision this message settles, held; exits refused when its verb refuses.
  rp_apply() {
    local f
    RP_KEY=""; RP_DO=""; RP_ELSE=""; RP_WHY=""; RP_ST=""
    for f in key default other why stated; do line_field_v "RP_V" "$1" "$f" || RP_V=""
      case "$f" in key) RP_KEY="$RP_V" ;; default) RP_DO="$RP_V" ;; other) RP_ELSE="$RP_V" ;; why) RP_WHY="$RP_V" ;; stated) RP_ST="$RP_V" ;; esac
    done
    if [ "$RP_S" = other ]; then RP_CMD="$RP_ELSE"; RP_SIDE=other; else RP_CMD="$RP_DO"; RP_SIDE=default; fi
    if [ "$RP_CMD" = - ]; then
      if [ "$RP_SIDE" = default ]; then RP_REC="applied: $RP_KEY carried"; RP_DONE=$((RP_DONE + 1))
      else RP_REC="withheld: $RP_KEY"; RP_HELD=$((RP_HELD + 1)); fi
      # A waiver held back is answered no: the ask stays open with that answer, waiting on the review's next run.
      case "$RP_SIDE|$RP_KEY" in
        other\|waive:?*) poker_held rp_answer_no "$RP_KEY" ;;
        *) poker_held rp_close "$RP_KEY" ;;
      esac
      RP_PAGE="$RP_PAGE$RP_REC"$'\n'
      return 0
    fi
    if ! rp_verb "$RP_CMD"; then
      rm -f "$POKER_HOLD"
      die "REFUSED — decision $RP_N on $RP_CARD puts \"$(clean "$RP_CMD")\", which no reply applies (approve <name>, waive <question or criterion>, or finding-move <record>#<n> fix|defer with a why), so the reply is refused whole: nothing is written, and the plan is unchanged. Render the card again."
      exit 1
    fi
    RP_OUT="$(cd "$PV_REPO" && poker_held "$RP_FN" 2>&1)"; RP_RC=$?
    if [ "$RP_RC" -ne 0 ]; then
      rm -f "$POKER_HOLD"
      [ -z "$RP_OUT" ] || printf '%s\n' "$RP_OUT" >&2
      die "reply — decision $RP_N: $RP_VERB refused (exit $RP_RC), so the reply is refused whole: nothing of it is written to the run's log or to $RP_CARD. Settle what the refusal names, then run reply again."
      exit "$RP_RC"
    fi
    poker_held rp_close "$RP_KEY"
    RP_PAGE="${RP_PAGE}applied: $RP_KEY $RP_VERB rc=0"$'\n'; RP_SAID="$RP_SAID${RP_OUT:+$RP_OUT$'\n'}"
    RP_DONE=$((RP_DONE + 1))
  }

  poker_verb_reply() {
    local rc
    said_load || exit 2
    if ! bionic_need proof.sh proof_branch_head || ! bionic_need fields.sh line_field_v || ! bionic_need said.sh said_messages; then
      die "REFUSED — the reply is read through lib/proof.sh, lib/fields.sh and lib/said.sh, and one cannot be loaded from $BIONIC_LIB; the plan is unchanged."
      exit 2
    fi
    plan_verb_open reply
    RP_DIR="$(docs_root "$PV_REPO")/record/$(proof_plan_slug "$PV_PLAN")"
    # The newest page by its time of writing: a re-render at a head writes over that head's page.
    # shellcheck disable=SC2012  # page names are release-approval-<hex>[-<n>].md, or the old stem's, no blank or line break in any
    RP_CARD="$(ls -t "$RP_DIR"/release-approval-*.md "$RP_DIR/$RR_OLD_VERB"-*.md 2>/dev/null | head -1)"
    if [ -z "$RP_CARD" ] || [ ! -f "$RP_CARD" ] || [ -L "$RP_CARD" ]; then
      die "REFUSED — no release approval card is recorded for $PV_PLAN: render it with release-approval, show the page to the person, and run reply on their answer; the plan is unchanged."
      exit 1
    fi
    RP_HDR="$(/usr/bin/grep -m1 -E "^(release-approval|$RR_OLD_VERB)/v1\|plan=" "$RP_CARD" 2>/dev/null)"
    RP_RHEAD="${RP_HDR#*|head=}"; RP_RHEAD="${RP_RHEAD%%|*}"
    RP_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || RP_HEAD=""
    if [ -z "$RP_HDR" ] || [ "$RP_RHEAD" != "$RP_HEAD" ]; then
      die "REFUSED — the release approval card $RP_CARD was rendered at $(printf '%.8s' "${RP_RHEAD:-(no head)}") and the working head is $(printf '%.8s' "${RP_HEAD:-(none)}") now: render it again with release-approval and show that page to the person; the plan is unchanged."
      exit 1
    fi
    if /usr/bin/grep -q '^replied: ' "$RP_CARD" 2>/dev/null; then
      die "REFUSED — the release approval card $RP_CARD is already answered ($(clean "$(/usr/bin/grep -m1 '^replied: ' "$RP_CARD")")); render it again for what is still open; the plan is unchanged."
      exit 1
    fi
    RP_TABLE="$(/usr/bin/grep -E "^(release-approval|$RR_OLD_VERB)/v1\|dec=" "$RP_CARD" 2>/dev/null)"
    # What earlier replies to this page settled, one key a line.
    RP_SETTLED=$'\n'"$(sed -n -E 's/^(applied|withheld): ([^ ]+).*/\2/p' "$RP_CARD" 2>/dev/null | sed 's/$/ /')"$'\n'
    said_messages reply:release "$PV_PLAN" "$PV_REPO"; rc=$?
    case "$rc" in
      2) die "REFUSED — the conversation's record could not be read, so no reply to $RP_CARD is known; the plan is unchanged. run again: session-poker.sh reply"; exit 2 ;;
      3) die "REFUSED — the card's ask reply:release is not open, so no message answers $RP_CARD; the plan is unchanged. Fix: render it again with release-approval, show that page to the person, and run reply on their answer."; exit 1 ;;
    esac
    RP_FORMS="$(owed_answers_of reply:release "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
    if ! poker_hold_make; then
      die "REFUSED — no hold could be made in ${TMPDIR:-/tmp} to compose the reply's lines, or lib/log.sh cannot be loaded from $BIONIC_LIB; nothing is written and the plan is unchanged. Fix: make ${TMPDIR:-/tmp} writable or reinstall the plugin, then run again: bash $HOOK_DIR/session-poker.sh reply"
      exit 2
    fi
    RP_DONE=0; RP_HELD=0; RP_PAGE=""; RP_SAID=""; RP_LAST=""; RP_USED=0; RP_YES=""; RP_TAKEN=""
    RP_LEFT="$(printf '%s\n' "$RP_TABLE" | /usr/bin/grep -c '|key=')"
    RP_LEFT=$(( RP_LEFT - $(printf '%s' "$RP_SETTLED" | /usr/bin/grep -c .) ))
    while IFS=$'\037' read -r RP_SES RP_MSG RP_NORM _ RP_TEXT; do
      [ -n "$RP_MSG" ] && { [ "$RP_LEFT" -gt 0 ] || [ "$RP_USED" -eq 0 ]; } || continue
      RP_MSG="$RP_MSG $RP_TEXT"
      [ "$RP_NORM" != yes ] || RP_YES=yes
      rp_message "$RP_NORM" || continue
      # A move to defer with no sentence would leave Known limits refusing after the approval, so it is refused first.
      while IFS= read -r RP_L; do
        case "$RP_L" in *'|other=finding-move '*' defer|'*) : ;; *) continue ;; esac
        case "$RP_L" in *'|stated='?*) continue ;; esac
        line_field_v RP_K "$RP_L" key && case "$RP_SETTLED" in *$'\n'"$RP_K "*) false ;; esac || continue
        rp_side "$RP_L"; [ "$RP_S" = other ] || continue
        RP_X="${RP_L#*|other=finding-move }"; RP_X="${RP_X%% *}"
        rm -f "$POKER_HOLD"
        die_run "REFUSED — the reply carries $(clean "$RP_X") (decision $RP_N), which states no Known-limits sentence: state it, render the card again and reply to that page; nothing is applied and the plan is unchanged." \
          "bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$RP_X") stated '<its sentence>'"
        exit 1
      done <<< "$RP_TABLE"
      RP_USED=$((RP_USED + 1)); RP_LAST="$RP_MSG"
      while IFS= read -r RP_L; do
        [ -n "$RP_L" ] && line_field_v RP_K "$RP_L" key || continue
        case "$RP_SETTLED" in *$'\n'"$RP_K "*) continue ;; esac
        rp_side "$RP_L"; [ -n "$RP_S" ] || continue
        rp_apply "$RP_L"
        RP_SETTLED="$RP_SETTLED$RP_K "$'\n'; RP_LEFT=$((RP_LEFT - 1))
      done <<RP_TABLE
$RP_TABLE
RP_TABLE
    done <<RP_MSGS
$SAID_LINES
RP_MSGS
    if [ "$RP_USED" -eq 0 ]; then
      rm -f "$POKER_HOLD"
      RP_X="${RP_TAKEN:-$(owed_reply_line "$(printf '%s\n' "$RP_FORMS" | paste -sd';' -)" 2>/dev/null)}" || RP_X=""
      [ -z "$RP_YES" ] || RP_X="The person typed yes, and the release approval card takes approved, never yes: ask them to type approved to publish. $RP_X"
      die "REFUSED — no reply to $RP_CARD yet: no message the person typed after it was drawn answers it, so nothing is applied and the plan is unchanged. needs: the person — their reply. ${RP_X:+$RP_X }Then run again: session-poker.sh reply"
      exit 1
    fi
    # The reply rules every carry the page put once its last decision is settled, so each carry's ask closes then, and
    # so does a finding the person answered carry with no row named, which waits on this card (`ask_waits_on`).
    if [ "$RP_LEFT" -le 0 ] && declare -F owed_close >/dev/null 2>&1 && declare -F carry_owed_key >/dev/null 2>&1; then
      while IFS= read -r RP_X; do
        [ -n "$RP_X" ] || continue
        poker_held rp_owed_close "$(carry_owed_key "$RP_X")"
        declare -F ask_waits_on >/dev/null 2>&1 && declare -F finding_owed_key >/dev/null 2>&1 || continue
        RP_FK="$(finding_owed_key "$RP_X")"
        [ "$(ask_waits_on "$RP_FK" "$PV_PLAN" "$PV_REPO")" != "event release card" ] || poker_held rp_owed_close "$RP_FK"
      done <<< "$(sed -n 's/^carried: //p' "$RP_CARD" 2>/dev/null)"
    fi
    [ "$RP_LEFT" -gt 0 ] || poker_held rp_owed_close reply:release "$RP_LAST"
    if ! poker_hold_put; then
      die "REFUSED — the reply's lines could not be appended to the run's log of $PV_PLAN (no record directory beside the plan, or the log cannot be written); nothing is written and $RP_CARD is as it was. Fix: make the record directory beside the plan writable, then run again: bash $HOOK_DIR/session-poker.sh reply"
      exit 2
    fi
    printf '%s' "$RP_PAGE" >> "$RP_CARD"
    [ "$RP_LEFT" -gt 0 ] || printf 'replied: at=%s reply=%s message=%s\n' "$(iso_now)" "$RP_HOW" "${RP_LAST%% *}" >> "$RP_CARD"
    [ -z "$RP_SAID" ] || printf '%s' "$RP_SAID"
    if [ "$RP_LEFT" -gt 0 ]; then
      say "reply — $RP_USED message(s) of the person's replayed from $RP_CARD: $RP_DONE decision(s) recorded, $RP_HELD held back, $RP_LEFT not answered yet; run reply again once the person answers them."
    elif [ "$RP_HELD" -gt 0 ]; then
      say "reply — $RP_USED message(s) of the person's replayed from $RP_CARD: $RP_DONE decision(s) recorded, $RP_HELD held back; render the release approval card again once what is held is settled."
    else
      say "reply — $RP_USED message(s) of the person's replayed from $RP_CARD: $RP_DONE decision(s) recorded; nothing on the page is left open."
    fi
    exit 0
  }

  # order records the user's latest message as the order every suite obeys; `order lift` ends it. A bound run gets one
  # order event (said= the message, with its id and session), else one line of record/orders.log:
  #
  #   order: given <ISO-UTC> "<words>"
  #   order: lifted <ISO-UTC> "<the lift's message>"
  #
  # tests/run.sh asks `gate_order`, the one reader of both. A newer order replaces the open one. REFUSED (1),
  # nothing written: a lift with nothing open, the log a link, no message of the user's read.
  poker_verb_order() {
    local sid mode=log root log open plan="" run line
    if ! declare -F gate_order_of >/dev/null 2>&1; then
      die "REFUSED — the order lookup (lib/gate.sh gate_order_of) cannot be loaded from $BIONIC_LIB; nothing was written."
      exit 2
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
    poker_latest "$plan" || exit 1
    OR_KIND=given; [ -z "$OR_LIFT" ] || OR_KIND=lifted; OR_AT="$OR_KIND $(iso_now)"; line="order: $OR_AT \"$PK_SAID\""
    if [ "$mode" = log ]; then
      # A bionic folder made here gets its ignore file, as the handoff's does: the log is never tracked.
      [ -d "$root/.bionic" ] || { mkdir -p "$root/.bionic" 2>/dev/null && printf '*\n' > "$root/.bionic/.gitignore"; }
      if ! mkdir -p "${log%/*}" 2>/dev/null || ! printf '%s\n' "$line" >> "$log" 2>/dev/null; then
        die "REFUSED — $log cannot be written; nothing was written."
        exit 2
      fi
      say "order — $OR_AT, in $log (no run is bound)."
      exit 0
    fi
    if ! bionic_need proof.sh proof_order_event \
       || ! proof_order_event "$plan" "$OR_KIND" "$PK_SAID" "${PK_FIELDS[@]:1}"; then
      die "REFUSED — the order cannot be appended to the run's log of $plan (lib/proof.sh proof_order_event from $BIONIC_LIB); nothing was written. run again: session-poker.sh order"
      exit 2
    fi
    say "order — $OR_AT, in the run's log of $plan; the plan is unchanged."
    exit 0
  }

  # check-from [<commit>] names the commit whose release check judges every landing and the release
  # check after it, in place of the release base (`release_base`). One approval of key `judge`, read by the reader's
  # `judge`: `head=` (the working head unless given), `by=`, and the person's latest message, its id and session, so no
  # agent moves the judge alone. A commit the working head does not hold is refused.
  poker_verb_check_from() {
    local head jc who
    plan_verb_open check-from
    if ! bionic_need proof.sh proof_approval_event; then
      die "REFUSED — lib/proof.sh cannot be loaded from $BIONIC_LIB; nothing was written. needs: the person — the plugin's lib/ restored; then run again: session-poker.sh check-from"
      exit 2
    fi
    head="$(proof_branch_head "$PV_PLAN" "$PV_REPO" 2>/dev/null)" || head=""
    jc="$head"; [ -z "$CF_AT" ] || jc="$(git -C "$PV_REPO" rev-parse --verify -q "${CF_AT}^{commit}" 2>/dev/null)" || jc=""
    if [ -z "$head" ] || [ -z "$jc" ] || ! git -C "$PV_REPO" merge-base --is-ancestor "$jc" "$head" 2>/dev/null; then
      die "REFUSED — ${CF_AT:-the working head} is no commit the working head ${head:-<none: the plan names no working-branch head>} holds, and the judge is a commit that stands on the working branch; nothing was written. run again: session-poker.sh check-from <a commit the working head holds>"
      exit 1
    fi
    who="$(git -C "$PV_REPO" config user.name 2>/dev/null)"
    if [ -z "$who" ] || ! plan_verb_value_ok "$who"; then
      die "REFUSED — the project has no usable git user name to record as the one whose word moved the judge; nothing was written. Fix: git config user.name '<name>'."
      exit 1
    fi
    poker_latest "$PV_PLAN" || exit 1
    if ! proof_approval_event "$PV_PLAN" judge "by=$who" "head=$jc" "${PK_FIELDS[@]}"; then
      die "REFUSED — the judge event could not be appended to the run's log of $PV_PLAN; the judge is unchanged. run again: session-poker.sh check-from"
      exit 2
    fi
    say "check-from — the release check is judged by ${jc:0:12}'s copy from now on, on the word of $who in session $SAID_SESSION, appended to the run's log of $PV_PLAN."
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
      die "REFUSED — cannot write $to. Nothing was copied."
      exit 2
    fi
    if [ "$top" = "$root" ]; then
      say "promote — ${src#"$root"/} is promoted to ${to#"$root"/}."
    else
      say "promote — ${src#"$root"/} is promoted to ${to#"$top"/} in $top."
    fi
    exit 0
  }
