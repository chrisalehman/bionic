#!/bin/bash
# payload/scripts/lib/said.sh — do these words stand in a prompt the user typed in this run? Sourced; needs jq; bash 3.2.
#
#     user_said <text> [<plan>] [<after>] -> 0 the folded text stands in a typed prompt as whole words, enough of them;
#         1 in none; 2 no transcript can be read (every caller refuses); 3 whole words but under SAID_MIN_WORDS and no
#         whole prompt, or with <after>, in no prompt typed after it. Prints nothing; sets SAID_SESSION (on 0),
#         SAID_SESSIONS (read), SAID_TRIED (asked) and SAID_REFUSED (`<sid> (<reason>)` a line, never read).
#     said_by <words or empty> <plan> [--after <iso>] -> who signs an act: the person only beside words user_said finds
#         they typed, `by=<name>`; with no words, `by=orchestrator` then `session=<this session's id, or ->`. Sets
#         SAID_BY and SAID_BY_SESSION as printed. 1, printing nothing, when words are given and not found (SAID_RC
#         holds user_said's rc; the caller says the refusal); 3 found, but no name can be read.
#
# The sessions are the run's (lib/binding.sh `bind_sessions`, in bind order, since a `/clear` leaves words in the
# predecessor's transcript) then this one. A `- session:` line is plan text a hand can append, so each is refused
# unless a binding act wrote it, `.bionic/tmp/loaded-<sid>.state` stands under this root, and its transcript is
# `<config>/projects/<slug>/<sid>.jsonl` for this root's slug or its load record's start cwd, by equality, no link.
#
# Whole words: a word character is a letter or digit of any script, `_`, `-`, `'` or U+2019; `fix` is not in
# `prefix`. Case-sensitive. A short quote counts only as a whole prompt, or with <after> (ISO UTC) in a prompt stamped
# after it, since a `1` typed for one decision would read as every decision ruled `1`.
#
# A typed prompt is a main-thread `user` entry's content or `queued_command` attachment's prompt with `origin.kind:
# human`, not `isMeta`, pasted blocks removed; a program's prompt is not the person's word. Each entry is parsed as
# JSON, so a word in a string cannot forge a key.

# The fewest words a quote may be unless it is a whole prompt; hooks/session-poker.sh finding-move's refusal reads it.
SAID_MIN_WORDS=3

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need session.sh session_id || :
bionic_need run.sh session_plan || :
bionic_need binding.sh bind_sessions || :
bionic_need root.sh project_root || :

# _said_need_slug -> lib/detect.sh loaded, in the caller's shell so the substitutions below inherit it.
_said_need_slug() {
  bionic_need detect.sh project_slug
}

# _said_root -> project_root of the working directory, physical.
_said_root() {
  local r
  declare -F project_root >/dev/null 2>&1 || return 1
  r="$(project_root "$PWD")"
  [ -n "$r" ] && (cd "$r" 2>/dev/null && pwd -P)
}

# _said_loaded <sid> <root> -> the session's load record; rc 1 when none, or a link.
_said_loaded() {
  local f="${2:-}/.bionic/tmp/loaded-${1:-}.state"
  [ -n "${1:-}" ] && [ -n "${2:-}" ] && [ -f "$f" ] && [ ! -L "$f" ] || return 1
  printf '%s' "$f"
}

# said_marker -> this session's load record written again, so one a wipe took can still take a word: the first
# `cwd` and `timestamp` of its transcript, the cwd the name it was found at, `hashes=unknown`; never over one that
# stands. rc 0 written, 3 it stands (SAID_MARKER its path); 1 no transcript, 2 no session id or `.bionic/tmp`.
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

# One fold for both sides of the match and every line a caller writes.
_SAID_FOLD_JQ='def fold: gsub("[\\s\\p{Cc}]+"; " ") | sub("^ "; "") | sub(" $"; "");'

# said_fold <text> -> runs of white space and controls made one space, ends trimmed. A line at a time: a whole text is quadratic.
said_fold() {
  command -v jq >/dev/null 2>&1 || return 2
  printf '%s' "${1:-}" | jq -Rrn "$_SAID_FOLD_JQ"' [inputs | fold | select(. != "")] | join(" ")'
}

# _said_sessions [<plan>] -> the sessions in order, one a line: witnessed bare, else `<sid> (<reason>)`; this
# session's own refused line is read as itself.
_said_sessions() {
  local plan="${1:-}" rec="" me="" sid root="${_SAID_ROOT:-}" names fix
  declare -F session_id >/dev/null 2>&1 && me="$(session_id 2>/dev/null)" || me=""
  if [ -n "$plan" ] && declare -F bind_sessions >/dev/null 2>&1; then
    rec="$(bind_sessions "$plan" "$root" 2>/dev/null)" || rec=""
    [ -z "$me" ] || rec="$(printf '%s\n' "$rec" | awk -v me="$me" '$0 == me " (no binding act)" { $0 = me } { print }')"
  fi
  { [ -z "$rec" ] || printf '%s\n' "$rec"
    if [ -n "$me" ] && ! grep -qxF -- "$me" <<<"$rec"; then printf '%s\n' "$me"; fi
  } | while IFS= read -r sid; do
    [ -n "$sid" ] || continue
    case "$sid" in *" (no binding act)") printf '%s\n' "$sid"; continue ;; esac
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

# _said_names <sid> <root> -> the project folder names its transcript may sit under: this root's, then its start cwd's.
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

# _said_transcript <sid> <root> -> its transcript under exactly those names; rc 1 when none.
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

# _said_in <text> <after> <transcript> -> `said`, `short` or `none`, one streaming pass; non-zero when unreadable.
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

# The words the last `user_said` in this shell found, so `said_by` signs on them without a second read. Set here at
# load, so a value from the environment is never taken for a find.
SAID_FOUND=""

# user_said: the header's contract.
user_said() {
  local line sid tx out short=0
  SAID_SESSION=""; SAID_SESSIONS=""; SAID_TRIED=""; SAID_REFUSED=""; SAID_FOUND=""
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
      said) SAID_SESSION="$sid"; SAID_FOUND="${1:-}"; return 0 ;;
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

# said_by: the header's contract. The name is git's user.name where the plan stands, else its author ident's name.
said_by() {
  local words="${1:-}" plan="${2:-}" at="" rc dir name sid
  [ "${3:-}" != --after ] || at="${4:-}"
  SAID_BY=""; SAID_BY_SESSION=""; SAID_RC=0
  if [ -z "$words" ]; then
    sid="$(session_id 2>/dev/null)" || sid=""
    case "$sid" in ''|*[!A-Za-z0-9_-]*) sid=- ;; esac
    SAID_BY=orchestrator; SAID_BY_SESSION="$sid"
    printf 'by=orchestrator\nsession=%s\n' "$sid"
    return 0
  fi
  if [ -z "$SAID_FOUND" ] || [ "$SAID_FOUND" != "$words" ]; then
    user_said "$words" "$plan" "$at"; rc=$?
    [ "$rc" -eq 0 ] || { SAID_RC="$rc"; return 1; }
  fi
  dir="${plan%/*}"; [ -n "$plan" ] && [ "$dir" != "$plan" ] && [ -d "$dir" ] || dir="$PWD"
  name="$(git -C "$dir" config user.name 2>/dev/null)" || name=""
  [ -n "$name" ] || name="$(git -C "$dir" var GIT_AUTHOR_IDENT 2>/dev/null | sed 's/ <.*//')"
  name="$(printf '%s' "$name" | tr -d '|\r\n')"
  [ -n "$name" ] || return 3
  SAID_BY="$name"
  printf 'by=%s\n' "$name"
}

# said_transcripts [<plan>] -> each transcript user_said reads, each followed by its agents' (lib/stop.sh
# `_sg_subagents_dir`), one a line.
# said_failed <transcript>... -> per Bash call the CLI marked an error, NUL-terminated, fields joined by 0x1f: the exit
# (or -), 1 interrupted else 0, the command, the result. grep keeps the lines jq need parse: one read of the bytes.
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
