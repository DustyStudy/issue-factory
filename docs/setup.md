# Set up a target repo

> **Which version this describes.** This page describes v3.0.1. [What v3.0.0 adds over v2.2.1](security-model.md#what-v300-adds-over-v221) lists the differences, and [Upgrade from v2](#upgrade-from-v2) covers the upgrade.

A target repo is a repo whose issues the factory works on. It calls the reusable workflow from a thin caller file.

## Add a target repo

1. Copy [examples/target-caller.yml](../examples/target-caller.yml) to `.github/workflows/factory.yml` in the target. Pin it as described under [Versions](#versions).
2. Give the target a gate script at the path in `gate_path`. It must exit 0 only when the change is good. It runs from the repo root.
3. Run the one-time setup (you run these):

```powershell
gh label create factory -R OWNER/REPO --color 1D76DB
gh secret set ANTHROPIC_API_KEY -R OWNER/REPO
```

4. In the target, enable Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests".
5. Recommended: a `FACTORY_PAT` secret, a fine-grained token with Contents and Pull requests read and write on the target only. Pass it as `factory_pat`. Without it, factory PRs do not show the target's CI checks. That was confirmed on the test target.
   With it, the target's `pull_request` workflows run the builder's code with whatever secrets those workflows can read. Keep deploy and cloud secrets in protected environments that `factory/*` branches cannot use, or skip `factory/*` branches in workflows that hold secrets.
6. Optional: `protected_paths`, extra paths the change may not touch, one shell glob per line (`*` also matches `/`), for example `infra/*`. Publish refuses a patch that touches one, on top of the built-in list.

Add the `factory` label to an issue to start a run. The label is removed at intake, so re-add it to re-run.

If a run does not get going:

- **The run fails at startup with "Event 'issues' is not allowed to trigger Actions workflows".** The target has an Actions policy that lists allowed events. Add `issues` to it.
- **Intake says the Anthropic API key is missing.** Add the `ANTHROPIC_API_KEY` repository secret, then add the label again. In v3.0.0 and earlier, a missing key gives "Intake could not classify this issue" instead.

**In an organization repo**, change the caller's `if:` line. It compares the person who added the label with the repo owner, and there the owner is the organization, so it never matches. Name the people who may start a run, for example `github.event.label.name == 'factory' && contains(fromJSON('["alice","bob"]'), github.event.sender.login)`. Each of them also needs the admin or maintain role on the repo, which the factory checks itself.

## Inputs and secrets

| Input | Default | What it does |
|---|---|---|
| `gate_path` | `scripts/factory/gate.sh` | The target's check script, relative to its root. It must exit 0 before a PR opens |
| `factory_ref` | required | Commit SHA of this repo whose scripts and prompts run, the same SHA as the `uses:` line |
| `intake_budget` | `0.25` | Dollar cap for intake |
| `builder_budget` | `2` | Dollar cap per builder attempt |
| `review_budget` | `0.5` | Dollar cap per review attempt. A second attempt runs only when the first gives no verdict |
| `auto_merge` | `false` | Squash-merge the PR once the review passes. See [Automatic merge](#automatic-merge) |
| `protected_paths` | empty | Extra paths the change may not touch, one shell glob per line |

| Secret | Required | What it is for |
|---|---|---|
| `anthropic_api_key` | yes | Calls the model in intake, build and review |
| `factory_pat` | no | Lets factory PRs trigger the target's CI |

## Automatic merge

Off by default. A caller turns it on with one input:

```yaml
    with:
      gate_path: scripts/factory/gate.sh
      factory_ref: <same 40-character SHA as the uses line>
      auto_merge: true
```

With it on, the factory squash-merges the PR only if the review labeled it `factory-ready`. A diff over 60,000 bytes is never sent to the reviewer in part: it gets `needs-human`, so nothing merges that the reviewer did not see. **v2.2.1 and v2.2.0 send the reviewer only the first 60,000 bytes of a larger diff**, so with `auto_merge` on they can merge a change that was not read in full. Upgrade before you turn it on. If the merge fails, the PR gets `needs-human`. The merge uses `FACTORY_PAT` when the caller passes it, and the built-in token otherwise.

Before turning it on for a repo, know what it removes: the only checks left are the target's gate and one reviewer call. A person no longer reads each change first. The reviewer has failed once on a clean change (a verdict was not produced), and a retry was added after that. Its PASS decisions have not been measured against past PRs.

## Versions

A target pins the factory in two places: the `uses:` line and the `factory_ref` input. Both take the same full commit SHA.

- `uses:` must be a full commit SHA, `factory.yml@<sha> # vX.Y.Z`. The target's zizmor check rejects a tag here.
- `factory_ref:` must be the same 40-character SHA. The factory refuses a tag or branch, since one can be moved to other code after you reviewed it. Releases up to v2.2.1 still accept a tag.

Changes to this repo reach a target only when the target changes its pin.

To upgrade a target: review the diff between the old and new tags here, then get the new commit with `git rev-parse vX.Y.Z^{commit}`. Change the SHA and comment on the `uses:` line, and set `factory_ref` to the same SHA.

From v3.0.0 to v3.0.1, only the two SHAs change.

### Upgrade from v2

Every caller must:

1. Set both the `uses:` SHA and `factory_ref` to the v3.0.1 commit SHA. A tag or branch in `factory_ref` stops the run, and a comment on the issue says so. In v3.0.0 the refusal shows only in the Actions tab.
2. Check that everyone who adds the label has the admin or maintain role on the target. Anyone else is refused, including people with write access, custom roles and bots.

These also behave differently, with nothing to change in the caller:

- A diff over 60,000 bytes gets `needs-human`, so `auto_merge` no longer merges it.
- Publish also refuses a change to any `CODEOWNERS` or `.gitattributes` file, or to the gate at `gate_path`.
- The builder cannot edit a top-level `factory/` folder in the target.
- The jobs that hold the API key can reach only the hosts listed in the [security model](security-model.md#safety).

Secrets, permissions and the other inputs are unchanged. `protected_paths` is new and optional.

## Access to this repo

This repo is public, so any target can call its reusable workflow without an access setting. The scripts and prompts are public too. Keep secrets out of them; the API key lives only in each target's secrets.
