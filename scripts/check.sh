#!/usr/bin/env bash
# The checks that define "done" for this repo. CI's `Lint (shellcheck, ruff, compile)` job and the
# Claude Stop hook both run this. Needs bash, git, jq, shellcheck, python3 and ruff on PATH:
#   pip install --require-hashes -r requirements-ci.txt
# No network, no API key: the build and review tests stub gh and claude.
# Prints output only for failing checks, so the hook's 60-line tail shows the failure.
# Gitleaks, zizmor and Trivy stay CI-only.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

failures=()

run() {
  local name=$1 out; shift
  if ! out=$("$@" 2>&1); then
    failures+=("$name")
    printf '== %s\n%s\n\n' "$name" "$out"
    return 1
  fi
}

run "shellcheck" shellcheck --severity=style scripts/*.sh
run "ruff" ruff check .
run "compile" python3 -m py_compile scripts/json_field.py
run "unit tests" python3 -m unittest discover -s tests
run "build chain tests" bash tests/test_build.sh
run "review tests" bash tests/test_review.sh
run "builder settings JSON" python3 -m json.tool builder-settings.json

if ((${#failures[@]})); then
  echo "FAILED (${#failures[@]}):"
  printf '  - %s\n' "${failures[@]}"
  exit 1
fi
