#!/usr/bin/perl
# Runs the Nubrix media source listing built into MediaRemoteAdapter.framework
# (mediaremote-adapter/nubrix/NubrixMediaSources.m). MediaRemote only answers
# entitled processes, so this has to run in /usr/bin/perl, the same way as the
# upstream mediaremote-adapter.pl.
#
# Usage:
#   nubrix-media-sources.pl FRAMEWORK_PATH stream

use strict;
use warnings;
use DynaLoader;
use File::Spec;
use File::Basename;

sub fail {
  my ($error) = @_;
  print STDERR "$error\n";
  exit 1;
}

my $framework_path = shift @ARGV or fail "Framework path not provided";
$framework_path = File::Spec->rel2abs($framework_path);
my $function_name = shift @ARGV or fail "Missing function name";
fail "Invalid function name: '$function_name'" unless $function_name eq "stream";
fail "Too many arguments" if @ARGV;

my $framework_basename = File::Basename::basename($framework_path);
fail "Provided path is not a framework: $framework_path"
  unless $framework_basename =~ s/\.framework$//;
my $framework = File::Spec->catfile($framework_path, $framework_basename);
fail "Framework not found at $framework" unless -e $framework;

my $symbol_name = "nubrix_sources_stream_env";
my $handle = DynaLoader::dl_load_file($framework, 0)
  or fail "Failed to load framework: $framework";
my $symbol = DynaLoader::dl_find_symbol($handle, $symbol_name)
  or fail "Symbol '$symbol_name' not found in $framework";
DynaLoader::dl_install_xsub("main::$function_name", $symbol);

eval {
  no strict "refs";
  &{"main::$function_name"}();
};
if ($@) {
  fail "Error executing $function_name: $@";
}
