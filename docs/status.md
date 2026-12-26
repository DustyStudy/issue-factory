# Status and known gaps

- In the public [integration fixture](https://github.com/DustyStudy/factory-test-target), v2.2.1 took a labeled issue through intake, build, gate, publish, review and automatic merge. [Fixture PR #34](https://github.com/DustyStudy/factory-test-target/pull/34) closed the issue on merge. [Fixture issue #28](https://github.com/DustyStudy/factory-test-target/issues/28) records an expected intake refusal.
- [Fixture issue #29](https://github.com/DustyStudy/factory-test-target/issues/29) records an expected gate failure. Both attempts failed, the run stopped before opening a PR, and the workflow reported both results on the issue.
- **v3.0.0 has not had a live run yet.** The live runs above used v2.2.1. Local tests cover the v3.0.0 review size limit, protected paths and builder deny rules. Nothing yet covers the sender role check or the blocked egress.
- Found and fixed by live runs on the test target: the gate jobs could not read a private target (v2.1.1), the review read an empty PR number (v2.1.2), and a bare `needs.publish.result` condition skipped the review (v2.1.3). The v2.2.0 review also failed on a clean change, and v2.2.1 added a retry.
- Reviewer reliability is not measured. On v2.2.0 one clean change got no verdict; on v2.2.1 the reviews that ran passed. Run more changes before trusting it on a real repo.
- Not verified live: the publish-level protected-path refusal. Intake and the builder's deny rules block those requests before publish, so only the local tests in `tests/test_build.sh` exercise that check. The factory has not yet run on a production codebase.
- The intake and review verdicts have not been measured against past issues and PRs. There is no eval set yet. Run both on known outcomes before you trust them.
- One issue, one build, one review. No fix loop after a CHANGES review, which is deliberate to limit spend. A CHANGES review goes to a human.
- A crash in any stage after `authorize` labels the issue or PR `needs-human`. A run that `authorize` refuses (a tag in `factory_ref`, or a sender without admin or maintain) shows only as a failed run in the Actions tab.
- PRs target the target repo's default branch, not a hardcoded `main`.
- The Claude Code CLI is pinned, with integrity hashes, in `claude-code/package-lock.json` and installed with `npm ci`. Dependabot proposes bumps; review them deliberately.
- The intake script has no automated tests.
