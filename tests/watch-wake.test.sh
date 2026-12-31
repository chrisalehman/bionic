#!/bin/bash
# Tests for what a pass owes: the acts it names (§WAKE to §UNMET-ROLE), what is remembered of an act owed and handed over
# (§OWED, §HELD), what the person's phone hears when a watcher dies or an act stays owed (§WITNESS), and what the run's
# log says of each hand-over (§WAKE-COUNT).
# The fixtures are tests/watch.prelude.sh's, shared with tests/watch.test.sh and tests/watch-hook.test.sh.
# Usage: bash tests/watch-wake.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

. "$(dirname "$0")/watch.prelude.sh"

wk_msg() {
  jq -nc --arg b "<teammate-message teammate_id=\"$1\" color=\"blue\" summary=\"r\">
report
</teammate-message>" '{type:"user",timestamp:"2026-09-05T00:50:10.000Z",message:{role:"user",content:$b}}'
}
wk_reported() {  # <label> [subagent_type] [R1 status] -> repo; w-1 reported, on the panel, its row not landed
  local r p; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  p="$(wave_plan_at "$r" "epic-99-fixture/wave-41.plan.md" "writers=1 suites=2 worktrees=8 test_jobs=8 source=user" \
    "| R1 | 4 | build | ready row | implementor | — | 15m | REQ-x | r1.sh | ${3:-pending} |")"
  bind_marker "$r" "$p"
  echo "done" > "$r/w1-report.md"; backdate "$r/w1-report.md" 300
  add_row "$r" name=w-1 agent_id=aw1-41414141414141 deliverable="$r/w1-report.md" ${2:+subagent_type="$2"} \
    duration="4 hours" launched_at="$(iso_ago 600)" "$(said "$r" w-1)"
  printf '%s' "$r"
}
wk_orders() { cat "$1/.bionic/tmp/stop-orders-$SID.state" 2>/dev/null; }

wh_fill() {  # <label> -> a fixture run whose one ready row is owed
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"; wh_fast "$r"
  sp_plan_at_step "$r" 4 "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
    "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |" > /dev/null
  poke_bind "$r"; printf '%s' "$r"
}

section "§WAKE: a ready row with room, an agent that reported and an agent past its time are each owed, and an agent quiet past its cadence is not (AC-9.2, AC-19.1)"
RF="$(make_repo wp-fill)"; new_roster "$RF"; bound_ago "$RF"
WK_P="$(sp_plan_at_step "$RF" 4 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |")"
wp_pass "$RF"
WK_FILL="$WP_OUT"
expect_eq "W1 a ready row with room: the pass exits with the owed code" "$WP_OWED" "$WP_RC"
expect_contains "W1.a …its line names the row" "T3" "$WK_FILL"
expect_contains "W1.b …and the act, as an instruction" "dispatch" "$WK_FILL"
wp_pass "$RF"
expect_eq "W1.c the next pass over the same fill, its digest unchanged, owes it again" \
  "$WP_OWED" "$WP_RC"
expect_regex "W1.d …naming the row" '^FILL T3 ' "$WP_ACTS"
WK_G="$(plan_fixture_log "$WK_P")"; poke "$RF" tick
printf 'run/v1|ev=%s\n' 'returned|row=T7' 'published|row=T6|kind=queue' >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
wk_told() { wp_pass "$RF"; printf '%s\n' "$WP_KEYS" >> "$TMPROOT/wk.keys"; grep -cE "$1" <<< "$(sort -r <<< "$WP_KEYS"$'\n'"$WP_LIST" | paste -sd' ' -)"; }
wk_rk() { grep -E '^(RETURNED:T7|LANDED:T6|FILL:T3)' "$TMPROOT/wk.keys" | sort | uniq -c | awk '{ print $1, $2 }' | paste -sd' ' -; }
: > "$TMPROOT/wk.keys"
WK_T="$(wk_told 'RETURNED T7 .*LANDED T6')$(wk_told 'RETURNED T7 .*LANDED T6')"; poke "$RF" tick
WK_T="$WK_T|$(grep -c '^poker: \(RETURNED T7\|LANDED T6\)' <<< "$OUT")|$(wk_told RETURNED:T7)$(wk_told 'LANDED T6')"
PF_A="$(wk_rk)"
printf 'run/v1|ev=ready|row=T7\n' >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
expect_eq "W1.e a return is named by every pass until its row says ready; a landing until the orchestrator's tick tells it" \
  "11|2|10|0" "$WK_T|$(wk_told RETURNED:T7)"
WK_W="$TMPROOT/wk-tree"; git init -q "$WK_W"; wk_c() { git -C "$WK_W" commit -q --allow-empty -m x; }; wk_c
echo w > "$RF/p7"; add_row "$RF" name=w7 agent_id=aw7 status=intended row=T7 progress="$RF/p7" launched_at="$(iso_ago 1800)"
printf 'run/v1|ev=ready|row=T7|commit=%s|tree=%s\nrun/v1|ev=returned|row=T7|at=%s\n' "$(git -C "$WK_W" rev-parse HEAD)" "$WK_W" \
  "$(iso_ago 60)" >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"; touch "$RF/p7"; : > "$TMPROOT/wk.keys"; WK_T="$(wk_told RETURNED:T7)"; wk_c
PF_B="$(wk_rk | sed 's/^[0-9]* FILL:T3 //')"
expect_eq "W1.e2 …returned again: owed while its tree stands as queued, its writer still writing after; once the tree moved, not" \
  "10" "$WK_T$(wk_told RETURNED:T7)"
expect_regex "P-FACTS1 a return over four passes keeps one key, its fact a safe token; an act with no fact, the bare key; a landing, news, none" \
  '^4 FILL:T3 4 RETURNED:T7@[0-9]+-[0-9]+$' "$PF_A"
expect_regex "P-FACTS2 a second return of the same row has one key…" '^1 RETURNED:T7@[0-9]+-[0-9]+$' "$PF_B"
expect_true "P-FACTS2.a …not the first return's" test "${PF_B##* }" != "${PF_A##* }"
WK_BH="$(git -C "$WK_W" rev-parse HEAD)"
wp_break "$WK_P" T7 "$WK_BH"; : > "$TMPROOT/wk.keys"; WK_T="$(wk_told "BREAK:b.test.sh@${WK_BH:0:12}")"; poke "$RF" tick
expect_eq "W1.f a break the follower named is owed, keyed by its red version; the tick names its merge and the act" "1|1" \
  "$WK_T|$(grep -c "^poker: BREAK b.test.sh red since T7 ${WK_BH:0:12}: open a fix task for its change" <<< "$OUT")"
WK_H1="$(printf '1%.0s' $(seq 40))"; WK_H2="$(printf '2%.0s' $(seq 40))"; WK_M="$(printf '3%.0s' $(seq 40))"
printf 'run/v1|ev=%s\n' "follow|head=$WK_H1|result=red|log=-|red=x.test.sh,y.test.sh" "break|merge=$WK_H1|rows=T5|test=x.test.sh,y.test.sh|head=$WK_H1|log=-" \
  "follow|head=$WK_H2|result=red|log=-|red=y.test.sh,z.test.sh" "break|merge=$WK_M|rows=T6|test=y.test.sh|head=$WK_H2|log=-" \
  "break|merge=-|rows=-|test=z.test.sh|why=none|head=$WK_H2|log=-" >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
WK_K="$(wp_pass "$RF"; sed -n 's/^BREAK://p' <<< "$WP_KEYS")"
wk_bs() { sed 's/@.*//' <<< "$WK_K" | tr ',' '\n' | sort -u | grep -cx "$1"; }; wk_bf() { sed 's/.*@//' <<< "$WK_K" | sort -u | grep -cx "$1"; }
expect_eq "W1.g a break stops being owed once a later whole run is green in its file, though red in another" "0|1" \
  "$(wk_bs x.test.sh)|$(wk_bs z.test.sh)"
expect_eq "W1.h two whole runs red in one file owe one BREAK, the newer" "1|0|1" "$(wk_bs y.test.sh)|$(wk_bf "${WK_H1:0:12}")|$(wk_bf "${WK_H2:0:12}")"
expect_eq "W1.i a break at a head no later whole run covers stays owed, and so does one whose head no run names" "1|1|1" \
  "$(wk_bs z.test.sh)|$(wk_bs b.test.sh)|$(wk_bf "${WK_BH:0:12}")"
wk_us() { printf 'start-unchecked/v1|event=start|agent_id=a1|role=r\n' >> "$(roster_of "$RF")"; }
wk_panels() { local s; for s in fresh stale none; do plant_answer "$WP_TR" $s busy:running; wk_told NOTIFY:a1; done | tr -d '\n'; }
wk_us; WK_T="$(wk_panels)"; poke "$RF" tick; WK_T="$WK_T|$(wk_told NOTIFY:a1)"
printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SubagentStop","agent_id":"a1"}' "$SID" "$RF" | (cd "$RF" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop.sh") &>/dev/null
WK_T="$WK_T|$(wk_panels)"; wk_us; wp_pass "$RF"
(cd "$RF" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop-orders.sh" stopped a1) &>/dev/null
expect_eq "W1.f …an unchecked start until its stop is recorded, any panel; anew on restart, its act naming its end" \
  "111|1|000|2|0" "$WK_T|$(grep -o 'NOTIFY:a1\|stopped <its' <<< "$WP_OUT" | wc -l | tr -d ' ')|$(wk_told NOTIFY:a1)"; plant_answer "$WP_TR" fresh busy:running

# A writer's record is the first thing it writes, so the tick stands it down only once its row has landed; a read-only
# role has no landing and is stood down on its record.
plant_answer "$TMPROOT/wk.panel" fresh "w-1:idle"
{ head -1 "$TMPROOT/wk.panel"; wk_msg w-1; tail -n +2 "$TMPROOT/wk.panel"; } > "$WP_TR"
RS="$(wk_reported wp-reported)"
wp_pass "$RS"
expect_eq "W2-0 a writer whose record is on disk and whose row has not landed: no stand-down is on the list" \
  "" "$(grep STANDDOWN <<< "$WP_LIST")"
expect_absent "W2-0a …and no stop order is written for it" "|target=w-1" "$(wk_orders "$RS")"
bash -c '. "$1/roster.sh" && roster_mark_landed "$2" w-1 "$3" 2026-09-05T00:51:00Z' _ "$WP_LIB" "$(roster_of "$RS")" \
  "$(printf 'a%.0s' $(seq 1 40))"
wp_pass "$RS"
WK_SD="$WP_LIST"
expect_contains "W2 the same writer once its row has landed: the list names the agent" "STANDDOWN w-1" "$WK_SD"
expect_eq "W2.a …as news, beside the ready row it does not hold up" "$WP_OWED|FILL:R1" "$WP_RC|$WP_KEYS"
poke "$RS" tick; WK_SDT="$OUT"
expect_contains "W2.b …and the next tick names the act" "TaskStop" "$WK_SDT"
expect_contains "W2.c …and the stop order is written" "|target=w-1" "$(wk_orders "$RS")"
wp_pass "$RS"
expect_eq "W2.c2 …and the next pass, the order standing, names it again and writes no second" "$WK_SD|1" "$WP_LIST|$(wk_orders "$RS" | grep -c '|target=w-1$')"
RR="$(wk_reported wp-reported-ro bionic:researcher)"
wp_pass "$RR"
expect_contains "W2.d a read-only agent has no landing: its record on disk stands it down" "STANDDOWN w-1" "$WP_LIST"

RN="$(make_repo wp-cadence)"; new_roster "$RN"; bound_ago "$RN"
wave_plan_at "$RN" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |" > /dev/null
printf 'working\n' > "$RN/progress-w1.md"; backdate "$RN/progress-w1.md" 3000
wk_w1() { add_row "$RN" name=w1 agent_id=aquiet-one-bbbbbbbbbbbbbbbb deliverable="$RN/absent-w1.md" \
  duration="$1" launched_at="$(iso_ago 3600)" progress="$RN/progress-w1.md" cadence="5 minutes"; }
wk_w1 "4 hours"
plant_answer "$WP_TR" fresh "w1:running"
wp_pass "$RN"
expect_eq "W3 an agent in its turn quiet past its cadence, inside its time: the pass is quiet and says nothing" "$WP_QUIET|" "$WP_RC|$WP_OUT"
wk_w1 "1 minute"
wp_pass "$RN"
expect_eq "W3.a the same agent past its time: owed, naming it past its duration" "$WP_OWED|NOTIFY w1 - past its duration" \
  "$WP_RC|$(printf '%s' "$WP_OUT" | grep -o 'NOTIFY w1 - past its duration')"
wh_fast "$RN"; wh_start "$RN" Stop; wh_up "$RN" 1; wh_kill
expect_eq "W3.b …and its watcher, silent and up, puts it on the record" "NOTIFY:w1|up|" "$(wh_field "$RN" owed)|$WH_UP|$WH_OUT$WH_ERR"

RI="$(wp_quiet_world wp-interval)"
plant_answer "$WP_TR" fresh "busy:running"
poke "$RI" interval --watch
expect_eq "W4 no watch-interval configured: the watch interval is the default" "0|$WP_IV_DEF" "$RC|$OUT"
printf 'watch-interval: 20m\n' > "$RI/.bionic/config.yaml"
poke "$RI" interval --watch
expect_eq "W4.a twenty minutes is taken" "0|1200" "$RC|$OUT"
expect_eq "W4.a2 …printed as the one bare number the watch takes" "1" "$(wp_bare "$OUT")"
printf 'watch-interval: 21m\n' > "$RI/.bionic/config.yaml"
poke "$RI" interval --watch
expect_eq "W4.b twenty-one minutes is refused (exit 2)" "2" "$RC"
expect_eq "W4.c …and no period is printed for the watch to take: no line of it is a bare number" "0" "$(wp_bare "$OUT")"
expect_contains "W4.d …the refusal names the ceiling" "20m" "$OUT"
printf 'watch-interval: soon\n' > "$RI/.bionic/config.yaml"
poke "$RI" interval --watch
expect_eq "W4.e a malformed interval is refused (exit 2)" "2" "$RC"
poke "$RI" interval
expect_eq "W4.f the Patrol's own interval is untouched by the watch key" "0|1200" "$RC|$OUT"
rm -f "$RI/.bionic/config.yaml"
wp_pass "$RI"; wp_pass "$RI"
expect_eq "W5 precondition: the quiet world, settled, is quiet with no interval set" "$WP_QUIET|" "$WP_RC|$WP_OUT"
printf 'watch-interval: 30m\n' > "$RI/.bionic/config.yaml"
wp_pass "$RI"
WK_IV="$WP_OUT"
expect_eq "W5.a the same world with watch-interval: 30m owes its mending rather than taking it" "$WP_OWED" "$WP_RC"
expect_contains "W5.b …its act names the key" "watch-interval" "$WK_IV"
expect_contains "W5.c …and the ceiling to set it under" "20m" "$WK_IV"
# fails-when: the stuck run's QUIET only says its line and owes nothing, so the pass is quiet.
RSK="$(wp_stuck_world wp-stuck)"; WK_SH="$(git -C "$RSK" rev-parse HEAD)"
poke "$RSK" tick
expect_regex "W-STUCK0 precondition: the stuck world decides QUIET, no row open" '[|]decision=QUIET[|]total=0[|]open=0' \
  "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
wp_pass "$RSK"
expect_eq "W-STUCK the pass over a run nothing but the person can move owes an act" "$WP_OWED" "$WP_RC"
expect_regex "W-STUCK.a …it names the regression and the review left uncovered, and the act" \
  '^STUCK regression structure - only you can move it: run the regression' "$WP_ACTS"
expect_eq "W-STUCK.b …keyed on that list alone (the reviews read at the head are not in it), the head and the act" \
  "STUCK:regression,structure ${WK_SH:0:12}:run the regression (the whole run), dispatch the reviews (structure)" \
  "$(sed -n 's/^\(STUCK:[^@]*\)@.*/\1/p' <<< "$WP_KEYS") $(awk -F'\t' '$1 == "STUCK" { print $4 }' "$RSK/.bionic/tmp/watch-$SID.owed")"
wk_said() { poke "$RSK" tick; printf '%s\n' "$OUT" | /usr/bin/grep -o -e '^poker: ANSWERED' -e '^poker: unchanged' -e '^poker: STUCK at .*put its waiver' | sed 's/.* //' | tr '\n' ' '; }
poke "$RSK" tick; poke "$RSK" answer STUCK regression structure --why seen; wk_a="$(wk_said)"
sp_fact "$(ls "$RSK"/.bionic/docs/plans/*/*.plan.md)" "$(bash -c '. "$1/proof.sh" && proof_line review "$2" 2026-10-04T13:00:00Z record/wave-01-fixture/s2.md structure w-read fail whole' _ "$WP_LIB" "$WK_SH")"
expect_eq "W-STUCK.c under one head the answered act stays down, and the one it moves to is raised once" \
  "ANSWERED waiver unchanged " "$wk_a$(wk_said)$(wk_said)"

section "§ACTS: every kind is raised where its act is named, is an act or news, and is on the dispatch page; every act names a verb its reader can run (AC-16.1)"
# fails-when: a site raises a kind with an empty act (KA1), the acts owed leave one out or name news (P-KINDS1), the page
# lists a kind no site raises or leaves one out (P-KINDS3), or an act names a session-poker.sh or stop-orders.sh verb that
# is no verb (KA4). The sites are read from the two files that raise; one forwarding its caller's kind ("$1") is no site.
# A run that waits on its card or on a question is not stuck: tests/watch.test.sh §ONLY-PERSON OP0 to OP3 hold it.
acts_sites() {  # <file> -> `<kind> TAB <act>` per site that raises one, its words as written
  LC_ALL=C awk '
    function word(   c, w, q, d) {
      while (substr(L, P, 1) ~ /[ \t]/) P++
      w = ""; q = ""; d = 0
      while (P <= length(L)) {
        c = substr(L, P, 1)
        if (q == "\047") { if (c == "\047") q = ""; w = w c; P++; continue }
        if (c == "\\") { w = w substr(L, P, 2); P += 2; continue }
        if (c == "$" && substr(L, P + 1, 1) ~ /[({]/) { d++; w = w substr(L, P, 2); P += 2; continue }
        if (d > 0) { if (c ~ /[({]/) d++; else if (c ~ /[)}]/) d--; w = w c; P++; continue }
        if (q == "\"") { if (c == "\"") q = ""; w = w c; P++; continue }
        if (c == "\"" || c == "\047") { q = c; w = w c; P++; continue }
        if (c ~ /[ \t;|&]/) break
        w = w c; P++
      }
      return w
    }
    function bare(w) { if (w ~ /^".*"$/ || w ~ /^\047.*\047$/) w = substr(w, 2, length(w) - 2); return w }
    { if (sub(/\\$/, "")) { held = held $0; next } L = held $0; held = "" }
    L ~ /^[ \t]*#/ { next }
    { while ((i = match(L, /(tick_owe|watch_owe) /)) > 0) {
        f = substr(L, i, 8); P = i + 9; L0 = L
        if (f == "watch_ow") word()
        k = bare(word()); word(); a = bare(word())
        if (k !~ /^\$/) printf "%s\t%s\n", k, a
        L = substr(L0, P) } }' "$1"
}
ACTS_ALL="$(acts_sites "$BIONIC_HOOKS_DIR/poker/tick.sh"; acts_sites "$BIONIC_HOOKS_DIR/watch.sh")"
expect_true "KA0 precondition: the sites read, the stand-down's among them with its act" \
  test "$(printf '%s\n' "$ACTS_ALL" | /usr/bin/grep -cxF "STANDDOWN	met: TaskStop it, or answer it to keep it up")" -ge 1
AC_EMPTY="$(printf '%s\n' "$ACTS_ALL" | awk -F'\t' '$2 == "" { print $1 }' | sort -u | paste -sd' ' -)"
expect_eq "KA1 every site names a non-empty act" "" "$AC_EMPTY"
AC_KINDS="$(printf '%s\n' "$ACTS_ALL" | cut -f1 | /usr/bin/grep . | sort -u)"
expect_eq "P-KINDS0 precondition: the kinds read, the pass's own and the watcher's among them" "FAILED GATE MERGED" \
  "$(/usr/bin/grep -xE 'GATE|MERGED|FAILED' <<< "$AC_KINDS" | paste -sd' ' -)"
wk_acts() { bash -c '. "$1/patrol.sh" && shift && watch_owed_acts "$@"' _ "$WP_LIB" "$@" 2>/dev/null; }  # <list> [<news>]
wk_kind() { printf '%s\tsubj\tdo-%s\n' "$1" "$1" > "$TMPROOT/wk-kind.list"; wk_acts "$TMPROOT/wk-kind.list"; }  # <kind> -> its line, owed alone
WK_NEWS="$(wp_const WATCH_NEWS)"; WK_BAD=""
for wk in $AC_KINDS; do
  case " $WK_NEWS " in *" $wk "*) WK_L="" ;; *) WK_L="$wk:subj"$'\t'"$wk subj - do-$wk" ;; esac
  [ "$(wk_kind "$wk")" = "$WK_L" ] || WK_BAD="$WK_BAD $wk"
done
expect_eq "P-KINDS1 each kind owed alone is one line, its key and its act, and each news kind ($WK_NEWS) none" "" "$WK_BAD"
printf 'FILL\tT5 T5\tready\nFILL\tT5 T5\tready\nNOTIFY\tw\303\251\tquiet\nLANDED\tT2\tmark it\nGONE\tT4\tclose it\tf1\tdecide:D7\n' > "$TMPROOT/wk.acts"
expect_eq "P-KINDS1.a the same line twice is one, a key names a subject once, in ASCII, with its fact and what holds it" \
  "FILL:T5	FILL T5 T5 - ready|NOTIFY:w?	NOTIFY w? - quiet|decide:D7>GONE:T4@f1	GONE T4 - close it" "$(wk_acts "$TMPROOT/wk.acts" | paste -sd'|' -)"
expect_eq "P-KINDS1.b …and with no kind as news the landing is named too" "LANDED:T2	LANDED T2 - mark it" "$(wk_acts "$TMPROOT/wk.acts" "" | /usr/bin/grep LANDED)"
expect_eq "P-KINDS2 one site of the tick owes MERGED (a writer at work holds it: pr-route-3 MO-2)" "1" "$(printf '%s\n' "$ACTS_ALL" | /usr/bin/grep -c '^MERGED')"
WK_PAGE="$(grep -F 'The kinds, the person' "$BIONIC_SKILLS_DIR/canonical-sdlc/dispatch.md" | sed 's/^.*The kinds, the person/The kinds, the person/; s/\. .*$//')"
expect_regex "P-KINDS3.b precondition: the extractor finds the sentence" '^The kinds, the person.s first: GATE, ' "$WK_PAGE"
expect_eq "P-KINDS3 the dispatch page lists the kinds the sites raise, and no other" "$AC_KINDS" \
  "$(printf '%s\n' "${WK_PAGE#*first: }" | sed 's/, /\n/g' | tr -d ' ' | sort -u)"
AC_VERBS=" $(sed -n 's/.*session-poker\.sh \([a-z][a-z-]*\).*/\1/p' <(bash "$BIONIC_HOOKS_DIR/session-poker.sh" 2>&1) | sort -u | paste -sd' ' -) "
AC_OV=" $(sed -n 's/^ *\([a-z][a-z-]*\)) *$/\1/p; s/^ *\([a-z][a-z-]*\))[^;]*;;.*/\1/p' "$BIONIC_HOOKS_DIR/stop-orders.sh" | sort -u | paste -sd' ' -) "
expect_contains "KA4 precondition: the poker's verbs read from its usage, the answer among them" " answer " "$AC_VERBS"
AC_BAD=""
while IFS=$'\t' read -r k a; do
  for v in $(printf '%s\n' "$a" | /usr/bin/grep -oE '(session-poker|stop-orders)\.sh [a-z][a-z-]*' | tr ' ' ':'); do
    case "${v%%:*}:${v#*:}" in
      session-poker.sh:*) case "$AC_VERBS" in *" ${v#*:} "*) ;; *) AC_BAD="$AC_BAD $k:${v#*:}" ;; esac ;;
      stop-orders.sh:*) case "$AC_OV" in *" ${v#*:} "*) ;; *) AC_BAD="$AC_BAD $k:${v#*:}" ;; esac ;;
    esac
  done
done <<< "$ACTS_ALL"
expect_eq "KA4 every verb an act names is one its script takes" "" "$AC_BAD"

section "§ANSWERED: an alert answered with a reason stays down while its facts are the same: WIDTH through a landing, the room and the load, and up again when a row comes to wait or a wait moves; a stand-down answered keeps its agent up until it changes (AC-16.2)"
# fails-when: the answer is keyed on the count of landings, so another task's merge raises WIDTH again (AN3); it is
# keyed on nothing, so a new waiting row or a moved wait stays quiet (AN5, AN6); the verb keys it apart from the pass,
# whose live head moves a review row's wait (AN1.b); a stand-down answer orders a stop or holds through a change (AN8).
# A row the log holds active has, in life, an entry on the landing line holding it present (carrier `-`): the tick owes no GONE for it.
wd_carry() {  # <plan> <log> <row>... -> each row queued on the landing line, present
  local plan="$1" log="$2" r; shift 2
  for r in "$@"; do
    printf 'run/v1|ev=ready|row=%s|name=%s|commit=%s|branch=wt/01-%s|tree=/x/%s|suites=none|debt=-|carrier=-|at=2026-10-04T09:00:00Z\n' \
      "$r" "$r" "$(printf 'c%.0s' $(seq 40))" "$r" "$r" >> "$log"
  done
  seal_fixture "$plan" "$log"
}
# A `live:head` review's wait names the head only a pass holds; record-only builds leave it that wait.
RAN="$(make_repo an-width)"; new_roster "$RAN"; ( cd "$RAN" && git commit -q --allow-empty -m init && git branch -q wave/01-fixture )
AN_H="$(git -C "$RAN" rev-parse HEAD)"; AN_R=".bionic/docs/record/wave-01-fixture"
AN_P="$(s47_plan "$RAN" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | $AN_R/a.md | active | |" \
  "| T2 | 4 | build | b | implementor | T1 | 10 | REQ-x | $AN_R/b.md | pending | |" \
  "| T3 | 4 | build | a run | implementor | T1 | 5 | REQ-x | $AN_R/t.md | pending | |" \
  "| T4 | 4 | build | c | implementor | T3 | 5 | REQ-x | $AN_R/c.md | pending | |" \
  "| T5 | 4 | build | d | implementor | T2 | 5 | REQ-x | $AN_R/d.md | pending | |" \
  "| T6 | 4 | build | e | implementor | — | 5 | REQ-x | $AN_R/e.md | active | |" \
  "| T7 | 4 | review | the read | auditor | — | 5 | REQ-x | $AN_R/ev.md | pending | live:head |" \
  "| T8 | 4 | build | code | implementor | — | 5 | REQ-x | payload/z.sh | landed | |")"
sed -i.bak 's/^governing-skill: .*$/&\nworking-branch: wave\/01-fixture/' "$AN_P" && rm -f "$AN_P.bak"
AN_G="$(run_log "$AN_P")"
sp_fact "$AN_P" "proved: kind=review head=$AN_H at=2026-10-04T10:01:00Z evidence=record/wave-01-fixture/ev.md reader=w-aud result=pass scope=piece"
wd_carry "$AN_P" "$AN_G" T1 T6
printf 'state=resting\nwhy=gone\n' > "$(wh_rec "$RAN")"
# The advice is news, so it is read off the list the pass leaves.
an_list() { wk_acts "$1/.bionic/tmp/watch-$SID.owed" "" | /usr/bin/grep '^WIDTH:'; }
an() { BIONIC_PROBE_FREE_MB=${AN_MB:-8192} BIONIC_PROBE_LOAD_1M=${AN_LD:-1.0} wp_pass "$RAN"; an_list "$RAN"; }
an_ev() { /usr/bin/grep -c "^run/v1|ev=answer|kind=WIDTH|key=$1|why=$2|" "$AN_G"; }  # <key> <why> -> the answer events at it
an_land() { printf 'run/v1|ev=published|row=%s|at=%s\n' "$1" "$(date -u +%FT%TZ)" >> "$AN_G"; seal_fixture "$AN_P" "$AN_G"; }
AN_L="WIDTH T2 T3 T4 T5 - split, reorder or answer it: chain T1>T2>T5 (25 min); split: none"
AN_2="$(an)"
expect_eq "AN0 the first pass with room puts WIDTH and its act, the answer verb, on its list" "$AN_L" "$(cut -f2 <<< "$AN_2")"
AN_K="$(cut -f1 <<< "$AN_2")"
expect_regex "AN0.a …keyed on its rows and the facts of their waits, a cksum pair" '^WIDTH:T2,T3,T4,T5@[0-9]+-[0-9]+$' "$AN_K"
poke "$RAN" answer WIDTH T5 T4 T3 T2 --why 'T1 holds them'
expect_eq "AN1 answer, its subjects in any order, exits 0 and writes one answer event" "0|1" "$RC|$(an_ev "$AN_K" 'T1 holds them')"
expect_eq "AN1.b …at the key the pass gave it, though its own read of T7's wait differs: the pass's live head" "$AN_K" \
  "$(sed -n 's/^run\/v1|ev=answer|kind=WIDTH|key=\([^|]*\)|.*/\1/p' "$AN_G" | tail -1)"
expect_eq "AN2 the next pass over the same facts names no WIDTH" "" "$(an)"
poke "$RAN" tick
expect_contains "AN2.a …and the tick says it answered, with its reason, in place of the question" "poker: ANSWERED WIDTH T2 T3 T4 T5 — T1 holds them" "$OUT"
an_land T6
expect_eq "AN3 another task merges, the waiting rows and their waits unchanged: no WIDTH" "" "$(an)"
AN_MB=4096; expect_eq "AN4 the room alone moved: no WIDTH" "" "$(an)"; AN_LD=2.0
expect_eq "AN4.a the load alone moved: no WIDTH" "" "$(an)"; AN_MB=8192; AN_LD=1.0
awk '{ print } /^\| T5 \|/ { print "| T9 | 4 | build | f | implementor | T5 | 5 | REQ-x | '"$AN_R"'/f.md | pending | |" }' "$AN_P" > "$AN_P.tmp" && mv "$AN_P.tmp" "$AN_P"
seal_fixture "$AN_P" "$AN_G"
expect_regex "AN5 a row comes to wait: WIDTH is named again" 'WIDTH T2 T3 T4 T5 T9 ' "$(an)"
AN_K2="$(an | cut -f1)"; poke "$RAN" answer WIDTH T2 T3 T4 T5 T9 --why 'still T1'
expect_eq "AN5.a …answered at its new key, it is down again" "0|1|" "$RC|$(an_ev "$AN_K2" 'still T1')|$(an)"
sed -i.bak '/^| T5 /s/T2/T4/' "$AN_P" && rm "$AN_P.bak"; seal_fixture "$AN_P" "$AN_G"
expect_regex "AN6 a waiting row's wait moved, no row added or landed: WIDTH is named again" 'WIDTH T2 T3 T4 T5 T9 ' "$(an)"
poke "$RAN" answer WIDTH T2 T3 --why 'not these'
expect_eq "AN7 an answer naming subjects no alert of that kind carries is refused, and writes nothing" "1|0" \
  "$RC|$(/usr/bin/grep -c '|why=not these|' "$AN_G")"
expect_contains "AN7.a …naming the alerts of that kind there are" "T2 T3 T4 T5 T9" "$OUT"
poke "$RAN" answer WIDTH T2 T3 T4 T5 T9
expect_eq "AN7.b …and one with no reason is refused by its usage, writing nothing" "2|1|$(/usr/bin/grep -c '|ev=answer|' "$AN_G")" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "answer says why: --why '<reason>'")|$(/usr/bin/grep -c '|ev=answer|' "$AN_G")"

RW3="$(make_repo wp-width3)"; new_roster "$RW3"
wd3_plan() { s47_plan "$RW3" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | payload/a.sh | active | |" \
  "| T2 | 4 | build | b | implementor | approval:D3 | 10 | REQ-x | payload/b.sh | pending | |" \
  "| T3 | 4 | build | c | implementor | approval:D4 | 5 | REQ-x | payload/c.sh | pending | |" "$@"; }
wd3() { wp_pass "$RW3"; an_list "$RW3"; }
wd3_waits() { bash -c '. "$1/units.sh" && units_waiting "$2" 4' _ "$WP_LIB" "$WD3_P" | cut -f1,2 | tr '\t\n' ' |'; }
wd3_room() { sed -n 's/^run\/v1|ev=room|.*|waiting=\([0-9]*\)|.*/\1/p' "$WD3_G" | tail -1; }
WD3_P="$(wd3_plan)"; WD3_G="$(run_log "$WD3_P")"; wd_carry "$WD3_P" "$WD3_G" T1
printf 'state=resting\nwhy=gone\n' > "$(wh_rec "$RW3")"
expect_eq "WD-PERSON precondition: the rows wait on their approvals, and nothing else" "T2 approval:D3|T3 approval:D4|" "$(wd3_waits)"
expect_eq "WD-PERSON room, none ready, every waiting row on the person: no WIDTH" "" "$(wd3)"
expect_eq "WD-PERSON.a …and the room event keeps both waiting rows" "2" "$(wd3_room)"
printf '%s\n' "| T4 | 4 | build | d | implementor | T1 | 5 | REQ-x | payload/d.sh | pending | |" >> "$WD3_P"; seal_fixture "$WD3_P" "$WD3_G"
printf 'state=resting\nwhy=gone\n' > "$(wh_rec "$RW3")"
expect_regex "WD-MIXED one row waits on another row: WIDTH is asked and names it alone" 'WIDTH T4 - split, reorder' "$(wd3)"

# A stand-down is keyed on the agent's hold fingerprint: its launch, its deliverable and its messages.
plant_answer "$TMPROOT/wk.panel" fresh "w-1:idle"
{ head -1 "$TMPROOT/wk.panel"; wk_msg w-1; tail -n +2 "$TMPROOT/wk.panel"; } > "$WP_TR"
RAS="$(wk_reported an-standdown bionic:researcher)"; poke "$RAS" tick
expect_contains "AN8 precondition: a met read-only agent is stood down, its act naming the answer verb" \
  "answer STANDDOWN w-1 --why 'why it stays up'" "$OUT"
an_orders() { wk_orders "$RAS" | /usr/bin/grep -c '|target=w-1' || :; }; AN_O="$(an_orders)"
poke "$RAS" answer STANDDOWN w-1 --why 'kept up for a second pass'
expect_eq "AN8.a answer STANDDOWN exits 0 and copies the row held, its fingerprint the alert's fact" "0|1" \
  "$RC|$(/usr/bin/grep -cE '\|held=[0-9TZ:-]+ kept up for a second pass fp=[0-9TZ:-]+:[0-9]+:[0-9]+\|' "$(roster_of "$RAS")")"
poke "$RAS" tick; wp_pass "$RAS"
expect_eq "AN8.b …the next tick says it answered and orders no second stop, and the pass names no STANDDOWN" \
  "1|$AN_O|" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: ANSWERED STANDDOWN w-1 — kept up for a second pass')|$(an_orders)|$(printf '%s' "$WP_OUT" | /usr/bin/grep -o 'STANDDOWN w-1')"
echo "done, again" > "$RAS/w1-report.md"; touch -t 203001010000 "$RAS/w1-report.md"; poke "$RAS" tick
expect_contains "AN8.c its deliverable rewritten: the stand-down is owed again" "poker: STANDDOWN w-1 — contract MET" "$OUT"
# An answer is the orchestrator's: a dispatched agent that answers the alert it stands under is refused by the Bash wall.
an_wall() {  # <command> -> 1 when the wall refuses it as a dispatched agent's change of a contract (exit 2), else 0
  jq -n --arg s "$SID" --arg c "$RAS" --arg cmd "$1" '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c,
      permission_mode:"bypassPermissions", hook_event_name:"PreToolUse", tool_name:"Bash", tool_input:{command:$cmd},
      tool_use_id:"toolu_01anwall", agent_id:"anwriter-0123456789abcdef", agent_type:"bionic:senior-implementor"}' \
    | ( cd "$RAS" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$BIONIC_HOOKS_DIR/bash-walls.sh" ) >"$TMPROOT/an.wall" 2>&1
  local rc=$?; /usr/bin/grep -c 'a subagent may not change a contract' "$TMPROOT/an.wall" | tr -d ' ' | sed "s/^/$rc:/"
}
expect_eq "AN9 a dispatched agent's answer of the stand-down is refused (exit 2) as a change of the run's contract" "2:1" \
  "$(an_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh answer STANDDOWN w-1 --why 'kept'")"
expect_eq "AN9.a …while its read of its own rulings is not" "0:0" "$(an_wall "bash $BIONIC_HOOKS_DIR/session-poker.sh rulings anwriter")"

section "§NEWS: news is owed by no pass and is told at the next tick; an agent the session stopped is never reported stopped without its work"
# fails-when: an UNMET turn end is owed though the session's own TaskStop of that agent stands after its start (N1.a);
# a stop of an earlier start silences a later one (N1.b).
RU="$(make_repo wn-unmet)"; new_roster "$RU"; bound_ago "$RU"
add_row "$RU" name=w-u agent_id=aw-u deliverable="$RU/absent.md" duration="4 hours" launched_at="$(iso_ago 900)"
turn_end_write "$(roster_of "$RU")" "$(iso_ago 300)" "$SID" w-u aw-u UNMET
plant_answer "$WP_TR" fresh "w-u:idle"
wp_pass "$RU"
expect_regex "N1 an agent whose turn ended without its deliverable is owed" '^UNMET w-u - ' "$WP_ACTS"
n_stop() {  # <target> <seconds ago> -> the session's TaskStop of it, admitted
  jq -nc --arg t "$(iso_ago "$2" | sed 's/Z$/.244Z/')" --arg a "$1" \
    '{type:"assistant",timestamp:$t,message:{role:"assistant",content:[{type:"tool_use",id:"n-stop",name:"TaskStop",input:{task_id:$a}}]}}' >> "$WP_TR"
  jq -nc --arg t "$(iso_ago "$2" | sed 's/Z$/.692Z/')" \
    '{type:"user",timestamp:$t,message:{role:"user",content:[{type:"tool_result",tool_use_id:"n-stop",content:"stopped"}]}}' >> "$WP_TR"
}
n_stop w-u 120; wp_pass "$RU"
expect_eq "N1.a the session stops it with TaskStop after its turn ended: the pass names no UNMET" "" \
  "$(printf '%s' "$WP_OUT" | grep -o 'UNMET w-u')"
plant_answer "$WP_TR" fresh "w-u:idle"; n_stop w-u 400; wp_pass "$RU"
expect_eq "N1.b …stopped as its turn ended, the stop's own end judged unmet: no UNMET either" "" \
  "$(printf '%s' "$WP_OUT" | grep -o 'UNMET w-u')"
add_row "$RU" name=w-u agent_id=aw-u2 deliverable="$RU/absent.md" duration="4 hours" launched_at="$(iso_ago 60)"
turn_end_write "$(roster_of "$RU")" "$(iso_ago 10)" "$SID" w-u aw-u2 UNMET
wp_pass "$RU"
expect_regex "N1.c …started again and ended unmet, the earlier stop does not cover it: it is owed" '^UNMET w-u - ' "$WP_ACTS"
# fails-when: a turn end older than a message the session sent the agent (N1.d), or than a live run of its own (N1.e),
# is owed UNMET; or a turn end with neither is not (N1.e's first pass).
jq -nc --arg t "$(iso_ago 5 | sed 's/Z$/.100Z/')" '{type:"assistant",timestamp:$t,message:{role:"assistant",content:[{type:"tool_use",id:"n-msg",name:"SendMessage",input:{to:"w-u",message:"go on"}}]}}' >> "$WP_TR"
jq -nc --arg t "$(iso_ago 5 | sed 's/Z$/.300Z/')" '{type:"user",timestamp:$t,message:{role:"user",content:[{type:"tool_result",tool_use_id:"n-msg",content:"sent"}]}}' >> "$WP_TR"
wp_pass "$RU"
expect_eq "N1.d …a message the session sent it after that turn end: it is at work again, and the pass names no UNMET" "" \
  "$(printf '%s' "$WP_OUT" | grep -o 'UNMET w-u')"
add_row "$RU" name=w-r agent_id=aw-r deliverable="$RU/absent.md" duration="4 hours" launched_at="$(iso_ago 900)"
turn_end_write "$(roster_of "$RU")" "$(iso_ago 30)" "$SID" w-r aw-r UNMET
n_owed() { poke "$RU" tick; printf '%s\n' "$OUT" | /usr/bin/grep -c "UNMET $1 — its turn ended" || :; }
expect_eq "N1.e another ended unmet with no run and no message since: the tick owes it UNMET" "1" "$(n_owed w-r)"
mkdir -p "$RU/.bionic/tmp/runs"; N_LOG="$RU/.bionic/tmp/runs/w-r-a.test.sh.log"; : > "$N_LOG"; wp_run_shim
bash "$TMPROOT/shim/booked.sh" --run-log "$N_LOG" >/dev/null 2>&1 & N_PID=$!
roster_row_fixture session="$SID" name=w-r agent_id=aw-r launched_at="$(iso_ago 900)" subagent_type=implementor \
  run_log="$N_LOG" run_pid="$N_PID" run_started_at="$(iso_ago 20)" >> "$(roster_of "$RU")"
expect_eq "N1.e2 …once a run of its own is live, its older turn end owes no UNMET" "0" "$(n_owed w-r)"
kill "$N_PID" 2>/dev/null; wait "$N_PID" 2>/dev/null
# fails-when: a finished writer with no row waiting for its place is owed by the pass (N2); the next tick does not tell it (N2.a).
plant_answer "$TMPROOT/wk.panel" fresh "w-1:idle"
{ head -1 "$TMPROOT/wk.panel"; wk_msg w-1; tail -n +2 "$TMPROOT/wk.panel"; } > "$WP_TR"
RNS="$(wk_reported wn-news "" landed)"
bash -c '. "$1/roster.sh" && roster_mark_landed "$2" w-1 "$3" 2026-09-05T00:51:00Z' _ "$WP_LIB" "$(roster_of "$RNS")" \
  "$(printf 'b%.0s' $(seq 1 40))"
wp_pass "$RNS"
expect_eq "N2 a writer landed and met, no row waiting for its place: the pass is quiet" "$WP_QUIET|" "$WP_RC|$WP_OUT"
poke "$RNS" tick
expect_contains "N2.a …and the next tick tells it" "STANDDOWN w-1" "$OUT"

section "§HANG: an agent that hangs, listed on the panel, is owed once past its time, and an idle session is asked for a turn within 42 minutes of its last sign of work (AC-37.4)"
# fails-when: its silence past its time goes quiet with the kind of one at work (HG2); its rest is taken for a stop, so its
# silence is never owed (HG4); a late agent is counted as news, so no turn is asked for (HG5); the turn is asked for a pass
# late, not once the join is over (HG5); one is asked for twice, or while a turn is under way (HG6, HG7).
RHG="$(make_repo wp-hang)"; new_roster "$RHG"; bound_ago "$RHG"
wave_plan_at "$RHG" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |" > /dev/null
printf 'working\n' > "$RHG/progress-h1.md"; backdate "$RHG/progress-h1.md" 9000
add_row "$RHG" name=h1 agent_id=ah1 deliverable="$RHG/absent-h1.md" duration="1 hour" \
  launched_at="$(iso_ago 10800)" progress="$RHG/progress-h1.md" cadence="5 minutes"
plant_answer "$WP_TR" fresh "h1:running"; wp_pass "$RHG"
expect_regex "HG2 silent past its time, it is owed" "^$WP_OWED[|]NOTIFY h1 - past its duration" "$WP_RC|$WP_ACTS"
HG_R="$RHG/.bionic/tmp/roster-$SID.state"; cp "$HG_R" "$TMPROOT/hg.roster"
hg_end() { printf 'turn-end/v1|at=%s|session=%s|name=h1|agent_id=ah1|state=%s\n' "$(iso_ago "$2")" "$SID" "$1" >> "$HG_R"; wp_pass "$RHG"; HG_E="$HG_E$(printf '%s\n' "$WP_ACTS" | cut -d' ' -f1-4 | tr '\n' ',')|"; }
HG_E=""; hg_end UNJUDGED 9000; hg_end UNMET 8000; cp "$TMPROOT/hg.roster" "$HG_R"
expect_eq "HG4 an agent at rest, its end judged by none, is owed as past its time once silent; judged unmet, it stopped" \
  "NOTIFY h1 - past,|UNMET h1 - stopped,|" "$HG_E"
touch "$RHG/progress-h1.md"; wh_fast "$RHG"; wh_start "$RHG" Stop; wh_up "$RHG" 1; HG_O="$(wh_field "$RHG" owed)|$WH_UP"
hg_owed() { [ "$(wh_field "$RHG" owed)" = NOTIFY:h1 ]; }
backdate "$RHG/progress-h1.md" 9000; wait_for "$WH_BOUND" hg_owed; wh_up "$RHG" 1; wh_kill; rm -f "$RHG/.bionic/config.yaml"
expect_eq "HG3 a hung agent ends no turn, so the watcher that saw it at work is the one that sees it hang: up, silent, the act on its record" \
  "|up NOTIFY:h1|up|" "$HG_O $(wh_field "$RHG" owed)|$WH_UP|$WH_OUT$WH_ERR"

HG_T="$RHG/.bionic/tmp/watch-$SID.turn"; HG_A="${WP_TR%.jsonl}/subagents/agent-ah1.jsonl"; mkdir -p "${HG_A%/*}"; rm -f "$RHG/.bionic/tmp/watch-$SID".*
hg_moved() { printf '{}\n' > "$HG_A"; backdate "$HG_A" $(( $1 * 60 )); }  # <minutes since the agent's last sign of work>
hg_sleeps() { HG_S="$(pgrep -P "$WH_PID" -f "^sleep $1\$")"; }
hg_past() { wait_for "$WH_BOUND" hg_sleeps "$1"; kill "$HG_S" 2>/dev/null; }  # <s> -> that sleep of the watcher's is over
hg_state() { printf '%s passes, %s|' "$(wp_ran "$TMPROOT/wh.count")" "$([ -e "$HG_T" ] && sed 1d "$HG_T" || echo no turn)"; }
hg_older() { perl -pi -e "s/^(owed_at=)(\\d+)/\$1.(\$2-$1)/e" "$(wh_rec "$RHG")"; }  # <s>
: > "$TMPROOT/wh.count"; hg_moved 30; wh_start "$RHG" Stop BASH_MAX_TIMEOUT_MS=1800000
wait_for "$WH_BOUND" hg_sleeps 300; HG_1="$(hg_state)"; hg_moved 36; hg_past 300; wait_for "$WH_BOUND" hg_sleeps 60; HG_1="$HG_1$(hg_state)"
hg_older 60; hg_past 60; wait_for "$WH_BOUND" hg_sleeps 240
expect_eq "HG5 no turn is asked for at minute 30; past 35 the next pass owes it, and a minute on, no pass between, the turn is asked for in words the person can read; the watcher is up, silent" \
  "1 passes, no turn|2 passes, no turn|2 passes, h1 is past its time and shows no work. Checking on it.|up|" "$HG_1$(hg_state)$(kill -0 "$WH_PID" 2>/dev/null && echo up)|$(cat "$TMPROOT/wh.out" "$TMPROOT/wh.err")"
HG_I="$(head -1 "$HG_T")"; hg_past 240; hg_past 60; wait_for "$WH_BOUND" hg_sleeps 240
HG_J="$(head -1 "$HG_T")"; wp_hand "$RHG" >/dev/null
expect_eq "HG6 one request stands until a turn starts: the next pass leaves it, the turn's prompt takes it" "$HG_I|3 passes, no turn|" "$HG_J|$(hg_state)"; wh_kill
# hg_ask [<s>] -> what stands once a new watcher has asked; with <s>, once it has asked again, its acts <s> younger
hg_ask() {
  bash -c 'for l in root alive time patrol; do . "$0/$l.sh"; done; watch_claim "$1" "$2" $$ >/dev/null; [ ! -e "${3%.state}.turn" ] || echo left; watch_ask "$1" "$2" $$
    [ -z "$4" ] || { [ -e "${3%.state}.turn" ] && printf "asked, "; perl -pi -e "s/^(owed_at=)(\\d+)/\$1.(\$2+$4)/e" "$3"; watch_ask "$1" "$2" $$; }' "$WP_LIB" "$RHG" "$SID" "$(wh_rec "$RHG")" "${1:-}"; hg_state
}
hg_world() {  # <list> -> it, owed two minutes and handed to no turn, the last turn ended an hour ago
  cp "$TMPROOT/hg.tr" "$WP_TR"; echo old > "$HG_T"; rm -f "${HG_T%turn}handed"; printf "$1\n" > "${HG_T%turn}owed"; date -v-1H +%s > "${HG_T%turn}ended"
  { printf 'state=resting\n'; bash -c '. "$0/patrol.sh"; watch_owed_acts "$1"' "$WP_LIB" "${HG_T%turn}owed" | cut -f1 | while read -r k; do printf 'owed=%s\nowed_at=%s\n' "$k" $(( $(date +%s) - 120 )); done; } > "$(wh_rec "$RHG")"
}
: > "$TMPROOT/wh.count"; HG_L='FILL\tT3 T7\tstart it\nBREAK\tb.test.sh\tfix it\te1'
cp "$WP_TR" "$TMPROOT/hg.tr"; hg_turn() { jq -nc --arg t "$(iso_ago "$1")" '{type:"assistant",timestamp:$t,message:{}}' >> "$WP_TR"; }
hg_world "$HG_L"; hg_turn 60; HG_1="$(hg_ask)"; date +%s > "${HG_T%turn}ended"
expect_eq "HG7 two acts due: none is asked for while a turn is under way; once it has ended, one turn for both" \
  "0 passes, no turn|0 passes, Ready to start: T3 T7. Starting now. 1 more due.|" "$HG_1$(hg_ask)"
hg_world 'STUCK\tT9\tmove it'; HG_1="$(hg_ask)"; HG_2="$(hg_ask 90)"
expect_eq "HG8 an act of any other kind is named by its subject; one owed under a minute is not asked for yet, and the request standing goes, as a dead watcher's does" \
  "0 passes, The run needs its next act: T9. Taking it up.|asked, 0 passes, no turn|" "$HG_1$HG_2"
hg_world 'GONE\tT4\tclose its row\t\tdecide:D7\nLANDED\tT1\tmark it'
expect_eq "HG9 an act a question to the person holds, and news, start no turn" "0 passes, no turn|" "$(hg_ask)"
cp "$TMPROOT/hg.tr" "$WP_TR"; rm -f "$HG_A"

section "§NO-ACT: a kind that needs no act is owed by no pass, and the next tick prints it (AC-19.1, AC-19.2)"
# fails-when: a quiet kind leaves WATCH_NEWS (NA0 to NA3); the pass writes the session's marks (NA1.a, NA2.a); a silent
# agent reads working (NA1.b); an ended one that holds the due run goes quiet (NA4).
na() { wp_pass "$1"; printf '%s|%s|%s' "$WP_RC" "$WP_OUT" "$(awk -F'\t' -v k="$2" '$1 == k { print $1, $2 }' "$1/.bionic/tmp/watch-$SID.owed")"; }
na_tick() { poke "$1" tick; printf '%s\n' "$OUT" | /usr/bin/grep -c "^poker: $2 "; }
NA_K=""; for wk in WIDTH BUSY restart OVERDUE; do NA_K="$NA_K$(wk_kind "$wk")"; done
expect_eq "NA0 none of the four kinds is an act owed" "|NOTIFY:subj" "$NA_K|$(wk_kind NOTIFY | cut -f1)"
touch "$RHG/progress-h1.md"
expect_eq "NA1 past its time and writing its notes: quiet, on the list" "$WP_QUIET||OVERDUE h1" "$(na "$RHG" OVERDUE)"
poke "$RHG" tick
expect_regex "NA1.a …the next tick prints it" 'poker: OVERDUE — at work past declared duration: h1: progress artifact ' "$OUT"
add_row "$RHG" name=h2 agent_id=ah2 deliverable="$RHG/absent-h2.md" duration="1 hour" launched_at="$(iso_ago 10800)"
plant_answer "$WP_TR" fresh "h1:running" "h2:running"; wp_pass "$RHG"
expect_regex "NA1.b one that declared no notes and no process is owed, the other still news" \
  "^$WP_OWED[|]NOTIFY h2 - past its duration.*[|].*OVERDUE h1" "$WP_RC|$WP_ACTS|$(paste -sd' ' - <<< "$WP_LIST")"
expect_eq "NA2 the advice on width: silent, on the list" "$WP_REST||WIDTH T4" "$(na "$RW3" WIDTH)"
expect_eq "NA2.a …the next tick prints it" "1" "$(na_tick "$RW3" WIDTH)"
NB_BOUND="$POKE_BOUND"; POKE_BOUND=180
RNB="$(make_repo wp-busy)"; mkdir -p "$RNB/tests"; printf '#!/bin/bash\nprintf "Gating: 1 passed, 0 failed\\n"\n' > "$RNB/tests/run.sh"
( cd "$RNB" && git add tests/run.sh && git commit -qm runner ) >/dev/null 2>&1; NB_B="$(git -C "$RNB" rev-parse HEAD)"
NB_P="$(s42_plan "$RNB" 4 "  base-sha: ${NB_B:0:8}
  branch: wave/01-fixture")"; git -C "$RNB" checkout -q -b wave/01-fixture; new_roster "$RNB"; bound_ago "$RNB"
awk 'NR == 2 { print "regression: 2" } { print }' "$NB_P" > "$NB_P.t" && mv "$NB_P.t" "$NB_P"
NB_H="$(s57_commit "$RNB" lib/a.sh H0)"; mkdir -p "$RNB/.bionic/docs/record/wave-01-fixture"
printf 'Gating: 1 passed, 0 failed\n' | regression_fixture "$NB_P" "$RNB/.bionic/docs/record/wave-01-fixture/whole-h0.log" "$NB_H" 0 0
poke "$RNB" proof-add regression record/wave-01-fixture/whole-h0.log
s57_commit "$RNB" lib/a.sh N1 >/dev/null; NB_H="$(s57_commit "$RNB" lib/a.sh N2)"
s42_builds_landed "$NB_P"; printf 'run/v1|ev=published|row=T5|at=2026-10-04T00:31:00Z\n' >> "$(plan_fixture_log "$NB_P")"; seal_fixture "$NB_P" "$(plan_fixture_log "$NB_P")"
export BIONIC_PROBE_BUSY_CORES=5.0; wp_pass "$RNB"
expect_eq "NA3 a due whole run, the machine busy: quiet, on the list" "$WP_QUIET||BUSY ${NB_H:0:8}" "$(na "$RNB" BUSY)"
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=rev-b agent_id=arev-b teammate_id=t subagent_type=bionic:critic \
  deliverable=.bionic/docs/record/q.md launched_at="$(iso_ago 60)" duration="4 hours")" >> "$(roster_of "$RNB")"
plant_answer "$WP_TR" fresh "rev-b:running"
expect_eq "NA3.b an agent at work holds the run: quiet, on the list" "$WP_QUIET||BUSY rev-b" "$(na "$RNB" BUSY)"
echo q > "$RNB/.bionic/docs/record/q.md"; turn_end_write "$(roster_of "$RNB")" "$(iso_ago 5)" "$SID" rev-b arev-b MET
wp_pass "$RNB"
expect_regex "NA4 that agent ended, its reading unregistered: it is owed" "^$WP_OWED[|]BUSY rev-b - ended, holds the due whole run" "$WP_RC|$WP_ACTS"
export BIONIC_PROBE_BUSY_CORES=1.0; POKE_BOUND="$NB_BOUND"
# fails-when: a late agent whose transcript moved inside the limit is owed, with no task row or its transcript under an
# earlier session (NA5), or is not printed (NA5.a); a fresh file in its tree, or another agent's transcript, keeps quiet
# one whose own is older, the ceiling unset (NA5.b); a ceiling that is no number ends the pass (NA5.c); an act handed over
# is named again beside a new one (NA6); a row whose plan change is asked is owed (NA7), or is not printed as waiting (NA7.a); an offer
# the start would refuse by the pass's end is owed (NA8).
NL_H="$SP_TASKS_HEADER"; SP_TASKS_HEADER="$(printf '%s' "$NL_H" | sed '1s/$/ worktree |/; 2s/$/---|/')"$'\n'
RNL="$(make_repo na-late)"; new_roster "$RNL"; bound_ago "$RNL"
wave_plan_at "$RNL" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | w | implementor | — | 60 | REQ-x | a.sh | active | T1 |" > /dev/null; SP_TASKS_HEADER="$NL_H"
nl_row() { add_row "$RNL" name="l$1" agent_id="al$1" deliverable="$RNL/absent.md" duration="1 hour" launched_at="$(iso_ago 10800)" "${@:2}"; }
nl_row 1 row=T1; nl_row 2; plant_answer "$WP_TR" fresh "l1:running" "l2:running"
NL_1="${WP_TR%.jsonl}/subagents/agent-al1.jsonl"; NL_2="${WP_TR%/*}/earlier/subagents/agent-al2.jsonl"
mkdir -p "${NL_1%/*}" "${NL_2%/*}" "$RNL/.worktrees/T1"; touch "$NL_1" "$NL_2"; backdate "$NL_1" 1900
NL_C="${BASH_MAX_TIMEOUT_MS:-}"; export BASH_MAX_TIMEOUT_MS=1800000
expect_eq "NA5 past their time, one long in a command, one with no task row: quiet, on the list" "$WP_QUIET||OVERDUE l1 OVERDUE l2" \
  "$(na "$RNL" OVERDUE | paste -sd' ' -)"
poke "$RNL" tick
expect_regex "NA5.a …the next tick prints each as at work" 'OVERDUE [^:]*: l1: its transcript moved 3[1-4]m .*OVERDUE [^:]*: l2: its transcript moved ' "$(tr '\n' ' ' <<< "$OUT")"
unset BASH_MAX_TIMEOUT_MS; backdate "$NL_1" 1000; backdate "$NL_2" 1000
echo x > "$RNL/.worktrees/T1/leftover"; touch "${NL_1%.jsonl}1.jsonl"; wp_pass "$RNL"
expect_regex "NA5.b …both transcripts older than the stock ceiling and an interval, a tree freshly written: owed" \
  "^$WP_OWED[|]NOTIFY l1 - past its duration.*NOTIFY l2 - past its duration" "$WP_RC|$(tr '\n' ' ' <<< "$WP_ACTS")"
BASH_MAX_TIMEOUT_MS=30m wp_pass "$RNL"
expect_regex "NA5.c …a ceiling that is no number reads as the stock one" "^$WP_OWED[|]NOTIFY l1 - .*NOTIFY l2 - " "$WP_RC|$(tr '\n' ' ' <<< "$WP_ACTS")"
[ -z "$NL_C" ] || export BASH_MAX_TIMEOUT_MS="$NL_C"
RNT="$(make_repo na-told)"; new_roster "$RNT"; bound_ago "$RNT"; wh_fast "$RNT"
nt_plan() { sp_plan_at_step "$RNT" 4 "| T1 | 4 | build | w | implementor | — | 15m | REQ-x | a.sh | active |" "$@" > /dev/null; poke_bind "$RNT"; }
nt_late() { add_row "$RNT" name="$1" agent_id="a$1" deliverable="$RNT/absent.md" duration="1 hour" launched_at="$(iso_ago 10800)"; }
nt_hand() { wp_pass "$RNT"; wp_hand "$RNT"; }  # -> a pass's list, then what the next turn is handed
nt_plan; nt_late n1; plant_answer "$WP_TR" fresh "n1:running"
expect_regex "NA6 precondition: a silent agent is handed over" '^0[|]NOTIFY n1 - ' "$(nt_hand)"
nt_plan "| T3 | 4 | build | ready | implementor | — | 15m | REQ-x | c.sh | pending |"
expect_eq "NA6 a new act beside one handed and unchanged: the new one alone" "0|FILL T3 - ready with room: dispatch each row now|" "$(nt_hand)"
nt_late n2; plant_answer "$WP_TR" fresh "n1:running" "n2:running"
expect_regex "NA6.a …a second silent agent is new, and is named without the first" '^0[|]NOTIFY n2 - [^|]*[|]$' "$(nt_hand)"
expect_eq "NA6.b …each act stands on the list for the next tick" "FILL T3 NOTIFY n1 NOTIFY n2" \
  "$(awk -F'\t' '$1 ~ /NOTIFY|FILL/ { print $1, $2 }' "$RNT/.bionic/tmp/watch-$SID.owed" | sort | paste -sd' ' -)"
RNU="$(make_repo na-unborn)"; new_roster "$RNU"; bound_ago "$RNU"; NU_1="| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |"
nu_plan() { sp_plan_at_step "$RNU" 4 "$NU_1" "| T5 | 4 | build | after it | implementor | $1 | 15m | REQ-x | d.sh | pending |" "${@:2}"; }
NU_P="$(nu_plan T1)"; wp_ask "$RNU" "$NU_P" owed_approved_keep "$NU_P"
nu_plan T6 "| T6 | 4 | build | a fix | implementor | — | 15m | REQ-x | c.sh | pending |" > /dev/null
wp_pass "$RNU"
expect_regex "NA7 precondition: a row in no approved text, holding another, is owed" "^$WP_OWED[|]UNBORN T6" "$WP_RC|$WP_ACTS"
wp_ask "$RNU" "$NU_P" owed_open approve:amend "approval: an amendment of the plan" "Do you approve this change to the plan?"; forget_digest "$RNU"; wp_pass "$RNU"
expect_absent "NA7 …its plan change asked of the person: no pass owes it" "UNBORN" "$WP_RC|$WP_OUT"
forget_digest "$RNU"; poke "$RNU" tick
expect_regex "NA7.a …and the tick shows it waiting on that question" "UNBORN T6 — .*; it waits on the person's answer to approve:amend" "$OUT"
# Another writer starts while the tick reads: its row lands on the roster at the first awk after the offer is owed.
NF_D="$TMPROOT/nf"; mkdir -p "$NF_D"
printf '#!/bin/bash\n[ -z "${NF_TO:-}" ] || [ -e "%s.in" ] || ! grep -qs ^FILL "${BIONIC_WATCH_OWED:-}" || { : > "%s.in"; cat "%s" >> "$NF_TO"; }\nexec %s "$@"\n' \
  "$NF_D/row" "$NF_D/row" "$NF_D/row" "$(type -P awk)" > "$NF_D/awk"; chmod +x "$NF_D/awk"
RNF="$(wh_fill na-fill)"; roster_row_fixture session="$SID" name=T1-r2 row=T1 agent_id=anf subagent_type=bionic:implementor \
  launched_at="$(iso_ago 5)" plan="$RNF/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" > "$NF_D/row"
export BIONIC_PROBE_BUSY_CORES=6.9 BIONIC_PROBE_BUSY_CORES_5M=6.9
wp_pass "$RNF"
expect_regex "NA8 precondition: no agent at work, the offer the start admits is owed" "^$WP_OWED[|]FILL T3 - " "$WP_RC|$WP_ACTS"
NF_TO="$(roster_of "$RNF")" PATH="$NF_D:$PATH" wp_pass "$RNF"
expect_eq "NA8 …a writer started while the pass read, the machine full: the start would refuse, and the pass offers nothing" "in|$WP_QUIET|" "$([ -e "$NF_D/row.in" ] && echo in)|$WP_RC|$WP_OUT"
export BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0

section "§UNMET-ROLE: an unmet end of a role that cannot write is owed by no pass and is printed at the tick; a writer's is owed (AC-19.3)"
# fails-when: the test of the role is dropped (UR1, UR3).
RUR="$(make_repo wn-role)"; new_roster "$RUR"; bound_ago "$RUR"
ur_row() {  # <name> <subagent_type> -> an open row whose turn ended unmet
  add_row "$RUR" name="$1" agent_id="a-$1" subagent_type="$2" deliverable="$RUR/absent.md" duration="4 hours" launched_at="$(iso_ago 900)"
  turn_end_write "$(roster_of "$RUR")" "$(iso_ago 300)" "$SID" "$1" "a-$1" UNMET
}
UR_SET="$(bash -c '. "$1/roster.sh" && printf %s "$ROLE_READONLY_SET"' _ "$WP_LIB")"
UR_N=0; UR_P=(); for wk in $UR_SET; do UR_N=$((UR_N + 1)); ur_row "ro-$UR_N" "$wk"; UR_P+=("ro-$UR_N:idle"); done
plant_answer "$WP_TR" fresh "${UR_P[@]}"
expect_eq "UR1 a test-runner's, and each other such role's ($UR_N): quiet, off the list" \
  "yes|$WP_QUIET||" "$([ "$UR_N" -ge 6 ] && [[ " $UR_SET " == *" bionic:test-runner "* ]] && echo yes)|$(na "$RUR" UNMET)"
expect_eq "UR2 …the next tick prints each" "$UR_N" "$(na_tick "$RUR" 'UNMET ro-[0-9]*')"
ur_row wr-1 bionic:implementor; plant_answer "$WP_TR" fresh "${UR_P[@]}" "wr-1:idle"; wp_pass "$RUR"
expect_regex "UR3 a writer's beside them is owed" "^$WP_OWED[|]UNMET wr-1 - " "$WP_RC|$WP_ACTS"

section "§OWED: what is remembered of an act: when it was first owed, on the watcher's record, and when it was handed over; one settled and owed anew is new"
# fails-when: an act's first naming is lost or moved by a later pass (OW1, OW2); a stale watcher writes the record (OW8); a
# settled act keeps its mark, so its return is silent (OW11, OW12, OW15); an act the session's own tick listed first is
# handed twice (OW16). A row's gaps are tests/watch-hook.test.sh §HAND's.
RWD="$(wh_fill ow-fill)"; OW_E="$(date +%s)"; wh_start "$RWD" Stop; wh_up "$RWD" 1; OW_A="$(wh_field "$RWD" owed_at)"
expect_regex "OW1 the first pass puts the act on the record, with the epoch it was first owed" '^FILL:T3[|][0-9]{10}$' "$(wh_field "$RWD" owed)|$OW_A"
wh_up "$RWD" 2; wh_kill
expect_eq "OW2 …which two more passes over it do not move" "FILL:T3|$OW_A" "$(wh_field "$RWD" owed)|$(wh_field "$RWD" owed_at)"
expect_true "OW14.b a Stop's watcher stamps the turn's end" test "$(cat "$RWD/.bionic/tmp/watch-$SID.ended" 2>/dev/null)" -ge "$OW_E"
# ow_seq <step>... -> what each hand-over gives, `;` after each, ten seconds between steps: a list, passed over by the watcher
# and handed; `TICK <list>`, listed by the session's own tick, no pass; `PASS <list>`, passed over and not handed;
# `AGE <s>`, that much older; `END`, a turn's end; `SEEN`, a turn's own entry in the transcript, where one more message is
# queued at every step, as builders' are while a session takes no turn. OW_CALL is the longest a call may run, in ms
ow_seq() {
  rm -rf "$TMPROOT/owl"; mkdir -p "$TMPROOT/owl/.bionic/tmp" "$TMPROOT/owl/projects/p"; : > "$TMPROOT/owl/phoned"
  CLAUDE_CONFIG_DIR="$TMPROOT/owl" BASH_MAX_TIMEOUT_MS="${OW_CALL:-1800000}" bash -c 'for l in root alive time patrol; do . "$0/$l.sh"; done; R="$1"; f="$R/.bionic/tmp/watch-o"; shift
    watch_phone() { printf "%s\n" "$4" >> "$R/phoned"; }
    age() { perl -pi -e "s/^(owed_at=|pass_at=|)(\\d{10})\$/\$1.(\$2-$1)/e; s/ (\\d{10}) / q( ).(\$1-$1).q( )/e" "$f.state" "$f.handed" "$f.ended" "$R/seen" 2>/dev/null; }
    watch_claim "$R" o $$ >/dev/null
    for x; do age 10; [ "$x" != SEEN ] || date +%s > "$R/seen"
      { [ ! -s "$R/seen" ] || printf "{\"type\":\"assistant\",\"timestamp\":\"%s\",\"message\":{}}\n" "$(epoch_iso "$(cat "$R/seen")")"
        printf "{\"type\":\"queue-operation\",\"operation\":\"enqueue\",\"timestamp\":\"%s\"}\n" "$(iso_now)"; } > "$R/projects/p/o.jsonl"
      case "$x" in
        SEEN) continue ;; END) watch_turn_end "$R" o "$(date +%s)"; continue ;; AGE\ *) age "${x#* }"; continue ;;
        TICK\ *) printf "%b\n" "${x#* }" > "$f.owed" ;;
        *) printf "%b\n" "${x#PASS }" > "$f.owed"; watch_owed "$R" o $$ "$(watch_owed_acts "$f.owed")"; watch_pass "$R" o $$ "$(date +%s)" 0 600 ;;
      esac
      case "$x" in PASS\ *) ;; *) printf "%s;" "$(watch_hand "$R" o | sed "s/^- //; s/ - .*//" | paste -sd, -)" ;; esac
    done' "$WP_LIB" "$TMPROOT/owl" "$@"
}
OW_A='RETURNED\tT12345\tsend its writer the RETURNED line; it fixes and says ready again'; OW_B="$OW_A\nFILL\tT7"
expect_eq "OW9 an act is handed, then not again in its gap; a new act beside it is, alone; so is a row more in it" \
  "RETURNED T12345;;FILL T7;FILL T7 T8;" "$(ow_seq "$OW_A" "$OW_A" "$OW_B" "$OW_B T8")"
expect_eq "OW11 an act no longer named is settled: owed again, it is handed at once, the other still in its gap" \
  "RETURNED T12345,FILL T7;;FILL T7;" "$(ow_seq "$OW_B" "$OW_A" "$OW_B")"
expect_eq "OW12 a pass naming nothing settles every act, handed over or not in between" "RETURNED T12345;;RETURNED T12345;RETURNED T12345;" \
  "$(ow_seq "$OW_A" "" "$OW_A" "PASS " "$OW_A")"
OW_C='RETURNED\tT8\tsend its writer the line\tc8'
expect_eq "OW15 of two returns one is settled: the other, unchanged, is not handed again; the row's next return is" \
  "RETURNED T12345,RETURNED T8;;RETURNED T12345;" "$(ow_seq "$OW_A\tc1\n$OW_C" "$OW_C" "$OW_A\tc2\n$OW_C")"
expect_eq "OW16 an act the session's own tick lists, handed before any pass names it, is not new to the next pass" \
  "FILL T7;;FILL T7;" "$(ow_seq "PASS $OW_C" 'TICK FILL\tT7' 'FILL\tT7' 'AGE 600' 'FILL\tT7')"
RFL="$(make_repo wh-floor)"; WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop OW_REC="$(wh_rec "$RFL")"; wh_wait
expect_eq "OW8 a watcher whose record names another: exit 0, silent, the record left as it is" "0||" "$WH_RC|$WH_OUT$WH_ERR|$(wh_field "$RFL" owed)"
printf 'state=resting\nowed=FILL:T3\nowed_at=%s\n' "$(date +%s)" > "$(wh_rec "$RFL")"; OW_O="$(wh_field "$RFL" owed)"
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop OW_Q=1; wh_up "$RFL" 1
expect_eq "OW13 the watcher's quiet pass settles the record's act" "FILL:T3|1|up|" "$OW_O|$WH_SEEN|$WH_UP|$(wh_field "$RFL" owed)"; wh_kill

section "§WITNESS: a killed watcher is sent to the phone once; so is an act no turn has started for in ten minutes, and one a turn was handed and left owed an hour"
wp_ntfy_stub
# fails-when: a watcher killed unsaid not read (WN3); an act sent at every pass (W-ONCE, NT1, NT6); the ten minutes counted
# from the watcher's start or end (NT6); a turn in a long call taken for none, or a queued message for a turn's own sign
# (NT3); a turn with no end trusted for good (NT7); a turn that was handed nothing taken for one that took the act (NT8).
wn_ended() { ! pgrep -f "watch-witness.sh .* $SID $1" >/dev/null; }  # <watcher pid>
wn_n() { wait_for "$WH_BOUND" wn_ended "$2"; grep -c "$1" "$TMPROOT/nr.calls"; }  # <pattern> <watcher pid> -> its sends
RWN="$(wh_fill wn-alone)"; : > "$TMPROOT/nr.calls"
wn_go() { wh_start "$RWN" Stop PATH="$TMPROOT/nr-bin:$PATH" BIONIC_WATCH_WITNESS_POLL=1; }
wn_go; wh_up "$RWN" 1; kill -9 "$WH_PID"; wait "$WH_PID" 2>/dev/null
expect_eq "WN3 a watcher killed unsaid: one send, naming the run: the loop is gone" "1" "$(wn_n 'wave-01-fixture.*loop is gone' "$WH_PID")"
wn_go; wh_up "$RWN" 1; WN_O="$(grep -c 'still owed' "$TMPROOT/nr.calls")"; wp_hand "$RWN" >/dev/null; wh_kill
for wk in state handed; do
  perl -pi -e 's/^(owed_at=)(\d+)/$1.($2-7200)/e; s/ (\d{10}) /q( ).($1-7200).q( )/e' "$RWN/.bionic/tmp/watch-$SID.$wk"
done
wn_go; wh_up "$RWN" 3
expect_eq "W-ONCE an act handed to a turn that ended, owed two hours: three passes, the watcher up and silent, one send" \
  "0|3|up||1" "$WN_O|$WH_SEEN|$WH_UP|$WH_OUT$WH_ERR|$(grep -c 'FILL T3.*still owed' "$TMPROOT/nr.calls")"
expect_eq "W-ONCE.a …the record marks it phoned" "FILL:T3|1" "$(wh_field "$RWN" owed)|$(wh_field "$RWN" owed_phoned)"
wh_kill
nt_n() { ow_seq "$@" >/dev/null; grep -c 'no turn has taken it' "$TMPROOT/owl/phoned"; }  # <step>... -> the messages of ow_seq's steps
NT_A='BREAK\tb.test.sh\tstart its fix\te1\nFILL\tT3\tstart it'
expect_eq "NT1 two acts due and no turn: nothing at minute 9, one message at minute 11 for both, none at the next passes; a fact moved is sent anew, alone" \
  "0 1 1 2|BREAK b.test.sh - start its fix; FILL T3 - start it|BREAK b.test.sh - start its fix" "$(nt_n "PASS $NT_A" "AGE 520" "PASS $NT_A") $(nt_n "PASS $NT_A" "AGE 640" "PASS $NT_A") $(nt_n "PASS $NT_A" "AGE 640" "PASS $NT_A" "AGE 640" "PASS $NT_A"
    ) $(nt_n "PASS $NT_A" "AGE 640" "PASS $NT_A" "PASS ${NT_A/e1/e2}" "AGE 640" "PASS ${NT_A/e1/e2}")|$(sed 's/; due .*//' "$TMPROOT/owl/phoned" | paste -sd'|' -)"
expect_eq "NT2 a turn that was handed them at minute 5 and has not ended: nothing at minute 11, nor at minute 50, past any call's length" "0" \
  "$(nt_n "PASS $NT_A" "AGE 280" SEEN "TICK $NT_A" "AGE 340" "PASS $NT_A" "AGE 2340" "PASS $NT_A")"
expect_eq "NT3 acts due while a turn that was handed nothing is in one call: nothing while the call can run, by the setting, then one message; the turn ended first: one at minute 11" "0 1 0 1" \
  "$(nt_n SEEN "AGE 900" "PASS $NT_A" "AGE 640" "PASS $NT_A") $(nt_n SEEN "AGE 900" "PASS $NT_A" "AGE 1300" "PASS $NT_A"
    ) $(OW_CALL=3600000 nt_n SEEN "AGE 900" "PASS $NT_A" "AGE 1300" "PASS $NT_A") $(nt_n SEEN END "AGE 900" "PASS $NT_A" "AGE 640" "PASS $NT_A")"
expect_eq "NT7 an act handed to a turn that was then interrupted, and so has no end: one message past the hour" "1" \
  "$(nt_n SEEN "TICK $NT_A" "PASS $NT_A" "AGE 3700" "PASS $NT_A" "PASS $NT_A" >/dev/null; grep -c 'still owed' "$TMPROOT/owl/phoned")"
expect_eq "NT8 an act that came due as a turn wrote its last words, handed to nobody: one at minute 11" "1" "$(nt_n "PASS $NT_A" SEEN END "AGE 620" "PASS $NT_A")"
NT_H="$NT_A\t\tdecide:D7"; expect_eq "NT4 of two acts, the one a question to the person holds is left to that question's own repeat" "BREAK b.test.sh - start its fix" \
  "$(nt_n "PASS $NT_H" "AGE 640" "PASS $NT_H" >/dev/null; sed 's/; due .*//' "$TMPROOT/owl/phoned")"
NT_E="$RWN/.bionic/tmp/watch-$SID.ended"; rm -f "$NT_E"; WH_HOOK="$OW_H/watch.sh" wh_start "$RWN" StopFailure OW_Q=1; wh_up "$RWN" 1; wh_kill
expect_regex "NT5 a turn that died of an error has ended" '^[0-9]{10}$' "$(cat "$NT_E" 2>/dev/null)"
RNT="$(wh_fill wn-no-turn)"; RWN="$RNT"; : > "$TMPROOT/nr.calls"
nt_go() { wn_go; wh_up "$RNT" 2; NT_O="$NT_O$WH_UP$WH_OUT$WH_ERR $(grep -c . "$TMPROOT/nr.calls") "; wh_kill; perl -pi -e "s/^(owed_at=)(\\d+)/\$1.(\$2-$1)/e" "$(wh_rec "$RNT")"; }  # <s> -> two passes, then its act <s> older
NT_O=""; nt_go 540; wait_for "$WH_BOUND" wn_ended "$WH_PID"; : > "$TMPROOT/nr.calls"; nt_go 120; wait_for "$WH_BOUND" wn_ended "$WH_PID"; : > "$TMPROOT/nr.calls"; nt_go 0
expect_eq "NT6 the watcher replaced at minute 9 and minute 11 of the act: the third watcher sends once, silent in the chat" "up 0 up 0 up 1 " "$NT_O"
expect_regex "NT6.a …naming the run and the act" 'bionic watch: wave-01-fixture: FILL T3 .*no turn has taken it' "$(cat "$TMPROOT/nr.calls")"
rm -f "$WP_CFG/bionic/notify" "$WP_CFG/cron.env"

section "§WAKE-COUNT: each hand-over of an act, and each turn asked for, is one line of the run's log, with its kinds, and the session's next tick says there which of its acts were still owed (AC-17.4)"
# fails-when: the hand-over, or the watcher's ask, returns before it writes (WC1, WC6); news alone counted a turn (WC4); the watcher's pass answers (WC2);
# an act answered by another's fact, or one the tick cannot see taken for settled (WC3, WC5).
RWC="$(wh_fill wake-count)"; WC_P="$(ls "$RWC"/.bionic/docs/plans/*/*.plan.md)"; WC_F="$RWC/.bionic/tmp/watch-$SID"; : > "$TMPROOT/wc.old"
wc_log() { bash -c '. "$1/reader.sh"; reader_lines "$(reader_log "$2")"' _ "$WP_LIB" "$WC_P" | sed -n "s/^run\/v1|ev=\(w[ao]ke.*\)|at=.*/\1/p" ; }
wc_new() { wc_log > "$TMPROOT/wc.now"; tail -n +$(( $(wc -l < "$TMPROOT/wc.old") + 1 )) "$TMPROOT/wc.now" | paste -sd' ' -; mv "$TMPROOT/wc.now" "$TMPROOT/wc.old"; }  # -> the lines since the last ask
poke "$RWC" tick; expect_contains "WC0 precondition: the tick's list owes the ready row" "FILL"$'\t'"T3" "$(cat "$WC_F.owed")"
WC_0="$(wc_new)"; wp_hand "$RWC" >/dev/null; wp_hand "$RWC" >/dev/null
expect_eq "WC1 before a hand-over no line; the act handed is one line, and a second prompt inside its gap is none" "|wake|how=handed|kind=FILL|keys=FILL:T3" "$WC_0|$(wc_new)"
wp_pass "$RWC"; WC_0="$(wc_new)"; poke "$RWC" tick; WC_1="$(wc_new)"; poke "$RWC" tick
expect_eq "WC2 the watcher's pass answers nothing; the session's next tick says it is still owed, once" "|woke|keys=FILL:T3|owed=yes|" "$WC_0|$WC_1|$(wc_new)"
printf 'GONE\tT4\tclose its row\nLANDED\tT1\tmark it\nBREAK\tb.test.sh\tfix it\te1\n' >> "$WC_F.owed"; rm -f "$WC_F.handed"; wp_hand "$RWC" >/dev/null; WC_1="$(wc_new)"; poke "$RWC" tick
expect_eq "WC3 three acts and a piece of news handed at once: one line, the news left out; the tick finds one act owed and two gone" \
  "wake|how=handed|kind=FILL,GONE,BREAK|keys=FILL:T3 GONE:T4 BREAK:b.test.sh@e1 / woke|keys=FILL:T3|owed=yes woke|keys=GONE:T4 BREAK:b.test.sh@e1|owed=no" "$WC_1 / $(wc_new)"
printf 'LANDED\tT1\tmark it\n' > "$WC_F.owed"; rm -f "$WC_F.handed"; WC_O="$(wp_hand "$RWC")"
expect_eq "WC4 news handed alone is no turn an act asked for" "0|LANDED T1 - mark it||" "$WC_O|$(wc_new)"
printf 'MERGED\t\tclose the run\n' > "$WC_F.owed"; printf 'state=resting\nowed=MERGED:\nowed_at=%s\n' "$(date +%s)" > "$WC_F.state"; wp_hand "$RWC" >/dev/null; WC_1="$(wc_new)"; poke "$RWC" tick
expect_eq "WC5 an act that only the watcher's pass can see is answered by the pass's record" "wake|how=handed|kind=MERGED|keys=MERGED: woke|keys=MERGED:|owed=yes" "$WC_1 $(wc_new)"

wc_ask() {  # <list> -> its acts, owed two minutes and handed to no turn, asked for by the watcher's own call
  rm -f "$WC_F.handed" "$WC_F.turn"; printf "$1\n" > "$WC_F.owed"; printf 'state=resting\nowed=%s\nowed_at=%s\n' "$2" $(( $(date +%s) - 120 )) > "$WC_F.state"
  ( cd "$RWC" && CLAUDE_CODE_SESSION_ID="$SID" bash -c 'for l in root alive time run patrol; do . "$0/$l.sh"; done; watch_claim "$1" "$2" $$ >/dev/null; watch_ask "$1" "$2" $$; watch_ask "$1" "$2" $$' "$WP_LIB" "$RWC" "$SID" )
}
wc_ask 'FILL\tT3\tstart it' FILL:T3; WC_1="$(wc_new)"; poke "$RWC" tick; WC_1="$WC_1 / $(wc_new)"
wc_ask 'GONE\tT4\tclose its row' GONE:T4; WC_1="$WC_1 / $(wc_new)"; poke "$RWC" tick
expect_eq "WC6 two asked turns are two lines, each with its kind, one a request however often it is looked at; the tick after each says one act still owed, one not" \
  "wake|how=asked|kind=FILL|keys=FILL:T3 / woke|keys=FILL:T3|owed=yes / wake|how=asked|kind=GONE|keys=GONE:T4 / woke|keys=GONE:T4|owed=no" "$WC_1 / $(wc_new)"

section "§OWN-IDLE: an idle agent this session started before the run was bound raises no DUPLICATE-SESSION; a running one on no roster still does (AC-2.4)"
ROI="$(wp_quiet_world wp-own-idle)"
plant_answer "$WP_TR" fresh "busy:running" "own-idle:idle" "own-run:running"
poke "$ROI" tick; OI_OUT="$OUT"
expect_contains "OI1 a running agent on no roster of the project is named a duplicate session" "DUPLICATE-SESSION own-run" "$OI_OUT"
expect_absent "OI1.a …an idle agent on no roster, which holds no slot, is not" "DUPLICATE-SESSION own-idle" "$OI_OUT"
expect_absent "OI1.b …and an agent a roster row names is not" "DUPLICATE-SESSION busy" "$OI_OUT"
plant_answer "$WP_TR" fresh busy:running

section "§HELD: a task whose only act is a question put to the person is handed over once, then not again until the question is ruled or its facts change; the run rests on the person (AC-1.2)"
# fails-when: the held mark dropped from the list of owed acts, so the act past its gap is handed again (HD2, HD3); a
# held act never handed (HD1); a task waiting on the question, its record written, owed unheld (HD0.a); a changed fact or a ruling read as the old key (HD3, HD4, HD5); a held act phoned past the
# cap (HD6); a held gone task kept from the rest (HD7).
RHD="$(make_repo held)"; new_roster "$RHD"; HD_OLD="5f5f5f5f-0000-4000-8000-000000000077"
HD_P="$(wave_plan_at "$RHD" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T4 | 4 | build | w | — | approval:D7 | 60 | REQ-x | a.sh | pending |" \
  "| T5 | 4 | build | v | — | approval:D7 | 60 | REQ-x | b.sh | pending |" \
  "| T6 | 4 | doc | n | — | approval:D7 | 60 | REQ-x | .bionic/docs/record/wave-01-fixture/T6.md | pending |")"
mkdir -p "$RHD/.bionic/docs/record/wave-01-fixture"; echo noted > "$RHD/.bionic/docs/record/wave-01-fixture/T6.md"
HD_LOG="$(plan_fixture_log "$HD_P")"
hd_gone() { printf 'run/v1|ev=dispatch|row=%s|session=%s|name=old-%s|at=2026-10-04T02:10:00Z\n' "$1" "$HD_OLD" "$1" >> "$HD_LOG"; seal_fixture "$HD_P" "$HD_LOG"; }
hd_keys() { forget_digest "$RHD"; wp_pass "$RHD"; HD_K="$(paste -sd' ' - <<< "$WP_KEYS")"; cp "$RHD/.bionic/tmp/watch-$SID.owed" "$TMPROOT/hd.$1"; }  # <name its list is kept under>
hd_owes() { awk -F'\t' '$1 == "GONE" || $1 == "NOT-LANDED" { print $1, $2, $5 }' "$RHD/.bionic/tmp/watch-$SID.owed" | paste -sd'|' -; }
hd_gone T4; hd_gone T6; wp_ask "$RHD" "$HD_P" owed_open decide:D7 "D7 · land it" "D7: reply 1 or 2"
hd_keys 1; HD_K1="$HD_K"
expect_regex "HD0 precondition: the pass over a gone task that waits on the open D7 owes it" "^GONE T4 - " "$WP_ACTS"
expect_eq "HD0.a …and its owed act carries the question that holds it, as does the late wait of a task whose record is written" \
  "GONE T4 decide:D7|NOT-LANDED T6 decide:D7" "$(hd_owes)"
hd_gone T5; hd_keys 2; HD_K2="$HD_K"
wp_ask "$RHD" "$HD_P" owed_close decide:D7 ruled; hd_keys 0; HD_K0="$HD_K"
expect_eq "HD0.b …the question ruled, the acts carry none" "GONE T4 |GONE T5 |NOT-LANDED T6 " "$(hd_owes)"
expect_regex "HD0.c …the keys read: held by D7, then a second task held, then ruled" \
  "^decide:D7>GONE:T4 decide:D7>NOT-LANDED:T6@[0-9-]+[|]decide:D7>GONE:T4 decide:D7>GONE:T5 [^|]*[|]GONE:T4 GONE:T5 NOT-LANDED:T6@[0-9-]+\$" "$HD_K1|$HD_K2|$HD_K0"
HD_1="$(cat "$TMPROOT/hd.1")"; HD_2="$(cat "$TMPROOT/hd.2")"; HD_0="$(cat "$TMPROOT/hd.0")"
expect_eq "HD1 the held acts are handed once; HD2 two hours on, nothing; HD3 a second task the question holds is new, and is handed alone, once" \
  "GONE T4,NOT-LANDED T6;;GONE T5;;" "$(ow_seq "$HD_1" "AGE 7200" "$HD_1" "$HD_2" "AGE 7200" "$HD_2")"
expect_eq "HD4 the question ruled: the acts are handed, and again past their gap, as any act" \
  "GONE T4,GONE T5,NOT-LANDED T6;GONE T4,GONE T5,NOT-LANDED T6;GONE T4,GONE T5,NOT-LANDED T6;" "$(ow_seq "$HD_2" "$HD_0" "AGE 7200" "$HD_0")"
HD_F='NOT-LANDED\tT4\tact\tc1\tdecide:D7'
expect_eq "HD5 a held act whose own fact moved is a new one: handed once more, then nothing past its gap" "NOT-LANDED T4;;NOT-LANDED T4;;" \
  "$(ow_seq "$HD_F" "AGE 7200" "$HD_F" "${HD_F/c1/c2}" "AGE 7200" "${HD_F/c1/c2}")"
hd_ph() { ow_seq "$1" "AGE 7200" END "PASS $1" >/dev/null; grep -c 'still owed' "$TMPROOT/owl/phoned"; }  # <list> -> its messages, a turn handed it two hours ago
expect_eq "HD6 a held act a turn was handed, owed past the hour, is not phoned; the same act unheld is, once" "0|1" "$(hd_ph "$HD_1")|$(hd_ph "$HD_0")"
wp_ask "$RHD" "$HD_P" owed_open decide:D7 "D7 · land it" "D7: reply 1 or 2"; forget_digest "$RHD"; poke "$RHD" tick
expect_contains "HD7 a gone task D7 holds is the person's: the tick rests on them" "poker: ON-YOU — the run waits only on you: decide:D7" "$OUT"

finish
