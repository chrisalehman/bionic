#!/bin/bash
# tests/release-card-shape.test.sh — the release approval card drawn over a real run: the 2.9.0 run, frozen at the instant
# its card was drawn (tests/lib/frozen-run.sh, tests/fixtures/run-2.9.0).
#
#   §BASELINE  the card the code draws over the frozen run equals the kept text, card.txt beside the fixture; the preview's
#              write lands in the scratch copy, never in the fixture.
#
# FIXTURE FIDELITY: measured, not synthesized. The fixture is the 2.9.0 run's own log cut at 2026-12-12T18:19:23Z, its plan, its
# specs and the eighteen record files the card reads (the evidence the log's proofs cite and the three goal records); with
# the whole record folder in their place the card drawn is the same. The 2.8.0 code drawn over the same copy gives the card
# the person approved, but for the lines that read the plan's approved text, which was not kept: the plan as it stands is
# taken as approved, so the card says the plan is unchanged since its approval.
# ANTI-VACUITY: BASE-1 proves the draw printed a card with the run's title before BASE-3 compares it; BASE-2's absence in the
# fixture sits beside the same file's presence in the copy.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/frozen-run.sh"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/release-card-shape.XXXXXX")" && pwd -P)"
trap 'rm -rf "$SANDBOX"' EXIT
FR="$SANDBOX/frozen"; mkdir -p "$FR"
FR_REC="$FR/bionic/.bionic/docs/record/wave-60-read-the-log"
frozen_run "$FR" || { echo "release-card-shape: the frozen run was not built" >&2; exit 1; }

section "BASELINE: the card drawn over the frozen 2.9.0 run equals the kept text"
# fails-when: the copy stands anywhere but the card's head, or keeps a remote a draw could reach; the preview writes into the
# kept fixture; the card's code draws other text over the same run, so a change to the card's shape lands unseen.
expect_eq "BASE-0 precondition: the copy's working branch is at the card's head, main at the run's base, and no remote" \
  "$FR_HEAD|$FR_BASE|0" \
  "$(git -C "$FR/bionic" rev-parse HEAD)|$(git -C "$FR/bionic" rev-parse main)|$(git -C "$FR/bionic" remote | /usr/bin/grep -c .)"
frozen_draw "$FR" --preview > "$SANDBOX/card.out" 2> "$SANDBOX/card.err"; BASE_RC=$?
expect_eq "BASE-1 the preview draws, exit 0, its first line the card's title at the head" \
  "0|yes" "$BASE_RC|$(head -1 "$SANDBOX/card.out" | /usr/bin/grep -q '^Release approval · bionic 2\.9\.0 · .* · head 37a5cc9b · ' && echo yes)"
expect_eq "BASE-2 the preview's list of hand acts is written in the copy and not in the fixture" "yes|no" \
  "$([ -f "$FR_REC/hand-acts.md" ] && echo yes || echo no)|$([ -f "$FR_FIXTURE/bionic/docs/record/wave-60-read-the-log/hand-acts.md" ] && echo yes || echo no)"
BASE_KEPT="$FR_FIXTURE/card.txt"
expect_eq "BASE-3 the card equals the kept baseline, line for line" \
  "$(cksum < "$BASE_KEPT" 2>/dev/null)" "$(cksum < "$SANDBOX/card.out")"
cmp -s "$BASE_KEPT" "$SANDBOX/card.out" || diff "$BASE_KEPT" "$SANDBOX/card.out" 2>&1 | head -40

finish
