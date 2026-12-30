#!/bin/bash
# tests/pr-route.test.sh — the pull request route: `session-poker.sh release` against a bare remote and a stand-in host.
#   §CONSENT  release opens no prompt; a version the plan
#             does not name is refused before any network; with no approval, or one at an older head, it approves the
#             working head, pushes and opens the request; a run changed by hand releases and opens no ask.
#   §UNCONFIRMED with the approval at the head and a review question failing unwaived, publish exits 1 naming it before
#             any network; the person's waiver of it publishes.
#   §OPEN     with the approval at the head, the remote holds the working head, the stand-in's log one create against
#             the integration branch, the run's log the pull request; the local integration branch is unmoved; at that
#             head again nothing is pushed or opened; at a new approved head the branch is pushed and the request kept;
#             a request already open for the branch that the log does not hold is adopted, and none is opened.
#   §FOLLOW-UP once the host says the recorded request merged, publish at a later head opens a new one and records it;
#             a state the host cannot say pushes nothing.
#   §BODY     the request opens titled by the summary's first line, its body the summary's three
#             written sections then the four `pr-facts` prints, each count the reader's; a summary with an empty
#             section, or a count the facts do not state, is refused before the push.
#             The Testing line states the follower's result at the release head and the files its log counts, or the run
#             that stands for it with the landings since, or that none has a result; Review and the entry name each bad
#             result the person released over with their reason; an older commit's run is not the
#             release's. A decision record whose header states no status shows the one its body states.
#   §CAUSES   pr-facts' Testing states the tasks landed, then the planned, the now and each added task under its five
#             causes, and lists each own task with its cause; release-note's block states the same line and tasks.
#   §TEMPLATE with `pr-template:` naming a template, the body is its headings in order, read outside fences, or from
#             the first fenced block that holds one, the path read from the person's home under `~/`; the tool fills
#             its Proof from the facts, as rows when it shows a table; a summary heading outside its set, a Proof
#             written by hand, or a template that cannot be read or holds no heading is refused before the push. A
#             template with no Proof ends the body with Known limits, each carried finding's sentence, when one is.
#   §TITLE    the title is the summary's first line `# <title>`, the plan's heading nowhere; a summary with none, an
#             empty one or one over 72 characters is refused before the push, a 72-character one with a two-byte
#             character opened.
#   §DRAFT    with no setting the request opens ready for review; with `pr-draft: true` it opens as a draft and publish
#             says marking it ready is the person's; a value neither true nor false is refused before the push.
#   §STATED   a carried finding's stated sentence is the body's known limit word for word: a bullet of Known limits
#             with no template, a `| Known limits | <sentence> |` row of a template's Proof table.
#   §FAIL     with the remote unreachable, and with the stand-in exiting 1, publish exits non-zero and prints the cause,
#             an ask waits on the person, the log holds no pull request and the sitrep does not read delivered.
#   §ACCOUNT  with `host-account:` naming an account, the stand-in is asked its token once before any write, every
#             other call it logs carries that token, and the push's credential is it over an inherited helper, in no
#             argument; a token it cannot give, or an origin that is not https, refuses before the push.
#   §CORRECTION past the release approval, a change to lines of this release's entry alone, recorded by `correction`,
#             is released with no new approval; a later change to the file is approved by release anew; an older
#             entry's line, code or the manifest is refused by name.
#   §STATE    `reader <plan> pr` answers nothing before the publish and the request after it; the stand-in answers a
#             request's state, merges by a merge commit and by a squash, and closes, each on the bare remote alone.
#   §SEEN     lib/line.sh `line_merge_seen`, the one reader of the merge: unmerged while the request is open, merged
#             once the fetched remote holds the head or the host's merge commit (a squash), closed when the host says
#             so, with the person's ask kept under --fetch alone; the local integration branch never moves.
#   §OPEN-ONLY with the request open and unmerged, close-out holds and lands nothing; check reads a merge commit and a
#             squash on origin/main after its own fetch; a request closed unmerged holds the run with the ask open.
#   §BY-HAND  release --by-hand declares a request opened by hand, over every refusal of release's.
#   §REVIEWS-FIRST release writes the entry's reviews, then approves and opens; by hand it says the command that does.
#   §GATE     step 8's gate owes the merge while a landing stands over a merge the remote does not hold.
#   §WAIT     the watcher's pass over an open request fetches and stays quiet, wakes on the merge, and rests with no
#             fetch once the request is closed unmerged and the person's ask is open.
#   §MERGE-NAMED the pass that sees the merge names it and the command that closes the run, on every pass, and closes
#             nothing; the command run by hand closes the run at the merge.
#   §STRAY    the whole run a world's tick started detached is ended before the worlds go: none is alive at the end.
#   §ANCHOR   any anchor is adopted; a line of no shape is refused.
# Fixture fidelity: each case copies one door fixture (tests/lib/door.sh), built once with its remote and host, whose plan header names `integration-branch: main`; a case that starts from a published request copies one published once a suite (`prr_sent`); the remote is a bare repository (`rh_remote`), the host the stand-in gh (`rh_host`), the only gh on the PATH; nothing reaches a real remote or host.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/fixed-reading.sh"
. "$(dirname "$0")/lib/wait.sh"
. "$(dirname "$0")/pr-route.prelude.sh"

prr_put() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && . "$1/line.sh" && "${@:2}"' _ "$PRR_LIB" "$1" "$P" "${@:2}"; }   # <writer> <field>=<value>…
prr_capture() {  # -> the stand-in keeps the title and the body its create is handed, in gh.title and gh.body
  mv "$HD/bin/gh" "$HD/bin/gh.real" && printf '%s\n' '#!/bin/bash' 'me="$(cd "$(dirname "$0")" && pwd -P)"; a=("$@")' \
    'for i in "${!a[@]}"; do case "${a[i]}" in --title) printf "%s\n" "${a[i+1]}" > "$me/gh.title" ;; --body) printf "%s\n" "${a[i+1]}" > "$me/gh.body" ;; esac; done' \
    'exec "$me/gh.real" "$@"' > "$HD/bin/gh" && chmod +x "$HD/bin/gh"
}
prr_deferred() {  # <head> <sentence> [<base>] -> a passing review of <base>..<head> whose one S3 on finding is deferred, <sentence> its stated sentence
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: whole\nfindings: 1\nfinding: 1 S3 on lib/x.sh:1 t\nsentence: 1 the cap\n' \
    "$(printf '%.10s' "${3:-$1}")" "${1:0:10}" > "$R/.bionic/docs/record/wave-x/critic.md"
  prr_put proof_event kind=review "head=$1" evidence=record/wave-x/critic.md question=adversarial reader=r result=pass scope=whole
  prr_put proof_finding_event ref=record/wave-x/critic.md#1 severity=S3 reach=on to=deferred title=t "stated=$2"
}
prr_ran() {  # <head> <the Gating line> -> the log of the follower's run at <head> (`rh_prove`) closing on that line
  local l="$R/.bionic/docs/record/wave-x/follow-$1.log"
  sed "s/^Gating: .*/$2/" "$l" > "$l.n" && mv "$l.n" "$l"
}
prr_over() {  # <head> <the person's reason> -> <head>'s whole run red in place of its green, and released over: the decision that showed it and what the yes writes
  local log="record/wave-x/follow-$1.log"
  awk '!/[|]ev=follow[|]/ && !/[|]kind=regression[|]/' "$L" > "$L.n" && cat "$L.n" > "$L" && rm "$L.n" && seal_fixture "$P" "$L"
  printf 'head=%s dirty=0\nGating: 2 passed, 1 failed\nFailed:\n    - c.test.sh\nrc=1\n' "$1" > "$R/.bionic/docs/$log"
  prr_put line_event follow "head=$1" result=red "log=$log" red=c.test.sh
  prr_put proof_decision_event d=D7 verb=put "over1=whole the whole run is red at ${1:0:8} on c.test.sh" "over2=review:structure the structure review found: a cap"
  prr_put proof_waiver_event ground=whole "head=$1" by=fixture "why=$2" via=D7
}
bd_part() { awk -v h="## $1" '$0 == h { on = 1; next } /^## / { on = 0 } on && /^- /' "$HD/bin/gh.body"; }   # <heading> -> its bullets
tp_world() {  # <case> <the path the setting names> -> the case with its create captured, its facts planted, approved
  prr_case "$1"; prr_capture
  TP_H="$(prr_head)"; prr_approve "$TP_H"
  prr_ran "$TP_H" 'Gating: 2 passed, 0 failed'
  : > "$R/.bionic/docs/record/wave-x/critic.md"
  prr_put proof_event kind=review "head=$TP_H" evidence=record/wave-x/critic.md question=adversarial reader=r result=pass scope=whole
  printf 'pr-template: %s\n' "$2" >> "$R/.bionic/config.yaml"
  TP_S="$R/.bionic/docs/record/wave-x/pr-summary.md"
}
tp_sec() { awk -v h="## $1" '$0 == h { on = 1; next } /^## / { on = 0 } on && NF' "$HD/bin/gh.body"; }   # <heading> -> its lines in the body
prr_refused() {  # <id> <what> <the words the refusal names> -> exit 2 naming them, nothing pushed, the host never called
  expect_eq "$1 $2: exit 2 naming it, no push, no host call" "2|yes|main|" \
    "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF -- "$3" && echo yes)|$(prr_remote_heads)|$(prr_gh_log)"
}
# The machine read as full: a pass asks no WIDTH, and the run a world's tick starts detached waits at the gate for §STRAY.
FULL=(BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192 BIONIC_PROBE_USED_PCT=99 BIONIC_PROBE_FREE_PCT=1 BIONIC_PROBE_FREE_MB=81
  BIONIC_PROBE_BUSY_CORES=64 BIONIC_PROBE_BUSY_CORES_5M=64 BIONIC_PROBE_LOAD_1M=64)

section "§CONSENT: release opens no prompt, and approves the working head itself"
# fails-when: release asks by the prompt, or is no longer the lead's alone; release goes ahead on a version
# the plan does not name; or it needs an approval written before it, or keeps one at a head the working head moved past
# with code; or it holds a run changed by hand.
prr_case consent-none
# fails-when: a relocation's rekey writes the log onto its own name and then removes it, so the world's run is empty.
expect_eq "RK-1 a relocated world holds its run's log, line for line" "$(wc -l < "$(run_log "$PRR_SET/project/$DOOR_PLAN_REL")")" "$(wc -l < "$L")"
CN_ASK() { bash -c '. "$1/loader.sh" && . "$1/acts.sh"; acts_ask "$2"; printf "%s|%s" "$?" "$ACTS_LEAD"' _ "$PRR_LIB" "$1"; }
expect_eq "CN-9 release opens no prompt and is the lead's alone, and the merge it leads to asks" "1|session-poker.sh release;0|" \
  "$(CN_ASK "bash $DOOR_POKER release $DOOR_VERSION");$(CN_ASK 'gh pr merge 5')"
expect_eq "CN-0 precondition: the bare remote holds main alone, the plan names the integration branch, no approval stands" \
  "main|main|1" "$(prr_remote_heads)|$(bash "$PRR_READER" "$P" header integration-branch | sed 's/^integration-branch=//')|$(bash "$PRR_READER" "$P" approved release; echo $?)"
door_run "$R" env PATH="$RH_GHPATH" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$DOOR_POKER" release 9.9.9
expect_eq "CN-1 release of a version the plan does not name exits 1, refused, naming the plan's" "1|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF "release: is $DOOR_VERSION" && echo yes)"
expect_eq "CN-2 …the bare remote holds main and no working branch, the stand-in's log is empty, the run's log holds no request and no approval" \
  "main||0|1" "$(prr_remote_heads)|$(prr_gh_log)|$(prr_pr_events)|$(bash "$PRR_READER" "$P" approved release >/dev/null; echo $?)"

prr_case consent-stale
PRR_OLD="$(prr_head)"; prr_approve "$PRR_OLD"; prr_code; rh_prove "$P" "$(prr_head)"; prr_read "$(prr_head)"
expect_eq "CN-3 precondition: the approval names the old head and the working head moved past it with code" "$PRR_OLD|yes" \
  "$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approved_head "$2" release' _ "$PRR_LIB" "$P")|$([ "$(prr_head)" != "$PRR_OLD" ] && echo yes)"
prr_publish
expect_eq "CN-4 with the approval at an older head release exits 0, approving the working head" "0|$(prr_head)" \
  "$DOOR_RC|$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approved_head "$2" release' _ "$PRR_LIB" "$P")"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "CN-5 …the bare remote holds the working head, the stand-in one create, the run's log the request" \
  "$(prr_head)|1|1" "$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(prr_gh_log | /usr/bin/grep -c '^pr create')|$(prr_pr_events)"

prr_case consent-changed
CN_H="$(prr_head)"; prr_approve "$CN_H"; seal_fixture "$P" "$L"
printf 'run/v1|ev=hand|what=note|why=by hand|at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$L"
expect_eq "CN-6 precondition: the log holds the hand line, and the person approved the working head" \
  "1|$CN_H" \
  "$(/usr/bin/grep -c 'why=by hand|' "$L")|$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approved_head "$2" release' _ "$PRR_LIB" "$P")"
prr_publish
expect_eq "CN-7 with the run changed by hand publish exits 0, the bare remote holding the working head" "0|$CN_H" \
  "$DOOR_RC|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "CN-8 …the run's log holds the request, and no ask was opened" "1|0" \
  "$(prr_pr_events)|$(/usr/bin/grep -c '^run/v1|ev=ask|' "$L" | tr -d ' ')"

section "§UNCONFIRMED: publish asks the judge, and a review question failing unwaived holds the request before any network"
# fails-when: publish reads only the approved head, so with a question whose fixes landed and no reading has passed over
# them it pushes or opens the request; or the person's waiver of that question still holds it.
prr_case unconfirmed
UC_C="$(prr_head)"; UC_EV=record/wave-x/critic-adversarial.md
fr_record "$(git -C "$R" rev-parse --short=10 "$UC_C~1")" "${UC_C:0:10}" adversarial fail piece 1 > "$R/.bionic/docs/$UC_EV"
prr_code; UC_F="$(prr_head)"
awk -v row="$(fr_row T7 payload/scripts/lib/english.sh)" '{ print } index($0, "| T2 | ") == 1 { print row }' "$P" > "$P.n" && mv "$P.n" "$P"
{ fr_proof "$UC_C" "$UC_EV" adversarial fail piece 2026-11-02T00:02:00Z; fr_born T7 "$UC_EV#1" 2026-11-02T00:03:00Z
  fr_landed T7 "$UC_F" 04; } >> "$L"
seal_fixture "$P" "$L"; prr_approve "$UC_F"
uc_judge() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && facts_reviews "$2" "$3"' _ "$PRR_LIB" "$P" "$UC_F" 2>/dev/null | awk -F'\t' '$1 == "adversarial" { print $3 "|" $5 }'; }
expect_eq "UC-0 precondition: the release approved at the head, the fix landed there and no reading after it: the judge reads adversarial failing, unconfirmed" \
  "$UC_F|failing|unconfirmed" "$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approved_head "$2" release' _ "$PRR_LIB" "$P")|$(uc_judge)"
prr_publish
expect_eq "UC-1 AC-3.5 publish exits 1, refused, naming the question and why it holds" "1|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q 'REFUSED — the review question adversarial (each finding is fixed or waived, and no reading has passed since)' && echo yes)"
[ "$DOOR_RC" = 1 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_contains "UC-1b …and the act it waits on, no waiver" "the confirming read of adversarial. Next: dispatch its confirming read" "$DOOR_OUT"
expect_eq "UC-2 …before any network: the bare remote holds main alone, the stand-in's log is empty, the run's log holds no request" \
  "main||0" "$(prr_remote_heads)|$(prr_gh_log)|$(prr_pr_events)"
{ for u in 1 2 3; do fr_diagnosis "D-$u" adversarial 1793577900 2026-11-02T00:05:00Z; done
  fr_proof "$UC_F" "${UC_EV%.md}-2.md" adversarial fail piece 2026-11-02T00:06:00Z
  fr_call "${UC_EV%.md}-2.md#1" fix orchestrator 2026-11-02T00:07:00Z; } >> "$L"
cp "$R/.bionic/docs/$UC_EV" "$R/.bionic/docs/${UC_EV%.md}-2.md"; seal_fixture "$P" "$L"; prr_publish
expect_contains "UC-2b its passes spent: the decision that rules it is named" "No work of yours passes adversarial: release over it by a decision" "$DOOR_OUT"
printf 'run/v1|ev=waiver|question=adversarial|head=%s|by=fixture|said=ship it|at=2026-11-02T00:05:00Z\n' "$UC_F" >> "$L"; seal_fixture "$P" "$L"
prr_publish
expect_eq "UC-3 the person's waiver of the question passes it: publish exits 0, the remote holds the working head and the run's log the request" \
  "0|$UC_F|1" "$DOOR_RC|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(prr_pr_events)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'

section "§OPEN: with the approval at the head, publish pushes, opens one request and records it, once a head"
# fails-when: the remote lacks the working head, the stand-in holds no create or two, the create names another base or
# head, the run's log holds no published event of part pr with its address, branch, head and base, the local main moves,
# a second publish at one head pushes or opens anything, a new approved head opens a second request, or the merge
# printed names no commit or another.
prr_case open
OP_H="$(prr_head)"; OP_MAIN="$(git -C "$R" rev-parse --verify -q refs/heads/main)"; prr_approve "$OP_H"
expect_eq "OP-0 precondition: the log of the run publish is asked of is one file in the home" one "$(prr_copy)"
prr_publish
expect_eq "OP-1 publish exits 0 and names the request's address" "0|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF "$PRR_URL1" && echo yes)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "OP-2 the bare remote holds the working branch at the working head" "$OP_H" \
  "$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")"
expect_eq "OP-3 the stand-in's log holds one create, against main from the working branch" "1|1" \
  "$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')|$(prr_gh_log | /usr/bin/grep -c "^pr create --base main --head $DOOR_BRANCH " | tr -d ' ')"
expect_eq "OP-3b …and with no account named, no token asked of it" "0" "$(prr_gh_log | /usr/bin/grep -c '^auth token' | tr -d ' ')"
expect_contains "OP-4 the run's log holds the request as a published event of its own part" \
  "|ev=published|part=pr|url=$PRR_URL1|branch=$DOOR_BRANCH|commit=$OP_H|base=main|by=publish|use=toolu_typed" "$(log_untag < "$L")"
expect_eq "OP-5 the local integration branch points where it did before the route" "$OP_MAIN" \
  "$(git -C "$R" rev-parse --verify -q refs/heads/main)"
git -C "$R" remote set-url origin "$WORLD_ROOT/nowhere.git"
prr_publish
expect_eq "OP-6 at the same head again publish exits 0 and says nothing was made" "0|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q 'nothing was pushed or opened' && echo yes)"
expect_eq "OP-6b …no second create, no second event" "1|1" \
  "$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')|$(prr_pr_events)"
op_held() {  # -> the commit the gate reads the printed merge as held to
  bash -c '. "$1/loader.sh" && . "$1/acts.sh"; acts_ask "$2"; printf "%s|%s" "$?" "${ACTS_ASKS##*"$ACTS_TAB"}"' _ "$PRR_LIB" \
    "$(printf '%s\n' "$DOOR_OUT" | sed -n 's/^poker: To merge it.*: \(gh pr merge .*\)/\1/p')"
}
OP_HELD="$(op_held)"
git -C "$R" remote set-url origin "$B"
prr_code; OP_H2="$(prr_head)"; prr_approve "$OP_H2"
prr_publish
expect_eq "OP-7 at a new approved head publish exits 0, the remote holds the new head, the request is kept: no second create" \
  "0|$OP_H2|1" "$DOOR_RC|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')"
expect_contains "OP-7b …and the run's log holds the request at the new head, the same address" \
  "|ev=published|part=pr|url=$PRR_URL1|branch=$DOOR_BRANCH|commit=$OP_H2|base=main|by=publish|use=toolu_typed" "$(tail -1 "$L" | log_untag)"
expect_eq "OP-7c …and each print gives the merge of the head released, in the form the gate reads as naming it" "0|$OP_H 0|$OP_H2" "$OP_HELD $(op_held)"

# fails-when: publish opens a second request beside one that is open, adopts a closed one, or pushes and records none.
# FIXTURE FIDELITY: §OPEN's case with the person's requests made through the stand-in first: one closed, then one open, each
# from the working branch against main, as `gh pr create` by hand leaves them.
prr_case adopt
AD_H="$(prr_head)"; prr_approve "$AD_H"
prr_gh pr create --base main --head "$DOOR_BRANCH" --title by-hand --body - >/dev/null
prr_gh pr close 1 >/dev/null
prr_gh pr create --base main --head "$DOOR_BRANCH" --title by-hand --body - >/dev/null
AD_URL="https://example.invalid/pull/2"
expect_eq "OP-ADOPT-0 precondition: the stand-in holds the person's two creates, one closed, the run's log no request" "2|0" \
  "$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')|$(prr_pr_events)"
prr_publish
expect_eq "OP-ADOPT-1 publish exits 0 and names the open request it adopted" "0|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF "the pull request $AD_URL carries it" && echo yes)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "OP-ADOPT-2 …it opens none: the stand-in holds the person's two creates alone" "2" \
  "$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')"
expect_eq "OP-ADOPT-3 the bare remote holds the working branch at the working head" "$AD_H" \
  "$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")"
expect_contains "OP-ADOPT-4 the run's log holds the adopted request as its published event" \
  "|ev=published|part=pr|url=$AD_URL|branch=$DOOR_BRANCH|commit=$AD_H|base=main|by=publish|use=toolu_typed" "$(log_untag < "$L")"

section "§FOLLOW-UP: a request the host says merged takes no later head, so publish opens a new one (AC-16.2)"
# fails-when: publish carries a later head on the merged request's address, asks the host nothing, records no new
# request, or pushes when the host cannot say the state.
prr_sent followup
FU_URL2="https://example.invalid/pull/2"
prr_gh pr merge 1 --merge
prr_code; FU_H="$(prr_head)"; prr_approve "$FU_H"
prr_publish
expect_eq "FU-1 AC-16.2 the request merged, publish at a new approved head exits 0 and the stand-in holds a second create" "0|2" \
  "$DOOR_RC|$(prr_gh_log | /usr/bin/grep -c '^pr create --base main ' | tr -d ' ')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "FU-1b …having asked the host the state of the recorded request" "1" \
  "$(prr_gh_log | /usr/bin/grep -c "^pr view $PRR_URL1 --json state" | tr -d ' ')"
expect_contains "FU-2 …the run's log holds the new request at the new head" \
  "|ev=published|part=pr|url=$FU_URL2|branch=$DOOR_BRANCH|commit=$FU_H|base=main|by=publish|use=toolu_typed" "$(tail -1 "$L" | log_untag)"
expect_eq "FU-2b …the remote holds the new head, and the reader's request is the new one" "$FU_H|$FU_URL2" \
  "$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')"
prr_code; FU_H2="$(prr_head)"; prr_approve "$FU_H2"
printf 'HTTP 502: the host is down\n' > "$HD/bin/gh.fail"
prr_publish
rm -f "$HD/bin/gh.fail"
expect_eq "FU-3 the host unable to say the state: publish exits 4 naming the cause, nothing is pushed or recorded" "4|yes|$FU_H|2" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF 'HTTP 502: the host is down' && echo yes)|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(prr_pr_events)"
prr_publish
expect_eq "FU-4 the second request open, publish at the new head keeps it: no third create, the new head at its address" "0|2|$FU_H2|$FU_URL2" \
  "$DOOR_RC|$(prr_gh_log | /usr/bin/grep -c '^pr create --base main ' | tr -d ' ')|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(bash "$PRR_READER" "$P" pr | sed -n 's/^url=//p')"

section "§BODY: the request is titled and its body is seven headings, the facts printed and the summary checked (AC-20.1, AC-20.2)"
# fails-when: the body is commit subjects, a heading is missing or out of order, the title is not the summary's first
# line or the body carries it, a count under Testing, Review, Known limits or Decision records differs from the
# reader's, or a summary with an empty section or a count the facts do not state is opened.
prr_case body; prr_capture
BD_H="$(prr_head)"; prr_approve "$BD_H"
prr_ran "$BD_H" 'Gating: 3 passed, 0 failed'
prr_put proof_event kind=task "head=$BD_H" evidence=record/wave-x/T1.md ac=AC-1.1 rc=0
prr_deferred "$BD_H" 'The cap is not measured.'
mkdir -p "$R/.bionic/docs/adrs/epic-x"
printf -- '---\nwave: wave-x\nstatus: accepted\n---\n# ADR-001 — the run'"'"'s own\n' > "$R/.bionic/docs/adrs/epic-x/adr-001-own.md"
printf -- '---\nwave: wave-y\nstatus: accepted\n---\n# ADR-002 — another run'"'"'s\n' > "$R/.bionic/docs/adrs/epic-x/adr-002-other.md"
printf -- '---\nwave: wave-x\n---\n# ADR-003 — a status heading\n\n## Status\n\nAccepted (Step 7), ratified at the close.\n\n## Context\n\nStatus: not this one.\n' \
  > "$R/.bionic/docs/adrs/epic-x/adr-003-heading.md"
printf -- '---\nwave: wave-x\n---\n# ADR-004 — a bold status line\n\n**Status:** Proposed, 2026-12-01.\n' > "$R/.bionic/docs/adrs/epic-x/adr-004-bold.md"
printf -- '---\nwave: wave-x\n---\n# ADR-005 — a plain status line\n\nStatus: SUPERSEDED by a later record (its own run).\n' > "$R/.bionic/docs/adrs/epic-x/adr-005-plain.md"
printf -- '---\nwave: wave-x\n---\n# ADR-006 — none stated\n\nThe text names no state.\n' > "$R/.bionic/docs/adrs/epic-x/adr-006-none.md"
# A template file on disk that no setting names is not read.
mkdir -p "$R/.github" && printf '## Problem\n\n## Proof\n' > "$R/.github/pull_request_template.md"
BD_RV="$(bash "$PRR_READER" "$P" reviews | /usr/bin/grep -c . | tr -d ' ')"
expect_eq "BD-0 precondition: the reader holds the head's green whole run, four reviews and AC-1.1 discharged" \
  "0|4|state=discharged" "$(bash "$PRR_READER" "$P" green "$BD_H"; echo $?)|$BD_RV|$(bash "$PRR_READER" "$P" cell AC-1.1 | head -1)"
door_run "$R" bash "$DOOR_POKER" pr-facts; BD_FACTS="$DOOR_OUT"
expect_eq "BD-1 pr-facts exits 0 and prints the four fact sections, in order" "0|Testing|Review|Known limits|Decision records" \
  "$DOOR_RC|$(printf '%s\n' "$BD_FACTS" | sed -n 's/^## //p' | paste -sd'|' -)"
prr_publish
expect_eq "BD-2 publish exits 0, its request titled by the summary's first line, which the body does not carry" \
  "0|$PRR_TITLE|0" "$DOOR_RC|$(cat "$HD/bin/gh.title" 2>/dev/null)|$(/usr/bin/grep -c '^# ' "$HD/bin/gh.body" | tr -d ' ')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "BD-3 …its body the seven headings in order, no commit subject in it, and its tail what pr-facts printed" \
  "Summary|What changed|Upgrade notes|Testing|Review|Known limits|Decision records|0|yes" \
  "$(sed -n 's/^## //p' "$HD/bin/gh.body" | paste -sd'|' -)|$(/usr/bin/grep -c "the row's work" "$HD/bin/gh.body" | tr -d ' ')|$([ -n "$BD_FACTS" ] && [ "$(sed -n '/^## Testing$/,$p' "$HD/bin/gh.body")" = "$BD_FACTS" ] && echo yes)"
expect_eq "BD-4 …Testing names the 3 files the whole run's log counts and the reader's criteria, Review the newest reading of each question" \
  "yes|yes|adversarial evidence structure" "$(bd_part Testing | /usr/bin/grep -q 'it passed, 3 of 3 test files green\.$' && echo yes)|$(bd_part Testing | /usr/bin/grep -qx -- '- 1 of 1 criteria met, 0 waived.' && echo yes)|$(bd_part Review | sed -n 's/^- \([a-z]*\): pass.*/\1/p' | sort | paste -sd' ' -)"
expect_eq "BD-5 …Known limits the deferral's sentence, Decision records the run's one ADR and not another run's" \
  "- The cap is not measured.|1|0" "$(bd_part 'Known limits')|$(bd_part 'Decision records' | /usr/bin/grep -c 'ADR-001' | tr -d ' ')|$(bd_part 'Decision records' | /usr/bin/grep -c 'ADR-002' | tr -d ' ')"
expect_eq "BD-5b …a record with no status in its header shows the one its body states, by heading, bold line or plain line; one stating none says so" \
  "- ADR-001 · accepted · the run's own|- ADR-003 · Accepted · a status heading|- ADR-004 · Proposed · a bold status line|- ADR-005 · SUPERSEDED by a later record · a plain status line|- ADR-006 · (no status) · none stated" \
  "$(bd_part 'Decision records' | paste -sd'|' -)"
BD_TASKS="$(bd_part Testing | /usr/bin/grep -E '^- [0-9]+ of [0-9]+ tasks landed; ')"
expect_eq "BD-4b AC-25.1 …Testing names the tasks landed of the plan's rows, the planned and the added, then the full runs and the calls" \
  "- 0 of $(/usr/bin/grep -c '^| T[0-9]' "$P" | tr -d ' ') tasks landed; $(/usr/bin/grep -c '^| T[0-9]' "$P" | tr -d ' ') planned, $(/usr/bin/grep -c '^| T[0-9]' "$P" | tr -d ' ') now; added: 0 for a review finding, 0 for a red whole run, 0 for a break a merge let through, 0 for a design change the person ruled, 0 on the orchestrator's own call.|- 1 full run.|- The orchestrator's calls: none." \
  "$BD_TASKS|$(bd_part Testing | /usr/bin/grep -E '^- [0-9]+ full runs?\.$')|$(bd_part Testing | /usr/bin/grep "^- The orchestrator's calls")"
prr_case body-true; BT_S="$R/.bionic/docs/record/wave-x/pr-summary.md"; prr_capture; prr_approve "$(prr_head)"
prr_put proof_waiver_event ac=AC-1.1 by=fixture "said=I waive AC-1.1"
BT_N="$(/usr/bin/grep -c '^| T[0-9]' "$P" | tr -d ' ')"
printf '# One idea\n\n## Summary\n\nOf %s tasks, 0 of %s tasks landed; 0 of 1 criteria met.\n\n## What changed\n\n- x\n\n## Upgrade notes\n\nNone.\n' "$BT_N" "$BT_N" > "$BT_S"
prr_publish
expect_eq "BD-8 AC-28.3 a summary stating the run's true count of tasks landed and of criteria met is opened: exit 0, the line in the body" \
  "0|1" "$DOOR_RC|$(/usr/bin/grep -c "0 of $BT_N tasks landed; 0 of 1 criteria met" "$HD/bin/gh.body" 2>/dev/null | tr -d ' ')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "BD-9 AC-27.1 a waived criterion is counted apart from the met, never among them" \
  "- 0 of 1 criteria met, 1 waived.|0" "$(bd_part Testing | /usr/bin/grep 'criteria met')|$(bd_part Testing | /usr/bin/grep -c '1 of 1 criteria' | tr -d ' ')"
prr_case body-wrong; BW_S="$R/.bionic/docs/record/wave-x/pr-summary.md"; prr_approve "$(prr_head)"
printf '# One idea\n\n## Summary\n\nAll 137 of 137 suites green.\n\n## What changed\n\n- x\n\n## Upgrade notes\n\nNone.\n' > "$BW_S"
prr_publish
expect_eq "BD-6 a summary stating a count the facts do not is refused, naming it: exit 2, no push, no create, no request" \
  "2|yes|main||0" "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q '137 of 137' && echo yes)|$(prr_remote_heads)|$(prr_gh_log)|$(prr_pr_events)"
printf '# One idea\n\n## Summary\n\nThe change.\n\n## What changed\n\n## Upgrade notes\n\nNone.\n' > "$BW_S"
prr_publish
expect_eq "BD-7 a summary with an empty section is refused, naming it: exit 2, no push, no create, no request" \
  "2|yes|main||0" "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q 'What changed' && echo yes)|$(prr_remote_heads)|$(prr_gh_log)|$(prr_pr_events)"

prr_case body-head
bh_line() { door_run "$R" bash "$DOOR_POKER" pr-facts; printf '%s\n' "$DOOR_OUT" | sed -n '/^## Testing$/,/^## Review$/p' | /usr/bin/grep '^- The whole\|^- No whole' | head -1; }
bh_c() { printf '`%s`' "${1:0:12}"; }
BH_X="$(prr_head)"; prr_code; BH_F="$(prr_head)"; prr_approve "$BH_F"
prr_ran "$BH_F" 'Gating: 3 passed, 0 failed'
# A verdict line for each file, as an older release left them: the line's count is the run's log's, never theirs.
prr_put line_verdict_event row=regression "commit=$BH_F" suite=c.test.sh result=red kind=regression
expect_eq "BD-H1 the follower's green at the head: its commit and the files its log counts, not the verdict lines beside it" \
  "- The whole run at $(bh_c "$BH_F"): it passed, 3 of 3 test files green." "$(bh_line)"
printf 'a note\n' >> "$R/README.md"; git -C "$R" add -A; git -C "$R" commit --quiet -m "a prose note"
expect_eq "BD-H2 a prose landing past it: the same run, the landings since named" \
  "- The whole run at $(bh_c "$BH_F"), 1 landing since: it passed, 3 of 3 test files green." "$(bh_line)"
prr_code; BH_G="$(prr_head)"
expect_eq "BD-H3 a landing of code past it: no run has a result at the version, the older run not printed as its own" \
  "- No whole run of this version has a result." "$(bh_line)"
printf 'head=%s dirty=0\nGating: 2 passed, 1 failed\nFailed:\n    - c.test.sh\nrc=1\n' "$BH_G" > "$R/.bionic/docs/record/wave-x/follow-$BH_G.log"
prr_put line_event follow "head=$BH_G" result=red "log=record/wave-x/follow-$BH_G.log" red=c.test.sh
expect_eq "BD-H4 the follower's red there, which leaves no proof line: the run failed, and the files that passed of those run" \
  "- The whole run at $(bh_c "$BH_G"): it failed, 2 of 3 test files green." "$(bh_line)"
prr_code; BH_K="$(prr_head)"; rh_prove "$P" "$BH_K"; prr_ran "$BH_K" 'the tool prints no count'
expect_eq "BD-H5 a green whose log counts no files: its result, and no count" \
  "- The whole run at $(bh_c "$BH_K"): it passed, its log holds no count of files." "$(bh_line)"

# fails-when: a bad result the person released over is left out of the request, with a template or without, or of the entry the
# release writes; one is named with no reason; or a request with none released over holds the words (BD-3 reads the whole of one).
bo_case() {  # <name> -> a run at Step 8 whose entry stands and whose red whole run at its head, BO_H, the person released over
  prr_case8 "$1" && prr_capture && printf '# Changelog\n\n## %s — 2026-12-15\n\nThe work.\n' "$DOOR_VERSION" > "$R/CHANGELOG.md" && git -C "$R" commit --quiet -am "the entry" || return 1
  BO_H="$(prr_head)"; prr_owed; prr_over "$BO_H" "the fixture ships as it is"
}
bo_over() { /usr/bin/grep '^- Released over: '; }
bo_case body-over
prr_publish
expect_eq "BD-10 precondition: release opens the request over the red whole run" "0|1" "$DOOR_RC|$(prr_pr_events)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
BO_W="- Released over: the whole run is red at ${BO_H:0:8} on c.test.sh — the fixture ships as it is"
expect_eq "BD-10a the request's Review names the bad result and the person's reason, and Testing says that run failed" "$BO_W|1" \
  "$(bd_part Review | bo_over)|$(bd_part Testing | /usr/bin/grep -c 'it failed, 2 of 3 test files green\.$' | tr -d ' ')"
expect_eq "BD-11 …and the entry the release wrote on the branch it pushed names both too" "$BO_W" \
  "$(git -C "$B" show "refs/heads/$DOOR_BRANCH:CHANGELOG.md" | awk '/^### / { on = ($0 == "### The reviews") } on' | bo_over)"
prr_put proof_waiver_event ground=review:structure question=structure "head=$BO_H" by=fixture "why=the cap is known" via=D7
door_run "$R" bash "$DOOR_POKER" pr-facts
expect_eq "BD-12 a failed review released over is named beside it, each on its own line under Review" \
  "$BO_W|- Released over: the structure review found: a cap — the cap is known" \
  "$(printf '%s\n' "$DOOR_OUT" | sed -n '/^## Review$/,/^## Known limits$/p' | bo_over | paste -sd'|' -)"

section "§CAUSES: the pull request's facts and the release note state the tasks planned, the tasks now and each added task under its cause, and list each own task with its cause"
# fails-when: the line prints planned and added alone, a break a merge let through or a ruled row is counted as the
# orchestrator's own, the release note's line differs from the request's, or an own task with no cause is not listed.
prr_case causes
awk '{ print } /^\| T2 \|/ { for (i = 3; i <= 8; i++) printf "| T%d | 4 | build | added row %d | — | 10 | REQ-1 | payload/scripts/lib/english.sh | — |\n", i, i }' "$P" > "$P.n" && mv "$P.n" "$P"
printf '\n## T7 — added row 7\n\ncause: the reader drops a row · belongs: lib/x.sh\n' >> "$P"
cs_born() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && . "$1/units.sh" && units_born_event "$2" "${@:3}"' _ "$PRR_LIB" "$P" "$@"; }
cs_born T3 'review S2 on' record/wave-x/critic.md#1; cs_born T4 'regression c.test.sh' run@0123456789ab
cs_born T5 'regression d.test.sh' break@0123456789ab; cs_born T7 own; cs_born T8 own
prr_put proof_approval_event step3 by=fixture said=approved via=amend added=T6
door_run "$R" bash "$DOOR_POKER" pr-facts; CS_FACTS="$DOOR_OUT"; CS_RC="$DOOR_RC"
CS_LINE="2 planned, 8 now; added: 1 for a review finding, 1 for a red whole run, 1 for a break a merge let through, 1 for a design change the person ruled, 2 on the orchestrator's own call"
CS_T="$(printf '%s\n' "$CS_FACTS" | sed -n '/^## Testing$/,/^## Review$/p')"
expect_eq "CS-0 precondition: pr-facts exits 0 over the eight rows, and Testing holds one line of tasks landed" "0|1" \
  "$CS_RC|$(printf '%s\n' "$CS_T" | /usr/bin/grep -c 'tasks landed')"
expect_eq "CS-1 AC-16.4 Testing states the tasks landed, then the planned, the now and each added task under its cause" \
  "- 0 of 8 tasks landed; $CS_LINE." "$(printf '%s\n' "$CS_T" | /usr/bin/grep 'tasks landed')"
expect_eq "CS-2 AC-7.2 …and lists each own task with its cause, the one with none said so" \
  "- Own task T7 · the reader drops a row.|- Own task T8 · no cause recorded." "$(printf '%s\n' "$CS_T" | /usr/bin/grep '^- Own task' | paste -sd'|' -)"
door_run "$R" bash "$DOOR_POKER" release-note "$P"
expect_eq "CS-3 AC-16.4 the release note's block states the same line and the same own tasks" \
  "0|tasks: $CS_LINE|own: T7 · the reader drops a row|own: T8 · no cause recorded" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -e '^tasks: ' -e '^own: ' | paste -sd'|' -)"

section "§TEMPLATE: a template the project names sets the request's headings, and the tool fills its Proof from the facts (AC-26.1, AC-26.3)"
# fails-when: publish ignores `pr-template:` and opens the seven fixed sections; the headings are read from the wrong
# place (outside a fence when a fenced block holds the template, or never inside one); the Proof is left as the
# template's placeholder or holds a count the facts do not print; a summary heading outside the template's set, or a
# Proof the summary writes itself, is opened; a named template that cannot be read is passed over for the fixed shape.
# FIXTURE FIDELITY: §BODY's case, its whole run two green files at the head and a passing reading of each question. The three
# template shapes are SYNTHESIZED here: GitHub's (headings outside, no fence), one fenced block alone, and a guide whose own
# heading stands outside a fenced template, the shape of the person's own.
tp_facts() {  # -> the lines pr-facts prints under Testing and Review, then each of its Known limits led by `Known limits: `
  door_run "$R" bash "$DOOR_POKER" pr-facts
  printf '%s\n' "$DOOR_OUT" | awk '/^## (Testing|Review|Known limits)$/ { on = 1; kl = ($0 == "## Known limits"); next } /^## / { on = 0 }
    on && /^- / { if (kl) $0 = "- Known limits: " substr($0, 3); print }'
}
tp_heads() { sed -n 's/^## //p' "$HD/bin/gh.body" | paste -sd'|' -; }
tp_counts() { /usr/bin/grep -oE '[0-9]+ of [0-9]+' | sort -u | paste -sd' ' -; }

tp_world tpl-outside .github/pull_request_template.md
mkdir -p "$R/.github"
printf '<!-- Say what and why. -->\n\n## Problem\n\nWhat is broken.\n\n## Solution\n\nWhat mends it.\n\n## Proof\n\n- the command run, and its result\n' \
  > "$R/.github/pull_request_template.md"
printf '# One idea\n\n## Problem\n\nThe fixture broke.\n\n## Solution\n\nenglish.sh answers.\n' > "$TP_S"
TP_F="$(tp_facts)"
expect_eq "TP-0 precondition: the facts hold the whole run's line, 2 of 2 test files green, and the review's" "yes|yes" \
  "$(printf '%s\n' "$TP_F" | /usr/bin/grep -q '2 of 2 test files green' && echo yes)|$(printf '%s\n' "$TP_F" | /usr/bin/grep -q '^- adversarial: pass' && echo yes)"
prr_publish
expect_eq "TP-1 with a template of headings outside any fence publish exits 0, its body those headings in order" \
  "0|Problem|Solution|Proof" "$DOOR_RC|$(tp_heads)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "TP-2 …the summary's words under its two, the title its first line as with no template" \
  "The fixture broke.|english.sh answers.|One idea" \
  "$(tp_sec Problem)|$(tp_sec Solution)|$(cat "$HD/bin/gh.title" 2>/dev/null)"
expect_eq "TP-3 …the template showing lines under Proof, the Proof is the facts' lines of the run and the reviews, the placeholder gone" \
  "$TP_F|0" "$(tp_sec Proof)|$(/usr/bin/grep -c 'the command run' "$HD/bin/gh.body" | tr -d ' ')"

TP_T="$WORLD_ROOT/tpl-fenced/tpl/pr.md"; tp_world tpl-fenced "$TP_T"; mkdir -p "${TP_T%/*}"
printf '```markdown\n## Why\n\n<why>\n\n## Proof\n\n<the runs>\n```\n' > "$TP_T"
printf '# One idea\n\n## Why\n\nBecause.\n' > "$TP_S"
TP_F="$(tp_facts)"
prr_publish
expect_eq "TP-4 with the headings inside one fenced block alone, its body those headings, the fence and its placeholders not carried" \
  "0|Why|Proof|0|0" "$DOOR_RC|$(tp_heads)|$(/usr/bin/grep -c '^```' "$HD/bin/gh.body" | tr -d ' ')|$(/usr/bin/grep -c '<the runs>' "$HD/bin/gh.body" | tr -d ' ')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "TP-5 …the template showing no table under Proof, the facts' lines" "$TP_F" "$(tp_sec Proof)"

tp_world tpl-refused .github/pr.md
mkdir -p "$R/.github"; printf '## Why\n\n## Proof\n' > "$R/.github/pr.md"
printf '# One idea\n\n## Why\n\nBecause.\n\n## Summary\n\nx\n' > "$TP_S"
prr_publish; prr_refused TP-6 "a summary heading outside the template's set" "## Summary"
printf '# One idea\n\n## Why\n\nBecause.\n\n## Proof\n\n- all of it\n' > "$TP_S"
prr_publish; prr_refused TP-7 "a summary writing the Proof the tool fills" "## Proof"
printf '# One idea\n\n## Why\n\nBecause.\n' > "$TP_S"; rm -f "$R/.github/pr.md"
prr_publish; prr_refused TP-8 "a named template that cannot be read, not passed over for the fixed shape" ".github/pr.md"
printf 'No heading in it.\n' > "$R/.github/pr.md"
prr_publish; prr_refused TP-9 "a named template with no heading" ".github/pr.md"
printf '## Why\n\n## Proof\n' > "$R/.github/pr.md"
prr_publish
expect_eq "TP-10 …the template mended, publish exits 0 with its headings" "0|Why|Proof" "$DOOR_RC|$(tp_heads)"

tp_world tpl-noproof .github/pr.md
mkdir -p "$R/.github"; printf '## Why\n\n<why>\n' > "$R/.github/pr.md"
printf '# One idea\n\n## Why\n\nBecause.\n' > "$TP_S"
prr_publish
expect_eq "TP-15 a template with no Proof and nothing carried: exit 0, its one heading alone, no Known limits" "0|Why" "$DOOR_RC|$(tp_heads)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
prr_gh pr merge 1 --merge
prr_code; prr_deferred "$(prr_head)" 'The cap is not measured; a long run may stop.' "$TP_H"; prr_approve "$(prr_head)"
prr_publish
expect_eq "TP-16 …a finding carried: exit 0, Known limits last, holding its sentence word for word" \
  "0|Why|Known limits|- The cap is not measured; a long run may stop." "$DOOR_RC|$(tp_heads)|$(tp_sec 'Known limits')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'

tp_world tpl-over .github/pr.md; mkdir -p "$R/.github"; printf '## Why\n\n<why>\n' > "$R/.github/pr.md"
printf '# One idea\n\n## Why\n\nBecause.\n' > "$TP_S"; prr_over "$TP_H" "the fixture ships as it is"; prr_publish
expect_eq "TP-17 …a bad result released over: exit 0, a Review last that holds its line alone" \
  "0|Why|Review|- Released over: the whole run is red at ${TP_H:0:8} on c.test.sh — the fixture ships as it is" "$DOOR_RC|$(tp_heads)|$(tp_sec Review)"

tp_world tpl-guide '~/.claude/pr-template.md'
TP_HOME="${R%/project}/home"; mkdir -p "$TP_HOME/.claude"
cat > "$TP_HOME/.claude/pr-template.md" <<'TPL'
## How to write one

Keep it short; every heading below, in order.

```markdown
**<One sentence: what this does.>**

## Problem
<what is broken>

## Solution
<what is now true>

## Not here
- <what lives elsewhere>

## Proof
| Claim | How it was proven |
|---|---|
| <what is true> | <command or run, with its result> |
The end-to-end claim is always a row.

## Rollout
<only when one exists>
```

Rules: no history.
TPL
printf '# One idea\n\n**The fixture answers.**\n\n## Problem\n\nThe fixture broke.\n\n## Solution\n\nenglish.sh answers.\n\n## Not here\n\n- The host.\n' > "$TP_S"
TP_F="$(tp_facts)"
door_run "$R" env PATH="$RH_GHPATH" HOME="$TP_HOME" BIONIC_CLAUDE_HOME="$TP_HOME/.claude" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$DOOR_POKER" release "$DOOR_VERSION"
expect_eq "TP-11 a guide whose own heading stands outside its fenced template, named from the person's home: exit 0, the fenced headings in order, an unwritten one left out" \
  "0|Problem|Solution|Not here|Proof" "$DOOR_RC|$(tp_heads)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "TP-12 …the body opens on the summary's line before its first heading, as the template does" "**The fixture answers.**" \
  "$(head -1 "$HD/bin/gh.body")"
TP_P="$(tp_sec Proof)"
expect_eq "TP-13 …the template showing a table under Proof: its header, then a row for the whole run and one for the review" \
  "| Claim | How it was proven |@|---|---|@yes@yes" \
  "$(printf '%s\n' "$TP_P" | sed -n 1p)@$(printf '%s\n' "$TP_P" | sed -n 2p)@$(printf '%s\n' "$TP_P" | /usr/bin/grep -qxF "| Testing: The whole run at \`${TP_H:0:12}\` | it passed, 2 of 2 test files green |" && echo yes)@$(printf '%s\n' "$TP_P" | /usr/bin/grep -qxF '| Review: adversarial | pass by r, record/wave-x/critic.md |' && echo yes)"
expect_eq "TP-14 …one row for each fact line, every count in it one the facts print, no placeholder row and no guide text" \
  "$(( $(printf '%s\n' "$TP_F" | /usr/bin/grep -c .) + 2 ))|$(printf '%s\n' "$TP_F" | tp_counts)|0|0" \
  "$(printf '%s\n' "$TP_P" | /usr/bin/grep -c '^|')|$(printf '%s\n' "$TP_P" | tp_counts)|$(/usr/bin/grep -c '<what is true>' "$HD/bin/gh.body" | tr -d ' ')|$(/usr/bin/grep -c 'How to write one\|Rules: no history' "$HD/bin/gh.body" | tr -d ' ')"

section "§TITLE: the request's title is the summary's first line, and a missing or long one is refused before the push (AC-18.1)"
# fails-when: the plan's heading becomes the title; a summary with no title line, an empty one, or one of 73 characters
# is pushed or opened, or refused without the line to add; a title of 72 characters holding a character of more than one
# byte is refused, its bytes counted as characters.
prr_case title; prr_capture; prr_approve "$(prr_head)"
TT_S="$R/.bionic/docs/record/wave-x/pr-summary.md"
tt_sum() { printf '%s## Summary\n\nThe change.\n\n## What changed\n\n- x\n\n## Upgrade notes\n\nNone.\n' "$1" > "$TT_S"; }   # <title part>
TT_72="$(printf 'a%.0s' $(seq 1 35))—$(printf 'b%.0s' $(seq 1 36))"
expect_eq "TT-0 precondition: the long title is 72 characters and 74 bytes" "72|74" \
  "$(printf '%s' "$TT_72" | LC_ALL=C tr -d '\200-\277' | LC_ALL=C wc -c | tr -d ' ')|$(printf '%s' "$TT_72" | LC_ALL=C wc -c | tr -d ' ')"
tt_sum ""; prr_publish
prr_refused TT-1 "a summary with no title line, the line to add named" '# <the title>'
# One refusal arm in publish takes every fault pr_title names (TT-1 proves it pushes and calls nothing); the faults
# themselves are the function's rule, read from it alone.
tt_title() {  # <id> <what> <the words the refusal names> -> pr_title refuses the case's summary, naming them
  door_run "$R" bash -c '. "$1/root.sh" && . "$1/run.sh" && . "$1/reader.sh" && . "$2/poker/line.sh" && pr_title "$3"' \
    _ "$PRR_LIB" "$BIONIC_HOOKS_DIR" "$P"
  expect_eq "$1 $2: pr_title refuses it (rc 1), naming it" "1|yes" \
    "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF -- "$3" && echo yes)"
}
tt_sum $'# \n\n'; tt_title TT-2 "an empty title line" '# <the title>'
tt_sum "# ${TT_72}c"$'\n\n'; tt_title TT-3 "a title of 73 characters, its length named" '73 characters'
tt_sum "# $TT_72"$'\n\n'; prr_publish
expect_eq "TT-4 a title of 72 characters, one of them two bytes: publish exits 0, the request titled by it whole, the plan's heading nowhere" \
  "0|$TT_72|0" "$DOOR_RC|$(cat "$HD/bin/gh.title" 2>/dev/null)|$(/usr/bin/grep -c 'door fixture plan' "$HD/bin/gh.title" "$HD/bin/gh.body" | awk -F: '{ n += $NF } END { print n + 0 }')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'

section "§DRAFT: with pr-draft: true the request opens as a draft; with no setting it opens as it does today (AC-17.1, AC-17.2)"
# The stand-in's log holds each call's words as given, so a create's body spans lines and its --draft ends the last.
# fails-when: the setting is not read, so the request opens ready for review; a project that sets nothing gets a draft;
# publish does not say the draft waits on the person marking it ready; or a value neither true nor false is read as
# either rather than refused before the push.
prr_case draft
prr_approve "$(prr_head)"; prr_publish
DR_RC="$DOOR_RC"; prr_gh pr view 1 --json isDraft --jq .isDraft
expect_eq "DR-1 AC-17.2 no setting: publish exits 0, its one create asks no draft, and the host holds the request ready for review" \
  "0|1|0|false" "$DR_RC|$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')|$(prr_gh_log | /usr/bin/grep -c -- '--draft' | tr -d ' ')|$DOOR_OUT"
prr_gh pr merge 1 --merge
printf 'pr-draft: true\n' >> "$R/.bionic/config.yaml"
prr_code; DR_H="$(prr_head)"; prr_approve "$DR_H"
prr_publish; DR_OUT="$DOOR_OUT"; DR_RC="$DOOR_RC"
prr_gh pr view 2 --json isDraft --jq .isDraft
expect_eq "DR-2 AC-17.1 pr-draft: true: publish exits 0, its second create asks a draft, and the host holds it as one" \
  "0|2|1|true" "$DR_RC|$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')|$(prr_gh_log | /usr/bin/grep -c -- ' --draft$' | tr -d ' ')|$DOOR_OUT"
[ "$DR_RC" = 0 ] || printf '%s\n' "$DR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "DR-3 …publish says it is a draft, and that marking it ready is the person's: gh pr ready <address>" "yes" \
  "$(printf '%s\n' "$DR_OUT" | /usr/bin/grep -F 'https://example.invalid/pull/2' | /usr/bin/grep -F 'draft' | /usr/bin/grep -qF 'gh pr ready https://example.invalid/pull/2' && echo yes)"
awk '!/^pr-draft:/' "$R/.bionic/config.yaml" > "$R/c.n" && mv "$R/c.n" "$R/.bionic/config.yaml" && printf 'pr-draft: yes please\n' >> "$R/.bionic/config.yaml"
prr_code; prr_approve "$(prr_head)"
prr_publish
expect_eq "DR-4 a value neither true nor false is refused naming it: exit 2, the remote still at the request's head" \
  "2|yes|$DR_H" "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF 'pr-draft: yes please' && echo yes)|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")"

section "§STATED: the request gives each carried finding's stated sentence a row of its known limits, with a template and without (AC-15.2)"
# fails-when: a template's Proof leaves the Known limits out, or the sentence in either body is cut, split at its colon or
# reworded.
ST_SAID='A cap of 5: it is not measured, so a run can pass it.'
prr_case st-plain; prr_capture; ST_H="$(prr_head)"; prr_approve "$ST_H"; prr_deferred "$ST_H" "$ST_SAID"
prr_publish
expect_eq "STATED-1 with no template publish exits 0, its Known limits the stated sentence word for word" \
  "0|- $ST_SAID" "$DOOR_RC|$(bd_part 'Known limits')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
tp_world st-tpl .github/pr.md; prr_deferred "$TP_H" "$ST_SAID"
mkdir -p "$R/.github"; printf '## Why\n\n## Proof\n\n| Claim | How it was proven |\n|---|---|\n| <claim> | <proof> |\n' > "$R/.github/pr.md"
printf '# One idea\n\n## Why\n\nBecause.\n' > "$TP_S"
prr_publish
expect_eq "STATED-2 with a template whose Proof is a table publish exits 0, its Proof a Known limits row holding the sentence word for word beside the review's row" \
  "0|1|1" "$DOOR_RC|$(tp_sec Proof | /usr/bin/grep -cxF "| Known limits | $ST_SAID |")|$(tp_sec Proof | /usr/bin/grep -c '^| Review: adversarial | ')"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'

section "§FAIL: a failed push or request exits non-zero with the cause and leaves an ask for the person"
# fails-when: publish exits 0 on a failed push or create, prints no cause, opens no ask, opens one that waits on an
# event, writes a request into the run's log, or the sitrep reads delivered.
prr_fail_reads() {  # <id> <the case> <cause> -> the failure's assertions on the case at hand
  local ask
  expect_eq "$1 $2: publish exits 4 and prints the cause" "4|yes" \
    "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF -- "$3" && echo yes)"
  ask="$(bash "$PRR_READER" "$P" asks | /usr/bin/grep '|key=pr:wave:01-x|')"
  expect_eq "${1}b …an ask on the register for the publish, waiting on the person" "yes|user" \
    "$([ -n "$ask" ] && echo yes)|$(OWED_ROOT="$R" bash -c '. "$1/owed.sh" && ask_waits_on pr:wave:01-x' _ "$PRR_LIB")"
  expect_eq "${1}c …its prompt names the cause" "yes" "$(printf '%s\n' "$ask" | /usr/bin/grep -qF -- "$3" && echo yes)"
  expect_eq "${1}d …the run's log holds no request" "0" "$(prr_pr_events)"
  door_run "$R" bash "$DOOR_POKER" sitrep
  expect_eq "${1}e …the sitrep reads the run at step 4, not delivered" "run.step: 4|" \
    "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep '^run.step:' | cut -c1-11)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -i '^run.step:.*delivered')"
}
prr_case fail-remote
prr_approve "$(prr_head)"
git -C "$R" remote set-url origin "$WORLD_ROOT/nowhere.git"
prr_publish
expect_contains "FL-1a the failure names the hand route" "release $DOOR_VERSION --by-hand <address>" "$DOOR_OUT"
prr_fail_reads FL-1 "with the remote unreachable" "does not appear to be a git repository"
expect_eq "FL-1f …and the host was never called" "" "$(prr_gh_log)"

prr_case fail-host
prr_approve "$(prr_head)"; FL_H="$(prr_head)"
printf 'HTTP 502: the host is down\n' > "$HD/bin/gh.fail"
prr_publish
prr_fail_reads FL-2 "with the stand-in exiting 1" "HTTP 502: the host is down"
expect_eq "FL-2f …the push was made, the create asked once" "$FL_H|1" \
  "$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")|$(prr_gh_log | /usr/bin/grep -c '^pr create ' | tr -d ' ')"
rm -f "$HD/bin/gh.fail"
prr_publish
expect_eq "FL-3 once the host answers, publish exits 0, records the request and closes the ask" "0|1|" \
  "$DOOR_RC|$(prr_pr_events)|$(bash "$PRR_READER" "$P" asks | /usr/bin/grep '|key=pr:wave:01-x|')"

section "§ACCOUNT: the account the project names makes every write publish makes (AC-10.3)"
# fails-when: one host call publish makes is made outside lib/host.sh host_gh, so the stand-in logs it with no token or another;
# the token is asked after a write or more than once, or put in an argument; the push goes out under an inherited
# helper; or a token the stand-in cannot give, or an origin that is not https, lets the push or a create happen.
prr_account() {  # <account> -> the project names <account>; the stand-in holds two accounts' tokens and git a helper of its own
  printf 'host-account: %s\n' "$1" >> "$R/.bionic/config.yaml"
  printf 'acct-own tok-own\nacct-other tok-other\n' > "$HD/bin/gh.accounts"
  git -C "$R" config credential.helper '!f() { echo username=keychain; echo password=KEYCHAIN; }; f'
}
prr_git() {  # -> a stand-in git first on the host's PATH: every argv to git.argv; a push logs the credential git finds for origin's address to git.push and goes to the bare remote
  local real
  real="$(PATH="${PRR_GHREST#:}" command -v git)" || return 1
  printf '%s\n' '#!/bin/bash' "real='$real'; bare='$B'" 'me="$(cd "$(dirname "$0")" && pwd -P)"; printf "%s\n" "$*" >> "$me/git.argv"' \
    'case " $* " in *" push "*) ;; *) exec "$real" "$@" ;; esac' \
    'a=(); for x in "$@"; do [ "$x" = origin ] && x="$bare"; a+=("$x"); done; [ "$1" = -C ] && c=(-C "$2") || c=()' \
    'u="$("$real" "${c[@]}" remote get-url --push origin)"' \
    'printf "url=%s\n\n" "$u" | "$real" "${c[@]}" credential fill 2>/dev/null | sed -n "s/^password=//p" >> "$me/git.push"' \
    'exec "$real" "${a[@]}"' > "$HD/bin/git" && chmod +x "$HD/bin/git"
}
prr_case account; prr_account acct-own; prr_git
git -C "$R" remote set-url origin https://github.com/example/project.git
AC_H="$(prr_head)"; prr_approve "$AC_H"
expect_eq "AC-0 precondition: origin is https, git on the host's PATH is the stand-in, and the inherited helper answers KEYCHAIN" \
  "https://github.com/example/project.git|$HD/bin/git|KEYCHAIN" \
  "$(git -C "$R" remote get-url --push origin)|$(PATH="$RH_GHPATH" bash -c 'command -v git')|$(printf 'url=https://github.com/example/project.git\n\n' | git -C "$R" credential fill 2>/dev/null | sed -n 's/^password=//p')"
prr_publish
expect_eq "AC-1 with acct-own named publish exits 0, the bare remote holding the working head" "0|$AC_H" \
  "$DOOR_RC|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH")"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "AC-2 …the stand-in was asked acct-own's token once, first" "1|auth token --user acct-own" \
  "$(prr_gh_log | /usr/bin/grep -c '^auth token' | tr -d ' ')|$(prr_gh_log | head -1)"
AC_W="$(awk '$2 " " $3 != "auth token"' "$HD/bin/gh.token")"
expect_eq "AC-3 …every other call it logged carries tok-own: the create among them, none with another token or none" \
  "1|0" "$(printf '%s\n' "$AC_W" | /usr/bin/grep -c '^tok-own pr create$' | tr -d ' ')|$(printf '%s\n' "$AC_W" | /usr/bin/grep -vc '^tok-own ' | tr -d ' ')"
expect_eq "AC-4 …the push found tok-own as origin's credential, over the inherited helper's KEYCHAIN" "tok-own" \
  "$(cat "$HD/bin/git.push" 2>/dev/null)"
expect_eq "AC-5 …and the token is in no argument given to gh or git" "yes|0|0" \
  "$([ -s "$HD/bin/git.argv" ] && echo yes)|$(/usr/bin/grep -c tok-own "$HD/bin/gh.log" | tr -d ' ')|$(/usr/bin/grep -c tok-own "$HD/bin/git.argv" | tr -d ' ')"

prr_case account-gone; prr_account acct-gone; prr_git
git -C "$R" remote set-url origin https://github.com/example/project.git
prr_approve "$(prr_head)"; prr_publish
expect_eq "AC-6 with an account the stand-in holds no token for publish exits 2, refused, naming it" "2|yes|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q REFUSED && echo yes)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q acct-gone && echo yes)"
expect_eq "AC-6b …nothing pushed, the token asked and nothing else, no request in the run's log" \
  "main|auth token --user acct-gone|0" "$(prr_remote_heads)|$(prr_gh_log)|$(prr_pr_events)"

prr_case account-path; prr_account acct-own; prr_git
AC_U="$(git -C "$R" remote get-url origin)"; prr_approve "$(prr_head)"; prr_publish
expect_eq "AC-7 with an account named and origin not https publish exits 2, refused, naming origin's address" "2|yes|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q REFUSED && echo yes)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF "$AC_U" && echo yes)"
expect_eq "AC-7b …nothing pushed, the host never called, no request in the run's log" "main||0" \
  "$(prr_remote_heads)|$(prr_gh_log)|$(prr_pr_events)"

section "§CORRECTION: past the release approval, a change confined to this release's entry keeps it on the person's request"
# fails-when: the correction writes no event, or one without who asked; release records a new approval over a recorded
# correction; a correction outlives a later change to the file; a whole-file diff is read as confined, so a line of an
# older entry, code or the manifest is recorded as a correction.
# FIXTURE FIDELITY: §OPEN's world with the release's entry committed and approved at CR_H.
prr_case correction
cr_edit() {  # <path> <filter> [args] -> one commit on the working branch of the file run through the filter
  local f="$R/$1"; shift
  "$@" < "$f" > "$f.n" && mv "$f.n" "$f" && git -C "$R" commit --quiet -am "an edit"
}
cr_correct() { door_run "$R" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$DOOR_POKER" correction; }
cr_events() { /usr/bin/grep -c '|ev=correction|' "$L" | tr -d ' '; }
cr_asked() { /usr/bin/grep -cE '^run/v1\|ev=(ask|approval)\|' "$L" | tr -d ' '; }
cr_remote() { git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH"; }
cr_edit CHANGELOG.md awk '!d && /^## [0-9]/ { print "## 99.0.0 — 2026-12-15"; print ""; print "The one sentence."; print ""; d = 1 } { print }'
CR_H="$(prr_head)"; prr_approve "$CR_H"
cr_edit CHANGELOG.md sed 's/^The one sentence\.$/The one sentence, corrected./'; CR_C="$(prr_head)"
expect_eq "CR-0 precondition: one line of the entry changed past the approved head, in CHANGELOG.md alone" "CHANGELOG.md|1" \
  "$(git -C "$R" diff --name-only "$CR_H" "$CR_C")|$(git -C "$R" diff "$CR_H" "$CR_C" | /usr/bin/grep -c '^+The one sentence, corrected\.$')"
cr_correct; CR_ASKS="$(cr_asked)"
expect_eq "CR-2 AC-5.2 correction exits 0 and writes one correction event" "0|1" "$DOOR_RC|$(cr_events)"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_contains "CR-2b …naming the approved head, the corrected head, the file's blob and who asked" \
  "|ev=correction|from=$CR_H|head=$CR_C|changelog=$(git -C "$R" rev-parse "$CR_C:CHANGELOG.md")|by=" \
  "$(log_untag < "$L")"
prr_publish
expect_eq "CR-3 release exits 0 and the remote holds the corrected head, the entry's reviews written one commit past it" "0|$CR_C|CHANGELOG.md" \
  "$DOOR_RC|$(git -C "$B" rev-parse --verify -q "refs/heads/$DOOR_BRANCH^")|$(git -C "$R" diff --name-only "$CR_C" "$(cr_remote)")"
[ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -5 | sed 's/^/    | /'
expect_eq "CR-4 …with no ask opened and no approval recorded by the release" "$CR_ASKS" "$(cr_asked)"
printf 'A note.\n' > "$R/README.md"; git -C "$R" add README.md && git -C "$R" commit --quiet -m prose; CR_P="$(prr_head)"
prr_publish
expect_eq "CR-5 prose past the correction keeps it: release exits 0, the remote at the new head" "0|$CR_P" "$DOOR_RC|$(cr_remote)"
cr_edit CHANGELOG.md sed 's/corrected\.$/corrected twice./'; CR_H="$(prr_head)"
prr_publish
expect_eq "CR-6 a second change to the entry, unrecorded, is no correction: release approves that head itself and pushes it (exit 0)" \
  "0|$CR_H|1" "$DOOR_RC|$(cr_remote)|$(/usr/bin/grep -c "|ev=approval|key=release|.*|head=$CR_H|" "$L" | tr -d ' ')"

# Each change below stands alone past the approved head.
cr_refused() {  # <label> <words the refusal names> -> correction refused naming them, no event
  cr_correct
  expect_eq "$1: correction exits 1 naming it and writes no event" "1|yes|1" \
    "$DOOR_RC|$(/usr/bin/grep -qF "$2" <<< "$DOOR_OUT" && echo yes)|$(cr_events)"
  git -C "$R" reset --quiet --hard "$CR_H"
}
cr_edit CHANGELOG.md awk '/^## [0-9]/ { h++ } h == 2 && !d && /^[A-Za-z]/ { $0 = $0 " An edit."; d = 1 } { print }'
cr_refused "CR-7 a line of an older entry" "outside the ## 99.0.0 entry"
printf '# x\n' >> "$R/hooks/session-poker.sh"; git -C "$R" commit --quiet -am code
cr_refused "CR-8 a file under hooks/" "hooks/session-poker.sh"
cr_edit payload/.claude-plugin/plugin.json sed '1s/{/{ /'
cr_refused "CR-9 the plugin's manifest" "payload/.claude-plugin/plugin.json"

section "§STATE: the reader answers the run's request, and the stand-in answers its state and merges it three ways"
# fails-when: `reader pr` answers before the publish or answers nothing after it; the stand-in answers a state the
# request is not in, a merge commit with other parents, a squash that is not one commit holding the head's tree, a
# close that moves the remote; or any of them moves the local integration branch.
prr_case state-merge
ST_H="$(prr_head)"; ST_MAIN="$(git -C "$R" rev-parse --verify -q refs/heads/main)"
ST_NONE="$(bash "$PRR_READER" "$P" pr)"; ST_RC=$?
expect_eq "ST-1 before the publish the reader's pr answers nothing, exit 1" "1|" "$ST_RC|$ST_NONE"
prr_approve "$ST_H"; prr_publish
ST_PR="$(bash "$PRR_READER" "$P" pr)"; ST_RC=$?
expect_eq "ST-2 after it the reader's pr answers the request: its address, branch, head and base" \
  "0|$PRR_URL1|$DOOR_BRANCH|$ST_H|main" \
  "$ST_RC|$(printf '%s\n' "$ST_PR" | sed -n 's/^url=//p')|$(printf '%s\n' "$ST_PR" | sed -n 's/^branch=//p')|$(printf '%s\n' "$ST_PR" | sed -n 's/^commit=//p')|$(printf '%s\n' "$ST_PR" | sed -n 's/^base=//p')"
prr_gh pr view "$PRR_URL1" --json state,mergeCommit --jq '.state + " " + (.mergeCommit.oid // "-")'
expect_eq "ST-3 the stand-in answers the open request's state, with no merge commit" "0|OPEN -" "$DOOR_RC|$DOOR_OUT"
prr_gh pr merge "$PRR_URL1" --merge
ST_TIP="$(git -C "$B" rev-parse --verify -q refs/heads/main)"
prr_gh pr view "$DOOR_BRANCH" --json state,mergeCommit --jq '.state + " " + .mergeCommit.oid'
expect_eq "ST-4 merged by a merge commit: MERGED, the remote's main the merge commit, its parents the old main then the head" \
  "0|MERGED $ST_TIP|$ST_MAIN $ST_H" "$DOOR_RC|$DOOR_OUT|$(git -C "$B" rev-list --parents -n 1 "$ST_TIP" | cut -d' ' -f2-)"
expect_eq "ST-4b …and the local main has not moved" "$ST_MAIN" "$(git -C "$R" rev-parse --verify -q refs/heads/main)"

prr_sent state-squash; ST_H="$(prr_head)"
prr_gh pr merge 1 --squash
ST_TIP="$(git -C "$B" rev-parse --verify -q refs/heads/main)"
prr_gh pr view 1 --json state,mergeCommit --jq '.state + " " + .mergeCommit.oid'
expect_eq "ST-5 merged by a squash: MERGED, one commit on the remote's main whose parent is the old main and tree the head's" \
  "0|MERGED $ST_TIP|$ST_MAIN|$(git -C "$R" rev-parse "$ST_H^{tree}")" \
  "$DOOR_RC|$DOOR_OUT|$(git -C "$B" rev-list --parents -n 1 "$ST_TIP" | cut -d' ' -f2-)|$(git -C "$B" rev-parse "$ST_TIP^{tree}")"
expect_eq "ST-5b …the working head is not on the remote's main, and the local main has not moved" "no|$ST_MAIN" \
  "$(git -C "$B" merge-base --is-ancestor "$ST_H" "$ST_TIP" && echo yes || echo no)|$(git -C "$R" rev-parse --verify -q refs/heads/main)"

prr_sent state-close
prr_gh pr close "$PRR_URL1"
prr_gh pr view "$PRR_URL1" --json state,mergeCommit
expect_eq "ST-6 closed: CLOSED with no merge commit, the remote's main where it was" \
  '0|{"state":"CLOSED","mergeCommit":null}|'"$ST_MAIN" "$DOOR_RC|$DOOR_OUT|$(git -C "$B" rev-parse --verify -q refs/heads/main)"

section "§SEEN: one reader says whether the working branch is merged, read on the remote and from the host"
# fails-when: the reader answers merged while neither the working head nor the host's merge commit is on the fetched
# remote branch; answers unmerged after a merge commit or a squash the remote holds; reads a closed request as open or
# opens no ask for it; writes an ask or fetches without --fetch; or the local integration branch moves.
prr_sent seen-merge; SN_MAIN="$(prr_main)"
prr_seen --fetch
expect_eq "SN-1 the request open: unmerged (1), naming it, the branch read origin/main" "1|unmerged|origin/main|yes" \
  "$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$(printf '%s' "$DOOR_OUT" | cut -f3)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -qF "$PRR_URL1 is open" && echo yes)"
prr_gh pr merge "$PRR_URL1" --merge; SN_TIP="$(git -C "$B" rev-parse --verify -q refs/heads/main)"
prr_seen
expect_eq "SN-2 merged on the host, nothing fetched: still unmerged, the host's merge commit not yet on origin/main" "1|unmerged|no" \
  "$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$([ "$(prr_origin)" = "$SN_TIP" ] && echo yes || echo no)"
prr_seen --fetch
expect_eq "SN-3 with --fetch the merge commit is seen: merged (0) at the remote's tip, the head reached" "0|merged|$SN_TIP|reached" \
  "$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$(printf '%s' "$DOOR_OUT" | cut -f2)|$(printf '%s' "$DOOR_OUT" | cut -f4)"
expect_eq "SN-3b …origin/main fetched to the remote's tip, and the local main where it was" "$SN_TIP|$SN_MAIN" "$(prr_origin)|$(prr_main)"

prr_sent seen-squash; SN_MAIN="$(prr_main)"; SN_H="$(prr_head)"
prr_gh pr merge 1 --squash; SN_TIP="$(git -C "$B" rev-parse --verify -q refs/heads/main)"
prr_seen --fetch
expect_eq "SN-4 a squash: the head is on no remote branch, and the host names its commit: merged (0) at it, by the host" \
  "no|0|merged|$SN_TIP|host $PRR_URL1" \
  "$(git -C "$R" merge-base --is-ancestor "$SN_H" "$(prr_origin)" && echo yes || echo no)|$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$(printf '%s' "$DOOR_OUT" | cut -f2)|$(printf '%s' "$DOOR_OUT" | cut -f4)"
expect_eq "SN-4b …and the local main where it was" "$SN_MAIN" "$(prr_main)"
printf 'HTTP 502: the host is down\n' > "$HD/bin/gh.fail"
prr_seen
expect_eq "SN-5 the host down over a squash: unread (2), the host's cause named" "2|unread|yes" \
  "$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -qF 'HTTP 502: the host is down' && echo yes)"
rm -f "$HD/bin/gh.fail"
prr_code
prr_seen --fetch
expect_eq "SN-6 a working head past the request the host merged: unmerged (1), the work past it is in no merge" "1|unmerged|yes" \
  "$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -q 'is past it' && echo yes)"

prr_sent seen-close; prr_seen --fetch; prr_gh pr close "$PRR_URL1"
prr_seen
expect_eq "SN-7 closed unmerged, read without --fetch: closed (3), and no ask written" "3|closed|" \
  "$DOOR_RC|$(printf '%s' "$DOOR_OUT" | cut -f1)|$(prr_ask pr-closed:wave:01-x)"
prr_seen --fetch
expect_eq "SN-8 …with --fetch: closed (3), an ask on the register naming the request, waiting on the person" "3|yes|user" \
  "$DOOR_RC|$(prr_ask pr-closed:wave:01-x | /usr/bin/grep -qF "$PRR_URL1" && echo yes)|$(OWED_ROOT="$R" OWED_PLAN="$P" bash -c '. "$1/owed.sh" && ask_waits_on pr-closed:wave:01-x' _ "$PRR_LIB")"
awk -F'|' -v OFS='|' '$1 == 1 { $2 = "OPEN" } { print }' "$HD/bin/gh.prs" > "$HD/bin/gh.prs.n" && mv "$HD/bin/gh.prs.n" "$HD/bin/gh.prs"
prr_seen --fetch
expect_eq "SN-9 the person reopens it: unmerged (1), and the ask is closed" "1|" "$DOOR_RC|$(prr_ask pr-closed:wave:01-x)"

prr_case seen-none
prr_seen; SN_RC="$DOOR_RC|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -q 'origin/main names no commit' && echo yes)"
prr_seen --fetch
expect_eq "SN-10 never fetched: unread (2), origin/main names no commit; with --fetch and no request, unmerged (1)" "2|yes|1|yes" \
  "$SN_RC|$DOOR_RC|$(printf '%s' "$DOOR_OUT" | /usr/bin/grep -q 'no pull request of' && echo yes)"

section "§OPEN-ONLY: with the pull request open and unmerged, close-out holds and lands nothing (AC-14.3)"
# fails-when: close-out's run exits 0, or the log gains a landing of the integrate row, while neither the working head
# nor the host's merge commit is on the remote's integration branch; or check reads a merge the remote does not hold, or
# misses one it does; or anything moves the local integration branch. No fetch is typed here: close-out makes its own.
prr_sent only-open 8; OO_MAIN="$(prr_main)"
prr_close run
expect_eq "OO-1 the request open: close-out's run holds (exit 0), saying the working branch is not reachable from origin/main" "0|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q 'is not reachable from origin/main' && echo yes)"
expect_eq "OO-2 …the log holds no landing of the integrate row, and the local main is where it was" "0|$OO_MAIN" "$(prr_landed)|$(prr_main)"
prr_close check
expect_eq "OO-3 check says the merge would refuse, and lands nothing until the merge is seen" "yes|yes" \
  "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q '^merge: WOULD REFUSE' && echo yes)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q '^rows-landed: none — run lands T3 only once the merge is seen' && echo yes)"
prr_gh pr merge "$PRR_URL1" --merge; OO_TIP="$(git -C "$B" rev-parse --verify -q refs/heads/main)"
prr_close check
expect_eq "OO-4 merged by a merge commit: check reads it on origin/main after its own fetch, and would land T3 at the merge" "yes|yes" \
  "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q "^merge: wave/01-x @ [0-9a-f]* reachable from origin/main @ ${OO_TIP:0:7}" && echo yes)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q "^rows-landed: run would land T3 at origin/main @ ${OO_TIP:0:7}" && echo yes)"
expect_eq "OO-4b …the local main is where it was" "$OO_MAIN" "$(prr_main)"

prr_sent only-squash 8; prr_gh pr merge 1 --squash; OO_TIP="$(git -C "$B" rev-parse --verify -q refs/heads/main)"
prr_close check
expect_eq "OO-5 merged by a squash: check reads the host's merge commit on origin/main" "yes|yes" \
  "$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q "^merge: wave/01-x @ [0-9a-f]* merged into origin/main by the pull request $PRR_URL1 as ${OO_TIP:0:7}" && echo yes)|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -q "^rows-landed: run would land T3 at origin/main @ ${OO_TIP:0:7}" && echo yes)"

prr_sent only-closed 8; prr_gh pr close "$PRR_URL1"
prr_close run
expect_eq "OO-6 closed unmerged: run holds naming it, lands nothing, and the person's ask is open" "2|yes|0|yes" \
  "$DOOR_RC|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF "$PRR_URL1 was closed unmerged" && echo yes)|$(prr_landed)|$([ -n "$(prr_ask pr-closed:wave:01-x)" ] && echo yes)"

section "§BY-HAND: a release made by hand is declared by release --by-hand, which calls no host and reaches step 8 (AC-25.1)"
# fails-when: the step's refusal names no route; the route passes a refusal of release's, or reaches a remote or the host; or an
# approval with no version holds past its head, or stops the close.
HD_U=https://example.invalid/pull/7
hd() { door_run "$R" env PATH="$RH_GHPATH" bash ${HD_T-"$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh"} "$DOOR_POKER" "$@"; }
hd_no() {  # <id> <what> <exit> <words> <argument>...
  local id="$1" what="$2" rc="$3" w="$4"; shift 4; hd "$@"
  expect_eq "$id $what: refused, nothing written" "$rc|yes|1|0" \
    "$DOOR_RC|$(/usr/bin/grep -qF -- "$w" <<< "$DOOR_OUT" && echo yes)|$(bash "$PRR_READER" "$P" approved release >/dev/null; echo $?)|$(prr_pr_events)"
}
hd_case() {  # <name> -> a run at step 7, its origin out of reach
  prr_case8 "$1"; git -C "$R" remote set-url origin "$WORLD_ROOT/nowhere.git"; sed '/|n=8|/d' "$L" > "$L.n" && mv "$L.n" "$L"; seal_fixture "$P" "$L"
}
hd_ok() {  # <id> <what> <version or empty>
  expect_eq "$1 $2: approved and recorded at the head, no push, no host call" \
    "0|key=release head=$(prr_head) version=$3|url=$HD_U commit=$(prr_head) by=hand|main|" \
    "$DOOR_RC|$(log_untag < "$L" | sed -nE 's/.*ev=approval\|(key=release)\|.*\|(head=[0-9a-f]*)\|.*(version=[^|]*).*/\1 \2 \3/p')|$(log_untag < "$L" | sed -nE 's/.*part=pr\|(url=[^|]*)\|.*\|(commit=[^|]*)\|.*\|(by=[a-z]*)\|.*/\1 \2 \3/p')|$(prr_remote_heads)|$(prr_gh_log)"
}
# At double rigor an open criterion holds step 8.
hd_case hand; HD_V="$DOOR_VERSION"; sed 's/^rigor: .*/rigor: double/' "$P" > "$P.n" && mv "$P.n" "$P"
HD_T= hd_no HD-0 "a call the lead did not type" 1 "only a command the lead typed" release "$HD_V" --by-hand "$HD_U"
hd_no HD-1 "an unproven head" 1 "once it is proven: bash $DOOR_POKER release $HD_V --by-hand $HD_U" release "$HD_V" --by-hand "$HD_U"
rh_prove "$P" "$(prr_head)"; prr_owed
hd_no HD-2 "the step with no approval names the route" 1 "release [<version>] --by-hand <address>" current 8
hd_no HD-3 "no version where the plan names one" 1 "release $HD_V --by-hand $HD_U" release --by-hand "$HD_U"
hd_no HD-3b "another version" 1 "release: is $HD_V" release 9.9.9 --by-hand "$HD_U"
hd_no HD-4 "an address a shell would split" 2 "--by-hand takes" release "$HD_V" --by-hand "$HD_U;x"
cp "$L" "$L.ok"; fr_record "$(prr_head | cut -c1-10)" "$(prr_head | cut -c1-10)" adversarial fail whole 1 > "$R/.bionic/docs/record/wave-x/bad.md"
fr_proof "$(prr_head)" record/wave-x/bad.md adversarial fail whole 2026-11-02T00:02:00Z >> "$L"; seal_fixture "$P" "$L"
hd_no HD-5 "a failing review" 1 "the review question adversarial" release "$HD_V" --by-hand "$HD_U"
hd_word() {  # <verdict on the criterion>
  printf 'run/v1|ev=proof|kind=verdict|head=%s|evidence=record/wave-x/v.md|ac=AC-1.1|verdict=%s|at=2026-11-02T00:03:00Z\n' "$(prr_head)" "$1" >> "$L"; seal_fixture "$P" "$L"
}
cp "$L.ok" "$L"; hd_word REFUTED
hd release "$HD_V" --by-hand "$HD_U"; hd_ok HD-6 "the release declared" "$HD_V"
hd current 8
expect_eq "HD-7 an open criterion still holds the step" "1|yes|n=7 state=open" \
  "$DOOR_RC|$(/usr/bin/grep -qF 'has not confirmed AC-1.1' <<< "$DOOR_OUT" && echo yes)|$(prr_log_step)"
hd_word CONFIRMED; hd current 8
expect_eq "HD-8 …confirmed, the step is reached, the host never called" "0|n=8 state=open|" "$DOOR_RC|$(prr_log_step)|$(prr_gh_log)"

hd_case hand-none; sed '/^release: /d' "$P" > "$P.n" && mv "$P.n" "$P"; rh_prove "$P" "$(prr_head)"; prr_owed
hd_no HD-9 "a plan with no version, released with none and no address" 2 "release takes the version" release
hd_no HD-9b "…or with one" 1 "release --by-hand <address>" release "$HD_V"
hd release-approval --preview
expect_contains "HD-9c …the fact read out for the release gives the command that plan takes, and the head" "release --by-hand <address> approves $(prr_head | cut -c1-8)," "$DOOR_OUT"
hd release --by-hand "$HD_U"; hd_ok HD-10 "…declared with no version" ""
hd current 8; HD_S="$DOOR_RC|$(prr_log_step)"
expect_eq "HD-11 …the step is reached, and the close makes no tag" "0|n=8 state=open|none" \
  "$HD_S|$(bash -c '. "$1/line.sh" && line_tag_merge "$2" "$3" HEAD' _ "$PRR_LIB" "$P" "$R" | cut -f1)"
prr_code; rh_prove "$P" "$(prr_head)"; prr_owed; hd current 8
expect_eq "HD-12 …and a head past the approval is refused, naming the route" "1|yes" \
  "$DOOR_RC|$(/usr/bin/grep -F 'is not the head the user approved' <<< "$DOOR_OUT" | /usr/bin/grep -qF -- '--by-hand <address>' && echo yes)"

section "§REVIEWS-FIRST: release writes the entry's reviews before it approves, so no request opens without them"
# fails-when: the request carries an entry without the run's reviews (RF-1); the approval names a head before the part
# (RF-2); a refused release writes the part (RF-0); a release again makes a second (RF-3); by hand it is not said (RF-4);
# or a review registered after the merge holds the close on the part's own commit (RF-5, RF-6); or
# the judge covers a commit no event of the writer names (RF-6), or one that changes more than CHANGELOG.md (RF-7);
# or a second part leaves any part judged itself (RF-9).
rf_case() { "$1" "$2"; sed "/^## [0-9]/{s/.*/## $DOOR_VERSION — 2026-12-15/;:a
n;ba
}" "$R/CHANGELOG.md" > "$R/c.n" && mv "$R/c.n" "$R/CHANGELOG.md" && git -C "$R" commit --quiet -am "the entry"
  RF_H="$(prr_head)"; rh_prove "$P" "$RF_H"; prr_owed; printf 'x\n' > "$R/.bionic/docs/record/wave-x/late.md"; }
rf_has() { git -C "$1" show "$2:CHANGELOG.md" | /usr/bin/grep -c '^- adversarial review, whole: pass at .* by r, '; }
rf_order() { log_untag < "$L" | sed -nE 's/.*ev=published\|part=(reviews|pr)\|.*/\1/p; s/.*ev=approval\|key=release\|.*head=([0-9a-f]*).*/approved \1/p' | paste -sd' ' -; }
rf_case prr_case reviews-first; mv "$R/.bionic/docs/record/wave-x/pr-summary.md" "$WORLD_ROOT/sum"; prr_publish
expect_eq "RF-0 a release refused for want of a summary writes no part: exit 2, the entry without the review, the branch unmoved" "2|0|$RF_H" "$DOOR_RC|$(rf_has "$R" "$RF_H")|$(prr_head)"
mv "$WORLD_ROOT/sum" "$R/.bionic/docs/record/wave-x/pr-summary.md"; prr_publish; RF_N="$(prr_head)"
expect_eq "RF-1 release pushes the entry holding the review, one commit past the proven head" "0|$RF_H|1" "$DOOR_RC|$(git -C "$R" rev-parse "$RF_N^")|$(rf_has "$B" "refs/heads/$DOOR_BRANCH")"
expect_eq "RF-2 …the part first, the approval at its head, then the request" "reviews approved $RF_N pr" "$(rf_order)"
prr_publish; expect_eq "RF-3 release again makes no second part" "0|$RF_N" "$DOOR_RC|$(prr_head)"
rf_case prr_case8 reviews-hand; hd release "$DOOR_VERSION" --by-hand "$HD_U"
expect_eq "RF-4 recorded by hand, the entry is not written, and the command that writes it is said before the merge" "0|$RF_H|1" \
  "$DOOR_RC|$(prr_head)|$(/usr/bin/grep -c "session-poker.sh reviews-part T3" <<< "$DOOR_OUT")"
rf_case prr_case8 reviews-late; prr_publish; RF_N="$(prr_head)"; prr_gh pr merge 1 --squash
prr_put proof_event kind=review "head=$RF_N" evidence=record/wave-x/late.md question=evidence reader=later result=pass scope=piece; seal_fixture "$P" "$L"
prr_close run
expect_eq "RF-5 merged by the host, then a review registered: the close delivers, the branch where the merge left it" "0|n=9 state=delivered|$RF_N" "$DOOR_RC|$(prr_log_step)|$(prr_head)"
# rf_base <commit> -> `parent` when the judge judges it at its parent, `itself` when not
rf_base() { local b; b="$(prr_put proof_part_base "$R" "$1")"; case "$b" in "$1") echo itself ;; "$(git -C "$R" rev-parse "$1^")") echo parent ;; *) echo "$b" ;; esac; }
rf_edit() { printf '\nA line by hand.\n' >> "$R/CHANGELOG.md"; [ -z "${1:-}" ] || printf '# x\n' >> "$R/$1"; git -C "$R" commit --quiet -am "by hand"; }  # [<another file>]
rf_case prr_case reviews-judged; prr_publish; RF_N="$(prr_head)"
prr_put proof_event kind=review "head=$RF_N" evidence=record/wave-x/late.md question=evidence reader=later result=pass scope=piece
rf_edit; RF_A="$(prr_head)"; rf_edit hooks/session-poker.sh; RF_B="$(prr_head)"
expect_eq "RF-6 the writer's commit is judged at its parent whatever is registered since; one by hand that changes CHANGELOG.md alone is judged itself" "parent|itself" "$(rf_base "$RF_N")|$(rf_base "$RF_A")"
prr_put line_published_event part=reviews "commit=$RF_B" "branch=$DOOR_BRANCH" "tree=$R" by=T3
expect_eq "RF-7 …and one the writer's event names that changes another file too is judged itself" "itself" "$(rf_base "$RF_B")"
rf_case prr_case8 reviews-twice; prr_publish; RF_1="$(prr_head)"
prr_put proof_event kind=review "head=$RF_1" evidence=record/wave-x/late.md question=evidence reader=later result=pass scope=piece; seal_fixture "$P" "$L"
door_run "$R" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$DOOR_POKER" reviews-part T3; RF_2="$(prr_head)"
prr_code; RF_C="$(prr_head)"; rh_prove "$P" "$RF_C"; prr_owed; prr_publish; RF_3="$(prr_head)"
expect_eq "RF-8 a part on the first, then one a release writes past new code: three, each on the commit before it, the last pushed" "0|$RF_1 $RF_C|3|$RF_3" \
  "$DOOR_RC|$(git -C "$R" rev-parse "$RF_2^" "$RF_3^" | paste -sd' ' -)|$(log_untag < "$L" | /usr/bin/grep -c 'ev=published|part=reviews|')|$(git -C "$B" rev-parse "refs/heads/$DOOR_BRANCH")"
expect_eq "RF-9 …and each is judged at the proven head under it" "$RF_H $RF_H $RF_C" \
  "$(for c in "$RF_1" "$RF_2" "$RF_3"; do prr_put proof_part_base "$R" "$c"; done | paste -sd' ' -)"

section "§GATE: step 8's gate asks the same reader of a landing it holds"
# fails-when: at Step 8 a landing of the integrate row stands for a merge the remote does not hold and the gate owes
# nothing, or it owes the merge once the remote holds it.
# §OPEN-ONLY's Step-8 fixture with the earlier steps' facts held at the working head so the gate reaches Step 8's asks.
prr_gate() {  # -> GATE_SAID: what the gate says of a commit from the case's project
  local in
  in="$(jq -n --arg s "$WORLD_SID" --arg c "$R" '{session_id: $s, cwd: $c, hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: {command: "git commit -m x"}}')"
  GATE_SAID="$(cd "$R" && env PATH="$RH_GHPATH" HOME="$WORLD_ROOT/gate-home" CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID="$WORLD_SID" BIONIC_WALL_VERBOSE=1 bash "$R/hooks/bash-walls.sh" <<< "$in" 2>&1 >/dev/null)"
}
prr_sent step8 8; prr_seen --fetch
GA_H="$(prr_head)"; GA_REC="$R/.bionic/docs/record/wave-x"
for q in evidence adversarial structure; do
  : > "$GA_REC/$q.md"
  printf 'run/v1|ev=proof|evidence=record/wave-x/%s.md|head=%s|kind=review|question=%s|reader=r|result=pass|scope=whole|at=2026-10-04T01:30:00Z\n' "$q" "$GA_H" "$q" >> "$L"
done
printf 'whole\n' > "$GA_REC/reg.log"
printf 'run/v1|ev=%s|at=2026-10-04T01:31:00Z\n' "proof|kind=regression|head=$GA_H|evidence=record/wave-x/reg.log" 'waiver|question=walk|by=f|said=yes' >> "$L"
printf 'run/v1|ev=published|row=T3|commit=%s|kind=close|by=close-out|why=merged|at=2026-10-04T02:00:00Z\n' "$(prr_origin)" >> "$L"
seal_fixture "$P" "$L"
prr_gate
expect_eq "GA-1 a landing at origin/main's tip while the request is open: the gate owes Step 8's merge, with no merge read" "yes" \
  "$(printf '%s\n' "$GATE_SAID" | /usr/bin/grep -q "Step 8's merge: the integrate row's landing, with no merge read" && echo yes)"
prr_gh pr merge "$PRR_URL1" --merge; prr_seen --fetch
prr_gate
expect_eq "GA-2 …once origin/main holds the merge the gate owes no merge, and still owes what close-out gives the step" "|yes" \
  "$(printf '%s\n' "$GATE_SAID" | /usr/bin/grep -o "Step 8's merge" | head -1)|$(printf '%s\n' "$GATE_SAID" | /usr/bin/grep -q "owed at 15: Step 8's cleanup" && echo yes)"

section "§WAIT: while the pull request is open each pass fetches and stays quiet, and the merge wakes it (AC-10.5)"
# fails-when: a pass wakes or rests while the request is open and unmerged; a pass makes no fetch, so origin/main stays
# behind the remote; the pass after the merge stays quiet; a request closed unmerged keeps the watch passing instead of
# resting on the person's ask; or a pass fetches while the request is closed.
prr_watch_world wait
WT_MAIN="$(prr_main)"
expect_eq "WT-0 precondition: the request open on the stand-in, origin/main never fetched, the run at step 8" "OPEN -||n=8 state=open" \
  "$(door_run "$R" env PATH="$RH_GHPATH" gh pr view "$PRR_URL1" --json state,mergeCommit --jq '.state + " " + (.mergeCommit.oid // "-")'; printf '%s' "$DOOR_OUT")|$(prr_origin)|$(prr_log_step)"
prr_pass
expect_eq "WT-1 the request open: the pass is quiet and prints nothing" "$PRR_QUIET|" "$PASS_RC|$PASS_OUT"
expect_eq "WT-1b …it fetched: origin/main is the remote's main, and the local main where it was" "$(prr_bare_main)|$WT_MAIN" "$(prr_origin)|$(prr_main)"
prr_side wait
prr_pass
expect_eq "WT-2 someone else's change on the remote's main, the request still open: the next pass is quiet too" "$PRR_QUIET|" "$PASS_RC|$PASS_OUT"
expect_eq "WT-2b …and it fetched again: origin/main follows the remote's main" "$(prr_bare_main)" "$(prr_origin)"
expect_eq "WT-3 …nothing is landed, and the run is still at step 8" "0|n=8 state=open" "$(prr_landed)|$(prr_log_step)"
prr_gh pr merge "$PRR_URL1" --merge
prr_pass "${FULL[@]}"
expect_eq "WT-4 merged by a merge commit: the next pass owes one act" "$PRR_OWED|1" "$PASS_RC|$(printf '%s\n' "$PASS_OUT" | awk 'END { print NR }')"
expect_regex "WT-4b …naming the merge" '^MERGED:	MERGED - ' "$PASS_OUT"

prr_watch_world wait-closed
prr_gh pr close "$PRR_URL1"
prr_pass
expect_eq "WT-5 the request closed unmerged: the pass that reads it is quiet, and opens the person's ask" "$PRR_QUIET||yes" \
  "$PASS_RC|$PASS_OUT|$([ -n "$(prr_ask pr-closed:wave:01-x)" ] && echo yes)"
WT_SEEN="$(prr_origin)"
prr_side wait-closed
prr_pass
expect_eq "WT-6 …the next pass rests: the run waits only on the person, who rules on the closed request" "$PRR_REST|" "$PASS_RC|$PASS_OUT"
expect_eq "WT-6b …and makes no fetch: origin/main stays where the last look left it, behind the remote's main" "$WT_SEEN|no" \
  "$(prr_origin)|$([ "$(prr_origin)" = "$(prr_bare_main)" ] && echo yes || echo no)"

section "§MERGE-NAMED: the pass that sees the merge names it and the command that closes the run, and closes nothing (AC-26.3)"
# fails-when: a pass starts the close, so the integrate row lands or the run reads delivered with nobody at it; the pass
# after the merge is quiet, names another act, or names it once and never again; a pass moves the local main or leaves a
# file of its own beside the run's; or, the close run by hand, a watcher still runs.
MG_LINE="MERGED:	MERGED - close the run: bash <plugin-root>/scripts/close-out.sh <plan> run"
prr_watch_world merge
MG_MAIN="$(prr_main)"
prr_pass
expect_eq "MG-0 precondition: the request open, the pass quiet, nothing landed" "$PRR_QUIET|0" "$PASS_RC|$(prr_landed)"
prr_gh pr merge 1 --squash; MG_TIP="$(prr_bare_main)"
MG_TMP="$(ls "$R/.bionic/tmp" | /usr/bin/grep -v '^watch-')"
prr_pass
expect_eq "MG-1 merged by a squash: the next pass owes one act, the merge and the close's command" "$PRR_OWED|$MG_LINE" "$PASS_RC|$PASS_OUT"
expect_eq "MG-2 …and it closed nothing: no landing, the run still at step 8, the files beside the run as they were" \
  "0|n=8 state=open|$MG_TMP" "$(prr_landed)|$(prr_log_step)|$(ls "$R/.bionic/tmp" | /usr/bin/grep -v '^watch-')"
expect_eq "MG-3 …the merge read: origin/main is the remote's main, the local main where it was" "$MG_TIP|$MG_MAIN" "$(prr_origin)|$(prr_main)"
prr_pass
expect_eq "MG-4 …the next pass names it again, and still closes nothing" "$PRR_OWED|$MG_LINE|0" "$PASS_RC|$PASS_OUT|$(prr_landed)"
prr_close run
expect_contains "MG-5 the command run by hand: the log holds the integrate row's landing as merged, at the host's merge commit" \
  "|ev=published|row=T3|commit=$MG_TIP|kind=close|by=close-out|why=merged|" "$(cat "$L")"
expect_eq "MG-5b …and the run reads delivered" "0|n=9 state=delivered" "$DOOR_RC|$(prr_log_step)"
# fails-when: the close pushes a delete of the working branch, or leaves it on the host unnamed.
expect_eq "MG-5c …the working branch stays on the bare remote, the stand-in host logs its merge and no delete, and the close names it as left there" "yes|yes|0|yes" \
  "$(prr_remote_heads | tr ' ' '\n' | /usr/bin/grep -qxF "$DOOR_BRANCH" && echo yes)|$(prr_gh_log | /usr/bin/grep -q 'pr merge' && echo yes)|$(prr_gh_log | /usr/bin/grep -ci 'delete' | tr -d ' ')|$(printf '%s\n' "$DOOR_OUT" | /usr/bin/grep -qF "host-branch: $DOOR_BRANCH remains on origin, merged into main" && echo yes)"
# The watcher ends by itself only on a closed run, so its wait has a limit and the failure says what was waited for.
MG_SAID="$WORLD_ROOT/merge-watch"
( door_run "$R" env HOME="${R%/project}/home" bash -c \
    'printf "{\"session_id\":\"%s\",\"cwd\":\"%s\"}" "$2" "$3" | bash "$1" 2>&1 >/dev/null; echo $?' _ "$BIONIC_SCRIPTS_DIR/hooks/watch.sh" "$WORLD_SID" "$R"
  printf '%s\n' "$DOOR_OUT" > "$MG_SAID" ) &
MG_PID=$!
wait_for 120 prr_ended "$MG_PID" \
  || { kill $(prr_tree "$MG_PID") 2>/dev/null; printf 'waited 120 s for the watcher to end on a delivered run, and it still ran\n' > "$MG_SAID"; }
wait "$MG_PID" 2>/dev/null
expect_eq "MG-6 …and a watcher started after the close ends at once and says nothing" "0" "$(cat "$MG_SAID")"

prr_watch_world merge-held bare
prr_gh pr merge "$PRR_URL1" --merge
prr_pass "${FULL[@]}"
expect_eq "MG-7 merged with the close's facts not held: the pass says the same, and the close is not tried" \
  "$PRR_OWED|$MG_LINE|0|n=8 state=open" "$PASS_RC|$PASS_OUT|$(prr_landed)|$(prr_log_step)"

section "§STRAY: nothing a world of this suite started outlives the suite"
# fails-when: a regression run a world's tick started detached (§MERGE-NAMED's merge-held world) is still alive when the
# suite ends, waiting on a gate whose world is about to go.
# A stand-in named as a world's regression run, so the reading is proved to see one before it is trusted to see none.
bash -c 'while :; do sleep 1; done' regression-run "$WORLD_ROOT/stand-in" &
SR_PID=$!
expect_eq "SR-0 precondition: the reading names a live process of a world's regression run" "yes" \
  "$(prr_strays | /usr/bin/grep -qx "$SR_PID" && echo yes)"
kill "$SR_PID" 2>/dev/null; wait "$SR_PID" 2>/dev/null
prr_reap
expect_eq "SR-1 at the suite's end no regression run started by a world of this suite is alive" "" \
  "$(prr_strays | paste -sd' ' -)"

section "§ANCHOR: any anchor is adopted; a line of no shape is refused"
# fails-when: the shape takes only #<digits>, or a line of no shape is dropped.
AR="$WORLD_ROOT/an/.bionic/docs/plans/e/w2.requirements.md"; mkdir -p "$WORLD_ROOT/an/.bionic/docs/record/w1" "${AR%/*}"
printf '## Deferrals\n\ndeferred: r/n.md#q-1-a 2 reach "t" stated="-" from=w1\n' > "$WORLD_ROOT/an/.bionic/docs/record/w1/continuation.md"
an() { bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_read_carried "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$AR" 2>&1; echo "rc=$?"; }
printf '## Inherited deferrals\n\nadopted: r/n.md#q-1-a as REQ-3\n' > "$AR"
expect_eq "AN-1 a word anchor reads adopted" "adopted" "$(an | cut -f1 | head -1)"
printf '## Inherited deferrals\n\nadopted: x#1 as req-3\n' > "$AR"
AN_OUT="$(an)"
expect_eq "AN-2 a line of no shape is named, exit 2" "yes|rc=2" "$(/usr/bin/grep -qF 'adopted: x#1 as req-3' <<< "$AN_OUT" && echo yes)|${AN_OUT##*$'\n'}"

finish
