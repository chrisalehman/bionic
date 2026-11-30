#!/bin/bash
# hooks/opening-line.sh — on the method's invocation (the typed command, or the model's Skill call), prints
# `{"systemMessage": "<version.sh line>"}`: shown to the person, never to the model's context. The name test
# is engage.sh's. Exit 0 on every path: a missing or failing version command prints nothing.
# [WALL: tests/opening-line.test.sh]

set -u

command -v jq >/dev/null 2>&1 || exit 0

INPUT="$(cat)"
_jq() { printf '%s' "$INPUT" | jq -r "$1 // empty" 2>/dev/null; }

NAME=""
case "$(_jq '.hook_event_name')" in
  UserPromptExpansion) NAME="$(_jq '.command_name')" ;;
  PreToolUse)
    [ "$(_jq '.tool_name')" = "Skill" ] || exit 0
    NAME="$(_jq '.tool_input.skill')"
    ;;
  *) exit 0 ;;
esac
case "${NAME#/}" in
  canonical-sdlc|bionic:canonical-sdlc) ;;
  *) exit 0 ;;
esac

_ol_dir="$(dirname "$0")"
_ol_version="$_ol_dir/../scripts/version.sh"
[ -f "$_ol_version" ] || _ol_version="$_ol_dir/../payload/scripts/version.sh"
[ -f "$_ol_version" ] || exit 0

# Run from the session's cwd: version.sh reads the project from it.
LINE="$(bash "$_ol_version" 2>/dev/null)" || exit 0
[ -n "$LINE" ] || exit 0
jq -nc --arg l "$LINE" '{systemMessage: $l}' 2>/dev/null
exit 0
