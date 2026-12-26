# Issue factory

[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/DustyStudy/issue-factory/badge)](https://scorecard.dev/viewer/?uri=github.com/DustyStudy/issue-factory)

A GitHub Actions workflow that turns a labeled issue into a pull request. By default a person reviews and merges that PR. A repo can opt in to automatic merge after the review passes (see [Automatic merge](#automatic-merge)).

This repo holds the reusable workflow, its scripts and its prompts. A target repo calls it from a thin caller file.

## What it does

A 109-second film (narrated):

https://github.com/user-attachments/assets/02a8b0a4-9b4f-4197-9eb3-f07e5da37dbe

<details>
<summary>Transcript</summary>

Small tasks. Clear tasks. And still, they eat up the day. So pick one. Add a label. And the line starts. This is Issue Factory. A labeled issue goes in. A pull request comes out.

First, intake. An agent with no tools checks two things. Is the task clear? And is it low risk? This one asks for a new workflow. That's high risk, so it goes to a person.

Next, build. On a fresh machine, Claude writes the change, and a test to go with it. Then, the gate. That's your repo's own check script. It's not an opinion. It's a pass. Or a fail. When it fails, a stronger model gets the log, and a second try. If that fails too, the line stops, and a person takes over.

Now, look closer. Every step runs on its own machine. The step that writes the code holds an AI key. The step that runs it holds no key, and no token.

Publish starts from a clean copy of your repo. If a change touches a protected path, it's refused.

Then a separate agent, with no tools, reads the diff once. Its verdict is pass, or changes. And there it is. A pull request. By default, a person decides whether to merge. Automatic merge is opt-in, and off until you turn it on.

Every step leaves a trail. The issue comment. The review. The job logs. And the pull request itself.

It's young, and has only run on a test project. So start small, on code with tests you trust. The gate and one review are the only automated checks. Issue Factory. Free, and open source.

The film shows v2.2.1. The issues, diffs, test output and comments come from public runs on [factory-test-target](https://github.com/DustyStudy/factory-test-target) (issues 28, 29 and 31, PR 34), shortened to fit. Cards marked as examples are made up, and the refused publish shows a case from the test suite.

</details>

Applying the `factory` label starts the workflow. Three agents handle intake, implementation, and review. A separate publish step opens the pull request.

1. **Intake** reads the issue and decides whether it is a clear, low-risk change a code repo can take. It posts its verdict as a comment on the issue.
2. **Build** has the builder write the change, then runs the target's own check script (the gate). The gate has to pass. The builder gets two attempts.
3. **Publish** applies the change to a clean checkout, refuses protected paths, and opens the PR.
4. **Review** reads the diff once, with no tools, and posts PASS or CHANGES as a comment on the PR.

By default a person then reads the PR and merges it, or closes it. With `auto_merge: true`, the factory squash-merges the PR once the review passes.

```
label `factory` added by the repo owner, in a target repo
  -> intake    Haiku, no tools         PROCEED and risk low?   else -> needs-human, stops here
  -> build 1   Sonnet, API key         writes a patch          (fresh runner)
  -> gate 1    no key, no token        target gate passes?     else -> build 2 (Opus, gate log)
  -> build 2   Opus, API key           writes a patch          (fresh runner, only after gate 1 fails)
  -> gate 2    no key, no token        target gate passes?     else -> needs-human
  -> publish   clean checkout, token   protected paths? -> needs-human; else branch factory/issue-N-<run_id>, PR "Closes #N"
  -> review    Haiku, no tools         PASS -> factory-ready   else -> needs-human
  -> merge     a person (default)      or, with auto_merge: true, squash-merge on factory-ready
```

## Automatic merge

Off by default. A caller turns it on with one input:

```yaml
    with:
      gate_path: scripts/factory/gate.sh
      factory_ref: <same 40-character SHA as the uses line>
      auto_merge: true
```

With it on, the factory squash-merges the PR only if the review labeled it `factory-ready`. A diff over 60,000 bytes is never sent to the reviewer in part: it gets `needs-human`, so nothing merges that the reviewer did not see. If the merge fails, the PR gets `needs-human`. The merge uses `FACTORY_PAT` when the caller passes it, and the built-in token otherwise.

Before turning it on for a repo, know what it removes: the only checks left are the target's gate and one reviewer call. A person no longer reads each change first. The reviewer has failed once on a clean change (a verdict was not produced), and a retry was added after that. Its PASS decisions have not been measured against past PRs.

## Who it's for, and what to use it for

The factory suits a team that has a test suite it trusts, a backlog of small, well-specified tasks, and time spent on routine changes.

**Good fits**

- A small feature or endpoint that follows an existing pattern, with a test.
- A bug fix with a test that reproduces the bug.
- Adding missing unit tests for code that already works.
- A small refactor with a clear scope.
- Documentation or config changes that a test or the gate covers.

**Poor fits, or do not use**

- Changes to CI, workflows, infrastructure, IAM, encryption, or anything that handles credentials. Intake marks these high risk and stops them, but you should still keep them out of scope on purpose.
- Work that needs an architectural decision or a judgment call about the product.
- Repos whose tests are weak. The gate and one review pass are the only automated checks.
- Code that your data policy does not allow to be sent to a third-party AI API. See [Data and approvals](#data-and-approvals).

**How this fits a corporate setup**

- The owner of each target repo decides which issues get the `factory` label. In releases after v2.2.1, only label events from someone with admin or maintain on the repo start a run; the factory checks this itself, not only the caller's `if:`. The example caller still limits runs to the repo owner.
- By default a person merges every PR. Keep branch protection and required reviews on `main`, as you would for any change. If a repo opts in to `auto_merge`, the factory merges after the review passes, so decide that policy with the repo's owners first.
- Every step leaves an audit trail: the intake comment on the issue, the review comment on the PR, the job logs, and the PR itself.
- A platform or developer-productivity team can own the caller file, the API key and the spend limits. Product teams only label issues.

## Data and approvals

Before you run this on a repo, check that your organization's policy allows the data below to go to Anthropic's API:

- The issue title, and the issue body (cut to 8,000 characters, or 4,000 for the reviewer).
- The files the builder reads from the target repo.
- The gate's output (the last part of its log).
- The PR diff, when the reviewer runs (a diff over 60,000 bytes is not sent; it goes to a person).

The `ANTHROPIC_API_KEY` is a GitHub Actions secret on the target repo. Use a key dedicated to this, with a spend limit, and rotate it on your usual schedule.

## Add a target repo

1. Copy [examples/target-caller.yml](examples/target-caller.yml) to `.github/workflows/factory.yml` in the target. Pin it as described under [Versions](#versions).
2. Give the target a gate script at the path in `gate_path`. It must exit 0 only when the change is good. It runs from the repo root.
3. Run the one-time setup (you run these):

```powershell
gh label create factory -R OWNER/REPO --color 1D76DB
gh secret set ANTHROPIC_API_KEY -R OWNER/REPO
```

4. In the target, enable Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests".
5. Recommended: a `FACTORY_PAT` secret, a fine-grained token with Contents and Pull requests read and write on the target only. Pass it as `factory_pat`. Without it, factory PRs do not show the target's CI checks. That was confirmed on the test target.
   With it, the target's `pull_request` workflows run the builder's code with whatever secrets those workflows can read. Keep deploy and cloud secrets in protected environments that `factory/*` branches cannot use, or skip `factory/*` branches in workflows that hold secrets.
6. Optional, releases after v2.2.1: `protected_paths`, extra paths the change may not touch, one shell glob per line (`*` also matches `/`), for example `infra/*`. Publish refuses a patch that touches one, on top of the built-in list.

Add the `factory` label to an issue to start a run. The label is removed at intake, so re-add it to re-run.

## Access to this repo

This repo is public, so any target can call its reusable workflow without an access setting. The scripts and prompts are public too. Keep secrets out of them; the API key lives only in each target's secrets.

## Versions

A target pins the factory in two places: the `uses:` line and the `factory_ref` input. Both take the same full commit SHA.

- `uses:` must be a full commit SHA, `factory.yml@<sha> # vX.Y.Z`. The target's zizmor check rejects a tag here.
- `factory_ref:` must be the same 40-character SHA (releases after v2.2.1). Those releases refuse a tag or branch, since one can be moved to other code after you reviewed it. Releases up to v2.2.1 still accept a tag.

Changes to this repo reach a target only when the target changes its pin.

To upgrade a target: review the diff between the old and new tags here, then get the new commit with `git rev-parse vX.Y.Z^{commit}`. Change the SHA and comment on the `uses:` line, and set `factory_ref` to the same SHA.

## Cost controls

- Models follow Anthropic's "choosing a model" guidance: start on the cheapest model that can do the job, and escalate only when needed. Intake and review run on Haiku 5.5 (effort low and medium). The builder starts on Sonnet 5.5 (effort medium). Only the retry escalates to Opus 5.5, after a gate failure. The retry model is set in `scripts/build.sh`.
- Each run has a dollar cap: `intake_budget`, `builder_budget` (per attempt), `review_budget`, set as inputs by the caller.
- The builder gets two attempts and a turn limit. A second failure goes to a human. Each attempt and each gate runs on its own runner, which adds runner minutes but no tokens.
- The issue body is cut to 8,000 characters (4,000 for the reviewer). A diff over 60,000 bytes is not reviewed: it goes to a person with no model call.
- One run at a time per target (`concurrency`). Runs queue; they do not cancel each other.
- Intake and review run with `--bare`, which skips CLAUDE.md, hooks and plugins. Each headless call pays a fixed startup cost. In a local probe with no tools, one Haiku call cost about $0.10 in cache writes.
- Check `cost_usd=` in the job logs. The runs so far on the test target logged two small values, and I could not match them to steps, so the full cost per issue is not yet measured.

## Safety

- Intake and review have no write tools and get no GitHub token. The reviewer has no tools at all: it judges the diff it is given.
- The builder has no GitHub token and cannot run git, gh or curl. Its only shell tool is `ruff`, which runs no project code. `builder-settings.json` denies edits to `.git/`, `.github/`, `.claude/`, `scripts/factory/` and `factory/`, and denies reads of `/proc` and `env` and `printenv`.
- Before the builder runs, the factory's own checkout moves out of the workspace to `$RUNNER_TEMP`, and the patch step runs from there. The builder cannot change the scripts that run after it on the same runner. The settings also deny edits under the hosted runner's `_temp` and `_actions` folders. **Unverified:** that Claude Code at the pinned version keeps `Edit`/`Write` inside the working folder in `dontAsk` mode; the deny rules are the backstop.
- Jobs that hold `ANTHROPIC_API_KEY` (intake, both builds, review) run harden-runner with `egress-policy: block`. They reach only GitHub, the npm registry, `api.anthropic.com`, and, in the build jobs, the Actions artifact service and its Azure blob storage. The gate and publish jobs stay on audit.
- Every step that holds `ANTHROPIC_API_KEY` runs on a runner that never ran the gate. Each builder attempt is its own job. Patches and gate logs move between jobs as artifacts, not as files on disk.
- The gate runs in a job with no API key and no token. The test code the builder wrote runs there, and nothing from that job is trusted afterward.
- The publish job runs on a clean checkout of the base commit, with the push token. It applies the patch, refuses any change under `.github/`, `.claude/` or `scripts/factory/` (checked against the base commit, so a commit made in the workspace is caught too), commits, and pushes. Releases after v2.2.1 also refuse a change to a `CODEOWNERS` or `.gitattributes` file anywhere, to the gate at `gate_path`, or to a caller's `protected_paths`. The push token never runs in a repo the gate touched.
- The gate's snapshot is taken from the base commit, not the branch, so the builder cannot weaken the gate that judges it.
- Only the repo owner's label events start a run. Releases after v2.2.1 accept label events from a user with admin or maintain on the target; the factory's first job checks this, and refuses a `factory_ref` that is not a full SHA.
- A run that stops for any reason labels the issue `needs-human` and comments once.
- **Known limit:** test code runs as the runner user, which can read and write its own job's files. The protection is that no key or token is in that job and that its files never reach a key-holding job or the publish job. It does not stop the test code from making its own job's gate pass.
- **Unverified:** the `Read(//proc/**)` deny uses Claude Code's absolute-path syntax at the pinned version. The reviewer has no tools, so it does not depend on that rule.

## Status and known gaps

- In the public [integration fixture](https://github.com/DustyStudy/factory-test-target), v2.2.1 took a labeled issue through intake, build, gate, publish, review and automatic merge. [Fixture PR #34](https://github.com/DustyStudy/factory-test-target/pull/34) closed the issue on merge. [Fixture issue #28](https://github.com/DustyStudy/factory-test-target/issues/28) records an expected intake refusal.
- [Fixture issue #29](https://github.com/DustyStudy/factory-test-target/issues/29) records an expected gate failure. Both attempts failed, the run stopped before opening a PR, and the workflow reported both results on the issue.
- Found and fixed by live runs on the test target: the gate jobs could not read a private target (v2.1.1), the review read an empty PR number (v2.1.2), and a bare `needs.publish.result` condition skipped the review (v2.1.3). The v2.2.0 review also failed on a clean change, and v2.2.1 added a retry.
- Reviewer reliability is not measured. On v2.2.0 one clean change got no verdict; on v2.2.1 the reviews that ran passed. Run more changes before trusting it on a real repo.
- Not verified live: the publish-level protected-path refusal. Intake and the builder's deny rules block those requests before publish, so only the local tests in `tests/test_build.sh` exercise that check. Not yet run on a production codebase.
- The intake and review verdicts have not been measured against past issues and PRs. There is no eval set yet. Run both on known outcomes before you trust them.
- One issue, one build, one review. No fix loop after a CHANGES review, which is deliberate to limit spend. A CHANGES review goes to a human.
- A crash in any stage labels the issue or PR `needs-human`, so a failed run does not go silent.
- PRs target the target repo's default branch, not a hardcoded `main`.
- The Claude Code CLI is pinned, with integrity hashes, in `claude-code/package-lock.json` and installed with `npm ci`. Dependabot proposes bumps; review them deliberately.
- This repo's own CI runs shellcheck, ruff, unit tests (`scripts/json_field.py` and the builder settings), the build chain tests in `tests/test_build.sh`, the review tests in `tests/test_review.sh`, gitleaks, zizmor and Trivy on each PR. The first six run through `scripts/check.sh`. The intake script has no automated tests.

## Working on this repo with Claude Code

This section is about developing the factory itself, not about the factory's own Claude runs.

- `bash scripts/check.sh` runs the checks that define done: shellcheck, ruff, compile, unit tests, the build chain and review tests (gh and claude stubbed, no network), and the builder settings JSON. It prints output only for failing checks and exits non-zero on failure. CI's `Lint (shellcheck, ruff, compile)` job runs the same script. Gitleaks, zizmor and Trivy stay CI-only. It needs bash, git, jq, shellcheck, python3 and ruff (`pip install --require-hashes -r requirements-ci.txt`); a cloud environment's setup script must install them.
- `.claude/settings.json` adds a Stop hook (`.claude/hooks/on-stop.sh`) that runs `scripts/check.sh` before Claude ends a turn, only in cloud sessions (`CLAUDE_CODE_REMOTE=true`). On failure it hands Claude the output to fix, and gives up after 3 tries.
- Deny rules there block Claude's Edit tool on `.claude/hooks/`, `.claude/settings*.json` and `scripts/check.sh`. They are a guardrail only: a shell command can still write those files, so CI is the real gate.
- None of this reaches a factory run on another target. The factory's jobs run Claude from the target's workspace: intake and review also use `--bare`, which skips hooks, and the builder runs in the target checkout with `builder-settings.json` added, while the factory copy sits in `$RUNNER_TEMP`. Only if this repo were its own target would the builder load this `.claude/settings.json`: the deny rules would then also apply to the builder, and the hook would exit at once because the factory does not set `CLAUDE_CODE_REMOTE`.
- `.github/CODEOWNERS` marks the risky paths and `REVIEW.md` holds the review rules for Claude Code Review and `/code-review`.
