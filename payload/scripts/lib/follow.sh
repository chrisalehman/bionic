#!/bin/bash
# payload/scripts/lib/follow.sh — the follower: one detached whole run at a time (<record dir>/follow.lock), at the newest
# version of the working branch with no result and no whole run's proof. A run writes follow-<head>.log
# in the whole run's grammar, a run line, one `follow` event and, on green, the regression proof at the version it ran,
# never the branch's head at its end; one cut short (a signal, no admission, the follower ended) is no result, nor is a
# timed run the machine was busy in, which writes an `unmeasured` event and stays due. A timed run red on its limits alone is
# followed once, at the same version, by pairs: those limits read in turn on the last release and on this version.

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
# A whole run's names, `<FOLLOW_OWN kind>=<name>`: the writer, the shell test and the awk function are each made from
# this list, so a name is changed here alone. The runner is matched by its path or its bare name, so a
# declared `run.sh` of another folder is a file.
_FOLLOW_WHOLE="runner=tests/run.sh files=test-files project=regression-command"
_follow_name() { local p IFS=' '; for p in $_FOLLOW_WHOLE; do [ "${p%%=*}" != "$1" ] || echo "${p#*=}"; done; }   # <kind>
_follow_unit() { _follow_command "$1" "$2" && _follow_name "$FOLLOW_OWN"; }
follow_whole() { local p IFS=' '; for p in $_FOLLOW_WHOLE; do case "$1" in "${p#*=}"|"${p##*[=/]}") return 0 ;; esac; done; return 1; }
_FOLLOW_WHOLE_AWK='function follow_whole(t,   i, n, w) { n = split("'"$_FOLLOW_WHOLE"'", w, " ")
  for (i = 1; i <= n; i++) { sub(/^[^=]*=/, "", w[i]); if (w[i] == t) return 1; sub(/.*\//, "", w[i]); if (w[i] == t) return 1 }; return 0 }'

# follow_result <plan> <head> [<run log>] -> `<green|red>\t<log>\t<red files | ->`: <head>'s `follow` event, else its
# regression proof; rc 1 none, 2 unreadable. Sets FOLLOW_GOT and FOLLOW_TIMED_AT (`?`: unread).
follow_result() {
  local out
  FOLLOW_GOT="" FOLLOW_TIMED_AT='?'
  bionic_need reader.sh reader_kinds && out="$(_follow_events "${1:-}" "${2:-}" "${3:-}")" || return 2
  [ -z "$out" ] || { FOLLOW_GOT="${out#*$'\t'}"; printf '%s\n' "$FOLLOW_GOT"; return 0; }
  _follow_proof_at "$1" "$_READER_WHOLE_PROOF" "${2:-}"
}
_follow_events() {
  local rec="${3:-}"
  [ -n "$rec" ] || rec="$(line_record "$1")" || return 2
  reader_kinds "$rec" "$_READER_WHOLE_EV" -v h="$2" 'h == "*" || line_kv("head") == h {
      r = line_kv("head") "\t" line_kv("result") "\t" line_kv("log") "\t" (line_kv("red") == "" ? "-" : line_kv("red")); if (h == "*") print r }
    END { if (h != "*" && r != "") print r }'
}

# follow_floor <plan> <tree> <suite> <head> -> FOLLOW_FLOOR, the newest whole run below <head> naming <suite> no red
# (the whole command: a green one), else the plan's base at or below <head> (FOLLOW_BASE 1); rc 1 neither.
follow_floor() {
  local ev pl h f=""
  FOLLOW_FLOOR="" FOLLOW_BASE=0
  bionic_need reader.sh reader_kinds && bionic_need proof.sh proof_lines && ev="$(_follow_events "$1" '*')" && pl="$(proof_lines "$1")" || return 2
  while read -r h; do
    h="$(git -C "$2" rev-parse --verify -q "${h}^{commit}" 2>/dev/null)" && git -C "$2" merge-base --is-ancestor "$h" "$4" 2>/dev/null \
      && { [ -z "$f" ] || git -C "$2" merge-base --is-ancestor "$f" "$h" 2>/dev/null; } && f="$h"
  done <<< "$( { printf '%s\n' "$pl" | awk -v k="$_READER_WHOLE_PROOF" "$(proof_awk)"'proof_fields($0) && PROOF_KIND == k { print PROOF_HEAD "\t-\t-\t" PROOF_OWED }'
      printf '%s\n' "$ev"; } | awk -F'\t' -v s="$3" "$_FOLLOW_WHOLE_AWK$_PROOF_TEST_ID_AWK"'
      BEGIN { s = test_id(s) }
      NF { k = ($4 == "-" ? 0 : split($4, o, ",")); if ((k && follow_whole(s)) || (!k && $2 == "red")) next
        for (i = 1; i <= k; i++) if (test_id(o[i]) == s || follow_whole(o[i])) next; print $1 }')"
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

# A limit on a `timed:` line is met at its number, or, written `<` and a number, under it; a time that is no number meets none.
_FOLLOW_LIMIT_AWK='function follow_num(s) { return s ~ /^[0-9]+([.][0-9]+)?$/ }
  function follow_met(s, l,   u) { u = sub(/^</, "", l); return follow_num(s) && follow_num(l) && (u ? s + 0 < l + 0 : s + 0 <= l + 0) }'
FOLLOW_PAIRS=5
# _follow_missed <log> <red files> -> the limits a red timed run missed, comma-joined; 1 where pairs could not answer it: a
# check failed that is no limit, by the count each file ends on, or a file was cut short with limits left unread.
_follow_missed() {
  awk -v files="$2" "$_FOLLOW_LIMIT_AWK"'
    /^timed: / && NF == 4 && !follow_met($3, $4) { if ($2 !~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) bad = 1; n++; k = k "," $2 }
    /^not measured: / { bad = 1 }
    /^[^ ]+: [0-9]+\/[0-9]+ passed, [0-9]+ failed/ && $4 > 0 { red++; f += $4 }
    END { if (bad || !n || f != n || red != split(files, x, ",")) exit 1; print substr(k, 2) }' "$1"
}
# _follow_judge <limits> <rc> -> over a paired run's log on stdin, the one judge of a missed limit: a line `pair <limit> <n>
# <last release's s> <this version's s>` each whole pair, `pairs <n>`, those every limit has, then `cleared`, or `why` and why
# the red stands. A limit is cleared when, in FOLLOW_PAIRS pairs of a green run, this version's least time meets it and is no
# more than a tenth over the last release's least.
_follow_judge() {
  awk -v keys="$1" -v rc="$2" -v want="$FOLLOW_PAIRS" "$_FOLLOW_LIMIT_AWK"'
    /^timed: / && NF == 6 { if (($2, $5, $6) in s) twice[$2] = 1; s[$2, $5, $6] = $3; lim[$2, $5, $6] = $4 }
    function say(t) { why = why (why == "" ? "" : "; ") t }
    END {
      if (rc != 0) say("the run that measured it was itself red")
      m = split(keys, k, ","); least = want
      for (i = 1; i <= m; i++) {
        q = k[i]; c = 0
        for (n = 1; n <= want; n++) {
          x = s[q, "last", n]; y = s[q, "this", n]
          if (!follow_num(x) || !follow_num(y)) continue
          print "pair\t" q "\t" n "\t" x "\t" y
          if (!c || x + 0 < l + 0) { l = x; ll = lim[q, "last", n] }
          if (!c++ || y + 0 < t + 0) { t = y; tl = lim[q, "this", n] }
        }
        if (c < least) least = c
        if (c < want || q in twice) { say(q " was not read in " want " whole pairs"); continue }
        if (!follow_met(t, tl)) say(q " took " t " s at its least, " (sub(/^</, "", tl) ? "not under" : "past") " its limit of " tl " s" \
          (follow_met(l, ll) ? "" : "; the last release missed it too, at " l " s"))
        if (t * 10 > l * 11 + 1e-9) say(q " took " t " s at its least, more than a tenth over the last release\047s " l " s")
      }
      print "pairs\t" least; print (why == "" ? "cleared" : "why\t" why)
    }'
}
# _follow_again_owed <plan> <root> <F> -> 0 when F's red timed run is owed its pairs: FOLLOW_MISSED its limits, FOLLOW_FIRST
# its log, FOLLOW_REDS its files, FOLLOW_LAST the last release; else 1, FOLLOW_NOT why not; 2 unreadable.
_follow_again_owed() {
  local rec p w
  FOLLOW_NOT="their result or the last release cannot be read"
  bionic_need reader.sh reader_kinds && bionic_need worktree.sh release_base && rec="$(line_record "$1")" || return 2
  IFS=$'\037' read -r FOLLOW_REDS FOLLOW_FIRST FOLLOW_MISSED p w <<< "$(reader_kinds "$rec" proof -v h="$3" 'line_kv("kind") == "timed" && line_kv("head") == h {
    r = line_kv("owed") "\037" (line_kv("of") == "" ? line_kv("evidence") : line_kv("of")) "\037" line_kv("missed") "\037" line_kv("pairs") "\037" line_kv("why") } END { print r }')"
  [ -n "$FOLLOW_REDS" ] || return 2
  if [ -n "$p" ]; then FOLLOW_NOT="they were measured again once, in $p pairs: $w"; return 1; fi
  [ -n "$FOLLOW_MISSED" ] || { FOLLOW_NOT="they are not measured again, for a check failed that is no time limit, or a limit was left unread"; return 1; }
  release_base "$1" "$2" "$3" && FOLLOW_LAST="$RB_RELEASE" && [ -n "$FOLLOW_LAST" ] && [ "$FOLLOW_LAST" != "$3" ] || return 2
}

# follow_timed_said <plan> <root> <head> -> 0 printing how a proven <head>'s timed run holds the release, a line of lib/proof.sh
# `release_grounds`: red once no pairs are owed, else missing; 1 when it does not.
follow_timed_said() {
  local r l f lk k s
  follow_timed "$1" "$3" >/dev/null 2>&1; case "$FOLLOW_GOT" in green$'\t'*) return 1 ;; esac
  _follow_proven_at "$1" "$2" "$3" && [ -n "$FOLLOW_AT" ] && _follow_timed_owed "$2" "$FOLLOW_AT" || return 1
  IFS=$'\t' read -r r l f <<< "$(follow_timed "$1" "$FOLLOW_AT" 2>/dev/null)"
  [ "$r" != green ] || return 1
  lk="$(_follow_lock "$(line_record "$1" 2>/dev/null)")"
  k=""; ! _line_held_live "$lk" || { read -r k < "$lk/kind"; } 2>/dev/null
  if [ "$k" = timed ] || [ "$k" = pairs ]; then
    printf 'missing\ttimed\tits timed files have no green run at %.8s; the timed run runs there; ask again when it has finished\n' "$FOLLOW_AT"
  elif [ "$r" = red ]; then
    k=missing; _follow_again_owed "$1" "$2" "$FOLLOW_AT"
    case $? in
      0) FOLLOW_NOT="the limits missed, ${FOLLOW_MISSED//,/, }, are measured again once, beside the last release (${FOLLOW_LAST:0:8}), when no build task is open, no task is active and no agent that writes to this run is open; session-poker.sh measure-again asks for it then" ;;
      1) k=red ;;
    esac
    bionic_need roots.sh docs_root && s="$(awk "$_FOLLOW_LIMIT_AWK"'/^timed: / && NF == 4 && !follow_met($3, $4) { printf "%s%s took %s s, its limit %s", (n++ ? "; " : ": "), $2, $3, $4 }' \
      "$(docs_root "$2")/$FOLLOW_FIRST" 2>/dev/null)" || s=": $(bionic_unread "their seconds")"
    printf '%s\ttimed\tits timed files ran red at %.8s on %s (%s)%s; %s\n' "$k" "$FOLLOW_AT" "${f//,/, }" "$l" "$s" "$FOLLOW_NOT"
  else
    printf 'missing\ttimed\tits timed files have no run at %.8s; they run alone on a quiet machine once no build task is open, no task is active and no agent that writes to this run is open; ask again once they have run\n' "$FOLLOW_AT"
  fi
}

# follow_hold <plan> -> 0 while no agent and no task may start, 1 when starts are free: the one answer the ready list, the
# dispatch wall, the tick and the reports read. FOLLOW_HOLD is `running` from a whole or timed run's start to its result,
# or `due` once a batch stands: FOLLOW_STOOD versions, FOLLOW_BATCH the setting (at `end`, one version once no build task
# is open), or a timed run is owed, else new agents hold it for ever. FOLLOW_KIND is `whole`, `timed` or `pairs`, FOLLOW_DUE
# `_follow_due`'s answer (`-` none), FOLLOW_OPEN the agents at work it waits for, FOLLOW_ENDED those ended whose work has
# not landed, FOLLOW_PASSED those it does not wait for. It asks the rosters and git, never the queue or the load: a
# turn's end reads it. Kept for a process whose caller loaded the run's facts (lib/fill.sh).
follow_hold() {
  bionic_need fill.sh fill_facts_load && bionic_need run.sh plan_regression_at || return 1
  [ -z "${1:-}" ] || [ "$1" != "$_FILL_HOLD_PLAN" ] || return "$_FILL_HOLD"
  if [ "${1:-}" != "$_FILL_ORDER_PLAN" ]; then
    local _FILL_CURRENT_PLAN="" _FILL_CURRENT_VALUE="" _FILL_APPROVED=0 _FILL_ORDER_PLAN="" _FILL_ORDER="" _FILL_REVIEW_AT="" \
      _FILL_WHOLE="" _FILL_BUILD="" _FILL_HOLD_PLAN="" _FILL_HOLD=1 _FILL_UNREAD=""
    fill_facts_load "$1" build
  fi
  _FILL_HOLD=1; _follow_hold_read "$1" && _FILL_HOLD=0
  _FILL_HOLD_PLAN="$1"
  return "$_FILL_HOLD"
}
_follow_hold_read() {
  local root n
  FOLLOW_DUE="" FOLLOW_HOLD="" FOLLOW_KIND="" FOLLOW_STOOD="" FOLLOW_OPEN="" FOLLOW_ENDED="" FOLLOW_PASSED="" FOLLOW_BATCH="$(plan_regression_at "$1")"
  case "$FOLLOW_BATCH" in ''|no) return 1 ;; esac
  if _follow_run_lives "$1"; then FOLLOW_HOLD=running; return 0; fi
  # Before the build no run starts, so none is due.
  fill_ledger_live "$1" && root="$(fill_state_dir "$1")" && root="${root%/.bionic/tmp}" && [ -n "$root" ] && _follow_stood "$1" "$root" || return 1
  n="$FOLLOW_BATCH"
  [ "$FOLLOW_STOOD" -ge "$n" ] 2>/dev/null || [ -n "$_FILL_BUILD" ] || _FILL_BUILD="$(fill_build "$1")"
  if [ "$n" = end ]; then n=1; [ "$_FILL_BUILD" != open ] || return 1; fi
  [ "$FOLLOW_STOOD" -ge "$n" ] || [ "$_FILL_BUILD" = quiet ] || return 1
  # A batch of prose, or a project with no command, owes no run that could end the hold.
  bionic_need detach.sh detach_able && detach_able || return 1
  FOLLOW_DUE="$(_follow_due "$1" "$root")" || FOLLOW_DUE=-
  case "$FOLLOW_DUE" in
    whole\ *) [ "$FOLLOW_STOOD" -ge "$n" ] || return 1; FOLLOW_KIND=whole ;;
    timed\ *|pairs\ *) FOLLOW_KIND="${FOLLOW_DUE%% *}" ;;
    *) return 1 ;;
  esac
  FOLLOW_HOLD=due; _follow_open "$1"
}
# _follow_run_lives <plan> -> 0 while a live follower's run has no result written; a search shares the machine.
_follow_run_lives() {
  local lk k=""
  lk="$(_follow_lock "$(line_record "$1" 2>/dev/null)")" && _line_held_live "$lk" || return 1
  { read -r k < "$lk/kind"; } 2>/dev/null
  [ "$k" != search ]
}
# _follow_stood <plan> <root> -> FOLLOW_STOOD, the versions on the working branch past the newest one a whole run gave a
# result for, red as green, so a red run never holds back its fix; else past the plan's base. 1 when neither is known.
_follow_stood() {
  local IFS=$' \t\n' c r n=0 b
  bionic_need proof.sh proof_plan_base || return 1
  b="$(proof_plan_base "$1")"
  while read -r c; do
    for r in $_FILL_WHOLE; do case "$c" in "$r"*) FOLLOW_STOOD=$n; return 0 ;; esac; done
    n=$((n + 1))
  done < <(git -C "$2" rev-list --first-parent "refs/heads/$(plan_working_branch "$1")" ${b:+"^$b"} 2>/dev/null)
  [ -n "$b" ] && FOLLOW_STOOD=$n
}
# _follow_open <plan> -> FOLLOW_OPEN and FOLLOW_ENDED, each agent that writes to this run (`fill_takes_room`) and any
# session's roster holds open: a reader, or an agent of another run, changes no version, and the load it makes is
# `gate_idle`'s to judge. A roster that cannot be read counts as one at work. FOLLOW_PASSED, `<name> on <event>` each: ended
# with its contract met, its landing waiting on its walk's proof or a whole run's (`units_state`), which moves no version, so
# the run it would hold may be the one that brings the proof.
_follow_open() {
  local d s f r e t o="" w="" re
  FOLLOW_OPEN="the rosters (cannot be read)" FOLLOW_ENDED="" FOLLOW_PASSED=""
  bionic_need roster.sh roster_open_names && bionic_need fill.sh fill_roster_holds || return 0
  d="$(fill_state_dir "$1")"
  for f in "$d"/roster-*.state; do
    { [ ! -e "$f" ] && [ ! -L "$f" ]; } || { [ -f "$f" ] && [ ! -L "$f" ] && [ -r "$f" ]; } || o="$o, ${f##*/} (cannot be read)"
  done
  while IFS=$'\t' read -r s f r e t _; do
    [ -n "$f" ] || continue
    re=$'\n'"$r"$'\t[^\t]*\t(walk|test)\t'
    if [ "$e" = MET ] && [[ $'\n'"$(units_rows "$1")" =~ $re ]]; then
      s="$(units_state "$1" "$r")"
      case "$s" in *" walk proof"|*" proven") FOLLOW_PASSED="$FOLLOW_PASSED${FOLLOW_PASSED:+, }$f on ${s#* }"; continue ;; esac
    fi
    fill_takes_room "$1" "$r" "$t" || continue
    if [ "$e" = - ]; then o="$o, $f"; else w="$w, $f"; fi
  done < <(fill_plan_holds "$1" 2>/dev/null)
  FOLLOW_OPEN="${o#, }" FOLLOW_ENDED="${w#, }"
}
# follow_rows <plan> [<task>] -> FOLLOW_ROWS, the names any session's roster holds open for this run, one `<sid> TAB <name>
# TAB <task>` each, `-` for a name bound to no task, readers too, and FOLLOW_WRITERS, those at work that take a writer's
# place (`fill_takes_room`), and FOLLOW_LEFT, those that have ended; less <task>'s own.
follow_rows() {
  local s n r e t b id ids=""
  FOLLOW_ROWS="" FOLLOW_WRITERS="" FOLLOW_LEFT=""
  bionic_need fill.sh fill_roster_holds || return 0
  while IFS=$'\t' read -r s n r e t b; do
    [ -n "$n" ] || continue
    [ -z "${2:-}" ] || ! fill_row_launched "$2" "$r" || continue
    if [ -z "$b" ]; then
      [ -n "$ids" ] || ids="$(units_rows "$1" 2>/dev/null)"$'\n'
      while IFS=$'\t' read -r id _; do ! fill_row_launched "$id" "$n" || { b="$id"; break; }; done <<< "$ids"
    fi
    FOLLOW_ROWS="$FOLLOW_ROWS$s"$'\t'"$n"$'\t'"${b:--}"$'\n'
    ! fill_takes_room "$1" "$b" "$t" || case "$e" in -) FOLLOW_WRITERS="$FOLLOW_WRITERS${FOLLOW_WRITERS:+, }$n" ;; *) FOLLOW_LEFT="$FOLLOW_LEFT${FOLLOW_LEFT:+, }$n" ;; esac
  done < <(fill_plan_holds "$1")
}
# follow_places <plan> -> 0 with FOLLOW_FREE, the places left in the batch, and FOLLOW_TAKEN, the open tasks that hold
# one, of FOLLOW_ROWS; 1 where nothing counts them: `regression: end` or `no`, no build yet, or a run that holds every
# start. An open writer's task holds one until its landing is on the roster, ended or not: its version is still to come.
follow_places() {
  local s n r e done="" w t=0
  FOLLOW_FREE="" FOLLOW_TAKEN=""
  ! follow_hold "$1" || return 1
  case "$FOLLOW_BATCH:$FOLLOW_STOOD" in :*|*:|*[!0-9:]*) return 1 ;; esac
  while IFS=$'\t' read -r s _; do
    case "$s" in ''|"$done") continue ;; esac
    done="$s"
    w=$'\n'"$(while IFS=$'\t' read -r r n _; do [ "$r" != "$s" ] || printf '%s\n' "$n"; done <<< "$FOLLOW_ROWS" \
      | fill_writers_open "$(fill_state_dir "$1")/roster-$s.state")"$'\n'
    while IFS=$'\t' read -r e n r; do
      [ "$e" = "$s" ] && [ "$r" != - ] || continue
      case "$w" in *$'\n'"$n"$'\n'*) ;; *) continue ;; esac
      case ", $FOLLOW_TAKEN, " in *", $r, "*) continue ;; esac
      FOLLOW_TAKEN="$FOLLOW_TAKEN${FOLLOW_TAKEN:+, }$r"; t=$((t + 1))
    done <<< "$FOLLOW_ROWS"
  done <<< "$FOLLOW_ROWS"
  # Versions that owe no whole run (prose alone, no command to run) hold no place: no result would give one back.
  if [ $((FOLLOW_STOOD + t)) -ge "$FOLLOW_BATCH" ]; then
    [ -n "$FOLLOW_DUE" ] || { s="$(fill_state_dir "$1")"; bionic_need detach.sh detach_able && detach_able && FOLLOW_DUE="$(_follow_due "$1" "${s%/.bionic/tmp}")"; } || FOLLOW_DUE=-
    case "$FOLLOW_DUE" in whole\ *) ;; *) FOLLOW_STOOD=0 ;; esac
  fi
  FOLLOW_FREE=$((FOLLOW_BATCH - FOLLOW_STOOD - t)); [ "$FOLLOW_FREE" -ge 0 ] || FOLLOW_FREE=0
}
# follow_places_said -> why follow_places left none, in words.
follow_places_said() {
  local v="versions stand"; [ "$FOLLOW_STOOD" != 1 ] || v="version stands"
  printf "the batch's %s places are taken: %s %s unproven and these tasks are open: %s; one more task starts once a whole run has its result\n" \
    "$FOLLOW_BATCH" "$FOLLOW_STOOD" "$v" "${FOLLOW_TAKEN:-none}"
}
follow_hold_said() {
  local s=s v=stand
  if [ "$FOLLOW_HOLD" = running ]; then _follow_running "$1" held; echo; return 0; fi
  [ "$FOLLOW_STOOD" != 1 ] || { s=""; v=stands; }
  if [ "$FOLLOW_KIND" = timed ]; then printf 'a timed run is due: the proven version has none; '
  elif [ "$FOLLOW_KIND" = pairs ]; then printf 'a run of pairs is due: the proven version missed a time limit, measured again beside the last release; '
  else printf 'a whole run is due: %s merge%s %s unproven; ' "$FOLLOW_STOOD" "$s" "$v"; fi
  [ -z "$FOLLOW_PASSED" ] || printf 'ended, holding nothing: %s; ' "$FOLLOW_PASSED"
  if [ -n "$FOLLOW_ENDED" ]; then
    printf 'it starts once %sthe work of these, which have ended, has landed or their rows are closed: %s\n' \
      "${FOLLOW_OPEN:+these agents have ended: $FOLLOW_OPEN; and }" "$FOLLOW_ENDED"
  elif [ -n "$FOLLOW_OPEN" ]; then printf 'it starts once these agents have ended: %s\n' "$FOLLOW_OPEN"
  else printf 'no %sagent that writes to this run is open, and it starts once the machine is quiet\n' "${FOLLOW_PASSED:+other }"; fi
}

# _follow_due <plan> <root> -> `whole <head>` when the newest version is unproven; else `timed <F>` when it is proven at F,
# the build is quiet and F owes a timed run with no result; else `pairs <F>` when that run is red and owed its pairs; 1 when none
# is owed.
_follow_due() {
  local h rc t w k=timed
  bionic_need run.sh plan_regression_at && w="$(plan_regression_at "$1")" && [ "$w" != no ] \
    && bionic_need proof.sh proof_branch_head || return 1
  h="$(proof_branch_head "$1" "$2")" && [ -n "$h" ] || return 1
  _follow_command "$2" "$h" || return 1
  follow_result "$1" "$h" "$(_wt_proofs_path "$2" "$1")" >/dev/null; rc=$?
  case "$rc" in
    0) case "$FOLLOW_GOT" in green$'\t'*) FOLLOW_AT="$h" ;; *) _follow_proven_at "$1" "$2" "$h" || return 1 ;; esac ;;
    1) _follow_proven_at "$1" "$2" "$h" || { printf 'whole %s' "$h"; return 0; }
       [ -n "$FOLLOW_AT" ] || return 1
       [ "$FOLLOW_AT" = "$h" ] || FOLLOW_TIMED_AT='?' ;;
    *) return 1 ;;
  esac
  t="$FOLLOW_TIMED_AT"
  if [ "$t" = '?' ]; then t="$(follow_timed "$1" "$FOLLOW_AT")"; [ "$?" != 2 ] || return 1; fi
  case "$t" in '') ;; red$'\t'*) k=pairs ;; *) return 1 ;; esac
  bionic_need gate.sh gate_build_open && ! gate_build_open "$1" active || return 1
  _follow_timed_owed "$2" "$FOLLOW_AT" || return 1
  [ "$k" = timed ] || _follow_again_owed "$1" "$2" "$FOLLOW_AT" || return 1
  printf '%s %s' "$k" "$FOLLOW_AT"
}

# _follow_clear <plan> <run log> <head> -> 0 when the due run may start: it holds starts (follow_hold), or
# no task can start and at `end` no build task is open; `_follow_open` finds no agent; and the machine is quiet.
# FOLLOW_WAITS names the version that waits for a quiet machine alone, FOLLOW_BUSY what the machine runs from the second
# look in a row that found it busy: one reading may miss by a hair. The first look is remembered in the follower's own words.
_follow_clear() {
  local w l="" at="follow: $3 waits for a quiet machine"
  if ! follow_hold "$1"; then
    fill_ledger_live "$1" && { [ "$FOLLOW_BATCH" != end ] || ! gate_build_open "$1"; } \
      && [ -z "$(fill_ready_tagged "$1" 2>/dev/null | grep '[wr]$')" ] || return 1
    _follow_open "$1"
  fi
  [ -z "$FOLLOW_OPEN$FOLLOW_ENDED" ] || return 1
  gate_idle && return 0
  FOLLOW_WAITS="$3"; w="$(_follow_words "$2")"
  l="$(tail -n 1 "$w" 2>/dev/null)"
  if [ "$l" = "$at" ]; then FOLLOW_BUSY="$GATE_BUSY"; else mkdir -p "${w%/*}" && printf '%s\n' "$at" >> "$w"; fi 2>/dev/null
  return 1
}

# follow_ensure <plan> -> 0 when a follower started (DETACH_PID, FOLLOW_HEAD); 1 when none was owed or none could start.
# A gate admission, an agent's name or a check's restart mark the caller holds is not handed on.
follow_ensure() {
  local plan="${1:-}" rec root w k
  FOLLOW_HEAD="" FOLLOW_WAITS="" FOLLOW_BUSY=""
  root="$(_line_root "$plan")" && rec="$(_wt_proofs_path "$root" "$plan")" || return 1
  _line_held_live "$(_follow_lock "$rec")" && return 1
  [ "$plan" != "${_FILL_HOLD_PLAN:-}" ] || FOLLOW_HEAD="$FOLLOW_DUE"
  [ -n "$FOLLOW_HEAD" ] || FOLLOW_HEAD="$(_follow_due "$plan" "$root")" || FOLLOW_HEAD=-
  [ "$FOLLOW_HEAD" != - ] || { FOLLOW_HEAD=""; return 1; }
  k="${FOLLOW_HEAD%% *}"; FOLLOW_HEAD="${FOLLOW_HEAD#* }"
  _follow_clear "$plan" "$rec" "$FOLLOW_HEAD" || { FOLLOW_HEAD=""; FOLLOW_KIND="$k"; return 1; }
  bionic_need detach.sh detach_start && detach_able || return 1
  w="$(_follow_words "$rec")"
  mkdir -p "${w%/*}" 2>/dev/null && : >> "$w" || return 1
  detach_start "$w" /usr/bin/env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u _LINE_CARRIED \
    /bin/bash -c '. "$1" && follow_run "$2"' follow "$_FOLLOW_LIB_DIR/follow.sh" "$plan"
}

# follow_again <plan> -> 0 with the pairs the newest proven version is owed started, said; else 1, printing why none were.
follow_again() {
  local root h
  root="$(_line_root "$1")" && h="$(line_head "$1")" || return 1
  case "$(_follow_due "$1" "$root")" in
    pairs\ *)
      if follow_ensure "$1"; then
        printf 'the limits missed at %.8s are read %s times there and on the last release, in turn; the red is cleared or stands by them\n' "$FOLLOW_HEAD" "$FOLLOW_PAIRS"
        return 0
      fi
      follow_hold "$1"; follow_hold_said "$1" ;;
    *) h="$(follow_timed_said "$1" "$root" "$h")" || h='no timed run is red at the newest proven version'
      printf '%s\n' "${h##*$'\t'}" ;;
  esac
  return 1
}

# follow_run <plan> -> one version run and recorded; 0 when it ran or none was owed, 1 refused or unwritten.
follow_run() {
  local plan="${1:-}" rec root lk h rc k
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" || return 1
  cd "$root" || return 1
  lk="$(_follow_lock "$rec")"
  _line_me
  _line_take "$lk" follow || return 0
  _FOLLOW_HELD="$lk"; _FOLLOW_LT=""; _FOLLOW_GATE=""; _FOLLOW_RUN=""
  trap '_follow_drop' EXIT
  trap 'exit 143' TERM
  h="$(_follow_due "$plan" "$root")" || { printf 'follow: nothing owed\n'; return 0; }
  k="${h%% *}"; h="${h#* }"
  printf '%s\n' "$h" > "$lk/head"
  printf '%s\n' "$k" > "$lk/kind"
  printf 'follow %s %s\n' "$k" "$h"
  FOLLOW_RED=""; _follow_one "$plan" "$rec" "$root" "$h" "$k"; rc=$?
  printf 'followed %s rc=%s\n' "$h" "$rc"
  # The result is written, so starts are free: the search for a red's merge shares the machine.
  printf 'search\n' > "$lk/kind"
  [ -z "$FOLLOW_RED" ] || follow_breaks "$plan" "$root" "$h" "$FOLLOW_RED" "$FOLLOW_LOG"
  _follow_drop
  trap - EXIT TERM
  # A run refused would be refused again at once: the next tick asks for it.
  [ "$rc" = 0 ] && follow_ensure "$plan" && printf 'follow: the branch moved on; pid %s follows %s\n' "$DETACH_PID" "$FOLLOW_HEAD"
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
  [ -z "$_FOLLOW_HELD" ] || _line_lock_drop "$_FOLLOW_HELD"
  _FOLLOW_GATE=""; _FOLLOW_LT=""; _FOLLOW_HELD=""
}

# _follow_one <plan> <run log> <root> <head> [timed|pairs] -> the version run in a landing tree and its result written.
# A timed proof gains `missed=` the limits of a red that pairs can answer; the pairs' own, `of=` the first red's log, `pairs=` how
# many were whole and, where the red stands, `why=`. Each whole pair is a `measured` event.
_follow_one() {
  local plan="$1" rec="$2" root="$3" h="$4" k="${5:-whole}" cmd docs rel log tmp note dirty rc at sha red="" res why words=() with=() key n last this
  _follow_command "$root" "$h" || return 1
  cmd="$FOLLOW_CMD"
  bionic_need roots.sh docs_root && bionic_need proof.sh proof_event && bionic_need gate.sh gate_ask_here || return 1
  docs="$(cd "$(docs_root "$root")" 2>/dev/null && pwd -P)" || return 1
  case "$k" in
    timed) words=(--timed) ;;
    pairs) _follow_again_owed "$plan" "$root" "$h" || return 1
           # shellcheck disable=SC2206  # a limit's name holds no blank
           words=(--timed --pairs "$FOLLOW_LAST" ${FOLLOW_MISSED//,/ }) ;;
  esac
  [ "$k" = whole ] || cmd="tests/run.sh ${words[*]}"
  case "${rec%/*}" in "$docs"/record/?*) rel="${rec%/*}"; rel="record/${rel#"$docs"/record/}/${k/whole/follow}-${h}.log" ;; *) return 1 ;; esac
  log="$docs/$rel"
  _FOLLOW_LT="$(landing_tree_take "$root")" || { _FOLLOW_LT=""; return 1; }
  landing_tree_point "$_FOLLOW_LT" "$h" || return 1
  dirty="$(_wt_piece_dirt "$_FOLLOW_LT" | awk 'END { print NR + 0 }')"
  tmp="$(mktemp "${TMPDIR:-/tmp}/bionic-follow.XXXXXX")" && note="$tmp.note" || return 1
  rm -f "${log%.log}.sec"
  _follow_exec "$_FOLLOW_LT" "$k" "$tmp" "$note" "${log%.log}.sec" "$root" "$h" ${words[@]+"${words[@]}"} || { rm -f "$tmp"; return 1; }
  rc="$FOLLOW_RC"
  [ -s "${log%.log}.sec" ] || rm -f "${log%.log}.sec"
  cd "$root" || return 1
  landing_tree_free "$_FOLLOW_LT"; _FOLLOW_LT=""
  why="$(sed -n 's/^tests\/run\.sh: not measured: //p' "$note" 2>/dev/null | paste -sd';' -)"
  if [ -n "$why" ]; then rel="${rel%/*}/unmeasured-$h.log"; log="$docs/$rel"
  elif [ -s "$note" ]; then rm -f "$tmp" "$note"; printf 'follow: the gate admitted no file at %s; no result\n' "$h"; return 0; fi
  rm -f "$note"
  mkdir -p "${log%/*}" 2>/dev/null \
    && { printf 'head=%s dirty=%s\ncommand: %s\n' "$h" "$dirty" "$cmd"; awk '{ print }' "$tmp"; printf 'rc=%s\n' "$rc"; } > "$log" \
    || { rm -f "$tmp"; return 1; }
  rm -f "$tmp"
  if [ -n "$why" ]; then
    printf 'follow: the timed run at %s was not measured; no result: %s\n' "$h" "$why"
    line_event "$plan" unmeasured "head=$h" "why=$why" "log=$rel"
    return 1   # the next tick asks again
  fi
  if [ "$k" != whole ]; then
    [ "$rc" -le 128 ] || { printf 'follow: the timed run at %s ended on a signal (rc %s); no result\n' "$h" "$rc"; return 0; }
    if [ "$k" = pairs ]; then
      # The red stands unless the judge says it is cleared.
      with=("of=$FOLLOW_FIRST"); red="$FOLLOW_REDS"
      while IFS=$'\t' read -r res key n last this; do
        case "$res" in
          pair) line_event "$plan" measured kind=pair "head=$h" "last=$FOLLOW_LAST" "key=$key" "n=$n" "last_s=$last" "this_s=$this" || return 1 ;;
          cleared) red="" ;;
          *) with+=("$res=$key") ;;
        esac
      done <<< "$(_follow_judge "$FOLLOW_MISSED" "$rc" < "$log")"
    elif [ "$rc" != 0 ]; then
      red="$(_follow_red "$log" "$root" "$h")"
      ! key="$(_follow_missed "$log" "$red")" || with=("missed=$key")
    fi
    proof_event "$plan" kind=timed "head=$h" "evidence=$rel" "rc=$rc" ${red:+"owed=$red"} ${with[@]+"${with[@]}"}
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
  # The files at a time are the runner's own word; a project's own command may say none.
  n="$(sed -n 's/^Wall: .* · width \([0-9][0-9]*\) · .*/\1/p' "$log" | tail -n 1)"
  line_event "$plan" follow "head=$h" "result=$res" "log=$rel" ${red:+"red=$red"} "secs=$FOLLOW_SECS" ${n:+"width=$n"} && FOLLOW_RED="$red" FOLLOW_LOG="$log"
}

# _follow_red <log> <root> <head> -> the files a red log names, a bare name as the one file it names there; else the
# whole command.
_follow_red() {
  local r="" s p
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    case "$s" in */*) ;; *) ! p="$(_line_suite_at "$2" "$3" "$s")" || s="$p" ;; esac
    r="$r${r:+,}$s"
  done <<< "$(proof_floor_owed "$1" | tr ',' '\n')"
  [ -n "$r" ] || r="$(_follow_unit "$2" "$3")"
  printf '%s\n' "$r"
}

# _follow_alone <root> <head> <file> -> 0 when <file> is a suite, or a declared file, at <head>.
_follow_alone() {
  { case "${3##*/}" in *.test.sh) git -C "$1" ls-tree -r --name-only "$2" 2>/dev/null ;; *) _follow_listed "$1" "$2" ;; esac; } \
    | awk -v s="${3#./}" '$0 == s || substr($0, length($0) - length(s)) == "/" s { f = 1 } END { exit !f }'
}
# _follow_listed <root> <head> -> each file at <head> a blank-split pattern of `test-files:` names, one at the top as
# `./<name>`, since a log's bare name is a file in tests/.
_follow_listed() {
  local f p ps
  bionic_need roots.sh test_files && ps="$(test_files "$1")" && [ -n "$ps" ] || return 0
  git -C "$1" ls-tree -r --name-only "$2" 2>/dev/null | while IFS= read -r f; do
    set -f; for p in $ps; do case "$f" in $p) case "$f" in */*) ;; *) f="./$f" ;; esac; printf '%s\n' "$f"; break ;; esac; done
  done
}
# _follow_files <root> <head> -> each declared file run once by booked.sh under the run's admission, gate_width at once;
# a row each, then `Gating:` and `Failed:`. rc 1 red.
_follow_files() {
  local d f rc n=0 p=0 red=""
  bionic_need proof.sh proof_test_id && _follow_command "$1" "$2" && d="$(mktemp -d "${TMPDIR:-/tmp}/bionic-files.XXXXXX")" || return 1
  _follow_listed "$1" "$2" > "$d/files"
  [ -s "$d/files" ] || { printf 'no file at %.8s matches test-files: %s\n' "$2" "$(test_files "$1")"; rm -rf "$d"; return 1; }
  awk "$_PROOF_TEST_ID_AWK"'{ print test_id($0) }' "$d/files" > "$d/names"
  awk '{ print NR }' "$d/files" | FOLLOW_DIR="$d" FOLLOW_CMD="$FOLLOW_CMD" FOLLOW_BOOKED="${_FOLLOW_LIB_DIR%/*}/booked.sh" \
    xargs -P "$(gate_width)" -n1 bash -c 'f="$(sed -n "$1p" "$FOLLOW_DIR/files")"
      bash "$FOLLOW_BOOKED" --stamp-dir . --suites "$(sed -n "$1p" "$FOLLOW_DIR/names")" -- "$FOLLOW_CMD $(printf %q "${f#./}")" > "$FOLLOW_DIR/$1.out" 2>&1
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
# finding its merge would take is said, not started. A declared debt is written as one.
follow_breaks() {
  local plan="$1" h="$3" s u k c r l g w debts found="" m t owed seen="," us="" out=""
  bionic_need proof.sh proof_debts || return 1
  debts=" $(proof_debts "$plan" "$2" 2>/dev/null | awk -F'\t' "$_PROOF_TEST_ID_AWK"'{ printf "%s ", test_id($2) }')"
  owed="$(follow_owed "$plan" "" debt 2>/dev/null | awk -F'|' "$_LINE_FIELDS_AWK"'{ k = split(line_kv("test"), o, ","); m = line_kv("merge"); w = line_kv("why")
    for (i = 1; i <= k; i++) print o[i] "\t" (m == "" ? "-" : m) "\t" (w == "" ? "-" : w) }')"
  for s in ${4//,/ }; do
    case "$debts" in *" $s "*) out="$out$s debt"$'\n'; continue ;; esac
    u="$s"; follow_whole "$s" || _follow_alone "$2" "$h" "$s" || u="$(_follow_unit "$2" "$h")" || u="$(_follow_name runner)"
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

# _follow_exec <tree> <whole|timed|pairs> <out> <note> <seconds> <root> <head> [<a timed run's words>] -> FOLLOW_RC, and
# FOLLOW_SECS from its admission to its end; 1 refused.
_follow_exec() {
  local unenv=(-u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR)
  cd "$1" || return 1
  [ "$2" != whole ] || _follow_ask || { printf 'follow: the queue did not admit the whole run at %s; no result\n' "$7"; return 1; }
  FOLLOW_SECS=$SECONDS
  set -m
  {
  if [ "$2" != whole ]; then
    ( BIONIC_NOT_ADMITTED="$4" BIONIC_TEST_TIMING="$5" exec env "${unenv[@]}" bash tests/run.sh "${@:8}" ) </dev/null > "$3" 2>&1
  elif [ "$FOLLOW_OWN" = files ]; then
    ( BIONIC_NOT_ADMITTED="$4" exec env "${unenv[@]}" bash -c '. "$1" && _follow_files "$2" "$3"' _ "$_FOLLOW_LIB_DIR/follow.sh" "$6" "$7" ) \
      </dev/null > "$3" 2>&1
  elif [ "$FOLLOW_OWN" = project ]; then
    ( set -f
      # shellcheck disable=SC2086  # the command splits on blanks, as regression-run's does
      BIONIC_NOT_ADMITTED="$4" exec env "${unenv[@]}" $FOLLOW_CMD ) </dev/null > "$3" 2>&1
  else
    ( BIONIC_NOT_ADMITTED="$4" BIONIC_TEST_TIMING="$5" exec env "${unenv[@]}" bash tests/run.sh ) </dev/null > "$3" 2>&1
  fi
  } &
  _FOLLOW_RUN=$!
  set +m
  wait "$_FOLLOW_RUN"; FOLLOW_RC=$?; _FOLLOW_RUN=""; FOLLOW_SECS=$((SECONDS - FOLLOW_SECS))
  [ -z "$_FOLLOW_GATE" ] || { gate_end "$_FOLLOW_GATE" "$FOLLOW_RC" >/dev/null 2>&1; unset BIONIC_GATE_ADMIT; }
  _FOLLOW_GATE=""
}

# _follow_ask -> 0 with the run admitted alone: _FOLLOW_GATE, and BIONIC_GATE_ADMIT, which each file runs under; 1 not
# admitted, the gate's words said. Asked once, from this shell, whose `times` gate_end reads.
_follow_ask() {
  gate_ask_here bionic-follow-gate whole follow || return 1
  _FOLLOW_GATE="$GATE_ASK_ID"; export BIONIC_GATE_ADMIT="$GATE_ASK_ID"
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

# follow_proven <plan> <root> <head> -> <head> when proven, else the newest whole run below it that owes no red
# (lib/proof.sh `_proof_whole_runs`, the one list of them); else nothing.
follow_proven() {
  local p o
  _follow_proven_at "$1" "$2" "$3" && { printf '%s\n' "$3"; return 0; }
  bionic_need proof.sh _proof_whole_runs || return 0
  while IFS=$'\t' read -r p o; do
    [ "$o" = - ] || continue
    p="$(git -C "$2" rev-parse --verify -q "${p}^{commit}" 2>/dev/null)" && git -C "$2" merge-base --is-ancestor "$p" "$3" 2>/dev/null \
      && { printf '%s\n' "$p"; return 0; }
  done <<< "$(_proof_whole_runs "$1" 2>/dev/null)"
}

# _follow_queued <lock> -> 0 until the run is let in. Only a whole run asks the queue, having named its version; a
# request older than the lock is another's.
_follow_queued() {
  local h="" k="" me="" f
  { read -r h < "$1/head"; } 2>/dev/null
  [ -n "$h" ] || return 0
  { read -r k < "$1/kind"; } 2>/dev/null
  [ "$k" = whole ] || return 1
  { read -r me < "$1/holder"; } 2>/dev/null
  bionic_need gate.sh gate_dir || return 0
  for f in "$(gate_dir)"/requests/[0-9]*; do
    [ "$f" -ot "$1/holder" ] || ! _gate_read "$f" || [ "$_R_holder" != "$me" ] || [ -z "$_R_admitted" ] || return 1
  done
}
_follow_running() {
  local lk h="" t s=runs m='has the machine'
  lk="$(_follow_lock "$(line_record "$1" 2>/dev/null)")"
  ! _follow_queued "$lk" || { s='is queued'; m='waits in the queue'; }
  [ -z "${2:-}" ] || printf 'a whole run %s: ' "$m"
  { read -r h < "$lk/head"; } 2>/dev/null
  printf 'the follower %s at %.8s' "$s" "${h:--}"
  if [ -n "$h" ] && bionic_need time.sh file_mtime && bionic_need observe.sh fmt_age && t="$(file_mtime "$lk/head")"; then
    printf ' (for %s)' "$(fmt_age "$(( $(time_now) - t ))")"
  fi
}

# follow_said <plan> <root> -> one line: the newest version, the newest proven one and the follower's state.
follow_said() {
  local h p s w a
  bionic_need run.sh plan_regression_clause || return 1
  h="$(line_head "$1" 2>/dev/null)" || h=""
  [ -n "$h" ] || { printf 'unverified: the working branch has no head\n'; return 0; }
  a="$(plan_regression_at "$1")"
  if [ "$a" = no ]; then printf 'newest %.8s · no follower: %s (regression: no, Step 0)\n' "$h" "$(plan_regression_clause no "$2")"; return 0; fi
  p="$(follow_proven "$1" "$2" "$h")"
  s="$(follow_state "$1" "$2" "$h")"
  case "$s" in
    running\ *) if follow_hold "$1"; then w="$(follow_hold_said "$1")"; else w="$(_follow_running "$1")"; fi ;;
    red\ *) set -- $s; w="red at ${2:0:8} on ${3//,/, }" ;;
    green\ *) w="green at ${h:0:8}" ;;
    *) w="the follower not started"
       if follow_hold "$1"; then w="$w; $(follow_hold_said "$1")"
       elif gate_build_open "$1"; then
         if [ "$a" = end ]; then w="$w; $(plan_regression_clause end "$2") (regression: end, Step 0)"
         elif [ "${FOLLOW_STOOD:-0}" != 0 ]; then w="$w; $FOLLOW_STOOD of the $a merges of a batch stand unproven"; fi
       fi ;;
  esac
  [ -n "$p" ] || p=none
  printf 'newest %.8s · proven %.8s · %s\n' "$h" "$p" "$w"
}
