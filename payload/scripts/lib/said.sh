#!/bin/bash
# payload/scripts/lib/said.sh — do these words stand in a prompt the user typed in this run? Sourced; needs jq; bash 3.2.
#
#     user_said <text> <plan> <act> [<ask ISO UTC>] -> 0 the folded text is a whole prompt the person typed, after the
#         act's ask (SAID_ACTS); 1 none is; 2 no transcript can be read; 4 said_act refused.
#         Prints nothing; sets SAID_SESSION (on 0), SAID_SESSIONS (read), SAID_TRIED (asked) and SAID_REFUSED
#         (`<sid> (<reason>)` a line, never read).
#     said_by <words|empty> <plan> <act> [<iso>] -> `by=<git name>` on found words, else `by=orchestrator` and
#         `session=<sid|->`; sets SAID_BY, SAID_BY_SESSION. 1 not found (SAID_RC); 3 no git name.
#
# The sessions are the run's (lib/binding.sh `bind_sessions`, in bind order, since a `/clear` leaves words in the
# predecessor's transcript) then this one. A `- session:` line is plan text a hand can append, so each is refused
# unless a binding act wrote it, `.bionic/tmp/loaded-<sid>.state` stands under this root, and its transcript is
# `<config>/projects/<slug>/<sid>.jsonl` for this root's slug or its load record's start cwd, by equality, no link.
#
# Only a whole prompt counts, folded, case-sensitive, typed after its act's ask: a quote lifted from one is no answer.
#
# A typed prompt is a main-thread `user` entry's content or `queued_command` attachment's prompt with `origin.kind:
# human`, not `isMeta`, pasted blocks removed; a program's prompt is not the person's word. Each entry is parsed as
# JSON, so a word in a string cannot forge a key.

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
    || { rm -f "$new" 2>/dev/null; SAID_MARKER="the record could not be written"; return 2; }
  SAID_MARKER="$root/.bionic/tmp/loaded-$sid.state"
  return 0
}

# One fold for both sides of the match and every line a caller writes.
_SAID_FOLD_JQ='def fold: gsub("[\\s\\p{Cc}]+"; " ") | sub("^ "; "") | sub(" $"; "");'

# A log field holds no `|`: a message is written, and compared, with each as `¦`.
SAID_BAR='¦'
said_recorded() {  # <text> -> the text as the run's log records it
  printf '%s' "${1//|/$SAID_BAR}"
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
  def whole: (capture("<command-args>(?<a>[\\s\\S]*?)</command-args>") | .a | fold) // .;
  def words: if type == "string" then . elif type == "array" then [.[] | objects | select(.type == "text") | .text | strings] | join(" ") else "" end;
  def typed:
    if .type == "user" and .isMeta != true and .isSidechain != true and (.origin.kind? // "") == "human" then .message.content | words
    elif .type == "attachment" and .isSidechain != true and .attachment.type? == "queued_command" and .attachment.isMeta != true and (.attachment.origin.kind? // "") == "human" then .attachment.prompt | words
    else empty end;
  def unpasted: gsub("<pasted_content[^>]*>[\\s\\S]*?</pasted_content\\b[^>]*>"; " ") | fold;
  def rec: gsub("[|]"; $bar);
  def said: (try typed catch empty) | unpasted | whole;'

# _said_in <text> <after> <transcript> -> `said` or `none`, one streaming pass; non-zero when unreadable.
_said_in() {
  jq -nrR --arg n "${1:-}" --arg after "${2:-}" --arg bar "$SAID_BAR" "$_SAID_TYPED_JQ"'
    ($n | fold | rec) as $w
    | if $w == "" then "none"
      else
        first((inputs | fromjson? | objects | select($after == "" or ((.timestamp | strings) // "") > $after)
          | said | rec | select(. == $w) | "said"), "none")
      end' "$3" 2>/dev/null
}

# _said_scan <after|-> <answers|-|*> <used> <file> [<name>] -> `<id> US <answer> US <n> US <typed>`; an ask's second may
# hold a message before it. With `*;<answers>` every unused message, earliest first, its answer the one it states,
# else the message as the reader reads it. A message answers when it equals an answer, its capitals and a closing stop aside, or
# opens on the ask's own name and a colon and the rest does: the name is an address, so one naming another ask
# answers nothing here. The answer read is the one stated, and for yes, or 1 where a slot is stated, the first:
# owed_open states those for a proposal. An answer's one `<n>`, beside words of its own,
# stands for a number, digits or `,` grouping thousands: a bare number answers no ask, since a decision's options are
# numbers.
_said_scan() {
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
          | {p: .[0], q: .[1], r: ("^" + (.[0] | norm | esc) + "(?<n>[0-9]+|[0-9]{1,3}(,[0-9]{3})+)" + (.[1] | norm | esc) + "$")}] as $s
      | def yes: norm | sub("^.*: "; "") | . == "yes" or (. == "1" and ($s | length) > 0);
        def msgs: inputs | fromjson? | objects | select((.uuid | strings) != "" and ($u[.uuid] | not)
          and ((.timestamp | strings | ms) // -1) >= $from) | (said | rec) as $w | select($w != "") | [.uuid, $w];
        ($name | fold | rec | norm | if . == "" then null else . + ": " end) as $to
        | def forms($w): $w | norm | ., (select($to != null and startswith($to)) | .[($to | length):] | sub("^ "; ""));
        def slot($w): first(forms($w) as $v | $s[] as $o | $v | capture($o.r) | [$o.p + .n + $o.q, (.n | gsub(","; "") | tonumber | tostring)]);
        def num($w): (slot($w) | .[1]) // "";
        def literal($w): first(forms($w) as $v | $l[] | select(norm == $v) | if yes then $a[0] else . end);
        if $ans == "-" then last(msgs) | [.[0], .[1], "", .[1]]
        elif $every then msgs | . as $m | [$m[0], (literal($m[1]) // ([forms($m[1])] | last)), "", $m[1]]
        else first(msgs | . as $m | (literal($m[1]) | [$m[0], ., num(.), $m[1]]) // (slot($m[1]) | [$m[0], .[0], .[1], $m[1]])) end
      | join("\u001f")' )
}

_said_read() {
  local line tx out read=""
  SAID_WORDS=""; SAID_MESSAGE=""; SAID_SESSION=""; SAID_NUM=""; SAID_TYPED=""
  command -v jq >/dev/null 2>&1 && _said_need_slug || return 2
  _SAID_ROOT="$(cd "${2:-.}" 2>/dev/null && pwd -P)" || _SAID_ROOT=""
  while IFS= read -r line; do
    case "$line" in ''|*' '*) continue ;; esac
    tx="$(_said_transcript "$line" "$_SAID_ROOT")" && [ -r "$tx" ] && out="$(_said_scan "$3" "$4" "$5" "$tx" "${6:-}")" || continue
    read=1
    [ -n "$out" ] || continue
    [ "${4#\*;}" = "$4" ] || { SAID_LINES="${SAID_LINES:-}$(printf '%s\n' "$out" | sed "s/^/$line$(printf '\037')/")"$'\n'; continue; }
    SAID_SESSION="$line"; IFS=$'\037' read -r SAID_MESSAGE SAID_WORDS SAID_NUM SAID_TYPED <<< "$out"
    [ "$4" = - ] || return 0
  done <<SAID_SIDS
$(_said_sessions "${1:-}")
SAID_SIDS
  [ -n "$read" ] || return 2
  [ -n "$SAID_MESSAGE${SAID_LINES:-}" ]
}

# said_answer <key> <plan> <root> -> 0 SAID_WORDS (the answer stated), SAID_MESSAGE, SAID_TYPED (the words typed),
# SAID_NUM (a slot's number); 1 none; 2 unread; 3 no answers. Writes nothing:
#   said_answer <key> <plan> <root>, then the act, then owed_close <key> <by> "" "$SAID_MESSAGE"
said_answer() {
  local k l at ans used
  SAID_WORDS=""; SAID_MESSAGE=""; SAID_SESSION=""
  bionic_need owed.sh owed_lines && k="$(owed_key "${1:-}")" && l="$(owed_lines "${2:-}" "${3:-}")" || return 2
  l="$(printf '%s\n' "$l" | awk -F'|' -v k="$k" "$_READER_AWK"'
    (m = line_kv("message")) != "" { print m }
    line_kv("key") == k { a = (line_kv("state") == "open") ? line_kv("at") "\t" line_kv("answers") : "" }
    END { print "\034" a }')"
  used="${l%$'\034'*}"; at="${l##*$'\034'}"; ans="${at#*	}"; at="${at%%	*}"
  case "$at" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z) ;; *) return 3 ;; esac
  case "$ans" in ''|-) return 3 ;; esac
  [ -z "${4:-}" ] || ans="$4;$ans"
  _said_read "$2" "$3" "$at" "$ans" "$used" "${k#*:}"
}

# said_messages <key> <plan> <root> -> said_answer's codes; on 0 SAID_LINES, `<session> US <id> US <answer> US <n> US
# <typed>` a line for every unused message typed after the open round of <key>, earliest first: a reply that may
# answer several asks at once is read by its verb's own grammar past the answers the round states.
said_messages() {
  SAID_LINES=""
  said_answer "${1:-}" "${2:-}" "${3:-}" '*'
}

# said_approval_answers <name> -> the answers an approval's ask states: a size room's, the number in a slot.
said_approval_answers() { case "${1:-}" in size-room) printf 'size-room <n>' ;; *) printf approved ;; esac; }

# said_latest <plan> <root> -> said_answer's, of the latest message; one queued this turn is not yet there.
said_latest() {
  _said_read "${1:-}" "${2:-}" - - ""
}

# Each act whose words are checked: act, need, name, what opens the ask. need `first`: after the open ask, refused
# with none; `-`: any of the run.
SAID_ACTS="plan	first	the approval of the plan	card.sh step3 draws its card, or plan-amend shows a change
step0	first	the approval of Step 0	card.sh step0 draws its card
step1	first	the approval of Step 1	card.sh step1 draws its card
step2	first	the approval of Step 2	card.sh step2 draws its card
release	first	the approval of the release	release-approval draws its card
standing	first	a standing approval	session-poker.sh standing give <scope> or lift <n>
decision	first	a ruling	session-poker.sh decisions put D<n>
release-reply	first	a reply to the release approval card	release-approval draws its card
approval	first	an approval	a row waits on it, or release-approval puts it; before that, a decision grants it: session-poker.sh decisions put D<n> '<title>' --grants <option>=<name>:<words>
confirmation	first	a confirmation	release-approval puts the criterion
end	-	ending the run	-
instruct	-	a standing instruction	-
instruct-lift	-	lifting an instruction	-
instruct-home	-	an instruction's home in their own file	-
waiver	-	a waiver	-
move	-	a move	-
whole-run	-	a whole run on the person's word	-
rule-words	-	a ruling's quote	-
drop-run	-	the drop of a planned whole run	-
drop-unborn	-	the drop of an unborn row	-
order	-	an order	-
order-lift	-	lifting an order	-
judge	-	moving the judge	-
landing	-	a landing's words	-
again	-	a requirement carried again	-"

# said_act <act> [<ask ISO UTC>] -> SAID_AFTER (empty: any), SAID_NOUN, SAID_OPENS; 4 its ask unopened, or no row.
said_act() {
  local l need
  l="$(printf '%s\n' "$SAID_ACTS" | awk -F'\t' -v a="${1:-}" '$1 == a { print; exit }')"
  IFS=$'\t' read -r _ need SAID_NOUN SAID_OPENS <<< "$l"
  SAID_AFTER="${2:-}"
  case "$SAID_AFTER" in [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]*Z) ;; *) SAID_AFTER="" ;; esac
  case "$need" in
    first) [ -n "$SAID_AFTER" ] || return 4 ;;
    -) SAID_AFTER="" ;;
    *) SAID_NOUN="${1:-}"; SAID_OPENS="an act lib/said.sh lists"; return 4 ;;
  esac
}

# What user_said last found here, reset at load so no environment plants a find.
SAID_FOUND=""

user_said() {
  local line sid tx out
  SAID_SESSION=""; SAID_SESSIONS=""; SAID_TRIED=""; SAID_REFUSED=""; SAID_FOUND=""
  said_act "${3:-}" "${4:-}" || return 4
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
    out="$(_said_in "${1:-}" "$SAID_AFTER" "$tx")" || continue
    SAID_SESSIONS="${SAID_SESSIONS:+$SAID_SESSIONS }$sid"
    case "$out" in
      said) SAID_SESSION="$sid"; SAID_FOUND="${1:-}"; return 0 ;;
      none) : ;;
      *) return 2 ;;
    esac
  done <<SAID_SIDS
$_SAID_SIDS
SAID_SIDS
  [ -n "$SAID_SESSIONS" ] || return 2
  return 1
}

said_by() {
  local dir="${2%/*}"
  SAID_BY=orchestrator; SAID_BY_SESSION="$(session_id 2>/dev/null)"; SAID_RC=0
  if [ -z "${1:-}" ]; then
    case "$SAID_BY_SESSION" in ''|*[!A-Za-z0-9_-]*) SAID_BY_SESSION=- ;; esac
    printf 'by=orchestrator\nsession=%s\n' "$SAID_BY_SESSION"; return 0
  fi
  SAID_BY=""; SAID_BY_SESSION=""
  [ "$SAID_FOUND" = "$1" ] || { user_said "$1" "${2:-}" "${3:-}" "${4:-}"; SAID_RC=$?; [ "$SAID_RC" -eq 0 ] || return 1; }
  [ -d "$dir" ] || dir=.
  SAID_BY="$(git -C "$dir" config user.name 2>/dev/null | tr -d '|\r\n')"
  [ -n "$SAID_BY" ] || return 3
  printf 'by=%s\n' "$SAID_BY"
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
