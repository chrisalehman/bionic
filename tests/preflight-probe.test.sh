#!/bin/bash
# Tests for hooks/preflight-probe.sh — the environment check (start-side PRODUCER).
# Hermetic: a throwaway sandbox repo with HOME and CLAUDE_CONFIG_DIR redirected into it; the Keychain `security` is a stub directory on PATH.
# Fixture fidelity is declared at each fixture site: verbatim CLI 2.1.220 captures, else shape-only.
# Usage: bash tests/preflight-probe.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"

PROBE="${BIONIC_HOOKS_DIR}/preflight-probe.sh"
TMPROOT="$(mktemp -d)"
OUT="$TMPROOT/stdout"; ERR="$TMPROOT/stderr"
BG_PIDS=""

cleanup() {
  local p
  for p in $BG_PIDS; do kill -9 "$p" 2>/dev/null; done
  chmod -R u+rwX "$TMPROOT" 2>/dev/null
  rm -rf "$TMPROOT"
}
trap cleanup EXIT

# fixture-fidelity: VERBATIM session_id from the CLI 2.1.220 capture.
SESSION_A="6c85684c-9588-45a0-bd26-e8c46956c94f"
# fixture-fidelity: SHAPE-ONLY second session id.
SESSION_B="1f4a7c02-3bd9-4e15-8a66-90c1de77b204"
# fixture-fidelity: SHAPE-ONLY third id, the dead one for pruning.
SESSION_C="9a2e5d18-4471-4c9e-9b3a-7412fa0e5c33"

# These take a FILE (grep -qE), unlike the framework's expect_match, so they are local names.
expect_file_regex() {  # <label> <regex> <file>
  if [ ! -f "$3" ]; then no "$1" "file absent: $3"; return; fi
  if grep -qE "$2" "$3"; then ok "$1"; else no "$1" "no match for /$2/ in $(basename "$3")"; fi
}
# A missing file must never satisfy a "must not contain" assertion.
expect_file_no_regex() {  # <label> <regex> <file>
  if [ ! -f "$3" ]; then no "$1" "file absent: $3"; return; fi
  if grep -qE "$2" "$3"; then no "$1" "unexpected match for /$2/"; else ok "$1"; fi
}

# The transcript layout is verbatim; the slug's spelling is shape-only.
PROJSLUG="-sandbox-repo"

mk_sandbox() {  # echoes the sandbox root
  local d; d="$(mktemp -d "$TMPROOT/sbx.XXXXXX")"
  mkdir -p "$d/repo" "$d/home" "$d/config/projects/$PROJSLUG"
  git -C "$d/repo" init -q -b main >/dev/null 2>&1
  printf '{}' > "$d/config/.credentials.json"
  : > "$d/config/projects/$PROJSLUG/$SESSION_A.jsonl"
  printf '%s' "$d"
}

# STATE_REL is the SESSION_A path run_probe() defaults to; STATE_REL_B and LEGACY_STATE_REL serve the other cases.
STATE_REL=".bionic/tmp/preflight-${SESSION_A}.state"
STATE_REL_B=".bionic/tmp/preflight-${SESSION_B}.state"
LEGACY_STATE_REL=".bionic/tmp/preflight.state"

# A live foreign session B: its transcript, and the CLI's file naming a running process (this shell).
live_b() {
  : > "$1/config/projects/$PROJSLUG/$SESSION_B.jsonl"; mkdir -p "$1/config/sessions"
  jq -n --argjson p "$$" --arg s "$SESSION_B" --arg t "$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$$" | tr -s ' ' | sed 's/ *$//')" \
    '{pid:$p, sessionId:$s, procStart:$t}' > "$1/config/sessions/$$.json"
}

run_probe() {  # <sandbox> [KEY=VAL ...] -> echoes exit code; stdout/stderr in $OUT/$ERR
  local sbx="$1"; shift
  ( cd "$sbx/repo" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN \
      HOME="$sbx/home" \
      CLAUDE_CONFIG_DIR="$sbx/config" \
      CLAUDE_CODE_SESSION_ID="$SESSION_A" \
      "$@" bash "$PROBE" ) >"$OUT" 2>"$ERR"
  echo $?
}

stub_dir() {  # <sandbox> <security-exit-code> -> echoes a PATH prefix with a `security` stub
  local sbx="$1"; local rc="$2"; local d="$sbx/stubs"
  mkdir -p "$d"
  printf '#!/bin/bash\nexit %s\n' "$rc" > "$d/security"
  chmod +x "$d/security"
  printf '%s' "$d:$PATH"
}

claude_stub_dir() {  # <sandbox> <version> -> echoes a PATH prefix with a `claude` stub
                      # reporting `--version` as "<version> (Claude Code)"
  local sbx="$1"; local ver="$2"; local d="$sbx/claudestub"
  mkdir -p "$d"
  cat > "$d/claude" <<EOF
#!/bin/bash
echo "$ver (Claude Code)"
EOF
  chmod +x "$d/claude"
  printf '%s' "$d:$PATH"
}

section "S1 — positive pair: passing environment writes the attestation (AC-1)"


SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_eq "clean environment exits 0" "0" "$rc"
expect_true "attestation written at the per-session path" [ -f "$SBX/repo/$STATE_REL" ]
expect_true "attestation is a regular file, not a symlink" [ ! -L "$SBX/repo/$STATE_REL" ]
expect_file_regex "attestation carries a version line (A6)" '^version=[0-9]+$' "$SBX/repo/$STATE_REL"
expect_file_regex "attestation is keyed to this session" "^session_id=$SESSION_A\$" "$SBX/repo/$STATE_REL"
expect_file_regex "attestation names the repo it describes" '^repo=/' "$SBX/repo/$STATE_REL"
expect_file_regex "attestation records when it was written" '^written_at=[0-9]+$' "$SBX/repo/$STATE_REL"
expect_eq "attestation mode is 0600" "600" "$(stat -f '%OLp' "$SBX/repo/$STATE_REL" 2>/dev/null || stat -c '%a' "$SBX/repo/$STATE_REL")"

_badlines="$(grep -vE '^(#|[a-z][a-z0-9_]*=)' "$SBX/repo/$STATE_REL" | grep -v '^$' | head -3)"
expect_eq "every attestation line is a comment or key=value (A6)" "" "$_badlines"

_debris="$(find "$SBX/repo/.bionic/tmp" -name 'preflight-*.state.*' 2>/dev/null | head -3)"
expect_eq "no temp files left in the state dir" "" "$_debris"
_lock="$(find "$SBX/repo/.bionic/tmp" -name '.preflight.lock' 2>/dev/null | head -1)"
expect_eq "state lock released on the success path" "" "$_lock"

SBX2="$(mk_sandbox)"; rm -f "$SBX2/config/.credentials.json"
rc="$(run_probe "$SBX2" PATH="$(stub_dir "$SBX2" 1)" ANTHROPIC_API_KEY=sk-fixture-marker-0001)"
expect_eq "credential satisfied by ANTHROPIC_API_KEY alone" "0" "$rc"

SBX2T="$(mk_sandbox)"; rm -f "$SBX2T/config/.credentials.json"
rc="$(run_probe "$SBX2T" PATH="$(stub_dir "$SBX2T" 1)" CLAUDE_CODE_OAUTH_TOKEN=fixture-token-not-real-0002)"
expect_eq "credential satisfied by CLAUDE_CODE_OAUTH_TOKEN alone" "0" "$rc"
expect_file_regex "the token login is named as the source" 'credential present \(environment token\)' "$OUT"
expect_file_no_regex "the token's value is absent from stdout" 'fixture-token-not-real-0002' "$OUT"
expect_file_no_regex "the token's value is absent from stderr" 'fixture-token-not-real-0002' "$ERR"
expect_file_no_regex "the token's value is absent from the attestation" 'fixture-token-not-real-0002' "$SBX2T/repo/$STATE_REL"

SBX2E="$(mk_sandbox)"; rm -f "$SBX2E/config/.credentials.json"
rc="$(run_probe "$SBX2E" PATH="$(stub_dir "$SBX2E" 1)" CLAUDE_CODE_OAUTH_TOKEN=)"
expect_eq "an empty CLAUDE_CODE_OAUTH_TOKEN is not a credential" "1" "$rc"
expect_file_regex "the refusal names the token variable" 'credential absent.*CLAUDE_CODE_OAUTH_TOKEN' "$OUT"

SBX3="$(mk_sandbox)"; rm -f "$SBX3/config/.credentials.json"
rc="$(run_probe "$SBX3" PATH="$(stub_dir "$SBX3" 0)")"
expect_eq "credential satisfied by the keychain source alone" "0" "$rc"

# Unknown extra fields in another order: the record must not be parsed positionally.
SBX4="$(mk_sandbox)"
mkdir -p "$SBX4/repo/.bionic/tmp"
printf 'unknown_future_field=x\nsession_id=%s\nversion=1\nrepo=/somewhere\n' "$SESSION_A" \
  > "$SBX4/repo/$STATE_REL"
rc="$(run_probe "$SBX4")"
expect_eq "re-run over a reordered/extended prior record exits 0" "0" "$rc"
expect_file_regex "re-run refreshes this session's record" "^session_id=$SESSION_A\$" "$SBX4/repo/$STATE_REL"
expect_file_no_regex "re-run discards the stale placeholder repo field" "^repo=/somewhere\$" "$SBX4/repo/$STATE_REL"

section "S2 — blocking failure writes nothing and destroys the prior stamp (AC-1)"

SBX="$(mk_sandbox)"; rm -f "$SBX/config/.credentials.json"
rc="$(run_probe "$SBX" PATH="$(stub_dir "$SBX" 1)")"
expect_eq "missing credential exits 1" "1" "$rc"
expect_false "missing credential writes no attestation" [ -e "$SBX/repo/$STATE_REL" ]

# the founding invariant: a prior PASS must not outlive the environment it described
SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_eq "prior attestation established" "0" "$rc"
expect_true "prior attestation on disk before the failing run" [ -f "$SBX/repo/$STATE_REL" ]
rm -f "$SBX/config/.credentials.json"
rc="$(run_probe "$SBX" PATH="$(stub_dir "$SBX" 1)")"
expect_eq "failing re-run exits 1" "1" "$rc"
expect_false "failing re-run DELETED the prior attestation" [ -e "$SBX/repo/$STATE_REL" ]

SBX="$(mk_sandbox)"
printf 'not a directory' > "$SBX/repo/.bionic"
rc="$(run_probe "$SBX")"
expect_eq "uncreatable state dir exits 1" "1" "$rc"

# repo not writable (state dir pre-created and left writable, so the delete path still runs)
SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_eq "attestation established before making the repo read-only" "0" "$rc"
chmod 500 "$SBX/repo"
rc="$(run_probe "$SBX")"
chmod 700 "$SBX/repo"
expect_eq "unwritable repo exits 1" "1" "$rc"
expect_false "unwritable repo leaves no attestation" [ -e "$SBX/repo/$STATE_REL" ]

# The state directory itself is the failing probe: readable but not writable, it can hold a prior attestation the start gate would pass, so delete-on-fail holds.
SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_eq "attestation established before making the STATE DIR read-only" "0" "$rc"
chmod 500 "$SBX/repo/.bionic/tmp"
rc="$(run_probe "$SBX")"
chmod 700 "$SBX/repo/.bionic/tmp"
expect_eq "unwritable state dir exits 1" "1" "$rc"
if grep -q '^session_id=' "$SBX/repo/$STATE_REL" 2>/dev/null; then
  no "an unwritable state dir leaves NO usable prior attestation (C2)" \
      "the prior attestation survived a blocking failure and still keys this session"
else
  ok "an unwritable state dir leaves NO usable prior attestation (C2)"
fi

section "S3 — no session key REFUSES (AC-10 / design §7)"

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX" CLAUDE_CODE_SESSION_ID=)"
expect_eq "empty session key exits 3 (REFUSE)" "3" "$rc"

# the refusal is a producer-side refusal, not a probe failure: it touches no state at all
SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_eq "attestation established before the unkeyed run" "0" "$rc"
_before="$(cat "$SBX/repo/$STATE_REL")"
rc="$(run_probe "$SBX" CLAUDE_CODE_SESSION_ID=)"
expect_eq "unkeyed re-run exits 3" "3" "$rc"
expect_eq "unkeyed run leaves existing state byte-identical" "$_before" "$(cat "$SBX/repo/$STATE_REL" 2>/dev/null)"

section "S4 — hostile repo: symlinks and unpredictable temp names (AC-8 / design §8)"

SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/.bionic/tmp"
printf 'ORIGINAL' > "$SBX/victim.txt"
ln -s "$SBX/victim.txt" "$SBX/repo/$STATE_REL"
rc="$(run_probe "$SBX")"
expect_eq "planted file symlink is refused (exit 2)" "2" "$rc"
expect_false "the planted link does not survive as an attestation" [ -e "$SBX/repo/$STATE_REL" ]

SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/.bionic" "$SBX/outside"
ln -s "$SBX/outside" "$SBX/repo/.bionic/tmp"
rc="$(run_probe "$SBX")"
expect_eq "planted dir symlink is refused (exit 2)" "2" "$rc"
_outside="$(find "$SBX/outside" -type f 2>/dev/null | head -3)"
expect_eq "nothing written into the symlinked-away directory" "" "$_outside"

SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/.bionic" "$SBX/repo/decoy"
ln -s "$SBX/repo/decoy" "$SBX/repo/.bionic/tmp"
rc="$(run_probe "$SBX")"
expect_eq "in-repo dir symlink is refused (exit 2)" "2" "$rc"
_decoy="$(find "$SBX/repo/decoy" -type f 2>/dev/null | head -3)"
expect_eq "nothing written into the in-repo decoy directory" "" "$_decoy"

SBX="$(mk_sandbox)"
mkdir -p "$SBX/elsewhere"
ln -s "$SBX/elsewhere" "$SBX/repo/.bionic"
rc="$(run_probe "$SBX")"
expect_eq "ancestor symlink is refused (exit 2)" "2" "$rc"
_elsewhere="$(find "$SBX/elsewhere" -type f 2>/dev/null | head -3)"
expect_eq "nothing written through the ancestor symlink" "" "$_elsewhere"

SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/$STATE_REL/subdir"
rc="$(run_probe "$SBX")"
expect_eq "attestation path occupied by a directory exits 2" "2" "$rc"
expect_false "no readable attestation results from the occupied path" [ -f "$SBX/repo/$STATE_REL" ]

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX" ANTHROPIC_API_KEY=sk-ant-fixture-SECRET-9f2b)"
expect_eq "run with a credential in the environment exits 0" "0" "$rc"
expect_file_no_regex "credential value absent from the attestation" 'SECRET-9f2b' "$SBX/repo/$STATE_REL"
expect_file_no_regex "credential value absent from stdout" 'SECRET-9f2b' "$OUT"
expect_file_no_regex "credential value absent from stderr" 'SECRET-9f2b' "$ERR"

expect_file_no_regex 'no \$\$-derived temp filename (A2)' '\.tmp\.\$\$|\$\$\.tmp|\$\{?\$\}?"?\.' "$PROBE"
expect_file_regex "mktemp template uses XXXXXX" 'mktemp[^|&;]*XXXXXX' "$PROBE"

section "S5 — locking against racing writers (A4)"

SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/.bionic/tmp/.preflight.lock"
rc="$(run_probe "$SBX")"
expect_eq "a held lock yields exit 4, not a racing write" "4" "$rc"
expect_false "a held lock leaves no attestation behind" [ -e "$SBX/repo/$STATE_REL" ]
rmdir "$SBX/repo/.bionic/tmp/.preflight.lock"

# Two different sessions in parallel each write their own file and both survive; a same-session race serializes through the lock.
SBX="$(mk_sandbox)"
( cd "$SBX/repo" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN HOME="$SBX/home" CLAUDE_CONFIG_DIR="$SBX/config" \
    CLAUDE_CODE_SESSION_ID="$SESSION_A" bash "$PROBE" ) >/dev/null 2>&1 &
p1=$!
( cd "$SBX/repo" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN HOME="$SBX/home" CLAUDE_CONFIG_DIR="$SBX/config" \
    CLAUDE_CODE_SESSION_ID="$SESSION_B" bash "$PROBE" ) >/dev/null 2>&1 &
p2=$!
wait $p1; wait $p2
expect_true "session A's per-session record exists after two parallel writers (AC-2)" [ -f "$SBX/repo/$STATE_REL" ]
expect_true "session B's per-session record ALSO exists concurrently (AC-2)" [ -f "$SBX/repo/$STATE_REL_B" ]
expect_eq "session A's record is keyed to session A, not clobbered by B" "$SESSION_A" \
  "$(grep -m1 '^session_id=' "$SBX/repo/$STATE_REL" | cut -d= -f2-)"
expect_eq "session B's record is keyed to session B, not clobbered by A" "$SESSION_B" \
  "$(grep -m1 '^session_id=' "$SBX/repo/$STATE_REL_B" | cut -d= -f2-)"
_debris="$(find "$SBX/repo/.bionic/tmp" -name 'preflight-*.state.*' 2>/dev/null | head -3)"
expect_eq "parallel writers leave no temp debris" "" "$_debris"

section "S6 — context probes never block (design §4)"

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_file_regex "git baseline recorded in the attestation" '^git_branch=' "$SBX/repo/$STATE_REL"
expect_file_regex "git head recorded in the attestation" '^git_head=' "$SBX/repo/$STATE_REL"

SBX="$(mk_sandbox)"
rm -rf "$SBX/repo/.git"
rc="$(run_probe "$SBX")"
expect_eq "non-git working directory still exits 0" "0" "$rc"
expect_true "non-git run still writes an attestation" [ -f "$SBX/repo/$STATE_REL" ]

SBX="$(mk_sandbox)"
live_b "$SBX"
rc="$(run_probe "$SBX")"
expect_eq "another live session does not block the check" "0" "$rc"
if grep -qE "WARN.*$SESSION_B" "$OUT" "$ERR" 2>/dev/null; then ok "other live session warned by identity"
else no "other live session warned by identity" "expected a WARN naming $SESSION_B"; fi

SBX="$(mk_sandbox)"
: > "$SBX/config/projects/$PROJSLUG/$SESSION_B.jsonl"
rc="$(run_probe "$SBX")"
expect_eq "a transcript with no running process still exits 0" "0" "$rc"
expect_file_no_regex "a transcript with no running process raises no live-session warning" "WARN.*$SESSION_B" "$OUT"

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_file_no_regex "own session never warned about" "WARN.*$SESSION_A" "$OUT"

section "S6b — D-5: legacy single-slot pruning, dead-session pruning (task 4/2)"

# (iii) the legacy single-slot file is pruned on every run and never honored, whatever session it names.
SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/.bionic/tmp"
printf '# bionic environment attestation — machine-local, safe to delete\nversion=1\nkind=preflight-attestation\nsession_id=%s\nrepo=/somewhere\n' "$SESSION_A" \
  > "$SBX/repo/$LEGACY_STATE_REL"
rc="$(run_probe "$SBX")"
expect_eq "a run over a legacy single-slot file still exits 0" "0" "$rc"
expect_false "the legacy single-slot file is pruned, not honored" [ -e "$SBX/repo/$LEGACY_STATE_REL" ]
expect_true "this session's own per-session record was written instead" [ -f "$SBX/repo/$STATE_REL" ]

SBX="$(mk_sandbox)"
mkdir -p "$SBX/repo/.bionic/tmp"
printf 'version=1\nkind=preflight-attestation\nsession_id=%s\nrepo=/dead\n' "$SESSION_C" \
  > "$SBX/repo/.bionic/tmp/preflight-$SESSION_C.state"
rc="$(run_probe "$SBX")"
expect_eq "a run over a dead-session leftover still exits 0" "0" "$rc"
expect_false "the dead session's attestation (no running process) is pruned" \
  [ -e "$SBX/repo/.bionic/tmp/preflight-$SESSION_C.state" ]

SBX="$(mk_sandbox)"
live_b "$SBX"
mkdir -p "$SBX/repo/.bionic/tmp"
printf 'version=1\nkind=preflight-attestation\nsession_id=%s\nrepo=/somewhere\n' "$SESSION_B" \
  > "$SBX/repo/$STATE_REL_B"
rc="$(run_probe "$SBX")"
expect_eq "a run alongside a live foreign session's attestation exits 0" "0" "$rc"
expect_true "the live foreign session's attestation SURVIVES untouched (AC-2)" [ -f "$SBX/repo/$STATE_REL_B" ]
expect_eq "the live foreign session's record is unchanged, still keyed to session B" "$SESSION_B" \
  "$(grep -m1 '^session_id=' "$SBX/repo/$STATE_REL_B" | cut -d= -f2-)"
expect_true "this session's own record was ALSO written (both valid concurrently)" [ -f "$SBX/repo/$STATE_REL" ]

section "S6c — rostered-vs-unrostered scan (task 4/7, display/warn only)"
# Warn-only additions to the other-live-session scan: whether each live foreign session has a roster file, and UNROSTERED for any agent-*.meta.json no roster's `agent_id=` names.

SBX="$(mk_sandbox)"
live_b "$SBX"
mkdir -p "$SBX/repo/.bionic/tmp"
roster_row_fixture status=confirmed session="$SESSION_B" name=foo agent_id=deadbeef \
  launched_at=x > "$SBX/repo/.bionic/tmp/roster-${SESSION_B}.state"
rc="$(run_probe "$SBX")"
expect_eq "a live foreign session WITH a roster file still exits 0" "0" "$rc"
if grep -qE "$SESSION_B.*roster: present" "$OUT" "$ERR" 2>/dev/null; then
  ok "live foreign session reports roster: present"
else
  no "live foreign session reports roster: present"
fi

SBX="$(mk_sandbox)"
live_b "$SBX"
rc="$(run_probe "$SBX")"
expect_eq "a live foreign session with NO roster file still exits 0" "0" "$rc"
if grep -qE "$SESSION_B.*roster: absent" "$OUT" "$ERR" 2>/dev/null; then
  ok "live foreign session with no roster reports roster: absent"
else
  no "live foreign session with no roster reports roster: absent"
fi

SBX="$(mk_sandbox)"
live_b "$SBX"
mkdir -p "$SBX/config/projects/$PROJSLUG/$SESSION_B/subagents"
printf '{"name":"orphan"}' > "$SBX/config/projects/$PROJSLUG/$SESSION_B/subagents/agent-orphan123.meta.json"
rc="$(run_probe "$SBX")"
expect_eq "unrostered subagent metadata still exits 0 (display/warn only, never blocks)" "0" "$rc"
if grep -qE "UNROSTERED.*orphan123" "$OUT" "$ERR" 2>/dev/null; then
  ok "unrostered live subagent metadata is flagged UNROSTERED"
else
  no "unrostered live subagent metadata is flagged UNROSTERED"
fi

SBX="$(mk_sandbox)"
live_b "$SBX"
mkdir -p "$SBX/config/projects/$PROJSLUG/$SESSION_B/subagents"
printf '{"name":"covered"}' > "$SBX/config/projects/$PROJSLUG/$SESSION_B/subagents/agent-covered456.meta.json"
mkdir -p "$SBX/repo/.bionic/tmp"
roster_row_fixture status=confirmed session="$SESSION_B" name=covered agent_id=covered456 \
  launched_at=x > "$SBX/repo/.bionic/tmp/roster-${SESSION_B}.state"
rc="$(run_probe "$SBX")"
expect_eq "a rostered subagent's session still exits 0" "0" "$rc"
if grep -qE "UNROSTERED.*covered456" "$OUT" "$ERR" 2>/dev/null; then
  no "a rostered subagent is NOT flagged UNROSTERED" "unexpected UNROSTERED for covered456"
else
  ok "a rostered subagent is NOT flagged UNROSTERED"
fi

section "S7 — mutation-and-restore proofs (design §9, checklist A5/A2)"

ORIG_SUM="$(shasum "$PROBE" | awk '{print $1}')"

# A mutant needs the library beside it (the loader idiom's first candidate is `$(dirname "$0")/../scripts/lib`), so mutants live in a tree shaped like the shipped one.
PP_MUT_TREE="$TMPROOT/mutants"
mkdir -p "$PP_MUT_TREE/hooks" "$PP_MUT_TREE/scripts/lib"
for _pp_lib in loader.sh root.sh session.sh; do
  cp "${BIONIC_HOOKS_DIR}/../payload/scripts/lib/$_pp_lib" "$PP_MUT_TREE/scripts/lib/$_pp_lib" 2>/dev/null \
    || cp "${BIONIC_HOOKS_DIR}/../scripts/lib/$_pp_lib" "$PP_MUT_TREE/scripts/lib/$_pp_lib" 2>/dev/null || true
done

mutate() {  # <label> <awk-or-sed marker> — echoes path of a mutated COPY, or empty on no-op
  local out="$PP_MUT_TREE/hooks/mutant-$1.sh"
  case "$1" in
    failmv)   sed 's|^\( *\)mv -f "\$tmp"|\1false "$tmp"|' "$PROBE" > "$out" ;;
    showtmp)  awk '{print} /tmp="\$\(mktemp/ {print "  printf \"TMPNAME=%s\\n\" \"$tmp\" >&2"}' "$PROBE" > "$out" ;;
  esac
  if cmp -s "$out" "$PROBE"; then printf ''; else printf '%s' "$out"; fi
}

# A5: a write failure must leave NO attestation — not the new one, not the prior one.
MUT="$(mutate failmv)"
if [ -z "$MUT" ]; then
  no "mutation 'failmv' changed the script" "sed matched nothing — the write step moved"
else
  SBX="$(mk_sandbox)"
  rc="$(run_probe "$SBX")"
  expect_eq "prior attestation established for the write-failure proof" "0" "$rc"
  rc="$( ( cd "$SBX/repo" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN HOME="$SBX/home" \
            CLAUDE_CONFIG_DIR="$SBX/config" CLAUDE_CODE_SESSION_ID="$SESSION_A" \
            bash "$MUT" ) >"$OUT" 2>"$ERR"; echo $?)"
  expect_eq "write failure exits 2, never 1 (A5 doc/behavior split)" "2" "$rc"
  expect_false "write failure leaves NO stale stamp (A5)" [ -e "$SBX/repo/$STATE_REL" ]
  _debris="$(find "$SBX/repo/.bionic/tmp" -name 'preflight-*.state.*' 2>/dev/null | head -3)"
  expect_eq "write failure leaves no temp debris" "" "$_debris"
  _lock="$(find "$SBX/repo/.bionic/tmp" -name '.preflight.lock' 2>/dev/null | head -1)"
  expect_eq "write failure releases the state lock" "" "$_lock"
fi

MUT="$(mutate showtmp)"
if [ -z "$MUT" ]; then
  no "mutation 'showtmp' changed the script" "awk matched nothing — the mktemp step moved"
else
  SBX="$(mk_sandbox)"
  n1="$( ( cd "$SBX/repo" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN HOME="$SBX/home" \
            CLAUDE_CONFIG_DIR="$SBX/config" CLAUDE_CODE_SESSION_ID="$SESSION_A" \
            bash "$MUT" ) 2>&1 >/dev/null | grep '^TMPNAME=' | head -1)"
  n2="$( ( cd "$SBX/repo" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN HOME="$SBX/home" \
            CLAUDE_CONFIG_DIR="$SBX/config" CLAUDE_CODE_SESSION_ID="$SESSION_A" \
            bash "$MUT" ) 2>&1 >/dev/null | grep '^TMPNAME=' | head -1)"
  expect_true "temp name captured on run 1" [ -n "$n1" ]
  expect_true "temp name captured on run 2" [ -n "$n2" ]
  expect_false "two runs produce different temp names (AC-8)" [ "$n1" = "$n2" ]
  if printf '%s' "$n1" | grep -qE "preflight-${SESSION_A}\\.state\\.[A-Za-z0-9]{6}\$"; then
    ok "temp name carries a 6-character random suffix"
  else no "temp name carries a 6-character random suffix" "got [$n1]"; fi
fi


section "S8 — documented exit codes match the code (A5) and hot-path hygiene (A7)"

_doc_codes="$(grep -oE '^#[[:space:]]+exit [0-9]+' "$PROBE" | grep -oE '[0-9]+' | sort -u | tr '\n' ' ')"
_code_codes="$(grep -vE '^[[:space:]]*#' "$PROBE" | grep -oE '(^|[^[:alnum:]_])exit [0-9]+' \
  | grep -oE '[0-9]+' | sort -u | tr '\n' ' ')"
expect_true "the script documents its exit codes" [ -n "$_doc_codes" ]
expect_eq "documented exit codes == reachable exit codes (A5)" "$_doc_codes" "$_code_codes"

expect_file_no_regex "the producer performs no plan-directory walk (A7)" 'docs/plans' "$PROBE"

expect_true "script is bash and runs under set -u" grep -q '^set -u' "$PROBE"

section "S9 — payload-shape canary: CLI version pin for the D-3 agent_id discriminator (w3 task 4/4)"
# The same-actor wall reads observer identity from the undocumented agent_id on subagent payloads; PAYLOAD_SHAPE_VALIDATED_CLI pins the validated CLI version and the probe warns, never blocks, on drift.

PIN="$(grep -m1 '^PAYLOAD_SHAPE_VALIDATED_CLI=' "$PROBE" | sed -E 's/^PAYLOAD_SHAPE_VALIDATED_CLI="?([^"]*)"?.*/\1/')"
expect_true "the script pins a validated CLI version" [ -n "$PIN" ]

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX" PATH="$(claude_stub_dir "$SBX" "$PIN")")"
expect_eq "matching pin still exits 0" "0" "$rc"
expect_true "matching pin still writes the attestation" [ -f "$SBX/repo/$STATE_REL" ]
expect_file_no_regex "matching pin prints no canary warning" 'unvalidated' "$OUT"
expect_file_no_regex "matching pin prints no canary warning (stderr)" 'unvalidated' "$ERR"

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX" PATH="$(claude_stub_dir "$SBX" "0.0.1")")"
expect_eq "mismatched pin still exits 0 (warn only)" "0" "$rc"
expect_true "mismatched pin still writes the attestation" [ -f "$SBX/repo/$STATE_REL" ]
if grep -qE 'WARN.*unvalidated.*0\.0\.1' "$OUT" "$ERR" 2>/dev/null; then
  ok "mismatched pin warns, naming the installed version"
else
  no "mismatched pin warns, naming the installed version"
fi

expect_file_regex "mismatched-pin attestation is still keyed to this session" "^session_id=$SESSION_A\$" "$SBX/repo/$STATE_REL"
expect_file_no_regex "the canary warning is never written INTO the attestation" 'unvalidated' "$SBX/repo/$STATE_REL"

SBX="$(mk_sandbox)"; rm -f "$SBX/config/.credentials.json"
mkdir -p "$SBX/combostub"
cat > "$SBX/combostub/claude" <<EOF
#!/bin/bash
echo "0.0.1 (Claude Code)"
EOF
chmod +x "$SBX/combostub/claude"
printf '#!/bin/bash\nexit 1\n' > "$SBX/combostub/security"
chmod +x "$SBX/combostub/security"
rc="$(run_probe "$SBX" PATH="$SBX/combostub:$PATH")"
expect_eq "mismatched pin does not mask a real blocking failure" "1" "$rc"
expect_false "mismatched pin does not cause a spurious attestation on blocking failure" [ -e "$SBX/repo/$STATE_REL" ]

section "S11 — the project root is PINNED, never taken from the shell (epic-16 w2 S5, AC-4/R5)"
# One `.bionic` for producer and consumer: `resolve_project_root` maps a worktree (whose `--show-toplevel` is its own root) to the main repository via `--git-common-dir`; fixtures use a real `git worktree add`.

mk_committed_sandbox() {  # a sandbox whose repo has a commit, so worktrees can branch
  local d; d="$(mk_sandbox)"
  git -C "$d/repo" config user.email t@example.com
  git -C "$d/repo" config user.name "T"
  echo seed > "$d/repo/README.md"
  git -C "$d/repo" add README.md >/dev/null 2>&1
  git -C "$d/repo" commit -qm seed >/dev/null 2>&1
  printf '%s' "$d"
}

run_probe_in() {  # <sandbox> <cwd> [KEY=VAL ...] -> echoes exit code
  local sbx="$1" where="$2"; shift 2
  ( cd "$where" && env -u ANTHROPIC_API_KEY -u CLAUDE_CODE_OAUTH_TOKEN \
      HOME="$sbx/home" \
      CLAUDE_CONFIG_DIR="$sbx/config" \
      CLAUDE_CODE_SESSION_ID="$SESSION_A" \
      "$@" bash "$PROBE" ) >"$OUT" 2>"$ERR"
  echo $?
}

SBX="$(mk_committed_sandbox)"
mkdir -p "$SBX/repo/deep/nested/dir"
rc="$(run_probe_in "$SBX" "$SBX/repo/deep/nested/dir")"
expect_eq "from a subdirectory, the probe exits 0" "0" "$rc"
expect_true "…and writes the attestation at the REPO root, not the subdirectory" \
  [ -f "$SBX/repo/$STATE_REL" ]
expect_false "…nothing was written under the subdirectory it was run from" \
  [ -e "$SBX/repo/deep/nested/dir/.bionic" ]

SBX="$(mk_committed_sandbox)"
WT="$SBX/wt"
git -C "$SBX/repo" worktree add -q -b probe-wt "$WT" >/dev/null 2>&1

rc="$(run_probe_in "$SBX" "$WT")"
expect_eq "run from inside a worktree, the probe exits 0" "0" "$rc"
expect_true "…the attestation lands under the MAIN repository's .bionic" \
  [ -f "$SBX/repo/$STATE_REL" ]
expect_false "…and NOT under the worktree's own phantom .bionic (R9: one address space)" \
  [ -e "$WT/.bionic" ]
# The record's own `repo=` field is the half the dispatch wall never reads, so nothing downstream would catch it wrong.
_att_repo="$(grep -m1 '^repo=' "$SBX/repo/$STATE_REL" | cut -d= -f2-)"
expect_eq "…and the record NAMES the pinned root, not the worktree" \
  "$(cd "$SBX/repo" && pwd -P)" "$(cd "$_att_repo" 2>/dev/null && pwd -P)"

mkdir -p "$WT/deep/dir"
rm -f "$SBX/repo/$STATE_REL"
rc="$(run_probe_in "$SBX" "$WT/deep/dir")"
expect_eq "from a subdirectory inside a worktree, the probe exits 0" "0" "$rc"
expect_true "…and still lands on the pinned root" [ -f "$SBX/repo/$STATE_REL" ]
expect_false "…with no .bionic left in the worktree subdirectory" [ -e "$WT/deep/dir/.bionic" ]

# Outside a git tree the fallback is PWD: the probe is runnable outside a repo.
SBX="$(mk_committed_sandbox)"
NOGIT="$SBX/notarepo"
mkdir -p "$NOGIT"
rc="$(run_probe_in "$SBX" "$NOGIT")"
expect_eq "outside any git tree the probe still completes" "0" "$rc"
expect_true "…attesting against the working directory, as it always has" \
  [ -f "$NOGIT/$STATE_REL" ]

# The dispatch wall reprints this output verbatim inside a refusal, so advice here reaches an operator twice.

section "S10 — attestation version 2 and its reader (AC-25, wave-bionic-1.4.0-update)"
# The schema lives here: the writer's version and the set the reader accepts are pinned; the probe fields and budget line are driven by tests/resources.test.sh §E/§F.

expect_true "the script declares the version it writes" \
  grep -qE '^ATTESTATION_VERSION=2$' "$PROBE"
expect_true "the script declares the versions its reader accepts" \
  grep -qE '^ATTESTATION_VERSIONS_SUPPORTED="1 2"$' "$PROBE"

# A writer emitting a version its own reader refuses is the mid-upgrade deadlock; assert containment, not literals.
_wv="$(grep -m1 -oE '^ATTESTATION_VERSION=[0-9]+' "$PROBE" | cut -d= -f2)"
_sv="$(grep -m1 -oE '^ATTESTATION_VERSIONS_SUPPORTED="[^"]*"' "$PROBE" | cut -d'"' -f2)"
_contained=1
for _v in $_sv; do [ "$_v" = "$_wv" ] && _contained=0; done
expect_eq "the written version is inside the accepted set" "0" "$_contained"

# The documented schema block must name the version the code writes.
expect_true "the documented schema block shows version=$_wv" \
  grep -qE "^#[[:space:]]+version=$_wv[[:space:]]" "$PROBE"

SBX="$(mk_sandbox)"
rc="$(run_probe "$SBX")"
expect_eq "clean environment still exits 0 with the resources probe in the path" "0" "$rc"
ATT10="$SBX/repo/$STATE_REL"
expect_file_regex "the attestation declares version $_wv" "^version=$_wv\$" "$ATT10"
expect_file_regex "the attestation carries the budget as one parallel-budget string" \
  '^budget=writers=[0-9]+ suites=[0-9]+ worktrees=[0-9]+ test_jobs=[0-9]+ source=probe$' "$ATT10"

# READ MODE IS READ-ONLY: no lock, no session key, state directory byte-identical.
_before="$(ls "$SBX/repo/.bionic/tmp" | sort | tr '\n' ' ')"
_att_before="$(cat "$ATT10")"
CLAUDE_CODE_SESSION_ID= bash "$PROBE" --read "$ATT10" >"$OUT" 2>"$ERR"
expect_eq "--read accepts the record just written, with no session key set" "0" "$?"
expect_eq "--read leaves the state directory unchanged" \
  "$_before" "$(ls "$SBX/repo/.bionic/tmp" | sort | tr '\n' ' ')"
expect_eq "--read leaves the attestation byte-identical" "$_att_before" "$(cat "$ATT10")"
expect_true "--read echoes the record's key=value lines" grep -q '^session_id=' "$OUT"
expect_true "--read strips the comment line" [ "$(grep -c '^#' "$OUT" | tr -d ' ')" = "0" ]

bash "$PROBE" --read "$SBX/repo/.bionic/tmp/no-such-file.state" >"$OUT" 2>"$ERR"
expect_eq "--read on an absent file exits 5" "5" "$?"
bash "$PROBE" --read >"$OUT" 2>"$ERR"
expect_eq "--read with no path exits 5" "5" "$?"

finish
