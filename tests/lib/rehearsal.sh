# tests/lib/rehearsal.sh — the rehearsal: a small run played forward in a sandbox through the commands a real run uses,
# from the skill's invocation and the configuration put of a project with no plan, until it holds one of the states
# below, or the Verify gate of a single-rigor run.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR names the tree under test
#     . "$(dirname "$0")/lib/rehearsal.sh"          # sources tests/lib/door.sh, and with it tests/lib/world.sh
#     w="$(world_get rh-<state> rh_world <state>)"   # a suite's copy of <state> at $w/<state>; its plan's path in $w/<state>/plan
#     bash tests/lib/rehearsal.sh <state> <dir>     # the same into <dir>/<state>, from the command line; kept
# rehearse <state> <dir> builds the sandbox under <dir> (absent or empty), plays it to <state> and prints the sandbox
# plan's path. The sandbox is <dir>/project, its config <dir>/config; every command is logged with its exit, seconds and
# output in <dir>/rehearsal.log, beside a `# by hand:` line for each file written by hand. A failing command stops the
# rehearsal: its line and output go to stderr, rc 1, nothing on stdout; an unknown state is rc 2. After each command the
# run's log is kept as <dir>/logs/<n>.log and the plan's checksum before and after is a line `<label>|<before>|<after>`
# of <dir>/plan-sums. Each rehearsed ready waits for its check's own end.
# Every state starts at version 15 (_rh_fresh): Step 4 entered after Steps 0 to 3 through their puts. The states:
#   delivered        the failed-review run carried through release (the bare remote and
#                    the stand-in gh), the merge and close-out to delivered: (rehearse prints the archived plan's path)
#   failed-review    the release-waiting run, Step 8, a failing structure review, the branch merged, close-out refused
#   release-waiting  the release order carried through Steps 5 to 7 to the release approval
#   stop-rule        the build landed; a stop-rule decision put: the register holds its decide: ask
#   clean            the build landed and the release row launched: the register holds no open ask
#   single-verify    the run at rigor: single carried to the Verify gate
# The first three hold the close row and declare the real release check; each goes on from the one below it.
# The sandbox is tests/lib/door.sh's `door_project`; each command runs from its root through `door_run`, and the plugin's
# scripts, context files, skills and agents are the sandbox's own copies. Each `# by hand:` line names its kind first, one of
# RH_HAND_KINDS: prose (the person's words), record (an agent's), code, typed (the transcript's typed words and
# ListAgents answer), launch (a roster row through the production writer), plan (the orchestrator's edit of ## Tasks).
# A register, ledger line, proof, step, approval, brief or landing record is never written here: each comes from its command.
# The pull request is an outward act, so the delivered replay's remote is a bare repository (`rh_remote`) and its `gh` a
# stand-in (`rh_host`), the only `gh` on the PATH of the commands that call it.
# From the command line nothing is removed: <dir> keeps the sandbox, gate store, config and log; read it as its session
# from <dir>/<state>/project with CLAUDE_CODE_SESSION_ID=11111111-2222-4333-8444-555555555555 (WORLD_SID),
# BIONIC_GATE_DIR=<dir>/gate and CLAUDE_CONFIG_DIR=<dir>/<state>/config.
# bash 3.2.

if [ -z "${BIONIC_SCRIPTS_DIR:-}" ]; then
  BIONIC_SCRIPTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
  export BIONIC_SCRIPTS_DIR
fi
if ! type -t roster_row_fixture >/dev/null 2>&1; then
  # shellcheck source=/dev/null
  . "${BIONIC_SCRIPTS_DIR}/tests/lib/roster-row.sh" || return 1 2>/dev/null || exit 1
fi
# shellcheck source=/dev/null
type -t live_answer_body >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/live-answer.sh" || return 1 2>/dev/null || exit 1
[ -r "${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" ] && . "${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" \
  || { echo "rehearsal.sh: cannot load ${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" >&2; return 1 2>/dev/null || exit 1; }

RH_HAND_KINDS="prose record code typed launch plan"

RH_GOALS="shown · the person says from the card what they owe (record/wave-x/goal-shown.md) ; asks · every ask on the register is on the card (record/wave-x/goal-asks.md) ; walked · the walk finds nothing to fix (record/wave-x/goal-walked.md)"

rh_state_known() {
  case "${1:-}" in delivered|failed-review|release-waiting|stop-rule|clean|single-verify) return 0 ;; esac
  return 1
}

# _rh_cmdline <cmd> [args] -> the command as one shell line, `$ ` first, quoted in the C locale: under UTF-8 bash 3.2's %q
# leaves a multibyte character's lead byte raw, a line macOS awk stops at.
_rh_cmdline() { ( LC_ALL=C; printf '$'; printf ' %q' "$@"; printf '\n' ); }

_rh_sum() {
  local f="$RH_PLAN"
  [ -f "$f" ] || f="$(find "$RH_DIR/home" -path "*/$DOOR_PLAN_REL" -type f 2>/dev/null | head -1)"
  if [ -n "$f" ] && [ -f "$f" ]; then cksum < "$f" | awk '{ print $1 "-" $2 }'; else echo none; fi
}
# _rh_run <label> <cmd> [args] -> runs <cmd> from the sandbox root as the bound session, logging the label, command, exit
# and output, then keeping the run's log and the plan's checksum on each side.
_rh_run() {
  local label="$1" t0="$SECONDS" s0 n rl
  shift
  rl="$(run_log "${RH_PLAN:-}")"
  s0="$(_rh_sum)"
  door_run "${RH_CWD:-$RH_ROOT}" "$@"
  { _rh_cmdline "$@"; printf '%s\n' "$DOOR_OUT" | sed 's/^/  | /'; printf '  rc=%s  (%s, %s s)\n' "$DOOR_RC" "$label" "$((SECONDS - t0))"; } >> "$RH_LOG"
  printf '%s|%s|%s\n' "$label" "$s0" "$(_rh_sum)" >> "$RH_DIR/plan-sums"
  printf '%s|%s\n' "$label" "$(bash -c '. "$1/log.sh" && _log_copy_place "$2" || exit 0; [ -f "$_LC_COPY" ] || { echo none; exit 0; }
    cmp -s "$_LC_COPY" "$2" && echo same || echo differs' _ "$RH_PLUGIN/scripts/lib" "$rl" 2>/dev/null)" >> "$RH_DIR/copies"
  n="$(( $(ls "$RH_DIR/logs" | wc -l) + 1 ))"
  cat "$rl" > "$RH_DIR/logs/$n.log" 2>/dev/null || : > "$RH_DIR/logs/$n.log"
}
_rh_do() {
  local label="$1"
  _rh_run "$@"
  shift
  [ "$DOOR_RC" = 0 ] && return 0
  printf 'rehearse %s: %s failed (rc %s): %s\n' "$RH_STATE" "$label" "$DOOR_RC" "$*" >&2
  printf '%s\n' "$DOOR_OUT" | sed 's/^/  | /' >&2
  return 1
}
# _rh_ready <label> -> the row's ready with the line's carry (tests/lib/carry.sh): 0 only on LANDED.
_rh_ready() {
  local why
  _rh_run "$1" carry_call "$RH_REC/line" bash "$RH_PLUGIN/scripts/spawn-worktree.sh" ready
  printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q '^LANDED ' && return 0
  why="$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -m 1 -E '^(UNCARRIED|RED|CONFLICT|STALLED|GUARD|REFUSED) ')" || why="$(printf '%s\n' "$DOOR_OUT" | tail -n 1)"
  printf 'rehearse %s: %s did not land: %s\n' "$RH_STATE" "$1" "$why" >&2
  printf '%s\n' "$DOOR_OUT" | sed 's/^/  | /' >&2
  return 1
}
_rh_poker() { local l="$1"; shift; _rh_do "$l" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$RH_PLUGIN/hooks/session-poker.sh" "$@"; }
_rh_refused() {
  local label="$1"
  shift
  ! _rh_do "$label" "$@" 2>/dev/null && return 0
  printf 'rehearse %s: %s was to be refused and exited 0: %s\n' "$RH_STATE" "$label" "$*" >&2
  return 1
}
_rh_hand() { printf '# by hand: [%s] %s\n' "$1" "$2" >> "$RH_LOG"; }
_rh_sealed() { seal_fixture "$RH_PLAN" "$(run_log "$RH_PLAN")"; }
_rh_row() { _rh_addrow "$2" "$3" "the run owes it · removed by: the row" && _rh_poker "$1" task-add "${@:3}"; }
_rh_addrow() { RH_R="$1" RH_S="${3:+## $2

cause: $3
changes: none}" awk '/^## / { t = ($0 ~ /^## Tasks/) } { L[NR] = $0 } t && /^\|/ { last = NR } END { for (i = 1; i <= NR; i++) { print L[i]; if (i == last) print ENVIRON["RH_R"] }; if (ENVIRON["RH_S"] != "") print "\n" ENVIRON["RH_S"] }' \
  "$RH_PLAN" > "$RH_PLAN.t" && mv "$RH_PLAN.t" "$RH_PLAN" && { [ -z "${2:-}" ] || plan_fixture_reuse "$RH_PLAN" "${2%% *}"; } && _rh_sealed && _rh_hand plan "the row $2"; }
_rh_cell() {
  local w="$1"; shift
  awk -F'|' -v OFS='|' -v set="$*" '
    BEGIN { n = split(set, a, " "); for (i = 2; i <= n; i++) { e = index(a[i], "="); v[tolower(substr(a[i], 1, e - 1))] = substr(a[i], e + 1) } }
    /^## / { t = ($0 ~ /^## Tasks/) }
    t && /^\|/ && !nh { nh = NF; for (i = 2; i < NF; i++) { c = tolower($i); gsub(/ /, "", c); col[i] = c } }
    t && /^\|/ { r = $2; gsub(/ /, "", r); if (r == a[1]) for (i = 3; i < NF; i++) if (col[i] in v) { $i = " " v[col[i]] " "; hit++ } }
    { print } END { exit !hit }' "$RH_PLAN" > "$RH_PLAN.t" \
    && bash -c '. "$1/units.sh" 2>/dev/null && [ -z "$(units_validate "$2.t" "$2" 2>&1)" ] && mv "$2.t" "$2"' _ "$RH_PLUGIN/scripts/lib" "$RH_PLAN" \
    || { rm -f "$RH_PLAN.t"; echo "rehearse $RH_STATE: the edit of $1 was refused: $w" >&2; return 1; }
  _rh_sealed
  _rh_hand plan "$w: $*"
}
_rh_head() { git -C "$RH_ROOT" rev-parse --verify -q "refs/heads/$DOOR_BRANCH"; }
_rh_commit() { git -C "$1" add -A >/dev/null 2>&1 && git -C "$1" commit --quiet -m "$2"; }

# _rh_transcript -> the session's transcript, made empty when it is not there, where the agents' reports reach it.
_rh_transcript() {
  local proj
  proj="$CLAUDE_CONFIG_DIR/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ \
    "$RH_PLUGIN/scripts/lib" "$RH_ROOT")" || return 1
  mkdir -p "$proj" && touch "$proj/$WORLD_SID.jsonl" && printf '%s' "$proj/$WORLD_SID.jsonl"
}

# _rh_stopped <name>… -> each agent's report reaching the session, the panel read fresh listing none, each row closed.
_rh_stopped() {
  local n tr at d
  tr="$(_rh_transcript)" && at="$(date -u +%Y-%m-%dT%H:%M:%S.000Z)" || return 1
  for n; do
    d="$(/usr/bin/grep -h "|name=$n|" "$RH_ROOT"/.bionic/tmp/roster-*.state 2>/dev/null | tail -1 | tr '|' '\n' | sed -n 's/^deliverable=//p')"
    _live_answer_entry_prompt "$at" "<teammate-message teammate_id=\"$n\">$n: done, the report is $d</teammate-message>" >> "$tr" || return 1
  done
  at="${at%.000Z}.500Z"
  { _live_answer_entry_tool_use "$at" "toolu-panel-$#-$1"; _live_answer_entry_tool_result "$at" "toolu-panel-$#-$1" "$(live_answer_body)"; } >> "$tr" || return 1
  _rh_hand typed "the reports of $* and the panel the orchestrator read before closing their rows, in the session's transcript"
  for n; do _rh_do "the orchestrator closes $n's row" bash "$RH_PLUGIN/hooks/stop-orders.sh" stopped "$n" || return 1; done
}

# _rh_released <label> -> the release approved at the working head and its ask closed, as release does before its push.
_rh_released() {
  _rh_hand typed "$1"
  _rh_do "$1" bash -c '. "$1/loader.sh" && bionic_need proof.sh proof_approval_event && bionic_need owed.sh owed_close && proof_approval_event "$2" release by=rehearsal "head=$3" "said=release $4" "version=$4" \
    && OWED_ROOT="$5" OWED_PLAN="$2" owed_close approve:release release' _ "$RH_PLUGIN/scripts/lib" "$RH_PLAN" "$(_rh_head)" "$DOOR_VERSION" "$RH_ROOT"
}

_rh_land() {
  _rh_do "land $1" bash "$RH_PLUGIN/scripts/spawn-worktree.sh" land "$RH_ROOT/.worktrees/$1" --by-hand \
    --reason "the rehearsal lands $1 by hand"
}

# _rh_build_ready -> the build row written in a tree the create verb makes and landed through ready on a one-row suite.
_rh_build_ready() {
  local t="$RH_ROOT/.worktrees/T1"
  _rh_brief dw-T1 T1 || return 1
  _rh_do "the build row's tree" bash "$RH_PLUGIN/scripts/spawn-worktree.sh" create "$(_rh_head)" wt/T1 --for dw-T1 || return 1
  _rh_launch dw-T1 T1 || return 1
  printf 'rehearsal_landed() { :; }\n' >> "$t/payload/scripts/lib/english.sh"
  printf '#!/bin/bash\n. "$(dirname "$0")/lib/assert.sh"\nsection "the rehearsal holds"\nexpect_eq "one is one" 1 1\nfinish\n' \
    > "$t/tests/rehearsal-row.test.sh"
  _rh_commit "$t" "a library change and its suite" || { echo "rehearse $RH_STATE: the build's commit in .worktrees/T1 failed" >&2; return 1; }
  _rh_hand code "T1's code and its suite, committed in .worktrees/T1"
  RH_CWD="$t" _rh_ready "the build row says ready" || return 1
  printf '# T1: the build\n\nThe library change and its suite.\n' > "$RH_REC/T1.md" || return 1
  _rh_hand record "T1's report record/wave-x/T1.md"
  _rh_stopped dw-T1
}

# _rh_review <name> <question> <scope> <a> <b> <pass|fail> -> the reviewer's record and roster row (the auditor's evidence question only at double rigor).
_rh_review() {
  local nm="$1" q="$2" sc="$3" res="$6" t=bionic:critic n=0
  [ "$q" != evidence ] || [ "$(_rh_rigor)" != double ] || t=bionic:auditor
  [ "$res" = pass ] || n=1
  { printf 'reviewed: %s..%s\nquestion: %s\nresult: %s\nscope: %s\n' "$4" "$5" "$q" "$res" "$sc"
    [ "$q" != structure ] || awk -v r="$res" '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s)
      print "check: " s " " (r == "pass" ? "PASS" : "FAIL") " the build row is one line of a library and a one-row suite" }' \
      "$RH_PLUGIN/context/checks-structure.md"
    printf '\nfindings: %s\n' "$n"
    # A finding the scale sends to fix names its site at the reviewed head and how it was shown, or no row can be born of it.
    [ "$n" = 0 ] || printf 'finding: 1 S1 off payload/scripts/lib/english.sh:%s the library change is not reached by any caller\nshown: 1 grep -rn rehearsal_landed payload/scripts hooks\nsentence: 1 the change does nothing for you, as no caller reaches it\n' \
      "$(git -C "$RH_ROOT" show "$5:payload/scripts/lib/english.sh" 2>/dev/null | /usr/bin/grep -n '^rehearsal_landed()' | cut -d: -f1)"
    printf '\nThe review read the rows and found %s.\n' "$([ "$n" = 0 ] && echo nothing || echo one finding)"; } > "$RH_REC/$nm.md"
  printf '%s|questions=%s\n' "$(roster_row_fixture session="$WORLD_SID" name="$nm" agent_id="a-$nm" subagent_type="$t" \
    launched_at=2026-10-01T00:00:00Z deliverable="$RH_REC/$nm.md")" "$q" >> "$(roster_path "$RH_ROOT" "$WORLD_SID")"
  _rh_hand record "the review record record/wave-x/$nm.md"; _rh_hand launch "$nm's roster row (roster_row)"
  _rh_poker "proof-add $nm" proof-add review "record/wave-x/$nm.md" --question "$q" --reader "$nm"
}

_rh_rigor() { awk '/^---$/ { n++; next } n == 1 && /^rigor:/ { sub(/^rigor:[[:space:]]*/, ""); print; exit }' "$RH_PLAN"; }

# _rh_proven <label> -> the follower's result at the working head, read through the sandbox's own follow.sh until it is
# written, and 0 when it is green; RH_PROVEN_LOG its log. With none alive and no result the wait asks for the run as
# the tick does: at regression: 1 each landing makes a whole run due, no task is ready until it has a result, and it
# starts once the landed row's agent is closed. The deadline names the follower's
# state when no result came.
_rh_proven() {
  _rh_do "$1" bash -c '. "$1/loader.sh" && bionic_need follow.sh follow_result || exit 2
    end=$((SECONDS + $4))
    while :; do
      r="$(follow_result "$2" "$3")"; rc=$?
      case "$rc" in 0) break ;; 1) ;; *) echo "the follower'"'"'s result at $3 is unreadable"; exit 2 ;; esac
      [ "$SECONDS" -lt "$end" ] || { echo "no result at $3 in $4 s; the follower: $(follow_state "$2" "" "$3")"; exit 1; }
      case "$(follow_state "$2" "" "$3")" in running\ *) ;; *) follow_ensure "$2" >/dev/null 2>&1 ;; esac
      sleep 0.2
    done
    printf "%s\n" "$r"
    case "$r" in green[[:space:]]*) ;; *) exit 1 ;; esac' _ "$RH_PLUGIN/scripts/lib" "$RH_PLAN" "$(_rh_head)" 900 || return 1
  RH_PROVEN_LOG="$(printf '%s\n' "$DOOR_OUT" | tail -n 1 | cut -f2)"
}

# rh_prove <plan> [<head>] -> <head> (the working head when none) proven green, as the follower records its green: the
# whole run's log, its run line, the regression proof citing that log and the `follow` event. For a world whose branch
# carries no suite, where no follower can prove the version and publish, the release approval and its page
# refuse it; the rehearsal, whose branch carries one, waits on its own follower instead (`_rh_proven`).
rh_prove() {
  bash -c '. "$1/loader.sh" && bionic_need line.sh line_event && bionic_need proof.sh proof_event && bionic_need roots.sh docs_root || exit 1
    plan="$2"; h="${3:-$(line_head "$2")}"; rec="$(line_record "$plan")" && root="$(_line_root "$plan")" || exit 1
    docs="$(cd "$(docs_root "$root")" && pwd -P)" && d="$(cd "${rec%/*}" && pwd -P)" || exit 1
    rel="${d#"$docs"/}/follow-$h.log"; log="$docs/$rel"
    printf "head=%s dirty=0\ncommand: tests/run.sh\nGating: 0 passed, 0 failed\nrc=0\n" "$h" > "$log" || exit 1
    line_run_event "$rec" "log=$rel" "head=$h" dirty=0 rc=0 "sha256=$(_proof_sha256 "$log")" starter=follower || exit 1
    at="$(proof_floor_run "$log" "$plan" "$root")" && at="${at%% *}" && [ -n "$at" ] || exit 1
    proof_event "$plan" kind=regression "head=$h" "evidence=$rel" "run=$at" rc=0 \
      && line_event "$plan" follow "head=$h" result=green "log=$rel"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$1" "${2:-}" \
    || maker_stop rh_prove "no green whole run recorded at ${2:-the working head} of '$1'"
}

# _rh_verify -> the build landed, the walk registered, the follower's green at the landed head, the evidence review at
# that head, which reads both, Step 5 entered.
_rh_verify() {
  local dbl=no
  [ "$(_rh_rigor)" != double ] || dbl=yes
  _rh_build_ready || return 1
  printf '# walk\n\n| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | the build row read whole |\n\nverdict: CONFIRMED — the one criterion\n' > "$RH_REC/walk.md"
  if [ "$dbl" = yes ]; then
    printf 'CONFIRMED: the one criterion is proved\n' > "$RH_REC/audit.md"
    _rh_hand record "the walk record/wave-x/walk.md and the audit record/wave-x/audit.md"
  else
    _rh_hand record "the walk record/wave-x/walk.md"
  fi
  _rh_poker "register the walk" proof-add walk record/wave-x/walk.md || return 1
  _rh_proven "the follower proves the build head" || return 1
  _rh_review w-evidence-whole evidence whole "$RH_BASE" "$(_rh_head)" pass || return 1
  _rh_stopped w-evidence-whole || return 1
  _rh_poker "enter Step 5" current 5
}

_rh_reg_row() { _rh_row "add the regression row" '| T3 | 5 | test | the regression. The whole suite runs once. | — | 10 | REQ-1 | .bionic/docs/record/wave-x/T3.md | — |' T3; }

_rh_release_waiting() {
  local h1 qs t2
  _rh_cell "the release row moves to step 7" T2 step=7 || return 1
  _rh_reg_row || return 1
  _rh_row "add the integrate row" '| T4 | 8 | integrate | merge into main. The run reaches main by its merge. | — | 10 | REQ-1 | — | — |' T4 || return 1
  _rh_verify || return 1
  h1="$(_rh_head)"
  printf '# T3: the regression\n\nThe follower'"'"'s whole run at %s exited 0: %s.\n' "$h1" "$RH_PROVEN_LOG" > "$RH_REC/T3.md"
  _rh_hand record "the regression row's report record/wave-x/T3.md"
  _rh_tick_land "the tick lands the regression row" T3 record/wave-x/T3.md || return 1
  for qs in evidence:piece adversarial:piece structure:piece adversarial:whole structure:whole; do
    _rh_review "w-${qs%%:*}-${qs#*:}" "${qs%%:*}" "${qs#*:}" "$RH_BASE" "$h1" pass || return 1
  done
  _rh_stopped \
    w-evidence-piece w-adversarial-piece w-structure-piece w-adversarial-whole w-structure-whole || return 1
  _rh_poker "enter Step 6" current 6 || return 1
  _rh_poker "the release check at the build head" release-check || return 1
  _rh_poker "enter Step 7" current 7 || return 1
  t2="$RH_ROOT/.worktrees/T2"
  _rh_brief dw-T2 T2 && _rh_do "the release row's tree" bash "$RH_PLUGIN/scripts/spawn-worktree.sh" create "$(_rh_head)" wt/T2 --for dw-T2 \
    && _rh_launch dw-T2 T2 || return 1
  DOOR_RUNNER=_rh_note door_release "$RH_ROOT" "$t2" >/dev/null \
    || { echo "rehearse $RH_STATE: the release commit in .worktrees/T2 failed" >&2; return 1; }
  _rh_hand code "the release $DOOR_VERSION: its changelog entry (release-note's numbers) and plugin.json, committed in .worktrees/T2"
  _rh_land T2 || return 1
  door_readers "$RH_ROOT" "$(_rh_head)" || return 1; _rh_hand record "the release's five readers green at its head, as its ready over them records them"
  _rh_poker "the release check at the release head" release-check || return 1
  _rh_poker "the release approval" release-approval "$RH_PLAN"
}

_rh_note() { shift; _rh_run "the release note's numbers" "$@"; }

_rh_brief() { _rh_poker "render $2's brief for $1" brief "$2" "$1"; }

# _rh_launch <name> <row> -> the writer's roster row, as the dispatch wall writes it, confirmed by the launch recorder.
_rh_launch() {
  local u="toolu-$1"
  roster_row_fixture status=intended session="$WORLD_SID" name="$1" agent_id= subagent_type=bionic:senior-implementor \
    launched_at=2026-10-01T00:00:00Z deliverable="$RH_REC/$2.md" plan="$RH_PLAN" row="$2" tool_use_id="$u" \
    brief=".bionic/docs/record/wave-x/briefs/$1.md" brief_sum=- >> "$(roster_path "$RH_ROOT" "$WORLD_SID")" || return 1
  _rh_hand launch "$1's roster row on $2 (roster_row)"
  _rh_do "$1's launch confirmed: its dispatch event" bash -c 'printf %s "$1" | bash "$2"' _ \
    "$(jq -nc --arg s "$WORLD_SID" --arg c "$RH_ROOT" --arg n "$1" --arg u "$u" '{session_id:$s, cwd:$c, hook_event_name:"PostToolUse",
      tool_name:"Agent", tool_input:{name:$n}, tool_response:{agentId:("a-" + $n)}, tool_use_id:$u}')" "$RH_PLUGIN/hooks/execution-recorder.sh"
}


_rh_landed() {
  [ "$(bash -c '. "$1/units.sh" >/dev/null 2>&1 && units_rows "$2"' _ "$RH_PLUGIN/scripts/lib" "$RH_PLAN" 2>/dev/null \
    | awk -F'\t' -v r="$1" '$1 == r { print $10 }')" = landed ]
}
_rh_tick_land() {
  local label="$1" row="$2" rec="$3" key val n
  for n in 1 2; do
    _rh_run "$label, tick $n" bash "$RH_PLUGIN/hooks/session-poker.sh" tick
    _rh_landed "$row" && return 0
    [ "$n" = 1 ] || break
    key="$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -oE "edit the [A-Za-z-]+ cell of $row in the plan" | head -1)"; key="${key#edit the }"; key="${key%% *}"
    case "$key" in
      Files) val=".bionic/docs/$rec" ;;
      artifact) val="$rec" ;;
      *) break ;;
    esac
    printf '# not landed: %s · names: edit %s\n' "$label" "$key" >> "$RH_LOG"
    _rh_cell "the tick names the edit of $row's $key cell" "$row" "$key=$val" || return 1
  done
  printf 'rehearse %s: %s: the tick did not land %s\n' "$RH_STATE" "$label" "$row" >&2
  printf '%s\n' "$DOOR_OUT" | sed 's/^/  | /' >&2
  return 1
}

# rh_remote <project> <dir> [<branch>] -> a bare repository at <dir> holding <project>'s <branch> (main when none is
# named), named `origin` in <project>; filled by a fetch run in it, so no push is made.
rh_remote() {
  local b="${3:-main}"
  # `git -C ""` acts where the caller stands, so each must be a repository of its own before a ref is written.
  [ -n "$1" ] && [ -d "$1" ] && [ "$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$1" && pwd -P)" ] \
    || maker_stop rh_remote "'$1' is no repository of its own"
  [ -n "$2" ] && git init --quiet --bare "$2" \
    && [ "$(git -C "$2" rev-parse --absolute-git-dir 2>/dev/null)" = "$(cd "$2" && pwd -P)" ] \
    && git -C "$2" symbolic-ref HEAD "refs/heads/$b" \
    && git -C "$2" fetch --quiet "$1" "refs/heads/$b:refs/heads/$b" && git -C "$1" remote add origin "$2" \
    || maker_stop rh_remote "no bare remote of its own at '$2'"
}

# rh_host <dir> [pull] -> the stand-in for the host's CLI at <dir>/bin/gh, and RH_GHPATH: that directory, then every PATH
# entry holding no gh. Calls are appended to <dir>/bin/gh.log; requests live in <dir>/bin/gh.prs, one
# `<n>|<state>|<b>|<h>|<address>|<merge commit or ->|<draft 1 or 0>` line each. It answers as gh does of a draft: one
# is OPEN, says isDraft, and takes no merge until it is marked ready.
#   pr create --base <b> --head <h> [--draft] [...]   opens request <n> OPEN, a draft with --draft, and prints
#                                           https://example.invalid/pull/<n>
#   pr list [--head <h>] [--base <b>] [--state open|closed|merged|all] [--json <f,...>] [--jq <expr>]
#                                           the requests matching, newest first (open alone by default), as pr view's
#                                           fields in one JSON array, --jq through jq -r
#   pr view <n|address|head> [--json <f,...>] [--jq <expr>]   the request's JSON
#   pr merge <sel> --merge | --squash [--match-head-commit <c>]   merges <h> into <b> on the remote by a merge commit |
#                                           one commit; refused when <h> is not at <c>
#   pr ready <sel>                          the draft marked ready for review
#   pr close <sel>                          CLOSED, the remote unchanged
#   issue view <n> [--json <f,...>] [--jq <expr>]   issue <n>'s number and state from <dir>/bin/gh.issues, one
#                                           `<n>|<OPEN|CLOSED>` line each; an issue it holds no line for exits 1
#   issue close <n> [--comment <text>]      issue <n> CLOSED
#   issue comment <n> --body <text>         the comment's address, issue <n> as it was
#   auth token --user <u>                   the token of <u>'s `<u> <token>` line in <dir>/bin/gh.accounts, else exit 1
# Each call's GH_TOKEN (`-` when none) and verb are appended to <dir>/bin/gh.token.
# A merge sets MERGED and the new tip as the merge commit, made in a scratch clone of the calling repository's `origin`;
# with `pull`, the calling repository's <b> is then moved to the remote's. With <dir>/bin/gh.fail present, every call
# prints that file on stderr and exits 1.
rh_host() {
  local d
  mkdir -p "$1/bin" || return 1
  rm -f "$1/bin/gh.pull"; [ "${2:-}" != pull ] || : > "$1/bin/gh.pull" || return 1
  cat > "$1/bin/gh" <<'GH'
#!/bin/bash
me="$(cd "$(dirname "$0")" && pwd -P)"; db="$me/gh.prs"
printf '%s\n' "$*" >> "$me/gh.log"; printf '%s %s %s\n' "${GH_TOKEN:--}" "${1:-}" "${2:-}" >> "$me/gh.token"
[ ! -f "$me/gh.fail" ] || { cat "$me/gh.fail" >&2; exit 1; }
touch "$db"
want() {  # <selector> -> the request's line: by number, by address, else the newest naming the selector as its head
  awk -F'|' -v s="$1" '$1 == s || $5 == s { l = $0 } $4 == s && l == "" { h = $0 } END { if (l == "") l = h; if (l != "") print l; else exit 1 }' "$db"
}
put() {  # <n> <state> <merge> [<draft>] -> the request's line rewritten
  awk -F'|' -v OFS='|' -v n="$1" -v s="$2" -v m="$3" -v d="${4:-}" '$1 == n { $2 = s; $6 = m; if (d != "") $7 = d } { print }' "$db" > "$db.n" && mv "$db.n" "$db"
}
verb="${1:-} ${2:-}"; shift 2 2>/dev/null
case "$verb" in
  "pr create")
    b=""; h=""; d=0
    while [ $# -gt 0 ]; do case "$1" in --base) b="$2"; shift ;; --head) h="$2"; shift ;; --draft|-d) d=1 ;; --title|--body) shift ;; esac; shift; done
    [ -n "$b" ] && [ -n "$h" ] || { echo "stand-in: pr create needs --base and --head" >&2; exit 1; }
    n=$(( $(wc -l < "$db") + 1 ))
    printf '%s|OPEN|%s|%s|https://example.invalid/pull/%s|-|%s\n' "$n" "$b" "$h" "$n" "$d" >> "$db"
    echo "https://example.invalid/pull/$n" ;;
  "pr list")
    b=""; h=""; st=open; f=""; q=""
    while [ $# -gt 0 ]; do case "$1" in --base|-B) b="$2"; shift ;; --head|-H) h="$2"; shift ;; --state|-s) st="$2"; shift ;; --json) f="$2"; shift ;; --jq|-q) q="$2"; shift ;; esac; shift; done
    st="$(printf '%s' "$st" | tr '[:lower:]' '[:upper:]')"
    o="$(awk -F'|' -v b="$b" -v h="$h" -v s="$st" '(b == "" || $3 == b) && (h == "" || $4 == h) && (s == "ALL" || $2 == s)' "$db" \
      | jq -Rnc '[inputs | split("|") | {number: (.[0] | tonumber), state: .[1], url: .[4], baseRefName: .[2], headRefName: .[3],
          mergeCommit: (if .[5] == "-" then null else {oid: .[5]} end), isDraft: (.[6] == "1")}] | reverse')"
    [ -z "$f" ] || o="$(printf '%s' "$o" | jq -c --arg f "$f" '[.[] | . as $o | [$f | split(",")[] | {(.): $o[.]}] | add]')"
    if [ -n "$q" ]; then printf '%s' "$o" | jq -r "$q"; else printf '%s\n' "$o"; fi ;;
  "pr view")
    l="$(want "${1:-}")" || { echo "no pull requests found for ${1:-}" >&2; exit 1; }; shift
    f=""; q=""
    while [ $# -gt 0 ]; do case "$1" in --json) f="$2"; shift ;; --jq|-q) q="$2"; shift ;; esac; shift; done
    IFS='|' read -r n s b h u m d <<< "$l"
    o="$(jq -cn --argjson n "$n" --arg s "$s" --arg b "$b" --arg h "$h" --arg u "$u" --arg m "$m" --arg d "$d" \
      --arg o "$(git ls-remote origin "refs/heads/$h" 2>/dev/null | cut -f1)" \
      '{number: $n, state: $s, url: $u, baseRefName: $b, headRefName: $h, headRefOid: $o, mergeCommit: (if $m == "-" then null else {oid: $m} end),
        isDraft: ($d == "1")}')"
    [ -z "$f" ] || o="$(printf '%s' "$o" | jq -c --arg f "$f" '. as $o | [$f | split(",")[] | {(.): $o[.]}] | add')"
    if [ -n "$q" ]; then printf '%s' "$o" | jq -r "$q"; elif [ -n "$f" ]; then printf '%s\n' "$o"; else printf '%s\t%s\n' "$s" "$u"; fi ;;
  "pr merge")
    l="$(want "${1:-}")" || { echo "no pull requests found for ${1:-}" >&2; exit 1; }; shift
    how=""; at=""; while [ $# -gt 0 ]; do case "$1" in --merge|--squash) how="${1#--}" ;; --match-head-commit) at="$2"; shift ;; esac; shift; done
    [ -n "$how" ] || { echo "stand-in: pr merge takes --merge or --squash" >&2; exit 1; }
    IFS='|' read -r n s b h u m d <<< "$l"
    [ "$s" = OPEN ] || { echo "stand-in: pull request #$n is $s" >&2; exit 1; }
    [ "$d" != 1 ] || { echo "Pull request #$n is still a draft" >&2; exit 1; }
    r="$(git remote get-url origin)" || exit 1
    w="$(mktemp -d "${TMPDIR:-/tmp}/gh-merge.XXXXXX")" || exit 1
    g() { git -C "$w" -c commit.gpgsign=false "$@"; }
    git clone --quiet --branch "$b" "$r" "$w" && g fetch --quiet origin "refs/heads/$h" || { rm -rf "$w"; exit 1; }
    [ "${at:-$(g rev-parse FETCH_HEAD)}" = "$(g rev-parse FETCH_HEAD)" ] \
      || { echo "GraphQL: Head branch was modified. Review and try the merge again. (mergePullRequest)" >&2; rm -rf "$w"; exit 1; }
    case "$how" in
      merge) g merge --quiet --no-ff -m "Merge pull request #$n from $h" FETCH_HEAD ;;
      squash) g merge --quiet --squash FETCH_HEAD >/dev/null && g commit --quiet -m "$h (#$n)" ;;
    esac && g push --quiet origin "HEAD:refs/heads/$b" || { rm -rf "$w"; exit 1; }
    m="$(git -C "$w" rev-parse HEAD)"; rm -rf "$w"
    put "$n" MERGED "$m"
    [ ! -f "$me/gh.pull" ] || git fetch --quiet origin "refs/heads/$b:refs/heads/$b" || exit 1
    echo "merged pull request #$n ($how) into $b at $m" ;;
  "pr ready")
    l="$(want "${1:-}")" || { echo "no pull requests found for ${1:-}" >&2; exit 1; }
    IFS='|' read -r n s b h u m d <<< "$l"
    put "$n" "$s" "$m" 0
    echo "Pull request #$n is marked as \"ready for review\"" ;;
  "pr close")
    l="$(want "${1:-}")" || { echo "no pull requests found for ${1:-}" >&2; exit 1; }
    IFS='|' read -r n s b h u m d <<< "$l"
    put "$n" CLOSED -
    echo "closed pull request #$n" ;;
  "issue view")
    s="$(awk -F'|' -v n="${1:-}" '$1 == n { print $2; exit }' "$me/gh.issues" 2>/dev/null)"
    [ -n "$s" ] || { echo "GraphQL: Could not resolve to an issue or pull request with the number of ${1:-}." >&2; exit 1; }
    o="$(jq -cn --arg n "$1" --arg s "$s" '{number: ($n | tonumber), state: $s}')"; shift; q=""
    while [ $# -gt 0 ]; do case "$1" in --jq|-q) q="$2"; shift ;; esac; shift; done
    if [ -n "$q" ]; then printf '%s' "$o" | jq -r "$q"; else printf '%s\n' "$o"; fi ;;
  "issue close"|"issue comment")
    n="${1:-}"; [ -n "$(awk -F'|' -v n="$n" '$1 == n' "$me/gh.issues" 2>/dev/null)" ] \
      || { echo "GraphQL: Could not resolve to an issue or pull request with the number of $n." >&2; exit 1; }
    [ "$verb" = "issue close" ] || { echo "https://example.invalid/issues/$n#issuecomment-1"; exit 0; }
    awk -F'|' -v OFS='|' -v n="$n" '$1 == n { $2 = "CLOSED" } { print }' "$me/gh.issues" > "$me/gh.issues.n" && mv "$me/gh.issues.n" "$me/gh.issues"
    echo "Closed issue #$n" ;;
  "auth token")
    u=""; while [ $# -gt 0 ]; do case "$1" in --user|-u) u="$2"; shift ;; esac; shift; done
    t="$(awk -v u="$u" '$1 == u { print $2; exit }' "$me/gh.accounts" 2>/dev/null)"
    [ -n "$u" ] && [ -n "$t" ] || { echo "no oauth token found for github.com account $u" >&2; exit 1; }
    echo "$t" ;;
  *) echo "stand-in: no answer for $verb" >&2; exit 1 ;;
esac
GH
  chmod +x "$1/bin/gh" || return 1
  RH_GHPATH="$1/bin"
  for d in $(printf '%s\n' "$PATH" | tr ':' ' '); do
    case "$d" in "$BIONIC_SCRIPTS_DIR"*) continue ;; esac
    [ -x "$d/gh" ] || RH_GHPATH="$RH_GHPATH:$d"
  done
}

# rh_yes <project> <session> <request> <commit> -> the merge of <request> at <commit> put to the person, who says yes: the
# record is the one the gate's hook, and the hook after a command that ran, make of it.
rh_yes() {
  local h
  for h in PreToolUse/bash-walls PostToolUse/execution-recorder; do
    jq -n --arg c "$1" --arg s "$2" --arg e "${h%/*}" --arg x "gh pr merge $3 --merge --match-head-commit $4" \
      '{session_id:$s, cwd:$c, hook_event_name:$e, tool_name:"Bash", tool_use_id:"toolu_yes", tool_input:{command:$x}}' \
      | (cd "$1" && HOME="$1.home" CLAUDE_CONFIG_DIR="$1.home/.claude" CLAUDE_CODE_SESSION_ID="$2" CLAUDE_PROJECT_DIR="$1" \
          bash "$BIONIC_HOOKS_DIR/${h#*/}.sh") >/dev/null 2>&1
  done
}

_rh_replay() {
  local dir="$1" t f h b
  printf '# replay: from failed-review, through the verbs to delivered:\n' >> "$RH_LOG"
  _rh_stopped w-structure-whole-2 || return 1
  _rh_review w-adversarial-whole-2 adversarial whole "$RH_BASE" "$(_rh_head)" fail || return 1
  _rh_stopped w-adversarial-whole-2 || return 1
  for f in structure adversarial; do
    _rh_poker "the $f cause called to be fixed" finding-move "record/wave-x/w-$f-whole-2.md#1" fix --why 'the change reaches no caller' || return 1
  done
  _rh_addrow '| T5 | 4 | build | Answer the finding of both failed reviews. A caller reaches the library change. The caller and the library agree again. · born: review | — | 10 | REQ-1 | payload/scripts/lib/english.sh, tests/rehearsal-row.test.sh | — |' T5 'no caller reaches the library change · removed by: a caller' \
    && _rh_cell "the release row waits on the fix" T2 deps=T5 && _rh_cell "the integrate row waits on the fix" T4 deps=T5 \
    && { [ "${DOOR_LIVE_ROW:-}" != 1 ] || _rh_cell "the close row waits on the fix" T9 deps=T5; } \
    && _rh_poker "the fix row born of the finding" task-add T5 --born 'record/wave-x/w-structure-whole-2.md#1,record/wave-x/w-adversarial-whole-2.md#1' || return 1
  b="$(_rh_head)"
  _rh_brief w-T5 T5 || return 1
  _rh_do "the fix row's tree" bash "$RH_PLUGIN/scripts/spawn-worktree.sh" create "$(_rh_head)" wt/T5 --for w-T5 || return 1
  _rh_launch w-T5 T5 || return 1
  t="$RH_ROOT/.worktrees/T5"; f="$t/tests/rehearsal-row.test.sh"
  printf '#!/bin/bash\n. "$(dirname "$0")/lib/assert.sh"\n. "$(dirname "$0")/../payload/scripts/lib/english.sh"\nsection "the rehearsal holds"\nexpect_eq "one is one" 1 1\nexpect_eq "a caller reaches the library change" 0 "$(rehearsal_landed; echo $?)"\nfinish\n' > "$f" \
    && _rh_commit "$t" "a caller reaches the library change" \
    || { echo "rehearse $RH_STATE: the fix's commit in .worktrees/T5 failed" >&2; return 1; }
  _rh_hand code "T5's suite, a caller of the library change, committed in .worktrees/T5"
  # A landing reads the record of a review finding's fix for its class and its planted case, so it is written before ready.
  printf '# T5: the fix\n\nThe suite calls rehearsal_landed, so the library change has a caller.\n\nclass: %s\nplanted: %s\n' \
    'a library function no caller reaches, listed by searching payload and tests for each function added' \
    'the library without the function, its caller kept — tests/rehearsal-row.test.sh' > "$RH_REC/T5.md" || return 1
  _rh_hand record "T5's report record/wave-x/T5.md"
  RH_CWD="$t" _rh_ready "the fix row says ready" || return 1
  _rh_stopped w-T5 || return 1
  _rh_proven "the fix is proven" || return 1
  _rh_poker "the release check at the fix's head" release-check || return 1
  _rh_review w-evidence-whole-2 evidence whole "$RH_BASE" "$(_rh_head)" pass \
    && _rh_review w-structure-fix structure piece "$b" "$(_rh_head)" pass \
    && _rh_review w-adversarial-fix adversarial piece "$b" "$(_rh_head)" pass \
    && _rh_stopped w-evidence-whole-2 w-structure-fix w-adversarial-fix || return 1
  _rh_poker "the release approval at the fix's head" release-approval "$RH_PLAN" || return 1
  _rh_poker "the integrate row reads the pull request's facts" pr-facts || return 1
  printf '# A caller reaches the library change\n\n## Summary\n\nThe release answers the structure finding its review failed: a caller reaches the library change.\n\n## What changed\n\n- tests/rehearsal-row.test.sh calls rehearsal_landed in payload/scripts/lib/english.sh.\n\n## Upgrade notes\n\nNone.\n' \
    > "$RH_REC/pr-summary.md" || return 1
  _rh_hand record "the pull request's summary record/wave-x/pr-summary.md: its title line, ## Summary, ## What changed and ## Upgrade notes"
  _rh_poker "the integrate row renders the entry's reviews part" reviews-part T4 || return 1
  { [ -d "$dir/remote.git" ] || rh_remote "$RH_ROOT" "$dir/remote.git"; } && rh_host "$dir" pull \
    || { echo "rehearse $RH_STATE: the bare remote or the stand-in gh could not be made under $dir" >&2; return 1; }
  _rh_do "the gh on the integrate row's PATH" env PATH="$RH_GHPATH" bash -c 'type -a gh' || return 1
  _rh_do "the user's yes to release: approved, pushed and the pull request opened" env PATH="$RH_GHPATH" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$RH_PLUGIN/hooks/session-poker.sh" release "$DOOR_VERSION" || return 1
  h="$DOOR_OUT"
  printf '# T4: the pull request\n\n    session-poker.sh release %s\n\n%s\n' "$DOOR_VERSION" "$h" > "$RH_REC/T4-pr.md" || return 1
  _rh_hand record "T4's report record/wave-x/T4-pr.md: the release verb's command and what it printed"
  rh_yes "$RH_ROOT" "$WORLD_SID" "$DOOR_BRANCH" "$(_rh_head)"
  _rh_do "the person merges the pull request" env PATH="$RH_GHPATH" gh pr merge "$DOOR_BRANCH" --merge || return 1
  _rh_do "close-out, the tail" env HOME="$dir/home" BIONIC_CLAUDE_HOME="$dir/home/.claude" PATH="$RH_GHPATH" \
    bash "$RH_PLUGIN/scripts/close-out.sh" "$RH_PLAN" run || return 1
  f="$(find "$dir/home" -path "*/$DOOR_PLAN_REL" -type f 2>/dev/null | head -1)"
  [ -n "$f" ] || { echo "rehearse $RH_STATE: close-out ran and no archived plan holds $DOOR_PLAN_REL under $dir/home" >&2; return 1; }
  RH_PLAN="$f"
}

_rh_put() { _rh_poker "put $1 for approval" put "$1"; }
_rh_approve() { _rh_poker "approve $1" approve "$1"; }

# rh_play <plan's page> <requirements> <spec> <plan's rows> -> RH_PLAN's run from the skill's invocation to Step 4, each
# step ending on its put, approval and advance; the specs beside the plan's epic.
rh_play() {
  local e="${RH_PLAN%/*}" w="${RH_PLAN##*/}" s d
  w="${w%.plan.md}"; s="${e%/plans/*}/specs/${e##*/}"; d="${s#"$RH_ROOT"/.bionic/docs/}/$w"
  _rh_do "the skill is invoked: the session engages" bash -c 'printf %s "$1" | bash "$2"' _ \
    "$(jq -nc --arg s "$WORLD_SID" --arg c "$RH_ROOT" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Skill", tool_input:{skill:"bionic:canonical-sdlc"}}')" \
    "$RH_PLUGIN/hooks/engage.sh" || return 1
  mkdir -p "$e" "$s" && printf '%s' "$1" > "$RH_PLAN" || return 1
  _rh_sealed
  _rh_hand prose "the plan's page at Step 0, ${RH_PLAN#"$RH_ROOT"/}"
  _rh_poker "the plan binds the session" bind "$RH_PLAN" || return 1
  _rh_put step0 && _rh_approve step0 && _rh_poker "enter Step 1" current 1 || return 1
  printf '%s' "$2" > "$s/$w.requirements.md" && _rh_hand prose "the requirements, $d.requirements.md" || return 1
  _rh_put step1 && _rh_approve step1 && _rh_poker "enter Step 2" current 2 || return 1
  printf '%s' "$3" > "$s/$w.spec.md" && _rh_hand prose "the spec, $d.spec.md" || return 1
  _rh_put step2 && _rh_approve step2 && _rh_poker "enter Step 3" current 3 || return 1
  printf '%s' "$4" >> "$RH_PLAN" && plan_fixture_reuse "$RH_PLAN" || return 1
  _rh_sealed
  _rh_hand prose "the plan's Step-3 prose: its rows and its Eval design"
  _rh_put plan && _rh_approve plan && _rh_poker "enter Step 4" current 4
}

# _rh_fresh <rigor> -> the rehearsal's pages, played.
_rh_fresh() {
  local p0 rq sp rw lr="" le="" les="" lq="" ls="" th="" ts="" t1="" lt=""
  if [ "${DOOR_LIVE_ROW:-}" = 1 ]; then
    lr='
| T9 | 9 | close | the close. The run reads its own measure last. | — | 10 | REQ-2 | .bionic/docs/record/wave-x/continuation.md | — |'
    le='
| REQ-2 | the close reads its measure | AC-2.1 | live | `bash payload/hooks/session-poker.sh landing-report --hand-holds` at the close → `total=0` | the close reads above zero |'
    les='
| REQ-2 | the close reads its measure | AC-2.1 | live | `tests/run.sh --only rehearsal-row.test.sh` new § MEASURE → the close reads `total=0` | the close reads above zero |'
    lq='

## The close

The run reads its own measure last.

### REQ-2 — the close reads its measure

The close reads the run'"'"'s hand-holds.

provenance: user 2026-11-12 "the close reads its measure"
- AC-2.1 the close reads its own measure. Fails when: the close reads above zero.'
    ls='
- **`payload/scripts/close-out.sh`** reads the measure at the close. (D1; REQ-2)'
    th=' Task |'; ts='---|'; t1=' — |'; lt=' T9 |'
  fi
  # The planner names the merge branch and three goals measured by records: one written passing, one failing, one never written.
  IFS= read -r -d '' p0 <<PLAN || :
---
working-branch: $DOOR_BRANCH
integration-branch: main
goals: $RH_GOALS
base-sha: $RH_BASE
release: $DOOR_VERSION
rigor: $1
regression: 1
fix-forecast: 3
scale: wave
architecture: exempt
architecture-reason: small
adrs: none: the run decides nothing durable
canonical_sdlc_version: 15
---
# a rehearsed run

## Goal

One library change, released.
PLAN
  IFS= read -r -d '' rq <<REQ || :
---
working-branch: $DOOR_BRANCH
integration-branch: main
---
# wave x · requirements

## Goal

One library change, released.

## Not Doing

- A second change: one is enough to rehearse.

## The change

The run ships one change.

### REQ-1 — the library change

The library gains one function, and a suite proves it.

provenance: user 2026-11-12 "rehearse a run"
- AC-1.1 the library change holds. Fails when: the build row's suite is red.$lq
REQ
  IFS= read -r -d '' sp <<SPEC || :
---
working-branch: $DOOR_BRANCH
integration-branch: main
---
# wave x · spec

## Goal

Answer the requirements with one function.

## Design

### 1. Domain model

- **The change** — one function in a library.

### 2. Component boundaries and interfaces

- **\`payload/scripts/lib/english.sh\`** owns the function. (D1; REQ-1)$ls

### 3. Ownership table

| concept | owning module (SSoT) | reuses | rendering surfaces | agreement test |
|---|---|---|---|---|
| the change | \`payload/scripts/lib/english.sh\` | none fits: new | none | \`tests/rehearsal-row.test.sh\` |

### 4. Rejected alternatives

- No change — lost: nothing to rehearse.

### 5. Assumptions

- The library is sourced by its callers.

### Decisions

- **D1 — one function** (D1; REQ-1)

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | the build row's suite | AC-1.1 | hermetic | \`rehearsal-row.test.sh\` new § ROW | the build row's suite is red |$les
SPEC
  IFS= read -r -d '' rw <<PLAN || :

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | a library change. One function and its suite. | — | 10 | REQ-1 | payload/scripts/lib/english.sh, tests/rehearsal-row.test.sh | — |
| T2 | 4 | doc | the release $DOOR_VERSION. Its changelog entry and version. | — | 10 | REQ-1 | CHANGELOG.md, payload/.claude-plugin/plugin.json | — |$lr

## Test design

| Requirement | Approach | Criterion | Test type | Test | Fails when |$th
|---|---|---|---|---|---|$ts
| REQ-1 | the build row's suite | AC-1.1 | hermetic | \`rehearsal-row.test.sh\` | the build row's suite is red |$t1${le:+$le$lt}
PLAN
  rh_play "$p0" "$rq" "$sp" "$rw"
}

_rh_prev() { case "$1" in failed-review) echo release-waiting ;; delivered) echo failed-review ;; esac; }
_rh_stages() { [ -z "$(_rh_prev "$1")" ] || _rh_stages "$(_rh_prev "$1")" || return 1; _rh_stage "$1"; }
_rh_stage() {
  case "$1" in
    clean) _rh_build_ready && _rh_brief dw-T2 T2 && _rh_launch dw-T2 T2 ;;
    single-verify) _rh_cell "the release row moves to step 7" T2 step=7 && _rh_reg_row && _rh_verify ;;
    stop-rule)
      _rh_build_ready && _rh_poker "put D1" decisions put D1 'stop the run: the release row waits until the user rules on going on' "${PUT_PARTS[@]}" ;;
    release-waiting) _rh_release_waiting ;;
    failed-review)
      _rh_released "the release approved at its head" && _rh_poker "enter Step 8" current 8 \
        && _rh_review w-structure-whole-2 structure whole "$RH_BASE" "$(_rh_head)" fail \
        && _rh_do "merge the working branch into main" git -C "$RH_ROOT" fetch --quiet . "$DOOR_BRANCH:main" \
        && _rh_refused "close-out, refused on the failing review" env HOME="$RH_DIR/home" BIONIC_CLAUDE_HOME="$RH_DIR/home/.claude" \
          bash "$RH_PLUGIN/scripts/close-out.sh" "$RH_PLAN" run ;;
    delivered) _rh_replay "$RH_DIR" ;;
  esac
}

# rh_world <dir> <state> -> <state> rehearsed into <dir>/<state>, its plan's path in <dir>/<state>/plan: world_get's
# builder. A state with one before it continues from a copy of that state's world.
rh_world() {
  local d="$1/$2" p w
  export BIONIC_GATE_DIR="$d/gate" BIONIC_VERB_LOG="$d/verbs.log" DOOR_SEEN="$d/door-seen"
  p="$(_rh_prev "$2")"
  if [ -n "$p" ]; then
    w="$(world_get "rh-$p" rh_world "$p")" && rh_world_relocate "$w/$p" "$d" && rm -rf "$w" "$w.log" || return 1
  fi
  mkdir -p "$d" && rehearse "$2" "$d" ${p:+--from} > "$d/plan.tmp" && mv "$d/plan.tmp" "$d/plan"
}

# rh_world_relocate <old> <new> -> door_relocate, then the keys a rehearsal adds moved too: the transcript folder named
# for its project's path, and the gate's cost records named for its repository's.
rh_world_relocate() {
  door_relocate "$1" "$2" && (
    o="$(cd "$1" && pwd -P)" && n="$(cd "$2" && pwd -P)" && . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/loader.sh" \
      && bionic_need detect.sh project_slug && bionic_need gate.sh _gate_project || exit 1
    find "$n" -name .git -type d -prune | while IFS= read -r g; do
      t="${g%/.git}"; so="$(project_slug "$o${t#"$n"}")" && sn="$(project_slug "$t")" && ko="$(_gate_project "$o${t#"$n"}")" \
        && kn="$(_gate_project "$t")" || exit 1
      find "$n" -type d -path "*/projects/$so" -prune | while IFS= read -r p; do mv "$p" "${p%/*}/$sn" || exit 1; done || exit 1
      { LC_ALL=C /usr/bin/grep -rlF --exclude-dir=.git -- "$so" "$n" 2>/dev/null || :; } | while IFS= read -r f; do
        WO="$so" WN="$sn" LC_ALL=C perl -0777 -pi -e 's/\Q$ENV{WO}\E/$ENV{WN}/g' "$f" || exit 1
      done || exit 1
      find "$n" -type f -path "*/cost/$ko%*" | while IFS= read -r f; do mv "$f" "${f%/*}/$kn%${f##*/"$ko"%}" || exit 1; done
    done
  )
}

# rehearse <state> <dir> [--from]: with --from, <dir> holds the state before <state>, and the rehearsal goes on from it.
rehearse() {
  local state="${1:-}" dir="${2:-}" from="${3:-}" built rigor=double DOOR_LIVE_ROW="${DOOR_LIVE_ROW:-}"
  rh_state_known "$state" || { echo "rehearse: no state '$state': delivered, failed-review, release-waiting, stop-rule, clean or single-verify" >&2; return 2; }
  [ -n "$dir" ] && { [ -z "$from" ] || [ "$from" = --from ]; } || { echo "rehearse: name a directory, then --from or nothing" >&2; return 2; }
  mkdir -p "$dir" && dir="$(cd "$dir" && pwd -P)" || return 1
  RH_STATE="$state"; RH_LOG="$dir/rehearsal.log"; RH_DIR="$dir"
  # A rehearsed landing asks the gate, so the world is a quiet machine planted through the readers' pins; callers run
  # rehearse in a subshell so nothing leaks.
  export BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0
  # The states a close can follow carry the close row from the start, so each continues from the one before it.
  case "$state" in release-waiting|failed-review|delivered) DOOR_LIVE_ROW=1 ;; esac
  if [ -n "$from" ]; then
    RH_ROOT="$dir/project"; RH_PLUGIN="$RH_ROOT/payload"; RH_PLAN="$RH_ROOT/$DOOR_PLAN_REL"; RH_REC="$RH_ROOT/.bionic/docs/record/wave-x"
    RH_BASE="$(sed -n 's/^base-sha: //p' "$RH_PLAN" 2>/dev/null | head -1)"
    [ -n "$(_rh_prev "$state")" ] && [ -n "$RH_BASE" ] && [ -s "$RH_LOG" ] \
      || { echo "rehearse $state: $dir holds no state to go on from" >&2; return 1; }
    export CLAUDE_CONFIG_DIR="$dir/config"
    printf '# rehearse %s: goes on from a copy of %s\n' "$state" "$(_rh_prev "$state")" >> "$RH_LOG"
    _rh_stage "$state" || return 1
    printf '%s\n' "$RH_PLAN"
    return 0
  fi
  : > "$RH_LOG"; : > "$dir/plan-sums"; : > "$dir/copies"; mkdir -p "$dir/logs" || return 1
  [ "$state" != single-verify ] || rigor=single
  built="$(door_project "$dir/project")" || { echo "rehearse $state: door_project failed under $dir" >&2; return 1; }
  RH_ROOT="${built% *}"; RH_PLUGIN="$RH_ROOT/payload"; RH_BASE="${built##* }"
  RH_PLAN="$RH_ROOT/$DOOR_PLAN_REL"
  RH_REC="$RH_ROOT/.bionic/docs/record/wave-x"
  # The plugin's context files, skills and agents go beside its scripts, excluded from the sandbox's git so they never enter the range.
  cp -R "$BIONIC_SCRIPTS_DIR/payload/context" "$RH_ROOT/payload/context" && cp -R "$BIONIC_SCRIPTS_DIR/skills" "$BIONIC_SCRIPTS_DIR/agents" "$RH_ROOT/" \
    && printf 'payload/context/\nskills/\nagents/\n' >> "$RH_ROOT/.git/info/exclude" \
    || { echo "rehearse $state: the plugin's context files, skills and agents could not be laid beside its scripts" >&2; return 1; }
  # A project's config is its person's words. The close and the states it follows are judged by the real release
  # check; the other states declare the name scan alone.
  if [ "$DOOR_LIVE_ROW" = 1 ]; then
    printf 'release-check: bash tests/lib/release-check.sh %s\n' "$RH_ROOT-names.list" > "$RH_ROOT/.bionic/config.yaml"
    _rh_hand prose "the project's .bionic/config.yaml, declaring its real release check, tests/lib/release-check.sh"
  else
    printf 'release-check: bash tests/lib/name-scan.sh %s\n' "$RH_ROOT-names.list" > "$RH_ROOT/.bionic/config.yaml"
    _rh_hand prose "the project's .bionic/config.yaml, declaring the name scan as its release check"
  fi
  export CLAUDE_CONFIG_DIR="$dir/config"
  mkdir -p "$CLAUDE_CONFIG_DIR/bionic" "$dir/home/.claude"
  printf '# rehearse %s: door_project built %s at %s, with no plan and no session bound\n' "$state" "$RH_ROOT" "$RH_BASE" >> "$RH_LOG"
  _rh_fresh "$rigor" || return 1
  printf '# the card read\n\nverdict: pass\n' > "$RH_REC/goal-shown.md" \
    && printf '# the asks checked\n\nverdict: fail\n' > "$RH_REC/goal-asks.md" || return 1
  _rh_hand record "the goal records record/wave-x/goal-shown.md (verdict: pass) and record/wave-x/goal-asks.md (verdict: fail)"
  _rh_stages "$state" || return 1
  printf '%s\n' "$RH_PLAN"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  set -uo pipefail
  rh_state_known "${1:-}" && [ -n "${2:-}" ] \
    || { echo "usage: bash tests/lib/rehearsal.sh <delivered|failed-review|release-waiting|stop-rule|clean|single-verify> <dir>" >&2; exit 2; }
  mkdir -p "$2" && WORLD_ROOT="$(cd "$2" && pwd -P)" || exit 1
  case "$WORLD_ROOT/" in
    "$BIONIC_SCRIPTS_DIR"/*) echo "rehearsal.sh: $WORLD_ROOT lies inside the plugin tree $BIONIC_SCRIPTS_DIR — name a directory outside it" >&2; exit 2 ;;
  esac
  export WORLD_ROOT WORLD_SID="11111111-2222-4333-8444-555555555555"
  export BIONIC_GATE_DIR="$WORLD_ROOT/gate" BIONIC_VERB_LOG="$WORLD_ROOT/verbs.log"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
fi

# The working branch is shaped as the wave scale asks (wave/<NN>-<slug>), which the close's census reads.
DOOR_BRANCH="wave/01-x"
# shellcheck source=/dev/null
. "${BIONIC_SCRIPTS_DIR}/tests/lib/door.sh" || return 1 2>/dev/null || exit 1
. "${BIONIC_SCRIPTS_DIR}/tests/lib/carry.sh" || return 1 2>/dev/null || exit 1
# shellcheck source=/dev/null
declare -F seal_fixture >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/seal-fixture.sh" || return 1 2>/dev/null || exit 1
declare -F plan_fixture_reuse >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/plan-fixture.sh" || return 1 2>/dev/null || exit 1

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  rehearse "$1" "$WORLD_ROOT/$1"
  exit $?
fi
