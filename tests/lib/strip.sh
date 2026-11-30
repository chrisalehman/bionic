#!/bin/bash
# tests/lib/strip.sh — a shell file's text with its comments stripped, through the count's lexer
# (payload/scripts/lib/line.sh `_LINE_LEX_AWK` in its strip mode), so the count and this proof read one comment rule.
#
#   strip.sh --text <file>                    prints the file's stripped text.
#   strip.sh --same <rev-a> <rev-b> [<file>…] compares each file's stripped text at both commits, every tracked `*.sh`
#                                             at either one when none is named; run in the repository. Prints
#                                             `same <n> files` and exits 0, or one line a file that is not the same
#                                             and exits 1:
#       differs <file>:<line>       the first line where the stripped texts part, numbered as at <rev-b>
#       kept-changed <file>:<line>  the same, where that line is a comment a program reads (STRIP_KEPT)
#       missing <file> <rev>        the file is a shell file at the other commit and not at <rev>
# Exit 2: a usage error, a revision that is no commit, or no lexer. bash 3.2; not shipped.
unset BASH_ENV ENV
set -u -o pipefail

HERE="$(cd "$(dirname "$0")" && pwd)" || exit 2
st_refuse() { echo "strip: refused — $1" >&2; exit 2; }
set +u
# shellcheck source=/dev/null
. "$HERE/../../payload/scripts/lib/line.sh" >/dev/null 2>&1
set -u
[ -n "${_LINE_LEX_AWK:-}" ] || st_refuse "no lexer: payload/scripts/lib/line.sh did not load"

# The comment lines a program reads, kept byte for byte: shellcheck directives, the suite markers, the loader's and
# the heavy-class table's bounds, a suite's `# pins:` header (hooks/poker/plan.sh) and the banner
# tests/dispatch-preflight-5.test.sh finds by its line.
STRIP_KEPT='^#[[:space:]]*shellcheck[[:space:]]|^#[[:space:]]*[[]WALL: |^# --- bionic-loader/v2 (BEGIN|END)|^# HEAVY-CLASS-TABLE-(BEGIN|END)|^# pins:[[:space:]]|^# =* THE WATCH WALL$'

st_strip() { LC_ALL=C awk -v strip=1 -v num="$1" -v keep="$STRIP_KEPT" "$_LINE_LEX_AWK"; }   # <num> < text

case "${1:-}" in
  --text)
    [ $# -eq 2 ] || st_refuse "usage: strip.sh --text <file>"
    [ -f "$2" ] || st_refuse "$2 is no file"
    st_strip 0 < "$2"; exit $? ;;
  --same) [ $# -ge 3 ] || st_refuse "usage: strip.sh --same <rev-a> <rev-b> [<file>…]" ;;
  *) st_refuse "usage: strip.sh --text <file> | --same <rev-a> <rev-b> [<file>…]" ;;
esac
A="$2" B="$3"; shift 3
for r in "$A" "$B"; do
  git rev-parse --verify -q --end-of-options "$r^{commit}" >/dev/null 2>&1 || st_refuse "$r is no commit here"
done
T="$(mktemp -d "${TMPDIR:-/tmp}/strip.XXXXXX")" || st_refuse "no scratch directory"
trap 'rm -rf "$T"' EXIT

# st_list <rev> -> `<object> TAB <path>` for each tracked blob that is no link; with no file named, `*.sh` only
st_list() {
  git ls-tree -r -z "$1" | tr '\0' '\n' | LC_ALL=C awk -F'\t' -v all="$2" '
    { split($1, m, " "); p = substr($0, length($1) + 2)
      if (m[2] == "blob" && m[1] != "120000" && (!all || p ~ /\.sh$/)) print m[3] "\t" p }'
}
all=1; [ $# -eq 0 ] || all=0
st_list "$A" "$all" > "$T/a" && st_list "$B" "$all" > "$T/b" || st_refuse "the trees at $A and $B cannot be listed"
if [ $# -eq 0 ]; then
  cut -f2- "$T/a" "$T/b" | LC_ALL=C sort -u > "$T/files"
else
  printf '%s\n' "$@" > "$T/files"
fi

n=0; bad=0
while IFS= read -r f; do
  n=$((n + 1))
  oa="$(LC_ALL=C awk -F'\t' -v p="$f" 'substr($0, index($0, "\t") + 1) == p { print $1; exit }' "$T/a")"
  ob="$(LC_ALL=C awk -F'\t' -v p="$f" 'substr($0, index($0, "\t") + 1) == p { print $1; exit }' "$T/b")"
  [ -n "$oa" ] || { echo "missing $f $A"; bad=1; }
  [ -n "$ob" ] || { echo "missing $f $B"; bad=1; }
  [ -n "$oa" ] && [ -n "$ob" ] || continue
  [ "$oa" != "$ob" ] || continue
  git cat-file blob "$oa" | st_strip 1 > "$T/sa" && git cat-file blob "$ob" | st_strip 1 > "$T/sb" \
    || st_refuse "$f cannot be read at $A or $B"
  # The first hunk of a diff of the two stripped texts, each line with its kept mark, numbered at <rev-b>: a change or
  # an addition at its first line there, a deletion at the line after the one it follows.
  cut -f2- "$T/sa" > "$T/ta"; cut -f2- "$T/sb" > "$T/tb"
  diff "$T/ta" "$T/tb" > "$T/d"
  [ $? -le 1 ] || st_refuse "$f cannot be compared"
  [ -s "$T/d" ] || continue
  LC_ALL=C awk -F'\t' -v f="$f" '
    NR == FNR { BL[FNR] = $1; next }
    /^[0-9]/ { if (h) exit; h = 1; op = $0; sub(/^[0-9,]+/, "", op); y = substr(op, 2) + 0; op = substr(op, 1, 1); next }
    /^[<>] k\t/ { kept = 1 }
    END { printf("%s %s:%d\n", kept ? "kept-changed" : "differs", f, op == "d" ? BL[y] + 1 : BL[y]) }' "$T/sb" "$T/d" \
    || st_refuse "$f cannot be compared"
  bad=1
done < "$T/files"

[ "$bad" -eq 0 ] || exit 1
echo "same $n files"
