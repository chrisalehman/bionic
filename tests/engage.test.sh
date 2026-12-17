#!/bin/bash
# tests/engage.test.sh — hooks/engage.sh, the engagement trigger: invoking the canonical-sdlc skill, by a `Skill` tool
# call (PreToolUse, `tool_input.skill`) or a typed slash command (UserPromptExpansion, `command_name`), writes
# `<root>/.bionic/tmp/engaged-<sid>.state`, which every other wall reads through `engaged_session`.
# The fail direction is inverted here: presence opens the walls, so a false positive (another skill, a foreign sid,
# the `unknown` fallback, a planted symlink) arms the fleet against a session that never consented. Each negative is
# paired with the positive on the SAME fixture. Hermetic: every project is a fixture under a mktemp sandbox.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
HOOK="$BIONIC_HOOKS_DIR/engage.sh"
LIB="$REPO_ROOT/payload/scripts/lib/run.sh"
BINDLIB="$REPO_ROOT/payload/scripts/lib/binding.sh"
HOOKS_JSON="$REPO_ROOT/hooks/hooks.json"
RUNNER="$REPO_ROOT/tests/run.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/engage-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="e40aged1-2222-3333-4444-555555555555"
OTHER_SID="0ther999-8888-7777-6666-555555555555"


make_repo() {  # [name] -> project dir on stdout
  local dir
  dir="$(cd "$(mktemp -d "$SANDBOX/${1:-repo}.XXXXXX")" && pwd -P)"
  mkdir -p "$dir/.bionic/tmp"
  mk_page "$dir/.bionic/docs/plans/wave-01.plan.md" 4
  printf '%s' "$dir"
}

make_repo_planless() {  # -> project dir on stdout
  local dir
  dir="$(cd "$(mktemp -d "$SANDBOX/planless.XXXXXX")" && pwd -P)"
  mkdir -p "$dir/.bionic/tmp"
  printf '%s' "$dir"
}

# A project with NO .bionic at all, git-init'd so `project_root` lands here and not on an ancestor of $TMPDIR.
make_repo_fresh() {  # -> project dir on stdout
  local dir
  dir="$(cd "$(mktemp -d "$SANDBOX/fresh.XXXXXX")" && pwd -P)"
  git -C "$dir" init -q 2>/dev/null
  printf '%s' "$dir"
}

marker_path() { printf '%s/.bionic/tmp/engaged-%s.state' "$1" "$2"; }

mode_of() {  # <file> -> octal permission bits
  stat -f %Lp "$1" 2>/dev/null || stat -c %a "$1" 2>/dev/null
}


skill_payload() {  # <sid> <cwd> <skill>
  jq -nc --arg s "$1" --arg c "$2" --arg k "$3" \
    '{session_id:$s,prompt_id:"p-1",transcript_path:"/dev/null",cwd:$c,
      permission_mode:"default",hook_event_name:"PreToolUse",
      tool_name:"Skill",tool_input:{skill:$k},tool_use_id:"toolu_engage_test"}'
}

expansion_payload() {  # <sid> <cwd> <command_name>
  jq -nc --arg s "$1" --arg c "$2" --arg n "$3" \
    '{session_id:$s,prompt_id:"p-1",transcript_path:"/dev/null",cwd:$c,
      permission_mode:"default",hook_event_name:"UserPromptExpansion",
      expansion_type:"slash_command",command_name:$n,command_args:"",
      command_source:"plugin",prompt:"# Canonical SDLC"}'
}

# The environment agrees with the payload; CLAUDE_PROJECT_DIR is removed so the payload's `cwd` resolves the root.
HOOK_OUT=""; HOOK_ERR=""; HOOK_RC=0
fire() {  # <sid> <json>
  HOOK_OUT=$(env -u CLAUDE_PROJECT_DIR CLAUDE_CODE_SESSION_ID="$1" \
    bash "$HOOK" <<< "$2" 2>"$SANDBOX/.err")
  HOOK_RC=$?
  HOOK_ERR=$(cat "$SANDBOX/.err" 2>/dev/null)
}


ES_ST=0
call_engaged() {  # <root> <sid> -> sets ES_ST
  bash -c '. "$1" || exit 9; engaged_session "$2" "$3"' _ "$LIB" "$1" "$2" >/dev/null 2>&1
  ES_ST=$?
}


# mk_page <plan> <step> -> a plan page at 15 and its run's log (plan_fixture_log), at <step>: 9 is delivered.
mk_page() {
  local l; l="$(plan_fixture_log "$1")"; mkdir -p "${1%/*}" "${l%/*}"
  printf -- '---\ncanonical_sdlc_version: 15\n---\n' > "$1"
  printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:00:00Z\n' "$2" > "$l"
}
mk_open_plan() {  # <root> <relname> [mmddhhmm-ish touch stamp] -> abs path on stdout
  mk_page "$1/.bionic/docs/plans/$2" 4; [ -n "${3:-}" ] && touch -t "$3" "$1/.bionic/docs/plans/$2"
  printf '%s' "$1/.bionic/docs/plans/$2"
}
mk_closed_plan() {  # <root> <relname> [stamp] -> abs path on stdout
  mk_page "$1/.bionic/docs/plans/$2" 9; [ -n "${3:-}" ] && touch -t "$3" "$1/.bionic/docs/plans/$2"
  printf '%s' "$1/.bionic/docs/plans/$2"
}

mk_nonplan() {  # <root> <relname> -> abs path on stdout
  local p="$1/.bionic/docs/plans/$2"
  mkdir -p "$(dirname "$p")"
  printf 'just notes, no state section and no header anywhere\n' > "$p"
  printf '%s' "$p"
}

plan_of()   { grep -m1 '^plan=' "$1" 2>/dev/null | sed 's/^plan=//'; }
engat_of()  { grep -m1 '^engaged_at=' "$1" 2>/dev/null | sed 's/^engaged_at=//'; }

# rel_stamp <seconds ago> -> a `touch -t` stamp relative to the real clock, since `live_runs` reads real mtime.
rel_stamp() {
  local at=$(( $(date +%s) - $1 ))
  date -r "$at" +%Y%m%d%H%M.%S 2>/dev/null || date -d "@$at" +%Y%m%d%H%M.%S
}

BIND_ST=0; BIND_OUT=""; BIND_ERR=""
call_bind() {  # <root> <sid> <plan|none> -> sets BIND_ST/BIND_OUT/BIND_ERR
  BIND_OUT=$(bash -c 'set -u; . "$1" || exit 9; . "$2" || exit 9; bind_plan "$3" "$4" "$5"' \
    _ "$LIB" "$BINDLIB" "$1" "$2" "$3" 2>"$SANDBOX/.berr")
  BIND_ST=$?
  BIND_ERR=$(cat "$SANDBOX/.berr" 2>/dev/null)
}

OR_OUT=""; OR_ST=0
call_open_runs() {  # <root> -> sets OR_OUT/OR_ST
  OR_OUT=$(bash -c 'set -u; . "$1" || exit 9; open_runs "$2"' _ "$LIB" "$1" 2>/dev/null)
  OR_ST=$?
}

section "E0 — the hook exists, parses, and is executable"

if [ -f "$HOOK" ]; then ok "hooks/engage.sh is on disk"; else no "hooks/engage.sh is on disk" "$HOOK"; fi
if bash -n "$HOOK" 2>"$SANDBOX/.syn"; then ok "engage.sh parses (bash -n)"; else
  no "engage.sh parses (bash -n)" "$(cat "$SANDBOX/.syn")"
fi
if [ -x "$HOOK" ]; then ok "engage.sh carries the exec bit"; else no "engage.sh carries the exec bit"; fi

section "E1 (AC-1) — a Skill call for canonical-sdlc engages the session"

R1="$(make_repo e1)"
M1="$(marker_path "$R1" "$SID")"

fire "$SID" "$(skill_payload "$SID" "$R1" "bionic:canonical-sdlc")"
expect_eq "the plugin-qualified Skill call exits 0" "0" "$HOOK_RC"
expect_empty "…and prints nothing on stdout" "$HOOK_OUT"
if [ -f "$M1" ]; then ok "…and writes the engagement marker"; else
  no "…and writes the engagement marker" "no file at $M1"
fi
expect_contains "the marker names the open plan" \
  "plan=$R1/.bionic/docs/plans/wave-01.plan.md" "$(cat "$M1" 2>/dev/null)"
ENG_AT=$(grep '^engaged_at=' "$M1" 2>/dev/null | sed 's/^engaged_at=//')
if printf '%s' "$ENG_AT" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'; then
  ok "…and an ISO-8601 UTC engaged_at stamp"
else
  no "…and an ISO-8601 UTC engaged_at stamp" "engaged_at was [$ENG_AT]"
fi
expect_eq "the marker is mode 0600" "600" "$(mode_of "$M1")"

rm -f "$M1"
fire "$SID" "$(skill_payload "$SID" "$R1" "canonical-sdlc")"
if [ -f "$M1" ]; then ok "the bare 'canonical-sdlc' Skill call engages too"; else
  no "the bare 'canonical-sdlc' Skill call engages too" "no file at $M1"
fi

BEFORE=$(cat "$M1")
fire "$SID" "$(skill_payload "$SID" "$R1" "canonical-sdlc")"
expect_eq "a second invocation exits 0 (the write is idempotent)" "0" "$HOOK_RC"
expect_eq "…and the marker is still mode 0600 after the overwrite" "600" "$(mode_of "$M1")"
expect_contains "…and still names the plan" "plan=" "$(cat "$M1")"
[ -n "$BEFORE" ] || no "the first marker was non-empty (non-vacuity)" "empty"

section "E2 (AC-2) — no other skill engages anything"

R2="$(make_repo e2)"
M2="$(marker_path "$R2" "$SID")"

for other in bionic:map-instrument-narrow bionic:doctor bionic:browser-verify bionic:help \
             bionic:setup bionic:remove humanizer map-instrument-narrow; do
  rm -f "$M2"
  fire "$SID" "$(skill_payload "$SID" "$R2" "$other")"
  expect_eq "Skill '$other' exits 0" "0" "$HOOK_RC"
  if [ -e "$M2" ]; then no "Skill '$other' writes NO marker" "marker appeared at $M2"; else
    ok "Skill '$other' writes NO marker"
  fi
  fire "$SID" "$(skill_payload "$SID" "$R2" "bionic:canonical-sdlc")"
  if [ -f "$M2" ]; then ok "…paired: canonical-sdlc on the same fixture DOES engage"; else
    no "…paired: canonical-sdlc on the same fixture DOES engage" "no file at $M2 — the negative above was vacuous"
  fi
done

for near in canonical-sdlc-v2 xcanonical-sdlc bionic:canonical-sdlc-helper \
            other:canonical-sdlc "canonical-sdlc " ""; do
  rm -f "$M2"
  fire "$SID" "$(skill_payload "$SID" "$R2" "$near")"
  if [ -e "$M2" ]; then no "the near-miss skill name [$near] writes NO marker" "marker appeared"; else
    ok "the near-miss skill name [$near] writes NO marker"
  fi
done
rm -f "$M2"
fire "$SID" "$(skill_payload "$SID" "$R2" "canonical-sdlc")"
if [ -f "$M2" ]; then ok "…paired: the exact name on the same fixture still engages"; else
  no "…paired: the exact name on the same fixture still engages" "no file at $M2"
fi

rm -f "$M2"
OTHER_TOOL=$(jq -nc --arg s "$SID" --arg c "$R2" \
  '{session_id:$s,transcript_path:"/dev/null",cwd:$c,hook_event_name:"PreToolUse",
    tool_name:"Bash",tool_input:{command:"echo canonical-sdlc",skill:"bionic:canonical-sdlc"}}')
fire "$SID" "$OTHER_TOOL"
if [ -e "$M2" ]; then no "a Bash PreToolUse naming the skill writes NO marker" "marker appeared"; else
  ok "a Bash PreToolUse naming the skill writes NO marker"
fi

rm -f "$M2"
STOP_EV=$(jq -nc --arg s "$SID" --arg c "$R2" \
  '{session_id:$s,transcript_path:"/dev/null",cwd:$c,hook_event_name:"Stop",stop_hook_active:false}')
fire "$SID" "$STOP_EV"
expect_eq "an unrelated event (Stop) exits 0" "0" "$HOOK_RC"
if [ -e "$M2" ]; then no "…and writes NO marker" "marker appeared"; else ok "…and writes NO marker"; fi

section "E3 (AC-3) — the TYPED path: UserPromptExpansion by command name"

R3="$(make_repo e3)"
M3="$(marker_path "$R3" "$SID")"

for name in canonical-sdlc bionic:canonical-sdlc /canonical-sdlc /bionic:canonical-sdlc; do
  rm -f "$M3"
  fire "$SID" "$(expansion_payload "$SID" "$R3" "$name")"
  expect_eq "the expansion of [$name] exits 0" "0" "$HOOK_RC"
  expect_empty "…and prints nothing on stdout" "$HOOK_OUT"
  if [ -f "$M3" ]; then ok "…and engages the session"; else
    no "…and engages the session" "no file at $M3"
  fi
done

for name in loop bionic:help bionic:doctor clear canonical-sdlc-notes ""; do
  rm -f "$M3"
  fire "$SID" "$(expansion_payload "$SID" "$R3" "$name")"
  if [ -e "$M3" ]; then no "the expansion of [$name] writes NO marker" "marker appeared"; else
    ok "the expansion of [$name] writes NO marker"
  fi
  fire "$SID" "$(expansion_payload "$SID" "$R3" "bionic:canonical-sdlc")"
  if [ -f "$M3" ]; then ok "…paired: the real command on the same fixture DOES engage"; else
    no "…paired: the real command on the same fixture DOES engage" "the negative above was vacuous"
  fi
done

section "E5 (AC-17) — registration and the loader idiom"

HJ_ROWS=$(jq -r '
  .hooks | to_entries[] | .key as $ev | .value[]
  | (.matcher // "") as $mt
  | .hooks[] | "\($ev)|\($mt)|\(.command)|\(.timeout // "")"
' "$HOOKS_JSON" 2>/dev/null)

expect_contains "hooks.json registers engage.sh on PreToolUse matcher Skill" \
  'PreToolUse|Skill|${CLAUDE_PLUGIN_ROOT}/hooks/engage.sh|10' "$HJ_ROWS"
expect_contains "hooks.json registers engage.sh on UserPromptExpansion" \
  'UserPromptExpansion||${CLAUDE_PLUGIN_ROOT}/hooks/engage.sh|10' "$HJ_ROWS"
expect_eq "engage.sh is registered exactly twice, and no more" "2" \
  "$(printf '%s\n' "$HJ_ROWS" | /usr/bin/grep -c 'engage\.sh')"

WANT_LINE=$(/usr/bin/grep -m1 '^BIONIC_LIB_WANT=' "$HOOK")
case "$WANT_LINE" in
  BIONIC_LIB_WANT=\"*\") ok "engage.sh declares BIONIC_LIB_WANT" ;;
  *) no "engage.sh declares BIONIC_LIB_WANT" "read: [$WANT_LINE]" ;;
esac
WANTS=$(printf '%s' "$WANT_LINE" | sed -e 's/^BIONIC_LIB_WANT="//' -e 's/"$//')
SOURCED=$(/usr/bin/grep -oE '^\. "\$BIONIC_LIB/[a-z.-]+\.sh"' "$HOOK" \
  | sed -E 's|^\. "\$BIONIC_LIB/||; s|"$||' | sort | tr '\n' ' ' | sed 's/ $//')
expect_eq "engage.sh sources exactly the libraries it wants" \
  "$(printf '%s' "$WANTS" | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')" "$SOURCED"

expect_eq "engage.sh resolves its root through the library" "yes" \
  "$(/usr/bin/grep -q 'project_root "' "$HOOK" && echo yes || echo no)"
expect_eq "engage.sh takes its session id from lib/session.sh" "yes" \
  "$(/usr/bin/grep -q 'session_id "' "$HOOK" && echo yes || echo no)"
expect_eq "engage.sh defines no private root resolver" "" \
  "$(/usr/bin/grep -l '^resolve_project_root()' "$HOOK" 2>/dev/null)"

section "E6 (AC-18) — engagement precedes the plan, and precedes the tree"

R6="$(make_repo_planless)"
M6="$(marker_path "$R6" "$SID")"
fire "$SID" "$(skill_payload "$SID" "$R6" "bionic:canonical-sdlc")"
expect_eq "with no plan on disk the hook still exits 0" "0" "$HOOK_RC"
if [ -f "$M6" ]; then ok "…and still writes the marker"; else no "…and still writes the marker" "no file at $M6"; fi
expect_eq "…whose plan field reads none" "plan=none" "$(head -1 "$M6" 2>/dev/null)"
call_engaged "$R6" "$SID"
expect_eq "…and engaged_session is TRUE with no run open" "0" "$ES_ST"

R7="$(make_repo_fresh)"
M7="$(marker_path "$R7" "$SID")"
if [ -e "$R7/.bionic" ]; then no "the fresh fixture starts with no .bionic (non-vacuity)" "it has one"; else
  ok "the fresh fixture starts with no .bionic (non-vacuity)"
fi
fire "$SID" "$(skill_payload "$SID" "$R7" "bionic:canonical-sdlc")"
expect_eq "a fresh project exits 0" "0" "$HOOK_RC"
if [ -d "$R7/.bionic/tmp" ]; then ok "…and the .bionic/tmp tree is created"; else
  no "…and the .bionic/tmp tree is created" "no directory at $R7/.bionic/tmp"
fi
expect_eq "…and .bionic/.gitignore is exactly '*'" "*" "$(cat "$R7/.bionic/.gitignore" 2>/dev/null)"
if [ -f "$M7" ]; then ok "…and the marker lands in the new tree"; else
  no "…and the marker lands in the new tree" "no file at $M7"
fi

printf 'kept-by-the-project\n' > "$R7/.bionic/.gitignore"
fire "$SID" "$(skill_payload "$SID" "$R7" "bionic:canonical-sdlc")"
expect_eq "a second engagement leaves an existing .bionic/.gitignore alone" \
  "kept-by-the-project" "$(cat "$R7/.bionic/.gitignore" 2>/dev/null)"

R8="$(make_repo_fresh)"
mkdir -p "$SANDBOX/elsewhere/tmp"
ln -s "$SANDBOX/elsewhere" "$R8/.bionic"
fire "$SID" "$(skill_payload "$SID" "$R8" "bionic:canonical-sdlc")"
expect_eq "a symlinked .bionic exits 0" "0" "$HOOK_RC"
if [ -e "$SANDBOX/elsewhere/tmp/engaged-$SID.state" ]; then
  no "…and nothing is written through the symlink" "marker appeared in the link target"
else
  ok "…and nothing is written through the symlink"
fi

R9="$(make_repo_fresh)"
mkdir -p "$R9/.bionic"
printf 'not a directory\n' > "$R9/.bionic/tmp"
fire "$SID" "$(skill_payload "$SID" "$R9" "bionic:canonical-sdlc")"
expect_eq "a non-directory .bionic/tmp exits 0 — reported, never blocking" "0" "$HOOK_RC"
expect_empty "…and prints nothing on stdout" "$HOOK_OUT"
expect_eq "…and leaves the file alone" "not a directory" "$(cat "$R9/.bionic/tmp" 2>/dev/null)"

section "E8 (wave-session-bound-run, AC-7/AC-8/AC-9) — bind_plan, the single writer"
# `payload/scripts/lib/binding.sh` is the ONE writer of the marker (this hook, poker's `bind` verb, the skill's
# bind-on-first-write), so its invariants are asserted once here: the two-line shape, mode 600, the symlink refusal,
# and membership in `open_runs` at the instant of the write. The fail direction is still inverted: a wrong binding
# points a gate at somebody else's run, so every refusal sits beside a positive on the SAME root.

R10="$(make_repo e8)"
P10A="$R10/.bionic/docs/plans/wave-01.plan.md"

M10="$(marker_path "$R10" "$SID")"
rm -f "$M10"
call_bind "$R10" "$SID" "$P10A"
expect_eq "bind_plan to the root's one open plan exits 0" "0" "$BIND_ST"
expect_empty "…and prints nothing on stdout" "$BIND_OUT"
expect_empty "…and nothing on stderr" "$BIND_ERR"
if [ -f "$M10" ]; then ok "…and the marker is a regular file"; else no "…and the marker is a regular file" "no file at $M10"; fi
call_engaged "$R10" "$SID"; E8_OWN=$ES_ST; call_engaged "$R10" e8-other-session
expect_eq "…which engages its own session and no other (engaged_session)" "0|1" "$E8_OWN|$ES_ST"
ST10=$(engat_of "$M10")
printf 'plan=%s\nengaged_at=%s\n' "$P10A" "$ST10" > "$SANDBOX/expect10.state"
if cmp -s "$SANDBOX/expect10.state" "$M10"; then
  ok "…and the marker is byte-for-byte plan= + engaged_at=, newline-terminated"
else
  no "…and the marker is byte-for-byte plan= + engaged_at=, newline-terminated" \
     "got: $(od -An -c "$M10" 2>/dev/null | tr -s ' ')"
fi
if printf '%s' "$ST10" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'; then
  ok "…and engaged_at is an ISO-8601 UTC stamp"
else
  no "…and engaged_at is an ISO-8601 UTC stamp" "engaged_at was [$ST10]"
fi

# (b) Mode 600 over a pre-existing 0644 marker: `>` keeps the old mode, so this catches a writer that dropped chmod.
printf 'plan=none\nengaged_at=2020-01-01T00:00:00Z\n' > "$M10"
chmod 644 "$M10"
expect_eq "the pre-existing marker really is 0644 (non-vacuity)" "644" "$(mode_of "$M10")"
call_bind "$R10" "$SID" "$P10A"
expect_eq "…a rewrite over it exits 0" "0" "$BIND_ST"
expect_eq "…and the marker is mode 0600 afterwards" "600" "$(mode_of "$M10")"
expect_eq "…and the plan field was actually rewritten (non-vacuity)" "$P10A" "$(plan_of "$M10")"

printf 'plan=none\nengaged_at=2019-03-04T05:06:07Z\n' > "$M10"
call_bind "$R10" "$SID" "$P10A"
expect_eq "a rewrite preserves the existing engaged_at" "2019-03-04T05:06:07Z" "$(engat_of "$M10")"
expect_eq "…while the plan field moves (the paired positive)" "$P10A" "$(plan_of "$M10")"
printf 'plan=none\n' > "$M10"
call_bind "$R10" "$SID" "$P10A"
if printf '%s' "$(engat_of "$M10")" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'; then
  ok "a marker with no engaged_at line gets a fresh stamp"
else
  no "a marker with no engaged_at line gets a fresh stamp" "engaged_at was [$(engat_of "$M10")]"
fi

printf 'plan=none\r\nengaged_at=2018-07-08T09:10:11Z\r\n' > "$M10"
call_bind "$R10" "$SID" "$P10A"
expect_eq "a CRLF marker's engaged_at is preserved without its CR" "2018-07-08T09:10:11Z" "$(engat_of "$M10")"
printf 'plan=%s\nengaged_at=2018-07-08T09:10:11Z\n' "$P10A" > "$SANDBOX/expect10c.state"
if cmp -s "$SANDBOX/expect10c.state" "$M10"; then ok "…and is byte-for-byte the two-line shape"; else
  no "…and is byte-for-byte the two-line shape" "got: $(od -An -c "$M10" 2>/dev/null | tr -s ' ')"
fi

call_bind "$R10" "$SID" "none"
expect_eq "bind_plan … none exits 0" "0" "$BIND_ST"
expect_eq "…and writes plan=none" "none" "$(plan_of "$M10")"
expect_eq "…and still preserves engaged_at" "2018-07-08T09:10:11Z" "$(engat_of "$M10")"
expect_eq "…and is still mode 0600" "600" "$(mode_of "$M10")"

# (f) A plan that is not an open run of this root is refused, four ways, each paired with the open plan.
R10B="$(make_repo e8b)"
P10B="$R10B/.bionic/docs/plans/wave-01.plan.md"
CLOSED10="$(mk_closed_plan "$R10" "wave-09-closed.plan.md")"
NOTPLAN10="$(mk_nonplan "$R10" "notes.md")"

for bad_pair in "outside-this-root|$P10B" "closed|$CLOSED10" "not-a-plan|$NOTPLAN10" \
                "missing|$R10/.bionic/docs/plans/no-such.plan.md" "relative|wave-01.plan.md"; do
  why="${bad_pair%%|*}"; badp="${bad_pair#*|}"
  printf 'plan=sentinel\nengaged_at=2017-01-01T00:00:00Z\n' > "$M10"
  call_bind "$R10" "$SID" "$badp"
  expect_eq "bind_plan refuses a $why plan (exit 1)" "1" "$BIND_ST"
  expect_eq "…and leaves the marker untouched" "sentinel" "$(plan_of "$M10")"
  expect_empty "…and prints nothing" "$BIND_OUT"
  call_bind "$R10" "$SID" "$P10A"
  expect_eq "…paired: the root's open plan on the same fixture is ACCEPTED" "0" "$BIND_ST"
  expect_eq "…paired: and the marker now names it" "$P10A" "$(plan_of "$M10")"
done

mk_open_plan "$R10" "wave-09-closed.plan.md" >/dev/null
call_bind "$R10" "$SID" "$CLOSED10"
expect_eq "the same path re-opened in place is now ACCEPTED" "0" "$BIND_ST"
expect_eq "…and the marker names it" "$CLOSED10" "$(plan_of "$M10")"
mk_closed_plan "$R10" "wave-09-closed.plan.md" >/dev/null

# (g) A symlink at the marker path is refused before it is followed, so a planted link cannot clobber a file outside.
rm -f "$M10"
printf 'plan=none\nengaged_at=2016-01-01T00:00:00Z\n' > "$SANDBOX/bindtarget.state"
ln -s "$SANDBOX/bindtarget.state" "$M10"
call_bind "$R10" "$SID" "$P10A"
expect_eq "bind_plan refuses a symlinked marker path (exit 1)" "1" "$BIND_ST"
if [ -L "$M10" ]; then ok "…and leaves the symlink in place"; else no "…and leaves the symlink in place"; fi
expect_eq "…and does not write through it" \
  "plan=none
engaged_at=2016-01-01T00:00:00Z" "$(cat "$SANDBOX/bindtarget.state")"
rm -f "$M10"
call_bind "$R10" "$SID" "$P10A"
expect_eq "…paired: with the link removed the same call WRITES (exit 0)" "0" "$BIND_ST"
expect_eq "…paired: and the marker is a real file naming the plan" "$P10A" "$(plan_of "$M10")"

# (g2) A symlink on the marker's directory is refused too, and NOTHING lands at the link's target.
for depth in tmp bionic; do
  R10G="$(make_repo "e8g2$depth")"
  P10G="$R10G/.bionic/docs/plans/wave-01.plan.md"
  case "$depth" in
    tmp)    LINKED="$R10G/.bionic/tmp"; ELSEWHERE="$SANDBOX/e8g2-outside-tmp";    LABEL=".bionic/tmp" ;;
    bionic) LINKED="$R10G/.bionic";     ELSEWHERE="$SANDBOX/e8g2-outside-bionic"; LABEL=".bionic" ;;
  esac
  mv "$LINKED" "$ELSEWHERE"
  ln -s "$ELSEWHERE" "$LINKED"
  expect_eq "the $depth fixture really is a symlink (non-vacuity)" "yes" \
    "$([ -L "$LINKED" ] && echo yes || echo no)"
  expect_eq "…and the plan is still reachable through it (non-vacuity)" "yes" \
    "$([ -f "$P10G" ] && echo yes || echo no)"
  call_bind "$R10G" "$SID" "$P10G"
  expect_eq "bind_plan refuses a symlinked $LABEL directory (exit 1)" "1" "$BIND_ST"
  expect_empty "…and prints nothing" "$BIND_OUT"
  expect_eq "…and NOTHING was written outside the root through the link" "0" \
    "$(find "$ELSEWHERE" -name 'engaged-*.state' 2>/dev/null | wc -l | tr -d ' ')"
  rm -f "$LINKED"
  mv "$ELSEWHERE" "$LINKED"
  call_bind "$R10G" "$SID" "$P10G"
  expect_eq "…paired: with the link undone the same call WRITES (exit 0)" "0" "$BIND_ST"
  expect_eq "…paired: and the marker names the plan" "$P10G" \
    "$(plan_of "$(marker_path "$R10G" "$SID")")"
done

rm -f "$M10"
call_bind "$R10" "$SID" "$R10/.bionic/docs/plans/../plans/wave-01.plan.md"
expect_eq "a dot-dot spelling that lands back inside is still ACCEPTED (exit 0)" "0" "$BIND_ST"
expect_eq "…and the marker holds the CANONICAL path, not the argument" "$P10A" "$(plan_of "$M10")"
call_bind "$R10" "$SID" "none"
expect_eq "…and the literal none is still stored verbatim, never resolved" "none" "$(plan_of "$M10")"

for bad_sid in "" "unknown" "../../../escape" "a b"; do
  call_bind "$R10" "$bad_sid" "$P10A"
  expect_eq "bind_plan refuses the sid [$bad_sid] (exit 1)" "1" "$BIND_ST"
  expect_empty "…and prints nothing for sid [$bad_sid]" "$BIND_OUT"
done
expect_eq "…and no stray marker was created by any of them" "1" \
  "$(find "$R10/.bionic/tmp" -maxdepth 1 -name 'engaged-*' 2>/dev/null | wc -l | tr -d ' ')"
call_bind "$R10" "$SID" "$P10A"
expect_eq "…paired: the well-formed sid on the same root still writes" "0" "$BIND_ST"

R10C="$(make_repo e8c)"
M10C="$(marker_path "$R10C" "$SID")"
P10C="$R10C/.bionic/docs/plans/wave-01.plan.md"
mkdir -p "$M10C"
call_bind "$R10C" "$SID" "$P10C"
expect_eq "a directory at the marker path is a WRITE FAILURE (exit 2)" "2" "$BIND_ST"
rmdir "$M10C"
call_bind "$R10C" "$SID" "$P10C"
expect_eq "…paired: with the directory gone the same call writes (exit 0)" "0" "$BIND_ST"

section "E9 (AC-7) — engagement binds the SOLE open run, and a binding survives"
# The rule: the marker already names a plan -> leave it; else exactly one open run -> bind to it; else (zero, or two
# and up) -> `none`. A newer plan must not steal a live binding, and a closed binding is kept too.

R11="$(make_repo e9a)"
M11="$(marker_path "$R11" "$SID")"
P11="$R11/.bionic/docs/plans/wave-01.plan.md"
call_open_runs "$R11"
expect_eq "the one-run fixture really holds exactly one open run (non-vacuity)" "1" \
  "$(printf '%s\n' "$OR_OUT" | grep -c . )"
fire "$SID" "$(skill_payload "$SID" "$R11" "bionic:canonical-sdlc")"
expect_eq "engaging a root with one open run exits 0" "0" "$HOOK_RC"
expect_eq "…and the marker's plan field is exactly that plan" "$P11" "$(plan_of "$M11")"

P11B="$(mk_open_plan "$R11" "wave-02.plan.md" "$(rel_stamp 60)")"
touch -t "$(rel_stamp 3600)" "$P11"
call_open_runs "$R11"
expect_eq "the two-run fixture really holds two open runs (non-vacuity)" "2" \
  "$(printf '%s\n' "$OR_OUT" | grep -c . )"
expect_eq "…and the NEWER of the two is what active_run/open_runs would pick" "$P11B" \
  "$(printf '%s\n' "$OR_OUT" | head -1)"
rm -f "$M11"
fire "$SID" "$(skill_payload "$SID" "$R11" "bionic:canonical-sdlc")"
expect_eq "engaging a root with two open runs exits 0" "0" "$HOOK_RC"
expect_eq "…and binds NOTHING: plan=none" "none" "$(plan_of "$M11")"
case "$(cat "$M11" 2>/dev/null)" in
  *"$P11B"*) no "…and neither plan's path appears in the marker" "the newer plan's path is in the marker" ;;
  *"$P11"*)  no "…and neither plan's path appears in the marker" "the older plan's path is in the marker" ;;
  *) ok "…and neither plan's path appears in the marker" ;;
esac
rm -f "$P11B" "$M11"
fire "$SID" "$(skill_payload "$SID" "$R11" "bionic:canonical-sdlc")"
expect_eq "…paired: with one open run again the same root binds to it" "$P11" "$(plan_of "$M11")"

R12="$(make_repo_planless)"
M12="$(marker_path "$R12" "$SID")"
call_open_runs "$R12"
expect_eq "the planless fixture really holds no open run (non-vacuity)" "1" "$OR_ST"
fire "$SID" "$(skill_payload "$SID" "$R12" "bionic:canonical-sdlc")"
expect_eq "engaging a planless root writes plan=none" "none" "$(plan_of "$M12")"

R13="$(make_repo e9d)"
M13="$(marker_path "$R13" "$SID")"
P13A="$R13/.bionic/docs/plans/wave-01.plan.md"
touch -t "$(rel_stamp 7200)" "$P13A"
fire "$SID" "$(skill_payload "$SID" "$R13" "bionic:canonical-sdlc")"
expect_eq "the session binds to the only plan there is (non-vacuity)" "$P13A" "$(plan_of "$M13")"
AT13=$(engat_of "$M13")
P13B="$(mk_open_plan "$R13" "wave-02.plan.md" "$(rel_stamp 60)")"
call_open_runs "$R13"
expect_eq "a NEWER open plan is now the root's newest (non-vacuity)" "$P13B" \
  "$(printf '%s\n' "$OR_OUT" | head -1)"
fire "$SID" "$(skill_payload "$SID" "$R13" "bionic:canonical-sdlc")"
expect_eq "re-engagement exits 0" "0" "$HOOK_RC"
expect_eq "…and the ORIGINAL binding is preserved, not the newest plan" "$P13A" "$(plan_of "$M13")"
case "$(cat "$M13" 2>/dev/null)" in
  *"$P13B"*) no "…and the newer plan's path appears nowhere in the marker" "it does" ;;
  *) ok "…and the newer plan's path appears nowhere in the marker" ;;
esac
expect_eq "…and engaged_at is unchanged across re-engagement" "$AT13" "$(engat_of "$M13")"

# (e) A binding whose plan has CLOSED is still preserved: the one other open run is somebody else's, and the count rule
# would hand this session the neighbour's plan. The pair on the same root: an unbound session gets the count rule.
R14="$(make_repo e9e)"
M14="$(marker_path "$R14" "$SID")"
P14A="$R14/.bionic/docs/plans/wave-01.plan.md"
fire "$SID" "$(skill_payload "$SID" "$R14" "bionic:canonical-sdlc")"
expect_eq "the session binds to its plan while it is open (non-vacuity)" "$P14A" "$(plan_of "$M14")"
AT14=$(engat_of "$M14")
mk_closed_plan "$R14" "wave-01.plan.md" >/dev/null
P14B="$(mk_open_plan "$R14" "wave-02.plan.md")"
call_open_runs "$R14"
expect_eq "…and after delivery the root holds exactly one open run, the new one" "$P14B" "$OR_OUT"
fire "$SID" "$(skill_payload "$SID" "$R14" "bionic:canonical-sdlc")"
expect_eq "re-engaging a session bound to a DELIVERED plan exits 0" "0" "$HOOK_RC"
expect_eq "…and the dead binding is PRESERVED, not swapped for the root's sole open run" \
  "$P14A" "$(plan_of "$M14")"
case "$(cat "$M14" 2>/dev/null)" in
  *"$P14B"*) no "…and the neighbour's plan appears nowhere in the marker" "it does" ;;
  *) ok "…and the neighbour's plan appears nowhere in the marker" ;;
esac
expect_eq "…and engaged_at is untouched by the refused rewrite" "$AT14" "$(engat_of "$M14")"
M14B="$(marker_path "$R14" "$OTHER_SID")"
rm -f "$M14B"
fire "$OTHER_SID" "$(skill_payload "$OTHER_SID" "$R14" "bionic:canonical-sdlc")"
expect_eq "…paired: a session with no binding on the same root binds to the sole open run" \
  "$P14B" "$(plan_of "$M14B")"
expect_eq "…paired: and the first session's marker is still its own closed plan" \
  "$P14A" "$(plan_of "$M14")"

# (e2) A refused bind on the unbound arm still leaves a marker: `bind_plan` walks again, so a run closing between the
# two walks makes the write refuse, and a session with no marker is unwalled. The race is forced by a throwaway plugin
# tree carrying a `bind_plan` doctored to refuse every argument but `none`; the shipped library is untouched.
E9F_TREE="$SANDBOX/e9f-tree"
mkdir -p "$E9F_TREE/hooks" "$E9F_TREE/scripts/lib"
cp "$REPO_ROOT"/payload/scripts/lib/*.sh "$E9F_TREE/scripts/lib/"
cp "$HOOK" "$E9F_TREE/hooks/engage.sh"
cat >> "$E9F_TREE/scripts/lib/binding.sh" <<'REFUSER'

# S10a test double: the losing side of the bind_plan TOCTOU. Everything but `none` refuses.
bind_plan() {
  [ "$3" = "none" ] || return 1
  local p; p=$(engaged_marker_path "$1" "$2") || return 1
  ( umask 077; printf 'plan=none\nengaged_at=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$p" )
}
REFUSER
R15="$(make_repo e9f)"
M15="$(marker_path "$R15" "$SID")"
rm -f "$M15"
call_open_runs "$R15"
expect_eq "the e9f fixture holds exactly one open run, so the hook picks a PATH (non-vacuity)" "1" \
  "$(printf '%s\n' "$OR_OUT" | grep -c . )"
HOOK_OUT=$(env -u CLAUDE_PROJECT_DIR CLAUDE_CODE_SESSION_ID="$SID" \
  bash "$E9F_TREE/hooks/engage.sh" <<< "$(skill_payload "$SID" "$R15" "bionic:canonical-sdlc")" \
  2>"$SANDBOX/.err")
expect_eq "a bind refused mid-race still exits 0" "0" "$?"
if [ -f "$M15" ]; then ok "…and a marker EXISTS: the session is engaged, not silently unwalled"; else
  no "…and a marker EXISTS: the session is engaged, not silently unwalled" "no file at $M15"; fi
expect_eq "…and it says plan=none, the answer the count rule would have given" "none" "$(plan_of "$M15")"

expect_eq "engage.sh calls bind_plan" "yes" \
  "$(/usr/bin/grep -q 'bind_plan ' "$HOOK" && echo yes || echo no)"

section "E10 — a handoff argument: the resume command is said whole and absolute"
# The fault: the method's page names the resume command with no folder, so a model resuming from a handoff ran
# `bash "$S" resume …` through a variable, which the farm-out wall reads as a suite and refuses. The hook knows its own
# folder: when the argument is a handoff file it says, on the model's channel, the one command to run, whole.
# Both paths carry the argument: `tool_input.args` on PreToolUse, `command_args` on UserPromptExpansion. A handoff is
# a regular file, not a symlink, whose first line is `bionic-handoff/v1`; a relative path reads against the root.
# Every absence sits beside its positive through the same extractor (`e10_line`), proved non-empty first.
E10_LEAD='bionic: resume this run with this one command, as written: '
E10_CMDLIB="$REPO_ROOT/payload/scripts/lib/cmd-class.sh"

e10_handoff() {  # <abs path> -> a handoff file, kind line first
  mkdir -p "${1%/*}"
  printf 'bionic-handoff/v1\nresume point: step 5\nplan: plans/wave-01.plan.md\n' > "$1"
}
e10_skill() {  # <sid> <cwd> <args|-> ; `-` leaves the field out, as the CLI does with none
  if [ "$3" = "-" ]; then skill_payload "$1" "$2" "bionic:canonical-sdlc"; return; fi
  jq -nc --arg s "$1" --arg c "$2" --arg a "$3" \
    '{session_id:$s,prompt_id:"p-1",transcript_path:"/dev/null",cwd:$c,
      permission_mode:"default",hook_event_name:"PreToolUse",
      tool_name:"Skill",tool_input:{skill:"bionic:canonical-sdlc",args:$a},tool_use_id:"toolu_e10"}'
}
e10_typed() {  # <sid> <cwd> <args>
  jq -nc --arg s "$1" --arg c "$2" --arg a "$3" \
    '{session_id:$s,prompt_id:"p-1",transcript_path:"/dev/null",cwd:$c,
      permission_mode:"default",hook_event_name:"UserPromptExpansion",
      expansion_type:"slash_command",command_name:"bionic:canonical-sdlc",command_args:$a,
      command_source:"plugin",prompt:("/bionic:canonical-sdlc " + $a)}'
}
e10_fire() {  # <hook> <sid> <json> [claude home] -> HOOK_OUT/HOOK_RC
  HOOK_OUT=$(env -u CLAUDE_PROJECT_DIR CLAUDE_CODE_SESSION_ID="$2" BIONIC_CLAUDE_HOME="${4:-$SANDBOX/no-home}" \
    bash "$1" <<< "$3" 2>"$SANDBOX/.err")
  HOOK_RC=$?
}
e10_ctx()  { printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null; }
e10_line() { e10_ctx | grep -F -- "$E10_LEAD" | head -n 1; }
e10_cmd()  { e10_line | sed "s/^.*${E10_LEAD}//"; }
e10_argv() {  # <command> -> argc, then each word, one per line, as a shell reads the pasted line
  ( eval "set -- $1"; printf '%s\n' "$#"; for w in "$@"; do printf '%s\n' "$w"; done )
}
e10_class() {  # <command> -> its class; `no command` for an empty one, so a silent hook cannot read none
  [ -n "$1" ] || { printf "no command"; return; }
  bash -c '. "$1" || exit 9; cmd_class_pick "$(cmd_class_lines "$2")"; printf "%s" "$CMD_CLASS_PICKED"' _ "$E10_CMDLIB" "$1" 2>/dev/null; }

E10_N=0; S=""
e10_sid() { E10_N=$((E10_N + 1)); S="$(printf "e10e10e1-0000-4000-8000-%012d" "$E10_N")"; }

R16="$(make_repo e10)"
H16REL=".bionic/docs/record/handoffs/2026-11-19-wave-01.md"
H16="$R16/$H16REL"
e10_handoff "$H16"
POKER_ABS="$(cd "$BIONIC_HOOKS_DIR" && pwd -P)/session-poker.sh"

e10_sid
e10_fire "$HOOK" "$S" "$(e10_skill "$S" "$R16" "$H16REL")"
expect_eq "E10a a Skill call with a handoff argument exits 0" "0" "$HOOK_RC"
expect_nonempty "E10a …and says the resume line on the model's channel" "$(e10_line)"
expect_eq "E10a …in an object answering the event it came on" "PreToolUse" \
  "$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null)"
CMD="$(e10_cmd)"
expect_eq "E10a …the command is four words as a shell reads it" "4" "$(e10_argv "$CMD" | sed -n 1p)"
expect_eq "E10a …its first word is bash" "bash" "$(e10_argv "$CMD" | sed -n 2p)"
expect_eq "E10a …its script is this hook's own session-poker.sh, absolute" "$POKER_ABS" "$(e10_argv "$CMD" | sed -n 3p)"
if [ -f "$(e10_argv "$CMD" | sed -n 3p)" ]; then ok "E10a …and that script is a file that exists"
else no "E10a …and that script is a file that exists" "no file at '$(e10_argv "$CMD" | sed -n 3p)'"; fi
expect_eq "E10a …its verb is resume" "resume" "$(e10_argv "$CMD" | sed -n 4p)"
expect_eq "E10a …and its file is the handoff, absolute" "$H16" "$(e10_argv "$CMD" | sed -n 5p)"
expect_eq "E10a …and the wall reads the line as no suite (the refused call read suite)" "none" "$(e10_class "$CMD")"
expect_eq "E10a …and the session is engaged as before" "$R16/.bionic/docs/plans/wave-01.plan.md" \
  "$(plan_of "$(marker_path "$R16" "$S")")"

e10_sid
e10_fire "$HOOK" "$S" "$(e10_typed "$S" "$R16" "$H16")"
expect_eq "E10b a typed invocation with a handoff argument exits 0" "0" "$HOOK_RC"
expect_eq "E10b …in an object answering UserPromptExpansion" "UserPromptExpansion" \
  "$(printf '%s' "$HOOK_OUT" | jq -r '.hookSpecificOutput.hookEventName // empty' 2>/dev/null)"
CMD="$(e10_cmd)"
expect_eq "E10b …the same four words: bash, the script, resume, the file" \
  "4|bash|$POKER_ABS|resume|$H16" "$(e10_argv "$CMD" | paste -sd'|' -)"
expect_eq "E10b …and the wall reads it as no suite" "none" "$(e10_class "$CMD")"

# (c) The absences, on both paths: no argument, `help`, a path to no file, no kind line, a symlink to the handoff.
printf 'notes, not a handoff\nbionic-handoff/v1\n' > "$R16/.bionic/docs/record/handoffs/notes.md"
ln -s "$H16" "$R16/.bionic/docs/record/handoffs/link.md"
for e10_path in skill typed; do
  for e10_arg in - "" help ".bionic/docs/record/handoffs/gone.md" \
                 ".bionic/docs/record/handoffs/notes.md" ".bionic/docs/record/handoffs/link.md"; do
    [ "$e10_path" = typed ] && [ "$e10_arg" = "-" ] && continue
    e10_sid
    e10_fire "$HOOK" "$S" "$("e10_$e10_path" "$S" "$R16" "$e10_arg")"
    expect_eq "E10c [$e10_path '$e10_arg'] exits 0 and engages" "0:$R16/.bionic/docs/plans/wave-01.plan.md" \
      "$HOOK_RC:$(plan_of "$(marker_path "$R16" "$S")")"
    expect_empty "E10c [$e10_path '$e10_arg'] …and says nothing new" "$(e10_line)"
  done
done
for e10_path in skill typed; do
  e10_sid
  e10_fire "$HOOK" "$S" "$("e10_$e10_path" "$S" "$R16" "$H16REL")"
  expect_eq "E10c paired [$e10_path]: the real handoff on the same root still yields the command" \
    "$H16" "$(e10_argv "$(e10_cmd)" | sed -n 5p)"
done

# (e) A docs-root spelling is read as resume reads it: the file is the one under the docs root.
e10_sid
e10_fire "$HOOK" "$S" "$(e10_skill "$S" "$R16" "record/handoffs/2026-11-19-wave-01.md")"
expect_eq "E10e a docs-root spelling of the handoff yields the command, with the file as resume reads it" \
  "$H16" "$(e10_argv "$(e10_cmd)" | sed -n 5p)"

E10_PLUG="$SANDBOX/plug in/bionic"
mkdir -p "$E10_PLUG/hooks.real" "$E10_PLUG/scripts/lib"; ln -s hooks.real "$E10_PLUG/hooks"
cp "$REPO_ROOT"/payload/scripts/lib/*.sh "$E10_PLUG/scripts/lib/"
cp "$HOOK" "$E10_PLUG/hooks/engage.sh"
cp "$BIONIC_HOOKS_DIR/session-poker.sh" "$E10_PLUG/hooks/session-poker.sh"
R17="$(cd "$(mktemp -d "$SANDBOX/my proj.XXXXXX")" && pwd -P)"
mkdir -p "$R17/.bionic/tmp"
mk_page "$R17/.bionic/docs/plans/wave-01.plan.md" 4
H17="$R17/.bionic/docs/record/handoffs/my handoff.md"
e10_handoff "$H17"
e10_sid
e10_fire "$E10_PLUG/hooks/engage.sh" "$S" "$(e10_typed "$S" "$R17" ".bionic/docs/record/handoffs/my handoff.md")"
CMD="$(e10_cmd)"
expect_nonempty "E10d a root and a file with a space still yield the line" "$CMD"
expect_eq "E10d …and the pasted line is one command of four words, each whole" \
  "4|bash|$E10_PLUG/hooks/session-poker.sh|resume|$H17" "$(e10_argv "$CMD" | paste -sd'|' -)"
expect_eq "E10d …and the wall reads it as no suite" "none" "$(e10_class "$CMD")"

R18="$(make_repo e10e)"
P18="$R18/.bionic/docs/plans/wave-01.plan.md"
H18="$R18/.bionic/docs/record/handoffs/h.md"
e10_handoff "$H18"
HOLDER="40ld0e10-aaaa-4bbb-8ccc-dddddddddddd"
call_bind "$R18" "$HOLDER" "$P18"
E10_HOME="$SANDBOX/e10-home"; mkdir -p "$E10_HOME/sessions"
printf '{"pid":%s,"sessionId":"%s","cwd":"%s"}\n' "$$" "$HOLDER" "$R18" > "$E10_HOME/sessions/$$.json"
e10_sid
e10_fire "$HOOK" "$S" "$(e10_typed "$S" "$R18" "")" "$E10_HOME"
expect_contains "E10e the held fixture says the held sentence with no argument (non-vacuity)" \
  "was left unbound" "$(e10_ctx)"
expect_empty "E10e …and, with no argument, no resume line" "$(e10_line)"
e10_sid
e10_fire "$HOOK" "$S" "$(e10_typed "$S" "$R18" "$H18")" "$E10_HOME"
expect_eq "E10e with both to say, stdout is one line" "1" "$(printf '%s\n' "$HOOK_OUT" | grep -c .)"
expect_eq "E10e …and that line is one JSON object" "object" "$(printf '%s' "$HOOK_OUT" | jq -r 'type' 2>/dev/null)"
expect_contains "E10e …holding the held sentence" "was left unbound" "$(e10_ctx)"
expect_eq "E10e …and the resume command" "$H18" "$(e10_argv "$(e10_cmd)" | sed -n 5p)"

section "E11 — one home for working files: a docs-root: setting is told once, and its files are copied only by hand"

E11_LEAD="it copies and never overwrites a file already there: "
e11_sum() { (cd "$1" 2>/dev/null && find . -type f | LC_ALL=C sort | while IFS= read -r f; do shasum "$f"; done); }
e11_step() { bash -c '. "$1" || exit 9; run_step "$2"' _ "$LIB" "$1" 2>/dev/null | paste -sd' ' -; }
e11_docs() { bash -c '. "$1" || exit 9; docs_root "$2"' _ "$LIB" "$1" 2>/dev/null; }
e11_page() { mkdir -p "${1%/*}" && mk_page "$1" "$2"; }   # <plan> <step>: its folder first, so its log has a place

R19="$(make_repo_fresh)"
O19="$R19/docs/bionic"
mkdir -p "$R19/.bionic/tmp" "$O19/ideas"
printf 'docs-root: docs/bionic\n' > "$R19/.bionic/config.yaml"
e11_page "$O19/plans/wave-07-old.plan.md" 4
e11_page "$O19/plans/epic-02-x/wave-03-y.plan.md" 2
e11_page "$O19/plans/wave-06-done.plan.md" 9
printf 'a brief for later\n' > "$O19/ideas/later.md"
expect_eq "E11 the old run reads at its step where it stands (non-vacuity)" "n=4 state=open" \
  "$(e11_step "$O19/plans/wave-07-old.plan.md")"
E11_OLD="$(e11_sum "$O19")"
expect_contains "E11 the old folder holds the plans and the brief (non-vacuity)" "./ideas/later.md" "$E11_OLD"

# The one answer every writer composes from ignores the setting, relative or absolute.
expect_eq "E11a with docs-root: set, the docs root is still .bionic/docs" "$R19/.bionic/docs" "$(e11_docs "$R19")"
printf 'docs-root: %s\n' "$O19" > "$R19/.bionic/config.yaml"
expect_eq "E11a …and with an absolute setting too" "$R19/.bionic/docs" "$(e11_docs "$R19")"
printf 'docs-root: docs/bionic\n' > "$R19/.bionic/config.yaml"

# Engaged, and told.
fire "$SID" "$(skill_payload "$SID" "$R19" "bionic:canonical-sdlc")"
E11_CTX="$(e10_ctx)"
expect_eq "E11b the project with the setting is engaged" "0:plan=none" \
  "$HOOK_RC:$(head -1 "$(marker_path "$R19" "$SID")" 2>/dev/null)"
expect_contains "E11b …and told the setting no longer applies" "docs-root: no longer applies" "$E11_CTX"
expect_contains "E11b …and where the working files are now" "$R19/.bionic/docs" "$E11_CTX"
expect_contains "E11b …and where its old files are" "$O19" "$E11_CTX"
if [ -f "$R19/.bionic/docs-root-told" ]; then ok "E11b …and the project is marked told, in .bionic"; else
  no "E11b …and the project is marked told, in .bionic" "no file at $R19/.bionic/docs-root-told"
fi

# The unfinished runs and the deferred work are named; a delivered run is not.
expect_contains "E11c the unfinished run is named, at its step" "$O19/plans/wave-07-old.plan.md (step 4)" "$E11_CTX"
expect_contains "E11c …and the one in an epic folder" "$O19/plans/epic-02-x/wave-03-y.plan.md (step 2)" "$E11_CTX"
expect_contains "E11c …and the deferred work" "$O19/ideas/later.md" "$E11_CTX"
expect_absent "E11c …and the delivered run is not named among them" "wave-06-done" "$E11_CTX"
E11_CMD="$(printf '%s\n' "$E11_CTX" | grep -F -- "$E11_LEAD" | head -n 1 | sed "s/^.*${E11_LEAD}//")"
expect_contains "E11c …and one command is given" "cp -Rn" "$E11_CMD"

# Starting the run moved, copied and changed nothing.
expect_eq "E11d engaging left every old file as it was" "$E11_OLD" "$(e11_sum "$O19")"
expect_eq "E11d …and copied nothing into .bionic/docs" "" "$(e11_sum "$R19/.bionic/docs")"

# Told once: a second session engages and hears nothing.
fire "$OTHER_SID" "$(skill_payload "$OTHER_SID" "$R19" "bionic:canonical-sdlc")"
expect_eq "E11b a second session is engaged too" "0:plan=none" \
  "$HOOK_RC:$(head -1 "$(marker_path "$R19" "$OTHER_SID")" 2>/dev/null)"
expect_empty "E11b …and is not told again" "$HOOK_OUT"

# The command as printed brings the runs over readable and overwrites nothing.
mkdir -p "$R19/.bionic/docs/ideas"; printf 'kept\n' > "$R19/.bionic/docs/ideas/later.md"
(cd "$SANDBOX" && bash -c "$E11_CMD") >/dev/null 2>&1
expect_eq "E11e the copied run reads at its step" "n=4 state=open" \
  "$(e11_step "$R19/.bionic/docs/plans/wave-07-old.plan.md")"
expect_eq "E11e …and so does the one in the epic folder" "n=2 state=open" \
  "$(e11_step "$R19/.bionic/docs/plans/epic-02-x/wave-03-y.plan.md")"
call_open_runs "$R19"
expect_contains "E11e …and both are open runs of the project" "$R19/.bionic/docs/plans/epic-02-x/wave-03-y.plan.md" "$OR_OUT"
expect_eq "E11e …and a file already there is kept" "kept" "$(cat "$R19/.bionic/docs/ideas/later.md" 2>/dev/null)"
expect_eq "E11e …and the old folder is still as it was" "$E11_OLD" "$(e11_sum "$O19")"

# A setting naming the docs root itself is no other folder: nothing is said.
R20="$(make_repo_fresh)"; mkdir -p "$R20/.bionic/tmp"
printf 'docs-root: .bionic/docs/\n' > "$R20/.bionic/config.yaml"
fire "$SID" "$(skill_payload "$SID" "$R20" "bionic:canonical-sdlc")"
expect_eq "E11f a setting naming .bionic/docs engages" "0:plan=none" \
  "$HOOK_RC:$(head -1 "$(marker_path "$R20" "$SID")" 2>/dev/null)"
expect_empty "E11f …and says nothing" "$HOOK_OUT"

# A setting naming a folder that is not there is told, with nothing to copy.
R21="$(make_repo_fresh)"; mkdir -p "$R21/.bionic/tmp"
printf 'docs-root: gone/folder\n' > "$R21/.bionic/config.yaml"
fire "$SID" "$(skill_payload "$SID" "$R21" "bionic:canonical-sdlc")"
E11_CTX="$(e10_ctx)"
expect_contains "E11g a setting naming no folder is told it no longer applies" "docs-root: no longer applies" "$E11_CTX"
expect_contains "E11g …and that the folder is not there" "$R21/gone/folder does not exist" "$E11_CTX"
expect_absent "E11g …and is given no command" "$E11_LEAD" "$E11_CTX"
expect_eq "E11h no page offers the setting: only the message names it" "hooks/engage.sh" "$(cd "$BIONIC_SCRIPTS_DIR" &&
  /usr/bin/grep -rlF 'docs-root:' hooks/engage.sh skills agents agents-src payload/context payload/commands README.md)"

section "E12 — a run touched within seven days is live, and one older is not"
# fails-when: the window is not seven days, or is read from anywhere but the code.
R22="$(make_repo e12)"; P22="$R22/.bionic/docs/plans/wave-01.plan.md"
touch -t "$(rel_stamp 518400)" "$P22"
e12_live() { bash -c '. "$1" || exit 9; live_runs "$2"' _ "$LIB" "$R22" 2>/dev/null; }
expect_eq "E12a a six-day-old run is live" "$P22" "$(e12_live)"
touch -t "$(rel_stamp 691200)" "$P22"
expect_eq "E12b …and an eight-day-old run is not" "" "$(e12_live)"

finish
