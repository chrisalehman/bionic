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
# Sourced, never executed; it defines two variables and starts nothing.

SC_CEILING="resume=1862 card=2078 tick=1284 watch-cold=1393 watch-kept=100 check=269 close=2071 ready=608 sitrep=664 wall=249 stop=123 dispatch=343 recorder=6 ruling=2 guard=50 engage=70 opening=13 permission=38 session-start=94"
SC_HOOK_FILE="wall=bash-walls stop=stop dispatch=dispatch-preflight recorder=execution-recorder ruling=ruling-push guard=canonical-sdlc-governing-skill engage=engage opening=opening-line permission=permission-answer session-start=session-start"
