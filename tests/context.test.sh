#!/bin/bash
# tests/context.test.sh — payload/scripts/lib/context.sh: THE ONE CONTEXT PREAMBLE
#
# Six lines every hook needs (read the payload, find the cwd, find the root, resolve the session id, ask whether
# this session engaged bionic, ask which run it is in) are asked once here and answered the same way for every
# caller, so no hook keeps its own cwd ladder, shape guard or empty-id action.
#
# THE EIGHT VALUES, and the fact that each is a VALUE and not an action:
#
#   BIONIC_INPUT      the payload text, read from stdin at most once
#   BIONIC_CWD        the one ladder: CLAUDE_PROJECT_DIR if it names a PROJECT,
#                     else the payload's `.cwd` if a directory, else `pwd`
#   BIONIC_ROOT       project_root "$BIONIC_CWD"
#   BIONIC_SID        session_id, past the one shape guard
#   BIONIC_ENGAGED    0 or 1 — a VALUE, because session-start prints a bystander
#                     line where the other fourteen exit
#   BIONIC_RUN_WORD   bound-open | bound-closed | fallback | none — or `unset`,
#                     the sentinel for a caller that did not set
#                     BIONIC_CONTEXT_WANT_RUN=1 (section 4)
#   BIONIC_RUN_PLAN   the plan path the verdict names, empty for `none` and for
#                     the `unset` sentinel
#   BIONIC_WORKTREE   the linked worktree the root was mapped from, empty when
#                     the walk mapped none
#
# The verdict is a value and not a decision: the hooks carrying the 4-branch `case` do different things on
# `bound-closed` (two exit 0, two blank the plan and continue, the governing skill prints a line and falls through,
# the evidence gate treats it as `bound-open`), so a library that acted on it would silently change four hooks.
#
# The return code is the whole contract. `bionic_context` returns 1 when it cannot identify the session (no root, an
# empty session id, an id with a character outside [A-Za-z0-9_-]) and 0 otherwise. Every caller spells that
# `bionic_context || exit 0`, so a guard that returned 0 on a malformed id would arm every wall on a key that
# addresses a file outside the state directory.
#
# Hermetic: every fixture is a directory under one mktemp sandbox, HOME is overridden into it so the ancestor walk
# cannot escape into the real checkout, and the library is sourced in a child shell per probe so no row is answered
# by a variable an earlier row left set.
#
# Usage: bash tests/context.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/context.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/context-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT
mkdir -p "$SANDBOX/home"

SID="c0ntext1-2222-3333-4444-555555555555"

# ── the fixtures

# mk_repo <name> <state> -> a project root. state = bare|engaged|open|closed
#   bare    : a directory with a .bionic, no engagement marker, no plan
#   engaged : the marker for $SID, no plan
#   open    : engaged, plus a plan page at 15 whose run's log stands at step 4
#   closed  : engaged, plus a plan page at 15 whose run's log stands at step 9, delivered
mk_repo() {
  local name="$1" state="$2"
  local root="$SANDBOX/repos/$name"
  mkdir -p "$root/.bionic/tmp" "$root/.bionic/docs/plans/epic-99"
  case "$state" in
    engaged|open|closed) : > "$root/.bionic/tmp/engaged-$SID.state" ;;
  esac
  local cur=""
  case "$state" in open) cur=4 ;; closed) cur=9 ;; esac
  if [ -n "$cur" ]; then
    printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# fixture plan\n' > "$root/.bionic/docs/plans/epic-99/wave-01.plan.md"
    mkdir -p "$root/.bionic/docs/record/wave-01"
    printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:00:00Z\n' "$cur" > "$root/.bionic/docs/record/wave-01/run.log"
  fi
  printf '%s' "$root"
}

# mk_wt_repo <name> -> "<main-root>TAB<worktree-dir>". The main checkout carries the .bionic and the engagement
# marker, the linked worktree neither, so lib/root.sh has to map it. The worktree's directory name and branch name
# differ on purpose: a reading that parsed the branch would answer the other one.
mk_wt_repo() {
  # One `local` per derived value: `local a="$1" b="$a"` expands every right-hand side before assigning any, so
  # under `set -u` `$a` is the caller's and the line aborts as an unbound variable.
  local name="$1"
  local root="$SANDBOX/repos/$name"
  local wt="$SANDBOX/repos/$name-tree"
  mkdir -p "$root/.bionic/tmp"
  git -c init.defaultBranch=main init -q "$root" >/dev/null 2>&1
  ( cd "$root" && : > .keep && git add .keep >/dev/null 2>&1 &&
    git -c user.name=t -c user.email=t@example.invalid commit -q -m init >/dev/null 2>&1 )
  git -C "$root" worktree add -q -b "$name-branch" "$wt" >/dev/null 2>&1
  : > "$root/.bionic/tmp/engaged-$SID.state"
  mkdir -p "$wt/sub"
  printf '%s\t%s' "$root" "$wt"
}

payload() {  # <cwd> [sid] -> the payload text
  local cwd="$1" sid="${2-$SID}"
  printf '{"session_id":"%s","cwd":"%s","hook_event_name":"PreToolUse"}' "$sid" "$cwd"
}

# ── the probe
#
# One child shell per row, and the values come back as a labelled record, not a positional list, so a value
# inserted in the middle cannot shift the others. `<unset>` is distinguished from empty: "never assigned" and
# "assigned the empty string" are different claims.
#
# The record opens with a bare newline for section 7 alone: BSD `script` puts a real terminal on descriptor 0 and
# the terminal echoes the forwarded payload with no trailing newline, so the first field would continue that line
# and `field`'s `^rc=` would not match. On the other rows it costs one blank line `sed` ignores.
PROBE_BODY='
  printf "\n"
  cd "$1" || exit 99
  . "$2" >/dev/null 2>&1 || exit 98
  bionic_context 2>/dev/null
  _rc=$?
  printf "rc=%s\n"        "$_rc"
  printf "cwd=%s\n"       "${BIONIC_CWD-<unset>}"
  printf "root=%s\n"      "${BIONIC_ROOT-<unset>}"
  printf "sid=%s\n"       "${BIONIC_SID-<unset>}"
  printf "engaged=%s\n"   "${BIONIC_ENGAGED-<unset>}"
  printf "run_word=%s\n"  "${BIONIC_RUN_WORD-<unset>}"
  printf "run_plan=%s\n"  "${BIONIC_RUN_PLAN-<unset>}"
  printf "worktree=%s\n" "${BIONIC_WORKTREE-<unset>}"
  printf "input=%s\n"     "${BIONIC_INPUT-<unset>}"
'

# probe <run-from-dir> <payload> [VAR=VAL ...] -> the record on stdout
probe() {
  local from="$1" pay="$2"; shift 2
  printf '%s' "$pay" | env HOME="$SANDBOX/home" "$@" \
    /bin/bash -c "$PROBE_BODY" _ "$from" "$LIB" 2>/dev/null
}

# field <record> <key> -> that value
field() { printf '%s\n' "$1" | sed -n "s/^$2=//p"; }

require_helpers mk_repo mk_wt_repo payload probe field

section "2 — ONE cwd ladder (AC-1h.1): env, then the payload, then pwd"
# The ladder is driven at every rung, not asserted at its top: a reading can agree on rung 1 and disagree below it.

R_ENV=$(mk_repo ladder-env engaged)
R_PAY=$(mk_repo ladder-payload engaged)
R_PWD=$(mk_repo ladder-pwd engaged)

# rung 1: CLAUDE_PROJECT_DIR set, a directory AND naming a project wins over a good payload cwd.
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="$R_ENV")
expect_eq "CLAUDE_PROJECT_DIR, set and a directory, is the cwd" "$R_ENV" "$(field "$REC" cwd)"

# rung 1, refused: set but not a directory, the ladder falls through; a test of `-n` alone would hand project_root a
# walk from nowhere.
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID" \
      CLAUDE_PROJECT_DIR="$SANDBOX/no-such-dir")
expect_eq "CLAUDE_PROJECT_DIR set to a non-directory falls through to the payload" \
  "$R_PAY" "$(field "$REC" cwd)"

# rung 1, empty: the same as unset
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="")
expect_eq "CLAUDE_PROJECT_DIR empty counts as unset" "$R_PAY" "$(field "$REC" cwd)"

# rung 2 — no env: the payload's .cwd
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID")
expect_eq "with no CLAUDE_PROJECT_DIR the payload's .cwd is the cwd" "$R_PAY" "$(field "$REC" cwd)"

# rung 2, refused — a payload cwd that is not a directory falls through to pwd
REC=$(probe "$R_PWD" "$(payload "$SANDBOX/gone")" CLAUDE_CODE_SESSION_ID="$SID")
expect_eq "a payload .cwd that is not a directory falls through to pwd" "$R_PWD" "$(field "$REC" cwd)"

# rung 3 — no env, no payload cwd at all
REC=$(probe "$R_PWD" '{"session_id":"'"$SID"'"}' CLAUDE_CODE_SESSION_ID="$SID")
expect_eq "with neither, the cwd is pwd" "$R_PWD" "$(field "$REC" cwd)"

# rung 3 — no payload at all
REC=$(probe "$R_PWD" '' CLAUDE_CODE_SESSION_ID="$SID")
expect_eq "with an empty payload the cwd is still pwd" "$R_PWD" "$(field "$REC" cwd)"

# The root follows the ladder: a hook on the right cwd and the wrong root would answer "unarmed" from a worktree of
# an armed session.
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="$R_ENV")
expect_eq "BIONIC_ROOT is resolved from whichever rung won" "$R_ENV" "$(field "$REC" root)"

# ── rung 1 IS FOR PROJECTS, NOT FOR DIRECTORIES
#
# A session launched outside a bionic project that then works inside one keeps CLAUDE_PROJECT_DIR at the launch
# directory while the payload's `.cwd` is the project. A rung 1 that asked only `-d` takes the launch directory,
# `project_root` answers its git toplevel (`git-toplevel-fallback`, never empty), no engagement marker lives there,
# and every Bash wall and turn-end verdict goes silent. So the rung tests for a project: `project_root_candidates`
# must terminate in `chosen`, the one tag that means a real `.bionic` was found. A `git-toplevel-fallback` or
# `cwd-fallback` falls through to the two rungs below it.

R_PLAIN_GIT="$SANDBOX/plain-git"; mkdir -p "$R_PLAIN_GIT"
( cd "$R_PLAIN_GIT" && git init -q . >/dev/null 2>&1 ) || :
R_PLAIN_BARE="$SANDBOX/plain-nogit"; mkdir -p "$R_PLAIN_BARE"

expect_eq "the fixture really is a git repository with no .bionic" "yes"   "$([ -d "$R_PLAIN_GIT/.git" ] && [ ! -e "$R_PLAIN_GIT/.bionic" ] && echo yes || echo no)"

# The two-repos drive: CLAUDE_PROJECT_DIR at a git repo that is not a project, the payload `.cwd` at the engaged
# project.
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID"       CLAUDE_PROJECT_DIR="$R_PLAIN_GIT")
expect_eq "a CLAUDE_PROJECT_DIR that is a git repo but NOT a project falls through to the payload"   "$R_PAY" "$(field "$REC" cwd)"
expect_eq "…and BIONIC_ROOT is the payload's project, not the git toplevel"   "$R_PAY" "$(field "$REC" root)"
expect_eq "…and the session is still identified (return 0)" "0" "$(field "$REC" rc)"
expect_eq "…and still reads as ENGAGED, which is what keeps the walls armed"   "1" "$(field "$REC" engaged)"

# The same with no repository at all (terminal tag cwd-fallback): neither may win.
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID"       CLAUDE_PROJECT_DIR="$R_PLAIN_BARE")
expect_eq "a CLAUDE_PROJECT_DIR that is a plain directory falls through too"   "$R_PAY" "$(field "$REC" cwd)"
expect_eq "…and its root is the payload's project" "$R_PAY" "$(field "$REC" root)"

# Rung 2 keeps its own test: the project test is scoped to rung 1, where an env var shadows a project the payload
# names. Rung 2's only successor is `pwd`, a worse answer, so a payload `.cwd` that is a directory wins on `-d`.
REC=$(probe "$R_PWD" "$(payload "$R_PLAIN_BARE")" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="$R_PLAIN_GIT")
expect_eq "rung 1 refused, the payload's .cwd still wins on -d even when it is no project" "$R_PLAIN_BARE" "$(field "$REC" cwd)"

# …and on to rung 3 when there is no payload cwd: the fall-through is the whole ladder.
REC=$(probe "$R_PWD" '{"session_id":"'"$SID"'"}' CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="$R_PLAIN_GIT")
expect_eq "rung 1 refused and no payload cwd: the cwd is pwd" "$R_PWD" "$(field "$REC" cwd)"

# The positive control, so the row above cannot pass by disabling rung 1: a CLAUDE_PROJECT_DIR that IS a project
# still beats a good payload cwd.
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR="$R_ENV")
expect_eq "a CLAUDE_PROJECT_DIR that IS a project still wins over the payload"   "$R_ENV" "$(field "$REC" cwd)"
expect_eq "…and its root is that project" "$R_ENV" "$(field "$REC" root)"

# A NESTED cwd inside the project is a project too — the rung asks project_root,
# not `-d .bionic`, so the env may name any directory under a root.
mkdir -p "$R_ENV/deep/deeper"
REC=$(probe "$R_PWD" "$(payload "$R_PAY")" CLAUDE_CODE_SESSION_ID="$SID"       CLAUDE_PROJECT_DIR="$R_ENV/deep/deeper")
expect_eq "a CLAUDE_PROJECT_DIR nested inside a project wins, and resolves to the root"   "$R_ENV" "$(field "$REC" root)"
expect_eq "…and the cwd is the directory the env named" "$R_ENV/deep/deeper" "$(field "$REC" cwd)"

section "3 — ONE session-id guard (AC-1h.2): empty and malformed both return 1"
# The guard is the reason the return code exists: no shape check at all, and the literal `unknown`, are both refused.

R_G=$(mk_repo guard engaged)

REC=$(probe "$SANDBOX" "$(payload "$R_G")" CLAUDE_CODE_SESSION_ID="$SID")
expect_eq "a well-formed session id returns 0" "0" "$(field "$REC" rc)"

# empty: no env value and no payload value; the lib turns session_id's failure into a return 1, not an empty key.
REC=$(probe "$SANDBOX" "$(payload "$R_G" "")" CLAUDE_CODE_SESSION_ID="")
expect_eq "an empty session id returns 1" "1" "$(field "$REC" rc)"
expect_eq "…and BIONIC_SID is left empty, never the literal 'unknown'" "" "$(field "$REC" sid)"

# malformed: `bad/../id` is a path traversal in a filename position; every state path is built from this key.
REC=$(probe "$SANDBOX" "$(payload "$R_G" 'bad/../id')" CLAUDE_CODE_SESSION_ID="bad/../id")
expect_eq "a session id carrying a path separator returns 1" "1" "$(field "$REC" rc)"
expect_eq "…and BIONIC_SID is blanked, so no caller can interpolate it" "" "$(field "$REC" sid)"

# the same shape from the ENV channel with a clean payload: the guard is on the resolved value.
REC=$(probe "$SANDBOX" "$(payload "$R_G")" CLAUDE_CODE_SESSION_ID='bad;rm -rf /')
expect_eq "a malformed ENV session id returns 1 even with a clean payload id" "1" "$(field "$REC" rc)"

# every other character class the rule admits, so the guard is not simply refusing
# everything: letters, digits, underscore and hyphen all pass.
REC=$(probe "$SANDBOX" "$(payload "$R_G" 'A-z_0-9')" CLAUDE_CODE_SESSION_ID='A-z_0-9')
expect_eq "letters, digits, underscore and hyphen are admitted" "0" "$(field "$REC" rc)"

# A return 1 says nothing on either stream: hooks turn it into `exit 0`, and a bystander session must not learn that
# bionic is installed.
BAD_OUT=$(printf '%s' "$(payload "$R_G" 'bad/../id')" | env HOME="$SANDBOX/home" \
  CLAUDE_CODE_SESSION_ID="bad/../id" /bin/bash -c \
  'cd "$1" || exit 99; . "$2" >/dev/null 2>&1 || { echo "no-library"; exit 98; }; bionic_context' _ "$SANDBOX" "$LIB" 2>&1)
expect_empty "a refusal is silent on both streams" "$BAD_OUT"

section "4 — the run verdict is a VALUE, one word plus the path it names"

R_CLOSED=$(mk_repo verdict-closed closed)
REC=$(probe "$SANDBOX" "$(payload "$R_CLOSED")" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CONTEXT_WANT_RUN=1)
expect_eq "a closed run still identifies the session (return 0)" "0" "$(field "$REC" rc)"
expect_eq "…and reports the verdict rather than acting on it" "none" "$(field "$REC" run_word)"
expect_eq "…with no plan path on the 'none' verdict" "" "$(field "$REC" run_plan)"
printf 'run/v1|ev=step|n=4|at=2026-10-05T00:00:00Z\n' >> "$R_CLOSED/.bionic/docs/record/wave-01/run.log"
REC=$(probe "$SANDBOX" "$(payload "$R_CLOSED")" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CONTEXT_WANT_RUN=1)
expect_eq "…the pair: the same unbound root, its run taken back to step 4, falls back to that plan" \
  "fallback $R_CLOSED/.bionic/docs/plans/epic-99/wave-01.plan.md" "$(field "$REC" run_word) $(field "$REC" run_plan)"

# a BOUND session: the marker names a plan, and the verdict is bound-open
R_BOUND=$(mk_repo verdict-bound open)
printf 'plan=%s\n' "$R_BOUND/.bionic/docs/plans/epic-99/wave-01.plan.md" \
  > "$R_BOUND/.bionic/tmp/engaged-$SID.state"
REC=$(probe "$SANDBOX" "$(payload "$R_BOUND")" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CONTEXT_WANT_RUN=1)
expect_eq "a bound session over an open plan reads bound-open" "bound-open" "$(field "$REC" run_word)"
expect_eq "…and names the bound plan" \
  "$R_BOUND/.bionic/docs/plans/epic-99/wave-01.plan.md" "$(field "$REC" run_plan)"

# The verdict never decides: `bound-closed` is the verdict on which two hooks exit, two blank the plan and the
# evidence gate treats the plan as usable, so the library returns 0 on it like any identified session.
R_BC=$(mk_repo verdict-bound-closed closed)
printf 'plan=%s\n' "$R_BC/.bionic/docs/plans/epic-99/wave-01.plan.md" \
  > "$R_BC/.bionic/tmp/engaged-$SID.state"
REC=$(probe "$SANDBOX" "$(payload "$R_BC")" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CONTEXT_WANT_RUN=1)
expect_eq "bound-closed is reported, not acted on" "bound-closed" "$(field "$REC" run_word)"
expect_eq "…and the session is still identified (return 0)" "0" "$(field "$REC" rc)"

# ---- THE VERDICT IS OPT-IN ----
#
# The scan behind this value reads every candidate under `plans/` and `incidents/`, and the Bash walls read neither
# variable, so a caller that wants the verdict says so. The sentinel is the whole safety of the opt-in: `none` is a
# real verdict ("this session is in no run"), and a caller meeting the empty string would take the `none` branch.
# `unset` is outside the closed vocabulary, so a `case` over it falls to its own arm and a comparison with any real
# verdict fails: the reader finds out it did not ask.
R_OPTIN=$(mk_repo verdict-optin open)
printf 'plan=%s\n' "$R_OPTIN/.bionic/docs/plans/epic-99/wave-01.plan.md" \
  > "$R_OPTIN/.bionic/tmp/engaged-$SID.state"

REC_OFF=$(probe "$SANDBOX" "$(payload "$R_OPTIN")" CLAUDE_CODE_SESSION_ID="$SID")
expect_eq "without the flag the verdict is the sentinel, NOT a verdict word" \
  "unset" "$(field "$REC_OFF" run_word)"
expect_true "…and it is a WORD, never the empty string a reader could mistake for none" \
  test -n "$(field "$REC_OFF" run_word)"
expect_eq "…with no plan path beside it" "" "$(field "$REC_OFF" run_plan)"
expect_eq "…and the session is identified exactly as before (return 0)" \
  "0" "$(field "$REC_OFF" rc)"
expect_eq "…and every other value is unaffected by not asking" \
  "$R_OPTIN 1" "$(field "$REC_OFF" root) $(field "$REC_OFF" engaged)"

# The differential: same fixture, same payload, one variable; without it these rows would pass against a library that
# stopped computing the verdict.
REC_ON=$(probe "$SANDBOX" "$(payload "$R_OPTIN")" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CONTEXT_WANT_RUN=1)
expect_eq "with the flag the same session reads its real verdict" \
  "bound-open" "$(field "$REC_ON" run_word)"
expect_eq "…and names the plan the sentinel row withheld" \
  "$R_OPTIN/.bionic/docs/plans/epic-99/wave-01.plan.md" "$(field "$REC_ON" run_plan)"

# A flag that is not `1` is not an ask: the test is equality with `1`, so an inherited `=0` cannot turn the scan on.
REC_ZERO=$(probe "$SANDBOX" "$(payload "$R_OPTIN")" CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CONTEXT_WANT_RUN=0)
expect_eq "BIONIC_CONTEXT_WANT_RUN=0 is not an ask" "unset" "$(field "$REC_ZERO" run_word)"

section "JUDGED — a session is judged when it engaged or its binding holds it to a plan"
# bionic_judged reads the engagement value and the bound plan its caller read; the engagement value itself stays
# the marker's alone, so the hooks that read it alone answer as before.
judged() {  # <repo> [BIONIC_BOUND_PLAN] -> engaged=<value> judged=<yes|no>, after the real preamble in a child shell
  payload "$1" | env HOME="$SANDBOX/home" CLAUDE_CODE_SESSION_ID="$SID" ${2+BIONIC_BOUND_PLAN="$2"} /bin/bash -uc '
    cd "$1" || exit 99; . "$2" >/dev/null 2>&1 || exit 98; bionic_context 2>/dev/null
    if bionic_judged; then j=yes; else j=no; fi; printf "engaged=%s judged=%s\n" "$BIONIC_ENGAGED" "$j"' _ "$1" "$LIB" 2>/dev/null
}
R_J0="$(mk_repo judged-bare bare)"; R_J1="$(mk_repo judged-engaged engaged)"
expect_eq "an engaged session is judged" "engaged=1 judged=yes" "$(judged "$R_J1")"
expect_eq "a session neither engaged nor bound is not" "engaged=0 judged=no" "$(judged "$R_J0")"
expect_eq "a bound session with no marker is judged, and still reads not engaged" "engaged=0 judged=yes" "$(judged "$R_J0" "$R_J0/p.plan.md")"
expect_eq "a binding of no plan is no binding" "engaged=0 judged=no" "$(judged "$R_J0" "")"

section "6 — the payload is read ONCE: adopted when already set, stdin otherwise"
# The two fail-closed hooks (protect-main, the evidence gate) read stdin before any library exists, because
# `loader_fail_closed` matches the repair allowlist on the command text; they set BIONIC_INPUT from what they read,
# and stdin is consumed once.

R_A=$(mk_repo adopt engaged)
R_B=$(mk_repo adopt-other engaged)

ADOPT_REC=$(printf '%s' "$(payload "$R_B")" | env HOME="$SANDBOX/home" \
  CLAUDE_CODE_SESSION_ID="$SID" BIONIC_INPUT="$(payload "$R_A")" \
  /bin/bash -c "$PROBE_BODY" _ "$SANDBOX" "$LIB" 2>/dev/null)
expect_eq "a BIONIC_INPUT already set is ADOPTED, not overwritten from stdin" \
  "$(payload "$R_A")" "$(field "$ADOPT_REC" input)"
expect_eq "…so every value is read out of the adopted payload" "$R_A" "$(field "$ADOPT_REC" cwd)"

# An empty BIONIC_INPUT is still set: `${BIONIC_INPUT+x}` is the test, not `-n`; a lib that re-read on emptiness
# would block behind a drained pipe.
EMPTY_REC=$(printf '%s' "$(payload "$R_B")" | env HOME="$SANDBOX/home" \
  CLAUDE_CODE_SESSION_ID="$SID" BIONIC_INPUT="" \
  /bin/bash -c "$PROBE_BODY" _ "$R_A" "$LIB" 2>/dev/null)
expect_eq "BIONIC_INPUT set to the empty string is adopted as empty, never re-read" \
  "" "$(field "$EMPTY_REC" input)"
expect_eq "…and the cwd falls to pwd, since the adopted payload names none" \
  "$R_A" "$(field "$EMPTY_REC" cwd)"

section "7 — stdin is read only when it is NOT a terminal"
# The rule exists so a hand-run caller cannot hang. It is driven through a real pty, since `[ -t 0 ]` cannot be
# faked by redirection: `script` gives the child a terminal on descriptor 0 AND forwards this shell's pipe into it,
# so an unguarded `cat` finds the payload and returns 0 where the guarded lib finds none and returns 1. Without
# the forwarded payload the row proves nothing: an unguarded `cat` on an empty terminal is empty too.
if command -v script >/dev/null 2>&1; then
  TTY_REC=$(printf '%s' "$(payload "$R_A")" | env HOME="$SANDBOX/home" \
    CLAUDE_CODE_SESSION_ID="" \
    script -q /dev/null /bin/bash -c "$PROBE_BODY" _ "$SANDBOX" "$LIB" 2>/dev/null \
    | tr -d '\r')
  expect_eq "with stdin a terminal the payload is NOT read, so the session is unidentified" \
    "1" "$(field "$TTY_REC" rc)"
  expect_eq "…and BIONIC_INPUT is left empty rather than filled from the terminal" \
    "" "$(field "$TTY_REC" input)"
else
  no "a pty is available to drive the terminal rule" "script(1) not found on this machine"
fi

section "8 — bionic_jq: the one payload reader, replacing fifteen private _jq copies"

JQ_BODY='
  . "$1" >/dev/null 2>&1 || exit 98
  BIONIC_INPUT="$2"
  printf "a=%s\n" "$(bionic_jq .session_id)"
  printf "b=%s\n" "$(bionic_jq .tool_input.command)"
  printf "c=%s\n" "$(bionic_jq .nope)"
  printf "d=%s\n" "$(bionic_jq .deep.nested.thing)"
'
JQ_REC=$(/bin/bash -c "$JQ_BODY" _ "$LIB" \
  '{"session_id":"s1","tool_input":{"command":"git push"},"deep":{"nested":{"thing":"yes"}}}' 2>/dev/null)
expect_eq "bionic_jq reads a top-level field out of BIONIC_INPUT" "s1" "$(field "$JQ_REC" a)"
expect_eq "bionic_jq reads a nested field" "git push" "$(field "$JQ_REC" b)"
expect_eq "an absent field is the empty string, never the literal null" "" "$(field "$JQ_REC" c)"
expect_eq "a deep path resolves" "yes" "$(field "$JQ_REC" d)"

# Malformed JSON is empty, not an error: a printed jq parse error would put a line on the user's stream for a
# payload the hook has nothing to say about.
BAD_JQ=$(/bin/bash -c '. "$1" >/dev/null 2>&1 || exit 98; BIONIC_INPUT="not json at all"; printf "a=%s\n" "$(bionic_jq .session_id)"' \
  _ "$LIB" 2>&1)
expect_eq "a payload that is not JSON yields empty, on stdout and stderr alike" "a=" "$BAD_JQ"

# An unset BIONIC_INPUT is not an unbound-variable crash: every hook runs under `set -u`.
UNSET_JQ=$(/bin/bash -c 'set -u; . "$1" >/dev/null 2>&1 || exit 98; unset BIONIC_INPUT; printf "a=%s\n" "$(bionic_jq .session_id)"' \
  _ "$LIB" 2>&1)
expect_eq "bionic_jq with BIONIC_INPUT unset is empty, not an unbound-variable error" "a=" "$UNSET_JQ"

section "9 — the library is sourced, never executed, and greets nobody"
# Callers read values out of variables the lib set and library verbs through `$( )`; a lib that printed at source
# time would corrupt the first field of every answer.
SRC_OUT=$(/bin/bash -c '. "$1"' _ "$LIB" 2>&1)
expect_empty "sourcing context.sh prints nothing on either stream" "$SRC_OUT"

# It brings its own dependencies through the self-dir idiom (lib/run.sh, lib/roots.sh): a caller sourcing context.sh
# alone gets a working bionic_context.
DEPS_OUT=$(/bin/bash -c '. "$1" >/dev/null 2>&1 || { echo "missing:the library itself"; exit 98; }
  for f in bionic_context bionic_jq project_root session_id engaged_session session_run; do
    declare -F "$f" >/dev/null 2>&1 || printf "missing:%s\n" "$f"
  done' _ "$LIB" 2>/dev/null)
expect_empty "sourcing context.sh alone defines every function bionic_context calls" "$DEPS_OUT"

finish
