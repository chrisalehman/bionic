#!/bin/bash
# SPAWN-WORKTREE — payload/scripts/spawn-worktree.sh, the universal worktree contract: parallel writers work in worktrees a
# dispatcher created. The suite asserts the result (worktree, branch, base, symlink, refusals) read back from git and the
# filesystem, not from the line the script prints.
# Hermetic: no network, no `claude` CLI, no ~/.claude, no contact with the checkout this suite runs inside: every git command
# is `-C <fixture>` or in a subshell already cd'd into one. Every refusal is asserted against the matching acceptance, and the
# mutation arms doctor a COPY of the script, never the production file.
# Usage: bash tests/spawn-worktree.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/wait.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
SPAWN="${REPO}/payload/scripts/spawn-worktree.sh"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

git_reads_no_machine

# The machine's own gate store, named before the world's replaces it in the environment: no request of this suite may land there.
REAL_GATE="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/gate"
# The world gives every process the suite starts, a landing's follower among them, its own gate store, and ends the followers
# before the directory goes.
. "$(dirname "$0")/lib/world.sh"

# A scratch repository shaped like a bionic-governed checkout: two commits, a `.bionic/` state directory, and a .gitignore
# keeping `.bionic/` and `.worktrees/` untracked. `abs` uses `pwd -P`: macOS $TMPDIR is reached through a symlink and the
# script resolves its paths physically.
new_repo() {
  local d="$1"
  mkdir -p "$d"
  git -C "$d" init --quiet 2>/dev/null
  git -C "$d" symbolic-ref HEAD refs/heads/main
  mkdir -p "$d/.bionic/docs"
  echo "state" > "$d/.bionic/docs/note.md"
  printf '.bionic\n.bionic/\n.worktrees/\n' > "$d/.gitignore"
  echo "one" > "$d/file.txt"
  git -C "$d" add .gitignore file.txt
  git -C "$d" commit --quiet -m "c1"
  echo "two" >> "$d/file.txt"
  git -C "$d" commit --quiet -am "c2"
  ( cd "$d" && pwd -P )
}

sha_of() { git -C "$1" rev-parse "${2:-HEAD}"; }

# Stdout alone is captured: the contract lines are the script's product, and a merged stderr would let a diagnostic
# masquerade as an attestation.
spawn_out() {
  local cwd="$1"; shift
  ( cd "$cwd" && bash "$SPAWN" "$@" 2>/dev/null )
}
spawn_out_with() {
  local script="$1" cwd="$2"; shift 2
  ( cd "$cwd" && bash "$script" "$@" 2>/dev/null )
}

section "Group 3: create — what the line CLAIMS is what is on disk"

R1="$(new_repo "$TMP/r1")"
SHA1="$(sha_of "$R1")"
spawn_out "$R1" create "$SHA1" feat-alpha >/dev/null

expect_true "the worktree directory exists"            test -d "${R1}/.worktrees/feat-alpha"
expect_eq   "the worktree HEAD is the requested base"  "$SHA1" "$(sha_of "${R1}/.worktrees/feat-alpha")"
expect_eq   "the branch was created at the base"       "$SHA1" "$(git -C "$R1" rev-parse refs/heads/feat-alpha)"
expect_eq   "the worktree is ON that branch"           "feat-alpha" "$(git -C "${R1}/.worktrees/feat-alpha" rev-parse --abbrev-ref HEAD)"
expect_true "a .bionic symlink IS planted"              test -L "${R1}/.worktrees/feat-alpha/.bionic"
expect_eq   "…and it resolves to the main checkout's .bionic" \
  "${R1}/.bionic" "$(cd "${R1}/.worktrees/feat-alpha/.bionic" && pwd -P)"
expect_eq "create adds NOTHING to the worktree tree beyond the checkout and the alias" \
  "" "$(cd "${R1}/.worktrees/feat-alpha" && ls -A | grep -v -e '^\.git$' -e '^file.txt$' -e '^\.gitignore$' -e '^\.bionic$')"
expect_match "the attestation carries an alias= field naming the resolved target" \
  "*alias=${R1}/.bionic" "$(spawn_out "$R1" create "$SHA1" feat-alpha-3)"
( cd "${R1}/.worktrees/feat-alpha" && mkdir -p .bionic/docs/record/w7 && printf 'evidence\n' > .bionic/docs/record/w7/x.md )
expect_eq "a relative record write from the worktree lands in the main tree" \
  "evidence" "$(cat "${R1}/.bionic/docs/record/w7/x.md" 2>/dev/null)"

section "Group 4: create — base resolution and the older-commit arm"

R2="$(new_repo "$TMP/r2")"
OLD2="$(sha_of "$R2" 'HEAD~1')"
HEAD2="$(sha_of "$R2")"
spawn_out "$R2" create "$OLD2" older >/dev/null
expect_eq   "the worktree really is at the older sha" "$OLD2" "$(sha_of "${R2}/.worktrees/older")"
expect_true "the older sha is not HEAD (the arm discriminates)" test "$OLD2" != "$HEAD2"
section "Group 5: create — where the worktree lands"
# `git worktree add` resolves a relative path against pwd, not the repo root: one arm uses the default parent, one a relative
# parent given from a cwd that is not the root.

R3="$(new_repo "$TMP/r3")"
SHA3="$(sha_of "$R3")"
EXT="$TMP/external-trees"; mkdir -p "$EXT"; EXT="$(cd "$EXT" && pwd -P)"
spawn_out "$R3" create "$SHA3" from-away "$EXT" >/dev/null
expect_true "an absolute parent outside the repo is honored — the worktree lands there" \
  test -d "${EXT}/from-away"
mkdir -p "$TMP/elsewhere"
expect_match "running from a cwd outside any repository is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$TMP/elsewhere" create "$SHA3" from-nowhere "$EXT")"

mkdir -p "$R3/sub"
OUT3B="$(spawn_out "$R3/sub" create "$SHA3" rel-parent "custom-trees")"
expect_match "a relative parent resolves against the repo root, never pwd" \
  "*path=${R3}/custom-trees/rel-parent *" "$OUT3B"
expect_false "no worktree was created under the caller's cwd" test -d "$R3/sub/custom-trees"

OUT3C="$(spawn_out "$R3" create "$SHA3" wave/17-99-demo)"
expect_match "a slashed branch name yields a flat directory named for its last component" \
  "*path=${R3}/.worktrees/17-99-demo branch=wave/17-99-demo *" "$OUT3C"
expect_true "the slashed branch exists" git -C "$R3" show-ref --verify --quiet refs/heads/wave/17-99-demo

section "Group 6: create — spawning from INSIDE a linked worktree"
# A dispatcher inside a worktree must produce a SIBLING under the main checkout, not a worktree inside a worktree: `main_root`
# is resolved via --git-common-dir regardless of cwd.

R4="$(new_repo "$TMP/r4")"
SHA4="$(sha_of "$R4")"
spawn_out "$R4" create "$SHA4" first >/dev/null
OUT4="$(spawn_out "${R4}/.worktrees/first" create "$SHA4" second)"
expect_match "a worktree spawned from inside a worktree is a SIBLING" \
  "*path=${R4}/.worktrees/second *" "$OUT4"
expect_true "the sibling carries the alias too" \
  test -L "${R4}/.worktrees/second/.bionic"
expect_eq "…resolving to the MAIN checkout's .bionic, not the parent worktree's" \
  "${R4}/.bionic" "$(cd "${R4}/.worktrees/second/.bionic" && pwd -P)"
expect_false "no nested .worktrees directory was created" test -d "${R4}/.worktrees/first/.worktrees"

section "Group 7: create — refusals"

R5="$(new_repo "$TMP/r5")"
SHA5="$(sha_of "$R5")"
BOGUS="0000000000000000000000000000000000000000"

expect_match "a base that is not a commit is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5" create "$BOGUS" nope)"
expect_false "the refused base left no worktree behind" test -e "${R5}/.worktrees/nope"
expect_false "the refused base left no branch behind" \
  git -C "$R5" show-ref --verify --quiet refs/heads/nope

spawn_out "$R5" create "$SHA5" taken >/dev/null
expect_match "an existing branch is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5" create "$SHA5" taken)"
expect_eq "the existing branch still points where it did" \
  "$SHA5" "$(git -C "$R5" rev-parse refs/heads/taken)"

mkdir -p "${R5}/.worktrees/occupied"
expect_match "an existing target path is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5" create "$SHA5" occupied)"
expect_false "the refused path did not become a branch" \
  git -C "$R5" show-ref --verify --quiet refs/heads/occupied
expect_eq "the occupied directory was not disturbed" "" "$(ls -A "${R5}/.worktrees/occupied")"

expect_match "a .. component in the parent is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5" create "$SHA5" escapee "../outside")"
expect_false "the traversal attempt created nothing outside the repo" test -d "$TMP/outside"
expect_match "a parent whose name merely contains dots is accepted" "spawn-worktree: OK *" \
  "$(spawn_out "$R5" create "$SHA5" dotty "my..trees")"

expect_match "a missing branch argument is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5" create "$SHA5")"
expect_match "no arguments at all is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5")"
expect_match "an unknown verb is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R5" summon "$SHA5" x)"
mkdir -p "$TMP/not-a-repo"
expect_match "running outside a git repository is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$TMP/not-a-repo" create "$SHA5" orphan)"

# A repo with no state directory cannot be given a symlink to one, and a dangling link would attest a path that is not there.
NB="$TMP/nobionic"; mkdir -p "$NB"; git -C "$NB" init --quiet
echo x > "$NB/f"; git -C "$NB" add f; git -C "$NB" commit --quiet -m c1
NBSHA="$(sha_of "$NB")"
expect_match "a repo with no .bionic directory is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$NB" create "$NBSHA" nostate)"
mkdir -p "$NB/.bionic"
expect_match "the same repo is accepted once .bionic exists (the arm discriminates)" \
  "spawn-worktree: OK *" "$(spawn_out "$NB" create "$NBSHA" nostate)"

section "§DISK: create refuses when free disk is under the largest tree (wave-28 T9; D15, REQ-2)"
# `create` refuses when the project's volume has less free space than the largest tree already there, naming both figures in KB.
# The figures are planted (BIONIC_PROBE_DISK_FREE_KB, BIONIC_PROBE_TREE_KB); DISK.4 plants only the free figure, so the
# measuring path is driven.
# fails-when: a create under the largest tree's size is admitted, or one at or over it refused,
# or the refusal names a figure it was not given.
RD="$(new_repo "$TMP/rd")"
SHAD="$(sha_of "$RD")"
OUTD1="$( cd "$RD" && BIONIC_PROBE_DISK_FREE_KB=5 BIONIC_PROBE_TREE_KB=9 bash "$SPAWN" create "$SHAD" d-low 2>/dev/null )"
expect_eq "DISK.1 free 5 KB under a largest tree of 9 KB is refused, naming both figures" \
  "spawn-worktree: FAIL reason=disk-low free_kb=5 largest_tree_kb=9" "$OUTD1"
expect_false "DISK.1b …leaving no worktree behind" test -e "${RD}/.worktrees/d-low"
expect_false "DISK.1c …and no branch" git -C "$RD" show-ref --verify --quiet refs/heads/d-low
expect_eq "DISK.1d …exiting 2, a refusal" "2" \
  "$( cd "$RD" && BIONIC_PROBE_DISK_FREE_KB=5 BIONIC_PROBE_TREE_KB=9 bash "$SPAWN" create "$SHAD" d-low-rc >/dev/null 2>&1; echo $? )"
OUTD2="$( cd "$RD" && BIONIC_PROBE_DISK_FREE_KB=9 BIONIC_PROBE_TREE_KB=9 bash "$SPAWN" create "$SHAD" d-even 2>/dev/null )"
expect_match "DISK.2 free equal to the largest tree is admitted" "spawn-worktree: OK path=${RD}/.worktrees/d-even *" "$OUTD2"
OUTD3="$( cd "$RD" && BIONIC_PROBE_DISK_FREE_KB=1 BIONIC_PROBE_TREE_KB=0 bash "$SPAWN" create "$SHAD" d-none 2>/dev/null )"
expect_match "DISK.3 with no tree's size to meet, a small free figure is admitted" "spawn-worktree: OK path=${RD}/.worktrees/d-none *" "$OUTD3"
DSZ="$(du -sk "${RD}/.worktrees/d-even" | awk '{ print $1 }')"
expect_true "DISK.4 meta: a real tree stands and du reads it above 1 KB (${DSZ})" test "${DSZ:-0}" -gt 1
OUTD4="$( cd "$RD" && BIONIC_PROBE_DISK_FREE_KB=1 bash "$SPAWN" create "$SHAD" d-meas 2>/dev/null )"
expect_match "DISK.4 free 1 KB against the measured trees is refused, naming the largest it measured" \
  "spawn-worktree: FAIL reason=disk-low free_kb=1 largest_tree_kb=[0-9]*" "$OUTD4"
expect_false "DISK.4b …and nothing was made" test -e "${RD}/.worktrees/d-meas"
OUTD5="$( cd "$RD" && bash "$SPAWN" create "$SHAD" d-real 2>/dev/null )"
expect_match "DISK.5 control: the real disk has room for a tree this small" "spawn-worktree: OK path=${RD}/.worktrees/d-real *" "$OUTD5"

section "Group 8: create — a tracked .bionic in the branch is left alone, no alias planted"
# A branch that already tracks something at `.bionic` owns that path, so `create` leaves it alone and the OK line carries no
# `alias=` field for this tree.

R6="$TMP/r6"; mkdir -p "$R6/.bionic"
git -C "$R6" init --quiet
git -C "$R6" symbolic-ref HEAD refs/heads/main
echo "tracked state" > "$R6/.bionic/tracked.md"   # tracked on purpose: no .gitignore
echo x > "$R6/f"
git -C "$R6" add .bionic/tracked.md f
git -C "$R6" commit --quiet -m "c1 with a tracked .bionic"
R6="$(cd "$R6" && pwd -P)"
SHA6="$(sha_of "$R6")"
OUT6="$(spawn_out "$R6" create "$SHA6" tracked-state)"

expect_match "a branch carrying a tracked .bionic is attested" "spawn-worktree: OK *" "$OUT6"
expect_true  "the worktree exists"       test -d "${R6}/.worktrees/tracked-state"
expect_true  "its .bionic is the branch's own DIRECTORY, not a link" \
  test -d "${R6}/.worktrees/tracked-state/.bionic"
expect_false "and it is not a symlink"   test -L "${R6}/.worktrees/tracked-state/.bionic"
expect_eq    "the branch's own state file is what is there" "tracked state" \
  "$(cat "${R6}/.worktrees/tracked-state/.bionic/tracked.md")"
expect_eq    "the attestation carries no alias= field for this tree" "0" \
  "$(printf '%s\n' "$OUT6" | grep -c 'alias=')"

# A branch tracking `.bionic` as a SYMLINK is the same case: left alone.
R6B="$TMP/r6b"; mkdir -p "$R6B"
git -C "$R6B" init --quiet
git -C "$R6B" symbolic-ref HEAD refs/heads/main
mkdir -p "$TMP/elsewhere-target"; echo elsewhere > "$TMP/elsewhere-target/note.md"
ln -s "$TMP/elsewhere-target" "$R6B/.bionic"
echo x > "$R6B/f"
git -C "$R6B" add .bionic f
git -C "$R6B" commit --quiet -m "c1, .bionic TRACKED as a symlink"
R6B="$(cd "$R6B" && pwd -P)"
SHA6B="$(sha_of "$R6B")"
OUT6B="$(spawn_out "$R6B" create "$SHA6B" mispointed)"
expect_match "create still succeeds" "spawn-worktree: OK *" "$OUT6B"
expect_true "a pre-existing symlink at .bionic is left exactly alone" \
  test -L "${R6B}/.worktrees/mispointed/.bionic"
expect_eq "…still resolving where it always did, not to the main checkout" \
  "$(cd "$TMP/elsewhere-target" && pwd -P)" \
  "$(cd "${R6B}/.worktrees/mispointed/.bionic" && pwd -P)"
expect_eq "the attestation carries no alias= field here either" "0" \
  "$(printf '%s\n' "$OUT6B" | grep -c 'alias=')"

section "Group 9: remove — the companion verb"

R7="$(new_repo "$TMP/r7")"
SHA7="$(sha_of "$R7")"
spawn_out "$R7" create "$SHA7" temp-work >/dev/null
expect_true "the alias exists before remove" test -L "${R7}/.worktrees/temp-work/.bionic"
OUT7="$(spawn_out "$R7" remove "${R7}/.worktrees/temp-work")"

expect_match "remove reports success" "spawn-worktree: REMOVED *" "$OUT7"
expect_false "the worktree directory is gone" test -d "${R7}/.worktrees/temp-work"
expect_true  "the BRANCH survives removal" git -C "$R7" show-ref --verify --quiet refs/heads/temp-work
expect_eq    "the branch still points at the base it was created from" \
  "$SHA7" "$(git -C "$R7" rev-parse refs/heads/temp-work)"
expect_eq    "git's worktree registry no longer lists it" "1" \
  "$(git -C "$R7" worktree list | grep -c .)"
expect_true  "the repo root's .bionic survived" test -f "${R7}/.bionic/docs/note.md"

# `remove` deletes a LEGACY link an older bionic planted, rather than leaving git to refuse over it; its target is untouched.
spawn_out "$R7" create "$SHA7" legacy-work >/dev/null
ln -s "${R7}/.bionic" "${R7}/.worktrees/legacy-work/.bionic"
OUT7L="$(spawn_out "$R7" remove "${R7}/.worktrees/legacy-work")"
expect_match "remove succeeds over a legacy link" "spawn-worktree: REMOVED *" "$OUT7L"
expect_false "the tree carrying a legacy link is gone" test -d "${R7}/.worktrees/legacy-work"
expect_true  "the state directory the legacy link pointed at is intact" \
  test -f "${R7}/.bionic/docs/note.md"

spawn_out "$R7" create "$SHA7" dirty-work >/dev/null
echo "unsaved" >> "${R7}/.worktrees/dirty-work/file.txt"
expect_match "a worktree with uncommitted changes is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R7" remove "${R7}/.worktrees/dirty-work")"
expect_true "the refused worktree is still there" test -d "${R7}/.worktrees/dirty-work"


expect_match "removing a path that is not a worktree is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R7" remove "${R7}/.worktrees/never-existed")"
expect_match "removing the MAIN checkout is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R7" remove "$R7")"
expect_match "remove with no path is refused" "spawn-worktree: FAIL reason=*" \
  "$(spawn_out "$R7" remove)"

section "Group 10: mutation and restore — do the pins above actually catch?"

# mutate_check doctors a copy and requires the verdict to be the unhealthy one; a sed that matched nothing is a failure, since a
# vacuous mutation proves nothing.
mutate_check() {
  local label="$1" expr="$2" fn="$3" want="$4"
  local copy="$TMP/mutant.sh"
  cp "$SPAWN" "$copy"
  # The library ships beside the script, so the copy gets it too: a mutant alone in a temp directory would take lib/roots.sh's
  # load refusal on every verb.
  mkdir -p "$TMP/lib"
  cp "$(dirname "$SPAWN")/lib"/*.sh "$TMP/lib/" 2>/dev/null
  sed -i.bak "$expr" "$copy" && rm -f "${copy}.bak"
  if cmp -s "$SPAWN" "$copy"; then
    no "$label" "the sed expression changed nothing — the mutation is vacuous"
  else
    expect_eq "$label" "$want" "$("$fn" "$copy")"
  fi
  rm -f "$copy"
}

# Mutation 1, the HEAD self-verification: a passthrough git wrapper rewrites `worktree add`'s final argument to HEAD, so the
# worktree's HEAD is not the requested base (fault injection on the environment; the script still runs a real git).
FAKEBIN="$TMP/fakebin"; mkdir -p "$FAKEBIN"
REAL_GIT="$(command -v git)"
cat > "$FAKEBIN/git" <<FAKE
#!/bin/bash
# A git that ignores the requested base for \`worktree add\`.
args=("\$@")
for ((i=0; i<\${#args[@]}; i++)); do
  if [ "\${args[i]}" = "worktree" ] && [ "\${args[i+1]:-}" = "add" ]; then
    args[\${#args[@]}-1]="HEAD"
    break
  fi
done
exec "${REAL_GIT}" "\${args[@]}"
FAKE
chmod +x "$FAKEBIN/git"

verify_head_check() {
  local script="$1"
  local rr; rr="$(new_repo "$TMP/mut1-$RANDOM")"
  local old; old="$(git -C "$rr" rev-parse HEAD~1)"
  local out
  out="$( cd "$rr" && PATH="${FAKEBIN}:$PATH" bash "$script" create "$old" m1 2>/dev/null )"
  case "$out" in
    "spawn-worktree: FAIL"*) echo "refused" ;;
    *)                       echo "attested-blindly" ;;
  esac
}

# Mutation 2, the legacy-link deletion in `remove`: the link must be UNTRACKED, since git's own removal refuses over an
# untracked file and a gitignored `.bionic` would let it delete the tree regardless.
verify_legacy_removal() {
  local script="$1"
  local rr; rr="$(new_repo "$TMP/mut2-$RANDOM")"
  printf '.worktrees/\n' > "$rr/.gitignore"
  git -C "$rr" commit --quiet -am "no .bionic ignore"
  local sha; sha="$(git -C "$rr" rev-parse HEAD)"
  spawn_out_with "$script" "$rr" create "$sha" m2 >/dev/null
  # An older bionic wrote no `/.bionic` exclude line, which would ignore the link: take it out so the link stays untracked.
  grep -vxF -- "/.bionic" "$rr/.git/info/exclude" > "$rr/.git/info/exclude.t79"
  mv "$rr/.git/info/exclude.t79" "$rr/.git/info/exclude"
  ln -s "$rr/.bionic" "$rr/.worktrees/m2/.bionic"
  spawn_out_with "$script" "$rr" remove "$rr/.worktrees/m2" >/dev/null
  if [ -d "$rr/.worktrees/m2" ] || [ -L "$rr/.worktrees/m2/.bionic" ]; then
    echo "survived"
  else
    echo "deleted"
  fi
}

# Mutation 3, the cleanup on failed verification, induced as in mutation 1: with cleanup gone, an unattested worktree and its
# branch survive the refusal.
verify_cleanup() {
  local script="$1"
  local rr; rr="$(new_repo "$TMP/mut3-$RANDOM")"
  echo "three" >> "$rr/file.txt"; git -C "$rr" commit --quiet -am c2
  local old; old="$(git -C "$rr" rev-parse HEAD~1)"
  ( cd "$rr" && PATH="${FAKEBIN}:$PATH" bash "$script" create "$old" m3 >/dev/null 2>&1 )
  if [ -d "$rr/.worktrees/m3" ] || git -C "$rr" show-ref --verify --quiet refs/heads/m3; then
    echo "residue"
  else
    echo "cleaned"
  fi
}

# Against the REAL script every verifier reports the healthy verdict, so the arms cannot pass for the wrong reason.
expect_eq "live build: an unhonored base is refused"    "refused" "$(verify_head_check "$SPAWN")"
expect_eq "live build: a legacy link is deleted by remove" "deleted" "$(verify_legacy_removal "$SPAWN")"
expect_eq "live build: a failed verification cleans up" "cleaned" "$(verify_cleanup "$SPAWN")"

mutate_check "mutation: head taken from the argument instead of the tree is caught" \
  's|head="$(git -C "$wt" rev-parse HEAD 2>/dev/null)"|head="$base_sha"|' \
  verify_head_check "attested-blindly"
mutate_check "mutation: the legacy-link deletion removed is caught" \
  's|^    rm -f "${wt_abs}/.bionic"$|    :|' \
  verify_legacy_removal "survived"
mutate_check "mutation: the cleanup on failed verification removed is caught" \
  's|^  cleanup_partial$|  :|' \
  verify_cleanup "residue"


section "Group 12: land — the verb lands onto the bound plan's working branch, in the checkout that holds it (wave-20 T8, REQ-1, D1)"
# End to end through this script's own verbs: the main checkout moves to a feature branch a human is working on, and `land` merges
# into the wave checkout, reading its target off the session's bound plan, without moving the feature branch.

LR="$(new_repo "$TMP/land-topology")"
LSID="spawn-land-session-01"
LBASE="$(sha_of "$LR")"
LWAVE_OUT="$(spawn_out "$LR" create "$LBASE" wave/20-demo)"
LWAVE="$(printf '%s\n' "$LWAVE_OUT" | tr ' ' '\n' | sed -n 's/^path=//p')"
LTREE_OUT="$(spawn_out "$LR" create "$LBASE" wt/20-T1)"
LTREE="$(printf '%s\n' "$LTREE_OUT" | tr ' ' '\n' | sed -n 's/^path=//p')"
echo work > "$LTREE/t1.txt"
git -C "$LTREE" add t1.txt
git -C "$LTREE" commit --quiet -m "T1 work"
git -C "$LR" checkout --quiet -b feature/human
LFEAT0="$(sha_of "$LR" feature/human)"
mkdir -p "$LR/.bionic/docs/plans/epic-x" "$LR/.bionic/tmp"
LPLAN="$LR/.bionic/docs/plans/epic-x/wave-x.plan.md"
printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/20-demo\n---\n# plan\n' > "$LPLAN"
LRLOG="$(run_log "$LPLAN")"; mkdir -p "${LRLOG%/*}"; printf 'run/v1|ev=step|n=4|at=2026-09-23T00:00:00Z\n' > "$LRLOG"
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$LPLAN" > "$LR/.bionic/tmp/engaged-${LSID}.state"

LREFSB="$(git -C "$LR" for-each-ref --format='%(refname) %(objectname)')"
LBARE="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$LTREE" 2>&1 )"; LBARE_RC=$?
expect_ne "…and exits non-zero" "0" "$LBARE_RC"
expect_eq "…and no ref moved" "$LREFSB" "$(git -C "$LR" for-each-ref --format='%(refname) %(objectname)')"

LREFS0="$(git -C "$LR" for-each-ref --format='%(refname) %(objectname)')"
LNOSID="$( cd "$LR" && env -u CLAUDE_CODE_SESSION_ID bash "$SPAWN" land "$LTREE" --by-hand --reason r 2>/dev/null )"; LNOSID_RC=$?
expect_match "land with no session id is refused, naming why" \
  "spawn-worktree: REFUSED reason=no-session*" "$LNOSID"
expect_eq "that refusal exits 2" "2" "$LNOSID_RC"
expect_eq "no ref moved" "$LREFS0" "$(git -C "$LR" for-each-ref --format='%(refname) %(objectname)')"
expect_true "the tree survives" test -d "$LTREE"

LOUT="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$LTREE" --by-hand --reason r 2>/dev/null )"; LRC=$?
expect_match "land from the bound session names the working branch and its checkout" \
  "spawn-worktree: LANDED branch=wt/20-T1 onto=wave/20-demo checkout=${LWAVE} merge=* removed=${LTREE} proofs=$(run_address "$LPLAN")" "$LOUT"
expect_eq   "it exits 0" "0" "$LRC"
expect_eq   "the feature branch did not move" "$LFEAT0" "$(sha_of "$LR" feature/human)"
expect_eq   "the main checkout is still on the feature branch" "feature/human" \
  "$(git -C "$LR" rev-parse --abbrev-ref HEAD)"
expect_eq   "wt/20-T1's work is in the wave branch" "0" "$(git -C "$LR" rev-list --count wave/20-demo..wt/20-T1)"
expect_true "and in the wave checkout's working tree" test -f "$LWAVE/t1.txt"
expect_false "the task tree is gone" test -d "$LTREE"

# `land` refuses while a `tests/run.sh` process has its script path or cwd in the project root or in the checkout the land merges
# into, whatever the session: in-process teammates share their orchestrator's session. The fixture is that fleet shape, with a
# stand-in runner that only sleeps. `BIONIC_CLAUDE_HOME` is scoped to these arms and unset right after.
LD1="$TMP/land-d1"
mkdir -p "$LD1/sessions"
LD1_PID=""
ld1_start() {
  ( cd "$1" && exec bash "$2" ) >/dev/null 2>&1 &
  LD1_PID=$!
  local i=0
  while [ $i -lt 100 ]; do
    case "$(ps -o command= -p "$LD1_PID" 2>/dev/null)" in *tests/run.sh*) return 0 ;; esac
    i=$((i+1)); sleep 0.05
  done
  return 1
}
ld1_stop() {
  [ -n "$LD1_PID" ] || return 0
  kill "$LD1_PID" 2>/dev/null; wait "$LD1_PID" 2>/dev/null
  LD1_PID=""
}
ld1_runner() {
  mkdir -p "$1/tests"
  printf '#!/bin/bash\nwhile :; do sleep 1; done\n' > "$1/tests/run.sh"
  chmod +x "$1/tests/run.sh"
}
# Folded into the one exit trap: a second `trap … EXIT` would replace the first and leak $TMP.
trap 'ld1_stop; world_end_followers "$TMP"; _world_cleanup; rm -rf "$TMP"' EXIT
LD1ELSE="$TMP/land-d1-else"; ld1_runner "$LD1ELSE"
LD1OTHER="$(new_repo "$TMP/land-d1-other-repo")"; ld1_runner "$LD1OTHER"
ld1_runner "$LWAVE"

LTREE2_OUT="$(spawn_out "$LR" create "$(sha_of "$LR" wave/20-demo)" wt/20-T2)"
LTREE2="$(printf '%s\n' "$LTREE2_OUT" | tr ' ' '\n' | sed -n 's/^path=//p')"
echo work2 > "$LTREE2/t2.txt"
git -C "$LTREE2" add t2.txt
git -C "$LTREE2" commit --quiet -m "T2 work"
printf '{"pid":%s,"sessionId":"%s","cwd":"%s","status":"busy","name":"self"}\n' \
  "$$" "$LSID" "$LR" > "$LD1/sessions/$$.json"
export BIONIC_CLAUDE_HOME="$LD1"
expect_true "a stand-in runner started (the floor: absolute script in the wave checkout)" \
  ld1_start "$LWAVE" "$LWAVE/tests/run.sh"
LREFS2="$(git -C "$LR" for-each-ref --format='%(refname) %(objectname)')"
LOUT2="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$LTREE2" --by-hand --reason r 2>/dev/null )"; LRC2=$?
expect_match "(T8c: was \"the verb's own busy suite does not refuse its own land\") the verb's own session's floor in the wave checkout holds its own landing (wave-28 T3: HELD)" \
  "*HELD wt/20-T2 — pid=*script=${LWAVE}/tests/run.sh*" "$LOUT2"
expect_eq   "that refusal exits 2" "2" "$LRC2"
expect_eq   "no ref moved" "$LREFS2" "$(git -C "$LR" for-each-ref --format='%(refname) %(objectname)')"
expect_true "the tree survives" test -d "$LTREE2"
ld1_stop
LOUT2B="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$LTREE2" --by-hand --reason r 2>/dev/null )"; LRC2B=$?
expect_match "the same land goes through once the floor has finished (the arm discriminates)" \
  "spawn-worktree: LANDED branch=wt/20-T2 onto=wave/20-demo *" "$LOUT2B"
expect_eq   "it exits 0" "0" "$LRC2B"

# A suite in the main checkout, which is not where the working branch is checked out, holds nothing.
LTREE3_OUT="$(spawn_out "$LR" create "$(sha_of "$LR" wave/20-demo)" wt/20-T3)"
LTREE3="$(printf '%s\n' "$LTREE3_OUT" | tr ' ' '\n' | sed -n 's/^path=//p')"
echo work3 > "$LTREE3/t3.txt"
git -C "$LTREE3" add t3.txt
git -C "$LTREE3" commit --quiet -m "T3 work"
printf '{"pid":%s,"sessionId":"%s","cwd":"%s","status":"busy","name":"peer"}\n' \
  "$$" "verb-peer-session" "$LR" > "$LD1/sessions/$$.json"
LRREAL="$(cd "$LR" && pwd -P)"
expect_true "a stand-in runner started (cwd the main checkout)" ld1_start "$LR" "$LD1ELSE/tests/run.sh"
LOUT3="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$LTREE3" --by-hand --reason r 2>/dev/null )"; LRC3=$?
expect_match "(wave-28 T3: was \"a suite in this root refuses, from any session\") a suite in the main checkout, where the branch is not, holds nothing: it lands" \
  "spawn-worktree: LANDED branch=wt/20-T3 onto=wave/20-demo *" "$LOUT3"
expect_eq   "it exits 0" "0" "$LRC3"
ld1_stop
LTREE3_OUT="$(spawn_out "$LR" create "$(sha_of "$LR" wave/20-demo)" wt/20-T4)"
LTREE3="$(printf '%s\n' "$LTREE3_OUT" | tr ' ' '\n' | sed -n 's/^path=//p')"
echo work4 > "$LTREE3/t4.txt"
git -C "$LTREE3" add t4.txt
git -C "$LTREE3" commit --quiet -m "T4 work"

# The only runner is in ANOTHER repository, the lander's own session busy at the root: it lands.
printf '{"pid":%s,"sessionId":"%s","cwd":"%s","status":"busy","name":"self"}\n' \
  "$$" "$LSID" "$LR" > "$LD1/sessions/$$.json"
expect_true "a stand-in runner started (relative, in another repository)" \
  ld1_start "$LD1OTHER" "tests/run.sh"
LOUT4="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$LTREE3" --by-hand --reason r 2>/dev/null )"; LRC4=$?
expect_match "a runner in another repository does not refuse the verb's land (T12 F3)" \
  "spawn-worktree: LANDED branch=wt/20-T4 onto=wave/20-demo *" "$LOUT4"
expect_eq   "it exits 0" "0" "$LRC4"
ld1_stop
unset BIONIC_CLAUDE_HOME


section "§WS: a named create records whose tree it is (wave-25 T1, REQ-2, AC-2.1 hermetic, D3)"
# `create … --for <name>` appends one `workspace/v1` line to `<main-root>/.bionic/tmp/workspaces-<sid>.state` after the tree is
# verified; without it nothing is appended. The readers (`workspace_for_name`, `workspaces_of_session`) answer from that file
# alone, so an unrecorded tree has no name whatever `.worktrees/` holds. The session is the one `land` reads, set per call.
# Planted defects: `create` records nothing, or the reader falls back to the naming pattern (the `.worktrees/25-t2` row: that
# tree exists, unrecorded, at the path `worktree_for_row` spells for `W-25-T2`).

WSLIB="${REPO}/payload/scripts/lib/worktree.sh"
ws_read() {
  ( . "$WSLIB" 2>/dev/null || exit 9; "$@"; echo "rc=$?" )
}
ws_create() {
  local sid="$1" cwd="$2"; shift 2
  if [ "$sid" = "-" ]; then
    ( cd "$cwd" && env -u CLAUDE_CODE_SESSION_ID bash "$SPAWN" create "$@" 2>/dev/null; echo "rc=$?" )
  else
    ( cd "$cwd" && CLAUDE_CODE_SESSION_ID="$sid" bash "$SPAWN" create "$@" 2>/dev/null; echo "rc=$?" )
  fi
}
ws_path() { printf '%s\n' "$1" | tr ' ' '\n' | sed -n 's/^path=//p'; }

WR="$(new_repo "$TMP/ws")"
WSID="ws-session-01"
WBASE="$(sha_of "$WR")"
WSF="${WR}/.bionic/tmp/workspaces-${WSID}.state"
mkdir -p "$WR/.bionic/docs/plans/epic-x" "$WR/.bionic/tmp"
WPLAN="$WR/.bionic/docs/plans/epic-x/wave-x.plan.md"
printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/25-demo\n---\n# plan\n' > "$WPLAN"
WRLOG="$(run_log "$WPLAN")"; mkdir -p "${WRLOG%/*}"; printf 'run/v1|ev=step|n=4|at=2026-10-03T00:00:00Z\n' > "$WRLOG"
printf 'plan=%s\nengaged_at=2026-10-03T00:00:00Z\n' "$WPLAN" > "$WR/.bionic/tmp/engaged-${WSID}.state"

WOUT="$(ws_create "$WSID" "$WR" "$WBASE" wt/25-T1 --for w25-T1)"
W1="$(ws_path "$WOUT")"
expect_eq "a named create exits 0" "rc=0" "$(printf '%s\n' "$WOUT" | tail -n1)"
expect_eq "the OK line names the tree (the extractor reads real output)" "${WR}/.worktrees/25-T1" "$W1"
expect_eq "the attestation is an unnamed create's shape and the row the name is for, none here" \
  "spawn-worktree: OK path=${WR}/.worktrees/25-T1 branch=wt/25-T1 head=${WBASE} base=${WBASE} alias=${WR}/.bionic row=none" \
  "$(printf '%s\n' "$WOUT" | sed -n 1p)"
expect_eq "the attestation is the ONLY stdout line" "2" "$(printf '%s\n' "$WOUT" | grep -c '')"
WLINE="$(sed -n 1p "$WSF" 2>/dev/null)"
expect_match "the line carries all eight fields, in the interface's order" \
  "workspace/v1|session=${WSID}|name=w25-T1|path=${W1}|branch=wt/25-T1|base=${WBASE}|plan=${WPLAN}|at=*" "$WLINE"
expect_regex "at= is an ISO-UTC stamp and closes the line" \
  '\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$WLINE"

WOUT2="$(ws_create "$WSID" "$WR" "$WBASE" wt/25-t2)"
expect_eq "an unnamed create exits 0" "rc=0" "$(printf '%s\n' "$WOUT2" | tail -n1)"
expect_eq "an unnamed create's tree exists (it ran)" "${WR}/.worktrees/25-t2" "$(ws_path "$WOUT2")"
expect_eq "…and writes no other workspace file" "1" \
  "$(ls "$WR/.bionic/tmp" | grep -c '^workspaces-')"

expect_eq "workspace_for_name returns the tree recorded for the name" \
  "$(printf '%s\nrc=0' "$W1")" "$(ws_read workspace_for_name "$WR" "$WSID" w25-T1)"
expect_eq "another name has no tree: empty, rc 1" \
  "rc=1" "$(ws_read workspace_for_name "$WR" "$WSID" w25-T9)"
expect_eq "an unrecorded name whose tree exists by the naming pattern still has none (no fallback)" \
  "rc=1" "$(ws_read workspace_for_name "$WR" "$WSID" w25-T2)"
expect_eq "…nor under its roster spelling" \
  "rc=1" "$(ws_read workspace_for_name "$WR" "$WSID" W-25-T2)"
expect_eq "the same name under another session has no tree" \
  "rc=1" "$(ws_read workspace_for_name "$WR" ws-session-other w25-T1)"

WOUT3="$(ws_create "$WSID" "$WR" "$WBASE" wt/25-T1-retry --for w25-T1)"
W3="$(ws_path "$WOUT3")"
expect_eq "the second named create exits 0" "rc=0" "$(printf '%s\n' "$WOUT3" | tail -n1)"
expect_eq "workspace_for_name returns the LATER tree" \
  "$(printf '%s\nrc=0' "$W3")" "$(ws_read workspace_for_name "$WR" "$WSID" w25-T1)"
expect_eq "workspaces_of_session lists every recorded tree, in order" \
  "$(printf '%s\n%s\nrc=0' "$W1" "$W3")" "$(ws_read workspaces_of_session "$WR" "$WSID")"

WOUT4="$(ws_create "$WSID" "$WR" --for w25-T4 "$WBASE" wt/25-T4 trees)"
expect_eq "--for before the positionals, with a parent dir, exits 0" "rc=0" "$(printf '%s\n' "$WOUT4" | tail -n1)"
expect_eq "the parent positional still places the tree" "${WR}/trees/25-T4" "$(ws_path "$WOUT4")"
expect_eq "and the record names that tree" \
  "$(printf '%s\nrc=0' "${WR}/trees/25-T4")" "$(ws_read workspace_for_name "$WR" "$WSID" w25-T4)"

WSID2="ws-session-unbound"
WOUT5="$(ws_create "$WSID2" "$WR" "$WBASE" wt/25-T5 --for w25-T5)"
expect_eq "a named create in an unbound session exits 0" "rc=0" "$(printf '%s\n' "$WOUT5" | tail -n1)"
expect_match "its line says plan=none" "workspace/v1|session=${WSID2}|name=w25-T5|*|plan=none|at=*" \
  "$(sed -n 1p "${WR}/.bionic/tmp/workspaces-${WSID2}.state" 2>/dev/null)"

WREFS0="$(git -C "$WR" for-each-ref --format='%(refname) %(objectname)')"
WOUT6="$(ws_create - "$WR" "$WBASE" wt/25-T6 --for w25-T6)"
expect_eq "a named create with no session id is refused, naming why" \
  "$(printf 'spawn-worktree: FAIL reason=no-session\nrc=2')" "$WOUT6"
WOUT7="$(ws_create "$WSID" "$WR" "$WBASE" wt/25-T7 --for 'w25|T7')"
expect_eq "a name that would break the line is refused" \
  "$(printf 'spawn-worktree: FAIL reason=invalid-name\nrc=2')" "$WOUT7"
WOUT8="$(ws_create "$WSID" "$WR" "$WBASE" wt/25-T8 --for)"
expect_eq "--for with no name is a usage refusal" \
  "$(printf 'spawn-worktree: FAIL reason=usage\nrc=2')" "$WOUT8"
expect_eq "no refused named create made a branch" "$WREFS0" \
  "$(git -C "$WR" for-each-ref --format='%(refname) %(objectname)')"
expect_true  "(the tree probe sees a recorded tree)" test -d "${WR}/.worktrees/25-T1"
expect_false "…or a tree" test -e "${WR}/.worktrees/25-T6"

# A symlinked workspace file (or `.bionic/tmp`) is refused, never followed, and the tree is not made.
WSID3="ws-session-link"
printf 'outside\n' > "$TMP/ws-outside.state"
ln -s "$TMP/ws-outside.state" "${WR}/.bionic/tmp/workspaces-${WSID3}.state"
WOUT9="$(ws_create "$WSID3" "$WR" "$WBASE" wt/25-T9 --for w25-T9)"
expect_eq "a symlinked workspace file is refused, naming why" \
  "$(printf 'spawn-worktree: FAIL reason=workspace-file-symlinked\nrc=2')" "$WOUT9"
expect_eq "the link's target is not written through" "outside" "$(cat "$TMP/ws-outside.state")"
expect_false "no tree was made" test -e "${WR}/.worktrees/25-T9"
rm -f "${WR}/.bionic/tmp/workspaces-${WSID3}.state"
WOUT10="$(ws_create "$WSID3" "$WR" "$WBASE" wt/25-T9 --for w25-T9)"
expect_eq "the same create goes through once the link is gone (the arm discriminates)" \
  "rc=0" "$(printf '%s\n' "$WOUT10" | tail -n1)"
expect_true "…and makes its tree" test -d "${WR}/.worktrees/25-T9"

WRL="$(new_repo "$TMP/ws-tmplink")"
mkdir -p "$TMP/ws-elsewhere-tmp"
ln -s "$TMP/ws-elsewhere-tmp" "${WRL}/.bionic/tmp"
WOUT11="$(ws_create "$WSID" "$WRL" "$(sha_of "$WRL")" wt/25-T11 --for w25-T11)"
expect_eq "a symlinked .bionic/tmp is refused too" \
  "$(printf 'spawn-worktree: FAIL reason=workspace-file-symlinked\nrc=2')" "$WOUT11"



section "§TREE-RECORD: a named create gives the tree its own record, keyed by its path"
# `create … --for <name>` writes one `tree/v1` line into the tree's own git directory (`bionic-tree`, beside `bionic-agent`): path,
# bound plan, plan row, worker and spawning session. A landing from any later session reads it first (lib/line.sh), through
# `worktree_tree_record`, never off the file.
# fails-when: create writes no record, or one keyed by the session rather than the tree.
TR="$(new_repo "$TMP/tree-record")"
TRSID="tr-session-01"
TRBASE="$(sha_of "$TR")"
mkdir -p "$TR/.bionic/docs/plans/epic-x" "$TR/.bionic/tmp"
TRPLAN="$TR/.bionic/docs/plans/epic-x/wave-x.plan.md"
{ printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/25-demo\n---\n# plan\n\n## Tasks\n\n'
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
  printf '| T%s | 4 | build | row %s | — | 10 | REQ-1 | %s.txt | — |\n' 1 one a 2 two b; } > "$TRPLAN"
TRLOG0="$(printf 'run/v1|ev=%s|at=2026-10-03T00:00:0%sZ\n' 'step|n=4' 1 'dispatch|row=T1|name=w45-T1' 2)"
TRLOG="$(run_log "$TRPLAN")"; mkdir -p "${TRLOG%/*}"; printf '%s\n' "$TRLOG0" > "$TRLOG"
printf 'plan=%s\nengaged_at=2026-10-03T00:00:00Z\n' "$TRPLAN" > "$TR/.bionic/tmp/engaged-${TRSID}.state"
tr_rec() { ( . "$WSLIB" 2>/dev/null || exit 9; worktree_tree_record "$1"; echo "rc=$?" ); }
# A name a row claims is made only with its brief rendered (§TREE below); these two have theirs.
mkdir -p "$TR/.bionic/docs/record/wave-x/briefs"
for TRB in T1 T2; do
  printf '<!-- brief: rendered from row %s for w45-%s; sum %064d; render it again to change it, never edit it -->\n' "$TRB" "$TRB" 0 \
    > "$TR/.bionic/docs/record/wave-x/briefs/w45-$TRB.md"
done

TROUT="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T1 --for w45-T1)"
TR1="$(ws_path "$TROUT")"
expect_eq "(tr0) the named create exits 0 and names its tree" "rc=0|${TR}/.worktrees/45-T1" \
  "$(printf '%s\n' "$TROUT" | tail -n1)|$TR1"
TRL="$(tr_rec "$TR1")"
expect_match "(tr1) the tree's record names its path, the plan, the row the name was dispatched to, the worker and the spawning session" \
  "tree/v1|path=${TR1}|plan=${TRPLAN}|row=T1|worker=w45-T1|spawned-by=${TRSID}|at=*" "$(printf '%s\n' "$TRL" | sed -n 1p)"
expect_eq "(tr1b) …one line, read with rc 0" "rc=0" "$(printf '%s\n' "$TRL" | sed -n 2p)"
expect_regex "(tr1c) …closed by an ISO-UTC stamp" '\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' \
  "$(printf '%s\n' "$TRL" | sed -n 1p)"

TROUT2="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T2 --for w45-T2)"
expect_match "(tr2) a name no row was dispatched to is recorded row=-" \
  "tree/v1|path=$(ws_path "$TROUT2")|plan=${TRPLAN}|row=-|worker=w45-T2|spawned-by=${TRSID}|at=*" \
  "$(tr_rec "$(ws_path "$TROUT2")" | sed -n 1p)"
TROUT3="$(ws_create tr-session-unbound "$TR" "$TRBASE" wt/45-T3 --for w45-T3)"
expect_match "(tr3) an unbound session's tree is recorded plan=none row=-" \
  "tree/v1|path=$(ws_path "$TROUT3")|plan=none|row=-|worker=w45-T3|spawned-by=tr-session-unbound|at=*" \
  "$(tr_rec "$(ws_path "$TROUT3")" | sed -n 1p)"

TROUT4="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T4)"
expect_eq "(tr4) an unnamed create's tree has no record: nothing, rc 1" "rc=1" "$(tr_rec "$(ws_path "$TROUT4")")"
cp "$(git -C "$TR1" rev-parse --absolute-git-dir)/bionic-tree" "$(git -C "$(ws_path "$TROUT4")" rev-parse --absolute-git-dir)/bionic-tree" 2>/dev/null
expect_eq "(tr5) a record naming another tree's path is no record of this one" "rc=1" "$(tr_rec "$(ws_path "$TROUT4")")"

section "§TREE: a tree made for a row is one event in its run's log, and the plan is not written"
# The row is the one the name's brief was rendered from (`<record>/briefs/<name>.md`); a name a row claims with no brief is refused
# with nothing made.
# fails-when: create writes a cell, the event is missing, doubled or misses a field, or a claimed row's tree goes unrecorded.
TRREC="$TR/.bionic/docs/record/wave-x"; printf '%s\n' "$TRLOG0" > "$TRLOG"; seal_fixture "$TRPLAN" "$TRLOG"
printf '<!-- brief: rendered from row T2 for w45-T6; sum %064d; render it again to change it, never edit it -->\nRow: T2\n' 0 \
  > "$TRREC/briefs/w45-T6.md"
TRSUM="$(cksum < "$TRPLAN")"
TROUT6="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T6 --for w45-T6)"
expect_eq "(tv0) the create for a briefed name exits 0" "rc=0" "$(printf '%s\n' "$TROUT6" | tail -n1)"
tr_trees() { grep '^run/v1|ev=tree|' "$TRLOG" 2>/dev/null | log_untag; }
expect_match "(tv1) one tree event: the brief's row, the tree from the root, its branch and base, the name" \
  "run/v1|ev=tree|row=T2|path=.worktrees/45-T6|branch=wt/45-T6|base=${TRBASE}|by=w45-T6|at=*" "$(tr_trees)"
expect_eq "(tv2) …and only one" "1" "$(tr_trees | grep -c .)"
expect_eq "(tv3) the plan's bytes are unchanged" "$TRSUM" "$(cksum < "$TRPLAN")"
TROUT7="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T7 --for w45-T7)"
expect_eq "(tv4) a name no row claims makes its tree, says row=none and appends nothing beside the one event" "row=none|1|0" \
  "$(printf '%s\n' "$TROUT7" | sed -n 1p | grep -o 'row=[^ ]*$')|$(tr_trees | grep -c .)|$(tr_trees | grep -c 'by=w45-T7')"
expect_eq "(tv5) the briefed create says its row" "row=T2" "$(printf '%s\n' "$TROUT6" | sed -n 1p | grep -o 'row=[^ ]*$')"
TROUT8="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T1-r2 --for w45-T1-r2)"
expect_contains "(tv6) a name a row claims with no brief is refused, naming the fix" \
  "FAIL reason=brief-unrendered row=T1 name=w45-T1-r2 — render the brief first" "$TROUT8"
expect_eq "(tv7) …and nothing is made: no tree, no branch, no event" "0|0|1" \
  "$([ -e "$TR/.worktrees/45-T1-r2" ] && echo 1 || echo 0)|$(git -C "$TR" branch --list wt/45-T1-r2 | grep -c .)|$(tr_trees | grep -c .)"
tr_status() { bash "$REPO/payload/scripts/reader.sh" "$TRPLAN" status "$1" | grep '^tree='; }
expect_eq "(tv8) before the removal the reader answers T2's tree" "tree=.worktrees/45-T6" "$(tr_status T2)"
expect_match "(tv9) remove writes T2's tree event with an empty path" "spawn-worktree: REMOVED *|run/v1|ev=tree|row=T2|path=|branch=wt/45-T6|base=|by=w45-T6|why=removed|at=*" \
  "$( cd "$TR" && env -u CLAUDE_CODE_SESSION_ID bash "$SPAWN" remove "$(ws_path "$TROUT6")" 2>/dev/null )|$(tr_trees | tail -n1)"
expect_eq "(tv10) …and the reader answers no tree for the row" "" "$(tr_status T2)"
printf '<!-- brief: rendered from row T1 for w45-T9; sum %064d; render it again to change it, never edit it -->\nRow: T1\n' 0 > "$TRREC/briefs/w45-T9.md"
TRT9="$(ws_path "$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T9 --for w45-T9)")"; TRS9="$(tr_status T1)"
( . "$WSLIB" && worktree_remove_landed "$TR" "$TRT9" "$TRBASE" )
expect_eq "(tv11) the stop's removal takes T1's tree from the reader too" "tree=.worktrees/45-T9|" "$TRS9|$(tr_status T1)"

section "§REFUSALS: a tree is refused for an integrate row, naming the kind; nothing is made"
# fails-when: create makes a tree, a branch or a tree event for a brief whose row is the integrate row.
printf '| T3 | 8 | integrate | merge | — | 10 | REQ-1 | — | — |\n' >> "$TRPLAN"
printf '<!-- brief: rendered from row T3 for w45-T8; sum %064d; render it again to change it, never edit it -->\nRow: T3\n' 0 > "$TRREC/briefs/w45-T8.md"
TRN="$(tr_trees | grep -c .)"; TROUT9="$(ws_create "$TRSID" "$TR" "$TRBASE" wt/45-T8 --for w45-T8)"
expect_contains "(rf1) the integrate row's tree is refused, naming the kind and the row's route" \
  "FAIL reason=integrate-row row=T3 kind=integrate name=w45-T8 — " "$TROUT9"
expect_eq "(rf2) …exit 2, and no tree, no branch, no event" "rc=2|0|0|$TRN" "$(printf '%s\n' "$TROUT9" | tail -n1)|$([ -e "$TR/.worktrees/45-T8" ] && echo 1 || echo 0)|$(git -C "$TR" branch --list wt/45-T8 | grep -c .)|$(tr_trees | grep -c .)"



section "§ONEHOME: a row adding a load-once guard, a lookup or a field reader is returned LINT ONEHOME, naming the line and the home"
# fails-when: the landing's lint reads no refusing count of the copy check, so the row lands. The wave holds the project's lint and check.
mkdir -p "$LWAVE/tests/lib" "$LWAVE/payload" && cp "$REPO/tests/lib/lint.sh" "$REPO/tests/lib/identity.sh" "$LWAVE/tests/lib/" && cp -R "$REPO/payload/scripts" "$LWAVE/payload/"
git -C "$LWAVE" add tests/lib payload && git -C "$LWAVE" commit -qm lint
OHT="$(spawn_out "$LR" create "$(sha_of "$LR" wave/20-demo)" wt/20-T5 | tr ' ' '\n' | sed -n 's/^path=//p')"
printf '%s\n' '[ -n "${_F:-}" ] || . "$d/f.sh"' 'g() { git rev-parse --git-common-dir; }' "v() { awk '{ for (i = 2; i <= NF; i++) if (index(\$i, k \"=\") == 1) print }'; }" 'git rev-parse --git-dir >/dev/null' > "$OHT/payload/scripts/p.sh"
git -C "$OHT" add -A && git -C "$OHT" commit -qm copies
OHO="$( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$OHT" --by-hand --reason r 2>&1 )"; OHC=$?
expect_eq "(oh1) the row is refused, each copy named by its line and its home" \
  "2||p.sh:1 loader.sh)|p.sh:2 root.sh)|p.sh:3 fields.sh)|p.sh:4 root.sh)" "$OHC|$(printf '%s\n' "$OHO" | awk '$1 == "LINT" && $3 == "ONEHOME" { sub(/.*\//, "", $4); sub(/.*\//, "", $NF); printf "|%s %s", $4, $NF }')"

section "§IDENTITY: a test giving git an identity, or spelling the declared one, is returned LINT IDENTITY"
# fails-when: lint.sh passes a guarded write (id1), a --local write, a -c or an export (id2), a marked case without :? (id3), the
# declared name or address spelt again (id5); or refuses a read, a marked case or the home (id4, id6).
IDR="$TMP/identity-lint"; mkdir -p "$IDR/tests/lib"; cp "$REPO/tests/RUBRIC.md" "$IDR/tests/"; cp "$REPO/tests/lib/identity.sh" "$IDR/tests/lib/"
printf 'git -C "${R:?}" config %s x\n' user.name > "$IDR/tests/bad.test.sh"
printf 'git -C "$R" config --local %s x@y.z\ngit -c %s=x commit -q\nexport %s=x\n' user.email user.name GIT_AUTHOR_NAME > "$IDR/tests/bad-mail.test.sh"
printf 'git -C "$R" config %s x  # fails-when: the config is the subject\n' user.name > "$IDR/tests/bad-mark.test.sh"
printf 'git -C "${R:?}" config %s x  # fails-when: the config is the subject\n' user.name > "$IDR/tests/marked.test.sh"
printf 'n="$(git -C "$R" config %s)"; git config --get %s 2>/dev/null\n' user.name user.email > "$IDR/tests/read.test.sh"
printf 'echo %s\n' "$GIT_AUTHOR_NAME" > "$IDR/tests/name.test.sh"; printf 'e=%s\n' "$GIT_AUTHOR_EMAIL" > "$IDR/tests/mail.test.sh"
idl() { bash "$REPO/tests/lib/lint.sh" "$IDR" "$@" 2>&1; echo "rc=$?"; }
expect_regex "(id0) the fixtures hold the shapes they name" '^git -C "\$\{R:\?\}" config user[.]name x  # fails-when:' "$(cat "$IDR/tests/marked.test.sh")"
IDO="$(idl tests/bad.test.sh)"
expect_eq "(id1) a write through a guarded path is refused by name, exit 1" "1|IDENTITY tests/bad.test.sh:1" \
  "$(printf '%s\n' "$IDO" | sed -n 's/^rc=//p')|$(printf '%s\n' "$IDO" | awk '$1 == "IDENTITY" { print $1 " " $2 }')"
expect_eq "(id2) …a --local write, a -c and an export too" "1 2 3 " \
  "$(idl tests/bad-mail.test.sh | awk '$1 == "IDENTITY" { sub(/.*:/, "", $2); printf "%s ", $2 }')"
expect_contains "(id3) …and a marked case without :?" "IDENTITY tests/bad-mark.test.sh:1" "$(idl tests/bad-mark.test.sh)"
expect_eq "(id4) a marked case through :? and a read pass, exit 0" "rc=0" "$(idl tests/marked.test.sh tests/read.test.sh)"
expect_eq "(id5) the declared name and address spelt are refused" "IDENTITY tests/mail.test.sh:1|IDENTITY tests/name.test.sh:1|rc=1" \
  "$(idl tests/name.test.sh tests/mail.test.sh | awk '$1 == "IDENTITY" { printf "%s %s|", $1, $2 } /^rc=/')"
expect_eq "(id6) …and their one home passes" "rc=0" "$(idl tests/lib/identity.sh)"

section "§CLOCK: a fixed pause and a poll's timeout as its answer are refused"
# fails-when: a pause is seen only at a line's start (c1), a loop, holder or quoted text is read as one (c2, c3), clause 2 is dropped (c4), a bare marker passes (c5), a suite at the head keeps a clock wait nothing names (c6).
CKR="$TMP/clock"; mkdir -p "$CKR/tests/lib"
ck() { printf '%s\n' "$1" > "$CKR/tests/lib/c.sh"; bash "$REPO/tests/lib/lint.sh" "$CKR" tests/lib/c.sh | awk '$1 == "CLOCK" { sub(/.*:/, "", $2); printf "%s ", $2 }'; }
expect_eq "(c1) a pause is refused anywhere on a line, and in a for" "1 2 3 " \
  "$(ck 'sleep 1
touch f; ( sleep 4; ws_wait ) &
for i in 1 2; do sleep 0.5; done')"
expect_eq "(c2) a loop, quoted text and a heredoc pass" "6 " \
  "$(ck 'until [ -s f ]; do sleep 0.1; done
printf "%s\n" "sleep 1" > prog
cat > prog <<EOF
sleep 1
EOF
sleep 2')"
expect_eq "(c3) a holder passes" "3 " \
  "$(ck 'sleep 30 &
( while :; do sleep 1; done ) &
sleep 29')"
expect_eq "(c4) a negated poll and a printed timeout are refused" "1 3 4 " \
  "$(ck 'g() { while kill -0 "$1"; do sleep 0.1; done; kill -0 "$1" && echo up; }
u() { until "$@"; do sleep 0.1; done; }
! wait_for 5 [ -s f ]
expect_false "l" u 2 test -e f
u 2 test -e f')"
expect_eq "(c5) a marker with a reason passes, a bare one not" "3 4 " \
  "$(ck 'sleep 1 # clock-wait: the bound is the subject
! wait_for 2 true # clock-wait: still up
sleep 2 # clock-wait:
! wait_for 2 true # clock-wait:')"

# (c6) the rule over every suite at the tree's head: tests/*.sh as git lists them, run through the same lint the cases above prove.
CK_FILES="$(cd "$REPO" && git ls-files 'tests/*.sh')"
CK_OUT="$(printf '%s\n' "$CK_FILES" | bash "$REPO/tests/lib/lint.sh" "$REPO" 2>&1)"; CK_RC=$?
expect_eq "(c6-pre) the lint read the suites (this one and a shared setup among them) and ran: no exit 2" "yes 1or0" \
  "$(printf '%s\n' "$CK_FILES" | awk '$0 == "tests/spawn-worktree.test.sh" { a = 1 } $0 == "tests/session-poker.prelude.sh" { b = 1 } END { printf "%s ", (a && b) ? "yes" : "no" }')$([ "$CK_RC" -le 1 ] && echo 1or0)"
expect_eq "(c6) no suite at the head waits on a clock: no CLOCK line over the whole tree" "" \
  "$(printf '%s\n' "$CK_OUT" | awk '$1 == "CLOCK"')"

section "§COMMENT: a code file whose comments grew past a third of its code and past its base's share is refused"
# fails-when: a file whose comments grew past both bars passes (cm1), a file that lost code and kept its comments is
# refused for the share that rose with it (cm2), or one that lost code and gained a comment passes (cm3).
# cm_lint <code lines> <comment lines> [<lint>] -> the lint's COMMENT lines over lib/x.sh, merged onto a base of 10 code
# lines and 4 comment lines, each code line 13 characters and each comment 11: the base is 44/130, already over a third.
cm_lint() {
  local r="$TMP/comment-$1-$2" i
  rm -rf "$r"; mkdir -p "$r/payload/scripts" && cp -R "$REPO/payload/scripts/lib" "$r/payload/scripts/" && git -C "$r" init -q -b main || return 1
  cm_x() { for ((i = 1; i <= $1; i++)); do printf 'v%d=aaaaaaaaa%d\n' "$((i % 10))" "$((i % 10))"; done; for ((i = 1; i <= $2; i++)); do printf '# bbbbbbbbbb\n'; done; }
  cm_x 10 4 > "$r/payload/scripts/lib/x.sh"; git -C "$r" add -A && git -C "$r" commit -qm base && git -C "$r" checkout -qb row || return 1
  cm_x "$1" "$2" > "$r/payload/scripts/lib/x.sh"; git -C "$r" commit -qam row && git -C "$r" checkout -q main && git -C "$r" merge -q --no-ff -m land row || return 1
  printf '%s\n' payload/scripts/lib/x.sh | bash "${3:-$REPO/tests/lib/lint.sh}" "$r" 2>&1 | awk '$1 == "COMMENT" { print $1, $2, $3 }'
}
expect_eq "(cm1) comments grown past a third and past the base's share are refused, by file and count" \
  "COMMENT payload/scripts/lib/x.sh 66/130" "$(cm_lint 10 6)"
expect_eq "(cm2) code removed with the comments left as they were is not refused, though its share rose past the base's" "" "$(cm_lint 5 4)"
expect_eq "(cm3) code removed and a comment added is refused" "COMMENT payload/scripts/lib/x.sh 55/65" "$(cm_lint 5 5)"
cp -R "$REPO/tests/lib" "$TMP/lint-cm"
anchor file tests/lib/lint.sh '[ "$m" -gt "$m0" ] && [ $((m' '[ $((m' "$TMP/lint-cm/lint.sh"
expect_eq "(cm2m) MUTANT the count of comments not asked: the same world is refused for its share" \
  "COMMENT payload/scripts/lib/x.sh 44/65" "$(bash -n "$TMP/lint-cm/lint.sh" && cm_lint 5 4 "$TMP/lint-cm/lint.sh")"

section "§CUT: a row removing a test section lands only on its line in the cuts record, and record-check holds that record's form"
# fails-when: a row removing a section with no line lands (cu1); a line whose caught-by section the candidate lacks (cu2), whose
# red log holds no failing line under that section (cu3) or does not exist (cu4) lands; a whole line is refused (cu5); a
# gone-with naming code the candidate holds (cu6) or the base never held (cu6b) lands; a section moved to another suite or
# rewritten in place is refused (cu7); a title holding a backslash is misread, so its line is missed (cu7b);
# record-check refuses the three forms beside prose (rk1), passes a malformed line (rk2), a gone-with function off its name (rk4)
# or a line naming a suite in no form (rk2b), or a rewrite whose red log never failed under it (rk3).
CUD="$(run_address "$LPLAN")"; CUD="${CUD%/*}"; CUREL="${CUD#"$LR/.bionic/docs/"}"; CUREC="$CUD/cuts.md"
mkdir -p "$LWAVE/src" "$CUD" && cp "$REPO/tests/RUBRIC.md" "$LWAVE/tests/"
printf '#!/bin/bash\nsection "A1 — one"\nok a1\nsection "A2 — two"\nok a2\nsection "A3 — three"\nok a3\n' > "$LWAVE/tests/a.test.sh"
printf '#!/bin/bash\nsection "B1 — one"\nok b1\n' > "$LWAVE/tests/b.test.sh"
printf '%s\n' '#!/bin/bash' 'section "C1 — carries \` · tick\`"' 'ok c1' > "$LWAVE/tests/c.test.sh"
printf 'old_fn() { :; }\nkeep_fn() { :; }\n' > "$LWAVE/src/gone.sh"
git -C "$LWAVE" add -A && git -C "$LWAVE" commit -qm sections
printf '\n── A2 — two\nPASS: a2\n── A3 — three\nFAIL: a3\n' > "$CUD/cut-green.log"
printf '\n── A1 — one\nPASS: a1\n── A2 — two\nPASS: a2 first\nFAIL: a2 the plant\n── A3 — three\nPASS: a3\n' > "$CUD/cut-red.log"
cu_tree() { spawn_out "$LR" create "$(sha_of "$LR" wave/20-demo)" "$1" | tr ' ' '\n' | sed -n 's/^path=//p'; }
cu_land() { ( cd "$LR" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" land "$1" --by-hand --reason r 2>&1 ); echo "rc=$?"; }
cu_hits() { printf '%s\n' "$1" | awk '$1 == "LINT" && $3 == "CUT" { sub(/^LINT [^ ]+ CUT /, ""); print }'; }
cu_line() { printf '%s\n' "# cuts" "" "Prose a row wrote before the form is read by nobody." "$@" > "$CUREC"; }
CUW0="$(sha_of "$LR" wave/20-demo)"
CUT1="$(cu_tree wt/20-T6)"
printf '#!/bin/bash\nsection "A2 — two"\nok a2\nsection "A3 — three"\nok a3\n' > "$CUT1/tests/a.test.sh"
git -C "$CUT1" commit -qam "drop A1"
rm -f "$CUREC"; CUO="$(cu_land "$CUT1")"
expect_eq "(cu1) AC-7.1 a row removing a section with no cuts record is refused, the section named on a LINT CUT line" \
  "rc=2|tests/a.test.sh § A1 — one" "$(printf '%s\n' "$CUO" | tail -n1)|$(cu_hits "$CUO" | sed 's/ — no cut: line.*//')"
expect_eq "(cu1) …and the working branch did not move" "$CUW0" "$(sha_of "$LR" wave/20-demo)"
cu_line "cut: tests/a.test.sh § A1 — one · fault: the arm off · caught-by: tests/a.test.sh § A9 — nine · red: $CUREL/cut-red.log"
CUO="$(cu_land "$CUT1")"
expect_eq "(cu2) AC-7.1 a line naming a caught-by section the candidate lacks is refused, naming it" \
  "rc=2|tests/a.test.sh § A1 — one — its caught-by section tests/a.test.sh § A9 — nine is not in the candidate" \
  "$(printf '%s\n' "$CUO" | tail -n1)|$(cu_hits "$CUO")"
cu_line "cut: tests/a.test.sh § A1 — one · fault: the arm off · caught-by: tests/a.test.sh § A2 — two · red: $CUREL/cut-green.log"
CUO="$(cu_land "$CUT1")"
expect_eq "(cu3) …a red log holding no FAIL: line under the caught-by section is refused, naming the log" \
  "rc=2|tests/a.test.sh § A1 — one — its red log $CUREL/cut-green.log holds no FAIL: line under ── A2 — two" \
  "$(printf '%s\n' "$CUO" | tail -n1)|$(cu_hits "$CUO")"
cu_line "cut: tests/a.test.sh § A1 — one · fault: the arm off · caught-by: tests/a.test.sh § A2 — two · red: $CUREL/cut-none.log"
CUO="$(cu_land "$CUT1")"
expect_eq "(cu4) …and a red log that does not exist" \
  "rc=2|tests/a.test.sh § A1 — one — its red log $CUREL/cut-none.log does not exist" "$(printf '%s\n' "$CUO" | tail -n1)|$(cu_hits "$CUO")"
cu_line "- tests/a.test.sh §A1 · deleted · an older row's prose" \
  "cut: tests/a.test.sh § A1 — one · fault: the arm off · caught-by: tests/a.test.sh § A2 — two · red: $CUREL/cut-red.log"
CUO="$(cu_land "$CUT1")"
expect_eq "(cu5) AC-7.1 a line naming a remaining section and its red log lands, and the section is gone from the branch" \
  "rc=0|1|0" "$(printf '%s\n' "$CUO" | tail -n1)|$(printf '%s\n' "$CUO" | grep -c '^spawn-worktree: LANDED')|$(git -C "$LR" show wave/20-demo:tests/a.test.sh | grep -c 'A1 — one')"
CUT2="$(cu_tree wt/20-T7)"
printf '#!/bin/bash\nsection "A2 — two"\nok a2\nok a2 again\n' > "$CUT2/tests/a.test.sh"
printf '#!/bin/bash\nsection "A3 — three"\nok a3\n' > "$CUT2/tests/b.test.sh"
printf 'keep_fn() { :; }\n' > "$CUT2/src/gone.sh"
git -C "$CUT2" commit -qam "drop B1 with old_fn; move A3; rewrite A2"
cu_line "cut: tests/b.test.sh § B1 — one · gone-with: src/gone.sh:keep_fn"
CUO="$(cu_land "$CUT2")"
expect_eq "(cu6) a gone-with naming code the candidate still defines is refused; the moved and the rewritten sections owe no line" \
  "rc=2|tests/b.test.sh § B1 — one — its gone-with code src/gone.sh:keep_fn stands in the candidate" "$(printf '%s\n' "$CUO" | tail -n1)|$(cu_hits "$CUO")"
cu_line "cut: tests/b.test.sh § B1 — one · gone-with: src/never.sh"
CUO="$(cu_land "$CUT2")"
expect_eq "(cu6b) …and one naming code the base never held" \
  "rc=2|tests/b.test.sh § B1 — one — its gone-with code src/never.sh is not in the base, so the change deleted no such code" \
  "$(printf '%s\n' "$CUO" | tail -n1)|$(cu_hits "$CUO")"
cu_line "cut: tests/b.test.sh § B1 — one · gone-with: src/gone.sh:old_fn"
CUO="$(cu_land "$CUT2")"
expect_eq "(cu7) the line naming the deleted function lands the row" "rc=0|1" \
  "$(printf '%s\n' "$CUO" | tail -n1)|$(printf '%s\n' "$CUO" | grep -c '^spawn-worktree: LANDED')"
CUT3="$(cu_tree wt/20-T8)"
printf '#!/bin/bash\n' > "$CUT3/tests/c.test.sh"; printf ':\n' > "$CUT3/src/gone.sh"
git -C "$CUT3" commit -qam "drop C1 with keep_fn"
cu_line 'cut: tests/c.test.sh § C1 — carries \` · tick\` · gone-with: src/gone.sh:keep_fn'
CUO="$(cu_land "$CUT3")"
expect_eq "(cu7b) a title holding a backslash is read as the source has it: its line lands the row" "rc=0|1|" \
  "$(printf '%s\n' "$CUO" | tail -n1)|$(printf '%s\n' "$CUO" | grep -c '^spawn-worktree: LANDED')|$(cu_hits "$CUO")"
# The form check, run from the checkout whose docs root the relative logs are read under.
rk_cut() { printf '%s\n' "# cuts" "" "One line per test section a row deleted or rewrote." "$@" > "$TMP/rk-$RKN/cuts.md"; }
rk_run() { ( cd "$LR" && bash "$REPO/hooks/session-poker.sh" record-check "$TMP/rk-$RKN/cuts.md" 2>&1 ); echo "rc=$?"; }
RKN=1; mkdir -p "$TMP/rk-1" "$TMP/rk-2" "$TMP/rk-3"
rk_cut "cut: tests/a.test.sh § A1 — one · fault: the arm off · caught-by: tests/a.test.sh § A2 — two · red: $CUREL/cut-red.log" \
  "cut: tests/b.test.sh § B1 — one · gone-with: src/gone.sh:old_fn" \
  "rewrite: tests/a.test.sh § A3 — three · fault: the arm off · red: $CUD/cut-green.log"
RKO="$(rk_run)"
expect_eq "(rk1) record-check holds the three forms beside prose: exit 0, naming the cuts record" "rc=0|1" \
  "$(printf '%s\n' "$RKO" | tail -n1)|$(printf '%s\n' "$RKO" | grep -c 'the cuts record, form held')"
RKN=2; rk_cut "cut: tests/a.test.sh § A1 — one · fault: the arm off · red: $CUREL/cut-red.log"
RKO="$(rk_run)"
expect_eq "(rk2) a cut naming a fault and no caught-by section is refused by its line" "rc=1|1" \
  "$(printf '%s\n' "$RKO" | tail -n1)|$(printf '%s\n' "$RKO" | grep -c 'line 4: a cut naming a fault names its caught-by section')"
RKN=4; mkdir -p "$TMP/rk-4"; rk_cut "- tests/a.test.sh §A1 · deleted · a line in no form"
RKO="$(rk_run)"
expect_eq "(rk2b) …and so is a line naming a suite in no form" "rc=1|1" \
  "$(printf '%s\n' "$RKO" | tail -n1)|$(printf '%s\n' "$RKO" | grep -c 'line 4: a line naming a suite opens cut: or rewrite:')"
RKN=3; rk_cut "rewrite: tests/a.test.sh § A2 — two · fault: the arm off · red: $CUD/cut-green.log"
RKO="$(rk_run)"
expect_eq "(rk3) AC-7.2 a rewrite whose red log holds no failing line under the rewritten section is refused, naming the log" "rc=1|1" \
  "$(printf '%s\n' "$RKO" | tail -n1)|$(printf '%s\n' "$RKO" | grep -c "line 4: its red log $CUD/cut-green.log holds no FAIL: line under ── A2 — two")"
RKN=5; mkdir -p "$TMP/rk-5"; rk_cut "cut: tests/b.test.sh § B1 — one · gone-with: src/gone.sh:my-fn"
RKO="$(rk_run)"
expect_eq "(rk4) a gone-with whose function is not letters, digits and underscores is refused by its line, as the lint refuses it" "rc=1|1" \
  "$(printf '%s\n' "$RKO" | tail -n1)|$(printf '%s\n' "$RKO" | grep -c 'line 4: its gone-with code is <path>\[:<function>\]')"

section "§UNDO: a free row of the worktree script prints its row's undo on stderr, filled with what it read, and none when it refused"
# fails-when: a free row succeeds and prints no way back, prints words other than its row's in the table, or a way back that does
# not work as printed; a refusal prints a way back for an act that never happened.
. "${REPO}/payload/scripts/lib/acts.sh"
ud_say() {  # <row> [<placeholder>=<words>...] -> the line a verb prints: its row's undo, as the table states it
  local r="$1"; shift
  acts_undo "$r" "$@" | sed 's#^#spawn-worktree: undo: #'
}
ud_err() { local cwd="$1"; shift; ( cd "$cwd" && CLAUDE_CODE_SESSION_ID="$LSID" bash "$SPAWN" "$@" 2>&1 >/dev/null ); }
expect_eq "(ud0) the extractor reads real words: each of the five free rows has an undo in the table, none of them a read's dash" "5" \
  "$(for r in create mark remove land ready; do ud_say "spawn-worktree.sh $r" | /usr/bin/grep -c 'undo: .'; done | paste -sd+ - | bc)"
UD_R="$(new_repo "$TMP/undo-r")"; UD_B="$(sha_of "$UD_R")"
UD_WT="${UD_R}/.worktrees/ud-a"
UD_C="$(ud_err "$UD_R" create "$UD_B" ud-a)"
expect_eq "(ud1) a create prints its row's undo with the tree it made, on stderr alone" "$(ud_say "spawn-worktree.sh create" "<tree>=$UD_WT")" "$UD_C"
expect_contains "(ud1b) …the line names the tree and the script's directory" "bash ${SPAWN%/*}/spawn-worktree.sh remove ${UD_WT}" "$UD_C"
expect_eq "(ud1c) …and a create refused for its branch printing none, beside the one that printed" "1|0" \
  "$(printf '%s\n' "$UD_C" | /usr/bin/grep -c '^spawn-worktree: undo: ')|$(ud_err "$UD_R" create "$UD_B" ud-a | /usr/bin/grep -c 'undo:')"
UD_RUN="$(printf '%s\n' "$UD_C" | sed 's/^spawn-worktree: undo: //')"
( cd "$UD_R" && eval "$UD_RUN" ) >/dev/null 2>&1
expect_eq "(ud1d) …and running it as printed removes the tree and keeps the branch" "no|yes" \
  "$([ -d "$UD_WT" ] && echo yes || echo no)|$(git -C "$UD_R" show-ref --verify --quiet refs/heads/ud-a && echo yes || echo no)"
spawn_out "$UD_R" create "$UD_B" ud-m >/dev/null
UD_MK="$(ud_err "$UD_R" mark "${UD_R}/.worktrees/ud-m" --for ud-w2)"
expect_eq "(ud2) a mark prints its row's undo" "$(ud_say "spawn-worktree.sh mark")" "$UD_MK"
expect_eq "(ud2b) …and a mark refused for the main checkout prints none, beside the one that printed" "1|0" \
  "$(printf '%s\n' "$UD_MK" | /usr/bin/grep -c '^spawn-worktree: undo: ')|$(ud_err "$UD_R" mark "$UD_R" --for ud-w2 | /usr/bin/grep -c 'undo:')"
UD_RM="$(ud_err "$UD_R" remove "${UD_R}/.worktrees/ud-m")"
expect_eq "(ud3) a remove prints its row's undo with the tree and the branch it read" "$(ud_say "spawn-worktree.sh remove" "<tree>=${UD_R}/.worktrees/ud-m" "<branch>=ud-m")" "$UD_RM"
expect_eq "(ud3b) …and a remove refused for a path that is no tree prints none, beside the one that printed" "1|0" \
  "$(printf '%s\n' "$UD_RM" | /usr/bin/grep -c '^spawn-worktree: undo: ')|$(ud_err "$UD_R" remove "${UD_R}/.worktrees/never" | /usr/bin/grep -c 'undo:')"
( cd "$UD_R" && eval "$(printf '%s\n' "$UD_RM" | sed 's/^spawn-worktree: undo: //')" ) >/dev/null 2>&1
expect_eq "(ud3c) …and the printed line, run as printed, puts the tree back on its branch" "ud-m" \
  "$(git -C "${UD_R}/.worktrees/ud-m" rev-parse --abbrev-ref HEAD 2>/dev/null)"
# A tree whose path holds a space: each printed line is quoted for the shell, so it runs as printed.
UD_SPD="${UD_R}/with space"
UD_SC="$(ud_err "$UD_R" create "$UD_B" ud-sp "$UD_SPD")"
UD_SP_MADE="$([ -d "${UD_SPD}/ud-sp" ] && echo yes || echo no)"
( cd "$UD_R" && eval "$(printf '%s\n' "$UD_SC" | sed 's/^spawn-worktree: undo: //')" ) >/dev/null 2>&1
expect_eq "(ud6) a create's printed undo, run as printed, removes a tree whose path holds a space" "yes|no" "$UD_SP_MADE|$([ -d "${UD_SPD}/ud-sp" ] && echo yes || echo no)"
UD_SC2="$(ud_err "$UD_R" create "$UD_B" ud-sp2 "$UD_SPD")"
UD_SR="$(ud_err "$UD_R" remove "${UD_SPD}/ud-sp2")"
( cd "$UD_R" && eval "$(printf '%s\n' "$UD_SR" | sed 's/^spawn-worktree: undo: //')" ) >/dev/null 2>&1
expect_eq "(ud6b) …and a remove's, run as printed, puts that tree back on its branch" "ud-sp2" \
  "$(git -C "${UD_SPD}/ud-sp2" rev-parse --abbrev-ref HEAD 2>/dev/null)"
expect_eq "(ud6c) …each value written for the shell once, in acts_undo" "bash ${SPAWN%/*}/spawn-worktree.sh remove /x\\ \\&\\ y" "$(acts_undo "spawn-worktree.sh create" "<tree>=/x & y")"
expect_eq "(ud2c) a mark's undo is words: no command file and no git in it" "0|1" \
  "$(printf '%s\n' "$UD_MK" | /usr/bin/grep -c 'bash \|git \|spawn-worktree.sh')|$(printf '%s\n' "$UD_MK" | /usr/bin/grep -c '^spawn-worktree: undo: .')"
UD_T="$(spawn_out "$LR" create "$(sha_of "$LR" wave/20-demo)" wt/20-T9 | tr ' ' '\n' | sed -n 's/^path=//p')"
echo undo > "$UD_T/undo.txt"; git -C "$UD_T" add undo.txt; git -C "$UD_T" commit -qm "T9 work"
UD_NOHAND="$(ud_err "$LR" land "$UD_T")"
UD_L="$(ud_err "$LR" land "$UD_T" --by-hand --reason r)"
expect_eq "(ud4) a landing prints its row's undo" "$(ud_say "spawn-worktree.sh land")" "$UD_L"
expect_eq "(ud4b) …the landing itself happened: the work is on the wave branch" "yes" \
  "$(git -C "$LR" show wave/20-demo:undo.txt >/dev/null 2>&1 && echo yes || echo no)"
expect_eq "(ud4c) …and a land refused for want of --by-hand printed none, beside the one that printed" "0|1" \
  "$(printf '%s\n' "$UD_NOHAND" | /usr/bin/grep -c 'undo:')|$(printf '%s\n' "$UD_L" | /usr/bin/grep -c '^spawn-worktree: undo: ')"
# `ready` needs a roster, a bound run and a detached check: a copy of the scripts whose line library answers it as queued stands
# for the line library, so the verb's own part is read alone.
UD_ROOT="$TMP/undo-spy"; rm -rf "$UD_ROOT"; mkdir -p "$UD_ROOT"; cp -R "${SPAWN%/*}" "$UD_ROOT/scripts"
printf '%s\n' 'line_ready() { printf "QUEUED T9 abc123 — the line carries it from here\n"; return 0; }' >> "$UD_ROOT/scripts/lib/line.sh"
UD_RD="$(cd "$UD_R" && CLAUDE_CODE_SESSION_ID="$LSID" BIONIC_PLUGIN_ROOT="$UD_ROOT" bash "$UD_ROOT/scripts/spawn-worktree.sh" ready 2>&1)"
expect_eq "(ud5) a ready prints the line it queued, then its row's undo with the row it queued" \
  "QUEUED T9 abc123 — the line carries it from here|$(BIONIC_PLUGIN_ROOT="$UD_ROOT" ud_say "spawn-worktree.sh ready" "<row>=T9")" \
  "$(printf '%s\n' "$UD_RD" | sed -n 1p)|$(printf '%s\n' "$UD_RD" | sed -n 2p)"
expect_contains "(ud5b) …and the undo is a command of the hooks directory, which the table's row names" "bash ${UD_ROOT}/hooks/session-poker.sh withdraw T9" "$UD_RD"

world_end_followers "$LR"
expect_true "(ld-end) the landings' followers ended, no process has its working directory under the fixture's root" wait_for 5 world_gone "$LR"

section "§FOLLOWER: a landing's follower asks this world's gate store and is ended before the world is removed"
# fails-when: the world leaves the landing's follower to ask the machine's gate store (f1), the finder reads no follower (f2) or one of another world (f3), the end leaves one alive (f4).
FW="$TMP/follower-world"; mkdir -p "$FW"
FWP="$(cd "$FW" && pwd -P)"
( /bin/bash -c 'while :; do sleep 1; done' follow_run "$FWP/plan.md" ) >/dev/null 2>&1 &
FW_PID=$!
( /bin/bash -c 'while :; do sleep 1; done' follow_run "$FWP-else/plan.md" ) >/dev/null 2>&1 &
FW_ELSE=$!
wait_for 5 test -n "$(world_followers "$FW")"
expect_eq "(f2) the finder names the follower whose plan lies under the world" "$FW_PID" "$(world_followers "$FW")"
expect_ne "(f3) …and not one whose plan lies beside it" "$FW_ELSE" "$(world_followers "$FW")"
world_end_followers "$FW"; { wait "$FW_PID"; } 2>/dev/null
expect_empty "(f4) the end leaves no follower of the world alive" "$(world_followers "$FW")"
expect_true "…and leaves the other world's follower alone" kill -0 "$FW_ELSE"
kill "$FW_ELSE" 2>/dev/null; wait "$FW_ELSE" 2>/dev/null
# A follower with a store of its own is admitted at once and ends; one asking the machine's store waits there.
wait_for 30 test -z "$(world_followers "$TMP")"
FW_TMPP="$(cd "$TMP" && pwd -P)"
expect_empty "(f1) no request naming a tree of this suite's worlds is in the machine's gate store" \
  "$(/usr/bin/grep -lF -- "tree=$FW_TMPP/" "$REAL_GATE"/requests/* 2>/dev/null)"
world_end_followers "$TMP"
expect_empty "(f1b) no follower of this suite's worlds is alive after the last step" "$(world_followers "$TMP")"

finish
