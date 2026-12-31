# What is done with recordings once made:
#   finish.pl world <world> <kept> <test>        one test file's calls and contents go into the kept folder
#   finish.pl doors <kept> <unrecorded.tsv> [whole]   counts the recordings of each door; of a whole recording, unrecorded.tsv
#                                                must list the doors with none and no other
#   finish.pl same <a> <b> <cannot-repeat.tsv>   compares two recordings of the same test files
use strict;
use warnings;
use World;
use Fcntl qw(:flock);
use Compress::Zlib ();
use JSON::PP ();

my $what = shift @ARGV;
({ world => \&world, doors => \&doors, same => \&same }->{$what // ''} or die "finish: world, doors or same\n")->(@ARGV);

# ---- the contents: <kept>/objects holds each once, deflated; <kept>/objects.idx has a line for each, `<id> <start> <length>`
sub index_of { my ($kept) = @_; my %i; for (split /\n/, World::slurp("$kept/objects.idx")) { my ($id, @at) = split / /; $i{$id} = \@at } \%i }
sub reader {
  my ($kept) = @_; my $i = index_of($kept); open my $h, '<:raw', "$kept/objects" or die "no $kept/objects\n"; my %got;
  sub { my ($id) = @_; $got{$id} //= do { my $at = $i->{$id} or die "$kept holds no content $id\n"; seek $h, $at->[0], 0; read $h, my $z, $at->[1]; my $t = Compress::Zlib::uncompress($z); defined $t ? $t : die "$kept: content $id cannot be read\n" } };
}
sub calls_of { my ($kept, $test) = @_; map { JSON::PP::decode_json($_) } split /\n/, World::slurp("$kept/calls/$test.jsonl") }
sub numbered { my ($kept, $test) = @_; +{ map { ($_->{n} => $_) } calls_of($kept, $test) } }
sub killed_of { my ($kept, $test) = @_; +{ map { ($_ => 1) } map { split / / } World::slurp("$kept/unended.tsv") =~ /^\Q$test\E\t(.*)$/mg } }
sub in_order { sort { $a <=> $b } @_ }
sub tests_of { my ($kept) = @_; map { m{([^/]+)\.jsonl$} } sort glob "$kept/calls/*.jsonl" }

sub world {
  my ($w, $kept, $test) = @_; World::enter($w);
  my @inner; for (split /\n/, World::slurp("$w/o/inner")) { my ($n, $door) = split /\t/; push @{$inner[$n]}, $door }
  my @node; for (split /\n/, World::slurp("$w/o/node")) { my ($n, $line) = split /\t/, $_, 2; push @{$node[$n]}, World::fixed($line) }
  my @open = grep { !/^\./ } do { opendir my $h, "$w/o/open" or die; readdir $h };
  my @lines;
  for my $file (sort glob "$w/o/calls/*.json") {
    my $line = World::slurp($file); my ($n) = $file =~ /(\d+)\.json$/;
    for (['inner', $inner[$n]], ['node', $node[$n]]) { my ($k, $v) = @$_; $v or next; my $j = World::json($v); $line =~ s/\}\n\z/,"$k":$j}\n/ }
    push @lines, $line;
  }
  open my $lock, '>>', "$kept/.lock" or die; flock $lock, LOCK_EX;
  my $have = index_of($kept); my $at = -s "$kept/objects" // 0;
  open my $in, '<:raw', "$w/o/objects" or @lines == 0 or die "no contents in $w\n";
  open my $out, '>>:raw', "$kept/objects" or die; my $idx = '';
  while ($in && defined(my $head = <$in>)) {
    my ($id, $length) = $head =~ /^([0-9a-f]{40}) (\d+)\n\z/ or die "the contents of $test are broken\n";
    my $t = ''; $length == 0 or read($in, $t, $length) == $length or die "the contents of $test end early\n"; read $in, my $end, 1;
    next if $have->{$id}++;
    my $z = Compress::Zlib::compress($t, 6); print $out $z; $idx .= "$id $at " . length($z) . "\n"; $at += length $z;
  }
  # The index last, so that a making that is stopped here names no content it does not hold.
  close $out or die; World::append("$kept/objects.idx", $idx);
  # The sums the shell took of a text that holds a path of the run: fixed sum, kind, and the text it is the sum of.
  open my $sums, '>>', "$kept/sums.tsv" or die; my %s; for (split /\n/, World::slurp("$w/o/sums")) { my @f = split /\t/; my $l = join "\t", @f[1, 2, 3]; print $sums "$l\n" unless $s{$l}++ } close $sums;
  open my $h, '>:raw', "$kept/calls/$test.jsonl" or die; print $h @lines; close $h or die;
  if (my $t = World::slurp("$w/o/traced")) { open my $u, '>>', "$kept/traced.tsv" or die; print $u $t; close $u }
  if (@open) { open my $u, '>>', "$kept/unended.tsv" or die; print $u "$test\t" . join(' ', map { $_ + 0 } sort @open) . "\n"; close $u }
}

# ---- the doors

# The scripts started by name: those of the launchers' table that start the program and that no registration starts, and the
# two that have no launcher, since they put the plugin in place and take it away. An empty list would owe no recording.
sub scripts {
  my ($table, %registered) = @_;
  open my $h, '<', $table or do { print STDERR "record: the table of scripts cannot be read: $table\n"; exit 1 };
  my @named = grep { !$registered{$_} } map { /^([^#\t]+)\tprogram(?:\t|$)/ ? $1 : () } <$h>;
  @named or do { print STDERR "record: no script to count is named in $table\n"; exit 1 };
  (@named, qw(payload/scripts/setup.sh payload/scripts/remove.sh));
}
# The registrations, each named `<event>[<matcher>] <script> <arguments>`; the verbs; and the scripts started by name.
sub doors {
  my ($kept, $listed, $table, $whole) = @_;
  my $hooks = JSON::PP::decode_json(World::slurp("$kept/hooks.json"))->{hooks};
  my (@doors, @reg, %n);
  for my $event (sort keys %$hooks) { for my $group (@{$hooks->{$event}}) { for my $h (@{$group->{hooks}}) {
    my ($script, $args) = $h->{command} =~ m{^\$\{CLAUDE_PLUGIN_ROOT\}/(hooks/\S+) ?(.*)$} or die "a registration that starts no script of hooks/: $h->{command}\n";
    my $m = $group->{matcher}; my $name = $event . (defined $m ? "[$m]" : '') . " $script" . ($args eq '' ? '' : " $args");
    push @reg, [$name, $event, $m, $script, $args]; push @doors, $name;
  } } }
  my $code = World::slurp("$kept/verbs.sh"); my %verb;
  for ($code =~ /^  ([a-z|-]+)\) (?:poker_verb_\w+|if \[ "\$\{1:-\}" = --watch \])/mg) { $verb{$_} = 1 for split /\|/ }
  $verb{$_} = 1 for qw(duty interval share);
  my %script = map { $_ => 1 } scripts($table, map { $_->[3] => 1 } @reg);
  push @doors, map { "verb $_" } sort keys %verb; push @doors, 'monitor hooks/watch.sh --relay', map { "script $_" } sort keys %script;

  my $read = -e "$kept/objects" ? reader($kept) : undef; my %other;
  for my $test (tests_of($kept)) { for my $c (calls_of($kept, $test)) {
    my ($door, @a) = ($c->{door}, @{$c->{args}}); my $hit = 0;
    if ($door eq 'hooks/session-poker.sh') { my $v = $a[0] // ''; if ($verb{$v}) { $n{"verb $v"}++; $hit = 1 } }
    if ($door eq 'hooks/watch.sh' && ($a[0] // '') eq '--relay') { $n{'monitor hooks/watch.sh --relay'}++; $hit = 1 }
    if ($script{$door}) { $n{"script $door"}++; $hit = 1 }
    if (!$hit && $c->{stdin}{id}) {
      my $in = eval { JSON::PP::decode_json($read->($c->{stdin}{id})) };
      if (ref $in eq 'HASH' && defined $in->{hook_event_name} && !ref $in->{hook_event_name}) {
        my $of = $in->{hook_event_name} eq 'SessionStart' ? $in->{source} : $in->{hook_event_name} eq 'UserPromptExpansion' ? $in->{command_name} : $in->{tool_name}; $of = '' if !defined $of || ref $of;
        for my $r (@reg) {
          my ($name, $event, $m, $script, $args) = @$r;
          next if $event ne $in->{hook_event_name} || $script ne $door || $args ne join ' ', @a;
          next if defined $m && $m ne '*' && $of !~ /^(?:$m)$/;
          $n{$name}++; $hit = 1;
        }
      }
    }
    $other{$door}++ unless $hit;
  } }
  my %why = map { my ($d, $w) = split /\t/, $_, 2; ($d => $w // '') } grep { /\S/ && !/^#/ } split /\n/, World::slurp($listed);
  open my $t, '>', "$kept/doors.tsv" or die;
  print $t "$_\t" . ($n{$_} // 0) . "\n" for @doors;
  print $t "no door named: $_\t$other{$_}\n" for sort keys %other;
  close $t;
  my @none = grep { !$n{$_} } @doors; my @unsaid = grep { ($why{$_} // '') !~ /\S/ } @none;
  printf STDERR "record: %d doors: %d recorded, %d not\n", scalar @doors, @doors - @none, scalar @none;
  return unless $whole;
  my %door = map { $_ => 1 } @doors; my @wrong = grep { $n{$_} || !$door{$_} } sort keys %why;
  print STDERR "record: no recording of: $_" . (($why{$_} // '') =~ /\S/ ? " ($why{$_})" : ', and unrecorded.tsv does not say why') . "\n" for @none;
  print STDERR "record: unrecorded.tsv lists what is recorded or no door: $_\n" for @wrong;
  exit(@unsaid || @wrong ? 1 : 0);
}

# ---- the comparison

my (@FIELDS, @FILES, @TIMES, @LINES, @INPUTS, @COMMITS, @TESTS);
# The name of a commit, whole or cut short: it has both digits and letters, as a count or a word has not. $NAMES says that the
# call in hand is one where such names may differ.
my ($COMMIT, $NAMES); BEGIN { $COMMIT = qr/\b(?=[a-f]*[0-9])(?=[0-9]*[a-f])[0-9a-f]{7,40}\b/ }
sub text_of { my $t = masked(@_); $t =~ s/$COMMIT/<commit>/g if $NAMES; $t }
# A text without the fields that cannot repeat. A sum of a text goes by that text without them, and the text's length with it.
sub masked {
  my ($t, $sums) = @_;
  $t =~ s/$_//g for @LINES; for my $f (@FIELDS) { my ($re, $to) = @$f; $t =~ s/$re/my $p = $1 \/\/ ''; "$p<$to>"/ge }
  $t =~ s/(?<![0-9A-Za-z])([0-9a-f]{64}|[0-9a-f]{8}|[0-9]{5,10})(?![0-9A-Za-z])(?:([- ])([0-9]+)\b)?/my ($s, $by, $n) = ($1, $2, $3); my $of = $sums->($s); !$of ? $s . (defined $n ? "$by$n" : '') : "<sum of $of->[0]>" . (!defined $n || $n == $of->[1] ? '' : "$by$n")/ge;
  $t;
}
# Each sum of a recording as [the sum of its text without those fields, the text's length].
sub sums_of {
  my ($kept, $read) = @_; my (%id, %of); for (split /\n/, World::slurp("$kept/sums.tsv")) { my ($s, undef, $id) = split /\t/; $id{$s} //= $id }
  my $self; $self = sub { my ($s) = @_; my $id = $id{$s} or return; my $k = $NAMES ? "$s named" : $s; $of{$k} //= do { my $t = $read->($id); $of{$k} = ['itself', 0]; [Digest::SHA::sha1_hex(text_of($t, $self)), length $t] } };
}
sub same {
  my ($a, $b, $list) = @_;
  # A time of the pinned clock or, under a newer bash, of the system's, alone or in a name, how long something has gone on, and
  # the name of a commit, which holds its time.
  my $time = qr/\b20[0-9]{2}-[0-9]{2}-[0-9]{2}(?:T[0-9:]{8}Z)?|(?<![0-9])1[78][0-9]{8}(?![0-9])|\b[0-9]{1,2}:[0-9]{2} [AP]M\b|\belapsed=[0-9]+s|\b(?:[0-9]+m )?[0-9]+s\b|$COMMIT/;
  # cannot-repeat.tsv: <name> TAB <text|line|file|time|input|commit|test> TAB <pattern> TAB <reason>. In a text the first group stays and the rest goes.
  for (World::fields($list)) {
    my ($name, $in, $re) = @$_;
    if ($in eq 'text') { push @FIELDS, [qr/$re/m, $name] } elsif ($in eq 'line') { push @LINES, qr/^(?:$re).*\n/m } elsif ($in eq 'file') { push @FILES, qr/$re/ } elsif ($in eq 'time') { push @TIMES, qr/$re/ } elsif ($in eq 'input') { push @INPUTS, qr/^(?:$re)$/ } elsif ($in eq 'commit') { push @COMMITS, qr/^(?:$re)$/ } elsif ($in eq 'test') { push @TESTS, qr/^(?:$re)$/ } else { die "cannot-repeat.tsv: neither text, line, file, time, input, commit nor test: $in\n" }
  }
  my ($ra, $rb) = (reader($a), reader($b)); my ($sa, $sb) = (sums_of($a, $ra), sums_of($b, $rb)); my ($all, $bad, $loosely, %kinds) = (0, 0, 0);
  for (['commit', "$a/commit", "$b/commit"], ['made-in', "$a/made-in", "$b/made-in"]) { my ($n, $x, $y) = @$_; die "same: the two differ in $n\n" if World::slurp($x) ne World::slurp($y) }
  my %in_b = map { $_ => 1 } tests_of($b); my @both = grep { $in_b{$_} } tests_of($a);
  @both or die "same: the two share no test file\n";
  for my $test (@both) {
    # A call goes by its number. One that its test killed has no recording, and it may have ended just before that in one making.
    my ($x, $y) = (numbered($a, $test), numbered($b, $test)); my ($killed_x, $killed_y) = (killed_of($a, $test), killed_of($b, $test)); my $differ = 0;
    my $loose; my $text = sub { $loose ? text_of(@_) =~ s/$time/<time>/gr : text_of(@_) }; my $these = 0;
    for my $n (in_order(keys %{{ %$x, %$y }})) {
      my ($p, $q) = ($x->{$n}, $y->{$n}); my @why;
      if ($p ? !$q && $killed_y->{$n} : $killed_x->{$n}) { printf "%s call %d %s: not ended in the %s, for its test killed it\n", $test, $n, ($p // $q)->{door}, $p ? 'second' : 'first'; next }
      $all++; $loose = grep { "$test $n" =~ $_ } @TESTS; $these++ if $loose; $NAMES = grep { "$test $n" =~ $_ } @COMMITS;
      if (!$p || !$q) { @why = ('call') }
      else {
        push @why, $_ for grep { ($p->{$_} // '-') ne ($q->{$_} // '-') } qw(commit test door bash umask code signal), $loose ? () : qw(clock line);
        for my $k (qw(args script cwd env)) { push @why, $k if $text->(World::json($p->{$k}), $sa) ne $text->(World::json($q->{$k}), $sb) }
        for my $k ($loose || (grep { "$test $n" =~ $_ } @INPUTS) ? () : 'stdin', qw(out err)) {
          my ($i, $j) = ($p->{$k}{id}, $q->{$k}{id});
          push @why, $k if $p->{$k}{kind} ne $q->{$k}{kind} || defined $i != defined $j || (defined $i && $i ne $j && $text->($ra->($i), $sa) ne $text->($rb->($j), $sb));
        }
        for my $k ($loose ? () : qw(before after)) { my @at = tree([$ra, $sa], [$rb, $sb], $p->{$k}, $q->{$k}, ''); push @why, "$k ($at[0]" . (@at > 1 ? ' and ' . (@at - 1) . ' more' : '') . ')' if @at }
      }
      next unless @why;
      $bad++; $differ++; $kinds{(split / /)[0]}++ for @why;
      printf "%s call %d %s: %s\n", $test, $n, ($p // $q)->{door} . ' ' . join(' ', (@{($p // $q)->{args}})[0 .. 0]) x !!@{($p // $q)->{args}}, join ', ', @why;
    }
    printf "%s: %d calls, %d differ%s\n", $test, scalar keys %$x, $differ, $these ? " ($these of them without times, lines, input and folders)" : '';
    $loosely += $these;
  }
  printf "all: %d calls, %d the same, %d of them without times, lines, input and folders, %d differ%s\n", $all, $all - $bad, $loosely, $bad, %kinds ? ' in ' . join(', ', map { "$_ $kinds{$_}" } sort keys %kinds) : '';
  exit($bad ? 1 : 0);
}
# The names at which two folders differ.
my %TREE;
sub tree {
  my ($one, $other, $x, $y, $at) = @_;   # a recording is its reader and its sums
  return () if $x eq $y;
  my $key = "$x $y $NAMES"; return @{$TREE{$key}} if $TREE{$key};
  my @names; my @t = map { my ($r, $s, $id) = @$_; my %n; for (split /\n/, $r->($id)) { my ($kind, $mode, $time, $of, $name) = split / /, $_, 5; $time =~ s/\..*//; my $m = text_of($name, $s); $m .= '+' while $n{$m}; $n{$m} = [$kind, $mode, $time, $of, $name] } \%n } [@$one, $x], [@$other, $y];
  my %all = map { $_ => 1 } map { keys %$_ } @t;
  for my $name (sort keys %all) {
    my ($p, $q) = map { $_->{$name} } @t;
    next if grep { "$at$name" =~ $_ } @FILES, $NAMES ? qr{(?:^|/)\.git/(?:objects|(?:worktrees/[^/]+/)?index)$} : ();   # git's store and its index name each object by what it holds
    if (!$p || !$q) { push @names, $name . ($p ? ' (in the first alone)' : ' (in the second alone)'); next }
    if ($p->[0] ne $q->[0] || $p->[1] ne $q->[1]) { push @names, "$name (kind or mode)"; next }
    if ($p->[2] ne $q->[2] && !grep { "$at$name" =~ $_ } @TIMES) { push @names, "$name (time)"; next }
    next if $p->[3] eq $q->[3];
    if ($p->[0] eq 'd') { push @names, map { "$name/$_" } tree($one, $other, $p->[3], $q->[3], "$at$name/") }
    elsif (text_of($one->[0]->($p->[3]), $one->[1]) ne text_of($other->[0]->($q->[3]), $other->[1])) { push @names, $name }
  }
  $TREE{$key} = \@names;
  @names;
}
