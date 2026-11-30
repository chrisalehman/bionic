#!/bin/bash
# ceilings.sh — THE CEILINGS: the most programs each command and each timed hook may start on the timing fixture.
#
# One table, and it ships with the payload because two readers want it: tests/speed-ceiling.test.sh holds each command
# to its line, and doctor.sh multiplies each hook's line by what a program start costs on this machine and names the hook
# whose limit that overruns. An installed plugin carries no tests/, so the table cannot live in the suite.
#
# SC_CEILING is `name=count` words. A hook's design number is (its limit in hooks/hooks.json less 3 s) over 60 ms, and a
# row that removes starts lowers its own line; a line is never raised to hide a miss. Counts are of the fixture, which
# starts fewer programs than a long real run does.
#
# SC_HOOK_FILE names the hook of each name that has a registered limit, as its file's basename in hooks/. A name with
# none (the commands, the watcher's passes) has no limit to overrun and is not read by doctor.
#
# Sourced, never executed; it defines three variables and starts nothing.

SC_CEILING="resume=758 card=706 tick=574 watch-cold=647 watch-kept=56 check=193 close=1018 ready=116 sitrep=452 wall=169 stop=55 dispatch=310 recorder=6 ruling=2 guard=39 engage=52 opening=13 permission=27 session-start=67"
# SC_DESIGN is the design's number for each command: 300, 500 for resume, 40 for the watcher's kept pass. A line above its
# design number is a named miss the suite prints with both numbers; a hook's design number is derived from its limit.
SC_DESIGN="resume=500 card=300 tick=300 watch-cold=300 watch-kept=40 check=300 close=300 ready=300 sitrep=300"
SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight recorder=execution-recorder ruling=ruling-push guard=canonical-sdlc-governing-skill engage=engage opening=opening-line permission=permission-answer session-start=session-start"
