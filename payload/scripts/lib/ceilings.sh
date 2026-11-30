#!/bin/bash
# ceilings.sh — each command's and timed hook's most program starts on the timing fixture, and each hook's limit, read
# by tests/speed-ceiling.test.sh, doctor.sh and the walls' deadline. A count is lowered, never raised to hide a miss.

SC_CEILING="resume=758 card=706 tick=571 watch-cold=647 watch-kept=56 check=193 close=1018 ready=116 sitrep=452 wall=169 stop=55 dispatch=310 recorder=6 ruling=2 guard=39 engage=52 opening=13 permission=27 session-start=67"
SC_DESIGN="resume=500 card=300 tick=300 watch-cold=300 watch-kept=40 check=300 close=300 ready=300 sitrep=300"
SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight recorder=execution-recorder ruling=ruling-push guard=canonical-sdlc-governing-skill engage=engage opening=opening-line permission=permission-answer session-start=session-start"
# Seconds; hooks/hooks.json registers the same for the host.
SC_LIMIT="wall=14 stop=10 dispatch=25 recorder=10 ruling=10 guard=10 engage=10 opening=10 permission=10 session-start=10"
SC_MARGIN_S=3
SC_MS_PER_START=60

# sc_deadline <key> -> SC_S, the key's limit less the margin; 1 when it has none.
sc_deadline() {
  local w
  for w in $SC_LIMIT; do [ "${w%=*}" != "$1" ] || { SC_S=$(( ${w#*=} - SC_MARGIN_S )); return 0; }; done
  return 1
}

# sc_budget <key> [<µs a start>] -> the starts that fit in its deadline.
sc_budget() { sc_deadline "$1" && echo $(( SC_S * 1000000 / ${2:-$(( SC_MS_PER_START * 1000 ))} )); }
