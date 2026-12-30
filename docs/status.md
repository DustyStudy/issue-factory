# Status and known gaps

- In the public [integration fixture](https://github.com/DustyStudy/factory-test-target), v2.2.1 took a labeled issue through intake, build, gate, publish, review and automatic merge. [Fixture PR #34](https://github.com/DustyStudy/factory-test-target/pull/34) closed the issue on merge. [Fixture issue #28](https://github.com/DustyStudy/factory-test-target/issues/28) records an expected intake refusal.
- [Fixture issue #29](https://github.com/DustyStudy/factory-test-target/issues/29) records an expected gate failure. Both attempts failed, the run stopped before opening a PR, and the workflow reported both results on the issue.
- The v3.0.0 factory code had one live run before the release, pinned to commit `6823c63` with auto-merge off. It took [fixture issue #110](https://github.com/DustyStudy/factory-test-target/issues/110) to [fixture PR #111](https://github.com/DustyStudy/factory-test-target/pull/111): the role check accepted an admin, intake, build and review ran with egress blocked, the gate passed on the first attempt, and the review passed.
- v3.0.1 changes only what the factory writes on the issue when a run stops early. It has local tests and no live run of its own.
- Not verified live in v3: the refusal of a tag in `factory_ref` or of a sender without admin or maintain, a blocked connection to a host off the list during a build, the second build attempt, the review size limit, and automatic merge. Local tests cover both refusals, the review size limit, protected paths and builder deny rules. The live auto-merge and retry runs above used v2.2.1.
- Reviewer reliability is not measured. A review can end with no verdict on a clean change, so it gets a second attempt; on v2.2.1 the reviews that ran passed. Run more changes before trusting it on a real repo.
- Not verified live: the publish-level protected-path refusal. Intake and the builder's deny rules block those requests before publish, so only the local tests in `tests/test_build.sh` exercise that check. The factory has not yet run on a production codebase.
- The intake and review verdicts have not been measured against past issues and PRs. There is no eval set yet. Run both on known outcomes before you trust them.
- One issue, one build, one review. No fix loop after a CHANGES review, which is deliberate to limit spend. A CHANGES review goes to a human.
- A crash in any stage labels the issue or PR `needs-human`. Since v3.0.1 this includes a run that `authorize` refuses (a tag in `factory_ref`, or a sender without admin or maintain); in v3.0.0 that shows only as a failed run in the Actions tab.
- PRs target the target repo's default branch, not a hardcoded `main`.
- The Claude Code CLI is pinned, with integrity hashes, in `claude-code/package-lock.json` and installed with `npm ci`. Dependabot proposes bumps; review them deliberately.
- Automated tests cover the intake script's missing-key and proceed paths only, with the model stubbed.
