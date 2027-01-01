#!/bin/bash
# payload/scripts/lib/proof.sh — the proof record: one `proof_event` per proof, naming the commit a test pass or a review read.
# The head is never an operand: `proof_attested` reads it from the evidence and holds it to the working branch.
# A `check` is written only by `session-poker.sh release-check`, its evidence that verb's log.
# Sourced, never executed; reads nothing at load. bash 3.2.

# `kind=floor` reads as `regression` through lib/alias.sh, in `proof_take`.
PROOF_KINDS="regression review task check walk"
# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# alias.sh is sourced softly: without it only the current spellings are read.
bionic_need alias.sh alias_read
# _proof_alias_norm -> lib/alias.sh's kind statements.
_proof_alias_norm() { if declare -F alias_awk_norm >/dev/null 2>&1; then alias_awk_norm "$@"; else printf ' '; fi; }
# Built once at load: `proof_take` is pasted into every reader.
_PROOF_KIND_NORM="$(_proof_alias_norm kind PROOF_KIND)"
# A reading's questions, results and scopes, and a structure check's answers.
PROOF_QUESTIONS="evidence adversarial structure"
PROOF_RESULTS="pass flag fail"
PROOF_SCOPES="piece whole"
PROOF_CHECK_ANSWERS="PASS FLAG FAIL n/a"
PROOF_READER_ROLES="bionic:auditor bionic:critic"
# Per rigor (lib/run.sh `rigor_level`), the role answering each question, in PROOF_QUESTIONS' order.
PROOF_DEALING="single=bionic:critic,bionic:critic,bionic:critic double=bionic:auditor,bionic:critic,bionic:critic"
# The questions that read the code; at wave scale each also owes a read of the whole.
PROOF_CODE_QUESTIONS="adversarial structure"
# A rating's two parts; what becomes of a cause is its call (`cause_state`).
PROOF_SEVERITIES="S1 S2 S3 S4"
PROOF_REACHES="on off"

proof_kind_ok() {
  case " $PROOF_KINDS " in *" ${1:-} "*) [ -n "${1:-}" ] ;; *) return 1 ;; esac
}

proof_question_ok() {
  local qs="$PROOF_QUESTIONS"
  [ "${2:-}" != waive ] || qs="$qs all"
  case " $qs " in *" ${1:-} "*) [ -n "${1:-}" ] ;; *) return 1 ;; esac
}

# proof_line <kind> <head> <at> <evidence> [<question> <reader> <result> <scope>] -> a `proved:` line, for suites.
proof_line() {
  if [ -n "${5:-}" ]; then
    printf 'proved: kind=%s head=%s at=%s evidence=%s question=%s reader=%s result=%s scope=%s\n' \
      "$1" "$2" "$3" "$4" "$5" "${6:-}" "${7:-}" "${8:-}"
  else
    printf 'proved: kind=%s head=%s at=%s evidence=%s\n' "$1" "$2" "$3" "$4"
  fi
}

# proof_floor_line <head> <at> <evidence> [<owed>] [<run>] -> a regression `proved:` line, with `owed=<suites>` when
# the run left suites red and <run> (`run=<at> head=<sha> rc=<n>`) at its end. No `owed=` is a green run.
proof_floor_line() {
  local l
  if [ -n "${4:-}" ]; then
    l="$(printf 'proved: kind=regression head=%s at=%s evidence=%s owed=%s' "$1" "$2" "$3" "$4")"
  else
    l="$(proof_line regression "$1" "$2" "$3")"
  fi
  printf '%s%s\n' "$l" "${5:+ $5}"
}

# WHAT A TEST FILE IS KNOWN BY, wherever a red, a debt or a run of it is kept: its path in the repository, awk
# `test_id(t)`. A bare name is the short form of tests/<name>, so a file at the top is `./<name>`. A path from outside,
# or with a folder holding a mark a kept list splits on, leaves its file name alone.
_PROOF_TEST_ID_AWK='function test_id(t) {
  while (t ~ /^\.\/.*\//) t = substr(t, 3)
  if (t ~ /^\// || t ~ /[,|].*\// || t ~ /^tests\/[^\/]*$/) sub(/.*\//, "", t)
  return t }
'
proof_test_id() { awk "$_PROOF_TEST_ID_AWK"'BEGIN { print test_id(ARGV[1]) }' "${1:-}"; }

# A byte that is no character stops awk in a UTF-8 locale.
_proof_log_awk() { LC_ALL=C awk "$@"; }

# proof_floor_owed <log> [owed|count] -> the files its last run left red, comma-joined by `test_id` (the `Failed:`
# block after the last `Gating:` after the last `head=`; none for `rc=0`), or that `Gating:` as `<passed>/<total>`.
proof_floor_owed() {
  _proof_log_awk -v m="${2:-owed}" "$_PROOF_TEST_ID_AWK"'
    NF { last = $0 }
    /^head=([0-9a-f]+|none) dirty=([0-9]+|none)$/ { seen = 1; o = g = ""; inf = 0; next }
    !seen { next }
    /^Gating: [0-9]+ passed, [0-9]+ failed$/ { o = ""; inf = 0; v = 1; g = $2 "/" ($2 + $4); next }
    v && $0 == "Failed:" { inf = 1; next }
    inf && /^    - [^ ]/ { s = substr($0, 7); sub(/ .*$/, "", s); s = test_id(s); o = o (o == "" ? "" : ",") s; next }
    inf { inf = 0 }
    END { if (m == "count") { if (g != "") print g } else if (o != "" && last !~ /^rc=0[ \t\r]*$/) print o }' "${1:-/dev/null}" 2>/dev/null
}

# proof_inherited_lines <plan> -> `inherited: <suite> base=<sha> head=<sha> at=<ISO-UTC> evidence=<log>` per inherited
# proof; exit 2 when the run's state cannot be read.
proof_inherited_lines() {
  [ -f "${1:-}" ] || return 0
  _proof_state_at "$1" || return 2
  reader_filter "$1" proof state '
    $1 == "inherited" && line_kv("suite") != "" { printf "inherited: %s base=%s head=%s at=%s evidence=%s\n", line_kv("suite"), line_kv("base"), line_kv("head"), line_kv("at"), line_kv("evidence") }'
}

# proof_inherited <plan> -> the inherited suites, comma-joined, each once; exit 2 when the facts cannot be read.
proof_inherited() {
  local l
  l="$(proof_inherited_lines "${1:-}")" || return 2
  [ -n "$l" ] || return 0
  printf '%s\n' "$l" | awk "$_PROOF_TEST_ID_AWK"'
    { split($0, w, /[ \t]+/); s = test_id(w[2])
      if (!(s in seen)) { seen[s] = 1; o = o (o == "" ? "" : ",") s } }
    END { if (o != "") print o }'
}

proof_approved() {
  [ -f "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _proof_ask "$1" reader_q_approved "$1" "$2" >/dev/null
}

# proof_approved_head <plan> <name> -> the 40-hex head the standing approval of <name> records, read fresh; 1 none;
# 2 unreadable.
proof_approved_head() { local _PROOF_FRESH=1; _proof_approved_head "$@"; }
_proof_approved_head() {
  [ -f "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _proof_index "$1" || return 2
  _proof_index_find A$'\037'"$2" || return 1
  case "$_PROOF_HIT" in ''|*[!0-9a-f]*) return 1 ;; esac
  [ "${#_PROOF_HIT}" = 40 ] && printf '%s\n' "$_PROOF_HIT"
}

# proof_approval_lines <plan> -> `approved: <name> by <who> <at>` per standing approval, in fact order; 2 facts unreadable.
proof_approval_lines() {
  local facts
  proof_facts_at "${1:-}" || return 2
  _proof_facts_awk -F'|' "$(proof_fact_awk)"'
    ev() == "approval" && line_kv("key") != "" { print "approved: " line_kv("key") " by " line_kv("by") " " line_kv("at") }'
}

# proof_waiver_line <question> <head> <who> <at> <reason> -> a `waived:` line, for suites.
proof_waiver_line() {
  printf 'waived: question=%s head=%s by %s %s "%s"\n' "$1" "$2" "$3" "$4" "$5"
}

# Waiver and finding events, one writer each, appended by lib/log.sh `log_append` to the plan's run log:
#
#   waiver   question=<q> head=<sha> by=<who> said=<the reply>
#   finding  ref=<record>#<n> severity=<S> reach=<on|off> to=deferred title=<title>       the registration's deferral
#   finding  ref=<record>#<n> to=<defer|fix> by=<who> [session=] why= check= run= read= [shared=] of=<cause>
#            [severity= reach= title= stated=<the sentence>]                              a call
#   finding  ref=<record>#<n> to=<fixed|carried> row=<T> by=<who> [landing=<commit>]       a move to a row
#   finding  ref=<record>#<n> [to=<deferred|defer>] stated=<the sentence> by=<who>          no move
#
# why and stated hold `\` and `"` escaped. Exit 0 appended; 1 the write failed; 2 no record or appender, or a
# refused value.
_proof_event_load() {  # -> 0 once the reader and the appender are loaded in this shell; 2 when either cannot be
  _proof_reader_load && bionic_need log.sh log_append || return 2
}
proof_waiver_event() {  # <plan> <field>=<value>… -> one waiver event in the plan's run log
  local log
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  shift
  RUN_LOG="$log" log_append waiver "$@"
}
proof_finding_event() {  # <plan> <field>=<value>… -> one finding event in the plan's run log
  local log
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  shift
  RUN_LOG="$log" log_append finding "$@"
}

# proof_step_event: only the fields lib/reader.sh `reader_step_fields` names for the step; a caller whose plan moved
# names its run.log. 2 for an unknown step or field, or a missing log.
proof_step_event() {  # <plan|its run's log> <step> [<field>=<value>…] -> one step event in that run's log
  local log n="${2:-}" f
  case "$n" in [0-9]|[0-9][ab]) ;; *) return 2 ;; esac
  case "$1" in
    */run.log) [ -f "$1" ] && [ ! -L "$1" ] && _proof_event_load || return 2; log="$1" ;;
    *) _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2 ;;
  esac
  shift 2
  for f in "$@"; do
    case " $(reader_step_fields "$n") " in *" ${f%%=*} "*) ;; *) return 2 ;; esac
  done
  RUN_LOG="$log" log_append step "n=$n" "$@"
}

# proof_room_standing <plan> <key> -> 0 when <key> is size-room and the run holds a room, PROOF_ROOM_WORDS the refusal;
# 1 otherwise; 2 unread. A room the person set moves only by a raise, so no writer appends a second one.
proof_room_standing() {
  local _PROOF_FRESH=1
  PROOF_ROOM_WORDS=""
  [ "${2:-}" = size-room ] || return 1
  bionic_need plan-read.sh allowance_value || return 2
  allowance_value "$1" size-room >/dev/null
  case $? in 0) ;; 2) return 2 ;; *) return 1 ;; esac
  PROOF_ROOM_WORDS="REFUSED — the run already holds a size room of $ALLOWANCE_N, set by ${ALLOWANCE_BY:-the person}, and a room the person set moves only by a raise, on their word: session-poker.sh approve raise size-room --to <n> --adds <minutes>. Nothing was appended."
}
# proof_approval_event: fields `by= [head=] said=`, then `v=`; 2 for a key that is not one name, 3 for a second size room.
proof_approval_event() {  # <plan> <key> [<field>=<value>…] -> one approval event in the plan's run log
  local log k="${2:-}"
  _proof_approval_key_ok "$k" && _proof_event_load && bionic_need roots.sh plugin_version \
    && log="$(reader_log "$1" 2>/dev/null)" || return 2
  proof_room_standing "$1" "$k"; case $? in 0) return 3 ;; 2) return 2 ;; esac
  shift 2
  RUN_LOG="$log" log_append approval "key=$k" "$@" "v=$(plugin_version)"
}
# proof_standing_next <plan> -> an <n> never used: an act names one.
proof_standing_next() {
  local t; _proof_reader_load && t="$(reader_events "$1")" || return 2
  awk -F'|' "$_READER_AWK"'{ k = line_kv("key") } sub(/^(approve:)?standing[.]/, "", k) && k + 0 > m { m = k + 0 } END { print m + 1 }' <<< "$t"
}
# proof_standing <plan> <root> <n> <field>=<value>…
proof_standing() { person_name "$2" && proof_approval_event "$1" "standing.$3" "by=$PERSON_NAME" "${@:4}"; }
proof_approval_cancel() {
  local plan="${1:-}" k="${2:-}"
  _proof_approval_key_ok "$k" && bionic_need units.sh units_cancel || return 2
  shift 2
  units_cancel "$plan" approval "key=$k" "$@"
}
_proof_approval_key_ok() {
  case "${1:-}" in
    copy:????????????) case "${1#copy:}" in *[!0-9a-f]*) return 1 ;; esac ;;
    ''|*[!A-Za-z0-9._-]*) return 1 ;;
  esac
}

# One writer for each session fact; exits as proof_waiver_event's, and 2 for a value its type does not take.
proof_order_event() {  # <plan> <given|lifted> <the user's words> [<key=value>...] -> one order event in the plan's run log
  local log
  case "${2:-}" in given|lifted) ;; *) return 2 ;; esac
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  RUN_LOG="$log" log_append order "act=$2" "said=${3:-}" "${@:4}"
}
proof_handoff_event() {  # <plan> <the handoff file, project-root-relative> -> one handoff event in the plan's run log
  local log
  [ -n "${2:-}" ] || return 2
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  RUN_LOG="$log" log_append handoff "path=$2"
}
proof_bind_event() {  # <plan> <session id> <engage|bind|write> -> one bind event in the plan's run log
  local log
  case "${2:-}" in ''|unknown|*[!A-Za-z0-9_-]*) return 2 ;; esac
  case "${3:-}" in engage|bind|write) ;; *) return 2 ;; esac
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  RUN_LOG="$log" log_append bind "session=$2" "by=$3"
}

# One decision round, `entry=` one past the highest held:
#
#   decision  entry=Δ<k> d=D<n> verb=put by=<who> title=<title> [wait=<line>] rec=<k> <its parts>
#   decision  entry=Δ<k> d=D<n> verb=ruled said=<the reply> by=<who> [title=<title>]
proof_decision_event() {  # <plan> <field>=<value>… -> one decision round in the plan's run log
  local log k
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" && k="$(_proof_ask "$1" reader_q_ledger "$1")" || return 2
  k="$(printf '%s\n' "$k" | awk -F'|' "$_READER_AWK"'{ e = line_kv("entry"); sub(/^Δ/, "", e); if (e ~ /^[0-9]+$/ && e + 1 > n) n = e + 1 } END { print n + 0 }')"
  shift
  RUN_LOG="$log" log_append decision "entry=Δ$k" "$@"
}

# A dry judgment (session `planverb-<pid>` or `closeout-preflight-<pid>`) folds BIONIC_DRY_STEP's pending lines after
# the facts: the step's fields, then `published|…|kind=close|by=close-out` and `tree|row=…` lines; any other shape
# refuses the fold. Any other session is judged on its log alone.
_PROOF_DRY=""; _PROOF_DRY_SID="-"; _PROOF_DRY_BAD=""
_proof_dry_step() {  # -> _PROOF_DRY set to the pending lines, empty when the session judged names none; _PROOF_DRY_BAD saying why they are refused
  local first rest l n f row path kind by dry IFS=$' \t\n'
  local -a w
  [ "$_PROOF_DRY_SID" != "${BIONIC_SID:-}" ] || return 0
  _PROOF_DRY_SID="${BIONIC_SID:-}"; _PROOF_DRY=""; _PROOF_DRY_BAD=""
  case "$_PROOF_DRY_SID" in planverb-*|closeout-preflight-*) ;; *) return 0 ;; esac
  case "${_PROOF_DRY_SID##*-}" in ''|*[!0-9]*) return 0 ;; esac
  [ -n "${BIONIC_DRY_STEP:-}" ] || return 0
  first="${BIONIC_DRY_STEP%%$'\n'*}"; rest=""; [ "$first" = "$BIONIC_DRY_STEP" ] || rest="${BIONIC_DRY_STEP#*$'\n'}"
  IFS='|' read -r -a w <<< "$first"; n="${w[0]}"
  case "$n" in [0-9]|[0-9][ab]) ;; *) _PROOF_DRY_BAD="the pending step '$n' is no step"; return 0 ;; esac
  for f in "${w[@]:1}"; do
    case "$f" in *=*) ;; *) _PROOF_DRY_BAD="the pending step's '$f' is no field"; return 0 ;; esac
    case " $(reader_step_fields "$n") " in *" ${f%%=*} "*) ;; *) _PROOF_DRY_BAD="step $n carries no field ${f%%=*}"; return 0 ;; esac
  done
  dry="run/v1|ev=step|n=$first|at="
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    IFS='|' read -r -a w <<< "$l"; row=""; path="-"; kind=""; by=""
    for f in "${w[@]:1}"; do case "$f" in row=*) row="${f#row=}" ;; path=*) path="${f#path=}" ;; kind=*) kind="${f#kind=}" ;; by=*) by="${f#by=}" ;; esac; done
    case "${w[0]}" in
      published) [ -n "$row" ] && [ "$kind" = close ] && [ "$by" = close-out ] || { _PROOF_DRY_BAD="a pending landing is not one the close makes"; return 0; } ;;
      tree) [ -n "$row" ] && [ -z "$path" ] || { _PROOF_DRY_BAD="a pending tree is not one the close removes"; return 0; } ;;
      *) _PROOF_DRY_BAD="a pending ${w[0]:-line} is no fact the close writes"; return 0 ;;
    esac
    dry="$dry"$'\n'"run/v1|ev=$l|at="
  done <<< "$rest"
  _PROOF_DRY="$dry"
}
_proof_dry_refused() {  # -> 0, one line on stderr, when the pending lines of this judgment are refused
  _proof_dry_step
  [ -n "$_PROOF_DRY_BAD" ] || return 1
  printf '_proof_facts: the facts pending in %s are refused (%s); nothing is judged on them\n' "$_PROOF_DRY_SID" "$_PROOF_DRY_BAD" >&2
}

# A proof event, `at=` the appender's:
#
#   proof  kind=<regression|task|walk> head=<sha> evidence=<path>[,<path>…] [owed=<suites>] [run=<at> rc=<rc>]
#   proof  kind=review head=<sha> evidence=<record> question=<q> reader=<name> result=<r> scope=<s>
#   proof  kind=check head=<sha> evidence=<log> [result=fail]
#   proof  kind=inherited head=<the regression's head> evidence=<log> suite=<suite> base=<sha>
#   proof  kind=timed head=<sha> evidence=<log> rc=<rc> [owed=<red files>]   the follower's alone, of `tests/run.sh --timed`
#     red, also [missed=<limits>]; once measured again in pairs, of=<the first red's log> pairs=<n> why=<what they said>
proof_event() {  # <plan> <field>=<value>… -> one proof event in the plan's run log
  local log
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  shift
  RUN_LOG="$log" log_append proof "$@"
}

# proof_pending <field>=<value>… -> _PROOF_PENDING, the event proof_event would append, folded last into every read of
# the facts in this shell; none clears it; 2 for a refused field.
proof_pending() {
  local f l="run/v1|ev=proof"
  _PROOF_PENDING=""
  [ "$#" -gt 0 ] || return 0
  _proof_event_load || return 2
  for f in "$@"; do
    case "$f" in *'|'*|*$'\n'*|*$'\r'*|=*|[!a-z]*) return 2 ;; *=*) l="$l|$f" ;; *) return 2 ;; esac
  done
  _PROOF_PENDING="$l|at=$(_line_now)"
}

# _proof_release_path <path> -> 0 when <path> is in the release set; this case is its one list.
_proof_release_path() {
  case "$1" in
    CHANGELOG.md|payload/.claude-plugin/plugin.json|payload/integrity/rendered.sha256) return 0 ;;
    payload/commands/*/*|docs/adrs/*/*) return 1 ;;
    payload/commands/?*.md|docs/adrs/?*.md) return 0 ;;
  esac
  return 1
}

# proof_check_passes <plan> <tree> -> each head (a commit in <tree>) whose last check proof passes; 2 unreadable.
proof_check_passes() {
  local plan="${1:-}" tree="${2:-}" h r c pl
  [ -f "$plan" ] && [ -n "$tree" ] || return 0
  pl="$(proof_lines "$plan")" || return 2
  [ -n "$pl" ] || return 0
  printf '%s\n' "$pl" | awk "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "check" { print PROOF_HEAD "\t" (PROOF_RESULT == "fail" ? "fail" : "pass") }' \
    | while IFS='	' read -r h r; do
        c="$(git -C "$tree" rev-parse --verify -q "$h^{commit}" 2>/dev/null)" || continue
        printf '%s\t%s\n' "$c" "$r"
      done \
    | awk -F'\t' '{ if (!($1 in r)) k[++n] = $1; r[$1] = $2 } END { for (i = 1; i <= n; i++) if (r[k[i]] == "pass") print k[i] }'
}

# _proof_release_readers -> the suites that read the release set: none, so the release check alone proves a release commit.
_proof_release_readers() { :; }

# _proof_release_proved <plan> <tree> -> the commits of `proof_check_passes` where every release reader is green.
_proof_release_proved() {
  _proof_tree_key "${1:-}" "${2:-}" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive _proof_release_proved "$_PROOF_TREE_KEY" _proof_release_made "$@"
}
_proof_release_made() {
  local chk rec
  chk="$(proof_check_passes "${1:-}" "${2:-}")" || return 2
  [ -n "$chk" ] && rec="$(proof_debt_record "$1" "$2" 2>/dev/null)" && _proof_fields && line_held "$rec" || return 0
  printf '%s\n' "$chk"
}
_proof_read() {  # <record> [awk options] <program> -> it over the run's state; no record, no answers
  local r="${1:-}"
  if line_held "$r"; then _proof_reader_load || return 2; reader_kept_read "$r" state "${@:2}"
  else shift; awk -F'|' "${@:1:$#-1}" "$_LINE_FIELDS_AWK${!#}" < /dev/null; fi
}

# proof_reading <record> <question> [<checks file>] [<severity>] [<call ids>] -> `<result> <scope> <from>`, else exit 1
# and the refusal. A record is one reviewer's ranges, each a pass opened by `reviewed: <a>..<b>` and each starting where
# the one before it ended; the newest, last, is read: each key once, `structure` answering each check by `check:` and
# each call by `call:` (PROOF_CALLS), its result borne out; with <severity> 1 result and checks say flag with a cause, else pass.
proof_reading() {
  local rec="$1" q="$2" ck="${3:-}" sev="${4:-}" span got rv rq rr rs ids miss worst cmiss ans="PASS, FLAG, FAIL or n/a" res="pass, flag or fail"
  PROOF_CALLS=""; [ "$sev" != 1 ] || { ans="PASS, FLAG or n/a"; res="pass or flag"; }
  span="$(awk '/^reviewed:[ \t]/ { s = ""; n = 1 } n { s = s $0 "\n" } END { printf "%s", s }' "$rec" 2>/dev/null)"
  [ -n "$span" ] || { printf 'the review %s carries no reviewed: <a>..<b> line; write the range it read' "$rec"; return 1; }
  got="$(awk '/^reviewed:[ \t]/ { a = $2; sub(/\.\..*$/, "", a); if (b != "" && index(a, b) != 1 && index(b, a) != 1) { print a " " b; exit }
    b = $2; sub(/^.*\.\./, "", b) }' "$rec" 2>/dev/null)"
  [ -z "$got" ] \
    || { printf 'the review %s has a range that starts at %s, but the range before it ended at %s; a later range reads from where the last one ended' "$rec" "${got% *}" "${got#* }"; return 1; }
  got="$(printf '%s\n' "$span" | awk '
    /^(question|result|scope):/ { k = $0; sub(/:.*$/, ":", k); if (seen[k]++) { print k; exit } }
    /^(check|call):[ \t]/ { m = split($0, f, /[ \t]+/); if (m >= 2) { k = f[1] " " f[2]; if (seen[k]++) { print k; exit } } }')"
  [ -z "$got" ] \
    || { printf 'the review %s gives %s twice in its pass; a key is given once, so keep the line the reviewer meant' "$rec" "$got"; return 1; }
  got="$(printf '%s\n' "$span" | awk '
    function val(s) { sub(/^[a-z]+:[ \t]*/, "", s); sub(/[ \t]+$/, "", s); return s }
    NR == 1 { rv = $0; sub(/^reviewed:[ \t]+/, "", rv); sub(/[ \t].*$/, "", rv); sub(/\.\..*$/, "", rv) }
    /^question:/ && !hq { hq = 1; q = val($0) }
    /^result:/ && !hr { hr = 1; r = val($0) }
    /^scope:/ && !hs { hs = 1; s = val($0) }
    END { printf "%s\n%s\n%s\n%s\n", rv, q, r, s }')"
  { IFS= read -r rv; IFS= read -r rq; IFS= read -r rr; IFS= read -r rs; } <<PROOF_READING
$got
PROOF_READING
  [ -n "$rq" ] || { printf 'the review %s carries no question: <q> line; write question: %s' "$rec" "$q"; return 1; }
  proof_word_in "$rq" "$PROOF_QUESTIONS" \
    || { printf 'the review %s says question: '"'"'%s'"'"', which is not one of evidence, adversarial or structure; write the question it answers' "$rec" "$rq"; return 1; }
  [ "$rq" = "$q" ] \
    || { printf 'the review %s says question: %s, but the proof is for %s; register it under the question it answers' "$rec" "$rq" "$q"; return 1; }
  [ -n "$rr" ] || { printf 'the review %s carries no result: line; write result: %s' "$rec" "$res"; return 1; }
  proof_word_in "$rr" "$PROOF_RESULTS" \
    || { printf 'the review %s says result: '"'"'%s'"'"', which is not one of %s; write the result the reviewer gave' "$rec" "$rr" "$res"; return 1; }
  [ -n "$rs" ] || { printf 'the review %s carries no scope: line; write scope: piece or whole' "$rec"; return 1; }
  proof_word_in "$rs" "$PROOF_SCOPES" \
    || { printf 'the review %s says scope: '"'"'%s'"'"', which is not one of piece or whole; write the scope the reviewer read' "$rec" "$rs"; return 1; }
  if [ "$q" = structure ]; then
    [ -n "$ck" ] && [ -f "$ck" ] && [ -r "$ck" ] \
      || { printf '%s, so the check ids a structure review answers are unknown; reinstall the plugin' "$(bionic_unread "the structure checks file $ck")"; return 1; }
    ids="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print s }' "$ck" 2>/dev/null)"
    [ -n "$ids" ] \
      || { printf 'the structure checks file %s names no check id (a - **<id>** item); reinstall the plugin' "$ck"; return 1; }
    miss="$(printf '%s\n' "$span" | PROOF_IDS="$ids" PROOF_ANS="$PROOF_CHECK_ANSWERS" awk '
      BEGIN { n = split(ENVIRON["PROOF_ANS"], a, " "); for (i = 1; i <= n; i++) ok[a[i]] = 1
              w = split(ENVIRON["PROOF_IDS"], want, "\n") }
      /^check:[ \t]/ { m = split($0, f, /[ \t]+/); if (m >= 4 && (f[3] in ok)) done[f[2]] = 1 }
      END { for (i = 1; i <= w; i++) if (want[i] != "" && !(want[i] in done)) printf "%s%s", (c++ ? " " : ""), want[i] }')"
    got="$(printf '%s\n' "$span" | PROOF_IDS="${5:-}" awk '
      BEGIN { w = split(ENVIRON["PROOF_IDS"], want, " ") }
      /^call:[ \t]/ { m = split($0, f, /[ \t]+/); if (m >= 4 && f[3] ~ /^(PASS|FAIL|n\/a)$/) a[f[2]] = f[3] }
      END { for (i = 1; i <= w; i++) if (want[i] in a) o = o (o == "" ? "" : ",") want[i] ":" a[want[i]]; else u = u (u == "" ? "" : " ") want[i]
            print o "\t" u }')"
    PROOF_CALLS="${got%%$'\t'*}"; cmiss="${got#*$'\t'}"
    [ -z "$miss$cmiss" ] \
      || { printf 'the structure review %s leaves %s%s%s unanswered;%s%s%s' "$rec" "$miss" "${miss:+${cmiss:+ and }}" "${cmiss:+call $cmiss}" \
             "${miss:+ write one line check: <id> <answer> <reason> for each, the answer $ans}" "${miss:+${cmiss:+;}}" \
             "${cmiss:+ write one line call: <id> <answer> <reason> for each, the answer PASS, FAIL or n/a}"; return 1; }
    worst="$(printf '%s\n' "$span" | awk '
      /^check:[ \t]/ { m = split($0, f, /[ \t]+/); if (m < 3) next
                       if (f[3] == "FAIL" && fail == "") fail = f[2] " FAIL"
                       if (f[3] == "FLAG" && flag == "") flag = f[2] " FLAG" }
      END { if (fail != "") print fail; else if (flag != "") print flag }')"
    case "$sev:$rr:$worst" in
      1:*) ;;
      *:pass:?*|*:flag:*' FAIL')
        printf 'the structure review %s says result: %s beside check: %s; a pass stands beside no FLAG or FAIL check and a flag beside no FAIL, so write the result its checks give' "$rec" "$rr" "$worst"; return 1 ;;
    esac
  fi
  if [ "$sev" = 1 ]; then
    got="$(_proof_findings_span "$rec" "$span")" || { printf '%s' "$got"; return 1; }
    ans=pass; [ -z "$got" ] || ans=flag
    [ "$rr" = "$ans" ] || { printf 'the review %s says result: %s beside %s; a review that rates causes says flag with any and pass with none, and the call on each cause says what becomes of it: write result: %s' \
      "$rec" "$rr" "$([ "$ans" = flag ] && echo 'a cause' || echo 'no cause')" "$ans"; return 1; }
    [ "$q" != structure ] || case "$ans:$worst" in
      *' FAIL') printf 'the structure review %s gives check: %s; a check answers FLAG beside a cause and PASS beside none, so write %s' "$rec" "$worst" "${worst% *} $([ "$ans" = flag ] && echo FLAG || echo PASS)"; return 1 ;;
      flag:) printf 'the structure review %s rates a cause and gives no FLAG check; answer the check that found it: check: <id> FLAG <reason>' "$rec"; return 1 ;;
      pass:*' FLAG') printf 'the structure review %s gives check: %s beside no cause; rate the cause it found, or write %s PASS' "$rec" "$worst" "${worst% *}"; return 1 ;;
    esac
  fi
  printf '%s %s %s' "$rr" "$rs" "$rv"
}

proof_word_in() {
  local w IFS=$' \t\n'
  for w in $2; do [ "$1" = "$w" ] && return 0; done
  return 1
}

# A reader pushed the severity scale writes, flush-left in its one pass, each <n> a cause's number:
#
#     causes: <n>
#     cause: <n> <S1|S2|S3|S4> <on|off> <the cause>
#     finding: <n> <path>:<line>|- <what is seen there>     one per place
#     met-by: <n> <who meets it>, by-mistake: <n> yes|no, sentence: <n> <sentence>
#     shown: <n> <command>         a cause with a place in a file
#     restates: <n> <record>#<m>
#
# The older form, `findings: <n>` and rated `finding:` lines, is read from a log alone, each finding a cause with one place.

proof_pushed_severity() {
  case ",${1:-}," in *,severity,*) return 0 ;; *) return 1 ;; esac
}

# proof_findings <record> -> the findings of the record's one pass, tab-separated, in written order:
#
#     <n> <S> <reach> <path:line|-> <shown 1|0> <title> <sentence|> <link> <other places> <yes|no> <who meets it>
#
# the last four `-` when unsaid, the places space-joined. A `read` split on tabs skips an empty sentence: split on another
# byte. Exit 1 with the verb's refusal. proof_findings_each <record>...
# leads each line by `<record><TAB>`, a refusal by `!`; one start.
proof_findings() {
  local out
  [ -f "$1" ] && [ -r "$1" ] || { printf "$_PROOF_NOSPAN" "$1"; return 1; }
  out="$(PROOF_REC="$1" _proof_findings_awk 1 "$1")"
  case "$out" in '!'*) printf '%s' "${out#!}"; return 1 ;; esac
  [ -z "$out" ] || printf '%s\n' "$out"
}

proof_findings_each() {
  local f
  local -a r=()
  for f in "$@"; do
    if [ -f "$f" ] && [ -r "$f" ] && [ -s "$f" ]; then r+=("$f"); else printf "%s\t!$_PROOF_NOSPAN\n" "$f" "$f"; fi
  done
  [ "${#r[@]}" -eq 0 ] || _proof_findings_awk 2 "${r[@]}"
}
# proof_cause_of <proof_findings lines> <n> -> what a call on cause <n> is held to, `<S> <reach> <yes|no|-> <file>...`: its
# files sorted, with no line number, since a fault that moves inside its file is the same one; 1 when none is numbered <n>.
proof_cause_of() {
  local l
  while IFS= read -r l; do case "$l" in "$2"$'\t'*) _proof_cause_of_var "$l"; printf '%s\n' "$_PROOF_CAUSE_OF"; return 0 ;; esac; done <<< "$1"
  return 1
}
_proof_cause_of_var() {  # <one proof_findings line> -> _PROOF_CAUSE_OF; no program, as every call of a run is held to it
  local LC_ALL=C IFS=$'\037' s r w o y p f
  local -a ps fs=() n
  read -r _ s r w _ _ _ _ o y _ <<< "${1//$'\t'/$'\037'}"
  IFS=' '; read -r -a ps <<< "$w $o"
  for p in ${ps[@]+"${ps[@]}"}; do
    [ "$p" != - ] || continue
    p="${p%:*}"; n=()
    for f in ${fs[@]+"${fs[@]}"}; do
      [ "$f" != "$p" ] || p=""
      if [ -n "$p" ] && [[ "$p" < "$f" ]]; then n+=("$p"); p=""; fi
      n+=("$f")
    done
    [ -z "$p" ] || n+=("$p"); fs=("${n[@]}")
  done
  _PROOF_CAUSE_OF="$s $r $y${fs[*]:+ ${fs[*]}}"
}
# proof_registered <plan> <docs root> <record> -> 0 with _PROOF_GOT `proof_findings`' lines of the reading of <record> the
# log registers, and _PROOF_NEWER 1 when the record holds a later one, or that one no more; 1 with the refusal there,
# 2 unread, 3 none registered.
# Called in the current shell: a subshell loses both variables.
# What a registered review found is asked here: `proof_findings` alone reads the newest text, as the verbs that judge it do.
proof_registered() {
  local rc=0
  _PROOF_GOT=""; _PROOF_NEWER=""
  _proof_reviews_load "$1" || return 2
  _proof_heads "$2"
  case $'\n'"$_PROOF_AT" in *$'\n'"$2/$3"$'\t'*) ;; *) return 3 ;; esac
  _PROOF_GOT="$(PROOF_AT="$_PROOF_AT" PROOF_NEWER=1 proof_findings "$2/$3")" || rc=1
  case "$_PROOF_GOT" in *$'\034') _PROOF_NEWER=1; _PROOF_GOT="${_PROOF_GOT%$'\034'}"; _PROOF_GOT="${_PROOF_GOT%$'\n'}" ;; esac
  return "$rc"
}
# proof_unregistered <plan> <question>[,<question>…] -> a line per question whose newest reading the log lacks: `<question>
# <first|confirming|none> <record> <reader>`, tab-separated: confirming where the log holds a reading of it, none where
# neither the log nor a record does. The records asked are the one the log reads it from and those its open review
# rows name, <reader> the last such row's; a reading is written once its newest range holds its question and result. 2 unread.
proof_unregistered() {
  local plan="$1" d="${1%/plans/*}" rows="" q l k f e x c how by rec
  local -a at fs
  _proof_reviews_load "$plan" && _proof_units_load || return 2
  l="$(units_rows "$plan" 2>/dev/null)" || [ $? = 1 ] || return 2
  while IFS= read -r k; do case "$k" in *$'\treview\t'*" · questions: "*$'\tactive\t'*) rows="$rows$k"$'\n' ;; esac; done <<< "$l"
  for q in ${2//,/ }; do
    how=first; by=""; rec=""; at=()
    while IFS=$'\t' read -r k e _ _ _ _ x _; do
      [ "$k:$x" != "R:$q" ] || { how=confirming; at+=("$e"); }
    done <<< "$_PROOF_REVIEWS"
    while IFS= read -r l; do
      [ -n "$l" ] && case ",$(units_questions "$l")," in *",$q,"*) ;; *) false ;; esac || continue
      units_field_v by "$l" agent; units_field_v f "$l" Files
      IFS=$', `' read -r -a fs <<< "$f"
      for f in ${fs[@]+"${fs[@]}"}; do case "$f" in *record/*) at+=("record/${f##*record/}") ;; esac; done
    done <<< "$rows"
    x=" "
    for f in ${at[@]+"${at[@]}"}; do
      case "$x" in *" $f "*) continue ;; esac; x="$x$f "
      _proof_reading_written "$d/$f" "$q" || continue
      proof_registered "$plan" "$d" "$f"; c=$?
      [ "$c" != 2 ] || return 2
      [ "$c" != 3 ] && [ -z "$_PROOF_NEWER" ] || { rec="$f"; break; }
    done
    [ -n "$rec" ] || { [ "$how" = first ] && how=none; } || continue
    case "$by" in ''|—) by='<name>' ;; esac
    printf '%s\t%s\t%s\t%s\n' "$q" "$how" "${rec:--}" "$by"
  done
}
_proof_reading_written() {  # <record file> <question> -> 0 when its newest reading is of <question> and holds its result
  local l q="" r=""
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in "reviewed: "*) q=""; r="" ;; "question: $2"*) q=1 ;; "result: "?*) r=1 ;; esac
  done < "$1"
  [ -n "$q" ] && [ -n "$r" ]
}
_proof_findings_of() {
  local x nl=$'\n'
  _PROOF_GOT=""
  while IFS= read -r x; do case "$x" in "$2	"*) _PROOF_GOT="$_PROOF_GOT${x#"$2	"}$nl" ;; esac; done <<< "$1"
  _PROOF_GOT="${_PROOF_GOT%$nl}"
  case "$_PROOF_GOT" in '!'*) _PROOF_GOT="${_PROOF_GOT#!}"; return 1 ;; esac
}

_proof_findings_span() {
  local out
  out="$(PROOF_REC="$1" _proof_findings_awk 0 <<< "$2")"
  case "$out" in '!'*) printf '%s' "${out#!}"; return 1 ;; esac
  [ -z "$out" ] || printf '%s\n' "$out"
}

_PROOF_NOSPAN='the review %s carries no reviewed: <a>..<b> line; write the range it read'
_proof_findings_awk() {
  local m="$1"; shift
  PROOF_NOSPAN="$_PROOF_NOSPAN" PROOF_SEV="$PROOF_SEVERITIES" PROOF_REACH="$PROOF_REACHES" awk -v pass=$((m > 0)) -v each=$((m > 1)) -v ref=$((m > 2)) '
    BEGIN {
      rec = ENVIRON["PROOF_REC"]; nrv = !pass
      n = split(ENVIRON["PROOF_AT"], c, "\n"); for (i = 1; i < n; i++) { split(c[i], h, "\t"); at[h[1]] = h[2]; from[h[1]] = h[3] }
      n = split(ENVIRON["PROOF_SEV"], c, " "); for (i = 1; i <= n; i++) sev[c[i]] = 1
      n = split(ENVIRON["PROOF_REACH"], c, " "); for (i = 1; i <= n; i++) rch[c[i]] = 1
      RATE = "<S1, S2, S3 or S4> <on or off> "; PLACE = "<path:line or -> "
      tpl["finding"] = PLACE "<what is seen there>"; tpl["met-by"] = "<who meets it in practice, doing what, and how badly>"; tpl["by-mistake"] = "<yes or no>"
      tpl["sentence"] = "<what goes wrong for the person>"; tpl["shown"] = "<command>"; tpl["restates"] = "<record>#<n>"; tpl["refutes"] = "<criterion>"
      nk = split("finding met-by by-mistake sentence shown", need, " "); w = "finding"
    }
    pass && FNR == 1 { if (NR > 1) fin(); rec = FILENAME; nrv = hit = past = 0 }
    pass && /^reviewed:[ \t]/ { a = b = tolower($2); sub(/\.\..*$/, "", a); sub(/^.*\.\./, "", b)
      b = b != "" && index(at[FILENAME], b) == 1 && (from[FILENAME] == "" || index(from[FILENAME], a) == 1)
      if (hit && !b) past = 1; else { hit = b; if (nrv++) clr() } }
    past { next }
    !nrv { next }
    function bad(m) { if (err == "") err = "the review " rec " " m }
    function rest(s, k,   i) { for (i = 0; i < k; i++) sub(/^[^ \t]+[ \t]*/, "", s); sub(/[ \t]+$/, "", s); gsub(/\t/, " ", s); return s }
    /^(finding|cause)s:/ {
      k = $1; sub(/s:.*/, "", k); if (k == "cause") w = k
      if (hf[k]++) { bad("gives " k "s: twice in its pass; a key is given once"); next }
      want = rest($0, 1)
      if (want !~ /^[0-9]+$/) bad("says " k "s: '"'"'" want "'"'"', which is no count; write " k "s: <n>, the number of " k ": lines")
      next
    }
    /^(finding|cause):/ { if (/^cause:[ \t]+[0-9]/) w = "cause"; L[++nl] = $0; next }
    function rated(l,   m, f, id, t) {
      m = split(l, f, /[ \t]+/); id = f[2]; t = w ": " (id ~ /^[1-9][0-9]*$/ ? id : "<n>") " " RATE (w == "cause" ? "<the cause>" : PLACE "<title>")
      if (id !~ /^[1-9][0-9]*$/) return bad("has a " w ": line with no number (" l "); write " t)
      if (id in S) return bad("gives " w " " id " twice; number each " w " once, in one line " t)
      if (!(f[3] in sev)) return bad("rates " w " " id " '"'"'" f[3] "'"'"', which is not one of S1, S2, S3 or S4; rate it by the severity scale")
      if (!(f[4] in rch)) return bad("gives " w " " id " the reach '"'"'" f[4] "'"'"', which is not on or off; say whether a user who follows what the run ships meets it")
      if (w == "finding" && !sited(id, f[5])) return
      if ((T[id] = rest(l, w == "cause" ? 4 : 5)) == "") return bad("gives " w " " id " no title; write " t)
      S[id] = f[3]; R[id] = f[4]; ord[++cnt] = id
    }
    function placed(l,   m, f, id) {
      m = split(l, f, /[ \t]+/); id = f[2]
      if (!(id in S)) return bad("gives finding " id " no cause: line; write cause: " id " " RATE "<the cause>")
      if (f[3] in sev) return bad("rates finding " id " on the line of a place; the rating stands on the cause line: write cause: " id " " RATE "<the cause> and finding: " id " " tpl["finding"])
      if (sited(id, f[3]) && rest(l, 3) == "") bad("says nothing of a place of cause " id " (" l "); write finding: " id " " tpl["finding"])
    }
    function sited(id, p) {
      if (p != "-" && p !~ /^[^ \t]+:[0-9]+$/) { bad("names '"'"'" p "'"'"' where finding " id " takes a <path>:<line> or -; write the file and line at the reviewed head, or -"); return 0 }
      if (p != "-") infile[id]
      if (("finding", id) in V) more[id] = more[id] (more[id] == "" ? "" : " ") p; else V["finding", id] = p
      return 1
    }
    /^(shown|sentence|restates|refutes|met-by|by-mistake):/ {
      m = split($0, f, /[ \t]+/); k = f[1]; sub(/:$/, "", k); t = rest($0, 2)
      if (t == "") { bad("has a " k ": line with nothing after its number (" $0 "); write " k ": " (f[2] == "" ? "<n>" : f[2]) " " tpl[k]); next }
      if (k == "by-mistake" && t !~ /^(yes|no)$/) { bad("answers " $0 "; write by-mistake: " f[2] " " tpl[k]); next }
      if (k ~ /^(sentence|met-by|by-mistake)$/ && (k, f[2]) in V) { bad("gives " w " " f[2] " two " k ": lines; write one"); next }
      V[k, f[2]] = k == "restates" ? f[3] : k == "refutes" ? V[k, f[2]] " " t : t
      if (k == "refutes") rf[f[2]]
      named[f[2]] = k; next
    }
    /^priority:/ { if (!pass) bad("writes a priority (" $0 "); a call says what becomes of a cause, so remove the line"); next }
    END { if (NR || !each) fin(); if ((past || nrv && !hit) && ENVIRON["PROOF_NEWER"] != "") print "\034" }
    function fin(   i, j, k, id, f, old) {
      if (!nrv) err = sprintf(ENVIRON["PROOF_NOSPAN"], rec)
      # Registration reads a span, not a file (`pass` 0), and takes the cause form alone; the older form is only read.
      if (err == "" && (!hf[w] || !pass && w == "finding")) {
        old = hf["finding"]
        for (i = 1; i <= nl; i++) if (L[i] ~ /^finding:/ && split(L[i], f, /[ \t]+/) > 2 && (f[3] in sev)) old = 1
        k = !pass && old ? "is in the older form, which registers no more" : "carries no causes: <n> line, and its reviewer was pushed the severity scale"
        k = k "; write causes: <n> (causes: 0 when it found none), then for each cause cause: <n> " RATE "<the cause>"
        for (i = 1; i <= nk; i++) k = k ", " need[i] ": <n> " tpl[need[i]]
        bad(k ", with one finding: line per place and shown: when a place is in a file") }
      if (w == "cause" && hf["finding"]) bad("counts findings: beside its causes; keep causes: <n> alone")
      for (i = 1; i <= nl; i++) if (L[i] ~ "^" w) rated(L[i])
      if (w == "cause") for (i = 1; i <= nl; i++) if (L[i] ~ /^f/) placed(L[i])
      if (err == "" && cnt != want + 0) bad("says " w "s: " want " but holds " cnt " " w ": lines; write one " w ": line per " w ", and the count they make")
      for (k in named) if (err == "" && !(k in S)) bad("has a " named[k] ": line for " w " " k ", which it does not hold; name a " w " it numbers")
      for (i = 1; i <= cnt && err == ""; i++) {
        id = ord[i]
        for (j = 1; j <= nk && w == "cause"; j++) if (!((need[j], id) in V) && (need[j] != "shown" || id in infile)) bad("gives cause " id " no " need[j] ": line; write " need[j] ": " id " " tpl[need[j]])
      }
      if (err != "") print (each ? rec "\t" : "") "!" err
      else if (ref) { for (id in rf) { k = split(V["refutes", id], c, /[ ,\t]+/); for (i = 1; i <= k; i++) if (c[i] != "") print rec "\t" id "\t" c[i] } }
      else for (i = 1; i <= cnt; i++) { id = ord[i]; printf "%s%s\t%s\t%s\t%s\t%d\t%s\t%s\t%s\t%s\t%s\t%s\n", (each ? rec "\t" : ""), id, S[id], R[id], V["finding", id], (("shown", id) in V), T[id], V["sentence", id], said("restates", id), (id in more) ? more[id] : "-", said("by-mistake", id), said("met-by", id) }
      clr()
    }
    function said(k, id) { return (k, id) in V ? V[k, id] : "-" }
    function clr() {
      split("", S); split("", R); split("", V); split("", T); split("", L); split("", ord); split("", hf); split("", more); split("", infile); split("", named); split("", rf)
      nl = cnt = 0; want = err = ""; w = "finding"
    }' "$@"
}

# cause_state <record>#<n> <its proof_findings line> [<proof_fixed>] -> _PROOF_STATE: `fixed` by a landed fix, else `asked`
# while a decision that calls it is open, named in _PROOF_ASKED, else its newest whole call, `fix` or `defer`, else `unweighed`. The orchestrator's holds while `proof_cause_of` is what it was held to; the
# person's stands, as does one held to nothing.
cause_state() {
  local c=$'\n'"$_PROOF_CALLS" of
  _PROOF_STATE=unweighed
  case $'\n'"${3:-}" in *$'\n'"$1"$'\t'*) _PROOF_STATE=fixed; return 0 ;; esac
  case "$c" in *$'\n'"$1"$'\t'*) c="${c#*$'\n'"$1"$'\t'}"; c="${c%%$'\n'*}" ;; *) return 0 ;; esac
  of="${c#*$'\t'}"; of="${of%$'\t'*}"; c="${c%%$'\t'*}"
  case "$c" in '') return 0 ;; D*) _PROOF_STATE=asked; _PROOF_ASKED="$c"; return 0 ;; esac
  [ -z "$of" ] || { _proof_cause_of_var "$2"; [ "$of" = "$_PROOF_CAUSE_OF" ] || return 0; }
  [ "$c" = defer ] || c=fix
  _PROOF_STATE="$c"
}
# _proof_calls_load <plan> [<tree>] -> _PROOF_CALLS, `<record>#<n><TAB><newest whole call><TAB><held to><TAB><1 when stated>` per
# finding, an older log's deferral a call; the decision that asks it, `<record>#<n><TAB><D<n>>`, comes first; 2 unread.
_PROOF_CALLS=""; _PROOF_CALLS_IN=""
# Each line is read in one walk, in the shell, so a load starts no program in a hook. An empty `mto=` is a call; only
# an absent one leaves a deferral to say it.
_proof_calls_load() {
  _proof_findings_load "$1" "${2:-}" && _proof_fields || return 2
  [ "$_PROOF_CALLS_IN" != "$_PROOF_FINDINGS" ] || return 0
  local l of _pc_ref _pc_d _pc_mto _pc_deferred _pc_mby _pc_mof _pc_said
  _PROOF_CALLS=""
  while IFS= read -r l; do
    unset _pc_ref _pc_d _pc_mto _pc_deferred _pc_mby _pc_mof _pc_said
    line_fields_v _pc_ "$l" ref d mto deferred mby mof said
    [ -n "${_pc_ref+x}" ] || continue
    case "$l" in asked\|*) _PROOF_CALLS="$_pc_ref"$'\t'"${_pc_d-}"$'\t\t\n'"$_PROOF_CALLS"; continue ;; esac
    of=""; [ "${_pc_mby-}" != orchestrator ] || of="${_pc_mof-}"
    _PROOF_CALLS="$_PROOF_CALLS$_pc_ref"$'\t'"${_pc_mto-${_pc_deferred+defer}}"$'\t'"$of"$'\t'"${_pc_said:+1}"$'\n'
  done <<< "$_PROOF_FINDINGS"
  _PROOF_CALLS_IN="$_PROOF_FINDINGS"
}

# proof_finding_stated <plan> <record>#<n> -> the finding's newest changelog sentence; 1 never deferred, 2 unread.
proof_finding_stated() {
  local l d
  _proof_finding_item "$1" "$2" || return 2
  line_field_v l "$_PROOF_ITEM" said; line_field_v d "$_PROOF_ITEM" deferred
  [ -z "$l" ] || printf '%s\n' "$l" | LC_ALL=C sed -e 's/\\\(.\)/\1/g'
  [ -n "$d" ]
}
# proof_refutes <plan> [<finding>] [<tree>] -> `<finding> <criterion>` per criterion a standing finding's `refutes:` lines name, with <finding> its criteria; 2 unread
proof_refutes() {
  local st d f
  d="${3:-}"; [ -n "$d" ] || d="$(git -C "${1%/*}" rev-parse --show-toplevel 2>/dev/null)"
  _proof_reviews_load "$1" && st="$(proof_findings_standing "$1" "$d")" || return 2
  [ -n "$st" ] || return 0
  d="$(docs_root "$d")/"
  f="$(awk -v d="$d" '{ sub(/#[0-9]+$/, "", $1) } $1 != "" && !s[$1]++ { print d $1 }' <<< "$st")"
  [ -z "$f" ] || { _proof_heads "${d%/}"; PROOF_AT="$_PROOF_AT" _proof_findings_awk 3 $f; } | ST="$st" awk -F'\t' -v d="$d" 'BEGIN { n = split(ENVIRON["ST"], L, "\n"); for (i = 1; i <= n; i++) { split(L[i], w, " "); s[w[1]] } }
      NF == 3 && (r = substr($1, length(d) + 1) "#" $2) in s { print (k == "" ? r " " $3 : r == k ? $3 : "") }' k="${2:-}" | awk NF
}
# refuted_ref <plan> <criterion> -> what the person rules to end its refutation, `<record>#<n>`, its cause, or `<record>#<criterion>`; 1 none, 2 unread
refuted_ref() {
  local l r
  l="$(_proof_ask "$1" reader_refuted "$1")" || return
  l="$(awk -F'\t' -v c="$2" '$1 == c { print $2; exit }' <<< "$l")"; [ -n "$l" ] || return 1
  r="$(proof_refutes "$1" 2>/dev/null)" || return 2
  C="$2" awk -v r="$l#" 'BEGIN { c = ENVIRON["C"] } index($0, r) == 1 && substr($0, length($1) + 2) == c { c = substr($1, length(r) + 1); exit } END { print r c }' <<< "$r"
}
# proof_finding_sentence <plan> <record>#<n> [<state>] -> `<where><TAB><sentence>`: the finding's newest stated
# sentence and where it is shown, by its state (read when not given):
#   carried  at defer: the approval, the release entry's Known limits and the pull request; with none, one is owed
#   offered  unweighed, asked or the orchestrator's to fix: a call to ship carries it
#   never    otherwise: no page draws it
# 2 unread.
proof_finding_sentence() {
  local p="${3:-}" st w=never id="$2" l="" n=0
  if [ -z "$p" ]; then
    st="$(proof_findings_standing "$1")" && _proof_restated_load "$1" || return 2
    # An id a later pass restates stands as the restating id.
    while [ -n "$id" ] && [ "$n" -lt 32 ]; do
      l="$(printf '%s\n' "$st" | awk -v id="$id" '$1 == id { print; exit }')"; [ -z "$l" ] || break
      id="$(printf '%s\n' "$_PROOF_RESTATED" | awk -F'\t' -v e="$id" '$2 == e { print $1; exit }')"; n=$((n + 1))
    done
    read -r _ _ _ p _ <<< "$l"
  fi
  st="$(proof_finding_stated "$1" "$2")"; [ "$?" -ne 2 ] || return 2
  case "$p" in
    defer) w=carried ;;
    unweighed|asked|fix) { [ "$p" = fix ] && _proof_fix_ruled "$1" "$2"; } || w=offered ;;
  esac
  printf '%s\t%s\n' "$w" "$st"
}
_proof_fix_ruled() {  # <plan> <record>#<n> -> 0 when its newest call is the person's, to fix it
  local m b
  _proof_finding_item "$1" "$2" && line_field_v m "$_PROOF_ITEM" mto && line_field_v b "$_PROOF_ITEM" mby
  [ "${m:-}" = fix ] && [ "${b:-}" != orchestrator ]
}
# _proof_finding_item <plan> <record>#<n> -> 0, _PROOF_ITEM its finding item's fields or empty; 2 unread
_proof_finding_item() {
  local l
  _proof_findings_load "$1" || return 2
  l=$'\n'"$_PROOF_FINDINGS"; _PROOF_ITEM=""
  case "$l" in *$'\n'"finding|ref=$2|"*) l="${l#*$'\n'"finding|ref=$2|"}"; _PROOF_ITEM="|${l%%$'\n'*}" ;; esac
}

# finding_read <plan> <repo> <record>#<n> -> 0 with the finding in FR_S, FR_R (the reader's rating), FR_P (its
# `cause_state`), FR_W (its <path>:<line> or -), FR_T (its title), FR_SAY (its sentence), FR_M (its by-mistake answer or -)
# and _PROOF_CAUSE_OF, from the record's registered reading; 1 with FR_WHY, what is missing and the call that supplies
# it, 2 unread.
finding_read() {
  local plan="$1" id="$3" rec="${3%#*}" n="${3##*#}" k l held="" add s="${3//[[:cntrl:]|]/ }"
  FR_S=""; FR_R=""; FR_P=""; FR_W=""; FR_T=""; FR_WHY=""; s="${s%#*}"
  case "$n" in *[!0-9]*)
    k="$(refuted_ref "$plan" "$n")"; case "$?:$k" in "0:$id") FR_SAY=""; return 0 ;; 2:*) FR_WHY="$(bionic_unread "the run's facts")"; return 2 ;; esac
    FR_WHY="${k:+$n is ruled by its cause, $k: }$s refutes no $n that stands with no cause to name"; return 1 ;;
  esac
  _proof_roots_load; add="proof-add review $s --question <question> --reader <name>"
  proof_registered "$plan" "$(docs_root "$2")" "$rec"
  case $? in
    1) FR_WHY="${_PROOF_GOT//[[:cntrl:]|]/ }"; return 1 ;;
    2) FR_WHY="$(bionic_unread "the run's facts"), so whether $s is a registered review is not known; run it again"; return 2 ;;
    3) FR_WHY="$s is no review the run registered (no review proof names it as its evidence); register it first: $add"; return 1 ;;
  esac
  while IFS= read -r l; do
    IFS=$'\037' read -r k FR_S FR_R FR_W _ FR_T FR_SAY _ _ FR_M _ <<< "${l//$'\t'/$'\037'}"
    [ "$k" != "$n" ] || break
    FR_S=""
    held="$held${held:+, }$k"
  done <<< "$_PROOF_GOT"
  if [ -z "$FR_S" ]; then
    FR_WHY="the review $s holds no finding $n (it holds ${held:-none})"
    [ -z "$_PROOF_NEWER" ] || FR_WHY="$FR_WHY; its newest reading is not registered, and a finding of it is taken once it is: $add"
    return 1
  fi
  _proof_calls_load "$plan" "$2" || { FR_WHY="$(bionic_unread "the run's facts"), so the calls on $s#$n are not known"; return 2; }
  cause_state "$id" "$l"; FR_P="$_PROOF_STATE"; _proof_cause_of_var "$l"
  return 0
}
# finding_says <plan> <root> <record>#<n> <fix|defer> -> finding_read's, and FINDING_SAYS: the cause, its rating, that call.
finding_says() {
  local w="it is fixed first"
  finding_read "$1" "$2" "$3" || return
  case "$4" in defer) w="it ships as a known limit" ;; fix) ;; *) return 1 ;; esac
  [ "${FR_SAY:--}" != - ] || FR_SAY="$FR_T"
  [ -n "$FR_S" ] || { FINDING_SAYS="$3, a criterion that review refuted: it ships not met"; [ "$4" = defer ]; return; }
  FINDING_SAYS="$3, rated $FR_S, \"$FR_SAY\": $w"
}
deferral_escape() {  # <folded sentence> -> as the log holds it: \ for a backslash, \" for a quote
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}
finding_text() { [ -z "$1" ] || deferral_escape "$(log_text "$(text_fold "$1")")"; }  # <words typed> -> as the log holds them
finding_question() {  # <variable> <plan> <record> -> it, the question <record> read, a replaced reading's too; 1 none, 2 unread
  local r a b
  printf -v "$1" ''; _proof_reviews_load "$2" || return 2
  while IFS=$'\t' read -r _ r _ a _ _ b _; do [ "$r" != "$3" ] || printf -v "$1" %s "${b:-$a}"; done <<< "$_PROOF_REVIEWS"
  [ -n "${!1}" ]
}
fix_cost_said() {  # <check> <run> <read> <shared>, as a call holds them -> FM_LEAST, the least that fix costs, or empty
  local k n v w sum="" out=""
  for k in "check:$1" "run:$2" "read:$3"; do
    v="${k#*:}"; k="${k%%:*}"
    case "$k" in check) n='merge check' ;; run) n='whole run' ;; *) n=read ;; esac
    case "$v" in '') continue ;; none) v='not taken yet' ;; *[!0-9]*) v='not read' ;; *) sum=$(( ${sum:-0} + v )); v="$v s" ;; esac
    w=" $4"; case "$w" in *" $k:"*) w="${w##* "$k:"}"; v="$v, owed already by ${w%% *}" ;; esac
    out="$out, $n $v"
  done
  FM_LEAST="${out:+${sum:-not taken yet}${sum:+ s} (${out#, })}"
}
finding_cost() {  # <plan> <record>#<n> -> FM_COST, the call's cost fields, and FM_LEAST, the words; 2 unread
  local q k v s c shared="" part=()
  FM_COST=()
  finding_question q "$1" "${2%#*}" && bionic_need units.sh fix_cost_now && c="$(fix_cost_now "$1" "$q" "$2")" || return 2
  while IFS=$'\t' read -r k v s; do
    case "$v" in 'not taken yet') v=none ;; 'not read') v=unread ;; esac
    part+=("$v"); FM_COST+=("$k=$v"); shared="$shared${s:+${shared:+ }$k:$s}"
  done <<< "$c"
  fix_cost_said "${part[@]}" "$shared"
  [ -z "$shared" ] || FM_COST+=("shared=$shared")
}
# finding_call <plan> <root> <record>#<n> <fix|defer> <who> <why> <sentence> [<field>=<value>...], after finding_read -> the
# call's one event, its words as finding_text gives them; 1 not written, 2 unread.
finding_call() {
  local p="$1" id="$3" to="$4" who="$5" why="$6" s="$7" q="'"; shift 7
  finding_cost "$p" "$id" || return 2
  set -- "ref=$id" "to=$to" "by=$who" "$@" "why=$why" "${FM_COST[@]}" "of=$_PROOF_CAUSE_OF"
  if [ "$to" = defer ]; then
    # The reviewer's sentence stands for a cause that has none stated.
    [ -n "$s$(proof_finding_stated "$p" "$id")" ] || s="$(finding_text "$FR_SAY")"
    set -- "$@" "severity=$FR_S" "reach=$FR_R" "title=${FR_T//\"/$q}" ${s:+"stated=$s"}
  fi
  proof_finding_event "$p" "$@" || return 1
}
# finding_ruled <plan> <root> <record>#<n> <fix|defer> <the person> <why> <sentence> [<field>=<value>...] -> the call their
# yes let run: its event, a waiver of each criterion the cause they ship says is not met, and the asks it answers.
finding_ruled() {
  local p="$1" id="$3" to="$4" why q="" a h OWED_ROOT="$2" OWED_PLAN="$1"
  bionic_need owed.sh owed_settle && why="$(finding_text "$6")" && a="$(proof_refutes "$p" "$id" "$2")" \
    && finding_read "$p" "$2" "$id" && [ "$FR_P" != asked ] || return 1
  if [ -z "$FR_S" ]; then a="${id##*#}"; else finding_call "$p" "$2" "$id" "$to" "$5" "$why" "$(finding_text "$7")" "${@:8}" || return 1; fi
  { owed_close "$(carry_owed_key "$id")" "finding-move $to"
    if [ "$to" = defer ]; then
      h="$(proof_branch_head "$p" "$2" 2>/dev/null)" || h=""
      while IFS= read -r a; do [ -n "$a" ] || continue
        proof_waiver_event "$p" "ac=$a" ${h:+"head=$h"} "by=$5" "why=$why" "via=$id"
        owed_close "waive:$a" waive </dev/null; owed_close "row:$a" waive </dev/null
      done <<< "$a"
      # The finding is carried, so its item stays open until the release approval's reply closes it.
      owed_answer "$(finding_owed_key "$id")" carry "release approval"
    fi
    ! finding_question q "$p" "${id%#*}" || finding_asks_close "$p" "$2" "$q" "the calls on its causes"
    owed_settle "$p" "$2"; } </dev/null >/dev/null 2>&1
  return 0
}
finding_asks_close() {  # <plan> <root> <question> <closer> -> its waive ask closed once the judge reads the question covered at the head
  local js wh
  wh="$(proof_branch_head "$1" "$2" 2>/dev/null)" || return 0
  js="$(facts_state "$1" "$wh" 2>/dev/null)"
  [ -z "$js" ] || ! facts_question_covered "$js" "$3" || ! bionic_need owed.sh owed_close || OWED_ROOT="$2" OWED_PLAN="$1" owed_close "waive:$3" "$4" >/dev/null 2>&1
  return 0
}

# _proof_moved_to <plan> <record>#<n> -> `defer`, `fix` or `fixed`, the finding's last whole move; 2 fold failed.
_proof_moved_to() {
  local m
  _proof_finding_item "$1" "$2" || return 2
  line_field_v m "$_PROOF_ITEM" mto; [ -z "$m" ] || printf '%s\n' "$m"
}

# proof_move_line <plan> <record>#<n> -> that move's event, verbatim.
proof_move_line() {
  local at to ev
  _proof_finding_item "$1" "$2" || return 2
  line_field_v at "$_PROOF_ITEM" mat; line_field_v to "$_PROOF_ITEM" mto
  [ -n "$to" ] || return 0
  _proof_reader_load && ev="$(reader_q_log "$1" --ev finding)" || return 2
  printf '%s\n' "$ev" | awk -F'|' -v id="$2" -v at="$at" -v to="$to" "$_LINE_FIELDS_AWK"'
    line_kv("ref") == id && line_kv("at") == at && line_kv("to") == to { l = $0 }
    END { if (l != "") print l }'
}

# _proof_moved_fixed <plan> [<tree>] -> `<row><TAB><record>#<n>` per review finding whose newest whole move is to fixed,
# then `read` if read since.
_proof_moved_fixed() {
  local k a b c d p=""
  _proof_reviews_load "$1" || return 2
  while IFS='	' read -r k a b c d; do
    case "$k$b" in Mfixed) printf '%s\t%s%s\n' "$c" "$a" "${d:+	$d}" ;; P*) p="$p$a"$'\n' ;; esac
  done <<< "$_PROOF_REVIEWS"
  [ -n "$p" ] || return 0
  _proof_findings_load "$1" "${2:-}" || return 2
  printf '%s\034\n%s\n' "$p" "$_PROOF_FINDINGS" | awk "$(proof_bind_awk)"'
    $0 == "\034" { items = 1; next }
    !items { if ($0 != "") rp[$0] = 1; next }
    (b = proof_bound($0)) != "" && (r = proof_move_row($0)) != "" && (substr(b, 1, index(b, "#") - 1) in rp) { print r "\t" b }'
}

# proof_findings_standing <plan> [<tree>] -> `<record>#<n> <S> <reach> <unweighed|asked|fix|defer|fixed> "<title>"` per finding of
# each question and scope's newest pass, then of one it replaced, unrestated and unsettled; 2 unread.
proof_findings_standing() {
  local tree="${2:-}" h="${1%/*}"
  [ -f "${1:-}" ] || return 0
  [ "$h" != "$1" ] || h=.
  [ -n "$tree" ] || tree="$(git -C "$h" rev-parse --show-toplevel 2>/dev/null)"
  _proof_tree_key "$1" "$tree" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_findings_standing "$_PROOF_TREE_KEY" _proof_findings_standing_made "$1" "$tree"
}
_proof_findings_standing_made() {
  local plan="$1" tree="$2" k a b went docs fixed rec h got ga l n s r t c e f x ids own past="" waived="" out="" nl=$'\n' tab=$'\t' sq="'" IFS=$' \t\n'
  _proof_reader_load && _proof_roots_load && _proof_fields || return 2
  _proof_calls_load "$plan" "$tree" && _proof_reviews_load "$plan" || return 2
  fixed="$(proof_fixed "$plan" "$tree")" || return 2
  docs="$(docs_root "$tree" 2>/dev/null)"
  case "$_PROOF_REVIEWS" in *"${nl}P$tab"*) waived="$(proof_waived "$plan")" || return 2 ;; esac
  _proof_heads "$docs"; ga="$(PROOF_AT="$_PROOF_AT" proof_findings_each ${_PROOF_RECS[@]+"${_PROOF_RECS[@]}"})"
  while IFS='	' read -r k rec a b _ n _; do
    [ "$n" = 1 ] || continue
    h="$b"; [ "$k" = R ] || h="$a"
    if ! _proof_findings_of "$ga" "$docs/$rec"; then
      printf 'proof_findings_standing: %s: %s\n' "$(bionic_unread "the review $rec")" "$_PROOF_GOT" >&2
      continue
    fi
    got="$_PROOF_GOT"
    [ -z "$_PROOF_RESTATED" ] || { _proof_fixed_var "$fixed" "" "$h" "$tree" past; past="$_PROOF_FIXED_IDS"; }
    _proof_fixed_var "$fixed" "$rec" "$h" "$tree"; own="$_PROOF_FIXED_IDS"
    while IFS= read -r l; do
      IFS=$'\037' read -r n s r _ _ t _ <<< "${l//$tab/$'\037'}"
      [ -n "$n" ] || continue
      f=""; e="$rec#$n"; ids="$own"; went="$nl"
      # Two scopes can link their findings in a ring.
      while [ -n "$e" ]; do
        case "$went" in *"$nl$e$nl"*) break ;; esac; went="$went$e$nl"
        case "$ids" in *"$nl$e$nl"*) f=1; break ;; esac
        ids="$past"; x="$nl$_PROOF_RESTATED"; case "$x" in *"$nl$e$tab"*) x="${x#*"$nl$e$tab"}"; e="${x%%"$nl"*}" ;; *) e="" ;; esac
      done
      if [ "$k" = P ]; then
        case "$_PROOF_RESTATED" in *"$tab$rec#$n$nl"*) continue ;; esac
        [ -z "$f" ] || continue
        c="$nl$_PROOF_CALLS"; case "$c" in *"$nl$rec#$n$tab"*) c="${c#*"$nl$rec#$n$tab"}"; case "${c%%"$nl"*}" in fixed"$tab"*|defer"$tab"*"$tab"1) continue ;; esac ;; esac
        case "$waived" in *"$tab$rec$tab"*) continue ;; esac
      fi
      cause_state "$rec#$n" "$l" "${f:+$rec#$n$tab}"
      out="$out$rec#$n $s $r $_PROOF_STATE \"${t//\"/$sq}\"$nl"
    done <<PROOF_STANDING_FINDINGS
$got
PROOF_STANDING_FINDINGS
  done <<< "$_PROOF_REVIEWS"
  printf '%s' "$out"
}
# proof_waived <plan> -> `<question><TAB><record><TAB><waived at>` per review record whose question was waived after it with no failing
# reading since; 2 unread.
proof_waived() {
  local r
  [ -f "${1:-}" ] || return 0
  _proof_index "$1" || return 2
  _proof_index_find W || return 0
  r="$(proof_readings_derived "$1")" || return 2
  printf '%s\n' "$r" | awk -F'|' "$(proof_fact_awk)"'
    proof_fact() { of[PROOF_EVIDENCE] = PROOF_QUESTION; at[PROOF_EVIDENCE] = NR; if (PROOF_RESULT ~ /^(fail|unweighed)$/) delete w[PROOF_QUESTION]; next }
    (q = proof_waiver()) != "" { w[q] = NR; t[q] = line_kv("at") }
    END { for (e in at) if (w[of[e]] > at[e]) print of[e] "\t" e "\t" t[of[e]] }'
}

# proof_findings_waived <plan> [<tree>] -> `<record>#<n><TAB><criteria><TAB>-<TAB>waived` per
# finding whose refuted criteria are all waived, none called to fix since the last was; 2 unread.
proof_findings_waived() {
  local _pw_at
  _proof_index "$1" || return 2
  _proof_index_find V || return 0
  _pw_at="$_PROOF_HIT"
  _proof_tree_key "$1" "${2:-}" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_findings_waived "$_PROOF_TREE_KEY" _proof_findings_waived_made "$@"
}
_proof_findings_waived_made() {
  local cells refs
  _proof_findings_load "$1" "${2:-}" && refs="$(proof_refutes "$1" "" "${2:-}")" || return 2
  [ -n "$refs" ] || return 0
  cells="$(_proof_ask "$1" reader_cells "$1")" || [ $? = 1 ] || return 2
  printf '%s\n\034\n' "$cells" "$_PROOF_FINDINGS" "$refs" | awk -v at="$_pw_at" "$(proof_bind_awk)"'
    BEGIN { for (i = split(at, c, " "); i > 1; i -= 2) if (!(c[i - 1] in T)) T[c[i - 1]] = c[i] }
    $0 == "\034" { part++; next }
    !part { split($0, c, "\037"); if (c[3] == "waiver") W[c[1]]; next }
    part == 1 { if (proof_move_of($0) == "fix") fix[proof_bound($0)] = proof_fkv($0, "mat"); next }
    NF { if (T[$2] > last[$1]) last[$1] = T[$2]
      if (!($1 in all)) ord[++n] = $1; all[$1] = all[$1] (all[$1] == "" ? "" : ", ") $2; if (!($2 in W)) left[$1] }
    END { for (i = 1; i <= n; i++) if (!(ord[i] in left) && !((ord[i] in fix) && fix[ord[i]] >= last[ord[i]])) print ord[i] "\t" all[ord[i]] "\t-\twaived" }'
}

# _proof_reading_result_var <evidence> <written result> <proof_fixed> -> over _PROOF_GOT, PROOF_DERIVED: `fail` while a cause is
# called to fix, else `unweighed` while one has no call, else `flag`, or the word written with none; PROOF_FIX and
# PROOF_UNWEIGHED their numbers, an asked one behind `@`. A landed fix with no call was called for by its birth.
_proof_reading_result_var() {
  local l n
  PROOF_DERIVED="$2"; PROOF_FIX=""; PROOF_UNWEIGHED=""
  [ -n "$_PROOF_GOT" ] || return 0
  while IFS= read -r l; do
    n="${l%%$'\t'*}"; cause_state "$1#$n" "$l"
    case "$_PROOF_STATE" in unweighed|asked) case $'\n'"$3" in *$'\n'"$1#$n"$'\t'*) _PROOF_STATE=fix ;; esac ;; esac
    [ "$_PROOF_STATE" != asked ] || { _PROOF_STATE=unweighed; n="@$n"; }
    case "$_PROOF_STATE" in fix) PROOF_FIX="$PROOF_FIX${PROOF_FIX:+,}$n" ;; unweighed) PROOF_UNWEIGHED="$PROOF_UNWEIGHED${PROOF_UNWEIGHED:+,}$n" ;; esac
  done <<< "$_PROOF_GOT"
  if [ -n "$PROOF_FIX" ]; then PROOF_DERIVED=fail; elif [ -n "$PROOF_UNWEIGHED" ]; then PROOF_DERIVED=unweighed; else PROOF_DERIVED=flag; fi
}
# _proof_failing <PROOF_FIX>+<PROOF_UNWEIGHED> <record> <head> <tree> <proof_fixed> -> _PROOF_FAILING: `unconfirmed` once each
# is fixed or waived, once each to fix is `unweighed`, or `asked` when the person has each other one, else empty.
_proof_failing() {
  local n f="${1%%+*}" u="${1#*+}" IFS=' '
  _PROOF_FAILING=""; [ -n "$f$u" ] || return 0
  _proof_fixed_var "$5" "$2" "$3" "$4"
  _PROOF_FAILING=unconfirmed
  for n in ${u//,/ }; do case "$_PROOF_FIXED_IDS" in *$'\n'"$2#${n#@}"$'\n'*) ;;
    *) case "$n$_PROOF_FAILING" in @*unconfirmed) _PROOF_FAILING=asked ;; @*) ;; *) _PROOF_FAILING=unweighed ;; esac ;; esac; done
  for n in ${f//,/ }; do case "$_PROOF_FIXED_IDS" in *$'\n'"$2#$n"$'\n'*) ;; *) _PROOF_FAILING=""; return 0 ;; esac; done
}

# proof_fixed <plan> [<tree>] -> `<record>#<n><TAB><row><TAB><commit><TAB><born|moved>` per finding a landed fix row
# answers (its born marker, or a move `to=fixed row=<T>`, `born` too if read since): <commit> the row's newest verdict
# commit once no red is newer than its own newest green, else its landing as `_proof_regression_landing` reads it: a red
# counts until a newer green.
proof_fixed() {
  [ -f "${1:-}" ] || return 0
  _proof_tree_key "$1" "${2:-}" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_fixed "$_PROOF_TREE_KEY" _proof_fixed_made "$@"
}
_proof_fixed_made() {
  local plan="${1:-}" tree="${2:-}" born moved mf rec out gt="" heads="" lands="" byrow="" k id row c how l
  [ -f "$plan" ] || return 0
  mf="$(_proof_moved_fixed "$plan" "$tree")" || return 2
  [ -n "$mf" ] || { _proof_units_load && units_born_logged "$plan"; } || return 0
  _proof_units_load || return 0
  declare -F units_born_findings >/dev/null 2>&1 && declare -F units_rows >/dev/null 2>&1 || return 0
  born="$(units_born_findings "$plan" 2>/dev/null | awk -F'\t' '$2 == "landed" { print $1 "\t" $3 "\tborn" }')"
  moved="$({ printf '\034rows\n'; units_rows "$plan" 2>/dev/null; printf '\034moved\n'; printf '%s\n' "$mf"; } | awk -F'\t' '
    $0 == SUBSEP "rows" { part = 1; next }
    $0 == SUBSEP "moved" { part = 2; next }
    part == 1 { if ($10 == "landed") landed[$1] = 1; next }
    part == 2 && ($1 in landed) { print $1 "\t" $2 "\t" ($3 == "read" ? "born" : "moved") }')"
  [ -n "$born" ] || [ -n "$moved" ] || return 0
  rec="$(proof_debt_record "$plan" "$tree")" || return 0
  _proof_fields && line_held "$rec" || return 0
  out="$(PROOF_B="$moved"$'\n'"$born" _proof_read "$rec" '
    BEGIN { n = split(ENVIRON["PROOF_B"], L, "\n")
      for (i = 1; i <= n; i++) if (split(L[i], b, "\t") && !((b[1], b[2]) in seen1)) { seen1[b[1], b[2]] = 1; nb++; brow[nb] = b[1]; bid[nb] = b[2]; bhow[nb] = b[3]; want[b[1]] = 1 } }
    $1 == "verdict" && ((r = line_kv("row")) in want) && (c = line_kv("commit")) != "" && line_kv("suite") != "" {
      o = line_kv("o") + 0
      if (o > lo[r]) { lo[r] = o; lc[r] = c }
      if ((v = line_kv("result")) == "absent") next
      owes[r] = 1
      if (v == "green") { g[r, c]++; if (o > go[r]) go[r] = o }
      else if (o > ro[r]) { ro[r] = o; ra[r] = c }
    }
    END {
      for (i = 1; i <= nb; i++) {
        r = brow[i]; red = (r in ro) && ro[r] > go[r]
        if ((r in lc) && g[r, lc[r]] && !red) printf "F\t%s\t%s\t%s\t%s\n", bid[i], r, lc[r], bhow[i]
        else if (!(r in owes) || red) printf "R\t%s\t%s\t%s\t%s\n", bid[i], r, bhow[i], (red ? ra[r] : "")
      }
    }')"
  case $'\n'"$out" in
    *$'\n'R$'\t'*)
      gt="$tree"; [ -n "$gt" ] || gt="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
      heads="$(_proof_regression_heads "$plan")" || return 2
      [ -z "$heads" ] || ! declare -F units_landings >/dev/null 2>&1 || lands="$(units_landings "$plan" "$rec" 2>/dev/null)" ;;
  esac
  while IFS='	' read -r k id row c how; do
    case "$k" in
      F) printf '%s\t%s\t%s\t%s\n' "$id" "$row" "$c" "$how" ;;
      R) [ -n "$lands" ] || continue
         case "$byrow" in *" $row="*) l="${byrow#*" $row="}"; l="${l%% *}" ;; *) l="$(_proof_regression_landing "$gt" "$row" "$lands" "$heads" "$how")"; byrow="$byrow $row=${l:--}" ;; esac
         [ -n "$l" ] && [ "$l" != - ] || continue
         printf '%s\t%s\t%s\t%s\n' "$id" "$row" "$l" "$c" ;;
    esac
  done <<PROOF_FIXED_OUT
$out
PROOF_FIXED_OUT
}

# _proof_regression_landing <git tree> <row> <units_landings lines> <green regression heads> [<red>] -> the row's last
# `published` commit when a head descends from it, and from <red>, the commit of the row's newest red
# no later green of its own answers, so a full run older than that red answers nothing; rc 1 otherwise.
_proof_regression_landing() {
  local gt="$1" l h red="${5:-}"
  l="$(printf '%s\n' "$3" | awk -F'\t' -v r="$2" '$1 == r && $2 != "-" { print $2; exit }')"
  [ -n "$l" ] && [ -n "$4" ] && [ -n "$gt" ] || return 1
  l="$(git -C "$gt" rev-parse --verify -q "${l}^{commit}" 2>/dev/null)" || return 1
  [ -z "$red" ] || red="$(git -C "$gt" rev-parse --verify -q "${red}^{commit}" 2>/dev/null)" || return 1
  while IFS= read -r h; do
    [ -n "$h" ] || continue
    git -C "$gt" merge-base --is-ancestor "$l" "$h" 2>/dev/null || continue
    [ -z "$red" ] || git -C "$gt" merge-base --is-ancestor "$red" "$h" 2>/dev/null || continue
    printf '%s' "$l"; return 0
  done <<PROOF_REG_HEADS
$4
PROOF_REG_HEADS
  return 1
}

# _proof_regression_heads <plan> -> the head of the newest whole run that owes nothing.
_proof_regression_heads() {
  local runs
  runs="$(_proof_whole_runs "$1")" || return 2
  awk -F'\t' '$2 == "-" { print $1; exit }' <<< "$runs"
}

# _proof_fixed_var <proof_fixed> <record> <head> <tree> [past] -> `_PROOF_FIXED_IDS`, `\n<id>\n…` of <record> fixed for
# the reading: born rows at or past <head>, moved rows and waivers anywhere; past: any row's past <head>, which no
# restater read.
_proof_fixed_var() {
  local id row c how nl=$'\n'
  _PROOF_FIXED_IDS=""
  [ -n "${1:-}" ] && [ -n "${2:-}${5:-}" ] && [ -n "${3:-}" ] && [ -n "${4:-}" ] || return 0
  while IFS='	' read -r id row c how; do
    case "$id" in "${2:+$2#}"*) : ;; *) continue ;; esac
    [ -n "$c" ] && [ "$how${5:-}" != waivedpast ] || continue
    [ -z "${5:-}" ] || ! git -C "$4" merge-base --is-ancestor "$c" "$3" 2>/dev/null || continue
    [ "$how${5:-}" = moved ] || [ "$how" = waived ] || git -C "$4" merge-base --is-ancestor "$3" "$c" 2>/dev/null || continue
    _PROOF_FIXED_IDS="$_PROOF_FIXED_IDS$nl$id"
  done <<PROOF_FIXED_LINES
$1
PROOF_FIXED_LINES
  [ -z "$_PROOF_FIXED_IDS" ] || _PROOF_FIXED_IDS="$_PROOF_FIXED_IDS$nl"
}

proof_checkout() {
  local repo="$1" branch="$2" wt
  [ -n "$branch" ] || return 1
  wt="$(git -C "$repo" worktree list --porcelain 2>/dev/null \
    | awk -v b="branch refs/heads/$branch" '/^worktree / { p = substr($0, 10) } $0 == b { print p; exit }')"
  [ -n "$wt" ] && [ -d "$wt" ] || return 1
  printf '%s' "$wt"
}

# proof_attested <kind> <evidence file> <checkout> [<plan>] [<question>] [<root>] [<head>] -> the 40-hex head the
# evidence attests; or exit 1 with the refusal. <head> is the working head, else <checkout>'s HEAD.
#   floor  a run's log in the floor's grammar (`_proof_floor_log`).
#   review its newest `reviewed: <a>..<b>`: <b> the working head or an ancestor; <a> on <b>'s history, at or before the
#          question's last review head, else the base.
#   task   whichever of the two the evidence carries, the run header first.
#   check  the first line after any `check-changed:` lines is `head=<working head> rc=0`.
proof_attested() {
  local kind="$1" ev="$2" co="$3" plan="${4:-}" q="${5:-}" root="${6:-}" head stamp sha dirty rng a ah b bh since sh what verdict IFS=$' \t\n'
  declare -F alias_read >/dev/null 2>&1 && { alias_read kind "$kind" 2>/dev/null; kind="$ALIAS_TOKEN"; }
  head="$(git -C "$co" rev-parse --verify -q "${7:-HEAD}^{commit}" 2>/dev/null)" \
    || { printf 'the checkout %s has no head to hold the evidence against' "$co"; return 1; }
  if [ "$kind" = regression ]; then
    _proof_floor_log "$ev" "$head" "$co" "$plan" "$root"; return $?
  fi
  if [ "$kind" = check ]; then
    sha="$(awk '/^check-changed: / { next } { if ($0 ~ /^head=[0-9a-f]+ rc=0$/) { sub(/^head=/, ""); sub(/ rc=0$/, ""); print } exit }' "$ev" 2>/dev/null)"
    if [ "${#sha}" -ne 40 ]; then
      printf 'the evidence %s does not open with head=<40-hex> rc=0, the line release-check writes on a pass; run release-check' "$ev"; return 1
    fi
    if [ "$sha" != "$head" ]; then
      printf 'the check in %s ran at %s, but the working branch is at %s; run release-check again' \
        "$ev" "$(printf '%s' "$sha" | cut -c1-12)" "$(printf '%s' "$head" | cut -c1-12)"; return 1
    fi
    printf '%s' "$head"; return 0
  fi
  stamp="$(_proof_log_awk '/^head=([0-9a-f]+|none) dirty=([0-9]+|none)$/ { s = $0 } END { if (s != "") print s }' "$ev" 2>/dev/null)"
  rng="$(awk '/^reviewed:[ \t]/ { r = $2 } END { print r }' "$ev" 2>/dev/null)"
  case "$kind" in
    review) stamp="" ;;
    task) [ -n "$stamp" ] && rng="" ;;
  esac
  if [ -n "$stamp" ]; then
    sha="${stamp#head=}"; sha="${sha%% *}"; dirty="${stamp##*dirty=}"
    if [ "$sha" = none ]; then
      printf 'the run in %s read no repository (head=none); run it in the working branch checkout and cite that log' "$ev"; return 1
    fi
    if [ "$sha" != "$head" ]; then _proof_read_elsewhere "$ev" "$sha" "$head"; return 1; fi
    [ "$dirty" = 0 ] || { _proof_read_dirty "$ev" "$dirty"; return 1; }
    # The run passed: the last `Gating:` after its last header reads n > 0 passed, 0 failed, and no capture-close line
    # (`───── end <suite> ─────`) follows it.
    verdict="$(_proof_log_awk '
      /^head=([0-9a-f]+|none) dirty=([0-9]+|none)$/ { seen = 1; v = ""; inside = 0; next }
      !seen { next }
      /^Gating: [0-9]+ passed, [0-9]+ failed$/ { v = $2 " " $4; inside = 0; next }
      v != "" && index($0, "───── end ") == 1 { inside = 1 }
      END { if (v == "") print "none"; else print v " " inside }' "$ev" 2>/dev/null)"
    case "$verdict" in
      none|'')
        printf 'the run in %s has no Gating: <n> passed, <m> failed verdict after its head= line; cite the whole log of a full run that finished' "$ev"; return 1 ;;
    esac
    set -- $verdict
    if [ "$3" != 0 ]; then
      printf 'the last verdict in %s sits inside a suite'"'"'s captured output (a ───── end line follows it), so the run itself has none; cite the whole log of a full run that finished' "$ev"; return 1
    fi
    if [ "$1" = 0 ] || [ "$2" != 0 ]; then
      printf 'the run in %s did not pass (Gating: %s passed, %s failed); fix it, run it again and cite that log' "$ev" "$1" "$2"; return 1
    fi
    printf '%s' "$sha"; return 0
  fi
  if [ -n "$rng" ]; then
    case "$rng" in
      *..*) b="${rng##*..}" ;;
      *) b="" ;;
    esac
    case "$b" in
      ''|*[!0-9a-fA-F]*)
        printf 'the review in %s names no range a..b (reviewed: %s); write the commits it read as reviewed: <a>..<b>' "$ev" "$rng"; return 1 ;;
    esac
    bh="$(git -C "$co" rev-parse --verify -q "$b^{commit}" 2>/dev/null)" \
      || { printf 'the review in %s read up to %s, which is no commit here; name the commit it read' "$ev" "$b"; return 1; }
    if ! git -C "$co" merge-base --is-ancestor "$bh" "$head" 2>/dev/null; then
      printf 'the review in %s read up to %s, which is not on the working branch (at %s); review that branch and name its commit' \
        "$ev" "$(printf '%s' "$bh" | cut -c1-12)" "$(printf '%s' "$head" | cut -c1-12)"; return 1
    fi
    # The range's start is attested too, or `<head~1>..<head>` would prove every commit before it.
    a="${rng%%..*}"
    case "$a" in
      ''|*[!0-9a-fA-F]*) ah="" ;;
      *) ah="$(git -C "$co" rev-parse --verify -q "$a^{commit}" 2>/dev/null)" ;;
    esac
    [ -n "$ah" ] \
      || { printf 'the review in %s starts at %s, which is no commit here; name the commit it read from as reviewed: <a>..<b>' "$ev" "$a"; return 1; }
    if ! git -C "$co" merge-base --is-ancestor "$ah" "$bh" 2>/dev/null; then
      printf 'the review in %s starts at %s, which is not on the history of its end %s; name the range it read as reviewed: <a>..<b>' \
        "$ev" "$(printf '%s' "$ah" | cut -c1-12)" "$(printf '%s' "$bh" | cut -c1-12)"; return 1
    fi
    if [ -n "$plan" ] && [ "$kind" = review ]; then
      since="$(proof_last "$plan" review "$q")"; what="the last ${q:-review} proof"
      # A waiver later than the question's last reading moves its chain to the waiver's head (`proof_chain_head`).
      if [ -n "$q" ]; then
        sh="$(proof_chain_head "$plan" "$q")"
        case "$sh" in *" waiver "*) since="${sh%% *}"; what="the user's $q waiver at" ;; esac
      fi
      [ -n "$since" ] || { since="$(proof_plan_base "$plan" "$co")"; what="the plan's base"; }
      sh=""
      if [ -n "$since" ] && { [ "$what" != "the plan's base" ] || proof_base_id "$since"; }; then
        sh="$(git -C "$co" rev-parse --verify -q "$since^{commit}" 2>/dev/null)"
      fi
      # A question's first reading needs the base, or a reading of the last commit would cover every commit before it.
      if [ -n "$q" ] && [ "$what" = "the plan's base" ] && [ -z "$sh" ]; then
        printf 'add base-sha: <the commit the work started from> to the frontmatter of %s: %s, so where the %s chain starts cannot be held, and its first review is refused' \
          "$plan" "$(if [ -z "$since" ]; then printf 'it names no base-sha:'; elif proof_base_id "$since"; then printf 'its base-sha: %s is no commit here' "$since"; else printf 'its base-sha: %s is not a commit id' "$since"; fi)" "$q"
        return 1
      fi
      if [ -n "$sh" ] && ! git -C "$co" merge-base --is-ancestor "$ah" "$sh" 2>/dev/null; then
        printf 'the review in %s starts at %s, past %s %s, so what landed between them is unread; review %s..%s' \
          "$ev" "$(printf '%s' "$ah" | cut -c1-12)" "$what" "$(printf '%s' "$sh" | cut -c1-12)" \
          "$(printf '%s' "$sh" | cut -c1-12)" "$(printf '%s' "$bh" | cut -c1-12)"; return 1
      fi
    fi
    printf '%s' "$bh"; return 0
  fi
  case "$kind" in
    review) printf 'the evidence %s carries no reviewed: <a>..<b> line; a review proof cites a review whose header names the range it read' "$ev" ;;
    *) printf 'the evidence %s carries neither a head=<sha> dirty=<n> run header nor a reviewed: <a>..<b> line; cite a run log or a review' "$ev" ;;
  esac
  return 1
}

_proof_read_elsewhere() {  # <evidence> <sha it read> <the working head>
  printf 'the run in %s read head %s, but the working branch is at %s; run it again on %s and cite that log' \
    "$1" "$(printf '%s' "$2" | cut -c1-12)" "$(printf '%s' "$3" | cut -c1-12)" "$(printf '%s' "$3" | cut -c1-12)"
}
_proof_read_dirty() {  # <evidence> <dirty count>
  printf 'the run in %s read a dirty tree (dirty=%s); commit, run it again and cite that log' "$1" "$2"
}

# _proof_records <checkout> [<landing record>] -> the records lib/line.sh weighs, tab-separated, landing record first:
#   O <commit> <row> <suites | ->               a published commit and its row's suites
#   R <at> <commit> <suite | *> <green | red> <verdict | stamp | regression>   a row's newest run of a suite at a commit
# A red a `cause=environment` standing event disowns is left out. Suites are keyed by `test_id`. The verdicts are read
# as events (`reader_kinds`): the kept state keeps a row's newest verdict alone, and an older one still
# proves its own commit.
_proof_records() {
  local co="$1" rec="${2:-}" gd="" f st="" kept="" prog
  _proof_fields || return 0
  if [ -d "$co" ]; then
    bionic_need root.sh git_common_dir
    gd="$(git_common_dir "$co" 2>/dev/null)"
  fi
  [ -z "$gd" ] || for f in "$gd/bionic-stamps" "$gd"/worktrees/*/bionic-stamps; do [ ! -f "$f" ] || st="$st$f"$'\n'; done
  prog="$_LINE_GREEN_AWK$_PROOF_TEST_ID_AWK"'
    function keys(l,   a, n, i, o) { n = split(l, a, ","); o = ""; for (i = 1; i <= n; i++) o = o (i > 1 ? "," : "") test_id(a[i]); return o }
    function kept(   r, c) { r = line_kv("row"); c = line_kv("commit")
      if ($1 == "row") { su[r] = keys(line_kv("suites")); lc[r] = line_kv("l_commit"); if ((c = line_kv("cand")) != "") base[c] = line_kv("cbase") }
      if ($1 == "pub" && c != "") { if (lc[r] != "" && lc[r] != c) ol[++no] = lc[r] "\t" r; ol[++no] = c "\t" r }
      if ($1 == "standing" && line_kv("cause") == "environment") env[line_kv("head"), test_id(line_kv("suite"))] = 1 }
    BEGIN { for (n = split(ENVIRON["PROOF_KEPT"], K, "\n"); ++k <= n; ) { $0 = K[k]; kept() }; k = 0 }
    { r = line_kv("row"); c = line_kv("commit"); s = test_id(line_kv("suite")); v = line_kv("result"); if (v == "green" && !line_green()) v = ""; o = NR
      if (c != "" && s != "" && (v == "green" || v == "red")) { y = c SUBSEP s SUBSEP v SUBSEP r; if (y in lo) { delete rl[lo[y]]; delete vc[lo[y]] }; lo[y] = o
        rl[o] = "R\t" line_kv("at") "\t" c "\t" s "\t" v "\t" (line_kv("kind") == "regression" ? "regression" : "verdict"); if (o > mo) mo = o; if (v == "red") { vc[o] = c; vs[o] = s } } }
    function stamp(   h, d, rc, s, at, nh, nd, nr, ns, i, m, a, v) {
      h = d = rc = s = at = ""; nh = nd = nr = ns = 0
      for (i = 2; i <= NF; i++) {
        if (substr($i, 1, 4) == "cmd=") break
        if (substr($i, 1, 5) == "head=")        { h = substr($i, 6); nh++ }
        else if (substr($i, 1, 6) == "dirty=")  { d = substr($i, 7); nd++ }
        else if (substr($i, 1, 3) == "rc=")     { rc = substr($i, 4); nr++ }
        else if (substr($i, 1, 7) == "suites=") { s = substr($i, 8); ns++ }
        else if (substr($i, 1, 3) == "at=")     at = substr($i, 4)
      }
      if (nh != 1 || nd != 1 || nr != 1 || ns > 1 || h == "" || h ~ /[^0-9a-f]/ || d != "0") return
      if (rc == "" || rc ~ /[^0-9]/ || rc == "75" || rc == "69") return
      v = (rc == "0") ? "green" : "red"
      m = split(s, a, ",")
      for (i = 1; i <= m; i++) {
        if (a[i] == "" || a[i] == "?") continue
        if (a[i] == "run.sh") { print "R\t" at "\t" h "\t*\t" v "\tstamp"; continue }
        print "R\t" at "\t" h "\t" test_id(a[i]) "\t" v "\tstamp"
      }
    }
    END {
      for (i = 1; i <= no; i++) { split(ol[i], p, "\t"); x = (p[2] in su) ? su[p[2]] : "-"; print "O\t" p[1] "\t" p[2] "\t" (x == "none" ? "-" : x) }
      for (i = 1; i <= mo; i++) if ((i in rl) && !((i in vc) && (((vc[i], vs[i]) in env) || ((vc[i] in base) && ((base[vc[i]], vs[i]) in env))))) print rl[i]
      for (n = split(ENVIRON["PROOF_ST"], f, "\n"); ++k <= n; ) if ((j = f[k]) != "") { while ((getline < j) > 0) if (substr($0, 1, 9) == "stamp/v1|") stamp(); close(j) }
    }'
  if line_held "$rec"; then
    _proof_reader_load && bionic_need reader.sh reader_kinds && kept="$(reader_kept "$rec" state row pub standing)" || return 2
    PROOF_ST="$st" PROOF_KEPT="$kept" reader_kinds "$rec" verdict "$prog"
  else PROOF_ST="$st" awk -F'|' "$_LINE_FIELDS_AWK$prog" < /dev/null; fi
}

_proof_line_load() { bionic_need line.sh line_event; }
_proof_fields() { _proof_line_load && [ -n "${_LINE_FIELDS_AWK:-}" ]; }

# proof_regression_results <whole-run log> -> `<suite><TAB>green|red` per suite the log's last run judged.
proof_regression_results() {
  _proof_log_awk '
    index($0, "Gating suites:") == 1 { on = 1; n = 0; split("", r); split("", at); blk = ""; next }
    !on { next }
    index($0, "Gating: ") == 1 { on = 0; next }
    blk != "" { if (index($0, "───── ") == 1 && $2 == "end" && $3 == blk) blk = ""; next }
    index($0, "───── ") == 1 { if ($2 ~ /:$/) blk = substr($2, 1, length($2) - 1); next }
    substr($0, 1, 2) != "  " || NF < 3 || $1 !~ /^[A-Za-z0-9._-]+$/ { next }
    { v = "" }
    index($0, "✓ PASS") { v = "green" }
    index($0, "✗ FAIL") || index($0, "✗ KILLED") { v = "red" }
    v != "" { if (!($1 in r)) at[++n] = $1; r[$1] = v }
    END { for (i = 1; i <= n; i++) print at[i] "\t" r[at[i]] }' "${1:-/dev/null}" 2>/dev/null
}

# proof_sections_absent <root> <rev> -> each `<key>\t<file>\t<title>` line on stdin whose file does not hold that section
# at <rev>, again. A suite holds a section by its census key or its whole title (lib/line.sh `_line_sections` reads the
# titles); any other file holds the title as text. 2, one line on stdout, when <rev>'s sections cannot be read.
proof_sections_absent() {
  local root="$1" rev="$2" want secs line key file title
  want="$(cat)"; [ -n "$want" ] || return 0
  bionic_need line.sh _line_sections && bionic_need plan-read.sh plan_read_criteria || { printf '%s\n' "$(bionic_unloaded "lib/line.sh or lib/plan-read.sh")"; return 2; }
  secs="$(_line_sections "$root" "$rev")" || { printf '%s\n' "$secs"; return 2; }
  while IFS= read -r line; do
    IFS=$'\t' read -r key file title <<< "$line"
    [ -n "$file" ] || continue
    case "$file" in
      *.test.sh) LC_ALL=C awk -F'\t' -v f="$file" -v t="$title" "$_PLAN_READ_TEST_AWK"'
          $1 == f && ($2 == t || section_key($2) == t) { h = 1; exit } END { exit !h }' <<< "$secs" && continue ;;
      *) git -C "$root" grep -q -F -e "$title" "$rev" -- "$file" 2>/dev/null && continue ;;
    esac
    printf '%s\n' "$line"
  done <<< "$want"
}

# proof_suite_met <plan> -> what a criterion whose test is a section of the suite is met by: `V\t<version>\t<log>` the
# version the follower names proven (lib/follow.sh `follow_proven`) and the whole run's log that proves it, `G\t<file>`
# per file that log reads green, `S\t<path>\t<title>` per section the version's suites hold. Nothing when no version is
# proven or its log is not there.
proof_suite_met() {
  local plan="${1:-}" root head p log rel docs
  bionic_need follow.sh follow_proven && bionic_need roots.sh docs_root || return 0
  root="$(_line_root "$plan")" && head="$(line_head "$plan" 2>/dev/null)" && [ -n "$root" ] && [ -n "$head" ] || return 0
  p="$(follow_proven "$plan" "$root" "$head")"; [ -n "$p" ] || return 0
  IFS=$'\t' read -r _ rel _ <<< "$(follow_result "$plan" "$p" 2>/dev/null)"
  # A head proven by a whole run below it, with only prose past it, is read at that run's version.
  if [ -z "$rel" ]; then
    p="$(proof_stands "$plan" "$root" "$head" 2>/dev/null | cut -f2)"; [ -n "$p" ] || return 0
    IFS=$'\t' read -r _ rel _ <<< "$(follow_result "$plan" "$p" 2>/dev/null)"
  fi
  [ -n "$rel" ] || return 0
  docs="$(docs_root "$root")"
  case "$rel" in /*) log="$rel" ;; *) log="$docs/$rel" ;; esac
  [ -f "$log" ] || return 0
  printf 'V\t%s\t%s\n' "$p" "$rel"
  proof_regression_results "$log" | awk -F'\t' '$2 == "green" { print "G\t" $1 }'
  _line_sections "$root" "$p" 2>/dev/null | awk '{ print "S\t" $0 }'
}

# _proof_floor_log <evidence> <working head> <checkout> [<plan>] [<root>] -> the head the log read, or exit 1 with the
# refusal. The floor's grammar reads two lines: the first `head=<40-hex> dirty=0` at the working head, and the last
# non-blank `rc=<n>`. A red run stands only as a red candidate whose `Failed:` block names its `Gating:` count.
_proof_floor_log() {
  local ev="$1" head="$2" co="$3" plan="${4:-}" root="${5:-}" ends hdr sha dirty rc owed nred m run why
  ends="$(_proof_floor_ends "$ev")"; hdr="${ends%%$'\n'*}"; rc="${ends#*$'\n'}"; [ "$ends" != "$hdr" ] || rc=""
  case "$hdr" in
    '') printf 'the evidence %s carries no head=<sha> dirty=<n> line; a regression proof cites the log of a run, which opens with it' "$ev"; return 1 ;;
    'bad head=none dirty=none') printf 'the run in %s read no repository (head=none); run it in the working branch checkout and cite that log' "$ev"; return 1 ;;
    bad\ *) printf 'the run header in %s reads %s, not head=<40-hex> dirty=<n>; cite the log of a run that opens with that line' "$ev" "${hdr#bad }"; return 1 ;;
  esac
  sha="${hdr%% *}"; dirty="${hdr#* }"
  [ "${#sha}" -eq 40 ] || { printf 'the run header in %s names head %s, which is not 40 hex; cite the log of a run that opens with head=<40-hex> dirty=<n>' "$ev" "$sha"; return 1; }
  [ "$dirty" = 0 ] || { _proof_read_dirty "$ev" "$dirty"; return 1; }
  case "$rc" in rc=[0-9]*) rc="${rc#rc=}" ;; *) rc=x ;; esac
  case "$rc" in *[!0-9]*) printf 'the log %s does not end with an rc=<n> line, so it does not say how its run ended; end it with the run'"'"'s exit code (rc=$?) and cite it' "$ev"; return 1 ;; esac
  owed=""
  if [ "$rc" != 0 ]; then
    owed="$(proof_floor_owed "$ev")"
    [ -n "$owed" ] || { printf 'the run in %s ended rc=%s, so the regression did not pass; fix what it names, run it again and cite that log' "$ev" "$rc"; return 1; }
    nred="$(printf '%s\n' "$owed" | awk -F, '{ print NF }')"
    m="$(_proof_log_awk '/^Gating: [0-9]+ passed, [0-9]+ failed$/ { m = $4 } END { print m + 0 }' "$ev" 2>/dev/null)"
    [ "$nred" = "$m" ] || { printf 'the run in %s counts %s failed but its Failed: block names %s; cite the whole log of a full run, as tests/run.sh wrote it' "$ev" "$m" "$nred"; return 1; }
  fi
  run="$(_proof_floor_match "$ev" "$plan" "$root" "$sha" "$rc")" || { printf '%s' "$run"; return 1; }
  # A run at an ancestor covers the head when every commit since is excused (`_proof_past_f`).
  if [ "$sha" != "$head" ]; then
    if [ -n "$plan" ] && git -C "$co" merge-base --is-ancestor "$sha" "$head" 2>/dev/null; then
      why="$(_proof_past_f "$plan" "$co" "$sha" "$head")" && { printf '%s' "$sha"; return 0; }
      printf 'the run in %s read head %.12s, and the working branch is at %.12s: %s; run the whole suite there and cite that log' \
        "$ev" "$sha" "$head" "$why"
      return 1
    fi
    printf 'the run in %s read head %.12s, and the working branch is at %.12s: a whole run is owed at %.12s; run it there and cite that log' \
      "$ev" "$sha" "$head" "$head"
    return 1
  fi
  printf '%s' "$sha"
}

# _proof_floor_ends <log> -> the header as `<sha> <dirty>` (else `bad <the line>`), then the last non-blank line.
_proof_floor_ends() {
  _proof_log_awk 'h == "" && /^head=/ { if ($0 ~ /^head=[0-9a-f]+ dirty=[0-9]+$/) { split($0, w, /[ =]/); h = w[2] " " w[4] } else h = "bad " $0 }
    NF { l = $0 }
    END { sub(/[ \t\r]+$/, "", l); print h; print l }' "$1" 2>/dev/null
}

# _proof_sha256 <file> -> its sha256 hex (lib/detect.sh `_detect_sha256`); rc 1 when no tool can answer.
_proof_sha256() {
  bionic_need detect.sh _detect_sha256 || return 1
  _detect_sha256 "$1"
}

# _proof_run_key <log> <root> -> the log's path under <root>'s docs root, else under <root>, else whole.
_proof_run_key() {
  local real docs top
  real="$(cd "$(dirname "$1")" 2>/dev/null && pwd -P)/${1##*/}"
  [ -n "${2:-}" ] || { printf '%s' "$real"; return 0; }
  _proof_roots_load
  docs="$(docs_root "$2" 2>/dev/null)"; docs="$(cd "${docs:-/nonexistent}" 2>/dev/null && pwd -P)"
  top="$(cd "$2" 2>/dev/null && pwd -P)"
  if [ -n "$docs" ] && [ "${real#"$docs"/}" != "$real" ]; then printf '%s' "${real#"$docs"/}"
  elif [ -n "$top" ] && [ "${real#"$top"/}" != "$real" ]; then printf '%s' "${real#"$top"/}"
  else printf '%s' "$real"; fi
}

# _proof_floor_match <log> <plan> <root> <head> <rc> -> `<at> <head> <rc>` of the log's run line in the landing record (booked.sh), by `log=` or `sha256=`;
# exit 1 with the refusal (the log changed since its run, or no run recorded for it); 2 runs unreadable.
_proof_floor_match() {
  local log="$1" plan="${2:-}" root="${3:-}" sha="${4:-}" rc="${5:-}" rec="" key hash got facts="" f a b
  hash="$(_proof_sha256 "$log")" || hash=""
  if [ -z "$hash" ]; then
    printf 'the log %s cannot be hashed (no shasum or sha256sum answers), so the run that wrote it cannot be matched; install one and run proof-add regression again' "$log"
    return 1
  fi
  [ -z "$plan" ] || rec="$(proof_debt_record "$plan" "$root" 2>/dev/null)" || rec=""
  key="$(_proof_run_key "$log" "$root")"
  if [ -f "$plan" ] && ! proof_facts_at "$plan"; then
    printf '%s, so the run that wrote the log %s cannot be matched; run proof-add regression again' "$(bionic_unread "the facts of $plan")" "$log"
    return 2
  fi
  [ -f "$plan" ] && got="$(_proof_facts_awk -F'|' -v key="$key" -v h="$hash" -v hd="$sha" -v rc="$rc" "$(proof_fact_awk)"'
    ev() != "run" { next }
    { l = line_kv("log"); s = line_kv("sha256") }
    l != key && s != h { next }
    s == h && line_kv("head") == hd && line_kv("rc") == rc { ok = line_kv("at") " " hd " " rc; next }
    l == key {
      if (s != h) bad = line_kv("at") "\tsha256\t" h "\t" s
      else if (line_kv("head") != hd) bad = line_kv("at") "\thead\t" hd "\t" line_kv("head")
      else bad = line_kv("at") "\trc\t" rc "\t" line_kv("rc")
    }
    END { if (ok != "") print "ok\t" ok; else if (bad != "") print "changed\t" bad }' 2>/dev/null)"
  case "${got:-}" in
    ok"	"*) printf '%s' "${got#ok	}"; return 0 ;;
    changed"	"*)
      got="${got#changed	}"
      IFS='	' read -r a f b got <<PROOF_RUN_BAD
$got
PROOF_RUN_BAD
      [ "$f" = rc ] || { b="$(printf '%s' "$b" | cut -c1-12)"; got="$(printf '%s' "$got" | cut -c1-12)"; }
      printf 'the log changed since its run: %s reads %s %s, but its run at %s recorded %s %s (%s); cite the log as its run left it' \
        "$log" "$f" "$b" "$a" "$f" "$got" "$rec"
      return 1 ;;
  esac
  printf 'no run recorded for this log: %s (head %.12s, rc=%s, sha256 %.12s) is named by no ev=run line in %s; a regression proof cites a run the machine recorded, so cite the log the follower wrote, or one a run through booked.sh wrote' \
    "$log" "$sha" "$rc" "$hash" "${rec:-the landing record of a plan (none was named)}"
  return 1
}

# proof_floor_run <log> <plan> <root> -> `<at> <head> <rc>` of the log's recorded run, or exit 1 with the refusal.
proof_floor_run() {
  local ends hdr rc
  ends="$(_proof_floor_ends "${1:-}")"; hdr="${ends%%$'\n'*}"; rc="${ends#*$'\n'}"
  [ "$ends" != "$hdr" ] || rc=""
  _proof_floor_match "${1:-}" "${2:-}" "${3:-}" "${hdr%% *}" "${rc#rc=}"
}

proof_plan_base() {
  local c
  [ -f "$1" ] && _proof_reader_load 2>/dev/null || return 0
  c="$(reader_q_header "$1" base-sha 2>/dev/null)" || return 0
  c="${c#base-sha=}"; printf '%s' "${c%%[[:space:]]*}"
}

# proof_base_id <value> -> 0 when <value> has a commit id's shape, 7 to 40 hex: a name git resolves moves.
proof_base_id() {
  case "${1:-}" in ''|*[!0-9a-fA-F]*) return 1 ;; esac
  [ "${#1}" -ge 7 ] && [ "${#1}" -le 40 ]
}

# _PROOF_TAKE_AWK -> awk `proof_take(f, m)`, the one reading of a proof's fields <f>[2..<m>] into PROOF_KIND,
# PROOF_HEAD, PROOF_QUESTION, PROOF_READER, PROOF_RESULT, PROOF_SCOPE, PROOF_EVIDENCE and PROOF_OWED;
# 1 when the kind is a lower-case word and the head 7 to 40 hex.
_PROOF_TAKE_AWK='
    function proof_take(f, m,   i, j, p) {
      split("", p)
      for (i = m; i >= 2; i--) if (j = index(f[i], "=")) p[substr(f[i], 1, j - 1)] = substr(f[i], j + 1)
      PROOF_KIND = p["kind"]; PROOF_HEAD = p["head"]; PROOF_QUESTION = p["question"]; PROOF_READER = p["reader"]; PROOF_RESULT = p["result"]
      PROOF_SCOPE = p["scope"]; PROOF_EVIDENCE = p["evidence"]; PROOF_OWED = p["owed"]
      '"$_PROOF_KIND_NORM"'
      return (PROOF_KIND ~ /^[a-z]+$/ && PROOF_HEAD ~ /^[0-9a-f]+$/ && length(PROOF_HEAD) >= 7 && length(PROOF_HEAD) <= 40)
    }'
# proof_awk -> awk `proof_fields(s)`: 1 when <s> is a `proved:` line at the first column, read by `proof_take`.
proof_awk() {
  printf '%s' "$_PROOF_TAKE_AWK"'
    function proof_fields(s,   f) { split("", f); return proof_take(f, s ~ /^proved:[ \t]/ ? split(s, f, /[ \t]+/) : 0) }
  '
}

# proof_bind_awk -> awk source over the lists' finding items (`finding|ref=<record>#<n>|…`):
#
#     proof_fkv(line, key)    the value of a field of a finding item, else ""
#     proof_bound(line)       the `<record>#<n>` a finding item is keyed to, else ""
#     proof_binding(line)     1 when keyed to a finding and saying where it goes (`to=`)
#     proof_binds(line, rec)  1 when binding and keyed to a finding of <rec>
#     proof_move_of(line)     `defer`, `fix` or `fixed`, its newest whole move, else ""
#     proof_move_row(line)    the <T> of that move to fixed, else ""
proof_bind_awk() {
  [ -n "${_LINE_FIELDS_AWK:-}" ] || bionic_need fields.sh line_value >/dev/null 2>&1
  printf '%s%s' "${_LINE_FIELDS_AWK:-}" '
    function proof_fkv(s, k) { return line_kv_of(s, k) }
    function proof_bound(s) { return (index(s, "finding|") == 1) ? proof_fkv(s, "ref") : "" }
    function proof_binding(s) { return proof_bound(s) != "" && proof_fkv(s, "to") != "" }
    function proof_binds(s, rec) { return proof_binding(s) && index(proof_bound(s), rec "#") == 1 }
    function proof_move_of(s) { return proof_bound(s) != "" ? proof_fkv(s, "mto") : "" }
    function proof_move_row(s) { return proof_move_of(s) == "fixed" ? proof_fkv(s, "mrow") : "" }
  '
}

_proof_count() { [ -z "${BIONIC_COUNT:-}" ] || printf '%s %s\n' "$1" "$2" 2>/dev/null >>"$BIONIC_COUNT" || :; }
_proof_count_fresh() { [ "${_PROOF_FRESH:-}" = 1 ] || return 0; _proof_count judge _proof_facts; _PROOF_FRESH=2; }

_proof_reader_load() { bionic_need reader.sh reader_facts; }  # -> 0 once lib/reader.sh is loaded

# The libraries a derived answer's code reads, summed into its key (`_proof_derive_key`).
_PROOF_FACTS_LIBS="reader.sh plan-read.sh log.sh line.sh fields.sh loader.sh proof.sh root.sh roots.sh seal.sh slots.sh time.sh units.sh worktree.sh"
_PROOF_FACTS_KEY=""; _PROOF_FACTS_LOG=""; _PROOF_FACTS=""; _PROOF_FINDINGS=""; _PROOF_FINDINGS_AT=""; _PROOF_REVIEWS=""; _PROOF_REVIEWS_AT=""; _PROOF_HELD_REVIEWS=""; _PROOF_HELD_PLAN=""; _PROOF_HELD_FINDINGS=""; _PROOF_HELD_FACTS=""; _PROOF_IX=""

_proof_facts() {  # <plan> -> the reader's standing facts of the plan's run, one `run/v1` line each, in fact order; exit 2 with one line on stderr when the fold fails
  if _proof_held_dir; then
    _proof_facts_hold "${1:-}" && _proof_out_at || return 2
    [ -n "$_PROOF_FACTS_FILE" ] && [ ! /dev/stdout -ef /dev/null ] || return 0
    cat "$_PROOF_FACTS_FILE"; return
  fi
  _proof_folded "${1:-}" || return 2
  _proof_facts_out
}
# _proof_folded <plan> -> 0 with _PROOF_FACTS and _PROOF_FACTS_KEY from one fold of the log (lib/reader.sh
# `reader_fill`), or the hold's; empty with no run's log; 2 unread. A shell's fold stands while the log's size is its key's.
_PROOF_RF_IX=""; _PROOF_FACTS_IN=""; _PROOF_LOG=""
_proof_folded() {
  local plan="${1:-}" IFS=$' \t\n'
  if _proof_held_dir; then
    _proof_facts_hold "$plan" || return 2
    [ -z "$_PROOF_HELD_FOLD" ] || [ -n "$_PROOF_FACTS_IN" ] || { _PROOF_FACTS="$(<"$_PROOF_HELD_FOLD")"; [ -z "$_PROOF_FACTS" ] || _PROOF_FACTS="$_PROOF_FACTS"$'\n'; _PROOF_FACTS_IN=1; }
    return 0
  fi
  _proof_log_at "$plan" || { [ "$?" = 1 ] && return 0; return 2; }
  _proof_count_fresh
  [ -n "$_PROOF_FACTS_IN" ] && [ "${_PROOF_FACTS_KEY% *}" = "$plan $_LOG_FILE" ] && [ "$(_proof_log_size)" = "${_PROOF_FACTS_KEY##* }" ] && return 0
  _proof_fill "$plan" ""
}
_proof_facts_clear() { _PROOF_FACTS=""; _PROOF_FACTS_KEY=""; _PROOF_FACTS_LOG=""; _PROOF_FACTS_IN=""; _PROOF_IX=""; _PROOF_RF_IX=""; }
# _proof_log_at <plan> -> 0 with _PROOF_LOG its run's log and _LOG_FILE the file its lines are in; 1, the facts cleared,
# when the plan has no run's log; 2, one line on stderr, when the lookup died.
_proof_log_at() {
  local plan="${1:-}" rc=0
  [ -f "$plan" ] || { _proof_facts_clear; return 1; }
  _proof_reader_load || { _proof_facts_clear; printf '_proof_facts: %s, so the facts of %s are not read\n' "$(bionic_unloaded lib/reader.sh)" "$plan" >&2; return 2; }
  _PROOF_LOG="$(reader_log "$plan" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) ;;
    2) _proof_facts_clear; return 1 ;;
    *) _proof_facts_clear; printf '_proof_facts: the lookup of the run log of %s exited %s, so its facts are not read\n' "$plan" "$rc" >&2; return 2 ;;
  esac
  bionic_need log.sh log_file && log_file "$_PROOF_LOG" || :
}
_proof_log_size() { if [ -f "$_LOG_FILE" ]; then reader_size "$_LOG_FILE"; else printf 0; fi; }  # -> the bytes of the file _proof_log_at found
# _proof_fill <plan> <copy|""> [<facts file>] -> 0 with the key, both indexes and the facts (in <facts file> when named)
# of one fold of the log, after _proof_log_at; 2 failed.
_proof_fill() {
  local plan="$1" out n s g a k
  # The keys file is read before the fold, so the mend after it never writes over a key event appended in between.
  if bionic_need keys.sh keys_at && keys_at "$_PROOF_LOG"; then keys_read "$_KEYS_FILE" || :; else _KEYS_FILE=""; fi
  out="$(reader_fill "$plan" "$2" "${3:-}" && printf x)" || { _proof_facts_clear
    printf '_proof_facts: lib/reader.sh exited 2 folding the facts of %s; nothing is kept\n' "$plan" >&2; return 2; }
  _proof_fill_split "$out"
  _PROOF_FACTS_LOG=1; _PROOF_FACTS_KEY="$plan $_LOG_FILE $n"; _PROOF_IX="$s"$'\n'"$g"$'\n'"$a"; _PROOF_RF_IX="$s"$'\n'"$g"$'\n'"$k"
  if [ -n "${3:-}" ]; then _PROOF_FACTS=""; _PROOF_FACTS_IN=""; else _PROOF_FACTS_IN=1; fi
  _proof_count sum _proof_facts
  _proof_keys_mend "$plan"
}
# _proof_fill_split <fill> -> n, s, g, a, k of the caller and _PROOF_FACTS: bytes, step, abandoned, approvals twice, facts.
# Split bytewise: a pattern over the fill's text in a multibyte locale costs a pass of the whole text each time.
_proof_fill_split() {
  local LC_ALL=C o="$1"
  n="${o%%$'\n'*}"; o="${o#*$'\n'}"; s="${o%%$'\n'*}"; o="${o#*$'\n'}"; g="${o%%$'\n'*}"; o="${o#*$'\n'}"
  a="${o%%$'\n'*}"; o="${o#*$'\n'}"; k="${o%%$'\n'*}"; o="${o#*$'\n'}"; _PROOF_FACTS="${o%x}"
}
# _proof_keys_mend <plan> -> every fold of the log mends the run's keys file (lib/keys.sh `keys_mend`) from the step
# and state it just read, so a file that went wrong is right again by the next command that reads the log.
_proof_keys_mend() {
  local READER_STEP _READER_HOT_STEP _READER_HOT_GONE _READER_HOT_KEYS KEYS_STEP KEYS_STATE
  [ -n "${_KEYS_FILE:-}" ] && declare -F keys_mend >/dev/null || return 0
  _reader_hot_take "$_PROOF_IX"; reader_v_step "$1"
  keys_split "$READER_STEP" && keys_mend "$KEYS_STEP" "$KEYS_STATE"
  return 0
}
_proof_held_id() {  # <plan> -> the name its files take in a held command's directory
  local id="${1//[^A-Za-z0-9._-]/%}"
  if [ "${#id}" -gt 200 ]; then id="$(cksum <<< "$1")"; id="${id%% *}"; fi
  printf '%s' "$id"
}

# Inside a held command the first ask fills the hold from one read and fold of the log: `fold-<id>`, its index `.hot`
# led by the key, the lines read as `lines-<id>`, and `key-<id>` naming the key, written last. Later asks, in any
# process, take those files until an append (lib/log.sh `_log_moved` removes every `key-`); a judgment's entry
# (`_PROOF_FRESH`) takes them only while the log's size is their key's.
_PROOF_HELD_ID=""; _PROOF_HELD_FOLD=""; _PROOF_FACTS_FILE=""; _PROOF_FACTS_TEXT=""; _PROOF_FACTS_LIBSUM=""; _PROOF_TEXT_IX=""
_proof_facts_hold() {  # <plan> -> 0 with _PROOF_HELD_FOLD the facts' file (empty for no run) and _PROOF_FACTS_KEY its key; 2, one line on stderr, when unread
  local plan="${1:-}" d="$_PROOF_HELD_DIR" id k="" f h g fresh="" z
  _PROOF_HELD_FOLD=""
  [ -f "$plan" ] || { _proof_facts_clear; return 0; }
  id="$(_proof_held_id "$plan")"; f="$d/fold-$id"
  [ "${_PROOF_FRESH:-}" != 1 ] || fresh=1
  [ ! -f "$d/key-$id" ] || IFS= read -r k < "$d/key-$id" || k=""
  # A judgment's entry checks the log's size against the key once a hold, then trusts the hold: `sized-<id>` names the key checked.
  if [ -n "$k" ] && [ -n "$fresh" ]; then _proof_count_fresh; z=""; [ ! -f "$d/sized-$id" ] || IFS= read -r z < "$d/sized-$id" || z=""
    [ "$z" = "$k" ] || { _proof_log_at "$plan" 2>/dev/null && [ "${k% *}" = "$plan $_LOG_FILE" ] && [ "$(_proof_log_size)" = "${k##* }" ] \
      && { { printf '%s\n' "$k" > "$d/sized-$id"; } 2>/dev/null || :; }; } || k=""; fi
  if [ -n "$k" ] && [ "$_PROOF_HELD_ID" = "$d/$id" ] && [ "$k" = "$_PROOF_FACTS_KEY" ]; then _PROOF_HELD_FOLD="$f"; return 0; fi
  if [ -n "$k" ] && [ -f "$f" ] && [ -f "$f.hot" ] && h="$(<"$f.hot")"; then
    case "$h" in "$k"$'\n'*$'\n'*$'\n'*$'\n'*$'\n'hot/v1)
      h="${h#*$'\n'}"; h="${h%$'\n'hot/v1}"; _PROOF_IX="${h%$'\n'*}"; _PROOF_RF_IX="${_PROOF_IX%$'\n'*}"$'\n'"${h##*$'\n'}"
      _PROOF_FACTS=""; _PROOF_FACTS_IN=""; _PROOF_FACTS_LOG=1; _PROOF_FACTS_KEY="$k"; _PROOF_HELD_ID="$d/$id"; _PROOF_HELD_FOLD="$f"; return 0 ;;
    esac
  fi
  _PROOF_HELD_ID=""
  _proof_count_fresh
  _proof_log_at "$plan" || { [ "$?" = 1 ] && return 0; return 2; }
  bionic_need root.sh bionic_new && bionic_new "$d/.lines" || { _proof_hold_unmade "$d" "$plan"; return; }
  h="$BIONIC_NEW"; [ ! -e "$d/key-$id" ] || rm -f "$d/key-$id"
  bionic_new "$d/.facts" || { rm -f "$h"; _proof_hold_unmade "$d" "$plan"; return; }
  # The fill's own writes (the keys file's mend) take names of their own, so the facts' name is kept here.
  g="$BIONIC_NEW"
  _proof_fill "$plan" "$h" "$g" || { rm -f "$h" "$g"; return 2; }
  # Whole on disk before the key names them: the key is what a reader of the files believes.
  mv -f "$h" "$d/lines-$id" && mv -f "$g" "$f" && bionic_new "$d/.facts" \
    && printf '%s\n%s\n%s\nhot/v1\n' "$_PROOF_FACTS_KEY" "$_PROOF_IX" "${_PROOF_RF_IX##*$'\n'}" >| "$BIONIC_NEW" && mv -f "$BIONIC_NEW" "$f.hot" \
    && printf '%s\n' "$_PROOF_FACTS_KEY" > "$d/key-$id" 2>/dev/null \
    || { rm -f "$h" "$g" "${BIONIC_NEW:-}" "$f.hot" "$d/key-$id"; _proof_hold_unmade "$d" "$plan"; return; }
  _PROOF_HELD_ID="$d/$id"; _PROOF_HELD_FOLD="$f"
}
_proof_hold_unmade() {  # <hold> <plan> -> 2, one line on stderr: the hold's files could not be made
  printf '_proof_facts: no file could be made in %s for the facts of %s; nothing is kept\n' "$1" "$2" >&2; return 2
}
_proof_lines_at() {  # <plan> -> 0 with _READER_FILE the hold's copy of the run's lines; 1 outside a filled hold
  _proof_held_dir && _proof_facts_hold "${1:-}" 2>/dev/null && [ -n "$_PROOF_HELD_FOLD" ] || return 1
  _READER_FILE="${_PROOF_HELD_ID%/*}/lines-${_PROOF_HELD_ID##*/}"; [ -f "$_READER_FILE" ]
}
# _proof_rounds <plan> -> `reader_ask_rounds`' lines, folded once a held command; 1 outside a filled hold.
_proof_rounds() {
  local _PROOF_FACTS_FILE
  _proof_lines_at "$1" || return 1
  _PROOF_FACTS_FILE="$_PROOF_HELD_FOLD"
  _proof_derive rounds "$1" _reader_rounds "$_READER_FILE"
}
# _proof_kept <plan> <state|lists|both> -> lib/reader.sh `reader_kept`'s fold over the run's lines, kept once a held
# command per facts key (`_proof_derive`): the state and lists are one fold.
_proof_kept() {
  local p="$2" _PROOF_FACTS_FILE="$_PROOF_FACTS_FILE"
  case "$p" in lists|both) p=state ;; esac
  if _proof_held_dir && _proof_facts_hold "$1" && [ -n "$_PROOF_HELD_FOLD" ]; then _PROOF_FACTS_FILE="$_PROOF_HELD_FOLD"; else _PROOF_FACTS_FILE=""; fi
  _proof_derive "kept-$p" "$1" _proof_kept_made "$1" "$p"
}
_proof_kept_made() { _reader_fold_lines "$1" "$2"; }
# _proof_kept_had <plan> -> 0 and the kept state and lists once this held command folded them, else 1
_proof_kept_had() {
  local _PROOF_FACTS_FILE=""
  _proof_held_dir && _proof_facts_hold "$1" && [ -n "$_PROOF_HELD_FOLD" ] || return 1
  _PROOF_FACTS_FILE="$_PROOF_HELD_FOLD"
  [ -f "$_PROOF_HELD_DIR/derive-kept-state" ] && _proof_derive_key "$1" || return 1
  _proof_derive_got "$_PROOF_HELD_DIR/derive-kept-state" "kept-state"$'\035'"$_PROOF_DERIVE_KEY" || return 1
  printf '%s' "$_PROOF_DERIVE_GOT"
}
# _proof_facts_libsum -> 0 with _PROOF_FACTS_LIBSUM and _PROOF_DERIVE_LIBSUM summed once a process;
# 1 when a reader library cannot be read. _PROOF_DERIVE_LIBS is what `_proof_derive`'s functions read, transitively.
_PROOF_DERIVE_LIBS="proof.sh units.sh alias.sh loader.sh prose.sh root.sh roots.sh run.sh scale.sh seal.sh slots.sh time.sh worktree.sh"
_PROOF_DERIVE_LIBSUM=""
_proof_facts_libsum() {
  [ -z "$_PROOF_FACTS_LIBSUM" ] || return 0
  local lib="${BASH_SOURCE[0]%/*}" own f out c n p i=0 nr sum="" IFS=$' \t\n'
  local -a deps=() sums=()
  [ "$lib" != "${BASH_SOURCE[0]}" ] || lib=.
  own="$lib"
  ! declare -F reader_facts >/dev/null 2>&1 || lib="$_READER_LIB_DIR"
  for f in $_PROOF_FACTS_LIBS; do deps+=("$lib/$f"); done
  nr="${#deps[@]}"
  for f in $_PROOF_DERIVE_LIBS; do case "$f" in units.sh) deps+=("${_UNITS_DIR:-$own}/$f") ;; *) deps+=("$own/$f") ;; esac; done
  _proof_count libs _proof_facts
  out="$(cksum "${deps[@]}" 2>/dev/null)" || :
  while read -r c n p; do
    while [ "$i" -lt "${#deps[@]}" ] && [ "$p" != "${deps[$i]}" ]; do i=$((i + 1)); done
    [ "$i" -ge "${#deps[@]}" ] || sums[$i]="$c $n"; i=$((i + 1))
  done <<PROOF_LIBSUM
$out
PROOF_LIBSUM
  i=0; while [ "$i" -lt "$nr" ]; do [ -n "${sums[$i]:-}" ] || return 1; sum="$sum${sum:+ }${sums[$i]}"; i=$((i + 1)); done
  _PROOF_FACTS_LIBSUM="$sum"
  _PROOF_DERIVE_LIBSUM="$sum"
  while [ "$i" -lt "${#deps[@]}" ]; do [ -n "${sums[$i]:-}" ] || { _PROOF_DERIVE_LIBSUM=""; break; }; _PROOF_DERIVE_LIBSUM="$_PROOF_DERIVE_LIBSUM ${sums[$i]}"; i=$((i + 1)); done
}
# proof_facts_at <plan> -> 0 with the facts and pending lines ready, in _PROOF_FACTS_FILE inside a held command, else
# _PROOF_FACTS_TEXT; 2 unreadable. Runs in the caller's shell.
proof_facts_at() {
  _PROOF_FACTS_FILE=""; _PROOF_FACTS_TEXT=""; _PROOF_TEXT_IX=""
  if _proof_held_dir; then _proof_facts_hold "${1:-}" && _proof_out_at || return 2; return 0; fi
  _proof_folded "${1:-}" || return 2
  ! _proof_dry_refused || return 2
  if [ -z "${_PROOF_PENDING:-}$_PROOF_DRY" ]; then _PROOF_FACTS_TEXT="$_PROOF_FACTS"; [ -z "$_PROOF_FACTS_KEY" ] || _PROOF_TEXT_IX="$_PROOF_IX"; return 0; fi
  _PROOF_FACTS_TEXT="$(_proof_facts_out)" || { _PROOF_FACTS_TEXT=""; return 2; }
  [ -z "$_PROOF_FACTS_TEXT" ] || _PROOF_FACTS_TEXT="$_PROOF_FACTS_TEXT"$'\n'
}
# proof_facts_read <file> <text> [<awk argument>…] -> the facts: the file when it is named, else the text; through awk
# when given its arguments, else as they stand; 2 when the named file cannot be read. The one place the file or the
# text is chosen. A file is streamed by a program: the shell's own read of a held fold costs more per question than
# the start it saves (bash 3.2 takes `$(<f)` of 300 KB in about 13 ms more than cat, `read -d ''` in about 100).
proof_facts_read() {
  local file="$1" text="$2"
  shift 2
  if [ -z "$file" ]; then
    if [ "$#" -eq 0 ]; then printf '%s' "$text"; else printf '%s' "$text" | awk "$@"; fi
    return
  fi
  [ -r "$file" ] || return 2
  if [ "$#" -eq 0 ]; then cat "$file"; else awk "$@" "$file"; fi
}
_proof_facts_awk() { proof_facts_read "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_TEXT" "$@"; }
_proof_facts_read() {
  local plan="$1"; shift
  proof_facts_at "$plan" || return 2
  _proof_facts_awk "$@"
}
# _proof_fold_now -> 0 with the ready facts in READER_FOLD and the step and approvals from their index; 2 unreadable
_proof_fold_now() {
  if [ -n "$_PROOF_FACTS_FILE" ]; then reader_fold_load "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_KEY" || return 2; return 0; fi
  READER_FOLD="$_PROOF_FACTS_TEXT"; READER_FOLD_SRC=""
  if [ -n "$_PROOF_TEXT_IX" ]; then READER_FOLD_HOT="$_PROOF_TEXT_IX"
  else _reader_hot_walk "$READER_FOLD"; READER_FOLD_HOT="$_READER_HOT_STEP"$'\n'"$_READER_HOT_GONE"$'\n'"$_READER_HOT_KEYS"; fi
  _reader_hot_take "$READER_FOLD_HOT"
}

# A held command's directory, named in BIONIC_HELD (hooks/session-poker.sh), is trusted only while its maker's pid lives
# and this user alone can write it.
_PROOF_HELD_DIR=""; _PROOF_HELD_SEEN="-"
_proof_held_dir() {  # -> 0 with _PROOF_HELD_DIR set when this command holds its reads; 1 when it does not
  if [ "$_PROOF_HELD_SEEN" = "${BIONIC_HELD:-}" ]; then [ -n "$_PROOF_HELD_DIR" ] && [ -d "$_PROOF_HELD_DIR" ]; return; fi
  _PROOF_HELD_SEEN="${BIONIC_HELD:-}"; _PROOF_HELD_DIR=""
  local d="${BIONIC_HELD:-}" pid
  [ -n "$d" ] && [ -d "$d" ] && [ ! -L "$d" ] && [ -O "$d" ] || return 1
  pid="${d##*/bionic-held-}"; pid="${pid%%.*}"
  case "$pid" in ''|*[!0-9]*) return 1 ;; esac
  kill -0 "$pid" 2>/dev/null || return 1
  [ -n "$(find "$d" -prune -type d ! -perm -020 ! -perm -002 2>/dev/null)" ] || return 1
  _PROOF_HELD_DIR="$d"
}
# proof_hold_begin -> 0, BIONIC_HELD exported, when this process opens a held command; 1 when one is open or none can.
proof_hold_begin() {
  local d
  ! _proof_held_dir || return 1
  d="$(mktemp -d "${TMPDIR:-/tmp}/bionic-held-$$.XXXXXX" 2>/dev/null)" || return 1
  # Made here, so this process and its subshells need no check of it.
  BIONIC_HELD="$d"; _PROOF_HELD_SEEN="$d"; _PROOF_HELD_DIR="$d"; export BIONIC_HELD
}
proof_hold_end() {  # -> the directory proof_hold_begin opened removed, and nothing held any more
  case "${BIONIC_HELD:-}" in */bionic-held-"$$".*) rm -rf "$BIONIC_HELD" ;; esac
  unset BIONIC_HELD; _PROOF_HELD_DIR=""; _PROOF_HELD_SEEN="-"; _PROOF_HELD_ID=""; _PROOF_HELD_FOLD=""; _PROOF_FACTS_KEY=""
}

# A derived answer is kept once a held command per key (its name, arguments, the code's sum and the facts' key);
# only an exit 0 is kept, and outside a held command every ask computes. Each compute counts `derive <name> <key>`.
# _proof_derive <name> <key> <function> <args…> -> what <function> prints, and its exit; an empty <key> computes.
_PROOF_DERIVE_KEY=""; _PROOF_IDENT=""
_proof_derive() {
  local name="$1" key="$2" fn="$3" idx="" out rc
  shift 3
  if [ -n "$key" ] && _proof_held_dir && _proof_derive_key "$key"; then
    key="$name"$'\035'"$_PROOF_DERIVE_KEY"; idx="$_PROOF_HELD_DIR/derive-$name"
    if _proof_derive_got "$idx" "$key"; then printf '%s' "$_PROOF_DERIVE_GOT"; return 0; fi
  fi
  # The label's pattern is slow in bash 3.2.
  [ -z "${BIONIC_COUNT:-}" ] || _proof_count derive "$name ${idx:+${key//[[:space:]]/_}}${idx:--}"
  [ -n "$idx" ] || { "$fn" "$@"; return; }
  out="$("$fn" "$@"; printf 'x%s' "$?")"; rc="${out##*x}"; out="${out%x*}"
  if [ "$rc" = 0 ] && _proof_derive_file "$idx" "$out"; then
    # Whole on disk before the index names it.
    printf '%s\t%s\n' "$key" "$_PROOF_DERIVE_FILE" >> "$idx" 2>/dev/null || rm -f "$_PROOF_DERIVE_FILE"
  fi
  printf '%s' "$out"; return "$rc"
}
# _proof_derive_got <index> <full key> -> 0 with _PROOF_DERIVE_GOT the kept answer; 1 none kept
_PROOF_DERIVE_GOT=""
_proof_derive_got() {
  local LC_ALL=C k p f=""
  _PROOF_DERIVE_GOT=""
  [ -f "$1" ] || return 1
  while IFS=$'\t' read -r k p; do [ "$k" != "$2" ] || f="$p"; done < "$1"
  [ -n "$f" ] && [ -f "$f" ] && k="$(<"$f")" && [ "${k%x}" != "$k" ] && _PROOF_DERIVE_GOT="${k%x}"
}
# _proof_derive_file <index> <answer> -> 0 with _PROOF_DERIVE_FILE a new file of <answer> and an `x`, as `$(<f)` drops
# last line breaks; `bionic_new`, as sibling subshells share $$ and, under bash 3.2, $RANDOM.
_PROOF_DERIVE_FILE=""
_proof_derive_file() {
  _PROOF_DERIVE_FILE=""
  bionic_need root.sh bionic_new && bionic_new "$1" || return 1
  if { printf '%sx' "$2" >| "$BIONIC_NEW"; } 2>/dev/null; then _PROOF_DERIVE_FILE="$BIONIC_NEW"; return 0; fi
  rm -f "$BIONIC_NEW"; return 1
}
# _proof_derive_key <key> -> 0 with _PROOF_DERIVE_KEY; 1 when the code or a held view has no key.
_proof_derive_key() {
  local k="$1" f
  _proof_facts_libsum && [ -n "$_PROOF_DERIVE_LIBSUM" ] || return 1
  _proof_facts_ident "${_PROOF_FACTS_FILE:-}" || return 1
  k="$k"$'\035'"code=$_PROOF_DERIVE_LIBSUM"$'\035'"facts=$_PROOF_IDENT"; f="$_PROOF_IDENT"
  if [ -n "${_UNITS_FACTS_PLAN:-}" ]; then
    _proof_facts_ident "${_UNITS_FACTS_FILE:-}" || return 1
    [ "$_PROOF_IDENT" = "$f" ] || k="$k"$'\035'"units=$_UNITS_FACTS_PLAN=$_PROOF_IDENT"
  fi
  k="${k//$'\n'/$'\035'}"; _PROOF_DERIVE_KEY="${k//$'\t'/$'\036'}"
}
# _proof_facts_ident <facts file> -> 0 with _PROOF_IDENT its key; 1 when it is no held file or its key is gone
_proof_facts_ident() {
  local f="$1" k=""
  _PROOF_IDENT=""
  case "$f" in
    "$_PROOF_HELD_DIR"/fold-*) [ ! -f "$f.hot" ] || IFS= read -r k < "$f.hot" || k="" ;;
    "$_PROOF_HELD_DIR"/out-*) [ ! -f "$f.key" ] || IFS= read -r -d '' k < "$f.key" || : ;;
  esac
  [ -n "$k" ] || return 1
  _PROOF_IDENT="$k"
}
# _proof_tree_key <plan> <tree> [<head>] -> 0 with _PROOF_TREE_KEY for the plan's own file in <tree> at a full commit.
_PROOF_TREE_KEY=""
_proof_tree_key() {
  local c
  _PROOF_TREE_KEY=""
  case "${1:-}" in ''|*.plan.md.*) return 1 ;; esac
  [ -n "${2:-}" ] || return 1
  case "$1" in "${2%/}"/*) ;; *) return 1 ;; esac
  if [ "$#" -ge 3 ]; then case "$3" in *[!0-9a-f]*|'') return 1 ;; esac; [ "${#3}" = 40 ] || return 1; fi
  c="$(cksum < "$1" 2>/dev/null)" && [ -n "$c" ] || return 1
  _PROOF_TREE_KEY="$1"$'\035'"$2"$'\035'"${3:-}"$'\035'"plan=$c"
}
_proof_derive_ready() {
  _proof_held_dir && { _proof_held_facts_at "$1" || proof_facts_at "$1"; } 2>/dev/null
}

# _proof_facts_out -> the kept facts with a pending proof (`proof_pending`) folded in after them.
_proof_facts_out() {
  local f p
  ! _proof_dry_refused || return 2
  p="${_PROOF_PENDING:-}"; [ -z "$_PROOF_DRY" ] || p="${p:+$p$'\n'}$_PROOF_DRY"
  [ -n "$p" ] || { printf '%s' "$_PROOF_FACTS"; return 0; }
  f="$( set -o pipefail; reader_events() { printf '%s%s\n' "$_PROOF_FACTS" "$p"; }; reader_facts - )" || return 2
  [ -z "$f" ] || f="$f"$'\n'
  printf '%s' "$f"
}
# _proof_out_at -> 0 with _PROOF_FACTS_FILE the held fold, the pending lines laid over (lib/reader.sh READER_HELD_FILE);
# 2 when they are refused or the overlay fails.
_PROOF_OUT_KEY=""; _PROOF_OUT_FILE=""
_proof_out_at() {
  local p k o got="" tmp
  _PROOF_FACTS_FILE=""
  ! _proof_dry_refused || return 2
  [ -n "$_PROOF_HELD_FOLD" ] || return 0
  p="${_PROOF_PENDING:-}"; [ -z "$_PROOF_DRY" ] || p="${p:+$p$'\n'}$_PROOF_DRY"
  [ -n "$p" ] || { _PROOF_FACTS_FILE="$_PROOF_HELD_FOLD"; READER_HELD_FILE="$_PROOF_FACTS_FILE" READER_HELD_KEY="$_PROOF_FACTS_KEY"; return 0; }
  k="$_PROOF_FACTS_KEY log=1"$'\n'"$p"$'\n'$'\035'
  if [ "$_PROOF_OUT_KEY" = "$k" ] && [ -f "$_PROOF_OUT_FILE" ]; then
    _PROOF_FACTS_FILE="$_PROOF_OUT_FILE"; READER_HELD_FILE="$_PROOF_FACTS_FILE" READER_HELD_KEY="$_PROOF_FACTS_KEY"; return 0
  fi
  o="$_PROOF_HELD_DIR/out-$(printf '%s' "$k" | cksum | tr -c '0-9\n' '-')"
  [ ! -f "$o.key" ] || IFS= read -r -d '' got < "$o.key" || :
  if [ "$got" != "$k" ] || [ ! -f "$o" ]; then
    _proof_reader_load || return 2
    tmp="$(mktemp "$o.XXXXXX" 2>/dev/null)" || return 2
    reader_overlay "$p" "$o.hot" "$_PROOF_FACTS_KEY" < "$_PROOF_HELD_FOLD" > "$tmp" || { rm -f "$tmp"; return 2; }
    mv -f "$tmp" "$o" 2>/dev/null && printf '%s' "$k" > "$o.key" 2>/dev/null || { rm -f "$tmp"; return 2; }
  fi
  _PROOF_OUT_KEY="$k"; _PROOF_OUT_FILE="$o"; _PROOF_FACTS_FILE="$o"; READER_HELD_FILE="$o" READER_HELD_KEY="$_PROOF_FACTS_KEY"
}
_proof_state_at() { _proof_reader_load && _proof_facts "$1" >/dev/null && [ -n "$_PROOF_FACTS_KEY" ]; }
# _proof_findings_load <plan> [<tree>] -> 0 with _PROOF_FINDINGS the lists' finding items, a restated one's then its
# earlier id's fields, then `asked|ref=<id>|d=<D<n>>|` per cause an open decision asks, under each id that restates it, read
# once a load, or the hold's; 2 unread
_proof_findings_load() {
  [ -f "${1:-}" ] || { _PROOF_FINDINGS=""; return 0; }
  if [ -n "${_PROOF_HELD_PLAN:-}" ] && [ "$_PROOF_HELD_PLAN" = "$1" ]; then _PROOF_FINDINGS="$_PROOF_HELD_FINDINGS"; return 0; fi
  _proof_state_at "$1" || return 2
  [ "$_PROOF_FINDINGS_AT" = "$_PROOF_FACTS_KEY" ] && return
  _PROOF_FINDINGS="$(reader_filter "$1" finding,decision lists '$1 == "finding"
    $1 == "decision" { g[line_kv("d")] = line_kv("verb") == "put" ? line_kv("grants") : "" }
    END { for (d in g) { n = split(g[d], G, ";"); for (i = 1; i <= n; i++) if ((k = index(G[i], "=finding:")) > 0) {
      v = substr(G[i], k + 9); sub(/:[a-z]*$/, "", v); if (!s[d, v]++) print "asked|ref=" v "|d=" d "|" } } }')" || return 2
  _proof_restated_load "$1" "${2:-}" || return 2
  [ -z "$_PROOF_RESTATED" ] || _PROOF_FINDINGS="$(printf '%s\n\034\n%s\n' "$_PROOF_RESTATED" "$_PROOF_FINDINGS" | awk -F'\t' '
    $0 == "\034" { items = 1; next }
    !items { if (NF == 2) { np++; pid[np] = $1; pea[np] = $2 } next }
    split($0, a, "|") && a[1] == "asked" { q[substr(a[2], 5)] = substr(a[3], 3); next }
    index($0, "finding|ref=") == 1 { r = substr($0, 13); i = index(r, "|"); if (i) r = substr(r, 1, i - 1)
      if (!(r in it)) o[++n] = r; it[r] = substr($0, 13 + length(r)) }
    END { for (i = 1; i <= np; i++) if (pea[i] in it) { if (!(pid[i] in it)) o[++n] = pid[i]; it[pid[i]] = it[pid[i]] it[pea[i]] }
      for (i = 1; i <= n; i++) print "finding|ref=" o[i] it[o[i]]
      do { m = 0; for (i = 1; i <= np; i++) { a[1] = pid[i]; a[2] = pea[i]
        for (k = 1; k < 3; k++) if ((a[k] in q) && !(a[3 - k] in q)) { q[a[3 - k]] = q[a[k]]; m = 1 } } } while (m)
      for (i in q) print "asked|ref=" i "|d=" q[i] "|" }')"
  _PROOF_FINDINGS_AT="$_PROOF_FACTS_KEY"
}
proof_finding_key() { printf -v "$1" '%s|%s' "${2:--}" "$3"; }
# _proof_restated_load <plan> [<tree>] -> _PROOF_RESTATED, `<id><TAB><earlier id>` per restating finding, by link or
# title; 2 unread.
_PROOF_RESTATED=""; _PROOF_RESTATED_OF=""
_proof_restated_load() {
  local k rec q cq="" new="" ps="" docs="" got="" nl=$'\n' tab=$'\t' out="" IFS=$' \t\n'
  _proof_reviews_load "$1" || return 2
  case "$_PROOF_REVIEWS" in *"${nl}P${tab}"*) : ;; *) _PROOF_RESTATED=""; return 0 ;; esac
  [ "$_PROOF_RESTATED_OF" != "$1$nl$_PROOF_REVIEWS" ] || return 0
  k="${2:-}"; q="${1%/*}"; [ "$q" != "$1" ] || q=.
  [ -n "$k" ] || k="$(git -C "$q" rev-parse --show-toplevel 2>/dev/null)"
  _proof_roots_load; docs="$(docs_root "$k" 2>/dev/null)"
  _proof_heads "$docs"; got="$(PROOF_AT="$_PROOF_AT" proof_findings_each ${_PROOF_RECS[@]+"${_PROOF_RECS[@]}"})"
  while IFS='	' read -r k rec _ q _; do
    # A record stands once, or its findings restate themselves.
    ps="$nl$ps"; ps="${ps/"$nl$rec$nl"/$nl}"; ps="${ps#"$nl"}"
    case "$k" in
      R) [ -z "$ps" ] || _proof_restated_chain; new="$rec"; ps="" ;;
      P) ps="$ps$rec$nl"; cq="$q" ;;
    esac
  done <<< "$_PROOF_REVIEWS"
  [ -z "$ps" ] || _proof_restated_chain
  _PROOF_RESTATED="$out"; _PROOF_RESTATED_OF="$1$nl$_PROOF_REVIEWS"
}
_proof_restated_chain() {
  local p n t l key map="" ids="" own e
  while IFS= read -r p; do
    [ -n "$p" ] && _proof_findings_of "$got" "$docs/$p" || continue
    own=""
    while IFS=$'\037' read -r n _ _ _ _ t _ l _; do
      [ -n "$n" ] || continue
      own="$own$p#$n$nl"
      proof_finding_key key "$cq" "$t"
      if [ "$l" != - ]; then case "$nl$ids" in *"$nl$l$nl"*) out="$out$p#$n$tab$l$nl" ;; esac
      else case "$nl$map" in *"$nl$key$tab"*) e="$nl$map"; e="${e##*"$nl$key$tab"}"; out="$out$p#$n$tab${e%%"$nl"*}$nl" ;; esac; fi
      map="$map$key$tab$p#$n$nl"
    done <<< "${_PROOF_GOT//$tab/$'\037'}"
    ids="$ids$own"
  done <<< "$ps$new"
}
# proof_restates_unnamed <plan> <rec> <path> [<tree>] -> `<id> <link>` per link to none.
proof_restates_unnamed() {
  local n t l nl=$'\n' tab=$'\t'
  _proof_restated_load "$1" "${4:-}" || return 2
  _proof_findings_of "$(proof_findings_each "$3")" "$3" || return 0
  while IFS=$'\037' read -r n _ _ _ _ t _ l _; do
    [ -n "$n" ] && [ "$l" != - ] || continue
    case "$nl$_PROOF_RESTATED" in *"$nl$2#$n$tab$l$nl"*) ;; *) printf '%s#%s %s\n' "$2" "$n" "$l" ;; esac
  done <<< "${_PROOF_GOT//$tab/$'\037'}"
}
# _proof_heads <docs root> -> over _PROOF_REVIEWS, _PROOF_RECS each record once and _PROOF_AT the head each is registered
# at and its start, its newest proof's: given as PROOF_AT, a pass written after that one and not registered is not read.
_proof_heads() {
  local k rec a b c n nl=$'\n' tab=$'\t'
  _PROOF_RECS=(); _PROOF_AT=""
  while IFS='	' read -r k rec a b _ n _ c; do
    [ "$n" = 1 ] || continue
    _PROOF_RECS+=("$1/$rec")
    if [ "$k" = R ]; then _PROOF_AT="$_PROOF_AT$1/$rec$tab$b$tab$c$nl"; else _PROOF_AT="$_PROOF_AT$1/$rec$tab$a$nl"; fi
  done <<< "$_PROOF_REVIEWS"
}
# _proof_reviews_load <plan> -> 0 with _PROOF_REVIEWS, per review proof the state keeps, `R<TAB><evidence><TAB><result>
# <TAB><head><TAB><1 bound, else 0><TAB><1 the newest proof of its record, else 0><TAB><question><TAB><from>`, each pass it
# replaced `P<TAB><evidence><TAB><head><TAB><question><TAB>-<TAB><1 the newest, else 0>`, and once per
# finding moved whole `M<TAB><evidence>#<n><TAB><to><TAB><row><TAB><read or empty>`; 2 unread.
_proof_reviews_load() {
  [ -f "${1:-}" ] || { _PROOF_REVIEWS=""; return 0; }
  if [ -n "${_PROOF_HELD_PLAN:-}" ] && [ "$_PROOF_HELD_PLAN" = "$1" ]; then _PROOF_REVIEWS="$_PROOF_HELD_REVIEWS"; return 0; fi
  _proof_state_at "$1" || return 2
  [ "$_PROOF_REVIEWS_AT" = "$_PROOF_FACTS_KEY" ] && return
  _PROOF_REVIEWS="$(reader_filter "$1" proof,finding state '$1 == "proof" && $2 == "kind=review" && line_kv("question") != "" && (e = line_kv("evidence")) != "" {
    if ((i = line_kv("n") + 0) > at[e]) { at[e] = i; top[e] = ln + 1 }
    E[++ln] = e; L[ln] = "R\t" e "\t" line_kv("result") "\t" line_kv("head") "\t" (line_kv("bound") == 1); Q[ln] = line_kv("question") "\t" line_kv("from")
    n = split(line_kv("was"), m, ","); for (i = 1; i <= n; i++) { j = index(m[i], ":"); E[++ln] = substr(m[i], j + 1); L[ln] = "P\t" E[ln] "\t" substr(m[i], 1, j - 1) "\t" line_kv("question") }
    n = split(line_kv("moved"), m, ","); for (i = 1; i <= n; i++) { split(m[i], f, ":"); id = e "#" f[1]
      if (!(id in s)) { s[id] = 1; L[++ln] = "M\t" id "\t" f[2] "\t" f[3] "\t" f[4] } } }
    END { for (i = 1; i <= ln; i++) if ((i in E) && !(E[i] in at)) top[E[i]] = i
      for (i = 1; i <= ln; i++) print L[i] ((i in Q) ? "\t" (top[E[i]] == i) "\t" Q[i] : (i in E) ? "\t-\t" (top[E[i]] == i) : "") }')" || return 2
  _PROOF_REVIEWS_AT="$_PROOF_FACTS_KEY"
}

# _proof_findings_hold <plan> -> 0 with the fold and findings held in this shell, across reads that write no event.
_proof_findings_hold() {
  _PROOF_HELD_PLAN=""; _PROOF_HELD_FINDINGS=""; _PROOF_HELD_FACTS=""
  [ -n "${1:-}" ] || return 0
  _proof_findings_load "$1" && _proof_reviews_load "$1" || return 2
  _PROOF_HELD_FINDINGS="$_PROOF_FINDINGS"; _PROOF_HELD_REVIEWS="$_PROOF_REVIEWS"; _PROOF_HELD_FACTS="$_PROOF_FACTS"; _PROOF_HELD_PLAN="$1"
  _PROOF_HELD_FACTS_FILE=""; ! _proof_held_dir || _PROOF_HELD_FACTS_FILE="$_PROOF_HELD_FOLD"
}
_PROOF_HELD_FACTS_FILE=""
_proof_held_facts_at() {
  _proof_dry_step
  [ -n "${_PROOF_HELD_PLAN:-}" ] && [ "$_PROOF_HELD_PLAN" = "${1:-}" ] && [ -z "${_PROOF_PENDING:-}$_PROOF_DRY$_PROOF_DRY_BAD" ] || return 1
  _PROOF_FACTS_FILE="${_PROOF_HELD_FACTS_FILE:-}"; _PROOF_FACTS_TEXT=""
  if [ -n "$_PROOF_FACTS_FILE" ]; then READER_HELD_FILE="$_PROOF_FACTS_FILE" READER_HELD_KEY="$_PROOF_FACTS_KEY"
  else _PROOF_FACTS_TEXT="${_PROOF_HELD_FACTS:-}"; fi
}

# The run's place, asked at session start and by every hook under a deadline: proof_step_held answers it, with the
# order and sessions answers, from the run's facts, and keeps it in this shell for their key.
_PROOF_PLACE_MEMO_KEY=""; _PROOF_PLACE_MEMO=""
proof_step_held() {  # <plan> -> n=<step> when one stands, state=open|delivered|abandoned, approved=1|0; exit 2, one line on stderr, when the fold fails
  local plan="${1:-}" got rc=0 IFS=$' \t\n'
  _PROOF_PLACE=""; _PROOF_PLACE_ORDER=""; _PROOF_PLACE_SESSIONS=""
  [ -f "$plan" ] || return 0
  _proof_reader_load || { printf 'proof_step_held: %s, so the place of %s is not read\n' "$(bionic_unloaded lib/reader.sh)" "$plan" >&2; return 2; }
  ! _proof_dry_refused || return 2
  _PROOF_PENDING="" proof_facts_at "$plan" || rc=$?
  if [ "$rc" -eq 0 ] && [ -n "$_PROOF_FACTS_KEY" ] && [ "$_PROOF_PLACE_MEMO_KEY" = "$_PROOF_FACTS_KEY|$_PROOF_DRY" ]; then
    _proof_place_split "$_PROOF_PLACE_MEMO"; printf '%s\n' "$_PROOF_PLACE"; return 0
  fi
  [ "$rc" -ne 0 ] || _proof_fold_now || rc=2
  if [ "$rc" -eq 0 ]; then
    reader_v_step "$plan"; got="$READER_STEP"$'\n'approved=1
    reader_v_approved "$plan" step3 || got="${got%1}0"
    got="$got"$'\n'"$( reader_facts() { printf '%s' "$READER_FOLD"; }
      o="$(reader_q_order "$plan")" && s="$(reader_q_sessions "$plan")" || exit
      IFS=$'\n'; set -f   # one pass of a builtin over each list: a pattern substitution over it grows with the cube of its lines on bash 3.2
      [ -z "$o" ] || printf 'order.%s\n' $o; [ -z "$s" ] || printf 'sessions.%s\n' $s )" || rc=$?
  fi
  if [ "$rc" -ne 0 ]; then
    printf 'proof_step_held: lib/reader.sh exited %s reading the place of %s; nothing is kept\n' "$rc" "$plan" >&2; return 2
  fi
  [ -z "$_PROOF_FACTS_KEY" ] || { _PROOF_PLACE_MEMO_KEY="$_PROOF_FACTS_KEY|$_PROOF_DRY"; _PROOF_PLACE_MEMO="$got"; }
  _proof_place_split "$got"; printf '%s\n' "$_PROOF_PLACE"
}
_proof_place_split() {  # <held lines> -> _PROOF_PLACE, the place's lines, _PROOF_PLACE_ORDER and _PROOF_PLACE_SESSIONS, unled
  local l p="" o="" s=""
  while IFS= read -r l; do
    case "$l" in
      order.*) o="$o${l#order.}"$'\n' ;;
      sessions.*) s="$s${l#sessions.}"$'\n' ;;
      ?*) p="$p$l"$'\n' ;;
    esac
  done <<PROOF_HELD
$1
PROOF_HELD
  _PROOF_PLACE="${p%$'\n'}"; _PROOF_PLACE_ORDER="${o%$'\n'}"; _PROOF_PLACE_SESSIONS="${s%$'\n'}"
}
proof_order_held() {  # <plan> -> the reader's order answer for the run, from its held place; exits as proof_step_held's
  proof_step_held "${1:-}" >/dev/null || return
  [ -z "$_PROOF_PLACE_ORDER" ] || printf '%s\n' "$_PROOF_PLACE_ORDER"
}
proof_sessions_held() {  # <plan> -> the reader's sessions answer for the run, from its held place; exits as proof_step_held's
  proof_step_held "${1:-}" >/dev/null || return
  [ -z "$_PROOF_PLACE_SESSIONS" ] || printf '%s\n' "$_PROOF_PLACE_SESSIONS"
}

_proof_ask() {  # <plan> <reader question's function> [args] -> its answer and exit, over the run's facts
  local plan="$1"; shift
  proof_facts_at "$plan" || return
  _proof_reader_load || return 1
  # Read from the run's lines, so no fold is loaded.
  [ "$1" != reader_ask_rounds ] || { "$@"; return; }
  _proof_fold_now || return 2
  case "$1" in
    reader_q_step) reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
    reader_q_approved) reader_v_approved "$2" "${3:-}"; return ;;
  esac
  ( reader_facts() { printf '%s' "$READER_FOLD"; }
    "$@" )
}

# proof_fact_awk -> awk `proof_fact()`, `proof_take` of a proof event, `proof_fact_line()`, its `proved:` line, and
# `proof_waiver()`, the question a waiver at a well-formed commit answers.
proof_fact_awk() {
  _proof_reader_load
  printf '%s' "$_READER_AWK$_PROOF_TAKE_AWK"'
    function proof_fact(   f, i, m) {
      split("", f); if (ev() == "proof") for (m = i = NF; i >= 2; i--) f[i] = $i
      return proof_take(f, m)
    }
    function proof_waiver(   h) {
      if (ev() != "waiver") return ""
      h = line_kv("head"); return (h ~ /^[0-9a-f]+$/ && length(h) >= 7 && length(h) <= 40) ? line_kv("question") : ""
    }
    function proof_fact_line(   l) {
      l = "proved: kind=" line_kv("kind") " head=" PROOF_HEAD " at=" line_kv("at") " evidence=" PROOF_EVIDENCE
      if (PROOF_QUESTION != "") l = l " question=" PROOF_QUESTION " reader=" PROOF_READER " result=" PROOF_RESULT " scope=" PROOF_SCOPE
      else if (PROOF_RESULT != "") l = l " result=" PROOF_RESULT
      if (PROOF_OWED != "") l = l " owed=" PROOF_OWED
      if (line_kv("run") != "") l = l " run=" line_kv("run") " head=" PROOF_HEAD " rc=" line_kv("rc")
      return l
    }
  '
}

# proof_run_plan <plan> -> the plan whose run holds <plan>'s proofs: a copy `<plan>.<verb>.<pid>` reads as its plan.
proof_run_plan() {
  local plan="${1:-}" o
  case "${plan##*/}" in
    *.plan.md.*) o="${plan%%.plan.md.*}.plan.md"; [ ! -f "$o" ] || plan="$o" ;;
  esac
  printf '%s' "$plan"
}

# proof_lines <plan> -> each standing proof as a `proved:` line, a pending proof last; 2 unreadable.
proof_lines() {
  local plan
  plan="$(proof_run_plan "${1:-}")"
  _proof_held_facts_at "$plan" || proof_facts_at "$plan" || return 2
  _proof_derive proof_lines "$plan" _proof_facts_proofs
}
proof_fact_lines() {
  awk 'index($0, "run/v1|ev=proof|") == 1' "$@" | awk -F'|' "$(proof_fact_awk)"'proof_fact() { print proof_fact_line() }'
}
_proof_facts_proofs() {
  if [ -n "$_PROOF_FACTS_FILE" ]; then proof_fact_lines "$_PROOF_FACTS_FILE"
  elif [ -n "$_PROOF_FACTS_TEXT" ]; then printf '%s' "$_PROOF_FACTS_TEXT" | proof_fact_lines; fi
}

# proof_run_owed <plan> <repo> -> `<id><TAB><kind><TAB><record>` per row whose proof a review reading the run
# (lib/plan-read.sh `reads_run`) waits on and no proof of the run names: each open walk row (`plan_walk_rows`), <kind>
# walk. A walk row is owed whatever `walk:` reads, since it lands only on its proof; no row is a whole run's.
# A walk proof names a row when its evidence is a record the row's artifact or Files cell names, both read as one path
# (lib/root.sh `docs_path`). <record> is the row's artifact cell, else its first Files entry, docs-relative when it
# lies under the docs root, else `-`. A landed row owes nothing, its landing refused without the proof; nor does a row
# the person dropped. 0 with one or more owed, 1 none, 2 unreadable.
proof_run_owed() {
  local plan="${1:-}" repo="${2:-}" ids rows pl id kind=walk st files art e rec got docs proved=$'\n' out=""
  bionic_need plan-read.sh plan_walk_rows && bionic_need units.sh units_rows && bionic_need root.sh docs_path && bionic_need roots.sh docs_root || return 2
  docs="$(docs_root "$repo")" || return 2
  ids="$(plan_walk_rows "$plan")"; case $? in 0|1) : ;; *) return 2 ;; esac
  rows="$(units_rows "$plan")" && pl="$(proof_lines "$plan")" || return 2
  while IFS= read -r e; do
    [ -n "$e" ] && proved="$proved$(docs_path "$repo" "$e")"$'\n'
  done <<< "$(printf '%s\n' "$pl" | awk "$(proof_awk)"'proof_fields($0) && PROOF_KIND == "walk" { print PROOF_EVIDENCE }')"
  for id in $ids; do
    st="$(printf '%s\n' "$rows" | awk -F'\t' -v id="$id" '$1 == id { print $10; exit }')"
    case "$st" in landed|dropped) continue ;; esac
    files="$(printf '%s\n' "$rows" | awk -F'\t' -v id="$id" '$1 == id { print $9; exit }')"
    art="$(plan_read_row "$plan" Tasks id "$id" 2>/dev/null | sed -n 's/^artifact=//p')"
    got=""; rec=""
    while IFS= read -r e; do
      e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"; e="${e#!}"; e="${e#./}"
      case "$e" in *[A-Za-z0-9]*) : ;; *) continue ;; esac
      [ -n "$rec" ] || { rec="$(docs_path "$repo" "$e")"; rec="${rec#"$docs"/}"; }
      case "$proved" in *$'\n'"$(docs_path "$repo" "$e")"$'\n'*) got=1; break ;; esac
    done <<< "$(printf '%s,%s\n' "$art" "$files" | tr ',' '\n')"
    [ -n "$got" ] || out="$out$id"$'\t'"$kind"$'\t'"${rec:--}"$'\n'
  done
  [ -n "$out" ] || return 1
  printf '%s' "$out"
}

proof_last() {
  _proof_last_read "$1" "$2" head "${3:-}"
}

# proof_last_line <plan> <kind> [<question>] -> that proof's line whole, for a refusal to quote.
proof_last_line() {
  _proof_last_read "$1" "$2" line "${3:-}"
}

# proof_chain_head <plan> <question> -> `<head> proof` or `<head> waiver <at>`, the later of the question's last two links.
proof_chain_head() {
  [ -f "${1:-}" ] && [ -n "${2:-}" ] || return 0
  _proof_index "$1" || return 2
  ! _proof_index_find H$'\037'"$2" || printf '%s\n' "$_PROOF_HIT"
}

proof_floor_absent() {
  [ -f "${1:-}" ] && _proof_index "$1" && { _proof_index_find L$'\037'regression$'\037' || _proof_index_find G$'\037'whole; } && return 1
  printf '%s' 'no regression proof on this plan yet'
}

# _proof_last_read <plan> <kind> <head|line|owed|evidence> [<question>] -> that field of the newest proof; 2
# unreadable, which is not no proof.
_proof_last_read() {
  local plan="$1" kind="$2" what="$3" q="${4:-}" h o e l
  declare -F alias_read >/dev/null 2>&1 && { alias_read kind "$kind" 2>/dev/null; kind="$ALIAS_TOKEN"; }
  [ -f "$plan" ] || return 0
  _proof_index "$plan" || return 2
  _proof_index_find L$'\037'"$kind"$'\037'"$q" || return 0
  IFS=$'\037' read -r h o e l <<PROOF_HIT
$_PROOF_HIT
PROOF_HIT
  case "$what" in line) h="$l" ;; owed) h="${h:+$o}" ;; evidence) h="${h:+$e}" ;; esac
  [ -z "$h" ] || printf '%s\n' "$h"
}

# _proof_index <plan> -> 0 with _PROOF_INDEX, made once per facts key, entries' fields after \037: `L kind question`
# the newest proof's head, owed=, evidence= and line; `C head` the newest check there, its place, 1 for a fail, its
# evidence; `H question` its chain's last link; `A key` the newest approval's head; `P` the newest step
# key's sum; `W` a waiver is newer than a reading of its question; `V` each waived criterion and when; `G ground` a
# result released over, until a newer one of its kind: version, words, reason, name.
_PROOF_INDEX=""; _PROOF_HIT=""
_proof_index() {
  proof_facts_at "$1" || return 2
  _PROOF_INDEX=$'\n'"$(_proof_derive proof_index "$1" _proof_index_made)"$'\n' || return 2
}
_proof_index_made() {
  _proof_reader_load
  _proof_facts_awk -F'|' "$(proof_fact_awk)$_READER_WHOLE_AWK"'
    BEGIN { S = "\037" }
    whole_result() { delete G["whole"] }
    proof_fact() {
      if (PROOF_KIND == "timed") delete G["timed"]; else delete G[PROOF_KIND ":" PROOF_QUESTION]
      n++; v = PROOF_HEAD S PROOF_OWED S PROOF_EVIDENCE S proof_fact_line(); L[PROOF_KIND S] = v
      if (PROOF_QUESTION != "") L[PROOF_KIND S PROOF_QUESTION] = v
      if (PROOF_KIND == "check") C[PROOF_HEAD] = n S (PROOF_RESULT == "fail") S PROOF_EVIDENCE
      if (PROOF_KIND == "review" && PROOF_QUESTION != "") {
        H[PROOF_QUESTION] = PROOF_HEAD " proof"; of[PROOF_EVIDENCE] = PROOF_QUESTION; at[PROOF_EVIDENCE] = NR }
      next
    }
    ev() == "decision" && line_kv("verb") == "put" { for (k = 1; (v = line_kv("over" k)) != ""; k++) { g = substr(v, 1, index(v " ", " ") - 1); O[line_kv("d"), g] = substr(v, length(g) + 2) } }
    ev() == "waiver" && (g = line_kv("ground")) != "" { G[g] = line_kv("head") S O[line_kv("via"), g] S line_kv("why") S line_kv("by") }
    (q = proof_waiver()) != "" { H[q] = line_kv("head") " waiver " line_kv("at"); w[q] = NR; next }
    ev() == "waiver" && line_kv("ac") != "" { crit = crit " " line_kv("ac") " " ((v = line_kv("at")) == "" ? "-" : v) }
    ev() == "approval" { ak = line_kv("key"); A[ak] = line_kv("head"); if (ak ~ /^step[0-3]$/ && ak >= am) { am = ak; as = line_kv("sum") } }
    END { for (k in L) print "L" S k S L[k]; for (k in C) print "C" S k S C[k]; for (k in H) print "H" S k S H[k]; for (k in A) print "A" S k S A[k]; for (k in G) print "G" S k S G[k]; if (as != "") print "P" S as
      for (e in at) if (w[of[e]] > at[e]) wv = 1
      if (wv) print "W" S 1; if (crit != "") print "V" S crit }'
}
_proof_index_find() {  # <entry> -> 0 with _PROOF_HIT the fields of that entry of _PROOF_INDEX; 1, it empty, when it holds none
  local i="${_PROOF_INDEX#*$'\n'"$1"$'\037'}"
  _PROOF_HIT=""; [ "$i" != "$_PROOF_INDEX" ] || return 1
  _PROOF_HIT="${i%%$'\n'*}"
}
# proof_over <plan> <ground> <head> -> 0 when the person released over that result of `release_grounds`, at <head> or a version
# only prose follows; a review's stands with its chain. PROOF_OVER is the index's `G` fields; 1 not, 2 unread.
proof_over() {
  # A caller's IFS reaches here.
  local IFS=$' \t\n'
  PROOF_OVER=""; _proof_index "$1" || return 2
  _proof_index_find G$'\037'"$2" || return 1
  PROOF_OVER="$_PROOF_HIT"
  case "$2:$_PROOF_HIT" in review:*|"$2:$3"$'\037'*) return 0 ;; esac
  proof_prose_past "$1" "${_PROOF_HIT%%$'\037'*}" "$3"
}
# release_over <plan> <head> -> `- Released over: <result> — <reason>` per bad result a release there goes over; 1 none, 2 unread.
release_over() {
  local q x out="" IFS=$' \t\n'
  for q in whole timed $PROOF_QUESTIONS; do
    case "$q" in whole|timed) ;; *) q="review:$q" ;; esac
    proof_over "$1" "$q" "$2"; case $? in 0) ;; 2) return 2 ;; *) continue ;; esac
    IFS=$'\037' read -r _ q x _ <<< "$PROOF_OVER"
    out="$out- Released over: $q — $x"$'\n'
  done
  [ -n "$out" ] && printf '%s' "$out"
}

# proof_pass_conflict <plan> <record path> <head> -> `head <h>` when the path's newest reading stands at another head
# <h>, else `settled <head>` when a finding event names it.
proof_pass_conflict() {
  local ev pl
  [ -f "$1" ] || return 0
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  pl="$(proof_lines "$1")" || return 2
  { printf '%s\n\034\n' "$ev"; [ -z "$pl" ] || printf '%s\n' "$pl"; } | awk -v rec="$2" -v head="$3" "$(proof_awk)$(proof_bind_awk)"'
    $0 == "\034" { proofs = 1; next }
    !proofs { if (proof_binds($0, rec)) child = 1; next }
    proof_fields($0) && PROOF_QUESTION != "" { if (PROOF_EVIDENCE == rec) other = PROOF_HEAD }
    END { if (other != "" && other != head) print "head " other; else if (child) print "settled " head }'
}

# proof_readings_derived <plan> [<tree>] -> `reader_q_reviews`' lines, `result=` as the calls on its causes stand now, `fix=`
# those to fix, `unweighed=` those with no call, `@` before one asked. 2 unread.
proof_readings_derived() {
  # What the gate is handed is part of its verdict, so it is read from the log.
  local _PROOF_FRESH=1 h="${1%/*}" tree="${2:-}"
  [ -f "${1:-}" ] || return 0
  [ "$h" != "$1" ] || h=.
  [ -n "$tree" ] || tree="$(git -C "$h" rev-parse --show-toplevel 2>/dev/null)"
  _proof_tree_key "$1" "$tree" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_readings_derived "$_PROOF_TREE_KEY" _proof_readings_made "$1" "$tree"
}
_proof_readings_made() {
  local plan="$1" tree="$2" droot="" fixed="" all l e r h a p at="" got="" i=0 nl=$'\n' tab=$'\t'
  local -a of=() fs=()
  all="$(_proof_ask "$plan" reader_q_reviews "$plan")" || return 2
  case "$all" in *"|ev=proof|"*) ;; *) [ -z "$all" ] || printf '%s\n' "$all"; return 0 ;; esac
  _proof_calls_load "$plan" "$tree" || return 2
  if [ -n "$tree" ]; then
    _proof_roots_load; droot="$(docs_root "$tree" 2>/dev/null)"
    fixed="$(proof_fixed "$plan" "$tree")" || return 2
  fi
  # A pass is read only where an event calls a cause of it. A record read at two heads is named by a second spelling.
  while IFS= read -r l; do
    i=$((i + 1)); case "$l" in *"|ev=proof|"*) ;; *) continue ;; esac
    line_field_v e "$l" evidence; line_field_v r "$l" result; line_field_v h "$l" head; line_field_v a "$l" from
    [ -n "$droot" ] && [ -n "$e" ] && [ -f "$droot/$e" ] || continue
    [ "$r" != pass ] || case "$nl$fixed$nl$_PROOF_CALLS" in *"$nl$e#"*) ;; *) continue ;; esac
    p="$droot/$e"; while case "$nl$at" in *"$nl$p$tab"*) ;; *) false ;; esac; do p="$droot/.${p#"$droot"}"; done
    at="$at$p$tab$h$tab$a$nl"; fs+=("$p"); of[i]="$p"
  done <<< "$all"
  [ "${#fs[@]}" -eq 0 ] || got="$(PROOF_AT="$at" proof_findings_each "${fs[@]}")"
  i=0
  while IFS= read -r l; do
    i=$((i + 1)); p="${of[i]:-}"
    if [ -n "$p" ] && _proof_findings_of "$got" "$p"; then
      line_field_v e "$l" evidence; line_field_v r "$l" result
      _proof_reading_result_var "$e" "$r" "$fixed"
      [ "$r" != pass ] || [ "$PROOF_DERIVED" = fail ] || { PROOF_DERIVED=pass; PROOF_UNWEIGHED=""; }
      l="${l/|result=$r/|result=$PROOF_DERIVED}${PROOF_FIX:+|fix=$PROOF_FIX}${PROOF_UNWEIGHED:+|unweighed=$PROOF_UNWEIGHED}"
    fi
    printf '%s\n' "$l"
  done <<< "$all"
}

_proof_roots_load() { bionic_need roots.sh docs_root; bionic_need roots.sh config_value; return 0; }

_proof_prose_load() { bionic_need prose.sh prose_path; bionic_need prose.sh prose_list; return 0; }

# proof_state <plan> <tree> -> whether the last regression proof stands at the working head (`proof_branch_head`):
#
#     covered<TAB><head>       `proof_head_state` reads the working head proved
#     owed<TAB><suites>        the suites the whole run in its history left red
#     uncovered<TAB><reason>   anything else, the question that could not be answered too: uncovered is the safe direction
proof_state() {
  local plan="$1" tree="$2" c wb st
  st="$(proof_floor_absent "$plan")" && { printf 'uncovered\t%s\n' "$st"; return 0; }
  _proof_run_load
  wb="$(plan_working_branch "$plan")"
  [ -n "$wb" ] || { printf 'uncovered\tthe plan names no working-branch\n'; return 0; }
  c="$(proof_branch_head "$plan" "$tree")" \
    || { printf 'uncovered\tthe working branch %s names no commit here\n' "$wb"; return 0; }
  st="$(_proof_head_judged "$plan" "$tree" "$c")"
  case "$st" in
    proved) printf 'covered\t%s\n' "$c" ;;
    owed" "?*) printf 'owed\t%s\n' "${st#owed }" ;;
    *) printf 'uncovered\t%s\n' "${st#unproved }" ;;
  esac
}

# proof_head <plan> <tree> [<head>] -> what proves <head> (the working head when none), one item a line, oldest first:
#
#     whole <F> rc=<rc|-> owed=<suites|->        each whole run whose head is in <head>'s history
#     run <head> rc=<rc> [answers=] [why=] [reason=]   each whole run at a head in that history: a run line
#                                                 naming what it answers or the person's reason
#     landing <commit> row=<id|-> suites=<a,b|-> <prose|release|code>
#                                                 each first-parent commit past the last whole run (`_proof_past_f`)
#     state <proof_head_state's answer>           last
#
# Exit 0 when proved, 1 otherwise, 2 when the plan or its facts cannot be read. Every reader of whether a head is
# proved reads `proof_stands`, and the landings listed are those past the run it names, so the list and the state
# come from one judge.
proof_head() {
  local plan="${1:-}" tree="${2:-}" c="" facts st rc f n
  [ -f "$plan" ] || { printf 'proof_head: %s is not a plan file\n' "$plan" >&2; return 2; }
  if [ -n "${3:-}" ]; then c="$(git -C "$tree" rev-parse --verify -q "${3}^{commit}" 2>/dev/null)" || c=""
  else c="$(proof_branch_head "$plan" "$tree")" || c=""; fi
  facts="$(_proof_ask "$plan" reader_facts "$plan")" || { printf 'proof_head: %s\n' "$(bionic_unread "the facts of $plan")" >&2; return 2; }
  if [ -n "$c" ]; then
    printf '%s\n' "$facts" | awk -F'|' "$(proof_fact_awk)"'
      function ph_kv(k) { return line_kv(k) == "" ? "" : " " k "=" line_kv(k) }
      proof_fact() && PROOF_KIND == "regression" { r = line_kv("rc"); printf "%s\twhole\trc=%s owed=%s\n", PROOF_HEAD, (r == "" ? "-" : r), (PROOF_OWED == "" ? "-" : PROOF_OWED) }
      ev() == "run" && line_kv("head") != "" && line_kv("answers") line_kv("reason") != "" { printf "%s\trun\trc=%s%s%s%s\n", line_kv("head"), line_kv("rc"), ph_kv("answers"), ph_kv("why"), ph_kv("reason") }' \
      | while IFS=$'\t' read -r f w s; do
          git -C "$tree" merge-base --is-ancestor "$f" "$c" 2>/dev/null && printf '%s %s %s\n' "$w" "$f" "$s"
        done
  fi
  st="$(proof_head_state "$plan" "$tree" "$c")"; rc=$?
  [ "$rc" -le 1 ] || return "$rc"
  [ -z "$c" ] || IFS=$'\t' read -r _ f n _ <<< "$(proof_stands "$plan" "$tree" "$c" 2>/dev/null)"
  case "${n:-0}" in 0|-) : ;; *) _proof_past_f "$plan" "$tree" "$f" "$c" list ;; esac
  printf 'state %s\n' "$st"
  return "$rc"
}

# proof_head_state <plan> <tree> [<head>] -> the state of <head> (the working head when none), one line: `proved`
# (`_proof_past_f` holds past the last whole run), `owed <suites>` (a red the whole run left, which only a later whole
# run closes) or `unproved <reason>`. Exit 0 proved, 1 otherwise, 2 no plan.
proof_head_state() {
  local plan="${1:-}" tree="${2:-}" c="${3:-}" st
  [ -f "$plan" ] || { printf 'proof_head_state: %s is not a plan file\n' "$plan" >&2; return 2; }
  st="$(proof_floor_absent "$plan")" && { printf 'unproved %s\n' "$st"; return 1; }
  [ -n "$c" ] || c="$(proof_branch_head "$plan" "$tree")" \
    || { printf 'unproved the working branch names no commit here\n'; return 1; }
  _proof_head_judged "$plan" "$tree" "$c" || return 1
}
# _proof_head_judged <plan> <tree> <commit> -> `proof_head_state`'s answer, `proof_stands` in its words: covered is
# proved, red is owed, uncovered and none are unproved, naming the first commit of code or the run off the history.
# Exit 0 proved, 1 otherwise, 3 when the judge gave no answer, which every reader takes as unproven. The tick and the
# sitrep reach it through `facts_state` under a ceiling of program starts, so a held command keeps one answer.
_proof_head_judged() {
  local st
  _proof_tree_key "$1" "$2" "$3" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  st="$(_proof_derive _proof_head_judged "$_PROOF_TREE_KEY" _proof_head_made "$@" 2>/dev/null)"
  case "$st" in
    proved) printf 'proved\n'; return 0 ;;
    owed" "?*|unproved" "?*) printf '%s\n' "$st"; return 1 ;;
  esac
  printf 'unproved the judge gave no answer at %.12s\n' "$3"; return 3
}
_proof_head_made() {
  local st f d why
  IFS=$'\t' read -r st f _ d <<< "$(proof_stands "$1" "$2" "$3")"
  case "$st" in
    covered) printf 'proved\n' ;;
    red) printf 'owed %s\n' "$d" ;;
    uncovered) why="$(_proof_past_f "$1" "$2" "$f" "$3")" && why=""
      printf 'unproved %s\n' "${why:-$(bionic_unread "the commits since ${f:0:12}")}" ;;
    none) if [ "$d" = absent ]; then printf 'unproved no whole run is in the history of %.12s\n' "$3"
      else printf 'unproved the last whole run read %.12s, which is not in the history of %.12s\n' "$f" "$3"; fi ;;
    *) return 2 ;;
  esac
}

# proof_branch_head <plan> <tree> -> the 40-hex commit `refs/heads/<branch>` names for the plan's working branch;
# exit 1 when none. The judge's one reading of the head, never a checkout's.
proof_branch_head() {
  local wb
  _proof_run_load
  wb="$(plan_working_branch "${1:-}")"
  [ -n "$wb" ] || return 1
  git -C "${2:-.}" rev-parse --verify -q "refs/heads/${wb}^{commit}" 2>/dev/null
}

# proof_stands <plan> <tree> [<head>] -> `<state>\t<F>\t<n>\t<detail>`, no field empty: F the newest regression proof
# on the head's first-parent chain, <n> commits past it; red (owed still open), covered by `_proof_past_f`
# (`moved-no-code`, `-`) or a release over the red run at F (`ruled`), uncovered (the commits left) or none
# (`failed`, `passed`, `absent`). 2 unreadable.
proof_stands() {
  local h="${3:-}"
  [ -n "$h" ] || h="$(proof_branch_head "$1" "$2" 2>/dev/null)" || h=""
  _proof_tree_key "$1" "$2" "$h" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_stands "$_PROOF_TREE_KEY" _proof_stands_made "$1" "$2" "$h"
}
# _proof_whole_runs <plan> -> `<head>\t<owed | ->` per whole run's proof, newest first, no inherited red owed; 2
# unreadable. The follower writes that proof line and no verdict per file, so a whole run's result is read from it alone.
_proof_whole_runs() {
  local pl inh
  pl="$(proof_lines "$1")" && inh="$(proof_inherited "$1")" || return 2
  printf '%s\n' "$pl" | PROOF_I=",$inh," awk "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "regression" {
      o = ""; m = split(PROOF_OWED, w, ",")
      for (i = 1; i <= m; i++) if (w[i] != "" && !index(ENVIRON["PROOF_I"], "," w[i] ",")) o = o (o == "" ? "" : ",") w[i]
      r[++k] = PROOF_HEAD "\t" (o == "" ? "-" : o) }
    END { for (i = k; i >= 1; i--) print r[i] }'
}
_proof_stands_made() {
  local plan="$1" tree="$2" c="" runs f o fc n=-1 newest="" newest_owed="" walk x
  [ -z "${3:-}" ] || c="$(git -C "$tree" rev-parse --verify -q "${3}^{commit}" 2>/dev/null)" || c=""
  runs="$(_proof_whole_runs "$plan")" || return 2
  if [ -n "$c" ] && proof_over "$plan" whole "$c"; then
    f="${PROOF_OVER%%$'\037'*}"; n="$(git -C "$tree" rev-list --first-parent --count "$f..$c" 2>/dev/null)" || return 2
    printf 'covered\t%s\t%s\truled\n' "$f" "$n"; return 0
  fi
  while IFS=$'\t' read -r f o; do
    [ -n "$f" ] || continue
    [ "$o" != - ] || o=""
    fc="$(git -C "$tree" rev-parse --verify -q "${f}^{commit}" 2>/dev/null)" || fc=""
    [ -n "$newest" ] || { newest="${fc:-$f}"; newest_owed="$o"; }
    [ -n "$fc" ] && [ -n "$c" ] || continue
    n="$(git -C "$tree" rev-list --first-parent --count "$fc..$c" 2>/dev/null)" || { n=-1; continue; }
    [ "$(git -C "$tree" rev-list --first-parent --skip="$n" --max-count=1 "$c" 2>/dev/null)" = "$fc" ] && break
    n=-1
  done <<PROOF_STANDS_RUNS
$runs
PROOF_STANDS_RUNS
  if [ "$n" = -1 ]; then
    x=absent
    [ -z "$newest" ] || { x=passed; [ -z "$newest_owed" ] || x=failed; }
    printf 'none\t%s\t-\t%s\n' "${newest:--}" "$x"; return 0
  fi
  [ -z "$o" ] || { printf 'red\t%s\t%s\t%s\n' "$fc" "$n" "$o"; return 0; }
  [ "$n" != 0 ] || { printf 'covered\t%s\t0\t-\n' "$fc"; return 0; }
  walk="$(_proof_past_f "$plan" "$tree" "$fc" "$c" list)" || walk=""
  printf '%s\n' "$walk" | awk -v f="$fc" -v n="$n" '
    $1 == "landing" { k++; s = $NF; if (s != "prose" && s != "release") u = u (u == "" ? "" : ",") $2 }
    END {
      if (k != n) printf "uncovered\t%s\t%s\t-\n", f, n
      else if (u != "") printf "uncovered\t%s\t%s\t%s\n", f, n, u
      else printf "covered\t%s\t%s\tmoved-no-code\n", f, n }'
}

# proof_covered <plan> <tree> <commit> -> 0 when `proof_stands` reads <commit> covered: a whole run's proof stands at it,
# or only prose and the release's documents landed past it. PROOF_STOOD: the line read, empty when unreadable.
proof_covered() {
  PROOF_STOOD="$(proof_stands "$1" "$2" "$3" 2>/dev/null)" || PROOF_STOOD=""
  [ "${PROOF_STOOD%%$'\t'*}" = covered ]
}

# proof_whole_text <plan> <tree> [<head>] -> `proof_stands` in words: the run at the head with its count, or the one
# in its place, each red it left `not since`.
proof_whole_text() {
  local h="${3:-}"
  [ -n "$h" ] || h="$(proof_branch_head "$1" "$2" 2>/dev/null)" || h=""
  _proof_tree_key "$1" "$2" "$h" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_whole_text "$_PROOF_TREE_KEY" _proof_whole_made "$1" "$2" "$h"
}
_proof_whole_made() {
  local st f n d l k names x rest ev cnt
  rest="$(proof_stands "$1" "$2" "${3:-}")"
  st="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"; f="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"
  n="${rest%%$'\t'*}"; d="${rest#*$'\t'}"
  if [ "$n" = 1 ]; then l='1 landing'; else l="$n landings"; fi
  case "$st" in
    covered|red)
      if [ "$d" = ruled ]; then
        proof_over "$1" whole "$3"; [ "$n" != 0 ] && l=", $l since" || l=""
        printf 'red at %.8s%s, released over by %s\n' "$f" "$l" "${PROOF_OVER##*$'\037'}"; return 0
      fi
      x="$(_proof_last_read "$1" regression head)"
      if [ -n "$x" ] && [ "${f#"$x"}" != "$f" ]; then
        ev="$(_proof_last_read "$1" regression evidence)"
      else
        ev="$(proof_lines "$1" | awk -v f="$f" "$(proof_awk)"'
          proof_fields($0) && PROOF_KIND == "regression" && PROOF_HEAD != "" && index(f, PROOF_HEAD) == 1 { e = PROOF_EVIDENCE }
          END { print e }')"
      fi
      _proof_roots_load
      case "$ev" in /*|'') : ;; *) ev="$(docs_root "$2" 2>/dev/null)/$ev" ;; esac
      cnt="$(proof_floor_owed "$ev" count)"
      [ -n "$cnt" ] || cnt='?/?'
      if [ "$n" = 0 ]; then
        [ "$st" = red ] || st=green
        printf '%s at %.8s, %s\n' "$st" "$f" "$cnt"; return 0
      fi
      [ "$st" = red ] || d=""
      printf '%s\n' "$d" | awk -F, -v h="${3:0:8}" -v f="${f:0:8}" -v cnt="$cnt" -v l="$l" '
        { for (i = 1; i <= NF; i++) if ($i != "") s = s (s == "" ? "; red there: " : "; ") $i " not since" }
        END { printf "no whole run at %s: in its place %s at %s, %s since%s\n", h, cnt, f, l, s }' ;;
    uncovered)
      x="${d//[!,]/}"; k=$((${#x} + 1)); names="${d:0:8}"; [ "$k" = 1 ] || names="$names and $((k - 1)) more"
      [ "$d" != - ] || { k='?'; names=unread; }
      printf '%s of %s not covered since green at %.8s: %s\n' "$k" "$l" "$f" "$names" ;;
    none)
      case "$d" in
        failed) printf "red at %.8s, not in this head's history\n" "$f" ;;
        passed) printf "no whole run in this head's history; the newest, at %.8s, passed\n" "$f" ;;
        *) printf 'none\n' ;;
      esac ;;
    *) printf '%s\n' "$(bionic_unread "the run's facts")" ;;
  esac
}

# proof_merge_ask <plan> <tree> <head> -> exit 0, printing the suite's state (and the judge's reason), when no whole
# run's proof stands at <head> (`_proof_head_judged`); 1 when one stands, or only prose and the release's documents
# landed past it; 2, printing the owed suites, when it is owed; 3 when the judge gave no answer.
proof_merge_ask() {
  local plan="$1" tree="$2" head="$3" st rc
  st="$(_proof_head_judged "$plan" "$tree" "$head")"; rc=$?
  case "$rc:$st" in
    0:*|1:unproved" "*) : ;;
    1:owed" "?*) printf '%s\n' "${st#owed }"; return 2 ;;
    *) return 3 ;;
  esac
  ! proof_covered "$plan" "$tree" "$(proof_part_base "$plan" "$tree" "$head")" || return 1
  case "$st" in
    unproved" "*) printf '%s; %s\n' "$(proof_whole_text "$plan" "$tree" "$head")" "${st#unproved }" ;;
    *) proof_whole_text "$plan" "$tree" "$head" ;;
  esac
}

# release_grounds <plan> <head> [<tree>] -> what holds a release at <head>, a commit in full: `<red|missing><TAB><name><TAB><words>`
# each, `whole`, `timed`, `range:<question>`, `review:<question>` or `cause`, one waiting on a call or its fix. A red is a
# result that failed, in words that name nothing that moves, off the list once released over (`proof_over`); missing is one
# still owed. Exit 0 some, 1 none, 2 unreadable. `facts_state` judges the whole run and the reviews, lib/follow.sh the timed
# files; a commit of prose or of the release's own documents owes the release check, asked apart.
release_grounds() {
  local t="${3:-}" fs st q k x s e w l id c red m rg bad="" out="" IFS=$' \t\n' nl=$'\n' tab=$'\t'
  [ -n "$t" ] || t="$(git -C "${1%/*}" rev-parse --show-toplevel 2>/dev/null)"
  fs="$(facts_state "$1" "$2")"; [ "$?" != 2 ] && st="$(proof_findings_standing "$1" "$t")" || return 2
  _proof_roots_load
  # The person's waiver of a question answers the calls made on its causes before it.
  case "$st" in *' unweighed "'*|*' asked "'*|*' fix "'*)
    bionic_need owed.sh owed_findings_said && st="$(owed_findings_said "$1" "$t")" && _proof_calls_load "$1" "$t" || return 2 ;;
  esac
  case "$nl$fs" in
    *"${nl}regression${tab}covered"*)
      if bionic_need follow.sh follow_timed_said; then
        out="$(follow_timed_said "$1" "$t" "$2" 2>/dev/null)"
        case "$out" in red*) ! proof_over "$1" timed "$2" || out="" ;; esac
      else out="missing${tab}timed$tab$(bionic_unread "the timed run's result")"; fi ;;
    *"${nl}regression$tab"*)
      k=""; ! bionic_need follow.sh follow_result || IFS=$tab read -r k l x <<< "$(follow_result "$1" "$2" 2>/dev/null)"
      [ "$x" != - ] || x="a file its log does not name"
      if [ "$k" = red ]; then out="red${tab}whole${tab}the whole run is red at ${2:0:8} on ${x//,/, } ($l)"
      else out="missing${tab}whole$tab$(_proof_follow_words "$1" "$t" "$2")"; fi ;;
  esac
  for q in $PROOF_QUESTIONS; do
    red=""; m=""; rg=""
    while IFS=$tab read -r k x _ _ s e w; do
      [ "$k $x" = "review $q" ] || continue
      [ "$s" != failing ] || bad="$bad $e#"
      case "$s:$w" in
        covered:*|uncovered:check) ;;
        uncovered:*) _proof_path_walk "$t" "${e%%..*}" "${e##*..}" && case "$_PROOF_WALK$nl" in *"${tab}0$nl"*) false ;; esac \
          || rg="no $q review has read ${e:0:8}..$(printf %.8s "${e##*..}") ($(_proof_last_read "$1" review evidence "$q"))" ;;
        failing:)
          while read -r id _ _ c x; do
            case "$c $id" in "unweighed $e#"*) m=unweighed ;; "asked $e#"*) m="${m:-asked}" ;; esac
            # A failing question found each cause called to fix, whichever of its readings raised it.
            [ "$c" = fix ] || continue
            finding_question k "$1" "${id%#*}" || [ "$?" = 1 ] || return 2
            [ "$k" = "$q" ] || continue
            bad="$bad ${id%#*}#"
            l="$(proof_finding_stated "$1" "$id")"; [ "$?" != 2 ] || return 2
            l="${l:-$x}"; l="${l%.}"
            case "; $red; " in *"; $l; "*) ;; *) red="$red${red:+; }$l" ;; esac
          done <<< "$st"
          red="${red:-it failed and names no cause to fix ($e)}" ;;
        absent:) m="${m:-absent}" ;;
        *) [ -n "$m" ] && [ "$w" = unconfirmed ] || m="$w" ;;
      esac
    done <<< "$fs"
    # A failing confirming read is the reading its older fixes waited on.
    [ -z "$red" ] || [ "$m" != unconfirmed ] || m=""
    out="$out${rg:+${nl}missing${tab}range:$q$tab$rg}${red:+${nl}red${tab}review:$q${tab}the $q review found: $red}"
    [ -z "$m" ] || out="$out${nl}missing${tab}review:$q$tab$(facts_failing_words "$m")"
  done
  # A clean later reading of a question is no call on its cause, and no fix of it.
  while read -r id _ _ c _; do
    case "$c" in
      unweighed) w="has no call yet: session-poker.sh finding-move $id fix|defer --why '<why>'" ;;
      asked) w="$nl$_PROOF_CALLS"; w="${w#*"$nl$id$tab"}"; w="waits on the person's answer to ${w%%"$tab"*}" ;;
      fix) case "$bad" in *" ${id%#*}#"*) continue ;; esac; w="is called to fix and no fix of it has landed" ;;
      *) continue ;;
    esac
    out="$out${nl}missing${tab}cause$tab$id $w"
  done <<< "$st"
  out="${out#"$nl"}"
  [ -n "$out" ] && printf '%s\n' "$out"
}
# proof_unproven <plan> <tree> <head> -> exit 0, printing why and what is next, when the whole run, a timed file, an unread
# range or a cause holds a release at <head> (`release_grounds`), or that cannot be read; 1 when none does. A question that failed or
# was never read is left to `release`, which names the act it waits on: the page puts its waiver beside the approval.
proof_unproven() {
  local g k n w u="" c=""
  g="$(release_grounds "$1" "$3" "$2" 2>/dev/null)" || {
    [ "$?" = 2 ] || return 1
    printf 'the version %.8s is not proven: %s; ask again\n' "$3" "$(bionic_unread "the run's facts")"; return 0; }
  while IFS=$'\t' read -r k n w; do
    case "$n" in
      whole|timed) [ "$k" != red ] || w="$w; fix what it names, and the next version is run"
        printf 'the version %.8s is not proven: %s\n' "$3" "$w"; return 0 ;;
      range:*) u="$u${u:+; }$w" ;;
      cause) c="$c${c:+; }$w" ;;
    esac
  done <<< "$g"
  [ -z "$u" ] || u="a change is unread: $u; its reviewer reads that range alone and adds it to the record"
  [ -n "$u$c" ] && printf '%s\n' "$u${u:+${c:+; }}$c"
}
# _proof_follow_words <plan> <tree> <head> -> the follower's state at <head> and the next step, in one line.
_proof_follow_words() {
  local s
  bionic_need follow.sh follow_state && bionic_need follow.sh follow_said || { bionic_unread "the follower's result"; return 0; }
  s="$(follow_state "$1" "$2" "$3" 2>/dev/null)"
  printf '%s; ' "$(follow_said "$1" "$2" 2>/dev/null)"
  case "$s" in
    running\ *) printf 'ask again when it has finished\n' ;;
    red\ *) printf 'fix what it names, and it runs the next version\n' ;;
    *) printf 'the next tick starts it once no agent that writes to this run is open and the machine is quiet; ask again once it has run\n' ;;
  esac
}

proof_owed_needs() {
  printf 'needs: the pass — a fix row for %s, then the follower'"'"'s green run of a version past it\n' "${1:-the red suites}"
}

# _proof_past_f <plan> <tree> <F> <head> [list] -> 0 when every first-parent commit F..<head> is excused (prose, or the
# release's own documents); 1 naming the first commit of code. A merge runs no test file, so a commit of code is covered
# only by a whole run at or past it. `list` prints each commit as `proof_head`'s `landing` line, its kind prose, release
# or code, exit 0.
_proof_past_f() {
  local plan="$1" tree="$2" from="$3" to="$4" only="${5:-}" walk rec recs
  walk="$(git -C "$tree" log --first-parent --reverse --format='W%x09%H%x09%T%x09%P' "$from..$to" 2>/dev/null)" || {
    printf 'git cannot list the commits from %.12s to %.12s' "$from" "$to"; return 1; }
  rec="$(proof_debt_record "$plan" "$tree" 2>/dev/null)" || rec=""
  recs="$(_proof_records "$tree" "$rec")"
  _proof_roots_load
  _proof_path_walk "$tree" "$from" "$to" || :
  printf '%s\n%s\n%s\n' "$walk" "$recs" "$_PROOF_WALK" | _proof_past_f_awk "${only:-all}"
}

# _proof_path_walk <tree> <from> <to> -> 0 with _PROOF_WALK a `C<TAB><commit><TAB><prose><TAB><release>` line per
# first-parent commit past <from>, oldest first; <release> 1 when each path is a release or prose path; 1 when git fails.
# _PROOF_WALK_HEADS: `<commit> <tree> <parent>…` for each.
_proof_path_walk() {
  local tree="$1" files f c="" prose=1 rel=1 plist
  _PROOF_WALK=""; _PROOF_WALK_HEADS=""
  _proof_prose_load
  plist="$(prose_list "$tree" 2>/dev/null)"
  files="$(git -C "$tree" log --reverse --first-parent -m --no-renames --name-only --format='%x01%H %T %P' "$2..$3" 2>/dev/null)" || return 1
  while IFS= read -r f; do
    case "$f" in
      '') continue ;;
      $'\001'*) [ -z "$c" ] || _PROOF_WALK="$_PROOF_WALK"$'\n'"C	$c	$prose	$rel"
        f="${f#?}"; _PROOF_WALK_HEADS="$_PROOF_WALK_HEADS"$'\n'"$f"; c="${f%% *}"; prose=1; rel=1; continue ;;
    esac
    [ "$rel" = 0 ] || _proof_release_path "$f" || prose_path "$f" "$plist" || rel=0
    [ "$prose" = 0 ] || prose_path "$f" "$plist" || prose=0
  done <<PROOF_PATH_WALK
$files
PROOF_PATH_WALK
  [ -z "$c" ] || _PROOF_WALK="$_PROOF_WALK"$'\n'"C	$c	$prose	$rel"
}

# _proof_past_f_awk <all|list> -> the fold `_proof_past_f` runs over its input on stdin.
_proof_past_f_awk() {
  PROOF_ONLY="$1" awk -F'\t' "$_PROOF_TEST_ID_AWK"'
    $1 == "W" { n++; wc[n] = $2; wt[n] = $3; np = split($4, p, " "); wp[n] = p[1]; wq[n] = (np > 1 ? p[2] : ""); tof[$2] = $3; next }
    $1 == "O" { if ($3 != "" && index($3, "—") != 1 && !(($2 SUBSEP $3) in oseen)) { oseen[$2, $3] = 1; orow[$2] = (($2 in orow) ? orow[$2] "," : "") $3 }
      if ($4 != "" && $4 != "-") osu[$2] = $4; next }
    $1 == "R" { if ($6 == "verdict") vs[$3] = vs[$3] "," $4; next }
    $1 == "C" { touched[$2] = 1; if ($3 != 1) nondoc[$2] = 1; if ($4 != 1) notrel[$2] = 1; next }
    END {
      for (i = 1; i <= n; i++) {
        c = wc[i]; xs = "code"
        if (!(c in touched) || !(c in nondoc)) xs = "prose"
        else if (!(c in notrel)) xs = "release"
        if (ENVIRON["PROOF_ONLY"] == "list") {
          su = (c in osu) ? osu[c] : substr(vs[c] (wq[i] != "" ? vs[wq[i]] : ""), 2)
          m = split(su, a, ","); ss = ""; split("", seen)
          for (x = 1; x <= m; x++) { s = test_id(a[x]); if (s != "" && s != "?" && !(s in seen)) { seen[s] = 1; ss = ss (ss == "" ? "" : ",") s } }
          print "landing " c " row=" ((c in orow) ? orow[c] : "-") " suites=" (ss == "" ? "-" : ss) " " xs; continue
        }
        if (xs != "code") continue
        print "commit " substr(c, 1, 12) " (" ((c in orow) ? "row " orow[c] : "no landing row") ") is not proved: it changes code past the last whole run"; exit 1
      }
    }'
}

_proof_run_load() { bionic_need run.sh plan_working_branch; return 0; }

proof_regression() {
  bionic_need run.sh plan_regression
  if [ "$(plan_regression "${1:-}")" = no ]; then printf 'no\n'; else printf 'yes\n'; fi
}

# facts_owed <rigor> <scale> [<tree>] [<plan>] -> one line per fact a run owes, the one dealing; exit 1 for an unknown
# rigor or scale:
#
#     floor                                          the full run, unless <plan> reads `regression: no`
#     review<TAB><question><TAB><role><TAB>piece     each question, for the role the rigor deals it
#     review<TAB><question><TAB><role><TAB>whole     one more per code question where the scale's cell is piece+whole
#     check                                          when <tree>'s config names a release-check: command
#     debt<TAB><suite><TAB><token>                   per debt the landing record owes (`proof_debts`)
#
facts_owed() {
  local owed r="" floor=1 dealing
  # The word is read through lib/run.sh `rigor_level`; without run.sh, as written.
  bionic_need run.sh rigor_level
  if ! declare -F rigor_level >/dev/null 2>&1; then
    r="${1:-}"
  else
    r="$(rigor_level "${1:-}" 2>/dev/null)" || r=""
  fi
  [ -z "${4:-}" ] || [ "$(proof_regression "$4")" != no ] || floor=0
  # The scale's cell (lib/scale.sh) says `piece` or `piece+whole`; without scale.sh a non-empty scale deals a piece.
  bionic_need scale.sh scale_cell
  if declare -F scale_cell >/dev/null 2>&1; then
    dealing="$(scale_cell "${2:-}" dealing 2>/dev/null)" || return 1
  else
    [ -n "${2:-}" ] || return 1
    dealing=piece
  fi
  owed="$(PROOF_D="$PROOF_DEALING" PROOF_Q="$PROOF_QUESTIONS" PROOF_C="$PROOF_CODE_QUESTIONS" awk -v r="$r" -v dealing="$dealing" -v floor="$floor" '
    BEGIN {
      n = split(ENVIRON["PROOF_D"], d, " ")
      for (i = 1; i <= n; i++) if (r != "" && index(d[i], r "=") == 1) roles = substr(d[i], length(r) + 2)
      if (roles == "") exit 1
      m = split(ENVIRON["PROOF_Q"], q, " "); split(roles, role, ",")
      if (floor == 1) print "regression"
      for (i = 1; i <= m; i++) print "review\t" q[i] "\t" role[i] "\tpiece"
      if (dealing == "piece+whole")
        for (i = 1; i <= m; i++) if (index(" " ENVIRON["PROOF_C"] " ", " " q[i] " ")) print "review\t" q[i] "\t" role[i] "\twhole"
    }')" || return 1
  printf '%s\n' "$owed"
  [ -n "${3:-}" ] || return 0
  _proof_roots_load
  [ -z "$(config_value "$3" release-check "" 2>/dev/null)" ] || printf 'check\n'
  [ -z "${4:-}" ] || proof_debts "$4" "$3"
  return 0
}

# proof_debts <plan> [<tree>] -> `debt<TAB><suite><TAB><token>` per debt the landing record owes, in first-named order:
# an `admitted` event no `void` event names. A plan's `landed red:` line is not read.
proof_debts() {
  local rec
  rec="$(proof_debt_record "${1:-}" "${2:-}")" || return 0
  proof_debts_read "$rec" "$1" | awk -F'\t' '{ print "debt\t" $1 "\t" $2 }'
}

# proof_debt_record <plan> [<tree>] -> `<docs-root>/record/<slug>/run.log`, lib/worktree.sh `_wt_proofs_path`'s rule;
# rc 1 when no path can be named.
proof_debt_record() {
  local plan="${1:-}" tree="${2:-}" slug at=./
  [ -f "$plan" ] || return 1
  slug="$(proof_plan_slug "$plan")" || return 1
  case "$plan" in */*) at="${plan%/*}/" ;; esac
  [ -n "$tree" ] || tree="$(git -C "$at" rev-parse --show-toplevel 2>/dev/null)"
  [ -n "$tree" ] || return 1
  _proof_roots_load
  declare -F docs_root >/dev/null 2>&1 && _proof_reader_load || return 1
  printf '%s' "$(reader_log_in "$(docs_root "$tree")/record/$slug")"
}

# proof_plan_slug <plan> -> the run's record directory name, by lib/reader.sh `reader_slug`, the one rule; the file
# need not exist. rc 1 when the name leaves no slug or the rule cannot be loaded.
proof_plan_slug() {
  declare -F reader_slug >/dev/null 2>&1 || _proof_reader_load || return 1
  reader_slug "${1:-}"
}

# proof_debts_read <record> [<plan>] -> `<suite><TAB><token><TAB><time>` per open `admitted` debt, the time the newest
# such event's `at=`; an `at=` that is no ISO-UTC leaves it empty, never covered.
proof_debts_read() {
  local p
  _proof_fields && line_held "${1:-}" || return 0
  # no field read here holds a blank, so a blank splits as a bar does
  p='
    { e = line_ev() } $1 == "debt" && line_kv("void") == "" { e = "admitted" }
    e == "void" { v = line_kv("id"); if (v != "") voided[v] = 1; next }
    e == "admitted" { n++; id[n] = line_kv("id"); su[n] = line_kv("suite"); tk[n] = line_kv("token"); at[n] = line_kv("at") }
    END {
      iso = "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$"
      for (i = 1; i <= n; i++) {
        if (id[i] == "" || (id[i] in voided) || su[i] == "" || tk[i] == "") continue
        k = su[i] "\t" tk[i]
        if (!(k in when)) { when[k] = ""; ord[++no] = k }
        if (at[i] !~ iso) bad[k] = 1
        else if (at[i] > when[k]) when[k] = at[i]
      }
      for (j = 1; j <= no; j++) print ord[j] "\t" ((ord[j] in bad) ? "" : when[ord[j]])
    }'
  if [ -n "${2:-}" ] && _proof_held_dir && _proof_reader_load && [ "$(reader_log "$2" 2>/dev/null)" = "$1" ] && proof_facts_at "$2"
  then _proof_facts_awk -F'[| ]' "$_LINE_FIELDS_AWK$p"; else _proof_read "$1" -F'[| ]' "$p"; fi 2>/dev/null
}

# proof_debts_open <debts> < <approval and proof lines> -> each debt left open: cleared by a floor or task proof
# strictly later than the red landing and, for `approval:<name>`, than its approval.
proof_debts_open() {
  PROOF_DEBTS="${1:-}" awk '
    BEGIN {
      iso = "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$"
      nd = split(ENVIRON["PROOF_DEBTS"], D, "\n")
    }
    /^approved:[ \t]/ {
      m = split($0, w, /[ \t]+/)
      if (m >= 3 && w[3] == "by" && !(w[2] in ap)) for (i = 4; i <= m; i++) if (w[i] ~ iso) { ap[w[2]] = w[i]; break }
      next
    }
    /^proved:[ \t]/ {
      m = split($0, w, /[ \t]+/); k = ""; at = ""
      for (i = 2; i <= m; i++) { if (w[i] ~ /^kind=/) k = substr(w[i], 6); else if (w[i] ~ /^at=/) at = substr(w[i], 4) }
      '"$(_proof_alias_norm kind k)"'
      if ((k == "regression" || k == "task") && at ~ iso && at > latest) latest = at
    }
    END {
      for (i = 1; i <= nd; i++) {
        if (split(D[i], f, "\t") < 2 || f[1] == "" || f[2] == "") continue
        t = f[2]; c = (f[3] ~ iso ? f[3] : "")
        if (c != "" && t ~ /^approval:./) { n = substr(t, 10); c = (n in ap) ? (ap[n] > c ? ap[n] : c) : "" }
        else if (c != "" && t !~ /^ext:./) c = ""
        if (c != "" && latest > c) continue
        print "debt\t" f[1] "\t" t
      }
    }'
}

# facts_state <plan> <head> -> per fact `facts_owed` deals the plan, in its order, the owed line, a tab, its state.
# Exit 0 when every line is covered, 1 otherwise, 2 (a sentence on stderr) when the plan cannot be dealt or <head>
# or the base is no commit:
#
#     covered                  the fact holds at <head>
#     uncovered<TAB><a>..<b>   code landed past <a>, the last head the fact reached, to <b> = <head>; the
#                              regression adds a tab and the reason, a review `check` when only the
#                              release check is owed
#     owed<TAB><suites>        the regression only: a red of its whole run, which only a later whole run closes
#     unproved<TAB><state><TAB><exit>
#                              the regression only: uncovered, or from Step 7 on covered, with no green pass and no
#                              word at <head>; before Step 7 a head `proof_head_state` reads proved is covered
#     failing<TAB><evidence>   the question's newest reading stands failed, and no waiver is newer
#     …<TAB>unconfirmed        once fixes or waivers answer every cause
#     …<TAB>unweighed          while a cause has no call and no fix is owed
#     …<TAB>asked              the same, once the person has been asked each such cause
#     absent                   no fact of that kind, and no waiver
#
# The check: the last `kind=check` at <head> decides. A question is one chain of readings and waivers, held at <head>
# when its newest link is no failing reading there or every commit past it holds by the cover rule. The whole read
# needs a `scope=whole` reading, then reaches as far as the chain. An owed line with no rule answers absent. Inside a
# held command one answer per plan, commit and fold is kept.
_FS_HELD_KEY=""; _FS_HELD=""
facts_state() {
  local _fs_k="" _fs_f="" _fs_got="" _fs_tmp _fs_e
  ! _proof_held_dir || local _PROOF_FRESH=1
  if _proof_held_dir && _facts_state_key "${1:-}" "${2:-}"; then
    _fs_k="$_FS_KEY"
    if [ "$_FS_HELD_KEY" = "$_fs_k" ]; then _fs_got="$_FS_HELD"
    else
      _fs_f="$_PROOF_HELD_DIR/facts-$(printf '%s' "$_fs_k" | cksum | tr -c '0-9\n' '-')"
      if [ -f "$_fs_f" ] && _fs_got="$(cat "$_fs_f"; printf x)" && [ "${_fs_got:0:${#_fs_k}}" = "$_fs_k" ]; then
        _fs_got="${_fs_got%x}"; _fs_got="${_fs_got:${#_fs_k}}"; _FS_HELD_KEY="$_fs_k"; _FS_HELD="$_fs_got"
      else _fs_got=""; fi
    fi
    if [ -n "$_fs_got" ]; then _facts_state_replay "$_fs_got"; return; fi
  fi
  [ -z "${BIONIC_COUNT:-}" ] || printf 'facts facts_state\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  [ -n "$_fs_k" ] || { _facts_state_judge "$@"; return; }
  _fs_e="$(mktemp "$_fs_f.e.XXXXXX" 2>/dev/null)" || { _facts_state_judge "$@"; return; }
  # The print is taken whole by the mark after it; the exit rides after the mark.
  _fs_got="$(_facts_state_judge "$@" 2>"$_fs_e"; printf '\036%s' "$?")"
  _fs_got="${_fs_got##*$'\036'}"$'\n'"${_fs_got%$'\036'*}"$'\036'"$(cat "$_fs_e"; printf x)"; _fs_got="${_fs_got%x}"
  rm -f "$_fs_e"
  _FS_HELD_KEY="$_fs_k"; _FS_HELD="$_fs_got"
  _fs_tmp="$(mktemp "$_fs_f.XXXXXX" 2>/dev/null)" \
    && { { printf '%s' "$_fs_k"; printf '%s' "$_fs_got"; } > "$_fs_tmp" && mv -f "$_fs_tmp" "$_fs_f" 2>/dev/null || rm -f "$_fs_tmp"; }
  _facts_state_replay "$_fs_got"
}
# _facts_state_key <plan> <head> -> 0 with _FS_KEY the held answer's key; 1 when unreadable or the fold is not the log's.
_facts_state_key() {
  local tree c
  _FS_KEY=""
  [ -f "$1" ] && [ -n "$2" ] && _proof_reader_load || return 1
  tree="$(git -C "$(dirname "$1")" rev-parse --show-toplevel 2>/dev/null)" && [ -n "$tree" ] || return 1
  c="$(git -C "$tree" rev-parse --verify -q "$2^{commit}" 2>/dev/null)" && [ -n "$c" ] || return 1
  _proof_facts "$1" >/dev/null 2>&1 && [ -n "$_PROOF_FACTS_KEY" ] && [ -n "$_PROOF_FACTS_LOG" ] || return 1
  _FS_KEY="facts_state $1 at=$c lib=$_READER_LIB_DIR fold=$_PROOF_FACTS_KEY"$'\n'"${_PROOF_PENDING:-}"$'\n'"$_PROOF_DRY"$'\n'$'\035'$'\n'
}
_facts_state_replay() {  # <exit, a newline, the print, \036, the words on stderr> -> each given back, the exit last
  local rc="${1%%$'\n'*}" rest="${1#*$'\n'}"
  printf '%s' "${rest%%$'\036'*}"
  rest="${rest#*$'\036'}"; [ -z "$rest" ] || printf '%s' "$rest" >&2
  return "$rc"
}
_facts_state_judge() {
  local plan="${1:-}" head="${2:-}" rigor scale owed tree pfx chains fact kind q role scope st rc=0
  local x pt pr ph pe pf wt wr we wh wf fe fh ff fl pa wa cb ws fixed="" chk="" walked="|" ord="" ordr=""
  [ -f "$plan" ] || { printf 'facts_state: %s is not a plan file\n' "$plan" >&2; return 2; }
  bionic_need run.sh plan_frontmatter_get
  _proof_roots_load
  _proof_reader_load
  rigor="$(reader_q_header "$plan" rigor 2>/dev/null)"; rigor="${rigor#rigor=}"
  scale="$(reader_q_header "$plan" scale 2>/dev/null)"; scale="${scale#scale=}"
  tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
  owed="$(facts_owed "$rigor" "$scale" "$tree" "$plan")" || {
    printf 'facts_state: %s declares no rigor and scale the dealing knows (rigor: %s, scale: %s)\n' \
      "$plan" "${rigor:-none}" "${scale:-none}" >&2
    return 2
  }
  x=""; [ -n "$tree" ] && [ -n "$head" ] && x="$(git -C "$tree" rev-parse --verify -q "$head^{commit}" 2>/dev/null)"
  [ -n "$x" ] || { printf 'facts_state: the head %s is no commit here\n' "${head:-(none)}" >&2; return 2; }
  head="$x"
  case "$owed" in
    review"	"*|*"
review	"*)
      x="$(proof_plan_base "$plan" "$tree")"
      if ! proof_base_id "$x" || ! git -C "$tree" rev-parse --verify -q "$x^{commit}" >/dev/null 2>&1; then
        printf 'facts_state: %s names no base-sha: that is a commit here%s, so where its chains start cannot be held\n' "$plan" \
          "$(if [ -n "$x" ] && ! proof_base_id "$x"; then printf ' (its base-sha: %s is not a commit id)' "$x"
             elif [ -n "$x" ]; then printf ' (its base-sha: %s is no commit here)' "$x"; fi)" >&2
        return 2
      fi ;;
  esac
  pfx="$(_facts_docs_prefix "$tree")"
  # Facts that could not be read are no answer: every read below exits 2 with the judge's line, never absent.
  x="$(proof_readings_derived "$plan" "$tree")" || { _facts_unread "$plan"; return; }
  chains="$(printf '%s' "$x" | awk -F'|' -v qs="$PROOF_QUESTIONS" "$(proof_fact_awk)"'
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION != "" {
      if (PROOF_RESULT == "unweighed") PROOF_RESULT = "fail"
      q = PROOF_QUESTION; pt[q] = "fact"; pr[q] = PROOF_RESULT; ph[q] = PROOF_HEAD; pe[q] = PROOF_EVIDENCE; pf[q] = line_kv("fix") "+" line_kv("unweighed")
      if (PROOF_SCOPE == "whole") { wt[q] = "fact"; wr[q] = PROOF_RESULT; we[q] = pe[q]; wh[q] = PROOF_HEAD; wf[q] = pf[q] }
      if (PROOF_RESULT == "fail") { fl[q] = fl[q] " " pe[q]; fe[q] = pe[q]; fh[q] = PROOF_HEAD; ff[q] = pf[q] }
      next
    }
    (q = proof_waiver()) != "" {
      h = line_kv("head"); pt[q] = "waiver"; pr[q] = pf[q] = ""; ph[q] = h; pe[q] = ""; wt[q] = "waiver"; wr[q] = wf[q] = ""; we[q] = ""; wh[q] = h
    }
    END {
      n = split(qs, Q, " ")
      for (i = 1; i <= n; i++) { q = Q[i]; printf "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s\n", q, pt[q], pr[q], ph[q], pe[q], pf[q], wt[q], wr[q], we[q], wh[q], wf[q], fe[q], fh[q], ff[q], fl[q] }
    }')"
  case "$owed" in review"	"*|*"
review	"*) _proof_reviews_load "$plan" && fixed="$(proof_fixed "$plan" "$tree")" && x="$(proof_findings_waived "$plan" "$tree")" || { _facts_unread "$plan"; return; }
                   fixed="$fixed${x:+$'\n'$x}"
                   chk="$(_proof_release_proved "$plan" "$tree")" || { _facts_unread "$plan"; return; } ;; esac
  while IFS= read -r fact; do
    [ -n "$fact" ] || continue
    case "$fact" in
      regression)
        x="$(proof_last "$plan" regression)" || { _facts_unread "$plan"; return; }
        if [ -z "$x" ] && proof_floor_absent "$plan" >/dev/null; then st=absent
        else
          st="$(_proof_head_judged "$plan" "$tree" "$head")"
          case "$st" in
            proved) st=covered ;;
            owed" "?*) st="owed	${st#owed }" ;;
            unproved" "?*) st="uncovered	${st#unproved }" ;;
          esac
          case "$st" in
            covered) _facts_before_step "$plan" 7 || st="$(_facts_unproved "$plan" "$tree" "$head" "$st")" ;;
            uncovered"	"*) st="$(_facts_unproved "$plan" "$tree" "$head" "$st")" ;;
            owed"	"?*) st="$st	$(proof_owed_needs "${st#owed	}")" ;;
          esac
          case "$st" in
            covered|owed"	"?*|unproved"	"?*) : ;;
            uncovered"	"?*) st="uncovered	$x..$head	${st#uncovered	}" ;;
            *) st="uncovered	$x..$head" ;;
          esac
        fi ;;
      review"	"*)
        IFS='	' read -r kind q role scope <<PROOF_OWED
$fact
PROOF_OWED
        x="$(printf '%s\n' "$chains" | awk -F'|' -v q="$q" '$1 == q')"
        IFS='|' read -r x pt pr ph pe pf wt wr we wh wf fe fh ff fl <<PROOF_CHAIN
$x
PROOF_CHAIN
        _proof_failing "$wf" "$we" "$wh" "$tree" "$fixed"; wa="$_PROOF_FAILING"
        # A fix answers its own question only through a pass whose head holds its landing; until then the failed reading stands.
        if [ "$pt" = fact ] && [ "$pr" != fail ] && [ -n "$fe" ] && ! _facts_confirms "$tree" "$ph" "$fixed" "$fl"; then
          pr=fail; pe="$fe"; ph="$fh"; pf="$ff"
        fi
        _proof_failing "$pf" "$pe" "$ph" "$tree" "$fixed"; pa="$_PROOF_FAILING"
        if [ -z "$pt" ]; then st=absent
        elif [ "$pt" = fact ] && [ "$pr" = fail ]; then st="failing	$pe${pa:+	$pa}"
        else
          # Past a waiver the person's ordered landings owe nothing more; past a reading they are code it never saw.
          x=""
          if [ "$pt" = waiver ]; then
            [ -n "$ordr" ] || { ord="$(_proof_ask "$plan" reader_q_ordered "$plan")" || { _facts_unread "$plan"; return; }; ordr=1; }
            x="$ord"
          fi
          case "$walked" in
            *"|$q="*) st="${walked##*"|$q="}"; st="${st%%|*}" ;;
            *) if _facts_holds "$tree" "$pfx" "$ph" "$head" "$chk" "$x" "$plan"; then st=covered
               else
                 st="uncovered	$ph..$head"
                 case $'\n'"$owed"$'\n' in *$'\n'check$'\n'*)
                   [ "$(proof_door_cover "$tree" "$ph" "$head" "$x" "$plan")" != release ] || st="$st	check" ;; esac
               fi
               walked="$walked$q=$st|" ;;
          esac
        fi
        if [ "$scope" = whole ]; then
          if [ -z "$wt" ]; then st=absent
          elif [ "$wt" = fact ] && [ "$wr" = fail ] && ! { [ "$wa" = unconfirmed ] && [ "$pt" = fact ] && [ "$pr" != fail ]; }; then st="failing	$we${wa:+	$wa}"
          fi
        fi ;;
      check)
        x=""; [ -z "$tree" ] || x="$(git -C "$tree" rev-parse --verify -q "$head^{commit}" 2>/dev/null)"
        x="$(_facts_check_at "$plan" "$head" "${x:-$head}")" || { _facts_unread "$plan"; return; }
        case "$x" in
          covered|failing"	"*|'') : ;;
          *) [ -z "$tree" ] || { cb="$(proof_part_base "$plan" "$tree" "$head")"
               [ "$cb" = "$head" ] || x="$(_facts_check_at "$plan" "$cb" "$cb")" || { _facts_unread "$plan"; return; }; } ;;
        esac
        case "$x" in
          covered) st=covered ;;
          failing"	"*) st="$x" ;;
          '') st=absent ;;
          *) st="uncovered	$x..$head" ;;
        esac ;;
      debt"	"*)
        IFS='	' read -r kind q x <<PROOF_DEBT
$fact
PROOF_DEBT
        st="$(_facts_debt "$plan" "$tree" "$q" "$x")" || { _facts_unread "$plan"; return; } ;;
      *) st=absent ;;
    esac
    printf '%s\t%s\n' "$fact" "$st"
    [ "$st" = covered ] || rc=1
  done <<PROOF_FACTS
$owed
PROOF_FACTS
  return "$rc"
}
_facts_unproved() {  # <plan> <tree> <head> <state> -> `unproved<TAB><text><TAB><exit>` while no whole run proves the head or the judge gave no answer, covered once one does, else <state>
  local ws
  ws="$(proof_merge_ask "$1" "$2" "$3")"
  case $? in
    0|3) printf 'unproved\t%s\tneeds: the follower — %s\n' "${ws:-$(bionic_unread "the whole run's proof at ${3:0:12}")}" "$(_proof_follow_words "$1" "$2" "$3")" ;;
    1) printf 'covered\n' ;;
    *) printf '%s\n' "$4" ;;
  esac
}
_facts_before_step() {  # <plan> <n> -> 0 when the run's step reads below <n>; 1 at or past it, or when it is unread
  local n
  # Read with builtins alone: the tick and the sitrep ask this on their path, under a ceiling of program starts.
  n="$(_proof_ask "$1" reader_q_step "$1" 2>/dev/null)" || return 1
  case "$n" in n=[0-9]*) n="${n%%$'\n'*}"; n="${n#n=}"; n="${n%%[!0-9]*}" ;; *) return 1 ;; esac
  [ "$n" -lt "$2" ]
}
_facts_unread() {  # <plan> -> the judge's line for unread facts, on stderr; exit 2, its "could not deal"
  printf 'facts_state: %s, so no fact it owes is judged; ask again\n' "$(bionic_unread "the facts of $1")" >&2
  return 2
}

# _facts_check_at <plan> <head> <head in full> -> `covered`, `failing<TAB><evidence>` when the last check at <head>
# failed, else the newest check's head (nothing for none); exit 2 when the facts could not be read.
_facts_check_at() {
  local a=""
  _proof_index "$1" || return 2
  _proof_index_find C$'\037'"$2" && a="$_PROOF_HIT"
  # The head is asked in two spellings; the later proof of either stands.
  ! _proof_index_find C$'\037'"$3" || { [ -n "$a" ] && [ "${a%%$'\037'*}" -gt "${_PROOF_HIT%%$'\037'*}" ]; } || a="$_PROOF_HIT"
  case "$a" in
    '') _proof_index_find L$'\037'check$'\037'; printf '%s\n' "${_PROOF_HIT%%$'\037'*}" ;;
    *$'\037'1$'\037'*) printf 'failing\t%s\n' "${a##*$'\037'}" ;;
    *) echo covered ;;
  esac
}

# _facts_debt <plan> <tree> <suite> <token> -> `covered`, or `absent` and a reason: covered by a regression proof, or
# a task proof showing <suite> green, strictly later than the red landing and any `approval:<name>`.
_facts_debt() {
  local plan="$1" tree="$2" suite="$3" tok="$4" clear landed droot ev x pl
  x="$(proof_debt_record "$plan" "$tree")" || x=""
  landed="$(proof_debts_read "$x" "$plan" | awk -F'\t' -v s="$suite" -v t="$tok" '$1 == s && $2 == t { print $3; exit }')"
  if [ -z "$landed" ]; then
    printf 'absent\tits debt line in the landing record carries no at=<ISO-UTC>, so no green run can be dated after the red landing'
    return 0
  fi
  case "$tok" in
    approval:?*)
      clear="$(proof_approval_lines "$plan" | awk -v n="${tok#approval:}" '
        { m = split($0, w, /[ \t]+/); if (m < 3 || w[2] != n || w[3] != "by") next
          for (i = 4; i <= m; i++) if (w[i] ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/) { print w[i]; exit } }')"
      if [ -n "$clear" ] && [[ "$landed" > "$clear" ]]; then clear="$landed"; fi ;;
    ext:?*) clear="$landed" ;;
    *) clear="" ;;
  esac
  [ -n "$clear" ] || { printf 'absent'; return 0; }
  pl="$(proof_lines "$plan")" || return 2
  droot=""; [ -z "$tree" ] || ! declare -F docs_root >/dev/null 2>&1 || droot="$(docs_root "$tree" 2>/dev/null)"
  while IFS='	' read -r x ev; do
    case "$x" in
      regression) printf 'covered'; return 0 ;;
      task)
        case "$ev" in /*) : ;; *) [ -n "$droot" ] || continue; ev="$droot/$ev" ;; esac
        [ -f "$ev" ] || continue
        if awk -v s="$suite" '
          $1 == s && $NF == "PASS" { ok = 1; exit }
          $1 == s ":" && $4 == "0" && $5 == "failed" { split($2, c, "/"); if (c[1] == c[2] && c[1] + 0 > 0) { ok = 1; exit } }
          END { exit !ok }' "$ev" 2>/dev/null; then
          printf 'covered'; return 0
        fi ;;
    esac
  done <<PROOF_LATER
$(printf '%s\n' "$pl" | awk -v t="$clear" "$(proof_awk)"'
  proof_fields($0) && (PROOF_KIND == "regression" || PROOF_KIND == "task") {
    m = split($0, f, /[ \t]+/); at = ""
    for (i = 2; i <= m; i++) if (f[i] ~ /^at=/) at = substr(f[i], 4)
    if (at > t) print PROOF_KIND "\t" PROOF_EVIDENCE
  }')
PROOF_LATER
  printf 'absent'
}

# A reading is covered to its head and extended by each later first-parent commit whose basis holds:
#   prose        every path it touched is on the prose list (lib/prose.sh `prose_path`); a commit touching nothing too
#   release      every path is a release or prose path and a check stands for it, at its head or a later one that holds it
#   ordered      the landing of a row the person ordered (lib/reader.sh `reader_q_ordered`), past a waiver of the question
#                alone: the person waived the review and ordered the change, so it owes no reading they did not ask for
#   merge        a clean merge of the integration branch, for a review alone
#   owes         anything else, whatever kind its row declared, a fix's landing among them
# A fix landed past a question's last reading is code that reading never saw, whichever reading or red run it answers,
# so the question owes one more reading of the range from that head; one reading past the last fix covers them all.

_facts_confirms() {
  local r rs
  read -ra rs <<< "$4"
  for r in ${rs[@]+"${rs[@]}"}; do
    _proof_fixed_var "$3" "$r" "$2" "$1" past; [ -z "$_PROOF_FIXED_IDS" ] || return 1
  done
}

_facts_docs_prefix() {
  local tree="${1:-}" droot p
  [ -n "$tree" ] && declare -F docs_root >/dev/null 2>&1 || return 0
  droot="$(docs_root "$tree" 2>/dev/null)"
  case "$droot" in "$tree"/?*) p="${droot#"$tree"/}"; printf '%s/' "${p%/}" ;; esac
}

# _facts_checked <tree> <last head> <check heads> -> each commit past <last head> that a head on the list is or descends
# from, one per line: the check judged the range up to that head, which holds the commit. One git call answers every
# commit of a walk, so a walk costs the same however many commits it passes. The heads are commits in full
# (`proof_check_passes`, `proof_door_cover`); one git no longer holds is skipped, and so holds nothing. A blank line ends
# what rev-list reads, so none is passed.
_facts_checked() {
  local h l="^$2"
  while IFS= read -r h; do [ -z "$h" ] || l="$l"$'\n'"$h"; done <<< "${3:-}"
  [ "$l" != "^$2" ] || return 0
  printf '%s\n' "$l" | git -C "$1" rev-list --ignore-missing --stdin 2>/dev/null
}

# _facts_merged <plan> <tree> <last head> <commit> -> 0 when it is git's own clean merge (git 2.38 on) of a commit the
# integration branch holds by first parents: moved to the run's head, that branch reaches every landing.
_FACTS_OWN=""
_facts_merged() {
  local m ib
  IFS=' ' read -r -a m <<< "${_PROOF_WALK_HEADS#*$'\n'"$4" }"
  [ "${#m[@]}" = 3 ] || return 1
  if [ "${_FACTS_OWN%%$'\n'*}" != "$1 $3" ]; then
    _FACTS_OWN="$1 $3"$'\n'
    bionic_need run.sh plan_read_header && bionic_need plan.sh plan_integration_branch && ib="$(plan_integration_branch "$1")" && [ -n "$ib" ] \
      && _FACTS_OWN="$_FACTS_OWN$(git -C "$2" rev-list --first-parent "refs/remotes/origin/$ib" "^$3" 2>/dev/null \
        || git -C "$2" rev-list --first-parent "refs/heads/$ib" "^$3" 2>/dev/null)"$'\n'
  fi
  case "$_FACTS_OWN" in *$'\n'"${m[2]}"$'\n'*) ;; *) return 1 ;; esac
  [ "$(git -C "$2" merge-tree --write-tree "${m[1]}" "${m[2]}" 2>/dev/null)" = "${m[0]}" ]
}

# _facts_basis <commit> <prose> [<release>] [<other>] -> `cover <commit> <basis>`, <release> 1 when each path is a release
# or prose path and a check stands for the commit, <other> any other basis; 1 when it owes.
_facts_basis() {
  local b="${4:-owes}"
  if [ "$2" != 0 ]; then b=prose
  elif [ "${3:-0}" = 1 ]; then b=release
  fi
  printf 'cover %s %s\n' "$1" "$b"
  [ "$b" != owes ]
}

# _facts_walk <tree> <docs prefix> <last head> <head> [<release heads>] [<ordered landings>] [<plan>] -> one basis line
# per first-parent commit past <last head>; 0 when none owes; 1 when <last head> is off <head>'s history. An ordered
# landing is `<commit in full><TAB><row>`. <plan>, a review's alone, covers a clean merge.
_facts_walk() {
  local tree="$1" chk="${5:-}" ord="${6:-}" lh hh k c prose rel b rc=0 held=""
  [ -n "$tree" ] || return 1
  lh="$(git -C "$tree" rev-parse --verify -q "$3^{commit}" 2>/dev/null)" || return 1
  hh="$(git -C "$tree" rev-parse --verify -q "$4^{commit}" 2>/dev/null)" || return 1
  [ "$lh" != "$hh" ] || return 0
  git -C "$tree" merge-base --is-ancestor "$lh" "$hh" 2>/dev/null || return 1
  _proof_path_walk "$tree" "$lh" "$hh" || return 1
  while IFS='	' read -r k c prose rel; do
    if [ "$rel" = 1 ]; then
      [ -n "$held" ] || held=$'\n'"$(_facts_checked "$tree" "$lh" "$chk")"$'\n'
      case "$held" in *$'\n'"$c"$'\n'*) ;; *) rel=0 ;; esac
    fi
    b=""; case $'\n'"$ord" in *$'\n'"$c"$'\t'*) b=ordered ;; esac
    [ "$prose$rel$b" != 00 ] || [ -z "${7:-}" ] || ! _facts_merged "$7" "$tree" "$lh" "$c" || b=merge
    [ -z "$c" ] || _facts_basis "$c" "$prose" "$rel" "$b" || rc=1
  done <<PROOF_DOCS_FILES
$_PROOF_WALK
PROOF_DOCS_FILES
  return "$rc"
}

_facts_holds() {
  _facts_walk "$@" >/dev/null
}

# proof_part_base <plan> <tree> <commit> -> the commit under the reviews parts <commit> ends in, each one an event names,
# changing CHANGELOG.md alone. None is rendered again: a later review changes the render.
proof_part_base() {
  local plan="${1:-}" tree="${2:-}" c="${3:-}" at p x f=""
  while read -r at p x <<< "$(git -C "$tree" rev-list --parents -n 1 "$c" -- 2>/dev/null)"; [ -n "$p" ] && [ -z "$x" ] \
    && [ "$(git -C "$tree" diff-tree --no-commit-id --no-renames --name-only -r "$p" "$at" 2>/dev/null)" = CHANGELOG.md ]; do
    [ -n "$f" ] || f="$(_proof_facts_read "$plan" -F'|' "$_READER_AWK"'ev() == "published" && line_kv("part") == "reviews" { print line_kv("commit") }')" || break
    case $'\n'"$f"$'\n' in *$'\n'"$at"$'\n'*) c="$p" ;; *) break ;; esac
  done
  printf '%s\n' "$c"
}

# proof_prose_past <plan> <from> <to> -> 0 when every commit after <from> to <to> is prose and the release set is
# unchanged, but for a CHANGELOG.md a correction past <from> covers.
proof_prose_past() {
  local plan="${1:-}" tree f to
  [ -f "$plan" ] && [ -n "${2:-}" ] && [ -n "${3:-}" ] || return 1
  tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)" || return 1
  _proof_roots_load
  to="$(git -C "$tree" rev-parse --verify -q "${3}^{commit}" 2>/dev/null)" || return 1
  to="$(proof_part_base "$plan" "$tree" "$to")"
  _facts_holds "$tree" "$(_facts_docs_prefix "$tree")" "$2" "$to" || return 1
  while IFS= read -r f; do
    [ -z "$f" ] || ! _proof_release_path "$f" && continue
    [ "$f" = CHANGELOG.md ] && _proof_corrected "$plan" "$tree" "$2" "$3" "$to" || return 1
  done <<PROOF_PROSE_PAST
$(git -C "$tree" diff --no-renames --name-only "$2" "$to" 2>/dev/null)
PROOF_PROSE_PAST
}

# _proof_corrected <plan> <tree> <from> <tip> <to> -> 0 when the newest correction is past <from> and names the blob of
# CHANGELOG.md at <tip> or <to>: the file the person asked for, so a later edit of it needs another.
_proof_corrected() {
  local c b
  c="$(_proof_ask "$1" reader_q_correction "$1")" && line_field_v b "$c" from && [ "$b" = "$3" ] \
    && line_field_v b "$c" changelog && [ -n "$b" ] || return 1
  [ "$(git -C "$2" rev-parse -q --verify "$4:CHANGELOG.md" 2>/dev/null)" = "$b" ] \
    || [ "$(git -C "$2" rev-parse -q --verify "$5:CHANGELOG.md" 2>/dev/null)" = "$b" ]
}

# facts_cover <plan> <from> <to> -> `cover <sha> <basis>` per commit past <from>, by the one rule every question's
# chain is walked by; rc 0 none owes, 1 one does or <from> is off <to>'s history, 2 unreadable.
facts_cover() {
  local plan="${1:-}" tree x rel
  [ -f "$plan" ] || { printf 'facts_cover: %s is not a plan file\n' "$plan" >&2; return 2; }
  tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
  for x in "${2:-}" "${3:-}"; do
    [ -n "$tree" ] && [ -n "$x" ] && git -C "$tree" rev-parse --verify -q "$x^{commit}" >/dev/null 2>&1 \
      || { printf 'facts_cover: %s is no commit here\n' "${x:-(none)}" >&2; return 2; }
  done
  _proof_roots_load
  rel="$(_proof_release_proved "$plan" "$tree")" \
    || { printf 'facts_cover: %s\n' "$(bionic_unread "the facts of $plan")" >&2; return 2; }
  _facts_walk "$tree" "$(_facts_docs_prefix "$tree")" "$2" "$3" "$rel" "" "$plan"
}

# facts_reviews <plan> <head> -> `<question><TAB><role><TAB><state><TAB>-` per dealt question, its state `failing`,
# `absent`, `uncovered` or `covered`, then a tab and the reason its lines share. The fourth field is `-` for the
# readers that take the reason fifth.
facts_reviews() {
  local out rc
  out="$(facts_state "${1:-}" "${2:-}")"; rc=$?
  [ "$rc" -ne 2 ] || return 2
  printf '%s\n' "$out" | awk -F'\t' '
    $1 == "review" { q = $2; if (!(q in st)) { o[++n] = q; role[q] = $3; st[q] = "covered" }
      s = $5; r = (s == "failing") ? 4 : (s == "absent") ? 3 : (s == "uncovered") ? 2 : 1
      c = (st[q] == "failing") ? 4 : (st[q] == "absent") ? 3 : (st[q] == "uncovered") ? 2 : 1
      if ($7 != "") { w[q, s] = $7; nw[q, s]++ } ns[q, s]++
      if (r > c) st[q] = s }
    END { for (i = 1; i <= n; i++) { q = o[i]; printf "%s\t%s\t%s\t-%s\n", q, role[q], st[q], (nw[q, st[q]] == ns[q, st[q]]) ? "\t" w[q, st[q]] : "" } }'
  return "$rc"
}

# 0: no reading is owed.
facts_question_covered() {
  printf '%s\n' "${1:-}" | awk -F'\t' -v q="${2:-}" '$1 == "review" && $2 == q && $5 != "covered" && $7 != "check" { f = 1 } END { exit f }'
}

facts_failing_words() {  # <the field after a failing question's evidence, or absent> -> what the question waits on, in words, or nothing
  case "${1:-}" in
    absent) printf 'no review has read it in full\n' ;;
    unconfirmed) printf 'each finding is fixed or waived, and no reading has passed since\n' ;;
    unweighed) printf 'a cause its review found has no call yet\n' ;;
    asked) printf 'the person has not ruled on a cause its review found\n' ;;
  esac
}
facts_review_mark() {
  case "${1:-}:${2:-}" in
    failing:*|:fail) printf 'fail\n' ;;
    covered:pass|:pass) printf 'pass\n' ;;
    *) printf 'neither\n' ;;
  esac
}

# proof_door_cover <tree> <from> <candidate> [<ordered>] [<plan>] -> `release`, `prose` or `owes`, a tab, the paths outside the release set.
proof_door_cover() {
  local tree="${1:-}" from="${2:-}" c b f out=""
  c="$(git -C "$tree" rev-parse --verify -q "${3:-}^{commit}" 2>/dev/null)" || return 1
  _proof_roots_load
  b="$(_facts_walk "$tree" "$(_facts_docs_prefix "$tree")" "$from" "$c" "$c" "${4:-}" "${5:-}" \
    | awk '$3 == "owes" { o = 1 } $3 == "release" { r = 1 } NF { n = 1 } END { if (n) print (o ? "owes" : (r ? "release" : "prose")) }')"
  [ -n "$b" ] || return 1
  [ "$b" = owes ] || { printf '%s\n' "$b"; return 0; }
  while IFS= read -r f; do
    [ -z "$f" ] || _proof_release_path "$f" || case ",$out," in *",$f,"*) ;; *) out="${out:+$out,}$f" ;; esac
  done <<PROOF_DOOR_COVER
$(git -C "$tree" log --first-parent -m --no-renames --name-only --format= "$from..$c" 2>/dev/null)
PROOF_DOOR_COVER
  printf 'owes\t%s\n' "$out"
}

_proof_units_load() { bionic_need units.sh _units_files_awk; }

# THE CUTS RECORD, `record/<wave>/cuts.md`: one flush-left line per test section a row deleted or rewrote, in one of three
# forms. A cut names what catches the planted fault now and that section's red, or the code it went with; a rewrite names
# its own red. A line naming no suite is prose (the heading, what the record is); one naming a suite is a cut or a rewrite.
PROOF_CUT_FORMS='cut: <file> § <title> · fault: <what was planted> · caught-by: <file> § <title> · red: <log>, cut: <file> § <title> · gone-with: <deleted path>[:<function>], or rewrite: <file> § <title> · fault: <what was planted> · red: <log>'
# proof_cuts_lines <record> -> one line a cut or rewrite, tab-separated: <n> <kind> <file> <title> <fault> <caught-by
# file> <caught-by title> <gone-with> <red>, `-` for a field its form lacks; a line opening `cut:` or `rewrite:` off
# every form, or another naming a suite, is `<n> bad <why>`. The fields are cut at their separators' first place, so a title holds no ` · `. A
# title is read as the census keys one (tests/RUBRIC.md): a leading `§` is no part of it, so `§ §KEY` and `§ KEY` agree.
proof_cuts_lines() {
  LC_ALL=C awk '
    function take(sep,   i) { i = index(S, sep); if (!i) return 0; HEAD = substr(S, 1, i - 1); S = substr(S, i + length(sep)); return 1 }
    function sect(v, what,   i) { i = index(v, " § "); F2 = substr(v, 1, i - 1); T2 = substr(v, i + length(" § "))
      if (index(T2, "§") == 1) T2 = substr(T2, length("§") + 1)
      if (i < 2) return what " is <file> § <title>"
      if (F2 !~ /^[^ \t]+\.test\.sh$/) return what "'"'"'s file is a suite, <name>.test.sh"
      return T2 == "" ? what " names its section'"'"'s title" : "" }
    function word(v, what) { return (v == "" || v ~ /[ \t]/) ? what " is one path, with no blank" : "" }
    function code(v) { return (index(v, ":") && substr(v, index(v, ":") + 1) !~ /^[A-Za-z0-9_]+$/) ? "its gone-with code is <path>[:<function>], the function letters, digits and underscores" : word(v, "its gone-with code") }
    function form(k,   g, f, e, file, title, fault, cf, ct) {
      S = substr($0, length(k) + 2); sub(/^[ \t]+/, "", S); sub(/[ \t]+$/, "", S)
      g = index(S, " · gone-with: "); f = index(S, " · fault: ")
      if (k == "cut" && g && (!f || g < f)) {
        take(" · gone-with: ")
        if ((e = sect(HEAD, "a cut")) != "" || (e = code(S)) != "") return "bad\t" e
        return "cut\t" F2 "\t" T2 "\t-\t-\t-\t" S "\t-"
      }
      if (!take(" · fault: ")) return "bad\ta " k " names its fault (` · fault: `)" (k == "cut" ? " or the code it went with (` · gone-with: `)" : "")
      if ((e = sect(HEAD, "a " k)) != "") return "bad\t" e
      file = F2; title = T2; cf = ct = "-"
      if (k == "cut") {
        if (!take(" · caught-by: ")) return "bad\ta cut naming a fault names its caught-by section (` · caught-by: <file> § <title>`)"
        fault = HEAD
        if ((e = sect(substr(S, 1, index(S " · red: ", " · red: ") - 1), "its caught-by section")) != "") return "bad\t" e
        cf = F2; ct = T2
      }
      if (!take(" · red: ")) return "bad\ta " k " naming a fault names its red log (` · red: <log>`)"
      if (k == "rewrite") fault = HEAD
      if (fault == "") return "bad\tits fault says what was planted"
      if ((e = word(S, "its red log")) != "") return "bad\t" e
      return k "\t" file "\t" title "\t" fault "\t" cf "\t" ct "\t-\t" S
    }
    /^(cut|rewrite):/ { gsub(/\t/, " "); print NR "\t" form($0 ~ /^cut:/ ? "cut" : "rewrite"); next }
    /\.test\.sh/ { print NR "\tbad\ta line naming a suite opens cut: or rewrite:" }' "$1"
}
# proof_cuts_red <docs root> <log> <title> -> 0 when the log, a path or one under the docs root, holds a `FAIL:` line under
# the section's `── <title>` line (a setup section's ends ` (setup)`), where a suite run prints each section's
# assertions; 1 and why when it does not.
proof_cuts_red() {
  local p="$2"
  case "$p" in /*) ;; *) p="${1%/}/$p" ;; esac
  [ -f "$p" ] && [ -r "$p" ] || { printf 'its red log %s does not exist\n' "$2"; return 1; }
  LC_ALL=C awk -v t="${3#§}" 'index($0, "── ") == 1 { h = substr($0, length("── ") + 1); if (index(h, "§") == 1) h = substr(h, length("§") + 1)
      sub(/ \(setup\)$/, "", h); on = (index(h, t) == 1 && length(h) == length(t)); next }
    on && /^FAIL: / { f = 1; exit } END { exit !f }' "$p" && return 0
  printf 'its red log %s holds no FAIL: line under ── %s\n' "$2" "$3"; return 1
}
# proof_cuts <record> <docs root> -> 0 and the count of lines held · 1 and the first line off its form, or whose red log
# shows no failure of the section it names. What needs a commit, a cut's sections and gone-with code, is the merge's.
proof_cuts() {
  local rows n=0 at kind file title fault cfile ctitle gone red why
  rows="$(proof_cuts_lines "$1")" || { printf '%s\n' "$(bionic_unread "the cuts record $1")"; return 1; }
  while IFS=$'\t' read -r at kind file title fault cfile ctitle gone red; do
    [ -n "$at" ] || continue
    [ "$kind" != bad ] || { printf 'line %s: %s; the forms are %s\n' "$at" "$file" "$PROOF_CUT_FORMS"; return 1; }
    n=$((n + 1))
    [ "$red" != - ] || continue
    [ "$kind" = cut ] || ctitle="$title"
    why="$(proof_cuts_red "$2" "$red" "$ctitle")" || { printf 'line %s: %s\n' "$at" "$why"; return 1; }
  done <<PROOF_CUTS
$rows
PROOF_CUTS
  printf '%s\n' "$n"
}
