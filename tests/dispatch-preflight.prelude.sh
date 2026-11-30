# tests/dispatch-preflight.prelude.sh — sourced by the four dispatch-preflight shards. Not a suite: an edit here reaches
# these four suites and not the whole roster. The first part is the shared prelude; the second holds what a section defines
# and another shard reads, each block headed by its section. tests/lib/impact.sh takes a `tests/*.prelude.sh` as a
# transitive hop, so every path named here reaches each shard.

DP_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=/dev/null
declare -F seal_fixture >/dev/null 2>&1 || { [ -r "$DP_HERE/lib/seal-fixture.sh" ] && . "$DP_HERE/lib/seal-fixture.sh"; } \
  || { echo "dispatch-preflight.prelude.sh: cannot load $DP_HERE/lib/seal-fixture.sh" >&2; exit 1; }
[ -r "$DP_HERE/lib/maker-stop.sh" ] && . "$DP_HERE/lib/maker-stop.sh" \
  || { echo "dispatch-preflight.prelude.sh: cannot load $DP_HERE/lib/maker-stop.sh" >&2; exit 1; }
. "$DP_HERE/lib/plan-fixture.sh" && . "$DP_HERE/lib/bound-marker.sh" && . "$DP_HERE/lib/roster-row.sh" && . "$DP_HERE/lib/live-answer.sh" \
  && . "$DP_HERE/lib/swept-marker.sh" || { echo "dispatch-preflight.prelude.sh: cannot load a shared library under $DP_HERE/lib" >&2; exit 1; }
GATE="${BIONIC_HOOKS_DIR}/dispatch-preflight.sh"
PROBE_SRC="${BIONIC_HOOKS_DIR}/preflight-probe.sh"
DISPATCH_FILE="${BIONIC_SKILLS_DIR}/canonical-sdlc/dispatch.md"

# scaffold_block <file> -> the fenced scaffold lines, one per line.
scaffold_block() {
  /usr/bin/awk '
    /^### Scaffold/            { inb = 1; next }
    inb && /^```/              { fence++; if (fence == 2) exit; next }
    inb && fence == 1          { print }
  ' "$1"
}

# `cd ""` succeeds where it stands, so a failed mktemp would name the suite's own directory as the sandbox and the cleanup
# would remove it: the sandbox is made, or the suite stops.
SANDBOX="$(d="$(mktemp -d "${TMPDIR:-/tmp}/dispatch-preflight-test.XXXXXX")" && cd "$d" && pwd)" \
  || { echo "dispatch-preflight.prelude.sh: no sandbox under ${TMPDIR:-/tmp}" >&2; exit 1; }
BG_PIDS=""
cleanup() {
  local p
  for p in $BG_PIDS; do kill -9 "$p" 2>/dev/null; done
  rm -rf "$SANDBOX"
}
trap cleanup EXIT

# Under `set -uo pipefail` without `-e` an undefined assertion helper is a silent "command not found": every helper called
# is checked to exist first.
require_helpers ok no expect_status expect_contains expect_absent expect_empty expect_eq

# fixtures: PreToolUse envelope and `tool_input` shape faithful to .bionic/docs/record/epic-15-kill-interception-experiment.md
# §2.2 (CLI 2.1.220) and w3-slice1-posttooluse-probe.md capture E; the attestation to hooks/preflight-probe.sh's schema.
# `tool_input.model` is extrapolated (no capture carries one); brief text, ids, plan and message text are synthesized.

SID_A="6c85684c-9588-45a0-bd26-e8c46956c94f"
SID_B="1f4a7c02-3bd9-4e15-8a66-90c1de77b204"

# A brief carrying the seven labeled contract fields plus the instrument. `Suites:` is the declared spelling, needed where a
# sandbox repo has no `impact-command:`; with neither the brief refuses, putting every case on the refusal path.
BRIEF_FULL='Canonical-sdlc Step 4, task 4/9 of epic-99 wave-01; build · double · wave.
Your task: implement the widget behind the existing seam.
Scope constraint: touch only lib/widget.sh and its paired suite.
Expected artifact: .bionic/docs/record/w99-widget.txt
Exit condition: the artifact exists and the paired suite is green.
Expected duration: ~25 minutes.
Progress artifact: .bionic/tmp/w99-widget.progress
Suites: tests/widget.test.sh'


json_str() { printf '%s' "$1" | jq -Rs .; }

entry_prompt() {  # <ts> <text> -> a user PROMPT entry (.message.content a plain string)
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":%s}}\n' \
    "$1" "$(json_str "$2")"
}

entry_tool_use() {  # <ts> <tool-name> <tool_use_id>
  printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"%s","input":{}}]}}\n' \
    "$1" "$3" "$2"
}

entry_tool_result() {  # <ts> <tool_use_id> <body>
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":%s}]}}\n' \
    "$1" "$2" "$(json_str "$3")"
}

# The answer body comes from tests/lib/live-answer.sh. With no names it is the self line alone; `name:idle` is a teammate
# that finished its turn and was never TaskStop'd, which S22c is about.
LIVE_ANSWER_TYPE="bionic:implementor"
la_body() {  # <name[:status]>... -> one real-shaped ListAgents answer body
  live_answer_body "$@"
}

# mk_transcript <path> <fresh|stale|none> [name] ... — writes a jsonl transcript. stale adds a LATER prompt so the answer no
# longer postdates it; none carries no ListAgents call. Freshness compares two entries, never wall-clock "now".
_S5_TID=0
mk_transcript() {
  local path="$1" state="$2" tid body
  shift 2
  if [ "$state" = "none" ]; then
    entry_prompt "2026-09-05T00:50:00.000Z" "who is running" > "$path"
    return 0
  fi
  _S5_TID=$((_S5_TID + 1))
  tid="toolu_s5_${_S5_TID}"
  body="$(la_body "$@")"
  {
    entry_prompt      "2026-09-05T00:50:00.000Z" "who is running"
    entry_tool_use    "2026-09-05T00:52:22.000Z" "ListAgents" "$tid"
    entry_tool_result "2026-09-05T00:52:23.349Z" "$tid" "$body"
    [ "$state" = "stale" ] && entry_prompt "2026-09-05T00:55:00.000Z" "anything else?"
  } > "$path"
}

# The default transcript: a fresh answer naming every roster-row name the budget fixtures use (W-ONE..W-FOUR).
S5_LIVE_TRANSCRIPT="$SANDBOX/.s5-live-default.jsonl"
mk_transcript "$S5_LIVE_TRANSCRIPT" fresh W-ONE W-TWO W-THREE W-FOUR

# mk_agent_payload <sid> <cwd> [prompt] [name] [model] [transcript]: "-" for name or model omits the field.
mk_agent_payload() {
  local prompt="${3-$BRIEF_FULL}" name="${4-w99-impl}" model="${5-claude-sonnet-5}" \
        transcript="${6-$S5_LIVE_TRANSCRIPT}" stype="${7-implementor}"
  jq -n --arg s "$1" --arg c "$2" --arg p "$prompt" --arg n "$name" --arg m "$model" \
        --arg t "$transcript" --arg y "$stype" \
    '{session_id:$s, transcript_path:$t, cwd:$c,
      prompt_id:"f3cd7d62-305d-47ed-9eaf-46fb12d4f4ed",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PreToolUse", tool_name:"Agent",
      tool_input:({description:"a test dispatch", subagent_type:$y,
                   prompt:$p, run_in_background:true}
                  + (if $n == "-" then {} else {name:$n} end)
                  + (if $m == "-" then {} else {model:$m} end)),
      tool_use_id:"toolu_018jyjgop7KMxP6yKtoAWWtB"}'
}

# as_brief <repo> <row> <name> <brief text> -> the prompt of a dispatch binding <row>: the path of a brief rendered under the
# mark and sum lib/brief.sh writes, so the wall reads its contract from the file. A <row> of `-` is the row the wall binds.
as_brief() {
  local rel=".bionic/docs/record/wave-01-test/briefs/$3.md" row="$2"
  if [ "$row" = - ]; then
    row="$(printf '%s\n' "$4" | awk '/^[[:space:]]*```/ { f = !f; next } !f && /^Row:[[:space:]]/ { print $2; exit }')"
    [ -n "$row" ] || row="$(awk -F'|' -v nm="$3" 'NF > 3 { id = $2; gsub(/[ \t]/, "", id)
      if (id != "" && id != "id" && id !~ /^-+$/ && (nm == id || substr(nm, length(nm) - length(id)) == "-" id)) { print id; exit } }' \
      "$1/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" 2>/dev/null)"
  fi
  mkdir -p "$1/${rel%/*}" && printf '<!-- brief -->\n%s\n' "$4" > "$1/$rel.b" \
    && ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/brief.sh" >/dev/null 2>&1 && s="$(brief_sum "$1/$rel.b")" \
         && { brief_mark "$row" "$3" "$s"; printf '\n'; tail -n +2 "$1/$rel.b"; } > "$1/$rel" ) && rm -f "$1/$rel.b"
  printf '%s' "$rel"
}

mk_bash_payload() {  # <sid> <cwd>  — an irrelevant tool, for the A7 hoist tests
  jq -n --arg s "$1" --arg c "$2" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      prompt_id:"f3cd7d62-305d-47ed-9eaf-46fb12d4f4ed",
      permission_mode:"bypassPermissions", effort:{level:"high"},
      hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:"echo hi"}, tool_use_id:"toolu_0irrelevant"}'
}

GATE_OUT=""; GATE_ERR=""; GATE_VERR=""; GATE_ST=0
# A brief or state refusal prints a PreToolUse deny verdict on STDOUT and exits 0 (`permissionDecisionReason` is the field
# that reaches the model in full): `$GATE_VERDICT` is `deny`, `exit2` or `allow`, `$GATE_REASON` the model's wire.
GATE_DENY=""; GATE_REASON=""; GATE_VERDICT="allow"
# A directory here drives the gate with a sandboxed CLAUDE_CONFIG_DIR: the roster prune's liveness lookup reads it.
GATE_CONFIG_DIR=""
# Extra `KEY=VALUE` assignments for the gate's environment, unquoted; the inline probe reads a credential and a config dir.
GATE_ENV=""
# The environment mirrors the payload's session id (lib/session.sh takes ENV as primary), so a fixture id never diverges
# from the runner's own; a payload with no session key exports an empty one. The em dash is three bytes and one column.
[ -r "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/width.sh" ] && . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/width.sh" \
  || { echo "dispatch-preflight.prelude.sh: cannot load ${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/width.sh" >&2; exit 1; }
GATE_TIME=0
run_gate() {  # <payload-json>
  local _sid _t0; _sid=$(printf '%s' "$1" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  if ! fixture_drive_ok "$(printf '%s' "$1" | jq -r '.cwd // ""' 2>/dev/null)"; then
    GATE_OUT=""; GATE_ERR="fixture lost: $FIXTURE_LOST"; GATE_VERR=""; GATE_REASON=""; GATE_DENY=""
    GATE_ST=97; GATE_VERDICT="fixture-lost"; return 0
  fi
  _t0=$(date +%s)
  GATE_ENV="$GATE_ENV CLAUDE_CODE_SESSION_ID=$_sid"
  if [ -n "$GATE_CONFIG_DIR" ]; then
    # shellcheck disable=SC2086
    GATE_OUT=$(printf '%s' "$1" | env $GATE_ENV CLAUDE_CONFIG_DIR="$GATE_CONFIG_DIR" bash "$GATE" 2>"$SANDBOX/.err")
  else
    # shellcheck disable=SC2086
    GATE_OUT=$(printf '%s' "$1" | env $GATE_ENV bash "$GATE" 2>"$SANDBOX/.err")
  fi
  GATE_ST=$?
  GATE_TIME=$(( $(date +%s) - _t0 ))
  GATE_ERR=$(cat "$SANDBOX/.err")
  GATE_DENY=""; GATE_REASON=""
  case "$GATE_OUT" in
    *'"permissionDecision":"deny"'*)
      GATE_DENY=1
      GATE_REASON=$(printf '%s' "$GATE_OUT" \
        | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null) || GATE_REASON=""
      ;;
  esac
  if [ -n "$GATE_DENY" ]; then
    GATE_VERDICT="deny"
  else
    case "$GATE_ST" in
      0) GATE_VERDICT="allow" ;;
      2) GATE_VERDICT="exit2" ;;
      *) GATE_VERDICT="exit$GATE_ST" ;;
    esac
  fi
            # §no-listagents sweep: every payload this suite drives passes through here; above the AC-E1.3 block, which returns
            # early for a refusal with no `bionic: ` line.
  DP_NLA_SWEPT=$(( ${DP_NLA_SWEPT:-0} + 1 ))
  case "$GATE_ERR" in
    *"call ListAgents"*) DP_NLA_HITS="${DP_NLA_HITS:-}[$GATE_ERR] " ;;
  esac
            # AC-E1.3: every refusal is checked for the criterion's shape as it happens, on both blocking channels (a deny exits 0).
  if [ "$GATE_ST" = "2" ] || [ -n "$GATE_DENY" ]; then
    _dp_line=$(printf '%s\n' "$GATE_ERR" | /usr/bin/grep '^bionic: ' || true)
    if [ -z "$_dp_line" ]; then
      DP_E1_UNCOVERED=$(( ${DP_E1_UNCOVERED:-0} + 1 ))
      case "$GATE_ERR" in
        *"live-agents: "*) : ;;
        *) DP_E1_UNNAMED="${DP_E1_UNNAMED:-}[$GATE_ERR] " ;;
      esac
      return 0
    fi
    DP_E1_SEEN=$(( ${DP_E1_SEEN:-0} + 1 ))
    case "$_dp_line" in "bionic: refuse-call refused"*) DP_E1_BAD_SHAPE="${DP_E1_BAD_SHAPE:-}[$_dp_line] " ;; esac
    printf '%s' "$_dp_line" | /usr/bin/grep -qE '^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$' \
      || DP_E1_BAD_SHAPE="${DP_E1_BAD_SHAPE:-}[$_dp_line] "
    [ "$(printf '%s\n' "$_dp_line" | wc -l | tr -d ' ')" = "1" ] \
      || DP_E1_BAD_LINES="${DP_E1_BAD_LINES:-}[$_dp_line] "
    [ "$(bionic_cols "$_dp_line")" -le 100 ] || DP_E1_BAD_COLS="${DP_E1_BAD_COLS:-}[$_dp_line] "
  fi
                # The same call again, with the knob: the line is `bionic: dispatch refused — <fact> (<fix>)`; the rest is `detail`,
                # shown only under BIONIC_WALL_VERBOSE=1 (`$GATE_ERR` the line, `$GATE_VERR` with detail). Only after a refusal: an
                # allowed dispatch journals a roster row and a second drive would double every count.
  GATE_VERR=""
  if [ "$GATE_ST" -ne 0 ] || [ -n "$GATE_DENY" ]; then
    if [ -n "$GATE_CONFIG_DIR" ]; then
      # shellcheck disable=SC2086
      GATE_VERR=$(printf '%s' "$1" | env $GATE_ENV BIONIC_WALL_VERBOSE=1 \
        CLAUDE_CONFIG_DIR="$GATE_CONFIG_DIR" bash "$GATE" 2>&1 >/dev/null)
    else
      # shellcheck disable=SC2086
      GATE_VERR=$(printf '%s' "$1" | env $GATE_ENV BIONIC_WALL_VERBOSE=1 bash "$GATE" 2>&1 >/dev/null)
    fi
  fi
  case "$GATE_VERR" in
    *"call ListAgents"*) DP_NLA_HITS="${DP_NLA_HITS:-}[detail: $GATE_VERR] " ;;
  esac
  GATE_ENV="${GATE_ENV% CLAUDE_CODE_SESSION_ID=*}"
  return 0
}

PROBE_ENV_HOME="$SANDBOX/probehome"
PROBE_ENV_PROJ="$PROBE_ENV_HOME/.claude/projects/-sandbox"
mkdir -p "$PROBE_ENV_PROJ"
: > "$PROBE_ENV_PROJ/$SID_A.jsonl"
: > "$PROBE_ENV_PROJ/$SID_B.jsonl"
probe_env_on() {
  GATE_CONFIG_DIR="$PROBE_ENV_HOME/.claude"
  GATE_ENV="ANTHROPIC_API_KEY=sk-fixture-marker HOME=$PROBE_ENV_HOME"
}
probe_env_on

# roster readers: by key, never by position, so an added field is inert.
type -t roster_path >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/roster.sh" || exit 1
# The live launch line, never the bookkeeping: the wall records `launching` before judging and closes `refused` on a
# refusal; neither is live (`_roster_live`), so `roster_rows` and `roster_nth_row` see the `intended` line the wall admits.
roster_live_lines() { grep -v '^#' "${1:-/dev/null}" 2>/dev/null | grep -vE '^roster-state/[^|]*\|status=(launching|refused)\|' ; }
roster_rows()  { roster_live_lines "$1" | grep -c . ; }
# `roster_row` is the production writer's name (tests/lib/roster-row.sh); a reader of that name would shadow it.
roster_nth_row() { roster_live_lines "$1" | sed -n "${2}p"; }   # <file> <n>
roster_field() { printf '%s' "$1" | tr '|' '\n' | grep "^$2=" | head -1 | cut -d= -f2-; }
roster_raw_rows()     { grep -v '^#' "${1:-/dev/null}" 2>/dev/null | grep -c . ; }
roster_status_count() { grep -v '^#' "${1:-/dev/null}" 2>/dev/null | grep -cE "^roster-state/[^|]*\|status=$2\|" ; }   # <file> <status>
roster_statuses()     { grep -v '^#' "${1:-/dev/null}" 2>/dev/null | sed -n 's/^roster-state\/[^|]*|status=\([a-z]*\)|.*/\1/p' | tr '\n' ' ' | sed 's/ $//' ; }   # <file>
# A refused launch, closed: `closed` when no live launch line remains and every `launching` is matched by a `refused`.
roster_refusal_closed() {  # <file> -> `closed`, or `open: launching=<l> refused=<r> live=<n>`
  local l r live
  l="$(roster_status_count "$1" launching)"; r="$(roster_status_count "$1" refused)"; live="$(roster_rows "$1")"
  if [ "$live" = 0 ] && [ "${l:-0}" -ge 1 ] 2>/dev/null && [ "$l" = "$r" ]; then printf closed
  else printf 'open: launching=%s refused=%s live=%s' "$l" "$r" "$live"; fi
}

# One staged seed, copied: every repository starts as the same four steps and this file builds a few hundred, so they run
# once into $MAKE_REPO_SEED and each make_repo copies the result.
MAKE_REPO_SEED="$SANDBOX/.make-repo-seed"
make_repo_seed() {
  mkdir -p "$MAKE_REPO_SEED" \
    && git -C "$MAKE_REPO_SEED" init -q 2>/dev/null \
    && [ "$(git -C "$MAKE_REPO_SEED" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$MAKE_REPO_SEED" && pwd -P)" ] \
    && git -C "$MAKE_REPO_SEED" config user.email t@example.com \
    && git -C "$MAKE_REPO_SEED" config user.name "T" \
    && echo seed > "$MAKE_REPO_SEED/README.md" \
    && git -C "$MAKE_REPO_SEED" add README.md \
    || rm -rf "$MAKE_REPO_SEED"
}
make_repo_seed

# watch_rested <repo> <sid> -> the session's watch record, resting because the run waits on the person.
watch_rested() {
  mkdir -p "$1/.bionic/tmp"
  printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$1/.bionic/tmp/watch-$2.state"
}

# make_repo <name> <active-wave:yes|no> -> echoes the repo path
make_repo() {
  local name="$1" wave="$2"
  local repo="$SANDBOX/$name/repo" seeded=""
  mkdir -p "$repo"
  if [ ! -e "$repo/.git" ] && [ -f "$MAKE_REPO_SEED/.git/index" ] \
     && cp -R "$MAKE_REPO_SEED/." "$repo/" 2>/dev/null; then
    seeded=1
  else
    git -C "$repo" init -q 2>/dev/null
  fi
            # Nothing is written until git agrees the repository is the one just made.
  [ -n "$name" ] && [ -d "$repo" ] && [ "$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$repo" && pwd -P)" ] \
    || maker_stop make_repo "no repository of its own at '$repo'"
  if [ -z "$seeded" ]; then
    git -C "$repo" config user.email t@example.com
    git -C "$repo" config user.name "T"
    echo seed > "$repo/README.md"
    git -C "$repo" add README.md
  fi
  git -C "$repo" commit -qm seed 2>/dev/null
  if [ "$wave" = "yes" ]; then
                        # A live wave is watched: every wave-active fixture carries a rested watch, so the watch wall is under test alone.
    mkdir -p "$repo/.bionic/tmp"
    local _psid
    for _psid in "${SID_A:-}" "${SID_B:-}" "${SID_DEAD:-}" "${SID_LIVE:-}"; do
      [ -n "$_psid" ] || continue
      watch_rested "$repo" "$_psid"
                                    # A live wave has an engaged session: the gate asks `engaged_session` first, so without this marker every
                                    # assertion would pass over a hook exiting at its first line.
      : > "$repo/.bionic/tmp/engaged-$_psid.state"
    done
    mkdir -p "$repo/.bionic/docs/plans/epic-99-test"
    printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: build\nrigor: double\nscale: wave\nintegration-branch: main\n---\n\n# Test wave plan\n' \
      > "$repo/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
    mkdir -p "$repo/.bionic/docs/record/wave-01-test"
    printf 'run/v1|ev=%s|at=2026-09-07T19:0%sZ\n' 'step|n=1' 1:00 'step|n=2' 2:00 'step|n=3' 3:00 'step|n=4' 4:00 \
      'approval|key=step3|by=dana|said=approved' 5:00 > "$repo/.bionic/docs/record/wave-01-test/run.log"
    seal_fixture "$repo/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" "$repo/.bionic/docs/record/wave-01-test/run.log"
                        # A live wave's sessions are bound to it: an empty marker beside an open plan is the unbound state, whose
                        # `fallback` plan is announced and never acted on. Bound through the real `bind_plan`; S25 unbinds explicitly.
    local _pplan
    _pplan="$repo/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
    for _psid in "${SID_A:-}" "${SID_B:-}" "${SID_DEAD:-}" "${SID_LIVE:-}"; do
      [ -n "$_psid" ] || continue
      bound_marker "$repo" "$_psid" "$_pplan"
    done
  fi
  git -C "$repo" rev-parse -q --verify HEAD >/dev/null 2>&1 || maker_stop make_repo "no commit in '$repo'"
  printf '%s' "$repo"
}

# A fixture whose repository was not made fails its rows by name: under fork pressure `REPO=$(make_repo …)` can come back
# empty, so the wall would run inert and a row expecting allow pass having tested nothing. A DEBUG trap points an empty
# `<var>=$(make_repo …)` at "$SANDBOX/.lost/…" before any word is expanded; run_gate refuses a payload whose cwd is under
# .lost, empty (unless GATE_CWD_FREE=1) or outside the sandbox; and while a fixture is lost `ok` fails each row by name.
FIXTURE_LOST=""; FIXTURE_LOST_N=0
SANDBOX_P="$(cd "$SANDBOX" && pwd -P)"
FIXTURE_TAKE=""; FIXTURE_TAKE_LEVEL=""; FIXTURE_TAKE_CMD=""
fixture_take_guard() {
  if [ -n "$FIXTURE_TAKE" ] && [ "$FIXTURE_TAKE_LEVEL" = "$BASH_SUBSHELL" ]; then
    local v="$FIXTURE_TAKE"; FIXTURE_TAKE=""
    if [ -z "${!v}" ]; then
      FIXTURE_LOST_N=$((FIXTURE_LOST_N + 1))
      printf -v "$v" '%s' "$SANDBOX/.lost/$v-$FIXTURE_LOST_N"
      FIXTURE_LOST="$FIXTURE_TAKE_CMD"
    fi
  fi
  case "$BASH_COMMAND" in
    *'=$(make_repo '*)
      case "${BASH_COMMAND%%=*}" in ''|*[!A-Za-z0-9_]*) return 0 ;; esac
      FIXTURE_TAKE="${BASH_COMMAND%%=*}"; FIXTURE_TAKE_LEVEL="$BASH_SUBSHELL"; FIXTURE_TAKE_CMD="$BASH_COMMAND" ;;
  esac
}
set -o functrace
trap fixture_take_guard DEBUG
fixture_drive_ok() {  # <payload cwd> -> 0 when the wall may run on it; else FIXTURE_LOST is named
  case "$1" in
    "$SANDBOX"/.lost/*) FIXTURE_LOST="${FIXTURE_LOST:-$1}" ;;
    '') [ -n "${GATE_CWD_FREE:-}" ] && FIXTURE_LOST="" || FIXTURE_LOST="${FIXTURE_LOST:-a payload with no cwd}" ;;
    "$SANDBOX"/*|"$SANDBOX_P"/*) FIXTURE_LOST="" ;;
    *) FIXTURE_LOST="${FIXTURE_LOST:-$1, outside the sandbox}" ;;
  esac
  [ -z "$FIXTURE_LOST" ]
}
fixture_row_guard() {
  [ -z "$FIXTURE_LOST" ] || printf 'fixture lost: %s made no repository, so this row tested nothing' "$FIXTURE_LOST"
}
TF_ROW_GUARD=fixture_row_guard

# write_attestation <repo> <session_id> [extra kv lines...]: the per-session filename, preflight-<sid>.state.
write_attestation() {
  local repo="$1" sid="$2"; shift 2
  mkdir -p "$repo/.bionic/tmp"
  {
    printf '# bionic environment attestation — machine-local, safe to delete\n'
    printf 'version=1\n'
    printf 'kind=preflight-attestation\n'
    printf 'session_id=%s\n' "$sid"
    printf 'written_at=1785790000\n'
    printf 'repo=%s\n' "$repo"
    local line
    for line in "$@"; do printf '%s\n' "$line"; done
  } > "$repo/.bionic/tmp/preflight-$sid.state"
  chmod 600 "$repo/.bionic/tmp/preflight-$sid.state"
}



s21_backdate() {  # <file> <seconds ago>
  local ts
  ts="$(date -v-"$2"S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-$2 seconds" +%Y%m%d%H%M.%S)"
  touch -t "$ts" "$1"
}

s21_iso() {  # <seconds ago>
  date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ
}

# from S21: s21_plant
# A copied hook needs the library beside it, as the plugin ships: the loader idiom's first candidate is
# `$(dirname "$0")/../scripts/lib`, and a copy in a bare directory fails open. The library is linked, not copied.
s21_plant() {  # <tree root> -> plants hooks/ + scripts/lib and echoes the hooks dir
  local root="$1"
  mkdir -p "$root/hooks" "$root/scripts"
  ln -s "$(cd "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" && pwd -P)" "$root/scripts/lib" 2>/dev/null \
    || ln -s "$(cd "${BIONIC_HOOKS_DIR}/../scripts/lib" && pwd -P)" "$root/scripts/lib" 2>/dev/null || true
  printf '%s' "$root/hooks"
}

# from S21: s22_set_budget, s22_roster_row, s22_sweep, S22_LEDGER_SCHEMA, s22_ack, s22_fake_tree
# s22_set_budget <repo> <budget value> — insert `parallel-budget:` into the plan's leading frontmatter block.
s22_set_budget() {
  local plan="$1/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md" val="$2"
  awk -v v="$val" 'NR == 1 && $0 == "---" { print; print "parallel-budget: " v; next } { print }' \
    "$plan" > "$plan.tmp" && mv "$plan.tmp" "$plan" || return
  seal_fixture "$plan" "$1/.bionic/docs/record/wave-01-test/run.log"
}

# s22_roster_row <repo> <sid> <name> [claims] [subagent_type] — one launch row in the shipped schema.
s22_roster_row() {
  local f; f="$(roster_path "$1" "$2")"
  mkdir -p "$(dirname "$f")"
  roster_row_no_plan status=intended "session=$2" "name=$3" agent_id= \
    launched_at=2026-09-02T00:00:00Z "subagent_type=${5:-implementor}" model= \
    "deliverable=/tmp/d-$3" source=declared "duration=~10 minutes" progress= \
    "claims=${4:-}" cadence= absent= waiver= "tool_use_id=t-$3" >> "$f"
}

# s22_ack <repo> <sid> <name> [at] — one `event=ack` line on the sweeper's ledger (`.bionic/tmp/sweeper-<sid>.state`); the
# schema is read from the writer. `at` defaults to after the launch stamp, because an ack only closes a row it postdates.
S22_LEDGER_SCHEMA="$(/usr/bin/grep -m1 '^LEDGER_SCHEMA=' "${BIONIC_HOOKS_DIR}/session-sweeper.sh" | cut -d'"' -f2)"
s22_ack() {
  local f="$1/.bionic/tmp/sweeper-$2.state"
  mkdir -p "$(dirname "$f")"
  printf '%s|event=ack|at=%s|epoch=1756771200|pid=%s|session=%s|name=%s|by=human\n' \
    "$S22_LEDGER_SCHEMA" "${4:-2026-09-03T00:00:00Z}" "$$" "$2" "$3" >> "$f"
}

# s22_fake_tree <repo> <dir> — a linked worktree's on-disk signature: a `.git` FILE.
s22_fake_tree() {
  mkdir -p "$1/.worktrees/$2"
  printf 'gitdir: %s/.git/worktrees/%s\n' "$1" "$2" > "$1/.worktrees/$2/.git"
}


# The floor row lands no code, so its brief names no landing suite.
PF_FULL_BRIEF='Your task: run the full suite on the working head.
Expected artifact: .bionic/docs/record/w28-floor.log
Expected duration: ~40 minutes.
Lands-on: none the floor row proves the head with the full suite and lands no code
Suites: tests/run.sh'

# pf_repo <name> -> a wave fixture checked out on `wave/99-test`, five suites, no impact command.
pf_repo() {
  local repo s
  repo=$(make_repo "$1" yes) || return 1
  git -C "$repo" checkout -q -b wave/99-test 2>/dev/null
  mkdir -p "$repo/tests" "$repo/lib"
  for s in a b c d e; do printf '#!/bin/bash\n' > "$repo/tests/$s.test.sh"; done
  printf 'one\n' > "$repo/lib/one.sh"
  printf 'every\n' > "$repo/lib/every.sh"
  git -C "$repo" add tests lib
  git -C "$repo" commit -qm base 2>/dev/null
  printf '%s' "$repo"
}
pf_plan_path() { printf '%s/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md' "$1"; }
# pf_tasks <repo> <row>... -> the bound plan gains a `## Tasks` table of the rows given.
pf_tasks() {
  local p; p="$(pf_plan_path "$1")"; shift
  { plan_fixture_head 1
    printf '%s\n' "$@"; } >> "$p"
}
# pf_row <id> <step> <status> <Files> [<kind> [<deps>]] -> one `## Tasks` data row.
pf_row() {
  printf '| %s | %s | %s | does the thing | implementor | %s | 30 | REQ-1 | %s | — | %s |' \
    "$1" "$2" "${5:-build}" "${6:-—}" "$4" "$3"
}
# pf_plan <repo> <floor head, or empty> [<row>...] — make_repo's run at 15 taken to Step 5, each row in its nine cells.
pf_plan() {
  local repo="$1" head="$2" l="$1/.bionic/docs/record/wave-01-test/run.log"; shift 2
  { printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: build\nrigor: double\nscale: wave\n'
    printf 'integration-branch: main\nworking-branch: wave/99-test\n---\n\n# Test wave plan\n'; } > "$(pf_plan_path "$repo")"
  printf 'run/v1|ev=step|n=5|at=2026-09-07T19:06:00Z\n' >> "$l"
  [ -z "$head" ] || printf 'run/v1|ev=proof|kind=floor|head=%s|evidence=record/w99-floor.txt|at=2026-10-04T00:00:00Z\n' "$head" >> "$l"
  if [ "$#" -gt 0 ]; then
    { plan_fixture_head 1
      printf '%s\n' "$@" | awk -F' *[|] *' -v lf="$l" '{ print "| " $2 " | " $3 " | " $4 " | " $5 " | " $7 " | " $8 " | " $9 " | " $10 " | — |"
        if ($12 == "active") print "run/v1|ev=dispatch|row=" $2 "|name=" $6 "|at=2026-09-07T19:07:00Z" >> lf }'; } >> "$(pf_plan_path "$repo")" || return
  fi
  seal_fixture "$(pf_plan_path "$repo")" "$l"
}

