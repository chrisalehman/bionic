# Records one call of a door: tap.pl <world> <bash> <script> [argument …]
# It stands where the script would have started, runs the script with the same shell, arguments, streams and folder, passes
# everything through unchanged, and writes o/calls/<n>.json: the call, its answer, and the folder before and after.
use strict;
use warnings;
use World;
use Cwd ();
use Fcntl qw(:mode :seek F_GETFL F_SETFL F_SETFD FD_CLOEXEC O_NONBLOCK O_APPEND);
use POSIX ();

my ($world, $bash, $script, @args) = @ARGV;
World::enter($world);
$0 = 'bionic-tap';   # a test that looks for the script's process by its line must find one, not two
my $o = "$world/o";
my $began = Time::HiRes::time();

# A call's number and its second are taken together, so that calls started at once count for a second each, in their order.
my ($n, $clock) = World::locked('calls', sub { World::append("$o/calls.n", '.'); (-s "$o/calls.n", int((World::move(0, 1))[1])) });
my $id = sprintf '%04d', $n;
# The calls open now, but for those whose caller was killed outright with them: each says its own process.
opendir my $open, "$o/open"; my @beside = sort { $a <=> $b } grep { /^\d+$/ && kill 0, World::slurp("$o/open/$_") || 0 } readdir $open; closedir $open;
World::append("$o/open/$id", $$);
my $line = World::slurp("$o/output") =~ tr/\n//;   # how many lines the test had written when it started this
my $before = World::folder($world, qw(t h p));
my %env = %ENV;
@ENV{qw(REC_GO REC_IN)} = ($id, $id);

sub kind { my ($h) = @_; my @s = stat $h or return 'closed'; S_ISREG($s[2]) ? 'file' : S_ISFIFO($s[2]) || S_ISSOCK($s[2]) ? 'pipe' : S_ISCHR($s[2]) && !-t $h ? 'null' : 'tty' }
my @kind = (kind(*STDIN), kind(*STDOUT), kind(*STDERR));
my $one = $kind[1] ne 'null' && $kind[1] ne 'closed' && join('-', (stat STDOUT)[0, 1]) eq join('-', (stat STDERR)[0, 1]);
# From a file, what the script could read is the rest of it; to a file, what it wrote is what was added.
my @from = map { my $h = $_; my $p = sysseek $h, 0, SEEK_CUR; my $f = fcntl $h, F_GETFL, 0; $f && ($f & O_APPEND) && $h != \*STDIN ? (stat $h)[7] : int($p || 0) } \*STDIN, \*STDOUT, \*STDERR;
sub from_file { my ($r, $from) = @_; $r or return ''; seek $r, $from, SEEK_SET; local $/; my $t = <$r>; $t // '' }
sub rest { my ($h, $from) = @_; from_file(dup_read(fd_path($h)), $from) }
# The input is read here and wound back: bash's file behind a here-document has no name left to open it by.
my $input = '';
if ($kind[0] eq 'file') { while (sysread STDIN, my $b, 65536) { $input .= $b } sysseek STDIN, $from[0], SEEK_SET }
sub fd_path { my ($h) = @_; my $b = "\0" x 1024; fcntl($h, 50, $b) or return undef; $b =~ s/\0.*//s; $b }   # 50 is macOS's F_GETPATH
# A test may start its own copy of a door, with a fault planted in it: then the answer is not the shipped script's.
my ($file) = $script =~ m{([^/]+)$};
my $changed = index("\n" . World::slurp("$o/shipped"), "\n$file " . Digest::SHA::sha1_hex(World::untapped(World::slurp($script))) . "\n") < 0;
my %call = (commit => World::slurp("$o/commit") =~ s/\s//gr, test => World::slurp("$o/test") =~ s/\s//gr, n => \$n, line => \$line);

sub start_script { exec { $bash } $bash, $script, @args or do { print STDERR "$bash: $!\n"; POSIX::_exit(127) } }

# The watcher is known to its tests by its process number and its children, so it keeps the process the test started and the
# recording is made beside it. Its exit code comes from the `exit` that tap.sh gives it.
if ($script =~ m{(?:^|/)watch\.sh$} && $kind[0] ne 'pipe' && !grep { $_ eq 'pipe' } @kind[1, 2]) {
  pipe my $r, my $w; my $self = $$;
  my @paths = map { fd_path($_) } \*STDOUT, \*STDERR;
  my $kid = fork;
  if (!$kid) {
    exit 0 if fork;
    close $r; POSIX::setsid(); open my $me, '>', "$o/open/$id"; print $me $$; close $me;
    my @out = $kind[1] eq 'file' ? (dup_read($paths[0])) : (undef); push @out, $kind[2] eq 'file' && !$one ? dup_read($paths[1]) : undef;
    open STDIN, '<', '/dev/null'; open STDOUT, '>', '/dev/null'; open STDERR, '>', "$o/late.$id";
    syswrite $w, 'x'; close $w;
    while (1) {
      Time::HiRes::sleep(0.01);
      last unless kill 0, $self;
      last if -s "$o/code.$id" && `/bin/ps -o stat= -p $self 2>/dev/null` !~ /^[^Z\s]/;
    }
    my @text = map { from_file($out[$_], $from[$_ + 1]) } 0, 1;
    my $code = World::slurp("$o/code.$id");
    finish($input, \@text, $code =~ /^(\d+)/ ? (code => \($1 + 0)) : (code => undef), kept => \'true');
    exit 0;
  }
  waitpid $kid, 0; close $w; sysread $r, my $go, 1; close $r;
  $ENV{REC_CODE} = "$o/code.$id";
  start_script();
}
sub dup_read { my ($p) = @_; defined $p or return undef; open my $h, '<:raw', $p or return undef; $h }

# ---- every other door runs as a child, so its end waits until the folder after it is kept
my (@child, @mine, %temp);
for my $i (0 .. 2) {
  if ($kind[$i] eq 'pipe' && !($i == 2 && $one)) { pipe my $r, my $w; ($child[$i], $mine[$i]) = $i ? ($w, $r) : ($r, $w) }
  elsif ($i && $kind[$i] =~ /null|tty/) { open $temp{$i}, '+>:raw', "$o/out.$id.$i"; $child[$i] = $temp{$i} }
}
pipe my $guard_r, my $guard_w;
my @ignored = grep { ($SIG{$_} // '') eq 'IGNORE' } qw(HUP INT QUIT TERM USR1 USR2);
my $ended = 0; $SIG{CHLD} = sub { $ended = 1 };
my $pid = fork;
if (!$pid) {
  $SIG{CHLD} = 'DEFAULT';
  my @to = map { defined $child[$_] ? fileno $child[$_] : undef } 0 .. 2;
  for my $i (0 .. 2) { POSIX::dup2($to[$i], $i) if defined $to[$i] }
  POSIX::dup2(1, 2) if $one && defined $to[1];
  start_script();
}
# A tap that is killed outright cannot pass the signal on, so a process beside it ends the script then.
my $guard = fork;
if (!$guard) {
  $SIG{$_} = 'IGNORE' for qw(HUP INT QUIT TERM); $SIG{CHLD} = 'DEFAULT';
  close $guard_w; POSIX::close($_) for 0 .. 2; close $_ for grep { defined } @child, @mine;
  sysread($guard_r, my $b, 1) or kill 'KILL', $pid;
  POSIX::_exit(0);
}
close $guard_r;
for my $s (qw(HUP INT QUIT TERM USR1 USR2)) { next if grep { $_ eq $s } @ignored; $SIG{$s} = sub { kill $s, $pid } }
close $child[$_] for grep { defined $child[$_] && !$temp{$_} } 0 .. 2;
$SIG{PIPE} = 'IGNORE';
for (grep { defined } @mine) { fcntl $_, F_SETFL, fcntl($_, F_GETFL, 0) | O_NONBLOCK }

my @text = ('', '', ''); my ($to_script, $fed) = ('', $kind[0] ne 'pipe'); my @done = map { !defined $mine[$_] } 0 .. 2;
my ($code, $gone);
sub pass {   # what the script wrote, to where it was going
  my ($i, $bytes) = @_; $text[$i] .= $bytes;
  my $h = $i == 1 ? \*STDOUT : \*STDERR; my $at = 0;
  while ($at < length $bytes) { my $k = syswrite($h, $bytes, length($bytes) - $at, $at); if (defined $k) { $at += $k } elsif ($!{EINTR} || $!{EAGAIN}) { Time::HiRes::sleep(0.002) if $!{EAGAIN} } else { close $mine[$i]; $done[$i] = 1; last } }
}
sub draw { my ($i) = @_; my $k = sysread $mine[$i], my $b, 65536; if (!defined $k) { return 0 } if ($k == 0) { $done[$i] = 1; return 0 } pass($i, $b); 1 }
until (defined $code) {
  my ($r, $w) = ('', '');
  vec($r, fileno $mine[$_], 1) = 1 for grep { !$done[$_] } 1, 2;
  vec($r, 0, 1) = 1 if !$fed && length $to_script < 1 << 20;
  vec($w, fileno $mine[0], 1) = 1 if !$done[0] && length $to_script;
  if (!$ended) { select $r, $w, undef, 0.05 } else { ($r, $w) = ('', '') }
  if ($ended || !defined $gone) { my $k = waitpid $pid, POSIX::WNOHANG(); if ($k == $pid) { $code = $? } $ended = 0 }
  for my $i (1, 2) { next if $done[$i] || !vec $r, fileno $mine[$i], 1; draw($i) }
  if (!$fed && vec $r, 0, 1) { my $k = sysread STDIN, my $b, 65536; if (!$k) { $fed = 1 if defined $k } else { $text[0] .= $b; $to_script .= $b } }
  if (!$done[0] && length $to_script && vec $w, fileno $mine[0], 1) {
    my $k = syswrite $mine[0], $to_script;
    if (defined $k) { substr($to_script, 0, $k) = '' } elsif (!$!{EAGAIN} && !$!{EINTR}) { $to_script = ''; close $mine[0]; $done[0] = 1 }
  }
  if ($fed && !$done[0] && !length $to_script) { close $mine[0]; $done[0] = 1 }
}
close $mine[0] if defined $mine[0] && !$done[0];
for my $i (1, 2) { next if $done[$i]; 1 while draw($i) }
# What the script left unread, so the input kept is the whole of it where the writer has already ended.
unless ($fed) { my $r = ''; while (1) { vec($r, 0, 1) = 1; last unless select($r, undef, undef, 0) > 0; my $k = sysread STDIN, my $b, 65536; if (!$k) { $fed = 1; last } $text[0] .= $b } }

# A job the script left behind may still hold its output. Whoever reads that output waits for the job too, so a process
# that goes on passing it takes the tap's place there.
my @left = grep { !$done[$_] } 1, 2;
if (@left && !fork) {
  $SIG{CHLD} = 'DEFAULT'; close $guard_w; POSIX::close(0);
  for (1, 2) { POSIX::close($_) if $done[$_] && !($_ == 2 && $one) }
  while (grep { !$done[$_] } @left) { my $r = ''; vec($r, fileno $mine[$_], 1) = 1 for grep { !$done[$_] } @left; select $r, undef, undef, 1; for (@left) { draw($_) unless $done[$_] } }
  POSIX::_exit(0);
}
$text[0] = $input if $kind[0] eq 'file';
for my $i (grep { $temp{$_} } 1, 2) { $text[$i] = from_file($temp{$i}, 0); syswrite $i == 1 ? \*STDOUT : \*STDERR, $text[$i] if $kind[$i] eq 'tty'; unlink "$o/out.$id.$i" }
for my $i (1, 2) { next if $kind[$i] ne 'file' || ($i == 2 && $one); $text[$i] = rest($i == 1 ? \*STDOUT : \*STDERR, $from[$i]) }
my $signal = $code & 127;
finish($text[0], [@text[1, 2]], $signal ? (signal => \$signal) : (code => \($code >> 8)), (@left ? (left => \'true') : ()));
syswrite $guard_w, 'x'; close $guard_w; $SIG{CHLD} = 'DEFAULT'; waitpid $guard, 0;
if ($signal) { $SIG{(split ' ', do { require Config; $Config::Config{sig_name} })[$signal]} = 'DEFAULT'; kill $signal, $$; Time::HiRes::sleep(1) }
POSIX::_exit($code >> 8);

sub finish {
  my ($in, $out, %more) = @_;
  my $after = World::folder($world, qw(t h p));
  my $f = \&World::fixed;
  delete @env{grep { /^REC_/ } keys %env};
  # Of the environment only the names of environment.tsv are kept. What the others held goes to o/dropped, which is no part of a
  # recording: the recorder looks for it in all that would be kept, and goes with the world.
  my %kept = map { $_->[0] => 1 } World::fields($INC{'World.pm'} =~ s{[^/]*$}{environment.tsv}r);
  World::append("$o/dropped", join '', map { "$_=" . delete($env{$_}) . "\0" } grep { !$kept{$_} } keys %env);
  my ($door) = $script =~ m{([^/]+)$}; $door = (-e "$world/p/hooks/$door" ? 'hooks/' : 'payload/scripts/') . $door;
  %call = (%call, %more, door => $door, script => $f->($script), args => [map { $f->($_) } @args], bash => $f->($bash), cwd => $f->(Cwd::getcwd() // ''), umask => sprintf('%04o', umask), clock => \$clock,
    env => { map { $_ => $f->($env{$_}) } keys %env },
    stdin => { kind => $kind[0], id => $kind[0] =~ /closed|null|tty/ ? undef : World::keep($f->($in // '')) },
    out => { kind => $kind[1], id => World::keep($f->($out->[0] // '')) },
    err => $one ? { kind => 'out' } : { kind => $kind[2], id => World::keep($f->($out->[1] // '')) },
    # bash from 4.2 on reads the system's clock itself, which nothing here can pin.
    ($changed ? (changed => \'true') : ()),
    ($bash =~ m{^/(?:opt/homebrew|usr/local)/} ? (own_clock => \'true') : ()), before => $before, after => $after, ms => \int(1000 * (Time::HiRes::time() - $began)));
  # The calls that ran at the same time: those open when this one began, and those that began before it ended.
  $call{beside} = [map { my $b = $_ + 0; \$b } @beside, $n + 1 .. -s "$o/calls.n"];
  open my $h, '>:raw', "$o/calls/$id.new"; print $h World::json(\%call), "\n"; close $h;
  rename "$o/calls/$id.new", "$o/calls/$id.json"; unlink "$o/open/$id";
}
