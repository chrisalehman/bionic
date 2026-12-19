#!/bin/bash
# payload/scripts/lib/follow.sh — the follower: one detached run of the project's whole test command at the newest
# version of the working branch that has no result and no whole run's proof, in a landing tree, once per version.
# One follower lives at a time (<record dir>/follow.lock). The command is `regression-command:`, else that version's
# tests/run.sh. Each run writes follow-<head>.log in the whole run's grammar, a run line, one `follow` event and, on
# green, the regression proof at the version it ran, never the branch's head when it ended. A run cut short (a signal,
# no admission, the follower ended) is no result. On red each failing file's break is named in a break event.
# Once the build is quiet and the newest version proven at F, F's `tests/run.sh --timed` runs once: timed-<F>.log, proof
# kind=timed at F.

case "${BASH_SOURCE[0]}" in */*) _FOLLOW_LIB_DIR="$(cd "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)" ;; *) _FOLLOW_LIB_DIR="$(pwd -P)" ;; esac
# shellcheck source=/dev/null
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need line.sh line_event

_follow_lock() { printf '%s/follow.lock' "${1%/*}"; }       # <run log> -> the follower's lock
_follow_words() { printf '%s/line/follow.log' "${1%/*}"; }  # <run log> -> the follower process's own words

# _follow_command <root> <commit> -> 0 with FOLLOW_CMD the command that proves <commit> and FOLLOW_OWN `project` for
# the project's own command or `runner` for that version's tests/run.sh; 1 when there is none.
_follow_command() {
  FOLLOW_CMD=""; FOLLOW_OWN=""
  bionic_need roots.sh config_value || return 1
  FOLLOW_CMD="$(config_value "$1" regression-command "")"
  if [ -n "$FOLLOW_CMD" ]; then FOLLOW_OWN=project; return 0; fi
  git -C "$1" cat-file -e "${2}:tests/run.sh" 2>/dev/null || return 1
  FOLLOW_OWN=runner; FOLLOW_CMD=tests/run.sh
}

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

# follow_floor <plan> <tree> <suite> <head> -> the newest whole run below <head> whose result names <suite> no red.
follow_floor() {
  local ev pl h f=""
  bionic_need proof.sh proof_lines && ev="$(_follow_events "$1" '*')" && pl="$(proof_lines "$1")" || return 2
  while read -r h; do
    h="$(git -C "$2" rev-parse --verify -q "${h}^{commit}" 2>/dev/null)" && git -C "$2" merge-base --is-ancestor "$h" "$4" 2>/dev/null \
      && { [ -z "$f" ] || git -C "$2" merge-base --is-ancestor "$f" "$h" 2>/dev/null; } && f="$h"
  done <<< "$( { printf '%s\n' "$pl" | awk "$(proof_awk)"'proof_fields($0) && PROOF_KIND == "regression" { print PROOF_HEAD "\t-\t-\t" PROOF_OWED }'
      printf '%s\n' "$ev"; } | awk -F'\t' -v s="${3##*/}" '
      NF { k = split($4, o, ","); for (i = 1; i <= k; i++) { sub(/.*\//, "", o[i]); if (o[i] == s) next }; print $1 }')"
  [ -n "$f" ] || return 1
  printf '%s\n' "$f"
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

# follow_timed_said <plan> <root> <head> -> 0 printing why a proven <head>'s timed run holds the release; 1 when it does not.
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

# follow_waits <plan> <regression> -> 0 when the setting is `end` and a build task is open.
follow_waits() { [ "$2" = end ] && bionic_need gate.sh gate_build_open && gate_build_open "$1"; }

# _follow_due <plan> <root> -> `whole <head>` when the newest version is unproven; else `timed <F>` when it is proven at F,
# the build is quiet and F owes a timed run with no result; 1 when none is owed or it waits.
_follow_due() {
  local h rc t w
  bionic_need run.sh plan_regression_at && w="$(plan_regression_at "$1")" && [ "$w" != no ] \
    && bionic_need proof.sh proof_branch_head || return 1
  ! follow_waits "$1" "$w" || return 1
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
  local plan="${1:-}" rec root w
  FOLLOW_HEAD=""
  root="$(_line_root "$plan")" && rec="$(_wt_proofs_path "$root" "$plan")" || return 1
  _line_held_live "$(_follow_lock "$rec")" && return 1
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
  [ -z "$FOLLOW_RED" ] || follow_breaks "$plan" "$root" "$h" "$FOLLOW_RED" "$FOLLOW_LOG"
  _follow_drop
  trap - EXIT TERM
  follow_ensure "$plan" && printf 'follow: the branch moved on; pid %s follows %s\n' "$DETACH_PID" "$FOLLOW_HEAD"
  return "$rc"
}
# The suite is a background job under job control: a process group of its own, which one TERM ends whole.
_follow_end_run() {
  local i=0
  [ -n "$_FOLLOW_RUN" ] || return 0
  kill -TERM -- "-$_FOLLOW_RUN" 2>/dev/null
  while kill -0 -- "-$_FOLLOW_RUN" 2>/dev/null && [ "$((i += 1))" -lt 30 ]; do sleep 0.1; done
  kill -KILL -- "-$_FOLLOW_RUN" 2>/dev/null; _FOLLOW_RUN=""
}
_follow_drop() {
  _follow_end_run
  [ -z "$_FOLLOW_GATE" ] || gate_end "$_FOLLOW_GATE" 1 >/dev/null 2>&1 || :
  [ -z "$_FOLLOW_LT" ] || landing_tree_free "$_FOLLOW_LT"
  [ -z "$_FOLLOW_HELD" ] || _line_lock_drop "$_FOLLOW_HELD"
  _FOLLOW_GATE=""; _FOLLOW_LT=""; _FOLLOW_HELD=""
}

# _follow_one <plan> <run log> <root> <head> [timed] -> the version run in a landing tree and its result written.
_follow_one() {
  local plan="$1" rec="$2" root="$3" h="$4" k="${5:-whole}" cmd docs rel log tmp note dirty rc at sha red="" res
  local unenv=(-u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR)
  _follow_command "$root" "$h" || return 1
  cmd="$FOLLOW_CMD"
  bionic_need roots.sh docs_root && bionic_need proof.sh proof_event && bionic_need gate.sh gate_ask_here || return 1
  docs="$(cd "$(docs_root "$root")" 2>/dev/null && pwd -P)" || return 1
  [ "$k" != timed ] || cmd="tests/run.sh --timed"
  case "${rec%/*}" in "$docs"/record/?*) rel="${rec%/*}"; rel="record/${rel#"$docs"/record/}/$([ "$k" = timed ] && echo timed || echo follow)-${h}.log" ;; *) return 1 ;; esac
  log="$docs/$rel"
  _FOLLOW_LT="$(landing_tree_take "$root")" || { _FOLLOW_LT=""; return 1; }
  landing_tree_point "$_FOLLOW_LT" "$h" || return 1
  cd "$_FOLLOW_LT" || return 1
  dirty="$(_wt_piece_dirt "$_FOLLOW_LT" | awk 'END { print NR + 0 }')"
  if [ "$k" != timed ] && { [ "$FOLLOW_OWN" = project ] || ! /usr/bin/grep -q BIONIC_TEST_FOLLOW tests/run.sh 2>/dev/null; }; then
    _follow_ask || return 1
  fi
  tmp="$(mktemp "${TMPDIR:-/tmp}/bionic-follow.XXXXXX")" && note="$tmp.note" || return 1
  rm -f "${log%.log}.sec"
  set -m
  {
  if [ "$k" = timed ]; then
    ( BIONIC_NOT_ADMITTED="$note" BIONIC_TEST_TIMING="${log%.log}.sec" \
        exec env "${unenv[@]}" bash tests/run.sh --timed ) </dev/null > "$tmp" 2>&1
  elif [ "$FOLLOW_OWN" = project ]; then
    ( set -f
      # shellcheck disable=SC2086  # the configured command splits on blanks, as regression-run's does
      BIONIC_NOT_ADMITTED="$note" exec env "${unenv[@]}" $cmd ) </dev/null > "$tmp" 2>&1
  else
    ( BIONIC_NOT_ADMITTED="$note" BIONIC_TEST_FOLLOW=1 BIONIC_TEST_TIMING="${log%.log}.sec" \
        exec env "${unenv[@]}" bash tests/run.sh ) </dev/null > "$tmp" 2>&1
  fi
  } &
  _FOLLOW_RUN=$!
  set +m
  wait "$_FOLLOW_RUN"; rc=$?; _FOLLOW_RUN=""
  [ -z "$_FOLLOW_GATE" ] || gate_end "$_FOLLOW_GATE" "$rc" >/dev/null 2>&1 || :
  _FOLLOW_GATE=""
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
    [ "$rc" = 0 ] || { red="$(proof_floor_owed "$log")"; [ -n "$red" ] || red=tests/run.sh; }
    proof_event "$plan" kind=timed "head=$h" "evidence=$rel" "rc=$rc" ${red:+"owed=$red"}
    return
  fi
  sha="$(_proof_sha256 "$log")" || sha=""
  [ -n "$sha" ] && line_run_event "$rec" "log=$rel" "head=$h" "dirty=$dirty" "rc=$rc" "sha256=$sha" starter=follower \
    || return 1
  # The proof names its run by the instant the run line carries, read back as proof-add regression reads it.
  at="$(proof_floor_run "$log" "$plan" "$root")" && at="${at%% *}" && [ -n "$at" ] || return 1
  # A signal's exit is a run cut short, not a verdict on the version.
  [ "$rc" -le 128 ] || { printf 'follow: the run at %s ended on a signal (rc %s); no result\n' "$h" "$rc"; return 0; }
  if [ "$rc" = 0 ]; then
    res=green
    proof_event "$plan" kind=regression "head=$h" "evidence=$rel" "run=$at" rc=0 || return 1
  else
    res=red; red="$(proof_floor_owed "$log")"
  fi
  line_event "$plan" follow "head=$h" "result=$res" "log=$rel" ${red:+"red=$red"} && FOLLOW_RED="$red" FOLLOW_LOG="$log"
}

# follow_breaks <plan> <root> <head> <red files> <log> -> each red file the plan declared no debt on searched for its
# break (lib/line.sh line_break_find); each merge found named once in a break event, with every file it broke, and
# nothing on the branch undone. A file red at its floor too, or with none under it, is a break event naming no merge.
follow_breaks() {
  local plan="$1" h="$3" s out k c r l debts found="" m t
  debts=" $(proof_debts "$plan" "$2" 2>/dev/null | awk -F'\t' '{ sub(/.*\//, "", $2); printf "%s ", $2 }')"
  for s in ${4//,/ }; do
    case "$debts" in *" ${s##*/} "*) printf 'follow: %s red is a declared debt; no merge named\n' "$s"; continue ;; esac
    out="$(line_break_find "$plan" "$s" "$h" "$5")"
    read -r k c r l <<< "$out"
    case "$k" in
      break) found="$(printf '%s\n' "$found" | awk -v c="$c" -v r="$r" -v l="$l" -v s="$s" '
               NF { if ($1 == c) { $4 = $4 "," s; f = 1 } print } END { if (!f) print c, r, l, s }')" ;;
      fault) line_break_event "$plan" merge=- rows=- "test=$s" why=fault "floor=$c" "head=$h" "log=$r" >/dev/null ;;
      *) printf 'follow: %s — %s\n' "$s" "${out:-the search was refused}"
         [ -z "$out" ] || line_break_event "$plan" merge=- rows=- "test=$s" why=none "head=$h" "log=$5" >/dev/null ;;
    esac
  done
  while read -r m r l t; do
    [ -n "$m" ] || continue
    line_break_event "$plan" "merge=$m" "rows=$r" "test=$t" "head=$h" "log=$l" >/dev/null
    printf 'follow: break %.12s (%s, %s)\n' "$m" "$r" "$t"
  done <<< "$found"
}

# follow_owed <plan> [<run log>] -> each break event owed, test= cut to its files no later whole run read green.
follow_owed() {
  local rec="${2:-}" evs
  { [ -n "$rec" ] || rec="$(line_record "${1:-}")"; } && evs="$(reader_kinds "$rec" break '{ print }')" || return 2
  [ -n "$evs" ] || return 0
  printf '%s\n' "$evs" | FOLLOW_RUNS="$(_follow_events "$1" '*' "$rec")" awk -F'|' "$_LINE_FIELDS_AWK"'
    BEGIN { nr = split(ENVIRON["FOLLOW_RUNS"], R, "\n"); for (i = 1; i <= nr; i++) { split(R[i], f, "\t"); at[f[1]] = i; red[i] = "," f[4] "," } }
    { m++; e[m] = $0; h[m] = line_kv("head"); t[m] = line_kv("test"); k = split(t[m], o, ","); for (j = 1; j <= k; j++) last[o[j]] = m }
    END {
      for (i = 1; i <= m; i++) {
        k = split(t[i], o, ","); w = ""
        for (j = 1; j <= k; j++) {
          if (last[o[j]] != i) continue
          for (r = at[h[i]] ? at[h[i]] + 1 : nr + 1; r <= nr && index(red[r], "," o[j] ","); r++) ;
          if (r > nr) w = w (w == "" ? "" : ",") o[j]
        }
        if (w == "") continue
        p = index(e[i], "|test=" t[i] "|"); print substr(e[i], 1, p + 5) w substr(e[i], p + 6 + length(t[i]))
      }
    }'
}

# _follow_ask -> 0 with _FOLLOW_GATE admitted and BIONIC_GATE_ADMIT naming it, or with no admission when the gate
# answers neither; 1 refused. Asked as the follower's own kind, else as work, from this shell, whose `times` gate_end reads.
_follow_ask() {
  local rc k
  for k in follow work; do
    gate_ask_here bionic-follow-gate "$k" follow 2>/dev/null; rc=$?
    [ "$rc" = 2 ] && [ -z "$GATE_ASK_ID" ] && [ "$k" = follow ] && continue
    break
  done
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

# follow_proven <plan> <root> <head> -> the newest proven version on <head>'s history: <head> itself when proven,
# else the newest green regression proof that is its ancestor; nothing when none.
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

# follow_said <plan> <root> -> one line: the newest version, the newest proven one and the follower's state.
follow_said() {
  local h p s w a
  bionic_need run.sh plan_regression_at || return 1
  h="$(line_head "$1" 2>/dev/null)" || h=""
  [ -n "$h" ] || { printf 'unverified: the working branch has no head\n'; return 0; }
  a="$(plan_regression_at "$1")"
  if [ "$a" = no ]; then printf 'newest %.8s · no follower (regression: no, Step 0)\n' "$h"; return 0; fi
  p="$(follow_proven "$1" "$2" "$h")"
  s="$(follow_state "$1" "$2" "$h")"
  case "$s" in
    running\ *) s="${s#running }"; w="the follower runs at ${s:0:8}" ;;
    red\ *) set -- $s; w="red at ${2:0:8} on ${3//,/, }" ;;
    green\ *) w="green at ${h:0:8}" ;;
    *) w="the follower not started"
       ! follow_waits "$1" "$a" || w="the whole run waits for the last build task to merge (regression: end, Step 0)" ;;
  esac
  [ -n "$p" ] || p=none
  printf 'newest %.8s · proven %.8s · %s\n' "$h" "$p" "$w"
}
