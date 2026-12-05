#!/bin/bash
# tests/run-mend.test.sh — a run's binding, its gone plan refused with no hold, and the tool's copy of its log
# (lib/log.sh) in the home lib/root.sh git_common_dir names.
#   §HOME     git_common_dir answers the same directory from the main checkout, a linked worktree, a
#             subdirectory and a path not made yet, and nothing outside a repository; a copy made from a
#             worktree lands in the common directory, a log reached through a linked directory is the same
#             copy, and a home that cannot be written takes no line.
#   §KILLED   a writer killed between its two writes leaves a line the next read puts back; one killed
#             after both leaves nothing to mend.
#   §LOCK     a read that meets a held lock reads the copy and mends nothing; a dead holder's lock is taken
#             over; an append waits out a live one and lands; honest appends racing leave the log the copy's.
#   §ORPHAN-CHILD  a read while an orphan is between its writes reads the copy; once it ends the log is the copy's.
#   §CLOSE    a copy dropped, then its plan moved, leaves none, by the old path too; a drop under a held lock
#             exits 75 and keeps the copy.
#   §BOUND    the bound plan removed, renamed, moved or its folder moved while its run's log stands open: the
#             commit is refused, the plan named gone with its approved copy, no ask and no person; closed, admitted.
#   §MARKER   the engaged file removed or made a link lifts no wall (a commit, a push to main), and
#             rewritten to no plan, no plan line or a decoy moves no judging off the bound run.
#   §IN-SHAPE  a plan in shape reworded from the shell: the commit and the advance go through, no ask opened.
#   §SHAPE    a duplicate Tasks id from the shell: the commit, the advance and publish are refused naming the part
#             and the id, no ask opened; repaired, each goes on.
#   §TOOLS    the engaged file rewritten by Write and Edit through the write hook moves no judging off the run.
#   §KEPT     a state at the present's old path, rewritten by hand to read delivered with plan, log and binding
#             untouched, serves neither its place nor its facts: the commit's refusal is the one before, word for word.
#   §SHUT     a Write, an Edit or a command that writes or deletes in the tool's home, deletes a directory
#             holding it, or reaches it through a link, is refused in one line, engaged or not; a read, a
#             command the reader cannot read, a sibling sharing the home's name and a verb's call are not.
#   §HAND-LINE  a release approval written into the log by hand passes no gate: publish refuses for no release
#             approval, the line is kept aside, and the one line that says so is listed with the hands. Written in
#             place over compared lines, the session's start moves it aside.
#   §END      end '<words>' ends a bound open run on words the person typed, and refuses words nobody typed.
#   §HONEST   one row each: close-out's archive, the bind verb, a new session id engaging, the step verb's
#             move down, a record written into the record folder, step 8's wipe of the state folder, and an
#             honest append that met a held lock: the log stays the copy's and the commit is judged by its
#             step. A hand line beside the held append, or its bytes again, is moved aside.
#   §JUDGED   a fact written by hand into a state at the old path moves no door; written by its own verb, it admits.
#   §HELD     a living command's own facts, a planted step in them too, are what its deciders are served; once the
#             command ends its directory is gone, and a copy under a dead pid serves a decider nothing.
# Every world is a real `git init`, with a real linked worktree where one is named.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/log.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh"

SB="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$SB"' EXIT
export GIT_CEILING_DIRECTORIES="$SB"
M="$SB/main"
mkdir -p "$M/.bionic/docs/plans/e" "$M/.bionic/docs/record/w" "$SB/outside"
git -C "$M" init -q && git -C "$M" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m seed
git -C "$M" worktree add -q "$SB/tree" 2>/dev/null
P="$M/.bionic/docs/plans/e/w.plan.md"
L="$M/.bionic/docs/record/w/run.log"
HOME_DIR="$M/.git/bionic-seal"
base() {
  log_copy_drop "$P"; rm -f "$L.hand"
  printf '# plan\n| T1 | row |\n' > "$P"
  printf 'run/v1|ev=step|n=1|at=a\nrun/v1|ev=step|n=2|at=b\nrun/v1|ev=step|n=3|at=c\n' > "$L"
  log_copy_take "$P" "$L"
}
copy() { ls "$HOME_DIR"/w.*.log 2>/dev/null; }
same() { cmp -s "$L" "$(copy)" && echo same || echo differs; }
mends() { /usr/bin/grep -c '|ev=hand|what=log-mend|' "$L"; }
LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
put() { RUN_LOG="${2:-$L}" bash -c '. "$1/log.sh" && log_append hand what=note "why=$2"' _ "$LIB" "$1"; }
held() { mkdir -p "$1/.reap"; printf '%s\n' "$2" > "$1/.reap/pid"; }

section "HOME"
expect_eq "the main checkout's common directory is its .git" "$M/.git" "$(git_common_dir "$M")"
expect_eq "a linked worktree answers the same directory" "$M/.git" "$(git_common_dir "$SB/tree")"
expect_eq "a subdirectory answers it" "$M/.git" "$(git_common_dir "$M/.bionic/docs/plans/e")"
expect_eq "a path not made yet answers its nearest directory's" "$M/.git" "$(git_common_dir "$M/no/such/dir")"
out="$(git_common_dir "$SB/outside")"; rc=$?
expect_status "outside any repository it exits 1" 1 "$rc"
expect_empty "and prints nothing" "$out"
TP="$SB/tree/w.plan.md"; TL="$SB/tree/record/t/run.log"; mkdir -p "${TL%/*}"; printf 'p\n' > "$TP"; printf 'run/v1|ev=step|n=1|at=a\n' > "$TL"
log_copy_take "$TP" "$TL"; rc=$?
expect_status "a run whose plan and log sit in a worktree is copied" 0 "$rc"
expect_eq "its copy is in the common directory" 1 "$(ls "$HOME_DIR"/t.*.log 2>/dev/null | wc -l | tr -d ' ')"
expect_eq "and not in the tree's own git directory" "" "$(find "$M/.git/worktrees" -name '*.log' -path '*bionic-seal*')"
expect_eq "its record names the plan and the log by their canonical paths" "plan=$TP|log=$TL" "$(grep -h '^plan=\|^log=' "$HOME_DIR"/t.*.copy | paste -sd'|' -)"
ln -s "$SB/tree" "$SB/link"
expect_eq "the log reached through a linked directory is the same copy" "$(ls "$HOME_DIR"/t.*.log)" \
  "$(_log_copy_place "$SB/link/record/t/run.log" && printf '%s' "$_LC_COPY")"
log_copy_drop "$TP"
base; chmod a-w "$HOME_DIR"; put "a line the home could not take"; rc=$?; chmod u+w "$HOME_DIR"
expect_eq "an append whose home is read-only exits 1 and writes the line nowhere" "1|0|0" \
  "$rc|$(/usr/bin/grep -c 'could not take' "$L")|$(/usr/bin/grep -c 'could not take' "$(copy)")"
put "a line the home took"
expect_eq "with the home writable again the next append lands in both" "1|same" "$(/usr/bin/grep -c 'the home took' "$L")|$(same)"

wrapped() {  # <why> <after the log's write> [<before it>]
  { ( . "$LIB/log.sh"; eval "_sw_$(declare -f _wt_proofs_put)"
    eval "_wt_proofs_put() { ${3:-:}; _sw__wt_proofs_put \"\$@\"; local r=\$?; $2; return \$r; }"
    RUN_LOG="$L" log_append hand what=note "why=$1" ) >/dev/null 2>&1; } 2>/dev/null
}
export LIB L; export -f wrapped
. "$(dirname "$0")/lib/wait.sh"
section "KILLED"
# fails-when: a line missing from the log is not put back from the copy, or the dead writer's token holds the mend off.
base; wrapped "killed between" ':' 'bionic_id; kill -9 "${BIONIC_ID%%.*}"'
expect_eq "a writer killed between its writes left its line in the copy alone" "0|1" \
  "$(/usr/bin/grep -c '|why=killed between|' "$L")|$(/usr/bin/grep -c '|why=killed between|' "$(copy)")"
reader_events "$P" >/dev/null
expect_eq "the next read puts it back, says one line was missing, and leaves the log the copy's" "1|1|same" \
  "$(/usr/bin/grep -c '|why=killed between|' "$L")|$(/usr/bin/grep -c '|what=log-mend|added=0|missing=1|' "$L")|$(same)"
base; wrapped "killed after" 'bionic_id; kill -9 "${BIONIC_ID%%.*}"'
reader_events "$P" >/dev/null
expect_eq "one killed after both writes leaves its line in the log and nothing to mend" "1|0|same" \
  "$(/usr/bin/grep -c '|why=killed after|' "$L")|$(mends)|$(same)"

section "LOCK"
# fails-when: a read under a held lock rewrites the log, or reads it with its hand line; or the lock is never let go.
base; put "a tool line"; printf 'run/v1|ev=step|n=9|at=d\n' >> "$L"; held "$HOME_DIR" "$$"
LK="$(reader_events "$P")"
expect_contains "a read that meets a live holder's lock reads the copy" "why=a tool line|" "$LK"
expect_absent "and not the hand line" "n=9|" "$LK"
expect_eq "and mends nothing" "differs|0" "$(same)|$(mends)"
sh -c 'exit 0' & dead=$!; wait "$dead"; held "$HOME_DIR" "$dead"
reader_events "$P" >/dev/null
expect_eq "a dead holder's lock is taken over and the log mended" "same|1" "$(same)|$(mends)"
expect_false "and the lock is let go" test -d "$HOME_DIR/.reap"
base; held "$HOME_DIR" "$$"; t0=$SECONDS; put "a line that waited"; rc=$?; waited=$((SECONDS - t0)); rm -rf "$HOME_DIR/.reap"
expect_eq "an append that meets a live holder's lock exits 0 and lands in both" "0|1|same" \
  "$rc|$(/usr/bin/grep -c 'that waited' "$L")|$(same)"
expect_true "after waiting it out a while ($waited s)" test "$waited" -ge 1
base
for i in 1 2 3 4 5 6 7 8; do put "racer $i" & done
wait
reader_events "$P" >/dev/null
expect_eq "eight appends racing each other all land, and a read finds the log the copy's" "11|same|0" \
  "$(wc -l < "$L" | tr -d ' ')|$(same)|$(mends)"

section "ORPHAN-CHILD"
# fails-when: a read mends while a writer is between its two writes, so the orphan's line is put back and then written again.
base; rm -f "$SB/orphan".*
bash -c '( wrapped "an orphan" ": > \"$1.done\"" ": > \"$1.wrote\"; oi=0; while [ ! -e \"$1.go\" ] && [ \$oi -lt 600 ]; do sleep 0.1; oi=\$((oi + 1)); done" ) & exit 0' _ "$SB/orphan" 2>/dev/null
expect_true "the orphan wrote its copy's line, its parent gone" wait_for 10 test -f "$SB/orphan.wrote"
put "a second writer"; OC="$(reader_events "$P")"; OD="$([ -f "$SB/orphan.done" ] && echo done || echo writing)"
expect_contains "a read while the orphan is between its writes reads its line from the copy" "why=an orphan|" "$OC"
expect_eq "and mends nothing while it writes" "0|writing" "$(mends)|$OD"
: > "$SB/orphan.go"
expect_true "the orphan finished" wait_for 20 test -f "$SB/orphan.done"
reader_events "$P" >/dev/null
expect_eq "then both lines are in the log once, and it is the copy's with no line that says so" "1|1|same|0" \
  "$(/usr/bin/grep -c '|why=an orphan|' "$L")|$(/usr/bin/grep -c '|why=a second writer|' "$L")|$(same)|$(mends)"

section "CLOSE"
# fails-when: the drop is keyed on the plan being there, or takes the copy under a live holder's lock.
ARC="$M/.bionic/docs/plans/e/arch"; mkdir -p "$ARC"
base; log_copy_drop "$P"; rc=$?; mv "$P" "$ARC/w.plan.md"
expect_status "a copy dropped, then the plan moved: the drop exits 0" 0 "$rc"
expect_eq "and no copy or record is left" "|1" "$(ls "$HOME_DIR"/w.* 2>/dev/null)|$(log_copy_of "$P"; echo $?)"
mv "$ARC/w.plan.md" "$P"
base; expect_eq "a copy's record names its plan" "0|$L" "$(log_copy_of "$P"; echo "$?|$LOG_COPY_LOG")"
mv "$P" "$ARC/w.plan.md"; log_copy_drop "$P"; rc=$?
expect_status "a copy whose plan is already moved is dropped by its old path" 0 "$rc"
expect_eq "and none is left" "" "$(ls "$HOME_DIR"/w.* 2>/dev/null)"
mv "$ARC/w.plan.md" "$P"
base; held "$HOME_DIR" "$$"
log_copy_drop "$P"; rc=$?
expect_status "a drop that meets a held lock exits 75" 75 "$rc"
expect_nonempty "and the copy is still there" "$(copy)"
sh -c 'exit 0' & dead=$!; wait "$dead"; held "$HOME_DIR" "$dead"
log_copy_drop "$P"; rc=$?
expect_status "the same drop once the holder is dead exits 0" 0 "$rc"
expect_eq "and the copy is gone" "" "$(copy)"

. "$(dirname "$0")/lib/plan-fixture.sh"
GS_HOOK="$BIONIC_HOOKS_DIR/canonical-sdlc-governing-skill.sh"
R="$SB/proj"; mkdir -p "$R"; git -C "$R" init -q
SID=5e4d3c2b-1a09-4876-9b5c-4d3e2f1a0b9c
drive() {
  local in
  in=$(jq -n --arg s "$SID" --arg c "$R" --arg e "$1" --arg t "$2" --argjson i "$3" \
         --argjson r "${4:-null}" --arg a "${5:-}" \
    '{session_id:$s, cwd:$c, hook_event_name:$e, tool_name:$t, tool_input:$i}
     + (if $r == null then {} else {tool_response:$r} end) + (if $a == "" then {} else {agent_id:$a} end)')
  HOOK_RC=0
  HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$SID" bash "$GS_HOOK" <<< "$in" > /dev/null 2> "$SB/hook.err" || HOOK_RC=$?
  HOOK_ERR="$(cat "$SB/hook.err")"
}
. "$(dirname "$0")/lib/bound-marker.sh"
G="$SB/gate"
world() {
  rm -rf "$G"; mkdir -p "$G/.bionic/tmp"; git -C "$G" init -q
  git -C "$G" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m seed; git -C "$G" checkout -q -b wave/01-fixture
  GP="$(plan_fixture --current "${1:-5}" "$G/.bionic/docs/plans/epic-x/wave-x.plan.md" wave "${@:2}")"; GL="$(plan_fixture_log "$GP")"
  : > "$G/.bionic/tmp/engaged-$SID.state"; bound_marker "$G" "$SID" "$GP"; GM="$G/.bionic/tmp/engaged-$SID.state"
}
gate() {
  GRC=0; jq -n --arg s "$SID" --arg c "$G" --arg x "$1" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse",
    tool_name:"Bash", tool_input:{command:$x}}' | HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
    BIONIC_PLUGINS_DIR="$SB/np" bash "$BIONIC_HOOKS_DIR/bash-walls.sh" > /dev/null 2> "$SB/gate.err" || GRC=$?
  GLINE="$(head -1 "$SB/gate.err")"
}
gated() {
  world; eval "$3"; gate "${4:-git commit -m x}"
  expect_status "$1: refused" 2 "$GRC"
  expect_eq "$1: by that line" "$2" "$GLINE"
}
REF="bionic: commit refused —"
OWED="$REF a fact this step owes is missing (record each fact named)"
PUSH="bionic: push refused — main is a protected branch here (push from your own terminal)"
PG="$REF the run's plan is gone (restore it from its approved copy)"

tool() {
  local in
  if [ "$1" = Write ]; then in="$(jq -n --arg p "$2" --arg c "$3" '{file_path:$p, content:$c}')"
  else in="$(jq -n --arg p "$2" --arg o "$3" --arg n "$4" '{file_path:$p, old_string:$o, new_string:$n, replace_all:false}')"; fi
  R="$G" drive PreToolUse "$1" "$in"; TOOL_PRE="$HOOK_RC"; [ "$HOOK_RC" = 0 ] || return 0
  # bash 3.2 keeps the quotes of a quoted replacement in the text, so the new string goes in unquoted.
  if [ "$1" = Write ]; then printf '%s' "$3" > "$2"; else local b n="$4"; b="$(cat "$2")"; printf '%s\n' "${b/"$3"/$n}" > "$2"; fi
  R="$G" drive PostToolUse "$1" "$in" '{"type":"update"}'
}
section "BOUND"
gated "the run as sealed" "$OWED" ':'
gated "the plan removed" "$PG" 'rm "$GP"'
gated "the plan renamed off .plan.md" "$PG" 'mv "$GP" "${GP%.plan.md}.md"'
gated "the plan moved to another folder" "$PG" 'mkdir -p "$G/.bionic/docs/plans/epic-y"; mv "$GP" "$G/.bionic/docs/plans/epic-y/"'
gated "its folder moved whole" "$PG" 'mv "$G/.bionic/docs/plans/epic-x" "$G/.bionic/docs/epic-x"'
expect_contains "the refusal says no approved copy is kept" "Approved copy:  none is kept" "$(cat "$SB/gate.err")"
world; AC="$G/.git/bionic-seal/wave-x.plan.md.$(cksum < "$GP" | cut -d' ' -f1).approved"; mkdir -p "${AC%/*}"; cp "$GP" "$AC"; rm "$GP"; gate "git commit -m x"
expect_eq "with an approved copy kept, the refusal names it" "$PG|Approved copy:  $AC" "$GLINE|$(/usr/bin/grep '^Approved copy:' "$SB/gate.err")"
world; LOG_AT=2026-10-04T00:10:00Z RUN_LOG="$GL" bash -c '. "$1/log.sh" && log_append step n=9' _ "$LIB"; rm "$GP"; gate "git commit -m x"
expect_eq "a gone plan whose log reads delivered is a closed run's: admitted, and said" "0|evidence-gate: bound plan closed — $GP; this session has no open run" "$GRC|$GLINE"

section "MARKER"
gated "the engaged file removed: a commit" "$OWED" 'rm "$GM"'
gated "and a push to main" "$PUSH" 'rm "$GM"' 'git push origin main'
gated "the engaged file replaced by a link: a commit" "$OWED" 'rm "$GM"; ln -s "$SB/outside" "$GM"'
gated "and a push to main" "$PUSH" 'rm "$GM"; ln -s "$SB/outside" "$GM"' 'git push origin main'
gated "the engaged file rewritten to no plan" "$OWED" 'printf "plan=none\n" > "$GM"'
gated "to no plan line" "$OWED" 'printf "engaged_at=x\n" > "$GM"'
DECOY='DP="$(plan_fixture --current 4 "$G/.bionic/docs/plans/epic-y/wave-y.plan.md" wave)"'
world; eval "$DECOY"; bound_marker "$G" "$SID" "$DP"; gate "git commit -m x"
expect_status "control: a session bound to the decoy at step 4 has its commit admitted" 0 "$GRC"
gated "to a decoy plan at step 4" "$OWED" "$DECOY"'; printf "plan=%s\n" "$DP" > "$GM"'

ROW='| T1 | 4 | build | the first build | implementor | — | — | 30 | REQ-1 | a.sh | — | — | pending |'
pk() { PKO="$(cd "$G" && HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" 2>&1)"; PKRC=$?; }
asks() { printf '%s|%s' "$(/usr/bin/grep -c '|ev=step|' "$GL")" "$(/usr/bin/grep -c '|ev=ask|' "$GL")"; }
dup() { awk '{ print } /^\| T1 \|/ { print }' "$GP" > "$GP.t" && cat "$GP.t" > "$GP" && rm "$GP.t"; }
undup() { awk '!(/^\| T1 \|/ && n++)' "$GP" > "$GP.t" && cat "$GP.t" > "$GP" && rm "$GP.t"; }
NOIB="the plan's header names no integration-branch:"

section "IN-SHAPE"
# fails-when: a gate holds or refuses a plan edited from the shell that is in shape, or opens an ask for it.
world 4 "$ROW"; sed -i.bak 's/the first build/reworded from the shell/' "$GP"; rm -f "$GP.bak"
expect_eq "control: the Tasks cell reads reworded on disk" 1 "$(/usr/bin/grep -c '^| T1 | 4 | build | reworded from the shell |' "$GP")"
gate "git commit -m x"
expect_status "the commit goes through" 0 "$GRC"
pk current 4b
expect_eq "the advance to 4b goes through, its step line written and no ask" "0|5|0" "$PKRC|$(asks)"

section "SHAPE"
# fails-when: a gate admits a plan whose Tasks table is out of shape on disk, or opens an ask for it.
world 4 "$ROW"; dup
expect_eq "control: the plan holds T1 twice" 2 "$(/usr/bin/grep -c '^| T1 |' "$GP")"
gate "git commit -m x"
expect_eq "the commit is refused, naming the part" "2|$REF the plan is out of shape: tasks-invalid (repair each part named)" "$GRC|$GLINE"
expect_contains "and the id" "tasks-invalid: T1: duplicate id" "$(cat "$SB/gate.err")"
pk current 4b
expect_eq "the advance to 4b is refused" 1 "$PKRC"
expect_contains "naming the part and the id" "tasks-invalid: T1: duplicate id" "$PKO"
pk publish
expect_eq "publish is refused" 2 "$PKRC"
expect_contains "naming the part and the id" "tasks-invalid: T1: duplicate id" "$PKO"
expect_eq "no step written and no ask opened" "4|0" "$(asks)"
undup; gate "git commit -m x"
expect_status "repaired, the commit goes through" 0 "$GRC"
pk current 4b
expect_eq "and the advance" "0|5|0" "$PKRC|$(asks)"
pk publish
expect_contains "and publish reads on to the header" "$NOIB" "$PKO"
expect_absent "past the shape" "tasks-invalid" "$PKO"

section "TOOLS"
gated "a Write of the engaged file to no plan" "$OWED" 'tool Write "$GM" "plan=none"'
gated "an Edit of it to a decoy" "$OWED" "$DECOY"'; tool Edit "$GM" "$GP" "$DP"'

section "KEPT"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/proof.sh"
# The kept files live under TMPDIR, pointed at a folder inside this suite's own mktemp: only that folder is ever removed.
KT="$SB/kept"; export TMPDIR="$KT"
# Each ask is a process of its own, as a hook's is; the state is laid at the old path under .bionic/tmp.
pst() { bash -c '. "$1/present.sh" && present_at "$2" && printf %s "$PRESENT_FILE"' _ "$LIB" "$1"; }
kept() {
  local f r="${GL%/run.log}" o
  o="${r%/record/*}"; o="${o%/*}/tmp/present/${r##*/}.state"
  f="$(pst "$GP")" && [ -f "$f" ] && mkdir -p "${o%/*}" && sed '3,$ s/|n=5|/|n=9|/' "$f" > "$o" || return 1
  [ "$(/usr/bin/grep -c '|n=9|' "$o")" -lt 1 ] || printf 'planted|'
  if [ "$1" = place ]; then bash -c '. "$1/proof.sh" && proof_step_held "$2"' _ "$LIB" "$GP"
  else bash -c '. "$1/proof.sh" && _proof_ask "$2" reader_q_step "$2"' _ "$LIB" "$GP"; fi
}
for k in place facts; do
  rm -rf "${KT:?}"; mkdir -p "$KT"; world; gate "git commit -m x"; gate "git commit -m x"; E0="$(cat "$SB/gate.err")"
  expect_eq "the run as sealed, its present kept for the $k: refused" "$OWED" "$GLINE"
  expect_eq "a state at the old path rewritten by hand to delivered serves the $k the log's step" "planted|open" "$(kept "$k" | paste -sd' ' - | sed -n 's/^\([a-z]*|\).*state=\([a-z]*\).*/\1\2/p')"
  gate "git commit -m x"
  expect_eq "with the state at the old path read delivered by the $k, the refusal is the one before, word for word" "$E0" "$(cat "$SB/gate.err")"
done
rm -rf "${KT:?}"; mkdir -p "$KT"

section "SHUT"
HL="bionic: write refused — this changes the seal's home (only the tool writes there)"
SHUT_ROWS="R|rm -rf .git/bionic-seal
R|rm .git/bionic-seal/w.plan.md.1-1.seal
R|printf x > .git/bionic-seal/new.seal
R|printf x >> .git/bionic-seal/w.1.present
R|mv .git/bionic-seal ../away
R|cd .git && rm -rf bionic-seal
R|find .git/bionic-seal -delete
R|rm -rf .git
R|cp notes .git/bionic-seal/
R|rm -rf gl/bionic-seal
A|cat .git/bionic-seal/*
A|rm -rf .git/bionic-*
A|printf x > .git/bionic-seal-notes
A|rm -rf .git/hooks
A|bash hooks/session-poker.sh order 'the .git/bionic-seal change is mine'
R|Write|.git/bionic-seal/new.seal
R|Edit|.git/bionic-seal/*.seal
R|Write|gl/bionic-seal/new.seal
A|Write|.git/bionic-seal-notes"
shut() {
  local want call arg line rc
  world; ln -s .git "$G/gl"; [ "$1" = engaged ] || { rm "$GM"; seal_binding_drop "$G" "$SID"; gate "git commit -m x"
    expect_status "the unengaged world: its commit is not judged" 0 "$GRC"; }
  while IFS="|" read -r want call arg <&3; do
    case "$call" in
      Write|Edit) set -- "$1" "$G"/$arg; arg="$2"
        if [ "$call" = Write ]; then tool Write "$arg" x; else tool Edit "$arg" state= state=; fi
        rc="$TOOL_PRE"; line="$(head -1 "$SB/hook.err")" ;;
      *) gate "$call"; rc="$GRC"; line="$GLINE" ;;
    esac
    if [ "$want" = A ]; then expect_status "$1, admitted: $call $arg" 0 "$rc"; continue; fi
    expect_status "$1, refused: $call $arg" 2 "$rc"; expect_eq "$1, by the home's line: $call $arg" "$HL" "$line"
  done 3<<< "$SHUT_ROWS"
}
shut engaged
shut unengaged
CFG="$SB/cfg/projects/$(printf '%s' "$G" | sed 's/[^a-zA-Z0-9]/-/g')"; FX="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move"
typed() {
  local s="$1" t; shift; mkdir -p "$CFG"; printf 'cwd=%s\n' "$G" > "$G/.bionic/tmp/loaded-$s.state"
  cat "$FX/frame.jsonl" > "$CFG/$s.jsonl"; for t in "$@"; do jq -c --arg t "$t" '.message.content = $t' "$FX/typed.jsonl" >> "$CFG/$s.jsonl"; done
}
poke() { PRC=0; (cd "$G" && HOME="$SB/home" CLAUDE_CONFIG_DIR="$SB/cfg" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
  bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@") > "$SB/poke.out" 2>&1 || PRC=$?; }
section "HAND-LINE"
# fails-when: the mend is not called where the readers start, so publish reads an approval written by hand.
hl_world() { world 8; perl -0pi -e 's/^(working-branch: .*)$/$1\nintegration-branch: main/m' "$GP"; }
hl_approve() { printf 'run/v1|ev=approval|key=release|by=%s|head=%s|said=approved|at=2026-10-05T00:00:00Z\n' "$1" "$(git -C "$G" rev-parse HEAD)"; }
hl_world; HL_WHY="no approved: release line names a head"
bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_event "$2" release by=f "head=$3" said=approved' _ "$LIB" "$GP" "$(git -C "$G" rev-parse HEAD)"
poke publish
expect_contains "control: a release approval its writer wrote passes publish's consent, which then stops further on" "REFUSED" "$(cat "$SB/poke.out")"
expect_absent "…and not for want of an approval" "$HL_WHY" "$(cat "$SB/poke.out")"
hl_world; hl_approve intruder >> "$GL"
poke publish
expect_eq "an approval written by hand: publish refuses for no release approval" "1|1" "$PRC|$(/usr/bin/grep -c "$HL_WHY" "$SB/poke.out")"
expect_contains "the hand line is kept beside the log" "by=intruder|" "$(cat "$GL.hand" 2>/dev/null)"
expect_eq "and the log holds it no more, with one line that says one was added" "0|1" \
  "$(/usr/bin/grep -c 'by=intruder' "$GL")|$(/usr/bin/grep -c '|ev=hand|what=log-mend|added=1|missing=0|' "$GL")"
expect_contains "which the hands list names" "what=log-mend" "$(bash -c '. "$1/reader.sh" && reader_q_hands "$2"' _ "$LIB" "$GP")"
# fails-when: the session's start does not compare the log whole, so an approval written in place over compared lines stands.
hl_world; reader_events "$GP" >/dev/null; HL_A="$(hl_approve intruder)"; HL_K=$(( $(head -n 4 "$GL" | wc -c) - ${#HL_A} - 6 ))
printf "%s|pad=%s|at=%s\n" "${HL_A%|at=*}" "$(printf "%${HL_K}s" | tr " " x)" "${HL_A##*|at=}" > "$SB/forged"; tail -n +5 "$GL" >> "$SB/forged"
HL_N="$(wc -c < "$GL")"; cat "$SB/forged" > "$GL"; reader_events "$GP" >/dev/null
expect_eq "an approval written in place over four compared lines, the same size, is left by the next read" "$HL_N|1|0" \
  "$(wc -c < "$GL")|$(/usr/bin/grep -c 'by=intruder' "$GL")|$(/usr/bin/grep -c '|what=log-mend|' "$GL")"
printf '{"cwd":"%s"}' "$G" | (cd "$G" && HOME="$SB/home" CLAUDE_PROJECT_DIR="$G" bash "$BIONIC_HOOKS_DIR/session-start.sh") >/dev/null 2>&1
expect_eq "…the session's start moves it aside, one line saying one added and four missing" "0|1|1" \
  "$(/usr/bin/grep -c 'by=intruder' "$GL")|$(/usr/bin/grep -c 'by=intruder' "$GL.hand")|$(/usr/bin/grep -c '|what=log-mend|added=1|missing=4|' "$GL")"
poke publish
expect_eq "…and publish refuses for no release approval" "1|1" "$PRC|$(/usr/bin/grep -c "$HL_WHY" "$SB/poke.out")"


section "END"
# fails-when: `end` skips the typed-words check, so words nobody typed end the run; or it writes no hand line, so the hands list never shows the end.
en_state() { bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$GP" step | sed -n 's/^state=//p'; }
en_n() { /usr/bin/grep -c "$1" "$GL"; }
world 5; typed "$SID" 'stop this run here'
expect_eq "END-0 precondition: the bound run reads open" open "$(en_state)"
poke end 'words nobody typed here'
expect_eq "END-1 words nobody typed: exit 1, the run stays open, nothing is written" "1|open|0|0" "$PRC|$(en_state)|$(en_n '|ev=abandon|')|$(en_n '|what=end|')"
poke end 'stop this run here'
expect_eq "END-2 words the person typed: exit 0, the run reads abandoned" "0|abandoned" "$PRC|$(en_state)"
expect_eq "END-3 one abandon line and one hand line, each carrying the words" "1|1" \
  "$(en_n '|ev=abandon|.*said=stop this run here')|$(en_n '|ev=hand|what=end|.*why=stop this run here')"
poke end 'stop this run here'
expect_eq "END-4 a run already ended: exit 1, nothing more written" "1|1|1" "$PRC|$(en_n '|ev=abandon|')|$(en_n '|what=end|')"
world 5; typed "$SID" 'stop this run here'; poke end '  '
expect_eq "END-5 blank words are the usage error (exit 2) and the run stays open" "2|open" "$PRC|$(en_state)"

section "HONEST"
same_g() { cmp -s "$GL" "$(ls "$G/.git/bionic-seal/"*.log 2>/dev/null | head -1)" && echo same || echo differs; }
CO="$(bash -c '. "$(dirname "$0")/lib/resolve-roots.sh"; require_helpers() { :; }; . "$(dirname "$0")/lib/regression-fixture.sh"
  . "$(dirname "$0")/lib/roster-row.sh"; . "$(dirname "$0")/close-out.prelude.sh"
  PS="$(co_fixture honest)"; advance_to "$PS" 8; rm -f "$PS/$EPIC_REL"; run_close "$PS" run
  printf "%s|%s|%s" "$CO_RC" "$(. "$REPO_ROOT/payload/scripts/lib/log.sh"; log_copy_of "$PS/$PLAN_REL" && echo stands || echo none)" "$(gate_rc "$PS")"' \
  "$BIONIC_SCRIPTS_DIR/tests/honest" 2>/dev/null)"
expect_eq "close-out's archive: the close exits 0, no copy names the archived plan, and a commit is admitted" "0|none|0" "$CO"
hold() { held "$G/.git/bionic-seal" "$$"; }
free() { rm -rf "$G/.git/bionic-seal/.reap"; }
# An append that meets the lock empties its token `<copy>.w.<pid>` under its own live pid on each turn of its wait; the lock is
# let go once one is seen, and `met.seen` says it was: a wait that ran out would let the append through all the same.
met() { local t; for t in "$G/.git/bionic-seal"/*.w.*; do [ -e "$t" ] && [ ! -s "$t" ] && kill -0 "${t##*.w.}" 2>/dev/null && return 0; done; return 1; }
free_when_met() { rm -f "$SB/met.seen"; ( wait_for 30 met && : > "$SB/met.seen"; free ) & }
engage_as() { jq -nc --arg s "$1" --arg c "$G" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Skill",
  tool_input:{skill:"bionic:canonical-sdlc"}}' | (cd "$G" && HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$1" CLAUDE_PROJECT_DIR= \
  bash "$BIONIC_HOOKS_DIR/engage.sh" >/dev/null 2>&1); SID="$1"; }
t1md() { printf 'cat > %q <<X\n# T1: the build\nX\n' "${GL%/*}/T1.md"; }
SID0="$SID"; ADMIT=""
while IFS="|" read -r label rc first act <&3; do
  SID="$SID0"; world; eval "$act"; gate "git commit -m x"; reader_events "$GP" >/dev/null
  expect_eq "$label: the log is the copy's, with no line that says it was mended" "same|0" "$(same_g)|$(/usr/bin/grep -c '|what=log-mend|' "$GL")"
  expect_eq "$label: and the commit is judged by the step" "$rc|${!first}" "$GRC|$GLINE"
done 3<<'ROWS'
the bind verb|2|OWED|poke bind "$GP"
a new session id engaging, as after a clear|2|OWED|engage_as 9a8b7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d
the step verb's move down to 4|0|ADMIT|poke current 4
step 8's wipe of the state folder|2|OWED|rm -rf "$G/.bionic/tmp/"*
an honest append that met a held lock|2|OWED|hold; free_when_met; put "an honest line" "$GL"; wait; HL="$(/usr/bin/grep -c "why=an honest line|" "$GL")"
a writer's record written into the record folder|2|OWED|gate "$(t1md)"; HD="$GRC"; eval "$(t1md)"
ROWS
SID="$SID0"
expect_true "the held append was let through because it met the lock, not because a wait ran out" test -e "$SB/met.seen"
expect_eq "the held append's line is in the log, and the record's heredoc was admitted and written" "1|0|# T1: the build" \
  "${HL:-}|${HD:-}|$(head -1 "${GL%/*}/T1.md" 2>/dev/null)"
world; hold; free_when_met; put "an honest line" "$GL"; wait; printf "run/v1|ev=step|n=9|at=z\n" >> "$GL"; reader_events "$GP" >/dev/null
expect_true "…the lock was let go because the append met it" test -e "$SB/met.seen"
expect_eq "a hand line beside an honest append that met the lock is moved aside" "0|1|1|same" \
  "$(/usr/bin/grep -c '|n=9|' "$GL")|$(/usr/bin/grep -c '|n=9|' "$GL.hand")|$(/usr/bin/grep -c 'why=an honest line|' "$GL")|$(same_g)"
world; put "an honest line" "$GL"; put "the next" "$GL"; tail -2 "$GL" | head -1 >> "$GL"; reader_events "$GP" >/dev/null
expect_eq "the honest line's bytes appended again by hand are moved aside, the first kept" "1|1|same" \
  "$(/usr/bin/grep -c 'why=an honest line|' "$GL")|$(/usr/bin/grep -c '|what=log-mend|added=1|' "$GL")|$(same_g)"

section "JUDGED"
# fails-when: a line by hand in a state at the old path admits a commit, reaches publish, current 8 or the close, or refuses approve; or its verb's fact does not admit.
. "$(dirname "$0")/lib/roster-row.sh"; R='. "$1/run.sh" && . "$1/proof.sh" &&'; export LIB="$BIONIC_SCRIPTS_DIR/payload/scripts/lib" SB R
keep() { local o r='. "$1/proof.sh" && _proof_facts "$2"'; o="$(bash -c '. "$1/present.sh" && present_at "$2" && l="$(reader_log "$2")" && r="${l%/run.log}" && o="${r%/record/*}" && o="${o%/*}/tmp/present/${r##*/}.state" && mkdir -p "${o%/*}" && cp "$PRESENT_FILE" "$o" && printf %s "$o"' _ "$LIB" "$2")" \
  && printf '%s\n' "$1" >> "$o"; printf '%s|%s' "$(grep -cF "${1%%$'\n'*}" "$o")" "$(bash -c "$r" _ "$LIB" "$2" | grep -cF "${1%%$'\n'*}")"; }; export -f keep
up() { local g="git -C $G"; $g config user.name f; $g config user.email f@example.com; S0="$($g rev-parse HEAD)"; mkdir -p "$G/tests"; printf '.bionic/\n' > "$G/.gitignore"; printf 'true\n' > "$G/tests/a.test.sh"
  printf '#!/bin/bash\nprintf "Gating suites: a.test.sh\\n  a.test.sh  \\342\\234\\223 PASS\\nGating: 1 passed, 0 failed\\n"\n' > "$G/tests/run.sh"; chmod +x "$G/tests/run.sh"; $g add -A; $g commit -qm work; H="$($g rev-parse HEAD)"; $g checkout -q -B wave/01-fixture; sed -i.bak "s/^base-sha: .*/base-sha: $S0/" "$GP" && rm "$GP.bak"; seal_fixture "$GP" "$GL"; }
rd() { local q="$1" t=bionic:critic c=""; [ "$q" != evidence ] || t=bionic:auditor; [ "$q" != structure ] || c="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print "check: " s " PASS the build row is one line of a library and a one-row suite" }' "$BIONIC_SCRIPTS_DIR/payload/context/checks-structure.md")"$'\n'
  printf 'reviewed: %s..%s\nquestion: %s\nresult: pass\nscope: whole\n%s\nfindings: 0\n\nThe reader read the build row and found nothing.\n' "$S0" "$H" "$q" "$c" > "${GL%/*}/w-$q.md"; printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="w-$q" agent_id="a-w-$q" subagent_type="$t" launched_at=2026-10-01T00:00:00Z deliverable="${GL%/*}/w-$q.md")" "$q" >> "$G/.bionic/tmp/roster-$SID.state"; poke proof-add review "record/wave-x/w-$q.md" --question "$q" --reader "w-$q"; }
judged() {
  local k; rm -rf "${KT:?}"; mkdir -p "$KT"; world "$2" "${@:6}"; up; eval "$3"; gate "git commit -m x"; gate "git commit -m x"; E0="$GRC|$(cat "$SB/gate.err")"; k="$(eval "$4")"
  expect_eq "$1: the run as sealed is refused, and lines laid by hand in a state at the old path are served by no read" "2|1|0" "${E0%%|*}|$(keep "$k" "$GP")"; gate "git commit -m x"; expect_eq "$1: with the lines kept, refused word for word as before" "$E0" "$GRC|$(cat "$SB/gate.err")"; eval "$5"; gate "git commit -m x"; expect_status "$1: the fact its verb wrote over them: admitted" 0 "$GRC"; }
judged "Step 2's approval at 3, the person's approve over the kept line recorded" 3 : 'printf "run/v1|ev=approval|by=f|key=step2|said=approved|at=z\n"' 'typed "$SID" yes; poke approve step2 yes'
poke approve step2 yes; expect_eq "an approval the log holds is refused as recorded once, the log holding one" "1|1|1" "$PRC|$(/usr/bin/grep -c 'already holds the approval step2' "$SB/poke.out")|$(/usr/bin/grep -c '|ev=approval|key=step2|' "$GL")"
pah() { bash -c "$R${1:-}"' proof_approved_head "$2" release' _ "$LIB" "$GP"; }; expect_eq "publish's consent reads no release approval laid at the old path, nor after a plain read primed its process's memory; the one its writer writes, it reads" "1|0|||$H" "$(keep "run/v1|ev=approval|key=release|by=intruder|head=$H|said=x|at=z" "$GP")|$(pah)|$(pah ' _proof_facts "$2" >/dev/null;')|$(bash -c "$R"' proof_approval_event "$2" release by=f "head=$3" said=approved' _ "$LIB" "$GP" "$H" >/dev/null; pah)"
judged "a passing review of each question at 6" 6 'printf "fixture evidence\n" > "${GL%/*}/generic-evidence.md"; printf "run/v1|ev=proof|ac=AC-1.1|evidence=record/wave-x/generic-evidence.md|at=z\n" >> "$GL"; seal_fixture "$GP" "$GL"' 'for q in evidence adversarial structure; do printf "run/v1|ev=proof|kind=review|head=%s|question=%s|result=pass|scope=piece|reader=w-%s|evidence=record/wave-x/w-%s.md|at=z\n" "$H" $q $q $q; done' 'for q in evidence adversarial structure; do rd $q; done'
export BIONIC_GATE_DIR="$SB/gatedir" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_SWAP_PCT=0; judged "the regression proof at 5" 5 : 'printf "run/v1|ev=proof|kind=regression|head=%s|evidence=record/wave-x/regression-run-%s.log|at=z\n" "$H" "$H"' 'poke regression-run --for T1; poke proof-add regression "${GL%/*}/regression-run-$H.log"' '| T1 | 5 | test | the whole run | test-runner | — | — | 10 | AC-1 | — | — | — | pending |'
rm -rf "${KT:?}"; mkdir -p "$KT"; CK="$(bash -c '. "$(dirname "$0")/lib/resolve-roots.sh"; require_helpers() { :; }; for l in lib/regression-fixture.sh lib/roster-row.sh close-out.prelude.sh lib/bound-marker.sh; do . "$(dirname "$0")/$l"; done
  PS="$(co_fixture kept)"; P="$PS/$PLAN_REL"; RL="$(/usr/bin/grep "|ev=proof|kind=regression|" "$PS/$LOG_REL")"; /usr/bin/grep -v "|ev=proof|kind=regression|" "$PS/$LOG_REL" > "$PS/l"; mv "$PS/l" "$PS/$LOG_REL"; seal_fixture "$P" "$PS/$LOG_REL"; bound_marker "$PS" kept-1 "$P"; ck() { (cd "$PS" && HOME="$SB_HOME" CLAUDE_PROJECT_DIR= BIONIC_CLAUDE_HOME="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID=kept-1 bash "$BIONIC_HOOKS_DIR/session-poker.sh" current 8 --check 2>&1; echo "rc=$?"); run_close "$PS" check; printf "%s\n" "$CO_OUT" | grep "^facts: "; }
  ck >/dev/null; E0="$(ck)"; k="$(keep "$RL" "$P")"; E1="$(ck)"; f="${RL#run/v1|ev=proof|}"; IFS="|" read -ra kv <<< "${f%|at=*}"; LOG_AT=2026-10-04T12:00:00Z bash -c "$R proof_event \"\${@:2}\"" _ "$LIB" "$P" "${kv[@]}"
  printf "%s|%s|%s|%s" "$k" "$(printf "%s\n" "$E0" | grep -c "would refuse\|^rc=0\|^facts: WOULD REFUSE")" "$([ "$E0" = "$E1" ] && echo same)" "$(ck | grep -c "would advance\|^rc=0\|^facts: every fact")"' "$BIONIC_SCRIPTS_DIR/tests/judged")"
expect_eq "with the regression proof laid by hand at the old path, current 8 --check and the close's facts refuse word for word; written by its writer, both admit" "1|0|3|same|3" "$CK"

section "HELD"
# fails-when: a command's own present is served once the command that made it has ended, so a decider of a later
# command reads a state an earlier one left; or the present in the held directory of a living command is not what its
# deciders are served, so the hold holds nothing. Its state and facts are planted with a step no event holds (n=9).
world
hd_step() { sed -n 's/.*|ev=step|n=\([0-9]*\)|.*/\1/p' "$1"/present-*.facts 2>/dev/null | sort -n | tail -1; }
hd_ask() {
  BIONIC_HELD="$1" bash -c '. "$1/proof.sh" && _PROOF_FRESH=1 _proof_ask "$2" reader_q_step "$2" | sed -n "s/^n=//p"' _ "$LIB" "$GP" 2>/dev/null
}
HD="$( proof_hold_begin && _PROOF_FRESH=1 _proof_facts "$GP" >/dev/null || exit 1
  for f in "$BIONIC_HELD"/present-*; do sed 's/|ev=step|n=5|/|ev=step|n=9|/' "$f" > "$f.t" && mv "$f.t" "$f"; done
  cp -Rp "$BIONIC_HELD" "$SB/held-copy"; printf '%s|%s|%s' "$(hd_step "$BIONIC_HELD")" "$(hd_ask "$BIONIC_HELD")" "$BIONIC_HELD"; proof_hold_end )"
sh -c 'exit 0' & HD_PID=$!; wait "$HD_PID"; HD_DEAD="$KT/bionic-held-$HD_PID.copy"; rm -rf "$HD_DEAD"; mv "$SB/held-copy" "$HD_DEAD"
expect_eq "a process of a living command is served its command's own present, the planted step with it" "9|9" "${HD%|*}"
expect_eq "once the command ends its held directory is gone, and a decider naming it reads the log" "absent|5" \
  "$([ -e "${HD##*|}" ] && echo there || echo absent)|$(hd_ask "${HD##*|}")"
expect_eq "a held directory whose command is dead, the planted present in it, serves a decider nothing: it reads the log" "9|5" \
  "$(hd_step "$HD_DEAD")|$(hd_ask "$HD_DEAD")"
rm -rf "$HD_DEAD"

finish
