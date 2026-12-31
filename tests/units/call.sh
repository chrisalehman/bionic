#!/bin/bash
# tests/units/call.sh — the shell's side of a comparison. compare.ts writes a file of calls for each start of the shell, and
# that file loads this one first. Every name here begins with `_call_`, so none can stand for one of bionic's. Bash 3.2.

# _call_take < <script> -> its functions without its own lines, which would run it; rc 1 when one has no end. A definition
# ends at the margin where bash can read it whole: a brace at the margin may stand in a here-document or an awk program.
# One that holds others at the margin defines them only when it runs, so they are taken out of it too.
_call_take() {
  local line text="" head='[A-Za-z_][A-Za-z0-9_]*\(\)[[:space:]]*[{(]'
  while IFS= read -r line || [ -n "$line" ]; do
    if [ -n "$text" ]; then
      text="$text"$'\n'"$line"
      case "$line" in '}'*|')'*) ;; *) continue ;; esac
    else
      [[ "$line" =~ ^$head ]] || continue
      text="$line"
    fi
    eval "$text" 2>/dev/null || continue
    [[ ! "$text" =~ $'\n'$head ]] || _call_take <<< "${text#*$'\n'}"
    text=""
  done
  [ -z "$text" ]
}

# _call_state -> what the shell holds, each text ended by NUL: the folder, IFS, the options, the exported names, then for
# each variable its name, how many values it has, and the values. It changes options, so it runs in a subshell.
_call_state() {
  local _call_o="" _call_n
  for _call_n in pipefail nounset noglob; do shopt -qo "$_call_n" && _call_o="$_call_o $_call_n"; done
  shopt -q nocasematch && _call_o="$_call_o nocasematch"
  printf '%s\0' "$PWD" "$IFS" "$_call_o"
  set +uf; shopt -u nocasematch; IFS=$' \t\n'
  printf '%s\0' "$(compgen -e)"
  for _call_n in $(compgen -v); do
    case "$_call_n" in _|_call_*|BASH*|COMP_*|DIRSTACK|EPOCH*|FUNCNAME|GROUPS|HISTCMD|LINENO|OLDPWD|PIPESTATUS|PPID|PWD|RANDOM|SECONDS|SHELLOPTS|SHLVL|SRANDOM) continue ;; esac
    eval "printf '%s\\0' $_call_n \"\${#$_call_n[@]}\" \"\${$_call_n[@]}\""
  done
}

# _call_loaded <file> -> the shell before any call: its id, its version, the files its functions came from, and its state.
_call_loaded() {
  local _call_f
  _call_f="$(compgen -A function)"
  ( printf '%s\0' "$$" "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}" "$(shopt -s extdebug; declare -F $_call_f)"; _call_state ) > "$1"
}

# _call_end <status> <file> -> ends the subshell of a call that came back, its state written; one that ended writes none.
_call_end() {
  trap -p >| "$2.traps"
  ( _call_state ) >| "$2.after"
  exit "$1"
}

# _call_clock <epoch> -> `printf '%(…)T' … -1` tells that second. Bash 3.2 has no such form, and asks the stand-in `date`.
_call_clock() {
  _call_at="$1"
  printf() {
    if [ "$1" = -v ] && [ "${4:-}" = -1 ]; then builtin printf -v "$2" "$3" "$_call_at"; else builtin printf "$@"; fi
  }
}
