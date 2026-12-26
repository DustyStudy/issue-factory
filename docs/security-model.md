# Data and security model

This page describes v3.0.0. To report a vulnerability, see [SECURITY.md](../SECURITY.md).

## What v3.0.0 adds over v2.2.1

A caller pinned to v2.2.1 or earlier does not have these protections. [Upgrade from v2](setup.md#upgrade-from-v2) covers the change:

- The `authorize` job: it accepts only label events from someone with admin or maintain, and only a full commit SHA in `factory_ref`. In v2.2.1 the caller's `if:` line is the only check on who can start a run.
- The review size limit. A diff over 60,000 bytes goes to a person. v2.2.1 cuts it and reviews the first part.
- Blocked egress in the jobs that hold the API key. v2.2.1 runs harden-runner in audit mode.
- The factory's scripts outside the builder's workspace. In v2.2.1 they sit inside the workspace the builder can edit during a build.
- Protection for `CODEOWNERS`, `.gitattributes`, the gate at `gate_path` and your own `protected_paths`. v2.2.1 refuses changes under `.github/`, `.claude/` and `scripts/factory/`.
- Claude Code installed from a lockfile with integrity hashes. v2.2.1 installs a pinned version with `npm install`.

## Data and approvals

Before you run this on a repo, check that your organization's policy allows the data below to go to Anthropic's API:

- The issue title, and the issue body (cut to 8,000 characters, or 4,000 for the reviewer).
- The files the builder reads from the target repo.
- The gate's output (the last part of its log).
- The PR diff, when the reviewer runs (a diff over 60,000 bytes is not sent; it goes to a person).

The `ANTHROPIC_API_KEY` is a GitHub Actions secret on the target repo. Use a key dedicated to this, with a spend limit, and rotate it on your usual schedule.

## Safety

- Intake and review have no write tools and get no GitHub token. The reviewer has no tools at all: it judges the diff it is given.
- The builder has no GitHub token and cannot run git, gh or curl. Its only shell tool is `ruff`, which runs no project code. `builder-settings.json` denies edits to `.git/`, `.github/`, `.claude/`, `scripts/factory/` and `factory/`, and denies reads of `/proc` and `env` and `printenv`.
- Before the builder runs, the factory's own checkout moves out of the workspace to `$RUNNER_TEMP`, and the patch step runs from there. The builder cannot change the scripts that run after it on the same runner. The settings also deny edits under the hosted runner's `_temp` and `_actions` folders. **Unverified:** that Claude Code at the pinned version keeps `Edit`/`Write` inside the working folder in `dontAsk` mode; the deny rules are the backstop.
- Jobs that hold `ANTHROPIC_API_KEY` (intake, both builds, review) run harden-runner with `egress-policy: block`. They reach only GitHub, the npm registry, `api.anthropic.com`, and, in the build jobs, the Actions artifact service and its Azure blob storage. The gate and publish jobs stay on audit.
- Every step that holds `ANTHROPIC_API_KEY` runs on a runner that never ran the gate. Each builder attempt is its own job. Patches and gate logs move between jobs as artifacts, not as files on disk.
- The gate runs in a job with no API key and no token. The test code the builder wrote runs there, and nothing from that job is trusted afterward.
- The publish job runs on a clean checkout of the base commit, with the push token. It applies the patch, refuses any change under `.github/`, `.claude/` or `scripts/factory/` (checked against the base commit, so a commit made in the workspace is caught too), commits, and pushes. It also refuses a change to a `CODEOWNERS` or `.gitattributes` file anywhere, to the gate at `gate_path`, or to a caller's `protected_paths`. The push token never runs in a repo the gate touched.
- The gate's snapshot is taken from the base commit, not the branch, so the builder cannot weaken the gate that judges it.
- Only label events from a user with admin or maintain on the target start a run. The factory's first job checks this, and refuses a `factory_ref` that is not a full SHA. The example caller's `if:` line narrows it further, to the repo owner.
- A run that stops for any reason labels the issue or PR `needs-human`. When the `authorize` job refuses a run, the `report` job comments with the reason, so `authorize` itself keeps read-only access. In v3.0.0 a refused run leaves no comment or label on the issue.
- **Known limit:** test code runs as the runner user, which can read and write its own job's files. The protection is that no key or token is in that job and that its files never reach a key-holding job or the publish job. It does not stop the test code from making its own job's gate pass.
- **Unverified:** the `Read(//proc/**)` deny uses Claude Code's absolute-path syntax at the pinned version. The reviewer has no tools, so it does not depend on that rule.
