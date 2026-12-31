#!/bin/bash
# tests/time-target-2.test.sh — the checks that compare seconds, each through expect_seconds with its line in
# tests/lib/clock.list. A loaded machine can pass each limit, so the file runs alone (tests/run.sh --timed); its counts are the first suite's.
#   §PAIRS    with --pairs <commit> <key>…, only those limits, each read in turn on that version and this one, and judged by the reader
#   §TIME     each key's least wall over the 11,701-line copy within its target, and a fold planted in the tick past it
#   §LONG-RUN on the speed tool's 20,000-line copy of a 96-row run each hook runs under /bin/bash inside its bar, the turn end
#             too with a channel whose send hangs, an ask of the person's unsent and agents on the roster
#   §TURN-END a turn end that reaches its duties costs in UTF-8 what it costs in C
#   §KEPT-COST a kept answer comes back at about its bytes' cost
#   §CHAIN    the chain over 1200 rows, inside two seconds
#   §PERMISSION the hook that answers a permission question, at its limits and past them, inside its bars
# FIXTURE FIDELITY: as tests/time-target.test.sh's.
# ANTI-VACUITY: the copy's length and a key count are read; the judge's planted reds are the first suite's.
# timed

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/time-target.prelude.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/notify-channel.sh"
. "$(dirname "$0")/lib/newest-bash.sh"
NEWEST_BASH="$(ht_newest_bash)"; NEWEST_BASH="${NEWEST_BASH:-false}"

# The limits that are not a table key's: `<key> <seconds>`, but for turn-end and kept-cost, whose limit is so many times what the same
# reading took the plain way. A key is the limit's name on its `timed:` line, and what --pairs asks for it by.
TT_LIMITS='long-wall 11
long-stop 7
long-stop-hang 7
long-dispatch 22
turn-end 1.125
kept-cost 3
chain 2
ask-bytes 2
ask-over 5
ask-2000 5
ask-most 10'
TT_B="$(tt_bounds "$CEILINGS" "$TARGETS")"
# tt_tell <key> <seconds> <limit> [<last|this> <pair>] -> tt_said's line: a table key may reach its limit, one of TT_LIMITS stays under it.
tt_tell() { local u=; ! printf '%s\n' "$TT_LIMITS" | grep -q "^$1 " || u='<'; tt_said "$1" "$2" "${3:+$u$3}" "${@:4}"; }
tt_lim() { printf '%s\n' "$TT_B" "$TT_LIMITS" | awk -v k="$1" 'NF == 2 && $1 == k { print $2; exit }'; }  # <key> -> its number
tt_lines() { case "$1" in long-*) echo 20000 96 ;; *) echo 11700 100 ;; esac; }  # <key> -> the lines and rows of the run it is read on
tt_copies() { local n r; read -r n r <<< "$(tt_lines "$1")"; fl_copy "$n" "${2:-}" "$r"; }  # <key> [<commit>] -> its copies' folder; 1 not built
# lr_hang <copy> -> the copy, and the snapshot each timed run starts from, gain a declared channel whose send records its
# call, hangs the 5 s notify.sh allows it and records its end, one ask of the person's not yet sent, and four agents on the roster.
LR_CALLS="$SANDBOX/hang.calls"
lr_env() { local c="$1"; shift; ( cd "$c/proj" && env -u CLAUDE_PROJECT_DIR PATH="$c/bin:$PATH" HOME="$c/home" TMPDIR="$c/tmpdir/" \
  CLAUDE_CONFIG_DIR="$c/config" CLAUDE_CODE_SESSION_ID="$LR_SID" "$@" ); }
lr_hang() {
  local c="$1" i
  LR_SID="$(ls "$c/proj/.bionic/tmp" | sed -n 's/^engaged-\(.*\)\.state$/\1/p')"
  mkdir -p "$c/bin"
  channel_on "$c/config" fixture-hang
  printf '#!/bin/bash\nprintf "call\\n" >> "%s"\n/bin/sleep 5\nprintf "end\\n" >> "%s"\nexit 28\n' "$LR_CALLS" "$LR_CALLS" > "$c/bin/curl"; chmod +x "$c/bin/curl"; : > "$LR_CALLS"
  lr_env "$c" bash -c '. payload/scripts/lib/owed.sh && owed_open --answers approved approve:hang "approval: hang" "Approve the hang?"' >/dev/null 2>&1
  { cat "$c/proj/.bionic/tmp/roster-$LR_SID.state" 2>/dev/null || roster_header
    for i in 1 2 3 4; do
      roster_row_fixture status=identified session="$LR_SID" name="w-hang-$i" agent_id="a-hang-$i" \
        deliverable=".bionic/docs/record/never-$i.md" launched_at=2026-12-01T00:00:00Z tool_use_id="toolu_hang$i"
    done; } > "$SANDBOX/roster.new" && cp "$SANDBOX/roster.new" "$c/proj/.bionic/tmp/roster-$LR_SID.state"
  rm -rf "$c/snap/tmp" "$c/snap/seal" && cp -R "$c/proj/.bionic/tmp" "$c/snap/tmp" && cp -R "$c/proj/.git/bionic-seal" "$c/snap/seal"
}
cat > "$SANDBOX/turn-end.sh" <<'TE'
. "$1/tools/speed.sh"; d="$2/plain"; t="$d/turn"; sp_shell "$d/proj/hooks/stop.sh"; TIMEFORMAT=%R
echo '{"type":"user","message":{"content":"go on"},"uuid":"u-turn"}' > "$t"
SP_IN="{transcript_path:\"$t\", hook_event_name:\"Stop\"}"; in="$(sp_input "$d" turn)"
turn() { sp_restore "$d"; { time sp_env "$d" env LANG=en_US.UTF-8 LC_ALL="$2" "$SP_SHELL" hooks/stop.sh < "$in" > /dev/null 2>&1; } 2>&1 | sed "s/^/$1=/"; }
for i in 1 2 3 4 5; do turn utf ''; turn c C; done | sort -t= -k1,1 -k2n | awk -F= '!s[$1]++'
echo "said=$(tail -1 "$(sp_log "$d")" | grep -c '|ev=stop|.*|turn=u-turn|')"
sp_restore "$d"
TE
cat > "$SANDBOX/kept.sh" <<'KC'
. "$1/proof.sh" && _proof_reader_load && proof_hold_begin && _proof_derive_ready "$2" || exit 5
trap proof_hold_end EXIT
TIMEFORMAT=%R; p="$2"; a="$3"
yes 'why=a kept line — of the size a long run keeps, 60 bytes' | head -9999 > "$a"
big() { cat "$a"; }
kept() { _proof_derive kept-state "$p" big; }
bytes() { local x; x="$(cat "$a")"; printf '%s' "$x"; }
six() { { time for i in 1 2 3 4 5 6; do "$1"; done > /dev/null; } 2>&1; }
kept > /dev/null; big() { return 3; }
kept | cmp - "$a" && echo "bytes=$(six bytes) kept=$(six kept)"
KC
cat > "$SANDBOX/chain.sh" <<'CL'
# <hooks dir> <lib dir> -> the rows' bytes, sitrep_chain's exit and answer over them, and the seconds it took
export LC_ALL=en_US.UTF-8; TIMEFORMAT=%R
. "$2/loader.sh" 2>/dev/null; export BIONIC_LIB="$2"
bionic_need units.sh units_chain || exit 9
eval "$(awk '/^sitrep_chain[(][)] [{]/ { p = 1 } p; p && /^}/ { exit }' "$1/poker/sitrep.sh")"
rows="$(awk -v tb=$'\t' 'BEGIN { for (i = 1; i <= 1200; i++) printf "R%d%stitle of row %d, long enough to read like a plan row%sbuild%sx%simplementor%s-%s10%sREQ-1%slib/a.sh%spending%s-%s-\n", i, tb, i, tb, tb, tb, tb, tb, tb, tb, tb, tb, tb }')"
{ time { out="$(sitrep_chain p "$rows" "" "$(printf 'R1\tR2\nR2\tR3\nR3\tR4')")"; rc=$?; } 2>/dev/null; } 2> "$3"
printf '%s|%s|%s\n' "$([ "${#rows}" -ge 64000 ] && echo long)" "$rc" "$out"
CL
cat > "$SANDBOX/ask.sh" <<'PA'
# <scripts dir> <copies> <command> -> the hook's answer and the seconds it took, asked in the record folder, where the lead may delete
. "$1/tools/speed.sh"; d="$2/plain"; sp_restore "$d"; sp_shell "$d/proj/hooks/permission-answer.sh"; TIMEFORMAT=%R
SP_IN="{cwd:(\$cwd + \"/$SP_REC_REL\"), hook_event_name:\"PermissionRequest\", permission_mode:\"bypassPermissions\", tool_name:\"Bash\", tool_input:{command:$(jq -n --arg c "$3" '$c')}}"
in="$(sp_input "$d" ask)"
s="$( { time sp_env "$d" env LANG=en_US.UTF-8 LC_ALL= "$SP_SHELL" hooks/permission-answer.sh < "$in" > "$d/ask.out" 2>/dev/null; } 2>&1 )"
echo "answer=$(jq -r .hookSpecificOutput.decision.behavior "$d/ask.out") s=$s"
PA
# added.sh time …: the tool's `time`, and each try's change to the copy's log, read before it is put back.
cat > "$SANDBOX/added.sh" <<'AD'
. "$BIONIC_SCRIPTS_DIR/tools/speed.sh"; shift
eval "$(declare -f sp_restore | sed '1s/sp_restore/sp_put_back/')"
sp_restore() {
  [ ! -f "$0.was" ] || diff "$0.was" "$(sp_log "$1")" | awk -F'|' '/^[<>]/ { printf "%s|%s%s;", $1, $2, ($2 == "ev=begin" ? "|" $3 : "") } END { print "" }' >> "$0.out"
  sp_put_back "$1" && cp "$(sp_log "$1")" "$0.was"
}
sp_time "$@"
AD
PA_MAX="$(sed -n 's/^PA_EFFECTS_MAX=\([0-9][0-9]*\)$/\1/p' "$BIONIC_HOOKS_DIR/permission-answer.sh")"
pa_rm() { awk -v n="$1" 'BEGIN { s = "rm -f"; for (i = 1; i <= n; i++) s = s " f" i; printf "%s", s }'; }
# tt_read <key> <copies> -> one quiet run of what the key limits, on the copies of either version: TT_S its seconds, TT_M its limit,
# TT_R what it printed. The instrument, and the size of each question asked, are this version's for both.
tt_read() {
  local p="$2/plain/proj" c
  TT_M="$(tt_lim "$1")"
  case "$1" in
    turn-end) TT_R="$(bash "$SPT" watch "$NEWEST_BASH" "$SANDBOX/turn-end.sh" "$BIONIC_SCRIPTS_DIR" "$2" 2>/dev/null)" ;;
    kept-cost) TT_R="$(cd "$p" && LANG=en_US.UTF-8 LC_ALL= TMPDIR="$SANDBOX" bash "$SPT" watch /bin/bash "$SANDBOX/kept.sh" "$p/payload/scripts/lib" "$p/$BT_PLAN" "$SANDBOX/ans" 2>/dev/null)" ;;
    chain) rm -f "$SANDBOX/chain.s"; TT_R="$(bash "$SPT" watch "$NEWEST_BASH" "$SANDBOX/chain.sh" "$p/hooks" "$p/payload/scripts/lib" "$SANDBOX/chain.s")" ;;
    ask-*)
      case "$1" in
        ask-bytes) c="$(awk 'BEGIN { for (i = 0; i < 4000; i++) printf "echo %05d \342\200\224 | cat\n", i }')" ;;
        ask-over) c="$(pa_rm "$((PA_MAX + 1))")" ;; ask-2000) c="$(pa_rm 2000)" ;; ask-most) c="$(pa_rm "$PA_MAX")" ;;
      esac
      TT_R="$(bash "$SPT" watch "$NEWEST_BASH" "$SANDBOX/ask.sh" "$BIONIC_SCRIPTS_DIR" "$2" "$c" 2>/dev/null)" ;;
    *) c="${1#long-}"; TT_R="$(SPEED_DIR="$2" bash "$SPT" time "${c%-hang}" 1 2>/dev/null < /dev/null)" ;;
  esac
  tt_quiet "$TT_R"
  case "$1" in
    turn-end) TT_R="$(xargs <<< "$TT_R")"; TT_S="$(tt_kv utf "$TT_R")"; c=c ;;
    kept-cost) TT_S="$(tt_kv kept "$TT_R")"; c=bytes ;;
    chain) TT_S="$(cat "$SANDBOX/chain.s" 2>/dev/null)"; return ;;
    ask-*) TT_S="$(tt_kv s "$TT_R")"; return ;;
    *) TT_S="$(tt_kv least "$TT_R")"; return ;;
  esac
  TT_M="$(awk -v c="$(tt_kv "$c" "$TT_R")" -v m="$TT_M" 'BEGIN { print c * m }')"
}

# The fold t2 plants. One whole fold costs the tick about half a second here, inside the margin a target keeps; twenty pass it. Made on
# either path, for `finish` wants each anchor run.
TT_PLANT='    bionic_need reader.sh reader_facts && for _tt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do reader_facts "$POKER_RUN_PLAN" >/dev/null; done'
anchor insert hooks/poker/tick.sh '    [ -z "$LT_REC" ] || { bionic_need line.sh line_held && bionic_need reader.sh reader_kept_read; }' "$TT_PLANT" "$SANDBOX/tick.sh"

# Asked for pairs, the file reads the limits named and judges none: its reader does, over both versions' readings.
if [ "${1:-}" = --pairs ]; then
  section "PAIRS — each limit asked for, read in turn on the copies of $2 and of this version"
  # fails-when: a key names no limit; a reading gives no seconds, so fewer than the pairs' own stand.
  TT_LAST="$2"; shift 2; TT_KEYS="$(printf '%s\n' "$TT_B" "$TT_LIMITS" | awk 'NF == 2 { print $1 }')"
  expect_eq "P meta: every key asked for names a limit" "" "$(printf '%s\n' "$@" | grep -vxF "$TT_KEYS" | paste -sd' ' -)"
  [ "$FAIL" -eq 0 ] || finish
  . "$SPT"
  tt_pair() { local d="$TT_NEW"; [ "$2" = this ] || d="$TT_OLD"; tt_read "$1" "$d"; tt_tell "$1" "$TT_S" "$TT_M" "$2" "$3"; [ -z "$TT_S" ] || TT_GOT=$((TT_GOT + 1)); }
  # In the file's own order: the hang is set up on the turn end's copies, so what is read on them before it is read first.
  for k in $(printf '%s\n' "$TT_KEYS" | grep -xF "$(printf '%s\n' "$@")"); do
    # Each version is read on copies of its own or not at all: where one was not built, the file ends before a reading.
    for v in "$TT_LAST" ""; do tt_copies "$k" "$v" > /dev/null \
      || { no "P-$k the copies of ${v:-this version} were built" "$(fl_why "$(tt_lines "$k" | cut -d' ' -f1)")"; finish; }; done
    TT_OLD="$(tt_copies "$k" "$TT_LAST")"; TT_NEW="$(tt_copies "$k")"; TT_GOT=0
    [ "$k" != long-stop-hang ] || { lr_hang "$TT_OLD/plain"; lr_hang "$TT_NEW/plain"; }
    sp_pairs tt_pair "$k"
    expect_eq "P-$k each version gave its seconds in every pair" "$((SP_PAIRS * 2))" "$TT_GOT"
  done
  finish
fi

FL="$(tt_copies tick)"

section "TIME — each timed command over the 11,701-line log within its bound"
# fails-when: a key's least wall passes its target (T-<key>); a key goes untimed (T meta); the log folded whole on the tick's path
# goes uncaught, as when the reading is another command's or another field than least= (t2, planted).
# tt_time <key> <bound> -> its median line. The least is the figure, as load slows a run and never speeds it, so the runs stop
# at the first within <bound>.
tt_time() { SPEED_DIR="$FL" SPEED_WITHIN="$2" bash "$SPT" time "$1" "${TT_RUNS:-5}" 2>/dev/null < /dev/null | sed -n -e '/^median /{p;q;}' -e '/^not measured: /{p;q;}'; }
TT_N="$(awk 'END { print NR }' "$(run_log "$FL/plain/proj/$BT_PLAN")" 2>/dev/null)"
expect_true "T fixture: the timed copy's log holds 11,701 lines (${TT_N:-none: $(fl_why 11700)})" test "${TT_N:-0}" -ge 11701
n=0
while read -r k t; do
  case "$k" in *:) continue ;; esac
  n=$((n + 1))
  TT_L="$(tt_time "$k" "$t")"; tt_quiet "$TT_L"; tt_tell "$k" "$(tt_kv least "$TT_L")" "$t"
  expect_seconds "T-$k its least run within its target" "$(tt_kv least "$TT_L")" "at most" "$t"
done <<< "$TT_B"
expect_eq "T meta: every key of the table is timed, 19 or more" "$(fl_keys "$CEILINGS" | grep -c .) yes" "$n $([ "$n" -ge 19 ] && echo yes)"
TT_P="$FL/plain/proj"; TT_C="$(tt_clean "$TT_P")"; t="$(printf '%s\n' "$TT_B" | awk '$1 == "tick" { print $2 }')"
cat "$SANDBOX/tick.sh" > "$TT_P/hooks/poker/tick.sh"; n="$(grep -cF "$TT_PLANT" "$TT_P/hooks/poker/tick.sh")"
TT_L="$(tt_time tick "$t")"; tt_quiet "$TT_L"; TT_PW="$(tt_kv least "$TT_L")"; git -C "$TT_P" checkout -q -- .
expect_eq "t2 meta: the copy clean before the plant, planted once, clean after" "clean 1 clean" "$TT_C $n $(tt_clean "$TT_P")"
# No `timed:` line for it: a reading past its target here is what the check wants, not a limit missed.
expect_seconds "(t2) a fold planted in the tick is caught: its least run past its target" "$TT_PW" over "$t"

section "LONG-RUN — on the speed tool's 20,000-line copy each hook runs under /bin/bash inside its bar"
# fails-when: the wall reads the log whole, or the fold keeps every stop line.
LR="$(tt_copies long-wall)" || no "LONG meta: the copy is built" "$(fl_why 20000)"
lr_kv() { printf '%s\n' "$2" | sed -n "s/.* $1=\\([^ ]*\\).*/\\1/p" | xargs; }
lr_run() {  # <command> [<label>]
  local t="${2:-$1}" m; m="$(tt_lim "long-$t")"
  LR_O="$(SPEED_DIR="$LR" "$NEWEST_BASH" "$SPT" time "$1" 3 2>/dev/null)"; tt_quiet "$LR_O"; tt_tell "long-$t" "$(lr_kv median "$LR_O")" "$m"
  expect_eq "LONG $t: three runs, each under /bin/bash" "/bin/bash /bin/bash /bin/bash" "$(lr_kv shell "$LR_O")"
  expect_seconds "LONG $t: the median of the three" "$(lr_kv median "$LR_O")" under "$m"
}
lr_unsent() { lr_env "$1" bash -c '. payload/scripts/lib/owed.sh && owed_unsent' 2>/dev/null; }
lr_run wall
expect_eq "LONG-RUN the probe commit is judged and refused each run" "2 2 2" "$(lr_kv rc "$LR_O")"
LR_E="$(cat "$LR"/plain/out/wall-[123].err)"
expect_eq "LONG-RUN …the refusal names the missing fact each time" 3 "$(printf '%s\n' "$LR_E" | /usr/bin/grep -c 'a fact this step owes is missing')"
expect_absent "LONG-RUN …and not the time" "ran out of time" "$LR_E"
SPT="$SANDBOX/added.sh" lr_run stop
expect_eq "L-STOP the turn end exits 0 each run" "0 0 0" "$(lr_kv rc "$LR_O")"
expect_regex "L-STOP the log's sum is read before each run" '^[0-9]+:[0-9]+ [0-9]+:[0-9]+ [0-9]+:[0-9]+$' "$(lr_kv log-before "$LR_O")"
expect_eq "L-STOP …and no line is added but the turn's own begin and stop, in that order, by each run" "yes > run/v1|ev=begin|what=stop;> run/v1|ev=stop;" \
  "$([ "$(/usr/bin/grep -c '' "$SANDBOX/added.sh.out")" -ge 3 ] && echo yes) $(sort -u "$SANDBOX/added.sh.out")"
# fails-when: the turn end sends the person's asks again, so a send that hangs spends its 5 s inside the turn end's bar.
lr_hang "$LR/plain"
expect_eq "L-HANG meta: the copy holds the person's ask unsent, the one the turn end once sent" "approve:hang" "$(lr_unsent "$LR/plain")"
expect_eq "L-HANG meta: …and four agents on its roster" 4 "$(/usr/bin/grep -c '|name=w-hang-' "$LR/plain/proj/.bionic/tmp/roster-$LR_SID.state")"
lr_run stop stop-hang
expect_eq "L-HANG the turn end with a hanging channel exits 0 each run" "0 0 0" "$(lr_kv rc "$LR_O")"
expect_eq "L-HANG …and never calls the channel" 0 "$(/usr/bin/grep -c . "$LR_CALLS")"
lr_env "$LR/plain" bash -c '. payload/scripts/lib/owed.sh && owed_send' >/dev/null 2>&1
expect_eq "L-HANG beside it, the one sender on the same copy calls the channel once, and waits out its hang" "call end" "$(xargs < "$LR_CALLS")"
lr_run dispatch
expect_eq "L-DISPATCH the wall admits each launch, printing nothing" "0 0 0|0 0 0" "$(lr_kv rc "$LR_O")|$(lr_kv out-bytes "$LR_O")"
expect_eq "L-DISPATCH …and each launch wrote to the log" 3 "$(printf '%s\n' "$LR_O" | awk '/^label=/ { for (i = 1; i <= NF; i++) { sub(/^log-before=/, "B", $i); sub(/^log-after=/, "A", $i) } for (i = 1; i <= NF; i++) { if ($i ~ /^B/) b = substr($i, 2); if ($i ~ /^A/) a = substr($i, 2) } n += (a != b) } END { print n + 0 }')"

section "TURN-END — a turn end that reaches its duties costs in a UTF-8 locale what it costs in the C one"
# fails-when: lib/stop.sh `stop_fill_ledger` judges in the caller's locale, where bash 3.2 and awk walk the run's facts a
# character at a time, a quarter more (E1); or it leaves before its duties, as the tool's `stop` payload, which names no
# transcript, does (E1 meta). Runs taken in turn, so load slows both.
tt_read turn-end "$FL"; tt_tell turn-end "$TT_S" "$TT_M"
expect_eq "E1 meta: the turn end reached its duties" 1 "$(tt_kv said "$TT_R")"
expect_seconds "E1 UTF-8 costs under an eighth more than C" "$TT_S" under "$TT_M"

section "KEPT-COST — a kept answer comes back at about its bytes' cost"
# fails-when: lib/proof.sh `_proof_derive_got` reads with `read -d ''`, five times the bytes' cost under bash 3.2 (KC-2).
tt_read kept-cost "$FL"; tt_tell kept-cost "$TT_S" "$TT_M"
expect_seconds "KC-2 six reads of a kept answer cost under three by cat" "$TT_S" under "$TT_M"

section "CHAIN — sitrep_chain reads 1200 rows, past 64,000 bytes, in under two seconds"
# fails-when: the rows' line count is a pattern substitution over them, which bash runs in time that grows with the square of
# the bytes, so the call over 130 KB of rows takes seconds (CL-2).
tt_read chain "$FL"; tt_tell chain "$TT_S" "$TT_M"
expect_eq "CL-1 the rows pass 64,000 bytes, and give the chain R1 to R4, 40 min, the sizes they carry" "long|0|chain	R1,R2,R3,R4	40" "$TT_R"
expect_seconds "CL-2 the call over the rows" "$TT_S" under "$TT_M"

section "PERMISSION — the hook that answers a permission question denies a command past its limits, and reads one at them, inside its bars"
# fails-when: the hook flattens a multibyte command whole before it cuts it, quadratic under bash 3.2 (A16.3); or it reads every
# target of a command past PA_EFFECTS_MAX before it denies it (A20.3, A20.4), or takes past its registration at the number (A20.6).
pa_ask() { tt_read "$1" "$FL"; tt_tell "$1" "$TT_S" "$TT_M"; PA_A="$PA_A $(tt_kv answer "$TT_R")"; }; PA_A=""
pa_ask ask-bytes
expect_seconds "A16.3 a 70 KB command is denied" "$TT_S" under "$TT_M"
pa_ask ask-over
expect_seconds "A20.3 one target past the number is denied" "$TT_S" under "$TT_M"
pa_ask ask-2000
expect_seconds "A20.4 a 2000-operand rm is denied" "$TT_S" under "$TT_M"
pa_ask ask-most
expect_seconds "A20.6 the number of targets, all read, is answered inside the registration" "$TT_S" under "$TT_M"
expect_eq "A20 meta: the three past a limit were denied, and the one at it was read" " deny deny deny allow" "$PA_A"

finish
