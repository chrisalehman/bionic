# shellcheck shell=bash
# hooks/poker/proof.sh — the proof verbs: approve, bypass, end, proof-add, waive, finding-move, release-check,
# and regression-run. A part of hooks/session-poker.sh, which sets every global and loads it: functions only.

# A deferred finding's changelog sentence rides its deferral as `stated=`, folded to one line by `deferral_fold` and
# escaped by `deferral_escape`; `release-check` prints each deferral stated or unstated.
deferral_fold() {  # <text> -> its white space and control characters folded to single spaces, trimmed: lib/said.sh's one fold
  bionic_need said.sh said_fold
  said_fold "$1"
}
# A person's quoted message is one log field only once its line breaks are folded, by the fold lib/said.sh matches
# through. With no jq, or a fold that leaves nothing, the text prints as given.
poker_one_line() {  # <text> -> the text, its line breaks folded by lib/said.sh's one fold
  local f
  case "${1:-}" in *$'\n'*|*$'\r'*) ;; *) printf '%s' "${1:-}"; return 0 ;; esac
  f="$(deferral_fold "$1")" && [ -n "$f" ] || f="$1"
  printf '%s' "$f"
}
deferral_escape() {  # <folded sentence> -> as the plan holds it: \ for a backslash, \" for a quote
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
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

# A run the gate did not admit exits 0 having run nothing (tests/run.sh, booked.sh, regression-run) and appends one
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
poker_note_tell() {  # <line> -> the caller's note gets it, when the caller named one; always 0
  [ -z "${BIONIC_NOT_ADMITTED:-}" ] || printf '%s\n' "$1" >> "$BIONIC_NOT_ADMITTED" 2>/dev/null
  return 0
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
  poker_hold_make || { die "REFUSED — no hold could be made in ${TMPDIR:-/tmp} to compose $2's lines, or lib/log.sh cannot be loaded from $BIONIC_LIB; nothing is written. Fix: make ${TMPDIR:-/tmp} writable or reinstall the plugin, then run again: bash $HOOK_DIR/session-poker.sh $2 <the same arguments>"; exit 2; }
  out="$(poker_held "$1")"; rc=$?
  [ ! -f "$POKER_HOLD.then" ] || while IFS= read -r l; do then+=("$l"); done < "$POKER_HOLD.then"
  rm -f "$POKER_HOLD.then"
  if [ "$rc" -ne 0 ]; then rm -f "$POKER_HOLD"; [ -z "$out" ] || printf '%s\n' "$out"; exit "$rc"; fi
  if ! poker_hold_put; then
    die "REFUSED — $2's lines could not be appended to the run's log of ${PV_PLAN:-the bound plan} (no record directory beside the plan, or the log cannot be written); nothing is written. Fix: make the record directory beside the plan writable, then run again: bash $HOOK_DIR/session-poker.sh $2 <the same arguments>"
    exit 2
  fi
  [ "${#then[@]}" -eq 0 ] || "${then[@]}"
  [ -z "$out" ] || printf '%s\n' "$out"
  exit 0
}
poker_lines_open() {  # A reply opens the plan once.
  [ -n "${RP_MSG:-}" ] && [ -n "${PV_PLAN:-}" ] || plan_verb_open "$1"
}
# poker_answer <key> <verb> -> PA_WORDS, PA_MSG, PA_SES: the message the reply read, else the person's answer to <key>
# (lib/said.sh said_answer); 1 none yet and 2 unread, both refused; 3 no ask of <key> that states its answers.
poker_answer() {
  local rc
  PA_WORDS="${RP_TEXT:-}"; PA_MSG="${RP_MSG:-}"; PA_SES="${RP_SES:-}"
  [ -z "$PA_MSG" ] || return 0
  bionic_need said.sh said_answer || { die "REFUSED — lib/said.sh cannot be loaded from $BIONIC_LIB; nothing was written. Fix: reinstall the plugin, then run again."; return 2; }
  said_answer "$1" "$PV_PLAN" "$PV_REPO"; rc=$?
  case "$rc" in
    0) PA_WORDS="$SAID_WORDS"; PA_MSG="$SAID_REPLY"; PA_SES="$SAID_SESSION" ;;
    1) die "REFUSED — no answer to $1 yet: no message the person typed after its ask is one of its answers. Nothing was written. needs: the person — their answer; then run again: session-poker.sh $2" ;;
    2) die "REFUSED — the conversation's record could not be read, so no answer to $1 is known; nothing was written. run again: session-poker.sh $2" ;;
  esac
  return "$rc"
}
# poker_asked <verb> <key> [<answers> <title> <question>]: an act on the person's answer, with no ask of it open,
# opens the ask, or its caller did, and ends there (exit 0) saying what to ask; the act runs again on their reply.
# An ask left open stating no answers is drawn again (sum `asked`), since no reply could ever answer it.
poker_asked() {
  [ $# -lt 5 ] || proof_owed open --answers "$3" "$2" "$4" "$5" asked
  if [ -z "${OWED_PROMPT:-}" ]; then
    die "REFUSED — no ask of $2 is open, and none could be opened in the run's log of $PV_PLAN; nothing is recorded. Fix: make the record directory beside the plan writable, then run the same command again."
    exit 2
  fi
  say "$1 — asked: nothing is recorded, and the ask $2 is open. Ask the person: $OWED_PROMPT On their reply, typed after this, run the same command again."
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
# finding_ask_open <record>#<n> <S> <reach> <title> <question> [<drawn sum>]: the ask of a finding to fix, its answers
# fix and defer.
finding_ask_open() {
  local dec="the person's: fix it, defer it, or waive $5" ans="fix;defer"
  [ "$2" != S1 ] || { dec="the person's: fix it or waive $5 (an S1 is never deferred)"; ans=fix; }
  OWED_ROOT="$PV_REPO" owed_open --answers "$ans" "$(finding_owed_key "$1")" "Finding $2 needs a ruling" \
    "$(clean "$1") $2 $3: $(clean "$4") — $dec" ${6:+"$6"} >/dev/null 2>&1 || :
}
# carry_owed_key <record>#<n> -> the register's key of a carry no person ruled: `finding_owed_key`'s identity under
# `carry:`, so the finding's own ruling item and its carry are two needs, never one key.
carry_owed_key() {
  local k; k="$(finding_owed_key "$1")"
  printf 'carry:%s' "${k#finding:}"
}

# release_deferrals <plan> <changelog file> -> a line `release-check — deferral <id>: stated|unstated|unread`
# for each standing deferral (`proof_findings_standing`), its sentence and the changelog both folded by
# `deferral_fold`; unread when its sentence could not be loaded. Refuses nothing: the caller's exit is not read from it.
release_deferrals() {
  local plan="$1" cl="$2" DS_CL="" _id _s _r _p _t DS_ST DS_ANS DS_RC
  [ -f "$cl" ] && DS_CL="$(deferral_fold "$(cat "$cl")")"
  proof_findings_standing "$plan" 2>/dev/null | while read -r _id _s _r _p _t; do
    [ "$_p" = defer ] || continue
    DS_ST="$(proof_finding_stated "$plan" "$_id")"; DS_RC=$?
    if [ "$DS_RC" -eq 2 ]; then say "release-check — deferral $(clean "$_id"): unread"; continue; fi
    [ "$DS_RC" -eq 0 ] || continue
    DS_ANS=unstated; DS_ST="$(deferral_fold "$DS_ST")"
    [ -n "$DS_ST" ] && case "$DS_CL" in *"$DS_ST"*) DS_ANS=stated ;; esac
    say "release-check — deferral $(clean "$_id"): $DS_ANS"
  done
}

# The critic's evidence record carries the verdicts its registration writes into the matrix: the first table whose
# header names AC and verdict and one `verdict:` line, outside fences, as PROOF_RECORD_SHAPE says.
# proof_verdicts <record> -> `wave<TAB><verdict>`, then `<AC><TAB><VERDICT>` per row, exit 0; or the refusal, exit 1:
# an empty cell, a criterion twice, a verdict in other words, no row, no verdict: line or two of them.
PROOF_RECORD_SHAPE='a markdown table whose header row names the columns AC and verdict, one row per criterion, each verdict one of CONFIRMED, REFUTED, UNVERIFIABLE or WAIVED in any case, and one flush-left line: verdict: <VERDICT>[ — <finding>]'
_PROOF_VERDICTS_AWK='
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function word(v) { v = toupper(match(v, /[A-Za-z]+/) ? substr(v, RSTART, RLENGTH) : "")
      return (v ~ /^(CONFIRMED|REFUTED|UNVERIFIABLE|WAIVED)$/) ? v : "" }
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^verdict:/ { nv++; w = $0; sub(/^verdict:/, "", w); if (nv == 1) { wv = trim(w); ww = word(wv); if (ww != "") sub(/[A-Za-z]+/, ww, wv) } next }
    each && /^[A-Za-z]+-[0-9][0-9.]*:/ { a = substr($0, 1, index($0, ":") - 1); v = word(substr($0, length(a) + 2))
      if (v != "" && !(a in lseen)) { lseen[a] = 1; lrows = lrows a "\t" v "\n" } ; next }
    /^[ \t]*\|/ {
      if (done) next
      n = split($0, c, "|")
      if (!hdr) {
        ca = 0; cv = 0
        for (j = 2; j < n; j++) { h = tolower(trim(c[j])); if (h == "ac" && !ca) ca = j; if (h == "verdict" && !cv) cv = j }
        if (ca && cv) hdr = 1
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
    hdr && !done { done = 1 }
    END {
      if (each) { n = split(rows, r, "\n"); for (i = 1; i < n; i++) { split(r[i], f, "\t"); v = word(f[2]); if (v != "") print f[1] "\t" v }
        n = split(lrows, r, "\n"); for (i = 1; i < n; i++) { split(r[i], f, "\t"); if (!(f[1] in seen)) print r[i] }; exit }
      if (!hdr) { print "E\tnotable"; exit }
      if (bad != "") { print "E\t" bad; exit }
      if (!nr) { print "E\tnorows"; exit }
      if (nv == 0 || wv == "") { print "E\tnowave"; exit }
      if (nv > 1) { print "E\twavetwice\t" nv; exit }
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
    E$'\t'wavetwice$'\t'*) m="the evidence record $1 gives ${out##*$'\t'} verdict: lines, and the wave has one" ;;
    E*|'') m="the evidence record $1 cannot be read for its verdicts" ;;
    *) printf '%s\n' "$out"; return 0 ;;
  esac
  printf '%s; a record carries %s' "$m" "$PROOF_RECORD_SHAPE"
  return 1
}
# proof_row_verdicts <record> -> `<AC><TAB><VERDICT>` per row of that table, then of `<AC>: <VERDICT>` lines; no refusal.
proof_row_verdicts() { awk -v each=1 "$_PROOF_VERDICTS_AWK" "$1" 2>/dev/null; }

# walk_head <record> <repository> <working head> -> the 40-hex head; exit 1 printing the refusal. A flush-left
# `head: <sha>` line outside fences names it and must be on the working branch's history; none is the working head.
walk_head() {
  local h hh
  h="$(awk '/^[ \t]*```/ { f = !f; next } !f && /^head:[ \t]/ { sub(/^head:[ \t]+/, ""); sub(/[ \t].*$/, ""); print; exit }' "$1" 2>/dev/null)"
  if [ -z "$h" ]; then printf '%s' "$3"; return 0; fi
  hh=""
  case "$h" in *[!0-9a-fA-F]*) : ;; ?????*) hh="$(git -C "$2" rev-parse --verify -q "$h^{commit}" 2>/dev/null)" ;; esac
  if [ -z "$hh" ] || ! git -C "$2" merge-base --is-ancestor "$hh" "$3" 2>/dev/null; then
    printf 'the walk record %s says head: %s, which is no commit on the working branch (at %s); write the head the walk read, or no head: line for the working head' \
      "$1" "$h" "${3:0:12}"
    return 1
  fi
  printf '%s' "$hh"
}

# walk_settle <plan> <evidence> < verdicts -> WALK_DONE, WALK_LEFT (ids a line: a name may hold spaces), WALK_WAVE;
# exit 1 with WALK_WHY. In the caller's shell. A CONFIRMED row naming a plan criterion is a proof; the record holds every
# plan criterion a standing walk proof names, read before the new walk is pending, so none is taken from under one.
walk_settle() {
  local plan="$1" ev="$2" ac v known facts walked named=$'\n' left=""
  WALK_DONE=""; WALK_LEFT=""; WALK_WAVE=""; WALK_WHY=""
  _proof_reader_load && known="$(reader_criteria "$plan" 2>/dev/null)" || known=""
  proof_facts_at "$(proof_run_plan "$plan")" || { WALK_WHY="the run's facts cannot be read, so the standing walk cannot be judged"; return 1; }
  walked="$(_proof_facts_awk -F'|' "$(proof_fact_awk)"'ev() == "proof" { k = line_kv("kind"); e = line_kv("evidence"); a = line_kv("ac")
      if (k == "walk") w[e] = 1; else if (k == "" && a != "") by[a] = e }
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
    if [ "$v" = CONFIRMED ]; then WALK_DONE="${WALK_DONE:+$WALK_DONE$'\n'}$ac"; else WALK_LEFT="${WALK_LEFT:+$WALK_LEFT$'\n'}$ac"; fi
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
# walk_append -> the walk's proof, then one proof per criterion it confirms, appended to the run's log by the proof
# library's one writer; 1 when the walk's own proof could not be.
walk_append() {
  local ac
  if ! proof_event "$WALK_PLAN" "${WALK_EV[@]}"; then
    die "REFUSED — the walk proof at ${WALK_HEAD:0:12} could not be appended to the run's log of $WALK_PLAN; the plan is unchanged."
    return 1
  fi
  while IFS= read -r ac; do
    [ -n "$ac" ] || continue
    proof_event "$WALK_PLAN" "ac=$ac" "evidence=$WALK_REL" \
      || say "the walk is registered, but the proof of $ac could not be appended to the run's log: register the walk again."
  done <<< "$WALK_DONE"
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
  printf 'the walk discharged %s (%s); left as they stood: %s; record: %s; verdict: %s' \
    "$(_walk_ids "${WALK_DONE:-no criterion}")" "${WALK_N:-0}" "$(_walk_ids "${WALK_LEFT:-none}")" "$1" "$WALK_WAVE"
}
_walk_ids() { printf '%s\n' "$1" | awk 'NF { printf "%s%s", (n++ ? "; " : ""), $0 }'; }   # <ids, one per line> -> one line

# whole_run_at_head <docs> <wave> <head> <checkout> [<command>] -> rc 0 when the head has its whole run or one is
# running: WRA_LOG the docs-relative regression-run log at <head> (of <command> alone when named, its line 2), else
# empty with an open whole request at the gate for <checkout>. rc 1 when neither.
whole_run_at_head() {
  local l
  WRA_LOG=""
  for l in "$1/record/$2/regression-run-$3"*.log; do
    [ -f "$l" ] || continue
    [ -z "${5:-}" ] || [ "$(sed -n 2p "$l" 2>/dev/null)" = "command: $5" ] || continue
    WRA_LOG="${l#"$1"/}"; return 0
  done
  declare -F gate_whole_open >/dev/null 2>&1 && gate_whole_open "$4"
}

  # approve: one `approval key=<name> by=<git user> [head=] said=<reply> message=<id> [sum=] [why=]` event, never the plan.
  #   plan, step0-2  key step3 for plan; once on the step cards' asks, which close, or again on plan-amend's own ask
  #                  (approve:amend), which alone closes.
  #   any other      a row's `approval:<name>` or the release (with its settlement), again only past the head the
  #                  standing one names. A decision's approval rules it in the same act, both or neither.
  #   raise <a> <n>  one raise event: <n>, standing in the words, above the stated allowance <a>.
  poker_verb_approve() { poker_verb_held approve_lines approve; }
  approval_one_field() {  # <text>… -> exits refused when one carries a line break
    case "$*" in
      *$'\n'*|*$'\r'*)
        die "REFUSED — an approval is one field of the run's log, and the reply carries a line break; give it on one line. Nothing was appended."
        exit 1 ;;
    esac
  }
  approval_who() {  # -> AP_WHO, the project's git user, or exits refused
    AP_WHO="$(git -C "$PV_REPO" config user.name 2>/dev/null)"
    if [ -z "$AP_WHO" ] || ! plan_verb_value_ok "$AP_WHO"; then
      die "REFUSED — the project has no usable git user name (git config user.name) to record as the approver; nothing was appended."
      exit 1
    fi
  }
  # The release's answer leaves the machine: a bare whole word settles it only if no other ask that states that word
  # was open when the person typed it, however long before it is read: the word's meaning was fixed then.
  release_taken() {  # <typed> <word> <at> -> RT_SAID, the refusal's words; 1 when the word settles the release
    case "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" in release:*|[0-9]*) return 1 ;; esac
    RT_SAID="$(owed_lines "$PV_PLAN" "$PV_REPO" 2>/dev/null | RT_W="$2" RT_T="$3" awk -F'|' "$_READER_AWK$_OWED_OPEN_AWK"'
      line_kv("key") !~ /^(reply|approve):release$/ { ask_held(ENVIRON["RT_T"]) }
      END { w = ENVIRON["RT_W"]; for (a in HELD) if ((a == w || substr(a, length(a) - length(w) - 1) == ": " w) && (!m || HELD[a] < m)) m = HELD[a]
        if (m) { $0 = HL[m]; p = line_kv("prompt"); printf "\"%s\" was typed while %s stated it too%s So the person types \"release: %s\" for the release.", w, line_kv("key"), (p == "" ? "." : ": " p), w } }')"
    [ -n "$RT_SAID" ]
  }
  release_next() {  # -> SAID_*, the earliest unused answer to approve:release no other ask took as it was typed; 1 none
    local a t
    a=$'\n'"$(owed_answers_of approve:release "$PV_PLAN" "$PV_REPO" 2>/dev/null)"$'\n'
    said_messages approve:release "$PV_PLAN" "$PV_REPO" || return 1
    while IFS=$'\037' read -r SAID_SESSION SAID_MESSAGE SAID_WORDS SAID_NUM SAID_AT t; do
      case "$a" in *$'\n'"$SAID_WORDS"$'\n'*) release_taken "$t" "$SAID_WORDS" "$SAID_AT" || { SAID_REPLY="$SAID_MESSAGE $t"; return 0; } ;; esac
    done <<< "$SAID_LINES"
    return 1
  }
  # approval_read -> AP_REPLY, AP_MSG, and AP_N for a slot's number: the person's first unused answer to AP_RK
  # (lib/said.sh), the answer its round states, else refused. A card's numbered answer gives only as approve or confirm:
  # one the release card offers to withhold gives nothing here, and the reply verb records it.
  approval_read() {
    local rc
    bionic_need said.sh said_answer || { die "REFUSED — lib/said.sh cannot be loaded from $BIONIC_LIB; nothing was appended. Fix: reinstall the plugin, then run again."; return 2; }
    said_answer "$AP_RK" "$PV_PLAN" "$PV_REPO"; rc=$?
    [ "$rc$AP_NAME" != 0release ] || ! release_taken "${SAID_REPLY#* }" "$SAID_WORDS" "$SAID_AT" || release_next || rc=5
    [ "$rc" != 0 ] || [ -n "$AP_D" ] || [ -n "$SAID_NUM" ] || case "${SAID_WORDS##*: }" in [!0-9]*|[0-9]*' approve'|[0-9]*' confirm') ;; *) rc=4 ;; esac
    case "$rc" in
      0) AP_REPLY="$SAID_WORDS"; AP_MSG="$SAID_REPLY"; AP_N="$SAID_NUM"; AP_NUM="$AP_N"; return 0 ;;
      1) die "REFUSED — no answer to $AP_RK yet: no message the person typed after its ask is one of its answers. Nothing was appended. needs: the person — their answer; then run again: session-poker.sh approve $AP_NAME" ;;
      2) die "REFUSED — the conversation's record could not be read, so no answer to $AP_RK is known; nothing was appended. run again: session-poker.sh approve $AP_NAME"; return 2 ;;
      3) case "$AP_NAME" in plan) rc="card.sh step3 or plan-amend" ;; step?) rc="card.sh $AP_NAME" ;; standing.*) rc="standing give or lift" ;;
           copy:*) poker_asked approve "$AP_RK" "$(said_approval_answers "$AP_NAME")" "approval: $AP_NAME" "Keep $AP_NAME, a copy the copies check found?" ;;
           D*) rc="decisions put $AP_NAME" ;; *) rc="a row that waits on it, or release-approval," ;; esac
         die "REFUSED — no ask of $AP_RK that states its answers is open, so no reply gives it; nothing was appended. Fix: $rc opens it, and the person answers it." ;;
      5) die "REFUSED — $RT_SAID Nothing was appended. needs: the person — their answer; then run again: session-poker.sh approve release" ;;
      *) die "REFUSED — the person's answer to $AP_RK does not give $AP_NAME; it stays open for session-poker.sh reply. Nothing was appended." ;;
    esac
    return 1
  }

  poker_verb_plan_amend() {
    local sum
    plan_verb_open plan-amend
    amend_read
    sum="$(cksum < "$PV_PLAN")"
    diff -u --label approved --label amended "${AM_KEPT:-/dev/null}" "$PV_PLAN"
    # Its own key, not the plan card's: the turn's end closes the step asks of an approved plan, and this one stays
    # open until approve plan records the person's answer to it.
    OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close approve:amend "plan-amend" >/dev/null 2>&1
    bionic_need said.sh said_approval_answers && OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$(said_approval_answers amend)" --proposes approve:amend "approval: an amendment of the plan" \
      'Do you approve this change to the plan?' "$sum" >/dev/null 2>&1
    if [ "$(owed_drawn approve:amend "$PV_PLAN" "$PV_REPO" 2>/dev/null)" != "$sum" ]; then
      die "REFUSED — the change could not be asked in the run's log of $PV_PLAN; nothing was asked or adopted. Fix: make the record directory beside the plan writable, then run again: session-poker.sh plan-amend"
      exit 2
    fi
    say "plan-amend — the change above is asked as the plan's approval, and nothing is adopted: $OWED_PROMPT On the person's reply, typed after this: session-poker.sh approve plan."
    exit 0
  }
  # amend_read -> AM_KEPT, AM_FIELDS (what the plan adopts), or exits refused.
  amend_read() {
    local moved rows s l
    if ! proof_approved "$PV_PLAN" step3; then
      die "REFUSED — the run of $PV_PLAN holds no approval of its plan, so there is none to amend; nothing was asked. Fix: the plan is approved first: session-poker.sh approve plan"
      exit 1
    fi
    bionic_need owed.sh owed_plan_rows && bionic_need plan-read.sh allowance_amended || {
      die "REFUSED — lib/owed.sh or lib/plan-read.sh cannot be loaded from $BIONIC_LIB; nothing was asked. Fix: reinstall the plugin, then run again."; exit 2; }
    AM_KEPT="$(owed_approved "$PV_PLAN")" || AM_KEPT=""
    if [ -n "$AM_KEPT" ] && cmp -s "$AM_KEPT" "$PV_PLAN"; then
      die "REFUSED — $PV_PLAN is as approved, so there is no change to ask; nothing was asked. Fix: edit the plan first, then run plan-amend."
      exit 1
    fi
    AM_FIELDS=(); l="$(allowance_amended "$PV_PLAN" "${AM_KEPT:-/dev/null}")"
    moved="$(printf '%s\n' "$l" | awk -F'\t' '$1 == "moved" && index($2, "starts-raise ") == 1 { c = substr($2, 14)
      printf "REFUSED — the change moves %s from %s to %s, a ceiling the approved plan states, and no verb moves a stated ceiling within the run: %s'"'"'s starts come back under %s, or the next run'"'"'s plan states the new ceiling at its approval. Nothing was asked. Fix: put starts-raise: %s %s back as approved.\n", $2, $3, $4, c, $3, c, $3; next }
      $1 == "moved" { printf "REFUSED — the change moves %s from %s to %s, an allowance the approved plan states, and an allowance moves only by the raise verb, which records the number in the person'"'"'s reply to its ask: session-poker.sh approve raise %s. Nothing was asked. Fix: put %s back as approved.\n", $2, $3, $4, $2, $2 }')"
    if [ -n "$moved" ]; then printf '%s\n' "$moved" | while IFS= read -r s; do die "$s"; done; exit 1; fi
    l="$(printf '%s\n' "$l" | awk -F'\t' '$1 == "added" { printf "%s%s", (n++ ? "," : ""), $2 }')"
    rows="$(owed_plan_rows "$PV_PLAN")" || rows=""
    for s in added changed dropped; do
      s="$s=$(printf '%s\n' "$rows" | awk -F'\t' -v s="$s" '$2 == s { printf "%s%s", (n++ ? "," : ""), $1 }')"
      [ -z "${s#*=}" ] || AM_FIELDS+=("$s")
    done
    [ -z "$l" ] || AM_FIELDS+=("allowances=$l")
  }
  approval_keep() { bionic_need owed.sh owed_approved_keep && owed_approved_keep "$@"; }
  approve_lines() {
    # Whether an approval already stands is judged on a fill no older than the log (lib/proof.sh `_PROOF_FRESH`).
    local _PROOF_FRESH=1
    AP_REPLY="$(poker_one_line "$AP_REPLY")"
    approval_one_field "$AP_REPLY" "$AP_WHY"
    poker_lines_open approve
    [ -z "${AP_RAISE:-}" ] || { raise_lines; return; }
    approval_who
    AP_KEY="$AP_NAME"; AP_HEAD=""; AP_AT=""; AP_SET=""; AP_ST=""; AP_STF=(); AP_AMEND=""; AM_FIELDS=()
    case "$AP_NAME" in standing.[1-9]*)
      AP_ST="$(owed_standing_asked "${AP_NAME#standing.}" "$PV_PLAN" "$PV_REPO")" \
        || { die "REFUSED — no ask of $AP_NAME is open. Fix: session-poker.sh standing give <scope> or lift <n>."; exit 1; }
      IFS=" " read -ra AP_STF <<< "$AP_ST" ;;
    esac
    AP_CELLS="$(_proof_ask "$PV_PLAN" reader_cells "$PV_PLAN" 2>/dev/null)"; AP_RC=$?
    if [ "$AP_RC" -gt 1 ]; then
      die "REFUSED — the run's facts could not be read, so whether $AP_NAME is a criterion is not known; nothing was appended. run again: session-poker.sh approve $AP_NAME"
      exit 2
    fi
    AP_TIER="$(printf '%s\n' "$AP_CELLS" | awk -F'\037' -v c="$AP_NAME" '$1 == c { print ($4 == "" ? "-" : $4); exit }')"
    if [ "$AP_NAME" = plan ]; then
      AP_KEY=step3
      if proof_approved "$PV_PLAN" step3; then
        AP_AMEND="$(owed_drawn approve:amend "$PV_PLAN" "$PV_REPO" 2>/dev/null)"
        if [ -z "$AP_AMEND" ]; then
          die "REFUSED — the run of $PV_PLAN already holds the plan's approval. An approval is recorded once; nothing was appended. Fix: a change to the approved plan is edited, shown by session-poker.sh plan-amend, and approved here on the person's words typed after it."
          exit 1
        fi
        amend_read
      fi
      AP_AT="$(owed_now 2>/dev/null)" || AP_AT=""
    elif [ "$AP_NAME" = step0 ] || [ "$AP_NAME" = step1 ] || [ "$AP_NAME" = step2 ]; then
      if proof_approved "$PV_PLAN" "$AP_NAME"; then
        die "REFUSED — the run of $PV_PLAN already holds the approval $AP_NAME. An approval is recorded once; nothing was appended. Fix: none; it stands, and the gate reads it at Step $(( ${AP_NAME#step} + 1 ))."
        exit 1
      fi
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
      [ "$AP_NAME" != release ] || ! proof_settle_asked "$PV_PLAN" "$PV_REPO" "$AP_HEAD" || AP_SET=release
      case "$AP_NAME" in copy:*) AP_READ="$AP_NAME" ;; *)
        AP_READ="$(units_approval_names "$PV_PLAN" | /usr/bin/grep -v '^plan$' | tr '\n' ' ' | sed 's/ $//')${AP_SET:+ $AP_SET}" ;;
      esac
      case " $AP_READ " in
        *" $AP_NAME "*) : ;;
        *)
          die "REFUSED — no row in $PV_PLAN reads approval:$AP_NAME, so recording it would satisfy nothing; the rows read: ${AP_READ:-(no named approval)}. Approve one of those names exactly; nothing was appended."
          exit 1 ;;
      esac
      if proof_approved "$PV_PLAN" "$AP_NAME"; then
        AP_WAS="$(proof_approved_head "$PV_PLAN" "$AP_NAME" 2>/dev/null)" || AP_WAS=""
        if [ -z "$AP_HEAD" ] || { [ "$AP_WAS" = "$AP_HEAD" ] && [ -z "$AP_SET" ]; }; then
          die "REFUSED — the run of $PV_PLAN already holds the approval $AP_NAME. An approval is recorded once at a head, and ${AP_HEAD:+the working head ${AP_HEAD:0:12} is the one it names}${AP_HEAD:-the plan names no working-branch head to give it again at}; nothing was appended."
          exit 1
        fi
      fi
    fi
    # Read last, so a name or state refused is refused for that; the ask is closed only once the act is written.
    AP_D=""; AP_ASK="approve:$AP_KEY"; [ -z "$AP_TIER" ] || AP_ASK="row:$AP_NAME"; AP_MSG=""
    case "$AP_NAME" in D[1-9]*) case "${AP_NAME#D}" in *[!0-9]*) ;; *) AP_D=yes ;; esac ;; esac
    AP_RK="$AP_ASK"; [ -z "$AP_D" ] || AP_RK="decide:$AP_NAME"; [ -z "$AP_AMEND" ] || AP_RK=approve:amend
    if [ -n "$RP_MSG" ]; then AP_REPLY="$RP_TEXT"; AP_MSG="$RP_MSG"
    else approval_read || exit $?; fi
    AP_REPLY="$(said_recorded "$AP_REPLY")"; AP_WHY="$(said_recorded "$AP_WHY")"
    # A step card's ask, and an amendment's, holds the plan's sum as drawn: the words approve those bytes, so a plan
    # changed since is refused.
    AP_SUM=""; AP_NOW=""
    case "$AP_NAME" in plan|step[012]) AP_SUM="$(owed_drawn "$AP_RK" "$PV_PLAN" "$PV_REPO" 2>/dev/null)"; AP_NOW="$(cksum < "$PV_PLAN")" ;; esac
    if [ -n "$AP_SUM" ] && [ "$AP_NOW" != "$AP_SUM" ]; then
      if [ -n "$AP_AMEND" ]; then die "REFUSED — the plan changed since plan-amend showed its change; nothing was appended. Show it again (session-poker.sh plan-amend) and ask again."
      else die "REFUSED — the plan changed since its card was drawn; nothing was appended. Draw the card again (card.sh step${AP_KEY#step}) and ask again."; fi
      exit 1
    fi
    AP_FIRST=""
    if [ -n "$AP_AMEND" ] && bionic_need time.sh epoch_iso && AP_FIRST="$(proof_facts_at "$PV_PLAN" >/dev/null 2>&1 && owed_approved_ready step3)"; then
      AP_FIRST="$(epoch_iso "$AP_FIRST")" || AP_FIRST=""
    else AP_FIRST=""; fi
    # One act: the ruling and the plan's text first; either refused writes no approval.
    AP_RC=-; AP_RULED=""
    if [ -n "$AP_D" ]; then
      AP_RULED="$(decisions_rule "$PV_PLAN" "$PV_REPO" "$AP_NAME" "$AP_REPLY" said "$AP_MSG" 2>&1)"; AP_RC=$?
      case "$AP_RC" in 0|3) ;; *)
        die "REFUSED — the ruling of $AP_NAME is refused, so its approval is not written either: ${AP_RULED#poker: } Fix: the person replies after the put, then run again: session-poker.sh approve $AP_NAME"
        exit 1 ;;
      esac
    fi
    case "$AP_NAME" in plan|step[012]) approval_keep "$PV_PLAN" "$AP_NOW" approving || {
      die "REFUSED — the text of $PV_PLAN could not be kept as approved, so its approval $AP_NAME is not written; nothing was appended. Fix: make the seal home of the repository's git directory writable, then run again: session-poker.sh approve $AP_NAME"
      exit 2; } ;; esac
    # The release approved where no whole run proves the head settles it, resting on what `proof_head` lists.
    [ -z "$AP_SET" ] || AP_RESTS="$(proof_head "$PV_PLAN" "$PV_REPO" "$AP_HEAD" 2>/dev/null | awk '$1 == "whole" { r = $2 } $1 == "landing" { r = r "," $2 } END { print r }')"
    if { [ -n "$AP_AMEND" ] && ! proof_approval_cancel "$PV_PLAN" step3 "by=$AP_WHO" "said=$AP_REPLY" via=amend; } \
       || ! LOG_AT="$AP_AT" proof_approval_event "$PV_PLAN" "$AP_KEY" "by=$AP_WHO" ${AP_HEAD:+"head=$AP_HEAD"} ${AP_STF[@]+"${AP_STF[@]}"} "said=$AP_REPLY" ${AP_MSG:+"message=${AP_MSG%% *}"} ${AP_NUM:+"n=$AP_N"} ${AP_NOW:+"sum=$AP_NOW"} \
         ${AP_AMEND:+via=amend} ${AP_FIRST:+"first=$AP_FIRST"} ${AM_FIELDS[@]+"${AM_FIELDS[@]}"} ${AP_WHY:+"why=$AP_WHY"} \
       || { [ -n "$AP_SET" ] && ! proof_approval_event "$PV_PLAN" settlement "by=$AP_WHO" "head=$AP_HEAD" ${AP_RESTS:+"rests=$AP_RESTS"} "said=$AP_REPLY"; }; then
      die "REFUSED — the approval $AP_NAME could not be appended to the run's log of $PV_PLAN (no record directory beside the plan, or the log cannot be written)${AP_D:+; its ruling stands in the design ledger, so approve again to write the approval beside it}."
      exit 2
    fi
    case "$AP_NAME" in plan|step[012]) poker_then approval_keep "$PV_PLAN" "$AP_NOW" ;; esac
    case "$AP_NAME" in
      plan)
        poker_owed_close "$PV_REPO" "approve:plan" "approve"
        # The first approval answers the step cards; an amendment's approval answers its own ask and nothing else.
        if declare -F owed_close >/dev/null 2>&1; then
          AP_KS="approve:step0 approve:step1 approve:step2 approve:step3"; [ -z "$AP_AMEND" ] || AP_KS=approve:amend
          for AP_K in $AP_KS; do
            AP_M=""; [ "$AP_K" != "$AP_RK" ] || AP_M="$AP_MSG"
            OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$AP_K" "approve plan" "${AP_AT:-}" "$AP_M" >/dev/null 2>&1
          done
        fi
        [ -z "$AP_AMEND" ] || { say "approve — plan: the change plan-amend showed is adopted by $AP_WHO: the approval before it is cancelled, and one made by the amendment, naming the sum of the amended text, appended to the run's log of $PV_PLAN, so every reader of the approved plan reads that text."; exit 0; }
        say "approve — plan: approved by $AP_WHO, appended to the run's log of $PV_PLAN, which is unchanged. The commit gate reads it from Step 4."
        exit 0 ;;
      step[012])
        if declare -F owed_close >/dev/null 2>&1; then
          OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "approve:$AP_NAME" "approve $AP_NAME" "${AP_AT:-}" "$AP_MSG" >/dev/null 2>&1
        fi
        say "approve — $AP_NAME: approved by $AP_WHO, appended to the run's log of $PV_PLAN, which is unchanged. The commit gate reads it at Step $(( ${AP_NAME#step} + 1 ))."
        exit 0 ;;
    esac
    # A decision's own ask the ruling closed, naming the message.
    [ "$AP_RK" = "$AP_ASK" ] || { [ -n "$AP_D" ] || poker_owed_close "$PV_REPO" "$AP_RK" "approve" "$AP_MSG"; AP_MSG=""; }
    poker_owed_close "$PV_REPO" "$AP_ASK" "approve" "$AP_MSG"
    say "approve — $AP_NAME: approved by $AP_WHO, appended to the run's log of $PV_PLAN, which is unchanged."
    case "$AP_RC" in
      -) : ;;
      0) printf '%s\n' "$AP_RULED" ;;
      3) say "approve — $AP_NAME: the design ledger already rules it; that ruling stands beside the approval." ;;
    esac
    exit 0
  }

  # A raise's ask: an overrun's is its budget's one ask, `budget:<b>`, which a landing past the budget opens too; any
  # other allowance's is `raise:<a>`. It states the slot `raise <b|a> to <n>`, and the number is the one in the reply.
  # Asking is the verb's act too, so it exits 0 having asked: a refusal would drop the held lines that ask.
  raise_reask() {  # <root> <plan> <key> <slot> <title> <question>: the ask's next round
    OWED_ROOT="$1" OWED_PLAN="$2" owed_open --answers "$4" "$3" "$5" "$6" >/dev/null 2>&1
  }
  raise_lines() {
    local was to key slot rc t q
    bionic_need plan-read.sh allowance_value && was="$(allowance_value "$PV_PLAN" "$AP_RAISE")" || was="$?"
    case "${was#* }" in raised|approved) ;; 2)
      die "REFUSED — $(budget_unkept "$PV_PLAN" "no allowance is read" "nothing was appended") Fix: $BUDGET_WAY_BACK"
      exit 1 ;; *)
      die "REFUSED — the approved plan of $PV_PLAN states no $AP_RAISE to raise. Nothing was appended. needs: the person — an allowance the plan lacks is theirs to add, or size-room theirs to approve first."
      exit 1 ;; esac
    case "$AP_RAISE" in overrun-?*) key="budget:${AP_RAISE#overrun-}" ;; *) key="raise:$AP_RAISE" ;; esac
    slot="raise ${key#*:} to <n>"
    bionic_need said.sh said_answer && bionic_need owed.sh owed_open \
      || { die "REFUSED — lib/said.sh or lib/owed.sh cannot be loaded from $BIONIC_LIB; nothing was appended. run again: session-poker.sh approve raise $AP_RAISE --adds $AP_ADDS"; exit 2; }
    said_answer "$key" "$PV_PLAN" "$PV_REPO"; rc=$?
    case "$rc" in
      0) ;;
      1) die "REFUSED — no answer to $key yet: no message the person typed after its ask is \"$slot\" with their number. Nothing was appended; run again once they reply: session-poker.sh approve raise $AP_RAISE --adds $AP_ADDS"; exit 1 ;;
      2) die "REFUSED — the conversation's record could not be read, so no answer to $key is known; nothing was appended. run again: session-poker.sh approve raise $AP_RAISE --adds $AP_ADDS"; exit 1 ;;
      *) raise_reask "$PV_REPO" "$PV_PLAN" "$key" "$slot" "${key%%:*}: ${key#*:}" "$AP_RAISE is ${was%% *}: the person names its new value" || OWED_PROMPT=""
         say "approve raise — $AP_RAISE: not raised; no ask of $key stated its answer, so it is asked now${OWED_PROMPT:+: $OWED_PROMPT} Run again once they reply: session-poker.sh approve raise $AP_RAISE --adds $AP_ADDS"
         exit 0 ;;
    esac
    to="$SAID_NUM"
    if [ "$to" -le "${was%% *}" ]; then
      # The reply is used, so the ask is closed naming it and asked again in its own words for a later reply.
      IFS='	' read -r _ _ t q <<< "$(owed_list_plan "$PV_PLAN" "$PV_REPO" 2>/dev/null | awk -F'\t' -v k="$key" '$1 == k { l = $0 } END { print l }')"
      OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$key" "raise $AP_RAISE" "" "$SAID_REPLY" >/dev/null 2>&1
      poker_then raise_reask "$PV_REPO" "$PV_PLAN" "$key" "$slot" "${t:-${key%%:*}: ${key#*:}}" "${q%% Reply \"*}"
      say "approve raise — $AP_RAISE: not raised; $to is not above its value, ${was%% *}, so $key is asked again. Run again once the person names a higher number: session-poker.sh approve raise $AP_RAISE --adds $AP_ADDS"
      exit 0
    fi
    approval_who
    allowance_raise "$PV_PLAN" "$AP_RAISE" "${was%% *}" "$to" "$AP_ADDS" "$AP_WHO" "$(said_recorded "$SAID_WORDS")" \
      || { die "REFUSED — the raise of $AP_RAISE could not be appended to the run's log of $PV_PLAN. Nothing was appended. Fix: make the record directory beside the plan writable, then run again: session-poker.sh approve raise $AP_RAISE --adds $AP_ADDS"; exit 2; }
    OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_close "$key" "raise $AP_RAISE" "" "$SAID_REPLY" >/dev/null 2>&1
    say "approve raise — $AP_RAISE: ${was%% *} to $to, raised by $AP_WHO, appended to the run's log of $PV_PLAN."
    exit 0
  }

  # bypass: one hand event, `what=bypass act=<what was done> why=<reason>`, in the bound open run's log.
  poker_verb_bypass() {
    poker_hand bypass "$BY_WHY" "act=$BY_ACT" 2>/dev/null \
      || { die "REFUSED — this session has no open run to record it in; nothing was written. Fix: run it in the session bound to the run."; exit 1; }
    say "bypass — $(clean "$BY_ACT"): one hand event in the run's log."
    exit 0
  }

  # end: the run ends on the person's latest message: one hand event, then the abandon line that closes it.
  poker_verb_end() {
    local sid
    sid="$(session_id 2>/dev/null)" || sid=""
    [ -z "$sid" ] || resolve_run "${REPO_REAL:-$(project_root "$PWD")}" "$sid"
    if [ "${POKER_RUN_OPEN:-}" != yes ]; then
      die "REFUSED — this session has no open run to end; nothing was written. Fix: run it in the session bound to the run."
      exit 1
    fi
    poker_latest "$POKER_RUN_PLAN" || exit 1
    if ! { poker_hand end "$PK_SAID" "${PK_FIELDS[@]:1}" 2>/dev/null \
        && line_event "$POKER_RUN_PLAN" abandon "${PK_FIELDS[@]}"; }; then
      die "REFUSED — the run's log could not take the end; run again: session-poker.sh end."
      exit 2
    fi
    bionic_need log.sh log_publish && log_publish "$POKER_RUN_PLAN" \
      || { die "end — the run is ended; its log stays in the home and reads through reader.sh <plan> log: the copy to the record failed"; exit 1; }
    say "end — the run of $POKER_RUN_PLAN is ended on the person's words."
    exit 0
  }

  # instruct: one instruct event in the bound open run's log, read by lib/reader.sh `reader_q_instructions`: given (the
  # next I<n>), lifted, or disposed to its home. Given takes the latest message; a lift or file home, it or --by a ruling.
  poker_verb_instruct() {
    local sid plan all n
    sid="$(session_id 2>/dev/null)" || sid=""
    [ -z "$sid" ] || resolve_run "${REPO_REAL:-$(project_root "$PWD")}" "$sid"
    if [ "${POKER_RUN_OPEN:-}" != yes ]; then
      die "REFUSED — this session has no open run to hold the instruction; nothing was written. Fix: run it in the session bound to the run."
      exit 1
    fi
    plan="$POKER_RUN_PLAN"
    if ! { bionic_need reader.sh reader_q_instructions && bionic_need line.sh line_event \
        && all="$(reader_q_instructions "$plan" all)"; }; then
      die "REFUSED — the run's instructions cannot be read through lib/reader.sh; nothing was written. needs: the person — the plugin's lib/ restored"
      exit 2
    fi
    if [ "$IN_ACT" = given ]; then
      n="$(printf '%s\n' "$all" | awk -F'|' "$_READER_AWK"'{ v = substr(line_kv("id"), 2) + 0; if (v > m) m = v } END { print m + 1 }')"
      IN_ID="I$n"
    else
      n="$(reader_q_instructions "$plan" "$([ "$IN_ACT" = disposed ] && echo undisposed)")"
      case "$n" in *"|id=$IN_ID|"*) ;; *)
        die "REFUSED — $IN_ID is no instruction standing$([ "$IN_ACT" = disposed ] && echo ' with no home') in the run of $plan; nothing was written. Fix: name one that stands, as resume lists them."
        exit 1 ;;
      esac
    fi
    PK_FIELDS=(); [ -z "$IN_SAID" ] || poker_latest "$plan" || exit 1
    if [ -n "$IN_BY" ]; then
      IN_WORDS="$(in_log="$(reader_log "$plan")" && decisions_list "${in_log%/*}/design-ledger.md" puts | awk -F' · ' -v d="$IN_BY" -v i="$IN_ID" '$1 == d { l = $0; q = $2; r = (q ~ /^"/ && $3 !~ /^orchestrator( |$)/) }
          END { if (!r) exit 3; for (k = 0; k < 3; k++) l = substr(l, index(l, " · ") + length(" · "))
            if (l !~ "(^|[^A-Za-z0-9])" i "([^0-9]|$)") exit 4; print l " — " q }')"
      case $? in
        0) ;;
        3) die "REFUSED — $IN_BY is no ruling of the person's; nothing was written. Fix: put $IN_ID's fate, rule it with their reply, then name it."; exit 1 ;;
        4) die "REFUSED — $IN_BY's put does not name $IN_ID; nothing was written. Fix: name the decision whose put names $IN_ID."; exit 1 ;;
        *) die "REFUSED — the run's decisions cannot be read; nothing was written. needs: the person — the plugin's lib/ restored"; exit 2 ;;
      esac
    fi
    if ! line_event "$plan" instruct "act=$IN_ACT" "id=$IN_ID" ${IN_TO:+"to=$IN_TO"} ${IN_REF:+"ref=$IN_REF"} \
        ${PK_FIELDS[@]+"${PK_FIELDS[@]}"} ${IN_BY:+"said=$IN_WORDS" "by=$IN_BY"}; then
      die "REFUSED — the run's log of $plan could not take the instruction; nothing was written. run again: session-poker.sh instruct"
      exit 2
    fi
    case "$IN_ACT" in
      given) say "instruct — $IN_ID given on the person's latest message; every agent started from now on is handed it, and the close holds until it has a home." ;;
      lifted) say "instruct — $IN_ID lifted on the person's words; no agent started from now on is handed it." ;;
      *) say "instruct — $IN_ID disposed to its home: $IN_TO${IN_REF:+ $IN_REF}${IN_BY:+, by $IN_BY}." ;;
    esac
    exit 0
  }

  # An early yes names each approval and the rows that wait on it, each at the sum of its text, and covers those
  # alone: a pattern would cover a name added later, and a budget no ask at all, so both are refused.
  poker_verb_standing() {
    local n="$SG_ARG" scope="" names covers="" asked="" title k rows t w act
    plan_verb_open standing
    if [ "$SG_ACT" = give ]; then
      case "$SG_ARG" in
        budget:*) die "REFUSED — an early yes covers named approvals, never a budget: $SG_ARG. Fix: session-poker.sh standing give approval:<name>[,<name>…]."; exit 1 ;;
        approval:?*) names="${SG_ARG#approval:}" ;;
        *) usage "standing give takes approval:<name>[,<name>…]." ;;
      esac
      case ",$names," in *[!A-Za-z0-9._,-]*|*,,*|*,[!A-Za-z0-9]*)
        die "REFUSED — $SG_ARG is a pattern, and an early yes covers only the approvals it names. Fix: name each, as approval:deploy-db,deploy-web."; exit 1 ;;
      esac
      rows="$(owed_waiting "$PV_PLAN")" || { die "REFUSED — the plan's Tasks table could not be read, so no row is known to wait on $SG_ARG; nothing was asked. run again: session-poker.sh standing give $SG_ARG"; exit 2; }
      IFS=, read -ra w <<< "$names"
      for k in "${w[@]}"; do
        case ",$scope," in *",$k,"*) continue ;; esac
        if act="$(owed_never_covered "approve:$k")"; then
          die "REFUSED — approval:$k reaches $act; needs: the person — always theirs."; exit 1
        fi
        t="$(printf '%s\n' "$rows" | awk -F'\t' -v k="$k" '$1 == k { r[++n] = $2 }
          END { for (i = 1; i <= n; i++) printf "%s%s", (i == 1 ? "" : i == n ? " and " : ", "), r[i]; if (n) printf " %s", (n == 1 ? "waits" : "wait") }')"
        [ -n "$t" ] || { die "REFUSED — no row of the plan waits on approval:$k, so an early yes of it would cover nothing; nothing was asked. Fix: name an approval a row's deps cell reads."; exit 1; }
        covers="$covers$(printf '%s\n' "$rows" | awk -F'\t' -v k="$k" '$1 == k { printf ",%s:%s:%s", $1, $2, $3 }')"
        scope="${scope:+$scope,}$k"; asked="${asked:+$asked, and }approval $k, which $t on"
      done
      scope="approval:$scope"; title="$scope ${covers#,}"
      n="$(owed_rounds 'approve:standing\.[0-9]+' "$PV_PLAN" "$PV_REPO" | awk '{ v = substr($1, 18) + 0; if (v > m) m = v } END { print m + 1 }')"
      asked="give standing.$n: $asked, until lifted or the run ends? A row added or changed after it is asked about again."
    else
      scope="$(owed_standing "$PV_PLAN" | awk -F'\t' -v k="standing.$n" '$1 == k { print $2 }')"
      [ -n "$scope" ] || { die "REFUSED — standing.$n does not stand. Fix: session-poker.sh standing lift <n> of one that does."; exit 1; }
      title="$scope"; asked="lift standing.$n: $scope is asked about again from now on?"
    fi
    bionic_need said.sh said_approval_answers && OWED_ROOT="$PV_REPO" OWED_PLAN="$PV_PLAN" owed_open --answers "$(said_approval_answers "standing.$n")" "approve:standing.$n" "$SG_ACT standing.$n: $title" \
      "$asked" \
      || { die "REFUSED — the run's log took no ask. run again: session-poker.sh standing $SG_ACT $SG_ARG"; exit 2; }
    say "standing — ask the person: $OWED_PROMPT Record: session-poker.sh approve standing.$n"
    exit 0
  }

  # proof-add: one `proof` event, `kind= head= evidence=`, whose shape and reader are lib/proof.sh's; what is unproved
  # is the change since its head. The head is the one the evidence attests, held to the working branch's ref, never an
  # operand. The plan is never written.
  # pf_append -> the proof (PF_EV) appended once nothing can refuse, the pending proof cleared; 1 when it could not be.
  pf_append() {
    if ! proof_event "$PV_PLAN" "${PF_EV[@]}"; then
      die "REFUSED — the ${PF_EV[0]#kind=} proof could not be appended to the run's log of $PV_PLAN; the plan is unchanged. Run proof-add again."
      return 1
    fi
    proof_pending
  }
  poker_verb_proof_add() {
    if ! bionic_need proof.sh proof_last \
       || ! declare -F proof_event >/dev/null 2>&1; then
      die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; the plan is unchanged."
      exit 2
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
      PF_SUITE="${PF_EVID##*/}"
      plan_verb_open proof-add
      PF_FHEAD="$(proof_last "$PV_PLAN" regression)"
      if [ -z "$PF_FHEAD" ]; then
        die "REFUSED — $PV_PLAN carries no regression proof, so no whole run says $PF_SUITE is red at the head; run the regression and proof-add regression first. The plan is unchanged."
        exit 1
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
        die "REFUSED — $PV_PLAN names no base-sha: that is a commit here${PF_BASE:+ (it says $(clean "$PF_BASE"))}, so there is no base to run $PF_SUITE at; add base-sha: <the commit the work started from>. The plan is unchanged."
        exit 1
      fi
      PF_RECD="$(proof_debt_record "$PV_PLAN" "$PV_REPO" 2>/dev/null)"; PF_RECD="${PF_RECD%/*}"
      PF_DOCS="$(cd "$(docs_root "$PV_REPO")" 2>/dev/null && pwd -P)"
      case "$PF_RECD" in
        "$PF_DOCS"/record/?*) : ;;
        *) die "REFUSED — the plan's record directory cannot be resolved under $PF_DOCS/record/; the plan is unchanged."; exit 2 ;;
      esac
      mkdir -p "$PF_RECD" 2>/dev/null
      PF_LOG="$PF_RECD/inherited-$PF_SUITE-${PF_BASEH:0:12}.log"; PF_REL="${PF_LOG#"$PF_DOCS"/}"
      PF_SW="$(cd "$BIONIC_LIB/.." 2>/dev/null && pwd -P)/spawn-worktree.sh"
      PF_PARENT="$(mktemp -d "${TMPDIR:-/tmp}/bionic-inherited.XXXXXX" 2>/dev/null)" || PF_PARENT=""
      if ! { bionic_need root.sh bionic_id && bionic_id; }; then
        die "REFUSED — no id can be made for the inherited run's branch (lib/root.sh bionic_id); the plan is unchanged. Fix: reinstall the plugin (claude plugin install bionic@bionic)."; exit 2
      fi
      PF_BR="bionic-inherited/${PF_SUITE%.sh}-${PF_BASEH:0:12}-${BIONIC_ID//./-}"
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
      if [ ! -f "$PF_WT/tests/$PF_SUITE" ]; then
        _pf_drop
        die "REFUSED — $PF_SUITE is not at the base ${PF_BASEH:0:12}, so its red is this run's own, not inherited; fix it on a fix row. The plan is unchanged."
        exit 1
      fi
      if [ -f "$PF_WT/tests/run.sh" ]; then PF_CMD="bash tests/run.sh --only $PF_SUITE"; else PF_CMD="bash tests/$PF_SUITE"; fi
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
        die "REFUSED — $PF_SUITE is red at the base ${PF_BASEH:0:12} (its log: $PF_REL), and its proof could not be appended to the run's log of $PV_PLAN; run proof-add inherited again. The plan is unchanged."
        exit 1
      fi
      say "proof-add — inherited: $PF_SUITE red at the base ${PF_BASEH:0:12} (rc=$PF_RC) and at the regression's head ${PF_FHEAD:0:12}; written to the run's log, its log $PF_REL; the regression stands on the rest."
      exit 0
    fi
    if ! proof_kind_ok "$PF_KIND"; then
      die "REFUSED — '$(clean "$PF_KIND")' is not a proof kind: name regression, point, review, task or walk (or proof-add inherited <suite>). The plan is unchanged."
      exit 1
    fi
    # A check fact is written by the verb that ran the check, never from a log handed in.
    if [ "$PF_KIND" = check ]; then
      die "REFUSED — a check proof is written by release-check, which runs the project's declared command and keeps its log; run release-check. The plan is unchanged."
      exit 1
    fi
    if [ -n "$PF_QUESTION" ] && ! proof_question_ok "$PF_QUESTION"; then
      die "REFUSED — '$(clean "$PF_QUESTION")' is not a review question: name evidence, adversarial or structure. The plan is unchanged."
      exit 1
    fi
    # The reader's name is letters, digits, `_` and `-`, spelled out (PV_ID_ALNUM: a range collates under UTF-8), so
    # nothing in it decodes and the space-separated line holds it.
    case "$PF_READER" in
      *[!"$PV_ID_ALNUM"_-]*)
        die "REFUSED — the reviewer name '$(clean "$PF_READER")' carries a character outside A-Z, a-z, 0-9, _ and -, and a reviewer name is matched byte for byte against its roster row; name the reviewer as its roster row does. The plan is unchanged."
        exit 1 ;;
    esac
    plan_verb_open proof-add
    # A review reads what the walk left: it is refused while a walk row owes its walk proof (`proof_walks_owed`).
    if [ "$PF_KIND" = review ]; then
      PF_WALKS="$(proof_walks_owed "$PV_PLAN" "$PV_REPO")"
      case $? in
        0)
          die "REFUSED — a review waits on every walk, and no walk proof names the record of $(printf '%s\n' "$PF_WALKS" \
            | awk -F'\t' -v c="bash $HOOK_DIR/session-poker.sh" '{ printf "%s%s (register it: %s proof-add walk %s)", (n++ ? ", " : ""), $1, c, $2 }'); register the walk, then this review again. The plan is unchanged."
          exit 1 ;;
        1) : ;;
        *)
          die "REFUSED — the plan's walk rows or the run's walk proofs cannot be read, so whether a walk is owed before this review is not known; run proof-add again. The plan is unchanged."
          exit 1 ;;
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
          die "REFUSED — the evidence path '$(clean "$PF_EVID")' carries a space, a tab, a line break or a |, which the space-separated proof line cannot hold; rename the file. The plan is unchanged."
          exit 1 ;;
        *,*)
          if [ "$PF_KIND" = regression ] && [ "$PF_EVIDS" != "$PF_EVID" ]; then
            die "REFUSED — the evidence path '$(clean "$PF_EVID")' carries a comma, and a regression proof of several logs names them comma-joined on one evidence= field; rename the file. The plan is unchanged."
            exit 1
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
        die "REFUSED — the evidence file $(clean "$PF_EVID") does not exist (read as $(clean "$PF_ABS")); write the record first, then add its proof. The plan is unchanged."
        exit 1
      fi
      case "$_pf_real" in
        "$PF_DOCS"/record/*) _pf_rel="${_pf_real#"$PF_DOCS"/}" ;;
        *)
          die "REFUSED — the evidence $(clean "$PF_EVID") is not under record/ of the docs root ($PF_DOCS/record/); a proof cites a record. The plan is unchanged."
          exit 1 ;;
      esac
      [ -n "$PF_REAL" ] || { PF_REAL="$_pf_real"; PF_REL="$_pf_rel"; }
      PF_PAIRS="$PF_PAIRS$_pf_real	$_pf_rel
"
    done <<PF_EVIDS_LIST
$PF_EVIDS
PF_EVIDS_LIST
    # `proof_reading` holds the record to one pass, its checks and the calls since approval; its start comes back.
    PF_RESULT=""; PF_SCOPE=""; PF_FROM=""; PF_ROLE=""; PF_SEV=""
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
          die "REFUSED — the calls recorded since the plan's approval cannot be read from the run's log, so the structure review cannot be held to them. The plan is unchanged. Fix: once the log reads, run proof-add review again."
          exit 2
        elif [ -n "$PF_CALLS" ]; then
          PF_CALLS="$(printf '%s\n' "$PF_CALLS" | cut -f1 | paste -sd' ' -)"
        fi
      fi
      if ! PF_RS="$(proof_reading "$PF_REAL" "$PF_QUESTION" "$BIONIC_LIB/../../context/checks-structure.md" "$PF_SEV" "$PF_CALLS" \
        && printf '\n=%s' "$PROOF_CALLS")"; then
        die "REFUSED — $(clean "$PF_RS"). The plan is unchanged."
        exit 1
      fi
      PF_CALLS="${PF_RS#*$'\n='}"; PF_RS="${PF_RS%%$'\n='*}"
      PF_RESULT="${PF_RS%% *}"; PF_FROM="${PF_RS#* }"; PF_SCOPE="${PF_FROM%% *}"; PF_FROM="${PF_FROM#* }"
      # The reader is a dispatched row, from the rosters, else the log's dispatches: a reader role dealt the
      # question, naming the record, or one it is a later pass of (`units_pass_of`), as deliverable= or among files=.
      PF_ROWS=""
      for _pf_rf in "$PV_REPO/.bionic/tmp"/roster-*.state; do
        [ -f "$_pf_rf" ] && [ ! -L "$_pf_rf" ] || continue
        PF_ROWS="$PF_ROWS$(PF_WANT="$PF_READER" awk "$_ROSTER_OPEN_AWK"'
          index($0, "roster-state/") == 1 && (_roster_kv($0, "name") "") == (ENVIRON["PF_WANT"] "") {
            t = _roster_kv($0, "subagent_type"); if (t == "") t = "(none)"
            print t "\t" _roster_kv($0, "questions") "\t" _roster_kv($0, "status") "\t" _roster_kv($0, "deliverable") "\t" _roster_kv($0, "files") "\t" _roster_kv($0, "name") }' "$_pf_rf" 2>/dev/null)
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
            print t "\t" f["questions"] "\tdispatched\t" f["deliverable"] "\t" f["files"] "\t" f["name"] }')"
      fi
      PF_LOOK="$(printf '%s' "$PF_ROWS" | PROOF_ROLES="$PROOF_READER_ROLES" PF_Q="$PF_QUESTION" awk -F'\t' '
        BEGIN { n = split(ENVIRON["PROOF_ROLES"], r, " "); for (i = 1; i <= n; i++) ok[r[i]] = 1; q = ENVIRON["PF_Q"] }
        NF { rows++
             if (!($1 in ok)) { if (bad == "") bad = $1; next }
             d = 0; m = split($2, qs, ","); for (i = 1; i <= m; i++) if (qs[i] == q) d = 1
             if (!d) next
             dealt = 1; role = $1; name = $6
             if ($3 == "" || $3 == "intended") next
             past = 1
             if ($4 != "" && !($4 in seen)) { seen[$4] = 1; own[++c] = $4 }
             m = split($5, fs, ","); for (i = 1; i <= m; i++) if (fs[i] != "" && !(fs[i] in seen)) { seen[fs[i]] = 1; own[++c] = fs[i] } }
        END {
          if (!rows) { print "none"; exit }
          if (bad != "") { print "writer\t" bad; exit }
          if (!dealt) { print "undealt"; exit }
          if (!past) { print "intended"; exit }
          print "ok\t" role "\t" name
          for (i = 1; i <= c; i++) print own[i] }')"
      PF_ROLE="${PF_LOOK%%
*}"
      case "$PF_ROLE" in
        none)
          die "REFUSED — no roster row on this machine and no dispatch standing in the run's log names the reviewer $(clean "$PF_READER"), so nothing records it as a reviewer; register a review under the name its dispatch recorded. The plan is unchanged."
          exit 1 ;;
        writer*)
          die "REFUSED — the reviewer $(clean "$PF_READER") is recorded with role $(clean "${PF_ROLE#*	}"), which is not a reviewer role ($PROOF_READER_ROLES); a review is registered for a reviewer, never a writer. The plan is unchanged."
          exit 1 ;;
        undealt)
          die "REFUSED — the reviewer $(clean "$PF_READER") was not dealt the $PF_QUESTION question (the questions= of its roster row or dispatch does not name it); register the review for the reviewer dealt it. The plan is unchanged."
          exit 1 ;;
        intended)
          die "REFUSED — the reviewer $(clean "$PF_READER") dealt the $PF_QUESTION question has no roster row past status=intended: its launch was recorded and never started, so it read nothing; register the review once its agent has run. The plan is unchanged."
          exit 1 ;;
      esac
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
        # The spellings a reader's record is accepted under: each record its row names (the first reading), and that
        # name with `-<n>` before `.md`, n from 2 (a later reading), the one rule `units_pass_of` holds.
        PF_SPELL="$(printf '%s\n' "$PF_LOOK" | sed 1d | awk '
          /\.md$/ && !/\.progress\.md$/ && !/[*?[]/ {
            gsub(/`/, ""); s = substr($0, 1, length($0) - 3)
            first = first (first == "" ? "" : ", ") $0; later = later (later == "" ? "" : ", ") s "-<n>.md" }
          END { if (first != "") printf "%s (the first reading), %s (a later reading, n from 2)", first, later }')"
        [ -z "$PF_SPELL" ] || PF_SPELL=" The spellings accepted for this reviewer: $(clean "$PF_SPELL")."
        die "REFUSED — the record $(clean "$PF_REL") was not written by the reviewer $(clean "$PF_READER"): neither a roster row nor a dispatch of that reviewer names it as its deliverable= or among its files=, and a review is the record its reviewer was dispatched to write; register it under the reviewer whose row names it.$PF_SPELL The plan is unchanged."
        exit 1
      fi
      # A record is one reader's: one that an open roster row of another name, past `intended` (`roster_open_names`),
      # names as its deliverable or among its files is refused, naming that row. A row of the reader's own name is its
      # relaunch, and may register what it read.
      PF_OTHER=""
      for _pf_rf in "$PV_REPO/.bionic/tmp"/roster-*.state; do
        [ -f "$_pf_rf" ] && [ ! -L "$_pf_rf" ] && [ -z "$PF_OTHER" ] || continue
        _pf_rs="${_pf_rf##*/roster-}"; _pf_rs="${_pf_rs%.state}"
        _pf_open=" $(roster_open_names "$_pf_rf" "${_pf_rf%/*}/sweeper-${_pf_rs}.state" 2>/dev/null | tr '\n' ' ')"
        while IFS=$'\037' read -r _pf_on _pf_ot _pf_c; do
          [ -n "$_pf_c" ] || continue; _pf_p="$(docs_path "$PV_REPO" "$_pf_c")"
          [ -f "$_pf_p" ] || continue
          if [ "$(cd "$(dirname "$_pf_p")" 2>/dev/null && pwd -P)/$(basename "$_pf_p")" = "$PF_REAL" ]; then
            PF_OTHER="$_pf_on (${_pf_ot:-no subagent_type})"; break
          fi
        done <<PF_OTHER_LIST
$(PF_WANT="$PF_READER" PF_OPEN="$_pf_open" awk "$_ROSTER_OPEN_AWK"'
  index($0, "roster-state/") == 1 && (_roster_kv($0, "name") "") != (ENVIRON["PF_WANT"] "") &&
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
      die "REFUSED — $PV_PLAN names no working-branch:, so there is no checkout to read the head from; add 'working-branch: <branch>' to the plan's header. The plan is unchanged."
      exit 1
    fi
    # The working head is the branch's ref (`proof_branch_head`), so a merged branch whose worktree is gone registers.
    PF_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || PF_HEAD=""
    case "$PF_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — working-branch $(clean "$PF_WB") names no commit in $PV_REPO, so its head cannot be read; name a branch that exists as working-branch: in the plan's header and run proof-add again. The plan is unchanged."
        exit 1 ;;
    esac
    # A walk is registered whole by walk_register; the plan is not written.
    if [ "$PF_KIND" = walk ]; then
      if ! walk_register "$PV_PLAN" "$PF_REAL" "$PF_REL" "$PF_HEAD" "$PV_REPO"; then
        die "REFUSED — $(clean_whole "$WALK_WHY"), then proof-add walk again. The plan is unchanged."
        exit 1
      fi
      walk_append || exit 2
      walk_recorded "$PV_PLAN" "$PF_REL"
      say "proof-add — kind=walk head=$WALK_HEAD evidence=$PF_REL: written to the run's log."
      say "proof-add — $(walk_said "$PF_REL")"
      exit 0
    fi
    # The head is the one the evidence read (`proof_attested`); the working head only bounds it: a run's log read that
    # head on a clean tree, a review a commit on its history. A review's or reading's range starts at or before the last
    # proof of its question. A config still carrying `floor-attestation:` is refused by name. No checkout is asked.
    # A floor's logs are each judged by the floor's grammar (`_proof_floor_log`), the first refusal is the verb's, and
    # logs at different heads are refused naming each. The owed reds are the union.
    PF_OWED=""
    # A POINT'S RUN IS READ BY THE SAME GRAMMAR, ONE LOG, its row the one the log's name carries
    # (`point-run-<row>-<head>[-<n>].log`, regression-run --for's), which must be an open point of the plan.
    PF_POINT=""
    case "$PF_KIND/$PF_EVIDS" in regression/point-run-*|regression/*/point-run-*|regression/*$'\n'point-run-*)
      die "REFUSED — a point's run is never the head's whole run, so its log is recorded with proof-add point <log>, not as a regression. The plan is unchanged."
      exit 1 ;;
    esac
    if [ "$PF_KIND" = point ]; then
      PF_POINT="$(printf '%s' "${PF_REL##*/}" | sed -nE 's/^point-run-([A-Za-z0-9._]+)-[0-9a-f]{40}(-[0-9]+)?\.log$/\1/p')"
      if [ -z "$PF_POINT" ] || ! plan_verb_id_ok "$PF_POINT" || ! units_points "$PV_PLAN" "$PF_POINT" >/dev/null 2>&1; then
        die "REFUSED — $(clean "$PF_REL") is no point's run of $PV_PLAN: a point's proof cites the log regression-run --for <row> wrote, record/<wave>/point-run-<row>-<head>.log, for a test row whose task cell carries ' · point'. The plan is unchanged."
        exit 1
      fi
    fi
    if [ "$PF_KIND" = regression ] || [ "$PF_KIND" = point ]; then
      PF_FH=""; PF_FHEADS=""; PF_FRELS=""; PF_SPLIT=""; PF_RUNAT=""; PF_RUNRC=""
      while IFS='	' read -r _pf_real _pf_rel; do
        [ -n "$_pf_real" ] || continue
        if ! _pf_h="$(proof_attested regression "$_pf_real" "$PV_REPO" "$PV_PLAN" "" "$PV_REPO" "$PF_HEAD")"; then
          die "REFUSED — $(clean_whole "$_pf_h"). The plan is unchanged."
          exit 1
        fi
        # The proof names the recorded run the judge matched the log to.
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
        die "REFUSED — the logs read different heads: $(clean "$PF_FHEADS"); a regression is the runs of one head, so run each at one head and cite those logs together. The plan is unchanged."
        exit 1
      fi
      PF_HEAD="$PF_FH"; PF_REL="$PF_FRELS"
    elif ! PF_HEAD="$(proof_attested "$PF_KIND" "$PF_REAL" "$PV_REPO" "$PV_PLAN" "$PF_QUESTION" "$PV_REPO" "$PF_HEAD")"; then
      die "REFUSED — $(clean_whole "$PF_HEAD"). The plan is unchanged."
      exit 1
    fi
    # One record path is one pass: finding events are keyed `<record>#<n>`, so a second pass on a first's path would
    # inherit its deferrals and moves. A reading's path whose proof names another head, or that such an event names,
    # is refused (`proof_bind_awk`); a relaunched reader registering again at the same head is admitted.
    if [ -n "$PF_QUESTION" ]; then
      PF_PASS="$(proof_pass_conflict "$PV_PLAN" "$PF_REL" "$PF_HEAD")" \
        || { die "REFUSED — the run's facts could not be read, so whether $(clean "$PF_REL") is already a settled pass is not known; the plan is unchanged."; exit 2; }
      case "$PF_PASS" in
        head\ *)
          die "REFUSED — $(clean "$PF_REL") is already registered at $(clean "${PF_PASS#head }" | cut -c1-12), not ${PF_HEAD:0:12}: write the pass to a new record path. The plan is unchanged."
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
    # A reading registers at the head it names whatever build rows are open: what lands after it is the cover rule's.
    PF_EV=("kind=$PF_KIND" "head=$PF_HEAD" "evidence=$PF_REL")
    [ -z "$PF_QUESTION" ] || PF_EV+=("question=$PF_QUESTION" "reader=$PF_READER" "result=$PF_RESULT" "scope=$PF_SCOPE")
    [ -z "${PF_CALLS:-}" ] || PF_EV+=("calls=$PF_CALLS")
    # A red whole run's reds ride on its proof as owed=; evidence= is its logs, comma-joined; run= names the run it read.
    if [ "$PF_KIND" = regression ] || [ "$PF_KIND" = point ]; then
      [ -z "$PF_OWED" ] || PF_EV+=("owed=$PF_OWED")
      [ -z "$PF_RUNAT" ] || PF_EV+=("run=$PF_RUNAT")
      [ -z "$PF_RUNRC" ] || PF_EV+=("rc=$PF_RUNRC")
      [ -z "$PF_POINT" ] || PF_EV+=("point=$PF_POINT")
    fi
    # THE PROOF IS READ AS STANDING BY EVERY READ BELOW, and appended only once nothing is left to refuse.
    if ! proof_pending "${PF_EV[@]}"; then
      die "REFUSED — the proof's fields hold a | or a line break, which the run's log cannot hold; the plan is unchanged."
      exit 1
    fi
    # A rated reading's table deferrals are one event each, after the proof (`proof_finding_deferrals`).
    # No `check:`: a reader's rating is final.
    PF_FINDS=""; PF_PLANL=""
    if [ "$PF_SEV" = 1 ]; then
      PF_FINDS="$(proof_findings "$PF_REAL")"; PF_PLANL="$(proof_finding_lines "$PF_REL" "$PF_FINDS")"
      PF_NOSAID="$(printf '%s\n' "$PF_FINDS" | awk -F'\t' '($5 == "fix" || $5 == "defer") && $8 == "" { print $1; exit }')"
      if [ -n "$PF_NOSAID" ]; then
        die "REFUSED — finding $PF_NOSAID of $(clean "$PF_REL") carries no sentence: line, and the person reads one for each finding to fix or defer; write sentence: $PF_NOSAID <what goes wrong for them, with no file or line> under it, then run again: the same proof-add. The plan is unchanged."
        exit 1
      fi
    fi
    # A review proof returns to pending the one active `live:head` review row whose Files hold this evidence: with
    # --question the row that read it, else by its Files, either spelling. Its launch is cancelled in the
    # run's log after the proof (`units_dispatch_back`); one the log lacks stays. The next landing readies it.
    # With --reader a row returns only to its own reader, once each question it carries is read at this head;
    # PF_HELD names it till then.
    PF_BACK=""; PF_HELD=""
    PF_LIVE=""; [ "$PF_KIND" != review ] || PF_LIVE="$(_units_live "$PV_PLAN")" \
      || { die "REFUSED — the run's facts cannot be read, so a review row's launch cannot be taken back; the plan is unchanged; run again: the same proof-add."; exit 1; }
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
    pf_append || exit 2
    PF_ANS=""; [ -n "$PF_OWED" ] || case "$PF_KIND" in regression|point)
      PF_ANS="$(_proof_facts_read "$PV_PLAN" -F'|' -v l=",$PF_REL," "$(proof_fact_awk)"'
        ev() == "run" && index(l, "," line_kv("log") ",") { a = a "," line_kv("answers") } END { print a "," }' 2>/dev/null)" ;; esac
    for _pf_p in $([ -z "$PF_ANS" ] || units_points "$PV_PLAN" 2>/dev/null | awk -F'\t' -v a="$PF_ANS" -v me="$PF_POINT" '
        ($2 == "pending" || $2 == "active") && $1 != me && index(a, "," $1 ",") { print $1 }'); do
      if proof_event "$PV_PLAN" kind=point "head=$PF_HEAD" "evidence=$PF_REL" ${PF_RUNAT:+"run=$PF_RUNAT"} ${PF_RUNRC:+"rc=$PF_RUNRC"} "point=$_pf_p"; then
        say "proof-add — kind=point point=$_pf_p head=$PF_HEAD evidence=$PF_REL: the run answered it, written to the run's log."
      else say "proof-add — the run answered the point $_pf_p, and its proof could not be appended to the run's log: run the same proof-add again."; fi
    done
    [ "$PF_KIND:$PF_QUESTION" != review:evidence ] || while IFS='	' read -r _pf_ac _pf_v; do
      [ -z "$_pf_ac" ] || proof_event "$PV_PLAN" kind=verdict "ac=$_pf_ac" "verdict=$_pf_v" "head=$PF_HEAD" "evidence=$PF_REL" \
        || say "proof-add — the review is written, and the verdict of $(clean "$_pf_ac") could not be appended to the run's log: run the same proof-add again."
    done <<< "$(proof_row_verdicts "$PF_REAL")"
    if [ -n "$PF_PLANL" ] && ! proof_finding_deferrals "$PV_PLAN" "$PF_REL" "$PF_FINDS"; then
      die "proof-add — the $PF_KIND proof at $PF_HEAD is written, and its deferrals could not be appended to the run's log of $PV_PLAN: the findings the table defers are not deferred."
      exit 2
    fi
    _pf_ids="$PF_BACK"; PF_BACK=""
    for _pf_id in $_pf_ids; do
      _pf_nm="$(printf '%s\n' "$PF_LIVE" | awk -F'\t' -v id="$_pf_id" '$1 == id && $2 == "active" { print $3 }')"
      [ -n "$_pf_nm" ] || continue
      if units_dispatch_back "$PV_PLAN" "$_pf_id" "$_pf_nm"; then PF_BACK="${PF_BACK:+$PF_BACK }$_pf_id"
      else say "proof-add — $_pf_id still reads running: its launch as $_pf_nm could not be taken back in the run's log; once $_pf_nm is stopped, bash ${HOOK_DIR}/stop-orders.sh stopped $_pf_nm takes it back."; fi
    done
    # A failing reading opens the waive ask, past the cap its round at the cap; the judge's covered closes it.
    if [ "$PF_KIND" = review ] && [ -n "$PF_QUESTION" ]; then
      case "$PF_RESULT" in
        fail) if units_loop_stop "$PV_PLAN" "$PF_QUESTION"; then poker_loop_ask "$PV_PLAN" "$PV_REPO"
              else proof_owed open --answers waive "waive:$PF_QUESTION" "waiver: $PF_QUESTION" \
                "proof-add: the $PF_QUESTION review $PF_REL failed at ${PF_HEAD:0:12}: fix it, or waive $PF_QUESTION"; fi ;;
        *) _pf_js=""
           if bionic_need proof.sh facts_state && _pf_wh="$(proof_branch_head "$PV_PLAN" "$PV_REPO" 2>/dev/null)"; then
             _pf_js="$(facts_state "$PV_PLAN" "$_pf_wh" 2>/dev/null)"; [ $? -ne 2 ] || _pf_js=""
           fi
           [ -z "$_pf_js" ] || ! facts_question_covered "$_pf_js" "$PF_QUESTION" || proof_owed close "waive:$PF_QUESTION" "passing reading" ;;
      esac
    fi
    PF_FIELDS=""; [ -z "$PF_QUESTION" ] || PF_FIELDS=" question=$PF_QUESTION reader=$PF_READER result=$PF_RESULT scope=$PF_SCOPE ($PF_ROLE)"
    say "proof-add — kind=$PF_KIND head=$PF_HEAD evidence=$PF_REL$PF_FIELDS${PF_OWED:+ owed=$PF_OWED}: written to the run's log${PF_BACK:+; $PF_BACK back to pending, its launch taken back there}."
    [ -z "$PF_OWED" ] || say "proof-add — the whole run left $PF_OWED red: each is owed until a later landing runs it green (a fix row), or proof-add inherited <suite> finds it red at the base too."
    [ -z "$PF_PLANL" ] || printf '%s\n' "$PF_PLANL" | while IFS= read -r _pf_l; do say "proof-add — $_pf_l (in the run's log)"; done
    [ -z "$PF_FINDS" ] || proof_restates_unnamed "$PV_PLAN" "$PF_REL" "$PF_REAL" "$PV_REPO" 2>/dev/null | while read -r _pf_fid _pf_l; do
      say "proof-add — $(clean "$_pf_fid") restates $(clean "$_pf_l"), which names no finding of a pass this review replaces, so it stands as a finding of its own: name one as restates: ${_pf_fid##*#} <record>#<n>, or remove the line."; done
    # A deferral with no sentence is named here with the command that states it, read at the effective priority and
    # the newest sentence. Nothing waits on it.
    [ -z "$PF_PLANL" ] || proof_findings_standing "$PV_PLAN" "$PV_REPO" 2>/dev/null | while read -r _pf_fid _ _ _pf_p _; do
      [ "$_pf_p" = defer ] && [ "${_pf_fid%#*}" = "$PF_REL" ] || continue
      _pf_st="$(proof_finding_stated "$PV_PLAN" "$_pf_fid" 2>/dev/null)"
      [ -z "$_pf_st" ] || [ "$_pf_st" = - ] || continue
      say "proof-add — $(clean "$_pf_fid") is deferred with no Known-limits sentence: bash ${HOOK_DIR}/session-poker.sh finding-move $(clean "$_pf_fid") stated '<its sentence>'"
    done
    [ -n "$PF_HELD" ] && say "proof-add — $PF_HELD stays active until every question it carries is read at ${PF_HEAD:0:12}; it returns to pending on that review."
    [ -n "$PF_NONE" ] && say "proof-add — no active live review row holds $PF_REL in its Files: $PF_NONE stays active, nothing was returned to pending. If this record is that pass, its Files name another record: write the record under that name, or amend the row's Files."
    exit 0
  }

  # waive_answer <question|criterion> -> WV_REPLY, WV_MSG: the person's answer to waive:<it>; with none open that
  # states one, the ask is opened (`poker_asked`).
  waive_answer() {
    local rc
    poker_answer "waive:$1" "waive $1"; rc=$?
    [ "$rc" != 3 ] || poker_asked waive "waive:$1" waive "waiver: $1" "Waive $1 at the working head?"
    # The ask at the loop's cap also takes another pass, which is diagnose's; it waives nothing and is not spent here.
    if [ "$rc" = 0 ] && [ -z "${RP_MSG:-}" ]; then case "$PA_WORDS" in waive|*': waive') ;; *)
      die "REFUSED — the person answered waive:$1 with $(clean "$PA_WORDS"), which waives nothing; nothing is written. It is diagnose's: bash ${HOOK_DIR}/session-poker.sh diagnose $1 '<what the next fix changes>' --cause '<the cause>' --belongs '<where>' --missed '<why the last attempt missed it>' --adds <minutes>"
      rc=1 ;; esac; fi
    WV_REPLY="$PA_WORDS"; WV_MSG="$PA_MSG"
    return "$rc"
  }

  # waive_criterion -> the criterion WV_Q waived on the person's answer (and WV_WHY_RAW's why): 0 written, 1 refused, 2
  # when the libraries or the run's log cannot be reached.
  waive_criterion() {
    local who head why known ac="$WV_Q"
    said_load || return 2
    _proof_reader_load
    if ! declare -F reader_criteria >/dev/null 2>&1; then
      die "REFUSED — a criterion's waiver needs lib/reader.sh, which cannot be loaded from $BIONIC_LIB; nothing is written."
      return 2
    fi
    poker_lines_open waive
    known="$(reader_criteria "$PV_PLAN" 2>/dev/null)"
    case $'\n'"$known"$'\n' in
      *$'\n'"$ac"$'\n'*) : ;;
      *) die "REFUSED — '$(clean "$ac")' is neither a question to waive (evidence, adversarial, structure or all) nor a criterion $PV_PLAN names; nothing is written."
         return 1 ;;
    esac
    who="$(git -C "$PV_REPO" config user.name 2>/dev/null)"
    if [ -z "$who" ] || ! plan_verb_value_ok "$who"; then
      die "REFUSED — the project has no usable git user name (git config user.name) to record as the one who waived; nothing is written."
      return 1
    fi
    waive_answer "$ac" || return $?
    why="$(said_recorded "$(deferral_fold "$WV_WHY_RAW")")"
    head="$(proof_branch_head "$PV_PLAN" "$PV_REPO" 2>/dev/null)" || head=""
    case "$head" in *[!0-9a-f]*) head="" ;; esac
    proof_waiver_event "$PV_PLAN" "ac=$ac" ${head:+"head=$head"} "by=$who" "said=$WV_REPLY" "message=${WV_MSG%% *}" ${why:+"why=$why"} \
      || { die "REFUSED — the waiver of $ac could not be written to the run's log of $PV_PLAN (no record directory beside the plan, or the log cannot be written)."; return 2; }
    poker_owed_close "$PV_REPO" "waive:$ac" "waive" "$WV_MSG"
    say "waive — $ac waived on the person's answer, by $(clean "$who"): one waiver event in the run's log."
  }

  # waive: one waiver event, on the person's answer to the ask waive:<q> (`waive_answer`); the plan is not written:
  #
  #   waiver question=<q> head=<working head> by=<git user.name> said=<answer> message=<its id>
  #
  # covering the question up to the working branch's head, the one the judge asks about; a fact after it in the log is
  # newer. `waive all` writes evidence, adversarial and structure, in that order. The regression is never waived.
  #
  # A criterion of the plan is waived by the same writer:
  #
  #   waiver ac=<criterion> [head=<working head>] by=<git user.name> said=<answer> message=<its id> [why=<why>]
  #
  # read as the criterion discharged by a waiver; the head is written when the branch names one. Its ask
  # `waive:<criterion>` closes as a question's does.
  poker_verb_waive() { poker_verb_held waive_lines waive; }
  waive_lines() {
    if ! bionic_need proof.sh proof_waiver_event \
       || ! declare -F proof_waiver_event >/dev/null 2>&1; then
      die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; the plan is unchanged."
      exit 2
    fi
    if ! proof_question_ok "$WV_Q" waive; then
      waive_criterion
      exit $?
    fi
    WV_QS="$WV_Q"; [ "$WV_Q" != all ] || WV_QS="$PROOF_QUESTIONS"
    poker_lines_open waive
    WV_WHO="$(git -C "$PV_REPO" config user.name 2>/dev/null)"
    if [ -z "$WV_WHO" ] || ! plan_verb_value_ok "$WV_WHO"; then
      die "REFUSED — the project has no usable git user name (git config user.name) to record as the one who waived; the plan is unchanged."
      exit 1
    fi
    # The head is the working branch's ref (`proof_branch_head`), the one the judge reads the waiver against.
    WV_WB="$(plan_working_branch "$PV_PLAN")"
    WV_HEAD="$(proof_branch_head "$PV_PLAN" "$PV_REPO")" || WV_HEAD=""
    case "$WV_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — the plan's working-branch ${WV_WB:-(none named)} names no commit in $PV_REPO, so there is no head to waive at; the plan is unchanged."
        exit 1 ;;
    esac
    # A QUESTION'S WAIVER LETS A FAILED REVIEW THROUGH ON THE PERSON'S WORD: their answer to its ask, as a criterion's.
    waive_answer "$WV_Q" || exit $?
    WV_READS="$(review_readings "$PV_PLAN")" \
      || { die "REFUSED — the run's facts could not be read, so the findings a waiver closes are not known; nothing is written. Run again: bash ${HOOK_DIR}/session-poker.sh waive $WV_Q"; exit 2; }
    for _wv_q in $WV_QS; do
      proof_waiver_event "$PV_PLAN" "question=$_wv_q" "head=$WV_HEAD" "by=$WV_WHO" "said=$WV_REPLY" "message=${WV_MSG%% *}" \
        || { die "REFUSED — the $_wv_q waiver could not be written to the run's log of $PV_PLAN (no record directory beside the plan, or the log cannot be written)."; exit 2; }
      poker_owed_close "$PV_REPO" "waive:$_wv_q" "waive" "$WV_MSG"
      waive_owed_findings "$PV_PLAN" "$PV_REPO" "$_wv_q" "$WV_READS"
      say "waive — question=$_wv_q head=$WV_HEAD by $WV_WHO: written to the run's log."
    done
    [ "$WV_Q" != all ] || poker_owed_close "$PV_REPO" waive:all "waive" "$WV_MSG"
    exit 0
  }

  # finding-move: a registered finding moves to defer or fix only on the person's answer to its ask, finding:<id>
  # (`finding_answer`), read from a session the plan records, then this one. An S1, at `proof_finding_rating`'s rating, is never deferred. One finding
  # event, no plan write:
  #
  #   finding ref=<record>#<n> to=<defer|fix> by=<git user.name> words=<answer> message=<id> session=<sid> why=<why>
  #           [severity=<S> reach=<reach> title=<title> stated=<sentence>]          (the bracketed fields: a deferral)
  #
  # session= names the transcript holding the answer. The why folds by `deferral_fold`, both escaped by
  # `deferral_escape`; a `|` in either is refused. A move to defer is the finding's deferral too.
  #
  # `finding-move <record>#<n> fixed <row>` says a row of `## Tasks` fixed it, and takes no words:
  #
  # The finding reads fix until the row lands green, then fixed (`proof_fixed`); it counts against no fix-cap, and its
  # owed item closes. Its event is `finding ref=<record>#<n> to=fixed row=<T> by=orchestrator session=<sid>`.
  poker_verb_finding_move() { poker_verb_held finding_move_lines finding-move; }
  # finding_answer -> FM_WORDS, FM_MSG, FM_SES, FM_WHO: the person's answer to the finding's ask, which is the move
  # named; with none open that states one, the ask is opened (`poker_asked`).
  finding_answer() {
    local rc k q
    k="$(finding_owed_key "$FM_ID")"
    poker_answer "$k" "finding-move $FM_ID $FM_TO '<why>'"; rc=$?
    if [ "$rc" = 3 ]; then
      q="$(printf '%s\n' "$FM_READS" | awk -F'\t' -v ev="$FM_REC" '$1 == ev { print $2; exit }')"
      finding_ask_open "$FM_ID" "$FM_S" "$FM_R" "$FM_TITLE" "$q" asked
      poker_asked finding-move "$k"
    fi
    [ "$rc" = 0 ] || return "$rc"
    if [ -z "$RP_MSG" ] && [ "${PA_WORDS##*: }" != "$FM_TO" ]; then
      die "REFUSED — the person's answer to $k is not $FM_TO, so the finding is not moved that way; nothing is written. Fix: move it as they answered: session-poker.sh finding-move $FM_ID <their answer> '<why>'"
      return 1
    fi
    FM_WHO="$(git -C "$PV_REPO" config user.name 2>/dev/null)"
    if [ -z "$FM_WHO" ] || ! plan_verb_value_ok "$FM_WHO"; then
      die "REFUSED — no git user.name is set for $PV_REPO, and a move records who made it; set it, then move again. The plan is unchanged."
      return 1
    fi
    FM_WORDS="$PA_WORDS"; FM_MSG="$PA_MSG"; FM_SES="$PA_SES"
  }
  finding_move_lines() {
    if ! bionic_need proof.sh proof_finding_rating \
       || ! declare -F _proof_moved_to >/dev/null 2>&1; then
      die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; the plan is unchanged."
      exit 2
    fi
    [ -n "$FM_ROW" ] || said_load || exit 2
    FM_WHY=""; [ -n "$FM_ROW" ] || FM_WHY="$(said_recorded "$(deferral_fold "$FM_WHY_RAW")")"
    FM_SENT=""; [ -z "$FM_SENT_RAW" ] || FM_SENT="$(said_recorded "$(deferral_fold "$FM_SENT_RAW")")"
    if [ "$FM_SENT" = "-" ]; then
      die "REFUSED — '-' is what the continuation writes for a deferral with no sentence, so it cannot be one; nothing is written."
      exit 1
    fi
    poker_lines_open finding-move
    FM_REC="${FM_ID%#*}"; FM_N="${FM_ID##*#}"
    FM_READS="$(review_readings "$PV_PLAN")" \
      || { die "REFUSED — the run's facts could not be read, so the reviews it registers are not known; the plan is unchanged. Run again: bash ${HOOK_DIR}/session-poker.sh finding-move with the same arguments"; exit 2; }
    if ! printf '%s\n' "$FM_READS" | awk -F'\t' -v ev="$FM_REC" '$1 == ev { hit = 1 } END { exit !hit }'; then
      die "REFUSED — $(clean "$FM_REC") is no review the run registered (no review proof names it as its evidence), and only a registered finding is moved; the plan is unchanged."
      exit 1
    fi
    FM_DOCS="$(docs_root "$PV_REPO")"
    FM_F="$(proof_findings "$FM_DOCS/$FM_REC" 2>/dev/null | awk -F'\t' -v n="$FM_N" '$1 == n { print; exit }')"
    if [ -z "$FM_F" ]; then
      die "REFUSED — the review $(clean "$FM_REC") holds no finding $FM_N (read as $(clean "$FM_DOCS/$FM_REC")); the plan is unchanged."
      exit 1
    fi
    IFS='	' read -r _ FM_S FM_R _ _ _ FM_TITLE _ <<FM_FINDING
$FM_F
FM_FINDING
    FM_RATED="$(proof_finding_rating "$PV_PLAN" "$FM_ID" "$FM_S" "$FM_R")" \
      || { die "REFUSED — the run's facts could not be read, so the finding's moves are not known; nothing is written. Run again: bash ${HOOK_DIR}/session-poker.sh finding-move with the same arguments"; exit 2; }
    set -- $FM_RATED
    FM_S="$1"; FM_R="$2"
    if [ "$FM_TO" = defer ] && [ "$FM_S" = S1 ]; then
      die "REFUSED — $(clean "$FM_ID") is rated S1 $FM_R, and an S1 is never deferred, whoever asks; the plan is unchanged."
      exit 1
    fi
    if [ -n "$FM_ROW" ] && ! units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v r="$FM_ROW" '$1 == r { f = 1 } END { exit !f }'; then
      die "REFUSED — $FM_ROW is no row of the ## Tasks table of $PV_PLAN, and a finding is $([ "$FM_TO" = carried ] && echo carried || echo fixed) only by a row the plan carries; the plan is unchanged."
      exit 1
    fi
    # A finding a landing settled (`line_settle`) is refused, naming that landing. line.sh is asked for by this
    # function, since a fields library another library loaded holds only the reader's text.
    if bionic_need line.sh line_settled_by && FM_BY_LANDING="$(line_settled_by "$PV_PLAN" findings "$FM_ID")"; then
      die "REFUSED — $(clean "$FM_ID") was settled by the landing of ${FM_BY_LANDING% *} at ${FM_BY_LANDING#* }: that landing wrote it fixed and closed its ask, so no move corrects it; the plan is unchanged."
      exit 1
    fi
    # A CARRY TO A ROW THAT WILL NOT LAND AGAIN closes at once: to a landed row it is that row's fix, written as a move
    # to fixed; to a dropped row nothing will land, so only its ask closes and the line records the person's choice.
    FM_ROW_ST=""
    [ "$FM_TO" != carried ] || FM_ROW_ST="$(units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' -v r="$FM_ROW" '$1 == r { print $10; exit }')"
    [ "$FM_ROW_ST" != landed ] || FM_TO=fixed
    if [ -n "$FM_ROW" ] || [ "$FM_TO" = stated ]; then
      FM_WHO=orchestrator; FM_SES="$(session_id 2>/dev/null)" || FM_SES=""; FM_MSG=""
    else
      finding_answer || exit $?
    fi
    # A SENTENCE MOVES NOTHING: it is the orchestrator's, given before the release card, so it asks for no words. Its
    # event restates where the finding stands (its newest `to=`, which the reader's standing fact keeps): none, the
    # registration's deferral or a person's defer. A finding moved to fix or to a row is no carry, and is refused.
    if [ "$FM_TO" = stated ]; then
      _proof_findings_load "$PV_PLAN" || { die "REFUSED — the run's facts could not be read; nothing is written. Run again: bash ${HOOK_DIR}/session-poker.sh finding-move with the same sentence"; exit 2; }
      FM_STAND="$(printf '%s\n' "$_PROOF_FINDINGS" | awk -v id="$FM_ID" "$(proof_bind_awk)"'proof_bound($0) == id { t = proof_fkv($0, "to") } END { print t }')"
      case "$FM_STAND" in
        ''|deferred|defer) : ;;
        *) die "REFUSED — $(clean "$FM_ID") stands moved to $FM_STAND, and a Known-limits sentence is a carried finding's; nothing is written. A move to fix or to a row is no carry: state the sentence of a deferred finding, or move this one again with finding-move."; exit 1 ;;
      esac
      proof_finding_event "$PV_PLAN" "ref=$FM_ID" ${FM_STAND:+"to=$FM_STAND"} "stated=$(deferral_escape "$FM_SENT")" "by=$FM_WHO" ${FM_SES:+"session=$FM_SES"} \
        || { die "REFUSED — the sentence of $(clean "$FM_ID") could not be written to the run's log of $PV_PLAN; nothing is written. Run again: bash ${HOOK_DIR}/session-poker.sh finding-move with the same sentence"; exit 2; }
      say "finding-move — $(clean "$FM_ID") states its Known-limits sentence, by $(clean "$FM_WHO"); it stands where it stood${FM_STAND:+ ($FM_STAND)}, and the release card draws it."
      exit 0
    fi
    if [ -n "$FM_ROW" ]; then
      FM_EV="to=$FM_TO row=$FM_ROW by=$FM_WHO"
      proof_finding_event "$PV_PLAN" "ref=$FM_ID" "to=$FM_TO" "row=$FM_ROW" "by=$FM_WHO" ${FM_SES:+"session=$FM_SES"}
    elif [ "$FM_TO" = defer ]; then
      FM_EV="to=defer by=$FM_WHO, its deferral${FM_SENT:+ and its sentence}"
      proof_finding_event "$PV_PLAN" "ref=$FM_ID" to=defer "by=$FM_WHO" "words=$(deferral_escape "$FM_WORDS")" "message=${FM_MSG%% *}" "session=$FM_SES" \
        "why=$(deferral_escape "$FM_WHY")" "severity=$FM_S" "reach=$FM_R" "title=$(printf '%s' "$FM_TITLE" | tr '"' "'")" \
        ${FM_SENT:+"stated=$(deferral_escape "$FM_SENT")"}
    else
      FM_EV="to=$FM_TO by=$FM_WHO"
      proof_finding_event "$PV_PLAN" "ref=$FM_ID" "to=$FM_TO" "by=$FM_WHO" "words=$(deferral_escape "$FM_WORDS")" "message=${FM_MSG%% *}" "session=$FM_SES" \
        "why=$(deferral_escape "$FM_WHY")"
    fi || { die "REFUSED — the move of $(clean "$FM_ID") could not be written to the run's log of $PV_PLAN (no record directory beside the plan, or the log cannot be written)."; exit 2; }
    proof_owed close "$(carry_owed_key "$FM_ID")" "finding-move $FM_TO"
    # A DEFERRAL IS THE USER'S ANSWER, NOT THE END OF THE ASK: the finding is carried, so its item stays open answered
    # carry and waits on the release approval card, whose reply closes it.
    [ "$FM_TO" != defer ] || proof_owed answer "$(finding_owed_key "$FM_ID")" carry "release card"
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
      [ "$FM_ROW_ST" != landed ] || say "finding-move — $(clean "$FM_ID") carried to $FM_ROW, which has landed: the carry is that row's fix, written as a move to fixed, and its ask is closed now."
      say "finding-move — $(clean "$FM_ID") fixed by $FM_ROW, by $(clean "$FM_WHO"): its move is in the run's log. It reads fixed once $FM_ROW has landed green, and counts against no fix-cap."
      exit 0
    fi
    say "finding-move — $(clean "$FM_ID") to $FM_TO on the user's words, by $(clean "$FM_WHO"): its move is in the run's log ($(clean "$FM_EV"))."
    exit 0
  }

  # finding_disposition: one line per standing finding (`proof_findings_standing`), in its order:
  #
  #   finding <record>#<n> <S> user-facing=<on|off> record=<record> at=<path:line|-> row=<T<k>[,…]|—>
  #           state=<open|fixed|deferred|accepted> [stated="<sentence>"|stated=-] sentence="…" title="<title>"
  #
  # state is the owner's: fixed fixed, fix open, defer deferred, note accepted. An open finding no row or ruling
  # answers gets one owed item (`finding_owed_key`), an unruled deferral its carry item. The plan is not written;
  # unread facts are said on stderr, and the return is 2.
  finding_disposition() {
    bionic_need proof.sh proof_findings_standing \
      || { die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; no finding is read."; return 2; }
    DSP_DOCS="$(docs_root "$PV_REPO")"
    _proof_findings_load "$PV_PLAN" "$PV_REPO" && DSP_FEV="$_PROOF_FINDINGS" \
      && DSP_STAND="$(proof_findings_standing "$PV_PLAN" "$PV_REPO" 2>/dev/null)" \
      || { die "REFUSED — the run's facts could not be read, so no finding is read or opened. Run again: bash ${HOOK_DIR}/session-poker.sh release-approval"; return 2; }
    DSP_BORN="$(units_born_findings "$PV_PLAN" 2>/dev/null)" || DSP_BORN=""
    DSP_READS="$(review_readings "$PV_PLAN")" \
      || { die "REFUSED — the run's facts could not be read, so no finding is read or opened. Run again: bash ${HOOK_DIR}/session-poker.sh release-approval"; return 2; }
    # Per finding `<id> TAB <newest move> TAB <its fixed row> TAB <1 deferred> TAB <sentence>`, and `<id> TAB <born rows>`.
    DSP_FMOVES="$(printf '%s\n' "$DSP_FEV" | awk "$(proof_bind_awk)"'
  function unesc(s,   o, i, c) { o = ""; for (i = 1; i <= length(s); i++) { c = substr(s, i, 1); if (c == "\\" && i < length(s)) { i++; c = substr(s, i, 1) } o = o c }; return o }
  { b = proof_bound($0); if (b == "") next
    if (!(b in seen)) { seen[b] = 1; ord[++n] = b }
    m = proof_move_of($0); if (m != "") { to[b] = m; r[b] = proof_move_row($0) }
    if (proof_defers($0)) d[b] = 1
    v = proof_fkv($0, "said"); if (v != "") st[b] = v }
  END { for (i = 1; i <= n; i++) { b = ord[i]; print b "\t" to[b] "\t" r[b] "\t" ((b in d) ? 1 : 0) "\t" unesc(st[b]) } }')"
    DSP_BROWS="$(printf '%s\n' "$DSP_BORN" | awk -F'\t' '$3 != "" { if ($3 in v) v[$3] = v[$3] "," $1; else { v[$3] = $1; ord[++n] = $3 } }
  END { for (i = 1; i <= n; i++) print ord[i] "\t" v[ord[i]] }')"
    while IFS='	' read -r DSP_EV DSP_Q DSP_H; do
      [ -n "$DSP_EV" ] || continue
      if ! DSP_GOT="$(proof_findings "$DSP_DOCS/$DSP_EV" 2>&1)"; then
        say "review $(clean "$DSP_EV") ($DSP_Q) cannot be read: $(clean "$DSP_GOT")"
        continue
      fi
      while IFS='	' read -r DSP_N DSP_S DSP_R DSP_W _ _ DSP_T DSP_SAID; do
        [ -n "$DSP_N" ] || continue
        DSP_FID="$DSP_EV#$DSP_N"
        case $'\n'"$DSP_STAND" in
          *$'\n'"$DSP_FID "*) DSP_RX=$'\n'"$DSP_STAND"; DSP_RX="${DSP_RX#*$'\n'"$DSP_FID "}"; read -r _ _ DSP_P _ <<< "${DSP_RX%%$'\n'*}" ;;
          *) continue ;;
        esac
        DSP_MOVED=""; DSP_MV=""; DSP_DEF=0; DSP_ST=""; DSP_ROWS=""
        case $'\n'"$DSP_FMOVES" in
          *$'\n'"$DSP_FID"$'\t'*)
            DSP_RX=$'\n'"$DSP_FMOVES"; DSP_RX="${DSP_RX#*$'\n'"$DSP_FID"$'\t'}"; DSP_RX="${DSP_RX%%$'\n'*}"
            DSP_MOVED="${DSP_RX%%$'\t'*}"; DSP_RX="${DSP_RX#*$'\t'}"; DSP_MV="${DSP_RX%%$'\t'*}"; DSP_RX="${DSP_RX#*$'\t'}"
            DSP_DEF="${DSP_RX%%$'\t'*}"; DSP_ST="${DSP_RX#*$'\t'}" ;;
        esac
        case $'\n'"$DSP_BROWS" in
          *$'\n'"$DSP_FID"$'\t'*) DSP_RX=$'\n'"$DSP_BROWS"; DSP_RX="${DSP_RX#*$'\n'"$DSP_FID"$'\t'}"; DSP_ROWS="${DSP_RX%%$'\n'*}" ;;
        esac
        if [ "$DSP_MOVED" = fixed ]; then
          case ",$DSP_ROWS," in *",$DSP_MV,"*) : ;; *) DSP_ROWS="${DSP_ROWS:+$DSP_ROWS,}$DSP_MV" ;; esac
        fi
        DSP_STATED=""
        case "$DSP_P" in
          fixed) DSP_STATE=fixed ;;
          fix)
            DSP_STATE=open
            if [ -z "$DSP_ROWS" ] && [ -z "$DSP_MOVED" ] && declare -F owed_open >/dev/null 2>&1; then
              finding_ask_open "$DSP_FID" "$DSP_S" "$DSP_R" "$DSP_T" "$DSP_Q"
            fi ;;
          defer)
            DSP_STATE=deferred
            # An unruled deferral is a carry the run chose, an ask until the release card rules it; a move to defer
            # is the person's ruling, owing nothing.
            [ -n "$DSP_MOVED" ] \
              || proof_owed open --answers - "$(carry_owed_key "$DSP_FID")" "Carried $DSP_S finding" \
                   "$(clean "$DSP_FID") $DSP_S $DSP_R: $(clean "$DSP_T") — carried, not fixed; the release approval card rules it"
            [ "$DSP_DEF" != 1 ] || DSP_STATED="$DSP_ST" ;;
          *) DSP_STATE=accepted ;;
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
  # The last release is the nearest tag reachable from `integration-branch:` that is a proper ancestor of the working
  # head, else the plan's `base-sha:`. An empty range is refused.
  # Every run keeps its log, `release-check-<head>[-<n>].log` in the run's record: a `check-changed: <path>` line per
  # tracked path the command names and the range changes, then `head=<40-hex> rc=<exit>`. Exit 0 writes the
  # `kind=check` proof; any other prints the output and writes it with ` result=fail`. With no key it does nothing.
  poker_verb_release_check() {
    RC_CMD="$(config_value "$(project_root "$PWD")" release-check "" 2>/dev/null)"
    [ -n "$RC_CMD" ] || exit 0
    if ! bionic_need proof.sh proof_event \
       || ! declare -F proof_event >/dev/null 2>&1; then
      die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; nothing was run and the plan is unchanged."
      exit 2
    fi
    plan_verb_open release-check
    RC_WB="$(plan_working_branch "$PV_PLAN")"
    RC_CO=""; [ -z "$RC_WB" ] || RC_CO="$(proof_checkout "$PV_REPO" "$RC_WB")" || RC_CO=""
    RC_HEAD=""; [ -z "$RC_CO" ] || RC_HEAD="$(git -C "$RC_CO" rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)"
    case "$RC_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — no checkout of $PV_REPO has the plan's working-branch ${RC_WB:-(none named)} checked out, so there is no head to check; nothing was run and the plan is unchanged."
        exit 1 ;;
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
      die "REFUSED — no tag reachable from the plan's integration-branch (${RC_IB:-none named}) is a proper ancestor of the working head and its base-sha (${RC_BS:-none}) is no commit here, so the release range has no start; nothing was run and the plan is unchanged."
      exit 1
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
    # THE JUDGE IS THE RELEASE BASE (lib/worktree.sh `worktree_check_run`): the command runs as the range's start
    # holds it, never as the head being judged holds it, so a head cannot pass by rewriting its own check.
    worktree_check_run "$PV_REPO" "$PV_PLAN" "$RC_BASE" "$RC_BASE" "$RC_HEAD" "$RC_CO"; RC_RUN=$?
    [ "$RC_RUN" -ne 1 ] || exit 0
    if [ "$RC_RUN" -ne 0 ]; then
      die "REFUSED — the declared release-check ($(clean "$RC_CMD")) cannot be run as the release base ${RC_BASE:0:12} ($RC_FROM) holds it: $(clean "$WT_CHECK_OUT"). Nothing was run and the plan is unchanged."
      exit 1
    fi
    RC_OUT="$WT_CHECK_OUT"; RC_RC="$WT_CHECK_RC"; RC_JUDGED="judged-by=${WT_CHECK_JUDGE:0:12}"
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
              printf 'head=%s rc=%s\nbase=%s (%s)\njudged-by=%s (%s)\ncommand: %s\n' "$RC_HEAD" "$RC_RC" "$RC_BASE" "$RC_FROM" "$WT_CHECK_JUDGE" "$RC_FROM" "$RC_CMD"
              [ -z "$RC_LEFT" ] || printf 'check-dirtied: the check %s\n' "$RC_LEFT"
              printf '\n'
              [ -z "$RC_OUT" ] || printf '%s\n' "$RC_OUT"; } > "$RC_LOG" 2>/dev/null; then
      die "REFUSED — the check exited $RC_RC, but its log $RC_LOG cannot be written; the plan is unchanged.$RC_SAID"
      exit 1
    fi
    if [ "$RC_RC" -ne 0 ] || [ -n "$RC_LEFT" ]; then
      if ! proof_event "$PV_PLAN" kind=check "head=$RC_HEAD" "evidence=$RC_REL" result=fail; then
        die "REFUSED — the declared release-check ($(clean "$RC_CMD")) exited $RC_RC over ${RC_BASE:0:12}..${RC_HEAD:0:12} ($RC_FROM), and its failing fact could not be appended to the run's log of $PV_PLAN; its log is $RC_LOG.$RC_SAID"
        exit 1
      fi
      if [ -n "$RC_LEFT" ]; then
        die "REFUSED — check-dirtied: the declared release-check ($(clean "$RC_CMD")) $RC_LEFT, as land refuses a check that does; its log $RC_REL and a result=fail check fact at ${RC_HEAD:0:12} were written. Put back what it changed, make the check change nothing, and run release-check again.$RC_SAID"
        exit 1
      fi
      die "REFUSED — the declared release-check ($(clean "$RC_CMD")), $RC_JUDGED, exited $RC_RC over ${RC_BASE:0:12}..${RC_HEAD:0:12} ($RC_FROM); its log $RC_REL and a result=fail check fact at that head were written. Fix what it names, commit, and run release-check again.$RC_SAID"
      exit 1
    fi
    if ! RC_AT="$(proof_attested check "$RC_LOG" "$RC_CO")"; then
      die "REFUSED — $(clean "$RC_AT"). The plan is unchanged."
      exit 1
    fi
    if ! proof_event "$PV_PLAN" kind=check "head=$RC_AT" "evidence=$RC_REL"; then
      die "REFUSED — the check proof at ${RC_AT:0:12} could not be appended to the run's log of $PV_PLAN; its log is $RC_LOG. Run release-check again."
      exit 1
    fi
    say "release-check — kind=check head=$RC_AT base=$RC_BASE ($RC_FROM) evidence=$RC_REL: written to the run's log.$RC_SAID"
    # Each standing finding not fixed, with its priority (`proof_findings_standing`).
    proof_findings_standing "$PV_PLAN" "$PV_REPO" 2>/dev/null | while IFS= read -r _rc_f; do
      case "$_rc_f" in *' fixed "'*) ;; *) say "release-check — finding $(clean "$_rc_f")" ;; esac
    done
    # Each deferral, stated or not in the head's CHANGELOG.md; it refuses nothing.
    release_deferrals "$PV_PLAN" "$RC_CO/CHANGELOG.md"
    # The run's numbers: the report's line and each landed row, printed only.
    landing_report "$(_wt_proofs_path "$PV_REPO" "$PV_PLAN")" "$(cd "$PV_REPO" 2>/dev/null && pwd -P)" yes \
      | while IFS= read -r _rc_l; do say "release-check — $_rc_l"; done
    exit 0
  }

  # regression_detach_cmd <repo> <poker> <run args, quoted> <proof kind> <log, absolute> <log, docs-relative> -> one
  # command line: regression-run with <run args>, then proof-add <kind> over its log. It ends with the run's code when
  # the log was written; 75 when the gate did not admit it (told only by the BIONIC_NOT_ADMITTED note); 69 when it ran
  # nothing otherwise. booked.sh records the code; a 75 or a 69 is no run of the head.
  regression_detach_cmd() {
    local cmd
    cmd="cd $(printf '%q' "$1") || exit 1; bash $(printf '%q' "$2") regression-run $3; rc=\$?"
    cmd="$cmd; if [ -f $(printf '%q' "$5") ]; then bash $(printf '%q' "$2") proof-add $4 $(printf '%q' "$6") || :"
    cmd="$cmd; elif [ -n \"\${BIONIC_NOT_ADMITTED:-}\" ] && [ -s \"\$BIONIC_NOT_ADMITTED\" ]; then rc=75; else rc=69; fi; exit \"\$rc\""
    printf '%s' "$cmd"
  }

  # fr_code_past -> FR_FROM, the newest full run on FR_HEAD's first-parent chain (`proof_stands`), empty when none;
  # FR_CODE, the commits past it that are no prose or release path (`_proof_past_f` list).
  fr_code_past() {
    local st rest n
    FR_FROM=""; FR_CODE=0
    st="$(proof_stands "$PV_PLAN" "$PV_REPO" "$FR_HEAD" 2>/dev/null)" || return 0
    case "$st" in none"	"*|'') return 0 ;; esac
    rest="${st#*	}"; FR_FROM="${rest%%	*}"; rest="${rest#*	}"; n="${rest%%	*}"
    case "$FR_FROM" in [0-9a-f]*) : ;; *) FR_FROM=""; return 0 ;; esac
    case "$n" in ''|0|*[!0-9]*) return 0 ;; esac
    FR_CODE="$(_proof_past_f "$PV_PLAN" "$PV_REPO" "$FR_FROM" "$FR_HEAD" "" list 2>/dev/null \
      | awk '$1 == "landing" && $NF != "prose" && $NF != "release" { k++ } END { print k + 0 }')"
  }

  # regression-run: runs the `regression-command:` of `.bionic/config.yaml` (split on blanks, globbing off), else the
  # project's tests/run.sh whole, in the working branch's checkout. The head and dirty count (`_wt_piece_dirt`) are read
  # before and after; a run that moved either is refused, with no log. The log, `floor-run-<head>[-<n>].log` in the
  # run's record, opens `head=<40-hex> dirty=<n>`, then `command: <cmd>`, the output, and ends `rc=<n>`; the verb exits
  # with that code. It writes no proof: `proof-add regression` is its line's one writer and judges any log, so a project
  # may run its regression itself and cite the log. A run the gate never admitted writes no log and exits 0. With
  # neither key nor runner it refuses, naming that way; `floor-attestation:` is refused first (`proof_floor_retired`).
  # RULE 1-3 below refuse a whole run. A head past the last run is run again.
  # `starter=` on the run line: the orchestrator by default; `--starter person`, a hand-hold, the person's latest message.
  # `--for <row>` names the planned whole run it answers (`units_whole_runs`), written as `answers=` on its run line;
  # several rows, a merge or move, carry `--why`. `--unplanned '<reason>'` answers none, counted against the plan's
  # budget (`proof_runs`); past it a person's start, on their latest message. `--repeat --why '<why>'` is
  # THE REPEAT, below, recorded by a `repeat` event before it runs; a further repeat is the person's,
  # `--repeat --starter person`. A point's run is held by the point's own rows alone; rule 3
  # asks only that no whole run is running and no run of this point has its log at this head. Its log is
  # `point-run-<row>-<head>.log`, it folds no verdict, and `proof-add point` records a proof that never proves the head.
  poker_verb_regression_run() {
    FR_STARTER=orchestrator; FR_REASON=""; FR_POINT=""; FR_DETACH=""; FR_FOR=""; FR_UNPL=""; FR_WHY=""; FR_REG=""
    FR_REPEAT=""; FR_REPEAT_HAD=""; FR_FROM=""; FR_CODE=0; FR_ADDS=""; FR_ADDS_SAID=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --starter) case "${2:-}" in orchestrator|person) : ;; *) usage "regression-run --starter takes orchestrator or person." ;; esac
          FR_STARTER="$2"; shift 2 ;;
        --for) IFS=, read -r -a _fr_ids <<< "${2:-}"; FR_FOR=""
          for _fr_r in "${_fr_ids[@]}"; do plan_verb_id_ok "$_fr_r" || FR_FOR=","; FR_FOR="$FR_FOR${FR_FOR:+,}$_fr_r"; done
          [ $# -ge 2 ] && [ -n "$FR_FOR" ] && [ "${FR_FOR#,}" = "$FR_FOR" ] || usage "regression-run --for takes the planned whole runs' row ids, comma-joined."
          shift 2 ;;
        --unplanned|--why) [ $# -ge 2 ] || usage "regression-run $1 takes its reason, in quotes."
          if [ "$1" = --why ]; then FR_WHY="$2"; else FR_UNPL=yes; FR_REASON="$2"; fi; shift 2 ;;
        --detach) FR_DETACH=yes; shift ;;
        --repeat) FR_REPEAT=yes; shift ;;
        --adds) case "${2:-}" in ''|*[!0-9]*) usage "regression-run --adds takes the whole minutes the repeat adds." ;; esac
          FR_ADDS_SAID="$2"; shift 2 ;;
        *) usage "regression-run takes only --for <row>[,<row>] (several with --why '<why>'), --unplanned '<reason>', --repeat --why '<why>' [--adds <minutes>], --starter <orchestrator|person>, and --detach: it runs .bionic/config.yaml's regression-command: command, else tests/run.sh, at the working branch's head." ;;
      esac
    done
    [ -z "$FR_ADDS_SAID" ] || [ -n "$FR_REPEAT" ] || usage "regression-run: --adds goes with --repeat, the one run whose minutes are stated where no task gives them."
    if [ -n "$FR_REPEAT" ] && [ -n "$FR_FOR$FR_UNPL" ]; then
      die "REFUSED — --repeat is one more full run of its own and answers no planned row or unplanned reason; name one act: regression-run --repeat --why '<why>'. Nothing was run."
      exit 1
    fi
    [ -z "$FR_UNPL" ] || [ -z "$FR_FOR" ] && [ "$FR_STARTER$FR_UNPL" != personyes ] && [ -z "$FR_WHY$FR_FOR" -o -n "$FR_FOR$FR_REPEAT" ] \
      || usage "regression-run: --unplanned is the orchestrator's run that answers no planned row, and --why goes with --for or --repeat; name one act."
    case "$FR_REASON$FR_WHY" in
      *$'\n'*|*$'\r'*)
        die "REFUSED — a reason holds a line break, and the run line keeps it as one field; say it on one line. Nothing was run."
        exit 1 ;;
    esac
    if [ -n "$FR_REPEAT" ] && [ "$FR_STARTER" != person ] && [ -z "${FR_WHY//[[:space:]]/}" ]; then
      die "REFUSED — --repeat needs --why '<reason>': the repeat event and its run line keep why one more full run is owed; run again: regression-run --repeat --why '<why>'. Nothing was run."
      exit 1
    fi
    if [ -n "$FR_UNPL" ] && [ -z "${FR_REASON//[[:space:]]/}" ]; then
      die "REFUSED — --unplanned needs its reason, kept on its run line; run again: regression-run --unplanned '<reason>'. Nothing was run."
      exit 1
    fi
    case "$FR_FOR:${FR_WHY//[[:space:]]/}" in *,*:)
      die "REFUSED — --for $FR_FOR answers several planned runs with one, and a merged or moved run records why; run again: regression-run --for $FR_FOR --why '<why>'. Nothing was run."
      exit 1 ;;
    esac
    FR_ROOT="$(project_root "$PWD")"
    # The command's key is regression-command:; the old key is refused by name (`alias_gone_text`), even beside it.
    if declare -F alias_gone_text >/dev/null 2>&1 && alias_gone_text config "$(cat "$FR_ROOT/.bionic/config.yaml" 2>/dev/null)"; then
      die "REFUSED — $ALIAS_GONE_SAID. Nothing was run."
      exit 1
    fi
    FR_CMD="$(config_value "$FR_ROOT" regression-command "" 2>/dev/null)"
    if ! bionic_need proof.sh proof_state \
       || ! declare -F proof_state >/dev/null 2>&1; then
      die "REFUSED — the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB; nothing was run."
      exit 2
    fi
    if FR_RETIRED="$(proof_floor_retired "$FR_ROOT")"; then
      die "REFUSED — $(clean "$FR_RETIRED"). Nothing was run."
      exit 1
    fi
    plan_verb_open regression-run
    PK_FIELDS=(); [ "$FR_STARTER" != person ] || { poker_latest "$PV_PLAN" || exit 1; FR_REASON="$PK_SAID"; }
    said_load || exit 2; FR_REASON="$(said_recorded "$FR_REASON")"; FR_WHY="$(said_recorded "$FR_WHY")"
    FR_WR="$(units_whole_runs "$PV_PLAN" 2>/dev/null)"; FR_RUNS="$(printf '%s\n' "$FR_WR" | cut -f1 | paste -sd' ' -)"
    if [ -n "$FR_UNPL" ]; then
      read -r FR_N FR_M _ <<< "$(proof_runs "$PV_PLAN")"
      case "$FR_N:$FR_M" in
        *[!0-9:]*|:*|*:)
          die "REFUSED — unplanned-runs: ${FR_M:-(unread)} is no budget to count against; run again: regression-run --unplanned once it reads a whole number. Nothing was run."
          exit 1 ;;
      esac
      FR_A=0; [ "$FR_N" -lt "$FR_M" ] || { bionic_need plan-read.sh budget_rule && read -r _ FR_A _ <<< "$(budget_rule "$PV_PLAN" runs 2>/dev/null)"; }
      case "$FR_A" in ''|*[!0-9]*) FR_A=0 ;; esac
      if [ "$FR_N" -ge $(( FR_M + FR_A )) ]; then
        FR_PAST="budget runs: $FR_N of $FR_M ran, and its rule of $FR_A over is spent"
        proof_owed open --answers "run it" --proposes budget:runs "budget: runs" "$FR_PAST: the person rules"
        die "REFUSED — $FR_PAST, so the ask budget:runs is the person's; on their reply run regression-run --starter person. Nothing was run."
        exit 1
      fi
      FR_N=$((FR_N + 1))
    fi
    if [ -z "$FR_FOR$FR_UNPL$FR_REPEAT" ] && [ "$FR_STARTER" != person ]; then
      die "REFUSED — a whole run names the run it answers; run again: regression-run --for <row> for a planned one (${FR_RUNS:-this plan names none}), --unplanned '<reason>' for one the plan did not foresee, --repeat --why '<why>' for one more once code has landed past the last, or --starter person on the person's word. Nothing was run."
      exit 1
    fi
    printf -v FR_AGAIN '%q' "$FR_REASON"
    if [ -n "$FR_UNPL" ]; then FR_AGAIN="--unplanned $FR_AGAIN"
    elif [ "$FR_STARTER" = person ]; then FR_AGAIN="${FR_REPEAT:+--repeat }${FR_FOR:+--for $FR_FOR }--starter person"
    elif [ -n "$FR_REPEAT" ]; then FR_AGAIN="--repeat"
    else FR_AGAIN="--for $FR_FOR"; fi
    [ -z "$FR_WHY" ] || FR_AGAIN="$FR_AGAIN --why $(printf '%q' "$FR_WHY")"
    FR_UNADMITTED="regression-run — the gate did not admit the whole run, so nothing ran and no log was written; run regression-run $FR_AGAIN again."
    # One run answering a point and the regression row is the whole run; one answering points alone is the first's.
    for _fr_r in ${FR_FOR//,/ }; do
      case $'\n'"$FR_WR" in
        *$'\n'"$_fr_r"$'\t'*) _fr_k="$(printf '%s\n' "$FR_WR" | awk -F'\t' -v r="$_fr_r" '$1 == r { print $3 }')"
          if [ "$_fr_k" = point ]; then FR_POINT="${FR_POINT:-$_fr_r}"; else FR_REG=yes; fi ;;
        *) die "REFUSED — $_fr_r is no planned whole run of $PV_PLAN, which names ${FR_RUNS:-none}: a planned run is a test row whose task cell carries ' · point', or the regression row; run again: regression-run --for <row> naming one of them. Nothing was run."
           exit 1 ;;
      esac
    done
    [ -z "$FR_REG" ] || FR_POINT=""
    FR_WB="$(plan_working_branch "$PV_PLAN")"
    FR_CO=""; [ -z "$FR_WB" ] || FR_CO="$(proof_checkout "$PV_REPO" "$FR_WB")" || FR_CO=""
    FR_HEAD=""; [ -z "$FR_CO" ] || FR_HEAD="$(git -C "$FR_CO" rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)"
    case "$FR_HEAD" in
      [0-9a-f]*) : ;;
      *)
        die "REFUSED — no checkout of $PV_REPO has the plan's working-branch ${FR_WB:-(none named)} checked out, so there is no head to run the regression at; nothing was run."
        exit 1 ;;
    esac
    FR_WAVE="$(proof_plan_slug "$PV_PLAN")"
    FR_DOCS="$(docs_root "$PV_REPO")"
    # THE REPEAT. One more full run once code has landed past the last one (`fr_code_past`). The orchestrator has one;
    # a repeat on record at this head is that one again, after a run that wrote no log; a further one is the person's.
    if [ -n "$FR_REPEAT" ]; then
      fr_code_past
      if [ -z "$FR_FROM" ]; then
        die "REFUSED — no full run stands on ${FR_HEAD:0:12}'s history to repeat; the first is a planned one: regression-run --for <row> (${FR_RUNS:-this plan names none}). Nothing was run."
        exit 1
      fi
      if [ "$FR_CODE" -eq 0 ]; then
        die "REFUSED — no code has landed past the full run at ${FR_FROM:0:12}: what landed since is prose or a release, so nothing a suite runs differs, and a repeat would prove what is proved; the next whole run is at the head a landing of code makes: land it with spawn-worktree.sh ready. Nothing was run."
        exit 1
      fi
      if ! bionic_need gate.sh gate_repeats || ! FR_RPS="$(gate_repeats "$PV_PLAN")"; then
        die "REFUSED — the run's log cannot be read, so no earlier repeat can be counted; nothing was run. Once it reads, run again: regression-run $FR_AGAIN"
        exit 2
      fi
      FR_RP_SAME="$(printf '%s\n' "$FR_RPS" | awk -F'\t' -v h="$FR_HEAD" '$1 == h { print; exit }')"
      FR_RP_ELSE="$(printf '%s\n' "$FR_RPS" | awk -F'\t' -v h="$FR_HEAD" 'NF && $1 != h { print; exit }')"
      [ -z "$FR_RP_SAME" ] || FR_REPEAT_HAD=yes
      if [ "$FR_STARTER" != person ] && [ -n "$FR_RP_ELSE" ]; then
        FR_RP_BY="$(printf '%s\n' "$FR_RP_ELSE" | cut -f3)"
        die "REFUSED — the full run was repeated once already, at ${FR_RP_ELSE:0:12} (by $FR_RP_BY), and a further repeat is the person's: on their word run regression-run --repeat --starter person. Nothing was run."
        exit 1
      fi
      # A repeat runs the regression row again: its size is the minutes, stated only where it gives none.
      FR_REGROW="$(printf '%s\n' "$FR_WR" | awk -F'\t' '$3 == "regression" { print $1; exit }')"
      [ -z "$FR_REGROW" ] || ! bionic_need plan-read.sh plan_row_minutes || FR_ADDS="$(plan_row_minutes "$PV_PLAN" "$FR_REGROW")" || FR_ADDS=""
      if [ -n "$FR_ADDS" ] && [ -n "$FR_ADDS_SAID" ]; then
        die "REFUSED — the repeat adds the $FR_ADDS minutes of $FR_REGROW, the regression row it runs again, so --adds is not taken; run again without it: regression-run $FR_AGAIN. Nothing was run."
        exit 1
      fi
      FR_ADDS="${FR_ADDS:-$FR_ADDS_SAID}"
      [ -z "$FR_ADDS_SAID" ] || FR_AGAIN="$FR_AGAIN --adds $FR_ADDS_SAID"
      if [ -z "$FR_ADDS" ] && [ -z "$FR_REPEAT_HAD" ]; then
        die "REFUSED — a repeat records the minutes it adds, and ${FR_REGROW:+the size cell of }${FR_REGROW:-no regression row of the plan} gives none; run again with them stated: regression-run $FR_AGAIN --adds <minutes>. Nothing was run."
        exit 1
      fi
    fi
    FR_WHOLE=""
    if [ -n "$FR_POINT" ]; then
      FR_PST="$(units_points "$PV_PLAN" "$FR_POINT" 2>/dev/null | cut -f2)"
      case "$FR_PST" in pending|active) : ;; *)
        die "REFUSED — the point $FR_POINT reads $(clean "$FR_PST"), and only an open point is run; run again: regression-run --for <row> naming an open one of ${FR_RUNS:-none}. Nothing was run."
        exit 1 ;;
      esac
      FR_OPEN="$(units_floor_holds "$PV_PLAN" "$FR_POINT" 2>/dev/null | awk -F'\t' 'NF { printf "%s%s (step %s, %s)", (n++ ? ", " : ""), $1, $2, $3 }')"
      if [ -n "$FR_OPEN" ]; then
        die "REFUSED — rows the point $FR_POINT follows still write tracked files: $FR_OPEN; its run comes once they have landed: regression-run --for $FR_POINT then. Nothing was run."
        exit 1
      fi
      for _fr_l in "$FR_DOCS/record/$FR_WAVE/point-run-$FR_POINT-$FR_HEAD"*.log; do
        [ -f "$_fr_l" ] || continue
        die "REFUSED — the point $FR_POINT has its run at ${FR_HEAD:0:12}: ${_fr_l#"$FR_DOCS"/}; record it with proof-add point. Nothing was run."
        exit 1
      done
    fi
    FR_RUNNING="REFUSED — a whole run is running in the working checkout $(cd "$FR_CO" 2>/dev/null && pwd -P) now: the gate holds an open whole request for it (gate_list names it), and its log is this head's whole run once it ends. Nothing was run; if it ends saying the gate did not admit it, run regression-run $FR_AGAIN again then."
    if [ -z "$FR_CMD" ]; then
      if [ ! -f "$FR_CO/tests/run.sh" ]; then
        die "REFUSED — this project declares no regression-command: in .bionic/config.yaml, and the working checkout $(cd "$FR_CO" 2>/dev/null && pwd -P) holds no tests/run.sh to run as its regression; declare regression-command: <command> there, or run the regression yourself and cite its log (its first head= line head=<40-hex> dirty=0, its last line rc=0) with proof-add regression <log> [<log>…]. Nothing was run."
        exit 1
      fi
      FR_WHOLE=yes; FR_CMD="tests/run.sh"
      # RULE 1. The setting, not a run.
      if [ "$(plan_regression "$PV_PLAN")" = no ]; then
        die "REFUSED — the plan declares regression: no (Step 0), so it owes no whole run, and no approval overrides the setting; put it to the user, whose approval of a plan-amend changing its regression: line is the only way to change it: bash ${HOOK_DIR}/session-poker.sh plan-amend. Nothing was run."
        exit 1
      fi
      # RULE 2. A row the regression waits on still writes the head (a point's, asked above).
      FR_OPEN=""; [ -n "$FR_POINT" ] || FR_OPEN="$(units_floor_holds "$PV_PLAN" "" 2>/dev/null | awk -F'\t' 'NF { printf "%s%s (step %s, %s)", (n++ ? ", " : ""), $1, $2, $3 }')"
      if [ -n "$FR_OPEN" ]; then
        die "REFUSED — rows the regression waits on still write tracked files: $FR_OPEN; the whole run comes once, after the last of them lands, or it proves a head that does not survive their landing. Nothing was run."
        exit 1
      fi
      # RULE 3. ONE WHOLE RUN AT A HEAD. A log of tests/run.sh at this head refuses another: a red is a fix row's, its
      # own suites plus the red one, and the next whole run is at the head its landing makes. A whole run still running
      # in the checkout refuses one too: a second would wait behind it at the gate to prove the same head.
      if [ -n "$FR_POINT" ]; then
        if declare -F gate_whole_open >/dev/null 2>&1 && gate_whole_open "$FR_CO"; then die "$FR_RUNNING"; exit 1; fi
      elif whole_run_at_head "$FR_DOCS" "$FR_WAVE" "$FR_HEAD" "$FR_CO" tests/run.sh; then
        if [ -n "$WRA_LOG" ]; then
          die "REFUSED — the whole run runs once at a head, and ${FR_HEAD:0:12} has it: $WRA_LOG. A red suite is a fix row's: its own suites plus the red one, green at a later head. Nothing was run."
        else
          die "$FR_RUNNING"
        fi
        exit 1
      fi
      # A head the last full pass still proves is not run again: nothing a suite runs differs from the pass, so a run here
      # proves what is proved, and the next whole run is at the head a landing of code makes. The printer is the one reader.
      # A repeat asked the head above, so it is not judged again here.
      FR_GREEN=""; [ -n "$FR_POINT$FR_REPEAT" ] || FR_GREEN="$(_proof_head_judged "$PV_PLAN" "$PV_REPO" "$FR_HEAD" 2>/dev/null)"
      case "$FR_GREEN" in
        proved)
          FR_PASS="record/$FR_WAVE/regression-run-$(proof_last "$PV_PLAN" regression 2>/dev/null).log"
          for _fr_l in "$FR_DOCS/${FR_PASS%.log}"*.log; do [ -f "$_fr_l" ] && { FR_PASS="${_fr_l#"$FR_DOCS"/}"; break; }; done
          FR_ONE=""; fr_code_past
          [ "$FR_CODE" -eq 0 ] || FR_ONE=" Code has landed past the full run at ${FR_FROM:0:12}: one more full run is regression-run --repeat --why '<why>'."
          die "REFUSED — the full pass already proves ${FR_HEAD:0:12}, its log $FR_PASS. A pass runs where code lands, and the next whole run is at the head a landing of code makes: land it with spawn-worktree.sh ready.$FR_ONE Nothing was run and no log was written."
          exit 1 ;;
      esac
    elif declare -F gate_whole_open >/dev/null 2>&1 && gate_whole_open "$FR_CO"; then
      # A configured command is refused beside a running whole run as tests/run.sh is. Its log at a head refuses no
      # second run of it: that half of rule 3 is tests/run.sh's alone.
      die "$FR_RUNNING"
      exit 1
    fi
    FR_DIRT="$(_wt_piece_dirt "$FR_CO")"
    FR_DIRTY="$(printf '%s' "$FR_DIRT" | awk 'END { print NR + 0 }')"
    FR_DIRTY_SAY="regression-run — the tree was dirty (dirty=$FR_DIRTY), so proof-add regression refuses this log; commit and run regression-run $FR_AGAIN again."
    # A dirty tree is refused before the run: its log would count as the head's whole run while proof-add refuses it.
    # The check after the run guards a run that dirtied a clean tree.
    if [ -n "$FR_WHOLE" ] && [ "$FR_DIRTY" -ne 0 ]; then
      FR_PATHS="$(printf '%s\n' "$FR_DIRT" | sed -n '1,5p' | awk '{ printf "%s%s", (NR > 1 ? ", " : ""), $0 }')"
      FR_MORE=""; [ "$FR_DIRTY" -le 5 ] || FR_MORE=", and $((FR_DIRTY - 5)) more"
      die "REFUSED — the working checkout $(cd "$FR_CO" 2>/dev/null && pwd -P) is dirty (dirty=$FR_DIRTY): $(clean "$FR_PATHS")$FR_MORE. The whole run proves a committed head, and a log of a dirty tree is refused by proof-add regression yet would be the head's one whole run; nothing was run and no log was written; commit it and run regression-run $FR_AGAIN again."
      exit 1
    fi
    FR_STEM="regression-run"; [ -z "$FR_POINT" ] || FR_STEM="point-run-$FR_POINT"
    FR_REL="record/$FR_WAVE/$FR_STEM-$FR_HEAD.log"; FR_NTH=1
    while [ -e "$FR_DOCS/$FR_REL" ]; do FR_NTH=$((FR_NTH + 1)); FR_REL="record/$FR_WAVE/$FR_STEM-$FR_HEAD-$FR_NTH.log"; done
    # --detach starts the run and returns once every refusal is asked: a roster object `regression@<h8>` or
    # `point-<row>@<h8>`, status run, read-only, waived as no agent, its one suite run.sh, so the gate admits its runner;
    # `for=` holds its rows. booked.sh runs `regression_detach_cmd`. A live object refuses a second.
    if [ -n "$FR_DETACH" ]; then
      FR_SID="$(session_id)" || FR_SID=""
      FR_ROSTER=""; [ -z "$FR_SID" ] || FR_ROSTER="$(roster_path "$PV_REPO" "$FR_SID")"
      if [ -z "$FR_ROSTER" ] || [ -L "$FR_ROSTER" ] || ! tmp_dir_ok "${FR_ROSTER%/*}" \
         || { [ ! -f "$FR_ROSTER" ] && ! roster_header > "$FR_ROSTER" 2>/dev/null; }; then
        die "REFUSED — --detach puts the run on this session's roster, and ${FR_ROSTER:-none can be named (no CLAUDE_CODE_SESSION_ID)} cannot be written safely; run regression-run $FR_AGAIN without --detach. Nothing was run."
        exit 1
      fi
      FR_NAME="regression@${FR_HEAD:0:8}"; FR_KIND=regression
      [ -z "$FR_POINT" ] || { FR_NAME="point-$FR_POINT@${FR_HEAD:0:8}"; FR_KIND=point; }
      if run_load_row "$(run_row_of "$FR_ROSTER" "$FR_NAME")" "$FR_ROSTER" && run_read && [ "$RUN_STATE" = RUNNING ]; then
        die "REFUSED — $FR_NAME is running ($(run_state_words)); it records its own proof when it ends, and the tick names it RUNNING until then: bash ${HOOK_DIR}/session-poker.sh tick. Nothing was started."
        exit 1
      fi
      FR_ROW="$(roster_row status=run session="$FR_SID" name="$FR_NAME" agent_id= launched_at="$(iso_now)" \
        subagent_type=bionic:test-runner model= deliverable= source= duration= progress= claims= cadence= absent= \
        waiver="a whole run regression-run started detached, not an agent: its log and its proof are its record" \
        suites_allowed=run.sh suites_source=DECLARED tool_use_id= plan="$PV_PLAN" ${FR_FOR:+"for=$FR_FOR"})" && printf '%s\n' "$FR_ROW" >> "$FR_ROSTER" 2>/dev/null || {
        die "REFUSED — the run's row could not be written to $FR_ROSTER; run it in the foreground: bash ${HOOK_DIR}/session-poker.sh regression-run $FR_AGAIN. Nothing was run."
        exit 1
      }
      FR_ARGS="$FR_AGAIN"
      FR_OUT="$( cd "$PV_REPO" 2>/dev/null && CLAUDE_CODE_SESSION_ID="$FR_SID" "${BASH:-bash}" "$BIONIC_LIB/../booked.sh" \
        --detach --no-wait --agent "$FR_NAME" --suites run.sh --stamp-dir "$FR_CO" \
        -- "$(regression_detach_cmd "$PV_REPO" "$HOOK_DIR/session-poker.sh" "$FR_ARGS" "$FR_KIND" "$FR_DOCS/$FR_REL" "$FR_REL")" 2>&1 </dev/null )"
      FR_BLOG="$(printf '%s\n' "$FR_OUT" | sed -nE 's/^booked: (started|attached) pid=[0-9]+ log=(.*) run=[^ ]*$/\2/p' | head -n 1)"
      if [ -z "$FR_BLOG" ]; then
        die "REFUSED — the run at ${FR_HEAD:0:12} could not be started detached: $(clean "$(printf '%s' "$FR_OUT" | head -n 1)"); run it in the foreground: bash ${HOOK_DIR}/session-poker.sh regression-run $FR_AGAIN."
        exit 1
      fi
      say "regression-run started $FR_NAME (log $FR_BLOG)"
      exit 0
    fi
    # The verb files the whole request at the gate (kind whole, its tree=, keyed by the command) before the command
    # starts and ends it with the command's code, since only an open request tells another regression-run that a whole
    # run is running (`whole_run_at_head`). BIONIC_GATE_ADMIT names it, so a runner beneath files nothing; a verb started
    # inside another admission files nothing. A dead holder's request reads closed. Asked in this shell, the id read
    # back through a file, since the holder and gate_end's `times` are this shell's.
    FR_GATE=""; FR_GATE_OWN=0
    if declare -F gate_ask_into >/dev/null 2>&1 && FR_IDF="$(mktemp "${TMPDIR:-/tmp}/bionic-regression-gate.XXXXXX")"; then
      FR_HERE="$PWD"; FR_ASK=2
      if cd "$FR_CO" 2>/dev/null; then
        gate_ask_into "$FR_IDF" whole "${FR_CMD:0:60}"; FR_ASK=$?
        FR_GATE="$GATE_ASK_ID"
        cd "$FR_HERE" 2>/dev/null || :
      else
        rm -f "$FR_IDF"
      fi
      case "$FR_ASK" in
        0)
          case "$(sed -n 's/^holder=//p' "$(gate_dir)/requests/$FR_GATE" 2>/dev/null | tail -n 1)" in "$$:"*) FR_GATE_OWN=1 ;; esac
          export BIONIC_GATE_ADMIT="$FR_GATE" ;;
        75)
          die "$FR_UNADMITTED"
          poker_note_tell "regression-run: not admitted"
          exit 0 ;;
        *)
          FR_GATE=""
          say "regression-run — the gate's store $(gate_dir) cannot be written, so this whole run runs unbooked, and a second regression-run cannot see it running." ;;
      esac
    fi
    # The repeat is recorded before it runs, once admitted: a repeat that cannot be recorded does not run.
    if [ -n "$FR_REPEAT" ] && [ -z "$FR_REPEAT_HAD" ]; then
      if ! bionic_need line.sh line_event \
         || ! line_event "$PV_PLAN" repeat "head=$FR_HEAD" "from=$FR_FROM" "by=$FR_STARTER" "why=${FR_WHY:-$FR_REASON}" "adds=$FR_ADDS" 2>/dev/null; then
        [ "$FR_GATE_OWN" -ne 1 ] || gate_end "$FR_GATE" 1 >/dev/null 2>&1 || :
        die "REFUSED — the repeat event could not be written to the plan's run log, and a repeat runs only on its record; nothing was run. Once the log can be written, run again: regression-run $FR_AGAIN"
        exit 1
      fi
    fi
    FR_TMP="$(mktemp "${TMPDIR:-/tmp}/bionic-regression-run.XXXXXX")" || {
      [ "$FR_GATE_OWN" -ne 1 ] || gate_end "$FR_GATE" 1 >/dev/null 2>&1 || :
      die "REFUSED — no scratch file for the regression's output can be made under ${TMPDIR:-/tmp}; nothing was run."
      exit 1
    }
    # A verb started with HUP, INT or QUIT ignored hands that to the whole run, which no bash can undo; perl can. Both
    # arms exec through one perl that resets the three and execs the command unchanged (an exec failure ends 127 or
    # 126). No perl on PATH: launched as it is.
    FR_SIGDFL=()
    command -v perl >/dev/null 2>&1 && FR_SIGDFL=(perl -e '$SIG{$_} = "DEFAULT" for qw(HUP INT QUIT); exec { $ARGV[0] } @ARGV; exit($!{ENOENT} ? 127 : 126)' --)
    # The command is handed a note of its own (THE NOTE, above): the runner that ran nothing writes it and exits 0.
    # It is handed none of a hook's roots: a project's own command judges the tree it runs in, never the starter's.
    FR_UNENV=(-u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR)
    FR_NOTE="$(poker_note_make)" || FR_NOTE=""
    if [ -n "$FR_WHOLE" ]; then
      ( cd "$FR_CO" 2>/dev/null || exit 1
        BIONIC_NOT_ADMITTED="$FR_NOTE" BIONIC_TEST_TIMING="$FR_TMP.sec" exec env "${FR_UNENV[@]}" ${FR_SIGDFL[@]+"${FR_SIGDFL[@]}"} bash tests/run.sh ) </dev/null > "$FR_TMP" 2>&1
    else
      ( cd "$FR_CO" 2>/dev/null || exit 1
        set -f
        # shellcheck disable=SC2086  # the configured command splits on blanks, as release-check's does
        BIONIC_NOT_ADMITTED="$FR_NOTE" exec env "${FR_UNENV[@]}" ${FR_SIGDFL[@]+"${FR_SIGDFL[@]}"} $FR_CMD ) </dev/null > "$FR_TMP" 2>&1
    fi
    FR_RC=$?
    FR_RC="$(poker_note_said "$FR_NOTE" "$FR_RC")"
    if [ "$FR_GATE_OWN" -eq 1 ]; then gate_end "$FR_GATE" "$FR_RC" >/dev/null 2>&1 || :; unset BIONIC_GATE_ADMIT; fi
    # A WHOLE RUN THE GATE NEVER ADMITTED RAN NOTHING (tests/run.sh: its note written before any suite, no verdict,
    # read as 75 above), so there is no run of the head to log, and the answer is an ordinary one.
    if [ -n "$FR_WHOLE" ] && [ "$FR_RC" -eq 75 ] && ! /usr/bin/grep -q '^Gating: ' "$FR_TMP" 2>/dev/null; then
      cat "$FR_TMP"; rm -f "$FR_TMP"
      die "$FR_UNADMITTED"
      poker_note_tell "regression-run: not admitted"
      exit 0
    fi
    FR_NOW="$(git -C "$FR_CO" rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)"
    FR_DIRTY2="$(_wt_piece_dirt "$FR_CO" | awk 'END { print NR + 0 }')"
    FR_MOVED=""
    [ "$FR_NOW" = "$FR_HEAD" ] || FR_MOVED="head ${FR_HEAD:0:12} to ${FR_NOW:-<none>}"
    [ "$FR_DIRTY2" = "$FR_DIRTY" ] || FR_MOVED="${FR_MOVED:+$FR_MOVED, }dirty=$FR_DIRTY to dirty=$FR_DIRTY2"
    if [ -n "$FR_MOVED" ]; then
      cat "$FR_TMP"; rm -f "$FR_TMP"
      die "REFUSED — the regression ($(clean "$FR_CMD")) moved the working checkout $FR_CO while it ran ($FR_MOVED); no log was written. Put back what it changed and run regression-run $FR_AGAIN again."
      exit 1
    fi
    FR_LOG="$FR_DOCS/$FR_REL"
    if ! mkdir -p "${FR_LOG%/*}" 2>/dev/null \
       || ! { printf 'head=%s dirty=%s\ncommand: %s\n' "$FR_HEAD" "$FR_DIRTY" "$FR_CMD"; awk '{ print }' "$FR_TMP"; printf 'rc=%s\n' "$FR_RC"; } > "$FR_LOG" 2>/dev/null; then
      cat "$FR_TMP"; rm -f "$FR_TMP"
      die "REFUSED — the regression exited $FR_RC, but its log $FR_LOG cannot be written."
      exit 1
    fi
    # The runner's seconds rows live and die with the log.
    [ ! -s "$FR_TMP.sec" ] || mv "$FR_TMP.sec" "${FR_LOG%.log}.sec" 2>/dev/null
    # The run is recorded where its proof looks: one `ev=run` line in the run log (`line_run_event`) with the log's
    # record path, the head and dirty count read before, the exit and the log's sha256, so `proof-add` accepts this
    # log as it is now and no hand-written one.
    FR_SHA="$(_proof_sha256 "$FR_LOG")" || FR_SHA=""
    bionic_need line.sh line_event
    if [ -z "$FR_SHA" ] || ! declare -F line_event >/dev/null 2>&1 \
       || ! line_run_event "$(line_log "$PV_PLAN")" "log=$FR_REL" "head=$FR_HEAD" "dirty=$FR_DIRTY" "rc=$FR_RC" "sha256=$FR_SHA" \
              "starter=$FR_STARTER" ${FR_REASON:+"reason=$FR_REASON"} ${PK_FIELDS[@]+"${PK_FIELDS[@]:1}"} ${FR_FOR:+"answers=$FR_FOR"} \
              ${FR_UNPL:+answers=unplanned "unplanned=$FR_N/$FR_M"} ${FR_WHY:+"why=$FR_WHY"} 2>/dev/null; then
      die "regression-run — the run line for $FR_REL could not be written to the plan's landing record$([ -n "$FR_SHA" ] || printf ' (no sha256 tool answered)'), so proof-add regression will refuse this log as no recorded run."
    elif [ -n "$FR_UNPL" ] && [ "$FR_N" -gt "$FR_M" ]; then
      { bionic_need worktree.sh worktree_overrun_event && worktree_overrun_event "$PV_REPO" "$PV_PLAN" runs "$FR_N" "$FR_M"; } 2>/dev/null || :
    fi
    # A clean whole run folds into one verdict per suite at its head (`proof_regression_fold`); a dirty run folds nothing.
    if [ -n "$FR_WHOLE" ] && [ -z "$FR_POINT" ] && [ "$FR_DIRTY" -eq 0 ] && ! proof_regression_fold "$PV_PLAN" "$FR_CO" "$FR_HEAD" "$FR_LOG" "$FR_REL" 2>/dev/null; then
      say "regression-run — this run's per-suite facts could not be written to the plan's landing record; the judge reads the run's proof line at ${FR_HEAD:0:12} alone."
    fi
    if [ -n "$FR_WHOLE" ]; then
      FR_VERDICT="$(proof_floor_owed "$FR_LOG" count)"
      [ -z "$FR_VERDICT" ] || FR_VERDICT="Gating: ${FR_VERDICT%/*} passed, $((${FR_VERDICT#*/} - ${FR_VERDICT%/*})) failed"
      rm -f "$FR_TMP"
      say "regression-run — the whole run (tests/run.sh) at ${FR_HEAD:0:12} exited $FR_RC${FR_VERDICT:+ ($FR_VERDICT)}: head=$FR_HEAD dirty=$FR_DIRTY rc=$FR_RC evidence=$FR_REL"
      if [ "$FR_DIRTY" -ne 0 ]; then
        say "$FR_DIRTY_SAY"
      else
        # Each red suite is traced to its landing before this run is recorded.
        for FR_S in $([ "$FR_RC" -eq 0 ] || proof_floor_owed "$FR_LOG" | tr , ' '); do
          FR_B="$(line_whole_red "$PV_PLAN" "$FR_S" "$FR_HEAD")"; [ -z "$FR_B" ] || say "regression-run — $FR_B"; done
        if [ -n "$FR_POINT" ]; then
          [ "$FR_RC" -eq 0 ] || say "regression-run — a red run of the point $FR_POINT: proof-add point records it with its red suites owed, each a fix row's (task-add <id> --born regression:<name>)."
          say "regression-run — record it: bash ${HOOK_DIR}/session-poker.sh proof-add point $FR_REL"
        else
          [ "$FR_RC" -eq 0 ] || say "regression-run — a red whole run is the regression's candidate: proof-add regression records it with its red suites owed, each closed by a later landing that runs it green (a fix row)."
          say "regression-run — record it: bash ${HOOK_DIR}/session-poker.sh proof-add regression $FR_REL"
        fi
      fi
      exit "$FR_RC"
    fi
    if [ "$FR_RC" -ne 0 ]; then
      cat "$FR_TMP"; rm -f "$FR_TMP"
      die "regression-run — the regression ($(clean "$FR_CMD")) exited $FR_RC at ${FR_HEAD:0:12}; its log is $FR_REL. Fix what it names, commit, and run regression-run $FR_AGAIN again."
      exit "$FR_RC"
    fi
    rm -f "$FR_TMP"
    say "regression-run — head=$FR_HEAD dirty=$FR_DIRTY rc=0 evidence=$FR_REL"
    if [ "$FR_DIRTY" -ne 0 ]; then
      say "$FR_DIRTY_SAY"
    else
      say "regression-run — record it: bash ${HOOK_DIR}/session-poker.sh proof-add ${FR_POINT:+point}${FR_POINT:-regression} $FR_REL"
    fi
    exit 0
  }
