#!/bin/bash
# A fresh model's second opinion on a call, a design or a finished change; each constant is one line, read by sed.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

FIRST_PRINCIPLES='What is the most architecturally elegant solution to this problem, based on first principles? Answer it yourself first, then compare your answer with the proposed design. Object only if the proposal falls short in one of three named ways. It builds something that already exists: name the existing code by file and line. It patches a symptom, or mends the fault at the wrong layer: name the cause left in place. A simpler or more secure design does the same job: name that design, or the hole. If you cannot name it, the proposal passes.'
OPINION_MODEL='claude-opus-5-6'
# Whether an objection that names existing code returns a task at its landing: on only while the eval holds that rule at its mark.
OPINION_RETURNS=on
OPINION_WAIT=90
# A whole design took 98 seconds at the longest of the trial's asks, so it is given twice that; the Step 2 page's timeout outlasts it.
OPINION_WAIT_DESIGN=200
OPINION_RULE_ANSWER='Answer with one JSON object: {"ok": true}, or {"ok": false, "reason": "<two sentences>"}.'
OPINION_RULE_SEARCHED='Search the code by meaning before you answer. Give every objection, numbered in "reason", two sentences each. Either answer also holds "searched": [{"for": "<a rule, value or answer the proposal works out>", "nearest": "<file:line, or none>", "same": <true when the proposal builds again what that place gives, else false>}], one entry for each.'

# A read of a change adds no survey of what stood before it, so the list its author answers can only empty.
OPINION_RULE_CHANGE='Ask the question of the change alone: an earlier read judged the rest. First, does the change close each objection in <open>? Leave one it closes out of "reason", and give one it leaves open again, whole. Then object to each fault the change opens, in a part it changed or in a part that leans on one. Raise nothing else about a part that did not change, however real the fault. The author kept the design over each objection in <kept>: do not raise it again. When none is left open and none is opened, the answer is {"ok": true}.'

# _opinion_arg <fact>: the fact double-quoted for the shell.
_opinion_arg() { local s="${1//\\/\\\\}"; s="${s//\"/\\\"}"; s="${s//\$/\\\$}"; printf '"%s"' "${s//\`/\\\`}"; }

# opinion_handed <design> <requirements>: what a read of a design judges, as its question holds it and as it is kept.
opinion_handed() { printf '%s\n' '<requirements>' "${2-}" '</requirements>' '<design>' "${1-}" '</design>'; }

# opinion_prompt <cause> <decided> <belongs> | --design <design> <requirements> | --change <diff>
#   | --design-change <design> <requirements> <difference> <objections open, or empty> [<objection kept over> <why>]...
# The prompt the eval measures.
opinion_prompt() {
  local cmd form="${1-}" stake='You have no stake in it.'
  case "${1-}" in
    --design) printf '%s\n' "You are giving a second opinion on a design before it is built. $stake The code as it stands is in the current folder. The proposal is the design below, for these requirements."
      opinion_handed "${2-}" "${3-}" ;;
    --design-change) printf '%s\n' "You are giving a second opinion on a change to a design before it is built. $stake The code as it stands is in the current folder. The proposal is the change below, to the design an earlier read judged; the design as it now stands and its requirements come first."
      opinion_handed "${2-}" "${3-}"
      printf '%s\n' '<change>' "${4-}" '</change>' '<open>' "${5:-None: the last read passed the design${6:+, or its author kept it over what that read said}.}" '</open>'
      while [ $# -gt 6 ]; do printf '%s\n' '<kept>' "$6" "The author's reason: $7" '</kept>'; set -- "${@:1:5}" "${@:8}"; done ;;
    --change) printf '%s\n' "You are giving a second opinion on a finished change before it lands. $stake The code as the change leaves it is in the current folder. The proposal is the change below." \
      '<change>' "${2-}" '</change>' ;;
    *) cmd="ruling-call --cause $(_opinion_arg "${1-}") --decided $(_opinion_arg "${2-}") --belongs $(_opinion_arg "${3-}")"
      printf '%s\n' "You are giving a second opinion on a design decision made in the middle of a build. $stake" \
        'The decision is recorded by the shell command in the hook input below: its --cause argument is the problem, its --decided argument is what was decided, and its --belongs argument is where the change goes. You see no code: trust each part the text names to do its whole job, so a gap that part covers is no hole; a cause left standing is one.'
      printf '{"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": %s}}\n' "$(jq -n --arg c "$cmd" '$c')" ;;
  esac
  printf '%s\n' "$FIRST_PRINCIPLES" 'A check switched off where it fails is a symptom patched.' "$OPINION_RULE_ANSWER"
  case "$form" in --design*|--change) printf '%s\n' "$OPINION_RULE_SEARCHED" ;; esac
  [ "$form" != --design-change ] || printf '%s\n' "$OPINION_RULE_CHANGE"
}

# opinion_sum <opinion_prompt's arguments>: the checksum an answer is held at, of the whole question and the model it is put to.
opinion_sum() { local p; p="$(opinion_prompt "$@")"; p="$(printf '%s\n' "$p" "$OPINION_MODEL" | cksum)"; printf '%s' "${p%%[!0-9]*}"; }

# The last object holding ok, wherever prose or a fence stands around it -> answer, reason, cost, existing code, searched.
_OPINION_READ='def answer: split("}") as $c | first(range(($c | length) - 1; 0; -1) as $k | ($c[:$k] | join("}")) + "}" | split("{") as $o
    | range(1; $o | length) as $j | "{" + ($o[$j:] | join("{")) | fromjson? | objects | select(.ok | type == "boolean"));
  ((fromjson? | objects) // {}) | ((.result | strings | answer) // {}) as $a | [$a.searched[]? | objects] as $s
  | [if $a.ok then "pass", "" elif $a.ok == false then "object", ($a.reason // "") else "none", "unreadable reply" end, (.total_cost_usd // ""),
     ([$s[] | select($a.ok == false and .same == true) | .nearest | strings | select(test(":[0-9]"))] | join(" · ")),
     ([$s[] | "\(.for): \(.nearest)"] | join(" · "))]
  | map(tostring | gsub("[[:cntrl:][:space:]]+"; " ") | ltrimstr(" ") | rtrimstr(" ")) | join("\u001f")'

# _opinion_said <answer> <reason> [<secs> <cost> <existing> <searched>]: the answer line and its status.
_opinion_said() {
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "${3:-0}" "$OPINION_MODEL" "${4-}" "${5-}" "${6-}"
  case "$1" in pass) return 0 ;; object) return 1 ;; esac; return 2
}

# opinion_ask <opinion_prompt's arguments>, a form followed by the folder that holds the code:
# <pass|object|none>\t<reason>\t<secs>\t<model>\t<dollars, empty when not known>\t<existing code an objection names>\t<searched>; rc 0, 1, 2.
opinion_ask() {
  local t pid rc start secs ans reason cost has searched dir="" tools="" wait="$OPINION_WAIT"
  case "${1-}" in --design*) wait="$OPINION_WAIT_DESIGN" ;; esac
  case "${1-}" in --design*|--change)
    dir="${2-}"; tools=Read,Grep,Glob; [ -d "$dir" ] || { _opinion_said none 'no folder to read'; return; }; set -- "$1" "${@:3}" ;;
  esac
  command -v claude >/dev/null 2>&1 || { _opinion_said none 'no claude on PATH'; return; }
  command -v jq >/dev/null 2>&1 || { _opinion_said none 'no jq'; return; }
  t="$(mktemp -d)" && mkdir "$t/cwd" && opinion_prompt "$@" > "$t/ask" || { _opinion_said none 'no temporary folder'; return; }
  start=$SECONDS
  # On standard input, because a large change is longer than a command line may be.
  (cd "${dir:-$t/cwd}" && exec claude -p --model "$OPINION_MODEL" --setting-sources "" --tools "$tools" --no-session-persistence \
    --system-prompt 'You answer the question you are given.' --output-format json ${dir:+--strict-mcp-config}) \
    > "$t/out" 2> /dev/null < "$t/ask" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if [ $((SECONDS - start)) -ge "$wait" ]; then
      { kill -TERM "$pid"; sleep 1; kill -KILL "$pid"; wait "$pid"; } 2>/dev/null; rm -rf "$t"
      _opinion_said none "no answer in ${wait}s" "$((SECONDS - start))"; return
    fi
    sleep 0.2
  done
  wait "$pid"; rc=$?; secs=$((SECONDS - start))
  IFS=$'\x1f' read -r ans reason cost has searched <<< "$(jq -Rrs "$_OPINION_READ" "$t/out" 2>/dev/null)"; rm -rf "$t"
  [ "$rc" -eq 0 ] || { _opinion_said none "claude exited $rc" "$secs" "$cost"; return; }
  _opinion_said "${ans:-none}" "$reason" "$secs" "$cost" "$has" "$searched"
}
