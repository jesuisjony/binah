# binah

The foundation of Jhonny's agent-friendly refactor and delivery stack.

- `rules.md`: the refactor rules (versioned, with a changelog). Every rule names what enforces it.
- `merge-playbook.md`: how to redo a pull request, plus the older refactor-run merge procedure, kept for reference.

Rule changes get a changelog line.
- `setup/`: the setup catalog. One process (declare parts → map to services → follow each service file) and one file per service: [github](setup/github.md), [cloudflare](setup/cloudflare.md), [railway](setup/railway.md), [cursor](setup/cursor.md), [signing](setup/signing.md), [expo](setup/expo.md), [security](setup/security.md); template [setup/_template.md](setup/_template.md), process [setup/README.md](setup/README.md).
- `bots/`: [Environment maintainer](bots/environment-maintainer.md), the Grok Bot teammate that applies and maintains the catalog. Routines live in `bots/routines/`.
- `policy/`: the branch-name regex and the lists the scripts read.
- `scripts/`: pull request checks and the bot scripts (`keep-current.sh`, `ci-babysit.sh`, `review-health.sh`, `redo-pr.sh`).
- `templates/`: the pull request template and the Expo release-check template.

## Changelog
- 2026-12-07: rules and merge playbook v6.1. The stale process sections (Cursor briefs, integration branches, stack limits, Bugbot, preflight, the old CI baseline, ratchets, the run report) are gone, and rules without a running enforcer are marked (planned).
- 2026-12-04: nothing depends on a local machine (rules 5.3). `binah-install`, the agent preflight, the git hooks and `policy/author` are retired and deleted. Every AGENTS.md carries the decisions that still matter, and `.claude/settings.json` enables pstack from its marketplace.
- 2026-12-04: `fleet/setup-repo-settings.sh` sets every fleet repo to squash-only with auto-merge and branch deletion, and makes `verify / verify` the only required check on `main`. It prints the plan and changes nothing without `--apply`.
- 2026-12-04: AGENTS.md is cut to commands, gotchas and decisions not in the repo (rules 5.1). `fleet/templates/claude-settings.json` and `stop-verify.sh` add a Stop hook that runs `./scripts/verify.sh` and denies reading `.env*` and `secrets/`. binah uses both.
- 2026-12-04: the fleet kit is cut to the minimum. CI runs `./scripts/verify.sh` and nothing else. The guard and approval jobs, `.github/guard-paths`, the automerge workflow, `fleet/merge-guarded.sh` and the unapproved-bypass check are gone, along with the Tier A, approval and ruleset requirements (rules 5.0). Fleet repos copy `fleet/templates/ci.yml`, `AGENTS.md` and `CLAUDE.md`.
- 2026-12-03: the commit-msg hook that stripped Cursor's co-author trailer and `policy/forbidden-trailers` are gone. `binah-install` and the preflight delete the old copies. Agent commits keep their AI co-author trailer (rules 4.12).
- 2026-11-02: a recovery fold passes only when `policy/backlog-recovery` on the default branch lists that pull. The label exemption was dropped because agents hold Jhonny's credentials. Adding a number there is Tier A.
- 2026-10-27: `binah-install` wires the hygiene job: one pull request one job, the pull request body check, and a current-tree secret scan. History-scanning Gitleaks stays off until that scan passes and fixtures are allowlisted.
- 2026-10-20: rules and merge playbook v4.6. Agent preflight, the branch pattern, pull request body sections, review before ready, keep-current, CI babysit, redo, and the Expo release-check template.
- 2026-10-13: added setup/signing.md (per-actor keys; connector commits are unsigned); expanded cursor.md (cloud environments) and expo.md (EAS pipeline with decision table); security.md key separation and token scopes.
- 2026-10-13: added the setup catalog (process, template, six service files) and the Environment maintainer bot.
- 2026-10-13: initial rules v4.1 and merge playbook.

## Cloud CI setup

For a Debian 13 amd64 Cloud workspace with Node 24, npm, curl, dpkg and a writable home, use this setup command as the workspace user.

```bash
bash /workspace/binah/scripts/setup-cloud-ci.sh
```

It installs pinned build tools outside the checkout, checks the PostgreSQL and rustup downloads and replaces the activation file only after smoke checks. Run `bash /workspace/binah/scripts/smoke-cloud-ci.sh` as a non-root user to test an isolated PostgreSQL instance over a private socket. The setup needs access to npm, Debian packages and the Rust distribution server. Refresh package pins and digests together when the base image or upstream packages change.

From each repository root, run `source /workspace/.cloud-dev/activate-ci.sh` before `./scripts/verify.sh`. For Davar, first set `TMPDIR` to a private directory created with `mktemp -d /var/tmp/davar.XXXXXXXX` and export it. The setup does not configure GitHub credentials or publish Cloud settings.
