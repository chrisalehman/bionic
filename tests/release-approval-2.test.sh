#!/bin/bash
# tests/release-approval-2.test.sh — release approval card, part 2: the merge's proof, and the settlement the release approval writes.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/release-approval.prelude.sh"

# What the card counts it lists in the record its draw writes, one section a kind (`card.sh release-kinds`).
FC_FACTS="$FC_REC/release-facts.md"
gc() { /usr/bin/grep -c "$@"; }
fc_nrel() { fc_appr release | gc .; }  # -> how many release approvals stand
fc_retype() { fc_typed "$FC_WD" "$FC_WR" "$@"; }  # the transcript back to the two whole answers
fc_reply() { poke "$RFC" reply; }
fc_changelog() { s57_commit "$RFC" CHANGELOG.md '## 1.0.0 — the fixture release' >/dev/null; }
fc_ap() { poke "$RFC" approve "$@"; }
fc_inplace() { "${@:2}" "$1" > "$1.new" && mv "$1.new" "$1"; }  # <file> <command>...: the file run through the command
fc_after_t2() { fc_inplace "$1" awk -v r="$2" '{ print } /^\| T2 \|/ { print r }'; }  # <page> <row>: the row added after T2
fc_entries() { awk -v k="$1" '/^## / { f = ($2 == k); next } f && /^- / { print substr($0, 3) }' "$2" 2>/dev/null; }  # <kind> <record>
fc_facts() { fc_entries "$1" "$FC_FACTS"; }  # <kind> -> the entries the card's record lists under that kind, one a line
# The orchestrator's calls: fc_calls <sort> -> the entries calls.md lists under that sort; fc_call_lines -> their
# section on the card, its line folded.
fc_calls() { fc_entries "$1" "$FC_REC/calls.md"; }
fc_deferred() { for f; do printf 'run/v1|ev=finding|ref=%s|severity=S3|reach=on|to=deferred|title=t|at=2026-10-12T12:10:00Z\n' "$f"; done; }  # <ref>... -> the log line of a deferred S3 finding for each
fc_out() { printf '%s\n' "$FC_OUT" | "$@"; }  # <command> [<arg>...] -> the card through it
fc_call_lines() { fc_out awk 'f && $0 == "" { exit } index($0, "Orchestrator'"'"'s calls — ") == 1 { f = 1 } f'; }
fc_count() { fc_out gc -x -- "$1 — record/wave-x/release-facts.md"; }  # <n noun> -> 1 when the card prints that count line
# fc_carried -> the card's carried findings, one a line, as drawn under Findings' "Carried as known limits"
fc_carried() { fc_under Findings | awk 'f && !/^  / { exit } f { print } $0 == "Carried as known limits" { f = 1 }'; }
# The card's decisions, first on it: from the line under the opening line to the first blank line.
fc_decisions() { fc_out awk 'NR > 2 && $0 == "" { exit } NR > 2 { print }'; }
# fc_decision <words> -> the one decision whose lines, joined, hold <words>: its heading and the lines under it
fc_decision() {
  fc_decisions | awk -v w="$1" '
    function done() { if (b != "" && index(f, w)) printf "%s", b; b = ""; f = "" }
    /^[0-9]+\. |^- Not by reply: / { done() }
    { b = b $0 "\n"; t = $0; sub(/^ +/, "", t); f = f " " t }
    END { done() }'
}
# fc_ask <key> <its text> -> the ask opened in the run's log, as a landing over its budget opens one
fc_on_log() { ( cd "$RFC" && bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" "${@:4}"' _ "$FC_LIB" "$RFC" "$PFC" "$@" ) 2>/dev/null; }  # <owed.sh function> [<arg>...] over the run's log
fc_relask() { BIONIC_NOW_EPOCH=1767261600 fc_on_log owed_open --answers approved approve:release "approve: release" r >/dev/null; }
fc_typed_id() { jq -c --arg t "$1" --arg u "$2" --arg s "${3:-2099}-01-01T00:00:00.000Z" '.message.content = $t | .timestamp = $s | .uuid = $u' "$FC_FX/typed.jsonl" >> "$FC_TX"; }  # <answer> <uuid> [<year>], appended
fc_ask() { fc_on_log owed_open "$1" "budget: ${1#budget:}" "$2" >/dev/null; }
# fc_answers <decision> -> its answer lines, `- <answer>: <what it does>` on the card, each joined with the lines it
# wraps onto and read without its dash
fc_answers() { printf '%s\n' "$1" | awk '/^   - / { if (a != "") print a; a = substr($0, 6); next } /^     / && a != "" { t = $0; sub(/^ +/, "", t); a = a " " t } END { if (a != "") print a }'; }
fc_show() { printf '%s\n' "$OUT" | sed 's/^/    | /' | head -8; }
fc_reset() { git -C "$RFC" reset -q --hard "$FC_R"; }
fc_unpage() { rm -f "$FC_REC"/release-approval-*.md "$@"; }
fc_in() { ( cd "$RFC" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$@" ); }
fc_tests() { fc_under Tests | fc_flat; }
FC_READER="$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh"
# The covered world's card is drawn once, acting, before any section: every section whose control is that world reads
# its output, its exit and the records it wrote from here, so no section draws the same card again to read one more line.
setup_section "the covered world's card, drawn once"
FC_GOOD_REC="$TMPROOT/fc-good"; mkdir -p "$FC_GOOD_REC"
fc_plan "$FC_GOOD"; fc_page; FC_GOOD_RC="$FC_RC"; FC_GOOD_OUT="$FC_OUT"
for f in release-facts.md calls.md hand-acts.md; do [ ! -f "$FC_REC/$f" ] || cp "$FC_REC/$f" "$FC_GOOD_REC/"; done
fc_good() {  # -> FC_RC, FC_OUT and the card's records as that one draw left them
  local f; FC_RC="$FC_GOOD_RC"; FC_OUT="$FC_GOOD_OUT"
  for f in release-facts.md calls.md hand-acts.md; do rm -f "$FC_REC/$f"; [ ! -f "$FC_GOOD_REC/$f" ] || cp "$FC_GOOD_REC/$f" "$FC_REC/"; done
}
expect_eq "GOOD-0 precondition: the covered world's card renders (exit 0), its Tests block and its record written" "0|yes|yes" \
  "$FC_GOOD_RC|$(fc_has "$FC_GOOD_OUT" 'whole suite: ')|$([ -s "$FC_GOOD_REC/release-facts.md" ] && echo yes)"
fc_unpage

section "§JUDGE: the Tests block prints the full pass's state and the head's proof, and the release approval settles a head no pass proved"
# fails-when: the page reads covered or green over a whole run behind the head, names a suite still owed, or leaves landings uncounted;
# a merge decision apart from the release is put; the reply writes no settlement at the head; or `current 8 --check` passes before it, or refuses after.
FC_F6="$(s57_commit "$RFC" lib/x.sh 'T6: the fix that greens a')"
fc_published T6 "$FC_F6" > "$FC_SEED"
fc_t6_row() {  # <page> -> the page with T6's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T6 | 4 | build | fix the x message · born: review | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T6|name=implementor|at=\n' >> "$FC_EV"
}
fc_judge_plan() {  # <floor's owed suites> -> PFC: the whole run at C left <suites> red
  fc_plan "$(fc_floor "$FC_C" "$1")
$(fc_reads "$FC_C")
run/v1|ev=born|row=T6|reason=review S3 off|finding=record/wave-x/adversarial.md#1|at=2026-10-12T12:45:00Z" "" fc_t6_row
}
fc_settle() { fc_appr settlement; }
fc_dec() { fc_table | /usr/bin/grep -F "|key=approve:$1|" | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p'; }  # <name> -> its decision's number
fc_judge_plan a.test.sh
expect_eq "JUDGE-00 precondition: the page stands at 15 with no State, and T6's row and landing are the run's" \
  "15|0|state=landed|commit=$FC_F6" "$(sed -n 's/^canonical_sdlc_version: //p' "$PFC")|$(gc '^## SDLC State' "$PFC")|$(bash "$FC_READER" "$PFC" status T6 | /usr/bin/grep -E '^(state|commit)=' | paste -sd'|' -)"
fc_page --preview
expect_contains "JUDGE-0 precondition: the Tests section renders the whole-suite line" "whole suite: " "$(fc_under Tests)"
expect_contains "JUDGE-1 a red the whole run left and a later landing greened: the page sets the run in the head's place, the two landings since counted, the red named with the landing that greened it" "✅ whole suite: no whole run at ${FC_F6:0:8}: in its place ?/? at ${FC_C:0:8}, 2 landings since; red there: a.test.sh green since at ${FC_F6:0:8} (T6)" "$(fc_tests)"
expect_eq "JUDGE-1b …and the word red is on the line, never covered" "1|0" "$(fc_under Tests | fc_flat | gc -w 'red')|$(fc_under Tests | fc_flat | gc 'covered')"
expect_eq "JUDGE-1c …and the release is the one approval the merge asks: no merge decision apart from it" "yes|" \
  "$(fc_has "$(fc_decisions | fc_flat)" 'Release 1.0.0')|$(fc_has "$(fc_decisions | fc_flat)" 'Merge without')"
fc_reset
rm -f "$FC_SEED"
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")"
fc_page --preview
expect_contains "JUDGE-2 the control: no landing greened it, the page marks the run in the head's place red, its red not since, one landing since" "✖️ whole suite: no whole run at ${FC_R:0:8}: in its place ?/? at ${FC_C:0:8}, 1 landing since; red there: a.test.sh not since" "$(fc_tests)"
expect_contains "JUDGE-2b …names the suite the whole run left red, and its exit" "needs: the pass — a fix row for a.test.sh, then the pass" "$(fc_tests)"
expect_absent "JUDGE-2c …and does not read covered" "covered" "$(fc_tests)"
expect_contains "JUDGE-2d …and the card puts its decisions, the release among them" "Release 1.0.0" "$(fc_decisions | fc_flat)"
fc_unpage
# fails-when: the printer reads green only at the pass's own head, so the card asks the merge at a docs head.
# ck_ans -> the checked advance's answer from RC and OUT: 0 advance, 1 refuse, x<exit> a check that exited non-zero.
ck_ans() {
  case "$RC:$(printf '%s\n' "$OUT" | awk 'index($0, "--check: would advance") { print "advance"; exit }
      index($0, "--check: would refuse") { print "refuse"; exit }')" in
    0:advance) printf 0 ;; 0:refuse) printf 1 ;; *) printf 'x%s' "$RC" ;;
  esac
}
fc_lib() { bash -c '. "$1/roots.sh"; . "$1/proof.sh"; '"$1" _ "$FC_LIB" "$PFC" "$RFC" "${@:2}" 2>/dev/null; }  # <script> [<arg>...] -> its output with lib/proof.sh loaded: $2 the plan, $3 the repo, $4... the args
fc_c8() { poke "$RFC" current 8 --check; }
ck_said() { [ "$(ck_ans)" = 0 ] || printf '      current 8 --check said: %s\n' "$(printf '%s\n' "$OUT" | tail -4)"; }
fc_copy() { cp -R "$BIONIC_HOOKS_DIR" "$1/hooks" && cp -R "$BIONIC_HOOKS_DIR/../payload/scripts" "$1/payload/scripts"; }
fc_aw() { fc_record adversarial-whole adversarial whole "$@"; }
fc_mu() { fc_lib 'proof_merge_ask "$2" "$3" "$4"; echo "rc=$?"' "$1" | paste -sd'|' -; }  # <head> -> its line, then rc=
fc_plan "$FC_GOOD"
FC_J4="$(s57_commit "$RFC" README.md 'prose past the whole run')"
fc_page; FC_J4T="$(/usr/bin/grep '^release-approval/v1|dec=' "$FC_REC/release-approval-${FC_J4:0:8}.md" 2>/dev/null)"
expect_eq "JUDGE-4 precondition: one docs commit past the whole run, the card renders (exit 0) and its table holds the release approval" "0|yes" "$FC_RC|$(fc_has "$FC_J4T" '|key=approve:release|')"
expect_contains "JUDGE-4b the Tests line sets the whole run in the head's place, marked green, the landing since counted" "✅ whole suite: no whole run at ${FC_J4:0:8}: in its place ?/? at ${FC_R:0:8}, 1 landing since" "$(fc_tests)"
FC_J4M="$(fc_mu "$FC_J4")"; fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
expect_eq "JUDGE-4d …proof_merge_ask exits 1 at that head, printing nothing; over a whole run at B it asks at the code head C, naming the commit no run proved and T1, whose landing the log holds" "rc=1|1 of 1 landing not covered since green at ${FC_B:0:8}: ${FC_C:0:8}; commit ${FC_C:0:12} (row T1) is not proved: no run of its row's suites is recorded at it|rc=0" "$FC_J4M|$(fc_mu "$FC_C")"
fc_plan "$FC_GOOD"; fc_page; fc_typed "$FC_WD"
fc_reply; FC_J4_REPLY="$RC"
fc_c8; FC_WN_GREEN="$(ck_ans)"
FC_WD_GREEN=no; [ -z "$(fc_settle)" ] || FC_WD_GREEN=yes
expect_eq "JUDGE-4e …the reply that takes every default replays (exit 0), approving the release with no settlement, and current 8 --check is admitted (exit 0)" "0|1||0" "$FC_J4_REPLY|$(fc_nrel)|$(fc_settle)|$(ck_ans)"
ck_said
fc_reset; fc_retype; fc_unpage
fc_published T1 "$FC_C" > "$FC_SEED"
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
fc_page
FC_J3N="$(fc_dec release)"
fc_c8
FC_J3_PRE="$RC|$OUT"
expect_eq "JUDGE-3 precondition: the head is past the whole run, the card renders (exit 0) and its table holds the release approval" "0|yes" "$FC_RC|$([ -n "$FC_J3N" ] && echo yes)"
expect_contains "JUDGE-3b …current 8 --check refuses before any reply, naming the release approval's number on the page as the exit" "needs: the user — reply ${FC_J3N:-<n>} on the release card (" "$FC_J3_PRE"
FC_J3W="${FC_J3N:-0} withhold, rest default"
fc_typed "$FC_J3W"
fc_reply
expect_eq "JUDGE-3d a reply that withholds the release and takes every other default replays (exit 0), writing no release line and no settlement" "0||" "$RC|$(fc_appr release)|$(fc_settle)"
fc_c8; FC_WN_COV="$(ck_ans)"
expect_eq "JUDGE-3e …and current 8 --check still refuses (exit 0: would refuse), on the regression alone" "1|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc -E '^regression	unproved	')"
expect_contains "JUDGE-3f …naming the person's exit" "or wait for the pass" "$OUT"
fc_page
FC_J3N="$(/usr/bin/grep -F '|key=approve:release|' "$FC_REC/release-approval-$FC_H8-2.md" 2>/dev/null | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p')"
FC_J3M="${FC_J3N:-0} approve"
fc_typed "$FC_J3M"
fc_reply
expect_eq "JUDGE-3g the card put again asks the release first, and reply ${FC_J3M} replays it (exit 0)" "1|0" "${FC_J3N:-}|$RC"
expect_regex "JUDGE-3h AC-4.3 …writing the settlement at the working head, resting on the whole run and each landing since, with the user's words" "^run/v1\\|ev=approval\\|key=settlement\\|by=$GIT_AUTHOR_NAME\\|head=$FC_R\\|rests=$FC_B,$FC_C,$FC_R\\|said=$FC_J3M\\|v=[^|]+\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z\$" "$(fc_settle | log_untag)"
expect_eq "JUDGE-3i …closing the release's ask on the person's ledger" "" "$(fc_owed | /usr/bin/grep -x 'approve:release')"
FC_WD_COV=no; [ -z "$(fc_settle)" ] || FC_WD_COV=yes
fc_c8; FC_WY_COV="$(ck_ans)"
expect_eq "JUDGE-3j …after which current 8 --check passes (exit 0)" "0" "$(ck_ans)"
ck_said
s57_commit "$RFC" README.md 'prose past the approval' >/dev/null
fc_c8
expect_eq "JUDGE-3k the head moves past it by prose: the release still holds, the settlement is stale, and current 8 --check refuses on the regression again" "1|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc -E '^regression	unproved	')"
fc_reset
fc_retype
fc_unpage
# fails-when: the Tests block filters the record's runs to the planned ones, so the unplanned run or the merged one is
# absent; or it drops the landings since the last whole run.
fc_run() { printf 'run/v1|ev=run|log=record/wave-x/%s.log|head=%s|dirty=0|rc=0|sha256=0|starter=orchestrator|%s|at=2026-10-12T10:%s:00Z\n' "$@"; }  # <log> <head> <answer fields> <minute>
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")
$(fc_run point-T5 "$FC_B" answers=T5 10)
$(fc_run unplanned "$FC_B" 'answers=unplanned|reason=a shared file changed' 20)
$(fc_run merged "$FC_B" 'answers=T9,T10|why=one run serves both' 30)"
fc_page; FC_J5="$(fc_tests)"; FC_J5R="$(fc_facts run | fc_flat)"
expect_eq "JUDGE-5 AC-4.5 AC-9.1 the record names each run with its head and what it answered, the reason or the why, the Tests block counts them in one line and the landings since in one more, with no suite list" \
  "0|yes|yes|yes|1|yes||" "$FC_RC|$(fc_has "$FC_J5R" "run ${FC_B:0:8} rc=0 answers=T5")|$(fc_has "$FC_J5R" "answers=unplanned reason=a shared file changed")|$(fc_has "$FC_J5R" "answers=T9,T10 why=one run serves both")|$(fc_count "$(fc_facts run | gc .) runs behind the whole-suite line")|$(fc_has "$FC_J5" "2 landings since the whole run: 1 green, 0 red, 0 with no run, 1 prose or release")|$(fc_has "$FC_J5" "suites=")|$(fc_has "$FC_J5" "answers=T5")"

section "§IN-PLACE: with no whole run at the head the Tests line names what stands in its place: the last whole run's count and head, the landings since, and each of its reds with the landing that ran it green since"
# fails-when: the line names no count, or reads the whole suite red when every red of the floor ran green since; or a batch commit is named by one of its rows.
printf 'head=%s dirty=0\nPASS: b.test.sh\nGating: 2 passed, 1 failed\nFailed:\n    - tests/a.test.sh (rc=1)\nrc=1\n' "$FC_C" > "$FC_REC/floor.log"
IP_L="$(s57_commit "$RFC" lib/x.sh 'T5: the fix that greens a')"
ip_landed() {  # <commit> <row>... -> each row's landing at <commit>, green on a.test.sh, published there
  local c="$1" r; shift
  for r in "$@"; do fc_published "$r" "$c"; done
}
ip_t5_row() {  # <page> -> the page with T5's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T5 | 4 | build | fix the a red · born: regression | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T5|name=implementor|at=\n' >> "$FC_EV"
}
ip_plan() { fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")" "" ip_t5_row; }
ip_whole() { bash -c '. "$1/roots.sh"; . "$1/proof.sh"; proof_whole_text "$2" "$3"' _ "${2:-$FC_LIB}" "$PFC" "$RFC" 2>/dev/null; }  # [<head>] [<lib>] -> the whole-run line
ip_line() {  # -> the card's whole-suite line from its mark, joined with the lines it is split onto
  fc_under Tests | awk 'on && /^[a-z]/ { s = s " " $0; next } on { exit }
    index($0, "whole suite: ") { s = $0; sub(/^ +/, "", s); on = 1 } END { print s }'
}
ip_landed "$IP_L" T5 > "$FC_SEED"; ip_plan
IP_WANT="no whole run at ${IP_L:0:8}: in its place 2/3 at ${FC_C:0:8}, 2 landings since; red there: a.test.sh green since at ${IP_L:0:8} (T5)"
expect_eq "ip0 precondition: the floor's log counts 2/3 with a.test.sh red, and the head is two first-parent commits past it" "a.test.sh|2/3|2" \
  "$(bash -c '. "$1/proof.sh"; proof_floor_owed "$2"; proof_floor_owed "$2" count' _ "$FC_LIB" "$FC_REC/floor.log" | paste -sd'|' -)|$(git -C "$RFC" rev-list --first-parent --count "$FC_C..$IP_L")"
fc_page --preview; IP_CARD="$(ip_line)"
expect_nonempty "ip1 precondition: the card renders its whole-suite line" "$IP_CARD"
expect_contains "(ip1) the Tests line reads no whole run at <h8>: in its place 2/3 at <F8>, 2 landings since; red there: a.test.sh green since at <L8> (T5)" "whole suite: $IP_WANT" "$IP_CARD"
expect_eq "(ip2) no ✖️ whole suite line when every red of the floor ran green since" "✅ whole suite: $IP_WANT|" "$IP_CARD|$(fc_has "$IP_CARD" '✖️')"
IP_M="$TMPROOT/ip-mut"; mkdir -p "$IP_M/payload"
fc_copy "$IP_M"
ip_mutant() {  # <sed program> -> the copy's proof.sh is the real one under <sed program>; prints 1 when that changed it
  sed "$1" "$FC_LIB/proof.sh" > "$IP_M/payload/scripts/lib/proof.sh"
  cmp -s "$FC_LIB/proof.sh" "$IP_M/payload/scripts/lib/proof.sh" && echo 0 || echo 1
}
ip_mut_card() { local p="$POKER"; POKER="$IP_M/hooks/session-poker.sh"; fc_page --preview; POKER="$p"; ip_line; }
IP_M1="$(ip_mutant 's/^\( *\)cnt="\$(proof_floor_owed .*$/\1cnt=""/')"
IP_M1_CARD="$(ip_mut_card)"
expect_eq "ip1m precondition: the plant changed the copy's printer, and its card still draws a whole-suite line" "1|yes" "$IP_M1|$([ -n "$IP_M1_CARD" ] && echo yes)"
expect_ne "(ip1m) the floor printed without its count fails ip1" "✅ whole suite: $IP_WANT" "$IP_M1_CARD"
IP_M2="$(ip_mutant '/o="\$(_proof_open_reds "\$plan" "\$tree" "\$fc" "\$c" "\$o")"/d')"
IP_M2_CARD="$(ip_mut_card)"
expect_eq "ip2m precondition: the plant changed the copy's judge, and its card still draws a whole-suite line" "1|yes" "$IP_M2|$([ -n "$IP_M2_CARD" ] && echo yes)"
expect_contains "(ip2m) the judge answering red before asking the closes draws the whole suite ✖️" "✖️ whole suite: " "$IP_M2_CARD"
ip_landed "$IP_L" T3 T5 > "$FC_SEED"; ip_plan
expect_eq "(ip3) a batch commit that published T3 and T5 is named (T3,T5)" \
  "no whole run at ${IP_L:0:8}: in its place 2/3 at ${FC_C:0:8}, 2 landings since; red there: a.test.sh green since at ${IP_L:0:8} (T3,T5)" "$(ip_whole)"
fc_reset
rm -f "$FC_SEED" "$FC_REC/floor.log" "$FC_REC"/release-approval-*.md

section "§WORD: the release approval settles absence: it writes the settlement on exactly the floors the gate honours it on, covered or uncovered, never owed"
# fails-when: the approval writes a settlement current 8 --check will not honour, or none where it will; words never typed write one; or the owed refusal names a reply.
fc_fj() { fc_lib '_proof_floor_judge "$2" "$3" "$4"' "$FC_R"; }
fc_judged() { fc_fj | cut -f1; }
fc_regline() { printf '%s\n' "$OUT" | /usr/bin/grep -E '^regression	'; }
rm -f "$FC_SEED"
fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")"
expect_eq "WORD-0 precondition: with no run recorded for T1's code commit, the judge reads the head uncovered" "uncovered" "$(fc_judged)"
fc_page
FC_WDN="$(fc_dec release)"
expect_eq "WORD-1 at an uncovered head the card renders (exit 0); the number its table gives the release is the one the judge's exit reads (proof_merge_decision)" "0|${FC_WDN:-none}" \
  "$FC_RC|$(fc_lib 'proof_merge_decision "$2" "$3" "$4"' "$FC_R")"
FC_WDM="${FC_WDN:-0} approve, rest default"
fc_typed; fc_reply; FC_WDU="$RC|$(fc_settle)"; fc_c8
expect_eq "WORD-1b AC-4.3 the reply with no answer the person typed after the card: refused (exit 1), no settlement written, and current 8 --check still refuses" "1||1" "$FC_WDU|$(ck_ans)"
fc_typed "$FC_WDM"; fc_reply
expect_regex "WORD-1c AC-4.3 typed, reply ${FC_WDM} replays (exit 0), writing the settlement at the head with the runs it rests on and the user's words" "^0\\|run/v1\\|ev=approval\\|key=settlement\\|by=$GIT_AUTHOR_NAME\\|head=$FC_R\\|rests=$FC_B,$FC_C,$FC_R\\|said=$FC_WDM\\|v=[^|]+\\|at=[0-9T:Z-]+\$" "$RC|$(fc_settle | log_untag)"
FC_WD_UNC=no; [ -z "$(fc_settle)" ] || FC_WD_UNC=yes
fc_c8; FC_WY_UNC="$(ck_ans)"
expect_eq "WORD-1d …and current 8 --check is admitted (exit 0) over the uncovered floor" "0" "$(ck_ans)"
/usr/bin/grep -v '|ev=approval|key=settlement|' "$FC_LOG" > "$FC_LOG.new"; mv "$FC_LOG.new" "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
fc_c8; FC_WN_UNC="$(ck_ans)"
expect_eq "WORD-1e …the settlement taken out, the release approval kept: refused (exit 0: would refuse) on the regression unproved, so the settlement is what admits" "1|unproved" "$(ck_ans)|$(fc_regline | cut -f2)"
fc_retype; fc_unpage
fc_plan "$(fc_floor "$FC_C" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "WORD-2 precondition: the whole run at C left a.test.sh red and nothing greened it since: the judge reads the head owed" "owed" "$(fc_judged)"
fc_typed_id approved 60000000-0000-4000-8000-000000000001; fc_ap release
expect_eq "WORD-2d with no release card's ask open, the typed answer approves nothing (exit 1), naming what opens the ask" "1|0|yes" "$RC|$(fc_nrel)|$(fc_has "$OUT" 'release-approval, opens it')"
fc_relask; fc_c8; FC_WN_OWED="$(ck_ans)"; fc_ap release
FC_WD_OWED=no; [ -z "$(fc_settle)" ] || FC_WD_OWED=yes
fc_c8; FC_WY_OWED="$(ck_ans)"
expect_eq "WORD-2e with the release approved at the head, no settlement is written and current 8 --check refuses (exit 0: would refuse) on the regression owed" "1|1|owed" "$(fc_nrel)|$(ck_ans)|$(fc_regline | cut -f2)"
expect_contains "WORD-2f …the refusal names the pass as the exit" "needs: the pass — a fix row for a.test.sh, then the pass" "$(fc_regline)"
expect_absent "WORD-2g …and names no reply" "reply" "$(fc_regline)"
fc_wrow() { local h=no; [ "$3" = 0 ] || [ "$4" != 0 ] || h=yes; printf '%s:draw=%s:honour=%s ' "$1" "$2" "$h"; }  # <state> <draw> <exit without the word> <with it, or -> -> one cell
FC_WT="$(fc_wrow covered "$FC_WD_COV" "$FC_WN_COV" "$FC_WY_COV")$(fc_wrow uncovered "$FC_WD_UNC" "$FC_WN_UNC" "$FC_WY_UNC")$(fc_wrow owed "$FC_WD_OWED" "$FC_WN_OWED" "$FC_WY_OWED")$(fc_wrow green "$FC_WD_GREEN" "$FC_WN_GREEN" -)"
expect_eq "WORD-3 the table: the settlement written and honoured on covered and uncovered, neither on owed, needed on green by neither" \
  "covered:draw=yes:honour=yes uncovered:draw=yes:honour=yes owed:draw=no:honour=no green:draw=no:honour=no " "$FC_WT"
expect_eq "WORD-3b …each row read from the check's answers (1 would refuse, 0 would advance): covered and uncovered refused without the settlement and admitted with it, owed refused with the release approved, green admitted without it" \
  "1/0|1/0|1/1|0" "$FC_WN_COV/$FC_WY_COV|$FC_WN_UNC/$FC_WY_UNC|$FC_WN_OWED/$FC_WY_OWED|$FC_WN_GREEN"
expect_eq "WORD-3c AC-4.4 one predicate: what the card asks and what approve admits and settles are both proof_settle_asked, defined once; no merge-unproved name is left in the code" "1|1|1|0" \
  "$(gc '^proof_settle_asked()' "$FC_LIB/proof.sh")|$(gc 'proof_settle_asked "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/plan.sh")|$(gc 'proof_settle_asked "$PV_PLAN"' "$BIONIC_HOOKS_DIR/poker/proof.sh")|$(cat "$FC_LIB/proof.sh" "$BIONIC_HOOKS_DIR"/poker/*.sh "$FC_LIB/../card.sh" | gc merge-unproved)"

section "§OWED-FIRST: the red the whole run left outranks a commit no run proved: the floor reads owed, settled and honoured nowhere"
# fails-when: past a floor whose owed suite no landing greened, a code commit no run proved leaves the judge covered, so the release approval settles over a known red; or the same where the floor is not in the head's history.
fc_plan "$(fc_floor "$FC_B" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "OF-1 a whole run at B left a.test.sh red and T1's code at C has no run: the judge reads the head owed, naming the suite" "owed	a.test.sh" "$(fc_fj)"
expect_eq "OF-1b …proof_merge_ask exits 2 there, printing the owed suite and no merge line" "a.test.sh|rc=2" "$(fc_mu "$FC_R")"
fc_relask; fc_typed_id approved 60000000-0000-4000-8000-000000000002; fc_ap release
fc_c8
expect_eq "OF-3 the release approved at the head writes no settlement: current 8 --check refuses (exit 0: would refuse) on the regression owed, never covered" "1|1|owed|" "$(fc_nrel)|$(ck_ans)|$(fc_regline | cut -f2)|$(fc_settle)"
expect_contains "OF-3b …naming the pass or a fix row as the exit" "needs: the pass — a fix row for a.test.sh, then the pass" "$(fc_regline)"
expect_absent "OF-3c …and no reply" "reply" "$(fc_regline)"
FC_OFX="$(git -C "$RFC" commit-tree -p "$FC_B" -m 'a whole run off the head line' "$FC_C^{tree}")"
fc_plan "$(fc_floor "$FC_OFX" a.test.sh)
$(fc_reads "$FC_C")"
expect_eq "OF-4 a floor not in the head's history keeps its red: the judge reads owed, and the ask draws nothing" "owed	a.test.sh|a.test.sh|rc=2" "$(fc_fj)|$(fc_mu "$FC_R")"
fc_unpage

fc_published T1 "$FC_C" > "$FC_SEED"; fc_unpage
fc_retype words

section "§UNPROVED-ASK: the card's one approval is one approve admits, where an integrate row waits on the release and where none does"
# fails-when: approve admits the release only where an open integrate row reads it, so the reply the card asks on the plan whose row is dropped is refused; or the card asks a merge decision apart from the release.
fc_ua_row() {  # <page> -> the integrate row reading no approval, as FC_UA_ST says
  fc_inplace "$1" sed 's/^\(| T3 | 8 | integrate | merge into main | \)approval:merge |/\1— |/'
  [ "$FC_UA_ST" != dropped ] || printf 'run/v1|ev=drop|row=T3|why=dropped|at=\n' >> "$FC_EV"
}
fc_ua() {  # [<integrate row's status>] -> PFC: the covered world
  FC_UA_ST="${1:-pending}"; fc_plan "$(fc_floor "$FC_B")
$(fc_reads "$FC_C")" "" fc_ua_row
}
for FC_UAS in pending dropped; do
  fc_ua "$FC_UAS"; fc_page; FC_UAN="$(fc_dec release)"
  FC_UAM="${FC_UAN:-0} approve, rest default"; fc_typed "$FC_UAM"
  fc_reply
  expect_eq "UA-1 AC-4.4 integrate row $FC_UAS: the card asks the release and no merge-unproved, and the reply approving it replays (exit 0), writing the settlement at the head" \
    "yes|0|0|1" "$([ -n "$FC_UAN" ] && echo yes)|$(fc_keys | gc merge-unproved)|$RC|$(fc_settle | gc "|head=$FC_R|")"
done
FC_AT='|by=me|at=2026-10-12T14:00:00Z'; fc_ua; printf 'run/v1|ev=approval|key=%s|head=%s%s\n' release "$FC_R" "$FC_AT" settlement "$FC_R" "$FC_AT" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
FC_S0="$(cksum < "$PFC")"; fc_ap release; FC_UA1="$RC|$(cksum < "$PFC")"
fc_plan "$(fc_floor "$FC_B")" '/|ev=approval|key=step3|/d'; printf 'run/v1|ev=approval|key=step3%s\n' "$FC_AT" >> "$FC_LOG"; FC_S1="$(cksum < "$PFC")"; fc_ap plan
expect_eq "UA-1b an approval the log holds at the working head, settled there, and the plan's, is not given again (exit 1), the plan unchanged" "1|$FC_S0|1|$FC_S1" "$FC_UA1|$RC|$(cksum < "$PFC")"
fc_plan "$FC_GOOD" 's/| approval:merge |/| approval:merge, approval:size-room |/'; fc_page
expect_eq "UA-2 a size room an open row waits on is no numbered answer: the card names the command that states it" "0|yes|0" \
  "$FC_RC|$(fc_has "$(fc_out fc_flat)" 'reply "size-room <n>"')|$(fc_keys | gc size-room)"
fc_retype
fc_unpage "$FC_SEED"

section "§COVERED: a failed review its fix landing answered stays failing, with the reason unconfirmed, and the judge, the card and the sitrep read one state"
# fails-when: the judge rewrites the failed result from its fixed findings, so the question reads covered after the fix landed; a fix answering one of two findings reads unconfirmed; the card or the sitrep reads a state the judge does not.
printf 'question: adversarial\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the x writer drops its error\nshown: 1 bash tests/a.test.sh\nsentence: 1 an error in the x writer goes unreported\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/adversarial-fail.md"
FC_CV_FAIL="$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/adversarial-fail.md adversarial w-read fail piece)"
cv_reviews() { fc_under Reviews | fc_flat; }
cv_line() {  # <question> -> its line of the Reviews section, unfolded
  cv_reviews | awk -v q="$1 — " '{ i = index($0, q); if (!i) exit; split(substr($0, i), a, /(✅|✖️|❔|➖)/); sub(/ +$/, "", a[1]); print a[1] }'
}
cv_adv() { cv_line adversarial; }
cv_mark() { fc_under Reviews | awk -v q="$1 — " 'index($0, q) { print $1; exit }'; }
cv_card_failing() { fc_under Reviews | gc '^ *✖️'; }
cv_sitrep_failed() {  # [<poker>] -> the sitrep's failed review count over PFC
  fc_in "${1:-$POKER}" sitrep "$PFC" 2>/dev/null \
    | sed -n 's/^reviews: [0-9]* passed, \([0-9]*\) failed, .*/\1/p'
}
cv_judge() {  # -> the judge's adversarial state and its reason, `<state>|<reason>`, at the working head
  fc_lib 'facts_reviews "$2" "$4"' "$(git -C "$RFC" rev-parse wave/01-fixture)" | awk -F'\t' '$1 == "adversarial" { print $3 "|" $5 }'
}
fc_plan "$FC_GOOD
$FC_CV_FAIL"
fc_page --preview
expect_contains "COVERED-0 precondition: the Reviews section renders the adversarial line" "adversarial — " "$(cv_reviews)"
expect_contains "COVERED-0b the control: before any fix lands the adversarial line reads failing" "failing" "$(cv_adv)"
expect_eq "COVERED-0c …the judge reads it failing with no reason yet, and the card's failing lines and the sitrep's failed count agree: one each" \
  "failing||1|1" "$(cv_judge)|$(cv_card_failing)|$(cv_sitrep_failed)"
FC_CV_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
fc_published T4 "$FC_CV_F" > "$FC_SEED"
cv_t4_row() {  # <page> -> the page with T4's Tasks row after T2's, dispatched
  fc_after_t2 "$1" '| T4 | 4 | build | fix the x error · born: review | — | 30 | REQ-1 | lib/x.sh | — |'
  printf 'run/v1|ev=dispatch|row=T4|name=implementor|at=\n' >> "$FC_EV"
}
FC_CV_BORN="run/v1|ev=born|row=T4|reason=review S2 on|finding=record/wave-x/adversarial-fail.md#1|at=2026-10-12T12:45:00Z"
for cv_q in evidence structure; do fc_record "$cv_q-2" "$cv_q" piece; done
cv_past() {  # <head> -> a passing evidence and structure reading at <head>: what one reading past a fix registers
  fc_line review "$1" 2026-10-12T14:30:00Z record/wave-x/evidence-2.md evidence w-read pass piece
  fc_line review "$1" 2026-10-12T14:30:00Z record/wave-x/structure-2.md structure w-read pass piece
}
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN" "" cv_t4_row
fc_page --preview
expect_eq "COVERED-1 AC-3.1 the fix landed at the head and no reading came after: the judge reads the question failing, with the reason unconfirmed" \
  "failing|unconfirmed" "$(cv_judge)"
expect_contains "COVERED-1b …the card's adversarial line says the reason in words" "fixes landed after the last reading, and no reviewer has read them" "$(cv_adv)"
expect_absent "COVERED-1c …and never covered (COVERED-1b read the same line)" "covered" "$(cv_adv)"
expect_eq "COVERED-1d …the failed reading keeps the fail mark; the evidence pass beside it, read before the fix landed, loses ✅" "✖️|➖" "$(cv_mark adversarial)|$(cv_mark evidence)"
expect_contains "COVERED-1e AC-33.3 …and its line says it owes one reading of what landed since it passed" "evidence — " "$(cv_reviews)"
expect_contains "COVERED-1f …in those words (COVERED-1e found the line)" "passed, and owes one reading of what landed since" "$(cv_line evidence)"
FC_CV1_CARD="$(cv_card_failing)"; FC_CV1_SR="$(cv_sitrep_failed)"
expect_eq "COVERED-2 the sitrep's failed count over the same fixture agrees with the card: one failing on each" "1|1" "$FC_CV1_CARD|$FC_CV1_SR"
# fails-when: the reason is given when a finding that fails the reading is still open.
cp "$FC_REC/adversarial-fail.md" "$TMPROOT/cv-one.md"
printf 'finding: 2 S2 on lib/x.sh:1 the x reader drops its error too\nshown: 2 bash tests/a.test.sh\n' >> "$FC_REC/adversarial-fail.md"
sed -i '' 's/^findings: 1$/findings: 2/' "$FC_REC/adversarial-fail.md"
expect_eq "COVERED-2b with a second failing finding no fix answers, the question reads failing with no reason (COVERED-1's extractor)" \
  "failing|" "$(cv_judge)"
cp "$TMPROOT/cv-one.md" "$FC_REC/adversarial-fail.md"
# fails-when: a reviewer's `unrun:` note is not drawn, or is drawn with no landing beside it whose suite ran it or whose census lines name its code.
# The passed questions read past the fix, so the card renders over the failing one.
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$(cv_past "$FC_CV_F")" "" cv_t4_row
cv_unrun() {  # <note> <census line> -> yes|yes when the finding's note is drawn, and T4's landing beside it
  sed -i '' '/^unrun:/d' "$FC_REC/adversarial-fail.md"; printf 'unrun: 1 %s\n' "$1" >> "$FC_REC/adversarial-fail.md"; printf '%s\n' "$2" > "$RFC/tests/CENSUS.md"
  fc_page; local f; f="$(fc_under Findings | fc_flat) $(fc_flat < "$FC_FACTS" 2>/dev/null)"; printf '%s|%s' "$(fc_has "$f" "not run again: $1")" "$(fc_has "$f" "T4 at ${FC_CV_F:0:8}")"
}
expect_eq "COVERED-5 AC-7.2 a finding's note of code not run again draws beside it the landing whose suite's census lines name that code; a suite named is matched by the landing that ran it; a census naming it only for a suite no landing ran draws the note with no landing" \
  "yes|yes~yes|yes~yes|" "$(cv_unrun lib/x.sh 'a.test.sh | §A | keep | lib/x.sh: the writer | none')~$(cv_unrun a.test.sh 'b.test.sh | §B | keep | lib/y.sh | none')~$(cv_unrun lib/x.sh 'b.test.sh | §B | keep | lib/x.sh | none')"
# fails-when: the person's waiver covers the question on the judge but not on the card or the sitrep, or a sitrep counting by the recorded result is not told apart from one reading the judge.
FC_CV_W="run/v1|ev=waiver|question=adversarial|head=$FC_CV_F|by=$GIT_AUTHOR_NAME|said=ship it|at=2026-10-12T14:20:00Z"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$FC_CV_W" "" cv_t4_row
fc_page --preview
FC_CV3_CARD="$(cv_card_failing)"
expect_eq "COVERED-3 the person's waiver covers it: the judge reads covered, the card draws no fail mark and the sitrep counts none failed" \
  "covered||➖|0|0" "$(cv_judge)|$(cv_mark adversarial)|$FC_CV3_CARD|$(cv_sitrep_failed)"
FC_CVM="$TMPROOT/cv-mut"; mkdir -p "$FC_CVM/payload"
fc_copy "$FC_CVM"
sed 's/if \[ "\$jrc" -ne 2 \]; then/if false; then/' "$BIONIC_HOOKS_DIR/poker/sitrep.sh" > "$FC_CVM/hooks/poker/sitrep.sh"
expect_eq "COVERED-3a the plant changed the copy's sitrep (it reads the one reader today)" "1" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$FC_CVM/hooks/poker/sitrep.sh" && echo 0 || echo 1)"
expect_eq "COVERED-3b …and the planted sitrep counts the waived review failed while the card reads none: the readers diverge" "0|1" \
  "$FC_CV3_CARD|$(cv_sitrep_failed "$FC_CVM/hooks/session-poker.sh")"
# fails-when: the release card is approved while a fix landed past a question that passed is unread, or it stays
# refused once one reading past the last fix covers it.
fc_page
expect_eq "COVERED-7 AC-33.3 every question passed or waived and one fix landed past the passes: the card is refused as early (exit 0), and no page is recorded at that head" \
  "0|yes|" "$FC_RC|$(fc_has "$FC_ERR" "CARD-EARLY — ")|$(fc_has "$(fc_pages)" "release-approval-${FC_CV_F:0:8}")"
expect_contains "COVERED-7b …naming a question unread at the fix's head" "unregistered at ${FC_CV_F:0:8}" "$FC_ERR"
fc_plan "$FC_GOOD
$FC_CV_FAIL
$FC_CV_BORN
$FC_CV_W
$(cv_past "$FC_CV_F")" "" cv_t4_row
expect_eq "COVERED-7c one piece reading of each past the fix covers it: every question, its whole lines too, reads covered at the head" \
  "covered" "$(fc_lib 'facts_reviews "$2" "$4"' "$FC_CV_F" | cut -f3 | sort -u | paste -sd, -)"
fc_page
expect_eq "COVERED-7d …and the card renders (exit 0), its page recorded at that head" "0|yes" "$FC_RC|$(fc_has "$(fc_pages)" "release-approval-${FC_CV_F:0:8}")"
[ "$FC_RC" = 0 ] || printf '      the card said: %s\n' "$FC_ERR"
fc_reset
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md "$FC_REC/adversarial-fail.md" "$RFC/tests/CENSUS.md"
printf 'question: adversarial\nresult: flag\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S3 off lib/x.sh:1 a name could be plainer\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/adversarial-flag.md"
fc_plan "$FC_GOOD
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/adversarial-flag.md adversarial w-read flag piece)"
fc_page --preview; FC_CV_NEW="$(bash "$FC_READER" "$PFC" reviews | /usr/bin/grep 'question=adversarial' | tail -1)"
expect_eq "COVERED-4 the reader's newest adversarial reading a flag, the card renders, says its result and draws no pass mark; evidence keeps ✅" \
  "0|result=flag|result flag|➖|✅" "$FC_RC|$(printf '%s' "$FC_CV_NEW" | /usr/bin/grep -o 'result=[a-z]*')|$(cv_adv | /usr/bin/grep -o 'result flag')|$(cv_mark adversarial)|$(cv_mark evidence)"
fc_unpage "$FC_REC/adversarial-flag.md"
# fails-when: a merge of release paths with a promoted design leaves a review question uncovered, or a path outside both lists rides it.
cv_merge() {  # <path>... -> a merge past R whose side commit adds each <path>, a passing check at it, every question's state there
  local p s; git -C "$RFC" checkout -q --detach "$FC_R"
  for p in "$@"; do s="$(s57_commit "$RFC" "$p" "T3: $p")"; done
  git -C "$RFC" checkout -q wave/01-fixture && fc_reset && git -C "$RFC" merge -q --no-ff -m 'the release merge' "$s" >/dev/null 2>&1
  fc_plan "$FC_GOOD
$(fc_line check "$(git -C "$RFC" rev-parse HEAD)" 2026-10-12T14:30:00Z record/wave-x/release-check.log)"
  fc_lib 'facts_reviews "$2" "$4"' "$(git -C "$RFC" rev-parse HEAD)" | cut -f3 | sort -u | paste -sd, -
}
expect_eq "COVERED-6 (cv5) every review question holds at the merge of plugin.json and a promoted design" "covered" "$(cv_merge payload/.claude-plugin/plugin.json docs/designs/x.md)"
expect_eq "COVERED-6b (cv5b) …and a question reads uncovered when one path outside both lists rides the merge" "uncovered" "$(cv_merge payload/.claude-plugin/plugin.json docs/designs/x.md payload/scripts/lib/x.sh)"
fc_reset

section "§WAIVE-CLOSED: the release approval asks the judge for a waiver's ask: a question it reads covered puts no waiver decision, and its ask closes"
# fails-when: the card's loop puts a waiver decision for every open waive ask whatever the judge reads, so a question whose newest reading passed at the head still asks to be waived and its ask stays open.
printf 'question: structure\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the x writer sizes the page twice\nshown: 1 cat lib/x.sh\nsentence: 1 the page is sized twice\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_C:0:10}" > "$FC_REC/structure-fail.md"
WC_FAIL="$(fc_line review "$FC_C" 2026-10-12T12:30:00Z record/wave-x/structure-fail.md structure w-read fail piece)"
fc_record structure-pass structure piece
WC_PASS="$(fc_line review "$FC_C" 2026-10-12T12:40:00Z record/wave-x/structure-pass.md structure w-read pass piece)"
wc_ask() { fc_on_log owed_open waive:structure "waiver: structure" "proof-add: the structure review failed" >/dev/null; }
wc_draw() {  # <events> -> `<waive:structure decisions on the page>|<waive:structure asks open after the draw>`
  fc_plan "$1"; wc_ask
  local o; o="$(fc_owed | gc -x waive:structure)"; fc_page
  printf '%s|%s|%s' "$o" "$(fc_keys | gc -x waive:structure)" "$(fc_owed | gc -x waive:structure)"
}
expect_eq "WC-1 the control: with the failed reading newest, the ask is open, the card puts its waiver decision and the ask stays open" \
  "1|1|1" "$(wc_draw "$FC_GOOD
$WC_FAIL")"
expect_eq "WC-2 AC-28.1 a passing reading after it at the head: the open ask gets no waiver decision on the card (WC-1's extractor), and no such ask is open after it" \
  "1|0|0" "$(wc_draw "$FC_GOOD
$WC_FAIL
$WC_PASS")"
fc_unpage "$FC_REC/structure-fail.md" "$FC_REC/structure-pass.md"

section "§BOTTOM-FAILED: a question whose last reading failed is named on the bottom line with what answers it, its unread fixes are said in words, and its readings and passes of the loop are counted"
# fails-when: the bottom line says every check holds while a question's last reading failed, or leaves the question out; the
# Reviews line gives a code word where fixes landed and no reviewer has read them; a question read three times shows no count.
. "$(dirname "$0")/lib/fixed-reading.sh"
bf_bottom() { fc_under 'Bottom line' | fc_flat; }
bf_ask() { fc_on_log owed_open waive:adversarial "waiver: adversarial" "proof-add: the adversarial review failed" >/dev/null; }
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail.md"
fr_record "${FC_B:0:10}" "${FC_C:0:10}" adversarial fail piece 1 > "$FC_REC/bf-fail-2.md"
BF_FAIL="$(fr_proof "$FC_C" record/wave-x/bf-fail.md adversarial fail piece 2026-10-12T12:30:00Z)"
BF_SAID="adversarial review did not pass; a confirming read, or your waiver"
fc_good; BF_B0="$(bf_bottom)"
expect_eq "BF-0 the control: every reading passed, so the bottom line says every check holds and names no review" "0|yes|" \
  "$FC_RC|$(fc_has "$BF_B0" "every check holds at")|$(fc_has "$BF_B0" "did not pass")"
expect_eq "BF-0b AC-4.3 …and every question read shows its count: adversarial, passed piece and whole, 2 readings; evidence, read once, 1" "yes|yes" \
  "$(fc_has "$(cv_line adversarial)" "adversarial — 2 readings, no loop; ")|$(fc_has "$(cv_line evidence)" "evidence — 1 reading, no loop; ")"
BF_F="$(s57_commit "$RFC" lib/x.sh 'T4: the fix the adversarial reading asked for')"
fr_landed T4 "$BF_F" 40 > "$FC_SEED"
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)" "" cv_t4_row
fc_page --preview; BF_B1="$(bf_bottom)"
expect_eq "BF-1 precondition: the fix landed and no reading came after, so the judge reads the question failing, unconfirmed" \
  "0|failing|unconfirmed" "$FC_RC|$(cv_judge)"
expect_eq "BF-2 AC-4.1 the bottom line names the question, says it did not pass and what answers it, and no longer says every check holds" \
  "yes|yes|" "$(fc_has "$BF_B1" "$BF_SAID")|$(fc_has "$BF_B1" "answers it.")|$(fc_has "$BF_B1" "every check holds")"
expect_contains "BF-3 AC-4.2 the question's Reviews line says in words that fixes landed and no reviewer has read them" \
  "fixes landed after the last reading, and no reviewer has read them" "$(cv_adv)"
expect_contains "BF-3b AC-4.3 …and counts its three readings, the piece and whole passes and the fail, and no pass of the loop" \
  "3 readings, no loop" "$(cv_adv)"
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_born T4 record/wave-x/bf-fail.md#1 2026-10-12T12:45:00Z)
$(cv_past "$BF_F")" "" cv_t4_row
bf_ask; fc_page; BF_N="$(fc_decision "The adversarial review" | sed -n '1s/^\([0-9]*\)\. .*/\1/p')"
expect_eq "BF-4 drawn for real with the waiver's ask open, the bottom line names the decision that waives it" \
  "0|yes|yes" "$FC_RC|${BF_N:+yes}|$(fc_has "$(bf_bottom)" "your waiver (decision $BF_N), answers it.")"
rm -f "$FC_SEED"; fc_reset
fc_plan "$FC_GOOD
$BF_FAIL
$(fr_proof "$FC_C" record/wave-x/bf-fail-2.md adversarial fail piece 2026-10-12T12:50:00Z)
$(fr_diagnosis dg1 adversarial 1792000500 2026-10-12T12:55:00Z)" '/adversarial-whole\.md/d'
fc_page --preview
expect_contains "BF-5 AC-4.3 three readings, a pass and two fails, and one diagnosis of one question: its line counts both" "3 readings, 1 pass of the loop" "$(cv_adv)"
expect_contains "BF-5b …and the bottom line still names it" "$BF_SAID" "$(bf_bottom)"
# fails-when: code in hooks or payload/scripts spells the review questions, so one added to PROOF_QUESTIONS goes unwalked.
# A person's text may name them; lib/proof.sh, the home, is the search's positive control.
BF_Q="$(cd "$BIONIC_SCRIPTS_DIR" && /usr/bin/grep -rlE '(^|[^<A-Za-z])(checks-)?evidence[ |](checks-)?adversarial[ |](checks-)?structure' hooks payload/scripts | tr '\n' ' ')"
expect_eq "BF-6 hooks and payload/scripts walk and test the review questions only through lib/proof.sh's one list" "payload/scripts/lib/proof.sh " "$BF_Q"
fc_unpage "$FC_REC/bf-fail.md" "$FC_REC/bf-fail-2.md"

section "§TASK: a run with no release row is asked the release approval at the advance to 8 and at the close, and its card asks what the gate owes"
# fails-when: current 8 or the close admits the run with its card unanswered, or refuses after the typed reply; or the card's owed rows differ from the gate's, or no renewal is put where a fix landed past the approved head.
fc_task() {  # <page> -> the page as a task-scale run at rigor FC_RIGOR
  sed -e "s/^rigor: double$/rigor: $FC_RIGOR/" -e 's/^scale: wave$/scale: task\nregression: no/' -e '/^release: /d' \
    -e 's/^| T2 | 7 | doc .*$/| T2 | 5 | verify | the walk | T1 | 10 | REQ-1 | .bionic\/docs\/record\/wave-x\/walk.md | — |\n| T4 | 6 | review | the critic · questions: evidence,adversarial,structure | T1 | 15 | REQ-1 | .bionic\/docs\/record\/wave-x\/critic.md | — |/' \
    -e 's/^\(| T3 | 8 | integrate | merge into main | \)approval:merge |/\1T2, T4 |/' -e 's/^| — | AC-1\.1 | T1 |/| — | AC-1.1 | T4 |/' \
    "$1" > "$1.n" && mv "$1.n" "$1" && fc_owed_now "$1"
  [ "$FC_RIGOR" = double ] || { sed 's/|auditor=CONFIRMED|/|/' "$FC_EV" > "$FC_EV.n" && mv "$FC_EV.n" "$FC_EV"; }
  printf 'run/v1|ev=%s|at=\n' 'dispatch|row=T4|name=critic' 'proof|ac=AC-1.2|evidence=record/generic-evidence.md' >> "$FC_EV"
}
fc_task_plan() {  # <rigor> -> PFC: the task-scale run at <rigor>
  local q; FC_RIGOR="$1"
  fc_plan "$(for q in evidence adversarial structure; do fc_line review "$FC_C" 2026-10-12T12:00:00Z "record/wave-x/$q.md" "$q" w-read "$([ "$q" = evidence ] && echo flag || echo pass)" whole; done)" "" fc_task
}
fc_owes() {  # -> the card's owed rows|the rows the gate's two asks at 8 name
  printf '%s|' "$(fc_keys | sed -n 's/^row://p' | sort | paste -sd' ' -)"
  bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && PLAN="$2" && { matrix_unruled "$2" 8 "$3"; matrix_load "$2" "$3" &&
    matrix_table_rows | while IFS=$'"'"'\037'"'"' read -r a t s e u c w; do ! matrix_row_awaits "$t" "$s" "$u" "$c" "$w" || echo "$a"; done; } | sort -u | paste -sd" " -' _ "$FC_LIB" "$PFC" "$FC_R" 2>/dev/null
}
fc_close() { fc_in "${FC_READER%/*}/close-out.sh" "$PFC" check 2>/dev/null | /usr/bin/grep -m1 '^facts: '; }
fc_task_plan double; fc_page; FC_TD="$(fc_owes)"
fc_task_plan single
expect_eq "TASK-0 precondition: the page has an integrate row, no documents or test row, and is at single rigor" "1|0|single" \
  "$(gc '| integrate |' "$PFC")|$(gc -E '\| (doc|test) \|' "$PFC")|$(sed -n 's/^rigor: //p' "$PFC")"
fc_page
expect_eq "TASK-1 the card is drawn (exit 0) and puts the release approval" "0|yes" "$FC_RC|$(fc_keys | grep -qx approve:release && echo yes)"
expect_eq "TASK-2 its owed rows are the gate's: at single the person's check alone, at double the auditor's row too" "AC-1.1|AC-1.1|AC-1.1 AC-1.2|AC-1.1 AC-1.2" "$(fc_owes)|$FC_TD"
expect_contains "TASK-2b …and at single the row the evidence review did not confirm reads proved" "acceptance — 1 of 2 criteria proved; 1 awaiting your confirmation" "$(fc_under Tests)"
fc_c8
expect_eq "TASK-3 with the card unanswered, current 8 --check refuses (exit 0: would refuse), naming the row awaiting its person" "1|yes" "$(ck_ans)|$(fc_has "$OUT" 'AC-1.1 awaits its person')"
expect_contains "TASK-4 …and the close refuses on it" "facts: WOULD REFUSE — no approved: release line names a head" "$(fc_close)"
fc_typed "$FC_WD"; fc_reply; FC_TR="$RC|$(fc_appr release | grep -c "|head=$FC_R|")"
fc_c8
expect_eq "TASK-5 the person's typed reply approves the release at the head (exit 0), and current 8 --check is admitted" "0|1|0" "$FC_TR|$(ck_ans)"
expect_eq "TASK-6 …and the close reads every fact holding" "facts: every fact the run owes holds at $FC_R" "$(fc_close)"
FC_TF="$(s57_commit "$RFC" lib/x.sh 'T5: a fix past the approval')"
printf 'question: adversarial\nresult: fail\nscope: whole\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/x.sh:1 the value is lost\nsentence: 1 the value you saved is lost\n\nwhat the reader found\n' \
  "${FC_B:0:10}" "${FC_TF:0:10}" > "$FC_REC/adversarial-fail.md"
fc_plan "run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$FC_R|said=$FC_WD|at=2026-10-12T14:00:00Z
$(for q in evidence adversarial structure; do fc_line review "$FC_TF" 2026-10-12T15:00:00Z "record/wave-x/$q$([ "$q" != adversarial ] || echo -fail).md" "$q" w-read "$([ "$q" = adversarial ] && echo fail || echo pass)" whole; done)" "" fc_task
fc_page; FC_TK="$FC_RC|$(gc '|key=approve:release|' "$FC_REC/release-approval-${FC_TF:0:8}.md" 2>/dev/null)"
fc_c8
expect_eq "TASK-7 a fix past the approved head, its review failing: current 8 refuses on the review alone (exit 0: would refuse), and the card drawn there puts the release again (exit 0)" \
  "1|1|0|0|1" "$(ck_ans)|$(printf '%s\n' "$OUT" | gc '^review	adversarial	.*failing')|$(printf '%s\n' "$OUT" | gc 'approved for release')|$FC_TK"
expect_contains "TASK-8 …with no reply the close refuses, naming both heads" "the working head ${FC_TF:0:12} is not the head the user approved for release, ${FC_R:0:12}" "$(fc_close)"
fc_typed "$FC_WD"; fc_reply; FC_TR="$RC|$(fc_appr release | grep -c "|head=$FC_TF|")"; fc_c8
expect_eq "TASK-9 the typed reply renews the approval at the fix's head (exit 0); current 8 --check and the close pass" \
  "0|1|0|facts: every fact the run owes holds at $FC_TF" "$FC_TR|$(ck_ans)|$(fc_close)"
fc_reset
fc_retype; fc_unpage "$FC_REC/adversarial-fail.md"

section "§AGREE: the card owes the gate's settles, and current 8 --check advances exactly when none is owed"
# fails-when: a waived row reads as awaiting, or the card works the rows out beside the gate's answer.
ag_t4() { sed 's/^| — | AC-1\.1 | T1 |/| — | AC-1.1 | T4 |/' "$1" > "$1.n" && mv "$1.n" "$1"; }
AG_W="run/v1|ev=waiver|ac=AC-1.1|head=$FC_R|by=$GIT_AUTHOR_NAME|why=w|at=2026-10-12T14:10:00Z"
AG_A="run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$FC_R|said=$FC_WD|at=2026-10-12T14:20:00Z"
ag() { fc_plan "$1" "" "${2:-}"; ag_read; }
ag_read() {  # -> AG: the card's row and waive items|the gate's settles|the advance's answer
  fc_page
  AG="$(fc_keys | /usr/bin/grep -E '^(row|waive):' | sort | paste -sd' ' -)|$( fc_in "$CARD" early "$PFC" 2>/dev/null | sed -n 's/^settles: //p' | sort | paste -sd' ' -)"
  fc_c8; AG="$AG|$(ck_ans)"
}
ag "$FC_GOOD
$AG_W
$AG_A" ag_t4
expect_eq "AGREE-A1 a waived tier-4 row: nothing owed, the advance admitted" "||0" "$AG"
expect_contains "AGREE-A1b …drawn waived" "acceptance — 0 of 2 criteria proved; 1 waived by you, 1 owed by the close" "$(fc_tests)"
ag "$FC_GOOD"
expect_eq "AGREE-A2 unapproved: the card's own question is the one settle, owed by neither; the advance refuses" \
  "|approve:release|1|yes" "$AG|$(fc_keys | /usr/bin/grep -qx approve:release && echo yes)"
ag "$FC_GOOD
$AG_A"
expect_eq "AGREE-A2b …approved: nothing owed, the advance admitted" "||0" "$AG"
ag "$FC_GOOD
$AG_A" ag_t4
expect_eq "AGREE-A3 one row owed by both; the advance refuses" "row:AC-1.1|row:AC-1.1|1" "$AG"
fc_record ag-fail adversarial whole $'finding: 1 S2 on lib/x.sh:1 the value is lost\nsentence: 1 the value you saved is lost'; sed -i.b 's/^result: pass/result: fail/' "$FC_REC/ag-fail.md"
ag "$FC_GOOD
$AG_W
$AG_A
$(fc_line review "$FC_C" 2026-10-12T15:00:00Z record/wave-x/ag-fail.md adversarial w-read fail whole)" ag_t4
expect_eq "AGREE-A4 a failing review beside a waived row: the same items; the advance refuses" \
  "waive:adversarial|waive:adversarial|1" "$AG"
ra_adv() {  # [<poker>] -> RA: the ledger before|current 8's exit|the ledger after, over a run owing a row ruling and a failing review
  fc_plan "$FC_GOOD
$AG_A
$(fc_line review "$FC_C" 2026-10-12T15:00:00Z record/wave-x/ag-fail.md adversarial w-read fail whole)" "" ag_t4
  bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_SID="$3" owed_open approve:merge "approval: merge" planted' _ "$FC_LIB" "$RFC" "$SID" >/dev/null 2>&1
  RA="$(fc_owed | sort | paste -sd' ' -)"; local p="$POKER"; POKER="${1:-$POKER}"; poke "$RFC" current 8; POKER="$p"
  RA="$RA|$RC|$(fc_owed | sort | paste -sd' ' -)"
}
ra_adv
expect_eq "st9 precondition: current 8 refuses on the failing review and on AC-1.1" "yes|yes" \
  "$(fc_has "$OUT" "$(printf 'review\tadversarial\t')")|$(fc_has "$OUT" 'AC-1.1')"
expect_eq "(st9) a refused advance leaves the ledger as it was" "approve:merge|1|approve:merge" "$RA"
cp "$FC_LIB/proof.sh" "$IP_M/payload/scripts/lib/proof.sh"
awk '/^cur8_owed_waivers\(\)/ { w = 1 } w && /^  \[ "\$#" -ge 2 \] \|\| return 0$/ { print; print "  for k in $2; do OWED_ROOT=\"$PV_REPO\" owed_open \"row:$k\" \"row: $k\" x >/dev/null 2>&1; done"; w = 0; n++; next }
  { print } END { print n + 0 > "/dev/stderr" }' "$BIONIC_HOOKS_DIR/poker/judge.sh" > "$IP_M/hooks/poker/judge.sh" 2> "$TMPROOT/ra-mut.n"
ra_adv "$IP_M/hooks/session-poker.sh"
expect_eq "st9-mut the judge's copy opening each unruled row's ask adds one line and parses; its advance still refuses and opens row:AC-1.1, so st9 reads red" \
  "1 0|approve:merge|1|approve:merge row:AC-1.1" "$(cat "$TMPROOT/ra-mut.n") $(bash -n "$IP_M/hooks/poker/judge.sh"; echo "$?")|$RA"
AG_S="$AG_A
$(for q in evidence adversarial structure; do fc_line review "$FC_C" 2026-10-12T12:00:00Z "record/wave-x/$q.md" "$q" w-read pass whole; done)"
FC_RIGOR=single; ag "$AG_S" fc_task
expect_eq "AGREE-A5 single rigor, a row awaiting its person: owed by both; the advance refuses" "row:AC-1.1|row:AC-1.1|1" "$AG"
ag_rounds() { fc_on_log owed_rounds "row:AC-1\.1" "$PFC" "$RFC" | cut -f2,3 | paste -sd' ' -; }
fc_page; AG_N="$(ag_rounds)"
fc_typed "$FC_WD"; fc_reply; AG_R="$RC"
expect_eq "AGREE-A5a (st9b) the card's acting render opens the row: ask it puts, one round over two renders, and the reply closes it" \
  "1	open|1	closed" "$AG_N|$(ag_rounds)"
fc_unpage; ag_read
expect_eq "AGREE-A5b …confirmed by the reply (exit 0): nothing owed, the advance admitted" "0|||0" "$AG_R|$AG"
ag_c() { fc_ap AC-1.1; AG_C="$AG_C|$RC|$(fc_appr AC-1.1 | grep -c .)"; }
ag_confirm() { fc_on_log owed_answers_of "row:AC-1.1" "$PFC" "$RFC" | grep ' confirm$'; }
fc_unpage; fc_plan "$AG_S" "" fc_task; AG_C=; ag_c; fc_page; fc_typed_id "$(ag_confirm)" 60000000-0000-4000-8000-000000000003; ag_c
expect_eq "AGREE-A5c a confirmation is refused with no ask open, and taken once the card opens row:AC-1.1, closing it" "|1|0|0|1|1	closed" "$AG_C|$(ag_rounds)"
fc_retype; fc_unpage "$FC_REC"/ag-fail.md*

section "§SENTENCE: a carry holds its sentence: stated before the card, drawn on it, carried by the reply's move, refused at the card when missing"
# fails-when: the card renders over a carry with no sentence, or puts its approval first; the reply drops a decision from the move; or the Known limits refuse after the one reply.
FC_SA=record/wave-x/structure.md#1; FC_SB=record/wave-x/structure-whole.md#1; FC_SC=record/wave-x/adversarial-whole.md#1
fc_record structure structure piece $'finding: 1 S3 on lib/x.sh:1 a name could be clearer\nsentence: 1 a name you read is unclear'
fc_record structure-whole structure whole $'finding: 1 S3 on lib/x.sh:1 a word could be plainer\nsentence: 1 a word you read is hard'
fc_aw $'finding: 1 S2 on lib/x.sh:1 a path could break\nshown: 1 cat lib/x.sh\nsentence: 1 a path you use could break'
fc_plan "$FC_GOOD
$(fc_deferred "$FC_SA" "$FC_SB")"
fc_said() { poke "$RFC" finding-move "$1" stated "The sentence of ${1##*/}."; printf '%s' "$RC"; }
fc_snum() { fc_table | /usr/bin/grep -F "|key=finding:$FC_SC|" | sed -n 's/^release-approval\/v1|dec=\([0-9]*\)|.*/\1/p'; }
fc_page
expect_eq "SENT-1 a carry with no sentence: the card refuses (exit 1), naming the finding and the verb that states it" "1|yes|yes" \
  "$FC_RC|$(fc_has "$FC_ERR" "REFUSED — $FC_SA is carried with no Known-limits sentence")|$(fc_has "$FC_ERR" "run: bash $BIONIC_HOOKS_DIR/session-poker.sh finding-move $FC_SA stated")"
expect_eq "SENT-1b …before the approval: no page is recorded and the release approval is not opened" "|" "$(fc_pages)|$(fc_owed | /usr/bin/grep -x approve:release)"
FC_SN="$(fc_said "$FC_SA")$(fc_said "$FC_SB")"
fc_page; FC_SNN="$(fc_snum)"; FC_SNR="${FC_SNN:-0} carry, rest default"; fc_typed "$FC_SNR"
expect_eq "SENT-2 each deferral states its sentence (exit 0), standing deferred still; the card renders (exit 0), records its page and opens the approval" \
  "00|2|0|release-approval-$FC_H8.md|approve:release" "$FC_SN|$(bash "$FC_READER" "$PFC" findings | gc 'to=deferred')|$FC_RC|$(fc_pages)|$(fc_owed | /usr/bin/grep -x approve:release)"
expect_eq "SENT-2b …drawing each carried finding under Findings in its sentence, and no count line in place of them" "yes|yes|0" \
  "$(fc_has "$(fc_carried)" "The sentence of structure.md#1.")|$(fc_has "$(fc_carried)" "The sentence of structure-whole.md#1.")|$(fc_under Findings | gc 'carried as known limit')"
fc_reply
expect_eq "SENT-3 the reply that carries the open S2, which states none, refuses (exit 1) naming it, and writes no approval" "1|yes|" \
  "$RC|$(fc_has "$OUT" "the reply carries $FC_SC (decision $FC_SNN), which states no Known-limits sentence")|$(fc_appr release)"
FC_SN="$(fc_said "$FC_SC")"; fc_page
expect_eq "SENT-4 stated, the decision's carry answer draws the sentence it carries, and its replay line holds it" "0|yes|yes" \
  "$FC_SN|$(fc_has "$(fc_answers "$(fc_decision 'a path you use could break')" | /usr/bin/grep '^carry')" "it ships as a known limit of this release, which reads: The sentence of adversarial-whole.md#1.")|$(fc_has "$(fc_table)" "|key=finding:$FC_SC|default=finding-move $FC_SC fix|other=finding-move $FC_SC defer|pick=default|choices=fix/carry|why=the release approval card: fixed|stated=The sentence of adversarial-whole.md#1.")"
fc_reply
expect_eq "SENT-5 the one reply replays (exit 0): the approval written, the carry's move stating its sentence" "0|1|1" \
  "$RC|$(fc_nrel)|$(gc "^run/v1|ev=finding|ref=$FC_SC|to=defer|.*|words=$FC_SNR|.*|stated=The sentence of adversarial-whole.md#1.|" "$FC_LOG")"
fc_changelog
poke "$RFC" known-limits-part T3
expect_eq "SENT-6 with no move after the reply, the Known limits render (exit 0), the three sentences in the order their readings were registered" "0|- The sentence of structure.md#1.|- The sentence of adversarial-whole.md#1.|- The sentence of structure-whole.md#1." \
  "$RC|$(git -C "$RFC" show HEAD:CHANGELOG.md | /usr/bin/grep '^- The sentence' | paste -sd'|' -)"
poke "$RFC" finding-move "$FC_SA" defer 'carry it | the cache waits'; FC_S6A="$RC"
fc_typed "$(bash -c '. "$1/owed.sh"; OWED_ROOT="$2" OWED_PLAN="$3" owed_answers_of "$(finding_owed_key "$4")"' _ "$FC_LIB" "$RFC" "$PFC" "$FC_SA" 2>/dev/null | /usr/bin/grep 'defer$')"
poke "$RFC" finding-move "$FC_SA" defer 'carry it | the cache waits'
expect_eq "SENT-6b a move asks first (exit 0); on the answer, its why holding a bar is written (exit 0), its bar as ¦" "0|0|1" "$FC_S6A|$RC|$(gc "|ref=$FC_SA|to=defer|.*|why=carry it ¦ the cache waits|" "$FC_LOG")"
fc_reset
fc_sdec() { fc_under Findings | awk 'f && /^[^ ]/ { exit } f { print } /^Awaiting your decision/ { f = 1 }' | fc_flat; }  # -> the decisions under Findings, flat
fc_record structure structure piece; fc_record structure-whole structure whole; fc_aw
fc_retype; fc_unpage
# fails-when: the card falls back to the reviewer's title, or prints the title of a finding that states no sentence.
FC_SAID='A failed write is reported as saved, so your change is lost'
fc_aw $'finding: 1 S2 on lib/x.sh:1 x_write at lib/x.sh:1 skips the rc of mv\nshown: 1 cat lib/x.sh\nsentence: 1 '"$FC_SAID."
fc_plan "$FC_GOOD"; fc_page
FC_SDEC="$(fc_sdec)"
expect_eq "SENT-7 AC-15.3 the finding for your decision prints the reviewer's sentence, with no file and line" "0|yes|0" \
  "$FC_RC|$(fc_has "$FC_SDEC" "$FC_SAID (decision")|$(printf '%s\n' "$FC_SDEC" | gc -E '[a-z./-]+\.(sh|md):[0-9]+')"
expect_eq "SENT-7b AC-10.2 …a finding that states no sentence is counted on one line and listed in the record by its title, and no line on the card says it states no sentence or prints that title" \
  "1|yes|0|" \
  "$(fc_count "1 finding with no sentence")|$(fc_has "$(fc_facts finding-unstated)" "a message could be clearer · record/wave-x/adversarial.md#1")|$(fc_out gc 'states no sentence')|$(fc_has "$FC_OUT" "a message could be clearer")"
fc_aw

section "§STATED: a carried finding is drawn on the release card in its stated sentence, word for word, and a sentence no page would show is refused when stated (AC-15.1)"
# fails-when: the card draws a carried finding as a count, or its sentence cut or reworded; a sentence stated for a note or
# an open S1, which no page draws, is written.
ST_SAID='A page cached before an edit is shown again, so you read words: the old ones.'
ST_ID=record/wave-x/structure.md#1
fc_record structure structure piece $'finding: 1 S3 on lib/x.sh:1 a cache keeps a page\nsentence: 1 a cached page is shown'
fc_aw $'finding: 1 S1 on lib/x.sh:1 a write is lost\nshown: 1 cat lib/x.sh\nsentence: 1 a write you make is lost'
fc_plan "$FC_GOOD
$(fc_deferred "$ST_ID")"
st_stated() { gc '|ev=finding|.*|stated=' "$FC_LOG"; }  # -> the sentences the run's log holds
poke "$RFC" finding-move "$ST_ID" stated "$ST_SAID"; ST_RC="$RC"
fc_page --preview
expect_eq "STATED-1 the carried finding's sentence is stated (exit 0) and written; the card (exit 0) draws it under Findings word for word, and no count of carried findings" \
  "0|1|0|1|0" "$ST_RC|$(st_stated)|$FC_RC|$(fc_carried | gc -xF "  S3   $ST_SAID")|$(fc_under Findings | gc 'carried as known limit')"
poke "$RFC" finding-move "$FC_FID" stated 'A note no page shows.'; ST_RN="$RC"; ST_ON="$OUT"
poke "$RFC" finding-move record/wave-x/adversarial-whole.md#1 stated 'An S1 no release carries.'; ST_R1="$RC"; ST_O1="$OUT"
expect_eq "STATED-2 a sentence for a note, and one for an open S1, is refused (exit 1 each) naming the finding and that no page shows it; the log still holds the one sentence" \
  "1|yes|yes|1|yes|yes|1" \
  "$ST_RN|$(fc_has "$ST_ON" "REFUSED — $FC_FID ")|$(fc_has "$ST_ON" 'no page shows')|$ST_R1|$(fc_has "$ST_O1" 'REFUSED — record/wave-x/adversarial-whole.md#1 ')|$(fc_has "$ST_O1" 'no page shows')|$(st_stated)"
fc_record structure structure piece; fc_aw; fc_unpage

section "§OWED-CHECKS: the card states each check owed before it, the whole-range release check, each planned whole run and each declared name, as run with its result and head, or not run"
# fails-when: rr_facts drops the fact, so the card says nothing of a check that is owed; or a run behind the head counts.
oc_rows() {  # <page> -> the page with the integrate row declaring copies and a planned whole run T4
  fc_inplace "$1" awk '/^\| T3 \| 8 \|/ { sub(/merge into main/, "merge into main · before-card: copies"); print
    print "| T4 | 5 | test | the whole run | T1 | 30 | REQ-1 | — | — |"; next } { print }'
}
oc_run() { printf 'run/v1|ev=run|log=.bionic/tmp/runs/%s.log|head=%s|dirty=0|rc=%s|sha256=0|starter=orchestrator%s|at=2026-10-12T14:30:00Z\n' "$@"; }  # <name> <head> <rc> [|<field>=<value>]
cp "$RFC/.bionic/config.yaml" "$TMPROOT/oc-cfg" 2>/dev/null; printf 'release-check: bash tests/a.test.sh\n' >> "$RFC/.bionic/config.yaml"
printf 'head=%s rc=0\nbase=%s (base-sha)\n' "$FC_R" "$FC_B" > "$FC_REC/release-check-oc.log"
OC_L="release check over ${FC_B:0:8}..$FC_H8"
fc_plan "$FC_GOOD
$(oc_run main-copies "$FC_C" 0 "|card=copies")" "" oc_rows; fc_page --preview; OC_T="$(fc_tests)"
expect_eq "OC-1 no run at the head: the release check, the planned whole run and the declared name each read not run, a run behind the head not counted" \
  "yes|yes|yes|" "$(fc_has "$OC_T" "$OC_L — not run")|$(fc_has "$OC_T" "T4, a planned whole run — not run")|$(fc_has "$OC_T" "copies — not run")|$(fc_has "$OC_T" "copies — ran")"
fc_plan "$FC_GOOD
$(fc_line check "$FC_R" 2026-10-12T14:20:00Z record/wave-x/release-check-oc.log)
$(oc_run main-copies-2 "$FC_R" 0 "|card=copies")
$(oc_run main-a.test.sh "$FC_R" 1 '|answers=T4')" "" oc_rows; fc_page --preview; OC_T="$(fc_tests)"
expect_eq "OC-2 each run at the head: read as run with its result and head" "yes|yes|yes" \
  "$(fc_has "$OC_T" "✅ $OC_L — ran rc=0 at $FC_H8")|$(fc_has "$OC_T" "✖️ T4, a planned whole run — ran rc=1 at $FC_H8")|$(fc_has "$OC_T" "✅ copies — ran rc=0 at $FC_H8")"
oc_shape() { bash -c '. "$1/roots.sh"; bionic_need plan-read.sh plan_shape_faults; plan_shape_faults "$2"; echo "rc=$?"' _ "$FC_LIB" "$PFC" 2>/dev/null | paste -sd'|' -; }
OC_S="$(oc_shape)"; sed -i.bak 's/^| T4 | 5 | test |/| T4 | 5 | tset |/' "$PFC"
expect_eq "OC-3 the write hook's shape check admits the mark, and reads a planted fault in the same row" "rc=1|yes" "$OC_S|$(fc_has "$(oc_shape)" 'kind tset is not one of')"
mv "$TMPROOT/oc-cfg" "$RFC/.bionic/config.yaml" 2>/dev/null || rm -f "$RFC/.bionic/config.yaml"
fc_unpage "$FC_REC/release-check-oc.log" "$PFC.bak"
oc_back_rows() {
  fc_inplace "$1" awk '/^\| T3 \| 8 \|/ { print; print "| T7 | 5 | test | the whole run | T1 | 30 | REQ-1 | — | — |"
    print "| T8 | 4 | test | the point · point | T1 | 30 | REQ-1 | — | — |"; print "| T9 | 4 | test | the point · point | T1 | 30 | REQ-1 | — | — |"; next } { print }'
}
OC_L1="$(s57_commit "$RFC" lib/x.sh 'a landing after the run')"
OC_L2="$(s57_commit "$RFC" lib/x.sh 'a second landing after the run')"
OC_SIDE="$(git -C "$RFC" commit-tree -p "$FC_B" -m 'a commit on a side branch' "$FC_B^{tree}")"
oc_line() { fc_under Tests | sed 's/^ *//' | /usr/bin/grep -Fx -- "$1" || true; }
oc_ans() { printf '%s %s — answered by the whole run at %s, rc=%s' "$@"; }
fc_plan "$FC_GOOD
$(oc_run main-whole "$FC_R" 0 '|answers=T7,T8,T9')" "" oc_back_rows; fc_page --preview
expect_eq "OC-4 a whole run two landings behind the head, answering T7, T8 and T9: each reads answered by it at its head, none reads not run" \
  "$(oc_ans ✅ 'T7, a planned whole run' "$FC_H8" 0)|$(oc_ans ✅ 'T8, a planned point run' "$FC_H8" 0)|$(oc_ans ✅ 'T9, a planned point run' "$FC_H8" 0)|" \
  "$(oc_line "$(oc_ans ✅ 'T7, a planned whole run' "$FC_H8" 0)")|$(oc_line "$(oc_ans ✅ 'T8, a planned point run' "$FC_H8" 0)")|$(oc_line "$(oc_ans ✅ 'T9, a planned point run' "$FC_H8" 0)")|$(fc_under Tests | /usr/bin/grep 'planned.* — not run')"
fc_plan "$FC_GOOD
$(oc_run main-whole "$FC_R" 1 '|answers=T7')
$(oc_run main-side "$OC_SIDE" 0 '|answers=T8')" "" oc_back_rows; fc_page --preview
expect_eq "OC-5 a run on a side branch outside the head's history answers nothing, beside one inside it that answers and reads its failure" \
  "$(oc_ans ✖️ 'T7, a planned whole run' "$FC_H8" 1)|❔ T8, a planned point run — not run|❔ T9, a planned point run — not run" \
  "$(oc_line "$(oc_ans ✖️ 'T7, a planned whole run' "$FC_H8" 1)")|$(oc_line '❔ T8, a planned point run — not run')|$(oc_line '❔ T9, a planned point run — not run')"
fc_reset

section "§REFUTED: a criterion the auditor refuted reads refuted on its decision line, never not run"
# fails-when: the row's reason sets the not-run words before the auditor's cell is read, so a refuted row reads not run.
fc_plan "$FC_GOOD
$(fc_line review "$FC_R" 2026-10-12T14:10:00Z record/wave-x/evidence.md evidence w-read fail piece)" "" fc_owed_now; fc_page
RF_T="$(fc_table | /usr/bin/grep -F '|key=row:AC-1.2|')"
expect_eq "RF-0 precondition: the card renders and holds a decision for the criterion the auditor refuted, with a why" "0|yes" "$FC_RC|$(fc_has "$RF_T" '|why=')"
expect_eq "RF-1 the refuted criterion's decision reads refuted by the auditor and holds no not-run words" "yes|" \
  "$(fc_has "$RF_T" '|why=refuted by the auditor')|$(fc_has "$RF_T" 'not run on this release')"
fc_unpage

section "§RUNS: the scorecard counts the whole runs from their run lines, and the narrow minutes from the room events"
# fails-when: the whole runs are counted from their proofs alone, so a stopped run is missing, or its booked copy is not
# read; or the narrow minutes are counted only while a row is ready, so an hour with rows waiting and room adds nothing.
rr_run() { printf 'run/v1|ev=run|log=%s|head=%s|dirty=0|rc=%s|sha256=0|starter=orchestrator|%sat=2026-10-12T10:%s:00Z\n' "$@"; }  # <log> <head> <rc> <answer fields and a bar, or nothing> <minute>
rr_rows() {  # <page> -> the page holding the planned whole runs: T5 a point, T9 the regression row
  fc_after_t2 "$1" '| T5 | 4 | test | the point · point | T1 | 30 | REQ-1 | — | — |\n| T9 | 5 | test | the whole run | T5 | 30 | REQ-1 | — | — |'
}
RR_W=record/wave-x
RR_EVS="$FC_GOOD
$(rr_run $RR_W/point-run-T5-b.log "$FC_B" 0 'answers=T5|' 15)
$(rr_run $RR_W/regression-run-T9.log "$FC_C" 0 'answers=T9|' 20)
$(rr_run $RR_W/regression-run-u.log "$FC_C" 0 'answers=unplanned|unplanned=1/1|reason=a shared file changed|' 30)
$(fc_line point "$FC_B" 2026-10-12T10:16:00Z $RR_W/point-run-T5-b.log)
$(fc_line regression "$FC_C" 2026-10-12T10:21:00Z $RR_W/regression-run-T9.log)
$(fc_line regression "$FC_C" 2026-10-12T10:31:00Z $RR_W/regression-run-u.log)
run/v1|ev=room|free=4|waiting=3|running=1|at=2026-10-12T11:00:00Z
run/v1|ev=room|free=0|waiting=3|running=5|at=2026-10-12T12:00:00Z"
rr_score() { fc_in "$POKER" landing-report --scorecard "$PFC" 2>/dev/null | /usr/bin/grep -E '^(whole runs|waste):'; }
rr_card() {  # <the stopped run's line> -> the scorecard's whole-runs and waste lines over the log holding it
  fc_plan "$RR_EVS
$1" "" rr_rows
  rr_score
}
# rp_plant <state|lists> <record>… -> the path of a leftover of 2.8.0's fold beside PFC's log, its head naming the log's end
rp_plant() {
  local c h
  c="$(_seal_copy "$PFC")" && [ -f "$c" ] || return 0
  h="off=$(wc -c < "$c" | tr -d ' ')"; [ "$1" = lists ] || h="$h|lines=$(awk 'END { print NR }' "$c")"
  if [ "$1" = state ]; then seal_leftover "$PFC" ".3124615347.$1" "state/v1|plugin=2.8.0|fold=3124615347|$h" "edge|$(tail -1 "$c")" "${@:2}"
  else seal_leftover "$PFC" ".3124615347.$1" "lists/v1|plugin=2.8.0|fold=3124615347|$h" "${@:2}"; fi
}
RR_OUT="$(rr_card "$(rr_run $RR_W/point-run-T5-a.log "$FC_B" 143 'answers=T5|' 10)")"
expect_contains "RUNS-1 AC-13.1 two planned rows run, one unplanned run and one stopped, three proofs: the stopped run is without a result" \
  "whole runs: 2 planned, 1 unplanned, 1 without a result · target 2 planned, at most 1 unplanned" "$RR_OUT"
expect_contains "RUNS-2 AC-13.4 room for four, three rows waiting and one running for 60 minutes, then none free: narrow 60 min" \
  "narrow 60 min" "$RR_OUT"
expect_contains "RUNS-3 a detached run stopped before its verb wrote its line is read from its booked copy, without a result" \
  "whole runs: 2 planned, 1 unplanned, 1 without a result" "$(rr_card "$(rr_run ".bionic/tmp/runs/point-T5_${FC_B:0:8}-run.sh.log" "$FC_B" 143 '' 10)")"
fc_plan "$RR_EVS" "" rr_rows
RR_U="whole|n=9|run/v1|ev=run|log=$RR_W/point-run-T5-b.log|answers=unplanned|at=2026-10-12T10:50:00Z"
RR_PL="$(rp_plant lists "$RR_U" "$RR_U")"; RR_PS="$(rp_plant state 'sum|of=room|n=2|s=0|t=36000|last=1|on=1|w=')"
expect_eq "RUNS-4 an unplanned run doubled in a leftover of the lists beside the copy and ten hours of room in a leftover state change neither scorecard line" \
  "2|1|whole runs: 2 planned, 1 unplanned, 0 without a result · target 2 planned, at most 1 unplanned|yes" \
  "$(gc '^whole|.*answers=unplanned' "$RR_PL" 2>/dev/null)|$(gc '^sum|of=room|.*t=36000' "$RR_PS" 2>/dev/null)|$(rr_score | tee "$TMPROOT/rr4" | /usr/bin/grep '^whole runs:')|$(fc_has "$(cat "$TMPROOT/rr4")" 'narrow 60 min')"

section "§OVERRUNS: the card lists each overrun line of the run's log with its budget, number and row"
# fails-when: the card reads overruns from the plan's text instead of the run's log, so one the log holds is absent,
# or lists an overrun with its budget, number or row missing.
OV_EVS="$FC_GOOD
run/v1|ev=overrun|budget=runs|n=7|amount=5|row=T4|at=2026-10-12T10:40:00Z
run/v1|ev=overrun|budget=tests|n=31|amount=30|row=-|at=2026-10-12T10:41:00Z"
fc_good; OV_NONE="$(fc_tests)"
fc_plan "$OV_EVS"; fc_page; OV_T="$(fc_tests)"
expect_eq "OV-0 precondition: the card renders (exit 0) and its Tests block holds a line" "0|yes" "$FC_RC|$(fc_has "$OV_T" 'whole suite: ')"
expect_eq "OV-1 a log with no overrun line: the card counts none" "" "$(fc_has "$OV_NONE" 'overrun')"
expect_eq "OV-2 AC-9.1 two overrun lines in the log: one line counts them, and the record lists each with its budget, number over the declared amount, and row" \
  "yes|yes|yes|" \
  "$(fc_has "$OV_T" '2 allowance overruns — record/wave-x/release-facts.md')|$(fc_has "$(fc_facts overrun)" 'runs 7/5, row T4')|$(fc_has "$(fc_facts overrun)" 'tests 31/30, no row')|$(fc_has "$OV_T" 'runs 7/5')"

section "§COUNTS: the record lists each kind of hand act with its count and the list's path, the card prints none of them, and the three counts of hand acts are one"
# fails-when: rr_facts emits one fact per act; the card draws a line per kind of act or the raw hand-holds line; or the
# so-far line counts the late turn ends, so it, the hand-holds line's acts= and the sum of the per-kind entries are three
# numbers; or the verb writes no list.
CN_EVS="$FC_GOOD
$(awk 'BEGIN { for (i = 0; i < 193; i++) {
  t = sprintf("2026-10-12T14:%02d:%02dZ", int(i / 60), i % 60)
  if (i < 164) printf "run/v1|ev=hand|what=amend|name=w-%d|by=fixture|why=widen the files|at=%s\n", i, t
  else printf "run/v1|ev=hand|what=bypass|act=landed T%d by hand|by=fixture|why=the line was down|at=%s\n", i, t }
  for (i = 1; i <= 3; i++) printf "run/v1|ev=hand|what=turn-end-unjudged|deadline=7|why=ran out of time|at=2026-10-12T15:00:0%dZ\n", i }')"
fc_plan "$CN_EVS"; rm -f "$FC_REC/hand-acts.md"; fc_page; CN_OUT="$FC_OUT"
CN_HAND="$(fc_facts handcount)"
expect_eq "CN-0 precondition: the card renders and its record lists a kind of hand act" "0|yes" "$FC_RC|$(fc_has "$CN_HAND" 'amend · ')"
expect_eq "CN-1 AC-15.2 AC-9.2 164 amends and 29 bypasses: one entry per kind, each with its count and the list's path, and no hand line or hand-holds line on the card" \
  "2|yes|yes|0|0" \
  "$(printf '%s\n' "$CN_HAND" | gc .)|$(fc_has "$CN_HAND" 'amend · 164 · record/wave-x/hand-acts.md')|$(fc_has "$CN_HAND" 'bypass · 29 · record/wave-x/hand-acts.md')|$(printf '%s\n' "$CN_OUT" | gc 'by hand: ')|$(printf '%s\n' "$CN_OUT" | gc '^hand-holds:')"
expect_eq "CN-2 …and no line above the Tests block holds a suite list or a suite's name, where the so-far line is drawn" "yes|0" \
  "$(fc_has "$(printf '%s\n' "$CN_OUT" | sed '/^Tests$/q')" 'run.so-far: ')|$(printf '%s\n' "$CN_OUT" | sed '/^Tests$/q' | gc -e 'suites=' -e '\.test\.sh')"
CN_SF="$(printf '%s\n' "$CN_OUT" | sed -n 's/.*run\.so-far: \([0-9][0-9]*\) act.*/\1/p')"
CN_ACTS="$(fc_facts handholds | sed -n 's/.*hand-holds: .* · acts=\([0-9][0-9]*\) · .*/\1/p')"
CN_SUM="$(printf '%s\n' "$CN_HAND" | awk -F' · ' '$2 ~ /^[0-9]+$/ { s += $2; n++ } END { if (n) print s }')"
expect_eq "CN-3 AC-15.2 with three late ends beside them: the so-far count, the hand-holds acts= and the per-kind sum are one number" \
  "193|193|193" "$CN_SF|$CN_ACTS|$CN_SUM"
expect_eq "CN-4 the acting draw wrote hand-acts.md, one line per act with its kind, time, what it was done to and why" "193|yes|yes" \
  "$(gc '^- ' "$FC_REC/hand-acts.md" 2>/dev/null)|$(fc_has "$(cat "$FC_REC/hand-acts.md" 2>/dev/null)" '- bypass · 2026-10-12T14:02:44Z · landed T164 by hand · the line was down')|$(fc_has "$(cat "$FC_REC/hand-acts.md" 2>/dev/null)" '- amend · 2026-10-12T14:00:00Z · w-0 · widen the files')"
CN_P="$(rp_plant lists 'hand|what=intruder|act=planted|why=a stored item|at=2026-10-12T16:00:00Z')"; fc_page
expect_eq "CN-5 a hand act planted in a leftover of the lists beside the copy is in no card's record, where the log's acts are" "1|yes|" \
  "$(gc '^hand|what=intruder' "$CN_P" 2>/dev/null)|$(fc_has "$(fc_facts handcount)" 'amend · 164')|$(fc_has "$FC_OUT$(cat "$FC_FACTS" 2>/dev/null)" 'intruder')"
rm -f "$FC_REC/hand-acts.md"

section "§OWN-ROWS: a row added by hand is a task the orchestrator added, on the card's calls and the sheet alike, and a review-born one is not"
# fails-when: a hand-added row is not counted, the card's so-far line lists the rows again, the sheet's line drops them,
# or a review-born row counts.
ow_edit() {
  bash -c '. "$1/seal.sh" && _seal_place "$2" && mkdir -p "$_SEAL_HOME" && cp "$2" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$1" || return 1
  fc_inplace "$1" awk '/^\| T3 \|/ { print; for (i = 4; i <= 6; i++) printf "| T%d | 4 | build | row | — | 30 | REQ-1 | lib/x.sh | — |\n", i; next } { print }'
}
fc_plan "$FC_GOOD
run/v1|ev=born|row=T5|reason=own|at=2026-10-12T10:40:00Z
run/v1|ev=born|row=T6|reason=review S1 on|finding=$FC_FID|at=2026-10-12T10:41:00Z" "" ow_edit
fc_page; OW_CARD="$(fc_out sed -n 's/.*\(run\.so-far: .*\)/\1/p')"
OW_SHEET="$(fc_in "$POKER" sitrep "$PFC" 2>/dev/null | /usr/bin/grep '^run\.so-far: ')"
expect_eq "OW-0 precondition: the card renders and both print a so-far line" "0|yes|yes" "$FC_RC|$(fc_has "$OW_CARD" 'so-far: ')|$(fc_has "$OW_SHEET" 'so-far: ')"
expect_eq "OW-1 T4 hand-added, T5 born own, T6 born of a review: the card's calls count two tasks added, and calls.md lists T4 and T5, each at its row's size" "yes|1|1" \
  "$(fc_has "$(fc_call_lines | fc_flat)" '2 tasks added')|$(fc_calls born | gc -x 'T4, added to the plan after its approval — no reason recorded · adds 30 min')|$(fc_calls born | gc -x 'T5, born on its own call — no reason recorded · adds 30 min')"
expect_eq "OW-2 the sheet lists the two rows on its so-far line, and the card's so-far line does not" "yes|" \
  "$(fc_has "$OW_SHEET" " · 2 rows made on the orchestrator's own call: T4, T5")|$(fc_has "$OW_CARD" "own call")"
expect_eq "OW-3 T6 is counted on neither" "|0" "$(fc_has "$OW_SHEET" T6)|$(fc_calls born | gc '^T6')"

section "§SCREEN: over 70 landings, 200 hand acts in two kinds and 50 criteria all discharged, the card is at most 100 lines"
# fails-when: the Tests block draws one line per landing again, or the landings line keeps each landing's suite list.
sc_criteria() {  # <page> -> the page's matrix holding fifty criteria, each discharged by its auditor's proof
  fc_inplace "$1" awk '/^\| — \| AC-1\.2 \|/ { for (i = 2; i <= 50; i++) printf "| — | AC-1.%d | T1 | — | planted defect %d goes red | — |\n", i, i; next } { print }'
  awk 'BEGIN { for (i = 2; i <= 50; i++) printf "run/v1|ev=proof|ac=AC-1.%d|evidence=record/generic-evidence.md|auditor=CONFIRMED|at=\n", i }' >> "$FC_EV"
}
for ((i = 1; i <= 70; i++)); do fc_published "T$((100 + i))" "$(s57_commit "$RFC" lib/x.sh "T$((100 + i)): landing $i")"; done > "$FC_SEED"
fc_plan "$CN_EVS
$(awk 'BEGIN { for (i = 0; i < 7; i++) printf "run/v1|ev=hand|what=amend|name=sc-%d|by=fixture|why=one more file|at=2026-10-12T16:00:0%dZ\n", i, i }')" "" sc_criteria
rm -f "$FC_REC/hand-acts.md"; fc_page --preview; SC_OUT="$FC_OUT"
expect_eq "SC-0 precondition: 70 landings green past the whole run, 200 acts by hand (171 amends and 29 bypasses), every criterion proved, and the card renders" \
  "70|yes|yes|0" "$(bash "$FC_READER" "$PFC" head-proof 2>/dev/null | gc '^landing .* green$')|$(fc_has "$SC_OUT" 'run.so-far: 200 acts taken by hand')|$(fc_has "$(fc_under 'Bottom line' | fc_flat)" 'Every criterion is proved')|$FC_RC"
expect_eq "SC-1 AC-15.1 the card is at most 100 lines" "yes" "$(printf '%s\n' "$SC_OUT" | wc -l | awk '{ print ($1 <= 100 ? "yes" : "no, " $1 " lines") }')"
expect_eq "SC-2 …one line counts the 70 landings, and no line holds a landing's suite list" "1|0" \
  "$(printf '%s\n' "$SC_OUT" | gc '70 landings since the whole run: 70 green, 0 red, 0 with no run$')|$(printf '%s\n' "$SC_OUT" | gc 'suites=')"
fc_reset
rm -f "$FC_SEED" "$FC_REC"/release-approval-*.md "$FC_REC/hand-acts.md"

section "§LATE-ENDS: the card counts the run's late turn ends in one line, and prints none when there are none"
# fails-when: the card draws a line for each late end, counts none, or prints a line when the run had none.
LE_EV='run/v1|ev=hand|what=turn-end-unjudged|deadline=7|why=ran out of time|at=2026-10-12T10:%s:00Z'
LE_EVS="$FC_GOOD
run/v1|ev=hand|what=amend|why=widen the files|at=2026-10-12T10:30:00Z
$(printf "$LE_EV\n" 41 42 43)"
fc_good; LE_NONE="$FC_RC|$(fc_out gc 'late turn end')"
fc_plan "$LE_EVS"; fc_page; LE_OUT="$(fc_out fc_flat)"
LE_LINES="$(fc_out gc 'late turn end')"
expect_eq "LE-0 precondition: the card renders and its record still counts the other hand act (amend 1)" "0|yes" "$FC_RC|$(fc_has "$(fc_facts handcount)" 'amend · 1 · record/wave-x/hand-acts.md')"
expect_eq "LE-1 three late ends in the log: one line carries the count 3 and the record's path, and no hand entry names an end" "1|1|0" \
  "$LE_LINES|$(fc_count '3 late turn ends, left unjudged')|$(printf '%s\n%s\n' "$FC_OUT" "$(fc_facts handcount)" | gc 'turn-end-unjudged')"
expect_eq "LE-2 a run with no late end: the card renders and prints no late-end line" "0|0" "$LE_NONE"

section "§CALLS: the orchestrator's calls are one section, one line of counts by sort and calls.md, whatever their number"
# fails-when: twenty calls take more lines than five; the section names no record, or its record lists a call without its
# reason; the card prints a call anywhere else: a count line of calls or raises, or the so-far line's rows. An entry
# of calls.md ends in no minutes and does not say none is recorded, or the person's raise is not listed as theirs.
ca_rulings() {  # <n> -> n design calls, each with its cause and what was decided
  awk -v n="$1" 'BEGIN { for (i = 1; i <= n; i++) printf "run/v1|ev=ruling|id=d%d|recorded=%d|writer=-|cause=cause %d|belongs=lib/x.sh|adds=15|answer=pass|by=rule|text=call %d|at=2026-10-12T10:%02d:00Z\n", i, 1792000000 + i, i, i, i }'
}
fc_plan "$FC_GOOD
$(ca_rulings 5)"; fc_page; CA_5="$(fc_call_lines)"; CA_5N="$(fc_calls design | gc .)"
fc_plan "$FC_GOOD
$(ca_rulings 20)"; fc_page; CA_20="$(fc_call_lines)"; CA_20N="$(fc_calls design | gc .)"
expect_eq "CA-0 precondition: both cards draw the section, and calls.md lists 5 and 20 design calls" "0|yes|yes|5|20" \
  "$FC_RC|$(fc_has "$CA_5" "Orchestrator's calls — 5 design calls")|$(fc_has "$CA_20" "Orchestrator's calls — 20 design calls")|$CA_5N|$CA_20N"
expect_eq "CA-1 AC-12.1 twenty calls take the lines five take, and each names calls.md" \
  "$(printf '%s\n' "$CA_5" | gc .)|yes|yes" \
  "$(printf '%s\n' "$CA_20" | gc .)|$(fc_has "$(printf '%s\n' "$CA_5" | fc_flat)" '— record/wave-x/calls.md')|$(fc_has "$(printf '%s\n' "$CA_20" | fc_flat)" '— record/wave-x/calls.md')"
expect_eq "CA-2 calls.md lists each call with what was decided and its reason" "1" \
  "$(fc_calls design | gc -x 'd7: call 7 — because cause 7 · opinion pass · review unanswered · adds 15 min')"

# One call of each sort the orchestrator makes, a raise the person made, listed as theirs, and a repeat the person made,
# which is no call.
CA_EVS="$FC_GOOD
run/v1|ev=ruling|id=f1|row=T7|recorded=1792000300|writer=-|cause=three rows fix lib/x.sh|belongs=lib/x.sh|answer=pass|by=fourth-fix|text=split the reader|adds=20|at=2026-10-12T10:40:00Z
run/v1|ev=raise|allowance=fix-cap|from=2|to=3|by=orchestrator|row=T7|why=the fourth fix is owed past the cap|adds=30|at=2026-10-12T10:41:00Z
run/v1|ev=born|row=T7|reason=review S2 on|at=2026-10-12T10:41:30Z
run/v1|ev=repeat|head=$FC_R|from=$FC_C|by=orchestrator|why=code landed past the full run|adds=45|at=2026-10-12T10:42:00Z
run/v1|ev=ruling|id=b5|row=T5|recorded=1792000400|writer=-|cause=the tick misreads a row|belongs=lib/x.sh|answer=pass|by=task-add|text=Read the row.|adds=25|at=2026-10-12T10:43:00Z
run/v1|ev=born|row=T5|reason=own|at=2026-10-12T10:43:30Z
run/v1|ev=born|row=T6|reason=review S4 off|judged=a leftover in code this run opened|by=orchestrator|at=2026-10-12T10:44:00Z
run/v1|ev=raise|allowance=overrun-tests|from=10000|to=12000|by=Pat|said=raise tests to 12000|adds=10|at=2026-10-12T10:45:00Z
run/v1|ev=repeat|head=$FC_R|from=$FC_C|by=person|why=run it once more|at=2026-10-12T10:46:00Z"
fc_plan "$CA_EVS"; fc_page; CA_OUT="$FC_OUT"; CA_SEC="$(fc_call_lines | fc_flat)"
expect_eq "CA-3 precondition: the card draws the section" "0|yes" "$FC_RC|$(fc_has "$CA_SEC" "Orchestrator's calls — ")"
expect_eq "CA-4 AC-19.1 AC-35.1 the section counts the fourth fix, the raise and the repeat, each in its sort, the two tasks added, and the person's raise as theirs" \
  "Orchestrator's calls — 1 fourth-fix call · 1 raise of the fix cap · 1 repeated full run · 2 tasks added · 1 raise by the person — record/wave-x/calls.md" "$CA_SEC"
expect_eq "CA-5 AC-19.1 AC-35.1 calls.md lists the three with their reasons and the minutes each adds" "1|1|1" \
  "$(fc_calls fourth-fix | gc -x 'T7: split the reader — because three rows fix lib/x.sh · opinion pass · adds 20 min')|$(fc_calls raise | gc -x 'T7: fix-cap 2 to 3 — because the fourth fix is owed past the cap · adds 30 min')|$(fc_calls repeat | gc -x "at ${FC_R:0:8}: a full run again, past ${FC_C:0:8} — because code landed past the full run · adds 45 min")"
expect_eq "CA-6 AC-35.1 a task born on its own call and one born of a finding the policy leaves out are listed with their reasons and minutes, the second naming no row of the plan; a review-born one is not" "1|1|0" \
  "$(fc_calls born | gc -x 'T5, born on its own call: Read the row. — because the tick misreads a row · adds 25 min')|$(fc_calls born | gc -x 'T6, born of a finding the fix policy leaves out — because a leftover in code this run opened · adds not recorded')|$(fc_calls born | gc '^T7')"
expect_eq "CA-7 AC-35.1 the person's raise is listed in calls.md as theirs with its minutes, and leaves the record; their repeat is no call" "1|0|1|0" \
  "$(fc_calls person-raise | gc -xF 'overrun-tests 10000 to 12000 — because Pat raised it: "raise tests to 12000" · adds 10 min')|$(fc_facts raise | gc 'overrun-tests 10000 to 12000')|$(fc_facts repeat | gc 'run it once more')|$(fc_calls repeat | gc 'run it once more')"
expect_eq "CA-7b AC-35.1 every entry of calls.md ends in its minutes, or says none is recorded" "6|6" \
  "$(gc '^- ' "$FC_REC/calls.md")|$(gc -E '^- .* · adds ([0-9]+ min|not recorded)$' "$FC_REC/calls.md")"
CA_REST="$(printf '%s\n' "$CA_OUT" | awk 'f && $0 == "" { f = 0 } index($0, "Orchestrator'"'"'s calls — ") == 1 { f = 1 } !f')"
expect_eq "CA-8 AC-12.1 no other line of the card prints a call: no count of calls or raises, no row the orchestrator added (the rest of the card read: its Tests block)" \
  "yes|0|0|0|0" \
  "$(fc_has "$CA_REST" 'whole suite: ')|$(printf '%s\n' "$CA_REST" | gc 'calls the orchestrator made')|$(printf '%s\n' "$CA_REST" | gc 'raise')|$(printf '%s\n' "$CA_REST" | gc "own call")|$(printf '%s\n' "$CA_REST" | gc 'calls\.md')"
fc_good
expect_eq "CA-9 a run with no call: the section says none, and the card renders" "0|Orchestrator's calls — none" "$FC_RC|$(fc_call_lines | fc_flat)"
fc_plan "$FC_GOOD
run/v1|ev=ruling|id=dg1|row=|writer=-|question=adversarial|recorded=1792000500|cause=each writer drops its error|belongs=lib/x.sh|missed=each fix read one writer|adds=20|answer=pass|by=diagnosis|text=one error path|at=2026-10-12T10:47:00Z"
fc_page
expect_eq "CA-10 a diagnosis is counted in a sort of its own, and calls.md lists it with its question and what the last attempt missed, never as a design call" \
  "0|Orchestrator's calls — 1 diagnosis — record/wave-x/calls.md|1|0" \
  "$FC_RC|$(fc_call_lines | fc_flat)|$(fc_calls diagnosis | gc -x 'dg1, adversarial: one error path — because each writer drops its error; the last attempt missed it: each fix read one writer · opinion pass · review unanswered · adds 20 min')|$(fc_calls design | gc .)"

section "§RUN-COUNTS: release-note folds the run's counts at its instant from the calls the card draws, a waived criterion apart from the met"
# fails-when: the entry's calls are counted apart from the card's, a call or a waiver written after the instant is
# counted, a waived criterion is counted among the met, or a whole run is counted but once per log its proofs cite.
rn_counts() {  # <instant> -> the `run:` lines inside the fence release-note prints at the head and that instant
  fc_in "$POKER" release-note --at "$FC_R" --on "$1" "$PFC" 2>&1 | awk '/^```/ { f = !f; next } f && /^run: /'
}
fc_plan "$CA_EVS
run/v1|ev=waiver|ac=AC-1.2|by=Pat|said=I waive AC-1.2|at=2026-10-12T10:50:00Z
$(fc_line point "$FC_C" 2026-10-12T10:52:00Z record/wave-x/p.log)
$(fc_floor "$FC_R")"; fc_page
expect_eq "RC-0 precondition: the card counts six calls in five sorts" \
  "0|Orchestrator's calls — 1 fourth-fix call · 1 raise of the fix cap · 1 repeated full run · 2 tasks added · 1 raise by the person — record/wave-x/calls.md" \
  "$FC_RC|$(fc_call_lines | fc_flat)"
expect_eq "RC-1 AC-25.1 AC-27.1 past every fact: one line of counts, each sort the card's, the waived criterion apart from the met, the point's run and the regression's, proved twice" \
  "run: tasks=3 landed=2 planned=3 added=0 · full-runs=2 · criteria=2 met=1 waived=1 · calls=6 born=2 fourth-fix=1 person-raise=1 raise=1 repeat=1" \
  "$(rn_counts 2026-10-15T00:00:00Z)"
expect_eq "RC-2 at 10:41:30 only T1's landing and the raise are written by then: T2's landing, the later calls, the waiver and the full run are not counted" \
  "run: tasks=3 landed=1 planned=3 added=0 · full-runs=0 · criteria=2 met=1 waived=0 · calls=1 raise=1" \
  "$(rn_counts 2026-10-12T10:41:30Z)"
# The card's title and acceptance line against the entry's line, both over the run RC-1 counts.
rc_card() { fc_out awk 'match($0, / [0-9]+ of [0-9]+ tasks landed/) { split(substr($0, RSTART + 1), a, " "); l = a[1]; t = a[3] }
  /acceptance/ && match($0, /[0-9]+ of [0-9]+ criteri(on|a) proved/) { split(substr($0, RSTART), a, " "); c = a[3]; w = 0
    if (match($0, /[0-9]+ waived by you/)) w = substr($0, RSTART, RLENGTH) + 0 }
  END { printf "landed=%s tasks=%s criteria=%s waived=%s", l, t, c, w }'; }
expect_eq "RC-3 AC-25.1 the card prints the tasks landed, the criteria and the waived the entry folds over the same run" \
  "landed=2 tasks=3 criteria=2 waived=1|landed=2 tasks=3 criteria=2 waived=1" \
  "$(rc_card)|$(rn_counts 2026-10-15T00:00:00Z | awk '{ for (i = 1; i <= NF; i++) { split($i, k, "="); v[k[1]] = k[2] } } END { printf "landed=%s tasks=%s criteria=%s waived=%s", v["landed"], v["tasks"], v["criteria"], v["waived"] }')"

section "§AMENDMENTS: the line of calls counts each amendment of the approved plan, and calls.md lists each with the person's words and what it adopted"
# fails-when: an amendment is on no line of the card; calls.md omits it, its words, what it adopted or the minutes of the
# rows it added, or quotes the answer recorded where its ask's close holds the words typed; a run with no amendment reads
# otherwise than before.
AM_EVS="$FC_GOOD
run/v1|ev=cancel|of=approval|key=step3|by=Pat|said=take T5 and the tools room|via=amend|at=2026-10-12T10:50:00Z
run/v1|ev=approval|key=step3|by=Pat|said=approved|message=m-1|via=amend|first=2026-10-12T09:00:00Z|added=T5|changed=T1|allowances=overrun-tools|at=2026-10-12T10:50:00Z
run/v1|ev=ask|key=approve:amend|reply=approve plan|message=m-1|typed=take T5 and the tools room|at=2026-10-12T10:50:00Z
run/v1|ev=cancel|of=approval|key=step3|by=Pat|said=drop T6|via=amend|at=2026-10-12T10:55:00Z
run/v1|ev=approval|key=step3|by=Pat|said=drop T6|via=amend|first=2026-10-12T09:00:00Z|dropped=T6|at=2026-10-12T10:55:00Z
run/v1|ev=published|row=T5|commit=$FC_C|at=2026-10-12T10:56:00Z"
# The row the first amendment adds, kept as approved, so it is the amendment's and no task added after the approval.
am_edit() {
  fc_inplace "$1" awk '{ print } /^\| T3 \|/ { print "| T5 | 4 | build | the y writer | — | 40 | REQ-1 | lib/y.sh | — |" }' || return 1
  bash -c '. "$1/seal.sh" && _seal_place "$2" && mkdir -p "$_SEAL_HOME" && cp "$2" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$1"
}
fc_plan "$AM_EVS" "" am_edit; fc_page; AM_SEC="$(fc_call_lines | fc_flat)"
expect_eq "AM-1 two amendments: the line of calls counts them, naming calls.md" "0|Orchestrator's calls — 2 plan amendments — record/wave-x/calls.md" "$FC_RC|$AM_SEC"
expect_eq "AM-2 calls.md lists each with what it adopted and the person's words, and the minutes of the rows it added, the first as typed" "1|1" \
  "$(fc_calls amend | gc -xF 'added T5; changed T1; allowances added overrun-tools — because Pat approved it: "take T5 and the tools room" · adds 40 min')|$(fc_calls amend | gc -xF 'dropped T6 — because Pat approved it: "drop T6" · adds 0 min')"
# The approved text goes back to the page the sections after this one were written against.
fc_page15 > "$TMPROOT/am-page" && bash -c '. "$1/seal.sh" && _seal_place "$2" && cp "$3" "${_SEAL_FILE%.seal}.approved"' _ "$FC_LIB" "$PFC" "$TMPROOT/am-page"
fc_good
expect_eq "AM-3 a run with no amendment: the line says none, and calls.md lists none" "0|Orchestrator's calls — none|0" "$FC_RC|$(fc_call_lines | fc_flat)|$(fc_calls amend | gc .)"

section "§RULINGS: calls.md lists each design call with the opinion's answer and the review's, and one kept over an objection"
# fails-when: rr_facts lists only passed calls, counts a stamp, or reads the wrong review answer.
IN_W="the run keeps moving while the person is away, staging around each item only the person can settle,"
RU_EVS="$FC_GOOD
run/v1|ev=ruling|id=r1|recorded=1792000000|cause=c|answer=pass|at=2026-10-12T10:30:00Z
run/v1|ev=ruling|id=r1|shown=2|at=2026-10-12T10:31:00Z
run/v1|ev=ruling|id=r2|recorded=1792000100|cause=c|answer=object|kept=over-objection|fallback=f|at=2026-10-12T10:32:00Z
run/v1|ev=ruling|id=r3|recorded=1792000200|cause=c|at=2026-10-12T10:32:30Z
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z 'record/wave-x/structure-whole.md|calls=r1:PASS,r2:FAIL' structure w-read pass whole)
run/v1|ev=instruct|act=given|id=I1|said=keep the run moving|at=2026-10-12T10:33:00Z
run/v1|ev=instruct|act=given|id=I2|said=stage around the person|at=2026-10-12T10:34:00Z
run/v1|ev=instruct|act=disposed|id=I2|to=carried|ref=continuation.md|at=2026-10-12T10:35:00Z
run/v1|ev=instruct|act=given|id=I3|said=$IN_W and so on|at=2026-10-12T10:35:30Z
run/v1|ev=raise|from=2|to=3|row=T9|by=orchestrator|at=2026-10-12T10:36:00Z"
fc_plan "$RU_EVS"; fc_page; RU_OUT="$(fc_out fc_flat)"
expect_eq "RU-0 precondition: the card renders (exit 0) and draws its Tests block" "0|yes" "$FC_RC|$(fc_has "$RU_OUT" 'whole suite: ')"
expect_eq "RU-1 r1, r2 kept over the objection, and r3 with no answer: an entry each, written before calls carried minutes, so none is recorded, and three design calls counted" "1|1|1|yes" \
  "$(fc_calls design | gc -x 'r1 — because c · opinion pass · review PASS · adds not recorded')|$(fc_calls design | gc -x 'r2 — because c · opinion object · kept over-objection · fallback f · review FAIL · adds not recorded')|$(fc_calls design | gc -x 'r3 — because c · opinion not asked · review unanswered · adds not recorded')|$(fc_has "$RU_OUT" "Orchestrator's calls — 3 design calls · 1 raise of the fix cap")"

section "§INSTRUCTIONS: the card counts each standing instruction with no home, and none that has one"
# fails-when: rr_facts reads no instruction lines, or names a disposed one.
expect_eq "IN-1 I1 and I3 given and not disposed, I2 disposed: one line counts two, the record names I1 with its words, and none names I2" "1|1|0" \
  "$(fc_count '2 standing instructions with no home')|$(fc_facts instruction | gc '^I1: "keep the run moving"$')|$(fc_facts instruction | gc '^I2')"
expect_eq "IN-2 the record keeps long words whole" "yes" "$(fc_has "$(fc_facts instruction)" "I3: \"$IN_W and so on\"")"

section "§RAISES: an allowance the approved plan states is raised on the person's reply to its ask, the number in it, and every reader of it reads the raise"
# fails-when: a raise line of the run's log is absent from the card; budget-rule, the code room or the fix cap reads the
# approved text past a raise; a raise is written with no reply to its ask, on a number passed to the verb, for an
# allowance the plan does not state, or names the person with no words beside it, or with no minutes.
ra_rule() { sed 's/^release: 1\.0\.0$/&\noverrun-tests: 10000/' "$1" > "$1.n" && mv "$1.n" "$1"; }
ra_said() { gc '|ev=raise|' "$FC_LOG" || :; }
ra_lib() { ( cd "$RFC" && bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/plan-read.sh" && shift && "$@"' _ "$FC_LIB" "$@" 2>&1 ); }
expect_eq "RA-1 a raise line written before raises named their allowance reads as the fix cap's: listed with its row among the calls, and the cap is its 3" \
  "1|3" "$(fc_calls raise | gc -x 'T9: fix-cap 2 to 3 — no reason recorded · adds not recorded')|$(ra_lib units_fix_cap "$PFC")"
fc_plan "$FC_GOOD
run/v1|ev=approval|key=size-room|by=fixture|said=room for T9: 47,000 characters|n=47000|at=2026-10-12T10:20:00Z" "" ra_rule
fc_on_log owed_approved_keep "$PFC" || echo "RA: the approved text of $PFC was not kept"
RA_BEFORE="$(cd "$RFC" && bash "$CARD" budget-rule "$PFC" tests)|$(cd "$RFC" && bash "$CARD" size-room "$PFC")|$(ra_lib units_fix_cap "$PFC")"
expect_eq "RA-2 precondition: the approved plan states overrun-tests: 10000, the person approved a room of 47,000, the cap is its rigor's default" \
  "0 10000 approved|47000 fixture|1" "$RA_BEFORE"
# A budget's one ask, as a landing past it opens it: keyed by the budget, its answer the raise's slot.
ra_poke() { fc_ap raise overrun-tests "$@"; }
ra_budget() { fc_on_log owed_open --answers "raise $1 to <n>" "budget:$1" "budget: $1 of T1" "$2" >/dev/null; }
ra_open() { fc_owed | gc -x "$1" || :; }
RA_AT=2030-01-01T00:00:00.000Z
ra_budget tests 'tests 9000/0 at the landing of T1, past its rule of 10000 over: nothing landed, and the person rules'
ra_budget code 'code 900/0 at the landing of T1, past its rule of 500 over: nothing landed, and the person rules'
ra_poke --adds 10
expect_eq "RA-3 no reply to the budget's ask yet: refused (exit 1), nothing appended, the ask open" "1|0|1" "$RC|$(ra_said)|$(ra_open budget:tests)"
ra_poke 12000 'raise tests to 12000' --adds 10
expect_eq "RA-3b a number or words passed to the verb: the usage error (exit 2), nothing appended" "2|0" "$RC|$(ra_said)"
fc_ap raise overrun-tools --adds 10; RA_UNSTATED="$RC|$(ra_said)"
expect_eq "RA-4 an allowance the approved plan does not state: refused (exit 1), nothing appended" "1|0" "$RA_UNSTATED"
expect_contains "RA-4b …naming the allowance" 'states no overrun-tools to raise' "$OUT"
SAID_AT="$RA_AT" said_as typed "$RFC" 'raise tests to 9000'; ra_poke --adds 10
expect_eq "RA-5 a number not above the allowance's value: not raised (exit 0) naming it, no raise appended, the ask asked again" "0|0|yes|1" \
  "$RC|$(ra_said)|$(fc_has "$OUT" '9000 is not above its value, 10000')|$(ra_open budget:tests)"
fc_ap raise fix-cap --adds 10; RA_ASK="$RC|$(ra_open raise:fix-cap)|$(fc_has "$OUT" 'Reply "raise fix-cap to <n>".')"
expect_eq "RA-5b an allowance no landing asks: the verb opens its ask, stating the slot, and appends no raise (exit 0)" "0|1|yes|0" "$RA_ASK|$(ra_said)"
# fails-when: the raise reads the first digits, so T9 is the number.
SAID_AT="$RA_AT" said_as typed "$RFC" 'Give T9 one more fix: fix-cap 4'; fc_ap raise fix-cap --adds 10
expect_eq "RA-5c a message that is not the ask's answer gives no number: refused (exit 1), nothing appended" "1|0" "$RC|$(ra_said)"
ra_poke
expect_eq "RA-5d AC-35.1 a raise naming no task and stating no minutes: the usage error (exit 2) naming them, nothing appended" "2|0|yes" \
  "$RC|$(ra_said)|$(fc_has "$OUT" "--adds <the minutes it adds>")"
fc_ap raise size-room --adds 10
fc_page --preview; RA_ASKED="$(fc_decisions | fc_flat)"
SAID_AT="$RA_AT" said_as typed "$RFC" 'raise tests to 12000' 'raise size-room to 50,000' 'raise fix-cap to 4'
ra_poke --adds 10; RA_RC="$RC"
fc_ap raise size-room --adds 10; RA_RC="$RA_RC|$RC"
fc_ap raise fix-cap --adds 10; RA_RC="$RA_RC|$RC"
expect_eq "RA-6 the person's words raise each of the three kinds (exit 0 each)" "0|0|0" "$RA_RC"
expect_eq "RA-7 AC-10.1 budget-rule tests prints 12000 approved+raise, the code room 50000 and the fix cap 4: each reader reads the raise" \
  "0 12000 raised|50000 $GIT_AUTHOR_NAME|4" "$(cd "$RFC" && bash "$CARD" budget-rule "$PFC" tests)|$(cd "$RFC" && bash "$CARD" size-room "$PFC")|$(ra_lib units_fix_cap "$PFC")"
expect_eq "RA-8 AC-9.2 the raise names the person beside the words they typed, and the allowance before and after" "1" \
  "$(gc "|ev=raise|allowance=overrun-tests|from=10000|to=12000|by=$GIT_AUTHOR_NAME|said=raise tests to 12000|adds=10|at=" "$FC_LOG")"
RA_N="$(ra_said)"; RA_W="$(ra_lib allowance_raise "$PFC" overrun-tests 12000 13000 10 "$GIT_AUTHOR_NAME" '' >/dev/null; echo $?)"
expect_eq "RA-9 AC-9.2 the one writer refuses a raise naming the person with no words (exit 2), nothing appended" "3|2|3" "$RA_N|$RA_W|$(ra_said)"
RA_W="$(ra_lib allowance_raise "$PFC" overrun-tests 12000 13000 '' orchestrator '' >/dev/null; echo $?)"
expect_eq "RA-9b AC-35.1 the one writer refuses a raise with no number of minutes (exit 2), nothing appended" "2|3" "$RA_W|$(ra_said)"
fc_page; RA_OUT="$(fc_out fc_flat)"
expect_eq "RA-10 AC-10.1 AC-35.1 the person's raise is theirs: calls.md lists it with its allowance, its value before and after, the words and its minutes, and the card draws no line of it" "0|yes|0" \
  "$FC_RC|$(fc_has "$(fc_calls person-raise)" "overrun-tests 10000 to 12000 — because $GIT_AUTHOR_NAME raised it: \"raise tests to 12000\" · adds 10 min")|$(fc_out gc '10000 to 12000')"
expect_eq "RA-11 AC-8.2 before the raise both budgets' asks are the person's decisions; after it, the tests budget's is closed and not listed, the code budget's still is" \
  "yes|yes|0|yes|1" \
  "$(fc_has "$RA_ASKED" 'Not by reply: tests 9000/0')|$(fc_has "$RA_ASKED" 'Not by reply: code 900/0')|$(fc_decisions | gc 'tests 9000/0')|$(fc_has "$(fc_decisions | fc_flat)" 'Not by reply: code 900/0')|$(ra_open budget:code)"
fc_on_log owed_open --answers "raise tests to 15000;raise tests to <n>" --proposes budget:tests "budget: tests of T1" "raise tests to 15000 lets T1 in" >/dev/null
SAID_AT=2030-01-01T00:10:00.000Z said_as typed "$RFC" 'Yes.'; ra_poke --adds 5
expect_eq "RA-12 a budget's ask that proposes a number: yes raises it to that number (exit 0), recording the answer proposed, and closes the ask" \
  "0|1|0" "$RC|$(gc "|ev=raise|allowance=overrun-tests|from=12000|to=15000|by=$GIT_AUTHOR_NAME|said=raise tests to 15000|adds=5|at=" "$FC_LOG")|$(ra_open budget:tests)"
rm -f "$(fc_on_log owed_approved "$PFC")"

section "§STANDING-USES: the card counts the standing approvals and their uses, the record lists each with one line per use and its date, and none when the log holds none"
# fails-when: rr_facts stops passing the standing approvals or their uses to the card, or the card draws one for a log with none.
SU_EVS="$FC_GOOD
run/v1|ev=approval|key=standing.1|by=$GIT_AUTHOR_NAME|scope=approval:deploy-web|covers=deploy-web:T3:1.1|said=deploys are yours|at=2026-10-12T10:30:00Z
run/v1|ev=approval|key=deploy-web|by=standing.1|said=deploys are yours|at=2026-10-13T10:31:00Z"
fc_good; SU_NONE="$FC_RC|$(fc_out gc 'standing approval')|$(fc_facts standing | gc .)"
fc_plan "$SU_EVS"; fc_page; SU_OUT="$(fc_out fc_flat)"
expect_eq "SU-0 precondition: the card renders (exit 0) and its Tests block holds a line" "0|yes" "$FC_RC|$(fc_has "$(fc_tests)" 'whole suite: ')"
expect_eq "SU-1 a standing approval and one use: one count line, the record listing the approval with its words, then the use with its date" "1|yes|yes" \
  "$(fc_count '2 standing approvals and uses')|$(fc_has "$(fc_facts standing)" 'standing: standing.1 approval:deploy-web — deploys are yours')|$(fc_has "$(fc_facts standing)" 'standing.1 covered deploy-web · 2026-10-13')"
expect_eq "SU-2 a log with no standing approval: the card renders and neither it nor its record names one" "0|0|0" "$SU_NONE"

section "§STANDING-RED: a standing red is named by the tick, the sitrep and the card, each with its suite and head, until its suite next runs green"
# fails-when: one of the three prints nothing of an open standing red, the card's `standing-red` fact is not emitted, or one of them still names it after a later green verdict of its suite.
SD_WORDS="its failing lines fail at the accepted head too"
SD_LINE="standing red a.test.sh at ${FC_C:0:8}: $SD_WORDS"
SD_STAND="run/v1|ev=standing|head=$FC_C|suite=a.test.sh|lines=1|log=/fixture/standing-a.log|cause=code|against=-|at=2026-10-12T14:00:00Z"
SD_PUB="run/v1|ev=published|row=T6|commit=$FC_F6|kind=queue|by=w-T6|why=landed|at=2026-10-12T14:10:00Z"
sd_card() { fc_page --preview; fc_tests; }  # -> the card's Tests block
sd_sitrep() { fc_in "$POKER" sitrep "$PFC" 2>/dev/null; }
sd_tick() { rm -f "$RFC/.bionic/tmp/tick-digest-$SID.state" "$RFC/.bionic/tmp/line-told-$SID.state"; sd_tick_on; }  # -> the tick's output, as a session's first
sd_tick_on() { POKE_BOUND=180 poke_pressure "$RFC" 8192 1.0 tick; printf '%s\n' "$OUT"; }  # -> the tick's output, past what the session was told
sd_names() {  # <text> -> yes when the text holds the line
  case "$(printf '%s\n' "$1" | fc_flat)" in *"$SD_LINE"*) echo yes ;; esac
}
fc_plan "$FC_GOOD
$SD_STAND
$SD_PUB" "" fc_t6_row
SD_CARD="$(sd_card)"; SD_SR="$(sd_sitrep)"; SD_TICK="$(sd_tick)"
expect_eq "sd0 precondition: the card renders its Tests block, the sitrep prints its suites line and the tick prints its sitrep line (the extractors read real output)" "yes|yes|yes" \
  "$(fc_has "$SD_CARD" 'whole suite: ')|$(fc_has "$SD_SR" 'tests.suites-run: ')|$(fc_has "$SD_TICK" 'poker: sitrep ')"
expect_eq "sd1 the tick, the sitrep and the card each print standing red a.test.sh at ${FC_C:0:8}" "yes|yes|yes" "$(sd_names "$SD_TICK")|$(sd_names "$SD_SR")|$(sd_names "$SD_CARD")"
# sd1m: the mutant card, its `standing-red` fact not emitted
SD_MUT="$TMPROOT/sd-mut"; rm -rf "$SD_MUT"; mkdir -p "$SD_MUT/payload"
fc_copy "$SD_MUT"
sed '/standing-red/d' "$BIONIC_HOOKS_DIR/poker/plan.sh" > "$SD_MUT/hooks/poker/plan.sh"
expect_eq "sd1m-pre the plant changed the copy's plan.sh (it emits the fact today)" "1" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/plan.sh" "$SD_MUT/hooks/poker/plan.sh" && echo 0 || echo 1)"
SD_MCARD="$( ( cd "$RFC" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$SD_MUT/hooks/session-poker.sh" release-approval --preview "$PFC" 2>/dev/null ) \
  | awk 'f && $0 == "" { exit } f { print } $0 == "Tests" || index($0, "Tests — ") == 1 { f = 1 }' | fc_flat)"
expect_eq "sd1m the card with its standing-red fact not emitted still renders its Tests block and names nothing of the standing red" "yes|" "$(fc_has "$SD_MCARD" 'whole suite: ')|$(sd_names "$SD_MCARD")"
# sd2: a later green verdict of a.test.sh closes it
SD_GREEN="run/v1|ev=verdict|row=T6|commit=$FC_F6|suite=a.test.sh|result=green|log=/fixture/T6-green.log|at=2026-10-12T14:20:00Z"
fc_plan "$FC_GOOD
$SD_STAND
$SD_PUB
$SD_GREEN" "" fc_t6_row
SD_CARD2="$(sd_card)"; SD_SR2="$(sd_sitrep)"; SD_TICK2="$(sd_tick)"
expect_eq "sd2-pre the same three surfaces still print (their extractors read real output)" "yes|yes|yes" \
  "$(fc_has "$SD_CARD2" 'whole suite: ')|$(fc_has "$SD_SR2" 'tests.suites-run: ')|$(fc_has "$SD_TICK2" 'poker: sitrep ')"
expect_eq "sd2 after a later green verdict of a.test.sh none of the three names it" "||" "$(sd_names "$SD_TICK2")|$(sd_names "$SD_SR2")|$(sd_names "$SD_CARD2")"
printf 'run/v1|ev=published|row=T7|commit=%s|kind=queue|by=w-T7|why=landed|at=2026-10-12T14:30:00Z\n' "$FC_F6" >> "$FC_LOG"; seal_fixture "$PFC" "$FC_LOG"
SD_P="$(rp_plant state "pub|row=T8|first=2026-10-12T14:30:00Z|n=1|ev=published|row=T8|commit=$FC_F6|kind=queue|by=w-T8|why=landed|at=2026-10-12T14:30:00Z")"; SD_TICK3="$(sd_tick_on)"
expect_eq "sd3 a landing in a leftover state beside the copy is owed by no tick, where the log's new landing is" "1|yes|" \
  "$(gc '^pub|row=T8|' "$SD_P" 2>/dev/null)|$(fc_has "$SD_TICK3" "LANDED T7 $FC_F6")|$(fc_has "$SD_TICK3" 'LANDED T8')"

section "§STANDING-FINDINGS: a question's newest pass is its whole reading: a defect two passes registered is listed once on the card, in the Known limits and in the PR facts"
# Two passes of adversarial, registered by proof-add review: the first defers two defects, the second restates one of them in
# its own words and drops the other. Each deferral states its Known-limits sentence from its record.
# fails-when: a defect both passes registered prints twice on the card, the rendered Known limits or the PR facts, or the defect
# the second pass dropped prints at all.
sf_rec() {  # <name> <finding and sentence lines> <count> -> a rated adversarial pass over B..C in the readers' grammar
  printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\nfindings: %s\n%s\n\nwhat the reader found\n' \
    "${FC_B:0:10}" "${FC_C:0:10}" "$3" "$2" > "$FC_REC/$1.md"
}
SF_A=record/wave-x/critic-adversarial.md; SF_B=record/wave-x/critic-adversarial-2.md
sf_rec critic-adversarial $'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page\nsentence: 1 A stale cache can serve you an old page.\nfinding: 2 S3 on lib/x.sh:1 the log is never rotated\nsentence: 2 A busy log is never rotated and fills the disk.' 2
sf_rec critic-adversarial-2 $'finding: 1 S3 on lib/x.sh:1 the cache serves a page from before an edit\nsentence: 1 After an edit the cache may still show the page as it was.\nrestates: 1 record/wave-x/critic-adversarial.md#9' 1
fc_plan "$FC_GOOD"
new_roster "$RFC"
fc_crit() {  # <name> <question> <record>... -> a critic's roster row pushed the severity scale, its Files those records
  local n="$1" q="$2" f; shift 2; f="$(printf ',.bionic/docs/%s' "$@")"
  printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="$n" agent_id="a-$n" subagent_type=bionic:critic pushed=severity files="${f#,}")" "$q" >> "$(roster_of "$RFC")"
}
fc_crit sf-crit adversarial "$SF_A" "$SF_B"
poke "$RFC" proof-add review "$SF_A" --question adversarial --reader sf-crit; SF_R1="$RC"; SF_O1="$OUT"
poke "$RFC" proof-add review "$SF_B" --question adversarial --reader sf-crit; SF_R2="$RC"; SF_O2="$OUT"
SF_ST=""; for SF_ID in "$SF_A#1" "$SF_A#2" "$SF_B#1"; do
  SF_S="$(sed -n "s/^sentence: ${SF_ID##*#} //p" "$RFC/.bionic/docs/${SF_ID%#*}")"; poke "$RFC" finding-move "$SF_ID" stated "$SF_S"; SF_ST="$SF_ST$RC"
done
# Acknowledged, the reader no longer holds the acting draw early.
printf 'sweeper-ledger/v1|event=ack|name=sf-crit|at=2026-10-12T15:00:00Z\n' >> "$(ack_ledger_of "$RFC")"
expect_eq "(sf0) precondition: both passes register (exit 0), proof-add writes each deferral, and each states its sentence (exit 0 each)" "0|0|3|000" \
  "$SF_R1|$SF_R2|$(gc '^run/v1|ev=finding|ref=record/wave-x/critic-adversarial[-2]*\.md#[12]|severity=S3|.*to=deferred' "$FC_LOG")|$SF_ST"
expect_eq "(sf0b) the second pass registers with its link to no finding reported, and the finding stands on its own" "1" "$(printf '%s\n' "$SF_O2" | gc -F "$SF_B#1 restates $SF_A#9, which names no finding")"
[ "$SF_R1$SF_R2" = 00 ] || printf '%s\n%s\n' "$SF_O1" "$SF_O2" | sed 's/^/    | /' | head -12
sf_count() {  # <poker> -> `<card>|<known-limits-part>|<pr-facts>`: the lines naming the cache defect, then the rotated-log defect, on each; the card's with its record's
  local p="${1:-$POKER}" card kl pr
  card="$( fc_in "$p" release-approval "$PFC" 2>/dev/null \
    | awk 'f && $0 == "" { exit } f { print } $0 == "Findings" || index($0, "Findings — ") == 1 { f = 1 }')"
  card="$card"$'\n'"$(for k in finding finding-fixed finding-carried finding-unlogged finding-unstated; do fc_facts "$k"; done)"
  fc_changelog
  fc_in "$p" known-limits-part T3 >/dev/null 2>&1
  kl="$(git -C "$RFC" show HEAD:CHANGELOG.md | awk '/^### Known limits/ { f = 1; next } /^#/ { f = 0 } f && /^- /')"
  fc_reset
  pr="$( fc_in "$p" pr-facts 2>/dev/null | awk '/^## Known limits/ { f = 1; next } /^## / { f = 0 } f && /^- /')"
  printf '%s|%s|%s~%s|%s|%s' "$(printf '%s\n' "$card" | gc -i 'cache')" "$(printf '%s\n' "$kl" | gc -i 'cache')" \
    "$(printf '%s\n' "$pr" | gc -i 'cache')" "$(printf '%s\n' "$card" | gc -i 'rotated')" \
    "$(printf '%s\n' "$kl" | gc -i 'rotated')" "$(printf '%s\n' "$pr" | gc -i 'rotated')"
}
SF_N="$(sf_count)"
expect_eq "(sf1) one line per defect on the card, in known-limits-part and in the PR facts" "1|1|1~0|0|0" "$SF_N"
# The mutant keys each pass by its record path in the kept fold, so the first pass is never superseded.
SF_M="$TMPROOT/sf-mut"; mkdir -p "$SF_M/payload"; SF_P=payload/scripts/lib/reader.sh
# card.sh finds session-poker.sh through payload/hooks.
fc_copy "$SF_M" && ln -s ../hooks "$SF_M/payload/hooks"
anchor file payload/scripts/lib/reader.sh '"|scope=" vf("scope")' '"|scope=" vf("evidence")' "$SF_M/$SF_P"
expect_eq "(sf1-m) the plant keys passes by record path, and under it the card, the Known limits and the PR facts each list the cache defect twice and the dropped one once" \
  "1|2|2|2~1|1|1" "$(cmp -s "$BIONIC_HOOKS_DIR/../$SF_P" "$SF_M/$SF_P" && echo 0 || echo 1)|$(sf_count "$SF_M/hooks/session-poker.sh")"
fc_reset; fc_unpage "$FC_REC"/critic-adversarial*.md "$(roster_of "$RFC")"

section "§PLAIN: a decision says in a sentence what is decided, and for each answer what follows"
# fails-when: a decision is drawn as an id and a status word alone: a criterion's without its Test design row's words, a
# finding's without its sentence, an ask's without its own text; an answer names no consequence.
# pl_plain <decision> -> `<heading words>|<answers>|<answers that name what follows>`: the heading's words past its id, the
# answer lines, and those whose text after the answer is four words or more
pl_plain() {
  local a; a="$(fc_answers "$1")"
  printf '%s|%s|%s' "$(printf '%s\n' "$1" | awk '/^[0-9]+\. |^- Not by reply: / { h = 1 } h && !/^   - / { print } /^   - / { exit }' | fc_flat | wc -w | tr -d ' ')" \
    "$(printf '%s\n' "$a" | gc .)" "$(printf '%s\n' "$a" | awk -F': ' 'NF > 1 { $1 = ""; if (split($0, w, " ") >= 4) n++ } END { print n + 0 }')"
}
PL_SAID='A failed write is reported as saved, so your change is lost'
fc_aw $'finding: 1 S2 on lib/x.sh:1 x_write skips the rc of mv\nshown: 1 cat lib/x.sh\nsentence: 1 '"$PL_SAID."
fc_plan "$FC_GOOD" "" fc_owed_now
fc_ask budget:tests 'tests 9000/0 at the landing of T1, past its rule of 4000 over: nothing landed, and the person rules'
fc_page --preview
PL_ROW="$(fc_decision 'AC-1.2')"; PL_FIND="$(fc_decision "$PL_SAID")"; PL_ASK="$(fc_decision 'tests 9000/0 at the landing of T1')"
expect_eq "PLAIN-0 precondition: the card draws (exit 0), and the extractor finds the criterion's, the finding's and the ask's decision" "0|yes|yes|yes" \
  "$FC_RC|$([ -n "$PL_ROW" ] && echo yes)|$([ -n "$PL_FIND" ] && echo yes)|$([ -n "$PL_ASK" ] && echo yes)"
expect_eq "PLAIN-1 AC-8.1 the criterion's decision is said in its Test design row's words, what its test fails when, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(fc_has "$(printf '%s' "$PL_ROW" | fc_flat)" 'Its test fails when: a second planted defect.')|$(fc_answers "$PL_ROW" | /usr/bin/grep -q '^waive (recommended, default): AC-1.2 is waived on your word' && echo yes)|$(fc_answers "$PL_ROW" | /usr/bin/grep -q '^run it: AC-1.2 stays open' && echo yes)|$(pl_plain "$PL_ROW" | cut -d'|' -f2-)"
expect_eq "PLAIN-2 AC-8.1 the finding's decision is its stated sentence, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(fc_has "$(printf '%s' "$PL_FIND" | fc_flat)" "$PL_SAID")|$(fc_answers "$PL_FIND" | /usr/bin/grep -q '^fix now, one row (recommended, default): a row is added to fix it' && echo yes)|$(fc_answers "$PL_FIND" | /usr/bin/grep -q '^carry: it ships as a known limit' && echo yes)|$(pl_plain "$PL_FIND" | cut -d'|' -f2-)"
expect_eq "PLAIN-3 AC-8.1 the ask is drawn in its own text, not by reply, and each of its two answers says what follows" \
  "yes|yes|yes|2|2" "$(printf '%s\n' "$PL_ASK" | head -1 | /usr/bin/grep -q '^- Not by reply: tests 9000/0 at the landing of T1' && echo yes)|$(fc_answers "$PL_ASK" | /usr/bin/grep -q '^raise: reply "raise tests to <n>"; overrun-tests is raised to that number' && echo yes)|$(fc_answers "$PL_ASK" | /usr/bin/grep -q '^keep: the rule stands, and the row past it lands only once its change fits under it' && echo yes)|$(pl_plain "$PL_ASK" | cut -d'|' -f2-)"
expect_eq "PLAIN-4 AC-8.1 no decision is an id and a status word alone: each heading holds more than six words" "yes|yes|yes" \
  "$([ "$(pl_plain "$PL_ROW" | cut -d'|' -f1)" -gt 6 ] && echo yes)|$([ "$(pl_plain "$PL_FIND" | cut -d'|' -f1)" -gt 6 ] && echo yes)|$([ "$(pl_plain "$PL_ASK" | cut -d'|' -f1)" -gt 6 ] && echo yes)"
expect_eq "PLAIN-5 AC-7.1 the line under the title is the page for the person's decisions, counting the ask apart from those the reply answers" "yes" \
  "$(fc_out sed -n 2p | /usr/bin/grep -qE '^This page is for your decisions: you owe [0-9]+, [0-9]+ answered by your reply and 1 in your own words\.$' && echo yes)"
fc_aw

section "§STRUCTURE-FINDING: a structure finding carried is counted among the card's findings, and its record holds its sentence"
# A structure reviewer writes its flag as a numbered finding like any reviewer; one rated S3 on is deferred, so carried.
# fails-when: a structure reading's findings are left out of the card's count, or carried with no sentence.
SR_REL=record/wave-x/critic-structure.md
SR_SAID='Two copies of the page size can drift apart.'
printf '%s\n' "reviewed: ${FC_B:0:10}..${FC_C:0:10}" "question: structure" "result: flag" "scope: piece" \
  "check: reuse FLAG lib/x.sh:1 sizes the page again, as lib/y.sh does" "check: one-site PASS one owner each" \
  "check: first-principles PASS no cause worked around" "findings: 1" \
  "finding: 1 S3 on lib/x.sh:1 the page size is computed in two places" "sentence: 1 $SR_SAID" > "$RFC/.bionic/docs/$SR_REL"
fc_plan "$FC_GOOD"
sr_count() { fc_out sed -n 's/^Findings — \([0-9][0-9]*\)$/\1/p'; }  # the card's count of findings, empty for none
sr_carried() { fc_carried | gc .; }  # the carried findings the card draws
fc_good; SR_N0="$(sr_count)"; SR_C0="$(sr_carried)"
new_roster "$RFC"
fc_crit sr-crit structure "$SR_REL"
poke "$RFC" proof-add review "$SR_REL" --question structure --reader sr-crit; SR_RC="$RC"
printf 'sweeper-ledger/v1|event=ack|name=sr-crit|at=2026-10-12T15:00:00Z\n' >> "$(ack_ledger_of "$RFC")"
poke "$RFC" finding-move "$SR_REL#1" stated "$SR_SAID"
expect_eq "(sr0) precondition: the structure reading registers (exit 0) and writes the finding's deferral" "0|1" \
  "$SR_RC|$(gc "^run/v1|ev=finding|ref=$SR_REL#1|severity=S3|.*to=deferred" "$FC_LOG")"
[ "$SR_RC" = 0 ] || fc_show
# The acting draw is taken once the reader is acknowledged, while no reader is open.
fc_page; SR_C1="$((SR_C0 + 1))"
expect_eq "(sr1) the card's count of findings rises by one with the structure reading, and its carried findings with it" \
  "$(( ${SR_N0:-0} + 1 ))|$SR_C1" "$(sr_count)|$(sr_carried)"
expect_eq "(sr2) …the card draws the structure finding in its sentence, which the reviewer's record holds" "1|1" \
  "$(fc_carried | gc -xF "  S3   $SR_SAID")|$(gc -xF "sentence: 1 $SR_SAID" "$RFC/.bionic/docs/$SR_REL")"
# A duplication is rated S2: nothing carries it, so it waits on the person as one line, as any open finding does.
SR_REL2=record/wave-x/critic-structure-2.md
sed -e 's/^result: flag$/result: fail/' -e 's/^check: reuse FLAG /check: reuse FAIL /' -e 's/^finding: 1 S3 /finding: 1 S2 /' -e 's/^sentence: 1 .*/shown: 1 cat lib\/x.sh\n&/' "$RFC/.bionic/docs/$SR_REL" > "$RFC/.bionic/docs/$SR_REL2"
fc_crit sr-crit2 structure "$SR_REL2"
poke "$RFC" proof-add review "$SR_REL2" --question structure --reader sr-crit2; SR_RC2="$RC"
[ "$SR_RC2" = 0 ] || fc_show
fc_page --preview
SR_DEC="$(fc_sdec)"
expect_eq "(sr3) a structure finding rated S2 registers open (exit 0), and the card draws it as a line awaiting the person's decision" \
  "0|0|1" "$SR_RC2|$(gc "^run/v1|ev=finding|ref=$SR_REL2#1|.*to=deferred" "$FC_LOG")|$(printf '%s\n' "$SR_DEC" | /usr/bin/grep -F "${SR_SAID%.}" | gc 'S2 .*(decision [0-9]')"
rm -f "$RFC/.bionic/docs/$SR_REL" "$RFC/.bionic/docs/$SR_REL2" "$FC_REC"/release-approval-*.md "$(roster_of "$RFC")"

section "§FINDING-STANDS: a finding stands from the pass that raised it until it is settled, whatever pass of its question comes after"
# Structure: a failing pass with one open S2 finding, then a clean pass that does not restate it. Adversarial: a pass whose
# deferred finding states its sentence, then a pass restating it by its title; a pass whose finding a landed row fixes, then
# a pass restating it. The newest pass of a question gives its verdict; its findings never end another pass's.
# fails-when: a replaced pass's open finding leaves the standing list or the card when a later pass registers, or a
# restated finding loses the sentence its earlier id carries, or keeps a fix the restating pass read.
fst_rec() {  # <name> <question> <result> <count> [<line>...] -> a pass over B..C in the readers' grammar
  local n="$1" q="$2" r="$3" c="$4"; shift 4
  { printf 'reviewed: %s..%s\nquestion: %s\nresult: %s\nscope: piece\nfindings: %s\n' "${FC_B:0:10}" "${FC_C:0:10}" "$q" "$r" "$c"
    [ $# -eq 0 ] || printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } > "$FC_REC/$n.md"
}
fst_stand() { fc_lib 'proof_findings_standing "$2" "$3"'; }
fst_said() { fc_lib 's="$(proof_finding_stated "$2" "$4")"; printf "%s rc=%s" "$s" "$?"' "$1"; }
FST_A=record/wave-x/critic-structure.md; FST_B=record/wave-x/critic-structure-2.md
FST_SAID='A probe finding that no task, waiver or deferral answers.'
FST_CK=('check: one-site PASS one owner each' 'check: first-principles PASS no cause worked around')
fst_rec critic-structure structure fail 1 'check: reuse FAIL lib/x.sh:1 sizes the page again' "${FST_CK[@]}" \
  'finding: 1 S2 on lib/x.sh:1 a probe finding left open' 'shown: 1 cat lib/x.sh' "sentence: 1 $FST_SAID"
fst_rec critic-structure-2 structure pass 0 'check: reuse PASS no new site' "${FST_CK[@]}"
fc_plan "$FC_GOOD"
new_roster "$RFC"
fc_crit fst-crit structure "$FST_A" "$FST_B"
poke "$RFC" proof-add review "$FST_A" --question structure --reader fst-crit; FST_R1="$RC"; FST_O1="$(fc_owed | gc -x 'waive:structure')"
poke "$RFC" proof-add review "$FST_B" --question structure --reader fst-crit; FST_R2="$RC"
expect_eq "(fst0) precondition: the failing pass registers and opens the structure waive ask, and the clean pass registers (exit 0 each)" "0|1|0" \
  "$FST_R1|$FST_O1|$FST_R2"
[ "$FST_R1$FST_R2" = 00 ] || fc_show
expect_eq "(fst1) the open finding of the replaced pass still stands, rated to fix" "$FST_A#1 S2 on fix" \
  "$(fst_stand | /usr/bin/grep -F 'critic-structure' | awk '{ print $1, $2, $3, $4 }')"
fc_page --preview
FST_DEC="$(fc_sdec)"
expect_eq "(fst2) the card draws it awaiting the person's decision, and the structure verdict is the clean pass's" "1|✅" \
  "$(printf '%s\n' "$FST_DEC" | /usr/bin/grep -F "${FST_SAID%.}" | gc 'S2 .*(decision [0-9]')|$(cv_mark structure)"
expect_eq "(fst3) the clean pass closes the waive ask, as the judge reads the question covered; the finding stands on its own (fst1, fst2)" "0" "$(fc_owed | gc -x 'waive:structure')"
rm -f "$FC_REC"/critic-structure*.md "$FC_REC"/release-approval-*.md "$(roster_of "$RFC")"

# A restated finding is the same finding: the sentence stated on its earlier id holds for it, and a fix for it landed past the
# head the restating pass read.
FST_C=record/wave-x/critic-adversarial.md; FST_D=record/wave-x/critic-adversarial-2.md
FST_CS='A stale cache can serve you an old page.'
fst_rec critic-adversarial adversarial fail 3 'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page' "sentence: 1 $FST_CS" \
  'finding: 2 S2 on lib/x.sh:2 the writer drops its error' 'shown: 2 cat lib/x.sh' 'finding: 3 S2 on lib/x.sh:3 the lock is never freed' 'shown: 3 cat lib/x.sh'
fst_rec critic-adversarial-2 adversarial fail 3 'finding: 1 S3 on lib/x.sh:1 the cache keeps an old page' \
  'finding: 2 S2 on lib/x.sh:2 the writer loses its error' 'shown: 2 cat lib/x.sh' "restates: 2 $FST_C#2" \
  'finding: 3 S2 on lib/x.sh:3 the lock leaks' 'shown: 3 cat lib/x.sh' "restates: 3 $FST_C#3"
FC_F6="$(s57_commit "$RFC" lib/x.sh 'T6: the writer reports its error')"
fc_published T6 "$FC_F6" > "$FC_SEED"
FST_EV="$FC_GOOD
$(fc_line review "$FC_C" 2026-10-12T12:30:00Z "$FST_C" adversarial w-read flag piece)
run/v1|ev=finding|ref=$FST_C#1|severity=S3|reach=on|to=deferred|title=the cache keeps an old page|at=2026-10-12T12:31:00Z
run/v1|ev=born|row=T6|reason=review S2 on|finding=$FST_C#2|at=2026-10-12T12:45:00Z
$(fc_line review "$FC_F6" 2026-10-12T14:30:00Z "$FST_D" adversarial w-read fail piece)"
fc_plan "$FST_EV" "" fc_t6_row
poke "$RFC" finding-move "$FST_C#1" stated "$FST_CS"; FST_R3="$RC"
FST_ST="$(fst_stand)"
fst_ids() { printf '%s\n' "$1" | awk '/critic-adversarial/ { print $1 }' | paste -sd'|' -; }  # <standing> -> its adversarial ids
fst_d2() { printf '%s\n' "$1" | /usr/bin/grep -F "$FST_D#2 " | awk '{ print $1, $2, $3, $4 }'; }  # <standing> -> the second pass's #2 rating
expect_eq "(fst4) precondition: the earlier id's sentence is stated (exit 0), and the standing list holds the newest pass's three findings" "0|3" \
  "$FST_R3|$(printf '%s\n' "$FST_ST" | gc critic-adversarial-2)"
expect_eq "(fst5) each restated finding stands once, by its newest id, by its title or by the link under a new title" "$FST_D#1|$FST_D#2|$FST_D#3" "$(fst_ids "$FST_ST")"
expect_eq "(fst6) the restated deferral carries the sentence stated on its earlier id" "${FST_CS} rc=0" "$(fst_said "$FST_D#1")"
FST_D2="$(fst_d2 "$FST_ST")"; fc_plan "$FST_EV" "s/=$FC_F6|evidence/=$FC_C|evidence/" fc_t6_row
expect_eq "(fst7) the finding restated by link, which a landed row fixed on its earlier id, reads fixed to a pass read before the fix, and stands to one read at it" \
  "$FST_D#2 S2 on fixed~$FST_D#2 S2 on fix" "$(fst_d2 "$(fst_stand)")~$FST_D2"
/usr/bin/grep -v '^restates:' "$FC_REC/critic-adversarial-2.md" > "$FC_REC/fst.md"; mv "$FC_REC/fst.md" "$FC_REC/critic-adversarial-2.md"; FST_ST="$(fst_stand)"
expect_eq "(fst8) with no link, two titles are two findings: the earlier lock finding stands beside the later, and the fix leaves the later open" \
  "$FST_D#1|$FST_D#2|$FST_D#3|$FST_C#3~$FST_D#2 S2 on fix" "$(fst_ids "$FST_ST")~$(fst_d2 "$FST_ST")"
fc_reset; fc_unpage "$FC_SEED" "$FC_REC"/critic-adversarial*.md

section "§SLOW-RECORD: the card's record lists each suite past the limit with its seconds, in the tick's sentence, until it next runs under it (AC-38.2, AC-27.1)"
# fails-when: plan.sh's `slow-suite` fact is not emitted or card.sh lists it nowhere in the record; line_slow_open takes a
# discarded verdict's time as the suite's newest, or keeps a suite its later run brought under the limit; or the card or
# the tick spells the slow sentence itself. The limit is one second, as tests/slow-suite.test.sh sets it.
export BIONIC_LINE_SUITE_BAR=1
sl_v() { printf 'run/v1|ev=verdict|row=T1|commit=%s|suite=tests/%s|result=%s|log=-|actual=%s|at=2026-10-12T10:%s:00Z\n' "$FC_C" "$@"; }
sl_draw() {  # <events> -> SL_REC, the slow suites the acting draw's record lists; SL_TICK, the tick's slow lines
  fc_plan "$FC_GOOD
$1"; fc_page; SL_REC="$(fc_facts slow-suite)"
  SL_TICK="$(sd_tick | sed -n 's/^poker: \(slow .*\)/\1/p')"
}
sl_line() { printf '%s\n' "$1" | /usr/bin/grep -F "slow $2 "; }  # <lines> <suite file> -> its line
SL_EVS="$(sl_v b.test.sh green 5 31; sl_v c.test.sh green 0 32; sl_v d.test.sh green 7 33)"
sl_draw "$SL_EVS"
expect_eq "sl0 precondition: the acting draw renders (exit 0), counts two slow suites on one line and its record lists them; the tick names a slow suite" \
  "0|1|2|yes" "$FC_RC|$(fc_count '2 suites over ten minutes')|$(printf '%s\n' "$SL_REC" | gc .)|$(fc_has "$SL_TICK" 'slow ')"
expect_eq "sl1 the record names b at its 5 s and d at its 7 s, and not c, which ran under the limit" "yes|yes|" \
  "$(fc_has "$SL_REC" 'slow b.test.sh 5s at its last landing')|$(fc_has "$SL_REC" 'slow d.test.sh 7s at its last landing')|$(fc_has "$SL_REC" 'c.test.sh')"
expect_eq "sl2 the record's line for b is the tick's line for b, one sentence (the line read is non-empty)" "yes|$(sl_line "$SL_TICK" b.test.sh)" \
  "$([ -n "$(sl_line "$SL_REC" b.test.sh)" ] && echo yes)|$(sl_line "$SL_REC" b.test.sh)"
sl_draw "$SL_EVS
$(sl_v b.test.sh discarded 0 34; sl_v c.test.sh discarded 9 35; sl_v d.test.sh green 0 36)"
expect_eq "sl3 later, a discarded b and c move no time and d runs under the limit: the record still names b at 5 s, and neither c nor d" \
  "0|yes||" "$FC_RC|$(fc_has "$SL_REC" 'slow b.test.sh 5s')|$(fc_has "$SL_REC" 'c.test.sh')|$(fc_has "$SL_REC" 'd.test.sh')"
unset BIONIC_LINE_SUITE_BAR

section "§WHOLE-FORM: the card's ask states the three whole answers, and a whole answer counts only in a form it states"
# fails-when: the card's ask states any other line; an approved typed for another ask publishes the release or is spent
# by the reply; the stated form leaves the card unanswered, or its close drops the words typed; or the card's last line
# names a form its ask does not state.
fc_states() { fc_on_log owed_answers_of "$1" "$PFC" "$RFC" | paste -sd';' -; }  # <key>
fc_said() { gc -F "|message=$1" "$FC_LOG"; }  # <message id> -> how many lines of the run's log name it
wf_card() { fc_plan "$FC_GOOD"; fc_unpage; fc_typed; }
WF_COPY=copy:c0ffee000001; WF_M=60000000-0000-4000-8000-0000000000; WF_P="$FC_REC/release-approval-$FC_H8.md"
wf_card; fc_page
expect_eq "WF-0 drawn by release-approval with no other ask open, the card's ask states the three whole answers, and its last line names the first" \
  "0|approved;all recommended;all default|yes" "$FC_RC|$(fc_states reply:release)|$(fc_has "$(fc_out fc_flat)" 'Reply "approved"')"
fc_typed_id approved ${WF_M}a0; fc_reply
expect_eq "WF-1 …a plain approved answers the card (exit 0), approving the release on that message, its close keeping the words typed" "0|1|1|1" \
  "$RC|$(fc_nrel)|$(gc -F "message=${WF_M}a0" "$WF_P")|$(/usr/bin/grep -F '|key=reply:release|' "$FC_LOG" | gc -F '|typed=approved')"
fc_reset; wf_card; fc_ap "$WF_COPY"
expect_eq "WF-2 precondition: approve $WF_COPY with no ask opens one stating approved, recording nothing (exit 0)" "0|approved|0" "$RC|$(fc_states "approve:$WF_COPY")|$(fc_appr "$WF_COPY" | gc .)"
fc_page
expect_eq "WF-3 the card drawn next states its approval by its name, and its last line names that form" \
  "0|release: approved;all recommended;all default|yes" "$FC_RC|$(fc_states reply:release)|$(fc_has "$(fc_out fc_flat)" 'Reply "release: approved"')"
fc_typed_id approved ${WF_M}a1; fc_reply
expect_eq "WF-4 a plain approved, typed for the copy, answers nothing on the card: refused (exit 1), the release not approved, the page unanswered, the message unspent" \
  "1|0|0|0" "$RC|$(fc_nrel)|$(gc '^replied: ' "$WF_P")|$(fc_said ${WF_M}a1)"
expect_contains "WF-4b …and the refusal names the form the card's ask states" 'Reply "release: approved"' "$OUT"
fc_ap "$WF_COPY"
expect_eq "WF-5 …approve $WF_COPY still takes it (exit 0), closing its ask on that message" "0|1|1|yes" \
  "$RC|$(fc_appr "$WF_COPY" | gc .)|$(/usr/bin/grep -F "|ev=ask|key=approve:$WF_COPY|" "$FC_LOG" | gc -F "message=${WF_M}a1")|$([ "$(fc_said ${WF_M}a1)" -gt 0 ] && echo yes)"
fc_typed_id 'release: approved' ${WF_M}a2; fc_reply
expect_eq "WF-6 then release: approved answers the card (exit 0), approving the release on that message" "0|1|1" \
  "$RC|$(fc_nrel)|$(gc -F "message=${WF_M}a2" "$WF_P")"
# fails-when: a word typed to the card's page answers the card drawn again at a new head; or a plain approved typed
# while another ask stated it approves the release, by the reply or approve release, even once that ask closed; or one
# typed before that ask opened does not.
wf_rel() { fc_typed_id "$1" "$2" "$3"; shift 3; poke "$RFC" "$@"; WF_R="$RC|$(fc_nrel)"; }  # <typed> <id> <year> <verb>...
fc_reset; wf_card; fc_page; fc_typed_id '1 approve' ${WF_M}b0
s57_commit "$RFC" CHANGELOG.md 'T2: again' >/dev/null; BIONIC_NOW_EPOCH=4102444800 fc_page; fc_ap release; WF_A="$RC"; fc_reply
expect_eq "WF-7 the card drawn again at a new head: 1 approve typed to the first page answers neither approve release nor the reply" "0|1|1|0" "$FC_RC|$WF_A|$RC|$(fc_nrel)"
wf_rel '1 approve' ${WF_M}b1 2101 reply
expect_eq "WF-7b …typed after it, it approves" "0|1" "$WF_R"
fc_reset; wf_card; fc_page; fc_ap "$WF_COPY"; wf_rel approved ${WF_M}b2 2099 reply
expect_eq "WF-8 the card's ask opened before the copy's: a plain approved is refused, unspent" "1|0|0" "$WF_R|$(fc_said ${WF_M}b2)"
expect_eq "WF-8b …naming release: approved and the copy's question" "yes|yes" "$(fc_has "$OUT" '"release: approved"')|$(fc_has "$OUT" "$WF_COPY: approved")"
wf_late() { BIONIC_NOW_EPOCH=4102444800 wf_rel "$WF_COPY: approved" ${WF_M}c$1 2099 approve "$WF_COPY"; wf_rel approved ${WF_M}d$1 2101 "${@:2}"; WF_R="$WF_R|$(fc_appr release | gc ${WF_M}d$1)"; }  # <n> <verb>...
wf_late 1 reply
expect_eq "WF-8c …still refused once the copy's ask closed in 2100, and approved typed after it approves" "0|1|1" "$WF_R"
wf_9() { fc_plan "$(fc_floor "$FC_B" a.test.sh)"; fc_typed; fc_relask; fc_ap "$WF_COPY"; wf_rel approved ${WF_M}b4 2099 approve release; }
wf_9
expect_eq "WF-9 approve release, a copy's ask opened after its own: a plain approved is refused, naming release: approved" "1|0|yes" "$WF_R|$(fc_has "$OUT" '"release: approved"')"
wf_rel 'release: approved' ${WF_M}b5 2099 approve release
expect_eq "WF-9b …and release: approved approves" "0|1" "$WF_R"
wf_9; wf_late 2 approve release
expect_eq "WF-9c …as WF-8c, by approve release" "0|1|1" "$WF_R"
fc_reset; wf_card; fc_page; fc_typed_id approved ${WF_M}b6; BIONIC_NOW_EPOCH=4102444800 fc_ap "$WF_COPY"; fc_reply
expect_eq "WF-9d approved typed before a copy's ask opened answers the card" "0|1" "$RC|$(fc_nrel)"
cp "$BIONIC_HOOKS_DIR/poker/judge.sh" "$IP_M/hooks/poker/"; ln -sf ../hooks "$IP_M/payload"; { echo '[ "$1" != release ] || exit 64'; cat "$FC_LIB/../card.sh"; } > "$IP_M/payload/scripts/card.sh"
wf_card; POKER="$IP_M/hooks/session-poker.sh" fc_page; WF_A="$FC_RC|$(fc_states reply:release)"; fc_page
expect_eq "WF-10 a draw card.sh refuses closes the card's ask, and the next opens it" "2||0|approved;all recommended;all default" "$WF_A|$FC_RC|$(fc_states reply:release)"
fc_reset; fc_unpage; fc_retype

finish
