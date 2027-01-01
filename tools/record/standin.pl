# The stand-ins that make a recording repeat: date, sleep, touch and stat answer from the pinned clock, git takes its dates
# from it, mktemp numbers its names, random gives a test the next number for bash's own, cksum and shasum note each sum of a
# text that holds a path of the run, and sysctl, memory_pressure, iostat and df answer for a calm machine, node, npm and npx for a
# machine with none of its own, and diff is given as a file what is none. Each is a file of two lines in the world's
# folder b, first on the path, which names its world and itself in @ARGV and runs this. A call this has no answer for goes to
# the system's own program.
use strict;
use warnings;
use World;

my ($world, $me) = splice @ARGV, 0, 2;
World::enter($world);
my %REAL = (date => '/bin/date', sleep => '/bin/sleep', touch => '/usr/bin/touch', stat => '/usr/bin/stat', mktemp => '/usr/bin/mktemp', git => $ENV{REC_GIT} // World::slurp("$world/o/git"),
  cksum => '/usr/bin/cksum', shasum => '/usr/bin/shasum', sysctl => '/usr/sbin/sysctl', memory_pressure => '/usr/bin/memory_pressure', iostat => '/usr/sbin/iostat', df => '/bin/df', diff => '/usr/bin/diff');
# The name a process shows is the one it was started by: a test may know its own process by a link it made to one of these.
my $as = $0 eq "$world/b/$me" ? $me : $0;
my $piped = 0;
sub go { exec { $REAL{$me} } $as, @_ or do { print STDERR "$me: $!\n"; exit 127 } }
my $line = join ' ', @ARGV;

if ($me eq 'date') {
  go(@ARGV) if grep { /^-[a-zA-Z]*[rdjfs]/ && !/^-v/ } @ARGV;
  World::asked();
  go('-r', int(World::now()), @ARGV);
}
if ($me eq 'sleep') {
  my %unit = ('' => 1, s => 1, m => 60, h => 3600, d => 86400); my $n = 0;
  for (@ARGV) { $n += $1 * $unit{$2} if /^([0-9]+\.?[0-9]*|\.[0-9]+)([smhd]?)$/ }
  # Every program a door starts is slower under the recorder, so where a test lowers a door's deadline to a second or two, and
  # looks for what the door did before it, the deadline comes later: by as much again, but by no more than a second and a
  # half, for a test may hold the door for five seconds with a deadline of three.
  # And where a test looks again and again for what a door does, so many times and no more, its looks are three times as far
  # apart. A script of the test's own that sleeps a second, so as to be found at work, is at work for three.
  my $by = $n == 1 ?`/bin/ps -o args= -p @{[getppid]}` : '';
  my $own = $by =~ m{^\S*sh [^-\s]} && $by !~ m{\.test\.sh\b|/(?:hooks|payload/scripts)/};
  my $lasts = $n > 0 && $n eq ($ENV{BIONIC_DEADLINE_S} // '') ? $n + ($n < 1.5 ? $n : 1.5) : $n < 1 && !$ENV{REC_IN} || $n == 1 && $own ? 3 * $n : $n;
  # A sleep moves the clock when it runs to its end, whoever sleeps, and does not when it is ended before that. Two kinds do run
  # to their end, and yet how many have done so when the test looks does not repeat:
  #  - a second or less, which is one look of many. The stand-in runner of landing-line.prelude.sh sleeps a second over and over
  #    until it is ended. One second counts all the same where the test's own shell sleeps it, or, inside a door, a line given
  #    to a shell with -c that has no loop: there it is slept once, for the time to pass.
  #  - half a minute or more, which only keeps a process alive or is a door's deadline. The `sleep 600` that ql_sleeper of
  #    session-poker-5.test.sh leaves behind lives to its end where the run is slow, and is ended before it where it is not.
  my $moves = $n > 1 || ($ENV{REC_IN} ? $by =~ /^\S*sh -c / && $by !~ /\b(?:while|until|for)\b/ : $by =~ /\.test\.sh\b/);
  if (!$moves) { World::nap($n) if $n > 0 } elsif ($n < 30) { World::sleeps($n, $lasts) }
  go($lasts > $n ? $lasts : @ARGV);
}
if ($me eq 'git') {
  my $now = int World::now();
  $ENV{$_} //= $now for qw(GIT_AUTHOR_DATE GIT_COMMITTER_DATE GIT_TEST_DATE_NOW);
  my $i = 0; while ($i < @ARGV && $ARGV[$i] =~ /^-/) { $i += $ARGV[$i] =~ /^(?:-[Cc]|--(?:git-dir|work-tree|namespace|config-env))$/ ? 2 : 1 }
  # No configuration of the person's or of this Mac's is read. Where a test names none of its own, git finds the recorder's.
  $ENV{GIT_CONFIG_SYSTEM} //= "$world/o/gitconfig" unless defined $ENV{GIT_CONFIG_NOSYSTEM};
  my $verb = $ARGV[$i] // ''; go(@ARGV) if $verb eq '' || $verb eq 'config';
  if ($verb =~ /^(?:commit|commit-tree|tag|merge|notes|stash)$/) { for ($i + 1 .. $#ARGV) { $ARGV[$_] = World::stored($ARGV[$_]) if $ARGV[$_] =~ /^--message=|^-m./ || $ARGV[$_ - 1] =~ /^(?:-[a-z]*m|--message)$/ } }
  # What is stored holds no path of the run: filter.pl. A verb that prints what is stored gives the paths back.
  my $dir = $INC{'World.pm'} =~ s{/[^/]*$}{}r;
  my @with = ('-c', 'pack.threads=1', '-c', "core.attributesFile=$world/o/attributes", '-c', "filter.rec.process=/usr/bin/perl -I'$dir' '$dir/filter.pl' '$world'", '-c', 'filter.rec.required=true');
  # They stand after the test's own, so that a trace of the call begins as the test wrote it.
  splice @ARGV, $i, 0, @with; $i += @with;
  go(@ARGV) unless $verb =~ /^(?:show|cat-file|diff|diff-tree|diff-index|diff-files|log|format-patch|blame|stash|grep)$/ && !($verb eq 'cat-file' && $ARGV[$i + 1] =~ /^-[est]$/);
  open my $h, '-|', $REAL{git}, @ARGV or go(@ARGV); binmode $h; binmode STDOUT;
  my $t = do { local $/; <$h> } // ''; close $h; my $rc = $?; print World::given($t); close STDOUT; exit($rc & 127 ? 128 + ($rc & 127) : $rc >> 8);
}
if ($me eq 'touch') {
  my $rc = system { $REAL{touch} } 'touch', @ARGV;
  my ($set, @files) = (0);
  for (my $i = 0; $i < @ARGV; $i++) {
    if ($ARGV[$i] =~ /^-[a-zA-Z]*([tdA])$/) { $set = 1; $i++ } elsif ($ARGV[$i] =~ /^-[a-zA-Z]*r$/) { $i++ }
    elsif ($ARGV[$i] eq '--') { push @files, @ARGV[$i + 1 .. $#ARGV]; last } elsif ($ARGV[$i] !~ /^-./) { push @files, $ARGV[$i] }
  }
  if ($set) { for (@files) { my @s = Time::HiRes::stat($_) or next; my $r = World::real($s[9]); Time::HiRes::utime($r, $r, $_) } }
  exit($rc >> 8);
}
if ($me eq 'stat') {
  my ($at) = grep { $ARGV[$_] =~ /^-[a-zA-Z]*f$/ } 0 .. $#ARGV;
  go(@ARGV) unless defined $at && defined $ARGV[$at + 1] && $ARGV[$at + 1] =~ /%[mBca]/;
  $ARGV[$at + 1] =~ s/%([mBca])/\x01%F$1\x02/g;
  open my $h, '-|', $REAL{stat}, @ARGV or go(@ARGV);
  my $t = do { local $/; <$h> } // ''; close $h; my $rc = $? >> 8;
  $t =~ s/\x01([0-9.]+)\x02/int World::pinned($1)/ge;
  print $t; exit $rc;
}
sub next_of { my ($f) = @_; World::locked('names', sub { my $n = (-s $f // 0) + 1; World::append($f, '.'); $n }) }
if ($me eq 'random') { print 10000 + next_of("$world/o/random"), "\n"; exit 0 }
if ($me eq 'mktemp') {
  my ($dir, $prefix, $quiet, $dry, $in, @templates) = (0, undef, 0, 0);
  for (my $i = 0; $i < @ARGV; $i++) {
    my $w = $ARGV[$i];
    if ($w eq '--') { next } elsif ($w =~ /^--/) { go(@ARGV) }
    elsif ($w =~ /^-([a-zA-Z]+)$/) { my $f = $1; $dir = 1 if $f =~ /d/; $quiet = 1 if $f =~ /q/; $dry = 1 if $f =~ /u/; $prefix = $ARGV[++$i] if $f =~ /t$/; $in = $ARGV[++$i] if $f =~ /p$/ }
    else { push @templates, $w }
  }
  if (defined $in) { $_ = "$in/$_" for grep { !m{^/} } @templates }
  my $tmp = $ENV{TMPDIR} // "$world/t"; $tmp = "$world/t" if $tmp eq ''; $tmp =~ s{(.)/+$}{$1};
  @templates = (($in // $tmp) . '/' . ($prefix // 'tmp') . '.XXXXXXXXXX') unless @templates;
  # The number is the world's, or the call's own inside a call, so a job a call left running takes none from the test.
  my $call = $ENV{REC_IN} // '';
  for my $t (@templates) {
    my ($head, $x) = $t =~ /^(.*?)(X*)$/s; my $made;
    for (1 .. 1000) {
      my $n = next_of("$world/o/names$call");
      my $name = length $x ? $head . substr(('0' x length $x) . ($call eq '' ? $n : $call . sprintf('%03d', $n)), -length $x) : $t;
      if ($dry) { $made = $name unless -e $name } elsif ($dir) { $made = $name if mkdir $name, 0700 } elsif (sysopen my $h, $name, World::O_WRONLY | World::O_CREAT | World::O_EXCL, 0600) { $made = $name }
      last if defined $made || !length $x || !$!{EEXIST};
    }
    unless (defined $made) { print STDERR 'mktemp: ' . ($dir ? 'mkdtemp' : 'mkstemp') . " failed on $t: $!\n" unless $quiet; exit 1 }
    print "$made\n";
  }
  exit 0;
}
# What is read at this name, `-` or a pipe's or a device's, as a file of the world's own and as a text. No file where none can be written.
sub piped {
  my ($name) = @_; my $in = \*STDIN; $name eq '-' or open $in, '<', $name or return;
  binmode $in; my $t = do { local $/; <$in> } // '';
  my $f = "$world/o/in.$$." . ++$piped; open my $h, '>:raw', $f or return (undef, $t); print $h $t; close $h;
  ($f, $t);
}
if ($me eq 'cksum' || $me eq 'shasum') {
  my $kind = $me eq 'cksum' ? 'cksum' : 'sha256';
  my ($a) = $line =~ /(?:^| )(?:-a ?|--algorithm[ =])([0-9]+)/;
  go(@ARGV) if $me eq 'shasum' && (($a // '') ne '256' || $line =~ /(?:^| )(?:-c|--check)/);
  my @files; for (my $i = 0; $i < @ARGV; $i++) { if ($ARGV[$i] eq '-a') { $i++ } elsif ($ARGV[$i] !~ /^-./) { push @files, $ARGV[$i] } }
  my %text = map { $_ => World::slurp($_) } @files;
  unless (@files) {
    (my $f, $text{'-'}) = piped('-');
    defined $f && open STDIN, '<', $f or go(@ARGV); unlink $f;
  }
  open my $h, '-|', $REAL{$me}, @ARGV or go(@ARGV);
  my @out = <$h>; close $h; my $rc = $? >> 8;
  for (@out) { World::summed($kind, $1, $text{@files ? $files[0] : '-'}) if @files < 2 && /^([0-9a-f]+)/; World::summed($kind, $1, $text{$2} // '') if @files > 1 && ($kind eq 'cksum' ? /^(\d+) \d+ (.*)$/ : /^([0-9a-f]{64}) [ *](.*)$/) }
  print @out; exit $rc;
}
# The system's diff keeps what is neither file nor folder, such as a pipe or /dev/null, in a file in /tmp, whatever TMPDIR says,
# and the sandbox closes /tmp. So it is given a file of the world's own for each, and what it prints has the first name again.
if ($me eq 'diff') {
  my %at;
  for (0 .. $#ARGV) { push @{$at{$ARGV[$_]}}, $_ if ($ARGV[$_] eq '-' || -e $ARGV[$_] && !-f _ && !-d _) && ($_ == 0 || $ARGV[$_ - 1] !~ /^(?:-[a-zA-Z]*L|--label)$/) }
  go(@ARGV) unless %at;
  my %name;
  for my $one (sort keys %at) { my ($f) = piped($one); next unless defined $f; $name{$f} = $one; $ARGV[$_] = $f for @{$at{$one}} }
  open my $h, '-|', $REAL{diff}, @ARGV or go(@ARGV); binmode $h; binmode STDOUT;
  my $t = do { local $/; <$h> } // ''; close $h; my $rc = $? >> 8; unlink keys %name;
  $t =~ s/\Q$_\E/$name{$_}/g for keys %name;
  print $t; exit $rc;
}
# Nothing of Node is started, and what a door asked of it is noted in its recording. npm answers with one version of every
# package and a newer one of the package named here; what would change the machine is refused.
if ($me =~ /^(?:node|npm|npx)$/) {
  World::append("$world/o/node", "$ENV{REC_IN}\t" . join(' ', $me, @ARGV) . "\n") if $ENV{REC_IN};
  if ($line =~ /^(?:-v|--version)$/) { print $me eq 'node' ? "v24.0.0\n" : "11.0.0\n"; exit 0 }
  if ($me eq 'npm' && $line eq 'outdated -g --json') { print qq({"\@playwright/cli":{"current":"1.0.0","wanted":"1.1.0","latest":"1.1.0"}}\n); exit 1 }
  if ($me eq 'npm' && $line =~ /^list -g --depth=0 (\S+)$/) { print "/opt/homebrew/lib\n`-- $1\@1.0.0\n"; exit 0 }
  print STDERR "$me: not while the shell is recorded\n"; exit 1;
}
if ($me eq 'sysctl') {
  if ($line eq '-n vm.loadavg') { print "{ 1.00 1.00 1.00 }\n"; exit 0 }
  if ($line eq 'vm.swapusage') { print "vm.swapusage: total = 0.00M  used = 0.00M  free = 0.00M  (encrypted)\n"; exit 0 }
}
if ($me eq 'memory_pressure' && !@ARGV) { print "System-wide memory free percentage: 90%\n"; exit 0 }
if ($me eq 'iostat' && $line =~ /^-n0 /) { print "      cpu    load average\n us sy id   1m   5m   15m\n", "  6  4 90  1.00 1.00 1.00\n" x 2; exit 0 }
if ($me eq 'df' && $line =~ /^-P([kg])/) {
  my @n = $1 eq 'k' ? (1953125000, 976562500, 976562500, '1024-blocks') : (1862, 931, 931, '1G-blocks');
  printf "Filesystem   %s      Used  Available Capacity  Mounted on\n/dev/disk1 %d %d %d    50%%    /\n", @n[3, 0, 1, 2]; exit 0;
}
go(@ARGV);
