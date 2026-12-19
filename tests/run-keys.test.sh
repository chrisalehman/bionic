#!/bin/bash
# tests/run-keys.test.sh — payload/scripts/lib/keys.sh: the run's step and state, kept in one small file beside its log
# (`<copy>.keys`), written with their log line under the home's lock, read by the per-call checks with no program, and
# made again from the log when missing or wrong.
#   §READ    (k1) the Write wall, the permission answer and the dispatch wall read the run's state from the keys file and
#            no log, and lib/run.sh `run_open` starts no program to answer it; with the file gone the same calls read the
#            log and start programs, so the two extractors see what they would catch.
#   §MEND    (k2) a keys file saying step 7 over a log at step 4 says step 4 after one tick, the command that reads the log.
#   §GONE    (k3) with the keys file gone the run reads open, and the file is back with the log's step and state; a run
#            whose log has left the home is read from the log and keeps no file.
#   §ADMIT   (k4) every key in keys.sh's list is read by `run_open`, which each of the three per-call checks reaches, and
#            `run_open` reads no key the list lacks; the file the writer makes holds the list's keys in its order.
#   §EVENT   a key event's line and the keys file change in one put: a step moves the step, a step 9 delivers unless
#            `delivered=no`, an abandon abandons for good, a held put of several lines is read whole, and the lock is gone
#            after it; a line of another kind leaves the file as it stood.
#   §LEFTOVER (k5) 2.8.0's files left beside a log at step 4, each saying step 9, change no answer: a mutant that reads one does;
#            the close drops every record naming the plan with its files, under 2.8.0's name and this one's, and no other plan's.
# FIXTURE FIDELITY: each run is a plan at version 15 and its log written by tests/lib/plan-fixture.sh, padded by hand to
# about 200 lines of a kind no key reads, in a git checkout whose `.git` is a folder, so the log's home is found as in a
# project's main tree. The session is bound by its engaged marker. SYNTHESIZED: no real run is read.
# ANTI-VACUITY: k1's two extractors are each proved non-empty on the same fixture: the counted log reads with the keys
# file gone, the traced programs beside the planted read of the log the spec names. Every keys file read back is
# compared whole, and k4's check is run on a copy with a third key planted and must name it.
# Hermetic: one mktemp sandbox holding git checkouts made here; HOME a scratch directory; the hooks are the real files fed
# JSON on stdin.
# Usage: bash tests/run-keys.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/identity.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"

git_reads_no_machine
LIB="$BIONIC_SCRIPTS_DIR/payload/scripts/lib"
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/run-keys-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT
SID=4b3e0000-1111-4222-8333-444455556666
NL=$'\n'
FX_HOME="$SANDBOX/home"; mkdir -p "$FX_HOME" "$SANDBOX/plugins"
# The ticks ask the gate for nothing real: its store is the sandbox's, whatever the caller exports.
export BIONIC_GATE_DIR="$SANDBOX/gate"

# mk_run <name> -> PROJ, PLAN, LOG (the home's copy) and KEYS: a git checkout whose session is bound to an open run at
# step 4, its log about 200 lines; no keys file stands yet.
mk_run() {
  local i
  PROJ="$SANDBOX/$1"; mkdir -p "$PROJ/.bionic/tmp" "$PROJ/src" || return 1
  git -C "$PROJ" init -q && git -C "$PROJ" commit -q --allow-empty -m init || return 1
  PLAN="$PROJ/.bionic/docs/plans/epic-01-keys/wave-01-keys.plan.md"
  plan_fixture --current 4 "$PLAN" wave >/dev/null || return 1
  LOG="$(run_log "$PLAN")" || return 1
  for ((i = 1; i <= 195; i++)); do printf 'run/v1|ev=check|name=pad-%d|at=2026-10-04T01:00:00Z\n' "$i"; done >> "$LOG"
  seal_fixture "$PLAN"
  printf 'plan=%s\nengaged_at=2026-12-11T00:00:00Z\n' "$PLAN" > "$PROJ/.bionic/tmp/engaged-$SID.state"
  KEYS="${LOG%.log}.keys"
}
keys_text() { if [ -f "$KEYS" ]; then cat "$KEYS"; else printf 'none'; fi; }

# lib_run <code> [<arg>…] -> the code run in a shell with lib/run.sh loaded, in the project, its args as $1…
lib_run() { ( cd "$PROJ" && HOME="$FX_HOME" bash -c '. "$1/run.sh" || exit 70; c="$2"; shift 2; eval "$c"' _ "${K_LIB:-$LIB}" "$@" ); }

# k1_hook <hook file> <payload> <count file> -> the hook run once with BIONIC_COUNT naming <count file>
k1_hook() {
  : > "$3"
  ( cd "$PROJ" && printf '%s' "$2" | env HOME="$FX_HOME" CLAUDE_PROJECT_DIR="$PROJ" CLAUDE_CODE_SESSION_ID="$SID" \
      BIONIC_PLUGINS_DIR="$SANDBOX/plugins" BIONIC_COUNT="$3" bash "$BIONIC_HOOKS_DIR/$1" >/dev/null 2>&1 )
  return 0
}
# k1_log_reads <count file> -> the counted reads of the log or of what was kept from it, one a line
k1_log_reads() { /usr/bin/grep -E '^(log|fold|overlay|sum|bytes) ' "$1" 2>/dev/null || true; }

# k1_starts <out> -> run_open on PLAN under a DEBUG trace in /bin/bash: each program it starts, a line each, then `rc=<n>`.
# The libraries its read needs are loaded first, as a hook has them: a library's first load in a process is no answer.
# A second argument is code traced after it, in the same shell. A fold of the log does not run under bash 3.2 while a
# function traps DEBUG, so the extractor is proved on the planted read the spec names, not on a fold.
# A word is a program when it is no function, builtin or keyword and a file on PATH, or a path to one; a variable's
# assignment alone starts nothing.
k1_starts() {
  : > "$1"
  ( cd "$PROJ" && HOME="$FX_HOME" K1_OUT="$1" /bin/bash -c '
      . "$1/run.sh" && bionic_need keys.sh keys_read && bionic_need reader.sh reader_log && bionic_need log.sh _log_copy_place || exit 70
      _k1_bi=" (( $(compgen -b; compgen -k) "; _k1_bi="${_k1_bi//$'"'\n'"'/ }"
      _k1_note() {
        local w nf=1
        case "$-" in *f*) nf="" ;; esac
        set -f; set -- $BASH_COMMAND; [ -z "$nf" ] || set +f
        while [ "$#" -gt 0 ]; do case "$1" in [A-Za-z_]*=*) shift ;; *) break ;; esac; done
        w="${1:-}"; [ -n "$w" ] || return 0
        declare -F "$w" >/dev/null 2>&1 && return 0
        case "$_k1_bi" in *" $w "*) return 0 ;; esac
        case "$w" in */*) [ -x "$w" ] || return 0 ;; *) type -P "$w" >/dev/null 2>&1 || return 0 ;; esac
        printf "%s\n" "$w" >> "$K1_OUT"
      }
      set -T; trap _k1_note DEBUG
      run_open "$2"; r=$?
      eval "$3"
      trap - DEBUG
      printf "rc=%s\n" "$r" >> "$K1_OUT"' _ "$LIB" "$PLAN" "${2:-}" )
}

section "READ — (k1) the three per-call checks read the run's state from the keys file, and run_open starts no program"

mk_run k1 || { echo "FAIL: the k1 fixture could not be built"; exit 1; }
expect_eq "k1.0 the fixture's log holds about 200 lines" 1 "$( n=$(wc -l < "$LOG"); [ "$n" -ge 195 ] && [ "$n" -le 210 ] && echo 1 )"
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1; K1_RC=$?
expect_eq "k1.1 run_open reads the fixture's run open" 0 "$K1_RC"
expect_eq "k1.2 the keys file stands after the first read" "step=4${NL}state=open" "$(keys_text)"

K1_EDIT="$(jq -cn --arg s "$SID" --arg c "$PROJ" --arg f "$PROJ/src/a.txt" \
  '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Edit", tool_input:{file_path:$f, old_string:"a", new_string:"b"}}')"
K1_ASK="$(jq -cn --arg s "$SID" --arg c "$PROJ" \
  '{session_id:$s, cwd:$c, hook_event_name:"PermissionRequest", permission_mode:"default", tool_name:"Bash", tool_input:{command:"ls src", description:"list"}, permission_suggestions:[]}')"
K1_MSG="$(jq -cn --arg s "$SID" --arg c "$PROJ" \
  '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"SendMessage", tool_input:{to:"nobody-here", message:"hello"}}')"
for K1_H in "canonical-sdlc-governing-skill.sh|$K1_EDIT|write" "permission-answer.sh|$K1_ASK|permission" "dispatch-preflight.sh|$K1_MSG|dispatch"; do
  K1_F="${K1_H%%|*}"; K1_P="${K1_H#*|}"; K1_N="${K1_P##*|}"; K1_P="${K1_P%|*}"
  k1_hook "$K1_F" "$K1_P" "$SANDBOX/k1-$K1_N.count"
  expect_contains "k1.$K1_N.1 the $K1_N check asks the keys file" "keys keys_read" "$(cat "$SANDBOX/k1-$K1_N.count")"
  expect_empty "k1.$K1_N.2 the $K1_N check reads no log" "$(k1_log_reads "$SANDBOX/k1-$K1_N.count")"
done

k1_starts "$SANDBOX/k1.starts"
expect_contains "k1.3 the traced run_open reads the run open" "rc=0" "$(cat "$SANDBOX/k1.starts")"
expect_eq "k1.4 run_open starts no program" "rc=0" "$(cat "$SANDBOX/k1.starts")"

# The same calls with the file gone fold the log: the extractors are proved on output that holds what they look for.
rm -f "$KEYS"
k1_hook permission-answer.sh "$K1_ASK" "$SANDBOX/k1-gone.count"
expect_nonempty "k1.5 with the keys file gone the permission answer reads the log" "$(k1_log_reads "$SANDBOX/k1-gone.count")"
k1_starts "$SANDBOX/k1-read.starts" 'reader_lines "$(reader_log "$2")" >/dev/null'
expect_contains "k1.6 run_open, traced beside a read of the log, reads the run open" "rc=0" "$(cat "$SANDBOX/k1-read.starts")"
expect_contains "k1.7 the trace names the program a read of the log starts" cat "$(/usr/bin/grep -v '^rc=' "$SANDBOX/k1-read.starts")"

section "MEND — (k2) a keys file saying another step is rewritten by the next command that reads the log"

mk_run k2 || { echo "FAIL: the k2 fixture could not be built"; exit 1; }
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1
printf 'step=7\nstate=open\n' > "$KEYS"
expect_eq "k2.1 the planted keys file says step 7" "step=7${NL}state=open" "$(keys_text)"
lib_run 'run_open "$1" && printf "%s %s" "$KEYS_STEP" "$KEYS_STATE"' "$PLAN" > "$SANDBOX/k2.before" 2>/dev/null
expect_eq "k2.2 before the tick a per-call read believes the file" "7 open" "$(cat "$SANDBOX/k2.before")"
( cd "$PROJ" && env HOME="$FX_HOME" CLAUDE_PROJECT_DIR="$PROJ" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_PLUGINS_DIR="$SANDBOX/plugins" \
    bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick > "$SANDBOX/k2.tick" 2>&1 ); K2_RC=$?
expect_eq "k2.3 the tick ran" 0 "$K2_RC"
expect_eq "k2.4 a keys file saying step 7 over a log at step 4 reads step 4 after the tick" "step=4${NL}state=open" "$(keys_text)"

section "GONE — (k3) with the keys file gone the run reads open, and the file is back"

mk_run k3 || { echo "FAIL: the k3 fixture could not be built"; exit 1; }
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1
expect_eq "k3.1 the file stands before it is deleted" "step=4${NL}state=open" "$(keys_text)"
rm -f "$KEYS"
expect_eq "k3.2 the file is gone" none "$(keys_text)"
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1; K3_RC=$?
expect_eq "k3.3 with the keys file gone the run reads open" 0 "$K3_RC"
expect_eq "k3.4 and the file is back" "step=4${NL}state=open" "$(keys_text)"
printf 'step=4\nstate=' > "$KEYS"
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1; K3_RC=$?
expect_eq "k3.5 a file cut short reads open, from the log" 0 "$K3_RC"
expect_eq "k3.6 and is made whole" "step=4${NL}state=open" "$(keys_text)"
K3_ADDR="$(run_address "$PLAN")"; mkdir -p "${K3_ADDR%/*}" && mv "$LOG" "$K3_ADDR" && rm -f "$KEYS"
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1; K3_RC=$?
expect_eq "k3.7 a run whose log has left the home reads open from the log at its address" 0 "$K3_RC"
expect_eq "k3.8 and no keys file is made beside a log the home no longer holds" none "$(keys_text)"

section "ADMIT — (k4) every key in the list is read by a per-call check, and none other is"

# k4_unread <keys.sh> -> each key of its KEYS_LIST that run_open's reading does not name, then each KEYS_ value it names
# that the list lacks, prefixed `extra `
k4_unread() {
  ( cd "$SANDBOX" && bash -c '. "$2/run.sh" || exit 71; . "$1" || exit 70; printf "%s\n" "$KEYS_LIST"; declare -f run_open _run_keys' \
      _ "$1" "$LIB" ) | awk 'NR == 1 { n = split($0, k, " "); for (i = 1; i <= n; i++) { u = "KEYS_" toupper(k[i]); want[u] = k[i] } next }
      { s = " " $0; while (match(s, /[^A-Za-z0-9_]KEYS_[A-Z][A-Z0-9_]*/)) { seen[substr(s, RSTART + 1, RLENGTH - 1)] = 1; s = substr(s, RSTART + RLENGTH) } }
      END { for (u in want) if (!(u in seen)) print want[u]; for (u in seen) if (u != "KEYS_LIST" && !(u in want)) print "extra " u }'
}
expect_eq "k4.1 the list holds the two keys" "step state" "$( ( bash -c '. "$1" && printf "%s" "$KEYS_LIST"' _ "$LIB/keys.sh" ) 2>/dev/null)"
expect_eq "k4.2 every key in the list is read by a per-call check" "" "$(k4_unread "$LIB/keys.sh")"
sed 's/^KEYS_LIST="step state"/KEYS_LIST="step state approved"/' "$LIB/keys.sh" > "$SANDBOX/keys-planted.sh"
expect_eq "k4.3 a third key no check reads is named" approved "$(k4_unread "$SANDBOX/keys-planted.sh")"
for K4_H in canonical-sdlc-governing-skill.sh:session_run permission-answer.sh:BIONIC_CONTEXT_WANT_RUN=1 dispatch-preflight.sh:BIONIC_CONTEXT_WANT_RUN=1; do
  expect_contains "k4.4 ${K4_H%%:*} reaches the run's state" "${K4_H#*:}" "$(cat "$BIONIC_HOOKS_DIR/${K4_H%%:*}")"
done
expect_contains "k4.5 the context's run read asks session_run" 'session_run "$BIONIC_ROOT"' "$(cat "$LIB/context.sh")"
expect_contains "k4.6 session_run asks run_open" 'run_open "$plan"' "$(lib_run 'declare -f session_run')"
mk_run k4 || { echo "FAIL: the k4 fixture could not be built"; exit 1; }
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1
expect_eq "k4.7 the file holds the list's keys, in its order" "$( ( bash -c '. "$1" && printf "%s" "$KEYS_LIST"' _ "$LIB/keys.sh" ) 2>/dev/null)" \
  "$(awk -F= '{ printf "%s%s", s, $1; s = " " }' "$KEYS")"

section "EVENT — a key event's line and the keys file change in one put"

mk_run ev || { echo "FAIL: the event fixture could not be built"; exit 1; }
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1
ADDR="$(run_address "$PLAN")"
lib_run 'bionic_need log.sh log_append && RUN_LOG="$1" log_append check name=not-a-key' "$ADDR"
expect_eq "ev.1 a line of another kind leaves the file as it stood" "step=4${NL}state=open" "$(keys_text)"
lib_run 'bionic_need proof.sh proof_step_event && proof_step_event "$1" 5' "$PLAN"
expect_eq "ev.2 a step event moves the step with its line" "step=5${NL}state=open" "$(keys_text)"
expect_eq "ev.3 the step line is in the log" 1 "$(/usr/bin/grep -c '^run/v1|ev=step|n=5|' "$LOG")"
expect_eq "ev.4 the lock is gone after the put" absent "$( [ -e "${LOG%/*}/.reap" ] && echo present || echo absent)"
lib_run 'bionic_need log.sh _log_put && _log_put "$1" "run/v1|ev=check|name=held|at=2026-10-05T00:00:00Z
run/v1|ev=step|n=6|at=2026-10-05T00:00:01Z
run/v1|ev=check|name=held-2|at=2026-10-05T00:00:02Z"' "$ADDR"
expect_eq "ev.5 a held put of several lines is read whole" "step=6${NL}state=open" "$(keys_text)"
lib_run 'bionic_need proof.sh proof_step_event && proof_step_event "$1" 9 delivered=no' "$PLAN"
expect_eq "ev.6 a step 9 with delivered=no stays open" "step=9${NL}state=open" "$(keys_text)"
lib_run 'bionic_need proof.sh proof_step_event && proof_step_event "$1" 9' "$PLAN"
expect_eq "ev.7 a step 9 delivers" "step=9${NL}state=delivered" "$(keys_text)"
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1; EV_RC=$?
expect_eq "ev.8 a delivered run reads closed" 1 "$EV_RC"
mk_run ev2 || { echo "FAIL: the second event fixture could not be built"; exit 1; }
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1
lib_run 'bionic_need log.sh log_append && RUN_LOG="$1" log_append abandon said=stop' "$(run_address "$PLAN")"
expect_eq "ev.9 an abandon abandons with its line" "step=4${NL}state=abandoned" "$(keys_text)"
lib_run 'bionic_need proof.sh proof_step_event && proof_step_event "$1" 5' "$PLAN"
expect_eq "ev.10 an abandoned run stays abandoned past a later step" "step=5${NL}state=abandoned" "$(keys_text)"
lib_run 'run_open "$1"' "$PLAN" >/dev/null 2>&1; EV_RC=$?
expect_eq "ev.11 an abandoned run reads closed" 1 "$EV_RC"

section "LEFTOVER — (k5) a leftover summary saying step 9 changes no answer"
# fails-when: a reader opens a file an older version left beside the log, so 2.8.0's `.present`, its fold's state or lists, or a
# writer's empty token moves the step, the state, the keys file or the tick's answer.
mk_run k5 || { echo "FAIL: the k5 fixture could not be built"; exit 1; }
# k5_ask -> the reader's step answer, run_open's keys with the keys file gone, the held step, then the keys file after a tick
k5_ask() {
  rm -f "$KEYS"
  lib_run 'bionic_need reader.sh reader_main && bionic_need proof.sh proof_step_held || exit 70; reader_main "$1" step | paste -sd" " -; run_open "$1"; echo "keys $KEYS_STEP $KEYS_STATE"; proof_step_held "$1" | paste -sd" " -' "$PLAN" 2>/dev/null
  ( cd "$PROJ" && env HOME="$FX_HOME" CLAUDE_PROJECT_DIR="$PROJ" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_PLUGINS_DIR="$SANDBOX/plugins" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick >/dev/null 2>&1 )
  printf 'tick %s\n' "$(keys_text | paste -sd' ' -)"
}
K5_BEFORE="$(k5_ask)"
expect_contains "k5.0 the reader reads the fixture's run at step 4" "keys 4 open" "$K5_BEFORE"
K5_END="$(tail -1 "$LOG")"; K5_OFF="$(wc -c < "$LOG" | tr -d ' ')"; K5_N="$(awk 'END { print NR }' "$LOG")"
K5_S9="run/v1|ev=step|n=9|at=2026-10-04T02:00:00Z"
K5_F="$(seal_leftover "$PLAN" .present "present/v3|$K5_OFF|1" "$K5_END" code "|" "|" "|" "$K5_S9")
$(seal_leftover "$PLAN" .3124615347.state "state/v1|plugin=2.8.0|fold=3124615347|off=$K5_OFF|lines=$K5_N" "edge|$K5_END" "run|step=9|gone=0|approved=|told=0")
$(seal_leftover "$PLAN" .3124615347.lists "lists/v1|plugin=2.8.0|fold=3124615347|off=$K5_OFF")
$(seal_leftover "$PLAN" .log.w.4242)"
expect_eq "k5.1 the four leftovers stand beside the log, two of them saying step 9" "4 2" \
  "$(printf '%s\n' "$K5_F" | while read -r f; do [ -f "$f" ] && echo x; done | grep -c x) $(cat $K5_F | grep -c 'step=9\|n=9')"
expect_eq "k5.2 a leftover summary saying step 9 changes no answer" "$K5_BEFORE" "$(k5_ask)"
# The mutant's reader of the log also reads the leftover's lines, as a reader that opened one would.
cp -R "$LIB" "$SANDBOX/lib-k5"
anchor file payload/scripts/lib/reader.sh 'cat "$_LOG_FILE"' 'cat "$_LOG_FILE"; grep -h "^run/v1|" "${_LOG_FILE%.log}.present" 2>/dev/null' "$SANDBOX/lib-k5/reader.sh"
expect_contains "k5.3 a reader that opens the leftover reads step 9" "keys 9 delivered" "$(K_LIB="$SANDBOX/lib-k5" k5_ask)"
printf '%s\n' "$K5_S9" >> "$LOG"
expect_contains "k5.4 the same answers say step 9 once the log does" "keys 9 delivered" "$(k5_ask)"
# 2.8.0 named its copy by a sum of the log's path: a run it opened and this version closes holds a record under each name.
K5_OLD="$(seal_leftover --older "$PLAN" .copy)" && cp "${LOG%.log}.copy" "$K5_OLD"
K5_OF="$K5_OLD
$(seal_leftover --older "$PLAN" .log "$K5_END")
$(seal_leftover --older "$PLAN" .present "present/v3|$K5_OFF|1")
$(seal_leftover --older "$PLAN" .log.edge "$K5_END")
$(seal_leftover --older "$PLAN" .log.w.4343)"
k5_left() { for f in $K5_F $K5_OF "${LOG%.log}.copy"; do [ -e "$f" ] && echo "$f"; done | awk -v o="${K5_OLD%.copy}." '{ n[index($0, o) == 1]++ } END { print n[0] + 0, n[1] + 0 }'; }
K5_OTHER="${K5_OLD%/*}/wave-02-other.4242.copy"; printf 'copy/v1\nplan=%s\nlog=%s\n' "$SANDBOX/other.plan.md" "$SANDBOX/other/run.log" > "$K5_OTHER"
: > "${K5_OTHER%.copy}.log"
expect_eq "k5.5 a record naming the plan and four files stand under 2.8.0's name, beside this version's record and leftovers" "5 5|1" \
  "$(k5_left)|$(grep -c '^plan=/' "$K5_OLD")"
lib_run 'bionic_need log.sh log_copy_drop && log_copy_drop "$1"' "$PLAN"; K5_RC=$?
expect_eq "k5.6 the close drops every record naming the plan, each with its files, under either name" "0|0 0" "$K5_RC|$(k5_left)"
expect_eq "k5.7 …and leaves a record naming another plan, with its files" "2" "$(ls "${K5_OTHER%.copy}".* 2>/dev/null | grep -c .)"

finish
