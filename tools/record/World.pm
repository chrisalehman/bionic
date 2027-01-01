package World;
# One test file's world while it is recorded, shared by the tap (tap.pl) and the stand-ins (standin.pl).
# The world is the folder <run>/r<nn>: t is the temp folder, h the home, p the plugin (a clone of the recorded commit),
# b the stand-in programs, o the recorder's own files. The recordings hold t, h and p.
#
# A run's folder has a new name each time, so what is recorded is written as if the run had stood in FIXED, a path of the
# same length: every path, and every sum the shell took of a text that holds one, is put into that form (`fixed`).
use strict;
use warnings;
use Fcntl qw(:flock :mode O_RDONLY O_WRONLY O_CREAT O_APPEND O_EXCL);
use POSIX ();
use Time::HiRes ();
use Digest::SHA ();

our ($W, $RUN, $FIXED, $BASE_REAL, $BASE); # the world, the run's folder, its fixed form, the clock's start really and pinned
my (@PAIRS, %SUMS, $SUMS_READ);

sub enter {
  ($W) = @_;
  ($RUN) = $W =~ m{^(.*)/[^/]+$};
  ($BASE_REAL, $BASE, $FIXED) = split /\n/, slurp("$W/o/clock.start");
  my $dash = sub { my $s = shift; $s =~ s/[^A-Za-z0-9]/-/g; $s };
  my ($name) = $RUN =~ m{([^/.]+)$};
  my ($fixed_name) = $FIXED =~ m{([^/.]+)$};
  my @p = ([$RUN, $FIXED], [$dash->($RUN), $dash->($FIXED)]);
  # /var and /tmp are links into /private, and a text may hold either form.
  for my $p (@p) { my ($a, $b) = @$p; push @PAIRS, $p; push @PAIRS, [$a, $b] if $a =~ s/^.private// && $b =~ s/^.private//; }
  push @PAIRS, [$name, $fixed_name];
}

sub slurp { my ($p) = @_; open my $h, '<:raw', $p or return ''; local $/; my $t = <$h>; defined $t ? $t : '' }
sub append { my ($p, $t) = @_; sysopen my $h, $p, O_WRONLY | O_CREAT | O_APPEND or return; syswrite $h, $t; close $h }
# A test may stop a process for good while it holds a lock. So a lock is waited for no longer than ten seconds, or $within,
# and then gone past: each guards one short write, but for the look at a folder, which may take its time.
sub locked {
  my ($name, $act, $within) = @_; $within //= $name eq 'folder' ? 9e9 : 10;
  open my $h, '>>', "$W/o/$name.lock" or die "no lock $name: $!"; my $until = Time::HiRes::time() + $within;
  until (flock $h, LOCK_EX | LOCK_NB) { last if Time::HiRes::time() > $until; Time::HiRes::sleep(0.005) }
  my @r = $act->(); close $h; wantarray ? @r : $r[0];
}

# ---- the clock
# The pinned clock stands still. It moves on by one second when a test calls a door, and to a sleep's end when the sleep
# is over. o/clock holds a line for each move: the real time it takes effect, the pinned time from then on, and who said it.
# A line `x <who>` takes that move back, for a sleep that was ended before its time. What a door prints then does not
# depend on how fast the machine ran.

# Each move as [the real time, the pinned time from then on, the real time its pinned second began], in the order of real time.
my (@MOVES, $MOVES_READ);
sub moves {
  my $size = (stat "$W/o/clock")[7] // 0;
  return \@MOVES if defined $MOVES_READ && $MOVES_READ == $size;
  $MOVES_READ = $size; @MOVES = ([$BASE_REAL, $BASE, $BASE_REAL]);
  my @said = map { [split / /] } split /\n/, slurp("$W/o/clock"); my %back = map { $_->[1] => 1 } grep { $_->[0] eq 'x' } @said;
  for (sort { $a->[0] <=> $b->[0] } grep { $_->[0] ne 'x' && !$back{$_->[2]} } @said) {
    my ($last, $v) = ($MOVES[-1], $_->[1]);
    push @MOVES, [$_->[0], $v, int($v) == int($last->[1]) ? $last->[2] : $_->[0]] if $v > $last->[1];
  }
  \@MOVES;
}
sub at {
  my ($real) = @_;
  my $m = moves(); my ($lo, $hi) = (0, $#$m);
  while ($lo < $hi) { my $mid = int(($lo + $hi + 1) / 2); if ($m->[$mid][0] <= $real) { $lo = $mid } else { $hi = $mid - 1 } }
  wantarray ? @{$m->[$lo]}[1, 2] : $m->[$lo][1];
}
sub now { scalar at(Time::HiRes::time()) }
# Gives who said it and the pinned time it moves to.
sub move { my ($after, $by) = @_; my $t = Time::HiRes::time(); my $to = at($t) + $by; append("$W/o/clock", sprintf("%.6f %.3f %s\n", $t + $after, $to, "$$-$t")); unlink "$W/o/naps"; ("$$-$t", $to) }
# A sleep moves the clock at its end, and only if it is not ended before: a shell that waits no more than ten seconds for
# something kills its sleep when that comes. The process stays the system's own sleep, so a process of no kin watches it, by
# a pipe that closes when it ends, and holds nothing else of it.
sub sleeps {
  my ($n, $lasts) = @_;
  my $end = Time::HiRes::time() + $lasts; my ($who) = move($lasts, $n);
  local $^F = 1000; pipe my $r, my $w or return;
  if (my $p = fork // return) { waitpid $p, 0; close $r; POSIX::dup(fileno $w); return }
  POSIX::setsid(); POSIX::_exit(0) if fork;
  my $keep = fileno $r; $_ == $keep || POSIX::close($_) for 0 .. 255;
  $0 = "$W/b/watch"; chdir '/';
  my $in = ''; vec($in, $keep, 1) = 1; my $left = $end - Time::HiRes::time() - 0.01;
  append("$W/o/clock", "x $who\n") if $left > 0 && select($in, undef, undef, $left);
  POSIX::_exit(0);
}
# A sleep of less than a second, and one of a second inside a door, is a look at something that takes as long as it takes, so
# how many there are does not repeat, and they move no clock. But a loop may wait for the clock itself. Then the shell that
# sleeps has asked for the time since it last slept, and five seconds of such sleeps move it. Two minutes of any others do too,
# for a loop that asks in a way not seen here. o/asked holds the shells that asked: the one that started `date`, and its parent.
sub asked { my $p = getppid; append("$W/o/asked", "$p " . parent($p) . "\n") }
sub parent { my ($p) = @_; my $b = "\0" x 136; syscall(336, 2, $p + 0, 3, 0, $b, 136) > 0 ? unpack('x16 L', $b) : 0 }   # macOS's proc_info
sub nap {
  my ($n) = @_; my $shell = getppid;
  locked('naps', sub {
    my $asked = slurp("$W/o/asked"); my $waits = $asked =~ /\b$shell\b/ ? 1 : 0; unlink "$W/o/asked" if $waits;
    append("$W/o/naps", "$waits $n\n"); my @sum = (0, 0); for (split /\n/, slurp("$W/o/naps")) { my ($k, $t) = split / /; $sum[$k] += $t }
    move($n, $sum[1]) if $sum[1] >= 5; move($n, $sum[0]) if $sum[1] < 5 && $sum[0] >= 120;
  }, 1);
}

# A file's time is a real one on the disk. `pinned` says what it is on the pinned clock, and `real` where to put a pinned one.
# o/touched keeps each time a test set by hand, which must come back as it was set.
my %TOUCHED; my $TOUCHED_READ;
sub pinned {
  my ($r) = @_;
  unless ($TOUCHED_READ++) { %TOUCHED = map { split / / } split /\n/, slurp("$W/o/touched") }
  my $k = sprintf '%.6f', $r;
  return $TOUCHED{$k} if exists $TOUCHED{$k};
  return $r - $BASE_REAL + $BASE if $r < $BASE_REAL;
  return $r if $r > Time::HiRes::time() + 60;
  scalar at($r);
}
sub real {
  my ($v) = @_;
  return $v - $BASE + $BASE_REAL if $v < $BASE;
  my $r = $v;   # a time still to come: the pinned clock is ahead of the real one, so this is later than any file written now
  if ($v < now()) {
    # The clock jumped over it. It goes just before that jump, two such times in their own order.
    my $m = moves(); my ($i) = grep { $m->[$_][1] > $v } 1 .. $#$m; my ($p, $q) = @$m[$i - 1, $i];
    my $room = ($q->[0] - $p->[0]) / 2; $room = 0.001 if $room > 0.001;
    $r = $q->[0] - $room * ($q->[1] - $v) / ($q->[1] - $p->[1]);
  }
  elsif ($v == int now()) { $r = Time::HiRes::time() }
  append("$W/o/touched", sprintf("%.6f %s\n", $r, $v));
  $r;
}

# ---- the fixed form

sub sums { my @s = stat "$W/o/sums"; if (@s && (!defined $SUMS_READ || $SUMS_READ != $s[7])) { $SUMS_READ = $s[7]; %SUMS = map { my @f = split /\t/; @f[0, 1] } split /\n/, slurp("$W/o/sums") } \%SUMS }
sub fixed {
  my ($t) = @_;
  return $t if !defined $t || $t eq '';
  for (@PAIRS) { my ($a, $b) = @$_; $t =~ s/\Q$a\E/$b/g }
  my $s = sums();
  $t =~ s/(?<![0-9A-Za-z])([0-9a-f]{64}|[0-9a-f]{8}|[0-9]{5,10})(?![0-9A-Za-z])/exists $s->{$1} ? $s->{$1} : $1/ge if %$s;
  $t;
}
# What git stores of a text, and gives back: see filter.pl. The folder's name alone is left as it is, for its fixed form, ten
# zeros, may stand in a text for something else.
sub stored { my ($t) = @_; for (@PAIRS[0 .. $#PAIRS - 1]) { my ($a, $b) = @$_; $t =~ s/\Q$a\E/$b/g } $t }
sub given { my ($t) = @_; for (@PAIRS[0 .. $#PAIRS - 1]) { my ($a, $b) = @$_; $t =~ s/\Q$b\E/$a/g } $t }
# The rows of a list of this folder, cannot-repeat.tsv unless another is named: name, kind, pattern, reason.
sub fields { my ($list) = @_; map { [split /\t/] } grep { /\S/ && !/^#/ } split /\n/, slurp($list // $INC{'World.pm'} =~ s{[^/]*$}{cannot-repeat.tsv}r) }
# A sum taken of a text whose fixed form differs: its own fixed form is the sum of that text. o/sums keeps both with the text.
# It keeps the sum of a text with a field that cannot repeat too, for that sum cannot either, and only its text says why.
# A door takes most of its sums again and again, of the same texts, and some of those are the program's own files, long ones.
# So each text is searched once: o/plain holds the sums of those that need no keeping.
sub summed {
  my ($kind, $sum, $text) = @_;
  return if exists sums()->{$sum} || index("\n" . slurp("$W/o/plain"), "\n$sum\n") >= 0;
  my $f = fixed($text);
  return append("$W/o/plain", "$sum\n") if $f eq $text && !grep { $_->[1] eq 'text' && $text =~ /$_->[2]/m } fields();
  my $fsum = $kind eq 'sha256' ? Digest::SHA::sha256_hex($f) : cksum($f);
  my $id = keep($f);
  append("$W/o/sums", "$sum\t$fsum\t$kind\t$id\n" . ($kind eq 'cksum' ? sprintf("%08x\t%08x\tcksum-hex\t%s\n", $sum, $fsum, $id) : ''));
}
sub cksum {
  my ($text) = @_;
  my $f = "$W/o/sum.$$";
  open my $h, '>:raw', $f or die "no $f: $!"; print $h $text; close $h;
  my ($n) = split / /, `/usr/bin/cksum < '$f'`;
  unlink $f;
  $n;
}

# ---- what is kept: each content once, in o/objects as `<id> <length>`, a line's end, the bytes and a line's end

my %SEEN; my $SEEN_READ;
sub keep {
  my ($bytes) = @_;
  my $id = Digest::SHA::sha1_hex($bytes);
  unless ($SEEN_READ++) { my $s = slurp("$W/o/seen"); $SEEN{$1} = 1 while $s =~ /^(.{40})$/mg }
  unless ($SEEN{$id}++) { locked('objects', sub { append("$W/o/objects", "$id " . length($bytes) . "\n$bytes\n") }); append("$W/o/seen", "$id\n") }
  $id;
}

# A folder is kept as git keeps a tree, one line for each name in it: kind, mode, pinned time, id, name. The kinds are
#   d a folder, its id that of its own lines · f a file, its id that of its bytes · l a link, its id that of what it says
#   u a file that cannot be read · x neither file, folder nor link
# A pinned time's fraction only keeps the order in which the files of one pinned second were written; it is no time.
my (%KNOWN, %NEW);
sub folder {
  my ($top, @names) = @_;
  locked('folder', sub {
    %NEW = (); %KNOWN = map { my $i = rindex $_, ' '; (substr($_, 0, $i), substr($_, $i + 1)) } split /\n/, slurp("$W/o/known");
    my $id = walk($top, '', @names);
    open my $h, '>:raw', "$W/o/known"; print $h map { "$_ $NEW{$_}\n" } keys %NEW; close $h;
    $id;
  });
}
# The runner's own files on its test file's progress, which grow while the test runs and are no part of what a door sees.
# And the file behind a here-document, which bash makes in the folder it stands in only because the fence closes the system's.
my $RUNNERS = qr{^t/[^/]+/[^/]+\.test\.sh\.(?:out|rc|sec|gate)$|(?:^|/)sh-thd-\d+$};
sub walk {
  my ($path, $rel, @names) = @_;
  unless (@names) { opendir my $h, $path or return keep('') . '!'; @names = grep { $_ ne '.' && $_ ne '..' } readdir $h }
  my @rows;
  for my $name (@names) {
    my ($p, $r) = ("$path/$name", $rel eq '' ? $name : "$rel/$name");
    next if $r =~ $RUNNERS;
    my @s = Time::HiRes::lstat($p) or next;
    my ($kind, $id); my $index = $name eq 'index' && $path =~ m{/\.git(?:/|$)};
    if (S_ISDIR($s[2])) { $id = walk($p, $r); $kind = $id =~ s/!$// ? 'u' : 'd' }
    elsif (S_ISLNK($s[2])) { $kind = 'l'; $id = keep(fixed(readlink($p) // '')) }
    elsif (S_ISREG($s[2])) {
      my $key = join '-', @s[1, 7], sprintf('%.7f-%.7f', @s[9, 10]);
      $kind = 'f'; $id = $KNOWN{$key};
      unless (defined $id) {
        if (sysopen my $h, $p, O_RDONLY) { binmode $h; local $/; my $t = <$h>; $id = keep($index && ($t // '') =~ /^DIRC/ ? plain_index($t) : fixed(untapped($t // ''))) }
        else { ($kind, $id) = ('u', '-') }
      }
      $NEW{$key} = $id if $kind eq 'f';
    }
    else { ($kind, $id) = ('x', '-') }
    push @rows, [fixed($name), sprintf('%s %04o %s %s', $kind, S_IMODE($s[2]), $index ? '0.000000' : stamp($s[9]), $id)];
  }
  keep(join '', map { "$_->[1] $_->[0]\n" } sort { $a->[0] cmp $b->[0] } @rows);
}
# git's index keeps each file's disk number, times and size, by which git knows that it has not changed. They are kept as
# zeros, for they are other ones in every run. git then looks at the file itself, which is right wherever the folder is put.
# What follows the files there is git's own shortcuts, and is left out. The index has no time of its own either: git writes
# it anew when a mere look at the files took place within a second of their writing.
sub plain_index {
  my ($t) = @_; my ($version, $count) = unpack 'x4 N N', $t; return $t if $version > 3;
  my $at = 12;
  for (1 .. $count) {
    return $t if $at + 62 > length $t;
    substr($t, $at, 24) = "\0" x 24; substr($t, $at + 28, 12) = "\0" x 12;
    my $flags = unpack 'n', substr $t, $at + 60, 2; my $head = $flags & 0x4000 ? 64 : 62;
    my $end = index $t, "\0", $at + $head; $at += int(($end - $at) / 8) * 8 + 8;
  }
  my $body = substr $t, 0, $at; $body . Digest::SHA::sha1($body);
}
my %STAMP;
sub stamp {
  my ($r) = @_;
  $STAMP{$r} //= do {
    my $v = int pinned($r); my $f = 0;
    if ($r >= $BASE_REAL && !exists $TOUCHED{sprintf '%.6f', $r}) { my ($n, $began) = at($r); my $y = $r - $began; $f = int(999999 * $y / (1 + $y)) if $y > 0 && int($n) == $v }
    sprintf '%d.%06d', $v, $f;
  };
}
# What `tapped` puts in a script is the recorder's, and the script is kept without it.
sub untapped {
  my ($t) = @_;
  $t =~ s{^\[ "\$\{BASH_SOURCE\[0\]\}" != "\$0" \] \|\| \. \S*/o/tap\.sh; }{}mg; $t =~ s/\$\{REC_PPID:-\$PPID\}/\$PPID/g; $t =~ s{\Q$W\E/b/stat\b}{/usr/bin/stat}g; $t =~ s{\Q$W\E/b/real/sleep\b}{sleep}g; $t =~ s{\b(mktemp -d )\Q$W\E/t/}{$1/tmp/}g; $t =~ s{\bcd \Q$W\E && }{cd / && }g;
  $t =~ s{\$\(\Q$W\E/b/random\)}{\$RANDOM}g; $t =~ s{^(tt_build \d+); (tt_build \d+)$}{$1 & $2 & wait}mg;
  $t;
}
# A door gets the tap at the head of its first line of code, on that line, so that no line has another number than the
# shell's own. A test's own stub of a door, known by its head, gets none. In a test file and its prelude six things go
# another way: the system's stat, named by its whole path, would read a real time, which is not the pinned clock's; a sleep
# started under another name must be the system's own, for a stand-in is a script and loses that name; a folder made in /tmp,
# which the fence closes, is made in the world's temp folder; what is started in the root folder, where bash can write no file
# behind a here-document, is started in the world's own, which is in no project either; bash's random number, which a test may
# write into a file it commits, is the world's next; and the two builds time-target starts at once go one after the other, so
# that their calls do.
sub tapped {
  my ($t, $path) = @_;
  if ($path =~ m{(?:^|/)((?:hooks|payload/scripts)/[^/]+\.sh)$} && substr($t, 0, 200) eq substr(untapped(slurp("$W/p/$1")), 0, 200)) {
    my $tap = "[ \"\${BASH_SOURCE[0]}\" != \"\$0\" ] || . $W/o/tap.sh; ";
    $t =~ s/^(?!\s*(?:#|$))/$tap/m; $t =~ s/\$PPID\.json/\${REC_PPID:-\$PPID}.json/g;
  }
  elsif ($path =~ m{(?:^|/)tests/[^/]+\.(?:test|prelude)\.sh$}) {
    $t =~ s{/usr/bin/stat\b}{$W/b/stat}g; $t =~ s{\b(exec -a (?:'[^']*'|"[^"]*") )sleep\b}{$1$W/b/real/sleep}g; $t =~ s{\b(mktemp -d )/tmp/}{$1$W/t/}g; $t =~ s{\bcd / && }{cd $W && }g;
    $t =~ s{(?<!\\)\$RANDOM\b}{\$($W/b/random)}g; $t =~ s{^(tt_build \d+) & (tt_build \d+) & wait$}{$1; $2}mg;
  }
  $t;
}

# ---- JSON

sub json {
  my ($v) = @_;
  return 'null' unless defined $v;
  return '[' . join(',', map { json($_) } @$v) . ']' if ref $v eq 'ARRAY';
  return '{' . join(',', map { json("$_") . ':' . json($v->{$_}) } sort keys %$v) . '}' if ref $v eq 'HASH';
  return $$v if ref $v eq 'SCALAR';   # a number, or true or false
  my $s = $v; utf8::decode($s);       # bytes that are no UTF-8 stay one character a byte
  $s =~ s/(["\\])/\\$1/g; $s =~ s/([\x00-\x1f\x7f-\x{ffff}])/sprintf '\\u%04x', ord $1/ge;
  $s =~ s/([^\x00-\x{ffff}])/my $c = ord($1) - 0x10000; sprintf '\\u%04x\\u%04x', 0xd800 + ($c >> 10), 0xdc00 + ($c & 0x3ff)/ge;
  "\"$s\"";
}
1;
