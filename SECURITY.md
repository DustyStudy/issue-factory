# Security policy

## Reporting a vulnerability

Report privately here: https://github.com/DustyStudy/issue-factory/security/advisories/new

Please report security problems through GitHub's private vulnerability
reporting ("Report a vulnerability" on the Security tab), not in a public
issue. Include the workflow or script, the issue or input that triggered it,
and what you expected the factory to do.

## Scope

In scope: an issue that gets past intake and makes the factory open a PR it
should refuse, a change that slips past the protected-path check, a step that
exposes the API key or GitHub token to the wrong job, and a step that fails
open when it errors.

Out of scope: a change a person reviews and merges by hand. The factory only
proposes pull requests; the review and merge stay with the repo owner unless
the repo opts in to automatic merge.
