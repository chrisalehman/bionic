#!/bin/bash
# payload/scripts/lib/follow.sh — the follower: one detached whole run at the newest version of the working branch with
# no result and no whole run's proof, in a landing tree, once a version. One lives at a time (<record dir>/follow.lock).
# A run writes follow-<head>.log in the whole run's grammar, a run line, one `follow` event and, on green, the regression
# proof at the version it ran, never the branch's head at its end. A run cut short (a signal, no admission, the follower
# ended) is no result. A run starts when `follow_waits` lets it and runs to its end.

case "${BASH_SOURCE[0]}" in */*) _FOLLOW_LIB_DIR="$(cd "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)" ;; *) _FOLLOW_LIB_DIR="$(pwd -P)" ;; esac
# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event

_follow_lock() { printf '%s/follow.lock' "${1%/*}"; }       # <run log> -> the follower's lock
_follow_words() { printf '%s/line/follow.log' "${1%/*}"; }  # <run log> -> the follower process's own words

# _follow_command <root> <commit> -> 0 with FOLLOW_CMD what proves <commit>, FOLLOW_OWN `files` (the declared files, each
# by the declared command), `project` (its one command) or `runner` (that version's tests/run.sh); 1 none.
_follow_command() {
  FOLLOW_CMD=""; FOLLOW_OWN=""
  bionic_need roots.sh test_files && bionic_need gate.sh gate_width || return 1
  FOLLOW_CMD="$(test_command "$1")"
  if [ -n "$FOLLOW_CMD" ] && [ -n "$(test_files "$1")" ]; then FOLLOW_OWN=files; return 0; fi
  FOLLOW_CMD="$(config_value "$1" regression-command "")"
  if [ -n "$FOLLOW_CMD" ]; then FOLLOW_OWN=project; return 0; fi
  git -C "$1" cat-file -e "${2}:tests/run.sh" 2>/dev/null || return 1
  FOLLOW_OWN=runner; FOLLOW_CMD=tests/run.sh
}
# follow_run_words <root> -> a whole run's name.
follow_run_words() (
  _follow_command "${1:-}" HEAD 2>/dev/null
  case "$FOLLOW_OWN" in
    files)   printf 'test-files `%s`\n' "$(test_files "$1")" ;;
    project) printf 'regression-command `%s`\n' "$FOLLOW_CMD" ;;
    *)       printf 'whole suite\n' ;;
  esac
)
# The whole command as one unit: its setting's name, else `tests/run.sh`.
_follow_unit() {
  _follow_command "$1" "$2" || return 1
  case "$FOLLOW_OWN" in runner) echo tests/run.sh ;; files) echo test-files ;; *) echo regression-command ;; esac
}
follow_whole() { case "${1##*/}" in run.sh|regression-command|test-files) return 0 ;; esac; return 1; }
_FOLLOW_WHOLE_AWK='function follow_whole(t) { sub(/.*\//, "", t); return t == "run.sh" || t == "regression-command" || t == "test-files" }'

# follow_result <plan> <head> [<run log>] -> `<green|red>\t<log>\t<red files | ->`: <head>'s `follow` event, else its
# regression proof; rc 1 none, 2 unreadable. Sets FOLLOW_GOT and FOLLOW_TIMED_AT (`?`: unread).
follow_result() {
  local out
  FOLLOW_GOT="" FOLLOW_TIMED_AT='?'
  bionic_need reader.sh reader_kinds && out="$(_follow_events "${1:-}" "${2:-}" "${3:-}")" || return 2
  [ -z "$out" ] || { FOLLOW_GOT="${out#*$'\t'}"; printf '%s\n' "$FOLLOW_GOT"; return 0; }
  _follow_proof_at "$1" regression "${2:-}"
}
_follow_events() {
  local rec="${3:-}"
  [ -n "$rec" ] || rec="$(line_record "$1")" || return 2
  reader_kinds "$rec" follow -v h="$2" 'h == "*" || line_kv("head") == h {
      r = line_kv("head") "\t" line_kv("result") "\t" line_kv("log") "\t" (line_kv("red") == "" ? "-" : line_kv("red")); if (h == "*") print r }
    END { if (h != "*" && r != "") print r }'
}

# follow_floor <plan> <tree> <suite> <head> -> FOLLOW_FLOOR, the newest whole run below <head> naming <suite> no red
# (the whole command: a green one), else the plan's base at or below <head> (FOLLOW_BASE 1); rc 1 neither.
follow_floor() {
  local ev pl h f=""
  FOLLOW_FLOOR="" FOLLOW_BASE=0
  bionic_need proof.sh proof_lines && ev="$(_follow_events "$1" '*')" && pl="$(proof_lines "$1")" || return 2
  while read -r h; do
    h="$(git -C "$2" rev-parse --verify -q "${h}^{commit}" 2>/dev/null)" && git -C "$2" merge-base --is-ancestor "$h" "$4" 2>/dev/null \
      && { [ -z "$f" ] || git -C "$2" merge-base --is-ancestor "$f" "$h" 2>/dev/null; } && f="$h"
  done <<< "$( { printf '%s\n' "$pl" | awk "$(proof_awk)"'proof_fields($0) && PROOF_KIND == "regression" { print PROOF_HEAD "\t-\t-\t" PROOF_OWED }'
      printf '%s\n' "$ev"; } | awk -F'\t' -v s="${3##*/}" "$_FOLLOW_WHOLE_AWK"'
      NF { k = ($4 == "-" ? 0 : split($4, o, ",")); if ((k && follow_whole(s)) || (!k && $2 == "red")) next
        for (i = 1; i <= k; i++) { sub(/.*\//, "", o[i]); if (o[i] == s || follow_whole(o[i])) next }; print $1 }')"
  if [ -z "$f" ]; then
    f="$(proof_plan_base "$1" "$2")" && [ -n "$f" ] && f="$(git -C "$2" rev-parse --verify -q "${f}^{commit}" 2>/dev/null)" \
      && git -C "$2" merge-base --is-ancestor "$f" "$4" 2>/dev/null && FOLLOW_BASE=1 || return 1
  fi
  FOLLOW_FLOOR="$f"
}

follow_timed() { _follow_proof_at "${1:-}" timed "${2:-}"; }

# _follow_proof_at <plan> <kind> <head> -> the newest <kind> proof at <head>, `<green|red>\t<log>\t<owed | ->`; rc 1 none,
# 2 unreadable. FOLLOW_TIMED_AT is the timed one, from the same pass, so asking it starts nothing.
_follow_proof_at() {
  local out
  FOLLOW_GOT="" FOLLOW_TIMED_AT='?'
  bionic_need proof.sh proof_lines && out="$(proof_lines "$1")" || return 2
  out="$(printf '%s\n' "$out" | awk -v k="$2" -v h="$3" "$(proof_awk)"'
    proof_fields($0) && (PROOF_KIND == k || PROOF_KIND == "timed") && h != "" && index(h, PROOF_HEAD) == 1 {
      r[PROOF_KIND] = (PROOF_OWED == "" ? "green" : "red") "\t" PROOF_EVIDENCE "\t" (PROOF_OWED == "" ? "-" : PROOF_OWED) }
    END { printf "%s\037%s", r[k], r["timed"] }')" || return 2
  FOLLOW_GOT="${out%%$'\037'*}" FOLLOW_TIMED_AT="${out#*$'\037'}"
  [ -n "$FOLLOW_GOT" ] || return 1
  printf '%s\n' "$FOLLOW_GOT"
}

# _follow_proven_at <plan> <root> <head> -> 0 when the newest whole run's proof stands at <head>, or prose alone
# landed past it; FOLLOW_AT is the version that run proves.
_follow_proven_at() {
  FOLLOW_AT=""
  bionic_need proof.sh proof_covered && proof_covered "$1" "$2" "$3" || return 1
  FOLLOW_AT="${PROOF_STOOD#covered$'\t'}"; FOLLOW_AT="${FOLLOW_AT%%$'\t'*}"
}

# _follow_timed_owed <root> <F> -> 0 when F's runner is its command and a test file there says timed.
_follow_timed_owed() {
  _follow_command "$1" "$2" && [ "$FOLLOW_OWN" = runner ] || return 1
  git -C "$1" grep -q -I -e '^# timed[[:space:]]*$' "$2" -- 'tests/*.test.sh' 2>/dev/null
}

# follow_timed_said <plan> <root> <head> -> 0 printing why a proven <head>'s timed run holds the release; 1 when not.
follow_timed_said() {
  local r l f lk k
  follow_timed "$1" "$3" >/dev/null 2>&1; case "$FOLLOW_GOT" in green$'\t'*) return 1 ;; esac
  _follow_proven_at "$1" "$2" "$3" && [ -n "$FOLLOW_AT" ] && _follow_timed_owed "$2" "$FOLLOW_AT" || return 1
  IFS=$'\t' read -r r l f <<< "$(follow_timed "$1" "$FOLLOW_AT" 2>/dev/null)"
  [ "$r" != green ] || return 1
  lk="$(_follow_lock "$(line_record "$1" 2>/dev/null)")"
  k=""; ! _line_held_live "$lk" || { read -r k < "$lk/kind"; } 2>/dev/null
  if [ "$k" = timed ]; then
    printf 'its timed files have no green run at %.8s; the timed run runs there; ask again when it has finished\n' "$FOLLOW_AT"
  elif [ "$r" = red ]; then
    printf 'its timed files ran red at %.8s on %s (%s); fix what it names, and they run again at the next proven version\n' \
      "$FOLLOW_AT" "${f//,/, }" "$l"
  else
    printf 'its timed files have no run at %.8s; they run alone once no build task is open and no task is active; ask again once they have run\n' "$FOLLOW_AT"
  fi
}

# follow_waits <plan> <regression> <root> -> 0 while a whole run waits to start, never with no build task open: at `end`
# always; at `yes` while a test runs or waits in the queue and FOLLOW_STANDING is under PLAN_REGRESSION_BACKSTOP. An
# unread queue is not quiet (FOLLOW_QUEUE `unread`, else `busy`), lest a run start beside a test; an unread count waits.
follow_waits() {
  FOLLOW_STANDING="" FOLLOW_QUEUE=""
  [ "$2" != no ] && bionic_need gate.sh gate_build_open && gate_build_open "$1" || return 1
  [ "$2" != end ] || return 0
  bionic_need run.sh plan_regression_clause || return 1
  gate_quiet && return 1
  case "$?" in 1) FOLLOW_QUEUE=busy ;; *) FOLLOW_QUEUE=unread ;; esac
  FOLLOW_STANDING="$(_follow_standing "$1" "$3")" && [ "$FOLLOW_STANDING" -lt "$PLAN_REGRESSION_BACKSTOP" ]
}
# _follow_standing <plan> <root> [proven] -> the versions on the working branch past the one the live follower proves, else
# past the newest proven one, else past the plan's base; rc 1 while the live follower names no version. `proven` counts
# from the proved version whatever lives: the run being started is not yet a version the count may start from.
_follow_standing() {
  local h s="" lk
  bionic_need proof.sh proof_plan_base && h="$(proof_branch_head "$1" "$2")" && [ -n "$h" ] \
    && lk="$(_follow_lock "$(line_record "$1")")" || return 1
  if [ -z "${3:-}" ] && _line_held_live "$lk"; then { read -r s < "$lk/head"; } 2>/dev/null; [ -n "$s" ] || return 1
  else s="$(follow_proven "$1" "$2" "$h")"; fi
  [ -n "$s" ] || s="$(proof_plan_base "$1" "$2")"
  git -C "$2" rev-list --first-parent --count "${s:+$s..}$h" 2>/dev/null
}
# _follow_overdue <plan> <root> <lock> -> the overdue mark put for the live run at PLAN_REGRESSION_BACKSTOP versions past it.
_follow_overdue() {
  local hd t n
  { read -r hd < "$3/holder"; read -r t < "$3/tree"; } 2>/dev/null
  [ -n "$hd" ] && [ -n "$t" ] && bionic_need run.sh plan_regression_clause && bionic_need gate.sh gate_overdue_put \
    && n="$(_follow_standing "$1" "$2")" && [ "$n" -ge "$PLAN_REGRESSION_BACKSTOP" ] && gate_overdue_put "$hd" "$t"
}

# _follow_due <plan> <root> -> `whole <head>` when the newest version is unproven; else `timed <F>` when it is proven at F,
# the build is quiet and F owes a timed run with no result; 1 when none is owed, 2 when the start waits. A run started
# (`started`) asks no wait.
_follow_due() {
  local h rc t w
  bionic_need run.sh plan_regression_at && w="$(plan_regression_at "$1")" && [ "$w" != no ] \
    && bionic_need proof.sh proof_branch_head || return 1
  [ -n "${3:-}" ] || ! follow_waits "$1" "$w" "$2" || return 2
  h="$(proof_branch_head "$1" "$2")" && [ -n "$h" ] || return 1
  _follow_command "$2" "$h" || return 1
  follow_result "$1" "$h" "$(_wt_proofs_path "$2" "$1")" >/dev/null; rc=$?
  case "$rc" in
    0) case "$FOLLOW_GOT" in green$'\t'*) FOLLOW_AT="$h" ;; *) return 1 ;; esac ;;
    1) _follow_proven_at "$1" "$2" "$h" || { printf 'whole %s' "$h"; return 0; }
       [ -n "$FOLLOW_AT" ] || return 1
       [ "$FOLLOW_AT" = "$h" ] || FOLLOW_TIMED_AT='?' ;;
    *) return 1 ;;
  esac
  t="$FOLLOW_TIMED_AT"
  if [ "$t" = '?' ]; then t="$(follow_timed "$1" "$FOLLOW_AT")"; [ "$?" != 2 ] || return 1; fi
  [ -z "$t" ] || return 1
  bionic_need gate.sh gate_build_open && ! gate_build_open "$1" active || return 1
  _follow_timed_owed "$2" "$FOLLOW_AT" || return 1
  printf 'timed %s' "$FOLLOW_AT"
}

# follow_ensure <plan> -> 0 when a follower started (DETACH_PID, FOLLOW_HEAD); 1 when none was owed or none could start.
# A gate admission, an agent's name or a check's restart mark the caller holds is not handed on.
follow_ensure() {
  local plan="${1:-}" rec root w lk
  FOLLOW_HEAD=""
  root="$(_line_root "$plan")" && rec="$(_wt_proofs_path "$root" "$plan")" && lk="$(_follow_lock "$rec")" || return 1
  if _line_held_live "$lk"; then _follow_overdue "$plan" "$root" "$lk"; return 1; fi
  FOLLOW_HEAD="$(_follow_due "$plan" "$root")" || { FOLLOW_HEAD=""; return 1; }
  FOLLOW_HEAD="${FOLLOW_HEAD#* }"
  bionic_need detach.sh detach_start && detach_able || return 1
  w="$(_follow_words "$rec")"
  mkdir -p "${w%/*}" 2>/dev/null && : >> "$w" || return 1
  detach_start "$w" /usr/bin/env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u _LINE_CARRIED \
    /bin/bash -c '. "$1" && follow_run "$2"' follow "$_FOLLOW_LIB_DIR/follow.sh" "$plan"
}

# follow_run <plan> -> one version run and recorded; 0 when it ran or none was owed, 1 refused or unwritten.
follow_run() {
  local plan="${1:-}" rec root lk h rc k n
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" || return 1
  cd "$root" || return 1
  lk="$(_follow_lock "$rec")"
  _line_me
  _line_take "$lk" follow || return 0
  _FOLLOW_HELD="$lk"; _FOLLOW_LT=""; _FOLLOW_GATE=""; _FOLLOW_RUN=""
  trap '_follow_drop' EXIT
  trap 'exit 143' TERM
  h="$(_follow_due "$plan" "$root" started)" || { printf 'follow: nothing owed\n'; return 0; }
  k="${h%% *}"; h="${h#* }"
  FOLLOW_LATE=""
  [ "$k" = timed ] || ! bionic_need run.sh plan_regression_clause || { n="$(_follow_standing "$plan" "$root" proven)" && [ "$n" -ge "$PLAN_REGRESSION_BACKSTOP" ] && FOLLOW_LATE=1; }
  printf '%s\n' "$h" > "$lk/head"
  printf '%s\n' "$k" > "$lk/kind"
  printf 'follow %s %s\n' "$k" "$h"
  FOLLOW_RED=""; _follow_one "$plan" "$rec" "$root" "$h" "$k"; rc=$?
  printf 'followed %s rc=%s\n' "$h" "$rc"
  [ -z "$FOLLOW_RED" ] || follow_breaks "$plan" "$root" "$h" "$FOLLOW_RED" "$FOLLOW_LOG"
  _follow_drop
  trap - EXIT TERM
  follow_ensure "$plan" && printf 'follow: the branch moved on; pid %s follows %s\n' "$DETACH_PID" "$FOLLOW_HEAD"
  return "$rc"
}
# The run is a job in a process group of its own, which lib/line.sh line_group_end ends whole.
_follow_end_run() {
  [ -n "$_FOLLOW_RUN" ] || return 0
  line_group_end "$_FOLLOW_RUN"; _FOLLOW_RUN=""
}
_follow_drop() {
  _follow_end_run
  [ -z "$_FOLLOW_GATE" ] || gate_end "$_FOLLOW_GATE" 1 >/dev/null 2>&1 || :
  [ -z "$_FOLLOW_LT" ] || landing_tree_free "$_FOLLOW_LT"
  [ -z "$_FOLLOW_HELD" ] || { ! bionic_need gate.sh gate_overdue_drop || gate_overdue_drop "$LINE_ME" 2>/dev/null
    _line_lock_drop "$_FOLLOW_HELD"; }
  _FOLLOW_GATE=""; _FOLLOW_LT=""; _FOLLOW_HELD=""
}

# _follow_one <plan> <run log> <root> <head> [timed] -> the version run in a landing tree and its result written.
_follow_one() {
  local plan="$1" rec="$2" root="$3" h="$4" k="${5:-whole}" cmd docs rel log tmp note dirty rc at sha red="" res
  _follow_command "$root" "$h" || return 1
  cmd="$FOLLOW_CMD"
  bionic_need roots.sh docs_root && bionic_need proof.sh proof_event && bionic_need gate.sh gate_ask_here || return 1
  docs="$(cd "$(docs_root "$root")" 2>/dev/null && pwd -P)" || return 1
  [ "$k" != timed ] || cmd="tests/run.sh --timed"
  case "${rec%/*}" in "$docs"/record/?*) rel="${rec%/*}"; rel="record/${rel#"$docs"/record/}/$([ "$k" = timed ] && echo timed || echo follow)-${h}.log" ;; *) return 1 ;; esac
  log="$docs/$rel"
  _FOLLOW_LT="$(landing_tree_take "$root")" || { _FOLLOW_LT=""; return 1; }
  landing_tree_point "$_FOLLOW_LT" "$h" || return 1
  git -C "$_FOLLOW_LT" rev-parse --show-toplevel > "$(_follow_lock "$rec")/tree" 2>/dev/null
  [ -z "$FOLLOW_LATE" ] || ! bionic_need gate.sh gate_overdue_put || gate_overdue_put "$LINE_ME" "$(cat "$(_follow_lock "$rec")/tree" 2>/dev/null)"
  dirty="$(_wt_piece_dirt "$_FOLLOW_LT" | awk 'END { print NR + 0 }')"
  tmp="$(mktemp "${TMPDIR:-/tmp}/bionic-follow.XXXXXX")" && note="$tmp.note" || return 1
  rm -f "${log%.log}.sec"
  _follow_exec "$_FOLLOW_LT" "$k" "$tmp" "$note" "${log%.log}.sec" "$root" "$h" || { rm -f "$tmp"; return 1; }
  rc="$FOLLOW_RC"
  [ -s "${log%.log}.sec" ] || rm -f "${log%.log}.sec"
  cd "$root" || return 1
  landing_tree_free "$_FOLLOW_LT"; _FOLLOW_LT=""
  if [ -s "$note" ]; then rm -f "$tmp" "$note"; printf 'follow: the gate admitted no file at %s; no result\n' "$h"; return 0; fi
  rm -f "$note"
  mkdir -p "${log%/*}" 2>/dev/null \
    && { printf 'head=%s dirty=%s\ncommand: %s\n' "$h" "$dirty" "$cmd"; awk '{ print }' "$tmp"; printf 'rc=%s\n' "$rc"; } > "$log" \
    || { rm -f "$tmp"; return 1; }
  rm -f "$tmp"
  if [ "$k" = timed ]; then
    [ "$rc" -le 128 ] || { printf 'follow: the timed run at %s ended on a signal (rc %s); no result\n' "$h" "$rc"; return 0; }
    [ "$rc" = 0 ] || red="$(_follow_red "$log" "$root" "$h")"
    proof_event "$plan" kind=timed "head=$h" "evidence=$rel" "rc=$rc" ${red:+"owed=$red"}
    return
  fi
  sha="$(_proof_sha256 "$log")" || sha=""
  [ -n "$sha" ] && line_run_event "$rec" "log=$rel" "head=$h" "dirty=$dirty" "rc=$rc" "sha256=$sha" starter=follower \
    || return 1
  # The proof names its run by the instant the run line carries, read back as proof-add regression reads it.
  at="$(proof_floor_run "$log" "$plan" "$root")" && at="${at%% *}" && [ -n "$at" ] || return 1
  [ "$rc" -le 128 ] || { printf 'follow: the run at %s ended on a signal (rc %s); no result\n' "$h" "$rc"; return 0; }
  if [ "$rc" = 0 ]; then
    res=green
    proof_event "$plan" kind=regression "head=$h" "evidence=$rel" "run=$at" rc=0 || return 1
  else
    res=red; red="$(_follow_red "$log" "$root" "$h")"
  fi
  line_event "$plan" follow "head=$h" "result=$res" "log=$rel" ${red:+"red=$red"} && FOLLOW_RED="$red" FOLLOW_LOG="$log"
}

# _follow_red <log> <root> <head> -> the files a red log names, else the whole command.
_follow_red() { local r; r="$(proof_floor_owed "$1")"; [ -n "$r" ] || r="$(_follow_unit "$2" "$3")"; printf '%s\n' "$r"; }

# _follow_alone <root> <head> <file> -> 0 when <file> is a suite, or a declared file, at <head>.
_follow_alone() {
  { case "${3##*/}" in *.test.sh) git -C "$1" ls-tree -r --name-only "$2" 2>/dev/null ;; *) _follow_listed "$1" "$2" ;; esac; } \
    | awk -v s="$3" '$0 == s || substr($0, length($0) - length(s)) == "/" s { f = 1 } END { exit !f }'
}
# _follow_listed <root> <head> -> each file at <head> a blank-split pattern of `test-files:` names.
_follow_listed() {
  local f p ps
  bionic_need roots.sh test_files && ps="$(test_files "$1")" && [ -n "$ps" ] || return 0
  git -C "$1" ls-tree -r --name-only "$2" 2>/dev/null | while IFS= read -r f; do
    set -f; for p in $ps; do case "$f" in $p) printf '%s\n' "$f"; break ;; esac; done
  done
}
# _follow_files <root> <head> -> each declared file run once by booked.sh as a follow request, gate_width at once; a
# row each, then `Gating:` and `Failed:`. rc 1 red.
_follow_files() {
  local d f rc n=0 p=0 red=""
  _follow_command "$1" "$2" && d="$(mktemp -d "${TMPDIR:-/tmp}/bionic-files.XXXXXX")" || return 1
  _follow_listed "$1" "$2" > "$d/files"
  [ -s "$d/files" ] || { printf 'no file at %.8s matches test-files: %s\n' "$2" "$(test_files "$1")"; rm -rf "$d"; return 1; }
  awk '{ print NR }' "$d/files" | FOLLOW_DIR="$d" FOLLOW_CMD="$FOLLOW_CMD" FOLLOW_BOOKED="${_FOLLOW_LIB_DIR%/*}/booked.sh" \
    xargs -P "$(gate_width)" -n1 bash -c 'f="$(sed -n "$1p" "$FOLLOW_DIR/files")"
      bash "$FOLLOW_BOOKED" --follow --stamp-dir . --suites "${f##*/}" -- "$FOLLOW_CMD $(printf %q "$f")" > "$FOLLOW_DIR/$1.out" 2>&1
      echo "$?" > "$FOLLOW_DIR/$1.rc"' _
  while IFS= read -r f; do
    n=$((n + 1)); rc="$(cat "$d/$n.rc" 2>/dev/null)"
    if [ "$rc" = 0 ]; then p=$((p + 1)); printf '  %s  green\n' "$f"; continue; fi
    red="$red    - $f"$'\n'; printf '  %s  red (rc %s)\n' "$f" "${rc:-none}"; cat "$d/$n.out"
  done < "$d/files"
  rm -rf "$d"
  printf 'Gating: %s passed, %s failed\n' "$p" "$((n - p))"
  [ -z "$red" ] || { printf 'Failed:\n%s' "$red"; return 1; }
}

# follow_breaks <plan> <root> <head> <red units> <log> -> a break event a red unit, never one owed again: the merge its
# file's search finds, or why none. A red naming no file, or a file that cannot run alone, is the whole command's: what
# finding its merge would take is said, not started. A declared debt is written as one; nothing on the branch is undone.
follow_breaks() {
  local plan="$1" h="$3" s u k c r l g w debts found="" m t owed seen="," us="" out=""
  debts=" $(proof_debts "$plan" "$2" 2>/dev/null | awk -F'\t' '{ sub(/.*\//, "", $2); printf "%s ", $2 }')"
  owed="$(follow_owed "$plan" "" debt 2>/dev/null | awk -F'|' "$_LINE_FIELDS_AWK"'{ k = split(line_kv("test"), o, ","); m = line_kv("merge"); w = line_kv("why")
    for (i = 1; i <= k; i++) print o[i] "\t" (m == "" ? "-" : m) "\t" (w == "" ? "-" : w) }')"
  for s in ${4//,/ }; do
    case "$debts" in *" ${s##*/} "*) out="$out$s debt"$'\n'; continue ;; esac
    u="$s"; follow_whole "$s" || _follow_alone "$2" "$h" "$s" || u="$(_follow_unit "$2" "$h")" || u=tests/run.sh
    case "$seen" in *",$u,"*) continue ;; esac
    seen="$seen$u,"
    if follow_whole "$u"; then out="$out$u none $(_follow_whole_said "$plan" "$2" "$u" "$h")"$'\n'; else us="$us $u"; fi
  done
  # shellcheck disable=SC2086  # a file's name holds no blank
  [ -z "$us" ] || { line_break_find "$plan" "$h" "$5" $us >/dev/null; out="$out$LINE_FOUND"; }
  while read -r u k w; do
    [ -n "$u" ] || continue
    read -r c r l g <<< "$w"
    case "$k" in break) m="$c" t=- ;; *) m=- t="$k" ;; esac
    case "$k" in
      debt) printf 'follow: %s red is a declared debt; no merge named\n' "$u" ;;
      none) printf 'follow: %s — no merge named: %s\n' "$u" "$w" ;;
    esac
    case $'\n'"$owed"$'\n' in *$'\n'"$u"$'\t'"$m"$'\t'"$t"$'\n'*) continue ;; esac
    case "$k" in
      break) found="$(printf '%s\n' "$found" | awk -v c="$c" -v r="$r" -v l="$l" -v g="$g" -v s="$u" '
               NF { if ($1 == c && $5 == g) { $4 = $4 "," s; f = 1 } print } END { if (!f) print c, r, l, s, g }')" ;;
      fault|base) line_break_event "$plan" merge=- rows=- "test=$u" "why=$k" "floor=$c" "head=$h" "log=$r" >/dev/null ;;
      debt) line_break_event "$plan" merge=- rows=- "test=$u" why=debt "head=$h" "log=$5" >/dev/null ;;
      *) line_break_event "$plan" merge=- rows=- "test=$u" why=none "said=$w" "head=$h" "log=$5" >/dev/null ;;
    esac
  done <<< "$out"
  while read -r m r l t g; do
    [ -n "$m" ] || continue
    line_break_event "$plan" "merge=$m" "rows=$r" "test=$t" "green=$g" "head=$h" "log=$l" >/dev/null
    printf 'follow: break %.12s (%s, %s)\n' "$m" "$r" "$t"
  done <<< "$found"
}
# _follow_whole_said <plan> <root> <unit> <head> -> what finding the merge of a red the whole command names would take.
_follow_whole_said() {
  local g="the whole run at"
  _line_past "$1" "$2" "$3" "$4" || { printf 'finding its merge takes a whole run at each merge, and no earlier whole run passed; not started'; return 0; }
  [ "$LINE_BASE" = 0 ] || g="the run's base"
  printf 'finding its merge takes a whole run at each merge since %s %.12s, %s of them; not started' "$g" "$LINE_FLOOR" \
    "$(printf '%s\n' "$LINE_PAST" | awk 'NF { n++ } END { print n + 0 }')"
}

# follow_owed <plan> [<run log>] [debt] -> each break event owed, test= cut to its files no later whole run read green;
# a declared debt's only with `debt`, since the debt itself is owed.
follow_owed() {
  local rec="${2:-}" evs
  { [ -n "$rec" ] || rec="$(line_record "${1:-}")"; } && evs="$(reader_kinds "$rec" break -v d="${3:-}" 'd != "" || line_kv("why") != "debt"')" || return 2
  [ -n "$evs" ] || return 0
  printf '%s\n' "$evs" | FOLLOW_RUNS="$(_follow_events "$1" '*' "$rec")" awk -F'|' "$_LINE_FIELDS_AWK$_FOLLOW_WHOLE_AWK"'
    BEGIN { nr = split(ENVIRON["FOLLOW_RUNS"], R, "\n")
      for (i = 1; i <= nr; i++) { split(R[i], f, "\t"); at[f[1]] = i; red[i] = "," f[4] ","; bad[i] = f[2] == "red"
        k = split(f[4], o, ","); for (j = 1; j <= k; j++) if (bad[i] && (o[j] == "-" || follow_whole(o[j]))) all[i] = 1 } }
    { m++; e[m] = $0; h[m] = line_kv("head"); t[m] = line_kv("test"); k = split(t[m], o, ","); for (j = 1; j <= k; j++) last[o[j]] = m }
    END {
      for (i = 1; i <= m; i++) {
        k = split(t[i], o, ","); w = ""
        for (j = 1; j <= k; j++) {
          if (last[o[j]] != i) continue
          for (r = at[h[i]] ? at[h[i]] + 1 : nr + 1; r <= nr && (index(red[r], "," o[j] ",") || all[r] || (bad[r] && follow_whole(o[j]))); r++) ;
          if (r > nr) w = w (w == "" ? "" : ",") o[j]
        }
        if (w == "") continue
        p = index(e[i], "|test=" t[i] "|"); print substr(e[i], 1, p + 5) w substr(e[i], p + 6 + length(t[i]))
      }
    }'
}

# _follow_exec <tree> <whole|timed> <out> <note> <seconds> <root> <head> -> FOLLOW_RC; 1 refused.
_follow_exec() {
  local unenv=(-u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR)
  cd "$1" || return 1
  if [ "$2" != timed ] && [ "$FOLLOW_OWN" != files ] && { [ "$FOLLOW_OWN" = project ] || ! /usr/bin/grep -q BIONIC_TEST_FOLLOW tests/run.sh 2>/dev/null; }; then
    _follow_ask || return 1
  fi
  set -m
  {
  if [ "$2" = timed ]; then
    ( BIONIC_NOT_ADMITTED="$4" BIONIC_TEST_TIMING="$5" exec env "${unenv[@]}" bash tests/run.sh --timed ) </dev/null > "$3" 2>&1
  elif [ "$FOLLOW_OWN" = files ]; then
    ( BIONIC_NOT_ADMITTED="$4" exec env "${unenv[@]}" bash -c '. "$1" && _follow_files "$2" "$3"' _ "$_FOLLOW_LIB_DIR/follow.sh" "$6" "$7" ) \
      </dev/null > "$3" 2>&1
  elif [ "$FOLLOW_OWN" = project ]; then
    ( set -f
      # shellcheck disable=SC2086  # the command splits on blanks, as regression-run's does
      BIONIC_NOT_ADMITTED="$4" exec env "${unenv[@]}" $FOLLOW_CMD ) </dev/null > "$3" 2>&1
  else
    ( BIONIC_NOT_ADMITTED="$4" BIONIC_TEST_FOLLOW=1 BIONIC_TEST_TIMING="$5" exec env "${unenv[@]}" bash tests/run.sh ) </dev/null > "$3" 2>&1
  fi
  } &
  _FOLLOW_RUN=$!
  set +m
  wait "$_FOLLOW_RUN"; FOLLOW_RC=$?; _FOLLOW_RUN=""
  [ -z "$_FOLLOW_GATE" ] || { gate_end "$_FOLLOW_GATE" "$FOLLOW_RC" >/dev/null 2>&1; unset BIONIC_GATE_ADMIT; }
  _FOLLOW_GATE=""
}

# _follow_ask -> 0 with _FOLLOW_GATE admitted and BIONIC_GATE_ADMIT naming it, or no admission when the gate answers
# neither; 1 refused. Asked once, as kind follow, from this shell, whose `times` gate_end reads: a second ask on the
# store's error would make a removed store again and wait in it.
_follow_ask() {
  local rc
  gate_ask_here bionic-follow-gate follow follow 2>/dev/null; rc=$?
  case "$rc" in
    0) _FOLLOW_GATE="$GATE_ASK_ID"; export BIONIC_GATE_ADMIT="$GATE_ASK_ID" ;;
    75) return 1 ;;
  esac
  return 0
}

# follow_state <plan> <root> [<head>] -> the follower at the newest version: `running <head>`, `red <head> <files|->`,
# `green <head>` or `none`.
follow_state() {
  local rec lk h r l f
  rec="$(line_record "${1:-}")" || { printf 'none\n'; return 0; }
  lk="$(_follow_lock "$rec")"
  if _line_held_live "$lk"; then { read -r h < "$lk/head"; } 2>/dev/null; printf 'running %s\n' "${h:--}"; return 0; fi
  h="${3:-}"; [ -n "$h" ] || h="$(line_head "$1" 2>/dev/null)"
  IFS=$'\t' read -r r l f <<< "$(follow_result "$1" "$h" 2>/dev/null)"
  case "$r" in green) printf 'green %s\n' "$h" ;; red) printf 'red %s %s\n' "$h" "${f:--}" ;; *) printf 'none\n' ;; esac
}

# follow_proven <plan> <root> <head> -> <head> when proven, else the newest green regression proof below it; else nothing.
follow_proven() {
  local p
  _follow_proven_at "$1" "$2" "$3" && { printf '%s\n' "$3"; return 0; }
  bionic_need proof.sh proof_lines || return 0
  while read -r p; do
    [ -n "$p" ] || continue
    p="$(git -C "$2" rev-parse --verify -q "${p}^{commit}" 2>/dev/null)" && git -C "$2" merge-base --is-ancestor "$p" "$3" 2>/dev/null \
      && { printf '%s\n' "$p"; return 0; }
  done <<< "$(proof_lines "$1" 2>/dev/null | awk -v inh=",$(proof_inherited "$1" 2>/dev/null)," "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "regression" {
      k = split(PROOF_OWED, o, ","); left = 0
      for (i = 1; i <= k; i++) if (o[i] != "" && !index(inh, "," o[i] ",")) left = 1
      if (!left) f[++n] = PROOF_HEAD }
    END { for (i = n; i >= 1; i--) print f[i] }')"
}

# follow_running <plan> <root> -> `<head> <seconds> <versions>`: the live run's version, how long it has run (from the
# moment it named its version) and the versions past it; rc 1 with no live run, or while it names no version.
follow_running() {
  local lk h t n
  bionic_need time.sh file_mtime && lk="$(_follow_lock "$(line_record "$1" 2>/dev/null)")" && _line_held_live "$lk" || return 1
  { read -r h < "$lk/head"; } 2>/dev/null
  [ -n "$h" ] && t="$(file_mtime "$lk/head")" && n="$(_follow_standing "$1" "$2")" || return 1
  printf '%s %s %s\n' "$h" "$(( $(time_now) - t ))" "$n"
}

# follow_said <plan> <root> -> one line: the newest version, the newest proven one and the follower's state.
follow_said() {
  local h p s w a c q g
  bionic_need run.sh plan_regression_clause && bionic_need observe.sh fmt_age || return 1
  h="$(line_head "$1" 2>/dev/null)" || h=""
  [ -n "$h" ] || { printf 'unverified: the working branch has no head\n'; return 0; }
  a="$(plan_regression_at "$1")"
  if [ "$a" = no ]; then printf 'newest %.8s · no follower: %s (regression: no, Step 0)\n' "$h" "$(plan_regression_clause no "$2")"; return 0; fi
  p="$(follow_proven "$1" "$2" "$h")"
  s="$(follow_state "$1" "$2" "$h")"
  case "$s" in
    running\ *) s="${s#running }"; w="the follower runs at ${s:0:8}"
       if read -r _ g c <<< "$(follow_running "$1" "$2")" && [ -n "$c" ]; then
         w="$w (for $(fmt_age "$g"); $c version$([ "$c" = 1 ] || echo s) past it)"; fi ;;
    red\ *) set -- $s; w="red at ${2:0:8} on ${3//,/, }" ;;
    green\ *) w="green at ${h:0:8}" ;;
    *) w="the follower not started"
       if ! follow_waits "$1" "$a" "$2"; then :
       elif [ "$a" = end ]; then w="$w; $(plan_regression_clause end "$2") (regression: end, Step 0)"
       else c="$(plan_regression_clause "$a" "$2")"; q="a quiet queue"; [ "$FOLLOW_QUEUE" != unread ] || q="$q, which could not be read"
         w="$w; ${c%%:*}: the whole run waits for $q, $FOLLOW_STANDING of $PLAN_REGRESSION_BACKSTOP versions standing (regression: $a, Step 0)"
       fi ;;
  esac
  [ -n "$p" ] || p=none
  printf 'newest %.8s · proven %.8s · %s\n' "$h" "$p" "$w"
}
