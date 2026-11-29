#!/bin/bash
# payload/scripts/lib/refuse.sh — THE REFUSAL OBJECT AND ITS ONE RENDERER
# (epic-22 wave-01 task 11, REQ-E1, AC-E1.2/E1.3/E1.5; ADR-002 "a refusal is an
# object rendered once, not a string each hook formats").
#
# WHAT IT OWNS. A refusal is `{verb, fact, fix, detail}` and this file is the only
# place that turns one into bytes:
#
#   refuse <mode> <verb> <fact> <fix> <detail>
#         builds the object, validates it, emits it on the channels the table
#         below says the mode has, and EXITS the calling hook with the status that
#         mode needs. It does not return.
#   refuse_channel <mode> <field> -> one cell of the channel table, on stdout;
#         exit 1 and silent for an unknown mode or field.
#   refuse_modes -> the modes usable as a refusal channel, one per line.
#   refuse_plugin_root -> the plugin root this library was loaded from, for a fix line.
#   refuse_shell_word <word> [placeholder] -> <word> as one shell argument, quoted if needed.
#   refuse_quote <word> -> <word> as one single-quoted shell argument, always.
#   refuse_ordinary -> the list of ordinary answers, the answers that exit 0, one per line.
#   refuse_ordinary_exit <key> <code> -> the exit a command gives for <code>: 0 for an answer the list holds.
#
# THE VERDICT IS EXACTLY ONE LINE:
#
#     bionic: <verb> refused — <fact> (<fix>)
#
# and the model reads `detail` as well, over whichever channel the E1 measurement
# proved carries it. On `exit2`, which has one wire for both readers, `detail` follows
# the verdict after a blank line, bounded at twelve lines plus one `+N more` count —
# ADR-030, superseding ruling D-1, written into field 9 of the channel table below. On
# the two JSON modes the reader still gets the verdict alone, and `BIONIC_WALL_VERBOSE=1`
# is what puts `detail` on their user stream as well.
#
# THE ONE CLASS `detail` DOES NOT HANDLE (Step-6 critic, issue 4): a raw byte >= 0x80
# that is not valid UTF-8 passes through unescaped — `_refuse_json_escape` below
# escapes the control bytes, not this one — and both readers of the JSON substitute
# U+FFFD for it rather than failing, so the wire holds and the byte reaches the model
# altered. Lossy, never fail-open, and unhandled on purpose until a wall is measured
# putting non-UTF-8 bytes in `detail`.
#
# WHY IT EXISTS (surfaces map §B.3). 21 hook files carry 62 distinct refusal texts
# across four emission modes. `hooks/background-suite-guard.sh`'s
# run-arm heredoc is the twelve red lines Chris named. Every one of them is the model's
# instruction and the user's interruption printed to one stream, because the hook had
# nowhere else to put either half. This file is that other place.
#
# ── THE CHANNEL TABLE IS DATA, AND ITS SOURCE IS A MEASUREMENT ────────────────
#
# `BIONIC_REFUSE_TABLE` below is not a summary of how Claude Code is believed to
# behave. Every cell in it was measured on CLI 2.1.263 by task 10 and is quoted from
# `record/wave-01-plugin-only/e1-measurement.md`; the `source` column names the row.
# Cells the measurement could not establish carry the literal value `unverified`,
# never a guess. Task 12's attended run (§D-2 of the same file, findings F-D2-1..3)
# drove the three BLOCKING modes live and filled their `user_interactive` cells; the
# two non-blocking modes were never driven interactively and still say `unverified`,
# which is a gap named rather than a guess written.
#
# Eleven fields, `|`-separated, one row per mode. No cell may contain a `|`.
#
#   1  mode              the key callers pass to `refuse`
#   2  mechanism         what the hook actually does on the wire
#   3  refusal           `yes` iff this mode may carry a refusal at all
#   4  blocks            does the tool call / stop actually not happen
#   5  user_headless     what `claude -p`'s terminal shows — measured
#   6  user_interactive  what a live session's terminal shows — measured for the
#                        three blocking modes (§D-2), `unverified` for the other two
#   7  model             what reaches the model's context — measured
#   8  model_only        `yes` iff `detail` reaches the model and not the user
#   9  detail_to_user    does THIS renderer also put `detail` on the user stream
#   10 source            the measurement row every cell above is quoted from
#   11 whose             whose fix a refusal on this mode is: `person`, `agent`, or `n-a`
#                        for a mode that carries no refusal
#
# FIELD 11 DECIDES WHO IS INTERRUPTED. A refusal the person must act on (a permission, a
# broken install) is painted where the person reads it, and a refusal whose fix is the agent's
# goes to the agent alone. `duty` is the agent's channel at a turn end: the window gets one
# fixed line on the platform's non-error feedback route, the model gets the same line as its
# next instruction, and the whole refusal waits in the session's duty file for
# `session-poker.sh duty`. When a person's refusal and an agent's arise at one turn end,
# lib/fold.sh reads this field and the person's channel carries both, so the person's line is
# never lost to the quieter one.
#
# FIELD 9 IS THE SWITCH, AND IT IS `yes` FOR `exit2` ONLY. It is why the table is data
# rather than a `case`. On `deny` and `block` the split is real: `detail` rides the JSON
# reason, the user line rides stderr, and the user stream is one line. On `exit2` there is
# one wire for both — the CLI wraps the hook's stderr into the model's tool_result and,
# §D-2 finding F-D2-3 showed, paints that same stderr to the user in red, whole, under the
# refused tool's own header. So there is no split to spend: whatever `exit2` gives the
# model it gives the reader.
#
# RULING D-1, SUPERSEDED AND KEPT HERE. "A refusal is a sentence with a pointer" (Chris,
# 2026-09-07) spent that one wire on the line alone: `exit2` shipped with
# `detail_to_user=no`, the reader was interrupted by one sentence, and `detail` lived in
# the hook's own log and behind `BIONIC_WALL_VERBOSE=1`. Its reason was the reader's
# interruption; its cost was design D4's degradation taken deliberately — on `exit2` the
# model read the line and no more, so a migrated wall's `detail` had to be worth reading
# where it did land.
#
# ADR-030 REPLACED IT (`a refusal prints what it knows`, Chris 2026-09-19;
# .bionic/docs/adrs/epic-23-bionic-tech-debt/adr-030-a-refusal-prints-what-it-knows.md).
# What D-1 priced as one sentence of interruption cost one attempt per fault in the field:
# a wall computed its whole violation list — `units_validate`'s, at the evidence gate's
# dispatch-ledger arm and the governing-skill hook's Write arm — handed it to this
# renderer, and neither reader ever saw it, so a consumer's orchestrator sourced the
# validator by hand and met one fault per attempt across three days (seed A §8a,
# carry-over 8, research R2). The interruption is BOUNDED now rather than spent:
# `_refuse_fold_detail` below prints at most BIONIC_REFUSE_DETAIL_LINES lines of `detail`
# and then one line naming how many it held back. `deny` and `block` keep `no`, because
# they have somewhere else to put `detail`; only `exit2` had nowhere.
#
# tests/refuse.test.sh §2 and §6 assert both shapes literally rather than reading them
# back out of this table, which is why each flip of this cell made a row go red and be
# edited on purpose. §6 is the one that runs with `BIONIC_WALL_VERBOSE` unset.
#
# WHY exit2 IS STILL SUPPORTED. Nine of the real walls and all 21 loader walls use
# it, and four hook events in the roster (SubagentStop, PostToolUse, SessionStart,
# UserPromptSubmit) have no JSON refusal channel at all. A mode the tree needs is
# not made safer by leaving it out of the one renderer.
#
# A CALLER PICKS THE MODE BY AUDIENCE, NEVER BY HOW MANY FAULTS IT HOLDS (wave-19 T4,
# REQ-7). The dispatch gate once sent one brief fault on `exit2` and several on `deny`,
# so the same kind of refusal left at status 2 or 0 by count. Every brief or state fault
# there now leaves on `deny` — the model fixes the brief, and `detail` reaches it whole —
# and only its environment refusals, which the human at the machine fixes, keep `exit2`.
#
# THE MODE IS AN ARGUMENT AND NEVER AN ENVIRONMENT VARIABLE. `BIONIC_WALL_VERBOSE`
# is an env knob because it can only ADD output; the mode decides whether the wall
# blocks at all (`exit 2` versus `exit 0` with JSON), so an env spelling of it would
# be a bypass an agent turn could set on itself — the reason `loader_fail_closed`
# has no override either. A hook whose event is fixed assigns the mode to a local
# once and passes it at every site.
#
# `refuse` EXITS, IT DOES NOT RETURN. A wall that formats its refusal and then falls
# through to `exit 0` waves the action past itself, and that is the fail-DANGEROUS
# direction (.claude/rules/hook-authoring.md). Owning the exit here means a call site
# cannot forget it.
#
# A MALFORMED REFUSAL IS A PROGRAMMING ERROR AND STILL BLOCKS. A seven-word `fix`,
# a two-line `fact`, an unknown mode: each is refused loudly, through this file's own
# format under the verb `refuse-call`, with exit 2. Loud rather than truncated,
# because a silently shortened `fix` is a wrong instruction rather than a missing
# one; exit 2 rather than exit 1, because the wall the caller was building must
# still hold while its text is being fixed.
#
# A LINE THAT IS WIDE ONLY BECAUSE OF A VALUE KEEPS ITS RULE (wave-27 T47, A-orch-59). A wall
# that puts a user's value into its fact (a file name, a verb, a word from a brief) can pass the
# line width through no fault of its own, and refusing THAT call replaced the rule the wall was
# enforcing with `refuse-call refused — the user line is N columns`. Twice in one wave a wall
# met a long value and lost its refusal. So an over-wide line has its fact cut to fit with
# width.sh's `bionic_trunc` (the ellipsis counted inside the width, a character never split under
# either locale), printed under the caller's own verb, channel and exit, and the WHOLE fact is
# the first line of the detail, ahead of the caller's own, so the detail's line cap drops the
# caller's last line and never the fact. The fix is never cut, and nor is the verb: a fix over
# its budget, or a verb that leaves no column for any fact, is refused as before.
#
# THE CUT'S COST IS THE LINE'S, NOT THE VALUE'S (wave-27 T50, A-orch-84). `bionic_trunc` re-measures
# the whole string for every character it drops, so cutting a 20,000-character fact took 43
# seconds against a hook's timeout of 10. The fact is first shortened by bytes to four times the
# room it has (`_refuse_bytecut`, to a whole character; four bytes is the most one character
# takes), so the printed line is the one the unbounded cut prints. The detail still gets the
# whole fact.
#
# THE AUTHOR'S GUARD IS ONE ENVIRONMENT VARIABLE, BIONIC_REFUSE_STRICT. Cutting is right for a
# value an author could not know and wrong for a literal the author typed too long: that is a
# defect to find, not to paper over. Set to `1`, the variable makes an over-wide line refuse the
# call exactly as before T47 (same text, same exit). tests/lib/resolve-roots.sh, which every
# suite sources, sets it, so a suite run alone and a suite run by tests/run.sh both have it on;
# nothing under hooks/ or payload/ sets it, so a hook a real session runs never has it and cuts. It is read here
# and nowhere else, and it only ever decides between two ways of still refusing, never
# whether the wall blocks.
#
# BASH 3.2. No associative arrays, no `${var^^}`, no `mapfile`. The JSON is escaped
# by parameter expansion, not by `jq`: `jq` is a dependency this machine can lose
# (the loader block runs it with stderr closed for exactly that reason), and a wall
# that cannot format its refusal must not therefore fail open.
#
# SOURCED, NEVER EXECUTED. The only top-level commands are the loader's bootstrap and
# the soft source of width.sh below, which define functions and print nothing.
#
# [WALL: tests/refuse.test.sh]
# [WALL: tests/cross-gate-agreement-2.test.sh]

# width.sh, THE SOFT SOURCE — the idiom lib/run.sh uses for lib/roots.sh and
# lib/detect.sh for lib/deps.sh. The 100-column budget and the column counter that
# knows `—` is one column wide already have an owner; a second count of the same
# thing here is the duplication epic-19 W1 S9 removed.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need width.sh bionic_cols

# THE FIX BUDGET. Six words is REQ-E1/AC-E1.3's number. Forty columns is the same
# criterion's other half: AC-E1.3's regex is `\(.{1,40}\)$`, so a `fix` wider than
# that is a line the acceptance criterion rejects however few words it has. Both are
# enforced here so the library cannot emit a line its own criterion refuses.
BIONIC_REFUSE_FIX_WORDS=6
BIONIC_REFUSE_FIX_COLS=40

# THE DETAIL BUDGET (ADR-030). Twelve is the `exit2` row's own field 6, measured on CLI
# 2.1.263: an interactive terminal paints "about 12 lines then +N lines" and folds the rest
# away. A detail longer than that is bytes no reader sees, and a reader who cannot tell a
# fold from the end of a list reads a truncation as the whole answer. So the library bounds
# it here, and says how many lines it held back.
BIONIC_REFUSE_DETAIL_LINES=12

# _refuse_fold_detail <detail> -> at most BIONIC_REFUSE_DETAIL_LINES lines of it, plus one
# final line `+N more` when there were more. Empty in, nothing out.
#
# awk, NOT `head`: `producer | head -n 12` closes the pipe on the producer's thirteenth line,
# which is the SIGPIPE-under-`pipefail` class this tree has been bitten by twice (the
# `grep -q` rule in .claude/rules, and wave-14 T37, where every commit was falsely refused).
# awk reads its whole input, so there is no early exit against the producer, and it counts
# what it dropped without a second pass to learn the total.
#
# THE TRAILING NEWLINE IS TRIMMED BEFORE COUNTING (wave-16 T21; walk-2c882be.md §2). Several
# call sites build `detail` by appending "…\n" per row, so the value can already end in a
# newline. `printf '%s\n' "$1"` unconditionally appends its own, so a detail with one already
# on it produced TWO — and awk's NR counted the resulting empty final record as one more
# dropped line than the caller's content actually held (twenty real lines read as twenty-one
# records: `+8 more` became `+9 more`). The trim removes every trailing newline the caller's
# string carries, so the record count that follows reflects real lines only, regardless of
# how the caller terminated its string.
#
# THE DEFAULT IS IN THE EXPANSION, not only in the assignment above: a hook that sourced
# this library under `set -u` with the constant unset must still be able to format its
# refusal, and a wall that cannot format one must not therefore fail open.
_refuse_fold_detail() {
  [ -n "${1:-}" ] || return 0
  local _d="$1"
  # STRIP EVERY TRAILING NEWLINE FIRST, so `printf '%s\n'` below adds exactly one and awk's
  # NR counts real lines, not an extra empty record the caller's own terminator produced.
  while [ -n "$_d" ] && [ "${_d%$'\n'}" != "$_d" ]; do
    _d="${_d%$'\n'}"
  done
  printf '%s\n' "$_d" | awk -v max="${BIONIC_REFUSE_DETAIL_LINES:-12}" '
    NR <= max { print; next }
    { dropped++ }
    END { if (dropped > 0) printf "+%d more\n", dropped }'
}

# THE CHANNEL TABLE. Every cell quoted from record/wave-01-plugin-only/e1-measurement.md.
BIONIC_REFUSE_TABLE='exit2|exit 2 with the text on stderr|yes|yes|none|the whole stderr painted in red as the error result of the refused tool call, about 12 lines then "+N lines", for every non-Bash tool; a Bash call collapses to "Ran N shell commands" at the default view until ctrl+o|the full stderr text, wrapped in a synthetic is_error tool_result prefixed "PreToolUse:<tool> hook error"|no|yes|e1-measurement.md channel table, mode 1 + D-2|person
deny|PreToolUse JSON hookSpecificOutput.permissionDecision=deny with permissionDecisionReason, exit 0|yes|yes|none|nothing raw at the default view: "Ran 1 shell command" collapsed, then whatever the model says next; on a non-Bash tool the reason lands in the same is_error tool_result slot and is expected to paint as exit2 does — inferred, not measured|permissionDecisionReason verbatim, unwrapped, as a synthetic is_error tool_result|yes|no|e1-measurement.md channel table, mode 2 + D-2|agent
systemmessage|top-level JSON systemMessage, exit 0|no|no|none|unverified|nothing in the conversation: a stream-json system/informational event and no more|no|n-a|e1-measurement.md channel table, mode 3|n-a
block|JSON decision=block with reason on stdout, exit 0|yes|yes|none|nothing raw, and on PreToolUse the command RAN anyway ("Ran 2 shell commands", then its output) — not a reliable interactive block, so PreToolUse block is off the table|reason verbatim: an is_error tool_result on PreToolUse, a synthetic user turn "Stop hook feedback" on Stop|yes|no|e1-measurement.md channel table, mode 4 + D-2|person
additionalcontext|PreToolUse JSON hookSpecificOutput.additionalContext, exit 0|no|no|none|unverified|nothing: zero occurrences anywhere in the stream-json transcript|no|n-a|e1-measurement.md channel table, mode 5|n-a
duty|Stop JSON hookSpecificOutput.additionalContext holding one fixed line, exit 0; the whole refusal kept in the duty file of the session for session-poker.sh duty|yes|yes|none|one grey line "Stop hook says: <text>" under "Ran 1 stop hook", no error label and no hook error, and the turn continues|the fixed line as a system reminder, then the whole refusal when the model runs the duty verb|yes|no|record/wave-51-gaps-closed/T1.md Q2 variant ac (the window) and Q3 (stop_hook_active true after it)|agent'

# refuse_channel <mode> <field> -> the cell on stdout; exit 1, silent, for an
# unknown mode or field. The caller holds both names already, so a diagnostic here
# would be noise on a path that has one legitimate use: asking whether a mode exists.
refuse_channel() {
  local mode="${1:-}" field="${2:-}" idx="" cell=""
  case "$field" in
    mode) idx=1 ;;
    mechanism) idx=2 ;;
    refusal) idx=3 ;;
    blocks) idx=4 ;;
    user_headless) idx=5 ;;
    user_interactive) idx=6 ;;
    model) idx=7 ;;
    model_only) idx=8 ;;
    detail_to_user) idx=9 ;;
    source) idx=10 ;;
    whose) idx=11 ;;
    *) return 1 ;;
  esac
  # awk, not `grep | cut`: awk reads its whole input, so there is no early-exit
  # SIGPIPE against the producer under `pipefail` (.claude/rules, the `grep -q`
  # class), and `-F'|'` needs no quoting dance for a field separator that is also
  # a shell metacharacter.
  cell="$(printf '%s\n' "$BIONIC_REFUSE_TABLE" \
    | awk -F'|' -v m="$mode" -v i="$idx" '$1==m { print $i; f=1 } END { exit !f }')" || return 1
  printf '%s' "$cell"
}

# refuse_modes -> the modes that may carry a refusal, one per line, table order.
refuse_modes() {
  printf '%s\n' "$BIONIC_REFUSE_TABLE" | awk -F'|' '$3=="yes" { print $1 }'
}

# ── THE ORDINARY ANSWERS, BESIDE THE REFUSALS ─────────────────────────────────
#
# A command that answers "waiting", "busy", "nothing ran" or "no" to what it was asked has done its work: it exits 0
# and says the answer in its words. A refusal, a failed check, a stall and a row returned stay non-zero. This list is
# the one place that says which answers are ordinary: a command maps its code to its exit through it, and a reader that
# must tell an answer from a failure reads the same rows. Five fields, `|`-separated, one row an answer:
#
#   1  key      the answer's command, the first operand of `refuse_ordinary_exit`
#   2  command  the command as a session types it
#   3  code     the code the answer keeps inside the tool: a library's return, the run record's stamp, the roster's
#               run_rc=, the judge's `judged <N> exit <rc>` line. A reader of the record branches on it, never on
#               the exit, which is 0
#   4  word     the words that say the answer, which a caller that needs it reads in place of the exit
#   5  answer   what it means
#
# A command not admitted by the gate ran nothing and keeps 75 in its record (the shim's stamp, the roster's
# run_rc=75); one that a caller must tell from a green run says so through the note file BIONIC_NOT_ADMITTED names,
# never through its exit. Every other answer here is told from a success by its words alone: the tick's decision line,
# the CARD-EARLY line, the close's last line (`bionic: close-out refused — …`), which the tick's merge look reads.
BIONIC_ORDINARY_TABLE='ready|spawn-worktree.sh ready|75|WAITING|the landing waits its turn behind a row ahead or for room on the machine; run the same command again
ready|spawn-worktree.sh ready|75|BUSY|another landing holds the publish lock; run the same command again
door|tests/run.sh|75|refused at the gate|the gate admitted nothing, so no suite ran; the note gets one line
booked|booked.sh|75|did not admit|the gate did not admit the wrapped command, so it ran nothing; stamped rc=75
regression-run|session-poker.sh regression-run|75|did not admit the whole run|nothing ran and no log was written; the note gets one line
check|session-poker.sh current <N> --check|1|would refuse|the step would not advance; the lines under the verdict say why
judge|session-poker.sh judge <N>...|1|would refuse|a step would not advance; its block closes with judged <N> exit 1
tick|session-poker.sh tick|1|decision=NOTIFY|a row or a gate request wants the orchestrator; the lines above the decision line say which; decision=ON-YOU exits 0: ON-YOU — the run waits only on you
card-early|card.sh early <plan>|1|CARD-EARLY —|the release approval card may not render yet; the line on stderr names the first fact that fails
release-approval|session-poker.sh release-approval [<plan>]|1|CARD-EARLY —|the page is early: nothing is rendered or written, and the line on stderr says why
close-out|close-out.sh <plan> run|2|the tail runs once the merge is seen|the working branch is not merged yet; nothing is done, the merge ask stays open, and the close runs again once the merge is seen'

# refuse_ordinary -> the list, one row a line, table order.
refuse_ordinary() { printf '%s\n' "$BIONIC_ORDINARY_TABLE"; }

# refuse_ordinary_exit <key> <code> -> the exit for a command that gave <code>: 0 when the list holds an answer of
# <key> with that code, else <code> itself. Where a command exits, it asks this once, so the code its answer keeps
# inside the tool and the exit it gives are told apart in one place.
refuse_ordinary_exit() {
  local key="${1:-}" code="${2:-}"
  case "$code" in ''|*[!0-9]*) printf '%s' "${code:-1}"; return 0 ;; esac
  if [ "$code" -ne 0 ] && printf '%s\n' "$BIONIC_ORDINARY_TABLE" \
      | awk -F'|' -v k="$key" -v c="$code" '$1 == k && $3 == c { f = 1 } END { exit !f }'; then
    code=0
  fi
  printf '%s' "$code"
}

# _refuse_words <string> -> its word count. `set -f` because a `fix` naming a path
# or a glob must be counted, not expanded; the subshell keeps the option local.
_refuse_words() {
  ( set -f; set -- ${1:-}; printf '%s' "$#" )
}

# _refuse_json_escape <string> -> the string as a JSON string body (no quotes).
# Backslash FIRST, or every escape this function adds is escaped again.
#
# EVERY CODE POINT BELOW U+0020, not just the five with a short spelling (Step-6
# review F-1). JSON forbids all of them unescaped, and `detail` is not a field this
# library controls: farm-out-reminder.sh interpolates the model's own Bash command
# text into it, scrubbed for secrets and truncated but never filtered for control
# bytes. One raw 0x01 makes the whole `deny` verdict unparseable, and `deny` exits 0
# — so the wall would report success while telling the CLI nothing, which is the
# fail-OPEN direction. The five keep their short forms because a reader of a hook log
# should see `\n` rather than `\u000a`; the rest go to `\u00XX`.
#
# STILL PARAMETER EXPANSION, NEVER `jq` — the header's reason stands, and the sweep
# adds no external process either: `printf -v` is a builtin and every test below is a
# glob. NO `[[:cntrl:]]` FAST PATH GUARDING THE LOOP: the class is locale-defined and
# a locale in which it stopped matching would put us back to emitting invalid JSON,
# silently. 28 substring globs on the REFUSAL path is not a cost worth that risk.
# NUL needs no arm: bash cannot hold one in a variable.
_refuse_json_escape() {
  local s="${1:-}"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\n'/\\n}"
  local _c _e _i
  for _i in 1 2 3 4 5 6 7 8 11 12 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31; do
    printf -v _c "\\$(printf '%03o' "$_i")"
    case "$s" in *"$_c"*) ;; *) continue ;; esac
    printf -v _e '\\u%04x' "$_i"
    s="${s//$_c/$_e}"
  done
  printf '%s' "$s"
}

# _refuse_selfrefuse <fact> <fix> — the library refusing its own caller, in the
# library's own format, fail-closed. The fact is held inside the line budget by
# width.sh's truncator so that a malformed call carrying a long path still produces
# a line that satisfies the format contract it is complaining about.
_refuse_selfrefuse() {
  local fact="${1:-}" fix="${2:-}"
  # 30 columns for `bionic: refuse-call refused — ` and 3 for ` (` + `)`.
  fact="$(bionic_trunc "$fact" $((BIONIC_LINE_WIDTH - 33 - $(bionic_cols "$fix"))))"
  printf 'bionic: refuse-call refused — %s (%s)\n' "$fact" "$fix" >&2
  exit 2
}

# _refuse_bytecut <string> <bytes> — the string cut to at most <bytes> bytes, and to a whole
# character: a cut that lands inside one drops that character, lead byte and all. This is the
# cheap first cut that keeps `bionic_trunc`, which re-measures the whole string for every
# character it drops, off a value of any length (wave-27 T50): the caller hands it four times
# the room it has, and four bytes is the most one character takes. The locale is this
# function's own, as in `bionic_trunc` (width.sh): bytes under either caller locale.
_refuse_bytecut() {
  local s="${1:-}" n="${2:-0}" next last
  local LC_ALL=C
  [ "${#s}" -gt "$n" ] || { printf '%s' "$s"; return 0; }
  next="${s:n:1}"
  s="${s:0:n}"
  case "$next" in
    [$'\200'-$'\277'])   # the byte after the cut continues a character: it is not whole
      while [ -n "$s" ]; do
        last="${s:${#s}-1}"
        s="${s%?}"
        case "$last" in
          [$'\200'-$'\277']) ;;
          *) break ;;
        esac
      done ;;
  esac
  printf '%s' "$s"
}

# _refuse_log_need <verb> <fix> <fact> — a fix opening `needs: ` is a person's exit, and a person's exit met
# during a run is an event on that run's landing record, which its reader counts. Its reason is what was
# refused and what it needs, as the user line says them: the interface lacked a door. SOFT TO THE END: a
# subshell with both streams closed, so a library that will not load, an unbound session or a failed
# append changes nothing about the refusal's streams or exit, and a library the hook never asked for is
# not left defined in it. Nothing is written when no plan is bound: there is no run to count it against.
_refuse_log_need() {
  case "$2" in "needs: "*) ;; *) return 0 ;; esac
  [ -n "${BIONIC_ROOT:-}" ] && [ -n "${BIONIC_SID:-}" ] || return 0
  (
    bionic_need run.sh session_plan || exit 0
    bionic_need line.sh line_hand_event || exit 0
    plan="$(session_plan "$BIONIC_ROOT" "$BIONIC_SID")" || exit 0
    line_hand_event "$plan" refusal "$3 ($2)" needs=person "wall=$1"
  ) >/dev/null 2>&1 || :
}

# THE DUTY CHANNEL'S TWO PIECES. The line is the whole of what the window shows, so it is fixed:
# the platform paints it as `Stop hook says: <line>`, and at 61 columns or fewer the window's line
# keeps to 80. The reason it stands for is the session's duty file, one per session, replaced by
# each duty, so it always holds the duty the turn-end hook last named.
BIONIC_REFUSE_DUTY_LINE="bionic: a duty is owed; run session-poker.sh duty"

# refuse_duty_path <root> <sid> -> the session's duty file; rc 1 and nothing when either is missing
# or the session id is not one lib/context.sh admits, so no value can steer the path elsewhere.
refuse_duty_path() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  case "$2" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/duty-%s.state' "$1" "$2"
}

# _refuse_duty_keep <text> -> rc 0 when the whole refusal is in the session's duty file. It writes
# only into a state directory that is already there and is no link, never through a link at the
# file's own name, and whole: a file beside it, renamed into place, so the duty verb never reads a
# half-written reason. Any rc 1 sends the whole refusal down the context instead, so a duty with
# nowhere to keep its reason still reaches the model whole.
_refuse_duty_keep() {
  local f d tmp
  f="$(refuse_duty_path "${BIONIC_ROOT:-}" "${BIONIC_SID:-}")" || return 1
  d="${f%/*}"
  [ -d "$d" ] && [ ! -L "$d" ] && [ ! -L "${d%/*}" ] || return 1
  [ -L "$f" ] && return 1
  tmp="$(mktemp "$d/.duty.XXXXXX" 2>/dev/null)" || return 1
  printf '%s\n' "${1:-}" > "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
  [ -L "$f" ] && { rm -f "$tmp"; return 1; }
  mv -f "$tmp" "$f" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# refuse <mode> <verb> <fact> <fix> <detail> — the whole interface. Exits.
refuse() {
  if [ "$#" -ne 5 ]; then
    _refuse_selfrefuse "refuse takes 5 arguments and got $#" "pass mode verb fact fix detail"
  fi
  local mode="$1" verb="$2" fact="$3" fix="$4" detail="$5"

  # (a) THE MODE must be a refusal channel. `systemmessage` and `additionalcontext`
  # are in the table because the measurement covered them and a later reader needs
  # to see WHY they are not options; neither was shown reaching the model, so
  # routing a refusal over one would drop it in silence.
  if [ "$(refuse_channel "$mode" refusal 2>/dev/null || echo no)" != "yes" ]; then
    _refuse_selfrefuse "\"$mode\" is not a refusal channel" "pick one from refuse_modes"
  fi

  # (b) THE VERB is the regex's `[a-z-]+` and nothing else.
  case "$verb" in
    ""|*[!a-z-]*) _refuse_selfrefuse "verb \"$verb\" is not lower-case letters and hyphens" "rename the verb" ;;
  esac

  # (c) ONE LINE means one line. A newline in `fact` or `fix` would emit two.
  case "$fact" in
    "") _refuse_selfrefuse "the fact field is empty" "name the fact refused" ;;
    *"
"*) _refuse_selfrefuse "the fact field carries a newline" "make the fact one line" ;;
  esac
  case "$fix" in
    "") _refuse_selfrefuse "the fix field is empty" "name one repairing command" ;;
    *"
"*) _refuse_selfrefuse "the fix field carries a newline" "make the fix one line" ;;
  esac

  # (d) THE FIX BUDGET, both halves, loud and never truncated.
  local fix_words fix_cols
  fix_words="$(_refuse_words "$fix")"
  if [ "$fix_words" -gt "$BIONIC_REFUSE_FIX_WORDS" ]; then
    _refuse_selfrefuse "the fix field has $fix_words words, max $BIONIC_REFUSE_FIX_WORDS" "shorten the fix"
  fi
  fix_cols="$(bionic_cols "$fix")"
  if [ "$fix_cols" -gt "$BIONIC_REFUSE_FIX_COLS" ]; then
    _refuse_selfrefuse "the fix field is $fix_cols columns, max $BIONIC_REFUSE_FIX_COLS" "shorten the fix"
  fi

  # (e) THE LINE BUDGET. width.sh's 100, counted in columns, because the em dash is
  # three bytes and one column and a byte count would pass a line that wraps. A line over it
  # has its FACT cut to fit (wave-27 T47) unless BIONIC_REFUSE_STRICT is `1`, in which case
  # the call is refused as it always was. Only the fact is cut: the verb and the fix are the
  # caller's and the library's, and a line too wide to hold even one column of fact after
  # them is refused as before.
  local line="bionic: $verb refused — $fact ($fix)"
  local line_cols fact_whole="" nl=$'\n' room
  line_cols="$(bionic_cols "$line")"
  if [ "$line_cols" -gt "$BIONIC_LINE_WIDTH" ]; then
    if [ "${BIONIC_REFUSE_STRICT:-}" = "1" ]; then
      _refuse_selfrefuse "the user line is $line_cols columns, max $BIONIC_LINE_WIDTH" "shorten the fact"
    fi
    # `bionic: <verb> refused — ` before the fact, ` (<fix>)` after it. `bionic_trunc` reads a
    # budget of 0 or less as "unbounded", so the floor is checked here, not left to it.
    room=$(( BIONIC_LINE_WIDTH - $(bionic_cols "bionic: $verb refused — ") - 3 - fix_cols ))
    if [ "$room" -lt 1 ]; then
      _refuse_selfrefuse "the user line is $line_cols columns, max $BIONIC_LINE_WIDTH" "shorten the fact"
    fi
    fact_whole="$fact"
    fact="$(bionic_trunc "$(_refuse_bytecut "$fact" $((room * 4)))" "$room")"
    # A fact the pre-cut's walk-back empties (continuation bytes with no lead byte, wave-27 T58) was
    # still cut: the line shows the ellipsis where it stood, never an empty fact.
    [ -n "$fact" ] || fact="…"
    line="bionic: $verb refused — $fact ($fix)"
    line_cols="$(bionic_cols "$line")"
    if [ "$line_cols" -gt "$BIONIC_LINE_WIDTH" ]; then
      _refuse_selfrefuse "the user line is $line_cols columns, max $BIONIC_LINE_WIDTH" "shorten the fact"
    fi
  fi

  # (f) THE TWO PRODUCTS. `user_out` is what the user stream carries; `model_out` is
  # what the model reads. They differ by `detail` and by nothing else.
  #
  # A CUT FACT IS GIVEN WHOLE AS THE FIRST LINE OF THE DETAIL (wave-27 T47). It goes in front
  # of the caller's detail, so the detail cap below drops the caller's LAST line and never the
  # fact the line was cut from.
  if [ -n "$fact_whole" ]; then
    detail="$fact_whole${detail:+$nl$detail}"
  fi
  local user_out="$line" model_out="$line"
  if [ -n "$detail" ]; then
    model_out="$line

$detail"
    # THE KNOB IS STILL PURE ADDITION, AND THE BOUND IS FOR THE PATH NOBODY ASKED FOR
    # (ADR-030, A-T4.2). Two different readers reach `detail` on the user stream. One did
    # not ask for it: the channel hands it over because there is nowhere else to put it,
    # and twelve lines is what that reader's terminal paints before folding the rest away,
    # so the library folds it on the way out and no call site can exceed the rule. The
    # other TYPED `BIONIC_WALL_VERBOSE=1` to see the facts — the header's reason for the
    # knob being an env variable at all is that it can only ADD output — and bounding what
    # that reader explicitly asked for would delete diagnostics on the one path whose whole
    # purpose is to show them. So: knob set, the whole detail; channel, the bounded one.
    # `model_out` is untouched either way, which is what keeps a model-only channel's
    # detail whole — one fault's or a findings list's (wave-12 T17; wave-19 T4).
    if [ "${BIONIC_WALL_VERBOSE:-}" = "1" ]; then
      user_out="$model_out"
    elif [ "$(refuse_channel "$mode" detail_to_user)" = "yes" ]; then
      user_out="$line

$(_refuse_fold_detail "$detail")"
    fi
  fi

  _refuse_log_need "$verb" "$fix" "$fact"

  # (g) THE WIRE. One case, three modes, and the exit status is part of each.
  case "$mode" in
    exit2)
      # ONE STREAM FOR BOTH. stderr is what the CLI hands the model on exit 2, and
      # it is what an interactive terminal may paint; `detail_to_user` above already
      # decided whether `detail` is on it.
      printf '%s\n' "$user_out" >&2
      exit 2
      ;;
    deny)
      printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' \
        "$(_refuse_json_escape "$model_out")"
      printf '%s\n' "$user_out" >&2
      exit 0
      ;;
    block)
      printf '{"decision":"block","reason":"%s"}\n' "$(_refuse_json_escape "$model_out")"
      printf '%s\n' "$user_out" >&2
      exit 0
      ;;
    duty)
      # NOTHING ON THE PERSON'S STREAM: the fixed line on the platform's feedback route is the
      # only thing the window shows, and the context holds the turn as a block would, through the
      # same `stop_hook_active` guard, so the duty binds once.
      local ctx="$model_out"
      if _refuse_duty_keep "$model_out"; then ctx="$BIONIC_REFUSE_DUTY_LINE"; fi
      printf '{"hookSpecificOutput":{"hookEventName":"Stop","additionalContext":"%s"}}\n' "$(_refuse_json_escape "$ctx")"
      exit 0
      ;;
  esac

  # UNREACHABLE while (a) and (g) agree on the mode list, and fail-closed if they
  # ever stop agreeing: a mode the table calls a refusal channel and this case does
  # not emit would otherwise fall out of `refuse` with status 0 and wave the action
  # through.
  _refuse_selfrefuse "\"$mode\" is a refusal channel with no emitter" "add the emitter to refuse.sh"
}

# ---------- THE FIX LINE'S PIECES (wave-24 T13, D10) ----------
#
# EVERY REFUSAL PRINTS ITS FIX OR SAYS WHY IT CANNOT. A fix that is a command is printed as
# one a reader can paste: the real root, the real names, every word quoted as a shell reads
# it. These three were the budget arm's own (lib/walls.sh) until the landing refusal in
# lib/stop.sh needed the same line, so they live beside the renderer every refusing hook
# already sources.
#
# THE PLUGIN ROOT is the tree this library was loaded from. `$BIONIC_LIB` is
# `<root>/scripts/lib`, and `hooks/` sits beside `scripts/` in every layout the loader
# accepts, so `<root>/hooks/<verb>.sh` is a path a reader can paste, never the
# `<plugin-root>` placeholder. When the loader's variable is absent the placeholder is the
# honest fallback.
refuse_plugin_root() {  # -> the plugin root, or <plugin-root>
  local _root=""
  if [ -n "${BIONIC_LIB:-}" ] && [ -d "$BIONIC_LIB/../.." ]; then
    _root="$(cd "$BIONIC_LIB/../.." 2>/dev/null && pwd)" || _root=""
  fi
  printf '%s' "${_root:-<plugin-root>}"
}

# refuse_quote <word> -> the word single-quoted, an embedded `'` closed, escaped and reopened.
refuse_quote() {
  printf "'%s'" "$(printf '%s' "${1-}" | sed "s/'/'\\\\''/g")"
}

# refuse_shell_word <word> [placeholder] -> <word> as one shell argument: bare when it is made
# only of characters no shell treats specially, single-quoted otherwise. An empty word prints
# the placeholder, unquoted.
refuse_shell_word() {
  case "${1:-}" in
    '') printf '%s' "${2:-}" ;;
    *[!A-Za-z0-9._/@:+=,-]*) refuse_quote "$1" ;;
    *) printf '%s' "$1" ;;
  esac
}
