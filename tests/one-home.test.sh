#!/bin/bash
# tests/one-home.test.sh — each concept that once had two or three copies has one home, and its former sites call it.
# Usage: bash tests/one-home.test.sh
#
# §ONE-HOME reads the source text of hooks/ and payload/scripts/, comment lines dropped, for six concepts: the key
# states (lib/keys.sh), the slow-suite and standing-red sentences (lib/line.sh), the read of a log's lines by kind, the
# run a verdict counts as, the discard rule and a ruling's first values (lib/reader.sh). For each, the concept's own
# spelling is found once, in its home, and each former site names the home's function.
# §CLAUDE-HOME holds the one pair kept on purpose, lib/roots.sh `claude_home` and payload/scripts/remove.sh
# `_rm_claude_home` (the remover runs with the plugin gone), to one path over three environments, and shows
# payload/scripts/one-reader-check.sh refusing a third spelling while admitting the remover's.
# §VERSION holds the manifest's version to one reader, lib/roots.sh `plugin_version`.
#
# ANTI-VACUITY (rule "Anti-vacuity"): every site count reads real source and names the file it found, so a count of one
# is a positive finding of the home; the check's refusal of a planted third spelling stands beside its admission of the
# remover's copy in a tree of the same shape.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="$BIONIC_SCRIPTS_DIR"
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/one-home-test.XXXXXX")" && pwd -P)" || exit 1
trap 'rm -rf "$SANDBOX"' EXIT

# oh_sites <fixed text> -> `<file>:<line>` of each code line of hooks/ and payload/scripts/ holding it, comments dropped
oh_sites() {
  ( cd "$REPO" && /usr/bin/grep -rnF -- "$1" hooks payload/scripts ) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1,2
}
# oh_where <fixed text> -> `<n> <files>`: how many code lines hold it, and the files they sit in
oh_where() {
  local s; s="$(oh_sites "$1")"
  printf '%s %s' "$(printf '%s' "$s" | /usr/bin/grep -c .)" "$(printf '%s\n' "$s" | cut -d: -f1 | /usr/bin/grep . | LC_ALL=C sort -u | paste -sd, -)"
}
# oh_calls <fixed text> <file>... -> `yes` per file whose code names it, else `no`, space-joined
oh_calls() {
  local t="$1" f out=""; shift
  for f in "$@"; do
    if oh_sites "$t" | /usr/bin/grep -q "^$f:"; then out="$out yes"; else out="$out no"; fi
  done
  printf '%s' "${out# }"
}

section "§ONE-HOME: each concept is spelled once, in its home, and its former sites call the home (AC-27.1)"
# fails-when: a former site keeps its own copy (the tick prints its own slow-suite sentence, the report its own run
# rule, the roster its own ruling fold), or the home's function is missing.
expect_eq "(h1) the key states are listed once, in keys.sh" "1 payload/scripts/lib/keys.sh" "$(oh_where 'open|delivered|abandoned)')"
expect_eq "(h1) …and keys_read, keys_write and keys_mend each ask keys_state_ok" "3" \
  "$(oh_sites 'keys_state_ok "' | /usr/bin/grep -c '^payload/scripts/lib/keys.sh:')"
expect_eq "(h2) the slow-suite sentence is spelled once, in line.sh" "1 payload/scripts/lib/line.sh" "$(oh_where 'at its last landing')"
expect_eq "(h2) the standing-red sentence is spelled once, in line.sh" "1 payload/scripts/lib/line.sh" \
  "$(oh_where 'its failing lines fail at the accepted head too')"
expect_eq "(h2) …and the tick, the card and the sitrep say both through line_open_said" "yes yes yes" \
  "$(oh_calls 'line_open_said ' hooks/poker/tick.sh payload/scripts/card.sh hooks/poker/sitrep.sh)"
expect_eq "(h3) the filter of a log's lines by kind is one program, in reader.sh" "1 payload/scripts/lib/reader.sh" "$(oh_where '_READER_KIND_AWK=')"
expect_eq "(h3) …the log question, the kept fold and the by-kind read use it; line.sh reads through reader_kinds" "3|yes" \
  "$(oh_sites '$_READER_KIND_AWK' | /usr/bin/grep -c '^payload/scripts/lib/reader.sh:')|$(oh_calls 'reader_kinds ' payload/scripts/lib/line.sh)"
expect_eq "(h3) …and of the two libraries, only reader.sh asks for the held command's copy" "payload/scripts/lib/reader.sh" \
  "$(oh_sites '_proof_lines_at "' | cut -d: -f1 | /usr/bin/grep -E '^payload/scripts/lib/(line|reader)[.]sh$' | LC_ALL=C sort -u | paste -sd, -)"
expect_eq "(h4) the results a run gives are listed once, in reader.sh" "1 payload/scripts/lib/reader.sh" "$(oh_where 'green|red|none|discarded|absent')"
expect_eq "(h4) …and the kept fold and the landing report ask run_judged" "yes yes" \
  "$(oh_calls 'run_judged(' payload/scripts/lib/reader.sh hooks/poker/line.sh)"
expect_eq "(h5) the discard rule is one predicate, in reader.sh" "1 payload/scripts/lib/reader.sh" "$(oh_where 'function run_killed(')"
expect_eq "(h5) …and the facts and the slow-suite reader ask it" "yes yes" \
  "$(oh_calls 'run_killed(' payload/scripts/lib/reader.sh payload/scripts/lib/line.sh)"
expect_eq "(h5) …and of the two libraries, only the predicate compares a result to discarded" "$(oh_sites 'function run_killed(')" \
  "$( (cd "$REPO" && /usr/bin/grep -nE '[!=]= "discarded"' payload/scripts/lib/line.sh payload/scripts/lib/reader.sh) | cut -d: -f1,2 | paste -sd, -)"
expect_eq "(h6) a ruling's first values are kept by one function, in reader.sh" "1 payload/scripts/lib/reader.sh" "$(oh_where 'function first_add(')"
expect_eq "(h6) …the fill and the kept fold call it, and the roster asks the reader's records" "2|yes" \
  "$(oh_sites 'first_add(X, 3)' | /usr/bin/grep -c '^payload/scripts/lib/reader.sh:')|$(oh_calls 'reader_filter "$log" ruling both' payload/scripts/lib/roster.sh)"

section "§CLAUDE-HOME: the kept pair names one path in three environments, and a third spelling is refused (AC-27.1)"
# fails-when: remove.sh's copy and claude_home part over any of the three environments, or the copy check admits a
# third spelling of the chain.
eval "$(/usr/bin/grep -E '^_rm_claude_home\(\)' "$REPO/payload/scripts/remove.sh")"
oh_pair() {  # <BIONIC_CLAUDE_HOME> <CLAUDE_CONFIG_DIR> -> `<roots> <remove>` under HOME=/h
  local a="$1" b="$2"
  ( unset BIONIC_CLAUDE_HOME CLAUDE_CONFIG_DIR; [ -z "$a" ] || export BIONIC_CLAUDE_HOME="$a"; [ -z "$b" ] || export CLAUDE_CONFIG_DIR="$b"
    export HOME=/h; . "$REPO/payload/scripts/lib/roots.sh" && printf '%s %s' "$(claude_home)" "$(_rm_claude_home)" )
}
expect_eq "(c1) the bionic override wins in both" "/b /b" "$(oh_pair /b /c)"
expect_eq "(c1) …the CLI's config directory next" "/c /c" "$(oh_pair '' /c)"
expect_eq "(c1) …the home's .claude last" "/h/.claude /h/.claude" "$(oh_pair '' '')"

ORK="$REPO/payload/scripts/one-reader-check.sh"
oh_tree() {  # <name> <file> <line> -> a judged tree holding the log library and that one line in that file
  local t="$SANDBOX/$1"
  mkdir -p "$t/hooks" "$t/payload/scripts/lib" "$(dirname "$t/$2")"
  cp "$REPO/payload/scripts/lib/log.sh" "$t/payload/scripts/lib/log.sh"; printf '%s\n' "$3" > "$t/$2"
  printf '%s' "$t"
}
oh_check() { OH_OUT="$(bash "$ORK" "$1" 2>"$1.err")"; OH_RC=$?; OH_ERR="$(cat "$1.err")"; }
OH_LINE='_x() { echo "${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}"; }'
T="$(oh_tree kept payload/scripts/remove.sh "${OH_LINE/_x/_rm_claude_home}")"; oh_check "$T"
expect_eq "(c2-pre) the remover's kept copy is admitted: no home is counted" "homes=0" "$(printf '%s\n' "$OH_OUT" | /usr/bin/grep '^homes=')"
T="$(oh_tree third hooks/probe.sh "$OH_LINE")"; oh_check "$T"
expect_eq "(c2) a third spelling is counted and refused (exit 1)" "1|homes=1" "$OH_RC|$(printf '%s\n' "$OH_OUT" | /usr/bin/grep '^homes=')"
expect_contains "(c2) …by its site, naming the home" "home hooks/probe.sh:1" "$OH_ERR"
expect_eq "(c3) the tree spells the chain in claude_home and the remover alone" "2 payload/scripts/lib/roots.sh,payload/scripts/remove.sh" \
  "$(oh_where 'BIONIC_CLAUDE_HOME:-')"

section "§VERSION: the manifest's version has one reader (AC-27.1)"
# fails-when: the detect library or the close-out script reads the manifest's version itself.
expect_eq "(v1) of the three that read the plugin's manifest, only roots.sh parses its version field" "payload/scripts/lib/roots.sh" \
  "$(oh_sites '"version"[[:space:]]*:' | cut -d: -f1 | /usr/bin/grep -E '^payload/scripts/(lib/roots|lib/detect|close-out)[.]sh$' | LC_ALL=C sort -u | paste -sd, -)"
expect_eq "(v1) …and the detect library and close-out call plugin_version" "yes yes" \
  "$(oh_calls 'plugin_version' payload/scripts/lib/detect.sh payload/scripts/close-out.sh)"
V="$(mkdir -p "$SANDBOX/pv/.claude-plugin" && printf '{\n  "name": "x",\n  "version": "9.8.7"\n}\n' > "$SANDBOX/pv/.claude-plugin/plugin.json" \
  && ( . "$REPO/payload/scripts/lib/roots.sh" && printf '%s %s' "$(plugin_version "$SANDBOX/pv")" "$(plugin_version "$SANDBOX/none")" ))"
expect_eq "(v2) plugin_version reads a named root's manifest, and says unknown with none" "9.8.7 unknown" "$V"

section "§ONE-JOB: each repeated job of the poker is worked out once, and a planted second copy is named"
# fails-when: a verb of the poker words its own refusal for a record it could not read or write or a library it could
# not load, or makes its own test of an open run, instead of calling the one helper in hooks/session-poker.sh; or a
# second copy planted in a part is not found by its site.
OH_POKER="hooks/session-poker.sh hooks/poker/line.sh hooks/poker/plan.sh hooks/poker/proof.sh hooks/poker/roster.sh hooks/poker/sitrep.sh hooks/poker/tick.sh"
# oh_job_sites <root> <ERE> [<files>] -> `<file>:<line>` of each code line of the files (the poker's) under <root> matching it
oh_job_sites() {
  # shellcheck disable=SC2086 # the file list splits on its spaces: each is one relative path, no space in it
  ( cd "$1" && /usr/bin/grep -nE -- "$2" ${3:-$OH_POKER} ) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1,2
}
# oh_job <ERE> [<files>] -> `<n> <files>` over the source tree, as oh_where counts
oh_job() {
  local s; s="$(oh_job_sites "$REPO" "$1" "${2:-}")"
  printf '%s %s' "$(printf '%s' "$s" | /usr/bin/grep -c .)" "$(printf '%s\n' "$s" | cut -d: -f1 | /usr/bin/grep . | LC_ALL=C sort -u | paste -sd, -)"
}
# A refusal opens on `REFUSED —` or `<verb> refused —`; a WARN line refuses nothing and is not one of these jobs.
OH_REFUSAL='die "(REFUSED|[a-z-]+ refused) — [^"]*'
# The one refusal of each says its sentence through lib/loader.sh, so the call is its site.
OH_UNREAD="$OH_REFUSAL(could not|cannot) be (read|opened)|die \"REFUSED — [$][(]bionic_unread "
OH_UNWRITTEN="$OH_REFUSAL((could not|cannot) (be written|be appended|be made|take|write)|took no|no (temporary|scratch))|die \"REFUSED — [$][(]bionic_unwritten "
OH_UNLOADED="$OH_REFUSAL(cannot be loaded|could not be loaded|did not load)|die \"REFUSED — [$][(]bionic_unloaded "
OH_NO_RUN="$OH_REFUSAL(no open run|bound to no open run)"
expect_eq "(j1) a record that could not be read is refused in one line, in session-poker.sh" "1 hooks/session-poker.sh" "$(oh_job "$OH_UNREAD")"
expect_eq "(j2) a record that could not be written is refused in one line, in session-poker.sh" "1 hooks/session-poker.sh" "$(oh_job "$OH_UNWRITTEN")"
expect_eq "(j3) a library that could not be loaded is refused in one line, in session-poker.sh" "1 hooks/session-poker.sh" "$(oh_job "$OH_UNLOADED")"
expect_eq "(j4) a session with no open run is refused in one line, in session-poker.sh" "1 hooks/session-poker.sh" "$(oh_job "$OH_NO_RUN")"
expect_eq "(j4) …and the open run is tested in one function, which the parts call" "1 hooks/session-poker.sh" \
  "$(oh_job 'POKER_RUN_OPEN:-}" (=|!=) yes')"
# The calls, counted per part: a count of each helper's callers in each part, so a site that drops its call is seen.
oh_job_calls() {  # <function> -> `<file>=<n>` for each of the parts holding a call of it, space-joined
  local f n out=""
  for f in $OH_POKER; do
    n="$(oh_job_sites "$REPO" "(^|[^_a-z])$1( |;|\$)" | /usr/bin/grep -c "^$f:")"
    [ "$n" -eq 0 ] || out="$out ${f##*/}=$n"
  done
  printf '%s' "${out# }"
}
OH_CALLS="$(oh_job_calls poker_unread)"
expect_regex "(j5) the parts that read the run's records call poker_unread" 'line[.]sh=[1-9].*plan[.]sh=[1-9].*proof[.]sh=[1-9].*sitrep[.]sh=[1-9]' "$OH_CALLS"
OH_CALLS="$(oh_job_calls poker_unwritten)"
expect_regex "(j5) …the parts that write them call poker_unwritten" 'line[.]sh=[1-9].*plan[.]sh=[1-9].*proof[.]sh=[1-9].*roster[.]sh=[1-9].*sitrep[.]sh=[1-9]' "$OH_CALLS"
OH_CALLS="$(oh_job_calls poker_need)"
expect_regex "(j5) …the parts that load a library call poker_need" 'line[.]sh=[1-9].*plan[.]sh=[1-9].*proof[.]sh=[1-9].*sitrep[.]sh=[1-9]' "$OH_CALLS"
OH_CALLS="$(oh_job_calls poker_needs_open_run)"
expect_regex "(j5) …and the verbs that write to the open run call poker_needs_open_run" 'line[.]sh=[1-9].*proof[.]sh=[1-9]' "$OH_CALLS"

# A second copy planted in a part's copy is found, and named by its file and line.
OH_T="$SANDBOX/job"; mkdir -p "$OH_T/hooks/poker"
for f in $OH_POKER; do cp "$REPO/$f" "$OH_T/$f"; done
printf '%s\n' 'oh_plant() { die "REFUSED — the roster could not be read; nothing was written."; exit 2; }' >> "$OH_T/hooks/poker/tick.sh"
OH_PLANT="hooks/poker/tick.sh:$(/usr/bin/grep -c '' "$OH_T/hooks/poker/tick.sh")"
expect_eq "(j6-pre) the copied parts hold the one home, as the source does" "$(oh_job_sites "$REPO" "$OH_UNREAD")" \
  "$(oh_job_sites "$OH_T" "$OH_UNREAD" | /usr/bin/grep -v "^hooks/poker/tick.sh:")"
expect_contains "(j6) a planted second copy of the failed read is found by its site" "$OH_PLANT" "$(oh_job_sites "$OH_T" "$OH_UNREAD")"

section "§ONE-JOB-LIB: the libraries and scripts say a failed read, a failed write and an unloaded library in one place"
# fails-when: a library or script words its own failed read, failed write or unloaded library instead of calling
# lib/loader.sh's sentence, the poker's helpers word their own, or a planted copy is not found by its site.
OH_LIBS="payload/scripts/lib/loader.sh payload/scripts/lib/line.sh payload/scripts/lib/proof.sh payload/scripts/lib/said.sh payload/scripts/lib/worktree.sh payload/scripts/lib/reader.sh payload/scripts/lib/time.sh payload/scripts/lib/walls.sh payload/scripts/lib/units.sh payload/scripts/card.sh payload/scripts/close-out.sh payload/scripts/spawn-worktree.sh hooks/poker/judge.sh hooks/preflight-probe.sh"
OH_L_UNREAD='(could not|cannot) be read'
OH_L_UNWRITTEN='(could not|cannot) be (written|appended)'
OH_L_UNLOADED='(could not|cannot) be loaded|(did|do) not load'
expect_eq "(l1) a failed read is worded once, in loader.sh" "1 payload/scripts/lib/loader.sh" "$(oh_job "$OH_L_UNREAD" "$OH_LIBS")"
expect_eq "(l2) a failed write is worded once, in loader.sh" "1 payload/scripts/lib/loader.sh" "$(oh_job "$OH_L_UNWRITTEN" "$OH_LIBS")"
expect_eq "(l3) an unloaded library is worded once, in loader.sh" "1 payload/scripts/lib/loader.sh" "$(oh_job "$OH_L_UNLOADED" "$OH_LIBS")"
expect_eq "(l4) the poker's helpers say them through loader.sh" "1 1 1" \
  "$(for f in bionic_unread bionic_unwritten bionic_unloaded; do oh_job_sites "$REPO" "[$][(]$f " hooks/session-poker.sh | /usr/bin/grep -c .; done | paste -sd' ' -)"
OH_SAID="$(bash -c '. "$1/payload/scripts/lib/loader.sh"; BIONIC_LIB=/x/lib; printf "%s|%s|%s" "$(bionic_unread "the log")" "$(bionic_unwritten "the log")" "$(bionic_unloaded lib/a.sh)"' _ "$REPO")"
expect_eq "(l5) each sentence names what failed, and an unloaded library where it was looked for and the fix" \
  "the log could not be read|the log could not be written|lib/a.sh could not be loaded from /x/lib; reinstall the plugin (claude plugin install bionic@bionic)" "$OH_SAID"
OH_T="$SANDBOX/job-lib"; mkdir -p "$OH_T/hooks/poker" "$OH_T/payload/scripts/lib"
for f in $OH_LIBS; do cp "$REPO/$f" "$OH_T/$f"; done
printf '%s\n' 'oh_plant() { _co_refuse "the run'"'"'s log could not be written"; }' >> "$OH_T/payload/scripts/close-out.sh"
OH_PLANT="payload/scripts/close-out.sh:$(/usr/bin/grep -c '' "$OH_T/payload/scripts/close-out.sh")"
expect_eq "(l6-pre) the copied files hold the one home, as the source does" "$(oh_job_sites "$REPO" "$OH_L_UNWRITTEN" "$OH_LIBS")" \
  "$(oh_job_sites "$OH_T" "$OH_L_UNWRITTEN" "$OH_LIBS" | /usr/bin/grep -v "^payload/scripts/close-out.sh:")"
expect_contains "(l6) a planted second copy of the failed write is found by its site" "$OH_PLANT" "$(oh_job_sites "$OH_T" "$OH_L_UNWRITTEN" "$OH_LIBS")"

section "§ONE-JOB-FACT: the person's name, the time now, a named log's events and the unplanned budget each have one function"
# fails-when: a second reader of git's user name, of the machine's clock, of a named log by path or of unplanned-runs
# as a whole number is found, or the one function answers wrongly.
OH_ALL="$OH_POKER $OH_LIBS hooks/stop-orders.sh hooks/session-sweeper.sh"
expect_eq "(f1) git's user name is read once, in said.sh" "1 payload/scripts/lib/said.sh" "$(oh_job 'git .*config user[.]name 2>' "$OH_ALL")"
expect_regex "(f1) …and the readers call person_name" 'line[.]sh=[1-9].*plan[.]sh=[1-9].*proof[.]sh=[1-9].*sitrep[.]sh=[1-9]' "$(oh_job_calls person_name)"
expect_eq "(f1) …lib/line.sh among them" "yes" "$(oh_calls 'person_name ' payload/scripts/lib/line.sh)"
OH_G="$SANDBOX/who"; git init -q "$OH_G" 2>/dev/null
# The suite's own identity is set in git's environment, over any config file: each read here sets it aside.
oh_who() {  # <user.name> [said] -> `<name>/<rc>` as person_name reads it; with `said`, its refusal
  git -C "${OH_G:?}" config user.name "$1"  # fails-when: the project's own config is the subject
  env -u GIT_CONFIG_COUNT bash -c '. "$1/payload/scripts/lib/said.sh" >/dev/null 2>&1; person_name "$2"; r=$?
    if [ -n "$3" ]; then printf "%s" "$PERSON_SAID"; else printf "%s/%s" "$PERSON_NAME" "$r"; fi' _ "$REPO" "$OH_G" "${2:-}"
}
expect_eq "(f2) a plain name is the person's" "Ada Lovelace/0" "$(oh_who 'Ada Lovelace')"
expect_eq "(f2) …an empty one, one holding a bar, a date or a bracket is refused" "/1 /1 /1 /1" \
  "$(oh_who ''; printf ' '; oh_who 'a|b'; printf ' '; oh_who 'Ada 2026-12-16'; printf ' '; oh_who 'Ada (x)')"
OH_SAID="$(oh_who '' said)"
expect_contains "(f2) …in one refusal naming git's setting" "git config user.name" "$OH_SAID"
expect_eq "(f3) the machine's clock is read once, in time.sh" "1 payload/scripts/lib/time.sh" \
  "$(oh_job 'date (-u )?[+]%s|time_local -1 %s' "$OH_ALL hooks/session-poker.sh")"
expect_eq "(f3) …and the hooks that read it call clock_epoch" "yes yes yes" \
  "$(oh_calls 'clock_epoch' hooks/stop-orders.sh hooks/session-sweeper.sh hooks/session-poker.sh)"
OH_SAID="$(BIONIC_NOW_EPOCH=5 bash -c '. "$1/payload/scripts/lib/time.sh"; printf "%s %s" "$(time_now)" "$(clock_epoch)"' _ "$REPO")"
expect_regex "(f3) …which reads the machine's clock where time_now honours the pin" '^5 1[0-9]{9}$' "$OH_SAID"
expect_eq "(f4) a named log's events are read through reader_lines, never by cat" "0 " "$(oh_job 'reader_events\(\) \{ cat ' "$OH_ALL")"
expect_eq "(f4) …close-out reads its named log through it" "yes" "$(oh_calls 'reader_events() { reader_lines ' payload/scripts/close-out.sh)"
expect_eq "(f5) unplanned-runs is tested as a whole number once, in units.sh" "1 payload/scripts/lib/units.sh" \
  "$(oh_job 'a whole number of unplanned' "$OH_ALL")"
expect_eq "(f5) …and the plan check and regression-run call units_runs_budget" "yes yes" \
  "$(oh_calls 'units_runs_budget ' payload/scripts/lib/units.sh hooks/poker/proof.sh)"

section "§ONE-DOOR: the person's latest message is read in one function, the door's, and a verb that reads it is named"
# fails-when: a function that took any latest message as an act's word is still defined or called; the latest message is
# read outside lib/said.sh said_states; the poker or the hand landing takes an act past the door; or a planted verb that
# reads the latest message is not named by its file, line and function.
# oh_latest <root> -> `<file>:<line>:<function>` for each code line under hooks/ and payload/scripts/ that reads the
# latest message: a call of either old reader, or lib/said.sh _said_read with no ask (`- -`).
oh_latest() {
  ( cd "$1" && /usr/bin/grep -rlE -- 'said_latest|poker_latest|_said_read ' hooks payload/scripts | LC_ALL=C sort | while IFS= read -r f; do
    awk -v f="$f" '/^[[:space:]]*#/ { next }
      match($0, /^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*\(\)/) { fn = substr($0, RSTART, RLENGTH); sub(/^[[:space:]]*/, "", fn); sub(/\(\)$/, "", fn) }
      /(^|[^A-Za-z0-9_])(said_latest|poker_latest)([^A-Za-z0-9_]|$)|_said_read [^ ]+ [^ ]+ - - / { print f ":" FNR ":" fn }' "$f"; done )
}
OH_LATEST="$(oh_latest "$REPO")"
expect_eq "(d1) the latest message is read once, in lib/said.sh said_states" "payload/scripts/lib/said.sh:said_states" \
  "$(printf '%s\n' "$OH_LATEST" | /usr/bin/grep . | cut -d: -f1,3 | LC_ALL=C sort -u)"
OH_SAID_FILES="$(cd "$REPO" && /usr/bin/grep -rlE 'said_|poker_' hooks payload/scripts | LC_ALL=C sort | paste -sd' ' -)"
expect_eq "(d1) …and the old readers are gone: neither is defined or called, where the reader that stays is found" "0 |yes" \
  "$(oh_job '(^|[^A-Za-z0-9_])(said_latest|poker_latest)([^A-Za-z0-9_]|$)' "$OH_SAID_FILES")|$(oh_job '^said_states[(][)]' "$OH_SAID_FILES" | /usr/bin/grep -q '^1 payload/scripts/lib/said.sh$' && echo yes)"
expect_eq "(d2) the door is called by the poker's door and by the hand landing" "yes yes" \
  "$(oh_calls 'said_door ' hooks/session-poker.sh payload/scripts/lib/line.sh)"
expect_regex "(d2) …and every act of the poker that the person starts goes through poker_door" \
  'line[.]sh=[3-9].*plan[.]sh=[1-9].*proof[.]sh=[1-9].*roster[.]sh=[1-9]' "$(oh_job_calls poker_door)"
OH_T="$SANDBOX/door"; mkdir -p "$OH_T/hooks/poker" "$OH_T/payload/scripts/lib"
cp "$REPO/hooks/poker/tick.sh" "$OH_T/hooks/poker/tick.sh"; cp "$REPO/payload/scripts/lib/said.sh" "$OH_T/payload/scripts/lib/said.sh"
expect_eq "(d3-pre) the copies read the latest message where the source does" "payload/scripts/lib/said.sh:said_states" \
  "$(oh_latest "$OH_T" | cut -d: -f1,3 | LC_ALL=C sort -u)"
printf '%s\n' 'oh_planted_verb() {' '  _said_read "$1" "$2" - - "" && line_event "$1" abandon "said=$SAID_WORDS"' '}' >> "$OH_T/hooks/poker/tick.sh"
expect_eq "(d3) a planted verb that reads the latest message is named by its file, line and function" \
  "hooks/poker/tick.sh:$(($(/usr/bin/grep -c '' "$OH_T/hooks/poker/tick.sh") - 1)):oh_planted_verb" \
  "$(oh_latest "$OH_T" | /usr/bin/grep '^hooks/')"

finish
