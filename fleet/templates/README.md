# Fleet templates

A fleet repo copies these files:

| Template | Copy to | What it does |
|---|---|---|
| `ci.yml` | `.github/workflows/ci.yml` | Runs `./scripts/verify.sh` on every PR and on pushes to `main`, through binah's `gate.yml`. Set `setup` to the toolchains verify needs, space-separated: `node`, `node-pnpm`, `bun`, `python`, `rust`. Node follows `.node-version` or `.nvmrc` when present. The gate fetches full history by default. Set `fetch-depth: 1` if verify only needs the latest commit. A repo whose tests require every action pinned by commit uses `gate.yml@<commit> # v1`, where the commit is binah's `v1` tag. |
| `scan-public-text.yml` | `.github/workflows/scan-public-text.yml` | Calls binah’s `public-text.yml` to scan issue and PR titles and bodies on open and edit. It also checks reopened PRs and new commits. |
| `dependabot-automerge.yml` | `.github/workflows/dependabot-automerge.yml` | Enables squash auto-merge for Dependabot minor and patch updates to `main` when every change modifies a listed manifest or lockfile. Extend the filename list for other package managers. Required checks still apply. |
| `release-please.yml` | `.github/workflows/release-please.yml` | Opens or updates release PRs on pushes to `main`. Squash auto-merge is opt-in. |
| `AGENTS.md` | `AGENTS.md` | Commands, gotchas and decisions not in the repo. Fill it only with facts you were given. |
| `CLAUDE.md` | `CLAUDE.md` | `@AGENTS.md`, so Claude Code reads the same file |
| `claude-settings.json` | `.claude/settings.json` | Runs `stop-verify.sh` as a Stop hook, denies reading `.env*` and `secrets/`, and enables pstack from its marketplace (`extraKnownMarketplaces`, `enabledPlugins`) |
| `stop-verify.sh` | `.claude/hooks/stop-verify.sh` | Runs `./scripts/verify.sh` when Claude tries to finish, with output on stderr. On failure it exits 2, so Claude keeps working. If verify still fails after one forced retry, it lets Claude stop and says so. It skips when nothing changed since the last pass, and does nothing in a repo without `scripts/verify.sh`. |

Require `public-text / public-text` only in pana and lee. Keep it informational elsewhere. GitHub runs the scan after publication. Remove flagged text immediately and rotate any exposed credentials.

The Stop hook only covers Claude Code sessions. CI remains the cross-agent check: Cursor, Codex, other agents and people all go through the same `verify` job, and a PR merges only once it is green.

Claude Code runs on the bot's machine, not in GitHub Actions or an Anthropic-hosted session, so no repo needs a Claude workflow or token. pstack is installed on that machine, or loads from `.claude/settings.json` in a folder Claude Code trusts. The marketplace key must equal the `name` in the marketplace's `marketplace.json` (`pstack-claude`). `claude -p` installs a repo's plugins in the background, so set `CLAUDE_CODE_SYNC_PLUGIN_INSTALL=1` when the first turn needs pstack.

## Configure Release Please

Set `config-file` and `manifest-file` to paths relative to the repository root. They default to `release-please-config.json` and `.release-please-manifest.json`.

Leave `auto-merge: false` for manual merges. Without the optional `token` secret, Release Please uses `github.token`. PRs it creates will never trigger the required PR workflows.

To enable squash auto-merge, enable **Allow auto-merge** in the repository settings. Store a personal access token or GitHub App token with write access to contents, issues, and pull requests in `RELEASE_PLEASE_TOKEN`. The template passes it as `token`. Set `auto-merge: true` only after checking what a release triggers in your repository. The workflow rejects a missing token and respects required checks.

If GitHub says Actions cannot create or approve pull requests, check **Settings > Actions > General > Workflow permissions > Allow GitHub Actions to create and approve pull requests**.

## Require a label for changes to selected paths

Copy binah's `scripts/check-paths-guard.sh` into your repo. Keep `fetch-depth: 0` or omit it so Git can find the merge base. Add a check to `scripts/verify.sh` for the paths you want to guard.

```bash
./scripts/check-paths-guard.sh store-build app.json 'ios/**' 'android/**'
```

In your repo's `.github/workflows/ci.yml`, add `labeled` and `unlabeled` to the `pull_request` types so CI reruns when a label changes.

```yaml
on:
  pull_request:
    types: [opened, synchronize, reopened, labeled, unlabeled]
```

The gate passes PR labels in `PR_LABELS`. Locally, the guard assumes no labels unless you set a comma-separated or newline-separated list. Set `BASE_REF` to compare against a branch other than `origin/main`.
