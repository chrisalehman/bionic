#!/bin/bash
# payload/scripts/lib/proof.sh — the proof record, one event per proof naming the commit a test pass or a review read:
#     run/v1|ev=proof|kind=<regression|review|task|check|walk|inherited|point>|head=<40-hex>|evidence=<path under record/>|…|at=
# The head is never an operand: `proof_attested` reads it from the evidence and holds it to the working branch.
# A `check` is written only by `session-poker.sh release-check`, its evidence that verb's log.
# Sourced, never executed; reads nothing at load. bash 3.2.

# `kind=floor` reads as `regression` through lib/alias.sh, in `proof_take`. A point run (`point=<row>`) is never the
# head's proof.
PROOF_KINDS="regression review task check walk point"
# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# alias.sh is sourced softly: without it only the current spellings are read.
bionic_need alias.sh alias_read
# _proof_alias_norm / _proof_alias_born -> lib/alias.sh's kind statements and born spellings; a blank without the map.
_proof_alias_norm() { if declare -F alias_awk_norm >/dev/null 2>&1; then alias_awk_norm "$@"; else printf ' '; fi; }
_proof_alias_born() { if declare -F alias_alt >/dev/null 2>&1; then alias_alt born; else printf 'regression'; fi; }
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
# The severity table, defined once: `proof_priority` and every awk that rates a finding read it.
PROOF_SEVERITIES="S1 S2 S3 S4"
PROOF_REACHES="on off"
PROOF_PRIORITY="S1:on=fix S1:off=fix S2:on=fix S2:off=defer S3:on=defer S3:off=note S4:on=note S4:off=note"
bionic_need debt.sh debt_line_ok
PROOF_DEBT_KINDS="${DEBT_TABLE_KINDS-}"

# proof_kind_ok <kind> -> 0 when <kind> is one of PROOF_KINDS.
proof_kind_ok() {
  case " $PROOF_KINDS " in *" ${1:-} "*) [ -n "${1:-}" ] ;; *) return 1 ;; esac
}

# proof_question_ok <question> [waive] -> 0 when <question> is one of PROOF_QUESTIONS; the waive mode also takes `all`.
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

# _proof_log_awk <args> -> awk under LC_ALL=C: a byte that is no character stops awk in a UTF-8 locale.
_proof_log_awk() { LC_ALL=C awk "$@"; }

# proof_floor_owed <log> -> the suites the log's last run left red, comma-joined by file name: the runner's `Failed:`
# block after the last `Gating:` line after the last `head=` header. Nothing for a green run or a log ending `rc=0`.
proof_floor_owed() {
  _proof_log_awk '
    NF { last = $0 }
    /^head=([0-9a-f]+|none) dirty=([0-9]+|none)$/ { seen = 1; o = ""; inf = 0; next }
    !seen { next }
    /^Gating: [0-9]+ passed, [0-9]+ failed$/ { o = ""; inf = 0; v = 1; next }
    v && $0 == "Failed:" { inf = 1; next }
    inf && /^    - [^ ]/ { s = substr($0, 7); sub(/ .*$/, "", s); sub(/.*\//, "", s); o = o (o == "" ? "" : ",") s; next }
    inf { inf = 0 }
    END { if (o != "" && last !~ /^rc=0[ \t\r]*$/) print o }' "${1:-/dev/null}" 2>/dev/null
}

# proof_inherited_lines <plan> -> `inherited: <suite> base=<sha> head=<sha> at=<ISO-UTC> evidence=<log>` per inherited
# proof; exit 2 when the facts cannot be read.
proof_inherited_lines() {
  [ -f "${1:-}" ] || return 0
  _proof_facts "$1" >/dev/null || return 2
  printf '%s' "$_PROOF_INHERITED" | awk -F'|' "$_LINE_FIELDS_AWK"'
    line_kv("suite") != "" { printf "inherited: %s base=%s head=%s at=%s evidence=%s\n", line_kv("suite"), line_kv("base"), line_kv("head"), line_kv("at"), line_kv("evidence") }'
}

# proof_inherited <plan> -> the inherited suites, comma-joined, each once; exit 2 when the facts cannot be read.
proof_inherited() {
  local l
  l="$(proof_inherited_lines "${1:-}")" || return 2
  [ -n "$l" ] || return 0
  printf '%s\n' "$l" | awk '
    { split($0, w, /[ \t]+/); s = w[2]; sub(/.*\//, "", s)
      if (!(s in seen)) { seen[s] = 1; o = o (o == "" ? "" : ",") s } }
    END { if (o != "") print o }'
}

# proof_approved <plan> <name> -> 0 when an approval of <name> stands (`reader approved`); 1 otherwise.
proof_approved() {
  [ -f "${1:-}" ] && [ -n "${2:-}" ] || return 1
  _proof_ask "$1" reader_q_approved "$1" "$2" >/dev/null
}

# proof_approved_head <plan> <name> -> the 40-hex head the standing approval of <name> records, read fresh; 1 none;
# 2 unreadable. `_proof_approved_head` reads in the caller's mode.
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
#   finding  ref=<record>#<n> to=<defer|fix> by=<who> words=<words> session=<sid> why=<why> [severity= reach= title=]
#            [stated=<the changelog sentence>]                                            a person's move
#   finding  ref=<record>#<n> to=<fixed|carried> row=<T> by=<who> [landing=<commit>]       a move to a row
#   finding  ref=<record>#<n> [to=<deferred|defer>] stated=<the sentence> by=<who>          a sentence, moving nothing
#
# words, why and stated hold `\` and `"` escaped. Exit 0 appended; 1 the write failed; 2 no record or appender, or a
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

# proof_approval_event: fields `by= [head=] said=`; 2 for a key that is not one name.
proof_approval_event() {  # <plan> <key> [<field>=<value>…] -> one approval event in the plan's run log
  local log k="${2:-}"
  case "$k" in
    copy:????????????) case "${k#copy:}" in *[!0-9a-f]*) return 2 ;; esac ;;
    ''|*[!A-Za-z0-9._-]*) return 2 ;;
  esac
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  shift 2
  RUN_LOG="$log" log_append approval "key=$k" "$@"
}

# One writer for each session fact; exits as proof_waiver_event's, and 2 for a value its type does not take.
proof_order_event() {  # <plan> <given|lifted> <the user's words> -> one order event in the plan's run log
  local log
  case "${2:-}" in given|lifted) ;; *) return 2 ;; esac
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  RUN_LOG="$log" log_append order "act=$2" "said=${3:-}"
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

# One decision round, `entry=` one past the highest the reader holds:
#
#   decision  entry=Δ<k> d=D<n> verb=put by=<who> title=<title> [wait=<the wait line>]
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
  { printf '%s\n\034\n' "$chk"; _proof_release_readers; printf '\034\n'; line_lines "$rec"; } | awk -F'|' "$_LINE_FIELDS_AWK$_LINE_GREEN_AWK"'
    $0 == SUBSEP { part++; next }
    part == 0 { k[++n] = $0; next }
    part == 1 { rd[++m] = $0; next }
    line_ev() == "verdict" { v[line_kv("commit"), line_kv("suite")] = line_green() ? "green" : "-" }
    END { for (i = 1; i <= n; i++) { ok = 1; for (j = 1; j <= m; j++) if (v[k[i], rd[j]] != "green") ok = 0; if (ok) print k[i] } }'
}

# proof_reading <record> <question> [<checks file>] [<severity>] -> `<result> <scope> <from>`, or exit 1 with the
# refusal. One pass, from its `reviewed:` line, each key once; for `structure` each `- **<id>**` of <checks file>
# answered by a `check:` line and the result borne out by them; with <severity> 1 the result is the findings'.
proof_reading() {
  local rec="$1" q="$2" ck="${3:-}" sev="${4:-}" span got rv rq rr rs ids miss worst
  span="$(awk '/^reviewed:[ \t]/ { if (n++) exit } n' "$rec" 2>/dev/null)"
  [ -n "$span" ] || { printf 'the review %s carries no reviewed: <a>..<b> line; write the range it read' "$rec"; return 1; }
  got="$(awk '/^reviewed:[ \t]/ { n++ } END { print n + 0 }' "$rec" 2>/dev/null)"
  [ "$got" -le 1 ] \
    || { printf 'the review %s holds %s passes (%s flush-left reviewed: lines); a review record holds one pass, so write each pass as a record of its own' "$rec" "$got" "$got"; return 1; }
  got="$(printf '%s\n' "$span" | awk '
    /^(question|result|scope):/ { k = $0; sub(/:.*$/, ":", k); if (seen[k]++) { print k; exit } }
    /^check:[ \t]/ { m = split($0, f, /[ \t]+/); if (m >= 2) { k = "check: " f[2]; if (seen[k]++) { print k; exit } } }')"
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
  [ -n "$rq" ] || { printf 'the review %s carries no question: <q> line; write question: %s (a review record holds exactly one pass; a second is refused)' "$rec" "$q"; return 1; }
  proof_word_in "$rq" "$PROOF_QUESTIONS" \
    || { printf 'the review %s says question: '"'"'%s'"'"', which is not one of evidence, adversarial or structure; write the question it answers' "$rec" "$rq"; return 1; }
  [ "$rq" = "$q" ] \
    || { printf 'the review %s says question: %s, but the proof is for %s; register it under the question it answers' "$rec" "$rq" "$q"; return 1; }
  [ -n "$rr" ] || { printf 'the review %s carries no result: line; write result: pass, flag or fail (a review record holds exactly one pass; a second is refused)' "$rec"; return 1; }
  proof_word_in "$rr" "$PROOF_RESULTS" \
    || { printf 'the review %s says result: '"'"'%s'"'"', which is not one of pass, flag or fail; write the result the reviewer gave' "$rec" "$rr"; return 1; }
  [ -n "$rs" ] || { printf 'the review %s carries no scope: line; write scope: piece or whole (a review record holds exactly one pass; a second is refused)' "$rec"; return 1; }
  proof_word_in "$rs" "$PROOF_SCOPES" \
    || { printf 'the review %s says scope: '"'"'%s'"'"', which is not one of piece or whole; write the scope the reviewer read' "$rec" "$rs"; return 1; }
  if [ "$q" = structure ]; then
    [ -n "$ck" ] && [ -f "$ck" ] && [ -r "$ck" ] \
      || { printf 'the structure checks file %s cannot be read, so the check ids a structure review answers are unknown; reinstall the plugin' "$ck"; return 1; }
    ids="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print s }' "$ck" 2>/dev/null)"
    [ -n "$ids" ] \
      || { printf 'the structure checks file %s names no check id (a - **<id>** item); reinstall the plugin' "$ck"; return 1; }
    miss="$(printf '%s\n' "$span" | PROOF_IDS="$ids" PROOF_ANS="$PROOF_CHECK_ANSWERS" awk '
      BEGIN { n = split(ENVIRON["PROOF_ANS"], a, " "); for (i = 1; i <= n; i++) ok[a[i]] = 1
              w = split(ENVIRON["PROOF_IDS"], want, "\n") }
      /^check:[ \t]/ { m = split($0, f, /[ \t]+/); if (m >= 4 && (f[3] in ok)) done[f[2]] = 1 }
      END { for (i = 1; i <= w; i++) if (want[i] != "" && !(want[i] in done)) printf "%s%s", (c++ ? " " : ""), want[i] }')"
    [ -z "$miss" ] \
      || { printf 'the structure review %s leaves %s unanswered; write one line check: <id> <answer> <reason> for each, the answer PASS, FLAG, FAIL or n/a' "$rec" "$miss"; return 1; }
    worst="$(printf '%s\n' "$span" | awk '
      /^check:[ \t]/ { m = split($0, f, /[ \t]+/); if (m < 3) next
                       if (f[3] == "FAIL" && fail == "") fail = f[2] " FAIL"
                       if (f[3] == "FLAG" && flag == "") flag = f[2] " FLAG" }
      END { if (fail != "") print fail; else if (flag != "") print flag }')"
    case "$rr:$worst" in
      pass:?*|flag:*' FAIL')
        printf 'the structure review %s says result: %s beside check: %s; a pass stands beside no FLAG or FAIL check and a flag beside no FAIL, so write the result its checks give' "$rec" "$rr" "$worst"; return 1 ;;
    esac
  fi
  if [ "$sev" = 1 ]; then
    got="$(_proof_findings_span "$rec" "$span")" || { printf '%s' "$got"; return 1; }
    # A FAIL check stands beside a finding to fix, and a finding to fix beside a FAIL check.
    if [ "$q" = structure ]; then
      ids="$(printf '%s\n' "$got" | awk -F'\t' '$5 == "fix" { print "finding " $1 " (" $2 " " $3 ")"; exit }')"
      case "$worst" in
        *' FAIL') [ -n "$ids" ] \
          || { printf 'the structure review %s gives check: %s beside no finding to fix; a FAIL check stands beside a finding the table sends to fix and a finding to fix beside a FAIL check, so rate the finding or answer the check to agree' "$rec" "$worst"; return 1; } ;;
        *) [ -z "$ids" ] \
          || { printf 'the structure review %s gives %s to fix beside no FAIL check; a FAIL check stands beside a finding the table sends to fix and a finding to fix beside a FAIL check, so rate the finding or answer the check to agree' "$rec" "$ids"; return 1; } ;;
      esac
    fi
    worst="$(proof_findings_result "$got")"
    [ "$rr" = "$worst" ] \
      || { printf 'the review %s says result: %s, but its findings give %s (a finding to fix gives fail, any other finding flag, none pass); write result: %s' "$rec" "$rr" "$worst" "$worst"; return 1; }
  fi
  printf '%s %s %s' "$rr" "$rs" "$rv"
}

# proof_word_in <value> <set> -> 0 when <value> is one whole word of <set>, split on its own IFS.
proof_word_in() {
  local w IFS=$' \t\n'
  for w in $2; do [ "$1" = "$w" ] && return 0; done
  return 1
}

# A reader pushed the severity scale writes, flush-left in its one pass:
#
#     findings: <n>
#     finding: <n> <S1|S2|S3|S4> <on|off> <path>:<line>|- <title>
#     shown: <n> <command>             for a finding the table sends to fix
#     debt: <kind> <concept> <path>:<line>[, <path>:<line>...]   a debt finding
#
# A debt line takes no severity or reach and is not counted in `findings:`. A `priority:` line other than the
# table's is refused.

# proof_pushed_severity <pushed> -> 0 when the roster row's `pushed=` list names `severity`.
proof_pushed_severity() {
  case ",${1:-}," in *,severity,*) return 0 ;; *) return 1 ;; esac
}

# proof_priority <S> <reach> -> `fix`, `defer` or `note`; exit 1 when either is outside its set.
proof_priority() {
  _proof_priority_var "${1:-}" "${2:-}" || return 1
  printf '%s' "$_PROOF_P"
}

_proof_priority_var() {
  local c IFS=$' \t\n'
  _PROOF_P=""
  for c in $PROOF_PRIORITY; do
    [ "${c%%=*}" = "${1:-}:${2:-}" ] && { _PROOF_P="${c#*=}"; return 0; }
  done
  return 1
}

# proof_findings <record> -> the findings of the record's one pass, tab-separated, in written order:
#
#     <n> <S> <reach> <path:line|-> <fix|defer|note> <shown 1|0> <title>
#
# then one five-field line per `debt:` line:
#
#     debt <kind> <concept> <sites, joined by ", "> burn
#
# exit 1 with the verb's refusal.
proof_findings() {
  local span
  span="$(awk '/^reviewed:[ \t]/ { if (n++) exit } n' "$1" 2>/dev/null)"
  [ -n "$span" ] || { printf 'the review %s carries no reviewed: <a>..<b> line; write the range it read' "$1"; return 1; }
  _proof_findings_span "$1" "$span"
}

# proof_record_debts <record> -> proof_findings' `debt` rows from any record's flush-left `debt:` lines.
proof_record_debts() {
  local span
  [ -f "${1:-}" ] && [ -r "$1" ] || { printf 'no readable record at %s' "${1:-}"; return 1; }
  span="$(printf 'findings: 0\n'; awk '/^debt:/' "$1" 2>/dev/null)"
  _proof_findings_span "$1" "$span"
}

_proof_findings_span() {
  local out
  out="$(PROOF_REC="$1" PROOF_PRI="$PROOF_PRIORITY" PROOF_SEV="$PROOF_SEVERITIES" PROOF_REACH="$PROOF_REACHES" PROOF_DK="$PROOF_DEBT_KINDS" awk '
    BEGIN {
      rec = ENVIRON["PROOF_REC"]
      n = split(ENVIRON["PROOF_PRI"], c, " ")
      for (i = 1; i <= n; i++) { k = c[i]; sub(/=.*$/, "", k); v = c[i]; sub(/^[^=]*=/, "", v); pri[k] = v }
      n = split(ENVIRON["PROOF_SEV"], c, " "); for (i = 1; i <= n; i++) sev[c[i]] = 1
      n = split(ENVIRON["PROOF_REACH"], c, " "); for (i = 1; i <= n; i++) rch[c[i]] = 1
      n = split(ENVIRON["PROOF_DK"], c, " "); for (i = 1; i <= n; i++) { dk[c[i]] = 1; dkl = (i == 1 ? "" : dkl (i == n ? " or " : ", ")) c[i] }
    }
    function bad(m) { if (err == "") err = "the review " rec " " m }
    function rest(s, k,   i) { for (i = 0; i < k; i++) sub(/^[^ \t]+[ \t]*/, "", s); sub(/[ \t]+$/, "", s); return s }
    /^findings:/ {
      if (hf++) { bad("gives findings: twice in its pass; a key is given once"); next }
      want = rest($0, 1)
      if (want !~ /^[0-9]+$/) bad("says findings: '"'"'" want "'"'"', which is no count; write findings: <n>, the number of finding: lines")
      next
    }
    /^finding:/ {
      m = split($0, f, /[ \t]+/); id = f[2]
      if (id !~ /^[1-9][0-9]*$/) { bad("has a finding: line with no number (" $0 "); write finding: <n> <S1|S2|S3|S4> <on|off> <path>:<line>|- <title>"); next }
      if (id in S) { bad("gives finding " id " twice; number each finding once"); next }
      if (!(f[3] in sev)) { bad("rates finding " id " '"'"'" f[3] "'"'"', which is not one of S1, S2, S3 or S4; rate it by the severity scale"); next }
      if (!(f[4] in rch)) { bad("gives finding " id " the reach '"'"'" f[4] "'"'"', which is not on or off; say whether a user who follows what the run ships meets it"); next }
      if (f[5] != "-" && f[5] !~ /^[^ \t]+:[0-9]+$/) { bad("names '"'"'" f[5] "'"'"' where finding " id " takes a <path>:<line> or -; write the file and line at the reviewed head, or -"); next }
      t = rest($0, 5)
      if (t == "") { bad("gives finding " id " no title; write what is wrong after its <path>:<line> or -"); next }
      S[id] = f[3]; R[id] = f[4]; W[id] = f[5]; T[id] = t; ord[++cnt] = id
      next
    }
    /^shown:/ {
      m = split($0, f, /[ \t]+/)
      if (rest($0, 2) == "") { bad("has a shown: line with nothing after its number (" $0 "); write shown: <n> <command>"); next }
      sh[f[2]] = 1; named[f[2]] = "shown"; next
    }
    /^priority:/ { m = split($0, f, /[ \t]+/); wp[f[2]] = f[3]; named[f[2]] = "priority"; next }
    /^debt:/ {
      line = $0; sub(/[ \t]+$/, "", line); m = split(line, f, /[ \t,]+/)
      for (i = 2; i <= m; i++) if ((f[i] in sev) || (f[i] in rch)) {
        bad("rates its debt line (" line ") with '"'"'" f[i] "'"'"', and debt is rated by kind and concept, never by severity or reach; write debt: <kind> <concept> <path>:<line>[, <path>:<line>]"); next }
      if (!(f[2] in dk)) { bad("has a debt line (" line ") whose kind '"'"'" f[2] "'"'"' is not one of " dkl "; name the kind on the debt table in severity.md"); next }
      if (m < 4) { bad("has a debt line (" line ") with no site; write the concept, then each <path>:<line> it lives at"); next }
      k = split(rest(line, 3), st, /[ \t]*,[ \t]*/); ss = ""; ok = 1
      for (i = 1; i <= k && ok; i++) if (st[i] !~ /^[^ \t]+:[0-9]+$/) {
        bad("has a debt line (" line ") naming '"'"'" st[i] "'"'"' where a site takes <path>:<line>; write each site as the file and line at the reviewed head"); ok = 0 }
      else ss = ss (i > 1 ? ", " : "") st[i]
      if (ok) { dn++; DK[dn] = f[2]; DC[dn] = f[3]; DS[dn] = ss }
      next
    }
    END {
      if (err == "" && !hf) err = "the review " rec " carries no findings: <n> line, and its reviewer was pushed the severity scale; write findings: <n> and one finding: line per finding (findings: 0 when it found none)"
      if (err == "" && cnt != want + 0) bad("says findings: " want " but holds " cnt " finding: lines; write one finding: line per finding, and the count they make")
      for (k in named) if (err == "" && !(k in S)) bad("has a " named[k] ": line for finding " k ", which it does not hold; name a finding it numbers")
      for (i = 1; i <= cnt && err == ""; i++) {
        id = ord[i]; p = pri[S[id] ":" R[id]]
        if ((id in wp) && wp[id] != p) bad("writes priority " wp[id] " for finding " id ", but the table gives " S[id] " " R[id] " " p "; a record writes no priority, so remove the line")
        else if (p == "fix" && !(W[id] != "-" && (id in sh))) bad("sends finding " id " (" S[id] " " R[id] ") to fix, but shows it nowhere; write its <path>:<line> and shown: " id " <command>")
      }
      if (err != "") { print "!" err; exit }
      for (i = 1; i <= cnt; i++) { id = ord[i]; printf "%s\t%s\t%s\t%s\t%s\t%d\t%s\n", id, S[id], R[id], W[id], pri[S[id] ":" R[id]], (id in sh), T[id] }
      for (i = 1; i <= dn; i++) printf "debt\t%s\t%s\t%s\tburn\n", DK[i], DC[i], DS[i]
    }' <<< "$2")"
  case "$out" in '!'*) printf '%s' "${out#!}"; return 1 ;; esac
  [ -z "$out" ] || printf '%s\n' "$out"
}

# proof_findings_result <proof_findings lines> -> `fail` when one is to fix, else `flag` when any, else `pass`.
proof_findings_result() {
  _proof_result_var "${1:-}"
  printf '%s\n' "$_PROOF_RESULT"
}

# _proof_result_var <proof_findings lines> -> that word in `_PROOF_RESULT`, no fork.
_proof_result_var() {
  local a b c d p _r any=0 fix=0
  while IFS='	' read -r a b c d p _r; do
    [ -n "$p" ] || continue
    any=1; [ "$p" != fix ] || fix=1
  done <<PROOF_RESULT_LINES
${1:-}
PROOF_RESULT_LINES
  if [ "$fix" = 1 ]; then _PROOF_RESULT=fail; elif [ "$any" = 1 ]; then _PROOF_RESULT=flag; else _PROOF_RESULT=pass; fi
}

# proof_finding_lines <record path> <proof_findings lines> -> `deferred: <record>#<n> <S> <reach> "<title>"` per deferral.
proof_finding_lines() {
  printf '%s\n' "${2:-}" | REC="$1" awk -F'\t' '
    NF >= 7 && $5 == "defer" { t = $7; gsub(/"/, "'"'"'", t); printf "deferred: %s#%s %s %s \"%s\"\n", ENVIRON["REC"], $1, $2, $3, t }'
}

# proof_finding_rating <plan> <record>#<n> <S> <reach> -> `<S> <reach> <priority>`, the effective rating: a move to
# defer or fix replaces the priority, never deferring an S1; a move to fixed reads fix.
proof_finding_rating() {
  local mv
  mv="$(_proof_moved_to "$1" "$2")" || return 2
  _proof_rating_apply "$mv" "$3" "$4"
  printf '%s' "$_PROOF_RATING"
}

# proof_finding_stated <plan> <record>#<n> -> the newest changelog sentence over the finding's events; 1 never
# deferred, 2 fold failed.
proof_finding_stated() {
  local ev l rc
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  l="$(printf '%s\n' "$ev" | awk -v id="$2" "$(proof_bind_awk)"'
    proof_bound($0) == id { if (proof_defers($0)) d = 1; v = proof_fkv($0, "stated"); if (v != "") st = v }
    END { print st; exit !d }')"; rc=$?
  [ -z "$l" ] || printf '%s\n' "$l" | sed -e 's/\\\(.\)/\1/g'
  return "$rc"
}

# proof_finding_deferrals <plan> <record path> <proof_findings lines> -> one `to=deferred` event per deferral.
proof_finding_deferrals() {
  local plan="$1" rec="$2" n s r t
  while IFS='	' read -r n s r t; do
    [ -n "$n" ] || continue
    proof_finding_event "$plan" "ref=$rec#$n" "severity=$s" "reach=$r" to=deferred "title=$t" || return
  done <<PROOF_DEFERRALS
$(printf '%s\n' "${3:-}" | awk -F'\t' 'NF >= 7 && $5 == "defer" { t = $7; gsub(/"/, "'"'"'", t); print $1 "\t" $2 "\t" $3 "\t" t }')
PROOF_DEFERRALS
}

_proof_rating_apply() {
  local mv="$1" s="$2" r="$3" p
  _proof_priority_var "$s" "$r"; p="$_PROOF_P"
  case "$mv" in
    fix|fixed) p=fix ;;
    defer) [ "$s" = S1 ] || p=defer ;;
  esac
  _PROOF_RATING="$s $r $p"
}

# _proof_moved_to <plan> <record>#<n> -> `defer`, `fix` or `fixed`, the finding's last whole move; 2 fold failed.
_proof_moved_to() {
  local ev
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  printf '%s\n' "$ev" | awk -v id="$2" "$(proof_bind_awk)"'
    proof_bound($0) == id { m = proof_move_of($0); if (m != "") to = m }
    END { if (to != "") print to }'
}

# proof_move_line <plan> <record>#<n> -> that move's event, verbatim.
proof_move_line() {
  local ev
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  printf '%s\n' "$ev" | awk -v id="$2" "$(proof_bind_awk)"'
    proof_bound($0) == id && proof_move_of($0) != "" { l = $0 }
    END { if (l != "") print l }'
}

# _proof_moved_fixed <plan> -> `<row><TAB><record>#<n>` per finding whose newest whole move is to fixed.
_proof_moved_fixed() {
  local ev
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  printf '%s\n' "$ev" | awk "$(proof_bind_awk)"'
    {
      id = proof_bound($0); m = proof_move_of($0)
      if (id == "" || m == "") next
      if (!(id in last)) ord[++n] = id
      last[id] = m; row[id] = proof_move_row($0)
    }
    END { for (i = 1; i <= n; i++) if (last[ord[i]] == "fixed") printf "%s\t%s\n", row[ord[i]], ord[i] }'
}

# proof_findings_owed <plan> -> `<record>#<n> <S> <reach> <fix|defer|note> "<title>"` per deferred finding, at its
# effective rating.
proof_findings_owed() {
  local plan="$1" ev id s r t mv IFS=$' \t\n'
  [ -f "$plan" ] || return 0
  _proof_findings_load "$plan" || return 2; ev="$_PROOF_FINDINGS"
  while IFS=$'\037' read -r id s r t mv; do
    [ -n "$id" ] || continue
    _proof_rating_apply "$mv" "$s" "$r"
    set -- $_PROOF_RATING
    [ $# -ge 3 ] && [ -n "$3" ] || continue
    printf '%s %s %s %s "%s"\n' "$id" "$1" "$2" "$3" "$t"
  done <<PROOF_OWED_FINDINGS
$(printf '%s\n' "$ev" | awk "$(proof_bind_awk)"'
  { id = proof_bound($0) }
  id == "" { next }
  proof_defers($0) && !(id in seen) { seen[id] = 1; ord[++n] = id; sv[id] = proof_fkv($0, "severity"); rc[id] = proof_fkv($0, "reach"); tt[id] = proof_fkv($0, "title") }
  { m = proof_move_of($0); if (m != "") mv[id] = m }
  END { for (i = 1; i <= n; i++) { id = ord[i]; printf "%s\037%s\037%s\037%s\037%s\n", id, sv[id], rc[id], tt[id], mv[id] } }')
PROOF_OWED_FINDINGS
}

# _proof_reading_result_var <plan> <docs root> <evidence> <written result> [<head> <tree> <fixed>] -> PROOF_DERIVED,
# the result at the findings' effective ratings less the fixed ones; `_PROOF_FIXED_IDS` left set.
_proof_reading_result_var() {
  local plan="$1" droot="$2" ev="$3" res="$4" tab
  PROOF_DERIVED="$res"; _PROOF_FIXED_IDS=""
  [ -n "$droot" ] && [ -n "$ev" ] && [ -f "$droot/$ev" ] || return 0
  tab="$(_proof_binding_table "$plan" "$ev")" || { [ "$?" -eq 1 ] || return 2; tab=""; }
  _proof_fixed_var "${7:-}" "$ev" "${5:-}" "${6:-}"
  [ -n "$tab" ] || [ -n "$_PROOF_FIXED_IDS" ] || return 0
  _proof_reading_derive "$droot" "$ev" "$res" "$tab" "$_PROOF_FIXED_IDS"
}

# proof_fixed <plan> [<tree>] -> `<record>#<n><TAB><row><TAB><commit><TAB><born|moved>` per finding a landed fix row
# answers (its born marker, or a move `to=fixed row=<T>`): <commit> the row's newest verdict commit, every suite
# green or absent, or with no verdict its last landing once a green regression descends from it.
proof_fixed() {
  [ -f "${1:-}" ] || return 0
  _proof_tree_key "$1" "${2:-}" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_fixed "$_PROOF_TREE_KEY" _proof_fixed_made "$@"
}
_proof_fixed_made() {
  local plan="${1:-}" tree="${2:-}" born moved mf rec out gt="" heads="" lands="" byrow="" k id row c how l
  [ -f "$plan" ] || return 0
  mf="$(_proof_moved_fixed "$plan")" || return 2
  [ -n "$mf" ] || { _proof_units_load && units_born_logged "$plan"; } || return 0
  _proof_units_load || return 0
  declare -F units_born_findings >/dev/null 2>&1 && declare -F units_rows >/dev/null 2>&1 || return 0
  born="$(units_born_findings "$plan" 2>/dev/null | awk -F'\t' '$2 == "landed" { print $1 "\t" $3 "\tborn" }')"
  moved="$({ printf '\034rows\n'; units_rows "$plan" 2>/dev/null; printf '\034moved\n'; printf '%s\n' "$mf"; } | awk -F'\t' '
    $0 == SUBSEP "rows" { part = 1; next }
    $0 == SUBSEP "moved" { part = 2; next }
    part == 1 { if ($10 == "landed") landed[$1] = 1; next }
    part == 2 && ($1 in landed) { print $1 "\t" $2 "\tmoved" }')"
  [ -n "$born" ] || [ -n "$moved" ] || return 0
  rec="$(proof_debt_record "$plan" "$tree")" || return 0
  _proof_fields && line_held "$rec" || return 0
  # `F` fixed at its newest verdict commit; `R` no verdict owed, for the regression arm.
  out="$({ printf '\034born\n'; [ -z "$moved" ] || printf '%s\n' "$moved"; [ -z "$born" ] || printf '%s\n' "$born"
    printf '\034rec\n'; line_lines "$rec" 2>/dev/null; } | awk -F'|' "$_LINE_FIELDS_AWK"'
    $0 == SUBSEP "born" { part = 1; next }
    $0 == SUBSEP "rec" { part = 2; next }
    part == 1 { split($0, b, "\t"); if (b[2] in seen1) next; seen1[b[2]] = 1; nb++; brow[nb] = b[1]; bid[nb] = b[2]; bhow[nb] = b[3]; want[b[1]] = 1; next }
    part == 2 && line_ev() == "verdict" {
      r = line_kv("row"); if (!(r in want)) next
      c = line_kv("commit"); s = line_kv("suite"); v = line_kv("result")
      if (c == "" || s == "") next
      if (lc[r] != c) { lc[r] = c; ns[r] = 0 }
      if (!((r SUBSEP c SUBSEP s) in seen)) { seen[r, c, s] = 1; ns[r]++; sl[r, ns[r]] = s }
      res[r, s] = v
    }
    END {
      for (r in lc) {
        g = 0; bad = 0
        for (i = 1; i <= ns[r]; i++) { v = res[r, sl[r, i]]; if (v == "green") g++; else if (v != "absent") bad = 1 }
        ok[r] = (g > 0 && !bad); owes[r] = (g > 0 || bad)
      }
      for (i = 1; i <= nb; i++) {
        r = brow[i]
        if ((r in ok) && ok[r]) printf "F\t%s\t%s\t%s\t%s\n", bid[i], r, lc[r], bhow[i]
        else if (!((r in owes) && owes[r])) printf "R\t%s\t%s\t%s\n", bid[i], r, bhow[i]
      }
    }')"
  case $'\n'"$out" in
    *$'\n'R$'\t'*)
      gt="$tree"; [ -n "$gt" ] || gt="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
      heads="$(_proof_regression_heads "$plan" "$rec")" || return 2
      [ -z "$heads" ] || ! declare -F units_landings >/dev/null 2>&1 || lands="$(units_landings "$plan" "$rec" 2>/dev/null)" ;;
  esac
  while IFS='	' read -r k id row c how; do
    case "$k" in
      F) printf '%s\t%s\t%s\t%s\n' "$id" "$row" "$c" "$how" ;;
      R) [ -n "$lands" ] || continue
         case "$byrow" in *" $row="*) l="${byrow#*" $row="}"; l="${l%% *}" ;; *) l="$(_proof_regression_landing "$gt" "$row" "$lands" "$heads")"; byrow="$byrow $row=${l:--}" ;; esac
         [ -n "$l" ] && [ "$l" != - ] || continue
         printf '%s\t%s\t%s\t%s\n' "$id" "$row" "$l" "$c" ;;
    esac
  done <<PROOF_FIXED_OUT
$out
PROOF_FIXED_OUT
}

# _proof_regression_landing <git tree> <row> <units_landings lines> <green regression heads> -> the row's last
# `published` commit when a head descends from it; rc 1 otherwise.
_proof_regression_landing() {
  local gt="$1" l h
  l="$(printf '%s\n' "$3" | awk -F'\t' -v r="$2" '$1 == r && $2 != "-" { print $2; exit }')"
  [ -n "$l" ] && [ -n "$4" ] && [ -n "$gt" ] || return 1
  l="$(git -C "$gt" rev-parse --verify -q "${l}^{commit}" 2>/dev/null)" || return 1
  while IFS= read -r h; do
    [ -n "$h" ] || continue
    git -C "$gt" merge-base --is-ancestor "$l" "$h" 2>/dev/null || continue
    printf '%s' "$l"; return 0
  done <<PROOF_REG_HEADS
$4
PROOF_REG_HEADS
  return 1
}

# _proof_regression_heads <plan> <landing record> -> each green regression head once, inherited reds not counted.
_proof_regression_heads() {
  local inh pl
  _proof_fields || return 0
  inh="$(proof_inherited "$1")" && pl="$(proof_lines "$1")" || return 2
  { printf '\034plan\n'; [ -z "$pl" ] || printf '%s\n' "$pl"
    printf '\034rec\n'; [ -z "${2:-}" ] || line_lines "$2" 2>/dev/null; } \
    | PROOF_I=",$inh," awk -F'|' "$(proof_awk)$_LINE_FIELDS_AWK"'
    function inh(s) { return index(ENVIRON["PROOF_I"], "," s ",") > 0 }
    function clean(o,   n, a, i) { n = split(o, a, ","); for (i = 1; i <= n; i++) if (a[i] != "" && !inh(a[i])) return 0; return 1 }
    function put(h) { if (!(h in out)) { out[h] = 1; print h } }
    $0 == SUBSEP "plan" { part = 1; next }
    $0 == SUBSEP "rec" { part = 2; next }
    part == 1 && proof_fields($0) && PROOF_KIND == "regression" && clean(PROOF_OWED) { put(PROOF_HEAD); next }
    part == 2 && line_ev() == "verdict" && line_kv("kind") == "regression" {
      c = line_kv("commit"); s = line_kv("suite"); v = line_kv("result")
      if (c == "" || s == "") next
      if (!(c in nc)) { nc[c] = 0; co[++nh] = c }
      if (!((c SUBSEP s) in w)) { nc[c]++; su[c, nc[c]] = s }
      w[c, s] = v
    }
    END {
      for (k = 1; k <= nh; k++) {
        c = co[k]; g = 0; bad = 0
        for (i = 1; i <= nc[c]; i++) { s = su[c, i]; v = w[c, s]; if (v == "green") g++; else if (v != "absent" && !inh(s)) bad = 1 }
        if (g > 0 && !bad) put(c)
      }
    }'
}

# _proof_fixed_var <proof_fixed lines> <record> <reading head> <tree> -> `_PROOF_FIXED_IDS`, the findings of <record>
# fixed for the reading (`\n<record>#<n>\n…`): a born row's at or after the head, a moved row's anywhere.
_proof_fixed_var() {
  local id row c how nl=$'\n'
  _PROOF_FIXED_IDS=""
  [ -n "${1:-}" ] && [ -n "${2:-}" ] && [ -n "${3:-}" ] && [ -n "${4:-}" ] || return 0
  while IFS='	' read -r id row c how; do
    case "$id" in "$2#"*) : ;; *) continue ;; esac
    [ -n "$c" ] || continue
    [ "$how" = moved ] || git -C "$4" merge-base --is-ancestor "$3" "$c" 2>/dev/null || continue
    _PROOF_FIXED_IDS="$_PROOF_FIXED_IDS$nl$id"
  done <<PROOF_FIXED_LINES
$1
PROOF_FIXED_LINES
  [ -z "$_PROOF_FIXED_IDS" ] || _PROOF_FIXED_IDS="$_PROOF_FIXED_IDS$nl"
}

# _proof_binding_table <plan> <record> -> `<record>#<n><TAB><moved to|->` per finding of <record> a finding event
# names; exit 1 when none does, 2 when the fold fails.
_proof_binding_table() {
  local ev
  [ -f "$1" ] || return 1
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  printf '%s\n' "$ev" | awk -v rec="$2" "$(proof_bind_awk)"'
    proof_binds($0, rec) {
      hit = 1; id = proof_bound($0); ids[id] = 1
      m = proof_move_of($0); if (m != "") mv[id] = m
    }
    END {
      if (!hit) exit 1
      for (id in ids) print id "\t" (id in mv ? mv[id] : "-")
    }'
}

# _proof_reading_derive <docs root> <evidence> <written result> <binding table> [<fixed ids>] -> PROOF_DERIVED.
_proof_reading_derive() {
  local droot="$1" ev="$2" res="$3" fixed="${5:-}" nl tb tab got n s r w mv out="" IFS=$' \t\n'
  nl=$'\n'; tb=$'\t'; tab="$nl$4"; PROOF_DERIVED="$res"
  got="$(proof_findings "$droot/$ev" 2>/dev/null)" || return 0
  while IFS='	' read -r n s r w _; do
    [ -n "$n" ] || continue
    [ "$n" != debt ] || { out="$out$n	$s	$r	$w	burn
"; continue; }
    case "$fixed" in *"$nl$ev#$n$nl"*) continue ;; esac
    mv=""
    case "$tab" in
      *"$nl$ev#$n$tb"*)
        mv="${tab#*"$nl$ev#$n$tb"}"; mv="${mv%%"$nl"*}"
        [ "$mv" != - ] || mv="" ;;
    esac
    _proof_rating_apply "$mv" "$s" "$r"
    set -- $_PROOF_RATING
    [ $# -ge 3 ] || continue
    out="$out$n	$1	$2	$w	$3
"
  done <<PROOF_READING_FINDINGS
$got
PROOF_READING_FINDINGS
  _proof_result_var "$out"; PROOF_DERIVED="$_PROOF_RESULT"
}

# proof_checkout <repo> <branch> -> the checkout of <repo> that has <branch> out; exit 1 when none does.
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
#   review its first `reviewed: <a>..<b>`: <b> the working head or an ancestor; <a> on <b>'s history, at or before the
#          question's last review head, else the base. A first reading on a plan with no commit-id base is refused.
#   task   whichever of the two the evidence carries, the run header first.
#   check  the first line after any `check-changed:` lines is `head=<working head> rc=0`.
proof_attested() {
  local kind="$1" ev="$2" co="$3" plan="${4:-}" q="${5:-}" root="${6:-}" head stamp sha dirty rng a ah b bh since sh what verdict IFS=$' \t\n'
  declare -F alias_read >/dev/null 2>&1 && { alias_read kind "$kind" 2>/dev/null; kind="$ALIAS_TOKEN"; }
  head="$(git -C "$co" rev-parse --verify -q "${7:-HEAD}^{commit}" 2>/dev/null)" \
    || { printf 'the checkout %s has no head to hold the evidence against' "$co"; return 1; }
  if [ "$kind" = regression ]; then
    proof_floor_retired "$root" && return 1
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
  rng="$(awk '/^reviewed:[ \t]/ { sub(/^reviewed:[ \t]+/, ""); sub(/[ \t].*$/, ""); print; exit }' "$ev" 2>/dev/null)"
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
        case "$sh" in *" waiver") since="${sh% *}"; what="the user's $q waiver at" ;; esac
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
#   R <at> <commit> <suite | *> <green | red> <verdict | stamp | regression>   one suite's run at one commit
# A red a `cause=environment` standing event disowns is left out. Suites are keyed by file name.
_proof_records() {
  local co="$1" rec="${2:-}" gd f
  _proof_fields || return 0
  gd=""
  if [ -d "$co" ]; then
    bionic_need root.sh git_common_dir
    gd="$(git_common_dir "$co" 2>/dev/null)"
  fi
  { if [ -n "$rec" ]; then line_lines "$rec"; fi
    if [ -n "$gd" ]; then for f in "$gd/bionic-stamps" "$gd"/worktrees/*/bionic-stamps; do
      [ -f "$f" ] && cat "$f"; done; fi; } 2>/dev/null | awk -F'|' "$_LINE_FIELDS_AWK$_LINE_GREEN_AWK"'
    function out(l) { lines[++nl] = l }
    function key(p) { sub(/.*\//, "", p); return p }
    function keys(l,   a, n, i, o) { n = split(l, a, ","); o = ""; for (i = 1; i <= n; i++) o = o (i > 1 ? "," : "") key(a[i]); return o }
    (ev = line_ev()) != "" {
      r = line_kv("row")
      if (ev == "ready") { if (r != "") su[r] = keys(line_kv("suites")) }
      else if (ev == "published") { c = line_kv("commit"); x = (r in su) ? su[r] : "-"; if (x == "none") x = "-"; if (c != "") out("O\t" c "\t" r "\t" x) }
      else if (ev == "verdict") {
        c = line_kv("commit"); s = key(line_kv("suite")); v = line_kv("result"); if (v == "green" && !line_green()) v = ""
        if (c != "" && s != "" && (v == "green" || v == "red")) { out("R\t" line_kv("at") "\t" c "\t" s "\t" v "\t" (line_kv("kind") == "regression" ? "regression" : "verdict")); if (v == "red") { vc[nl] = c; vs[nl] = s } }
      }
      else if (ev == "candidate") { c = line_kv("commit"); if (c != "") base[c] = line_kv("base") }
      else if (ev == "standing") { if (line_kv("cause") == "environment") env[line_kv("head"), key(line_kv("suite"))] = 1 }
      next
    }
    substr($0, 1, 9) == "stamp/v1|" {
      h = d = rc = s = at = ""; nh = nd = nr = ns = 0
      for (i = 2; i <= NF; i++) {
        if (substr($i, 1, 4) == "cmd=") break
        if (substr($i, 1, 5) == "head=")        { h = substr($i, 6); nh++ }
        else if (substr($i, 1, 6) == "dirty=")  { d = substr($i, 7); nd++ }
        else if (substr($i, 1, 3) == "rc=")     { rc = substr($i, 4); nr++ }
        else if (substr($i, 1, 7) == "suites=") { s = substr($i, 8); ns++ }
        else if (substr($i, 1, 3) == "at=")     at = substr($i, 4)
      }
      if (nh != 1 || nd != 1 || nr != 1 || ns > 1 || h == "" || h ~ /[^0-9a-f]/ || d != "0") next
      if (rc == "" || rc ~ /[^0-9]/ || rc == "75" || rc == "69") next
      v = (rc == "0") ? "green" : "red"
      m = split(s, a, ",")
      for (i = 1; i <= m; i++) {
        if (a[i] == "" || a[i] == "?") continue
        if (a[i] == "run.sh") { out("R\t" at "\t" h "\t*\t" v "\tstamp"); continue }
        out("R\t" at "\t" h "\t" key(a[i]) "\t" v "\tstamp")
      }
    }
    END {
      for (i = 1; i <= nl; i++) {
        if (i in vc && (((vc[i], vs[i]) in env) || ((vc[i] in base) && ((base[vc[i]], vs[i]) in env)))) continue
        print lines[i]
      }
    }'
}

_proof_line_load() { bionic_need line.sh line_event; }
_proof_fields() { [ -n "${_LINE_FIELDS_AWK:-}" ] || _proof_line_load; [ -n "${_LINE_FIELDS_AWK:-}" ]; }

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

# proof_regression_fold <plan> <checkout> <head> <whole-run log> <log as named> -> one `kind=regression` verdict per
# suite judged, once; exit 1 when lib/line.sh's writer cannot load.
proof_regression_fold() {
  local plan="$1" head="$3" log="$4" rel="$5" res rec s r
  _proof_line_load || return 1
  res="$(proof_regression_results "$log")"
  [ -n "$res" ] || return 0
  rec="$(line_record "$plan" 2>/dev/null)" || rec=""
  while IFS='	' read -r s r; do
    [ -n "$s" ] || continue
    [ -z "$rec" ] || ! line_lines "$rec" 2>/dev/null | awk -F'|' -v c="$head" -v su="$s" -v l="$rel" "$_LINE_FIELDS_AWK"'
      line_ev() == "verdict" && line_kv("commit") == c && line_kv("suite") == su && line_kv("log") == l && line_kv("kind") == "regression" { f = 1 }
      END { exit !f }' 2>/dev/null \
      || continue
    line_verdict_event "$plan" "row=regression" "commit=$head" "suite=$s" "result=$r" "log=$rel" "admitted=-" "width=-" \
      "kind=regression" || return 1
  done <<PROOF_FOLD
$res
PROOF_FOLD
}

# _proof_floor_log <evidence> <working head> <checkout> [<plan>] [<root>] -> the head the log read, or exit 1 with the
# refusal. The floor's grammar reads two lines: the first `head=<40-hex> dirty=0` at the working head, and the last
# non-blank `rc=<n>`. A red run stands only as a red candidate whose `Failed:` block names its `Gating:` count.
_proof_floor_log() {
  local ev="$1" head="$2" co="$3" plan="${4:-}" root="${5:-}" ends hdr sha dirty rc owed nred m run inh why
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
  # The log must match one `ev=run` line of the landing record (`_proof_floor_match`).
  run="$(_proof_floor_match "$ev" "$plan" "$root" "$sha" "$rc")" || { printf '%s' "$run"; return 1; }
  # A run at an ancestor covers the head when every commit since is excused or proved (`_proof_past_f`).
  if [ "$sha" != "$head" ]; then
    if [ -n "$plan" ] && git -C "$co" merge-base --is-ancestor "$sha" "$head" 2>/dev/null; then
      inh="$(proof_inherited "$plan")" || { printf 'the run'"'"'s facts cannot be read, so the suites it carries as inherited debt are not known; run it again'; return 1; }
      [ -z "$owed" ] || [ -z "$inh" ] || owed="$(PROOF_I=",$inh," awk -F, '{ for (i = 1; i <= NF; i++) if ($i != "" && !index(ENVIRON["PROOF_I"], "," $i ",")) o = o (o == "" ? "" : ",") $i; print o }' <<PROOF_LOG_OWED
$owed
PROOF_LOG_OWED
)"
      why="$(_proof_past_f "$plan" "$co" "$sha" "$head" "$owed")"
      case $? in
        0|2) printf '%s' "$sha"; return 0 ;;
      esac
      printf 'the run in %s read head %.12s, and the working branch is at %.12s: %s; land the suites it lacks there' \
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

# The run line in the landing record, from `floor-run` and booked.sh:
#
#     line/v1|ev=run|log=<rel path>|head=<40-hex>|dirty=<n>|rc=<n>|sha256=<log hash>|at=<ISO>
#
# _proof_floor_match <log> <plan> <root> <head> <rc> -> `<at> <head> <rc>` of the log's run, by `log=` or `sha256=`;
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
    printf 'the facts of %s could not be read, so the run that wrote the log %s cannot be matched; run proof-add regression again' "$plan" "$log"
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
      printf 'the log changed since its run: %s reads %s %s, but its run at %s recorded %s %s (%s); cite the log as its run left it, or run regression-run --for <row> again and cite that log' \
        "$log" "$f" "$b" "$a" "$f" "$got" "$rec"
      return 1 ;;
  esac
  printf 'no run recorded for this log: %s (head %.12s, rc=%s, sha256 %.12s) is named by no ev=run line in %s; a regression proof cites a run the machine recorded, so run the regression with regression-run --for <row>, or detached through booked.sh, and cite the log it writes' \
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

# proof_floor_retired <root> -> exit 0 with the refusal when the config carries the retired `floor-attestation:`.
proof_floor_retired() {
  local v
  [ -n "${1:-}" ] || return 1
  _proof_roots_load
  v="$(config_value "$1" floor-attestation "" 2>/dev/null)"
  [ -n "$v" ] || return 1
  printf '.bionic/config.yaml carries floor-attestation: %s, a key bionic removed (wave-36): the regression is the log of a run, never a person'"'"'s word. Delete the line, then cite the regression'"'"'s log with proof-add regression <log> [<log>...]' "$v"
}

# proof_plan_base <plan> [<repo>] -> the first word of `base-sha:`, as written.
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
# PROOF_HEAD, PROOF_QUESTION, PROOF_READER, PROOF_RESULT, PROOF_SCOPE, PROOF_EVIDENCE, PROOF_OWED and PROOF_POINT;
# 1 when the kind is a lower-case word and the head 7 to 40 hex.
_PROOF_TAKE_AWK='
    function proof_take(f, m,   i, j, p) {
      split("", p)
      for (i = m; i >= 2; i--) if (j = index(f[i], "=")) p[substr(f[i], 1, j - 1)] = substr(f[i], j + 1)
      PROOF_KIND = p["kind"]; PROOF_HEAD = p["head"]; PROOF_QUESTION = p["question"]; PROOF_READER = p["reader"]; PROOF_RESULT = p["result"]
      PROOF_SCOPE = p["scope"]; PROOF_EVIDENCE = p["evidence"]; PROOF_OWED = p["owed"]; PROOF_POINT = p["point"]
      '"$_PROOF_KIND_NORM"'
      return (PROOF_KIND ~ /^[a-z]+$/ && PROOF_HEAD ~ /^[0-9a-f]+$/ && length(PROOF_HEAD) >= 7 && length(PROOF_HEAD) <= 40)
    }'
# proof_awk -> awk `proof_fields(s)`: 1 when <s> is a `proved:` line at the first column, read by `proof_take`.
proof_awk() {
  printf '%s' "$_PROOF_TAKE_AWK"'
    function proof_fields(s,   f) { split("", f); return proof_take(f, s ~ /^proved:[ \t]/ ? split(s, f, /[ \t]+/) : 0) }
  '
}

# proof_bind_awk -> awk source over the finding events (`ref=<record>#<n>`) that bind a record's pass:
#
#     proof_fkv(line, key)    the value of a field of a finding event, else ""
#     proof_bound(line)       the `<record>#<n>` a finding event is keyed to, else ""
#     proof_binding(line)     1 when keyed to a finding and saying where it goes (`to=`)
#     proof_binds(line, rec)  1 when binding and keyed to a finding of <rec>
#     proof_defers(line)      1 for a deferral: the registration's, or a move to defer carrying the rating
#     proof_move_of(line)     `defer`, `fix` or `fixed` for a whole move, else ""
#     proof_move_row(line)    the <T> of a move to fixed, else ""
proof_bind_awk() {
  [ -n "${_LINE_FIELDS_AWK:-}" ] || bionic_need fields.sh line_value >/dev/null 2>&1
  printf '%s%s' "${_LINE_FIELDS_AWK:-}" '
    function proof_fkv(s, k) { return line_kv_of(s, k) }
    function proof_bound(s) { return (index(s, "run/v1|ev=finding|") == 1) ? proof_fkv(s, "ref") : "" }
    function proof_binding(s) { return proof_bound(s) != "" && proof_fkv(s, "to") != "" }
    function proof_binds(s, rec) { return proof_binding(s) && index(proof_bound(s), rec "#") == 1 }
    function proof_defers(s,   t) {
      t = proof_fkv(s, "to")
      return proof_bound(s) != "" && (t == "deferred" || (t == "defer" && proof_fkv(s, "severity") != ""))
    }
    function proof_move_of(s,   t) {
      if (proof_bound(s) == "") return ""
      t = proof_fkv(s, "to")
      if (proof_fkv(s, "by") == "" || proof_fkv(s, "at") !~ /^[0-9][0-9][0-9][0-9]-/) return ""
      if (t == "fixed") return (proof_fkv(s, "row") ~ /^T[0-9]+$/) ? "fixed" : ""
      if (t != "defer" && t != "fix") return ""
      return (proof_fkv(s, "words") != "" && proof_fkv(s, "why") != "") ? t : ""
    }
    function proof_move_row(s) { return (proof_fkv(s, "to") == "fixed" && proof_fkv(s, "row") ~ /^T[0-9]+$/) ? proof_fkv(s, "row") : "" }
  '
}

# The run's facts have one reader, lib/reader.sh. A fold is kept in this shell and in one file per plan, served only
# while the plan, its log and the reading libraries hash the same.

# When BIONIC_COUNT names a file, each counted place appends `<kind> <function>` to it.
_proof_count() { [ -z "${BIONIC_COUNT:-}" ] || printf '%s %s\n' "$1" "$2" 2>/dev/null >>"$BIONIC_COUNT" || :; }
_proof_count_send() {
  [ -n "${BIONIC_COUNT:-}" ] && [ ! /dev/stdout -ef /dev/null ] && _proof_held_dir || return 0
  _proof_count send "$1"
}
_proof_count_fresh() { [ "${_PROOF_FRESH:-}" = 1 ] || return 0; _proof_count judge _proof_facts; _PROOF_FRESH=2; }

_proof_reader_load() { bionic_need reader.sh reader_facts; }  # -> 0 once lib/reader.sh is loaded

# The files a fold depends on: every library the reader code of a kept fold can read, then the run's log.
_PROOF_FACTS_LIBS="reader.sh plan-read.sh log.sh line.sh fields.sh loader.sh proof.sh root.sh roots.sh seal.sh slots.sh time.sh units.sh worktree.sh"
_PROOF_FACTS_LAYOUT="facts+findings+inherited"   # the kept fold's layout, named last in every key
_PROOF_FACTS_KEY=""; _PROOF_FACTS_LOG=""; _PROOF_FACTS=""; _PROOF_FINDINGS=""; _PROOF_INHERITED=""; _PROOF_HELD_PLAN=""; _PROOF_HELD_FINDINGS=""; _PROOF_HELD_FACTS=""
# The kept file is served as the run's proofs under a key anyone can compute, so it lives only in a directory this
# user owns, no link, writable by no one else; each write keeps the newest _PROOF_FACTS_KEEP files. A deciding
# caller (_PROOF_FRESH) never reads or writes it.
_PROOF_FACTS_KEEP=16

_proof_facts() {  # <plan> -> the reader's standing facts of the plan's run, one `run/v1` line each, in fact order; exit 2 with one line on stderr when the fold fails
  if _proof_held_dir; then
    _proof_facts_held "${1:-}" || return 2
    _proof_facts_send; return
  fi
  local plan="${1:-}" log="" dir="" stamp key cdir cache="" tmp got evs rc=0 IFS=$' \t\n'
  local -a deps
  [ -f "$plan" ] || return 0
  _proof_reader_load || { printf '_proof_facts: lib/reader.sh cannot be loaded, so the facts of %s are not read\n' "$plan" >&2; return 2; }
  log="$(reader_log "$plan" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) dir="${log%/*}" ;;
    2) rc=0 ;;
    *) printf '_proof_facts: the lookup of the run log of %s exited %s, so its facts are not read\n' "$plan" "$rc" >&2; return 2 ;;
  esac
  # A file cksum cannot read leaves the key blind to its changes, so nothing is served or kept under it.
  deps=("$plan"); [ -z "$log" ] || [ ! -f "$log" ] || deps+=("$log")
  _proof_facts_libsum || :
  _proof_count_fresh; _proof_count sum _proof_facts
  stamp=""
  [ -z "$_PROOF_PLACE_LIBS" ] || { stamp="$(cksum "${deps[@]}" 2>/dev/null)" \
    && stamp="$(printf '%s\n' "$stamp" "$_PROOF_PLACE_LIBS" | cksum)" || stamp=""; }
  key="$plan $stamp $_PROOF_FACTS_LAYOUT"
  if [ "$_PROOF_FACTS_KEY" = "$key" ] && { [ -z "${_PROOF_FRESH:-}" ] || [ -n "$_PROOF_FACTS_LOG" ]; }; then _proof_facts_out; return; fi
  cdir="${TMPDIR:-/tmp}/bionic-facts-$(id -u 2>/dev/null)"
  [ -d "$cdir" ] || mkdir -p -m 700 "$cdir" 2>/dev/null
  if [ -n "$stamp" ] && [ -z "${_PROOF_FRESH:-}" ] && [ -O "$cdir" ] && [ -n "$(find "$cdir" -prune -type d ! -perm -020 ! -perm -002 2>/dev/null)" ]; then
    cache="$cdir/$(printf '%s' "$plan" | cksum | tr -c '0-9\n' '-')"
  fi
  # Key and body are read at once: another process may prune the file between two reads.
  if [ -n "$cache" ] && [ -f "$cache" ] && got="$(cat "$cache" 2>/dev/null)" && [ "${got%%$'\n'*}" = "$key" ] \
     && _proof_kept_split "$got"; then
    _PROOF_FACTS_LOG=""
  else
    evs=""; _PROOF_FACTS_LOG=1
    # pipefail: a stage killed in the pipe would leave a short read that exits 0.
    [ -z "$dir" ] || evs="$(set -o pipefail; reader_events "$plan")" || rc=$?
    [ "$rc" -ne 0 ] || _PROOF_FACTS="$( set -o pipefail; reader_events() { printf '%s\n' "$evs"; }; reader_facts "$plan" )" || rc=$?
    _PROOF_FINDINGS="$(awk -v t=finding 'index($0, "run/v1|ev=" t "|") == 1' <<PROOF_EVENTS
$evs
PROOF_EVENTS
)"
    [ -z "$_PROOF_FINDINGS" ] || _PROOF_FINDINGS="$_PROOF_FINDINGS"$'\n'
    _PROOF_INHERITED="$(awk 'index($0, "run/v1|ev=proof|kind=inherited|") == 1' <<PROOF_EVENTS
$evs
PROOF_EVENTS
)"
    [ -z "$_PROOF_INHERITED" ] || _PROOF_INHERITED="$_PROOF_INHERITED"$'\n'
  fi
  # A failed fold is short or empty; kept, it would say the run has no proof. It is an error, and nothing is kept.
  if [ "$rc" -ne 0 ]; then
    _PROOF_FACTS_KEY=""; _PROOF_FACTS_LOG=""; _PROOF_FACTS=""; _PROOF_FINDINGS=""; _PROOF_INHERITED=""
    printf '_proof_facts: lib/reader.sh exited %s folding the facts of %s; nothing is kept\n' "$rc" "$plan" >&2
    return 2
  fi
  [ -z "$_PROOF_FACTS" ] || _PROOF_FACTS="$_PROOF_FACTS"$'\n'
  _PROOF_FACTS_KEY="${stamp:+$key}"
  if [ -n "$cache" ] && tmp="$(mktemp "$cdir/.facts.XXXXXX" 2>/dev/null)"; then
    _proof_kept_write "$key" > "$tmp" && mv -f "$tmp" "$cache" 2>/dev/null || rm -f "$tmp"
    _proof_keep_sweep "$cdir" "$_PROOF_FACTS_KEEP"
  fi
  _proof_facts_out
}

# Inside a held command a fold is written once into the command's directory as `fold-`, `findings-`, `inherited-`,
# `made-` (its key) and `key-<id>` (the key at the last sum), read by path in every process. The log is summed only
# at the first ask, after an append (lib/log.sh `_log_moved` removes every `key-`) and at each judgment's entry.
_PROOF_HELD_ID=""; _PROOF_HELD_FOLD=""; _PROOF_FACTS_FILE=""; _PROOF_FACTS_TEXT=""; _PROOF_FACTS_LIBSUM=""
_proof_facts_held() {  # <plan> -> 0 with _PROOF_HELD_FOLD its fold's file (empty for no plan), _PROOF_FACTS_KEY, _PROOF_FINDINGS and _PROOF_INHERITED set; 2, one line on stderr, when the fold fails
  local plan="${1:-}" d="$_PROOF_HELD_DIR" id k="" m="" log="" key="" f ev rc=0 IFS=$' \t\n'
  _PROOF_HELD_FOLD=""
  [ -f "$plan" ] || return 0
  id="${plan//[^A-Za-z0-9._-]/%}"
  if [ "${#id}" -gt 200 ]; then id="$(cksum <<< "$plan")"; id="${id%% *}"; fi
  if [ "${_PROOF_FRESH:-}" != 1 ] && [ -f "$d/key-$id" ] && IFS= read -r k < "$d/key-$id" && [ -n "$k" ]; then
    if [ "$k" = "$_PROOF_FACTS_KEY" ] && [ "$_PROOF_HELD_ID" = "$d/$id" ]; then _PROOF_HELD_FOLD="$d/fold-$id"; return 0; fi
    # Another process's fold is taken only when its key ends in this process's own libraries.
    if _proof_facts_libsum && [ -n "$_PROOF_PLACE_LIBS" ] && [ "${k%" $_PROOF_PLACE_LIBS $_PROOF_FACTS_LAYOUT"}" != "$k" ] \
       && [ -f "$d/made-$id" ] && IFS= read -r m < "$d/made-$id" && [ "$m" = "$k" ]; then _proof_held_take "$d" "$id" "$k"; return 0; fi
  fi
  _proof_reader_load || { printf '_proof_facts: lib/reader.sh cannot be loaded, so the facts of %s are not read\n' "$plan" >&2; return 2; }
  log="$(reader_log "$plan" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) ;;
    2) rc=0; log="" ;;
    *) printf '_proof_facts: the lookup of the run log of %s exited %s, so its facts are not read\n' "$plan" "$rc" >&2; return 2 ;;
  esac
  _proof_count_fresh; _proof_count sum _proof_facts
  _proof_held_key "$plan" "$log"; key="$_PROOF_KEY"
  if [ -n "$key" ]; then
    if [ "$key" = "$_PROOF_FACTS_KEY" ] && [ "$_PROOF_HELD_ID" = "$d/$id" ] && [ -f "$d/fold-$id" ]; then
      printf '%s\n' "$key" > "$d/key-$id" 2>/dev/null; _PROOF_HELD_FOLD="$d/fold-$id"; return 0
    fi
    if [ -f "$d/made-$id" ] && IFS= read -r m < "$d/made-$id" && [ "$m" = "$key" ]; then
      printf '%s\n' "$key" > "$d/key-$id" 2>/dev/null; _proof_held_take "$d" "$id" "$key"; return 0
    fi
  fi
  # The one fold, from one read of the log; scratch names come from an exclusive create.
  ev=""
  if bionic_need root.sh bionic_new && bionic_new "$d/.events-$id"; then ev="$BIONIC_NEW"; else rc=2; fi
  if [ "$rc" -ne 0 ]; then :; elif [ -n "$log" ]; then reader_events "$plan" >| "$ev" 2>/dev/null || rc=$?; else : >| "$ev"; fi
  [ "$rc" -ne 0 ] || ( set -o pipefail; reader_events() { cat "$ev"; }; reader_facts "$plan" "$d/fold-$id.hot" "$key" ) > "$ev.f" || rc=$?
  [ "$rc" -ne 0 ] || { : > "$ev.n"; : > "$ev.i"; }
  [ "$rc" -ne 0 ] || awk -v fo="$ev.n" -v io="$ev.i" 'index($0, "run/v1|ev=finding|") == 1 { print > fo }
    index($0, "run/v1|ev=proof|kind=inherited|") == 1 { print > io }' "$ev" || rc=$?
  if [ "$rc" -eq 0 ]; then
    mv -f "$ev.f" "$d/fold-$id" && mv -f "$ev.n" "$d/findings-$id" && mv -f "$ev.i" "$d/inherited-$id" || rc=2
  fi
  [ -z "$ev" ] || rm -f "$ev" "$ev.f" "$ev.n" "$ev.i"
  if [ "$rc" -ne 0 ]; then
    _PROOF_FACTS_KEY=""; _PROOF_FACTS_LOG=""; _PROOF_HELD_ID=""; _PROOF_FINDINGS=""; _PROOF_INHERITED=""
    rm -f "$d/key-$id" "$d/made-$id"
    if [ -z "$ev" ]; then printf '_proof_facts: no scratch file could be made in %s to fold the facts of %s; nothing is kept\n' "$d" "$plan" >&2
    else printf '_proof_facts: lib/reader.sh exited %s folding the facts of %s; nothing is kept\n' "$rc" "$plan" >&2; fi
    return 2
  fi
  if [ -n "$key" ]; then printf '%s\n' "$plan" "$log" > "$d/deps-$id"; printf '%s\n' "$key" > "$d/made-$id" && printf '%s\n' "$key" > "$d/key-$id"
  else rm -f "$d/key-$id" "$d/made-$id"; fi
  _proof_held_take "$d" "$id" "$key" fold
}
# _proof_held_key <plan> <log> -> _PROOF_KEY and _PROOF_KEY_LEN, the last file's length; both empty when unsummable.
_proof_held_key() {
  local s
  _PROOF_KEY="" _PROOF_KEY_LEN=""
  _proof_facts_libsum || :
  [ -f "${2:-}" ] || set -- "$1"
  s="$(cksum "$@" 2>/dev/null)" && [ -n "$_PROOF_PLACE_LIBS" ] || return 1
  _PROOF_KEY="$1 ${s//$'\n'/ } $_PROOF_PLACE_LIBS $_PROOF_FACTS_LAYOUT"
  s="${s##*$'\n'}"; s="${s#* }"; _PROOF_KEY_LEN="${s%% *}"
}
# A held fold whose key matched before the command's own append is carried over the line written (lib/log.sh
# `_log_put`) when the log is its kept length plus that line.
_proof_own_key() {  # <id> <log> -> the held fold <id>'s key as its files stand now (`_proof_held_key`); 1 when it is no fold of <log>
  local p l
  { IFS= read -r p && IFS= read -r l; } < "$_PROOF_HELD_DIR/deps-$1" && [ "$l" -ef "$2" ] && _proof_count sum _proof_own && _proof_held_key "$p" "$l"
} 2>/dev/null
_proof_own_pre() {  # <log> <line> -> _PROOF_OWN (the appender's own), `<id> <kept length> <key>` for each held fold of <log> the log still matches
  local f m
  _PROOF_OWN=""
  # A finding, an inherited proof or a non-ASCII line is left to be folded again, wherever it stands in the text put.
  case $'\n'"$2" in *$'\n'"run/v1|ev=finding|"*|*$'\n'"run/v1|ev=proof|kind=inherited|"*|*[![:ascii:]]*) return 0 ;; esac
  _proof_held_dir || return 0
  for f in "$_PROOF_HELD_DIR"/deps-*; do
    f="${f##*/deps-}"
    IFS= read -r m < "$_PROOF_HELD_DIR/made-$f" && _proof_own_key "$f" "$1" && [ "$_PROOF_KEY" = "$m" ] && _PROOF_OWN="$_PROOF_OWN$f $_PROOF_KEY_LEN $m"$'\n'
  done 2>/dev/null
}
_proof_own_post() {  # <log> <the line written> -> each fold _PROOF_OWN names carried over the line
  local id m n f e="$2" d="$_PROOF_HELD_DIR"
  while IFS=" " read -r id n m; do
    _proof_own_key "$id" "$1" && [ "$_PROOF_KEY_LEN" = "$((n + ${#e} + 1))" ] && bionic_new "$d/.own-$id" || continue
    f=""; IFS= read -r -d '' f < "$d/fold-$id"
    if ( reader_events() { printf '%s%s\n' "$f" "$e"; }; reader_facts - "$d/fold-$id.hot" "$_PROOF_KEY" ) > "$BIONIC_NEW" && IFS= read -r f < "$d/made-$id" \
       && [ "$f" = "$m" ] && mv -f "$BIONIC_NEW" "$d/fold-$id"; then
      printf '%s\n' "$_PROOF_KEY" > "$d/made-$id"; printf '%s\n' "$_PROOF_KEY" > "$d/key-$id"
    else rm -f "$BIONIC_NEW"; fi
  done <<< "$_PROOF_OWN"
}
# _proof_facts_libsum -> 0 with _PROOF_FACTS_LIBSUM, _PROOF_PLACE_LIBS and _PROOF_DERIVE_LIBSUM summed once a process;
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
  _PROOF_PLACE_LIBS="${sums[$nr]:+${sums[$nr]} $sum}"
  _PROOF_DERIVE_LIBSUM="$sum"
  while [ "$i" -lt "${#deps[@]}" ]; do [ -n "${sums[$i]:-}" ] || { _PROOF_DERIVE_LIBSUM=""; break; }; _PROOF_DERIVE_LIBSUM="$_PROOF_DERIVE_LIBSUM ${sums[$i]}"; i=$((i + 1)); done
}
# _proof_held_take <dir> <id> <key> [fold] -> the held fold's files named and its findings read in.
_proof_held_take() {
  [ -n "${4:-}" ] || _proof_count held _proof_facts
  _PROOF_FACTS_KEY="$3"; _PROOF_FACTS_LOG=1; _PROOF_HELD_ID="$1/$2"; _PROOF_HELD_FOLD="$1/fold-$2"; _PROOF_FACTS=""
  _PROOF_FINDINGS=""; [ ! -f "$1/findings-$2" ] || IFS= read -r -d '' _PROOF_FINDINGS < "$1/findings-$2" || :
  _PROOF_INHERITED=""; [ ! -f "$1/inherited-$2" ] || IFS= read -r -d '' _PROOF_INHERITED < "$1/inherited-$2" || :
}

# proof_facts_at <plan> -> 0 with the facts and pending lines ready, in _PROOF_FACTS_FILE inside a held command, else
# _PROOF_FACTS_TEXT; 2 unreadable. Runs in the caller's shell.
proof_facts_at() {
  _PROOF_FACTS_FILE=""; _PROOF_FACTS_TEXT=""
  if _proof_held_dir; then _proof_facts_held "${1:-}" && _proof_out_at || return 2; return 0; fi
  _PROOF_FACTS_TEXT="$(_proof_facts "${1:-}")" || { _PROOF_FACTS_TEXT=""; return 2; }
}
# _proof_facts_awk <awk args…> -> awk over the ready facts, by file or on stdin; its exit is awk's.
_proof_facts_awk() {
  if [ -n "$_PROOF_FACTS_FILE" ]; then awk "$@" "$_PROOF_FACTS_FILE"; else printf '%s' "$_PROOF_FACTS_TEXT" | awk "$@"; fi
}
# _proof_facts_read <plan> <awk args…> -> the facts made ready and the awk run over them; 2 when they cannot be read
_proof_facts_read() {
  local plan="$1"; shift
  proof_facts_at "$plan" || return 2
  _proof_facts_awk "$@"
}

# The kept file: the key, the facts, the finding events, the inherited proofs, each part after a \036 line.
_proof_kept_write() {  # <key> -> the layout of the fold this shell holds
  printf '%s\n' "$1"; printf '%s' "$_PROOF_FACTS"; printf '\036\n%s' "$_PROOF_FINDINGS"; printf '\036\n%s' "$_PROOF_INHERITED"
}
_proof_kept_split() {  # <the layout, key line first> -> 0 with _PROOF_FACTS, _PROOF_FINDINGS and _PROOF_INHERITED set; 1, none set, when it is not whole
  local rest
  [ -n "$(printf '%s\n' "$1" | awk '$0 == "\036" { print 1; exit }')" ] || return 1
  # Split by awk: bash 3.2 matches `${v#*x}` over a long value in quadratic time.
  _PROOF_FACTS="$(printf '%s\n' "$1" | awk 'NR == 1 { next } $0 == "\036" { exit } { print }')"
  rest="$(printf '%s\n' "$1" | awk 'f { print } $0 == "\036" { f = 1 }')"
  _PROOF_FINDINGS="${rest%%$'\036'*}"; _PROOF_FINDINGS="${_PROOF_FINDINGS%$'\n'}"
  case "$rest" in *$'\036'*) _PROOF_INHERITED="${rest#*$'\036'}"; _PROOF_INHERITED="${_PROOF_INHERITED#$'\n'}" ;; *) _PROOF_INHERITED="" ;; esac
  [ -z "$_PROOF_FACTS" ] || _PROOF_FACTS="$_PROOF_FACTS"$'\n'
  [ -z "$_PROOF_FINDINGS" ] || _PROOF_FINDINGS="$_PROOF_FINDINGS"$'\n'
  [ -z "$_PROOF_INHERITED" ] || _PROOF_INHERITED="$_PROOF_INHERITED"$'\n'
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
  chmod 700 "$d" 2>/dev/null || { rm -rf "$d"; return 1; }
  BIONIC_HELD="$d"; export BIONIC_HELD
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
  local name="$1" key="$2" fn="$3" idx="" k p got="" out rc
  shift 3
  if [ -n "$key" ] && _proof_held_dir && _proof_derive_key "$key"; then
    key="$name"$'\035'"$_PROOF_DERIVE_KEY"; idx="$_PROOF_HELD_DIR/derive-$name"
    if [ -f "$idx" ]; then
      while IFS=$'\t' read -r k p; do [ "$k" != "$key" ] || got="$p"; done < "$idx"
      if [ -n "$got" ] && [ -f "$got" ]; then
        out=""; IFS= read -r -d '' out < "$got" || :
        printf '%s' "$out"; return 0
      fi
    fi
  fi
  _proof_count derive "$name ${idx:+${key//[[:space:]]/_}}${idx:--}"
  [ -n "$idx" ] || { "$fn" "$@"; return; }
  out="$("$fn" "$@"; printf 'x%s' "$?")"; rc="${out##*x}"; out="${out%x*}"
  if [ "$rc" = 0 ] && _proof_derive_file "$idx" "$out"; then
    # Whole on disk before the index names it.
    printf '%s\t%s\n' "$key" "$_PROOF_DERIVE_FILE" >> "$idx" 2>/dev/null || rm -f "$_PROOF_DERIVE_FILE"
  fi
  printf '%s' "$out"; return "$rc"
}
# _proof_derive_file <index> <answer> -> 0 with _PROOF_DERIVE_FILE a new file holding <answer>, made by lib/root.sh
# `bionic_new`: sibling subshells share $$ and, under bash 3.2, the same $RANDOM.
_PROOF_DERIVE_FILE=""
_proof_derive_file() {
  _PROOF_DERIVE_FILE=""
  bionic_need root.sh bionic_new && bionic_new "$1" || return 1
  if { printf '%s' "$2" >| "$BIONIC_NEW"; } 2>/dev/null; then _PROOF_DERIVE_FILE="$BIONIC_NEW"; return 0; fi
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
    "$_PROOF_HELD_DIR"/fold-*) [ ! -f "$_PROOF_HELD_DIR/made-${f##*/fold-}" ] || IFS= read -r k < "$_PROOF_HELD_DIR/made-${f##*/fold-}" || k="" ;;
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
# _proof_derive_ready <plan> -> 0 inside a held command with the facts ready for the key; 1 otherwise.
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
    ( set -o pipefail; _PROOF_READ_FILE="$_PROOF_HELD_FOLD" _PROOF_READ_PENDING="$p"
      reader_events() { cat "$_PROOF_READ_FILE"; printf '%s\n' "$_PROOF_READ_PENDING"; }; reader_facts - "$o.hot" "$_PROOF_FACTS_KEY" ) > "$tmp" \
      || { rm -f "$tmp"; return 2; }
    mv -f "$tmp" "$o" 2>/dev/null && printf '%s' "$k" > "$o.key" 2>/dev/null || { rm -f "$tmp"; return 2; }
  fi
  _PROOF_OUT_KEY="$k"; _PROOF_OUT_FILE="$o"; _PROOF_FACTS_FILE="$o"; READER_HELD_FILE="$o" READER_HELD_KEY="$_PROOF_FACTS_KEY"
}
# _proof_facts_send -> the held facts with the pending lines, printed; nothing to a caller sending them to /dev/null.
_proof_facts_send() {
  _proof_out_at || return 2
  [ -n "$_PROOF_FACTS_FILE" ] && [ ! /dev/stdout -ef /dev/null ] || return 0
  _proof_count_send _proof_facts
  cat "$_PROOF_FACTS_FILE"
}

# _proof_findings_load <plan> -> 0 with _PROOF_FINDINGS every finding event of the run; 2 fold failed. A held plan
# (`_proof_findings_hold`) is answered from the hold.
_proof_findings_load() {
  [ -f "${1:-}" ] || { _PROOF_FINDINGS=""; return 0; }
  if [ -n "${_PROOF_HELD_PLAN:-}" ] && [ "$_PROOF_HELD_PLAN" = "$1" ]; then _PROOF_FINDINGS="$_PROOF_HELD_FINDINGS"; return 0; fi
  _proof_facts "$1" >/dev/null
}

# _proof_findings_hold <plan> -> 0 with the fold and findings held in this shell, across reads that write no event.
_proof_findings_hold() {
  _PROOF_HELD_PLAN=""; _PROOF_HELD_FINDINGS=""; _PROOF_HELD_FACTS=""
  [ -n "${1:-}" ] || return 0
  _proof_findings_load "$1" || return 2
  _PROOF_HELD_FINDINGS="$_PROOF_FINDINGS"; _PROOF_HELD_FACTS="$_PROOF_FACTS"; _PROOF_HELD_PLAN="$1"
  _PROOF_HELD_FACTS_FILE=""; ! _proof_held_dir || _PROOF_HELD_FACTS_FILE="$_PROOF_HELD_FOLD"
}
# _proof_held_facts_at <plan> -> 0 with the held facts ready; 1 when none are held or a proof is pending.
_PROOF_HELD_FACTS_FILE=""
_proof_held_facts_at() {
  _proof_dry_step
  [ -n "${_PROOF_HELD_PLAN:-}" ] && [ "$_PROOF_HELD_PLAN" = "${1:-}" ] && [ -z "${_PROOF_PENDING:-}$_PROOF_DRY$_PROOF_DRY_BAD" ] || return 1
  _PROOF_FACTS_FILE="${_PROOF_HELD_FACTS_FILE:-}"; _PROOF_FACTS_TEXT=""
  if [ -n "$_PROOF_FACTS_FILE" ]; then READER_HELD_FILE="$_PROOF_FACTS_FILE" READER_HELD_KEY="$_PROOF_FACTS_KEY"
  else _PROOF_FACTS_TEXT="${_PROOF_HELD_FACTS:-}"; fi
}

_proof_keep_sweep() {  # <dir> <n> -> the newest <n> files of <dir> are left, the rest removed; a directory is no file
  ls -tp "$1" 2>/dev/null | sed -e '/\/$/d' -e "1,${2}d" | while IFS= read -r f; do rm -f "$1/$f"; done
}

# The run's place, asked at session start and by every hook under a deadline: proof_step_held keeps it, with the
# order and sessions answers (`order.`, `sessions.`), in a held file of its own directory, keyed by the plan, its log
# and the libraries. A deciding caller (_PROOF_FRESH) never reads that file: it folds the log, kept in this shell.
_PROOF_STEP_KEEP=128
_PROOF_PLACE_LIBS=""; _PROOF_PLACE_DIR=""; _PROOF_PLACE_MEMO_KEY=""; _PROOF_PLACE_MEMO=""
proof_step_held() {  # <plan> -> n=<step> when one stands, state=open|delivered|abandoned, approved=1|0; exit 2, one line on stderr, when the fold fails
  local plan="${1:-}" log="" dir="" f stamp key held="" got ev tmp k rc=0 IFS=$' \t\n'
  local -a deps
  _PROOF_PLACE=""; _PROOF_PLACE_ORDER=""; _PROOF_PLACE_SESSIONS=""
  [ -f "$plan" ] || return 0
  _proof_reader_load || { printf 'proof_step_held: lib/reader.sh cannot be loaded, so the place of %s is not read\n' "$plan" >&2; return 2; }
  log="$(reader_log "$plan" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) dir="${log%/*}" ;;
    2) rc=0 ;;
    *) printf 'proof_step_held: the lookup of the run log of %s exited %s, so its place is not read\n' "$plan" "$rc" >&2; return 2 ;;
  esac
  if [ -z "$_PROOF_PLACE_LIBS" ]; then
    _proof_facts_libsum || :
    _PROOF_PLACE_DIR="${TMPDIR:-/tmp}/bionic-place-${UID:-0}"
    [ -d "$_PROOF_PLACE_DIR" ] || mkdir -p -m 700 "$_PROOF_PLACE_DIR" 2>/dev/null
    [ -O "$_PROOF_PLACE_DIR" ] && [ -n "$(find "$_PROOF_PLACE_DIR" -prune -type d ! -perm -020 ! -perm -002 2>/dev/null)" ] \
      || _PROOF_PLACE_DIR=""
  fi
  # Inside a held command the place is read from the command's files, kept under the fold's key.
  if _proof_held_dir; then
    ! _proof_dry_refused || return 2
    _PROOF_PENDING="" proof_facts_at "$plan" || rc=$?
    if [ "$rc" -eq 0 ] && [ -n "$_PROOF_FACTS_KEY" ] && [ "$_PROOF_PLACE_MEMO_KEY" = "$_PROOF_FACTS_KEY|$_PROOF_DRY|held" ]; then
      _proof_place_split "$_PROOF_PLACE_MEMO"; printf '%s\n' "$_PROOF_PLACE"; return 0
    fi
    [ "$rc" -ne 0 ] || reader_fold_load "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_KEY" || rc=2
    if [ "$rc" -eq 0 ]; then
      reader_v_step "$plan"; got="$READER_STEP"$'\n'approved=1
      reader_v_approved "$plan" step3 || got="${got%1}0"
      got="$got"$'\n'"$( set -o pipefail; reader_facts() { printf '%s' "$READER_FOLD"; }
        reader_q_order "$plan" | sed 's/^/order./' || exit; reader_q_sessions "$plan" | sed 's/^/sessions./' )" || rc=$?
    fi
    if [ "$rc" -ne 0 ]; then
      printf 'proof_step_held: lib/reader.sh exited %s reading the place of %s; nothing is kept\n' "$rc" "$plan" >&2; return 2
    fi
    [ -z "$_PROOF_FACTS_KEY" ] || { _PROOF_PLACE_MEMO_KEY="$_PROOF_FACTS_KEY|$_PROOF_DRY|held"; _PROOF_PLACE_MEMO="$got"; }
    _proof_place_split "$got"; printf '%s\n' "$_PROOF_PLACE"; return 0
  fi
  # The log is summed less its turns' ends (`reader_log_stamp`): a stop event comes at every turn.
  deps=("$plan")
  stamp="$(cksum "${deps[@]}" 2>/dev/null)" || stamp=""
  if [ -n "$stamp" ] && [ -n "$log" ] && [ -f "$log" ]; then
    _proof_count sum proof_step_held
    f="$(reader_log_stamp "$log")" && stamp="$stamp run.log less its stop events $f" || stamp=""
  fi
  key="$plan ${stamp//$'\n'/ } $_PROOF_PLACE_LIBS"
  # A step pending in an advance's own judgment is neither read from the held file nor kept in it.
  ! _proof_dry_refused || return 2
  if [ -n "$stamp" ] && [ -n "$_PROOF_PLACE_LIBS" ] && [ -n "$_PROOF_PLACE_DIR" ] && [ -z "$_PROOF_DRY" ] && [ -z "${_PROOF_FRESH:-}" ]; then
    held="${plan//[^A-Za-z0-9._-]/%}"; [ "${#held}" -le 200 ] || { held="$(cksum <<< "$plan")"; held="${held%% *}"; }
    held="$_PROOF_PLACE_DIR/$held"
  fi
  if [ -n "${_PROOF_FRESH:-}" ] && [ -n "$stamp" ] && [ "$_PROOF_PLACE_MEMO_KEY" = "$key|$_PROOF_DRY" ]; then
    _proof_place_split "$_PROOF_PLACE_MEMO"; printf '%s\n' "$_PROOF_PLACE"; return 0
  fi
  if [ -n "$held" ] && [ -f "$held" ] && { IFS= read -r k; got=""; while IFS= read -r f; do got="$got$f"$'\n'; done; } < "$held" \
     && [ "$k" = "$key" ] && [ -n "$got" ]; then
    _proof_place_split "$got"; printf '%s\n' "$_PROOF_PLACE"; return 0
  fi
  ev=""; [ -z "$dir" ] || ev="$(reader_events "$plan")" || rc=$?
  [ -z "$_PROOF_DRY" ] || ev="${ev:+$ev$'\n'}$_PROOF_DRY"
  [ "$rc" -ne 0 ] || got="$( set -o pipefail; reader_events() { printf '%s\n' "$ev"; }
    reader_q_step "$plan" || exit; if reader_q_approved "$plan" step3; then echo approved=1; else [ "$?" -eq 1 ] || exit; echo approved=0; fi
    reader_q_order "$plan" | sed 's/^/order./' || exit; reader_q_sessions "$plan" | sed 's/^/sessions./' )" || rc=$?
  if [ "$rc" -ne 0 ]; then
    printf 'proof_step_held: lib/reader.sh exited %s reading the place of %s; nothing is kept\n' "$rc" "$plan" >&2; return 2
  fi
  if [ -n "$held" ] && tmp="$(mktemp "$_PROOF_PLACE_DIR/.held.XXXXXX" 2>/dev/null)"; then
    printf '%s\n%s\n' "$key" "$got" > "$tmp" && mv -f "$tmp" "$held" 2>/dev/null || rm -f "$tmp"
    _proof_keep_sweep "$_PROOF_PLACE_DIR" "$_PROOF_STEP_KEEP"
  fi
  [ -z "${_PROOF_FRESH:-}" ] || [ -z "$stamp" ] || { _PROOF_PLACE_MEMO_KEY="$key|$_PROOF_DRY"; _PROOF_PLACE_MEMO="$got"; }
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

_proof_ask() {  # <plan> <reader question's function> [args] -> its answer and exit, over the facts _proof_facts keeps
  local plan="$1" facts; shift
  proof_facts_at "$plan" || return
  _proof_reader_load || return 1
  if [ -n "$_PROOF_FACTS_FILE" ]; then
    reader_fold_load "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_KEY" || return 2
    case "$1" in
      reader_q_step) reader_v_step "$2"; printf '%s\n' "$READER_STEP"; return 0 ;;
      reader_q_approved) reader_v_approved "$2" "${3:-}"; return ;;
    esac
    ( reader_facts() { printf '%s' "$READER_FOLD"; }; "$@" ); return
  fi
  facts="$_PROOF_FACTS_TEXT"
  ( reader_facts() { printf '%s' "$facts"; }; "$@" )
}

# proof_fact_awk -> awk `proof_fact()`, `proof_take` of a proof event, and `proof_fact_line()`, its `proved:` line.
proof_fact_awk() {
  _proof_reader_load
  printf '%s' "$_READER_AWK$_PROOF_TAKE_AWK"'
    function proof_fact(   f, i, m) {
      split("", f); if (ev() == "proof") for (m = i = NF; i >= 2; i--) f[i] = $i
      return proof_take(f, m)
    }
    function proof_fact_line(   l) {
      l = "proved: kind=" line_kv("kind") " head=" PROOF_HEAD " at=" line_kv("at") " evidence=" PROOF_EVIDENCE
      if (PROOF_QUESTION != "") l = l " question=" PROOF_QUESTION " reader=" PROOF_READER " result=" PROOF_RESULT " scope=" PROOF_SCOPE
      else if (PROOF_RESULT != "") l = l " result=" PROOF_RESULT
      if (PROOF_OWED != "") l = l " owed=" PROOF_OWED
      if (line_kv("run") != "") l = l " run=" line_kv("run") " head=" PROOF_HEAD " rc=" line_kv("rc")
      if (PROOF_POINT != "") l = l " point=" PROOF_POINT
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
# proof_fact_lines [<facts file>] < facts -> each proof among the facts as `proof_lines` prints it.
proof_fact_lines() {
  awk 'index($0, "run/v1|ev=proof|") == 1' "$@" | awk -F'|' "$(proof_fact_awk)"'proof_fact() { print proof_fact_line() }'
}
_proof_facts_proofs() {
  if [ -n "$_PROOF_FACTS_FILE" ]; then proof_fact_lines "$_PROOF_FACTS_FILE"
  elif [ -n "$_PROOF_FACTS_TEXT" ]; then printf '%s' "$_PROOF_FACTS_TEXT" | proof_fact_lines; fi
}

# proof_points <plan> -> `<row><TAB><head><TAB><evidence><TAB><owed>` per point proof, a row's newest last.
proof_points() {
  local pl
  pl="$(proof_lines "${1:-}")" || return 2
  printf '%s\n' "$pl" | awk "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "point" && PROOF_POINT != "" { printf "%s\t%s\t%s\t%s\n", PROOF_POINT, PROOF_HEAD, PROOF_EVIDENCE, PROOF_OWED }'
}

# proof_last <plan> <kind> [<question>] -> the head of the newest standing proof of <kind> (and <question>).
proof_last() {
  _proof_last_read "$1" "$2" head "${3:-}"
}

# proof_last_line <plan> <kind> [<question>] -> that proof's line whole, for a refusal to quote.
proof_last_line() {
  _proof_last_read "$1" "$2" line "${3:-}"
}

# proof_chain_head <plan> <question> -> `<head> proof` or `<head> waiver`, the later of the question's last two links.
proof_chain_head() {
  local facts
  [ -f "${1:-}" ] && [ -n "${2:-}" ] || return 0
  facts="$(_proof_ask "$1" reader_q_reviews "$1")" || return 2
  printf '%s' "$facts" | awk -F'|' -v q="$2" "$(proof_fact_awk)"'
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION == q { h = PROOF_HEAD; w = "proof"; next }
    ev() == "waiver" && line_kv("question") == q {
      wh = line_kv("head"); if (wh ~ /^[0-9a-f]+$/ && length(wh) >= 7 && length(wh) <= 40) { h = wh; w = "waiver" }
    }
    END { if (h != "") print h " " w }'
}

# proof_floor_absent <plan> -> `no regression proof on this plan yet`, exit 0, when the log holds none; else 1.
proof_floor_absent() {
  [ -n "$(proof_last "${1:-}" regression)" ] && return 1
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
# evidence; `A key` the newest approval's head.
_PROOF_INDEX=""; _PROOF_HIT=""
_proof_index() {
  proof_facts_at "$1" || return 2
  _PROOF_INDEX=$'\n'"$(_proof_derive proof_index "$1" _proof_index_made)"$'\n' || return 2
}
_proof_index_made() {
  _proof_facts_awk -F'|' "$(proof_fact_awk)"'
    BEGIN { S = "\037" }
    proof_fact() {
      n++; v = PROOF_HEAD S PROOF_OWED S PROOF_EVIDENCE S proof_fact_line(); L[PROOF_KIND S] = v
      if (PROOF_QUESTION != "") L[PROOF_KIND S PROOF_QUESTION] = v
      if (PROOF_KIND == "check") C[PROOF_HEAD] = n S (PROOF_RESULT == "fail") S PROOF_EVIDENCE
      next
    }
    ev() == "approval" { A[line_kv("key")] = line_kv("head") }
    END { for (k in L) print "L" S k S L[k]; for (k in C) print "C" S k S C[k]; for (k in A) print "A" S k S A[k] }'
}
_proof_index_find() {  # <entry> -> 0 with _PROOF_HIT the fields of that entry of _PROOF_INDEX; 1, it empty, when it holds none
  local i="${_PROOF_INDEX#*$'\n'"$1"$'\037'}"
  _PROOF_HIT=""; [ "$i" != "$_PROOF_INDEX" ] || return 1
  _PROOF_HIT="${i%%$'\n'*}"
}

# proof_pass_conflict <plan> <record path> <head> -> `head <h>` when a reading of the path stands at another head,
# else `settled <head>` when a finding event names it: a finding event binds one pass per path. Nothing admits it.
proof_pass_conflict() {
  local ev pl
  [ -f "$1" ] || return 0
  _proof_findings_load "$1" || return 2; ev="$_PROOF_FINDINGS"
  pl="$(proof_lines "$1")" || return 2
  { printf '%s\n\034\n' "$ev"; [ -z "$pl" ] || printf '%s\n' "$pl"; } | awk -v rec="$2" -v head="$3" "$(proof_awk)$(proof_bind_awk)"'
    $0 == "\034" { proofs = 1; next }
    !proofs { if (proof_binds($0, rec)) child = 1; next }
    proof_fields($0) && PROOF_QUESTION != "" { if (PROOF_EVIDENCE == rec && PROOF_HEAD != head && other == "") other = PROOF_HEAD }
    END { if (other != "") print "head " other; else if (child) print "settled " head }'
}

# proof_readings_derived <plan> <tree> -> `<evidence><TAB><written result><TAB><derived result>` per reading, nothing
# when no finding event binds and none is fixed; 2 unreadable. The commit wall is handed these, so wall and judge agree.
proof_readings_derived() {
  # What the gate is handed is part of its verdict, so it is read from the log.
  local _PROOF_FRESH=1 plan="${1:-}" tree="${2:-}" droot="" k a b c d tab="" nl fixed="" ev pl
  [ -f "$plan" ] || return 0
  nl=$'\n'
  _proof_findings_load "$plan" || return 2; ev="$_PROOF_FINDINGS"
  pl="$(proof_lines "$plan")" || return 2
  if [ -n "$tree" ]; then
    _proof_roots_load
    ! declare -F docs_root >/dev/null 2>&1 || droot="$(docs_root "$tree" 2>/dev/null)"
    fixed="$(proof_fixed "$plan" "$tree")" || return 2
  fi
  while IFS='	' read -r k a b c d; do
    case "$k" in
      S) tab="$tab$a	$b$nl" ;;
      R) PROOF_DERIVED="$c"
         _proof_fixed_var "$fixed" "$a" "$d" "$tree"
         if { [ "$b" = 1 ] || [ -n "$_PROOF_FIXED_IDS" ]; } && [ -n "$droot" ] && [ -f "$droot/$a" ]; then
           _proof_reading_derive "$droot" "$a" "$c" "$tab" "$_PROOF_FIXED_IDS"
         fi
         printf '%s\t%s\t%s\n' "$a" "$c" "$PROOF_DERIVED"; tab="" ;;
    esac
  done <<PROOF_READINGS
$(printf '%s\n\034\n%s\n' "$ev" "$pl" | PROOF_HAS_FIXED="${fixed:+1}" awk "$(proof_awk)$(proof_bind_awk)"'
    $0 == "\034" { proofs = 1; next }
    !proofs {
      if (!proof_binding($0)) next
      nbind++; id = proof_bound($0); ids[id] = 1
      m = proof_move_of($0); if (m != "") mv[id] = m
      next
    }
    proof_fields($0) && PROOF_KIND == "review" && PROOF_QUESTION != "" && PROOF_EVIDENCE != "" && !((PROOF_EVIDENCE SUBSEP PROOF_RESULT) in seen) {
      seen[PROOF_EVIDENCE SUBSEP PROOF_RESULT] = 1; nr++; rev[nr] = PROOF_EVIDENCE; rres[nr] = PROOF_RESULT; rhead[nr] = PROOF_HEAD
    }
    END {
      if (!nbind && ENVIRON["PROOF_HAS_FIXED"] == "") exit
      for (i = 1; i <= nr; i++) {
        hit = 0; p = rev[i] "#"
        for (id in ids) if (index(id, p) == 1) { hit = 1; print "S\t" id "\t" (id in mv ? mv[id] : "-") }
        print "R\t" rev[i] "\t" hit "\t" rres[i] "\t" rhead[i]
      }
    }')
PROOF_READINGS
}

_proof_roots_load() { bionic_need roots.sh docs_root; bionic_need roots.sh config_value; return 0; }

_proof_prose_load() { bionic_need prose.sh prose_path; bionic_need prose.sh prose_list; return 0; }

# proof_state <plan> <tree> -> whether the last regression proof stands at the working head (`proof_branch_head`):
#
#     covered<TAB><head>       the proof names the working head and its run left nothing red
#     owed<TAB><suites>        the proof names the working head, and these suites its run left red
#     uncovered<TAB><reason>   anything else: the first commit past the last whole run no landing proves, a head off
#                              this history, or the question that could not be answered
#
# The one place that runs git for the floor's state, through `_proof_floor_judge`. Uncovered is the safe direction.
proof_state() {
  local plan="$1" tree="$2" c wb st
  st="$(proof_floor_absent "$plan")" && { printf 'uncovered\t%s\n' "$st"; return 0; }
  _proof_run_load
  wb="$(plan_working_branch "$plan")"
  [ -n "$wb" ] || { printf 'uncovered\tthe plan names no working-branch\n'; return 0; }
  c="$(proof_branch_head "$plan" "$tree")" \
    || { printf 'uncovered\tthe working branch %s names no commit here\n' "$wb"; return 0; }
  st="$(_proof_floor_judge "$plan" "$tree" "$c")"
  case "$st" in
    covered) printf 'covered\t%s\n' "$c" ;;
    *) printf '%s\n' "$st" ;;
  esac
}

# proof_head <plan> <tree> [<head>] -> what proves <head> (the working head when none), one item a line, oldest first:
#
#     whole <F> rc=<rc|-> owed=<suites|->        each whole run whose head is in <head>'s history
#     run <head> rc=<rc> [answers=] [why=] [reason=]   each whole run at a head in that history: a run line
#                                                 naming what it answers or the person's reason
#     landing <commit> row=<id|-> suites=<a,b|-> <prose|release|green|red|none>
#                                                 each first-parent commit past the last whole run (`_proof_past_f`)
#     state <proof_head_state's answer>           last
#
# Exit 0 when proved, 1 otherwise, 2 when the plan or its facts cannot be read. Every reader of whether a head is
# proved asks this or `proof_head_state`, so the list and the state come from one judge.
proof_head() {
  local plan="${1:-}" tree="${2:-}" c="" facts st rc
  [ -f "$plan" ] || { printf 'proof_head: %s is not a plan file\n' "$plan" >&2; return 2; }
  if [ -n "${3:-}" ]; then c="$(git -C "$tree" rev-parse --verify -q "${3}^{commit}" 2>/dev/null)" || c=""
  else c="$(proof_branch_head "$plan" "$tree")" || c=""; fi
  facts="$(_proof_ask "$plan" reader_facts "$plan")" || { printf 'proof_head: the facts of %s could not be read\n' "$plan" >&2; return 2; }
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
  # The landings are listed only past a whole run this head descends from; any other head has none to list.
  [ -z "$c" ] || ! _proof_floor_base "$plan" "$tree" || [ "$_PF_H" = "$c" ] \
    || ! git -C "$tree" merge-base --is-ancestor "$_PF_H" "$c" 2>/dev/null || _proof_past_f "$plan" "$tree" "$_PF_H" "$c" "" list
  printf 'state %s\n' "$st"
  return "$rc"
}

# proof_head_state <plan> <tree> [<head>] -> the state of <head> (the working head when none), one line: `proved`
# (no red of the last whole run open, every commit past it excused or green on its own suites), `owed <suites>` (a red
# the whole run left that no later landing greened) or `unproved <reason>`. Exit 0 proved, 1 otherwise, 2 no plan.
proof_head_state() {
  local plan="${1:-}" tree="${2:-}" c="${3:-}" st
  [ -f "$plan" ] || { printf 'proof_head_state: %s is not a plan file\n' "$plan" >&2; return 2; }
  st="$(proof_floor_absent "$plan")" && { printf 'unproved %s\n' "$st"; return 1; }
  [ -n "$c" ] || c="$(proof_branch_head "$plan" "$tree")" \
    || { printf 'unproved the working branch names no commit here\n'; return 1; }
  _proof_head_judged "$plan" "$tree" "$c"
}
# _proof_head_judged <plan> <tree> <commit> -> `proof_head_state`'s answer, for a caller that has read the regression
# proof already: the tick and the sitrep reach it through `facts_state` under a ceiling of program starts.
_proof_head_judged() {
  local st
  st="$(_proof_floor_judge "$1" "$2" "$3" 2>/dev/null | awk 'NR == 1')"
  case "$st" in
    covered) printf 'proved\n'; return 0 ;;
    owed"	"?*) printf 'owed %s\n' "${st#owed	}" ;;
    uncovered"	"?*) printf 'unproved %s\n' "${st#uncovered	}" ;;
    *) printf 'unproved the judge gave no answer at %.12s\n' "$3" ;;
  esac
  return 1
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
# on the head's first-parent chain, <n> commits past it; red (owed suites), covered by `_proof_past_f` (`moved-no-code`,
# `proved`, `-`), uncovered (the commits left) or none (`failed`, `passed`, `absent`). 2 unreadable.
proof_stands() {
  local h="${3:-}"
  [ -n "$h" ] || h="$(proof_branch_head "$1" "$2" 2>/dev/null)" || h=""
  _proof_tree_key "$1" "$2" "$h" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_stands "$_PROOF_TREE_KEY" _proof_stands_made "$1" "$2" "$h"
}
_proof_stands_made() {
  local plan="$1" tree="$2" c="" pl inh runs f o fc n=-1 newest="" newest_owed="" walk x
  [ -z "${3:-}" ] || c="$(git -C "$tree" rev-parse --verify -q "${3}^{commit}" 2>/dev/null)" || c=""
  pl="$(proof_lines "$plan")" || return 2
  inh="$(proof_inherited "$plan")" || return 2
  runs="$(printf '%s\n' "$pl" | awk "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "regression" { r[++k] = PROOF_HEAD "\t" (PROOF_OWED == "" ? "-" : PROOF_OWED) }
    END { for (i = k; i >= 1; i--) print r[i] }')"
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
    [ -z "$newest" ] || { x=passed; [ -z "$(_proof_less_inherited "$newest_owed" "$inh")" ] || x=failed; }
    printf 'none\t%s\t-\t%s\n' "${newest:--}" "$x"; return 0
  fi
  o="$(_proof_less_inherited "$o" "$inh")"
  [ -z "$o" ] || { printf 'red\t%s\t%s\t%s\n' "$fc" "$n" "$o"; return 0; }
  [ "$n" != 0 ] || { printf 'covered\t%s\t0\t-\n' "$fc"; return 0; }
  walk="$(_proof_past_f "$plan" "$tree" "$fc" "$c" "" list)" || walk=""
  printf '%s\n' "$walk" | awk -v f="$fc" -v n="$n" '
    $1 == "landing" { k++; s = $NF; if (s == "green") pr = 1; else if (s != "prose" && s != "release") u = u (u == "" ? "" : ",") $2 }
    END {
      if (k != n) printf "uncovered\t%s\t%s\t-\n", f, n
      else if (u != "") printf "uncovered\t%s\t%s\t%s\n", f, n, u
      else printf "covered\t%s\t%s\t%s\n", f, n, (pr ? "proved" : "moved-no-code") }'
}

# _proof_less_inherited <owed> <inherited> -> <owed> less <inherited>.
_proof_less_inherited() {
  [ -n "$1" ] && [ -n "$2" ] || { [ -z "$1" ] || printf '%s\n' "$1"; return 0; }
  PROOF_I=",$2," awk -F, '{ for (i = 1; i <= NF; i++) if ($i != "" && !index(ENVIRON["PROOF_I"], "," $i ",")) o = o (o == "" ? "" : ",") $i; if (o != "") print o }' <<PROOF_OWED_IN
$1
PROOF_OWED_IN
}

# proof_whole_text <plan> <tree> [<head>] -> `proof_stands` in words: only a covered head reads `green at` first.
proof_whole_text() {
  local h="${3:-}"
  [ -n "$h" ] || h="$(proof_branch_head "$1" "$2" 2>/dev/null)" || h=""
  _proof_tree_key "$1" "$2" "$h" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive proof_whole_text "$_PROOF_TREE_KEY" _proof_whole_made "$1" "$2" "$h"
}
_proof_whole_made() {
  local st f n d l k names x rest
  rest="$(proof_stands "$1" "$2" "${3:-}")"
  st="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"; f="${rest%%$'\t'*}"; rest="${rest#*$'\t'}"
  n="${rest%%$'\t'*}"; d="${rest#*$'\t'}"
  if [ "$n" = 1 ]; then l='1 landing'; else l="$n landings"; fi
  case "$st" in
    covered)
      case "$n:$d" in
        0:*) printf 'green at %.8s\n' "$f" ;;
        *:moved-no-code) printf 'green at %.8s, %s since moved no code\n' "$f" "$l" ;;
        *) printf 'green at %.8s, %s since\n' "$f" "$l" ;;
      esac ;;
    uncovered)
      x="${d//[!,]/}"; k=$((${#x} + 1)); names="${d:0:8}"; [ "$k" = 1 ] || names="$names and $((k - 1)) more"
      [ "$d" != - ] || { k='?'; names=unread; }
      printf '%s of %s not covered since green at %.8s: %s\n' "$k" "$l" "$f" "$names" ;;
    red)
      case "$n" in 0) printf 'red at %.8s\n' "$f" ;; *) printf 'red at %.8s, %s before this head\n' "$f" "$l" ;; esac ;;
    none)
      case "$d" in
        failed) printf "red at %.8s, not in this head's history\n" "$f" ;;
        passed) printf "no whole run in this head's history; the newest, at %.8s, passed\n" "$f" ;;
        *) printf 'none\n' ;;
      esac ;;
    *) printf "the run's facts cannot be read\n" ;;
  esac
}

# proof_settled <plan> <head> -> 0 when the newest settlement, the release approval's word that the record proves a
# head, names <head>; one at any other head is stale.
proof_settled() {
  local h
  h="$(_proof_approved_head "${1:-}" settlement 2>/dev/null)" || return 1
  [ -n "${2:-}" ] && [ "$h" = "$2" ]
}

# proof_merge_ask <plan> <tree> <head> -> exit 0, printing the suite's state (and the judge's reason), when the floor
# is covered or uncovered with no green pass and no settlement at <head>; 1 when one stands; 2, printing the owed
# suites, when it is owed. A fresh reviews part is judged at its parent (`proof_part_base`).
proof_merge_ask() {
  local plan="$1" tree="$2" head="$3" at st
  st="$(_proof_floor_judge "$plan" "$tree" "$head" 2>/dev/null | awk 'NR == 1')"
  case "$st" in
    covered|uncovered"	"*) : ;;
    owed"	"?*) printf '%s\n' "${st#owed	}"; return 2 ;;
    *) return 1 ;;
  esac
  at="$(proof_part_base "$plan" "$tree" "$head")"
  proof_settled "$plan" "$head" && return 1
  [ "$at" = "$head" ] || ! proof_settled "$plan" "$at" || return 1
  at="$(proof_stands "$plan" "$tree" "$at")"
  case "${at%%$'\t'*}:${at##*$'\t'}" in covered:-|covered:moved-no-code) return 1 ;; esac
  case "$st" in
    uncovered"	"?*) printf '%s; %s\n' "$(proof_whole_text "$plan" "$tree" "$head")" "${st#uncovered	}" ;;
    *) proof_whole_text "$plan" "$tree" "$head" ;;
  esac
}

# proof_settle_asked <plan> <tree> <head> -> 0 when a recorded whole run leaves <head> asking the person's word
# (`proof_merge_ask`): the release card asks the release on it, approve admits it, and the approval writes the settlement.
proof_settle_asked() {
  [ -n "${3:-}" ] && [ "$(proof_regression "$1")" != no ] && ! proof_floor_absent "$1" >/dev/null \
    && proof_merge_ask "$1" "$2" "$3" >/dev/null 2>&1
}

# proof_owed_needs <suites> -> the exit of a red floor: a fix row with <suites> landed green, then the pass.
proof_owed_needs() {
  printf 'needs: the pass — a fix row for %s, then the pass (session-poker.sh regression-run --for <row>)\n' "${1:-the red suites}"
}

# proof_merge_decision <plan> <tree> <head> -> the decision number the newest release card at <head> gives
# `approve:release`, exit 0; exit 1 while no card at <head> holds it.
proof_merge_decision() {
  local plan="$1" tree="$2" head="$3" dir n
  _proof_roots_load
  declare -F docs_root >/dev/null 2>&1 && [ -n "$head" ] || return 1
  dir="$(docs_root "$tree" 2>/dev/null)/record/$(proof_plan_slug "$plan" 2>/dev/null)"
  [ -d "$dir" ] || return 1
  # shellcheck disable=SC2012  # page names are release-approval-<hex>[-<n>].md, no blank or line break in any
  n="$(ls -t "$dir"/release-approval-"${head:0:8}"*.md 2>/dev/null | while IFS= read -r f; do
    /usr/bin/grep -q "^release-approval/v1|plan=.*|head=$head|" "$f" 2>/dev/null || continue
    sed -n 's/^release-approval\/v1|dec=\([0-9][0-9]*\)|key=approve:release|.*/\1/p' "$f" 2>/dev/null | head -1
    break
  done)"
  [ -n "$n" ] || return 1
  printf '%s\n' "$n"
}

# proof_unproved_needs <plan> <tree> <head> [<step>] -> the exit of a merge with no whole run at <head>: at step 7 the
# pass the orchestrator starts, at step 8 or none the card's reply, `<n>` while no card at the head holds the key.
proof_unproved_needs() {
  local plan="$1" tree="$2" head="$3" step="${4:-}" n
  if [ "$step" = 7 ]; then
    printf 'needs: the pass — the orchestrator starts it: session-poker.sh regression-run --detach --for %s\n' "$({ _proof_units_load && units_order "$plan"; } 2>/dev/null || printf '<row>')"
    return 0
  fi
  n="$(proof_merge_decision "$plan" "$tree" "$head")" || n=""
  printf 'needs: the user — reply %s on the release card (its approval settles this head), or wait for the pass\n' "${n:-<n>}"
}

# _proof_floor_judge <plan> <tree> <head> -> `covered`, `owed<TAB><suites>` or `uncovered<TAB><reason>`. F is the
# last regression head, its reds `owed=` less inherited debt; an open red answers owed before the commits past F are
# asked (`_proof_past_f`), since a word covers a missing proof, never a known red.
# _proof_floor_base <plan> <tree> -> 0 with _PF_H, F as a commit, and _PF_OWED; 1 when F is no commit here.
_proof_floor_base() {
  local plan="$1" tree="$2" h inh
  _PF_H=""
  _PF_OWED="$(_proof_last_read "$plan" regression owed)"
  inh="$(proof_inherited "$plan")" || return 1
  _PF_OWED="$(_proof_less_inherited "$_PF_OWED" "$inh")"
  h="$(proof_last "$plan" regression)"
  _PF_H="$(git -C "$tree" rev-parse --verify -q "${h}^{commit}" 2>/dev/null)" || { _PF_H=""; return 1; }
  return 0
}

_proof_floor_judge() {
  _proof_tree_key "$1" "$2" "$3" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive _proof_floor_judge "$_PROOF_TREE_KEY" _proof_floor_made "$@"
}
_proof_floor_made() {
  local plan="$1" tree="$2" c="$3" h owed why based=1 behind=0
  _proof_floor_base "$plan" "$tree" || based=0
  h="$_PF_H"; owed="$_PF_OWED"
  c="$(git -C "$tree" rev-parse --verify -q "${c}^{commit}" 2>/dev/null)" || c=""
  [ "$based" = 0 ] || [ -z "$c" ] || [ "$h" = "$c" ] || ! git -C "$tree" merge-base --is-ancestor "$h" "$c" 2>/dev/null || behind=1
  # Only the closes are asked: a commit no run proved must not hide a red still open.
  [ -z "$owed" ] || [ "$behind" = 0 ] || owed="$(_proof_open_reds "$plan" "$tree" "$h" "$c" "$owed")"
  [ -z "$owed" ] || { printf 'owed\t%s\n' "$owed"; return 0; }
  [ "$based" = 1 ] || { printf 'uncovered\tthe proved head is not a commit here\n'; return 0; }
  [ -n "$c" ] || { printf 'uncovered\tthe head %s is not a commit here\n' "$3"; return 0; }
  [ "$h" != "$c" ] || { printf 'covered\n'; return 0; }
  [ "$behind" = 1 ] \
    || { printf 'uncovered\tthe last whole run read %.12s, which is not in the history of %.12s\n' "$h" "$c"; return 0; }
  why="$(_proof_past_f "$plan" "$tree" "$h" "$c" "")" && { printf 'covered\n'; return 0; }
  printf 'uncovered\t%s\n' "${why:-the commits since ${h:0:12} cannot be read}"
}

# _proof_past_f <plan> <tree> <F> <head> <owed> [closes|list] -> 0 when every first-parent commit F..<head> is excused
# (prose, or release with a check) or proved (its landing's suites newest-green at it) and every red closed by a later
# green landing; 2 printing the open suites; 1 naming the first unproved commit. `closes` judges the closes alone;
# `list` prints each commit as `landing <commit> row=<id|-> suites=<a,b|-> <prose|release|green|red|none>`, exit 0.
_proof_past_f() {
  local plan="$1" tree="$2" from="$3" to="$4" owed="${5:-}" only="${6:-}" walk rec recs chk
  walk="$(git -C "$tree" log --first-parent --reverse --format='W%x09%H%x09%T%x09%P' "$from..$to" 2>/dev/null)" || {
    printf 'git cannot list the commits from %.12s to %.12s' "$from" "$to"; return 1; }
  rec="$(proof_debt_record "$plan" "$tree" 2>/dev/null)" || rec=""
  recs="$(_proof_records "$tree" "$rec")"
  [ "$only" != closes ] || { printf '%s\n%s\n' "$walk" "$recs" | _proof_past_f_awk closes "$owed"; return $?; }
  _proof_roots_load
  chk="$(proof_check_passes "$plan" "$tree")" || { printf 'the run'"'"'s facts cannot be read, so no check at a commit past %s is known' "${from:0:12}"; return 1; }
  _proof_path_walk "$tree" "$from" "$to" || :
  printf '%s\n%s\n%s\n%s\n' "$walk" "$recs" "$_PROOF_WALK" "$(printf '%s\n' "$chk" | sed '/^$/d; s/^/K	/')" \
    | _proof_past_f_awk "${only:-all}" "$owed"
}

# _proof_path_walk <tree> <from> <to> -> 0 with _PROOF_WALK a `C<TAB><commit><TAB><prose><TAB><release>` line per
# first-parent commit past <from>, oldest first; 1 when git cannot list it.
_proof_path_walk() {
  local tree="$1" files f c="" prose=1 rel=1 plist
  _PROOF_WALK=""
  _proof_prose_load
  plist="$(prose_list "$tree" 2>/dev/null)"
  files="$(git -C "$tree" log --reverse --first-parent -m --no-renames --name-only --format='%x01%H' "$2..$3" 2>/dev/null)" || return 1
  while IFS= read -r f; do
    case "$f" in
      '') continue ;;
      $'\001'*) [ -z "$c" ] || _PROOF_WALK="$_PROOF_WALK"$'\n'"C	$c	$prose	$rel"; c="${f#?}"; prose=1; rel=1; continue ;;
    esac
    [ "$rel" = 0 ] || _proof_release_path "$f" || rel=0
    [ "$prose" = 0 ] || prose_path "$f" "$plist" || prose=0
  done <<PROOF_PATH_WALK
$files
PROOF_PATH_WALK
  [ -z "$c" ] || _PROOF_WALK="$_PROOF_WALK"$'\n'"C	$c	$prose	$rel"
}

# _proof_past_f_awk <all|closes|list> <owed> -> the fold `_proof_past_f` runs over its input on stdin.
_proof_past_f_awk() {
  PROOF_ONLY="$1" PROOF_OWED_SET="$2" awk -F'\t' '
    $1 == "W" { n++; wc[n] = $2; wt[n] = $3; np = split($4, p, " "); wp[n] = p[1]; wq[n] = (np > 1 ? p[2] : ""); tof[$2] = $3; next }
    $1 == "K" { chk[$2] = 1; next }
    $1 == "O" { if ($3 != "" && index($3, "—") != 1) orow[$2] = $3; if ($4 != "" && $4 != "-") osu[$2] = $4; next }
    $1 == "R" {
      k = $3 SUBSEP $4
      if (!(k in rat) || $2 >= rat[k]) { rat[k] = $2; rres[k] = $5 }
      if ($6 == "verdict") { if (!(k in vat) || $2 >= vat[k]) { vat[k] = $2; vres[k] = $5 }; vs[$3] = vs[$3] "," $4 }
      next
    }
    $1 == "C" { touched[$2] = 1; if ($3 != 1) nondoc[$2] = 1; if ($4 != 1) notrel[$2] = 1; next }
    function at(c, q, s,   r) { r = ""; if ((c SUBSEP s) in rat) { r = rres[c, s]; w = rat[c, s] }
      if (q != "" && (q SUBSEP s) in rat && (r == "" || rat[q, s] >= w)) r = rres[q, s]; return r }
    END {
      for (i = 1; i <= n && ENVIRON["PROOF_ONLY"] != "closes"; i++) {
        c = wc[i]; xs = ""
        if (!(c in touched) || !(c in nondoc)) xs = "prose"
        else if (!(c in notrel) && (c in chk)) xs = "release"
        su = (c in osu) ? osu[c] : substr(vs[c] (wq[i] != "" ? vs[wq[i]] : ""), 2)
        m = split(su, a, ","); lack = ""; ss = ""; split("", seen)
        for (x = 1; x <= m; x++) {
          s = a[x]; sub(/.*\//, "", s); if (s == "" || s == "?" || (s in seen)) continue; seen[s] = 1; ss = ss (ss == "" ? "" : ",") s
          r = at(c, wq[i], s)
          if (r == "green") continue
          lack = lack (lack == "" ? "" : "; ") s (r == "" ? " has no run recorded at it" : " is red at it")
        }
        if (ENVIRON["PROOF_ONLY"] == "list") {
          if (xs == "") xs = index(lack, " is red") ? "red" : (m == 0 || lack != "") ? "none" : "green"
          print "landing " c " row=" ((c in orow) ? orow[c] : "-") " suites=" (ss == "" ? "-" : ss) " " xs; continue
        }
        if (xs != "") continue
        lead = "commit " substr(c, 1, 12) " (" ((c in orow) ? "row " orow[c] : "no landing row") ") is not proved: "
        if (m == 0) { print lead "no run of its row\047s suites is recorded at it"; exit 1 }
        if (lack != "") { print lead lack; exit 1 }
      }
      if (ENVIRON["PROOF_ONLY"] == "list") exit 0
      no = split(ENVIRON["PROOF_OWED_SET"], o, ","); open = ""
      for (x = 1; x <= no; x++) {
        s = o[x]; if (s == "") continue; r = ""; w = ""
        for (i = 1; i <= n; i++) for (j = 0; j < 2; j++) {
          q = (j == 0) ? wc[i] : wq[i]; if (q == "" || !((q SUBSEP s) in vat)) continue
          if (w == "" || vat[q, s] >= w) { w = vat[q, s]; r = vres[q, s] }
        }
        if (r != "green") open = open (open == "" ? "" : ",") s
      }
      if (open != "") { printf "%s", open; exit 2 }
    }'
}

# _proof_open_reds <plan> <tree> <F> <head> <owed> -> the suites of <owed> still open past F; all when unreadable.
_proof_open_reds() {
  local open
  open="$(_proof_past_f "$@" closes)"
  case $? in 0) : ;; 2) printf '%s\n' "$open" ;; *) printf '%s\n' "$5" ;; esac
}

_proof_run_load() { bionic_need run.sh plan_working_branch; return 0; }

# proof_regression <plan> -> `no` when the frontmatter says `regression: no` (lib/run.sh `plan_regression`), else
# `yes`: only the explicit word relaxes anything.
proof_regression() {
  bionic_need run.sh plan_regression
  if [ "$(plan_regression "${1:-}")" = no ]; then printf 'no\n'; else printf 'yes\n'; fi
}

# proof_runs <plan> -> `<n> <m> <rows>`: the unplanned whole runs on the record, the budget of them (`unplanned-runs:`,
# 1 when absent, as written), and each row a run line answers or ran as its point or a drop names, comma-joined, `-` for
# none. 2 when the facts cannot be read.
proof_runs() {
  local m
  _proof_reader_load || return 2
  m="$(reader_q_header "$1" unplanned-runs 2>/dev/null)"; m="${m#unplanned-runs=}"
  proof_facts_at "$1" || return 2
  _proof_facts_awk -F'|' -v m="${m:-1}" "$(proof_fact_awk)"'
    ev() == "run" || ev() == "drop" { k = split(line_kv("answers") "," line_kv("point") "," (ev() == "drop" ? line_kv("row") : ""), w, ",")
      for (i = 1; i <= k; i++) if (w[i] == "unplanned") n++; else if (w[i] != "" && !(w[i] in s)) { s[w[i]] = 1; r = r (r == "" ? "" : ",") w[i] } }
    END { print n + 0, m, (r == "" ? "-" : r) }'
}

# facts_owed <rigor> <scale> [<tree>] [<plan>] -> one line per fact a run owes, the one dealing; exit 1 for an unknown
# rigor or scale:
#
#     floor                                          the full run, unless <plan> reads `regression: no`
#     review<TAB><question><TAB><role><TAB>piece     each question, for the role the rigor deals it
#     review<TAB><question><TAB><role><TAB>whole     one more per code question where the scale's cell is piece+whole
#     check                                          when <tree>'s config names a release-check: command
#     debt<TAB><suite><TAB><token>                   per debt the landing record owes (`proof_debts`)
#     planned<TAB><row>                              per whole-run point of <plan>, dropped or not (`units_points`)
#
facts_owed() {
  local owed r="" floor=1 dealing x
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
  # A plan with no point owes no planned fact, so the table is read only when its text holds the mark.
  case "${4:+$(<"$4")}" in *" · point"*) bionic_need units.sh units_points || return 0 ;; *) return 0 ;; esac
  while IFS=$'\t' read -r x _; do [ -z "$x" ] || printf 'planned\t%s\n' "$x"; done <<< "$(units_points "$4" 2>/dev/null)"
  return 0
}

# proof_debts <plan> [<tree>] -> `debt<TAB><suite><TAB><token>` per debt the landing record owes, in first-named order:
# an `admitted` event no `void` event names. A plan's `landed red:` line is not read.
proof_debts() {
  local rec
  rec="$(proof_debt_record "${1:-}" "${2:-}")" || return 0
  proof_debts_read "$rec" | awk -F'\t' '{ print "debt\t" $1 "\t" $2 }'
}

# proof_debt_record <plan> [<tree>] -> `<docs-root>/record/<slug>/run.log`, lib/worktree.sh `_wt_proofs_path`'s rule;
# rc 1 when no path can be named.
proof_debt_record() {
  local plan="${1:-}" tree="${2:-}" slug
  [ -f "$plan" ] || return 1
  slug="$(proof_plan_slug "$plan")" || return 1
  [ -n "$tree" ] || tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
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

# proof_debts_read <record> -> `<suite><TAB><token><TAB><time>` per open `admitted` debt, the time the newest such
# event's `at=`; an `at=` that is no ISO-UTC leaves it empty, never covered.
proof_debts_read() {
  _proof_fields && line_held "${1:-}" || return 0
  # no field read here holds a blank, so a blank splits as a bar does
  line_lines "$1" | awk -F'[| ]' "$_LINE_FIELDS_AWK"'
    { e = line_ev() }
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
    }' 2>/dev/null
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
#                              regression adds a tab and the reason
#     owed<TAB><suites>        the regression only: a red of its whole run has no later green landing
#     unproved<TAB><state><TAB><exit>
#                              the regression only: uncovered, or from Step 7 on covered, with no green pass and no
#                              word at <head>; before Step 7 a head `proof_head_state` reads proved is covered
#     failing<TAB><evidence>   the question's newest fact is result=fail, and no waiver is newer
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
  local plan="${1:-}" head="${2:-}" rigor scale owed tree droot="" pfx chains fact kind q role scope st rc=0
  local x pt pr ph pe wt wr we wh cb ws fixed="" born="" chk="" walked="|" runs=""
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
  [ -z "$tree" ] || ! declare -F docs_root >/dev/null 2>&1 || droot="$(docs_root "$tree" 2>/dev/null)"
  # Facts that could not be read are no answer: every read below exits 2 with the judge's line, never absent.
  x="$(_proof_ask "$plan" reader_q_reviews "$plan")" || { _facts_unread "$plan"; return; }
  chains="$(printf '%s' "$x" | awk -F'|' -v qs="$PROOF_QUESTIONS" "$(proof_fact_awk)"'
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION != "" {
      q = PROOF_QUESTION; pt[q] = "fact"; pr[q] = PROOF_RESULT; ph[q] = PROOF_HEAD; pe[q] = PROOF_EVIDENCE
      if (PROOF_SCOPE == "whole") { wt[q] = "fact"; wr[q] = PROOF_RESULT; we[q] = pe[q]; wh[q] = PROOF_HEAD }
      next
    }
    ev() == "waiver" {
      q = line_kv("question"); h = line_kv("head")
      if (q == "" || h !~ /^[0-9a-f]+$/ || length(h) < 7 || length(h) > 40) next
      pt[q] = "waiver"; pr[q] = ""; ph[q] = h; pe[q] = ""; wt[q] = "waiver"; wr[q] = ""; we[q] = ""; wh[q] = h
    }
    END {
      n = split(qs, Q, " ")
      for (i = 1; i <= n; i++) { q = Q[i]; printf "%s|%s|%s|%s|%s|%s|%s|%s|%s\n", q, pt[q], pr[q], ph[q], pe[q], wt[q], wr[q], we[q], wh[q] }
    }')"
  case "$owed" in review"	"*|*"
review	"*) fixed="$(proof_fixed "$plan" "$tree")" || { _facts_unread "$plan"; return; }; born="$(_facts_born_landings "$plan" "$tree" "$fixed")" || { _facts_unread "$plan"; return; }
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
          # Before Step 7 a proved head holds as the record proves it. From Step 7 on, and for any uncovered head, a
          # head with no pass at it holds only on the person's settlement at this head, and is unproved until then
          # (`proof_merge_ask`); an open red is owed, and no settlement waives it.
          case "$st" in
            covered) _facts_before_step "$plan" 7 || st="$(_facts_settled "$plan" "$tree" "$head" "$st")" ;;
            uncovered"	"*) st="$(_facts_settled "$plan" "$tree" "$head" "$st")" ;;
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
        IFS='|' read -r x pt pr ph pe wt wr we wh <<PROOF_CHAIN
$x
PROOF_CHAIN
        # The result its findings give at their effective ratings; a finding a born row fixed drops out.
        if [ "$wt" = fact ]; then _proof_reading_result_var "$plan" "$droot" "$we" "$wr" "$wh" "$tree" "$fixed" || { _facts_unread "$plan"; return; }; wr="$PROOF_DERIVED"; fi
        if [ "$pt" = fact ]; then _proof_reading_result_var "$plan" "$droot" "$pe" "$pr" "$ph" "$tree" "$fixed" || { _facts_unread "$plan"; return; }; pr="$PROOF_DERIVED"; fi
        if [ -z "$pt" ]; then st=absent
        elif [ "$pt" = fact ] && [ "$pr" = fail ]; then st="failing	$pe"
        else
          case "$walked" in
            *"|$q@$ph=0|"*) st=covered ;;
            *"|$q@$ph=1|"*) st="uncovered	$ph..$head" ;;
            *) if _facts_holds "$tree" "$pfx" "$ph" "$head" "$born" "$q" "$chk"; then st=covered; walked="$walked$q@$ph=0|"
               else st="uncovered	$ph..$head"; walked="$walked$q@$ph=1|"; fi ;;
          esac
        fi
        # The whole line needs a whole reading, no failing newest one, and the chain held at <head>.
        if [ "$scope" = whole ]; then
          if [ -z "$wt" ]; then st=absent
          elif [ "$wt" = fact ] && [ "$wr" = fail ]; then st="failing	$we"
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
      planned"	"*)
        [ -n "$runs" ] || runs="$(proof_runs "$plan")" || { _facts_unread "$plan"; return; }
        case ",${runs##* }," in *",${fact#planned	},"*) st=covered ;; *) st="absent	run it: regression-run --for ${fact#planned	}, or the person drops it: task-add ${fact#planned	} --drop '<their words>'" ;; esac ;;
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
_facts_settled() {  # <plan> <tree> <head> <state> -> `unproved<TAB><text><TAB><exit>` while the settlement is asked, covered once given, else <state>
  local ws
  ws="$(proof_merge_ask "$1" "$2" "$3")"
  case $? in
    0) printf 'unproved\t%s\t%s\n' "$ws" "$(proof_unproved_needs "$1" "$2" "$3")" ;;
    1) printf 'covered\n' ;;
    *) printf '%s\n' "$4" ;;
  esac
}
_facts_before_step() {  # <plan> <n> -> 0 when the run's step reads below <n>; 1 at or past it, or when it cannot be read
  local n
  # Read with builtins alone: the tick and the sitrep ask this on their path, under a ceiling of program starts.
  n="$(_proof_ask "$1" reader_q_step "$1" 2>/dev/null)" || return 1
  case "$n" in n=[0-9]*) n="${n%%$'\n'*}"; n="${n#n=}"; n="${n%%[!0-9]*}" ;; *) return 1 ;; esac
  [ "$n" -lt "$2" ]
}
_facts_unread() {  # <plan> -> the judge's line for facts that could not be read, on stderr; exit 2, its "could not deal"
  printf 'facts_state: the facts of %s could not be read, so no fact it owes is judged; ask again\n' "$1" >&2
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
  landed="$(proof_debts_read "$x" | awk -F'\t' -v s="$suite" -v t="$tok" '$1 == s && $2 == t { print $3; exit }')"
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
#   release      every path is in the release set and a passing check stands for it: one at its head or at a later
#                commit that holds it (`_proof_release_proved`, `_facts_checked`), its readers green
#   born-review  the landing of a row born of a registered reading's record (` born: review … of=<record>#<n>`, or a
#                `proof_fixed` landing): it holds on every question's chain
#   born-floor   the landing of a row whose line carries ` born: floor …`
#   owes         anything else, whatever kind its row declared
# Content is asked first, so a born row's docs-only landing reads prose. `facts_cover` and `facts_state` ask one walk.

# _facts_docs_prefix <tree> -> the docs root relative to <tree>, `/`-ended, or nothing.
_facts_docs_prefix() {
  local tree="${1:-}" droot p
  [ -n "$tree" ] && declare -F docs_root >/dev/null 2>&1 || return 0
  droot="$(docs_root "$tree" 2>/dev/null)"
  case "$droot" in "$tree"/?*) p="${droot#"$tree"/}"; printf '%s/' "${p%/}" ;; esac
}

# _facts_born_landings <plan> <tree> [<proof_fixed lines>] -> `<commit>\t<review|floor>\t<questions>` per born row's
# landing; a review-born one with no question owes.
_facts_born_landings() {
  _proof_tree_key "$1" "$2" && _proof_derive_ready "$1" || _PROOF_TREE_KEY=""
  _proof_derive _facts_born_landings "${_PROOF_TREE_KEY:+$_PROOF_TREE_KEY$'\035'${3:-}}" _facts_born_made "$@"
}
_facts_born_made() {
  local plan="$1" tree="$2" fixed="${3:-}" marks="" finds="" asks="" rec="" want
  if _proof_units_load && units_born_logged "$plan" && declare -F units_born_marks >/dev/null 2>&1; then
    marks="$(units_born_marks "$plan" 2>/dev/null)"
    if [ -n "$marks" ]; then
      rec="$(proof_debt_record "$plan" "$tree")" && _proof_fields && line_held "$rec" || rec=""
    fi
  fi
  [ -n "$fixed" ] || [ -n "$rec" ] || return 0
  _proof_fields || return 0
  # A `case` on the string, never a pipe into a quitting grep.
  want="$fixed"; case "$marks" in *"	review	"*) want=1 ;; esac
  if [ -n "$want" ]; then
    ! declare -F units_born_findings >/dev/null 2>&1 || finds="$(units_born_findings "$plan" 2>/dev/null)"
    asks="$(proof_lines "$plan")" || return 2
    asks="$(printf '%s\n' "$asks" | awk "$(proof_awk)"'
      proof_fields($0) && PROOF_KIND == "review" && PROOF_QUESTION != "" && PROOF_EVIDENCE != "" {
        print PROOF_EVIDENCE "\t" PROOF_QUESTION
      }')"
  fi
  { printf '\034asks\n%s\n\034fixed\n%s\n\034marks\n%s\n\034finds\n%s\n\034rec\n' "$asks" "$fixed" "$marks" "$finds"
    [ -z "$rec" ] || line_lines "$rec" 2>/dev/null; } | awk -F'|' "$_LINE_FIELDS_AWK"'
    function rec_of(id) { return match(id, /#[0-9]+$/) ? substr(id, 1, RSTART - 1) : "" }
    function addq(cur, qs,   n, a, i) {
      n = split(qs, a, " ")
      for (i = 1; i <= n; i++) if (index(" " cur " ", " " a[i] " ") == 0) cur = cur (cur == "" ? "" : " ") a[i]
      return cur
    }
    function says(r) { return kind[r] == "review" ? rowq[r] : "" }
    $0 == SUBSEP "asks" { part = 1; next }
    $0 == SUBSEP "fixed" { part = 2; next }
    $0 == SUBSEP "marks" { part = 3; next }
    $0 == SUBSEP "finds" { part = 4; next }
    $0 == SUBSEP "rec" { part = 5; next }
    $0 == "" && part < 5 { next }
    part == 1 { split($0, a, "\t"); recq[a[1]] = addq(recq[a[1]], a[2]); next }
    part == 2 { split($0, x, "\t"); if (x[3] != "") print x[3] "\treview\t" recq[rec_of(x[1])]; next }
    part == 3 { split($0, m, "\t"); if (m[1] != "") kind[m[1]] = m[2]; next }
    part == 4 { split($0, f, "\t"); if (f[1] != "") rowq[f[1]] = addq(rowq[f[1]], recq[rec_of(f[3])]); next }
    part == 5 && line_ev() == "published" {
      r = line_kv("row"); c = line_kv("commit"); if ((r in kind) && c != "") print c "\t" kind[r] "\t" says(r)
    }'
}

# _facts_checked <tree> <commit> <check heads> -> 0 when a head on the list is <commit> or descends from it: the check
# judged the range up to that head, which holds <commit>.
_facts_checked() {
  local h
  while IFS= read -r h; do
    [ -z "$h" ] || ! git -C "$1" merge-base --is-ancestor "$2" "$h" 2>/dev/null || return 0
  done <<PROOF_CHECKED
${3:-}
PROOF_CHECKED
  return 1
}

# _facts_basis <commit> <prose> <born landings> [<question>] [<release>] -> `cover <commit> <basis>`, <release> 1 when
# every path is in the release set and a check stands for the commit; 1 when it owes.
_facts_basis() {
  local c="$1" b=owes k w qs
  if [ "$2" != 0 ]; then b=prose
  elif [ "${5:-0}" = 1 ]; then b=release
  elif [ -n "${3:-}" ]; then
    while IFS='	' read -r k w qs; do
      [ "${#k}" -ge 7 ] && [ "${c#"$k"}" != "$c" ] || continue
      case "$w" in
        regression) b=born-regression; break ;;
        review) [ -n "$qs" ] || continue; b=born-review; break ;;
      esac
    done <<PROOF_BORN
$3
PROOF_BORN
  fi
  printf 'cover %s %s\n' "$c" "$b"
  [ "$b" != owes ]
}

# _facts_walk <tree> <docs prefix> <last head> <head> [<born landings>] [<question>] [<release heads>] -> one basis line
# per first-parent commit past <last head>; 0 when none owes; 1 when <last head> is off <head>'s history.
_facts_walk() {
  local tree="$1" born="${5:-}" q="${6:-}" chk="${7:-}" lh hh k c prose rel rc=0
  [ -n "$tree" ] || return 1
  lh="$(git -C "$tree" rev-parse --verify -q "$3^{commit}" 2>/dev/null)" || return 1
  hh="$(git -C "$tree" rev-parse --verify -q "$4^{commit}" 2>/dev/null)" || return 1
  [ "$lh" != "$hh" ] || return 0
  git -C "$tree" merge-base --is-ancestor "$lh" "$hh" 2>/dev/null || return 1
  _proof_path_walk "$tree" "$lh" "$hh" || return 1
  while IFS='	' read -r k c prose rel; do
    [ "$rel" != 1 ] || _facts_checked "$tree" "$c" "$chk" || rel=0
    [ -z "$c" ] || _facts_basis "$c" "$prose" "$born" "$q" "$rel" || rc=1
  done <<PROOF_DOCS_FILES
$_PROOF_WALK
PROOF_DOCS_FILES
  return "$rc"
}

# _facts_holds <args of _facts_walk> -> its answer, unprinted.
_facts_holds() {
  _facts_walk "$@" >/dev/null
}

# proof_part_base <plan> <tree> <commit> -> its parent when <commit> is the reviews part `line_reviews_state` renders
# fresh on it; else <commit>.
proof_part_base() {
  local plan="${1:-}" tree="${2:-}" c="${3:-}" p tmp
  p="$(git -C "$tree" rev-parse --verify -q "${c}^1" 2>/dev/null)" \
    && ! git -C "$tree" rev-parse --verify -q "${c}^2" >/dev/null 2>&1 \
    && [ "$(git -C "$tree" diff-tree --no-commit-id --no-renames --name-only -r "$p" "$c" 2>/dev/null)" = CHANGELOG.md ] \
    && _proof_line_load && declare -F line_reviews_state >/dev/null 2>&1 \
    && tmp="$(mktemp "${TMPDIR:-/tmp}/proof-part.XXXXXX")" || { printf '%s\n' "$c"; return 0; }
  if line_reviews_state "$plan" "$tree" "$p" "${p:0:12}" "$tmp" && [ "$LINE_RV_STATE" = renders ] \
     && git -C "$tree" show "${c}:CHANGELOG.md" 2>/dev/null | cmp -s - "$tmp"; then
    rm -f "$tmp"; printf '%s\n' "$p"; return 0
  fi
  rm -f "$tmp"; printf '%s\n' "$c"
}

# proof_prose_past <plan> <from> <to> -> 0 when every commit after <from> to <to> is prose and the release set is
# unchanged.
proof_prose_past() {
  local plan="${1:-}" tree f to
  [ -f "$plan" ] && [ -n "${2:-}" ] && [ -n "${3:-}" ] || return 1
  tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)" || return 1
  _proof_roots_load
  to="$(git -C "$tree" rev-parse --verify -q "${3}^{commit}" 2>/dev/null)" || return 1
  to="$(proof_part_base "$plan" "$tree" "$to")"
  _facts_holds "$tree" "$(_facts_docs_prefix "$tree")" "$2" "$to" || return 1
  while IFS= read -r f; do
    [ -z "$f" ] || ! _proof_release_path "$f" || return 1
  done <<PROOF_PROSE_PAST
$(git -C "$tree" diff --no-renames --name-only "$2" "$to" 2>/dev/null)
PROOF_PROSE_PAST
}

# facts_cover <plan> <from> <to> [<question>] -> `cover <sha> <basis>` per commit past <from>; rc 0 none owes, 1 one
# does or <from> is off <to>'s history, 2 unreadable.
facts_cover() {
  local plan="${1:-}" tree x fixed rel born
  [ -f "$plan" ] || { printf 'facts_cover: %s is not a plan file\n' "$plan" >&2; return 2; }
  tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
  for x in "${2:-}" "${3:-}"; do
    [ -n "$tree" ] && [ -n "$x" ] && git -C "$tree" rev-parse --verify -q "$x^{commit}" >/dev/null 2>&1 \
      || { printf 'facts_cover: %s is no commit here\n' "${x:-(none)}" >&2; return 2; }
  done
  _proof_roots_load
  fixed="$(proof_fixed "$plan" "$tree")" && rel="$(_proof_release_proved "$plan" "$tree")" \
    && born="$(_facts_born_landings "$plan" "$tree" "$fixed")" \
    || { printf 'facts_cover: the facts of %s cannot be read\n' "$plan" >&2; return 2; }
  _facts_walk "$tree" "$(_facts_docs_prefix "$tree")" "$2" "$3" "$born" "${4:-}" "$rel"
}

# facts_reviews <plan> <head> [--landings] -> `<question><TAB><role><TAB><state><TAB><landings>` per dealt question,
# `failing`, `absent`, `uncovered` or `covered`; with --landings the born-review landings as `<row>@<commit>`.
facts_reviews() {
  local plan="${1:-}" head="${2:-}" want="${3:-}" out rc tree q role st ph fixed lands rows
  out="$(facts_state "$plan" "$head")"; rc=$?
  [ "$rc" -ne 2 ] || return 2
  rows="$(printf '%s\n' "$out" | awk -F'\t' '
    $1 == "review" { q = $2; if (!(q in st)) { o[++n] = q; role[q] = $3; st[q] = "covered" }
      s = $5; r = (s == "failing") ? 4 : (s == "absent") ? 3 : (s == "uncovered") ? 2 : 1
      c = (st[q] == "failing") ? 4 : (st[q] == "absent") ? 3 : (st[q] == "uncovered") ? 2 : 1
      if (r > c) st[q] = s }
    END { for (i = 1; i <= n; i++) printf "%s\t%s\t%s\n", o[i], role[o[i]], st[o[i]] }')"
  if [ "$want" != --landings ]; then
    printf '%s\n' "$rows" | awk -F'\t' 'NF >= 3 { print $0 "\t-" }'
    return "$rc"
  fi
  tree="$(git -C "$(dirname "$plan")" rev-parse --show-toplevel 2>/dev/null)"
  head="$(git -C "$tree" rev-parse --verify -q "$head^{commit}" 2>/dev/null)"
  fixed="$(proof_fixed "$plan" "$tree")"
  while IFS='	' read -r q role st; do
    [ -n "$q" ] || continue
    lands="-"
    if [ "$st" = covered ]; then
      ph="$(proof_chain_head "$plan" "$q")"; ph="${ph%% *}"
      ph="$(git -C "$tree" rev-parse --verify -q "${ph:-none}^{commit}" 2>/dev/null)" || ph=""
      if [ -n "$ph" ] && [ "$ph" != "$head" ]; then
        lands="$(facts_cover "$plan" "$ph" "$head" "$q" 2>/dev/null | FIXED="$fixed" awk '
          BEGIN { n = split(ENVIRON["FIXED"], f, "\n"); for (i = 1; i <= n; i++) { split(f[i], x, "\t"); if (x[3] != "" && !(x[3] in row)) row[x[3]] = x[2] } }
          $1 == "cover" && $3 == "born-review" { printf "%s%s@%s", (k++ ? "," : ""), (($2 in row) ? row[$2] : "-"), $2 }')"
        [ -n "$lands" ] || lands="-"
      fi
    fi
    printf '%s\t%s\t%s\t%s\n' "$q" "$role" "$st" "$lands"
  done <<PROOF_REVIEWS
$rows
PROOF_REVIEWS
  return "$rc"
}

# facts_review_mark <state> <result> -> `pass`, `fail` or `neither`, the one mark of a review question.
facts_review_mark() {
  case "${1:-}:${2:-}" in
    failing:*|:fail) printf 'fail\n' ;;
    covered:pass|:pass) printf 'pass\n' ;;
    *) printf 'neither\n' ;;
  esac
}

# proof_door_cover <tree> <from> <candidate> -> `release`, `prose` or `owes`, a tab, the paths outside the release set.
proof_door_cover() {
  local tree="${1:-}" from="${2:-}" c b f out=""
  c="$(git -C "$tree" rev-parse --verify -q "${3:-}^{commit}" 2>/dev/null)" || return 1
  _proof_roots_load
  b="$(_facts_walk "$tree" "$(_facts_docs_prefix "$tree")" "$from" "$c" "" "" "$c" \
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


# A debt is one `debt` event, its newest event its state, written by `proof_debt_event` alone:
#
#   debt  concept=<c> kind=<k> sites=<sites> raised-by=<record> touches=<N> [burned=<row>]
proof_debt_event() {  # <plan> <field>=<value>… -> one debt event in the plan's run log
  local log
  _proof_event_load && log="$(reader_log "$1" 2>/dev/null)" || return 2
  shift
  RUN_LOG="$log" log_append debt "$@"
}

# proof_debt_items <plan> -> `<concept> <kind> <sites> <record> <touches> <burned row, or ->` per debt, tab-separated.
proof_debt_items() {
  [ -f "${1:-}" ] && _proof_reader_load || return 0
  _proof_ask "$1" reader_q_debts "$1" all | awk -F'|' "$_READER_AWK"'{ b = line_kv("burned")
    printf "%s\t%s\t%s\t%s\t%s\t%s\n", line_kv("concept"), line_kv("kind"), line_kv("sites"), line_kv("raised-by"), line_kv("touches"), (b == "" ? "-" : b) }'
}

# proof_debt_hits <plan> <Files cell> -> the items one of whose sites the cell covers (lib/units.sh `cell_covers`).
proof_debt_hits() {
  local items
  items="$(proof_debt_items "${1:-}")"
  [ -n "$items" ] && [ -n "${2:-}" ] || return 0
  _proof_units_load || return 0
  printf '%s\n' "$items" | PROOF_CELL="$2" awk -F'\t' "$(_units_files_awk)"'
    {
      n = split($3, s, /[ \t]*,[ \t]*/)
      for (i = 1; i <= n; i++) { p = s[i]; sub(/:[0-9]+$/, "", p); if (p != "" && cell_covers(ENVIRON["PROOF_CELL"], p)) { print; next } }
    }'
}

# proof_debt_row_counts <plan> <row> <Files cell> -> `<burned> <touched>`: items <row> burned, and items it touches.
proof_debt_row_counts() {
  local b t
  b="$(proof_debt_items "${1:-}" | awk -F'\t' -v r="${2:-}" 'r != "" && $6 == r { n++ } END { print n + 0 }')"
  t="$(proof_debt_hits "${1:-}" "${3:-}" | awk 'NF { n++ } END { print n + 0 }')"
  printf '%s %s\n' "$b" "$t"
}

_proof_units_load() { bionic_need units.sh _units_files_awk; }
