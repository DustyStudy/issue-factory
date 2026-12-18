# Review rules

For Claude Code Review and `/code-review` on this repo. The factory turns issue text into code
that a privileged job pushes to a target repo, and it can merge that code with `auto_merge`. Its
callers trust it with `ANTHROPIC_API_KEY`, the `GITHUB_TOKEN` and an optional `factory_pat`. The
worst failures here are untrusted text reaching a shell or a token, and a guard that looks intact
but lets a change through.

## Important

Mark a finding **Important** only when it does one of these:

- Any exploitable trust-boundary or authorization flaw, even one not listed below.
- Lets issue text, a PR body, a branch name, a patch or a gate log from an untrusted author reach
  a shell (`${{ }}` in a `run:` line, `eval`, an unquoted expansion, a filename taken as an option),
  or reach a job or step that holds `ANTHROPIC_API_KEY`, the push token (`factory_pat` or
  `GITHUB_TOKEN` with write) or the API key's environment.
- Weakens the stage separation in `factory.yml`: a key-holding step on a runner that ran the gate,
  test code the builder wrote running with a key or token, the factory checkout left inside the
  workspace the builder can edit, or publish trusting files the gate job wrote.
- Weakens a guard: the `authorize` job (40-hex `factory_ref`, `admin`/`maintain` sender), the
  protected-path refusal in `open-pr.sh`, the review's diff-size cap or its `--no-textconv`
  diff, the builder's deny list or allowed tools in `builder-settings.json` and `build.sh`, or the
  `factory-ready` check before auto-merge. A path that fails open (a pipe under `pipefail`, an
  unchecked exit code) counts.
- Widens workflow `permissions`, adds a secret to a job that did not have it, prints or uploads a
  secret, or loosens harden-runner (`egress-policy: block` to `audit`, a wider allowlist) in a job
  that holds the API key.
- Weakens workflow hardening: an unpinned action, `persist-credentials` not false, a new `if:`
  that can skip the `Lint (shellcheck, ruff, compile)` job.
- Bumps Claude Code in `claude-code/` (or any CLI the key-holding jobs install) without one live
  fixture run on `factory-test-target` linked in the PR, or installs it without `npm ci` and the
  lock's integrity hashes.
- Weakens the checks themselves: `scripts/check.sh`, the tests under `tests/`, or the CI job that
  runs them. A test edited so a guard can regress without failing is Important.

What broke before: the builder could edit the factory scripts that ran after it, the reviewer
judged a silently truncated diff, and the protected-path list was too narrow (#34); the
protected-path check failed open on SIGPIPE under `pipefail` (#12); the gate ran test code the
builder wrote with the API key in its environment (#11, #15); a bare `needs.publish.result` skipped
the review (#19).

## Evidence

Every finding names the file and line, and for a workflow finding the job and step. No evidence,
no finding.

## Skip

- `claude-code/package-lock.json` and `requirements-ci.txt` hashes (generated locks). A version
  change in them is still reviewed under Important.
- Findings shellcheck, ruff, zizmor, Gitleaks or Trivy already report. A passing tool never ends
  the review of what the code does.
- Wording and style preferences in prose that is factually right.

## Nits

Report at most 5 nits per review, and none once the PR has had a review/fix round. Never block a
merge on a nit.
