#!/bin/bash
# tests/lib/line-drill.sh — rows driven through the landing line of this checkout's head, on a scratch clone.
#   bash tests/lib/line-drill.sh <dir> <rows> <stagger seconds> <file>...
# <dir>, new or empty, holds the clone (project/, branch wave/x at HEAD), each row's words (T<n>.out) and the report.
# Row T<n> appends a no-op line to the n-th file, lands on the suites tests/CENSUS.md names for it, and says ready
# <stagger> seconds after the row before. Ready, its drainer and the report are the clone's scripts, with every
# variable naming another plugin root unset; the gate is the machine's. rc 1 when a row did not land. Not a suite.
set -uo pipefail
[ $# -ge 4 ] || { echo "usage: bash tests/lib/line-drill.sh <dir> <rows> <stagger seconds> <file>..." >&2; exit 2; }
SRC="$(cd "$(dirname "$0")/../.." && pwd -P)"; D="$1"; N="$2"; S="$3"; shift 3; F=("$@")
[ "${#F[@]}" -ge "$N" ] || { echo "line-drill.sh: $N rows need $N files" >&2; exit 2; }
mkdir -p "$D" && D="$(cd "$D" && pwd -P)" && [ -z "$(ls -A "$D")" ] || { echo "line-drill.sh: $D is not new or empty" >&2; exit 2; }
for v in $(compgen -e); do
  case "$v" in BIONIC_GATE_DIR|BIONIC_TEST_JOBS_CEILING) ;; BIONIC_*|CLAUDE_PLUGIN_ROOT|CLAUDE_PROJECT_DIR) unset "$v" ;; esac
done
export CLAUDE_CODE_SESSION_ID=dd111111-2222-4333-8444-555555555555
P="$D/project"; PL="$P/.bionic/docs/plans/epic-x/wave-x.plan.md"; REC="$P/.bionic/docs/record/wave-x"; g() { git -C "$P" "$@"; }
git clone -q "$SRC" "$P" && g checkout -q -b wave/x "$(git -C "$SRC" rev-parse HEAD)" && g config user.name drill \
  && g config user.email drill@example.invalid && g config commit.gpgsign false && mkdir -p "${PL%/*}" "$REC" || exit 1
[ ! -f "$SRC/.bionic/config.yaml" ] || cp "$SRC/.bionic/config.yaml" "$P/.bionic/" || exit 1
printf -- '---\nworking-branch: wave/x\ncanonical_sdlc_version: 15\n---\n# the drill\n\n## Tasks\n\n%s\n%s\n' \
  '| id | step | kind | task | deps | size | serves | Files | artifact |' '|---|---|---|---|---|---|---|---|---|' > "$PL"
at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
for e in step\|n={1,2,3,4} 'approval|key=step3|by=drill|said=approved'; do printf 'run/v1|ev=%s|at=%s\n' "$e" "$at"; done > "$REC/run.log"
for i in $(seq 1 "$N"); do
  t="T$i"; f="${F[i-1]}"
  L="$(awk -F' [|] ' -v f="$f" '$1 ~ /\.test\.sh$/ { split($4, w, /[ :]/); if (w[1] == f && !s[$1]++) { printf "%s%s", c, $1; c = "," } }' "$P/tests/CENSUS.md")"
  [ -n "$L" ] || { echo "line-drill.sh: tests/CENSUS.md names no suite for $f" >&2; exit 2; }
  g worktree add -q -b "wt/$t" ".worktrees/$t" wave/x && ln -s "$P/.bionic" "$P/.worktrees/$t/.bionic" \
    && printf ': drill %s\n' "$t" >> "$P/.worktrees/$t/$f" && git -C "$P/.worktrees/$t" commit -qam "$t: drill" || exit 1
  printf '| %s | 4 | build | drill row %s | — | 10 | REQ-1 | %s | — |\n' "$t" "$i" "$f" >> "$PL"
  printf 'run/v1|ev=dispatch|row=%s|name=dr-%s|at=%s\nrun/v1|ev=tree|row=%s|path=.worktrees/%s|at=%s\n' "$t" "$t" "$at" "$t" "$t" "$at" >> "$REC/run.log"
  printf '%s %s\n' "$t" "$L" >> "$D/rows"
done
# The fixture libraries load in a subshell, so nothing they set reaches ready or the suites the line runs.
( BIONIC_SCRIPTS_DIR="$P"
  . "$P/tests/lib/bound-marker.sh" && . "$P/tests/lib/roster-row.sh" || exit 1
  seal_fixture "$PL" "$REC/run.log" && bound_marker "$P" "$CLAUDE_CODE_SESSION_ID" "$PL" || exit 1
  while read -r t L; do
    roster_row_fixture status=intended session="$CLAUDE_CODE_SESSION_ID" name="dr-$t" agent_id="a-$t" plan="$PL" row="$t" lands_on="$L"
  done < "$D/rows" >> "$(roster_path "$P" "$CLAUDE_CODE_SESSION_ID")" ) || exit 1
. "$P/tests/lib/carry.sh" || exit 1
echo "line: $P/payload/scripts/spawn-worktree.sh at $(g rev-parse HEAD)"
while read -r t L; do
  ( cd "$P/.worktrees/$t" && carry_call "$REC/line/drain.log" 72000 bash "$P/payload/scripts/spawn-worktree.sh" ready ) > "$D/$t.out" 2>&1 &
  echo "$(date +%H:%M:%S) $t ready, lands on $L"
  [ "$t" = "T$N" ] || sleep "$S"
done < "$D/rows"
wait
( cd "$P" && bash hooks/session-poker.sh landing-report --rows "$PL" ) 2>&1 | tee "$D/report"
rc=0
while read -r t L; do /usr/bin/grep -q "^LANDED $t " "$D/$t.out" || { echo "line-drill.sh: $t did not land: $D/$t.out" >&2; rc=1; }; done < "$D/rows"
exit "$rc"
