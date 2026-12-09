#!/bin/bash
# ceilings.sh — each command's and timed hook's most program starts on the timing fixture, and each hook's limit, read
# by doctor.sh and the walls' deadline. A count moves up only when the counter changes, by what that change explains, never to
# admit new cost: wall 142 is the date its refusal's log line starts under the hook's own shell.

SC_CEILING="resume=661 card=622 tick=483 watch-cold=633 watch-kept=56 check=135 close=1011 ready=113 sitrep=421 wall=142 stop=32 dispatch=308 recorder=6 ruling=2 guard=37 engage=52 opening=13 permission=27 session-start=63"
SC_DESIGN="resume=500 card=300 tick=300 watch-cold=300 watch-kept=40 check=300 close=300 ready=300 sitrep=300"
SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight recorder=execution-recorder ruling=ruling-push guard=canonical-sdlc-governing-skill engage=engage opening=opening-line permission=permission-answer session-start=session-start"
# Seconds; hooks/hooks.json registers the same for the host.
SC_LIMIT="wall=14 stop=10 dispatch=25 recorder=10 ruling=10 guard=10 engage=10 opening=10 permission=10 session-start=10"
SC_MARGIN_S=3

# sc_deadline <key> -> SC_S, the key's limit less the margin; 1 when it has none.
sc_deadline() {
  local w
  for w in $SC_LIMIT; do [ "${w%=*}" != "$1" ] || { SC_S=$(( ${w#*=} - SC_MARGIN_S )); return 0; }; done
  return 1
}
