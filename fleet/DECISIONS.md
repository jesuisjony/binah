# Fleet decisions

- Each entry allows only the operation in its Scope.
- An expired or superseded entry allows nothing.
- If no current entry covers the operation, ask Jhonny and add the answer as a new row.

| ID | Decision | Scope | Origin | Valid until | Superseded by |
| --- | --- | --- | --- | --- | --- |
| D01 | Run dispatch manually | binah: do not schedule the dispatcher or run it unattended. | 2026-12-03 [Learnings](LEARNINGS.md) | until revoked | none |
| D02 | Open ready PRs | Fleet repos: agents must open ready PRs against main and enable squash auto-merge so GitHub merges when checks pass. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D03 | Protect tests | binah: never weaken, skip, or delete tests to pass CI. Stop and report a blocking test. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D04 | Fix main first | Fleet repos: open a revert PR when main fails and suspend other merges until main passes. | 2026-12-07 [Rules](../rules.md#3-green-main) | until revoked | none |
| D05 | Merge branch updates | binah: merge the base into the head. Rebase only to restack a child after its parent merges. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D06 | Omit code comments | binah: do not add comments to code. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D07 | Use English | binah: commit content only in English. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D08 | Credit agents | Fleet repos: end agent commits with an AI co-author trailer. | 2026-12-03 [Learnings](LEARNINGS.md) | until revoked | none |
| D09 | Document failures | binah: report review findings only with a file, line, and concrete failure scenario. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D10 | Defer formal verification | Fleet repos: do not start formal verification without Jhonny's request. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D11 | Keep the kit minimal | binah: do not restore review, approval, or tier requirements. | 2026-12-04 [Agents](../AGENTS.md) | until revoked | none |
| D12 | Default to paper trading | lee: run the strategy on paper by default. | 2026-12-11 [Repos](REPOS.md) | until revoked | none |
| D13 | Keep phase changes with Jhonny | ichiro: work only in the current phase. Only Jhonny can advance it. | 2026-12-04 [Repos](REPOS.md) | until revoked | none |
| D14 | Limit Lynkeus cases | Fleet repos: add Lynkeus cases only to davar mobile. | 2026-12-07 [Repos](REPOS.md) | until revoked | none |
| D15 | Protect production | Fleet repos: agents must not access production data, production credentials, or secrets. | 2026-12-04 [Rules](../rules.md#2-off-limits) | until revoked | none |
| D16 | Let GitHub delete merged branches | Fleet repos: enable automatic head deletion so GitHub retargets stacked PRs. | 2026-12-03 [Learnings](LEARNINGS.md) | until revoked | none |
| D17 | Keep sensitive details private | Fleet repos: omit sizing amounts, addresses, and secrets from public issue and PR titles and bodies. | 2026-12-14 [Rules](../rules.md#ci-baseline-every-repo) | until revoked | none |
| D18 | Launch ready issues | Fleet repos: during the daily digest, Cat starts open ready issues without a linked open PR through fleet/run.sh. | 2026-12-13 [Rules](../rules.md) | until revoked | none |
| D19 | Opt into release merges | Fleet repos: enable squash auto-merge for Release Please PRs only when the repo opts in and requires checks. | 2026-12-16 [Rules](../rules.md#changelog) | until revoked | none |
| D20 | Auto-merge davar releases | davar: use binah's reusable Release Please workflow with squash auto-merge enabled for release PRs. Merging tags the release and updates the changelog without deploying to production. | 2026-12-16 Jhonny, Grok Bot chat Dec 16 2026 | until revoked | none |
| D21 | Auto-merge whale releases | whale: use binah's reusable Release Please workflow with squash auto-merge enabled for release PRs. | 2026-12-16 Jhonny, Grok Bot chat Dec 16 2026 | until revoked | none |
| D22 | Auto-merge whale signer PRs | whale signer PRs only: squash auto-merge when checks pass. Jhonny decided this in Refa's chat on Dec 7, 2026 and confirmed it on Dec 16, 2026. | 2026-12-16 Jhonny, Grok Bot chat Dec 16 2026 | until revoked | none |
| D23 | Keep the dispatcher parked | Fleet repos: run the dispatcher manually only. | 2026-12-16 Jhonny, Grok Bot chat Dec 16 2026 | until revoked | none |
| D24 | Leave the private research store undecided | Fleet repos: Jhonny has yet to choose a private research store. | 2026-12-16 Jhonny, Grok Bot chat Dec 16 2026 | until revoked | none |
| D25 | Use Jhonny's fine-grained PAT for releases | davar and whale release automation only: use Jhonny's fine-grained PAT stored in the `RELEASE_PLEASE_TOKEN` Actions secret. | 2026-12-16 Jhonny, Dec 16 2026 | until revoked | none |
