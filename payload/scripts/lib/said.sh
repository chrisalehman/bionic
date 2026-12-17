#!/bin/bash
# payload/scripts/lib/said.sh — the one reader of what the person typed in this run: `said_answer`, the answer to an
# ask, `said_states`, of their latest message, and `said_door`. Sourced; needs jq; bash 3.2.
#
# The sessions are the run's (lib/binding.sh `bind_sessions`, in bind order, since a `/clear` leaves words in the
# predecessor's transcript) then this one. A `- session:` line is plan text a hand can append, so each is refused
# unless a binding act wrote it, `.bionic/tmp/loaded-<sid>.state` stands under this root, and its transcript is
# `<config>/projects/<slug>/<sid>.jsonl` for this root's slug or its load record's start cwd, by equality, no link.
#
# Only a whole prompt counts, folded, typed after its ask, the newest of several: a quote lifted from one is no answer,
# nor is a command's invocation, which is the latest message as typed, its name and arguments.
#
# A typed prompt is a main-thread `user` entry's content or `queued_command` attachment's prompt with `origin.kind:
# human`, not `isMeta`; a program's prompt is not the person's word. Each entry is parsed as JSON, so a word in a
# string cannot forge a key. A marked paste reads `[pasted]`, so an answer above one is none; an unmarked one is typed.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need session.sh session_id || :
bionic_need run.sh session_plan || :
bionic_need binding.sh bind_sessions || :
bionic_need root.sh project_root || :

# _said_need_slug -> lib/detect.sh loaded, in the caller's shell so the substitutions below inherit it.
_said_need_slug() {
  bionic_need detect.sh project_slug
}

_said_root() {
  local r
  declare -F project_root >/dev/null 2>&1 || return 1
  r="$(project_root "$PWD")"
  [ -n "$r" ] && (cd "$r" 2>/dev/null && pwd -P)
}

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
    || { rm -f "$new" 2>/dev/null; SAID_MARKER="$(bionic_unwritten "the record")"; return 2; }
  SAID_MARKER="$root/.bionic/tmp/loaded-$sid.state"
  return 0
}

# One fold for both sides of the match and every line a caller writes.
_SAID_FOLD_JQ='def fold: gsub("[\\s\\p{Cc}]+"; " ") | sub("^ "; "") | sub(" $"; "");'

# A log field holds no `|`: a message is written, and compared, with each as `¦`.
SAID_BAR='¦'
said_recorded() {
  printf '%s' "${1//|/$SAID_BAR}"
}

# person_name <root> -> PERSON_NAME, git's user name; rc 1 with PERSON_SAID if unset or a record could not keep it whole.
person_name() {
  PERSON_NAME="$(git -C "${1:-.}" config user.name 2>/dev/null)"; PERSON_SAID=""
  case "$PERSON_NAME" in
    ''|*'|'*|*$'\t'*|*$'\n'*|*$'\r'*|*[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*|*'('*|*')'*)
      PERSON_NAME=""
      PERSON_SAID="REFUSED — no usable git user name is set for ${1:-.}, and the record names who made it; nothing was written. Fix: git config user.name '<name>', then run again."
      return 1 ;;
  esac
}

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

_SAID_TYPED_JQ="$_SAID_FOLD_JQ"'
  def invoked: [(capture("<command-name>(?<a>[^<]*)</command-name>"), capture("<command-args>(?<a>[\\s\\S]*?)</command-args>")) | .a | fold | select(. != "")] | join(" ");
  def words: if type == "string" then . elif type == "array" then [.[] | objects | select(.type == "text") | .text | strings] | join(" ") else "" end;
  def typed:
    if .type == "user" and .isMeta != true and .isSidechain != true and (.origin.kind? // "") == "human" then .message.content | words
    elif .type == "attachment" and .isSidechain != true and .attachment.type? == "queued_command" and .attachment.isMeta != true and (.attachment.origin.kind? // "") == "human" then .attachment.prompt | words
    else empty end;
  def marked: gsub("<pasted_content[^>]*>[\\s\\S]*?</pasted_content\\b[^>]*>"; " [pasted] ") | fold;
  def rec: gsub("[|]"; $bar);
  def said: (try typed catch empty) | marked | if test("^<command-(message|name)>") then select($after == "-") | invoked else . end;'

# _said_scan <after|-> <answers|-|*> <used> <file> [<name>] -> `<id> US <answer> US <n> US <at> US <typed>`; an ask's second may
# hold a message before it. With `*;<answers>` every unused message, earliest first, its answer the one it states,
# else the message as the reader reads it. A message answers when it equals an answer, its capitals and a closing stop aside, or
# opens on the ask's own name and a colon and the rest does: the name is an address, so one naming another ask
# answers nothing here. The answer read is the one stated, and for yes, or 1 where a slot is stated, the first:
# owed_open states those for a proposal. An answer's one `<n>`, beside words of its own, stands for a run of digits and
# `,` that _SAID_NUM_AWK alone reads, the newest that stands kept: a bare number answers no ask, a decision's options being numbers.
_said_scan() {
  case "$2" in '*;'*) ;; *'<n>'*) ( set -o pipefail; _said_jq "$@" | LC_ALL=C awk -F'\037' -v OFS='\037' "$_SAID_NUM_AWK"'
    { $3 = $3 == "" ? "" : said_num($3) } $3 != "" || $6 == "" { k = $1 OFS $2 OFS $3 OFS $4 OFS $5 } END { if (k != "") print k }' ); return ;; esac
  _said_jq "$@"
}
_said_jq() {
  ( set -o pipefail
    { LC_ALL=C grep -hF '"kind":"human"' -- "$4" || [ "$?" -eq 1 ]; } | jq -nrR --arg after "$1" --arg ans "$2" \
      --arg used "$3" --arg name "${5:-}" --arg bar "$SAID_BAR" "$_SAID_TYPED_JQ"'
      def ms: (capture("^(?<s>[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})(?<f>[.][0-9]+)?Z$")
        | (.s + "Z" | fromdateiso8601) * 1000 + (((.f // ".0")[1:] + "00")[0:3] | tonumber)) // -1;
      def norm: ascii_downcase | sub(" ?[.]$"; "");
      def esc: gsub("(?<c>[.*+?^${}()|\\[\\]\\\\])"; "\\\(.c)");
      (if $after == "-" then 0 else (($after | ms) / 1000 | floor) * 1000 + 1000 end) as $from
      | ($used | split("\n") | map({key: ., value: 1}) | from_entries) as $u
      | ($ans | startswith("*;")) as $every
      | [$ans | ltrimstr("*;") | split(";")[] | fold | rec | select(. != "")] as $a
      | [$a[] | select(index("<n>") | not)] as $l
      | [$a[] | split("<n>") | select(length == 2 and . != ["", ""])
          | {p: .[0], q: .[1], r: ("^" + (.[0] | norm | esc) + "(?<n>[0-9][0-9,]*[0-9]|[0-9])" + (.[1] | norm | esc) + "$")}] as $s
      | def yes: norm | sub("^.*: ?"; "") | . == "yes" or (. == "1" and ($s | length) > 0);
        def msgs: inputs | fromjson? | objects | select((.uuid | strings) != "" and ($u[.uuid] | not)
          and ((.timestamp | strings | ms) // -1) >= $from) | (said | rec) as $w | select($w != "") | [.uuid, $w, ((.timestamp | strings | .[0:19] + "Z") // "")];
        ($name | fold | rec | norm | if . == "" then null else . + ":" end) as $to
        | def forms($w): $w | norm | ., (select($to != null and startswith($to)) | .[($to | length):] | sub("^ "; "") | $to + " " + ., .);
        def slot($w): first(forms($w) as $v | $s[] as $o | $v | capture($o.r) | [$o.p + .n + $o.q, .n]);
        def num($w): (slot($w) | .[1]) // "";
        def literal($w): first(forms($w) as $v | $l[] | select(norm == $v) | if yes then $a[0] else . end);
        if $ans == "-" then last(msgs) | [.[0], .[1], "", .[2], .[1]]
        elif $every then msgs | . as $m | [$m[0], (literal($m[1]) // ([forms($m[1])] | last)), "", $m[2], $m[1]]
        else (def c: msgs | . as $m | (literal($m[1]) | [$m[0], ., num(.), $m[2], $m[1]]) // (slot($m[1]) | [$m[0], .[0], .[1], $m[2], $m[1], 1]);
          if $s == [] then [c][-1] // empty else c end) end
      | join("\u001f")' )
}

_said_read() {
  local line tx out read="" t
  SAID_WORDS=""; SAID_MESSAGE=""; SAID_SESSION=""; SAID_NUM=""; SAID_REPLY=""; SAID_AT=""
  command -v jq >/dev/null 2>&1 && _said_need_slug || return 2
  _SAID_ROOT="$(cd "${2:-.}" 2>/dev/null && pwd -P)" || _SAID_ROOT=""
  while IFS= read -r line; do
    case "$line" in ''|*' '*) continue ;; esac
    tx="$(_said_transcript "$line" "$_SAID_ROOT")" && [ -r "$tx" ] && out="$(_said_scan "$3" "$4" "$5" "$tx" "${6:-}")" || continue
    read=1
    [ -n "$out" ] || continue
    [ "${4#\*;}" = "$4" ] || { SAID_LINES="${SAID_LINES:-}$(printf '%s\n' "$out" | sed "s/^/$line$(printf '\037')/")"$'\n'; continue; }
    SAID_SESSION="$line"; IFS=$'\037' read -r SAID_MESSAGE SAID_WORDS SAID_NUM SAID_AT t <<< "$out"; SAID_REPLY="$SAID_MESSAGE $t"
  done <<SAID_SIDS
$(_said_sessions "${1:-}")
SAID_SIDS
  [ -n "$read" ] || return 2
  [ -n "$SAID_MESSAGE${SAID_LINES:-}" ]
}

# A message a close used answers no other ask and states no act.
_SAID_USED_AWK='(m = line_kv("message")) != "" { print m }'

# said_answer <key> <plan> <root> -> 0 SAID_WORDS (the answer stated), SAID_MESSAGE, SAID_REPLY (`<id> <words typed>`,
# one value), SAID_NUM (a slot's number), SAID_AT (when typed); 1 none; 2 unread; 3 no answers. Writes nothing:
#   said_answer <key> <plan> <root>, then the act, then owed_close <key> <by> "" "$SAID_REPLY"
said_answer() {
  local k l at ans used
  SAID_WORDS=""; SAID_MESSAGE=""; SAID_SESSION=""; SAID_NUM=""; SAID_REPLY=""; SAID_AT=""
  bionic_need owed.sh owed_lines && k="$(owed_key "${1:-}")" && l="$(owed_lines "${2:-}" "${3:-}")" || return 2
  l="$(printf '%s\n' "$l" | awk -F'|' -v k="$k" "$_READER_AWK$_OWED_OPEN_AWK$_SAID_USED_AWK"'
    { ask_open(k) } END { $0 = OPEN; print "\034" line_kv("at") "\t" line_kv("answers") }')"
  used="${l%$'\034'*}"; at="${l##*$'\034'}"; ans="${at#*	}"; at="${at%%	*}"
  case "$at" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) ;; *) return 3 ;; esac
  case "$ans" in ''|-) return 3 ;; esac
  [ -z "${4:-}" ] || ans="$4;$ans"
  _said_read "$2" "$3" "$at" "$ans" "$used" "${k#*:}"
}

# said_messages <key> <plan> <root> -> said_answer's codes; on 0 SAID_LINES, `<session> US <id> US <answer> US <n> US
# <at> US <typed>` a line for every unused message typed after the open round of <key>, earliest first, for a verb that
# reads several answers in one reply.
said_messages() {
  SAID_LINES=""
  said_answer "${1:-}" "${2:-}" "${3:-}" '*'
}

# said_approval_answers <name> -> the answers an approval's ask states: a size room's, the number in a slot.
said_approval_answers() { case "${1:-}" in size-room) printf 'size-room <n>' ;; *) printf approved ;; esac; }

# said_states <plan> <root> <wording>[;…] [<prefix>] -> said_answer's, of the latest message (one queued this turn is
# not yet there); 0 when, unused, it equals a wording as an answer does, or opens on <prefix> with words after,
# SAID_REST; 1 not; 2 unread.
said_states() {
  local used m="" rc n
  SAID_REST=""
  bionic_need owed.sh owed_lines && used="$(owed_lines "${1:-}" "${2:-}")" || return 2
  used="$(printf '%s\n' "$used" | awk -F'|' "$_READER_AWK$_SAID_USED_AWK")"
  if [ -n "${3:-}" ]; then
    _said_read "$1" "$2" - "$3" "$used"; rc=$?
    [ "$rc" != 2 ] || return 2
    [ "$rc" != 0 ] || m="$SAID_MESSAGE"
  fi
  _said_read "${1:-}" "${2:-}" - - "" || return
  case $'\n'"$used"$'\n' in *$'\n'"$SAID_MESSAGE"$'\n'*) return 1 ;; esac
  [ -z "$m" ] || { [ "$m" = "$SAID_MESSAGE" ]; return; }
  n="${#4}"
  [ "$n" -gt 0 ] && [ "$(printf '%s' "${SAID_WORDS:0:$n}" | tr '[:upper:]' '[:lower:]')" = "$(printf '%s' "$4" | tr '[:upper:]' '[:lower:]')" ] || return 1
  SAID_REST="${SAID_WORDS:$n}"; SAID_REST="${SAID_REST# }"
  [ -n "$SAID_REST" ] || return 1
}

# said_granted <plan> <root> <key> -> 0 when a ruling closed <key> last: SAID_TAKEN, SAID_MESSAGE, SAID_VIA.
said_granted() {
  local d
  bionic_need reader.sh reader_q_ledger || return 1
  d="$(owed_lines "$1" "$2" | awk -F'|' -v k="$3" "$_READER_AWK"'line_kv("key") == k { b = line_kv("by"); m = line_kv("message") }
    END { if (b ~ /^D[1-9][0-9]*$/) print b " " m }')" && [ -n "$d" ] || return 1
  SAID_MESSAGE="${d#* }"; SAID_VIA="${d%% *}"; SAID_SESSION=""
  SAID_TAKEN="$(reader_q_ledger "$1" "$SAID_VIA" | awk -F'|' "$_READER_AWK"'line_kv("verb") == "ruled" { s = line_kv("title") " — \"" line_kv("said") "\"" } END { print s }')"
  [ -n "$SAID_TAKEN" ] || { SAID_VIA=""; return 1; }
}

_said_title() { owed_lines "$2" "$3" | awk -F'|' -v k="$1" "$_READER_AWK"'line_kv("key") == k && line_kv("state") == "open" { t = line_kv("title") } END { print t }'; }

# _said_no <key> <plan> <root> <wording>[;…] [<prefix>] -> `<id> <typed>` of the first message after <key>'s open
# question that holds a wording, or the prefix past its start, and is no answer.
_said_no() {
  said_messages "$1" "$2" "$3" || return 0
  printf '%s' "$SAID_LINES" | LC_ALL=C awk -F'\037' -v w="$4" -v p="$5" -v k="$1" '
    BEGIN { n = split(tolower(w), W, ";"); p = tolower(p); k = tolower(k); m = k; sub(/^[^:]*:/, "", m) }
    { r = tolower($3); sub(/ ?[.]$/, "", r)
      if (index(r, k ": ") == 1) r = substr(r, length(k) + 3); else if (index(r, m ": ") == 1) r = substr(r, length(m) + 3)
      no = p != "" && index(r, p) > 1
      for (i = 1; i <= n; i++) { if (r == W[i]) next; if (index(r, W[i])) no = 1 }
      if (no) { print $2 " " $6; exit } }'
}

# said_door <plan> <root> <key> <by> <question> <wording>[;…] | --prefix <prefix> | --ask <answer> -> 0 take the act:
# SAID_TAKEN its words, SAID_MESSAGE, SAID_SESSION; 2 unread; 3 asked, OWED_PROMPT; 4 no ask kept; 5 no words; 6 owed.sh
# unloaded; 7 a grant not marked used. The one door of an act the person starts: a ruled option granting it, else
# their latest message equal to a wording (--prefix: opening on it, words after; --ask: never), else their answer to
# its question, a yes taking it, unless a message after it named the act and stated none: that no closes it, and the
# question is put anew. The round closes before the act, so it drives no second one. A changed --ask question is a new
# round; no `approve:` key, so no standing approval answers.
said_door() {
  local plan="$1" root="$2" key="$3" by="$4" q="$5" w="${6:-}" pre="" ans="" asum="" rc words sum="" title no
  SAID_TAKEN=""; SAID_VIA=""
  case "$w" in
    --prefix) pre="${7:-}"; w="" ;;
    --ask) ans="${7:-}"; w=""; asum="$(printf '%s' "$q" | cksum)"; asum="${asum%% *}"; sum="$asum" ;;
  esac
  ans="${ans:-${w:-record it}}"
  bionic_need owed.sh owed_open || return 6
  OWED_ROOT="$root"; OWED_PLAN="$plan"
  if [ -z "$pre" ] && said_granted "$plan" "$root" "$key"; then
    owed_open --answers - "$key" "$q" "$q" && owed_close "$key" "$by" "" "$SAID_MESSAGE" && return 0
    return 7
  fi
  said_states "$plan" "$root" "$w" "$pre"; rc=$?
  [ -z "$pre" ] || sum="$SAID_MESSAGE"
  words="$SAID_WORDS"; title="$q"
  case "$rc" in
    0) SAID_TAKEN="${SAID_REST:-$SAID_WORDS}"; [ -z "$pre" ] || { title="$SAID_TAKEN"; q="${q//<words>/$SAID_TAKEN}"; }
       owed_open --answers "$ans" "$key" "$title" "$q" ${sum:+"$sum"} || rc=4 ;;
    1) if [ -n "$asum" ] && [ "$(owed_drawn "$key" "$plan" "$root")" != "$asum" ]; then rc=3
       elif no="$(_said_no "$key" "$plan" "$root" "$ans" "$pre")" && [ -n "$no" ]; then
         [ -z "$pre" ] || words="$(_said_title "$key" "$plan" "$root")"
         owed_close "$key" no "" "$no" || return 4; rc=3
       else said_answer "$key" "$plan" "$root"; rc=$?
         [ "$rc" = 0 ] && SAID_TAKEN="${SAID_REPLY#* }" && [ -n "$pre" ] && SAID_TAKEN="$(_said_title "$key" "$plan" "$root")"
       fi ;;
  esac
  case "$rc" in
    0) ;;
    2|4) return "$rc" ;;
    *) if [ -n "$pre" ]; then
         [ -n "$words" ] || return 5
         q="${q//<words>/$words}"; title="$words"
       fi
       owed_open --answers "$ans" --proposes "$key" "$title" "$q" ${sum:+"$sum"} && [ -n "${OWED_PROMPT:-}" ] || return 4
       return 3 ;;
  esac
  owed_close "$key" "$by" "" "$SAID_REPLY" || return 4
}

# A number: digits, `,` grouping thousands, joined to no letter, digit or `-` (an id holds none). The act states it; the
# words show it stands.
_SAID_NUM_AWK='
  function said_num(w) {
    sub(/[.,;:!?)]+$/, "", w)
    if (w !~ /^[0-9]+$/ && w !~ /^[0-9][0-9]?[0-9]?(,[0-9][0-9][0-9])+$/) return ""
    gsub(/,/, "", w); sub(/^0+/, "", w); return w == "" ? "0" : w
  }
  function said_nums(s,   out, pre, run, n) {
    while (match(s, /[0-9][0-9,]*/)) {
      pre = RSTART > 1 ? substr(s, RSTART - 1, 1) : ""; run = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
      sub(/,+$/, "", run)
      if (pre ~ /[A-Za-z-]/ || substr(s, 1, 1) ~ /[A-Za-z-]/ || (n = said_num(run)) == "") continue
      out = out " " n
    }
    return out
  }'

# said_number <words> <n> -> <n>'s number, 0; 1 it stands not; 2 <n> is none.
said_number() {
  SAID_N="${2:-}" SAID_W="${1:-}" LC_ALL=C awk "$_SAID_NUM_AWK"'BEGIN { n = said_num(ENVIRON["SAID_N"]); if (n == "") exit 2
    if (!index(said_nums(ENVIRON["SAID_W"]) " ", " " n " ")) exit 1; print n }'
}

# said_transcripts [<plan>] -> each transcript the reader reads, each followed by its agents' (lib/stop.sh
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
