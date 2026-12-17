# payload/scripts/lib/agents.sh — the one reader of the session transcript's ListAgents answers and made stops.
#
#   live_agents <transcript.jsonl>
#     stdout  one `name|type|status` line per row of the newest ListAgents answer's
#             `Teammates (N):` block, then its `Subagents (N):` block, in the harness's order; a
#             subagent with no name of its own lands as its bare agent id
#     exit 0  FRESH — the answer postdates the last user prompt
#     exit 3  STALE — an answer exists but does not postdate it; the set still prints
#     exit 4  NONE  — no answer, no result, or a body carrying none of the section markers
#     stderr  exactly one line: `live-agents: <fresh|stale|none> age=<seconds|none>`
#
#   live_stops, live_messages <transcript.jsonl>  `<name> <ts>` per main-thread TaskStop, SendMessage not failed; a
#     later message to a stopped agent resumes it, so that stop is none. live_agents_now: live_agents less those stops.
#
# An answer is a tool_result whose tool_use_id joins an assistant ListAgents tool_use, so a tool
# that echoes the words cannot impersonate the harness. An unrecognised body is NONE, never an
# empty set: an empty set would tell the dispatch wall the roster is clear.
#
# BASH 3.2, jq, awk. Sourcing prints nothing; hooks source it under `set -u`.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh _time_epoch || :

# <ISO-8601 with optional fraction> -> epoch seconds, empty when unreadable.
_la_iso_epoch() {
  local ts="${1:-}"
  [ -n "$ts" ] || return 0
  ts="${ts%%.*}"
  case "$ts" in
    *Z) : ;;
    *)  ts="${ts}Z" ;;
  esac
  iso_epoch "$ts" || true
}

# Timestamps compare as strings, which is chronological for UTC ISO-8601 only at a fixed fraction
# width: normalised to exactly three digits.
_la_norm_ts() {
  local ts="${1:-}" base frac
  [ -n "$ts" ] || return 0
  base="${ts%%.*}"
  base="${base%Z}"
  case "$ts" in
    *.*) frac="${ts#*.}"; frac="${frac%Z}" ;;
    *)   frac="" ;;
  esac
  frac="${frac}000"
  printf '%s.%s' "$base" "${frac:0:3}"
}

_LA_NTS_AWK='
    function nts(t,   i, base, frac) {
      if (t == "") return ""
      i = index(t, ".")
      if (i > 0) { base = substr(t, 1, i - 1); frac = substr(t, i + 1) }
      else       { base = t;                   frac = "" }
      sub(/Z$/, "", base); sub(/Z$/, "", frac)
      frac = frac "000"
      return base "." substr(frac, 1, 3)
    }'

_LA_JQ_TOOL_USES='(fromjson? // empty) as $e
    | ($e.timestamp // "") as $ts
    | if ($e.type? == "assistant") and (($e.message?.content? // null) | type == "array") then
        $e.message.content[]
        | select(.type? == "tool_use")'

# Pass 1, no bodies; `fromjson?` drops a torn last line. U: a ListAgents call; R: a result; P: a prompt, a user
# entry with no tool_result; S, M: a main-thread TaskStop, SendMessage; X: an error result.
_la_scan() {  # <transcript>
  jq -Rr "$_LA_JQ_TOOL_USES"'
        | if .name? == "ListAgents" then
            "U\t" + (.id // "")
          elif (.name? == "TaskStop" or .name? == "SendMessage") and ($e.isSidechain? // false) != true
               and ((($e.agentId? // $e.agent_id?) // "") | tostring) == "" then
            (if .name == "TaskStop" then "S" else "M" end) + "\t" + (.id // "") + "\t"
            + (([.input?.task_id?, .input?.name?, .input?.shell_id?, (.input?.to? | strings | sub(" \\[[^]]*\\]$"; ""))]
                | map(select(. != null) | tostring) | first // "") | gsub("[\t\n\r]"; "_"))
            + "\t" + $ts
          else empty
          end
      elif ($e.type? == "user") and (($e.message?.content? // null) | type == "array") then
        ($e.message.content) as $c
        | if ([ $c[] | select(.type? == "tool_result") ] | length) > 0 then
            $c[]
            | select(.type? == "tool_result")
            | ("R\t" + (.tool_use_id // "") + "\t" + $ts),
              (if (.is_error? == true) then "X\t" + (.tool_use_id // "") else empty end)
          elif ([ $c[] | select(.type? == "text") ] | length) > 0 then
            "P\t" + $ts
          else empty
          end
      elif ($e.type? == "user") and (($e.message?.content? // null) | type == "string") then
        "P\t" + $ts
      else empty
      end
  ' "$1" 2>/dev/null
}

# Pass 2: one tool_result's body, by id.
_la_body() {  # <transcript> <tool_use_id>
  jq -Rr --arg id "$2" '
    (fromjson? // empty)
    | select(.type? == "user")
    | select((.message?.content? // null) | type == "array")
    | .message.content[]
    | select((.type? == "tool_result") and (.tool_use_id? == $id))
    | (.content // "")
    | if type == "string" then .
      elif type == "array" then ([ .[] | select(.type? == "text") | (.text // "") ] | join("\n"))
      else "" end
  ' "$1" 2>/dev/null
}

# The Teammates and Subagents blocks, on stdin -> `name|type|status` lines; exit 9 when the body
# carries no section marker. LC_ALL=C compares the middot as bytes, so no sequence aborts the parse.
_la_parse_teammates() {
  LC_ALL=C awk '
    BEGIN { inblk = 0; recog = 0; seenT = 0; seenS = 0 }
    /^This session is / { recog = 1 }
    # Only the first header of each kind opens its block: a newline in a session or peer title
    # could otherwise forge a second header into the live set.
    /^Teammates \([0-9]+\):[ \t]*$/ {
      recog = 1
      if (!seenT) { seenT = 1; inblk = 1 } else { inblk = 0 }
      next
    }
    /^Subagents \([0-9]+\):[ \t]*$/ {
      recog = 1
      if (!seenS) { seenS = 1; inblk = 1 } else { inblk = 0 }
      next
    }
    /^Peer sessions \([0-9]+\):[ \t]*$/ { recog = 1; inblk = 0; next }
    {
      if (!inblk) next
      if ($0 !~ /^[ \t]+[^ \t]/) { inblk = 0; next }
      line = $0
      sub(/^[ \t]+/, "", line)
      sub(/[ \t]+$/, "", line)
      n = split(line, p, /[ \t]*·[ \t]*/)
      if (n < 3) next
      name = p[1]
      sub(/[ \t]*\[[^]]*\][ \t]*$/, "", name)   # drop the harness ref suffix
      sub(/[ \t]+$/, "", name)
      type = p[2]; sub(/^[ \t]+/, "", type); sub(/[ \t]+$/, "", type)
      status = p[3]; sub(/^[ \t]+/, "", status); sub(/[ \t]+$/, "", status)
      if (name != "") print name "|" type "|" status
    }
    END { if (!recog) exit 9 }
  '
}

# One parse per process, keyed on path, size and mtime, so a grown file re-parses; never on disk.
_LA_CACHE_KEY=""
_LA_CACHE_OUT=""
_LA_CACHE_ERR=""
_LA_CACHE_RC=0
_LA_CACHE_ANS_TS=""
_LA_STOPS_KEY=""
_LA_STOPS_OUT=""
_LA_MSGS_OUT=""

_la_cache_key() {  # <transcript> -> path|bytes|mtime, empty when the file cannot be read
  local f="${1:-}" fact
  [ -n "$f" ] && [ -r "$f" ] || return 0
  fact="$(stat -f '%z|%m' "$f" 2>/dev/null || stat -c '%s|%Y' "$f" 2>/dev/null)" || fact=""
  case "$fact" in ''|*'|') return 0 ;; esac
  printf '%s|%s' "$f" "$fact"
}

# _la_ensure <transcript> — fills the cache; never in a subshell, where the fill would die. Emits
# the one stderr line and returns the reader's code.
_la_ensure() {  # <transcript.jsonl>
  local key
  key="$(_la_cache_key "${1:-}")" || key=""
  if [ -z "$key" ] || [ "$key" != "$_LA_CACHE_KEY" ]; then
    _la_read "${1:-}"
    _LA_CACHE_KEY="$key"
    _LA_STOPS_KEY="$key"
  fi
  printf '%s\n' "$_LA_CACHE_ERR" >&2
  return "$_LA_CACHE_RC"
}

live_agents() {  # <transcript.jsonl>
  local rc=0
  _la_ensure "${1:-}" || rc=$?
  [ -z "$_LA_CACHE_OUT" ] || printf '%s\n' "$_LA_CACHE_OUT"
  return "$rc"
}

_la_calls_of() {  # <S|M>
  local target ts
  LC_ALL=C awk -F'\t' -v want="$1" "$_LA_NTS_AWK"'
    $1 == "S" || $1 == "M" { n++; k[n] = $1; id[n] = $2; tg[n] = $3; at[n] = nts($4); sub(/@.*$/, "", tg[n]); next }
    $1 == "X" { bad[$2] = 1; next }
    END {
      for (i = 1; i <= n; i++) if (k[i] == "M" && !(id[i] in bad) && at[i] > sent[tg[i]]) sent[tg[i]] = at[i]
      for (i = 1; i <= n; i++) if (k[i] == want && !(id[i] in bad) && tg[i] != "" && (want == "M" || !(sent[tg[i]] > at[i])))
        printf "%s\t%s\n", tg[i], at[i] }
  ' | while IFS="$(printf '\t')" read -r target ts; do
    printf '%s %s\n' "$target" "$(_la_norm_ts "$ts")"
  done
}

live_stops() {  # <transcript.jsonl>
  _la_ensure "${1:-}" 2>/dev/null || :
  [ -z "$_LA_STOPS_OUT" ] || printf '%s\n' "$_LA_STOPS_OUT"
  return 0
}
live_messages() {  # <transcript.jsonl>
  _la_ensure "${1:-}" 2>/dev/null || :
  [ -z "$_LA_MSGS_OUT" ] || printf '%s\n' "$_LA_MSGS_OUT"
  return 0
}

_la_read() {  # <transcript.jsonl> -> sets _LA_CACHE_OUT / _LA_CACHE_ERR / _LA_CACHE_RC / _LA_STOPS_OUT
  local transcript="${1:-}"
  local scan index ans_id ans_ts last_prompt body set_out state age epoch now prc

  _LA_CACHE_OUT=""
  _LA_CACHE_ERR="live-agents: none age=none"
  _LA_CACHE_RC=4
  _LA_CACHE_ANS_TS=""
  _LA_STOPS_OUT=""
  _LA_MSGS_OUT=""

  if [ -z "$transcript" ] || [ ! -r "$transcript" ]; then
    return 0
  fi

  scan="$(_la_scan "$transcript")" || scan=""
  _LA_STOPS_OUT="$(printf '%s\n' "$scan" | _la_calls_of S)" || _LA_STOPS_OUT=""
  _LA_MSGS_OUT="$(printf '%s\n' "$scan" | _la_calls_of M)" || _LA_MSGS_OUT=""

  index="$(printf '%s\n' "$scan" | LC_ALL=C awk -F'\t' "$_LA_NTS_AWK"'
    $1 == "U" { ids[$2] = 1; next }
    $1 == "R" {
      if (($2 in ids) && $3 != "") {
        k = nts($3)
        if (k >= ans_k) { ans_k = k; ans_ts = $3; ans_id = $2 }
      }
      next
    }
    $1 == "P" { k = nts($2); if (k > last_k) { last_k = k; last_p = $2 } next }
    END { printf "%s\t%s\t%s\n", ans_id, ans_ts, last_p }
  ')" || index=""

  ans_id="$(printf '%s' "$index" | cut -f1)" || ans_id=""
  ans_ts="$(printf '%s' "$index" | cut -f2)" || ans_ts=""
  last_prompt="$(printf '%s' "$index" | cut -f3)" || last_prompt=""

  if [ -z "$ans_id" ]; then
    return 0
  fi

  # Each substitution is guarded: the parser's exit 9 is a result, and a caller may run `set -e`.
  body="$(_la_body "$transcript" "$ans_id")" || body=""
  prc=0
  set_out="$(printf '%s\n' "$body" | _la_parse_teammates)" || prc=$?
  if [ "$prc" -ne 0 ]; then
    return 0
  fi

  now="$(time_now)" || now=""
  epoch="$(_la_iso_epoch "$ans_ts")" || epoch=""
  if [ -n "$epoch" ] && [ -n "$now" ]; then
    age=$(( now - epoch ))
    [ "$age" -ge 0 ] || age=0
  else
    age="none"
  fi

  if [ "$(_la_norm_ts "$ans_ts")" \> "$(_la_norm_ts "$last_prompt")" ]; then
    state="fresh"
  else
    state="stale"
  fi

  _LA_CACHE_ERR="live-agents: ${state} age=${age}"
  _LA_CACHE_OUT="$set_out"
  _LA_CACHE_ANS_TS="$ans_ts"
  if [ "$state" = "fresh" ]; then
    _LA_CACHE_RC=0
  else
    _LA_CACHE_RC=3
  fi
  return 0
}

#   live_agents_status <transcript.jsonl> <name> -> its status word, exit 0, when listed once; 1 absent, 2 listed
#     twice (two sessions may launch one name), 3/4 as live_agents
_LA_STATUS_WORD=""

live_agents_status() {  # <transcript.jsonl> <name>
  local transcript="${1:-}" want="${2:-}" set_out rc pair count st

  _LA_STATUS_WORD=""
  rc=0
  _la_ensure "$transcript" || rc=$?
  [ "$rc" -eq 0 ] || return "$rc"
  set_out="$_LA_CACHE_OUT"

  [ -n "$want" ] || return 1

  pair="$(printf '%s\n' "$set_out" | LC_ALL=C awk -F'|' -v want="$want" '
    NF >= 1 && $1 == want { n++; st = $3 }
    END { print n + 0; print st }
  ')" || pair=""

  count="$(printf '%s\n' "$pair" | sed -n '1p')" || count=""
  st="$(printf '%s\n' "$pair" | sed -n '2p')" || st=""

  case "$count" in
    0|"") return 1 ;;
    1)     _LA_STATUS_WORD="$st"; printf '%s\n' "$st"; return 0 ;;
    *)     return 2 ;;
  esac
}

#   live_row_open <transcript.jsonl> <name> — does the row hold a writer slot, asked here by the budget wall and the
#   tick so they agree: 0 listed twice or not `idle`, 1 absent or `idle`, 3/4 as live_agents. `idle` is the one word
#   seen for finished, so any other holds the slot.
_LA_ROW_CLOSED_STATUS="idle"

live_row_open() {  # <transcript.jsonl> <name>
  local rc
  rc=0
  live_agents_status "$1" "${2:-}" >/dev/null || rc=$?
  case "$rc" in
    0)
      if [ "$_LA_STATUS_WORD" = "$_LA_ROW_CLOSED_STATUS" ]; then return 1; fi
      return 0
      ;;
    1) return 1 ;;
    2) return 0 ;;
    *) return "$rc" ;;
  esac
}

# The calls after the newest answer, which it cannot speak for:
#   live_agents_since_answer <transcript.jsonl>
#     stdout  one line per call after the newest answer, the dispatches first:
#               `dispatched<TAB><ts>`  an Agent (or Task) tool_use
#               `stopped<TAB><name>`   a made stop, as live_stops gives it
#     exit    live_agents' own code; nothing on stdout unless an answer exists
live_agents_since_answer() {  # <transcript.jsonl>
  local tr="${1:-}" rc=0
  _la_ensure "$tr" || rc=$?
  [ -n "$_LA_CACHE_ANS_TS" ] || return "$rc"
  { jq -Rr "$_LA_JQ_TOOL_USES"'
        | if (.name? == "Agent") or (.name? == "Task") then "A\t" + $ts else empty end
      else empty end
  ' "$tr" 2>/dev/null; printf '%s\n' "$_LA_STOPS_OUT"; } | LC_ALL=C awk -F'\t' -v since="$_LA_CACHE_ANS_TS" "$_LA_NTS_AWK"'
    BEGIN { s = nts(since) }
    $1 == "A" { if (nts($2) > s) print "dispatched\t" $2; next }
    NF == 1 && (i = match($0, / [^ ]*$/)) > 1 && substr($0, i + 1) > s { print "stopped\t" substr($0, 1, i - 1) }
  '
  return "$rc"
}


live_agents_now() {  # <transcript.jsonl>
  local rc=0 gone
  _la_ensure "${1:-}" || rc=$?
  [ -n "$_LA_CACHE_OUT" ] || return "$rc"
  gone="$(live_agents_since_answer "$1" 2>/dev/null | awk -F'\t' '$1 == "stopped" { print $2 }')"
  printf '%s\n' "$_LA_CACHE_OUT" | LA_GONE="$gone" awk -F'|' '
    BEGIN { n = split(ENVIRON["LA_GONE"], g, "\n"); for (i = 1; i <= n; i++) if (g[i] != "") gone[g[i]] = 1 }
    $1 != "" && !($1 in gone)'
  return "$rc"
}
