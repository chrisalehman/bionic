# tests/canonical-sdlc-evidence-gate.prelude.sh — the runners, helpers and plan builders both evidence-gate shards
# share. It is sourced before tests/lib/assert.sh, which refuses an `expect_*` the suite calls that is not yet defined.
# Every runner pins HOME and the hook's project to temp fixtures, so no case reaches the real ~/.claude/ or a real plan.

EG_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
[ -r "$EG_HERE/lib/plan-fixture.sh" ] && . "$EG_HERE/lib/plan-fixture.sh" \
  || { echo "canonical-sdlc-evidence-gate.prelude.sh: cannot load $EG_HERE/lib/plan-fixture.sh" >&2; exit 1; }
[ -r "$EG_HERE/lib/maker-stop.sh" ] && . "$EG_HERE/lib/maker-stop.sh" \
  || { echo "canonical-sdlc-evidence-gate.prelude.sh: cannot load $EG_HERE/lib/maker-stop.sh" >&2; exit 1; }
cleanup_dirs=()
cleanup() {
  for d in ${cleanup_dirs[@]+"${cleanup_dirs[@]}"}; do
    # A row below locks a plan folder at mode 000; `rm -rf` cannot descend into it.
    chmod -R u+rwx "$d" 2>/dev/null
    rm -rf "$d"
  done
}
trap cleanup EXIT

# make_home -> a sandbox HOME that is also a project: an empty ~/.claude/plans/ (never searched), .bionic/docs/plans/,
# and the shared evidence file.
make_home() {
  local dir
  dir=$(mktemp -d) && [ -n "$dir" ] && [ -d "$dir" ] || maker_stop make_home "no folder under ${TMPDIR:-/tmp}"
  mkdir -p "$dir/.claude/plans" "$dir/.bionic/docs/plans"
  write_generic_evidence "$dir"
  engage "$dir"
  cleanup_dirs+=("$dir")
  echo "$dir"
}

# The proof file every `evidence: record/generic-evidence.md` line resolves to; the gate demands no content shape.
write_generic_evidence() {
  local dir="$1"
  mkdir -p "$dir/.bionic/docs/record"
  printf 'generic fixture proof — this suite tests the gate, not the artifact.\n' \
    > "$dir/.bionic/docs/record/generic-evidence.md"
}

# The gate refuses a Step-5 `head:` that is no commit of the release head, so every fixture repository gets the same
# fixed empty commit, EG_HEAD.
eg_head_repo() {  # <dir> — makes <dir> a repository whose HEAD is $EG_HEAD (idempotent)
  # `git -C ""` acts where the suite stands, so the commit is made only in a repository whose top is <dir>.
  [ -n "$1" ] && [ -d "$1" ] || maker_stop eg_head_repo "no directory at '$1'"
  [ -e "$1/.git" ] && return 0
  git -C "$1" init -q 2>/dev/null && [ "$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$1" && pwd -P)" ] \
    || maker_stop eg_head_repo "no repository of its own at '$1'"
  GIT_AUTHOR_DATE='2026-01-01T00:00:00Z' GIT_COMMITTER_DATE='2026-01-01T00:00:00Z' \
    git -C "$1" -c user.name=fixture -c user.email=fixture@example.invalid \
      -c commit.gpgsign=false -c core.hooksPath=/dev/null \
      commit -q --allow-empty -m 'fixture head' 2>/dev/null
}
EG_HEAD="$(_d=$(mktemp -d) && eg_head_repo "$_d" && git -C "$_d" rev-parse HEAD 2>/dev/null; [ -z "${_d:-}" ] || rm -rf "$_d")"
[ -n "$EG_HEAD" ] || { echo "canonical-sdlc-evidence-gate.prelude.sh: the fixture head was not made" >&2; exit 1; }
eg_head_plant() {  # <dir> <plan content> — a plan naming the fixture head gets its repository
  case "$2" in *"head: ${EG_HEAD}"*) eg_head_repo "$1" ;; esac
  return 0
}

# From `current: 6` a commit needs a passing reading of each question the dealing owes; a Step 6..9 plan gets one each,
# unless it carries its own `proved:` or `waived:` line or EG_NO_READINGS=1.
eg_readings() {  # <plan content> -> the content, with the readings a Step-6+ run owes
  if [ -n "${EG_NO_READINGS:-}" ] || printf '%s\n' "$1" | grep -qE '^(proved|waived):'; then
    printf '%s' "$1"; return 0
  fi
  printf '%s' "$1" | EG_H="$EG_HEAD" awk '
    { print }
    !done && /^[[:space:]]*current[[:space:]]*:[[:space:]]*[6-9][ab]?[[:space:]]*$/ {
      for (i = 1; i <= 3; i++) {
        q = (i == 1 ? "evidence" : (i == 2 ? "adversarial" : "structure"))
        printf "proved: kind=review head=%s at=2026-10-04T12:00:00Z evidence=record/w27/%s.md question=%s reader=w-read result=pass scope=piece\n", ENVIRON["EG_H"], q, q
      }
      done = 1
    }'
}

# Every fixture is an engaged session; the unengaged world is its own section.
EG_SID="4c3b2a19-8e7d-4f65-9a0b-1c2d3e4f5061"
# engage drops the binding record beside the seal, or it would be believed over the empty marker.
engage()   { mkdir -p "$1/.bionic/tmp" && { ! declare -F bound_marker_unrecord >/dev/null || bound_marker_unrecord "$1" "$EG_SID"; } && : > "$1/.bionic/tmp/engaged-$EG_SID.state"; }
unengage() { rm -f "$1/.bionic/tmp/engaged-$EG_SID.state"; }

# An unbound session's fallback judges no commit, so each runner binds the session to the root's newest open run
# before every drive; a marker a case wrote, an unengaged root and a planted symlink are left alone.
EG_AUTOBOUND=""
eg_autobind() {  # <dir> — a project dir, or a linked worktree of one
  local r m p
  # A linked worktree maps back onto its main repository, where the marker lives.
  r=$(project_root "$1" 2>/dev/null); [ -n "$r" ] || r="$1"
  set -- "$r"
  m="$1/.bionic/tmp/engaged-$EG_SID.state"
  [ -f "$m" ] && [ ! -L "$m" ] || return 0
  if [ -s "$m" ] && ! printf '%s\n' "$EG_AUTOBOUND" | grep -qxF "$1"; then return 0; fi
  p=$(active_run "$1" 2>/dev/null) || p=""
  if [ -n "$p" ]; then
    bound_marker "$1" "$EG_SID" "$p"
    printf '%s\n' "$EG_AUTOBOUND" | grep -qxF "$1" || EG_AUTOBOUND="${EG_AUTOBOUND}
$1"
  else
    { ! declare -F bound_marker_unrecord >/dev/null || bound_marker_unrecord "$1" "$EG_SID"; }
    : > "$m"
  fi
}

# write_plan <home> <content> [name] -> the path of the newest plan in <home>'s docs root.
write_plan() {
  local home_dir="$1" content="$2" name="${3:-active.md}"
  local path="$home_dir/.bionic/docs/plans/$name"
  eg_head_plant "$home_dir" "$content"
  printf '%s\n' "$(eg_readings "$content")" > "$path"
  touch "$path"
  echo "$path"
}

# run_hook <home> <command> -> HOOK_EXIT and HOOK_STDERR; the resolution announcements go to HOOK_RESOLUTION, so an
# allow still asserts an empty HOOK_STDERR.
EG_RESOLUTION_RE='^(evidence-gate: bound plan closed|run resolved by newest-plan fallback)'
split_stderr() {  # <file> -> HOOK_RESOLUTION + HOOK_STDERR
  local raw
  raw=$(cat "$1")
  HOOK_RESOLUTION=$(printf '%s\n' "$raw" | grep -E "$EG_RESOLUTION_RE" || true)
  HOOK_STDERR=$(printf '%s\n' "$raw" | grep -v -E "$EG_RESOLUTION_RE" || true)
}

# $HOOK_VSTDERR is the line plus the detail, which reaches a reader only under BIONIC_WALL_VERBOSE=1.
HOOK_VSTDERR=""
eg_knob() {  # <raw verbose stderr>
  HOOK_VSTDERR=$(printf '%s\n' "$1" | grep -v -E "$EG_RESOLUTION_RE" || true)
}

run_hook() {
  local home_dir="$1" command="$2"
  local input
  # The cwd and the session id agree with the payload, so no verdict reads ambient plans or the real session's marker.
  input=$(jq -n --arg c "$command" --arg cwd "$home_dir" --arg s "$EG_SID" \
            '{session_id: $s, tool_input: {command: $c}, cwd: $cwd}')
  local tmp_err
  tmp_err=$(mktemp)
  eg_autobind "$home_dir"
  if HOME="$home_dir" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$EG_SID" bash "$HOOK" <<< "$input" >/dev/null 2>"$tmp_err"; then
    HOOK_EXIT=0
  else
    HOOK_EXIT=$?
  fi
  split_stderr "$tmp_err"
  HOOK_VSTDERR=""
  # Only a refusal is driven again: an allowed commit can write a findings log.
  if [ "$HOOK_EXIT" -ne 0 ]; then
    eg_knob "$(HOME="$home_dir" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$EG_SID" \
      BIONIC_WALL_VERBOSE=1 bash "$HOOK" <<< "$input" 2>&1 >/dev/null || true)"
  fi
  rm -f "$tmp_err"
}

# run_hook_with_project <home> <project> <command> — run_hook with CLAUDE_PROJECT_DIR set.
run_hook_with_project() {
  local home_dir="$1" project_dir="$2" command="$3"
  local input
  input=$(jq -n --arg c "$command" --arg cwd "$project_dir" --arg s "$EG_SID" \
            '{session_id: $s, tool_input: {command: $c}, cwd: $cwd}')
  local tmp_err
  tmp_err=$(mktemp)
  eg_autobind "$project_dir"
  if HOME="$home_dir" CLAUDE_PROJECT_DIR="$project_dir" CLAUDE_CODE_SESSION_ID="$EG_SID" bash "$HOOK" <<< "$input" >/dev/null 2>"$tmp_err"; then
    HOOK_EXIT=0
  else
    HOOK_EXIT=$?
  fi
  split_stderr "$tmp_err"
  HOOK_VSTDERR=""
  if [ "$HOOK_EXIT" -ne 0 ]; then
    eg_knob "$(HOME="$home_dir" CLAUDE_PROJECT_DIR="$project_dir" CLAUDE_CODE_SESSION_ID="$EG_SID" \
      BIONIC_WALL_VERBOSE=1 bash "$HOOK" <<< "$input" 2>&1 >/dev/null || true)"
  fi
  rm -f "$tmp_err"
}

expect_allow() {
  local label="$1" home_dir="$2" command="$3"
  run_hook "$home_dir" "$command"
  if [ "$HOOK_EXIT" -eq 0 ] && [ -z "$HOOK_STDERR" ]; then
    ok "$label"
  else
    no "$label" "expected allow, exit 0, no stderr; got exit=$HOOK_EXIT stderr='$HOOK_STDERR'"
  fi
}

# The shape is asserted on $HOOK_STDERR on every refusal; the caller's substring is looked for in $HOOK_VSTDERR.
EG_LINE_RE='^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$'
EG_E1_SEEN=0; EG_E1_BAD_SHAPE=""; EG_E1_BAD_LINES=""
eg_e1_check() {  # -> 0 iff the user stream is one rendered refusal in the criterion's shape
  local line
  line=$(printf '%s\n' "$HOOK_STDERR" | /usr/bin/grep '^bionic: ' || true)
  EG_E1_SEEN=$((EG_E1_SEEN + 1))
  if ! printf '%s' "$line" | /usr/bin/grep -qE "$EG_LINE_RE"; then
    EG_E1_BAD_SHAPE="${EG_E1_BAD_SHAPE}[$HOOK_STDERR] "; return 1
  fi
  if [ "$(printf '%s\n' "$HOOK_STDERR" | /usr/bin/grep -c '^bionic: ')" != "1" ]; then
    EG_E1_BAD_LINES="${EG_E1_BAD_LINES}[$HOOK_STDERR] "; return 1
  fi
  return 0
}

expect_block() {
  local label="$1" home_dir="$2" command="$3" expected_substr="${4:-}"
  run_hook "$home_dir" "$command"
  if [ "$HOOK_EXIT" -eq 2 ] && eg_e1_check \
     && { [ -z "$expected_substr" ] || grep -q "$expected_substr" <<<"$HOOK_VSTDERR"; }; then
    ok "$label"
  else
    no "$label" "expected block exit 2, one rendered line, with substring '$expected_substr'; got exit=$HOOK_EXIT line='$HOOK_STDERR' detail='$HOOK_VSTDERR'"
  fi
}

# Minimal frontmatter: scale: wave and rigor: single keep the wave-lane machinery out of the way.
FM='---
governing-skill: canonical-sdlc
canonical_sdlc_version: 14
intent: build
rigor: single
scale: wave
deploy_target: none
use_worktree: false
has_ui: false
---'

EG_PF_DIR="$(mktemp -d)" && [ -d "$EG_PF_DIR" ] \
  || { echo "canonical-sdlc-evidence-gate.prelude.sh: no directory for the plan fixtures" >&2; exit 1; }
cleanup_dirs+=("$EG_PF_DIR")
# eg_page <dir> <step> [<log line>...] -> the path of a run at 15's page at <step>, its log the fixture's events then
#   each line given.
eg_page() {
  local p; p="$(plan_fixture --current "$2" "$1/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave)" || return 1
  shift 2; [ "$#" -eq 0 ] || { printf '%s\n' "$@" >> "$(plan_fixture_log "$p")" && seal_fixture "$p" "$(plan_fixture_log "$p")"; }
  printf '%s' "$p"
}
# One row of the one table, in plan_fixture's thirteen-cell order: <id> <agent> <status> [<worktree>].
eg_pf_row() {
  printf '| %s | 4 | build | the %s unit | %s | — | — | 30 | REQ-1 | %s.sh | %s | — | %s |' \
    "$1" "$1" "$2" "$1" "${4:-—}" "$3"
}


