#!/bin/bash
# tests/cmd-class.test.sh — payload/scripts/lib/cmd-class.sh and the two hooks that read it.
# The reader classifies argv positions, never substrings: prose, quoted strings and heredoc bodies are never argv[0].
# FIXTURE FIDELITY: protect-main's PreToolUse|Bash envelope, plus `agent_id` and `tool_input.run_in_background`, which
# the CLI omits when unset, so the arm tests `== true`; the shape is the documented one, not yet a captured payload.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
# payload/hooks is a link to <repo>/hooks and `$0` is textual, so "$(dirname "$0")/../scripts/lib" resolves only
# through payload/hooks; both spellings are driven.
PAYLOAD_HOOKS="$REPO_ROOT/payload/hooks"
PLAIN_HOOKS="${BIONIC_HOOKS_DIR}"
LIB="$REPO_ROOT/payload/scripts/lib/cmd-class.sh"
BG_GUARD="$PAYLOAD_HOOKS/bash-walls.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/cmd-class-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="7b2ae913-0c4f-4d21-9a55-13e0c7ab4d10"
AGENT_ID="as5class-91ab3cd7e5f20114"

FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME/.claude/projects/-sandbox"
: > "$FAKE_HOME/.claude/projects/-sandbox/$SID.jsonl"

section "C1 — the library reads argv positions, never prose"
# A child bash sources the library, so a `set -e`/`set -u` collision or a stray write to the caller's shell shows here.
class_of() {  # <command> -> the library's verdict
  printf '%s' "$1" | bash -c '
    set -uo pipefail
    . "$1" || { echo "SOURCE-FAILED"; exit 1; }
    cmd_class "$(cat)"
  ' _ "$LIB" 2>&1
}

case_is() {  # <expected class> <command> [label]
  local want="$1" cmd="$2" got
  got=$(class_of "$cmd")
  expect_eq "${3:-$want: $cmd}" "$want" "$got"
}

case_is suite 'bash tests/run.sh'
case_is suite 'bash tests/run.sh --serial'
case_is suite 'bash tests/cmd-class.test.sh'
case_is suite 'bash test.sh'
case_is suite 'pytest'
case_is suite 'pytest tests/'
case_is suite 'npm test'
case_is suite 'pnpm test'
case_is suite 'yarn test'
case_is suite 'go test ./...'
case_is suite 'cargo test'
case_is suite 'make test'
case_is suite 'make check'
case_is suite 'cd /tmp/x && bash tests/run.sh'
case_is suite 'FOO=1 bash tests/run.sh'
case_is suite 'cd x && FARM_OUT_ALLOW= bash tests/run.sh'
case_is suite 'bash tests/run.sh 2>&1 | tee /tmp/evidence.log'
case_is suite 'env nohup timeout 30 bash tests/run.sh'
case_is suite "bash -c 'bash tests/run.sh'"
case_is suite '/usr/local/bin/pytest tests/'

case_is suite 'setsid bash tests/run.sh'

case_is build 'make'
case_is build 'make widget'
case_is build 'npm run build'
case_is build 'cargo build'
case_is build 'go build ./...'
case_is build 'docker build .'

case_is browser 'npx playwright test e2e/x.spec.ts'
case_is browser 'playwright test'
case_is browser 'pnpm playwright test'
case_is browser 'cypress run'
case_is browser 'npx lighthouse http://localhost:3000'
case_is compile 'next dev'
case_is compile 'npx next build'
case_is compile 'next start'
case_is suite 'npx vitest run'

case_is install 'npm install'
case_is install 'pnpm add left-pad'
case_is install 'pip3 install requests'
case_is install 'uv sync'
case_is install 'brew install jq'

case_is bootstrap 'bash claude-bootstrap.sh'
case_is bootstrap './claude-bootstrap.sh'

case_is suite 'sudo bash tests/run.sh'
case_is suite 'sudo -u ci bash tests/run.sh'
case_is suite '( bash tests/run.sh )'
case_is suite '(bash tests/run.sh)'
case_is suite '{ bash tests/run.sh; }'
case_is suite 'if true; then bash tests/run.sh; fi'
case_is suite 'for i in 1; do bash tests/run.sh; done'
case_is suite '! bash tests/run.sh'
case_is suite 'xargs bash tests/run.sh'
case_is suite 'xargs -I{} bash tests/run.sh'
case_is suite 'nice -n 10 bash tests/run.sh'
case_is suite 'exec bash tests/run.sh'
case_is suite 'ssh box bash tests/run.sh'
case_is suite 'find . -exec bash tests/run.sh \;'
case_is suite 'true & bash tests/run.sh'
case_is suite 'eval "bash tests/run.sh"'
case_is suite "sh -c 'sudo bash tests/run.sh'"

case_is suite './tests/run.sh'
case_is suite 'tests/run.sh'
case_is suite './tests/run.sh --serial'
case_is suite './tests/cmd-class.test.sh'
case_is suite 'tests/cmd-class.test.sh'
case_is suite './test.sh'
case_is suite 'cd tests && bash run.sh'
case_is suite '(cd tests; bash run.sh)'
case_is suite 'cd tests && bash run.sh 2>&1 | tee /tmp/e.log'
case_is suite 'bash -c "./tests/run.sh"'
case_is suite 'sudo ./tests/run.sh'

case_is none 'ls tests/run.sh'
case_is none 'cat ./tests/run.sh'
case_is none 'echo "sudo bash tests/run.sh"'
case_is none "echo '( bash tests/run.sh )'"
case_is none 'vim tests/run.sh'
case_is none 'git add tests/run.sh'
case_is none 'find . -name run.sh'
case_is none 'bash run.sh'
case_is none 'run.sh'
case_is none 'sudo git status'

case_is none '/bin/bash /private/tmp/x/run.sh'
case_is none 'bash scripts/run.sh'
case_is none './run.sh'
case_is none 'sh run.sh'
case_is none 'scripts/run.sh'
case_is none './scripts/run.sh --serial'
case_is none 'sudo bash /tmp/scratch/replay/run.sh'
case_is suite 'bash tests/run.sh'
case_is suite './tests/run.sh'
case_is suite 'bash /abs/repo/tests/run.sh'
case_is suite 'tests/run.sh --serial'
case_is suite '/abs/repo/tests/run.sh'
case_is suite '/bin/bash /abs/repo/tests/run.sh --serial'
case_is none 'bash tests/run.sh --dry-run'
case_is none '/abs/repo/tests/run.sh --help'

head_of() { bash -c '. "$1" || exit 1; cmd_unwrap_head "$2"' _ "$LIB" "$2" 2>&1; }
expect_eq "head: a bare command is unchanged"      'npx create-thing' "$(head_of _ 'npx create-thing')"
expect_eq "head: env prefix comes off"             'npx create-thing' "$(head_of _ 'env npx create-thing')"
expect_eq "head: an ordinary assignment comes off" 'npx create-thing' "$(head_of _ 'FOO=1 npx create-thing')"
expect_eq "head: sudo comes off"                   'npx create-thing' "$(head_of _ 'sudo npx create-thing')"
expect_eq "head: timeout <n> comes off"            'npx create-thing' "$(head_of _ 'timeout 60 npx create-thing')"
expect_eq "head: nohup comes off"                  'npx create-thing' "$(head_of _ 'nohup npx create-thing')"
expect_eq "head: one sh -c wrapper comes off"      'npx create-thing' "$(head_of _ "sh -c 'npx create-thing'")"
expect_eq "head: eval comes off"                   'npx create-thing' "$(head_of _ 'eval "npx create-thing"')"
expect_eq "head: bash <(cat F) collapses to the script" 'bash tests/run.sh' "$(head_of _ 'bash <(cat tests/run.sh)')"

case_is none 'git commit -m "make the row green"'
case_is none 'echo "npm install done"'
case_is none "echo 'make sure the row is green'"
case_is none 'git commit -m "run npm install first"'
case_is none 'ls claude-bootstrap.sh'
case_is none 'make clean'
case_is none 'echo remake'
case_is none 'echo make sure the row is green'
case_is none 'cat notes.md | grep make'
case_is none 'grep -n "bash tests/run.sh" notes.md'

HEREDOC_CMD="python3 - <<'EOF'
pytest tests/policies
152 passed
bash tests/run.sh
make sure the row is green
npm install first
EOF"
case_is none "$HEREDOC_CMD" "none: a heredoc body carrying suite/build/install words"

HEREDOC_DASH="cat <<-END > /tmp/notes.txt
	make the row green
	END"
case_is none "$HEREDOC_DASH" "none: a <<- heredoc body with a tab-indented terminator"

HEREDOC_THEN_SUITE="cat <<'EOF' > /tmp/n.txt
make the row green
EOF
bash tests/run.sh"
case_is suite "$HEREDOC_THEN_SUITE" "suite: a real command AFTER a heredoc still classifies"

section "C4 — background-suite-guard inside the compound (AC-23, AC-24)"
# hooks.json registers hooks/bash-walls.sh alone, so a wrapper cannot silence the other walls. Each payload but the
# main-thread cell carries `agent_type`, so farm-out-reminder leaves and the background arm answers alone.
mk_bash_payload() {  # <cwd> <command> [agent_id] [run_in_background:true|false|omit]
  local bg="${4:-omit}"
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" --arg a "${3:-}" \
        --arg bg "$bg" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      permission_mode:"bypassPermissions",
      hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:({command:$cmd}
                  + (if $bg == "omit" then {} else {run_in_background: ($bg == "true")} end)),
      tool_use_id:"toolu_01cmdclass"}
     + (if $a == "" then {} else {agent_id:$a, agent_type:"test-runner"} end)'
}

OUT=""; ERR=""; ST=0
run_hook() {  # <payload> <hook> [args...]
  local payload="$1"; shift
  # BIONIC_PLUGINS_DIR is an empty sandbox, since the loader heals before it fails and must never load this machine's
  # bionic; the session id is the payload's, since the arming roster's name comes from it.
  local _sid; _sid=$(printf '%s' "$payload" | jq -r '.session_id // ""' 2>/dev/null) || _sid=""
  OUT=$(printf '%s' "$payload" | env HOME="$FAKE_HOME" CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" \
          BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$_sid" \
          CLAUDE_PROJECT_DIR= bash "$@" 2>"$SANDBOX/.err")
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
  return 0
}

SUPERSET_SUITES=(
  'sudo bash tests/run.sh'
  '( bash tests/run.sh )'
  'if true; then bash tests/run.sh; fi'
  'xargs bash tests/run.sh'
  './tests/run.sh'
  'tests/run.sh'
  'cd tests && bash run.sh'
  '(cd tests; bash run.sh)'
)

make_repo() {  # <name> -> an armed repo of an ENGAGED session
  local repo="$SANDBOX/$1/repo"
  mkdir -p "$repo/.bionic/tmp"
  # engaged: the wall steps aside for a session that never invoked the skill
  : > "$repo/.bionic/tmp/engaged-$SID.state"
  git -C "$repo" init -q 2>/dev/null
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name "T"
  echo seed > "$repo/README.md"
  git -C "$repo" add README.md
  git -C "$repo" commit -qm seed 2>/dev/null
  {
    roster_header
    # the full-tree budget, so the BUDGET arm stays out of cells meant for the BACKGROUND one
    roster_row_fixture "session=$SID" name=guarded "agent_id=$AGENT_ID" \
      suites_allowed=run.sh suites_source=declared files=
  } > "$repo/.bionic/tmp/roster-$SID.state"
  chmod 600 "$repo/.bionic/tmp/roster-$SID.state"
  printf '%s' "$repo"
}
GREPO=$(make_repo guarded)

run_compound() {  # <payload> — straight into hooks/bash-walls.sh, as hooks.json registers it
  run_hook "$1" "$BG_GUARD"
}


run_compound "$(mk_bash_payload "$GREPO" 'bash tests/run.sh' "$AGENT_ID" true)"
expect_contains "AC-23 a backgrounded suite in an agent context of an armed session is REFUSED" \
  "suite-run refused — a backgrounded suite's result is never read" "$ERR"
expect_eq "AC-23 …on the person's channel: exit 2 with nothing on stdout" "2|" "$ST|$OUT"
expect_contains "AC-23 …and the refusal names the foreground tee form" "2>&1 | tee" "$ERR"
expect_contains "AC-23 …quoting the command it refused" "bash tests/run.sh" "$ERR"

# The background arm's silence is read as the exit status; the main-thread cell is answered by farm-out-reminder's deny.
run_compound "$(mk_bash_payload "$GREPO" 'bash tests/run.sh' "$AGENT_ID" omit)"
expect_eq "AC-24 the same command with no run_in_background is ALLOWED by the background arm" 0 "$ST"

run_compound "$(mk_bash_payload "$GREPO" 'bash tests/run.sh' "$AGENT_ID" false)"
expect_eq "AC-24 run_in_background false is ALLOWED by the background arm" 0 "$ST"

run_compound "$(mk_bash_payload "$GREPO" 'bash tests/run.sh' "" true)"
expect_eq "AC-24 a MAIN-THREAD payload (no agent_id) leaves the arm silent" 0 "$ST"

# Bypass mode and a stated budget, so "silently" means both streams empty.
expect_silent_as_typed() {  # <label> <command> — both streams empty: no deny, no advisory, no updatedInput
  expect_empty "$1" "$ERR$OUT"
  expect_eq "$1 …no updatedInput, so the harness runs [$2] byte-identical (AC-16's refusals are the positive)" "" \
    "$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.updatedInput.command // empty' 2>/dev/null)"
}
run_compound "$(mk_bash_payload "$GREPO" 'git status --short' "$AGENT_ID" true)"
expect_eq "AC-24 a non-suite command backgrounded is ALLOWED" 0 "$ST"
expect_silent_as_typed "AC-24 …silently" 'git status --short'

run_compound "$(mk_bash_payload "$GREPO" 'git commit -m "make the row green"' "$AGENT_ID" true)"
expect_eq "AC-24 …and B-5's prose case is not a suite either" 0 "$ST"
expect_silent_as_typed "AC-24 …silently, on both streams" 'git commit -m "make the row green"'

for sc in "${SUPERSET_SUITES[@]}"; do
  run_compound "$(mk_bash_payload "$GREPO" "$sc" "$AGENT_ID" true)"
done
run_compound "$(mk_bash_payload "$GREPO" 'echo "sudo bash tests/run.sh"' "$AGENT_ID" true)"
expect_eq "AC-16 …but prose naming a suite is still ALLOWED" 0 "$ST"
expect_silent_as_typed "AC-16 …in silence, from both walls" 'echo "sudo bash tests/run.sh"'

# The verdict is read by the arm's own sentence, not an exit code the compound shares with farm-out-reminder.
UREPO=$(make_repo unarmed)
rm -f "$UREPO/.bionic/tmp/roster-$SID.state"
run_compound "$(mk_bash_payload "$UREPO" 'bash tests/run.sh' "$AGENT_ID" true)"
expect_eq "an unarmed session leaves the arm silent even for a backgrounded suite" 0 "$ST"
run_compound "$(mk_bash_payload "$GREPO" 'bash tests/run.sh' "$AGENT_ID" true)"

section "C6 — every source in payload/hooks/*.sh resolves inside payload/"
# A sourced library the installer misses is a silently inert wall: each hook literal is expanded under both spellings
# of the hooks directory, and at least one expansion must exist, every one under <repo>/payload/.
WALLS_LIB="$(dirname "$LIB")/walls.sh"
SRC_LITERALS=$( { /usr/bin/grep -hoE '\$\(dirname "\$0"\)/[^"]*\.sh' "$PAYLOAD_HOOKS"/*.sh \
                    | sed 's|^\$(dirname "\$0")||'
                  /usr/bin/grep -hoE '&& pwd\)/[^"]*\.sh' "$PAYLOAD_HOOKS"/*.sh \
                    | sed 's|^&& pwd)||'
                  for _c6_want in $( { /usr/bin/grep -hoE '^BIONIC_LIB_WANT="[^"]*"' "$PAYLOAD_HOOKS"/*.sh \
                                         | sed -E 's/^BIONIC_LIB_WANT="//; s/"$//'
                                       /usr/bin/grep -hoE '^BIONIC_WALL_LIBS_[A-Za-z0-9_]*="[^"]*"' "$WALLS_LIB" \
                                         | sed -E 's/^BIONIC_WALL_LIBS_[A-Za-z0-9_]*="//; s/"$//'
                                     } 2>/dev/null | tr ' ' '\n' | sort -u); do
                    printf '/../scripts/lib/%s\n/../payload/scripts/lib/%s\n' "$_c6_want" "$_c6_want"
                  done
                } 2>/dev/null | sort -u)
if [ -n "$SRC_LITERALS" ]; then ok "payload/hooks reaches sibling files by relative path"; else
  no "payload/hooks reaches sibling files by relative path" "found none to check"
fi

# Three readings of one literal: the installed plugin (`..` lexical), ${CLAUDE_PLUGIN_ROOT} over this checkout
# (`..` through the link), and tests/lib/resolve-roots.sh (<repo>/hooks).
lexnorm() {  # lexical a/b/../c, no filesystem, no symlink following
  awk -v p="$1" 'BEGIN {
    n = split(p, a, "/"); k = 0
    for (i = 1; i <= n; i++) {
      if (a[i] == "" || a[i] == ".") continue
      if (a[i] == "..") { if (k > 0) k--; continue }
      st[++k] = a[i]
    }
    s = ""; for (i = 1; i <= k; i++) s = s "/" st[i]
    print (s == "" ? "/" : s)
  }'
}
SRC_BAD=""
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  found=0
  # `../payload/scripts/lib/...` resolves only through the link, so the pin is per basename, not per spelling
  case "$rel" in /../payload/scripts/lib/*) continue ;; esac
  for cand in "$(lexnorm "$PAYLOAD_HOOKS$rel")" "$PAYLOAD_HOOKS$rel" "$PLAIN_HOOKS$rel"; do
    [ -f "$cand" ] || continue
    found=1
    phys="$(cd "$(dirname "$cand")" && pwd -P)/$(basename "$cand")"
    case "$phys" in
      "$REPO_ROOT"/*) : ;;
      *) SRC_BAD="$SRC_BAD escapes-checkout:$rel($phys)" ;;
    esac
  done
  [ "$found" = 1 ] || SRC_BAD="$SRC_BAD unresolvable:$rel"
done <<EOF
$SRC_LITERALS
EOF
expect_eq "every relative sibling reference resolves, and never outside the checkout" "" "$SRC_BAD"
expect_eq "the installed-plugin reading of the cmd-class source lands on the shipped library" \
  "$REPO_ROOT/payload/scripts/lib/cmd-class.sh" \
  "$(lexnorm "$PAYLOAD_HOOKS/../scripts/lib/cmd-class.sh")"
expect_contains "…and the extractor sees the cmd-class library (shape A)" "cmd-class.sh" "$SRC_LITERALS"
expect_contains "…and the sweeper handoff (shape B)" "session-sweeper.sh" "$SRC_LITERALS"
# hooks/bash-walls.sh's WANT line does not name cmd-class.sh; the per-wall table does.
expect_absent "…and the Bash walls' own WANT line does not name it, which is why the table is swept" \
  "cmd-class.sh" "$(/usr/bin/grep -hoE '^BIONIC_LIB_WANT="[^"]*"' "$PAYLOAD_HOOKS"/bash-walls.sh)"
expect_nonempty "…(non-vacuity: the Bash walls do declare a WANT line to read)" \
  "$(/usr/bin/grep -hoE '^BIONIC_LIB_WANT="[^"]*"' "$PAYLOAD_HOOKS"/bash-walls.sh)"
expect_contains "…while the per-wall table declares it, for the two walls that read it" \
  "cmd-class.sh" "$(/usr/bin/grep -hoE '^BIONIC_WALL_LIBS_[A-Za-z0-9_]*="[^"]*"' "$WALLS_LIB")"

section "C7 — the file claims: WHICH suite a command runs (S13, AC-21)"

targets_of() {  # <command> -> the basename of each file claim, newline-joined
  printf '%s' "$1" | bash -c '
    set -uo pipefail
    . "$1" || { echo "SOURCE-FAILED"; exit 1; }
    cmd_suite_claims "$(cat)" | awk -F"\t" "\$1 == \"file\" || \$1 == \"only\" { print \$2 }"
  ' _ "$LIB" 2>&1
}

targets_are() {  # <expected, newline-joined> <command>
  expect_eq "targets [$2]" "$1" "$(targets_of "$2")"
}

targets_are 'run.sh'       'bash tests/run.sh'
targets_are 'run.sh'       'bash tests/run.sh --serial'
targets_are 'run.sh'       'bash -x tests/run.sh'
targets_are 'cmd-class.test.sh' 'bash tests/cmd-class.test.sh'
targets_are 'test.sh'      'bash test.sh'
targets_are 'run.sh'       './tests/run.sh'
targets_are 'run.sh'       'tests/run.sh'
targets_are 'run.sh'       'cd tests && bash run.sh'
targets_are 'run.sh'       '(cd tests; bash run.sh)'
targets_are 'run.sh'       'sudo bash tests/run.sh'
targets_are 'run.sh'       '( bash tests/run.sh )'
targets_are 'run.sh'       'if true; then bash tests/run.sh; fi'
targets_are 'run.sh'       'FARM_OUT_ALLOW=1 bash tests/run.sh'
targets_are 'run.sh'       'PIN=/tmp/p PATH=$PIN:$PATH bash tests/run.sh'
targets_are 'loader.test.sh' 'bash "$REPO/tests/loader.test.sh"'
targets_are 'width.test.sh' 'bash tests/width.test.sh 2>&1 | tee /tmp/w.log'

targets_are 'a.test.sh
b.test.sh' 'bash tests/a.test.sh && bash tests/b.test.sh'
targets_are 'a.test.sh
run.sh' 'bash tests/a.test.sh; ./tests/run.sh'
targets_are 'a.test.sh' 'bash tests/a.test.sh && bash tests/a.test.sh'

for sc in "${SUPERSET_SUITES[@]}"; do
  expect_eq "C7 [$sc] is suite-class" "suite" "$(class_of "$sc")"
  expect_eq "C7 …and names its suite" "run.sh" "$(targets_of "$sc")"
done

targets_are '' 'git status --short'
targets_are '' 'echo "bash tests/run.sh"'
targets_are '' 'echo run bash tests/run.sh first'
targets_are '' 'git commit -m "make the row green"'
targets_are '' 'ls tests/run.sh'
targets_are '' 'bash run.sh'
targets_are '' 'cat <<EOF
bash tests/run.sh
EOF'
# fileless: these name no file this repo budgets by
for fileless in 'pytest' 'npm test' 'go test ./...' 'make test' 'make check' 'cargo test'; do
  expect_eq "C7 [$fileless] is suite-class" "suite" "$(class_of "$fileless")"
  expect_eq "C7 …and names no suite FILE" "" "$(targets_of "$fileless")"
done


section "TABLE — the heavy class names are spelled in the classifier's table and nowhere else"
# Comments and the setup, doctor and deps prose are not class sites.
TB_BEGIN=$(/usr/bin/grep -n '^# HEAVY-CLASS-TABLE-BEGIN' "$LIB" | cut -d: -f1)
TB_END=$(/usr/bin/grep -n '^# HEAVY-CLASS-TABLE-END' "$LIB" | cut -d: -f1)
expect_true "TB1 the table is marked in the classifier" test -n "$TB_BEGIN" -a -n "$TB_END"
TB_SPELLED=$(/usr/bin/grep -rnwE --include='*.sh' 'browser|compile' "$REPO_ROOT/hooks" "$REPO_ROOT/payload" \
  | awk -F: -v lib="$LIB" -v b="${TB_BEGIN:-0}" -v e="${TB_END:-0}" '
      $1 ~ /\/(setup|doctor|deps)\.sh$/ { next }
      { f = $1; n = $2; line = $0; sub(/^[^:]*:[^:]*:/, "", line) }
      line ~ /^[ \t]*#/ { next }
      f == lib && n >= b && n <= e { next }
      { print f ":" n }')
expect_empty "TB2 no site outside the table spells a heavy class" "$TB_SPELLED"
expect_true "TB2 control: the table itself spells them" test "$(/usr/bin/grep -cwE 'browser|compile' "$LIB")" -gt 0
TB_BAD=""; TB_ROWS=0
while read -r tb_c tb_t tb_w; do
  [ -n "$tb_c" ] || continue
  TB_ROWS=$((TB_ROWS + 1))
  [ "$tb_w" != "*" ] || tb_w=x
  [ "$(class_of "$tb_t $tb_w")" = "$tb_c" ] || TB_BAD="$TB_BAD $tb_t/$tb_w"
  expect_true "TB3 cmd_class_heavy accepts '$tb_c'" bash -c '. "$1" && cmd_class_heavy "$2"' _ "$LIB" "$tb_c"
done <<EOF2
$(bash -c '. "$1" && printf "%s\n" "$CMD_HEAVY_TABLE"' _ "$LIB")
EOF2
expect_true "TB3 the table has rows to check" test "$TB_ROWS" -ge 4
expect_empty "TB3 every table row is what the classifier answers for it" "$TB_BAD"
expect_true "TB3 …and 'build' is not heavy" bash -c '. "$1" && ! cmd_class_heavy build && ! cmd_class_heavy ""' _ "$LIB"

finish
