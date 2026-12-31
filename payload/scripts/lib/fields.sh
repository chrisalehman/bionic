#!/bin/bash
# payload/scripts/lib/fields.sh — the one reading of a record line's `|` fields, each by name: the first
# `<key>=` after the shape is its value. line_ev() is `ev=` of a `line/v1|` or `run/v1|` line; line_kv(k);
# line_kv_of(l, k) of a line in a variable; in the shell line_field_v reads one key and line_fields_v several.
_LINE_FIELDS_AWK='
function line_kv(k,   i) { for (i = 2; i <= NF; i++) if (index($i, k "=") == 1) return substr($i, length(k) + 2); return "" }
function line_kv_of(l, k,   i, n, p) { n = split(l, p, "|"); for (i = 2; i <= n; i++) if (index(p[i], k "=") == 1) return substr(p[i], length(k) + 2); return "" }
function line_ev() { return (substr($0, 1, 8) == "line/v1|" || substr($0, 1, 7) == "run/v1|") ? line_kv("ev") : "" }
'
line_value() {  # <one record line> <key> -> the value of its field <key>, through line_kv
  printf '%s\n' "$1" | awk -F'|' -v k="$2" "$_LINE_FIELDS_AWK"'{ print line_kv(k); exit }'
}

# In builtins, walking every field, the first too; a newline splits as `|` does.
line_field_v() {  # <var> <line> <key>; status 1 when no field carries <key>
  local _lfv_rest="${2:-}" _lfv_f _lfv_nl=$'\n'
  _lfv_rest="${_lfv_rest//$_lfv_nl/|}|"
  while [ -n "$_lfv_rest" ]; do
    _lfv_f="${_lfv_rest%%|*}"; _lfv_rest="${_lfv_rest#*|}"
    case "$_lfv_f" in "${3}="*) printf -v "$1" '%s' "${_lfv_f#"${3}="}"; return 0 ;; esac
  done
  printf -v "$1" '%s' ''
  return 1
}
# line_field_v's rule for several keys in one walk, split as words so it starts no program and no temporary file.
# <prefix><key> stays unset when no field carries <key>. A caller that holds them as locals unsets them before each
# call: bash drops a caller's local that a callee unsets.
line_fields_v() {  # <prefix> <line> <key>...
  local _lfv_p="$1" _lfv_l="${2:-}" _lfv_f _lfv_k _lfv_n _lfv_g=1 _lfv_nl=$'\n' IFS='|'
  shift 2
  for _lfv_k in "$@"; do _lfv_n="$_lfv_p$_lfv_k"; [ -z "${!_lfv_n+x}" ] || unset "$_lfv_n"; done
  case "$-" in *f*) _lfv_g="" ;; esac
  set -f
  for _lfv_f in ${_lfv_l//$_lfv_nl/|}; do
    _lfv_k="${_lfv_f%%=*}"; _lfv_n="$_lfv_p$_lfv_k"
    case "|$*|" in *"|$_lfv_k|"*)
      [ "$_lfv_f" = "$_lfv_k" ] || [ -n "${!_lfv_n+x}" ] || printf -v "$_lfv_n" '%s' "${_lfv_f#*=}" ;;
    esac
  done
  [ -z "$_lfv_g" ] || set +f
}
line_field() {  # <line> <key> -> the value and a newline, or nothing; rc 0
  local _lf_v
  line_field_v _lf_v "${1:-}" "${2:-}" && printf '%s\n' "$_lf_v"
  return 0
}

# Folded, never refused: controls and `|` become a space, runs of spaces one, ends trimmed, <max> chars kept.
line_field_clean() {  # <value> [<max chars>] -> the value as one field; print it through $(...)
  printf '%s' "${1-}" | tr '\n\r\t|' '    ' \
    | sed -e 's/[[:cntrl:]]/ /g' -e 's/  */ /g' -e 's/^ *//' -e 's/ *$//' | cut -c "1-${2:-}"
}
