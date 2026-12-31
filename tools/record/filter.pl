# The filter of the stand-in git, which it starts as git's own long-running filter: filter.pl <world>
# What git stores must not hold the run's folder, whose name is new each time, nor what the recorder put in a script. Else a
# commit would have another name in every run, and the shell prints those names. So what goes in is stored in its fixed form
# and without the recorder's words, and what comes out gets both back.
use strict;
use warnings;
use World;

World::enter($ARGV[0]);
binmode STDIN; binmode STDOUT; $| = 1;
sub full { my ($n) = @_; my $t = ''; while (length $t < $n) { my $k = read STDIN, $t, $n - length $t, length $t; exit 0 unless $k } $t }
sub packet { my $n = hex full(4); $n ? full($n - 4) : undef }
sub packets { my @p; while (defined(my $p = packet())) { push @p, $p } @p }
sub answer { print map { sprintf('%04x', 4 + length $_) . $_ } @_; print '0000' }

packets(); answer("git-filter-server\n", "version=2\n");
packets(); answer("capability=clean\n", "capability=smudge\n");
while (1) {
  my %ask = map { /^(\w+)=(.*?)\n?\z/s } packets();
  my $t = join '', packets();
  $t = $ask{command} eq 'clean' ? World::stored(World::untapped($t)) : World::tapped(World::given($t), $ask{pathname});
  answer("status=success\n"); answer(unpack '(a65000)*', $t); answer();
}
