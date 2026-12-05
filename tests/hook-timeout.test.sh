#!/bin/bash
# tests/hook-timeout.test.sh — HOOKS NEVER TIME OUT, asserted as a COUNT THAT MUST NOT GROW WITH THE INPUT.
# A hook killed by its `timeout: 10` fails open. Each input below runs through the real hook twice, small and large of
# the same shape, and the shell commands the hook executes are counted (THE TRACER); the counts must be EQUAL, so a hook
# that walks its input in shell steps fails on any machine at any load. Only §DEADLINE, §TURN-END and §BUDGET read a
# clock: a slowed wall answers before the platform's limit, a late turn end ends, and each hook fits half its deadline.
# Blind spot: one shell operation whose cost grows with its operand (`${v//pat/}`, a `${s:i:1}` walking UTF-8, a
# whole-string append, a quadratic awk) is ONE traced command at any size; a count cannot see it.
# Inputs are shaped, not just sized (quote density, match offset, multibyte length): a1/a2 governing-skill Edit of a
# 64 KB / 200 KB plan; b2-b4, c, d, e, f, g, k bash-walls commands (heredoc, quote-dense, `&&` chain, `python3 -c`).
# Every row runs under /bin/bash (3.2) and the newest bash on PATH, and asserts the verdict only the far side of its
# hot path gives, so an early exit cannot count equal for the wrong reason.
# THE TRACER is a BASH_ENV prelude pointing xtrace at fd 87 with a marker in PS4; 3.2 lacks BASH_XTRACEFD, so it gets a
# DEBUG trap that re-points fd 2 before each command. Markers are counted as bytes (`LC_ALL=C`): pipeline stages share
# the fd and a UTF-8 grep skipped a marker after half an em dash.
# §3 is the mutation control: copies of the hooks with a loop over the input planted count more on the large input, and
# the base hot lines that walked in shell steps, copied verbatim, do too, while the shipped hook counts the same.
# Fixture: the engaged project and envelopes are the shapes the hooks read; each hook gets its own
# TMPDIR so the kept evidence folds cannot follow another run. Every fixture size is asserted before a count is read.
# Usage: bash tests/hook-timeout.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"

WALLS_HOOK="${BIONIC_BASH_WALLS_UNDER_TEST:-${BIONIC_HOOKS_DIR}/bash-walls.sh}"
GS_HOOK="${BIONIC_GOVERNING_SKILL_UNDER_TEST:-${BIONIC_HOOKS_DIR}/canonical-sdlc-governing-skill.sh}"

command -v jq >/dev/null 2>&1      || { echo "hook-timeout: jq absent — suite cannot run"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "hook-timeout: python3 absent — suite cannot run"; exit 1; }
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/hook-timeout-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

SID="7d1e2f3a-4b5c-4d6e-8f70-81a2b3c4d5e6"
ACTOR="aht4reader-0123456789abcdef"
FAKE_HOME="$SANDBOX/home"
HT_TMP="$SANDBOX/tmp"
mkdir -p "$FAKE_HOME" "$SANDBOX/in" "$HT_TMP"

# The count rows measure commands, not time: unless a hook under test is named, they run a copy of the payload whose
# table (scripts/lib/ceilings.sh) gives both walls a limit no input here reaches, so a loaded machine cannot cut a large
# input off at the wall's own deadline. §DEADLINE and §TURN-END drive the shipped hooks.
HT_PLUG="$SANDBOX/plug"
if [ -z "${BIONIC_BASH_WALLS_UNDER_TEST:-}${BIONIC_GOVERNING_SKILL_UNDER_TEST:-}" ]; then
  mkdir -p "$HT_PLUG" && cp -RL "$BIONIC_SCRIPTS_DIR/payload/." "$HT_PLUG/" 2>/dev/null
  sed -i.bak -e '/^SC_LIMIT=/s/wall=[0-9]*/wall=900/' -e '/^SC_LIMIT=/s/guard=[0-9]*/guard=900/' "$HT_PLUG/scripts/lib/ceilings.sh"
  WALLS_HOOK="$HT_PLUG/hooks/bash-walls.sh"; GS_HOOK="$HT_PLUG/hooks/canonical-sdlc-governing-skill.sh"
fi
for _h in "$WALLS_HOOK" "$GS_HOOK"; do
  [ -f "$_h" ] || { echo "hook-timeout: no hook at $_h — suite refuses to run"; exit 1; }
  /bin/bash -n "$_h" || { echo "hook-timeout: $_h does not parse — suite refuses to run"; exit 1; }
done


ht_newest_bash() {
  local best="" bestv=-1 cand v
  while IFS= read -r cand; do
    [ -x "$cand" ] || continue
    v=$("$cand" -c 'printf "%d" $(( BASH_VERSINFO[0] * 10000 + BASH_VERSINFO[1] * 100 + BASH_VERSINFO[2] ))' 2>/dev/null) || continue
    case "$v" in ''|*[!0-9]*) continue ;; esac
    if [ "$v" -gt "$bestv" ]; then best="$cand"; bestv="$v"; fi
  done <<EOF
$(type -ap bash)
EOF
  printf '%s' "$best"
}
ht_version() { "$1" -c 'printf "%s" "$BASH_VERSION"' 2>/dev/null; }

NEWEST_BASH="$(ht_newest_bash)"
SHELLS="/bin/bash"
if [ -n "$NEWEST_BASH" ] && [ "$(ht_version "$NEWEST_BASH")" != "$(ht_version /bin/bash)" ]; then
  SHELLS="/bin/bash $NEWEST_BASH"
fi
OLD_IS_32=0
case "$(ht_version /bin/bash)" in 3.*) OLD_IS_32=1 ;; esac


HT_PRELUDE="$SANDBOX/xtrace-prelude.sh"
cat > "$HT_PRELUDE" <<'PRELUDE'
exec 87>>"$HT_TRACE_OUT"
PS4='+|HTCOUNT|${BASH_SOURCE##*/}:${LINENO}| '
if [ "${BASH_VERSINFO[0]}" -ge 5 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -ge 1 ]; }; then
  BASH_XTRACEFD=87
else
  exec 2>&87
  set -T
  trap 'exec 2>&87' DEBUG
fi
set -x
PRELUDE

HT_RC=""; HT_OUT=""; HT_ERR=""; HT_N=""
# ht_run <shell> <script> <stdin-file> <cwd> — one untraced run: HT_RC, HT_OUT, HT_ERR.
ht_run() {
  ( cd "$4" && env HOME="$FAKE_HOME" TMPDIR="$HT_TMP" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
      BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" LANG=en_US.UTF-8 LC_ALL= LC_CTYPE= \
      "$1" "$2" < "$3" > "$SANDBOX/.out" 2> "$SANDBOX/.err" )
  HT_RC=$?
  HT_OUT=$(cat "$SANDBOX/.out" 2>/dev/null); HT_ERR=$(cat "$SANDBOX/.err" 2>/dev/null)
}
# ht_count <shell> <script> <stdin-file> <cwd> — one traced run: HT_N (commands executed), HT_RC, HT_OUT.
ht_count() {
  local tr="$SANDBOX/.trace"
  : > "$tr"
  ( cd "$4" && env HOME="$FAKE_HOME" TMPDIR="$HT_TMP" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
      BIONIC_PLUGINS_DIR="$SANDBOX/no-plugins" LANG=en_US.UTF-8 LC_ALL= LC_CTYPE= \
      HT_TRACE_OUT="$tr" BASH_ENV="$HT_PRELUDE" \
      "$1" "$2" < "$3" > "$SANDBOX/.out" 2>/dev/null )
  HT_RC=$?
  HT_OUT=$(cat "$SANDBOX/.out" 2>/dev/null)
  HT_N=$(LC_ALL=C grep -o '|HTCOUNT|' "$tr" 2>/dev/null | wc -l | tr -d ' ')
  rm -f "$tr"
}
ht_bytes() {  # <payload> -> the bytes of its command, or of the file an Edit names
  local c; c="$(jq -r '.tool_input.command // empty' "$1")"
  if [ -n "$c" ]; then printf '%s' "$c" | wc -c | tr -d ' '; else wc -c < "$(jq -r '.tool_input.file_path' "$1")" | tr -d ' '; fi
}


mk_repo() {  # <name> -> an engaged git repo on a feature branch
  local repo="$SANDBOX/$1"
  mkdir -p "$repo/.bionic/tmp" "$repo/.bionic/docs/plans/epic-01-demo" "$repo/.bionic/docs/record"
  git -C "$repo" init -q 2>/dev/null
  git -C "${repo:?}" config user.email t@example.com
  git -C "${repo:?}" config user.name "T"
  printf 'seed\n' > "$repo/README.md"
  git -C "$repo" add README.md
  git -C "$repo" commit -qm seed 2>/dev/null
  git -C "$repo" checkout -q -b feature/t4 2>/dev/null
  : > "$repo/.bionic/tmp/engaged-$SID.state"
  printf '%s' "$repo"
}

setup_section "the repos and the inputs"

[ ! -d "$HT_PLUG" ] || expect_eq "the count rows' copy holds both walls 897 s past their start (the copy's table proved)" "897 897" \
  "$(/bin/bash -c '. "$1" && sc_deadline wall && printf "%s " "$SC_S" && sc_deadline guard && printf "%s" "$SC_S"' _ "$HT_PLUG/scripts/lib/ceilings.sh")"

R_GS="$(mk_repo gs)"
R_AGENT="$(mk_repo agent)"; : > "$R_AGENT/.bionic/tmp/roster-$SID.state"
R_COMMIT="$(mk_repo commit)"
R_CHAIN="$(mk_repo chain)"
# g's repo path holds `memory`, which sends every command through cmd_write_targets; BIONIC_CLAUDE_HOME names the store.
R_MEM="$(mk_repo memory)"
mkdir -p "$FAKE_HOME/.claude/projects/-x/memory"

# The evidence gate refuses a commit at Step 5 whose log holds no regression proof: c's witness.
bound_marker "$R_COMMIT" "$SID" "$(plan_fixture --current 5 "$R_COMMIT/.bionic/docs/plans/epic-01-demo/wave-01-c.plan.md" wave)"

GS_PLAN="$R_GS/.bionic/docs/plans/epic-01-demo/big.plan.md"
GS_PLAN_L="$R_GS/.bionic/docs/plans/epic-01-demo/bigger.plan.md"

python3 - "$SANDBOX/in" "$GS_PLAN" "$GS_PLAN_L" "$SID" "$ACTOR" "$R_GS" "$R_AGENT" "$R_COMMIT" "$R_CHAIN" "$R_MEM" <<'PY'
import json, sys
d, plan_s, plan_l, sid, actor, r_gs, r_agent, r_commit, r_chain, r_mem = sys.argv[1:11]
LARGE = 200000
meta = {}
def put(name, payload):
    json.dump(payload, open("%s/%s.json" % (d, name), "w"))

# -- a: a version-15 plan at step 3 whose Tasks table runs to 64 KB / 200 KB --
head = """---
governing-skill: superpowers:writing-plans
sdlc-step: 3
epic: epic-01-demo
wave: wave-01-x
canonical_sdlc_version: 15
intent: build
rigor: double
scale: wave
working-branch: wave/01-x
base-sha: abc1234
cleanup_on_finish: true
use_worktree: false
surface_type: none
language: none
has_ui: false
multi_agent: false
deploy_target: none
model_plan: orchestrator=fable-5-high; exec-complex=opus-fresh; exec-standard=sonnet-fresh; explore=sonnet-fresh
parallel-budget: writers=8 suites=4 worktrees=32 test_jobs=8 source=probe
---

## Goal

A concise paragraph describing this fixture's goal.

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
"""
def row(i):
    return "| T%d | 4 | build | rewrite the reader so it walks the table once — row %05d | — | 30m | REQ-x | a.sh | — |\n" % (i, i)
def plan(path, size, suffix):
    body = head
    i = 0
    rows = {}
    while len(body.encode()) < size:
        i += 1
        rows[i] = len(body.encode())
        body += row(i)
    open(path, "w").write(body)
    total = len(body.encode())
    def nearest(off):
        return min(rows, key=lambda k: abs(rows[k] - off))
    for name, frac in (("a1", 0.122), ("a2", 0.912)):
        k = nearest(int(total * frac))
        old = row(k).rstrip("\n")
        new = old.replace("| build |", "| bogus |")
        put(name + suffix, {"session_id": sid, "tool_name": "Edit",
            "tool_input": {"file_path": path, "old_string": old, "new_string": new,
                           "replace_all": False}})
        meta[name + suffix] = rows[k]
    meta["plan" + suffix] = total
plan(plan_s, 65790, "")
plan(plan_l, LARGE, "-l")

def bash_payload(cwd, cmd, agent=False):
    p = {"session_id": sid, "cwd": cwd, "hook_event_name": "PreToolUse", "tool_name": "Bash",
         "tool_input": {"command": cmd}, "tool_use_id": "toolu_hook_timeout"}
    if agent:
        p["agent_id"] = actor
        p["agent_type"] = "bionic:test-runner"
    return p

# -- b: a python heredoc rewriting a plan through s.replace('''…''', '''…''') --
def heredoc(size):
    lines = ["python3 - <<'PY'", "p = '.bionic/docs/plans/active.md'", "s = open(p).read()"]
    n = 0
    while len("\n".join(lines)) < size:
        n += 1
        lines.append("s = s.replace('''| T%d | 4 | build | the \"old\" reader — pending |''', '''| T%d | 4 | build | the \"new\" reader — landed |''')" % (n, n))
    lines += ["open(p, 'w').write(s)", "PY"]
    return "\n".join(lines)

# -- c: single-quoted words, one obfuscated commit at the end --
def quoted(size):
    cmd = "printf '%s\\n'"
    k = 0
    while len(cmd) < size:
        k += 1
        cmd += " 'w%04d'" % k
    return cmd + " && g'i't commit -m x"

# -- d: three && segments; the first is em dashes ending in a redirect --
def dash_seg(n):
    return 'printf %s "' + ("—" * n) + '" > out.txt'

# -- e, f, g: a python3 -c body, never a heredoc, so nothing strips it before the classifier
#    (T22). Many short lines, not a few long ones: cmd_class's line loop cost lines × length.
def pybody(size, measure_bytes):
    b = ["import re", "p = \".bionic/docs/plans/active.md\"", "s = open(p).read()"]
    n = 0
    while (len("\n".join(b).encode()) if measure_bytes else len("\n".join(b))) < size:
        n += 1
        b.append("s = s.replace(\"T%d — a\", \"T%d — b\")" % (n, n))
    b.append("open(p, \"w\").write(s)")
    return "\n".join(b)

# -- k: many SHORT double-quoted runs, each holding a backslash, then `make` (wave-24 critic
#    Addendum 2 B1). The quote-end scan paid per run on this shape; e/f are ONE long run. --
def kq(runs):
    return "echo " + " ".join(['"\\""'] * runs)

for suffix, hd_size, c_size, d_n, e_size, k_runs, g_size in (
        ("",   65400,  7680,  8000,  51700, 10400, 64000),
        ("-l", LARGE,  LARGE, 66700, LARGE, 40000, LARGE)):
    h = heredoc(hd_size)
    put("b2" + suffix, bash_payload(r_agent, h + "\ngit commit -m 'T4: rewrite'", agent=True))
    # b3, b4: b2's heredoc behind a leading cd, then a commit. b3's cd is relative, so only the
    # leading-cd read runs; b4's names an absolute directory, so the scan for later cds runs
    # too. The evidence gate's refusal of what Step 5 owes can only come after both (T28).
    put("b3" + suffix, bash_payload(r_commit, "cd sub && " + h + "\ngit commit -m x"))
    put("b4" + suffix, bash_payload(r_commit, "cd " + r_commit + " && " + h + "\ngit commit -m x"))
    meta["b3" + suffix] = len("cd sub && " + h + "\ngit commit -m x")
    c = quoted(c_size)
    put("c" + suffix, bash_payload(r_commit, c))
    meta["c" + suffix] = len(c)
    meta["c_quotes" + suffix] = c.count("'")
    seg = dash_seg(d_n)
    put("d" + suffix, bash_payload(r_chain, seg + " && echo two && echo three"))
    # d2: the same long segment, then a build segment — the witness that d's silence is the
    # hook finishing its walk rather than leaving early.
    put("d2" + suffix, bash_payload(r_chain, seg + " && make && echo three"))
    meta["d_seg_chars" + suffix] = len(seg)
    body = pybody(e_size, False)
    sq = "python3 -c '" + body + "'"
    dq = "python3 -c \"" + body.replace("\"", "'") + "\""
    put("e" + suffix, bash_payload(r_chain, sq))
    # e2, f: `make` on the next line — a build deny can only come from the segment after it.
    put("e2" + suffix, bash_payload(r_chain, sq + "\nmake"))
    put("f" + suffix, bash_payload(r_chain, dq + "\nmake"))
    meta["e_bytes" + suffix] = len(sq.encode())
    meta["e_lines" + suffix] = body.count("\n") + 1
    meta["e_inner_quotes" + suffix] = body.count("'")
    k = kq(k_runs)
    put("k" + suffix, bash_payload(r_chain, k + "\nmake"))
    meta["k" + suffix] = len(k)
    # g, g2: run where the cwd holds `memory` and the command does not. g writes inside the
    # repo, so silence; g2 writes the store after the same body, and the memory wall's refusal
    # can only come from a tokenizer that walked past it (T28).
    gbody = pybody(g_size, True)
    gq = "python3 -c '" + gbody + "'"
    put("g" + suffix, bash_payload(r_mem, gq + " > out.md"))
    put("g2" + suffix, bash_payload(r_mem, gq + " > ~/.claude/projects/-x/memory/n.md"))
    meta["g_bytes" + suffix] = len(gq.encode())
    meta["g_memory" + suffix] = (gq + " > out.md").count("memory")
    meta["g_inner_quotes" + suffix] = gbody.count("'")

# -- §3's reduced pairs: the shapes d, e and b4 at sizes whose traces stay small, because the
#    base hot lines print their whole remainder on every step of the walk they take --
for suffix, d_n, e_size, hd_size in (("-rs", 200, 2000, 2000), ("-rl", 800, 8000, 8000)):
    put("d" + suffix, bash_payload(r_chain, dash_seg(d_n) + " && echo two && echo three"))
    put("e" + suffix, bash_payload(r_chain, "python3 -c '" + pybody(e_size, False) + "'"))
    put("b4" + suffix, bash_payload(r_commit, "cd " + r_commit + " && " + heredoc(hd_size) + "\ngit commit -m x"))

# -- §3c's pair: the carrier reads a question of at most 65 536 bytes and refuses a larger one
#    unread ("command too large to read", hooks/permission-answer.sh), so its pair is 16 KB and
#    the largest question it reads, each a body with a push on the next line --
for name, size in (("pa", 16000), ("pa-l", 65400)):
    q = "python3 -c '" + pybody(size, True) + "'\ngit push origin main"
    put(name, {"session_id": sid, "cwd": r_chain, "hook_event_name": "PermissionRequest",
               "tool_name": "Bash", "tool_input": {"command": q},
               "permission_mode": "bypassPermissions", "permission_suggestions": []})
    meta[name] = len(q.encode())

json.dump(meta, open(d + "/meta.json", "w"))
PY

meta() { jq -r ".[\"$1\"]" "$SANDBOX/in/meta.json"; }
expect_true "fixture: a1's old_string sits within 1 KB of offset 8000" \
  awk -v o="$(meta a1)" 'BEGIN { exit !(o > 7000 && o < 9000) }'
expect_true "fixture: a2's old_string sits within 1 KB of offset 60000" \
  awk -v o="$(meta a2)" 'BEGIN { exit !(o > 59000 && o < 61000) }'
expect_true "fixture: a1-l and a2-l sit at the same fractions of the large plan (12%, 91%)" \
  awk -v a="$(meta a1-l)" -v b="$(meta a2-l)" -v n="$(meta plan-l)" \
  'BEGIN { exit !(a > 0.11 * n && a < 0.13 * n && b > 0.90 * n && b < 0.92 * n) }'
expect_true "fixture: b3's command is at least 64 000 characters" test "$(meta b3)" -ge 64000
expect_true "fixture: c's command is ~7.7 K with over 1 500 single quotes" \
  awk -v n="$(meta c)" -v q="$(meta c_quotes)" 'BEGIN { exit !(n >= 7600 && n <= 7900 && q >= 1500) }'
expect_true "fixture: d's long segment is at least 8 000 characters" test "$(meta d_seg_chars)" -ge 8000
expect_true "fixture: e's command is at least 50 000 bytes" test "$(meta e_bytes)" -ge 50000
expect_true "fixture: e's body is at least 1 000 lines" test "$(meta e_lines)" -ge 1000
expect_eq "fixture: e's body holds no single quote, so it is one quoted word" "0" "$(meta e_inner_quotes)"
expect_true "fixture: b3's command is at least 64 000 characters" test "$(meta b3)" -ge 64000
expect_true "fixture: k's command is at least 52 000 characters" test "$(meta k)" -ge 52000
expect_true "fixture: g's small command is at least 64 000 bytes" test "$(meta g_bytes)" -ge 64000
for _m in b3-l c-l k-l; do
  expect_true "fixture: $_m's command is at least 200 000 characters" test "$(meta "$_m")" -ge 200000
done
expect_true "fixture: c-l keeps c's quote density (over one quote in six characters)" \
  awk -v n="$(meta c-l)" -v q="$(meta c_quotes-l)" 'BEGIN { exit !(q * 6 > n) }'
expect_true "fixture: e-l's command is at least 200 000 bytes, at least 3 000 lines" \
  awk -v n="$(meta e_bytes-l)" -v l="$(meta e_lines-l)" 'BEGIN { exit !(n >= 200000 && l >= 3000) }'
expect_true "fixture: g-l's command is at least 200 000 bytes" test "$(meta g_bytes-l)" -ge 200000
for _m in "" -l; do
  expect_eq "fixture: e$_m's body holds no single quote, so it is one quoted word" "0" "$(meta "e_inner_quotes$_m")"
  expect_eq "fixture: g$_m's body holds no single quote, so it is one quoted word" "0" "$(meta "g_inner_quotes$_m")"
  expect_eq "fixture: g$_m's command never says memory — the cwd is what screens it in" "0" "$(meta "g_memory$_m")"
done
expect_contains "fixture: …and g's cwd does" "memory" "$(jq -r .cwd "$SANDBOX/in/g.json")"


# pair <label> <shell> <script> <cwd> <small stdin> <large stdin> <want rc> <witness> <chan>: counts at both sizes,
# asserts equal; a witness of SILENT asserts empty stdout. PAIR_NS / PAIR_NL hold the counts for §3.
PAIR_NS=""; PAIR_NL=""
pair() {
  local label="$1" sh="$2" script="$3" cwd="$4" small="$5" large="$6" want_rc="$7" witness="$8" chan="$9"
  local size inp got n_s="" n_l=""
  for size in small large; do
    if [ "$size" = small ]; then inp="$small"; else inp="$large"; fi
    rm -f "$cwd/.bionic/tmp/farm-out.state"
    ht_run "$sh" "$script" "$inp" "$cwd"
    expect_eq "$label, $size: exit $want_rc" "$want_rc" "$HT_RC"
    if [ "$chan" = out ]; then got="$HT_OUT"; else got="$HT_ERR"; fi
    if [ "$witness" = SILENT ]; then
      expect_eq "$label, $size: the hot path was reached and answered — silence, with its pair beside it" "" "$got"
    else
      expect_contains "$label, $size: the hot path was reached — $witness" "$witness" "$got"
    fi
    rm -f "$cwd/.bionic/tmp/farm-out.state"
    ht_count "$sh" "$script" "$inp" "$cwd"
    expect_eq "$label, $size: the traced run took the same exit" "$want_rc" "$HT_RC"
    if [ "$size" = small ]; then n_s="$HT_N"; else n_l="$HT_N"; fi
  done
  PAIR_NS="$n_s"; PAIR_NL="$n_l"
  echo "hook-timeout: $label: $n_s commands at $(ht_bytes "$small") bytes, $n_l at $(ht_bytes "$large") bytes"
  expect_true "$label: the tracer counted the run (${n_s:-0} commands)" test "${n_s:-0}" -gt 0
}
# row <id> <hook> <repo> <expected exit> <witness substring> <channel: out|err>
row() {
  local id="$1" hook="$2" repo="$3" want_rc="$4" witness="$5" chan="$6" sh
  for sh in $SHELLS; do
    pair "$id [$sh]" "$sh" "$hook" "$repo" "$SANDBOX/in/$id.json" "$SANDBOX/in/$id-l.json" "$want_rc" "$witness" "$chan"
    expect_eq "$id [$sh]: the hook runs as many commands on the large input as on the small one" "$PAIR_NS" "$PAIR_NL"
  done
}

section "1 — governing-skill: a 64 KB / 200 KB plan Edit near its start and near its end"
echo "hook-timeout: shells = $SHELLS"
row a1 "$GS_HOOK" "$R_GS" 2 "kind bogus" err
row a2 "$GS_HOOK" "$R_GS" 2 "kind bogus" err

section "2 — bash-walls: the heredoc, the quote-dense command, the long chain segment"
row b2 "$WALLS_HOOK" "$R_AGENT"  2 "a read-only role never commits" err
row c  "$WALLS_HOOK" "$R_COMMIT" 2 "a fact this step owes is missing" err
# d is the input counted (silence); d2 adds a build segment behind the long one, so its deny proves the walk got past it.
row d  "$WALLS_HOOK" "$R_CHAIN"  0 SILENT out
row d2 "$WALLS_HOOK" "$R_CHAIN"  0 "chain-class command" out

section "2b — bash-walls: a quoted python3 -c body the classifier reads whole (T22)"
# e is counted (silence); e2 and f put `make` after the body, so their deny proves the reading walked past it.
row e  "$WALLS_HOOK" "$R_CHAIN"  0 SILENT out
row e2 "$WALLS_HOOK" "$R_CHAIN"  0 "farm-out [deny] class=build" err
row f  "$WALLS_HOOK" "$R_CHAIN"  0 "farm-out [deny] class=build" err
row k  "$WALLS_HOOK" "$R_CHAIN"  0 "farm-out [deny] class=build" err

section "2c — bash-walls: a leading cd before the heredoc, and a body read for its writes (T28)"
# b3 and b4 are b behind a `cd`; the refusal is the evidence gate judging the commit after reading where the `cd` went.
row b3 "$WALLS_HOOK" "$R_COMMIT" 2 "a fact this step owes is missing" err
row b4 "$WALLS_HOOK" "$R_COMMIT" 2 "a fact this step owes is missing" err
# g is counted (it writes out.md, silence); g2 writes the store after the same body, so its refusal proves the whole read.
export BIONIC_CLAUDE_HOME="$FAKE_HOME/.claude"
row g  "$WALLS_HOOK" "$R_MEM"    0 SILENT out
row g2 "$WALLS_HOOK" "$R_MEM"    2 "this writes the memory store" err
unset BIONIC_CLAUDE_HOME

section "3c — permission-answer: a 16 KB and a 64 KB question answered in as many commands (wave-25 T4, D1)"
# The carrier is registered at timeout 10 and a hook killed mid-read answers nothing, so it is counted whole under 3.2 on
# e's body with a push on the next line. The large question is the largest it reads (past 65 536 bytes it denies
# unread, a different path); the witness is the reserved denial.
PA_HOOK="${BIONIC_HOOKS_DIR}/permission-answer.sh"
jq '.tool_input.command = "touch out.txt"' "$SANDBOX/in/pa.json" > "$SANDBOX/in/pa-small.json"
expect_true "fixture: the carrier's small question is at least 16 000 bytes" test "$(meta pa)" -ge 16000
expect_true "fixture: …and the large one between 64 000 and the 65 536 it reads" \
  awk -v n="$(meta pa-l)" 'BEGIN { exit !(n >= 64000 && n <= 65536) }'
expect_eq "fixture: /bin/bash is 3.2, the shell the CLI runs the hook under" "1" "$OLD_IS_32"
ht_run /bin/bash "$PA_HOOK" "$SANDBOX/in/pa-small.json" "$R_CHAIN"
expect_eq "permission-answer small [/bin/bash]: answered (denied: this unbound session's payload names no scratch)" \
  "deny" "$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.decision.behavior // "none"' 2>/dev/null)"
PA_NS=""; PA_NL=""
for _sz in "" -l; do
  ht_run /bin/bash "$PA_HOOK" "$SANDBOX/in/pa$_sz.json" "$R_CHAIN"
  expect_eq "permission-answer pa$_sz [/bin/bash]: exit 0" "0" "$HT_RC"
  expect_contains "permission-answer pa$_sz: the reading got past the body to the push — a reserved denial" \
    "leaves the machine" "$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.decision.message // ""' 2>/dev/null)"
  ht_count /bin/bash "$PA_HOOK" "$SANDBOX/in/pa$_sz.json" "$R_CHAIN"
  expect_eq "permission-answer pa$_sz [/bin/bash]: the traced run took the same exit" "0" "$HT_RC"
  if [ -z "$_sz" ]; then PA_NS="$HT_N"; else PA_NL="$HT_N"; fi
done
echo "hook-timeout: permission-answer under /bin/bash ($(ht_version /bin/bash)): $PA_NS commands at $(meta pa) bytes, $PA_NL at $(meta pa-l)"
expect_true "permission-answer [/bin/bash]: the tracer counted the carrier (${PA_NS:-0} commands)" test "${PA_NS:-0}" -gt 0
expect_eq "permission-answer [/bin/bash]: the carrier answers in as many commands at 64 KB as at 16 KB" "$PA_NS" "$PA_NL"

section "DEADLINE — a wall slowed past its own deadline answers before the platform's limit and says to run again"
# fails-when: the bionic_deadline_arm call is deleted from hooks/bash-walls.sh or hooks/canonical-sdlc-governing-skill.sh,
# so that wall, slowed past a 1 s BIONIC_DEADLINE_S, admits the call (DL-1); the payload is refused when judged in time,
# so DL-1's refusal proves nothing (DL-0). The commit wall answers late, the guard refuses.
# The slow seam is an awk first on PATH whose every call made while the deadline is armed holds until it fires, at most
# 2 s; a `sleep` first on PATH marks the deadline's sleeper (its operand is BIONIC_DEADLINE_S) armed, then fired.
HT_SLOW="$SANDBOX/slow"; mkdir -p "$HT_SLOW"
printf '#!/bin/bash\nn=0\nif [ -e "%s/armed" ]; then until [ -e "%s/fired" ] || [ "$n" -ge 40 ]; do /bin/sleep 0.05; n=$((n + 1)); done; fi\nexec %s "$@"\n' \
  "$HT_SLOW" "$HT_SLOW" "$(command -v awk)" > "$HT_SLOW/awk"
printf '#!/bin/bash\n[ "$1" != "${BIONIC_DEADLINE_S:-}" ] || : > "%s/armed"\n/bin/sleep "$@"; rc=$?\n[ "$1" != "${BIONIC_DEADLINE_S:-}" ] || : > "%s/fired"\nexit $rc\n' \
  "$HT_SLOW" "$HT_SLOW" > "$HT_SLOW/sleep"
chmod +x "$HT_SLOW/awk" "$HT_SLOW/sleep"
HT_SECS=""
ht_late() {  # <hook> <stdin-file> <cwd> [slow|<seam dir>] -> HT_RC, HT_OUT, HT_ERR, HT_SECS; a seam runs it with a 1 s deadline
  local t0 seam="${4:-}"; t0=$(date +%s)
  [ "$seam" != slow ] || { seam="$HT_SLOW"; rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"; }
  if [ -n "$seam" ]; then PATH="$seam:$PATH" BIONIC_DEADLINE_S=1 ht_run /bin/bash "$1" "$2" "$3"; else ht_run /bin/bash "$1" "$2" "$3"; fi
  HT_SECS=$(( $(date +%s) - t0 ))
}
ht_limit() { jq -r --arg h "/hooks/$1" '[.hooks[][].hooks[] | select(.command | endswith($h)) | .timeout] | min' "$BIONIC_HOOKS_DIR/hooks.json"; }
R_DLW="$(mk_repo dl-wall)"; R_DLG="$(mk_repo dl-guard)"
DL_PLAN_SRC="$(plan_fixture --current 3 "$SANDBOX/dl-plan/plans/epic-01-demo/wave-02-g.plan.md" task)"
jq -nc --arg s "$SID" --arg d "$R_DLW" '{session_id:$s,cwd:$d,hook_event_name:"PreToolUse",tool_name:"Bash",
  tool_input:{command:"git commit -m x"}}' > "$SANDBOX/in/dl-wall.json"
jq -nc --arg s "$SID" --arg d "$R_DLG" --rawfile c "$DL_PLAN_SRC" '{session_id:$s,cwd:$d,hook_event_name:"PreToolUse",
  tool_name:"Write",tool_input:{file_path:"\($d)/.bionic/docs/plans/epic-01-demo/wave-02-g.plan.md",content:$c}}' > "$SANDBOX/in/dl-guard.json"
dl_said() {  # <hook> -> 0 when the slowed hook answered as its kind does: the commit wall late, the guard refused
  case "$1" in
    bash-walls.sh) [ "$HT_RC" = 0 ] && [ -z "$(dl_late_out)" ] ;;
    *) [ "$HT_RC" = 2 ] ;;
  esac
}
# dl_late_out -> what a late wall's stdout lacks: a PreToolUse deny; nothing when it holds one.
dl_late_out() {
  [ "$(printf '%s' "$HT_OUT" | jq -r '.hookSpecificOutput.permissionDecision // ""' 2>/dev/null)" = deny ] || printf 'no deny on stdout'
}
while read -r dl_key dl_hook dl_repo; do
  ht_late "$BIONIC_HOOKS_DIR/$dl_hook" "$SANDBOX/in/dl-$dl_key.json" "$dl_repo"
  expect_eq "DL-0 $dl_hook, judged in time: the call passes" "0" "$HT_RC"
  [ "$HT_RC" = 0 ] || echo "DL-0 $dl_hook said: $(printf '%.300s' "$HT_ERR")"
  ht_late "$BIONIC_HOOKS_DIR/$dl_hook" "$SANDBOX/in/dl-$dl_key.json" "$dl_repo" slow
  expect_true "DL-1 $dl_hook, slowed past its 1 s deadline: answered as its kind (exit $HT_RC)" dl_said "$dl_hook"
  expect_contains "DL-1 …it says it ran out of time" "ran out of time" "$HT_ERR"
  expect_contains "DL-1 …and to do it again" "again" "$HT_ERR"
  DL_LIMIT="$(ht_limit "$dl_hook")"
  expect_true "DL-1 …inside the ${DL_LIMIT:-?} s the platform allows it (took ${HT_SECS} s)" test "$HT_SECS" -lt "${DL_LIMIT:-0}"
done <<DL_EOF
wall bash-walls.sh $R_DLW
guard canonical-sdlc-governing-skill.sh $R_DLG
DL_EOF
# fails-when: the arm ignores who wrote the input, so the close's own ask, slowed past its deadline, is cut (DL-2);
# the arm skips any id that starts like the close's, so a near form is not cut (DL-3). DL-1 is the host-shaped twin.
for dl_id in closeout-preflight-41-7-2 closeout-preflight-41-7-2x; do
  jq -c --arg i "$dl_id" '.session_id = $i' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-close.json"
  ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-close.json" "$R_DLW" slow
  case "$dl_id" in
    *x) expect_true "DL-3 an id near the close's form ($dl_id), slowed: cut late, as a host call" dl_said bash-walls.sh ;;
    *) expect_eq "DL-2 the close's own ask ($dl_id), slowed past its 1 s deadline: no host cuts it, judged in full" "0" "$HT_RC"
       expect_eq "DL-2 …and never cut late" "no deny on stdout" "$(dl_late_out)" ;;
  esac
done
# fails-when: the arm trusts a sc_deadline the environment exported instead of the table's file, so the deadline is the
# function's 1 s, not the table's 11 s lowered to 2 (DL-4).
DL_EX="$(sc_deadline() { SC_S=1; }; export -f sc_deadline; rm -f "$HT_SLOW/armed" "$HT_SLOW/fired"
  PATH="$HT_SLOW:$PATH" BIONIC_DEADLINE_S=2 ht_run /bin/bash "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-wall.json" "$R_DLW"
  printf '%s|%s|%s' "$HT_RC" "$(dl_late_out)" "$HT_ERR")"
expect_eq "DL-4 a sc_deadline the environment exports is not read: the slowed wall is cut late (exit 0, a deny)" "0|" \
  "$(printf '%s\n' "$DL_EX" | head -1 | cut -d'|' -f1,2)"
expect_contains "DL-4 …at the table's deadline, lowered to 2 s, not the function's 1 s" "this command 2 s after" "$DL_EX"

# fails-when: the body runs in the foreground, so the deadline waits for a held child and the answer comes after the
# host's limit (DL-5); the late answer takes a refusal's exit and line, so no suite can tell it from a failed gate (DL-6).
# The seam holds the body's first awk as a 30 s holder, which only the wall's end of its group kills.
R_DLL="$(mk_repo dl-late)"
bound_marker "$R_DLL" "$SID" "$(plan_fixture --current 5 "$R_DLL/.bionic/docs/plans/epic-01-demo/wave-01-l.plan.md" wave)"
jq -c --arg d "$R_DLL" '.cwd = $d' "$SANDBOX/in/dl-wall.json" > "$SANDBOX/in/dl-late.json"
jq -c '.tool_input.command = "git push origin HEAD:main"' "$SANDBOX/in/dl-late.json" > "$SANDBOX/in/dl-push.json"
HT_HOLD="$SANDBOX/hold"; mkdir -p "$HT_HOLD"; DL_HOLDER="ht-holder-${SANDBOX##*.}"
printf '#!/bin/bash\n[ -e "%s/started" ] && exec %s "$@"\nprintf "%%s\\n" "${BIONIC_HELD:-none}" > "%s/started"\nexec -a %s /bin/sleep 30\n' \
  "$HT_HOLD" "$(command -v awk)" "$HT_HOLD" "$DL_HOLDER" > "$HT_HOLD/awk"; chmod +x "$HT_HOLD/awk"
dl_hands() { /usr/bin/grep -h '|ev=hand|what=wall-late|' "$R_DLL"/.bionic/docs/record/*/run.log 2>/dev/null; }
dl_until() {  # <shell test> -> 0 once it holds, 1 after 10 s: a poll that ends on its event
  local n=0
  until eval "$1"; do [ "$n" -lt 200 ] || return 1; /bin/sleep 0.05; n=$((n + 1)); done
}
ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-late.json" "$R_DLL" "$HT_HOLD"
expect_true "DL-5 a commit wall with one child held past its 1 s deadline answered inside the host's 14 s (took ${HT_SECS} s)" \
  test "$HT_SECS" -lt "$(ht_limit bash-walls.sh)"
expect_eq "DL-5 …and blocked the call: a PreToolUse deny on stdout" "" "$(dl_late_out)"
expect_true "DL-5 …and the held child is gone: the wall ended its group" dl_until '! pgrep -f "$DL_HOLDER" >/dev/null'
DL_HELD="$(cat "$HT_HOLD/started" 2>/dev/null)"
expect_match "DL-5 …the child was held inside the body's hold" "*/bionic-held-*" "$DL_HELD"
expect_true "DL-5 …which the late wall removed" dl_until '[ ! -e "$DL_HELD" ]'
pkill -f "$DL_HOLDER" 2>/dev/null || :
dl_until '[ -n "$(dl_hands)" ]'
expect_eq "DL-6 the late wall wrote one hand line, what=wall-late" "1" "$(dl_hands | /usr/bin/grep -c .)"
expect_late "DL-6 the late wall reads as late: exit 0, no refusal's line, a late hand line" "$HT_RC" "$HT_ERR" "$(dl_hands)"
expect_contains "DL-6 …its own line on stderr" "bionic: command late — the wall ran out of time" "$HT_ERR"
ht_late "$BIONIC_HOOKS_DIR/bash-walls.sh" "$SANDBOX/in/dl-push.json" "$R_DLL"
expect_eq "DL-6 a refusal by the same wall, judged in time: exit 2" "2" "$HT_RC"
expect_contains "DL-6 …which expect_late reads as no late hook" "exit 2, not 0" "$(_tf_late_why "$HT_RC" "$HT_ERR" "$(dl_hands)")"

section "TURN-END — a turn end past its deadline ends every time, silent, with one hand line that is not a refusal"
# fails-when: the every-other counter is put back, so a late end is refused; it writes a refusal's line, or none, or its
# deadline is not armed, so a slowed end writes no line.
R_TE="$(mk_repo turn-end)"
bound_marker "$R_TE" "$SID" "$(plan_fixture --current 5 "$R_TE/.bionic/docs/plans/epic-01-demo/wave-01-t.plan.md" wave)"
jq -nc --arg s "$SID" --arg d "$R_TE" '{session_id:$s,cwd:$d,hook_event_name:"Stop",stop_hook_active:false}' > "$SANDBOX/in/te.json"
te_hands() { /usr/bin/grep -h 'ev=hand|' "$R_TE"/.bionic/docs/record/*/run.log 2>/dev/null | /usr/bin/grep -oE 'what=[^|]*|deadline=[^|]*' | xargs; }
te_stop() { ht_late "$BIONIC_HOOKS_DIR/stop.sh" "$SANDBOX/in/te.json" "$R_TE" "$@"; }
TE_LIMIT="$(ht_limit stop.sh)"; te_want=""
for n in 1 2 3; do
  te_stop slow; te_want="${te_want:+$te_want }what=turn-end-unjudged deadline=1"
  expect_eq "TE-$n slow end $n in a row: exit 0, silent, one hand line more and none a refusal's" "0|||$te_want" \
    "$HT_RC|$HT_OUT|$HT_ERR|$(te_hands)"
  expect_true "TE-$n …inside the ${TE_LIMIT:-?} s the platform allows (took ${HT_SECS} s)" test "$HT_SECS" -lt "${TE_LIMIT:-0}"
done
te_stop
expect_eq "TE-4 a turn end judged in time passes, and writes no hand line" "0|$te_want" "$HT_RC|$(te_hands)"

section "BUDGET — on the longest fixture each hook's starts at 15 ms plus its own work is at most half its own deadline"
# fails-when: a hook's starts at 15 ms and its own work pass half the deadline its wall cuts at (sc_deadline: the host's
# limit less the margin) on tools/speed.sh's long copy, 100 rows and 11,700 lines (B1, B2); a hook's starts pass the
# count reached or differ between the 5,850-line copy and the long one, or it reads more of the long log than of the
# short beyond the whole reads it is allowed (B1, B2); the turn end folds the log four times, as at 2.6.0 (B0, planted
# in both copies). Starts and bytes are the tool's `count`; own work is the best of three `time` runs less the starts
# at the start cost measured beside it, so a loaded machine slows the time and nothing else asserted here.
BT_SH="$SANDBOX/budget.sh"; BT_L="$SANDBOX/speed"; BT_S="$SANDBOX/speed-short"
cat > "$BT_SH" <<'BT'
. "$1/tools/speed.sh" || exit 1
SPEED_DIR="$2"; SPEED_LOAD_WAIT=0; d="$2/plain"
if [ "$3" = build ]; then
  mkdir -p "$d/out" "$d/tmpdir" "$d/gate" "$d/config" "$d/bin" && git clone -q --shared "$1" "$d/proj" \
    && git -C "$d/proj" checkout -q -B main "$(git -C "$1" rev-parse HEAD)" \
    && cp -R "$1/payload/scripts/." "$d/proj/payload/scripts/" && cp -R "$4/." "$d/proj/hooks/" || exit 1
  FIXTURE_LIB="$d/proj/payload/scripts/lib" FIXTURE_JOBS=16 fixture_run "$d/proj" 100 "$5" > "$d/out/fixture.out" \
    && sp_bind "$d" && sp_snap "$d"; exit
fi
c="$(sp_count "$3" | sed -n '/^starts=/p')"; [ "${4:-}" != count ] || { printf '%s\n' "$c"; exit; }
w="$(sp_time "$3" 3 | sed -n 's/^median .* walls=\[\([0-9.]*\).*/\1/p')"
t0=$EPOCHREALTIME; for ((i = 0; i < 300; i++)); do x=$(/usr/bin/true); done; t1=$EPOCHREALTIME
printf '%s wall_s=%s start_ms=%s\n' "$c" "$w" "$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", (b - a) * 1000 / 300 }')"
BT
expect_true "BUDGET fixture: ${NEWEST_BASH:-no bash} keeps the clock the speed tool times with" \
  "${NEWEST_BASH:-false}" -c '[ -n "${EPOCHREALTIME:-}" ]'
for bt in "$BT_S 5850" "$BT_L 11700"; do
  bt_d="${bt% *}"; bt_n="${bt#* }"
  "${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$bt_d" build "$BIONIC_HOOKS_DIR" "$bt_n" > "$bt_d.build.log" 2>&1
  BT_N="$(awk 'END { print NR }' "$bt_d/plain/proj/.bionic/docs/record/wave-01-fx/run.log" 2>/dev/null)"
  expect_true "BUDGET fixture: the copy's log holds $bt_n lines (${BT_N:-none}; $(tail -1 "$bt_d.build.log"))" \
    test "${BT_N:-0}" -ge "$bt_n"
done
bt_v() { printf '%s\n' "$2" | sed -n "s/.*$1=\\([0-9.]*\\).*/\\1/p"; }  # <key> <count line> -> its value
bt_log() { wc -c < "$1/plain/proj/.bionic/docs/record/wave-01-fx/run.log" | tr -d ' '; }
# bt_hook <hook> <label> <exit> <stderr witness> <starts reached> <whole reads> -> held (B1, B2) or caught (B0)
bt_hook() {
  local l s half o e sum n m flat
  l="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_L" "$1" 2>&1 | tail -1)"
  s="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_S" "$1" count 2>&1 | tail -1)"
  half="$(/bin/bash -c '. "$1" && sc_deadline "$2" && echo "$SC_S"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh" "$1")"
  sum="$(printf '%s\n' "$l" | awk -v d="${half:-0}" '{ for (i = 1; i <= NF; i++) { split($i, kv, "="); v[kv[1]] = kv[2] } }
    END { own = v["wall_s"] - v["starts"] * v["start_ms"] / 1000; printf "%.2f %.2f %.2f", v["starts"] * 0.015 + own, own, d / 2 }')"
  n="$(bt_v starts "$l")"; m="$(bt_v starts "$s")"
  # beyond its allowed whole reads, the long log costs no more than a tenth over the short one
  flat="$(awk -v a="$(bt_v log_read "$l")" -v b="$(bt_v log_read "$s")" -v k="$6" -v x="$(bt_log "$BT_L")" -v y="$(bt_log "$BT_S")" \
    'BEGIN { if (a == "" || b == "") print "unread"; else if (a - k * x <= (b - k * y) * 1.1) print "flat"; else print "grows" }')"
  echo "hook-timeout: $2 $1: long $l; short $s → bytes $flat; starts at 15 ms plus own work, own work, half the deadline: $sum"
  o="$(cat "$BT_L/plain/out/count-$1.out" 2>/dev/null)"; e="$(cat "$BT_L/plain/out/count-$1.err" 2>/dev/null)"
  expect_regex "$2 $1 answered as at its far side: exit $3, the log read" "^starts=[1-9][0-9]* rc=$3 log_read=[1-9]" "$l"
  if [ "$4" = SILENT ]; then expect_eq "$2 $1 …silent" "" "$o$e"; else expect_contains "$2 $1 …$4" "$4" "$e"; fi
  set -- "$1" "$2" ${sum:-9 9 0} "$5" "$6"
  case "$2" in
    B0) expect_true "$2 $1 folding the log four times is caught: ${n:-?} starts > $6, bytes $flat, or $3 s > $5 s" \
          awk -v n="${n:-0}" -v r="$6" -v f="$flat" -v b="$3" -v h="$5" 'BEGIN { exit !(n > r || f != "flat" || (h > 0 && b > h)) }' ;;
    *) expect_true "$2 $1 starts no more programs than the $6 reached (before this row: stop 44, wall 189)" test "${n:-999}" -le "$6"
       expect_eq "$2 $1 …as many at 5,850 lines as at 11,700" "${m:-none}" "${n:-}"
       expect_eq "$2 $1 …and reads the long log no more than the short beyond its $7 whole reads" flat "$flat"
       expect_true "$2 $1: starts at 15 ms plus own work is at most half its ${half:-?} s deadline: $3 s ≤ $5 s" \
          awk -v b="$3" -v h="$5" 'BEGIN { exit !(h > 0 && b <= h) }' ;;
  esac
}
bt_hook stop B1 0 SILENT 32 0
# units_record_landings and line_unjudged each read the wall's log whole
bt_hook wall B2 2 "a fact this step owes is missing" 153 2
for bt in "$BT_L" "$BT_S"; do cat >> "$bt/plain/proj/payload/scripts/lib/proof.sh" <<'PLANT'
f="$(declare -f proof_step_held)"; eval "_bt_held${f#proof_step_held}"
proof_step_held() {
  ( _proof_reader_load; ev="$(reader_events "$1")"; reader_events() { printf '%s\n' "$ev"; }
    for i in 1 2 3 4; do reader_facts "$1"; done ) >/dev/null 2>&1
  _bt_held "$@"
}
PLANT
done
expect_true "B0 meta: the plant wraps the long copy's proof_step_held" /bin/bash -c '. "$1/proof.sh" && declare -F _bt_held' _ "$BT_L/plain/proj/payload/scripts/lib"
bt_hook stop B0 0 SILENT 32 0

finish
