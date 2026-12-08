#!/bin/bash
# tests/run-predicate.test.sh — payload/scripts/lib/run.sh: docs_root, active_plan, active_run and the session-bound readers run_open / open_runs / session_plan / session_run.
# `active_run <root>` is exit 0 and the plan path iff the newest plan (by mtime) under the docs root's plans/incidents trees is a page at 15 whose run's log holds an open step (0-8, or 9 not delivered) and no abandon; else exit 1 and nothing printed.
# `active_run` is root-keyed, so two engaged sessions in one repository share its answer. R5-R8 own the readers that key the question to a session: one file's verdict (R5), the set of open runs (R6), the marker's `plan=` (R7), the verdict a hook acts on (R8).
# FIXTURES: a run at 15 is a page and its log (`mk_run`). Hermetic: every plan is a fixture under a mktemp sandbox; nothing reads a real .bionic tree.
# Usage: bash tests/run-predicate.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/run.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/run-predicate-test.XXXXXX")" && pwd -P)"
cleanup() { chmod -R u+rwx "$SANDBOX" 2>/dev/null; rm -rf "$SANDBOX"; }
trap cleanup EXIT

# rp_contains is a function because a one-line `case` inside a command substitution parses under bash 3.2 and then truncates the substitution at the first `)` at run time.
rp_contains() {
  case "$1" in
    *"$2"*) printf 'yes' ;;
    *)      printf 'no'  ;;
  esac
}

AR_OUT=""; AR_ST=0
call_active_run() {
  AR_OUT=$(bash -c '. "$1" || exit 1; active_run "$2"' _ "$LIB" "$1" 2>"$SANDBOX/.err")
  AR_ST=$?
}
AP_OUT=""; AP_ST=0
call_active_plan() {
  AP_OUT=$(bash -c '. "$1" || exit 1; active_plan "$2"' _ "$LIB" "$1" 2>"$SANDBOX/.err")
  AP_ST=$?
}

# A plan three deep has no address run_log can name, so its log stays at the record's old place: the bound alone leaves it out.
# mk_run <root> <reldir under the docs root> <name> [<event>...] -> a page at 15 and its run's log, one `run/v1` line per <event> (`step|n=4`), each with its own instant; prints the page's path.
mk_run() {
  local d="$1/.bionic/docs/$2" n="$3" l e t=0
  mkdir -p "$d" && printf -- '---\ncanonical_sdlc_version: 15\n---\n\n# fixture plan\n' > "$d/$n" && { l="$(run_log "$d/$n")" || l="$1/.bionic/docs/record/${n%.plan.md}/run.log"; } && mkdir -p "${l%/*}" || return 1
  shift 3
  for e in "$@"; do t=$((t + 1)); printf 'run/v1|ev=%s|at=2026-11-01T00:00:%02dZ\n' "$e" "$t"; done > "$l"
  printf '%s\n' "$d/$n"
}

echo
section "R5 — run_open <plan>: the verdict table, on ONE file, with no root walk"
# run_open takes one file with no root walk, and prints nothing: every row asserts that beside its status, so an implementation that leaked the path could not pass. `active_run` is `active_plan` + `run_open` + print, and R2 still drives it over the same states.

RO_OUT=""; RO_ST=0
call_run_open() {
  RO_OUT=$(bash -c '. "$1" || exit 1; run_open "$2"' _ "$LIB" "$1" 2>"$SANDBOX/.err")
  RO_ST=$?
}

R5="$SANDBOX/r5"; mkdir -p "$R5/.bionic"

P=$(mk_run "$R5" plans open-4.plan.md "step|n=4")
call_run_open "$P"
expect_eq "run_open: step 4 -> exit 0 (open)" 0 "$RO_ST"
expect_empty "run_open: step 4 -> prints nothing" "$RO_OUT"

P=$(mk_run "$R5" plans open-0.plan.md "step|n=0")
call_run_open "$P"
expect_eq "run_open: step 0 -> exit 0 (open)" 0 "$RO_ST"

# A step event carries a sub-step's letter as the advance writes it (lib/proof.sh `proof_step_event`).
P=$(mk_run "$R5" plans open-8b.plan.md "step|n=8b")
call_run_open "$P"
expect_eq "run_open: step 8b -> exit 0 (the sub-step letter is stripped)" 0 "$RO_ST"

P=$(mk_run "$R5" plans open-8a.plan.md "step|n=8a")
call_run_open "$P"
expect_eq "run_open: step 8a -> exit 0 (the sub-step letter is stripped)" 0 "$RO_ST"

P=$(plan_fixture "$R5/.bionic/docs/plans/task-4.plan.md" task)
call_run_open "$P"
expect_eq "run_open: task scale, current: 4 -> exit 0 (open, as at wave scale)" 0 "$RO_ST"

P=$(mk_run "$R5" plans open-9.plan.md "step|n=9|delivered=no")
call_run_open "$P"
expect_eq "run_open: step 9 written not delivered -> exit 0 (open)" 0 "$RO_ST"

P=$(mk_run "$R5" plans closed-9.plan.md "step|n=9")
call_run_open "$P"
expect_eq "run_open: step 9 delivered -> exit 1 (closed)" 1 "$RO_ST"
expect_empty "run_open: closed -> prints nothing" "$RO_OUT"

P=$(mk_run "$R5" plans logged.plan.md "step|n=8"); RL="$(run_log "$P")"
wt_cur() { bash -c '. "$1/worktree.sh" && _wt_plan_current "$2"' _ "${LIB%/*}" "$P"; }
expect_eq "the landing's guard reads the log's step 8" "8" "$(wt_cur)"
printf 'run/v1|ev=step|n=9|at=2026-11-01T00:00:02Z\n' >> "$RL"; call_run_open "$P"
expect_eq "run_open: the log delivered at 9 -> exit 1 (closed)" 1 "$RO_ST"
printf 'run/v1|ev=step|n=4|at=2026-11-01T00:00:03Z\n' >> "$RL"; call_run_open "$P"
expect_eq "run_open: …the log taken back to 4 -> exit 0 (open), and the guard reads 4" "0 4" "$RO_ST $(wt_cur)"
CL="$SANDBOX/lib-copy"; cp -R "${LIB%/*}" "$CL"; P=$(mk_run "$R5" plans held.plan.md "step|n=4"); RL="$(run_log "$P")"
place() { bash -c '. "$1/run.sh" && _run_place "$2" | sed -n "s/^n=//p"' _ "$CL" "$P"; }
a="$(place)"; printf 'run/v1|ev=step|n=6|at=2026-11-01T00:00:04Z\n' >> "$RL"; b="$(place)"; printf '\nreader_v_step() { READER_STEP="$(printf "n=7\\nstate=open")"; }\n' >> "$CL/reader.sh"
expect_eq "held: the first ask, an appended step, a changed library, each read fresh" "4 6 7" "$a $b $(place)"
printf '\nreader_lines() { return 3; }\n' >> "$CL/reader.sh"; bash -c '. "$1/run.sh" && run_open "$2"' _ "$CL" "$P" 2>/dev/null
expect_eq "a place whose fold fails is not read: run_open answers 3, never a held or guessed step" 3 "$?"
# fails-when: the kept present beside the seal's copy is keyed by less than the text of the code that writes it, so a
# changed library is answered from a present the old code wrote.
. "$(dirname "$0")/lib/seal-fixture.sh"
RG="$SANDBOX/rg"; mkdir -p "$RG/.bionic"; git init -q "$RG"
# kept_ask <name> <edit> -> "<kept> <first ask> <ask after the edit> <ask after the present is removed>", on a run whose
# present is kept beside its seal's copy and a copy of the library the edit then changes.
kept_ask() {
  local p k a b c l="$SANDBOX/lib-$1"
  rm -rf "$l"; cp -R "${LIB%/*}" "$l"; p="$(mk_run "$RG" plans "$1.plan.md" "step|n=4")"; seal_fixture "$p"
  a="$(bash -c '. "$1/run.sh" && _run_place "$2" | sed -n "s/^n=//p"' _ "$l" "$p")"
  k="$(ls "$RG"/.git/bionic-seal/"$1".*.present 2>/dev/null | wc -l | tr -d ' ')"
  eval "$2"
  b="$(bash -c '. "$1/run.sh" && _run_place "$2" | sed -n "s/^n=//p"' _ "$l" "$p")"
  rm -f "$RG"/.git/bionic-seal/"$1".*.present
  c="$(bash -c '. "$1/run.sh" && _run_place "$2" | sed -n "s/^n=//p"' _ "$l" "$p")"
  printf '%s %s %s %s' "$k" "$a" "${b:-none}" "${c:-none}"
}
fl() { bash -c '. "$1/present.sh" && printf %s "${#_READER_FACTS_AWK}"' _ "$1"; }
KE="$(kept_ask same 'sed -i "" "s/if (type\[id\] == \"step\") RF_HS/if (type[id] == \"stop\") RF_HS/" "$l/reader.sh"')"
expect_eq "KP meta: the same-length edit is made, and the fold's text keeps its length" "1 $(fl "${LIB%/*}")" \
  "$(/usr/bin/grep -c 'if (type\[id\] == "stop") RF_HS' "$SANDBOX/lib-same/reader.sh") $(fl "$SANDBOX/lib-same")"
expect_eq "KP1 a same-length edit to the fold: the present is kept, and the next ask answers as a rebuild under the edit" "1 4 0 0" "$KE"
KO="$(kept_ask outside 'printf "\n%s\n" "f=\"\$(declare -f _present_fold)\"; eval \"_pf_real\${f#_present_fold}\"; _present_fold() { _pf_real \"\$1\" \"\$2\" \"\$3\" \"\$4\" \"\${5//|n=4|/|n=5|}\" \"\$6\"; }" >> "$l/present.sh"')"
expect_eq "KP2 an edit to code outside the fold's own text: the next ask answers as a rebuild under the edit" "1 4 5 5" "$KO"
# fails-when: a capture of the fold's text that failed becomes a key, and a present is built and served under it.
KF="$(mk_run "$RG" plans unread.plan.md "step|n=4")"; seal_fixture "$KF"
kf() { bash -c '. "$1/present.sh" || exit 9; [ -z "$3" ] || _PRESENT_SRC="$2.none"
  present_at "$2"; printf "%s:%s" "$?" "$(present_facts | grep -q . && echo facts)"' _ "${LIB%/*}" "$KF" "${1:-}"; }
expect_eq "KP3 the fold's text unread: the ask fails as a failed fold does, where the same ask read it answers" "0:facts 2:" "$(kf) $(kf 1)"

R5D="$R5/.bionic/docs/plans"
call_run_open "$(mk_run "$R5" plans closed-abandoned.plan.md "step|n=4" "abandon|by=chris|why=superseded")"
expect_eq "run_open: an abandon in the log -> exit 1 regardless of its step" 1 "$RO_ST"

rm "$(mk_run "$R5" plans no-such-plan.plan.md "step|n=4")"; call_run_open "$R5D/no-such-plan.plan.md"
expect_eq "run_open: a path that does not exist, its run's log still there -> exit 1" 1 "$RO_ST"
expect_empty "run_open: a missing path -> prints nothing" "$RO_OUT"

call_run_open ""
expect_eq "run_open: an empty path -> exit 1" 1 "$RO_ST"

# AGREEMENT: R2's roots are still on disk; for each, active_run's status equals run_open's on the file active_plan names.
for _r in r2a r2b r2c r2f; do
  call_active_plan "$SANDBOX/$_r"
  call_run_open "$AP_OUT"
  call_active_run "$SANDBOX/$_r"
  expect_eq "agreement ($_r): active_run's status == run_open on active_plan's file" \
    "$AR_ST" "$RO_ST"
done

echo
section "R6 — open_runs <root>: every open run in the root, newest first"
# open_runs walks as active_plan does (same two trees, depth 2, fence-aware `## SDLC State` filter), and R6e drives all three through it. Newest mtime first, so line 1 is active_plan's file whenever it is open; in R6d the newest plan is CLOSED, so active_run has no answer while the set is non-empty.

OR_OUT=""; OR_ST=0
call_open_runs() {
  OR_OUT=$(bash -c '. "$1" || exit 1; open_runs "$2"' _ "$LIB" "$1" 2>"$SANDBOX/.err")
  OR_ST=$?
}
first_line() { printf '%s\n' "$1" | head -1; }
line_count() { [ -z "$1" ] && { echo 0; return; }; printf '%s\n' "$1" | wc -l | tr -d '[:space:]'; }

R="$SANDBOX/r6a"; mkdir -p "$R/.bionic"
C=$(mk_run "$R" plans "only.plan.md" "step|n=9")
call_open_runs "$R"
expect_eq "open_runs: a root with one CLOSED plan -> exit 1" 1 "$OR_ST"
expect_empty "open_runs: …and prints nothing" "$OR_OUT"
# Paired positive on the same fixture: re-open the file and the set is non-empty, so the empty answer measured the verdict and not a broken walk.
mk_run "$R" plans "only.plan.md" "step|n=4" >/dev/null
call_open_runs "$R"
expect_eq "open_runs: …the same file re-opened -> exit 0" 0 "$OR_ST"
expect_eq "open_runs: …and it is the one line" "$C" "$OR_OUT"

R="$SANDBOX/r6b"; mkdir -p "$R/.bionic"
ONE=$(mk_run "$R" plans "wave.plan.md" "step|n=4")
call_open_runs "$R"
expect_eq "open_runs: one open run -> exit 0" 0 "$OR_ST"
expect_eq "open_runs: one open run -> one line, that path" "$ONE" "$OR_OUT"
expect_eq "open_runs: one open run -> exactly one line" 1 "$(line_count "$OR_OUT")"
call_active_run "$R"
expect_eq "open_runs line 1 == active_run's answer (one open run)" "$AR_OUT" "$(first_line "$OR_OUT")"

R="$SANDBOX/r6c"; mkdir -p "$R/.bionic"
OLDOPEN=$(mk_run "$R" plans "old-open.plan.md" "step|n=4")
MIDSHUT=$(mk_run "$R" plans "mid-closed.plan.md" "step|n=9")
NEWOPEN=$(mk_run "$R" plans "new-open.plan.md" "step|n=4")
touch -t 202601010000 "$OLDOPEN"
touch -t 202602010000 "$MIDSHUT"
touch -t 202603010000 "$NEWOPEN"
call_open_runs "$R"
expect_eq "open_runs: two open + one closed -> exit 0" 0 "$OR_ST"
expect_eq "open_runs: …exactly two lines" 2 "$(line_count "$OR_OUT")"
expect_eq "open_runs: …newest open first, older open second" \
  "$(printf '%s\n%s' "$NEWOPEN" "$OLDOPEN")" "$OR_OUT"
expect_eq "open_runs: …the CLOSED plan is not in the set" "no" \
  "$(rp_contains "$OR_OUT" "$MIDSHUT")"
call_active_run "$R"
expect_eq "open_runs line 1 == active_run's answer (two open runs)" "$AR_OUT" "$(first_line "$OR_OUT")"

R="$SANDBOX/r6d"; mkdir -p "$R/.bionic"
DOPEN=$(mk_run "$R" plans "open.plan.md" "step|n=4")
DSHUT=$(mk_run "$R" plans "closed.plan.md" "step|n=9")
touch -t 202601010000 "$DOPEN"
touch -t 202602010000 "$DSHUT"
call_active_run "$R"
expect_eq "newest plan closed -> active_run exits 1 (today's answer, unchanged)" 1 "$AR_ST"
call_open_runs "$R"
expect_eq "…while open_runs still finds the older OPEN plan -> exit 0" 0 "$OR_ST"
expect_eq "…and lists exactly it" "$DOPEN" "$OR_OUT"

R="$SANDBOX/r6e"; mkdir -p "$R/.bionic"
EPLAN=$(mk_run "$R" plans "wave.plan.md" "step|n=4")
EINC=$(mk_run "$R" incidents inc-01.plan.md "step|n=4")
EDEEP=$(mk_run "$R" "plans/epic-99/sub" "deep.plan.md" "step|n=4")
EFENCE="$R/.bionic/docs/plans/example.md"
cat > "$EFENCE" <<'EOF'
# a page ABOUT the lifecycle, not a plan

```
## SDLC State

current: 4
```
EOF
touch -t 202603010000 "$EPLAN"
touch -t 202602010000 "$EINC"
touch -t 202604010000 "$EDEEP"
touch -t 202605010000 "$EFENCE"
call_open_runs "$R"
expect_eq "open_runs: plans/ and incidents/ are both walked -> exit 0" 0 "$OR_ST"
expect_eq "open_runs: …two members, plans/ newest first" \
  "$(printf '%s\n%s' "$EPLAN" "$EINC")" "$OR_OUT"
expect_eq "open_runs: …a plan at depth 3 is OUT of the bound even though it is newest" "no" \
  "$(rp_contains "$OR_OUT" "$EDEEP")"
expect_eq "open_runs: …a fenced ## SDLC State is documentation, not a run" "no" \
  "$(rp_contains "$OR_OUT" "$EFENCE")"
call_active_plan "$R"
expect_eq "…and active_plan agrees on which file is newest-and-real" "$EPLAN" "$AP_OUT"

# R6a–R6f measure membership and would stay green with the order reversed. Three mtimes, none in the walk's own order, so no accident lands on the expected answer. The paths carry spaces: they stay in a bash array, so a word-split path would show as a member in the wrong slot or vanished.
R="$SANDBOX/r6g"; mkdir -p "$R/.bionic"
G_MID=$(mk_run "$R" plans "a walked one.plan.md" "step|n=4")
G_OLD=$(mk_run "$R" plans "b walked two.plan.md" "step|n=4")
G_NEW=$(mk_run "$R" plans "c walked three.plan.md" "step|n=4")
touch -t 202602010000 "$G_MID"
touch -t 202601010000 "$G_OLD"
touch -t 202603010000 "$G_NEW"
call_open_runs "$R"
expect_eq "open_runs: three open plans -> exit 0" 0 "$OR_ST"
expect_eq "open_runs: …exactly three lines (the ordering dropped no member)" \
  3 "$(line_count "$OR_OUT")"
expect_eq "open_runs: …newest mtime first, oldest last, whatever order the walk found them" \
  "$(printf '%s\n%s\n%s' "$G_NEW" "$G_MID" "$G_OLD")" "$OR_OUT"
call_active_plan "$R"
expect_eq "open_runs line 1 == active_plan's answer, with spaces in every path" \
  "$G_NEW" "$AP_OUT"

# `-nt` compares whole seconds under /bin/bash 3.2, so plans written in one second tie by directory order and asserting a winner would pin the filesystem; what holds is that both selectors resolve the tie the same way. No `touch -t` here, on purpose: the other R6 fixtures set mtimes and can never meet a tie.
R="$SANDBOX/r6-burst"; mkdir -p "$R/.bionic"
mk_run "$R" plans "burst-a.plan.md" "step|n=4" >/dev/null
mk_run "$R" plans "burst-b.plan.md" "step|n=4" >/dev/null
mk_run "$R" plans "burst-c.plan.md" "step|n=4" >/dev/null
call_open_runs "$R"
call_active_plan "$R"
expect_eq "same-second burst: all three plans are in the open set" 3 "$(line_count "$OR_OUT")"
expect_eq "same-second burst: open_runs line 1 == active_plan's answer" \
  "$AP_OUT" "$(first_line "$OR_OUT")"

R="$SANDBOX/r6f"; mkdir -p "$R/.bionic"
call_open_runs "$R"
expect_eq "open_runs: no plans dir -> exit 1" 1 "$OR_ST"
expect_empty "open_runs: no plans dir -> prints nothing" "$OR_OUT"

# An unreadable (mode-000) candidate is named `bound-unreadable <path>` on stderr; stdout stays the runs it can read, and the candidate is in neither answer. Privilege is checked first: as root the file reads and every row would pass on a readable plan.
R="$SANDBOX/r6i"; mkdir -p "$R/.bionic"
I_OK=$(mk_run "$R" plans "readable.plan.md" "step|n=4")
I_LOCKED=$(mk_run "$R" plans "locked.plan.md" "step|n=4")
touch -t 202601010000 "$I_OK"
touch -t 202603010000 "$I_LOCKED"
chmod 000 "$I_LOCKED"
expect_eq "r6i premise: the newest candidate exists and this user cannot read it" "yes" \
  "$([ -e "$I_LOCKED" ] && [ ! -r "$I_LOCKED" ] && echo yes || echo no)"
call_open_runs "$R"
expect_eq "open_runs: an unreadable candidate beside a readable open one -> exit 0, the readable one only" \
  "0|$I_OK" "$OR_ST|$OR_OUT"
expect_eq "open_runs: …and names the unreadable one on stderr, never silently" \
  "bound-unreadable $I_LOCKED" "$(grep -F "$I_LOCKED" "$SANDBOX/.err")"
call_active_plan "$R"
expect_eq "active_plan: …selects over the same walk, so it names it too" \
  "bound-unreadable $I_LOCKED" "$(grep -F "$I_LOCKED" "$SANDBOX/.err")"
I_SR_ST=0
I_SR=$(bash -c '. "$1" || exit 1; session_run "$2" "$3"' _ "$LIB" "$R" "u-i" 2>"$SANDBOX/.err") || I_SR_ST=$?
expect_eq "session_run, unbound: …the fallback is the readable run" "0|fallback $I_OK" "$I_SR_ST|$I_SR"
expect_eq "session_run, unbound: …and the unreadable candidate is named beside it" \
  "bound-unreadable $I_LOCKED" "$(grep -F "$I_LOCKED" "$SANDBOX/.err")"
I_RO=0; bash -c '. "$1" || exit 1; run_open "$2"' _ "$LIB" "$I_LOCKED" 2>/dev/null || I_RO=$?
expect_eq "run_open: …the same file is neither open (0) nor closed (1): unreadable (3)" 3 "$I_RO"
# Paired positive on the same root: only the mode moves, and the file is a member again, newest first, nothing on stderr.
chmod 644 "$I_LOCKED"
call_open_runs "$R"
expect_eq "open_runs: …the same file readable again -> a member, newest first" \
  "$(printf '%s\n%s' "$I_LOCKED" "$I_OK")" "$OR_OUT"
expect_empty "open_runs: …and nothing is named on stderr" "$(cat "$SANDBOX/.err")"

R="$SANDBOX/r6j"; mkdir -p "$R/.bionic"
J_LOCKED=$(mk_run "$R" plans "only.plan.md" "step|n=4")
chmod 000 "$J_LOCKED"
call_open_runs "$R"
expect_eq "open_runs: the only candidate unreadable -> exit 1, nothing on stdout" "1|" "$OR_ST|$OR_OUT"
expect_eq "open_runs: …and it is named on stderr" \
  "bound-unreadable $J_LOCKED" "$(grep -F "$J_LOCKED" "$SANDBOX/.err")"
chmod 644 "$J_LOCKED"

# `find` cannot list a mode-000 folder, so a plan inside it never reaches the loop and only the folder can be named.
R="$SANDBOX/r6k"; mkdir -p "$R/.bionic"
K_OK=$(mk_run "$R" plans "readable.plan.md" "step|n=4")
K_IN=$(mk_run "$R" "plans/epic-vault" "vaulted.plan.md" "step|n=4")
K_VAULT="$R/.bionic/docs/plans/epic-vault"
chmod 000 "$K_VAULT"
call_open_runs "$R"
expect_eq "open_runs: a plan inside an unopenable folder is not a member" "0|$K_OK" "$OR_ST|$OR_OUT"
expect_eq "open_runs: …and the folder is named on stderr" \
  "bound-unreadable $K_VAULT" "$(grep -F "$K_VAULT" "$SANDBOX/.err")"
chmod 755 "$K_VAULT"
call_open_runs "$R"
expect_eq "open_runs: …the folder opened again -> the plan inside is a member" "yes" \
  "$(rp_contains "$OR_OUT" "$K_IN")"
expect_empty "open_runs: …and nothing is named on stderr" "$(cat "$SANDBOX/.err")"

echo
section "R7 — session_plan <root> <sid>: the marker's plan= field, and only that"
# session_plan reports what the marker says and is no verdict. The three unbound shapes are real: absent, `plan=none`, and EMPTY (what tests/session-poker.test.sh plants). A link at the marker path is refused before it is followed.

SP_OUT=""; SP_ST=0
call_session_plan() {
  SP_OUT=$(bash -c '. "$1" || exit 1; session_plan "$2" "$3"' _ "$LIB" "$1" "$2" 2>"$SANDBOX/.err")
  SP_ST=$?
}
mk_marker() {
  local root="$1" sid="$2" body="$3"
  mkdir -p "$root/.bionic/tmp"
  printf '%s' "$body" > "$root/.bionic/tmp/engaged-$sid.state"
  chmod 600 "$root/.bionic/tmp/engaged-$sid.state"
}

R7="$SANDBOX/r7"; mkdir -p "$R7/.bionic/tmp"
P7=$(mk_run "$R7" plans wave.plan.md "step|n=4")

mk_marker "$R7" "s-bound" "$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$P7")"
call_session_plan "$R7" "s-bound"
expect_eq "session_plan: a marker with plan=<path> -> exit 0" 0 "$SP_ST"
expect_eq "session_plan: …prints exactly that path" "$P7" "$SP_OUT"

call_session_plan "$R7" "s-absent"
expect_eq "session_plan: no marker -> exit 1" 1 "$SP_ST"
expect_empty "session_plan: no marker -> prints nothing" "$SP_OUT"

mk_marker "$R7" "s-empty" ""
call_session_plan "$R7" "s-empty"
expect_eq "session_plan: an EMPTY marker -> exit 1 (session-poker.test.sh:82 plants one)" 1 "$SP_ST"
expect_empty "session_plan: an empty marker -> prints nothing" "$SP_OUT"

mk_marker "$R7" "s-none" "$(printf 'plan=none\nengaged_at=2026-09-04T10:00:00Z\n')"
call_session_plan "$R7" "s-none"
expect_eq "session_plan: plan=none -> exit 1" 1 "$SP_ST"
expect_empty "session_plan: plan=none -> prints nothing" "$SP_OUT"

mk_marker "$R7" "s-emptyval" "$(printf 'plan=\nengaged_at=2026-09-04T10:00:00Z\n')"
call_session_plan "$R7" "s-emptyval"
expect_eq "session_plan: an empty plan= value -> exit 1" 1 "$SP_ST"

mk_marker "$R7" "s-nofield" "$(printf 'engaged_at=2026-09-04T10:00:00Z\n')"
call_session_plan "$R7" "s-nofield"
expect_eq "session_plan: a marker with no plan= line at all -> exit 1" 1 "$SP_ST"

printf 'plan=%s\r\nengaged_at=2026-09-04T10:00:00Z\r\n' "$P7" \
  > "$R7/.bionic/tmp/engaged-s-crlf.state"
call_session_plan "$R7" "s-crlf"
expect_eq "session_plan: a CRLF marker -> exit 0" 0 "$SP_ST"
expect_eq "session_plan: …and the path carries no trailing CR" "$P7" "$SP_OUT"

ln -s "$R7/.bionic/tmp/engaged-s-bound.state" "$R7/.bionic/tmp/engaged-s-link.state"
call_session_plan "$R7" "s-link"
expect_eq "session_plan: a SYMLINK at the marker path is refused before it is followed" 1 "$SP_ST"
expect_empty "session_plan: …and prints nothing, though its target is a valid marker" "$SP_OUT"

call_session_plan "$R7" "unknown"
expect_eq "session_plan: the 'unknown' sid fallback -> exit 1" 1 "$SP_ST"

call_session_plan "$R7" "bad/sid"
expect_eq "session_plan: a sid outside [A-Za-z0-9_-] -> exit 1" 1 "$SP_ST"

call_session_plan "$R7" ""
expect_eq "session_plan: an empty sid -> exit 1" 1 "$SP_ST"

echo
section "R8 — session_run <root> <sid>: the binding beside the seal is believed over the engaged file"
# The engaged file sits where any tool can remove, link or rewrite it, so `bind_plan` also records the binding in the seal's home (the repository's common git directory) and session_plan believes that record.
# THE WORLD. One git root with two open runs, the bound plan and a decoy; the session binds through the real `bind_plan`, then its engaged file is removed, replaced by a link and rewritten four ways. Every verdict is the bound run's. Positives: a session with no record, and a root with no git directory, answer from the engaged file as before.

BINDLIB="$REPO_ROOT/payload/scripts/lib/binding.sh"
SR_OUT=""
call_session_run() {
  SR_OUT=$(bash -c '. "$1" || exit 9; v=$(session_run "$2" "$3"); printf "%s|%s" "$?" "$v"' \
    _ "$LIB" "$1" "$2" 2>"$SANDBOX/.err")
}
call_bind_plan() {
  bash -c '. "$1" && . "$2" || exit 9; bind_plan "$3" "$4" "$5"; printf "%s" "$?"' \
    _ "$LIB" "$BINDLIB" "$1" "$2" "$3" 2>"$SANDBOX/.err"
}

R8="$SANDBOX/r8"; mkdir -p "$R8/.bionic/tmp"; git -C "$R8" init -q
P8=$(mk_run "$R8" plans/epic-a wave-a.plan.md "step|n=4")
Q8=$(mk_run "$R8" plans/epic-b wave-b.plan.md "step|n=4")
M8="$R8/.bionic/tmp/engaged-s8.state"

expect_eq "R8: the session binds to its run through bind_plan (exit 0)" 0 "$(call_bind_plan "$R8" s8 "$P8")"
call_session_run "$R8" s8
expect_eq "R8: …and reads that run bound-open (the positive every row below is held to)" "0|bound-open $P8" "$SR_OUT"
mk_marker "$R8" "s8-decoy-control" "$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$Q8")"
call_session_run "$R8" s8-decoy-control
expect_eq "R8: …and the decoy is an open run a marker can name (non-vacuity)" "0|bound-open $Q8" "$SR_OUT"

rm -f "$M8"
call_session_run "$R8" s8
expect_eq "R8 removed: the engaged file gone -> still the bound run" "0|bound-open $P8" "$SR_OUT"

ln -s "$R8/.bionic/tmp/engaged-s8-decoy-control.state" "$M8"
call_session_run "$R8" s8
expect_eq "R8 link: the engaged file replaced by a link to a marker naming the decoy -> still the bound run" \
  "0|bound-open $P8" "$SR_OUT"
rm -f "$M8"

for _r8 in "none|$(printf 'plan=none\nengaged_at=2026-09-04T10:00:00Z\n')" \
           "no plan line|$(printf 'engaged_at=2026-09-04T10:00:00Z\n')" \
           "empty|" \
           "the decoy plan|$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$Q8")"; do
  mk_marker "$R8" s8 "${_r8#*|}"
  call_session_run "$R8" s8
  expect_eq "R8 rewritten to ${_r8%%|*}: -> still the bound run" "0|bound-open $P8" "$SR_OUT"
done
call_session_plan "$R8" s8
expect_eq "R8: …and session_plan names the bound plan under the decoy marker" "0|$P8" "$SP_ST|$SP_OUT"

# A binding to none is a record too: the session is answered unbound, never bound to the plan its engaged file names.
expect_eq "R8 none: the session rebinds to none (exit 0)" 0 "$(call_bind_plan "$R8" s8 none)"
mk_marker "$R8" s8 "$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$Q8")"
call_session_run "$R8" s8
expect_eq "R8 none: under a marker naming the decoy the verdict is the fallback, not the decoy's" \
  "fallback" "$(printf '%s' "${SR_OUT#*|}" | cut -d' ' -f1)"
expect_eq "R8 rebind: binding again through the one writer moves the record (exit 0)" 0 "$(call_bind_plan "$R8" s8 "$Q8")"
mk_marker "$R8" s8 "$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$P8")"
call_session_run "$R8" s8
expect_eq "R8 rebind: …and the run it now names is believed over a marker naming the old one" "0|bound-open $Q8" "$SR_OUT"

mk_marker "$R8" "planverb-4242" "$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$Q8")"
call_session_run "$R8" "planverb-4242"
expect_eq "R8 synthetic: a session with no record is answered from its engaged file, as before" \
  "0|bound-open $Q8" "$SR_OUT"
mk_marker "$R8" "planverb-4242" "$(printf 'plan=none\nengaged_at=2026-09-04T10:00:00Z\n')"
call_session_run "$R8" "planverb-4242"
expect_eq "R8 synthetic: …and its engaged file rewritten to none moves it (the record is what holds a session)" \
  "fallback" "$(printf '%s' "${SR_OUT#*|}" | cut -d' ' -f1)"

R8N="$SANDBOX/r8-nogit"; mkdir -p "$R8N/.bionic/tmp"
P8N=$(mk_run "$R8N" plans/epic-a wave-a.plan.md "step|n=4")
Q8N=$(mk_run "$R8N" plans/epic-b wave-b.plan.md "step|n=4")
expect_eq "R8 no home: the session binds (exit 0)" 0 "$(call_bind_plan "$R8N" s8 "$P8N")"
call_session_run "$R8N" s8
expect_eq "R8 no home: …and reads the bound run" "0|bound-open $P8N" "$SR_OUT"
mk_marker "$R8N" s8 "$(printf 'plan=%s\nengaged_at=2026-09-04T10:00:00Z\n' "$Q8N")"
call_session_run "$R8N" s8
expect_eq "R8 no home: …and its engaged file, with no record beside a seal, answers as before" \
  "0|bound-open $Q8N" "$SR_OUT"

echo
finish
