# tests/lib/poker-helpers.sh — the fixture helpers a suite of the poker loads together, so no suite lists them. Source
# it after resolve-roots.sh and assert.sh; one that does not load stops the suite.
PH_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
for PH_HELPER in bound-marker roster-row swept-marker live-answer plan-fixture fixed-reading; do
  [ -r "$PH_HERE/$PH_HELPER.sh" ] && . "$PH_HERE/$PH_HELPER.sh" \
    || { echo "poker-helpers.sh: cannot load $PH_HERE/$PH_HELPER.sh" >&2; exit 1; }
done
