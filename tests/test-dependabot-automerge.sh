#!/usr/bin/env bash
set -euo pipefail

root=$(git rev-parse --show-toplevel)
perl -MCPAN::Meta::YAML - "$root/fleet/templates/dependabot-automerge.yml" <<'PERL'
use strict;
use warnings;

my $workflow = CPAN::Meta::YAML->read($ARGV[0])->[0];
my $metadata = 0;
for my $job (values %{$workflow->{jobs}}) {
    for my $entry ($job, @{$job->{steps} // []}) {
        next unless exists $entry->{uses};
        my $action = $entry->{uses};
        die "Pin $action to a full commit SHA\n" unless $action =~ /\A([^\s\@]+)\@[a-f0-9]{40}\z/;
        $metadata = 1 if $1 eq 'dependabot/fetch-metadata';
    }
}
die "Missing dependabot/fetch-metadata\n" unless $metadata;
PERL
