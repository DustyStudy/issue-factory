---
name: verify
description: Check an issue-factory change by running the factory's scripts the way a run would, with gh and claude stubbed, on one input that goes through and one that is stopped. Use after changing anything under scripts/, prompts/, builder-settings.json or .github/workflows/factory.yml, before opening a PR.
---

# Verify a change

Run the stage you changed and show its output and exit codes. Everything here is local: no GitHub writes and no model calls. Run from the repo root in bash (Linux or Git Bash) with git, jq, shellcheck, python3 and ruff (`pip install --require-hashes -r requirements-ci.txt`).

## Stubs

`gh` records its arguments. `claude` records the model and whether it got `GH_TOKEN`, then prints the reply you choose. Run the blocks below in the same shell as this one.

```bash
t=$(mktemp -d); mkdir "$t/bin"
cat > "$t/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "$*" >> "$STUB_LOG"
case "$1 $2" in "pr view") echo 1 ;; esac
EOF
cat > "$t/bin/claude" <<'EOF'
#!/usr/bin/env bash
cat >/dev/null
echo "$*" | grep -o -- '--model [a-z0-9-]*' >> "$STUB_LOG"
echo "GH_TOKEN=${GH_TOKEN:-unset}" >> "$STUB_LOG"
printf '%s\n' "$STUB_REPLY"
EOF
chmod +x "$t/bin/gh" "$t/bin/claude"
old_path=$PATH
export PATH="$t/bin:$PATH" STUB_LOG="$t/stub.log" FACTORY_DIR="$PWD"
reply() { export STUB_REPLY="{\"is_error\":false,\"result\":\"$1\"}"; }
```

## Intake (`scripts/intake.sh`, `json_field.py`, `prompts/intake.md`)

```bash
intake() {  # intake [api key]
  : > "$STUB_LOG"; : > "$t/out"
  GITHUB_OUTPUT="$t/out" ISSUE_NUMBER=7 ISSUE_TITLE='Add repeat_text' GH_TOKEN=x GH_REPO=o/r ANTHROPIC_API_KEY="${1-stub}" \
    bash scripts/intake.sh >/dev/null; echo "exit $?"
  cat "$t/out"; grep -E 'needs-human$|^GH_TOKEN|^--model' "$STUB_LOG"
}
reply '{\"verdict\":\"PROCEED\",\"risk\":\"low\",\"comment\":\"ok\"}'; intake            # exit 0, proceed=true, GH_TOKEN=unset
reply '{\"verdict\":\"PROCEED\",\"risk\":\"high\",\"comment\":\"touches CI\"}'; intake   # exit 0, proceed=false, adds needs-human
reply 'sure, go ahead'; intake                                                           # unreadable reply: proceed=false, needs-human
intake ''                                                                                # no key: proceed=false, no --model line
```

## Build, gate, publish (`build.sh`, `run-gate.sh`, `open-pr.sh`)

The test runs all three against a bare repo on disk: a passing change is pushed, a failing gate publishes nothing, and protected paths are refused. Add a `run_case` line for the behavior you changed.

```bash
bash tests/test_build.sh   # every line "ok", "all build cases passed", exit 0; takes a few minutes on Windows
for n in 1 2; do : > "$STUB_LOG"; RUNNER_TEMP="$t" GATE_PATH=gate.sh ISSUE_TITLE=x GH_TOKEN=x bash scripts/build.sh implement $n >/dev/null; echo "exit $?"; cat "$STUB_LOG"; done
# exit 0 twice: attempt 1 uses the Sonnet model, attempt 2 the Opus model, both with GH_TOKEN=unset
RUNNER_TEMP="$t" bash scripts/build.sh publish 1; echo "exit $?"   # unknown subcommand, exit 2
```

## Review (`scripts/review.sh`, `prompts/reviewer.md`)

```bash
git init -q "$t/repo"
g() { git -C "$t/repo" -c user.name=t -c user.email=t@example.com "$@"; }
g commit -q --allow-empty -m base; g update-ref refs/remotes/origin/main HEAD
echo x > "$t/repo/a.txt"; g add a.txt; g commit -q -m change
review() {
  : > "$STUB_LOG"
  ( cd "$t/repo" && ISSUE_NUMBER=7 ISSUE_TITLE=x BRANCH=change BASE_BRANCH=main GH_TOKEN=x GH_REPO=o/r \
      bash "$FACTORY_DIR/scripts/review.sh" >/dev/null 2>&1 ); echo "exit $?"
  grep -E 'add-label|^GH_TOKEN' "$STUB_LOG"
}
reply '{\"verdict\":\"PASS\",\"summary\":\"ok\"}'; review          # exit 0, factory-ready, GH_TOKEN=unset
reply '{\"verdict\":\"CHANGES\",\"summary\":\"no test\"}'; review  # exit 0, needs-human
bash tests/test_review.sh                                          # includes: an oversized diff skips the model; exit 0
export PATH=$old_path; rm -rf "$t"
```

## Workflow and builder settings (`factory.yml`, `builder-settings.json`)

```bash
python3 -m unittest discover -s tests   # sender check, stop messages, builder settings; "OK", exit 0
```

## What can't be checked locally

- What the real model answers to a prompt change, and whether the builder's tool limits hold in the Claude CLI: the stubs never call it.
- Job order, permissions, artifacts and token handling in `factory.yml`: only a real run on a test target shows them. Say so in the report.
- Secret scanning, workflow audit and vulnerability scan: the `gitleaks`, `zizmor` and `trivy` jobs in `.github/workflows/ci.yml`.

## Report

Finish with `bash scripts/check.sh`: it prints only failing checks, so a pass is no output and exit 0. On a Windows checkout with CRLF line endings its shellcheck step fails with SC1017; lint LF copies instead, and CI's `Lint (shellcheck, ruff, compile)` job runs the script itself:

```bash
c=$(mktemp -d); for f in scripts/*.sh; do tr -d '\r' < "$f" > "$c/${f##*/}"; done
shellcheck --severity=style "$c"/*.sh; echo "exit $?"; rm -rf "$c"   # exit 0
```

Give the commands with their real output and exit codes, and name what wasn't run.
