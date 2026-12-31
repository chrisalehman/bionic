#!/bin/bash
# tests/units/call.sh — the shell's side of a comparison. compare.ts writes a file of calls for each start of the shell, and
# that file loads this one first. Every name here begins with `_call_`, so none can stand for one of bionic's. Bash 3.2.
#   . call.sh <mark>
# All calls of one start answer in three files, handed over open as 3, 4 and 5 and kept as 17 (output), 18 (error) and 19
# (state), numbers no function uses. The mark and the call's number tell the answers apart. Opening a file for each would
# cost more than the call itself.
_call_mark="$1"
exec 17>&3 18>&4 19>&5 3>&- 4>&- 5>&-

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
    eval "printf '%s\\0' $_call_n \"\${#${_call_n}[@]}\" \"\${${_call_n}[@]}\""
  done
}

# _call_from -> a line for each function the shell holds: its name, its line and its file. The subshell keeps its options here.
_call_from() ( set +uf; IFS=$' \t\n'; shopt -s extdebug; declare -F $(compgen -A function) )

# _call_loaded <file> -> the shell before any call: its id, its version, the files its functions came from, and its state.
_call_loaded() {
  ( printf '%s\0' "$$" "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}" "$(_call_from)"; _call_state ) > "$1"
}

# _call_callee <function> <argument…> -> the function, called as its translation is. One that sets the variable its first
# argument names gives the value back there, so it is handed a name of this file's and the value is printed.
_call_callee() {
  case "$(declare -f "$1")" in *'printf -v "$1"'*) ;; *) "$@"; return ;; esac
  local _call_value="" _call_name="$1"
  shift
  "$_call_name" _call_value "$@"
  set -- "$?"
  builtin printf '%s' "$_call_value"
  return "$1"
}

# _call_end <status> <number> [from] -> ends the subshell of a call that came back: its traps, the files of its functions
# where they are asked for, and its state are written. A call that ended the script never comes here, and so has no state.
_call_end() {
  { printf '%s\0' "$_call_mark$2 after"; trap -p; printf '\0'; [ -z "${3:-}" ] || _call_from; printf '\0'; ( _call_state ); } >&19
  exit "$1"
}
# _call_done <status> <number> -> after the subshell of every call: its status, and the end of what it printed.
_call_done() {
  printf '%s\0' "$_call_mark$2 status" "$1" >&19
  printf '%s' "$_call_mark$2 " >&17
  printf '%s' "$_call_mark$2 " >&18
}

# _call_clock <epoch> -> `printf '%(…)T' … -1` tells that second. Bash 3.2 has no such form, and asks the stand-in `date`.
_call_clock() {
  _call_at="$1"
  printf() {
    if [ "$1" = -v ] && [ "${4:-}" = -1 ]; then builtin printf -v "$2" "$3" "$_call_at"; else builtin printf "$@"; fi
  }
}
