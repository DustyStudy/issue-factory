# How it works

> **Which version this describes.** This page describes v3.0.1. [What v3.0.0 adds over v2.2.1](security-model.md#what-v300-adds-over-v221) lists the differences, and [Upgrade from v2](setup.md#upgrade-from-v2) covers the upgrade.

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

Before intake, the `authorize` job checks who added the label and that `factory_ref` is a full commit SHA. A run that stops, there or later, labels the issue or PR `needs-human`. Most stops also leave a comment with the reason, or with the gate results and a pointer to the run log. A crashed review job or a failed automatic merge only labels the PR, so check the run log. In v3.0.0 a run refused by `authorize` shows only as a failed run in the Actions tab.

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
- Code that your data policy does not allow to be sent to a third-party AI API. See [Data and approvals](security-model.md#data-and-approvals).

**How this fits a corporate setup**

- The owner of each target repo decides which issues get the `factory` label. Only label events from someone with admin or maintain on the repo start a run; the factory checks this itself, not only the caller's `if:`. The example caller still limits runs to the repo owner.
- By default a person merges every PR. Keep branch protection and required reviews on `main`, as you would for any change. If a repo opts in to `auto_merge`, the factory merges after the review passes, so decide that policy with the repo's owners first.
- Every step leaves an audit trail: the intake comment on the issue, the review comment on the PR, the job logs, and the PR itself.
- A platform or developer-productivity team can own the caller file, the API key and the spend limits. Product teams only label issues.

## Cost controls

- Models follow Anthropic's "choosing a model" guidance: start on the cheapest model that can do the job, and escalate only when needed. Intake and review run on Haiku 5.5 (effort low and medium). The builder starts on Sonnet 5.5 (effort medium). Only the retry escalates to Opus 5.5, after a gate failure. The retry model is set in `scripts/build.sh`.
- Each run has a dollar cap: `intake_budget`, `builder_budget` (per attempt), `review_budget`, set as inputs by the caller.
- The builder gets two attempts and a turn limit. A second failure goes to a human. Each attempt and each gate runs on its own runner, which adds runner minutes but no tokens.
- The issue body is cut to 8,000 characters (4,000 for the reviewer). A diff over 60,000 bytes is not reviewed: it goes to a person with no model call.
- One run at a time per target (`concurrency`). Runs queue; they do not cancel each other.
- Intake and review run with `--bare`, which skips CLAUDE.md, hooks and plugins. Each headless call pays a fixed startup cost. In a local probe with no tools, one Haiku call cost about $0.10 in cache writes.
- Check `cost_usd=` in the job logs. One v3.0.0 run on the test target, a two-line function with a test, cost about $0.07 in model spend, nearly all of it in the build. That is one small issue, not an average.
