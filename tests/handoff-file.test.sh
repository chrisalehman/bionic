#!/bin/bash
# Tests for `hooks/session-poker.sh handoff [<purpose>]` and `resume <file>`: one self-contained handoff document, with
# or without a run. Bound, its last line is `/bionic:canonical-sdlc <path>`; with no run it says to do Next 1.
# Sections: §NO-RUN §ONE-LINE §SECTIONS §STATE §PORTABLE §POINTER §PUBLISH §CLOSED §READERS §RESUME §POINTER-AGREE (which
# also holds the one test of a handoff, lib/handoff.sh handoff_is_one, and the four doors that ask it).
# Fixture: the session-poker prelude's sandbox, one repository per world; the clock is BIONIC_NOW_EPOCH. Every absence
# sits beside a positive on the same extractor. RED against a mutant: HANDOFF_POKER_UNDER_TEST=<mutant.sh> bash tests/handoff-file.test.sh
# Usage: bash tests/handoff-file.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/own-pid.sh"

POKER="${HANDOFF_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"
POKE_BOUND=180
export TZ=America/Los_Angeles

HF_PIDS=""
trap 'own_end -TERM $HF_PIDS; cleanup' EXIT

HF_NOW=1791324000     # 2026-10-06T22:00:00Z
export BIONIC_NOW_EPOCH="$HF_NOW"
HF_ISO="2026-10-06T22:00:00Z"
HF_HOME=".bionic/docs/record/handoffs"
HF_DOOR="$HF_HOME/2026-10-06-wave-01-fixture.md"
HF_PLAN_REL=".bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
HF_LEDGER_REL=".bionic/docs/record/wave-01-fixture/design-ledger.md"
HF_HEADS="Summary,Goal,State,Findings,Decisions,Ruled out,Open,Suggested skills,Next,Resume"

HF_HEAD_AWK='BEGIN { n = split("Summary,Goal,State,Findings,Decisions,Ruled out,Open,Suggested skills,Next,Resume", h, ",")
                     for (i = 1; i <= n; i++) H[h[i]] = 1 }'
hf_heads() {  # <file> -> the section headings it holds, in order, comma-joined
  awk "$HF_HEAD_AWK"' ($0 in H) { out = out (out == "" ? "" : ",") $0 } END { print out }' "$1" 2>/dev/null
}
hf_bare() {  # <file> -> how many headings stand over nothing
  awk "$HF_HEAD_AWK"' { l[NR] = $0 } END { c = 0
    for (i = 1; i <= NR; i++) if ((l[i] in H) && (i == NR || l[i + 1] == "" || (l[i + 1] in H))) c++
    print c }' "$1" 2>/dev/null
}
hf_unfold() {  # <file> -> its lines with every fold joined back (a line opening on spaces that is no `  - ` item)
  awk 'NR > 1 && /^ / && !/^  - / { t = $0; sub(/^ +/, "", t); buf = buf " " t; next } { if (NR > 1) print buf; buf = $0 } END { if (NR) print buf }' "$1" 2>/dev/null
}
hf_sec() {  # <file> <heading> -> the lines under that heading, unfolded, up to the blank line that ends it
  hf_unfold "$1" | awk -v h="$2" '$0 == h { f = 1; next } f && $0 == "" { exit } f { print }'
}
hf_label() {  # <file> <label> -> the first line that starts `<label>: `, unfolded
  hf_unfold "$1" | awk -v k="$2: " 'index($0, k) == 1 { print; exit }'
}
hf_ho() { bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$1" handoff | sed -n 's/^path=//p'; }
hf_iso() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }
hf_ev() { mkdir -p "${HF_REC%/*}"; printf 'run/v1|%s\n' "$1" >> "$HF_REC"; seal_fixture "$HF_P" "$HF_REC"; }
hf_live() {  # -> HF_CARRIER, a live process's `<pid>:<start>` (lib/slots.sh's rule); its pid in HF_PID
  tail -f /dev/null & HF_PID=$!
  HF_PIDS="$HF_PIDS $(own_pid $HF_PID)"
  local s; s="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$HF_PID" 2>/dev/null)"
  # shellcheck disable=SC2086
  set -- $s
  HF_CARRIER="$HF_PID:$*"
}
hf_shim() {  # <repo> <run id> -> a live process the runs folder records as running; HF_SHIM its pid
  local d; d="$(cd "$1" && pwd -P)/.bionic/tmp/runs"
  mkdir -p "$d"; : > "$d/$2.log"
  ( exec -a "booked.sh --run-log $d/$2.log" sleep 600 ) &
  HF_SHIM=$!; HF_PIDS="$HF_PIDS $(own_pid $HF_SHIM)"
  printf '%s\n' "$HF_SHIM" > "$d/$2.log.pid"
}
hf_poke() {  # <repo> <stdin file> <args...> -> OUT, RC; HF_NOKEY=1 drops the session key
  local repo="$1" in="$2" p i=0; shift 2
  if [ "${HF_NOKEY:-0}" = 1 ]; then
    ( cd "$repo" && exec env -u CLAUDE_CODE_SESSION_ID "${POKE_BASH:-bash}" "$POKER" "$@" ) < "$in" > "$TMPROOT/hf-poke.out" 2>&1 &
  else
    ( cd "$repo" && exec env CLAUDE_CODE_SESSION_ID="$SID" "${POKE_BASH:-bash}" "$POKER" "$@" ) < "$in" > "$TMPROOT/hf-poke.out" 2>&1 &
  fi
  p=$!
  while kill -0 "$p" 2>/dev/null && [ "$i" -lt $(( POKE_BOUND * 10 )) ]; do sleep 0.1; i=$((i + 1)); done
  if kill -0 "$p" 2>/dev/null; then kill -9 "$p" 2>/dev/null; wait "$p" 2>/dev/null; RC=124 # clock-wait: the bound is the watchdog on a verb that must return, not a wait for an event
  else wait "$p" 2>/dev/null; RC=$?; fi
  OUT="$(cat "$TMPROOT/hf-poke.out")"
}

HF_LONG="The closed index is never cached, so a warm call still pays for the whole scan of the tree text and the declarations on every call, twelve seconds of it measured warm — time-keys-head.log"
HF_C="$TMPROOT/hf-compose.md"
cat > "$HF_C" <<COMPOSE
Summary
- Doing: finding out why the judge takes 52 s on a one-line change.
- Learned: it derives the same closure three times per call.
- Open: whether an incremental owed test is sound.
- First: rerun the timing script against a cached closure.

Goal
- "Why does current 7 take 52 s on a one-line library change, and what would under 5 s take?" ($GIT_AUTHOR_NAME, 3:19 PM)

State
- typed by hand: this line is not computed

Findings
- The walk is _proof_walk — payload/scripts/lib/proof.sh:1248
- Each key derivation runs the closed scan three times per cold call
- $HF_LONG
- Deriving once per commit saves about 22 s — unverified

Decisions
- $GIT_AUTHOR_NAME ruled "a reading, not a change" (2026-10-06 3:20 PM)

Ruled out

Open
- hypothesis: caching the closed index per commit brings a warm call under 1 s. Not tried.

Suggested skills
- bionic:map-instrument-narrow, before instrumenting the judge

Next
- \`bash scratch/time-keys.sh\` after caching the closure
- read judge-1.log beside it
COMPOSE
HF_EMPTY="$TMPROOT/hf-empty.md"; : > "$HF_EMPTY"

hf_world() {
  local label="$1" roster="${2:-yes}" rd
  HF_R="$(make_repo "hf-$label")"; ( cd "$HF_R" && git commit -q --allow-empty -m init )
  printf '.bionic/\n' >> "$HF_R/.git/info/exclude"
  git -C "$HF_R" branch -f trunk HEAD
  git -C "$HF_R" commit -q --allow-empty -m "work"
  git -C "$HF_R" branch -f wave/01-fixture HEAD
  HF_INT="$(git -C "$HF_R" rev-parse trunk)"
  HF_WORK="$(git -C "$HF_R" rev-parse wave/01-fixture)"
  HF_P="$(s42_plan "$HF_R" 4)"
  awk '
    NR == 1 && $0 == "---" { print; print "integration-branch: trunk"; next }
    /^\| T2 \| 4 \| build \|/ { print; print "| T3 | 4 | build | the third build | — | 30 | REQ-1 | c.sh | — |"
                               print "| T6 | 4 | build | the sixth build | — | 30 | REQ-1 | d.sh | — |"; next }
    { print }
    END { print "\n## Not Doing\n\n- nothing, in this fixture" }' "$HF_P" > "$HF_P.hf" && mv "$HF_P.hf" "$HF_P"
  HF_REC="$(run_log "$HF_P")"
  { for rd in 1 2 3 4; do printf 'run/v1|ev=step|n=%s|at=2026-09-22T00:0%s:00Z\n' "$rd" "$rd"; done
    printf 'run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-09-23T00:00:00Z\n'
    printf 'run/v1|ev=%s|at=2026-10-03T00:0%s:00Z\n' 'dispatch|row=T1|name=implementor' 1 'published|row=T1' 2 \
      'dispatch|row=T2|name=w-T2' 3 'tree|row=T2|path=01-T2|base=abc1234' 4 'tree|row=T3|path=.worktrees/01-T3|base=abc1234' 5 \
      'tree|row=T6|path=.worktrees/01-T6|base=abc1234' 6
    printf 'run/v1|ev=published|row=%s|commit=%s|at=2026-10-08T%s:00Z\n' \
      T3 1111111111111111111111111111111111111111 09:00 T4 2222222222222222222222222222222222222222 10:30
    printf 'run/v1|ev=proof|kind=%s|head=%s|evidence=record/%s|at=2026-10-08T%s:00Z\n' \
      floor "$HF_WORK" old-floor.log 11:00 review "$HF_WORK" last-review.md 12:30; } > "$HF_REC"
  seal_fixture "$HF_P" "$HF_REC"
  if [ "$roster" = yes ]; then
    rd="$HF_R/.bionic/tmp/runs"; mkdir -p "$rd"; : > "$rd/w-T2-x.test.sh.log"
    roster_row_fixture session="$SID" name=w-T2 agent_id=a-w-T2 subagent_type=implementor \
      progress=.bionic/docs/record/wave-01-fixture/T2.progress.md \
      run_log="$rd/w-T2-x.test.sh.log" run_cmd='tests/run.sh --only x.test.sh' run_rc=0 >> "$(roster_of "$HF_R")"
    mkdir -p "$HF_R/.bionic/docs/record/wave-01-fixture/briefs"
    printf '# the brief for T2\n' > "$HF_R/.bionic/docs/record/wave-01-fixture/briefs/T2.md"
  fi
  HF_F="$HF_R/$HF_DOOR"
  s42_snap "$HF_R" "$HF_P"
}

section "§NO-RUN: with no run bound, handoff writes the document under the handoffs folder, creating the bionic folder and its ignore file; it never refuses for want of a plan"
HF_NR="$TMPROOT/hf-norun"; mkdir -p "$HF_NR"
( cd "$HF_NR" && git init -q . \
  && printf 'one\n' > a.txt && git add a.txt && git commit -qm "the first file" && printf 'two\n' >> a.txt && : > notes.txt )
HF_NR_BR="$(git -C "$HF_NR" symbolic-ref --short HEAD)"
HF_NR_F="$HF_NR/$HF_HOME/2026-10-06-$HF_NR_BR.md"
expect_false "N0 precondition: the project has no bionic folder" test -e "$HF_NR/.bionic"
HF_NOKEY=1 hf_poke "$HF_NR" "$HF_C" handoff
expect_eq "N1 handoff with no session key and no bionic folder exits 0" "0" "$RC"
expect_absent "N1b …and refuses nothing" "REFUSED" "$OUT"
expect_true "N1c …writing <date>-<branch>.md under the handoffs folder" test -s "$HF_NR_F"
expect_eq "N2 the bionic folder it created carries the ignore file, the literal *" "*" "$(cat "$HF_NR/.bionic/.gitignore" 2>/dev/null)"
expect_true "N2b …so git ignores the handoff" git -C "$HF_NR" check-ignore -q "$HF_NR_F"
HF_NR_ST="$(git -C "$HF_NR" status --porcelain)"
expect_contains "N2c precondition: git status lists the project's own change" "a.txt" "$HF_NR_ST"
expect_absent "N2d …and nothing of the bionic folder (N2c read the same status)" ".bionic" "$HF_NR_ST"
expect_absent "N3 it prints no line naming the file it wrote (N3b reads the resume line through the same output)" "written to" "$OUT"
expect_eq "N3b …the last line says how to resume with no run: read the file, then Next 1" \
  "Read $HF_HOME/2026-10-06-$HF_NR_BR.md whole, then do Next 1." "$(tail -1 "$HF_NR_F")"
expect_eq "N3c …and prints only the resume line" "1|$(tail -1 "$HF_NR_F")" \
  "$(printf '%s\n' "$OUT" | grep -c . | tr -d ' ')|$(printf '%s\n' "$OUT" | tail -1)"
rm -rf "$HF_NR/.bionic"
hf_poke "$HF_NR" "$HF_C" handoff
expect_eq "N4 with a session key the project never engaged: exits 0" "0" "$RC"
expect_absent "N4b …and is not the NOT-ENGAGED no-op" "NOT-ENGAGED" "$OUT"
expect_true "N4c …the file is written" test -s "$HF_NR_F"
HF_EU="$(make_repo hf-engaged-unbound)"; ( cd "$HF_EU" && git commit -q --allow-empty -m init )
HF_EU_F="$HF_EU/$HF_HOME/2026-10-06-$(git -C "$HF_EU" symbolic-ref --short HEAD).md"
hf_poke "$HF_EU" "$HF_C" handoff
expect_eq "N5 an engaged session bound to no run: exits 0" "0" "$RC"
expect_absent "N5b …and is not refused for want of a plan" "REFUSED" "$OUT"
expect_true "N5c …the file is written" test -s "$HF_EU_F"
expect_true "N6 a bionic folder git does not ignore: the handoffs folder gets its own ignore file, so the file is ignored" \
  git -C "$HF_EU" check-ignore -q "$HF_EU_F"
expect_eq "N6b …the literal *" "*" "$(cat "$HF_EU/$HF_HOME/.gitignore" 2>/dev/null)"

section "§ONE-LINE: on success the verb prints the resume line alone and nothing on stderr; the handoff skill ends on that line in a fence and quotes nothing"
hf_split() {  # <repo> <stdin file> <args...> -> OL_OUT, OL_ERR, OL_RC
  local repo="$1" in="$2"; shift 2
  OL_OUT="$( cd "$repo" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" "$@" < "$in" 2> "$TMPROOT/hf-ol.err" )"; OL_RC=$?
  OL_ERR="$(cat "$TMPROOT/hf-ol.err")"
}
hf_world one-line no
hf_split "$HF_R" "$HF_C" handoff
expect_eq "OL-1 bound: the verb exits 0 and its stdout is exactly the resume line, the file's last line, with nothing on stderr" \
  "0|/bionic:canonical-sdlc $HF_DOOR|" "$OL_RC|$OL_OUT|$OL_ERR"
expect_eq "OL-1b …the line is the written file's last line (the read is not empty)" "/bionic:canonical-sdlc $HF_DOOR" "$(tail -1 "$HF_F")"
expect_eq "OL-1c …and stdout holds that one line only" "1" "$(printf '%s\n' "$OL_OUT" | grep -c . | tr -d ' ')"
HF_OL_NR="$TMPROOT/hf-ol-norun"; mkdir -p "$HF_OL_NR"
( cd "$HF_OL_NR" && git init -q . \
  && printf 'one\n' > a.txt && git add a.txt && git commit -qm "the first file" )
HF_OL_BR="$(git -C "$HF_OL_NR" symbolic-ref --short HEAD)"
HF_OL_F="$HF_OL_NR/$HF_HOME/2026-10-06-$HF_OL_BR.md"
hf_split "$HF_OL_NR" "$HF_C" handoff
expect_eq "OL-2 unbound: stdout is exactly Read <path> whole, then do Next 1., with nothing on stderr" \
  "0|Read $HF_HOME/2026-10-06-$HF_OL_BR.md whole, then do Next 1.|" "$OL_RC|$OL_OUT|$OL_ERR"
expect_eq "OL-2b …the line is the written file's last line (the read is not empty)" \
  "Read $HF_HOME/2026-10-06-$HF_OL_BR.md whole, then do Next 1." "$(tail -1 "$HF_OL_F")"
expect_eq "OL-2c …and stdout holds that one line only" "1" "$(printf '%s\n' "$OL_OUT" | grep -c . | tr -d ' ')"
OL_SKILL="${BIONIC_HOOKS_DIR}/../skills/handoff/SKILL.md"
ol_last_step() {
  awk '/^## The steps/ { s = 1; next } s && /^## / { exit } s && /^[0-9]+\. / { buf = ""; } s { buf = buf $0 "\n" } END { printf "%s", buf }' "$1"
}
ol_fence_body() { awk '/^[ \t]*```/ { f = !f; if (!f) exit; next } f { print }'; }
expect_true "OL-3 precondition: the skill is read and holds its steps" /usr/bin/grep -q '^## The steps' "$OL_SKILL"
expect_eq "OL-3 no step tells the model to quote the verb" "0" "$(/usr/bin/grep -c 'Quote the verb' "$OL_SKILL")"
expect_eq "OL-3b …nor names the written-to line the verb no longer prints" "0" "$(/usr/bin/grep -c 'written to' "$OL_SKILL")"
OL_LASTSTEP="$(ol_last_step "$OL_SKILL")"
expect_contains "OL-3c precondition: the last step is read (it is the one that ends the session)" "/bionic:canonical-sdlc" "$OL_LASTSTEP"
expect_eq "OL-3d the last step ends on a fenced block holding the resume line" "/bionic:canonical-sdlc <path>" \
  "$(printf '%s' "$OL_LASTSTEP" | ol_fence_body | /usr/bin/grep -F '/bionic:canonical-sdlc' | sed 's/^[[:space:]]*//' | head -1)"
expect_eq "OL-3e …and the step's last non-blank line closes that fence" '```' "$(printf '%s' "$OL_LASTSTEP" | /usr/bin/grep . | tail -1 | tr -d ' ')"


section "§SECTIONS: the kind line, the title, then the ten sections in order; an empty section is one line; a long finding is printed whole"
expect_eq "S1 line 1 is the kind line" "bionic-handoff/v1" "$(sed -n 1p "$HF_NR_F")"
expect_eq "S3 the sections, in order" "$HF_HEADS" "$(hf_heads "$HF_NR_F")"
expect_eq "S4 no heading stands over nothing (S3 read every heading)" "0" "$(hf_bare "$HF_NR_F")"
grep -v '^- none\.$' "$HF_NR_F" > "$TMPROOT/hf-cut"
expect_ne "S4b anti-vacuity: the bare-heading count tells a file with the empty section's line cut" "0" "$(hf_bare "$TMPROOT/hf-cut")"
expect_eq "S5 an empty Ruled out is one line" "- none." "$(hf_sec "$HF_NR_F" "Ruled out")"
expect_eq "S9 Resume is the last section and the last line" "Read $HF_HOME/2026-10-06-$HF_NR_BR.md whole, then do Next 1." \
  "$(hf_sec "$HF_NR_F" Resume)"
expect_contains "S10 a long finding is printed whole: its last words are in the file" "time-keys-head.log" "$(cat "$HF_NR_F")"
expect_eq "S11 State is computed: its written: line is the pinned instant on the local 12-hour clock, as the title's time is" "written: 3:00 PM" "$(hf_label "$HF_NR_F" written)"
expect_eq "S11a …and the instant stays a line of its own for the readers that compare it" "instant: $HF_ISO" "$(hf_label "$HF_NR_F" instant)"
expect_absent "S11a2 …the UTC text appears only on that line (S11a read the same extractor)" "Z" "$(hf_sec "$HF_NR_F" State | grep -v '^instant: ')"
expect_absent "S11b …and a composed State line is not in the file (S11 read the same file)" "not computed" "$(cat "$HF_NR_F")"
expect_eq "S11c State: the branch" "branch: $HF_NR_BR" "$(hf_label "$HF_NR_F" branch)"
expect_eq "S11d State: the head and its subject" "head: $(git -C "$HF_NR" rev-parse HEAD) the first file" "$(hf_label "$HF_NR_F" head)"
expect_eq "S11e State: the uncommitted files by name" "uncommitted (2):
  - a.txt · modified
  - notes.txt · untracked" "$(hf_sec "$HF_NR_F" State | awk '/^uncommitted/ { f = 1 } f && /^[a-z]/ && !/^uncommitted/ { exit } f')"
expect_eq "S11f State: nothing running" "running: none" "$(hf_label "$HF_NR_F" running)"
expect_absent "S11g …and no plan line with no run (S11c read the same extractor)" "plan: " "$(hf_label "$HF_NR_F" plan)"
hf_poke "$HF_NR" "$HF_EMPTY" handoff
expect_eq "S12 a handoff with nothing composed exits 0" "0" "$RC"
expect_eq "S12b …every section still stands, in order" "$HF_HEADS" "$(hf_heads "$HF_NR_F")"
expect_eq "S12c …none of them bare" "0" "$(hf_bare "$HF_NR_F")"

section "§STATE: bound, every State fact is computed: the tree, what runs, the agents with their briefs and progress files, the plan, step, open tasks and Patrol; a Finding with no source says unverified"
hf_world state
( cd "$HF_R" && printf 'one\n' > tracked.txt && git add tracked.txt && git commit -qm "the tracked file" \
  && printf 'two\n' >> tracked.txt && : > dirty.txt )
mkdir -p "${HF_R}/${HF_LEDGER_REL%/*}"
printf '# design ledger — wave-01-fixture\n\n## Δ0 — D1 ruled "1" ('"$GIT_AUTHOR_NAME"' 2026-10-05): the frame holds\n' > "$HF_R/$HF_LEDGER_REL"
hf_shim "$HF_R" w-main-x.test.sh
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "T1 handoff on a bound run exits 0" "0" "$RC"
expect_true "T1b …writing <date>-<the run's slug>.md under the handoffs folder" test -s "$HF_F"
expect_eq "T1c the title names the run" "Handoff · hf-state · Tuesday 3:00 PM · wave-01-fixture" "$(sed -n 2p "$HF_F")"
expect_eq "T1d the sections, in order" "$HF_HEADS" "$(hf_heads "$HF_F")"
expect_eq "T2 branch: the branch checked out" "branch: $(git -C "$HF_R" symbolic-ref --short HEAD)" "$(hf_label "$HF_F" branch)"
expect_eq "T2b head: its commit and subject" "head: $(git -C "$HF_R" rev-parse HEAD) the tracked file" "$(hf_label "$HF_F" head)"
expect_contains "T3 uncommitted: the modified file by name" "  - tracked.txt · modified" "$(hf_sec "$HF_F" State)"
expect_contains "T3b …and the untracked one" "  - dirty.txt · untracked" "$(hf_sec "$HF_F" State)"
expect_eq "T3c …counted" "uncommitted (2):" "$(hf_sec "$HF_F" State | grep '^uncommitted')"
expect_contains "T4 running: the live run with its pid and its log" \
  "  - w-main-x.test.sh · pid $HF_SHIM · log .bionic/tmp/runs/w-main-x.test.sh.log" "$(hf_sec "$HF_F" State)"
expect_regex "T5 agents: counted, with how the count was verified" '^agents \(1\): ' "$(hf_sec "$HF_F" State | grep '^agents ')"
expect_contains "T5b …each with its type, its run, its brief and its progress file" \
  "  - w-T2 · implementor · FINISHED rc=0 run=w-T2-x.test.sh · brief .bionic/docs/record/wave-01-fixture/briefs/T2.md · progress .bionic/docs/record/wave-01-fixture/T2.progress.md" \
  "$(hf_sec "$HF_F" State)"
expect_eq "T6 plan: the bound plan, project-root-relative" "plan: $HF_PLAN_REL" "$(hf_label "$HF_F" plan)"
expect_eq "T6b step: the plan's current:" "step: 4" "$(hf_label "$HF_F" step)"
expect_eq "T6c working branch: the run's branch and its head" "working branch: wave/01-fixture @ $HF_WORK" "$(hf_label "$HF_F" 'working branch')"
expect_eq "T6d integration: the integration branch and its head" "integration: trunk @ $HF_INT" "$(hf_label "$HF_F" integration)"
HF_OPEN_N="$(sed -n 3p "$HF_F" | awk '/^[0-9]+ of [0-9]+ tasks/ { print $3 - $1 }')"
expect_regex "T6e open tasks: the head's own \`k of m tasks\` leaves some open (so the count below is not vacuous)" '^[1-9][0-9]*$' "$HF_OPEN_N"
expect_eq "T6e2 …the count is what the head leaves open: m minus k" "open tasks ($HF_OPEN_N):" "$(hf_sec "$HF_F" State | grep '^open tasks')"
expect_eq "T6e3 …and as many rows are listed" "$HF_OPEN_N" "$(hf_sec "$HF_F" State | awk '/^open tasks/ { f = 1; next } f && /^  - / { n++ } f && /^[a-z]/ { exit } END { print n + 0 }')"
expect_contains "T6f …the building row with its agent, worktree and the sheet's word for it" "  - T2 · w-T2 · 01-T2 · running" "$(hf_sec "$HF_F" State)"
expect_contains "T6g …a pending row with a worktree" "  - T6 · — · .worktrees/01-T6 · pending" "$(hf_sec "$HF_F" State)"
expect_regex "T6h …and a pending row with none: the sheet lists it, so the head does (T6g read the same section)" '^  - T5 · [^·]+ · — · pending' "$(hf_sec "$HF_F" State)"
expect_eq "T6i watch: none yet (no watch record for this session)" "watch: none yet; this turn's end starts it" "$(hf_label "$HF_F" watch)"
HF_FD="$(hf_sec "$HF_F" Findings)"
expect_contains "T7 a Finding with its source keeps it" "- The walk is _proof_walk — payload/scripts/lib/proof.sh:1248" "$HF_FD"
expect_absent "T7d …never twice (T7c read the same section)" "unverified — unverified" "$HF_FD"
expect_eq "T9 the last line is the door that resumes the run" "/bionic:canonical-sdlc $HF_DOOR" "$(tail -1 "$HF_F")"
kill "$HF_SHIM" 2>/dev/null; wait "$HF_SHIM" 2>/dev/null
hf_live
hf_ev "ev=ready|row=T2|name=w-T2|commit=$HF_WORK|branch=wt/01-T2|tree=$(cd "$HF_R" && pwd -P)/01-T2|suites=a.test.sh|debt=-|carrier=$HF_CARRIER|at=$(hf_iso $((HF_NOW - 720)))"
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "T10 a landing in flight: handoff exits 0" "0" "$RC"
expect_eq "T10c …and the run that ended is no longer running (T4's extractor)" "running (1):" "$(hf_sec "$HF_F" State | grep '^running')"
expect_absent "T10d …no wait line (T10b read the same file)" "wait " "$(grep -E '^wait [0-9]+ minutes' "$HF_F")"
kill "$HF_PID" 2>/dev/null; wait "$HF_PID" 2>/dev/null

section "§HEAD: the head is the title, bound the run's status line, then Blocked on you: yes only while an ask that waits on you holds something, and one line per open ask with what it holds"
# The asks are the run's register (lib/owed.sh); an ask that waits on an event blocks nobody.
# fails-when: an ask open on the run is missing from the head, the head says nothing is blocked while an ask that waits
# on the user holds a task, or says blocked over asks that wait on an event.
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "HD1 bound, nothing owed: the title, the run's status line, Blocked on you: no, then the blank line" "yes|Blocked on you: no|" \
  "$(sed -n 3p "$HF_F" | /usr/bin/grep -qE '^[0-9]+ of [0-9]+ tasks · owed: 0 on you · 0 on events · close ' && echo yes)|$(sed -n 4p "$HF_F")|$(sed -n 5p "$HF_F")"
( . "${S46_LIB%/*}/owed.sh" && OWED_ROOT="$HF_R" OWED_SID="$SID" OWED_PLAN="$HF_P" \
    owed_open approve:step4 "Approve step 5" "poker: approve step 5 — reply with your words" )
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "HD2 a step approval the user owes, open on the run and holding the next step: owed counts it on you, Blocked on you: yes, and its line says what it is and what it holds" \
  "owed: 1 on you · 0 on events|Blocked on you: yes|yes" \
  "$(sed -n 3p "$HF_F" | /usr/bin/grep -oE 'owed: [0-9]+ on you · [0-9]+ on events')|$(sed -n 4p "$HF_F")|$(sed -n 5p "$HF_F" | /usr/bin/grep -qE '^- Approve step 5 — holds step 5$' && echo yes)"
( . "${S46_LIB%/*}/owed.sh" && export OWED_ROOT="$HF_R" OWED_SID="$SID" OWED_PLAN="$HF_P" \
  && owed_close approve:step4 fixture \
  && owed_open waive:adversarial "Waiver adversarial" "poker: the adversarial review failed at the head" \
  && owed_answer waive:adversarial no "review adversarial re-run" )
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "HD2b the step approval answered and a waiver the user turned back left open: it waits on its review's re-run, so the head says Blocked on you: no over it, the Patrol counts it on events, and its line ends with what it waits on" \
  "owed: 0 on you · 1 on events|Blocked on you: no|yes" \
  "$(sed -n 3p "$HF_F" | /usr/bin/grep -oE 'owed: [0-9]+ on you · [0-9]+ on events')|$(sed -n 4p "$HF_F")|$(sed -n 5p "$HF_F" | /usr/bin/grep -qE '^- Waiver adversarial — holds .+ · waits on review adversarial re-run$' && echo yes)"
expect_eq "HD3 with no run, the head is the title and Blocked on you: no" "Blocked on you: no|" "$(sed -n 3p "$HF_NR_F")|$(sed -n 4p "$HF_NR_F")"
( . "${S46_LIB%/*}/owed.sh" && OWED_ROOT="$HF_NR" OWED_SID="$SID" owed_open approve:release "Approve release" "poker: approve release — reply with your words" )
hf_poke "$HF_NR" "$HF_C" handoff
expect_eq "HD3b with no run and a session's own ask open, the line is there and holds nothing, so the head still says Blocked on you: no" \
  "Blocked on you: no|- Approve release — holds nothing" "$(sed -n 3p "$HF_NR_F")|$(sed -n 4p "$HF_NR_F")"

section "§PORTABLE: an argument tailors the document; secrets and addresses are redacted; a copied block is left out for its path; no safe-to-clear line exists"
HF_NOKEY=1 hf_poke "$HF_NR" "$HF_C" handoff 'measure the judge cold and warm'
HF_PF="$HF_NR/$HF_HOME/2026-10-06-measure-the-judge-cold-and-warm.md"
expect_eq "P1 handoff <purpose> exits 0" "0" "$RC"
expect_true "P1b …the file is named for the purpose" test -s "$HF_PF"
HF_TOK_GH="ghp_$(printf 'A%.0s' 1 2 3 4 5 6 7 8 9 10)0123456789abcdefghij"
HF_TOK_AN="sk-ant-api03-$(printf 'Bx%.0s' 1 2 3 4 5 6 7 8 9 10 11 12)"
HF_TOK_AWS="AKIA$(printf 'Q%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16)"
HF_SPEC_LINE="One handoff shape from two sources, the machine facts plus the human lines."
HF_C2="$TMPROOT/hf-compose-secrets.md"
{ cat "$HF_C"
  printf '\nFindings\n'
  printf -- '- The key %s opened the API — payload/x.sh\n' "$HF_TOK_GH"
  printf -- '- The model key was %s and the cloud key %s — unverified\n' "$HF_TOK_AN" "$HF_TOK_AWS"
  printf -- '- The fixture logs in with password=hunter2hunter2 as dana@example.com — tests/x.sh\n'
  printf -- '- The spec says how the shape is settled — .bionic/docs/specs/x.requirements.md\n'
  printf '```text\nREQ-11 — A handoff for any session\n%s\n```\n' "$HF_SPEC_LINE"
} > "$HF_C2"
HF_NOKEY=1 hf_poke "$HF_NR" "$HF_C2" handoff 'measure the judge cold and warm'
HF_PALL="$(cat "$HF_PF")"
expect_eq "P2 precondition: handoff exits 0" "0" "$RC"
expect_absent "P2c …its text is gone (P2b read the same file)" "$HF_TOK_GH" "$HF_PALL"
expect_absent "P2d …the model key's too" "$HF_TOK_AN" "$HF_PALL"
expect_absent "P2e …the cloud key's too" "$HF_TOK_AWS" "$HF_PALL"
expect_absent "P2f …a password's" "hunter2hunter2" "$HF_PALL"
expect_absent "P2g …and a mail address" "dana@example.com" "$HF_PALL"
expect_contains "P2h …the address said as redacted" "[address redacted]" "$HF_PALL"
expect_eq "P3d a second Findings block joins the first: one heading, in order" "$HF_HEADS" "$(hf_heads "$HF_PF")"
expect_eq "P4 precondition: the last line is the Resume line" "Read $HF_HOME/2026-10-06-measure-the-judge-cold-and-warm.md whole, then do Next 1." \
  "$(tail -1 "$HF_PF")"
expect_absent "P4b no safe-to-clear line (P4 read the same file)" "safe to clear" "$HF_PALL"
expect_absent "P4c …and no wait line" "minutes —" "$HF_PALL"
HF_NFILES="$(ls "$HF_NR/$HF_HOME" | wc -l | tr -d ' ')"
HF_NOKEY=1 hf_poke "$HF_NR" "$HF_C" handoff --mid-flight 'the old human line'
expect_eq "P5 a retired human-line flag is the usage error, exit 2" "2" "$RC"
expect_contains "P5b …the usage error names stdin for the sections" "stdin" "$OUT"
expect_eq "P5c …and nothing is written" "$HF_NFILES" "$(ls "$HF_NR/$HF_HOME" | wc -l | tr -d ' ')"

section "§POINTER: bound, the run's log holds the handoff, naming the file, and the plan is as it was"
s42_snap "$HF_R" "$HF_P"
BIONIC_NOW_EPOCH=$((HF_NOW + 60)) hf_poke "$HF_R" "$HF_C" handoff 'the next session reviews T2'
expect_eq "PT1 a bound handoff with a purpose, a minute on, exits 0; the reader's handoff names the file; the plan's sum is unchanged" \
  "0|$HF_DOOR|$(cksum < "$TMPROOT/s42-before")" "$RC|$(hf_ho "$HF_P")|$(cksum < "$HF_P")"

section "§PUBLISH: a handoff publishes nothing; the run goes on, its log in the tool's home"
# fails-when: a handoff copies the log to the record's address, or the log reads otherwise through the reader after it.
HF_ADDR="$HF_R/${HF_LEDGER_REL%/*}/run.log"; HF_RL="$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$HF_P" log)"
expect_eq "P-2 control: the reader's log holds the handoff's line, the last of its handoffs" "$HF_DOOR" \
  "$(printf '%s\n' "$HF_RL" | grep '|ev=handoff|' | tail -1 | sed -n 's/.*|path=\([^|]*\)|.*/\1/p')"
expect_eq "P-2 a handoff leaves no file at the address, and the log reads the same through reader.sh after it" "no|same" \
  "$([ -e "$HF_ADDR" ] && echo yes || echo no)|$(printf '%s\n' "$HF_RL" | cmp -s - "$HF_REC" && echo same)"

hf_world fifteen no
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "PT2 a plan at 15, which holds no state section, hands off: exit 0, the reader's handoff names the file, the plan's sum is unchanged" \
  "15|0|0|$HF_DOOR|$(cksum < "$TMPROOT/s42-before")" "$(sed -n 's/^canonical_sdlc_version: //p' "$HF_P")|$(grep -c '^## SDLC State' "$HF_P")|$RC|$(hf_ho "$HF_P")|$(cksum < "$HF_P")"

section "§NO-TASKS: a bound run at a step before the plan's task ledger exists is handed off, its State naming the step and no open tasks"
hf_world notasks no
awk '/^## Tasks$/ { skip = 1; next } /^## / { skip = 0 } !skip { print }' "$HF_P" > "$HF_P.nt" && mv "$HF_P.nt" "$HF_P"
printf 'run/v1|ev=step|n=1|at=2026-09-22T00:01:00Z\n' > "$HF_REC"
seal_fixture "$HF_P" "$HF_REC"
s42_snap "$HF_R" "$HF_P"
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "NT0 precondition: the plan holds no Tasks section" "0" "$(grep -c '^## Tasks' "$HF_P")"
expect_eq "NT1 handoff exits 0, the reader's handoff names the file, and the plan's sum is unchanged" \
  "0|$HF_DOOR|$(cksum < "$TMPROOT/s42-before")" "$RC|$(hf_ho "$HF_P")|$(cksum < "$HF_P")"
expect_eq "NT2 State names the step" "step: 1" "$(hf_label "$HF_F" step)"
expect_eq "NT3 State says there are no open tasks" "open tasks: none" "$(hf_label "$HF_F" 'open tasks')"
expect_eq "NT4 the run's log holds exactly one handoff event" "1" "$(grep -c '|ev=handoff|' "$HF_REC")"

section "§CLOSED: handoff on a delivered or parked plan writes the same document, its State saying where the run closed; the reader names it"
hf_close() {  # <delivered text> -> the run's log closing it at Step 9 with that text
  printf 'run/v1|ev=step|n=9|delivered=%s|at=2026-10-08T13:00:00Z\n' "$1" >> "$HF_REC"
  seal_fixture "$HF_P" "$HF_REC"
  s42_snap "$HF_R" "$HF_P"
}
# Each hook asks in a process of its own: with no keys file the log answers and writes the file, and the next ask is
# answered by that file. Both answers say delivered.
# fails-when: plan_delivered reads anything but run_open's answer, which the keys file gives with no fold.
hf_delivered() {  # <plan> -> plan_delivered's exit, from the poker under test, in a process of its own
  local fn; fn="$(sed -n '/^plan_delivered() {/,/^}/p' "$POKER")"
  ( cd "$HF_R" && bash -c '. "$1/lib/run.sh" || exit 70; eval "$2"; declare -F plan_delivered >/dev/null || exit 71
      plan_delivered "$3"; echo "rc=$?"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts" "$fn" "$1" 2>/dev/null )
}
hf_world closed
poke "$HF_R" handoff
expect_eq "D0 precondition: the open handoff is written" "0" "$RC"
expect_eq "D0b an open run does not read delivered (PD2 reads the same extractor)" "rc=1" "$(hf_delivered "$HF_P")"
hf_close "2026-10-08T13:00Z wave-01-fixture 9.9.9 — closed by close-out.sh"
printf '# the brief for w-T2\n' > "$HF_R/.bionic/docs/record/wave-01-fixture/briefs/w-T2.md"
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "D1 handoff on a delivered plan exits 0" "0" "$RC"
expect_contains "D1c the agent's brief is the file named for it, over the one named for its row (T5b reads that one alone)" \
  "  - w-T2 · implementor · FINISHED rc=0 run=w-T2-x.test.sh · brief .bionic/docs/record/wave-01-fixture/briefs/w-T2.md ·" "$(hf_sec "$HF_F" State)"
expect_absent "D1b …and does not refuse" "REFUSED" "$OUT"
expect_eq "D2 the sections, in order" "$HF_HEADS" "$(hf_heads "$HF_F")"
expect_eq "D2c …and where its continuation is" "continuation: record/wave-01-fixture/continuation.md" "$(hf_label "$HF_F" continuation)"
expect_eq "D2e the last line is still the door" "/bionic:canonical-sdlc $HF_DOOR" "$(tail -1 "$HF_F")"
expect_eq "D3 the reader's handoff names the document on the delivered plan" "$HF_DOOR" "$(hf_ho "$HF_P")"

HF_KEYS="$(_seal_copy "$HF_P")"; HF_KEYS="${HF_KEYS%.log}.keys"
hf_keys() { if [ -f "$HF_KEYS" ]; then paste -sd' ' - < "$HF_KEYS"; else printf 'none'; fi; }
rm -f "$HF_KEYS"
expect_eq "PD1 precondition: the keys file is gone" "none" "$(hf_keys)"
expect_eq "PD2 with no keys file the log answers: the delivered run reads delivered" "rc=0" "$(hf_delivered "$HF_P")"
expect_eq "PD3 …and that ask leaves the keys file saying so (the same extractor as PD1)" "step=9 state=delivered" "$(hf_keys)"
expect_eq "PD4 asked again, the keys file answers: still delivered" "rc=0" "$(hf_delivered "$HF_P")"

# fails-when: the verb reads a parked or pull-request plan's `delivered:` line as a merge.
HF_WHY="The release waits on a hand test on the user's machine."
hf_world closed-parked no
poke "$HF_R" handoff
HF_WS="$(git -C "$HF_R" rev-parse --short wave/01-fixture)"
expect_eq "OW0 precondition: the working branch is not merged into trunk (a parked run's branch is kept)" "no" \
  "$(git -C "$HF_R" merge-base --is-ancestor wave/01-fixture trunk && echo yes || echo no)"
printf '\n## Wake Note\n\n%s\n' "$HF_WHY" >> "$HF_P"
hf_close "parked on wave/01-fixture @ $HF_WS — $HF_WHY (2026-10-08T13:00Z wave-01-fixture); the Step 8/9 tail was performed by close-out.sh without the merge act and attested against the commit gate; continuation at record/wave-01-fixture/continuation.md"
poke "$HF_R" handoff
expect_eq "OW1 handoff on a parked plan exits 0" "0" "$RC"
expect_eq "OW1d …in the document's order" "$HF_HEADS" "$(hf_heads "$HF_F")"
expect_absent "OW1e …never DELIVERED (OW1b read the same file)" "NONE — DELIVERED" "$(cat "$HF_F")"
hf_resume_new_session() {  # -> this session engaged and unbound, with no digest
  engage "$HF_R"
  rm -f "$(digest_of "$HF_R")"
}
hf_resume_new_session
poke "$HF_R" resume "$HF_DOOR"
expect_eq "OW2 resume on the parked document exits 0" "0" "$RC"
expect_contains "OW2b …and prints its resume point verbatim" "$(hf_label "$HF_F" 'resume point')" "$OUT"
expect_absent "OW2d …and never that there is nothing to resume (OW2c read the same output)" "nothing to resume" "$OUT"
hf_world closed-pr no
sed 's/^scale: wave$/scale: task/' "$HF_P" > "$HF_P.s" && mv "$HF_P.s" "$HF_P"
s42_snap "$HF_R" "$HF_P"
poke "$HF_R" handoff
hf_close "2026-10-08T13:00Z wave-01-fixture 9.9.9 — closed by close-out.sh"
poke "$HF_R" handoff
expect_eq "OW3 handoff on a task-scale plan whose pull request is owed exits 0" "0" "$RC"
git -C "$HF_R" branch -f trunk wave/01-fixture
poke "$HF_R" handoff
expect_eq "OW3d …and merged into, once trunk holds the work (the same extractor)" "working branch: wave/01-fixture merged into trunk." \
  "$(hf_label "$HF_F" 'working branch')"
HF_CO_OUT="$(cd "$HF_R" && bash "$BIONIC_HOOKS_DIR/../payload/scripts/close-out.sh" "$HF_P" closed-form 2>&1)"
expect_eq "OW4 close-out.sh closed-form prints the two lines the document carries: one writer" \
  "$(hf_label "$HF_F" 'resume point')|$(hf_label "$HF_F" 'working branch' | sed 's/^working branch: /branch: /')" \
  "$(printf '%s\n' "$HF_CO_OUT" | paste -sd'|' -)"
hf_resume_new_session
poke "$HF_R" resume "$HF_DOOR"
expect_eq "RC1 resume on the delivered document exits 0" "0" "$RC"
expect_contains "RC2 …and prints its resume point verbatim" "$(hf_label "$HF_F" 'resume point')" "$OUT"
expect_contains "RC2b …saying nothing is resumed" "nothing to resume" "$OUT"
expect_absent "RC3b …and no task list is offered" "task-list: " "$OUT"

section "§READERS: adopt's STALE note reads the document's written instant through the reader's handoff"
hf_world readers no
poke "$HF_R" handoff
expect_eq "R0 precondition: the handoff is written" "0" "$RC"
expect_eq "R0b precondition: …its instant: line is the instant adopt reads, and its written: line is the local clock" "written: 3:00 PM|instant: $HF_ISO" \
  "$(hf_label "$HF_F" written)|$(hf_label "$HF_F" instant)"
sed 's/^instant: .*/instant: 2026-01-01T00:00:00Z/' "$HF_F" > "$HF_F.e" && mv "$HF_F.e" "$HF_F"
new_roster "$HF_R"
add_row "$HF_R" name=w-after status=intended agent_id= plan="$HF_P" launched_at=2026-06-01T00:00:00Z
poke "$HF_R" adopt --report-only
expect_contains "R1 a handoff written before a dispatch reads STALE through its instant: line, though its written: line is the local clock" \
  "handoff written 2026-01-01T00:00:00Z — STALE: 1 dispatch(es)" "$OUT"
sed 's/^instant: .*/instant: 2027-01-01T00:00:00Z/' "$HF_F" > "$HF_F.e" && mv "$HF_F.e" "$HF_F"
poke "$HF_R" adopt --report-only
expect_absent "R3b …not STALE (R1 read STALE through the same verb)" "STALE" "$OUT"
awk '/^instant: / { next } /^written: / { print "written: 2026-01-01T00:00:00Z"; next } { print }' "$HF_F" > "$HF_F.e" && mv "$HF_F.e" "$HF_F"
poke "$HF_R" adopt --report-only
expect_contains "R4 an old-shape handoff (an ISO written: line, no instant:) still reads STALE after a later dispatch" \
  "handoff written 2026-01-01T00:00:00Z — STALE: 1 dispatch(es)" "$OUT"

section "§RESUME: /bionic:canonical-sdlc <file> runs session-poker.sh resume <file>: bind, adopt, the task list, the recap, the step file, the tick (at a scale with a Patrol); a no-run document binds nothing; no resume command ships"
# fails-when: a ritual step is skipped, out of order, a task-scale resume prints
# the cron line, or a resume command ships.
hf_first() {  # <text> <prefix>... -> the first line number of each prefix, space-joined ('-' when absent)
  local text="$1" p n out=""; shift
  for p in "$@"; do
    n="$(printf '%s\n' "$text" | awk -v p="$p" 'index($0, p) == 1 { print NR; exit }')"
    out="${out:+$out }${n:--}"
  done
  printf '%s' "$out"
}
hf_world resume no
HF_PRED="5f0e2d1c-7a6b-4c3d-9e8f-0a1b2c3d4e5f"
HF_LEDGER="$HF_R/$HF_LEDGER_REL"
mkdir -p "${HF_LEDGER%/*}"
cat > "$HF_LEDGER" <<LEDGER
# design ledger — wave-01-fixture

## Δ0 — D1 ruled "1" ($GIT_AUTHOR_NAME 2026-10-05): the frame holds

## Δ1 — D2 ruled "Option 2" ($GIT_AUTHOR_NAME 2026-10-06): one door
LEDGER
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "RS0 precondition: the document is written by the real verb while bound" "0" "$RC"
expect_eq "RS0b precondition: …its last line is the door" "/bionic:canonical-sdlc $HF_DOOR" "$(tail -1 "$HF_F")"
printf 'run/v1|ev=bind|session=%s|by=bind|at=2026-10-08T09:00:00Z\n' "$HF_PRED" >> "$HF_REC"
seal_fixture "$HF_P" "$HF_REC"
HF_PRED_ROSTER="$(roster_of "$HF_R" "$HF_PRED")"
roster_header > "$HF_PRED_ROSTER"
roster_row_fixture session="$HF_PRED" status=identified name=w-pred agent_id=a-w-pred-3800000000000001 \
  subagent_type=implementor launched_at="$(iso_ago 60)" deliverable="$HF_R/.bionic/docs/record/w-pred.md" \
  duration="45 minutes" cadence="10 minutes" plan="$HF_P" >> "$HF_PRED_ROSTER"
( . "${S46_LIB%/*}/owed.sh" && OWED_ROOT="$HF_R" OWED_SID="$HF_PRED" OWED_PLAN="$HF_P" \
    owed_open approve:release "Approve release" "poker: approve release — reply with your words" )
hf_resume_new_session
poke "$HF_R" resume "$HF_DOOR"
HF_RS_TERM="$OUT"
expect_eq "RS1 resume <file> exits 0" "0" "$RC"
hf_recap() {  # <terminal output> -> the recap file it names
  printf '%s/%s' "$HF_R" "$(printf '%s\n' "$1" | sed -n 's/^recap: \([^ ]*\) — .*$/\1/p')"
}
HF_RECAP="$(hf_recap "$HF_RS_TERM")"
expect_true "RS1b …naming its recap file, under the run's record" test -s "$HF_RECAP"
HF_RS="$(cat "$HF_RECAP")"
hf_labels() {  # <text> -> the labels of its unindented lines, comma-joined
  printf '%s\n' "$1" | awk '!/^  / && NF { l = $0; sub(/:.*$/, "", l); sub(/ \(.*$/, "", l); printf "%s%s", (n++ ? "," : ""), l } END { print "" }'
}
expect_eq "RS1c the terminal is the short page: each step as it starts, then bound, step, running, landed since, owed now, instructions, watch, the recap" \
  "bind,adopt,task list,recap,step file,tick|poker,step,running,landed since the handoff,owed now,instructions,watch,recap" \
  "$(printf '%s\n' "$HF_RS_TERM" | sed -n 's/^poker: resume — step: //p' | paste -sd, -)|$(hf_labels "$(printf '%s\n' "$HF_RS_TERM" | /usr/bin/grep -v '^poker: resume — step: ')")"
expect_eq "RS1d …the step" "step: 4 Implement" "$(printf '%s\n' "$HF_RS_TERM" | grep '^step: ')"
expect_regex "RS1e …each open agent with what it does and for how long" '^  - w-pred · implementor · for [0-9]+ min$' \
  "$(printf '%s\n' "$HF_RS_TERM" | grep '^  - ')"
expect_eq "RS1f …what landed after the handoff was written, in the order it landed" "landed since the handoff: T3, T4" \
  "$(printf '%s\n' "$HF_RS_TERM" | grep '^landed since')"
expect_absent "RS1h …the adopt verdicts and the task list stay in the recap (RS4 and RS5 read them there)" "task-list: " "$HF_RS_TERM"
expect_contains "RS2b …saying so (bind's own line)" "poker: bound " "$HF_RS"
expect_contains "RS4 it adopts: the predecessor's planted row is listed" "|name=w-pred|" "$HF_RS"
expect_contains "RS4b …and written onto this session's roster as an adoption" "|adopted_from=$HF_PRED|" \
  "$(grep -F '|name=w-pred|' "$(roster_of "$HF_R")" 2>/dev/null | tail -1)"
expect_eq "RS8 working branch: the document's line, verbatim" "working branch: wave/01-fixture @ $HF_WORK" \
  "$(printf '%s\n' "$HF_RS" | grep '^working branch: ')"
expect_eq "RS8b plan: the document's plan line" "plan: $HF_PLAN_REL" "$(printf '%s\n' "$HF_RS" | grep '^plan: ')"
expect_eq "RS8c tree: the checkout's physical path and the branch it has out" \
  "tree: $(cd "$HF_R" && pwd -P) (checked out: $(git -C "$HF_R" symbolic-ref --short HEAD))" "$(printf '%s\n' "$HF_RS" | grep '^tree: ')"
HF_STEP_FILE="$(cd "$(dirname "$POKER")/.." && pwd -P)/skills/canonical-sdlc/steps/4.md"
expect_eq "RS9 step-file: the current step's file, in the plugin that runs" "step-file: $HF_STEP_FILE" \
  "$(printf '%s\n' "$HF_RS" | grep '^step-file: ')"
expect_true "RS9b …a file that exists" test -f "$HF_STEP_FILE"
expect_regex "RS11 it ticks: the tick's decision line, for this session" \
  "^poker-tick/v1\|at=[^|]*\|session=$SID\|decision=" "$(printf '%s\n' "$HF_RS" | grep '^poker-tick/v1|')"
HF_ORDER="$(hf_first "$HF_RS" "poker: bound " "poker: w-pred (" "task-list: " "settled: " "open: " "owned-by-user: " \
  "working branch: " "plan: " "tree: " "step-file: " "poker-tick/v1|")"
expect_eq "RS12 every step is present and in the ritual's order" "yes" \
  "$(printf '%s\n' "$HF_ORDER" | awk '{ ok = "yes"; for (i = 1; i <= NF; i++) { if ($i == "-" || (i > 1 && $i + 0 <= p)) ok = "no: field " i " of " $0; p = $i + 0 } print ok }')"
hf_resume_new_session
rm -f "$(marker_of "$HF_R")"
poke "$HF_R" resume "$HF_DOOR"

hf_world resume-task no
sed 's/^scale: wave$/scale: task/' "$HF_P" > "$HF_P.s" && mv "$HF_P.s" "$HF_P"
s42_snap "$HF_R" "$HF_P"
hf_poke "$HF_R" "$HF_C" handoff
expect_eq "RT0 precondition: the task-scale document is written" "0" "$RC"
hf_resume_new_session
poke "$HF_R" resume "$HF_DOOR"
expect_eq "RT1 resume on a task-scale run exits 0" "0" "$RC"
HF_RT_TERM="$OUT"; OUT="$(cat "$(hf_recap "$HF_RT_TERM")" 2>/dev/null)"
expect_contains "RT1b …it binds" "poker: bound " "$OUT"
expect_eq "RT4 …and nothing ticks: no Patrol, no tick (RS11's extractor)" "" "$(printf '%s\n' "$OUT" | grep '^poker-tick/v1|')"

poke "$HF_EU" resume "$HF_EU_F"
expect_eq "RN1 resume on a no-run document exits 0" "0" "$RC"
expect_contains "RN1b …saying there is no run to bind" "no run bound" "$OUT"
expect_contains "RN1c …and printing Next" '1. `bash scratch/time-keys.sh` after caching the closure' "$OUT"
expect_absent "RN1e …and no task list is offered" "task-list: " "$OUT"

mkdir -p "$HF_R/.bionic/docs/record/wave-01-fixture"
printf 'not a handoff\n/bionic:canonical-sdlc x.md\n' > "$HF_R/.bionic/docs/record/wave-01-fixture/plain.md"
poke "$HF_R" resume .bionic/docs/record/wave-01-fixture/plain.md
expect_eq "RX1 a file whose first line is not the kind line is refused, exit 2" "2" "$RC"
expect_contains "RX1b …naming the kind line it lacks" "bionic-handoff/v1" "$OUT"
expect_contains "RX1c …and the writer" "session-poker.sh handoff" "$OUT"
printf 'bionic-handoff/v1\nsitrep head: (none recorded)\nplan: .bionic/docs/plans/epic-99-fixture/gone.plan.md\nbranch: wave/01-fixture @ x\nstep: 4\nsafe to clear\n/bionic:canonical-sdlc .bionic/docs/record/wave-01-fixture/gone.md\n' \
  > "$HF_R/.bionic/docs/record/wave-01-fixture/gone.md"
hf_resume_new_session
poke "$HF_R" resume .bionic/docs/record/wave-01-fixture/gone.md
expect_eq "RX2 a file naming a plan that is missing is refused, exit 1" "1" "$RC"
expect_contains "RX2b …naming the missing plan" "gone.plan.md" "$OUT"
poke "$HF_R" resume .bionic/docs/record/wave-01-fixture/nowhere.md
expect_eq "RX3 no file at the path is refused, exit 2" "2" "$RC"
poke "$HF_R" resume
expect_eq "RX4 no path is the usage error" "2" "$RC"
HF_PAYLOAD="${BIONIC_SCRIPTS_DIR}/payload"
expect_eq "RX5 precondition: the listing reads the shipped commands and skills (the decision skill is found)" "1" \
  "$(ls "$HF_PAYLOAD/commands" "$HF_PAYLOAD/skills" 2>/dev/null | grep -c '^decision$')"
expect_eq "RX5b ls payload/commands payload/skills has no resume" "0" \
  "$(ls "$HF_PAYLOAD/commands" "$HF_PAYLOAD/skills" 2>/dev/null | grep -c resume)"

# fails-when: the resume line session start prints names its script or file with no directory, resume takes its project from the folder the shell stands in and not from the handoff's own path, or the skill page's handoff line names a command of its own.
hf_world resume-door no
hf_poke "$HF_R" "$HF_C" handoff
HF_SS="$( cd "$HF_R" && printf '{"session_id":"%s","cwd":"%s","source":"clear"}' "$SID" "$HF_R" \
  | env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_CLAUDE_HOME="$TMPROOT/hf-home" bash "$BIONIC_HOOKS_DIR/session-start.sh" 2>&1 )"
HF_SS_LINE="$(printf '%s\n' "$HF_SS" | grep '^bionic: resume with: ')"
expect_regex "RD1 session start prints one resume line, bash <hooks>/session-poker.sh resume <file>, both paths absolute" \
  '^bionic: resume with: bash /[^ ]*/session-poker\.sh resume /[^ ]*\.md$' "$HF_SS_LINE"
HF_SS_CMD="${HF_SS_LINE#bionic: resume with: }"
hf_resume_new_session
HF_RD_OUT="$( cd / && env CLAUDE_CODE_SESSION_ID="$SID" bash -c "$HF_SS_CMD" 2>&1 )"; HF_RD_RC=$?
expect_eq "RD2 the line run as printed, from /, exits 0" "0" "$HF_RD_RC"
expect_contains "RD2b …and resumed the run (the recap line)" "recap: " "$HF_RD_OUT"
HF_SKILL_LINE="$(grep '^\*\*Handoff\.\*\*' "$BIONIC_HOOKS_DIR/../skills/canonical-sdlc/SKILL.md")"
expect_contains "RD3 the skill page's handoff line says to run the line session start printed" "line session start printed" "$HF_SKILL_LINE"
expect_absent "RD3b …and names no resume command of its own" "session-poker.sh resume" "$HF_SKILL_LINE"

section "§POINTER-AGREE: close-out and the verb name one handoff file; with no pointer the default is today's handoffs file"
# fails-when: close-out names another file than the one the verb writes.
hf_co() { ( cd "$HF_R" && bash "$BIONIC_HOOKS_DIR/../payload/scripts/close-out.sh" "$HF_P" "$1" 2>&1 ); }

pa_check_file() {  # -> the file close-out check says its closed form would be written to
  hf_co check | sed -n 's/^handoff: would write the closed form .* to \([^ ;]*\); the run.s log.*$/\1/p'
}
hf_world pointer-agree no
expect_eq "PA0 with no pointer, close-out check names today's handoffs file, the one the verb writes" "$HF_DOOR" "$(pa_check_file)"
poke "$HF_R" handoff
expect_eq "PA4 the verb exits 0" "0" "$RC"

# handoff_is_one: a regular file whose first line is the kind line. Two doors refuse a link in the same call (`no-link`);
# the resume verb and close-out refuse before they ask (`link-ok`). A handoff is asked beside every refusal.
# fails-when: the predicate takes a link, a directory, an empty file, a file with another first line or a missing path
# for a handoff, or refuses a handoff; or a door restates the kind-line test instead of asking.
PI_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib/handoff.sh"
PI_D="$(mktemp -d)"
printf 'bionic-handoff/v1\nHandoff · fixture\n\nSummary\n' > "$PI_D/doc.md"
printf 'bionic-handoff/v1' > "$PI_D/bare.md"
printf 'bionic-handoff/v1\r\nHandoff\n' > "$PI_D/crlf.md"
printf 'Handoff · fixture\nbionic-handoff/v1\n' > "$PI_D/second.md"
printf '# a note\n' > "$PI_D/note.md"
: > "$PI_D/empty.md"
mkdir "$PI_D/dir.md"
mkfifo "$PI_D/pipe.md"
( while :; do printf 'bionic-handoff/v1\n' > "$PI_D/pipe.md"; done ) 2>/dev/null &
PI_WRITER=$!
ln -s doc.md "$PI_D/link.md"
ln -s note.md "$PI_D/linknote.md"
pi_ask() {  # <file> [<mode>] -> yes when handoff_is_one says so, no when not
  ( . "$PI_LIB" >/dev/null 2>&1; if handoff_is_one "$@"; then echo yes; else echo no; fi )
}
expect_eq "PI0 precondition: the predicate is defined by the library" "yes" \
  "$( . "$PI_LIB" >/dev/null 2>&1; if declare -F handoff_is_one >/dev/null; then echo yes; else echo no; fi )"
for pi_mode in no-link link-ok; do
  expect_eq "PI1 $pi_mode: a handoff is one" "yes" "$(pi_ask "$PI_D/doc.md" $pi_mode)"
  expect_eq "PI2 $pi_mode: a handoff with no line end is one" "yes" "$(pi_ask "$PI_D/bare.md" $pi_mode)"
  expect_eq "PI3 $pi_mode: a first line with a carriage return is not the kind line" "no" "$(pi_ask "$PI_D/crlf.md" $pi_mode)"
  expect_eq "PI4 $pi_mode: the kind line on the second line is not one" "no" "$(pi_ask "$PI_D/second.md" $pi_mode)"
  expect_eq "PI5 $pi_mode: a file with another first line is not one" "no" "$(pi_ask "$PI_D/note.md" $pi_mode)"
  expect_eq "PI6 $pi_mode: an empty file is not one" "no" "$(pi_ask "$PI_D/empty.md" $pi_mode)"
  expect_eq "PI7 $pi_mode: a directory is not one" "no" "$(pi_ask "$PI_D/dir.md" $pi_mode)"
  expect_eq "PI7b $pi_mode: a named pipe that is fed a kind line is not one, and is not read" "no" "$(pi_ask "$PI_D/pipe.md" $pi_mode)"
  expect_eq "PI8 $pi_mode: a path to nothing is not one" "no" "$(pi_ask "$PI_D/none.md" $pi_mode)"
  expect_eq "PI9 $pi_mode: no path is not one" "no" "$(pi_ask "" $pi_mode)"
  expect_eq "PI10 $pi_mode: a link to a file that is no handoff is not one" "no" "$(pi_ask "$PI_D/linknote.md" $pi_mode)"
done
expect_eq "PI11 no-link: a link to a handoff is refused" "no" "$(pi_ask "$PI_D/link.md" no-link)"
expect_eq "PI12 link-ok: a link to a handoff is one" "yes" "$(pi_ask "$PI_D/link.md" link-ok)"
expect_eq "PI13 no mode says no-link: a link to a handoff is refused" "no" "$(pi_ask "$PI_D/link.md")"
kill "$PI_WRITER" 2>/dev/null || true
rm -rf "$PI_D"

PI_DOORS="$BIONIC_HOOKS_DIR/engage.sh $BIONIC_HOOKS_DIR/session-start.sh $BIONIC_HOOKS_DIR/poker/sitrep.sh $BIONIC_HOOKS_DIR/../payload/scripts/close-out.sh"
# shellcheck disable=SC2086
PI_TEXT="$(cat $PI_DOORS)"
expect_contains "PI14 the doors are read: the engage hook's file is in the text" "ENGAGE_FILE" "$PI_TEXT"
expect_contains "PI14b the doors are read: close-out's handoff file is in the text" "CO_HO_FILE" "$PI_TEXT"
expect_eq "PI15 no door compares a first line with the kind line" "0" \
  "$(printf '%s\n' "$PI_TEXT" | grep -c -E '=[ ]*"bionic-handoff/v1"' || true)"
expect_eq "PI16 four calls of the predicate, one at each door" "4" "$(printf '%s\n' "$PI_TEXT" | grep -c 'handoff_is_one "')"
expect_eq "PI17 two doors refuse a link" "2" "$(printf '%s\n' "$PI_TEXT" | grep -c 'handoff_is_one "[^"]*" no-link')"
expect_eq "PI18 two doors leave a link to their own refusal" "2" "$(printf '%s\n' "$PI_TEXT" | grep -c 'handoff_is_one "[^"]*" link-ok')"

section "§SUMMARY-STEP: a bound run's Summary ends on the step the run's log holds; a different step typed into its prose is refused and nothing is written"
hf_world sstep
hf_sstep() {  # <Doing text> -> a composed Summary with that Doing line, in the file hf-sstep.md
  printf 'Summary\n- Doing: %s\n- Learned: the closure is derived three times.\n- Open: none.\n- First: rerun the timing.\n' "$1" > "$TMPROOT/hf-sstep.md"
}
hf_sstep "finding out why the judge is slow."
hf_poke "$HF_R" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS1 a Summary naming no step is written: exit 0" "0" "$RC"
expect_eq "SS1b …and its Summary ends on the log's step, once" "- Step: 4|1" \
  "$(hf_sec "$HF_F" Summary | grep '^- Step: ')|$(hf_sec "$HF_F" Summary | grep -c '^- Step: ')"
expect_eq "SS1c …after the four labelled lines (the same Summary extractor)" "- Doing: finding out why the judge is slow." "$(hf_sec "$HF_F" Summary | sed -n 1p)"
hf_sstep "at Step 4, finding out why."
hf_poke "$HF_R" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS2 a Summary typing the log's own step is written: exit 0" "0" "$RC"
expect_eq "SS2b …with the one Step line the tool wrote" "1" "$(hf_sec "$HF_F" Summary | grep -c '^- Step: 4$')"
rm -f "$HF_F"
hf_sstep "at Step 3, finding out why."
hf_poke "$HF_R" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS3 a different step typed into the Summary is refused: exit 2" "2" "$RC"
expect_contains "SS3b …the refusal names the step typed and the step the log holds" "names step 3, and the run's log holds step 4" "$OUT"
expect_false "SS3c …and no file is written" test -e "$HF_F"
hf_sstep "waiting on step: 5, finding out why."
hf_poke "$HF_R" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS4 the colon form in lower case is refused too" "2|names step 5" "$RC|$(printf '%s' "$OUT" | grep -o 'names step 5')"
hf_sstep "step 4 is done and STEP 6 is next."
hf_poke "$HF_R" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS5 one right step beside a wrong one is refused" "2|names step 6" "$RC|$(printf '%s' "$OUT" | grep -o 'names step 6')"
printf 'Summary\n- Doing: finding out.\n\nFindings\n- Step 3 was approved — run.log\n' > "$TMPROOT/hf-sstep.md"
hf_poke "$HF_R" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS6 a step named in another section is not the Summary's: exit 0, the Finding kept" "0|1" \
  "$RC|$(hf_sec "$HF_F" Findings | grep -c 'Step 3 was approved')"
hf_sstep "at Step 3, finding out why."
HF_NOKEY=1 hf_poke "$HF_NR" "$TMPROOT/hf-sstep.md" handoff
expect_eq "SS7 with no run bound there is no log step: the same prose is written, and no Step line stands" "0|0" \
  "$RC|$(hf_sec "$HF_NR_F" Summary | grep -c '^- Step: ')"
expect_eq "SS7b …the Summary is there to read (SS7 read the same extractor)" "- Doing: at Step 3, finding out why." "$(hf_sec "$HF_NR_F" Summary | sed -n 1p)"

finish
