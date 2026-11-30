#!/bin/bash
# Tests for the CONTEXT-SPEND instrument (`stop_context_spend`, payload/scripts/lib/stop.sh, run by hooks/stop.sh).
#
# The instrument appends one line per SDLC step boundary to `$HOME/.claude/logs/<slug>/sdlc-audit.md`, outside every
# consuming project tree, and is otherwise SILENT: it never refuses and never writes stdout, because a Stop hook's
# stdout can carry a block payload. Its event guard is load-bearing: one process is registered on Stop AND
# SubagentStop, and without the guard every teammate landing would record a boundary.
#
# Accelerated, never slept: a boundary is manufactured by seeding the state file through the hook and appending a step
# event to the run's log (the detector is a file diff). Fake $HOME always: `audit_path` is $HOME-rooted, so every
# fixture carries its own HOME; §4 asserts the write landed inside it.
#
# Usage: bash tests/context-spend.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
# The one bound-marker builder: make_env binds its session.
. "$(dirname "$0")/lib/bound-marker.sh"

# The seam: one variable names the hook driven, so the suite can be re-pointed or run against a copy.
HOOK="${BIONIC_CONTEXT_SPEND_UNDER_TEST:-${BIONIC_HOOKS_DIR}/stop.sh}"

command -v jq >/dev/null 2>&1 || { echo "context-spend: jq absent — suite cannot run"; exit 1; }

# Not vacuous: nine assertions read "rc 0 and nothing appended", which a MISSING hook also produces, so the subject is
# proved to exist and parse first.
[ -f "$HOOK" ] || { echo "context-spend: no hook at $HOOK — suite refuses to run"; exit 1; }
bash -n "$HOOK" || { echo "context-spend: $HOOK does not parse — suite refuses to run"; exit 1; }

SID="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
OTHER_SID="11111111-2222-3333-4444-555555555555"

# fixture builders

# slug_for: `audit_path`'s own spelling (basename sanitised, cksum of the absolute path), byte-identical to
# hooks/context-spend.sh, because the fixture must name the file before the hook writes it.
slug_for() {  # <project root> -> <basename>-<cksum>
  local base sum
  base=$(basename "$1" | sed 's/[^A-Za-z0-9._-]/-/g')
  sum=$(printf '%s' "$1" | cksum | cut -d' ' -f1)
  printf '%s-%s' "$base" "$sum"
}

audit_file_for() {  # <fake home> <project root> -> the path the hook will append to
  printf '%s/.claude/logs/%s/sdlc-audit.md' "$1" "$(slug_for "$2")"
}

# A scratch project: an ENGAGED session, one OPEN run, and a plan page at 15 whose run log names a step. No git
# repository: `project_root` answers at the nearest ancestor carrying `.bionic/`. The engagement marker BINDS the
# session to the plan; an empty marker is the unbound shape, which §6 drives on purpose.
make_env() {  # [step] -> project dir on stdout
  local dir step
  # RESOLVED (`pwd -P`): `mktemp -d` gives /var, a symlink to /private/var, `project_root` answers the physical path,
  # and the audit slug is a cksum of it.
  dir=$(cd "$(mktemp -d)" && pwd -P)
  step="${1:-4}"
  mkdir -p "$dir/.bionic/tmp" "$dir/.bionic/docs/plans" "$dir/.bionic/docs/record/wave-01"
  printf -- '---\ncanonical_sdlc_version: 15\n---\n' > "$dir/.bionic/docs/plans/wave-01.plan.md"
  printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:00:00Z\n' "$step" > "$dir/.bionic/docs/record/wave-01/run.log"
  bound_marker "$dir" "$SID" "$dir/.bionic/docs/plans/wave-01.plan.md"
  printf '%s' "$dir"
}

# The run's step: one more step event in its log. The state file holds the step the last Stop saw; a difference from
# the run's is the boundary.
set_step() {  # <project> <step>
  printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:0%s:00Z\n' "$2" "$2" >> "$1/.bionic/docs/record/wave-01/run.log"
}

make_home() { ( cd "$(mktemp -d)" && pwd -P ); }

# A transcript whose LAST assistant entry carries `.message.usage`; occupancy is input + cache_creation + cache_read,
# so the caller computes the total.
write_transcript() {  # <file> <input> <cache_creation> <cache_read> [model]
  jq -nc --arg m "${5:-claude-opus-5}" \
     --argjson i "$2" --argjson cc "$3" --argjson cr "$4" \
     '{type:"assistant",message:{model:$m,usage:{input_tokens:$i,cache_creation_input_tokens:$cc,cache_read_input_tokens:$cr}}}' \
     > "$1"
}

# driving the hook

stdin_for() {  # <cwd> <transcript> [session] [event] [stop_hook_active]
  jq -nc --arg c "$1" --arg t "$2" --arg s "${3:-$SID}" \
         --arg e "${4:-Stop}" --argjson a "${5:-false}" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:$e,stop_hook_active:$a}'
}

CS_ERRFILE="$(mktemp)"
HOOK_OUT=""
HOOK_RC=0
HOOK_ERR=""

# The environment agrees with the payload: the session key comes from lib/session.sh, environment first, so a driver
# leaving the runner's id would measure a session the fixture never made; CLAUDE_PROJECT_DIR is blanked because it
# outranks the fixture's `.cwd`.
fire() {  # <project> <fake home> <transcript> [session] [event] [stop_hook_active]
  HOOK_OUT=$(env HOME="$2" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="${4:-$SID}" \
    bash "$HOOK" <<< "$(stdin_for "$1" "$3" "${4:-$SID}" "${5:-Stop}" "${6:-false}")" \
    2>"$CS_ERRFILE")
  HOOK_RC=$?
  HOOK_ERR=$(cat "$CS_ERRFILE" 2>/dev/null)
}

# fire_raw: an arbitrary payload for the malformed cases; the session key is read back out of the payload, so a
# payload with no id drives the hook with no key in the environment.
fire_raw() {  # <fake home> <stdin json>
  local _sid
  _sid=$(printf '%s' "$2" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  HOOK_OUT=$(env HOME="$1" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$_sid" \
    bash "$HOOK" <<< "$2" 2>"$CS_ERRFILE")
  HOOK_RC=$?
  HOOK_ERR=$(cat "$CS_ERRFILE" 2>/dev/null)
}

audit_lines() {  # <fake home> <project> -> the number of audit lines on disk
  local f
  f=$(audit_file_for "$1" "$2")
  [ -f "$f" ] || { printf '0'; return 0; }
  /usr/bin/grep -c 'context-spend' "$f" 2>/dev/null || printf '0'
}

audit_last() {  # <fake home> <project> -> the last audit line, or the empty string
  local f
  f=$(audit_file_for "$1" "$2")
  [ -f "$f" ] || return 0
  tail -n 1 "$f" 2>/dev/null
}

# expect_silent: rc 0, nothing on stdout, and not one byte appended to the audit file.
expect_silent() {  # <label> <fake home> <project>
  local n
  n=$(audit_lines "$2" "$3")
  if [ "$HOOK_RC" -eq 0 ] && [ -z "$HOOK_OUT" ] && [ "$n" = "0" ]; then
    ok "$1"
  else
    no "$1" "rc=$HOOK_RC stdout=<$HOOK_OUT> audit-lines=$n"
  fi
}

require_helpers slug_for audit_file_for make_env set_step make_home write_transcript \
                stdin_for fire fire_raw audit_lines audit_last expect_silent

section "Group 1: the event — what this hook reads, and what it does not"

# 1a: a Stop at NO boundary is silent: the first Stop seeds the state file, with no earlier occupancy to take a delta against.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
write_transcript "$CS_T" 1000 200 300
fire "$CS_D" "$CS_H" "$CS_T"
expect_silent "1a: the first Stop of a session seeds the state and is silent" "$CS_H" "$CS_D"

expect_true "1a: …and the seed really was written" \
  test -f "$CS_D/.bionic/tmp/context-spend.state"

# 1b: a NON-Stop payload is silent: `stop_context_spend` opens with an event guard, so SubagentStop records nothing.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
write_transcript "$CS_T" 1000 200 300
fire "$CS_D" "$CS_H" "$CS_T"                       # seed at step 4
set_step "$CS_D" 5
write_transcript "$CS_T" 4000 200 300
fire "$CS_D" "$CS_H" "$CS_T" "$SID" SubagentStop   # boundary, on a foreign event
expect_eq "1b: [GAP CLOSED] a SubagentStop payload at a boundary appends nothing" \
  "0" "$(audit_lines "$CS_H" "$CS_D")"

section "Group 2: re-entrancy"

# 2a: a bystander session (engaged marker absent) is silent whatever the payload: no refusal, advisory or state write.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
rm -f "$CS_D/.bionic/tmp/engaged-$SID.state"
write_transcript "$CS_T" 1000 200 300
fire "$CS_D" "$CS_H" "$CS_T"
expect_silent "2a: a bystander session is silent" "$CS_H" "$CS_D"
expect_false "2a: …and no state file was written for it either" \
  test -f "$CS_D/.bionic/tmp/context-spend.state"

# 2b: `stop_hook_active: true` is read once in hooks/stop.sh, ahead of all four functions, so a re-entry Stop at a
# boundary appends nothing; this fixture re-enters WITHOUT a preceding verdict, the only way to reach the arm.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
write_transcript "$CS_T" 1000 200 300
fire "$CS_D" "$CS_H" "$CS_T"                          # seed at step 4
set_step "$CS_D" 5
write_transcript "$CS_T" 4000 200 300
fire "$CS_D" "$CS_H" "$CS_T" "$SID" Stop true         # boundary, re-entry flag set
expect_eq "2b: [GAP CLOSED] stop_hook_active true at a boundary appends nothing" \
  "0" "$(audit_lines "$CS_H" "$CS_D")"

section "Group 3: an engaged session at a step boundary — the one thing it says"

# 3: THE LINE. Seed at step 4 with 1500 occupied, move the plan to step 5, stop with 4500: one line, attributed to
# the step that ENDED, carrying the delta.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
write_transcript "$CS_T" 1000 200 300                 # 1500 occupied
fire "$CS_D" "$CS_H" "$CS_T"
set_step "$CS_D" 5
write_transcript "$CS_T" 4000 200 300                 # 4500 occupied
fire "$CS_D" "$CS_H" "$CS_T"

expect_status "3: the boundary Stop still exits 0 — this hook never refuses" "0" "$HOOK_RC"
expect_empty "3: …and never writes stdout" "$HOOK_OUT"
expect_eq "3: exactly one line is appended" "1" "$(audit_lines "$CS_H" "$CS_D")"

CS_LINE=$(audit_last "$CS_H" "$CS_D")
expect_contains "3: the line is attributed to the step that ENDED, not the one entered" \
  "context-spend step-4:" "$CS_LINE"
expect_contains "3: …and carries the occupancy the transcript's last usage names" \
  "occupied=4500" "$CS_LINE"
expect_contains "3: …and the delta across the step" "delta=+3000" "$CS_LINE"
expect_contains "3: …and the model" "model=claude-opus-5" "$CS_LINE"
expect_contains "3: …and the plan it measured against" \
  "$CS_D/.bionic/docs/plans/wave-01.plan.md" "$CS_LINE"
expect_regex "3: …in log_v11_finding's line format, timestamped UTC" \
  '^- [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z context-spend step-' \
  "$CS_LINE"

# The quoted line: written to stderr so the run's log holds a real one.
printf 'context-spend baseline line: %s\n' "$CS_LINE" >&2

# 4: THE AUDIT STREAM LIVES OUTSIDE THE PROJECT: $HOME-rooted, so a consuming project cannot commit it.
expect_true "4: the line landed under the fixture HOME" \
  test -f "$(audit_file_for "$CS_H" "$CS_D")"
expect_empty "4: …and nothing named sdlc-audit.md was written inside the project" \
  "$(find "$CS_D" -name 'sdlc-audit.md' 2>/dev/null)"

section "Group 4: idempotence — the same boundary twice"

# 5: THE SAME BOUNDARY, TWICE: the second Stop reads the state the first wrote, finds the same step and says nothing:
# one line, not two.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
write_transcript "$CS_T" 1000 200 300
fire "$CS_D" "$CS_H" "$CS_T"
set_step "$CS_D" 5
write_transcript "$CS_T" 4000 200 300
fire "$CS_D" "$CS_H" "$CS_T"
expect_eq "5: the boundary appended one line" "1" "$(audit_lines "$CS_H" "$CS_D")"

write_transcript "$CS_T" 9000 200 300
fire "$CS_D" "$CS_H" "$CS_T"
expect_eq "5: the SAME boundary a second time appends nothing — still one line" \
  "1" "$(audit_lines "$CS_H" "$CS_D")"
expect_status "5: …and the repeat Stop exits 0" "0" "$HOOK_RC"

# 6: A SESSION SWITCH RE-SEEDS rather than diffing against another session's occupancy; state is keyed by
# (plan, session), and a foreign key re-seeds in silence.
: > "$CS_D/.bionic/tmp/engaged-$OTHER_SID.state"
write_transcript "$CS_T" 20000 200 300
set_step "$CS_D" 6
fire "$CS_D" "$CS_H" "$CS_T" "$OTHER_SID"
expect_eq "6: a second session at a boundary re-seeds instead of appending" \
  "1" "$(audit_lines "$CS_H" "$CS_D")"

section "Group 6: the advisory channel"

# 13: THE UNBOUND ADVISORY. An engaged-but-UNBOUND session resolves the root's newest plan, which is announced and
# never acted on: lib/run.sh's one sentence goes ONCE on stderr, never stdout, and nothing is recorded across a real
# boundary. The bound control on the same boundary records its line, so the silence is the binding's.
CS_D=$(make_env 4); CS_H=$(make_home); CS_T=$(mktemp)
unbound_marker "$CS_D" "$SID" empty
write_transcript "$CS_T" 1000 200 300
fire "$CS_D" "$CS_H" "$CS_T"
set_step "$CS_D" 5
fire "$CS_D" "$CS_H" "$CS_T"
CS_UB="run resolved by newest-plan fallback (session unbound) — $CS_D/.bionic/docs/plans/wave-01.plan.md; bind with session-poker.sh bind $CS_D/.bionic/docs/plans/wave-01.plan.md, or write this session's plan"
expect_silent "13b: …records no spend across the step boundary, and nothing on stdout" "$CS_H" "$CS_D"
expect_empty "13c: …and writes no state against the fallback plan" \
  "$(find "$CS_D/.bionic/tmp" -name 'context-spend.state' 2>/dev/null)"
bound_marker "$CS_D" "$SID" "$CS_D/.bionic/docs/plans/wave-01.plan.md"
fire "$CS_D" "$CS_H" "$CS_T"
set_step "$CS_D" 6
fire "$CS_D" "$CS_H" "$CS_T"
expect_eq "13d: the control — bound, the same tree records the boundary" "1" "$(audit_lines "$CS_H" "$CS_D")"
expect_absent "13e: …and a bound session hears no unbound advisory" "session unbound" "$HOOK_ERR"

finish
