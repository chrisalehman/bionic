#!/bin/bash
# tests/one-home.test.sh — a concept once copied has one home, and its former sites call it.
# §ONE-HOME: six concepts, comments dropped, spelled once in lib/keys.sh, lib/line.sh or lib/reader.sh, and called.
# §CLAUDE-HOME: the pair kept on purpose (the remover runs with the plugin gone) agrees over three environments.
# §VERSION: the manifest's version has one reader, lib/roots.sh `plugin_version`.
# §NO-READER: no program reads the person's typed words from the transcript, and no test plants them.
# §WHEN-TESTS-RUN: the rule for when a test runs is stated in one source block, which the pages that need it render.
# §BUILDER-BAR: a build task is handed the checks its work is reviewed against, from the blocks the reviewers' pages render.
# §CARD-GONE: the card script is gone, and no program or test names it.
# §README-REVIEWS: the README states no retired rule of approval or review.
# Every count names the file found, so a count of one is a positive finding of the home.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="$BIONIC_SCRIPTS_DIR"
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/one-home-test.XXXXXX")" && pwd -P)" || exit 1
trap 'rm -rf "$SANDBOX"' EXIT

# oh_sites <text> -> `<file>:<line>` of each code line of hooks/ and payload/scripts/ holding it
oh_sites() {
  ( cd "$REPO" && /usr/bin/grep -rnF -- "$1" hooks payload/scripts ) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1,2
}
# oh_where <text> -> `<n> <files>` of the code lines holding it
oh_where() {
  local s; s="$(oh_sites "$1")"
  printf '%s %s' "$(printf '%s' "$s" | /usr/bin/grep -c .)" "$(printf '%s\n' "$s" | cut -d: -f1 | /usr/bin/grep . | LC_ALL=C sort -u | paste -sd, -)"
}
# oh_calls <text> <file>... -> `yes` or `no` per file whose code names it
oh_calls() {
  local t="$1" f out=""; shift
  for f in "$@"; do
    if oh_sites "$t" | /usr/bin/grep -q "^$f:"; then out="$out yes"; else out="$out no"; fi
  done
  printf '%s' "${out# }"
}

section "§ONE-HOME: each concept is spelled once, in its home, and its former sites call the home (AC-27.1)"
expect_eq "(h1) the key states are listed once, in keys.sh" "1 payload/scripts/lib/keys.sh" "$(oh_where 'open|delivered|abandoned)')"
expect_eq "(h1) …and keys_read, keys_write and keys_mend each ask keys_state_ok" "3" \
  "$(oh_sites 'keys_state_ok "' | /usr/bin/grep -c '^payload/scripts/lib/keys.sh:')"
expect_eq "(h2) the slow-suite sentence is spelled once, in line.sh" "1 payload/scripts/lib/line.sh" "$(oh_where 'at its last landing')"
expect_eq "(h2) the standing-red sentence is spelled once, in line.sh" "1 payload/scripts/lib/line.sh" \
  "$(oh_where 'its failing lines fail at the accepted head too')"
expect_eq "(h2) …and the tick, the release approval and the sitrep say both through line_open_said" "yes yes yes" \
  "$(oh_calls 'line_open_said ' hooks/poker/tick.sh hooks/poker/plan.sh hooks/poker/sitrep.sh)"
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
expect_eq "(v1) of the three that read the plugin's manifest, only roots.sh parses its version field" "payload/scripts/lib/roots.sh" \
  "$(oh_sites '"version"[[:space:]]*:' | cut -d: -f1 | /usr/bin/grep -E '^payload/scripts/(lib/roots|lib/detect|close-out)[.]sh$' | LC_ALL=C sort -u | paste -sd, -)"
expect_eq "(v1) …and the detect library and close-out call plugin_version" "yes yes" \
  "$(oh_calls 'plugin_version' payload/scripts/lib/detect.sh payload/scripts/close-out.sh)"
V="$(mkdir -p "$SANDBOX/pv/.claude-plugin" && printf '{\n  "name": "x",\n  "version": "9.8.7"\n}\n' > "$SANDBOX/pv/.claude-plugin/plugin.json" \
  && ( . "$REPO/payload/scripts/lib/roots.sh" && printf '%s %s' "$(plugin_version "$SANDBOX/pv")" "$(plugin_version "$SANDBOX/none")" ))"
expect_eq "(v2) plugin_version reads a named root's manifest, and says unknown with none" "9.8.7 unknown" "$V"

section "§ONE-JOB: each repeated job of the poker is worked out once, and a planted second copy is named"
OH_POKER="hooks/session-poker.sh hooks/poker/line.sh hooks/poker/plan.sh hooks/poker/proof.sh hooks/poker/roster.sh hooks/poker/sitrep.sh hooks/poker/tick.sh"
# oh_job_sites <root> <ERE> [<files>] -> `<file>:<line>` of each matching code line of the files under <root>
oh_job_sites() {
  # shellcheck disable=SC2086 # the file list splits on its spaces: each is one relative path, no space in it
  ( cd "$1" && /usr/bin/grep -nE -- "$2" ${3:-$OH_POKER} ) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1,2
}
# A rule that a thing is spelled once is a row of tests/lib/lint.sh's ONCE table, which every merge judges over the
# whole tree; a row here asks the lint for its rule, and the planted copies prove the lint names one.
LINT_TMP="$SANDBOX/lint"; mkdir -p "$LINT_TMP" && . "$REPO/tests/lib/lint.sh"
oh_once() {  # <rule> -> `found|<hits>`: the rule's sites found in the source tree, and the lint's hits there; `no rule` with none
  local s; s="$(once_sites "$REPO" "$1" 2>/dev/null)" || { printf 'no rule %s' "$1"; return 0; }
  printf '%s|%s' "${s:+found}" "$(once_judge "$REPO" "$1")"
}
oh_hits() {  # <rule> -> `<site> <rule> home=<home>` of each hit the lint names for the rule in the planted copy, `;`-joined
  once_judge "$OH_W" "$1" 2>&1 | awk '{ print $2, $3, $4 }' | paste -sd';' -
}
expect_eq "(j1) a record that could not be read is refused in one line, in session-poker.sh" "found|" "$(oh_once refuse-unread)"
expect_eq "(j2) a record that could not be written is refused in one line, in session-poker.sh" "found|" "$(oh_once refuse-unwritten)"
expect_eq "(j3) a library that could not be loaded is refused in one line, in session-poker.sh" "found|" "$(oh_once refuse-unloaded)"
expect_eq "(j4) a session with no open run is refused in one line, in session-poker.sh" "found|" "$(oh_once refuse-no-run)"
expect_eq "(j4) …and the open run is tested in one function, which the parts call" "found|" "$(oh_once run-open)"
# Callers counted per part, so a site that drops its call is seen.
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

OH_W="$SANDBOX/once"; mkdir -p "$OH_W/payload" && cp -R "$REPO/hooks" "$OH_W/" && cp -R "$REPO/payload/scripts" "$OH_W/payload/"
expect_eq "(j6-pre) the lint judges a copy of the tree as the source: no hit" "" "$(once_judge "$OH_W" 2>&1)"
printf '%s\n' 'oh_plant() { die "REFUSED — the roster could not be read; nothing was written."; exit 2; }' >> "$OH_W/hooks/poker/tick.sh"
OH_PLANT="hooks/poker/tick.sh:$(/usr/bin/grep -c '' "$OH_W/hooks/poker/tick.sh")"
expect_eq "(j6) a planted second copy of the failed read is named by its site and rule, with its home" \
  "$OH_PLANT refuse-unread home=hooks/session-poker.sh" "$(oh_hits refuse-unread)"

section "§ONE-JOB-LIB: the libraries and scripts say a failed read, a failed write and an unloaded library in one place"
expect_eq "(l1) a failed read is worded once, in loader.sh" "found|" "$(oh_once say-unread)"
expect_eq "(l2) a failed write is worded once, in loader.sh" "found|" "$(oh_once say-unwritten)"
expect_eq "(l3) an unloaded library is worded once, in loader.sh" "found|" "$(oh_once say-unloaded)"
expect_eq "(l4) the poker's helpers say them through loader.sh" "found|found|found|" \
  "$(oh_once poker-unread)$(oh_once poker-unwritten)$(oh_once poker-unloaded)"
OH_SAID="$(bash -c '. "$1/payload/scripts/lib/loader.sh"; BIONIC_LIB=/x/lib; printf "%s|%s|%s" "$(bionic_unread "the log")" "$(bionic_unwritten "the log")" "$(bionic_unloaded lib/a.sh)"' _ "$REPO")"
expect_eq "(l5) each sentence names what failed, and an unloaded library where it was looked for and the fix" \
  "the log could not be read|the log could not be written|lib/a.sh could not be loaded from /x/lib; reinstall the plugin (claude plugin install bionic@bionic)" "$OH_SAID"
printf '%s\n' 'oh_plant() { _co_refuse "the run'"'"'s log could not be written"; }' >> "$OH_W/payload/scripts/close-out.sh"
OH_PLANT="payload/scripts/close-out.sh:$(/usr/bin/grep -c '' "$OH_W/payload/scripts/close-out.sh")"
expect_eq "(l6) a planted second copy of the failed write is named by its site and rule, with its home" \
  "$OH_PLANT say-unwritten home=payload/scripts/lib/loader.sh" "$(oh_hits say-unwritten)"

section "§ONE-JOB-FACT: the person's name, the time now and a named log's events each have one function"
expect_eq "(f1) git's user name is read once, in loader.sh" "found|" "$(oh_once user-name)"
expect_regex "(f1) …and the readers call person_name" 'session-poker[.]sh=[1-9].*proof[.]sh=[1-9].*sitrep[.]sh=[1-9]' "$(oh_job_calls person_name)"
expect_eq "(f1) …lib/line.sh among them" "yes" "$(oh_calls 'person_name ' payload/scripts/lib/line.sh)"
OH_G="$SANDBOX/who"; git init -q "$OH_G" 2>/dev/null
# The suite's identity is set in git's environment, so each read here sets it aside.
oh_who() {  # <user.name> [said] -> `<name>/<rc>` as person_name reads it; with `said`, its refusal
  git -C "${OH_G:?}" config user.name "$1"  # fails-when: the project's own config is the subject
  env -u GIT_CONFIG_COUNT bash -c '. "$1/payload/scripts/lib/loader.sh" >/dev/null 2>&1; person_name "$2"; r=$?
    if [ -n "$3" ]; then printf "%s" "$PERSON_SAID"; else printf "%s/%s" "$PERSON_NAME" "$r"; fi' _ "$REPO" "$OH_G" "${2:-}"
}
expect_eq "(f2) a name, with a bracket or date too, is taken" "Ada Lovelace/0|Ada (x) 2026-12-16/0" \
  "$(oh_who 'Ada Lovelace')|$(oh_who 'Ada (x) 2026-12-16')"
expect_eq "(f2) …an empty one, or one holding a bar, is refused" "/1 /1" "$(oh_who ''; printf ' '; oh_who 'a|b')"
expect_contains "(f2) …the refusal naming git's setting" "git config user.name" "$(oh_who '' said)"
expect_contains "(f2) …and the bar the name holds" "holds a bar" "$(oh_who 'a|b' said)"
OH_P="$OH_G/.bionic/docs/plans/w.plan.md"; mkdir -p "${OH_P%/*}"; : > "$OH_P"
OH_RB="$(HOME="$SANDBOX" bash -c '. "$1/proof.sh" && proof_approval_event "$2" release "by=$3" && proof_decision_event "$2" d=D1 verb=ruled "by=$3" \
  && proof_approval_lines "$2" && reader_q_ledger "$2"' _ "$REPO/payload/scripts/lib" "$OH_P" 'Ada (x) 2026-12-16' 2>&1)"
expect_eq "(f2) …and reads back whole from an approval and a ruling" "1|1" \
  "$(/usr/bin/grep -c '^approved: release by Ada (x) 2026-12-16 2' <<< "$OH_RB")|$(/usr/bin/grep -c '|by=Ada (x) 2026-12-16|' <<< "$OH_RB")"
expect_eq "(f3) the machine's clock is read once, in time.sh" "found|" "$(oh_once clock)"
expect_eq "(f3) …and the hooks that read it call clock_epoch" "yes yes yes" \
  "$(oh_calls 'clock_epoch' hooks/stop-orders.sh hooks/session-sweeper.sh hooks/session-poker.sh)"
OH_SAID="$(BIONIC_NOW_EPOCH=5 bash -c '. "$1/payload/scripts/lib/time.sh"; printf "%s %s" "$(time_now)" "$(clock_epoch)"' _ "$REPO")"
expect_regex "(f3) …which reads the machine's clock where time_now honours the pin" '^5 1[0-9]{9}$' "$OH_SAID"
expect_eq "(f4) a named log's events are read through reader_lines, never by cat" "|" "$(oh_once events-cat)"
expect_eq "(f4) …close-out reads its named log through it" "yes" "$(oh_calls 'reader_events() { reader_lines ' payload/scripts/close-out.sh)"
expect_eq "(f6) the agents now running are the live ones less their stops, worked out once, in agents.sh" "found|" "$(oh_once agents-now)"
expect_eq "(f6) …and the stop order, the roster and the sitrep call live_agents_now" "yes yes yes" \
  "$(oh_calls 'live_agents_now ' hooks/stop-orders.sh hooks/poker/roster.sh hooks/poker/sitrep.sh)"
expect_eq "(f7) a finding's sentence is read from its item by no program of the close or the parts" "|" "$(oh_once finding-said)"
expect_eq "(f7) …the release card, the entry and the continuation ask proof_finding_sentence" "yes yes yes" \
  "$(oh_calls 'proof_finding_sentence ' hooks/poker/proof.sh hooks/poker/line.sh payload/scripts/close-out.sh)"
# oh_facts_choosers <root> -> `<file>:<function>` of each function under hooks/ and payload/scripts/, but
# proof_facts_read, that chooses between the saved facts' file and their text. A choice is spelled three ways: a
# function testing a facts file's name for emptiness, reading that file (by a program, a redirect or as an operand set
# only when it is) and printing text in the other arm; one line testing any name, reading the file it names and
# printing text in the other arm; or a reader_facts() override that tests a name for emptiness.
OH_FACTS_FILES='_UNITS_FACTS_FILE|_PROOF_FACTS_FILE|_SITREP_FACTS_FILE|_PROOF_HELD_FOLD|_PROOF_HELD_FACTS_FILE|_PROOF_READ_FILE|_READER_AT_FILE'
oh_facts_choosers() {
  ( cd "$1" && find hooks payload/scripts -name '*.sh' -type f | LC_ALL=C sort | xargs awk -v V="$OH_FACTS_FILES" '
    function flush() { if (fn != "" && fn != "proof_facts_read" && (one || (tst && rd && txt))) print FILENAME ":" fn; tst = rd = txt = one = 0 }
    function reads(x) { return $0 ~ ("(^|[^A-Za-z0-9_])(awk|cat|grep|sed|head|tail)( [^|;&]*)? \"?[$][{]?(" x ")[}\"]") \
      || $0 ~ ("<[ ]*\"?[$][{]?(" x ")[}\"]") || $0 ~ ("[$][{](" x "):[+]\"[$]") }
    FNR == 1 { flush(); fn = "" }
    /^[[:space:]]*#/ { next }
    /^[A-Za-z_][A-Za-z0-9_]*\(\) *\{/ { flush(); fn = $0; sub(/\(.*/, "", fn) }
    {
      if ($0 ~ ("-[nz] \"[$][{]?(" V ")[}\":]") || $0 ~ ("[$][{](" V "):[+]")) tst = 1
      if (reads(V)) rd = 1
      if ($0 ~ /(then|else|\|\|) *[{]? *printf .%s. / || $0 ~ /reader_facts\(\) [{] *printf .%s. /) txt = 1
      s = $0
      while (match(s, /-[nz] "[$][{]?[A-Za-z_][A-Za-z0-9_]*/)) {
        v = substr(s, RSTART, RLENGTH); sub(/^-[nz] "[$][{]?/, "", v); s = substr(s, RSTART + RLENGTH)
        if (reads(v) && $0 ~ /else printf .%s. /) one = 1
      }
      if (match($0, /reader_facts\(\) [{].*[}]/) && substr($0, RSTART, RLENGTH) ~ /-[nz] "|:[+]/) one = 1
    }
    /^[}]/ { flush(); fn = "" }
    END { flush() }' | LC_ALL=C sort -u )
}
# Each spelling planted once, in its own function, in a copy of the tree: the copy's choosers are the plants alone.
OH_FC="$SANDBOX/facts-choice"; mkdir -p "$OH_FC/payload" && cp -R "$REPO/hooks" "$OH_FC/" && cp -R "$REPO/payload/scripts" "$OH_FC/payload/"
cat >> "$OH_FC/payload/scripts/lib/units.sh" <<'OH_PLANT'
_oh_units() {
  if [ -n "${_UNITS_FACTS_FILE:-}" ]; then awk 1 "$_UNITS_FACTS_FILE"; else printf '%s' "$t"; fi
}
_oh_proof() {
  { [ -n "$_PROOF_FACTS_FILE" ] || printf '%s' "$t"; } |
    awk 1 - ${_PROOF_FACTS_FILE:+"$_PROOF_FACTS_FILE"}
}
_oh_sitrep() {
  if [ -n "$_SITREP_FACTS_FILE" ]; then
    t="$(<"$_SITREP_FACTS_FILE")"; printf '%s\n' "$t"
  else printf '%s' "$t"; fi
}
_oh_fold() {
  if [ -z "$_PROOF_HELD_FOLD" ]; then printf '%s' "$t"; else sed -n p "$_PROOF_HELD_FOLD"; fi
}
_oh_held() {
  if [ -n "$_PROOF_HELD_FACTS_FILE" ]; then
    cat "$_PROOF_HELD_FACTS_FILE"
  else printf '%s' "$t"; fi
}
_oh_override() {
  ( reader_facts() { if [ -n "$g" ]; then cat "$g"; else printf '%s' "$t"; fi; }; reader_q_step "$1" )
}
_oh_other_name() {
  if [ -n "$_OH_NEW_FILE" ]; then awk 1 "$_OH_NEW_FILE"; else printf '%s' "$t"; fi
}
OH_PLANT
OH_U="payload/scripts/lib/units.sh"
expect_eq "(f8) the facts' file or their text is chosen in proof_facts_read alone: in a copy of the tree, each spelling planted is found and nothing else" \
  "$(printf "$OH_U:%s\n" _oh_fold _oh_held _oh_other_name _oh_override _oh_proof _oh_sitrep _oh_units | paste -sd' ' -)" \
  "$(oh_facts_choosers "$OH_FC" | paste -sd' ' -)"
OH_FR="$SANDBOX/facts-read"; printf 'run/v1|ev=a\nrun/v1|ev=b\n' > "$OH_FR"
expect_eq "(f8) …which reads the file when named, else the text, through awk when given its arguments" \
  "run/v1|ev=a+run/v1|ev=b+|run/v1|ev=b+|text+|run/v1|ev=b+|rc=2" \
  "$(bash -c '. "$1/payload/scripts/lib/roots.sh" && . "$1/payload/scripts/lib/proof.sh" || exit 9
    { proof_facts_read "$2" "$3"; printf "|"; proof_facts_read "$2" "$3" /ev=b/; printf "|"
      proof_facts_read "" "$3"; printf "|"; proof_facts_read "" "$4" /ev=b/; printf "|"
      proof_facts_read "$2.gone" "$3"; printf "rc=%s" "$?"; } | tr "\n" +' _ "$REPO" "$OH_FR" $'text\n' $'run/v1|ev=a\nrun/v1|ev=b\n' 2>/dev/null)"
expect_eq "(f8) …and each place that chose calls it" "yes yes yes yes yes yes" \
  "$(oh_calls 'proof_facts_read ' payload/scripts/lib/units.sh payload/scripts/lib/proof.sh hooks/poker/sitrep.sh payload/scripts/lib/plan-read.sh payload/scripts/lib/plan.sh payload/scripts/lib/reader.sh)"
expect_eq "(f8) …and the scheduler pass asks it with its filter" "yes" \
  "$(sed -n '/^_units_sched_run() {/,/^}/p' "$REPO/$OH_U" | /usr/bin/grep -q "_units_facts_cat '" && echo yes)"
OH_TIME="$(once_sites "$REPO" clock 2>/dev/null)"
printf '%s\n' 'oh_plant() { git -C "$1" config user.name 2>/dev/null; }' >> "$OH_W/hooks/stop-orders.sh"
printf '%s\n' 'reader_events() { cat "$1"; }' >> "$OH_W/payload/scripts/lib/units.sh"
printf '%s\n' 'oh_plant() { date +%s; }' >> "$OH_W/payload/scripts/lib/time.sh"
sed '/[$]1 == "stopped"/d' "$REPO/payload/scripts/lib/agents.sh" > "$OH_W/payload/scripts/lib/agents.sh"
oh_end() { printf '%s:%s' "$1" "$(/usr/bin/grep -c '' "$OH_W/$1")"; }
expect_eq "(f9) a second reader planted beside the home is named with its home, and one where no file may spell it with none" \
  "$(oh_end hooks/stop-orders.sh) user-name home=payload/scripts/lib/loader.sh|$(oh_end payload/scripts/lib/units.sh) events-cat home=none" \
  "$(oh_hits user-name)|$(oh_hits events-cat)"
expect_eq "(f9) …a second copy inside the home names both of its sites, and a home that lost its one names the home" \
  "$OH_TIME clock home=payload/scripts/lib/time.sh;$(oh_end payload/scripts/lib/time.sh) clock home=payload/scripts/lib/time.sh|payload/scripts/lib/agents.sh agents-now home=payload/scripts/lib/agents.sh" \
  "$(oh_hits clock)|$(oh_hits agents-now)"
oh_lint() { bash "$REPO/tests/lib/lint.sh" "$1" < /dev/null 2>&1; printf '|rc=%s' "$?"; }
OH_LO="$(oh_lint "$OH_W")"
expect_eq "(f10) the lint, given no changed file, prints nothing over the source tree, and over the copy the seven hits planted" \
  "|rc=0|7|rc=1" "$(oh_lint "$REPO")|$(printf '%s\n' "$OH_LO" | /usr/bin/grep -c '^ONCE ')|${OH_LO##*|}"

section "§NO-READER: no program reads the person's typed words from the conversation's record, and no test plants them"
# fails-when: a program file tells a typed entry by its origin, or calls a reader of one, or lib/said.sh stands; a test
# writes a typed entry into a transcript for a verb to read; a planted reader or plant is not named.
OH_TYPED='origin[?]?[.]kind|"kind": *"human"|(^|[^A-Za-z0-9_])(said_[a-z_]+|_said_read)([^A-Za-z0-9_]|$)'
OH_PLANTED='transcript-move/(typed|queued|pasted|slash|enqueued|sdk|peer|frame)|"kind": *"human"|[.]message[.]content = '
oh_reads() {  # <root> <ERE> <path>... -> `<file>:<line>` of each code line of the shell files under the paths matching the ERE
  ( cd "$1" && shift && /usr/bin/grep -rnE --include='*.sh' -- "$@" 2>/dev/null ) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1,2
}
OH_NR="$SANDBOX/no-reader"; mkdir -p "$OH_NR/hooks" "$OH_NR/tests"
cp "$REPO/hooks/session-poker.sh" "$OH_NR/hooks/"; cp "$REPO/tests/run.test.sh" "$OH_NR/tests/"
printf '%s\n' 'oh_typed() { jq -r '"'"'select(.origin.kind == "human") | .message.content'"'"' "$1"; }' >> "$OH_NR/hooks/session-poker.sh"
printf '%s\n' 'jq -c '"'"'.message.content = "yes"'"'"' "$FX/typed.jsonl" >> "$TX"' >> "$OH_NR/tests/run.test.sh"
expect_eq "(n1) a reader planted in a copy of the poker, and a plant in a copy of a test, are each named by file and line" \
  "hooks/session-poker.sh:$(/usr/bin/grep -c '' "$OH_NR/hooks/session-poker.sh")|tests/run.test.sh:$(/usr/bin/grep -c '' "$OH_NR/tests/run.test.sh")" \
  "$(oh_reads "$OH_NR" "$OH_TYPED" hooks)|$(oh_reads "$OH_NR" "$OH_PLANTED" tests)"
expect_eq "(n2) …and over the source no program reads typed words, lib/said.sh stands nowhere, and no test but this one plants them" \
  "||no" "$(oh_reads "$REPO" "$OH_TYPED" hooks payload/scripts)|$(oh_reads "$REPO" "$OH_PLANTED" tests | /usr/bin/grep -v '^tests/one-home[.]test[.]sh:')|$([ -e "$REPO/payload/scripts/lib/said.sh" ] && echo yes || echo no)"

section "§NO-LIST: no program carries a list of the tests an agent may run, nor an option that widens one"
# fails-when: a brief label, a roster field or an option of the deleted list is spelled anywhere under hooks/ or
# payload/scripts/, comments included; or the search misses a planted copy. The exemptions are the uncalled functions
# the released copy check still lists as kept copies, each by its file and name.
# oh_list_sites <root> -> `<file>:<line>` of each line naming the list. `--suites=` is searched under hooks/ alone: the
# hand landing's and the gate's own `--suites=` under payload/scripts name the suites a run covers, not a list.
OH_LIST_ERE='suites_allowed|suites_source|re_executes|[Rr]e-executes|Suites:|--suites[+]|--reexec[+]|poker_row_suites|unplaced_carry|no-suites'
OH_LIST_KEPT="payload/scripts/lib/walls.sh:_bsg_budget_read hooks/poker/plan.sh:amend_unplaced"
oh_list_kept() {  # <root> -> `<file>:<line>` of each line of a kept function, its comment block above it included
  local k
  for k in $OH_LIST_KEPT; do
    awk -v f="${k%%:*}" -v fn="${k#*:}" '/^#/ { c[++nc] = FNR; next } { if (index($0, fn "() {") == 1) { s = 1; for (i = 1; i <= nc; i++) print f ":" c[i] } nc = 0 }
      s { print f ":" FNR } s && /^}/ { s = 0 }' "$1/${k%%:*}"
  done
}
oh_list_sites() {
  ( cd "$1" && { /usr/bin/grep -rnE -- "$OH_LIST_ERE" hooks payload/scripts; /usr/bin/grep -rnE -- '--suites=' hooks; } ) | cut -d: -f1,2 \
    | LC_ALL=C sort -u | LC_ALL=C comm -23 - <(oh_list_kept "$1" | LC_ALL=C sort -u)
}
OH_KEPT="$(oh_list_kept "$REPO" | cut -d: -f1 | LC_ALL=C sort -u | paste -sd' ' -)"
expect_eq "(n0) the kept functions are found where they are listed" "hooks/poker/plan.sh payload/scripts/lib/walls.sh" "$OH_KEPT"
expect_nonempty "(n0) …and the search reads the tree: a kept function names the deleted fields" \
  "$( (cd "$REPO" && /usr/bin/grep -nE -- "$OH_LIST_ERE" payload/scripts/lib/walls.sh hooks/poker/plan.sh) | head -n 1)"
expect_eq "(n1) no program names the list, its fields or its options, the kept functions aside" "" "$(oh_list_sites "$REPO")"
expect_eq "(n1) …and each kept function is defined once and called by nothing" "1 0|1 0" \
  "$(for k in $OH_LIST_KEPT; do printf '%s %s|' "$( (cd "$REPO" && /usr/bin/grep -rnE "^${k#*:}\(\) \{" hooks payload/scripts) | /usr/bin/grep -c .)" \
    "$( (cd "$REPO" && /usr/bin/grep -rnE "(^|[^A-Za-z0-9_])${k#*:}([[:space:]]|\"|\$)" hooks payload/scripts) | /usr/bin/grep -vE ":[[:space:]]*#|${k#*:}\(\) \{|KEPT_COPIES=" | /usr/bin/grep -c .)"; done | sed 's/|$//')"
OH_T="$SANDBOX/list"; mkdir -p "$OH_T"; cp -R "$REPO/hooks" "$REPO/payload" "$OH_T/" 2>/dev/null
printf '%s\n' 'oh_plant() { roster_row suites_allowed=a.test.sh; }' >> "$OH_T/hooks/poker/tick.sh"
expect_eq "(n2) a planted field in a copy is found by its site, and alone" \
  "hooks/poker/tick.sh:$(/usr/bin/grep -c '' "$OH_T/hooks/poker/tick.sh")" "$(oh_list_sites "$OH_T")"

section "§SORTED: every verb that acts is sorted into ask, lead or free in one table, and the never-covered list is read from it"
# fails-when: a verb added to a dispatcher and not to the table of acts (so it asks unsorted, or a sorted one goes
# missing) (s1 to s3); a verb with no row is put to the person, or let through unnamed (s4, s4d); a redirection read
# as the verb or as part of an object, so a bare call asks (s4c, s4e, s4f, s8), or read two ways (s8c, s8d); owed.sh
# keeps its own copy of what an early yes never covers, so the two lists drift (s5, s6); a command grant.sh reads as
# changing the host runs unasked, or one that only reads the host asks (s9, s9b); acts.sh keeps its own list of what
# leaves the machine, so a class grant.sh adds later runs unasked, or its screen passes over a program grant.sh's
# screen names (s10, s11); a verb that is the lead's alone, asks close among them, is let to a dispatched agent, a
# verb anyone may run is refused, or the wall keeps a list of its own beside the table (s12 to s12c); the
# verbs the person settles in the chat are let to an agent (s12); close-out run's undo names no way back for a deleted branch, or calls a pushed tag
# one it takes down (s14); a wrapped act asks other than written plainly (s15); unread text naming a listed word
# passes or asks under another row (s16); a listed word in text that runs nothing asks (s17); a wrapped command's
# segments lose a body or hold a heredoc's text (s18); an act given to a program no list knows passes, a word known
# as data asks, or a front program, shell or interpreter is listed twice or taken off two ways (s16, s17, s19).
OH_LIB="$REPO/payload/scripts/lib"
oh_verbs() {  # <file> -> the labels of each top-level `case "$VERB"` or `case "${1:-}"` table, one per line
  awk '/^case "\$(VERB|\{1:-\})" in/ { t = 1; next } t && /^esac/ { t = 0 }
       t && /^  [-a-z|]+\)/ { l = $1; sub(/\).*/, "", l); n = split(l, a, "|"); for (i = 1; i <= n; i++) print a[i] }' "$REPO/$1" \
    | /usr/bin/grep -vE '^(-h|--help)$' | LC_ALL=C sort -u
}
oh_unsorted() {  # <file> <script> -> the verbs that file dispatches and the table has no row for, space-joined
  local v out=""
  while IFS= read -r v; do
    bash -c '. "$1/acts.sh" && acts_row "$2"' _ "$OH_LIB" "$2 $v" || out="$out $v"
  done <<< "$(oh_verbs "$1")"
  printf '%s' "${out# }"
}
oh_ask() {  # <command> -> `ask|<words>` as acts_ask reads it, `unread|<what it names>` or `free|`; `|<file> <verb>` after it when a verb has no row
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/acts.sh" || exit 9
    if acts_ask "$2"; then printf "ask|%s" "$ACTS_SAY"; elif [ -n "$ACTS_UNREAD" ]; then printf "unread|%s" "$ACTS_UNREAD"; else printf "free|"; fi; printf "|%s" "$ACTS_UNKNOWN"' _ "$OH_LIB" "$1"
}
oh_argv() {  # <command> -> the words of each segment the scanner reads, joined by ~, the segments by |
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" || exit 9; git_argv_expand "$2" | tr "\037" "~" | paste -sd"|" -' _ "$OH_LIB" "$1"
}
oh_stage() {  # <command> -> the staging acts of its commits, words joined by ~, the acts by |
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" || exit 9; git_commit_stage "$2" | tr "\037" "~" | paste -sd"|" -' _ "$OH_LIB" "$1"
}
require_helpers oh_verbs oh_unsorted oh_ask oh_argv oh_stage
for oh_f in hooks/session-poker.sh:session-poker.sh payload/scripts/close-out.sh:close-out.sh \
            payload/scripts/spawn-worktree.sh:spawn-worktree.sh; do
  oh_n="$(oh_verbs "${oh_f%%:*}" | /usr/bin/grep -c .)"
  expect_true "(s1) ${oh_f%%:*}'s verb tables are read: $oh_n verbs" test "$oh_n" -ge 3
  expect_eq "(s2) …and each has its row in the table of acts" "" "$(oh_unsorted "${oh_f%%:*}" "${oh_f##*:}")"
done
expect_eq "(s2b) the same reader names every verb of a script the table has no rows for" "check closed-form run" \
  "$(oh_unsorted payload/scripts/close-out.sh unlisted.sh)"
expect_contains "(s3) the reader sees a verb the session-poker table holds, and one of close-out's" "waive closed-form" \
  "$(oh_verbs hooks/session-poker.sh | /usr/bin/grep -x waive) $(oh_verbs payload/scripts/close-out.sh | /usr/bin/grep -x closed-form)"
expect_eq "(s4) a listed free verb is free and unnamed; a verb the table does not hold is no ask, and is named" \
  "free||;free||session-poker.sh frobnicate" "$(oh_ask 'bash hooks/session-poker.sh tick');$(oh_ask 'bash hooks/session-poker.sh frobnicate')"
expect_eq "(s4b) …in each of the three command files, and the first of two is the one named" \
  "free||close-out.sh frobnicate;free||spawn-worktree.sh frobnicate;free||session-poker.sh one" \
  "$(oh_ask 'bash payload/scripts/close-out.sh plan.md frobnicate');$(oh_ask 'bash payload/scripts/spawn-worktree.sh frobnicate');$(oh_ask 'bash hooks/session-poker.sh one; bash hooks/session-poker.sh two')"
oh_c=""
for oh_f in 'bash hooks/session-poker.sh 2>&1' 'bash hooks/session-poker.sh 2>&1 | head -3' 'bash hooks/session-poker.sh 2>/dev/null' \
            'bash hooks/session-poker.sh >out.txt' 'bash hooks/session-poker.sh &> out.txt'; do oh_c="$oh_c$(oh_ask "$oh_f");"; done
expect_eq "(s4c) a call naming no verb runs unasked and unnamed, whatever redirection or pipe follows it" \
  "free||;free||;free||;free||;free||;" "$oh_c"
expect_eq "(s4d) …a verb with no row is named without the redirection, before or after it" \
  "free||session-poker.sh frobnicate;free||session-poker.sh frobnicate;free||session-poker.sh frobnicate" \
  "$(oh_ask 'bash hooks/session-poker.sh frobnicate 2>&1');$(oh_ask 'bash hooks/session-poker.sh 2>&1 frobnicate');$(oh_ask 'bash hooks/session-poker.sh frobnicate > out.txt')"
expect_contains "(s4e) …a verb whose row asks still asks, its object the new sum and no redirection" "in dollars? (--to 500) Yes runs it once" \
  "$(oh_ask 'bash hooks/session-poker.sh approve raise live-spend --to 500 2>&1')"
expect_eq "(s4h) …the prompt says what Yes and No do and promises nothing of what follows a No" \
  "ask|Merge this pull request? (pull request 5) Yes runs it once; No leaves it not run.|" \
  "$(oh_ask 'gh pr merge 5 2>&1')"
expect_eq "(s4f) …a push, a tag and a merge name no redirection in their object" \
  "main to origin|tag, v1 to origin|pull request 5" \
  "$(for oh_f in 'git push origin main' 'git push origin tag v1' 'gh pr merge 5'; do printf '%s\n' "$(oh_ask "$oh_f 2>&1" | sed -n 's/.*? (\(.*\)) Yes.*/\1/p')"; done | paste -sd'|' -)"
oh_wall() {  # <command> -> `<wall_ask's answer>|<the block it staged: verb>|<its fact>`, in a project that sets nothing
  bash -c '. "$1/loader.sh" >/dev/null 2>&1; . "$1/git-argv.sh"; . "$1/fold.sh"; . "$1/walls.sh"
    BIONIC_ROOT="$3"; COMMAND="$2"; wall_ask x >/dev/null 2>&1; printf "%s|%s|%s" "$?" "${_BF_PEND_VERB:-}" "${_BF_PEND_FACT:-}"' _ "$OH_LIB" "$1" "$SANDBOX/on"
}
require_helpers oh_wall
expect_eq "(s4g) the wall blocks a verb with no row with one line and asks nothing; a bare call passes; a verb whose row asks is asked" \
  "2|unknown-verb|frobnicate is no command of session-poker.sh; it did not run;0||;3||" \
  "$(oh_wall 'bash hooks/session-poker.sh frobnicate 2>&1');$(oh_wall 'bash hooks/session-poker.sh 2>&1 | head -3');$(oh_wall 'bash hooks/session-poker.sh approve raise live-spend --to 500')"
oh_rows='git push origin main 2>&1 => git~push~origin~main
bash hooks/x.sh 2>/dev/null => bash~hooks/x.sh
echo a >out.txt b => echo~a~b
echo a >> "o u t" b => echo~a~b
echo a >&2 => echo~a
echo a &> out.txt b => echo~a~b
echo a 2>&1 | head => echo~a|head
git commit -F <msg.txt => git~commit~-F
echo 2 >f => echo~2
echo "a>b" c => echo~a>b~c
cat <(echo hi) => echo~hi|cat~<(echo hi)'
while IFS= read -r oh_l; do
  expect_eq "(s8) the scanner reads no redirection as a word: ${oh_l%% => *}" "${oh_l##* => }" "$(oh_argv "${oh_l%% => *}")"
done <<< "$oh_rows"
expect_eq "(s8b) a commit's stage reads as it did past an input redirection, and a redirection's target is no path" \
  "add~-u|add~-u|add~--~b.txt" "$(oh_stage 'git commit -a -F <msg.txt')|$(oh_stage 'git commit -a -F msg.txt')|$(oh_stage 'git commit -m x >o 2>&1 b.txt')"
oh_redir() {  # <command> -> `<segments>|<argv head>|<effects>`: the scanner's reading of its redirections beside cmd-class.sh's
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/cmd-class.sh" || exit 9
    printf "%s|%s|" "$(_git_argv_fed_segments "$2" | tr "\037\036" "~^" | paste -sd";" -)" "$(cmd_unwrap_head "$2")"
    cmd_effects "$2" /w reads | tr "\t" " " | sed "s| /w/| |; s|^?.*|?|" | paste -sd, -' _ "$OH_LIB" "$1"
}
require_helpers oh_redir
while IFS= read -r oh_l; do
  oh_f="${oh_l%% => *}"; oh_f="${oh_f//\\n/$'\n'}"
  expect_eq "(s8c) the scanner and cmd-class.sh read a redirection alike: ${oh_l%% => *}" "${oh_l##* => }" "$(oh_redir "$oh_f")"
done <<'OHREDIR'
>a echo > b hi 2>c => echo~hi|echo > b hi 2>c|W a,W b,W c
>>a echo >> b hi 2>>c => echo~hi|echo >> b hi 2>>c|W a,W b,W c
>|a echo >| b hi 2>|c => echo~hi|echo >| b hi 2>|c|W a,W b,W c
&>a echo &>> b hi 2&>c => echo~hi~2|echo &>> b hi 2&>c|W a,W b,W c
>&a echo >& b hi => echo~hi|echo >& b hi|W a,W b
<>a cat <> b 0<>c => cat|cat <> b 0<>c|W a,W b,W c
<a cat < b 0<c => cat|cat < b 0<c|R a,R b,R c
<<<w cat <<< 'x y' => cat^<x y|cat <<< 'x y'|
<<< w cat => cat^<w|cat|
<< E cat\nE => cat^<|cat|
2>&1- echo >&2 hi 3<&- <&0 >&- => echo~hi|echo >&2 hi 3<&- <&0 >&-|
{fd}>a echo {fd}<&- hi => echo~hi|echo {fd}<&- hi|W a
"2">a echo => 2~echo|"2">a echo|W a,?
echo a>b 1>&2x => echo~a|echo a>b 1>&2x|W b,W 2x
echo hi > >(tee x) => tee~x;echo~hi|echo hi > >(tee x)|?
OHREDIR
expect_eq "(s8d) …through one function, which the scanner and cmd-class.sh call" "1 payload/scripts/lib/git-argv.sh|yes yes" \
  "$(oh_where 'function redir_op(')|$(oh_calls 'redir_op(' payload/scripts/lib/git-argv.sh payload/scripts/lib/cmd-class.sh)"
expect_eq "(s5) owed.sh keeps no list of its own; it asks the table" "0 |yes" \
  "$(oh_where 'OWED_NEVER_COVERED')|$(oh_calls 'acts_never_covered' payload/scripts/lib/owed.sh)"
oh_nc() {  # <key> [<extra table row>] -> what owed_never_covered says an early yes leaves uncovered
  bash -c '. "$1/loader.sh" && . "$1/acts.sh" || exit 9; [ -z "$3" ] || ACTS_TABLE="$ACTS_TABLE
$3"; . "$1/owed.sh" && owed_never_covered "$2"' _ "$OH_LIB" "$1" "${2:-}" 2>/dev/null
}
expect_eq "(s6) the table's keeps answer: a push, a merge, the release" "a push|a merge|the release" \
  "$(oh_nc gate:git-push)|$(oh_nc hold:merge)|$(oh_nc approve:release)"
expect_eq "(s6b) …a row planted in the table is owed.sh's answer at once, and a key no row keeps is covered" \
  "a planted act|" "$(oh_nc approve:planted "$(printf 'x.sh planted\tlead\t-\ta planted act=approve:planted')")|$(oh_nc approve:planted)"
oh_asks() {  # -> one `  - `<name>`: <words>` line per command of the table that asks
  bash -c '. "$1/acts.sh" && acts_names ask | while IFS= read -r n; do acts_row "$n"; printf "  - \`%s\`: %s\n" "$n" "$ACTS_QUESTION"; done' _ "$OH_LIB"
}
oh_listed() {  # <page> -> the lines of its always-the-person's list
  awk '/^- \*\*Always the person/ { f = 1; next } f && /^  - `/ { print; next } f { exit }' "$1"
}
OH_DEC="$REPO/skills/decision/SKILL.md"; /usr/bin/grep -v '`gh pr merge`' "$OH_DEC" > "$SANDBOX/decision.md"
expect_eq "(s7) the decision page lists each command of the table that asks, with its question, and no other" "" "$(diff <(oh_asks) <(oh_listed "$OH_DEC"))"
expect_eq "(s7) …a page cut of one command's line differs from the table by that command" "gh pr merge" \
  "$(diff <(oh_asks) <(oh_listed "$SANDBOX/decision.md") | sed -n 's/^< .*`\(gh pr merge\)`.*/\1/p')"
oh_c=""; oh_r=""
for oh_f in 'gh api -X POST repos/o/r/git/refs -f ref=refs/tags/v1 -f sha=abc' 'gh label create x' 'git subtree push --prefix x origin main'; do
  case "$(oh_ask "$oh_f")" in "ask|"*"the table has no row for? ($oh_f)"*) ;; *) oh_c="$oh_c$oh_f;" ;; esac
done
for oh_f in 'gh pr view 3' 'gh pr list' 'gh pr checks 3' 'gh pr diff 3' 'gh issue view 4' 'gh release view v1' 'gh repo view' \
            'gh api repos/o/r/pulls/3'; do
  [ "$(oh_ask "$oh_f")" = "free||" ] || oh_r="$oh_r$oh_f;"
done
expect_eq "(s9) each host change no other row places asks under one row, its words naming the command" "" "$oh_c"
expect_eq "(s9b) …and each that only reads the host runs unasked" "" "$oh_r"
oh_planted() {  # <command> -> ask or free, as acts_ask reads it with grant.sh planted to read `frob` as a change on the host
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/acts.sh" && . "$1/grant.sh" || exit 9
    _grant_reserved_segment() { _GRANT_CAT=""; _GRANT_READS=""; case "$1" in *frob*) _GRANT_CAT=leaves-the-machine ;; esac; }
    if acts_ask "$2"; then printf ask; else printf free; fi' _ "$OH_LIB" "$1"
}
oh_unscreened() {  # -> `<each program word of grant.sh's screen the table's screen does not pass>|<the words read>`
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/acts.sh" && . "$1/grant.sh" || exit 9
    w="${_GRANT_SCREEN_RE##*'"'"'(^|[^[:alnum:]_.-])('"'"'}"; w="${w%%)*}"; n=0; IFS="|"
    for t in $w; do n=$((n + 1)); acts_screen "$t x" || printf "%s " "$t"; done; printf "|%s" "$n"' _ "$OH_LIB"
}
require_helpers oh_planted oh_unscreened
expect_eq "(s10) a class grant.sh reads later asks with no edit of the table: pnpm frob runs unasked, then asks once grant.sh reads it" \
  "free|ask" "$(oh_ask 'pnpm frob x' | cut -d'|' -f1)|$(oh_planted 'pnpm frob x')"
expect_eq "(s10b) a gh command grant.sh does not know as a read asks with nothing planted, and a known read runs unasked" \
  "ask|free" "$(oh_ask 'gh frob x' | cut -d'|' -f1)|$(oh_ask 'gh run view 1' | cut -d'|' -f1)"
oh_n="$(oh_unscreened)"
expect_eq "(s11) the table's screen passes every program grant.sh's screen names" "" "${oh_n%%|*}"
expect_true "(s11b) …and the words were read: ${oh_n##*|}" test "${oh_n##*|}" -ge 5
oh_lead() {  # <verb and args> -> 0 when the wall refuses it to a dispatched agent as the lead's alone
  bash -c '. "$1/loader.sh" >/dev/null 2>&1; . "$1/git-argv.sh"; . "$1/walls.sh"; _wall_poker_contract_verb "bash hooks/session-poker.sh $2"' _ "$OH_LIB" "$1"
}
require_helpers oh_lead
oh_c=""; oh_r=""
for oh_f in amend extend task-add diagnose answer current proof-add approve plan-amend release-check finding-move share handoff \
            rule order reviews-part decisions bypass end reopen instruct standing withdraw release correction waive check-from \
            'approve raise overrun-tests --to 5 --adds 0' 'asks close act:git-push --why x'; do
  oh_lead "$oh_f" || oh_c="$oh_c$oh_f;"
done
for oh_f in sitrep rulings record-check brief; do ! oh_lead "$oh_f" || oh_r="$oh_r$oh_f;"; done
expect_eq "(s12) the wall refuses a dispatched agent each verb the table holds as the lead's, asks close among them" "" "$oh_c"
expect_eq "(s12b) …and lets it run the verbs anyone may run" "" "$oh_r"
expect_eq "(s12c) …reading the table: the wall names no verb of its own, and asks the table's reader" "0 |yes" \
  "$(oh_where 'amend|extend|task-add')|$(oh_calls 'acts_lead' payload/scripts/lib/walls.sh)"
expect_eq "(s14) close-out run stays free, and its undo puts a deleted branch back by a command of its own and leaves a pushed tag to the person" "free|yes|yes|yes" \
  "$(bash -c '. "$1/acts.sh" && acts_row "close-out.sh run" && printf "%s|%s" "$ACTS_KIND" "$ACTS_UNDO"' _ "$OH_LIB" | awk -F'|' '{
    printf "%s|%s|%s|%s", $1, (index($2, "so one command each puts it back; git branch <name> <its commit>;") ? "yes" : "no"),
      (index($2, "a pushed tag is taken down only by the person") ? "yes" : "no"), (index($2, ".bionic/tmp held nothing kept") ? "yes" : "no") }')"
oh_act() {  # <command> -> the questions acts_ask puts to the person, what it could not read, or free
  local s; s="$(oh_ask "$1")"
  case "$s" in free\|*) printf free; return 0 ;; unread\|*) s="${s#*|}"; printf 'unread: %s' "${s%|*}"; return 0 ;; esac
  s="${s#ask|}"; printf '%s' "${s%% Yes runs it once; No leaves it not run.|*}"
}
require_helpers oh_act
OH_ACTS=('git push origin main' 'gh release create v1.0.0' 'gh pr merge 5' 'git tag v9 && git push origin --tags')
oh_plain=""
for oh_p in "${OH_ACTS[@]}"; do oh_plain="$oh_plain$(oh_act "$oh_p")|"; done
expect_true "(s15) each act asks written plainly, its words and object read: $oh_plain" \
  test "$(printf '%s' "$oh_plain" | /usr/bin/grep -o 'free' | /usr/bin/grep -c .)" -eq 0 -a "${#oh_plain}" -gt 120
OH_WRAPS=('out=$(@ 2>&1)' 'echo `@`' 'echo "$(@)"' 'diff <(@) /dev/null' 'echo hi | tee >(@)' 'f() { @; }; f'
  'function f { @; }; f' 'case x in x) @ ;; esac' 'case "$k" in (a|b) echo a ;; *) @ ;; esac' 'bash <<< "@"'
  $'bash <<\'EOF\'\n@\nEOF' 'echo "@" | bash' 'printf "%s\n" "@" | sh' 'out=$(echo "$(@)")' 'bash -c '"'"'x=$(@)'"'"''
  $'cat <<EOF\n$(@)\nEOF' 'echo ${x:-$(@)}' 'echo hi >"$(@)"' 'x=$(f() { @; }; f)' 'n=$((1 << 2)); @'
  'x=`echo \`@\``' $'git commit -m "$(cat <<\'EOF\'\nfix\nEOF\n)"\n@')
for oh_w in "${OH_WRAPS[@]}"; do
  oh_got=""
  for oh_p in "${OH_ACTS[@]}"; do oh_got="$oh_got$(oh_act "${oh_w//@/$oh_p}")|"; done
  expect_eq "(s15) wrapped as ${oh_w//$'\n'/⏎}, each act asks as it does written plainly" "$oh_plain" "$oh_got"
done
while IFS= read -r oh_l; do
  oh_f="${oh_l%% => *}"; oh_f="${oh_f//\\n/$'\n'}"; oh_w="${oh_l##* => }"
  case "$oh_w" in free) oh_n=s17 ;; =*) oh_n=s16; oh_w="$(oh_act "${oh_w#=}")" ;; *) oh_n=s16; oh_w="unread: $oh_w" ;; esac
  expect_eq "($oh_n) ${oh_l%% => *} asks as its row says" "$oh_w" "$(oh_act "$oh_f")"
done <<'OHROWS'
git -c alias.p=push p origin main => push
$GIT push origin main => push
sub=push; git $sub origin main => push
git show HEAD:push.sh | bash => bash fed by git show HEAD:push.sh
bash -c "bash -c \"bash -c 'git push origin main'\"" => push
python3 -c 'import subprocess; subprocess.run(["git","push"])' => push
python3 -c 'import os; os.system("gh release create v1")' => gh
node -e 'require("child_process").execSync("git push origin main")' => push
perl -e 'system("git", "tag", "v9")' => tag
ruby -e 'system("gh pr merge 5")' => gh
python3 - <<'EOF'\nimport os\nos.system("git push origin main")\nEOF => push
G=git; $G push origin main => =git push origin main
G=/usr/bin/grep; $G -n "git push" notes.md => free
python3 - <<'EOF'\np = "notes.md"; s = open(p).read()\ns = s.replace("git push", "gh pr merge 5 and bash hooks/session-poker.sh")\nEOF => free
python3 -c 'import subprocess; subprocess.run(["ls", "-l"])' => free
git commit -m "$(cat <<'EOF'\nfix: git push origin main is read\nEOF\n)" => free
git log --grep 'git push origin main' => free
echo "git push origin main" => free
x=$(git rev-parse HEAD) => free
n=$(git status --porcelain | wc -l) => free
out=$(bash hooks/session-poker.sh tick 2>&1) => free
f() { echo hi; }; f => free
case "$k" in push) echo p ;; tag|gh) echo t ;; esac => free
cat <<EOF\ngit push origin main\nEOF => free
cat <<'EOF'\n$(git push origin main)\nEOF => free
diff <(git log -1) <(git show -s) => free
echo '$(git push origin main) `git tag v9`' => free
node -e 'const a = []; a.push(1)' => free
git tag -l | python3 -c 'import sys; print(len(sys.stdin.read()))' => free
git status # ; git push origin main => free
bash <<'EOF'\necho "git push origin main"\nEOF => free
echo $((1 + 2)) push => free
git push --dry-run origin main => free
caffeinate -i git push origin main => =git push origin main
flock /tmp/l script -q /dev/null git push origin main => =git push origin main
setsid stdbuf -o0 gh pr merge 5 => =gh pr merge 5
command -p git push origin main => =git push origin main
bash -o pipefail -c 'git push origin main' => =git push origin main
sh -euo pipefail -c -- 'git push origin main' => =git push origin main
busybox sh -c 'gh pr merge 5' => =gh pr merge 5
fish -c 'gh pr merge 5' => =gh pr merge 5
pwsh -c 'git push origin main' => =git push origin main
ssh h 'git push origin main' => =git push origin main
trap 'git push origin main' EXIT => =git push origin main
git submodule foreach 'git push origin main' => =git push origin main
git rebase -x 'git push origin main' main => =git push origin main
git bisect run git push origin main => =git push origin main
nice caffeinate git rebase -x 'git push origin main' main => =git push origin main
git -c core.sshCommand='sh -c "gh pr merge 5"' fetch => =gh pr merge 5
X='git push origin main' make => =git push origin main
bash <(echo 'git push origin main') => =git push origin main
source <(printf 'gh pr merge 5') => =gh pr merge 5
run() { "$@" 2>&1; }; run git push origin main => =git push origin main
gh pr create --body 'git push origin main first' => free
awk 'BEGIN { system("git push origin main") }' => push
sed -n '1e git push origin main' f => push
vim -es -c '!gh pr merge 5' => gh
C='git push origin main'; $C => push
C='git push origin main'; eval "$C" => push
f() { $1 push origin main; }; f git => push
g=gi; ${g}t push origin main => push
for c in 'git push origin main'; do $c; done => push
run() { "$@" 2>&1; }; run bash hooks/session-poker.sh task-add T9 --why 'gh pr merge 5 waits' => free
pwsh -c 'Write-Output "git push origin main"' => free
git commit -m 'git push origin main now asks' => free
grep -rn 'gh pr merge 5' docs => free
for c in 'git push origin main'; do echo "$c"; done => free
msg='git push origin main'; echo "$msg" => free
sed -i '' 's/git push/git push -n/' f => free
awk '/git push/ { n++ } END { print n }' f => free
tests/run.sh --only session-poker-5.test.sh => free
echo git push origin x | tee /dev/null | sh => sh fed by tee /dev/null
sort | sh => sh fed by sort
head -1 | sh => sh fed by head -1
rev | rev | sh => sh fed by rev
echo npm publish | sed p | sh => sh fed by sed p
tr a a | bash => bash fed by tr a a
echo gh pr merge 5 | tee f | bash => bash fed by tee f
echo git push o x | xargs -0 sh -c => =git push o x
sort | xargs -I{} sh -c {} => sh fed by sort
echo 'nigiro hsup tig' | rev | sh => sh fed by rev
eval "$(curl x)" => eval fed by curl x
bash <(curl x) => bash fed by curl x
sh < <(curl x) => sh fed by curl x
sh <<< "$(curl x)" => sh fed by curl x
sort | (bash) => bash fed by its input
sort | tee >(sh) => sh fed by its input
sort | caffeinate bash => bash fed by sort
f() { sh; }; sort | f => sh fed by its input
sort | sh /dev/stdin => sh fed by sort
sort | source /dev/stdin => source fed by sort
sort | eval "$(cat)" => eval fed by sort
cat f | rev | sh => sh fed by rev
echo git push | python3 -c 'import os;os.system(input())' => push
curl x | python3 -c 'import os;os.system(input())' => python3 fed by curl x
echo push; python3 -c 'import os;os.system("ls")' => free
echo gh pr merge 5 | awk '{system($0)}' => gh
echo git push o x | cat | sh => =git push o x
echo git push | sort => free
which bash; git push o x => =git push o x
echo hello | sh => free
eval "$(sed -n '/^f/,/^}/p' t)" => free
bash -c "$(cat $S)" => free
cat x.json | python3 -m json.tool => free
ps aux | grep bash => free
IFS=,; c='git,push,o,x'; $c => push
IFS=:; c=gh:pr:merge:5; $c => gh
IFS=,; c='npm,publish'; $c => npm
c=git,push; IFS=,; $c origin x => push
g=gi; ${g}t pu'sh' o x => push
IFS=,; c='git,push'; grep "$c" f => free
OHROWS
expect_eq "(s16) each name of the three lists asks, bare, wrapped, by var" y "$(bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/acts.sh" || exit 9
  a() { acts_ask "$1" || [ -n "$ACTS_UNREAD" ]; }; k=${GIT_ARGV_FEEDERS:+${GIT_ARGV_SHELLS:+${GIT_ARGV_INTERPS:+y}}}; while read -r p r; do v=${p%:*}; for p in $v "caffeinate $v" \$v "caffeinate \$v"; do p="v=$v;$p"; t="$p <<< $2"
  a "$t" || a "$t -f -" || a "$p -e $2" || k="$k $p"; done; done <<< "$(printf "%s\n" $GIT_ARGV_SHELLS $GIT_ARGV_INTERPS "$GIT_ARGV_FEEDERS")"; printf %s "$k"' _ "$OH_LIB" "'x gh pr merge;os.system(1);e;!execSync;os.execute;do shell script'")"
oh_fronts() {  # -> each front program's command as _git_argv_skip and cmd_unwrap_head leave it, `<one>=<other>|`
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/cmd-class.sh" || exit 9
    while IFS= read -r l; do
      n="${l%%	*}"; c="$n"; case "${l#"$n"}" in *host) c="$c h" ;; *time) c="$c 5" ;; *exec) c="$c . -exec" ;; *lock) c="$c f" ;; esac; c="$c git push origin main"
      _git_argv_skip "$(git_argv_segments "$c")"; printf "%s=%s|" "${GIT_ARGV_REST//$GIT_ARGV_US/ }" "$(cmd_unwrap_head "$c")"
    done <<< "$GIT_ARGV_FRONT"' _ "$OH_LIB"
}
require_helpers oh_fronts
oh_n="$(oh_fronts)"; oh_c="${oh_n//git push origin main=git push origin main|/}"
expect_eq "(s19) both readers take each front program off alike: ${oh_c:-all}" "16|" \
  "$(printf '%s' "$oh_n" | /usr/bin/grep -o '=' | /usr/bin/grep -c .)|$oh_c"
expect_eq "(s19b) …from one list each of front programs, shells and interpreters, in git-argv.sh, which cmd-class.sh reads" \
  "1 payload/scripts/lib/git-argv.sh|yes|1 payload/scripts/lib/git-argv.sh|yes|1 payload/scripts/lib/git-argv.sh|yes|0 " \
  "$(for oh_v in "GIT_ARGV_FRONT='" 'GIT_ARGV_SHELLS=" ' 'GIT_ARGV_INTERPS=" '; do oh_where "$oh_v"; printf '|%s|' "$(oh_calls "${oh_v%=*}" payload/scripts/lib/cmd-class.sh)"; done; oh_where 'gawk|')"
oh_runners() {  # <command>... -> `<command>=<words past the runner>:<class>|`; with none, every table form but python's
  bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/cmd-class.sh" || exit 9
    shift; [ $# -gt 0 ] || while IFS= read -r l; do
      n="${l%%	*}"; r="${l#*	}"; [ "$n" = python ] || for w in ${r%%	*}; do set -- "$@" "$n $w jest"; done
      case "$r" in "	"*) set -- "$@" "$n jest" ;; esac
    done <<< "$GIT_ARGV_LAUNCH"
    for c in "$@"; do
      _git_argv_skip "$(git_argv_segments "$c")"; k="$(cmd_class_lines "$c" | cut -f1)"
      printf "%s=%s:%s|" "${c% jest}" "${GIT_ARGV_REST//$GIT_ARGV_US/ }" "$k"
    done' _ "$OH_LIB" "$@"
}
require_helpers oh_runners
oh_want=""; for oh_v in "ruby -S" "pipx run" uvx npx pnpx bunx "npm exec" "npm x" "npm dlx" "pnpm exec" "pnpm dlx" \
  "yarn exec" "yarn dlx" "bun x" "bun exec" "bun dlx" "bundle exec"; do oh_want="$oh_want$oh_v=jest:suite|"; done
expect_eq "(s19c) both readers read every package runner through to its tool, from git-argv.sh's one table" \
  "$oh_want" "$(oh_runners)"
expect_eq "(s19d) …past options before and after the launch word, and under uv's two words" \
  'npm exec -p x=jest:suite|npx --yes=jest:suite|pnpm -C d exec=jest:suite|ruby -I lib -S=jest:suite|uv tool run=jest:suite|' \
  "$(oh_runners 'npm exec -p x jest' 'npx --yes jest' 'pnpm -C d exec jest' 'ruby -I lib -S jest' 'uv tool run jest')"
expect_eq "(s19e) …and a python module run or a text is no runner to the classifier" 'none none ' \
  "$(bash -c '. "$1/loader.sh" && . "$1/git-argv.sh" && . "$1/cmd-class.sh" || exit 9
     for c in "python -m jest" "npx -c \"jest a\""; do printf "%s " "$(cmd_class_lines "$c" | cut -f1)"; done' _ "$OH_LIB")"
expect_eq "(s18) the reader makes a segment of each body the shell runs, before the one holding it; a heredoc's text is none" \
  'git~log~-1|date|echo~$(git log -1)~`date`;cat|git~status' \
  "$(oh_argv 'echo "$(git log -1)" `date`');$(oh_argv $'cat <<EOF\ngit push origin main\nEOF\ngit status')"

section "§WHEN-TESTS-RUN: one source block states when a test runs, and no other page states it or the rule it replaced"
# fails-when: a sentence of the rule is spelled in a source other than its block, a page that needs the rule does not
# render the block, a page of the task's own names a label or a mark of the retired rule, or the search misses a planted copy.
WT_BLOCK="agents-src/blocks/when-tests-run.md"
WT_PAGES="skills/canonical-sdlc/dispatch.md payload/context/survival.md"
WT_SENTENCES=("A merge runs the quick checks and no test file" "runs the whole suite on the newest version with no result" "Only a version a whole run proved ships")
WT_OLD='Suites:|Re-executes:|regression-run --|waits-run|` · point`|` · reruns|unplanned-runs|budget:runs|overrun-runs'
WT_OLD_PAGES="agents-src/blocks agents-src/templates/test-runner.md.tmpl agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl agents-src/templates/skills/canonical-sdlc/dispatch.md.tmpl agents-src/templates/skills/canonical-sdlc/steps/2.md.tmpl agents-src/templates/skills/canonical-sdlc/steps/3.md.tmpl agents-src/templates/skills/canonical-sdlc/steps/5.md.tmpl agents-src/templates/skills/canonical-sdlc/steps/6.md.tmpl skills/canonical-sdlc/SKILL.md skills/canonical-sdlc/dispatch.md skills/canonical-sdlc/operational-rules.md skills/canonical-sdlc/steps/2.md skills/canonical-sdlc/steps/3.md skills/canonical-sdlc/steps/5.md skills/canonical-sdlc/steps/6.md skills/decision/SKILL.md skills/sitrep/SKILL.md agents payload/context"
wt_homes() {  # <root> <sentence> -> the sources and pages naming it, one a line
  ( cd "$1" && /usr/bin/grep -rlF -- "$2" agents-src skills agents payload/context ) | LC_ALL=C sort
}
for wt_i in 0 1 2; do
  expect_eq "(w1) sentence $wt_i is spelled in its block alone among the sources" "$WT_BLOCK" \
    "$(wt_homes "$REPO" "${WT_SENTENCES[$wt_i]}" | /usr/bin/grep '^agents-src/')"
  expect_eq "(w1) …and rendered into each page that needs the rule, and no other" "$(printf '%s\n' $WT_PAGES | LC_ALL=C sort | paste -sd' ' -)" \
    "$(wt_homes "$REPO" "${WT_SENTENCES[$wt_i]}" | /usr/bin/grep -v '^agents-src/' | paste -sd' ' -)"
done
expect_eq "(w2) the old rule's labels and marks stand on none of the task's pages" "" \
  "$( (cd "$REPO" && /usr/bin/grep -rnE -- "$WT_OLD" $WT_OLD_PAGES) | cut -d: -f1,2)"
WT_T="$SANDBOX/when"; mkdir -p "$WT_T/payload"; cp -R "$REPO/agents-src" "$REPO/skills" "$REPO/agents" "$WT_T/" 2>/dev/null; cp -R "$REPO/payload/context" "$WT_T/payload/"
printf '\n%s\n' "${WT_SENTENCES[0]}, and a copy of it." >> "$WT_T/agents-src/templates/skills/canonical-sdlc/steps/5.md.tmpl"
printf '\n%s\n' 'Suites: none' >> "$WT_T/skills/canonical-sdlc/steps/5.md"
expect_eq "(w3) a sentence planted in a copy of a source is found beside its block" "agents-src/blocks/when-tests-run.md agents-src/templates/skills/canonical-sdlc/steps/5.md.tmpl" \
  "$(wt_homes "$WT_T" "${WT_SENTENCES[0]}" | /usr/bin/grep '^agents-src/' | paste -sd' ' -)"
expect_eq "(w3) …and a retired label planted in a page is found by its page" "skills/canonical-sdlc/steps/5.md" \
  "$( (cd "$WT_T" && /usr/bin/grep -rlE -- "$WT_OLD" $WT_OLD_PAGES) | paste -sd' ' -)"
# fails-when: the clause lib/run.sh prints for a batch is reworded or the rule's pages reword their copy, so a page
# says when the whole run runs in other words than the tool; or a page that needs a part of the rule drops it.
wt_clause() {  # <setting> -> the code's clause for it, in a project with no command of its own
  bash -c '. "$1/loader.sh" && bionic_need run.sh plan_regression_clause && plan_regression_clause "$2" "$3"' _ "$REPO/payload/scripts/lib" "$1" "$SANDBOX"
}
wt_lacks() {  # <root> <words> <page>... -> the pages that do not hold the words
  local r="$1" w="$2" p; shift 2
  for p in "$@"; do /usr/bin/grep -qF -- "$w" "$r/$p" || printf '%s ' "$p"; done
}
WT_STEP0="skills/canonical-sdlc/steps/0.md"
expect_eq "(w4) the rule's pages hold the code's clause for a batch: $(wt_clause '<N>')" "" \
  "$(wt_c="$(wt_clause '<N>')"; wt_lacks "$REPO" "${wt_c:-no clause read}" $WT_PAGES)"
expect_eq "(w5) the configuration page names the three forms and the batch used when none is given" "|" \
  "$(wt_lacks "$REPO" 'regression: <no|end|merges>' "$WT_STEP0")|$(wt_lacks "$REPO" "$(. "$REPO/payload/scripts/lib/run.sh"; printf '%s merges when none is given' "$PLAN_REGRESSION_BATCH")" "$WT_STEP0")"
expect_eq "(w6) the rule's pages say no agent is started while one is due or running, and that one told so waits" "|" \
  "$(wt_lacks "$REPO" 'No agent is started while a whole run is due or running' $WT_PAGES)|$(wt_lacks "$REPO" 'looks for no other way to start' $WT_PAGES)"
sed 's/quiet machine/idle machine/g' "$REPO/payload/context/survival.md" > "$WT_T/payload/context/survival.md"
expect_eq "(w7) a page reworded away from the code's clause is named, its neighbour not" "payload/context/survival.md " \
  "$(cp "$REPO/skills/canonical-sdlc/dispatch.md" "$WT_T/skills/canonical-sdlc/"; wt_lacks "$WT_T" "$(wt_clause '<N>')" $WT_PAGES)"

section "§FORM-ONCE: each reviewer's page names the record check and states no rule of form (AC-18.2)"
# fails-when: a reviewer's role file, its checks or the severity scale lists a line the record check holds (the range,
# question, result, scope, `check:`, finding, `shown:`, `sentence:` or `restates:` line), or lacks the check's name; or the
# search misses a planted line. `call:`, `refutes:` and `unrun:` lines are not held by the check, so only a page states them.
OH_FORM_PAGES="agents/critic.md agents/auditor.md payload/context/checks-adversarial.md payload/context/checks-evidence.md payload/context/checks-structure.md payload/context/severity.md"
OH_FORM_ERE='^(reviewed|question|result|scope|check|findings?|shown|sentence|restates):|`(reviewed|question|result|scope|check|findings?|shown|sentence|restates):[ ]+<'
oh_form_sites() {  # <root> -> `<file>:<line>` of each line of a reviewer's page that states a line of the record
  local f
  for f in $OH_FORM_PAGES; do /usr/bin/grep -nE -- "$OH_FORM_ERE" "$1/$f" | cut -d: -f1 | sed "s|^|$f:|"; done
}
oh_form_names() {  # <root> -> the pages that do not name `record-check`
  local f out=""
  for f in $OH_FORM_PAGES; do /usr/bin/grep -qF 'record-check' "$1/$f" || out="$out $f"; done
  printf '%s' "${out# }"
}
OH_FORM_LINES="$(cat $(for f in $OH_FORM_PAGES; do printf '%s ' "$REPO/$f"; done) | /usr/bin/grep -c .)"
expect_true "(f1) the pages are read: $OH_FORM_LINES lines in six files" test "$OH_FORM_LINES" -ge 40
expect_eq "(f1) …and each names the record check" "" "$(oh_form_names "$REPO")"
expect_eq "(f2) no page states a line of the record the check holds" "" "$(oh_form_sites "$REPO")"
OH_FT="$SANDBOX/form"; mkdir -p "$OH_FT/agents" "$OH_FT/payload/context"
for oh_f in $OH_FORM_PAGES; do cp "$REPO/$oh_f" "$OH_FT/$oh_f"; done
printf '\n%s\n' 'check: <id> <PASS|FLAG|FAIL|n/a> <reason>' >> "$OH_FT/payload/context/checks-structure.md"
printf '\n%s\n' 'Write `reviewed: <a>..<b>` first.' >> "$OH_FT/agents/critic.md"
sed -i.bak 's/record-check/the check/g' "$OH_FT/agents/auditor.md"
expect_eq "(f3) a planted line in a copy is found by its file, and alone" \
  "agents/critic.md:$(/usr/bin/grep -c '' "$OH_FT/agents/critic.md")|payload/context/checks-structure.md:$(/usr/bin/grep -c '' "$OH_FT/payload/context/checks-structure.md")" \
  "$(oh_form_sites "$OH_FT" | LC_ALL=C sort | paste -sd'|' -)"
expect_eq "(f3) …and a page that lost the check's name is named" "agents/auditor.md" "$(oh_form_names "$OH_FT")"

section "§BUILDER-BAR: a build task is handed the checks its work is reviewed against, from the blocks the reviewers' pages render"
# fails-when: a sentence of a check is spelled in a source other than its block, the builders' page lacks a check or
# carries a reviewer's procedure, a reviewer's page loses its checks or its procedure, a builder's start is not pushed the
# page or another role's is, or the search misses a planted copy.
BB_Q=(adversarial structure evidence)
BB_CHECK=("Try to falsify the claim that this is ready to merge" "Is the change built from what already exists, and shaped well?" "Walk three levels, top-down")
BB_PROC=("read only how the pieces interact, not each piece again" "read only what the pieces duplicate between them" '`| AC | verdict |`')
BB_PAGE="payload/context/checks-build.md"
bb_homes() {  # <root> <sentence> -> the sources and pages naming it, one a line
  ( cd "$1" && /usr/bin/grep -rlF -- "$2" agents-src skills agents payload/context ) | LC_ALL=C sort
}
BB_LINES="$(/usr/bin/grep -c . "$REPO/$BB_PAGE" 2>/dev/null)"
expect_true "(b0) the builders' page is read: ${BB_LINES:-0} lines" test "${BB_LINES:-0}" -ge 20
for bb_i in 0 1 2; do
  bb_q="${BB_Q[$bb_i]}"
  expect_eq "(b1) the $bb_q check is spelled in its block alone among the sources" "agents-src/blocks/checks-$bb_q.md" \
    "$(bb_homes "$REPO" "${BB_CHECK[$bb_i]}" | /usr/bin/grep '^agents-src/')"
  expect_eq "(b1) …and rendered into its reviewer's page and the builders' page, and no other" "$(printf '%s\n' "payload/context/checks-$bb_q.md" "$BB_PAGE" | LC_ALL=C sort | paste -sd' ' -)" \
    "$(bb_homes "$REPO" "${BB_CHECK[$bb_i]}" | /usr/bin/grep -v '^agents-src/' | paste -sd' ' -)"
  expect_eq "(b2) the $bb_q procedure is spelled in its block alone among the sources" "agents-src/blocks/procedure-$bb_q.md" \
    "$(bb_homes "$REPO" "${BB_PROC[$bb_i]}" | /usr/bin/grep '^agents-src/')"
  expect_eq "(b2) …and rendered into its reviewer's page alone, never the builders'" "payload/context/checks-$bb_q.md" \
    "$(bb_homes "$REPO" "${BB_PROC[$bb_i]}" | /usr/bin/grep -v '^agents-src/' | paste -sd' ' -)"
done
BB_SID="6c85684c-9588-45a0-bd26-e8c46956c94f"; BB_REPO="$SANDBOX/build/repo"
mkdir -p "$BB_REPO/.bionic/tmp" && git -C "$BB_REPO" init -q 2>/dev/null
: > "$BB_REPO/.bionic/tmp/engaged-$BB_SID.state"; printf '# roster\n' > "$BB_REPO/.bionic/tmp/roster-$BB_SID.state"
bb_start() {  # <agent_type> -> the additionalContext the build registration pushes a start of that type
  jq -n --arg s "$BB_SID" --arg c "$BB_REPO" --arg t "$1" --arg a "a-build-$1" \
    '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c, agent_id:$a, agent_type:$t, hook_event_name:"SubagentStart"}' \
    | ( cd "$BB_REPO" && env CLAUDE_CODE_SESSION_ID="$BB_SID" CLAUDE_PROJECT_DIR= bash "$BIONIC_HOOKS_DIR/execution-recorder.sh" build 2>/dev/null ) \
    | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null
}
BB_IMPL="$(bb_start bionic:implementor)"; BB_SENIOR="$(bb_start bionic:senior-implementor)"
bb_has() {  # <pushed text> -> `yes` when it holds the three checks and none of the procedures
  local i out=yes
  for i in 0 1 2; do
    case "$1" in *"${BB_CHECK[$i]}"*) : ;; *) out=no ;; esac
    case "$1" in *"${BB_PROC[$i]}"*) out=no ;; esac
  done
  printf '%s' "$out"
}
expect_eq "(b3) a bionic:implementor start is pushed the three checks and no procedure…" "yes" "$(bb_has "$BB_IMPL")"
expect_eq "(b3) …and so is a bionic:senior-implementor's" "yes" "$(bb_has "$BB_SENIOR")"
expect_eq "(b3) …and no reviewer's, researcher's or runner's start is pushed anything" "||" \
  "$(bb_start bionic:critic)|$(bb_start bionic:researcher)|$(bb_start bionic:test-runner)"
expect_eq "(b3) …and hooks.json registers that start once, beside the questions'" "1|1" \
  "$(jq -r '[.hooks.SubagentStart[].hooks[].command | select(endswith("/execution-recorder.sh build"))] | length' "$BIONIC_HOOKS_DIR/hooks.json")|$(jq -r '[.hooks.SubagentStart[].hooks[].command | select(endswith("/execution-recorder.sh structure"))] | length' "$BIONIC_HOOKS_DIR/hooks.json")"
BB_O="$SANDBOX/over"; mkdir -p "$BB_O/payload"; cp -R "$REPO/hooks" "$BB_O/hooks" && cp -R "$REPO/payload/scripts" "$REPO/payload/context" "$BB_O/payload/"
head -c 9600 /dev/zero | tr '\0' 'x' >> "$BB_O/payload/context/checks-build.md"
BB_OVER="$(jq -n --arg s "$BB_SID" --arg c "$BB_REPO" '{session_id:$s, transcript_path:"/irrelevant.jsonl", cwd:$c, agent_id:"a-build-over", agent_type:"bionic:implementor", hook_event_name:"SubagentStart"}' \
  | ( cd "$BB_REPO" && env CLAUDE_CODE_SESSION_ID="$BB_SID" CLAUDE_PROJECT_DIR= bash "$BB_O/hooks/execution-recorder.sh" build 2>/dev/null ) \
  | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)"
expect_eq "(b3b) a page over the push limit is pushed as one line naming it, never cut" "1|0" \
  "$(printf '%s\n' "$BB_OVER" | /usr/bin/grep -c "^Read this file before anything else: .*/payload/context/checks-build.md$")|$(printf '%s' "$BB_OVER" | /usr/bin/grep -c 'xxxx')"
BB_T="$SANDBOX/buildbar"; mkdir -p "$BB_T/payload"; cp -R "$REPO/agents-src" "$REPO/skills" "$REPO/agents" "$BB_T/" 2>/dev/null; cp -R "$REPO/payload/context" "$BB_T/payload/"
printf '\n%s\n' "${BB_CHECK[1]}, and a copy of it." >> "$BB_T/agents-src/templates/implementor.md.tmpl"
sed 's/Walk three levels/Walk two levels/' "$BB_T/$BB_PAGE" > "$BB_T/page.new" 2>/dev/null && mv "$BB_T/page.new" "$BB_T/$BB_PAGE"
expect_eq "(b4) a check planted in a copy of a source is found beside its block" "agents-src/blocks/checks-structure.md agents-src/templates/implementor.md.tmpl" \
  "$(bb_homes "$BB_T" "${BB_CHECK[1]}" | /usr/bin/grep '^agents-src/' | paste -sd' ' -)"
expect_eq "(b4) …and a word changed in the builders' page leaves it out of that page's homes" "payload/context/checks-evidence.md" \
  "$(bb_homes "$BB_T" "${BB_CHECK[2]}" | /usr/bin/grep -v '^agents-src/' | paste -sd' ' -)"

section "§CARD-GONE: the card script is gone, and no line of code in the program or the tests names it"
# fails-when: the script that drew the cards is in the tree, or a program or test still runs or loads it.
CG_NAME="$(printf 'card.%s' sh)"
cg_names() {  # <root> <path>... -> each file whose code names the script, comments aside
  ( cd "$1" && shift && /usr/bin/grep -rnF --include='*.sh' -- "/$CG_NAME" "$@" 2>/dev/null ) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1 | LC_ALL=C sort -u
}
CG_T="$SANDBOX/card-gone"; mkdir -p "$CG_T/tests"
printf 'bash "$S/payload/scripts/%s" release\n' "$CG_NAME" > "$CG_T/tests/x.test.sh"; printf '# %s\n' "/$CG_NAME" > "$CG_T/tests/y.test.sh"
expect_eq "(cg1) a planted test that runs the script is named, one whose comment names it is not" "tests/x.test.sh" "$(cg_names "$CG_T" tests)"
expect_eq "(cg2) no file of the tree is the script, and no code names it" "|" \
  "$(cd "$REPO" && find hooks payload tests -name "$CG_NAME")|$(cg_names "$REPO" hooks payload tests)"

section "§README-REVIEWS: the README states no retired rule of approval or review (AC-30.1)"
# fails-when: the README caps fixes by a count, approves design and plan together, or has the person rule each finding.
rr() { tr -s '[:space:]' ' ' < "$1" | /usr/bin/grep -oE '^# bionic|fix-cap|single approval covering the design|you rule each finding' | paste -sd, -; }
printf 'a single approval\ncovering the design; you rule\neach finding; `fix-cap:`\n' > "$SANDBOX/rr"
expect_eq "(rr1) each is found, broken across lines too" "single approval covering the design,you rule each finding,fix-cap" "$(rr "$SANDBOX/rr")"
expect_eq "(rr2) the README is read and holds none" "# bionic" "$(rr "$REPO/README.md")"

finish
