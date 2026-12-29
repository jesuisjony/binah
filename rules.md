# Agent-friendly refactoring rules (v7.17, 2026-12-29)

Versioning: MAJOR.MINOR. Bump the minor number for polish (wording, a new check, a resolved open question) and the major number for structural changes (a new or removed process stage, a changed role split). Every change gets a line in the changelog at the bottom.


Roles: Cat turns Jhonny's direction into work issues and starts each one when it is `ready`. During the daily digest, Cat starts work on every open `ready` issue with no linked open PR. Cat launches Codex with `fleet/run.sh <repo> <N>`. The prompt tells Codex to read pstack's `~/.agents/skills/poteto-mode/SKILL.md` and work on the issue. By default, the session opens a ready PR with squash auto-merge enabled (see [fleet/CAT.md](fleet/CAT.md)). If the runner exits nonzero or blocks, Cat comments on the issue with the reason and adds the `stuck` label.

Order of work: 1) codebase (data structures, algorithms, agent-friendly framework) 2) static analysis 3) rules and hooks 4) skills 5) style guide.

## General rules
1. Fix at the highest level. When an agent makes a mistake, first change the code so it can't happen, then catch it with static analysis, then add rules, hooks, or skills, and use a style guide last. (planned)
2. One approved way to do each thing. Delete tech debt rather than working around it, because agents copy whatever patterns they see. (planned)
3. Lint before cleanup. A bad pattern first gets a lint rule so it stops spreading, then gets cleaned up. Lint errors say how to fix the problem. (planned)
4. Explicit contracts at every boundary. Typed, validated data shapes, defined once and shared. (planned)
5. Enforced boundaries. Tooling checks the folder and import rules. (planned)
6. Verification is infrastructure. One fast check command, a way for agents to run and drive the app (pstack /create-verification-skill plus a feature map), and proof (tests, screenshots, video) before a PR counts as done. The required `verify / verify` check enforces this rule by running `./scripts/verify.sh`. The optional Stop hook runs the same command only in Claude Code. The verification skill and proof are (planned).
7. A short AGENTS.md from `fleet/templates/AGENTS.md`, with three sections: commands, gotchas, and decisions not in the repo. The agent fills it only with facts the prompt gives and never adds a generated overview (purpose, architecture, file layout). A hard rule goes in a hook or in CI, not in AGENTS.md. A line gets added only for a mistake that keeps happening. (planned)
8. Small PRs that keep behavior the same unless we've decided otherwise, merged as they go. Run `./scripts/verify.sh` locally and wait for green CI before merging. In reports and handoffs, link evidence for the highest [done level](fleet/CAT.md#done-levels) reached. Enforcement: auto-merge and the required `verify / verify` check on `main`.
9. Record decisions in [fleet/DECISIONS.md](fleet/DECISIONS.md). The required verify check runs `tests/test-decisions.sh` to validate the ledger and scan its public text.
10. No code comments. (planned)
11. Native stack. When one stack replaces another, parity means the same observable outcomes, never the same mechanism. Build it the new stack's way (see Stack migrations). (planned)
12. Every rule names its enforcer (a CI check, an account setting, a hook or a bot). A rule whose enforcer isn't built yet is marked (planned). Instructions alone never count as enforcement.
13. Cat runs the OpenAI Codex CLI on its own machine. Keep project instructions in AGENTS.md and checks in `scripts/verify.sh`. CI and GitHub settings enforce the rules independently of local hooks, skills, and dotfiles.
14. One issue, one outcome. The work issue fixes the outcome and its acceptance criteria before the session starts, and the session ships it as one ready PR. No "open now, fold later". (planned)

## Git and GitHub
- Branches are named `<prefix>/<name>`, where `<name>` is a short kebab-case description and the prefix matches what the PR does. One spelling per prefix:
  - `feat/` new behavior
  - `fix/` bug fix
  - `hotfix/` urgent production patch
  - `chore/` deps, config, tooling
  - `docs/` docs only
  - `refactor/` structure change, same behavior
  - `test/` tests only
  - `release/` release cut
  - `agent/` a fleet dispatcher job, named `agent/<issue>-<slug>`. Only `fleet/dispatch` creates these branches.
  Never `cursor/` or any other tool prefix (`agent/` names the dispatcher job, not a tool), and never a dot in the name. The table applies to all work (a visible change is `feat/`, not `refactor/`). Every prefix in the table is used for its own kind of change; none is a default.
- The canonical pattern is the one line in `policy/branch-name.regex`: `^(feat|fix|hotfix|chore|docs|refactor|test|release|agent)/[a-z0-9][a-z0-9-]*$`. `tests/test-policy-sync.sh` fails when this sentence and the file differ. `scripts/check-branch-name.sh` checks a name against the file, but no CI job runs it yet, so enforcement is (planned). There is no local hook.
- Agents open completed PRs ready, and enable auto-merge (`gh pr merge --auto --squash`), so a PR merges once CI is green. A ready PR starts the preview deploy where the repo has one, and for an API change the Railway staging deploy. Put the proof from any manual test in the PR body before the PR counts as done. Enforcement: auto-merge and the required `verify / verify` check on `main`.
- Under [D62](fleet/DECISIONS.md), every ready, unheld PR squash-auto-merges when `verify / verify` and all required checks pass. This includes production deploys and whale releases. Keep owner pauses and unresolved decisions in place.
- For trading, signing, balances, transfers, or broadcast changes, cover the changed behavior with tests in the same PR before merging. Live trades need Jhonny's explicit approval. Keep `WHALE_BROADCAST` off.
- Once per repo, squash is the only merge method, auto-merge is allowed, automatic head-branch deletion is on, and `verify / verify` is the required check on `main`. Enforcement: `fleet/setup-repo-settings.sh`.
- Agent commits carry an AI co-author trailer, so agent work stays distinguishable from Jhonny's own commits on the one account. Commits on branches need no signature and no particular local git setup. `main` changes only through squash merges, which GitHub makes and signs, so `main` shows Verified. Rebase-merge is never used. The trailer has no check yet (planned). The repo's squash message default is "PR title and description".
- A pull request body has non-empty `## Why`, `## What changed`, and `## How to test` sections. A change under `mobile/`, `ios/`, or `android/` (including a nested path) adds a `Phone:` line with the steps under How to test. A repo copies `templates/pull_request_template.md` to `.github/pull_request_template.md`. `scripts/check-pr-body.sh` exits non-zero when Why, What changed, or How to test has no text, but no CI job runs it yet, so enforcement is (planned).
- Before UI work, the agent runs `scripts/sync-design-files.sh` and copies the `Design files:` line it prints into the pull request body. The script checks out `*.pen` and `design/` from the base ref when this branch has not changed them, and it leaves a local design edit in place. A UI path (`*.pen`, `design/`, `*.tsx`, `*.jsx`, `*.vue`, `*.css`, `*.scss`, excluding `*.test.*` and `*.spec.*`) needs that line filled in. Enforcement: `scripts/check-pr-body.sh` (planned, as above).
- PR flow: PRs open ready directly against `main` and squash-merge into `main` through auto-merge. There is no `staging` branch. Staging is only a Railway environment. Opening a ready PR starts the Cloudflare preview workflow, whose build points at the Railway staging API (`STAGING_API_URL`). If the PR changes the API paths (`api/**` and the API's watch paths), the same event also deploys that PR's head to the Railway staging environment, in a concurrency group so only one PR holds staging at a time and the PR body says which PR staging is running. Railway's automatic PR environments are off. CI runs on every PR (`pull_request:` with no branch filter) and on pushes to `main`.
- Daily keep-current merges each open pull request's base into its head and never rebases, because a rebase drops signatures. Enforcement: `scripts/keep-current.sh`, procedure in `bots/routines/keep-current.md`.
- Replacing a pull request follows merge-playbook.md section 10. Open the replacement, link it, close the old pull request, and delete the branch when nothing still uses it. Enforcement: `scripts/redo-pr.sh`.

## Repo review (before any refactor)
Inventory of the structure, data structures and contracts, algorithm hot spots (churn x size), competing patterns, import graph and cycles, current static analysis setup, tests and verification, AGENTS.md and docs, whether the dev environment comes up cleanly, past GitHub CI failures (gh run list and the failure logs), and the history of agent mistakes (pstack /correct, /why), and the CI inventory (each check's job, median time, required or not, overlap). It also asks, without scoring it: could agents rewrite this repo hands-off and prove what users see is identical, and what blocks that? The output is one report with an agent-readiness score.

Lauren's recipe on top: run /recall over past agent transcripts and /architect (alongside /correct) over past commits. Agents settle open questions by prototyping and checking real data, not by asking Jhonny.

## CI baseline (every repo)
- CI is binah's reusable `.github/workflows/gate.yml`. Its one job, `verify`, runs the repo's `./scripts/verify.sh`, and the `setup` input picks the toolchain. Fleet repos copy `fleet/templates/ci.yml` (workflow `ci`, on `pull_request` and on pushes to `main`, calling `gate.yml@main`) and the other files [fleet/templates/README.md](fleet/templates/README.md) lists. The required check on `main` is `verify / verify`. Enforcement: `fleet/setup-repo-settings.sh`. If `main` is red, fix it first.
- `gate.yml` checks out one commit. A repo sets `fetch-depth: 0` only when its verify needs git history. No CI job scans git history for secrets.
- Keep sizing amounts, wallet addresses, private keys, seed phrases and API keys out of public issue and PR titles and bodies. The `public-text` workflow runs `scripts/check-public-text.sh` after publication. Require `public-text / public-text` only in pana and lee. Keep it informational elsewhere.
- binah ships `scripts/check-branch-name.sh`, `scripts/check-pr-body.sh`, `scripts/check-one-pr.sh`, `scripts/check-secrets.sh` (current tree only, never git history), `scripts/check-guardrails-alone.sh` and `scripts/check-agent-layout.sh`, each tested by binah's own `./scripts/verify.sh`. No fleet CI job runs them yet, so a rule that names one of them as its enforcer is (planned).
- CI babysit starts one fix agent per failing pull request or per failing `main` commit. Two failed jobs on the same pull request and the same commit are one task. A branch with no open pull request is ignored. The claim is written before the agent launches. Enforcement: `scripts/ci-babysit.sh`, procedure in `bots/routines/ci-babysit.md`.
- A gate change ships with a test of the gate. Enforcement: binah's `./scripts/verify.sh` runs every `tests/test-*.sh`.

## Verification setup (before any refactor)
Every repo gets this in its first setup PR, before refactoring starts.
- Verification skill: generated with pstack `/create-verification-skill` (launch, doctor, drive, evidence, cleanup), committed in the repo.
- Feature Map: `feature-map.md` lists the main features and how to check each one. Start with 3 to 5 features and add each feature as it gets refactored.
- Control CLI: one CLI per app with small, focused subcommands, such as `doctor` (check the setup), `start`/`stop`, `drive` (click, call or type), `state` (read what the app shows), `evidence` (screenshots, logs, responses) and `reset` (back to a clean state). Output is short and readable by agents. Drivers by stack: Chrome DevTools protocol for React web, HTTP for Hono, a terminal session for the Python worker, Maestro for React Native (test on the first repo). pstack doesn't ship a control CLI, so the agent builds it.
- Proof: a PR isn't done until it includes evidence from the control CLI for the features it touches.
- iOS and Expo repos: once a Mac "My Machines" worker exists (started with `agent worker --computer-use start`), the verification skill's drive step uses Cursor Computer Use to tap through the app in the iOS Simulator, and each PR includes simulator screenshots or video as proof. davar's deferred iOS simulator command is un-deferred then. Until a Mac worker exists, it stays deferred. Enforcement: the verification skill and the PR proof (planned until the worker exists).
- Optional, in repo review: for repos with state-machine-like flows (sign-in, sync, payments), run pstack `/statechart` and put the Mermaid diagram in the Feature Map. This is not formal verification, which stays declined except where Jhonny asks for it (`.agents/skills/keep-current-branch-safety`, for the keep-current sweep).

## pstack
Every code change goes through a PR. Code changes and complex tasks go to a Codex CLI session that Cat starts with poteto-mode on the work issue (see Roles). Small changes (docs, config tweaks, one-line fixes) may be made directly by any of Jhonny's bots, still through a PR when they touch code. Inside poteto-mode, these skills are still applied by name: /create-verification-skill and /maintain-verification-skill (setup, then after feature changes); /correct, /how and /why (repo review, and whenever Jhonny repeats a correction twice); /architect (before contract or framework changes); /blast-radius and /interrogate (before opening a risky PR); /tdd (every bug or CI fix); /no-comments; /setup-pstack once (models per role); /ketchup (Jhonny's catch-up, typed only); /reflect then /automate-me to grow a `jhonny-mode`. Skip the autopilot and shipping playbooks. Enforcement: Cat starts every session with poteto-mode (see [fleet/CAT.md](fleet/CAT.md)).

## Default stack for new projects
React Native (mobile), React (web), Hono on Bun (server), shared Zod schemas package, and Python as a separate data worker behind a typed contract.

## Reference blueprint (Lauren Tan's host-backed feature model)
This is not a fixed folder layout. We adapt it to each repo after reviewing it, but the principles hold everywhere.

Concepts:
- Feature: one owned folder per feature.
- Entrypoint: one view a user can open.
- Transcript card: a body owned by the feature, for one entry type.
- Host: always-on behavior behind a type contract.
- Client: one writer, with durable renderer state behind hooks and commands.

Host-backed feature blueprint:
1. Feature UI: features/<name>, workspace/entrypoints.ts, workspace/view.ts. Thin React components that only read hooks.
2. Client: client/<name>-store.ts, a source adapter, a named hook plus command. It owns the local replica.
3. Shared edge: shared/<name>-rpc.ts via declareRpcEdge, with typed arguments and failures. Both processes import it.
4. Host extension: extensions/<name>/ with extension.ts, api.d.ts, service, and test. It owns durable behavior.

Principles we carry to every stack: one folder per feature, one writer for each piece of state, a typed shared contract at every process or service boundary, UI that only reads, durable behavior that lives in a tested service, and import rules enforced by tooling. For Hono + React/React Native + Python, the shared edge is the Zod schemas package plus the Hono typed client, and the host is the Hono service or the Python worker.

## Stack migrations (old stack to new stack)
Applies when one framework or runtime replaces another, for example Rails to Hono on Bun. Everything below is how the agents carry it out.
- Parity is defined by observable outcomes, never by mechanism: routes, request and response contracts (method, path, status, JSON shape, headers clients rely on), stored data, features, user-visible behavior, and the ability to reset the test environment. How the old stack produced them doesn't matter.
- Build with the new stack's own idioms, data structures and algorithms. Before porting any old mechanism, name the outcome it produces for a user, a client or an operator. Port that outcome the new stack's way, and drop the mechanism if the new stack or the platform already provides the outcome or nobody needs it. Examples for Rails to Hono on Bun: Bun's native `.env` loading instead of a recreated dotenv load order; Hono middleware (secure headers, CORS, a small host check) or the edge (forced HTTPS at Cloudflare) instead of Rails' SSL and host-authorization config; the platform's scheduled triggers instead of a recreated job runner; settings named for what they do instead of `RAILS_*` names.
- No old-stack names, file layouts or dev-mode behaviors in the new stack (env var names, setup scripts, environment folders, boot sequences) unless an external contract requires them, such as a deploy platform or a client that reads that exact name. Then it's one explicit compatibility shim, in one file, with a removal issue, listed in the PR body. This is the only exception to the no-shims rule in Autonomy 1.
- Dropping a mechanism is a recorded decision. Dropping an outcome a user can see is a behavior change (Autonomy 1).
- Retirement checklist. The old stack is deleted only when each item is proven with a test or control CLI evidence against the new stack:
  1. Contracts: every route a client calls answers with the same method, path, status codes and JSON shape (a parity test that fails on any missing route).
  2. Features: every Feature Map entry passes through the control CLI.
  3. Data: everything the old stack stored (rows, encrypted fields, files) is readable by the new stack, proven on a copy of the data.
  4. Environments: development, test and production each start from documented settings in the new stack's own form, and a missing required setting stops boot with a clear message.
  5. Test environment: one command resets it to a known state with seed data.
  6. Scheduled work: each recurring job's outcome happens on schedule on the new platform, shown by a run log.
  7. Flags: every feature flag a user can notice has the same default and effect.
  8. Security outcomes: HTTPS only, the same allowed hosts and origins, the same sign-in and session behavior, wherever it's enforced (middleware or edge).
  9. Old-stack names: the `legacy-names` count is zero, or each remaining match is a listed shim with a removal issue.
  An old mechanism with no outcome on this list is dropped, not ported.
- Enforcement (planned): a `legacy-names` ratchet check scans the new stack's folders for old-stack names and mechanisms, with a pattern list per migration set in the work issue (for Rails: `RAILS_`, `RACK_ENV`, `bin/rails`, `bin/setup`, `config/environments`, `database.yml`, `ActiveRecord`, `Rails.`). Its baseline starts at zero, so a new match fails the PR. A PR that introduces an old-stack name or mechanism raises the baseline and says in its body which outcome and which external contract need it.

## Skills
- Committed skills follow the agentskills.io format (`name` and `description` frontmatter, plus a `compatibility` field when they need software or network access). They live only in `.agents/skills/<name>/SKILL.md` with a frontmatter `name` equal to the folder. If present, `.claude/skills` must be a tracked relative symlink to `../.agents/skills`, and nothing is committed under `.cursor/skills`, `.github/skills` or `.codex/skills`. Neither `.agents/` nor AGENTS.md holds a home path such as `/Users/<name>/`. Enforcement: `scripts/check-agent-layout.sh` (planned, see CI baseline).
- A third-party skill outside pstack is installed only after Jhonny reviews its scripts and network calls. (planned)

## Preview deploys (repos with a hosted site)
Applies only when the repo has a site on Cloudflare, Vercel, Netlify, or a similar provider.
- Automatic previews are turned off once per repo, not per PR. On Vercel that's `git.deploymentEnabled: false` in vercel.json (committed by the agent). On Cloudflare it's preview branch deployments set to none (Pages) or non-production branch builds off (Workers Builds), in the dashboard. On Netlify it's Deploy Previews set to none.
- A GitHub Actions workflow deploys the preview with the provider's CLI when a ready PR opens (`opened`, `ready_for_review`) and on later commits to it (`synchronize`). Drafts and fork PRs never deploy. A concurrency group per PR with cancel-in-progress makes a newer deploy cancel the older one.
- The agent waits for the preview deploy before merging only if the repo's end-to-end tests run against the preview.
- The provider's deploy token lives in a GitHub secret, scoped to previews where the provider allows it.
- A work issue may ask for Cloudflare preview work: turning off automatic previews, setting up the preview workflow, creating a preview-scoped deploy token, or reading build logs. The issue names the change, and the agent reports it with proof (a screenshot or the API response). Agents never change production settings, production deploys, custom domains or DNS, and never delete projects. (planned)
- `railway-staging.yml`: on `opened`, `ready_for_review` and `synchronize` of a ready PR that touches the API paths, `railway up --service <svc> --environment staging` with `RAILWAY_TOKEN` (a project token scoped to staging), then waits for the health route. It never touches production.

## Autonomy

### 1. Pin behavior first (follows pstack's refactoring playbook and its test-behavior principle)
- Pin the contract, not the internals. Before moving structure, write characterization tests, snapshots, or an equivalence harness at the level users see: public API, routes, UI flows, worker inputs and outputs. Type checks and lint don't count as a pin. Pin tests live in a marked place (for example tests/pins/ or *.pin.test.*).
- A refactor PR changes structure, never behavior. It can't change what a pin asserts. It can move pins along with the code.
- A refactor PR can delete or rewrite tests that only protect implementation details: tests that would still pass if every imported function returned undefined, or that assert internal calls, constants, or file layout. Each one is listed in the PR body with the reason.
- When an API is replaced, migrate every caller, delete the old API, and update tests to the new contract in the same wave (pstack: migrate callers, then delete legacy APIs). No compatibility shims, except the single external-contract shim allowed in Stack migrations.
- An intended behavior change (feature, bug fix, deprecation) goes in its own PR, labeled as a behavior change. It updates or deletes the matching pins and says why.
- If a refactor uncovers a bug, ship the refactor against the current, buggy behavior first, then fix the bug in a separate PR.
- Enforcement (planned): a `pins-untouched` check fails a refactor PR that edits or deletes pin assertions.

### 2. Off limits
- Agents do not touch production data, production credentials, or secrets.
- Keep these out of the agent's machine rather than relying on instructions. GitHub secret scanning and push protection are on. In Claude Code, the optional `fleet/templates/claude-settings.json` also denies reads of `.env*` and `secrets/`. Denying deploys, remote DB commands and force-push is (planned).

### 3. Green main
- If `main` goes red, the first action is a revert PR, and nothing else merges until it's green. Enforcement: `scripts/ci-babysit.sh` starts a fix agent for a failing `main` commit.

### Open questions for the first test repo
- What counts as a good-enough pin per stack (render snapshots plus one end-to-end flow for React and React Native, request replay for Hono, golden files for Python)? Seed 5 deliberate behavior changes and count how many the pins catch.
- Preview deploys: provider token scope, and whether the e2e suite needs the preview.

## Changelog
- 7.17 (2026-12-29) D62 extends squash auto-merge to production PRs and supersedes the routine approval hold in 7.14.
- 7.16 (2026-12-27) Cat keeps partial work linked and only requests issue closure after verified acceptance.
- 7.15 (2026-12-27): Act on stale green PRs and repeated scheduled workflow failures in the daily digest. Record design choices and alternatives in issue handoffs.
- 7.14 (2026-12-24): Use `fleet/run.sh --draft <repo> <N>` to hold a PR for merge approval with auto-merge disabled.
- 7.13 (2026-12-23): Cat checks failing open PRs in the daily digest and queues work when no issue is marked `launch`.
- 7.12 (2026-12-20): `fleet/run.sh` checks for `codex` on PATH and a readable poteto-mode skill before it creates a log.
- 7.11 (2026-12-16): The Stop hook reruns verification after untracked renames and successive binary edits.
- 7.10 (2026-12-16): Cat reports the highest level supported by evidence and checks recent merges for successful deployments.
- 7.9 (2026-12-16): Research sessions keep artifacts private and link the public manifest in the issue handoff.
- 7.8 (2026-12-16): Cat uses `fleet/status.sh` for session pickup and the daily digest. Local Codex sessions leave a handoff on the issue.
- 7.7 (2026-12-16): Cat and other bots consult the decision ledger before asking Jhonny. Verification checks each row and scans the ledger for sensitive text.
- 7.6 (2026-12-16): Fleet repos can use the shared Release Please workflow and opt into squash auto-merge with required checks.
- 7.5 (2026-12-16): The required `verify / verify` check enforces rule 6. The Claude Code hook, settings, and skills link are optional.
- 7.4 (2026-12-16): Cat uses one waiting label per issue and reserves `stuck` for runner failures. The runner posts the first `BLOCKED` line on the issue.
- 7.3 (2026-12-14): Fleet repos can require a PR label for changes to selected paths. The gate passes PR labels and fetches full history by default.
- 7.2 (2026-12-14): The public-text check flags sensitive issue and PR text. Only pana and lee should require it.
- 7.1 (2026-12-14): Cat uses `fleet/run.sh` to share a bare clone across issue worktrees, resume unfinished jobs and prune clean worktrees during the daily digest.
- 7.0 (2026-12-13): Cat runs the OpenAI Codex CLI, picks up unclaimed ready issues during the daily digest, and marks failed or blocked runs as stuck. Verification now checks the rules version and changelog for changes to rules.md, fleet/CAT.md, fleet/REPOS.md, and fleet/templates/.
- 6.1 (2026-12-07): removed the sections that described the process 5.0 to 6.0 already dropped: Refa's Cursor briefs and Cursor writing the code, Merging (integration branches, stack limits, restack), Bugbot and `bugbot-trigger.yml`, Preflight, the long CI baseline (`hygiene`, fast and slow tiers, file-size ratchet), Cursor native features, the Autonomy ratchets and the run report. CI baseline now says what runs: `gate.yml`'s one `verify` job and the required `verify / verify` check. Rules without a running enforcer are marked (planned). The skills-layout rule moved to a Skills section. The merge playbook is kept for redo and as a reference.
- 6.0 (2026-12-04): Cat starts the work. After opening an issue, it runs `claude -p "/pstack:poteto-mode work on <repo>#N ..." --permission-mode auto` on its own machine, and the PR opens ready with auto-merge. Removed the `@claude` workflow template and every repo's `claude.yml`, with the `CLAUDE_CODE_OAUTH_TOKEN` secret it needed. `fleet/setup-repo-settings.sh` removes `required_signatures` from each `main` ruleset, because agent commits on branches are unsigned.
- 5.4 (2026-12-04): agents open PRs ready, never as drafts, and enable auto-merge. Fleet repos may pin binah's `gate.yml` by commit with a `# v1` comment (tag `v1`). The `@claude` workflow template installs pstack through the action's `plugin_marketplaces` and `plugins` inputs.
- 5.3 (2026-12-04): nothing depends on a local machine (general rule 13). Retired: `scripts/binah-install` and the policy-kit install, `scripts/agent-preflight.sh` and its skill, the `.githooks` hooks, `policy/author`, and Jhonny's `~/.claude/jhonny-rules.md`. Their rules that still matter are Decisions in every repo's AGENTS.md, including never weakening, skipping or deleting a test to make CI pass. Commits on branches no longer need a signature; squash merges on `main` are signed by GitHub. Each repo's `.claude/settings.json` declares the pstack marketplace and enables `pstack@pstack-claude`. The dispatcher reads its token from `DISPATCH_TOKEN` before the token file.
- 5.2 (2026-12-04): dropped the prose rule to run `scripts/handoff-check.sh` before reporting done. `./scripts/verify.sh` (in the Stop hook) and CI cover it. The script stays.
- 5.1 (2026-12-04): AGENTS.md holds only commands, gotchas and decisions not in the repo, filled from facts the prompt gives, with no generated overview. Hard rules move to hooks and CI. Fleet repos copy `fleet/templates/claude-settings.json` and `stop-verify.sh`, a Stop hook that runs `./scripts/verify.sh`.
- 5.0 (2026-12-04): the process layers are gone, because Jhonny wants the minimum, which is correct code and passing checks. Removed Tiers A, B and C, the `tier-a` label, `guard-paths` and the `guard` job, the `approval` job and the PR approver, the aggregate `gate` job, auto-merge and `automerge.yml`, admin bypass, `fleet/merge-guarded.sh`, and every ruleset and required-check requirement. binah's reusable `gate.yml` has one job, `verify`, which runs the repo's `./scripts/verify.sh`. Fleet repos copy `fleet/templates/ci.yml`. Done means `./scripts/verify.sh` passes locally and CI is green, and the owning agent squash-merges then.
- 4.14 (2026-12-03): `agent/` joins the branch prefixes, for fleet dispatcher jobs only (`agent/<issue>-<slug>`). Without it, the pre-push hook and `hygiene` reject every dispatcher push.
- 4.13 (2026-12-03): automatic head-branch deletion is on. A probe showed GitHub retargets a stacked child when auto-delete removes its merged parent, and closes the child when the branch is deleted with `git push --delete`. With deletion off, #21 merged into the already merged `feat/fleet-kit` and never reached `main`. The `gate` workflow also runs on pushes to `main`, where it requires only `verify`.
- 4.12 (2026-12-03): binah no longer strips any co-author trailer. The commit-msg hook and `policy/forbidden-trailers` are gone, and `binah-install` and the preflight delete the old copies. `tests/test-ai-trailer.sh` fails if a no-trailer rule comes back.
- 4.11 (2026-12-03): agent commits carry an AI co-author trailer so agent work is distinguishable on the one account. `guard-paths` ships in binah's reusable `gate` workflow as the Tier A enforcement; a red guard blocks auto-merge and Jhonny merges with admin bypass after review. The owner account is `jesuisjony` (id 60485595).
- 4.10 (2026-11-11): Refa resolves a Bugbot thread the owning agent left open, but only when the thread already records a decision and only in `jesuisjony` repos. It never resolves threads for another owner. This answers the open question of who resolves Bugbot threads after a fix.
- 4.9 (2026-11-07): one tool-neutral skills tree. Skills live in `.agents/skills`, `.claude/skills` links to it, `binah-install` writes the agent-preflight skill there and refuses a `.claude/skills` directory or tracked `.cursor/skills` files, and `scripts/check-agent-layout.sh` runs in pre-push and `hygiene`. Preflight sets `push.default` to `current`. `scripts/handoff-check.sh` ships with the kit.
- 4.8 (2026-11-04): `binah-install` wires the hygiene job. One pull request, one job (`scripts/check-one-pr.sh`) fails a later merge into an open pull, fails when stack depth is over 2 (`stack depth 3 is over the limit of 2`), and fails when this pull is the 6th or later open pull (`pull #N is the 6th open pull; the limit is 5`). A recovery fold passes only when `policy/backlog-recovery` on the default branch lists that pull. The label exemption was dropped because agents hold Jhonny's credentials. Adding a number to that file is Tier A (editing guardrail files). Pull request body (`scripts/check-pr-body.sh`) and the current-tree secret scan (`scripts/check-secrets.sh`) are required enforcers. History-scanning Gitleaks stays off until that scan passes and fixtures are allowlisted.
- 4.8 (2026-11-04): integration branch names are read from `policy/integration-branches` (one exact name or glob per line, numbered `refactor/run-<nn>` names when the file is missing).
- 4.8 (2026-11-04): `binah-install --check` rejects `fetch-depth: 0` on the hygiene job's checkout, including a checkout written outside the binah hygiene block.
- 4.8 (2026-11-04): formal verification stays declined except where Jhonny asks for it; the keep-current sweep has a formal check.
- 4.8 (2026-11-04): hygiene runs its gates from a checkout of the default branch, and `guard-paths` is marked planned because binah does not ship it.
- 4.8 (2026-11-04): guardrail changes ride alone (`scripts/check-guardrails-alone.sh`).
- 4.8 (2026-11-04): `binah-install` refuses a hygiene job it cannot edit and leaves the workflow unchanged.
- 4.8 (2026-11-04): `binah-install --check` requires the binah block to match what this binah writes, and fails a job-level `if`, `continue-on-error`, a workflow with no `pull_request` trigger, or no checkout before the block.
- 4.8 (2026-11-04): keep-current rereads open pull requests before each delete, and the delete fails if the branch moved.
- 4.7 (2026-11-02): iOS Simulator proof via Computer Use once a Mac worker exists; agentskills.io format for committed skills and Tier A for third-party skills; monthly prune of AGENTS.md and skills; optional /statechart in repo review; Tier A approval covers one commit (resolves the fix-push open question); PR body answers how it was tested and how to revert; Orchestrate playbook for full-refactor Projects.
- 4.6 (2026-10-20): agent preflight before the first commit; canonical branch pattern in `policy/branch-name.regex`; pull request body sections and design-file sync; review before ready, with `review-health.sh`; keep-current and CI babysit; redo procedure; Expo release-check template.
- 4.3 (2026-10-14): A PR stays a draft while it is in development, so preview and deploy workflows do not run on every push. Mark it ready when it is ready for manual testing. This is not pstack's rule to open every PR ready. In a repo governed by these rules, this rule wins.
- 4.5 (2026-10-20): file-size ratchet in `hygiene`; /recall and /architect in repo review, settle questions by prototype and data; /sharpen on briefs and /in-your-own-words before full refactors; mechanical-thread model chosen by plan.
- 4.4 (2026-10-14): code changes go through PRs; code and complex tasks go to Cursor /poteto-mode; small changes may be done directly by the bots.
- 4.3 (2026-10-14): code tasks run through /poteto-mode; named pstack skills still apply inside it.
- 4.2 (2026-10-13): PRs go draft, then ready, then `main`. No `staging` branch. Staging is a Railway environment only.
- 4.1 (2026-10-13): after davar #320. No checks or rulesets on `staging`; `gate` is required on `main` only and CI runs on every PR. New PR flow: draft, then ready deploys the Cloudflare preview against Railway staging and, for API changes, deploys the PR to Railway staging (one PR at a time); Railway PR environments off. All AGENTS.md prefixes are used by type; the brief names the branch and the agent renames first (no dashboard default). Cloudflare Git integration stays for production; only its preview builds are turned off.
- 4.0 (2026-10-13): after the davar post-v2 review (25 PRs, 28% closed unmerged, stack depth 8, 5 CI-fix PRs on the promotion). Every rule names its enforcer; budgets up front; new Preflight and CI baseline sections (one required `gate`, `hygiene` job for branch/signature/trailer, no branch filters, concurrency, caches, duplicate-code ratchet, Bugbot trigger Action); branch prefixes apply to refactor runs too, dashboard prefix and rename step; the cloud-agent trailer is stripped by hook and rejected by CI; integration branches get main's CI; gh is read-only and the PR tool is the write path; link-only artifacts, models by task, wake budget; time-to-rewrite question; inconclusive reporting and a run scorecard; pstack usage map.
- 3.3 (2026-10-08): agent triggers Bugbot on ready and resolves each finding with a decision.
- 3.2 (2026-10-07): Bugbot is manual only (Run only when mentioned). Agents comment `bugbot run` once when a code PR goes ready; docs-only PRs skip Bugbot.
- 3.1 (2026-10-07): backlog recovery folds each stack into its bottom PR and runs Bugbot only on those; small standalone PRs merge on green CI without Bugbot.
- 3.0 (2026-10-07): merging reworked after the first run (35 PRs, none merged, chains up to 9 deep). PRs squash-merge once open, green and reviewed: the owning agent merges until the repo has the auto-merge setup, then GitHub auto-merge does; Tier A PRs wait on Jhonny's label. A brief may name an existing branch as the integration branch. Merge as you go, one integration branch per run, limits of stack depth 2 and 5 open PRs, a written merge playbook (merge-playbook.md) with backlog recovery and end-of-run metrics. New Stack migrations section: parity by outcomes, the new stack's own idioms, an outcome-based retirement checklist, and a `legacy-names` ratchet.
- 2.10 (2026-10-07): Cursor has access to Jhonny's Cloudflare account; briefs can hand Cloudflare preview setup to it, while production, domains, DNS and deletions stay Tier A.
- 2.9 (2026-10-07): every agent commit is signed with a dedicated agent SSH signing key on the owner's account and must show Verified; replaces the outdated "Cursor Agent" authorship note.
- 2.8 (2026-10-07): branch prefixes by PR type (feat, fix, hotfix, chore, docs, refactor, test, release), one spelling each, for all work outside a refactor run, written into AGENTS.md and enforced by a CI branch-name check.
- 2.7 (2026-10-07): every branch in a refactor run is named `refactor/<name>`, never `cursor/`; briefs set the branch name.
- 2.6 (2026-10-07): added the verification setup step: verification skill, Feature Map, a control CLI with focused subcommands per app, and proof in every PR.
- 2.5 (2026-10-07): bugbot.yaml turns PR summaries off to match Jhonny's personal setting.
- 2.4 (2026-10-07): Cursor commands decided per stage (see cursor-commands.md). PRs open as drafts. Bugbot runs once when the PR leaves draft. `bugbot-gate` replaces requiring `Cursor Bugbot`. Approver fallback for Pro+. /review and Agent Review dropped. Added the preview-deploy rule.
- 2.3 (2026-10-07): Bugbot runs once per PR instead of before every push, to control cost.
- 2.2 (2026-10-07): added the Cursor native features section (adopt, test, skip) and its AGENTS.md and BUGBOT.md notes.
- 2.1 (2026-10-07): pin rule reworked. Pins cover the contract, not internals. Implementation-detail tests can be deleted when justified. Behavior changes and API replacements update tests in their own labeled PR.
- 2.0 (2026-10-06): autonomy guardrails (tiers, pins, off-limits, green main, ratchets, reporting), and merging handled by the repo.
- 1.x (2026-10-06): general rules, git and GitHub, repo review, pstack usage, default stack, reference blueprint.
