# payload/scripts/lib/scale.sh — the scale profile, SCALE_TABLE: one row per scale, one cell per property, each read
# through `scale_cell`. The next property of a scale is a column, never a check.
#
# [WALL: tests/scale-profile.test.sh]
#
# patrol arms the Patrol and holds the dispatch wall's arming check (`scale_patrol`) · rigor is the default review
# rigor, which a flag, the intent, the project or the epic may raise · writers caps writers when no person wrote a
# `parallel-budget:` line (lib/fill.sh `fill_cap`) · regression is Step 0's default · branch is the working branch's
# shape (close-out.sh) · integrate `pr` reaches the integration branch by a pull request · dealing `piece+whole` adds a
# read of the whole; who reads at each rigor stays lib/proof.sh PROOF_DEALING. SKILL.md's scale table holds the same
# cells. A site that cannot know the scale does not ask. Without lib/write-gate.sh's list every scale is refused.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need write-gate.sh write_gate_say || :

SCALE_COLUMNS="patrol rigor writers regression branch integrate dealing"
SCALE_ROWS="${WRITE_GATE_SCALES:-}"
SCALE_TABLE="task|no|single|3|no|any|pr|piece
wave|yes|double|uncapped|yes|wave/<NN>-<slug>|pr|piece+whole
epic|yes|double|uncapped|no|epic/<NN>-<slug>|pr|piece"

# scale_cell <scale> <column> -> that cell, rc 0; for one the table does not hold, the words it takes on stderr, rc 1.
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

# scale_patrol <plan> -> `no` when the plan's scale has no Patrol, else `yes`, rc 0: an unreadable scale never
# silences a Patrol that may be needed.
scale_patrol() {
  local cell
  declare -F plan_frontmatter_get >/dev/null 2>&1 || { printf 'yes\n'; return 0; }
  cell="$(scale_cell "$(plan_frontmatter_get "${1:-}" scale 2>/dev/null)" patrol 2>/dev/null)" || cell=yes
  if [ "$cell" = no ]; then printf 'no\n'; else printf 'yes\n'; fi
  return 0
}

# A test type's tier (walls.sh `keys_for_tier`), the one map from the Test design's words; a bare tier is itself.
# `measure` is TM, a measured target: not a rung of the ladder, so no step judges it as one (walls.sh `matrix_measure_read`).
SCALE_TEST_TIERS="static=T0 unit=T1 hermetic=T2 live=T3 human=T4 measure=TM"

# scale_tier_awk -> the awk text of `tier_of(type)`, built from SCALE_TEST_TIERS so awk reads the map without a copy.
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
