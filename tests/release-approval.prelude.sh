# The world and the helpers both parts of the release approval card's suite share (hooks/session-poker.sh `release-approval` and `reply`,
# payload/scripts/card.sh `early`). Sourced by release-approval.test.sh and release-approval-2.test.sh after resolve-roots.sh and assert.sh; not a suite.
#
# FIXTURE FIDELITY: a real repository on `wave/01-fixture`, base B, a code commit C, then the release text's commit R touching CHANGELOG.md alone;
# a double wave plan the real gate admits at Steps 6 to 8, every proof an event in the shape `proof_event` appends, five reading records, one
# carrying an S3 finding. T1 and T2 are landed; T3 waits on `approval:merge`; the second criterion has no proof.

# A helper is found beside this file; one that does not load stops the suite before the world is built.
RA_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
for RA_HELPER in lib/bound-marker lib/roster-row lib/swept-marker lib/live-answer; do
  [ -r "$RA_HERE/$RA_HELPER.sh" ] && . "$RA_HERE/$RA_HELPER.sh" \
    || { echo "release-approval.prelude.sh: cannot load $RA_HERE/$RA_HELPER.sh" >&2; exit 1; }
done

POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
CARD="${BIONIC_CARD_UNDER_TEST:-${BIONIC_HOOKS_DIR}/../payload/scripts/card.sh}"
FC_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
S46_LIB="${FC_LIB}/proof.sh"
[ -r "$RA_HERE/session-poker.prelude.sh" ] && . "$RA_HERE/session-poker.prelude.sh" \
  || { echo "release-approval.prelude.sh: cannot load $RA_HERE/session-poker.prelude.sh" >&2; exit 1; }
POKE_BOUND=180

RFC="$(make_repo final)" || { echo "release-approval.prelude.sh: the final fixture was not made" >&2; exit 1; }
git -C "$RFC" config user.email t@example.com; git -C "$RFC" config user.name "Dana Fixture"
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
PFC="$RFC/.bionic/docs/plans/wave-x.plan.md"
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
  rm -f "$FC_REC"/release-approval-*.md "$FC_REC/${RN_W:-review}-results"-*.md "$RFC/.bionic/tmp/owed-$SID.state" "$FC_REC/run.log" \
    "$(roster_of "$RFC")" "$(ack_ledger_of "$RFC")" "$FC_EV"
  fc_page15 > "$PFC"
  printf 'run/v1|ev=dispatch|row=%s|at=\n' T1\|name=implementor T2\|name=implementor T3\|name=orchestrator > "$FC_EV"
  printf 'run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|auditor=CONFIRMED|at=\n' >> "$FC_EV"
  [ -z "${3:-}" ] || "$3" "$PFC" || { echo "fc_plan: the edit $3 failed on $PFC" >&2; exit 2; }
  { printf 'run/v1|ev=step|n=%s|at=\n' 4 5 6 7 8
    { printf 'run/v1|ev=approval|key=step3|by=fixture|at=2026-09-22T00:00Z\n'
      /usr/bin/grep -q '|ev=published|row=T1|' "$FC_SEED" 2>/dev/null || printf 'run/v1|ev=published|row=T1|commit=%s|at=2026-10-12T10:00:00Z\n' "$FC_C"
      printf 'run/v1|ev=published|row=T2|commit=%s|at=2026-10-12T13:00:00Z\n%s\n' "$FC_R" "$1"; cat "$FC_SEED" 2>/dev/null
    } | awk -F'|' 'NF { a = $NF; sub(/^at=/, "", a); printf "%s\t%06d\t%s\n", a, NR, $0 }' | LC_ALL=C sort -t "$(printf '\t')" -k1,1 -k2,2n | cut -f3-
    cat "$FC_EV"; } | sed -e "${2:-}" > "$FC_REC/run.log"
  sed -e "${2:-}" "$PFC" > "$PFC.new" && mv "$PFC.new" "$PFC"
  seal_fixture "$PFC" "$FC_REC/run.log"
  bind_marker "$RFC" "$PFC"
}
# The whole suite ran green at R, the head: nothing about the merge is the person's to decide.
FC_GOOD="$(fc_floor "$FC_R")
$(fc_reads "$FC_C")"

# Every reply this suite replays is typed in this session's transcript.
FC_CFG="$TMPROOT/fc-cfg"
FC_PROJ="$FC_CFG/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$FC_LIB" "$RFC")"
mkdir -p "$FC_PROJ" "$FC_CFG/bionic"
printf '80\n' > "$FC_CFG/bionic/share"
printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$RFC" > "$RFC/.bionic/tmp/loaded-$SID.state"
export CLAUDE_CONFIG_DIR="$FC_CFG"; SAID_CFG="$FC_CFG"
FC_TX="$FC_PROJ/$SID.jsonl"
FC_FX="${BIONIC_SCRIPTS_DIR}/tests/fixtures/transcript-move"
fc_typed() {  # <prompt>... -> the transcript holds each as a typed prompt of this session, stamped after every card and ask the suite draws, as a reply to one is
  local t
  cat "$FC_FX/frame.jsonl" > "$FC_TX"
  for t in "$@"; do jq -c --arg t "$t" '.message.content = $t | .timestamp = "2099-01-01T00:00:00.000Z"' "$FC_FX/typed.jsonl" >> "$FC_TX"; done
}
FC_WD='all default'
FC_WR='all recommended'
fc_typed "$FC_WD" "$FC_WR"

# The fixture declares no channel, so an ask prints the no-channel line on stderr; fc_err drops that line by its text.
FC_UNHEARD="$(bash -c '. "$1/owed.sh"; owed_unheard' _ "$FC_LIB")"
fc_err() { /usr/bin/grep -vxF -- "$FC_UNHEARD" "$TMPROOT/fc.err" || true; }
fc_page() {  # [<arg>...] -> FC_RC, FC_OUT (stdout), FC_ERR (stderr) of `release-approval <arg>... <plan>`, as this session
  ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" release-approval "$@" "$PFC" ) > "$TMPROOT/fc.out" 2> "$TMPROOT/fc.err"
  FC_RC=$?; FC_OUT="$(cat "$TMPROOT/fc.out")"; FC_ERR="$(fc_err)"
}
fc_card() {  # <verb> -> FC_RC, FC_OUT, FC_ERR of card.sh <verb> <plan>, run in the repository as this session
  ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$CARD" "$1" "$PFC" ) > "$TMPROOT/fc.out" 2> "$TMPROOT/fc.err"
  FC_RC=$?; FC_OUT="$(cat "$TMPROOT/fc.out")"; FC_ERR="$(fc_err)"
}
fc_pages() { ( cd "$FC_REC" && ls release-approval-*.md 2>/dev/null ) | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//'; }
fc_table() { /usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-$FC_H8.md" 2>/dev/null; }
fc_keys() { fc_table | awk -F'|' '{ for (i = 2; i <= NF; i++) if (index($i, "key=") == 1) print substr($i, 5) }'; }
fc_row() { /usr/bin/grep -E "^\| $1 \|" "$PFC" | awk -F'|' '{ gsub(/^[ \t]+|[ \t]+$/, "", $4); print $4 }'; }
fc_appr() { /usr/bin/grep -h -e "^approved: $1 " -e "^run/v1|ev=approval|key=$1|" "$PFC" "$FC_REC/run.log" 2>/dev/null; }
fc_owed() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_list' _ "$FC_LIB" "$RFC" "$SID" 2>/dev/null | cut -f1; }
fc_owe() { bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_open "$4" "fixture: $4" "poker: fixture item $4"' _ "$FC_LIB" "$RFC" "$SID" "$1"; }
fc_heads() { printf '%s\n' "$FC_OUT" | sed -n -E 's/^(Bottom line|Goals|Tests|Reviews|Findings|Decisions)( — .*)?$/\1/p' | paste -sd'|' -; }
fc_flat() { tr '\n' ' ' | tr -s ' ' | sed 's/ $//'; }
fc_has() { case "$1" in *"$2"*) echo yes ;; esac; }  # <haystack> <needle> -> yes when it holds it
fc_under() {  # <section> -> the page's lines under that section head, to the next blank line
  printf '%s\n' "$FC_OUT" | awk -v h="$1" 'f && $0 == "" { exit } f { print } $0 == h || index($0, h " — ") == 1 { f = 1 }'
}

fc_published() {  # <row> <commit> -> a landing's events: its suites ready, its green verdict at the commit, published
  printf 'run/v1|ev=ready|row=%s|suites=tests/a.test.sh|at=2026-10-12T13:50:00Z\n' "$1"
  printf 'run/v1|ev=verdict|row=%s|commit=%s|suite=a.test.sh|result=green|log=/fixture/%s.log|at=2026-10-12T13:55:00Z\n' "$1" "$2" "$1"
  printf 'run/v1|ev=published|row=%s|commit=%s|kind=land|by=w-%s|why=landed|at=2026-10-12T14:00:00Z\n' "$1" "$2" "$1"
}
