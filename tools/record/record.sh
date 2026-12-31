#!/bin/bash
# tools/record/record.sh — makes the recordings of the shell at the commit named in tools/record/COMMIT, from its own old
# test files, and keeps them in the project's untracked .bionic/recordings/<commit>/.
#   bash tools/record/record.sh [--width <n>] [--limit <seconds>] [--after <folder>] [<test file> …]
#                                                 every test file, or those named, <n> at once; after a making that was stopped
#                                                 or had a file fail, all it has whole is taken over and only the rest is run
#   bash tools/record/record.sh put <folder>      copies what a run kept to .bionic/recordings/<commit>/
#   bash tools/record/record.sh same <a> <b>      compares two recordings, apart from the fields cannot-repeat.tsv names
#   bash tools/record/record.sh stand-ins <world> <second>   the stand-in programs of a world, <run>/r<nn>, its clock starting
#                                                 now at that second: for the judge, which replays under the same ones
# It records only inside the fence. Started outside, it goes through the fenced start and then puts what was kept. Where a
# guard puts the fence up, the first form is started inside it by tools/ts/fenced.ts, and `put` is a second, plain command.
# README.md, beside this file, says what a recording holds.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
TREE="$(cd "$HERE/../.." && pwd -P)"
COMMON="$(cd "$TREE" && cd "$(git rev-parse --git-common-dir)" && pwd -P)" || exit 2
COMMIT="$(tr -d '[:space:]' < "$HERE/COMMIT")"
case "$COMMIT" in *[!0-9a-f]*|'') echo "record: tools/record/COMMIT names no commit" >&2; exit 2 ;; esac
[ "${#COMMIT}" -eq 40 ] || { echo "record: tools/record/COMMIT holds no whole commit: $COMMIT" >&2; exit 2; }
# The pinned clock's start, 2027-01-15 17:00 UTC. It is later than the real time of a recording, which World.pm counts on.
CLOCK=1800032400
PERL=/usr/bin/perl
say() { printf 'record: %s\n' "$*" >&2; }

put() {  # <kept folder>
  local to="$COMMON/../.bionic/recordings/$COMMIT" f
  [ "$(tr -d '[:space:]' < "$1/commit" 2>/dev/null)" = "$COMMIT" ] || { say "$1 holds no finished recording of $COMMIT"; return 1; }
  mkdir -p "$to/calls" "$to/output" && to="$(cd "$to" && pwd -P)" || return 1
  # The name of the commit goes last: a folder without it is a copy that did not end.
  : > "$to/commit"
  cp "$1"/calls/*.jsonl "$to/calls/" && cp "$1"/output/*.txt "$to/output/" || return 1
  for f in "$1"/*; do [ -d "$f" ] || [ "${f##*/}" = commit ] || cp "$f" "$to/" || return 1; done
  # What may differ is said by the list of today, not by the one of the day it was made.
  cp "$HERE/cannot-repeat.tsv" "$to/" || return 1
  for f in "$to"/calls/*.jsonl; do [ -f "$1/calls/${f##*/}" ] || { say "$f is of an earlier making; take it away and put again"; return 1; }; done
  cp "$1/commit" "$to/commit" && say "the recordings are in $to"
}

# The stand-in programs of a world, what a tapped door sources, and the world's clock, which starts now at the pinned second named.
stand_ins() {  # <world> <pinned second>
  local w="$1" d
  mkdir -p "$w/b/real" "$w/o/calls" "$w/o/open" && ln -sf /bin/sleep "$w/b/real/sleep" || return 1
  for d in date sleep touch stat mktemp random git cksum shasum sysctl memory_pressure df node npm npx; do
    printf '#!%s\nBEGIN { unshift @INC, "%s" } @ARGV = ("%s", "%s", @ARGV); do "%s/standin.pl"; die $@ if $@;\n' "$PERL" "$HERE" "$w" "$d" "$HERE" > "$w/b/$d"; chmod +x "$w/b/$d"
  done
  printf '%s' "$GIT" > "$w/o/git"; : > "$w/o/clock"; echo '* filter=rec' > "$w/o/attributes"
  printf '[init]\n\tdefaultBranch = main\n' > "$w/o/gitconfig"
  printf '%s\n%s\n%s' "$(/bin/date +%s)" "$2" "$FIXED" > "$w/o/clock.start"
  # Sourced at the head of every door's first line of code: World.pm puts it there. A door inside a recorded call is only
  # noted. Three kinds of door run as if they had no tap, for the recorder starts a door's bash a second time: one started
  # with a BASH_ENV, by which a test counts what that bash does, one whose bash is told to trace, and one with a line of the
  # test's own before the tap, which has then run already. o/traced has a line for each.
  # Printed, not a here-document: bash would put that in the folder it stands in, which the fence may have closed.
  printf '%s\n' "_rec_first() { local l; while IFS= read -r l; do l=\"\${l#\"\${l%%[![:space:]]*}\"}\"; case \"\$l\" in ''|'#'*) ;; *'/o/tap.sh; '*) return 0 ;; *) return 1 ;; esac; done < \"\$0\"; }" \
    "if [ -n \"\${REC_GO:-}\" ]; then unset REC_GO; [ -z \"\${REC_CODE:-}\" ] || { _REC_CODE=\"\$REC_CODE\"; unset REC_CODE; exit() { local c=\"\${1:-\$?}\"; [ \"\$BASH_SUBSHELL\" -gt 0 ] || printf '%s\\n' \"\$c\" > \"\$_REC_CODE\"; builtin exit \"\$c\"; }; }" \
    "elif [ -n \"\${REC_IN:-}\" ]; then printf '%s\\t%s\\n' \"\$REC_IN\" \"\${0##*/} \${1:-}\" >> '$w/o/inner' 2>/dev/null" \
    "elif [ -n \"\${BASH_ENV:-}\" ] || case \$- in *x*) ;; *) false ;; esac || ! _rec_first; then printf '%s\\t%s\\n' '$(cat "$w/o/test" 2>/dev/null)' \"\${0##*/} \${1:-}\" >> '$w/o/traced' 2>/dev/null" \
    "else REC_PPID=\"\$PPID\" exec $PERL -I'$HERE' '$HERE/tap.pl' '$w' \"\$BASH\" \"\$0\" \"\$@\"; fi" "unset -f _rec_first" > "$w/o/tap.sh"
}

# ---- one test file, in a world of its own

world() {  # <number> <test file>
  local w="$RUN/r$1" name="${2%.test.sh}" d f rc began t why="" fails calls
  began="$(/bin/date +%s)"
  mkdir -p "$w/t" "$w/h" "$w/o/gate" \
    && GIT_COMMITTER_NAME=Recorder GIT_COMMITTER_EMAIL=recorder@example.invalid GIT_COMMITTER_DATE="$((CLOCK - 3600))" git clone -q --shared "$RUN/g" "$w/p" 2>/dev/null || { printf '%s\tnot-recorded\t0\t0\tits world could not be made\n' "$name" >> "$KEEP/ran.tsv"; say "no world for $2"; return 1; }
  printf '%s' "$COMMIT" > "$w/o/commit"; printf '%s' "$name" > "$w/o/test"
  printf '[user]\n\tname = Recorder\n\temail = recorder@example.invalid\n[init]\n\tdefaultBranch = main\n' > "$w/h/.gitconfig"
  # The gate gives a request the next number after the highest it holds. On a Mac in use that is no small one, so a test's
  # own gate, which begins at 1, never meets the number its test file itself was let in by.
  mkdir -p "$w/o/gate/requests"; printf 'key=before\nkind=work\nended=%s\nrc=0\n' "$((CLOCK - 3600))" > "$w/o/gate/requests/4711"
  stand_ins "$w" "$CLOCK"; t="$(head -1 "$w/o/clock.start")"
  $PERL -I"$HERE" -MWorld -MDigest::SHA=sha1_hex -e 'World::enter(shift); for my $f (@ARGV) { my $t = World::slurp($f); World::append("$World::W/o/shipped", $f =~ s{.*/}{}r . " " . sha1_hex($t) . "\n"); my $n = World::tapped($t, $f); next if $n eq $t; open my $h, ">:raw", $f or die "no $f: $!"; print $h $n; close $h or die }' \
    "$w" "$w"/p/hooks/*.sh "$w"/p/payload/scripts/*.sh "$w"/p/tests/*.test.sh "$w"/p/tests/*.prelude.sh || return 1
  "$w/b/git" -C "$w/p" add -u   # the tapped scripts are what git has: the index is to say so
  # What was there before the clock starts is an hour old by it.
  $PERL -MFile::Find -e 'my $t = shift; finddepth({ no_chdir => 1, wanted => sub { utime $t, $t, $_ unless -l $_ } }, @ARGV)' "$((t - 3600))" "$w/p" "$w/h" "$w/t"
  find "$w/p" -type l -exec touch -h -t "$(/bin/date -r "$((t - 3600))" +%Y%m%d%H%M.%S)" {} +

  # The first look at the world reads every file in it. It is made here, so that no door has to wait for it.
  $PERL -I"$HERE" -MWorld -e 'World::enter(shift); World::folder($World::W, qw(t h p))' "$w"

  # The runner writes what the test says to a file, and takes it away at its end. A second name for it keeps it.
  ( while [ ! -e "$w/o/output" ] && [ -d "$w/o" ] && [ ! -e "$w/o/over" ]; do ln "$w"/t/*/"$2.out" "$w/o/output" 2>/dev/null || /bin/sleep 0.05; done ) &
  ( cd "$w/p" && exec env -i PATH="$w/b:$SYSTEM_PATH" HOME="$w/h" TMPDIR="$w/t" TMPPREFIX="$w/t/zsh" USER="${USER:-}" LOGNAME="${USER:-}" SHELL=/bin/zsh TERM=dumb LANG="$LOCALE" \
      BIONIC_GATE_DIR="$w/o/gate" CLAUDE_CODE_SESSION_ID=00000000-0000-4000-8000-00000000c0de \
      $PERL -MPOSIX -e 'my $n = shift; my $p = fork; if (!$p) { POSIX::setsid(); exec @ARGV; exit 127 } local $SIG{ALRM} = sub { kill "KILL", -$p; print "record: stopped at its limit\n"; exit 124 }; alarm $n; waitpid $p, 0; exit($? & 127 ? 128 + ($? & 127) : $? >> 8)' \
      "$LIMIT" /bin/bash tests/run.sh --only "$2" ) > "$KEEP/logs/$name.log" 2>&1 < /dev/null
  rc=$?
  : > "$w/o/over"
  $PERL -I"$HERE" -MWorld -e 'World::enter(shift); print World::fixed(World::slurp("$World::W/o/output"))' "$w" > "$KEEP/output/$name.txt"
  # A recording made beside its call may still be writing; then whatever a test left running in this world is ended.
  for d in 1 2 3 4 5 6 7 8 9 10; do [ -n "$(ls "$w/o/open")" ] || break; /bin/sleep 0.5; done
  # It names the world in its line, or stands in one of its folders.
  pkill -KILL -f "$w/" 2>/dev/null
  /usr/sbin/lsof -w -a -u "$(id -u)" -d cwd -Fpn 2>/dev/null | awk -v w="$w/" '/^p/ { p = substr($0, 2) } /^n/ && index($0 "/", w) == 2 { print p }' | xargs kill -KILL 2>/dev/null
  # A check that fails only because the file is recorded, by disturbed.tsv, leaves the recording whole.
  fails="$(sed -n 's/^FAIL: //p' "$KEEP/output/$name.txt")"
  if { [ "$rc" -eq 0 ] && grep -q '^Gating: 1 passed, 0 failed$' "$KEEP/logs/$name.log"; } \
    || { [ -n "$fails" ] && grep -q "^$name.test.sh: .* failed  sections=[0-9]* setup=0$" "$KEEP/output/$name.txt" && [ -z "$(printf '%s\n' "$fails" | grep -vE "$(awk -F'\t' -v t="$name" '$1 == t { print $2 } END { print "^$" }' "$HERE/disturbed.tsv")")" ]; }; then
    $PERL -I"$HERE" "$HERE/finish.pl" world "$w" "$KEEP" "$name" || why="its recording could not be kept"
  elif [ "$rc" -eq 124 ]; then why="stopped at its limit of $LIMIT s"
  else why="$(grep -aE '^ *(FAIL|✗)|not ok|command not found' "$KEEP/logs/$name.log" | head -3 | cut -c1-200 | tr '\n\t' ';  ')"; why="failed: ${why:-exit $rc}"; fi
  calls="$(ls "$w/o/calls" | grep -c '\.json$')"
  t="$([ -z "$why" ] && echo recorded || echo not-recorded)"; [ -n "$why" ] || [ -z "$fails" ] || why="recorded, though it fails $(printf '%s\n' "$fails" | wc -l | tr -d ' ') checks of disturbed.tsv"
  # A name of the run's own folder is no part of a reason.
  printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$t" "$calls" "$(( $(/bin/date +%s) - began ))" "${why//$RUN/$FIXED}" >> "$KEEP/ran.tsv"
  say "$name: ${why:-recorded}, $calls calls, $(( $(/bin/date +%s) - began )) s"
  [ -n "${REC_KEEP_WORLD:-}" ] || { chmod -R u+rwX "$w" 2>/dev/null; rm -rf "$w"; }
}

case "${1:-}" in
  put) [ $# -eq 2 ] || { say "put takes the folder a run kept"; exit 2; }; put "$2"; exit ;;
  same) [ $# -eq 3 ] || { say "same takes two recordings"; exit 2; }; exec $PERL -I"$HERE" "$HERE/finish.pl" same "$2" "$3" "$HERE/cannot-repeat.tsv" ;;
  world) shift; world "$@"; exit 0 ;;
esac

WIDTH=4 LIMIT=2700 AFTER='' TESTS=() NAMED=("$@")
while [ $# -gt 0 ] && [ "$1" != stand-ins ]; do
  case "$1" in
    --width) WIDTH="${2:-}"; shift ;;
    --limit) LIMIT="${2:-}"; shift ;;
    --after) AFTER="${2:-}"; [ -s "$AFTER/ran.tsv" ] && [ "$(cat "$AFTER/began" 2>/dev/null)" = "$COMMIT" ] || { say "no making of $COMMIT to go on from: $AFTER"; exit 2; }; shift ;;
    *.test.sh) case "$1" in */*) say "name a test file without its folder: $1"; exit 2 ;; esac; TESTS+=("$1") ;;
    *) say "no such word: $1 (usage: record.sh [--width <n>] [--limit <s>] [--after <folder>] [<test file> …] | put <folder> | same <a> <b>)"; exit 2 ;;
  esac
  shift
done
case "$WIDTH$LIMIT" in *[!0-9]*|'') say "a width and a limit are whole numbers"; exit 2 ;; esac

BUN="${BIONIC_WORKSHOP_BUN:-$(ls -d "$COMMON"/../.bionic/tools/bun-*/bun 2>/dev/null | tail -1)}"
[ -x "$BUN" ] || { say "no workshop Bun under .bionic/tools; name it in BIONIC_WORKSHOP_BUN"; exit 2; }
if [ -z "${BIONIC_FENCE_KEEP:-}" ]; then
  LOG="$(mktemp)"
  "$BUN" "$TREE/tools/ts/fenced.ts" /bin/bash "$HERE/record.sh" ${NAMED+"${NAMED[@]}"} 2>&1 | tee "$LOG"; rc="${PIPESTATUS[0]}"
  kept="$(sed -n 's/^record: kept in //p' "$LOG" | tail -1)"; rm -f "$LOG"
  # A door that is neither recorded nor listed ends the run with 1, and what was recorded is kept all the same.
  [ -z "$kept" ] || put "$kept" || exit 1
  exit "$rc"
fi

# ---- inside the fence, which the file every test run loads first says, since a name in the environment proves nothing
"$BUN" "$TREE/tests/preload.ts" >/dev/null || { say "nothing was recorded: this is not inside the fence"; exit 77; }
RUN="$BIONIC_FENCE_RUN"
# A path of the same length as the run's folder, the same for every run: see World.pm.
case "$RUN" in
  /private/var/folders/*/T/bionic-fence.*) name="${RUN##*.}"; FIXED="/private/var/folders/00/000000000000000000000000000000/T/bionic-fence.$(printf '%0*d' "${#name}" 0)" ;;
  *) say "the run's folder is not where macOS keeps temp folders: $RUN"; exit 2 ;;
esac
[ "${#FIXED}" -eq "${#RUN}" ] || { say "the run's folder has a path of another length: $RUN"; exit 2; }
GIT="$(command -v git)"; LOCALE=C.UTF-8
# Only the system's and Homebrew's programs: what the person keeps in their home is not the shell's to answer with.
SYSTEM_PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
if [ "${1:-}" = stand-ins ]; then [ $# -eq 3 ] || { say "stand-ins takes a world and a second"; exit 2; }; stand_ins "$2" "$3"; exit; fi

# The commit's repository: one branch at the commit, the tags it holds, and their objects. A world is a clone of it, so no
# branch of today is seen in one, and no world can write in it. The objects are its own, not borrowed from this repository:
# the fence lets no world mark an object there as used, and git then stores it again in the world, or does not, by the second
# in which the clone ended. And git gives a commit's short name the length that the number of objects asks for.
if [ ! -d "$RUN/g" ]; then
  git init -q --bare "$RUN/g" && printf '%s\n' "$COMMON/objects" > "$RUN/g/objects/info/alternates" || exit 2
  git -C "$RUN/g" cat-file -e "$COMMIT^{commit}" 2>/dev/null || { say "this repository does not hold the commit $COMMIT"; rm -rf "$RUN/g"; exit 2; }
  git -C "$COMMON" tag --merged "$COMMIT" --format='create %(refname) %(objectname)' | git -C "$RUN/g" update-ref --stdin
  git -C "$RUN/g" update-ref refs/heads/main "$COMMIT" && git -C "$RUN/g" symbolic-ref HEAD refs/heads/main \
    && git -C "$RUN/g" repack -adq && rm "$RUN/g/objects/info/alternates" && chmod -R a-w "$RUN/g" || exit 2
fi
[ "$(git -C "$RUN/g" rev-parse main)" = "$COMMIT" ] || { say "this run of the fence has recorded another commit than $COMMIT; start a new one"; exit 2; }
KEEP="$(mktemp -d "$BIONIC_FENCE_KEEP/recording.XXXXXX")" || exit 2
export RUN KEEP FIXED GIT LOCALE SYSTEM_PATH LIMIT
mkdir -p "$KEEP/logs" "$KEEP/calls" "$KEEP/output"; : > "$KEEP/ran.tsv"; printf '%s' "$COMMIT" > "$KEEP/began"
# A test file is whole when its line in ran.tsv says it is recorded, for that line is written last.
if [ -n "$AFTER" ]; then
  awk -F'\t' '$2 == "recorded"' "$AFTER/ran.tsv" > "$KEEP/ran.tsv"
  for f in objects objects.idx sums.tsv traced.tsv unended.tsv; do [ ! -f "$AFTER/$f" ] || cp "$AFTER/$f" "$KEEP/$f" || exit 2; done
  while read -r t _; do cp "$AFTER/calls/$t.jsonl" "$KEEP/calls/" && cp "$AFTER/logs/$t.log" "$KEEP/logs/" && cp "$AFTER/output/$t.txt" "$KEEP/output/" || exit 2; done < "$KEEP/ran.tsv"
fi
git -C "$RUN/g" ls-tree --name-only "$COMMIT:tests/" | grep '\.test\.sh$' > "$KEEP/roster" || exit 2
for t in ${TESTS+"${TESTS[@]}"}; do grep -qxF "$t" "$KEEP/roster" || { say "no test file $t at $COMMIT"; exit 2; }; done

# A test file's number is its place among all of them, so its paths are the same whichever others are run. The longest go first.
git -C "$RUN/g" show "$COMMIT:tests/timing.tsv" > "$KEEP/timing"
awk -F'\t' -v only=" ${TESTS[*]-} " 'FNR == NR { s[$1] = $2; next } { n++ } only == "  " || index(only, " " $1 " ") { printf "%d %02d %s\n", s[$1], n, $1 }' "$KEEP/timing" "$KEEP/roster" \
  | sort -rn | awk -v ran="$KEEP/ran.tsv" 'BEGIN { while ((getline l < ran) > 0) { split(l, f, "\t"); whole[f[1] ".test.sh"] = 1 } } !($3 in whole) { print $2, $3 }' > "$KEEP/order"
say "recording $COMMIT from $(wc -l < "$KEEP/order" | tr -d ' ') test files, $WIDTH at once"
xargs -P "$WIDTH" -L1 /bin/bash "$HERE/record.sh" world < "$KEEP/order"
while read -r _ t; do
  t="${t%.test.sh}"; cut -f1 "$KEEP/ran.tsv" | grep -qxF "$t" || printf '%s\tnot-recorded\t0\t0\tits world ended without a word\n' "$t" >> "$KEEP/ran.tsv"
done < "$KEEP/order"
rm -f "$KEEP/roster" "$KEEP/timing" "$KEEP/order" "$KEEP/.lock"
cp "$HERE/cannot-repeat.tsv" "$KEEP/" && printf '%s\n%s\n%s\n' "$FIXED" "$LOCALE" "$(readlink /etc/localtime | sed 's|.*/zoneinfo/||')" > "$KEEP/made-in"
git -C "$RUN/g" show "$COMMIT:hooks/hooks.json" > "$KEEP/hooks.json" && git -C "$RUN/g" show "$COMMIT:hooks/session-poker.sh" > "$KEEP/verbs.sh"
$PERL -I"$HERE" "$HERE/finish.pl" doors "$KEEP" "$HERE/unrecorded.tsv" "$([ "${#TESTS[@]}" -eq 0 ] && echo whole)"; rc=$?
rm -f "$KEEP/hooks.json" "$KEEP/verbs.sh"
printf '%s\n' "$COMMIT" > "$KEEP/commit"
say "kept in $KEEP"
exit "$rc"
