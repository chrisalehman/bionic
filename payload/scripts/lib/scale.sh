# payload/scripts/lib/scale.sh — the scale profile: one row per scale, one cell per property, each site reading its
# cell through `scale_cell`. The next property of a scale is a column, never a check.
#
# [WALL: tests/scale-profile.test.sh]
#
#   scale  patrol  rigor   writers   regression  branch            integrate  dealing
#   task   no      single  3         no          any               pr         piece
#   wave   yes     double  uncapped  yes         wave/<NN>-<slug>  pr         piece+whole
#   epic   yes     double  uncapped  no          epic/<NN>-<slug>  pr         piece
#
#   patrol      `yes` arms the Patrol at engagement and holds the dispatch wall's arming check; read by `scale_patrol`.
#   rigor       the default review rigor; a flag, the intent, the project or the epic may raise it.
#   writers     the writer cap when no person wrote a `parallel-budget:` line; read by lib/fill.sh `fill_cap` alone.
#   regression  the Step 0 regression default (card.sh `regression <scale>`).
#   branch      the working branch's shape: `any`, or a pattern of the run's number and slug (close-out.sh).
#   integrate   `pr`: the branch reaches the integration branch by a pull request; close-out reads the host's merge.
#   dealing     `piece`, or `piece+whole` for one more read of the whole. Who reads at each rigor stays
#               lib/proof.sh's PROOF_DEALING, since a flag can raise a task-scale run to `double`.
#
# SKILL.md's scale table carries these seven columns, and tests/scale-profile.test.sh compares it cell by cell. A site
# that cannot know the scale (no plan, or no `scale:`) does not ask. Bash 3.2; nothing runs at source time.

# The scales are lib/write-gate.sh's list; a caller that cannot load it reads no rows and scale_cell refuses every scale.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need write-gate.sh write_gate_say || :

SCALE_COLUMNS="patrol rigor writers regression branch integrate dealing"
SCALE_ROWS="${WRITE_GATE_SCALES:-}"
SCALE_TABLE="task|no|single|3|no|any|pr|piece
wave|yes|double|uncapped|yes|wave/<NN>-<slug>|pr|piece+whole
epic|yes|double|uncapped|no|epic/<NN>-<slug>|pr|piece"

# scale_cell <scale> <column> -> that cell on stdout, exit 0. A scale or a column the table does
# not hold: nothing on stdout, one line on stderr naming the words it takes, exit 1.
scale_cell() {
  local scale="${1:-}" col="${2:-}" i=0 c n="" row
  for c in $SCALE_COLUMNS; do
    i=$((i + 1))
    [ "$c" = "$col" ] && n=$((i + 1))
  done
  case " $SCALE_ROWS " in
    *" $scale "*) [ -n "$scale" ] ;;
    *) false ;;
  esac || {
    printf "scale.sh: '%s' is no scale — use %s\n" "$scale" "$(write_gate_or "$SCALE_ROWS")" >&2
    return 1
  }
  if [ -z "$n" ]; then
    printf "scale.sh: '%s' is no column — use patrol, rigor, writers, regression, branch, integrate or dealing\n" "$col" >&2
    return 1
  fi
  row="$(printf '%s\n' "$SCALE_TABLE" | awk -F'|' -v s="$scale" '$1 == s')"
  printf '%s\n' "$row" | awk -F'|' -v n="$n" '{ print $n }'
}

# scale_patrol <plan> -> `no` when the plan's scale has no Patrol, else `yes`; exit 0 either way. No plan, no readable
# `scale:` or an unknown scale reads `yes`: an unreadable scale never silences a Patrol that may be needed.
scale_patrol() {  # <plan>
  local cell
  declare -F plan_frontmatter_get >/dev/null 2>&1 || { printf 'yes\n'; return 0; }
  cell="$(scale_cell "$(plan_frontmatter_get "${1:-}" scale 2>/dev/null)" patrol 2>/dev/null)" || cell=yes
  if [ "$cell" = no ]; then printf 'no\n'; else printf 'yes\n'; fi
  return 0
}

# The test type's tier, which decides the keys its block owes (walls.sh `keys_for_tier`): the one map between the
# Test design's words and the matrix's tier. A bare tier (`T2`, any case) is itself.
SCALE_TEST_TIERS="static=T0 unit=T1 hermetic=T2 live=T3 human=T4"

# scale_tier_awk -> the awk text of `tier_of(type)`: the tier SCALE_TEST_TIERS gives a type (any case, blanks
# trimmed), a bare T<n> as itself, else "". Built from the table, so an awk pass reads the map without a copy.
scale_tier_awk() {
  local c
  printf '%s\n' 'function tier_of(t) {' \
    '  t = tolower(t); gsub(/^[ \t]+|[ \t]+$/, "", t)' \
    '  if (t ~ /^t[0-9]+$/) return "T" substr(t, 2)'
  for c in $SCALE_TEST_TIERS; do
    printf '  if (t == "%s") return "%s"\n' "${c%%=*}" "${c#*=}"
  done
  printf '%s\n' '  return ""' '}'
}
