#!/bin/bash
# payload/scripts/lib/follow.sh — THE FOLLOWER: one background run of the project's whole test command at the newest
# version of the working branch no whole run has proven, in a landing tree of its own, once per version.
#
# THE START, `follow_ensure <plan>`, called where a merge publishes and by every tick: nothing at `regression: no`;
# nothing while a follower lives (`<record dir>/follow.lock`, its holder `<pid>:<start>`, as a merge's check holds its
# own); nothing when the head has a result or is proven (`proof_stands` covered at it, or past it by prose alone); and
# nothing when the version holds nothing to run. Else one follower starts, detached.
#
# THE RUN, `follow_run <plan>`: under the lock, one version, the head when it starts. The command is
# `.bionic/config.yaml`'s `regression-command:`, split on blanks, else that version's own `tests/run.sh`, run in a
# landing tree pointed at the version; bionic's runner is named only when the project sets no command. It asks the
# gate as kind `follow`, and as `work` where the gate knows no such kind, and holds that one admission for the run;
# a `tests/run.sh` that reads BIONIC_TEST_FOLLOW asks for each file itself, so the follower asks nothing for it. Its
# lock dropped, it starts the next follower when the branch moved on meanwhile, so each version runs on code read
# fresh.
#
# THE RECORD, per version run, in the run's record directory:
#   follow-<head>.log   `head=<head> dirty=<n>`, `command: <cmd>`, the output, `rc=<n>`: the whole run's grammar
#                       (lib/proof.sh `_proof_floor_log`), with its `run` line (`line_run_event`) as regression-run
#                       writes one; `follow-<head>.sec` beside it, each file's seconds as the runner timed them
#   follow  head=<40 hex> result=<green|red> log=<that log> [red=<file>[,<file>]]
#   proof   kind=regression head=<head> evidence=<that log> run=<at> rc=0     green alone, by `proof_event`
# The head is the version the run ran at, never the branch's head when it ended. A version with a result, green or
# red, is never run again: a red is fixed by a later version. A run its command did not finish (killed by a signal, or
# never admitted) is no result, and the next start runs that version again.

_FOLLOW_LIB_DIR="$( cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd -P )"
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

# follow_result <plan> <head> -> `<green|red>\t<log>\t<red files | ->` of <head>'s result: its `follow` event, else a
# regression proof at it; rc 1 none, 2 unreadable.
follow_result() {
  local rec out
  rec="$(line_record "${1:-}")" && bionic_need reader.sh reader_kinds && bionic_need proof.sh proof_lines || return 2
  out="$(reader_kinds "$rec" follow -v h="${2:-}" 'line_kv("head") == h {
      r = line_kv("result") "\t" line_kv("log") "\t" (line_kv("red") == "" ? "-" : line_kv("red")) }
    END { if (r != "") print r }')" || return 2
  [ -z "$out" ] || { printf '%s\n' "$out"; return 0; }
  out="$(proof_lines "$1")" || return 2
  out="$(printf '%s\n' "$out" | awk -v h="${2:-}" "$(proof_awk)"'
    proof_fields($0) && PROOF_KIND == "regression" && h != "" && index(h, PROOF_HEAD) == 1 {
      r = (PROOF_OWED == "" ? "green" : "red") "\t" PROOF_EVIDENCE "\t" (PROOF_OWED == "" ? "-" : PROOF_OWED) }
    END { if (r != "") print r }')"
  [ -n "$out" ] || return 1
  printf '%s\n' "$out"
}

# _follow_proven_at <plan> <root> <head> -> 0 when the newest whole run's proof stands at <head>, or prose alone
# landed past it.
_follow_proven_at() {
  local st
  bionic_need proof.sh proof_stands || return 1
  st="$(proof_stands "$1" "$2" "$3" 2>/dev/null)" || return 1
  case "$st" in covered$'\t'*$'\t'0$'\t'*|covered$'\t'*$'\t'moved-no-code) return 0 ;; esac
  return 1
}

# _follow_due <plan> <root> -> the head a run is owed at, and 0; 1 when none is.
_follow_due() {
  local h rc
  bionic_need run.sh plan_regression && [ "$(plan_regression "$1")" != no ] || return 1
  h="$(line_head "$1")" && [ -n "$h" ] || return 1
  _follow_command "$2" "$h" || return 1
  follow_result "$1" "$h" >/dev/null; rc=$?
  [ "$rc" = 1 ] || return 1
  ! _follow_proven_at "$1" "$2" "$h" || return 1
  printf '%s' "$h"
}

# follow_ensure <plan> -> 0 when a follower started (DETACH_PID, FOLLOW_HEAD); 1 when none was owed or none could start.
# A gate admission, an agent's name or a check's restart mark the caller holds is not handed on.
follow_ensure() {
  local plan="${1:-}" rec root w
  FOLLOW_HEAD=""
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" || return 1
  _line_held_live "$(_follow_lock "$rec")" && return 1
  FOLLOW_HEAD="$(_follow_due "$plan" "$root")" || { FOLLOW_HEAD=""; return 1; }
  bionic_need detach.sh detach_start && detach_able || return 1
  w="$(_follow_words "$rec")"
  mkdir -p "${w%/*}" 2>/dev/null && : >> "$w" || return 1
  detach_start "$w" /usr/bin/env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT -u _LINE_CARRIED \
    /bin/bash -c '. "$1" && follow_run "$2"' follow "$_FOLLOW_LIB_DIR/follow.sh" "$plan"
}

# follow_run <plan> -> one version run and recorded; 0 when it ran or none was owed, 1 refused or unwritten.
follow_run() {
  local plan="${1:-}" rec root lk h rc
  rec="$(line_record "$plan")" && root="$(_line_root "$plan")" || return 1
  cd "$root" || return 1
  lk="$(_follow_lock "$rec")"
  _line_me
  _line_take "$lk" follow || return 0
  _FOLLOW_HELD="$lk"; _FOLLOW_LT=""; _FOLLOW_GATE=""
  trap '_follow_drop' EXIT
  trap 'exit 143' TERM
  h="$(_follow_due "$plan" "$root")" || { printf 'follow: nothing owed\n'; return 0; }
  printf '%s\n' "$h" > "$lk/head"
  printf 'follow %s\n' "$h"
  _follow_one "$plan" "$rec" "$root" "$h"; rc=$?
  printf 'followed %s rc=%s\n' "$h" "$rc"
  _follow_drop
  trap - EXIT TERM
  follow_ensure "$plan" && printf 'follow: the branch moved on; pid %s follows %s\n' "$DETACH_PID" "$FOLLOW_HEAD"
  return "$rc"
}
_follow_drop() {
  [ -z "$_FOLLOW_GATE" ] || gate_end "$_FOLLOW_GATE" 1 >/dev/null 2>&1 || :
  [ -z "$_FOLLOW_LT" ] || landing_tree_free "$_FOLLOW_LT"
  [ -z "$_FOLLOW_HELD" ] || _line_lock_drop "$_FOLLOW_HELD"
  _FOLLOW_GATE=""; _FOLLOW_LT=""; _FOLLOW_HELD=""
}

# _follow_one <plan> <run log> <root> <head> -> the version run in a landing tree and its result written.
_follow_one() {
  local plan="$1" rec="$2" root="$3" h="$4" cmd docs rel log tmp note dirty rc at sha red="" res
  local unenv=(-u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR)
  _follow_command "$root" "$h" || return 1
  cmd="$FOLLOW_CMD"
  bionic_need roots.sh docs_root && bionic_need proof.sh proof_event && bionic_need gate.sh gate_ask_here || return 1
  docs="$(cd "$(docs_root "$root")" 2>/dev/null && pwd -P)" || return 1
  case "${rec%/*}" in "$docs"/record/?*) rel="${rec%/*}"; rel="record/${rel#"$docs"/record/}/follow-${h}.log" ;; *) return 1 ;; esac
  log="$docs/$rel"
  _FOLLOW_LT="$(landing_tree_take "$root")" || { _FOLLOW_LT=""; return 1; }
  landing_tree_point "$_FOLLOW_LT" "$h" || return 1
  cd "$_FOLLOW_LT" || return 1
  dirty="$(_wt_piece_dirt "$_FOLLOW_LT" | awk 'END { print NR + 0 }')"
  if [ "$FOLLOW_OWN" = project ] || ! /usr/bin/grep -q BIONIC_TEST_FOLLOW tests/run.sh 2>/dev/null; then
    _follow_ask || return 1
  fi
  tmp="$(mktemp "${TMPDIR:-/tmp}/bionic-follow.XXXXXX")" && note="$tmp.note" || return 1
  rm -f "${log%.log}.sec"
  if [ "$FOLLOW_OWN" = project ]; then
    ( set -f
      # shellcheck disable=SC2086  # the configured command splits on blanks, as regression-run's does
      BIONIC_NOT_ADMITTED="$note" exec env "${unenv[@]}" $cmd ) </dev/null > "$tmp" 2>&1
  else
    ( BIONIC_NOT_ADMITTED="$note" BIONIC_TEST_FOLLOW=1 BIONIC_TEST_TIMING="${log%.log}.sec" \
        exec env "${unenv[@]}" bash tests/run.sh ) </dev/null > "$tmp" 2>&1
  fi
  rc=$?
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
  line_event "$plan" follow "head=$h" "result=$res" "log=$rel" ${red:+"red=$red"}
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
  local h p s w
  bionic_need run.sh plan_regression || return 1
  h="$(line_head "$1" 2>/dev/null)" || h=""
  [ -n "$h" ] || { printf 'unverified: the working branch has no head\n'; return 0; }
  if [ "$(plan_regression "$1")" = no ]; then printf 'newest %.8s · no follower (regression: no, Step 0)\n' "$h"; return 0; fi
  p="$(follow_proven "$1" "$2" "$h")"
  s="$(follow_state "$1" "$2" "$h")"
  case "$s" in
    running\ *) s="${s#running }"; w="the follower runs at ${s:0:8}" ;;
    red\ *) set -- $s; w="red at ${2:0:8} on ${3//,/, }" ;;
    green\ *) w="green at ${h:0:8}" ;;
    *) w="the follower not started" ;;
  esac
  [ -n "$p" ] || p=none
  printf 'newest %.8s · proven %.8s · %s\n' "$h" "$p" "$w"
}
