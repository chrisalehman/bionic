#!/bin/bash
# payload/scripts/lib/said.sh — what the user typed (epic-23 wave-28 T42; REQ-8 AC-8.9, D34).
#
# WHAT IT OWNS. One question: do these words stand in a prompt the user typed in this run?
#
#     user_said <text> [<plan>] [<after>]
#                        0  the text, folded, stands in a typed prompt as WHOLE WORDS, and is enough of them
#                        1  it stands in none as whole words (white space alone says nothing)
#                        2  no transcript of the sessions read can be found or read; every caller refuses
#                        3  it stands in one as whole words, but is under SAID_MIN_WORDS words and is no
#                           whole prompt; with an <after>, it is under SAID_MIN_WORDS words and stands in no
#                           prompt typed after that instant (below)
#                        and, beside the status, three variables (it prints nothing):
#                        SAID_SESSION   on 0, the session whose transcript holds the words; else empty
#                        SAID_SESSIONS  the sessions whose transcripts were read, space-separated, in order
#                        SAID_TRIED     the sessions asked for, space-separated, in order (read or not)
#                        SAID_REFUSED   the sessions the project does not witness, one `<sid> (<reason>)` per
#                                       line, in order; never read (below)
#
# EVERY RECORDED SESSION OF THE RUN (wave-36 T9; spec D10, design ledger Δ3 "D5 1"; AC-4.2). A `/clear`
# re-keys the session, and the words typed before it stand in the predecessor's transcript. With a <plan>,
# the sessions read are the run's (lib/binding.sh `bind_sessions`, the reader's answer of what the binding
# acts appended), in the order they bound, then this session when the run does not hold it; with none,
# this session alone, as before. The first session, in that order, whose transcript holds
# the words as enough whole words answers 0 and is named in SAID_SESSION; else a quote that is short in
# any of them is 3; else 1. A recorded session whose transcript is gone is skipped; 2 only when none of
# them can be read. The verbs quote the session beside the words: `words="<words>" session=<sid>`.
#
# THE PROJECT WITNESSES A SESSION (wave-37 T5; D9, ADR-058). A `- session:` line is plan text, and one a
# hand or an agent appends reads exactly as one a binding act wrote; so the plan only NAMES a session, and
# the project proves it. A session, the plan's or this one, is read only when (1) `.bionic/tmp/loaded-<sid>
# .state` exists under this root (session-start writes it at every start, close-out spares a live session's, and
# `said_marker` below writes this session's again), and
# (2) its transcript is under this project's own directory: `<config>/projects/<project_slug root>/<sid>
# .jsonl`, else `<config>/projects/<project_slug cwd>/<sid>.jsonl` where cwd is the start directory that
# load record names (a session started in a subdirectory or a worktree files it there). Exactly those two
# names, by equality, never a prefix (`bionic2` is not `bionic`) and never a walk of every project. A
# session failing either is refused, not read, and lands in SAID_REFUSED as `<sid> (no loaded-<sid>.state)`, this
# session's naming the verb that writes it again,
# or `<sid> (no transcript under <slug>[ or <slug>])`; the verb's refusal prints them beside the sessions
# read. THIS ROOT is `project_root` of the working directory, physical, the root the three verbs act in.
# The threat is a plan line appended by hand, not a forger editing the config directory (spec §5).
#
# FIRST, A BINDING ACT WROTE THE LINE (wave-38 T20; REQ-11 AC-11.2, L6). Both witnesses above prove a session
# is real and of this project, and a hand-added line naming such a session passed them both. So the plan's
# sessions are read through `bind_sessions <plan> <this root>`, which admits a line only when the session's
# marker under this root names the plan, and refuses every other as `<sid> (no binding act)`; the refusal
# lands in SAID_REFUSED as it comes, before either witness is asked. This session is not the plan's to vouch
# for: it is read as itself (its own two witnesses still asked), and a refused line of its own is dropped.
# THE SESSIONS THE SEALED LOG BINDS. A run whose log was changed around the tool can hold a bind line no binding act
# wrote, beside a marker a hand also wrote, and both witnesses above would read that session. So a caller ruling on such
# a run sets SAID_BOUND to the sessions the log bound as it was last sealed, space-separated (lib/seal.sh
# `seal_vouched`, read by the reader), and a plan's session outside it is refused as `<sid> (not bound as the run was
# sealed)`, before either witness is asked; set and empty, no session of the plan is read. Unset, nothing is narrowed.
#     said_fold <text>   the one fold, on stdout: runs of white space and control characters become one
#                        space, the ends trimmed (the verb writes the words it proved, its why and its
#                        author through it, and the deferral's sentence the changelog is read through)
#     SAID_MIN_WORDS     the fewest words a quote may be unless it is a whole prompt (three): the one
#                        constant this rule and the verb's refusal text both read
#
# WHOLE WORDS (wave-28 T66, T74; D34). A WORD CHARACTER is a letter or digit of any script, `_`, `-`, the
# apostrophe `'` or the typographic apostrophe U+2019 (`wc` in the jq program, spelled once: the
# boundary test and the word count are made with it). The folded quote stands in a folded prompt only
# where the character before it and the one after it are not word characters (a prompt's start and end
# count as neither): `defer it` is in `please defer it` and not in `undefer items`, `fix` is not in
# `prefix`, `defer it` is not in `pre-defer it`, `t defer it now` is not in `don't defer it now`
# (either apostrophe). The match is case-sensitive. ENOUGH OF THEM: a quote is under SAID_MIN_WORDS
# words when its folded text, split on spaces, holds fewer chunks with a word character in them; such
# a quote is a decision only when it IS a whole typed prompt (the user typed `defer it` alone: that is
# their word; for a slash command typed with arguments, the whole prompt is the ARGUMENTS), else rc 3.
# THE LIMIT OF MECHANICAL PROOF: `defer it` quoted out of `do not defer it at all` is whole words and
# three of them (`defer it at all`) passes; whether the quote keeps the sentence's meaning is the
# reader's to judge, from the words= the `moved:` line keeps. The doctrine is to quote the whole sentence.
#
# A SHORT QUOTE, AFTER AN INSTANT. A whole prompt says nothing of what it answers: option replies are one digit, so
# a `1` the user typed for one decision, standing alone, would read as their word on every other decision ruled `1`.
# So a caller that knows when the question was put names that instant as <after>, ISO-8601 UTC to the second, the
# way the run's log stamps a line. Under it, a quote under SAID_MIN_WORDS words is said (0, its session in
# SAID_SESSION) only when a prompt whose entry the CLI stamped after that instant holds it as whole words, whole
# prompt or not; held only at or before it, 3; held nowhere, 1. The instant is the log's, never text read out of the
# orchestrator's commands: a put made by a loop or a variable never spells its number, and its log line still holds
# when it was made. A prompt stamped in the same second counts as before it, so a tie is never the user's. A quote of
# enough words keeps the rule above, instant or none; with none the rule above is the whole rule. The one caller that
# names an instant is hooks/poker/sitrep.sh `decisions_rule`, which says which instant opens a decision's window.
#
# THE TRANSCRIPT is the CLI's own record of a session, `<config>/projects/<slug>/<session id>.jsonl`
# (`<config>` is CLAUDE_CONFIG_DIR, else ~/.claude; the session id is CLAUDE_CODE_SESSION_ID). It is
# opened at the two names above alone, the slug being lib/detect.sh `project_slug`'s, and a symbolic
# link at that name is not the session's. Nothing else is read. This differs on purpose from
# hooks/session-poker.sh `session_transcript`, which still scans every project directory: that one
# finds a session's observe address, it decides no trust (wave-37 A-T5-7).
#
# A TYPED PROMPT, AND NOTHING ELSE, BY THE KEYS THE CLI WRITES (measured on 2.1.291; the shapes are in
# tests/fixtures/transcript-move/README.md). It is a main-thread entry carrying `origin.kind: human`:
# a `user` entry whose `message.content` is the prompt, or a `queued_command` attachment (a prompt
# typed while a turn ran) whose `prompt` is. Everything else never counts: a tool's result, a
# teammate's message and another session's message (no origin, or `origin.kind: peer`), a hook's
# added context and a system reminder (attachments, `isMeta` entries, `system` entries), the
# orchestrator's own text (`assistant`), a compaction summary, a dispatched agent's prompt
# (`isSidechain`), a prompt a program sent (print mode and the SDK write `promptSource` and `turnOrigin: sdk`,
# `entrypoint: sdk-cli`, and no origin: the person ruled it is not their word), and any block pasted into a typed prompt (`<pasted_content id="…">` to
# `</pasted_content id="…">`; the CLI closes the block WITH the id, wave-28 T74), which carries
# someone's words but not the user's own. Each entry is parsed as JSON, so a word
# inside a string can never forge a key; a line torn mid-write is skipped, not fatal.
#
# Also: the slash commands. Typed WITH arguments, a command's entry carries `origin.kind: human` and the
# CLI's wrapper text (`<command-name>`, `<command-args>`) counts as typed words; the whole-prompt rule
# above compares against the arguments alone. Typed WITHOUT, it carries no origin and is no typed
# prompt (fixtures `slash-args`, `slash-bare`).
#
# THE SESSION ID is `session_id` of lib/session.sh, as every reader of the session key takes it. It is
# loaded through lib/loader.sh's `bionic_need` when the caller has not, softly: a sibling that will not
# load leaves its functions undefined and sourcing this file still succeeds.
#
# Sourced, never executed. Defines functions and one constant; the only things it reads at load time
# are its siblings' paths. Needs jq (rc 2 without it). bash 3.2. lib/root.sh (`project_root`) is
# sourced from here as session.sh is; lib/detect.sh (`project_slug`) when user_said first runs, since
# it is a larger library and only the three verbs need it.

# The fewest words a quote may be unless it is a whole typed prompt. The jq program below and the verb's
# refusal text (hooks/session-poker.sh finding-move) both read this one number.
SAID_MIN_WORDS=3

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need session.sh session_id || :
# The run's sessions are read by binding.sh's one reader, and its admission reads the marker through run.sh's
# `session_plan`; each is sourced from here when the caller has not (functions only, nothing runs at source time).
bionic_need run.sh session_plan || :
bionic_need binding.sh bind_sessions || :
# The root the words are held in is root.sh's one reader's (functions only).
bionic_need root.sh project_root || :

# _said_need_slug -> 0 when lib/detect.sh `project_slug` is defined, loading it first when the caller has
# not. Called in the caller's shell (user_said), so the readers below,
# which run in command substitutions, inherit it rather than load it once per session.
_said_need_slug() {
  bionic_need detect.sh project_slug
}

# _said_root -> this root, physical, on stdout: project_root of the working directory, as the verbs take it.
_said_root() {
  local r
  declare -F project_root >/dev/null 2>&1 || return 1
  r="$(project_root "$PWD")"
  [ -n "$r" ] && (cd "$r" 2>/dev/null && pwd -P)
}

# _said_loaded <sid> <root> -> the session's load record under <root> on stdout; exit 1 when there is none
# (a symbolic link at that name is not the session's).
_said_loaded() {
  local f="${2:-}/.bionic/tmp/loaded-${1:-}.state"
  [ -n "${1:-}" ] && [ -n "${2:-}" ] && [ -f "$f" ] && [ ! -L "$f" ] || return 1
  printf '%s' "$f"
}

# THIS SESSION'S LOAD RECORD, WRITTEN AGAIN. Only a session start writes the record, so a session whose record a wipe
# took could take no word until it started again. Its transcript is the other witness, and it holds the start: the first
# entry's `cwd` and `timestamp`. It is looked for at this root's name, then the working directory's, and the start cwd
# it names must be the name it was found at. Only this session's record is written, and never over one that stands.
# What the session loaded is not on disk any more, so the record says `hashes=unknown` and holds no sha256 line: doctor's
# restart reader compares nothing in it and so cannot tell, where hashes of the files on disk now would hide a restart
# owed. A checkout's `commit=` is `unknown` for the same reason.
#     said_marker   rc 0 written, 3 the record stands, SAID_MARKER its path; rc 1 no transcript to write it from, rc 2
#                   no session id or no `.bionic/tmp` here, SAID_MARKER the cause
SAID_MARKER=""
said_marker() {
  local sid root plug dir s f="" got cwd at top commit="" new
  SAID_MARKER=""
  sid="$(session_id 2>/dev/null)" || sid=""
  case "$sid" in ''|*[!A-Za-z0-9_-]*) SAID_MARKER="no session id"; return 2 ;; esac
  root="$(_said_root)" || root=""
  [ -n "$root" ] && [ -d "$root/.bionic/tmp" ] || { SAID_MARKER="no .bionic/tmp under this project"; return 2; }
  if f="$(_said_loaded "$sid" "$root")"; then SAID_MARKER="$f"; return 3; fi
  _said_need_slug && command -v jq >/dev/null 2>&1 || { SAID_MARKER="jq or lib/detect.sh is missing"; return 1; }
  dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
  for s in "$(project_slug "$root")" "$(project_slug "$PWD")"; do
    [ -f "$dir/$s/$sid.jsonl" ] && [ ! -L "$dir/$s/$sid.jsonl" ] && { f="$dir/$s/$sid.jsonl"; break; }
  done
  [ -n "$f" ] || { SAID_MARKER="no transcript of $sid under $dir"; return 1; }
  got="$(jq -Rrn 'first(inputs | fromjson? | objects | select((.cwd | type) == "string" and (.timestamp | type) == "string"))
                  | "\(.timestamp)\t\(.cwd)"' "$f" 2>/dev/null)" || got=""
  at="${got%%$'\t'*}"; cwd="${got#*$'\t'}"
  case "$at" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]*) at="${at:0:19}Z" ;; *) at="" ;; esac
  s="${f%/*}"
  [ -n "$at" ] && [ -n "$cwd" ] && [ "$(project_slug "$cwd")" = "${s##*/}" ] \
    || { SAID_MARKER="$f names no start directory filed where it stands"; return 1; }
  plug="$(cd "${BASH_SOURCE[0]%/*}/../.." 2>/dev/null && pwd -P)" || plug=""
  top="$(git -C "$plug" rev-parse --show-toplevel 2>/dev/null)" && top="$(cd "$top" 2>/dev/null && pwd -P)" || top=""
  if [ -n "$top" ] && { [ "$top" = "$plug" ] || [ "$top/payload" = "$plug" ]; }; then commit=unknown; fi
  bionic_need root.sh bionic_new && bionic_new "$root/.bionic/tmp/.loaded-$sid" || { SAID_MARKER="no staging file"; return 2; }
  new="$BIONIC_NEW"
  { printf 'root=%s\n' "$plug"; [ -z "$commit" ] || printf 'commit=%s\n' "$commit"
    printf 'started=%s\ncwd=%s\nhashes=unknown\n' "$at" "$cwd"
  } >| "$new" 2>/dev/null && mv -f "$new" "$root/.bionic/tmp/loaded-$sid.state" 2>/dev/null \
    || { rm -f "$new" 2>/dev/null; SAID_MARKER="the record could not be written"; return 2; }
  SAID_MARKER="$root/.bionic/tmp/loaded-$sid.state"
  return 0
}

# The fold, ONE rule for both sides of the match and for every line a caller writes: runs of white space
# and control characters become one space, the ends trimmed.
_SAID_FOLD_JQ='def fold: gsub("[\\s\\p{Cc}]+"; " ") | sub("^ "; "") | sub(" $"; "");'

# said_fold <text> -> the folded text on stdout. The text goes in on standard input, not as an argument:
# a changelog folded through it is longer than one argument may be.
said_fold() {
  command -v jq >/dev/null 2>&1 || return 2
  printf '%s' "${1:-}" | jq -Rrs "$_SAID_FOLD_JQ"' fold'
}

# _said_sessions [<plan>] -> the sessions asked for, one per line: the plan's recorded sessions in the
# order they bound, then this session when the plan does not record it (no plan, or no reader: this
# session alone). Each the project witnesses is printed bare; each it does not, as `<sid> (<reason>)`,
# which user_said files in SAID_REFUSED and never reads. The root is user_said's (_SAID_ROOT); a line no
# binding act wrote comes from bind_sessions already refused, and this session's own refused line becomes
# this session, read as itself.
_said_sessions() {
  local plan="${1:-}" rec="" me="" sid root="${_SAID_ROOT:-}" names fix
  declare -F session_id >/dev/null 2>&1 && me="$(session_id 2>/dev/null)" || me=""
  if [ -n "$plan" ] && declare -F bind_sessions >/dev/null 2>&1; then
    rec="$(bind_sessions "$plan" "$root" 2>/dev/null)" || rec=""
    [ -z "${SAID_BOUND+x}" ] || rec="$(printf '%s\n' "$rec" | awk -v ok=" $SAID_BOUND " -v me="$me" '$0 == "" || $0 == me || index($0, " ") || index(ok, " " $0 " ") { print; next }
      { print $0 " (not bound as the run was sealed)" }')"
    [ -z "$me" ] || rec="$(printf '%s\n' "$rec" | awk -v me="$me" '$0 == me " (no binding act)" { $0 = me } { print }')"
  fi
  { [ -z "$rec" ] || printf '%s\n' "$rec"
    if [ -n "$me" ] && ! grep -qxF -- "$me" <<<"$rec"; then printf '%s\n' "$me"; fi
  } | while IFS= read -r sid; do
    [ -n "$sid" ] || continue
    case "$sid" in *" (no binding act)"|*" (not bound as the run was sealed)") printf '%s\n' "$sid"; continue ;; esac
    case "$sid" in *[!A-Za-z0-9_-]*) printf '%s (not a session id)\n' "${sid//[!A-Za-z0-9_-]/?}"; continue ;; esac
    if ! _said_loaded "$sid" "$root" >/dev/null; then
      fix=""; [ "$sid" != "$me" ] || fix="; session-poker.sh marker writes it again"
      printf '%s (no loaded-%s.state%s)\n' "$sid" "$sid" "$fix"
      continue
    fi
    if ! _said_transcript "$sid" "$root" >/dev/null; then
      names="$(_said_names "$sid" "$root" | paste -sd' ' - | sed 's/ / or /g')"
      printf '%s (no transcript under %s)\n' "$sid" "${names:-this project}"
      continue
    fi
    printf '%s\n' "$sid"
  done
}

# _said_names <sid> <root> -> the project directory names a witnessed session's transcript may sit under,
# one per line, in the order they are tried: this root's, then the start cwd's when its load record names
# one that differs.
_said_names() {
  local rec cwd a b=""
  declare -F project_slug >/dev/null 2>&1 || return 1
  a="$(project_slug "${2:-}")" || a=""
  if rec="$(_said_loaded "${1:-}" "${2:-}")"; then
    cwd="$(sed -n 's/^cwd=//p' "$rec" 2>/dev/null | head -1)"
    [ -z "$cwd" ] || b="$(project_slug "$cwd")" || b=""
  fi
  [ -z "$a" ] || printf '%s\n' "$a"
  [ -z "$b" ] || [ "$b" = "$a" ] || printf '%s\n' "$b"
}

# _said_transcript <sid> <root> -> that session's transcript path on stdout; exit 1 when there is none.
# Exactly the names _said_names gives, by equality; nothing else is opened.
_said_transcript() {
  local sid="${1:-}" dir s f
  case "$sid" in ''|*[!A-Za-z0-9_-]*) return 1 ;; esac
  declare -F project_slug >/dev/null 2>&1 || return 1
  dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    f="$dir/$s/$sid.jsonl"
    if [ -f "$f" ] && [ ! -L "$f" ]; then
      printf '%s' "$f"
      return 0
    fi
  done <<SAID_NAMES
$(_said_names "$sid" "${2:-}")
SAID_NAMES
  return 1
}

# _said_in <text> <after> <transcript> -> said, short or none on stdout, read from the transcript in one streaming
# pass: each typed prompt is folded, tried whole-word, and the first that is enough ends it; exit non-zero when it
# cannot be read.
_said_in() {
  jq -nrR --arg n "${1:-}" --arg after "${2:-}" --argjson min "$SAID_MIN_WORDS" "$_SAID_FOLD_JQ"'
    def wc: "[\\w\\x27’-]";
    def esc: gsub("(?<c>[\\\\^$.|?*+()\\[\\]{}])"; "\\\(.c)");
    def bounded($w; $p): $p | test("(?<!" + wc + ")" + ($w | esc) + "(?!" + wc + ")");
    def whole: (capture("<command-args>(?<a>[\\s\\S]*?)</command-args>") | .a | fold) // .;
    def many($w): ([$w | split(" ")[] | select(test(wc))] | length) >= $min;
    def enough($w; $p; $at): many($w) or (if $after == "" then $w == ($p | whole) else $at > $after end);
    def words: if type == "string" then . elif type == "array" then [.[] | objects | select(.type == "text") | .text | strings] | join(" ") else "" end;
    def typed:
      if .type == "user" and .isMeta != true and .isSidechain != true and (.origin.kind? // "") == "human" then .message.content | words
      elif .type == "attachment" and .isSidechain != true and .attachment.type? == "queued_command" and .attachment.isMeta != true and (.attachment.origin.kind? // "") == "human" then .attachment.prompt | words
      else empty end;
    def unpasted: gsub("<pasted_content[^>]*>[\\s\\S]*?</pasted_content\\b[^>]*>"; " ") | fold;
    ($n | fold) as $w
    | if $w == "" then "none"
      else
        [label $out | inputs | fromjson? | objects | ((.timestamp | strings) // "") as $at | (try typed catch empty) | unpasted
          | select(bounded($w; .)) as $p
          | if enough($w; $p; $at) then ("said", break $out) else "short" end]
        | if index("said") then "said" elif length > 0 then "short" else "none" end
      end' "$3" 2>/dev/null
}

# user_said <text> [<plan>] [<after>] -> 0, 1, 2 or 3, and SAID_SESSION, SAID_SESSIONS, SAID_TRIED, SAID_REFUSED,
# as above.
user_said() {
  local line sid tx out short=0
  SAID_SESSION=""; SAID_SESSIONS=""; SAID_TRIED=""; SAID_REFUSED=""
  command -v jq >/dev/null 2>&1 || return 2
  _said_need_slug || return 2
  _SAID_ROOT="$(_said_root)" || _SAID_ROOT=""
  _SAID_SIDS="$(_said_sessions "${2:-}")"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    sid="${line%% *}"
    SAID_TRIED="${SAID_TRIED:+$SAID_TRIED }$sid"
    if [ "$sid" != "$line" ]; then
      SAID_REFUSED="${SAID_REFUSED:+$SAID_REFUSED
}$line"
      continue
    fi
    tx="$(_said_transcript "$sid" "$_SAID_ROOT")" && [ -r "$tx" ] || continue
    out="$(_said_in "${1:-}" "${3:-}" "$tx")" || continue
    SAID_SESSIONS="${SAID_SESSIONS:+$SAID_SESSIONS }$sid"
    case "$out" in
      said) SAID_SESSION="$sid"; return 0 ;;
      short) short=1 ;;
      none) : ;;
      *) return 2 ;;
    esac
  done <<SAID_SIDS
$_SAID_SIDS
SAID_SIDS
  [ -n "$SAID_SESSIONS" ] || return 2
  [ "$short" -eq 0 ] || return 3
  return 1
}

# THE RUN'S FAILED COMMANDS, read from the same transcripts (hooks/poker/sitrep.sh `sitrep_red_count` classes them):
#     said_transcripts [<plan>]   the transcript of each session user_said reads for <plan>, witnessed the same way, and
#                                 after each the transcripts of the agents it dispatched, in its own subagents directory
#                                 (lib/stop.sh `_sg_subagents_dir`, that path's one home); one path per line
#     said_failed <transcript>... one record per Bash call whose result the CLI marked an error, NUL-terminated, its four
#                                 fields joined by 0x1f: the exit (N of the result's `Exit code N`, else -), 1 when the
#                                 call was interrupted else 0, the command, the result's text
# A result is joined to its call by tool_use_id, so a Bash call that passed and a failed call of another tool are no
# records. One pass over each file: grep keeps the lines that can hold a Bash call or a failed result, which the CLI
# writes compact, and jq parses only those, so the cost is one read of the bytes.
said_transcripts() {
  local sid tx f
  command -v jq >/dev/null 2>&1 && _said_need_slug && bionic_need stop.sh _sg_subagents_dir || return 2
  _SAID_ROOT="$(_said_root)" || _SAID_ROOT=""
  while IFS= read -r sid; do
    case "$sid" in ''|*' '*) continue ;; esac
    tx="$(_said_transcript "$sid" "$_SAID_ROOT")" && [ -r "$tx" ] || continue
    printf '%s\n' "$tx"
    for f in "$(_sg_subagents_dir "$tx")"/*.jsonl; do
      if [ -f "$f" ] && [ ! -L "$f" ]; then printf '%s\n' "$f"; fi
    done
  done <<SAID_RUN
$(_said_sessions "${1:-}")
SAID_RUN
  return 0
}

said_failed() {
  [ "$#" -gt 0 ] || return 0
  command -v jq >/dev/null 2>&1 || return 2
  LC_ALL=C grep -hF -e '"name":"Bash"' -e '"is_error":true' -- "$@" 2>/dev/null | jq -njR '
    def text: if type == "string" then . elif type == "array" then [.[] | objects | .text? | strings] | join("\n") else "" end;
    foreach (inputs | fromjson? | objects) as $e ({};
      if $e.type == "assistant" then
        reduce ($e.message.content[]? | objects | select(.type == "tool_use" and .name == "Bash")) as $u
          (.; .[($u.id // "") | tostring] = (($u.input.command // "") | tostring))
      else . end;
      . as $ids
      | if $e.type == "user" then
          $e.message.content[]? | objects | select(.type == "tool_result" and .is_error == true)
          | (.tool_use_id // "" | tostring) as $id | select($ids | has($id))
          | (.content | text) as $t
          | [(($t | capture("^Exit code (?<c>[0-9]+)") | .c) // "-"),
             (if ($t | test("^\\[(Request|Tool call) interrupted")) or ([$e.toolUseResult | objects | .interrupted == true] | any) then "1" else "0" end),
             $ids[$id], $t] | join("\u001f") + "\u0000"
        else empty end)'
}
