#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
perl -MCPAN::Meta::YAML <<'PERL'
use strict;
use warnings;

my $caller = CPAN::Meta::YAML->read('fleet/templates/release-please.yml')->[0];
my $job = $caller->{jobs}{release};
die "Expected binah's release workflow\n"
    unless $job->{uses} eq 'jesuisjony/binah/.github/workflows/release-please.yml@main';
die "Template must opt out of auto-merge\n" unless $job->{with}{'auto-merge'} eq 'false';

my $workflow = CPAN::Meta::YAML->read('.github/workflows/release-please.yml')->[0];
my $input = $workflow->{on}{workflow_call}{inputs}{'auto-merge'};
die "Auto-merge must default to false\n" unless $input->{type} eq 'boolean' && $input->{default} eq 'false';

my @steps = map { @{$_->{steps}} } values %{$workflow->{jobs}};
my @merges = grep { ($_->{run} // '') =~ /gh pr merge/ } @steps;
die "Expected one merge command\n" unless @merges == 1;
my $merge = $merges[0];
die "Require opt-in and a release PR\n" unless $merge->{if} eq 'inputs.auto-merge && steps.release.outputs.pr';
die "Expected squash auto-merge of the returned PR\n"
    unless $merge->{env}{PR_NUMBER} eq '${{ fromJSON(steps.release.outputs.pr).number }}'
        && $merge->{run} eq 'gh pr merge "$PR_NUMBER" --auto --squash';
PERL

if grep -q -- '--admin' .github/workflows/release-please.yml; then
  echo 'Release PRs must respect required checks' >&2
  exit 1
fi
