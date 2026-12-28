#!/bin/bash
# ceilings.sh — each command's and timed hook's most starts on the timing fixture, each hook's deadline. A count
# rises only when the counter changes, by what that explains, never to admit new cost: wall 142 is its refusal's date.

SC_CEILING="resume=661 card=622 tick=483 watch-cold=633 watch-kept=56 check=135 close=700 ready=113 sitrep=421 wall=142 stop=32 dispatch=308 recorder=6 ruling=2 guard=37 engage=52 opening=13 permission=27 session-start=63"
SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight recorder=execution-recorder ruling=ruling-push guard=canonical-sdlc-governing-skill engage=engage opening=opening-line permission=permission-answer session-start=session-start"
SC_MARGIN_S=3

# sc_deadline <key> -> SC_S, the seconds hooks.json registers for the key's hook (the least, where it is registered
# twice) less the margin; 1 if none. The host enforces that number, so no copy of it is kept.
sc_deadline() {
  local f=" $SC_HOOK_FILE " j="" re
  SC_S=""
  case "$f" in *" $1="*) f="${f#* "$1"=}"; f="${f%% *}" ;; *) return 1 ;; esac
  { IFS= read -r -d '' j < "${BASH_SOURCE[0]%/*}/../../hooks/hooks.json"; } 2>/dev/null
  re="/hooks/$f\\.sh[^}]*\"timeout\": *([0-9]+)"
  while [[ $j =~ $re ]]; do
    [ -n "$SC_S" ] && [ "$SC_S" -le "${BASH_REMATCH[1]}" ] || SC_S="${BASH_REMATCH[1]}"
    j="${j#*"${BASH_REMATCH[0]}"}"
  done
  [ -n "$SC_S" ] && SC_S=$((SC_S - SC_MARGIN_S))
}
