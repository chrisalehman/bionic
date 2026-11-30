# tests/bash-walls.prelude.sh — the fixtures, hook runner and readers bash-walls.test.sh and bash-walls-egd.test.sh
# share. A suite sets HOOK= in its own text, where the impact map reads it, and sources this before tests/lib/assert.sh,
# which refuses an `expect_*` defined in neither file; nothing here calls ok, no or section at load.

command -v jq >/dev/null 2>&1 || { echo "bash-walls: jq absent — suite cannot run"; exit 1; }

# A HOOK that names nothing is silent at exit 127, and silence is what several assertions read.
[ -f "$HOOK" ] || { echo "bash-walls: no hook at $HOOK — suite refuses to run"; exit 1; }
bash -n "$HOOK" || { echo "bash-walls: $HOOK does not parse — suite refuses to run"; exit 1; }

# `cd ""` succeeds, so a failed mktemp would make the suite's own directory the sandbox the cleanup removes.
SANDBOX="$(d="$(mktemp -d "${TMPDIR:-/tmp}/bash-walls-test.XXXXXX")" && cd "$d" && pwd -P)" \
  || { echo "bash-walls: no sandbox under ${TMPDIR:-/tmp}" >&2; exit 1; }
cleanup(){ rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="5f4e3d2c-1b0a-4998-8877-665544332211"
ACTOR="at23writer-9f8e7d6c5b4a3210"
FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME"

BW_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
[ -r "$BW_HERE/lib/plan-fixture.sh" ] && . "$BW_HERE/lib/plan-fixture.sh" \
  || { echo "bash-walls.prelude.sh: cannot load $BW_HERE/lib/plan-fixture.sh" >&2; exit 1; }
[ -r "$BW_HERE/lib/maker-stop.sh" ] && . "$BW_HERE/lib/maker-stop.sh" \
  || { echo "bash-walls.prelude.sh: cannot load $BW_HERE/lib/maker-stop.sh" >&2; exit 1; }

[ -r "$BW_HERE/lib/bash-walls-world.sh" ] && . "$BW_HERE/lib/bash-walls-world.sh" \
  || { echo "bash-walls.prelude.sh: cannot load $BW_HERE/lib/bash-walls-world.sh" >&2; exit 1; }

# bw_bind <repo> — an engaged session in <repo> bound to the plan at `active.md`.
bw_bind() {
  [ -f "$1/.bionic/tmp/engaged-$SID.state" ] || return 0
  bound_marker "$1" "$SID" "$1/.bionic/docs/plans/active.md"
}

# block_plan <repo> — a run at Step 5 with no proof of the whole run, so the evidence gate refuses every commit.
block_plan() {
  local p; p="$(plan_fixture --current 5 "$1/.bionic/docs/plans/epic-x/wave-x.plan.md" wave)" || return 1
  [ ! -f "$1/.bionic/tmp/engaged-$SID.state" ] || bound_marker "$1" "$SID" "$p"
}

# arm_roster <repo> — the roster file whose presence arms wall_background_suite_guard.
arm_roster() { : > "$1/.bionic/tmp/roster-$SID.state"; }

# mk_payload <cwd> <command> [agent_id] [run_in_background] [tool_name] [agent_type] [timeout]
# farm-out-reminder reads `agent_type` and the agent-context predicate `agent_id`; `timeout` is omitted, as the CLI
# omits it.
mk_payload() {
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" --arg a "${3:-}" \
        --arg bg "${4:-omit}" --arg t "${5:-Bash}" --arg at "${6:-}" --arg to "${7:-omit}" \
    '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:$t,
      tool_input:({command:$cmd}
                  + (if $bg == "omit" then {} else {run_in_background: ($bg == "true")} end)
                  + (if $to == "omit" then {} else {timeout: ($to | tonumber)} end)),
      tool_use_id:"toolu_01t23walls"}
     + (if $a == "" then {} else {agent_id:$a} end)
     + (if $at == "" then {} else {agent_type:$at} end)'
}

OUT=""; ERR=""; ST=0
run_hook() {  # <payload> [extra env assignments...]
  local payload="$1"; shift
  OUT=$(printf '%s' "$payload" | env HOME="$FAKE_HOME" \
          BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" \
          CLAUDE_PROJECT_DIR= "$@" bash "$HOOK" 2>"$SANDBOX/.err")
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
  return 0
}

# The verdict readers go through jq, so no test passes on a malformed wire.
json_docs()   { printf '%s' "$OUT" | jq -s 'length' 2>/dev/null; }
deny_reason() { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null; }
context_of()  { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.additionalContext // ""' 2>/dev/null; }
# has_updated_input tells a missing updatedInput from an empty timeout, which both read "".
updated_timeout_of()  { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.updatedInput.timeout // empty' 2>/dev/null; }
has_updated_input()   { printf '%s' "$OUT" | jq -e '.hookSpecificOutput.updatedInput' >/dev/null 2>&1 && echo yes || echo no; }
updated_command_of()  { printf '%s' "$OUT" | jq -r '.hookSpecificOutput.updatedInput.command // empty' 2>/dev/null; }
# line_of <regex> — the 1-based line of the first stderr line matching, or empty.
line_of()     { printf '%s\n' "$ERR" | awk -v re="$1" '$0 ~ re {print NR; exit}'; }

EG6_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
R_EG6="$(mk_repo eg6)" || { echo "bash-walls.prelude.sh: the eg6 fixture was not made" >&2; exit 1; }
H_EG6="$(git -C "$R_EG6" rev-parse HEAD)"
eg6_gate() {  # <plan text> -> ST, ERR of a main-checkout commit against the run at 15 the text stands for (eg6_world)
  eg6_world "$R_EG6" "$1"
  [ ! -f "$R_EG6/.bionic/tmp/engaged-$SID.state" ] || bound_marker "$R_EG6" "$SID" "$EG6_PAGE"
  run_hook "$(mk_payload "$R_EG6" 'git commit -m "x"')"
}
