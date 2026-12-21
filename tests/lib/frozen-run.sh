# tests/lib/frozen-run.sh — THE 2.9.0 RUN, FROZEN AT ITS RELEASE CARD: a scratch repository a suite draws the card over
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR and BIONIC_HOOKS_DIR are set
#     . "$(dirname "$0")/lib/frozen-run.sh"
#     frozen_run <dir>                 -> builds the run's copy in the new, empty <dir>; 1 and a line on stderr when it cannot
#     frozen_draw <dir> [<arg>...]     -> `session-poker.sh release-approval <arg>... <plan>` over that copy: its exit, its
#                                         stdout and stderr; the copy's record takes what the verb writes (hand-acts.md)
# The fixture (tests/fixtures/run-2.9.0) is the 2.9.0 release's run as it stood when its card was drawn, at
# 2026-12-12T18:19:23Z: the log cut at that instant, the plan, its two specs, the record files the card reads, the project
# config. The plan's approved text was not kept, so the plan as it stands is taken as approved. Personal paths read
# `/frozen/...`, which no machine holds, so the draw never reads a file outside the copy. The census is the tracked one at
# the card's head, which the checkout carries.
# The copy is a shared clone of this checkout (it reads the checkout's objects and writes no ref there) with no remote:
# `main` at the run's base, the working branch checked out at the card's head, the fixture's folder copied in as the
# project's dot folder, the log in the clone's own seal home, and the session bound and engaged. The draw runs in the copy
# with HOME, TMPDIR, the config folder and the gate store its own, a `gh` that fails, the clock pinned to the card's
# instant and the zone UTC.

FR_FIXTURE="${BIONIC_SCRIPTS_DIR:?source tests/lib/resolve-roots.sh first}/tests/fixtures/run-2.9.0"
FR_HEAD=37a5cc9b1e17fcafaeaedbd435d3b4ec03863c3a
FR_BASE=efd51c18f5149902db88d54a861bb9101425db72
FR_BRANCH=wave/60-read-the-log
FR_PLAN_REL=.bionic/docs/plans/epic-23-bionic-tech-debt/wave-60-read-the-log.plan.md
FR_SID=f20a2900-0000-4000-8000-000000000260
FR_EPOCH=1797099563   # 2026-12-12T18:19:23Z, the card's instant

_fr_env() {  # <dir> <cmd>... -> the command in <dir>/bionic, as the bound session, in the copy's own homes
  local d="$1"; shift
  ( cd "$d/bionic" && exec env -u CLAUDE_PROJECT_DIR -u CLAUDE_PLUGIN_ROOT -u CLAUDE_PLUGIN_DATA -u GIT_DIR -u GIT_WORK_TREE \
      -u GIT_COMMON_DIR -u GIT_INDEX_FILE -u GIT_OBJECT_DIRECTORY PATH="$d/bin:$PATH" HOME="$d/home" TMPDIR="$d/tmp/" \
      CLAUDE_CONFIG_DIR="$d/config" BIONIC_GATE_DIR="$d/gate" CLAUDE_CODE_SESSION_ID="$FR_SID" BIONIC_NOW_EPOCH="$FR_EPOCH" \
      TZ=UTC0 "$@" )
}

_fr_die() { echo "frozen_run: $*" >&2; return 1; }

frozen_run() {  # <dir>
  local d="${1:-}" c
  [ -d "$d" ] && [ -z "$(ls -A "$d" 2>/dev/null)" ] || { _fr_die "${d:-<dir>} is not an empty folder"; return 1; }
  d="$(cd "$d" && pwd -P)"
  [ -f "$FR_FIXTURE/run.log" ] || { _fr_die "no fixture at $FR_FIXTURE"; return 1; }
  for c in "$FR_HEAD" "$FR_BASE"; do
    git -C "$BIONIC_SCRIPTS_DIR" cat-file -e "$c^{commit}" 2>/dev/null \
      || { _fr_die "this checkout holds no commit $c: the copy needs its history"; return 1; }
  done
  # The working branch is checked out before `main` moves: a clone whose HEAD is `main` (its source stood on `main`) refuses
  # to force-update the branch it has checked out.
  mkdir -p "$d/home" "$d/tmp" "$d/config" "$d/gate" "$d/bin" && printf '#!/bin/sh\nexit 1\n' > "$d/bin/gh" && chmod +x "$d/bin/gh" \
    && git clone -q --shared --no-checkout "$BIONIC_SCRIPTS_DIR" "$d/bionic" && git -C "$d/bionic" remote remove origin \
    && git -C "$d/bionic" checkout -q -B "$FR_BRANCH" "$FR_HEAD" && git -C "$d/bionic" branch -f main "$FR_BASE" \
    || { _fr_die "the clone at $FR_HEAD was not made in $d"; return 1; }
  cp -R "$FR_FIXTURE/bionic" "$d/bionic/.bionic" && mkdir -p "$d/bionic/.bionic/tmp" \
    || { _fr_die "the fixture was not copied into $d"; return 1; }
  # The log goes where the reader reads an open run's log, the seal home; a log at the record's address reads published.
  _fr_env "$d" bash -c '
    set -u
    . "$1/tests/lib/resolve-roots.sh" && . "$1/tests/lib/run-log.sh" && . "$1/tests/lib/bound-marker.sh" || exit 1
    plan="$PWD/$2"; log="$(run_log "$plan")" && [ -n "$log" ] && cp "$3" "$log" || exit 1
    seal_fixture "$plan" "$log"
    bound_marker "$PWD" "$CLAUDE_CODE_SESSION_ID" "$plan" || exit 1
    . "$1/payload/scripts/lib/root.sh" && . "$1/payload/scripts/lib/owed.sh" && owed_approved_keep "$plan"
  ' _ "$BIONIC_SCRIPTS_DIR" "$FR_PLAN_REL" "$FR_FIXTURE/run.log" \
    || { _fr_die "the log, the binding or the approved text was not laid in $d"; return 1; }
}

frozen_draw() {  # <dir> [<arg>...]
  local d="$1"; shift
  d="$(cd "$d" && pwd -P)" || return 2
  _fr_env "$d" bash "$BIONIC_HOOKS_DIR/session-poker.sh" release-approval "$@" "$d/bionic/$FR_PLAN_REL"
}
