#!/bin/bash
# tests/stash-wall.test.sh — hooks/bash-walls.sh refuses a dispatched agent's git stash: the stash is one shelf in the
# person's repository, shared by every worker. Any real `git stash` (list and create included), a `git update-ref`
# naming refs/stash and every `git reflog` subcommand but show, list and exists (whatever ref or option it names) are
# refused in an engaged session for a call that carries an agent id, with no roster needed; a command that only names
# the words, or a reflog command that reads, passes, and the orchestrator's own call passes.
# Every command here is a payload the hook judges; none is run. HOME, CLAUDE_CONFIG_DIR and BIONIC_PLUGINS_DIR point
# into the sandbox so the loader cannot reach the installed plugin.
# FIXTURE FIDELITY: each repository is tests/lib/bash-walls-world.sh's real `git init` with the engaged marker the
# wall's engagement guard reads, and no roster file, so a refusal cannot come from a wall that needs one. The payload's shape (agent_id with agent_type,
# tool_input.command) is tests/background-suite-guard.test.sh's mk_payload.
# ANTI-VACUITY: every section that asserts a pass first refuses a real stash in the same fixture, on the same stderr.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
# mk_repo <name> [engaged:yes|no]: a fixture repository with one commit, and no roster, because the stash arm needs none.
. "$(dirname "$0")/lib/bash-walls-world.sh" || { echo "stash-wall.test.sh: cannot load lib/bash-walls-world.sh"; exit 1; }

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
WALLS="$REPO_ROOT/payload/hooks/bash-walls.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/stash-wall-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="7c1d2e3f-4a5b-4c6d-8e9f-0a1b2c3d4e5f"
ACTOR="as60worker-9f8e7d6c5b4a3210"
REFUSED="bionic: stash refused — the stash is one shelf shared by every worker (commit on your own branch)"

FAKE_HOME="$SANDBOX/home"
mkdir -p "$FAKE_HOME/.claude/projects/-sandbox"
: > "$FAKE_HOME/.claude/projects/-sandbox/$SID.jsonl"

# mk_payload <cwd> <command> [agent_id] — a PreToolUse Bash payload; an agent id brings its agent type with it.
mk_payload() {
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" --arg a "${3:-}" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      permission_mode:"bypassPermissions",
      hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:$cmd, timeout: 86400000},
      tool_use_id:"toolu_01stashwall"}
     + (if $a == "" then {} else {agent_id:$a, agent_type:"bionic:senior-implementor"} end)'
}

ERR=""; ST=0
EXTRA_ENV=""
walled() {  # <repo> <command> [agent_id] — runs the wall on that call; sets ST and ERR
  # shellcheck disable=SC2086  # EXTRA_ENV is this file's own space-free assignments
  mk_payload "$1" "$2" "${3-$ACTOR}" | env HOME="$FAKE_HOME" CLAUDE_CONFIG_DIR="$FAKE_HOME/.claude" \
    BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= $EXTRA_ENV \
    bash "$WALLS" >/dev/null 2>"$SANDBOX/.err"
  ST=$?
  ERR=$(cat "$SANDBOX/.err")
}

refused() {  # <label> <repo> <command> [agent_id]
  walled "$2" "$3" "${4-$ACTOR}"
  expect_status "$1: exit 2" 2 "$ST"
  expect_contains "$1: the stash line" "$REFUSED" "$ERR"
}

passes() {  # <label> <repo> <command> [agent_id] — the stash wall says nothing and the call runs
  walled "$2" "$3" "${4-$ACTOR}"
  expect_status "$1: exit 0" 0 "$ST"
  expect_absent "$1: no stash line" "stash refused" "$ERR"
}

section "w1 — a worker's real stash, in any form, is refused before it runs"
R1=$(mk_repo w1)
expect_false "w1: the fixture has no roster" test -e "$R1/.bionic/tmp/roster-$SID.state"
refused "w1a git stash" "$R1" "git stash"
refused "w1b git stash list" "$R1" "git stash list"
refused "w1c git -C <dir> stash push" "$R1" "git -C $R1 stash push -u -m keep"
refused "w1d git update-ref -d refs/stash" "$R1" "git update-ref -d refs/stash"
refused "w1e update-ref writing refs/stash" "$R1" "git update-ref refs/stash HEAD"
refused "w1f git stash create, chained" "$R1" "git stash create >/dev/null 2>&1 || true"
refused "w1g a stash list behind a tidy step" "$R1" "git add -A; git stash list >/dev/null 2>&1; echo; git diff --cached README.md"
refused "w1h git stash list piped" "$R1" "git stash list 2>/dev/null | head -0"
refused "w1i a stash after an add" "$R1" "git add -N . 2>/dev/null; git stash 2>/dev/null; true"
refused "w1j prefixes" "$R1" "FOO=1 command /usr/bin/git --no-pager stash show"
refused "w1k a subshell" "$R1" "(cd $R1 && git stash pop)"
refused "w1l bash -c" "$R1" "bash -c 'git stash drop'"
refused "w1m quotes inside the word" "$R1" "git 'sta'sh list"
refused "w1n a backslash inside the word" "$R1" 'git st\ash list'
refused "w1o a quoted ref" "$R1" 'git update-ref -d "refs/stash"'
refused "w1p reflog delete of refs/stash@{0}" "$R1" 'git reflog delete refs/stash@{0}'
refused "w1q reflog delete of stash@{0}" "$R1" 'git reflog delete stash@{0}'
refused "w1r reflog expire of refs/stash" "$R1" 'git reflog expire --expire-unreachable=now refs/stash'
refused "w1s reflog expire of stash" "$R1" 'git reflog expire --expire=now --expire-unreachable=now stash'
refused "w1t reflog delete, quoted ref and -C" "$R1" "git -C $R1 reflog delete --rewrite 'refs/stash@{1}'"
refused "w1u reflog delete after another ref" "$R1" 'git reflog delete HEAD@{0} refs/stash@{0}'
refused "w1v reflog expire, chained" "$R1" 'git reflog expire --expire=now stash && git gc --prune=now'
refused "w1w reflog expire --all" "$R1" 'git reflog expire --expire=now --all'
refused "w1x reflog delete --all" "$R1" 'git reflog delete --all'
refused "w1y reflog drop of refs/stash" "$R1" 'git reflog drop refs/stash'
refused "w1z reflog drop of stash" "$R1" 'git reflog drop stash'
refused "w1aa reflog drop of refs/stash@{0}" "$R1" 'git reflog drop refs/stash@{0}'
refused "w1ab reflog drop of stash@{1}" "$R1" 'git reflog drop stash@{1}'
refused "w1ac reflog drop --all" "$R1" 'git reflog drop --all'
refused "w1ad reflog write of refs/stash" "$R1" 'git reflog write refs/stash 0000000 1111111 msg'
refused "w1ae reflog write of stash" "$R1" 'git reflog write stash 0000000 1111111 msg'
refused "w1af reflog write of refs/stash@{0}" "$R1" 'git reflog write refs/stash@{0} 0000000 1111111 msg'
refused "w1ag reflog write --all" "$R1" 'git reflog write --all'
refused "w1ah an invented subcommand naming refs/stash" "$R1" 'git reflog frobnicate refs/stash'
refused "w1ai an invented subcommand naming stash@{0}" "$R1" 'git reflog frobnicate stash@{0}'
refused "w1aj an invented subcommand with --all" "$R1" 'git reflog frobnicate --all'
refused "w1ak reflog drop, quoted ref and -C" "$R1" "git -C $R1 reflog drop 'refs/stash'"
refused "w1al reflog drop, chained" "$R1" 'git reflog drop stash && git gc'
for _sub in drop expire delete write; do
  refused "w1am reflog $_sub --a" "$R1" "git reflog $_sub --a"
  refused "w1an reflog $_sub --al" "$R1" "git reflog $_sub --al"
  refused "w1ao reflog $_sub naming another ref" "$R1" "git reflog $_sub refs/heads/main"
  refused "w1ap reflog $_sub naming no ref" "$R1" "git reflog $_sub"
done
refused "w1aq reflog expire --expire=now --al" "$R1" 'git reflog expire --expire=now --al'
refused "w1ar reflog expire --expire=now --a" "$R1" 'git reflog expire --expire=now --a'
EXTRA_ENV="BIONIC_WALL_VERBOSE=1"
walled "$R1" "git stash list"
expect_contains "w1: the detail names the person's repository" "one shelf in the person's repository, shared by every worker" "$ERR"
EXTRA_ENV=""

section "w2 — a worker's command that only names the words passes"
R2=$(mk_repo w2)
refused "w2 control: git stash in the same fixture" "$R2" "git stash"
passes "w2a git commit -m \"git stash\"" "$R2" 'git commit -m "git stash"'
passes "w2b grep -n \"git stash\" f" "$R2" 'grep -n "git stash" README.md'
passes "w2c a heredoc body" "$R2" $'cat <<\'EOF\'\ngit stash\nEOF'
passes "w2d git log --grep=stash" "$R2" "git log --grep=stash --oneline"
passes "w2e update-ref of another ref" "$R2" "git update-ref refs/heads/stash-notes HEAD"
passes "w2f a branch named for the word" "$R2" "git branch stash-notes"
passes "w2g reading the ref file" "$R2" "cat .git/refs/stash 2>/dev/null; true"
passes "w2h echo" "$R2" "echo git stash"
refused "w2 control: a reflog delete of refs/stash in the same fixture" "$R2" 'git reflog delete refs/stash@{0}'
passes "w2i reflog show refs/stash reads" "$R2" "git reflog show refs/stash"
passes "w2j reflog show stash reads" "$R2" "git reflog show stash"
refused "w2k reflog delete of another ref" "$R2" 'git reflog delete refs/heads/main@{0}'
refused "w2l reflog expire of another ref" "$R2" 'git reflog expire --expire=now refs/heads/stash-notes'
refused "w2m reflog expire of HEAD" "$R2" 'git reflog expire --expire=now HEAD'
refused "w2n reflog delete of a branch named stash-notes" "$R2" 'git reflog delete stash-notes@{0}'
passes "w2o reflog alone" "$R2" "git reflog"
refused "w2p reflog delete with no ref" "$R2" "git reflog delete"
passes "w2q reflog show --all reads" "$R2" "git reflog show --all"
passes "w2r reflog list reads" "$R2" "git reflog list"
passes "w2s reflog exists refs/stash reads" "$R2" "git reflog exists refs/stash"
passes "w2t reflog show stash@{0} reads" "$R2" 'git reflog show stash@{0}'
passes "w2u reflog show refs/stash@{1} reads" "$R2" 'git reflog show refs/stash@{1}'
refused "w2v a bare word after reflog is a subcommand, stash" "$R2" "git reflog stash"
refused "w2w a bare word after reflog is a subcommand, refs/stash@{0}" "$R2" 'git reflog refs/stash@{0}'
passes "w2x the bare form with --all reads" "$R2" "git reflog --all"
refused "w2y reflog drop of another ref" "$R2" 'git reflog drop refs/heads/main'
refused "w2z reflog write of another ref" "$R2" 'git reflog write HEAD 0000000 1111111 msg'
refused "w2aa an invented subcommand naming another ref" "$R2" 'git reflog frobnicate refs/heads/main'

section "w2b — the word screen keeps an ordinary command from the recogniser"
# xtrace names a function the hook calls; a command with neither word never calls the recogniser, one with a word does.
R5=$(mk_repo w2b)
EXTRA_ENV="SHELLOPTS=xtrace"
walled "$R5" "git reflog show --all"
expect_contains "w2b control: a reflog command reaches the recogniser" "_wall_stash_run" "$ERR"
walled "$R5" "git stash list"
expect_contains "w2b control: a stash command reaches the recogniser" "_wall_stash_run" "$ERR"
walled "$R5" "git status --short"
expect_status "w2b: a command with neither word passes" 0 "$ST"
expect_absent "w2b: a command with neither word never reaches the recogniser" "_wall_stash_run" "$ERR"
EXTRA_ENV=""

section "w3 — the orchestrator's own call passes"
R3=$(mk_repo w3)
refused "w3 control: a worker's git stash in the same fixture" "$R3" "git stash list"
passes "w3a the orchestrator's git stash list" "$R3" "git stash list" ""
passes "w3b the orchestrator's git update-ref -d refs/stash" "$R3" "git update-ref -d refs/stash" ""
R4=$(mk_repo w3-unengaged no)
passes "w3c a worker in a session with no engaged run" "$R4" "git stash list"

finish
