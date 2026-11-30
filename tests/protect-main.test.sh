#!/bin/bash
# Tests for protect-main.sh Claude Code hook.
# Usage: bash tests/protect-main.test.sh

set -euo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

# The seam is hooks/bash-walls.sh: this wall is `wall_protect_main` in payload/scripts/lib/walls.sh.
HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"

run_hook() {
  # Feeds a simulated tool_input to the hook on stdin, built with `jq -n --arg` since some cases carry double quotes and newlines.
  local cmd="$1"
  pm_payload "$ENGAGED_REPO" "$cmd" \
    | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$HOOK" 2>/dev/null
}

# ---------- the engaged fixture ----------
# The wall speaks only where `.bionic/tmp/engaged-<sid>.state` exists under the project root, so every arm runs from a repo with one; the unengaged world is the section at the bottom.
# The environment agrees with the payload: lib/session.sh takes the env value as primary, so a leftover runner session id would pass every row for the wrong reason.
PM_SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/pmain.XXXXXX")" && pwd -P)"
SID="7a6b5c4d-3e2f-4109-8877-665544332211"
ENGAGED_REPO="$PM_SANDBOX/engaged"
PLAIN_REPO="$PM_SANDBOX/plain"
mkdir -p "$ENGAGED_REPO/.bionic/tmp" "$PLAIN_REPO/.bionic/tmp" "$PM_SANDBOX/home"
: > "$ENGAGED_REPO/.bionic/tmp/engaged-$SID.state"
export HOME="$PM_SANDBOX/home"

pm_payload() {  # <cwd> <command>
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" \
    '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:$cmd}}'
}

expect_block() {
  local label="$1"
  local cmd="$2"
  if run_hook "$cmd"; then
    no "$label" "expected BLOCK, got ALLOW"
  else
    ok "$label"
  fi
}

expect_allow() {
  local label="$1"
  local cmd="$2"
  if run_hook "$cmd"; then
    ok "$label"
  else
    no "$label" "expected ALLOW, got BLOCK"
  fi
}

FAKE_BIN=$(mktemp -d)
cat > "$FAKE_BIN/git" << 'FAKEGIT'
#!/bin/bash
# Intercept "git symbolic-ref --short HEAD" and return $FAKE_BRANCH.
# Also intercept the same call prefixed with "-C <dir>" (T5, D2: the wall now
# asks for the branch of the payload's resolved cwd via `git -C "$BIONIC_CWD"
# symbolic-ref --short HEAD`, not the hook process's own cwd) — strip a
# leading "-C <dir>" pair before matching. Pass everything else through to
# real git.
args=("$@")
if [[ "${args[0]:-}" == "-C" ]]; then
  args=("${args[@]:2}")
fi
if [[ "${args[*]}" == "symbolic-ref --short HEAD" ]]; then
  echo "${FAKE_BRANCH:-main}"
  exit 0
fi
# Fall through to real git for any other sub-command
REAL_GIT=$(which -a git | grep -v "$FAKE_BIN" | head -1)
exec "$REAL_GIT" "$@"
FAKEGIT
chmod +x "$FAKE_BIN/git"

export PATH="$FAKE_BIN:$PATH"

cleanup() { rm -rf "$FAKE_BIN"; }
trap cleanup EXIT

section "Section 1: On 'main' branch (all pushes must be BLOCKED)"
export FAKE_BRANCH="main"

expect_block "explicit: push origin main"            "git push origin main"
PM_PLAIN_RC=0; PM_PLAIN_ERR="$(pm_payload "$PLAIN_REPO" 'git push origin main' | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$HOOK" 2>&1 >/dev/null)" || PM_PLAIN_RC=$?
expect_eq "…and the same push from a repo this session never engaged: exit 0, nothing on stderr" "0|" "$PM_PLAIN_RC|$PM_PLAIN_ERR"
expect_block "explicit: push upstream main"           "git push upstream main"
expect_block "explicit: push origin master"           "git push origin master"
expect_block "bare push"                              "git push"
expect_block "push origin (implicit branch)"          "git push origin"
expect_block "push origin HEAD"                       "git push origin HEAD"
expect_block "push -u origin main"                    "git push -u origin main"
expect_block "push --set-upstream origin main"        "git push --set-upstream origin main"
expect_block "push origin HEAD:main"                  "git push origin HEAD:main"
expect_block "push origin HEAD:refs/heads/main"       "git push origin HEAD:refs/heads/main"
expect_block "force push -f"                          "git push -f origin main"
expect_block "force push --force"                     "git push --force origin main"
expect_block "force push --force-with-lease"          "git push --force-with-lease origin main"
expect_block "push in compound command"               "cd /tmp && git push origin"
expect_block "push with env prefix"                   "GIT_SSH_COMMAND=ssh git push origin main"
expect_block "compound with ||"                       "false || git push origin main"
expect_block "force push flag at end"                 "git push origin main -f"
expect_block "force push --force at end"              "git push origin feat/x --force"
expect_block "refspec push HEAD:main"                 "git push origin HEAD:main"
# A case-blind filesystem runs `GIT` as git: the capitalised push is a push.
expect_block "capitalised: GIT push origin main"      "GIT push origin main"
expect_block "capitalised: Git push (bare, on main)"  "Git push"
# `SUDO` and `BASH` run on a case-blind filesystem, so each is the push its lower-case form is.
expect_block "capitalised prefix: SUDO git push origin main"   "SUDO git push origin main"
expect_block "capitalised runner: BASH -c '<push>'"           "BASH -c 'git push origin main'"
expect_block "capitalised prefix: Env X=1 git push"            "Env X=1 git push origin main"
expect_block "capitalised prefix: NOHUP git push (bare)"       "NOHUP git push"
expect_allow "control: bash -c '<commit>' on main is admitted" "bash -c 'git commit -m x'"
expect_allow "capitalised runner: BASH -c '<commit>' is admitted exactly as bash -c is" "BASH -c 'git commit -m x'"

section "Section 2: On 'master' branch (all pushes must be BLOCKED)"
export FAKE_BRANCH="master"

expect_block "master: bare push"                      "git push"
expect_block "master: push origin"                    "git push origin"
expect_block "master: push origin HEAD"               "git push origin HEAD"
expect_block "master: push origin master"             "git push origin master"

section "Section 3: On feature branch (safe pushes must be ALLOWED)"
export FAKE_BRANCH="feat/cool-thing"

expect_allow "feature: push origin feat/cool-thing"   "git push origin feat/cool-thing"
expect_allow "feature: push -u origin feat/cool-thing" "git push -u origin feat/cool-thing"
expect_allow "feature: bare push"                     "git push"
expect_allow "feature: push origin"                   "git push origin"
expect_allow "feature: push origin HEAD"              "git push origin HEAD"

expect_block "feature: push origin main (explicit)"   "git push origin main"
expect_block "feature: push origin master (explicit)"  "git push origin master"

expect_block "feature: force push -f"                 "git push -f origin feat/cool-thing"
expect_block "feature: force push --force"            "git push --force origin feat/cool-thing"
expect_block "feature: force push --force-with-lease"  "git push --force-with-lease origin feat/cool-thing"

expect_allow "feature: push branch with main substring" "git push origin feat/maintain-state"
expect_allow "feature: push domain-main branch"        "git push origin domain-main-fix"

section "AC-E1.3/E1.5: every refusal is one line, in the criterion's shape"
# fails-when: a refusal reaches the user as more than one VERDICT line, or in any shape but
# `bionic: <verb> refused — <fact> (<fix ≤ 40 cols>)`. Each of this wall's three
# refusal sites is tripped for real; each is checked against the criterion's regex, then the exact ruled line.
# The verdict is what the rows count: the wall's `detail` follows it on the same wire, so the stream is not one line; the detail is asserted present beside the narrowed count.

PM_LINE_RE='^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$'
pm_stderr() {  # <branch> <command> -> the hook's stderr, verbatim
  FAKE_BRANCH="$1" pm_payload "$ENGAGED_REPO" "$2" \
    | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= FAKE_BRANCH="$1" \
        bash "$HOOK" 2>"$PM_SANDBOX/.err" >/dev/null
  cat "$PM_SANDBOX/.err"
}

# The branch name rides the stream beneath the verdict line: asserted on the line and on the stream separately, so neither passes over an empty capture.
PM_KNOB_OFF="$(pm_stderr "main" "git push origin feature/x")"
PM_KNOB_OFF_LINE="$(/usr/bin/grep -m1 '^bionic: ' "$PM_SANDBOX/.err")"
case "$PM_KNOB_OFF_LINE" in
  *"feature branch"*) ok "AC-E1.5 the verdict line is the ruled sentence, fix and all" ;;
  *) no "AC-E1.5 the verdict line is the ruled sentence, fix and all" "line=[$PM_KNOB_OFF_LINE]" ;;
esac
case "$PM_KNOB_OFF_LINE" in
  *'The current branch is'*) no "AC-E1.5 …and the detail sentence is NOT on that line" ;;
  *) ok "AC-E1.5 …and the detail sentence is NOT on that line" ;;
esac
case "$PM_KNOB_OFF" in
  *'The current branch is "main"'*) ok "AC-E1.5 …it is beneath it, with no knob set at all" ;;
  *) no "AC-E1.5 …it is beneath it, with no knob set at all" "got=[$PM_KNOB_OFF]" ;;
esac
pm_payload "$ENGAGED_REPO" "git push origin feature/x" \
  | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= FAKE_BRANCH="main" \
      BIONIC_WALL_VERBOSE=1 bash "$HOOK" 2>"$PM_SANDBOX/.errv" >/dev/null || true
PM_KNOB_ON="$(cat "$PM_SANDBOX/.errv")"
case "$PM_KNOB_ON" in
  *'The current branch is "main"'*) ok "AC-E1.5 with BIONIC_WALL_VERBOSE=1 the detail names the branch" ;;
  *) no "AC-E1.5 with BIONIC_WALL_VERBOSE=1 the detail names the branch" "got=[$PM_KNOB_ON]" ;;
esac
if printf '%s' "$PM_KNOB_ON" | head -1 | /usr/bin/grep -qE "$PM_LINE_RE"; then
  ok "AC-E1.5 …and the one line is still the first of it"
else
  no "AC-E1.5 …and the one line is still the first of it"
fi

rm -rf "$PM_SANDBOX"

finish
