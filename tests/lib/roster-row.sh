# tests/lib/roster-row.sh — the one `roster-state/v1` fixture builder
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     . "$(dirname "$0")/lib/roster-row.sh"
# Every function delegates to `roster_row` (payload/scripts/lib/roster.sh), the production writer, so no fixture carries
# its own format string; the damaged shapes are real rows with a part removed. `roster_row_fixture` fills every field a
# suite did not name with RECOGNISABLE defaults (`toolu_01FIXTURE`, `2026-09-02T00:00:00Z`); later arguments win.

# roster_row_fixture <key=value>... -> one complete row, through the production writer. Unknown keys are refused by
# `roster_row` itself.
roster_row_fixture() {  # <key=value>...
  roster_row \
    status=confirmed \
    session=fixturesession \
    name=agent \
    agent_id=a000 \
    launched_at=2026-09-02T00:00:00Z \
    subagent_type=implementor \
    model=opus \
    deliverable= \
    source=declared \
    duration= \
    progress= \
    claims= \
    cadence= \
    absent= \
    waiver= \
    tool_use_id=toolu_01FIXTURE \
    plan=none \
    "$@"
}

# roster_row_no_plan <key=value>... -> the row as written before `plan=` existed: a real row with that field removed, for
# the cases about a pre-`plan=` roster.
roster_row_no_plan() {  # <key=value>...
  roster_row_fixture "$@" | sed 's/|plan=[^|]*$//'
}

# roster_row_prefix_only <key=value>... -> the schema token and the first three fields, for a reader that selects rows
# by a literal prefix.
roster_row_prefix_only() {  # <key=value>...
  roster_row_fixture "$@" | cut -d'|' -f1-4
}

if ! type -t roster_row >/dev/null 2>&1; then
  . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/roster.sh"
fi

# roster_row_schema -> the row's schema token, taken off a row the production writer just wrote, for a reader that
# selects rows by prefix.
roster_row_schema() {
  roster_row status= | cut -d'|' -f1
}

# Resolved once at source time, so a reader says `"^${ROSTER_ROW_SCHEMA}|"` without a subshell per assertion.
ROSTER_ROW_SCHEMA="$(roster_row_schema)"
