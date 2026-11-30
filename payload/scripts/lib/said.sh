#!/bin/bash
# payload/scripts/lib/said.sh — what the user typed: do these words stand in a prompt the user typed in this run?
#
#     user_said <text> [<plan>] [<after>]
#                        0  the text, folded, stands in a typed prompt as whole words, and is enough of them
#                        1  it stands in none as whole words (white space alone says nothing)
#                        2  no transcript of the sessions read can be found or read; every caller refuses
#                        3  it stands as whole words but is under SAID_MIN_WORDS words and no whole prompt; with an
#                           <after>, under SAID_MIN_WORDS words and in no prompt typed after that instant
#                        It prints nothing and sets SAID_SESSION (on 0, the session holding the words), and, each
#                        in order, SAID_SESSIONS (read), SAID_TRIED (asked for) and SAID_REFUSED (one
#                        `<sid> (<reason>)` a line, never read).
#     said_fold <text>   the one fold: runs of white space and control characters become one space, ends trimmed
#
# The sessions read are the run's (lib/binding.sh `bind_sessions`, in the order they bound) then this one, since a
# `/clear` leaves earlier words in the predecessor's transcript; with no <plan>, this session alone. The first that
# holds enough whole words answers 0; else a short quote in any is 3; else 1; 2 only when none can be read.
#
# A `- session:` line is plan text a hand can append, so the project witnesses each session before it is read. It is
# refused, into SAID_REFUSED, unless (0) a binding act wrote the line: `bind_sessions` admits it only when the
# session's marker under this root names the plan, `<sid> (no binding act)`; (1) `.bionic/tmp/loaded-<sid>.state`
# exists under this root; (2) its transcript is `<config>/projects/<slug>/<sid>.jsonl` for this root's
# `project_slug`, else for the start cwd that load record names, by equality, never a prefix or a walk; a link there
# is not the session's. This session is read as itself, its own refused bind line dropped. A caller that sets
# SAID_BOUND (the sessions `seal_vouched` read from the sealed log) refuses every other plan session as `<sid> (not
# bound as the run was sealed)`; set and empty, none. This root is `project_root` of the working directory, physical.
#
# Whole words: a word character is a letter or digit of any script, `_`, `-`, `'` or U+2019 (`wc` in the jq program).
# The quote stands only where the characters either side are no word characters: `fix` is not in `prefix`, `t defer
# it now` is not in `don't defer it now`. Case-sensitive. A quote under SAID_MIN_WORDS word chunks is a decision only
# as a whole typed prompt (for a slash command, its arguments). Whether a quote of enough words keeps its sentence's
# meaning is the reader's to judge, from the words= the `moved:` line keeps.
#
# With <after> (ISO-8601 UTC to the second, from the run's log), a short quote is said only when a prompt the CLI
# stamped after that instant holds it, since a `1` typed for one decision would read as the word on every decision
# ruled `1`; a prompt in the same second counts as before. hooks/poker/sitrep.sh `decisions_rule` names the instant.
#
# A typed prompt is a main-thread entry with `origin.kind: human` (tests/fixtures/transcript-move/README.md): a `user`
# entry's `message.content` or a `queued_command` attachment's `prompt`. Nothing else counts: tool results, peers,
# hook context, `isMeta`, `system`, `assistant`, `isSidechain`, a program's prompt (`promptSource`, `turnOrigin: sdk`,
# `entrypoint: sdk-cli`: the person ruled it is not their word), or a pasted block (`<pasted_content id="…">` to
# `</pasted_content id="…">`). Each entry is parsed as JSON, so a word in a string cannot forge a key; a torn line is
# skipped. A slash command typed bare carries no origin and is no prompt.
#
# Sourced, never executed; needs jq (rc 2 without it); bash 3.2. Siblings load softly through lib/loader.sh;
# lib/detect.sh (`project_slug`) only when user_said first runs.

# The fewest words a quote may be unless it is a whole prompt; the jq program below and the verb's refusal text
# (hooks/session-poker.sh finding-move) both read it.
SAID_MIN_WORDS=3

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need session.sh session_id || :
# binding.sh reads the run's sessions, and its admission reads the marker through run.sh's `session_plan`.
bionic_need run.sh session_plan || :
bionic_need binding.sh bind_sessions || :
bionic_need root.sh project_root || :

# _said_need_slug -> 0 when lib/detect.sh `project_slug` is defined, loading it first. Called in the caller's shell,
# so the readers below, in command substitutions, inherit it.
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

# This session's load record, written again, so a session whose record a wipe took can still take a word. Its
# transcript's first entry holds the start `cwd` and `timestamp`, found at this root's name then the working
# directory's, and the cwd must be the name it was found at. Never over a record that stands. The record says
# `hashes=unknown`, and `commit=unknown` for a checkout, since what the session loaded is no longer on disk.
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

# The fold, one rule for both sides of the match and for every line a caller writes.
_SAID_FOLD_JQ='def fold: gsub("[\\s\\p{Cc}]+"; " ") | sub("^ "; "") | sub(" $"; "");'

# said_fold <text> -> the folded text on stdout; the text goes in on stdin, since a changelog is longer than one
# argument may be.
said_fold() {
  command -v jq >/dev/null 2>&1 || return 2
  printf '%s' "${1:-}" | jq -Rrs "$_SAID_FOLD_JQ"' fold'
}

# _said_sessions [<plan>] -> the sessions asked for, one per line, in the order above. Each the project witnesses is
# printed bare; each it does not as `<sid> (<reason>)`, which user_said files in SAID_REFUSED. The root is
# _SAID_ROOT; this session's own refused line becomes this session, read as itself.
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

# _said_names <sid> <root> -> the project directory names a witnessed session's transcript may sit under, in the
# order tried: this root's, then the start cwd's when its load record names one that differs.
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

# _said_in <text> <after> <transcript> -> said, short or none on stdout, in one streaming pass: each typed prompt is
# folded and tried whole-word, and the first that is enough ends it; non-zero when it cannot be read.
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

# user_said <text> [<plan>] [<after>] -> 0, 1, 2 or 3 and the SAID_* variables, as the header states.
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

# The run's failed commands, read from the same transcripts (hooks/poker/sitrep.sh `sitrep_red_count` classes them):
#     said_transcripts [<plan>]   each transcript user_said reads for <plan>, witnessed the same way, each followed by
#                                 its dispatched agents' (lib/stop.sh `_sg_subagents_dir`); one path per line
#     said_failed <transcript>... one record per Bash call whose result the CLI marked an error, NUL-terminated, four
#                                 fields joined by 0x1f: the exit (N of `Exit code N`, else -), 1 when interrupted
#                                 else 0, the command, the result's text
# A result is joined to its call by tool_use_id. grep keeps the lines that can hold a Bash call or a failed result
# and jq parses only those, so the cost is one read of the bytes.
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
