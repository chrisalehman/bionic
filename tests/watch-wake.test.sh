#!/bin/bash
# Tests for the wake cases: the pass that wakes (§WAKE), the watcher hook that ends on a wake (§HOOK-WAKE), the same owed
# key waking again at a gap (§OWED), a wake no watcher claims (§WITNESS) and the wake text's one line (§PROMPT).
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

wh_fill() {  # <label> -> a fixture run whose one ready row wakes the watcher
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"; wh_fast "$r"
  sp_plan_at_step "$r" 4 "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
    "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |" > /dev/null
  poke_bind "$r"; printf '%s' "$r"
}

section "§WAKE: a ready row with room, an agent that reported and an agent past its time each wake, and an agent quiet past its cadence does not (AC-9.2, AC-19.1)"
RF="$(make_repo wp-fill)"; new_roster "$RF"; bound_ago "$RF"
WK_P="$(sp_plan_at_step "$RF" 4 \
  "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |")"
wp_pass "$RF"
WK_FILL="$WP_OUT"
expect_eq "W1 a ready row with room: the pass exits with the wake code" "$WP_WAKE" "$WP_RC"
expect_contains "W1.a …its line names the row" "T3" "$WK_FILL"
expect_contains "W1.b …and the act, as an instruction" "dispatch" "$WK_FILL"
wp_pass "$RF"
expect_eq "W1.c the next pass over the same fill, its digest unchanged, wakes again: the row is still owed" \
  "$WP_WAKE" "$WP_RC"
expect_regex "W1.d …naming the row" '^bionic watch: FILL T3 ' "$WP_OUT"
WK_G="$(plan_fixture_log "$WK_P")"; poke "$RF" tick
printf 'run/v1|ev=%s\n' 'returned|row=T7' 'published|row=T6|kind=queue' >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
wk_told() { BIONIC_WATCH_KEYS=1 wp_pass "$RF"; sed -n 2p <<< "$WP_OUT" >> "$TMPROOT/wk.keys"; grep -cE "$1" <<< "$WP_OUT"; }
wk_rk() { tr ' ' '\n' < "$TMPROOT/wk.keys" | grep -E '^(RETURNED:T7|LANDED:T6|FILL:T3)' | sort | uniq -c | awk '{ print $1, $2 }' | paste -sd' ' -; }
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
expect_regex "P-FACTS1 a return over four passes composes one key, its fact a safe token; an act with no fact, the bare key; a landing, news, none" \
  '^4 FILL:T3 4 RETURNED:T7@[0-9]+-[0-9]+$' "$PF_A"
expect_regex "P-FACTS2 a second return of the same row composes one key…" '^1 RETURNED:T7@[0-9]+-[0-9]+$' "$PF_B"
expect_true "P-FACTS2.a …not the first return's" test "${PF_B##* }" != "${PF_A##* }"
WK_BH="$(git -C "$WK_W" rev-parse HEAD)"
printf 'run/v1|ev=break|merge=%s|rows=T7|test=b.test.sh|head=%s|log=-\n' "$WK_BH" "$WK_BH" >> "$WK_G"
seal_fixture "$WK_P" "$WK_G"; : > "$TMPROOT/wk.keys"; WK_T="$(wk_told "BREAK:b.test.sh@${WK_BH:0:12}")"; poke "$RF" tick
expect_eq "W1.f a break the follower named wakes, keyed by its red version; the tick names its merge and the act" "1|1" \
  "$WK_T|$(grep -c "^poker: BREAK b.test.sh red since T7 ${WK_BH:0:12}: open a fix task for its change" <<< "$OUT")"
WK_H1="$(printf '1%.0s' $(seq 40))"; WK_H2="$(printf '2%.0s' $(seq 40))"; WK_M="$(printf '3%.0s' $(seq 40))"
printf 'run/v1|ev=%s\n' "follow|head=$WK_H1|result=red|log=-|red=x.test.sh,y.test.sh" "break|merge=$WK_H1|rows=T5|test=x.test.sh,y.test.sh|head=$WK_H1|log=-" \
  "follow|head=$WK_H2|result=red|log=-|red=y.test.sh,z.test.sh" "break|merge=$WK_M|rows=T6|test=y.test.sh|head=$WK_H2|log=-" \
  "break|merge=-|rows=-|test=z.test.sh|why=none|head=$WK_H2|log=-" >> "$WK_G"; seal_fixture "$WK_P" "$WK_G"
WK_K="$(BIONIC_WATCH_KEYS=1 wp_pass "$RF"; sed -n 2p <<< "$WP_OUT" | tr ' ' '\n' | sed -n 's/^BREAK://p')"
wk_bs() { tr ',' '\n' <<< "${WK_K%%@*}" | grep -cx "$1"; }; wk_bf() { tr ',' '\n' <<< "${WK_K#*@}" | grep -cx "$1"; }
expect_eq "W1.g a break stops being owed once a later whole run is green in its file, though red in another" "0|1" \
  "$(wk_bs x.test.sh)|$(wk_bs z.test.sh)"
expect_eq "W1.h two whole runs red in one file owe one BREAK, the newer" "1|0|1" "$(wk_bs y.test.sh)|$(wk_bf "${WK_H1:0:12}")|$(wk_bf "${WK_H2:0:12}")"
expect_eq "W1.i a break at a head no later whole run covers stays owed, and so does one whose head no run names" "1|1|1" \
  "$(wk_bs z.test.sh)|$(wk_bs b.test.sh)|$(wk_bf "${WK_BH:0:12}")"
wk_us() { printf 'start-unchecked/v1|event=start|agent_id=a1|role=r\n' >> "$(roster_of "$RF")"; }
wk_panels() { local s; for s in fresh stale none; do plant_answer "$WP_TR" $s busy:running; wk_told NOTIFY:a1; done | tr -d '\n'; }
wk_us; WK_T="$(wk_panels)"; poke "$RF" tick; WK_T="$WK_T|$(wk_told NOTIFY:a1)"
printf '{"session_id":"%s","cwd":"%s","hook_event_name":"SubagentStop","agent_id":"a1"}' "$SID" "$RF" | (cd "$RF" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop.sh") &>/dev/null
WK_T="$WK_T|$(wk_panels)"; wk_us; BIONIC_WATCH_KEYS=1 wp_pass "$RF"
(cd "$RF" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/stop-orders.sh" stopped a1) &>/dev/null
expect_eq "W1.f …an unchecked start until its stop is recorded, any panel; anew on restart, its wake naming its end" \
  "111|1|000|2|0" "$WK_T|$(grep -c 'NOTIFY:a1\|stopped <its' <<< "$WP_OUT")|$(wk_told NOTIFY:a1)"; plant_answer "$WP_TR" fresh busy:running

# A writer's record is the first thing it writes, so the tick stands it down only once its row has landed; a read-only
# role has no landing and is stood down on its record.
plant_answer "$TMPROOT/wk.panel" fresh "w-1:idle"
{ head -1 "$TMPROOT/wk.panel"; wk_msg w-1; tail -n +2 "$TMPROOT/wk.panel"; } > "$WP_TR"
RS="$(wk_reported wp-reported)"
wp_pass "$RS"
expect_eq "W2-0 a writer whose record is on disk and whose row has not landed: no stand-down wakes the pass" \
  "" "$(printf '%s' "$WP_OUT" | grep -E 'STANDDOWN|met:')"
expect_absent "W2-0a …and no stop order is written for it" "|target=w-1" "$(wk_orders "$RS")"
bash -c '. "$1/roster.sh" && roster_mark_landed "$2" w-1 "$3" 2026-09-05T00:51:00Z' _ "$WP_LIB" "$(roster_of "$RS")" \
  "$(printf 'a%.0s' $(seq 1 40))"
wp_pass "$RS"
WK_SD="$WP_OUT"
expect_eq "W2 the same writer once its row has landed: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_contains "W2.a …its line names the agent, riding on the ready row it does not hold up" "also STANDDOWN w-1" "$WK_SD"
poke "$RS" tick; WK_SDT="$OUT"
expect_contains "W2.b …and the next tick names the act" "TaskStop" "$WK_SDT"
expect_contains "W2.c …and the stop order is written" "|target=w-1" "$(wk_orders "$RS")"
wp_pass "$RS"
expect_eq "W2.c2 …and the next pass, the order standing, names it again and writes no second" "$WK_SD|1" "$WP_OUT|$(wk_orders "$RS" | grep -c '|target=w-1$')"
RR="$(wk_reported wp-reported-ro bionic:researcher)"
wp_pass "$RR"
WK_RO="$WP_OUT"
expect_contains "W2.d a read-only agent has no landing: its record on disk stands it down" "STANDDOWN w-1" "$WK_RO"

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
WK_NT="$WP_OUT"
expect_eq "W3.a the same agent past its time: the pass wakes, naming it past its duration" "$WP_WAKE|NOTIFY w1 - past its duration" \
  "$WP_RC|$(printf '%s' "$WK_NT" | grep -o 'NOTIFY w1 - past its duration')"
wh_fast "$RN"; wh_start "$RN" Stop; wh_wait
WK_NW="$WH_RC|$(printf '%s' "$WH_ERR" | grep -o 'NOTIFY w1')"
printf 'watch-interval: 1m\n' > "$RN/.bionic/config.yaml"; wh_start "$RN" StopFailure; wh_up "$RN" 1 60; wh_kill
expect_eq "W3.b a live agent past its time with no turn-end record wakes its watcher once, naming it; the next, inside the gap, stays silent" \
  "$WP_WAKE|NOTIFY w1|1|up|" "$WK_NW|$WH_SEEN|$WH_UP|$WH_OUT$WH_ERR"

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
expect_eq "W5.a the same world with watch-interval: 30m wakes rather than taking it" "$WP_WAKE" "$WP_RC"
expect_contains "W5.b …its line names the key" "watch-interval" "$WK_IV"
expect_contains "W5.c …and the ceiling to set it under" "20m" "$WK_IV"
rm -f "$RI/.bionic/config.yaml"
for wk in FILL SD NT IV; do
  eval "wk_text=\"\$WK_$wk\""
  expect_nonempty "P-$wk precondition: the $wk fixture woke with text" "$wk_text"
  expect_eq "P-$wk.a …one line" "1" "$(wp_lines "$wk_text")"
  expect_true "P-$wk.b …of at most $WP_MAX characters ($(wp_len "$wk_text")): $wk_text" \
    test "$(wp_len "$wk_text")" -le "$WP_MAX"
done
# fails-when: the stuck run's QUIET only says its line and owes nothing, so the pass is quiet.
RSK="$(wp_stuck_world wp-stuck)"; WK_SH="$(git -C "$RSK" rev-parse HEAD)"
poke "$RSK" tick
expect_regex "W-STUCK0 precondition: the stuck world decides QUIET, no row open" '[|]decision=QUIET[|]total=0[|]open=0' \
  "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
BIONIC_WATCH_KEYS=1 wp_pass "$RSK"
expect_eq "W-STUCK the pass over a run nothing but the person can move wakes" "$WP_WAKE" "$WP_RC"
expect_regex "W-STUCK.a …its line names the regression and the review left uncovered, and the act" \
  '^bionic watch: STUCK regression structure - only you can move it: run the regression' "$(sed -n 1p <<< "$WP_OUT")"
expect_regex "W-STUCK.b …keyed on that list alone: the reviews read at the head are not in it" \
  '^STUCK:regression,structure@[0-9]+-[0-9]+$' "$(sed -n 2p <<< "$WP_OUT")"
expect_eq "W-STUCK.c …and on the head and the act" "${WK_SH:0:12}:run the regression (the whole run), dispatch the reviews (structure)" \
  "$(awk -F'\t' '$1 == "STUCK" { print $4 }' "$RSK/.bionic/tmp/watch-$SID.owed")"
# Under one head a failing read moves the act: it is printed once, and an answer to the act before does not cover it.
wk_said() {  # <repo> -> the tick's account of the stall: its act, `held` answered, `=` unchanged
  poke "$1" tick
  printf '%s\n' "$OUT" | sed -n -e 's/^poker: STUCK at .*dispatch the reviews.*/dispatch/p' -e 's/^poker: ANSWERED STUCK .*/held/p' \
    -e 's/^poker: STUCK at .*put its waiver to the person.*/waiver/p' -e 's/^poker: unchanged since .*/=/p' | tr -d '\n'
}
wk_fail() {  # <repo> -> a failing whole read of the structure at its head
  sp_fact "$(ls "$1"/.bionic/docs/plans/*/*.plan.md)" "$(bash -c '. "$1/proof.sh" && proof_line review "$2" 2026-10-04T13:00:00Z record/wave-01-fixture/s2.md structure w-read fail whole' \
    _ "$WP_LIB" "$(git -C "$1" rev-parse HEAD)")"
}
poke "$RSK" tick; wk_fail "$RSK"
expect_eq "W-STUCK.d a moved act is printed once, then nothing moved is unchanged" "waiver =" "$(wk_said "$RSK") $(wk_said "$RSK")"
RS2="$(wp_stuck_world wp-stuck-2)"; poke "$RS2" tick; poke "$RS2" answer STUCK regression structure --why seen
wk_a="$(wk_said "$RS2")"; wk_fail "$RS2"
expect_eq "W-STUCK.e the answered act stays down; the one it moves to is raised" "held waiver" "$wk_a $(wk_said "$RS2")"

# P-KINDS: every kind the composer orders is an act, and composes one line naming it; a hold owes nothing. The kinds are read
# from the composer's own order string, so a kind added to it is judged here.
WK_ORDER="$(sed -n 's/.*split("\(GATE [^"]*\)", order.*/\1/p' "$WP_LIB/patrol.sh")"
expect_regex "P-KINDS0 precondition: the composer's order string reads, from GATE to MERGED" '^GATE .* MERGED$' "$WK_ORDER"
wk_kind() {  # <kind> -> the line the composer makes over that kind owed alone, its act `do-<kind>`
  local l="$TMPROOT/wk-kind.list"; : > "$l"
  bash -c '. "$1/patrol.sh" && watch_owe "$2" "$3" subj "do-$3" && watch_wake_line "$2"' _ "$WP_LIB" "$l" "$1" 2>/dev/null
}
WK_NEWS="$(wp_const WATCH_NEWS)"
WK_BAD=""; WK_N=0; WK_NB=""
for wk in $WK_ORDER; do
  WK_L="$(wk_kind "$wk")"
  case " $WK_NEWS " in *" $wk "*) [ -z "$WK_L" ] || WK_NB="$WK_NB $wk"; continue ;; esac
  WK_N=$((WK_N + 1))
  [ "$(printf '%s\n' "$WK_L" | awk 'END { print NR }')" = 1 ] && case "$WK_L" in "bionic watch: $wk subj - do-$wk") ;; *) false ;; esac || WK_BAD="$WK_BAD $wk"
done
expect_eq "P-KINDS1 each of the composer's $WK_N kinds that is not news, owed alone, composes one line naming it and its act" "" "$WK_BAD"
expect_eq "P-KINDS1.a …and each news kind ($WK_NEWS), owed alone, composes none" "" "$WK_NB"
WK_SITES="$(/usr/bin/grep -E '(watch_owe|tick_owe) ' "$BIONIC_HOOKS_DIR/poker/tick.sh" | /usr/bin/grep -c 'MERGED')"
expect_eq "P-KINDS2 one site of the tick owes MERGED (a writer at work holds it: pr-route-3 MO-2)" "1" "$WK_SITES"
WK_PAGE="$(grep -F 'The kinds, the person' "$BIONIC_SKILLS_DIR/canonical-sdlc/dispatch.md" | sed 's/^.*The kinds, the person/The kinds, the person/; s/\. .*$//')"
WK_KINDS=", ${WK_PAGE#*first: }"
WK_MISS=""; for wk in $WK_ORDER FAILED RENEW; do case "$WK_KINDS," in *", $wk,"*) ;; *) WK_MISS="$WK_MISS $wk" ;; esac; done
expect_eq "P-KINDS3 the dispatch page lists every kind that wakes, the composer's and the loop's FAILED and RENEW" "" "$WK_MISS"
expect_eq "P-KINDS3.a …and RECONCILE, which no longer wakes, is not among them" "0" "$(printf '%s' "$WK_PAGE" | /usr/bin/grep -c RECONCILE)"
expect_regex "P-KINDS3.b …the extractor found the sentence" '^The kinds, the person.s first: GATE, ' "$WK_PAGE"

section "§ACTS: every kind the watcher ranks is raised where its act is named, and every act names a verb its reader can run (AC-16.1)"
# fails-when: a site raises a kind with an empty act (KA1), a kind the composer does not rank, whose line it drops (KA2),
# a ranked kind no site raises (KA3), or an act naming a session-poker.sh or stop-orders.sh verb that is no verb (KA4).
# The sites are read from the tick, the one file that raises; a site forwarding its caller's kind ("$1") is no site.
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
ACTS_ALL="$(acts_sites "$BIONIC_HOOKS_DIR/poker/tick.sh")"
expect_true "KA0 precondition: the sites read, the stand-down's among them with its act" \
  test "$(printf '%s\n' "$ACTS_ALL" | /usr/bin/grep -cxF "STANDDOWN	met: TaskStop it, or answer it to keep it up")" -ge 1
AC_EMPTY="$(printf '%s\n' "$ACTS_ALL" | awk -F'\t' '$2 == "" { print $1 }' | sort -u | paste -sd' ' -)"
expect_eq "KA1 every site names a non-empty act" "" "$AC_EMPTY"
AC_RANK=" $WK_ORDER "; AC_OFF=""; AC_RAISED=" "
while IFS=$'\t' read -r k a; do
  [ -n "$k" ] || continue; AC_RAISED="$AC_RAISED$k "
  case "$AC_RANK" in *" $k "*) ;; *) AC_OFF="$AC_OFF $k" ;; esac
done <<< "$ACTS_ALL"
expect_eq "KA2 every kind a site raises is one the composer ranks" "" "$AC_OFF"
AC_NONE=""; for k in $WK_ORDER; do case "$AC_RAISED" in *" $k "*) ;; *) AC_NONE="$AC_NONE $k" ;; esac; done
expect_eq "KA3 every kind the composer ranks is raised by a site" "" "$AC_NONE"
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
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RAN")"
# The advice wakes nobody, so it is read off the list the pass leaves, composed with no kind as news.
an_list() { BIONIC_WATCH_KEYS=1 bash -c '. "$1/patrol.sh" && watch_wake_line "$2" ""' _ "$WP_LIB" "$1/.bionic/tmp/watch-$SID.owed" 2>/dev/null | /usr/bin/grep WIDTH; }
an() { BIONIC_PROBE_FREE_MB=${AN_MB:-8192} BIONIC_PROBE_LOAD_1M=${AN_LD:-1.0} wp_pass "$RAN"; an_list "$RAN"; }
an_ev() { /usr/bin/grep -c "^run/v1|ev=answer|kind=WIDTH|key=$1|why=$2|" "$AN_G"; }  # <key> <why> -> the answer events at it
an_land() { printf 'run/v1|ev=published|row=%s|at=%s\n' "$1" "$(date -u +%FT%TZ)" >> "$AN_G"; seal_fixture "$AN_P" "$AN_G"; }
AN_L="bionic watch: WIDTH T2 T3 T4 T5 - split, reorder or answer it: chain T1>T2>T5 (25 min); split: none"
AN_2="$(an)"
expect_eq "AN0 the first pass with room puts WIDTH and its act, the answer verb, on its list" "$AN_L" "$(printf '%s\n' "$AN_2" | sed -n 1p)"
AN_K="$(printf '%s\n' "$AN_2" | tr ' ' '\n' | /usr/bin/grep '^WIDTH:')"
expect_regex "AN0.a …keyed on its rows and the facts of their waits, a cksum pair" '^WIDTH:T2,T3,T4,T5@[0-9]+-[0-9]+$' "$AN_K"
poke "$RAN" answer WIDTH T5 T4 T3 T2 --why 'T1 holds them'
expect_eq "AN1 answer, its subjects in any order, exits 0 and writes one answer event" "0|1" "$RC|$(an_ev "$AN_K" 'T1 holds them')"
expect_eq "AN1.b …at the key the pass woke on, though its own read of T7's wait differs: the pass's live head" "$AN_K" \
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
expect_regex "AN5 a row comes to wait: WIDTH is named again" '^bionic watch: WIDTH T2 T3 T4 T5 T9 ' "$(an)"
AN_K2="$(an | tr ' ' '\n' | /usr/bin/grep '^WIDTH:')"; poke "$RAN" answer WIDTH T2 T3 T4 T5 T9 --why 'still T1'
expect_eq "AN5.a …answered at its new key, it is down again" "0|1|" "$RC|$(an_ev "$AN_K2" 'still T1')|$(an)"
sed -i.bak '/^| T5 /s/T2/T4/' "$AN_P" && rm "$AN_P.bak"; seal_fixture "$AN_P" "$AN_G"
expect_regex "AN6 a waiting row's wait moved, no row added or landed: WIDTH is named again" '^bionic watch: WIDTH T2 T3 T4 T5 T9 ' "$(an)"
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
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW3")"
expect_eq "WD-PERSON precondition: the rows wait on their approvals, and nothing else" "T2 approval:D3|T3 approval:D4|" "$(wd3_waits)"
expect_eq "WD-PERSON room, none ready, every waiting row on the person: no WIDTH" "" "$(wd3)"
expect_eq "WD-PERSON.a …and the room event keeps both waiting rows" "2" "$(wd3_room)"
printf '%s\n' "| T4 | 4 | build | d | implementor | T1 | 5 | REQ-x | payload/d.sh | pending | |" >> "$WD3_P"; seal_fixture "$WD3_P" "$WD3_G"
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW3")"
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

section "§NEWS: news wakes nobody and is told at the next tick; wakes within a minute join; an agent the session stopped is never reported stopped without its work"
# fails-when: an UNMET turn end is owed though the session's own TaskStop of that agent stands after its start (N1.a);
# a stop of an earlier start silences a later one (N1.b).
RU="$(make_repo wn-unmet)"; new_roster "$RU"; bound_ago "$RU"
add_row "$RU" name=w-u agent_id=aw-u deliverable="$RU/absent.md" duration="4 hours" launched_at="$(iso_ago 900)"
printf 'turn-end/v1|at=%s|session=%s|name=w-u|agent_id=aw-u|state=UNMET\n' "$(iso_ago 300)" "$SID" >> "$(roster_of "$RU")"
plant_answer "$WP_TR" fresh "w-u:idle"
wp_pass "$RU"
expect_regex "N1 an agent whose turn ended without its deliverable wakes the pass" '^bionic watch: UNMET w-u - ' "$WP_OUT"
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
printf 'turn-end/v1|at=%s|session=%s|name=w-u|agent_id=aw-u2|state=UNMET\n' "$(iso_ago 10)" "$SID" >> "$(roster_of "$RU")"
wp_pass "$RU"
expect_regex "N1.c …started again and ended unmet, the earlier stop does not cover it: it wakes" '^bionic watch: UNMET w-u - ' "$WP_OUT"
# fails-when: a turn end older than a message the session sent the agent (N1.d), or than a live run of its own (N1.e),
# is owed UNMET; or a turn end with neither is not (N1.e's first pass).
jq -nc --arg t "$(iso_ago 5 | sed 's/Z$/.100Z/')" '{type:"assistant",timestamp:$t,message:{role:"assistant",content:[{type:"tool_use",id:"n-msg",name:"SendMessage",input:{to:"w-u",message:"go on"}}]}}' >> "$WP_TR"
jq -nc --arg t "$(iso_ago 5 | sed 's/Z$/.300Z/')" '{type:"user",timestamp:$t,message:{role:"user",content:[{type:"tool_result",tool_use_id:"n-msg",content:"sent"}]}}' >> "$WP_TR"
wp_pass "$RU"
expect_eq "N1.d …a message the session sent it after that turn end: it is at work again, and the pass names no UNMET" "" \
  "$(printf '%s' "$WP_OUT" | grep -o 'UNMET w-u')"
add_row "$RU" name=w-r agent_id=aw-r deliverable="$RU/absent.md" duration="4 hours" launched_at="$(iso_ago 900)"
printf 'turn-end/v1|at=%s|session=%s|name=w-r|agent_id=aw-r|state=UNMET\n' "$(iso_ago 30)" "$SID" >> "$(roster_of "$RU")"
n_owed() { poke "$RU" tick; printf '%s\n' "$OUT" | /usr/bin/grep -c "UNMET $1 — its turn ended" || :; }
expect_eq "N1.e another ended unmet with no run and no message since: the tick owes it UNMET" "1" "$(n_owed w-r)"
mkdir -p "$RU/.bionic/tmp/runs"; N_LOG="$RU/.bionic/tmp/runs/w-r-a.test.sh.log"; : > "$N_LOG"; wp_run_shim
bash "$TMPROOT/shim/booked.sh" --run-log "$N_LOG" >/dev/null 2>&1 & N_PID=$!
roster_row_fixture session="$SID" name=w-r agent_id=aw-r launched_at="$(iso_ago 900)" subagent_type=implementor \
  run_log="$N_LOG" run_pid="$N_PID" run_started_at="$(iso_ago 20)" >> "$(roster_of "$RU")"
expect_eq "N1.e2 …once a run of its own is live, its older turn end owes no UNMET" "0" "$(n_owed w-r)"
kill "$N_PID" 2>/dev/null; wait "$N_PID" 2>/dev/null
# fails-when: a finished writer with no row waiting for its place wakes the pass (N2); the next tick does not tell it (N2.a).
plant_answer "$TMPROOT/wk.panel" fresh "w-1:idle"
{ head -1 "$TMPROOT/wk.panel"; wk_msg w-1; tail -n +2 "$TMPROOT/wk.panel"; } > "$WP_TR"
RNS="$(wk_reported wn-news "" landed)"
bash -c '. "$1/roster.sh" && roster_mark_landed "$2" w-1 "$3" 2026-09-05T00:51:00Z' _ "$WP_LIB" "$(roster_of "$RNS")" \
  "$(printf 'b%.0s' $(seq 1 40))"
wp_pass "$RNS"
expect_eq "N2 a writer landed and met, no row waiting for its place: the pass is quiet" "$WP_QUIET|" "$WP_RC|$WP_OUT"
poke "$RNS" tick
expect_contains "N2.a …and the next tick tells it" "STANDDOWN w-1" "$OUT"

section "§HANG: an agent that hangs, listed on the panel, wakes somebody once past its time"
# fails-when: its silence past its time goes quiet with the kind of one at work (HG2).
RHG="$(make_repo wp-hang)"; new_roster "$RHG"; bound_ago "$RHG"
wave_plan_at "$RHG" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |" > /dev/null
printf 'working\n' > "$RHG/progress-h1.md"; backdate "$RHG/progress-h1.md" 9000
add_row "$RHG" name=h1 agent_id=ah1 deliverable="$RHG/absent-h1.md" duration="1 hour" \
  launched_at="$(iso_ago 10800)" progress="$RHG/progress-h1.md" cadence="5 minutes"
plant_answer "$WP_TR" fresh "h1:running"; wp_pass "$RHG"
expect_regex "HG2 silent past its time, it wakes the pass" "^$WP_WAKE[|]bionic watch: NOTIFY h1 - past its duration" "$WP_RC|$WP_OUT"
touch "$RHG/progress-h1.md"; wh_start "$RHG" Stop BIONIC_WATCH_DEADLINE=3; wh_wait; HG_D="$WH_RC|$WH_ERR"
# A hung agent ends no turn: only a wake starts a watcher.
[ "$WH_RC" != "$WP_WAKE" ] || { backdate "$RHG/progress-h1.md" 9000; wh_start "$RHG" Stop; wh_wait; }
expect_regex "HG3 out at day's end, then hung: woken" \
  "^$WP_WAKE[|].*RENEW.*$WP_WAKE[|]bionic watch: NOTIFY h1 " "$HG_D $WH_RC|$WH_ERR"

section "§NO-ACT: a kind that needs no act wakes nobody, and the next tick prints it (AC-19.1, AC-19.2)"
# fails-when: a quiet kind leaves WATCH_NEWS (NA0 to NA3); the pass writes the session's marks (NA1.a, NA2.a); a silent
# agent reads working (NA1.b); an ended one that holds the due run goes quiet (NA4).
na() { wp_pass "$1"; printf '%s|%s|%s' "$WP_RC" "$WP_OUT" "$(awk -F'\t' -v k="$2" '$1 == k { print $1, $2 }' "$1/.bionic/tmp/watch-$SID.owed")"; }
na_tick() { poke "$1" tick; printf '%s\n' "$OUT" | /usr/bin/grep -c "^poker: $2 "; }
NA_K=""; for wk in WIDTH BUSY restart OVERDUE; do NA_K="$NA_K$(wk_kind "$wk")"; done
expect_eq "NA0 each of the four kinds composes no line" \
  "|bionic watch: NOTIFY subj - do-NOTIFY" "$NA_K|$(wk_kind NOTIFY)"
touch "$RHG/progress-h1.md"
expect_eq "NA1 past its time and writing its notes: quiet, on the list" "$WP_QUIET||OVERDUE h1" "$(na "$RHG" OVERDUE)"
poke "$RHG" tick
expect_regex "NA1.a …the next tick prints it" 'poker: OVERDUE — at work past declared duration: h1: progress artifact ' "$OUT"
add_row "$RHG" name=h2 agent_id=ah2 deliverable="$RHG/absent-h2.md" duration="1 hour" launched_at="$(iso_ago 10800)"
plant_answer "$WP_TR" fresh "h1:running" "h2:running"; wp_pass "$RHG"
expect_regex "NA1.b one that declared no notes and no process wakes" \
  "^$WP_WAKE[|]bionic watch: NOTIFY h2 - past its duration.*; also OVERDUE h1\$" "$WP_RC|$WP_OUT"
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
echo q > "$RNB/.bionic/docs/record/q.md"; printf 'turn-end/v1|at=%s|session=%s|name=rev-b|agent_id=arev-b|state=MET\n' "$(iso_ago 5)" "$SID" >> "$(roster_of "$RNB")"
wp_pass "$RNB"
expect_regex "NA4 that agent ended, its reading unregistered: it wakes" "^$WP_WAKE[|]bionic watch: BUSY rev-b - ended, holds the due whole run" "$WP_RC|$WP_OUT"
export BIONIC_PROBE_BUSY_CORES=1.0; POKE_BOUND="$NB_BOUND"
# fails-when: a late agent whose transcript moved inside the limit wakes, with no task row or its transcript under an
# earlier session (NA5), or is not printed (NA5.a); a fresh file in its tree, or another agent's transcript, keeps quiet
# one whose own is older, the ceiling unset (NA5.b); a ceiling that is no number ends the pass (NA5.c); a told act leads or
# rides a later wake (NA6); a row whose plan change is asked wakes (NA7), or is not printed as waiting (NA7.a); an offer
# the start would refuse by the pass's end wakes (NA8).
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
expect_regex "NA5.b …both transcripts older than the stock ceiling and an interval, a tree freshly written: it wakes" \
  "^$WP_WAKE[|]bionic watch: NOTIFY l1 l2 - past its duration" "$WP_RC|$WP_OUT"
BASH_MAX_TIMEOUT_MS=30m wp_pass "$RNL"
expect_regex "NA5.c …a ceiling that is no number reads as the stock one" "^$WP_WAKE[|]bionic watch: NOTIFY l1 l2 - " "$WP_RC|$WP_OUT"
[ -z "$NL_C" ] || export BASH_MAX_TIMEOUT_MS="$NL_C"
RNT="$(make_repo na-told)"; new_roster "$RNT"; bound_ago "$RNT"; wh_fast "$RNT"
nt_plan() { sp_plan_at_step "$RNT" 4 "| T1 | 4 | build | w | implementor | — | 15m | REQ-x | a.sh | active |" "$@" > /dev/null; poke_bind "$RNT"; }
nt_late() { add_row "$RNT" name="$1" agent_id="a$1" deliverable="$RNT/absent.md" duration="1 hour" launched_at="$(iso_ago 10800)"; }
nt_wake() {  # -> the next turn's watcher: its code and line, the last wake moved past the join minute
  sed "s/^woke=.*/woke=$(( $(date +%s) - 90 ))/; s/^owed_at=.*/owed_at=$(( $(date +%s) - 90 ))/" "$(wh_rec "$RNT")" > "$TMPROOT/nt.rec" 2>/dev/null \
    && cat "$TMPROOT/nt.rec" > "$(wh_rec "$RNT")"
  wh_start "$RNT" Stop; wh_wait 20; printf '%s|%s' "$WH_RC" "$WH_ERR"
}
nt_plan; nt_late n1; plant_answer "$WP_TR" fresh "n1:running"
expect_regex "NA6 precondition: a silent agent wakes the first watcher" "^$WP_WAKE[|]bionic watch: NOTIFY n1 - " "$(nt_wake)"
nt_plan "| T3 | 4 | build | ready | implementor | — | 15m | REQ-x | c.sh | pending |"
expect_eq "NA6 a new act beside one told and unchanged: the wake names the new one alone" \
  "$WP_WAKE|bionic watch: FILL T3 - ready with room: dispatch each row now" "$(nt_wake)"
nt_late n2; plant_answer "$WP_TR" fresh "n1:running" "n2:running"
expect_regex "NA6.a …a second silent agent: named without the first" "^$WP_WAKE[|]bionic watch: NOTIFY n2 - [^;]*\$" "$(nt_wake)"
expect_eq "NA6.b …each act stands on the list for the next tick" "FILL T3 NOTIFY n1 NOTIFY n2" \
  "$(awk -F'\t' '$1 ~ /NOTIFY|FILL/ { print $1, $2 }' "$RNT/.bionic/tmp/watch-$SID.owed" | sort | paste -sd' ' -)"
RNU="$(make_repo na-unborn)"; new_roster "$RNU"; bound_ago "$RNU"; NU_1="| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |"
nu_plan() { sp_plan_at_step "$RNU" 4 "$NU_1" "| T5 | 4 | build | after it | implementor | $1 | 15m | REQ-x | d.sh | pending |" "${@:2}"; }
NU_P="$(nu_plan T1)"; wp_ask "$RNU" "$NU_P" owed_approved_keep "$NU_P"
nu_plan T6 "| T6 | 4 | build | a fix | implementor | — | 15m | REQ-x | c.sh | pending |" > /dev/null
wp_pass "$RNU"
expect_regex "NA7 precondition: a row in no approved text, holding another, wakes" "^$WP_WAKE[|]bionic watch: UNBORN T6" "$WP_RC|$WP_OUT"
wp_ask "$RNU" "$NU_P" owed_open approve:amend "approval: an amendment of the plan" "Do you approve this change to the plan?"; forget_digest "$RNU"; wp_pass "$RNU"
expect_absent "NA7 …its plan change asked of the person: no wake names it" "UNBORN" "$WP_RC|$WP_OUT"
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
expect_regex "NA8 precondition: no agent at work, the offer the start admits wakes" "^$WP_WAKE[|]bionic watch: FILL T3 - " "$WP_RC|$WP_OUT"
NF_TO="$(roster_of "$RNF")" PATH="$NF_D:$PATH" wp_pass "$RNF"
expect_eq "NA8 …a writer started while the pass read, the machine full: the start would refuse, and the pass offers nothing" "in|$WP_QUIET|" "$([ -e "$NF_D/row.in" ] && echo in)|$WP_RC|$WP_OUT"
export BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0

section "§UNMET-ROLE: an unmet end of a role that cannot write wakes nobody and is printed at the tick; a writer's wakes (AC-19.3)"
# fails-when: the test of the role is dropped (UR1, UR3).
RUR="$(make_repo wn-role)"; new_roster "$RUR"; bound_ago "$RUR"
ur_row() {  # <name> <subagent_type> -> an open row whose turn ended unmet
  add_row "$RUR" name="$1" agent_id="a-$1" subagent_type="$2" deliverable="$RUR/absent.md" duration="4 hours" launched_at="$(iso_ago 900)"
  printf 'turn-end/v1|at=%s|session=%s|name=%s|agent_id=a-%s|state=UNMET\n' "$(iso_ago 300)" "$SID" "$1" "$1" >> "$(roster_of "$RUR")"
}
UR_SET="$(bash -c '. "$1/roster.sh" && printf %s "$ROLE_READONLY_SET"' _ "$WP_LIB")"
UR_N=0; UR_P=(); for wk in $UR_SET; do UR_N=$((UR_N + 1)); ur_row "ro-$UR_N" "$wk"; UR_P+=("ro-$UR_N:idle"); done
plant_answer "$WP_TR" fresh "${UR_P[@]}"
expect_eq "UR1 a test-runner's, and each other such role's ($UR_N): quiet, off the list" \
  "yes|$WP_QUIET||" "$([ "$UR_N" -ge 6 ] && [[ " $UR_SET " == *" bionic:test-runner "* ]] && echo yes)|$(na "$RUR" UNMET)"
expect_eq "UR2 …the next tick prints each" "$UR_N" "$(na_tick "$RUR" 'UNMET ro-[0-9]*')"
ur_row wr-1 bionic:implementor; plant_answer "$WP_TR" fresh "${UR_P[@]}" "wr-1:idle"; wp_pass "$RUR"
expect_regex "UR3 a writer's beside them wakes" "^$WP_WAKE[|]bionic watch: UNMET wr-1 - " "$WP_RC|$WP_OUT"

section "§PROMPT: the wake text over each kind of owed list is one line of at most 120 characters (AC-9.3)"
wp_line() { bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && watch_wake_line "$2"' _ "$WP_LIB" "$1"; }
WP_LONG="$(printf 'agent-%.0s' $(seq 1 34))"
printf '%s\t%s\t%s\n' FILL 'T3 T4 T5' 'ready with room' STANDDOWN "$WP_LONG" 'met: TaskStop it' NOTIFY 'wé1' 'quiet' \
  GATE leaves-the-machine 'put it to the person' NOT-LANDED T2 'its landing waits' > "$TMPROOT/all.owed"
WP_ALL="$(wp_line "$TMPROOT/all.owed")"
expect_nonempty "P1 precondition: a list holding every kind composes a line" "$WP_ALL"
expect_eq "P1.a …one line" "1" "$(wp_lines "$WP_ALL")"
expect_true "P1.b …inside the ceiling ($(wp_len "$WP_ALL")): $WP_ALL" test "$(wp_len "$WP_ALL")" -le "$WP_MAX"
expect_eq "P1.c …plain printable ASCII" "" "$(printf '%s' "$WP_ALL" | LC_ALL=C tr -d '\040-\176')"
expect_regex "P1.d …the person's act first: the gate" '^bionic watch: GATE ' "$WP_ALL"
expect_contains "P1.e …and the other kinds named after it" "also" "$WP_ALL"
printf 'FILL\tT5 T11\tready\nFILL\tT11\tready\n' > "$TMPROOT/fill.owed"; : > "$TMPROOT/none.owed"
expect_eq "P2 a row owed twice is named once" "bionic watch: FILL T5 T11 - ready" "$(wp_line "$TMPROOT/fill.owed")"
printf 'LANDED\tT2\tmark its task completed\n' > "$TMPROOT/landed.owed"
expect_eq "P2.b a landing alone is news: it composes no line" "" "$(wp_line "$TMPROOT/landed.owed")"
printf 'RETURNED\tT4\tsend its writer the line\n' >> "$TMPROOT/landed.owed"
expect_eq "P2.c …beside an act, the act leads and the landing rides on it" "bionic watch: RETURNED T4 - send its writer the line; also LANDED T2" \
  "$(wp_line "$TMPROOT/landed.owed")"
printf 'STANDDOWN\tw-1\tmet: TaskStop it\n' > "$TMPROOT/sd.owed"
wp_news() { bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && watch_wake_line "$2" "$3"' _ "$WP_LIB" "$1" "$2"; }
expect_eq "P2.d a finished agent alone is news, and with a writer row waiting for its place it leads" \
  "|bionic watch: STANDDOWN w-1 - met: TaskStop it" "$(wp_line "$TMPROOT/sd.owed")|$(wp_news "$TMPROOT/sd.owed" LANDED)"
expect_eq "P3 an empty list composes no line" "" "$(wp_line "$TMPROOT/none.owed")"

section "§HOOK-WAKE: a pass that wakes ends the watcher with the wake code and the pass's line on stderr, and nothing else"
RHW="$(wh_fill wh-fill)"
wh_start "$RHW" Stop; wh_wait
expect_eq "HW1 a ready row with room: the hook exits with the wake code" "$WP_WAKE" "$WH_RC"
expect_eq "HW1.a …its stderr is one line" "1" "$(wp_lines "$WH_ERR")"
expect_regex "HW1.b …the pass's own wake line, naming the row and the act" '^bionic watch: FILL T3 - .*dispatch' "$WH_ERR"
expect_eq "HW1.c …and stdout is empty" "" "$WH_OUT"
expect_eq "HW1.d the watch record says resting, because the wake ended it and the turn's end starts the next" \
  "resting|woke" "$(wh_field "$RHW" state)|$(wh_field "$RHW" why)"

section "§OWED: the same owed key wakes again at a gap from its last wake on the record, doubled per wake; a new key at once; no wake inside two seconds, nor from one the record does not name"
# fails-when: the gap kept by the watcher, not the record, so the next watcher wakes at once (OW2); the key told once,
# so it never wakes again (OW3); the gap not doubled (OW4); a new key held to the gap (OW6); the floor removed (OW7);
# the gap keyed on the lead or the cut (OW9-OW11); an act no pass names kept (OW12, OW13); a turn's end not read, so a
# woken key past its gap wakes again (OW14.a). Only a turn's end takes a wake, so a dead turn's watcher drives the gap.
RWD="$(wh_fill ow-fill)"; wh_start "$RWD" Stop; wh_wait
wh_end() { printf '%s/.bionic/tmp/watch-%s.ended' "$1" "$SID"; }
ow_at() {  # <seconds ago> -> the record's last wake moved back, and the last turn's end with it: the clocks owed reads
  local a d e w
  a="$(wh_field "$RWD" owed_at)"; d=$(( a - $(date +%s) + $1 ))
  w="$(wh_field "$RWD" woke)"
  sed "s/^owed_at=.*/owed_at=$(( a - d ))/; s/^woke=.*/woke=$(( ${w:-$a} - d ))/" "$(wh_rec "$RWD")" > "$TMPROOT/ow.rec" \
    && cat "$TMPROOT/ow.rec" > "$(wh_rec "$RWD")"
  e="$(cat "$(wh_end "$RWD")" 2>/dev/null)"; [ -z "$e" ] || printf '%s\n' "$(( e - d ))" > "$(wh_end "$RWD")"
}
ow_quiet() {  # <label> [event] -> a watcher inside the gap: its pass ran, and it is up and silent
  wh_start "$RWD" "${2:-StopFailure}"; wh_up "$RWD" 1 60
  expect_eq "$1: one pass, the watcher up, silent" "1|up|" "$WH_SEEN|$WH_UP|$WH_OUT$WH_ERR"; wh_kill
}
ow_n() { printf '%s|%s|%s' "$WH_RC" "$(wh_field "$RWD" owed)" "$(wh_field "$RWD" owed_n)"; }
expect_eq "OW1 the wake writes the owed key and its count" "$WP_WAKE|FILL:T3|1" "$(ow_n)"
expect_regex "OW1.a …and the epoch of the wake" '^[0-9]+$' "$(wh_field "$RWD" owed_at)"
printf 'watch-interval: 1m\n' > "$RWD/.bionic/config.yaml"
ow_quiet "OW2 the next watcher inside one interval"
ow_at 61; wh_start "$RWD" StopFailure; wh_wait
expect_eq "OW3 past one interval the same key wakes again, its count two" "$WP_WAKE|FILL:T3|2" "$(ow_n)"
ow_at 61; ow_quiet "OW4 past one interval but not two"
ow_at 121; wh_start "$RWD" StopFailure; wh_wait
expect_eq "OW5 past two intervals it wakes, its count three" "$WP_WAKE|FILL:T3|3" "$(ow_n)"
ow_at 61; gate_line lead leaves-the-machine "git push origin wave/99-o" >> "$(gate_of "$RWD")"
wh_start "$RWD" Stop; wh_wait
expect_regex "OW6 inside the gap, a minute past the last wake, a new key wakes at once, its count one, keyed by the request" \
  "^$WP_WAKE[|]GATE:leaves-the-machine@[0-9]+-[0-9]+[|]1\$" "$(ow_n)"
ow_at 7200; wh_start "$RWD" StopFailure; wh_wait
expect_regex "OW14 a dead turn's wake past its gap is sent again" "^$WP_WAKE[|]GATE:[^|]*[|]2\$" "$(ow_n)"
OW_E="$(date +%s)"; ow_at 7200; ow_quiet "OW14.a a turn's end after the wake takes it: past any gap, it wakes nothing" Stop
expect_true "OW14.b …that watcher stamped the turn's end" test "$(cat "$(wh_end "$RWD")" 2>/dev/null)" -ge "$OW_E"
ow_seq() {  # <print>... -> watch_owed's rc over its wake keys, one watcher, interval 600
  rm -rf "$TMPROOT/owl"; mkdir -p "$TMPROOT/owl/.bionic/tmp"
  BIONIC_WATCH_KEYS=1 bash -c 'for l in root alive patrol; do . "$0/$l.sh"; done; R="$1"; shift; watch_claim "$R" o $$ >/dev/null
    for x; do [ "$x" != END ] || { watch_turn_end "$R" o $(( $(date +%s) + 1 )); continue; }; printf "%b\n" "$x" >"$R/p"; watch_owed "$R" o $$ "$(watch_wake_line "$R/p" | sed 1d)" 600; printf %s $?; done' "$WP_LIB" "$TMPROOT/owl" "$@"
}
OW_A='RETURNED\tT12345\tsend its writer the RETURNED line; it fixes and says ready again'; OW_B="$OW_A\nFILL\tT7"
OW_S="$(ow_seq "$OW_A" "$OW_A" "$OW_B" "$OW_B T8" "$OW_A" "$OW_B")"
expect_eq "OW9 the lead wakes, holds in its gap, and a new act behind it wakes at once" "010" "${OW_S:0:3}"
expect_eq "OW9.a …a row past the cut is new" "0" "${OW_S:3:1}"
expect_eq "OW10 …the lead alone again, in its gap, does not wake" "1" "${OW_S:4:1}"
expect_eq "OW11 …an act no longer named is settled: owed again, it wakes at once" "0" "${OW_S:5:1}"
expect_eq "OW9.b news come behind an act in its gap wakes nobody; a new act there does" "0110" \
  "$(ow_seq "$OW_A" "$OW_A\nWIDTH\tT7\tsplit" "$OW_A\nWIDTH\tT7\tsplit\nLANDED\tT8\tmark" "$OW_B")"
expect_eq "OW12 a pass naming nothing settles every act: the same act wakes at once" "010" "$(ow_seq "$OW_A" "" "$OW_A")"
OW_C='RETURNED\tT8\tsend its writer the line\tc8'
expect_eq "OW15 two returns told, one of them settled: the other, unchanged, wakes nothing; settled and owed again, it wakes" "0110" \
  "$(ow_seq "$OW_A\tc1\n$OW_C" "$OW_A\tc1\n$OW_C" "$OW_C" "$OW_C\n$OW_A\tc1")"
expect_eq "OW14.c a taken return holds; the row's second return wakes, and so does the first's again once settled" "0100" \
  "$(ow_seq "$OW_A\tc1" END "$OW_A\tc1" "$OW_A\tc2" "$OW_A\tc1")"
ow_ms() { perl -MTime::HiRes=time -e 'printf "%d", time * 1000'; }
RFL="$(make_repo wh-floor)"; OW_T="$(ow_ms)"
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop; wh_wait; OW_T=$(( $(ow_ms) - OW_T ))
expect_eq "OW7 a watcher whose pass wakes at once (a stub pass) exits with the wake code" "$WP_WAKE" "$WH_RC"
expect_true "OW7.a …no sooner than two seconds after it started ($OW_T ms)" test "$OW_T" -ge 2000
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop OW_REC="$(wh_rec "$RFL")"; wh_wait
expect_eq "OW8 the same wake, the record naming another watcher: exit 0, silent" "0|" "$WH_RC|$WH_OUT$WH_ERR"
printf 'state=resting\nowed=FILL:T3\nowed_at=%s\nowed_n=1\n' "$(date +%s)" > "$(wh_rec "$RFL")"; OW_O="$(wh_field "$RFL" owed)"
WH_HOOK="$OW_H/watch.sh" wh_start "$RFL" Stop OW_Q=1; wh_up "$RFL" 1
expect_eq "OW13 the watcher's quiet pass settles the record's act" "FILL:T3|1|up|" "$OW_O|$WH_SEEN|$WH_UP|$(wh_field "$RFL" owed)"; wh_kill

section "§JOIN: a wake within a minute of the last waits out the minute and names what is owed by then, in one line"
# fails-when: the watcher wakes on its first pass inside the minute, so the act seen after it is not named (J1.a); or
# waits outside the minute (J2).
j_seed() { printf 'state=resting\nwhy=woke\nat=%s\nwoke=%s\n' "$(iso_ago "$2")" "$(( $(date +%s) - $2 ))" > "$(wh_rec "$1")"; }
RJ="$(wh_fill wh-join)"; j_seed "$RJ" 55
: > "$TMPROOT/wh.count"; wh_start "$RJ" Stop; wh_passes "$RJ" 1
gate_line lead leaves-the-machine "git push origin wave/99-j" >> "$(gate_of "$RJ")"; wh_wait
expect_eq "J1 a ready row owed 55 s after the last wake, a request denied while it waits: one wake" "$WP_WAKE|1" "$WH_RC|$(wp_lines "$WH_ERR")"
expect_regex "J1.a …naming both acts" '^bionic watch: GATE .*also FILL T3' "$WH_ERR"
RJ2="$(wh_fill wh-join-past)"; j_seed "$RJ2" 120
: > "$TMPROOT/wh.count"; wh_start "$RJ2" Stop; wh_wait
expect_regex "J2 the same row owed two minutes after the last wake wakes on its first pass" "^$WP_WAKE[|]bionic watch: FILL T3 " "$WH_RC|$WH_ERR"

section "§WITNESS: a wake no watcher claims in the limit is sent once, naming the run and the act; a claim sends nothing; a killed watcher is sent once; an act a turn took and left owed is sent once"
wp_ntfy_stub
# fails-when: no witness (WN1), a send each check (WN1), a claim not read (WN2), a watcher killed unsaid not read (WN3).
wn_ended() { ! pgrep -f "watch-witness.sh .* $SID $1 " >/dev/null; }  # <watcher pid>
wn_n() { wait_for "$WH_BOUND" wn_ended "$2"; grep -c "$1" "$TMPROOT/nr.calls"; }  # <pattern> <watcher pid> -> its sends
wn_looked() { grep -qx "check watch_witness $1" "$TMPROOT/wh.count"; }  # <watcher pid>
wn_go() { wh_start "$RWN" "${2:-Stop}" PATH="$TMPROOT/nr-bin:$PATH" BIONIC_WATCH_WITNESS_LIMIT="${1:-2}"; }
RWN="$(wh_fill wn-alone)"; : > "$TMPROOT/nr.calls"; wn_go; wh_wait
expect_eq "WN1 a wake no watcher claims: one send, naming the run and the act, still one once its witness has ended" \
  "$WP_WAKE|1" "$WH_RC|$(wn_n 'wave-01-fixture.*FILL T3' "$WH_PID")"
: > "$TMPROOT/nr.calls"; wn_go 20 StopFailure; wh_wait; WN_FIRST="$WH_PID"; printf 'watch-interval: 1m\n' > "$RWN/.bionic/config.yaml"
wait_for "$WH_BOUND" wn_looked "$WN_FIRST" && WN_L=looked; wn_go; wh_passes "$RWN" 1
expect_eq "WN2 a watcher claims inside the limit, after the witness first looked: no send" "$WP_WAKE|looked|1|0" \
  "$WH_RC|${WN_L:-}|$WH_SEEN|$(wn_n wave-01-fixture "$WN_FIRST")"
kill -9 "$WH_PID"; wait "$WH_PID" 2>/dev/null
expect_eq "WN3 …and once that watcher is killed, one send: the loop is gone" "1" "$(wn_n 'loop is gone' "$WH_PID")"
RWO="$(wh_fill wn-once)"; wo_go() { wh_start "$RWO" Stop PATH="$TMPROOT/nr-bin:$PATH"; }; wo_go; wh_wait; WO_RC="$WH_RC"
WO_A="$(wh_field "$RWO" owed_at)"; sed "s/^owed_at=.*/owed_at=$(( WO_A - 7200 ))/" "$(wh_rec "$RWO")" > "$TMPROOT/wo.rec"
cat "$TMPROOT/wo.rec" > "$(wh_rec "$RWO")"; : > "$TMPROOT/nr.calls"; wo_go; wh_up "$RWO" 3
expect_eq "W-ONCE an act a turn took, owed two hours past its wake: three passes, the watcher up and silent, one send" \
  "$WP_WAKE|3|up||1" "$WO_RC|$WH_SEEN|$WH_UP|$WH_OUT$WH_ERR|$(grep -c 'FILL T3.*still owed' "$TMPROOT/nr.calls")"
expect_eq "W-ONCE.a …the record marks it phoned" "FILL:T3|1" "$(wh_field "$RWO" owed)|$(wh_field "$RWO" owed_phoned)"
wh_kill
rm -f "$WP_CFG/bionic/notify" "$WP_CFG/cron.env"

section "§OWN-IDLE: an idle agent this session started before the run was bound raises no DUPLICATE-SESSION; a running one on no roster still does (AC-2.4)"
ROI="$(wp_quiet_world wp-own-idle)"
plant_answer "$WP_TR" fresh "busy:running" "own-idle:idle" "own-run:running"
poke "$ROI" tick; OI_OUT="$OUT"
expect_contains "OI1 a running agent on no roster of the project is named a duplicate session" "DUPLICATE-SESSION own-run" "$OI_OUT"
expect_absent "OI1.a …an idle agent on no roster, which holds no slot, is not" "DUPLICATE-SESSION own-idle" "$OI_OUT"
expect_absent "OI1.b …and an agent a roster row names is not" "DUPLICATE-SESSION busy" "$OI_OUT"
plant_answer "$WP_TR" fresh busy:running

section "§HELD: a task whose only act is a question put to the person wakes once, then not again until the question is ruled or its facts change; the run rests on the person (AC-1.2)"
# fails-when: the held mark dropped from the list of owed acts, so the act past its gap wakes again (HD2, HD3); a
# held act never woken (HD1); a task waiting on the question, its record written, owed unheld (HD0.a); a changed fact or a ruling read as the old key (HD3, HD4, HD5); a held act phoned past the
# cap (HD6); one unheld act of a kind not keeping the kind's repeats (HD5.a); a held gone task kept from the rest (HD7).
RHD="$(make_repo held)"; new_roster "$RHD"; HD_OLD="5f5f5f5f-0000-4000-8000-000000000077"
HD_P="$(wave_plan_at "$RHD" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T4 | 4 | build | w | — | approval:D7 | 60 | REQ-x | a.sh | pending |" \
  "| T5 | 4 | build | v | — | approval:D7 | 60 | REQ-x | b.sh | pending |" \
  "| T6 | 4 | doc | n | — | approval:D7 | 60 | REQ-x | .bionic/docs/record/wave-01-fixture/T6.md | pending |")"
mkdir -p "$RHD/.bionic/docs/record/wave-01-fixture"; echo noted > "$RHD/.bionic/docs/record/wave-01-fixture/T6.md"
HD_LOG="$(plan_fixture_log "$HD_P")"
hd_gone() { printf 'run/v1|ev=dispatch|row=%s|session=%s|name=old-%s|at=2026-10-04T02:10:00Z\n' "$1" "$HD_OLD" "$1" >> "$HD_LOG"; seal_fixture "$HD_P" "$HD_LOG"; }
hd_keys() { forget_digest "$RHD"; BIONIC_WATCH_KEYS=1 wp_pass "$RHD"; HD_K="$(sed -n 2p <<< "$WP_OUT")"; }
hd_seq() {  # <keys | BACK | TAKEN>... -> watch_owed's rc per keys on one record, interval 600, then `|<keys phoned>`;
  # BACK moves the last wake two hours back, TAKEN too with a turn's end after it
  rm -rf "$TMPROOT/hdl"; mkdir -p "$TMPROOT/hdl/.bionic/tmp"
  bash -c 'for l in root alive patrol; do . "$0/$l.sh"; done; R="$1"; f="$R/.bionic/tmp/watch-o.state"; shift
    watch_claim "$R" o $$ >/dev/null
    for x; do a=$(( $(date +%s) - 7200 ))
      case "$x" in
        BACK) sed "s/^owed_at=.*/owed_at=$a/" "$f" > "$f.n" && mv "$f.n" "$f" ;;
        TAKEN) { sed "s/^owed_at=.*/owed_at=$a/" "$f"; printf "woke=%s\n" "$a"; } > "$f.n" && mv "$f.n" "$f"
          watch_turn_end "$R" o "$(date +%s)" ;;
        *) watch_owed "$R" o $$ "$x" 600; printf %s $? ;;
      esac
    done; printf "|%s" "$(grep -c "^owed_phoned=" "$f")"' "$WP_LIB" "$TMPROOT/hdl" "$@"
}
hd_wk() { printf '%b\n' "$1" > "$TMPROOT/hd.list"; BIONIC_WATCH_KEYS=1 bash -c '. "$0/patrol.sh"; watch_wake_line "$1" | sed 1d' "$WP_LIB" "$TMPROOT/hd.list"; }
hd_owes() { awk -F'\t' '$1 == "GONE" || $1 == "NOT-LANDED" { print $1, $2, $5 }' "$RHD/.bionic/tmp/watch-$SID.owed" | paste -sd'|' -; }
hd_gone T4; hd_gone T6; wp_ask "$RHD" "$HD_P" owed_open decide:D7 "D7 · land it" "D7: reply 1 or 2"
hd_keys; HD_K1="$HD_K"
expect_regex "HD0 precondition: the pass over a gone task that waits on the open D7 wakes on it" "^bionic watch: GONE T4 - " "$WP_OUT"
expect_eq "HD0.a …and its owed act carries the question that holds it, as does the late wait of a task whose record is written" \
  "GONE T4 decide:D7|NOT-LANDED T6 decide:D7" "$(hd_owes)"
hd_gone T5; hd_keys; HD_K2="$HD_K"
wp_ask "$RHD" "$HD_P" owed_close decide:D7 ruled; hd_keys; HD_K0="$HD_K"
expect_eq "HD0.b …the question ruled, the acts carry none" "GONE T4 |GONE T5 |NOT-LANDED T6 " "$(hd_owes)"
expect_regex "HD0.c …the keys read: held by D7, then a second task held, then ruled" \
  "^decide:D7>GONE:T4 decide:D7>NOT-LANDED:T6@[0-9-]+[|]decide:D7>GONE:T4,T5 [^|]*[|]GONE:T4,T5 NOT-LANDED:T6@[0-9-]+\$" "$HD_K1|$HD_K2|$HD_K0"
HD_S="$(hd_seq "$HD_K1" BACK "$HD_K1" "$HD_K2" BACK "$HD_K2" "$HD_K0" BACK "$HD_K0")"
expect_eq "HD1 the held act wakes once" "0" "${HD_S:0:1}"
expect_eq "HD2 …two hours past its wake, no turn having taken it, it wakes nothing" "1" "${HD_S:1:1}"
expect_eq "HD3 a second task held by the same question is a changed fact: it wakes once, then nothing past its gap" "01" "${HD_S:2:2}"
expect_eq "HD4 the question ruled: the act wakes, and again past its gap, as any act" "00" "${HD_S:4:2}"
HD_F="$(hd_wk 'NOT-LANDED\tT4\tact\tc1\tdecide:D7')|$(hd_wk 'NOT-LANDED\tT4\tact\tc2\tdecide:D7')"
expect_eq "HD5 a held act whose own fact moved is a new key" "decide:D7>NOT-LANDED:T4@c1|decide:D7>NOT-LANDED:T4@c2" "$HD_F"
expect_eq "HD5.b …it wakes once more, then nothing past its gap" "0101|0" "$(hd_seq "${HD_F%|*}" BACK "${HD_F%|*}" "${HD_F#*|}" BACK "${HD_F#*|}")"
expect_eq "HD5.a a kind with one act held and one not keys unheld" "GONE:T4,T5" "$(hd_wk 'GONE\tT4\tact\t\tdecide:D7\nGONE\tT5\tact\t\t')"
expect_eq "HD6 a held act a turn took, owed past the cap, is not phoned; the same act unheld is" "01|0|01|2" \
  "$(hd_seq "$HD_K1" TAKEN "$HD_K1")|$(hd_seq "$HD_K0" TAKEN "$HD_K0")"
wp_ask "$RHD" "$HD_P" owed_open decide:D7 "D7 · land it" "D7: reply 1 or 2"; forget_digest "$RHD"; poke "$RHD" tick
expect_contains "HD7 a gone task D7 holds is the person's: the tick rests on them" "poker: ON-YOU — the run waits only on you: decide:D7" "$OUT"

finish
