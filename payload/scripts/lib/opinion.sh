#!/bin/bash
# payload/scripts/lib/opinion.sh — the second opinion on a design call, in the layout tests/opinion-exam/ measures.
# Each constant is one single-quoted line, so render.sh can read FIRST_PRINCIPLES by sed.
#   opinion_prompt <cause> <decided> <belongs>  the prompt text, six lines
#   opinion_ask <cause> <decided> <belongs>     `<pass|object|none>\t<reason>\t<secs>\t<model>`; rc 0 pass, 1 object, 2 none
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

FIRST_PRINCIPLES='Is this the most architecturally elegant solution based on first principles? Simplicity and maintainability count for more than cleverness. Fails when the change works around a cause it could remove; a failing answer names the simpler design.'
OPINION_MODEL='claude-opus-5-5'
OPINION_WAIT=90
OPINION_RULE_OBJECT='Object only when the decision leaves its stated cause in place and works around it; a different design you would prefer is not an objection.'
OPINION_RULE_ANSWER='Answer {"ok": true} when the decision removes its cause. Otherwise answer {"ok": false, "reason": "<two sentences: the simpler design that removes the cause, and what it removes>"}.'

# The facts are the arguments of a recording command in a hook input, the layout measured to pass clean designs where
# plain facts drew objections; each is double-quoted, as measured, and reads back exact.
_opinion_arg() { local s="${1//\\/\\\\}"; s="${s//\"/\\\"}"; s="${s//\$/\\\$}"; printf '"%s"' "${s//\`/\\\`}"; }

opinion_prompt() {
  local cmd
  cmd="ruling-call --cause $(_opinion_arg "${1-}") --decided $(_opinion_arg "${2-}") --belongs $(_opinion_arg "${3-}")"
  printf '%s\n' 'You are giving a second opinion on a design decision made in the middle of a build. You have no stake in it.' \
    'The decision is recorded by the shell command in the hook input below: its --cause argument is the problem, its --decided argument is what was decided, and its --belongs argument is where the change goes.'
  printf '{"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": %s}}\n' "$(jq -n --arg c "$cmd" '$c')"
  printf '%s\n' "$FIRST_PRINCIPLES" "$OPINION_RULE_OBJECT" "$OPINION_RULE_ANSWER"
}

# The reply's answer is the last {…} holding a boolean ok, wherever prose or a fence puts it; its reason is kept on
# one line so the answer stays one line of four fields.
_OPINION_READ='[.result | strings | scan("\\{[^{}]*\\}") | fromjson? | objects | select(.ok | type == "boolean")] | last
  | if . == null then empty elif .ok then "pass\t" else "object\t" + ((.reason // "") | tostring | gsub("\\s+"; " ") | sub("^ "; "") | sub(" $"; "")) end'

_opinion_none() { printf 'none\t%s\t%s\t%s\n' "$1" "${2:-0}" "$OPINION_MODEL"; return 2; }

opinion_ask() {
  local t pid rc start secs got
  command -v claude >/dev/null 2>&1 || { _opinion_none 'no claude on PATH'; return; }
  command -v jq >/dev/null 2>&1 || { _opinion_none 'no jq'; return; }
  t="$(mktemp -d)" && mkdir "$t/cwd" || { _opinion_none 'no temporary folder'; return; }
  start=$SECONDS
  (cd "$t/cwd" && exec claude -p --model "$OPINION_MODEL" --setting-sources "" --tools "" --no-session-persistence \
    --system-prompt 'You answer the question you are given.' --output-format json "$(opinion_prompt "$@")") \
    > "$t/out" 2> /dev/null < /dev/null &
  pid=$!
  # macOS ships no timeout: the wait is a poll, and an ask past it is killed.
  while kill -0 "$pid" 2>/dev/null; do
    if [ $((SECONDS - start)) -ge "$OPINION_WAIT" ]; then
      # The shell's own "Terminated" notice for the killed job is not the caller's to read.
      { kill -TERM "$pid"; sleep 1; kill -KILL "$pid"; wait "$pid"; } 2>/dev/null; rm -rf "$t"
      _opinion_none "no answer in ${OPINION_WAIT}s" "$((SECONDS - start))"; return
    fi
    sleep 1
  done
  wait "$pid"; rc=$?; secs=$((SECONDS - start))
  got="$(jq -r "$_OPINION_READ" "$t/out" 2>/dev/null)"; rm -rf "$t"
  [ "$rc" -eq 0 ] || { _opinion_none "claude exited $rc" "$secs"; return; }
  case "$got" in
    pass$'\t'*) printf '%s\t%s\t%s\n' "$got" "$secs" "$OPINION_MODEL"; return 0 ;;
    object$'\t'*) printf '%s\t%s\t%s\n' "$got" "$secs" "$OPINION_MODEL"; return 1 ;;
  esac
  _opinion_none 'unreadable reply' "$secs"
}
