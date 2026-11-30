#!/bin/bash
# markers.sh — the one marker-block library: a block of lines bionic writes into a file somebody else
# owns, addressed by a start line and an end line only (the rc item, `# ─── bionic:rc:… ───`, and the
# principles item, `<!-- bionic:principles:… -->`).
#
#   markers_get   <file> <start> <end>              the lines inside, rc 1 if no block
#   markers_set   <file> <start> <end> <body file>  the block, rewritten whole
#   markers_replace <file> <start> <end> <body file> the block's body, rewritten where it stands
#   markers_strip <file> <start> <end>              the block, markers and all, gone
#   markers_check <file> <start> <end>              rc 2 and `line <n>: …` per fault
#   markers_only  <file> <start> <end>              rc 0 when the block is all the file holds
#   markers_writable <file>                         rc 1 when the user made it read-only
#   markers_regular  <file>                         rc 4, and what it is, when it is not text bionic can read
#   markers_regular_cell <what>                     the status cell for markers_regular's answer
#   bionic_rc_lines <file> <predicate> <ere>        <predicate>'s lines outside a block, by number: never taken out
#   markers_block_alone <file> <start> <end>        whether a retired block is bionic's whole and may go
#
# THE WRITERS' EXIT CODES. 0 written; 1 a write failed; 2 the markers do not pair up; 3 the file is
# read-only; 4 not a regular text file bionic can read. On every nonzero the target is byte-identical.
#
# Markers match by whole-line equality, never a pattern; every other line outside a block is the owner's
# and is reproduced line for line. A write is staged beside the resolved target under `umask 077`,
# given the target's mode, then renamed over it, so an rc kept at 0600 (API keys) stays 0600.
#
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/markers.sh"
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/markers.sh"

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

bionic_need deps.sh bionic_link_target
bionic_need shell.sh bionic_rc_shell

_markers_file_mode() {  # <file> — the mode of what <file> RESOLVES to, empty if unknowable
  local mode
  mode="$(stat -L -f '%Lp' "$1" 2>/dev/null || stat -L -c '%a' "$1" 2>/dev/null)"
  [ -e "$1" ] || mode=""
  printf '%s' "$mode"
}

_markers_stage_tmp() {  # <tmp> — created empty at 0600; the caller writes, then publishes
  local tmp="$1"
  rm -f "$tmp"
  (umask 077; : > "$tmp") || return 1
  return 0
}

_markers_publish_tmp() {  # <tmp> <file> — <file> is the resolved target
  local tmp="$1" file="$2" mode
  mode="$(_markers_file_mode "$file")"
  [ -n "$mode" ] && chmod "$mode" "$tmp"
  mv "$tmp" "$file"
}

# A file the user made read-only is refused: the rename needs only the directory writable, so the file's
# own bit is the user's way to keep tools out. An absent file is writable.
markers_writable() {  # <file>
  local target
  target="$(bionic_link_target "$1")"
  [ ! -e "$target" ] || [ -w "$target" ]
}

# A target is a regular text file, a link to one, or nothing yet; anything else is rc 4 before a byte is
# staged, printing what the path is (for a dangling link, where it points). A file holding a NUL is not
# text, since bash 3.2's `read` cuts a line there; an unreadable file is refused as unreadable.
markers_regular() {  # <file>
  if [ -L "$1" ] && [ ! -e "$1" ]; then printf 'a link to %s, which does not exist\n' "$(bionic_link_target "$1")"; return 4; fi
  [ -e "$1" ] || return 0
  if [ -f "$1" ]; then
    if [ ! -r "$1" ]; then printf 'unreadable: bionic has no permission to read it\n'; return 4; fi
    if ! LC_ALL=C tr -d '\000' < "$1" | cmp -s - "$1"; then printf 'not text: it holds a NUL byte\n'; return 4; fi
    return 0
  fi
  if [ -d "$1" ] && [ -L "$1" ]; then printf 'a link to a directory\n'
  elif [ -d "$1" ]; then printf 'a directory\n'
  else printf 'not a regular file\n'; fi
  return 4
}

# The few words a status cell has room for, so setup's item and doctor's row name a fault alike.
markers_regular_cell() {  # <what markers_regular printed>
  case "$1" in
    "not text:"*)   printf 'not text\n' ;;
    "unreadable:"*) printf 'unreadable\n' ;;
    *)              printf 'not a file\n' ;;
  esac
}

# A block is one start line, then one end line, once. Any other arrangement prints one `line <n>: …` per
# fault and rc 2. A whole marker line counts wherever it stands, inside a code fence included. An absent
# file is well formed.
markers_check() {  # <file> <start> <end>
  local file="$1" start="$2" end="$3" line n=0 open=0 first=0 bad=0
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ "$line" = "$start" ]; then
      if [ "$open" != "0" ]; then
        printf 'line %s: a second start marker inside the block opened at line %s\n' "$n" "$open"; bad=1; continue
      fi
      if [ "$first" != "0" ]; then
        printf 'line %s: a second block (the first starts at line %s)\n' "$n" "$first"; bad=1
      else
        first="$n"
      fi
      open="$n"
    elif [ "$line" = "$end" ]; then
      if [ "$open" = "0" ]; then
        printf 'line %s: an end marker with no start marker before it\n' "$n"; bad=1; continue
      fi
      open=0
    fi
  done < "$file"
  if [ "$open" != "0" ]; then
    printf 'line %s: a start marker with no end marker after it\n' "$open"; bad=1
  fi
  [ "$bad" = "0" ] || return 2
  return 0
}

# The file holds one well-formed block and not one other line, blank lines included.
markers_only() {  # <file> <start> <end>
  local file="$1" start="$2" end="$3" line inside=0 seen=1
  [ -f "$file" ] || return 1
  markers_check "$file" "$start" "$end" >/dev/null || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$line" = "$start" ]; then inside=1; seen=0; continue; fi
    if [ "$line" = "$end" ];   then inside=0; continue; fi
    [ "$inside" = "1" ] || return 1
  done < "$file"
  return "$seen"
}

# Everything the file holds except the block, rebuilt wholesale: whatever stood between the markers goes,
# so the block is always the caller's body and never what was found on disk. rc 2 before a byte is staged
# when the markers do not pair up, rc 1 the moment a write fails. With a <body file> the block stays where
# it stood and its body is replaced (`markers_replace`).
_markers_rewrite() {  # <file> <tmp> <start> <end> [<body file>] — <tmp> gets every line of <file> outside the block
  local file="$1" tmp="$2" start="$3" end="$4" body="${5:-}"
  local line inside=0 nl last=""
  [ -r "$file" ] || return 1
  markers_check "$file" "$start" "$end" >/dev/null || return 2
  [ -z "$body" ] || last="$(tail -c 1 "$body" 2>/dev/null)"
  {
    while :; do
      nl=1
      IFS= read -r line || { [ -n "$line" ] || break; nl=0; }
      if [ "$line" = "$start" ]; then
        inside=1
        [ -n "$body" ] || continue
        { printf '%s\n' "$line" && cat "$body" && { [ -z "$last" ] || printf '\n'; }; } || return 1
        continue
      fi
      if [ "$line" = "$end" ]; then
        inside=0
        [ -n "$body" ] || continue
      fi
      [ "$inside" = "1" ] && continue
      # Outside the block each line keeps its own terminator; a last line without one gets none.
      printf '%s' "$line" || return 1
      if [ "$nl" = "1" ]; then printf '\n' || return 1; fi
    done < "$file"
  } >> "$tmp" || return 1
  return 0
}

# The lines between the markers, each with its newline; a second block's lines print too. rc 1 when the
# file is absent or holds no start marker, rc 2 and nothing printed when the markers do not pair up.
markers_get() {  # <file> <start> <end>
  local file="$1" start="$2" end="$3" line inside=0 seen=1
  [ -f "$file" ] || return 1
  markers_check "$file" "$start" "$end" >/dev/null || return 2
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$line" = "$start" ]; then inside=1; seen=0; continue; fi
    if [ "$line" = "$end" ];   then inside=0; continue; fi
    if [ "$inside" = "1" ]; then printf '%s\n' "$line" || return 1; fi
  done < "$file"
  return "$seen"
}

# The block is removed and rewritten whole at the end of the file on every call, so a second run writes
# the same bytes. An absent file is created under the same staging; the caller has asked.
markers_set() {  # <file> <start> <end> <body file>
  local file="$1" start="$2" end="$3" body="$4" target tmp last rc
  [ -f "$body" ] || return 1
  markers_regular "$file" >/dev/null || return 4
  markers_writable "$file" || return 3
  target="$(bionic_link_target "$file")"
  tmp="${target}.bionic.tmp"
  _markers_stage_tmp "$tmp" || return 1
  if [ -f "$file" ]; then
    _markers_rewrite "$file" "$tmp" "$start" "$end"; rc=$?
    [ "$rc" = "0" ] || { rm -f "$tmp"; return "$rc"; }
  fi
  # A last line with no newline gets one, or it would fuse with the start marker; likewise the body's.
  if [ -s "$tmp" ] && [ -n "$(tail -c 1 "$tmp" 2>/dev/null)" ]; then printf '\n' >> "$tmp" || { rm -f "$tmp"; return 1; }; fi
  last="$(tail -c 1 "$body" 2>/dev/null)"
  {
    printf '%s\n' "$start" && cat "$body" && { [ -z "$last" ] || printf '\n'; } && printf '%s\n' "$end"
  } >> "$tmp" || { rm -f "$tmp"; return 1; }
  _markers_publish_tmp "$tmp" "$target" || { rm -f "$tmp"; return 1; }
  return 0
}

# The block's body rewritten where it stands, no other byte or line order changed; the same refusals and
# exits as `markers_set`, and rc 1 with nothing written when the file has no block.
markers_replace() {  # <file> <start> <end> <body file>
  local file="$1" start="$2" end="$3" body="$4" target tmp rc
  [ -f "$body" ] || return 1
  markers_regular "$file" >/dev/null || return 4
  markers_writable "$file" || return 3
  markers_check "$file" "$start" "$end" >/dev/null || return 2
  markers_get "$file" "$start" "$end" >/dev/null || return 1
  target="$(bionic_link_target "$file")"
  tmp="${target}.bionic.tmp"
  _markers_stage_tmp "$tmp" || return 1
  _markers_rewrite "$file" "$tmp" "$start" "$end" "$body"; rc=$?
  [ "$rc" = "0" ] || { rm -f "$tmp"; return "$rc"; }
  _markers_publish_tmp "$tmp" "$target" || { rm -f "$tmp"; return 1; }
  return 0
}

# No line outside a marker pair is ever taken out, by any door. `bionic_rc_lines` names <predicate>'s lines
# (`bound`, `why=hand`: bionic's old line, for the user's hand) and the lines the loose <ere> matches that
# are not bionic's (`theirs`), by number; `ours` is always empty and stays so every reader reads one shape.
# A marked block goes wherever it stands when its body is the one bionic wrote (detect.sh
# `bionic_block_body`) and the rc parses under its own shell's `-n` both before and with the block gone;
# otherwise it is left and named. Nothing of the rc is run: the shell gets `-n`, `-f` for zsh, an empty
# BASH_ENV and ENV, and a staged copy. A block the user moved behind their own `&&`, `|`, backslash,
# here-document or string is removed when the result parses. remove.sh carries these functions under the
# same names.
bionic_rc_candidates() {  # <file> <predicate> <ere> [<start> <end>] — `cand=<n>,<n> theirs=<n>,<n>`
  local LC_ALL=C file="$1" pred="$2" ere="$3" start="${4:-}" end="${5:-}" line n=0 cand="" theirs="" inside=0
  if [ -f "$file" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      n=$((n + 1))
      if [ -n "$start" ]; then
        if [ "$line" = "$start" ]; then inside=1; continue; fi
        if [ "$line" = "$end" ]; then inside=0; continue; fi
        [ "$inside" = "1" ] && continue
      fi
      if "$pred" "$line"; then cand="${cand}${cand:+,}${n}"
      elif [ -n "$ere" ] && [[ "$line" =~ $ere ]]; then theirs="${theirs}${theirs:+,}${n}"; fi
    done < "$file"
  fi
  printf 'cand=%s theirs=%s\n' "$cand" "$theirs"
}

bionic_rc_lines() {  # <file> <predicate> <ere> [<start> <end>] — `ours= bound=<n>,<n> why=hand theirs=<n>,<n>`
  local scan cand
  scan="$(bionic_rc_candidates "$1" "$2" "$3" "${4:-}" "${5:-}")"
  cand="${scan#cand=}"; cand="${cand%% *}"
  printf 'ours= bound=%s why=hand theirs=%s\n' "$cand" "${scan#* theirs=}"
}

# bionic_rc_staged <command...> runs <command> in a subshell with BIONIC_RC_DIR a fresh 0700 directory,
# removed on every exit a trap can see; rc 3, <command> not run, when none can be made.
bionic_rc_staged() {  # <command...>
  (
    umask 077
    BIONIC_RC_DIR="$(mktemp -d "${TMPDIR:-/tmp}/bionic-rc.XXXXXX" 2>/dev/null)" || exit 3
    [ -n "$BIONIC_RC_DIR" ] && [ -d "$BIONIC_RC_DIR" ] || exit 3
    trap 'rm -rf "$BIONIC_RC_DIR"' EXIT
    trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM
    "$@"
  )
}

bionic_rc_block_alone() {  # <file> <first> <last> — `alone=<yes|no> why=<ok|no-shell|no-parse|no-stage>`
  local file="$1" bin
  bin="$(command -v "$(bionic_rc_shell "$file")" 2>/dev/null)" || bin=""
  if [ -z "$bin" ]; then printf 'alone=no why=no-shell\n'; return 0; fi
  bionic_rc_staged bionic_rc_block_staged "$bin" "$file" "$2" "$3" \
    || printf 'alone=no why=no-stage\n'
}

bionic_rc_block_staged() {  # <shell> <file> <first> <last> — bionic_rc_block_alone's decision, inside bionic_rc_staged
  local bin="$1" file="$2" st="$BIONIC_RC_DIR/rc" n="$3" lines="" alone=no
  if ! bionic_rc_try "$bin" "$file" "$st" ""; then printf 'alone=no why=no-parse\n'; return 0; fi
  while [ "$n" -le "$4" ]; do lines="${lines}${lines:+,}${n}"; n=$((n + 1)); done
  bionic_rc_try "$bin" "$file" "$st" "$lines" && alone=yes
  printf 'alone=%s why=ok\n' "$alone"
}

# The first pair's block and its answer: `why=changed` when its body is not, byte for byte, detect.sh
# `bionic_block_body`'s, else `bionic_rc_block_alone`'s, as `alone=<yes|no> why=<…> first=<n> last=<n>`.
# remove.sh's `_rm_block_alone` is this body.
markers_block_alone() {  # <file> <start> <end>
  local line n=0 first="" last="" body="" want=""
  if declare -F bionic_block_body >/dev/null 2>&1; then want="$(bionic_block_body "$2")"; fi
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ -z "$first" ] && [ "$line" = "$2" ]; then first="$n"
    elif [ -n "$first" ] && [ -z "$last" ] && [ "$line" = "$3" ]; then last="$n"
    elif [ -n "$first" ] && [ -z "$last" ]; then body="${body}${line}"$'\n'; fi
  done < "$1"
  if [ -z "$first" ] || [ -z "$last" ]; then printf 'alone=no why=ok first= last=\n'; return 0; fi
  if [ -z "$want" ] || [ "$body" != "${want}"$'\n' ]; then
    printf 'alone=no why=changed first=%s last=%s\n' "$first" "$last"; return 0
  fi
  printf '%s first=%s last=%s\n' "$(bionic_rc_block_alone "$1" "$first" "$last")" "$first" "$last"
}

# One staged copy of <file>, the lines <drop> names left out, and whether <shell> parses it.
bionic_rc_try() {  # <shell> <file> <staged> <drop n,n> — rc 0 when the copy parses
  LC_ALL=C awk -v drop=",$4," '
    index(drop, "," NR ",") { next }
    { print }' "$2" > "$3" 2>/dev/null || return 2
  bionic_rc_parses "$1" "$3"
}

# A staged copy parses when `-n` exits 0 with nothing on stderr; for zsh 0 or 1, since zsh leaves 1
# after a negated last pipeline.
bionic_rc_parses() {  # <shell> <staged>
  local err rc
  case "${1##*/}" in
    zsh) err="$(BASH_ENV= ENV= "$1" -f -n "$2" 2>&1 >/dev/null </dev/null)"; rc=$?; [ "$rc" -le 1 ] || return 1 ;;
    *)   err="$(BASH_ENV= ENV= "$1" -n "$2" 2>&1 >/dev/null </dev/null)" || return 1 ;;
  esac
  [ -z "$err" ]
}

# Absent is success. The file is never deleted here, even when the block was all it held: that is the
# item's decision.
markers_strip() {  # <file> <start> <end>
  local file="$1" start="$2" end="$3" target tmp rc
  markers_regular "$file" >/dev/null || return 4
  [ -f "$file" ] || return 0
  markers_writable "$file" || return 3
  target="$(bionic_link_target "$file")"
  tmp="${target}.bionic.tmp"
  _markers_stage_tmp "$tmp" || return 1
  _markers_rewrite "$file" "$tmp" "$start" "$end"; rc=$?
  [ "$rc" = "0" ] || { rm -f "$tmp"; return "$rc"; }
  _markers_publish_tmp "$tmp" "$target" || { rm -f "$tmp"; return 1; }
  return 0
}
