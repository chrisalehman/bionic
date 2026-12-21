#!/bin/bash
# payload/scripts/lib/fold.sh — one composition rule for a multi-check event:
#   any block is a block · all reasons print · blocks before advisories
# bionic_fold runs each named function in the caller's shell, in order, with the event as argument.
# A folded function stages its words, returns its verdict, and never calls `exit`:
#   fold_block <mode> <verb> <fact> <fix> <detail>   then return 2
#   fold_advise <text>                               then return 1
#   fold_ask <words>                                 then return 3
#   (stage nothing)                                  then return 0
# Text staged under a 0 is discarded. One blocker renders through `refuse` as it would alone.
# An ask is Claude Code's own prompt, `permissionDecision: "ask"`; asks join in order, and a block beside one blocks.
# BIONIC_FOLD_ASKED is 1 when the fold printed one.
# BIONIC_DUTY names the function running, then bionic_fold itself while it renders, so a deadline's handler can say what
# the time ran out in.
# [WALL: tests/fold.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need refuse.sh refuse

fold_block() {
  _BF_PEND_MODE="${1:-}"
  _BF_PEND_VERB="${2:-}"
  _BF_PEND_FACT="${3:-}"
  _BF_PEND_FIX="${4:-}"
  _BF_PEND_DETAIL="${5:-}"
}

fold_advise() {
  if [ -z "${_BF_PEND_ADVICE:-}" ]; then
    _BF_PEND_ADVICE="${1:-}"
  else
    _BF_PEND_ADVICE="$_BF_PEND_ADVICE
${1:-}"
  fi
}

# fold_context <text>: stage a model-facing advisory; all of them ride one JSON object.
fold_context() {
  if [ -z "${_BF_PEND_CONTEXT:-}" ]; then
    _BF_PEND_CONTEXT="${1:-}"
  else
    _BF_PEND_CONTEXT="$_BF_PEND_CONTEXT

${1:-}"
  fi
}

# fold_ask <words>: stage the words of the person's prompt.
fold_ask() {
  _BF_PEND_ASK="${1:-}"
}

# fold_update_input <json-object>: stage a rewrite of tool_input, applied only if nothing blocked.
fold_update_input() {
  _BF_PEND_UPDATED_INPUT="${1:-}"
}

_fold_clear_pending() {
  _BF_PEND_MODE=""; _BF_PEND_VERB=""; _BF_PEND_FACT=""
  _BF_PEND_FIX=""; _BF_PEND_DETAIL=""; _BF_PEND_ADVICE=""; _BF_PEND_CONTEXT=""
  _BF_PEND_UPDATED_INPUT=""; _BF_PEND_ASK=""
}

# _fold_emit_context <event> <context> [<updated-input-json> [<ask words>]] -> one hookSpecificOutput object, by jq.
_fold_emit_context() {
  local _e="${1:-}" _c="${2:-}" _u="${3:-}" _a="${4:-}"
  if [ -n "$_a" ]; then
    jq -n --arg e "$_e" --arg c "$_c" --arg a "$_a" --arg u "${_u:-null}" \
      '{hookSpecificOutput:({hookEventName:$e,permissionDecision:"ask",permissionDecisionReason:$a}
        + (if $c == "" then {} else {additionalContext:$c} end)
        + (($u | fromjson) as $v | if $v == null then {} else {updatedInput:$v} end))}' 2>/dev/null
  elif [ -n "$_u" ]; then
    if [ -n "$_c" ]; then
      jq -n --arg e "$_e" --arg c "$_c" --argjson u "$_u" \
        '{hookSpecificOutput:{hookEventName:$e,additionalContext:$c,updatedInput:$u}}' 2>/dev/null
    else
      jq -n --arg e "$_e" --argjson u "$_u" \
        '{hookSpecificOutput:{hookEventName:$e,updatedInput:$u}}' 2>/dev/null
    fi
  else
    jq -n --arg e "$_e" --arg c "$_c" \
      '{hookSpecificOutput:{hookEventName:$e,additionalContext:$c}}' 2>/dev/null
  fi
}

# bionic_fold <event> <fn>... -> the exit status of the chosen refusal channel, or 0 if none blocked.
bionic_fold() {
  local _event="${1:-}"
  shift 2>/dev/null || :

  BIONIC_FOLD_BLOCKS=0
  BIONIC_FOLD_MODES=""
  BIONIC_FOLD_MODE=""
  BIONIC_FOLD_VERB=""
  BIONIC_FOLD_FACT=""
  BIONIC_FOLD_FIX=""
  BIONIC_FOLD_DETAIL=""
  BIONIC_FOLD_ADVICE=""
  BIONIC_FOLD_CONTEXT=""
  BIONIC_FOLD_UPDATED_INPUT=""
  BIONIC_FOLD_LINES=""
  BIONIC_FOLD_ASK=""
  BIONIC_FOLD_ASKED=0

  local _fn _rc _m _errf _out _rrc _ctx _bline _bi _own _i _pick
  local -a _FB_MODE _FB_VERB _FB_FACT _FB_FIX _FB_DETAIL
  for _fn in "$@"; do
    _fold_clear_pending
    BIONIC_DUTY="$_fn"
    "$_fn" "$_event"
    _rc=$?

    case "$_rc" in
      2)
        BIONIC_FOLD_BLOCKS=$((BIONIC_FOLD_BLOCKS + 1))
        BIONIC_FOLD_MODES="${BIONIC_FOLD_MODES}${BIONIC_FOLD_MODES:+ }${_BF_PEND_MODE}"
        while [ -n "$_BF_PEND_DETAIL" ] && [ "${_BF_PEND_DETAIL%$'\n'}" != "$_BF_PEND_DETAIL" ]; do
          _BF_PEND_DETAIL="${_BF_PEND_DETAIL%$'\n'}"
        done
        _bi=$((BIONIC_FOLD_BLOCKS - 1))
        _FB_MODE[$_bi]="$_BF_PEND_MODE"; _FB_VERB[$_bi]="$_BF_PEND_VERB"
        _FB_FACT[$_bi]="$_BF_PEND_FACT"; _FB_FIX[$_bi]="$_BF_PEND_FIX"; _FB_DETAIL[$_bi]="$_BF_PEND_DETAIL"
        ;;
      1) : ;;
      3)
        [ -z "$_BF_PEND_ASK" ] || BIONIC_FOLD_ASK="${BIONIC_FOLD_ASK}${BIONIC_FOLD_ASK:+ }${_BF_PEND_ASK}" ;;
      *) _fold_clear_pending ;;
    esac

    if [ "$_rc" -ge 1 ] && [ "$_rc" -le 3 ]; then
      if [ -n "${_BF_PEND_ADVICE:-}" ]; then
        if [ -z "$BIONIC_FOLD_ADVICE" ]; then
          BIONIC_FOLD_ADVICE="$_BF_PEND_ADVICE"
        else
          BIONIC_FOLD_ADVICE="$BIONIC_FOLD_ADVICE
$_BF_PEND_ADVICE"
        fi
      fi
      if [ -n "${_BF_PEND_CONTEXT:-}" ]; then
        if [ -z "$BIONIC_FOLD_CONTEXT" ]; then
          BIONIC_FOLD_CONTEXT="$_BF_PEND_CONTEXT"
        else
          BIONIC_FOLD_CONTEXT="$BIONIC_FOLD_CONTEXT

$_BF_PEND_CONTEXT"
        fi
      fi
      if [ -n "${_BF_PEND_UPDATED_INPUT:-}" ]; then
        BIONIC_FOLD_UPDATED_INPUT="$_BF_PEND_UPDATED_INPUT"
      fi
    fi
  done
  BIONIC_DUTY=bionic_fold
  _fold_clear_pending

  # An ask whose prompt cannot be written refuses: what it guards cannot be taken back.
  _out=""
  if [ "$BIONIC_FOLD_BLOCKS" -eq 0 ] && [ -n "$BIONIC_FOLD_ASK" ]; then
    _out=$(_fold_emit_context "$_event" "$BIONIC_FOLD_CONTEXT" "$BIONIC_FOLD_UPDATED_INPUT" "$BIONIC_FOLD_ASK")
    if [ -z "$_out" ]; then
      BIONIC_FOLD_BLOCKS=1; BIONIC_FOLD_MODES=exit2
      _FB_MODE[0]=exit2; _FB_VERB[0]=command; _FB_FACT[0]="no prompt could be written"
      _FB_FIX[0]="run it yourself"; _FB_DETAIL[0]="$BIONIC_FOLD_ASK"
    fi
  fi

  if [ "$BIONIC_FOLD_BLOCKS" -eq 0 ]; then
    if [ -n "$BIONIC_FOLD_ASK" ]; then
      BIONIC_FOLD_ASKED=1
    elif [ -n "$BIONIC_FOLD_CONTEXT" ] || [ -n "$BIONIC_FOLD_UPDATED_INPUT" ]; then
      _out=$(_fold_emit_context "$_event" "$BIONIC_FOLD_CONTEXT" "$BIONIC_FOLD_UPDATED_INPUT")
      if [ -n "$_out" ]; then
        :
      else
        BIONIC_FOLD_ADVICE="${BIONIC_FOLD_ADVICE}${BIONIC_FOLD_ADVICE:+
}$BIONIC_FOLD_CONTEXT"
      fi
    fi
    [ -n "$_out" ] && printf '%s\n' "$_out"
    [ -n "$BIONIC_FOLD_ADVICE" ] && printf '%s\n' "$BIONIC_FOLD_ADVICE" >&2
    return 0
  fi

  # The first blocker whose mode carries the person's fix (else the first) owns verb, fact and fix;
  # with several, the channel is the first candidate mode whose `model_only` cell carries detail.
  _own=""
  for (( _i = 0; _i < BIONIC_FOLD_BLOCKS; _i++ )); do
    if [ "$(refuse_channel "${_FB_MODE[$_i]}" whose 2>/dev/null)" = person ]; then _own="$_i"; break; fi
  done
  _pick=person; [ -n "$_own" ] || { _own=0; _pick=any; }
  BIONIC_FOLD_MODE="${_FB_MODE[$_own]}"
  BIONIC_FOLD_VERB="${_FB_VERB[$_own]}"
  BIONIC_FOLD_FACT="${_FB_FACT[$_own]}"
  BIONIC_FOLD_FIX="${_FB_FIX[$_own]}"
  if [ "$BIONIC_FOLD_BLOCKS" -gt 1 ] \
     && [ "$(refuse_channel "$BIONIC_FOLD_MODE" model_only 2>/dev/null || echo no)" != "yes" ]; then
    for (( _i = 0; _i < BIONIC_FOLD_BLOCKS; _i++ )); do
      [ "$_pick" = any ] || [ "$(refuse_channel "${_FB_MODE[$_i]}" whose 2>/dev/null)" = person ] || continue
      if [ "$(refuse_channel "${_FB_MODE[$_i]}" model_only 2>/dev/null || echo no)" = "yes" ]; then
        BIONIC_FOLD_MODE="${_FB_MODE[$_i]}"
        break
      fi
    done
  fi

  for (( _i = 0; _i < BIONIC_FOLD_BLOCKS; _i++ )); do
    _m="${_FB_DETAIL[$_i]}"
    if [ "$_i" != "$_own" ]; then
      _bline="bionic: ${_FB_VERB[$_i]} refused — ${_FB_FACT[$_i]} (${_FB_FIX[$_i]})"
      BIONIC_FOLD_LINES="${BIONIC_FOLD_LINES}${BIONIC_FOLD_LINES:+
}${_bline}"
      _m="${_bline}${_m:+

$_m}"
    fi
    [ -n "$_m" ] || continue
    BIONIC_FOLD_DETAIL="${BIONIC_FOLD_DETAIL}${BIONIC_FOLD_DETAIL:+

}$_m"
  done

  # `refuse` does not return: run it in a subshell and replay stdout, then stderr, unchanged.
  # [WALL: tests/fold.test.sh §14, §15]
  _errf="$(mktemp "${TMPDIR:-/tmp}/bionic-fold.XXXXXX" 2>/dev/null)" || _errf=""
  if [ -n "$_errf" ]; then
    _out=$(refuse "$BIONIC_FOLD_MODE" "$BIONIC_FOLD_VERB" "$BIONIC_FOLD_FACT" \
                  "$BIONIC_FOLD_FIX" "$BIONIC_FOLD_DETAIL" 2>"$_errf")
    _rrc=$?
    [ -n "$_out" ] && printf '%s\n' "$_out"
    [ -s "$_errf" ] && cat "$_errf" >&2
    rm -f "$_errf" 2>/dev/null
  else
    _out=$(refuse "$BIONIC_FOLD_MODE" "$BIONIC_FOLD_VERB" "$BIONIC_FOLD_FACT" \
                  "$BIONIC_FOLD_FIX" "$BIONIC_FOLD_DETAIL")
    _rrc=$?
    [ -n "$_out" ] && printf '%s\n' "$_out"
  fi

  # A later blocker's line goes to stderr only where no reader receives the composed detail.
  if [ -n "$BIONIC_FOLD_LINES" ] \
     && [ "${BIONIC_WALL_VERBOSE:-}" != "1" ] \
     && [ "$(refuse_channel "$BIONIC_FOLD_MODE" model_only 2>/dev/null || echo no)" != "yes" ] \
     && [ "$(refuse_channel "$BIONIC_FOLD_MODE" detail_to_user 2>/dev/null || echo no)" != "yes" ]; then
    printf '%s\n' "$BIONIC_FOLD_LINES" >&2
  fi

  # A refusal that wrote stdout keeps it: a second JSON document would make it unparseable.
  if [ -n "$BIONIC_FOLD_CONTEXT" ]; then
    _ctx=""
    [ -z "$_out" ] && _ctx=$(_fold_emit_context "$_event" "$BIONIC_FOLD_CONTEXT")
    if [ -n "$_ctx" ]; then
      printf '%s\n' "$_ctx"
    else
      BIONIC_FOLD_ADVICE="${BIONIC_FOLD_ADVICE}${BIONIC_FOLD_ADVICE:+
}$BIONIC_FOLD_CONTEXT"
    fi
  fi
  [ -n "$BIONIC_FOLD_ADVICE" ] && printf '%s\n' "$BIONIC_FOLD_ADVICE" >&2
  return "$_rrc"
}
