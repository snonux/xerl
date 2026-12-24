# Regression test for task 9j5: the XML parser keeps the root element of a
# document without child elements. Such a page used to have no root at all, and
# Content::insertrules died on it.
#
# Prints TAP by hand, as Test::More is not part of every stock Perl package.
# Run from the project root: prove t/leaf_root.t

use strict;
use warnings;

use v5.14.0;
use lib qw(.);

use File::Temp 'tempdir';

use Xerl::Page::Content;

my $path = tempdir( CLEANUP => 1 ) . '/page.xml';

# Parses $xml as the file $path and returns the root element.
sub ROOT($) {
  open my $fh, '>', $path or die "$path: $!";
  print $fh $_[0];
  close $fh;

  my $reader = Xerl::XML::Reader->new( path => $path );
  $reader->parse();

  return $reader->get_root();
}

# Describes an element with its attributes and children as a single line.
sub DESCRIBE {
  my $element = $_[0];
  return 'no element' unless ref $element;

  my $params   = $element->get_params() || {};
  my $children = $element->get_array()  || [];

  return join ' ', $element->get_name(),
    map( {"$_=$params->{$_}"} sort keys %$params ),
    map { '(' . DESCRIBE($_) . ')' } @$children;
}

my $count = 0;

sub IS($$$) {
  my ( $got, $expected, $name ) = @_;
  my $ok = $got eq $expected;

  say( ( $ok ? 'ok ' : 'not ok ' ) . ++$count . " - $name" );
  warn "#      got: $got\n# expected: $expected\n" unless $ok;

  return undef;
}

# Negative test: neither a child nor a later leaf may take over as the root.
IS( DESCRIBE( ROOT('<page lang="en"><a id="1"/><b><c/></b><d/></page>') ),
  'page lang=en (a id=1) (b (c)) (d)',
  'nested document keeps its outermost element as the root' );

my $config = Xerl::Setup::Configure->new(
  templatepath     => $path,
  xmlconfigrootobj =>
    ROOT('<site><variables><title>Test</title></variables></site>'),
);

IS( DESCRIBE( ROOT('<content type="text/plain"/>') ),
  'content type=text/plain',
  'document without children keeps its root and attributes' );

# The file still holds the leaf document from above.
my $content = Xerl::Page::Content->new( config => $config );
my $error   = eval { $content->parse(); 1 } ? 'none' : $@ =~ s/ at .*//sr;

IS( "error=$error content=" . join( '', @{ $content->get_content() || [] } ),
  "error=none content=Content-Type: text/plain\n\n",
  'page without children is rendered with its content type' );

# Printed last, so that an early exit in the tested code fails the run.
say "1..$count";
