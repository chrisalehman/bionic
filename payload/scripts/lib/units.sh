#!/bin/bash
# payload/scripts/lib/units.sh — the one reader of a plan's `## Tasks` table and the questions asked of its rows.
# lib/plan-read.sh `plan_read_table` parses it; each cell is mapped by its header name into a fixed slot. Slots 5 and
# 10 to 13 are the run's: the parse fills status `pending` and the others empty, and only the run's log moves them.
# Sourced, never executed; silent at source time. bash 3.2 and POSIX awk.
# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need plan-read.sh plan_read_table || :
_UNITS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P)"

# _units_hold <kind> <plan> <key> -> 0 inside a held command (lib/proof.sh `_proof_held_dir`), with _UNITS_HOLD_FILE
# and _UNITS_HOLD_KEY set: an answer is kept under the cksum of every input, so each process is served one fresh read.
_units_hold() {
  _UNITS_HOLD_FILE=""; _UNITS_HOLD_KEY=""
  declare -F _proof_held_dir >/dev/null 2>&1 && _proof_held_dir && [ -n "${3:-}" ] || return 1
  _UNITS_HOLD_KEY="$1 $2 ${3//$'\n'/ }"
  # Two plans of one file name share a file; the key line tells them apart.
  _UNITS_HOLD_FILE="$_PROOF_HELD_DIR/units-$1-${2##*/}"
}
_units_held() {
  local got=""
  _UNITS_HELD_OUT=""; _UNITS_HELD_RC=""
  [ -n "$_UNITS_HOLD_FILE" ] && [ -f "$_UNITS_HOLD_FILE" ] || return 1
  IFS= read -r -d '' got < "$_UNITS_HOLD_FILE" 2>/dev/null || :
  [ "${got%%$'\n'*}" = "$_UNITS_HOLD_KEY" ] || return 1
  got="${got#*$'\n'}"
  _UNITS_HELD_RC="${got%%$'\n'*}"; _UNITS_HELD_OUT="${got#*$'\n'}"
}
_units_keep() {
  local tmp
  [ -n "$_UNITS_HOLD_FILE" ] && tmp="$(mktemp "$_UNITS_HOLD_FILE.XXXXXX" 2>/dev/null)" || return 0
  { printf '%s\n%s\n' "$_UNITS_HOLD_KEY" "$1"; printf '%s' "$2"; } > "$tmp" && mv -f "$tmp" "$_UNITS_HOLD_FILE" 2>/dev/null || rm -f "$tmp"
}

# _units_read's first line is the control line, then one TSV row per data row; 1 with no table.
_units_sum() {
  [ -z "$_UNITS_HELD_SUM" ] || [ "$1" != "$_PLAN_READ_HELD" ] || { printf '%s' "$_UNITS_HELD_SUM"; return 0; }
  cksum "$1" "$_UNITS_DIR/units.sh" "$_UNITS_DIR/plan-read.sh" 2>/dev/null
}
_UNITS_HELD_SUM=""
units_plan_hold() { _UNITS_HELD_SUM=""; plan_read_hold "$1" && _UNITS_HELD_SUM="$(_units_sum "$1")"; }
_units_read() {  # <plan> [<its sum>]
  local out rc
  [ -n "${1:-}" ] && [ -f "$1" ] && declare -F plan_read_table >/dev/null 2>&1 || {
    [ -z "${BIONIC_COUNT:-}" ] || printf 'table _units_read\n' 2>/dev/null >>"$BIONIC_COUNT" || :
    return 1; }
  if _units_hold table "$1" "${2:-$(_units_sum "$1")}" && _units_held; then
    printf '%s' "$_UNITS_HELD_OUT"; return "$_UNITS_HELD_RC"
  fi
  [ -z "${BIONIC_COUNT:-}" ] || printf 'table _units_read\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  out="$(_units_read_table "$1"; printf 'x%s' "$?")"; rc="${out##*x}"; out="${out%x*}"
  _units_keep "$rc" "$out"
  printf '%s' "$out"; return "$rc"
}
_units_read_table() {
  plan_read_table "$1" Tasks id 2>/dev/null | awk -F'\t' '
    BEGIN {
      split("id step kind task agent deps size serves Files status worktree base reads suites lands-on", disp, " ")
      for (k = 1; k <= 15; k++) want[k] = tolower(disp[k])
    }
    $1 == "#" && $2 == "head" { for (i = 3; i <= NF; i++) has[$i] = 1; hdrn = NF - 2; found = 1; next }
    $1 == "#" && $2 == "over" { over = (over == "" ? "" : over " ") $3 "=" $4; next }
    {
      split("", c)
      for (i = 1; i <= NF; i++) { e = index($i, "="); k = substr($i, 1, e - 1); if (!(k in c)) c[k] = substr($i, e + 1) }
      c["agent"] = c["worktree"] = c["base"] = c["reads"] = ""; c["status"] = "pending"
      line = c["id"]
      for (k = 2; k <= 13; k++) line = line "\t" c[want[k]]
      row[++nr] = line
    }
    END {
      if (!found) exit 1
      # Slots 11 to 15 are optional, so the missing list stops at 10.
      for (k = 1; k <= 10; k++) if (!(want[k] in has)) missing = (missing == "") ? disp[k] : missing " " disp[k]
      for (k = 1; k <= 15; k++) if (want[k] in has) present = (present == "") ? disp[k] : present " " disp[k]
      # The control line: <missing columns> TAB <header width> TAB <id=width …> TAB <columns present>.
      printf "# %s\t%d\t%s\t%s\n", missing, hdrn, over, present
      for (i = 1; i <= nr; i++) print row[i]
    }'
}

_units_table() {
  if [ -n "${_UNITS_MEMO_PLAN:-}" ] && [ "$_UNITS_MEMO_PLAN" = "${1:-}" ]; then
    printf '%s' "$_UNITS_MEMO_OUT"
    return "$_UNITS_MEMO_RC"
  fi
  _units_read "${1:-}"
}

# _units_live <plan> -> `<id><TAB><state><TAB><agent><TAB><tree><TAB><base>` per row the log moves
# (lib/reader.sh `_READER_ROW_AWK`): `active`, `landed` or `dropped`; the newest tree. Nothing without a log; 2 a failed fold
_units_live() {
  local plan="${1:-}" log
  if [ -n "${_UNITS_MEMO_PLAN:-}" ] && [ "$_UNITS_MEMO_PLAN" = "$plan" ] && [ -n "${_UNITS_MEMO_LIVE_RC:-}" ]; then
    printf '%s' "$_UNITS_MEMO_LIVE"; return "$_UNITS_MEMO_LIVE_RC"
  fi
  plan="$(_units_origin "$plan")"
  bionic_need proof.sh _proof_facts && bionic_need reader.sh reader_log || return 0
  log="$(reader_log "$plan" 2>/dev/null)" || return 0
  bionic_need line.sh line_held && line_held "$log" && [ -s "$_LOG_FILE" ] || return 0
  _units_facts_at "$plan" || return 2
  _proof_derive _units_live "$plan" _units_live_made
}
_units_live_made() {
  _proof_facts_awk -F'|' "$_READER_AWK$_READER_DROP_AWK$_READER_ROW_AWK"'
    END { for (i = 1; i <= _rows; i++) { r = _row_order[i]; s = dropped(r) ? "dropped" : _row_held[r]; $0 = _row_tree_held[r]
      if (s != "" || $0 != "") printf "%s\t%s\t%s\t%s\t%s\n", r, s, _row_name[r], line_kv("path"), substr(line_kv("base"), 1, 8) } }'
}

# _units_proofs <plan> -> one `proved:` line per standing proof of the run, in fact order; nothing without lib/proof.sh;
# 2 a failed fold
_units_proofs() {
  if [ -n "${_UNITS_MEMO_PLAN:-}" ] && [ "$_UNITS_MEMO_PLAN" = "${1:-}" ] && [ -n "${_UNITS_MEMO_PROOFS_RC:-}" ]; then
    printf '%s' "$_UNITS_MEMO_PROOFS"; return "$_UNITS_MEMO_PROOFS_RC"
  fi
  bionic_need proof.sh proof_fact_lines || return 0
  local o
  o="$(_units_origin "${1:-}")"
  _units_facts_at "$o" || return 2
  _proof_derive _units_proofs "$o" _proof_facts_proofs
}

# _units_fold <plan> -> 0 with the fold's facts held in variables the caller declares local; 0 holding nothing without
# lib/proof.sh; 2 a failed fold
_units_fold() {
  local o
  _UNITS_FACTS_PLAN=""; _UNITS_FACTS=""; _UNITS_FACTS_FILE=""; _UNITS_FACTS_KEY=""
  bionic_need proof.sh _proof_facts || return 0
  o="$(_units_origin "${1:-}")"
  _proof_held_facts_at "$o" || proof_facts_at "$o" || return 2
  _UNITS_FACTS_FILE="$_PROOF_FACTS_FILE"; _UNITS_FACTS="$_PROOF_FACTS_TEXT"; _UNITS_FACTS_KEY="$_PROOF_FACTS_KEY"
  _UNITS_FACTS_PLAN="$o"
}
_UNITS_FACTS_FILE=""; _UNITS_FACTS_KEY=""
_units_facts_at() {
  if [ -n "${_UNITS_FACTS_PLAN:-}" ] && [ "$_UNITS_FACTS_PLAN" = "${1:-}" ]; then
    _PROOF_FACTS_FILE="$_UNITS_FACTS_FILE"; _PROOF_FACTS_TEXT="$_UNITS_FACTS"; return 0
  fi
  _proof_held_facts_at "${1:-}" || proof_facts_at "${1:-}" || return 2
}
# _units_facts_cat [<awk program>] -> the held facts, through the program when named
_units_facts_cat() {
  proof_facts_read "${_UNITS_FACTS_FILE:-}" "${_UNITS_FACTS:-}" ${1:+"$1"}
}

# _units_place <plan> -> `<step> <1|0>`: the run's step without its sub-step letter, and whether Step 3's approval
# stands, asked of the reader over the held facts; 2 when the reader fails. No reader: ` 0`.
_units_place() {
  local a
  declare -F reader_q_step >/dev/null 2>&1 || { declare -F _proof_reader_load >/dev/null 2>&1 && _proof_reader_load; } \
    || { printf ' 0'; return 0; }
  a="$(set -o pipefail; reader_facts() { _units_facts_cat; }
    reader_q_step "${1:-}" | sed -n 's/^n=//p' || exit 2
    reader_q_approved "${1:-}" step3; case $? in (0) echo 1 ;; (1) echo 0 ;; (*) exit 2 ;; esac)" || return 2
  case "$a" in *$'\n'*) printf '%s %s' "$(a="${a%$'\n'*}"; printf '%s' "${a%[ab]}")" "${a##*$'\n'}" ;; *) printf ' %s' "$a" ;; esac
}

_units_origin() {
  local o="${1%%.plan.md.*}.plan.md"
  case "$1" in *.plan.md.*) ;; *) printf '%s' "$1"; return 0 ;; esac
  if [ -f "$o" ]; then printf '%s' "$o"; else printf '%s' "$1"; fi
}

_units_overlay() {
  [ -n "$1" ] || { printf '%s\n' "$2"; return 0; }
  printf '%s\n\034\n%s' "$1" "$2" | awk -F'\t' -v OFS='\t' '
    $0 == "\034" { r = 1; next }
    !r { st[$1] = $2; nm[$1] = $3; tr[$1] = $4; bs[$1] = $5; next }
    st[$1] != "" { $10 = st[$1]; if (nm[$1] != "") $5 = nm[$1] }
    tr[$1] != "" { $11 = tr[$1]; $12 = bs[$1] }
    { print }'
}

units_cancel() {
  local log of="${2:-}"
  bionic_need reader.sh reader_log && log="$(reader_log "${1:-}" 2>/dev/null)" && bionic_need log.sh log_append || return 2
  shift 2
  RUN_LOG="$log" log_append cancel "of=$of" "$@"
}
units_dispatch_back() { units_cancel "${1:-}" dispatch "row=${2:-}" "name=${3:-}"; }

# units_row_back <plan> <row> -> the row's active launch taken back (`units_dispatch_back`). 0 taken back or none was
# running; 2 the facts cannot be read or the cancel cannot be written.
units_row_back() {
  local plan="${1:-}" row="${2:-}" live nm
  live="$(_units_live "$plan")" || return 2
  nm="$(printf '%s\n' "$live" | awk -F'\t' -v id="$row" '$1 == id && $2 == "active" { print $3 }')"
  [ -z "$nm" ] || units_dispatch_back "$plan" "$row" "$nm" || return 2
}

# units_record_stands <plan> <row> <Files cell> <root> <docs root> -> 0 when a path the Files or artifact cell names
# is a file (`record/…` under <docs root>, else under <root>); 1 a path is named and none is; 2 none is named.
units_record_stands() {
  local e art root="${4:-}" docs="${5:-}" named="" nl=$'\n'
  art="$nl$(plan_read_row "${1:-}" Tasks id "${2:-}" 2>/dev/null)"
  case "$art" in *"${nl}artifact="*) art="${art#*"${nl}artifact="}"; art="${art%%"$nl"*}" ;; *) art="" ;; esac
  art="${3:-},$art"
  while IFS= read -r e; do
    e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"; e="${e#!}"; e="${e#./}"
    case "$e" in
      none) ;;
      record/*) named=1; [ -n "$docs" ] && [ -f "$docs/$e" ] && return 0 ;;
      *[A-Za-z0-9]*) named=1; [ -f "$root/$e" ] && return 0 ;;
    esac
  done <<< "${art//,/$nl}"
  [ -z "$named" ] && return 2
  return 1
}

# units_born_event <plan> <row> [<reason>] [<finding>] [promoted] [<point>] [<rows>] [<by>] [<judged>] [<ruled>] [<sum>]
# [<diagnoses>] -> the row's one `born` event, the reason `review S<n> <reach>`, `regression <suite>` or `own`. 2 no log to
# write.
units_born_event() {
  local log
  bionic_need reader.sh reader_log && log="$(reader_log "${1:-}" 2>/dev/null)" && bionic_need log.sh log_append || return 2
  RUN_LOG="$log" log_append born "row=${2:-}" ${3:+"reason=$3"} ${4:+"finding=$4"} ${5:+promoted=yes} ${6:+"point=$6"} ${7:+"rows=$7"} ${8:+"by=$8"} ${9:+"judged=$9"} ${10:+"ruled=${10}"} ${11:+"sum=${11}"} ${12:+"diag=${12}"}
}

# A question's first failed reading is fixed directly; one after an earlier failed reading of it is a failed confirming
# read, whose findings are fixed only after a diagnosis of the question recorded since its proof.
# units_diagnosis <plan> <record|question> -> UNITS_DIAG: empty when the record's reading, or the question's newest, owes
# no diagnosis, else the newest one since its proof as `diagnoses` prints it; rc 1 when none. UNITS_DIAG_Q, _REC, _AT and
# _BEFORE: its question, record, proof time and earlier failed record. 2 unread.
units_diagnosis() {
  local got at
  UNITS_DIAG=""; UNITS_DIAG_Q=""; UNITS_DIAG_REC=""; UNITS_DIAG_AT=""; UNITS_DIAG_BEFORE=""
  bionic_need reader.sh reader_q_reviews && bionic_need time.sh iso_epoch && bionic_need roster.sh diagnoses || return 2
  got="$(set -o pipefail; reader_q_reviews "${1:-}" | awk -F'|' -v r="${2:-}" "$_LINE_FIELDS_AWK"'
    line_kv("ev") != "proof" { next }
    { n++; E[n] = line_kv("evidence"); Q[n] = line_kv("question"); R[n] = line_kv("result"); A[n] = line_kv("at") }
    E[n] == r || Q[n] == r && (!p || A[n] >= A[p]) { p = n }
    END { if (!p || R[p] != "fail") exit
      for (i = 1; i <= n; i++) if (i != p && Q[i] == Q[p] && R[i] == "fail" && E[i] != E[p] && (A[i] < A[p] || A[i] == A[p] && i < p)) b = E[i]
      if (b != "") print Q[p] "\t" E[p] "\t" A[p] "\t" b }')" || return 2
  [ -n "$got" ] || return 0
  IFS=$'\t' read -r UNITS_DIAG_Q UNITS_DIAG_REC UNITS_DIAG_AT UNITS_DIAG_BEFORE <<< "$got"
  at="$(iso_epoch "$UNITS_DIAG_AT")" || return 2
  got="$(diagnoses "$1")" || return 2
  got="$(printf '%s\n' "$got" | awk -F'\t' -v q="$UNITS_DIAG_Q" -v at="$at" '$2 == q && $3 + 0 >= at + 0 { d = $0 } END { print d }')"
  [ -n "$got" ] || return 1
  UNITS_DIAG="$got"
}

# The failed passes of the loop one question takes before its next pass or its waiver is the person's. A pass of the
# loop is a diagnosis, the cap raised by each waive:<q> round diagnose closed on the person's word.
UNITS_LOOP_PASSES=3
# units_loop_stop <plan> <record|question> -> 0 when the passes are full (UNITS_LOOP_FULL) and the newest failed
# confirming read owes a diagnosis none answers, 1 not, 2 unread; UNITS_LOOP the diagnoses, _N, _CAP, UNITS_DIAG*.
units_loop_stop() {
  local q g
  UNITS_LOOP=""; UNITS_LOOP_N=0; UNITS_LOOP_CAP=""; UNITS_LOOP_FULL=""
  UNITS_DIAG=""; UNITS_DIAG_Q=""; UNITS_DIAG_REC=""; UNITS_DIAG_AT=""; UNITS_DIAG_BEFORE=""
  bionic_need reader.sh reader_events || return 2
  q="$(set -o pipefail; reader_q_reviews "${1:-}" | awk -F'|' -v r="${2:-}" "$_LINE_FIELDS_AWK"'
    line_kv("ev") == "proof" && (line_kv("evidence") == r || line_kv("question") == r) { q = line_kv("question") } END { print q }')" || return 2
  [ -n "$q" ] || return 1
  units_diagnosis "$1" "$q"; case $? in 0|1) ;; *) return 2 ;; esac
  UNITS_LOOP="$(set -o pipefail; diagnoses "$1" | awk -F'\t' -v q="$q" '$2 == q')" || return 2
  [ -z "$UNITS_LOOP" ] || UNITS_LOOP_N="$(printf '%s\n' "$UNITS_LOOP" | awk 'END { print NR }')"
  g="$(reader_events "$1")" || return 2
  g="$(printf '%s\n' "$g" | awk -F'|' -v k="waive:$q" "$_LINE_FIELDS_AWK"'
    line_kv("ev") == "ask" && line_kv("key") == k && line_kv("reply") == "diagnose" { n++ } END { print n + 0 }')"
  UNITS_LOOP_CAP=$(( UNITS_LOOP_PASSES + g ))
  [ "$UNITS_LOOP_N" -ge "$UNITS_LOOP_CAP" ] || return 1
  UNITS_LOOP_FULL=yes
  [ -n "$UNITS_DIAG_Q" ] && [ -z "$UNITS_DIAG" ]
}

units_section_sum() {
  local s
  s="$(plan_read_section "${1:-}" "${2:-}" 2>/dev/null)" || s=""
  s="$(printf '%s' "$s" | cksum)"; printf '%s\n' "${s%%[!0-9]*}"
}

# units_section_kept <plan> <row> -> 1 when the section is not the approved text's, else its birth's sum; UNITS_KEPT
# names the one judging it, empty for none; 2 unread facts; 3 unkept.
units_section_kept() {
  local a s
  UNITS_KEPT=""
  bionic_need owed.sh owed_approved && bionic_need proof.sh proof_approved || return 2
  if proof_approved "${1:-}" step3 && { a="$(owed_approved "$1")" || [ $? -ne 2 ] || return 3; } && plan_read_row "$a" Tasks id "${2:-}" >/dev/null 2>&1; then
    UNITS_KEPT=approved
    [ "$(plan_read_section "$a" "$2" 2>/dev/null)" = "$(plan_read_section "$1" "$2" 2>/dev/null)" ]; return
  fi
  _proof_fields && _units_facts_at "$1" || return 2
  s="$(_proof_facts_awk -F'|' -v r="${2:-}" "$_LINE_FIELDS_AWK"'
    line_ev() == "born" && line_kv("row") == r && line_kv("sum") != "" { s = line_kv("sum") } END { print s }')" || return 2
  [ -n "$s" ] || return 0
  UNITS_KEPT="born at task-add"
  [ "$s" = "$(units_section_sum "$1" "$2")" ]
}

# units_drop_event <plan> <row> <words> [unborn] -> one `drop` event in the run's log, or an `unborn` one (a refused
# birth), the words its `why=`; the plan keeps the row. 2 no log, no row or words, or words the appender refuses.
units_drop_event() {
  local log
  [ -n "${2:-}" ] && [ -n "${3:-}" ] || return 2
  bionic_need reader.sh reader_log && log="$(reader_log "${1:-}" 2>/dev/null)" && bionic_need log.sh log_append || return 2
  RUN_LOG="$log" log_append "${4:-drop}" "row=$2" "why=$3" "${@:5}"
}

# _units_born_facts <plan> -> `<row>\t<reason>\t<finding>\t<promoted>`, the first born event with a reason per row, in
# fact order; 2 a failed fold.
_units_born_facts() { _units_born_derive _units_born_facts "${1:-}" _units_born_made; }
_units_born_derive() {
  local plan
  plan="$(_units_origin "$2")"
  [ -f "$plan" ] && bionic_need proof.sh _proof_facts || return 0
  _proof_fields && _units_facts_at "$plan" || return 2
  _proof_derive "$1" "$plan" "$3"
}
_units_born_made() {
  _proof_facts_awk -F'|' "$_LINE_FIELDS_AWK"'
    line_ev() == "born" && line_kv("row") != "" && line_kv("reason") != "" && !seen[line_kv("row")]++ {
      printf "%s\t%s\t%s\t%s\n", line_kv("row"), line_kv("reason"), line_kv("finding"), line_kv("promoted") }'
}

units_born_logged() {
  local out
  out="$(_units_born_facts "${1:-}")" || return 0
  [ -n "$out" ]
}

_units_waits() {
  declare -F plan_read_waits >/dev/null 2>&1 || return 1
  _units_once _units_waits "${1:-}" "" plan_read_waits "${1:-}"
}

# _units_once <name> <plan> <key> <function> <args…> -> the function's answer, inside a held command's memo of <plan>
# worked out once (lib/proof.sh `_proof_derive`).
_units_held_cmd() { declare -F _proof_derive >/dev/null 2>&1 && _proof_held_dir; }
_units_once() {
  local n="$1" p="$2" k="$3" _PROOF_FACTS_FILE="${_PROOF_FACTS_FILE:-}" _PROOF_FACTS_TEXT="${_PROOF_FACTS_TEXT:-}"
  shift 3
  if [ -n "${_UNITS_ONCE:-}" ] && [ "${_UNITS_MEMO_PLAN:-}" = "$p" ] && _units_facts_at "${_UNITS_FACTS_PLAN:-}" 2>/dev/null; then
    _proof_derive "$n" "$_UNITS_ONCE|$p|$k" "$@"
  else
    "$@"
  fi
}

# units_memoised <plan> <command> [args…] -> the command's status; every verb it reaches answers <plan> from one parse
# and one fold. The memo is `local`, so dynamic scope hands it to everything the command calls, subshells included,
# and a caller that edits the plan afterwards reads the edit. A memo live for the same plan is kept. A caller that
# names `_UNITS_MEMO_FLOOR`, the regression state's file, removes it itself.
units_memoised() {
  if [ -n "${_UNITS_MEMO_PLAN:-}" ] && [ "$_UNITS_MEMO_PLAN" = "${1:-}" ]; then
    shift
    "$@"
    return
  fi
  local _UNITS_MEMO_PLAN="" _UNITS_MEMO_OUT="" _UNITS_MEMO_RC=1 _UNITS_MEMO_FLOOR="${_UNITS_MEMO_FLOOR:-}" own="" rc s=""
  local _UNITS_MEMO_LIVE="" _UNITS_MEMO_LIVE_RC="" _UNITS_MEMO_PROOFS="" _UNITS_MEMO_PROOFS_RC="" _UNITS_FACTS_PLAN="" _UNITS_FACTS="" _UNITS_FACTS_FILE="" _UNITS_FACTS_KEY=""
  local _UNITS_MEMO_ROWS="" _UNITS_ONCE=""
  [ ! -f "${1:-}" ] || s="$(_units_sum "$1")"
  _UNITS_MEMO_OUT="$(_units_read "${1:-}" "$s")"; _UNITS_MEMO_RC=$?
  _units_fold "${1:-}"
  _UNITS_MEMO_LIVE="$(_units_live "${1:-}")"; _UNITS_MEMO_LIVE_RC=$?
  _UNITS_MEMO_PROOFS="$(_units_proofs "${1:-}")"; _UNITS_MEMO_PROOFS_RC=$?
  _UNITS_MEMO_PLAN="${1:-}"
  ! _units_held_cmd || _UNITS_ONCE="$s"
  _UNITS_MEMO_ROWS="$(_units_once _units_rows "${1:-}" "" units_rows "${1:-}" && printf x)"
  if [ -z "$_UNITS_MEMO_FLOOR" ] && bionic_need root.sh bionic_new \
     && bionic_new "${_UNITS_ONCE:+$_PROOF_HELD_DIR/bionic-units-floor}${_UNITS_ONCE:-${TMPDIR:-/tmp}/bionic-units-floor}"; then
    _UNITS_MEMO_FLOOR="$BIONIC_NEW"; [ -n "$_UNITS_ONCE" ] || own=1
  fi
  shift
  "$@"; rc=$?
  [ -z "$own" ] || rm -f "$_UNITS_MEMO_FLOOR"
  return "$rc"
}

# units_has_column <plan> <column> -> 0 when the header carries the contract column (its contract spelling, `Files`),
# required or optional; 1 otherwise or with no table. It reads the control line's fourth field, the columns present.
units_has_column() {
  local plan="${1:-}" want="${2:-}" ctl i
  [ -n "$want" ] || return 1
  case "$want" in *[' '$'\t'$'\n']*) return 1 ;; esac
  ctl="$(_units_table "$plan" 2>/dev/null)"
  ctl="${ctl%%$'\n'*}"
  [ -n "$ctl" ] || return 1
  for i in 1 2 3; do
    case "$ctl" in *$'\t'*) ctl="${ctl#*$'\t'}" ;; *) return 1 ;; esac
  done
  ctl="${ctl%%$'\t'*}"
  case " $ctl " in *" $want "*) return 0 ;; esac
  return 1
}


# units_field_v and units_field read a `units_rows` record by contract column name, by parameter expansion: a tab-split
# `read` folds a run of tabs, so an empty cell would shift every later field.
units_field_v() {  # <var> <record> <column> -> the cell into <var>; rc 1 on a bad name
  local _uf_rec="${2:-}" _uf_n
  printf -v "$1" '%s' ''
  case "${3:-}" in
    id) _uf_n=1 ;;    step) _uf_n=2 ;;   kind) _uf_n=3 ;;       task) _uf_n=4 ;;  agent) _uf_n=5 ;;
    deps) _uf_n=6 ;;  size) _uf_n=7 ;;   serves) _uf_n=8 ;;     Files) _uf_n=9 ;;  status) _uf_n=10 ;;
    worktree) _uf_n=11 ;; base) _uf_n=12 ;; reads) _uf_n=13 ;;
    *) return 1 ;;
  esac
  while [ "$_uf_n" -gt 1 ]; do
    case "$_uf_rec" in
      *$'\t'*) _uf_rec="${_uf_rec#*$'\t'}" ;;
      *) return 0 ;;
    esac
    _uf_n=$((_uf_n - 1))
  done
  printf -v "$1" '%s' "${_uf_rec%%$'\t'*}"
}
units_field() {  # <record> <column name> -> the cell, empty if absent; rc 1 on a bad name
  local _uf_v
  units_field_v _uf_v "$@" || return 1
  printf '%s' "$_uf_v"
}


# units_mark <task cell> <name> -> the words of the cell's ` · <name>: <words>` mark, which end at the next ` · `;
# nothing, exit 0, when the cell has none.
units_mark() {
  local _um_t="${1:-}"
  case "$_um_t" in
    *" · ${2:-}: "*) _um_t="${_um_t#*" · ${2:-}: "}"; printf '%s' "${_um_t%%" · "*}" ;;
  esac
  return 0
}

# units_questions <record> -> the questions a review row declares, comma-joined, off its task cell's
# ` · questions: <q,…>` mark; nothing, exit 0, when it declares none.
units_questions() {
  local _uq_t
  units_field_v _uq_t "${1:-}" task || return 1
  _uq_t="$(units_mark "$_uq_t" questions)"
  _uq_t="${_uq_t%%[!a-z,]*}"; printf '%s' "${_uq_t%,}"
  return 0
}

# units_reader <plan> [<questions>] -> rc 0 when the questions (comma-joined; none given, every one the plan's rigor
# owes) are one reader's at the plan's rigor and scale, with UNITS_READER that role, unprefixed; else rc 1 with
# UNITS_READER_SAID the reason, naming the deal. At double the auditor holds `evidence` and the critic the other two; at
# single the critic holds all three. A review row is one role's, so start, brief and task-add all ask this one deal.
units_reader() {
  local plan="${1:-}" decl="${2:-}" rigor scale lvl owed role q deal fix="" r qs first="" mixed=""
  UNITS_READER_SAID=""; UNITS_READER=""
  bionic_need run.sh plan_frontmatter_get && bionic_need proof.sh facts_owed || {
    UNITS_READER_SAID="$(bionic_unloaded lib/proof.sh)"; return 1; }
  rigor="$(plan_frontmatter_get "$plan" rigor)"; scale="$(plan_frontmatter_get "$plan" scale)"
  lvl="$(rigor_level "$rigor" 2>/dev/null)" || lvl="${rigor:-none}"
  if ! owed="$(facts_owed "$rigor" "$scale" 2>/dev/null)" || [ -z "$owed" ]; then
    UNITS_READER_SAID="the plan's rigor (${rigor:-none}) and scale (${scale:-none}) deal no question, so there is none to declare"
    return 1
  fi
  # One reader a line, `<role>:<its questions>`, in the dealing's order; the piece read writes the record.
  deal="$(printf '%s\n' "$owed" | awk -F'\t' '$1 == "review" && $4 == "piece" {
    r = $3; sub(/^bionic:/, "", r)
    if (!(r in a)) ord[++k] = r
    a[r] = a[r] (a[r] == "" ? "" : ",") $2 }
    END { for (i = 1; i <= k; i++) print ord[i] ":" a[ord[i]] }')"
  [ -n "$decl" ] || decl="$(printf '%s\n' "$deal" | awk -F: 'NF == 2 { printf "%s%s", (n++ ? "," : ""), $2 }')"
  for q in ${decl//,/ }; do
    role="$(printf '%s\n' "$deal" | awk -F: -v q="$q" '{ n = split($2, w, ","); for (i = 1; i <= n; i++) if (w[i] == q) { print $1; exit } }')"
    if [ -z "$role" ]; then
      UNITS_READER_SAID="$q is dealt to no role at $lvl rigor, scale ${scale:-none}"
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
    UNITS_READER_SAID="${decl//,/ and } are dealt to different roles at $lvl rigor ($fix), and a review row is one role's"
    return 1
  fi
  UNITS_READER="$first"
  return 0
}

# UNITS_KINDS: one line a kind, `<kind> <slot> <role>`, the one home of the kind words. <slot>: a `writer` kind takes a
# writer's place in the fill, a `readonly` one none while its Files write no head. <role>: the role run when the agent
# cell names none; `tag` is the one its complexity tag names, `questions` the one the rigor deals its questions.
UNITS_KINDS='build writer tag
test writer tag
verify readonly implementor
walk readonly implementor
review readonly questions
doc writer senior-implementor
integrate writer implementor
close writer implementor
prototype writer implementor
correction writer tag'

units_kinds() {
  printf '%s\n' "$UNITS_KINDS" | awk -v c="${1:-}" -v w="${2:-}" '
    c == "" || (c == "slot" && $2 == w) || (c == "role" && $3 == w) { printf "%s%s", (n++ ? " " : ""), $1 }'
}

# units_kind_role <kind> <task cell> [<plan>] -> on a `tag` kind, `senior-implementor` for `complexity: complex`,
# `implementor` for standard; on a `questions` kind with <plan>, the one role its questions are dealt to
# (`units_reader`); nothing otherwise: no role is guessed.
units_kind_role() {
  local re='^(.*[^[:alnum:]_-])?complexity:[[:space:]]*([[:alpha:]]+)' word
  word="$(_units_kind_word "${1:-}")"
  if [ "$word" = questions ] && [ -n "${3:-}" ]; then
    units_reader "$3" "$(units_questions "$(printf '\t\t%s\t%s' "$1" "${2:-}")")" && printf '%s' "$UNITS_READER"
    return 0
  fi
  [ "$word" = tag ] || return 0
  [[ "${2:-}" =~ $re ]] || return 0
  case "${BASH_REMATCH[2]}" in complex) printf 'senior-implementor' ;; standard) printf 'implementor' ;; esac
}

units_kind_offer() {
  local o
  o="$(_units_kind_word "${1:-}")"
  case "$o" in ''|tag) printf 'implementor' ;; *) printf '%s' "$o" ;; esac
}

_units_kind_word() { printf '%s\n' "$UNITS_KINDS" | awk -v k="${1:-}" '$1 == k { print $3; exit }'; }

# units_orchestrator_rows <plan> [<kind>] -> `<id> TAB <kind> TAB <files>` per pending record row no agent was
# dispatched for: the tick lands it; the fill never asks a writer for an integrate one.
units_orchestrator_rows() {
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' -v only="${2:-}" "$(_units_cell_awk)"'
    $10 == "pending" && $11 !~ /[A-Za-z0-9]/ && $3 ~ /^(test|verify|walk|review|doc|integrate)$/ && (only == "" || $3 == only) \
      && !($3 == "test" && marked($4)) && ($5 == "" || $5 == "-" || $5 == "—" || tolower($5) == "orchestrator") {
      printf "%s\t%s\t%s\n", $1, $3, $9 }'
}

units_orchestrator_ids() {
  local id ids=""
  while IFS=$'\t' read -r id _; do ids="$ids$id "; done < <(units_orchestrator_rows "$@")
  printf '%s' "$ids"
}

# units_rows <plan> -> the thirteen slots tab-separated, one line per row, in table order, never sorted: the order is
# the orchestrator's. Exit 1 with no table; 2 a failed fold.
units_rows() {
  local out rc live
  case "${_UNITS_MEMO_PLAN:-}:${_UNITS_MEMO_ROWS:-}" in "${1:-}:"?*) printf '%s' "${_UNITS_MEMO_ROWS%x}"; return 0 ;; esac
  [ "${_UNITS_MEMO_PLAN:-}" = "${1:-}" ] || ! _units_held_cmd || { units_memoised "${1:-}" units_rows "${1:-}"; return; }
  out="$(_units_table "${1:-}")"; rc=$?
  [ "$rc" -eq 0 ] || return "$rc"
  live="$(_units_live "${1:-}")" || return 2
  case "$out" in *$'\n'*) _units_overlay "$live" "${out#*$'\n'}" ;; esac
  return 0
}

# units_ready <plan> <step> [<roster> [<ack ledger> [<session id>]]] -> the ids ready now, one per line, table order:
# pending, each of its waits (lib/plan-read.sh `plan_read_waits`) met, an integrate or close row once <step> reaches
# its own, and no row <roster> holds open. A settled read waits on each open row writing what it names, a `proof:`
# read until its state reads covered too; `approval:plan` needs step 4; `ext:` is never met; `live:head` waits on open head
# writers, then is met past a reading only when `facts_state` owes one at UNITS_LIVE_HEAD. A row is held while an active row, or an
# open one above it, declares an overlapping path either marks `!`. Exit 2 for a <step> that is no number, 1 no table.
units_ready() {
  local out rc open="" nm id
  out="$(_units_sched ready "${1:-}" "${2:-}")"; rc=$?
  [ "$rc" -eq 0 ] || return "$rc"
  [ -n "$out" ] || return 0
  if [ -n "${3:-}" ] && _units_roster_libs; then
    while IFS= read -r nm; do
      [ -n "$nm" ] && open="${open:+$open,}$nm"
    done <<UNITS_OPEN
$(roster_open_names "$3" "${4:-}" "${5:-}")
UNITS_OPEN
  fi
  [ -n "$open" ] || { printf '%s\n' "$out"; return 0; }
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    fill_row_launched "$id" "$open" && continue
    printf '%s\n' "$id"
  done <<UNITS_READY
$out
UNITS_READY
  return 0
}

# _units_roster_libs -> 0 once roster.sh and fill.sh are loaded. fill.sh sources this file only when `units_ready` is
# undefined, so the pair cannot loop.
_units_roster_libs() { bionic_need roster.sh roster_open_names && bionic_need fill.sh fill_row_launched; }

# units_held <plan> <step> -> `<id>: step <n> <kind> row waits for current: <n>` for a gate act ready but for its step,
# and `<id>: held by ext:<a> [ext:<b> …]` for a row whose only unmet reads are `ext:`, table order.
units_held() { _units_sched held "$@"; }

# units_waiting <plan> <step> -> `<id><TAB><unmet read><TAB><writer id or -><TAB><writer status or ->` per unmet read
# and open writer of each pending row not ready; a step hold reads `step:<n>`, an unmergeable hold the marked path, and
# a wait on no row says why after the read (`live:head: <why>`). No roster is subtracted.
units_waiting() { _units_sched waiting "$@"; }

# units_edges <plan> -> `<from id><TAB><to id><TAB><read>`, one per wait of an open row on another open row (a settled
# read or an unmergeable hold), table order of <to>: the work that remains, as `units_chain` takes it.
units_edges() { _units_sched edges "${1:-}" ""; }

# units_split_candidate <plan> <id>[,<id>…] [<edges>] -> `<id><TAB><size><TAB><files><TAB><k>` for the chain's pending
# row with the highest fan-in × minutes × Files paths outside the record, the earlier on a tie; nothing when all are 0.
units_split_candidate() {
  local plan="${1:-}" chain="${2:-}" rows edges
  [ -n "$chain" ] || return 0
  rows="$(units_rows "$plan" 2>/dev/null)" || return 0
  [ -n "$rows" ] || return 0
  if [ $# -ge 3 ]; then edges="$3"; else edges="$(units_edges "$plan" 2>/dev/null)"; fi
  printf '\034rows\n%s\n\034edges\n%s\n' "$rows" "$edges" \
    | awk -F'\t' -v chain="$chain" "$(_units_files_awk)"'
    $0 == SUBSEP "rows" { part = 1; next }
    $0 == SUBSEP "edges" { part = 2; next }
    part == 1 && $1 != "" {
      st[$1] = $10; sz[$1] = 0; if (match($7, /^[0-9]+/)) sz[$1] = substr($7, RSTART, RLENGTH) + 0
      m = split($9, a, ","); nf[$1] = 0
      for (k = 1; k <= m; k++) {
        e = a[k]; gsub(/`/, "", e); sub(/^[ \t]+/, "", e); sub(/[ \t]+$/, "", e); sub(/^\.\//, "", e)
        if (e == "" || e !~ /[\/.*?]/ || e ~ /[ \t]/ || in_docs(e)) continue
        nf[$1]++
      }
      next
    }
    part == 2 && NF >= 2 && !(($1 SUBSEP $2) in seen) { seen[$1, $2] = 1; fan[$1]++ }
    END {
      m = split(chain, c, ","); best = 0; bid = ""
      for (k = 1; k <= m; k++) {
        i = c[k]; if (st[i] != "pending") continue
        s = fan[i] * sz[i] * nf[i]
        if (s > best) { best = s; bid = i }
      }
      if (bid != "") printf "%s\t%d\t%d\t%d\n", bid, sz[bid], nf[bid], fan[bid]
    }'
}

# units_live_range <plan> [<row id>] -> `<start>..<UNITS_LIVE_HEAD>`, what a `live:head` review reads past the last
# review proof, or for a read row past its questions' oldest last head by ancestry; nothing with no proof, no head
# handed in, no move past it, or a question not yet read.
units_live_range() {
  local out
  out="$(_units_sched range "${1:-}" "${2:-}")" || return $?
  case "$out" in
    '') return 0 ;;
    *..*) printf '%s\n' "$out" ;;
    *) _units_live_start "$(_units_plan_tree "${1:-}")" "$out" ;;
  esac
}

# _units_live_start <tree> <last heads> -> the range from the head that is an ancestor of all the others; nothing when
# git cannot answer.
_units_live_start() {
  local tree="$1" h c d s="" ok n=0
  h="$(git -C "$tree" rev-parse --verify -q "${UNITS_LIVE_HEAD:-}^{commit}" 2>/dev/null)" || return 0
  for c in $2; do
    d="$(git -C "$tree" rev-parse --verify -q "$c^{commit}" 2>/dev/null)" || return 0
    [ "$d" = "$h" ] && continue
    git -C "$tree" merge-base --is-ancestor "$d" "$h" 2>/dev/null || return 0
    n=$((n + 1))
  done
  [ "$n" -gt 0 ] || return 0
  for c in $2; do
    [ "$(git -C "$tree" rev-parse --verify -q "$c^{commit}" 2>/dev/null)" = "$h" ] && continue
    ok=1
    for d in $2; do git -C "$tree" merge-base --is-ancestor "$c" "$d" 2>/dev/null || { ok=0; break; }; done
    [ "$ok" = 1 ] && { s="$c"; break; }
  done
  [ -n "$s" ] && printf '%s..%s\n' "$s" "$(printf '%s' "$UNITS_LIVE_HEAD" | tr 'A-F' 'a-f')"
  return 0
}

_units_plan_tree() {
  case "${1:-}" in
    */.bionic/*) printf '%s' "${1%/.bionic/*}" ;;
    .bionic/*) printf '.' ;;
    */*) printf '%s' "${1%/*}" ;;
    *) printf '.' ;;
  esac
}

# units_live_rows <plan> [--question <q>] [--reader <r>] [<path>…] -> `<id><TAB><kind><TAB><status>` per row reading
# `live:head`, table order: with paths those whose Files cover one; with a question the read rows carrying it; with a
# reader too, its row once each of its questions was last read at this one's head.
units_live_rows() {
  local plan="${1:-}" q="" r=""; shift
  if [ "${1:-}" = --question ]; then q="${2:-}"; shift 2 2>/dev/null || shift; fi
  if [ "${1:-}" = --reader ]; then r="${2:-}"; shift 2 2>/dev/null || shift; fi
  _UNITS_EVIDENCE="$*" _UNITS_QUESTION="$q" _UNITS_READER="$r" _units_sched liverows "$plan" ""
}

# units_live_held <plan> <row id> -> 0 when each question the row carries is covered at the working head; 1 printing
# `<question> <state>` per one that is not, or why the judge could not be asked; 3 when it reads no `live:head`.
units_live_held() {
  local qs st
  qs="$(_units_sched questions "${1:-}" "${2:-}" 2>/dev/null)"
  [ -n "$qs" ] || return 3
  st="$(_units_readings_state "${1:-}")"
  [ "$st" != covered ] || return 0
  case "$st" in
    review" "*) : ;;
    *) printf '%s\n' "$st"; return 1 ;;
  esac
  printf '%s\n' "$st" | _UNITS_QS="$qs" awk '
    BEGIN { n = split(ENVIRON["_UNITS_QS"], q, "\n"); for (i = 2; i <= n; i++) if (q[i] != "") want[q[i]] = 1; bare = (n < 2 || q[2] == "") }
    { m = split($0, e, "; ")
      for (k = 1; k <= m; k++) { split(e[k], f, " "); if (f[1] == "review" && f[2] != "" && (bare || (f[2] in want)) && !(f[2] in seen)) { seen[f[2]] = 1; o[++c] = f[2] " " f[5] } } }
    END { for (i = 1; i <= c; i++) print o[i]; exit (c > 0) }'
}

# units_proven <plan> <root> [<head>] -> 0 when a whole run's result stands at <head>, the working head by default: its
# proof covers it, or its run at that very head was red, which the red's fix rows owe. UNITS_PROVEN_ST: the state read.
units_proven() {
  local h="${3:-}" n
  UNITS_PROVEN_ST=""
  bionic_need proof.sh proof_stands || return 1
  [ -n "$h" ] || h="$(proof_branch_head "$1" "$2" 2>/dev/null)" || return 1
  IFS=$'\t' read -r UNITS_PROVEN_ST _ n _ <<< "$(proof_stands "$1" "$2" "$h" 2>/dev/null)"
  [ "$UNITS_PROVEN_ST" = covered ] || { [ "$UNITS_PROVEN_ST" = red ] && [ "$n" = 0 ]; }
}

# units_state <plan> <id> -> the task's one state: `done` (landed or dropped), `returned` (the line's last word on it),
# `waiting <event>` once its record stands and it has no tree, `working` (active), else `pending`. The event is
# `proven` for a check task, `cover <q>[,<q>]` for a live review, else its first read the judge holds unmet (`waits`):
# an approval, the reviews (`cover`), a whole run (`proven`) or a task; an active task waits on no start read.
units_state() {
  local plan="${1:-}" id="${2:-}" kind files st wt root ev="" rec
  IFS=$'\t' read -r kind files st wt <<< "$(units_rows "$plan" 2>/dev/null | awk -F'\t' -v id="$id" '
    $1 == id { print $3 "\t" ($9 == "" ? "-" : $9) "\t" $10 "\t" ($11 ~ /[A-Za-z0-9]/ ? "tree" : "-"); exit }')"
  case "$st" in landed|dropped) echo done; return 0 ;; active|pending) ;; '') return 2 ;; *) echo pending; return 0 ;; esac
  if [ "$st" = active ] && bionic_need line.sh line_record && bionic_need reader.sh reader_kinds && rec="$(line_record "$plan")" \
     && [ "$(reader_kinds "$rec" ready,returned,published -v r="$id" 'line_kv("row") == r { e = line_ev() } END { print e }' 2>/dev/null)" = returned ]; then
    echo returned; return 0
  fi
  root="$(_units_plan_tree "$plan")"
  if [ "$wt" = - ] && ! units_writes_head "$files" && bionic_need roots.sh docs_root \
     && { [ "$st" = active ] || units_orchestrator_rows "$plan" | awk -F'\t' -v id="$id" '$1 == id { f = 1 } END { exit !f }'; } \
     && units_record_stands "$plan" "$id" "$files" "$root" "$(docs_root "$root" 2>/dev/null)"; then
    [ "$kind" != test ] || units_proven "$plan" "$root" || ev=proven
    [ -n "$ev" ] || { ev="$(units_live_held "$plan" "$id")"; [ $? = 1 ] && ev="cover$(printf '%s\n' "$ev" | awk 'NF == 2 { printf "%s%s", (n++ ? "," : " "), $1 }')" || ev=""; }
    [ -n "$ev" ] || ev="$(_units_sched waits "$plan" "$id" 2>/dev/null | awk -F'\t' -v act="$st" '
      $1 ~ /^live:/ { next }
      $1 ~ /^approval:/ { print $1; exit }
      $1 == "proof:regression" { print "proven"; exit }
      $1 == "proof:review" { print "cover"; exit }
      $2 != "-" && (act == "pending" || ($1 !~ /^(head|record|merge)$/ && $1 !~ /[\/.*?]/)) { split($2, w, " "); print w[1]; exit }')"
    [ -z "$ev" ] || { echo "waiting $ev"; return 0; }
  fi
  [ "$st" = active ] && echo working || echo pending
}

# units_whole_read <plan> <row id> -> 0 when each question of a `live:head:<q>[+<q>]` row has a `scope=whole` reading.
units_whole_read() {
  [ "$(_units_sched whole "${1:-}" "${2:-}" 2>/dev/null)" = whole ]
}

# units_landings <plan> <record> -> `<row id><TAB><merge or -><TAB><owed or ->`, table order: each row the record
# lands, with the commit of its last `published` event, and each landed build row with none (`owed`: it must have one).
units_landings() { _units_landed landings "${1:-}" "" "${2:-}" < /dev/null; }

# units_rows_in_range <plan> <a>..<b> <record> -> `<row id><TAB><serves><TAB><criteria>` per row landed by one of the
# merges on stdin (those inside <a>..<b>), table order; criteria are the reader's `AC-<n>.<m>` of each `REQ-<n>` it
# serves. 2 when the range is not `<a>..<b>`.
units_rows_in_range() {
  case "${2:-}" in ?*..?*) ;; *) return 2 ;; esac
  _units_landed inrange "${1:-}" "${2:-}" "${3:-}"
}

# units_unrecorded <plan> <record> -> each commit on stdin, in order, that no `published` event of a plan row names (a
# recorded merge of 7 to 40 hex names the commit it prefixes).
units_unrecorded() { _units_landed unrecorded "${1:-}" "" "${2:-}"; }

# units_record_landings <record> -> `<place><TAB><row><TAB><commit, lower case>` per row's `published` event of the
# run's log, in order: the one reading of a landing, so "after the release" is one order. Nothing, rc 0, with no record;
# 2 with the reader's words for a record it cannot read, which is no answer that nothing landed.
units_record_landings() {
  bionic_need line.sh line_held && line_held "${1:-}" && bionic_need reader.sh reader_filter || return 0
  reader_filter "$1" published state '{ gsub(/\r/, "") } $1 == "pub" && line_kv("row") != "" { L[v = line_kv("n") + 0] = line_kv("row") "\t" tolower(line_kv("commit")); if (v > m) m = v }
    END { for (i = 1; i <= m; i++) if (i in L) print ++k "\t" L[i] }'
}

_units_criteria() {
  bionic_need reader.sh reader_criteria || return 0
  reader_criteria "$1" 2>/dev/null || return 0
}

_units_landed() {
  local mode="$1" plan="$2" rec="$4" rows lands
  rows="$(units_rows "$plan" 2>/dev/null)" || return 1
  lands="$(units_record_landings "$rec")" || return 2
  {
    printf '\034rows\n'; printf '%s\n' "$rows"
    printf '\034rec\n'; [ -z "$lands" ] || printf '%s\n' "$lands"
    printf '\034plan\n'; _units_criteria "$plan"
    printf '\034in\n'; [ "$mode" = landings ] || cat
  } | awk -F'\t' -v mode="$mode" '
    function trim(v) { sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); return v }
    $0 == "\034rows" { part = 1; next }
    $0 == "\034rec" { part = 2; next }
    $0 == "\034plan" { part = 3; next }
    $0 == "\034in" { part = 4; next }
    part == 1 { if ($1 == "") next; n++; id[n] = $1; knd[n] = $3; srv[n] = $8; st[n] = $10; at[$1] = n; next }
    part == 2 {
      r = $2; m = $3
      if (!(r in at)) next
      lm[r] = (m ~ /^[0-9a-f]+$/ && length(m) >= 7 && length(m) <= 40) ? m : "-"
      if (lm[r] != "-") rm[lm[r]] = 1
      next
    }
    part == 3 {
      if ($0 !~ /^AC-[0-9]+\./) next
      ac = $0; q = ac; sub(/^AC-/, "", q); sub(/\..*$/, "", q)
      crit[q] = (q in crit) ? crit[q] ", " ac : ac
      next
    }
    part == 4 { v = tolower(trim($0)); if (v != "") { inr[v] = 1; ord[++no] = v }; next }
    function named(mg, set,   v) { for (v in set) if (index(v, mg) == 1) return 1; return 0 }
    END {
      if (mode == "unrecorded") {
        for (x = 1; x <= no; x++) {
          hit = 0
          for (mg in rm) if (index(ord[x], mg) == 1) { hit = 1; break }
          if (!hit) print ord[x]
        }
        exit
      }
      for (i = 1; i <= n; i++) {
        owed = (knd[i] == "build" && st[i] == "landed")
        if (mode == "landings") {
          if (id[i] in lm) printf "%s\t%s\t%s\n", id[i], lm[id[i]], (owed ? "owed" : "-")
          else if (owed) printf "%s\t-\towed\n", id[i]
          continue
        }
        if (!(id[i] in lm) || lm[id[i]] == "-" || !named(lm[id[i]], inr)) continue
        cr = ""; ns = split(srv[i], sv, ",")
        for (k = 1; k <= ns; k++) {
          q = trim(sv[k]); if (q !~ /^REQ-[0-9]+$/) continue
          q = substr(q, 5); if (q in crit) cr = cr (cr == "" ? "" : ", ") crit[q]
        }
        printf "%s\t%s\t%s\n", id[i], srv[i], cr
      }
    }'
}

# units_floor_holds <plan> [<id>] -> `<id><TAB><step><TAB><status>`, table order, per row not landed or dropped that
# writes a tracked file and that the regression (row <id>; else each open verify or test row) waits on by the ready
# set's own judgment. The dispatch wall asks it before it admits a full run.
units_floor_holds() { _units_sched holds "${1:-}" "${2:-}"; }

# units_void <plan> <row> <repo> <poker> -> the VOID line and rc 0 when an open whole request names the plan's working
# checkout and <row> is one its start would have refused (`units_floor_holds`): the run proves a head <row> moves.
units_void() {
  local co req run
  bionic_need run.sh plan_working_branch && bionic_need proof.sh proof_checkout && bionic_need gate.sh gate_whole_open || return 1
  co="$(proof_checkout "${3:-}" "$(plan_working_branch "${1:-}")")" && gate_whole_open "$co" || return 1
  req="${_G_FILE##*/}"
  units_floor_holds "$1" "" 2>/dev/null | awk -F'\t' -v r="${2:-}" '$1 == r { f = 1 } END { exit !f }' || return 1
  run="$(units_whole_runs "$1" 2>/dev/null | awk -F'\t' '$3 == "regression" { print $1; exit }')"
  printf 'poker: VOID %s at %.8s — %s writes what the run reads; stop it: bash %s stop-run %s\n' "${run:-the whole run}" \
    "$(git -C "$co" rev-parse -q --verify HEAD 2>/dev/null)" "$2" "${4:-session-poker.sh}" "$req"
}

# units_points <plan> [<id>] -> `<id><TAB><status>` per whole-run point (a `marked` test row), table order; with <id>
# that row alone, rc 1 when it is no point.
units_points() {
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' -v want="${2:-}" "$(_units_cell_awk)"'
    $3 == "test" && marked($4) && (want == "" || $1 == want) { printf "%s\t%s\n", $1, $10; f = 1 }
    END { exit (want != "" && !f) }'
}

# units_whole_runs <plan> [<id>] -> `<id> <status> point|regression`, tab-split, per planned run; rc 1: no such <id>.
units_whole_runs() { units_rows "${1:-}" 2>/dev/null | _units_whole_runs "${2:-}"; }
_units_whole_runs() {  # [<id>] -> the same, of the rows on stdin
  awk -F'\t' -v want="${1:-}" "$(_units_cell_awk)"'
    $3 != "test" || tolower($10) == "dropped" || $2 !~ /^[0-9]+$/ { next }
    { k = marked($4) ? "point" : (!reg && $2 + 0 <= 5 && (reg = 1)) ? "regression" : "" }
    k != "" && (want == "" || $1 == want) { printf "%s\t%s\t%s\n", $1, $10, k; f = 1 }
    END { exit (want != "" && !f) }'
}

units_point_rows() {
  bionic_need plan-read.sh plan_read_waits || return 2
  plan_read_waits "${1:-}" "${2:-}" 2>/dev/null | awk -F'\t' '$2 == "row" { printf "%s%s", (n++ ? "," : ""), $3 }'
}

# units_approval_names <plan> [<id>] -> each approval an open row waits on, once, sorted: what `approve` records, and
# `release` while an integrate row is open. With <id>, that row's, a failed read returning its exit.
units_approval_names() {
  local rows waits
  if [ -n "${2:-}" ]; then
    rows="$(units_rows "${1:-}" 2>/dev/null)" || return $?
    declare -F plan_read_waits >/dev/null 2>&1 || return 2
    waits="$(plan_read_waits "$1" "$2" 2>/dev/null)" || return $?
  else
    rows="$(units_rows "${1:-}" 2>/dev/null)" && waits="$(_units_waits "${1:-}" 2>/dev/null)" || return 0
  fi
  { printf '%s\n\034\n' "$rows"; printf '%s\n' "$waits"; } | awk -F'\t' -v all="${2:+0}" "$_PLAN_READ_RELEASE_AWK"'
    $0 == "\034" { w = 1; next }
    !w { s = tolower($10)
      if (release_row($3, $2, s, "standing")) hasrel = 1
      if (s == "pending" || s == "active") { open[$1] = $3; if ($3 == "integrate" && all != "0") print "release" }
      next }
    $2 == "wait" && ($1 in open) && $3 ~ /^approval:[A-Za-z0-9][A-Za-z0-9._-]*$/ {
      if ($3 == "approval:release" && open[$1] == "integrate" && !hasrel) next
      print substr($3, 10) }' | sort -u
}

# units_order <plan> -> the regression row's id, exit 0, when the plan is in the order build, regression, review,
# release: a test row at Step 5 or earlier that is no point, and a doc row at Step 7 or later, neither dropped; else 1.
units_order() {
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' "$_PLAN_READ_RELEASE_AWK$(_units_cell_awk)"'
    tolower($10) == "dropped" || $2 !~ /^[0-9]+$/ { next }
    $3 == "test" && $2 + 0 <= 5 && reg == "" && !marked($4) { reg = $1 }
    release_row($3, $2) { rel = 1 }
    END { if (reg == "" || !rel) exit 1; print reg }'
}

units_release_asked() {
  units_order "${1:-}" >/dev/null 2>&1 && return 0
  units_rows "${1:-}" 2>/dev/null | awk -F'\t' '$3 == "integrate" && tolower($10) != "dropped" { f = 1; exit } END { exit !f }'
}

_units_ext_re() { printf '%s' '^ext:[A-Za-z0-9][A-Za-z0-9._-]*$'; }

# proof.sh is sourced once, at load: readiness is asked inside command substitutions, where a lazy source is paid
# again on every call.
bionic_need proof.sh proof_awk || :
# _UNITS_READS_NORM: lib/alias.sh `alias_awk_norm reads`, for the awk readers of a reads token. _units_proof_awk ->
# proof.sh `proof_awk`, or one taking no line as a proof.
_UNITS_READS_NORM=" "; declare -F _proof_alias_norm >/dev/null 2>&1 && _UNITS_READS_NORM="$(_proof_alias_norm reads t)"
_units_proof_awk() {
  if declare -F proof_awk >/dev/null 2>&1; then
    proof_awk
  else
    printf '%s' ' function proof_fields(s) { PROOF_KIND = ""; PROOF_HEAD = ""; return 0 } '
  fi
}

# _units_sched <mode> <plan> <step> -> the one program behind the scheduling verbs, so their answers agree. It reads
# UNITS_LIVE_HEAD, UNITS_READINGS_STATE and UNITS_FACTS_STATE from the caller; `holds` takes a row id as <step>.
_units_sched() {
  case " edges range liverows holds whole questions waits " in *" ${1:-} "*) ;; *) case "${3:-}" in ''|*[!0-9]*) return 2 ;; esac ;; esac
  [ "${_UNITS_MEMO_PLAN:-}" = "${2:-}" ] || ! _units_held_cmd || { units_memoised "${2:-}" _units_sched "$@"; return; }
  _units_once _units_sched "${2:-}" "${1:-} ${3:-}|${UNITS_LIVE_HEAD:-}|${UNITS_READINGS_STATE:-}|${UNITS_FACTS_STATE:-}|${_UNITS_EVIDENCE:-}|${_UNITS_QUESTION:-}|${_UNITS_READER:-}|${PROOF_QUESTIONS:-}" \
    _units_sched_on "$@"
}
_units_sched_on() {
  local mode="${1:-}" plan="${2:-}" step="${3:-}" rows i fst rst rc wts proofs unb _UNITS_PROSE=""
  local _UNITS_FACTS_PLAN="${_UNITS_FACTS_PLAN:-}" _UNITS_FACTS="${_UNITS_FACTS:-}" _UNITS_FACTS_FILE="${_UNITS_FACTS_FILE:-}"
  local _UNITS_FACTS_KEY="${_UNITS_FACTS_KEY:-}"
  rows="$(units_rows "$plan")" || return
  [ -n "$rows" ] || return 0
  [ "$_UNITS_FACTS_PLAN" = "$(_units_origin "$plan")" ] || _units_fold "$plan" || return 2
  proofs="$(_units_proofs "$plan")" || return 2
  _UNITS_PLACE="$(_units_once _units_place "$plan" "" _units_place "$plan")" || return 2
  # The program exits 3 when an answer turns on the regression state and 4 on the readings' state; each is then asked
  # once, in the order asked, and the program runs again. A plan whose waits cannot be read schedules nothing.
  wts="$(_units_waits "$plan")" || return 1
  # An unborn row stays in the rows and the waits as a pending row the program never offers, so each row that waits on
  # it waits and names it; its registration or its drop is what releases them.
  unb="$(_units_once _units_unborn "$plan" "" units_unborn "$plan")" || return 2
  if [ -n "$unb" ]; then
    unb=" $(printf '%s\n' "$unb" | cut -f1 | tr '\n' ' ')"
    rows="$(printf '%s\n' "$rows" | awk -F'\t' -v OFS='\t' -v u="$unb" 'index(u, " " $1 " ") && $10 == "pending" { $10 = "unborn" } { print }')"
  fi
  fst="$(_units_floor_kept "$plan")"; rst="${UNITS_READINGS_STATE:-}"
  case "$rows" in *$'\t'review$'\t'*) _UNITS_PROSE="$(_units_once _units_prose_ids "$plan" "" _units_prose_ids "$plan" "$rows")" ;; esac
  _units_sched_run "$mode" "$plan" "$step" "$rows" "$fst" "$rst" "$wts" "$proofs"; rc=$?
  for i in 1 2; do
    if [ "$rc" -eq 3 ] && [ -z "$fst" ]; then fst="$(_units_floor_state "$plan")"
    elif [ "$rc" -eq 4 ] && [ -z "$rst" ]; then rst="$(_units_readings_state "$plan")"
    else break
    fi
    _units_sched_run "$mode" "$plan" "$step" "$rows" "$fst" "$rst" "$wts" "$proofs"; rc=$?
  done
  return "$rc"
}

_units_sched_run() {
  local ap; ap="$(_units_facts_cat 'index($0, "|ev=approval|")')"
  {
    printf '\034rows\n%s\n\034facts\n%s\n\034waits\n%s\n' "$4" "$ap" "$7"
    [[ $ap != *'|by=standing.'* ]] || { bionic_need owed.sh owed_waiting && owed_waiting "$2"; }
    printf '\034proofs\n%s\n' "$8"
  } | _UNITS_FLOOR_ST="$5" _UNITS_READ_ST="$6" _UNITS_FACTS_ST="${UNITS_FACTS_STATE:-}" awk -F'\t' -v mode="$1" -v want="$3" \
      -v livehead="${UNITS_LIVE_HEAD:-}" -v evid="${_UNITS_EVIDENCE:-}" \
      -v plancur="${_UNITS_PLACE%% *}" -v planapby="${_UNITS_PLACE##* }" \
      -v liveq="${_UNITS_QUESTION:-}" -v pq="${PROOF_QUESTIONS:-}" -v regno="$(_units_regno "$2")" \
      -v extre="$(_units_ext_re)" -v prose="${_UNITS_PROSE:-}" 'BEGIN { livehead = tolower(livehead) }'"$(_units_proof_awk)$(_units_files_awk)$(_units_cell_awk)$(_units_sched_awk)"
}

# _units_floor_state <plan> -> lib/proof.sh `proof_state`'s line, kept for the memo's command.
_units_floor_state() {
  local plan="${1:-}" tree st=""
  st="$(_units_floor_kept "$plan")"
  [ -z "$st" ] || { printf '%s\n' "$st"; return 0; }
  tree="$(_units_plan_tree "$plan")"
  if declare -F proof_state >/dev/null 2>&1; then
    st="$(proof_state "$plan" "$tree" 2>/dev/null | awk 'NR == 1')"
  fi
  case "$st" in
    covered*|uncovered*|owed"	"?*) ;;
    *) st="$(printf 'uncovered\tthe proof state cannot be computed here (lib/proof.sh)')" ;;
  esac
  [ -z "${_UNITS_MEMO_FLOOR:-}" ] || printf '%s\n%s\n' "$plan" "$st" > "$_UNITS_MEMO_FLOOR" 2>/dev/null
  printf '%s\n' "$st"
}

# _units_readings_state <plan> -> `covered` when lib/proof.sh `facts_state`'s review lines hold at the working branch's
# head, else those that do not, fields space-joined and `; `-joined; a sentence of why when it cannot be computed.
_units_readings_state() {
  local plan="${1:-}" tree head out rc
  declare -F facts_state >/dev/null 2>&1 && declare -F proof_branch_head >/dev/null 2>&1 \
    || { printf 'the reviews cannot be judged here (lib/proof.sh)'; return 0; }
  # facts_state reads the docs root through lib/roots.sh `docs_root`; without it a docs-only landing would owe.
  declare -F _proof_roots_load >/dev/null 2>&1 && _proof_roots_load
  tree="$(_units_plan_tree "$plan")"
  head="$(proof_branch_head "$plan" "$tree" 2>/dev/null)" \
    || { printf 'the working branch names no commit, so there is no head to judge the reviews at'; return 0; }
  # Exit 2 is the judge's could-not-deal; its stderr tells a failed fold from a plan it cannot deal.
  out="$(facts_state "$plan" "$head" 2>&1)"; rc=$?
  case "$rc:$out" in
    2:*"$(bionic_unread '')"*) printf '%s: its facts did not fold; ask again' "$(bionic_unread "the run's facts")"; return 0 ;;
    2:*) printf "the plan's rigor and scale cannot be dealt"; return 0 ;;
  esac
  out="$(printf '%s\n' "$out" | awk -F'\t' '$1 == "review" && $NF != "covered" { $1 = $1; printf "%s%s", (n++ ? "; " : ""), $0 }' OFS=' ')"
  printf '%s' "${out:-covered}"
}

_units_floor_kept() {
  local p="" st=""
  [ -n "${_UNITS_MEMO_FLOOR:-}" ] && [ -f "$_UNITS_MEMO_FLOOR" ] || return 0
  { IFS= read -r p; IFS= read -r st; } < "$_UNITS_MEMO_FLOOR" 2>/dev/null
  [ "$p" = "${1:-}" ] && printf '%s' "$st"
  return 0
}

# _units_files_awk -> the one Files matcher, as awk functions: `in_docs(e)` (under `.bionic/` or a docs head), and
# `writes_head`, `covers`, `overlap`, `pass_of`, `cell_covers`. No apostrophe inside it: it is single-quoted.
_units_files_awk() {
  local h
  bionic_need root.sh docs_heads
  h="$(docs_heads)"
  printf 'function in_docs(e) { return (index(e, ".bionic/") == 1 || e ~ /^(%s)\//) }\n' "${h//$'\n'/|}"
  printf '%s' '
    function writes_head(cell,   a, m, k, e) {
      m = split(cell, a, ",")
      for (k = 1; k <= m; k++) {
        e = a[k]; sub(/^[ \t]+/, "", e); sub(/[ \t]+$/, "", e); sub(/^\.\//, "", e)
        if (e == "" || e !~ /[\/.*?]/ || e ~ /[ \t]/) continue
        if (!in_docs(e)) return 1
      }
      return 0
    }
    function isglob(e) { return (index(e, "*") > 0 || index(e, "?") > 0) }
    # glob_re(g): g as an anchored ERE. Files globs with * and ? only, so a bracket is escaped as a literal.
    function glob_re(g,   o) {
      if (g in gre) return gre[g]
      o = g
      gsub(/[.+^$(){}|\\]/, "\\\\&", g); gsub(/\[/, "\\\\&", g); gsub(/\*/, ".*", g); gsub(/\?/, ".", g)
      gre[o] = "^" g "$"
      return gre[o]
    }
    # covers(e, p): the Files entry e covers the path p (brief.sh in_files).
    function covers(e, p,   ls, lp) {
      if (e == p) return 1
      if (isglob(e)) return (p ~ glob_re(e))
      if (substr(e, length(e)) == "/" && index(p, e) == 1) return 1
      if (index(p, e "/") == 1) return 1
      ls = length(e); lp = length(p)
      if (ls > lp && substr(e, ls - lp) == "/" p) return 1
      if (lp > ls && substr(p, lp - ls) == "/" e) return 1
      return 0
    }
    # overlap(a, b): either covers the other, or two globs whose literal prefixes nest: a pair that might collide.
    function overlap(a, b,   pa, pb) {
      if (covers(a, b) || covers(b, a)) return 1
      if (isglob(a) && isglob(b)) {
        pa = a; sub(/[*?].*$/, "", pa); pb = b; sub(/[*?].*$/, "", pb)
        return (index(pa, pb) == 1 || index(pb, pa) == 1)
      }
      return 0
    }
    # cell_covers(cell, p[, pass]): an entry of the Files cell covers p, or with pass has p as a later pass.
    function cell_covers(cell, p, pass,   a, m, k, e) {
      sub(/^\.\//, "", p)
      m = split(cell, a, /[ \t]*,[ \t]*/)
      for (k = 1; k <= m; k++) {
        e = a[k]; gsub(/`/, "", e); sub(/^[ \t]+/, "", e); sub(/[ \t]+$/, "", e); sub(/^\.\//, "", e)
        if (e != "" && (pass ? pass_of(e, p) : covers(e, p))) return 1
      }
      return 0
    }
    # pass_of(e, p): p is <stem>-<n>.md beside the record e, <stem>.md, n from 2.
    function pass_of(e, p,   s, n) {
      if (e !~ /\.md$/ || isglob(e)) return 0
      s = substr(e, 1, length(e) - 3) "-"
      if (index(p, s) != 1) return 0
      n = substr(p, length(s) + 1)
      return (n ~ /^([2-9]|[1-9][0-9]+)\.md$/)
    }
'
}

# units_pass_of <Files cell> <path> -> rc 0 if the path is a later pass of a record the cell names.
units_pass_of() {
  awk -v c="${1:-}" -v p="${2:-}" "$(_units_files_awk)"'BEGIN { exit !cell_covers(c, p, 1) }'
}

# units_changes <plan> <id> -> the shared functions the row's section says its change alters the meaning of, from its
# `changes: <function>[, <function>]` line, one a line; nothing for `changes: none`. rc 1 when the section holds no
# such line, 3 when the line is neither `none` nor a list of function names.
units_changes() {
  local v
  v="$(plan_read_section "${1:-}" "${2:-}" changes 2>/dev/null)" || return 1
  v="${v//\`/}"
  [ "$v" != none ] || return 0
  printf '%s\n' "$v" | awk '
    { n = split($0, a, /[ \t]*,[ \t]*/); for (i = 1; i <= n; i++) { if (a[i] !~ /^[A-Za-z_][A-Za-z0-9_]*$/) exit 3; if (!s[a[i]]++) o[++m] = a[i] } }
    END { if (!m) exit 3; for (i = 1; i <= m; i++) print o[i] }'
}

# units_uses <repo> <rev> <function>... -> `<function>\t<path>\t<line>` for each line of the tracked tree at <rev>,
# outside the docs root, that holds the function's name as a whole word; a name no line holds prints
# `<function>\t-\t-`, so a misspelling is told from an unused name by the caller. rc 2 when git cannot search <rev>.
units_uses() {
  local repo="${1:-}" rev="${2:-}" docs n out rc ex=()
  shift 2 || return 2
  bionic_need roots.sh docs_root || return 2
  docs="$(docs_root "$repo")"
  case "$docs" in "$repo"/?*) ex=(":(exclude)${docs#"$repo"/}") ;; esac
  for n in "$@"; do
    # -z keeps a path whole whatever it holds; the NULs become tabs before the shell holds the text, and git's own
    # status rides the last line.
    out="$({ git -C "$repo" grep -I -n -w -F -z -e "$n" "$rev" -- . ${ex[@]+"${ex[@]}"} 2>/dev/null; printf '\nrc=%s' "$?"; } | tr '\0' '\t')"
    rc="${out##*rc=}"; out="${out%rc=*}"
    case "$rc" in 0) ;; 1) printf '%s\t-\t-\n' "$n"; continue ;; *) return 2 ;; esac
    printf '%s' "$out" | awk -F'\t' -v n="$n" -v pre="$rev:" 'index($1, pre) == 1 { print n "\t" substr($1, length(pre) + 1) "\t" $2 }'
  done
}

# _units_cell_awk -> awk `marked(t)`, whether task cell t carries the whole-run point tag ` · point` (by `index`: it
# holds a multibyte glyph), and `kdef(kind, step[, task])`, the reads of a row whose cell is empty. The floor, a test
# row at Step 6 or later, reads the readings; a point reads the approval alone; at `regression: no` (`regno`) the
# integrate row reads no floor; a correction, the merge.
_units_cell_awk() {
  printf '%s' '
    function marked(t) { return index(t " · ", " · point · ") > 0 }
    function kdef(k, s, t) {
      if (k == "test" && marked(t)) return "approval:plan"
      if (k == "test" && s ~ /^[0-9]+$/ && s + 0 >= 6) return "approval:plan, proof:review, head"
      if (k == "verify" || k == "walk" || k == "test" || k == "doc") return "approval:plan, head"
      if (k == "review") return "approval:plan, live:head"
      if (k == "integrate") return (regno == "1") ? "proof:review, head" : "proof:regression, proof:review, head"
      if (k == "close" || k == "correction") return "merge"
      return "approval:plan"
    }
'
}

_units_regno() {
  declare -F proof_regression >/dev/null 2>&1 || return 0
  [ "$(proof_regression "${1:-}")" != no ] || printf '1'
}

units_writes_head() {
  printf '%s\n' "${1:-}" | awk "$(_units_files_awk)"'{ exit !writes_head($0) }'
}

_units_questions_awk() {
  printf '%s' '
    function isq(q,   a, m, k) {
      if (q == "") return 0
      m = split(pq, a, " ")
      for (k = 1; k <= m; k++) if (a[k] == q) return 1
      return 0
    }
'
}

# _units_publish_order <origin plan> <rows> -> `<id>=<n> …`, each landed row's place in the landing record (the line of
# its last `published` event); nothing when no release row has landed or no record is a file, and callers then judge
# by the plan's order; 2 when the record cannot be read. A copy's caller hands the plan it was copied from.
_units_publish_order() {
  local plan="${1:-}" rec lands
  printf '%s\n' "${2:-}" | awk -F'\t' "$_PLAN_READ_RELEASE_AWK"'release_row($3, $2, $10, "landed") { f = 1 } END { exit !f }' || return 0
  declare -F proof_debt_record >/dev/null 2>&1 || return 0
  rec="$(proof_debt_record "$plan" 2>/dev/null)" && _proof_fields && line_held "$rec" || return 0
  lands="$(units_record_landings "$rec")" || return 2
  [ -n "$lands" ] || return 0
  printf '%s\n' "$lands" | awk -F'\t' '
    { pos[$2] = $1 }
    END { for (r in pos) printf "%s%s=%d", (c++ ? " " : ""), r, pos[r] }'
}

# _units_post_awk -> awk `post_wait`, `after`, `later` and `post_reader` over the caller's row arrays and `pubs`. A fix
# landed after the release is read as a piece: `post_reader(j, r)` is 1 when review row j reads only `approval:plan`,
# `head` and paths that only rows published after release row r write, naming one.
_units_post_awk() {
  printf '%s' '
    function post_wait(   imp, m0, o0, i0) {
      if ($2 == "kind") {
        split("", imp); m0 = split($5, o0, ","); for (i0 = 1; i0 <= m0; i0++) imp[o0[i0]] = 1
        m0 = split($4, o0, ","); for (i0 = 1; i0 <= m0; i0++) if (!(o0[i0] in imp)) wtn[$1] = wtn[$1] (wtn[$1] == "" ? "" : ",") o0[i0]
      } else if ($2 == "row") { m0 = split($4, o0, ","); for (i0 = 1; i0 <= m0; i0++) nmd[$1, o0[i0], $3] = 1 }
    }
    function after(a, b) { return (stp[a] + 0 > stp[b] + 0 || (stp[a] + 0 == stp[b] + 0 && a + 0 > b + 0)) }
    function later(w, r,   m, a, k, p) {
      if (!pub_done) {
        pub_done = 1
        m = split(pubs, a, " ")
        for (k = 1; k <= m; k++) { p = index(a[k], "="); if (p) pubpos[substr(a[k], 1, p - 1)] = substr(a[k], p + 1) + 0 }
      }
      if (id[r] in pubpos) {
        if (id[w] in pubpos) return (pubpos[id[w]] > pubpos[id[r]])
        if (sta[w] != "landed") return 1
      }
      return after(w, r)
    }
    function post_reader(j, r,   m, a, k, t, w, hit, named) {
      named = 0
      m = split(wtn[id[j]], a, ",")
      for (k = 1; k <= m; k++) {
        t = a[k]; gsub(/^[ \t]+|[ \t]+$/, "", t)
        if (t == "" || t == "approval:plan" || t == "head") continue
        hit = 0
        for (w = 1; w <= n; w++) {
          if (w == j || sta[w] == "dropped" || !((id[j], t, id[w]) in nmd)) continue
          if (!later(w, r)) return 0
          hit = 1
        }
        if (!hit) return 0
        named = 1
      }
      return named
    }
'
}

# units_post_readers <plan> [<origin>] -> `<id>\t<status>\t<read|unread>` per review row after a landed release row
# that `post_reader` admits, table order; `read` when each record path in its Files is a registered review's evidence.
# Nothing for a page not at 15.
units_post_readers() {
  local plan="${1:-}" origin="${2:-}" rows proofs waits=""
  rows="$(units_rows "$plan")" || return 1
  [ -n "$rows" ] || return 0
  [ "$(plan_read_header "$plan" canonical_sdlc_version 2>/dev/null)" = canonical_sdlc_version=15 ] || return 0
  waits="$(_units_waits "$plan")" || return 1
  proofs="$(_units_proofs "${origin:-$plan}")" || return 1
  { printf '%s\n\034\n' "$rows"; [ -z "$proofs" ] || printf '%s\n' "$proofs"; [ -z "$waits" ] || printf '\035\n%s\n' "$waits"; } \
    | awk -F'\t' -v pubs="$(_units_publish_order "${origin:-$plan}" "$rows")" "$_PLAN_READ_RELEASE_AWK$(_units_files_awk)$(_units_post_awk)$(_units_proof_awk)"'
    $0 == "\034" { p = 1; next }
    $0 == "\035" { p = 2; next }
    p == 2 { post_wait(); next }
    !p { if ($1 != "") { n++; id[n] = $1; stp[n] = $2; knd[n] = $3; fil[n] = $9; sta[n] = $10 }; next }
    proof_fields($0) && PROOF_KIND == "review" && PROOF_EVIDENCE != "" { ev[++ne] = PROOF_EVIDENCE }
    END {
      for (r = 1; r <= n; r++) if (release_row(knd[r], stp[r], sta[r], "landed")) rel[r] = 1
      for (j = 1; j <= n; j++) {
        if (knd[j] != "review" || sta[j] == "dropped" || stp[j] !~ /^[0-9]+$/) continue
        ok = 0
        for (r in rel) if (after(j, r) && post_reader(j, r)) { ok = 1; break }
        if (!ok) continue
        m = split(fil[j], e, ","); read = 0; unread = 0
        for (k = 1; k <= m; k++) {
          gsub(/^[ \t`]+|[ \t`]+$/, "", e[k]); sub(/^\.\//, "", e[k])
          if (e[k] == "" || !in_docs(e[k])) continue
          read = 1; got = 0
          for (x = 1; x <= ne; x++) if (covers(e[k], ev[x])) { got = 1; break }
          if (!got) unread = 1
        }
        printf "%s\t%s\t%s\n", id[j], sta[j], ((read && !unread) ? "read" : "unread")
      }
    }'
}

# _units_sched_awk -> the program `_units_sched` runs; no apostrophe inside it (it is single-quoted).
_units_sched_awk() {
  _units_questions_awk
  printf '%s' "$_PLAN_READ_RELEASE_AWK"
  printf '%s' '
    $0 == SUBSEP "rows" { part = 1; next }
    $0 == SUBSEP "facts" { part = 2; next }
    $0 == SUBSEP "waits" { part = 3; next }
    $0 == SUBSEP "proofs" { part = 4; next }
    part == 1 {
      if ($1 == "") next
      n++; id[n] = $1; stp[n] = $2; knd[n] = $3; tsk[n] = $4; agt[n] = $5; dep[n] = $6; fil[n] = $9; st[n] = $10
      if (st[n] == "unborn") { st[n] = "pending"; unb[n] = 1 }
      at[$1] = n
      next
    }
    # The waits: `<id> kind <kind> <waits>` and `<id> row <row> <reads>` (lib/plan-read.sh plan_read_waits), then owed_waiting.
    part == 3 {
      if (NF == 3) wsum[$1, $2] = $3
      if ($2 == "kind") { wl[$1] = $4; wim[$1] = "," $5 "," }
      if ($2 == "row") { m = split($4, a, ","); for (k = 1; k <= m; k++) wr[$1, a[k]] = wr[$1, a[k]] " " $3 }
      next
    }
    part == 2 {
      if (index($0, "|ev=approval|") && match($0, /\|key=[^|]+/)) { appr[ak = substr($0, RSTART + 5, RLENGTH - 5)] = $0 "|"; gsub(/,/, "|", appr[ak]) }
      next
    }
    part == 4 {
      if (proof_fields($0)) {
        proved[PROOF_KIND] = 1; prvh[PROOF_KIND] = PROOF_HEAD
        pn++
        if (PROOF_KIND == "review" && PROOF_QUESTION != "") { prvq[PROOF_QUESTION] = PROOF_HEAD; prvn[PROOF_QUESTION] = pn }
        if (PROOF_KIND == "review" && PROOF_QUESTION != "" && PROOF_SCOPE == "whole") wholeq[PROOF_QUESTION] = 1
      }
      next
    }

    function trim(v) { sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); return v }
    function isopen(j) { return (st[j] == "pending" || st[j] == "active") }
    # stn(j): the state a wait names its writer by; an unborn row is pending to every rule and named unborn.
    function stn(j) { return unb[j] ? "unborn" : st[j] }
    # apprmet(nm, i): approval:plan needs the approval and a step of 4 or later; any other, its approval, an early yes
    # one only at the sum its grant holds for row i.
    function apprmet(nm, i) {
      if (nm == "plan") return (planapby && plancur ~ /^[0-9]+$/ && plancur + 0 >= 4)
      if (!(nm in appr) || !match(appr[nm], /\|by=standing[.][0-9]+\|/)) return (nm in appr)
      return index(appr[substr(appr[nm], RSTART + 4, RLENGTH - 5)], nm ":" id[i] ":" wsum[nm, id[i]] "|")
    }
    function writes(j, p,   k) {
      for (k = 1; k <= nfe[j]; k++) if (overlap(fe[j, k], p) || (knd[j] == "review" && pass_of(fe[j, k], p))) return 1
      return 0
    }

    # The path index: each literal Files entry of an open row filed under E: itself, P: each prefix ending at a slash
    # and S: each tail after one, so a literal path asks a few keys; globs are listed (gl*, marked gm*) and scanned.
    function ixput(key, j, k) { ixn[key]++; ixj[key, ixn[key]] = j; ixk[key, ixn[key]] = k }
    function ixadd(j, k,   e, l, p) {
      e = fe[j, k]
      if (isglob(e)) {
        ngl++; glj[ngl] = j; glk[ngl] = k
        if (bg[j, k]) { ngm++; gmj[ngm] = j; gmk[ngm] = k }
        return
      }
      ixput("E:" e, j, k)
      l = length(e)
      for (p = 1; p <= l; p++) {
        if (substr(e, p, 1) != "/") continue
        ixput("P:" substr(e, 1, p), j, k)
        if (p < l) ixput("S:" substr(e, p + 1), j, k)
      }
    }
    function ixlk(key, mk,   q) {
      for (q = 1; q <= ixn[key]; q++) {
        if (mk && !bg[ixj[key, q], ixk[key, q]]) continue
        nc++; cj[nc] = ixj[key, q]; ck[nc] = ixk[key, q]
      }
    }
    function entries(t, mk,   l, p, q, j, k) {
      nc = 0
      if (isglob(t)) {
        for (j = 1; j <= n; j++) {
          if (!isopen(j)) continue
          for (k = 1; k <= nfe[j]; k++)
            if ((!mk || bg[j, k]) && overlap(fe[j, k], t)) { nc++; cj[nc] = j; ck[nc] = k }
        }
        return
      }
      ixlk("E:" t, mk)
      l = length(t)
      for (p = 1; p <= l; p++) {
        if (substr(t, p, 1) != "/") continue
        ixlk("E:" substr(t, 1, p), mk)
        if (p > 1) ixlk("E:" substr(t, 1, p - 1), mk)
        if (p < l) ixlk("E:" substr(t, p + 1), mk)
      }
      if (substr(t, l) == "/") ixlk("P:" t, mk)
      ixlk("P:" t "/", mk)
      ixlk("S:" t, mk)
      if (mk) { for (q = 1; q <= ngm; q++) if (overlap(fe[gmj[q], gmk[q]], t)) { nc++; cj[nc] = gmj[q]; ck[nc] = gmk[q] } }
      else    { for (q = 1; q <= ngl; q++) if (overlap(fe[glj[q], glk[q]], t)) { nc++; cj[nc] = glj[q]; ck[nc] = glk[q] } }
    }
    function cand(i, t,   m, w, k, j, y) {
      ncw = 0; m = split(wr[id[i], t], w, " ")
      for (k = 1; k <= m; k++) {
        if (!(w[k] in at)) continue
        j = at[w[k]]
        for (y = ncw; y > 0 && cw[y] > j; y--) cw[y + 1] = cw[y]
        cw[y + 1] = j; ncw++
      }
    }
    function addtok(i, t) {
      t = trim(t)
      '"$_UNITS_READS_NORM"'
      if (t == "" || t !~ /[A-Za-z0-9]/) return
      ntk[i]++; tk[i, ntk[i]] = t
      if (t == "live:head") rlive[i] = 1
      else if (substr(t, 1, 10) == "live:head:") { rlive[i] = 1; addq(i, substr(t, 11)) }
    }
    function addq(i, s,   m, k, qa) {
      if (knd[i] != "review") rbadq[i] = 1
      m = split(s, qa, "+")
      if (m == 0) rbadq[i] = 1
      for (k = 1; k <= m; k++) {
        if (!isq(qa[k])) { rbadq[i] = 1; continue }
        if ((i, qa[k]) in hasq) continue
        hasq[i, qa[k]] = 1; nq[i]++; rq[i, nq[i]] = qa[k]
        qlab[i] = (nq[i] > 1 ? qlab[i] "+" : "") qa[k]
      }
    }
    function qshare(i, j,   k) {
      if (!nq[i] || !nq[j]) return 1
      for (k = 1; k <= nq[i]; k++) if ((j, rq[i, k]) in hasq) return 1
      return 0
    }
    function live_oldest(i, past,   k, q, o) {
      o = ""
      for (k = 1; k <= nq[i]; k++) {
        q = rq[i, k]
        if (!(q in prvq)) return ""
        if (past && prvq[q] == livehead) continue
        if (o == "" || prvn[q] < prvn[o]) o = q
      }
      return o
    }

    function live_sat(i, a, t,   c, j, lw, ow) {
      if (a == "head" || substr(a, 1, 5) == "head:") return !head_open(i, t) && live_head(i)
      if (a == "record") return 1
      if (substr(a, 1, 6) == "proof:") return (substr(a, 7) in proved)
      if (substr(a, 1, 9) == "approval:") return apprmet(substr(a, 10), i)
      if (a !~ /[\/.*?]/ || a ~ /[ \t:!]/) return 0
      lw = 0; ow = 0; cand(i, t)
      for (c = 1; c <= ncw; c++) {
        j = cw[c]
        if (j == i || st[j] == "dropped") continue
        if (st[j] == "landed") lw = 1; else if (isopen(j)) ow = 1
      }
      return (lw || !ow)
    }
    function head_open(i, t,   c, j) {
      cand(i, t)
      for (c = 1; c <= ncw; c++) {
        j = cw[c]
        if (j == i || !isopen(j) || rlive[j] || index(wl[id[j]], "proof:review")) continue
        lwhy = knd[j] " " id[j] " is open"; return 1
      }
      return 0
    }
    # live_head(i): row i may read the moving head: no open row of its kind sharing a question goes first, and work
    # has landed past its last reading; past it the judge decides (live_judge). A wait sets lwhy.
    function live_head(i,   j, h, k, o) {
      if (rbadq[i]) { lwhy = "the read names a question outside " pq " or sits on a row that is not a review"; return 0 }
      for (j = 1; j <= n; j++) {
        if (j == i || knd[j] != knd[i] || !qshare(i, j)) continue
        if (st[j] == "active") { lwhy = knd[i] " " id[j] " is open (active)"; return 0 }
        if (st[j] == "pending" && rlive[j] && j < i && !(nq[i] && live_idle(j))) { lwhy = knd[i] " " id[j] " goes first"; return 0 }
      }
      if (nq[i]) {
        for (k = 1; k <= nq[i]; k++) if (!(rq[i, k] in prvq)) {
          for (j = 1; j <= n; j++) if (j != i && st[j] == satisfied && code[j]) return 1
          lwhy = "nothing has landed yet"; return 0
        }
        if (livehead == "") {
          o = live_oldest(i, 0)
          lwhy = "the head past the " o " review proof at " substr(prvq[o], 1, 12) " is not known here"; return 0
        }
        if (live_oldest(i, 1) == "") { lwhy = "nothing landed past the " qlab[i] " review proof at " substr(livehead, 1, 12); return 0 }
        return live_judge(i)
      }
      if (!("review" in prvh)) {
        for (j = 1; j <= n; j++) if (j != i && st[j] == satisfied && code[j]) return 1
        lwhy = "nothing has landed yet"; return 0
      }
      h = prvh["review"]
      if (livehead == "") { lwhy = "the head past the review proof at " substr(h, 1, 12) " is not known here"; return 0 }
      if (livehead == h) { lwhy = "nothing landed past the review proof at " substr(h, 1, 12); return 0 }
      return live_judge(i)
    }

    function rdparse(   m, E, k, f) {
      if (rdp) return rdok
      rdp = 1; rdok = (readst == "covered")
      m = split(readst, E, "; ")
      for (k = 1; k <= m; k++) {
        split(E[k], f, " ")
        if (f[1] == "review" && f[4] == "piece" && f[2] != "") { rdok = 1; rdq[f[2]] = f[5] }
      }
      return rdok
    }
    function live_owes(i,   k, q) {
      if (nq[i]) { for (k = 1; k <= nq[i]; k++) { q = rq[i, k]; if ((q in rdq) && (rdq[q] == "uncovered" || rdq[q] == "absent")) return 1 } return 0 }
      for (q in rdq) if (rdq[q] == "uncovered" || rdq[q] == "absent") return 1
      return 0
    }
    function live_judge(i,   k, q, s, m, Q) {
      if (readst == "") { needread = 1; lwhy = "the reviews are judged by facts_state and are not known here"; return 0 }
      if (!rdparse()) { lwhy = "the reviews are not known here: " readst; return 0 }
      if (live_owes(i)) return 1
      s = ""
      if (nq[i]) m = nq[i]; else m = split(pq, Q, " ")
      for (k = 1; k <= m; k++) {
        q = (nq[i] ? rq[i, k] : Q[k])
        s = s (k > 1 ? ", " : "") q " " ((q in rdq) ? rdq[q] : "covered")
      }
      lwhy = "the judge (facts_state) reads " s " at " substr(livehead, 1, 12) "; only an uncovered question is read again"
      return 0
    }
    # revcover(j, p): review row j is met once it covers the head, and for a row whose Files are all prose (p) once each
    # of its questions has a reading: a change landed past that reading holds only the code that reads it.
    function revcover(j, p,   k) {
      if (knd[j] != "review") return 0
      if (nq[j]) { for (k = 1; k <= nq[j]; k++) if (!(rq[j, k] in prvq)) return 0 }
      else if (!("review" in prvh)) return 0
      if (p) return 1
      if (readst == "") { needread = 1; return 0 }
      return (rdparse() && !live_owes(j))
    }
    function live_past(i,   k) {
      if (!rlive[i] || rbadq[i] || livehead == "") return 0
      if (!nq[i]) return (("review" in prvh) && livehead != prvh["review"])
      for (k = 1; k <= nq[i]; k++) if (!(rq[i, k] in prvq)) return 0
      return (live_oldest(i, 1) != "")
    }

    # live_idle(j): row j writes no newer proof until something lands: each question last read at livehead, or owed
    # nothing.
    function live_idle(j,   k) {
      if (!nq[j]) {
        if (!("review" in prvh) || livehead == "") return 0
        if (livehead == prvh["review"]) return 1
        return (readst != "" && rdparse() && !live_owes(j))
      }
      if (livehead == "") return 0
      for (k = 1; k <= nq[j]; k++) if (!(rq[j, k] in prvq)) return 0
      for (k = 1; k <= nq[j]; k++) if (prvq[rq[j, k]] != livehead) break
      if (k > nq[j]) return 1
      return (readst != "" && rdparse() && !live_owes(j))
    }

    # judge(i, t): 1 when read t of row i is met; else its writers in wj[1..nw], or why in lwhy.
    function judge(i, t,   c, j, a) {
      nw = 0; lwhy = ""
      if (t ~ extre) return 0
      if (t == "approval:release" && knd[i] == "integrate" && !hasrel && index(wim[id[i]], ",approval:release,")) return 1
      if (substr(t, 1, 9) == "approval:") return apprmet(substr(t, 10), i)
      if (substr(t, 1, 5) == "live:") return live_sat(i, substr(t, 6), t)
      cand(i, t)
      if (substr(t, 1, 6) == "proof:") {
        a = substr(t, 7)
        for (c = 1; c <= ncw; c++) {
          j = cw[c]
          if (j == i || !isopen(j)) continue
          if (!(st[j] == "pending" && rlive[j] && live_idle(j))) wj[++nw] = j
        }
        # proof:review: the integrate row is met by factsst covered, any other row by the readings (readst).
        if (a == "review") {
          if (nw) return 0
          if (knd[i] != "integrate") {
            if (readst == "") { needread = 1; lwhy = "the reviews are judged by facts_state and are not known here"; return 0 }
            if (readst == "covered") return 1
            lwhy = "the reviews do not hold (facts_state): " readst
            return 0
          }
          if (factsst == "covered") return 1
          if (factsst == "") lwhy = "the facts the run owes are judged by the tick (facts_state) and are not known here"
          else lwhy = "the facts the run owes do not hold (facts_state): " factsst
          return 0
        }
        # proof:regression with no open writer is met while the floor state is covered; unknown, it sets needfloor.
        if (nw == 0 && a == "regression" && (a in proved) && !skipfloor) {
          if (floorst == "") needfloor = 1
          else if (floorst ~ /^owed\t/) {
            lwhy = "the whole run at " substr(prvh["regression"], 1, 12) " left " substr(floorst, 6) \
              " red, each owed until a later landing runs it green; a fix row, or proof-add inherited <suite> when it is red at the base too"
            return 0
          }
          else if (floorst !~ /^covered/) {
            fr = floorst; sub(/^[^\t]*\t?/, "", fr)
            if (fr == "") fr = "the proof state could not be computed"
            lwhy = "the regression is one whole run plus each later commit proved; past the proof at " \
              substr(prvh["regression"], 1, 12) ", " fr "; run the suites its row named"
            return 0
          }
        }
        return (nw == 0 && (a in proved))
      }
      # A row id waits until it lands or is dropped; a review row, which never lands, is met by its cover (revcover).
      if (t in at) {
        for (c = 1; c <= ncw; c++) if (st[cw[c]] != satisfied && st[cw[c]] != "dropped" && !revcover(cw[c], index(prose, " " id[i] " "))) wj[++nw] = cw[c]
        return (nw == 0)
      }
      if (t == "head" || t == "record" || t == "merge" || (t ~ /[\/.*?]/ && t !~ /[ \t:!]/)) {
        for (c = 1; c <= ncw; c++) if (cw[c] != i && isopen(cw[c])) wj[++nw] = cw[c]
        return (nw == 0)
      }
      return 0
    }

    # bang(i): the rows holding row i on an unmergeable path, in hb[1..nh], the marked path in hp: active, or pending
    # above row i.
    function bang(i,   j, k, m, c) {
      nh = 0
      if (!nbg) return 0
      bgen++
      for (k = 1; k <= nfe[i]; k++) {
        entries(fe[i, k], !bg[i, k])
        for (c = 1; c <= nc; c++) {
          j = cj[c]; m = ck[c]
          if (j == i || !(st[j] == "active" || j < i)) continue
          if (hgen[j] != bgen) { hgen[j] = bgen; hk[j] = k; hm[j] = m }
          else if (hk[j] == k && m < hm[j]) hm[j] = m
        }
      }
      for (j = 1; j <= n; j++) {
        if (hgen[j] != bgen) continue
        nh++; hb[nh] = j; hp[nh] = (bg[i, hk[j]] ? fe[i, hk[j]] : fe[j, hm[j]]) "!"
      }
      return nh
    }

    # rowheld(i): 3 when row i is unborn, 2 when it has no numeric step, 1 when an integrate or close row waits for its
    # step, else 0.
    function rowheld(i,   gate) {
      if (unb[i]) return 3
      if (stp[i] !~ /^[0-9]+$/) return 2
      gate = (knd[i] == "integrate" || knd[i] == "close")
      return (gate && stp[i] + 0 > want + 0) ? 1 : 0
    }

    END {
      satisfied = "landed"
      floorst = ENVIRON["_UNITS_FLOOR_ST"]
      factsst = ENVIRON["_UNITS_FACTS_ST"]
      readst = ENVIRON["_UNITS_READ_ST"]
      hasrel = 0
      for (i = 1; i <= n; i++) if (release_row(knd[i], stp[i], st[i], "standing")) hasrel = 1
      for (i = 1; i <= n; i++) {
        m = split(fil[i], a, ",")
        for (k = 1; k <= m; k++) {
          e = trim(a[k]); sub(/^\.\//, "", e)
          if (e == "" || e !~ /[\/.*?]/ || e ~ /[ \t]/) continue
          mark = (substr(e, length(e)) == "!")
          if (mark) e = substr(e, 1, length(e) - 1)
          nfe[i]++; fe[i, nfe[i]] = e; bg[i, nfe[i]] = mark; nbg += mark
          if (isopen(i)) ixadd(i, nfe[i])
        }
        code[i] = writes_head(fil[i])
        # An integrate row reads approval:release in a plan carrying a release, met while no release row stands.
        m = split(wl[id[i]], a, ",")
        for (k = 1; k <= m; k++) addtok(i, a[k])
      }
      # A pending live row past its reading needs the readings: exit 4 to ask them.
      if ((mode == "ready" || mode == "held" || mode == "waiting" || mode == "edges" || mode == "holds") && readst == "")
        for (i = 1; i <= n; i++) if (st[i] == "pending" && live_past(i)) exit 4
      if (mode == "questions") {
        if (!(want in at) || !rlive[at[want]] || rbadq[at[want]]) exit
        i = at[want]; print "live"
        for (k = 1; k <= nq[i]; k++) print rq[i, k]
        exit
      }
      if (mode == "whole") {
        if (!(want in at) || !nq[at[want]] || rbadq[at[want]]) exit
        i = at[want]
        for (k = 1; k <= nq[i]; k++) if (!(rq[i, k] in wholeq)) exit
        print "whole"
        exit
      }
      # waits: each unmet read of row <want>, whatever its status, `<read><TAB><writer ids or ->`.
      if (mode == "waits") {
        if (!(want in at)) exit
        i = at[want]
        for (k = 1; k <= ntk[i]; k++) {
          m = judge(i, tk[i, k])
          if (needfloor) exit 3
          if (needread) exit 4
          if (m) continue
          s = ""; for (w = 1; w <= nw; w++) s = s (w > 1 ? " " : "") id[wj[w]]
          printf "%s\t%s\n", tk[i, k], (s == "" ? "-" : s)
        }
        exit
      }
      if (mode == "range") {
        if ((want in at) && nq[at[want]]) {
          i = at[want]
          if (rbadq[i] || livehead == "" || live_oldest(i, 1) == "") exit
          for (k = 1; k <= nq[i]; k++) {
            h = prvq[rq[i, k]]
            if (h != livehead && !(h in pst)) { pst[h] = 1; print h }
          }
          exit
        }
        if (("review" in prvh) && livehead != "" && livehead != prvh["review"]) print prvh["review"] ".." livehead
        exit
      }
      if (mode == "liverows") {
        ne = split(evid, ev, " "); liver = ENVIRON["_UNITS_READER"]
        for (i = 1; i <= n; i++) {
          if (!rlive[i]) continue
          if (liveq != "" && nq[i]) {
            if (!((i, liveq) in hasq)) continue
            if (liver != "") {
              if (agt[i] != liver || !(liveq in prvq)) continue
              for (k = 1; k <= nq[i]; k++) if (!(rq[i, k] in prvq) || prvq[rq[i, k]] != prvq[liveq]) break
              if (k <= nq[i]) continue
            }
          }
          else if (ne) { for (k = 1; k <= ne; k++) if (writes(i, ev[k])) break; if (k > ne) continue }
          printf "%s\t%s\t%s\n", id[i], knd[i], st[i]
        }
        exit
      }
      if (mode == "holds") {
        for (i = 1; i <= n; i++) {
          if (want != "") { if (id[i] != want) continue }
          else if (!(isopen(i) && (knd[i] == "verify" || knd[i] == "test") && !(knd[i] == "test" && marked(tsk[i])))) continue
          for (k = 1; k <= ntk[i]; k++) {
            if (judge(i, tk[i, k])) continue
            for (w = 1; w <= nw; w++) {
              j = wj[w]
              if (code[j] && st[j] != satisfied && st[j] != "dropped") hold[j] = 1
            }
          }
        }
        for (j = 1; j <= n; j++) if (j in hold) printf "%s\t%s\t%s\n", id[j], stp[j], st[j]
        exit
      }
      # Exit 3 when a judged row needs the regression state, 4 when one needs the readings.
      if ((mode == "ready" || mode == "held" || mode == "waiting") && floorst == "") {
        for (i = 1; i <= n; i++) {
          if (st[i] != "pending" || rowheld(i) != 0) continue
          for (k = 1; k <= ntk[i]; k++) if (tk[i, k] == "proof:regression") { judge(i, tk[i, k]); if (needfloor) exit 3 }
        }
      }
      if ((mode == "ready" || mode == "held" || mode == "waiting") && readst == "") {
        for (i = 1; i <= n; i++) {
          if (st[i] != "pending" || rowheld(i) != 0 || knd[i] == "integrate") continue
          for (k = 1; k <= ntk[i]; k++) if (tk[i, k] == "proof:review" || (tk[i, k] in at)) { judge(i, tk[i, k]); if (needread) exit 4 }
        }
      }
      for (i = 1; i <= n; i++) {
        if (mode == "edges") {
          if (!isopen(i)) continue
          for (k = 1; k <= ntk[i]; k++) {
            if (judge(i, tk[i, k])) continue
            for (w = 1; w <= nw; w++) if (isopen(wj[w])) printf "%s\t%s\t%s\n", id[wj[w]], id[i], tk[i, k]
          }
          if (st[i] == "pending" && bang(i) > 0) for (h = 1; h <= nh; h++) printf "%s\t%s\t%s\n", id[hb[h]], id[i], hp[h]
          continue
        }
        if (st[i] != "pending") continue
        held = rowheld(i)
        if (held == 3 && mode == "waiting") printf "%s\tunborn\t-\t-\n", id[i]
        if (held >= 2) continue
        skipfloor = held
        if (mode == "waiting" && held) printf "%s\tstep:%s\t-\t-\n", id[i], stp[i]
        unmet = 0; other = 0; ext = ""
        for (k = 1; k <= ntk[i]; k++) {
          if ((mode == "ready" && unmet) || (mode == "held" && other)) break
          t = tk[i, k]
          if (judge(i, t)) continue
          unmet++
          if (t ~ extre) ext = ext (ext == "" ? "" : " ") t; else other++
          if (mode != "waiting") continue
          if (nw == 0) printf "%s\t%s\t-\t-\n", id[i], (lwhy == "" ? t : t (t ~ /:$/ ? " " : ": ") lwhy)
          for (w = 1; w <= nw; w++) printf "%s\t%s\t%s\t%s\n", id[i], t, id[wj[w]], stn(wj[w])
        }
        if ((mode == "ready" && unmet) || (mode == "held" && other)) continue
        if (bang(i) > 0) {
          unmet++; other++
          if (mode == "waiting") for (h = 1; h <= nh; h++) printf "%s\t%s\t%s\t%s\n", id[i], hp[h], id[hb[h]], stn(hb[h])
        }
        if (mode == "ready" && !held && unmet == 0) print id[i]
        if (mode == "held" && other == 0) {
          if (held) printf "%s: step %s %s row waits for current: %s\n", id[i], stp[i], knd[i], stp[i]
          if (ext != "") printf "%s: held by %s\n", id[i], ext
        }
      }
    }
  '
}

# units_columns <1 at version 15> -> the Tasks columns a refusal of a row names for its repair
units_columns() {
  if [ "${1:-0}" = 1 ]; then printf 'id | step | kind | task | deps | size | serves | Files | artifact: a version-15 row is its nine authored cells.'
  else printf 'id | step | kind | task | agent | deps | size | serves | Files | worktree | base | status. A reads column is optional and may sit anywhere in the header.'; fi
}

units_runs_budget() {
  local v; v="$(plan_frontmatter_get "${1:-}" unplanned-runs)"
  case "${v:-1}" in *[!0-9]*) printf 'unplanned-runs: reads %s; it takes a whole number of unplanned whole runs, 1 when absent' "$v"; return 1 ;; esac
  printf '%s' "${v:-1}"
}

# units_runnable <plan> [criteria] -> one line a fault the plan's text shows that a later step refuses, each naming its
# fix, a row's opening on its id; rc 1 with any, 0 none, 2 when the readers do not load. It reads the plan, the design
# its spec: line names and its header, never the run's log, so the plan card, a change to the plan, a task added later
# and the commit check ask one question. `criteria` asks the criteria's faults alone.
units_runnable() {
  local plan="${1:-}" only="${2:-}" out="" v id kind task files art qs owed n first k r p
  bionic_need run.sh fix_cap_render && bionic_need scale.sh scale_tier_awk && bionic_need brief.sh brief_contract \
    && bionic_need proof.sh facts_owed || { printf '%s, so whether it can run is not known\n' "$(bionic_unloaded "the readers of a plan")"; return 2; }
  case "$only" in ''|criteria) out="$(plan_read_criteria "$plan" 2>/dev/null | awk -F'\t' "$(scale_tier_awk)$_PLAN_CELL_AWK"'
    { c = cell("criterion"); if (c == "" || seen[c]++) next; n++; t = cell("test-type"); f = cell("fails-when"); gsub(/^[ \t]+|[ \t]+$/, "", f)
      if (tier_of(t) !~ /^T[0-4]$/) print c ": its test type reads \"" t "\", none of static, unit, hermetic, live and human: write the one its test is"
      if (f == "" || f == "—" || f == "-") print c ": its Fails when cell is empty: write the defect its test goes red on" }
    END { if (!n) print "the design holds no criteria: add its ## Test design table, a row per criterion, to the spec the plan'"'"'s spec: line names or to the plan" }')" ;; esac
  if [ -z "$only" ]; then
    v="$(units_runs_budget "$plan")" || out="$out"$'\n'"$v"
    [ "$(plan_regression "$plan")" != yes ] || [ -n "$(_units_table "$plan" | _units_whole_runs | /usr/bin/grep 'regression$')" ] \
      || out="$out"$'\n'"the plan reads regression: yes and runs the whole suite only at a point in the build: add a test row at step 5 or earlier, not marked · point, for the run after the last build row"
    [ "$(plan_frontmatter_get "$plan" walk)" != required ] || plan_walk_rows "$plan" >/dev/null \
      || out="$out"$'\n'"the plan reads walk: required and holds no task of the kind walk: add the walk as a task whose kind is walk, its record its artifact, or set walk: exempt at Step 0"
    v="$(plan_frontmatter_get "$plan" fix-cap)"
    fix_cap_render "$v" "$(plan_frontmatter_get "$plan" rigor)" 0 >/dev/null \
      || out="$out"$'\n'"fix-cap: reads \"$v\" under rigor: $(plan_frontmatter_get "$plan" rigor), which gives no cap: write a whole number or a percent of the rows (fix-cap: 10%)"
  fi
  [ -z "$only" ] || { out="${out#$'\n'}"; [ -z "$out" ] || { printf '%s\n' "$out"; return 1; }; return 0; }
  v="$(_units_table "$plan")"; v="${v#*$'\n'}"
  while IFS=$'\t' read -r k k r p; do
    [ -n "$r" ] || continue
    task="$(printf '%s\n' "$v" | awk -F'\t' -v r="$r" '$1 == r { print $4; exit }')"
    [ -z "$(plan_read_mark "$task" "$k")" ] || continue
    case "$k" in
      waits-run) out="$out"$'\n'"$r waits on the whole run $p, and its task cell says no why: add ' · waits-run: <reason>' to it, or wait on what it reads" ;;
      *) out="$out"$'\n'"$r waits on $p and both write one file, and its task cell says not what it needs from it: add ' · waits-row: <what it needs>' to it, or drop the wait" ;;
    esac
  done <<UNITS_WAITS
$(units_plan_chain "$plan" 1 "$v" "$( (_UNITS_MEMO_PLAN=""; _units_live() { :; }; _units_held_cmd() { return 1; }; units_edges "$plan") 2>/dev/null)" 2>/dev/null | /usr/bin/grep '^wait	')
UNITS_WAITS
  while IFS=$'\037' read -r id kind task files art; do
    case "$files" in ''|'—'|'-') ;; *)
      n="$(printf '%s' "$files" | tr ',' '\n' | awk '{ gsub(/`/, ""); gsub(/^[ \t]+|[ \t]+$/, "") } NF && !s[$0]++' | wc -l)"
      v="$(brief_contract "Files: $files" | sed -n 's/^files=//p' | tr ',' '\n' | /usr/bin/grep -c .)"
      [ "$v" -ge "$n" ] || out="$out"$'\n'"$id: its Files cell \"$files\" holds an entry that is no path: write each entry as a path a start carries" ;;
    esac
    case "$kind" in verify|walk|test|review) ;; *) continue ;; esac
    first="$(printf '%s' "$files" | tr ',' '\n' | awk '{ gsub(/`/, ""); gsub(/^[ \t]+|[ \t]+$/, "") }
      index($0, "record/") && /\.md$/ && !/\.progress\.md$/ && !/(^|\/)assumptions\.md$/ && !s[$0]++')"
    n="$(printf '%s' "$first" | /usr/bin/grep -c .)"; first="${first%%$'\n'*}"
    if [ "$kind" != review ]; then
      [ "$n" -gt 0 ] || out="$out"$'\n'"$id: a $kind row's Files name no record: add its record under record/, named $id.md"
      continue
    fi
    qs="$(units_questions "$(printf '%s\t\t%s\t%s' "$id" "$kind" "$task")")"
    units_reader "$plan" "$qs" || out="$out"$'\n'"$id: $UNITS_READER_SAID: make its questions one role's"
    owed="$(units_review_owed "$plan" "$qs")"; set -- $owed
    [ "$n" -ge "$#" ] || out="$out"$'\n'"$id: its Files name $n record(s), and a review row names one per question it owes ($owed): name a record for each"
    [ "$n" = 0 ] || [ "$art" = "$first" ] || out="$out"$'\n'"$id: its artifact cell reads \"$art\", and a review row's artifact is its first record: write $first"
    case "$task" in *" · questions: "*" · "*) out="$out"$'\n'"$id: its · questions: mark is not last in its task cell: move it to the end" ;; esac
  done <<UNITS_RUNNABLE
$(plan_read_rows "$plan" Tasks id 2>/dev/null | awk -F'\t' '{ for (i = 1; i <= NF; i++) { k = $i; sub(/=.*/, "", k); c[k] = substr($i, length(k) + 2) }
  print c["id"] "\037" c["kind"] "\037" c["task"] "\037" c["files"] "\037" c["artifact"]; delete c }')
UNITS_RUNNABLE
  out="${out#$'\n'}"
  [ -n "$out" ] || return 0
  printf '%s\n' "$out"; return 1
}

# units_runnable_of <plan> <text> -> units_runnable of the plan text in file <text>, read in <plan>'s place, its
# relative spec: line naming the spec <plan>'s names: the check of a plan's text not on disk as the plan.
units_runnable_of() {
  local d spec rc
  d="$(mktemp -d "${TMPDIR:-/tmp}/bionic-runnable.XXXXXX")" \
    || { printf 'no scratch folder holds a copy of the plan, so whether it can run is not known\n'; return 2; }
  spec="$(plan_read_spec "${1:-}")" && case "$spec" in /*) ;; *) spec="$PWD/$spec" ;; esac
  awk -v spec="$spec" 'NR == 1 && $0 == "---" { fm = 1; print; next } fm && $0 == "---" { fm = 0 }
    fm && spec != "" && /^spec:/ { print "spec: " spec; next } { print }' "${2:-}" > "$d/plan.md"
  units_runnable "$d/plan.md"; rc=$?
  rm -rf "$d"; return "$rc"
}

# units_judged <rows> <faults known before> -> each units_runnable line on stdin opened `refuse<TAB>` when its first
# word, a colon dropped, is one of <rows> (comma-joined) or it is not among <faults known before>, else `note<TAB>`.
# An approved plan was judged at its approval, so a later act answers for what it changed and only notes the rest.
units_judged() {
  { printf '%s\n' "${2:-}"; printf '\034\n'; cat; } | awk -v rows=",${1:-}," '
    $0 == "\034" { part = 1; next }
    !part { known[$0] = 1; next }
    NF { w = $1; sub(/:$/, "", w); print ((index(rows, "," w ",") || !($0 in known)) ? "refuse" : "note") "\t" $0 }'
}

# units_plan_chain <plan> <writer ceiling> <rows> <edges> -> units_width's lines over the pending and active <rows>, then
# `wait TAB <waits-run|waits-row> TAB <row> TAB <on>` per wait that owes a reason: a build row's on a whole run no file
# explains, and one its author wrote on a row it shares a file with, the row's own id in its reads; rc 1, units_width's
# words, when no chain is read.
units_plan_chain() {
  local out
  out="$( { printf '%s\n' "$3" | awk -F'\t' '$1 != "" && ($10 == "pending" || $10 == "active") {
        m = 0; if (match($7, /^[0-9]+/)) m = substr($7, 1, RLENGTH) + 0; print "N\t" $1 "\t" m }'
      printf '%s\n' "$4" | awk -F'\t' 'NF >= 2 && $1 != "" && !(($1, $2) in seen) { seen[$1, $2] = 1; print "E\t" $1 "\t" $2 }'
    } | units_width "$2" "$1" 2>&1 )" || { printf '%s\n' "$out"; return 1; }
  printf '%s\n' "$out"
  { printf '%s\n' "$4"; printf '\034\n'; printf '%s\n' "$3"; printf '\034\n'; printf '%s\n' "$out"; } | awk -F'\t' '
    $0 == "\034" { part++; next }
    part == 0 { if (NF >= 3) rd[$1, $2] = "," $3 ","; next }
    part == 1 { kind[$1] = $3; next }
    $1 == "edge" && $4 == "after-point" && kind[$3] == "build" { print "wait\twaits-run\t" $3 "\t" $2 }
    $1 == "edge" && $4 == "shared-file" && index(rd[$2, $3], "," $2 ",") { print "wait\twaits-row\t" $3 "\t" $2 }'
}

units_review_owed() {
  if [ -n "$2" ]; then printf '%s' "${2//,/ }"; return 0; fi
  bionic_need proof.sh facts_owed || return 1
  facts_owed "$(plan_frontmatter_get "$1" rigor)" "$(plan_frontmatter_get "$1" scale)" 2>/dev/null \
    | awk -F'\t' '$1 == "review" && !seen[$2]++ { printf "%s%s", (n++ ? " " : ""), $2 }'
}

# units_validate <plan> [<origin>] -> one line per broken invariant, each naming its row (or `## Tasks`) and the rule;
# exit 1 if any, else 0. Every fault is reported, not only the first. <origin>: the plan a copy was made from, whose
# landing record orders "after the release". No git is asked: the library is a function of the file.
units_validate() {
  local plan="${1:-}" origin="${2:-}" out rc ctl missing cols over rows violations cycles _c _o found=0 v15="" \
    live="" lrc=0 st15="" rows15="" waits=""

  out="$(_units_table "$plan")"; rc=$?
  if [ "$rc" -ne 0 ]; then
    printf '## Tasks: no table found in %s\n' "${plan:-<no plan>}"
    return 1
  fi

  ctl="${out%%$'\n'*}"
  missing="${ctl%%$'\t'*}"
  case "$missing" in '#'*) missing="${missing#\#}"; missing="${missing#"${missing%%[! ]*}"}" ;; esac
  cols=""; over=""
  case "$ctl" in
    *$'\t'*)
      cols="${ctl#*$'\t'}"
      case "$cols" in *$'\t'*) over="${cols#*$'\t'}"; over="${over%%$'\t'*}" ;; esac
      cols="${cols%%$'\t'*}" ;;
  esac
  # At 15 a row's state and agent are the log's, so neither column is missing and no status is judged.
  if [ "$(plan_read_header "$plan" canonical_sdlc_version 2>/dev/null)" = canonical_sdlc_version=15 ]; then
    v15=1; missing=" $missing "; missing="${missing/ agent / }"; missing="${missing/ status / }"; missing="${missing# }"; missing="${missing% }"
  fi
  if [ -n "$missing" ]; then
    for _c in $missing; do
      printf '## Tasks: missing column %s\n' "$_c"
      found=1
    done
  fi

  # A raw pipe first: it is the cause of whatever else its row would be accused of. `\|` is the only GFM cell escape.
  for _o in $over; do
    printf '%s: %s cells for %s columns — a raw | inside a cell? escape it as %s\n' \
      "${_o%%=*}" "${_o##*=}" "$cols" '\|'
    found=1
  done

  rows=""
  case "$out" in *$'\n'*) rows="${out#*$'\n'}" ;; esac
  # At 15 the order rule reads row states from the origin's log; a failed fold leaves the order unjudged.
  if [ -n "$v15" ] && [ -n "$rows" ]; then
    live="$(_units_live "${origin:-$plan}")" || lrc=1
    st15="$(printf '%s\n' "$live" | awk -F'\t' '$2 != "" { printf "%s=%s ", $1, $2 }')"
    rows15="$(_units_overlay "$live" "$rows")"
    if printf '%s\n' "$rows15" | awk -F'\t' "$_PLAN_READ_RELEASE_AWK"'release_row($3, $2, $10, "landed") { f = 1 } END { exit !f }'; then
      waits="$(_units_waits "$plan")" || waits=""
    fi
  fi
  if [ -n "$v15" ] && [ -z "${PROOF_QUESTIONS:-}" ]; then
    case "$rows" in *" · questions:"*) bionic_need proof.sh proof_question_ok ;; esac
  fi
  if [ -n "$rows" ]; then
    violations="$({ printf '%s\n' "$rows"; [ -z "$waits" ] || printf '\034\n%s\n' "$waits"; } | awk -F'\t' -v over="$over" -v v15="$v15" -v kindw="$(units_kinds)" \
      -v st15="$st15" -v lrc="$lrc" -v pubs="$(_units_publish_order "${origin:-$plan}" "${rows15:-$rows}")" -v extre="$(_units_ext_re)" -v pq="${PROOF_QUESTIONS:-}" "$_PLAN_READ_RELEASE_AWK$(_units_questions_awk)$(_units_files_awk)$(_units_cell_awk)$(_units_post_awk)"'
      BEGIN {
        # A shifted row is neither accused nor used to accuse; its id, slot 1, stays a dep target.
        m0 = split(over, o0, " ")
        for (i0 = 1; i0 <= m0; i0++) { sub(/=.*$/, "", o0[i0]); if (o0[i0] != "") skip[o0[i0]] = 1 }
        split(kindw, kk, " ")
        for (i in kk) kinds[kk[i]] = 1
        m0 = split(st15, o0, " ")
        for (i0 = 1; i0 <= m0; i0++) { e0 = index(o0[i0], "="); if (e0 > 1) ost[substr(o0[i0], 1, e0 - 1)] = substr(o0[i0], e0 + 1) }
      }
      $0 == "\034" { wpart = 1; next }
      wpart { post_wait(); next }
      $1 == "" { next }
      { n++; id[n] = $1; stp[n] = $2; knd[n] = $3; tsk[n] = $4; dep[n] = $6; fil[n] = $9
        bsc[n] = $12; count[$1]++ }
      END {
        for (i = 1; i <= n; i++) {
          if (id[i] in skip) continue
          if (id[i] !~ /^T[0-9]+$/)
            printf "%s: id does not match ^T[0-9]+$\n", id[i]
          seen[id[i]]++
          if (seen[id[i]] > 1 && !dup[id[i]]) { dup[id[i]] = 1; printf "%s: duplicate id\n", id[i] }

          if (stp[i] !~ /^[0-9]+$/ || stp[i] + 0 < 3 || stp[i] + 0 > 9)
            printf "%s: step %s is outside 3-9\n", id[i], (stp[i] == "" ? "(empty)" : stp[i])

          if (!(knd[i] in kinds))
            printf "%s: kind %s is not one of %s\n", \
              id[i], (knd[i] == "" ? "(empty)" : knd[i]), kindw
          if (knd[i] == "correction" && stp[i] != "8")
            printf "%s: a correction row comes after the merge: put %s at step 8\n", id[i], id[i]

          # At 15 a review row alone declares questions: each one isq admits, once, comma-separated with no space.
          q = tsk[i]; e = index(q, " · questions:")
          if (v15 && e) {
            q = substr(q, e + length(" · questions:")); sub(/^ /, "", q); e = index(q, " · "); if (e) q = substr(q, 1, e - 1)
            if (knd[i] != "review") printf "%s: task declares questions: %s; only a review row is dealt questions\n", id[i], q
            else {
              nqa = split(q, qa, ","); qbad = (q !~ /^[a-z]+(,[a-z]+)*$/); split("", qone)
              for (k = 1; k <= nqa; k++) { if (!isq(qa[k]) || (qa[k] in qone)) qbad = 1; qone[qa[k]] = 1 }
              if (qbad) printf "%s: task declares questions: %s, which is no list of questions: each one of %s, once, comma-separated with no space\n", \
                id[i], (q == "" ? "(empty)" : q), pq
            }
          }

          if (marked(tsk[i])) {
            if (knd[i] != "test") printf "%s: task marks a whole-run point; only a test row is a point\n", id[i]
            else if (stp[i] ~ /^[0-9]+$/ && stp[i] + 0 > 5) printf "%s: task marks a whole-run point at step %s; a point stands among the build, at step 5 or earlier\n", id[i], stp[i]
          }

          # A base cell holding anything is a commit of 7 to 40 hex, the landing gate diffs from it; a dash or a blank
          # declares nothing. Lengths, not an interval: {7,40} is not portable across awks.
          if (bsc[i] ~ /[A-Za-z0-9]/ \
              && (bsc[i] !~ /^[0-9a-fA-F]+$/ || length(bsc[i]) < 7 || length(bsc[i]) > 40))
            printf "%s: base %s is not a commit id\n", id[i], bsc[i]

          d = dep[i]
          if (d ~ /[A-Za-z0-9]/) {
            m = split(d, a, ",")
            for (j = 1; j <= m; j++) {
              gsub(/^[ \t]+|[ \t]+$/, "", a[j])
              if (a[j] == "" || a[j] !~ /[A-Za-z0-9]/) continue
              if (a[j] ~ extre) continue
              # At 15 a task names the approval it waits on among its deps.
              if (v15 && a[j] ~ /^approval:[A-Za-z0-9][A-Za-z0-9._-]*$/) continue
              if (a[j] ~ /[ \t]/) { printf "%s: dep %s names no row in the table\n", id[i], a[j]; continue }
              if (!(a[j] in count)) printf "%s: dep %s names no row in the table\n", id[i], a[j]
            }
          }


          # Files globs with * and ? only, so a bracket would match itself: refused.
          m = split(fil[i], a, ",")
          for (j = 1; j <= m; j++) {
            gsub(/^[ \t]+|[ \t]+$/, "", a[j]); sub(/^\.\//, "", a[j])
            if (a[j] == "" || a[j] !~ /[\/.*?]/ || a[j] ~ /[ \t]/) continue
            sub(/!$/, "", a[j])
            if (index(a[j], "[") || index(a[j], "]")) printf "%s: Files entry %s has a bracket; Files globs with * and ? only, so it would match the bracket as itself\n", id[i], a[j]
          }
        }
        # The order is build, regression, review, release, by step and then table order, judged at 15 with the run
        # read: a pair out of order is refused when neither row is dropped and one is open.
        if (v15) for (i = 1; i <= n; i++) sta[i] = (id[i] in ost) ? ost[id[i]] : "pending"
        if (v15 && lrc == 0) {
          for (i = 1; i <= n; i++) {
            if ((id[i] in skip) || stp[i] !~ /^[0-9]+$/ || sta[i] == "dropped") continue
            if (knd[i] == "test") ord[i] = 1
            else if (knd[i] == "review") ord[i] = 2
            else if (release_row(knd[i], stp[i])) ord[i] = 3
          }
          for (i = 1; i <= n; i++) {
            if (!(i in ord) || ord[i] == 2) continue
            for (j = 1; j <= n; j++) {
              if (!(j in ord) || ord[j] == 1 || (ord[i] == 3 && ord[j] != 2)) continue
              if (!(sta[i] == "pending" || sta[i] == "active" || sta[j] == "pending" || sta[j] == "active")) continue
              ahead = (stp[i] + 0 < stp[j] + 0 || (stp[i] + 0 == stp[j] + 0 && i < j))
              if (ord[i] == 1 && !ahead) {
                printf "%s: the regression row comes after the %s row %s; the order is build, regression, review, release: put %s at step 5, ahead of %s\n", id[i], (ord[j] == 2 ? "review" : "release"), id[j], id[i], id[j]
                break
              }
              if (ord[i] == 3 && ahead) {
                # Past a landed release, a review row reading only later work is that piece read.
                if (sta[i] == "landed" && post_reader(j, i)) continue
                printf "%s: the release row comes ahead of the review row %s; the order is build, regression, review, release: put %s at step 7, after %s\n", id[i], id[j], id[i], id[j]
                break
              }
            }
          }
        }
      }')"
    if [ -n "$violations" ]; then
      printf '%s\n' "$violations"
      found=1
    fi

    # A cycle of waits is a deadlock nothing else reports. The edges are `units_edges`'; only pending rows can be
    # stuck. One line per cycle, against its first row in table order.
    cycles="$({ printf '%s\n' "$rows"; printf '\034edges\n'; _units_sched edges "$plan" "" 2>/dev/null; } \
      | awk -F'\t' '
      $0 == SUBSEP "edges" { part = 1; next }
      !part { if ($1 != "") { n++; id[n] = $1; at[$1] = n; if ($10 == "pending") pend[n] = 1 }; next }
      {
        f = at[$1]; t = at[$2]
        if (!f || !t || !pend[f] || !pend[t] || ((f, t) in e)) next
        e[f, t] = 1; nout[f]++; out[f, nout[f]] = t; nin[t]++; inn[t, nin[t]] = f
      }
      END {
        for (i = 1; i <= n; i++) if (pend[i]) { live[i] = 1; din[i] = nin[i]; dout[i] = nout[i] }
        do {
          gone = 0
          for (i = 1; i <= n; i++) {
            if (!live[i] || (din[i] && dout[i])) continue
            live[i] = 0; gone = 1
            for (k = 1; k <= nout[i]; k++) din[out[i, k]]--
            for (k = 1; k <= nin[i]; k++) dout[inn[i, k]]--
          }
        } while (gone)
        for (i = 1; i <= n; i++) {
          if (!live[i] || grp[i]) continue
          split("", fw); split("", bw); fw[i] = 1; bw[i] = 1
          do { more = 0
            for (a = 1; a <= n; a++) {
              if (!live[a]) continue
              if (fw[a]) for (k = 1; k <= nout[a]; k++) if (live[out[a, k]] && !fw[out[a, k]]) { fw[out[a, k]] = 1; more = 1 }
              if (bw[a]) for (k = 1; k <= nin[a]; k++) if (live[inn[a, k]] && !bw[inn[a, k]]) { bw[inn[a, k]] = 1; more = 1 }
            }
          } while (more)
          s = ""; c = 0
          for (a = 1; a <= n; a++) if (fw[a] && bw[a]) { grp[a] = 1; s = s (c++ ? ", " : "") id[a] }
          # A row waiting on itself is a cycle of one.
          if (c > 1 || ((i, i) in e)) printf "%s: read cycle through %s; each waits on the next, so none can ever be ready\n", id[i], s
        }
      }')"
    if [ -n "$cycles" ]; then
      printf '%s\n' "$cycles"
      found=1
    fi
  fi

  [ "$found" -eq 0 ]
}

# units_findings <plan> <rosters> -> one line per ledger finding of a `T<digit>…` row, table order; exit 1 if any:
#   evidence <id>        landed and the reader does not answer it landed, or active with no roster and no launch held
#   launch <id> <agent>  active under a name no `roster-state/` row of <rosters> (`units_run_rosters`) carries
# Line 1 of <rosters> is read whole; a later roster counts only rows whose `plan=` is <plan>.
units_findings() { units_memoised "${1:-}" _units_ledger findings "${1:-}" "${2:-}"; }

# units_run_rosters <state dir> <plan> [<own roster>] -> line 1 <own roster> as given; then each regular, unlinked
# `roster-*.state` under <state dir> other than it holding `|plan=<plan>` (a substring preselect; the reader is exact).
units_run_rosters() {
  local d="${1:-}" plan="${2:-}" own="${3:-}" rf
  printf '%s\n' "$own"
  [ -n "$d" ] && [ -d "$d" ] && [ -n "$plan" ] || return 0
  grep -lF -e "|plan=$plan" -- "$d"/roster-*.state 2>/dev/null | while IFS= read -r rf; do
    [ "$rf" != "$own" ] && [ -f "$rf" ] && [ ! -L "$rf" ] || continue
    printf '%s\n' "$rf"
  done
  return 0
}

# _units_ledger <findings> <plan> <rosters> -> `units_findings`' program. Landed rows, and launched ones with no roster,
# are asked of the reader in one pass (`_units_statuses`); a reader that cannot answer makes each a finding.
_units_ledger() {
  local mode="${1:-}" plan="${2:-}" rosters="${3:-}" rows useroster=0 own="" run="" rf first=1 out line found=0 sts=""
  rows="$(units_rows "$plan")" || return 0
  [ -n "$rows" ] || return 0
  while IFS= read -r rf; do
    if [ "$first" -eq 1 ]; then
      first=0
      if [ -n "$rf" ] && [ -f "$rf" ] && [ ! -L "$rf" ]; then own="$rf"; fi
      continue
    fi
    [ -n "$rf" ] && [ "$rf" != "$own" ] && [ -f "$rf" ] && [ ! -L "$rf" ] || continue
    run="${run}${rf}"$'\n'
  done <<UNITS_ROSTERS
$rosters
UNITS_ROSTERS
  if [ -n "$own" ] || [ -n "$run" ]; then useroster=1; fi
  out="$({
    printf '\034rows\n'; printf '%s\n' "$rows"
    if [ -n "$own" ]; then printf '\034roster\n'; cat "$own" 2>/dev/null; printf '\n'; fi
    if [ -n "$run" ]; then
      printf '\034run\n'
      while IFS= read -r rf; do [ -n "$rf" ] && { cat "$rf" 2>/dev/null; printf '\n'; }; done <<UNITS_RUN
$run
UNITS_RUN
    fi
  } | UNITS_LEDGER_PLAN="$plan" awk -F'\t' -v mode="$mode" -v useroster="$useroster" '
    BEGIN { lplan = ENVIRON["UNITS_LEDGER_PLAN"] }
    $0 == SUBSEP "rows"   { part = 1; next }
    $0 == SUBSEP "roster" { part = 3; next }
    $0 == SUBSEP "run"    { part = 4; next }
    part == 1 {
      if ($1 == "") next
      n++; id[n] = $1; ag[n] = $5; st[n] = $10
      next
    }
    part == 3 || part == 4 {
      # A launch row by its schema prefix, never a landing-swept/ marker; the first name= and plan= fields.
      if (index($0, "roster-state/") != 1) next
      m = split($0, f, "|"); gotn = 0; gotp = 0; nm = ""; pl = ""
      for (j = 2; j <= m; j++) {
        if (!gotn && index(f[j], "name=") == 1) { nm = substr(f[j], 6); gotn = 1 }
        else if (!gotp && index(f[j], "plan=") == 1) { pl = substr(f[j], 6); gotp = 1 }
      }
      if (part == 4 && (!gotp || pl != lplan)) next
      if (gotn) names[nm] = 1
      next
    }
    END {
      for (i = 1; i <= n; i++) {
        if (id[i] !~ /^T[0-9]/) continue
        if (st[i] == "landed") { printf "ask landed %s\n", id[i]; continue }
        if (st[i] != "active") continue
        if (useroster == 1) {
          if (!(ag[i] in names)) printf "launch %s %s\n", id[i], ag[i]
        } else printf "ask dispatched %s\n", id[i]
      }
    }')"
  case "$out" in
    'ask '*|*$'\n''ask '*)
      if bionic_need reader.sh reader_q_statuses; then sts="$(_units_statuses "$(_units_origin "$plan")" 2>/dev/null)" || sts=""; fi
      out="$({ printf '%s\n' "$sts"; printf '\034\n'; printf '%s\n' "$out"; } | awk '
        $0 == "\034" { part = 1; next }
        !part && index($0, "row=") == 1 { r = substr($0, 5); first = 1; next }
        !part { if (first) st[r] = substr($0, 7); else if ($0 ~ /^name=./) named[r] = 1; first = 0; next }
        $1 == "ask" && $2 == "landed" { if (st[$3] != "landed") print "evidence " $3; next }
        $1 == "ask" { if (st[$3] != "dispatched" || !($3 in named)) print "evidence " $3; next }
        { print }')" ;;
  esac
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    printf '%s\n' "$line"; found=1
  done <<UNITS_FOUND
$out
UNITS_FOUND
  return "$found"
}

# _units_statuses <plan> -> lib/reader.sh `reader_q_statuses` over the held facts, kept under the key of those naming
# a row.
_units_statuses() {
  local out rc
  # Cleared first, so no earlier ask's hold is written over.
  _UNITS_HOLD_FILE=""; _UNITS_HOLD_KEY=""
  if [ -n "${_UNITS_FACTS_PLAN:-}" ] && _units_rowkey && _units_hold statuses "$1" "$_UNITS_ROWKEY $(cksum "$_UNITS_DIR/reader.sh" "$_UNITS_DIR/line.sh" 2>/dev/null)" \
     && _units_held; then
    printf '%s' "$_UNITS_HELD_OUT"; return "$_UNITS_HELD_RC"
  fi
  out="$(if [ -n "${_UNITS_FACTS_PLAN:-}" ]; then reader_facts() { _units_facts_cat; }; fi
    reader_q_statuses "$1"; printf 'x%s' "$?")"; rc="${out##*x}"; out="${out%x*}"
  [ "$rc" -ne 0 ] || _units_keep "$rc" "$out"
  printf '%s' "$out"; return "$rc"
}

_units_rowkey() {
  local k="" l
  _UNITS_ROWKEY=""
  if [ -z "${_UNITS_FACTS_FILE:-}" ] || [ -z "${_UNITS_FACTS_KEY:-}" ]; then
    _UNITS_ROWKEY="$(printf '%s\n' "${_UNITS_FACTS:-}" | grep -F '|row=' | cksum)"; return 0
  fi
  case "$_UNITS_FACTS_FILE" in */out-*) [ -f "$_UNITS_FACTS_FILE.key" ] && IFS= read -r -d '' k < "$_UNITS_FACTS_FILE.key" ;; esac
  _UNITS_ROWKEY="$_UNITS_FACTS_KEY"
  while IFS= read -r l; do case "$l" in *'|row='*) _UNITS_ROWKEY="$_UNITS_ROWKEY $l" ;; esac; done <<UNITS_ROWKEY
$k
UNITS_ROWKEY
}

_units_files_tokens() {
  printf '%s\n' "${1:-}" | tr ',' '\n' \
    | awk '{ gsub(/^[ \t]+|[ \t]+$/, ""); sub(/^\.\//, ""); sub(/!$/, ""); if ($0 ~ /[A-Za-z0-9]/) print }'
}

# units_chain <writer ceiling> -> from stdin's `N<TAB><id><TAB><minutes>` and `E<TAB><from><TAB><to>` lines:
# `chain<TAB><id>,…<TAB><minutes>`, the heaviest path, a tie to the ids first in input, and `width<TAB><n>`, the most
# running at once at earliest starts under the ceiling. A cycle or a bad line: one stderr line, rc 2.
units_chain() { _units_width_run units_chain "${1-}" 0 ""; }

# units_width <writer ceiling> [<plan>] -> `units_chain`'s lines, `total` (every row's minutes), `mean` (them over
# makespan) and `narrow <start> <end> <running> <ids>` per stretch where at most half the ceiling runs while a row
# waits. With <plan>, `edge <from> <to> <class>`, the first that holds: into-point, path (a deps path), shared-file
# (outside REGISTRY_FILES and the record), artifact, after-point, else unexplained, a read to name and never a wait to
# remove; `implied <id>` per row waiting by its kind's default alone.
units_width() {
  local facts=""
  if [ -n "${2:-}" ]; then facts="$(_units_width_facts "$2")" || return 1; fi
  { [ -z "$facts" ] || printf '%s\n' "$facts"; cat; } | _units_width_run units_width "${1-}" 1 "${2:+1}"
}

# _units_width_facts <plan> -> lines `P id` (a point), `F id path`, `K id kind-reads`, `R from to reads` and
# `A from to` (the waiting row's task or section names the other's artifact).
_units_width_facts() {
  local rows waits
  rows="$(plan_read_rows "$1" Tasks)" && waits="$(plan_read_waits "$1")" || return 1
  { printf '%s\n\034\n%s\n\034\n' "$rows" "$waits"; cat "$1"; } \
    | awk -F'\t' -v reg=" $REGISTRY_FILES tests/timing.tsv " "$_PLAN_READ_FENCE$_PLAN_READ_SECTION$(_units_files_awk)$(_units_cell_awk)"'
    $0 == "\034" { part++; next }
    !part {
      split("", c)
      for (k = 1; k <= NF; k++) { e = index($k, "="); c[substr($k, 1, e - 1)] = substr($k, e + 1) }
      i = c["id"]; ids[++n] = i; txt[i] = c["task"]
      if (c["kind"] == "test" && marked(c["task"])) print "P\t" i
      m = split(c["files"], a, ",")
      for (k = 1; k <= m; k++) {
        e = a[k]; gsub(/`/, "", e); gsub(/^[ \t]+|[ \t]+$/, "", e); sub(/^\.\//, "", e); sub(/!$/, "", e)
        if (e ~ /[\/.*?]/ && e !~ /[ \t]/ && !in_docs(e) && !index(reg, " " e " ")) print "F\t" i "\t" e
      }
      e = c["artifact"]; gsub(/`/, "", e); gsub(/^[ \t]+|[ \t]+$/, "", e); sub(/^\.\//, "", e); sub(/^\.bionic\/docs\//, "", e)
      if (e ~ /\//) art[i] = e
      next
    }
    part == 1 { if ($2 == "kind") print "K\t" $1 "\t" $5; else if ($2 == "row") print "R\t" $3 "\t" $1 "\t" $4; next }
    { sub(/\r$/, "") }
    !fenced($0) && /^#+[ \t]/ { sec = heading($0); next }
    sec in txt { txt[sec] = txt[sec] "\n" $0 }
    END {
      for (i = 1; i <= n; i++) if (ids[i] in art)
        for (j = 1; j <= n; j++) if (j != i && index(txt[ids[j]], art[ids[i]])) print "A\t" ids[i] "\t" ids[j]
    }'
}

# _units_width_run <name> <ceiling> <full> <classes>: the one schedule under `units_chain` and `units_width`.
_units_width_run() {
  awk -F'\t' -v who="$1" -v ceil="${2-}" -v full="$3" -v classes="$4" "$(_units_files_awk)"'
    function die(msg) { print who ": " msg > "/dev/stderr"; bad = 1; exit 2 }
    function haspath(s,   a, m, k) {
      m = split(s, a, ",")
      for (k = 1; k <= m; k++) if (a[k] !~ /[ \t:!]/ && a[k] ~ /[\/.*?]/) return 1
      return 0
    }
    function shared(q, r,   x, y) {
      for (x = 1; x <= nfl[q]; x++) for (y = 1; y <= nfl[r]; y++) if (overlap(fl[q, x], fl[r, y])) return 1
      return 0
    }
    BEGIN {
      if (ceil !~ /^[0-9]+$/ || ceil + 0 < 1) die("writer ceiling is not a whole number of at least 1: \"" ceil "\"")
    }
    { sub(/\r$/, "") }
    $0 ~ /^[ \t]*$/ { next }
    full && $1 == "P" { pt[$2] = 1; next }
    full && $1 == "F" { fl[$2, ++nfl[$2]] = $3; next }
    full && $1 == "K" { kr[$2] = "," $3 ","; next }
    full && $1 == "R" { rd[$2, $3] = $4; rto[$3] = rto[$3] "," $4; next }
    full && $1 == "A" { ar[$2, $3] = 1; next }
    $1 == "N" {
      if (NF != 3 || $2 == "") die("malformed node line: " $0)
      if ($3 !~ /^[0-9]+$/) die("minutes of " $2 " is not a whole number: \"" $3 "\"")
      if ($2 in at) die("node " $2 " is declared twice")
      n++; id[n] = $2; at[$2] = n; mins[n] = $3 + 0
      next
    }
    $1 == "E" {
      if (NF != 3) die("malformed edge line: " $0)
      ne++; ef[ne] = $2; et[ne] = $3
      next
    }
    { die("unknown line kind \"" $1 "\": " $0) }
    END {
      if (bad) exit 2
      for (k = 1; k <= ne; k++) {
        if (!(ef[k] in at)) die("edge " ef[k] " -> " et[k] " names unknown id " ef[k])
        if (!(et[k] in at)) die("edge " ef[k] " -> " et[k] " names unknown id " et[k])
        a = at[ef[k]]; b = at[et[k]]
        out[a] = out[a] " " b; indeg[b]++
      }
      for (i = 1; i <= n; i++) { rem[i] = indeg[i] + 0; if (rem[i] == 0) q[++qt] = i }
      for (qh = 1; qh <= qt; qh++) {
        m = split(out[q[qh]], s, " ")
        for (j = 1; j <= m; j++) if (--rem[s[j]] == 0) q[++qt] = s[j]
      }
      if (qt < n) {
        for (i = 1; i <= n; i++) if (rem[i] > 0) members = members (members == "" ? "" : " ") id[i]
        die("cycle among: " members)
      }
      for (qh = n; qh >= 1; qh--) {
        i = q[qh]; best = 0; nx[i] = 0
        m = split(out[i], s, " ")
        for (j = 1; j <= m; j++) {
          c = s[j]
          if (nx[i] == 0 || f[c] > best || (f[c] == best && c < nx[i])) { best = f[c]; nx[i] = c }
        }
        f[i] = mins[i] + best
      }
      start = 0
      for (i = 1; i <= n; i++) if (indeg[i] + 0 == 0 && (start == 0 || f[i] > f[start])) start = i
      path = ""
      for (i = start; i != 0; i = nx[i]) path = path (path == "" ? "" : ",") id[i]
      # Width: an earliest-start schedule under the ceiling. Waiting is the count of a node'"'"'s
      # unfinished predecessor edges; time moves to the next end once nothing more can start.
      for (i = 1; i <= n; i++) wait[i] = indeg[i] + 0
      t = 0; done = 0; run = 0; peak = 0
      while (done < n) {
        do {
          moved = 0
          for (i = 1; i <= n; i++) if (running[i] && fin[i] <= t) {
            running[i] = 0; run--; done++; moved = 1
            m = split(out[i], s, " ")
            for (j = 1; j <= m; j++) wait[s[j]]--
          }
          for (i = 1; i <= n && run < ceil; i++) if (!began[i] && wait[i] == 0) {
            began[i] = 1; running[i] = 1; run++; fin[i] = t + mins[i]; moved = 1; nb++
          }
        } while (moved)
        if (run > peak) peak = run
        nextt = -1
        for (i = 1; i <= n; i++) if (running[i] && (nextt < 0 || fin[i] < nextt)) nextt = fin[i]
        if (nextt < 0) break
        if (full && nb < n && run * 2 <= ceil) {
          h = ""; for (i = 1; i <= n; i++) if (running[i]) h = h (h == "" ? "" : ",") id[i]
          if (nn && nend[nn] == t && nh[nn] == h) nend[nn] = nextt
          else { nn++; nbeg[nn] = t; nend[nn] = nextt; nrun[nn] = run; nh[nn] = h }
        }
        t = nextt
      }
      printf "chain\t%s\t%d\nwidth\t%d\n", path, f[start], peak
      if (!full) exit
      for (i = 1; i <= n; i++) area += mins[i]
      printf "total\t%d\nmean\t%.1f\n", area, (t > 0) ? area / t : 0
      for (k = 1; k <= nn; k++) printf "narrow\t%d\t%d\t%d\t%s\n", nbeg[k], nend[k], nrun[k], nh[k]
      if (!classes) exit
      for (k = 1; k <= ne; k++) {
        x = ef[k]; y = et[k]
        if ((x, y) in said) continue
        said[x, y] = 1
        cl = pt[y] ? "into-point" : haspath(rd[x, y]) ? "path" : shared(x, y) ? "shared-file" \
          : ((x, y) in ar) ? "artifact" : pt[x] ? "after-point" : "unexplained"
        printf "edge\t%s\t%s\t%s\n", x, y, cl
      }
      for (i = 1; i <= n; i++) {
        m = split(rto[id[i]], s, ","); own = 0
        for (j = 1; j <= m; j++) if (s[j] != "" && !index(kr[id[i]], "," s[j] ",")) own = 1
        if (m && !own) printf "implied\t%s\n", id[i]
      }
    }'
}

# REGISTRY_FILES: the files every test row touches, space-separated from the repo root. `task-add --born own` leaves
# one outside the files the other rows name, as it does any test file.
REGISTRY_FILES="tests/CENSUS.md"

# units_follows <plan> <row> -> the row id the row's section names in its `follows:` line, the earlier fix it answers;
# 1 no such line, 3 a line naming no row id.
units_follows() {
  local v
  v="$(plan_read_section "${1:-}" "${2:-}" follows 2>/dev/null)" || return 1
  v="${v//\`/}"
  case "$v" in ''|*[!A-Za-z0-9._-]*) return 3 ;; esac
  printf '%s\n' "$v"
}

# units_returns <plan> <row> -> the earlier fixes the row follows, nearest first, one a line: each is named by the
# `follows:` line of the section before it and has a born event in the run's log. Nothing when the row follows none.
# 2 the log unread; 3 the row's own line names no row id; 4 it names a row no born event shows (printed); 5 it names
# the row itself or closes a loop (printed). A line further back that fails these ends the chain, since that fix was
# judged when it was born.
units_returns() {
  local plan="${1:-}" cur="${2:-}" born nxt rc seen=" ${2:-} " first=1
  born="$(_units_born_facts "$plan")" || return 2
  while :; do
    nxt="$(units_follows "$plan" "$cur")"; rc=$?
    if [ "$rc" != 0 ]; then
      [ "$rc" = 3 ] && [ "$first" = 1 ] && return 3
      return 0
    fi
    case "$seen" in *" $nxt "*) [ "$first" = 1 ] || return 0; printf '%s\n' "$nxt"; return 5 ;; esac
    if ! printf '%s\n' "$born" | awk -F'\t' -v r="$nxt" '$1 == r { f = 1 } END { exit !f }'; then
      [ "$first" = 1 ] || return 0
      printf '%s\n' "$nxt"; return 4
    fi
    seen="$seen$nxt "; first=""
    printf '%s\n' "$nxt"
    cur="$nxt"
  done
}

_units_born_scan() {
  local out
  out="$(_units_born_rows "${1:-}" 9)" || return 1
  [ -z "$out" ] || printf '%s\n' "$out" | awk -F'\t' "$_UNITS_REVIEW_AWK"'
    $2 == "own" { r = "own" } $2 ~ /^regression / { r = "regression" } r != "" { printf "%s\t%s\t%s\t%s\n", $1, r, $5, ($3 != "" ? "of=" $3 : "") ($4 != "" ? " promoted" : "") }'
}

# _units_born_rows <plan> <column> -> `_units_born_facts`' lines, the row's <column> of `units_rows` fifth.
_units_born_rows() {
  local plan="${1:-}" born rows
  [ -n "$plan" ] && [ -r "$plan" ] || return 1
  born="$(_units_born_facts "$plan")" || return 1
  [ -n "$born" ] || return 0
  rows="$(units_rows "$plan" 2>/dev/null)" || rows=""
  printf '%s\n\034\n%s\n' "$rows" "$born" | awk -F'\t' -v c="${2:-9}" '
    $0 == "\034" { b = 1; next }
    !b { if ($1 != "" && !($1 in v)) v[$1] = $c; next }
    { print $0 "\t" v[$1] }'
}
_UNITS_REVIEW_AWK='{ split($2, w, " "); r = (w[1] == "review" && w[2] ~ /^S[0-9]+$/ && w[3] ~ /^o(n|ff)$/) ? w[2] " " w[3] : "" }'

# units_fix_policy <plan> -> the header's `fix-policy:` verbatim, else FIX_POLICY_DEFAULT (lib/run.sh); an empty field
# covers nothing. rc 1 without lib/run.sh.
units_fix_policy() {
  local v
  declare -F fix_policy_covers >/dev/null 2>&1 || return 1
  if v="$(plan_read_header "${1:-}" fix-policy)"; then printf '%s' "${v#*=}"; else printf '%s' "$FIX_POLICY_DEFAULT"; fi
}

# units_born_class <plan> <policy> <S<n> <reach>|own|regression> <marker words> [<row id>] -> `exempt` for an `own` row
# whose Files are all prose, and for a rating inside <policy> whose every ` of=` finding is in this plan's own record
# directory (a defect its own review may raise unasked); else `counted`, as are `regression`, ` promoted` and every row
# when lib/run.sh is not loaded.
units_born_class() {
  local plan="${1:-}" pol="${2:-}" rating="${3:-}" words=" ${4:-} " row="${5:-}" own ids id
  [ "$rating" != own ] || ! _units_prose_row "$plan" "$row" || { echo exempt; return 0; }
  case "$rating:$words" in own:*|regression:*|*" promoted "*) echo counted; return 0 ;; esac
  if ! declare -F fix_policy_covers >/dev/null 2>&1 || ! fix_policy_covers "$pol" "${rating% *}" "${rating#* }"; then
    echo counted; return 0
  fi
  bionic_need reader.sh reader_slug && own="record/$(reader_slug "$plan")/" || { echo counted; return 0; }
  ids=""
  case "$words" in *" of="*) ids="${words#* of=}"; ids="${ids%% *}" ;; esac
  for id in $(printf '%s' "$ids" | tr ',' ' '); do
    case "${id%#*}" in "$own"*) : ;; *) echo counted; return 0 ;; esac
  done
  echo exempt
}

# _units_prose_row <plan> <row id> -> 0 when the row names a path and every path it names is prose by lib/prose.sh:
# its cell in the plan plus each file an amend added to it, read at each ask.
_units_prose_row() {
  local plan="${1:-}" row="${2:-}" tree cell hands
  [ -n "$row" ] && tree="$(git -C "${plan%/*}" rev-parse --show-toplevel 2>/dev/null)" || return 1
  bionic_need prose.sh prose_list && bionic_need prose.sh prose_path || return 1
  cell="$(units_rows "$plan" 2>/dev/null)" || return 1
  cell="$(printf '%s\n' "$cell" | awk -F'\t' -v r="$row" '$1 == r { print $9; exit }')"
  bionic_need proof.sh _proof_ask && bionic_need reader.sh reader_q_hands || return 1
  hands="$(_proof_ask "$plan" reader_q_hands "$plan")" || return 1
  hands="$(printf '%s\n' "$hands" | awk -F'|' -v r="$row" "$_READER_AWK"'
    line_kv("what") == "amend" && line_kv("row") == r && substr(line_kv("files"), 1, 1) == "+" { print substr(line_kv("files"), 2) }')"
  _units_cell_prose "$(prose_list "$tree" 2>/dev/null)" "$cell${hands:+, $hands}"
}

# _units_cell_prose <prose list> <Files cell> -> 0 when the cell names a path and every path it names is prose.
_units_cell_prose() {
  local e n=1
  local -a a=()
  IFS=, read -ra a <<< "$2"
  for e in ${a[@]+"${a[@]}"}; do
    e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"; e="${e#./}"; e="${e%!}"
    case "$e" in *[A-Za-z0-9]*) prose_path "$e" "$1" || return 1; n=0 ;; esac
  done
  return "$n"
}

# _units_prose_ids <plan> <rows> -> ` <id> ` for each row whose Files are all prose, by the plan's cell alone.
_units_prose_ids() {
  local id f l
  bionic_need prose.sh prose_list && bionic_need prose.sh prose_path || return 0
  l="$(prose_list "$(_units_plan_tree "$1")" 2>/dev/null)"
  while IFS=$'\037' read -r id f; do
    [ -z "$id" ] || ! _units_cell_prose "$l" "$f" || printf ' %s ' "$id"
  done <<< "$(printf '%s\n' "$2" | awk -F'\t' '{ print $1 "\037" $9 }')"
}

# units_born_counted <plan> -> `<id>\t<S<n> <reach>|own|regression>\t<exempt|counted>` per born row, in its order; exit 1
# when the plan or its policy cannot be read. `task-add --born` refuses a counted row at fix-cap:.
units_born_counted() {
  local plan="${1:-}" pol out id r words
  out="$(_units_born_scan "$plan")" || return 1
  pol="$(units_fix_policy "$plan")" || return 1
  [ -n "$out" ] || return 0
  # Joined on \037: a tab is IFS white space to read, so an empty Files cell would shift the words.
  while IFS=$'\037' read -r id r words; do
    [ -n "$id" ] || continue
    printf '%s\t%s\t%s\n' "$id" "$r" "$(units_born_class "$plan" "$pol" "$r" "$words" "$id")"
  done <<UNITS_BORN_COUNTED
$(printf '%s\n' "$out" | awk -F'\t' '{ printf "%s\037%s\037%s\n", $1, $2, $4 }')
UNITS_BORN_COUNTED
}

# units_born_findings <plan> -> `<id>\t<status>\t<record>#<n>` per finding a review-born row's born event names;
# nothing, exit 0, with none; 1 when the plan cannot be read.
units_born_findings() {
  local k="" c
  # Keyed by the plan's cksum too: a verb may write the plan between two sums of the log. A verb's copy is not kept.
  case "${1:-}" in ''|*.plan.md.*) ;; *)
    ! declare -F _proof_derive_ready >/dev/null 2>&1 || ! _proof_derive_ready "$1" \
      || ! c="$(cksum < "$1" 2>/dev/null)" || k="$1"$'\035'"plan=$c" ;;
  esac
  if declare -F _proof_derive >/dev/null 2>&1; then _proof_derive units_born_findings "$k" _units_born_findings_made "$@"
  else _units_born_findings_made "$@"; fi
}
_units_born_findings_made() {
  local out
  out="$(_units_born_rows "${1:-}" 10)" || return 1
  [ -z "$out" ] || printf '%s\n' "$out" | awk -F'\t' "$_UNITS_REVIEW_AWK"'
    r != "" && $3 != "" { n = split($3, ids, ","); for (i = 1; i <= n; i++) if (ids[i] ~ /^[^#]+#[1-9][0-9]*$/) printf "%s\t%s\t%s\n", $1, $5, ids[i] }'
}

# units_fix_cap <plan> -> the fix cap; rc lib/plan-read.sh `allowance_value`'s.
units_fix_cap() {
  declare -F fix_cap_render >/dev/null 2>&1 && bionic_need plan-read.sh allowance_value || return 1
  allowance_value "${1:-}" fix-cap >/dev/null || return
  printf '%s\n' "$ALLOWANCE_N"
}
# units_fix_cap_of <plan> <text> -> <text>'s `fix-cap:` over the plan's rows (lib/run.sh `fix_cap_render`).
units_fix_cap_of() {
  local n
  declare -F fix_cap_render >/dev/null 2>&1 && declare -F plan_frontmatter_get >/dev/null 2>&1 || return 1
  [ -r "${1:-}" ] && [ -r "${2:-}" ] || return 1
  n="$(units_rows "$1" 2>/dev/null | awk -F'\t' '$1 != "" { n++ } END { print n + 0 }')"
  fix_cap_render "$(plan_frontmatter_get "$2" fix-cap)" "$(plan_frontmatter_get "$2" rigor)" "$n"
}


units_fix_forecast() {
  local v
  bionic_need run.sh plan_frontmatter_get || return 1
  v="$(plan_frontmatter_get "${1:-}" fix-forecast)"
  case "$v" in ''|*[!0-9]*) return 1 ;; esac
  printf '%s' "$v"
}

# units_growth <plan> [<its units_rows>] -> `<id>\t<planned|added>\t<cause>` per row; rc 1 when no rows read. Added:
# a row the kept approved text lacks (`owed_plan_rows`), else one whose first born event has a reason (a bare one is
# start's birth of a planned row). Its cause: a regression's suite, else its section's `cause:`.
units_growth() {
  local plan="${1:-}" rows born kept="" added=""
  [ -n "$plan" ] && [ -r "$plan" ] || return 1
  rows="${2:-}"; [ -n "$rows" ] || rows="$(units_rows "$plan" 2>/dev/null)" || return 1
  born="$(_units_born_firsts "$plan")" || return 1
  if bionic_need owed.sh owed_plan_rows && added="$(owed_plan_rows "$plan" 2>/dev/null)"; then kept=1; fi
  printf '%s\n\034\n%s\n\034\n%s\n\034\n' "$rows" "$born" "$added" | awk -F'\t' -v kept="$kept" "$_PLAN_READ_FENCE$_PLAN_READ_SECTION"'
    FILENAME == "-" && $0 == "\034" { part++; next }
    FILENAME == "-" && part == 0 { if ($1 != "" && !($1 in seen)) { seen[$1] = 1; ord[++n] = $1 }; next }
    FILENAME == "-" && part == 1 { if ($1 != "") why[$1] = $2; next }
    FILENAME == "-" { if (part == 2 && $2 == "added") add[$1] = 1; next }
    { sub(/\r$/, ""); f = fenced($0) }
    !f && /^#+[ \t]/ { h = heading($0); on = (h in seen) && !(h in read); if (on) read[h] = 1; cur = h; next }
    on && !(cur in cause) && index($0, "cause:") == 1 { v = substr($0, 7); gsub(/^[ \t]+|[ \t]+$/, "", v); gsub(/\t/, " ", v); cause[cur] = v }
    END { for (i = 1; i <= n; i++) { id = ord[i]
      a = kept ? (id in add) : (id in why && why[id] != "")
      c = (why[id] ~ /^regression /) ? why[id] : cause[id]
      if (a) printf "%s\tadded\t%s\n", id, c; else printf "%s\tplanned\t\n", id } }' - "$plan"
}

_units_born_firsts() { _units_born_derive _units_born_firsts "${1:-}" _units_born_firsts_made; }
_units_born_firsts_made() {
  _proof_facts_awk -F'|' "$_LINE_FIELDS_AWK"'
    line_ev() == "born" && line_kv("row") != "" && !seen[line_kv("row")]++ { printf "%s\t%s\n", line_kv("row"), line_kv("reason") }'
}

# units_unborn <plan> -> `<id>\t<why>` per row the approved text lacks (`owed_plan_rows`) with no born event and no drop,
# plan order, <why> its newest unborn event's or empty; nothing before the plan's approval. 2 a failed fold.
units_unborn() {
  local plan="${1:-}" o added born why=""
  bionic_need owed.sh owed_plan_rows && added="$(owed_plan_rows "$plan" 2>/dev/null)" || return 0
  case "$added" in *$'\t'added*) ;; *) return 0 ;; esac
  born="$(_units_born_firsts "$plan")" || return 2
  o="$(_units_origin "$plan")"
  if [ -f "$o" ] && bionic_need proof.sh _proof_facts; then
    _proof_fields && _units_facts_at "$o" && why="$(_proof_derive _units_unborn_facts "$o" _units_unborn_facts_made)" || return 2
  fi
  printf '%s\n\034\n%s\n\034\n%s\n' "$born" "$why" "$added" | awk -F'\t' '
    $0 == "\034" { p++; next }
    p == 0 { b[$1] = 1; next }
    p == 1 && $1 == "why" { w[$2] = $3; next }
    p == 1 && $1 == "drop" { b[$2] = 1; next }
    $2 == "added" && !($1 in b) { print $1 "\t" w[$1] }'
}
_units_unborn_facts_made() {
  _proof_facts_awk -F'|' "$_LINE_FIELDS_AWK"'
    line_ev() == "unborn" && line_kv("row") != "" { w[line_kv("row")] = line_kv("why") }
    line_ev() == "drop" && line_kv("row") != "" { d[line_kv("row")] = 1 }
    END { for (r in w) printf "why\t%s\t%s\n", r, w[r]; for (r in d) printf "drop\t%s\n", r }'
}

# units_unborn_holds <plan> <step> -> `<id>\t<why>\t<ids>` per unborn row (`units_unborn`), <ids> the rows whose waits
# name it (`units_waiting` at <step>), table order, `, `-joined, empty when none or <step> is no number. 2 a failed fold.
units_unborn_holds() {
  local plan="${1:-}" unb wt=""
  unb="$(units_unborn "$plan")" || return 2
  [ -n "$unb" ] || return 0
  case "${2:-}" in ''|*[!0-9]*) ;; *) wt="$(units_waiting "$plan" "$2" 2>/dev/null)" || wt="" ;; esac
  printf '%s\n\034\n%s\n' "$wt" "$unb" | awk -F'\t' '
    $0 == "\034" { p = 1; next }
    !p && $4 == "unborn" && $1 != $3 && !((k = $3 SUBSEP $1) in s) { s[k] = 1; h[$3] = h[$3] (h[$3] == "" ? "" : ", ") $1; next }
    p && $1 != "" { printf "%s\t%s\t%s\n", $1, $2, h[$1] }'
}


# units_render_units <render.sh> -> `unit<TAB><templates dir><TAB><output dir>` per `<a>|<b>` word of its
# RENDER_UNITS, then `manifest<TAB><path>` from MANIFEST_REL when declared; nothing, rc 0, for an absent file.
units_render_units() {
  [ -n "${1:-}" ] || return 0
  awk '
    function units(buf,   w, k, m, p) { m = split(buf, w, /[[:space:]]+/); for (k = 1; k <= m; k++) if (split(w[k], p, "|") == 2 && p[1] != "" && p[2] != "") { src[++nu] = p[1]; dst[nu] = p[2] } }
    inu { if (index($0, "\"")) { units(substr($0, 1, index($0, "\"") - 1)); inu = 0 } else units($0); next }
    /^RENDER_UNITS="/ { b = substr($0, 15); if (index(b, "\"")) units(substr(b, 1, index(b, "\"") - 1)); else { units(b); inu = 1 }; next }
    /^MANIFEST_REL="[^"]+"/ { manifest = substr($0, 15); manifest = substr(manifest, 1, index(manifest, "\"") - 1) }
    END {
      for (k = 1; k <= nu; k++) printf "unit\t%s\t%s\n", src[k], dst[k]
      if (manifest != "") printf "manifest\t%s\n", manifest
    }' "$1" 2>/dev/null
}
