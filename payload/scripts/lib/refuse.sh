#!/bin/bash
# payload/scripts/lib/refuse.sh — the one renderer of a refusal, `{verb, fact, fix, detail}`.
#   refuse <mode> <verb> <fact> <fix> <detail>   prints `bionic: <verb> refused — <fact> (<fix>)` on the mode's
#                                                channels and EXITS with the mode's status
# On `exit2`, one wire for both readers, a bounded `detail` follows the line; on the JSON modes the user sees the line
# alone unless BIONIC_WALL_VERBOSE=1. The mode is an argument, never an environment value a turn could set. A
# malformed call is refused as `refuse-call`, exit 2. A line too wide for its fact has the fact cut and given whole as
# the detail's first line, unless BIONIC_REFUSE_STRICT=1, which suites set. JSON is escaped without `jq`. bash 3.2.
# [WALL: tests/refuse.test.sh]
# [WALL: tests/cross-gate-agreement-2.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need width.sh bionic_cols

# The fix budget, the acceptance regex `\(.{1,40}\)$`.
BIONIC_REFUSE_FIX_WORDS=6
BIONIC_REFUSE_FIX_COLS=40

# A terminal paints about twelve lines, then folds.
BIONIC_REFUSE_DETAIL_LINES=12

# _refuse_fold_detail <detail> -> at most BIONIC_REFUSE_DETAIL_LINES lines, then `+N more`; awk reads all its input.
_refuse_fold_detail() {
  [ -n "${1:-}" ] || return 0
  local _d="$1"
  while [ -n "$_d" ] && [ "${_d%$'\n'}" != "$_d" ]; do
    _d="${_d%$'\n'}"
  done
  printf '%s\n' "$_d" | awk -v max="${BIONIC_REFUSE_DETAIL_LINES:-12}" '
    NR <= max { print; next }
    { dropped++ }
    END { if (dropped > 0) printf "+%d more\n", dropped }'
}

# The channel table, each cell measured: mode, mechanism, refusal, blocks, user_headless, user_interactive, model,
# model_only, detail_to_user, source, whose (whose fix: person, agent, n-a).
BIONIC_REFUSE_TABLE='exit2|exit 2 with the text on stderr|yes|yes|none|the whole stderr painted in red as the error result of the refused tool call, about 12 lines then "+N lines", for every non-Bash tool; a Bash call collapses to "Ran N shell commands" at the default view until ctrl+o|the full stderr text, wrapped in a synthetic is_error tool_result prefixed "PreToolUse:<tool> hook error"|no|yes|e1-measurement.md channel table, mode 1 + D-2|person
deny|PreToolUse JSON hookSpecificOutput.permissionDecision=deny with permissionDecisionReason, exit 0|yes|yes|none|nothing raw at the default view: "Ran 1 shell command" collapsed, then whatever the model says next; on a non-Bash tool the reason lands in the same is_error tool_result slot and is expected to paint as exit2 does — inferred, not measured|permissionDecisionReason verbatim, unwrapped, as a synthetic is_error tool_result|yes|no|e1-measurement.md channel table, mode 2 + D-2|agent
systemmessage|top-level JSON systemMessage, exit 0|no|no|none|unverified|nothing in the conversation: a stream-json system/informational event and no more|no|n-a|e1-measurement.md channel table, mode 3|n-a
block|JSON decision=block with reason on stdout, exit 0|yes|yes|none|nothing raw, and on PreToolUse the command RAN anyway ("Ran 2 shell commands", then its output) — not a reliable interactive block, so PreToolUse block is off the table|reason verbatim: an is_error tool_result on PreToolUse, a synthetic user turn "Stop hook feedback" on Stop|yes|no|e1-measurement.md channel table, mode 4 + D-2|person
additionalcontext|PreToolUse JSON hookSpecificOutput.additionalContext, exit 0|no|no|none|unverified|nothing: zero occurrences anywhere in the stream-json transcript|no|n-a|e1-measurement.md channel table, mode 5|n-a
duty|Stop JSON hookSpecificOutput.additionalContext holding one fixed line, exit 0; the whole refusal kept in the duty file of the session for session-poker.sh duty|yes|yes|none|one grey line "Stop hook says: <text>" under "Ran 1 stop hook", no error label and no hook error, and the turn continues|the fixed line as a system reminder, then the whole refusal when the model runs the duty verb|yes|no|record/wave-51-gaps-closed/T1.md Q2 variant ac (the window) and Q3 (stop_hook_active true after it)|agent'

# refuse_channel <mode> <field> -> the cell; exit 1, silent, when unknown.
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
  cell="$(printf '%s\n' "$BIONIC_REFUSE_TABLE" \
    | awk -F'|' -v m="$mode" -v i="$idx" '$1==m { print $i; f=1 } END { exit !f }')" || return 1
  printf '%s' "$cell"
}

# refuse_modes -> the modes that may carry a refusal.
refuse_modes() {
  printf '%s\n' "$BIONIC_REFUSE_TABLE" | awk -F'|' '$3=="yes" { print $1 }'
}

# The ordinary answers exit 0 and say so in words; `code` is kept in the tool and the record, where readers branch.
# Fields: key, command, code, word, answer.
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

refuse_ordinary() { printf '%s\n' "$BIONIC_ORDINARY_TABLE"; }

# refuse_ordinary_exit <key> <code> -> 0 when the list holds <key> with <code>, else <code>.
refuse_ordinary_exit() {
  local key="${1:-}" code="${2:-}"
  case "$code" in ''|*[!0-9]*) printf '%s' "${code:-1}"; return 0 ;; esac
  if [ "$code" -ne 0 ] && printf '%s\n' "$BIONIC_ORDINARY_TABLE" \
      | awk -F'|' -v k="$key" -v c="$code" '$1 == k && $3 == c { f = 1 } END { exit !f }'; then
    code=0
  fi
  printf '%s' "$code"
}

# _refuse_words <string> -> its word count, globs not expanded.
_refuse_words() {
  ( set -f; set -- ${1:-}; printf '%s' "$#" )
}

# _refuse_json_escape <string> -> a JSON string body, every code point below U+0020 escaped (one raw byte would
# make `deny` say nothing while exiting 0). No `[[:cntrl:]]`: it is locale-defined.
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

# _refuse_selfrefuse <fact> <fix>: the library refusing its caller, the fact cut to the line budget, exit 2.
_refuse_selfrefuse() {
  local fact="${1:-}" fix="${2:-}"
  # 30 columns for `bionic: refuse-call refused — `, 3 for ` (` and `)`.
  fact="$(bionic_trunc "$fact" $((BIONIC_LINE_WIDTH - 33 - $(bionic_cols "$fix"))))"
  printf 'bionic: refuse-call refused — %s (%s)\n' "$fact" "$fix" >&2
  exit 2
}

# _refuse_bytecut <string> <bytes> -> at most <bytes> bytes on a whole character, the cheap cut before `bionic_trunc`.
_refuse_bytecut() {
  local s="${1:-}" n="${2:-0}" next last
  local LC_ALL=C
  [ "${#s}" -gt "$n" ] || { printf '%s' "$s"; return 0; }
  next="${s:n:1}"
  s="${s:0:n}"
  case "$next" in
    [$'\200'-$'\277'])   # a continuation byte: the character is not whole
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

# _refuse_log_need <verb> <fix> <fact>: a `needs: ` fix is logged as a hand event on the bound run, in a silent subshell.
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

# The one line the window shows for a duty; the reason waits in the duty file.
BIONIC_REFUSE_DUTY_LINE="bionic: a duty is owed; run session-poker.sh duty"

# refuse_duty_path <root> <sid> -> the session's duty file; 1 when either is missing or the id is not admitted.
refuse_duty_path() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  case "$2" in *[!A-Za-z0-9_-]*) return 1 ;; esac
  printf '%s/.bionic/tmp/duty-%s.state' "$1" "$2"
}

# _refuse_duty_keep <text> -> 0 when the refusal is renamed into the duty file, never through a link.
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

# refuse <mode> <verb> <fact> <fix> <detail>. Exits.
refuse() {
  if [ "$#" -ne 5 ]; then
    _refuse_selfrefuse "refuse takes 5 arguments and got $#" "pass mode verb fact fix detail"
  fi
  local mode="$1" verb="$2" fact="$3" fix="$4" detail="$5"

  # (a) The mode must carry a refusal.
  if [ "$(refuse_channel "$mode" refusal 2>/dev/null || echo no)" != "yes" ]; then
    _refuse_selfrefuse "\"$mode\" is not a refusal channel" "pick one from refuse_modes"
  fi

  # (b) The verb is `[a-z-]+`.
  case "$verb" in
    ""|*[!a-z-]*) _refuse_selfrefuse "verb \"$verb\" is not lower-case letters and hyphens" "rename the verb" ;;
  esac

  # (c) One line each.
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

  # (d) The fix budget, never truncated.
  local fix_words fix_cols
  fix_words="$(_refuse_words "$fix")"
  if [ "$fix_words" -gt "$BIONIC_REFUSE_FIX_WORDS" ]; then
    _refuse_selfrefuse "the fix field has $fix_words words, max $BIONIC_REFUSE_FIX_WORDS" "shorten the fix"
  fi
  fix_cols="$(bionic_cols "$fix")"
  if [ "$fix_cols" -gt "$BIONIC_REFUSE_FIX_COLS" ]; then
    _refuse_selfrefuse "the fix field is $fix_cols columns, max $BIONIC_REFUSE_FIX_COLS" "shorten the fix"
  fi

  # (e) The line budget, in columns; an over-wide line has its fact cut unless strict.
  local line="bionic: $verb refused — $fact ($fix)"
  local line_cols fact_whole="" nl=$'\n' room
  line_cols="$(bionic_cols "$line")"
  if [ "$line_cols" -gt "$BIONIC_LINE_WIDTH" ]; then
    if [ "${BIONIC_REFUSE_STRICT:-}" = "1" ]; then
      _refuse_selfrefuse "the user line is $line_cols columns, max $BIONIC_LINE_WIDTH" "shorten the fact"
    fi
  # `bionic_trunc` reads a budget of 0 or less as unbounded, so the floor is checked here.
    room=$(( BIONIC_LINE_WIDTH - $(bionic_cols "bionic: $verb refused — ") - 3 - fix_cols ))
    if [ "$room" -lt 1 ]; then
      _refuse_selfrefuse "the user line is $line_cols columns, max $BIONIC_LINE_WIDTH" "shorten the fact"
    fi
    fact_whole="$fact"
    fact="$(bionic_trunc "$(_refuse_bytecut "$fact" $((room * 4)))" "$room")"
    [ -n "$fact" ] || fact="…"
    line="bionic: $verb refused — $fact ($fix)"
    line_cols="$(bionic_cols "$line")"
    if [ "$line_cols" -gt "$BIONIC_LINE_WIDTH" ]; then
      _refuse_selfrefuse "the user line is $line_cols columns, max $BIONIC_LINE_WIDTH" "shorten the fact"
    fi
  fi

  # (f) `user_out` and `model_out` differ by `detail`; a cut fact leads the detail.
  if [ -n "$fact_whole" ]; then
    detail="$fact_whole${detail:+$nl$detail}"
  fi
  local user_out="$line" model_out="$line"
  if [ -n "$detail" ]; then
    model_out="$line

$detail"
    # The knob shows the whole detail; a channel that hands it over unasked bounds it.
    if [ "${BIONIC_WALL_VERBOSE:-}" = "1" ]; then
      user_out="$model_out"
    elif [ "$(refuse_channel "$mode" detail_to_user)" = "yes" ]; then
      user_out="$line

$(_refuse_fold_detail "$detail")"
    fi
  fi

  _refuse_log_need "$verb" "$fix" "$fact"

  # (g) The wire.
  case "$mode" in
    exit2)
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
      # Nothing on the person's stream.
      local ctx="$model_out"
      if _refuse_duty_keep "$model_out"; then ctx="$BIONIC_REFUSE_DUTY_LINE"; fi
      printf '{"hookSpecificOutput":{"hookEventName":"Stop","additionalContext":"%s"}}\n' "$(_refuse_json_escape "$ctx")"
      exit 0
      ;;
  esac

  # Fail closed if (a) and (g) ever disagree on the modes.
  _refuse_selfrefuse "\"$mode\" is a refusal channel with no emitter" "add the emitter to refuse.sh"
}

# refuse_plugin_root: `$BIONIC_LIB/../..`, so a fix names a real path.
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

# refuse_shell_word <word> [placeholder] -> <word> bare when safe, single-quoted otherwise; empty prints the placeholder.
refuse_shell_word() {
  case "${1:-}" in
    '') printf '%s' "${2:-}" ;;
    *[!A-Za-z0-9._/@:+=,-]*) refuse_quote "$1" ;;
    *) printf '%s' "$1" ;;
  esac
}
