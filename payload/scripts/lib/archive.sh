#!/bin/bash
# payload/scripts/lib/archive.sh — Step 9's move of a closed run's own files into the archive.
#
#   archive_list <plan>    The run's files, each marked move or stay with its reason: what the preview prints.
#   archive_run <plan>     Moves the list's `move` files to `<archive-root>/<project>/.bionic/<same path>`.
#
# A run's files are its plan, the files named after it beside the plan and in `specs/<folder>/`, the `spec:` and
# `requirements:` its header names, and the `adrs:` of its plan and its spec; a flat plan's `specs/<slug>/` and
# `adrs/<slug>/` are its own too. Nothing is taken by its folder, which other runs share. A file git tracks stays,
# and so does every file of a wave while its epic reads open or names a wave not yet delivered. The run's record
# stays: an archived plan reads it through the origin file.
#
# `archive-on-close: false` keeps every file. Refused before any `mv`, so nothing moves in part: a file whose place
# holds other bytes, or an origin file naming another root. Each outcome prints one line a file, which Step 9's
# `archived:` line is built from. Exit 0 for a move or a benign no-op, 1 for a refusal. Bash 3.2.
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
# differ. Both sides are joined by `_roots_join`, so a relative and an absolute spelling compare equal.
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

# _archive_add <path, absolute or under the docs root> -> appended to _ARCHIVE_CANDS once, when it is a file.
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

# _archive_add_adrs <file> -> each path its `adrs:` names, joined by `, ` or ` · `.
_archive_add_adrs() {
  local p
  for p in $(plan_frontmatter_get "$1" adrs); do
    p="${p%,}"
    case "$p" in */*) _archive_add "$p" ;; esac
  done
}

# _archive_records <dir> [-maxdepth 1] -> `N files, K KB` for the files under <dir>.
_archive_records() {
  find "$1" ${2:+"$2"} ${3:+"$3"} -type f -exec du -k {} + 2>/dev/null \
    | awk '{ k += $1; n++ } END { printf "the run'"'"'s working records: %d file%s, %d KB\n", n, (n == 1 ? "" : "s"), k }'
}

# archive_list <plan> -> one line a file of the closing run: `move<TAB><src><TAB><dest>` or `stay<TAB><path><TAB><why>`,
# then its record by folder; 1 and one refusal line when the move could not happen. Whether the closing run itself is
# still open is left to the caller: at the preview it is.
archive_list() {
  if ! _archive_subject "$1"; then
    printf 'bionic: archive refused — %s is not a plan\n' "$1"
    return 1
  fi
  local plan="$_ARCHIVE_PLAN" dir="${_ARCHIVE_PLAN%/*}" root droot slug folder spec hold="" tracked="" t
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
  _archive_add "$(plan_frontmatter_get "$plan" requirements)"
  spec="$(plan_frontmatter_get "$plan" spec)"
  _archive_add "$spec"
  case "$spec" in '') spec="$droot/specs/$folder/$slug.spec.md" ;; /*) ;; *) spec="$droot/$spec" ;; esac
  _archive_add_adrs "$plan"
  _archive_add_adrs "$spec"

  if [ "$(config_value "$root" "archive-on-close" "true")" = false ]; then
    hold="archive-on-close: false"
  elif [ "$dir" != "$droot/plans" ] && [ "$plan" != "$dir/epic.plan.md" ] && [ -f "$dir/epic.plan.md" ]; then
    if run_open "$dir/epic.plan.md"; then
      hold="the epic $folder is open (epic.plan.md)"
    elif t="$(_archive_waves_open "$dir" "$plan")"; then
      hold="the epic $folder names wave $t, not yet delivered (epic.plan.md)"
    fi
  fi
  # One question to git: an ignore rule never untracks a file, so `check-ignore` cannot say what is tracked.
  while IFS= read -r -d '' t; do tracked="$tracked$root/$t"$'\n'; done \
    < <(git -C "$root" ls-files -z -- "${_ARCHIVE_CANDS[@]}" 2>/dev/null)

  local out="" moves=0 i=0 f dest recorded
  while [ "$i" -lt "${#_ARCHIVE_CANDS[@]}" ]; do
    f="${_ARCHIVE_CANDS[$i]}"; i=$((i + 1))
    case "$f" in
      */../*) out="$out"$'stay\t'"$f"$'\toutside plans, specs and adrs\n'; continue ;;
      "$droot"/plans/*|"$droot"/specs/*|"$droot"/adrs/*) ;;
      *) out="$out"$'stay\t'"$f"$'\toutside plans, specs and adrs\n'; continue ;;
    esac
    if [ "${plan##*/}" != epic.plan.md ]; then
      case "${f##*/}" in epic.*) out="$out"$'stay\t'"$f"$'\tthe epic\'s own file\n'; continue ;; esac
    fi
    case $'\n'"$tracked" in *$'\n'"$f"$'\n'*) out="$out"$'stay\t'"$f"$'\ttracked by git\n'; continue ;; esac
    [ -z "$hold" ] || { out="$out"$'stay\t'"$f"$'\t'"$hold"$'\n'; continue; }
    # The path relative to the state folder; absolute when docs-root: lies outside it.
    case "$f" in
      "$root/.bionic"/*) dest="$_ARCHIVE_BASE/.bionic/${f#"$root/.bionic"/}" ;;
      *) dest="$_ARCHIVE_BASE/.bionic/${f#/}" ;;
    esac
    if { [ -e "$dest" ] || [ -L "$dest" ]; } && ! { [ -f "$dest" ] && cmp -s "$f" "$dest"; }; then
      printf 'bionic: archive refused — %s already holds other content; nothing was moved\n' "$dest"
      return 1
    fi
    out="$out"$'move\t'"$f"$'\t'"$dest"$'\n'
    moves=$((moves + 1))
  done
  if [ "$moves" -gt 0 ] && [ -f "$_ARCHIVE_BASE/origin" ]; then
    recorded="$(cat "$_ARCHIVE_BASE/origin" 2>/dev/null)"
    if [ "$recorded" != "$root" ]; then
      printf 'bionic: archive refused — origin mismatch at %s (names %s; this project is %s)\n' \
        "$_ARCHIVE_BASE/origin" "$recorded" "$root"
      return 1
    fi
  fi

  t="$(reader_record "$plan" 2>/dev/null)" || t=""
  if [ -n "$t" ] && [ -d "$t" ]; then
    [ -z "$(find "$t" -maxdepth 1 -type f 2>/dev/null)" ] \
      || out="$out"$'stay\t'"$t/"$'\t'"$(_archive_records "$t" -maxdepth 1)"$'\n'
    while IFS= read -r -d '' f; do
      [ -z "$(find "$f" -type f 2>/dev/null)" ] || out="$out"$'stay\t'"$f/"$'\t'"$(_archive_records "$f")"$'\n'
    done < <(find "$t" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null | LC_ALL=C sort -z)
  fi
  printf '%s' "$out"
}

# archive_run <plan> -> the list acted on, one line a file. A copy the archive holds byte for byte is dropped, so a
# rerun finishes; folders the move empties go.
archive_run() {
  local list kind a b d droot slug moved=0 held
  list="$(archive_list "$1")" || { printf '%s\n' "$list"; return 1; }
  _archive_subject "$1" || return 1
  if run_open "$_ARCHIVE_PLAN"; then
    slug="${_ARCHIVE_PLAN##*/}"; slug="${slug%.md}"; slug="${slug%.plan}"
    printf 'bionic: archive skipped — %s still has an open run (%s)\n' "$slug" "$_ARCHIVE_PLAN"
    return 0
  fi
  _archive_place || return 1
  droot="$(docs_root "$_ARCHIVE_ROOT")"
  while IFS=$'\t' read -r kind a b; do
    case "$kind" in
      stay) printf 'bionic: archive kept %s — %s\n' "$a" "$b"; continue ;;
      move) ;;
      *) continue ;;
    esac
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
    elif ! { [ ! -e "$b" ] && mkdir -p "${b%/*}" && mv "$a" "$b"; } 2>/dev/null; then
      printf 'bionic: archive refused — mv failed for %s -> %s; %s\n' "$a" "$b" \
        "$([ "$moved" = 0 ] && echo 'nothing was moved' || echo 'the files before it were moved')"
      return 1
    fi
    moved=$((moved + 1))
    printf 'bionic: archived %s -> %s%s\n' "$a" "$b" "$held"
    d="${a%/*}"
    while case "$d" in "$droot"/plans|"$droot"/specs|"$droot"/adrs) false ;; "$droot"/*) true ;; *) false ;; esac; do
      rmdir "$d" 2>/dev/null || break
      d="${d%/*}"
    done
  done <<< "$list"
  return 0
}
