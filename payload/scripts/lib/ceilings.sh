#!/bin/bash
# ceilings.sh — the most programs each command and timed hook may start on the timing fixture, and each timed hook's
# limit, margin and start budget, read by tests/speed-ceiling.test.sh, by doctor.sh and by each wall's deadline, so it
# ships with the payload. A count is lowered by a row that removes starts, never raised to hide a miss. Sourced;
# defines five variables and two functions, and starts no program.

SC_CEILING="resume=758 card=706 tick=571 watch-cold=647 watch-kept=56 check=193 close=1018 ready=116 sitrep=452 wall=169 stop=55 dispatch=310 recorder=6 ruling=2 guard=39 engage=52 opening=13 permission=27 session-start=67"
# SC_DESIGN: each command's design number; a hook's is its start budget, sc_budget below.
SC_DESIGN="resume=500 card=300 tick=300 watch-cold=300 watch-kept=40 check=300 close=300 ready=300 sitrep=300"
SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight recorder=execution-recorder ruling=ruling-push guard=canonical-sdlc-governing-skill engage=engage opening=opening-line permission=permission-answer session-start=session-start"
# SC_LIMIT: each timed hook's limit in seconds; hooks/hooks.json registers the same, for the host that cancels at it.
SC_LIMIT="wall=14 stop=10 dispatch=25 recorder=10 ruling=10 guard=10 engage=10 opening=10 permission=10 session-start=10"
# The seconds a hook leaves for the host's start and its own last work, and one start's cost on a slow machine.
SC_MARGIN_S=3
SC_MS_PER_START=60

# sc_deadline <key> -> 0 with SC_S set to the key's limit less the margin, in seconds; 1 when the key has no limit.
sc_deadline() {
  local w
  for w in $SC_LIMIT; do [ "${w%=*}" != "$1" ] || { SC_S=$(( ${w#*=} - SC_MARGIN_S )); return 0; }; done
  return 1
}

# sc_budget <key> [<microseconds a start>] -> the starts that fit inside the key's deadline, at SC_MS_PER_START unless
# a cost is given; 1 when the key has no limit.
sc_budget() { sc_deadline "$1" && echo $(( SC_S * 1000000 / ${2:-$(( SC_MS_PER_START * 1000 ))} )); }
