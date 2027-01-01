#!/bin/bash
set +x +v
# tests/lib/release-check.sh <list path> [--limits] — this repo's `release-check:` command. The release gate runs it from the
# repository being published, from the last release to the working head; a non-zero exit refuses the release.
# SIXTEEN CHECKS, each always run; the exit is 0 only when all pass. A failing line is ONE line after `release-check: `, exit 1;
# a check that cannot run is ONE line, exit 2.
#   1. the name scan (tests/lib/name-scan.sh <list path>, same cwd and environment). Its output passes through.
#   2. the version pair: the newest `## <version> — <date>` heading in CHANGELOG.md equals `.version` in
#      payload/.claude-plugin/plugin.json, both read from the tree at BIONIC_CHECK_HEAD (default HEAD) with `git show`.
#   3. the Known limits: every standing finding rated `defer` (lib/proof.sh `proof_findings_standing`) of the plan whose frontmatter says `release: <version>`
#      (found under BIONIC_CHECK_PROJECT, else this checkout's top; read from the working files) that states its
#      sentence must stand under the entry's `### Known limits`, both sides folded by lib/loader.sh `text_fold`. One that
#      states none, or `-`, is refused for a release at or past LIM_RULE_FROM only. No plan, or no stated deferral,
#      passes with one `known-limits:` line. A sentence, or a plan's standing findings, that cannot be read, the run's kept
#      state unread, is one line naming its id or plan, and the check is exit 2: a load that failed never reads as a deferral with no sentence.
#      Checks 3, 4, 13, 15 and 16 ask only a run that changes the entry (`entry_asked`): with BIONIC_CHECK_BASE named and its
#      entry equal to the head's, each failing line is printed after `<prefix>: note — ` and the check passes.
#   4. the landing numbers: the entry's `### The landing numbers` fenced block must equal, field for field except
#      `killed=`, what the head's own `hooks/session-poker.sh release-note --at <head> --on <instant> <plan>` prints; a landing the head
#      holds and the entry's head does not is refused unless it carried the entry. An entry naming no head is refused for
#      a release at or past NUMS_RULE_FROM.
#   5. the tests' and the workshop's sizes: non-whitespace characters of the tracked `*.sh` files under tests/, and under
#      tools/, in the tree at BIONIC_CHECK_HEAD, each against its ceiling raised by the net the newest open run's plan
#      states for it when that plan's Step 3 is approved and the net is above 0 (`plan_size_net`: its rows'
#      `tests-adds:`, `tests-removes:`, `tools-adds:` and `tools-removes:`). A pass prints `test-size: <tests>/<ceiling> ·
#      room <n> — against <whose>` and `tools-size: ` the same. No shell file outside tests/ and tools/ is exit 2, for
#      check 7 has no code to count.
#   6. the copies: payload/scripts/one-reader-check.sh over `git archive` of BIONIC_CHECK_HEAD; a pass prints one
#      `one-reader:` line. Its limit is that the head's two lists of allowed copies name nothing this copy's do not.
#   7. the two sizes: executable and comment characters, each against its ceiling (the room raises the executable one:
#      the first number in the words of the latest `size-room` approval in the log of the newest open run under
#      BIONIC_CHECK_PROJECT, read by `plan_size_room`; none, or unreadable, is 0). A pass prints `size: executable
#      <n>/<r>[+<room>] · room <n> · comment <n>/<r> · room <n>`; with a room, both lines end `; room <n> named by <who>`.
#   8. the copies of text: tests/lib/copies.sh from BIONIC_CHECK_BASE (else the release) to the head; a pass prints its
#      `copies:` line.
#   9. the pages: the judge's tools/ts/render.ts --check in `git archive` of the head; a head with no agents-src/ passes.
#  10. the uncalled tests: `dead_fns` at the head, less those uncalled at BIONIC_CHECK_BASE (else the release), each
#      refused by name; a pass prints one `dead-tests:` line.
#  11. a SC_CEILING count above the release's own holds only as `starts-raise: <command> <ceiling>` in the approved plan.
#  12. the project's own git config holds no identity.
#  13. the figures the entry states twice (`figures_check`): a limit its opening names under Known limits, a size count
#      stated at a head equal to `--count` there, a command's ceiling equal to SC_CEILING's. A pass prints one `figures:` line.
#  14. no command takes the person's words (`words_check`): an agent would type them; an act that needs the person asks. A pass
#      prints one `words:` line.
#  15. the measured figures: from FIGS_RULE_FROM on, the entry's landing numbers state each figure beside 2.12.0's (`figs_check`).
#  16. each bad result the plan's run was released over at the head stands, with the person's reason, under the entry's
#      `### The reviews` (`over_check`). An entry with no such part passes until the release is approved: `release` writes it.
# Checks 5 and 7 hold a number at its ceiling: the line `<name> <release> <n>` tests/lib/size.ceiling states for it at
# the head (`tests`, `tools`, `comment`) against the commit BIONIC_CHECK_RELEASE names, else the release's count. A line stated
# against another release is not held, so a copy of the file in a fixture with its own release states nothing there.
# A stated number above the release's is refused, for a ceiling only falls; a stated line that is no number is exit 2. A head over a ceiling is admitted when not above the base's, unless
# the base is the release: at the release check that would admit a head over a lower stated ceiling. No release named,
# no number is held.
# A mismatch prints ONE line naming both versions, exit 1. A missing list path, a list that is no file, and a pair that
# cannot be read are each ONE line and exit 2.
# LIMITS: `--limits` after the list holds checks 5, 7 and 11 and the limit of 6, and makes no reading. The word comes last, for a
# copy that does not know it then makes every check.
# COUNT MODE: `release-check.sh --count <rev>` prints `<tests> <code> <executable> <comment> <tools>` for the tree at <rev> and
# exits with ratio_count's status; no revision named is a refusal, 2. `release-check.sh --words <rev>` runs check 14 alone.
# The whole check runs under LC_ALL=C, exported at its head, and so does every program it starts.
# bash 3.2. Not part of the shipped plugin.
unset BASH_ENV ENV
set -u -o pipefail
export LC_ALL=C

HERE="$(cd "$(dirname "$0")" && pwd)" || exit 2
set +u
# shellcheck source=/dev/null
. "$HERE/../../payload/scripts/lib/line.sh" >/dev/null 2>&1
# shellcheck source=/dev/null
. "$HERE/../../payload/scripts/lib/size.sh" >/dev/null 2>&1
set -u
# ratio_count <rev> -> `<tests> <code> <executable> <comment> <tools>`, the non-whitespace characters of the tree's shell
# files: the proof under tests/, the product elsewhere, and the workshop under tools/, which only this repository runs;
# status 1 when the tree cannot be read, 2 with no shell file outside tests/ and tools/, 3 when its blobs cannot be read,
# 4 with no comment lexer or no count. The sides and the count are payload/scripts/lib/size.sh's, over every `*.sh`.
ratio_count() {
  local lst
  [ -n "${_LINE_LEX_AWK:-}" ] && declare -F size_count >/dev/null || return 4
  lst="$(git ls-tree -r -z "$1" 2>/dev/null | tr '\0' '\n' | awk -F'\t' '
    { split($1, m, " "); if (m[2] == "blob" && m[1] != "120000") print m[3] " \t" substr($0, length($1) + 2) }' | size_sides '*.sh')"
  if [ -z "$lst" ] && ! git rev-parse --verify -q "$1^{tree}" >/dev/null 2>&1; then
    return 1
  fi
  case "$lst" in *' C'|*' C'$'\n'*) ;; *) return 2 ;; esac
  printf '%s\n' "$lst" | git cat-file --batch='%(objectsize) %(rest)' 2>/dev/null | size_count || return 3
}

# words_check <rev> -> each line of <rev>'s shell files under hooks/ and payload/scripts/ with a place for the person's
# words: a quoted placeholder naming them, or a flag taking them, its usage or its parse, `=` form included. 0 none, 1
# a line, 2 unread.
WORDS_RE="'<[^<>]*(words|reply|said|message|typed)[^<>]*>'|--(words|said|reply|typed)( +'?<|=)|--(words|said|reply|typed)(=[*])?[|)]"
words_check() {
  local out rc
  git rev-parse -q --verify "$1^{tree}" >/dev/null 2>&1 || { echo "release-check: refused — the words search cannot read $1"; return 2; }
  out="$(git grep -nIE -e "$WORDS_RE" "$1" -- 'hooks/*.sh' 'payload/scripts/*.sh' 2>&1)"; rc=$?
  case "$rc" in
    1) echo "words: no command at $1 takes the person's words"; return 0 ;;
    0) printf '%s\n' "$out" | awk -v q="'" '{ sub(/^[^:]*:/, ""); split($0, f, ":")
         print "release-check: " f[1] ":" f[2] " has a place for the person" q "s words; an agent would type them, so drop it" }'
       return 1 ;;
  esac
  echo "release-check: refused — the words search failed at $1: $out"; return 2
}
if [ "${1:-}" = --words ]; then
  [ -n "${2:-}" ] || { echo "release-check: refused — usage: release-check.sh --words <rev>" >&2; exit 2; }
  words_check "$2"; exit $?
fi
if [ "${1:-}" = --count ]; then
  [ -n "${2:-}" ] || { echo "release-check: refused — usage: release-check.sh --count <rev>" >&2; exit 2; }
  ratio_count "$2"; exit $?
fi

refusals=0
status=0

list="${1:-}"
if [ -z "$list" ]; then
  echo "release-check: refused — usage: release-check.sh <list path>" >&2
  exit 2
fi
if [ ! -f "$list" ]; then
  echo "release-check: refused — the list path is not a file" >&2
  exit 2
fi

limits=""; [ "${2:-}" != --limits ] || limits=1
head="${BIONIC_CHECK_HEAD:-HEAD}"

changelog="$(git show "$head:CHANGELOG.md" 2>/dev/null)" || changelog=""
plugin="$(git show "$head:payload/.claude-plugin/plugin.json" 2>/dev/null)" || plugin=""

chg_version="$(printf '%s\n' "$changelog" | sed -n 's/^## \([0-9][0-9.]*[0-9]\)[[:space:]].*/\1/p' | head -n 1)"
plugin_version="$(printf '%s' "$plugin" | jq -r '.version // empty' 2>/dev/null)" || plugin_version=""

if [ -n "$limits" ]; then
  chg_version=""  # no version, so no check of the entry
elif [ -z "$chg_version" ]; then
  echo "release-check: refused — no release heading in CHANGELOG.md at $head"
  refusals=1
elif [ -z "$plugin_version" ]; then
  echo "release-check: refused — no version in payload/.claude-plugin/plugin.json at $head"
  refusals=1
elif [ "$chg_version" != "$plugin_version" ]; then
  echo "release-check: version mismatch — CHANGELOG.md says $chg_version, plugin.json says $plugin_version"
  status=1
fi

LIM_RULE_FROM=1.24.0
# lim_version_at_least <a> <b> -> exit 0 when dotted version <a> is at or past <b>, compared as integers per part.
lim_version_at_least() {
  local a="$1" b="$2" x y
  while [ -n "$a$b" ]; do
    x="${a%%.*}"; y="${b%%.*}"
    case "$a" in *.*) a="${a#*.}" ;; *) a="" ;; esac
    case "$b" in *.*) b="${b#*.}" ;; *) b="" ;; esac
    x="${x%%[!0-9]*}"; y="${y%%[!0-9]*}"
    x=$((10#${x:-0})); y=$((10#${y:-0}))
    [ "$x" -gt "$y" ] && return 0
    [ "$x" -lt "$y" ] && return 1
  done
  return 0
}
entry_part() {
  printf '%s\n' "$1" | awk -v v="$2" -v h="### $3" '
    /^## / { inb = (index($0, "## " v " ") == 1); inp = 0; next }
    !inb { next }
    /^### / { t = $0; sub(/[[:space:]]+$/, "", t); inp = (t == h); next }
    inp'
}
rel_load() {
  local lib f
  lib="$HERE/../../payload/scripts/lib"
  command -v jq >/dev/null 2>&1 || { echo "release-check: refused — $1 needs jq, to fold as the sentences were written"; return 2; }
  for f in loader.sh run.sh proof.sh worktree.sh line.sh; do
    # shellcheck source=/dev/null
    [ -f "$lib/$f" ] && . "$lib/$f" >/dev/null 2>&1 || { echo "release-check: refused — $1 cannot load $lib/$f"; return 2; }
  done
  TOP="${BIONIC_CHECK_PROJECT:-}"
  [ -n "$TOP" ] || TOP="$(git rev-parse --show-toplevel 2>/dev/null)"
  [ -n "$TOP" ] && TOP="$(cd "$TOP" && pwd -P)" || {
    echo "release-check: refused — $1 finds no checkout top"; return 2; }
  DROOT="$(docs_root "$TOP")" || DROOT=""
}
rel_plans() {
  local f
  while IFS= read -r -d '' f; do
    [ "$(plan_frontmatter_get "$f" release 2>/dev/null)" = "$1" ] && printf '%s\n' "$f"
  done < <([ -z "$DROOT" ] || _run_candidates "$DROOT" 2>/dev/null)
}
lim_check() {
  local ver="$1" cl="$2" plans plan kl id s r p t st src n=0 un=0 bad=0 unread=0 pu stand
  rel_load "the Known limits check" || return 2
  plans="$(rel_plans "$ver")"
  if [ -z "$plans" ]; then
    echo "known-limits: $ver — no plan under ${DROOT:-$TOP} names release: $ver, so no deferred sentence is held"
    return 0
  fi
  kl="$(text_fold "$(entry_part "$cl" "$ver" 'Known limits')")"
  while IFS= read -r plan; do
    [ -n "$plan" ] || continue
    n=0 un=0 pu=0
    if ! stand="$(proof_findings_standing "$plan" "$TOP" 2>/dev/null)"; then
      echo "release-check: $ver could not read the standing findings of $plan (the run's kept state is unread)"
      unread=1
      continue
    fi
    while read -r id s r p t; do
      [ "$p" = defer ] || continue
      # Exit 2 is a load that failed: the sentence may stand, so the id is unread, never unstated.
      src="$(proof_finding_stated "$plan" "$id")"
      if [ "$?" -eq 2 ]; then
        echo "release-check: $ver could not read the stated sentence of $id (the run's kept state is unread)"
        pu=1 unread=1
        continue
      fi
      st="$(text_fold "$src")"
      if ! lim_version_at_least "$ver" "$LIM_RULE_FROM"; then
        { [ -z "$st" ] || [ "$st" = - ]; } && continue
      fi
      if [ -z "$st" ] || [ "$st" = - ]; then
        echo "release-check: $ver defers $id with no stated sentence; state it or fix it"
        un=$((un + 1)); bad=1
        continue
      fi
      n=$((n + 1))
      case "$kl" in *"$st"*) continue ;; esac
      echo "release-check: Known limits of $ver omit the deferred sentence of $id: $st"
      bad=1
    done <<LIM_STAND
$stand
LIM_STAND
    if [ "$pu" -ne 0 ]; then :
    elif [ "$n" -eq 0 ] && [ "$un" -eq 0 ]; then echo "known-limits: $ver — $plan states no deferred sentence"
    elif [ "$bad" -eq 0 ]; then echo "known-limits: $ver carries the $n deferred sentences of $plan"; fi
  done <<LIM_PLANS
$plans
LIM_PLANS
  [ "$unread" -eq 0 ] || return 2
  return "$bad"
}
# head_tree <check> -> $t/tree, the head written out; the subshell's exit removes it. A caller never declares `t` local:
# the exit trap reads it after the caller has returned, and a local one is gone by then.
head_tree() {
  t="$(mktemp -d "${TMPDIR:-/tmp}/release-check.XXXXXX")" || { echo "release-check: refused — no scratch directory for $1"; return 2; }
  trap 'rm -rf "$t"' EXIT
  mkdir "$t/tree" && git archive "$head" | tar -x -C "$t/tree" \
    || { echo "release-check: refused — the tree at $head cannot be written out for $1"; return 2; }
}
NUMS_RULE_FROM=2.3.0
nums_fence() {
  printf '%s\n' "$1" | awk '
    index($0, "`landing-report --rows` at ") == 1 { h = 1; next }
    h && /^```/ { if (f) exit; f = 1; next }
    f'
}
# nums_holds <rev> <line> -> 0 when CHANGELOG.md at <rev> holds <line> whole; grep reads to the end, or pipefail fails.
nums_holds() {
  git show "$1:CHANGELOG.md" 2>/dev/null | /usr/bin/grep -xF -- "$2" >/dev/null
}
nums_check() {
  local ver="$1" cl="$2" hl at on plan said rep h12 row c bad=0
  hl="$(entry_part "$cl" "$ver" 'The landing numbers' | /usr/bin/grep -E -m 1 '^`landing-report --rows` at [0-9a-f]{40} on [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z:$')"
  at="${hl#* at }"; at="${at%% *}"; on="${hl##* on }"; on="${on%:}"
  if [ -z "$hl" ]; then
    if lim_version_at_least "$ver" "$NUMS_RULE_FROM"; then
      echo "release-check: $ver holds no landing numbers; paste release-note"; return 1
    fi
    echo "landing-numbers: $ver — the entry names no head its numbers were rendered at, so none is held to the report"
    return 0
  fi
  rel_load "the landing numbers check" || return 2
  plan="$(rel_plans "$ver" | head -n 1)"
  if [ -z "$plan" ]; then
    echo "landing-numbers: $ver — no plan under ${DROOT:-$TOP} names release: $ver, so its numbers are not held to the report"
    return 0
  fi
  h12="${at:0:12}"
  head_tree "the landing numbers check" || return 2
  [ -f "$t/tree/hooks/session-poker.sh" ] || { echo "release-check: refused — the head $h12 holds no release-note verb (hooks/session-poker.sh)"; return 2; }
  rep="$(cd "$TOP" && bash "$t/tree/hooks/session-poker.sh" release-note --at "$at" --on "$on" "$plan" 2>&1)" || {
    echo "release-check: refused — release-note cannot render the landing report at $h12: $(printf '%s\n' "$rep" | head -n 1)"; return 2; }
  said="$(nums_fence "$(entry_part "$cl" "$ver" 'The landing numbers')")"
  rep="$(nums_fence "$rep")"
  if [ "$said" != "$rep" ]; then
    awk -v ver="$ver" -v h="$h12" '
      FILENAME == ARGV[1] { e[++ne] = $0; next }
      { r[++nr] = $0 }
      END {
        if (ne != nr) { printf "release-check: the landing numbers of %s hold %d lines where the landing report at %s holds %d\n", ver, ne, h, nr; exit 1 }
        for (i = 1; i <= ne; i++) {
          n = split(e[i], a, " "); m = split(r[i], b, " "); if (m > n) n = m
          for (k = 1; k <= n; k++) {
            if (a[k] == b[k] || (a[k] ~ /^killed=/ && b[k] ~ /^killed=/)) continue
            printf "release-check: the landing numbers of %s say %s where the landing report at %s says %s\n", ver, (a[k] == "" ? "nothing" : a[k]), h, (b[k] == "" ? "nothing" : b[k])
            bad = 1; break
          }
        }
        exit bad
      }' <(printf '%s\n' "$said") <(printf '%s\n' "$rep") || bad=1
  fi
  while IFS='|' read -r row c; do
    git merge-base --is-ancestor "$c" "$head" 2>/dev/null || continue
    ! git merge-base --is-ancestor "$c" "$at" 2>/dev/null || continue
    if nums_holds "$c" "$hl" && ! nums_holds "$c^1" "$hl"; then continue; fi
    [ "$(worktree_row_kind "$plan" "$row")" != integrate ] || continue
    echo "release-check: the landing numbers of $ver are at $h12, and $row landed after them at ${c:0:12}; render them again with release-note"
    bad=1
  done < <(bionic_need reader.sh reader_q_log && reader_q_log "$plan" --ev published 2>/dev/null \
    | awk -F'|' "$_LINE_FIELDS_AWK"'(r = line_kv("row")) != "" && (c = line_kv("commit")) != "" && !s[r "|" c]++ { print r "|" c }')
  [ "$bad" -ne 0 ] || echo "landing-numbers: $ver agrees with the landing report at $h12"
  return "$bad"
}
FIGS_RULE_FROM=2.13.0
FIGS_STANDING="run-seconds file-seconds files-over-300 tests-characters alerts-answered fix-to-ready-seconds"
# figs_check <version> <changelog text> -> from FIGS_RULE_FROM on, each measured figure the entry's landing numbers state
# beside 2.12.0's, a line `figure: <label> · 2.12.0 <was> · now <now>` with both values read: the six the verb
# measures, and a line of the record's figures.tsv each. A label that is missing or states `-` is refused, one line.
figs_check() {
  local ver="$1" cl="$2" fence plan log labels l n=0 bad=0
  lim_version_at_least "$ver" "$FIGS_RULE_FROM" || return 0
  fence="$(nums_fence "$(entry_part "$cl" "$ver" 'The landing numbers')")"
  labels="$(printf '%s\n' $FIGS_STANDING)"
  rel_load "the figures check" || return 2
  plan="$(rel_plans "$ver" | head -n 1)"
  if [ -n "$plan" ] && bionic_need reader.sh reader_log && log="$(reader_log "$plan" 2>/dev/null)" && [ -f "${log%/*}/figures.tsv" ]; then
    labels="$labels
$(awk -F'\t' '$1 != "" { print $1 }' "${log%/*}/figures.tsv")"
  fi
  while IFS= read -r l; do
    n=$(( n + 1 ))
    printf '%s\n' "$fence" | awk -v p="figure: $l · 2.12.0 " 'index($0, p) == 1 { split(substr($0, length(p) + 1), a, " · now ")
      if (a[1] !~ /^-?$/ && a[2] !~ /^-?$/) ok = 1 } END { exit !ok }' \
      || { echo "release-check: the landing numbers of $ver hold no figure $l beside 2.12.0's"; bad=1; }
  done <<< "$labels"
  [ "$bad" -ne 0 ] || echo "figures-stated: $ver states $n figures beside 2.12.0's"
  return "$bad"
}
# size_lines -> tests/lib/size.ceiling as the head holds it.
size_lines() { git show "$head:tests/lib/size.ceiling" 2>/dev/null; }
# ceiling <name> <the release's number> -> CEIL and CEIL_WHO: the number tests/lib/size.ceiling states for <name> at the
# head, else the release's; 1 after one line when the stated number is above the release's, 2 when it is no number.
ceiling() {
  local s
  s="$(size_lines | awk -v k="$1" '$1 == k { print $2, $3 }' | while read -r r n; do
    [ "$(git rev-parse -q --verify "$r^{commit}")" != "$relc" ] || echo "${n:-?}"; done | tail -n 1)"
  CEIL="$2" CEIL_WHO="the release at ${rel:0:12}"
  [ -n "$s" ] || return 0
  case "$s" in *[!0-9]*) echo "release-check: refused — tests/lib/size.ceiling at $head states $1 as $s, not a number"; return 2 ;; esac
  [ "$s" -le "$2" ] || { echo "release-check: tests/lib/size.ceiling states $1 $s, above the release's $2 at ${rel:0:12}; a ceiling only falls"; return 1; }
  CEIL="$s" CEIL_WHO="the ceiling tests/lib/size.ceiling states"
}
# field_of <n> <words...> -> the nth word, 0 when there is none.
field_of() { shift "$1" 2>/dev/null || set --; echo "${1:-0}"; }
unheld() { echo "$1 — no release named, so the $2 are not held"; }
# kind_check <label> <field> <name> <growth> -> one kind of check 5: field <field> of the count against the ceiling
# <name> holds it to, raised by the growth the approved plan states for it when that is above 0.
kind_check() {
  local lab="$1" f="$2" nm="$3" g="$4" t bt="" said="" c
  t="$(field_of "$f" $head_n)"
  [ -n "$rel" ] || { unheld "$lab $t" "$nm"; return; }
  [ -n "$rel_n" ] || { echo "release-check: refused — $lab cannot count the release at $rel"; return 2; }
  ceiling "$nm" "$(field_of "$f" $rel_n)" || return
  [ "$g" -gt 0 ] || g=0
  c=$(( CEIL + g )); [ "$g" -eq 0 ] || said=", plus $g the approved plan states"
  [ -z "$base_n" ] || bt="$(field_of "$f" $base_n)"
  size_over "$lab" "$t" "$c" "$c" "$bt" "$CEIL_WHO" "$nm" "$g" || return 1
  echo "$lab $t/$c · $(room_say "$c" "$t") — against $CEIL_WHO$said"
}
# tests_check -> check 5, the tests' and the workshop's characters, each against its ceiling.
tests_check() {
  local gt=0 gw=0
  case "$head_rc" in
    0) : ;;
    1) echo "release-check: refused — test-size cannot read the tree at $head"; return 2 ;;
    2) echo "release-check: refused — test-size finds no shell file outside tests/ and tools/ at $head, so there is no code to count"; return 2 ;;
    4) echo "release-check: refused — test-size finds no comment lexer in the judge's payload/scripts/lib/line.sh or no count in its payload/scripts/lib/size.sh"; return 2 ;;
    *) echo "release-check: refused — test-size cannot read the shell files at $head"; return 2 ;;
  esac
  [ -z "$rel" ] || read -r gt gw <<< "$(size_card plan_size_net)"
  [[ $gt =~ ^-?[0-9]+$ ]] || gt=0; [[ $gw =~ ^-?[0-9]+$ ]] || gw=0
  kind_check test-size: 1 tests "$gt"; fold_rc $?
  kind_check tools-size: 5 tools "$gw"; fold_rc $?
}
# approved_text -> the newest open run's plan as step 3 approved it.
approved_text() {
  local top r
  top="${BIONIC_CHECK_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null)}"
  ( set +u; cd "$top" 2>/dev/null && . "$HERE/../../payload/scripts/lib/loader.sh" >/dev/null 2>&1 \
    && . "$HERE/../../payload/scripts/lib/run.sh" >/dev/null 2>&1 && r="$(open_runs "$top" 2>/dev/null)" && r="${r%%$'\n'*}" && [ -n "$r" ] \
    && bionic_need plan-read.sh budget_text && budget_text "$r" && [ "$BUDGET_SOURCE" = approved ] && cat "$BUDGET_TEXT" ) 2>/dev/null
}
# sc_table <rev> -> the SC_CEILING pairs payload/scripts/lib/ceilings.sh holds at <rev>.
sc_table() { git show "$1:payload/scripts/lib/ceilings.sh" 2>/dev/null | sed -n 's/^SC_CEILING="\(.*\)"$/\1/p'; }
# sc_of <pairs> <command> -> the command's number in the pairs; nothing when they hold none.
sc_of() { tr ' ' '\n' <<< "$1" | awk -F= -v k="$2" '$1 == k && $2 ~ /^[0-9]+$/ { print $2; exit }'; }
starts_check() {
  local ceil=payload/scripts/lib/ceilings.sh f h="" n=0 r=0 bad=0 w cmd c t txt=""
  f="$(sc_table "$head")"; [ -n "$f" ] || { echo "starts: $head holds no table in $ceil"; return 0; }
  [ -n "$rel" ] || { set -- $f; unheld "starts: $# commands" starts; return; }
  [ -z "$relc" ] || h="$(sc_table "$relc")"
  for w in $f; do
    cmd="${w%=*}" c="${w#*=}"
    case "$c" in ''|*[!0-9]*) echo "release-check: refused — $ceil gives $cmd no number"; return 2 ;; esac
    n=$(( n + 1 )) t="$(sc_of "$h" "$cmd")"
    [ "$c" -gt "${t:--1}" ] || continue
    r=$(( r + 1 )); [ -n "$txt" ] || txt="$(approved_text)"
    grep -qxF "starts-raise: $cmd $c" <<< "$txt" && continue
    echo "release-check: $ceil states $cmd $c, the release${rel:+ at ${rel:0:12}} holds ${t:-none}, and the approved plan states no starts-raise: $cmd $c"; bad=1
  done
  [ "$bad" -eq 0 ] || return 1
  echo "starts: $n commands, $r raised, each stated"
}
# figures_sentences -> stdin one sentence a line: a paragraph, list item, table row or heading joined, split after `. `.
figures_sentences() {
  awk 'function out(   n, s, i) { n = split(p, s, "[.] "); for (i = 1; i <= n; i++) if (s[i] != "") print s[i]; p = "" }
    /^[ \t]*$/ || /^(- |[*] |[|]|#|```)/ { out() }
    { sub(/^[ \t]+/, ""); if ($0 != "") p = p (p == "" ? "" : " ") $0 }
    END { out() }'
}
# figures_ids -> each `AC-<n>.<m>` and `D<n>` stdin names as a word, one a line.
figures_ids() {
  awk '{ t = $0
    while (match(t, /AC-[0-9]+[.][0-9]+|D[0-9]+/)) {
      b = RSTART > 1 ? substr(t, RSTART - 1, 1) : " "; a = substr(t, RSTART + RLENGTH, 1)
      if (b !~ /[A-Za-z0-9_-]/ && a !~ /[A-Za-z0-9_]/) print substr(t, RSTART, RLENGTH)
      t = substr(t, RSTART + RLENGTH) } }'
}
# figures_limits <entry> <known limits> -> each limit the opening names that Known limits omit, then the count read.
figures_limits() {
  local ids kl id n=0 bad=0
  ids="$(printf '%s\n' "$1" | awk 'NR > 1 && /^(### |[|]|[*][*])/ { exit } NR > 1' | figures_sentences \
    | awk '/not met|carried/' | figures_ids | awk '!s[$0]++')"
  kl=" $(printf '%s\n' "$2" | figures_ids | tr '\n' ' ')"
  for id in $ids; do
    n=$(( n + 1 ))
    case "$kl" in *" $id "*) ;; *) echo "release-check: the opening states $id; Known limits omit it"; bad=1 ;; esac
  done
  echo "$n"; return "$bad"
}
# figures_counts <entry> -> each `--count` group the entry states at `<hex>`, and each tests/lib/size.ceiling line whose
# comment holds `at <hex>`, that differs from `--count` there, then the count read; a head that is no commit here is not
# held, one line; 2 when one cannot be counted.
figures_counts() {
  local w hex nm x y c="" ph="" n=0 bad=0
  while read -r w hex nm x; do
    [ "$w" != entry ] || w="the entry"
    if [ "$hex" != "$ph" ]; then
      ph="$hex" c=""
      if ! git rev-parse -q --verify "$hex^{commit}" >/dev/null; then
        echo "figures: $hex is no commit here, so the counts $w states at it are not held"
      else c="$(ratio_count "$hex")" || { echo "release-check: refused — figures cannot count $hex, the head $w names"; return 2; }; fi
    fi
    [ -n "$c" ] || continue
    case "$nm" in count) y="$c" ;; tests) y="$(field_of 1 $c)" ;; comment) y="$(field_of 4 $c)" ;; tools) y="$(field_of 5 $c)" ;; *) continue ;; esac
    n=$(( n + 1 )); [ "$x" = "$y" ] && continue
    echo "release-check: $w states $nm $x; --count says $y"; bad=1
  done < <(printf '%s\n' "$1" | figures_sentences | awk '{ t = $0
      while (match(t, /`[0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+` at `[0-9a-f]+`/)) {
        m = substr(t, RSTART + 1, RLENGTH - 2); t = substr(t, RSTART + RLENGTH); g = m; h = m
        sub(/` at `.*/, "", g); sub(/.*` at `/, "", h); if (length(h) >= 7) print "entry", h, "count", g } }'
    size_lines | awk '/^[ \t]*#/ || !/#/ { next }
      { c = $0; sub(/^[^#]*#/, "", c) }
      match(c, /(^|[ \t])at `?[0-9a-f]+/) { h = substr(c, RSTART, RLENGTH); sub(/.*at `?/, "", h)
        if (length(h) >= 7) print "tests/lib/size.ceiling", h, $1, $3 }')
  echo "$n"; return "$bad"
}
# figures_ceilings <entry> -> each `ceiling of <n>` stated for `the <command> command` that differs from SC_CEILING at
# the head, then the count read.
figures_ceilings() {
  local t cmd x y n=0 bad=0
  t="$(sc_table "$head")"
  while read -r cmd x; do
    y="$(sc_of "$t" "$cmd")"; [ -n "$y" ] || continue
    n=$(( n + 1 )); [ "$x" = "$y" ] && continue
    echo "release-check: the entry states $cmd $x; SC_CEILING says $y"; bad=1
  done < <(printf '%s\n' "$1" | figures_sentences | awk 'match($0, /ceiling of [0-9][0-9,]*/) {
      x = substr($0, RSTART + 11, RLENGTH - 11); gsub(/,/, "", x); t = $0
      while (match(t, /[Tt]he [a-z][a-z-]* command/)) { print substr(t, RSTART + 4, RLENGTH - 12), x; t = substr(t, RSTART + RLENGTH) } }')
  echo "$n"; return "$bad"
}
# figures_check <version> <changelog text> -> check 13, the three readings' lines; 1 when one differs, 2 when one cannot run.
figures_check() {
  local e kl lo co go rl rc rg o
  e="$(entry_text "$2" "$1")"; kl="$(entry_part "$2" "$1" 'Known limits')"
  lo="$(figures_limits "$e" "$kl")"; rl=$?
  co="$(figures_counts "$e")"; rc=$?
  go="$(figures_ceilings "$e")"; rg=$?
  [ "$rc" -le 1 ] || { printf '%s\n' "$co"; return 2; }
  for o in "$lo" "$co" "$go"; do printf '%s\n' "$o" | sed '$d'; done
  [ $(( rl | rc | rg )) -eq 0 ] || return 1
  echo "figures: ${lo##*$'\n'} limits, ${co##*$'\n'} counts, ${go##*$'\n'} ceilings agree"
}
over_check() {
  local ver="$1" cl="$2" plan over part l bad=0
  rel_load "the check of what was released over" || return 2
  plan="$(rel_plans "$ver" | head -n 1)"; [ -n "$plan" ] || return 0
  over="$(release_over "$plan" "$(git rev-parse --verify -q "$head^{commit}")" 2>/dev/null)"
  case $? in 0) ;; 1) return 0 ;; *) echo "release-check: $ver could not read what the person released over (the run's kept state is unread)"; return 2 ;; esac
  part="$(text_fold "$(entry_part "$cl" "$ver" 'The reviews')")"
  if [ -z "$part" ] && ! proof_approved "$plan" release; then
    echo "released-over: $ver — its entry lists no reviews yet; release $ver writes them, each bad result released over among them"
    return 0
  fi
  while IFS= read -r l; do
    case "$part" in *"$(text_fold "$l")"*) continue ;; esac
    echo "release-check: The reviews of $ver omit a bad result released over: ${l#- }; release $ver, or once approved reviews-part <the integrate row>, writes it"
    bad=1
  done <<< "$over"
  [ "$bad" -ne 0 ] || echo "released-over: $ver names each bad result released over, with the person's reason"
  return "$bad"
}
fold_rc() {
  case "$1" in
    0) : ;;
    1) [ "$status" -ne 0 ] || status=1 ;;
    *) refusals=1 ;;
  esac
}
entry_text() {
  printf '%s\n' "$1" | awk -v v="$2" '/^## / { inb = (index($0, "## " v " ") == 1) } inb'
}
# entry_asked <version> -> 0 when this run asks the entry: no range named, the base unreadable, or the base's entry
# differs from the head's or is absent.
entry_asked() {
  local base="${BIONIC_CHECK_BASE:-}" was
  [ -n "$base" ] || return 0
  was="$(git show "$base:CHANGELOG.md" 2>/dev/null)" || return 0
  [ "$(entry_text "$was" "$1")" != "$(entry_text "$changelog" "$1")" ]
}
# entry_rule <check> <prefix> <version> <changelog text> -> the check's lines and exit when the entry is asked; else its
# failing lines after `<prefix>: note — `, one line saying why, and exit 0. A refusal (exit 2) is never softened.
entry_rule() {
  local chk="$1" pre="$2" out rc
  if entry_asked "$3"; then "$chk" "$3" "$4"; return; fi
  out="$("$chk" "$3" "$4")"; rc=$?
  if [ "$rc" -ne 1 ]; then [ -z "$out" ] || printf '%s\n' "$out"; return "$rc"; fi
  printf '%s\n' "$out" | sed "s/^release-check: /$pre: note — /"
  echo "$pre: $3 — this range leaves the entry as it was, so these are notes; a range that changes the entry refuses them"
  return 0
}
if [ -n "$chg_version" ]; then
  ( set +u; entry_rule lim_check known-limits "$chg_version" "$changelog" ); fold_rc $?
  ( set +u; entry_rule nums_check landing-numbers "$chg_version" "$changelog" ); fold_rc $?
  ( set +u; entry_rule figs_check figures-stated "$chg_version" "$changelog" ); fold_rc $?
  ( set +u; entry_rule over_check released-over "$chg_version" "$changelog" ); fold_rc $?
fi
# size_card <function> [<budget>] -> what lib/plan-read.sh <function> prints for the newest open run under the project;
# 1 with none.
size_card() {
  local top r L="$HERE/../../payload/scripts/lib"
  top="${BIONIC_CHECK_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null)}"
  r="$(set +u; . "$L/run.sh" >/dev/null 2>&1 && open_runs "$top" 2>/dev/null | head -n 1)" && [ -n "$r" ] \
    && (set +u; cd "$top" && . "$L/run.sh" && . "$L/plan.sh" && . "$L/plan-read.sh" && "$1" "$r" ${2:+"$2"}) 2>/dev/null
}
rule_of() { set -- $(size_card budget_rule "$1"); case "${2:-}" in ''|*[!0-9]*) echo 0 ;; *) echo "$2" ;; esac; }
room_say() { if [ "$2" -le "$1" ]; then echo "room $(( $1 - $2 ))"; else echo "over $(( $2 - $1 ))"; fi; }
# size_room -> `<n> <who>` of the newest open run's size-room approval, through its one reader; `0` when none.
size_room() {
  local r
  r="$(size_card plan_size_room)" || r=0
  case "${r%% *}" in ''|*[!0-9]*) r=0 ;; esac
  printf '%s\n' "$r"
}
# size_over <label> <n> <ceiling> <ceiling shown> <base's n> <whose ceiling> <budget> <amount> -> over the ceiling and the
# base's, `overrun: <budget> <use>/<amount> · within|past <rule>`, the landing's protocol; past the rule, 1.
size_over() {
  local a u
  [ "$2" -gt "$3" ] && { [ -z "${5:-}" ] || [ "$2" -gt "$5" ]; } || return 0
  a="$(rule_of "$7")" u=$(( $2 - $3 + $8 ))
  [ "$2" -gt $(( $3 + a )) ] || { echo "overrun: $7 $u/$8 · within $a"; return 0; }
  echo "release-check: $1 $2/$4 · over $(( $2 - $3 )) — the landing grows it past $6$said"
  echo "overrun: $7 $u/$8 · past $a"
  return 1
}
size_check() {
  local x m rx rm cx xl r bx="" bm="" bad=0 said="" cw=""
  [ "$head_rc" -eq 0 ] || return 0
  set -- $head_n; x="$3" m="$4"
  [ -n "$rel" ] || { unheld "size: executable $x · comment $m" sizes; return; }
  [ -n "$rel_n" ] || { echo "release-check: refused — size cannot count the release at $rel"; return 2; }
  set -- $rel_n; rx="$3"
  ceiling comment "$4" || { [ $? -eq 1 ] || return 2; bad=1; }
  rm="$CEIL"; [ "$CEIL" = "$4" ] || cw=", the comment against $CEIL_WHO"
  r="$(size_room)"; cx=$(( rx + ${r%% *} )) xl="$rx"
  [ "$cx" -eq "$rx" ] || { xl="$rx+${r%% *}"; said="; room ${r%% *} named by ${r#* }"; }
  [ -z "$base_n" ] || { set -- $base_n; bx="$3" bm="$4"; }
  size_over "size: executable" "$x" "$cx" "$xl" "$bx" "the release at ${rel:0:12}" code "${r%% *}" || bad=1
  size_over "size: comment" "$m" "$rm" "$rm" "$bm" "$CEIL_WHO" comment 0 || bad=1
  [ "$bad" -ne 0 ] || echo "size: executable $x/$xl · $(room_say "$cx" "$x") · comment $m/$rm · $(room_say "$rm" "$m") — against the release at ${rel:0:12}$cw$said"
  return "$bad"
}
rel="${BIONIC_CHECK_RELEASE:-}"
head_n="$(ratio_count "$head")"; head_rc=$?
relc="$(git rev-parse -q --verify "$rel^{commit}")"
base_n=""
if [ -n "${BIONIC_CHECK_BASE:-}" ] && [ "$(git rev-parse -q --verify "$BIONIC_CHECK_BASE^{commit}")" != "$relc" ]; then
  base_n="$(ratio_count "$BIONIC_CHECK_BASE")" || base_n=""
fi
rel_n=""; [ -z "$rel" ] || rel_n="$(ratio_count "$rel")" || rel_n=""
tests_check; fold_rc $?
size_check; fold_rc $?
starts_check; fold_rc $?
[ -z "$chg_version" ] || { ( set +u; entry_rule figures_check figures "$chg_version" "$changelog" ); fold_rc $?; }

conclude() { [ "$refusals" -eq 0 ] || [ "$status" -ne 0 ] || status=2; exit "$status"; }
# kept_of -> stdin's two lists of allowed copies, `<list> <place>` a line; 1 unless each is one plain line.
kept_of() {
  awk '!/^[ \t]*#/ && /(READER_FILES|KEPT_COPIES)[+]?=/ {
      if ($0 !~ /^[A-Z_]+="[^"$`\\]*"$/) bad = 1
      k = $0; sub(/=.*/, "", k); s[k]++; gsub(/^[^"]*"|"$/, ""); for (i = 1; i <= NF; i++) print k, $i }
    END { exit bad || s["READER_FILES"] != 1 || s["KEPT_COPIES"] != 1 }'
}
# kept_check -> the limit of check 6, read as text so none of the head's code runs, and held to this copy's lists, not the
# release's, so moving the judge stays the way to admit a copy.
kept_check() {
  local f=payload/scripts/one-reader-check.sh was now
  was="$(kept_of < "$HERE/../../$f")" && now="$(git show "$head:$f" 2>/dev/null | kept_of)" \
    || { echo "release-check: refused — $f, the judge's or the one at $head, does not state its two lists plainly"; return 2; }
  awk -v f="$f" 'NR == FNR { w[$0]; next }
    !($0 in w) { b = 1; print "release-check: " f " admits " $2 " in " $1 ", as the judge does not; use the one home, or move the judge with check-from" }
    END { exit b }' <(echo "$was") <(echo "$now") && echo "kept-copies: none new"
}
if [ -n "$limits" ]; then kept_check; fold_rc $?; conclude; fi

# copies_check -> the judge's copy check over the head's tree; 0 passes, 1 a refused copy, 2 not run. In a subshell, so its scratch goes with it.
copies_check() {
  local orc="$HERE/../../payload/scripts/one-reader-check.sh" out rc
  if ! git cat-file -e "$head:hooks" 2>/dev/null || ! git cat-file -e "$head:payload/scripts" 2>/dev/null; then
    echo "one-reader: $head holds no hooks/ and payload/scripts/, so no copy to count"; return 0
  fi
  [ -f "$orc" ] || { echo "release-check: refused — the judge holds no copy check at $orc"; return 2; }
  head_tree "the copy check" || return 2
  out="$(bash "$orc" "$t/tree" 2>"$t/err")"; rc=$?
  case "$rc" in
    0) printf '%s\n' "$out" | awk -F= 'NF == 2 && $1 ~ /^[a-z_]+$/ && $2 ~ /^[0-9]+$/ { s = s (s == "" ? "" : " ") $0 } END { print "one-reader: " s }' ;;
    1) sed 's/^/release-check: /' "$t/err" ;;
    *) echo "release-check: refused — the copy check could not read the tree at $head: $(tr '\n' ' ' < "$t/err")" ;;
  esac
  return "$rc"
}
( set +u; copies_check ); fold_rc $?

text_copies_check() {
  local from="${BIONIC_CHECK_BASE:-${BIONIC_CHECK_RELEASE:-}}" out rc
  [ -n "$from" ] || { echo "copies: no base named, so no copy is counted"; return 0; }
  out="$(bash "$HERE/copies.sh" "$from" "$head")"; rc=$?
  if [ "$rc" -eq 0 ]; then printf '%s\n' "$out"; else printf '%s\n' "$out" | sed 's/^/release-check: /'; fi
  return "$rc"
}
text_copies_check; fold_rc $?

# render_check -> 0 passes, 1 a page differs, 2 not run. In a subshell.
render_check() {
  local r=tools/ts/render.ts b out
  git cat-file -e "$head:agents-src" 2>/dev/null || { echo "render: $head holds no agents-src/"; return 0; }
  b="$(command -v bun || ls "$(git rev-parse --git-common-dir)"/../.bionic/tools/bun-*/bun 2>/dev/null | tail -1)"
  head_tree "the render check" || return 2
  cp "$HERE/../../$r" "$t/tree/$r" && out="$("$b" --no-install "$t/tree/$r" --check 2>&1)" \
    && { echo "render: every generated page at $head matches its render"; return 0; }
  out="$(echo "$out" | sed -nE 's/^([^ :]*):.* it (has .* sources give .*|is not there)$/\1/p' | xargs)"
  [ -n "$out" ] || { echo "release-check: refused — $r cannot render $head by the Bun '$b'"; return 2; }
  echo "release-check: a generated page differs from its render at $head: $out"; return 1
}
( set +u; render_check ); fold_rc $?
# dead_fns <rev> -> `<path>:<line> <name>` per function a tests/ shell file defines at the top level that no line under
# tests/, hooks/, payload/scripts/ or agents-src/ names outside comments and its one definition, unless the line above
# it opens `# called by a built name`; status 4 with no comment lexer, else nonzero when the tree cannot be read.
dead_fns() {
  [ -n "${_LINE_LEX_AWK:-}" ] || return 4
  git ls-tree --full-tree -r -z "$1" -- tests hooks payload/scripts agents-src | tr '\0' '\n' | awk -F'\t' '
    { split($1, m, " "); p = substr($0, length($1) + 2)
      if (m[2] == "blob" && m[1] != "120000") print m[3], (p !~ /\.sh$/ ? "R" : index(p, "tests/") == 1 ? "T" : "S"), p }' \
  | git cat-file --batch='%(objectsize) %(rest)' | awk '
    function words(s,   n, w, i) { n = split(s, w, /[^A-Za-z0-9_]+/); for (i = 1; i <= n; i++) N[w[i]]++ }
    left <= 0 { left = $1 + 1; side = $2; f = substr($0, length($1 $2) + 3); ln = 0; pl = ""
      d = 1; K[1] = "c"; PD[1] = 0; inh = 0; nh = 0; hq = 1; next }
    { left -= length($0) + 1; ln++; mk = pl ~ /^[ \t]*# called by a built name/; pl = $0 }
    side == "R" { words($0); next }
    inh { words($0) }
  '"$_LINE_LEX_AWK"'
    { c = com == "" ? $0 : substr($0, 1, length($0) - length(com)); words(c)
      if (side == "T" && LK0 == "c" && match(c, /^[ \t]*(function[ \t]+[A-Za-z_][A-Za-z0-9_]*|[A-Za-z_][A-Za-z0-9_]*[ \t]*\(\))/)) {
        s = substr(c, 1, RLENGTH); sub(/^[ \t]*(function[ \t]+)?/, "", s); sub(/[^A-Za-z0-9_].*$/, "", s)
        S[++ns] = f ":" ln; SN[ns] = s; ND[s]++; if (mk) M[s] = 1 } }
    END { if (left > 0) exit 1; for (i = 1; i <= ns; i++) if (N[SN[i]] <= ND[SN[i]] && !(SN[i] in M)) print S[i], SN[i] }'
}
# dead_check -> each uncalled function at the head that the base (else the release) does not leave uncalled, refused
# by name; with neither named, every one. A fixture that carries part of the tests keeps its own uncalled ones.
dead_check() {
  local from="${BIONIC_CHECK_BASE:-${BIONIC_CHECK_RELEASE:-}}" d was=""
  d="$(dead_fns "$head")" || { echo "release-check: refused — dead-tests cannot read the shell files at $head"; return 2; }
  [ -z "$d" ] || [ -z "$from" ] || was="$(dead_fns "$from")" || was=""
  d="$(printf '%s\n' "$was" | awk 'NR == FNR { w[$2]; next } NF && !($2 in w)' - <(printf '%s\n' "$d"))"
  [ -n "$d" ] || { echo "dead-tests: none${from:+ added since ${from:0:12}}"; return 0; }
  printf '%s\n' "$d" | awk '{ print "release-check: " $1 " defines " $2 ", which no line calls" }'
  return 1
}
dead_check; fold_rc $?
words_check "$head"; fold_rc $?

id_c="$(git config --local --get-regexp '^user\.(name|email)$' | tr '\n' ' ')"
if [ -z "$id_c" ]; then echo "identity: the project's own config holds none"; else echo "release-check: the project's own git config holds ${id_c% }"; fold_rc 1; fi

bash "$HERE/name-scan.sh" "$list" || { rc=$?; [ "$status" -ne 0 ] || status="$rc"; }

conclude
