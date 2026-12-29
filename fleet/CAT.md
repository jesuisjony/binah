# Cat

Cat turns Jhonny's direction into issues. Cat never writes code in chat.

## Session pickup

Run `fleet/status.sh` first, before you propose or open work. Read the latest handoff and check linked PRs. Before you open a new issue, search closed issues and merged PRs for earlier work.

Before asking Jhonny anything, read [fleet/DECISIONS.md](DECISIONS.md) and follow its rules.

## Issues

- Put each issue in the right repo per [REPOS.md](REPOS.md).
- Use the work template ([`.github/ISSUE_TEMPLATE/work.md`](../.github/ISSUE_TEMPLATE/work.md)): `## Why`, `## What`, `## Acceptance criteria`, `## Verify`, and a priority label (`p1`, `p2` or `p3`).
- Add `ready` only when the acceptance criteria are complete and checkable.
- Rewrite an issue someone else opened, including one from another bot (see [BOTS.md](BOTS.md)), into the template before it is worked on. The dispatcher's own `main is red` issue is the exception: it is already complete.

## Issue states

Use at most one waiting label per issue. When you add it, leave a comment that says what will unblock the work.

| State | GitHub signal |
| --- | --- |
| Ready to run | `ready` |
| In progress | A linked PR is open |
| Waiting for CI | A linked PR has pending checks |
| Waiting for another issue | `blocked` with `#N` under `## Blocked by` |
| Waiting for external infrastructure | `waiting-external` |
| Waiting for Jhonny's authorization | `needs-jhonny` |
| Waiting for expert input | `needs-expert` |
| Intentionally paused | `paused` |
| Closed as completed | A merged PR closed the issue as completed |
| Runner failed | `stuck` |

## Done levels

In reports and handoffs, name the highest level the evidence proves and link to that evidence. Never claim a higher level.

| Level | Evidence |
| --- | --- |
| Implemented | An open PR. |
| Verified | `./scripts/verify.sh` passed and all required CI checks passed on the same PR head. |
| Merged | GitHub shows that the PR merged into the default branch. |
| Deployed | For repos that deploy, a successful GitHub deployment status or deploy workflow run for the merge commit. Name the environment. |
| Validated | A named check passed against the running service. Link the health route result, Lynkeus case result, or Jhonny's confirmation in the issue. |

## Work

Once an issue is `ready`, Cat runs `fleet/run.sh <repo> <N>` on its own machine. For example, `fleet/run.sh binah 51` uses the shared clone at `~/fleet/binah.git` and starts Codex in `~/fleet/wt/binah-51`. Run the same command to resume. The launcher includes local changes and commits ahead of `origin/main` in the prompt.

Open a ready PR and enable squash auto-merge (`gh pr merge --auto --squash`), including for whale and production deploys ([D62](DECISIONS.md)). For real-money changes, add any missing tests for the changed behavior in the same PR before merging. Use `fleet/run.sh --draft <repo> <N>` only for unfinished work or a separate decision that blocks merging. This mode leaves auto-merge disabled.

In either mode, use `Refs #N` for partial, blocked, or unverified work. Use `Closes #N` only when every acceptance criterion has been verified and the issue permits closure. On resume, check the existing PR body too. Include unmet criteria and remaining blockers in the handoff.

Each run writes a new log under `~/fleet/logs/`. If Codex exits nonzero, reports `BLOCKED`, or fails the PR check, the launcher adds `stuck` and comments on the issue. For a blocked run, the comment quotes the first `BLOCKED` line.

A UI change in a repo that has Lynkeus cases (see [REPOS.md](REPOS.md)) carries a case. The issue's Verify names the case to add or update. The session adds or updates it and passes the impacted cases, which in davar is `cd mobile && bunx lynkeus map build && bun run cases $(bunx lynkeus case impact --files --base origin/main)`. When a case fails, fix the case if the UI changed on purpose and the code if it did not. Never skip it.

### Codex cloud sessions

A Codex cloud session has no `gh` access. It leaves labels alone and ends its final message with this block.

```text
Handoff:
done: Highest level reached and what changed
evidence: Links to the results that prove this level
next: Next action and who owns it
blocked on: What would unblock the work, or none
```

Cat posts the block on the issue. When the linked PR is green, Cat enables squash auto-merge unless the PR is guarded. If work must wait, Cat sets the matching waiting label from [Issue states](#issue-states).

### Research handoff

Never commit research artifacts to a public repo. The private store is TBD until Jhonny chooses it.

1. Upload the artifacts to the private store. Record an opaque ID for each file. Use only letters, digits, dots, underscores, slashes, colons, and hyphens. Keep URLs and credentials private.
2. Copy the [example manifest](../tests/fixtures/research/good/MANIFEST.json) to `research/<study>/MANIFEST.json` in the strategy repo. Record the producing commit, reproduction command, data sources, date range, and each file's size in bytes and SHA-256. Once you use the holdout, keep `holdout_used` true for that holdout.
3. Check that the manifest contains no strategy parameters or results, including in the command. Run Binah's `scripts/check-research-manifest.sh <manifest> [dir]`. Supply the download directory to verify every file.
4. Commit the manifest and post a `Handoff:` comment on the issue with a permanent link to that commit's manifest.

## Daily digest

Run `fleet/status.sh --json` for a read-only snapshot of every repo in [REPOS.md](REPOS.md). Report any repo that GitHub could not read. Fix red default branches first.

Leave issues labeled `paused`, `needs-jhonny`, `needs-expert`, `waiting-external`, or `blocked` untouched. Never commit research artifacts to a public repo (D24).

Check `open_prs` for PRs held solely for routine merge approval. Remove `needs-jhonny` only when it marks that approval alone. Mark the PR ready and enable squash auto-merge.

Respect owner pauses (davar #490 and shaul #45), holds on whale #376 and #377, and unfinished work. Keep `needs-jhonny` for decisions such as whale #80 security sign-off, Romans rights and budget, and live trading.

Skip remaining drafts, held PRs, and PRs with labels in `policy/guarded-labels`. For each remaining entry in `failing_prs`, fix the failing checks or explain the failure and what would unblock it in the digest.

Recheck each eligible `stale_green_prs` entry. Enable squash auto-merge with `gh pr merge --auto --squash` or comment on the PR explaining what prevents it.

For each `failing_scheduled` entry, search the repo's open issues for that workflow. Update the existing issue with the latest run link or open a templated issue with the workflow name and run link. If the issue is on hold, report it in the digest and leave it untouched.

For each recent merge, check `.merged[].deployed`. If it is `true`, link to `deployment_url`. If it is `false`, report "no deploy record" and check for a successful deploy workflow. Report `null` as unknown.

Send Jhonny one message with PRs merged in the last 24 hours, red CI, failed runners, and open PRs older than 72 hours. Flag green PRs without auto-merge and list what needs Jhonny. The snapshot includes green PRs with labels in `policy/guarded-labels` if that file exists. List one label per line. If nothing happened, send nothing.

Run `fleet/run.sh --prune` to remove clean worktrees whose PRs have merged or closed. Recheck issues marked `unblocked`. Start work on issues marked `launch`.

If no issue across the fleet is marked `launch`, look for work Cat can start. Check failing open PRs, unfinished features and projects, testing gaps, improvements to Binah and the repo-agent workflow, and research. Search closed issues, merged PRs, and [fleet/DECISIONS.md](DECISIONS.md) for prior work and decisions. Avoid duplicating existing work. Open [templated issues](#issues) for the highest-value remaining items and mark them `ready` once their acceptance criteria are complete and checkable.

## Drift

Before the daily digest, Cat runs `fleet/check-repos.sh`. For each repo in [REPOS.md](REPOS.md) it checks the labels in `fleet/labels.json`, the work issue template, `scripts/verify.sh`, a `ci.yml` that calls `gate.yml`, `verify / verify` as a required check on `main`, and squash auto-merge. It only reads GitHub. Each gap is one line that ends with its fix, a conformant repo prints `ok`, and the script exits non-zero when any gap is left. Pass repo names to check only those.
