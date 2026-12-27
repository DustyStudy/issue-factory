# Issue Factory

**Label a GitHub issue. Get back a tested pull request, ready for you to review.**

Small, clear tasks still eat up the day. Issue Factory is a GitHub Actions workflow that takes one labeled issue, has Claude write the change and a test, runs your own checks on it, and opens a pull request. It is for teams with a test suite they trust and a backlog of small, well-specified tasks. By default, a person reviews and merges every PR.

[Quick start](#quick-start) · [How it works](#how-it-works) · [See real runs](#tested) · [Documentation](#documentation)

[![Release](https://img.shields.io/github/v/release/DustyStudy/issue-factory)](https://github.com/DustyStudy/issue-factory/releases)
[![CI](https://github.com/DustyStudy/issue-factory/actions/workflows/ci.yml/badge.svg)](https://github.com/DustyStudy/issue-factory/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/DustyStudy/issue-factory/badge)](https://scorecard.dev/viewer/?uri=github.com/DustyStudy/issue-factory)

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

## Quick start

**See the result first.** [This issue](https://github.com/DustyStudy/factory-test-target/issues/31) became [this pull request](https://github.com/DustyStudy/factory-test-target/pull/34), with the intake and review comments still on them.

To run it on your own repo, you need an Anthropic API key and a script that runs your tests. Before you start, check that your policy allows [your code to go to Anthropic's API](#good-to-know).

**1.** Add `.github/workflows/factory.yml`:

```yaml
name: Issue factory

on:
  issues:
    types: [labeled]

permissions: {}

jobs:
  factory:
    if: github.event.label.name == 'factory' && github.event.sender.login == github.repository_owner
    permissions:
      contents: write
      pull-requests: write
      issues: write
    uses: DustyStudy/issue-factory/.github/workflows/factory.yml@8ba785e3ca43357a737a1ea304b5adac1a5359c3 # v3.0.0
    with:
      gate_path: scripts/factory/gate.sh
      factory_ref: 8ba785e3ca43357a737a1ea304b5adac1a5359c3 # v3.0.0
    secrets:
      anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
```

This copy pins v3.0.0, because a release cannot contain its own commit SHA. v3.0.1 also says why on the issue when a run cannot start. To use it, replace both SHAs with the one in the [v3.0.1 release notes](https://github.com/DustyStudy/issue-factory/releases/tag/v3.0.1).

**2.** Add your gate at `scripts/factory/gate.sh`. It is your own check script, and it must exit 0 only when the change is good. Here is [a working example](https://github.com/DustyStudy/factory-test-target/blob/main/scripts/factory/gate.sh).

**3.** Create the label and store a dedicated API key with a spend limit:

```bash
gh label create factory -R OWNER/REPO --color 1D76DB
gh secret set ANTHROPIC_API_KEY -R OWNER/REPO
```

**4.** In **Settings > Actions > General**, turn on "Allow GitHub Actions to create and approve pull requests".

Now add the `factory` label to a small issue. Intake answers on the issue, as it did in the run above:

```text
Intake: PROCEED (risk: low)

The request is clear: add repeat_text(text, times) to greet.py with no separator, plus a test in
tests/test_greet.py following the existing style. It touches no CI, credentials, or security code,
so it can be built as specified.
```

The caller above accepts the label only from the account that owns the repo. [Full setup](docs/setup.md) covers organization repos, showing your CI checks on factory PRs, and upgrades.

## Why teams use it

- **Clear the small tasks.** Hand over a small feature that follows an existing pattern, a bug fix with a test, missing unit tests, or a tight refactor.
- **Your checks decide.** No PR opens until your own gate script passes. The builder gets two attempts, then a person takes over.
- **You keep the merge button.** [Automatic merge](docs/setup.md#automatic-merge) is opt-in and off until you set `auto_merge: true`.
- **Risky work goes to a person.** Intake stops unclear or high-risk issues before any code is written. Changes to workflows, `CODEOWNERS`, the gate or your own [`protected_paths`](docs/setup.md#inputs-and-secrets) are refused at publish.
- **Keys stay away from generated code.** The job that runs the new code holds no API key and is given no token. The agents get no GitHub token.
- **Costs are capped.** Every model call has a dollar limit, and one issue runs at a time.
- **Every step leaves a trail.** You get comments on the issue and PR, job logs, and a `needs-human` label when a run stops.

## How it works

```mermaid
flowchart TD
  I[Issue labeled<br/>factory] --> N{Intake<br/>clear and low risk?}
  N -->|yes| B[Build<br/>Claude writes a patch]
  B --> G{Gate<br/>your check script}
  G -->|fails once| R[Retry<br/>stronger model, gate log]
  R --> G
  G -->|passes| P[Publish<br/>clean checkout, opens PR]
  P --> V{Review<br/>agent reads the diff}
  V -->|PASS| M[A person merges<br/>or opt-in auto-merge]
  N -->|no| H[needs-human]
  G -->|fails twice| H
  P -->|protected path| H
  V -->|CHANGES| H
```

Each stage runs on its own fresh machine, and changes move between them as patches. Intake and review have no tools. The builder can edit files but cannot run git, `gh` or `curl`. [How it works in detail](docs/how-it-works.md) covers each stage, the models and the best uses.

## Tested

These are public runs of v2.2.1 on a [small test repo](https://github.com/DustyStudy/factory-test-target):

| Case | Result |
|---|---|
| Clear, low-risk issue, with auto-merge on | [PR #34](https://github.com/DustyStudy/factory-test-target/pull/34): built, gated, reviewed and merged, and the issue closed |
| Issue asking for a new workflow | [Issue #28](https://github.com/DustyStudy/factory-test-target/issues/28): refused at intake as high risk |
| Change that breaks a test | [Issue #29](https://github.com/DustyStudy/factory-test-target/issues/29): the gate failed twice, and no PR was opened |

The v3.0.0 code then took [issue #110](https://github.com/DustyStudy/factory-test-target/issues/110) to [PR #111](https://github.com/DustyStudy/factory-test-target/pull/111), with auto-merge off. The protected-path refusal is covered by local tests only.

## Good to know

- **It is young.** It has not run on a production codebase. Reviewer accuracy has not been measured, and intake verdicts have not been checked against past issues. Start small, on code with tests you trust.
- **Your code goes to Anthropic's API.** That means the issue text, the files the builder reads, the end of the gate's log and the PR diff. [See exactly what is sent](docs/security-model.md#data-and-approvals).
- **With auto-merge on, nobody reads the change first.** Your gate and one AI review are the only checks left. A diff over 60,000 bytes goes to a person instead of the reviewer. In v2.2.1 the reviewer saw only the first 60,000 bytes, so upgrade if you use auto-merge.
- **Cost has caps, not yet a measured average.** The defaults are $0.25 for intake, $2 per build attempt (up to two) and $0.50 per review attempt (up to two), plus runner minutes. You can [change them](docs/setup.md#inputs-and-secrets).
- **Keep it off sensitive work.** Don't use it for CI, infrastructure, IAM, encryption or credentials, even though intake is told to stop those.
- **Moving from v2 to v3 needs a caller change.** `factory_ref` must be a full commit SHA, and only someone with admin or maintain can start a run. See [Upgrade from v2](docs/setup.md#upgrade-from-v2).

Read the full [status and known gaps](docs/status.md).

## Documentation

- [Set up a target repo](docs/setup.md): setup, inputs, automatic merge, versions and upgrades
- [How it works](docs/how-it-works.md): stages, good and poor fits, cost controls
- [Data and security model](docs/security-model.md): what is sent, how keys are isolated, known limits
- [Status and known gaps](docs/status.md)
- [Working on this repo](docs/development.md): checks and CI

[Report a vulnerability privately](SECURITY.md) · [MIT license](LICENSE)