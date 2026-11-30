#!/bin/bash
# hooks/preflight-probe.sh — the environment check, run by hand once per session before a dispatch;
# registered on no channel. Only when every blocking probe passes does it write this session's
# attestation, whose existence is the start gate's whole verdict.
#   blocking: a credential is present (presence, not validity), the repo and state directory
#     are writable. Any failure leaves no attestation and removes an earlier one.
#   context, never blocking: git baseline, other live sessions on this project, the machine.
# [WALL: tests/preflight-probe.test.sh]
#
# The record, .bionic/tmp/preflight-<session_id>.state, is `key=value` lines read by key, never by
# position; this file owns its schema. With no budget measured it is version 1.
#     version=2                       kind=preflight-attestation
#     session_id=<session key>        written_at=<epoch>   written_at_iso=<UTC>
#     repo=<resolved repo root>       git_branch= git_head= git_dirty=
#     credential_source=<where the credential was found, never the credential>
#     other_sessions=<count seen by the warn-only scan>
#     cores= mem_gb= disk_free_gb= load_1m= os=                          (v2)
#     budget=writers=N suites=N worktrees=N test_jobs=N source=probe    (v2; caps nothing)
# The key is `session_id`, the payload field the gate reads. `--read <file>` prints the key lines
# of an attestation of a supported version, and writes nothing.
#
#   exit 0 — the attestation for this session is present on disk
#   exit 1 — a blocking probe failed; no usable attestation on disk (a prior one was deleted or
#            emptied; if neither, the message names the file to remove by hand)
#   exit 2 — refused or could not complete; no attestation on disk
#   exit 3 — no session key; state left untouched
#   exit 4 — the state lock is held by another writer; state left untouched
#   exit 5 — `--read` only: the file is not a readable attestation of a supported version
#
# A repo controls its own .bionic/, so each path written is checked for a symlink first and the
# record goes in by mktemp and rename: a hostile repo can make this refuse, never attest.

set -u

# Absolute, so the re-run line it prints works from any cwd.
HOOK_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
[ -n "$HOOK_DIR" ] || HOOK_DIR="$(dirname "$0")"

# Written as one version; read as any still on disk.
ATTESTATION_VERSION=2
ATTESTATION_VERSIONS_SUPPORTED="1 2"
# The CLI version whose subagent PostToolUse payload was last seen to carry a top-level `agent_id`
# (read by hooks/ruling-push.sh and lib/walls.sh); another version warns. Move it after a fresh check.
PAYLOAD_SHAPE_VALIDATED_CLI="2.1.223"
STATE_BASENAME_PREFIX="preflight-"
STATE_BASENAME_SUFFIX=".state"
LEGACY_STATE_BASENAME="preflight.state"
LOCK_BASENAME=".preflight.lock"
# A reader copy of hooks/dispatch-preflight.sh's roster filename constants.
ROSTER_PREFIX="roster-"
ROSTER_SUFFIX=".state"

say()  { printf 'preflight: %s\n' "$1"; }
warn() { printf 'preflight: WARN %s\n' "$1"; }
die()  { printf 'preflight: %s\n' "$1" >&2; }

attestation_version_supported() {  # <version string>
  local v
  for v in $ATTESTATION_VERSIONS_SUPPORTED; do
    [ "$v" = "${1:-}" ] && return 0
  done
  return 1
}

if [ "${1:-}" = "--read" ]; then
  _read_target="${2:-}"
  if [ -z "$_read_target" ]; then
    die "REFUSED — --read needs a file path."
    exit 5
  fi
  if [ -L "$_read_target" ]; then
    die "REFUSED — $_read_target is a symbolic link; an attestation is never read through one."
    exit 5
  fi
  if [ ! -f "$_read_target" ] || [ ! -r "$_read_target" ]; then
    die "REFUSED — no readable attestation at $_read_target."
    exit 5
  fi
  # By key, never by position.
  _read_version="$(grep -m1 '^version=' "$_read_target" 2>/dev/null | cut -d= -f2-)"
  if [ -z "$_read_version" ]; then
    die "REFUSED — $_read_target carries no version= line; it is not an attestation record."
    exit 5
  fi
  if ! attestation_version_supported "$_read_version"; then
    die "REFUSED — attestation version $_read_version is not one this reader knows"
    die "(supported: $ATTESTATION_VERSIONS_SUPPORTED). Re-take the attestation with a"
    die "matching build: bash ${HOOK_DIR}/preflight-probe.sh"
    exit 5
  fi
  grep -v '^#' "$_read_target" 2>/dev/null | grep -E '^[A-Za-z_][A-Za-z0-9_]*='
  exit 0
fi

# Fail open: without the resources library a machine still attests, at version 1.
RESOURCES_LIB=""
for _cand in "$HOOK_DIR/../scripts/lib/resources.sh" \
             "$HOOK_DIR/../payload/scripts/lib/resources.sh"; do
  [ -r "$_cand" ] && { RESOURCES_LIB="$_cand"; break; }
done
PROBE_CORES=""; PROBE_MEM_GB=""; PROBE_DISK_GB=""; PROBE_LOAD_1M=""; PROBE_OS=""
PROBE_BUDGET=""
if [ -n "$RESOURCES_LIB" ]; then
  # shellcheck disable=SC1090
  . "$RESOURCES_LIB" 2>/dev/null || RESOURCES_LIB=""
fi

BIONIC_LIB_WANT="root.sh session.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -n "$BIONIC_LIB_MISSING" ]; then loader_fail_open "preflight-probe"; fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# Asked by name: no hook lists time.sh.
bionic_need time.sh _time_epoch
# Soft: without alive.sh nothing is pruned and no other session is reported.
# shellcheck source=/dev/null
[ -r "$BIONIC_LIB/alive.sh" ] && . "$BIONIC_LIB/alive.sh"

# The dispatch wall rebuilds the attestation's filename from this same reader.
SESSION_ID=$(session_id "" 2>/dev/null) || SESSION_ID=""
if [ -z "$SESSION_ID" ]; then
  die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty)."
  die "An unkeyed attestation validates nothing, so none is written and existing state is"
  die "left untouched. Run this from inside a Claude Code session."
  exit 3
fi

CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"

# State lives under the main repository's .bionic, even from a linked worktree (lib/root.sh).
REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2

BIONIC_DIR="$REPO_REAL/.bionic"
STATE_DIR="$BIONIC_DIR/tmp"
STATE_FILE="$STATE_DIR/${STATE_BASENAME_PREFIX}${SESSION_ID}${STATE_BASENAME_SUFFIX}"
LEGACY_STATE_FILE="$STATE_DIR/$LEGACY_STATE_BASENAME"
LOCK_DIR="$STATE_DIR/$LOCK_BASENAME"

# Refuse a symlink on the way to the state directory before any write.
for _component in "$BIONIC_DIR" "$STATE_DIR"; do
  if [ -L "$_component" ]; then
    die "REFUSED — $_component is a symbolic link."
    die "The state directory must be a real directory inside the repo. Remove the link"
    die "and re-run; nothing was written."
    exit 2
  fi
done

BLOCKING_FAILED=0
STATE_DIR_OK=1

fail_probe() {  # <message>
  printf 'preflight: FAIL  %s\n' "$1"
  BLOCKING_FAILED=1
}
pass_probe() { printf 'preflight: ok    %s\n' "$1"; }

# 1. credential present: only its existence is read, never the credential.
CRED_SOURCE=""
if [ -n "${ANTHROPIC_API_KEY:-}" ]; then
  CRED_SOURCE="environment"
elif [ -n "${CLAUDE_CODE_OAUTH_TOKEN:-}" ]; then
  CRED_SOURCE="environment token"
elif [ -s "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.credentials.json" ]; then
  CRED_SOURCE="credentials file"
elif command -v security >/dev/null 2>&1 &&
     security find-generic-password -s "Claude Code-credentials" >/dev/null 2>&1; then
  CRED_SOURCE="login keychain"
fi
if [ -n "$CRED_SOURCE" ]; then
  pass_probe "credential present ($CRED_SOURCE)"
else
  fail_probe "credential absent — no ANTHROPIC_API_KEY, no CLAUDE_CODE_OAUTH_TOKEN, no credentials file, no keychain entry"
fi

# 2. repo writable — proven by writing, not by mode bits
_probe_file="$(mktemp "$REPO_REAL/.preflight-write-check.XXXXXX" 2>/dev/null)"
if [ -n "$_probe_file" ] && [ -f "$_probe_file" ]; then
  rm -f "$_probe_file"
  pass_probe "repo writable ($REPO_REAL)"
else
  fail_probe "repo NOT writable ($REPO_REAL)"
fi

# 3. state dir writable — created if absent, then proven by writing
mkdir -p "$STATE_DIR" 2>/dev/null
if [ -d "$STATE_DIR" ]; then
  _probe_file="$(mktemp "$STATE_DIR/.preflight-write-check.XXXXXX" 2>/dev/null)"
  if [ -n "$_probe_file" ] && [ -f "$_probe_file" ]; then
    rm -f "$_probe_file"
    pass_probe "state dir writable ($STATE_DIR)"
  else
    STATE_DIR_OK=0
    fail_probe "state dir NOT writable ($STATE_DIR)"
  fi
else
  STATE_DIR_OK=0
  fail_probe "state dir could not be created ($STATE_DIR)"
fi

# A second layer: refuses a state directory outside the repo should the symlink checks weaken.
if [ "$STATE_DIR_OK" -eq 1 ]; then
  STATE_DIR_REAL="$(cd "$STATE_DIR" 2>/dev/null && pwd -P)"
  case "${STATE_DIR_REAL:-}/" in
    "$REPO_REAL"/*) : ;;
    *)
      die "REFUSED — the state directory resolves outside the repo (${STATE_DIR_REAL:-unresolvable})."
      exit 2
      ;;
  esac
fi

# Prune on every run with a usable state directory: the legacy single-slot file, and each
# attestation whose session is dead by lib/alive.sh's rule (a transcript outlives its session).
prune_stale_attestations() {
  [ -e "$LEGACY_STATE_FILE" ] && rm -f "$LEGACY_STATE_FILE" 2>/dev/null
  local f base sid
  for f in "$STATE_DIR"/"$STATE_BASENAME_PREFIX"*"$STATE_BASENAME_SUFFIX"; do
    [ -e "$f" ] || continue
    base="$(basename "$f")"
    sid="${base#"$STATE_BASENAME_PREFIX"}"
    sid="${sid%"$STATE_BASENAME_SUFFIX"}"
    [ "$sid" = "$SESSION_ID" ] && continue
    alive_session "$sid" || rm -f "$f" 2>/dev/null
  done
}

[ "$STATE_DIR_OK" -eq 1 ] && declare -F alive_session >/dev/null 2>&1 && prune_stale_attestations

GIT_BRANCH="-"; GIT_HEAD="-"; GIT_DIRTY="-"
if is_repo .; then
  GIT_BRANCH="$(git symbolic-ref --short -q HEAD 2>/dev/null)"; [ -n "$GIT_BRANCH" ] || GIT_BRANCH="-"
  GIT_HEAD="$(git rev-parse --short HEAD 2>/dev/null)";          [ -n "$GIT_HEAD" ]   || GIT_HEAD="-"
  GIT_DIRTY="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"; [ -n "$GIT_DIRTY" ] || GIT_DIRTY="-"
  say "git baseline: branch $GIT_BRANCH @ $GIT_HEAD, $GIT_DIRTY uncommitted path(s)"
else
  say "git baseline: not a git working tree (context only, not blocking)"
fi

# Other live sessions on this project, found beside this session's transcript: warn only.
OTHER_SESSIONS=0
PROJ_DIR=""
if [ -d "$CONFIG_DIR/projects" ]; then
  for _d in "$CONFIG_DIR"/projects/*/; do
    [ -d "$_d" ] || continue
    if [ -f "$_d$SESSION_ID.jsonl" ]; then PROJ_DIR="${_d%/}"; break; fi
  done
fi
# For a live foreign session: whether it has a roster, and each subagent no roster names.
report_roster_coverage() {  # <foreign session id> <that session's transcript dir>
  local sid="$1" tdir="$2" has_roster="absent"
  [ -f "$STATE_DIR/${ROSTER_PREFIX}${sid}${ROSTER_SUFFIX}" ] && has_roster="present"
  warn "another live session on this project: $sid (its process is running; roster: ${has_roster})"

  local sub="$tdir/$sid/subagents"
  [ -d "$sub" ] || return 0
  local meta base aid rf covered
  for meta in "$sub"/agent-*.meta.json; do
    [ -f "$meta" ] || continue
    base="${meta##*/}"; base="${base%.meta.json}"; aid="${base#agent-}"
    covered=0
    for rf in "$STATE_DIR"/"${ROSTER_PREFIX}"*"${ROSTER_SUFFIX}"; do
      [ -f "$rf" ] || continue
      if grep -qF "|agent_id=${aid}|" "$rf" 2>/dev/null; then covered=1; break; fi
    done
    [ "$covered" -eq 0 ] && warn "UNROSTERED live subagent metadata: ${aid} (session ${sid})"
  done
}

if [ -n "$PROJ_DIR" ]; then
  while IFS= read -r _t; do
    [ -n "$_t" ] || continue
    _other="$(basename "$_t" .jsonl)"
    [ "$_other" = "$SESSION_ID" ] && continue
    declare -F alive_session >/dev/null 2>&1 && alive_session "$_other" || continue
    OTHER_SESSIONS=$((OTHER_SESSIONS + 1))
    report_roster_coverage "$_other" "$PROJ_DIR"
  done <<EOF
$(find "$PROJ_DIR" -maxdepth 1 -name '*.jsonl' 2>/dev/null)
EOF
  [ "$OTHER_SESSIONS" -eq 0 ] && say "no other live session detected on this project"
else
  say "session roster: this session's transcript directory was not found (context only)"
fi

# Probed from the repo root: the disk term bounds worktrees, which are cut beside the repo.
if [ -n "$RESOURCES_LIB" ]; then
  _probe_line="$( cd "$REPO_REAL" 2>/dev/null && resources_probe 2>/dev/null )"
  # By key, never by position.
  _pf() { printf '%s\n' "$_probe_line" | tr ' ' '\n' | grep "^$1=" | head -1 | cut -d= -f2-; }
  PROBE_CORES="$(_pf cores)"; PROBE_MEM_GB="$(_pf mem_gb)"
  PROBE_DISK_GB="$(_pf disk_free_gb)"; PROBE_LOAD_1M="$(_pf load_1m)"; PROBE_OS="$(_pf os)"
  if [ -n "$PROBE_CORES" ] && [ -n "$PROBE_MEM_GB" ] && [ -n "$PROBE_DISK_GB" ] &&
     [ -n "$PROBE_LOAD_1M" ] && [ -n "$PROBE_OS" ]; then
    _budget="$(resources_budget "$PROBE_CORES" "$PROBE_MEM_GB" "$PROBE_DISK_GB" 2>/dev/null)"
    if [ -n "$_budget" ]; then
      PROBE_BUDGET="$_budget source=probe"
      say "machine: ${PROBE_CORES}c, ${PROBE_MEM_GB} GB, ${PROBE_DISK_GB} GB free, load ${PROBE_LOAD_1M} (${PROBE_OS})"
      say "probe estimate (caps nothing; a cap is a person's): $PROBE_BUDGET"
    fi
  fi
  # Any gap leaves PROBE_BUDGET empty, and the record falls back to version 1.
  [ -n "$PROBE_BUDGET" ] || say "resources: not measured on this run (attestation stays at version 1)"
else
  say "resources: library not found beside this script (attestation stays at version 1)"
fi

# The payload-shape canary: warn only, never written into the attestation.
_installed_cli_version="$(claude --version 2>/dev/null | grep -oE '^[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
if [ -n "$_installed_cli_version" ] && [ "$_installed_cli_version" != "$PAYLOAD_SHAPE_VALIDATED_CLI" ]; then
  warn "payload shape (agent_id/D-3 discriminator) unvalidated on $_installed_cli_version; re-run the 4/1 probe method — record/w3-slice1-posttooluse-probe.md — and move the pin"
fi

# A failed state directory may still hold a prior attestation the gate would pass: delete it, or
# empty it where deleting is forbidden (no session_id=, so refused). A symlink is only unlinked.
if [ "$STATE_DIR_OK" -eq 0 ]; then
  if [ -L "$STATE_FILE" ]; then
    rm -f "$STATE_FILE" 2>/dev/null
  elif [ -f "$STATE_FILE" ]; then
    rm -f "$STATE_FILE" 2>/dev/null
    [ -f "$STATE_FILE" ] && : > "$STATE_FILE" 2>/dev/null
  fi
  if [ -e "$STATE_FILE" ] && [ -s "$STATE_FILE" ]; then
    die "BLOCKED — a blocking probe failed, and the prior attestation at $STATE_FILE could"
    die "NEITHER be deleted nor emptied. It may still admit dispatches. Remove it by hand:"
    die "  rm -f $STATE_FILE"
  else
    die "BLOCKED — a blocking probe failed. No attestation was written, and any earlier"
    die "attestation has been deleted or emptied."
  fi
  die "Fix the failure above and re-run: bash ${HOOK_DIR}/preflight-probe.sh"
  exit 1
fi

# Lock before any read-modify-write, so two writers serialize.
LOCK_HELD=0
release_lock() { [ "$LOCK_HELD" -eq 1 ] && rmdir "$LOCK_DIR" 2>/dev/null; LOCK_HELD=0; }
trap release_lock EXIT

# Break a stale lock a killed run left behind, which would wedge every later run.
if [ -d "$LOCK_DIR" ] && [ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +2 2>/dev/null)" ]; then
  rmdir "$LOCK_DIR" 2>/dev/null
fi
_tries=0
while ! mkdir "$LOCK_DIR" 2>/dev/null; do
  _tries=$((_tries + 1))
  if [ "$_tries" -ge 20 ]; then
    die "BUSY — another writer holds $LOCK_DIR. State left untouched; re-run in a moment."
    exit 4
  fi
  sleep 0.1
done
LOCK_HELD=1

if [ -L "$STATE_FILE" ]; then
  rm -f "$STATE_FILE"
  die "REFUSED — the attestation path was a symbolic link; it was removed, not followed."
  die "Nothing was written through it, and no attestation is present."
  exit 2
fi
if [ -d "$STATE_FILE" ]; then
  die "REFUSED — the attestation path is occupied by a directory ($STATE_FILE)."
  die "Remove it and re-run; no attestation is present."
  exit 2
fi

if [ "$BLOCKING_FAILED" -eq 1 ]; then
  # A stale pass must not outlive the environment it described.
  rm -f "$STATE_FILE"
  die "BLOCKED — a blocking probe failed. No attestation was written, and any earlier"
  die "attestation has been deleted. Fix the failure above and re-run:"
  die "  bash ${HOOK_DIR}/preflight-probe.sh"
  exit 1
fi

tmp=""
abort_write() {  # <message> — leaves no attestation of any kind behind
  [ -n "${tmp:-}" ] && rm -f "$tmp"
  rm -f "$STATE_FILE" 2>/dev/null
  die "FAILED — $1"
  die "No attestation is present (any earlier one was deleted). Fix the cause and re-run."
  exit 2
}

# Delete first, then install atomically: every later failure leaves no attestation.
rm -f "$STATE_FILE" 2>/dev/null

tmp="$(mktemp "$STATE_FILE.XXXXXX" 2>/dev/null)"
[ -n "$tmp" ] && [ -f "$tmp" ] || abort_write "could not create a temporary file in $STATE_DIR"
chmod 600 "$tmp" 2>/dev/null || abort_write "could not restrict permissions on the temporary file"

# Version 2 only when the budget was measured.
if [ -n "$PROBE_BUDGET" ]; then
  RECORD_VERSION="$ATTESTATION_VERSION"
else
  RECORD_VERSION=1
fi

{
  printf '# bionic environment attestation — machine-local, safe to delete\n'
  printf 'version=%s\n'      "$RECORD_VERSION"
  printf 'kind=%s\n'         "preflight-attestation"
  printf 'session_id=%s\n'   "$SESSION_ID"
  printf 'written_at=%s\n'   "$(date -u +%s)"
  printf 'written_at_iso=%s\n' "$(iso_now)"
  printf 'repo=%s\n'         "$REPO_REAL"
  printf 'git_branch=%s\n'   "$GIT_BRANCH"
  printf 'git_head=%s\n'     "$GIT_HEAD"
  printf 'git_dirty=%s\n'    "$GIT_DIRTY"
  printf 'credential_source=%s\n' "$CRED_SOURCE"
  printf 'other_sessions=%s\n'    "$OTHER_SESSIONS"
  if [ "$RECORD_VERSION" -ge 2 ]; then
    # The budget is one string in the plan header's `parallel-budget:` shape.
    printf 'cores=%s\n'        "$PROBE_CORES"
    printf 'mem_gb=%s\n'       "$PROBE_MEM_GB"
    printf 'disk_free_gb=%s\n' "$PROBE_DISK_GB"
    printf 'load_1m=%s\n'      "$PROBE_LOAD_1M"
    printf 'os=%s\n'           "$PROBE_OS"
    printf 'budget=%s\n'       "$PROBE_BUDGET"
  fi
} > "$tmp" 2>/dev/null || abort_write "could not write the attestation record"

mv -f "$tmp" "$STATE_FILE" 2>/dev/null || abort_write "could not install the attestation at $STATE_FILE"
tmp=""

# Read back what was installed, by key.
_readback="$(grep -m1 '^session_id=' "$STATE_FILE" 2>/dev/null | cut -d= -f2-)"
[ "$_readback" = "$SESSION_ID" ] || abort_write "the installed attestation did not read back correctly"

say "attestation written for session $SESSION_ID"
say "  $STATE_FILE"
release_lock
exit 0
