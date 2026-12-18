#!/bin/bash
# payload/scripts/lib/archive.sh — Step 9's move of a closed run's own files into the archive.
#
# A run's files are its plan, the files named after it beside the plan and in `specs/<folder>/`, the `spec:` and
# `requirements:` its header names, and the `adrs:` of its plan and its spec; a flat plan's `specs/<slug>/` and
# `adrs/<slug>/` are its own too. Nothing is taken by its folder, which other runs share. A file git tracks stays,
# and so do those files of a wave while its epic reads open or names a wave not yet delivered.
#
# So are its record and its `seed:` charter. The record's log, continuation, decisions and assumptions stay: later
# work reads them. A lock is live state. A file another run not proved ended names stays.
#
# `archive-on-close: false` keeps every file. Refused before any `mv`, so nothing moves in part: a file whose place
# holds other bytes, or an origin file naming another root. Only a run the reader answers delivered or abandoned
# moves. Exit 0 for a move or a benign no-op, 1 for a refusal. Bash 3.2.
#
# [WALL: tests/archive.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need run.sh run_open
bionic_need reader.sh reader_record

# _archive_subject <plan> -> _ARCHIVE_PLAN, its physical path; 1 when it is no file.
_archive_subject() {
  local d=.
  _ARCHIVE_PLAN=""
  [ -f "$1" ] || return 1
  case "$1" in */*) d="${1%/*}" ;; esac
  d="$(cd "${d:-/}" && pwd -P)" || return 1
  _ARCHIVE_PLAN="$d/${1##*/}"
}

# _archive_place -> _ARCHIVE_ROOT, the project, and _ARCHIVE_BASE, its archive folder; 1 with no root.
_archive_place() {
  _ARCHIVE_ROOT="$(project_root)"
  [ -n "$_ARCHIVE_ROOT" ] || return 1
  _ARCHIVE_BASE="$(archive_root "$_ARCHIVE_ROOT")/${_ARCHIVE_ROOT##*/}"
}

# archive_binding_check <project-root> <plan> -> 0 and silent when the plan's `archive-root:` (the destination the
# run's approval fixed) is the one config gives today, or the plan carries none; 1 and one line naming both when they
# differ.
archive_binding_check() {
  local root="$1" approved live
  _archive_subject "$2" || return 0
  approved="$(plan_frontmatter_get "$_ARCHIVE_PLAN" "archive-root")"
  [ -n "$approved" ] || return 0
  approved="$(_roots_join "$root" "$approved")"
  live="$(archive_root "$root")"
  [ "$approved" = "$live" ] && return 0
  printf 'bionic: archive refused — archive-root drifted: %s approved %s, this project config says %s\n' \
    "${_ARCHIVE_PLAN##*/}" "$approved" "$live"
  return 1
}

# _archive_waves_open <plans dir> <closing plan> -> the first undelivered wave of epic.plan.md's `## Waves` tables, else
# 1. A row naming the closing plan is passed over: whether that run is closed is its caller's question.
_archive_waves_open() {
  local f="$1/epic.plan.md" n st pl p r
  [ -f "$f" ] || return 1
  while IFS='|' read -r n st pl; do
    case "$st" in SHIPPED*|ABANDONED*|FOLDED*) continue ;; esac
    for p in $pl; do
      [ "$1/$p" != "$2" ] || continue 2
      [ -f "$1/$p" ] || continue
      run_open "$1/$p"; r=$?
      [ "$r" = 1 ] && continue 2
    done
    printf '%s\n' "$n"
    return 0
  done < <(awk -F'|' '
    /^#/ { w = /^## Waves/; t = 0; next }
    !w || !/^\|/ { t = 0; next }
    !t { t = 1; cw = cs = 0; for (i = 2; i < NF; i++) { c = tolower($i); gsub(/ /, "", c); if (c == "wave") cw = i; if (c == "status") cs = i }; next }
    cw && cs && !/^\|[-| :]*$/ {
      n = $cw; s = $cs; gsub(/^ +| +$/, "", n); gsub(/^ +| +$/, "", s); p = ""
      for (i = 2; i < NF; i++) if (i != cs) { c = $i; while (match(c, /[A-Za-z0-9_.-]+\.plan\.md/)) { p = p " " substr(c, RSTART, RLENGTH); c = substr(c, RSTART + RLENGTH) } }
      print n "|" toupper(s) "|" p
    }' "$f")
  return 1
}

_archive_add() {
  local p="$1" i=0
  case "$p" in /*) ;; *) p="$_ARCHIVE_DROOT/$p" ;; esac
  [ -f "$p" ] || return 0
  while [ "$i" -lt "${#_ARCHIVE_CANDS[@]}" ]; do
    [ "${_ARCHIVE_CANDS[$i]}" != "$p" ] || return 0
    i=$((i + 1))
  done
  _ARCHIVE_CANDS[${#_ARCHIVE_CANDS[@]}]="$p"
}

# _archive_names <plan> -> its requirements, its spec and the `adrs:` of both, absolute, a line each.
_archive_names() {
  local dir="${1%/*}" slug="${1##*/}" folder spec p
  slug="${slug%.md}"; slug="${slug%.plan}"
  folder="${dir##*/}"; [ "$dir" != "$_ARCHIVE_DROOT/plans" ] || folder="$slug"
  spec="$(plan_frontmatter_get "$1" spec)"; [ -n "$spec" ] || spec="specs/$folder/$slug.spec.md"
  case "$spec" in /*) ;; *) spec="$_ARCHIVE_DROOT/$spec" ;; esac
  for p in "$(plan_frontmatter_get "$1" requirements)" "$spec" $(plan_frontmatter_get "$1" adrs) $(plan_frontmatter_get "$spec" adrs); do
    p="${p%,}"
    case "$p" in /*) printf '%s\n' "$p" ;; */*) printf '%s/%s\n' "$_ARCHIVE_DROOT" "$p" ;; esac
  done
}

# _archive_named <closing plan> <seed> -> _ARCHIVE_NAMED, `\n<file>\t<why>` for each candidate another plan not proved
# ended names. One pass over the folders, reading only a plan that may name a candidate.
_archive_named() {
  local f n sn cands="" why="" found="" i=0
  local pat=()
  _ARCHIVE_NAMED=""
  while [ "$i" -lt "${#_ARCHIVE_CANDS[@]}" ]; do
    [ "${_ARCHIVE_CANDS[$i]}" = "$1" ] || { cands="$cands${_ARCHIVE_CANDS[$i]}"$'\n'; pat[${#pat[@]}]="-e"; pat[${#pat[@]}]="${_ARCHIVE_CANDS[$i]##*/}"; }
    i=$((i + 1))
  done
  [ -z "$2" ] || { cands="$cands$2"$'\n'; pat[${#pat[@]}]="-e"; pat[${#pat[@]}]="${2##*/}"; }
  [ "${#pat[@]}" != 0 ] || return 0
  while IFS= read -r -d '' f; do
    [ "$f" != "$1" ] || continue
    found=""
    sn="$(plan_frontmatter_get "$f" seed)"
    case "$sn" in '') ;; /*) ;; *) sn="$_ARCHIVE_DROOT/$sn" ;; esac
    while IFS= read -r n; do
      case $'\n'"$cands" in *$'\n'"$n"$'\n'*) found="$found$n"$'\n' ;; esac
    done < <(_archive_names "$f"; echo "$sn")
    [ -n "$found" ] && ! _archive_ended "$f" || continue
    why="named by $f, not proved ended (its log reads ${_ARCHIVE_STATE:-nothing})"
    while IFS= read -r n; do
      [ -z "$n" ] || case "$_ARCHIVE_NAMED" in *$'\n'"$n"$'\t'*) ;; *) _ARCHIVE_NAMED="$_ARCHIVE_NAMED"$'\n'"$n"$'\t'"$why" ;; esac
    done <<< "$found"
  done < <(_archive_holders "${pat[@]}")
}

# _archive_holders <grep patterns> -> the plans that may name one, NUL apart: by their text, or by the spec that does.
_archive_holders() {
  local s b f own="" pats=("$@")
  while IFS= read -r s; do
    b="${s##*/}"; f="${s%/*}"; f="${f##*/}"
    pats[${#pats[@]}]="-e"; pats[${#pats[@]}]="$f/$b"
    b="${b%.spec.md}"
    own="$own$_ARCHIVE_DROOT/plans/$f/$b.plan.md"$'\n'"$_ARCHIVE_DROOT/plans/$b.plan.md"$'\n'"$_ARCHIVE_DROOT/incidents/$b.plan.md"$'\n'
  done < <(find "$_ARCHIVE_DROOT/specs" "$_ARCHIVE_DROOT/incidents" -type f ! -name '*.plan.md' -exec /usr/bin/grep -lF "$@" {} + 2>/dev/null)
  { find "$_ARCHIVE_DROOT/plans" "$_ARCHIVE_DROOT/incidents" -name '*.plan.md' -type f -exec /usr/bin/grep -lF "${pats[@]}" {} + 2>/dev/null
    printf '%s' "$own"; } | LC_ALL=C sort -u | while IFS= read -r f; do [ ! -f "$f" ] || printf '%s\0' "$f"; done
}

# _archive_ended <plan> -> 0 when the reader answers delivered or abandoned; the answer in _ARCHIVE_STATE.
_archive_ended() {
  _ARCHIVE_STATE="$(reader_q_step "$1" 2>/dev/null | sed -n 's/^state=//p')"
  case "$_ARCHIVE_STATE" in delivered|abandoned) ;; *) return 1 ;; esac
}

# _archive_mark <file> <why it stays, or nothing> -> its line into _ARCHIVE_OUT; 1, refused, when its place holds
# other bytes.
_archive_mark() {
  local dest why="$2"
  case $'\n'"$_ARCHIVE_TRACKED" in *$'\n'"$1"$'\n'*) why="tracked by git" ;; esac
  if [ -z "$why" ]; then
    case "$_ARCHIVE_NAMED" in *$'\n'"$1"$'\t'*) why="${_ARCHIVE_NAMED#*$'\n'"$1"$'\t'}"; why="${why%%$'\n'*}" ;; esac
  fi
  if [ -n "$why" ]; then _ARCHIVE_OUT[${#_ARCHIVE_OUT[@]}]=$'stay\t'"$1"$'\t'"$why"; return 0; fi
  dest="$_ARCHIVE_BASE/.bionic/${1#"$_ARCHIVE_ROOT/.bionic"/}"
  if { [ -e "$dest" ] || [ -L "$dest" ]; } && ! { [ -f "$dest" ] && cmp -s "$1" "$dest"; }; then
    printf 'bionic: archive refused — %s already holds other content; nothing was moved\n' "$dest"
    return 1
  fi
  _ARCHIVE_OUT[${#_ARCHIVE_OUT[@]}]=$'move\t'"$1"$'\t'"$dest"
}

# archive_said <docs root> <move word> <stay word> -> the list on stdin as a person reads it, the record's moves in one
# line: their number and size, read in one call.
archive_said() {
  local in k a b f=() z=0
  in="$(cat)"
  while IFS=$'\t' read -r k a b _; do
    case "$k$a" in "move$1/record/"*) if [ -e "$a" ]; then f+=("$a"); else f+=("$b"); fi ;; esac
  done <<< "$in"
  [ "${#f[@]}" = 0 ] || z=$(( $(cat "${f[@]}" 2>/dev/null | wc -c) ))
  awk -F'\t' -v r="$1/record/" -v m="$2" -v k="$3" -v z="$z" '
    $1 == "stay" { print k " " $2 " — " $3 }
    $1 != "move" { next }
    index($2, r) != 1 { print m " " $2 " -> " $3 $4; next }
    !n++ { s = substr($2, length(r) + 1); s = substr(s, 1, index(s, "/")); d = substr($3, 1, length($3) - length($2) + length(r)) s }
    END { if (n) printf "%s the run'"'"'s working records, %d file%s, %s: %s%s -> %s\n", m, n, (n == 1 ? "" : "s"), (z < 1024 ? z " B" : sprintf("%.1f KB", z/1024)), r, s, d }' <<< "$in"
}

# archive_list <plan> -> one line a file of the closing run: `move<TAB><src><TAB><dest>` or `stay<TAB><path><TAB><why>`;
# 1 and one refusal line when the move could not happen. Whether the run has ended is the caller's question: at the
# preview it has not.
archive_list() {
  if ! _archive_subject "$1"; then
    printf 'bionic: archive refused — %s is not a plan\n' "$1"
    return 1
  fi
  local plan="$_ARCHIVE_PLAN" dir="${_ARCHIVE_PLAN%/*}" root droot slug folder hold="" off="" rec seed t
  if ! _archive_place; then
    printf 'bionic: archive refused — no project root from the current directory\n'
    return 1
  fi
  root="$_ARCHIVE_ROOT"
  droot="$(docs_root "$root")"
  case "$dir" in
    "$droot"/plans|"$droot"/plans/*) ;;
    *) printf 'bionic: archive refused — %s is not under %s/plans\n' "$dir" "$droot"; return 1 ;;
  esac
  archive_binding_check "$root" "$plan" || return 1

  slug="${plan##*/}"; slug="${slug%.md}"; slug="${slug%.plan}"
  folder="${dir##*/}"
  [ "$dir" != "$droot/plans" ] || folder="$slug"
  _ARCHIVE_DROOT="$droot"; _ARCHIVE_CANDS=()
  _archive_add "$plan"
  for t in "$dir/$slug".* "$droot/specs/$folder/$slug".*; do _archive_add "$t"; done
  if [ "$dir" = "$droot/plans" ]; then
    while IFS= read -r -d '' t; do _archive_add "$t"; done \
      < <(find "$droot/specs/$slug" "$droot/adrs/$slug" -type f -print0 2>/dev/null)
  fi
  while IFS= read -r t; do _archive_add "$t"; done < <(_archive_names "$plan")

  if [ "$(config_value "$root" "archive-on-close" "true")" = false ]; then
    off="archive-on-close: false"
  elif [ "$dir" != "$droot/plans" ] && [ "$plan" != "$dir/epic.plan.md" ] && [ -f "$dir/epic.plan.md" ]; then
    if run_open "$dir/epic.plan.md"; then
      hold="the epic $folder is open (epic.plan.md)"
    elif t="$(_archive_waves_open "$dir" "$plan")"; then
      hold="the epic $folder names wave $t, not yet delivered (epic.plan.md)"
    fi
  fi
  rec="$(reader_record "$plan" 2>/dev/null)" || rec=""
  [ -d "$rec" ] || rec=""
  seed="$(plan_frontmatter_get "$plan" seed)"
  case "$seed" in '') ;; /*) ;; *) seed="$droot/$seed" ;; esac
  case "$seed" in "$droot"/ideas/*) [ -f "$seed" ] || seed="" ;; *) seed="" ;; esac
  # One question to git: an ignore rule never untracks a file, so `check-ignore` cannot say what is tracked.
  _archive_named "$plan" "$seed"
  _ARCHIVE_TRACKED=""
  while IFS= read -r -d '' t; do _ARCHIVE_TRACKED="$_ARCHIVE_TRACKED$root/$t"$'\n'; done \
    < <(git -C "$root" ls-files -z -- "${_ARCHIVE_CANDS[@]}" ${rec:+"$rec"} ${seed:+"$seed"} 2>/dev/null)

  local i=0 f recorded
  _ARCHIVE_OUT=()
  while [ "$i" -lt "${#_ARCHIVE_CANDS[@]}" ]; do
    f="${_ARCHIVE_CANDS[$i]}"; i=$((i + 1))
    case "$f" in
      */../*) t="outside plans, specs and adrs" ;;
      "$droot"/plans/*|"$droot"/specs/*|"$droot"/adrs/*) t="$off${off:-$hold}" ;;
      *) t="outside plans, specs and adrs" ;;
    esac
    if [ "${plan##*/}" != epic.plan.md ]; then
      case "${f##*/}" in epic.*) t="the epic's own file" ;; esac
    fi
    _archive_mark "$f" "$t" || return 1
  done
  if [ -n "$rec" ] && [ -n "$off" ]; then
    _ARCHIVE_OUT[${#_ARCHIVE_OUT[@]}]=$'stay\t'"$rec/"$'\t'"$off"
  elif [ -n "$rec" ]; then
    while IFS= read -r -d '' f; do
      case "$f" in "$rec"/run.log|"$rec"/continuation.md|"$rec"/design-ledger.md|"$rec"/assumptions.md) t="later work reads it" ;; *) t="" ;; esac
      _archive_mark "$f" "$t" || return 1
    done < <(find "$rec" -name '*.lock' -prune -o -type f -print0 2>/dev/null | LC_ALL=C sort -z)
  fi
  if [ -n "$seed" ]; then
    _archive_mark "$seed" "$off" || return 1
  fi
  if case "${_ARCHIVE_OUT[*]-}" in *move$'\t'*) true ;; *) false ;; esac && [ -f "$_ARCHIVE_BASE/origin" ]; then
    recorded="$(cat "$_ARCHIVE_BASE/origin" 2>/dev/null)"
    if [ "$recorded" != "$root" ]; then
      printf 'bionic: archive refused — origin mismatch at %s (names %s; this project is %s)\n' \
        "$_ARCHIVE_BASE/origin" "$recorded" "$root"
      return 1
    fi
  fi
  [ "${#_ARCHIVE_OUT[@]}" = 0 ] || printf '%s\n' "${_ARCHIVE_OUT[@]}"
}

_archive_said_run() {
  [ "${#said[@]}" = 0 ] || printf '%s\n' "${said[@]}" | archive_said "$droot" "bionic: archived" "bionic: archive kept"
}

# _archive_prune <dir> -> <dir> and empty folders above it removed, short of the docs root's own; reads its
# caller's `droot`. Sorted, a folder is tried once its files are gone.
_archive_prune() {
  local d="$1"
  while case "$d" in "$droot"/plans|"$droot"/specs|"$droot"/adrs|"$droot"/record|"$droot"/ideas) false ;; "$droot"/*) true ;; *) false ;; esac; do
    rmdir "$d" 2>/dev/null || break
    d="${d%/*}"
  done
}

# archive_run <plan> -> the list acted on, said through archive_said. A copy the archive holds byte for byte is
# dropped, so a rerun finishes.
archive_run() {
  local list kind a b droot slug moved=0 held said=() made="" from=""
  list="$(archive_list "$1")" || { printf '%s\n' "$list"; return 1; }
  _archive_subject "$1" || return 1
  if ! _archive_ended "$_ARCHIVE_PLAN"; then
    slug="${_ARCHIVE_PLAN##*/}"; slug="${slug%.md}"; slug="${slug%.plan}"
    printf 'bionic: archive skipped — %s is not proved ended (its log reads %s); its files stay (%s)\n' \
      "$slug" "${_ARCHIVE_STATE:-nothing}" "$_ARCHIVE_PLAN"
    return 0
  fi
  _archive_place || return 1
  droot="$(docs_root "$_ARCHIVE_ROOT")"
  while IFS=$'\t' read -r kind a b; do
    [ "$kind" = move ] || { said[${#said[@]}]="$kind"$'\t'"$a"$'\t'"$b"; continue; }
    if [ "$moved" = 0 ]; then
      # mkdir's own error is dropped: the line below names the path and the reason.
      mkdir -p "$_ARCHIVE_BASE" 2>/dev/null || {
        printf 'bionic: archive refused — could not create %s\n' "$_ARCHIVE_BASE"
        return 1
      }
      [ -f "$_ARCHIVE_BASE/origin" ] || printf '%s\n' "$_ARCHIVE_ROOT" > "$_ARCHIVE_BASE/origin"
    fi
    held=""
    if [ -f "$b" ] && cmp -s "$a" "$b"; then
      rm -f "$a"; held=" (already there)"
    elif ! { [ ! -e "$b" ] && { [ "${b%/*}" = "$made" ] || mkdir -p "${b%/*}"; } && mv "$a" "$b"; } 2>/dev/null; then
      _archive_said_run
      printf 'bionic: archive refused — mv failed for %s -> %s; %s\n' "$a" "$b" \
        "$([ "$moved" = 0 ] && echo 'nothing was moved' || echo 'the files before it were moved')"
      return 1
    fi
    moved=$((moved + 1))
    said[${#said[@]}]="$kind"$'\t'"$a"$'\t'"$b"$'\t'"$held"
    made="${b%/*}"
    [ "${a%/*}" = "$from" ] || _archive_prune "$from"
    from="${a%/*}"
  done <<< "$list"
  _archive_prune "$from"
  _archive_said_run
}
