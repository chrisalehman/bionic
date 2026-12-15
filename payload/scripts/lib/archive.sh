#!/bin/bash
# payload/scripts/lib/archive.sh — Step 9's move of a closed run into the archive.
#
#   archive_run <plan>     A plan in a folder `plans/<slug>/` names that folder; a flat plan `plans/<slug>.plan.md`
#                          (or `.md`) is its own `plans/` entry. Moves that entry with `specs/<slug>` and
#                          `adrs/<slug>` to `<archive-root>/<project>/.bionic/<same path>`; `record/` never moves,
#                          since an archived plan reads its record through the origin file. A directory names a folder.
#
# Nothing moves while a `*.plan.md` under plans/<slug>/ is `run_open` (lib/run.sh) or epic.plan.md names an
# undelivered wave. `archive-on-close: false` is read first and stops
# everything. Refused before any `mv`, so nothing moves in part: a file whose place holds other bytes, or an
# `<archive-root>/<project>/origin` naming another root. The origin file is written only once a move
# is about to happen.
#
# Every outcome prints one line on stdout, which Step 9's `archived:` line is built from. Exit 0
# for a move or a benign no-op, 1 for a refusal.
#
# BASH 3.2: arrays are looped by index, never "${arr[@]}" on a possibly-empty array under `set -u`.
#
# [WALL: tests/archive.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need run.sh run_open

# _archive_leaf <path> -> the last path segment.
_archive_leaf() {
  case "$1" in
    */) _archive_leaf "${1%/}" ;;
    */*) printf '%s\n' "${1##*/}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# _archive_newest_plan <dir> -> the newest `*.plan.md` directly under <dir>, by `-nt` as `active_plan` does, or nothing.
_archive_newest_plan() {
  local dir="$1" f newest=""
  [ -d "$dir" ] || return 0
  while IFS= read -r -d '' f; do
    if [ -z "$newest" ] || [ "$f" -nt "$newest" ]; then
      newest="$f"
    fi
  done < <(find "$dir" -maxdepth 1 -type f -name '*.plan.md' -print0 2>/dev/null)
  [ -n "$newest" ] && printf '%s\n' "$newest"
  return 0
}

# _archive_subject <plan|run-dir> -> _ARCHIVE_DIR the folder, and _ARCHIVE_FLAT the plan when it lies in plans/ itself; 1 for neither.
_archive_subject() {
  local d="${1%/*}"
  _ARCHIVE_FLAT="" _ARCHIVE_DIR=""
  if [ -f "$1" ]; then
    case "$1" in */*) ;; *) d=. ;; esac
    d="$(cd "${d:-/}" && pwd -P)" || return 1
    [ "$(_archive_leaf "$d")" != plans ] || _ARCHIVE_FLAT="$d/${1##*/}"
  else
    [ -n "$1" ] && [ -d "$1" ] && d="$(cd "$1" && pwd -P)" || return 1
  fi
  _ARCHIVE_DIR="$d"
}

# archive_binding_check <project-root> <plan|run-dir> -> 0 and silent when a flat plan's, else its folder's newest plan's
# `archive-root:` (the destination the run's approval fixed) is the one config gives today, or the
# plan carries none; 1 and one line naming both when they differ. Both sides are joined by
# `_roots_join`, so a relative and an absolute spelling compare equal.
archive_binding_check() {
  local root="$1" plan approved live
  _archive_subject "$2" || return 0
  plan="$_ARCHIVE_FLAT"
  [ -n "$plan" ] || plan="$(_archive_newest_plan "$_ARCHIVE_DIR")"
  [ -n "$plan" ] || return 0
  approved="$(plan_frontmatter_get "$plan" "archive-root")"
  [ -n "$approved" ] || return 0
  approved="$(_roots_join "$root" "$approved")"
  live="$(archive_root "$root")"
  [ "$approved" = "$live" ] && return 0
  printf 'bionic: archive refused — archive-root drifted: %s approved %s, this project config says %s\n' \
    "$(_archive_leaf "$plan")" "$approved" "$live"
  return 1
}

# _archive_waves_open <plans dir> -> the first undelivered wave of epic.plan.md's `## Waves` tables, else 1.
_archive_waves_open() {
  local f="$1/epic.plan.md" n st pl p r
  [ -f "$f" ] || return 1
  while IFS='|' read -r n st pl; do
    case "$st" in SHIPPED*|ABANDONED*|FOLDED*) continue ;; esac
    for p in $pl; do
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

archive_run() {
  if ! _archive_subject "$1"; then
    printf 'bionic: archive refused — %s is not a plan or a directory\n' "$1"
    return 1
  fi
  local run_dir="$_ARCHIVE_DIR" flat="$_ARCHIVE_FLAT"

  local root
  root="$(project_root)"
  if [ -z "$root" ]; then
    printf 'bionic: archive refused — no project root from the current directory\n'
    return 1
  fi

  local enabled
  enabled="$(config_value "$root" "archive-on-close" "true")"
  if [ "$enabled" = "false" ]; then
    printf 'bionic: archive skipped — archive-on-close: false\n'
    return 0
  fi

  local droot slug
  droot="$(docs_root "$root")"
  slug="$(_archive_leaf "${flat:-$run_dir}")"
  [ -z "$flat" ] || { slug="${slug%.md}"; slug="${slug%.plan}"; }

  case "${flat:+flat:}$run_dir" in
    "$droot"/plans/*) ;;
    "flat:$droot"/plans) ;;
    *)
      printf 'bionic: archive refused — %s is not under %s/plans\n' "$run_dir" "$droot"
      return 1
      ;;
  esac

  # The binding is checked before the open-run scan, so a benign skip cannot hide a drifted destination.
  if ! archive_binding_check "$root" "${flat:-$run_dir}"; then
    return 1
  fi

  local plans_dir="$droot/plans/$slug" f
  if [ -n "$flat" ] && run_open "$flat"; then
    printf 'bionic: archive skipped — %s still has an open run (%s)\n' "$slug" "$flat"
    return 0
  elif [ -z "$flat" ] && [ -d "$plans_dir" ]; then
    while IFS= read -r -d '' f; do
      if run_open "$f"; then
        printf 'bionic: archive skipped — %s still has an open run (%s)\n' "$slug" "$f"
        return 0
      fi
    done < <(find "$plans_dir" -maxdepth 1 -type f -name '*.plan.md' -print0 2>/dev/null)
    if f="$(_archive_waves_open "$plans_dir")"; then
      printf 'bionic: archive skipped — %s names wave %s, not yet delivered (epic.plan.md)\n' "$slug" "$f"
      return 0
    fi
  fi

  local aroot broot project_name dest_base origin_file
  aroot="$(archive_root "$root")"
  broot="$(bionic_root "$root")"
  project_name="$(_archive_leaf "$root")"
  dest_base="$aroot/$project_name"
  origin_file="$dest_base/origin"

  if [ -f "$origin_file" ]; then
    local recorded
    recorded="$(cat "$origin_file" 2>/dev/null)"
    if [ "$recorded" != "$root" ]; then
      printf 'bionic: archive refused — origin mismatch at %s (names %s; this project is %s)\n' \
        "$origin_file" "$recorded" "$root"
      return 1
    fi
  fi

  local -a leaders=(specs plans adrs)
  local -a srcs=()
  local -a dests=()
  local i leader src rel dest act
  i=0
  while [ "$i" -lt 3 ]; do
    leader="${leaders[$i]}"
    src="$droot/$leader/$slug"
    [ "$leader:${flat:+f}" != plans:f ] || src="$flat"
    i=$((i + 1))
    [ -d "$src" ] || [ "$src" = "$flat" ] || continue
    # The path relative to bionic_root; absolute when docs-root: lies outside it.
    case "$src" in
      "$broot"/*) rel="${src#"$broot"/}" ;;
      *) rel="${src#/}" ;;
    esac
    dest="$dest_base/.bionic/$rel"
    srcs[${#srcs[@]}]="$src"
    dests[${#dests[@]}]="$dest"
  done

  if [ "${#srcs[@]}" -eq 0 ]; then
    printf 'bionic: archive skipped — nothing under specs/plans/adrs for %s\n' "$slug"
    return 0
  fi

  for act in check move; do
    if [ "$act" = move ]; then
      # mkdir's own error is dropped: the line below names the path and the reason.
      mkdir -p "$dest_base" 2>/dev/null || {
        printf 'bionic: archive refused — could not create %s\n' "$dest_base"
        return 1
      }
      [ -f "$origin_file" ] || printf '%s\n' "$root" > "$origin_file"
    fi
    i=0
    while [ "$i" -lt "${#srcs[@]}" ]; do
      _archive_tree "$act" "${srcs[$i]}" "${dests[$i]}" || return 1
      i=$((i + 1))
    done
  done
  return 0
}

# _archive_tree <check|move> <src> <dest> -> <src>'s files onto <dest>, a copy the archive holds dropped: a rerun finishes
_archive_tree() {
  local f to same=0 held="" at="nothing was moved"
  [ "$1" = check ] || at="the files before it were moved"
  while IFS= read -r -d '' f; do
    to="$3${f#"$2"}"
    if [ -e "$to" ] || [ -L "$to" ]; then
      if [ -f "$to" ] && cmp -s "$f" "$to"; then
        [ "$1" = check ] || { rm -f "$f"; same=$((same + 1)); }
        continue
      fi
      printf 'bionic: archive refused — %s already holds other content; %s\n' "$to" "$at"
      return 1
    fi
    [ "$1" = check ] && continue
    { mkdir -p "${to%/*}" && mv "$f" "$to"; } 2>/dev/null || {
      printf 'bionic: archive refused — mv failed for %s -> %s; %s\n' "$f" "$to" "$at"
      return 1
    }
  done < <(find "$2" ! -type d -print0 2>/dev/null)
  [ "$1" = check ] && return 0
  [ ! -d "$2" ] || find "$2" -depth -type d -empty -delete 2>/dev/null
  [ "$same" = 0 ] || held=" ($same already there)"
  printf 'bionic: archived %s -> %s%s\n' "$2" "$3" "$held"
}
