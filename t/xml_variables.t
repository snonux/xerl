# Regression test for task aj5: the <variables> section of config.xml is
# optional. Without it, or with an empty one, Configure::insertxmlvars used to die
# and no page of the site could be rendered.
#
# Prints TAP by hand, as Test::More is not part of every stock Perl package.
# Run from the project root: prove t/xml_variables.t

use strict;
use warnings;

use v5.14.0;
use lib qw(.);

use File::Temp 'tempdir';

use Xerl::Setup::Configure;
use Xerl::XML::Reader;

my $path = tempdir( CLEANUP => 1 ) . '/config.xml';

# Inserts the variables of the document $xml into a config which only knows its
# site. Returns the error and all config values as a single line.
sub INSERT($) {
  open my $fh, '>', $path or die "$path: $!";
  print $fh $_[0];
  close $fh;

  my $reader = Xerl::XML::Reader->new( path => $path );
  $reader->parse();

  my $config = Xerl::Setup::Configure->new( site => 'home' );
  my $error = eval { $config->insertxmlvars( $reader->get_root() ); 1 }
    ? 'none' : $@ =~ s/ at .*//sr;

  return join ' ', "error=$error",
    map { "$_=$config->{$_}" } sort keys %$config;
}

my $count = 0;

sub IS($$$) {
  my ( $got, $expected, $name ) = @_;
  my $ok = $got eq $expected;

  say( ( $ok ? 'ok ' : 'not ok ' ) . ++$count . " - $name" );
  warn "#      got: $got\n# expected: $expected\n" unless $ok;

  return undef;
}

IS( INSERT('<root><title>hello</title></root>'),
  'error=none site=home',
  'missing variables section leaves the config as it is' );

IS( INSERT('<root><variables/></root>'),
  'error=none site=home',
  'empty variables section leaves the config as it is' );

# Negative test: a section with variables must not be skipped.
IS( INSERT( '<root><variables><name>Xerl</name>'
      . '<title>%%name%% at %%site%%</title></variables></root>' ),
  'error=none name=Xerl site=home title=Xerl at home',
  'populated variables section is inserted with its substitutions' );

# Printed last, so that an early exit in the tested code fails the run.
say "1..$count";
