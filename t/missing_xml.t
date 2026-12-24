# Regression test for task 8j5: a missing XML file ends the request through
# finish_request. It never reaches the XML parser, and no half rendered page is
# left in the cache for the next request.
#
# Prints TAP by hand, as Test::More is not part of every stock Perl package.
# Run from the project root: prove t/missing_xml.t

use strict;
use warnings;

use v5.14.0;
use lib qw(.);

use File::Path 'make_path';
use File::Temp 'tempdir';

use Xerl::Page::Templates;

my %site = (
  'config.xml' => '<site><variables><title>Test</title></variables></site>',
  'content/home.xml' => '<page><content><noop>Hello</noop></content></page>',
  'templates/html5.xml' =>
    '<page><content type="text/html"><noop>%%content%%</noop></content></page>',
);

# Record which files reach the XML parser, but still parse them for real.
my @parsed;
my $parse = \&Xerl::XML::Reader::parse;
{
  no warnings 'redefine';
  *Xerl::XML::Reader::parse = sub {
    push @parsed, $_[0]->get_path();
    return $parse->(@_);
  };
}

# Renders the home page of a site which lacks the file $missing, and returns the
# outcome as a single line.
sub RENDER($) {
  my $missing = $_[0];
  my $dir     = tempdir( CLEANUP => 1 );

  make_path( "$dir/content", "$dir/templates" );
  for my $file ( grep { $_ ne $missing } keys %site ) {
    open my $fh, '>', "$dir/$file" or die "$dir/$file: $!";
    print $fh $site{$file};
    close $fh;
  }

  my $config = Xerl::Setup::Configure->new(
    hostpath        => "$dir/",
    defaulthostpath => "$dir/default/",
    cachepath       => "$dir/cache/",
    site            => 'home',
    template        => 'html5',
    outputformat    => 'html5',
  );
  my $templates = Xerl::Page::Templates->new( config => $config );

  @parsed = ();
  my $error = eval { $templates->parse(); 1 } ? 'none' : $@ =~ s/ at .*//sr;

  return join ' ', "error=$error",
    'finish=' . $config->finish_request_exists(),
    'cached=' . ( -e "$dir/cache/html5;html5;home.cache" ? 1 : 0 ),
    'parsed=' . join ',', map { s#^\Q$dir/##r } @parsed;
}

my $count = 0;

sub IS($$$) {
  my ( $got, $expected, $name ) = @_;
  my $ok = $got eq $expected;

  say( ( $ok ? 'ok ' : 'not ok ' ) . ++$count . " - $name" );
  warn "#      got: $got\n# expected: $expected\n" unless $ok;

  return undef;
}

IS( RENDER('config.xml'),
  'error=none finish=1 cached=0 parsed=',
  'missing config.xml ends the request before any parsing' );

IS( RENDER('content/home.xml'),
  'error=none finish=1 cached=0 parsed=config.xml',
  'missing content ends the request before the template is parsed' );

IS( RENDER('templates/html5.xml'),
  'error=none finish=1 cached=0 parsed=config.xml,content/home.xml',
  'missing template ends the request before the cache is written' );

# Negative test: a complete site must not be cut short.
IS( RENDER(''),
  'error=none finish=0 cached=1 '
    . 'parsed=config.xml,content/home.xml,templates/html5.xml',
  'complete site is rendered and cached' );

# Printed last, so that an early exit in the tested code fails the run.
say "1..$count";
