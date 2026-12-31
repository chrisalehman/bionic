# shellcheck shell=bash
# hooks/poker/proof.sh — the proof verbs: approve, bypass, end, proof-add, measure-again, waive, finding-move, release-check,
# and regression-run. A part of hooks/session-poker.sh, which sets every global and loads it: functions only.

# A deferred finding's changelog sentence rides its deferral as `stated=`, folded to one line by `deferral_fold` and
# escaped by `deferral_escape`; `release-check` prints each deferral stated or unstated.
deferral_fold() {  # <text> -> its white space and control characters folded to single spaces, trimmed: lib/loader.sh's one fold
  text_fold "$1"
}
# Words given to a verb are one log field only once their line breaks are folded. With no jq, or a fold that leaves
# nothing, the text prints as given.
poker_one_line() {  # <text> -> the text, its line breaks folded by lib/loader.sh's one fold
  local f
  case "${1:-}" in *$'\n'*|*$'\r'*) ;; *) printf '%s' "${1:-}"; return 0 ;; esac
  f="$(deferral_fold "$1")" && [ -n "$f" ] || f="$1"
  printf '%s' "$f"
}
# proof_brief_calls <plan> <reader> -> the id of each call line (`call <id>: ...`) the reader's kept brief listed between its
# `Working head:` and `Plan:` lines, one per line in the brief's order; nothing, rc 0, for a brief that lists none; rc 1 for a
# reader whose brief does not stand as rendered (absent, unmarked, or edited since), so the caller holds it to every call recorded.
proof_brief_calls() {
  local docs
  bionic_need brief.sh brief_file_read || return 1
  docs="$(docs_root "$PV_REPO")"
  brief_file_read "$docs" "$docs/record/$(proof_plan_slug "$1")/briefs/$2.md"
  [ "$BRIEF_FILE_STATE" = ok ] || return 1
  printf '%s\n' "$BRIEF_FILE_TEXT" | awk '
    /^Working head: / { on = 1; next }
    /^Plan: / { on = 0 }
    on && /^call [^ :]+: / { s = $2; sub(/:$/, "", s); print s }'
}

# A run the gate did not admit exits 0 having run nothing (tests/run.sh, booked.sh) and appends one
# line to the file BIONIC_NOT_ADMITTED names. A verb that branches on whether it ran reads its own note, never the exit.
poker_note_make() {  # -> a fresh empty note's path; rc 1 when none can be made
  mktemp "${TMPDIR:-/tmp}/bionic-note.XXXXXX" 2>/dev/null
}
poker_note_said() {  # <note> <rc> -> 75 when the note holds a line (the run never ran), else <rc>; the note is removed
  local r="$2"
  if [ -n "$1" ] && [ -s "$1" ]; then r=75; fi
  [ -z "$1" ] || rm -f "$1"
  printf '%s' "$r"
}

# A verb's lines are held (`poker_held`), then put in one write, then its `poker_then` step; lib/log.sh loads first, or it puts
# its own `_log_put`.
poker_hold_make() {
  bionic_need log.sh log_append || return 1
  POKER_HOLD="$(mktemp "${TMPDIR:-/tmp}/bionic-hold.XXXXXX" 2>/dev/null)" && [ -n "$POKER_HOLD" ]
}
poker_held() {
  ( _log_put() {
      local l=""
      IFS= read -r l < "$POKER_HOLD" 2>/dev/null
      if [ -z "$l" ]; then printf 'log=%s\n' "$1" > "$POKER_HOLD" || return 1
      elif [ "${l#log=}" != "$1" ] && ! [ "${l#log=}" -ef "$1" ]; then return 1; fi
      printf '%s\n' "$2" >> "$POKER_HOLD"
    }
    "$@" )
}
poker_hold_put() {
  local log="" text=""
  { IFS= read -r log; text="$(cat)"; } < "$POKER_HOLD" 2>/dev/null
  rm -f "$POKER_HOLD"
  [ -n "$text" ] || return 0
  _log_put "${log#log=}" "$text"
}
poker_then() { printf '%s\n' "$@" > "$POKER_HOLD.then"; }
poker_verb_held() {
  local out rc l then=()
  poker_hold_make || poker_unwritten "a hold in ${TMPDIR:-/tmp} for $2's lines, or lib/log.sh, which writes it," "$2 with the same arguments"
  out="$(poker_held "$1")"; rc=$?
  [ ! -f "$POKER_HOLD.then" ] || while IFS= read -r l; do then+=("$l"); done < "$POKER_HOLD.then"
  rm -f "$POKER_HOLD.then"
  if [ "$rc" -ne 0 ]; then rm -f "$POKER_HOLD"; [ -z "$out" ] || printf '%s\n' "$out"; exit "$rc"; fi
  if ! poker_hold_put; then
    poker_unwritten "$2's lines in the run's log of ${PV_PLAN:-the bound plan} (make the record directory beside the plan writable)" "$2 with the same arguments"
  fi
  [ "${#then[@]}" -eq 0 ] || "${then[@]}"
  [ -z "$out" ] || printf '%s\n' "$out"
  exit 0
}
# review_readings <plan> -> `<record><TAB><question><TAB><head>` per record a standing review proof names, in the
# order first registered, from the reader's `reviews` answer; waivers are left out. Exit 2, printing nothing, when the
# reader or the fold fails: a waiver or a ruling over no readings is refused.
review_readings() {
  local r
  [ -n "${_LINE_FIELDS_AWK:-}" ] || bionic_need line.sh line_event || return 0
  r="$( { . "$BIONIC_LIB/reader.sh" >/dev/null 2>&1 && reader_main "$1" reviews; } 2>/dev/null )" || return 2
  printf '%s\n' "$r" | awk -F'|' "$_LINE_FIELDS_AWK"'
    line_kv("ev") == "proof" && line_kv("question") != "" && (e = line_kv("evidence")) != "" {
      if (!(e in q)) o[++n] = e
      q[e] = line_kv("question"); h[e] = line_kv("head")
    }
    END { for (i = 1; i <= n; i++) printf "%s\t%s\t%s\n", o[i], q[o[i]], h[o[i]] }'
}

# waive_owed_findings <plan> <repo> <question> -> always 0, prints nothing: a question's waiver answers every finding
# of its readings, so each open `finding:<record>#<n>` item of them closes.
waive_owed_findings() {  # [<readings, review_readings' answer read before the waiver was written>]
  local ev q pre key
  declare -F owed_list >/dev/null 2>&1 || return 0
  while IFS='	' read -r ev q _; do
    [ -n "$ev" ] && [ "$q" = "$3" ] || continue
    pre="$(finding_owed_key "$ev#")"
    for key in $(OWED_ROOT="$2" owed_list 2>/dev/null | cut -f1); do
      case "${key#"$pre"}" in "$key"|''|*[!0-9]*) continue ;; esac
      poker_owed_close "$2" "$key" "waive"
    done
  done <<< "${4-$(review_readings "$1")}"
  return 0
}

# proof_owed <open|close|answer> <key> <title, closer or answer> [<reply or event>] -> always 0, prints nothing: the
# item moved on the register of PV_PLAN's run, whichever session runs the verb. `open` takes owed_open's operands.
proof_owed() {
  declare -F owed_open >/dev/null 2>&1 || return 0
  case "$1" in
    open)   shift; OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open "$@" >/dev/null 2>&1 ;;
    close)  OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$2" "$3" >/dev/null 2>&1 ;;
    answer) declare -F owed_answer >/dev/null 2>&1 && OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_answer "$2" "$3" "${4:-}" >/dev/null 2>&1 ;;
  esac
  return 0
}
# finding_called <plan> <repo> <record> -> the asks a call on a cause of <record> moves, once it is written: the review's
# passes, when it fails past them, and its question's waive ask.
finding_called() {
  local r q
  PV_PLAN="$1"; PV_REPO="$2"
  known_limits_called "$1" "$2"
  finding_question q "$1" "$3" && r="$(OWED_ROOT="$2" OWED_PLAN="$1" owed_list 2>/dev/null | cut -f1)" || return 0
  case $'\n'"$r"$'\n' in *$'\n'"waive:$q"$'\n'*) ;; *) return 0 ;; esac
  ! units_loop_stop "$1" "$q" || poker_loop_ask "$1" "$2"
  finding_asks_close "$1" "$2" "$q" "the calls on its causes"
}
# finding_decide <record>#<n>, after finding_read -> the one way the person calls that cause: the ruling of the decision
# that asks it, or that decision's put.
finding_decide() {
  local id p="bash ${HOOK_DIR}/session-poker.sh decisions"
  id="$(clean "$1")"
  if [ "$FR_P" = asked ]; then printf '%s rule %s --option <k>, or %s put %s again' "$p" "$_PROOF_ASKED" "$p" "$_PROOF_ASKED"; return; fi
  printf "put: is \"%s\" fixed first, or does it ship as a known limit? %s put next '<that question>' --holds none --costly '<why>' --principle '<line>' --fact '<line>' --measure '<name>' --option 'fix it first' --answer '<answer>' --option 'ship it' --answer '<answer>' --recommends <k> --why '<line>' --grants 1=finding:%s:fix --grants 2=finding:%s:defer. Their call, made at once: finding-move %s <fix|defer> --why '<why>' --starter person" \
    "$(clean "$FR_T")" "$p" "$id" "$id" "$id"
}
# release_deferrals <plan> <changelog file> -> a line `release-check — deferral <id>: stated|unstated|unread`
# for each standing finding carried (`proof_finding_sentence`), its sentence and the changelog both folded by
# `deferral_fold`; unread when its sentence could not be loaded. Refuses nothing: the caller's exit is not read from it.
release_deferrals() {
  local plan="$1" cl="$2" DS_CL="" _id _s _r _p _t DS_ST DS_ANS
  [ -f "$cl" ] && DS_CL="$(deferral_fold "$(cat "$cl")")"
  proof_findings_standing "$plan" 2>/dev/null | while read -r _id _s _r _p _t; do
    [ -n "$_id" ] || continue
    if ! DS_ST="$(proof_finding_sentence "$plan" "$_id" "$_p")"; then say "release-check — deferral $(clean "$_id"): unread"; continue; fi
    [ "${DS_ST%%$'\t'*}" = carried ] || continue
    DS_ANS=unstated; DS_ST="$(deferral_fold "${DS_ST#*$'\t'}")"
    [ -n "$DS_ST" ] && case "$DS_CL" in *"$DS_ST"*) DS_ANS=stated ;; esac
    say "release-check — deferral $(clean "$_id"): $DS_ANS"
  done
}

# The names a reader's record registers under, from the files its row names, one a line on stdin: each record (the first
# reading) and that name with `-<n>` before `.md`, n from 2 (a later reading), as `units_pass_of` holds it.
proof_spellings() {
  awk '
    /\.md$/ && !/\.progress\.md$/ && !/[*?[]/ {
      gsub(/`/, ""); if ($0 in seen) next; seen[$0]
      first = first (first == "" ? "" : ", ") $0; later = later (later == "" ? "" : ", ") substr($0, 1, length($0) - 3) "-<n>.md" }
    END { if (first != "") printf "%s (the first reading), %s (a later reading, n from 2)", first, later }'
}

# record_form <repo> <record> <question> -> what registration asks of a review beyond its form: the range from the last
# review proof, else the run's base, and the names of the newest row dealt the question, a row naming this record first.
record_form() {
  local got run plan head range
  got="$(Q=",$3," R="/${2##*/}," awk "$_ROSTER_OPEN_AWK"'
    index($0, "roster-state/") == 1 && index("," _roster_kv($0, "questions") ",", ENVIRON["Q"]) {
      f = _roster_kv($0, "deliverable") "," _roster_kv($0, "files")
      if (index(f ",", ENVIRON["R"])) own = 1; else if (own) next
      row = _roster_kv($0, "row"); files = f }
    END { gsub(/,/, "\n", files); print row "\n" files }' "$(roster_path "$1" "$(session_id)")" 2>/dev/null)"
  run="$(session_run "$1" "$(session_id)")"; plan="${run#bound-open }"
  if [ "$plan" != "$run" ] && head="$(proof_branch_head "$plan" "$1" 2>/dev/null)"; then
    range="$(UNITS_LIVE_HEAD="$head"; units_live_range "$plan" "${got%%$'\n'*}" 2>/dev/null)"
    [ -n "$range" ] || { range="$(proof_plan_base "$plan" "$1")"; range="${range:+$range..$head}"; }
  fi
  got="$(printf '%s\n' "${got#*$'\n'}" | proof_spellings)"
  clean_whole "Registration takes reviewed: ${range:-<first>..<last>} in a record named ${got:-by its reviewer row, or that name with -<n> before .md}"
}

# The critic's evidence record carries the verdicts its registration writes into the matrix: the newest table whose
# header names AC and verdict and the last `verdict:` line, one a table, outside fences, as PROOF_RECORD_SHAPE says.
# proof_verdicts <record> -> `wave<TAB><verdict>`, then `<AC><TAB><VERDICT>` per row, exit 0; or the refusal, exit 1:
# an empty cell, a criterion twice, a verdict in other words, no row, no verdict: line or two of them.
PROOF_RECORD_SHAPE='a markdown table whose header row names the columns AC and verdict, one row per criterion, each verdict one of CONFIRMED, REFUTED, UNVERIFIABLE or WAIVED in any case, and one flush-left line: verdict: <VERDICT>[ — <finding>]'
_PROOF_VERDICTS_AWK='
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function word(v) { v = toupper(match(v, /[A-Za-z]+/) ? substr(v, RSTART, RLENGTH) : "")
      return (v ~ /^(CONFIRMED|REFUTED|UNVERIFIABLE|WAIVED)$/) ? v : "" }
    /^[ \t]*```/ { fence = !fence }
    fence || !/^[ \t]*\|/ { on = 0 }
    fence { next }
    /^verdict:/ { nv++; w = $0; sub(/^verdict:/, "", w); wv = trim(w); ww = word(wv); if (ww != "") sub(/[A-Za-z]+/, ww, wv); next }
    each && /^[A-Za-z]+-[0-9][0-9.]*:/ { a = substr($0, 1, index($0, ":") - 1); v = word(substr($0, length(a) + 2))
      if (v != "") { if (!(a in lv)) lo[++nl] = a; lv[a] = v }; next }
    /^[ \t]*\|/ {
      n = split($0, c, "|")
      if (!on) {
        ca = 0; cv = 0
        for (j = 2; j < n; j++) { h = tolower(trim(c[j])); if (h == "ac" && !ca) ca = j; if (h == "verdict" && !cv) cv = j }
        if (ca && cv) { on = 1; nt++; nr = 0; rows = bad = ""; split("", seen) }
        next
      }
      if ($0 ~ /^[ \t]*\|[-|: \t]*$/) next
      a = trim(c[ca]); v = trim(c[cv]); w = word(v)
      if (a == "" || v == "") { if (bad == "") bad = "empty\t" (a == "" ? "(no criterion)" : a); next }
      if (a in seen) { if (bad == "") bad = "twice\t" a; next }
      if (w == "" && !each) { if (bad == "") bad = "word\t" a "\t" v; next }
      seen[a] = 1; rows = rows a "\t" (w == "" ? v : w) "\n"; nr++
      next
    }
    END {
      if (each) { n = split(rows, r, "\n"); for (i = 1; i < n; i++) { split(r[i], f, "\t"); v = word(f[2]); if (v != "") print f[1] "\t" v }
        for (i = 1; i <= nl; i++) if (!(lo[i] in seen)) print lo[i] "\t" lv[lo[i]]; exit }
      if (!nt) { print "E\tnotable"; exit }
      if (bad != "") { print "E\t" bad; exit }
      if (!nr) { print "E\tnorows"; exit }
      if (nv == 0 || wv == "") { print "E\tnowave"; exit }
      if (nv > nt) { print "E\twavetwice\t" nv; exit }
      if (ww == "") { print "E\tword\tthe wave\t" wv; exit }
      printf "wave\t%s\n%s", wv, rows
    }'
proof_verdicts() {
  local out m
  out="$(awk "$_PROOF_VERDICTS_AWK" "$1" 2>/dev/null)"
  case "$out" in
    E$'\t'notable*) m="the evidence record $1 carries no row-verdict table" ;;
    E$'\t'empty$'\t'*) m="the evidence record $1 gives ${out##*$'\t'} an empty cell in its row-verdict table" ;;
    E$'\t'twice$'\t'*) m="the evidence record $1 gives ${out##*$'\t'} twice in its row-verdict table" ;;
    E$'\t'word$'\t'*) out="${out#E$'\t'word$'\t'}"; m="the evidence record $1 gives ${out%%$'\t'*} the verdict ${out#*$'\t'}, which is no verdict word" ;;
    E$'\t'norows*) m="the evidence record $1 has a verdict table with no row" ;;
    E$'\t'nowave*) m="the evidence record $1 carries no verdict: line" ;;
    E$'\t'wavetwice$'\t'*) m="the evidence record $1 gives ${out##*$'\t'} verdict: lines, and the wave has one a table" ;;
    E*|'') m="the evidence record $1 cannot be read for its verdicts" ;;
    *) printf '%s\n' "$out"; return 0 ;;
  esac
  printf '%s; a record carries %s' "$m" "$PROOF_RECORD_SHAPE"
  return 1
}
# proof_row_names <record> <criterion> <test> -> 0 when a line giving that criterion a verdict names that test whole.
proof_row_names() {
  PR_AC="$2" PR_TEST="$3" awk 'BEGIN { a = ENVIRON["PR_AC"]; t = ENVIRON["PR_TEST"] }
    { gsub(/`/, ""); s = $0; gsub(/[ \t]*\|[ \t]*/, "|", s) }
    index(s, "|" a "|") || index(s, a ":") == 1 { while (i = index(s, t)) { s = substr(s, i + length(t)); if (s !~ /^[A-Za-z0-9_-]/) { f = 1; exit } } }
    END { exit !f }' "$1"
}
# proof_row_verdicts <record> -> `<AC><TAB><VERDICT>` per row of that table, then of `<AC>: <VERDICT>` lines; no refusal.
proof_row_verdicts() { awk -v each=1 "$_PROOF_VERDICTS_AWK" "$1" 2>/dev/null; }

# proof_refuted_held <record> <question> -> 1 with the refusal when a row its newest table gives REFUTED is refuted by no cause.
proof_refuted_held() {
  local v
  [ "$2" = evidence ] || return 0
  v="$({ _proof_findings_awk 3 "$1" | cut -f3 | tr '\n' ' '; echo; proof_row_verdicts "$1"; } | awk -F'\t' 'NR == 1 { r = " " $0; next }
    $2 == "REFUTED" && !index(r, " " $1 " ") { printf "%s%s", (n++ ? ", " : ""), $1 }')"
  [ -z "$v" ] && return
  printf 'the review %s gives %s REFUTED, and no cause it rates says so; write refutes: <n> <criterion> for each, <n> the cause: that shows it is not met, rating one where none does' "$1" "$v"
  return 1
}

# commit_on <commit> <repository> <working head> -> its 40 hex, when it is on the working head's history; 1 when not.
commit_on() {
  local h=""
  case "$1" in *[!0-9a-fA-F]*) : ;; ?????*) h="$(git -C "$2" rev-parse --verify -q "$1^{commit}" 2>/dev/null)" ;; esac
  [ -n "$h" ] && git -C "$2" merge-base --is-ancestor "$h" "$3" 2>/dev/null && printf '%s' "$h"
}
# walk_head <record> <repository> <working head> -> the 40-hex head; exit 1 printing the refusal. A flush-left
# `head: <sha>` line outside fences, the last, names it and must be on the working branch's history; none is the working head.
walk_head() {
  local h hh
  h="$(awk '/^[ \t]*```/ { f = !f; next } !f && /^head:[ \t]/ { sub(/^head:[ \t]+/, ""); sub(/[ \t].*$/, ""); h = $0 } END { if (h != "") print h }' "$1" 2>/dev/null)"
  if [ -z "$h" ]; then printf '%s' "$3"; return 0; fi
  if ! hh="$(commit_on "$h" "$2" "$3")"; then
    printf 'the walk record %s says head: %s, which is no commit on the working branch (at %s); write the head the walk read, or no head: line for the working head' \
      "$1" "$h" "${3:0:12}"
    return 1
  fi
  printf '%s' "$hh"
}

# walk_settle <plan> <evidence> < verdicts -> WALK_DONE, WALK_HELD (confirmed, and still refuted by a reading), WALK_REFUTED,
# WALK_LEFT (ids a line: a name may hold spaces), WALK_WAVE; exit 1 with WALK_WHY. A CONFIRMED row is a proof, a REFUTED one
# a failed proof, taking the earlier back; the record holds every plan criterion a standing walk proof confirms, read
# before the new walk is pending, so none is taken from under one.
walk_settle() {
  local plan="$1" ev="$2" ac v known facts walked held named=$'\n' left=""
  WALK_DONE=""; WALK_HELD=""; WALK_REFUTED=""; WALK_LEFT=""; WALK_WAVE=""; WALK_WHY=""
  _proof_reader_load && known="$(reader_criteria "$plan" 2>/dev/null)" || known=""
  proof_facts_at "$(proof_run_plan "$plan")" || { WALK_WHY="the run's facts cannot be read, so the standing walk cannot be judged"; return 1; }
  held="$(_proof_ask "$plan" reader_refuted "$plan")" || [ $? = 1 ] || { WALK_WHY="$(bionic_unread "the run's facts")"; return 1; }
  walked="$(_proof_facts_awk -F'|' "$(proof_fact_awk)"'ev() == "proof" { k = line_kv("kind"); e = line_kv("evidence"); a = line_kv("ac")
      if (k == "walk") w[e] = 1; else if (k == "" && a != "") { if (line_kv("result") == "fail") delete by[a]; else by[a] = e } }
    END { for (a in by) if (by[a] in w) print a }')"
  while IFS='	' read -r ac v; do
    [ -n "$ac" ] || continue
    if [ "$ac" = wave ]; then WALK_WAVE="$v"; continue; fi
    case $'\n'"$known"$'\n' in
      *$'\n'"$ac"$'\n'*) : ;;
      *) WALK_WHY="the walk record gives a verdict for $ac, and the plan names no criterion $ac; give verdicts for the criteria as the plan spells them"
         return 1 ;;
    esac
    named="$named$ac"$'\n'
    case "$v" in
      CONFIRMED) case $'\n'"$held" in *$'\n'"$ac"$'\t'*) WALK_HELD="${WALK_HELD:+$WALK_HELD$'\n'}$ac" ;; *) WALK_DONE="${WALK_DONE:+$WALK_DONE$'\n'}$ac" ;; esac ;;
      REFUTED) WALK_REFUTED="${WALK_REFUTED:+$WALK_REFUTED$'\n'}$ac" ;;
      *) WALK_LEFT="${WALK_LEFT:+$WALK_LEFT$'\n'}$ac" ;;
    esac
  done
  while IFS= read -r ac; do
    [ -n "$ac" ] || continue
    case $'\n'"$known"$'\n' in *$'\n'"$ac"$'\n'*) : ;; *) continue ;; esac
    case "$named" in *$'\n'"$ac"$'\n'*) : ;; *) left="${left:+$left, }$ac" ;; esac
  done <<< "$walked"
  if [ -n "$left" ]; then
    WALK_WHY="the walk record $ev leaves out $left, which the standing walk confirms; a run has one walk record and it only grows: put each such criterion's row in the walk's own record and register the whole record again"
    return 1
  fi
  return 0
}

# walk_register <plan> <record real path> <record docs-relative> <working head> <repository> -> 0 with WALK_HEAD,
# WALK_N and walk_settle's ids set; 1 with the refusal in WALK_WHY. One pending `proof kind=walk`, then
# `walk_append` once nothing can refuse. The plan is not written.
walk_register() {
  local plan="$1" real="$2" rel="$3" v
  WALK_WHY=""; WALK_HEAD=""; WALK_N=0; WALK_PLAN="$plan"; WALK_REL="$rel"
  if ! v="$(proof_verdicts "$real")"; then
    WALK_WHY="$v"
    return 1
  fi
  if ! WALK_HEAD="$(walk_head "$real" "$5" "$4")"; then WALK_WHY="$WALK_HEAD"; WALK_HEAD=""; return 1; fi
  walk_settle "$plan" "$rel" <<< "$v" || return 1
  WALK_EV=("kind=walk" "head=$WALK_HEAD" "evidence=$rel")
  [ -z "${PF_ENVS:-}" ] || WALK_EV+=("environments=$PF_ENVS")
  proof_pending "${WALK_EV[@]}" || { WALK_WHY="the walk record's path $rel holds a | or a line break, which the run's log cannot hold"; return 1; }
  WALK_N="$(printf '%s\n' "$WALK_DONE" | awk 'NF { n++ } END { print n + 0 }')"
  return 0
}
walk_append() {
  local ac r
  if ! proof_event "$WALK_PLAN" "${WALK_EV[@]}"; then
    poker_unwritten "the walk proof at ${WALK_HEAD:0:12} in the run's log of $WALK_PLAN" "proof-add with the same arguments"
  fi
  while IFS=$'\t' read -r ac r; do
    [ -n "$ac" ] || continue
    proof_event "$WALK_PLAN" "ac=$ac" "evidence=$WALK_REL" ${r:+"$r"} \
      || say "the walk is registered, but the proof of $ac could not be appended to the run's log: register the walk again."
  done <<< "$WALK_DONE"$'\n'"$WALK_HELD"$'\n'"$(printf '%s\n' "$WALK_REFUTED" | awk 'NF { print $0 "\tresult=fail" }')"
  proof_pending
}
# walk_recorded: one `ev=walk` line naming the record and how many criteria it discharged, after the proofs; the
# hand-holds fold reads it as no hand-hold.
walk_recorded() {  # <plan> <record docs-relative>
  bionic_need line.sh line_event \
    && line_event "$1" walk "record=$2" "discharged=${WALK_N:-0}" >/dev/null 2>&1 \
    || say "the walk is registered, but the ev=walk line could not be appended to the landing record."
}
walk_said() {  # <record docs-relative> -> what the registration discharged, one line, each list's ids joined by "; "
  printf 'the walk discharged %s (%s); refuted: %s; left as they stood: %s; record: %s; verdict: %s' \
    "$(_walk_ids "${WALK_DONE:-no criterion}")" "${WALK_N:-0}" "$(_walk_ids "${WALK_REFUTED:-none}")" "$(_walk_ids "${WALK_LEFT:-none}")" "$1" "$WALK_WAVE"
  [ -z "$WALK_HELD" ] || printf '; confirmed here and still refuted, as a review found: %s; %s' "$(_walk_ids "$WALK_HELD")" "$(matrix_refuted_exit)"
}
_walk_ids() { printf '%s\n' "$1" | awk 'NF { printf "%s%s", (n++ ? "; " : ""), $0 }'; }   # <ids, one per line> -> one line

  # approve: one `approval key=<name> by=<git user> [head=] [n=] [sum=]` event, never the plan; the release's names the
  # person's answer it rests on (`said=`, `message=`).
  #   plan, step0-2  key step3 for plan; once on the asks put opens, which close, or again on plan-amend's own ask
  #                  (approve:amend), which alone closes; checks run again. Step 1's or 2's document changed since its
  #                  approval is approved on the ask of that change (approve:step<n>.amend): the event says via=amend
  #                  and names the document's sum, and the plan's sum that approval names, as a kept text may be lost.
  #   any other      a row's `approval:<name>` or the release, on a proven version, again only past the head the
  #                  standing one names.
  #   <name> --undo  one cancel of the standing approval of <name>.
  #   raise <a> --to <n>  one raise event: <n>, above the stated allowance <a>.
  poker_verb_approve() { poker_verb_held approve_lines approve; }
  approval_one_field() {  # <text>… -> exits refused when one carries a line break
    case "$*" in
      *$'\n'*|*$'\r'*)
        die "REFUSED — an approval is one field of the run's log, and the reply carries a line break; give it on one line. Nothing was appended." no
        exit 1 ;;  # no lift: the log could not hold the reply
    esac
  }
  approval_who() {  # -> AP_WHO, the project's git user, or exits refused
    person_name "$PV_REPO" || { die "$PERSON_SAID"; exit 1; }; AP_WHO="$PERSON_NAME"
  }
  # An approval answers an ask the person was put: a copy's is opened here, to be asked; any other's by what asks it.
  approve_unasked() {
    local by="a row that waits on it, or release-approval,"
    case "$AP_NAME" in plan) by="session-poker.sh put plan, or plan-amend," ;; step?) by="session-poker.sh put $AP_NAME" ;; copy:*)
      proof_owed open --answers "$(owed_approval_answers "$AP_NAME")" "$AP_RK" "approval: $AP_NAME" "Keep $AP_NAME, a copy the copies check found?" asked
      poker_then approve_copy_said "$AP_RK" "$PV_REPO" "$PV_PLAN"; exit 0 ;;
    esac
    die "REFUSED — no ask of $AP_RK is open, so the approval answers no ask; nothing was appended. Fix: $by opens it, and the person answers it."; exit 1
  }
  poker_verb_put() {
    local n="${PUT_NAME#step}" rc=0 whole=1
    [ "$PUT_NAME" != plan ] || n=3
    plan_verb_open put
    poker_need plan-read.sh plan_step_ask "put $PUT_NAME"
    poker_need reader.sh reader_q_facts "put $PUT_NAME"
    [ "$n" != 2 ] || put_design_asked
    put_checked "$n" "$PUT_NAME" "nothing was asked"
    poker_need owed.sh owed_document_changed "put $PUT_NAME"
    if owed_document_changed "$PV_PLAN" "$n"; then
      if [ -n "$OWED_DOC_KEPT" ]; then whole=""; diff -u --label approved --label amended "$OWED_DOC_KEPT" "$PLAN_STEP_DOC"
      else say "put — $PUT_NAME: $PLAN_STEP_DOC changed since its approval, and no text of its approval is kept to compare it with, so the whole is put."; fi
    fi
    [ -z "$whole" ] || reader_q_facts "$PV_PLAN" "step$n" || poker_unread "the facts of $(plan_step_document "$PV_PLAN" "$n")" "put $PUT_NAME"
    plan_step_ask "$n" "$PV_PLAN" "$PV_REPO" "$(session_id)" || rc=$?
    case "$rc" in
      0) printf 'question: %s\n' "$PLAN_ASK_PROMPT"
        say "put — $PUT_NAME: asked at the sum of its document; nothing is approved. On the person's reply, typed after this: session-poker.sh approve $PUT_NAME" ;;
      1) say "put — $PUT_NAME: settled, so nothing was asked: its approval stands over its document as it is, or the run is past the step." ;;
      *) poker_unwritten "the ask of $PUT_NAME in the run's log of $PV_PLAN (make the record directory beside the plan writable)" "put $PUT_NAME" ;;
    esac
    exit 0
  }
  # The answer goes to the run's log, where put_checked and approve judge it; a design its parse refuses, or one settled, is
  # not asked about. A design put again is asked about by what changed; `--whole` asks of all of it, but lifts no objection held.
  put_design_asked() {
    local doc rc=0 held
    doc="$(plan_step_document "$PV_PLAN" 2)"
    ! plan_step_past 2 "$PV_PLAN" && [ -z "$(_plan_doc_fault step2 "$doc" "$PV_PLAN")" ] || return 0
    plan_design_check "$PV_PLAN" "$doc" || rc=$?
    [ "$rc" -ne 2 ] || return 0
    rc=0; held="$HELD_ID"
    if [ -n "$PUT_WHOLE" ] && [ "$HELD_ANSWER:$HELD_KEPT" != object: ]; then
      opinion_new "$PV_PLAN" "$DESIGN_SUM" put_design_ask "${DESIGN_ASK[@]}" || rc=$?
    else
      plan_design_since "$PV_PLAN" || :
      opinion_held "$PV_PLAN" "$DESIGN_SUM" "$PUT_KEPT" put_design_ask "${DESIGN_ASK[@]}" || rc=$?
    fi
    case "$rc" in
      2) poker_unwritten "the design's check in the run's log of $PV_PLAN ($HELD_REASON)" "put step2" ;;
      3) die "REFUSED — $HELD_REASON, so nothing was asked. Fix: put the design as it is: session-poker.sh put step2"; exit 1 ;;
    esac
    [ "$HELD_ANSWER" = none ] || plan_design_keep "$PV_PLAN" "$HELD_ID" \
      || say "the design as read could not be kept under the run's record, so the next put asks about the whole of it again."
    say "the design's check: $(put_design_said "$held")"
  }
  put_design_said() {  # <the answer held before> -> which read holds, what it read and how it answered; the facts and the refusal say its words
    local s="read $HELD_READ" of='the whole design'
    [ -n "$HELD_READ" ] || s='an earlier read'
    [ -z "$HELD_FOLLOWS" ] || of="what changed since read $((HELD_READ - 1))"
    s="$s, of $of, "
    case "$HELD_ANSWER" in
      pass) s="${s}passes" ;;
      object) s="${s}objects${HELD_KEPT:+ and is kept over}${HELD_FOLLOWS:+; an earlier objection it does not repeat is closed}" ;;
      *) s="${s}gave no answer: $HELD_REASON" ;;
    esac
    if [ "$HELD_ID" != "$1" ]; then :
    elif [ -n "$PUT_WHOLE" ]; then s="$s; nothing was asked, because a whole read lifts no objection: change the design or keep it with --kept first"
    else s="$s; the design has not changed since, so nothing was asked"; fi
    printf '%s' "$s"
  }
  put_design_ask() {  # <a design's form> <its texts>... -> opinion_ask's answer over the working head's code
    local t h
    h="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || h=HEAD
    bionic_need worktree.sh landing_tree_code && t="$(landing_tree_code "$PV_REPO" "$h")" || { _opinion_said none 'no tree to read the code in'; return; }
    opinion_ask "$1" "$t" "${@:2}"
    landing_tree_free "$t"
  }
  # put_checked <step> <name> <not done> -> exits 1 naming each fault a check finds.
  put_checked() {
    local f
    f="$(plan_step_faults "$1" "$PV_PLAN")" || return 0
    die "REFUSED — $(plan_step_document "$PV_PLAN" "$1") fails a check its approval needs, so $3. Fix: correct each fault below, then put it again: session-poker.sh put $2"$'\n'"$(sed 's/^/  /' <<< "$f")"
    exit 1
  }
  approve_copy_said() {  # <key> <repo> <plan>
    local said
    said="$(OWED_ROOT="$2" OWED_PLAN="$3" owed_question "$1")" || { die "REFUSED — no ask of $1 could be opened in the run's log of $3; nothing is recorded. Fix: make the record directory beside the plan writable, then run again."; exit 2; }
    say "approve — asked: nothing is recorded. $said On their yes, run the same command again."
  }
  poker_verb_plan_amend() {
    local sum g l='|rec=yes' t='Adopt the change to the plan shown above?' parts
    plan_verb_open plan-amend
    amend_read
    # The put's check holds the reason before anything is asked.
    poker_need width.sh bionic_chars plan-amend
    poker_need roots.sh decision_line plan-amend
    parts=("easy=a later change to the plan reverses it" "yes=adopts the change shown above" "no=leaves the plan as approved" "why=$AM_WHY" facts=none)
    REPO_REAL="$PV_REPO" decisions_parts "the change" 1 "bash ${HOOK_DIR}/session-poker.sh plan-amend --why '<reason>'" "$t" yes "${parts[@]}" || exit 1
    for g in "title=$t" "${parts[@]}"; do l="$l|$g"; done
    sum="$(cksum < "$PV_PLAN")"
    diff -u --label approved --label amended "${AM_KEPT:-/dev/null}" "$PV_PLAN"
    # Its own key, not the plan card's: a step's put closes the cards before it, and this one stays open until approve
    # plan records the person's answer to it.
    bionic_need owed.sh owed_approval_answers && OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$(owed_approval_answers amend)" --proposes approve:amend "approval: an amendment of the plan" \
      'Do you approve this change to the plan?' "$sum" >/dev/null 2>&1
    if [ "$(owed_drawn approve:amend "$PV_PLAN" "$PV_REPO" 2>/dev/null)" != "$sum" ]; then
      die "REFUSED — the change could not be asked in the run's log of $PV_PLAN; nothing was asked or adopted. Fix: make the record directory beside the plan writable, then run again: session-poker.sh plan-amend --why '<reason>'"
      exit 2
    fi
    say "plan-amend — the change above is asked as the plan's approval, and nothing is adopted. Show what follows; on the person's yes, typed after this: session-poker.sh approve plan."
    echo; REPO_REAL="$PV_REPO" decision_frame "$(docs_root "$PV_REPO")/record/$(proof_plan_slug "$PV_PLAN")/design-ledger.md" "${OWED_PROMPT%% *}" "$PV_PLAN" "$l"
    exit 0
  }
  # amend_read -> AM_KEPT, AM_FIELDS (what the plan adopts), or exits refused.
  amend_read() {
    local moved rows s l
    if ! proof_approved "$PV_PLAN" step3; then
      die "REFUSED — the run of $PV_PLAN holds no approval of its plan, so there is none to amend; nothing was asked. Fix: the plan is approved first: session-poker.sh approve plan" no
      exit 1  # no lift: the whole plan would be asked as one change
    fi
    { bionic_need owed.sh owed_plan_rows && bionic_need plan-read.sh allowance_amended; } \
        || poker_unloaded "lib/owed.sh or lib/plan-read.sh" plan-amend
    AM_KEPT="$(owed_approved "$PV_PLAN")" || AM_KEPT=""
    if [ -n "$AM_KEPT" ] && cmp -s "$AM_KEPT" "$PV_PLAN"; then
      die "REFUSED — $PV_PLAN is as approved, so there is no change to ask; nothing was asked. Fix: edit the plan first, then run plan-amend." no
      exit 1  # no lift: a change of nothing would be asked
    fi
    rows="$(owed_plan_rows "$PV_PLAN")" || rows=""
    # The change meets the plan card's own check before it is asked or adopted: a fault in a row it adds or changes,
    # or one the approved plan did not show, refuses it; one the approved plan showed was judged at its approval.
    if ! l="$(units_runnable "$PV_PLAN")"; then
      moved=""; [ -z "$AM_KEPT" ] || moved="$(units_runnable_of "$PV_PLAN" "$AM_KEPT")"
      l="$(printf '%s\n' "$l" | units_judged "$(printf '%s\n' "$rows" | awk -F'\t' '$2 == "added" || $2 == "changed" { printf "%s%s", (n++ ? "," : ""), $1 }')" "$moved")"
      if case "$l" in refuse*|*$'\n'refuse*) true ;; *) false ;; esac; then
        die "REFUSED — the changed plan cannot run, so nothing was asked or adopted. Fix: correct each fault below, then run plan-amend again:"$'\n'"$(sed -n 's/^refuse\t//p' <<< "$l")"
        exit 1
      fi
      printf '%s\n' "$l" | sed -n 's/^note\t//p' | while IFS= read -r s; do say "note — the approved plan already shows this, so it is not refused: $s"; done
    fi
    AM_FIELDS=(); l="$(allowance_amended "$PV_PLAN" "${AM_KEPT:-/dev/null}")"
    moved="$(printf '%s\n' "$l" | awk -F'\t' '$1 == "moved" && index($2, "starts-raise ") == 1 { c = substr($2, 14)
      printf "REFUSED — the change moves %s from %s to %s, a ceiling the approved plan states, and no verb moves a stated ceiling within the run: %s'"'"'s starts come back under %s, or the next run'"'"'s plan states the new ceiling at its approval. Nothing was asked. Fix: put starts-raise: %s %s back as approved.\n", $2, $3, $4, c, $3, c, $3; next }
      $1 == "moved" { printf "REFUSED — the change moves %s from %s to %s, an allowance the approved plan states, and an allowance moves only by the person, with the raise verb: session-poker.sh approve raise %s --to <n> --adds <minutes>. Nothing was asked. Fix: put %s back as approved.\n", $2, $3, $4, $2, $2 }')"
    if [ -n "$moved" ]; then printf '%s\n' "$moved" | while IFS= read -r s; do die "$s"; done; exit 1; fi
    l="$(printf '%s\n' "$l" | awk -F'\t' '$1 == "added" { printf "%s%s", (n++ ? "," : ""), $2 }')"
    for s in added changed dropped; do
      s="$s=$(printf '%s\n' "$rows" | awk -F'\t' -v s="$s" '$2 == s { printf "%s%s", (n++ ? "," : ""), $1 }')"
      [ -z "${s#*=}" ] || AM_FIELDS+=("$s")
    done
    [ -z "$l" ] || AM_FIELDS+=("allowances=$l")
  }
  approval_keep() { bionic_need owed.sh owed_approved_keep && owed_approved_keep "$@"; }
  approve_done() { say "approve — $AP_NAME: already done: the run of $PV_PLAN holds it, its document unchanged; nothing was appended."; exit 0; }
  over_only() {  # <word> [red] -> exit 1 for a bad result, which no word of the lead's alone releases over
    case "$1${2:-}" in whole|timed|*red) ;; *) return 0 ;; esac
    die "REFUSED — a bad result ($1) is released over by a decision alone, which shows it with the version and takes the person's yes at Claude Code's prompt; nothing is written. Fix: bash ${HOOK_DIR}/session-poker.sh $OWED_OVER" no
    exit 1  # no lift: the bad results would go unshown
  }
  approve_lines() {
    # Whether an approval already stands is judged on a fill no older than the log (lib/proof.sh `_PROOF_FRESH`).
    local _PROOF_FRESH=1
    AP_REPLY="$(poker_one_line "$AP_REPLY")"
    approval_one_field "$AP_REPLY" "$AP_WHY"
    plan_verb_open approve
    [ -z "${AP_RAISE:-}" ] || { raise_lines; return; }
    over_only "$AP_NAME"
    approval_who
    [ -z "${AP_UNDO:-}" ] || approve_undo
    AP_KEY="$AP_NAME"; AP_HEAD=""; AP_AT=""; AP_ST=""; AP_STF=(); AP_AMEND=""; AP_CHANGE=""; AM_FIELDS=()
    case "$AP_NAME" in standing.[1-9]*)
      AP_ST="$(owed_standing_asked "${AP_NAME#standing.}" "$PV_PLAN" "$PV_REPO")" \
        || { die "REFUSED — no ask of $AP_NAME is open. Fix: session-poker.sh standing give <scope> or lift <n>." no; exit 1; }  # no lift: the yes would name nothing it covers
      IFS=" " read -ra AP_STF <<< "$AP_ST" ;;
    esac
    if [ "$AP_NAME" = size-room ]; then
      proof_room_standing "$PV_PLAN" size-room; AP_RC=$?
      [ "$AP_RC" -ne 2 ] || poker_fold_unread "approve size-room"
      [ "$AP_RC" -ne 0 ] || { die "$PROOF_ROOM_WORDS"; exit 1; }
    fi
    AP_CELLS="$(_proof_ask "$PV_PLAN" reader_cells "$PV_PLAN" 2>/dev/null)"; AP_RC=$?
    if [ "$AP_RC" -gt 1 ]; then
      poker_fold_unread "approve $AP_NAME"
    fi
    AP_TIER="$(printf '%s\n' "$AP_CELLS" | awk -F'\037' -v c="$AP_NAME" '$1 == c { print ($4 == "" ? "-" : $4); exit }')"
    if [ "$AP_NAME" = plan ]; then
      AP_KEY=step3
      if proof_approved "$PV_PLAN" step3; then
        AP_AMEND="$(owed_drawn approve:amend "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
        if [ -z "$AP_AMEND" ]; then
          AM_KEPT="$(owed_approved "$PV_PLAN")" || AM_KEPT=""
          if [ -n "$AM_KEPT" ]; then ! cmp -s "$AM_KEPT" "$PV_PLAN" || approve_done; else plan_step_changed "$PV_PLAN" 3 || approve_done; fi
          die "REFUSED — the plan changed since its approval, and a change is approved only as an amendment; nothing was appended. Fix: show it by session-poker.sh plan-amend --why '<reason>', and approve it here on the person's words typed after it."
          exit 1
        fi
        amend_read
      fi
      AP_AT="$(owed_now 2>/dev/null)" || AP_AT=""
    elif [ "$AP_NAME" = step0 ] || [ "$AP_NAME" = step1 ] || [ "$AP_NAME" = step2 ]; then
      ! proof_approved "$PV_PLAN" "$AP_NAME" || plan_step_changed "$PV_PLAN" "${AP_NAME#step}" || approve_done
      poker_need owed.sh owed_document_changed "approve $AP_NAME"
      ! owed_document_changed "$PV_PLAN" "${AP_NAME#step}" || AP_CHANGE=yes
      AP_AT="$(owed_now 2>/dev/null)" || AP_AT=""
    elif [ -n "$AP_ST" ]; then :
    elif [ -n "$AP_TIER" ]; then
      if [ "$AP_TIER" != T4 ]; then
        die "REFUSED — $AP_NAME is a $AP_TIER criterion, and only a T4 criterion's check is the user's own to confirm; the auditor or a waiver rules it. Nothing was appended."
        exit 1
      fi
    else
      AP_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO" 2>/dev/null)" || AP_HEAD=""
      case "$AP_HEAD" in *[!0-9a-f]*|'') AP_HEAD="" ;; esac
      case "$AP_NAME" in copy:*) AP_READ="$AP_NAME" ;; *)
        AP_READ="$(units_approval_names "$PV_PLAN" | /usr/bin/grep -v '^plan$' | tr '\n' ' ' | sed 's/ $//')" ;;
      esac
      case " $AP_READ " in
        *" $AP_NAME "*) : ;;
        *)
          die "REFUSED — no row in $PV_PLAN reads approval:$AP_NAME, so recording it would satisfy nothing; the rows read: ${AP_READ:-(no named approval)}. Approve one of those names exactly; nothing was appended."
          exit 1 ;;
      esac
      if proof_approved "$PV_PLAN" "$AP_NAME"; then
        AP_WAS="$(proof_approved_head "$PV_PLAN" "$AP_NAME" 2>/dev/null)" || AP_WAS=""
        if [ -z "$AP_HEAD" ] || [ "$AP_WAS" = "$AP_HEAD" ]; then
          die "REFUSED — the run of $PV_PLAN already holds the approval $AP_NAME. An approval is recorded once at a head, and ${AP_HEAD:+the working head ${AP_HEAD:0:12} is the one it names}${AP_HEAD:-the plan names no working-branch head to give it again at}; nothing was appended."
          exit 1
        fi
      fi
    fi
    # Read last, so a name or state refused is refused for that; the ask is closed only once the act is written.
    AP_D=""; AP_ASK="approve:$AP_KEY"; [ -z "$AP_TIER" ] || AP_ASK="row:$AP_NAME"
    case "$AP_NAME" in D[1-9]*) case "${AP_NAME#D}" in *[!0-9]*) ;; *) AP_D=yes ;; esac ;; esac
    AP_RK="$AP_ASK"; [ -z "$AP_D" ] || AP_RK="decide:$AP_NAME"; [ -z "$AP_AMEND" ] || AP_RK=approve:amend; [ -z "$AP_CHANGE" ] || AP_RK="$AP_ASK.amend"
    if [ -n "$AP_D" ]; then [ -n "${AP_OPT:-}" ] || { die "REFUSED — a decision is approved on the person's option: session-poker.sh approve $AP_NAME --option <k>; a yes or no one by decisions rule $AP_NAME --yes|--no. Nothing was appended." no; exit 1; }; AP_REPLY="$AP_OPT"  # no lift: no option is named
    else AP_N="$AP_NUM"; fi
    AP_REPLY="$(log_text "$AP_REPLY")"; AP_WHY="$(log_text "$AP_WHY")"
    # A step's or amendment's ask holds its document's sum as put: changed since, or failing a check, it is refused.
    AP_SUM=""; AP_NOW=""; AP_DOC=""; AP_DSUM=""
    case "$AP_NAME" in standing.*) ;; *) [ -n "$AP_D" ] || owed_answers_of "$AP_RK" "$PV_PLAN" "$PV_REPO" >/dev/null 2>&1 || approve_unasked ;; esac
    case "$AP_NAME" in plan|step[012]) AP_SUM="$(owed_drawn "$AP_RK" "$PV_PLAN" "$PV_REPO" 2>/dev/null)"; AP_NOW="$(cksum < "$PV_PLAN")"
      AP_DOC="$(plan_step_document "$PV_PLAN" "${AP_KEY#step}")"; AP_DSUM="$(cksum < "${AP_DOC:-$PV_PLAN}")" ;; esac
    [ "$AP_DOC" != "$PV_PLAN" ] || AP_DOC=""
    [ -z "$AP_CHANGE" ] || AP_NOW="$PLAN_STEP_SUM"
    if [ -n "$AP_SUM$AP_CHANGE" ] && [ "$AP_DSUM" != "$AP_SUM" ]; then
      if [ -n "$AP_AMEND" ]; then die "REFUSED — the plan changed since plan-amend showed its change; nothing was appended. Show it again (session-poker.sh plan-amend --why '<reason>') and ask again." no
      else die "REFUSED — ${AP_DOC:-the plan} changed since it was put; nothing was appended. Put it again (session-poker.sh put $AP_NAME) and ask again." no; fi
      exit 1  # no lift: the yes was to another text
    fi
    case "$AP_NAME" in plan|step[012]) [ -n "$AP_AMEND" ] || { poker_need plan-read.sh plan_step_faults "approve $AP_NAME"; put_checked "${AP_KEY#step}" "$AP_NAME" "nothing was appended"; } ;; esac
    AP_FIRST=""
    if [ -n "$AP_AMEND" ] && bionic_need time.sh epoch_iso && AP_FIRST="$(proof_facts_at "$PV_PLAN" >/dev/null 2>&1 && owed_approved_ready step3)"; then
      AP_FIRST="$(epoch_iso "$AP_FIRST")" || AP_FIRST=""
    else AP_FIRST=""; fi
    # One act: the ruling and the plan's text first; either refused writes no approval. The ruling writes a decision's
    # approval with it; one ruled already (3) has its approval written here, alone.
    AP_RC=-; AP_RULED=""
    if [ -n "$AP_D" ]; then
      AP_RULED="$(decisions_rule "$PV_PLAN" "$PV_REPO" "$AP_NAME" "$AP_REPLY" 2>&1)"; AP_RC=$?
      case "$AP_RC" in 0|3) ;; *) AP_RULED="${AP_RULED#poker: }"
        AP_FIX="name an option its ask states: session-poker.sh approve $AP_NAME --option <k>"
        case "$AP_RULED" in *"Fix: "*) AP_FIX="${AP_RULED#*Fix: }" ;; esac
        die "REFUSED — the ruling of $AP_NAME is refused, so its approval is not written either: ${AP_RULED%% Fix:*} Fix: $AP_FIX" no
        exit 1 ;;  # no lift: the approval would stand with no ruling
      esac
    fi
    case "$AP_NAME" in plan|step[012]) { [ -n "$AP_CHANGE" ] || approval_keep "$PV_PLAN" "$AP_NOW" approving; } \
        && { [ -z "$AP_DOC" ] || owed_document_keep "$PV_PLAN" "$AP_DOC" "$AP_DSUM"; } || {
      die "REFUSED — the text of ${AP_DOC:-$PV_PLAN} could not be kept as approved, so its approval $AP_NAME is not written; nothing was appended. Fix: make the seal home of the repository's git directory writable, then run again: session-poker.sh approve $AP_NAME"
      exit 2; } ;; esac
    if [ "$AP_RC" = 0 ]; then :
    elif { [ -n "$AP_AMEND" ] && ! proof_approval_cancel "$PV_PLAN" step3 "by=$AP_WHO" "said=$AP_REPLY" via=amend; } \
       || ! LOG_AT="$AP_AT" proof_approval_event "$PV_PLAN" "$AP_KEY" "by=$AP_WHO" ${AP_HEAD:+"head=$AP_HEAD"} ${AP_STF[@]+"${AP_STF[@]}"} ${AP_REPLY:+"said=$AP_REPLY"} ${AP_NUM:+"n=$AP_N"} ${AP_NOW:+"sum=$AP_NOW"} ${AP_DOC:+"doc=$AP_DSUM"} \
         ${AP_AMEND:+via=amend} ${AP_CHANGE:+via=amend} ${AP_FIRST:+"first=$AP_FIRST"} ${AM_FIELDS[@]+"${AM_FIELDS[@]}"} ${AP_WHY:+"why=$AP_WHY"}; then
      poker_unwritten "the approval $AP_NAME in the run's log of $PV_PLAN (make the record directory beside the plan writable${AP_D:+; its ruling stands in the design ledger})" "approve $AP_NAME"
    fi
    case "$AP_NAME$AP_CHANGE" in plan|step[012]) poker_then approval_keep "$PV_PLAN" "$AP_NOW" ;; esac
    case "$AP_NAME" in
      plan)
        poker_owed_close "$PV_REPO" "approve:plan" "approve"
        if declare -F owed_close >/dev/null 2>&1; then
          AP_KS="approve:step0 approve:step1 approve:step2 approve:step3"; [ -z "$AP_AMEND" ] || AP_KS=approve:amend
          for AP_K in $AP_KS; do
            OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$AP_K" "approve plan" "${AP_AT:-}" >/dev/null 2>&1
          done
        fi
        [ -z "$AP_AMEND" ] || { say "approve — plan: the change plan-amend showed is adopted by $AP_WHO: the approval before it is cancelled, and one made by the amendment, naming the sum of the amended text, appended to the run's log of $PV_PLAN, so every reader of the approved plan reads that text."; exit 0; }
        say "approve — plan: approved by $AP_WHO, appended to the run's log of $PV_PLAN, which is unchanged. The commit gate reads it from Step 4."
        poker_undo "session-poker.sh approve" "<name>=plan"; exit 0 ;;
      step[012])
        if declare -F owed_close >/dev/null 2>&1; then
          for AP_K in "$AP_ASK" ${AP_CHANGE:+"$AP_RK"}; do OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$AP_K" "approve $AP_NAME" "${AP_AT:-}" >/dev/null 2>&1; done
        fi
        say "approve — $AP_NAME: ${AP_CHANGE:+the change to $AP_DOC is }approved by $AP_WHO, appended to the run's log of $PV_PLAN, which is unchanged. The commit gate reads it at Step $(( ${AP_NAME#step} + 1 ))."
        poker_undo "session-poker.sh approve" "<name>=$AP_NAME"; exit 0 ;;
    esac
    # A decision's own ask the ruling closed.
    [ "$AP_RK" = "$AP_ASK" ] || [ -n "$AP_D" ] || poker_owed_close "$PV_REPO" "$AP_RK" "approve"
    poker_owed_close "$PV_REPO" "$AP_ASK" "approve"
    say "approve — $AP_NAME: approved by $AP_WHO, appended to the run's log of $PV_PLAN, which is unchanged."
    poker_undo "session-poker.sh approve" "<name>=$AP_NAME"
    case "$AP_RC" in
      -) : ;;
      0) printf '%s\n' "$AP_RULED" ;;
      3) say "approve — $AP_NAME: the design ledger already rules it; that ruling stands beside the approval." ;;
    esac
    exit 0
  }

  # approve_undo: the standing approval of AP_NAME cancelled, its way back the approval again.
  approve_undo() {
    local k="$AP_NAME"; [ "$k" != plan ] || k=step3
    proof_approved "$PV_PLAN" "$k" || { die "REFUSED — the run of $PV_PLAN holds no approval $AP_NAME to take back; nothing was appended. Fix: the approvals it holds are read by session-poker.sh sitrep." no; exit 1; }  # no lift: nothing stands to take back
    proof_approval_cancel "$PV_PLAN" "$k" "by=$AP_WHO" || poker_unwritten "the cancel of $AP_NAME in the run's log of $PV_PLAN" "approve $AP_NAME --undo"
    say "approve — $AP_NAME: taken back by $AP_WHO, one cancel in the run's log of $PV_PLAN."
    say "approve — undo: bash ${HOOK_DIR}/session-poker.sh approve $AP_NAME"
    exit 0
  }
  # A raise is the person's, so its number is theirs. An overrun's raise closes its budget's ask, `budget:<b>`. A
  # script runs this verb too, so live-spend is written after the asking call alone (lib/acts.sh `acts_ran`).
  raise_lines() {
    local adds=" --adds <minutes>" rc=0
    [ "$AP_RAISE" != live-spend ] || adds=""
    bionic_need plan-read.sh allowance_over && allowance_over "$PV_PLAN" "$AP_RAISE" "$AP_NUM" || rc=$?
    case "$rc" in 0) ;; 2)
      die "REFUSED — $(budget_unkept "$PV_PLAN" "no allowance is read" "nothing was appended") Fix: $BUDGET_WAY_BACK" no
      exit 1 ;; 3)  # no lift: the value to raise from is not known
      die "REFUSED — $AP_NUM is not above the value of $AP_RAISE, $ALLOWANCE_N; nothing was appended. Fix: session-poker.sh approve raise $AP_RAISE --to <a number above it>$adds"
      exit 1 ;; *)
      die "REFUSED — the approved plan of $PV_PLAN states no $AP_RAISE to raise. Nothing was appended. needs: the person — an allowance the plan lacks is theirs to add, or size-room theirs to approve first." no
      exit 1 ;; esac  # no lift: there is no value to raise from
    approval_who
    if [ "$AP_RAISE" = live-spend ]; then
      say "approve raise — live-spend: $ALLOWANCE_N to $AP_NUM stands once this call returns, if its command names that figure; this verb wrote nothing."
      exit 0
    fi
    allowance_raise "$PV_PLAN" "$AP_RAISE" "$ALLOWANCE_N" "$AP_NUM" "$AP_ADDS" "$AP_WHO" "approve raise $AP_RAISE --to $AP_NUM" \
      || poker_unwritten "the raise of $AP_RAISE in the run's log of $PV_PLAN (make the record directory beside the plan writable)" "approve raise $AP_RAISE --to $AP_NUM --adds $AP_ADDS"
    case "$AP_RAISE" in overrun-?*) proof_owed close "budget:${AP_RAISE#overrun-}" "raise $AP_RAISE" ;; passes) proof_owed close budget:passes "raise passes" ;; esac
    say "approve raise — $AP_RAISE: $ALLOWANCE_N to $AP_NUM, raised by $AP_WHO, appended to the run's log of $PV_PLAN."
    exit 0
  }

  poker_verb_override() {
    local f="the plan's header" at
    plan_verb_open override
    poker_need plan-read.sh plan_override_lines "override $OV_SET"
    approval_who
    [ "$OV_SET" != design ] || f="the spec's header"
    if [ -n "$OV_UNDO" ]; then
      poker_need reader.sh _reader_of "override $OV_SET --undo"
      [ -n "$(_reader_of "$PV_PLAN" override setting "$OV_SET")" ] \
        || { die "REFUSED — the run of $PV_PLAN holds no override of $OV_SET to take back; nothing was appended. Fix: a line for $OV_SET stands only beside an event, so take it out, or record the person's choice with session-poker.sh override $OV_SET <value>." no; exit 1; }  # no lift: nothing stands to take back
      units_cancel "$PV_PLAN" override "setting=$OV_SET" "by=$AP_WHO" || poker_unwritten "the cancel of the override of $OV_SET in the run's log of $PV_PLAN" "override $OV_SET --undo"
      say "override — $OV_SET: taken back by $AP_WHO, one cancel in the run's log of $PV_PLAN. Take its lines out of $f: the plan's shape refuses them now."
      exit 0
    fi
    at="$(iso_now)"
    LOG_AT="$at" line_event "$PV_PLAN" override "setting=$OV_SET" "value=$OV_VAL" "by=$AP_WHO" \
      || poker_unwritten "the override in the run's log of $PV_PLAN" "override $OV_SET $OV_VAL"
    say "override — $OV_SET: $OV_VAL, recorded on $AP_WHO's word, one event in the run's log of $PV_PLAN. Put these lines in $f, in place of any it holds for $OV_SET:"
    plan_override_lines "$OV_SET" "$OV_VAL" "$AP_WHO" "$at"
    poker_undo "session-poker.sh override" "<setting>=$OV_SET"
    exit 0
  }

  # bypass: one hand event, `what=bypass act=<what was done> why=<reason>`, in the bound open run's log.
  poker_verb_bypass() {
    poker_needs_open_run "to record it in"
    poker_hand bypass "$BY_WHY" "act=$BY_ACT" 2>/dev/null || poker_unwritten "the bypass in the run's log" "bypass with the same arguments" 1
    say "bypass — $(clean "$BY_ACT"): one hand event in the run's log."
    exit 0
  }
  # lift: one hand event of the key at the working head, and the session's file that says it is unused (lib/acts.sh, A LIFT).
  poker_verb_lift() {
    local h
    poker_needs_open_run "to record it in"
    lift_words "$POKER_RUN_PLAN" "$LF_KEY" && acts_shown "$POKER_RUN_PLAN" object "$LF_KEY" || { die "REFUSED — Claude Code's prompt did not show the person this lift, so no yes to it is known; nothing is lifted. Fix: run the refused act again, then its last line, alone"; exit 1; }
    h="$(line_head "$POKER_RUN_PLAN" 2>/dev/null)" && [ -n "$h" ] || { die "REFUSED — the run's working branch names no commit here, so nothing is lifted. Fix: bind the run in its own repository: session-poker.sh bind <plan>"; exit 1; }
    poker_hand lift "yes at Claude Code's prompt to: $LIFT_WORDS" "act=$LF_KEY" "head=$h" 2>/dev/null && printf '%s\n' "$h" > "$_LIFT_F" \
      || poker_unwritten "the lift in the run's log" "lift $LF_KEY" 1
    say "lift — $LF_KEY: its act goes through once at ${h:0:8}. Run it again now."
    exit 0
  }

  # measure-again: the pairs a red timed run is owed, started by the follower (lib/follow.sh `follow_again`), which alone writes
  # what they read. 1 where none is started, with why.
  poker_verb_measure_again() {
    local o
    poker_needs_open_run "whose timed run to measure again"
    poker_need follow.sh follow_again measure-again
    o="$(follow_again "$POKER_RUN_PLAN")" || { die "measure-again — nothing was started: $o"; exit 1; }
    say "measure-again — $o"
    exit 0
  }

  # end: one abandon event in the bound open run's log, and reopen cancels it, so ending asks nothing.
  poker_verb_end() {
    poker_needs_open_run "to end"
    line_event "$POKER_RUN_PLAN" abandon "by=$(session_id 2>/dev/null || echo -)" || poker_unwritten "the end in the run's log" end
    bionic_need log.sh log_publish && log_publish "$POKER_RUN_PLAN" \
      || { die "end — the run is ended; its log stays in the home and reads through reader.sh <plan> log: the copy to the record failed"; exit 1; }
    say "end — the run of $POKER_RUN_PLAN is ended. undo: bash $HOOK_DIR/session-poker.sh reopen"
    exit 0
  }
  # reopen: each standing end of the session's run cancelled with its own fields, so the run reads as it did before.
  poker_verb_reopen() {
    local plan sid f n=0
    sid="$(session_id 2>/dev/null)" || sid=""
    plan="$(session_plan "${REPO_REAL:-$(project_root "$PWD")}" "$sid" 2>/dev/null)" || plan=""
    f="$( [ -f "$plan" ] && sitrep_facts "$plan" abandon)" || f=""
    if [ -z "$f" ]; then
      die "REFUSED — this session's run ${plan:-(none bound)} is not ended, so there is nothing to reopen; nothing was written. Fix: bind the ended run: bash $HOOK_DIR/session-poker.sh bind <its plan>" no
      exit 1  # no lift: no end stands to cancel
    fi
    while IFS= read -r f; do
      f="${f#run/v1|ev=abandon|}"; f="${f%|at=*}"
      IFS='|' read -ra AP_STF <<< "$f"
      units_cancel "$plan" abandon "${AP_STF[@]}" || poker_unwritten "the reopen in the run's log of $plan" reopen
      n=$((n + 1))
    done <<< "$(sitrep_facts "$plan" abandon)"
    # The fold mends the keys file the end moved, so every per-call check reads the run open too.
    [ "$(proof_step_held "$plan" 2>/dev/null | sed -n 's/^state=//p')" = open ] \
      || { die "REFUSED — $n end(s) of $plan are cancelled and the run still does not read open. Run again: bash $HOOK_DIR/session-poker.sh reopen"; exit 2; }
    say "reopen — the run of $plan is open again. undo: bash $HOOK_DIR/session-poker.sh end"
    exit 0
  }

  # instruct: one instruct event in the bound open run's log, read by lib/reader.sh `reader_q_instructions`: given (the
  # next I<n>, its words), lifted, or disposed to its home. Given, lifted or filed in the person's file, it is signed by
  # the orchestrator unless IN_BY is empty, the person's (`poker_note`): only their words make a row ordered.
  poker_verb_instruct() {
    local plan all n
    poker_needs_open_run "to hold the instruction"
    plan="$POKER_RUN_PLAN"
    if ! { bionic_need reader.sh reader_q_instructions && bionic_need line.sh line_event \
        && all="$(reader_q_instructions "$plan" all)"; }; then
      poker_unread "the run's instructions, through lib/reader.sh," "instruct with the same arguments"
    fi
    if [ "$IN_ACT" = given ]; then
      n="$(printf '%s\n' "$all" | awk -F'|' "$_READER_AWK"'{ v = substr(line_kv("id"), 2) + 0; if (v > m) m = v } END { print m + 1 }')"
      IN_ID="I$n"
    else
      n="$(reader_q_instructions "$plan" "$([ "$IN_ACT" = disposed ] && echo undisposed)")"
      case "$n" in *"|id=$IN_ID|"*) ;; *)
        die "REFUSED — $IN_ID is no instruction standing$([ "$IN_ACT" = disposed ] && echo ' with no home') in the run of $plan; nothing was written. Fix: name one that stands, as resume lists them." no
        exit 1 ;;  # no lift: no instruction has that id
      esac
    fi
    PK_FIELDS=(); PK_UNDO=""
    if [ -n "$IN_SAID" ]; then
      case "$IN_ACT" in
        given) poker_note "$plan" "instruct lift $IN_ID" "$IN_BY"; PK_FIELDS=("said=$(log_text "$IN_WORDS")" "${PK_FIELDS[@]}") ;;
        lifted) poker_note "$plan" "instruct <words>, a new instruction" "$IN_BY" ;;
        *) poker_note "$plan" "none: a home stands; instruct <words> gives a new instruction" "$IN_BY" ;;
      esac
    fi
    if ! line_event "$plan" instruct "act=$IN_ACT" "id=$IN_ID" ${IN_TO:+"to=$IN_TO"} ${IN_REF:+"ref=$IN_REF"} \
        ${PK_FIELDS[@]+"${PK_FIELDS[@]}"}; then
      poker_unwritten "the instruction in the run's log of $plan" "instruct with the same arguments"
    fi
    case "$IN_ACT" in
      given) say "instruct — $IN_ID given by ${IN_BY:-the person}; every agent started from now on is handed it, and the close holds until it has a home." ;;
      lifted) say "instruct — $IN_ID lifted; no agent started from now on is handed it." ;;
      *) say "instruct — $IN_ID disposed to its home: $IN_TO${IN_REF:+ $IN_REF}." ;;
    esac
    poker_undo_say
    exit 0
  }

  # An early yes names each approval and the rows that wait on it, each at the sum of its text, and covers those
  # alone: a pattern would cover a name added later, and a budget no ask at all, so both are refused. A ruling is the
  # person's words and covers nothing by itself, so it asks nothing. No bionic command records a permission without
  # their yes: the hook after a call records what it asked. A script run as the same user can still write the event
  # through the library, or hand the hook a false report.
  poker_verb_standing() {
    local n="$SG_ARG" scope="" names covers="" asked="" title k rows t w act
    plan_verb_open standing
    if [ "$SG_ACT" = list ]; then
      t="$(sitrep_standing "$PV_PLAN")" || poker_unread "the run's log" standing
      if [ -n "$t" ]; then printf '%s\n' "$t"; else say "standing — none stands."; fi
      exit 0
    fi
    if [ "$SG_ACT" != lift ]; then
      bionic_need proof.sh proof_standing_next && n="$(proof_standing_next "$PV_PLAN")" || poker_unread "the run's log" "standing $SG_ACT with the same words"
    fi
    if [ "$SG_ACT" = permit ]; then
      BIONIC_ROOT="$PV_REPO"; bionic_need acts.sh acts_permit; acts_screen "" || :
      acts_permit ${SG_OPS[@]+"${SG_OPS[@]}"} || { die "REFUSED — $ACTS_P_WHY. Nothing was recorded. Fix: session-poker.sh standing permit with that mended." no; exit 1; }  # no lift: the hook that records it refused the same words
      say "standing — recorded once this call returns, unless a script ran it: session-poker.sh standing lists its <n>, and BIONIC_RULING=standing.<n> before that act alone, from $PV_REPO, runs it with no prompt."
      exit 0
    fi
    if [ "$SG_ACT" = rule ]; then
      proof_standing "$PV_PLAN" "$PV_REPO" "$n" scope=ruling "said=$(log_text "$SG_ARG")" || {
        [ -z "$PERSON_SAID" ] || { die "$PERSON_SAID"; exit 1; }
        poker_unwritten "the words in the run's log" "standing rule with the same words"; }
      say "standing — standing.$n recorded, given by $PERSON_NAME; it stands until lifted or the run ends."
      poker_undo "session-poker.sh standing" "<n>=$n"
      exit 0
    fi
    if [ "$SG_ACT" = give ]; then
      case "$SG_ARG" in
        budget:*) die "REFUSED — an early yes covers named approvals, never a budget: $SG_ARG. Fix: session-poker.sh standing give approval:<name>[,<name>…]." no; exit 1 ;;  # no lift: it names no approval
        approval:?*) names="${SG_ARG#approval:}" ;;
        *) usage "standing give takes approval:<name>[,<name>…]." ;;
      esac
      case ",$names," in *[!A-Za-z0-9._,-]*|*,,*|*,[!A-Za-z0-9]*)
        die "REFUSED — $SG_ARG is a pattern, and an early yes covers only the approvals it names. Fix: name each, as approval:deploy-db,deploy-web." no; exit 1 ;;  # no lift: it names no approval
      esac
      rows="$(owed_waiting "$PV_PLAN")" || poker_unread "the Tasks table of $PV_PLAN" "standing give $SG_ARG"
      IFS=, read -ra w <<< "$names"
      for k in "${w[@]}"; do
        case ",$scope," in *",$k,"*) continue ;; esac
        if act="$(owed_never_covered "approve:$k")"; then
          die "REFUSED — approval:$k reaches $act; needs: the person — always theirs." no; exit 1  # no lift: an act no undo restores keeps its own prompt
        fi
        t="$(printf '%s\n' "$rows" | awk -F'\t' -v k="$k" '$1 == k { r[++n] = $2 }
          END { for (i = 1; i <= n; i++) printf "%s%s", (i == 1 ? "" : i == n ? " and " : ", "), r[i]; if (n) printf " %s", (n == 1 ? "waits" : "wait") }')"
        [ -n "$t" ] || { die "REFUSED — no row of the plan waits on approval:$k, so an early yes of it would cover nothing; nothing was asked. Fix: name an approval a row's deps cell reads." no; exit 1; }  # no lift: the yes would cover nothing
        covers="$covers$(printf '%s\n' "$rows" | awk -F'\t' -v k="$k" '$1 == k { printf ",%s:%s:%s", $1, $2, $3 }')"
        scope="${scope:+$scope,}$k"; asked="${asked:+$asked, and }approval $k, which $t on"
      done
      scope="approval:$scope"; title="$scope ${covers#,}"
      asked="give standing.$n: $asked, until lifted or the run ends? A row added or changed after it is asked about again."
    else
      IFS=$'\t' read -r _ scope _ w _ <<< "$(owed_standing "$PV_PLAN" | awk -F'\t' -v k="standing.$n" '$1 == k')"
      [ -n "$scope" ] || { die "REFUSED — standing.$n does not stand. Fix: session-poker.sh standing lift <n> of one that does." no; exit 1; }  # no lift: nothing stands to lift
      title="$scope"; asked="lift standing.$n: $scope is asked about again from now on?"
      [ "$scope" != ruling ] || asked="lift standing.$n, the ruling: $w?"
    fi
    bionic_need owed.sh owed_approval_answers && OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$(owed_approval_answers "standing.$n")" "approve:standing.$n" "$SG_ACT standing.$n: $title" \
      "$asked" \
      || poker_unwritten "the ask in the run's log" "standing $SG_ACT $SG_ARG"
    say "standing — ask the person: $OWED_PROMPT Record: session-poker.sh approve standing.$n"
    exit 0
  }

  # proof-add: one `proof` event, `kind= head= evidence=`, whose shape and reader are lib/proof.sh's; what is unproved
  # is the change since its head. The head is the one the evidence attests, held to the working branch's ref, never an
  # operand. The plan is never written.
  # pf_append -> the proof (PF_EV) appended once nothing can refuse, the pending proof cleared; 1 when it could not be.
  pf_append() {
    if ! proof_event "$PV_PLAN" "${PF_EV[@]}"; then
      poker_unwritten "the ${PF_EV[0]#kind=} proof in the run's log of $PV_PLAN" "proof-add with the same arguments"
    fi
    proof_pending
  }
  poker_verb_proof_add() {
    if ! bionic_need proof.sh proof_last \
       || ! declare -F proof_event >/dev/null 2>&1; then
      poker_unloaded "lib/proof.sh" "proof-add with the same arguments"
    fi
    # INHERITED: a suite the floor's whole run left red that is also red at `base-sha:` is debt the run inherited. The
    # verb runs it in a scratch tree at the base (tests/run.sh --only, else the suite file), keeps the log in the
    # record, removes the tree and its branch, and on red writes
    #
    #     proof kind=inherited head=<the floor's head> evidence=record/<wave>/<log> suite=<suite> base=<base>
    #
    # so the judge owes the floor nothing for it. Green at the base is a regression, refused. Only a suite the floor's
    # proof line owes can be inherited.
    if [ "$PF_KIND" = inherited ]; then
      PF_SUITE="$(proof_test_id "$PF_EVID")"
      plan_verb_open proof-add
      PF_FHEAD="$(proof_last "$PV_PLAN" regression)"
      if [ -z "$PF_FHEAD" ]; then
        die "REFUSED — $PV_PLAN carries no regression proof, so no whole run says $PF_SUITE is red at the head; run the regression and proof-add regression first. The plan is unchanged." no
        exit 1  # no lift: there is no head to record the debt at
      fi
      PF_OWED="$(_proof_last_read "$PV_PLAN" regression owed)"
      case ",$PF_OWED," in
        *",$PF_SUITE,"*) : ;;
        *)
          die "REFUSED — $PF_SUITE is not red in the regression's whole run (the proof at ${PF_FHEAD:0:12} owes ${PF_OWED:-nothing}); only a suite that run left red can be inherited debt. The plan is unchanged."
          exit 1 ;;
      esac
      PF_BASE="$(proof_plan_base "$PV_PLAN" "$PV_REPO")"; PF_BASEH=""
      proof_base_id "$PF_BASE" && PF_BASEH="$(git -C "$PV_REPO" rev-parse --verify -q "${PF_BASE}^{commit}" 2>/dev/null)"
      if [ -z "$PF_BASEH" ]; then
        die "REFUSED — $PV_PLAN names no base-sha: that is a commit here${PF_BASE:+ (it says $(clean "$PF_BASE"))}, so there is no base to run $PF_SUITE at; add base-sha: <the commit the work started from>. The plan is unchanged." no
        exit 1  # no lift: there is no commit to run it at
      fi
      PF_RECD="$(proof_debt_record "$PV_PLAN" "$PV_REPO" 2>/dev/null)"; PF_RECD="${PF_RECD%/*}"
      PF_DOCS="$(cd "$(docs_root "$PV_REPO")" 2>/dev/null && pwd -P)"
      case "$PF_RECD" in
        "$PF_DOCS"/record/?*) : ;;
        *) die "REFUSED — the plan's record directory cannot be resolved under $PF_DOCS/record/; the plan is unchanged."; exit 2 ;;
      esac
      mkdir -p "$PF_RECD" 2>/dev/null
      poker_need line.sh _line_suite_path "proof-add inherited with the same arguments"
      PF_PATH="$(_line_suite_path "$PF_SUITE")"; PF_FLAT="${PF_SUITE#./}"; PF_FLAT="${PF_FLAT//\//-}"
      # Two paths can flatten to one name, and a proof kept earlier names its log: each run's log is a new file.
      PF_LOG="$PF_RECD/inherited-$PF_FLAT-${PF_BASEH:0:12}"; PF_N=1
      while [ -e "$PF_LOG$([ "$PF_N" = 1 ] || echo "-$PF_N").log" ]; do PF_N=$((PF_N + 1)); done
      PF_LOG="$PF_LOG$([ "$PF_N" = 1 ] || echo "-$PF_N").log"; PF_REL="${PF_LOG#"$PF_DOCS"/}"
      PF_SW="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/spawn-worktree.sh"
      PF_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/bionic-inherited.XXXXXX" 2>/dev/null)" || PF_PARENT=""
      if ! { bionic_need root.sh bionic_id && bionic_id; }; then
        die "REFUSED — no id can be made for the inherited run's branch (lib/root.sh bionic_id); the plan is unchanged. Fix: reinstall the plugin (claude plugin install bionic@bionic)."; exit 2
      fi
      PF_BR="bionic-inherited/${PF_FLAT%.sh}-${PF_BASEH:0:12}-${BIONIC_ID//./-}"
      PF_OK=""; [ -z "$PF_PARENT" ] || PF_OK="$(cd "$PV_REPO" && bash "$PF_SW" create "$PF_BASEH" "$PF_BR" "$PF_PARENT" 2>&1)"
      PF_WT="$(printf '%s
' "$PF_OK" | awk "$_LINE_FIELDS_AWK"'/^spawn-worktree: OK / && (p = line_kv("path")) != "" { print p; exit }')"
      _pf_drop() {
        [ -z "$PF_WT" ] || ( cd "$PV_REPO" && bash "$PF_SW" remove "$PF_WT" ) >/dev/null 2>&1
        git -C "$PV_REPO" branch -q -D "$PF_BR" >/dev/null 2>&1
        [ -z "$PF_PARENT" ] || rm -rf "$PF_PARENT"
      }
      if [ -z "$PF_WT" ] || [ ! -d "$PF_WT" ]; then
        _pf_drop
        die "REFUSED — spawn-worktree.sh could not make a scratch tree at the base ${PF_BASEH:0:12}: $(clean "$(printf '%s' "$PF_OK" | tail -n 1)"). The plan is unchanged."
        exit 2
      fi
      if [ ! -f "$PF_WT/$PF_PATH" ]; then
        _pf_drop
        die "REFUSED — $PF_SUITE is not at the base ${PF_BASEH:0:12}, so its red is this run's own, not inherited; fix it on a fix row. The plan is unchanged." no
        exit 1  # no lift: it cannot run, and would be recorded as red
      fi
      # A declared file runs by the project's command; the runner's door takes a name in tests/ alone.
      PF_CMD=""; case "$PF_SUITE" in *.test.sh) ;; *) PF_CMD="$(test_command "$PV_REPO")" ;; esac
      case "$PF_CMD|$PF_SUITE" in
        '|'*/*) PF_CMD="bash $(printf '%q' "$PF_PATH")" ;;
        '|'*) if [ -f "$PF_WT/tests/run.sh" ]; then PF_CMD="bash tests/run.sh --only $PF_SUITE"; else PF_CMD="bash tests/$PF_SUITE"; fi ;;
        *) PF_CMD="$PF_CMD $(printf '%q' "$PF_PATH")" ;;
      esac
      PF_NOTE="$(poker_note_make)" || PF_NOTE=""
      ( cd "$PF_WT" && BIONIC_NOT_ADMITTED="$PF_NOTE" bash -c "$PF_CMD" ) > "$PF_LOG.out" 2>&1; PF_RC=$?
      PF_RC="$(poker_note_said "$PF_NOTE" "$PF_RC")"
      { printf 'head=%s suite=%s rc=%s
command: %s
' "$PF_BASEH" "$PF_SUITE" "$PF_RC" "$PF_CMD"; cat "$PF_LOG.out" 2>/dev/null; } > "$PF_LOG"
      rm -f "$PF_LOG.out"; _pf_drop
      case "$PF_RC" in
        0)
          die "REFUSED — $PF_SUITE is green at the base ${PF_BASEH:0:12} (its log: $PF_REL): a regression, not debt; a fix row closes it. The plan is unchanged."
          exit 1 ;;
        75|69)
          die "REFUSED — $PF_SUITE did not run at the base (exit $PF_RC: the gate never admitted it; its log: $PF_REL); run proof-add inherited again. The plan is unchanged."
          exit 1 ;;
      esac
      if ! proof_event "$PV_PLAN" kind=inherited "head=$PF_FHEAD" "evidence=$PF_REL" "suite=$PF_SUITE" "base=$PF_BASEH"; then
        poker_unwritten "the inherited proof of $PF_SUITE, red at the base ${PF_BASEH:0:12} (its log: $PF_REL), in the run's log of $PV_PLAN" "proof-add inherited with the same arguments" 1
      fi
      say "proof-add — inherited: $PF_SUITE red at the base ${PF_BASEH:0:12} (rc=$PF_RC) and at the regression's head ${PF_FHEAD:0:12}; written to the run's log, its log $PF_REL; the regression stands on the rest."
      exit 0
    fi
    if [ "$PF_KIND" != criterion ] && ! proof_kind_ok "$PF_KIND"; then
      die "REFUSED — '$(clean "$PF_KIND")' is not a proof kind: name regression, review, task, walk or criterion (or proof-add inherited <suite>). The plan is unchanged." no
      exit 1  # no lift: no reader counts that kind
    fi
    if [ "$PF_KIND" = check ]; then
      die "REFUSED — a check proof is written by release-check, which runs the project's declared command and keeps its log; run release-check. The plan is unchanged."
      exit 1
    fi
    if [ -n "$PF_QUESTION" ] && ! proof_question_ok "$PF_QUESTION"; then
      die "REFUSED — '$(clean "$PF_QUESTION")' is not a review question: name evidence, adversarial or structure. The plan is unchanged." no
      exit 1  # no lift: no judge reads that question
    fi
    # The reader's name is letters, digits, `_` and `-`, spelled out (PV_ID_ALNUM: a range collates under UTF-8), so
    # nothing in it decodes and the space-separated line holds it.
    case "$PF_READER" in
      *[!"$PV_ID_ALNUM"_-]*)
        die "REFUSED — the reviewer name '$(clean "$PF_READER")' carries a character outside A-Z, a-z, 0-9, _ and -, and a reviewer name is matched byte for byte against its roster row; name the reviewer as its roster row does. The plan is unchanged."
        exit 1 ;;
    esac
    plan_verb_open proof-add
    [ "$PF_KIND" != review ] || poker_need plan-read.sh plan_reads_run "proof-add with the same arguments"
    if [ "$PF_KIND" = review ] && plan_reads_run "$PF_QUESTION"; then
      PF_WALKS="$(proof_run_owed "$PV_PLAN" "$PV_REPO")"
      case $? in
        0)
          die "REFUSED — ${PF_QUESTION:-a review naming no question} reads the walk and the tests before it, and no proof stands for $(printf '%s\n' "$PF_WALKS" \
            | awk -F'\t' -v c="bash $HOOK_DIR/session-poker.sh" '{ printf "%s%s, its walk (register it: %s proof-add %s %s)", (n++ ? "; " : ""), $1, c, $2, $3 }'); register them, then this review again. The plan is unchanged."
          exit 1 ;;
        1) : ;;
        *)
          poker_unread "the plan's walk and full-run rows or the run's proofs of them" "proof-add with the same arguments" 1 ;;
      esac
    fi
    PF_DOCS="$(docs_root "$PV_REPO")"
    PF_DOCS="$(cd "$PF_DOCS" 2>/dev/null && pwd -P)"
    # A floor's several logs are each held to the record rules: PF_PAIRS holds each one's real and docs-relative path,
    # tab-joined; PF_REAL and PF_REL name the first, the evidence of every other kind.
    PF_PAIRS=""; PF_REAL=""; PF_REL=""
    while IFS= read -r PF_EVID; do
      case "$PF_EVID" in
        *[[:space:]]*|*'|'*)
          die "REFUSED — the evidence path '$(clean "$PF_EVID")' carries a space, a tab, a line break or a |, which the space-separated proof line cannot hold; rename the file. The plan is unchanged." no
          exit 1 ;;  # no lift: the log would name another file
        *,*)
          if [ "$PF_KIND" = regression ] && [ "$PF_EVIDS" != "$PF_EVID" ]; then
            die "REFUSED — the evidence path '$(clean "$PF_EVID")' carries a comma, and a regression proof of several logs names them comma-joined on one evidence= field; rename the file. The plan is unchanged." no
            exit 1  # no lift: the log would name other files
          fi ;;
      esac
      case "$PF_EVID" in
        /*) PF_ABS="$PF_EVID" ;;
        *)  PF_ABS="$PF_DOCS/$PF_EVID" ;;
      esac
      # A symlink is no record: the check below resolves the directory, so a link to a log elsewhere would cite
      # evidence that could change after the proof.
      if [ -L "$PF_ABS" ]; then
        die "REFUSED — the evidence $(clean "$PF_EVID") is a symbolic link (to $(clean "$(readlink "$PF_ABS")")), and what it points at can change after the proof; copy the log into the record (cp it to that path) and run proof-add again. The plan is unchanged."
        exit 1
      fi
      _pf_real=""
      [ -n "$PF_DOCS" ] && [ -f "$PF_ABS" ] \
        && _pf_real="$(cd "$(dirname "$PF_ABS")" 2>/dev/null && pwd -P)/$(basename "$PF_ABS")"
      if [ -z "$_pf_real" ]; then
        die "REFUSED — the evidence file $(clean "$PF_EVID") does not exist (read as $(clean "$PF_ABS")); write the record first, then add its proof. The plan is unchanged." no
        exit 1  # no lift: there is no file to cite
      fi
      case "$_pf_real" in
        "$PF_DOCS"/record/*) _pf_rel="${_pf_real#"$PF_DOCS"/}" ;;
        *)
          die "REFUSED — the evidence $(clean "$PF_EVID") is not under record/ of the docs root ($PF_DOCS/record/); a proof cites a record. The plan is unchanged." no
          exit 1 ;;  # no lift: the proof would cite no file
      esac
      [ -n "$PF_REAL" ] || { PF_REAL="$_pf_real"; PF_REL="$_pf_rel"; }
      PF_PAIRS="$PF_PAIRS$_pf_real	$_pf_rel
"
    done <<PF_EVIDS_LIST
$PF_EVIDS
PF_EVIDS_LIST
    # `proof_reading` holds the record to one pass, its checks and the calls since approval; its start comes back.
    PF_RESULT=""; PF_BARE=""; PF_SCOPE=""; PF_FROM=""; PF_ROLE=""; PF_SEV=""
    if [ -n "$PF_QUESTION" ]; then
      # A reader pushed the severity scale (the `pushed=` of the last row naming it, dealt this question, past
      # `intended`) carries its findings, and its result is the one they derive (`proof_pushed_severity`).
      PF_PUSHED=""
      for _pf_rf in "$PV_REPO/.bionic/tmp"/roster-*.state; do
        [ -f "$_pf_rf" ] && [ ! -L "$_pf_rf" ] || continue
        _pf_p="$(PF_WANT="$PF_READER" PF_Q="$PF_QUESTION" awk "$_ROSTER_OPEN_AWK"'
          index($0, "roster-state/") == 1 && (_roster_kv($0, "name") "") == (ENVIRON["PF_WANT"] "") {
            s = _roster_kv($0, "status"); if (s == "" || s == "intended") next
            m = split(_roster_kv($0, "questions"), qs, ","); d = 0
            for (i = 1; i <= m; i++) if (qs[i] == ENVIRON["PF_Q"]) d = 1
            if (d) { p = _roster_kv($0, "pushed"); f = 1 } }
          END { if (f) print "=" p }' "$_pf_rf" 2>/dev/null)"
        [ -z "$_pf_p" ] || PF_PUSHED="${_pf_p#=}"
      done
      proof_pushed_severity "$PF_PUSHED" && PF_SEV=1
      # A structure review is held to the calls its reader's kept brief listed; a call recorded after that brief was drawn is
      # the next reading's to answer. A reader whose brief does not stand as rendered is held to every call since the approval.
      PF_CALLS=""
      if [ "$PF_QUESTION" = structure ]; then
        if PF_CALLS="$(proof_brief_calls "$PV_PLAN" "$PF_READER")"; then
          [ -z "$PF_CALLS" ] || PF_CALLS="$(printf '%s\n' "$PF_CALLS" | paste -sd' ' -)"
        elif ! PF_CALLS="$(calls_since "$PV_PLAN")"; then
          poker_unread "the calls recorded since the plan's approval, in the run's log," "proof-add review with the same arguments"
        elif [ -n "$PF_CALLS" ]; then
          PF_CALLS="$(printf '%s\n' "$PF_CALLS" | cut -f1 | paste -sd' ' -)"
        fi
      fi
      if ! PF_RS="$(proof_reading "$PF_REAL" "$PF_QUESTION" "$BIONIC_LIB/../../context/checks-structure.md" "$PF_SEV" "$PF_CALLS" \
        && printf '\n=%s' "$PROOF_CALLS")" || ! PF_BARE="$(proof_refuted_held "$PF_REAL" "$PF_QUESTION")"; then
        die "REFUSED — $(clean_whole "${PF_BARE:-$PF_RS}"). The plan is unchanged." $([ -n "$PF_BARE" ] || echo no)
        exit 1  # no lift, unless it is bare: the result is read from the record, which gave none
      fi
      PF_CALLS="${PF_RS#*$'\n='}"; PF_RS="${PF_RS%%$'\n='*}"
      PF_RESULT="${PF_RS%% *}"; PF_FROM="${PF_RS#* }"; PF_SCOPE="${PF_FROM%% *}"; PF_FROM="${PF_FROM#* }"
      # The reader is a dispatched row, from the rosters, else the log's dispatches: a reader role dealt the
      # question, naming the record, or one it is a later pass of (`units_pass_of`), as deliverable= or among files=.
      PF_ROWS=""
      for _pf_rf in "$PV_REPO/.bionic/tmp"/roster-*.state; do
        [ -f "$_pf_rf" ] && [ ! -L "$_pf_rf" ] || continue
        # A session that has ended answers for no one: its rows, kept until a dispatch sweeps them, must not refuse a
        # live reviewer; the log's dispatches answer for an ended session's reviewer.
        _pf_rs="${_pf_rf##*/roster-}"; _pf_rs="${_pf_rs%.state}"
        ! bionic_need alive.sh alive_session || alive_session "$_pf_rs" || continue
        PF_ROWS="$PF_ROWS$(PF_WANT="$PF_READER" awk "$_ROSTER_OPEN_AWK"'
          index($0, "roster-state/") == 1 && (_roster_kv($0, "name") "") == (ENVIRON["PF_WANT"] "") {
            t = _roster_kv($0, "subagent_type"); if (t == "") t = "(none)"
            print t "\t" _roster_kv($0, "questions") "\t" _roster_kv($0, "status") "\t" _roster_kv($0, "deliverable") "\t" _roster_kv($0, "files") "\t" _roster_kv($0, "name") "\t" _roster_kv($0, "row") }' "$_pf_rf" 2>/dev/null)
"
      done
      if [ -z "$(printf '%s' "$PF_ROWS" | tr -d '\n')" ]; then
        if ! PF_FACTS="$(_proof_facts "$PV_PLAN")"; then
          die "REFUSED — no roster row on this machine names the reviewer $(clean "$PF_READER"), and the run's log, which records each dispatch, cannot be read; restore lib/reader.sh or the log, then proof-add again. The plan is unchanged."
          exit 2
        fi
        PF_ROWS="$(printf '%s\n' "$PF_FACTS" | PF_WANT="$PF_READER" awk -F'|' '
          index($0, "run/v1|ev=dispatch|") != 1 { next }
          { split("", f); for (i = 2; i <= NF; i++) { e = index($i, "="); if (e > 1) f[substr($i, 1, e - 1)] = substr($i, e + 1) }
            if ((f["name"] "") != (ENVIRON["PF_WANT"] "")) next
            t = f["role"]; if (t == "") t = "(none)"
            print t "\t" f["questions"] "\tdispatched\t" f["deliverable"] "\t" f["files"] "\t" f["name"] "\t" f["row"] }')"
      fi
      PF_LOOK="$(printf '%s' "$PF_ROWS" | PROOF_ROLES="$PROOF_READER_ROLES" PF_Q="$PF_QUESTION" awk -F'\t' '
        BEGIN { n = split(ENVIRON["PROOF_ROLES"], r, " "); for (i = 1; i <= n; i++) ok[r[i]] = 1; q = ENVIRON["PF_Q"] }
        NF { rows++
             if (!($1 in ok)) { if (bad == "") bad = $1; next }
             d = 0; m = split($2, qs, ","); for (i = 1; i <= m; i++) if (qs[i] == q) d = 1
             if (!d) next
             dealt = 1; role = $1; name = $6
             if ($3 == "" || $3 == "intended") next
             past = 1; task = $7
             if ($4 != "" && !($4 in seen)) { seen[$4] = 1; own[++c] = $4 }
             m = split($5, fs, ","); for (i = 1; i <= m; i++) if (fs[i] != "" && !(fs[i] in seen)) { seen[fs[i]] = 1; own[++c] = fs[i] } }
        END {
          if (!rows) { print "none"; exit }
          if (bad != "") { print "writer\t" bad; exit }
          if (!dealt) { print "undealt"; exit }
          if (!past) { print "intended"; exit }
          print "ok\t" role "\t" name "\t" task
          for (i = 1; i <= c; i++) print own[i] }')"
      PF_ROLE="${PF_LOOK%%
*}"
      case "$PF_ROLE" in
        none)
          die "REFUSED — no roster row on this machine and no dispatch standing in the run's log names the reviewer $(clean "$PF_READER"), so nothing records it as a reviewer; register a review under the name its dispatch recorded. The plan is unchanged." no
          exit 1 ;;  # no lift: the review would be recorded under another name
        writer*)
          die "REFUSED — the reviewer $(clean "$PF_READER") is recorded with role $(clean "${PF_ROLE#*	}"), which is not a reviewer role ($PROOF_READER_ROLES); a review is registered for a reviewer, never a writer. The plan is unchanged." no
          exit 1 ;;  # no lift: the review would be recorded under another name
        undealt)
          die "REFUSED — the reviewer $(clean "$PF_READER") was not dealt the $PF_QUESTION question (the questions= of its roster row or dispatch does not name it); register the review for the reviewer dealt it. The plan is unchanged." no
          exit 1 ;;  # no lift: the review would be recorded under another name
        intended)
          die "REFUSED — the reviewer $(clean "$PF_READER") dealt the $PF_QUESTION question has no roster row past status=intended: its launch was recorded and never started, so it read nothing; register the review once its agent has run. The plan is unchanged." no
          exit 1 ;;  # no lift: the review would be recorded under another name
      esac
      PF_TASK="${PF_ROLE##*	}"; PF_ROLE="${PF_ROLE%	*}"
      PF_OWN=""; _pf_cell=""
      while IFS= read -r _pf_c; do
        [ -n "$_pf_c" ] || continue; _pf_p="$(docs_path "$PV_REPO" "$_pf_c")"
        _pf_d="$(cd "$(dirname "$_pf_p")" 2>/dev/null && pwd -P)" || continue
        if [ "$_pf_d/${_pf_p##*/}" = "$PF_REAL" ]; then PF_OWN=1; break; fi
        _pf_cell="$_pf_cell,$_pf_d/${_pf_p##*/}"
      done <<PF_OWN_LIST
$(printf '%s\n' "$PF_LOOK" | sed 1d)
PF_OWN_LIST
      [ -n "$PF_OWN" ] || ! units_pass_of "$_pf_cell" "$PF_REAL" || PF_OWN=1
      if [ -z "$PF_OWN" ]; then
        PF_SPELL="$(printf '%s\n' "$PF_LOOK" | sed 1d | proof_spellings)"
        [ -z "$PF_SPELL" ] || PF_SPELL=" The spellings accepted for this reviewer: $(clean "$PF_SPELL")."
        die "REFUSED — the record $(clean "$PF_REL") was not written by the reviewer $(clean "$PF_READER"): neither a roster row nor a dispatch of that reviewer names it as its deliverable= or among its files=, and a review is the record its reviewer was dispatched to write; register it under the reviewer whose row names it.$PF_SPELL The plan is unchanged."
        exit 1
      fi
      # A record is one reader's: one that an open roster row of another name and task, past `intended`, names as its
      # deliverable or among its files is refused. The reader's own name, or task, is the same reviewer.
      PF_OTHER=""
      for _pf_rf in "$PV_REPO/.bionic/tmp"/roster-*.state; do
        [ -f "$_pf_rf" ] && [ ! -L "$_pf_rf" ] && [ -z "$PF_OTHER" ] || continue
        _pf_rs="${_pf_rf##*/roster-}"; _pf_rs="${_pf_rs%.state}"
        ! bionic_need alive.sh alive_session || alive_session "$_pf_rs" || continue
        _pf_open=" $(roster_open_names "$_pf_rf" "${_pf_rf%/*}/sweeper-${_pf_rs}.state" 2>/dev/null | tr '\n' ' ')"
        while IFS=$'\037' read -r _pf_on _pf_ot _pf_c; do
          [ -n "$_pf_c" ] || continue; _pf_p="$(docs_path "$PV_REPO" "$_pf_c")"
          [ -f "$_pf_p" ] || continue
          if [ "$(cd "$(dirname "$_pf_p")" 2>/dev/null && pwd -P)/$(basename "$_pf_p")" = "$PF_REAL" ]; then
            PF_OTHER="$_pf_on (${_pf_ot:-no subagent_type})"; break
          fi
        done <<PF_OTHER_LIST
$(PF_WANT="$PF_READER" PF_TASK="$PF_TASK" PF_OPEN="$_pf_open" awk "$_ROSTER_OPEN_AWK"'
  index($0, "roster-state/") == 1 && (_roster_kv($0, "name") "") != (ENVIRON["PF_WANT"] "") &&
    !(ENVIRON["PF_TASK"] && (_roster_kv($0, "row") "") == ENVIRON["PF_TASK"]) &&
    (_roster_kv($0, "status") == "confirmed" || _roster_kv($0, "status") == "identified") &&
    index(ENVIRON["PF_OPEN"], " " _roster_kv($0, "name") " ") {
    o = _roster_kv($0, "name") "\037" _roster_kv($0, "subagent_type") "\037"
    m = split(_roster_kv($0, "deliverable") "," _roster_kv($0, "files"), e, ",")
    for (i = 1; i <= m; i++) if (e[i] != "") print o e[i] }' "$_pf_rf" 2>/dev/null)
PF_OTHER_LIST
      done
      if [ -n "$PF_OTHER" ]; then
        die "REFUSED — the record $(clean "$PF_REL") is also named by the roster row $(clean "$PF_OTHER") as its deliverable= or among its files=; a review record is one reviewer's, so each reviewer writes a record of its own. The plan is unchanged."
        exit 1
      fi
      PF_ROLE="${PF_ROLE#*	}"; PF_READER="${PF_ROLE#*	}"; PF_ROLE="${PF_ROLE%%	*}"
    fi
    PF_WB="$(plan_working_branch "$PV_PLAN")"
    if [ -z "$PF_WB" ]; then
      die "REFUSED — $PV_PLAN names no working-branch:, so there is no checkout to read the head from; add 'working-branch: <branch>' to the plan's header. The plan is unchanged." no
      exit 1  # no lift: there is no head to prove
    fi
    # The working head is the branch's ref (`proof_branch_head`), so a merged branch whose worktree is gone registers.
    PF_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || PF_HEAD=""
    case "$PF_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — working-branch $(clean "$PF_WB") names no commit in $PV_REPO, so its head cannot be read; name a branch that exists as working-branch: in the plan's header and run proof-add again. The plan is unchanged." no
        exit 1 ;;  # no lift: there is no head to prove
    esac
    [ "$PF_KIND" != criterion ] || criterion_add
    if [ "$PF_KIND" = walk ]; then
      poker_need walls.sh matrix_refuted_exit "proof-add with the same arguments"
      if ! walk_register "$PV_PLAN" "$PF_REAL" "$PF_REL" "$PF_HEAD" "$PV_REPO"; then
        die "REFUSED — $(clean_whole "$WALK_WHY"), then proof-add walk again. The plan is unchanged." no
        exit 1  # no lift: the record gave no head or verdicts to register
      fi
      walk_append || exit 2
      walk_recorded "$PV_PLAN" "$PF_REL"
      say "proof-add — kind=walk head=$WALK_HEAD evidence=$PF_REL: written to the run's log."
      say "proof-add — $(walk_said "$PF_REL")"
      exit 0
    fi
    # The head is the one the evidence read (`proof_attested`); the working head only bounds it: a run's log read that
    # head on a clean tree, a review a commit on its history. A review's or reading's range starts at or before the last
    # proof of its question. No checkout is asked.
    # A floor's logs are each judged by the floor's grammar (`_proof_floor_log`), the first refusal is the verb's, and
    # logs at different heads are refused naming each. The owed reds are the union.
    PF_OWED=""
    if [ "$PF_KIND" = regression ]; then
      PF_FH=""; PF_FHEADS=""; PF_FRELS=""; PF_SPLIT=""; PF_RUNAT=""; PF_RUNRC=""
      while IFS='	' read -r _pf_real _pf_rel; do
        [ -n "$_pf_real" ] || continue
        if ! _pf_h="$(proof_attested regression "$_pf_real" "$PV_REPO" "$PV_PLAN" "" "$PV_REPO" "$PF_HEAD")"; then
          die "REFUSED — $(clean_whole "$_pf_h"). The plan is unchanged."
          exit 1
          _pf_h="$PF_HEAD"  # lifted
        fi
        _pf_run="$(proof_floor_run "$_pf_real" "$PV_PLAN" "$PV_REPO")" || _pf_run=""
        PF_RUNAT="${PF_RUNAT:+$PF_RUNAT,}$(printf '%s' "$_pf_run" | cut -d' ' -f1)"
        PF_RUNRC="${PF_RUNRC:+$PF_RUNRC,}$(printf '%s' "$_pf_run" | cut -d' ' -f3)"
        [ -z "$PF_FH" ] || [ "$_pf_h" = "$PF_FH" ] || PF_SPLIT=1
        PF_FH="${PF_FH:-$_pf_h}"
        PF_FHEADS="${PF_FHEADS:+$PF_FHEADS, }$_pf_rel read ${_pf_h:0:12}"
        PF_FRELS="${PF_FRELS:+$PF_FRELS,}$_pf_rel"
        PF_OWED="$(printf '%s,%s\n' "$PF_OWED" "$(proof_floor_owed "$_pf_real")" | awk -F, '
          { for (i = 1; i <= NF; i++) if ($i != "" && !($i in s)) { s[$i] = 1; o = o (o == "" ? "" : ",") $i } }
          END { print o }')"
      done <<PF_PAIRS_LIST
$PF_PAIRS
PF_PAIRS_LIST
      if [ -n "$PF_SPLIT" ]; then
        die "REFUSED — the logs read different heads: $(clean "$PF_FHEADS"); a regression is the runs of one head, so run each at one head and cite those logs together. The plan is unchanged." no
        exit 1  # no lift: one proof names one head
      fi
      PF_HEAD="$PF_FH"; PF_REL="$PF_FRELS"
    elif ! PF_HEAD="$(proof_attested "$PF_KIND" "$PF_REAL" "$PV_REPO" "$PV_PLAN" "$PF_QUESTION" "$PV_REPO" "$PF_HEAD")"; then
      die "REFUSED — $(clean_whole "$PF_HEAD"). The plan is unchanged."
      exit 1
      PF_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")"
    fi
    # A record registered at one head registers again at a later one when its newest range starts at that head: the
    # range read since, added to the same record, whose findings keep their numbers and so their events
    # (`proof_bind_awk`). A relaunched reader registering again at the same head is admitted.
    if [ -n "$PF_QUESTION" ]; then
      PF_PASS="$(proof_pass_conflict "$PV_PLAN" "$PF_REL" "$PF_HEAD")" \
        || poker_fold_unread "proof-add with the same arguments"
      case "$PF_PASS" in
        head\ *) [ "$(git -C "$PV_REPO" rev-parse --verify -q "$PF_FROM^{commit}" 2>/dev/null)" != "${PF_PASS#head }" ] || PF_PASS="" ;;
      esac
      case "$PF_PASS" in
        head\ *)
          die "REFUSED — $(clean "$PF_REL") is registered at $(clean "${PF_PASS#head }" | cut -c1-12), and its newest range starts at $(clean "$PF_FROM" | cut -c1-12), not there: a later read adds the range $(clean "${PF_PASS#head }" | cut -c1-12)..${PF_HEAD:0:12} to the record. The plan is unchanged."
          exit 1 ;;
        settled\ *)
          die "REFUSED — $(clean "$PF_REL") at ${PF_HEAD:0:12} already has a deferral or a move of one of its findings: write the pass to a new record path. The plan is unchanged."
          exit 1 ;;
      esac
    fi
    # `scope: whole` is accepted only when the range starts at the plan's base-sha: or an ancestor of it: the line
    # carries the head, not the start.
    if [ "$PF_SCOPE" = whole ]; then
      PF_BASE="$(proof_plan_base "$PV_PLAN" "$PV_REPO")"; PF_BASEH=""
      proof_base_id "$PF_BASE" && PF_BASEH="$(git -C "$PV_REPO" rev-parse --verify -q "$PF_BASE^{commit}" 2>/dev/null)"
      if [ -z "$PF_BASEH" ]; then
        # Named as the first-reading refusal names it; a word such as HEAD is said to be no commit id.
        PF_BASEWHY="it names no base-sha:"
        if [ -n "$PF_BASE" ] && ! proof_base_id "$PF_BASE"; then PF_BASEWHY="its base-sha: $(clean "$PF_BASE") is not a commit id"
        elif [ -n "$PF_BASE" ]; then PF_BASEWHY="its base-sha: $(clean "$PF_BASE") is no commit here"; fi
        die "REFUSED — the review $(clean "$PF_REL") says scope: whole, but $PF_BASEWHY, so nothing shows it read from the start of the run; add base-sha: <the commit the work started from> to the frontmatter of $PV_PLAN, or write scope: piece. The plan is unchanged."
        exit 1
      fi
      PF_FROMH="$(git -C "$PV_REPO" rev-parse --verify -q "$PF_FROM^{commit}" 2>/dev/null)"
      if [ -z "$PF_FROMH" ] || ! git -C "$PV_REPO" merge-base --is-ancestor "$PF_FROMH" "$PF_BASEH" 2>/dev/null; then
        die "REFUSED — the review $(clean "$PF_REL") says scope: whole, but its range starts at $(clean "$(printf '%s' "${PF_FROMH:-$PF_FROM}" | cut -c1-12)"), past the plan's base ${PF_BASEH:0:12}; a whole review reads from the base, so write reviewed: ${PF_BASEH:0:12}..<b>, or scope: piece. The plan is unchanged."
        exit 1
      fi
    fi
    if [ -n "$PF_QUESTION" ]; then
      PF_FROMH="$(git -C "$PV_REPO" rev-parse --verify -q "$PF_FROM^{commit}" 2>/dev/null)" || PF_FROMH="$PF_FROM"
      units_full_reads "$PV_PLAN" "$PF_QUESTION" "$PF_FROMH" "$PF_HEAD" || poker_fold_unread "proof-add with the same arguments"
      if [ -n "$UNITS_FULL_NEW" ] && [ "$UNITS_FULL" -gt "$UNITS_FULL_CAP" ]; then
        die "REFUSED — $(clean "$PF_REL") would have $PF_QUESTION read in full $UNITS_FULL times, past the $UNITS_FULL_CAP it is given: past two, a question is read over its fixes alone, from the head of an earlier reading of it (brief draws that range). A further full reading is the person's grant of passes: approve raise passes --to <n> --adds <minutes>, then proof-add again. The plan is unchanged."
        exit 1
      fi
    fi
    # A reading registers at the head it names whatever build rows are open: what lands after it is the cover rule's.
    PF_EV=("kind=$PF_KIND" "head=$PF_HEAD" "evidence=$PF_REL")
    [ -z "$PF_QUESTION" ] || PF_EV+=("question=$PF_QUESTION" "reader=$PF_READER" "result=$PF_RESULT" "scope=$PF_SCOPE" "from=$PF_FROMH")
    [ -z "${PF_CALLS:-}" ] || PF_EV+=("calls=$PF_CALLS")
    [ -z "$PF_QUESTION" ] || PF_REFS="$(_proof_findings_awk 3 "$PF_REAL" | awk -F'\t' '!s[$3]++ { printf "%s%s", (n++ ? "," : ""), $3 }')"
    [ -z "${PF_REFS:-}" ] || PF_EV+=("refutes=$PF_REFS")
    # A red whole run's reds ride on its proof as owed=; evidence= is its logs, comma-joined; run= names the run it read.
    if [ "$PF_KIND" = regression ]; then
      [ -z "$PF_OWED" ] || PF_EV+=("owed=$PF_OWED")
      [ -z "$PF_RUNAT" ] || PF_EV+=("run=$PF_RUNAT")
      [ -z "$PF_RUNRC" ] || PF_EV+=("rc=$PF_RUNRC")
    fi
    # THE PROOF IS READ AS STANDING BY EVERY READ BELOW, and appended only once nothing is left to refuse.
    if ! proof_pending "${PF_EV[@]}"; then
      die "REFUSED — the proof's fields hold a | or a line break, which the run's log cannot hold; the plan is unchanged." no
      exit 1  # no lift: the log could not hold the proof
    fi
    PF_FINDS=""; [ "$PF_SEV" != 1 ] || PF_FINDS="$(proof_findings "$PF_REAL")"
    # A review proof returns to pending the one active `live:head` review row whose Files hold this evidence: with
    # --question the row that read it, else by its Files, either spelling. Its launch is cancelled in the
    # run's log after the proof (`units_dispatch_back`); one the log lacks stays. The next landing readies it.
    # With --reader a row returns only to its own reader, once each question it carries is read at this head;
    # PF_HELD names it till then.
    PF_BACK=""; PF_HELD=""
    PF_LIVE=""; [ "$PF_KIND" != review ] || PF_LIVE="$(_units_live "$PV_PLAN")" \
      || poker_fold_unread "proof-add with the same arguments" 1
    if [ "$PF_KIND" = review ]; then
      PF_DOCREL="$(docs_root "$PV_REPO")"
      case "$PF_DOCREL" in "$PV_REPO"/*) PF_DOCREL="${PF_DOCREL#"$PV_REPO"/}/$PF_REL" ;; *) PF_DOCREL="" ;; esac
      [ -z "$PF_QUESTION" ] || PF_HELD="$(units_live_rows "$PV_PLAN" --question "$PF_QUESTION" 2>/dev/null \
        | awk -F'\t' '$2 == "review" && $3 == "active" { printf "%s%s", (n++ ? " " : ""), $1 }')"
      for _pf_id in $(units_live_rows "$PV_PLAN" ${PF_QUESTION:+--question "$PF_QUESTION" --reader "$PF_READER"} "$PF_REL" $PF_DOCREL 2>/dev/null | awk -F'\t' '$2 == "review" && $3 == "active" { print $1 }'); do
        PF_BACK="${PF_BACK:+$PF_BACK }$_pf_id"
        PF_HELD=" $PF_HELD "; PF_HELD="${PF_HELD/ $_pf_id / }"; PF_HELD="${PF_HELD# }"; PF_HELD="${PF_HELD% }"
      done
      [ -z "$PF_HELD" ] || PF_HELD="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v ids=" $PF_HELD " -v r="$PF_READER" \
        'index(ids, " " $1 " ") && $5 == r { printf "%s%s", (n++ ? " " : ""), $1 }')"
    fi
    # A review proof that returns no row while live review rows are active names them with their Files, so a record
    # written under another name than its row's is seen at once. None is reset.
    PF_NONE=""
    if [ "$PF_KIND" = review ] && [ -z "$PF_BACK" ] && [ -z "$PF_HELD" ]; then
      _pf_live=" $(units_live_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' '$2 == "review" && $3 == "active" { printf "%s ", $1 }')"
      [ "$_pf_live" = " " ] || PF_NONE="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v ids="$_pf_live" '
        index(ids, " " $1 " ") { printf "%s%s (%s)", (n++ ? ", " : ""), $1, $9 }')"
    fi
    PF_PLACES=""
    [ "$PF_KIND:$PF_QUESTION" != review:evidence ] || PF_PLACES="$(_proof_ask "$PV_PLAN" reader_places "$PV_PLAN")" || [ $? = 1 ] \
      || poker_fold_unread "proof-add with the same arguments" 1
    pf_append || exit 2
    [ "$PF_KIND:$PF_QUESTION" != review:evidence ] || while IFS='	' read -r _pf_ac _pf_v; do
      # A verdict confirms a corrected test only when its row names it: a row that does not may have read the design's.
      _pf_t=""; [ "$_pf_v" != CONFIRMED ] || [ -z "$PF_PLACES" ] || _pf_t="$(awk -F'\t' -v c="$_pf_ac" '$1 == c && $4 !~ /design$/ { print $3 }' <<< "$PF_PLACES")"
      if [ -n "$_pf_t" ] && ! proof_row_names "$PF_REAL" "$_pf_ac" "$_pf_t"; then
        say "proof-add — $_pf_ac: its row does not name the corrected test $(clean "$_pf_t"), so this reading confirms no correction."; _pf_t=""
      fi
      [ -z "$_pf_ac" ] || proof_event "$PV_PLAN" kind=verdict "ac=$_pf_ac" "verdict=$_pf_v" "head=$PF_HEAD" "evidence=$PF_REL" ${_pf_t:+"test=$_pf_t"} \
        || say "proof-add — the review is written, and the verdict of $(clean "$_pf_ac") could not be appended to the run's log: run the same proof-add again."
    done <<< "$(proof_row_verdicts "$PF_REAL")"
    _pf_ids="$PF_BACK"; PF_BACK=""
    for _pf_id in $_pf_ids; do
      _pf_nm="$(printf '%s\n' "$PF_LIVE" | awk -F'\t' -v id="$_pf_id" '$1 == id && $2 == "active" { print $3 }')"
      [ -n "$_pf_nm" ] || continue
      if units_dispatch_back "$PV_PLAN" "$_pf_id" "$_pf_nm"; then PF_BACK="${PF_BACK:+$PF_BACK }$_pf_id"
      else say "proof-add — $_pf_id still reads running: its launch as $_pf_nm could not be taken back in the run's log; once $_pf_nm is stopped, bash ${HOOK_DIR}/stop-orders.sh stopped $_pf_nm takes it back."; fi
    done
    # A reading that owes a call or a fix opens its question's waive ask, and past the passes the review's passes ask; the
    # judge's covered closes the waive ask. What it owes is said here: a cause has no call until one is given.
    PF_WEIGH=""; PF_OWES=""
    while read -r _pf_fid _ _ _pf_p _; do
      [ "${_pf_fid%#*}" = "$PF_REL" ] || continue
      case "$_pf_p" in unweighed) PF_WEIGH="$PF_WEIGH${PF_WEIGH:+, }${_pf_fid##*#}"; PF_OWES=1 ;; fix) PF_OWES=1 ;; esac
    done <<< "$([ "$PF_KIND" != review ] || proof_findings_standing "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
    if [ "$PF_KIND" = review ] && [ -n "$PF_QUESTION" ]; then
      case "$PF_RESULT$PF_OWES" in
        fail|*1) proof_owed open --answers waive "waive:$PF_QUESTION" "waiver: $PF_QUESTION" \
                "proof-add: the $PF_QUESTION review $PF_REL has not passed at ${PF_HEAD:0:12}: $([ -z "$PF_WEIGH" ] && echo 'fix it' || echo 'weigh its causes'), or release over it by a decision"
              ! units_loop_stop "$PV_PLAN" "$PF_QUESTION" || poker_loop_ask "$PV_PLAN" "$PV_REPO" ;;
        *) finding_asks_close "$PV_PLAN" "$PV_REPO" "$PF_QUESTION" "passing reading" ;;
      esac
    fi
    PF_FIELDS=""; [ -z "$PF_QUESTION" ] || PF_FIELDS=" question=$PF_QUESTION reader=$PF_READER result=$PF_RESULT scope=$PF_SCOPE ($PF_ROLE)"
    say "proof-add — kind=$PF_KIND head=$PF_HEAD evidence=$PF_REL$PF_FIELDS${PF_OWED:+ owed=$PF_OWED}: written to the run's log${PF_BACK:+; $PF_BACK back to pending, its launch taken back there}."
    [ -z "$PF_OWED" ] || say "proof-add — the whole run left $PF_OWED red: each is owed until a later landing runs it green (a fix row), or proof-add inherited <suite> finds it red at the base too."
    [ -z "$PF_WEIGH" ] || say "proof-add — $(clean "$PF_REL") rates causes with no call yet ($PF_WEIGH), and its review is held until each has one: bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$PF_REL")#<n> <fix|defer> --why '<why>'"
    [ -z "$PF_FINDS" ] || proof_restates_unnamed "$PV_PLAN" "$PF_REL" "$PF_REAL" "$PV_REPO" 2>/dev/null | while read -r _pf_fid _pf_l; do
      say "proof-add — $(clean "$_pf_fid") restates $(clean "$_pf_l"), which names no finding of a pass this review replaces, so it stands as a finding of its own: name one as restates: ${_pf_fid##*#} <record>#<n>, or remove the line."; done
    [ -n "$PF_HELD" ] && say "proof-add — $PF_HELD stays active until every question it carries is read at ${PF_HEAD:0:12}; it returns to pending on that review."
    [ -n "$PF_NONE" ] && say "proof-add — no active live review row holds $PF_REL in its Files: $PF_NONE stays active, nothing was returned to pending. If this record is that pass, its Files name another record: write the record under that name, or amend the row's Files."
    exit 0
  }

  refuted_refuse() {  # <criterion> <verb and arguments to run again> -> 0 when it does not stand refuted, else refused naming the ways out
    local l f=""
    poker_need walls.sh matrix_refuted_exit "$2"
    l="$(refuted_ref "$PV_PLAN" "$1")"; case $? in 0) ;; 1) return 0 ;; *) poker_fold_unread "$2" ;; esac
    case "${l##*#}" in *[!0-9]*) ;; *) ! finding_read "$PV_PLAN" "$PV_REPO" "$l" || f="; the cause is $(clean "$l"), and to rule it: $(finding_decide "$l")"; l="${l%#*}#<n>" ;; esac
    die "REFUSED — $1 stands refuted by $(clean "${l%#*}"). Nothing is written. Fix: $(matrix_refuted_exit "$(clean "$l")")$f."
    exit 1
  }
  criterion_no() {  # <why> [no]
    die "REFUSED — $1. Nothing is written. Fix: measure or correct it, then bash ${HOOK_DIR}/session-poker.sh proof-add criterion <AC-id> <record>" ${2:-}; exit 1
  }
  # criterion_add: `proof ac= head= evidence= target= measured= result=met`, one criterion from one record (`plan_record_judge`).
  criterion_add() {
    local again="proof-add criterion with the same arguments" cell got h t m
    poker_need plan-read.sh plan_read_criterion "$again"; poker_need plan.sh plan_record_judge "$again"
    cell="$(plan_read_criterion "$PV_PLAN" "$PF_AC")" || criterion_no "$PV_PLAN names no criterion $(clean "$PF_AC")" no  # no lift: there is nothing by that name to prove
    refuted_refuse "$PF_AC" "$again"
    got="$(plan_record_judge "$PF_AC" "$(sed -n 's/^test=//p' <<< "$cell")" "$PF_REAL")" || criterion_no "the record $PF_REL $(clean_whole "$got")" no  # no lift: the record gave no figures
    IFS=$'\t' read -r h t m <<< "$got"
    got="$(commit_on "$h" "$PV_REPO" "$PF_HEAD")" && facts_cover "$PV_PLAN" "$got" "$PF_HEAD" >/dev/null 2>&1
    case $? in
      0) ;;
      1) criterion_no "the record $PF_REL measured $(clean "$h"), and the working head ${PF_HEAD:0:12} does not stand on it: code changed since, or it is no commit of the branch" $([ -n "$got" ] || echo no) ;;  # no lift of the last: there is no head to record it at
      *) poker_fold_unread "$again" ;;
    esac
    proof_event "$PV_PLAN" "ac=$PF_AC" "head=$got" "evidence=$PF_REL" "target=$t" "measured=$m" result=met \
      || poker_unwritten "the proof of $PF_AC in the run's log of $PV_PLAN" "$again"
    say "proof-add — $PF_AC is met: measured $(clean "$m"), target $(clean "$t"), at ${got:0:12}; its proof names $PF_REL."
    exit 0
  }

  # test-place: `place ac= was= test= by= why=`, `was` the approved design's test: what counts of it is lib/reader.sh's.
  poker_verb_test_place() {
    local again="test-place with the same arguments" cell h was now f t log
    place_no() { die "REFUSED — $1. Nothing is written. Fix: $2: session-poker.sh $TP_USAGE." ${3:-}; exit 1; }
    poker_need plan-read.sh plan_read_criterion "$again"; poker_need scale.sh scale_tier_awk "$again"; poker_need log.sh log_append "$again"
    poker_need proof.sh proof_sections_absent "$again"; _proof_reader_load || poker_unloaded lib/reader.sh "$again"
    plan_verb_open test-place
    cell="$(plan_read_criterion "$PV_PLAN" "$TP_AC")" || place_no "$PV_PLAN names no criterion $(clean "$TP_AC")" "name one it holds" no  # no lift: there is nothing by that name to correct
    refuted_refuse "$TP_AC" "$again"
    IFS=$'\t' read -r was f t <<< "$(printf '%s\ngiven=%s\n' "$cell" "$TP_TEST" | awk "$(scale_tier_awk)$_PLAN_READ_TEST_AWK"'
      { k = substr($0, 1, index($0, "=") - 1); v = substr($0, length(k) + 2) }
      k == "test-type" { p = tier_of(v) } k == "test" && test_named(v) { w = TN_FILE " § " TN_TITLE } k == "given" { test_named(v) }
      END { print (w == "" || p == "T4" || p == "TM" ? "-" : w) "\t" TN_FILE "\t" TN_TITLE }')"
    [ "$was" != - ] || place_no "the approved Test design row of $TP_AC names no suite's section to correct: a person's check and a measurement are proved as the row says" "name a criterion whose Test cell names a file and a section" no  # no lift: there is no test to correct
    [ -n "$t" ] || place_no "'$(clean "$TP_TEST")' names no test file and section" "write both" no  # no lift: the correction would name no test
    now="$f § $t"
    log="$(_proof_ask "$PV_PLAN" reader_places "$PV_PLAN")" || poker_fold_unread "$again"
    [ "$was" != "$now" ] || case $'\n'"$log" in *$'\n'"$TP_AC"$'\t'*) ;; *) place_no "the approved Test cell of $TP_AC names $(clean "$now") already" "name the section that proves it" ;; esac
    h="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || place_no "the plan's working branch names no commit in $PV_REPO" "mend its working-branch: line, then"
    case "$f" in tests/*.test.sh) cell="$(printf '%s\t%s\t%s\n' "$TP_AC" "$f" "$t" | proof_sections_absent "$PV_REPO" "$h")" || poker_unread "the suites' sections at ${h:0:12}" "$again" ;; esac
    [ -z "$cell" ] || place_no "$(clean "$f") holds no section $(clean "$t") at ${h:0:12}" "name a section a suite holds at the working head"
    log="$(reader_log "$PV_PLAN")" && RUN_LOG="$log" log_append place "ac=$TP_AC" "was=$was" "test=$now" by=orchestrator "why=$(log_text "$(deferral_fold "$TP_WHY")")" \
      || poker_unwritten "the corrected test of $TP_AC in the run's log of $PV_PLAN" "$again"
    say "test-place — $TP_AC: $(clean "$was") is corrected to $(clean "$now"), the design left as it is. The correction waits, and $TP_AC is owed, until the evidence review confirms $TP_AC on a row that names $(clean "$now"), or the person approves the design amended to name it."
    exit 0
  }

  waive_write() {  # <criterion> <by> <why> <rerun>
    local h f c
    h="$(proof_branch_head "$PV_PLAN" "$PV_REPO" 2>/dev/null)" || h=""; case "$h" in *[!0-9a-f]*) h="" ;; esac
    proof_waiver_event "$PV_PLAN" "ac=$1" ${h:+"head=$h"} "by=$2" ${3:+"why=$3"} \
      || poker_unwritten "the waiver of $1 in the run's log of $PV_PLAN" "$4"
    poker_owed_close "$PV_REPO" "waive:$1" "waive"; poker_owed_close "$PV_REPO" "row:$1" "waive"
    # A finding whose last criterion this waives is settled by it, so its ask closes here; one of several stays asked.
    # The verb's lines are held until it ends, so they are laid over the log read.
    while IFS=$'\t' read -r f _ c; do
      case "$c, " in waived*" $1, "*) poker_owed_close "$PV_REPO" "$(finding_owed_key "$f")" "waive" ;; esac
    done <<< "$(_PROOF_PENDING="$(sed 1d "$POKER_HOLD")"; owed_findings_settled "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
  }

  # waive_criterion -> the criterion WV_Q waived, with WV_WHY_RAW's why: 0 written, 1 refused, 2 when the libraries or
  # the run's log cannot be reached.
  waive_criterion() {
    local who head why known ac="$WV_Q"
    _proof_reader_load
    if ! declare -F reader_criteria >/dev/null 2>&1; then
      poker_unloaded "lib/reader.sh" "waive $WV_Q"
    fi
    plan_verb_open waive
    known="$(reader_criteria "$PV_PLAN" 2>/dev/null)"
    case $'\n'"$known"$'\n' in
      *$'\n'"$ac"$'\n'*) : ;;
      *) die "REFUSED — '$(clean "$ac")' is neither a question to waive (evidence, adversarial, structure or all) nor a criterion $PV_PLAN names; nothing is written." no
         return 1 ;;  # no lift: there is nothing by that name to waive
    esac
    refuted_refuse "$ac" "waive $WV_Q"
    person_name "$PV_REPO" || { die "$PERSON_SAID"; return 1; }; who="$PERSON_NAME"
    why="$(log_text "$(deferral_fold "$WV_WHY_RAW")")"
    waive_write "$ac" "$who" "$why" "waive $WV_Q"
    say "waive — $ac waived by $(clean "$who"): one waiver event in the run's log."
  }

  # waive: one waiver event, on the person's word in the chat; the plan is not written:
  #
  #   waiver question=<q> head=<working head> by=<git user.name> why=<why>
  #
  # covering the question up to the working branch's head, the one the judge asks about; a fact after it in the log is
  # newer. `waive all` writes evidence, adversarial and structure, in that order. The regression is never waived, nor a
  # question whose review found a cause to fix or one with no call: nothing the lead types releases over a bad result.
  #
  # A criterion of the plan is waived by the same writer:
  #
  #   waiver ac=<criterion> [head=<working head>] by=<git user.name> why=<why>
  #
  # read as the criterion discharged by a waiver; the head is written when the branch names one. Its ask
  # `waive:<criterion>` closes as a question's does.
  poker_verb_waive() { poker_verb_held waive_lines waive; }
  waive_lines() {
    if ! bionic_need proof.sh proof_waiver_event \
       || ! declare -F proof_waiver_event >/dev/null 2>&1; then
      poker_unloaded "lib/proof.sh" "waive $WV_Q"
    fi
    over_only "$WV_Q"
    if ! proof_question_ok "$WV_Q" waive; then
      waive_criterion
      exit $?
    fi
    WV_QS="$WV_Q"; [ "$WV_Q" != all ] || WV_QS="$PROOF_QUESTIONS"
    plan_verb_open waive
    person_name "$PV_REPO" || { die "$PERSON_SAID"; exit 1; }; WV_WHO="$PERSON_NAME"
    # The head is the working branch's ref (`proof_branch_head`), the one the judge reads the waiver against.
    WV_WB="$(plan_working_branch "$PV_PLAN")"
    WV_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || WV_HEAD=""
    case "$WV_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — the plan's working-branch ${WV_WB:-(none named)} names no commit in $PV_REPO, so there is no head to waive at; the plan is unchanged." no
        exit 1 ;;  # no lift: the waiver would name no head
    esac
    WV_WHY="$(log_text "$(deferral_fold "$WV_WHY_RAW")")"
    WV_G=$'\n'"$(release_grounds "$PV_PLAN" "$WV_HEAD" "$PV_REPO" 2>/dev/null)"; [ $? -ne 2 ] || poker_fold_unread "waive $WV_Q"
    for _wv_q in $WV_QS; do
      case "$WV_G" in *$'\n'"red	review:$_wv_q	"*) over_only "$_wv_q" red ;;
        *$'\n'"missing	review:$_wv_q	$(facts_failing_words unweighed)"*|*$'\n'"missing	review:$_wv_q	$(facts_failing_words asked)"*)
          die "REFUSED — the $_wv_q review found a cause with no call yet, so nobody can say what a waiver lets go; nothing is written. Fix: give it one; $(owed_review_said "$_wv_q" "$PV_PLAN" "$PV_REPO")"; exit 1 ;; esac
    done
    WV_READS="$(review_readings "$PV_PLAN")" \
      || poker_fold_unread "waive $WV_Q"
    for _wv_q in $WV_QS; do
      proof_waiver_event "$PV_PLAN" "question=$_wv_q" "head=$WV_HEAD" "by=$WV_WHO" ${WV_WHY:+"why=$WV_WHY"} \
        || poker_unwritten "the $_wv_q waiver in the run's log of $PV_PLAN" "waive $WV_Q"
      poker_owed_close "$PV_REPO" "waive:$_wv_q" "waive"
      waive_owed_findings "$PV_PLAN" "$PV_REPO" "$_wv_q" "$WV_READS"
      say "waive — question=$_wv_q head=$WV_HEAD by $WV_WHO: written to the run's log."
    done
    [ "$WV_Q" != all ] || poker_owed_close "$PV_REPO" waive:all "waive"
    exit 0
  }

  # finding-move: the call on a cause, `fix` or `defer` (it ships). One finding event, no plan write:
  #
  #   finding ref=<record>#<n> to=<defer|fix> by=<orchestrator|git user.name> [session=] why=
  #           check= run= read=<seconds|none|unread> [shared=<part>:<who>…] of=<what it was made on>
  #           [severity= reach= title= stated=]                                             (a deferral's)
  #
  # why and stated are written by lib/proof.sh `finding_text`. The cost is `fix_cost_now`'s, never an
  # operand. With --starter person the call is theirs, asked at Claude Code's prompt and written by the hook after it
  # (`finding_ruled`): it stands until they make another, and it alone waives what a cause refutes.
  #
  # `finding-move <record>#<n> fixed <row>` says a row of `## Tasks` fixed it, and takes no words: it reads fix until the row
  # lands green, then fixed (`proof_fixed`), and its owed item closes.
  poker_verb_finding_move() { poker_verb_held finding_move_lines finding-move; }
  # finding_ships_not -> why FM_ID is not the orchestrator's to call FM_TO, or nothing: the person's call, then for a deferral the
  # rating, the by-mistake answer, no answer being a yes, and the criteria refuted.
  finding_ships_not() {
    case "$FM_CALL" in ''|*:orchestrator) ;; *) printf "stands called to %s; the person's call stands until they make another" "${FM_CALL%%:*}"; return ;; esac
    [ "$FM_TO" = defer ] || return 0
    if [ "$FM_S" = S1 ]; then printf 'is rated S1'
    elif [ "$FR_M" != no ]; then printf '%s an agent could do this harm by plain mistake' "$([ "$FR_M" = yes ] && echo says || echo 'does not say whether')"
    elif [ -n "$FM_AC" ]; then printf 'says %s is not met' "${FM_AC//$'\n'/, }"; fi
  }
  finding_move_lines() {
    if ! bionic_need proof.sh cause_state; then
      poker_unloaded "lib/proof.sh" "finding-move with the same arguments"
    fi
    FM_WHY="$(finding_text "$FM_WHY_RAW")"; FM_SENT="$(finding_text "$FM_SENT_RAW")"
    if [ "$FM_SENT" = "-" ]; then
      die "REFUSED — '-' is what the continuation writes for a deferral with no sentence, so it cannot be one; nothing is written." no
      exit 1  # no lift: it would be read as no sentence
    fi
    plan_verb_open finding-move
    finding_read "$PV_PLAN" "$PV_REPO" "$FM_ID"
    case $? in
      0) FM_S="$FR_S"; FM_R="$FR_R" ;;
      2) poker_fold_unread "finding-move with the same arguments" ;;
      *) die "REFUSED — $FR_WHY; the plan is unchanged." no; exit 1 ;;  # no lift: there is no finding to call
    esac
    _proof_finding_item "$PV_PLAN" "$FM_ID" && FM_AC="$(proof_refutes "$PV_PLAN" "$FM_ID")" || poker_fold_unread "finding-move with the same arguments"
    line_field_v FM_OLD "$_PROOF_ITEM" to; line_field_v FM_CALL "$_PROOF_ITEM" mcall
    FM_NOT=""; case "$FM_TO:$FR_P:$FM_BY" in fix:asked:*|defer:asked:*) FM_NOT="is asked as $_PROOF_ASKED" ;; fix:*:?*|defer:*:?*) FM_NOT="$(finding_ships_not)" ;; esac
    if [ -n "$FM_NOT" ]; then
      die "REFUSED — $(clean "$FM_ID") $FM_NOT, so the call is theirs; nothing is written. Fix: $(finding_decide "$FM_ID")"
      exit 1
    fi
    if [ -n "$FM_ROW" ] && ! units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v r="$FM_ROW" '$1 == r { f = 1 } END { exit !f }'; then
      die "REFUSED — $FM_ROW is no row of the ## Tasks table of $PV_PLAN, and a finding is $([ "$FM_TO" = carried ] && echo carried || echo fixed) only by a row the plan carries; the plan is unchanged."
      exit 1
    fi
    # A landing settles by place too, so its mark can be wrong: a call to fix or defer takes it back, any
    # other is refused, naming that landing. line.sh is asked for by this function, since a fields library another
    # library loaded holds only the reader's text.
    if bionic_need line.sh line_settled_by && FM_BY_LANDING="$(line_settled_by "$PV_PLAN" findings "$FM_ID")" \
       && [ -z "$FM_WHY" ]; then
      die "REFUSED — $(clean "$FM_ID") was settled by the landing of ${FM_BY_LANDING% *} at ${FM_BY_LANDING#* }: that landing wrote it fixed and closed its ask, so only a move with its reason takes that back: bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$FM_ID") <fix|defer> --why '<why>'; the plan is unchanged."
      exit 1
    fi
    # A CARRY TO A ROW THAT WILL NOT LAND AGAIN closes at once: to a landed row it is that row's fix, written as a move
    # to fixed; to a dropped row nothing will land, so only its ask closes and the line records the person's choice.
    FM_ROW_ST=""
    [ "$FM_TO" != carried ] || FM_ROW_ST="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v r="$FM_ROW" '$1 == r { print $10; exit }')"
    [ "$FM_ROW_ST" != landed ] || FM_TO=fixed
    if [ -n "$FM_BY" ]; then
      FM_WHO=orchestrator; FM_SES="$(session_id 2>/dev/null)" || FM_SES=""
    else
      person_name "$PV_REPO" || { die "$PERSON_SAID"; exit 1; }
      FM_WHO="$PERSON_NAME"; FM_SES=""
    fi
    # A SENTENCE MOVES NOTHING: it is the orchestrator's, given before the release is asked, so it asks no words. Its
    # event restates where the finding stands (its newest `to=`, which the reader's standing fact keeps): none, the
    # an older registration's deferral or a call. One the person moved to fix, or moved to a row, is no carry, and is refused.
    if [ "$FM_TO" = stated ]; then
      FM_STAND="$FM_OLD"
      case "$FM_STAND" in
        ''|deferred|defer) : ;;
        fix) ! _proof_fix_ruled "$PV_PLAN" "$FM_ID" ;;
        *) false ;;
      esac || {
        die "REFUSED — $(clean "$FM_ID") stands moved to $FM_STAND, and a Known-limits sentence is a carried finding's; nothing is written. A move to fix or to a row is no carry: state the sentence of a deferred finding, or move this one again with finding-move."; exit 1; }
      FM_SHOWN="$(proof_finding_sentence "$PV_PLAN" "$FM_ID")" || poker_fold_unread "finding-move with the same sentence"
      if [ "${FM_SHOWN%%$'\t'*}" = never ] && [ -z "$FM_AC" ]; then
        die "REFUSED — $(clean "$FM_ID") is rated $FM_S $FM_R and stands $FR_P, and no page shows a Known-limits sentence for it: they print one that ships; nothing is written. Fix: once the person calls it to ship, the sentence goes with that call: bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$FM_ID") defer --why '<why>' '<sentence>' --starter person"
        exit 1
      fi
      proof_finding_event "$PV_PLAN" "ref=$FM_ID" ${FM_STAND:+"to=$FM_STAND"} "stated=$FM_SENT" "by=$FM_WHO" ${FM_SES:+"session=$FM_SES"} \
        || { die "REFUSED — the sentence of $(clean "$FM_ID") could not be written to the run's log of $PV_PLAN; nothing is written. Run again: bash ${HOOK_DIR}/session-poker.sh finding-move with the same sentence"; exit 2; }
      poker_then known_limits_called "$PV_PLAN" "$PV_REPO"
      say "finding-move — $(clean "$FM_ID") states its Known-limits sentence, by $(clean "$FM_WHO"); it stands where it stood${FM_STAND:+ ($FM_STAND)}, and release-approval says it."
      exit 0
    fi
    if [ -n "$FM_ROW" ]; then
      proof_finding_event "$PV_PLAN" "ref=$FM_ID" "to=$FM_TO" "row=$FM_ROW" "by=$FM_WHO" ${FM_SES:+"session=$FM_SES"}
    else
      # The person's call is theirs once they said yes to it at the prompt, so the hook after this call writes it.
      if [ -z "$FM_BY" ]; then
        acts_shown "$PV_PLAN" calls "-:$FM_ID:$FM_TO" || { die "REFUSED — Claude Code's prompt did not show the person this call on $(clean "$FM_ID"), so no yes to it is known; nothing is written. Fix: type it again, alone" no; exit 1; }  # no lift: the hook writes the call from the yes to it
        FM_LEAST=""; [ -z "$FM_S" ] || finding_cost "$PV_PLAN" "$FM_ID" || poker_fold_unread "finding-move with the same arguments"
        say "finding-move — $(clean "$FM_ID") to $FM_TO, by $(clean "$FM_WHO"): the call stands once this call returns, on their yes to it at Claude Code's prompt; this verb wrote nothing."
      else finding_call "$PV_PLAN" "$PV_REPO" "$FM_ID" "$FM_TO" "$FM_WHO" "$FM_WHY" "$FM_SENT" ${FM_SES:+"session=$FM_SES"}
        case $? in 0) ;; 2) poker_fold_unread "finding-move with the same arguments" ;; *) false ;; esac
      fi
    fi || { die "REFUSED — the move of $(clean "$FM_ID") could not be written to the run's log of $PV_PLAN (no record directory beside the plan, or the log cannot be written)."; exit 2; }
    if [ -n "$FM_BY" ]; then
      proof_owed close "$(carry_owed_key "$FM_ID")" "finding-move $FM_TO"
      [ "$FM_TO" != defer ] || proof_owed close "$(finding_owed_key "$FM_ID")" "finding-move defer"
    fi
    # A CARRY TO A ROW IS AN ANSWER, NOT AN END: the item stays open answered carry with the row named, and the
    # landing of that row closes it. The line is a record of the person's choice only; it is no move to fixed, so
    # the finding reads as before until the row lands.
    if [ "$FM_TO" = carried ] && [ "$FM_ROW_ST" = dropped ]; then
      poker_owed_close "$PV_REPO" "$(finding_owed_key "$FM_ID")" "finding-move carried $FM_ROW, dropped"
      say "finding-move — $(clean "$FM_ID") carried to $FM_ROW, by $(clean "$FM_WHO"): $FM_ROW is dropped and will not land, so its ask is closed now; the finding reads as before."
      exit 0
    fi
    if [ "$FM_TO" = carried ]; then
      proof_owed answer "$(finding_owed_key "$FM_ID")" carry "$FM_ROW lands"
      say "finding-move — $(clean "$FM_ID") carried to $FM_ROW, by $(clean "$FM_WHO"): its move is in the run's log. The finding stays open and closes when $FM_ROW lands."
      exit 0
    fi
    if [ -n "$FM_ROW" ]; then
      poker_owed_close "$PV_REPO" "$(finding_owed_key "$FM_ID")" "finding-move fixed $FM_ROW"
      poker_then known_limits_called "$PV_PLAN" "$PV_REPO"
      [ "$FM_ROW_ST" != landed ] || say "finding-move — $(clean "$FM_ID") carried to $FM_ROW, which has landed: the carry is that row's fix, written as a move to fixed, and its ask is closed now."
      say "finding-move — $(clean "$FM_ID") fixed by $FM_ROW, by $(clean "$FM_WHO"): its move is in the run's log. It reads fixed once $FM_ROW has landed green."
      exit 0
    fi
    if [ -n "$FM_BY" ]; then
      poker_then finding_called "$PV_PLAN" "$PV_REPO" "${FM_ID%#*}"
      say "finding-move — $(clean "$FM_ID") to $FM_TO, by $(clean "$FM_WHO"): its move is in the run's log."
    fi
    [ -z "$FM_LEAST" ] || say "finding-move — the least a fix costs now: $FM_LEAST."
    # A drop ends the fix of every cause its task was born of, so the others are named.
    [ "$FM_TO" != defer ] || while IFS=$'\t' read -r FM_T FM_O; do
      [ -z "$FM_T" ] || say "finding-move — $FM_T is its open fix task${FM_O:+, which fixes $(clean "$FM_O") too}, and this call drops none: bash ${HOOK_DIR}/session-poker.sh task-add $FM_T --drop --why '<why>'"
    done <<< "$(units_born_findings "$PV_PLAN" 2>/dev/null | awk -F'\t' -v f="$FM_ID" '$2 ~ /^(landed|dropped)$/ { next } $3 == f { t[++n] = $1; next }
      { o[$1] = o[$1] (o[$1] == "" ? "" : ", ") $3 } END { for (i = 1; i <= n; i++) print t[i] "\t" o[t[i]] }')"
    [ "$FM_OLD" != deferred ] || FM_OLD=defer
    # The way back from the person's call is theirs too, whoever made the old one.
    line_field_v FM_W "$_PROOF_ITEM" mwhy
    [ -z "$FM_W" ] && FM_W="'<why>'" || FM_W="$(printf %q "$(LC_ALL=C sed 's/\\\(.\)/\1/g' <<< "$FM_W")")"
    [ -n "$FM_BY" ] || FM_W="$FM_W --starter person"
    case "$FM_OLD" in defer|fix) poker_undo "session-poker.sh finding-move" "<id>=$FM_ID" "<its old place>=$FM_OLD --why $FM_W" ;; esac
    exit 0
  }

  # finding_disposition: one line per standing finding (`proof_findings_standing`), in its order:
  #
  #   finding <record>#<n> <S> user-facing=<on|off> record=<record> at=<path:line|-> row=<T<k>[,…]|—>
  #           state=<fix|unweighed|asked|waived|fixed|deferred> [stated="<sentence>"|stated=-] sentence="…" title="<title>"
  #
  # state is the owner's (`owed_findings_said`), defer said deferred. A deferral `owed_findings_settled` leaves out gets one
  # owed item, its carry's. The plan is not written; unread facts are said on stderr, and the return is 2.
  finding_disposition() {
    bionic_need proof.sh proof_registered && bionic_need owed.sh owed_findings_said \
      || poker_unloaded "lib/proof.sh or lib/owed.sh" release-approval
    DSP_DOCS="$(docs_root "$PV_REPO")"
    DSP_STAND="$(owed_findings_said "$PV_PLAN" "$PV_REPO" 2>/dev/null)" \
      && DSP_BY="$(owed_findings_settled "$PV_PLAN" "$PV_REPO" 2>/dev/null)" \
      || poker_fold_unread release-approval
    DSP_READS="$(review_readings "$PV_PLAN")" \
      || poker_fold_unread release-approval
    while IFS='	' read -r DSP_EV DSP_Q DSP_H; do
      [ -n "$DSP_EV" ] || continue
      if ! proof_registered "$PV_PLAN" "$DSP_DOCS" "$DSP_EV"; then
        say "review $(clean "$DSP_EV") ($DSP_Q) cannot be read: $(clean "$_PROOF_GOT")"
        continue
      fi
      DSP_GOT="${_PROOF_GOT//$'\t'/$'\037'}"
      while IFS=$'\037' read -r DSP_N DSP_S DSP_R DSP_W _ DSP_T DSP_SAID _; do
        [ -n "$DSP_N" ] || continue
        DSP_FID="$DSP_EV#$DSP_N"
        case $'\n'"$DSP_STAND" in
          *$'\n'"$DSP_FID "*) DSP_RX=$'\n'"$DSP_STAND"; DSP_RX="${DSP_RX#*$'\n'"$DSP_FID "}"; read -r _ _ DSP_P _ <<< "${DSP_RX%%$'\n'*}" ;;
          *) continue ;;
        esac
        DSP_ROWS=""; DSP_SET=""
        while IFS=$'\t' read -r DSP_RX DSP_MV DSP_EVT; do
          [ "$DSP_RX" = "$DSP_FID" ] || continue
          DSP_SET="$DSP_EVT"
          case "$DSP_MV,$DSP_ROWS," in -,*|*",$DSP_MV,"*) ;; *) DSP_ROWS="${DSP_ROWS:+$DSP_ROWS,}$DSP_MV" ;; esac
        done <<< "$DSP_BY"
        DSP_STATED=""
        # A cause with no call is the orchestrator's to weigh, and one asked has its decision, so nobody is asked here.
        DSP_STATE="$DSP_P"
        case "$DSP_P" in
          defer)
            DSP_STATE=deferred
            # An unruled deferral is a carry the run chose, an ask until the release's approval; a settled one owes
            # nothing.
            [ -n "$DSP_SET" ] \
              || proof_owed open --answers - "$(carry_owed_key "$DSP_FID")" "Carried $DSP_S finding" \
                   "$(clean "$DSP_FID") $DSP_S $DSP_R: $(clean "$DSP_T") — carried, not fixed; the release approval rules it"
            DSP_STATED="$(proof_finding_sentence "$PV_PLAN" "$DSP_FID" "$DSP_P")" || DSP_STATED=""
            DSP_STATED="${DSP_STATED#carried$'\t'}" ;;
        esac
        DSP_LINE="finding $DSP_FID $DSP_S user-facing=$DSP_R record=$DSP_EV at=$DSP_W row=${DSP_ROWS:-—} state=$DSP_STATE"
        if [ "$DSP_STATE" = deferred ]; then
          if [ -n "$DSP_STATED" ]; then DSP_LINE="$DSP_LINE stated=\"$DSP_STATED\""; else DSP_LINE="$DSP_LINE stated=-"; fi
        fi
        DSP_SAID=${DSP_SAID//\"/\'}
        say "$DSP_LINE sentence=\"$DSP_SAID\" title=\"$DSP_T\""
      done <<DSP_FINDINGS
$DSP_GOT
DSP_FINDINGS
    done <<DSP_READINGS
$DSP_READS
DSP_READINGS
    return 0
  }

  # release-check: runs the `release-check:` command of `.bionic/config.yaml` as the last release holds it
  # (`worktree_check_run`), BIONIC_CHECK_BASE the last release and BIONIC_CHECK_HEAD the working branch's head.
  # With `release-limits:` declared, the last release's copy runs that command and the head's own runs `release-check:`.
  # The last release is the nearest tag reachable from `integration-branch:` that is a proper ancestor of the working
  # head, else the plan's `base-sha:`. An empty range is refused.
  # Every run keeps its log, `release-check-<head>[-<n>].log` in the run's record: a `check-changed: <path>` line per
  # tracked path the command names and the range changes, `head=<40-hex> rc=<exit>`, then each run's judge. Exit 0 writes the
  # `kind=check` proof; any other prints the output and writes it with ` result=fail`. With no key it does nothing.
  poker_verb_release_check() {
    RC_CMD="$(config_value "$(project_root "$PWD")" release-check "" 2>/dev/null)"
    [ -n "$RC_CMD" ] || exit 0
    if ! bionic_need proof.sh proof_event \
       || ! declare -F proof_event >/dev/null 2>&1; then
      poker_unloaded "lib/proof.sh" "release-check with the same arguments"
    fi
    plan_verb_open release-check
    RC_WB="$(plan_working_branch "$PV_PLAN")"
    RC_CO=""; [ -z "$RC_WB" ] || RC_CO="$(proof_checkout "$PV_REPO" "$RC_WB")" || RC_CO=""
    RC_HEAD=""; [ -z "$RC_CO" ] || RC_HEAD="$(git -C "$RC_CO" rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)"
    case "$RC_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — no checkout of $PV_REPO has the plan's working-branch ${RC_WB:-(none named)} checked out, so there is no head to check; nothing was run and the plan is unchanged." no
        exit 1 ;;  # no lift: there is no head to check
    esac
    # The command runs on the head alone, so it never reads uncommitted changes as the head's; the index is refreshed
    # first, so a stat-only change is no change.
    git -C "$RC_CO" update-index -q --refresh >/dev/null 2>&1
    if ! git -C "$RC_CO" diff-index --quiet HEAD -- 2>/dev/null \
       || [ -n "$(git -C "$RC_CO" ls-files --others --exclude-standard 2>/dev/null)" ]; then
      die "REFUSED — the working checkout $RC_CO has uncommitted changes, so the check would not read the head $RC_HEAD alone; commit them and run release-check again. Nothing was run and the plan is unchanged."
      exit 1
    fi
    release_base "$PV_PLAN" "$RC_CO" "$RC_HEAD"
    RC_IB="$RB_IB"; RC_BASE="$RB_BASE"; RC_FROM="$RB_FROM"; RC_BS="$RB_BS"
    if [ -z "$RC_BASE" ]; then
      die "REFUSED — no tag reachable from the plan's integration-branch (${RC_IB:-none named}) is a proper ancestor of the working head and its base-sha (${RC_BS:-none}) is no commit here, so the release range has no start; nothing was run and the plan is unchanged." no
      exit 1  # no lift: there is no range to check
    fi
    if [ "$(git -C "$RC_CO" rev-list --count "$RC_BASE..$RC_HEAD" 2>/dev/null)" = 0 ]; then
      die "REFUSED — the release range ${RC_BASE:0:12}..${RC_HEAD:0:12} ($RC_FROM) holds no commit, so there is nothing for the check to judge; name the last release as the plan's base-sha, or tag it. Nothing was run and the plan is unchanged."
      exit 1
    fi
    # The check's own files: each word of the command naming one tracked file, read literally (no glob), that the
    # range changes. The case arm opens with `(`: bash 3.2 reads an unopened arm's `)` inside `$( )` as its end.
    RC_CHG="$(set -f
      for RC_W in $RC_CMD; do
        RC_P="$(git --literal-pathspecs -C "$RC_CO" ls-files --full-name --error-unmatch -- "$RC_W" 2>/dev/null)" || continue
        case "$RC_P" in (''|*"
"*) continue ;; esac
        git --literal-pathspecs -C "$RC_CO" diff --quiet "$RC_BASE" "$RC_HEAD" -- "$RC_P" >/dev/null 2>&1 \
          || printf 'check-changed: %s\n' "$RC_P"
      done | awk '!seen[$0]++')"
    # The last release's copy judges, so a head cannot pass by rewriting its check. Where the project declares the
    # limits apart, that copy holds those alone, and first, so the log's first figure is its own; the head's judges the rest,
    # for a reading the head mended would refuse it in the old copy.
    RC_LIM="$(config_value "$PV_REPO" release-limits "" 2>/dev/null)"; RC_OUT=""; RC_RC=0; RC_BYS=""; RC_BAD=""
    for RC_KEY in ${RC_LIM:+release-limits} release-check; do
      RC_BY="$RC_BASE"; RC_WHO="$RC_FROM"
      case "$RC_KEY$RC_LIM" in release-check?*) RC_BY="$RC_HEAD"; RC_WHO="the head's own copy" ;; esac
      if ! worktree_check_run "$PV_REPO" "$PV_PLAN" "$RC_BY" "$RC_BASE" "$RC_HEAD" "$RC_CO" "" "$RC_KEY"; then
        die "REFUSED — the declared $RC_KEY ($(clean "$WT_CHECK_CMD")) cannot be run as ${RC_BY:0:12} ($RC_WHO) holds it: $(clean "$WT_CHECK_OUT"). No proof was written; mend that and run release-check again." no
        exit 1  # no lift: the check gave no result
      fi
      RC_OUT="${RC_OUT:+$RC_OUT$'\n'}$WT_CHECK_OUT"
      RC_BYS="${RC_BYS}judged-by=$WT_CHECK_JUDGE ($RC_WHO) rc=$WT_CHECK_RC"$'\n'"command: $WT_CHECK_CMD"$'\n'
      [ "$WT_CHECK_RC" -ne 0 ] || continue
      [ "$RC_RC" -ne 0 ] || RC_RC="$WT_CHECK_RC"
      RC_BAD="${RC_BAD:+$RC_BAD, and }the declared $RC_KEY ($(clean "$WT_CHECK_CMD")), judged-by=${WT_CHECK_JUDGE:0:12}, exited $WT_CHECK_RC"
    done
    # What the check left (`_wt_check_left`): the checkout's HEAD where it was and no tracked file changed, or it is
    # refused as a failing check, with its log and a result=fail fact.
    git -C "$RC_CO" update-index -q --refresh >/dev/null 2>&1
    RC_LEFT=""; RC_NOW="$(git -C "$RC_CO" rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)"
    [ "$RC_NOW" = "$RC_HEAD" ] || RC_LEFT="moved the head of $RC_CO from ${RC_HEAD:0:12} to ${RC_NOW:-<none>}"
    git -C "$RC_CO" diff-index --quiet HEAD -- 2>/dev/null \
      || RC_LEFT="${RC_LEFT:+$RC_LEFT and }left tracked files changed in $RC_CO (git -C $RC_CO status)"
    RC_WAVE="$(proof_plan_slug "$PV_PLAN")"
    RC_DOCS="$(docs_root "$PV_REPO")"
    RC_REL="record/$RC_WAVE/release-check-$RC_HEAD.log"; RC_NTH=1
    while [ -e "$RC_DOCS/$RC_REL" ]; do RC_NTH=$((RC_NTH + 1)); RC_REL="record/$RC_WAVE/release-check-$RC_HEAD-$RC_NTH.log"; done
    RC_LOG="$RC_DOCS/$RC_REL"
    RC_SAID=""; [ -z "$RC_CHG" ] || RC_SAID=" $(printf '%s\n' "$RC_CHG" | tr '\n' ' ' | sed 's/ $//')"
    if [ "$RC_RC" -ne 0 ]; then
      [ -z "$RC_OUT" ] || printf '%s\n' "$RC_OUT"
    fi
    if ! mkdir -p "${RC_LOG%/*}" 2>/dev/null \
       || ! { [ -z "$RC_CHG" ] || printf '%s\n' "$RC_CHG"
              printf 'head=%s rc=%s\nbase=%s (%s)\n%s' "$RC_HEAD" "$RC_RC" "$RC_BASE" "$RC_FROM" "$RC_BYS"
              [ -z "$RC_LEFT" ] || printf 'check-dirtied: the check %s\n' "$RC_LEFT"
              printf '\n'
              [ -z "$RC_OUT" ] || printf '%s\n' "$RC_OUT"; } > "$RC_LOG" 2>/dev/null; then
      poker_unwritten "the log $RC_LOG of the check, which exited $RC_RC (the plan is unchanged.$RC_SAID)" "" 1
    fi
    if [ "$RC_RC" -ne 0 ] || [ -n "$RC_LEFT" ]; then
      if ! proof_event "$PV_PLAN" kind=check "head=$RC_HEAD" "evidence=$RC_REL" result=fail; then
        die "REFUSED — the declared release-check ($(clean "$RC_CMD")) exited $RC_RC over ${RC_BASE:0:12}..${RC_HEAD:0:12} ($RC_FROM), and its failing fact could not be appended to the run's log of $PV_PLAN; its log is $RC_LOG.$RC_SAID" no
        exit 1  # no lift: the check failed, whatever is said of it
      fi
      if [ -n "$RC_LEFT" ]; then
        die "REFUSED — check-dirtied: the declared release-check ($(clean "$RC_CMD")) $RC_LEFT, as land refuses a check that does; its log $RC_REL and a result=fail check fact at ${RC_HEAD:0:12} were written. Put back what it changed, make the check change nothing, and run release-check again.$RC_SAID" no
        exit 1  # no lift: its failing result is written already
      fi
      die "REFUSED — $RC_BAD over ${RC_BASE:0:12}..${RC_HEAD:0:12} ($RC_FROM); its log $RC_REL and a result=fail check fact at that head were written. Fix what it names, commit, and run release-check again.$RC_SAID" no
      exit 1  # no lift: its failing result is written already
    fi
    if ! RC_AT="$(proof_attested check "$RC_LOG" "$RC_CO")"; then
      die "REFUSED — $(clean "$RC_AT"). The plan is unchanged." no
      exit 1  # no lift: the log gave no head to prove
    fi
    if ! proof_event "$PV_PLAN" kind=check "head=$RC_AT" "evidence=$RC_REL"; then
      poker_unwritten "the check proof at ${RC_AT:0:12} in the run's log of $PV_PLAN (its log is $RC_LOG)" "release-check with the same arguments" 1
    fi
    say "release-check — kind=check head=$RC_AT base=$RC_BASE ($RC_FROM) evidence=$RC_REL: written to the run's log.$RC_SAID"
    owed_findings_said "$PV_PLAN" "$PV_REPO" 2>/dev/null | while IFS= read -r _rc_f; do
      case "$_rc_f" in *' fixed "'*) ;; *) say "release-check — finding $(clean "$_rc_f")" ;; esac
    done
    release_deferrals "$PV_PLAN" "$RC_CO/CHANGELOG.md"
    landing_report "$(_wt_proofs_path "$PV_REPO" "$PV_PLAN")" "$(cd "$PV_REPO" 2>/dev/null && pwd -P)" yes \
      | while IFS= read -r _rc_l; do say "release-check — $_rc_l"; done
    exit 0
  }

  # regression-run: the follower's line (lib/follow.sh `follow_said`): the newest version, the newest proven one and
  # the follower's state. It starts nothing: the follower alone runs the whole suite.
  poker_verb_regression_run() {
    poker_need follow.sh follow_said regression-run
    plan_verb_open regression-run
    say "regression-run — $(follow_said "$PV_PLAN" "$PV_REPO")"
    exit 0
    # Never reached: the release check at the last release still lists this copy as kept, and refuses while none stands.
    gate_ask_into "$PV_PLAN"
  }

  # record-check <record> [<question>]: the form check registration runs over a record, run alone; it writes nothing, and
  # reads the run only for `record_form`. A record with a flush-left `reviewed:` line, or a question, is a review, held by `proof_reading`
  # and its findings reader and, for adversarial and structure and for any record that writes causes or findings, the lines
  # the severity scale is pushed for; any other is a walk or evidence record, held by `proof_verdicts` and `walk_head`. What it leaves to
  # registration is what needs the run: the reader's roster row, the head, the structure review's calls and a walk's
  # criteria against the plan. A record named cuts.md is the cuts record, held by `proof_cuts`: each line's form, and
  # each red log failing under the section it names; what needs the merge's commits is the landing's cut lint.
  poker_verb_record_check() {
    local rec="$RK_REC" real q="$RK_Q" sev="" rs bad="" repo kind=walk
    poker_need proof.sh proof_reading "record-check $RK_REC${RK_Q:+ $RK_Q}"
    repo="$(project_root "$PWD")"
    if [ -f "$rec" ]; then real="$rec"; else real="$(docs_root "$repo")/$rec"; fi
    if [ ! -f "$real" ] || [ ! -r "$real" ]; then
      die "REFUSED — the record $(clean "$rec") does not exist or cannot be read (looked at $(clean "$real")); name a path, or one under the docs root such as record/<wave>/<file>.md. Nothing was checked; run again: session-poker.sh record-check <a record that exists>" no
      exit 1  # no lift: there is no record to check
    fi
    if [ -z "$q" ] && [ "${real##*/}" = cuts.md ]; then
      rs="$(proof_cuts "$real" "$(docs_root "$repo")")" || {
        die "REFUSED — the cuts record $(clean "$rec"), $(clean "$rs"). Nothing was written; fix the line, then run again: session-poker.sh record-check $RK_REC" no
        exit 1  # no lift: the answer is the whole act, and a yes changes no record
      }
      say "record-check — $(clean "$rec"): the cuts record, form held ($rs lines in the forms; a cut's sections and gone-with code are held at the merge)."
      exit 0
    fi
    if [ -n "$q" ] || awk '/^reviewed:[ \t]/ { f = 1; exit } END { exit !f }' "$real" 2>/dev/null; then kind=review; fi
    if [ "$kind" = review ]; then
      [ -n "$q" ] || q="$(awk '/^reviewed:[ \t]/ { if (n++) exit } n && /^question:/ { sub(/^question:[ \t]*/, ""); sub(/[ \t]+$/, ""); print; exit }' "$real" 2>/dev/null)"
      case "$q" in adversarial|structure) sev=1 ;; *) ! /usr/bin/grep -qE '^(causes?|findings?):[ \t]+[0-9]' "$real" || sev=1 ;; esac
      rs="$(proof_reading "$real" "$q" "$BIONIC_LIB/../../context/checks-structure.md" "$sev" "")" && rs="$(proof_refuted_held "$real" "$q")" || bad="$(clean_whole "$rs")."
      [ -z "$bad" ] || {
        die "REFUSED — $bad Nothing was written. $(record_form "$repo" "$real" "$q"); fix the record, then run again: session-poker.sh record-check $RK_REC${RK_Q:+ $RK_Q}" no
        exit 1; }  # no lift: the answer is the whole act, and a yes changes no record
      say "record-check — $(clean "$rec"): a review of $q, form held (its reader, head and calls are held at registration)."
      exit 0
    fi
    if ! rs="$(proof_verdicts "$real")"; then
      die "REFUSED — $(clean_whole "$rs"). Nothing was written; fix the record, then run again: session-poker.sh record-check $RK_REC${RK_Q:+ $RK_Q}" no
      exit 1  # no lift: the answer is the whole act, and a yes changes no record
    fi
    if ! rs="$(walk_head "$real" "$repo" "$(git -C "$repo" rev-parse HEAD 2>/dev/null)")"; then
      die "REFUSED — $(clean_whole "$rs"). Nothing was written; fix the record, then run again: session-poker.sh record-check $RK_REC${RK_Q:+ $RK_Q}" no
      exit 1  # no lift: the answer is the whole act, and a yes changes no record
    fi
    say "record-check — $(clean "$rec"): a verdict record, form held (its criteria are held against the plan at registration)."
    exit 0
  }
