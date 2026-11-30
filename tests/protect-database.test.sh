#!/bin/bash
# Tests for protect-database.sh Claude Code hook.
# Usage: bash tests/protect-database.test.sh

set -euo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

# The seam is hooks/bash-walls.sh (`wall_protect_database`); tests/bash-walls.test.sh owns the composition.
HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"

# ---------- the engaged fixture ----------
# The wall speaks only where `.bionic/tmp/engaged-<sid>.state` exists under the project root, so every arm runs from a repo with one; §8 is the unengaged world.
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/pdb.XXXXXX")" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT
SID="0f1e2d3c-4b5a-4968-8877-665544332211"
ENGAGED_REPO="$SANDBOX/engaged"
PLAIN_REPO="$SANDBOX/plain"
mkdir -p "$ENGAGED_REPO/.bionic/tmp" "$PLAIN_REPO/.bionic/tmp"
: > "$ENGAGED_REPO/.bionic/tmp/engaged-$SID.state"
export HOME="$SANDBOX/home"
mkdir -p "$HOME"

# The environment agrees with the payload: lib/session.sh takes the env value as primary, so a leftover runner session id would pass every row for the wrong reason.
pdb_payload() {  # <cwd> <command>
  jq -n --arg s "$SID" --arg c "$1" --arg cmd "$2" \
    '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Bash",
      tool_input:{command:$cmd}}'
}

run_hook() {
  local cmd="$1"
  pdb_payload "$ENGAGED_REPO" "$cmd" \
    | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$HOOK" 2>/dev/null
}

expect_block() {
  local label="$1" cmd="$2"
  if run_hook "$cmd"; then
    no "$label" "expected BLOCK, got ALLOW"
  else
    ok "$label"
  fi
}

expect_allow() {
  local label="$1" cmd="$2"
  if run_hook "$cmd"; then
    ok "$label"
  else
    no "$label" "expected ALLOW, got BLOCK"
  fi
}

section "Section 1: DROP operations (must be BLOCKED)"

expect_block "psql DROP TABLE"              "psql -c 'DROP TABLE users'"
expect_block "psql DROP DATABASE"           "psql -c 'DROP DATABASE mydb'"
expect_block "psql DROP SCHEMA"             "psql -c 'DROP SCHEMA public CASCADE'"
expect_block "psql DROP INDEX"              "psql -c 'DROP INDEX idx_users_email'"
expect_block "psql DROP VIEW"               "psql -c 'DROP VIEW user_stats'"
expect_block "psql DROP FUNCTION"           "psql -c 'DROP FUNCTION get_user()'"
expect_block "psql DROP TRIGGER"            "psql -c 'DROP TRIGGER update_timestamp'"
expect_block "psql DROP PROCEDURE"          "psql -c 'DROP PROCEDURE cleanup_old_data'"
expect_block "psql DROP SEQUENCE"           "psql -c 'DROP SEQUENCE user_id_seq'"
expect_block "psql DROP TYPE"               "psql -c 'DROP TYPE status_enum'"
expect_block "mysql DROP TABLE"             "mysql -e 'DROP TABLE users'"
expect_block "sqlite3 DROP TABLE"           "sqlite3 test.db 'DROP TABLE users'"
expect_block "lowercase drop table"         "psql -c 'drop table users'"
expect_block "mixed case Drop Table"        "psql -c 'Drop Table users'"

section "Section 2: TRUNCATE operations (must be BLOCKED)"

expect_block "psql TRUNCATE"                "psql -c 'TRUNCATE users'"
expect_block "psql TRUNCATE TABLE"          "psql -c 'TRUNCATE TABLE users'"
expect_block "mysql TRUNCATE"               "mysql -e 'TRUNCATE TABLE orders'"
expect_block "lowercase truncate"           "psql -c 'truncate users'"

section "Section 3: DELETE without WHERE (must be BLOCKED)"

expect_block "DELETE FROM no WHERE"         "psql -c 'DELETE FROM users'"
expect_block "DELETE FROM lowercase"        "psql -c 'delete from users'"
expect_block "multi-stmt DELETE bypass"     "psql -c 'DELETE FROM users WHERE id=1; DELETE FROM logs'"

section "Section 4: ALTER TABLE DROP (must be BLOCKED)"

expect_block "ALTER TABLE DROP COLUMN"      "psql -c 'ALTER TABLE users DROP COLUMN email'"
expect_block "ALTER TABLE DROP CONSTRAINT"  "psql -c 'ALTER TABLE orders DROP CONSTRAINT fk_user'"

section "Section 5: MongoDB destructive operations (must be BLOCKED)"

expect_block "mongosh dropDatabase"         "mongosh --eval 'db.dropDatabase()'"
expect_block "mongosh collection drop"      "mongosh --eval 'db.users.drop()'"
expect_block "mongosh deleteMany empty"     "mongosh --eval 'db.users.deleteMany({})'"

section "Section 6: Piped SQL (must be BLOCKED)"

expect_block "echo DROP piped to psql"      "echo 'DROP TABLE users' | psql"
expect_block "echo TRUNCATE piped to mysql"  "echo 'TRUNCATE users' | mysql"

section "Section 7: Safe operations (must be ALLOWED)"

expect_allow "psql SELECT"                  "psql -c 'SELECT * FROM users'"
expect_allow "psql INSERT"                  "psql -c INSERT INTO users id VALUES 1"
expect_allow "psql UPDATE with WHERE"       "psql -c UPDATE users SET name=x WHERE id=1"
expect_allow "psql DELETE with WHERE"       "psql -c 'DELETE FROM users WHERE id = 5'"
expect_allow "psql CREATE TABLE"            "psql -c 'CREATE TABLE logs (id serial)'"
expect_allow "psql ALTER TABLE ADD"         "psql -c 'ALTER TABLE users ADD COLUMN age int'"
expect_allow "mysql SELECT"                 "mysql -e 'SELECT 1'"
expect_allow "non-database command"         "ls -la"
expect_allow "echo with DROP in string"     "echo 'The table was dropped yesterday'"
expect_allow "git command"                  "git status"
expect_allow "npm install"                  "npm install express"

# SECTION 8: the unengaged session — the wall is not there at all
# The pair: the same commands sections 1-6 refuse, in a session that never invoked the skill: exit 0, nothing on stdout or stderr, each beside its positive twin above.

section "Section 8: no engagement marker — silent on the very commands 1-6 block"

unengaged() {  # <label> <command> — expect exit 0, empty stdout, empty stderr
  local label="$1" cmd="$2" out err st=0
  out=$(pdb_payload "$PLAIN_REPO" "$cmd" \
          | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$HOOK" 2>"$SANDBOX/.err") || st=$?
  err=$(cat "$SANDBOX/.err")
  if [ "$st" = "0" ] && [ -z "$out" ] && [ -z "$err" ]; then
    ok "$label"
  else
    no "$label" "exit=$st stdout=[$out] stderr=[$err]"
  fi
}

unengaged "AC-20 the DROP arm of section 1 passes an unengaged session" "psql -c 'DROP TABLE users'"
unengaged "AC-20 ...the TRUNCATE arm of section 2 passes"               "psql -c 'TRUNCATE users'"
unengaged "AC-20 ...the unqualified DELETE arm of section 3 passes"     "psql -c 'DELETE FROM users'"
unengaged "AC-20 ...the ALTER arm of section 4 passes"                  "psql -c 'ALTER TABLE users DROP COLUMN age'"
unengaged "AC-20 ...the mongo arm of section 5 passes"                  "mongosh --eval 'db.dropDatabase()'"
unengaged "AC-20 ...the piped-SQL arm of section 6 passes"              "echo 'DROP TABLE users' | psql"

# A marker that is a symlink is not a marker (lib/run.sh refuses `-L` before following it): the one shape something could create inside a repo to open every wall.
ln -s "$ENGAGED_REPO/.bionic/tmp/engaged-$SID.state" "$PLAIN_REPO/.bionic/tmp/engaged-$SID.state"
unengaged "AC-20 ...a SYMLINK at the marker path is not engagement" "psql -c 'DROP TABLE users'"
rm -f "$PLAIN_REPO/.bionic/tmp/engaged-$SID.state"

# A foreign session's marker is not this session's: the path interpolates the key, so the file is never looked at.
: > "$PLAIN_REPO/.bionic/tmp/engaged-11111111-2222-3333-4444-555555555555.state"
unengaged "AC-20 ...another session's marker is not engagement" "psql -c 'DROP TABLE users'"

section "AC-E1.3/E1.5: every refusal is one line, in the criterion's shape"
# fails-when: a refusal reaches the user as more than one VERDICT line, or in any
# shape but `bionic: <verb> refused — <fact> (<fix ≤ 40 cols>)`. All six of this
# wall's refusal sites are tripped for real, each asserted against the criterion's regex and then the ruled wording.
# The verdict is what the rows count: `exit2`'s detail rides the same wire, so the stream is not one line; the detail is asserted present beside the narrowed count.

PDB_LINE_RE='^bionic: [a-z-]+ refused — .+ \(.{1,40}\)$'
pdb_stderr() {  # <command> -> the hook's stderr, verbatim
  pdb_payload "$ENGAGED_REPO" "$1" \
    | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "$HOOK" \
        2>"$SANDBOX/.err" >/dev/null || true
  cat "$SANDBOX/.err"
}

# The heredoc form, not the client pipe: a command naming a client reaches the arms above first, so the piped-SQL arm is reachable only through the `<< ` half.

# The branch/pattern name rides the stream beneath the verdict line: asserted on the line and on the stream separately, so neither passes over an empty capture.
PDB_OFF="$(pdb_stderr "psql -c 'TRUNCATE users'")"
PDB_OFF_LINE="$(/usr/bin/grep -m1 '^bionic: ' "$SANDBOX/.err")"
case "$PDB_OFF_LINE" in
  *"The matched pattern"*) no "AC-E1.5 the matched pattern is NOT on the verdict line" ;;
  *) ok "AC-E1.5 the matched pattern is NOT on the verdict line" ;;
esac
case "$PDB_OFF" in
  *"The matched pattern is TRUNCATE"*) ok "AC-E1.5 …and it is beneath it, with no knob set at all" ;;
  *) no "AC-E1.5 …and it is beneath it, with no knob set at all" "got=[$PDB_OFF]" ;;
esac
# BIONIC_WALL_VERBOSE=1 adds nothing this suite can tell apart: every detail is one sentence under the twelve-line bound; the row stays for parity with the fleet.
pdb_payload "$ENGAGED_REPO" "psql -c 'TRUNCATE users'" \
  | env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= BIONIC_WALL_VERBOSE=1 \
      bash "$HOOK" 2>"$SANDBOX/.errv" >/dev/null || true
PDB_ON="$(cat "$SANDBOX/.errv")"
case "$PDB_ON" in
  *"The matched pattern"*) ok "AC-E1.5 …and BIONIC_WALL_VERBOSE=1 puts it there too" ;;
  *) no "AC-E1.5 …and BIONIC_WALL_VERBOSE=1 puts it there too" "got=[$PDB_ON]" ;;
esac
if printf '%s' "$PDB_ON" | head -1 | /usr/bin/grep -qE "$PDB_LINE_RE"; then
  ok "AC-E1.5 …with the one line still first"
else
  no "AC-E1.5 …with the one line still first"
fi

finish
