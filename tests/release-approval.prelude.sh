# The world and the helpers both parts of the release approval's suite share (hooks/session-poker.sh `release-approval` and `release`,
# payload/scripts/lib/release-early.sh). Sourced by release-approval-2.test.sh and -3 after resolve-roots.sh and assert.sh; not a suite.
#
# FIXTURE FIDELITY: a real repository on `wave/01-fixture`, base B, a code commit C, then the release text's commit R touching CHANGELOG.md alone;
# a double wave plan the real gate admits at Steps 6 to 8, every proof an event in the shape `proof_event` appends, five reading records, one
# carrying an S3 finding. T1 and T2 are landed; T3 waits on `approval:merge`; the second criterion has no proof.

# A helper is found beside this file; one that does not load stops the suite before the world is built.
RA_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
for RA_HELPER in lib/bound-marker lib/roster-row lib/swept-marker lib/live-answer lib/fixed-reading; do
  [ -r "$RA_HERE/$RA_HELPER.sh" ] && . "$RA_HERE/$RA_HELPER.sh" \
    || { echo "release-approval.prelude.sh: cannot load $RA_HERE/$RA_HELPER.sh" >&2; exit 1; }
done

POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
FC_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
S46_LIB="${FC_LIB}/proof.sh"
[ -r "$RA_HERE/session-poker.prelude.sh" ] && . "$RA_HERE/session-poker.prelude.sh" \
  || { echo "release-approval.prelude.sh: cannot load $RA_HERE/session-poker.prelude.sh" >&2; exit 1; }
POKE_BOUND=180

RFC="$(make_repo final)" || { echo "release-approval.prelude.sh: the final fixture was not made" >&2; exit 1; }
printf '.bionic\n' > "$RFC/.gitignore"
mkdir -p "$RFC/tests" "$RFC/lib" "$RFC/.bionic/docs/plans" "$RFC/.bionic/docs/record/wave-x"
printf '#!/bin/bash\nexit 0\n' > "$RFC/tests/a.test.sh"
printf 'one\n' > "$RFC/lib/x.sh"; printf '# Changelog\n' > "$RFC/CHANGELOG.md"
( cd "$RFC" && git add .gitignore tests lib CHANGELOG.md && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
FC_B="$(git -C "$RFC" rev-parse HEAD)"
FC_C="$(s57_commit "$RFC" lib/x.sh 'T1: the code change')"
FC_R="$(s57_commit "$RFC" CHANGELOG.md 'T2: the release text')"
FC_H8="${FC_R:0:8}"
FC_REC="$RFC/.bionic/docs/record/wave-x"
FC_FID="record/wave-x/adversarial.md#1"
printf 'generic fixture proof\n' > "$RFC/.bionic/docs/record/generic-evidence.md"
fc_record() {  # <name> <question> <scope> [<finding line>] -> a reading record in the readers' grammar
  { printf 'question: %s\nresult: pass\nscope: %s\nreviewed: %s..%s\n' "$2" "$3" "${FC_B:0:10}" "${FC_C:0:10}"
    if [ -n "${4:-}" ]; then printf 'findings: 1\n%s\n' "$4"; else printf 'findings: 0\n'; fi
    printf '\nwhat the reader found\n'; } > "$FC_REC/$1.md"
}
# fc_spent <question> -> the loop's passes of the question spent before 12:00: a failed reading of it, then three
# diagnoses. A later failing reading of the question is then the person's to waive, and the page puts it.
fc_spent() {
  local i
  { printf 'question: %s\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 0\n\nwhat the reader found\n' "$1" "${FC_B:0:10}" "${FC_C:0:10}"; } > "$FC_REC/spent-$1.md"
  fr_proof "$FC_C" "record/wave-x/spent-$1.md" "$1" fail piece 2026-10-12T11:00:00Z
  for i in 1 2 3; do fr_diagnosis "spent-$1-$i" "$1" $((1791802800 + i)) "2026-10-12T11:00:0${i}Z"; done
}
FC_S3='finding: 1 S3 off lib/x.sh:1 a message could be clearer'
fc_record evidence evidence piece
fc_record adversarial adversarial piece "$FC_S3"
fc_record structure structure piece
fc_record adversarial-whole adversarial whole
fc_record structure-whole structure whole
fc_line() {  # <kind> <head> <at> <evidence> [<question> <reader> <result> <scope>] -> a proof event, its fields as proof_event appends them
  printf 'run/v1|ev=proof|kind=%s|head=%s|evidence=%s%s|at=%s\n' "$1" "$2" "$4" "${5:+|question=$5|reader=$6|result=$7|scope=$8}" "$3"
}
fc_floor() { fc_line regression "$1" 2026-10-12T11:00:00Z "record/wave-x/floor.log${2:+|owed=$2}"; }  # <head> [<owed suites>] -> a regression proof at <head>
fc_reads() {  # <head> -> the five readings a double wave plan is dealt, at <head>
  fc_line review "$1" 2026-10-12T12:00:00Z record/wave-x/evidence.md evidence w-read pass piece
  fc_line review "$1" 2026-10-12T12:00:00Z record/wave-x/adversarial.md adversarial w-read pass piece
  fc_line review "$1" 2026-10-12T12:00:00Z record/wave-x/structure.md structure w-read pass piece
  fc_line review "$1" 2026-10-12T12:00:00Z record/wave-x/adversarial-whole.md adversarial w-read pass whole
  fc_line review "$1" 2026-10-12T12:00:00Z record/wave-x/structure-whole.md structure w-read pass whole
}
PFC="$RFC/.bionic/docs/plans/wave-x.plan.md"; FC_LOG=""  # fc_plan sets FC_LOG once the page exists
# fc_plan's second argument is a sed edit over the page and the log; the third, a function given the page's path, edits the page and FC_EV.
# fc_owed_now leaves the pending criterion owed now and never run, which the gate refuses at Step 6.
FC_SEED="$TMPROOT/fc-seed.log"; FC_EV="$TMPROOT/fc-ev.log"
fc_owed_now() {  # <page> -> the page with the pending criterion's task taken away, so it is owed now
  sed 's/^\(| — | AC-1\.2 | .*\)| 9 |$/\1| — |/' "$1" > "$1.new" && mv "$1.new" "$1"
}
fc_page15() {  # -> PFC, the run's page at 15
  printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: build\nrigor: double\nscale: wave\n'
  printf 'deploy_target: none\nuse_worktree: false\nhas_ui: false\nwalk: exempt\nrelease: 1.0.0\nworking-branch: wave/01-fixture\n'
  printf 'base-sha: %s\nadrs: none — no decision this run\nintegration-branch: main\n---\n# plan\n\n## Tasks\n\n' "$FC_B"
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
  printf '| T1 | 4 | build | the x writer | — | 30 | REQ-1 | lib/x.sh | — |\n| T2 | 7 | doc | the release 1.0.0 | — | 30 | REQ-1 | CHANGELOG.md | — |\n'
  printf '| T3 | 8 | integrate | merge into main | approval:merge | 10 | REQ-1 | — | — |\n\n## Test design\n\n'
  printf '| Requirement | Criterion | Test type | Test | Fails when | Task |\n|---|---|---|---|---|---|\n'
  printf '| — | AC-1.1 | T1 | — | the planted defect this eval must go red on | — |\n| — | AC-1.2 | T1 | — | a second planted defect | 9 |\n\n'
}
fc_plan() {  # <events> [<sed edit>] [<edit function>] -> PFC at current: 8, bound to this session; the record and the ledger cleared
  fc_page15 > "$PFC"; FC_LOG="$(run_log "$PFC")"
  rm -f "$FC_REC"/release-approval-*.md "$FC_REC/${RN_W:-review}-results"-*.md "$RFC/.bionic/tmp/owed-$SID.state" "$FC_LOG" \
    "$(roster_of "$RFC")" "$(ack_ledger_of "$RFC")" "$FC_EV"
  printf 'run/v1|ev=dispatch|row=%s|at=\n' T1\|name=implementor T2\|name=implementor T3\|name=orchestrator > "$FC_EV"
  printf 'run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|auditor=CONFIRMED|at=\n' >> "$FC_EV"
  [ -z "${3:-}" ] || "$3" "$PFC" || { echo "fc_plan: the edit $3 failed on $PFC" >&2; exit 2; }
  { printf 'run/v1|ev=step|n=%s|at=\n' 4 5 6 7 8
    { printf 'run/v1|ev=approval|key=step3|by=fixture|at=2026-09-22T00:00Z\n'
      /usr/bin/grep -q '|ev=published|row=T1|' "$FC_SEED" 2>/dev/null || printf 'run/v1|ev=published|row=T1|commit=%s|at=2026-10-12T10:00:00Z\n' "$FC_C"
      printf 'run/v1|ev=published|row=T2|commit=%s|at=2026-10-12T13:00:00Z\n%s\n' "$FC_R" "$1"; cat "$FC_SEED" 2>/dev/null
    } | awk -F'|' 'NF { a = $NF; sub(/^at=/, "", a); printf "%s\t%06d\t%s\n", a, NR, $0 }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1 -k2,2n | cut -f3-
    cat "$FC_EV"; } | sed -e "${2:-}" > "$FC_LOG"
  sed -e "${2:-}" "$PFC" > "$PFC.new" && mv "$PFC.new" "$PFC"
  seal_fixture "$PFC" "$FC_LOG"
  bind_marker "$RFC" "$PFC"
}
# The whole suite ran green at R, the head: nothing about the merge is the person's to decide.
FC_GOOD="$(fc_floor "$FC_R")
$(fc_reads "$FC_C")"

# The suite runs under a config of its own.
FC_CFG="$TMPROOT/fc-cfg"; mkdir -p "$FC_CFG/bionic"
printf '80\n' > "$FC_CFG/bionic/share"
export CLAUDE_CONFIG_DIR="$FC_CFG"

# The fixture declares no channel, so an ask prints the no-channel line on stderr; fc_err drops that line by its text.
FC_UNHEARD="$(bash -c '. "$1/owed.sh"; owed_unheard' _ "$FC_LIB")"
fc_err() { /usr/bin/grep -vxF -- "$FC_UNHEARD" "$TMPROOT/fc.err" || true; }
fc_page() {  # [<arg>...] -> FC_RC, FC_OUT (stdout), FC_ERR (stderr) of `release-approval <arg>... <plan>`, as this session
  ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" release-approval "$@" "$PFC" ) > "$TMPROOT/fc.out" 2> "$TMPROOT/fc.err"
  FC_RC=$?; FC_OUT="$(cat "$TMPROOT/fc.out")"; FC_ERR="$(fc_err)"
}
fc_pages() { ( cd "$FC_REC" && ls release-approval-*.md 2>/dev/null ) | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//'; }
fc_table() { /usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-$FC_H8.md" 2>/dev/null; }
fc_keys() { fc_table | awk -F'|' '{ for (i = 2; i <= NF; i++) if (index($i, "key=") == 1) print substr($i, 5) }'; }
fc_appr() { /usr/bin/grep -h -e "^approved: $1 " -e "^run/v1|ev=approval|key=$1|" "$PFC" "$FC_LOG" 2>/dev/null; }
fc_owed() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_list' _ "$FC_LIB" "$RFC" "$SID" 2>/dev/null | cut -f1; }
fc_flat() { tr '\n' ' ' | tr -s ' ' | sed 's/ $//'; }
fc_has() { case "$1" in *"$2"*) echo yes ;; esac; }  # <haystack> <needle> -> yes when it holds it
fc_facts() {  # <kind> -> each fact the print holds of that kind, one a line, without its `<kind>: `
  printf '%s\n' "$FC_OUT" | awk -v k="$1: " 'index($0, k) == 1 { print substr($0, length(k) + 1) }'
}
fc_under() {  # <Tests|Reviews|Findings> -> the facts of the kinds that answer for it, one a line
  case "$1" in
    Tests) set -- acceptance regression run before standing-red measure overrun slow-suite ;;
    Reviews) set -- review ;;
    Findings) set -- finding finding-carried finding-fixed finding-unlogged finding-unstated ;;
  esac
  for k; do fc_facts "$k"; done
}

fc_published() {  # <row> <commit> -> a landing's events: its suites ready, its green verdict at the commit, published
  printf 'run/v1|ev=ready|row=%s|suites=tests/a.test.sh|at=2026-10-12T13:50:00Z\n' "$1"
  printf 'run/v1|ev=verdict|row=%s|commit=%s|suite=a.test.sh|result=green|log=/fixture/%s.log|at=2026-10-12T13:55:00Z\n' "$1" "$2" "$1"
  printf 'run/v1|ev=published|row=%s|commit=%s|kind=land|by=w-%s|why=landed|at=2026-10-12T14:00:00Z\n' "$1" "$2" "$1"
}

gc() { /usr/bin/grep -c "$@"; }
fc_nrel() { fc_appr release | gc .; }  # -> how many release approvals stand
fc_release() { poke "$RFC" release 1.0.0; }
# fc_approved -> the release approved at the working head and its ask closed, as release does before its push; RC its status.
fc_approved() {
  bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_event "$2" release by=fixture "head=$3" "said=release 1.0.0"' _ \
    "$FC_LIB" "$PFC" "$(git -C "$RFC" rev-parse --verify -q refs/heads/wave/01-fixture)" && fc_on_log owed_close approve:release release; RC=$?
}
fc_changelog() { s57_commit "$RFC" CHANGELOG.md '## 1.0.0 — the fixture release' >/dev/null; }
fc_ap() { poke "$RFC" approve "$@"; }
fc_inplace() { "${@:2}" "$1" > "$1.new" && mv "$1.new" "$1"; }  # <file> <command>...: the file run through the command
fc_after_t2() { fc_inplace "$1" awk -v r="$2" '{ print } /^\| T2 \|/ { print r }'; }  # <page> <row>: the row added after T2
# The orchestrator's calls: fc_calls <sort> -> the calls of that sort the print holds, one a line, without the sort.
fc_calls() { fc_facts call | awk -v s="$1 · " 'index($0, s) == 1 { print substr($0, length(s) + 1) }'; }
fc_deferred() { for f; do printf 'run/v1|ev=finding|ref=%s|severity=S3|reach=on|to=deferred|title=t|at=2026-10-12T12:10:00Z\n' "$f"; done; }  # <ref>... -> the log line of a deferred S3 finding for each
fc_out() { printf '%s\n' "$FC_OUT" | "$@"; }  # <command> [<arg>...] -> the print through it
fc_carried() { fc_facts finding-carried; }  # -> the carried findings, one a line
fc_decisions() { fc_facts decision; fc_facts aside; }  # -> the decisions, then the asks in the person's own words
fc_decision() { fc_decisions | awk -v w="$1" 'index($0, w) { print; exit }'; }  # <words> -> the one decision holding them
# fc_ask <key> <its text> -> the ask opened in the run's log, as a landing over its budget opens one
fc_on_log() { ( cd "$RFC" && bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" "${@:4}"' _ "$FC_LIB" "$RFC" "$PFC" "$@" ) 2>/dev/null; }  # <owed.sh function> [<arg>...] over the run's log
fc_relask() { BIONIC_NOW_EPOCH=1767261600 fc_on_log owed_open --answers approved approve:release "approve: release" r >/dev/null; }
fc_ask() { fc_on_log owed_open "$1" "budget: ${1#budget:}" "$2" >/dev/null; }
# fc_answers <decision> -> its answers, `<answer>: <what it does>`, one a line: a numbered decision's after its key,
# an ask's after its text
fc_answers() { printf '%s\n' "$1" | awk -F' · ' '{ for (i = ($1 ~ /^[0-9]+\. / ? 3 : 2); i <= NF; i++) print $i }'; }
fc_show() { printf '%s\n' "$OUT" | sed 's/^/    | /' | head -8; }
fc_reset() { git -C "$RFC" reset -q --hard "$FC_R"; }
fc_unpage() { rm -f "$FC_REC"/release-approval-*.md "$@"; }
fc_in() { ( cd "$RFC" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$@" ); }
fc_early() { fc_in -c '. "$1/loader.sh" && . "$1/release-early.sh" && release_early "$2"' _ "$FC_LIB" "$PFC"; }  # -> release_early over PFC, as this session
fc_tests() { fc_under Tests | fc_flat; }
FC_READER="$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh"
fc_lib() { bash -c '. "$1/roots.sh"; . "$1/proof.sh"; '"$1" _ "$FC_LIB" "$PFC" "$RFC" "${@:2}" 2>/dev/null; }  # <script> [<arg>...] -> its output with lib/proof.sh loaded: $2 the plan, $3 the repo, $4... the args
fc_copy() { mkdir -p "$1/payload" && cp -R "$BIONIC_HOOKS_DIR" "$1/hooks" && cp -R "$BIONIC_HOOKS_DIR/../payload/scripts" "$1/payload/scripts"; }  # <dir> -> a copy of the code under test there, to plant a defect in
fc_aw() { fc_record adversarial-whole adversarial whole "$@"; }
cv_mark() { fc_under Reviews | awk -v q="$1 — " 'index($0, q) { print $1; exit }'; }
fc_sdec() { fc_facts finding | fc_flat; }  # -> the findings awaiting the person's decision, flat
fc_t6_row() {  # <page> -> the page with T6's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T6 | 4 | build | fix the x message · born: review | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T6|name=implementor|at=\n' >> "$FC_EV"
}
# A fix landed past the head, off the head's line until a section moves the head to it.
FC_F6="$(s57_commit "$RFC" lib/x.sh 'T6: the fix that greens a')"; fc_reset
# The covered world's page is printed once, acting, before any section: every section whose control is that world reads
# its output, its exit and the records it wrote from here, so no section prints the same page again to read one more line.
setup_section "the covered world's page, printed once"
FC_GOOD_REC="$TMPROOT/fc-good"; mkdir -p "$FC_GOOD_REC"
fc_plan "$FC_GOOD"; fc_page; FC_GOOD_RC="$FC_RC"; FC_GOOD_OUT="$FC_OUT"
for f in hand-acts.md "release-approval-$FC_H8.md"; do [ ! -f "$FC_REC/$f" ] || cp "$FC_REC/$f" "$FC_GOOD_REC/"; done
fc_good() {  # -> FC_RC, FC_OUT and the hand acts' record as that one print left them
  FC_RC="$FC_GOOD_RC"; FC_OUT="$FC_GOOD_OUT"
  rm -f "$FC_REC/hand-acts.md"; [ ! -f "$FC_GOOD_REC/hand-acts.md" ] || cp "$FC_GOOD_REC/hand-acts.md" "$FC_REC/"
}
# fails-when: the kept page holds other lines than the print gave, or no fact line at all.
expect_eq "GOOD-0 precondition: the covered world's page prints (exit 0), one plain line a fact, its regression among them, and the kept page opens with the same lines" "0|yes|0|yes" \
  "$FC_GOOD_RC|$(fc_has "$FC_GOOD_OUT" $'\nregression: ')|$(printf '%s\n' "$FC_GOOD_OUT" | /usr/bin/grep -vc '^[a-z-]*: ')|$([ "$(head -n "$(printf '%s\n' "$FC_GOOD_OUT" | wc -l)" "$FC_GOOD_REC/release-approval-$FC_H8.md" 2>/dev/null)" = "$FC_GOOD_OUT" ] && echo yes)"
fc_unpage
