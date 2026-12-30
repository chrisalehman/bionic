#!/bin/bash
# SESSION POKER — the tick that decides whether a dispatched session needs a nudge, and the run's verbs.
# [WALL: tests/session-poker.test.sh]
#
# Not a hook: run on demand, one question an invocation, holding no process open.
# `bash <plugin-root>/hooks/session-poker.sh <verb> …`, the verbs in `usage`. `<plugin-root>` is a
# placeholder: the model's shell has no CLAUDE_PLUGIN_ROOT, so the session carries the root resolved at engagement
# (lib/detect.sh `detect_plugin_root`).
#
# The tick is the watch's decision: hooks/watch.sh runs `tick --watch` between turns and wakes the model only when a
# pass names an act. `tick` reads one `verdict` over the roster and, for an UNMET row only, that row's `duration=`
# and `launched_at=`; MET, UNMET and STILL-LIVE are the verdict's judgment alone. It never stops, kills or notifies:
# it prints one decision line and the caller acts. An ACKED row is closed.
#
# DECISIONS, in precedence order:
#   DISARM   no OPEN row (every row MET, WAIVED or ACKED, or none), and the run delivered after this session bound
#   NOTIFY   an unacked UNMET row past its declared `duration=`; an unreadable duration or launch skips the row
#   QUIET    open rows, none for NOTIFY
#   ON-YOU   QUIET that only the person can end (hooks/poker/tick.sh `tick_waits_only_on_person`), with no new gate
#            request: `ON-YOU — the run waits only on you: <key> open <age>, holds <what>`
#
# Exit codes:
#   0 — every decision; NOTIFY prints decision=NOTIFY
#   2 — a usage error, or a refusal
#   3 — no session key (CLAUDE_CODE_SESSION_ID)
# `bind` answers about a write: 0 bound, or NOT-ENGAGED; 1 REFUSED, the operand is not one of this root's open runs;
# 2 the marker write failed, or a usage error; 3 no session key.
#
# The sweeper is found beside this script, never on PATH or an environment override.
set -u
# This script's own directory, so the usage names the copy invoked.
HOOK_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$(dirname "$0")"
# -- the library, through payload/scripts/lib/loader.sh. Fail open: the poker holds no authority, so a missing
# library is a tick that cannot answer, said in one line.
BIONIC_LIB_WANT="root.sh session.sh run.sh binding.sh patrol.sh resources.sh worktree.sh agents.sh roster.sh units.sh fill.sh observe.sh refuse.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
[ -n "$BIONIC_LIB" ] || loader_fail_open "session-poker"
. "$BIONIC_LIB/root.sh"
. "$BIONIC_LIB/session.sh"
. "$BIONIC_LIB/run.sh"
# The one readers of the integration branch (lib/plan.sh) and of the run's handoff (lib/handoff.sh).
# shellcheck source=/dev/null
. "$BIONIC_LIB/plan.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/handoff.sh"
. "$BIONIC_LIB/binding.sh"
. "$BIONIC_LIB/patrol.sh"
. "$BIONIC_LIB/resources.sh"
. "$BIONIC_LIB/worktree.sh"
. "$BIONIC_LIB/agents.sh"
# `roster_row` is the one writer of a `roster-state/v1` row.
. "$BIONIC_LIB/roster.sh"
# The one reader of `## Tasks`: this hook parses no plan table.
# shellcheck source=/dev/null
. "$BIONIC_LIB/units.sh"
# Readiness (`fill_ready_set`, `fill_step_token`): the stop wall's fill duty reads the same set.
# shellcheck source=/dev/null
. "$BIONIC_LIB/fill.sh"
# Sourced softly: a hook copy whose library lacks gate.sh says the gate is unreadable rather than failing to load.
bionic_need gate.sh gate_room
# shellcheck source=/dev/null
. "$BIONIC_LIB/observe.sh"
bionic_need fields.sh line_field_v
# The clock: `iso_now`, `iso_epoch`, `epoch_iso`, `file_mtime`, which prints nothing for a path it cannot stat.
bionic_need time.sh _time_epoch
# POKER_WORD: this script's path as one shell word, for a reader to paste.
# shellcheck source=/dev/null
. "$BIONIC_LIB/refuse.sh"
POKER_WORD="$(refuse_shell_word "${HOOK_DIR}/session-poker.sh")"

# The person's ledger, sourced softly: the tick opens and sends each gate request, approve and waive close one.
bionic_need owed.sh owed_send
# poker_owed_close <root> <key> <by> [<message>] -> always 0, prints nothing: the answer verb closes the item.
poker_owed_close() {
  declare -F owed_close >/dev/null 2>&1 || return 0
  OWED_ROOT="$1" owed_close "$2" "$3" "" "${4:-}" >/dev/null 2>&1
  return 0
}

POKER_DECISION_SCHEMA="poker-tick/v1"
# The default interval is the Patrol library's one constant, which every reader falls back to when `interval` refuses.
POKER_INTERVAL_DEFAULT="${PATROL_INTERVAL_DEFAULT}s"

# The schema hooks/landing-gate.sh writes and `adopt_copy_marker` relays; a suite holds the two lines equal.
SWEPT_SCHEMA="landing-swept/v1"

# The digest: a hash of the tick's decision, when that answer was first given, the band, and `duty=owed|none`,
# which no wall reads. A tick whose hash matches prints one line.
PATROL_DIGEST_SCHEMA="patrol-digest/v1"
# The hold's reason as every fix line prints it, quoted so a pasted line is one argument (lib/stop.sh
# `STANDDOWN_HOLDS` prints the same words).
HOLD_REASON_SLOT="'why it stays up'"

# adopt's schema, and the floor and cap its report tail is cut to: display constants that decide nothing.
ADOPT_SCHEMA="poker-adopt/v1"
ADOPT_TAIL_MIN=400
ADOPT_TAIL_CAP=2000

say()  { printf 'poker: %s\n' "$1"; }
die()  { printf 'poker: %s\n' "$1" >&2; DIE_SAID="${DIE_SAID:-$1}"; }  # DIE_SAID: the first refusal said
# THE LAST LINE OF A REFUSAL OF START, RULE AND AMEND IS `run: <command>`: the one a person pastes. A refusal that knows
# a better command than the verb's own form says it with die_run; the exit trap adds the form to any other non-zero exit.
RUN_SAID=""; RUN_DEFAULT=""
run_line() { RUN_SAID=1; printf 'run: %s\n' "$1" >&2; }
die_run() { die "$1"; run_line "$2"; }  # <the refusal> <the command to type>
run_last() { [ "$1" -eq 0 ] || [ -n "$RUN_SAID" ] || [ -z "$RUN_DEFAULT" ] || run_line "$RUN_DEFAULT"; }  # <exit status>
trap 'run_last $?' EXIT
# A record that cannot be read or written, or a library that cannot be loaded, is refused in one form by every verb, so
# each names what failed and the whole command to run again the same way. Each exits with its site's code, else 2.
poker_unread() {  # <what could not be read> <verb and arguments to run again> [exit code]
  die "REFUSED — $(bionic_unread "$1"), so nothing was written; run again: bash ${HOOK_DIR}/session-poker.sh $2"
  exit "${3:-2}"
}
poker_fold_unread() { poker_unread "the run's facts" "$@"; }  # <verb and arguments to run again> [exit code]
# An empty <verb> names no command to run again: the act is done, and only the fix <what> names mends its record.
poker_unwritten() {  # <what could not be written> <verb and arguments to run again, or empty> [exit code]
  die "REFUSED — $(bionic_unwritten "$1")${2:+; run again: bash ${HOOK_DIR}/session-poker.sh $2}"
  exit "${3:-2}"
}
poker_unloaded() {  # <the library or libraries> <verb and arguments to run again> [exit code]
  die "REFUSED — $(bionic_unloaded "$1"), then run again: bash ${HOOK_DIR}/session-poker.sh $2. Nothing was written."
  exit "${3:-2}"
}
poker_need() { bionic_need "$1" "$2" || poker_unloaded "lib/$1" "$3" "${4:-2}"; }  # <lib> <function> <verb to run again> [exit code]

# Every argument error exits 2. RA_USAGE is the verb's usage line, said by `usage` and `release-approval --help`.
DC_FORM="decisions put <D<n>|next> '<what is decided>' <row>…|--holds none --easy|--costly|--never '<why>' [--principle '<line>', left out only with --easy] --fact '<line>'…|--facts none --measure '<name>'… --option|--patch '<idea>' --answer '<answer>'… --recommends <k> --why '<line>' [--changed '<line>'] [--grants <k>=<approval>:<words>|<k>=raise:<allowance>:<n>|<k>=plan|<k>=release-over]…"
DC_YN="--yes '<what a yes does>' --no '<what a no leaves>' --recommends yes|no"
DC_YN_FORM="${DC_FORM%%--measure*}$DC_YN --why '<line>' [--changed '<line>'] [--grants yes=<grant>]…"
RA_USAGE="release-approval [--preview] [--against <key>]... [<plan>]   the release approval of the bound run: its decisions, then its facts, one a line; --against names a decision or finding the orchestrator recommends against its default, or a row or criterion it would fix first; --preview renders it whatever the facts and records nothing"
usage() {  # [message]
  [ $# -gt 0 ] && die "$1"
  die "Usage:"
  die "  bash ${HOOK_DIR}/session-poker.sh tick       one decision over this session's roster (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh interval    the configured poker interval, in seconds"
  die "  bash ${HOOK_DIR}/session-poker.sh tick --watch   one pass of the tick with no model: exit ${WATCH_RC_QUIET} quiet; exit ${WATCH_RC_OWED} with each act owed, its key first, one a line"
  die "  bash ${HOOK_DIR}/session-poker.sh duty       the whole reason of the duty the turn-end hook last named in this session (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh interval --watch   the configured watch interval, in seconds (watch-interval:, default ${WATCH_INTERVAL_DEFAULT}s, refused above ${WATCH_INTERVAL_MAX}s)"
  die "  bash ${HOOK_DIR}/session-poker.sh share [<n>] [reserve=<cores>]   print the machine's share (92 when none is set), the cores the person keeps (1 when none is set), the cores and the room; with <n> or reserve=<cores>, set it in the user-level file the gate reads"
  die "  bash ${HOOK_DIR}/session-poker.sh adopt [--why '<reason>']   every open row a PREDECESSOR session left on this project's rosters, each adoption one hand event with its reason (the predecessor's clear when none is given)"
  die "  bash ${HOOK_DIR}/session-poker.sh adopt --report-only   the same rows, with the adoption itself not taken (writes nothing)"
  die "  bash ${HOOK_DIR}/session-poker.sh sweep      delete every DEAD session's leftover state under this project's .bionic/tmp"
  die "  bash ${HOOK_DIR}/session-poker.sh sweep --report-only   the same files, listed, with nothing deleted"
  die "  bash ${HOOK_DIR}/session-poker.sh sweep --window   defer a dead session whose own newest file is younger than the poker interval"
  die "  bash ${HOOK_DIR}/session-poker.sh bind <plan>   name the open run this session is working (rewrites its binding)"
  die "  bash ${HOOK_DIR}/session-poker.sh extend <name> <reason> [--to <duration>]   re-open a MET row for <name>, or give a live one more time: a fresh row goes on the roster, launched now, so the next tick reads it live again; --to sets the expected time from now (90m, 2h), and without it the old time runs again from now"
  die "  bash ${HOOK_DIR}/session-poker.sh rule <writer> ['<text>' --cause '<why>' --belongs '<where>' --adds <minutes> [--kept '<why the design it names does not fit>'] [--starter person]]   record a binding call for a live writer once the second opinion is asked, --adds the whole minutes it adds to the run (an objection writes nothing and exits 1; --kept records the call over it): pushed with its next tool result, and its commit and ready refused until it is shown; --starter person records it in the person's name, with how to undo it"
  die "  bash ${HOOK_DIR}/session-poker.sh rulings <writer>   each ruling of that writer: recorded, pushed=, and unread or shown= (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh task-add <id> [--born …]   record the birth of row <id>, which an edit of the bound plan wrote first ($PLAN_EDIT_HOW); task-add --findings <record> births a row per finding of one review the policy makes a fix, once its section answers it, and prints the rows still owed: the row is read back and judged as a row born mid-run, one born event is appended, and the plan is not written; a short row is refused with the lines it would accept; --born <record>#<n>[,…] names the findings the row fixes; --born regression:<name> marks a row born of the regression's red in that test; --born <record>#<n> --judged '<why>' fixes a finding outside fix-policy: on the orchestrator's call; --born … --call '<what changed in the approach>' --cause '<why>' --belongs '<where>' registers a fourth fix on one file on the orchestrator's call, once the second opinion is asked (a call that names this row, so its size cell is the minutes it adds, and --adds is refused) (an objection refuses it; --kept '<why>' keeps the call over it); a row registered already is refused, and changed by plan-amend and approve plan; task-add <id> --drop --why '<why>' says that a pending row's work is no longer owed: one drop event with the why given, the plan not written"
  die "  bash ${HOOK_DIR}/session-poker.sh diagnose <question> '<what the next fix changes>' --cause '<the cause behind the failures>' --belongs '<where it belongs>' --missed '<why the last attempt missed it>' --adds <minutes> [--kept '<why the design it names does not fit>']   record the orchestrator's diagnosis of a question whose confirming read failed, once the second opinion is asked (an objection refuses it): the fixes of that read's findings are born only after it, and each carries it; past the loop's passes the next is the person's approve raise passes --to <n>"
  die "  bash ${HOOK_DIR}/session-poker.sh start <id> [<name>] [--role <role>]   start row <id>, written into the bound plan first: its birth (as task-add), its brief (as brief) and its tree (spawn-worktree.sh create --for the name), then the Agent call printed whole and the one task-list entry it owes; an act that stands is kept, and a tree the row recorded is marked for the name"
  die "  bash ${HOOK_DIR}/session-poker.sh amend <name> [--files+ <path>]... --reason <why>   widen a live row's contract: a successor row, judged by the dispatch grammar, and a grant of the added files with its reason, which every later brief of the row carries"
  die "  bash ${HOOK_DIR}/session-poker.sh current <N> [--check]   advance the run's step: judged as a commit at <N> would be, then one step event in the run's log, the plan unwritten (9 is close-out's); --check (5-8) runs the judgment, appends nothing, and answers would advance or would refuse on its first line, exiting 0 on either answer"
  die "  bash ${HOOK_DIR}/session-poker.sh judge <N> [<N>…]   the advance's judgment for each step from 5 to 8 in one process: what current <N> --check prints for each, each closed by judged <N> exit <rc>, the step's code (1 would refuse), which is what a caller reads; appends nothing; exits 0 when every step answered, else the highest code a step gave"
  die "  bash ${HOOK_DIR}/session-poker.sh order <words>   record the user's order, its words: an order event in the bound run's log, else a line in record/orders.log; while it stands tests/run.sh starts no suite"
  die "  bash ${HOOK_DIR}/session-poker.sh order lift   end the open order: an order: lifted line with the time"
  die "  bash ${HOOK_DIR}/session-poker.sh instruct <words> | lift I<n> | dispose I<n> mechanism T<n>|requirement REQ-<n>|carried <path>|file [--starter person]   a standing instruction of the run, its words, signed by the orchestrator, or by the person with --starter person, as a lift and a file home are: every agent started after it is handed it, and the close holds while one has no home"
  die "  bash ${HOOK_DIR}/session-poker.sh standing [rule <words> | permit <words> --act <act> --on <thing> | give approval:<name>[,<name>…] | lift <n>]   alone, list what stands; rule records a ruling of the person's for this run in their words, asking nothing; permit records, on their yes at Claude Code's prompt, that BIONIC_RULING=standing.<n> before that act on that thing runs it unasked; give asks an early yes naming each approval and the rows that wait on it; approve standing.<n> records the reply"
  die "  bash ${HOOK_DIR}/session-poker.sh approve <name>   record the user's approval <name> as one approval in the run's log: a name a row reads, plan at Step 3, a T4 criterion the user confirms, or copy:<id>, and closes its ask; approve <name> --undo cancels it; approve D<n> --option <k> rules the decision on the person's option and approves it; approve raise <allowance> --to <n> --adds <minutes> (the whole minutes the raise adds) raises it to n; live-spend alone asks by prompt; approve size-room --to <n> records the room"
  die "  bash ${HOOK_DIR}/session-poker.sh put step0|step1|step2|plan   run every check the step's approval needs, print its facts and open its ask at its document's sum; approve <name> checks again; step2 asks a fresh model about the design first, and its objection holds both until the design changes or is kept: put step2 --kept '<why the design it names does not fit>'; put again it is asked about what changed since it was last read, and put step2 --whole asks about the whole of it"
  die "  bash ${HOOK_DIR}/session-poker.sh override <regression|rigor|design-interview|design> <value> | <setting> --undo   record the person's choice of a setting on the lead's word: one override event naming the git user, and the header lines it stands behind printed for an ordinary edit (design-waived: in the spec); the plan's shape refuses such lines unless they are the newest event's; --undo cancels it"
  die "  bash ${HOOK_DIR}/session-poker.sh plan-amend --why '<reason>'   show the change to the approved plan, edited first with the ordinary tools, and ask it as the plan's approval again: prints the difference from the kept approved text and opens the ask, adopting nothing; approve plan, on the person's reply typed after it, adopts the plan as shown, cancels the approval before it and keeps the amended text as approved; a change that moves an allowance or a starts-raise: ceiling the approved plan states is refused, and one the plan never stated, a starts-raise: line for a command it never named among them, is added"
  die "  bash ${HOOK_DIR}/session-poker.sh bypass '<what was done>' --why '<reason>'   declare an act taken by hand: one hand event naming it and the reason"
  die "  bash ${HOOK_DIR}/session-poker.sh end   end the bound run: one abandon event, which asks nothing, since reopen undoes it"
  die "  bash ${HOOK_DIR}/session-poker.sh reopen   open this session's ended run again: each end cancelled, so it reads as before"
  die "  bash ${HOOK_DIR}/session-poker.sh withdraw <row>   take the row's landing off the line, with who took it off; it does not land"
  die "  bash ${HOOK_DIR}/session-poker.sh check-from [<commit>]   the commit, the working head unless named, judges every landing and release check after it: one approval of key judge in the run's log naming the git user, on the person's word"
  die "  bash ${HOOK_DIR}/session-poker.sh reviews-part <id>   the integrate row's render, before its push and pull request: the release entry's ### The reviews from the plan's review and waiver lines, committed on the working branch and named in the landing record (never pushed)"
  die "  bash ${HOOK_DIR}/session-poker.sh release <version>   the bound run's release, one act: the release approved at the working head, the working branch pushed to origin and the request opened against the integration branch through gh, recorded as a published event of part pr; refused for a version the plan does not name, an unproven version, a failing review or an unread change; at a head already published it does nothing; a failed push or request exits 4 with the cause and opens an ask for the user. release [<version>] --by-hand <address>: the same for a request opened by hand, nothing pushed and no host called; no version when the plan names none"
  die "  bash ${HOOK_DIR}/session-poker.sh correction   a change past the release approval keeps it: lines of this release's entry in CHANGELOG.md alone, with prose elsewhere; one correction event naming both heads and the file; release carries it with no new approval; code, a test, configuration or a line of another entry is refused by its path"
  die "  bash ${HOOK_DIR}/session-poker.sh pr-facts   the bound run's pull request facts, printed from the reader and never typed: ## Testing, ## Review, ## Known limits and ## Decision records, the four sections publish puts after the orchestrator's ## Summary, ## What changed and ## Upgrade notes from record/<wave>/pr-summary.md (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh known-limits-part <id>   the entry row's render (doc or integrate): the release entry's ### Known limits from the plan's deferrals, each its stated sentence, committed on the working branch and named in the landing record (never pushed)"
  die "  bash ${HOOK_DIR}/session-poker.sh proof-add <regression|review|task|walk> <evidence>   record a proof in the run's log, naming the head its evidence read; proof-add regression <log> [<log>…] takes one log or several, each opening head=<40-hex> dirty=0 and ending rc=0"
  die "  bash ${HOOK_DIR}/session-poker.sh proof-add inherited <suite>   run that suite file, red in the regression's whole run, at the plan's base in a scratch tree: red there too is inherited debt, written as an inherited: line; green there is a regression, refused"
  die "  bash ${HOOK_DIR}/session-poker.sh proof-add review <record> --question <evidence|adversarial|structure> --reader <roster name>   record a review: the review proof with the question, reviewer, result and scope"
  die "  bash ${HOOK_DIR}/session-poker.sh proof-add walk <record>   register the walk: its | AC | verdict | why | table and one verdict: line, read as the critic's; one walk proof and one proof naming each CONFIRMED criterion go to the run's log, the plan unwritten; a record that leaves out a criterion the standing walk confirms is refused; one ev=walk line goes to the landing record"
  die "  bash ${HOOK_DIR}/session-poker.sh proof-add criterion <AC-id> <record>   prove one criterion from one record of five flush-left lines, criterion:, head:, target:, measured: and result:; the target is the approved Test design row's, and the verb compares the figures itself; a criterion a review refuted is refused"
  die "  bash ${HOOK_DIR}/session-poker.sh measure-again   measure the time limits the proven version missed again, once, in pairs with the last release; the tick does it otherwise"
  die "  bash ${HOOK_DIR}/session-poker.sh record-check <record> [<evidence|adversarial|structure>]   hold a review, walk or verdict record to the form proof-add holds it to, or a cuts record (record/<wave>/cuts.md) to its cut and rewrite lines' forms and red logs, and write nothing: a path, or one under the docs root (record/<wave>/<file>.md); the question defaults to the record's own question: line; a review's reader, head and calls, and a walk's criteria, are held only at registration"
  die "  bash ${HOOK_DIR}/session-poker.sh waive <evidence|adversarial|structure|all> --why '<reason>'   waive that question, or all three, at the working head, one waiver event each in the run's log, on the person's word; one whose review found a fault is released over by a decision, --grants <k>=release-over"
  die "  bash ${HOOK_DIR}/session-poker.sh waive <AC-id> --why '<reason>'   waive that criterion: one waiver event naming it in the run's log, which discharges it; it goes on the person's word"
  die "  bash ${HOOK_DIR}/session-poker.sh release-check   run .bionic/config.yaml's release-check: command from the last release to the working head; record its log and a kind=check proof line, result=fail on a non-zero exit"
  die "  bash ${HOOK_DIR}/session-poker.sh regression-run   the follower's state: the newest version, the newest proven one and the follower that runs the project's whole run (the whole suite, or its regression-command) when regression: says; it starts nothing (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh finding-move <record>#<n> <fix|defer> --why '<why>' ['<sentence>'] [--starter person]   call a cause to be fixed or to ship, a finding event in the run's log with the least a fix costs now; yours, or with --starter person theirs, who alone ship an S1, a harm by plain mistake or an unmet criterion; it prints the move back"
  die "  bash ${HOOK_DIR}/session-poker.sh finding-move <record>#<n> fixed <row>   name the ## Tasks row that fixed a finding, landed before the review or after it, as a finding event in the run's log"
  die "  bash ${HOOK_DIR}/session-poker.sh landing-report [--rows] [--hand-holds [--since <ISO>] [--until <ISO>]] [<plan>]   the run's landings, waits and runs, folded from its landing record and the gate's requests; --rows adds a line per landed row; --hand-holds adds the count of escape-hatch uses by kind, folded from the lines their verbs wrote, over the window from the plan's approval to delivered:, or the window --since and --until name, and the window's two ends"
  die "  bash ${HOOK_DIR}/session-poker.sh landing-report --scorecard [<plan>]   the run's scorecard: human stops on the autonomous half, agent minutes after the final reply, the widest landing and human-wait minutes, each against its target, then the sheet's pace, correctness and waste (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh release-note [--at <commit>] [--on <ISO-UTC>] [<plan>]   the release entry's ### The landing numbers block: landing-report --rows over the landing record as it stood at the instant, naming the working head (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh sitrep [--line] [<plan>]   the situation report's fact sheet: one fact per line, <key>: <value> — the run, the steps, every task with its state, the metrics in numbers, each goal's status, the predicted close and its arithmetic, every ask open on the run's register with what it holds, and every review; the model reads it and tells the user where the run stands in its own words; --line prints the watch's status, <k> of <m> tasks · owed: <n> on you · <m> on events · close <time> (closes the asks of decisions the ledger ruled)"
  die "  bash ${HOOK_DIR}/session-poker.sh account [<plan>]   where a run's time went, open or finished: twelve figures, one a line, <key>: <value> — <what it measures> · from: <n> <events>, counted from the run's log and its plan alone; a figure the log never recorded says so; with no plan, the bound run, else the last closed one (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh stop-run <name|run id|request id> --why '<reason>' [--report-only] [--machine <caller>]   stop a detached run: TERM its process group, then KILL every group below it still alive; records rc=137 when it wrote no end. A gate request id: ends the request (by=<session> why=<reason>) and TERMs its holder's group. A name: every test run of that agent of this session, never a landing. Each way one hand event, what=stop-run with its reason, goes to the bound run's log, unless --machine names the tool's own caller (close-out's sweep, stopped), whose stop is no act by hand; with no reason the stop is refused and nothing is sent"
  die "  bash ${HOOK_DIR}/session-poker.sh asks close <key> --why '<reason>'   close any open question of the bound run's register with a reason, free: the question's kind has its own closing command (the sheet's ask-closes: line), and this closes one whose answer no verb reads or whose cause is gone; opening the question again undoes it"
  die "  bash ${HOOK_DIR}/session-poker.sh answer <KIND> [<subject>…] --why '<reason>'   answer the alert of that kind and subjects in this session's last tick or pass: it is owed no more while its facts are the same, and the next change of them raises it again; a STANDDOWN answered keeps the agent up, its stop unordered"
  die "  bash ${HOOK_DIR}/session-poker.sh ${RA_USAGE}"
  die "  bash ${HOOK_DIR}/session-poker.sh handoff ['<purpose>'] < sections   write the handoff document, .bionic/docs/record/handoffs/<date>-<slug>.md, bound or not: the kind line, the title, Summary, Goal, State (computed), Findings, Decisions, Ruled out, Open, Suggested skills and Next (composed, on stdin), the resume line last; prints the path and the resume line; bound, one handoff event in the run's log names the file, and the plan is never written"
  die "  bash ${HOOK_DIR}/session-poker.sh resume <handoff.md>   the one door: engage this session when it is not, bind the plan the file names, adopt and tick; print the run in a dozen lines (bound, step, agents running, landed since, owed now, watch) and the path of the recap file holding the rest (task-list:, settled:, open:, the step file). A closed or no-run file binds nothing"
  die "  bash ${HOOK_DIR}/session-poker.sh promote <adr|design|requirement> <path>   copy one durable record into the project's tracked home (docs-tracked: in .bionic/config.yaml, docs/ when absent) as <home>/<kind>s/<name>, the run number dropped from the name; a plan, a log or a run record is refused and nothing is copied"
  die "  bash ${HOOK_DIR}/session-poker.sh decisions [--all]   the bound run's rulings, D<n> · \"<reply>\" · <who> <date> · <title>, from record/<wave>/design-ledger.md and the run's log as one list; --all: every run's, keyed by wave, with the ADRs (read-only)"
  die "  bash ${HOOK_DIR}/session-poker.sh ${DC_FORM}   during a run, append the decision's put to the run's log by its parts, each a line of words with no Markdown mark, no longer than decision-line: in .bionic/config.yaml, 160 characters where none is set: how hard the choice is to undo, at one of three levels, the principle, which only an easy one leaves out, up to three facts that would change the answer, two to four measures of 24 characters, two options or more, each with an answer to every measure, --patch one that patches, the recommendation and its reason, and from the second round what changed, in 60 characters; next takes the next free number; ask it with its option numbers as the answers, the recommended first; ruling option k performs every grant it carries, a raise by printing its command, which asks, and plan by adopting the change plan-amend showed; print its wait line, what an hour's wait moves, from the rows the put names as held, the tasks that read approval:D<n> and the longest chain, then the frame to show the person; one act that waits on a go-ahead takes $DC_YN in place of the measures and options"
  die "  bash ${HOOK_DIR}/session-poker.sh decisions rule D<n> --option <k>|--yes|--no   during a run, append the ruling of the person's option k, one its ask states, who gave it and their approval of D<n>, to the run's log and close the ask; a release approval's reply rules through the same writer; a decision already ruled is refused; decisions put D<n> again puts its newest put again, which undoes the ruling; rule D<n> --reframe <words> records the person's rejection of the question, which then comes back in new words"
  die "  bash ${HOOK_DIR}/session-poker.sh decisions open | rule --all D<n>.<round>=<k>…   every open decision, those that hold work first, and each other question that waits on the person; rule --all records one reply to all, whole or not at all"
  die "  bash ${HOOK_DIR}/session-poker.sh brief <row> [<name>]   render the dispatch brief of that plan row into record/<wave>/briefs/<name>.md (<name> the agent's, else the fill's for the row): the scaffold from the row, the judgment from the task's own section of the plan, the review range, Questions and Lands-red from the reader; it never rewrites a brief it did not render, and never changes the plan"
  exit 2
}

ruling_flags() {  # <args>... -> RULE_PARTS, RULE_REST; lib/roster.sh `ruling_call` checks the facts, --adds the minutes too
  RULE_PARTS=(); RULE_REST=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --kept) { [ $# -ge 2 ] && [ -n "${2//[[:space:]]/}" ]; } || usage "$VERB --kept takes why the design the objection names does not fit." ;;
      --cause|--belongs|--adds) [ $# -ge 2 ] || usage "$VERB $1 takes a value." ;;
      *) RULE_REST+=("$1"); shift; continue ;;
    esac
    RULE_PARTS+=("${1#--}=$(ruling_clean "$2")"); shift 2
  done
}

[ $# -ge 1 ] || usage "a verb is required."
# A verb's old spelling is refused; lib/alias.sh names the new one.
POKER_ARGS=("$@")
VERB="$1"; shift
case "$VERB" in
  start) RUN_DEFAULT="bash ${HOOK_DIR}/session-poker.sh start <id>" ;;
  rule) RUN_DEFAULT="bash ${HOOK_DIR}/session-poker.sh rule <writer> '<text>' --cause '<why>' --belongs '<where>' --adds <minutes>" ;;
  amend) RUN_DEFAULT="bash ${HOOK_DIR}/session-poker.sh amend <name> --files+ <path> --reason '<why>'" ;;
esac
if declare -F alias_gone >/dev/null 2>&1 && alias_gone verb "$VERB"; then die "REFUSED — $ALIAS_GONE_SAID. Nothing was run."; exit 1; fi
# The verb's old name runs as release-approval and says so. RR_OLD_VERB is the one spelling of the old name, which
# the readers of pages written under it use.
RR_OLD_VERB="review-results"
if [ "$VERB" = "$RR_OLD_VERB" ]; then die "$RR_OLD_VERB is now release-approval"; VERB="release-approval"; fi

# `--report-only` (adopt, sweep) writes nothing; `--window` (sweep) defers a dead session whose newest file is
# younger than the poker interval; `bind` takes one required operand. A stray argument is a usage error.
ADOPT_REPORT_ONLY=no
ADOPT_WHY=""
SWEEP_REPORT_ONLY=no
SWEEP_WINDOWED=no
BIND_ARG=""
case "$VERB" in
  adopt)
    while [ $# -gt 0 ]; do
      case "$1" in
        --report-only) [ "$ADOPT_REPORT_ONLY" = no ] || usage "adopt takes at most one flag of each kind."; ADOPT_REPORT_ONLY=yes; shift ;;
        --why) [ $# -ge 2 ] && [ -z "$ADOPT_WHY" ] || usage "adopt --why takes the reason, once."; ADOPT_WHY="$2"; shift 2 ;;
        *) usage "unknown flag for adopt: $1" ;;
      esac
    done
    case "$ADOPT_WHY" in *$'\n'*|*$'\r'*|*'|'*) usage "adopt --why takes one line, without a '|'." ;; esac
    ;;
  sweep)
    # A repeated flag is refused as at most one flag, the wording tests/session-sweep.test.sh holds.
    if [ $# -gt 2 ]; then
      usage "sweep takes at most two flags, and at most one flag of each kind."
    fi
    while [ $# -gt 0 ]; do
      case "$1" in
        --report-only)
          [ "$SWEEP_REPORT_ONLY" = no ] || usage "sweep takes at most one flag of each kind (repeated: --report-only)."
          SWEEP_REPORT_ONLY=yes
          ;;
        --window)
          [ "$SWEEP_WINDOWED" = no ] || usage "sweep takes at most one flag of each kind (repeated: --window)."
          SWEEP_WINDOWED=yes
          ;;
        *) usage "unknown flag for sweep: $1" ;;
      esac
      shift
    done
    ;;
  bind)
    # No operand is a refusal, never an unbind: engagement owns writing `plan=none`.
    if [ $# -ne 1 ] || [ -z "$1" ]; then
      usage "bind takes exactly one argument: the plan this session is working."
    fi
    BIND_ARG="$1"
    ;;
  # The name and the reason are required: an extension with no reason leaves the roster unable to say what the agent
  # does. `--to <duration>` is the new expected time from now, read the way the tick reads a row's `duration=`.
  extend)
    EXTEND_TO=""
    if [ $# -eq 4 ] && [ "$3" = --to ]; then
      EXTEND_TO="$4"
      [ -n "$EXTEND_TO" ] && parse_seconds "$EXTEND_TO" >/dev/null \
        || usage "extend --to takes a time the watch can read, such as 90m or 2h: '$4' is not one."
      set -- "$1" "$2"
    fi
    if [ $# -ne 2 ] || [ -z "$1" ] || [ -z "$2" ]; then
      usage "extend takes the name to re-open and the reason, then optionally --to <the new expected time, from now>."
    fi
    EXTEND_NAME="$1"
    EXTEND_REASON="$2"
    ;;
  # rule <writer> <text> <facts>. --starter person rules in the person's name.
  rule)
    RULE_PERSON=""; RULE_TEXT=""
    if [ $# -lt 1 ] || [ -z "${1//[[:space:]]/}" ]; then
      usage "rule takes the writer's roster name, then the call's text, --cause and --belongs, optionally --kept '<why>' and --starter person."
    fi
    RULE_WRITER="$1"; shift
    case "${1---}" in --*) ;; *) RULE_TEXT="$1"; shift ;; esac
    ruling_flags "$@"
    set -- ${RULE_REST[@]+"${RULE_REST[@]}"}
    while [ $# -gt 0 ]; do
      case "$1" in
        --starter) [ "${2:-}" = person ] || usage "rule --starter takes person."; RULE_PERSON=yes ;;
        *) usage "unknown argument for rule: $1" ;;
      esac
      shift 2
    done
    ;;
  rulings)
    { [ $# -eq 1 ] && [ -n "${1//[[:space:]]/}" ]; } || usage "rulings takes exactly one argument: the writer's roster name."
    RULE_WRITER="$1"
    ;;
  # diagnose <question> '<text>' <facts>: the call's facts as rule takes them, and --missed.
  diagnose)
    { [ $# -ge 2 ] && [ -n "${1//[[:space:]]/}" ] && [ -n "${2//[[:space:]]/}" ]; } \
      || usage "diagnose takes the question, what the next fix changes, --cause, --belongs, --missed and --adds, optionally --kept '<why>'."
    DG_Q="$1"; DG_TEXT="$2"; DG_MISSED=""; shift 2
    ruling_flags "$@"
    set -- ${RULE_REST[@]+"${RULE_REST[@]}"}
    while [ $# -gt 0 ]; do
      case "$1" in
        --missed) { [ $# -ge 2 ] && [ -n "${2//[[:space:]]/}" ]; } || usage "diagnose --missed takes why the last attempt missed the cause."
                  DG_MISSED="$2"; shift 2 ;;
        *) usage "unknown argument for diagnose: $1" ;;
      esac
    done
    [ -n "$DG_MISSED" ] || usage "diagnose takes --missed '<why the last attempt missed it>'."
    ;;
  # task-add <id>: the row an edit wrote first, read back. --born, last, names what it was born of: `review S<n>
  # <on|off>`; `<record>#<n>[,…]`, the findings it answers; `own`; or `regression:<name>`. A malformed value is
  # the usage error; whether the birth is admitted is the verb's refusal (1).
  task-add)
    TA_BORN=""; TA_BORN_IDS=""; TA_BORN_SUITE=""; TA_DROP=""; TA_JUDGED=""; TA_CALL=""; TA_CALL_FACTS=(); TA_WHY=""; TA_FINDINGS=""
    case "${1:-}" in --findings) [ $# -eq 2 ] && [ -n "$2" ] || usage "task-add --findings takes one review record."
      TA_FINDINGS="$2"; set -- "$2" ;; esac
    # --call '<what changed in the approach>' with --cause, --belongs and, over an objection, --kept, anywhere: the
    # orchestrator's call that registers a fourth fix on one file, through lib/roster.sh `ruling_call`.
    ruling_flags "$@"; set -- ${RULE_REST[@]+"${RULE_REST[@]}"}
    TA_CALL_FACTS=(${RULE_PARTS[@]+"${RULE_PARTS[@]}"}); RULE_REST=()
    case " ${TA_CALL_FACTS[*]-} " in *" adds="*) usage "task-add takes no --adds: the row's size cell is the minutes its call adds." ;; esac
    while [ $# -gt 0 ]; do
      case "$1" in
        --call) { [ $# -ge 2 ] && [ -n "${2//[[:space:]]/}" ]; } || usage "task-add --call takes what changed in the approach."
                TA_CALL="$(ruling_clean "$2")"; shift 2 ;;
        --why) { [ $# -ge 2 ] && [ -n "${2//[[:space:]]/}" ]; } || usage "task-add --why takes the reason why the row is dropped."
                TA_WHY="$(ruling_clean "$2")"; shift 2 ;;
        *) RULE_REST+=("$1"); shift ;;
      esac
    done
    set -- ${RULE_REST[@]+"${RULE_REST[@]}"}
    if [ -n "$TA_CALL" ]; then
      TA_HAS=""
      for TA_KV in ${TA_CALL_FACTS[@]+"${TA_CALL_FACTS[@]}"}; do case "$TA_KV" in cause=?*|belongs=?*) TA_HAS="$TA_HAS ${TA_KV%%=*}" ;; esac; done
      case "$TA_HAS" in *cause*belongs*|*belongs*cause*) ;; *) usage "task-add: --call takes --cause '<why>' and --belongs '<where>'." ;; esac
    elif [ "${#TA_CALL_FACTS[@]}" -gt 0 ]; then
      usage "task-add: --cause, --belongs and --kept go with --call '<what changed in the approach>'."
    fi
    # --judged, last, takes the orchestrator's why for a finding outside fix-policy:.
    case "${*: -1}" in --judged) usage "task-add: --judged takes the orchestrator's why: the call that fixes a finding outside fix-policy:." ;; esac
    if [ $# -ge 2 ] && [ "${*: -2:1}" = "--judged" ]; then
      TA_JUDGED="${*: -1}"
      case "$TA_JUDGED" in ''|*'|'*|*$'\n'*|*$'\r'*) usage "task-add: --judged takes the orchestrator's why, not empty and holding no | or line break." ;; esac
      set -- "${@:1:$(($# - 2))}"
    fi
    # --drop, last: the run's log keeps why the work is no longer owed, so it takes --why.
    if [ $# -ge 2 ] && [ "${*: -1}" = "--drop" ]; then
      TA_DROP=yes
      [ -n "$TA_WHY" ] || usage "task-add --drop takes --why '<why>': why the row's work is no longer owed."
      set -- "${@:1:$(($# - 1))}"
    fi
    case "${*: -1}" in --born) usage "task-add: --born takes a value: the findings the row answers, <record>#<n>[,<record>#<n>…], 'review S<n> <on|off>', the reviewer's rating, own, the orchestrator's own call, or regression:<name>, the test whose regression red the row fixes." ;; esac
    if [ $# -ge 2 ] && [ "${*: -2:1}" = "--born" ]; then
      TA_BORN="${*: -1}"
      case "$TA_BORN" in *:*) if declare -F alias_gone >/dev/null 2>&1 && alias_gone born-operand "${TA_BORN%%:*}:"; then die "REFUSED — $ALIAS_GONE_SAID. The plan is unchanged."; exit 1; fi ;; esac
      case "$TA_BORN" in
        'review S'[1-4]' on'|'review S'[1-4]' off'|own) : ;;
        regression:*)
          TA_BORN_SUITE="${TA_BORN#regression:}"; TA_BORN=""
          case "$TA_BORN_SUITE" in *[[:cntrl:]]*) TA_BORN_SUITE="" ;; esac
          [ -n "$TA_BORN_SUITE" ] || usage "task-add: --born '${*: -1}' names no test; write regression:<name>, the test's name as written, with no control character, whose regression red the row fixes." ;;
        *)
          TA_BORN_IDS="$TA_BORN"; TA_BORN=""
          case "$TA_BORN_IDS" in
            *[[:space:]]*|,*|*,|*,,*) usage "task-add: --born '$TA_BORN_IDS' is neither findings nor a rating; write <record>#<n>[,<record>#<n>…], or 'review S<n> <on|off>', n 1 to 4." ;;
          esac
          for TA_BID in $(printf '%s' "$TA_BORN_IDS" | tr ',' ' '); do
            case "$TA_BID" in
              ?*#[1-9]|?*#[1-9]*[0-9]) case "${TA_BID##*#}" in *[!0123456789]*) TA_BID="" ;; esac ;;
              *) TA_BID="" ;;
            esac
            [ -n "$TA_BID" ] || usage "task-add: --born '$TA_BORN_IDS' is neither findings nor a rating; write <record>#<n>[,<record>#<n>…], or 'review S<n> <on|off>', n 1 to 4."
          done ;;
      esac
      set -- "${@:1:$(($# - 2))}"
    fi
    [ -z "$TA_WHY" ] || [ -n "$TA_DROP" ] || usage "task-add: --why gives a drop's reason: write it with --drop."
    [ -z "$TA_CALL" ] || [ -n "$TA_BORN$TA_BORN_IDS$TA_BORN_SUITE" ] \
      || usage "task-add: --call admits a fourth fix: write it with --born <record>#<n>[,…], 'review S<n> <on|off>', own or regression:<name>."
    [ -z "$TA_JUDGED" ] || [ -n "$TA_BORN_IDS" ] || usage "task-add: --judged names a finding the row fixes: write it with --born <record>#<n>[,<record>#<n>…]."
    if [ $# -ne 1 ]; then
      usage "task-add takes the id of a row an edit of the plan has written ($PLAN_EDIT_HOW), then optionally --born <record>#<n>[,…], --born 'review S<n> <on|off>', --born own or --born regression:<name>. A review row's questions are written in its task cell, ' · questions: <q>[,<q>]'."
    fi
    TA_ID="$1"
    ;;
  # amend: --files+ adds one and repeats; --reason is required. Additions are held newline-joined, since an empty
  # array is unbound under set -u in bash 3.2. A change the row already holds is the verb's refusal (1).
  amend)
    if [ $# -lt 1 ] || [ -z "$1" ]; then
      usage "amend takes a name, then --files+ additions and --reason."
    fi
    AMEND_NAME="$1"; shift
    AMEND_FILES=""; AMEND_REASON=""; AMEND_BY=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --files+|--reason|--by)
          if [ $# -lt 2 ] || [ -z "$2" ]; then usage "amend: $1 takes a value."; fi
          case "$2" in --*) usage "amend: $1 takes a value, and got the flag $2." ;; esac
          case "$1" in
            --files+)  AMEND_FILES="${AMEND_FILES}$2"$'\n' ;;
            --reason)  AMEND_REASON="$2" ;;
            # --by names who widened the row: the Bash wall stages a writer's own Files amend with `--by writer`.
            --by)
              [ "$2" = writer ] || usage "amend: --by takes only writer, and got $2."
              AMEND_BY="$2" ;;
          esac
          shift 2 ;;
        *) usage "unknown argument for amend: $1" ;;
      esac
    done
    [ -n "$AMEND_REASON" ] || usage "amend takes --reason <why>: the roster says why a contract changed."
    [ -n "$AMEND_FILES" ] || usage "amend changes nothing without --files+."
    ;;
  # THE INTEGRATE ROW'S RENDER OF THE ENTRY'S REVIEWS: the row id alone; the head is the working branch's.
  reviews-part)
    [ $# -eq 1 ] && [ -n "$1" ] || usage "reviews-part takes one argument: the integrate row's id."
    PV_ID="$1"
    ;;
  # THE RELEASE: the version named, which must be the plan's; the branch, its head and the base are the plan's.
  # An address holds only what a shell passes whole: its merge is printed to be pasted.
  release)
    RL_SAID="$*"; RL_VER=""; RL_URL=""
    [ "${1:-}" = --by-hand ] || { case "${1:-}" in ''|*[!0-9A-Za-z.+-]*) usage "release takes the version, as the plan's release: names it." ;; esac; RL_VER="$1"; shift; }
    if [ $# -gt 0 ]; then
      [ $# -eq 2 ] && [ "$1" = --by-hand ] && case "$2" in *[!0-9A-Za-z:/._~%+-]*) false ;; http://?*|https://?*) ;; *) false ;; esac \
        || usage "--by-hand takes the pull request's address, http:// or https://, and nothing after it."
      RL_URL="$2"
    fi
    ;;
  pr-facts)
    [ $# -eq 0 ] || usage "pr-facts takes no argument: it prints the bound run's facts."
    ;;
  correction)
    [ $# -eq 0 ] || usage "correction takes no argument: it goes on the user's word."
    ;;
  # THE ENTRY ROW'S RENDER OF THE KNOWN LIMITS: the row id alone; the head is the working branch's.
  known-limits-part)
    [ $# -eq 1 ] && [ -n "$1" ] || usage "known-limits-part takes one argument: the doc or integrate row's id."
    PV_ID="$1"
    ;;
  # `current <N> --check`: the flag after the step, for 5 to 8, asks the advance without writing.
  current)
    { [ $# -eq 1 ] || [ $# -eq 2 ]; } && [ -n "$1" ] \
      || usage "current takes the step number (0-8) to move to, and --check after a step from 5 to 8 to ask without writing."
    case "$1" in
      9|9a|9b|[0-8]|[0-8][ab]) : ;;
      *) usage "current: '$1' is not a step number (0-8); current: is a step number at every scale." ;;
    esac
    PV_KEY="$1"; PV_CHECK=""
    if [ $# -eq 2 ]; then
      [ "$2" = --check ] || usage "current: '$(printf '%s' "${2:0:24}" | tr -d '[:cntrl:]')' is not --check, the one word current takes after the step."
      case "$1" in
        [5-8]|[5-8][ab]) PV_CHECK=1 ;;
        *) usage "current $1 --check: the check-only advance is for steps 5 to 8." ;;
      esac
    fi
    ;;
  # THE JUDGE ASKED DIRECTLY: one or more steps from 5 to 8, each judged as `current <N> --check` judges it.
  judge)
    [ $# -ge 1 ] || usage "judge takes one or more step numbers from 5 to 8, each judged as current <N> --check judges it."
    for _pv_n in "$@"; do
      case "$_pv_n" in
        [5-8]|[5-8][ab]) : ;;
        *) usage "judge: '$(printf '%s' "${_pv_n:0:24}" | tr -d '[:cntrl:]')' is not a step from 5 to 8, the steps the check-only advance judges." ;;
      esac
    done
    PV_KEY="$1"; PV_CHECK=1
    ;;
  # A key's shape is the usage error (2); whether it names anything on the page is the verb's refusal (1).
  release-approval)
    RR_PREVIEW=no; RR_AGAINST=""; RR_ARG=""
    while [ $# -gt 0 ]; do
      case "$1" in
        -h|--help) printf 'poker: %s\n' "$RA_USAGE"; exit 0 ;;
        --preview) [ "$RR_PREVIEW" = no ] || usage "release-approval takes --preview once."; RR_PREVIEW=yes ;;
        --against)
          case "${2:-}" in
            approve:?*|waive:?*|row:?*|finding:?*) RR_AGAINST="${RR_AGAINST}$2"$'\n'; shift ;;
            *) usage "release-approval --against takes one key: approve:<name>, waive:<question>, row:<AC or row id> or finding:<record>#<n>." ;;
          esac ;;
        -*) usage "release-approval takes --preview, --against <key> and at most one plan." ;;
        *) [ -z "$RR_ARG" ] || usage "release-approval takes at most one plan."; RR_ARG="$1" ;;
      esac
      shift
    done
    ;;
  # The name's letters are spelled out: a range is a collation range under a UTF-8 locale.
  approve)
    AP_RAISE=""; AP_NUM=""; AP_ADDS=""; AP_UNDO=""; AP_OPT=""
    # A raise names no task, so it states the whole minutes it adds; the new value, like the room, is the person's
    # choice on the command. Dollars add no minutes.
    if [ "${1:-}" = raise ]; then
      [ "${2:-}:$#" != live-spend:4 ] || set -- "$@" --adds 0
      [ $# -eq 6 ] && [ "$3" = --to ] && [ "$5" = --adds ] && case "$4:$6" in *[!0-9:]*|:*|*:) false ;; esac \
        && bionic_need plan-read.sh allowance_raised && allowance_raised "$2" \
        || usage "approve raise takes an allowance the raise verb moves, $(allowance_raised 2>/dev/null | paste -sd, - | sed 's/,/, /g'), --to <its new value> and --adds <the minutes it adds>, both whole numbers; live-spend, in dollars, needs no --adds."
      AP_RAISE="$2"; AP_NUM="$4"; AP_ADDS="$6"; set -- raise
    elif [ "${1:-}" = size-room ]; then
      [ $# -eq 3 ] && [ "$2" = --to ] && case "$3" in ''|*[!0-9]*) false ;; esac || usage "approve size-room takes --to <the room>, a whole number."
      AP_NUM="$3"; set -- size-room
    elif [ $# -eq 2 ] && [ "$2" = --undo ]; then AP_UNDO=yes
    elif [ $# -eq 3 ] && [ "$2" = --option ] && case "$1:$3" in D[1-9]*:[1-9]*) case "${1#D}$3" in *[!0-9]*) false ;; esac ;; *) false ;; esac; then AP_OPT="$3"
    elif [ $# -ne 1 ] || [ -z "$1" ]; then
      usage "approve takes the approval's name alone, or with --undo to take it back, or a decision D<n> with --option <k>."
    fi
    [ "$1" != release ] || usage "approve release is no verb: release <version> approves it, pushes the branch and opens its pull request in one act."
    case "$1" in
      copy:????????????) case "${1#copy:}" in *[!0123456789abcdef]*) false ;; esac ;;
      [ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789]*)
        case "$1" in *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]*) false ;; esac ;;
      *) false ;;
    esac || usage "approve: '$1' is not an approval name: a letter or a digit, then letters, digits, '.', '_' or '-'; or copy:<12-hex>."
    AP_NAME="$1"; AP_REPLY=""; AP_WHY=""
    ;;
  put)
    PUT_KEPT=""; PUT_WHOLE=""
    if [ $# -eq 2 ] && [ "$1 $2" = "step2 --whole" ]; then PUT_WHOLE=yes; set -- step2; fi
    if [ $# -eq 3 ] && [ "$1 $2" = "step2 --kept" ]; then PUT_KEPT="$(ruling_clean "$3")"; [ -z "$PUT_KEPT" ] || set -- step2; fi
    [ $# -eq 1 ] && case "$1" in step0|step1|step2|plan) true ;; *) false ;; esac \
      || usage "put takes one step: step0, step1, step2 or plan; step2 also --whole, or --kept '<why the design the objection names does not fit>'."
    PUT_NAME="$1"
    ;;
  override)
    OV_UNDO=""; OV_VAL=""
    if [ $# -eq 2 ] && [ "$2" = --undo ] && plan_override_words "$1" >/dev/null; then OV_SET="$1"; OV_UNDO=yes
    else { [ $# -eq 2 ] && OV_WORDS=" $(plan_override_words "$1") " && case "$1:$OV_WORDS" in regression:*) plan_regression_ok "$2" ;; *" $2 "*) ;; *) false ;; esac; } \
      || usage "override takes a setting and a value it takes ($(for OV_SET in regression rigor design-interview design; do printf '%s: %s; ' "$OV_SET" "$(plan_override_words "$OV_SET")"; done | sed 's/; $//')); or a setting and --undo."
    OV_SET="$1"; OV_VAL="$2"; fi
    ;;
  plan-amend)
    { [ $# -eq 2 ] && [ "$1" = --why ] && [ -n "$2" ] && AM_WHY="$2"; } || usage "plan-amend takes --why '<reason>' and no other words: it shows the change and asks it; the person's reply, typed after that, is recorded by approve plan."
    ;;
  bypass)
    [ $# -eq 3 ] && [ "$2" = --why ] && [ -n "${1//[[:space:]]/}" ] && [ -n "${3//[[:space:]]/}" ] \
      || usage "bypass takes '<what was done>' --why '<reason>'."
    case "$1$3" in *$'\n'*|*$'\r'*|*'|'*) usage "bypass takes one line, no '|'." ;; esac
    BY_ACT="$1"; BY_WHY="$3"
    ;;
  measure-again)
    [ $# -eq 0 ] || usage "measure-again takes no words: the tool reads the times itself."
    ;;
  end|reopen)
    [ $# -eq 0 ] || usage "$VERB takes no words: it acts on this session's run."
    ;;
  withdraw)
    [ $# -eq 1 ] && case "$1" in ''|*[!A-Za-z0-9._-]*) false ;; esac || usage "$VERB takes the plan row's id, as T7."
    QA_ROW="$1"
    ;;
  check-from)
    [ $# -le 1 ] && case "${1:-}" in *[[:space:]]*) false ;; esac || usage "check-from takes no words, only optionally a commit the working head holds."
    CF_AT="${1:-}"
    ;;
  # instruct | lift I<n> | dispose I<n> <home>, the homes the usage line names; --starter person signs it as theirs
  instruct)
    IN_BY=orchestrator; IN_A=()
    while [ $# -gt 0 ]; do
      case "$1" in --starter) [ "${2:-}" = person ] || usage "instruct --starter takes person."; IN_BY=""; shift ;; *) IN_A+=("$1") ;; esac
      shift
    done
    set -- ${IN_A[@]+"${IN_A[@]}"}
    IN_ACT=given; IN_ID=""; IN_TO=""; IN_REF=""; IN_SAID=yes; IN_WORDS="$*"
    case "${1:-}" in
      lift) [ $# -eq 2 ] || usage "instruct lift takes the instruction's id, as in: instruct lift I1."
        IN_ACT=lifted; IN_ID="$2" ;;
      dispose) IN_ACT=disposed; IN_ID="${2:-}"; IN_TO="${3:-}"; IN_REF="${4:-}"; IN_SAID=""
        case "$#:$IN_TO:$IN_REF" in 4:mechanism:T[0-9]*|4:requirement:REQ-[0-9]*|4:carried:*[![:space:]]*) ;; 3:file:) IN_SAID=yes ;;
          *) usage "instruct dispose takes the id and its home: mechanism T<n>, requirement REQ-<n>, carried <path>, or file." ;; esac ;;
      *) [ -n "${IN_WORDS//[[:space:]]/}" ] || usage "instruct takes the instruction's words; or lift or dispose." ;;
    esac
    case "$IN_ACT:$IN_ID" in given:|*:I[1-9]*) ;; *) usage "instruct: '$IN_ID' is not an instruction's id: I<n>, as in I1." ;; esac
    case "${IN_ID#I}" in *[!0-9]*) usage "instruct: '$IN_ID' is not an instruction's id: I<n>, as in I1." ;; esac
    [ -n "$IN_SAID$IN_BY" ] || usage "instruct dispose takes --starter person with the home file alone."
    case "$IN_REF$IN_WORDS" in *$'\n'*|*$'\r'*) usage "instruct takes one line." ;; esac
    ;;
  standing)
    SG_ACT="${1:-list}"; SG_ARG="${*:2}"; SG_OPS=("${@:2}")
    case "$#:$SG_ACT:$SG_ARG" in *$'\n'*|*$'\r'*) false ;; 0:*|2:give:*|2:lift:*|*:rule:*[![:space:]]*|*:permit:*) ;; *) false ;; esac \
      || usage "standing takes rule <words> on one line, permit <words> --act <act> --on <thing>, give <scope>, lift <n>, or nothing: the list."
    ;;
  order)
    OR_LIFT=""; OR_WORDS="$*"
    case "$#:${1:-}:$OR_WORDS" in 1:lift:*) OR_LIFT=yes ;; *:lift:*) usage "order lift takes no words." ;; *$'\n'*|*$'\r'*) usage "order takes one line." ;;
      *:*:*[![:space:]]*) ;; *) usage "order takes the order's words, or lift." ;; esac
    ;;
  # proof-add <kind> <evidence>: the head is the one the evidence names, never an operand. A review may add
  # `--question <q> --reader <name>`, both or neither, in either order.
  proof-add)
    PF_USAGE="proof-add takes two arguments, <regression|review|task|walk> <evidence path, read from the docs root: record/<file>>, and for a review two flags more: proof-add review <record> --question <evidence|adversarial|structure> --reader <roster name> (the head is the one the evidence names, the head= line of a run log or the end of the reviewed: a..b line of a review, never an operand); proof-add regression takes one log or several, proof-add regression <log> [<log>…], each opening head=<40-hex> dirty=0 and ending rc=0; proof-add walk <record> [--environments <name>[,<name>…]] takes the walk's record, its head the one its head: line names, else the working head, and the environments it covered; proof-add criterion <AC-id> <record>, which proves one criterion; or proof-add inherited <suite file name>, which runs that suite at the plan's base-sha: in a scratch tree."
    if [ $# -lt 2 ] || [ -z "$1" ] || [ -z "$2" ]; then usage "$PF_USAGE"; fi
    # Several logs, each its own operand, newline-joined in PF_EVIDS.
    PF_AC=""; if [ "$1" = criterion ]; then [ $# -eq 3 ] || usage "$PF_USAGE"; PF_AC="$2"; set -- "$1" "$3"; fi
    PF_KIND="$1"; PF_EVID="$2"; PF_EVIDS="$2"; PF_QUESTION=""; PF_READER=""; PF_ENVS=""; shift 2
    if declare -F alias_gone >/dev/null 2>&1 && alias_gone proof-kind "$PF_KIND"; then die "REFUSED — $ALIAS_GONE_SAID. No proof was written."; exit 1; fi
    while [ $# -gt 0 ]; do
      case "$1" in
        --question) [ $# -ge 2 ] && [ -n "$2" ] && [ -z "$PF_QUESTION" ] || usage "$PF_USAGE"; PF_QUESTION="$2"; shift 2 ;;
        --reader)   [ $# -ge 2 ] && [ -n "$2" ] && [ -z "$PF_READER" ] || usage "$PF_USAGE"; PF_READER="$2"; shift 2 ;;
        --environments) [ $# -ge 2 ] && [ "$PF_KIND" = walk ] && [ -z "$PF_ENVS" ] || usage "$PF_USAGE"
          case "$2" in ''|*[!A-Za-z0-9._,\ -]*) usage "$PF_USAGE" ;; esac; PF_ENVS="$2"; shift 2 ;;
        -*|'') usage "$PF_USAGE" ;;
        *$'\n'*) usage "$PF_USAGE" ;;
        *[!0123456789abcdefABCDEF]*|*/*) [ "$PF_KIND" = regression ] || usage "$PF_USAGE"; PF_EVIDS="$PF_EVIDS
$1"; shift ;;
        *) usage "$PF_USAGE" ;;   # a bare hex word is a head, and a head is never an operand
      esac
    done
    if [ -n "$PF_QUESTION$PF_READER" ]; then
      { [ -n "$PF_QUESTION" ] && [ -n "$PF_READER" ] && [ "$PF_KIND" = review ]; } || usage "$PF_USAGE"
    fi
    # inherited takes a suite's file name, so its line and the path it runs hold nothing else.
    if [ "$PF_KIND" = inherited ]; then
      case "${PF_EVID##*/}" in ''|*[!A-Za-z0-9._-]*) usage "$PF_USAGE" ;; esac
    fi
    ;;
  # waive <question|AC-id> --why '<reason>': it goes on the person's word, so the reason is theirs.
  waive)
    [ $# -eq 3 ] && [ "$2" = --why ] && [ -n "${3//[[:space:]]/}" ] && case "$1" in ''|*[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]*) false ;; esac \
      || usage "waive takes the question (evidence, adversarial, structure or all) or a criterion, then --why '<reason>'."
    WV_Q="$1"; WV_WHY_RAW="$3"
    ;;
  # finding-move <record>#<n> fix|defer --why <why> [<sentence>] [--starter person], the sentence a deferral's;
  # fixed|carried <row>, the row that fixed it or whose landing closes it; stated <sentence>, which moves nothing.
  # Any other shape is the usage error; a row the table does not carry is the verb's refusal (1).
  finding-move)
    FM_USAGE="finding-move takes <record>#<n>, fix or defer, --why '<reason>', for defer optionally its sentence, and --starter person for the person's call; or <record>#<n>, fixed, and the row that fixed it; or <record>#<n>, carried, and the row whose landing closes it; or <record>#<n>, stated, and its Known-limits sentence."
    FM_ROW=""; FM_SENT_RAW=""; FM_WHY_RAW=""; FM_BY=orchestrator
    case "${2:-}" in
      stated) [ $# -eq 3 ] && [ -n "${3//[[:space:]]/}" ] || usage "$FM_USAGE"; FM_SENT_RAW="$3"; set -- "$1" "$2" ;;
      defer|fix)
        FM_ID="$1"; FM_TO="$2"; shift 2
        while [ $# -gt 0 ]; do
          case "$1" in --why) FM_K=FM_WHY_RAW; shift ;; --starter) [ "${2:-}" = person ] || usage "$FM_USAGE"; FM_BY=""; shift 2; continue ;; --*) usage "$FM_USAGE" ;; *) FM_K=FM_SENT_RAW ;; esac
          [ $# -gt 0 ] && [ -n "${1//[[:space:]]/}" ] && [ -z "${!FM_K}" ] && [ "$FM_K:$FM_TO" != FM_SENT_RAW:fix ] || usage "$FM_USAGE"
          printf -v "$FM_K" %s "$1"; shift
        done
        [ -n "$FM_WHY_RAW" ] || usage "$FM_USAGE"
        set -- "$FM_ID" "$FM_TO" ;;
      fixed|carried)
        [ $# -eq 3 ] || usage "$FM_USAGE"
        case "$3" in T[0123456789]*) : ;; *) usage "$FM_USAGE" ;; esac
        case "${3#T}" in *[!0123456789]*) usage "$FM_USAGE" ;; esac
        FM_ROW="$3" ;;
      *) usage "$FM_USAGE" ;;
    esac
    case "$1" in
      *?#[0123456789]*) : ;;
      *) usage "finding-move: '$1' is not <record>#<n>." ;;
    esac
    case "${1##*#}" in *[!0123456789]*) usage "finding-move: '$1' is not <record>#<n>." ;; esac
    FM_ID="$1"; FM_TO="$2"
    ;;
  # record-check <record> [<question>]: the record's form is the verb's refusal (1).
  record-check)
    RK_USAGE="record-check takes the record's path and, optionally, the question it answers (evidence, adversarial or structure), as in: record-check record/wave-01-x/critic-structure.md structure."
    { [ $# -ge 1 ] && [ $# -le 2 ] && [ -n "$1" ]; } || usage "$RK_USAGE"
    [ -z "${2:-}" ] || { bionic_need proof.sh proof_question_ok && proof_question_ok "$2"; } || usage "$RK_USAGE"
    RK_REC="$1"; RK_Q="${2:-}"
    ;;
  release-check)
    [ $# -eq 0 ] || usage "release-check takes no arguments: it runs from the nearest tag reachable from the plan's integration-branch that is a proper ancestor of the working head (else its base-sha) to that head."
    ;;
  regression-run) [ $# -eq 0 ] || usage "regression-run takes no argument: it prints the follower's state, and the follower alone runs the whole run." ;;
  tick|interval)
    [ $# -eq 0 ] || { [ $# -eq 1 ] && [ "$1" = --watch ]; } || usage "$VERB takes no arguments, or --watch."
    ;;
  duty) [ $# -eq 0 ] || usage "$VERB takes no arguments." ;;
  # A third operand, or one given twice, is the usage error; a value's shape is the verb's refusal.
  share)
    [ $# -le 2 ] || usage "share takes at most two arguments: the share to set, 1 to 100, and reserve=<cores>."
    SH_SET=no; SH_ARG=""; SH_RSET=no; SH_RES=""
    for SH_A in "$@"; do
      case "$SH_A" in
        reserve=*) [ "$SH_RSET" = no ] || usage "share takes reserve=<cores> once."
                   SH_RSET=yes; SH_RES="${SH_A#reserve=}" ;;
        *) [ "$SH_SET" = no ] || usage "share takes one share, 1 to 100."
           SH_SET=yes; SH_ARG="$SH_A" ;;
      esac
    done
    ;;
  # `--rows` and `<plan>`, in either order: the plan serves a caller whose binding is gone.
  release-note) : ;;
  landing-report)
    LR_ROWS=no; LR_HH=no; LR_SC=no; LR_ARG=""; LR_SINCE=""; LR_UNTIL=""
    # A window end is an ISO-UTC instant; any other value is the usage error, never an open end.
    while [ $# -gt 0 ]; do
      _lr_a="$1"; shift
      case "$_lr_a" in
        --rows) [ "$LR_ROWS" = no ] || usage "landing-report takes --rows once."; LR_ROWS=yes ;;
        --hand-holds) [ "$LR_HH" = no ] || usage "landing-report takes --hand-holds once."; LR_HH=yes ;;
        --scorecard) [ "$LR_SC" = no ] || usage "landing-report takes --scorecard once."; LR_SC=yes ;;
        --since|--until)
          case "${1:-}" in
            [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) : ;;
            *) usage "landing-report $_lr_a takes an ISO-UTC instant, as 2026-10-20T16:43:24Z." ;;
          esac
          if [ "$_lr_a" = --since ]; then [ -z "$LR_SINCE" ] || usage "landing-report takes --since once."; LR_SINCE="$1"
          else [ -z "$LR_UNTIL" ] || usage "landing-report takes --until once."; LR_UNTIL="$1"; fi
          shift ;;
        -*) usage "landing-report takes the flags --rows and --hand-holds (with --since and --until), and at most one plan." ;;
        *) [ -z "$LR_ARG" ] || usage "landing-report takes the flags --rows and --hand-holds (with --since and --until), and at most one plan."; LR_ARG="$_lr_a" ;;
      esac
    done
    [ "$LR_SC" = no ] || { [ "$LR_ROWS" = no ] && [ "$LR_HH" = no ]; } || usage "landing-report takes --scorecard alone, with at most one plan."
    { [ -z "$LR_SINCE" ] && [ -z "$LR_UNTIL" ]; } || [ "$LR_HH" = yes ] || usage "landing-report takes --since and --until only with --hand-holds: they bound its window."
    ;;
  # sitrep [--line] [<plan>]: the fact sheet, or the watch's status line. Without a plan, the bound run. Any other word
  # is the usage error (2).
  sitrep)
    SR_LINE=no; SR_ARG=""; _sr_n=0; _sr_first=""
    for _sr_a in "$@"; do
      case "$_sr_a" in
        --line) [ "$SR_LINE" = no ] || usage "sitrep takes --line once."; SR_LINE=yes ;;
        -*) usage "sitrep: unknown flag '$(printf '%s' "${_sr_a:0:24}" | tr -d '[:cntrl:]')'; it takes --line, and at most one plan." ;;
        *) _sr_n=$((_sr_n + 1)); [ -n "$_sr_first" ] || _sr_first="$_sr_a"; SR_ARG="$_sr_a" ;;
      esac
    done
    [ "$_sr_n" -le 1 ] || usage "sitrep: unknown word '$(printf '%s' "${_sr_first:0:24}" | tr -d '[:cntrl:]')'; it takes --line, and at most one plan."
    ;;
  account)
    [ $# -le 1 ] || usage "account takes at most one plan."
    AC_ARG="${1:-}"
    case "$AC_ARG" in -*) usage "account takes no flag, and at most one plan." ;; esac
    ;;
  # asks close <key> --why '<reason>': one open question closed, the reason one line with no '|'.
  asks)
    AK_KEY=""; AK_WHY=""
    [ "${1:-}" = close ] || usage "asks takes close, a key and --why: asks close <key> --why '<reason>'."
    shift
    while [ $# -gt 0 ]; do
      case "$1" in
        --why) [ $# -ge 2 ] || usage "asks close --why takes the reason, one line."; AK_WHY="$2"; shift 2 ;;
        -*) usage "asks close takes one key and --why '<reason>'." ;;
        *) [ -z "$AK_KEY" ] || usage "asks close takes one key."; AK_KEY="$1"; shift ;;
      esac
    done
    [ -n "$AK_KEY" ] || usage "asks close takes the key of the open question, as the sheet's ask: line names it."
    case "$AK_KEY" in ''|*[!A-Za-z0-9:._-]*|*:) usage "asks close: '$(printf '%s' "${AK_KEY:0:40}" | tr -d '[:cntrl:]')' is no key; a key is <kind>:<id>." ;; *:*) ;; *) usage "asks close: '$AK_KEY' is no key; a key is <kind>:<id>." ;; esac
    case "$AK_WHY" in *[![:space:]]*) ;; *) usage "asks close says why: --why '<reason>'." ;; esac
    case "$AK_WHY" in *$'\n'*|*$'\r'*|*'|'*) usage "asks close --why takes one line, without a '|'." ;; esac
    ;;
  answer)
    AN_KIND="${1:-}"; AN_SUBJ=""; AN_WHY=""; [ $# -eq 0 ] || shift
    while [ $# -gt 0 ]; do
      case "$1" in --why) [ $# -ge 2 ] || usage "answer --why takes the reason."; AN_WHY="$2"; shift 2 ;;
        *) AN_SUBJ="${AN_SUBJ:+$AN_SUBJ }$1"; shift ;; esac
    done
    case "$AN_KIND" in ''|-*|*[!A-Za-z?-]*) usage "answer takes the alert's kind first, as its line names it (WIDTH, STANDDOWN, NOT-LANDED…)." ;; esac
    case "$AN_SUBJ" in *[!A-Za-z0-9_.:,/\ -]*) usage "answer: '$(printf '%s' "${AN_SUBJ:0:40}" | tr -d '[:cntrl:]')' is no subject; give the alert's subjects as its line names them." ;; esac
    case "$AN_WHY" in *[![:space:]]*) ;; *) usage "answer says why: --why '<reason>'." ;; esac
    case "$AN_WHY" in *$'\n'*|*$'\r'*|*'|'*) usage "answer --why takes one line, without a '|'." ;; esac
    ;;
  # stop-run <name|run id|log path> [--report-only].
  stop-run)
    SR_ARG=""; SR_REPORT_ONLY=no; SR_WHY=""; SR_MACHINE=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --report-only) SR_REPORT_ONLY=yes; shift ;;
        --why) [ $# -ge 2 ] || usage "stop-run --why takes the reason, one line."; SR_WHY="$2"; shift 2 ;;
        --machine) case "${2:-}" in [a-z]*) SR_MACHINE="${2//[!a-z-]/}"; shift 2 ;; *) usage "stop-run --machine takes the caller's name, as close-out." ;; esac ;;
        -*) usage "stop-run takes one name, run id or gate request id, and at most --report-only, --machine <caller> and --why '<reason>'." ;;
        *) [ -z "$SR_ARG" ] || usage "stop-run takes one name."; SR_ARG="$1"; shift ;;
      esac
    done
    [ -n "$SR_ARG" ] || usage "stop-run takes the name of a roster row (or a run id, or a gate request id) whose run to stop."
    case "$SR_WHY" in *$'\n'*|*$'\r'*|*'|'*) usage "stop-run --why takes one line, without a '|'." ;; esac
    case "$SR_REPORT_ONLY:$SR_WHY" in
      yes:*|*:*[![:space:]-]*) ;;
      *) die "REFUSED — stop-run stops a run by hand, and says why: --why '<what went wrong, what the tool lacked>'. Nothing was stopped."; exit 2 ;;
    esac
    ;;
  # At most one operand, the purpose; the sections come on stdin, and a flag is the usage error (2).
  handoff)
    HO_ARG_PATH=""
    while [ $# -gt 0 ]; do
      case "$1" in
        -*) usage "handoff takes at most one operand, the purpose, and its composed sections on stdin: handoff ['<purpose>'] <<'HANDOFF' … HANDOFF." ;;
        *) { [ -z "$HO_ARG_PATH" ] && [ -n "$1" ]; } || usage "handoff takes at most one operand: the purpose, quoted as one word."
           HO_ARG_PATH="$1"; shift ;;
      esac
    done
    ;;
  # The handoff file, absolute or relative to the root or the docs root; what it names is the verb's refusal.
  resume)
    { [ $# -eq 1 ] && [ -n "$1" ]; } || usage "resume takes exactly one argument: the handoff file, as in: resume .bionic/docs/record/<wave>/handoff.md."
    RS_ARG="$1"
    # An absolute file names its own project; the shell's folder decides nothing.
    case "$RS_ARG" in /*) [ ! -d "${RS_ARG%/*}" ] || cd "$(project_root "${RS_ARG%/*}")" 2>/dev/null || true ;; esac
    ;;
  # THE PROMOTION. Exactly two operands: the kind and the record's path.
  promote)
    { [ $# -eq 2 ] && [ -n "$1" ] && [ -n "$2" ]; } || usage "promote takes exactly two arguments: the kind (adr, design or requirement) and the record's path, as in: promote adr adrs/<epic>/adr-<n>-<title>.md."
    PR_KIND="$1"; PR_ARG="$2"
    ;;
  # THE REGISTER. At most one flag, --all.
  decisions)
    DC_ALL=no DC_PUT="" DC_TITLE="" DC_HOLDS="" DC_RULE="" DC_REPLY="" DC_OWN="" DC_GRANT="" DC_REC="" DC_PARTS=()
    if [ $# -eq 1 ] && [ "$1" = --all ]; then DC_ALL=yes
    elif [ $# -eq 1 ] && [ "$1" = open ]; then DC_ALL=open
    elif [ $# -ge 2 ] && [ "$1 $2" = "rule --all" ]; then
      shift 2; DC_ALL=rule_all DC_PARTS=("$@")
      for p in "${@:-}"; do [[ "$p" =~ ^D[1-9][0-9]*[.][1-9][0-9]*=([1-9][0-9]*|yes|no)$ ]] || usage "decisions rule --all takes each as D<n>.<round>=<k>, yes or no: D4.1=1 D5.2=yes."; done
    elif [ $# -eq 3 ] && [ "$1" = put ] && [ "$3" = again ]; then DC_PUT="$2"; DC_TITLE=again
    elif [ $# -ge 1 ] && [ "$1" = put ]; then
      [ $# -ge 3 ] || usage "the put is $DC_FORM."
      DC_PUT="$2"; DC_TITLE="$3"; shift 3; DC_N=0; DC_F=0; DC_M=0; DC_K=0; DC_P=""; DC_SEEN=" "
      while [ $# -gt 0 ]; do
        case "$1" in --holds|[!-]*) DC_HOLDS+="${DC_HOLDS:+ }$1"; shift; continue ;; esac
        [ $# -ge 2 ] || usage "decisions put takes $1 and its value: $DC_FORM."
        case "$1" in
          --grants) DC_GRANT+="${DC_GRANT:+$'\n'}$2" ;;
          --fact) DC_F=$((DC_F + 1)); DC_PARTS+=("fact$DC_F=$2") ;;
          --measure) DC_M=$((DC_M + 1)); DC_PARTS+=("measure$DC_M=$2") ;;
          --option|--patch) DC_N=$((DC_N + 1)); DC_K=0; DC_PARTS+=("opt$DC_N=$2"); [ "$1" = --option ] || DC_P+="${DC_P:+,}$DC_N" ;;
          --answer) DC_K=$((DC_K + 1)); DC_PARTS+=("answer$DC_N-$DC_K=$2") ;;
          --recommends|--principle|--facts|--easy|--costly|--never|--why|--changed|--yes|--no)
            case "$DC_SEEN" in *" $1 "*) usage "decisions put takes one $1." ;; esac
            DC_SEEN+="$1 "; if [ "$1" = --recommends ]; then DC_REC="$2"; else DC_PARTS+=("${1#--}=$2"); fi ;;
          *) usage "decisions put takes no $1: it is $DC_FORM." ;;
        esac
        shift 2
      done
      [ -z "$DC_P" ] || DC_PARTS+=("patch=$DC_P")
    elif [ $# -ge 1 ] && [ "$1" = rule ]; then
      if [ $# -ge 4 ] && [ "$3" = --own ]; then
        DC_OWN=own; ruling_flags "${@:5}"
        set -- "$1" "$2" "$4" ${RULE_REST[@]+"${RULE_REST[@]}"}
      fi
      if [ $# -eq 4 ] && [ "$3" = --reframe ] && [ -n "${4//[[:space:]]/}" ]; then DC_OWN=reframe
      elif [ -n "$DC_OWN" ]; then [ $# -eq 3 ]; else case "$#:${3:-}:${4:-}" in 3:--yes:|3:--no:) set -- "$1" "$2" "$3" "${3#--}" ;; 4:--option:[1-9]*) case "$4" in *[!0-9]*) false ;; esac ;; *) false ;; esac; fi \
        || usage "decisions rule takes the decision's number and the person's option, as in: decisions rule D7 --option 2; or --own and the rule the orchestrator applied, as in: decisions rule D7 --own 'the stop rule names it' --cause c --belongs b --adds 0, --adds the whole minutes it adds."
      DC_RULE="$2"; DC_REPLY="${4:-$3}"
    elif [ $# -ne 0 ]; then usage "decisions takes --all, open, rule --all, put with the decision's parts, put D<n> again, rule D<n> --option <k>|--yes|--no, rule D<n> --reframe <words>, or rule D<n> --own '<the rule applied>'."; fi
    ;;
  # brief <row> [<name>]: the shapes, and whether the plan has the row, are the verb's refusal (1).
  brief)
    { [ $# -ge 1 ] && [ $# -le 2 ] && [ -n "$1" ]; } || usage "brief takes the plan row's id and, optionally, the name its agent is dispatched under, as in: brief T2 w01-T2."
    BRF_ID="$1"; BRF_NAME="${2:-}"
    ;;
  # start <id> [<name>] [--role <role>], the role for a row whose cells name none.
  start)
    ST_ID=""; ST_NAME=""; ST_ROLE=""
    ST_USAGE="start takes the plan row's id, optionally the name its agent is dispatched under, and --role <role> once, as in: start T7 w01-T7 --role bionic:critic."
    while [ $# -gt 0 ]; do
      case "$1" in
        --role) { [ $# -ge 2 ] && [ -n "$2" ] && [ -z "$ST_ROLE" ]; } || usage "$ST_USAGE"; ST_ROLE="$2"; shift 2 ;;
        *) if [ -z "$ST_ID" ]; then ST_ID="$1"; elif [ -z "$ST_NAME" ]; then ST_NAME="$1"; else usage "$ST_USAGE"; fi; shift ;;
      esac
    done
    [ -n "$ST_ID" ] || usage "$ST_USAGE"
    ;;
  *) usage "unknown verb: $VERB" ;;
esac

# -- portable facts. now_epoch: lib/time.sh clock_epoch, by the poker's name.

now_epoch() { clock_epoch; }

# row_has_key: whether the line carries <key> at all, since present-and-empty and absent differ.
row_has_key() {  # <line> <key>
  case "|$1" in *"|$2="*) return 0 ;; esac
  return 1
}

# clean <value> [<field>]: lib/fields.sh `line_field_clean`'s fold, in builtins, with no process per value.
clean() {  # <value> [<field name>]
  local out="${1//[[:cntrl:]|]/ }"
  while :; do case "$out" in *"  "*) out="${out//  / }" ;; *) break ;; esac; done
  out="${out# }"; out="${out% }"
  # Control characters and `|` fold to spaces. The 400-character cut skips the list fields (`ROSTER_LIST_FIELDS`),
  # whose sets overflow it on an ordinary brief.
  case " $ROSTER_LIST_FIELDS " in
    *" ${2:-} "*) printf '%s' "$out" ;;
    *) printf '%s' "${out:0:400}" ;;
  esac
}

# clean_whole <value> -> the fold with no cut, so a refusal or a sentence naming a list keeps every name.
clean_whole() { clean "$1" files; }

# -- the root: `project_root` (lib/root.sh) is the one resolver, and every call passes "$PWD".

# -- the interval: `poker-interval:` in .bionic/config.yaml, grepped, never parsed as YAML. Absent reads as the
# default; a malformed value refuses rather than falls back.
poker_interval_seconds() {
  local repo cfg raw ov
  repo="$(project_root "$PWD")"
  cfg="$repo/.bionic/config.yaml"
  raw="$POKER_INTERVAL_DEFAULT"
  if [ -f "$cfg" ] && [ ! -L "$cfg" ]; then
    ov="$(grep -E '^[[:space:]]*poker-interval[[:space:]]*:' "$cfg" 2>/dev/null | head -1 \
      | sed -E 's/^[[:space:]]*poker-interval[[:space:]]*:[[:space:]]*//' \
      | tr -d '\r' | sed -e 's/[[:space:]]*$//')"
    [ -n "$ov" ] && raw="$ov"
  fi
  parse_seconds "$raw"
}

# poker_watch_interval_seconds -> `watch-interval:` in seconds, WATCH_INTERVAL_DEFAULT when absent. rc 1: unreadable,
# or none; rc 2: above WATCH_INTERVAL_MAX, its seconds printed for the refusal.
poker_watch_interval_seconds() {
  local repo cfg raw ov secs
  repo="$(project_root "$PWD")"
  cfg="$repo/.bionic/config.yaml"
  raw="${WATCH_INTERVAL_DEFAULT}s"
  if [ -f "$cfg" ] && [ ! -L "$cfg" ]; then
    ov="$(grep -E '^[[:space:]]*watch-interval[[:space:]]*:' "$cfg" 2>/dev/null | head -1 \
      | sed -E 's/^[[:space:]]*watch-interval[[:space:]]*:[[:space:]]*//' \
      | tr -d '\r' | sed -e 's/[[:space:]]*$//')"
    [ -n "$ov" ] && raw="$ov"
  fi
  secs="$(parse_seconds "$raw")" || return 1
  case "$secs" in ''|*[!0-9]*) return 1 ;; esac
  [ "$secs" -ge 1 ] || return 1
  printf '%s' "$secs"
  [ "$secs" -le "$WATCH_INTERVAL_MAX" ] || return 2
}

# -- shared by the parts

# The physical root of this cwd's project: a tick in a worktree writes beside the main roster.
tick_state_root() {  # -> absolute path, or rc 1
  local real
  real="$(cd "$(project_root "$PWD")" 2>/dev/null && pwd -P)"
  [ -n "$real" ] || return 1
  printf '%s' "$real"
}

# The .bionic/tmp write guard both writers share.
tmp_dir_ok() {  # <.bionic/tmp path> -> 0 safe to write in, 1 refuse
  local d="$1" _repo _target _common _root
  case "$d" in */.bionic/tmp) : ;; *) return 1 ;; esac
  if [ -L "${d%/tmp}" ]; then
    # The spawned worktree's .bionic link is trusted only when its target is inside this repo.
    _repo="${d%/.bionic/tmp}"
    _target="$(cd "${d%/tmp}" 2>/dev/null && pwd -P)" || return 1
    _common="$(git_common_dir "$_repo")" || return 1
    _root="$(cd "${_common%/.git}" 2>/dev/null && pwd -P)" || return 1
    case "$_target/" in "$_root"/*) : ;; *) return 1 ;; esac
  fi
  [ -L "$d" ] && return 1
  return 0
}

session_transcript() {  # <session-id> -> path on stdout, nonzero if none
  local sid="$1" cfg d f
  [ -n "$sid" ] || return 1
  cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  [ -d "$cfg/projects" ] || return 1
  for d in "$cfg"/projects/*/; do
    f="${d}${sid}.jsonl"
    if [ -f "$f" ] && [ ! -L "$f" ]; then
      printf '%s' "$f"
      return 0
    fi
  done
  return 1
}

# -- the run's own state
#
# No open row is no proof the run is finished: a lull between batches spells the same zero, and DISARM ends the
# watch. So DISARM also needs the plan to say it is delivered, after this session bound. Every doubt answers `open`:
# a wrong `open` costs a watch over a finished run, a wrong `delivered` ends a live run's supervision.
#
# resolve_run: this session's run, from lib/run.sh `session_run`, for the tick's two plan readers:
#   bound-open <p>        p, open
#   fallback <p>          another session's open run, announced with how to bind and acted on by nothing; no plan
#   bound-closed <p>      p, not open
#   bound-unreadable <p>  p, OPEN=unreadable: the watch keeps passing and the scheduler fills nothing
#   none                  `active_plan`'s newest plan, not open: a delivered run leaves this state, and DISARM reads it
POKER_RUN_PLAN=""
POKER_RUN_OPEN=no
POKER_RUN_RESOLVED=no
# Answers once a process and ignores later arguments: a latch, safe since a poker serves one root and one session.
resolve_run() {  # <project root> <session id> -> sets POKER_RUN_PLAN / POKER_RUN_OPEN
  [ "$POKER_RUN_RESOLVED" = yes ] && return 0
  POKER_RUN_RESOLVED=yes
  local repo="$1" sid="${2:-}" raw word path
  raw="$(session_run "$repo" "$sid")" || :
  word="${raw%% *}"
  path="${raw#* }"
  case "$word" in
    bound-open)
      POKER_RUN_PLAN="$path"; POKER_RUN_OPEN=yes ;;
    fallback)
      POKER_RUN_PLAN=""; POKER_RUN_OPEN=no
      die "$(run_unbound_advisory "$path")" ;;
    bound-closed)
      # Carried for the DISARM read, without the open verdict, so a finished run is never re-opened.
      POKER_RUN_PLAN="$path"; POKER_RUN_OPEN=no
      die "bound plan closed — $path; this session has no open run" ;;
    bound-unreadable)
      POKER_RUN_PLAN="$path"; POKER_RUN_OPEN=unreadable
      die "bound plan unreadable — $path; restore read access to it" ;;
    none)
      POKER_RUN_PLAN="$(active_plan "$repo")" || POKER_RUN_PLAN=""
      POKER_RUN_OPEN=no ;;
    *)
      POKER_RUN_PLAN=""; POKER_RUN_OPEN=no ;;
  esac
  return 0
}
# poker_run_open [<project root> <session id>] -> 0 when the session (this one by default) is bound to an open run whose
# plan is on disk, named by POKER_RUN_PLAN; else 1. With no session key no run is resolved, so none is open.
poker_run_open() {
  local sid="${2:-}"
  [ -n "$sid" ] || sid="$(session_id 2>/dev/null)" || sid=""
  [ -z "$sid" ] || resolve_run "${1:-${REPO_REAL:-$(project_root "$PWD")}}" "$sid"
  [ "${POKER_RUN_OPEN:-}" = yes ] && [ -n "${POKER_RUN_PLAN:-}" ] && [ -f "$POKER_RUN_PLAN" ]
}
poker_needs_open_run() {  # <what the run is for> [<project root> <session id>] -> once poker_run_open holds; else exit 1
  poker_run_open "${2:-}" "${3:-}" && return 0
  die "REFUSED — this session has no open run $1; nothing was written. Fix: run it in the session bound to the run, or bind this session to its run first (this script's bind verb)."
  exit 1
}

# run_dated_by <root> <sid> -> the record whose mtime is when this session bound its run: the binding beside the
# seal, which a hand cannot rewrite, else the engaged file; or rc 1.
run_dated_by() {  # <root> <sid>
  local f
  if _run_seal && seal_binding_warm "$1" && seal_binding_get "$1" "$2" >/dev/null 2>&1 \
     && _seal_binding_place "$1" "$2" && [ -f "$_SB_FILE" ] && [ ! -L "$_SB_FILE" ]; then
    printf '%s' "$_SB_FILE"; return 0
  fi
  f="$(engaged_marker_path "$1" "$2")" && [ -f "$f" ] && [ ! -L "$f" ] || return 1
  printf '%s' "$f"
}

run_state() {  # <project root> <session id> -> "delivered|<why>" or "open|<why>"
  local repo="$1" sid="${2:-}" droot plan current dated
  if [ -z "$repo" ] || [ ! -d "$repo" ]; then
    printf 'open|no project root resolved, so no plan could be read'
    return 0
  fi
  # docs_root only names the searched directory in the refusal; resolve_run is the selection.
  droot="$(docs_root "$repo")"
  resolve_run "$repo" "$sid"
  plan="$POKER_RUN_PLAN"
  if [ -z "$plan" ]; then
    printf 'open|no plan of this session'"'"'s run under %s/{plans,incidents}; bind one: session-poker.sh bind <plan>' "$droot"
    return 0
  fi
  # A bound plan no longer on disk is doubt, and doubt is `open`.
  if [ ! -f "$plan" ] && [ "$POKER_RUN_OPEN" != unreadable ]; then
    printf 'open|%s is this session'"'"'s bound plan and it is not on disk' "$plan"
    return 0
  fi
  # So is an unreadable one.
  if [ "$POKER_RUN_OPEN" = unreadable ]; then
    printf 'open|%s is this session'"'"'s bound plan and it cannot be read' "$plan"
    return 0
  fi
  # The run's place is lib/run.sh `_run_place`'s; a place that cannot be read is doubt.
  local place
  if ! place="$(_run_place "$plan" 2>/dev/null)"; then
    printf 'open|the place of %s cannot be read' "$plan"
    return 0
  fi
  current="$(sed -n 's/^n=//p' <<< "$place")"
  if [ -z "$current" ]; then
    printf 'open|%s carries no readable "current:" line' "$plan"
    return 0
  fi
  if [ "$current" != "9" ]; then
    printf 'open|%s is at current: %s' "$plan" "$current"
    return 0
  fi
  case "$place" in
    *state=delivered*) : ;;
    *) printf 'open|%s is at current: 9 but its Step 9 line records no delivered:' "$plan"
       return 0 ;;
  esac

  # A delivery counts only when it postdates this session's binding: until the next run's plan exists, the newest
  # plan is the last run's. `-nt` keeps the filesystem's resolution and reads a tie as not newer. No record is doubt.
  dated="$(run_dated_by "$repo" "$sid")" || dated=""
  if [ -z "$dated" ]; then
    printf 'open|%s records delivered:, but this session has no binding record to date it against' "$plan"
    return 0
  fi
  if [ ! "$plan" -nt "$dated" ]; then
    printf 'open|%s records delivered:, but it was delivered before this session bound its run — that is the previous run' "$plan"
    return 0
  fi
  # lib/run.sh's verdict on this plan, ANDed: where it still calls the run open, `open` wins.
  if [ "$POKER_RUN_OPEN" = yes ]; then
    printf 'open|%s records delivered:, but lib/run.sh still reads this run as open' "$plan"
    return 0
  fi
  printf 'delivered|%s is at current: 9 and its Step 9 line records delivered:' "$plan"
}

# sched_budget_read: the ceilings Step 0 measured, read once; absent, the caller fills nothing and says why.
sched_budget_read() {  # <project root> <session id> -> sets SCHED_PLAN/SCHED_BUDGET/SCHED_WRITERS
  resolve_run "$1" "${2:-}"
  SCHED_PLAN="$POKER_RUN_PLAN"
  SCHED_BUDGET=""
  [ -n "$SCHED_PLAN" ] && [ "$POKER_RUN_OPEN" != unreadable ] \
    && SCHED_BUDGET="$(plan_budget_line "$SCHED_PLAN")"
  # Only a person's cap (`budget_cap`, source user or override) sizes the fill.
  SCHED_WRITERS=""
  [ -n "$SCHED_BUDGET" ] && SCHED_WRITERS="$(budget_cap "$SCHED_PLAN")"
  SCHED_WRITERS="${SCHED_WRITERS#writers=}"
  sched_live_head "$1"
  sched_facts_state "$1"
}

# sched_live_head: the working branch's head from its ref (`proof_branch_head`) and the judge's review readings,
# handed to the ready set as UNITS_LIVE_HEAD and UNITS_READINGS_STATE. Asked only for a plan with a review proof;
# no head is no head, and the review waits.
sched_live_head() {  # <project root> -> sets UNITS_LIVE_HEAD and UNITS_READINGS_STATE, or clears them
  # Once a plan a process: the judge walks the commits on every ask.
  [ "${SCHED_LIVE_PLAN:-}" = "${SCHED_PLAN:-}" ] && [ -n "${SCHED_LIVE_PLAN:-}" ] && return 0
  SCHED_LIVE_PLAN="${SCHED_PLAN:-}"
  UNITS_LIVE_HEAD=""; UNITS_READINGS_STATE=""
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] || return 0
  bionic_need proof.sh proof_branch_head || return 0
  # A fold of the review proofs that fails is no head, and the review waits.
  local pl
  pl="$(proof_lines "$SCHED_PLAN")" || return 2
  case "$pl" in *"proved: kind=review "*) : ;; *) return 0 ;; esac
  UNITS_LIVE_HEAD="$(proof_branch_head "$SCHED_PLAN" "$1" 2>/dev/null)" || UNITS_LIVE_HEAD=""
  [ -z "$UNITS_LIVE_HEAD" ] || UNITS_READINGS_STATE="$(_units_readings_state "$SCHED_PLAN")"
  return 0
}

# sched_facts_state: `facts_state` at the working head for the integrate row's `proof:review`, `covered` or the owed
# lines `; `-joined. Asked only for an open integrate row, once a tick, and only once the regression holds.
sched_facts_state() {  # <project root> -> sets UNITS_FACTS_STATE, or clears it
  local wb head out rc fst
  [ "${SCHED_FACTS_PLAN:-}" = "${SCHED_PLAN:-}" ] && [ -n "${SCHED_FACTS_PLAN:-}" ] && return 0
  SCHED_FACTS_PLAN="${SCHED_PLAN:-}"
  UNITS_FACTS_STATE=""
  [ -n "${SCHED_PLAN:-}" ] && [ -f "$SCHED_PLAN" ] || return 0
  units_rows "$SCHED_PLAN" 2>/dev/null | awk -F'\t' '$3 == "integrate" && ($10 == "pending" || $10 == "active") { f = 1 } END { exit !f }' \
    || return 0
  fst="$(_units_floor_state "$SCHED_PLAN" 2>/dev/null)"
  case "$fst" in
    covered*) : ;;
    *) UNITS_FACTS_STATE="the reviews are judged once the regression holds"; return 0 ;;
  esac
  bionic_need proof.sh facts_state || return 0
  # The head is the working branch's ref, as `current 7` and close-out read it.
  head="${UNITS_LIVE_HEAD:-}"
  [ -n "$head" ] || head="$(proof_branch_head "$SCHED_PLAN" "$1" 2>/dev/null)" || head=""
  if [ -z "$head" ]; then
    wb="$(plan_working_branch "$SCHED_PLAN")"
    UNITS_FACTS_STATE="the working branch ${wb:-(none named)} names no commit here, so there is no head to judge them at"
    return 0
  fi
  # Exit 2 is the judge's could-not-deal; its stderr line tells a plan it cannot deal from a fold that failed.
  out="$(facts_state "$SCHED_PLAN" "$head" 2>&1)"; rc=$?
  case "$rc:$out" in
    0:*) UNITS_FACTS_STATE=covered ;;
    2:*"could not be read"*) UNITS_FACTS_STATE="the run's facts could not be read: its facts did not fold; ask again" ;;
    2:*) UNITS_FACTS_STATE="the plan's rigor and scale cannot be dealt" ;;
    *) UNITS_FACTS_STATE="$(printf '%s\n' "$out" | awk -F'\t' 'NF > 1 && $NF != "covered"' \
         | awk -F'\t' '{ $1 = $1; printf "%s%s", (n++ ? "; " : ""), $0 }' OFS=' ')" ;;
  esac
  return 0
}

run_row_of() {
  [ -f "$1" ] && [ ! -L "$1" ] || return 1
  awk -v k="|name=$2|" 'index($0 "|", k) && index($0, "|run_log=") { l = $0 } END { if (l != "") print l }' "$1" 2>/dev/null
}

run_load_row() {
  RUN_OUT="$(line_field "$1" run_log)"
  [ -n "$RUN_OUT" ] || return 1
  RUN_PID="$(line_field "$1" run_pid)"
  RUN_NAME="$(line_field "$1" name)"
  RUN_ROW_RC="$(line_field "$1" run_rc)"
  RUN_STARTED="$(line_field "$1" run_started_at)"
  RUN_ROSTER="$2"
  return 0
}

# run_read -> RUN_STATE (RUNNING | FINISHED | LOST), RUN_RC, RUN_ID, RUN_LAST_WRITTEN, RUN_PROGRESS
# (the progress file's last line, tabs as spaces) and RUN_ELAPSED (seconds since the start: the
# row's run_started_at, else the pid file's birth), for the run run_find loaded.
run_read() {
  local rc="" t0=""
  RUN_ID="${RUN_OUT##*/}"; RUN_ID="${RUN_ID%.log}"
  RUN_RC=""; RUN_LAST_WRITTEN=""; RUN_ELAPSED=""
  RUN_PROGRESS="$(tail -n 1 "$RUN_OUT.progress.tsv" 2>/dev/null)"; RUN_PROGRESS="${RUN_PROGRESS//$'\t'/ }"
  case "$RUN_ROW_RC" in ''|*[!0-9]*) { read -r rc < "$RUN_OUT.rc"; } 2>/dev/null ;; *) rc="$RUN_ROW_RC" ;; esac
  case "$rc" in
    ''|*[!0-9]*) : ;;
    *) RUN_STATE=FINISHED; RUN_RC="$rc"; return 0 ;;
  esac
  if alive_shim "$RUN_PID" "$RUN_OUT"; then
    RUN_STATE=RUNNING
    [ -z "$RUN_STARTED" ] || t0="$(iso_epoch "$RUN_STARTED")"
    [ -n "$t0" ] || t0="$(file_mtime "$RUN_OUT.pid")"
    case "$t0" in ''|*[!0-9]*|0) RUN_ELAPSED="" ;; *) RUN_ELAPSED=$(( $(now_epoch) - t0 )) ;; esac
    return 0
  fi
  # The pid died: read `<log>.rc` once more, since the shim's exit trap can write it after the read above.
  { read -r rc < "$RUN_OUT.rc"; } 2>/dev/null
  case "$rc" in ''|*[!0-9]*) : ;; *) RUN_STATE=FINISHED; RUN_RC="$rc"; return 0 ;; esac
  RUN_STATE=LOST
  RUN_LAST_WRITTEN="$(epoch_iso "$(file_mtime "$RUN_OUT" || echo 0)")"
  [ -n "$RUN_LAST_WRITTEN" ] || RUN_LAST_WRITTEN=unknown
  return 0
}

run_state_words() {
  case "$RUN_STATE" in
    RUNNING)  printf 'RUNNING pid=%s elapsed=%ss run=%s' "$RUN_PID" "${RUN_ELAPSED:-?}" "$RUN_ID" ;;
    FINISHED) printf 'FINISHED rc=%s run=%s' "$RUN_RC" "$RUN_ID" ;;
    *)        printf 'LOST last-written=%s run=%s' "$RUN_LAST_WRITTEN" "$RUN_ID" ;;
  esac
}

# The session's subagents directory, keyed on the directory: a session's .jsonl can go while its agents stay.
session_subagent_dir() {  # <session-id> -> path on stdout, nonzero if none
  local sid="$1" cfg d
  [ -n "$sid" ] || return 1
  cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  [ -d "$cfg/projects" ] || return 1
  for d in "$cfg"/projects/*/; do
    if [ -d "${d}${sid}/subagents" ]; then
      printf '%s' "${d}${sid}/subagents"
      return 0
    fi
  done
  return 1
}

# The dispatches of <plan> after <instant>, `name<TAB>launched_at`, one line per name (its first such
# dispatch), in roster order, read off every roster in <state dir>.
handoff_dispatches_since() {  # <bound plan, raw> <state dir> <instant>
  local key pl nm la seen=""
  key="$(adopt_plan_key "$1")"
  while IFS="$(printf '\t')" read -r pl nm la; do
    [ -n "$nm" ] || continue
    [ "$(adopt_plan_key "$pl")" = "$key" ] || continue
    case ", $seen, " in *", $nm, "*) continue ;; esac
    seen="${seen:+$seen, }$nm"
    printf '%s\t%s\n' "$nm" "$la"
  done <<EOF
$(for f in "$2"/roster-*.state; do [ -f "$f" ] && [ ! -L "$f" ] && printf '%s\n' "$f"; done | awk -v at="$3" "$_LINE_FIELDS_AWK"'
    { while ((getline line < $0) > 0) {
        if (index(line, "roster-state/") != 1 || line_kv_of(line, "status") != "intended") continue
        l = line_kv_of(line, "launched_at"); p = line_kv_of(line, "plan")
        if (p != "" && p != "none" && l > at) print p "\t" line_kv_of(line, "name") "\t" l
      }
      close($0) }' 2>/dev/null)
EOF
}

# Two spellings of one plan compare equal: `_bind_resolve` resolves the directory (a relative one made absolute
# against the caller's cwd first) and not the leaf, as `open_runs` reports it. It never fails: an unresolvable
# directory degrades to the raw string.
adopt_plan_key() {  # <plan path> -> a comparable spelling of it
  local p="$1" out
  [ -n "$p" ] || { printf ''; return 0; }
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
  out="$(_bind_resolve "$p")" || { printf '%s' "$1"; return 0; }
  printf '%s' "$out"
}

# A roster path is absolute, project-relative or docs-root-relative, as the row's writer left it.
adopt_abs() {  # <path> <repo root>
  [ -z "$1" ] || printf '%s' "$(docs_path "$2" "$1")"
}

# The project directory a session's agent logs live under: the parent of its transcript, else of its subagents
# directory; nothing when neither resolves.
agent_project_dir_for() {  # <session-id> -> project directory on stdout, nonzero if unresolved
  local sid="$1" tx sub
  [ -n "$sid" ] || return 1
  tx="$(session_transcript "$sid")" && { printf '%s\n' "${tx%/*}"; return 0; }
  sub="$(session_subagent_dir "$sid")" && { printf '%s\n' "${sub%/*/*}"; return 0; }
  return 1
}

# A fact nobody acts on differently prints as `poker: note:`, above the decision line.
note() { printf 'poker: note: %s\n' "$1"; }

# -- a successor row
#
# row_copy_args: `extend`, `amend` and `poker_hold_row` copy the name's row, and a caller overrides a field by passing it again
# after these (`roster_row` is last-wins). Every field is copied but the session; a present-if-passed field travels
# only when the source had it; `amended=` and `extended=`
# belong to the row that did the act. `done=` travels with the held copy and amend, not with extend, which re-opens the work.
ROW_COPY_ARGS=()
row_copy_args() {  # <row> <session id> [drop-done] -> sets ROW_COPY_ARGS
  local row="$1" k
  ROW_COPY_ARGS=("session=$2")
  for k in status name agent_id launched_at subagent_type model deliverable source duration \
           progress claims cadence absent waiver tool_use_id plan; do
    ROW_COPY_ARGS+=("$k=$(line_field "$row" "$k")")
  done
  # A reader's questions are its contract too.
  for k in files teammate_id adopted_from questions; do
    row_has_key "$row" "$k" && ROW_COPY_ARGS+=("$k=$(line_field "$row" "$k")")
  done
  # So are the row it binds and its brief with the sum: the latest row is the one read.
  for k in row brief brief_sum; do
    row_has_key "$row" "$k" && ROW_COPY_ARGS+=("$k=$(line_field "$row" "$k")")
  done
  # `pushed=` decides how a reader's record is read; copied only where `roster_row` knows the key.
  if row_has_key "$row" pushed && roster_row pushed=x >/dev/null 2>&1; then
    ROW_COPY_ARGS+=("pushed=$(line_field "$row" pushed)")
  fi
  if [ "${3-}" != drop-done ] && row_has_key "$row" done; then
    ROW_COPY_ARGS+=("done=$(line_field "$row" done)")
  fi
  return 0
}

# -- the hold's fingerprint: the row's launch, its deliverable's newest mtime (0 for a missing path) and the agent's
# completion messages, with no instant in it, so two ticks over the same facts agree.
#
# hold_reply_count counts replies as the sweeper's `read_followups` does, idle notices excluded, since one follows
# every report. No transcript, or no jq, counts 0.
hold_reply_count() {  # <transcript> <name> [<teammate address>] -> the count on stdout
  local tr="$1" name="$2" tid="${3:-}"
  tid="${tid%%@*}"
  if [ -z "$tr" ] || [ ! -f "$tr" ] || ! command -v jq >/dev/null 2>&1; then
    printf '0'; return 0
  fi
  grep -F -e '<teammate-message' -e '<agent-message' "$tr" 2>/dev/null \
    | jq -R -r --arg n "$name" --arg t "$tid" '
        def replies:
          [scan("<(?:teammate-message teammate_id|agent-message from)=\"([^\"]+)\"[^>]*>((?:(?!</(?:teammate-message|agent-message)>)[\\s\\S])*)")]
          | .[]
          | select((.[1] | (fromjson? // null) | type == "object" and .type == "idle_notification") | not)
          | .[0];
        (fromjson? // empty)
        | select(type == "object" and .isSidechain != true)
        | if .type == "user" then
            (.message.content
             | if type == "string" then .
               elif type == "array" then ([.[] | select(type == "object" and .type == "text") | .text] | join("\n"))
               else "" end | replies)
          elif .type == "attachment" then
            (.attachment | select(type == "object" and .type == "queued_command")
             | .prompt | select(type == "string") | replies)
          else empty end
        | sub(" \\[[^]]*\\]$"; "") | sub("@.*$"; "")
        | select(. == $n or ($t != "" and . == $t))' 2>/dev/null \
    | awk 'END { printf "%d", NR }'
}

hold_fingerprint() {  # <roster row> <repo root> <transcript> -> <launched_at>:<mtime>:<count>
  local row="$1" repo="$2" tr="$3" deliv p m newest=0 old
  deliv="$(line_field "$row" deliverable)"
  old="$IFS"; IFS=','; set -f
  # shellcheck disable=SC2086
  set -- $deliv
  set +f; IFS="$old"
  for p in "$@"; do
    p="$(printf '%s' "$p" | sed -e 's/^ *//' -e 's/ *$//')"
    [ -n "$p" ] || continue
    case "$p" in /*) : ;; *) p="$repo/$p" ;; esac
    m=0
    [ -e "$p" ] && m="$(file_mtime "$p")"
    case "$m" in ''|*[!0-9]*) m=0 ;; esac
    [ "$m" -gt "$newest" ] && newest="$m"
  done
  printf '%s:%s:%s' "$(line_field "$row" launched_at)" "$newest" \
    "$(hold_reply_count "$tr" "$(line_field "$row" name)" "$(line_field "$row" teammate_id)")"
}

# identity_args: the agent id, its status and teammate id from the name's latest row carrying an id in the same
# dispatch cycle (the same `tool_use_id=`), appended after the copy so a successor of an id-less row keeps the id;
# none in the cycle appends nothing. POKER_ID: the id the walls key on, or empty, read by `roster_row_for_id`'s prefix.
POKER_ID_ARGS=()
POKER_ID=""
identity_args() {  # <roster> <name> <the name's latest row> -> sets POKER_ID_ARGS, POKER_ID
  local tuid row
  POKER_ID_ARGS=(); POKER_ID=""
  tuid="$(line_field "$3" tool_use_id)"
  row="$(grep '^roster-state/' "$1" 2>/dev/null | grep -F "|name=${2}|" \
    | POKER_TUID="$tuid" awk -F'|' "$_LINE_FIELDS_AWK"'
        { id = line_kv("agent_id"); tu = line_kv("tool_use_id")
          if (id != "" && (ENVIRON["POKER_TUID"] == "" || tu == ENVIRON["POKER_TUID"])) last = $0 }
        END { if (last != "") print last }')"
  [ -n "$row" ] || return 0
  POKER_ID="$(line_field "$row" agent_id)"
  POKER_ID_ARGS=("status=$(line_field "$row" status)" "agent_id=$POKER_ID")
  row_has_key "$row" teammate_id && POKER_ID_ARGS+=("teammate_id=$(line_field "$row" teammate_id)")
  return 0
}

# Order-keeping union: the old members first, then each new one, so a widening never drops one.
poker_union() {  # <separator: , or space> <old list> <new list>... -> the union
  local sep="$1"; shift
  printf '%s\n' "$@" | awk -v sep="$sep" '
    { n = (sep == ",") ? split($0, a, ",") : split($0, a, /[ \t]+/)
      for (i = 1; i <= n; i++) if (a[i] != "" && !(a[i] in seen)) { seen[a[i]] = 1; out = out (out == "" ? "" : sep) a[i] } }
    END { print out }'
}

# pv_next: the corrected call a plan-verb refusal can compute, `poker: next call: <call>`, quoted to run as printed.
pv_next() {  # <verb> <operand>... -> the call on stderr, one line
  die "next call: $(launch_sync_hand "$@")"
}

# poker_note <plan> <undo> [<who>] -> PK_FIELDS: by=, who or git's user, and undo=, how the act is undone; PK_UNDO. An act easy to
# undo asks nothing, and the words it records are the ones passed to it.
poker_note() {
  local who="${3:--}" root="${REPO_REAL:-$(project_root "$PWD")}"
  [ -n "${3:-}" ] || ! person_name "$root" || who="$PERSON_NAME"
  PK_UNDO="$2"; PK_FIELDS=("by=$who" "undo=$2")
}
poker_undo_say() { [ -z "${PK_UNDO:-}" ] || say "$VERB — undo: $PK_UNDO."; }
# poker_undo <row of the table of acts> [<placeholder>=<words>...]: the act's way back, said as the one command to run;
# its callers quote the words they pass.
poker_undo() {
  local u l
  bionic_need acts.sh acts_undo && u="$(ACTS_QUOTED=1 acts_undo "$@")" || return 0
  while IFS= read -r l; do say "$VERB — undo: $l"; done <<< "$u"
}

plan_verb_value_ok() {
  case "$1" in *'|'*|*$'\t'*|*$'\n'*|*$'\r'*) return 1 ;; esac
  return 0
}

# A row id the table can key on: one token, a letter or digit first, then letters, digits, `.`, `_` or `-`.
# The letters are spelled out: a range is a collation range under a UTF-8 locale, and admits other letters.
PV_ID_ALNUM='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789'
plan_verb_id_ok() {
  case "$1" in ["$PV_ID_ALNUM"]*) : ;; *) return 1 ;; esac
  case "$1" in *[!"$PV_ID_ALNUM"._-]*) return 1 ;; esac
  return 0
}

# finding_read <plan> <repo> <record>#<n> -> 0 with the finding in FR_S, FR_R (the reader's rating), FR_P (its
# state, lib/proof.sh `cause_state`), FR_W (its <path>:<line> or -), FR_T (its title), FR_SAY (its sentence), FR_M (its by-mistake
# answer or -) and _PROOF_CAUSE_OF (what a call is made on), from the reading of the record the log registers
# (`proof_registered`); 1 with FR_WHY, one clause naming what is missing and the call that supplies it, 2 when the
# run's facts are unread. Its readers: `task-add` and `finding-move`.
finding_read() {
  local plan="$1" id="$3" rec="${3%#*}" n="${3##*#}" k l held="" add
  FR_S=""; FR_R=""; FR_P=""; FR_W=""; FR_T=""; FR_WHY=""
  if ! bionic_need proof.sh cause_state; then
    FR_WHY="the proof record (lib/proof.sh) cannot be loaded from $BIONIC_LIB"; return 1
  fi
  add="proof-add review $(clean "$rec") --question <question> --reader <name>"
  proof_registered "$plan" "$(docs_root "$2")" "$rec"
  case $? in
    1) FR_WHY="$(clean "$_PROOF_GOT")"; return 1 ;;
    2) FR_WHY="the run's facts cannot be read, so whether $(clean "$rec") is a registered review is not known; run it again"; return 2 ;;
    3) FR_WHY="$(clean "$rec") is no review the run registered (no review proof names it as its evidence); register it first: $add"; return 1 ;;
  esac
  while IFS= read -r l; do
    IFS=$'\037' read -r k FR_S FR_R FR_W _ FR_T FR_SAY _ _ FR_M _ <<< "${l//$'\t'/$'\037'}"
    [ "$k" != "$n" ] || break
    FR_S=""
    held="$held${held:+, }$k"
  done <<< "$_PROOF_GOT"
  if [ -z "$FR_S" ]; then
    FR_WHY="the review $(clean "$rec") holds no finding $n (it holds ${held:-none})"
    [ -z "$_PROOF_NEWER" ] || FR_WHY="$FR_WHY; its newest reading is not registered, and a finding of it is taken once it is: $add"
    return 1
  fi
  _proof_calls_load "$plan" "$2" || { FR_WHY="the run's facts could not be read, so the calls on $(clean "$id") are not known"; return 2; }
  cause_state "$id" "$l"; FR_P="$_PROOF_STATE"; _proof_cause_of_var "$l"
  return 0
}

launch_sync_hand() {  # <verb> <operand>...
  local out a
  out="bash ${POKER_WORD} $1"; shift
  for a in "$@"; do out="$out $(refuse_shell_word "$a")"; done
  printf '%s' "$out"
}

sitrep_now() { time_now; }  # -> now, epoch seconds: lib/time.sh's pinned clock, under the name the poker's parts call
sitrep_date() {  # <epoch> <strftime format> -> the local rendering: from the zone this command holds, else lib/time.sh's
  if _sitrep_local "$1" "$2"; then printf '%s\n' "$_SITREP_LOCAL"; return 0; fi
  time_local "$1" "$2"
}
sitrep_clock() {  # <epoch> <now epoch> -> `H:MM AM/PM`, then ` YYYY-MM-DD` when its local day is not now's
  local t d
  if _sitrep_local "$1" '%-I:%M %p|%Y-%m-%d' && t="$_SITREP_LOCAL" && _sitrep_local "$2" '%Y-%m-%d'; then
    d="${t#*|}"; t="${t%%|*}"; [ "$d" = "$_SITREP_LOCAL" ] || t="$t $d"
    printf '%s\n' "$t"; return 0
  fi
  t="$(sitrep_date "$1" '%-I:%M %p')"
  [ "$(sitrep_date "$1" '%Y-%m-%d')" = "$(sitrep_date "$2" '%Y-%m-%d')" ] || t="$t $(sitrep_date "$1" '%Y-%m-%d')"
  printf '%s\n' "$t"
}

# The local clock with no process a reading: `sitrep_zone_prime` lists the zone's changes 400 days either side once
# (perl, from localtime), and `_sitrep_local` is then arithmetic. Outside the span, or with no perl, `date`.
_SITREP_ZONE=""   # `<from epoch> <offset seconds> <abbreviation>`, each change in order, then `<end epoch> - -`
sitrep_zone_prime() {  # -> _SITREP_ZONE set in this shell, so every reading in it and its subshells is arithmetic; nothing without perl
  [ -z "$_SITREP_ZONE" ] || return 0
  command -v perl >/dev/null 2>&1 || return 0
  # shellcheck disable=SC2016  # perl's own variables
  _SITREP_ZONE="$(perl -MPOSIX=strftime -MTime::Local=timegm -e '
    my $now = $ARGV[0]; my ($lo, $hi) = ($now - 400 * 86400, $now + 400 * 86400);
    sub zo { my @l = localtime($_[0]); return (timegm(@l[0 .. 5]) - $_[0]) . " " . strftime("%Z", @l) }
    my $t = $lo; my $z = zo($t); my @out = ("$t $z");
    while ($t < $hi) {
      my $n = $t + 86400; my $nz = zo($n);
      if ($nz ne $z) { my ($a, $b) = ($t, $n); while ($b - $a > 1) { my $m = int(($a + $b) / 2); if (zo($m) eq $z) { $a = $m } else { $b = $m } } push @out, "$b $nz"; $z = $nz }
      $t = $n;
    }
    push @out, "$hi - -"; print join(" ", @out), "\n";' "$(sitrep_now)" 2>/dev/null)" || _SITREP_ZONE=""
  case "$_SITREP_ZONE" in *' - -') ;; *) _SITREP_ZONE="" ;; esac
}
_SITREP_DAYS="Sunday Monday Tuesday Wednesday Thursday Friday Saturday"
_sitrep_local() {  # <epoch> <format of %Y %m %d %H %M %S %-I %I %p %A %Z> -> 0 with _SITREP_LOCAL its local rendering from _SITREP_ZONE; 1 when it cannot render it
  local e="$1" f="$2" o="" a="" t days secs z era doe yoe y doy mp d m h i mi se w p
  _SITREP_LOCAL=""
  case "$e" in ''|*[!0-9]*) return 1 ;; esac
  [ -n "$_SITREP_ZONE" ] || return 1
  # shellcheck disable=SC2086  # the zone's words, split
  set -- $_SITREP_ZONE
  while [ "$#" -ge 3 ] && [ "$e" -ge "$1" ]; do o="$2"; a="$3"; shift 3; done
  case "$o" in ''|-) return 1 ;; esac
  # The civil date of the local day (Howard Hinnant's civil-from-days, as lib/time.sh reads the other way).
  t=$((e + o)); days=$((t / 86400)); secs=$((t % 86400))
  z=$((days + 719468)); era=$((z / 146097)); doe=$((z - era * 146097))
  yoe=$(( (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365 )); y=$((yoe + era * 400))
  doy=$((doe - (365 * yoe + yoe / 4 - yoe / 100))); mp=$(( (5 * doy + 2) / 153 )); d=$((doy - (153 * mp + 2) / 5 + 1))
  if [ "$mp" -lt 10 ]; then m=$((mp + 3)); else m=$((mp - 9)); fi
  [ "$m" -gt 2 ] || y=$((y + 1))
  h=$((secs / 3600)); mi=$(( (secs % 3600) / 60 )); se=$((secs % 60)); i=$((h % 12)); [ "$i" -ne 0 ] || i=12; p=AM; [ "$h" -lt 12 ] || p=PM
  # shellcheck disable=SC2086  # the day names, split
  set -- $_SITREP_DAYS; shift $(( (days + 4) % 7 )); w="$1"
  [ "$m" -gt 9 ] || m="0$m"; [ "$d" -gt 9 ] || d="0$d"; [ "$mi" -gt 9 ] || mi="0$mi"; [ "$se" -gt 9 ] || se="0$se"
  case "$f" in *%%*) return 1 ;; esac
  f="${f//%Y/$y}"; f="${f//%m/$m}"; f="${f//%d/$d}"; f="${f//%-I/$i}"; [ "$i" -gt 9 ] || i="0$i"; f="${f//%I/$i}"
  [ "$h" -gt 9 ] || h="0$h"; f="${f//%H/$h}"; f="${f//%M/$mi}"; f="${f//%S/$se}"; f="${f//%A/$w}"; f="${f//%Z/$a}"
  f="${f//%p/$p}"
  case "$f" in *%*) return 1 ;; esac
  _SITREP_LOCAL="$f"
}

# -- the plan transaction
#
# No verb writes the plan: a fact is an event in the run's log. `current` first asks the real hooks/bash-walls.sh
# with a dry commit at the step it moves to, in a session of its own, so the person's is never rebound. The verbs
# refuse no session key (3), an unengaged session (0), no bound open plan (1) and a bound run unread (2).

# plan_delivered <plan> -> 0 when the plan is a run closed by delivery, never abandoned; 1 otherwise, silent.
plan_delivered() {
  local rc=0
  [ -f "${1:-}" ] || return 1
  run_open "$1" || rc=$?
  [ "$rc" -eq 1 ] && [ "$KEYS_STATE" = delivered ]
}

# poker_session_engaged <why>... -> sets SESSION_ID. No key: the refusal, then each <why>, exit 3. A session that never
# invoked /bionic:canonical-sdlc is not bionic's: one line, exit 0, nothing read. A link at its marker is no engagement.
# [WALL: tests/exits.test.sh]
poker_session_engaged() {
  local why
  SESSION_ID="$(session_id)" || SESSION_ID=""
  if [ -z "$SESSION_ID" ]; then
    die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
    for why in "$@"; do die "$why"; done
    exit 3
  fi
  if ! engaged_session "$(project_root "$PWD")" "$SESSION_ID"; then
    say "NOT-ENGAGED — this session has not invoked /bionic:canonical-sdlc; nothing decided"
    exit 0
  fi
}

# plan_verb_open <verb> [closed-ok] -> sets PV_REPO, PV_PLAN, PV_CUR, PV_NEW, PV_MARK, PV_SID and arms the
# cleanup; exits on every refusal above. `closed-ok` (handoff) also takes the session's own closed run (bound-closed)
# when its plan is on disk. ENGAGEMENT IS THE CONSENT BOUNDARY FOR A RUN STILL MOVING, so it is asked first.
plan_verb_open() {
  local verb="$1" closed="${2:-}" run
  poker_session_engaged "$verb writes ONE session's bound plan, so without the key there is nothing to write."
  PV_REPO="$(project_root_or_refuse "$PWD")" || exit 2
  PV_PLAN=""
  run="$(session_run "$PV_REPO" "$SESSION_ID")"
  case "$run" in
    'bound-open '*) PV_PLAN="${run#bound-open }" ;;
    'bound-closed '*) [ "$closed" = "" ] || [ ! -f "${run#bound-closed }" ] || PV_PLAN="${run#bound-closed }" ;;
    'bound-unreadable '*)
      # Bound, and the run could not be read: exit 2. An unopenable plan is told apart from facts that did not fold.
      if plan_unreadable "${run#bound-unreadable }" >/dev/null; then
        poker_unread "the plan ${run#bound-unreadable } (it is there: restore read access to it)" "$verb with the same arguments"
      else
        die "$(bionic_need line.sh line_untold && line_untold "${run#bound-unreadable }: $verb writes nothing")"
      fi
      exit 2 ;;
  esac
  if [ -z "$PV_PLAN" ]; then
    die "REFUSED — $verb writes the plan this session is bound to, and it has no bound open run (${run:-none})."
    die "Bind this session to its run first (this script's bind verb), then run $verb again."
    exit 1
  fi
  # The run's step as the reader answers it (lib/fill.sh over lib/proof.sh `proof_step_held`). A step that cannot be read
  # is no step, and PV_CUR_UNREAD says so: a verb that judges or writes at the step refuses on it, never on a guess.
  PV_CUR=""; PV_CUR_UNREAD=""
  if _fill_current_load "$PV_PLAN"; then PV_CUR="$_FILL_CURRENT_VALUE"; else PV_CUR_UNREAD=1; fi
  # The working copy's name and the dry commit's session carry an id of this process (lib/root.sh `bionic_id`), so two
  # verbs in sibling subshells never share either.
  if ! { bionic_need root.sh bionic_id && bionic_id; }; then
    die "REFUSED — $verb cannot make an id for its working copy (lib/root.sh bionic_id); the plan is unchanged. Fix: reinstall the plugin (claude plugin install bionic@bionic)."
    exit 2
  fi
  PV_NEW="${PV_PLAN}.${verb}.$BIONIC_ID"
  PV_SID="planverb-${BIONIC_ID//./-}"   # a session id's alphabet is letters, digits, _ and -
  PV_MARK="$(engaged_marker_path "$PV_REPO" "$PV_SID")" || PV_MARK=""
  trap 'run_last $?; rm -f "$PV_NEW" "$PV_NEW.2" ${PV_MARK:+"$PV_MARK"}' EXIT
}

# plan_verb_dry <verb> <what changed> <step> -> the dry commit through the real gate, <step> pending in its facts
# (BIONIC_DRY_STEP); exits 1 on its refusal, 2 when it cannot run. The gate is asked in a subshell of this process.
plan_verb_dry() {
  local verb="$1" what="$2" step="$3" err rc
  if [ ! -f "$BIONIC_LIB/walls.sh" ] || [ -z "$PV_MARK" ] || ! command -v jq >/dev/null 2>&1; then
    die "REFUSED — the dry commit cannot be run (no lib/walls.sh beside this script, no marker path, or no jq); the plan is unchanged."
    exit 2
  fi
  mkdir -p "${PV_MARK%/*}" 2>/dev/null
  printf 'plan=%s\nengaged_at=%s\n' "$PV_PLAN" "$(iso_now)" > "$PV_MARK"
  err="$( for _pv_l in context.sh git-argv.sh refuse.sh root.sh run.sh session.sh units.sh fold.sh walls.sh; do
            # shellcheck source=/dev/null
            . "$BIONIC_LIB/$_pv_l" >/dev/null 2>&1 || exit 2
          done
          wall_gate_judge "$PV_REPO" "$PV_SID" "$step" "git commit -m $verb" 2>&1 >/dev/null )"
  rc=$?
  rm -f "$PV_MARK"
  if [ "$rc" -ne 0 ]; then
    [ -n "$err" ] && printf '%s\n' "$err" >&2
    die "REFUSED — the commit gate refused the plan with $what (rc=$rc); the plan is unchanged."
    [ "$verb" = current ] && die "missing: $(pv_missing "$err")"
    exit 1
  fi
}

# pv_missing <the gate's refusal text> -> what the plan lacks, as the one line `current N`'s
# refusal ends on: the fields a step block lacks, with how a plan edit writes each; else the gate's first detail line.
pv_missing() {
  local n f
  n="$(printf '%s\n' "$1" | sed -n 's/.*step \([0-9][0-9]*[ab]\{0,1\}\) evidence missing required field(s): \(.*\)$/\1/p' | head -1)"
  f="$(printf '%s\n' "$1" | sed -n 's/.*step [0-9][0-9]*[ab]\{0,1\} evidence missing required field(s): \(.*\)$/\1/p' | head -1)"
  if [ -n "$n" ] && [ -n "$f" ]; then
    f="$(printf '%s' "$f" | awk '{ for (i = 1; i <= NF; i++) printf "%s%s:", (i > 1 ? " " : ""), $i }')"
    printf "the Step %s block's %s (an edit of the plan writes each, %s)" "$n" "$f" "$PLAN_EDIT_HOW"
    return 0
  fi
  printf '%s\n' "$1" | awk '
    /^bionic: / { seen = 1; next }
    seen && NF { sub(/^[ \t]+/, ""); sub(/^canonical-sdlc /, ""); print; found = 1; exit }
    END { if (!found) print "the line or block that step owes (the gate gave no detail)" }'
}

# -- the parts' state: every global a part reads, set before any part loads (set -u).
# the roster
RUN_OUT=""; RUN_PID=""; RUN_NAME=""; RUN_ROSTER=""; RUN_ROW_RC=""; RUN_STARTED=""
RUN_STATE=""; RUN_RC=""; RUN_ID=""; RUN_LAST_WRITTEN=""; RUN_PROGRESS=""; RUN_ELAPSED=""
ADOPT_READS_SCHEMA="adopt-read/v1"
# The handoff's two time lines: `written:` is the local clock a person reads, `instant:` the ISO instant a reader
# compares. A file from before the pair carries the instant on `written:` alone, so that form reads as a fallback.
_HANDOFF_ISO_RE='^(written|instant): [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$'
_ROW_SHORT_AWK='
  function row_short(t,   c, i) {
    c = length(t) + 1
    i = index(t, "("); if (i && i < c) c = i
    i = index(t, ". "); if (i && i < c) c = i
    i = index(t, " · "); if (i && i < c) c = i
    t = substr(t, 1, c - 1); sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t); sub(/\.$/, "", t); return t
  }'
SWEEP_SCHEMA="poker-sweep/v1"
# the situation report; the release approval marks a goal met, not met or not measured with these three
SITREP_MARK_WITHIN='✅'
SITREP_MARK_OVER='✖️'
SITREP_MARK_NONE='❔'
# the tick
SCHED_HOLDS=""
TICK_CARRIERS=""; TICK_CARRIERS_READ=no
TICK_ENDED=""; TICK_ENDED_READ=no
# the plan verbs
POKER_BRIEF_WORDS=""
BFB_OF=""; BFB_OWED=""; BFB_BRANCH=""; BFB_POINT=""; BFB_ROWS=""
PFC_OUT=""; PFC_ART=""

# -- verbs

case "$VERB" in

  # duty: the turn-end refusal the hook last named, from the session's duty file, byte for byte; none is said.
  duty)
    DUTY_ROOT="$(cd "$(project_root "$PWD")" 2>/dev/null && pwd -P)" || DUTY_ROOT=""
    if DUTY_F="$(refuse_duty_path "$DUTY_ROOT" "${CLAUDE_CODE_SESSION_ID:-}")" && [ -f "$DUTY_F" ] && [ ! -L "$DUTY_F" ]; then
      cat "$DUTY_F"
      exit 0
    fi
    printf 'poker: no duty — the turn-end hook has named none in this session\n'
    exit 0
    ;;

  interval)
    if [ "${1:-}" = --watch ]; then
      SECS="$(poker_watch_interval_seconds)"; SECS_RC=$?
      case "$SECS_RC" in
        0) printf '%s\n' "$SECS"; exit 0 ;;
        2) die "REFUSED — the configured watch-interval is ${SECS}s, above the ceiling of $((WATCH_INTERVAL_MAX / 60))m; it is not taken."
           die "Set 'watch-interval:' in .bionic/config.yaml to $((WATCH_INTERVAL_MAX / 60))m or less, or remove it for the default of $((WATCH_INTERVAL_DEFAULT / 60))m." ;;
        *) die "REFUSED — the configured watch-interval is no duration."
           die "Fix or remove the 'watch-interval:' line in .bionic/config.yaml; the default is $((WATCH_INTERVAL_DEFAULT / 60))m." ;;
      esac
      exit 2
    fi
    SECS="$(poker_interval_seconds)" || {
      die "REFUSED — the configured poker-interval is no duration."
      die "Fix or remove the 'poker-interval:' line in .bionic/config.yaml; the default is $POKER_INTERVAL_DEFAULT."
      exit 2
    }
    printf '%s\n' "$SECS"
    exit 0
    ;;

  # share: one integer 1-100 in ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/share (92 without), the reserve a decimal in
  # bionic/reserve (1 without). Printing asks the gate's readers; setting writes the path the gate reads, staged and
  # renamed, once both values are judged. Exit 1: a share no whole number 1-100, or a file unwritten; exit 2: a
  # reserve `gate_reserve_ok` refuses. Either way both files stay as they were.
  share)
    SH_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic"
    if [ "$SH_SET" = no ] || [ "$SH_RSET" = yes ]; then
      declare -F _gate_share_cores >/dev/null 2>&1 || poker_unloaded "lib/gate.sh, which reads the share," share 3
    fi
    if [ "$SH_SET" = no ] && [ "$SH_RSET" = no ]; then
      printf 'share=%s reserve=%s cores=%s room=%s\n' \
        "$(gate_share)" "$(gate_reserve)" "$(_res_cores)" "$(_gate_share_cores)"
      exit 0
    fi
    if [ "$SH_SET" = yes ]; then
      case "$SH_ARG" in
        ''|*[!0-9]*) SH_BAD=yes ;;
        *) if [ "${#SH_ARG}" -gt 9 ]; then SH_BAD=yes
           else SH_N=$((10#$SH_ARG)); if [ "$SH_N" -ge 1 ] && [ "$SH_N" -le 100 ]; then SH_BAD=no; else SH_BAD=yes; fi; fi ;;
      esac
      if [ "$SH_BAD" = yes ]; then
        die "REFUSED — share $(printf '%q' "${SH_ARG:0:20}") is not a whole number from 1 to 100; the share is unchanged."
        exit 1
      fi
    fi
    if [ "$SH_RSET" = yes ] && ! gate_reserve_ok "$SH_RES"; then
      die "REFUSED — reserve $(printf '%q' "${SH_RES:0:20}") is not a decimal from 0 to the machine's cores ($(_res_cores)); usage: share [<1-100>] [reserve=<cores>]; nothing was changed."
      exit 2
    fi
    mkdir -p "$SH_DIR" 2>/dev/null || poker_unwritten "the share file (the share is unchanged)" "share with the same arguments" 1
    for SH_W in "share:$SH_SET:${SH_N:-}" "reserve:$SH_RSET:$SH_RES"; do
      IFS=: read -r SH_NAME SH_DO SH_VAL <<< "$SH_W"
      [ "$SH_DO" = yes ] || continue
      SH_TMP=""
      if bionic_need root.sh bionic_new && bionic_new "$SH_DIR/$SH_NAME.tmp" && SH_TMP="$BIONIC_NEW" \
         && printf '%s\n' "$SH_VAL" >| "$SH_TMP" 2>/dev/null && mv -f "$SH_TMP" "$SH_DIR/$SH_NAME" 2>/dev/null; then
        say "$SH_NAME set to $SH_VAL"
      else
        [ -z "$SH_TMP" ] || rm -f "$SH_TMP" 2>/dev/null
        poker_unwritten "the $SH_NAME file (the $SH_NAME is unchanged)" "share with the same arguments" 1
      fi
    done
    exit 0
    ;;

esac

# -- the parts: hooks/poker/*.sh, functions only, loaded in this order after every global; a part calls only one
# loaded before it. A part that cannot be read leaves its verbs unanswered, as a missing library does.
poker_part_missing() {  # <part> -> exits as loader_fail_open does, naming the part file it could not read
  BIONIC_LIB_MISSING="poker/$1.sh"; BIONIC_LIB_CANDS="$HOOK_DIR/poker"
  loader_fail_open "session-poker"
}
{ [ -r "$HOOK_DIR/poker/roster.sh" ] && . "$HOOK_DIR/poker/roster.sh"; } || poker_part_missing roster
{ [ -r "$HOOK_DIR/poker/line.sh" ] && . "$HOOK_DIR/poker/line.sh"; } || poker_part_missing line
{ [ -r "$HOOK_DIR/poker/sitrep.sh" ] && . "$HOOK_DIR/poker/sitrep.sh"; } || poker_part_missing sitrep
{ [ -r "$HOOK_DIR/poker/tick.sh" ] && . "$HOOK_DIR/poker/tick.sh"; } || poker_part_missing tick
{ [ -r "$HOOK_DIR/poker/plan.sh" ] && . "$HOOK_DIR/poker/plan.sh"; } || poker_part_missing plan
{ [ -r "$HOOK_DIR/poker/proof.sh" ] && . "$HOOK_DIR/poker/proof.sh"; } || poker_part_missing proof
{ [ -r "$HOOK_DIR/poker/judge.sh" ] && . "$HOOK_DIR/poker/judge.sh"; } || poker_part_missing judge
{ [ -r "$HOOK_DIR/poker/charter.sh" ] && . "$HOOK_DIR/poker/charter.sh"; } || poker_part_missing charter

poker_dispatch() {  # <verb's args> -> the part verb named by VERB
case "$VERB" in
  adopt) poker_verb_adopt "$@" ;;
  sweep) poker_verb_sweep "$@" ;;
  bind) poker_verb_bind "$@" ;;
  extend) poker_verb_extend "$@" ;;
  rule|rulings) poker_verb_rule "$@" ;;
  amend) poker_verb_amend "$@" ;;
  task-add) poker_verb_task_add "$@" ;;
  diagnose) poker_verb_diagnose ;;
  reviews-part) poker_verb_reviews_part "$@" ;;
  release) poker_verb_release "$@" ;;
  pr-facts) poker_verb_pr_facts "$@" ;;
  correction) poker_verb_correction ;;
  known-limits-part) poker_verb_known_limits_part "$@" ;;
  handoff) poker_verb_handoff "$@" ;;
  brief) poker_verb_brief "$@" ;;
  start) poker_verb_start ;;
  current) poker_verb_current "$@" ;;
  judge) poker_verb_judge "$@" ;;
  release-approval) poker_verb_release_approval "$@" ;;
  approve) poker_verb_approve "$@" ;;
  put) poker_verb_put ;;
  override) poker_verb_override ;;
  plan-amend) poker_verb_plan_amend ;;
  check-from) poker_verb_check_from ;;
  bypass) poker_verb_bypass ;;
  end) poker_verb_end ;;
  reopen) poker_verb_reopen ;;
  withdraw) poker_verb_queue ;;
  order) poker_verb_order "$@" ;;
  instruct) poker_verb_instruct ;;
  standing) poker_verb_standing ;;
  proof-add) poker_verb_proof_add "$@" ;;
  measure-again) poker_verb_measure_again ;;
  waive) poker_verb_waive "$@" ;;
  finding-move) poker_verb_finding_move "$@" ;;
  release-check) poker_verb_release_check "$@" ;;
  record-check) poker_verb_record_check ;;
  regression-run) poker_verb_regression_run "$@" ;;
  landing-report) poker_verb_landing_report "$@" ;;
  release-note) poker_verb_release_note "$@" ;;
  decisions) poker_verb_decisions "$@" ;;
  promote) poker_verb_promote "$@" ;;
  resume) poker_verb_resume "$@" ;;
  sitrep) poker_verb_sitrep "$@" ;;
  account) poker_verb_account ;;
  stop-run) poker_verb_stop_run "$@" ;;
  asks) poker_verb_asks ;;
  answer) poker_verb_answer ;;
  tick) if [ "${1:-}" = --watch ]; then poker_verb_watch_pass; else poker_verb_tick "$@"; fi ;;
esac
}

# One command, one fold (`proof_hold_begin`): every process a command starts reads one fold of the run's log, removed
# when it ends. The verbs that judge or read the facts fold the bound run in their own shell first.
POKER_HOLD_PRIMED="current judge release-approval tick resume sitrep"
poker_hold_prime() {  # <verb's args> -> the bound run's facts folded in this shell, for the verbs that read them; nothing otherwise
  local run
  case " $POKER_HOLD_PRIMED " in *" $VERB "*) ;; *) return 0 ;; esac
  # The verbs that read the sheet's instants hold the local zone first (`sitrep_zone_prime`); the watcher's pass reads none.
  # A pass whose look still holds runs no tick and reads only the merge, so it folds nothing.
  case "$VERB ${1:-}" in 'tick --watch') ! watch_pass_kept || return 0 ;; tick*|resume*|sitrep*) sitrep_zone_prime ;; esac
  [ "$VERB" != tick ] || git_hold "$(_bionic_root_abs "$PWD")" || :
  declare -F _proof_facts >/dev/null 2>&1 || return 0
  _proof_facts_libsum 2>/dev/null
  run="$(session_run "$(project_root "$PWD")" "${CLAUDE_CODE_SESSION_ID:-}" 2>/dev/null)" || return 0
  case "$run" in 'bound-open '*) [ ! -f "${run#bound-open }" ] || { _proof_facts "${run#bound-open }" >/dev/null 2>&1 && POKER_HELD_RUN="${run#bound-open }"; } ;; esac
  [ "$VERB" != tick ] || [ -z "$POKER_HELD_RUN" ] || { bionic_need units.sh units_plan_hold && units_plan_hold "$POKER_HELD_RUN"
    proof_step_held "$POKER_HELD_RUN" >/dev/null 2>&1; }
  return 0
}
# With no run the verb itself says so and writes nothing; an order alone is kept then.
bionic_need acts.sh acts_word || poker_unloaded "lib/acts.sh" "$VERB with the same arguments"
if acts_worded "${POKER_ARGS[@]}" && { [ "$VERB" = order ] || engaged_session "$(project_root "$PWD")" "${CLAUDE_CODE_SESSION_ID:-}"; }; then
  acts_word "${POKER_ARGS[@]}" || { die "REFUSED — $ACTS_WORD_SAID"; exit 1; }
fi
# shellcheck disable=SC2034  # read by hooks/poker/sitrep.sh, sourced below
POKER_HELD_RUN=""   # the bound run poker_hold_prime folded; a reader of its log by another path asks that fold (sitrep.sh `_sitrep_ledger_facts`)
if declare -F proof_hold_begin >/dev/null 2>&1 && proof_hold_begin; then
  ( trap 'run_last $?' EXIT; poker_hold_prime "$@"; poker_dispatch "$@" )
  POKER_HOLD_RC=$?; RUN_DEFAULT=""
  proof_hold_end
  exit "$POKER_HOLD_RC"
fi
poker_hold_prime "$@"
poker_dispatch "$@"
