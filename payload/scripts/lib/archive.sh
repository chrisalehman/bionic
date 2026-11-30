#!/bin/bash
# payload/scripts/lib/archive.sh — Step 9's move of a closed run into the archive.
#
#   archive_run <run-dir>  <run-dir> is the plan's directory under `<docs-root>/plans/`, named by the
#                          epic slug. Moves `specs/<slug>`, `plans/<slug>` and `adrs/<slug>` to
#                          `<archive-root>/<project>/.bionic/<same path>`; `record/` never moves.
#
# Nothing moves while any `*.plan.md` directly under plans/<slug>/ is `run_open` (lib/run.sh): that
# one check tells an open epic from a closed one. `archive-on-close: false` is read first and stops
# everything. Refused before any `mv`, so nothing moves in part: a destination that exists, or an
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

# _archive_leaf <path> -> the last path segment, without `basename`, so no coreutils are needed.
_archive_leaf() {
  case "$1" in
    */) _archive_leaf "${1%/}" ;;
    */*) printf '%s\n' "${1##*/}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# _archive_newest_plan <dir> -> the newest `*.plan.md` directly under <dir>, or nothing; by `-nt`,
# `active_plan`'s comparator, so both pick the same plan.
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

# archive_binding_check <project-root> <run-dir> -> 0 and silent when the newest plan's
# `archive-root:` (the destination the run's approval fixed) is the one config gives today, or the
# plan carries none; 1 and one line naming both when they differ. Both sides are joined by
# `_roots_join`, so a relative and an absolute spelling compare equal.
archive_binding_check() {
  local root="$1" run_dir="$2" plan approved live
  plan="$(_archive_newest_plan "$run_dir")"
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

archive_run() {
  local run_dir="$1"
  if [ -z "$run_dir" ] || [ ! -d "$run_dir" ]; then
    printf 'bionic: archive refused — %s is not a directory\n' "$run_dir"
    return 1
  fi
  run_dir="$(cd "$run_dir" && pwd -P)"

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
  slug="$(_archive_leaf "$run_dir")"

  case "$run_dir" in
    "$droot"/plans/*/) ;;
    "$droot"/plans/*) ;;
    *)
      printf 'bionic: archive refused — %s is not under %s/plans\n' "$run_dir" "$droot"
      return 1
      ;;
  esac

  # The binding is checked before the open-run scan, so a benign skip cannot hide a drifted destination.
  if ! archive_binding_check "$root" "$run_dir"; then
    return 1
  fi

  local plans_dir="$droot/plans/$slug" f
  if [ -d "$plans_dir" ]; then
    while IFS= read -r -d '' f; do
      if run_open "$f"; then
        printf 'bionic: archive skipped — %s still has an open run (%s)\n' "$slug" "$f"
        return 0
      fi
    done < <(find "$plans_dir" -maxdepth 1 -type f -name '*.plan.md' -print0 2>/dev/null)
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
  local i leader src rel dest
  i=0
  while [ "$i" -lt 3 ]; do
    leader="${leaders[$i]}"
    src="$droot/$leader/$slug"
    i=$((i + 1))
    [ -d "$src" ] || continue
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

  # Every destination is checked before any mv.
  i=0
  while [ "$i" -lt "${#dests[@]}" ]; do
    if [ -e "${dests[$i]}" ]; then
      printf 'bionic: archive refused — occupied slot at %s (source untouched)\n' "${dests[$i]}"
      return 1
    fi
    i=$((i + 1))
  done

  # mkdir's own error is dropped: the line below already names the path and the reason.
  mkdir -p "$dest_base" 2>/dev/null || {
    printf 'bionic: archive refused — could not create %s\n' "$dest_base"
    return 1
  }
  [ -f "$origin_file" ] || printf '%s\n' "$root" > "$origin_file"

  local moved=""
  i=0
  while [ "$i" -lt "${#srcs[@]}" ]; do
    mkdir -p "$(dirname "${dests[$i]}")"
    if mv "${srcs[$i]}" "${dests[$i]}"; then
      printf 'bionic: archived %s -> %s\n' "${srcs[$i]}" "${dests[$i]}"
      moved="yes"
    else
      printf 'bionic: archive refused — mv failed for %s -> %s\n' "${srcs[$i]}" "${dests[$i]}"
      return 1
    fi
    i=$((i + 1))
  done

  [ -n "$moved" ] && return 0
  return 1
}
