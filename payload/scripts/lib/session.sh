# payload/scripts/lib/session.sh — the one session-id function. The environment's `$CLAUDE_CODE_SESSION_ID` is
# primary and a payload's `session_id` only a witness, so a divergence is reported once, here.
#
# `session_id [payload_sid]`
#   env set, payload_sid empty or equal -> the env value, exit 0, silent.
#   env set, payload_sid different      -> the env value, exit 0; stderr:
#       session-id: payload <payload_sid> ≠ env <env_sid> — using env
#   env unset, payload_sid set          -> payload_sid, exit 0; stderr:
#       session-id: env unset — using payload
#   both empty                          -> nothing, exit 1; stderr:
#       session-id: no session id in env or payload
# Sourcing prints nothing and only defines the function.

session_id() {
  local payload_sid="${1:-}"
  local env_sid="${CLAUDE_CODE_SESSION_ID:-}"

  if [ -n "$env_sid" ]; then
    if [ -n "$payload_sid" ] && [ "$payload_sid" != "$env_sid" ]; then
      echo "session-id: payload ${payload_sid} ≠ env ${env_sid} — using env" >&2
    fi
    echo "$env_sid"
    return 0
  fi

  if [ -n "$payload_sid" ]; then
    echo "session-id: env unset — using payload" >&2
    echo "$payload_sid"
    return 0
  fi

  echo "session-id: no session id in env or payload" >&2
  return 1
}
