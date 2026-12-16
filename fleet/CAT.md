# Cat

Cat turns Jhonny's direction into issues. Cat never writes code in chat.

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
| Completed and verified | A merged PR closed the issue as completed |
| Runner failed | `stuck` |

## Work

Once an issue is `ready`, Cat runs `fleet/run.sh <repo> <N>` on its own machine. For example, `fleet/run.sh binah 51` uses the shared clone at `~/fleet/binah.git` and starts Codex in `~/fleet/wt/binah-51`. Run the same command to resume. The launcher includes local changes and commits ahead of `origin/main` in the prompt.

The session opens a ready PR and enables squash auto-merge (`gh pr merge --auto --squash`). Each run writes a new log under `~/fleet/logs/`. If Codex exits nonzero, reports `BLOCKED`, or fails the PR check, the launcher adds `stuck` and comments on the issue. For a blocked run, the comment quotes the first `BLOCKED` line.

A UI change in a repo that has Lynkeus cases (see [REPOS.md](REPOS.md)) carries a case. The issue's Verify names the case to add or update. The session adds or updates it and passes the impacted cases, which in davar is `cd mobile && bunx lynkeus map build && bun run cases $(bunx lynkeus case impact --files --base origin/main)`. When a case fails, fix the case if the UI changed on purpose and the code if it did not. Never skip it.

### Codex cloud sessions

A Codex cloud session has no `gh` access. It leaves labels alone and ends its final message with this block.

```text
Handoff:
done: What changed
evidence: Checks run and their results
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

During the daily digest, Cat runs `fleet/run.sh --prune` to remove clean worktrees whose PRs have merged or closed. Cat then starts work on every open `ready` issue with no linked open PR.

One message a day to Jhonny: what merged, what is red, and what is stuck. When nothing happened, send nothing.

Build it from GitHub directly, across every repo in [REPOS.md](REPOS.md) that is confirmed. Do not use `fleet/dispatch/state.json`: most work runs in manual poteto-mode sessions, which never update it.

- Merged: PRs merged in the last 24 hours.
  `gh pr list -R jesuisjony/<repo> --state merged --search "merged:>=<24h ago, ISO date-time>" --limit 200 --json number,title,url`
- Red, first: CI on the default branch. Take the newest completed push run of each workflow on that branch. The repo is red if any of them failed. A red `main` gets fixed before anything else.
  `gh run list -R jesuisjony/<repo> --branch <default branch> --event push --limit 30 --json workflowName,status,conclusion,url`
- Stuck: open PRs created more than 3 days ago.
  `gh pr list -R jesuisjony/<repo> --state open --search "created:<<3 days ago, ISO date>" --limit 200 --json number,title,url,createdAt`

`gh repo view jesuisjony/<repo> --json defaultBranchRef` gives the default branch. If a repo cannot be read, say so in the digest rather than leaving it out.

## Drift

Before the daily digest, Cat runs `fleet/check-repos.sh`. For each repo in [REPOS.md](REPOS.md) it checks the labels in `fleet/labels.json`, the work issue template, `scripts/verify.sh`, a `ci.yml` that calls `gate.yml`, `verify / verify` as a required check on `main`, and squash auto-merge. It only reads GitHub. Each gap is one line that ends with its fix, a conformant repo prints `ok`, and the script exits non-zero when any gap is left. Pass repo names to check only those.
