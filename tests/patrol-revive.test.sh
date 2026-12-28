#!/bin/bash
# Tests for hooks/patrol-revive.sh, the patrol self-heal.
# Contract: stop_patrol_revive (lib/stop.sh, run by hooks/stop.sh) says a watcher that died silently in one advisory line, once, and never refuses the turn.
# Usage: bash tests/patrol-revive.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/duty-read.sh"

HOOK="${BIONIC_PATROL_REVIVE_UNDER_TEST:-${BIONIC_HOOKS_DIR}/stop.sh}"

HOOK_SRC="${BIONIC_PATROL_REVIVE_SRC_UNDER_TEST:-${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/stop.sh}"

command -v jq >/dev/null 2>&1 || { echo "patrol-revive: jq absent — suite cannot run"; exit 1; }

# Anti-vacuity: an absent hook yields rc 0 and no stdout, so prove the hook exists and parses before any arm runs.
[ -f "$HOOK" ] || { echo "patrol-revive: no hook at $HOOK — suite refuses to run"; exit 1; }
bash -n "$HOOK" || { echo "patrol-revive: $HOOK does not parse — suite refuses to run"; exit 1; }

SID="11111111-2222-3333-4444-555555555555"

# pr_page <plan> <header lines, or ""> <event>... -> a page at 15 and its run's log; the log holds the step.
pr_page() {
  local p="$1" h="$2" l i=0 e; shift 2
  mkdir -p "${p%/*}"
  printf -- '---\ncanonical_sdlc_version: 15\n%s---\n' "${h:+$h
}" > "$p"
  l="$(run_log "$p")"; mkdir -p "${l%/*}"
  for e in "$@"; do i=$((i + 1)); printf 'run/v1|ev=%s|at=2026-10-04T00:%02d:00Z\n' "$e" "$i"; done > "$l"
}

make_env() {  # -> project dir on stdout
  local dir; dir=$(mktemp -d)
  mkdir -p "$dir/.bionic/tmp" "$dir/.bionic/docs/plans"
  pr_page "$dir/.bionic/docs/plans/wave-01.plan.md" "" 'step|n=4'
  bound_marker "$dir" "$SID" "$dir/.bionic/docs/plans/wave-01.plan.md"
  printf '%s' "$dir"
}

PR_LIB_DIR_EARLY="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
pr_iso() {  # <seconds ago> -> ISO-8601 Z
  date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ
}

PR_ERRFILE="$(mktemp)"
HOOK_ERR_USER=""
fire() {  # <cwd>
  HOOK_OUT=$(jq -nc --arg c "$1" --arg s "$SID" '{session_id:$s,transcript_path:"/dev/null",cwd:$c,hook_event_name:"Stop",stop_hook_active:false}' \
    | env CLAUDE_CODE_SESSION_ID="$SID" bash "$HOOK" 2>"$PR_ERRFILE")
  HOOK_RC=$?
  HOOK_ERR_USER=$(cat "$PR_ERRFILE" 2>/dev/null)
}

section "Group 6: registration"

# Both halves are asserted: a lingering frontmatter entry fires the hook twice per turn, a missing manifest entry not at all.
if grep -q '\${CLAUDE_PLUGIN_ROOT}/hooks/stop.sh' \
     "${BIONIC_HOOKS_DIR}/hooks.json"; then
  ok "28: hooks/hooks.json registers the hook, always on"
else
  no "28: the hook is not registered in hooks/hooks.json — it would never fire"
fi

# A bare path handed to `sh -c`, as the CLI's runner does: the file needs the execute bit, which `bash "$HOOK"` hides.
sh -c "$HOOK" <<< '{"hook_event_name":"Stop"}' >/dev/null 2>&1
REGISTERED_RC=$?
if [ "$REGISTERED_RC" -ne 126 ]; then
  ok "29: the hook runs when invoked exactly as registered (bare path via sh -c, rc=$REGISTERED_RC)"
else
  no "29: rc=126 (Permission denied) invoking the hook as the manifest registers it — the tracked file lost its execute bit"
fi

section "§WATCH-LOST — a watcher killed mid-run: the next turn end notes it once for the tick, says nothing, and starts another (AC-12.2)"

# The new watcher's claim keeps the dead pid as `lost=`, so whichever hook reads first, the stop wall keeps one note for the tick, once.
# The dead watcher is a finished subshell's pid; the real watcher is ended after its first pass.
# fails-when: the turn end after a watcher's death keeps no note or prints it, notes it at a later turn end again,
# refuses the turn, or leaves the record naming the dead watcher.
WL_HOOK="${BIONIC_HOOKS_DIR}/watch.sh"
wl_record() { printf '%s/.bionic/tmp/watch-%s.state' "$1" "$SID"; }
wl_notes() { cat "$1/.bionic/tmp/watch-$SID.notes" 2>/dev/null; }
wl_lines() { printf '%s|%s' "$(wl_notes "$WL" | /usr/bin/grep -c 'died without a word')" "$HOOK_ERR_USER"; }  # <notes>|<the person's stream>
wl_watch() {  # <project> -> the real watcher on a Stop input, one pass, in that project
  local i=0 p
  jq -nc --arg c "$1" --arg s "$SID" '{session_id:$s,cwd:$c,hook_event_name:"Stop",stop_hook_active:false}' > "$1/watch.in"
  ( cd "$1" && exec env CLAUDE_CONFIG_DIR="$1/no-config" bash "$WL_HOOK" < "$1/watch.in" ) >/dev/null 2>&1 & p=$!
  until grep -qs '^pass_at=' "$(wl_record "$1")" || [ "$i" -ge 600 ]; do sleep 0.1; i=$((i + 1)); done
  kill "$p" 2>/dev/null; wait "$p" 2>/dev/null
}
wl_dead() {  # <project> -> a record that says watching over a process that has exited
  ( exit 0 ) & WL_PID=$!; wait "$WL_PID" 2>/dev/null
  printf 'state=watching\npid=%s\nstart=%s\nat=%s\n' "$WL_PID" "Thu Jan  1 00:00:00 2026" "$(pr_iso 120)" > "$(wl_record "$1")"
}
sleep 600 & WL_LIVE=$!
WL_START="$(bash -c '. "$1/alive.sh" && alive_since "$2"' _ "$PR_LIB_DIR_EARLY" "$WL_LIVE")"
[ -f "$WL_HOOK" ] && [ -n "$WL_START" ] && ok "WL0 the watcher hook is there and the live fixture has a start" \
  || no "WL0 the watcher hook or the live fixture's start is missing" "hook=$WL_HOOK start=<$WL_START>"

WL=$(make_env)
printf 'state=watching\npid=%s\nstart=%s\nat=%s\n' "$WL_LIVE" "$WL_START" "$(pr_iso 120)" > "$(wl_record "$WL")"
fire "$WL"
expect_eq "WL1 the control: over a live watcher the turn end notes and says nothing of the watch" "0|" "$(wl_lines)"

WL=$(make_env); wl_dead "$WL"
fire "$WL"; WL_OUT="$HOOK_OUT"; WL_RC=$HOOK_RC
expect_eq "WL2 the stop wall first: one note says the watcher died, and the person's stream is empty" "1|" "$(wl_lines)"
expect_contains "WL2a …naming the watcher that died" "pid $WL_PID" "$(wl_notes "$WL")"
expect_eq "WL2b …and it is no block: the turn ends" "0|" "$WL_RC|$(printf '%s' "$WL_OUT" | jq -r '.decision // empty' 2>/dev/null)"
wl_watch "$WL"
WL_STATE="$(bash -c '. "$1/patrol.sh" && watch_state "$2" "$3"' _ "$PR_LIB_DIR_EARLY" "$WL" "$SID")"
case "$WL_STATE" in stopped*|'') no "WL3 …and the turn end's watcher took the record over" "state=<$WL_STATE>" ;;
  *) ok "WL3 …and the turn end's watcher took the record over ($WL_STATE)" ;; esac
fire "$WL"
expect_eq "WL4 the next turn end does not note it again" "1|" "$(wl_lines)"

WL=$(make_env); wl_dead "$WL"; wl_watch "$WL"
expect_contains "WL5 the watcher first: its claim keeps the dead watcher's pid" "lost=$WL_PID" "$(cat "$(wl_record "$WL")")"
fire "$WL"
expect_eq "WL6 …and the stop wall still notes it, once" "1|" "$(wl_lines)"
expect_contains "WL6a …naming the watcher that died" "pid $WL_PID" "$(wl_notes "$WL")"
fire "$WL"
expect_eq "WL7 …and the next turn end does not note it again" "1|" "$(wl_lines)"
kill "$WL_LIVE" 2>/dev/null

# The header must not claim a backstop limit that cannot engage (stop_hook_active gives one block per turn); asserted as a pair so the absence rests on a proven extractor.
if grep -q 'never consecutive' "$HOOK_SRC"; then
  ok "39: the header states why the CLI's consecutive-block override cannot engage here"
else
  no "39: the header does not say why the consecutive-block override cannot engage"
fi
if grep -q 'backstop above ours is the CLI' "$HOOK"; then
  no "39b: the header still claims a backstop that cannot fire for this hook"
else
  ok "39b: …and no longer claims that backstop as its own"
fi

finish
