#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
if grep -Ei "fromJSON[[:space:]]*\([[:space:]]*steps\." .github/workflows/release-please.yml; then
  echo "Release outputs can be empty" >&2
  exit 1
fi

merge_script=$(perl -MCPAN::Meta::YAML <<'PERL'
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
die "Expected the release PR output\n"
    unless $merge->{env}{RELEASE_PR} eq '${{ steps.release.outputs.pr }}';
print $merge->{run};
PERL
)

gh() {
  printf '%s\n' "$@"
}
export -f gh
actual=$(RELEASE_PR='{"number":42}' bash -eo pipefail -c "$merge_script")
if [[ $actual != $'pr\nmerge\n42\n--auto\n--squash' ]]; then
  echo 'Expected squash auto-merge of the returned PR' >&2
  exit 1
fi

if grep -q -- '--admin' .github/workflows/release-please.yml; then
  echo 'Release PRs must respect required checks' >&2
  exit 1
fi
