# tests/lib/live-answer.sh — the one ListAgents-answer builder, pinned to a committed
# corpus.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/live-answer.sh"
# The corpus is the owner: the ListAgents answer is written by the Claude Code harness, never by bionic, so the fixture's anchor is the
# committed corpus tests/fixtures/claude/listagents-answers.jsonl (26 real answers captured verbatim). Every body this file emits is a
# corpus line verbatim; only the envelope around it is synthesized.
#   live_answer_content   <n>            -> corpus line <n>'s answer body, verbatim
#   live_answer_ts        <n>            -> corpus line <n>'s captured timestamp
#   live_answer_tool_use_id <n>          -> corpus line <n>'s captured tool_use_id
#   live_answer_build <out> <n> [prompt_ts] writes a transcript at <out> carrying corpus line <n> as the sole ListAgents answer; a
#   <prompt_ts> adds a trailing user prompt at that timestamp, since freshness is measured against the last prompt.
#   live_answer_running <out>   -> FRESH, one teammate, running (corpus line 0)
# Needs BIONIC_SCRIPTS_DIR set (source lib/resolve-roots.sh first), and jq.

if [ -z "${BIONIC_SCRIPTS_DIR:-}" ]; then
  echo "live-answer.sh: BIONIC_SCRIPTS_DIR unset — source lib/resolve-roots.sh first" >&2
  return 1 2>/dev/null || exit 1
fi

LIVE_ANSWER_RUNNING_LINE=0
LIVE_ANSWER_IDLE_LINE=8
LIVE_ANSWER_NONE_LINE=1

live_answer_corpus_path() {
  printf '%s/tests/fixtures/claude/listagents-answers.jsonl' "$BIONIC_SCRIPTS_DIR"
}

# The raw json line <n> (0-indexed) of the corpus, unparsed.
_live_answer_raw() {
  sed -n "$(( ${1:-0} + 1 ))p" "$(live_answer_corpus_path)"
}

live_answer_content() {  # <n> -> the answer body, verbatim
  _live_answer_raw "$1" | jq -r '.content'
}

live_answer_ts() {  # <n> -> the captured timestamp
  _live_answer_raw "$1" | jq -r '.ts'
}

live_answer_tool_use_id() {  # <n> -> the captured tool_use_id
  _live_answer_raw "$1" | jq -r '.tool_use_id'
}

_live_answer_json_str() { printf '%s' "$1" | jq -Rs .; }

_live_answer_entry_tool_use() {
  printf '{"type":"assistant","timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"ListAgents","input":{}}]}}\n' \
    "$1" "$2"
}

_live_answer_entry_tool_result() {
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":%s}]}}\n' \
    "$1" "$2" "$(_live_answer_json_str "$3")"
}

_live_answer_entry_prompt() {
  printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":%s}}\n' \
    "$1" "$(_live_answer_json_str "$2")"
}

live_answer_build() {
  local out="$1" n="$2" prompt_ts="${3:-}" ts tid content
  ts="$(live_answer_ts "$n")"
  tid="$(live_answer_tool_use_id "$n")"
  content="$(live_answer_content "$n")"
  mkdir -p "$(dirname "$out")"
  {
    _live_answer_entry_tool_use "$ts" "$tid"
    _live_answer_entry_tool_result "$ts" "$tid" "$content"
    [ -z "$prompt_ts" ] || _live_answer_entry_prompt "$prompt_ts" "a later turn"
  } > "$out"
}

live_answer_running() { live_answer_build "$1" "$LIVE_ANSWER_RUNNING_LINE"; }

# Composing an answer that names the suite's own teammates: the corpus's own lines are reused and only the values a case names are
# substituted, so the indent, ref suffix and separator stay the bytes the harness wrote. The malformed shapes tests/live-agents.test.sh
# feeds the parser stay hand-written there.
#   live_answer_self_line                          -> the corpus's recognition anchor, verbatim
#   live_answer_block_header <n>                   -> the corpus's block header, count replaced
#   live_answer_teammate_line <name> [status] [type] -> the corpus's teammate row, values replaced
#   live_answer_body <name[:status[:type]]>...     -> a whole answer body; with no names, the self line alone

# Corpus line 0 is the template for every composed row; its three pieces are cached, since composing is on several suites' inner loop.
_LIVE_ANSWER_SELF=""
_LIVE_ANSWER_HDR=""
_LIVE_ANSWER_ROW=""

# The real 03:07:41.801Z answer: one writer idle beside one running, the one corpus line with two teammates in different states.
LIVE_ANSWER_MIXED_LINE=7

_live_answer_template() {
  [ -n "$_LIVE_ANSWER_SELF" ] && return 0
  local body
  body="$(live_answer_content "$LIVE_ANSWER_RUNNING_LINE")"
  _LIVE_ANSWER_SELF="$(printf '%s\n' "$body" | sed -n '1p')"
  _LIVE_ANSWER_HDR="$(printf '%s\n' "$body" | LC_ALL=C awk '/^Teammates \([0-9]+\):[ \t]*$/ { print; exit }')"
  _LIVE_ANSWER_ROW="$(printf '%s\n' "$body" | LC_ALL=C awk '
    /^Teammates \([0-9]+\):[ \t]*$/ { f = 1; next }
    f && /^[ \t]+[^ \t]/            { print; exit }')"
  [ -n "$_LIVE_ANSWER_SELF" ] && [ -n "$_LIVE_ANSWER_HDR" ] && [ -n "$_LIVE_ANSWER_ROW" ]
}

live_answer_self_line() {
  _live_answer_template || return 1
  printf '%s\n' "$_LIVE_ANSWER_SELF"
}

live_answer_block_header() {  # <count> -> the corpus header with its count replaced
  _live_answer_template || return 1
  printf '%s\n' "$_LIVE_ANSWER_HDR" | sed "s/([0-9][0-9]*)/(${1:-1})/"
}

live_answer_teammate_line() {
  _live_answer_template || return 1
  printf '%s\n' "$_LIVE_ANSWER_ROW" | LC_ALL=C awk \
    -v nm="$1" -v st="${2:-}" -v ty="${3:-${LIVE_ANSWER_TYPE:-}}" '
    {
      line = $0
      match(line, /^[ \t]*/); indent = substr(line, 1, RLENGTH)
      line = substr(line, RLENGTH + 1)
      match(line, /[ \t]*·[ \t]*/); sep = substr(line, RSTART, RLENGTH)
      n = split(line, p, /[ \t]*·[ \t]*/)
      if (nm != "") {
        ref = ""
        if (match(p[1], /[ \t]*\[[^]]*\][ \t]*$/)) ref = substr(p[1], RSTART)
        p[1] = nm ref
      }
      if (ty != "" && n >= 2) p[2] = ty
      if (st != "" && n >= 3) p[3] = st
      out = p[1]
      for (i = 2; i <= n; i++) out = out sep p[i]
      print indent out
    }'
}

# live_answer_body <name[:status[:type]]>... -> a whole answer body on stdout.
live_answer_body() {
  _live_answer_template || return 1
  live_answer_self_line
  [ "$#" -gt 0 ] || return 0
  printf '\n'
  live_answer_block_header "$#"
  local spec nm rest st ty
  for spec in "$@"; do
    nm="${spec%%:*}"; rest="${spec#*:}"
    st=""; ty=""
    if [ "$rest" != "$spec" ]; then
      st="${rest%%:*}"
      ty="${rest#*:}"
      [ "$ty" = "$rest" ] && ty=""
    fi
    live_answer_teammate_line "$nm" "$st" "$ty"
  done
}
